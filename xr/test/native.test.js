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

test('the Android app talks through ygoAndroid, with JSON text both ways', () => {
  const sent = [];
  const win = { ygoAndroid: { postMessage: t => sent.push(JSON.parse(t)), info: () => JSON.stringify({ app: 'ar', ar: true }) } };
  const b = nativeBridge(win);
  assert.equal(b.platform, 'android');
  assert.equal(b.app, 'ar');
  assert.equal(b.ar, true);
  b.start();
  win.ygoNative.frame({ c: I, p: I, h: I, a: null, t: 'limited' });
  assert.equal(b.frame.tracking, 'limited');
  b.place(I);
  assert.deepEqual(sent.map(m => m.type), ['start', 'place']);
  assert.deepEqual(sent[1].m, I);
});

test('each app says which it is; only the AR app offers the camera', () => {
  const app = (info, android) => nativeBridge(android
    ? { ygoAndroid: { postMessage() {}, info: () => info } }
    : { webkit: { messageHandlers: { ygoNative: { postMessage() {} } } }, ygoNativeInfo: info });
  assert.equal(app({ app: 'game', ar: true }).app, 'game');
  assert.equal(app({ app: 'game', ar: true }).ar, false, 'the game app never opens the camera');
  assert.equal(app({ app: 'vr' }).app, 'vr');
  assert.equal(app({ ar: true }).app, 'ar', 'the first iPhone app had no name for it: AR');
  assert.equal(app({ app: 'other', ar: 'yes' }).ar, false);
  assert.equal(app('{"app":"vr"}', true).app, 'vr');
  assert.equal(app('not json', true).app, 'ar');
  assert.equal(nativeBridge({ ygoAndroid: {} }), null, 'no message channel, no bridge');
});

test("the phone's Back button goes to the page first", () => {
  const win = { ygoAndroid: { postMessage() {}, info: () => '{"app":"vr"}' } };
  const b = nativeBridge(win);
  assert.equal(win.ygoNative.back(), false, 'nothing to leave: the app closes');
  let left = 0;
  b.onBack = () => { left++; return true; };
  assert.equal(win.ygoNative.back(), true);
  b.onBack = () => { throw new Error('x'); };
  assert.equal(win.ygoNative.back(), false);
  assert.equal(left, 1);
});
