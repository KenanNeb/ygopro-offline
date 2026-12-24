"""The built-in computer opponent, through the same server code as the in-game "Bot" duel.

The server is started with --ai; a scripted human joins, plays a passive deck of normal monsters
(always ends its turn) and the computer has to play a whole duel against it and win.

Run from the repository root:
    YGOPRO_SERVER=path/to/ygopro_server pytest tools/tests/test_ai_opponent.py -v
"""
import os
import struct
import subprocess
import sys
import time

import pytest

sys.path.insert(0, os.path.dirname(__file__))
from ygo_client import (  # noqa: E402
    CTOS_HAND_RESULT, CTOS_HS_READY, CTOS_HS_START, STOC_HS_PLAYER_CHANGE, STOC_HS_PLAYER_ENTER,
    STOC_JOIN_GAME, STOC_TYPE_CHANGE, YgoClient, parse_player_enter,
)
from test_lan import ROOT, free_port, server_binary, valid_deck, wait_for_port  # noqa: E402

CTOS_RESPONSE = 0x1
CTOS_TP_RESULT = 0x4
CTOS_SURRENDER = 0x14
STOC_GAME_MSG = 0x1
STOC_SELECT_HAND = 0x3
STOC_SELECT_TP = 0x4
STOC_CHANGE_SIDE = 0x7
STOC_TIME_LIMIT = 0x18
STOC_DUEL_END = 0x16
CTOS_TIME_CONFIRM = 0x15
PLAYERCHANGE_READY = 0x9

MSG_RETRY = 1
MSG_START = 4
MSG_WIN = 5
MSG_SELECT_BATTLECMD = 10
MSG_SELECT_IDLECMD = 11
MSG_SELECT_EFFECTYN = 12
MSG_SELECT_YESNO = 13
MSG_SELECT_OPTION = 14
MSG_SELECT_CARD = 15
MSG_SELECT_CHAIN = 16
MSG_SELECT_PLACE = 18
MSG_SELECT_POSITION = 19
MSG_SELECT_TRIBUTE = 20
MSG_SELECT_DISFIELD = 24
MSG_SORT_CARD = 25
MSG_SELECT_UNSELECT_CARD = 26
MSG_SUMMONING = 60
MSG_SPSUMMONING = 62
MSG_ATTACK = 110

AI_DECK = os.path.join("deck", "Anime - Duel Monsters", "Seto Kaiba - Battle City - Deck.ydk")

# The duels are dealt from fixed seeds, so a failure can be played again with the same --seed.
WHOLE_DUELS = [("easy", 5), ("medium", 17), ("hard", 5)]
# Here the computer draws the anime Final Attack Orders. It used to play it, which left 3 cards in its Deck,
# and lost because it could not draw any more.
FINAL_ATTACK_ORDERS_DUELS = [("easy", 20), ("medium", 19)]
MATCH_SEED = 1


