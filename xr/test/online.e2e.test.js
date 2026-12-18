// Two browser players play a whole duel on the real server, over WebSocket. Runs only when
// YGOPRO_SERVER names the server binary (CI builds it; see .github/workflows/build.yml) and
// YGOPRO_TEST_DECK names a JSON file with the decks: a list of card codes legal on that server,
// { main, extra }, two such decks in a list, or the app's game.json (its two sample decks).
// Skipped without them, unless YGOPRO_E2E_REQUIRED is set (as in CI), when it fails instead.
//
//   YGOPRO_SERVER=bin/release/ygopro_server YGOPRO_TEST_DECK=deck.json node --test xr/test/online.e2e.test.js
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { existsSync, readFileSync } from 'node:fs';
import { createServer } from 'node:net';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { Connection } from '../src/net.js';
import { RemoteGame } from '../src/remote.js';
import { LIST, IDLE, BATTLE, PROCESSOR } from '../src/core.js';
import { defaultPicks } from '../src/prompt.js';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
const SERVER = process.env.YGOPRO_SERVER;
const DECK = process.env.YGOPRO_TEST_DECK;
const GAME_JSON = path.join(ROOT, 'xr', 'public', 'data', 'game.json');
const CARDS = existsSync(GAME_JSON) ? new Map(Object.values(JSON.parse(readFileSync(GAME_JSON, 'utf8')).cards).map(c => [c.code, c])) : new Map();
const skip = !SERVER || !DECK || typeof WebSocket === 'undefined';

function freePort() {
  return new Promise((resolve, reject) => {
    const s = createServer();
    s.listen(0, '127.0.0.1', () => { const { port } = s.address(); s.close(() => resolve(port)); });
    s.on('error', reject);
  });
}

async function waitForPort(url, ms = 20000) {
  const end = Date.now() + ms;
  while (Date.now() < end) {
    const ok = await new Promise(resolve => {
      const ws = new WebSocket(url);
      ws.onopen = () => { ws.close(); resolve(true); };
      ws.onerror = () => resolve(false);
    });
    if (ok) return;
    await new Promise(r => setTimeout(r, 200));
  }
  throw new Error('server did not open its port');
}

// Plays one side with a simple plan: summon a monster a turn, use what it can, attack with
// everything, end the turn; every other choice gets its default answer.
function autoplay(game, hand) {
  const memo = { turn: -1, summons: 0, attacks: 0, tried: new Set(), retries: 0 };
  let busy = false;
  const step = () => {
    busy = false;
    if (game.ended || game.waitingFor !== 0) return;
    if (game.prompt) {
      const p = game.prompt;
      memo.retries = game.rejected ? memo.retries + 1 : 0;
      if (memo.retries > 40) throw new Error(`the server keeps refusing: ${JSON.stringify(p).slice(0, 400)}`);
      let picks = p.kind === 'rps' ? hand : defaultPicks(p);
      if (p.kind === 'name') picks = p.codes[memo.retries % p.codes.length];
      game.answer(picks);
      return;
    }
    if (game.state.turn !== memo.turn) { memo.turn = game.state.turn; memo.summons = 0; memo.attacks = 0; memo.tried.clear(); }
    if (game.waiting === PROCESSOR.SELECT_IDLECMD) {
      const summon = game.list(LIST.SUMMON);
      if (summon.length && memo.summons < 1) { memo.summons++; game.perform(IDLE.SUMMON); return; }
      // Then the effects and Spell/Trap Cards it can use, each once a turn.
      for (const [kind, cmd] of [[LIST.ACTIVATE, IDLE.ACTIVATE], [LIST.SSET, IDLE.SSET]]) {
        const list = game.list(kind);
        const i = list.findIndex(e => !memo.tried.has(`${kind}:${e.id}:${e.desc}`));
        if (i >= 0 && memo.tried.size < 8) { memo.tried.add(`${kind}:${list[i].id}:${list[i].desc}`); game.perform((i << 16) | cmd); return; }
      }
      const acts = game.phaseActions().map(a => a.key);
      if (acts.includes('toBattle') && game.state.turn > 1) { game.perform(IDLE.TO_BATTLE); return; }
      game.perform(IDLE.TO_END);
      return;
    }
    if (game.waiting === PROCESSOR.SELECT_BATTLECMD) {
      const attackers = game.list(LIST.ATTACK);
      const i = attackers.findIndex(a => !memo.tried.has(`attack:${a.id}`));
      if (i >= 0 && memo.attacks < 5) { memo.tried.add(`attack:${attackers[i].id}`); memo.attacks++; game.perform((i << 16) | BATTLE.ATTACK); return; }
      game.perform(game.state.toEnd ? BATTLE.TO_END : BATTLE.TO_MAIN2);
    }
  };
  game.listen(() => { if (!busy) { busy = true; setImmediate(step); } });
}

