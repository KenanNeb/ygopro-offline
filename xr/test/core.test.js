// Plays the first turns of a real duel in the rules engine built to WebAssembly, with the two
// sample decks and the game's own card scripts. Needs public/core/ocgcore.mjs (xr/core/build.sh)
// and public/data/core.json (npm run data); skipped when they are missing, unless
// XR_REQUIRE_CORE=1 is set, as it is in CI.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { existsSync, readFileSync } from 'node:fs';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { loadCore, makeAnswerer, botCommand, openPlaces, PROCESSOR, LOCATION, PHASE, IDLE, POS } from '../src/core.js';

const pub = fileURLToPath(new URL('../public/', import.meta.url));
const modulePath = pub + 'core/ocgcore.mjs';
const have = existsSync(modulePath) && existsSync(pub + 'data/core.json') && existsSync(pub + 'data/game.json');
const required = process.env.XR_REQUIRE_CORE === '1';

if (required && !have) {
  test('the rules engine build is present', () => {
    assert.fail('public/core/ocgcore.mjs or public/data/*.json is missing');
  });
}

// Runs the engine to the next choice that needs a real decision. Passes on chains, says no to
// optional effects, puts cards in the first free zone and summons face-up in Attack Position.
function advance(duel) {
  for (let i = 0; i < 200; ++i) {
    const t = duel.run();
    switch (t) {
      case PROCESSOR.SELECT_CHAIN: duel.respond(-1); break;
      case PROCESSOR.SELECT_YESNO:
      case PROCESSOR.SELECT_EFFECTYN: duel.respond(0); break;
      case PROCESSOR.SELECT_POSITION: duel.respond(POS.FACEUP_ATTACK); break;
      case PROCESSOR.SELECT_PLACE: {
        const p = duel.waitingPlayer();
        const seq = duel.freeZone(p, LOCATION.MZONE);
        duel.respondBytes([p, LOCATION.MZONE, Math.max(seq, 0)]);
        break;
      }
      default: return t;
    }
  }
  throw new Error('no decision reached');
}

test('the rules engine plays the opening turns of a duel', { skip: !have && !required }, async () => {
  const { default: createOcgcore } = await import(pathToFileURL(modulePath).href);
  const coreData = JSON.parse(readFileSync(pub + 'data/core.json', 'utf8'));
  const game = JSON.parse(readFileSync(pub + 'data/game.json', 'utf8'));
  const errors = [];
  const core = await loadCore(createOcgcore, coreData, {
    onMessage: (type, text) => { if (type === 1) errors.push(text); },
  });
  const [a, b] = game.decks;
  const duel = core.newDuel({ seed: 7, decks: [a, b] });

  // turn 1: player 0, Main Phase 1, both hands dealt, no draw on the first turn
  let t = advance(duel);
  let s = duel.state();
  assert.equal(t, PROCESSOR.SELECT_IDLECMD);
  assert.equal(s.turn, 1);
  assert.equal(s.turnPlayer, 0);
  assert.equal(s.phase, PHASE.MAIN1);
  assert.deepEqual(s.lp, [8000, 8000]);
  assert.equal(duel.count(0, LOCATION.HAND), 5);
  assert.equal(duel.count(1, LOCATION.HAND), 5);
  assert.equal(duel.count(0, LOCATION.DECK), a.main.length - 5);
  assert.equal(duel.count(1, LOCATION.DECK), b.main.length - 5);
  assert.equal(duel.count(0, LOCATION.EXTRA), a.extra.length);
  assert.equal(s.toBattle, false, 'no Battle Phase on the first turn');

  let summoned = 0;
  for (let turn = 1; turn <= 4; ++turn) {
    s = duel.state();
    assert.equal(t, PROCESSOR.SELECT_IDLECMD, `turn ${turn} reaches Main Phase 1`);
    assert.equal(s.turn, turn);
    assert.equal(s.turnPlayer, (turn - 1) % 2);
    const p = s.turnPlayer;
    if (turn > 1) assert.ok(duel.count(p, LOCATION.HAND) >= 1, 'the turn player drew');
    if (turn <= 2 && s.summonable > 0) { // an empty field: no Tribute Summons yet
      const before = duel.count(p, LOCATION.MZONE);
      duel.respond((0 << 16) | IDLE.SUMMON);
      t = advance(duel);
      if (duel.count(p, LOCATION.MZONE) > before) ++summoned;
    }
    assert.equal(t, PROCESSOR.SELECT_IDLECMD, 'back in Main Phase 1 after the summon');
    duel.respond(IDLE.TO_END);
    t = advance(duel);
  }
  assert.ok(summoned >= 1, 'at least one monster was Normal Summoned');
  assert.equal(duel.state().turn, 5);
  assert.deepEqual(errors, [], 'no script errors');
  duel.end();
});

