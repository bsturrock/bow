// Tiny synthesized SFX. No assets.
let ctx = null;
let master = null;
let noiseBuf = null;

export function initAudio() {
  if (ctx) return;
  ctx = new (window.AudioContext || window.webkitAudioContext)();
  const comp = ctx.createDynamicsCompressor();
  comp.threshold.value = -14;
  comp.ratio.value = 6;
  master = ctx.createGain();
  master.gain.value = 0.6;
  master.connect(comp);
  comp.connect(ctx.destination);
  const len = ctx.sampleRate * 2;
  noiseBuf = ctx.createBuffer(1, len, ctx.sampleRate);
  const d = noiseBuf.getChannelData(0);
  for (let i = 0; i < len; i++) d[i] = Math.random() * 2 - 1;
  ambience();
}

function env(g, t0, peak, attack, decay) {
  g.gain.setValueAtTime(0.0001, t0);
  g.gain.exponentialRampToValueAtTime(Math.max(peak, 0.0002), t0 + attack);
  g.gain.exponentialRampToValueAtTime(0.0001, t0 + attack + decay);
}

function noise({ dur = 0.2, type = 'lowpass', freq = 1000, f2, q = 0.7, gain = 0.4, attack = 0.003, delay = 0, rate = 1 }) {
  if (!ctx || gain < 0.002) return;
  const t = ctx.currentTime + delay;
  const src = ctx.createBufferSource();
  src.buffer = noiseBuf;
  src.playbackRate.value = rate;
  const f = ctx.createBiquadFilter();
  f.type = type;
  f.frequency.setValueAtTime(freq, t);
  if (f2) f.frequency.exponentialRampToValueAtTime(f2, t + attack + dur);
  f.Q.value = q;
  const g = ctx.createGain();
  env(g, t, gain, attack, dur);
  src.connect(f).connect(g).connect(master);
  src.start(t, Math.random() * 1.5);
  src.stop(t + attack + dur + 0.05);
}

function tone({ f0, f1, dur = 0.2, type = 'sine', gain = 0.3, attack = 0.004, delay = 0, lp }) {
  if (!ctx || gain < 0.002) return;
  const t = ctx.currentTime + delay;
  const o = ctx.createOscillator();
  o.type = type;
  o.frequency.setValueAtTime(f0, t);
  if (f1) o.frequency.exponentialRampToValueAtTime(f1, t + attack + dur);
  const g = ctx.createGain();
  env(g, t, gain, attack, dur);
  let node = o;
  if (lp) {
    const f = ctx.createBiquadFilter();
    f.type = 'lowpass';
    f.frequency.value = lp;
    node = o.connect(f);
  }
  node.connect(g).connect(master);
  o.start(t);
  o.stop(t + attack + dur + 0.05);
}

function ambience() {
  // low forest wind bed
  const src = ctx.createBufferSource();
  src.buffer = noiseBuf;
  src.loop = true;
  const f = ctx.createBiquadFilter();
  f.type = 'lowpass';
  f.frequency.value = 320;
  const g = ctx.createGain();
  g.gain.value = 0.05;
  const lfo = ctx.createOscillator();
  lfo.frequency.value = 0.08;
  const lg = ctx.createGain();
  lg.gain.value = 0.03;
  lfo.connect(lg).connect(g.gain);
  src.connect(f).connect(g).connect(master);
  src.start();
  lfo.start();
}

export const sfx = {
  nock() {
    noise({ dur: 0.03, type: 'bandpass', freq: 3200, q: 3, gain: 0.12 });
    tone({ f0: 900, f1: 700, dur: 0.04, type: 'triangle', gain: 0.05, delay: 0.02 });
  },
  creak() {
    noise({ dur: 0.45, type: 'bandpass', freq: 260, f2: 520, q: 9, gain: 0.05, attack: 0.05 });
  },
  twang(p) {
    tone({ f0: 160 + 90 * p, f1: 70, dur: 0.22, type: 'triangle', gain: 0.22 + 0.2 * p });
    noise({ dur: 0.04, type: 'highpass', freq: 2600, gain: 0.14 });
    noise({ dur: 0.16 + 0.12 * p, type: 'bandpass', freq: 1400, f2: 500, q: 1.3, gain: 0.06 + 0.1 * p });
  },
  flesh(p = 1, v = 1) {
    noise({ dur: 0.16, type: 'lowpass', freq: 1100, f2: 180, gain: (0.35 + 0.3 * p) * v });
    tone({ f0: 120, f1: 40, dur: 0.14, gain: (0.3 + 0.3 * p) * v });
  },
  splat(v = 1) {
    noise({ dur: 0.5, type: 'bandpass', freq: 700, f2: 120, q: 0.9, gain: 0.7 * v });
    noise({ dur: 0.35, type: 'lowpass', freq: 420, gain: 0.55 * v, delay: 0.02 });
    tone({ f0: 80, f1: 28, dur: 0.32, gain: 0.55 * v });
    for (let i = 0; i < 4; i++) noise({ dur: 0.05, type: 'bandpass', freq: 1800 + Math.random() * 1500, q: 2, gain: 0.25 * v, delay: 0.03 + i * 0.045 });
  },
  wood(v = 1) {
    tone({ f0: 340, f1: 210, dur: 0.09, type: 'triangle', gain: 0.22 * v });
    noise({ dur: 0.07, type: 'bandpass', freq: 1900, q: 2.5, gain: 0.25 * v });
  },
  dirt(v = 1) {
    noise({ dur: 0.1, type: 'lowpass', freq: 800, gain: 0.25 * v });
  },
  clack(v = 1) {
    tone({ f0: 1400, f1: 900, dur: 0.05, type: 'square', gain: 0.08 * v });
  },
  hurt() {
    tone({ f0: 190, f1: 70, dur: 0.25, type: 'sawtooth', gain: 0.13, lp: 900 });
    noise({ dur: 0.18, type: 'lowpass', freq: 700, gain: 0.45 });
  },
  groan(v = 1) {
    if (!ctx || v < 0.03) return;
    const t = ctx.currentTime;
    const f0 = 60 + Math.random() * 40;
    const o = ctx.createOscillator();
    o.type = 'sawtooth';
    o.frequency.setValueAtTime(f0, t);
    o.frequency.linearRampToValueAtTime(f0 * 0.75, t + 1.2);
    const vib = ctx.createOscillator();
    vib.frequency.value = 5 + Math.random() * 3;
    const vg = ctx.createGain();
    vg.gain.value = 5;
    vib.connect(vg).connect(o.frequency);
    const f = ctx.createBiquadFilter();
    f.type = 'bandpass';
    f.frequency.value = 380 + Math.random() * 200;
    f.Q.value = 2.5;
    const g = ctx.createGain();
    env(g, t, 0.22 * v, 0.15, 1.1);
    o.connect(f).connect(g).connect(master);
    o.start(t);
    vib.start(t);
    o.stop(t + 1.4);
    vib.stop(t + 1.4);
  },
  bleat(v = 1) {
    tone({ f0: 720, f1: 430, dur: 0.28, type: 'triangle', gain: 0.1 * v, lp: 1600 });
  },
};

export function distVol(d, max = 45) {
  return Math.max(0, 1 - d / max);
}
