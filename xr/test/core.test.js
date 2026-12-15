// Plays the first turns of a real duel in the rules engine built to WebAssembly, with the two
// sample decks and the game's own card scripts. Needs public/core/ocgcore.mjs (xr/core/build.sh)
// and public/data/core.json (npm run data); skipped when they are missing, unless
// XR_REQUIRE_CORE=1 is set, as it is in CI.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { existsSync, readFileSync } from 'node:fs';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { loadCore, PROCESSOR, LOCATION, PHASE, IDLE, POS } from '../src/core.js';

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
