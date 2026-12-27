// The online duel's view of the table, fed with packets shaped like the game server's, so it
// runs without a server. The full two-player duel against the real server is in
// online.e2e.test.js.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { RemoteGame, MSG, trivialPicks, declarable } from '../src/remote.js';
import { CTOS, STOC, PacketSplitter, utf16 } from '../src/net.js';
import { LOCATION, IDLE, LIST } from '../src/core.js';

// Builds message bytes: numbers are u8 unless given as ['u16', x] / ['u32', x] / ['i32', x].
function bytes(...parts) {
  const out = [];
  for (const p of parts) {
    if (Array.isArray(p)) {
      const [kind, x] = p;
      const n = kind === 'u16' ? 2 : 4;
      for (let i = 0; i < n; ++i) out.push((x >>> (8 * i)) & 0xff);
    } else if (p instanceof Uint8Array) out.push(...p);
    else out.push(p & 0xff);
  }
  return Uint8Array.from(out);
}
const u16 = x => ['u16', x], u32 = x => ['u32', x];

function setup({ me = 0, deck = [5, 5], extra = [1, 0] } = {}) {
  const sent = [];
  const split = new PacketSplitter();
  const cards = new Map([[100, { code: 100, type: 0x11 }], [200, { code: 200, type: 0x21 }], [300, { code: 300, type: 0x4011 }]]);
  const game = new RemoteGame(cards, { name: 'Ana', deck: { main: [100, 100], extra: [200] }, send: b => sent.push(...split.push(b)) });
  const msg = (...parts) => game.receive(STOC.GAME_MSG, bytes(...parts));
  const start = () => msg(MSG.START, me, 5, ['i32', 8000], ['i32', 8000], u16(deck[0]), u16(extra[0]), u16(deck[1]), u16(extra[1]));
  return { game, sent, msg, start, types: () => sent.map(p => p.type) };
}

test('joining a room sends the name, the deck and ready, and the host starts the duel', () => {
  const { game, types, sent } = setup();
  game.start();
  assert.deepEqual(types(), [CTOS.PLAYER_INFO, CTOS.JOIN_GAME]);
  game.receive(STOC.JOIN_GAME, bytes(u32(0), 5, 0, 5, 0, 0, 0, 0, 0, ['i32', 4000], 5, 1, u16(180)));
  assert.equal(game.lobby.stage, 'room');
  assert.equal(game.state.lp[0], 4000);
  game.receive(STOC.TYPE_CHANGE, bytes(0x10));
  assert.equal(game.lobby.host, true);
  assert.deepEqual(types().slice(2), [CTOS.UPDATE_DECK, CTOS.HS_READY]);
  game.receive(STOC.HS_PLAYER_CHANGE, bytes(0x09));
  game.receive(STOC.HS_PLAYER_ENTER, bytes(utf16('Bəy'), 1));
  assert.equal(game.lobby.opponent, 'Bəy');
  assert.equal(types().length, 4, 'no start before the opponent is ready');
  game.receive(STOC.HS_PLAYER_CHANGE, bytes(0x19));
  assert.equal(types()[4], CTOS.HS_START);
  game.receive(STOC.HS_PLAYER_CHANGE, bytes(0x19));
  assert.equal(types().length, 5, 'start is sent once');
  game.receive(STOC.SELECT_HAND, new Uint8Array(0));
  assert.equal(game.prompt.kind, 'rps');
  game.answer(2);
  assert.deepEqual([sent[5].type, ...sent[5].data], [CTOS.HAND_RESULT, 2]);
  game.receive(STOC.SELECT_TP, new Uint8Array(0));
  assert.equal(game.prompt.textKey, 'goFirst');
  game.answer(true);
  assert.deepEqual([sent[6].type, ...sent[6].data], [CTOS.TP_RESULT, 1]);
});

test('a full room and a refused deck show as errors', () => {
  const { game } = setup();
  game.receive(STOC.TYPE_CHANGE, bytes(0x07));
  assert.equal(game.lobby.error, 'full');
  const g2 = setup().game;
  g2.receive(STOC.ERROR_MSG, bytes(2, 0, 0, 0, u32(12345)));
  assert.equal(g2.lobby.error, 'deck');
  assert.equal(g2.lobby.errorCode, 12345);
});

