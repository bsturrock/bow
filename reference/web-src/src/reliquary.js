import * as THREE from 'three';
import { mat } from './rig.js';
import { bowModel } from './characters.js';
import { PERKS, perkColors } from './perks.js';
import { MAX_INFUSIONS } from './upgrades.js';
import { Odditron } from './machine.js';
import { sfx } from './audio.js';
import { rand } from './util.js';

// The Reliquary: Hallowmere's Odditron. A seamless slate-dark lozenge (the Heart of the Lantern) in
// an oak cradle the Brothers built round it, pinned by the jailers' iron spikes and chains. It sleeps
// until the quest wakes it; then it works like the Odditron (same costs, limits and boons) with its
// own look: alms box, the bow laid on the altar, glyph visions, petals that open, the bell tolling.

const OAK = '#4a3522', IRON = '#2b2a2a', BRASS = '#a88a48', COPPER = '#b0643a', SLATE = '#2c363c', STONE = '#6a665d';
const WAX = '#8a1c1c', COLD = '#bff6ff', DARK_GLYPH = '#2e281c';
const CORE_Y = 1.24; // resting in the cradle; awake it floats 10 cm higher
const H = 0.8; // half the core's height
const PETALS = 4;
// process timeline (s): bow onto the altar, petals open and it rises, the charge, the bang, home again
const RT = { fly: 0.45, lay: 0.65, rise: 1.2, charge: 2.3, home: 2.9, present: 3.2 };
const WAKE_T = 3.5;
const _v = new THREE.Vector3();
const _w = new THREE.Vector3();
const _c = new THREE.Color();

function part(parent, geo, color, x, y, z, rot, material) {
  const m = new THREE.Mesh(geo, material || mat(color));
  m.position.set(x, y, z);
  if (rot) m.rotation.set(...rot);
  m.castShadow = m.receiveShadow = true;
  parent.add(m);
  return m;
}
const B = (w, h, d) => new THREE.BoxGeometry(w, h, d);
const CY = (rt, rb, h, s = 8) => new THREE.CylinderGeometry(rt, rb, h, s);
const ease = (k) => (k <= 0 ? 0 : k >= 1 ? 1 : k * k * (3 - 2 * k));
const span = (t, a, b) => Math.min(1, Math.max(0, (t - a) / (b - a)));

/** Deterministic little sigil per boon: a ring, a star polygon and some ticks. */
function sigil(c, id, cx, cy, r, color, alpha = 1) {
  let h = 7;
  for (const ch of id) h = (h * 31 + ch.charCodeAt(0)) >>> 0;
  const n = 3 + (h % 4), step = 1 + ((h >> 3) % (n - 1 || 1));
  c.save();
  c.globalAlpha = alpha;
  c.strokeStyle = color;
  c.lineWidth = 3;
  c.shadowColor = color;
  c.shadowBlur = 10;
  c.beginPath();
  c.arc(cx, cy, r, 0, Math.PI * 2);
  c.stroke();
  c.beginPath();
  for (let i = 0; i <= n; i++) {
    const a = ((i * step) % n) / n * Math.PI * 2 + (h % 10) * 0.1;
    const px = cx + Math.sin(a) * r * 0.72, py = cy - Math.cos(a) * r * 0.72;
    i ? c.lineTo(px, py) : c.moveTo(px, py);
  }
  c.stroke();
  for (let i = 0; i < 3; i++) {
    const a = ((h >> (i * 4)) % 16) / 16 * Math.PI * 2;
    c.beginPath();
    c.moveTo(cx + Math.sin(a) * r, cy - Math.cos(a) * r);
    c.lineTo(cx + Math.sin(a) * (r + 8), cy - Math.cos(a) * (r + 8));
    c.stroke();
  }
  c.restore();
}

export class Reliquary extends Odditron {
  constructor(map, x, z, rot) {
    super(map, x, z, rot);
    this.state = 'dormant';
    this.awakeK = 0; // 0 asleep .. 1 fully awake (glow, float, star-script)
    this.flickerT = 0;
    this.open = 0; // petals: 0 shut .. 1 open
    this.vision = 0; // glyph plane opacity
  }

