import { test } from 'node:test';
import assert from 'node:assert/strict';
import { strings, pickLanguage, LANGUAGES } from '../src/i18n.js';

test('every language has every word', () => {
  const keys = Object.keys(strings('az')).sort();
  for (const l of LANGUAGES) {
    assert.deepEqual(Object.keys(strings(l)).sort(), keys, l);
    assert.equal(strings(l).phases.length, 6);
    assert.deepEqual(Object.keys(strings(l).errors).sort(), Object.keys(strings('az').errors).sort(), l);
    assert.deepEqual(Object.keys(strings(l).online).sort(), Object.keys(strings('az').online).sort(), l);
    assert.deepEqual(Object.keys(strings(l).online.errors).sort(), Object.keys(strings('az').online.errors).sort(), l);
    assert.ok(strings(l).prompt.goFirst, l);
  }
});

test('language comes from ?lang, then the browser, else az', () => {
  assert.equal(pickLanguage('?lang=ru', 'en-US'), 'ru');
  assert.equal(pickLanguage('', 'tr-TR'), 'tr');
  assert.equal(pickLanguage('', 'de-DE'), 'az');
});

test('sound and drag words exist in every language', () => {
  for (const l of LANGUAGES) for (const k of ['soundOn', 'soundOff', 'dropNo', 'exitAR']) assert.ok(strings(l)[k], `${l} ${k}`);
});
