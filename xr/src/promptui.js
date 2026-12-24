// Turns a rules-engine prompt (prompt.js) into what the table shows: a title, a row of buttons
// (HTML on desktop and phone AR, the floating panel in VR) and the cards and zones on the mat
// that can be tapped to answer. One PromptView lives for one prompt and keeps the player's
// picks until they confirm.
import { POS, LOCATION } from './core.js';
import { picksReady, tableSpot, placeSpot, sumValues } from './prompt.js';

const RACE_IDS = 1020, ATTRIBUTE_IDS = 1010;

// Effect and hint descriptions: below 10000 a line of strings.conf, above it a card's own
// effect text (code * 16 + index). cardCode gives back the code of a card whose number did not fit
// (promptCode in cards.js).
export function describeText(desc, { system, fallback, cardName, cardStrs, cardCode = c => c }, args = []) {
  if (!desc) return '';
  let text;
  if (desc < 10000) text = system(desc) ?? fallback(desc);
  else {
    const code = cardCode(Math.floor(desc / 16)), index = desc % 16;
    text = cardStrs(code)?.[index] || `${cardName(code)} (${index + 1})`;
  }
  let i = 0;
  return text.replace(/%ls|%d/g, m => (m === '%d' ? String(args[i++] ?? '') : String(args[i++] ?? '')));
}

// The effect texts of a card in the player's language; a line that is not translated stays English.
export function promptStrs(card, lang) {
  const en = card?.strs ?? [], local = card?.texts?.[lang]?.strs ?? [];
  return Array.from({ length: Math.max(en.length, local.length) }, (_, i) => local[i] || en[i] || '');
}

export class PromptView {
  // prompt: from prompt.js; ctx: { T, viewer, cardName(code), describe(desc, args), uidOf(id) }
  constructor(prompt, ctx) {
    this.p = prompt;
    this.ctx = ctx;
    this.picks = prompt.kind === 'flags' ? 0 : prompt.kind === 'counter' ? prompt.cards.map(() => 0) : [];
    this.page = 0;
  }

  where(e) {
    const T = this.ctx.T;
    const spot = tableSpot(e);
    const zone = spot ? T.zones[spot.zone] ?? spot.zone : T.zones.overlay;
    const theirs = e.controller !== this.ctx.viewer ? ` · ${T.zones.theirs}` : '';
    const n = spot && spot.index !== undefined && ['mzone', 'szone'].includes(spot.zone) ? ` ${spot.index + 1}` : '';
    return `${zone}${n}${theirs}`;
  }

  cardLabel(e) {
    return `${this.ctx.cardName(e.code)} (${this.where(e)})`;
  }

  placeLabel(place) {
    const T = this.ctx.T;
    const [player, location, sequence] = place;
    const spot = placeSpot(place);
    const name = spot ? T.zones[spot.zone] : location === LOCATION.MZONE ? T.zones.mzone : T.zones.szone;
    const n = spot && ['mzone', 'szone'].includes(spot.zone) ? ` ${sequence + 1}` : '';
    return `${name}${n}${player !== this.ctx.viewer ? ` · ${T.zones.theirs}` : ''}`;
  }

  title() {
    const { T, describe, cardName } = this.ctx;
    const p = this.p;
    const hint = p.hint ? describe(p.hint) : '';
    switch (p.kind) {
      case 'yesno': return (p.textKey && T.prompt[p.textKey]) || describe(p.desc, p.card ? [cardName(p.card.code)] : []) || T.prompt.yesno;
      case 'option': return hint || T.prompt.option;
      case 'chain': return p.forced ? T.prompt.chainForced : T.prompt.chain;
      case 'cards': {
        const range = p.min === p.max ? `${p.max}` : `${p.min}–${p.max}`;
        return `${hint || (p.weighted ? T.prompt.tribute : T.prompt.cards)} (${range})`;
      }
      case 'unselect': return hint || T.prompt.cards;
      case 'place': return `${hint || (p.field ? T.prompt.disfield : T.prompt.place)}${p.count > 1 ? ` (${this.picks.length}/${p.count})` : ''}`;
      case 'position': return `${T.prompt.position}: ${cardName(p.code)}`;
      case 'sum': return `${hint || T.prompt.sum} (${p.exact ? '=' : '≥'} ${p.acc})`;
      case 'counter': return `${T.prompt.counter} (${this.picks.reduce((a, b) => a + b, 0)}/${p.count})`;
      case 'sort': return T.prompt.sort;
      case 'flags': return p.family === 'race' ? T.prompt.race : T.prompt.attribute;
      case 'number': return hint || T.prompt.number;
      case 'name': return hint || T.prompt.name;
      case 'rps': return T.prompt.rps;
      default: return '';
    }
  }

