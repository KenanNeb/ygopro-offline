// The words on the headset's panel: all of them are readable, whatever the language.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { layoutPanel, wrapLines } from '../src/panel.js';

const WIDTH = 1000, HEIGHT = 536;
const measure = (text, size) => text.length * size * 0.6; // about the width of bold sans-serif letters
const layout = (title, labels) => layoutPanel({ title, labels, width: WIDTH, height: HEIGHT, measure });

function check(at, title, labels) {
  assert.equal(at.title.lines.join(' '), title.replace(/\s*\r?\n/g, ' '), 'the whole question');
  at.buttons.forEach((b, i) => {
    assert.equal(b.lines.join(' ').replace(/\s+/g, ' '), labels[i].replace(/\s+/g, ' '), 'the whole label');
    assert.ok(b.x >= 0 && b.x + b.w <= WIDTH && b.y + b.h <= HEIGHT, 'on the panel');
    assert.ok(b.y >= at.title.y + at.title.lines.length * at.title.size, 'under the question');
    assert.ok(b.lines.length * b.size <= b.h, 'inside the button');
  });
}

test('short buttons stay three in a row', () => {
  const at = layout('Seç', ['Bəli', 'Xeyr', 'Keç', 'Ləğv et']);
  assert.deepEqual(at.buttons.map(b => Math.round(b.y)), [116, 116, 116, 200]);
  assert.ok(at.buttons.every(b => b.size === 28 && b.h === 70));
});

test('fifteen cards still fit, five rows of three', () => {
  const labels = Array.from({ length: 15 }, (_, i) => `Blue-Eyes White Dragon (Əl ${i + 1})`);
  check(layout('Kart seç (1)', labels), 'Kart seç (1)', labels);
});

test('the longest texts of the cards are shown whole, as a question and as options', () => {
  for (const lang of ['az', 'ru', 'tr']) {
    const file = new URL(`../../tools/i18n/prompts/${lang}.jsonl`, import.meta.url);
    const texts = readFileSync(file, 'utf8').trim().split('\n').map(l => JSON.parse(l).text.replace(/\r/g, '').trim()).sort((a, b) => b.length - a.length);
    for (const text of texts.slice(0, 40)) check(layout(text, ['Bəli', 'Xeyr']), text, ['Bəli', 'Xeyr']);
    check(layout('Seç', texts.slice(0, 2)), 'Seç', texts.slice(0, 2));
    const usual = texts.slice(400, 404);
    check(layout('Seç', usual), 'Seç', usual);
  }
});

test('more than the panel can hold is cut, one line each', () => {
  const at = layout('Seç', Array(15).fill('çox uzun mətn '.repeat(30)));
  assert.ok(at.buttons.every(b => b.lines.length === 1 && b.lines[0].endsWith('…') && b.y + b.h <= HEIGHT));
});

test('a line break in the text starts a new line', () => {
  assert.deepEqual(wrapLines('a b\nc', 1000, 20, measure), ['a b', 'c']);
});
