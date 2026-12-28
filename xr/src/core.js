// The duel rules engine (ocgcore, built to WebAssembly by xr/core/build.sh) behind a small
// JavaScript interface. Works in the browser and in Node: the caller passes in the module
// factory (the default export of public/core/ocgcore.mjs) and the data from data/core.json.
//
//   const core = await loadCore(createOcgcore, coreData);
//   const duel = core.newDuel({ seed: 1, decks: [deckA, deckB] });
//   duel.run();                 // runs until the engine waits for a player's choice
//   duel.state().phase          // PHASE.MAIN1 ...
//   duel.respond(0);            // answers the choice it waits on
//
// Reading the engine's messages one by one (draws, moves, chains) comes in the next step; for
// now state() and count() read what the engine holds directly.

import { rng } from './sandbox.js';

export const PROCESSOR = {
  WAITING: 0x10000000,
  END: 0x20000000,
  SELECT_IDLECMD: 10,
  SELECT_EFFECTYN: 11,
  SELECT_BATTLECMD: 12,
  SELECT_YESNO: 13,
  SELECT_OPTION: 14,
  SELECT_CARD: 15,
  SELECT_CHAIN: 16,
  SELECT_UNSELECT_CARD: 17,
  SELECT_PLACE: 18,
  SELECT_POSITION: 19,
  SELECT_TRIBUTE_P: 20,
  SELECT_COUNTER: 22,
  SELECT_SUM: 23,
  SELECT_DISFIELD: 24,
  SORT_CARD: 25,
  SELECT_RELEASE: 26,
  SELECT_TRIBUTE: 27,
  ANNOUNCE_RACE: 110,
  ANNOUNCE_ATTRIB: 111,
  ANNOUNCE_LEVEL: 112,
  ANNOUNCE_CARD: 113,
  ANNOUNCE_TYPE: 114,
  ANNOUNCE_NUMBER: 115,
  ANNOUNCE_COIN: 116,
  ROCK_PAPER_SCISSORS: 119,
};

export const LOCATION = {
  DECK: 0x01, HAND: 0x02, MZONE: 0x04, SZONE: 0x08, GRAVE: 0x10, REMOVED: 0x20,
  EXTRA: 0x40, OVERLAY: 0x80, FZONE: 0x100, PZONE: 0x200,
};

export const POS = {
  FACEUP_ATTACK: 0x1, FACEDOWN_ATTACK: 0x2, FACEUP_DEFENSE: 0x4, FACEDOWN_DEFENSE: 0x8,
};

export const PHASE = {
  DRAW: 0x01, STANDBY: 0x02, MAIN1: 0x04, BATTLE_START: 0x08, BATTLE_STEP: 0x10,
  DAMAGE: 0x20, DAMAGE_CAL: 0x40, BATTLE: 0x80, MAIN2: 0x100, END: 0x200,
};

// Answers to SELECT_IDLECMD: (index << 16) | command, or one of the phase moves.
export const IDLE = {
  SUMMON: 0, SPSUMMON: 1, REPOSITION: 2, MSET: 3, SSET: 4, ACTIVATE: 5,
  TO_BATTLE: 6, TO_END: 7, SHUFFLE: 8,
};

// Answers to SELECT_BATTLECMD: (index << 16) | command.
export const BATTLE = { ACTIVATE: 0, ATTACK: 1, TO_MAIN2: 2, TO_END: 3 };

// Lists of what the engine offers, for Duel.list(kind).
export const LIST = { SUMMON: 0, SPSUMMON: 1, REPOSITION: 2, MSET: 3, SSET: 4, ACTIVATE: 5, ATTACK: 6 };

const MSG_RETRY = 1;
const MSG_HINT = 2;
const MSG_WIN = 5;
const HINT_SELECTMSG = 3;
const MSG_ATTACK = 110;
const QUERY_EQUIP_CARD = 0x4000;

