// What the choice screens show and send, for a few kinds of prompt.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { LOCATION, POS } from '../src/core.js';
import { PromptView, describeText, promptStrs } from '../src/promptui.js';
import { strings } from '../src/i18n.js';
import { promptCode } from '../src/cards.js';

const T = strings('az');
const names = { 1001: 'Qara Sehrbaz', 1002: 'Ağ Əjdaha' };
const describe = d => describeText(d, {
  system: id => ({ 502: 'Məhv ediləcək kartı seç.', 95: '[%ls] effekti istifadə edilsin?' })[id],
  fallback: id => `#${id}`,
  cardName: c => names[c] ?? '?',
  cardStrs: c => (c === 1001 ? ['Birinci effekt', 'İkinci effekt'] : undefined),
}, []);
const ctx = { T, viewer: 0, cardName: c => names[c] ?? '?', describe };
const card = (id, extra = {}) => ({ id, code: 1000 + id, controller: 0, location: LOCATION.MZONE, sequence: id, position: POS.FACEUP_ATTACK, param: 1, group: 0, ...extra });

test('descriptions read system lines and card effect texts', () => {
  const opts = { system: id => ({ 95: '[%ls] effekti istifadə edilsin?' })[id], fallback: id => `#${id}`, cardName: c => names[c], cardStrs: c => (c === 1001 ? ['A', 'B'] : undefined) };
  assert.equal(describeText(95, opts, ['Qara Sehrbaz']), '[Qara Sehrbaz] effekti istifadə edilsin?');
  assert.equal(describeText(1001 * 16 + 1, opts), 'B');
  assert.equal(describeText(1002 * 16 + 3, opts), 'Ağ Əjdaha (4)');
  assert.equal(describeText(7, opts), '#7');
});

test('the texts of a card with a long code are found', () => {
  // Enemy Controller (Anime), 511000604: 511000604 * 16 does not fit in 32 bits
  const info = new Map([[46986414, {}], [511000604, { name: 'Enemy Controller (Anime)', strs: ['↑', '←'] }]]);
  const opts = {
    system: () => undefined, fallback: id => `#${id}`, cardCode: c => promptCode(info, c),
    cardName: c => info.get(c)?.name ?? '?', cardStrs: c => info.get(c)?.strs,
  };
  const desc = i => (511000604 * 16 + i) % 0x100000000;
  assert.equal(describeText(desc(0), opts), '↑');
  assert.equal(describeText(desc(1), opts), '←');
  assert.equal(describeText(desc(2), opts), 'Enemy Controller (Anime) (3)');
  assert.equal(promptCode(info, 46986414), 46986414);
  info.set(650000001, { name: 'later' });
  assert.equal(promptCode(info, 650000001 % 0x10000000), 650000001, 'cards added later are found too');
});

test('a line that is not translated shows the English text', () => {
  const card = { name: 'X', strs: ['Draw 1 card', 'Destroy it'], texts: { az: { strs: ['1 kart çək'] }, tr: { name: 'X' } } };
  const say = (lang, i) => describeText(1001 * 16 + i, { cardName: c => names[c], cardStrs: () => promptStrs(card, lang) });
  assert.deepEqual([say('az', 0), say('az', 1)], ['1 kart çək', 'Destroy it']);
  assert.deepEqual([say('tr', 0), say('en', 1)], ['Draw 1 card', 'Destroy it']);
  assert.equal(say('az', 4), 'Qara Sehrbaz (5)');
  assert.deepEqual(promptStrs(undefined, 'az'), []);
});

test('a one-card target choice answers with the first tap', () => {
  const v = new PromptView({ kind: 'cards', min: 1, max: 1, cancelable: false, weighted: false, hint: 502, player: 0, cards: [card(1), card(2, { controller: 1 })] }, ctx);
  assert.equal(v.title(), 'Məhv ediləcək kartı seç. (1)');
  const labels = v.buttons().map(b => b.label);
  assert.deepEqual(labels, ['Qara Sehrbaz (Canavar zonası 2)', 'Ağ Əjdaha (Canavar zonası 3 · rəqib)']);
  assert.deepEqual([...v.marks().can], [1, 2]);
  assert.deepEqual(v.tapCard(2), { picks: [1] });
});

test('choosing several cards waits for Confirm, which is off until enough are picked', () => {
  const v = new PromptView({ kind: 'cards', min: 2, max: 2, cancelable: true, weighted: false, player: 0, cards: [card(1), card(2), card(3)] }, ctx);
  let confirm = v.buttons().find(b => b.id === 'confirm');
  assert.equal(confirm.disabled, true);
  assert.equal(v.tapCard(1), null);
  assert.equal(v.tapCard(3), null);
  confirm = v.buttons().find(b => b.id === 'confirm');
  assert.equal(confirm.disabled, false);
  assert.deepEqual(confirm.run(), { picks: [0, 2] });
  assert.deepEqual(v.buttons().find(b => b.id === 'cancel').run(), { picks: null });
});

test('zones are tapped on the mat or picked by name', () => {
  const v = new PromptView({ kind: 'place', count: 1, player: 0, places: [[0, LOCATION.MZONE, 1], [0, LOCATION.SZONE, 3]] }, ctx);
  assert.deepEqual(v.zones().map(z => z.spot), [{ player: 0, zone: 'mzone', index: 1 }, { player: 0, zone: 'szone', index: 3 }]);
  assert.deepEqual(v.buttons().map(b => b.label), ['Canavar zonası 2', 'Sehr/Tələ zonası 4']);
  assert.equal(v.tapZone({ player: 1, zone: 'mzone', index: 1 }), null, 'a closed zone does nothing');
  assert.deepEqual(v.tapZone({ player: 0, zone: 'szone', index: 3 }), { picks: [[0, LOCATION.SZONE, 3]] });
});

test('chains list each effect and let the player pass unless one is forced', () => {
  const v = new PromptView({ kind: 'chain', forced: false, player: 0, chains: [card(1, { group: 4, desc: 1001 * 16 + 1, forced: false })] }, ctx);
  assert.deepEqual(v.buttons().map(b => b.label), ['Qara Sehrbaz: İkinci effekt', 'Zəncir qurma']);
  assert.deepEqual(v.tapCard(1), { picks: 0 });
  const forced = new PromptView({ kind: 'chain', forced: true, player: 0, chains: [card(1, { group: 4, desc: 0, forced: true })] }, ctx);
  assert.deepEqual(forced.buttons().map(b => b.id), ['c0']);
});

test('positions and yes/no questions', () => {
  const p = new PromptView({ kind: 'position', code: 1002, positions: [POS.FACEUP_ATTACK, POS.FACEUP_DEFENSE], player: 0 }, ctx);
  assert.equal(p.title(), 'Mövqe seçin: Ağ Əjdaha');
  assert.deepEqual(p.buttons().map(b => [b.label, b.run().picks]), [['Açıq hücum', POS.FACEUP_ATTACK], ['Açıq müdafiə', POS.FACEUP_DEFENSE]]);
  const y = new PromptView({ kind: 'yesno', desc: 95, card: card(1), player: 0 }, ctx);
  assert.deepEqual(y.buttons().map(b => b.run().picks), [true, false]);
  const first = new PromptView({ kind: 'yesno', desc: 0, textKey: 'goFirst', player: 0 }, ctx);
  assert.equal(first.title(), 'Duelə birinci siz başlayırsınız?');
});