def start_server(*extra):
    port = free_port()
    proc = subprocess.Popen([server_binary(), "--port", str(port), "--once", *extra], cwd=ROOT,
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    wait_for_port(port)
    return proc, port


def stop_server(proc):
    proc.terminate()
    try:
        proc.wait(5)
    except subprocess.TimeoutExpired:
        proc.kill()


def int32(v):
    return struct.pack("<i", v)


def passive_answer(msg):
    """The scripted human: never acts, ends every turn, discards when it has to.
    Returns None for a question it does not know (the test then gives up)."""
    t = msg[0]
    if t == MSG_SELECT_IDLECMD:
        # the message ends with to_bp, to_ep, can_shuffle
        to_bp, to_ep = msg[-3], msg[-2]
        return int32(7 if to_ep else 6 if to_bp else 7)
    if t == MSG_SELECT_BATTLECMD:
        to_m2, to_ep = msg[-2], msg[-1]
        return int32(3 if to_ep else 2 if to_m2 else 3)
    if t == MSG_SELECT_CHAIN:
        return int32(-1)
    if t in (MSG_SELECT_YESNO, MSG_SELECT_EFFECTYN, MSG_SELECT_OPTION):
        return int32(0)
    if t in (MSG_SELECT_CARD, MSG_SELECT_TRIBUTE):
        least = max(1, msg[3])
        return bytes([least] + list(range(least)))
    if t == MSG_SELECT_UNSELECT_CARD:
        return int32(-1) if msg[2] else bytes([1, 0])
    if t == MSG_SELECT_POSITION:
        positions = msg[6]
        return int32(positions & -positions)
    if t in (MSG_SELECT_PLACE, MSG_SELECT_DISFIELD):
        # a zone whose bit is clear: own monster, own spell/trap, then the opponent's
        player = msg[1]
        (flag,) = struct.unpack_from("<I", msg, 3)
        for bit in range(32):
            if not flag & (1 << bit) and bit % 16 < 13 and bit % 16 not in (5, 6, 7):
                side = player if bit < 16 else 1 - player
                b = bit % 16
                return bytes([side, 0x04, b]) if b < 8 else bytes([side, 0x08, b - 8])
        return None
    if t == MSG_SORT_CARD:
        return bytes([0xff])
    return None


def join_ai_room(port, deck):
    human = YgoClient("127.0.0.1", port, timeout=10)
    human.send_player_info("Human")
    human.join()
    human.recv_until(STOC_JOIN_GAME)
    assert human.recv_until(STOC_TYPE_CHANGE).data[0] & 0x10, "the human is the host"
    # the computer takes the second seat by itself
    while True:
        name, pos = parse_player_enter(human.recv_until(STOC_HS_PLAYER_ENTER))
        if pos == 1:
            break
    assert name == "Computer"
    # ... and gets ready with its own deck
    while True:
        status = human.recv_until(STOC_HS_PLAYER_CHANGE, timeout=10).data[0]
        if status == (1 << 4) | PLAYERCHANGE_READY:
            break
    human.update_deck(deck)
    human.send(CTOS_HS_READY)
    time.sleep(0.3)
    human.send(CTOS_HS_START)
    return human


def play(human, time_limit=150):
    """Plays the duel to its end. Returns (winner seen from the duel, human's player id, events)."""
    deadline = time.monotonic() + time_limit
    me = None
    events = {"summons": [], "attacks": []}
    unknown = []
    while time.monotonic() < deadline:
        p = human._read_packet(deadline)
        if p is None:
            break
        if p.type == STOC_SELECT_HAND:
            human.send(CTOS_HAND_RESULT, bytes([1]))
        elif p.type == STOC_SELECT_TP:
            human.send(CTOS_TP_RESULT, bytes([0]))  # let the computer go first
        elif p.type == STOC_DUEL_END:
            break
        elif p.type == STOC_GAME_MSG and p.data:
            msg = p.data
            t = msg[0]
            if t == MSG_WIN:
                return msg[1], me, events, unknown
            if t in (MSG_SUMMONING, MSG_SPSUMMONING) and len(msg) >= 9:
                events["summons"].append(msg[5])  # controller
            elif t == MSG_ATTACK and len(msg) >= 2:
                events["attacks"].append(msg[1])
            elif t == MSG_RETRY:
                pytest.fail("the server refused an answer of the scripted human")
            elif t >= MSG_SELECT_BATTLECMD and t <= 26:
                me = msg[1]
                answer = passive_answer(msg)
                if answer is None:
                    unknown.append(t)
                    human.send(CTOS_SURRENDER)
                else:
                    human.send(CTOS_RESPONSE, answer)
    pytest.fail(f"the duel did not end within {time_limit}s (summons {events['summons']}, "
                f"attacks {events['attacks']})")


@pytest.mark.parametrize("level,seed", WHOLE_DUELS + FINAL_ATTACK_ORDERS_DUELS)
def test_computer_plays_a_whole_duel(level, seed):
    if not os.path.isfile(os.path.join(ROOT, AI_DECK)):
        pytest.skip("AI deck not found")
    proc, port = start_server("--ai", level, "--ai-deck", AI_DECK, "--time", "0", "--seed", str(seed))
    try:
        human = join_ai_room(port, valid_deck())
        try:
            winner, me, events, unknown = play(human)
        finally:
            human.close()
    finally:
        stop_server(proc)
    assert me is not None, "the human was never asked anything"
    computer = 1 - me
    # a question the scripted human cannot answer makes it give up; the computer must have
    # played by then anyway
    assert computer in events["summons"], "the computer never summoned"
    assert computer in events["attacks"], "the computer never attacked"
    assert winner == computer, "the computer lost to a player that never acts"


def test_ai_options_are_checked():
    for args, text in ((["--ai", "impossible", "--ai-deck", AI_DECK], "unknown AI level"),
                       (["--ai", "hard"], "needs --ai-deck"),
                       (["--ai", "hard", "--ai-deck", "no/such/deck.ydk"], "cannot read"),
                       (["--ai", "hard", "--ai-deck", AI_DECK, "--mode", "tag"], "single and match")):
        r = subprocess.run([server_binary(), "--port", str(free_port()), *args], cwd=ROOT,
                           capture_output=True, text=True, timeout=30)
        assert r.returncode == 1, args
        assert text in r.stderr, (args, r.stderr)


def test_match_with_time_limit():
    """Match mode with a turn timer: the computer confirms its timer, keeps its deck between
    duels and plays its turn; the human gives up each duel on its first own turn."""
    if not os.path.isfile(os.path.join(ROOT, AI_DECK)):
        pytest.skip("AI deck not found")
    proc, port = start_server("--ai", "hard", "--ai-deck", AI_DECK, "--mode", "match", "--time", "180",
                              "--seed", str(MATCH_SEED))
    wins = []
    summons = []
    deck = valid_deck()
    try:
        human = join_ai_room(port, deck)
        try:
            me = None
            deadline = time.monotonic() + 120
            while time.monotonic() < deadline:
                p = human._read_packet(deadline)
                if p is None:
                    break
                if p.type == STOC_SELECT_HAND:
                    human.send(CTOS_HAND_RESULT, bytes([1]))
                elif p.type == STOC_SELECT_TP:
                    human.send(CTOS_TP_RESULT, bytes([0]))
                elif p.type == STOC_CHANGE_SIDE:
                    human.update_deck(deck)
                elif p.type == STOC_TIME_LIMIT:
                    if me is not None and p.data[0] == me:
                        human.send(CTOS_TIME_CONFIRM)
                elif p.type == STOC_DUEL_END:
                    break
                elif p.type == STOC_GAME_MSG and p.data:
                    msg = p.data
                    t = msg[0]
                    if t == MSG_START:
                        me = msg[1] & 0xf
                    elif t == MSG_WIN:
                        wins.append(msg[1] != me)
                    elif t in (MSG_SUMMONING, MSG_SPSUMMONING) and len(msg) >= 9 and me is not None:
                        summons.append(msg[5] != me)
                    elif t == MSG_SELECT_IDLECMD:
                        human.send(CTOS_SURRENDER)
                    elif MSG_SELECT_BATTLECMD <= t <= 26:
                        answer = passive_answer(msg)
                        human.send(CTOS_RESPONSE, answer if answer is not None else int32(0))
        finally:
            human.close()
    finally:
        stop_server(proc)
    assert wins == [True, True], f"the computer should win the match 2-0 by surrender, got {wins}"
    assert any(summons), "the computer never summoned on its turns"
