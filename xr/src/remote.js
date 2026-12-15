// A duel played on the game's server against another person. The server runs the rules
// engine; this side keeps its own picture of the table from the engine's messages (the same
// ones the desktop client reads) and shows it through the same interface as RulesGame, so the
// table, the buttons and the choice screens work the same way.
//
//   const game = new RemoteGame(cards, { name, deck, send });   // send(bytes): to the server
//   game.listen(events => redraw());
//   connection.onPacket = (type, data) => game.receive(type, data);
//   game.start();                                                // joins the room
//
// Players are numbered from this side: 0 is always this player, 1 the opponent, whichever of
// them the engine calls player 0. Before the duel, game.lobby says how the room stands.
import { PROCESSOR, LOCATION, IDLE, BATTLE, LIST, openPlaces } from './core.js';
import { answerPrompt, POSITIONS } from './prompt.js';
import { DuelTable, emptySide } from './rules.js';
import { CTOS, STOC, ERRMSG, PLAYERCHANGE, packets, readUtf16 } from './net.js';

export const MSG = {
  RETRY: 1, HINT: 2, WAITING: 3, START: 4, WIN: 5, UPDATE_DATA: 6, UPDATE_CARD: 7,
  SELECT_BATTLECMD: 10, SELECT_IDLECMD: 11, SELECT_EFFECTYN: 12, SELECT_YESNO: 13,
  SELECT_OPTION: 14, SELECT_CARD: 15, SELECT_CHAIN: 16, SELECT_PLACE: 18, SELECT_POSITION: 19,
  SELECT_TRIBUTE: 20, SELECT_COUNTER: 22, SELECT_SUM: 23, SELECT_DISFIELD: 24, SORT_CARD: 25,
  SELECT_UNSELECT_CARD: 26, CONFIRM_DECKTOP: 30, CONFIRM_CARDS: 31, SHUFFLE_DECK: 32,
  SHUFFLE_HAND: 33, SWAP_GRAVE_DECK: 35, SHUFFLE_SET_CARD: 36, DECK_TOP: 38, SHUFFLE_EXTRA: 39,
  NEW_TURN: 40, NEW_PHASE: 41, MOVE: 50, POS_CHANGE: 53, SET: 54, SWAP: 55, SUMMONING: 60,
  SPSUMMONING: 62, FLIPSUMMONING: 64, CHAINING: 70, DRAW: 90, DAMAGE: 91, RECOVER: 92,
  LPUPDATE: 94, PAY_LPCOST: 100, ATTACK: 110, ROCK_PAPER_SCISSORS: 132, ANNOUNCE_RACE: 140,
  ANNOUNCE_ATTRIB: 141, ANNOUNCE_CARD: 142, ANNOUNCE_NUMBER: 143,
};

const HINT_SELECTMSG = 3;
const PILES = [LOCATION.DECK, LOCATION.HAND, LOCATION.GRAVE, LOCATION.REMOVED, LOCATION.EXTRA];
const FACEUP = 0x5, DEFENSE = 0xc;
const QUERY_CODE = 0x1, QUERY_POSITION = 0x2;

class Reader {
  constructor(bytes) {
    this.b = bytes;
    this.v = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
    this.at = 0;
  }
  u8() { return this.b[this.at++]; }
  u16() { const x = this.v.getUint16(this.at, true); this.at += 2; return x; }
  i32() { const x = this.v.getInt32(this.at, true); this.at += 4; return x; }
  u32() { const x = this.v.getUint32(this.at, true); this.at += 4; return x; }
  get left() { return this.b.length - this.at; }
}

function emptyZones() {
  return {
    [LOCATION.DECK]: [], [LOCATION.HAND]: [], [LOCATION.GRAVE]: [], [LOCATION.REMOVED]: [], [LOCATION.EXTRA]: [],
    [LOCATION.MZONE]: Array(7).fill(null), [LOCATION.SZONE]: Array(8).fill(null),
  };
}

export class RemoteGame extends DuelTable {
  // cards: Map code -> card info (for names and texts); deck: { main, extra };
  // send(bytes): writes a packet to the server.
  constructor(cards, { name = 'Player', deck, password = '', send }) {
    super();
    this.cards = cards;
    this.name = name;
    this.deck = deck;
    this.password = password;
    this.send = send;
    this.lobby = { stage: 'connecting', host: false, pos: -1, opponent: null, ready: false, opponentReady: false, error: null, info: null };
    this.listeners = [];
    this.me = 0; // the engine's number for this player
    this.nextUid = 1;
    this.instances = new Map();
    this.z = [emptyZones(), emptyZones()];
    this.state = { turn: 0, phase: 0, turnPlayer: 0, lp: [8000, 8000], toBattle: false, toMain2: false, toEnd: false };
    this.sides = [emptySide(8000), emptySide(8000)];
    this.emz = [null, null];
    this.hints = [0, 0];
    this.prompt = null;
    this.rejected = false;
    this.waiting = 0;
    this.waitingFor = -1;
    this.commands = null;
    this.ended = false;
    this.result = null;
    this.lastSelect = null;
    this.events = [];
  }

