// The menus in a DOM (jsdom): a duel against the computer, story mode with its rewards, the deck
// editor and the character editor, with the game's real exported data (npm run data).
import { test, before } from 'node:test';
import assert from 'node:assert/strict';
import { existsSync, readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { JSDOM } from 'jsdom';
import { CardLibrary } from '../src/cards.js';
import { openStory } from '../src/story.js';
import { menuStrings } from '../src/menutext.js';
import { parseParts } from '../src/avatar.js';

const pub = fileURLToPath(new URL('../public/', import.meta.url));
const have = ['data/game.json', 'data/cards.json', 'data/decks.json', 'data/core.json'].every(f => existsSync(pub + f));
const skip = !have && process.env.XR_REQUIRE_CORE !== '1';
const read = p => JSON.parse(readFileSync(pub + 'data/' + p, 'utf8'));
const parts = parseParts(readFileSync(new URL('../../textures/avatar/parts.conf', import.meta.url), 'utf8'));

let createMenu, game, library, story;
before(async () => {
  const dom = new JSDOM('<!doctype html><body><div id="menu" hidden></div></body>');
  globalThis.window = dom.window;
  globalThis.document = dom.window.document;
  globalThis.Option = dom.window.Option;
  globalThis.Image = dom.window.Image;
  // jsdom draws nothing; the character editor only needs a canvas that takes drawImage.
  dom.window.HTMLCanvasElement.prototype.getContext = () => ({ clearRect() {}, drawImage() {} });
  ({ createMenu } = await import('../src/menu.js'));
  if (!have) return;
  game = read('game.json');
  library = new CardLibrary(game, read('cards.json'), read('core.json'), async p => read(p));
  library.game.bundled = read('decks.json');
  story = openStory(game.story, 'az');
});

const M = menuStrings('az');
function storage() {
  const m = new Map();
  return { getItem: k => (m.has(k) ? m.get(k) : null), setItem: (k, v) => m.set(k, String(v)), removeItem: k => m.delete(k), m };
}
function open(st = storage(), more = {}) {
  const root = document.getElementById('menu');
  const duels = [];
  const arenas = [], monsters = [];
  const sys = id => game.strings.az[id] ?? game.strings.en[id] ?? `#${id}`;
  const menu = createMenu({ root, M, sys, lang: 'az', library, storage: st, story, parts, avatarBase: 'avatar/', onDuel: async s => { duels.push(s); }, onArena: () => arenas.push(st.getItem('ygo-arena')), onMonsters: () => monsters.push(st.getItem('ygo-monsters')), say: () => {}, ...more });
  menu.show('main');
  return { menu, root, duels, arenas, monsters, st, sys };
}
const buttons = root => [...root.querySelectorAll('button')];
const press = (root, label) => {
  const b = buttons(root).find(x => x.textContent === label);
  assert.ok(b, `a button "${label}" in: ${buttons(root).map(x => x.textContent).join(' | ')}`);
  b.click();
};
const settle = () => new Promise(r => setTimeout(r, 0));

test('the main menu has the ways to play, the character and the arena', { skip }, () => {
  const { root, sys } = open();
  assert.deepEqual(buttons(root).map(b => b.textContent), [M.vsComputer, sys(1630), M.deckEditor, M.character, M.arena.title, M.monsters.title]);
  const plain = open(storage(), { onArena: null, onMonsters: null });
  assert.deepEqual(buttons(plain.root).map(b => b.textContent), [M.vsComputer, sys(1630), M.deckEditor, M.character], 'the game app');
});

test('a duel against the computer takes your deck, theirs and the level', { skip }, async () => {
  const { root, duels, st } = open();
  press(root, M.vsComputer);
  const [folder, deck, theirFolder] = root.querySelectorAll('select');
  assert.ok(deck.options.length > 0, 'ready-made decks are offered');
  assert.equal(theirFolder.value, 'random');
  press(root, M.levels[2]);
  assert.equal(st.getItem('ygo-ai-level'), '2');
  press(root, M.start);
  await settle();
  assert.equal(duels.length, 1);
  const s = duels[0];
  assert.equal(s.level, 2);
  assert.equal(s.story, null);
  assert.ok(s.decks[0].main.length > 0 && s.decks[1].main.length >= 40);
  assert.ok(folder.value.startsWith('b'), 'with no deck of your own, a ready-made one');
});

test('story mode: chapters open one by one and the first win gives the rewards', { skip }, async () => {
  const { menu, root, duels, st, sys } = open();
  press(root, sys(1630));
  const chapters = [...root.querySelectorAll('.chapters button')];
  assert.equal(chapters.length, 6);
  assert.deepEqual(chapters.map(b => b.className), ['open', 'locked', 'locked', 'locked', 'locked', 'locked']);
  chapters[1].click();
  assert.equal(root.querySelectorAll('.chapters button').length, 6, 'a locked chapter does not open');
  chapters[0].click();
  assert.match(root.textContent, /Tural/);
  press(root, sys(1631));
  await settle();
  const s = duels.at(-1);
  assert.equal(s.story, 0);
  assert.equal(s.level, 0);
  assert.deepEqual(s.decks[1].main, story.deck(0).main);
  menu.finished(s, false);
  assert.match(root.textContent, new RegExp(sys(1641)));
  assert.equal(st.getItem('ygo-story'), null, 'a loss changes nothing');
  menu.finished(s, true);
  assert.match(root.textContent, new RegExp(sys(1640)));
  assert.match(root.textContent, new RegExp(sys(1645)));
  assert.equal(st.getItem('ygo-story'), '1');
  const saved = JSON.parse(st.getItem('ygo-decks'));
  assert.deepEqual(saved.map(d => `${d.folder}/${d.name}`), ['Story/1 Tural']);
  menu.finished(s, true);
  assert.match(root.textContent, new RegExp(sys(1646)), 'a second win says the reward was given');
  assert.equal(st.getItem('ygo-story'), '1');
  press(root, M.toStory);
  assert.deepEqual([...root.querySelectorAll('.chapters button')].map(b => b.className).slice(0, 2), ['won', 'open']);
});

test('the deck editor builds a deck from the whole card list and keeps it', { skip }, async () => {
  const { root, st } = open();
  press(root, M.deckEditor);
  press(root, M.editor.searchTab);
  const search = root.querySelector('input[type=search]');
  search.value = 'Dark Magician';
  search.dispatchEvent(new window.Event('input'));
  await new Promise(r => setTimeout(r, 260));
  const row = [...root.querySelectorAll('.card-row')].find(r => r.querySelector('b').textContent === library.text(46986414, 'az').name);
  assert.ok(row, 'Dark Magician is found');
  const shown = library.playable().map(c => c.code);
  assert.ok(shown.includes(46986414) && !shown.includes(36996508) && !shown.includes(46986415), 'once, without its alternate artworks');
  const rows = () => [...root.querySelectorAll('.card-row')].filter(r => r.querySelector('b').textContent === library.text(46986414, 'az').name);
  const plus = () => [...rows()[0].querySelectorAll('button')].find(b => b.textContent === '+');
  for (let i = 0; i < 4; ++i) plus().click();
  assert.match(root.textContent, new RegExp(M.editor.reasons.copies), 'no fourth copy');
  assert.match(root.querySelector('.problems').textContent, /40 ilə 60/);
  press(root, M.editor.save);
  const saved = JSON.parse(st.getItem('ygo-decks'));
  assert.equal(saved.length, 1);
  assert.deepEqual(saved[0].main, [46986414, 46986414, 46986414]);
  press(root, M.editor.deckTab);
  assert.match(root.textContent, /3×/);
});

test('the character editor keeps the story rewards locked until they are won', { skip }, async () => {
  const st = storage();
  st.setItem('ygo-avatar', '0,0,0,0,0,0,0,0');
  const { root } = open(st);
  press(root, M.character);
  const row = name => [...root.querySelectorAll('.avatar-row')].find(r => r.firstChild.textContent === name);
  const disk = () => row(game.strings.az[1567]);
  // Disk options go 0..6; option 6 waits for chapter 5.
  for (let i = 0; i < 6; ++i) disk().querySelectorAll('button')[1].click();
  assert.equal(disk().querySelector('.count').textContent, '1 / 7', 'from 6 it went round to 0, skipping the flame disk');
  assert.match(root.textContent, /5\. fəsli/);
  const stand = () => row('Postament');
  stand().querySelectorAll('button')[1].click();
  stand().querySelectorAll('button')[1].click();
  stand().querySelectorAll('button')[1].click();
  assert.equal(stand().querySelector('.count').textContent, game.strings.az[1581], 'silver and gold are skipped');
  st.setItem('ygo-story', '6');
  press(root, game.strings.az[1572]);
  press(root, M.character);
  for (let i = 0; i < 4; ++i) stand().querySelectorAll('button')[1].click();
  assert.equal(stand().querySelector('.count').textContent, game.strings.az[1589], 'gold once the story is won');
  press(root, game.strings.az[1571]);
  assert.equal(st.getItem('ygo-stand'), '4');
  assert.match(st.getItem('ygo-avatar'), /^\d+(,\d+){7}$/);
});

test('the arena screen keeps the arena picked and shows it at once', { skip }, () => {
  const { root, st, arenas } = open();
  press(root, M.arena.title);
  const on = () => [...root.querySelectorAll('.arenas button.on')].map(b => b.textContent);
  assert.deepEqual(on(), [M.arena.names.random], 'a new one for every duel, until one is picked');
  assert.equal(root.querySelectorAll('.arenas img').length, 5);
  press(root, M.arena.names.ice);
  assert.deepEqual(on(), [M.arena.names.ice]);
  assert.deepEqual(arenas, ['ice']);
  press(root, M.back);
  press(root, M.arena.title);
  assert.deepEqual(on(), [M.arena.names.ice]);
  press(root, M.arena.names.random);
  assert.equal(st.getItem('ygo-arena'), 'random');
});

test('the monsters screen keeps 3D monsters or cards only and tells the table', { skip }, () => {
  const { root, st, monsters } = open();
  press(root, M.monsters.title);
  const on = () => [...root.querySelectorAll('.arenas button.on')].map(b => b.textContent);
  assert.deepEqual(on(), [M.monsters.names['3d']], 'the monsters, until something is picked');
  assert.equal(root.querySelectorAll('.arenas img').length, 2);
  press(root, M.monsters.names.cards);
  assert.deepEqual(on(), [M.monsters.names.cards]);
  assert.equal(st.getItem('ygo-monsters'), 'cards');
  press(root, M.back);
  press(root, M.monsters.title);
  assert.deepEqual(on(), [M.monsters.names.cards]);
  press(root, M.monsters.names['3d']);
  assert.deepEqual(monsters, ['cards', '3d']);
});
