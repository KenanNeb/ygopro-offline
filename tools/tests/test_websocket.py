"""Browser players: the headless server also takes WebSocket connections on its normal port.

The VR/AR version (xr/) runs in a browser, which cannot open plain TCP sockets, so it speaks the
same packets inside WebSocket binary frames. These tests talk to the server the way a browser does.
"""
import base64
import hashlib
import os
import socket
import struct
import sys
import time

sys.path.insert(0, os.path.dirname(__file__))
from ygo_client import (  # noqa: E402
    CTOS_HS_READY, CTOS_HS_START, STOC_DUEL_START, STOC_SELECT_HAND, YgoClient,
)
from test_lan import clients, guest_enter, join, server, valid_deck  # noqa: E402,F401

GUID = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"


def handshake(sock, key="dGhlIHNhbXBsZSBub25jZQ==", headers=None):
    lines = ["GET /duel HTTP/1.1", "Host: localhost", "Connection: Upgrade", "Sec-WebSocket-Version: 13"]
    lines += headers if headers is not None else ["Upgrade: websocket", f"Sec-WebSocket-Key: {key}"]
    sock.sendall(("\r\n".join(lines) + "\r\n\r\n").encode())
    data = b""
    while b"\r\n\r\n" not in data:
        chunk = sock.recv(4096)
        if not chunk:
            break
        data += chunk
    head, _, rest = data.partition(b"\r\n\r\n")
    return head.decode(), rest


def frame(payload, opcode=0x2, mask=b"\x01\x02\x03\x04"):
    head = bytes([0x80 | opcode])
    n = len(payload)
    if n < 126:
        head += bytes([0x80 | n])
    elif n < 65536:
        head += bytes([0x80 | 126]) + struct.pack(">H", n)
    else:
        head += bytes([0x80 | 127]) + struct.pack(">Q", n)
    return head + mask + bytes(b ^ mask[i % 4] for i, b in enumerate(payload))


class WsClient(YgoClient):
    """The YGOPro client of ygo_client.py, carried in WebSocket frames like a browser's."""

    def __init__(self, host, port, timeout=5.0):
        super().__init__(host, port, timeout)
        head, self.wsbuf = handshake(self.sock)
        assert head.startswith("HTTP/1.1 101"), head
        self.frames = []

    def send(self, ptype, data=b""):
        packet = struct.pack("<HB", len(data) + 1, ptype) + data
        # Split one packet over two frames to check the server joins them.
        cut = len(packet) // 2
        self.sock.sendall(frame(packet[:cut]) + frame(packet[cut:]))

    def _next_frame(self, deadline):
        while True:
            if len(self.wsbuf) >= 2:
                b0, b1 = self.wsbuf[0], self.wsbuf[1]
                assert not b1 & 0x80, "server frames are not masked"
                n, off = b1 & 0x7F, 2
                if n == 126:
                    n, off = struct.unpack_from(">H", self.wsbuf, 2)[0], 4
                elif n == 127:
                    n, off = struct.unpack_from(">Q", self.wsbuf, 2)[0], 10
                if len(self.wsbuf) >= off + n:
                    body = self.wsbuf[off:off + n]
                    self.wsbuf = self.wsbuf[off + n:]
                    return b0 & 0x0F, body
            remaining = deadline - time.monotonic()
            if remaining <= 0:
                return None
            self.sock.settimeout(remaining)
            try:
                chunk = self.sock.recv(65536)
            except socket.timeout:
                return None
            if not chunk:
                raise ConnectionError("server closed the connection")
            self.wsbuf += chunk

    def _read_packet(self, deadline):
        while True:
            if len(self.buf) >= 2:
                (length,) = struct.unpack_from("<H", self.buf)
                if len(self.buf) >= 2 + length:
                    return super()._read_packet(deadline)
            got = self._next_frame(deadline)
            if got is None:
                return None
            opcode, body = got
            if opcode == 0x2:
                self.buf += body
            else:
                self.frames.append((opcode, body))


def test_handshake_answer(server):
    with socket.create_connection(("127.0.0.1", server), timeout=5) as s:
        head, _ = handshake(s)
    expected = base64.b64encode(hashlib.sha1(("dGhlIHNhbXBsZSBub25jZQ==" + GUID).encode()).digest()).decode()
    assert head.startswith("HTTP/1.1 101")
    assert f"Sec-WebSocket-Accept: {expected}" in head


def test_request_without_upgrade_is_refused(server):
    with socket.create_connection(("127.0.0.1", server), timeout=5) as s:
        head, _ = handshake(s, headers=["Accept: */*"])
        assert head.startswith("HTTP/1.1 400")
        s.settimeout(5)
        assert s.recv(100) == b"", "the server closes the connection"


def test_browser_player_joins_tcp_host(server, clients):
    host = clients(server)
    join(host, "Host")
    guest = WsClient("127.0.0.1", server)
    try:
        assert join(guest, "Brauzer") & 0xF == 1
        assert guest_enter(host) == ("Brauzer", 1)
    finally:
        guest.close()


def test_browser_players_start_a_duel(server):
    host, guest = WsClient("127.0.0.1", server), WsClient("127.0.0.1", server)
    try:
        join(host, "VR")
        join(guest, "AR")
        for c in (host, guest):
            c.update_deck(valid_deck())
            c.send(CTOS_HS_READY)
        time.sleep(0.3)
        host.send(CTOS_HS_START)
        for c in (host, guest):
            c.recv_until(STOC_DUEL_START)
            c.recv_until(STOC_SELECT_HAND)
    finally:
        host.close()
        guest.close()


def test_ping_gets_pong_and_close_is_answered(server):
    c = WsClient("127.0.0.1", server)
    try:
        c.sock.sendall(frame(b"salam", opcode=0x9))
        got = c._next_frame(time.monotonic() + 5)
        assert got == (0xA, b"salam")
        c.sock.sendall(frame(b"", opcode=0x8))
        got = c._next_frame(time.monotonic() + 5)
        assert got is not None and got[0] == 0x8
    finally:
        c.close()


def test_unmasked_frame_drops_the_connection(server):
    with socket.create_connection(("127.0.0.1", server), timeout=5) as s:
        handshake(s)
        s.sendall(b"\x82\x03abc")
        s.settimeout(5)
        assert s.recv(100) == b""