export const MASTER_RULE_2020 = 5;
const MESSAGE_CAP = 0x20000;

// The processor types that ask a player something (all of PROCESSOR but WAITING and END).
const QUESTIONS = new Set(Object.entries(PROCESSOR).filter(([k]) => k !== 'WAITING' && k !== 'END').map(([, v]) => v));

// The question in a batch of messages: the batch without the hints written just before it
// (MSG_HINT is 7 bytes: id, type, player, value).
export function questionOf(batch) {
  let at = 0;
  while (batch.length - at > 7 && batch[at] === MSG_HINT) at += 7;
  return at ? batch.slice(at) : batch;
}

const OP = {
  ADD: 0x40000000, SUB: 0x40000001, MUL: 0x40000002, DIV: 0x40000003, AND: 0x40000004, OR: 0x40000005,
  NEG: 0x40000006, NOT: 0x40000007, ISCODE: 0x40000100, ISSETCARD: 0x40000101, ISTYPE: 0x40000102,
  ISRACE: 0x40000103, ISATTRIBUTE: 0x40000104,
};
const TYPE_TOKEN_BIT = 0x4000;

// Whether a card can be named for a "declare a card name" choice: the engine sends the rule as
// a small stack program (the same test as is_declarable in ocgcore). Archetypes are not in the
// card data here, so an archetype test counts as passed; the engine checks again.
export function declarable(card, ops) {
  if (card.type & TYPE_TOKEN_BIT) return false;
  const st = [];
  const two = f => { if (st.length >= 2) { const b = st.pop(), a = st.pop(); st.push(f(a, b)); } };
  const one = f => { if (st.length >= 1) st.push(f(st.pop())); };
  for (const op of ops) {
    switch (op >>> 0) {
      case OP.ADD: two((a, b) => a + b); break;
      case OP.SUB: two((a, b) => a - b); break;
      case OP.MUL: two((a, b) => a * b); break;
      case OP.DIV: two((a, b) => (b ? Math.trunc(a / b) : 0)); break;
      case OP.AND: two((a, b) => (a && b ? 1 : 0)); break;
      case OP.OR: two((a, b) => (a || b ? 1 : 0)); break;
      case OP.NEG: one(a => -a); break;
      case OP.NOT: one(a => (a ? 0 : 1)); break;
      case OP.ISCODE: one(a => (card.code === a ? 1 : 0)); break;
      case OP.ISSETCARD: one(() => 1); break;
      case OP.ISTYPE: one(a => card.type & a); break;
      case OP.ISRACE: one(a => card.race & a); break;
      case OP.ISATTRIBUTE: one(a => card.attribute & a); break;
      default: st.push(op | 0);
    }
  }
  return st.length === 1 && st[0] !== 0;
}

// Card codes a player can name for this rule (ops, from choiceOptions()): the cards of the duel
// first; when none of them fits, every card the engine knows. rows: the engine's card data.
export function nameableCodes(rows, duelCodes, allCodes, ops) {
  const fits = code => {
    const r = rows[code];
    if (!r || r[1] || r[27]) return false;
    return declarable({ code, type: r[18] >>> 0, attribute: r[20], race: r[21] }, ops);
  };
  const mine = duelCodes.filter(fits);
  return mine.length ? mine : allCodes.filter(fits);
}

export function shuffled(list, random) {
  const out = list.slice();
  for (let i = out.length - 1; i > 0; --i) {
    const j = Math.floor(random() * (i + 1));
    [out[i], out[j]] = [out[j], out[i]];
  }
  return out;
}

const encoder = new TextEncoder();