  listen(fn) { this.listeners.push(fn); }

  start() {
    this.lobby.stage = 'joining';
    this.send(packets.playerInfo(this.name));
    this.send(packets.joinGame(this.password));
    this._changed([]);
  }

  // The engine's player number <-> this side's (0 = me). The mapping is its own inverse.
  L(p) { return this.me === 0 ? p : 1 - p; }

  receive(type, data) {
    const events = [];
    const r = new Reader(data);
    switch (type) {
      case STOC.JOIN_GAME: {
        const info = { lflist: r.u32(), rule: r.u8(), mode: r.u8(), duelRule: r.u8(), noCheckDeck: r.u8(), noShuffleDeck: r.u8() };
        r.at += 3;
        info.lp = r.i32();
        info.hand = r.u8();
        info.draw = r.u8();
        info.timeLimit = r.u16();
        this.lobby.info = info;
        this.lobby.stage = 'room';
        this.state.lp = [info.lp, info.lp];
        break;
      }
      case STOC.TYPE_CHANGE: {
        const t = r.u8();
        this.lobby.host = !!(t & 0x10);
        this.lobby.pos = t & 0xf;
        if (this.lobby.pos > 1) {
          this.lobby.error = 'full';
          break;
        }
        if (!this.lobby.ready && !this.lobby.sentDeck) {
          this.lobby.sentDeck = true;
          this.send(packets.updateDeck(this.deck));
          this.send(packets.simple(CTOS.HS_READY));
        }
        break;
      }
      case STOC.HS_PLAYER_ENTER: {
        const name = readUtf16(data, 0);
        const pos = data[40];
        if (pos !== this.lobby.pos && pos < 2) this.lobby.opponent = name;
        break;
      }
      case STOC.HS_PLAYER_CHANGE: {
        const b = r.u8();
        const pos = b >> 4, st = b & 0xf;
        const mine = pos === this.lobby.pos;
        if (st === PLAYERCHANGE.READY || st === PLAYERCHANGE.NOTREADY) {
          if (mine) this.lobby.ready = st === PLAYERCHANGE.READY;
          else this.lobby.opponentReady = st === PLAYERCHANGE.READY;
        } else if (st === PLAYERCHANGE.LEAVE && !mine) {
          this.lobby.opponent = null;
          this.lobby.opponentReady = false;
        }
        this._maybeStart();
        break;
      }
      case STOC.ERROR_MSG: {
        const msg = r.u8();
        r.at += 3;
        const code = r.u32();
        this.lobby.error = msg === ERRMSG.DECKERROR ? 'deck' : msg === ERRMSG.VERERROR ? 'version' : msg === ERRMSG.JOINERROR ? 'join' : 'other';
        this.lobby.errorCode = code;
        if (msg === ERRMSG.DECKERROR) { this.lobby.ready = false; this.lobby.sentDeck = false; }
        break;
      }
      case STOC.DUEL_START:
        this.lobby.stage = 'duel';
        this.lobby.started = true;
        break;
      case STOC.SELECT_HAND:
        this.prompt = { kind: 'rps', type: PROCESSOR.ROCK_PAPER_SCISSORS, player: 0, hint: 0, lobby: 'hand' };
        this.waitingFor = 0;
        break;
      case STOC.HAND_RESULT:
        events.push({ type: 'hands', mine: data[0], theirs: data[1] });
        break;
      case STOC.SELECT_TP:
        this.prompt = { kind: 'yesno', type: PROCESSOR.SELECT_YESNO, player: 0, hint: 0, desc: 0, textKey: 'goFirst', lobby: 'tp' };
        this.waitingFor = 0;
        break;
      case STOC.TIME_LIMIT: {
        const player = r.u8();
        r.at += 1;
        this.timeLeft = [0, 0];
        this.timeLeft[this.L(player)] = r.u16();
        if (this.L(player) === 0) this.send(packets.simple(CTOS.TIME_CONFIRM));
        break;
      }
      case STOC.GAME_MSG:
        this._message(data, events, false);
        break;
      case STOC.DUEL_END:
        this.ended = true;
        this.prompt = null;
        this.waitingFor = -1;
        break;
      default:
        return;
    }
    this._changed(events);
  }