  // The card ids that can be tapped on the table to answer, and the ones already picked.
  marks() {
    const p = this.p;
    const can = new Set(), picked = new Set();
    const list = p.kind === 'unselect' ? [...p.select, ...p.unselect] : p.cards ?? [];
    list.forEach((e, i) => {
      can.add(e.id);
      if (p.kind === 'unselect' ? i >= p.select.length : Array.isArray(this.picks) && this.picks.includes(i)) picked.add(e.id);
    });
    if (p.kind === 'sum') for (const e of p.must) picked.add(e.id);
    if (p.kind === 'chain') for (const c of p.chains) can.add(c.id);
    return { can, picked };
  }

  // Open zones to mark on the mat, as table spots with the place they answer.
  zones() {
    if (this.p.kind !== 'place') return [];
    return this.p.places
      .filter(pl => !this.picks.some(x => x.join() === pl.join()))
      .map(pl => ({ spot: placeSpot(pl), place: pl }))
      .filter(z => z.spot);
  }

  // Taps on the table. Returns an answer to send ({ picks }) or null.
  tapCard(id) {
    const p = this.p;
    if (p.kind === 'chain') {
      const i = p.chains.findIndex(c => c.id === id);
      return i >= 0 ? { picks: i } : null;
    }
    if (p.kind === 'unselect') {
      const i = [...p.select, ...p.unselect].findIndex(e => e.id === id);
      return i >= 0 ? { picks: i } : null;
    }
    if (!p.cards) return null;
    const i = p.cards.findIndex(e => e.id === id);
    return i >= 0 ? this.toggle(i) : null;
  }

  tapZone(spot) {
    const z = this.zones().find(z => z.spot.player === spot.player && z.spot.zone === spot.zone && (z.spot.index ?? 0) === (spot.index ?? 0));
    if (!z) return null;
    this.picks.push(z.place);
    return this.picks.length === this.p.count ? { picks: this.picks } : null;
  }

  toggle(i) {
    const p = this.p;
    if (p.kind === 'counter') {
      if (this.picks[i] < p.cards[i].param) this.picks[i]++;
      return null;
    }
    if (p.kind === 'sort') {
      if (!this.picks.includes(i)) this.picks.push(i);
      return this.picks.length === p.cards.length ? { picks: this.picks } : null;
    }
    const at = this.picks.indexOf(i);
    if (at >= 0) this.picks.splice(at, 1);
    else this.picks.push(i);
    // One card to pick: picking it is the answer.
    if (p.kind === 'cards' && p.max === 1 && !p.weighted && this.picks.length === 1) return { picks: this.picks };
    return null;
  }

