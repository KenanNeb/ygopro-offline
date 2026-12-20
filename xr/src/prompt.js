// The choices the rules engine asks a player to make besides the Main Phase and Battle Phase
// commands (targets, zones, positions, chains, yes/no, options, sums ...), read into plain
// objects a screen can show, and the answers turned back into what the engine expects.
//
//   const p = readPrompt(duel, type);   // { kind: 'cards', min, max, cards: [...] ... }
//   answerPrompt(duel, p, picks);       // picks: what the player chose, see below per kind
//
// kinds and their picks:
//   yesno     true / false
//   option    index into options
//   chain     index into chains, or -1 to not chain
//   cards     indices into cards (or null to cancel)
//   unselect  index into [...select, ...unselect], or -1 to finish / cancel
//   place     [[player, location, sequence], ...] from places
//   position  one of positions (a POS value)
//   sum       indices into cards (the must cards are always included)
//   counter   counts to remove, one per card
//   sort      indices into cards in the new order, or null for any order
//   flags     a bit mask of the races or attributes picked
//   number    index into numbers
//   name      a card code
//   rps       1 rock, 2 scissors, 3 paper
import { PROCESSOR, LOCATION, POS, openPlaces } from './core.js';

const CARD_KINDS = new Set([PROCESSOR.SELECT_CARD, PROCESSOR.SELECT_TRIBUTE_P, PROCESSOR.SELECT_TRIBUTE, PROCESSOR.SELECT_RELEASE]);
export const POSITIONS = [POS.FACEUP_ATTACK, POS.FACEUP_DEFENSE, POS.FACEDOWN_DEFENSE, POS.FACEDOWN_ATTACK];

// The engine's sum value of a card holds up to two values (a card that counts as Level 4 or 6).
export function sumValues(param) {
  const a = param & 0xffff, b = param >>> 16;
  return b && b !== a ? [a, b] : [a];
}

export function readPrompt(duel, type) {
  const w = duel.waitInfo();
  const [a1, a2, a3, a4] = w.args;
  const player = duel.waitingPlayer();
  const hint = duel.hints ? duel.hints[player] ?? 0 : 0;
  const base = { type, player, hint };
  const entries = () => duel.choiceCards();
  if (CARD_KINDS.has(type)) {
    const cards = entries().filter(e => e.group === 0);
    return { ...base, kind: 'cards', cancelable: !!((a1 >>> 16) & 0xff), min: a2 & 0xff, max: (a2 >>> 16) & 0xff, cards, weighted: type === PROCESSOR.SELECT_TRIBUTE_P };
  }
  switch (type) {
    case PROCESSOR.SELECT_YESNO: return { ...base, kind: 'yesno', desc: a2 };
    case PROCESSOR.SELECT_EFFECTYN: return { ...base, kind: 'yesno', desc: a2, card: entries()[0] ?? null };
    case PROCESSOR.SELECT_OPTION: return { ...base, kind: 'option', options: duel.choiceOptions() };
    case PROCESSOR.SELECT_CHAIN: {
      const chains = entries().filter(e => e.group === 4);
      return { ...base, kind: 'chain', chains, forced: chains.some(c => c.forced) };
    }
    case PROCESSOR.SELECT_UNSELECT_CARD: {
      const all = entries();
      return {
        ...base, kind: 'unselect', cancelable: !!((a1 >>> 16) & 0xff), finishable: !!(a3 & 0xff),
        min: a2 & 0xff, max: (a2 >>> 16) & 0xff,
        select: all.filter(e => e.group === 0), unselect: all.filter(e => e.group === 1),
      };
    }
    case PROCESSOR.SELECT_PLACE:
    case PROCESSOR.SELECT_DISFIELD:
      return { ...base, kind: 'place', field: type === PROCESSOR.SELECT_DISFIELD, flag: a2, count: Math.max(a3 & 0xff, 1), optional: (a3 & 0xff) === 0, places: openPlaces(player, a2) };
    case PROCESSOR.SELECT_POSITION:
      return { ...base, kind: 'position', code: a2, positions: POSITIONS.filter(p => (a1 >>> 16) & p) };
    case PROCESSOR.SELECT_SUM: {
      const all = entries();
      return { ...base, kind: 'sum', acc: a1, min: a3, max: a4, exact: a4 !== 0, must: all.filter(e => e.group === 2), cards: all.filter(e => e.group === 0) };
    }
    case PROCESSOR.SELECT_COUNTER:
      return { ...base, kind: 'counter', counter: a2, count: a3, cards: entries() };
    case PROCESSOR.SORT_CARD:
      return { ...base, kind: 'sort', cards: entries() };
    case PROCESSOR.ANNOUNCE_RACE:
    case PROCESSOR.ANNOUNCE_ATTRIB:
      return { ...base, kind: 'flags', family: type === PROCESSOR.ANNOUNCE_RACE ? 'race' : 'attribute', count: Math.max(a1 >>> 16, 1), available: a2 };
    case PROCESSOR.ANNOUNCE_NUMBER: return { ...base, kind: 'number', numbers: duel.choiceOptions() };
    case PROCESSOR.ANNOUNCE_CARD: return { ...base, kind: 'name', codes: duel.nameable ? duel.nameable(duel.choiceOptions()) : duel.codes };
    case PROCESSOR.ROCK_PAPER_SCISSORS: return { ...base, kind: 'rps' };
    default: return { ...base, kind: 'unknown' };
  }
}