  // Called when the connection to the server is gone.
  disconnected() {
    if (!this.ended) {
      this.lobby.error = this.lobby.error ?? 'disconnected';
      this.ended = true;
      this.prompt = null;
      this.waitingFor = -1;
    }
    this._changed([]);
  }

  _maybeStart() {
    const l = this.lobby;
    if (l.host && l.ready && l.opponentReady && l.opponent !== null && !l.started && !l.startSent) {
      l.startSent = true;
      this.send(packets.simple(CTOS.HS_START));
    }
  }

  _changed(events) {
    this.sync();
    this.events = events;
    for (const fn of this.listeners) fn(events);
  }

  // ---------- the table ----------
  _new(code, pos) {
    const inst = { uid: this.nextUid++, code: code >>> 0, pos, ovl: [] };
    this.instances.set(inst.uid, inst);
    return inst;
  }

  _get(p, l, s, ss = 0) {
    if (l & LOCATION.OVERLAY) return this.z[p][LOCATION.MZONE][s]?.ovl[ss] ?? null;
    const list = this.z[p][l];
    return list ? list[s] ?? null : null;
  }

  _remove(p, l, s, ss = 0) {
    if (l & LOCATION.OVERLAY) {
      const host = this.z[p][LOCATION.MZONE][s];
      return host ? host.ovl.splice(ss, 1)[0] ?? null : null;
    }
    const list = this.z[p][l];
    if (!list) return null;
    if (PILES.includes(l)) return list.splice(s, 1)[0] ?? null;
    const c = list[s] ?? null;
    list[s] = null;
    return c;
  }

  _add(inst, p, l, s, pos) {
    inst.pos = pos;
    if (l & LOCATION.OVERLAY) {
      const host = this.z[p][LOCATION.MZONE][s];
      if (host) host.ovl.push(inst);
      return;
    }
    const list = this.z[p][l];
    if (!list) return;
    if (l === LOCATION.DECK) {
      if (s !== 0 || list.length === 0) list.push(inst); else list.unshift(inst);
    } else if (l === LOCATION.EXTRA) {
      const faceUp = list.filter(c => c.pos & FACEUP).length;
      if (faceUp === 0 || (pos & FACEUP)) list.push(inst); else list.splice(list.length - faceUp, 0, inst);
    } else if (PILES.includes(l)) list.push(inst);
    else list[s] = inst;
  }

  _setCode(inst, code) {
    if (inst && code) inst.code = code & 0x7fffffff;
  }

  // Builds what the table drawing code reads (sides, emz, instances) from this.z.
  sync() {
    this.emz = [null, null];
    for (const p of [0, 1]) {
      const z = this.z[p];
      const side = emptySide(this.state.lp[p]);
      const put = (name, list, faceUp) => {
        for (const c of list) {
          side[name].push(c.uid);
          this._keep(c, p, faceUp(c), false);
        }
      };
      put('deck', z[LOCATION.DECK], () => false);
      put('hand', z[LOCATION.HAND], () => true);
      put('extra', z[LOCATION.EXTRA], c => (c.pos & FACEUP) !== 0);
      put('grave', z[LOCATION.GRAVE], () => true);
      put('banished', z[LOCATION.REMOVED], c => (c.pos & FACEUP) !== 0);
      z[LOCATION.MZONE].forEach((c, seq) => {
        if (!c) return;
        if (seq >= 5) this.emz[p === 0 ? seq - 5 : 6 - seq] = c.uid;
        else side.mzone[seq] = c.uid;
        this._keep(c, p, (c.pos & FACEUP) !== 0, (c.pos & DEFENSE) !== 0);
      });
      z[LOCATION.SZONE].forEach((c, seq) => {
        if (!c) return;
        if (seq === 5) side.field[0] = c.uid;
        else if (seq < 5) side.szone[seq] = c.uid;
        else return;
        this._keep(c, p, (c.pos & FACEUP) !== 0, false);
      });
      this.sides[p] = side;
    }
  }

  _keep(c, owner, faceUp, defense) {
    Object.assign(c, { owner, faceUp, defense, overlays: c.ovl.length });
  }

