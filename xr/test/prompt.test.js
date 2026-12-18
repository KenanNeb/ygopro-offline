// The prompt layer between the rules engine and the screens, checked against a stand-in duel
// that records the answers, so it runs without the WebAssembly build.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { PROCESSOR, LOCATION, POS } from '../src/core.js';
import { readPrompt, answerPrompt, answerTrivial, picksReady, sumReady, defaultPicks, tableSpot, placeSpot, sumValues } from '../src/prompt.js';

function fakeDuel({ type, args = [0, 0, 0, 0], player = 0, cards = [], options = [] }) {
  return {
    sent: [],
    hints: [502, 0],
    codes: [111, 222],
    waitInfo: () => ({ type, args, selectCount: cards.filter(c => c.group === 0).length, unselectCount: cards.filter(c => c.group === 1).length, chainCount: cards.filter(c => c.group === 4).length, optionCount: options.length }),
    waitingPlayer: () => player,
    choiceCards: () => cards,
    choiceOptions: () => options,
    respond(v) { this.sent.push(['i', v]); },
    respondBytes(b) { this.sent.push(['b', [...b]]); },
  };
}

const card = (id, extra = {}) => ({ id, code: 1000 + id, controller: 0, location: LOCATION.MZONE, sequence: id % 5, position: POS.FACEUP_ATTACK, param: 1, group: 0, ...extra });

test('a card choice reads its limits and answers with the picked indices', () => {
  const duel = fakeDuel({ type: PROCESSOR.SELECT_CARD, args: [0 | (1 << 16), 1 | (2 << 16), 0, 0], cards: [card(1), card(2), card(3)] });
  const p = readPrompt(duel, PROCESSOR.SELECT_CARD);
  assert.equal(p.kind, 'cards');
  assert.equal(p.min, 1);
  assert.equal(p.max, 2);
  assert.equal(p.cancelable, true);
  assert.equal(p.hint, 502);
  assert.equal(picksReady(p, []), false);
  assert.equal(picksReady(p, [0, 2]), true);
  assert.equal(picksReady(p, [0, 1, 2]), false);
  answerPrompt(duel, p, [0, 2]);
  answerPrompt(duel, p, null);
  assert.deepEqual(duel.sent, [['b', [2, 0, 2]], ['i', -1]]);
});

test('tributes count how many tributes each card is worth', () => {
  const duel = fakeDuel({ type: PROCESSOR.SELECT_TRIBUTE_P, args: [0, 2 | (2 << 16), 0, 0], cards: [card(1, { param: 2 }), card(2), card(3)] });
  const p = readPrompt(duel, PROCESSOR.SELECT_TRIBUTE_P);
  assert.equal(p.weighted, true);
  assert.equal(picksReady(p, [1]), false);
  assert.equal(picksReady(p, [0]), true, 'one card that counts as two tributes is enough');
  assert.deepEqual(defaultPicks(p), [0]);
});

test('chains: nothing to chain is answered without asking, a forced effect cannot be passed', () => {
  const empty = fakeDuel({ type: PROCESSOR.SELECT_CHAIN });
  assert.equal(answerTrivial(empty, readPrompt(empty, PROCESSOR.SELECT_CHAIN)), true);
  assert.deepEqual(empty.sent, [['i', -1]]);
  const duel = fakeDuel({ type: PROCESSOR.SELECT_CHAIN, cards: [card(1, { group: 4, desc: 16 * 1001, forced: false }), card(2, { group: 4, desc: 0, forced: true })] });
  const p = readPrompt(duel, PROCESSOR.SELECT_CHAIN);
  assert.equal(p.forced, true);
  assert.equal(answerTrivial(duel, p), false);
  assert.equal(defaultPicks(p), 1);
});

test('zones: the open ones are offered and answered as player, location, sequence', () => {
  // Every zone closed except own Main Monster Zone 2 and 4.
  const flag = ~((1 << 2) | (1 << 4)) >>> 0;
  const duel = fakeDuel({ type: PROCESSOR.SELECT_PLACE, args: [0, flag, 1, 0] });
  const p = readPrompt(duel, PROCESSOR.SELECT_PLACE);
  assert.deepEqual(p.places, [[0, LOCATION.MZONE, 2], [0, LOCATION.MZONE, 4]]);
  assert.equal(answerTrivial(duel, p), false);
  answerPrompt(duel, p, [p.places[1]]);
  assert.deepEqual(duel.sent, [['b', [0, LOCATION.MZONE, 4]]]);
  assert.deepEqual(placeSpot([1, LOCATION.MZONE, 3]), { player: 1, zone: 'mzone', index: 3 });
  assert.deepEqual(placeSpot([0, LOCATION.SZONE, 5]), { player: 0, zone: 'field', index: 0 });
  assert.deepEqual(placeSpot([1, LOCATION.MZONE, 5]), { player: -1, zone: 'emz', index: 1 });
  const one = fakeDuel({ type: PROCESSOR.SELECT_PLACE, args: [0, ~(1 << 3) >>> 0, 1, 0] });
  assert.equal(answerTrivial(one, readPrompt(one, PROCESSOR.SELECT_PLACE)), true, 'a single open zone is taken without asking');
});

