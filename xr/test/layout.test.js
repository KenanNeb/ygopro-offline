import { test } from 'node:test';
import assert from 'node:assert/strict';
import { allZones, zonePosition, matSize, handPositions, CARD_W, CARD_H } from '../src/layout.js';

test('cards are about real size', () => {
  assert.ok(Math.abs(CARD_W - 0.0595) < 0.001);
  assert.ok(Math.abs(CARD_H - 0.085) < 0.001);
});

test('player 1 is the mirror of player 0', () => {
  for (const zone of ['mzone', 'szone', 'deck', 'grave', 'extra', 'field', 'banished']) {
    const a = zonePosition(0, zone, 0), b = zonePosition(1, zone, 0);
    assert.ok(Math.abs(a.x + b.x) < 1e-9, zone);
    assert.ok(Math.abs(a.z + b.z) < 1e-9, zone);
    assert.equal(b.rot, Math.PI);
  }
});

test('player 0 sits on the +z side and no two zones overlap', () => {
  assert.ok(zonePosition(0, 'mzone', 0).z > 0);
  const zones = allZones();
  for (let i = 0; i < zones.length; i++) {
    for (let j = i + 1; j < zones.length; j++) {
      const d = Math.hypot(zones[i].x - zones[j].x, zones[i].z - zones[j].z);
      assert.ok(d > CARD_W * 0.99, `${JSON.stringify(zones[i])} ${JSON.stringify(zones[j])}`);
    }
  }
});

test('the mat fits on a table', () => {
  const { width, depth } = matSize();
  assert.ok(width > 0.6 && width < 1.0, `width ${width}`);
  assert.ok(depth > 0.6 && depth < 0.9, `depth ${depth}`);
});

test('the hand fans out in front of its player', () => {
  const h = handPositions(0, 6);
  assert.equal(h.length, 6);
  assert.ok(h.every(p => p.z > zonePosition(0, 'szone', 0).z));
  assert.ok(h[0].x < h[5].x);
  assert.ok(handPositions(1, 3).every(p => p.z < 0));
});