  // ---------- engine messages ----------
  _message(data, events, replay) {
    const r = new Reader(data);
    const type = r.u8();
    const L = p => this.L(p);
    switch (type) {
      case MSG.RETRY:
        if (this.lastSelect) {
          this.rejected = true;
          this._message(this.lastSelect, events, true);
        }
        return;
      case MSG.HINT: {
        const t = r.u8(), player = r.u8(), value = r.u32();
        if (t === HINT_SELECTMSG && player < 2) this.hints[L(player)] = value;
        return;
      }
      case MSG.WAITING:
        this.waitingFor = -1;
        this.prompt = null;
        return;
      case MSG.START: {
        const playerType = r.u8();
        this.me = playerType & 0xf;
        r.u8(); // duel rule
        const lp0 = r.i32(), lp1 = r.i32();
        this.state.lp[L(0)] = lp0;
        this.state.lp[L(1)] = lp1;
        this.z = [emptyZones(), emptyZones()];
        this.instances.clear();
        for (const p of [0, 1]) {
          const deck = r.u16(), extra = r.u16();
          const z = this.z[L(p)];
          for (let i = 0; i < deck; ++i) z[LOCATION.DECK].push(this._new(0, 0xa));
          for (let i = 0; i < extra; ++i) z[LOCATION.EXTRA].push(this._new(0, 0xa));
        }
        this.state.turn = 0;
        this.lobby.stage = 'duel';
        return;
      }
      case MSG.WIN: {
        const w = r.u8();
        this.result = { winner: w < 2 ? L(w) : null, reason: r.u8() };
        this.ended = true;
        this.prompt = null;
        this.waitingFor = -1;
        return;
      }
      case MSG.UPDATE_DATA: {
        const p = L(r.u8()), loc = r.u8();
        const list = this.z[p][loc];
        if (!list) return;
        for (let i = 0; i < list.length && r.left >= 4; ++i) {
          const start = r.at;
          const len = r.i32();
          if (len > 4) this._query(list[i], r);
          r.at = start + Math.max(len, 4);
        }
        return;
      }
      case MSG.UPDATE_CARD: {
        const p = L(r.u8()), loc = r.u8(), seq = r.u8();
        const len = r.i32();
        if (len > 4) this._query(this._get(p, loc, seq), r);
        return;
      }
      case MSG.SELECT_BATTLECMD:
      case MSG.SELECT_IDLECMD:
        this._command(type, r, data);
        return;
      case MSG.SELECT_EFFECTYN: case MSG.SELECT_YESNO: case MSG.SELECT_OPTION: case MSG.SELECT_CARD:
      case MSG.SELECT_CHAIN: case MSG.SELECT_PLACE: case MSG.SELECT_POSITION: case MSG.SELECT_TRIBUTE:
      case MSG.SELECT_COUNTER: case MSG.SELECT_SUM: case MSG.SELECT_DISFIELD: case MSG.SORT_CARD:
      case MSG.SELECT_UNSELECT_CARD: case MSG.ROCK_PAPER_SCISSORS: case MSG.ANNOUNCE_RACE:
      case MSG.ANNOUNCE_ATTRIB: case MSG.ANNOUNCE_CARD: case MSG.ANNOUNCE_NUMBER: {
        if (!replay) this.rejected = false;
        this.lastSelect = data;
        const prompt = this._readPrompt(type, r);
        this.commands = null;
        this.waiting = prompt.type;
        this.waitingFor = 0;
        const auto = this.rejected ? undefined : trivialPicks(prompt);
        if (auto !== undefined) {
          this.prompt = null;
          this._answer(prompt, auto);
          this.waitingFor = -1;
        } else this.prompt = prompt;
        return;
      }
      case MSG.CONFIRM_DECKTOP:
      case MSG.CONFIRM_CARDS: {
        r.u8();
        if (type === MSG.CONFIRM_CARDS) r.u8();
        const n = r.u8();
        for (let i = 0; i < n; ++i) {
          const code = r.u32(), c = L(r.u8()), l = r.u8(), s = r.u8();
          if (type === MSG.CONFIRM_DECKTOP) {
            const deck = this.z[c][LOCATION.DECK];
            this._setCode(deck[deck.length - 1 - s], code);
          } else this._setCode(this._get(c, l, s), code);
        }
        return;
      }
      case MSG.SHUFFLE_DECK: {
        for (const c of this.z[L(r.u8())][LOCATION.DECK]) c.code = 0;
        return;
      }
      case MSG.SHUFFLE_HAND:
      case MSG.SHUFFLE_EXTRA: {
        const p = L(r.u8()), n = r.u8();
        const list = this.z[p][type === MSG.SHUFFLE_HAND ? LOCATION.HAND : LOCATION.EXTRA];
        const hidden = type === MSG.SHUFFLE_HAND ? list : list.filter(c => !(c.pos & FACEUP));
        for (let i = 0; i < n && i < hidden.length; ++i) hidden[i].code = r.u32() & 0x7fffffff;
        return;
      }
      case MSG.SWAP_GRAVE_DECK: {
        const z = this.z[L(r.u8())];
        [z[LOCATION.GRAVE], z[LOCATION.DECK]] = [z[LOCATION.DECK], z[LOCATION.GRAVE]];
        return;
      }
      case MSG.SHUFFLE_SET_CARD: {
        const loc = r.u8(), n = r.u8();
        const from = [], to = [];
        for (let i = 0; i < n; ++i) from.push([L(r.u8()), r.u8(), r.u8(), r.u8()]);
        for (let i = 0; i < n; ++i) to.push([L(r.u8()), r.u8(), r.u8(), r.u8()]);
        const cards = from.map(([c, , s]) => this._remove(c, loc, s));
        cards.forEach((card, i) => {
          if (!card) return;
          const [c, , s] = to[i];
          if (c > 1) return;
          card.code = 0;
          this._add(card, c, loc, s, card.pos);
        });
        return;
      }
      case MSG.DECK_TOP: {
        const p = L(r.u8()), seq = r.u8(), code = r.u32();
        const deck = this.z[p][LOCATION.DECK];
        this._setCode(deck[deck.length - 1 - seq], code);
        return;
      }
      case MSG.NEW_TURN:
        this.state.turn += 1;
        this.state.turnPlayer = L(r.u8());
        return;
      case MSG.NEW_PHASE:
        this.state.phase = r.u16();
        return;
      case MSG.MOVE: {
        const code = r.u32();
        const pc = r.u8(), pl = r.u8(), ps = r.u8(), pp = r.u8();
        const cc = r.u8(), cl = r.u8(), cs = r.u8(), cp = r.u8();
        if (pl === 0) {
          if (cl !== 0) this._add(this._new(code, cp), L(cc), cl, cs, cp);
          return;
        }
        // From an Xyz Monster's materials the last byte is the material's place, not a position.
        const card = this._remove(L(pc), pl, ps, pp);
        if (!card) return;
        if (cl === 0) { this.instances.delete(card.uid); return; }
        if (code || cl === LOCATION.EXTRA) card.code = code & 0x7fffffff;
        if (cl === LOCATION.DECK && !code) card.code = 0;
        this._add(card, L(cc), cl, cs, cl & LOCATION.OVERLAY ? card.pos : cp);
        return;
      }
      case MSG.POS_CHANGE: {
        const code = r.u32(), c = L(r.u8()), l = r.u8(), s = r.u8();
        r.u8();
        const card = this._get(c, l, s);
        if (card) { card.pos = r.u8(); this._setCode(card, code); }
        return;
      }
      case MSG.SET: {
        const code = r.u32(), c = L(r.u8()), l = r.u8();
        if (c === 1) events.push({ type: 'bot', kind: l === LOCATION.MZONE ? 'mset' : 'sset', code });
        return;
      }
      case MSG.SWAP: {
        const a = [r.u32(), L(r.u8()), r.u8(), r.u8(), r.u8()];
        const b = [r.u32(), L(r.u8()), r.u8(), r.u8(), r.u8()];
        const ca = this._remove(a[1], a[2], a[3]);
        const cb = this._remove(b[1], b[2], b[3]);
        if (ca) this._add(ca, b[1], b[2], b[3], ca.pos);
        if (cb) this._add(cb, a[1], a[2], a[3], cb.pos);
        return;
      }
      case MSG.SUMMONING:
      case MSG.SPSUMMONING:
      case MSG.FLIPSUMMONING: {
        const code = r.u32(), c = L(r.u8());
        if (c === 1) events.push({ type: 'bot', kind: type === MSG.SPSUMMONING ? 'spsummon' : type === MSG.FLIPSUMMONING ? 'reposition' : 'summon', code });
        return;
      }
      case MSG.CHAINING: {
        const code = r.u32(), c = L(r.u8());
        if (c === 1) events.push({ type: 'bot', kind: 'activate', code });
        return;
      }
      case MSG.ATTACK: {
        const c = L(r.u8()), l = r.u8(), s = r.u8();
        const card = this._get(c, l, s);
        if (c === 1 && card) events.push({ type: 'bot', kind: 'attack', code: card.code });
        return;
      }
      case MSG.DRAW: {
        const p = L(r.u8()), n = r.u8();
        const z = this.z[p];
        for (let i = 0; i < n; ++i) {
          const code = r.u32();
          const card = z[LOCATION.DECK].pop() ?? this._new(0, 0xa);
          card.code = code & 0x7fffffff;
          card.pos = 0;
          z[LOCATION.HAND].push(card);
        }
        return;
      }
      case MSG.DAMAGE:
      case MSG.PAY_LPCOST: {
        const p = L(r.u8());
        this.state.lp[p] = Math.max(0, this.state.lp[p] - r.i32());
        return;
      }
      case MSG.RECOVER: {
        const p = L(r.u8());
        this.state.lp[p] += r.i32();
        return;
      }
      case MSG.LPUPDATE: {
        const p = L(r.u8());
        this.state.lp[p] = r.i32();
        return;
      }
      default:
    }
  }