export async function loadCore(factory, data, { onMessage } = {}) {
  const scripts = data.scripts || {};
  const cards = data.cards || {};
  const missing = new Set();
  const knownCodes = Object.keys(cards).map(Number);
  const module = await factory({
    readScript(name) {
      const key = name.replace(/^.*[\\/]/, '');
      const text = scripts[key];
      if (text == null) {
        missing.add(key);
        return null;
      }
      return encoder.encode(text);
    },
    readCard(code) {
      return cards[String(code)] || null;
    },
    onCoreMessage(type, text) {
      if (onMessage) onMessage(type, text);
    },
  });
  module._xr_init();
  const msg = module._malloc(MESSAGE_CAP);
  const ints = module._malloc(16 * 4);
  const LIST_CAP = 512;
  const listBuf = module._malloc(LIST_CAP * 8 * 4);
  const readInts = (ptr, n) => Array.from(module.HEAP32.subarray(ptr >> 2, (ptr >> 2) + n));

  class Duel {
    constructor({ seed = 1, decks, lp = 8000, hand = 5, draw = 1, rule = MASTER_RULE_2020, options = 0 }) {
      this.ptr = module._create_duel(seed >>> 0);
      this.ended = false;
      // The last "select the card to ..." hint each player got, as a description number.
      this.hints = [0, 0];
      // Hints that came since the computer opponent last answered, for its next question.
      this.freshHints = [0, 0];
      // The engine's message that asks the waiting player (MSG_SELECT_* ...), and how many
      // answers to it the engine refused in a row (it says MSG_RETRY and asks nothing new).
      this.question = null;
      this.retries = 0;
      // The cards of this duel, for naming a card (see nameable).
      this.codes = [...new Set(decks.flatMap(d => [...d.main, ...(d.extra ?? [])]))];
      const random = rng(seed ^ 0x5bd1e995);
      for (const p of [0, 1]) {
        module._set_player_info(this.ptr, p, lp, hand, draw);
        const deck = decks[p];
        for (const code of shuffled(deck.main, random))
          module._new_card(this.ptr, code, p, p, LOCATION.DECK, 0, POS.FACEDOWN_DEFENSE);
        for (const code of deck.extra || [])
          module._new_card(this.ptr, code, p, p, LOCATION.EXTRA, 0, POS.FACEDOWN_DEFENSE);
      }
      module._start_duel(this.ptr, ((rule & 0xffff) << 16) | (options & 0xffff));
    }

    // Runs the engine until it waits for a choice or the duel ends. Returns the processor type
    // it waits on (PROCESSOR.SELECT_*), or 0 once the duel is over. Each batch of messages the
    // engine writes goes to onBatch as a Uint8Array copy.
    run(onBatch) {
      if (this.ended) return 0;
      for (let guard = 0; guard < 100000; ++guard) {
        const r = module._process(this.ptr) >>> 0;
        const len = module._get_message(this.ptr, msg);
        const batch = len > 0 ? module.HEAPU8.slice(msg, msg + len) : new Uint8Array(0);
        if (onBatch && len > 0) onBatch(batch);
        if (batch.length >= 7 && batch[0] === MSG_HINT && batch[1] === HINT_SELECTMSG && batch[2] < 2)
          this.hints[batch[2]] = this.freshHints[batch[2]] = (batch[3] | (batch[4] << 8) | (batch[5] << 16) | (batch[6] << 24)) >>> 0;
        // The engine writes MSG_WIN (winner, reason) as the first message of its own step and
        // then carries on; the host is the one that stops the duel there.
        if (batch.length >= 3 && batch[0] === MSG_WIN) {
          this.ended = true;
          this.winner = batch[1];
          this.winReason = batch[2];
          return 0;
        }
        if (r & PROCESSOR.END) {
          this.ended = true;
          return 0;
        }
        if (r & PROCESSOR.WAITING) {
          const type = module._xr_wait_type(this.ptr);
          if (type < 0) return 0;
          // A pause (the engine's PROCESSOR_WAIT, after a card is shown or an effect is
          // announced) asks nothing: carry on, as the desktop server does.
          if (!QUESTIONS.has(type)) continue;
          // The engine says MSG_RETRY when it did not accept the last answer.
          this.retried = batch.length > 0 && batch[0] === MSG_RETRY;
          if (this.retried) ++this.retries;
          else { this.question = questionOf(batch); this.retries = 0; }
          return type;
        }
      }
      throw new Error('the duel engine did not stop');
    }

    // The cards that fit a "declare a card name" rule (the engine's opcodes, choiceOptions()).
    nameable(ops) {
      return nameableCodes(cards, this.codes, knownCodes, ops);
    }

    // The player the engine waits on.
    waitingPlayer() {
      return module._xr_wait_player(this.ptr);
    }

    // The first free zone (0 to 4) of a player's Main Monster Zone (location MZONE) or Spell &
    // Trap Zone (SZONE), or -1.
    freeZone(player, location) {
      return module._xr_free_zone(this.ptr, player, location);
    }

    respond(value) {
      module._set_responsei(this.ptr, value | 0);
    }

    respondBytes(bytes) {
      const buf = module._malloc(Math.max(bytes.length, 1));
      module.HEAPU8.set(bytes, buf);
      module._set_responseb(this.ptr, buf);
      module._free(buf);
    }

    state() {
      module._xr_state(this.ptr, ints);
      const v = module.HEAP32.subarray(ints >> 2, (ints >> 2) + 16);
      return {
        turn: v[0], phase: v[1], turnPlayer: v[2], lp: [v[3], v[4]],
        summonable: v[5], spsummonable: v[6], repositionable: v[7], msetable: v[8],
        ssetable: v[9], attackable: v[10], activatable: v[11],
        toBattle: !!v[12], toMain2: !!v[13], toEnd: !!v[14],
      };
    }

    // The cards of a player in a location: [{ id, code, sequence, position, overlays }].
    cards(player, location) {
      const n = module._xr_cards(this.ptr, player, location, listBuf, LIST_CAP);
      const v = readInts(listBuf, n * 5);
      const out = [];
      for (let i = 0; i < n; ++i) {
        const o = v.slice(i * 5, i * 5 + 5);
        out.push({ id: o[0] >>> 0, code: o[1] >>> 0, sequence: o[2], position: o[3], overlays: o[4] });
      }
      return out;
    }

    // The cards that are equipped to a monster now: [{ id, target: { player, sequence } }], each with
    // the place of its monster in the Monster Zones.
    equips() {
      const out = [];
      for (const player of [0, 1]) {
        for (const c of this.cards(player, LOCATION.SZONE)) {
          module._query_card(this.ptr, player, LOCATION.SZONE, c.sequence, QUERY_EQUIP_CARD, listBuf, 0);
          const [, flag, at] = readInts(listBuf, 3); // the length, what follows, and the monster's place
          if (flag & QUERY_EQUIP_CARD && ((at >>> 8) & 0xff) === LOCATION.MZONE) out.push({ id: c.id, target: { player: at & 0xff, sequence: (at >>> 16) & 0xff } });
        }
      }
      return out;
    }

    // What the choice the engine waits on offers, by LIST kind: [{ id, code, desc }] in the
    // engine's own order, so an entry's place in the list is its answer index.
    list(kind) {
      const n = module._xr_list(this.ptr, kind, listBuf, LIST_CAP);
      const v = readInts(listBuf, n * 4);
      const out = [];
      for (let i = 0; i < n; ++i) out.push({ id: v[i * 4] >>> 0, code: v[i * 4 + 1] >>> 0, desc: v[i * 4 + 2] >>> 0 });
      return out;
    }

    // The choice the engine waits on: its type, its arguments and the sizes of what it offers.
    waitInfo() {
      module._xr_wait_info(this.ptr, ints);
      const v = readInts(ints, 12);
      return {
        type: v[0], args: [v[1] >>> 0, v[2] >>> 0, v[3] >>> 0, v[4] >>> 0],
        selectCount: v[5], unselectCount: v[6], chainCount: v[7], optionCount: v[8],
      };
    }

    // The cards of the choice the engine waits on: [{ id, code, controller, location,
    // sequence, position, param, group, forced, desc }]; see xr_choice_cards in glue.cpp.
    choiceCards() {
      const n = module._xr_choice_cards(this.ptr, listBuf, LIST_CAP);
      const v = readInts(listBuf, n * 8);
      const out = [];
      for (let i = 0; i < n; ++i) {
        const o = v.slice(i * 8, i * 8 + 8);
        const e = { id: o[0] >>> 0, code: o[1] >>> 0, controller: o[2], location: o[3], sequence: o[4], position: o[5], param: o[6] >>> 0, group: o[7] };
        if (e.group === 4) Object.assign(e, { forced: o[5] === 1, desc: o[6] >>> 0, position: 0 });
        out.push(e);
      }
      return out;
    }

    // The options of the choice the engine waits on (effect descriptions, or numbers).
    choiceOptions() {
      const n = module._xr_choice_options(this.ptr, listBuf, LIST_CAP);
      return readInts(listBuf, n).map(v => v >>> 0);
    }

    count(player, location) {
      return module._query_field_count(this.ptr, player, location);
    }

    end() {
      if (this.ptr) module._end_duel(this.ptr);
      this.ptr = 0;
      this.ended = true;
    }
  }

  // The desktop client's computer opponent (gframe/duel_ai.cpp, built into the engine): level 0
  // easy, 1 medium, 2 hard. answer(duel, player) answers the question the duel waits on for the
  // AI's player and returns the answer's bytes; null when the AI gives up because the engine
  // refuses every answer.
  const answerBuf = module._malloc(256);
  const questionBuf = { ptr: 0, cap: 0 };
  class Opponent {
    constructor(level = 1, seed = 1) {
      this.level = Math.max(0, Math.min(2, level | 0));
      this.ptr = module._xr_ai_new(this.level, seed >>> 0);
    }

    answer(duel, player) {
      const q = duel.question;
      if (!q || !q.length || !this.ptr) return null;
      if (duel.freshHints[player]) {
        module._xr_ai_hint(this.ptr, duel.freshHints[player]);
        duel.freshHints[player] = 0;
      }
      if (questionBuf.cap < q.length) {
        if (questionBuf.ptr) module._free(questionBuf.ptr);
        questionBuf.cap = Math.max(q.length, 1024);
        questionBuf.ptr = module._malloc(questionBuf.cap);
      }
      module.HEAPU8.set(q, questionBuf.ptr);
      const n = module._xr_ai_respond(this.ptr, duel.ptr, questionBuf.ptr, q.length, duel.retries, answerBuf, 256);
      if (n < 0) return null;
      const bytes = module.HEAPU8.slice(answerBuf, answerBuf + n);
      duel.respondBytes(bytes);
      return bytes;
    }

    free() {
      if (this.ptr) module._xr_ai_free(this.ptr);
      this.ptr = 0;
    }
  }

  return {
    module,
    missingScripts: missing,
    newDuel: (opts) => new Duel(opts),
    newOpponent: (level, seed) => new Opponent(level, seed),
  };
}

