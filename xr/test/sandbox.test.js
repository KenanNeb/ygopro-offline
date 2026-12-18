import { test } from 'node:test';
import assert from 'node:assert/strict';
import { Sandbox, START_HAND, PHASES } from '../src/sandbox.js';
import { TYPE } from '../src/cardtypes.js';

const cards = new Map([
  [1, { code: 1, name: 'Monster', type: TYPE.MONSTER | TYPE.NORMAL, atk: 1000, def: 1000, level: 4 }],
  [2, { code: 2, name: 'Spell', type: TYPE.SPELL }],
  [3, { code: 3, name: 'Trap', type: TYPE.TRAP }],
  [4, { code: 4, name: 'Field', type: TYPE.SPELL | TYPE.FIELD }],
  [5, { code: 5, name: 'Fusion', type: TYPE.MONSTER | TYPE.FUSION }],
]);
const deck = { main: [1, 1, 1, 1, 2, 2, 2, 3, 3, 4], extra: [5] };
const game = (seed = 7) => new Sandbox([deck, deck], cards, seed);
const inHand = (g, p, code) => g.side(p).hand.find(uid => g.card(uid).code === code);
const fromDeck = (g, p, code) => {
  const uid = g.side(p).deck.find(u => g.card(u).code === code) ?? inHand(g, p, code);
  return uid;
};

test('starts with five cards in each hand and the extra deck apart', () => {
  const g = game();
  for (const p of [0, 1]) {
    assert.equal(g.side(p).hand.length, START_HAND);
    assert.equal(g.side(p).deck.length, deck.main.length - START_HAND);
    assert.equal(g.side(p).extra.length, 1);
    assert.equal(g.side(p).lp, 8000);
  }
});

test('the same seed deals the same hands', () => {
  const codes = g => g.side(0).hand.map(u => g.card(u).code);
  assert.deepEqual(codes(game(42)), codes(game(42)));
});

test('monsters go to monster zones, spells and traps to spell zones', () => {
  const g = game();
  const m = fromDeck(g, 0, 1), s = fromDeck(g, 0, 2), f = fromDeck(g, 0, 4);
  assert.equal(g.move(s, { player: 0, zone: 'mzone', index: 0 }).error, 'not-monster');
  assert.equal(g.move(m, { player: 0, zone: 'szone', index: 0 }).error, 'not-spell-trap');
  assert.equal(g.move(m, { player: 0, zone: 'field', index: 0 }).error, 'not-field-spell');
  assert.ok(g.move(m, { player: 0, zone: 'mzone', index: 2 }, { defense: true }).ok);
  assert.ok(g.move(s, { player: 0, zone: 'szone', index: 2 }).ok);
  assert.ok(g.move(f, { player: 0, zone: 'field', index: 0 }).ok);
  assert.deepEqual(g.locate(m), { player: 0, zone: 'mzone', index: 2 });
  assert.equal(g.card(m).defense, true);
});

test('a zone takes one card', () => {
  const g = game();
  const [a, b] = g.side(0).deck.filter(u => g.card(u).code === 1);
  assert.ok(g.move(a, { player: 0, zone: 'mzone', index: 0 }).ok);
  assert.equal(g.move(b, { player: 0, zone: 'mzone', index: 0 }).error, 'occupied');
  assert.ok(g.move(b, { player: -1, zone: 'emz', index: 1 }).ok);
});

test('a trap set from the hand is face-down, and flips', () => {
  const g = game();
  const t = fromDeck(g, 0, 3);
  g.move(t, { player: 0, zone: 'hand' });
  g.move(t, { player: 0, zone: 'szone', index: 0 });
  assert.equal(g.card(t).faceUp, false);
  assert.ok(g.flip(t).ok);
  assert.equal(g.card(t).faceUp, true);
});

test('extra deck cards cannot go to the hand or the main deck', () => {
  const g = game();
  const fusion = g.side(0).extra[0];
  assert.equal(g.move(fusion, { player: 0, zone: 'hand' }).error, 'extra-card');
  assert.ok(g.move(fusion, { player: 0, zone: 'mzone', index: 1 }).ok);
  assert.ok(g.move(fusion, { player: 0, zone: 'extra' }).ok);
});

test('cards go only to their owner\'s piles', () => {
  const g = game();
  const m = g.side(0).hand[0];
  assert.equal(g.move(m, { player: 1, zone: 'grave' }).error, 'not-owner');
  assert.ok(g.move(m, { player: 0, zone: 'grave' }).ok);
});

test('after the end phase the other player draws', () => {
  const g = game();
  const before = g.side(1).hand.length;
  for (let i = 0; i < PHASES.length; i++) g.nextPhase();
  assert.equal(g.turnPlayer, 1);
  assert.equal(g.turn, 2);
  assert.equal(g.phase, 0);
  assert.equal(g.side(1).hand.length, before + 1);
});

test('life points do not go below zero', () => {
  const g = game();
  g.changeLp(1, -9000);
  assert.equal(g.side(1).lp, 0);
});

test('placements lists every card once', () => {
  const g = game();
  const m = g.side(0).hand[0];
  g.move(m, { player: 0, zone: 'grave' });
  const uids = g.placements().map(p => p.uid);
  assert.equal(uids.length, 2 * (deck.main.length + deck.extra.length));
  assert.equal(new Set(uids).size, uids.length);
});

test('drawing from an empty deck fails', () => {
  const g = game();
  while (g.side(0).deck.length) g.draw(0);
  assert.equal(g.draw(0).error, 'deck-empty');
});
