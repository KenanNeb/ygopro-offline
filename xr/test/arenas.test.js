// The arenas: picking one, showing it in the room, and their picture files.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import * as THREE from 'three';
import { ARENAS, KEY_ARENA, RANDOM_ARENA, arenaPreview, createArenaRoom, nextArena, readArena } from '../src/arenas.js';
import { MENU_LANGUAGES, menuStrings } from '../src/menutext.js';

const store = v => ({ getItem: k => (k === KEY_ARENA ? v : null) });

test('the saved choice is an arena or random', () => {
  assert.equal(readArena(store(null)), RANDOM_ARENA);
  assert.equal(readArena(store('no such place')), RANDOM_ARENA);
  assert.equal(readArena(store('ice')), 'ice');
});

test('a chosen arena stays, a random one is never the same twice in a row', () => {
  assert.equal(nextArena('neon', 'neon'), 'neon');
  for (const { id } of ARENAS) {
    const seen = new Set();
    for (let r = 0; r <= 1; r += 0.05) seen.add(nextArena(RANDOM_ARENA, id, () => r));
    assert.deepEqual([...seen].sort(), ARENAS.map(a => a.id).filter(x => x !== id).sort());
  }
});

// Width and height from a JPEG's frame header.
function jpegSize(path) {
  const b = readFileSync(new URL(`../public/${path}`, import.meta.url));
  assert.equal(b.readUInt16BE(0), 0xffd8, `${path} is a JPEG`);
  for (let i = 2; i < b.length;) {
    const marker = b[i + 1];
    if (marker >= 0xc0 && marker <= 0xc2) return { width: b.readUInt16BE(i + 7), height: b.readUInt16BE(i + 5), bytes: b.length };
    i += 2 + b.readUInt16BE(i + 2);
  }
  throw new Error(`${path}: no size`);
}

test('every arena has its pictures, in sizes a phone can hold, and a name in every language', () => {
  for (const a of ARENAS) {
    const wall = jpegSize(a.wall);
    assert.equal(wall.width / wall.height, 4, `${a.id}: the wall goes all the way round`);
    assert.ok(wall.width <= 4096 && wall.bytes < 2.5e6, `${a.id}: wall ${wall.width} px, ${wall.bytes} bytes`);
    if (a.floor) {
      const floor = jpegSize(a.floor);
      assert.equal(floor.width, floor.height);
      assert.ok(floor.width <= 1024 && floor.bytes < 8e5, `${a.id}: floor ${floor.bytes} bytes`);
    }
    assert.ok(jpegSize(arenaPreview(a.id)).bytes < 8e4, `${a.id}: the menu's picture is small`);
    for (const lang of MENU_LANGUAGES) assert.ok(menuStrings(lang).arena.names[a.id], `${a.id} in ${lang}`);
  }
  for (const lang of MENU_LANGUAGES) assert.ok(menuStrings(lang).arena.names[RANDOM_ARENA]);
});

function setUp({ broken = [] } = {}) {
  const room = new THREE.Group();
  const floor = new THREE.Mesh();
  const background = new THREE.Color(0x14161d);
  room.add(floor);
  const waiting = new Map();
  const freed = [];
  const load = url => new Promise((done, fail) => waiting.set(url, () => {
    if (broken.includes(url)) { fail(new Error(url)); return; }
    const t = new THREE.Texture({ width: 4096, height: url.includes('floor') ? 4096 : 1024 });
    t.addEventListener('dispose', () => freed.push(url));
    done(t);
  }));
  const arenas = createArenaRoom({ THREE, room, floor, background, load });
  const finish = id => { for (const [url, go] of waiting) if (ARENAS.find(a => a.id === id && (a.wall === url || a.floor === url))) { waiting.delete(url); go(); } };
  return { room, floor, background, arenas, finish, freed };
}

test('an arena takes the place of the one before it, which is freed', async () => {
  const s = setUp();
  const ice = ARENAS.find(a => a.id === 'ice');
  let done = s.arenas.show('ice');
  s.finish('ice');
  await done;
  assert.equal(s.arenas.current, 'ice');
  assert.equal(s.room.children.length, 3, 'the plain floor, the wall and the floor picture');
  assert.equal(s.floor.visible, false);
  assert.equal(s.background.getHex(), ice.sky);
  assert.equal(s.room.children[1].material.map.repeat.x, -1, 'not mirrored from inside');
  done = s.arenas.show('colosseum');
  assert.equal(s.arenas.current, 'ice', 'stays until the next one is loaded');
  s.finish('colosseum');
  await done;
  assert.equal(s.room.children.length, 2);
  assert.equal(s.floor.visible, true, 'no floor picture: the plain floor');
  assert.equal(s.background.getHex(), 0x14161d);
  assert.deepEqual(s.freed.sort(), [ice.wall, ice.floor].sort());
});

test('outside VR the room is the plain one again', async () => {
  const s = setUp();
  s.arenas.setVisible(false);
  const done = s.arenas.show('ice');
  s.finish('ice');
  await done;
  const look = () => [s.floor.visible, s.background.getHex(), ...s.room.children.slice(1).map(m => m.visible)];
  assert.deepEqual(look(), [true, 0x14161d, false, false]);
  s.arenas.setVisible(true);
  assert.deepEqual(look(), [false, ARENAS.find(a => a.id === 'ice').sky, true, true]);
  s.arenas.setVisible(false);
  assert.deepEqual(look(), [true, 0x14161d, false, false]);
});

test('only the last arena asked for is shown, however the pictures arrive', async () => {
  const s = setUp();
  const a = s.arenas.show('volcano'), b = s.arenas.show('neon');
  s.finish('neon');
  await b;
  s.finish('volcano');
  await a;
  assert.equal(s.arenas.current, 'neon');
  assert.equal(s.room.children.length, 3);
  assert.equal(s.freed.length, 2, 'the late one is freed');
});

test('a missing picture keeps the arena there is, and can be tried again', async () => {
  const s = setUp({ broken: ['arenas/ice.jpg'] });
  let done = s.arenas.show('neon');
  s.finish('neon');
  await done;
  for (let i = 0; i < 2; ++i) {
    done = s.arenas.show('ice');
    s.finish('ice');
    await done;
    assert.equal(s.arenas.current, 'neon');
  }
  assert.deepEqual(s.freed, ['arenas/ice-floor.jpg', 'arenas/ice-floor.jpg']);
});
