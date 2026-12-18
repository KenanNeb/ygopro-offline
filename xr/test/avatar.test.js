import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { parseParts, parseAvatar, clampAvatar, randomAvatar, layerFiles } from '../src/avatar.js';

const partsText = readFileSync(new URL('../../textures/avatar/parts.conf', import.meta.url), 'utf8');

test('reads the repo parts.conf', () => {
  const p = parseParts(partsText);
  assert.deepEqual(p.canvas, { w: 256, h: 512 });
  assert.equal(p.counts.outfit, 8);
});

test('reads the system.conf avatar value', () => {
  assert.deepEqual(parseAvatar('1,2,3,4,0,0,1,5'), { outfit: 1, head: 2, face: 3, eyes: 4, glasses: 0, extras: 0, disk: 1, skin: 5 });
  assert.equal(parseAvatar('1,2,3'), null);
  assert.equal(parseAvatar('a,b,c,d,e,f,g,h'), null);
});

test('options out of range become 0', () => {
  const p = parseParts(partsText);
  assert.equal(clampAvatar(parseAvatar('15,1,1,1,1,1,1,1'), p).outfit, 0);
});

test('a random look stays in range and repeats with the seed', () => {
  const p = parseParts(partsText);
  const a = randomAvatar(p, 9);
  assert.deepEqual(a, randomAvatar(p, 9));
  for (const [c, v] of Object.entries(a)) assert.ok(v < p.counts[c] || p.counts[c] === 0, c);
});

test('layers skip "none" options and every listed picture exists', () => {
  const look = { outfit: 1, head: 2, face: 0, eyes: 0, glasses: 0, extras: 0, disk: 3, skin: 1 };
  const files = layerFiles(look);
  assert.ok(!files.some(f => f.startsWith('glasses/') || f.startsWith('extras/')));
  assert.equal(files[files.length - 1], 'disk/3.png');
  for (const f of files.filter(f => !f.includes('_back'))) {
    readFileSync(new URL(`../../textures/avatar/${f}`, import.meta.url));
  }
});