  get name() { return 'The Reliquary'; }
  get uiClass() { return 'relic'; }
  get idleColor() { return COLD; }
  get flashAt() { return [0, 1.5, 0.55]; }
  get words() {
    return {
      rolling: (n) => `VISIONS… · BOON ${n}/${MAX_INFUSIONS}`,
      pick2: 'CHOOSE A BOON  ·  1 / 2  or click',
      pick1: 'ONE BOON REMAINS  ·  1  or click',
      infusing: (boon) => `THE HEART GIVES ${boon}…`,
      take: 'take up your bow',
      spent: `THE RELIQUARY · <b>this bow can bear no more</b> (${MAX_INFUSIONS}/${MAX_INFUSIONS})`,
      out: 'THE RELIQUARY · <b>has no boons left to give</b>',
      offer: (n, cost, poor) => `<kbd>E</kbd> THE RELIQUARY · alms for a boon, ×2 damage &amp; quiver (${n}/${MAX_INFUSIONS}) <b class="${poor ? 'poor' : ''}">${cost}</b>`,
    };
  }

  // ------------------------------------------------------------ model (front faces local +z)
  build(scene, world) {
    const g = (this.group = new THREE.Group());
    g.position.set(this.x, 0, this.z);
    g.rotation.y = this.rot;
    scene.add(g);
    const body = (this.body = new THREE.Group());
    g.add(body);
    // stone steps
    part(g, B(2.2, 0.18, 1.6), '#5e5a52', 0, 0.09, -0.15);
    part(g, B(1.8, 0.16, 1.2), STONE, 0, 0.26, -0.15);
    // the Brothers' oak cradle: a waist-high iron-banded frame round the core's foot (kept low so the
    // top-down camera sees the core), with a thin brass cage rising to the upper ring
    for (const s of [-1, 1]) {
      for (const dz of [-0.62, 0.32]) {
        const post = part(body, B(0.14, 1.0, 0.14), OAK, s * 0.74, 0.84, dz);
        part(post, B(0.17, 0.06, 0.17), IRON, 0, 0.3, 0);
        part(post, new THREE.SphereGeometry(0.08, 6, 4), BRASS, 0, 0.54, 0);
      }
      part(body, B(0.12, 0.1, 1.08), OAK, s * 0.74, 1.24, -0.15);
      part(body, B(1.6, 0.1, 0.12), OAK, 0, 1.24, -0.15 + s * 0.47);
      part(body, B(1.62, 0.04, 0.15), IRON, 0, 1.3, -0.15 + s * 0.47);
    }
    for (let i = 0; i < 4; i++) {
      const a = ((i + 0.5) / 4) * Math.PI * 2;
      part(body, CY(0.018, 0.018, 1.2, 4), BRASS, Math.sin(a) * 0.68, 1.32, -0.15 + Math.cos(a) * 0.68).castShadow = false;
    }
    // a cold glow pooled on the step under the core once it's awake
    this.pool = part(g, new THREE.CircleGeometry(0.85, 20), null, 0, 0.35, -0.15, [-Math.PI / 2, 0, 0],
      new THREE.MeshBasicMaterial({ color: COLD, transparent: true, opacity: 0, blending: THREE.AdditiveBlending, depthWrite: false }));
    this.pool.castShadow = false;
    // brass rings stamped with copied star-script: the glyph marks are the "bulbs" that chase
    this.bulbs = [];
    for (const y of [0.72, 1.92]) {
      part(body, new THREE.TorusGeometry(0.66, 0.028, 4, 20), BRASS, 0, y, -0.15, [Math.PI / 2, 0, 0]);
      for (let i = 0; i < 12; i++) {
        const a = (i / 12) * Math.PI * 2;
        const m = part(body, B(0.07, 0.06, 0.02), null, Math.sin(a) * 0.69, y, -0.15 + Math.cos(a) * 0.69, [0, a, 0], new THREE.MeshBasicMaterial({ color: DARK_GLYPH }));
        m.castShadow = false;
        this.bulbs.push(m);
      }
    }
    // hand-wound copper coils on the front corners of the step, and the Brothers' line coming up
    this.coilTops = [];
    for (const s of [-1, 1]) {
      const c = new THREE.Group();
      c.position.set(s * 0.66, 0.34, 0.28);
      body.add(c);
      part(c, CY(0.09, 0.09, 0.44), '#5a3a22', 0, 0.22, 0);
      for (let i = 0; i < 5; i++) part(c, new THREE.TorusGeometry(0.11, 0.022, 4, 10), COPPER, 0, 0.05 + i * 0.085, 0, [Math.PI / 2, 0, 0]);
      part(c, new THREE.SphereGeometry(0.06, 6, 4), BRASS, 0, 0.5, 0);
      this.coilTops.push(new THREE.Vector3(s * 0.66, 0.84, 0.28));
    }
    part(g, B(0.1, 0.02, 1.0), COPPER, 0, 0.02, -1.45);
    part(g, B(0.1, 0.36, 0.02), COPPER, 0, 0.2, -0.96);
    // the core: four slate petals round a cold inner lining (the seams are the gaps between petals)
    const core = (this.core = new THREE.Group());
    core.position.set(0, CORE_Y, -0.15);
    body.add(core);
    const prof = [[0.001, -H], [0.3, -0.5], [0.46, 0], [0.3, 0.5], [0.001, H]].map(([r, y]) => new THREE.Vector2(r, y));
    this.seamMat = new THREE.MeshBasicMaterial({ color: '#0a1214' });
    part(core, new THREE.LatheGeometry(prof.map((p) => new THREE.Vector2(p.x * 0.93, p.y * 0.97)), PETALS * 2), null, 0, 0, 0, null, this.seamMat).castShadow = false;
    const petalMat = new THREE.MeshLambertMaterial({ color: SLATE, flatShading: true, side: THREE.DoubleSide });
    const gap = 0.2;
    this.petals = [];
    for (let i = 0; i < PETALS; i++) {
      const pivot = new THREE.Group();
      pivot.position.y = -H;
      pivot.rotation.y = (i / PETALS) * Math.PI * 2;
      core.add(pivot);
      const hinge = new THREE.Group();
      pivot.add(hinge);
      const geo = new THREE.LatheGeometry(prof, 2, -Math.PI / PETALS + gap / 2, (Math.PI * 2) / PETALS - gap);
      geo.translate(0, H, 0);
      part(hinge, geo, null, 0, 0, 0, null, petalMat);
      // a jailers' wax seal with a ribbon on each petal
      const seal = new THREE.Group();
      seal.position.set(0, H + 0.25, 0.4);
      seal.rotation.x = -0.3;
      part(seal, CY(0.07, 0.07, 0.03, 8), WAX, 0, 0, 0, [Math.PI / 2, 0, 0]);
      part(seal, B(0.04, 0.22, 0.01), '#d8cfae', 0.02, -0.13, 0.01, [0, 0, 0.15]);
      hinge.add(seal);
      this.petals.push({ hinge, seal });
    }
    // the light inside
    this.heart = part(core, new THREE.IcosahedronGeometry(0.2, 0), null, 0, 0, 0, null,
      new THREE.MeshBasicMaterial({ color: COLD, transparent: true, opacity: 0, blending: THREE.AdditiveBlending, depthWrite: false }));
    this.heart.castShadow = false;
    // the jailers: iron spikes driven into the seams, chains from the core to rings in the floor
    this.spikes = [];
    for (let i = 0; i < PETALS; i++) {
      const a = ((i + 0.5) / PETALS) * Math.PI * 2;
      for (const y of [-0.28, 0.3]) {
        const r = 0.37;
        const sp = new THREE.Group();
        const home = new THREE.Vector3(Math.sin(a) * (r + 0.28), CORE_Y + y, -0.15 + Math.cos(a) * (r + 0.28));
        sp.position.copy(home);
        sp.lookAt(_v.set(0, CORE_Y + y, -0.15)); // +z points into the core
        part(sp, new THREE.ConeGeometry(0.045, 0.6, 5), IRON, 0, 0, 0, [Math.PI / 2, 0, 0]);
        part(sp, CY(0.07, 0.07, 0.05, 6), IRON, 0, 0, -0.3, [Math.PI / 2, 0, 0]);
        body.add(sp);
        this.spikes.push({ g: sp, home, quat: sp.quaternion.clone(), dir: new THREE.Vector3(Math.sin(a), 0, Math.cos(a)), vel: new THREE.Vector3(), spin: new THREE.Vector3(), rest: false });
      }
    }
    this.chains = [];
    for (let i = 0; i < 4; i++) {
      const a = ((i + 0.5) / 4) * Math.PI * 2 + Math.PI / 4;
      const fx = Math.sin(a) * 1.05, fz = -0.15 + Math.cos(a) * 1.05;
      part(g, new THREE.TorusGeometry(0.07, 0.018, 4, 8), IRON, fx, 0.02, fz, [Math.PI / 2, 0, 0]);
      const pivot = new THREE.Group();
      pivot.position.set(fx, 0.03, fz);
      pivot.rotation.y = Math.atan2(-fx, -0.15 - fz);
      body.add(pivot);
      const arm = new THREE.Group();
      pivot.add(arm);
      const len = Math.hypot(1.05 - 0.36, CORE_Y - 0.03);
      const n = 9;
      for (let k = 0; k < n; k++) {
        part(arm, new THREE.TorusGeometry(0.05, 0.014, 4, 6), IRON, 0, 0, ((k + 0.5) / n) * len, [0, k % 2 ? Math.PI / 2 : 0, Math.PI / 2]).castShadow = false;
      }
      const elev = Math.atan2(CORE_Y - 0.03, 1.05 - 0.36);
      arm.rotation.x = -elev;
      this.chains.push({ arm, elev, rest: 0.05 + i * 0.02, t: 0 });
    }
    // alms box on a stone post, and a lectern with a chained book, either side of the altar
    part(g, B(0.3, 0.8, 0.3), STONE, 1.5, 0.4, 1.0);
    part(g, B(0.38, 0.26, 0.3), '#8a6a3a', 1.5, 0.93, 1.0);
    part(g, B(0.2, 0.02, 0.04), '#0a0a0a', 1.5, 1.065, 1.0);
    const lec = new THREE.Group();
    lec.position.set(-1.5, 0, 1.0);
    g.add(lec);
    part(lec, B(0.12, 1.0, 0.12), OAK, 0, 0.5, 0);
    part(lec, B(0.5, 0.05, 0.38), OAK, 0, 1.05, 0, [0.4, 0, 0]);
    part(lec, B(0.42, 0.06, 0.3), '#4a2418', 0, 1.1, 0.02, [0.4, 0, 0]);
    part(lec, B(0.38, 0.07, 0.27), '#d8cfae', 0, 1.12, 0.02, [0.4, 0, 0]);
    for (let k = 0; k < 4; k++) part(lec, new THREE.TorusGeometry(0.03, 0.008, 4, 6), IRON, 0.2, 1.0 - k * 0.06, 0.05, [0, k % 2 ? Math.PI / 2 : 0, 0]);
    // glyph visions hang in the air over the core
    this.reelCanvas = document.createElement('canvas');
    this.reelCanvas.width = 256;
    this.reelCanvas.height = 128;
    this.reelTex = new THREE.CanvasTexture(this.reelCanvas);
    this.reelTex.colorSpace = THREE.SRGBColorSpace;
    // (a sprite, so it always faces the top-down camera)
    this.screen = new THREE.Sprite(new THREE.SpriteMaterial({ map: this.reelTex, transparent: true, opacity: 0, blending: THREE.AdditiveBlending, depthWrite: false, depthTest: false, fog: false }));
    this.screen.position.set(0, 2.45, -0.15);
    this.screen.scale.set(1.7, 0.85, 1);
    this.screen.renderOrder = 5;
    body.add(this.screen);
    // the altar top glows under a finished bow
    this.trayGlow = part(g, new THREE.PlaneGeometry(2.0, 0.5), null, 0, 1.14, 0.9, [-Math.PI / 2, 0, 0],
      new THREE.MeshBasicMaterial({ color: COLD, transparent: true, opacity: 0, blending: THREE.AdditiveBlending, depthWrite: false }));
    this.trayGlow.castShadow = false;
    // a ring of light rolls across the floor on every infusion
    this.pulseMat = new THREE.MeshBasicMaterial({ color: COLD, transparent: true, opacity: 0, blending: THREE.AdditiveBlending, depthWrite: false, side: THREE.DoubleSide });
    this.pulse = part(g, new THREE.RingGeometry(0.9, 1, 40), null, 0, 0.05, -0.15, [-Math.PI / 2, 0, 0], this.pulseMat);
    this.pulse.castShadow = false;
    this.pulse.visible = false;
    // the chancel's light, cold, waking with the core
    this.light = this.map.hm?.altarLight || new THREE.PointLight(COLD, 0, 14, 1.2);
    if (!this.light.parent) {
      this.light.position.set(0, 3, 0);
      g.add(this.light);
    }
    this.light.intensity = 0;
    // bits the Odditron flow pokes that this machine doesn't have
    this.needles = [];
    this.tubes = [];
    this.lever = new THREE.Group();
    this.door = new THREE.Group();
    this.tray = new THREE.Group();
    this.bowModel = bowModel('slung');
    this.bowModel.group.visible = false;
    scene.add(this.bowModel.group);
    // solid cradle (the altar has its own collider in front)
    const xs = [], zs = [];
    for (const lx of [-1.0, 1.0]) for (const lz of [-0.95, 0.5]) {
      this.local(lx, 0, lz, _v);
      xs.push(_v.x);
      zs.push(_v.z);
    }
    world.box(Math.min(...xs), Math.max(...xs), Math.min(...zs), Math.max(...zs), 2.8, 'building');
    for (const lx of [-1.5, 1.5]) {
      this.local(lx, 0, 1.0, _v);
      world.circle(_v.x, _v.z, 0.25, 1.1, 'prop');
    }
    this.drawReels([null, null], [0, 0]);
  }

