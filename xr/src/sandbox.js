// A rules-free duel sandbox: cards can be drawn, played, flipped and moved by hand, like on a
// real table. Phase 3 of the plan replaces this with the real duel core (ocgcore) in WebAssembly;
// until then this keeps the 3D table testable on its own. No three.js in here.

import { isExtraDeck, isFieldSpell, isMonster, isSpell, isTrap, TYPE } from './cardtypes.js';

export const PHASES = ['draw', 'standby', 'main1', 'battle', 'main2', 'end'];
export const START_LP = 8000;
export const START_HAND = 5;
const SINGLE = new Set(['mzone', 'szone', 'field', 'emz']);

// Small seeded generator so a game can be repeated in tests.
export function rng(seed) {
  let s = seed >>> 0 || 1;
  return () => {
    s ^= s << 13; s >>>= 0;
    s ^= s >>> 17;
    s ^= s << 5; s >>>= 0;
    return s / 0x100000000;
  };
}

function shuffle(list, rand) {
  for (let i = list.length - 1; i > 0; i--) {
    const j = Math.floor(rand() * (i + 1));
    [list[i], list[j]] = [list[j], list[i]];
  }
  return list;
}

function emptySide() {
  return { lp: START_LP, hand: [], deck: [], extra: [], grave: [], banished: [], mzone: Array(5).fill(null), szone: Array(5).fill(null), field: [null] };
}

export class Sandbox {
  // decks: [{ main: [code...], extra: [code...] }, same for player 1]; cards: Map code -> card data
  constructor(decks, cards, seed = Date.now()) {
    this.cards = cards;
    this.rand = rng(seed);
    this.nextUid = 1;
    this.instances = new Map();
    this.sides = [emptySide(), emptySide()];
    this.emz = [null, null];
    this.turnPlayer = 0;
    this.turn = 1;
    this.phase = 0;
    this.log = [];
    this.listeners = new Set();
    decks.forEach((deck, p) => {
      for (const code of deck.main) this.sides[p].deck.push(this._make(code, p));
      for (const code of deck.extra ?? []) this.sides[p].extra.push(this._make(code, p));
      shuffle(this.sides[p].deck, this.rand);
    });
    for (let p = 0; p < 2; p++) for (let i = 0; i < START_HAND; i++) this._draw(p);
  }

  _make(code, owner) {
    const uid = this.nextUid++;
    const inst = { uid, code, owner, faceUp: false, defense: false };
    this.instances.set(uid, inst);
    return uid;
  }

  card(uid) { return this.instances.get(uid); }
  data(uid) { return this.cards.get(this.instances.get(uid)?.code) ?? { code: 0, name: '?', type: 0 }; }
  side(p) { return this.sides[p]; }

  onChange(fn) { this.listeners.add(fn); return () => this.listeners.delete(fn); }
  _changed(text) {
    if (text) this.log.push(text);
    for (const fn of this.listeners) fn(text);
  }

  // Where a card is now: { player, zone, index }, zone 'hand' included. Null when unknown.
  locate(uid) {
    for (let i = 0; i < 2; i++) if (this.emz[i] === uid) return { player: -1, zone: 'emz', index: i };
    for (let p = 0; p < 2; p++) {
      const s = this.sides[p];
      for (const zone of ['hand', 'deck', 'extra', 'grave', 'banished', 'mzone', 'szone', 'field']) {
        const index = s[zone].indexOf(uid);
        if (index >= 0) return { player: p, zone, index };
      }
    }
    return null;
  }

  _list(player, zone) { return zone === 'emz' ? this.emz : this.sides[player][zone]; }

  _remove(uid) {
    const at = this.locate(uid);
    if (!at) return;
    const list = this._list(at.player, at.zone);
    if (SINGLE.has(at.zone)) list[at.index] = null;
    else list.splice(at.index, 1);
  }

  _draw(p) {
    const s = this.sides[p];
    const uid = s.deck.pop();
    if (uid === undefined) return null;
    s.hand.push(uid);
    this.instances.get(uid).faceUp = true;
    return uid;
  }

  draw(p = this.turnPlayer) {
    const uid = this._draw(p);
    if (uid === null) return { ok: false, error: 'deck-empty' };
    this._changed(`P${p + 1} draws`);
    return { ok: true, uid };
  }