test('when the engine calls this player 1, every player number is turned around', () => {
  const { game, msg, start, types } = setup({ me: 1, deck: [4, 6], extra: [0, 2] });
  start();
  assert.equal(game.side(0).deck.length, 6);
  assert.equal(game.side(0).extra.length, 2);
  assert.equal(game.side(1).deck.length, 4);
  msg(MSG.NEW_TURN, 1);
  assert.equal(game.state.turnPlayer, 0);
  msg(MSG.DRAW, 1, 1, u32(100));
  assert.equal(game.side(0).hand.length, 1);
  assert.equal(game.side(0).deck.length, 5);
  game.receive(STOC.TIME_LIMIT, bytes(1, 0, u16(170)));
  assert.equal(types().at(-1), CTOS.TIME_CONFIRM);
  game.receive(STOC.TIME_LIMIT, bytes(0, 0, u16(170)));
  assert.equal(types().filter(t => t === CTOS.TIME_CONFIRM).length, 1, 'no confirm for the opponent\'s clock');
  msg(MSG.WIN, 1, 0);
  assert.equal(game.winner(), 0);
});

test('Main Phase choices become card actions, and summoning moves the card to the field', () => {
  const { game, msg, start, sent } = setup();
  start();
  msg(MSG.DRAW, 0, 1, u32(100));
  const uid = game.side(0).hand[0];
  // summon list: the drawn card; nothing else; can go to Battle Phase and end the turn
  msg(MSG.SELECT_IDLECMD, 0, 1, u32(100), 0, LOCATION.HAND, 0, 0, 0, 0, 0, 0, 1, 1, 0);
  assert.deepEqual(game.list(LIST.SUMMON).map(e => e.id), [uid]);
  assert.ok(game.activeCards().has(uid));
  const acts = game.cardActions(uid);
  assert.deepEqual(acts.map(a => a.key), ['summon']);
  assert.deepEqual(game.phaseActions().map(a => a.key), ['toBattle', 'endTurn']);
  game.perform(acts[0].response);
  const last = sent.at(-1);
  assert.equal(last.type, CTOS.RESPONSE);
  assert.equal(new DataView(last.data.buffer, last.data.byteOffset).getUint32(0, true), (0 << 16) | IDLE.SUMMON);
  assert.deepEqual(game.cardActions(uid), [], 'nothing more until the engine asks again');
  msg(MSG.MOVE, u32(100), 0, LOCATION.HAND, 0, 0, 0, LOCATION.MZONE, 2, 0x1, u32(0));
  assert.equal(game.side(0).hand.length, 0);
  assert.equal(game.side(0).mzone[2], uid);
  assert.equal(game.card(uid).faceUp, true);
  assert.equal(game.card(uid).code, 100);
});

test('Xyz materials go under the monster and leave from under it', () => {
  const { game, msg, start } = setup({ deck: [5, 5], extra: [1, 0] });
  start();
  msg(MSG.MOVE, u32(200), 0, LOCATION.EXTRA, 0, 0xa, 0, LOCATION.MZONE, 0, 0x1, u32(0));
  msg(MSG.DRAW, 0, 1, u32(100));
  msg(MSG.MOVE, u32(100), 0, LOCATION.HAND, 0, 0, 0, LOCATION.MZONE | LOCATION.OVERLAY, 0, 0, u32(0));
  const host = game.side(0).mzone[0];
  assert.equal(game.card(host).overlays, 1);
  msg(MSG.MOVE, u32(100), 0, LOCATION.MZONE | LOCATION.OVERLAY, 0, 0, 0, LOCATION.GRAVE, 0, 0x1, u32(0));
  assert.equal(game.card(host).overlays, 0);
  assert.equal(game.side(0).grave.length, 1);
});

test('a zone pick is sent with the engine\'s player numbers', () => {
  const { game, msg, start, sent } = setup({ me: 1 });
  start();
  // every zone closed but this player's Main Monster Zones 1 and 3
  msg(MSG.SELECT_PLACE, 1, 1, u32(~((1 << 1) | (1 << 3)) >>> 0));
  assert.equal(game.prompt.kind, 'place');
  assert.deepEqual(game.prompt.places, [[0, LOCATION.MZONE, 1], [0, LOCATION.MZONE, 3]]);
  game.answer([[0, LOCATION.MZONE, 3]]);
  assert.deepEqual([...sent.at(-1).data], [1, LOCATION.MZONE, 3]);
});