// Whether the picks make a complete answer the player can confirm. The engine checks again and
// asks once more if it disagrees.
export function picksReady(p, picks) {
  switch (p.kind) {
    case 'cards': {
      if (p.weighted) {
        const total = picks.reduce((t, i) => t + p.cards[i].param, 0);
        return picks.length > 0 && picks.length <= p.max && total >= p.min;
      }
      return picks.length >= Math.max(p.min, 1) && picks.length <= p.max;
    }
    case 'place': return picks.length === p.count;
    case 'sum': return sumReady(p, picks);
    case 'counter': return picks.reduce((t, n) => t + n, 0) === p.count;
    case 'sort': return picks === null || picks.length === p.cards.length;
    case 'flags': {
      let n = 0;
      for (let b = 0; b < 32; ++b) if (picks & (1 << b)) ++n;
      return n === p.count;
    }
    default: return true;
  }
}

// The same test the engine makes for a sum: with an exact sum the chosen values have to add up
// to the total exactly (each card counting as one of its values) and no card may be left over;
// otherwise they have to reach the total, and without the smallest one they must not.
export function sumReady(p, picks) {
  const chosen = [...p.must, ...picks.map(i => p.cards[i])].map(c => sumValues(c.param));
  const count = picks.length;
  if (p.exact) {
    if (count < p.min || count > p.max || chosen.length === 0) return false;
    const reach = (i, left) => {
      if (i === chosen.length) return left === 0;
      return chosen[i].some(v => v <= left && reach(i + 1, left - v));
    };
    return reach(0, p.acc);
  }
  if (chosen.length === 0) return false;
  let sum = 0, mx = 0, mn = Infinity;
  for (const vals of chosen) {
    const low = Math.min(...vals);
    sum += low; mx += Math.max(...vals); mn = Math.min(mn, low);
  }
  return mx >= p.acc && sum - mn < p.acc;
}

// Sends the player's picks to the engine.
export function answerPrompt(duel, p, picks) {
  switch (p.kind) {
    case 'yesno': duel.respond(picks ? 1 : 0); return;
    case 'option':
    case 'number': duel.respond(picks); return;
    case 'chain': duel.respond(picks); return;
    case 'cards':
      if (picks === null) { duel.respond(-1); return; }
      duel.respondBytes([picks.length, ...picks]);
      return;
    case 'unselect':
      if (picks < 0) { duel.respond(-1); return; }
      duel.respondBytes([1, picks]);
      return;
    case 'place': duel.respondBytes(picks.flat()); return;
    case 'position': duel.respond(picks); return;
    case 'sum': {
      const m = p.must.length;
      duel.respondBytes([m + picks.length, ...Array(m).fill(0), ...picks]);
      return;
    }
    case 'counter': {
      const bytes = [];
      for (const n of picks) bytes.push(n & 0xff, (n >> 8) & 0xff);
      duel.respondBytes(bytes);
      return;
    }
    case 'sort': {
      if (picks === null) { duel.respondBytes([0xff]); return; }
      // The engine wants, for each card in its own order, the place it gets.
      const order = Array(picks.length);
      picks.forEach((cardIndex, place) => { order[cardIndex] = place; });
      duel.respondBytes(order);
      return;
    }
    case 'flags': duel.respond(picks); return;
    case 'name': duel.respond(picks); return;
    case 'rps': duel.respond(picks); return;
    default: duel.respond(-1);
  }
}

