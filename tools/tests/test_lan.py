"""LAN protocol tests against the headless server (same NetServer/SingleDuel code as the in-game host).

Run from the repository root (cards.cdb, lflist.conf and script/ must be there):
    YGOPRO_SERVER=path/to/ygopro_server pytest tools/tests -v
"""
import os
import socket
import sqlite3
import struct
import subprocess
import sys
import time

import pytest

sys.path.insert(0, os.path.dirname(__file__))
from ygo_client import (  # noqa: E402
    CTOS_HS_READY, CTOS_HS_START, CTOS_HS_TODUELIST, DECKERROR_UNKNOWNCARD, ERRMSG_DECKERROR,
    ERRMSG_JOINERROR, ERRMSG_VERERROR, PRO_VERSION, STOC_DUEL_START, STOC_ERROR_MSG,
    STOC_HS_PLAYER_ENTER, STOC_JOIN_GAME, STOC_SELECT_HAND, STOC_TYPE_CHANGE, YgoClient,
    parse_error, parse_player_enter,
)

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))


def server_binary():
    path = os.environ.get("YGOPRO_SERVER")
    candidates = [path] if path else [
        os.path.join(ROOT, "bin", "release", "ygopro_server"),
        os.path.join(ROOT, "ygopro_server"),
    ]
    for c in candidates:
        if c and os.path.isfile(c):
            return c
    pytest.skip("ygopro_server binary not found (set YGOPRO_SERVER)")


def free_port():
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        return s.getsockname()[1]


def wait_for_port(port, timeout=20.0):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        try:
            with socket.create_connection(("127.0.0.1", port), timeout=0.5):
                return
        except OSError:
            time.sleep(0.1)
    raise TimeoutError(f"server did not open port {port}")


