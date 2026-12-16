import { test } from 'node:test';
import assert from 'node:assert/strict';
import { SOUNDS, createSound } from '../src/sound.js';
import { CUE_SOUND } from '../src/fx.js';

class FakeParam { setValueAtTime() {} exponentialRampToValueAtTime(v) { assert.ok(v > 0, 'exponential ramps need a value above 0'); } }
class FakeNode { constructor() { this.gain = new FakeParam(); this.frequency = new FakeParam(); } connect() {} start() {} stop() {} }
class FakeContext {
  constructor() { this.made = []; this.currentTime = 0; this.sampleRate = 8000; this.destination = {}; this.state = 'running'; }
  createGain() { this.made.push('gain'); return new FakeNode(); }
  createOscillator() { this.made.push('osc'); return new FakeNode(); }
  createBufferSource() { this.made.push('noise'); return new FakeNode(); }
  createBiquadFilter() { this.made.push('filter'); return new FakeNode(); }
  createBuffer(_, n) { const d = new Float32Array(n); return { getChannelData: () => d }; }
}

test('every cue that has a sound names a sound that exists', () => {
  for (const s of Object.values(CUE_SOUND)) assert.ok(SOUNDS[s], s);
});

test('sounds play through Web Audio and stay quiet when muted', () => {
  const store = new Map();
  const storage = { getItem: k => store.get(k) ?? null, setItem: (k, v) => store.set(k, v) };
  let ctx;
  const snd = createSound({ AudioContextImpl: class extends FakeContext { constructor() { super(); ctx = this; } }, storage });
  for (const name of Object.keys(SOUNDS)) assert.equal(snd.play(name), true, name);
  assert.ok(ctx.made.includes('osc') && ctx.made.includes('noise'));
  assert.equal(snd.play('nothing'), false);
  snd.setMuted(true);
  assert.equal(snd.play('summon'), false);
  assert.equal(createSound({ AudioContextImpl: FakeContext, storage }).muted, true, 'muting is remembered');
  assert.equal(createSound({ AudioContextImpl: undefined, storage: null }).play('summon'), false, 'no Web Audio: silent');
});
