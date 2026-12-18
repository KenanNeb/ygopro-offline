import { test } from 'node:test';
import assert from 'node:assert/strict';
import { nativeBridge, readFrame, isLevel } from '../src/native.js';

const I = [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1];
// Rotated 90° about x: the surface's up axis lies flat, as on a wall.
const WALL = [1, 0, 0, 0, 0, 0, 1, 0, 0, -1, 0, 0, 0, 0, 0, 1];

test('no bridge in an ordinary browser', () => {
  assert.equal(nativeBridge({}), null);
  assert.equal(nativeBridge({ webkit: { messageHandlers: {} } }), null);
});

test('the page talks to the iPhone app and takes its frames only while the camera is on', () => {
  const sent = [];
  const win = { webkit: { messageHandlers: { ygoNative: { postMessage: m => sent.push(m) } } }, ygoNativeInfo: { ar: true } };
  const b = nativeBridge(win);
  assert.equal(b.ar, true);
  win.ygoNative.frame({ c: I, p: I, h: null, a: null, t: 'normal' });
  assert.equal(b.frame, null, 'ignored before start');
  b.start();
  win.ygoNative.frame({ c: I, p: I, h: I, a: I, t: 'normal' });
  assert.deepEqual(b.frame.hit, I);
  assert.deepEqual(b.frame.anchor, I);
  b.place(new Float32Array(I));
  b.ready({ rules: true, cards: 2 });
  b.stop();
  assert.equal(b.frame, null);
  assert.deepEqual(sent.map(m => m.type), ['start', 'place', 'ready', 'stop']);
  assert.deepEqual(sent[1].m, I);
  assert.equal(sent[2].rules, true);
});

test('frames are checked before they are used', () => {
  assert.equal(readFrame(null), null);
  assert.equal(readFrame({ c: I }), null);
  assert.equal(readFrame({ c: I, p: [1, 2] }), null);
  assert.equal(readFrame({ c: I, p: I.map(() => NaN) }), null);
  const f = readFrame({ c: I, p: I, h: WALL, a: 'x', t: 'weird' });
  assert.equal(f.hit, null, 'walls do not take the mat');
  assert.equal(f.anchor, null);
  assert.equal(f.tracking, 'off');
  assert.equal(isLevel(I), true);
  assert.equal(isLevel(WALL), false);
});
