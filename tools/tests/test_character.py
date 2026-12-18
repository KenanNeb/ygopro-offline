"""The duelists' characters are relayed through the server (CTOS_CHARACTER -> STOC_CHARACTER).

Run from the repository root: pytest tools/tests/test_character.py -v
"""
import os
import struct
import sys
import time

import pytest

sys.path.insert(0, os.path.dirname(__file__))
from ygo_client import (  # noqa: E402
    CTOS_CHARACTER, CTOS_HS_READY, CTOS_HS_START, STOC_CHARACTER, STOC_DUEL_START, STOC_SELECT_HAND,
)
from test_lan import clients, join, server, valid_deck  # noqa: E402,F401  (fixtures)


def character(packet):
    pos, cid = struct.unpack("<BB", packet.data[:2])
    return pos, cid


def test_character_relayed_to_other_player(server, clients):
    host = clients(server)
    join(host, "Host")
    guest = clients(server)
    join(guest, "Guest")
    host.send(CTOS_CHARACTER, bytes([1]))
    assert character(guest.recv_until(STOC_CHARACTER)) == (0, 1)


def test_spectator_gets_choices_made_before_it_came(server, clients):
    host = clients(server)
    join(host, "Host")
    guest = clients(server)
    join(guest, "Guest")
    host.send(CTOS_CHARACTER, bytes([1]))
    guest.send(CTOS_CHARACTER, bytes([2]))
    guest.recv_until(STOC_CHARACTER)
    time.sleep(0.2)
    watcher = clients(server)
    join(watcher, "Watcher")
    got = {character(watcher.recv_until(STOC_CHARACTER)) for _ in range(2)}
    assert got == {(0, 1), (1, 2)}


def test_player_without_character_sends_nothing_and_duel_starts(server, clients):
    host = clients(server)
    join(host, "Host")
    guest = clients(server)
    join(guest, "Guest")
    host.send(CTOS_CHARACTER, bytes([1]))
    for c in (host, guest):
        c.update_deck(valid_deck())
        c.send(CTOS_HS_READY)
    time.sleep(0.3)
    host.send(CTOS_HS_START)
    for c in (host, guest):
        c.recv_until(STOC_DUEL_START)
        c.recv_until(STOC_SELECT_HAND)
    # nobody announced a character for slot 1
    with pytest.raises(TimeoutError):
        while True:
            assert character(host.recv_until(STOC_CHARACTER, timeout=1.0))[0] != 1


def test_unknown_character_id_is_relayed_as_none(server, clients):
    host = clients(server)
    join(host, "Host")
    guest = clients(server)
    join(guest, "Guest")
    host.send(CTOS_CHARACTER, bytes([9]))
    assert character(guest.recv_until(STOC_CHARACTER)) == (0, 0)


def test_every_character_has_every_voice_line():
    import json, pathlib
    root = pathlib.Path(__file__).resolve().parents[2]
    lines = json.loads((root / "tools/characters/voice_lines.json").read_text(encoding="utf-8"))["lines"]
    missing = [f"{c}/{lang}/{event}" for c, events in lines.items() for event, langs in events.items()
               for lang in langs if not (root / "characters" / c / "voice" / lang / f"{event}.mp3").is_file()]
    assert not missing, missing


def profile(packet):
    pos, cid, border = struct.unpack("<BBH", packet.data[:4])
    return pos, cid, border


def test_frame_and_rank_badge_relayed(server, clients):
    # border field: low 10 bits frame (n = textures/borders/<n-1>.png), high 6 bits rank badge 1..21
    host = clients(server)
    join(host, "Host")
    guest = clients(server)
    join(guest, "Guest")
    value = 3 | (17 << 10)
    host.send(CTOS_CHARACTER, bytes([1]) + struct.pack("<H", value))
    assert profile(guest.recv_until(STOC_CHARACTER)) == (0, 1, value)