  // Can this card go to that zone? Returns null when it can, else a short reason.
  canMove(uid, to) {
    const c = this.data(uid);
    const inst = this.card(uid);
    if (!inst) return 'no-card';
    if (SINGLE.has(to.zone)) {
      const list = this._list(to.player, to.zone);
      if (to.index < 0 || to.index >= list.length) return 'bad-index';
      if (list[to.index] !== null && list[to.index] !== uid) return 'occupied';
    }
    // Cards only go to their owner's piles and hand.
    if (['hand', 'deck', 'extra', 'grave', 'banished'].includes(to.zone) && to.player !== inst.owner) return 'not-owner';
    switch (to.zone) {
      case 'mzone': case 'emz': return isMonster(c) ? null : 'not-monster';
      case 'szone': return isSpell(c) || isTrap(c) || (c.type & TYPE.PENDULUM) ? null : 'not-spell-trap';
      case 'field': return isFieldSpell(c) ? null : 'not-field-spell';
      case 'extra': return isExtraDeck(c) || (c.type & TYPE.PENDULUM) ? null : 'not-extra';
      case 'deck': return isExtraDeck(c) ? 'extra-card' : null;
      case 'hand': return isExtraDeck(c) ? 'extra-card' : null;
      case 'grave': case 'banished': return null;
      default: return 'bad-zone';
    }
  }

  // Move a card. opts: { faceUp, defense } (defaults depend on the zone).
  move(uid, to, opts = {}) {
    const reason = this.canMove(uid, to);
    if (reason) return { ok: false, error: reason };
    const inst = this.card(uid);
    const from = this.locate(uid);
    this._remove(uid);
    const list = this._list(to.player, to.zone);
    if (SINGLE.has(to.zone)) list[to.index] = uid;
    else if (to.zone === 'deck' && !opts.bottom) list.push(uid);
    else if (to.zone === 'deck') list.unshift(uid);
    else list.push(uid);
    const facedownByDefault = to.zone === 'deck' || (to.zone === 'szone' && from?.zone === 'hand' && isTrap(this.data(uid)));
    inst.faceUp = opts.faceUp ?? !facedownByDefault;
    inst.defense = ['mzone', 'emz'].includes(to.zone) ? !!opts.defense : false;
    if (to.zone === 'hand') inst.faceUp = true;
    this._changed(`${this.data(uid).name}: ${from?.zone ?? '?'} -> ${to.zone}`);
    return { ok: true };
  }

  flip(uid) {
    const at = this.locate(uid);
    if (!at || !['mzone', 'szone', 'field', 'emz', 'banished'].includes(at.zone)) return { ok: false, error: 'cannot-flip' };
    const inst = this.card(uid);
    inst.faceUp = !inst.faceUp;
    this._changed(`${this.data(uid).name} ${inst.faceUp ? 'face-up' : 'face-down'}`);
    return { ok: true };
  }

  changePosition(uid) {
    const at = this.locate(uid);
    if (!at || !['mzone', 'emz'].includes(at.zone)) return { ok: false, error: 'not-on-monster-zone' };
    const inst = this.card(uid);
    inst.defense = !inst.defense;
    this._changed(`${this.data(uid).name} ${inst.defense ? 'defense' : 'attack'}`);
    return { ok: true };
  }

  changeLp(p, delta) {
    this.sides[p].lp = Math.max(0, this.sides[p].lp + delta);
    this._changed(`P${p + 1} LP ${this.sides[p].lp}`);
    return { ok: true };
  }

  // Next phase; after the End Phase the other player's turn starts with a draw.
  nextPhase() {
    if (this.phase < PHASES.length - 1) {
      this.phase++;
      this._changed(`phase ${PHASES[this.phase]}`);
      return { ok: true };
    }
    this.turnPlayer = 1 - this.turnPlayer;
    this.turn++;
    this.phase = 0;
    this._draw(this.turnPlayer);
    this._changed(`turn ${this.turn}, P${this.turnPlayer + 1}`);
    return { ok: true };
  }

  shuffleDeck(p) {
    shuffle(this.sides[p].deck, this.rand);
    this._changed(`P${p + 1} shuffles`);
    return { ok: true };
  }

  // Every card in play with its place, for the renderer.
  placements() {
    const out = [];
    for (let p = 0; p < 2; p++) {
      const s = this.sides[p];
      for (const zone of ['hand', 'deck', 'extra', 'grave', 'banished']) {
        s[zone].forEach((uid, index) => out.push({ uid, player: p, zone, index, count: s[zone].length }));
      }
      for (const zone of ['mzone', 'szone', 'field']) {
        s[zone].forEach((uid, index) => { if (uid !== null) out.push({ uid, player: p, zone, index, count: 1 }); });
      }
    }
    this.emz.forEach((uid, index) => { if (uid !== null) out.push({ uid, player: -1, zone: 'emz', index, count: 1 }); });
    return out;
  }
}
