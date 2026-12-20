// Story mode rules, as the desktop's tools/tests/story_test.cpp checks them, on the repo's own
// story/ files (the same ones the desktop client reads).
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, existsSync } from 'node:fs';
import {
  parseStoryBook, parseStoryTexts, storyText, clampProgress, chapterOpen, chapterWon, progressAfterWin,
  firstWin, lockingChapter, rewardUnlocked, openStory, REWARD,
} from '../src/story.js';

const root = new URL('../../story/', import.meta.url);
const bookText = readFileSync(new URL('story.conf', root), 'utf8');

test('reads the repo story.conf: six chapters with their decks, levels and rewards', () => {
  const book = parseStoryBook(bookText);
  assert.equal(book.error, undefined);
  assert.equal(book.chapters.length, 6);
  assert.deepEqual(book.chapters.map(c => c.level), [0, 0, 1, 1, 2, 2]);
  assert.equal(book.chapters[0].rewardDeck, '1 Tural');
  assert.equal(book.chapters[2].stand, 3);
  assert.equal(book.chapters[4].disk, 6);
  assert.equal(book.chapters[5].stand, 4);
  for (const c of book.chapters) assert.ok(existsSync(new URL(`decks/${c.deck}`, root)), c.deck);
});

test('a broken story.conf is refused with the line', () => {
  assert.match(parseStoryBook('[2]\ndeck = a.ydk').error, /line 1: chapters must be numbered/);
  assert.match(parseStoryBook('[1]\ndeck = a.ydk\nlevel = 3').error, /level is 0, 1 or 2/);
  assert.match(parseStoryBook('[1]\ndeck = ../x.ydk').error, /bad deck file name/);
  assert.match(parseStoryBook('[1]\ndeck = a.ydk\nreward_deck = a/b').error, /reward deck/);
  assert.match(parseStoryBook('deck = a.ydk').error, /before the first chapter/);
  assert.match(parseStoryBook('[1]\nlevel = 1').error, /chapter 1 has no deck/);
  assert.match(parseStoryBook('# only a comment').error, /no chapters/);
  assert.match(parseStoryBook('[1]\ndeck = a.ydk\ncolour = red').error, /unknown key colour/);
});

test('every language has every text, and missing ones fall back to English', () => {
  const book = parseStoryBook(bookText);
  const keys = ['title', 'prologue', 'complete'];
  for (let i = 1; i <= book.chapters.length; ++i) for (const p of ['name', 'title', 'place', 'intro', 'win', 'lose']) keys.push(`${i}.${p}`);
  for (const lang of ['en', 'az', 'ru', 'tr']) {
    const t = parseStoryTexts(readFileSync(new URL(`text/${lang}.conf`, root), 'utf8'));
    for (const k of keys) assert.ok(t[k], `${lang} ${k}`);
  }
  const en = parseStoryTexts('a = one\\ntwo\nb = B');
  assert.equal(en.a, 'one\ntwo');
  assert.equal(storyText({ b: 'Bə' }, en, 'b'), 'Bə');
  assert.equal(storyText({}, en, 'a'), 'one\ntwo');
  assert.equal(storyText({}, en, 'zzz'), 'zzz');
  assert.deepEqual(parseStoryTexts('\ufeff# c\nx = 1'), { x: '1' });
});

test('chapters open one after another; replaying an old one changes nothing', () => {
  const book = parseStoryBook(bookText);
  assert.equal(clampProgress(-3, book), 0);
  assert.equal(clampProgress(99, book), 6);
  assert.equal(clampProgress(NaN, book), 0);
  assert.ok(chapterOpen(0, 0) && !chapterOpen(1, 0));
  assert.ok(!chapterWon(0, 0) && chapterWon(0, 1));
  assert.equal(progressAfterWin(0, 0), 1);
  assert.equal(progressAfterWin(0, 3), 3);
  assert.equal(progressAfterWin(4, 2), 2, 'a closed chapter cannot be won');
  assert.ok(firstWin(2, 2) && !firstWin(1, 2));
});

test('the silver and gold stands and the flame disk wait for their chapters', () => {
  const book = parseStoryBook(bookText);
  assert.equal(lockingChapter(book, REWARD.STAND, 3), 3);
  assert.equal(lockingChapter(book, REWARD.STAND, 4), 6);
  assert.equal(lockingChapter(book, REWARD.DISK, 6), 5);
  assert.equal(lockingChapter(book, REWARD.STAND, 0), 0);
  assert.ok(rewardUnlocked(book, REWARD.STAND, 0, 0));
  assert.ok(!rewardUnlocked(book, REWARD.STAND, 3, 2) && rewardUnlocked(book, REWARD.STAND, 3, 3));
  assert.ok(!rewardUnlocked(book, REWARD.DISK, 6, 4) && rewardUnlocked(book, REWARD.DISK, 6, 5));
});

test('openStory gives the texts of a language and the opponents decks', () => {
  const s = openStory({ book: '[1]\ndeck = a.ydk\nlevel = 2', texts: { en: '1.name = Tural', az: 'title = Yol' }, decks: { 'a.ydk': { main: [1], extra: [] } } }, 'az');
  assert.equal(s.text('title'), 'Yol');
  assert.equal(s.text('1.name'), 'Tural');
  assert.deepEqual(s.deck(0), { main: [1], extra: [] });
  assert.equal(openStory({ book: '[2]' }, 'az'), null);
  assert.equal(openStory(null, 'az'), null);
});
