// The phone apps' and the web version's menus, drawn in HTML over the table: the main menu, a duel
// against the computer (decks and level), story mode, the deck editor and the character editor.
// They are the desktop client's features (gframe/story_mode.cpp, deck editor, avatar editor) on
// the same files and rules; the duel itself starts in main.js through onDuel.
import { CATEGORIES, clampAvatar, randomAvatar, drawAvatar, parseAvatar } from './avatar.js';
import { ARENAS, KEY_ARENA, RANDOM_ARENA, arenaPreview, readArena } from './arenas.js';
import { KEY_MONSTERS, MONSTER_CHOICES, monsterPreview, readMonsters } from './monsters.js';
import { TYPE, isExtraCard } from './cards.js';
import { DeckStore, deckProblems, addCard, sortDeck } from './decks.js';
import { frameColour, levelOf } from './cardtypes.js';
import {
  STORY_STRING as S, REWARD, clampProgress, chapterOpen, chapterWon, firstWin, progressAfterWin,
  lockingChapter, rewardUnlocked,
} from './story.js';

const KEY_LEVEL = 'ygo-ai-level', KEY_PICK = 'ygo-deck-pick', KEY_STORY = 'ygo-story', KEY_AVATAR = 'ygo-avatar', KEY_STAND = 'ygo-stand';
// The character editor's category names (strings.conf / avatar.conf 1561 .. 1568)
const CATEGORY_STRING = { outfit: 1561, head: 1562, face: 1563, eyes: 1564, glasses: 1565, extras: 1566, disk: 1567, skin: 1568 };
// The companion stands' names, as the desktop's companion editor (1581 .. 1583, then 1588 ..)
const STAND_STRING = [1581, 1582, 1583, 1588, 1589];
export const STAND_COUNT = STAND_STRING.length;
const MAX_RESULTS = 80;

function el(tag, attrs = {}, ...children) {
  const e = document.createElement(tag);
  for (const [k, v] of Object.entries(attrs)) {
    if (v === undefined || v === null || v === false) continue;
    if (k === 'class') e.className = v;
    else if (k === 'text') e.textContent = v;
    else if (k.startsWith('on')) e.addEventListener(k.slice(2), v);
    else if (v === true) e.setAttribute(k, '');
    else e.setAttribute(k, v);
  }
  for (const c of children.flat()) if (c !== null && c !== undefined && c !== false) e.append(c);
  return e;
}

const format = (text, ...args) => {
  let i = 0;
  return String(text).replace(/%(ls|d|s)/g, () => String(args[i++] ?? ''));
};

export const avatarText = a => CATEGORIES.map(c => a[c] ?? 0).join(',');

export function readLevel(storage) {
  const n = Number(storage.getItem(KEY_LEVEL));
  return n === 0 || n === 2 ? n : 1;
}
export function readProgress(storage, story) {
  return story ? clampProgress(Number(storage.getItem(KEY_STORY) ?? 0), story.book) : 0;
}
export function readStand(storage, story) {
  const n = Number(storage.getItem(KEY_STAND) ?? 0);
  const ok = Number.isInteger(n) && n >= 0 && n < STAND_COUNT;
  if (!ok) return 0;
  if (story && !rewardUnlocked(story.book, REWARD.STAND, n, readProgress(storage, story))) return 0;
  return n;
}

