// Story mode, as in the desktop client (gframe/story_data.cpp, which this follows line by line):
// story/story.conf lists the chapters, story/text/<language>.conf their texts. One duel against
// the computer opponent per chapter; chapters open one after another and each first win gives a
// reward. Progress is how many chapters are won. No DOM here, so it is tested in node.

export const STORY_MAX_CHAPTERS = 20;
// strings.conf numbers of the story window's words (the desktop client's, in every language)
export const STORY_STRING = {
  MENU: 1630, START: 1631, BACK: 1632, SEALS: 1633, LOCKED: 1634, LOCKED_HINT: 1635, REWARD: 1636,
  REWARD_DECK: 1637, REWARD_STAND: 1638, REWARD_DISK: 1639, WON: 1640, LOST: 1641, UNLOCK_HINT: 1642,
  MISSING: 1643, DONE: 1644, GOT: 1645, REPLAY_NOTE: 1646,
};
export const STORY_DECK_FOLDER = 'Story';
export const REWARD = { STAND: 'stand', DISK: 'disk' };

const trim = s => s.replace(/^[ \t\r\n]+|[ \t\r\n]+$/g, '');
const parseInt4 = s => (/^[0-9]{1,4}$/.test(s) ? Number(s) : null);
function safeName(s, allowDot) {
  if (!s || s.length > 60 || s[0] === ' ' || s[0] === '.') return false;
  return (allowDot ? /^[A-Za-z0-9 _.-]+$/ : /^[A-Za-z0-9 _-]+$/).test(s);
}

// story/story.conf: { chapters: [{ deck, level, rewardDeck, stand, disk }] }, or { error } for a
// broken file (the same checks as ParseStoryBook).
export function parseStoryBook(text) {
  const chapters = [];
  let cur = null, line = 0;
  const fail = what => ({ error: `line ${line}: ${what}` });
  for (const raw of String(text ?? '').split('\n')) {
    ++line;
    const s = trim(raw);
    if (!s || s[0] === '#') continue;
    if (s[0] === '[') {
      const n = s.endsWith(']') ? parseInt4(s.slice(1, -1)) : null;
      if (n === null) return fail('bad chapter line');
      if (n !== chapters.length + 1) return fail('chapters must be numbered 1, 2, 3 ... in order');
      if (chapters.length >= STORY_MAX_CHAPTERS) return fail('too many chapters');
      cur = { deck: '', level: 0, rewardDeck: '', stand: -1, disk: -1 };
      chapters.push(cur);
      continue;
    }
    const eq = s.indexOf('=');
    if (eq < 0) return fail('expected key = value');
    if (!cur) return fail('value before the first chapter');
    const key = trim(s.slice(0, eq)), value = trim(s.slice(eq + 1));
    const n = parseInt4(value);
    if (key === 'deck') {
      if (!safeName(value, true)) return fail('bad deck file name');
      cur.deck = value;
    } else if (key === 'level') {
      if (n === null || n > 2) return fail('level is 0, 1 or 2');
      cur.level = n;
    } else if (key === 'reward_deck') {
      if (!safeName(value, false)) return fail('reward deck: letters, digits, space, - and _ only');
      cur.rewardDeck = value;
    } else if (key === 'stand') {
      if (n === null || n > 15) return fail('bad stand');
      cur.stand = n;
    } else if (key === 'disk') {
      if (n === null || n > 15) return fail('bad disk');
      cur.disk = n;
    } else return fail(`unknown key ${key}`);
  }
  if (!chapters.length) return fail('no chapters');
  const empty = chapters.findIndex(c => !c.deck);
  if (empty >= 0) return fail(`chapter ${empty + 1} has no deck`);
  return { chapters };
}

// story/text/<language>.conf: "key = text" lines, '#' comments, "\n" for a new line.
export function parseStoryTexts(text) {
  const out = {};
  let s0 = String(text ?? '');
  if (s0.charCodeAt(0) === 0xfeff) s0 = s0.slice(1);
  for (const raw of s0.split('\n')) {
    const s = trim(raw);
    if (!s || s[0] === '#') continue;
    const eq = s.indexOf('=');
    if (eq < 0) continue;
    const key = trim(s.slice(0, eq));
    if (!key) continue;
    out[key] = trim(s.slice(eq + 1)).replace(/\\n/g, '\n');
  }
  return out;
}

// The text of key in the chosen language, else in English, else the key itself.
export function storyText(chosen, english, key) {
  return chosen?.[key] || english?.[key] || key;
}

export function clampProgress(progress, book) {
  const p = Number.isFinite(progress) ? Math.floor(progress) : 0;
  return Math.max(0, Math.min(book.chapters.length, p));
}
export const chapterOpen = (chapter, progress) => chapter >= 0 && chapter <= progress;
export const chapterWon = (chapter, progress) => chapter >= 0 && chapter < progress;
export function progressAfterWin(chapter, progress) {
  if (!chapterOpen(chapter, progress)) return progress;
  return Math.max(chapter + 1, progress);
}
export const firstWin = (chapter, progress) => chapter === progress;

// The 1-based chapter whose first win unlocks this stand or disk option, 0 when it is always free.
export function lockingChapter(book, kind, option) {
  const i = book.chapters.findIndex(c => (kind === REWARD.STAND ? c.stand : c.disk) === option);
  return i + 1;
}
export function rewardUnlocked(book, kind, option, progress) {
  const chapter = lockingChapter(book, kind, option);
  return chapter === 0 || progress >= chapter;
}

// The whole story for one language: { book, texts(key), deck(chapter) }; null when broken.
export function openStory(data, lang) {
  if (!data?.book) return null;
  const book = parseStoryBook(data.book);
  if (book.error) return null;
  const english = parseStoryTexts(data.texts?.en);
  const chosen = parseStoryTexts(data.texts?.[lang]);
  return {
    book,
    text: key => storyText(chosen, english, key),
    deck: i => data.decks?.[book.chapters[i]?.deck] ?? null,
  };
}