  _query(card, r) {
    if (!card) return;
    const flag = r.u32();
    if (flag & QUERY_CODE) card.code = r.u32();
    if (flag & QUERY_POSITION) card.pos = (r.u32() >>> 24) & 0xff;
  }

  // A card in a choice: (code, controller, location, sequence[, extra byte]) as an entry the
  // choice screens read. Cards the choice names in the Deck (or nowhere) get a stand-in id.
  _entry(code, c, l, s, ss, more = {}) {
    let card = l === LOCATION.DECK || l === 0 ? null : this._get(c, l, s, ss);
    if (!card) card = { uid: -(this.nextUid++), code, pos: 0 };
    else this._setCode(card, code);
    return { id: card.uid, code: code & 0x7fffffff || card.code, controller: c, location: l, sequence: s, position: card.pos ?? 0, param: 0, group: 0, ...more };
  }

  _command(type, r, data) {
    this.lastSelect = data;
    this.rejected = false;
    const L = p => this.L(p);
    r.u8();
    const cards = (withDesc, extra = 0) => {
      const n = r.u8(), out = [];
      for (let i = 0; i < n; ++i) {
        const code = r.u32(), c = L(r.u8()), l = r.u8(), s = r.u8();
        const desc = withDesc ? r.u32() : 0;
        r.at += extra;
        const card = this._get(c, l, s);
        if (card) this._setCode(card, code);
        out.push({ id: card?.uid ?? 0, code, desc });
      }
      return out;
    };
    const lists = {};
    if (type === MSG.SELECT_BATTLECMD) {
      lists[LIST.ACTIVATE] = cards(true);
      lists[LIST.ATTACK] = cards(false, 1);
      this.state.toMain2 = !!r.u8();
      this.state.toEnd = !!r.u8();
      this.state.toBattle = false;
      this.waiting = PROCESSOR.SELECT_BATTLECMD;
    } else {
      lists[LIST.SUMMON] = cards(false);
      lists[LIST.SPSUMMON] = cards(false);
      lists[LIST.REPOSITION] = cards(false);
      lists[LIST.MSET] = cards(false);
      lists[LIST.SSET] = cards(false);
      lists[LIST.ACTIVATE] = cards(true);
      this.state.toBattle = !!r.u8();
      this.state.toEnd = !!r.u8();
      this.state.toMain2 = false;
      this.waiting = PROCESSOR.SELECT_IDLECMD;
    }
    this.commands = lists;
    this.prompt = null;
    this.waitingFor = 0;
  }

