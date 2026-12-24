// The phone apps' duels: every card comes from the exported parts (src/cards.js), and the computer
// opponent is the desktop client's (gframe/duel_ai.cpp) built into the rules engine. Needs the
// WebAssembly build and the exported data, like core.test.js; skipped without them unless
// XR_REQUIRE_CORE=1.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { existsSync, readFileSync } from 'node:fs';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { loadCore } from '../src/core.js';
import { CardLibrary, promptCode } from '../src/cards.js';
import { RulesGame, readCommand } from '../src/rules.js';
import { defaultPicks } from '../src/prompt.js';
import { PromptView, describeText, promptStrs } from '../src/promptui.js';
import { strings } from '../src/i18n.js';
import { openStory } from '../src/story.js';
import { PROCESSOR } from '../src/core.js';

const pub = fileURLToPath(new URL('../public/', import.meta.url));
const have = ['core/ocgcore.mjs', 'data/core.json', 'data/game.json', 'data/cards.json', 'data/decks.json'].every(f => existsSync(pub + f));
const required = process.env.XR_REQUIRE_CORE === '1';
const skip = !have && !required;
const read = p => JSON.parse(readFileSync(pub + 'data/' + p, 'utf8'));

let setup = null;
async function open() {
  if (setup) return setup;
  const game = read('game.json');
  const library = new CardLibrary(game, read('cards.json'), read('core.json'), async p => read(p));
  const { default: createOcgcore } = await import(pathToFileURL(pub + 'core/ocgcore.mjs').href);
  const errors = [];
  const core = await loadCore(createOcgcore, library.core, { onMessage: (t, text) => { if (t === 1) errors.push(text); } });
  setup = { game, library, core, errors, story: openStory(game.story, 'az'), bundled: read('decks.json') };
  return setup;
}

// Plays one duel to the end with the computer on both sides. Returns the winner (0, 1, or null for
// a draw or a duel that ran too long) and whether a computer gave up.
function computerDuel(core, decks, levels, seed) {
  const duel = core.newDuel({ seed, decks });
  const ais = [core.newOpponent(levels[0], seed * 3 + 1), core.newOpponent(levels[1], seed * 3 + 2)];
  let gaveUp = false;
  for (let steps = 0; steps < 30000; ++steps) {
    const t = duel.run();
    if (t === 0) break;
    const p = duel.waitingPlayer();
    if (!ais[p].answer(duel, p)) { gaveUp = true; break; }
  }
  const winner = duel.ended && (duel.winner === 0 || duel.winner === 1) ? duel.winner : null;
  duel.end();
  ais.forEach(a => a.free());
  return { winner, gaveUp };
}

test('every card of the game is in the catalog, with its texts in parts', { skip }, async () => {
  const { library } = await open();
  assert.ok(library.info.size > 20000, `${library.info.size} cards`);
  const dm = library.info.get(46986414);
  assert.equal(dm.name, 'Dark Magician');
  assert.equal(dm.desc, '', 'texts load when needed');
  await library.loadTexts([46986414]);
  assert.match(dm.desc, /wizard/i);
  assert.ok(library.text(46986414, 'az').name, 'Azerbaijani name');
  assert.ok(library.playable().every(c => !(c.type & 0x4000)), 'no tokens to put in a deck');
});

test('a story deck gets its scripts before the duel, and the engine finds them all', { skip }, async () => {
  const { library, core, story } = await open();
  const decks = [story.deck(0), story.deck(5)];
  const r = await library.prepareDuel(decks);
  assert.ok(r.scripts > 40, `${r.scripts} scripts`);
  core.missingScripts.clear();
  const result = computerDuel(core, decks, [1, 1], 7);
  assert.equal(result.gaveUp, false);
  assert.deepEqual([...core.missingScripts].filter(n => /^c\d+\.lua$/.test(n) && library.info.has(Number(n.slice(1, -4))) && library.core.scripts[n] === undefined), [], 'no card script was missing');
});

test('the computer opponent finishes duels at each level, and a higher level wins more', { skip }, async () => {
  const { library, core, story } = await open();
  const decks = [];
  for (let i = 0; i < 6; ++i) decks.push(story.deck(i));
  await library.prepareDuel(decks);
  const score = { '2-0': [0, 0], '1-0': [0, 0] };
  for (const [hi, lo] of [[2, 0], [1, 0]]) {
    for (let round = 0; round < 12; ++round) {
      const a = decks[round % 6], b = decks[(round + 3) % 6];
      // The stronger computer plays each side in turn, with the same decks.
      const strongFirst = round % 2 === 0;
      const r = computerDuel(core, strongFirst ? [a, b] : [b, a], strongFirst ? [hi, lo] : [lo, hi], 100 + round);
      assert.equal(r.gaveUp, false, `levels ${hi}/${lo} round ${round}: a computer gave up`);
      if (r.winner === null) continue;
      const strongWon = (r.winner === 0) === strongFirst;
      score[`${hi}-${lo}`][strongWon ? 0 : 1]++;
    }
  }
  assert.ok(score['2-0'][0] > score['2-0'][1], `hard against easy: ${score['2-0']}`);
  assert.ok(score['1-0'][0] > score['1-0'][1], `medium against easy: ${score['1-0']}`);
});

