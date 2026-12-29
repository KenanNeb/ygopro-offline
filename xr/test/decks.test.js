import { test } from 'node:test';
import assert from 'node:assert/strict';
import { DeckStore, deckProblems, addCard, copiesLeft, duelCode, sortDeck, formatYdk } from '../src/decks.js';
import { parseYdk } from '../src/net.js';

const MON = 0x21, SPELL = 0x2, TRAP = 0x4, FUSION = 0x41, TOKEN = 0x4011;
const info = new Map([
  [1, { code: 1, alias: 0, type: MON, level: 4, name: 'Alpha' }],
  [2, { code: 2, alias: 0, type: SPELL, level: 0, name: 'Pot' }],
  [3, { code: 3, alias: 0, type: TRAP, level: 0, name: 'Hole' }],
  [4, { code: 4, alias: 0, type: FUSION, level: 8, name: 'Fused' }],
  [5, { code: 5, alias: 0, type: TOKEN, level: 1, name: 'Token' }],
  [11, { code: 11, alias: 1, type: MON, level: 4, name: 'Alpha (art)' }],
  [6, { code: 6, alias: 0, type: MON, level: 7, name: 'Big' }],
]);

const fakeStorage = () => { const m = new Map(); return { getItem: k => m.get(k) ?? null, setItem: (k, v) => m.set(k, String(v)), m }; };

test('an alternate artwork counts as its card', () => {
  assert.equal(duelCode(info.get(11)), 1);
  assert.equal(duelCode({ code: 100, alias: 5000 }), 100, 'a far alias is a different card');
});

test('the deck rules of the desktop client', () => {
  const ok = { main: Array(40).fill(2), extra: [4] };
  const problems = deckProblems(ok, info).map(p => p.kind);
  assert.deepEqual(problems, ['copies'], '40 copies of one card');
  const main = [];
  for (let i = 0; i < 40; ++i) main.push([1, 2, 3, 6][i % 4]);
  assert.deepEqual(deckProblems({ main: main.slice(0, 12), extra: [] }, info), [{ kind: 'main-count', count: 12 }]);
  assert.deepEqual(deckProblems({ main: [1, 1, 11, 1, 2, 2, 2, 3, 3, 3, 6, 6, 6, ...Array(27).fill(999)], extra: [] }, info).map(p => p.kind), ['copies', 'unknown']);
  assert.deepEqual(deckProblems({ main: [4, 1, 1, 2, 2, 2, 3, 3, 3, 6, 6, 6, ...Array(28).fill(1)].slice(0, 12), extra: [1] }, info).map(p => p.kind), ['main-count', 'not-main', 'not-extra']);
  assert.deepEqual(deckProblems({ main: [1, 1, 5], extra: Array(16).fill(4) }, info).map(p => p.kind), ['main-count', 'extra-count', 'not-main', 'copies']);
  assert.deepEqual(deckProblems({ main: [2, 2], extra: [] }, info, { 2: 1 }).map(p => p.kind), ['main-count', 'banlist']);
});

test('adding a card puts it in its part and keeps to the limits', () => {
  const d = { main: [], extra: [] };
  assert.equal(addCard(d, info.get(1), info), 'main');
  assert.equal(addCard(d, info.get(4), info), 'extra');
  assert.equal(addCard(d, info.get(5), info), 'token');
  assert.equal(addCard(d, info.get(11), info), 'main');
  assert.equal(addCard(d, info.get(1), info), 'main');
  assert.equal(addCard(d, info.get(1), info), 'copies');
  assert.equal(copiesLeft(d, info.get(2), info, { 2: 1 }), 1);
  assert.equal(addCard(d, info.get(2), info, { 2: 1 }), 'main');
  assert.equal(addCard(d, info.get(2), info, { 2: 1 }), 'copies');
  const full = { main: Array(60).fill(3), extra: Array(15).fill(4) };
  assert.equal(addCard(full, info.get(6), info), 'main-full');
  assert.equal(addCard(full, info.get(4), info, {}), 'copies');
});

test('sorting puts monsters first, highest level first', () => {
  assert.deepEqual(sortDeck([3, 2, 1, 6], info), [6, 1, 2, 3]);
});

test('a deck goes out as a .ydk file and comes back the same', () => {
  const d = { main: [1, 2, 3], extra: [4] };
  const back = parseYdk(formatYdk(d));
  assert.deepEqual(back.main, d.main);
  assert.deepEqual(back.extra, d.extra);
});

test('a saved deck gets the IDs that Konami gave its cards since', () => {
  const st = fakeStorage();
  new DeckStore(st).save({ name: 'Old', main: [100200257, 5], extra: [101403051] });
  assert.deepEqual(new DeckStore(st).find('Old').main, [100200257, 5], 'nothing to change without the list');
  const deck = new DeckStore(st, { 100200257: 3837261, 101403051: 58406693 }).find('Old');
  assert.deepEqual([deck.main, deck.extra], [[3837261, 5], [58406693]]);
});

test('the player decks are kept in storage by name and folder', () => {
  const st = fakeStorage();
  const store = new DeckStore(st);
  assert.deepEqual(store.list(), []);
  store.save({ name: 'Mine', main: [1, 2], extra: [4] });
  store.save({ name: '1 Tural', folder: 'Story', main: [3], extra: [] });
  store.save({ name: '  Mine  ', main: [6], extra: [] });
  assert.deepEqual(store.list().map(d => `${d.folder}/${d.name}`), ['/Mine', 'Story/1 Tural']);
  assert.deepEqual(store.find('Mine').main, [6], 'the same name replaces the deck');
  assert.equal(store.freeName('Mine'), 'Mine 2');
  assert.equal(store.freeName('New'), 'New');
  assert.equal(store.save({ name: '  ', main: [] }), null);
  store.remove('Mine');
  assert.deepEqual(store.list().map(d => d.name), ['1 Tural']);
  st.setItem('ygo-decks', 'not json');
  assert.deepEqual(store.list(), []);
  st.setItem('ygo-decks', JSON.stringify([{ name: 'x/y', folder: 'Other', main: [1, -2, 'a'], extra: null }]));
  assert.deepEqual(store.list(), [{ name: 'x y', folder: '', main: [1], extra: [] }]);
});