@pytest.fixture
def server(request):
    extra = getattr(request, "param", [])
    port = free_port()
    proc = subprocess.Popen([server_binary(), "--port", str(port), "--once", *extra], cwd=ROOT,
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    try:
        wait_for_port(port)
        yield port
    finally:
        proc.terminate()
        try:
            proc.wait(5)
        except subprocess.TimeoutExpired:
            proc.kill()


@pytest.fixture
def clients():
    made = []

    def make(port):
        c = YgoClient("127.0.0.1", port)
        made.append(c)
        return c

    yield make
    for c in made:
        c.close()


def valid_deck():
    """40 normal monsters (3 copies each) that exist in cards.cdb and are legal in both OCG and TCG."""
    db = sqlite3.connect(os.path.join(ROOT, "cards.cdb"))
    rows = db.execute("SELECT id FROM datas WHERE type=17 AND alias=0 AND id<100000000 AND (ot & 3)=3 "
                      "ORDER BY id LIMIT 14").fetchall()
    db.close()
    codes = [r[0] for r in rows]
    return (codes * 3)[:40]


def guest_enter(host):
    """The host's next HS_PLAYER_ENTER for duelist slot 2 (the host also gets one for itself)."""
    while True:
        name, pos = parse_player_enter(host.recv_until(STOC_HS_PLAYER_ENTER))
        if pos == 1:
            return name, pos


def join(client, name, password=""):
    client.send_player_info(name)
    client.join(password=password)
    client.recv_until(STOC_JOIN_GAME)
    return client.recv_until(STOC_TYPE_CHANGE).data[0]


def test_guest_joins_host(server, clients):
    host = clients(server)
    assert join(host, "Host") & 0x10, "first player in the room becomes the host"
    guest = clients(server)
    assert join(guest, "Guest") & 0xf == 1, "second player sits in duelist slot 2"
    assert guest_enter(host) == ("Guest", 1)


def test_version_mismatch(server, clients):
    c = clients(server)
    c.send_player_info("Old")
    c.join(version=PRO_VERSION + 1)
    msg, code = parse_error(c.recv_until(STOC_ERROR_MSG))
    assert msg == ERRMSG_VERERROR
    assert code == PRO_VERSION


@pytest.mark.parametrize("server", [["--password", "gizli"]], indirect=True)
def test_wrong_password(server, clients):
    c = clients(server)
    c.send_player_info("P")
    c.join(password="yanlis")
    msg, code = parse_error(c.recv_until(STOC_ERROR_MSG))
    assert (msg, code) == (ERRMSG_JOINERROR, 1)
    c.join(password="gizli")
    c.recv_until(STOC_JOIN_GAME)


def test_unicode_nickname(server, clients):
    host = clients(server)
    join(host, "Host")
    guest = clients(server)
    full = "Kənan Əliyev Şəkili Ğ"  # 21 characters
    guest.send_raw_name(full.encode("utf-16-le")[:40])  # client sends 20 units, no terminator
    guest.join()
    guest.recv_until(STOC_JOIN_GAME)
    name, _ = guest_enter(host)
    assert name == full[:19], "server keeps 19 characters plus terminator, UTF-16 intact"


def test_unknown_card_in_deck(server, clients):
    c = clients(server)
    join(c, "Fan")
    deck = valid_deck()
    # The error code carries the card code in its low 28 bits, so use one below 2^28.
    deck[0] = 99999999
    c.update_deck(deck)
    c.send(CTOS_HS_READY)
    msg, code = parse_error(c.recv_until(STOC_ERROR_MSG))
    assert msg == ERRMSG_DECKERROR
    assert code >> 28 == DECKERROR_UNKNOWNCARD
    assert code & 0x0FFFFFFF == 99999999


def test_full_duel_start(server, clients):
    host = clients(server)
    join(host, "Host")
    guest = clients(server)
    join(guest, "Guest")
    for c in (host, guest):
        c.update_deck(valid_deck())
        c.send(CTOS_HS_READY)
    time.sleep(0.3)
    host.send(CTOS_HS_START)
    for c in (host, guest):
        c.recv_until(STOC_DUEL_START)
        c.recv_until(STOC_SELECT_HAND)


def test_port_in_use_exit_code():
    with socket.socket() as s:
        s.bind(("0.0.0.0", 0))
        s.listen()
        port = s.getsockname()[1]
        r = subprocess.run([server_binary(), "--port", str(port)], cwd=ROOT, capture_output=True, text=True,
                           timeout=30)
    assert r.returncode == 2
    assert "already in use" in r.stderr


def test_new_room_after_host_leaves():
    port = free_port()
    proc = subprocess.Popen([server_binary(), "--port", str(port)], cwd=ROOT,
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    try:
        wait_for_port(port)
        first = YgoClient("127.0.0.1", port)
        join(first, "A")
        first.close()  # host leaves -> room closes, server opens a new one
        time.sleep(1.0)
        wait_for_port(port)
        second = YgoClient("127.0.0.1", port)
        assert join(second, "B") & 0x10, "new room, new host"
        second.close()
    finally:
        proc.terminate()
        proc.wait(5)


# ---- Rush Duel (card pool "rush": Rush cards only, Rush Duel rules) ----
STOC_GAME_MSG = 0x1
STOC_SELECT_TP = 0x4
CTOS_HAND_RESULT_ = 0x3
CTOS_TP_RESULT = 0x4
MSG_FIELD_DISABLED = 56
DECKERROR_NOTAVAIL = 0x9
DECKERROR_LEGEND = 0xA
RUSH_DISABLED_ZONES = 0x1171  # ocgcore/common.h: zones a 3-column field never uses


def rush_cards(where, limit):
    db = sqlite3.connect(os.path.join(ROOT, "expansions", "rush.cdb"))
    rows = db.execute(f"SELECT id FROM datas WHERE {where} ORDER BY id LIMIT {limit}").fetchall()
    db.close()
    return [r[0] for r in rows]


def rush_deck():
    """40 Rush Normal Monsters, no Legend cards."""
    return (rush_cards("type=17 AND alias=0 AND ot=512", 14) * 3)[:40]


def rejected(c, deck):
    c.update_deck(deck)
    c.send(CTOS_HS_READY)
    msg, code = parse_error(c.recv_until(STOC_ERROR_MSG))
    assert msg == ERRMSG_DECKERROR
    return code


@pytest.mark.parametrize("server", [["--cards", "rush"]], indirect=True)
def test_rush_room_rejects_other_cards(server, clients):
    c = clients(server)
    join(c, "Rush")
    code = rejected(c, valid_deck())
    assert code >> 28 == DECKERROR_NOTAVAIL


def test_normal_room_rejects_rush_cards(server, clients):
    c = clients(server)
    join(c, "Normal")
    deck = valid_deck()
    deck[0] = rush_deck()[0]
    code = rejected(c, deck)
    assert code >> 28 == DECKERROR_NOTAVAIL


@pytest.mark.parametrize("server", [["--cards", "rush"]], indirect=True)
def test_rush_room_one_legend_monster(server, clients):
    c = clients(server)
    join(c, "Rush")
    legends = rush_cards("type&1=1 AND ot&1024=1024 AND type&0x4000=0", 2)
    deck = rush_deck()
    deck[0], deck[1] = legends
    code = rejected(c, deck)
    assert code >> 28 == DECKERROR_LEGEND
    assert code & 0x0FFFFFFF == legends[1]


@pytest.mark.parametrize("server", [["--cards", "rush"]], indirect=True)
def test_rush_duel_uses_three_columns(server, clients):
    host = clients(server)
    join(host, "Host")
    guest = clients(server)
    join(guest, "Guest")
    for c in (host, guest):
        c.update_deck(rush_deck())
        c.send(CTOS_HS_READY)
    time.sleep(0.3)
    host.send(CTOS_HS_START)
    for c, hand in ((host, 1), (guest, 2)):  # scissors vs rock: no draw
        c.recv_until(STOC_DUEL_START)
        c.recv_until(STOC_SELECT_HAND)
        c.send(CTOS_HAND_RESULT_, bytes([hand]))
    chooser = guest  # rock beats scissors
    chooser.recv_until(STOC_SELECT_TP)
    chooser.send(CTOS_TP_RESULT, bytes([1]))
    deadline = time.monotonic() + 10
    while time.monotonic() < deadline:
        p = host.recv_until(STOC_GAME_MSG, timeout=10)
        if p.data[0] == MSG_FIELD_DISABLED:
            (zones,) = struct.unpack_from("<I", p.data, 1)
            assert zones == RUSH_DISABLED_ZONES | (RUSH_DISABLED_ZONES << 16)
            return
    pytest.fail("no MSG_FIELD_DISABLED")


# ---- Official "Clown Crew" cards (expansions/anime.cdb): Anime pool, and the pools Konami printed them in ----
CLOWN_CREW_MAIN = [42759961, 20448151, 83232904]  # Flair, Rehearsal, Malabarisme: printed in the OCG and TCG
CLOWN_CREW_EXTRA = [91237821, 93172951]  # Fiends (Xyz), Meteor (Synchro): OCG and TCG
CLOWN_CREW_CAPPELLO = 19491080  # printed in the OCG only
DECKERROR_OCGONLY = 0x2


def clown_crew_deck(filler, cappello=True):
    """9 (or 12 with Cappello) Clown Crew Main Deck cards, filler up to 40, and 4 Clown Crew Extra Deck cards."""
    cc = CLOWN_CREW_MAIN * 3 + ([CLOWN_CREW_CAPPELLO] * 3 if cappello else [])
    return cc + filler[: 40 - len(cc)] + CLOWN_CREW_EXTRA * 2


def anime_filler():
    """Normal Monsters of the Anime pool."""
    db = sqlite3.connect(os.path.join(ROOT, "expansions", "anime.cdb"))
    rows = db.execute("SELECT id FROM datas WHERE type=17 AND alias=0 AND ot=4 ORDER BY id LIMIT 14").fetchall()
    db.close()
    return ([r[0] for r in rows] * 3)[:40]


def start_duel_with(port, clients, deck):
    host = clients(port)
    join(host, "Host")
    guest = clients(port)
    join(guest, "Guest")
    for c in (host, guest):
        c.update_deck(deck)
        c.send(CTOS_HS_READY)
    time.sleep(0.3)
    host.send(CTOS_HS_START)
    for c in (host, guest):
        c.recv_until(STOC_DUEL_START)
        c.recv_until(STOC_SELECT_HAND)


@pytest.mark.parametrize("server", [["--cards", "ocg"]], indirect=True)
def test_clown_crew_in_ocg_pool(server, clients):
    start_duel_with(server, clients, clown_crew_deck(valid_deck()))


@pytest.mark.parametrize("server", [["--cards", "noexcl"]], indirect=True)
def test_clown_crew_in_ocg_tcg_pool(server, clients):
    start_duel_with(server, clients, clown_crew_deck(valid_deck(), cappello=False))


@pytest.mark.parametrize("server", [["--cards", "tcg"]], indirect=True)
def test_tcg_pool_rejects_ocg_only_clown_crew(server, clients):
    c = clients(server)
    join(c, "TCG")
    code = rejected(c, clown_crew_deck(valid_deck()))
    assert code >> 28 == DECKERROR_OCGONLY
    assert code & 0x0FFFFFFF == CLOWN_CREW_CAPPELLO


@pytest.mark.parametrize("server", [["--cards", "custom"]], indirect=True)
def test_clown_crew_still_in_anime_pool(server, clients):
    start_duel_with(server, clients, clown_crew_deck(anime_filler()))


# ---- New Egyptian God support (expansions/anime.cdb, pre-release IDs): printed in the OCG only ----
EGYPTIAN_GOD_OCG = [100200300, 100457005, 100457006, 100463001]  # Musketeers, Counterattack Hand,
# Lightning Blast, Obelisk the Tormentor, the Pharaoh's Memory


def egyptian_god_deck(filler):
    cards = EGYPTIAN_GOD_OCG * 2
    return cards + filler[: 40 - len(cards)]


@pytest.mark.parametrize("server", [["--cards", "ocg"]], indirect=True)
def test_new_egyptian_god_support_in_ocg_pool(server, clients):
    start_duel_with(server, clients, egyptian_god_deck(valid_deck()))


@pytest.mark.parametrize("server", [["--cards", "tcg"]], indirect=True)
def test_tcg_pool_rejects_ocg_only_egyptian_god_support(server, clients):
    c = clients(server)
    join(c, "TCG")
    code = rejected(c, egyptian_god_deck(valid_deck()))
    assert code >> 28 == DECKERROR_OCGONLY
    assert code & 0x0FFFFFFF in EGYPTIAN_GOD_OCG


@pytest.mark.parametrize("server", [["--cards", "custom"]], indirect=True)
def test_new_egyptian_god_support_still_in_anime_pool(server, clients):
    start_duel_with(server, clients, egyptian_god_deck(anime_filler()))


# ---- "The Great Gallant Bandit" (expansions/anime.cdb): printed in the OCG and the TCG ----
GALLANT_BANDIT = 24203749


@pytest.mark.parametrize("server", [["--cards", "ocg"], ["--cards", "tcg"], ["--cards", "noexcl"]], indirect=True)
def test_gallant_bandit_in_ocg_and_tcg_pools(server, clients):
    start_duel_with(server, clients, [GALLANT_BANDIT] * 3 + valid_deck()[:37])


@pytest.mark.parametrize("server", [["--cards", "custom"]], indirect=True)
def test_gallant_bandit_still_in_anime_pool(server, clients):
    start_duel_with(server, clients, [GALLANT_BANDIT] * 3 + anime_filler()[:37])