async function setup() {
  const { default: createOcgcore } = await import(pathToFileURL(modulePath).href);
  const coreData = JSON.parse(readFileSync(pub + 'data/core.json', 'utf8'));
  const game = JSON.parse(readFileSync(pub + 'data/game.json', 'utf8'));
  const errors = [];
  const core = await loadCore(createOcgcore, coreData, {
    onMessage: (type, text) => { if (type === 1) errors.push(text); },
  });
  return { core, game, errors };
}

test('two computer players play a duel to the end or to turn 12', { skip: !have && !required }, async () => {
  const { core, game, errors } = await setup();
  const problems = [];
  for (const seed of [1, 2, 3]) {
    const duel = core.newDuel({ seed, decks: game.decks.slice(0, 2) });
    const memo = {};
    const recent = [];
    const answer = makeAnswerer();
    let unanswered = 0, steps = 0, problem = null;
    for (; steps < 5000; ++steps) {
      const t = duel.run();
      if (t === 0) break;
      const st = duel.state();
      const w = duel.waitInfo();
      recent.push(`t${st.turn} ph${st.phase} p${duel.waitingPlayer()} c${t}${duel.retried ? ' retry' : ''} a[${w.args.join(',')}] s${w.selectCount}/${w.unselectCount}/${w.chainCount}/${w.optionCount}`);
      if (recent.length > 40) recent.shift();
      if (st.turn > 12) break;
      if (t === PROCESSOR.SELECT_IDLECMD || t === PROCESSOR.SELECT_BATTLECMD) {
        const move = botCommand(duel, t, memo);
        recent[recent.length - 1] += ` -> ${JSON.stringify(move)}`;
      } else {
        const r = answer(duel, t);
        if (r === 'unsupported') ++unanswered;
        if (r === 'stuck') { problem = `no answer to choice ${t} was accepted`; break; }
      }
    }
    const s = duel.state();
    if (!problem && steps >= 5000) problem = 'the duel kept going without reaching a turn';
    if (!problem && !(duel.ended || s.turn > 12)) problem = `stopped at turn ${s.turn}`;
    if (duel.ended) assert.ok([0, 1, 2].includes(duel.winner), 'the engine names a winner');
    console.log(`seed ${seed}: ${duel.ended ? `won by player ${duel.winner + 1}` : 'stopped'} at turn ${s.turn}, LP ${s.lp.join('/')}, ${steps} choices, ${unanswered} unanswered${problem ? ', ' + problem : ''}`);
    if (problem) {
      console.log(recent.join('\n'));
      problems.push(`seed ${seed}: ${problem}`);
    }
    duel.end();
  }
  assert.deepEqual(problems, []);
  assert.deepEqual(errors, [], 'no script errors');
});

test('open places follow the flag of SELECT_PLACE', () => {
  // everything closed except own Monster Zone 2 and opponent's Spell & Trap Zone 0
  const flag = ~((1 << 2) | (1 << 24)) >>> 0;
  assert.deepEqual(openPlaces(0, flag), [[0, LOCATION.MZONE, 2], [1, LOCATION.SZONE, 0]]);
  assert.deepEqual(openPlaces(1, flag), [[1, LOCATION.MZONE, 2], [0, LOCATION.SZONE, 0]]);
});

test('a rules-engine duel against the computer through the table interface', { skip: !have && !required }, async () => {
  const { RulesGame } = await import('../src/rules.js');
  const { core, game, errors } = await setup();
  const info = new Map(Object.values(game.cards).map(c => [c.code, c]));
  const [a, b] = game.decks;
  const g = new RulesGame(core, [a, b], info, { seed: 11, bot: true });
  const total = a.main.length + a.extra.length + b.main.length + b.extra.length;
  assert.equal(g.placements().length, total, 'every card is on the table');
  assert.equal(g.turn, 1);
  assert.equal(g.waitingFor, 0, 'player 1 chooses first');
  assert.equal(g.side(0).hand.length, 5);
  assert.equal(g.phase, 2, 'Main Phase 1');
  for (const uid of g.side(0).hand) assert.ok(info.has(g.card(uid).code), 'hand cards have data');

  const summonable = g.side(0).hand.map(uid => [uid, g.cardActions(uid).find(x => x.key === 'summon')]).find(([, x]) => x);
  if (summonable) {
    g.perform(summonable[1].response);
    assert.equal(g.side(0).mzone.filter(x => x !== null).length, 1, 'the monster is on the field');
    assert.equal(g.side(0).hand.length, 4);
  }
  const end = g.phaseActions().find(x => x.key === 'endTurn');
  assert.ok(end, 'the turn can be ended');
  const events = g.perform(end.response);
  assert.equal(g.turn, 3, 'the computer played turn 2 and it is player 1 again');
  assert.equal(g.waitingFor, 0);
  assert.ok(events.some(e => e.type === 'bot'), 'the computer did something in its turn');
  assert.deepEqual(errors, []);
});