  local(x, y, z, out = new THREE.Vector3()) {
    this.group.updateMatrixWorld();
    return this.group.localToWorld(out.set(x, y, z));
  }

  // ------------------------------------------------------------ sleeping / waking
  prompt() {
    if (this.state === 'dormant') return 'THE RELIQUARY · <b>cold and silent</b>';
    if (this.state === 'waking') return null;
    return super.prompt();
  }

  use() {
    if (this.state === 'dormant') return this.game.denyPrompt(); // nothing happens, nothing is taken
    if (this.state === 'waking') return;
    return super.use();
  }

  pullSound() {
    sfx.clang(0.5); // coins into the bronze box
  }

  /** The bell was rung without power: the seams flicker for a second, then go dark. */
  flicker() {
    if (this.state === 'dormant') this.flickerT = 1;
  }

  /** The quest is done: spikes fly out, chains drop, the core lifts and turns, the script lights up. */
  wake() {
    if (this.state !== 'dormant') return;
    this.state = 'waking';
    this.t = 0;
    sfx.chainSnap(1.2);
    sfx.clang(1);
    for (const s of this.spikes) {
      s.vel.copy(s.dir).multiplyScalar(rand(2.2, 3.4)).setY(rand(2, 3.5));
      s.spin.set(rand(-9, 9), rand(-9, 9), rand(-9, 9));
    }
    for (const p of this.petals) {
      this.game.fx.burst(p.seal.getWorldPosition(_v), 10, { speed: 2, up: 1.5, colors: [new THREE.Color(WAX), new THREE.Color('#d8cfae')], size: [0.03, 0.06], life: [0.4, 0.9], grav: 9 });
      p.seal.visible = false;
    }
    this.game.fx.flash(this.local(0, CORE_Y, 0.2), COLD, 18, 0.6);
  }

