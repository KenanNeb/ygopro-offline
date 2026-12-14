"""Server list download (gframe/http_get.cpp, libevent path used on Linux and macOS).

Builds a small wrapper with g++ and libevent and fetches from a local HTTP server.
Run from the repository root:  pytest tools/tests/test_http_get.py -v
"""
import http.server
import os
import shutil
import subprocess
import threading

import pytest

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
LIST = "My server|127.0.0.1|7911\nexample.net:7000 Second\n"


class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path == "/list.txt":
            data = LIST.encode()
            self.send_response(200)
            self.send_header("Content-Type", "text/plain")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)
        elif self.path == "/moved":
            self.send_response(302)
            self.send_header("Location", "/list.txt")
            self.send_header("Content-Length", "0")
            self.end_headers()
        else:
            self.send_response(404)
            self.send_header("Content-Length", "0")
            self.end_headers()

    def log_message(self, *args):
        pass


@pytest.fixture(scope="module")
def binary(tmp_path_factory):
    if not shutil.which("g++"):
        pytest.skip("g++ not found")
    out = str(tmp_path_factory.mktemp("http") / "http_get_main")
    cmd = ["g++", "-std=c++14", "-I", os.path.join(ROOT, "gframe"), "-o", out,
           os.path.join(ROOT, "tools", "tests", "http_get_main.cpp"),
           os.path.join(ROOT, "gframe", "server_list.cpp"),
           os.path.join(ROOT, "gframe", "http_get.cpp"), "-levent"]
    res = subprocess.run(cmd, capture_output=True, text=True)
    if res.returncode != 0 and "event2/" in res.stderr and "No such file" in res.stderr:
        pytest.skip("libevent headers not installed")
    assert res.returncode == 0, res.stderr
    return out


@pytest.fixture(scope="module")
def server():
    httpd = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
    t = threading.Thread(target=httpd.serve_forever, daemon=True)
    t.start()
    yield "http://127.0.0.1:%d" % httpd.server_address[1]
    httpd.shutdown()


def fetch(binary, url):
    res = subprocess.run([binary, url], capture_output=True, text=True, timeout=30)
    return res.returncode, res.stdout


def test_download(binary, server):
    code, out = fetch(binary, server + "/list.txt")
    assert code == 0, out
    assert out.startswith("OK %d\n" % len(LIST))
    assert LIST in out
    assert "SERVERS 2" in out


def test_redirect(binary, server):
    code, out = fetch(binary, server + "/moved")
    assert code == 0, out
    assert "SERVERS 2" in out


def test_not_found(binary, server):
    code, out = fetch(binary, server + "/missing")
    assert code == 1
    assert "HTTP 404" in out


def test_no_server(binary):
    code, out = fetch(binary, "http://127.0.0.1:1/list.txt")
    assert code == 1
    assert out.startswith("ERR ")


def test_https_refused_off_windows(binary):
    code, out = fetch(binary, "https://127.0.0.1/list.txt")
    assert code == 1
    assert "https" in out
