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
  rise(v = 1) {
    noise({ dur: 0.7, type: 'lowpass', freq: 500, f2: 160, gain: 0.35 * v, attack: 0.08 });
    noise({ dur: 0.2, type: 'bandpass', freq: 1200, q: 1.5, gain: 0.12 * v, delay: 0.25 });
  },
  aimLock() {
    tone({ f0: 1900, f1: 2100, dur: 0.05, type: 'sine', gain: 0.035 });
    noise({ dur: 0.03, type: 'highpass', freq: 5000, q: 1, gain: 0.04, delay: 0.01 });
  },
  pickup() {
    noise({ dur: 0.04, type: 'bandpass', freq: 2600, q: 4, gain: 0.08 });
    tone({ f0: 1250, f1: 1500, dur: 0.05, type: 'triangle', gain: 0.04, delay: 0.015 });
  },
  swing() {
    noise({ dur: 0.2, type: 'bandpass', freq: 700, f2: 2600, q: 1.6, gain: 0.16, attack: 0.07 });
  },
  chop() {
    noise({ dur: 0.12, type: 'lowpass', freq: 1600, f2: 260, gain: 0.5 });
    tone({ f0: 180, f1: 55, dur: 0.12, gain: 0.35 });
    noise({ dur: 0.05, type: 'bandpass', freq: 3800, q: 3, gain: 0.12 });
  },
  equip(id) {
    if (id === 'bow') tone({ f0: 300, f1: 220, dur: 0.12, type: 'triangle', gain: 0.06 });
    else {
      noise({ dur: 0.28, type: 'bandpass', freq: 4200, f2: 6500, q: 6, gain: 0.07, attack: 0.04 });
      tone({ f0: 2900, f1: 3100, dur: 0.18, type: 'sine', gain: 0.025, delay: 0.12 });
    }
  },
  pickupWeapon() {
    noise({ dur: 0.35, type: 'bandpass', freq: 3800, f2: 6200, q: 5, gain: 0.1, attack: 0.05 });
    tone({ f0: 520, dur: 0.12, type: 'triangle', gain: 0.12, delay: 0.05 });
    tone({ f0: 780, dur: 0.25, type: 'triangle', gain: 0.12, delay: 0.15 });
  },
  // ---- perks
  boom(v = 1) {
    noise({ dur: 1.4, type: 'lowpass', freq: 1400, f2: 90, gain: 0.95 * v, attack: 0.005 });
    tone({ f0: 70, f1: 24, dur: 0.9, gain: 0.9 * v });
    noise({ dur: 0.12, type: 'highpass', freq: 1800, gain: 0.35 * v });
    for (let i = 0; i < 7; i++) noise({ dur: 0.06, type: 'bandpass', freq: 600 + Math.random() * 2400, q: 2, gain: 0.2 * v, delay: 0.08 + i * 0.07 + Math.random() * 0.05 });
  },
  zap(v = 1) {
    for (let i = 0; i < 5; i++) noise({ dur: 0.03 + Math.random() * 0.04, type: 'bandpass', freq: 2500 + Math.random() * 4000, q: 4, gain: 0.22 * v, delay: i * 0.025 });
    tone({ f0: 1900, f1: 200, dur: 0.18, type: 'sawtooth', gain: 0.07 * v, lp: 5000 });
  },
  fuse(v = 1) {
    noise({ dur: 0.9, type: 'highpass', freq: 3500, gain: 0.07 * v, attack: 0.05 });
  },
  beep(v = 1) {
    tone({ f0: 1500, dur: 0.04, type: 'square', gain: 0.06 * v, lp: 3000 });
  },
  ignite(v = 1) {
    noise({ dur: 0.4, type: 'bandpass', freq: 500, f2: 1600, q: 0.8, gain: 0.3 * v, attack: 0.04 });
  },
  freeze(v = 1) {
    noise({ dur: 0.5, type: 'highpass', freq: 4000, f2: 8000, gain: 0.12 * v, attack: 0.02 });
    tone({ f0: 2400, f1: 3200, dur: 0.25, type: 'sine', gain: 0.04 * v });
  },
  shatter(v = 1) {
    for (let i = 0; i < 9; i++) tone({ f0: 2000 + Math.random() * 3500, dur: 0.05 + Math.random() * 0.1, type: 'triangle', gain: 0.07 * v, delay: Math.random() * 0.12 });
    noise({ dur: 0.25, type: 'highpass', freq: 3000, gain: 0.25 * v });
  },
  // ---- odditron
  lever() {
    noise({ dur: 0.25, type: 'bandpass', freq: 400, f2: 200, q: 2, gain: 0.25 });
    tone({ f0: 180, f1: 90, dur: 0.12, type: 'square', gain: 0.08, lp: 900, delay: 0.22 });
  },
  reelTick(k = 0) {
    tone({ f0: 900 + k * 300, dur: 0.025, type: 'square', gain: 0.035, lp: 2500 });
  },
  reelStop() {
    tone({ f0: 160, f1: 90, dur: 0.12, type: 'square', gain: 0.12, lp: 1200 });
    tone({ f0: 880, dur: 0.18, type: 'triangle', gain: 0.07, delay: 0.05 });
  },
  hatch() {
    noise({ dur: 0.35, type: 'bandpass', freq: 700, f2: 300, q: 1.5, gain: 0.18 });
    tone({ f0: 120, f1: 80, dur: 0.1, type: 'square', gain: 0.07, lp: 600, delay: 0.3 });
  },
  hum(dur = 2) {
    tone({ f0: 55, f1: 220, dur, type: 'sawtooth', gain: 0.12, attack: 0.3, lp: 900 });
    tone({ f0: 110, f1: 440, dur, type: 'square', gain: 0.03, attack: 0.5, lp: 1400 });
    for (let i = 0; i < dur * 8; i++) noise({ dur: 0.03, type: 'bandpass', freq: 3000 + Math.random() * 3000, q: 3, gain: 0.08 + 0.1 * (i / (dur * 8)), delay: Math.random() * dur });
  },
  machineBlast() {
    noise({ dur: 0.7, type: 'lowpass', freq: 2500, f2: 200, gain: 0.6 });
    tone({ f0: 1200, f1: 60, dur: 0.5, type: 'sawtooth', gain: 0.12, lp: 3000 });
    [523, 659, 784, 1047].forEach((f, i) => tone({ f0: f, dur: 0.5, type: 'triangle', gain: 0.07, delay: 0.25 + i * 0.07 }));
  },
  dryfire() {
    noise({ dur: 0.05, type: 'bandpass', freq: 1700, q: 3, gain: 0.1 });
    tone({ f0: 220, f1: 160, dur: 0.06, type: 'triangle', gain: 0.05 });
  },
  pant() {
    for (let i = 0; i < 3; i++) noise({ dur: 0.22, type: 'bandpass', freq: 900 + i * 60, q: 1.2, gain: 0.08, attack: 0.06, delay: i * 0.42 });
  },
  waveStart() {
    // low, ominous swell
    tone({ f0: 55, f1: 49, dur: 2.6, type: 'sawtooth', gain: 0.22, attack: 0.6, lp: 380 });
    tone({ f0: 82.4, f1: 73, dur: 2.4, type: 'sawtooth', gain: 0.12, attack: 0.8, lp: 300, delay: 0.15 });
    noise({ dur: 2.2, type: 'lowpass', freq: 240, gain: 0.25, attack: 0.9 });
  },
  waveEnd() {
    [392, 494, 587].forEach((f, i) => tone({ f0: f, dur: 0.9, type: 'triangle', gain: 0.1, attack: 0.02, delay: i * 0.14 }));
  },
  buy() {
    tone({ f0: 660, dur: 0.09, type: 'triangle', gain: 0.18 });
    tone({ f0: 990, dur: 0.18, type: 'triangle', gain: 0.18, delay: 0.08 });
  },
  deny() {
    tone({ f0: 150, f1: 110, dur: 0.22, type: 'square', gain: 0.08, lp: 700 });
  },
  crash() {
    noise({ dur: 0.9, type: 'lowpass', freq: 900, f2: 120, gain: 0.7, attack: 0.01 });
    tone({ f0: 70, f1: 30, dur: 0.6, gain: 0.6 });
    for (let i = 0; i < 6; i++) tone({ f0: 300 + Math.random() * 200, f1: 150, dur: 0.08, type: 'triangle', gain: 0.15, delay: 0.05 + i * 0.09 });
  },
  // ---- hallowmere
  /** The great bell: a long bronze toll heard across the valley (inharmonic partials, slow decay). */
  bellToll(v = 1) {
    const base = 98;
    [[1, 0.32, 6], [2.0, 0.2, 4.5], [2.4, 0.12, 3.5], [3.0, 0.1, 3], [4.2, 0.06, 2.2], [5.4, 0.04, 1.6]].forEach(([k, g, d]) => tone({ f0: base * k, dur: d, type: 'sine', gain: g * v, attack: 0.004 }));
    tone({ f0: base * 0.5, dur: 6.5, type: 'sine', gain: 0.18 * v, attack: 0.02 });
    noise({ dur: 0.08, type: 'bandpass', freq: 1800, q: 1.5, gain: 0.25 * v });
  },
  /** The bell with no clapper: a dead wooden knock on bronze. */
  bellKnock(v = 1) {
    tone({ f0: 210, f1: 180, dur: 0.35, type: 'triangle', gain: 0.18 * v, lp: 900 });
    noise({ dur: 0.1, type: 'lowpass', freq: 700, gain: 0.25 * v });
  },
  clang(v = 1) {
    [1, 2.7, 4.1].forEach((k, i) => tone({ f0: 620 * k, dur: 0.4 - i * 0.1, type: 'triangle', gain: 0.1 * v }));
    noise({ dur: 0.05, type: 'highpass', freq: 2500, gain: 0.25 * v });
  },
  chainSnap(v = 1) {
    for (let i = 0; i < 6; i++) tone({ f0: 1400 + Math.random() * 1600, dur: 0.06, type: 'square', gain: 0.05 * v, lp: 5000, delay: i * 0.03 });
    noise({ dur: 0.18, type: 'highpass', freq: 2200, gain: 0.3 * v });
  },
  crankTick(v = 1) {
    tone({ f0: 300 + Math.random() * 60, dur: 0.04, type: 'square', gain: 0.05 * v, lp: 1500 });
    noise({ dur: 0.05, type: 'bandpass', freq: 900, q: 2, gain: 0.08 * v });
  },
  /** Water let loose into the millrace. */
  waterRoar(v = 1) {
    noise({ dur: 3.5, type: 'lowpass', freq: 500, f2: 1400, gain: 0.5 * v, attack: 0.4 });
    noise({ dur: 4, type: 'bandpass', freq: 2200, q: 0.6, gain: 0.15 * v, attack: 0.8 });
  },
  /** Wood under strain: a slow creaking groan. */
  wheelGroan(v = 1) {
    tone({ f0: 70, f1: 55, dur: 1.4, type: 'sawtooth', gain: 0.12 * v, attack: 0.3, lp: 400 });
    noise({ dur: 1.2, type: 'bandpass', freq: 320, f2: 240, q: 3, gain: 0.12 * v, attack: 0.3 });
  },
  /** The wheel catching and the gears grinding into life. */
  wheelStart(v = 1) {
    tone({ f0: 45, f1: 90, dur: 2.5, type: 'sawtooth', gain: 0.18 * v, attack: 0.5, lp: 500 });
    for (let i = 0; i < 14; i++) noise({ dur: 0.12, type: 'bandpass', freq: 400 + Math.random() * 600, q: 2, gain: 0.12 * v, delay: 0.3 + i * 0.16 });
  },
  grind(v = 1) {
    noise({ dur: 0.5, type: 'bandpass', freq: 260, q: 2.5, gain: 0.07 * v, attack: 0.1 });
  },
  bones(v = 1) {
    for (let i = 0; i < 22; i++) tone({ f0: 500 + Math.random() * 900, dur: 0.05, type: 'triangle', gain: 0.08 * v, delay: Math.random() * 1.1 });
    noise({ dur: 1.2, type: 'lowpass', freq: 900, f2: 200, gain: 0.35 * v, attack: 0.02 });
  },
  /** A low choir-like swell (the Reliquary waking). */
  /** Her voice: breath through a narrow throat, a shimmer under it. */
  whisper(dur = 3, v = 1) {
    for (let i = 0; i < Math.max(2, Math.round(dur * 2.2)); i++)
      noise({ dur: 0.25 + Math.random() * 0.35, type: 'bandpass', freq: 1400 + Math.random() * 1800, f2: 900 + Math.random() * 900, q: 3, gain: 0.05 * v, attack: 0.08, delay: i * 0.42 + Math.random() * 0.15, rate: 0.8 });
    [523, 659, 784].forEach((f, i) => tone({ f0: f, f1: f * 0.985, dur: dur * 0.8, type: 'sine', gain: 0.018 * v, attack: dur * 0.3, delay: i * 0.2 }));
    noise({ dur: dur * 0.8, type: 'lowpass', freq: 300, q: 0.5, gain: 0.04 * v, attack: dur * 0.25 });
  },
  choir(dur = 4, v = 1) {
    [220, 277, 330, 440].forEach((f, i) => tone({ f0: f, f1: f * 1.003, dur, type: 'triangle', gain: 0.05 * v, attack: dur * 0.4, lp: 1200, delay: i * 0.12 }));
    tone({ f0: 110, dur, type: 'sine', gain: 0.1 * v, attack: dur * 0.3 });
  },
};

export function distVol(d, max = 45) {
  return Math.max(0, 1 - d / max);
}