test('a duel against the computer in the game: its moves are told by name, and it ends', { skip }, async () => {
  const { library, core, bundled } = await open();
  const mine = bundled.decks.find(d => d.n.startsWith('Seto Kaiba - Battle City'));
  const theirs = bundled.decks.find(d => d.n.startsWith('Joey Wheeler - Battle City'));
  const decks = [{ main: mine.m, extra: mine.x }, { main: theirs.m, extra: theirs.x }];
  await library.prepareDuel(decks);
  for (const level of [0, 1, 2]) {
    const g = new RulesGame(core, decks, library.info, { seed: 40 + level, bot: true, opponent: core.newOpponent(level, level + 1) });
    assert.equal(g.opponentLevel, level);
    const moves = [];
    let turn = -1, done = 0;
    for (let i = 0; i < 6000 && !g.ended; ++i) {
      let events;
      if (g.state.turn !== turn) { turn = g.state.turn; done = 0; }
      if (g.prompt) events = g.answer(defaultPicks(g.prompt));
      else if (g.waitingFor >= 0) {
        // The player plays a few cards a turn, then moves on to the next phase.
        const active = [...g.activeCards()];
        const acts = active.length && done++ < 4 ? g.cardActions(active[0]) : [];
        const phase = g.phaseActions();
        if (acts.length) events = g.perform(acts[0].response);
        else if (phase.length) events = g.perform(phase[phase.length - 1].response);
        else break;
      } else break;
      for (const e of events) if (e.type === 'bot') moves.push(e);
    }
    assert.ok(g.ended, `level ${level}: the duel ended`);
    assert.ok(!g.stuck, `level ${level}: not stuck`);
    assert.ok(moves.length > 0, `level ${level}: the computer made moves`);
    for (const m of moves) assert.ok(['summon', 'spsummon', 'reposition', 'mset', 'sset', 'activate', 'attack'].includes(m.kind) && m.code > 0, JSON.stringify(m));
    g.duel.end();
    g.opponent.free();
  }
});

test('an anime card\'s buttons say what they do: Enemy Controller shows its arrows and letters', { skip }, async () => {
  const { library, core } = await open();
  const ENEMY_CONTROLLER = 511000604, MONSTER = 14898066; // the anime card; Vorse Raider, a Level 4 monster
  const decks = [ENEMY_CONTROLLER, MONSTER].map(code => ({ main: Array(40).fill(code), extra: [] }));
  await library.prepareDuel(decks);
  const g = new RulesGame(core, decks, library.info, { seed: 5, bot: true, opponent: core.newOpponent(1, 1) });
  const T = strings('en');
  const describe = d => describeText(d, {
    system: () => undefined, fallback: n => `#${n}`, cardCode: c => promptCode(library.info, c),
    cardName: c => library.text(c, 'en').name, cardStrs: c => library.info.get(c)?.strs,
  });
  let labels = null;
  for (let i = 0; i < 400 && !g.ended && !labels; ++i) {
    if (g.prompt?.kind === 'option') {
      labels = new PromptView(g.prompt, { T, viewer: 0, cardName: c => library.text(c, 'en').name, describe }).buttons().map(b => b.label);
    } else if (g.prompt) g.answer(defaultPicks(g.prompt));
    else if (g.waitingFor >= 0) {
      const play = [...g.activeCards()].flatMap(id => g.cardActions(id)).find(a => a.key === 'activate');
      const phase = g.phaseActions();
      g.perform((play ?? phase[phase.length - 1]).response);
    } else break;
  }
  g.duel.end();
  g.opponent.free();
  assert.deepEqual(labels, ['↑', '←', '↓', '→', 'A', 'B', 'C', 'Start']);
  // the words of the buttons come with the card in every language of the game
  const card = library.info.get(ENEMY_CONTROLLER);
  for (const lang of ['az', 'ru', 'tr']) assert.notEqual(promptStrs(card, lang)[7], 'Start', lang);
});

test('readCommand names the move of a Main Phase or Battle Phase answer', () => {
  const lists = [[{ code: 10 }], [{ code: 20 }, { code: 21 }], [], [], [], []];
  const bytes = v => [v & 0xff, (v >> 8) & 0xff, (v >> 16) & 0xff, (v >>> 24) & 0xff];
  assert.deepEqual(readCommand(PROCESSOR.SELECT_IDLECMD, bytes((1 << 16) | 1), lists), { kind: 'spsummon', code: 21 });
  assert.equal(readCommand(PROCESSOR.SELECT_IDLECMD, bytes(7), lists), null, 'end of turn');
  assert.deepEqual(readCommand(PROCESSOR.SELECT_BATTLECMD, bytes(1), [[], [{ code: 5 }]]), { kind: 'attack', code: 5 });
});