// A choice that has only one possible answer, answered without asking: a chain question with
// nothing to chain, one zone for one card, one option. Returns true when it answered.
export function answerTrivial(duel, p) {
  if (p.kind === 'chain' && p.chains.length === 0) { duel.respond(-1); return true; }
  if (p.kind === 'place' && p.count === 1 && p.places.length === 1) { answerPrompt(duel, p, [p.places[0]]); return true; }
  if (p.kind === 'option' && p.options.length === 1) { duel.respond(0); return true; }
  if (p.kind === 'position' && p.positions.length === 1) { duel.respond(p.positions[0]); return true; }
  if (p.kind === 'cards' && !p.weighted && !p.cancelable && p.cards.length > 0 && p.min === p.cards.length && p.max === p.cards.length) {
    answerPrompt(duel, p, p.cards.map((_, i) => i));
    return true;
  }
  return false;
}

// Where an entry's card sits, in the names the table drawing code uses, or null when it isn't
// shown on its own (deck, the opponent's hand, under an Xyz Monster).
export function tableSpot(e) {
  const p = e.controller;
  if (e.location === LOCATION.HAND) return { player: p, zone: 'hand' };
  if (e.location === LOCATION.MZONE) return e.sequence >= 5 ? { player: -1, zone: 'emz', index: p === 0 ? e.sequence - 5 : 6 - e.sequence } : { player: p, zone: 'mzone', index: e.sequence };
  if (e.location === LOCATION.SZONE) return e.sequence === 5 ? { player: p, zone: 'field', index: 0 } : e.sequence < 5 ? { player: p, zone: 'szone', index: e.sequence } : null;
  if (e.location === LOCATION.GRAVE) return { player: p, zone: 'grave' };
  if (e.location === LOCATION.REMOVED) return { player: p, zone: 'banished' };
  if (e.location === LOCATION.EXTRA) return { player: p, zone: 'extra' };
  if (e.location === LOCATION.DECK) return { player: p, zone: 'deck' };
  return null;
}

// The table zone of a place [player, location, sequence], for marking it on the mat.
export function placeSpot([player, location, sequence]) {
  if (location === LOCATION.MZONE) return sequence >= 5 ? { player: -1, zone: 'emz', index: player === 0 ? sequence - 5 : 6 - sequence } : { player, zone: 'mzone', index: sequence };
  if (sequence === 5) return { player, zone: 'field', index: 0 };
  if (sequence < 5) return { player, zone: 'szone', index: sequence };
  return null;
}

// A reasonable answer to any prompt, for a quick "choose for me" and for tests.
export function defaultPicks(p) {
  switch (p.kind) {
    case 'yesno': return true;
    case 'option': case 'number': return 0;
    case 'chain': return p.forced ? p.chains.findIndex(c => c.forced) : -1;
    case 'cards': {
      if (p.weighted) {
        const out = [];
        let total = 0;
        for (let i = 0; i < p.cards.length && total < p.min && out.length < p.max; ++i) { out.push(i); total += p.cards[i].param; }
        return out;
      }
      return p.cards.slice(0, Math.min(Math.max(p.min, 1), p.max)).map((_, i) => i);
    }
    case 'unselect': return p.finishable || p.select.length === 0 ? -1 : 0;
    case 'place': return p.places.slice(0, p.count);
    case 'position': return p.positions[0];
    case 'sum': {
      // The first set of cards (in order, smallest sets first) that makes the sum.
      const n = p.cards.length;
      for (let size = 0; size <= Math.min(n, 8); ++size) {
        const pick = [];
        const walk = (from) => {
          if (pick.length === size) return sumReady(p, pick);
          for (let i = from; i < n; ++i) { pick.push(i); if (walk(i + 1)) return true; pick.pop(); }
          return false;
        };
        if (walk(0)) return pick.slice();
      }
      return [];
    }
    case 'counter': {
      let left = p.count;
      return p.cards.map(c => { const n = Math.min(c.param, left); left -= n; return n; });
    }
    case 'sort': return null;
    case 'flags': {
      let out = 0, n = p.count;
      for (let b = 0; b < 32 && n > 0; ++b) if (p.available & (1 << b)) { out |= 1 << b; --n; }
      return out >>> 0;
    }
    case 'name': return p.codes[0] ?? 0;
    case 'rps': return 1;
    default: return -1;
  }
}