// The attack an engine message announces (MSG_ATTACK, which the engine always writes first in its
// batch): where the attacking card is and its target, or null for no target, as { player, sequence }
// in the Monster Zones. null when the message is something else.
export function readAttack(batch) {
  if (batch.length < 9 || batch[0] !== MSG_ATTACK) return null;
  const at = i => (batch[i + 1] ? { player: batch[i], sequence: batch[i + 2] } : null);
  return { from: at(1), target: at(5) };
}

// Places that a SELECT_PLACE / SELECT_DISFIELD flag leaves open, in the order a player would
// usually want them: own Main Monster Zones, own Spell & Trap Zones, Extra Monster Zones, then
// the opponent's. Each is [player, location, sequence].
export function openPlaces(player, flag) {
  const out = [];
  const add = (bit, p, loc, seq) => { if (!(flag & (1 << bit))) out.push([p, loc, seq]); };
  for (let s = 0; s < 5; ++s) add(s, player, LOCATION.MZONE, s);
  for (let s = 0; s < 5; ++s) add(8 + s, player, LOCATION.SZONE, s);
  for (const s of [5, 6]) add(s, player, LOCATION.MZONE, s);
  add(13, player, LOCATION.SZONE, 5);
  for (let s = 0; s < 5; ++s) add(16 + s, 1 - player, LOCATION.MZONE, s);
  for (let s = 0; s < 5; ++s) add(24 + s, 1 - player, LOCATION.SZONE, s);
  for (const s of [5, 6]) add(16 + s, 1 - player, LOCATION.MZONE, s);
  return out;
}