  _readPrompt(type, r) {
    const L = p => this.L(p);
    r.u8(); // the choosing player: always this one
    const base = { player: 0, hint: this.hints[0] };
    const info = (n, extra) => {
      const out = [];
      for (let i = 0; i < n; ++i) {
        const code = r.u32(), c = L(r.u8()), l = r.u8(), s = r.u8();
        out.push(extra(code, c, l, s));
      }
      return out;
    };
    switch (type) {
      case MSG.SELECT_YESNO: return { ...base, type: PROCESSOR.SELECT_YESNO, kind: 'yesno', desc: r.u32() };
      case MSG.SELECT_EFFECTYN: {
        const code = r.u32(), c = L(r.u8()), l = r.u8(), s = r.u8(), ss = r.u8();
        const card = this._entry(code, c, l, s, ss, { group: 3 });
        return { ...base, type: PROCESSOR.SELECT_EFFECTYN, kind: 'yesno', desc: r.u32(), card };
      }
      case MSG.SELECT_OPTION: {
        const n = r.u8(), options = [];
        for (let i = 0; i < n; ++i) options.push(r.u32());
        return { ...base, type: PROCESSOR.SELECT_OPTION, kind: 'option', options };
      }
      case MSG.SELECT_CARD:
      case MSG.SELECT_TRIBUTE: {
        const cancelable = !!r.u8(), min = r.u8(), max = r.u8(), n = r.u8();
        const cards = info(n, (code, c, l, s) => {
          const last = r.u8();
          return this._entry(code, c, l, s, last, type === MSG.SELECT_TRIBUTE ? { param: last } : {});
        });
        return { ...base, type: type === MSG.SELECT_TRIBUTE ? PROCESSOR.SELECT_TRIBUTE_P : PROCESSOR.SELECT_CARD, kind: 'cards', cancelable, min, max, cards, weighted: type === MSG.SELECT_TRIBUTE };
      }
      case MSG.SELECT_UNSELECT_CARD: {
        const finishable = !!r.u8(), cancelable = !!r.u8(), min = r.u8(), max = r.u8();
        const select = info(r.u8(), (code, c, l, s) => this._entry(code, c, l, s, r.u8()));
        const unselect = info(r.u8(), (code, c, l, s) => this._entry(code, c, l, s, r.u8(), { group: 1 }));
        return { ...base, type: PROCESSOR.SELECT_UNSELECT_CARD, kind: 'unselect', cancelable, finishable, min, max, select, unselect };
      }
      case MSG.SELECT_CHAIN: {
        const n = r.u8();
        r.u8(); // specount
        r.u32(); r.u32(); // hints
        const chains = [];
        for (let i = 0; i < n; ++i) {
          r.u8(); // flag
          const forced = !!r.u8();
          const code = r.u32(), c = L(r.u8()), l = r.u8(), s = r.u8(), ss = r.u8();
          const desc = r.u32();
          chains.push(this._entry(code, c, l, s, ss, { group: 4, forced, desc, position: 0 }));
        }
        return { ...base, type: PROCESSOR.SELECT_CHAIN, kind: 'chain', chains, forced: chains.some(c => c.forced) };
      }
      case MSG.SELECT_PLACE:
      case MSG.SELECT_DISFIELD: {
        const count = r.u8(), flag = r.u32();
        // The flag is seen from the choosing player, who is player 0 here too.
        return { ...base, type: type === MSG.SELECT_PLACE ? PROCESSOR.SELECT_PLACE : PROCESSOR.SELECT_DISFIELD, kind: 'place', field: type === MSG.SELECT_DISFIELD, flag, count: Math.max(count, 1), optional: count === 0, places: openPlaces(0, flag) };
      }
      case MSG.SELECT_POSITION: {
        const code = r.u32(), positions = r.u8();
        return { ...base, type: PROCESSOR.SELECT_POSITION, kind: 'position', code, positions: POSITIONS.filter(p => positions & p) };
      }
      case MSG.SELECT_COUNTER: {
        const counter = r.u16(), count = r.u16();
        const cards = info(r.u8(), (code, c, l, s) => this._entry(code, c, l, s, 0, { param: r.u16() }));
        return { ...base, type: PROCESSOR.SELECT_COUNTER, kind: 'counter', counter, count, cards };
      }
      case MSG.SELECT_SUM: {
        r.at -= 1; // SELECT_SUM has its mode before the player
        const mode = r.u8();
        r.u8();
        const acc = r.u32(), min = r.u8(), max = r.u8();
        const must = info(r.u8(), (code, c, l, s) => this._entry(code, c, l, s, 0, { param: r.u32(), group: 2 }));
        const cards = info(r.u8(), (code, c, l, s) => this._entry(code, c, l, s, 0, { param: r.u32() }));
        return { ...base, type: PROCESSOR.SELECT_SUM, kind: 'sum', acc, min, max, exact: mode === 0, must, cards };
      }
      case MSG.SORT_CARD: {
        const cards = info(r.u8(), (code, c, l, s) => this._entry(code, c, l, s, 0));
        return { ...base, type: PROCESSOR.SORT_CARD, kind: 'sort', cards };
      }
      case MSG.ANNOUNCE_RACE:
      case MSG.ANNOUNCE_ATTRIB: {
        const count = r.u8(), available = r.u32();
        const race = type === MSG.ANNOUNCE_RACE;
        return { ...base, type: race ? PROCESSOR.ANNOUNCE_RACE : PROCESSOR.ANNOUNCE_ATTRIB, kind: 'flags', family: race ? 'race' : 'attribute', count: Math.max(count, 1), available };
      }
      case MSG.ANNOUNCE_NUMBER: {
        const n = r.u8(), numbers = [];
        for (let i = 0; i < n; ++i) numbers.push(r.u32());
        return { ...base, type: PROCESSOR.ANNOUNCE_NUMBER, kind: 'number', numbers };
      }
      case MSG.ANNOUNCE_CARD: {
        const n = r.u8(), ops = [];
        for (let i = 0; i < n; ++i) ops.push(r.u32());
        const all = [...this.cards.values()];
        const fit = all.filter(c => declarable(c, ops));
        return { ...base, type: PROCESSOR.ANNOUNCE_CARD, kind: 'name', codes: (fit.length ? fit : all).map(c => c.code) };
      }
      case MSG.ROCK_PAPER_SCISSORS:
        return { ...base, type: PROCESSOR.ROCK_PAPER_SCISSORS, kind: 'rps' };
      default:
        return { ...base, type, kind: 'unknown' };
    }
  }

