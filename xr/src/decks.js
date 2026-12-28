// The player's own decks (the deck editor's), kept on the device, and the desktop client's deck
// rules (gframe/deck_manager.cpp CheckDeck): 40 to 60 Main Deck cards, up to 15 Extra Deck
// cards, at most 3 copies of a card and no more than the banlist allows. No DOM here.
import { isExtraCard, TYPE } from './cards.js';

export const DECK_MIN = 40, DECK_MAX = 60, EXTRA_MAX = 15, COPIES_MAX = 3;
const ARTWORK_OFFSET = 20;
const KEY = 'ygo-decks';

// The code the rules count copies by: an alternate artwork counts as its card.
export function duelCode(card) {
  const { code, alias } = card;
  return alias && alias < code + ARTWORK_OFFSET && code < alias + ARTWORK_OFFSET ? alias : code;
}

// What breaks the rules in a deck: [{ kind, code?, count? }], kind one of 'main-count',
// 'extra-count', 'not-main' (an Extra Deck card or token in the Main Deck), 'not-extra',
// 'copies', 'banlist', 'unknown'.
export function deckProblems(deck, info, limits = {}) {
  const out = [];
  const main = deck.main ?? [], extra = deck.extra ?? [];
  if (main.length < DECK_MIN || main.length > DECK_MAX) out.push({ kind: 'main-count', count: main.length });
  if (extra.length > EXTRA_MAX) out.push({ kind: 'extra-count', count: extra.length });
  const copies = new Map();
  const seen = new Set();
  const check = (code, inExtra) => {
    const c = info.get(code);
    if (!c) { if (!seen.has(`u${code}`)) out.push({ kind: 'unknown', code }); seen.add(`u${code}`); return; }
    const extraCard = isExtraCard(c.type);
    if ((c.type & TYPE.TOKEN) || extraCard !== inExtra) {
      const kind = inExtra ? 'not-extra' : 'not-main';
      if (!seen.has(kind + code)) out.push({ kind, code });
      seen.add(kind + code);
    }
    const d = duelCode(c);
    const n = (copies.get(d) ?? 0) + 1;
    copies.set(d, n);
    const limit = limits[d] ?? limits[String(d)];
    if (n === COPIES_MAX + 1) out.push({ kind: 'copies', code });
    else if (limit !== undefined && n === limit + 1 && n <= COPIES_MAX) out.push({ kind: 'banlist', code, count: limit });
  };
  for (const code of main) check(code, false);
  for (const code of extra) check(code, true);
  return out;
}

// How many more copies of this card the deck may take (rules and banlist).
export function copiesLeft(deck, card, info, limits = {}) {
  const d = duelCode(card);
  let n = 0;
  for (const code of [...(deck.main ?? []), ...(deck.extra ?? [])]) {
    const c = info.get(code);
    if (c && duelCode(c) === d) ++n;
  }
  const limit = Math.min(COPIES_MAX, limits[d] ?? limits[String(d)] ?? COPIES_MAX);
  return Math.max(0, limit - n);
}

// Adds a card where it goes (Main or Extra Deck) when the rules allow it. Returns the part it went
// to, or a reason: 'token', 'copies', 'main-full', 'extra-full'.
export function addCard(deck, card, info, limits = {}) {
  if (card.type & TYPE.TOKEN) return 'token';
  if (copiesLeft(deck, card, info, limits) <= 0) return 'copies';
  if (isExtraCard(card.type)) {
    if (deck.extra.length >= EXTRA_MAX) return 'extra-full';
    deck.extra.push(card.code);
    return 'extra';
  }
  if (deck.main.length >= DECK_MAX) return 'main-full';
  deck.main.push(card.code);
  return 'main';
}

// Monsters, then Spells, then Traps; by level, then name, as the desktop's "Sort".
export function sortDeck(codes, info) {
  const rank = c => (c.type & TYPE.MONSTER ? 0 : c.type & TYPE.SPELL ? 1 : 2);
  return codes.slice().sort((a, b) => {
    const x = info.get(a), y = info.get(b);
    if (!x || !y) return (x ? 0 : 1) - (y ? 0 : 1) || a - b;
    return rank(x) - rank(y) || ((y.level & 0xff) - (x.level & 0xff)) || x.name.localeCompare(y.name) || a - b;
  });
}

export function formatYdk(deck) {
  return ['#created by YGOPro (phone)', '#main', ...deck.main, '#extra', ...deck.extra, '!side', ...(deck.side ?? []), ''].join('\n');
}

const cleanName = name => String(name ?? '').replace(/[\\/:*?"<>|\r\n\t]/g, ' ').replace(/\s+/g, ' ').trim().slice(0, 60);
const codeList = v => (Array.isArray(v) ? v.filter(n => Number.isInteger(n) && n > 0) : []);

// Cards that were in the game under a temporary ID before Konami gave them their own (game.json's
// renames, old ID -> new ID): a deck saved back then gets the IDs of today.
export function currentCodes(codes, renames = {}) {
  return codes.map(code => renames[code] ?? code);
}

// The player's decks in storage (localStorage, or anything with getItem/setItem).
export class DeckStore {
  constructor(storage, renames = {}) {
    this.storage = storage;
    this.renames = renames;
  }

  list() {
    let raw;
    try { raw = JSON.parse(this.storage.getItem(KEY) ?? '[]'); } catch { raw = []; }
    if (!Array.isArray(raw)) return [];
    return raw.filter(d => d && typeof d.name === 'string').map(d => ({
      name: cleanName(d.name) || '?', folder: d.folder === 'Story' ? 'Story' : '',
      main: currentCodes(codeList(d.main), this.renames), extra: currentCodes(codeList(d.extra), this.renames),
    }));
  }

  _write(decks) {
    this.storage.setItem(KEY, JSON.stringify(decks));
  }

  find(name, folder = '') {
    return this.list().find(d => d.name === name && d.folder === folder) ?? null;
  }

  // Saves a deck under its name (replacing one of the same name in the same folder).
  save(deck) {
    const name = cleanName(deck.name);
    if (!name) return null;
    const folder = deck.folder === 'Story' ? 'Story' : '';
    const decks = this.list().filter(d => !(d.name === name && d.folder === folder));
    const saved = { name, folder, main: codeList(deck.main), extra: codeList(deck.extra) };
    decks.push(saved);
    decks.sort((a, b) => a.folder.localeCompare(b.folder) || a.name.localeCompare(b.name));
    this._write(decks);
    return saved;
  }

  remove(name, folder = '') {
    this._write(this.list().filter(d => !(d.name === name && d.folder === folder)));
  }

  // A name not taken yet: "name", "name 2", "name 3" ...
  freeName(name, folder = '') {
    const base = cleanName(name) || 'Deck';
    const taken = new Set(this.list().filter(d => d.folder === folder).map(d => d.name));
    if (!taken.has(base)) return base;
    for (let i = 2; ; ++i) if (!taken.has(`${base} ${i}`)) return `${base} ${i}`;
  }
}