  isAwake() {
    return this.state !== 'dormant' && this.state !== 'waking';
  }

  // ------------------------------------------------------------ per frame
  update(dt) {
    if (this.state === 'dormant') {
      this.idleT += dt;
      this.flickerT = Math.max(0, this.flickerT - dt);
      const on = this.flickerT > 0 && Math.random() < 0.45;
      this.seamMat.color.set(on ? COLD : '#0a1214');
      this.light.intensity = on ? 2.5 : 0;
      return;
    }
    if (this.state === 'waking') return this.updateWaking(dt);
    super.update(dt);
    this.updatePulse(dt);
  }

  updateWaking(dt) {
    const g = this.game;
    this.t += dt;
    this.idleT += dt;
    const t = this.t;
    // the spikes fly out and clatter down on the steps and floor
    for (const s of this.spikes) {
      if (s.rest) continue;
      s.vel.y -= 14 * dt;
      s.g.position.addScaledVector(s.vel, dt);
      s.g.rotation.x += s.spin.x * dt;
      s.g.rotation.y += s.spin.y * dt;
      const floor = Math.hypot(s.g.position.x, s.g.position.z + 0.15) < 0.95 ? 0.36 : 0.04;
      if (s.g.position.y <= floor) {
        s.g.position.y = floor;
        s.g.rotation.set(Math.PI / 2, rand(0, 6), 0);
        s.rest = true;
        sfx.clang(0.25);
      }
    }
    // the chains go slack and drop to the floor, with a bounce
    for (const c of this.chains) {
      const k = span(t, 0.3 + c.rest, 1.1 + c.rest);
      const drop = 1 - k * k;
      c.arm.rotation.x = -(c.elev * drop + Math.abs(Math.sin(k * 9)) * 0.08 * (1 - k)) - 0.02;
    }
    if (t - dt < 1.1 && t >= 1.1) g.shake(0.15);
    // the core lifts, starts to turn, and the seams and star-script come up
    const lift = ease(span(t, 1.0, 2.6));
    this.awakeK = ease(span(t, 0.6, WAKE_T));
    this.core.position.y = CORE_Y + 0.1 * lift;
    this.core.rotation.y += dt * 0.35 * lift;
    this.seamMat.color.set(_c.set('#0a1214').lerp(new THREE.Color(COLD), Math.min(1, t / 0.4) * (0.6 + 0.4 * Math.random())));
    this.heart.material.opacity = 0.25 * this.awakeK;
    this.pool.material.opacity = 0.28 * this.awakeK;
    this.light.color.set(COLD);
    this.light.intensity = 6 * this.awakeK + (t < 0.6 ? rand(0, 8) : 0);
    const lit = Math.floor(span(t, 1.5, 3.0) * this.bulbs.length);
    this.bulbs.forEach((b, i) => b.material.color.set(i < lit ? '#ffe9b0' : DARK_GLYPH));
    if (Math.random() < dt * 10 * (1 - lift)) g.effects.bolt(this.local(rand(-0.3, 0.3), CORE_Y + rand(-0.5, 0.5), -0.15), this.local(rand(-1.2, 1.2), 0.05, rand(-1.0, 0.8)), 0.08, false);
    if (t >= WAKE_T) {
      for (const s of this.spikes) s.rest = true;
      this.state = 'idle';
      this.t = 0;
    }
  }