  // ---------- answers ----------
  _answer(prompt, picks) {
    if (prompt.lobby === 'hand') { this.send(packets.handResult(picks)); return; }
    if (prompt.lobby === 'tp') { this.send(packets.tpResult(picks)); return; }
    // Places are named from this side; the engine wants its own player numbers.
    const mapped = prompt.kind === 'place' ? picks.map(([p, l, s]) => [this.L(p), l, s]) : picks;
    answerPrompt({
      respond: v => this.send(packets.responseInt(v)),
      respondBytes: b => this.send(packets.response(b)),
    }, prompt, mapped);
  }

  cardActions(uid) {
    if (this.ended || this.waitingFor !== 0 || this.prompt || !this.commands) return [];
    const out = [];
    const add = (kind, key, encode) => {
      let n = 0;
      (this.commands[kind] ?? []).forEach((e, i) => { if (e.id === uid) out.push({ key, response: encode(i), n: n++ }); });
    };
    if (this.waiting === PROCESSOR.SELECT_IDLECMD) {
      add(LIST.SUMMON, 'summon', i => (i << 16) | IDLE.SUMMON);
      add(LIST.SPSUMMON, 'spsummon', i => (i << 16) | IDLE.SPSUMMON);
      add(LIST.MSET, 'mset', i => (i << 16) | IDLE.MSET);
      add(LIST.SSET, 'sset', i => (i << 16) | IDLE.SSET);
      add(LIST.REPOSITION, 'reposition', i => (i << 16) | IDLE.REPOSITION);
      add(LIST.ACTIVATE, 'activate', i => (i << 16) | IDLE.ACTIVATE);
    } else {
      add(LIST.ATTACK, 'attack', i => (i << 16) | BATTLE.ATTACK);
      add(LIST.ACTIVATE, 'activate', i => (i << 16) | BATTLE.ACTIVATE);
    }
    return out;
  }

