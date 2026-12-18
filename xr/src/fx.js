// What changed on the table between two moments, as cues for animations and sounds, and what
// a card dragged onto a zone should do. Kept apart from the 3D code so it can be tested.
//
//   const before = snapshot(game); ...the duel moves on...; const cues = changes(before, snapshot(game));
//
// A cue is { kind, uid?, player?, amount? } with kind one of: summon, spsummon, set, activate,
// flip, position, destroy, banish, draw, tohand, todeck, damage, gain, turn, phase.
import { LOCATION } from './core.js';

const FIELD = new Set(['mzone', 'szone', 'field', 'emz']);
const MONSTER_ZONES = new Set(['mzone', 'emz']);

export function snapshot(game) {
  const cards = new Map();
  for (const p of game.placements()) {
    const c = game.card(p.uid);
    const owner = p.zone === 'emz' ? c.owner : p.player;
    cards.set(p.uid, { player: owner, zone: p.zone, index: p.index, faceUp: !!c.faceUp, defense: !!c.defense });
  }
  return { cards, lp: [game.side(0).lp, game.side(1).lp], turn: game.turn, phase: game.phase };
}

export function changes(before, after) {
  if (!before) return [];
  const out = [];
  for (const [uid, now] of after.cards) {
    const was = before.cards.get(uid);
    if (!was) {
      if (now.zone === 'hand') out.push({ kind: 'draw', uid, player: now.player });
      else if (FIELD.has(now.zone)) out.push({ kind: MONSTER_ZONES.has(now.zone) ? 'spsummon' : now.faceUp ? 'activate' : 'set', uid, player: now.player });
      continue;
    }
    if (was.zone !== now.zone) {
      const kind = moveKind(was, now);
      if (kind) out.push({ kind, uid, player: now.player });
    } else if (FIELD.has(now.zone)) {
      if (!was.faceUp && now.faceUp) out.push({ kind: 'flip', uid, player: now.player });
      else if (was.defense !== now.defense) out.push({ kind: 'position', uid, player: now.player });
    }
  }
  for (const p of [0, 1]) {
    const d = after.lp[p] - before.lp[p];
    if (d < 0) out.push({ kind: 'damage', player: p, amount: -d });
    else if (d > 0) out.push({ kind: 'gain', player: p, amount: d });
  }
  if (after.turn !== before.turn) out.push({ kind: 'turn' });
  else if (after.phase !== before.phase) out.push({ kind: 'phase' });
  return out;
}

function moveKind(was, now) {
  if (MONSTER_ZONES.has(now.zone)) {
    if (MONSTER_ZONES.has(was.zone)) return null; // moved between monster zones
    if (!now.faceUp) return 'set';
    return was.zone === 'hand' ? 'summon' : 'spsummon';
  }
  if (now.zone === 'szone' || now.zone === 'field') return now.faceUp ? 'activate' : 'set';
  if (now.zone === 'grave') return 'destroy';
  if (now.zone === 'banished') return 'banish';
  if (now.zone === 'hand') return was.zone === 'deck' ? 'draw' : 'tohand';
  if (now.zone === 'deck' || now.zone === 'extra') return 'todeck';
  return null;
}

// The sound for each cue (see sound.js); cues without one stay silent.
export const CUE_SOUND = {
  summon: 'summon', spsummon: 'spsummon', set: 'set', activate: 'activate', flip: 'flip', position: 'flip',
  destroy: 'destroy', banish: 'banish', draw: 'draw', tohand: 'draw', todeck: 'shuffle',
  damage: 'damage', gain: 'gain', turn: 'turn', phase: 'phase', attack: 'attack',
};

// The few sounds worth playing for one batch of cues: the same sound once, at most four.
export function soundsFor(cues) {
  const out = [];
  for (const c of cues) {
    const s = CUE_SOUND[c.kind];
    if (s && !out.includes(s)) out.push(s);
  }
  return out.slice(0, 4);
}

// What dropping a card on a spot should do, from the actions the duel offers for that card.
// actions: [{ key, response }] as cardActions returns; to: { player, zone, index, uid? } where it
// was dropped; me: the player dropping it; setFirst: the "set" toggle is on.
// Returns { action, place?, target? } or null: place is the zone to answer the engine's "which
// zone" question with, target the card to answer "which monster to attack" with.
export function dropIntent(actions, to, me, { setFirst = false } = {}) {
  if (!to || !actions.length) return null;
  const find = keys => {
    for (const k of keys) {
      const a = actions.find(x => x.key === k);
      if (a) return a;
    }
    return null;
  };
  const mine = to.player === me || to.zone === 'emz';
  if (mine && MONSTER_ZONES.has(to.zone)) {
    const action = find(setFirst ? ['mset', 'summon', 'spsummon'] : ['summon', 'spsummon', 'mset']);
    if (!action) return null;
    const place = to.zone === 'mzone' ? [to.player, LOCATION.MZONE, to.index] : undefined;
    return { action, place };
  }
  if (mine && (to.zone === 'szone' || to.zone === 'field')) {
    const action = find(setFirst ? ['sset', 'activate'] : ['activate', 'sset']);
    if (!action) return null;
    const place = [to.player, LOCATION.SZONE, to.zone === 'field' ? 5 : to.index];
    return { action, place };
  }
  if (!mine) {
    const action = find(['attack']);
    if (!action) return null;
    return { action, target: to.uid };
  }
  return null;
}

// Answers the engine's next question from what the drop already said, when it can: the zone
// the card was dropped on, or the monster it was dropped on. Returns picks, or undefined.
export function dropAnswer(prompt, intent) {
  if (!prompt || !intent) return undefined;
  if (prompt.kind === 'place' && intent.place && prompt.count === 1) {
    const [p, l, s] = intent.place;
    if (prompt.places.some(x => x[0] === p && x[1] === l && x[2] === s)) return [intent.place];
  }
  if (prompt.kind === 'cards' && intent.target !== undefined && prompt.min <= 1) {
    const i = prompt.cards.findIndex(c => c.id === intent.target);
    if (i >= 0) return [i];
  }
  return undefined;
}