test('positions come from the upper half of the first argument', () => {
  const duel = fakeDuel({ type: PROCESSOR.SELECT_POSITION, args: [0 | ((POS.FACEUP_ATTACK | POS.FACEDOWN_DEFENSE) << 16), 89631139, 0, 0] });
  const p = readPrompt(duel, PROCESSOR.SELECT_POSITION);
  assert.equal(p.code, 89631139);
  assert.deepEqual(p.positions, [POS.FACEUP_ATTACK, POS.FACEDOWN_DEFENSE]);
});

test('sums: exact totals, cards worth two values, and the cards that are always part of it', () => {
  assert.deepEqual(sumValues(4 | (6 << 16)), [4, 6]);
  const duel = fakeDuel({
    type: PROCESSOR.SELECT_SUM, args: [8, 0, 1, 3], player: 0,
    cards: [card(1, { group: 2, param: 3 }), card(2, { param: 4 }), card(3, { param: 5 }), card(4, { param: 2 | (1 << 16) })],
  });
  const p = readPrompt(duel, PROCESSOR.SELECT_SUM);
  assert.equal(p.exact, true);
  assert.equal(p.must.length, 1);
  assert.equal(sumReady(p, [1]), true, '3 + 5 = 8');
  assert.equal(sumReady(p, [0]), false, '3 + 4 = 7');
  assert.equal(sumReady(p, [0, 2]), true, '3 + 4 + 1 = 8, the last card counting as 1');
  assert.deepEqual(defaultPicks(p), [1]);
  answerPrompt(duel, p, [1]);
  assert.deepEqual(duel.sent, [['b', [2, 0, 1]]]);
  // "At least" sums (Ritual-style): reach the total, and without the smallest card fall short.
  const atLeast = { kind: 'sum', exact: false, acc: 8, must: [], cards: [card(1, { param: 4 }), card(2, { param: 6 }), card(3, { param: 1 })] };
  assert.equal(sumReady(atLeast, [0, 1]), true);
  assert.equal(sumReady(atLeast, [0, 1, 2]), false, 'one card too many');
  assert.equal(sumReady(atLeast, [0]), false);
});

test('sorting answers with each card\'s new place, counters as 16-bit counts', () => {
  const duel = fakeDuel({ type: PROCESSOR.SORT_CARD, cards: [card(1), card(2), card(3)] });
  const p = readPrompt(duel, PROCESSOR.SORT_CARD);
  answerPrompt(duel, p, [2, 0, 1]); // card 2 first, then card 0, then card 1
  answerPrompt(duel, p, null);
  const c = fakeDuel({ type: PROCESSOR.SELECT_COUNTER, args: [0, 0x1009, 3, 0], cards: [card(1, { param: 2 }), card(2, { param: 2 })] });
  const cp = readPrompt(c, PROCESSOR.SELECT_COUNTER);
  assert.deepEqual(defaultPicks(cp), [2, 1]);
  assert.equal(picksReady(cp, [2, 1]), true);
  answerPrompt(c, cp, [2, 1]);
  assert.deepEqual(duel.sent, [['b', [1, 2, 0]], ['b', [0xff]]]);
  assert.deepEqual(c.sent, [['b', [2, 0, 1, 0]]]);
});

test('declaring races or attributes needs exactly the asked number of them', () => {
  const duel = fakeDuel({ type: PROCESSOR.ANNOUNCE_ATTRIB, args: [0 | (1 << 16), 0x24, 0, 0] });
  const p = readPrompt(duel, PROCESSOR.ANNOUNCE_ATTRIB);
  assert.equal(p.family, 'attribute');
  assert.equal(defaultPicks(p), 0x4);
  assert.equal(picksReady(p, 0x24), false);
  assert.equal(picksReady(p, 0x20), true);
});

test('cards of a choice are found on the table', () => {
  assert.deepEqual(tableSpot(card(7, { location: LOCATION.HAND, controller: 1 })), { player: 1, zone: 'hand' });
  assert.deepEqual(tableSpot(card(7, { location: LOCATION.MZONE, sequence: 6, controller: 0 })), { player: -1, zone: 'emz', index: 1 });
  assert.deepEqual(tableSpot(card(7, { location: LOCATION.SZONE, sequence: 5, controller: 1 })), { player: 1, zone: 'field', index: 0 });
  assert.equal(tableSpot(card(7, { location: LOCATION.OVERLAY })), null);
});
