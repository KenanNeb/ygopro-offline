// Every card of the game, for the deck editor and for any duel. The exporter (tools/export_data.py)
// writes them in parts so a phone reads only what it needs:
//   data/cards.json        each card's numbers and its name in each language (the deck editor's list)
//   data/text/<n>.json     the cards' texts, card code % shards.text
//   data/core.json         the rules engine's data of every card, and the shared scripts
//   data/script/<n>.json   the card scripts, card code % shards.script
// No DOM here, so tests run it in node with a file reader in place of fetch.

export const TYPE = {
  MONSTER: 0x1, SPELL: 0x2, TRAP: 0x4, NORMAL: 0x10, EFFECT: 0x20, FUSION: 0x40, RITUAL: 0x80,
  SPIRIT: 0x200, UNION: 0x400, TUNER: 0x1000, SYNCHRO: 0x2000, TOKEN: 0x4000, XYZ: 0x800000,
  PENDULUM: 0x1000000, LINK: 0x4000000,
};
export const EXTRA_TYPES = TYPE.FUSION | TYPE.SYNCHRO | TYPE.XYZ | TYPE.LINK;

export const isExtraCard = type => (type & TYPE.MONSTER) !== 0 && (type & EXTRA_TYPES) !== 0;

// Codes a script names (tokens and the like), as the exporter's first duel finds them.
export function codesIn(text) {
  const out = new Set();
  for (const m of String(text).matchAll(/(?<![\w.])(\d{4,9})(?![\w.])/g)) out.add(Number(m[1]));
  return out;
}

// A prompt text's number is card code * 16 + line in 32 bits, so of a code above 0x0fffffff (many
// anime cards: 511000000+) only the low 28 bits arrive. This gives the card's code back (as
// DataManager::GetDesc does in the desktop client). info: the cards by code.
const wideCodes = new WeakMap();
export function promptCode(info, code) {
  if (info.has(code)) return code;
  let known = wideCodes.get(info);
  if (!known || known.size !== info.size) {
    known = { size: info.size, codes: new Map() };
    for (const c of info.keys()) if (c > 0x0fffffff) known.codes.set(c % 0x10000000, c);
    wideCodes.set(info, known);
  }
  return known.codes.get(code) ?? code;
}

export class CardLibrary {
  // game: data/game.json; catalog: data/cards.json; core: data/core.json;
  // fetchJson(path) reads one more part (a path inside data/).
  constructor(game, catalog, core, fetchJson) {
    this.game = game;
    this.core = core;
    this.fetchJson = fetchJson;
    this.shards = game.shards ?? { text: 1024, script: 2048 };
    this.info = new Map();
    this.textShards = new Map();
    this.scriptShards = new Map();
    const f = catalog?.fields ?? [];
    const at = name => f.indexOf(name);
    const iCode = at('code'), iAlias = at('alias'), iType = at('type'), iAtk = at('atk'), iDef = at('def'),
      iLevel = at('level'), iRace = at('race'), iAttr = at('attribute'), iOt = at('ot');
    const names = catalog?.names ?? {};
    const langs = Object.keys(names).filter(l => l !== 'en');
    (catalog?.rows ?? []).forEach((r, i) => {
      const c = {
        code: r[iCode], alias: r[iAlias] ?? 0, type: r[iType], atk: r[iAtk], def: r[iDef], level: r[iLevel],
        race: r[iRace], attribute: r[iAttr], ot: r[iOt] ?? 0, name: names.en?.[i] ?? '', desc: '', texts: {},
      };
      for (const l of langs) if (names[l][i]) c.texts[l] = { name: names[l][i] };
      this.info.set(c.code, c);
    });
    // The first duel's cards come whole in game.json.
    for (const c of Object.values(game.cards ?? {})) {
      const known = this.info.get(c.code);
      this.info.set(c.code, known ? Object.assign(known, c, { texts: { ...known.texts, ...c.texts } }) : c);
      this.info.get(c.code).loaded = true;
    }
  }

  // The cards a player can put in a deck: no tokens, and each card once (an alternate artwork or
  // reprint, whose alias is a card of the same name, would show twice without its picture).
  playable() {
    if (this._playable) return this._playable;
    const out = [];
    for (const c of this.info.values()) {
      if ((c.type & TYPE.TOKEN) || !c.name) continue;
      if (c.alias && this.info.get(c.alias)?.name === c.name) continue;
      out.push(c);
    }
    return (this._playable = out);
  }

  // Reads the texts of these cards (once each part).
  async loadTexts(codes) {
    const want = new Set();
    for (const code of codes) {
      const c = this.info.get(code);
      if (c && !c.loaded) want.add(code % this.shards.text);
    }
    await Promise.all([...want].map(async n => {
      if (!this.textShards.has(n)) this.textShards.set(n, this.fetchJson(`text/${n}.json`));
      const part = await this.textShards.get(n);
      for (const [code, t] of Object.entries(part)) {
        const c = this.info.get(Number(code));
        if (!c || c.loaded) continue;
        c.desc = t.desc ?? '';
        if (t.strs) c.strs = t.strs;
        for (const [l, lt] of Object.entries(t.texts ?? {})) c.texts[l] = { ...c.texts[l], ...lt };
        c.loaded = true;
      }
    }));
  }

  async _scripts(codes) {
    const want = new Set([...codes].map(c => c % this.shards.script));
    const parts = await Promise.all([...want].map(n => {
      if (!this.scriptShards.has(n)) this.scriptShards.set(n, this.fetchJson(`script/${n}.json`));
      return this.scriptShards.get(n);
    }));
    const out = {};
    for (const part of parts) {
      for (const code of codes) {
        const name = `c${code}.lua`;
        if (part[name] != null) out[name] = part[name];
      }
    }
    return out;
  }

  // Gets everything a duel with these decks needs ready: the scripts of their cards (and of the
  // cards those scripts name, one level deep, as the exporter does) go into core.scripts, where
  // the rules engine reads them, and the cards' texts into info.
  async prepareDuel(decks) {
    const engine = this.core.cards ?? {};
    const deckCodes = new Set();
    for (const d of decks) for (const code of [...(d.main ?? []), ...(d.extra ?? [])]) deckCodes.add(code);
    const withAliases = set => {
      const out = new Set(set);
      for (const code of set) {
        const row = engine[code];
        if (row?.[1]) out.add(row[1]);
        if (row?.[27]) out.add(row[27]);
      }
      return out;
    };
    const first = withAliases(deckCodes);
    const scripts = await this._scripts(first);
    const named = new Set();
    for (const text of Object.values(scripts)) for (const code of codesIn(text)) if (engine[code] && !first.has(code)) named.add(code);
    Object.assign(scripts, await this._scripts(withAliases(named)));
    Object.assign(this.core.scripts, scripts);
    await this.loadTexts([...first, ...named]);
    return { codes: deckCodes.size + named.size, scripts: Object.keys(scripts).length };
  }

  // A card's name and text in a language (English when there is none).
  text(code, lang) {
    const c = this.info.get(code);
    const t = c?.texts?.[lang];
    return { name: t?.name || c?.name || '?', desc: t?.desc || c?.desc || '' };
  }
}
