// A duel run by the real rules engine, shown through the same interface the table drawing
// code uses for the rules-free Sandbox (placements, card, side, locate, phase, turn ...).
//
// The player chooses what to do in Main Phase and Battle Phase (summon, set, activate, attack,
// change phase), and answers every other choice the engine asks for (targets, zones,
// positions, chains, yes/no ...) through game.prompt and game.answer(picks); see prompt.js.
// Choices with a single possible answer are answered without asking. With bot on, player 2 is
// played by the computer.
import { PROCESSOR, LOCATION, PHASE, IDLE, BATTLE, LIST, botCommand, makeAnswerer } from './core.js';
import { readPrompt, answerPrompt, answerTrivial } from './prompt.js';

const PILES = [
  ['hand', LOCATION.HAND], ['deck', LOCATION.DECK], ['extra', LOCATION.EXTRA],
  ['grave', LOCATION.GRAVE], ['banished', LOCATION.REMOVED],
];
const FACEUP = 0x5, DEFENSE = 0xc;

// Index into sandbox.PHASES (draw, standby, main1, battle, main2, end).
export function phaseIndex(phase) {
  if (phase & PHASE.DRAW) return 0;
  if (phase & PHASE.STANDBY) return 1;
  if (phase & PHASE.MAIN1) return 2;
  if (phase & PHASE.MAIN2) return 4;
  if (phase & PHASE.END) return 5;
  return 3;
}

export function emptySide(lp) {
  return { lp, hand: [], deck: [], extra: [], grave: [], banished: [], mzone: Array(5).fill(null), szone: Array(5).fill(null), field: [null] };
}

// What the table drawing code reads from a duel run by the rules engine, here or on a server:
// where each card is, and what it is. Subclasses fill this.sides, this.emz, this.instances
// and this.state.
export class DuelTable {
  get turn() { return this.state.turn; }
  get turnPlayer() { return this.state.turnPlayer; }
  get phase() { return phaseIndex(this.state.phase); }

  card(uid) { return this.instances.get(uid); }
  data(uid) { return this.cards.get(this.instances.get(uid)?.code) ?? { code: 0, name: '?', type: 0 }; }
  side(p) { return this.sides[p]; }
  onChange() { return () => {}; }
  canMove() { return 'rules'; }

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

export class RulesGame extends DuelTable {
  // core: from loadCore; decks: [{ main, extra }, ...]; cards: Map code -> card info
  constructor(core, decks, cards, { seed = Date.now(), bot = true } = {}) {
    super();
    this.cards = cards;
    this.bot = bot;
    this.memo = {};
    this.autoAnswer = makeAnswerer();
    this.prompt = null;
    this.rejected = false;
    this.duel = core.newDuel({ seed: seed >>> 0, decks });
    this.instances = new Map();
    this.sides = [emptySide(8000), emptySide(8000)];
    this.emz = [null, null];
    this.waiting = 0;
    this.waitingFor = -1;
    this.ended = false;
    this.events = [];
    this.advance();
  }

  // Runs the engine until a human player has a choice to make, or the duel ends. A Main Phase
  // or Battle Phase choice shows through cardActions() and phaseActions(); any other choice is
  // in this.prompt. Returns what happened on the way: { type: 'bot', kind, code } for the
  // computer's moves and { type: 'auto', player } for choices answered with a default because
  // there is no screen for them.
  advance() {
    const events = [];
    this.prompt = null;
    for (let i = 0; i < 5000; ++i) {
      const t = this.duel.run();
      if (t === 0) { this.ended = true; break; }
      const p = this.duel.waitingPlayer();
      const human = !(this.bot && p === 1);
      const command = t === PROCESSOR.SELECT_IDLECMD || t === PROCESSOR.SELECT_BATTLECMD;
      if (command && human) {
        this.waiting = t;
        this.waitingFor = p;
        break;
      }
      if (command) {
        const move = botCommand(this.duel, t, this.memo);
        if (move && move.card) events.push({ type: 'bot', kind: move.kind, code: move.card });
        continue;
      }
      if (human) {
        const prompt = readPrompt(this.duel, t);
        this.rejected = this.duel.retried;
        if (!this.rejected && answerTrivial(this.duel, prompt)) continue;
        if (prompt.kind !== 'unknown') {
          this.prompt = prompt;
          this.waiting = t;
          this.waitingFor = p;
          break;
        }
      }
      const result = this.autoAnswer(this.duel, t);
      if (result === 'stuck') { this.stuck = true; break; }
      if (human) events.push({ type: 'auto', player: p, choice: t });
    }
    this.sync();
    this.events = events;
    return events;
  }