  ambient(dt, busy) {
    const k = this.awakeK = Math.min(1, this.awakeK + dt);
    // floats, turns, breathes
    this.core.position.y = CORE_Y + 0.1 + Math.sin(this.idleT * 1.3) * 0.025 + (busy ? rand(-0.01, 0.01) : 0);
    this.core.rotation.y += dt * (busy ? 1.4 : 0.35);
    const breathe = 0.75 + 0.25 * Math.sin(this.idleT * 1.7);
    if (this.state !== 'process') this.seamMat.color.set(_c.set(COLD).multiplyScalar(breathe * k));
    this.heart.material.opacity = Math.max(this.heart.material.opacity * Math.exp(-dt * 2), 0.25 * k);
    if (this.state !== 'process') this.pool.material.color.set(this.state === 'ready' ? this.colorNow : COLD);
    this.pool.material.opacity = (busy ? 0.5 + Math.random() * 0.3 : 0.28 * breathe) * k;
    // petals follow this.open; the visions plane follows this.vision
    for (const p of this.petals) p.hinge.rotation.x += (this.open * 0.75 - p.hinge.rotation.x) * (1 - Math.exp(-dt * 10));
    const want = this.state === 'roll' || this.state === 'choose' ? 1 : this.state === 'idle' ? 0.25 : 0;
    this.vision += (want - this.vision) * (1 - Math.exp(-dt * 5));
    this.screen.material.opacity = this.vision;
  }