  // The buttons. Each has a label and run(), which returns an answer to send or null.
  buttons() {
    const { T, cardName, describe } = this.ctx;
    const p = this.p;
    const out = [];
    const answer = picks => () => ({ picks });
    const confirm = () => out.push({ id: 'confirm', label: T.prompt.confirm, action: true, disabled: !picksReady(p, this.picks), run: () => (picksReady(p, this.picks) ? { picks: this.picks } : null) });
    switch (p.kind) {
      case 'yesno':
        out.push({ id: 'yes', label: T.prompt.yes, action: true, run: answer(true) }, { id: 'no', label: T.prompt.no, run: answer(false) });
        break;
      case 'option':
        p.options.forEach((d, i) => out.push({ id: `o${i}`, label: describe(d) || `${i + 1}`, run: answer(i) }));
        break;
      case 'number':
        p.numbers.forEach((n, i) => out.push({ id: `n${i}`, label: String(n), run: answer(i) }));
        break;
      case 'chain':
        p.chains.forEach((c, i) => {
          const effect = describe(c.desc);
          out.push({ id: `c${i}`, label: `${cardName(c.code)}${effect ? `: ${effect}` : ''}`, action: true, run: answer(i) });
        });
        if (!p.forced) out.push({ id: 'pass', label: T.prompt.pass, run: answer(-1) });
        break;
      case 'cards':
        p.cards.forEach((e, i) => out.push({ id: `k${i}`, label: this.cardLabel(e) + (p.weighted && e.param > 1 ? ` ×${e.param}` : ''), on: this.picks.includes(i), run: () => this.toggle(i) }));
        if (!(p.max === 1 && !p.weighted)) confirm();
        if (p.cancelable) out.push({ id: 'cancel', label: T.cancel, run: answer(null) });
        break;
      case 'unselect':
        p.select.forEach((e, i) => out.push({ id: `s${i}`, label: this.cardLabel(e), run: answer(i) }));
        p.unselect.forEach((e, i) => out.push({ id: `u${i}`, label: this.cardLabel(e), on: true, run: answer(p.select.length + i) }));
        if (p.finishable) out.push({ id: 'finish', label: T.prompt.finish, action: true, run: answer(-1) });
        else if (p.cancelable) out.push({ id: 'cancel', label: T.cancel, run: answer(-1) });
        break;
      case 'place':
        for (const z of p.places.filter(pl => !this.picks.some(x => x.join() === pl.join()))) {
          out.push({ id: `p${z.join('-')}`, label: this.placeLabel(z), run: () => { this.picks.push(z); return this.picks.length === p.count ? { picks: this.picks } : null; } });
        }
        break;
      case 'position':
        for (const pos of p.positions) out.push({ id: `pos${pos}`, label: T.prompt.positions[pos], run: answer(pos) });
        break;
      case 'sum':
        p.cards.forEach((e, i) => out.push({ id: `k${i}`, label: `${this.cardLabel(e)} [${sumValues(e.param).join('/')}]`, on: this.picks.includes(i), run: () => this.toggle(i) }));
        confirm();
        break;
      case 'counter':
        p.cards.forEach((e, i) => out.push({ id: `k${i}`, label: `${this.cardLabel(e)}: −${this.picks[i]}/${e.param}`, on: this.picks[i] > 0, run: () => this.toggle(i) }));
        out.push({ id: 'reset', label: T.prompt.reset, run: () => { this.picks = p.cards.map(() => 0); return null; } });
        confirm();
        break;
      case 'sort':
        p.cards.forEach((e, i) => {
          const at = this.picks.indexOf(i);
          out.push({ id: `k${i}`, label: `${at >= 0 ? `${at + 1}. ` : ''}${this.cardLabel(e)}`, on: at >= 0, run: () => this.toggle(i) });
        });
        out.push({ id: 'any', label: T.prompt.anyOrder, run: answer(null) });
        break;
      case 'flags': {
        const base = p.family === 'race' ? RACE_IDS : ATTRIBUTE_IDS;
        for (let b = 0; b < 32; ++b) {
          if (!(p.available & (1 << b))) continue;
          const bit = (1 << b) >>> 0;
          out.push({ id: `f${b}`, label: describe(base + b) || `#${b}`, on: !!(this.picks & bit), run: () => { this.picks = (this.picks ^ bit) >>> 0; return null; } });
        }
        confirm();
        break;
      }
      case 'name':
        for (const code of p.codes) out.push({ id: `n${code}`, label: cardName(code), run: answer(code) });
        break;
      case 'rps':
        T.prompt.hands.forEach((label, i) => out.push({ id: `h${i}`, label, run: answer(i + 1) }));
        break;
      default:
        break;
    }
    return out;
  }
}

export { POS };