function lowestBits(mask, count) {
  let out = 0;
  for (let b = 0; b < 32 && count > 0; ++b) {
    if (mask & (1 << b)) { out |= 1 << b; --count; }
  }
  return out >>> 0;
}

// Answers a choice that the front end does not ask the player about yet with a simple default
// (the first cards, the first free zone, face-up Attack Position, yes to optional effects, no
// to chaining). attempt counts the engine's refusals in a row, so each retry tries the next
// candidate. Returns false for choices it can't answer (naming a card, sums, counters).
export function autoAnswer(duel, type, attempt = 0) {
  const w = duel.waitInfo();
  const [a1, a2, a3] = w.args;
  const pickCards = (min, size) => {
    const k = Math.min(Math.max(min, 1), size);
    const idx = [];
    for (let i = 0; i < k; ++i) idx.push((attempt + i) % size);
    return [k, ...idx];
  };
  switch (type) {
    case PROCESSOR.SELECT_CHAIN: duel.respond(attempt === 0 ? -1 : (attempt - 1) % Math.max(w.chainCount, 1)); return true;
    case PROCESSOR.SELECT_EFFECTYN:
    case PROCESSOR.SELECT_YESNO: duel.respond(attempt % 2 === 0 ? 1 : 0); return true;
    case PROCESSOR.SELECT_OPTION: duel.respond(attempt % Math.max(w.optionCount, 1)); return true;
    case PROCESSOR.SELECT_CARD:
    case PROCESSOR.SELECT_TRIBUTE:
    case PROCESSOR.SELECT_RELEASE:
    case PROCESSOR.SELECT_TRIBUTE_P:
      if (w.selectCount === 0) { duel.respond(-1); return true; }
      duel.respondBytes(pickCards(a2 & 0xff, w.selectCount));
      return true;
    case PROCESSOR.SELECT_UNSELECT_CARD: {
      const finishable = a3 & 0xff;
      const total = w.selectCount + w.unselectCount;
      if ((finishable && attempt === 0) || total === 0) { duel.respond(-1); return true; }
      duel.respondBytes([1, attempt % total]);
      return true;
    }
    case PROCESSOR.SELECT_PLACE:
    case PROCESSOR.SELECT_DISFIELD: {
      const player = a1 & 0xff, count = Math.max(a3 & 0xff, 1);
      const places = openPlaces(player, a2);
      if (places.length === 0) return false;
      const bytes = [];
      for (let i = 0; i < count; ++i) bytes.push(...places[(attempt + i) % places.length]);
      duel.respondBytes(bytes);
      return true;
    }
    case PROCESSOR.SELECT_POSITION: {
      const prefs = [POS.FACEUP_ATTACK, POS.FACEUP_DEFENSE, POS.FACEDOWN_DEFENSE, POS.FACEDOWN_ATTACK].filter(p => a2 & p);
      duel.respond(prefs.length ? prefs[attempt % prefs.length] : POS.FACEUP_ATTACK);
      return true;
    }
    case PROCESSOR.SORT_CARD: duel.respondBytes([0xff]); return true;
    case PROCESSOR.ANNOUNCE_RACE:
    case PROCESSOR.ANNOUNCE_ATTRIB: duel.respond(lowestBits(a2, Math.max(a1 >>> 16, 1))); return true;
    case PROCESSOR.ANNOUNCE_NUMBER: duel.respond(attempt); return true;
    case PROCESSOR.ANNOUNCE_COIN: duel.respond(attempt % 2 === 0 ? 1 : 0); return true;
    case PROCESSOR.ANNOUNCE_CARD: {
      // Names the cards that fit one by one until the engine accepts one.
      const codes = duel.nameable(duel.choiceOptions());
      if (attempt >= codes.length) return false;
      duel.respond(codes[attempt]);
      return true;
    }
    case PROCESSOR.ROCK_PAPER_SCISSORS: duel.respond(1 + (attempt % 3)); return true;
    default: return false;
  }
}