function player(url, name, deck, hand) {
  return new Promise((resolve, reject) => {
    let game;
    const conn = new Connection(url, {
      onOpen: () => game.start(),
      onPacket: (type, data) => game.receive(type, data),
      onClose: () => game.disconnected(),
    });
    game = new RemoteGame(CARDS, { name, deck, send: b => conn.send(b) });
    autoplay(game, hand);
    if (process.env.E2E_DEBUG) {
      let last = Date.now();
      let retries = 0;
      game.listen(() => {
        last = Date.now();
        if (game.rejected && game.prompt && ++retries % 50 === 1) console.log(name, 'rejected', retries, JSON.stringify(game.prompt).slice(0, 600), [...game.lastSelect.slice(0, 40)].join(','));
      });
      const t = setInterval(() => {
        if (game.result) { clearInterval(t); return; }
        if (process.env.E2E_DEBUG === '2' && Date.now() % 3000 < 1000) console.log(name, 'tick', game.state.turn, game.waitingFor, game.waiting, game.prompt?.kind, game.lobby.stage, game.lastSelect?.[0]);
        if (Date.now() - last > 4000) {
          console.log(name, JSON.stringify({ waitingFor: game.waitingFor, waiting: game.waiting, prompt: game.prompt, commands: !!game.commands, last: game.lastSelect && [...game.lastSelect.slice(0, 24)], rejected: game.rejected, turn: game.state.turn }));
          last = Date.now();
        }
      }, 1000);
      t.unref();
    }
    game.listen(() => {
      if (game.lobby.error && game.lobby.error !== 'disconnected') reject(new Error(`${name}: ${game.lobby.error} ${game.lobby.errorCode ?? ''}`));
      if (game.result) resolve({ game, conn });
    });
  });
}

const counts = (g, p) => {
  const s = g.side(p);
  return { extra: s.extra.length, szone: s.szone.filter(x => x !== null).length, hand: s.hand.length, deck: s.deck.length, grave: s.grave.length, banished: s.banished.length, monsters: s.mzone.filter(x => x !== null).length, lp: s.lp };
};

test('the online duel test has what it needs', { skip: !process.env.YGOPRO_E2E_REQUIRED }, () => {
  assert.ok(SERVER && DECK, 'YGOPRO_SERVER and YGOPRO_TEST_DECK are set');
  assert.equal(typeof WebSocket, 'function', 'this Node.js has WebSocket');
});

test('two browser players finish a duel on the server', { skip, timeout: 180000 }, async () => {
  // A list of codes, or { main, extra }, or two such decks in a list of two.
  let read = JSON.parse(readFileSync(DECK, 'utf8'));
  if (read && Array.isArray(read.decks)) read = read.decks;
  const asDeck = d => (Array.isArray(d) ? { main: d, extra: [] } : { main: d.main, extra: d.extra ?? [] });
  const decks = Array.isArray(read) && read.length === 2 && typeof read[0] === 'object' ? read.map(asDeck) : [asDeck(read), asDeck(read)];
  const port = await freePort();
  const extraArgs = (process.env.YGOPRO_SERVER_ARGS ?? '').split(' ').filter(Boolean);
  const proc = spawn(path.resolve(ROOT, SERVER), ['--port', String(port), '--once', '--lp', '3000', ...extraArgs], { cwd: ROOT, stdio: 'ignore' });
  try {
    const url = `ws://127.0.0.1:${port}`;
    await waitForPort(url);
    const a = player(url, 'Ana', decks[0], 1);
    await new Promise(r => setTimeout(r, 300));
    const b = player(url, 'Bəy', decks[1], 2);
    const [ra, rb] = await Promise.all([a, b]);
    const ga = ra.game, gb = rb.game;
    assert.equal(ga.lobby.host, true);
    assert.equal(ga.lobby.opponent, 'Bəy');
    assert.equal(gb.lobby.opponent, 'Ana');
    assert.ok(ga.state.turn >= 2, 'the duel lasted more than one turn');
    // Both sides agree on who won and on what is where.
    assert.notEqual(ga.result.winner, null);
    assert.equal(ga.result.winner, 1 - gb.result.winner);
    assert.deepEqual(counts(ga, 0), counts(gb, 1));
    assert.deepEqual(counts(ga, 1), counts(gb, 0));
    const loser = ga.result.winner === 0 ? 1 : 0;
    assert.ok(ga.state.lp[loser] === 0 || ga.side(loser).deck.length === 0, 'the loser is out of LP or cards');
    // Cards in the Graveyard are face-up for both players.
    for (const p of [0, 1]) assert.deepEqual(ga.side(p).grave.map(u => ga.card(u).code), gb.side(1 - p).grave.map(u => gb.card(u).code));
    // Face-up monsters show the same card on both sides.
    for (const [g, other, p] of [[ga, gb, 0], [gb, ga, 0]]) {
      g.side(p).mzone.forEach((uid, i) => {
        if (uid === null) return;
        const mine = g.card(uid), theirs = other.card(other.side(1 - p).mzone[i]);
        if (mine.faceUp) assert.equal(theirs.code, mine.code);
      });
    }
    if (process.env.E2E_DEBUG) console.log(JSON.stringify({ turn: ga.state.turn, result: ga.result, a0: counts(ga, 0), a1: counts(ga, 1), b0: counts(gb, 0), b1: counts(gb, 1), me: [ga.me, gb.me] }));
    ra.conn.close();
    rb.conn.close();
  } finally {
    proc.kill();
  }
});
