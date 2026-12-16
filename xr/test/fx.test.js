import { test } from 'node:test';
import assert from 'node:assert/strict';
import { snapshot, changes, soundsFor, dropIntent, dropAnswer } from '../src/fx.js';
import { LOCATION } from '../src/core.js';

// A table with the read interface the duel classes share.
function table(cards, lp = [8000, 8000], turn = 1, phase = 4) {
  return {
    turn, phase,
    side: p => ({ lp: lp[p] }),
    card: uid => cards.find(c => c.uid === uid),
    placements: () => cards.map(c => ({ uid: c.uid, player: c.player, zone: c.zone, index: c.index ?? 0 })),
  };
}

test('moves become cues: summon, set, activate, destroy, draw', () => {
  const before = snapshot(table([
    { uid: 1, player: 0, zone: 'hand', faceUp: true },
    { uid: 2, player: 0, zone: 'hand', faceUp: true },
    { uid: 3, player: 0, zone: 'hand', faceUp: true },
    { uid: 4, player: 1, zone: 'mzone', faceUp: true },
    { uid: 5, player: 0, zone: 'deck' },
  ]));
  const after = snapshot(table([
    { uid: 1, player: 0, zone: 'mzone', faceUp: true },
    { uid: 2, player: 0, zone: 'mzone', faceUp: false, defense: true },
    { uid: 3, player: 0, zone: 'szone', faceUp: true },
    { uid: 4, player: 1, zone: 'grave', faceUp: true },
    { uid: 5, player: 0, zone: 'hand', faceUp: true },
  ]));
  assert.deepEqual(changes(before, after).map(c => [c.kind, c.uid]), [['summon', 1], ['set', 2], ['activate', 3], ['destroy', 4], ['draw', 5]]);
});

test('flips, position changes, LP, turn and phase', () => {
  const before = snapshot(table([{ uid: 1, player: 0, zone: 'mzone', faceUp: false, defense: true }, { uid: 2, player: 1, zone: 'mzone', faceUp: true }], [8000, 8000], 1, 4));
  const after = snapshot(table([{ uid: 1, player: 0, zone: 'mzone', faceUp: true, defense: true }, { uid: 2, player: 1, zone: 'mzone', faceUp: true, defense: true }], [8000, 7000], 1, 8));
  assert.deepEqual(changes(before, after), [
    { kind: 'flip', uid: 1, player: 0 }, { kind: 'position', uid: 2, player: 1 }, { kind: 'damage', player: 1, amount: 1000 }, { kind: 'phase' },
  ]);
  const next = snapshot(table([], [8500, 7000], 2, 1));
  assert.deepEqual(changes(after, next), [{ kind: 'gain', player: 0, amount: 500 }, { kind: 'turn' }]);
  assert.deepEqual(changes(null, next), []);
});

test('from the Extra Deck or Graveyard is a Special Summon; each sound plays once', () => {
  const before = snapshot(table([{ uid: 1, player: 0, zone: 'extra' }, { uid: 2, player: 0, zone: 'grave', faceUp: true }]));
  const after = snapshot(table([{ uid: 1, player: 0, zone: 'emz', faceUp: true }, { uid: 2, player: 0, zone: 'mzone', faceUp: true }]));
  const cues = changes(before, after);
  assert.deepEqual(cues.map(c => c.kind), ['spsummon', 'spsummon']);
  assert.deepEqual(soundsFor([...cues, { kind: 'damage' }, { kind: 'turn' }, { kind: 'draw' }, { kind: 'set' }]), ['spsummon', 'damage', 'turn', 'draw']);
});

const acts = keys => keys.map((key, i) => ({ key, response: i }));

test('dropping a card picks the action and the zone it was dropped on', () => {
  assert.deepEqual(dropIntent(acts(['mset', 'summon']), { player: 0, zone: 'mzone', index: 3 }, 0), { action: { key: 'summon', response: 1 }, place: [0, LOCATION.MZONE, 3] });
  assert.equal(dropIntent(acts(['mset', 'summon']), { player: 0, zone: 'mzone', index: 3 }, 0, { setFirst: true }).action.key, 'mset');
  assert.deepEqual(dropIntent(acts(['sset', 'activate']), { player: 0, zone: 'field', index: 0 }, 0).place, [0, LOCATION.SZONE, 5]);
  assert.equal(dropIntent(acts(['summon']), { player: 0, zone: 'szone', index: 1 }, 0), null);
  assert.deepEqual(dropIntent(acts(['attack']), { player: 1, zone: 'mzone', index: 0, uid: 9 }, 0), { action: { key: 'attack', response: 0 }, target: 9 });
  assert.equal(dropIntent(acts(['attack']), { player: 0, zone: 'grave', index: 0 }, 0), null);
  assert.equal(dropIntent([], { player: 0, zone: 'mzone', index: 0 }, 0), null);
});

test('the next question is answered from the drop when it fits', () => {
  const place = { kind: 'place', count: 1, places: [[0, LOCATION.MZONE, 1], [0, LOCATION.MZONE, 3]] };
  assert.deepEqual(dropAnswer(place, { place: [0, LOCATION.MZONE, 3] }), [[0, LOCATION.MZONE, 3]]);
  assert.equal(dropAnswer(place, { place: [0, LOCATION.MZONE, 2] }), undefined);
  const target = { kind: 'cards', min: 1, max: 1, cards: [{ id: 4 }, { id: 9 }] };
  assert.deepEqual(dropAnswer(target, { target: 9 }), [1]);
  assert.equal(dropAnswer(target, { target: 7 }), undefined);
  assert.equal(dropAnswer(null, { target: 9 }), undefined);
});