  // Reads where every card is from the engine.
  sync() {
    const s = this.duel.state();
    this.state = s;
    this.emz = [null, null];
    for (const p of [0, 1]) {
      const side = emptySide(s.lp[p]);
      for (const [zone, loc] of PILES) {
        for (const c of this.duel.cards(p, loc)) {
          side[zone].push(c.id);
          this._keep(c, p, zone === 'hand' ? true : (c.position & FACEUP) !== 0, false);
        }
      }
      for (const c of this.duel.cards(p, LOCATION.MZONE)) {
        if (c.sequence >= 5) this.emz[p === 0 ? c.sequence - 5 : 6 - c.sequence] = c.id;
        else side.mzone[c.sequence] = c.id;
        this._keep(c, p, (c.position & FACEUP) !== 0, (c.position & DEFENSE) !== 0);
      }
      for (const c of this.duel.cards(p, LOCATION.SZONE)) {
        if (c.sequence === 5) side.field[0] = c.id;
        else if (c.sequence < 5) side.szone[c.sequence] = c.id;
        else continue;
        this._keep(c, p, (c.position & FACEUP) !== 0, false);
      }
      this.sides[p] = side;
    }
  }

  _keep(c, owner, faceUp, defense) {
    const inst = this.instances.get(c.id) ?? { uid: c.id };
    Object.assign(inst, { code: c.code, owner, faceUp, defense, overlays: c.overlays });
    this.instances.set(c.id, inst);
  }

  // What the player can do with this card now: [{ key, response, n }] where key names the
  // action (summon, spsummon, reposition, mset, sset, activate, attack) and n numbers a card's
  // second and later effects.
  cardActions(uid) {
    if (this.ended || this.waitingFor < 0 || this.prompt) return [];
    const out = [];
    const add = (kind, key, encode) => {
      let n = 0;
      this.duel.list(kind).forEach((e, i) => {
        if (e.id === uid) out.push({ key, response: encode(i), n: n++ });
      });
    };
    if (this.waiting === PROCESSOR.SELECT_IDLECMD) {
      add(LIST.SUMMON, 'summon', i => (i << 16) | IDLE.SUMMON);
      add(LIST.SPSUMMON, 'spsummon', i => (i << 16) | IDLE.SPSUMMON);
      add(LIST.MSET, 'mset', i => (i << 16) | IDLE.MSET);
      add(LIST.SSET, 'sset', i => (i << 16) | IDLE.SSET);
      add(LIST.REPOSITION, 'reposition', i => (i << 16) | IDLE.REPOSITION);
      add(LIST.ACTIVATE, 'activate', i => (i << 16) | IDLE.ACTIVATE);
    } else if (this.waiting === PROCESSOR.SELECT_BATTLECMD) {
      add(LIST.ATTACK, 'attack', i => (i << 16) | BATTLE.ATTACK);
      add(LIST.ACTIVATE, 'activate', i => (i << 16) | BATTLE.ACTIVATE);
    }
    return out;
  }

  // Phase moves the player can make now: [{ key, response }].
  phaseActions() {
    if (this.ended || this.waitingFor < 0 || this.prompt) return [];
    const s = this.state;
    const out = [];
    if (this.waiting === PROCESSOR.SELECT_IDLECMD) {
      if ((s.phase & PHASE.MAIN1) && s.toBattle) out.push({ key: 'toBattle', response: IDLE.TO_BATTLE });
      if (s.toEnd) out.push({ key: 'endTurn', response: IDLE.TO_END });
    } else if (this.waiting === PROCESSOR.SELECT_BATTLECMD) {
      if (s.toMain2) out.push({ key: 'toMain2', response: BATTLE.TO_MAIN2 });
      if (s.toEnd) out.push({ key: 'endTurn', response: BATTLE.TO_END });
    }
    return out;
  }

  // Cards that have something to do now, to mark them on the table.
  activeCards() {
    const ids = new Set();
    if (this.ended || this.waitingFor < 0 || this.prompt) return ids;
    const kinds = this.waiting === PROCESSOR.SELECT_IDLECMD
      ? [LIST.SUMMON, LIST.SPSUMMON, LIST.MSET, LIST.SSET, LIST.REPOSITION, LIST.ACTIVATE]
      : [LIST.ATTACK, LIST.ACTIVATE];
    for (const k of kinds) for (const e of this.duel.list(k)) ids.add(e.id);
    return ids;
  }

  perform(response) {
    if (this.ended || this.waitingFor < 0 || this.prompt) return [];
    this.waitingFor = -1;
    this.duel.respond(response);
    return this.advance();
  }

  // Answers this.prompt with the player's picks (see prompt.js for what each kind takes).
  answer(picks) {
    if (this.ended || !this.prompt) return [];
    const p = this.prompt;
    this.prompt = null;
    this.waitingFor = -1;
    answerPrompt(this.duel, p, picks);
    return this.advance();
  }

  // 0 or 1 when a player has won, null otherwise.
  winner() {
    if (!this.ended) return null;
    if (this.duel.winner === 0 || this.duel.winner === 1) return this.duel.winner;
    const [a, b] = this.state.lp;
    if (a <= 0 && b > 0) return 1;
    if (b <= 0 && a > 0) return 0;
    if (this.sides[0].deck.length === 0 && this.sides[1].deck.length > 0) return 1;
    if (this.sides[1].deck.length === 0 && this.sides[0].deck.length > 0) return 0;
    return null;
  }
}