def test_out_of_range_rank_and_frame_are_dropped_separately(server, clients):
    host = clients(server)
    join(host, "Host")
    guest = clients(server)
    join(guest, "Guest")
    host.send(CTOS_CHARACTER, bytes([0]) + struct.pack("<H", 5 | (40 << 10)))  # rank 40 does not exist
    assert profile(guest.recv_until(STOC_CHARACTER)) == (0, 0, 5)
    host.send(CTOS_CHARACTER, bytes([0]) + struct.pack("<H", 1010 | (2 << 10)))  # frame 1010 does not exist
    assert profile(guest.recv_until(STOC_CHARACTER)) == (0, 0, 2 << 10)


AVATAR_NONE = 0xFFFFFFFF


def look(packet):
    assert len(packet.data) >= 8
    return struct.unpack("<BBHI", packet.data[:8])


def test_own_avatar_relayed(server, clients):
    # character 3 is the player's own look from the character editor, 4 bits per part
    host = clients(server)
    join(host, "Host")
    guest = clients(server)
    join(guest, "Guest")
    code = 0x45441403
    host.send(CTOS_CHARACTER, bytes([3]) + struct.pack("<HI", 2, code))
    assert look(guest.recv_until(STOC_CHARACTER)) == (0, 3, 2, code)


def test_older_client_without_avatar_relays_none(server, clients):
    host = clients(server)
    join(host, "Host")
    guest = clients(server)
    join(guest, "Guest")
    host.send(CTOS_CHARACTER, bytes([1]) + struct.pack("<H", 4))
    assert look(guest.recv_until(STOC_CHARACTER)) == (0, 1, 4, AVATAR_NONE)


def test_late_joiner_gets_avatar(server, clients):
    host = clients(server)
    join(host, "Host")
    host.send(CTOS_CHARACTER, bytes([0]) + struct.pack("<HI", 0, 0x11111111))
    time.sleep(0.2)
    guest = clients(server)
    join(guest, "Guest")
    assert look(guest.recv_until(STOC_CHARACTER)) == (0, 0, 0, 0x11111111)


def companion(packet):
    # STOC_Character: pos, id, border, avatar, then the companion monster's card code and its stand
    assert len(packet.data) >= 13
    code, style = struct.unpack("<IB", packet.data[8:13])
    return code, style


def test_companion_relayed(server, clients):
    host = clients(server)
    join(host, "Host")
    guest = clients(server)
    join(guest, "Guest")
    host.send(CTOS_CHARACTER, bytes([1]) + struct.pack("<HIIB", 0, AVATAR_NONE, 89631139, 2))
    assert companion(guest.recv_until(STOC_CHARACTER)) == (89631139, 2)


def test_unknown_stand_is_relayed_as_first(server, clients):
    host = clients(server)
    join(host, "Host")
    guest = clients(server)
    join(guest, "Guest")
    host.send(CTOS_CHARACTER, bytes([1]) + struct.pack("<HIIB", 0, AVATAR_NONE, 40640057, 7))
    assert companion(guest.recv_until(STOC_CHARACTER)) == (40640057, 0)


def test_older_client_without_companion_relays_none(server, clients):
    host = clients(server)
    join(host, "Host")
    guest = clients(server)
    join(guest, "Guest")
    host.send(CTOS_CHARACTER, bytes([3]) + struct.pack("<HI", 2, 0x45441403))
    assert companion(guest.recv_until(STOC_CHARACTER)) == (0, 0)


def test_late_joiner_gets_companion(server, clients):
    host = clients(server)
    join(host, "Host")
    host.send(CTOS_CHARACTER, bytes([0]) + struct.pack("<HIIB", 0, AVATAR_NONE, 46986414, 1))
    time.sleep(0.2)
    guest = clients(server)
    join(guest, "Guest")
    assert companion(guest.recv_until(STOC_CHARACTER)) == (46986414, 1)