// env: { root, M (menutext.js), sys(id) (strings.conf text), lang, library (cards.js),
//   storage, story (story.js openStory), parts (avatar parts.conf), avatarBase, onDuel(setup),
//   onLook() after the character is saved, onArena() after an arena is picked (none: no arenas),
//   onMonsters() after 3D monsters or cards only is picked (none: an app without them) }
export function createMenu(env) {
  const { root, M, sys, library, storage, story } = env;
  const store = new DeckStore(storage, library.game.renames);
  const builtIn = library.game.bundled ?? { folders: [], decks: [] };
  const limits = library.game.banlist?.limits ?? {};
  let screen = 'main';
  let busy = false;
  let editor = null;
  let lastSetup = null;

  const cardName = code => library.text(code, env.lang).name;
  const progress = () => readProgress(storage, story);

  // ---------- picking a deck ----------
  // Sources: the player's own decks, the decks won in story mode, then each folder of deck/.
  function sources() {
    const mine = store.list();
    const out = [
      { id: 'mine', label: M.folderMine, decks: mine.filter(d => !d.folder) },
      { id: 'story', label: M.folderStory, decks: mine.filter(d => d.folder === 'Story') },
    ];
    builtIn.folders.forEach((f, i) => out.push({
      id: `b${i}`, label: `${M.folderBuiltIn}: ${f}`,
      decks: builtIn.decks.filter(d => d.f === i).map(d => ({ name: d.n, main: d.m, extra: d.x })),
    }));
    return out;
  }

  // Two lists: where the deck is and which one. allowRandom adds "random deck" for the opponent.
  function deckPicker(key, { allowRandom = false } = {}) {
    const src = sources();
    let saved = {};
    try { saved = JSON.parse(storage.getItem(`${KEY_PICK}-${key}`) ?? '{}') ?? {}; } catch { saved = {}; }
    const folder = el('select', { 'aria-label': M.yourDeck });
    const deck = el('select');
    const note = el('div', { class: 'note' });
    if (allowRandom) folder.append(new Option(M.randomDeck, 'random'));
    for (const s of src) if (s.decks.length) folder.append(new Option(`${s.label} (${s.decks.length})`, s.id));
    const fill = () => {
      const s = src.find(x => x.id === folder.value);
      deck.replaceChildren();
      deck.hidden = !s;
      if (!s) { note.textContent = ''; return; }
      s.decks.forEach((d, i) => deck.append(new Option(d.name, String(i))));
      const at = s.decks.findIndex(d => d.name === saved.name);
      if (at >= 0 && saved.source === s.id) deck.value = String(at);
      show();
    };
    const show = () => {
      const d = current();
      note.textContent = d ? `${M.cards(d.main.length)} + ${d.extra.length}` : '';
    };
    const current = () => {
      const s = src.find(x => x.id === folder.value);
      return s ? s.decks[Number(deck.value)] ?? null : null;
    };
    const firstWith = src.find(s => s.decks.length);
    folder.value = src.some(s => s.id === saved.source && s.decks.length) ? saved.source : (allowRandom ? 'random' : firstWith?.id ?? '');
    if (allowRandom && saved.source === 'random') folder.value = 'random';
    folder.onchange = () => { saved = {}; fill(); };
    deck.onchange = show;
    fill();
    return {
      node: el('div', { class: 'picker' }, folder, deck, note),
      // The chosen deck: { name, main, extra }, or a random one of every ready-made deck.
      pick() {
        storage.setItem(`${KEY_PICK}-${key}`, JSON.stringify({ source: folder.value, name: current()?.name }));
        if (folder.value === 'random') {
          const all = builtIn.decks.filter(d => d.m.length >= 40);
          const d = all[Math.floor(Math.random() * all.length)];
          return d ? { name: d.n, main: d.m, extra: d.x } : null;
        }
        return current();
      },
    };
  }

  // ---------- screens ----------
  function page(title, ...children) {
    return el('div', { class: 'menu-page' }, el('h2', { text: title }), ...children);
  }
  // action names a button for the apps' tests (data-action).
  const button = (label, run, cls = '', action) => el('button', { class: cls, type: 'button', onclick: run, 'data-action': action }, label);

  function mainScreen() {
    return el('div', { class: 'menu-page menu-main' },
      el('h1', { text: M.title }),
      button(M.vsComputer, () => go('vs'), 'big', 'vs'),
      story ? button(sys(S.MENU), () => go('story'), 'big', 'story') : null,
      button(M.deckEditor, () => openEditor(), 'big', 'editor'),
      button(M.character, () => go('avatar'), 'big', 'character'),
      env.onArena ? button(M.arena.title, () => go('arena'), 'big', 'arena') : null,
      env.onMonsters ? button(M.monsters.title, () => go('monsters'), 'big', 'monsters') : null,
    );
  }

  function vsScreen() {
    const mine = deckPicker('mine');
    const theirs = deckPicker('theirs', { allowRandom: true });
    let level = readLevel(storage);
    const hint = el('div', { class: 'note' });
    const levels = el('div', { class: 'row levels' });
    const drawLevels = () => {
      levels.replaceChildren(...M.levels.map((name, i) => button(name, () => { level = i; storage.setItem(KEY_LEVEL, String(i)); drawLevels(); }, i === level ? 'on' : '')));
      hint.textContent = M.levelHints[level];
    };
    drawLevels();
    return page(M.vsComputer,
      el('label', {}, M.yourDeck, mine.node),
      el('label', {}, M.theirDeck, theirs.node),
      el('div', { class: 'label' }, M.level), levels, hint,
      el('div', { class: 'row' },
        button(M.back, () => go('main'), '', 'back'),
        button(M.start, () => {
          const a = mine.pick(), b = theirs.pick();
          if (!a || !b) return;
          duel({ decks: [a, b], level, story: null });
        }, 'big', 'start')),
    );
  }

  function storyScreen() {
    const won = progress();
    const n = story.book.chapters.length;
    const list = el('div', { class: 'chapters' });
    story.book.chapters.forEach((c, i) => {
      const open = chapterOpen(i, won);
      const label = open
        ? `${i + 1}. ${story.text(`${i + 1}.name`)} · ${story.text(`${i + 1}.title`)}${chapterWon(i, won) ? ` ${sys(S.DONE)}` : ''}`
        : `${i + 1}. ${sys(S.LOCKED)}`;
      list.append(button(label, () => { if (open) go('chapter', i); }, open ? (chapterWon(i, won) ? 'won' : 'open') : 'locked', `chapter-${i + 1}`));
    });
    return page(story.text('title'),
      el('p', { class: 'story-text', text: won >= n ? story.text('complete') : story.text('prologue') }),
      el('div', { class: 'note', text: format(sys(S.SEALS), won, n) }),
      list,
      el('div', { class: 'row' }, button(M.back, () => go('main'), '', 'back')),
    );
  }

  function rewardLines(c) {
    const out = [];
    if (c.rewardDeck) out.push(format(sys(S.REWARD_DECK), story.text(`${story.book.chapters.indexOf(c) + 1}.name`)));
    if (c.stand >= 0 && c.stand < STAND_COUNT) out.push(format(sys(S.REWARD_STAND), sys(STAND_STRING[c.stand])));
    if (c.disk >= 0) out.push(sys(S.REWARD_DISK));
    return out;
  }

  function chapterScreen(i) {
    const c = story.book.chapters[i];
    const k = `${i + 1}.`;
    const mine = deckPicker('story');
    const won = chapterWon(i, progress());
    const rewards = rewardLines(c);
    return page(`${M.chapter(i + 1)}: ${story.text(k + 'place')}`,
      el('h3', { text: `${story.text(k + 'name')} · ${story.text(k + 'title')}` }),
      el('p', { class: 'story-text', text: story.text(k + 'intro') }),
      el('div', { class: 'note', text: `${M.storyLevel} ${M.levels[c.level]}` }),
      rewards.length ? el('div', { class: 'reward' }, el('b', { text: sys(S.REWARD) }), ...rewards.map(r => el('div', { text: r }))) : null,
      won ? el('div', { class: 'note', text: sys(S.REPLAY_NOTE) }) : null,
      el('label', {}, M.yourDeck, mine.node),
      el('div', { class: 'row' },
        button(sys(S.BACK), () => go('story'), '', 'back'),
        button(sys(S.START), () => {
          const a = mine.pick(), b = story.deck(i);
          if (!a || !b) return;
          duel({ decks: [a, { name: story.text(k + 'name'), ...b }], level: c.level, story: i });
        }, 'big', 'start')),
    );
  }

  // After a story duel: the chapter's win or loss text, and what the first win gave.
  function storyResult(i, won) {
    const before = progress();
    const c = story.book.chapters[i];
    const k = `${i + 1}.`;
    const got = [];
    if (won) {
      const first = firstWin(i, before);
      storage.setItem(KEY_STORY, String(progressAfterWin(i, before)));
      if (first) {
        if (c.rewardDeck) {
          const d = story.deck(i);
          if (d) store.save({ name: c.rewardDeck, folder: 'Story', main: d.main, extra: d.extra });
        }
        got.push(...rewardLines(c));
      }
    }
    const done = progress() >= story.book.chapters.length && won;
    return page(won ? sys(S.WON) : sys(S.LOST),
      el('p', { class: 'story-text', text: story.text(k + (won ? 'win' : 'lose')) }),
      got.length ? el('div', { class: 'reward' }, el('b', { text: sys(S.GOT) }), ...got.map(r => el('div', { text: r }))) : null,
      won && !got.length && before > i ? el('div', { class: 'note', text: sys(S.REPLAY_NOTE) }) : null,
      done && i === story.book.chapters.length - 1 ? el('p', { class: 'story-text', text: story.text('complete') }) : null,
      el('div', { class: 'row' },
        won ? null : button(M.again, () => lastSetup && duel(lastSetup)),
        button(M.toStory, () => go('story'), 'big')),
    );
  }

  function endScreen(result) {
    const text = result.won === null ? result.text : result.text;
    return page(text,
      el('div', { class: 'row' },
        button(M.again, () => lastSetup && duel(lastSetup)),
        button(M.toMenu, () => go('main'), 'big')),
    );
  }

  function leaveScreen(onLeave, onStay) {
    return page(M.leaveTitle,
      el('p', { text: M.leaveText }),
      el('div', { class: 'row' }, button(M.stay, onStay), button(M.leave, onLeave, 'big')),
    );
  }

  // ---------- one of a few, each with a picture: the arena, 3D monsters or cards only ----------
  // words: { title, note, names }; read() gives the saved one, picked() is told of a new one.
  function choiceScreen({ words, name, key, ids, read, picture, picked }) {
    const list = el('div', { class: 'arenas' });
    const fill = () => {
      const chosen = read(storage);
      list.replaceChildren(...ids.map(id => {
        const b = button(words.names[id], () => {
          storage.setItem(key, id);
          fill();
          picked?.();
        }, id === chosen ? 'on' : '', `${name}-${id}`);
        b.setAttribute('aria-pressed', String(id === chosen));
        const src = picture(id);
        if (src) b.prepend(el('img', { src, alt: '' }));
        return b;
      }));
    };
    fill();
    return page(words.title,
      el('div', { class: 'note', text: words.note }),
      list,
      el('div', { class: 'row' }, button(M.back, () => go('main'), 'big', 'back')),
    );
  }
  const arenaScreen = () => choiceScreen({
    words: M.arena, name: 'arena', key: KEY_ARENA, ids: [RANDOM_ARENA, ...ARENAS.map(a => a.id)], read: readArena,
    picture: id => (id === RANDOM_ARENA ? null : arenaPreview(id)), picked: env.onArena,
  });
  const monstersScreen = () => choiceScreen({
    words: M.monsters, name: 'monsters', key: KEY_MONSTERS, ids: MONSTER_CHOICES, read: readMonsters,
    picture: monsterPreview, picked: env.onMonsters,
  });

  // ---------- character editor ----------
  function avatarScreen() {
    const parts = env.parts;
    if (!parts) return page(M.character, el('p', { text: sys(1575) }), el('div', { class: 'row' }, button(M.back, () => go('main'))));
    const won = progress();
    const unlocked = (cat, v) => !story || cat !== 'disk' || rewardUnlocked(story.book, REWARD.DISK, v, won);
    const standOpen = v => !story || rewardUnlocked(story.book, REWARD.STAND, v, won);
    let look = parseAvatar(storage.getItem(KEY_AVATAR));
    look = look ? clampAvatar(look, parts) : randomAvatar(parts, 1);
    if (!unlocked('disk', look.disk)) look.disk = 0;
    let stand = readStand(storage, story);
    const preview = el('canvas', { class: 'avatar-preview', width: parts.canvas.w, height: parts.canvas.h });
    const standImg = el('img', { class: 'stand-preview', alt: '' });
    const rows = el('div', { class: 'avatar-rows' });
    const locks = el('div', { class: 'note' });
    let drawing = 0;
    const draw = async () => {
      const ticket = ++drawing;
      const c = await drawAvatar(env.avatarBase, look, parts);
      if (ticket !== drawing) return;
      const ctx = preview.getContext('2d');
      ctx.clearRect(0, 0, preview.width, preview.height);
      ctx.drawImage(c, 0, 0);
      standImg.src = `${env.avatarBase}pedestal_${stand}.png`;
    };
    const step = (n, v, d, ok) => {
      for (let k = 1; k <= n; ++k) {
        const x = (v + d * k + n * 16) % n;
        if (ok(x)) return x;
      }
      return v;
    };
    const fill = () => {
      rows.replaceChildren();
      for (const cat of CATEGORIES) {
        const n = parts.counts[cat];
        if (n <= 1) continue;
        const ok = v => unlocked(cat, v);
        rows.append(el('div', { class: 'avatar-row' },
          el('span', { text: sys(CATEGORY_STRING[cat]) }),
          button('◀', () => { look[cat] = step(n, look[cat], -1, ok); fill(); draw(); }),
          el('span', { class: 'count', text: format(sys(1574), look[cat] + 1, n) }),
          button('▶', () => { look[cat] = step(n, look[cat], 1, ok); fill(); draw(); }),
        ));
      }
      rows.append(el('div', { class: 'avatar-row' },
        el('span', { text: sys(1580).replace(/:$/, '') || M.avatar.stand }),
        button('◀', () => { stand = step(STAND_COUNT, stand, -1, standOpen); fill(); draw(); }),
        el('span', { class: 'count', text: sys(STAND_STRING[stand]) }),
        button('▶', () => { stand = step(STAND_COUNT, stand, 1, standOpen); fill(); draw(); }),
      ));
      const lines = [];
      if (story) {
        for (let v = 0; v < parts.counts.disk; ++v) {
          if (!unlocked('disk', v)) lines.push(`${sys(1567)} ${v}: ${format(sys(S.UNLOCK_HINT), lockingChapter(story.book, REWARD.DISK, v))}`);
        }
        for (let v = 0; v < STAND_COUNT; ++v) {
          if (!standOpen(v)) lines.push(`${sys(STAND_STRING[v])}: ${format(sys(S.UNLOCK_HINT), lockingChapter(story.book, REWARD.STAND, v))}`);
        }
      }
      locks.textContent = lines.join('\n');
    };
    fill();
    draw();
    return page(sys(1560),
      el('div', { class: 'avatar-box' }, el('div', { class: 'avatar-figure' }, preview, standImg), rows),
      locks,
      el('div', { class: 'row' },
        button(sys(1572), () => go('main'), '', 'back'),
        button(sys(1570), () => {
          const r = randomAvatar(parts, (Math.random() * 0x7fffffff) | 0);
          for (const c of CATEGORIES) look[c] = unlocked(c, r[c]) ? r[c] : 0;
          fill(); draw();
        }),
        button(sys(1571), () => {
          storage.setItem(KEY_AVATAR, avatarText(look));
          storage.setItem(KEY_STAND, String(stand));
          env.onLook?.();
          go('main');
          env.say?.(M.avatar.saved);
        }, 'big')),
    );
  }

  // ---------- deck editor ----------
  function openEditor(deck) {
    const first = deck ?? store.list().find(d => !d.folder) ?? { name: store.freeName('Deck'), folder: '', main: [], extra: [] };
    editor = { deck: { ...first, main: [...first.main], extra: [...first.extra] }, savedAs: deck || store.find(first.name, first.folder) ? first.name : null,
      dirty: false, tab: (first.main.length ? 'deck' : 'search'), query: '', filter: 'all', info: null, note: '', copying: false, confirm: null };
    go('editor');
  }

  function typeLine(c) {
    if (c.type & TYPE.MONSTER) {
      const lv = levelOf(c);
      const star = c.type & TYPE.LINK ? `LINK-${lv}` : c.type & TYPE.XYZ ? `☆${lv}` : `★${lv}`;
      const stats = c.type & TYPE.LINK ? `${c.atk < 0 ? '?' : c.atk}` : `${c.atk < 0 ? '?' : c.atk} / ${c.def < 0 ? '?' : c.def}`;
      return `${sys(1050)} ${star} · ${stats}`;
    }
    return c.type & TYPE.SPELL ? sys(1051) : sys(1052);
  }

  function search(query, filter) {
    const q = query.trim().toLowerCase();
    const want = c => {
      if (filter === 'monster' && (!(c.type & TYPE.MONSTER) || isExtraCard(c.type))) return false;
      if (filter === 'spell' && !(c.type & TYPE.SPELL)) return false;
      if (filter === 'trap' && !(c.type & TYPE.TRAP)) return false;
      if (filter === 'extra' && !isExtraCard(c.type)) return false;
      if (!q) return true;
      if (/^\d+$/.test(q) && String(c.code) === q) return true;
      const local = c.texts?.[env.lang]?.name;
      return c.name.toLowerCase().includes(q) || (local ? local.toLowerCase().includes(q) : false);
    };
    const out = [];
    let total = 0;
    for (const c of library.playable()) {
      if (!want(c)) continue;
      ++total;
      if (out.length < MAX_RESULTS) out.push(c);
    }
    const name = c => library.text(c.code, env.lang).name;
    const exact = c => (name(c).toLowerCase() === q ? 0 : name(c).toLowerCase().startsWith(q) ? 1 : 2);
    out.sort((a, b) => exact(a) - exact(b) || name(a).localeCompare(name(b)));
    return { out, total };
  }

  function editorScreen() {
    const E = M.editor;
    const st = editor;
    const d = st.deck;
    const readOnly = d.folder === 'Story';
    const info = library.info;
    const changed = () => { st.dirty = true; st.note = ''; };
    const redraw = () => go('editor', null, { keepScroll: true });

    if (st.confirm) {
      const c = st.confirm;
      return page(c.title, el('div', { class: 'row' }, button(M.back, () => { st.confirm = null; redraw(); }), button(c.yes, c.run, 'big')));
    }
    if (st.copying) {
      const pick = deckPicker('copy');
      return page(E.copyFrom, el('label', {}, pick.node), el('div', { class: 'row' },
        button(M.back, () => { st.copying = false; redraw(); }),
        button(E.copy, () => {
          const src = pick.pick();
          if (!src) return;
          openEditor({ name: store.freeName(src.name), folder: '', main: src.main, extra: src.extra });
          editor.savedAs = null;
          editor.dirty = true;
          redraw();
        }, 'big')));
    }

    // Which deck: the player's own and the ones won in story mode.
    const list = el('select', { 'aria-label': E.decks });
    const all = store.list();
    all.forEach((x, i) => list.append(new Option(x.folder ? `${M.folderStory}: ${x.name}` : x.name, String(i))));
    if (!st.savedAs) list.append(new Option(d.name, 'new'));
    list.value = st.savedAs ? String(all.findIndex(x => x.name === st.savedAs && x.folder === d.folder)) : 'new';
    list.onchange = () => {
      const open = () => openEditor(all[Number(list.value)]);
      if (st.dirty) st.confirm = { title: E.unsaved, yes: E.unsavedLeave, run: open };
      else { open(); return; }
      redraw();
    };

    const name = el('input', { value: d.name, maxlength: '60', 'aria-label': E.name, disabled: readOnly });
    name.oninput = () => { d.name = name.value; st.dirty = true; };
    const save = () => {
      if (!d.name.trim()) { st.note = E.noName; redraw(); return; }
      if (st.savedAs && st.savedAs !== d.name.trim()) store.remove(st.savedAs, '');
      const saved = store.save(d);
      st.savedAs = saved.name;
      d.name = saved.name;
      st.dirty = false;
      st.note = E.saved;
      redraw();
    };

    const problems = deckProblems(d, info, limits);
    const problemLines = problems.slice(0, 4).map(p => {
      const f = E.problems[p.kind];
      if (p.kind === 'main-count' || p.kind === 'extra-count') return f(p.count);
      if (p.kind === 'unknown') return f(p.code);
      return p.kind === 'banlist' ? f(cardName(p.code), p.count) : f(cardName(p.code));
    });

    const add = c => {
      if (readOnly) return;
      const r = addCard(d, c, info, limits);
      if (r === 'main' || r === 'extra') changed(); else st.note = E.reasons[r];
      redraw();
    };
    const take = (code, part) => {
      if (readOnly) return;
      const i = d[part].lastIndexOf(code);
      if (i >= 0) { d[part].splice(i, 1); changed(); }
      redraw();
    };
    const showInfo = async code => {
      st.info = code;
      await library.loadTexts([code]);
      if (st.info === code) redraw();
    };

    const row = (c, count, part) => el('div', { class: 'card-row' },
      el('span', { class: 'swatch', style: `background:${frameColour(c)}` }),
      el('button', { class: 'card-name', type: 'button', onclick: () => showInfo(c.code) },
        el('b', { text: (count ? `${count}× ` : '') + library.text(c.code, env.lang).name }), el('small', { text: typeLine(c) })),
      part ? button('−', () => take(c.code, part)) : null,
      readOnly ? null : button('+', () => add(c)),
    );
    const grouped = part => {
      const counts = new Map();
      for (const code of d[part]) counts.set(code, (counts.get(code) ?? 0) + 1);
      return [...counts].map(([code, n]) => info.get(code) ? row(info.get(code), n, part) : null);
    };

    let body;
    if (st.tab === 'deck') {
      body = d.main.length + d.extra.length === 0 ? el('p', { class: 'note', text: E.empty }) : el('div', {},
        el('h3', { text: `${E.main}: ${d.main.length}` }), ...grouped('main'),
        el('h3', { text: `${E.extra}: ${d.extra.length}` }), ...grouped('extra'));
    } else {
      const input = el('input', { value: st.query, placeholder: E.search, 'aria-label': E.search, type: 'search' });
      const filter = el('select', { 'aria-label': E.all });
      for (const [v, label] of [['all', E.all], ['monster', E.monsters], ['spell', E.spells], ['trap', E.traps], ['extra', E.extraCards]]) filter.append(new Option(label, v));
      filter.value = st.filter;
      const results = el('div', { class: 'results' });
      const run = () => {
        const { out, total } = search(st.query, st.filter);
        results.replaceChildren(el('div', { class: 'note', text: E.found(total) }), ...out.map(c => row(c, 0, null)),
          total > out.length ? el('div', { class: 'note', text: E.more(total - out.length) }) : null);
      };
      let timer = 0;
      input.oninput = () => { st.query = input.value; clearTimeout(timer); timer = setTimeout(run, 200); };
      filter.onchange = () => { st.filter = filter.value; run(); };
      run();
      body = el('div', {}, el('div', { class: 'row' }, input, filter), results);
    }

    let infoBox = null;
    if (st.info) {
      const c = info.get(st.info);
      const t = library.text(st.info, env.lang);
      const inMain = d.main.includes(st.info), inExtra = d.extra.includes(st.info);
      infoBox = el('div', { class: 'card-info' },
        el('b', { text: t.name }), el('small', { text: c ? typeLine(c) : '' }),
        el('p', { text: t.desc }),
        el('div', { class: 'row' },
          readOnly || !(inMain || inExtra) ? null : button(E.take, () => take(st.info, inExtra && !inMain ? 'extra' : 'main')),
          readOnly || !c ? null : button(E.add, () => add(c)),
          button('✕', () => { st.info = null; redraw(); })));
    }

    return el('div', { class: 'menu-page editor' },
      el('h2', { text: M.deckEditor }),
      el('div', { class: 'row' }, list,
        button(E.newDeck, () => {
          const open = () => { openEditor({ name: store.freeName('Deck'), folder: '', main: [], extra: [] }); editor.savedAs = null; redraw(); };
          if (st.dirty) { st.confirm = { title: E.unsaved, yes: E.unsavedLeave, run: open }; redraw(); } else open();
        }),
        button(E.copyDeck, () => { st.copying = true; redraw(); })),
      readOnly ? el('div', { class: 'note', text: E.storyLocked }) : el('div', { class: 'row' }, name,
        button(E.save, save, 'big'),
        button(E.sort, () => { d.main = sortDeck(d.main, info); d.extra = sortDeck(d.extra, info); changed(); redraw(); }),
        st.savedAs ? button(E.remove, () => { st.confirm = { title: E.removeAsk, yes: E.removeYes, run: () => { store.remove(st.savedAs, d.folder); openEditor(); editor.note = E.removed; redraw(); } }; redraw(); }) : null),
      el('div', { class: 'note' }, `${E.main}: ${d.main.length} · ${E.extra}: ${d.extra.length}`),
      problemLines.length ? el('div', { class: 'problems' }, ...problemLines.map(p => el('div', { text: p })), el('small', { text: E.problemNote })) : null,
      st.note ? el('div', { class: 'note strong', text: st.note }) : null,
      el('div', { class: 'row tabs' },
        button(E.deckTab, () => { st.tab = 'deck'; redraw(); }, st.tab === 'deck' ? 'on' : ''),
        button(E.searchTab, () => { st.tab = 'search'; redraw(); }, st.tab === 'search' ? 'on' : '')),
      body,
      infoBox,
      el('div', { class: 'row' }, button(M.back, () => {
        if (st.dirty && !readOnly) { st.confirm = { title: E.unsaved, yes: E.unsavedLeave, run: () => { editor = null; go('main'); } }; redraw(); } else { editor = null; go('main'); }
      }, '', 'back')),
    );
  }

  // ---------- running ----------
  async function duel(setup) {
    if (busy) return;
    busy = true;
    lastSetup = setup;
    root.replaceChildren(page(M.preparing));
    try {
      await env.onDuel(setup);
      hide();
    } catch (err) {
      console.error(err);
      go(setup.story === null ? 'vs' : 'chapter', setup.story);
      env.say?.(`${M.failed}: ${err?.message ?? err}`);
    } finally {
      busy = false;
    }
  }

  let arg = null;
  function go(name, a = arg, { keepScroll = false } = {}) {
    screen = name;
    arg = a;
    const top = keepScroll ? root.querySelector('.menu-page')?.scrollTop ?? 0 : 0;
    let node;
    switch (name) {
      case 'vs': node = vsScreen(); break;
      case 'story': node = storyScreen(); break;
      case 'chapter': node = chapterScreen(a); break;
      case 'avatar': node = avatarScreen(); break;
      case 'arena': node = arenaScreen(); break;
      case 'monsters': node = monstersScreen(); break;
      case 'editor': node = editor ? editorScreen() : (openEditor(), null); break;
      default: node = mainScreen();
    }
    if (!node) return;
    root.replaceChildren(node);
    root.hidden = false;
    document.body.classList.add('in-menu');
    if (keepScroll) node.scrollTop = top;
  }

  function hide() {
    root.hidden = true;
    root.replaceChildren();
    document.body.classList.remove('in-menu');
  }

  return {
    get visible() { return !root.hidden; },
    get screen() { return screen; },
    get lastSetup() { return lastSetup; },
    show: (name = 'main', a) => go(name, a),
    hide,
    // A duel ended: the story's result, or play again / back to the menu.
    finished(setup, won, text) {
      if (setup?.story !== null && setup?.story !== undefined && story) {
        root.replaceChildren(storyResult(setup.story, won));
      } else {
        root.replaceChildren(endScreen({ won, text }));
      }
      root.hidden = false;
      document.body.classList.add('in-menu');
    },
    confirmLeave(onLeave, onStay) {
      root.replaceChildren(leaveScreen(onLeave, onStay));
      root.hidden = false;
      document.body.classList.add('in-menu');
    },
    again: () => lastSetup && duel(lastSetup),
  };
}
