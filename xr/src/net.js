// The game's network protocol (the same packets the desktop client sends to a ygopro host),
// carried over a WebSocket so a browser can play on the game's own server.
//
// Every packet is: uint16 length (of what follows), uint8 type, then its data. One WebSocket
// message may hold several packets or part of one, so incoming bytes go through a
// PacketSplitter. Text is UTF-16LE in fixed fields of 20 units.

export const PRO_VERSION = 0x1362;

export const CTOS = {
  RESPONSE: 0x1, UPDATE_DECK: 0x2, HAND_RESULT: 0x3, TP_RESULT: 0x4,
  PLAYER_INFO: 0x10, JOIN_GAME: 0x12, LEAVE_GAME: 0x13, SURRENDER: 0x14, TIME_CONFIRM: 0x15,
  CHAT: 0x16, HS_TODUELIST: 0x20, HS_READY: 0x22, HS_NOTREADY: 0x23, HS_START: 0x25,
};

export const STOC = {
  GAME_MSG: 0x1, ERROR_MSG: 0x2, SELECT_HAND: 0x3, SELECT_TP: 0x4, HAND_RESULT: 0x5,
  DECK_COUNT: 0x9, JOIN_GAME: 0x12, TYPE_CHANGE: 0x13, DUEL_START: 0x15, DUEL_END: 0x16,
  REPLAY: 0x17, TIME_LIMIT: 0x18, CHAT: 0x19, HS_PLAYER_ENTER: 0x20, HS_PLAYER_CHANGE: 0x21,
  HS_WATCH_CHANGE: 0x22,
};

export const ERRMSG = { JOINERROR: 1, DECKERROR: 2, SIDEERROR: 3, VERERROR: 4 };
export const PLAYERCHANGE = { OBSERVE: 0x8, READY: 0x9, NOTREADY: 0xa, LEAVE: 0xb };

export function encodePacket(type, body = new Uint8Array(0)) {
  const out = new Uint8Array(3 + body.length);
  const len = body.length + 1;
  out[0] = len & 0xff;
  out[1] = len >> 8;
  out[2] = type;
  out.set(body, 3);
  return out;
}

export class PacketSplitter {
  constructor() { this.buf = new Uint8Array(0); }

  // Takes bytes as they arrive and returns the whole packets in them: [{ type, data }].
  push(chunk) {
    const merged = new Uint8Array(this.buf.length + chunk.length);
    merged.set(this.buf);
    merged.set(chunk, this.buf.length);
    const out = [];
    let at = 0;
    while (merged.length - at >= 2) {
      const len = merged[at] | (merged[at + 1] << 8);
      if (merged.length - at - 2 < len) break;
      if (len > 0) out.push({ type: merged[at + 2], data: merged.slice(at + 3, at + 2 + len) });
      at += 2 + len;
    }
    this.buf = merged.slice(at);
    return out;
  }
}

export function utf16(text, units = 20) {
  const out = new Uint8Array(units * 2);
  const n = Math.min(text.length, units - 1);
  for (let i = 0; i < n; ++i) {
    const c = text.charCodeAt(i);
    out[i * 2] = c & 0xff;
    out[i * 2 + 1] = c >> 8;
  }
  return out;
}

export function readUtf16(bytes, offset = 0, units = 20) {
  let s = '';
  for (let i = 0; i < units; ++i) {
    const c = bytes[offset + i * 2] | (bytes[offset + i * 2 + 1] << 8);
    if (!c) break;
    s += String.fromCharCode(c);
  }
  return s;
}

function u32(values) {
  const out = new Uint8Array(values.length * 4);
  const v = new DataView(out.buffer);
  values.forEach((x, i) => v.setUint32(i * 4, x >>> 0, true));
  return out;
}

export const packets = {
  playerInfo: name => encodePacket(CTOS.PLAYER_INFO, utf16(name)),
  joinGame: (password = '', version = PRO_VERSION) => {
    const body = new Uint8Array(8 + 40);
    const v = new DataView(body.buffer);
    v.setUint16(0, version, true);
    v.setUint32(4, 0, true);
    body.set(utf16(password), 8);
    return encodePacket(CTOS.JOIN_GAME, body);
  },
  // The desktop client sends the Main Deck and the Extra Deck together as "main".
  updateDeck: ({ main, extra = [], side = [] }) =>
    encodePacket(CTOS.UPDATE_DECK, u32([main.length + extra.length, side.length, ...main, ...extra, ...side])),
  response: bytes => encodePacket(CTOS.RESPONSE, Uint8Array.from(bytes)),
  responseInt: value => encodePacket(CTOS.RESPONSE, u32([value])),
  handResult: hand => encodePacket(CTOS.HAND_RESULT, Uint8Array.of(hand)),
  tpResult: first => encodePacket(CTOS.TP_RESULT, Uint8Array.of(first ? 1 : 0)),
  simple: type => encodePacket(type),
};

// A WebSocket to a game server. onPacket(type, data) gets each whole packet; onClose(reason)
// runs once when the connection ends or fails.
export class Connection {
  constructor(url, { WebSocketImpl = globalThis.WebSocket, onOpen, onPacket, onClose } = {}) {
    this.splitter = new PacketSplitter();
    this.closed = false;
    this.onPacket = onPacket ?? (() => {});
    this.onClose = onClose ?? (() => {});
    this.ws = new WebSocketImpl(url);
    this.ws.binaryType = 'arraybuffer';
    this.ws.onopen = () => onOpen?.();
    this.ws.onmessage = e => {
      if (!(e.data instanceof ArrayBuffer)) return;
      for (const p of this.splitter.push(new Uint8Array(e.data))) this.onPacket(p.type, p.data);
    };
    this.ws.onerror = () => this._closed('error');
    this.ws.onclose = () => this._closed('closed');
  }

  _closed(reason) {
    if (this.closed) return;
    this.closed = true;
    this.onClose(reason);
  }

  send(bytes) {
    if (!this.closed && this.ws.readyState === 1) this.ws.send(bytes);
  }

  close() {
    this.closed = true;
    try { this.ws.close(); } catch { /* already closed */ }
  }
}

// The address to connect to from what the player typed: "host", "host:port" or a full
// ws:// / wss:// address. A page served over HTTPS may only open wss://.
export function serverUrl(text, secure = false) {
  const t = text.trim();
  if (/^wss?:\/\//i.test(t)) return t;
  const withPort = /:\d+$/.test(t) || /^\[.*\]:\d+$/.test(t) ? t : `${t}:7911`;
  return `${secure ? 'wss' : 'ws'}://${withPort}`;
}

// Reads a deck file saved by the desktop game (.ydk): #main, #extra and !side sections of codes.
export function parseYdk(text) {
  const deck = { main: [], extra: [], side: [] };
  let part = 'main';
  for (const raw of text.split(/\r?\n/)) {
    const line = raw.trim();
    if (line === '#main') part = 'main';
    else if (line === '#extra') part = 'extra';
    else if (line === '!side') part = 'side';
    else if (/^\d+$/.test(line)) deck[part].push(Number(line));
  }
  return deck;
}