  phaseActions() {
    if (this.ended || this.waitingFor !== 0 || this.prompt || !this.commands) return [];
    const s = this.state, out = [];
    if (this.waiting === PROCESSOR.SELECT_IDLECMD) {
      if (s.toBattle) out.push({ key: 'toBattle', response: IDLE.TO_BATTLE });
      if (s.toEnd) out.push({ key: 'endTurn', response: IDLE.TO_END });
    } else {
      if (s.toMain2) out.push({ key: 'toMain2', response: BATTLE.TO_MAIN2 });
      if (s.toEnd) out.push({ key: 'endTurn', response: BATTLE.TO_END });
    }
    return out;
  }

  activeCards() {
    const ids = new Set();
    if (this.ended || this.waitingFor !== 0 || this.prompt || !this.commands) return ids;
    for (const list of Object.values(this.commands)) for (const e of list) ids.add(e.id);
    return ids;
  }

  // What this side can do in Main Phase or Battle Phase, as the engine listed it.
  list(kind) { return this.commands?.[kind] ?? []; }

  perform(response) {
    if (this.ended || this.waitingFor !== 0 || this.prompt || !this.commands) return [];
    this.waitingFor = -1;
    this.commands = null;
    this.send(packets.responseInt(response));
    this.sync();
    return [];
  }

  answer(picks) {
    if (this.ended || !this.prompt) return [];
    const p = this.prompt;
    this.prompt = null;
    this.waitingFor = -1;
    this._answer(p, picks);
    return [];
  }

  surrender() {
    if (!this.ended) this.send(packets.simple(CTOS.SURRENDER));
  }

  winner() {
    if (!this.ended) return null;
    return this.result ? this.result.winner : null;
  }
}

// A choice with only one possible answer, answered without asking (as RulesGame does).
export function trivialPicks(p) {
  if (p.kind === 'chain' && p.chains.length === 0) return -1;
  if (p.kind === 'place' && p.count === 1 && p.places.length === 1) return [p.places[0]];
  if (p.kind === 'option' && p.options.length === 1) return 0;
  if (p.kind === 'position' && p.positions.length === 1) return p.positions[0];
  if (p.kind === 'cards' && !p.weighted && !p.cancelable && p.cards.length > 0 && p.min === p.cards.length && p.max === p.cards.length) return p.cards.map((_, i) => i);
  return undefined;
}

const OP = {
  ADD: 0x40000000, SUB: 0x40000001, MUL: 0x40000002, DIV: 0x40000003, AND: 0x40000004, OR: 0x40000005,
  NEG: 0x40000006, NOT: 0x40000007, ISCODE: 0x40000100, ISSETCARD: 0x40000101, ISTYPE: 0x40000102,
  ISRACE: 0x40000103, ISATTRIBUTE: 0x40000104,
};
const TYPE_TOKEN = 0x4000;

// Whether a card can be named for a "declare a card name" choice: the engine sends the rule as
// a small stack program (the same test as is_declarable in ocgcore). Archetypes are not in the
// card data here, so an archetype test counts as passed; the engine checks again.
export function declarable(card, ops) {
  if (card.type & TYPE_TOKEN) return false;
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