test('a choice with one answer is answered at once, and asked again after the engine refuses', () => {
  const { game, msg, start, sent } = setup();
  start();
  msg(MSG.SELECT_OPTION, 0, 1, u32(1234));
  assert.equal(game.prompt, null);
  assert.equal(sent.at(-1).type, CTOS.RESPONSE);
  const before = sent.length;
  msg(MSG.RETRY);
  assert.equal(sent.length, before, 'no second automatic answer');
  assert.equal(game.prompt.kind, 'option');
});

test('chain questions read their cards; nothing to chain is answered with no', () => {
  const { game, msg, start, sent } = setup();
  start();
  msg(MSG.SELECT_CHAIN, 0, 0, 0, u32(0), u32(0));
  assert.equal(new DataView(sent.at(-1).data.buffer, sent.at(-1).data.byteOffset).getInt32(0, true), -1);
  msg(MSG.DRAW, 0, 1, u32(100));
  msg(MSG.SELECT_CHAIN, 0, 1, 0, u32(0), u32(0), 0, 0, u32(100), 0, LOCATION.HAND, 0, 0, u32(1600));
  assert.equal(game.prompt.kind, 'chain');
  assert.equal(game.prompt.chains[0].id, game.side(0).hand[0]);
  assert.equal(game.prompt.chains[0].desc, 1600);
});

test('only cards the engine\'s rule allows can be named', () => {
  const PUSH_ISCODE = [100, 0x40000100];
  assert.equal(declarable({ code: 100, type: 0x11 }, PUSH_ISCODE), true);
  assert.equal(declarable({ code: 101, type: 0x11 }, PUSH_ISCODE), false);
  assert.equal(declarable({ code: 300, type: 0x4011 }, [1]), false, 'tokens are never named');
  // "a monster that is not code 100": ISTYPE(1) AND NOT ISCODE(100)
  const ops = [1, 0x40000102, 100, 0x40000100, 0x40000007, 0x40000004];
  assert.equal(declarable({ code: 200, type: 0x21 }, ops), true);
  assert.equal(declarable({ code: 100, type: 0x11 }, ops), false);
  assert.equal(declarable({ code: 400, type: 0x2 }, ops), false);
});

test('trivial picks', () => {
  assert.equal(trivialPicks({ kind: 'chain', chains: [] }), -1);
  assert.equal(trivialPicks({ kind: 'chain', chains: [{}] }), undefined);
  assert.deepEqual(trivialPicks({ kind: 'cards', cards: [{}, {}], min: 2, max: 2, cancelable: false }), [0, 1]);
  assert.equal(trivialPicks({ kind: 'cards', cards: [{}, {}], min: 1, max: 2, cancelable: false }), undefined);
});

test('a lost connection ends the duel', () => {
  const { game } = setup();
  game.disconnected();
  assert.equal(game.lobby.error, 'disconnected');
  assert.equal(game.ended, true);
});

test('an equip card is on its monster until it leaves the field, whichever player the engine calls me', () => {
  for (const me of [0, 1]) {
    const { game, msg, start } = setup({ me });
    start();
    msg(MSG.MOVE, u32(100), 1 - me, LOCATION.DECK, 0, 0, 1 - me, LOCATION.MZONE, 3, 0x1, u32(0));
    msg(MSG.MOVE, u32(200), me, LOCATION.DECK, 0, 0, me, LOCATION.SZONE, 1, 0x5, u32(0));
    assert.deepEqual(game.equips, []);
    msg(MSG.EQUIP, me, LOCATION.SZONE, 1, 0, 1 - me, LOCATION.MZONE, 3, 0);
    const equip = { uid: game.side(0).szone[1], target: game.side(1).mzone[3] };
    assert.ok(Number.isInteger(equip.uid) && Number.isInteger(equip.target));
    assert.deepEqual(game.equips, [equip]);
    msg(MSG.MOVE, u32(200), me, LOCATION.SZONE, 1, 0x5, me, LOCATION.GRAVE, 0, 0x1, u32(0));
    assert.deepEqual(game.equips, []);
    // The same card set again is on nothing.
    msg(MSG.MOVE, u32(200), me, LOCATION.GRAVE, 0, 0x1, me, LOCATION.SZONE, 1, 0x8, u32(0));
    assert.deepEqual(game.equips, []);
  }
});
