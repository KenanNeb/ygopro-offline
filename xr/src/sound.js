// Sound effects made on the spot with Web Audio: short tones and noise bursts, so they are our
// own, cost no download and work offline. Each sound is a list of parts:
//   { tone: [fromHz, toHz], wave, dur, at?, gain? }   a pitch sweep
//   { noise: [filterType, fromHz, toHz], dur, at?, gain? }   filtered white noise
export const SOUNDS = {
  summon: [{ tone: [260, 640], wave: 'triangle', dur: 0.2 }, { noise: ['highpass', 2500, 6000], dur: 0.12, gain: 0.08 }],
  spsummon: [{ tone: [200, 900], wave: 'sawtooth', dur: 0.32, gain: 0.12 }, { tone: [600, 1300], wave: 'triangle', dur: 0.28, at: 0.1 }, { noise: ['bandpass', 1500, 7000], dur: 0.4, gain: 0.1 }],
  set: [{ noise: ['lowpass', 1800, 900], dur: 0.09, gain: 0.25 }, { tone: [170, 140], wave: 'sine', dur: 0.08 }],
  activate: [{ tone: [520, 1040], wave: 'square', dur: 0.12, gain: 0.08 }, { tone: [780, 1560], wave: 'triangle', dur: 0.18, at: 0.08 }],
  flip: [{ noise: ['bandpass', 2600, 3600], dur: 0.07, gain: 0.2 }],
  destroy: [{ noise: ['lowpass', 1400, 300], dur: 0.4, gain: 0.3 }, { tone: [220, 55], wave: 'sawtooth', dur: 0.35, gain: 0.1 }],
  banish: [{ tone: [1100, 180], wave: 'sine', dur: 0.45 }, { noise: ['highpass', 4000, 1500], dur: 0.35, gain: 0.08 }],
  draw: [{ noise: ['bandpass', 4200, 6200], dur: 0.08, gain: 0.18 }],
  shuffle: [{ noise: ['bandpass', 3000, 5000], dur: 0.08, gain: 0.15 }, { noise: ['bandpass', 3500, 5500], dur: 0.08, at: 0.09, gain: 0.15 }, { noise: ['bandpass', 3200, 5200], dur: 0.08, at: 0.18, gain: 0.15 }],
  attack: [{ noise: ['bandpass', 600, 2400], dur: 0.25, gain: 0.25 }, { tone: [420, 140], wave: 'sawtooth', dur: 0.22, gain: 0.1 }],
  damage: [{ tone: [170, 50], wave: 'sawtooth', dur: 0.38, gain: 0.16 }, { noise: ['lowpass', 900, 200], dur: 0.25, gain: 0.25 }],
  gain: [{ tone: [520, 880], wave: 'sine', dur: 0.18 }, { tone: [780, 1320], wave: 'sine', dur: 0.22, at: 0.1 }],
  turn: [{ tone: [523, 523], wave: 'triangle', dur: 0.12 }, { tone: [784, 784], wave: 'triangle', dur: 0.2, at: 0.12 }],
  phase: [{ tone: [660, 660], wave: 'sine', dur: 0.08, gain: 0.12 }],
  button: [{ tone: [880, 880], wave: 'sine', dur: 0.035, gain: 0.08 }],
  win: [523, 659, 784, 1047].map((f, i) => ({ tone: [f, f], wave: 'triangle', dur: 0.22, at: i * 0.14 })),
  lose: [440, 392, 330, 262].map((f, i) => ({ tone: [f, f * 0.97], wave: 'triangle', dur: 0.28, at: i * 0.18 })),
};

// Makes the sound player. The audio context starts on the first sound after a tap or click
// (browsers allow sound only then). Muting is kept between visits.
export function createSound({ AudioContextImpl = globalThis.AudioContext ?? globalThis.webkitAudioContext, storage = globalThis.localStorage } = {}) {
  let ctx = null;
  let noiseBuffer = null;
  let muted = storage?.getItem?.('ygo-sound') === 'off';

  function context() {
    if (!ctx && AudioContextImpl) ctx = new AudioContextImpl();
    if (ctx?.state === 'suspended') ctx.resume?.();
    return ctx;
  }

  function noise(c) {
    if (!noiseBuffer) {
      noiseBuffer = c.createBuffer(1, Math.floor(c.sampleRate * 0.5), c.sampleRate);
      const data = noiseBuffer.getChannelData(0);
      for (let i = 0; i < data.length; i++) data[i] = Math.random() * 2 - 1;
    }
    return noiseBuffer;
  }

  function part(c, out, p, t0) {
    const t = t0 + (p.at ?? 0);
    const g = c.createGain();
    const peak = p.gain ?? 0.18;
    g.gain.setValueAtTime(0.0001, t);
    g.gain.exponentialRampToValueAtTime(peak, t + 0.01);
    g.gain.exponentialRampToValueAtTime(0.0001, t + p.dur);
    g.connect(out);
    if (p.tone) {
      const o = c.createOscillator();
      o.type = p.wave ?? 'sine';
      o.frequency.setValueAtTime(p.tone[0], t);
      o.frequency.exponentialRampToValueAtTime(p.tone[1], t + p.dur);
      o.connect(g);
      o.start(t);
      o.stop(t + p.dur + 0.02);
    } else if (p.noise) {
      const src = c.createBufferSource();
      src.buffer = noise(c);
      const f = c.createBiquadFilter();
      f.type = p.noise[0];
      f.frequency.setValueAtTime(p.noise[1], t);
      f.frequency.exponentialRampToValueAtTime(p.noise[2], t + p.dur);
      src.connect(f);
      f.connect(g);
      src.start(t);
      src.stop(t + p.dur + 0.02);
    }
  }

  return {
    get muted() { return muted; },
    setMuted(value) {
      muted = !!value;
      storage?.setItem?.('ygo-sound', muted ? 'off' : 'on');
    },
    // Call from a tap or click so later sounds may play.
    unlock() { if (!muted) context(); },
    play(name) {
      const recipe = SOUNDS[name];
      if (muted || !recipe) return false;
      const c = context();
      if (!c) return false;
      const t0 = c.currentTime + 0.01;
      for (const p of recipe) part(c, c.destination, p, t0);
      return true;
    },
  };
}