// How many tries in a row to make before giving up on a choice.
export function retryLimit(duel, type) {
  return type === PROCESSOR.ANNOUNCE_CARD ? duel.nameable(duel.choiceOptions()).length + 1 : 40;
}

// Keeps track of repeated choices for autoAnswer. A choice the engine refused (it says
// MSG_RETRY) is tried with the next candidate. So is a choice that comes back exactly the same
// after it was accepted (a card that asks "pick an option" until a certain option is picked),
// except chain questions, which come up the same way many times in a row on purpose.
// answer() returns 'ok', 'unsupported' (answered with a cancel) or 'stuck'.
export function makeAnswerer() {
  let lastKey = null, repeat = 0, retries = 0;
  return function answer(duel, type) {
    const w = duel.waitInfo();
    const key = `${type}:${w.args.join(',')}:${w.selectCount},${w.unselectCount},${w.chainCount},${w.optionCount}`;
    repeat = key === lastKey ? repeat + 1 : 0;
    retries = duel.retried ? retries + 1 : 0;
    lastKey = key;
    const attempt = type === PROCESSOR.SELECT_CHAIN ? retries : repeat;
    if (attempt > retryLimit(duel, type)) return 'stuck';
    if (autoAnswer(duel, type, attempt)) return 'ok';
    duel.respond(-1);
    return 'unsupported';
  };
}