  idleLife(dt) {
    this.chase(dt, '#ffe9b0', 0.6);
    this.light.color.set(COLD);
    this.light.intensity = 5 + Math.sin(this.idleT * 2) * 0.8;
    this.heart.material.color.set(COLD);
    this.open = 0;
    if (Math.random() < dt * 0.3) this.drawReels([null, null], [0, 0], true);
  }

  updateProcess(dt) {
    const g = this.game, t = this.t, col = this.colorNow;
    const bm = this.bowModel.group;
    const altar = this.local(0, 1.2, 0.9, _w);
    // 1) the hunter lays the bow on the altar
    if (t < RT.fly) {
      const k = t / RT.fly, e = ease(k);
      bm.position.lerpVectors(this.flyFrom, altar, e);
      bm.position.y += Math.sin(Math.PI * k) * 0.5;
      bm.rotation.set(0.35 * e, this.rot + e * Math.PI * 0.5, (Math.PI / 2) * e);
      bm.scale.setScalar(1);
    } else if (t < RT.lay) {
      bm.position.copy(altar);
      bm.rotation.set(0.35, this.rot + Math.PI * 0.5, Math.PI / 2);
    }
    if (t >= RT.fly && t - dt < RT.fly) sfx.clang(0.2);
    // 2) the petals open and the bow rises into the light
    const heartAt = this.local(0, this.core.position.y, -0.15, _v);
    if (t >= RT.lay && t < RT.charge) {
      if (t - dt < RT.lay) sfx.grind(0.8);
      this.open = 1;
      const e = ease(span(t, RT.lay, RT.rise));
      bm.position.lerpVectors(altar, heartAt, e);
      bm.rotation.set(0.35 + e * 1.2, this.rot + Math.PI * 0.5 + t * 2 * e, Math.PI / 2);
      bm.scale.setScalar(1 - 0.35 * e);
      this.heart.material.color.set(col);
      this.pool.material.color.set(col);
      this.heart.material.opacity = 0.4 + 0.5 * e;
      this.heart.scale.setScalar(1 + e * 0.6 + rand(0, 0.15) * e);
    }
    // 3) the charge: the bell tolls by itself, candles gutter, the coils arc, the core shakes
    if (t >= RT.rise && t < RT.charge) {
      const k = span(t, RT.rise, RT.charge);
      if (t - dt < RT.rise) {
        sfx.bellToll(0.8);
        sfx.choir(RT.charge - RT.rise + 1, 0.7);
        const bell = this.map.hm?.bell;
        if (bell) bell.swing = 1;
        this.startPulse(col);
      }
      this.chase(dt, col, 8 + 20 * k);
      this.seamMat.color.set(col).multiplyScalar(0.5 + 0.5 * Math.random());
      this.light.color.set(col);
      this.light.intensity = 4 + rand(0, 10) * k;
      this.body.position.set(rand(-1, 1) * 0.015 * k, 0, rand(-1, 1) * 0.015 * k);
      for (const c of this.map.hm?.candles || []) c.visible = Math.random() < 0.7;
      if (Math.random() < dt * (5 + 14 * k)) {
        const from = this.local(...this.coilTops[Math.random() < 0.5 ? 0 : 1].toArray(), new THREE.Vector3());
        g.effects.bolt(from, heartAt.clone());
        sfx.zap(0.35);
      }
      if (Math.random() < dt * 6 * k) {
        const a = rand(0, Math.PI * 2), r = rand(1.4, 3.2);
        const to = this.local(Math.sin(a) * r, 0.05, -0.15 + Math.cos(a) * r, new THREE.Vector3());
        g.effects.bolt(heartAt.clone(), to);
        g.fx.burst(to, 6, { speed: 2.5, up: 2, colors: [new THREE.Color(col), new THREE.Color('#ffffff')], size: [0.03, 0.06], life: [0.2, 0.4], grav: 8 });
      }
    }
    // 4) the bang: the boon takes hold
    if (t >= RT.charge && t - dt < RT.charge) {
      this.body.position.set(0, 0, 0);
      for (const c of this.map.hm?.candles || []) c.visible = true;
      g.fx.flash(heartAt, col, 40, 0.7);
      g.fx.burst(heartAt, 90, { speed: 6, up: 3, colors: [new THREE.Color(col), new THREE.Color('#ffffff'), new THREE.Color(COLD)], size: [0.03, 0.08], life: [0.4, 1], grav: 4, drag: 1.4 });
      g.shake(0.45);
      sfx.bellToll(1.2);
      sfx.machineBlast();
      this.startPulse(col);
      this.infuse();
    }
    // 5) the petals close and the bow settles back on the altar, glowing
    if (t >= RT.charge) {
      this.open = 0;
      const e = ease(span(t, RT.charge, RT.home));
      bm.position.lerpVectors(heartAt, altar, e);
      bm.position.y += Math.sin(Math.PI * e) * 0.25;
      bm.rotation.set(1.55 - 1.2 * e, this.rot + Math.PI * 0.5, Math.PI / 2);
      bm.scale.setScalar(0.65 + 0.35 * e);
      this.heart.scale.setScalar(1);
      this.trayGlow.material.color.set(col);
      this.trayGlow.material.opacity = 0.7 * e;
      this.chase(dt, col, 6);
      this.light.intensity = 6;
      this.sparkle();
    }
    this.ui.bar.style.width = `${Math.min(100, (t / RT.present) * 100)}%`;
    if (t >= RT.present) this.presented();
  }