// A plain computer opponent for tests and for playing alone: in Main Phase it summons, sets
// and activates what it can (a few actions a turn), attacks with everything in Battle Phase,
// then ends the turn. Returns the answer it gave, for the log.
export function botCommand(duel, type, memo) {
  const s = duel.state();
  if (memo.turn !== s.turn) { memo.turn = s.turn; memo.actions = 0; memo.attacks = 0; memo.tried = new Set(); }
  if (type === PROCESSOR.SELECT_IDLECMD) {
    if (memo.actions < 6) {
      for (const kind of [IDLE.SUMMON, IDLE.SPSUMMON, IDLE.MSET, IDLE.ACTIVATE, IDLE.SSET]) {
        const items = duel.list(kind);
        const i = items.findIndex(e => !memo.tried.has(`${kind}:${e.id}:${e.desc}`));
        if (i >= 0) {
          memo.tried.add(`${kind}:${items[i].id}:${items[i].desc}`);
          ++memo.actions;
          duel.respond((i << 16) | kind);
          return { kind, card: items[i].code };
        }
      }
    }
    if (s.phase === PHASE.MAIN1 && s.toBattle) { duel.respond(IDLE.TO_BATTLE); return { kind: 'battle' }; }
    duel.respond(IDLE.TO_END);
    return { kind: 'end' };
  }
  if (type === PROCESSOR.SELECT_BATTLECMD) {
    const attackers = duel.list(LIST.ATTACK);
    if (attackers.length > 0 && memo.attacks < 5) {
      ++memo.attacks;
      duel.respond(BATTLE.ATTACK);
      return { kind: 'attack', card: attackers[0].code };
    }
    duel.respond(s.toEnd ? BATTLE.TO_END : BATTLE.TO_MAIN2);
    return { kind: 'end' };
  }
  return null;
}