  readyLife(dt) {
    const b = this.bowModel.group;
    b.rotation.set(0.35, this.rot + Math.PI * 0.5 + Math.sin(this.t * 1.2) * 0.15, Math.PI / 2);
    b.position.copy(this.local(0, 1.24 + Math.sin(this.t * 2.2) * 0.04, 0.9, _v));
    b.scale.setScalar(1);
    this.trayGlow.material.opacity = 0.45 + 0.25 * Math.sin(this.t * 4);
    this.seamMat.color.set(this.colorNow).multiplyScalar(0.6);
    this.chase(dt, this.colorNow, 4);
    this.sparkle();
  }

  closeLife(dt) {
    this.trayGlow.material.opacity *= Math.exp(-dt * 6);
    this.open = 0;
  }

  abort() {
    this.state = 'idle';
    this.open = 0;
    this.bowModel.group.visible = false;
    this.body.position.set(0, 0, 0);
    this.heart.scale.setScalar(1);
    this.trayGlow.material.opacity = 0;
    for (const c of this.map.hm?.candles || []) c.visible = true;
    this.setUi('');
  }

  startPulse(col) {
    this.pulse.visible = true;
    this.pulseT = 0;
    this.pulseMat.color.set(col);
  }

  updatePulse(dt) {
    if (!this.pulse.visible) return;
    this.pulseT += dt;
    const k = this.pulseT / 1.1;
    if (k >= 1) return void (this.pulse.visible = false);
    this.pulse.scale.setScalar(1 + k * 9);
    this.pulseMat.opacity = 0.8 * (1 - k);
  }

  // the glyph visions: flickering scrawl while they turn, a settled sigil and its name once landed
  drawReels(ids, offs, dim = false) {
    const c = this.reelCanvas.getContext('2d');
    c.clearRect(0, 0, 256, 128);
    c.fillStyle = '#000';
    c.fillRect(0, 0, 256, 128);
    for (let r = 0; r < 2; r++) {
      const cx = 64 + r * 128, id = ids[r];
      if (!id || dim) {
        if (dim) sigil(c, Object.keys(PERKS)[(Math.random() * 6) | 0], cx, 52, 30, '#7fb8c8', 0.5);
        continue;
      }
      const P = PERKS[id];
      const spinning = offs[r] > 0;
      sigil(c, id, cx + (spinning ? rand(-3, 3) : 0), 52, 30, P.color, spinning ? 0.4 + Math.random() * 0.5 : 1);
      if (!spinning) {
        c.font = 'bold 15px Georgia, serif';
        c.textAlign = 'center';
        c.fillStyle = P.color;
        c.fillText(P.name.toUpperCase(), cx, 112);
      }
    }
    this.reelTex.needsUpdate = true;
  }

  screenPulse() {}
  updateArc() {}
}
