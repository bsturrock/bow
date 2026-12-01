import * as THREE from 'three';
import { mat } from './rig.js';
import { bowModel } from './characters.js';
import { PERKS, perkOffers, conflictWith, perkColors } from './perks.js';
import { grantPerk, perkCost, MAX_INFUSIONS } from './upgrades.js';
import { sfx } from './audio.js';
import { rand, pick } from './util.js';

// The Odditron: a riveted, humming, wildly out-of-place cabinet in the middle of a hunting camp.
// Pay, pull the lever, two reels land on two perks, pick one, the bow goes in the hatch, the machine
// throws lightning about, and the bow comes back out with a new trick and a new name.
// The hunter is locked in place from the lever pull until they take the bow back.

const TEAL = '#2c5a54', TEAL_D = '#1f413c', BRASS = '#b08d3c', BRASS_D = '#7a6128', IRON = '#2a2a2a';
const SCALE = 1.25;
const STAND_OUT = 2.5; // m from the machine's centre to where the hunter stands while it works
const T = { roll1: 1.2, roll2: 1.8, fly: 0.45, shut: 0.7, charge: 2.1, open: 2.4, present: 2.85 }; // kept short: you're a sitting duck while it works
const _v = new THREE.Vector3();
const _w = new THREE.Vector3();

function part(parent, geo, color, x, y, z, rot, material) {
  const m = new THREE.Mesh(geo, material || mat(color));
  m.position.set(x, y, z);
  if (rot) m.rotation.set(...rot);
  m.castShadow = m.receiveShadow = true;
  parent.add(m);
  return m;
}
const B = (w, h, d) => new THREE.BoxGeometry(w, h, d);
const CY = (rt, rb, h, s = 10) => new THREE.CylinderGeometry(rt, rb, h, s);

function signTexture() {
  const c = document.createElement('canvas');
  c.width = 512;
  c.height = 128;
  const x = c.getContext('2d');
  x.fillStyle = '#120f08';
  x.fillRect(0, 0, 512, 128);
  x.strokeStyle = '#b08d3c';
  x.lineWidth = 8;
  x.strokeRect(8, 8, 496, 112);
  x.font = 'bold 78px Georgia, serif';
  x.textAlign = 'center';
  x.textBaseline = 'middle';
  x.shadowColor = '#5ff0d0';
  x.shadowBlur = 24;
  x.fillStyle = '#c8fff0';
  x.fillText('ODDITRON', 256, 68);
  const t = new THREE.CanvasTexture(c);
  t.colorSpace = THREE.SRGBColorSpace;
  return t;
}

export class Odditron {
  constructor(map, x, z, rot) {
    this.map = map;
    this.game = map.game;
    this.x = x;
    this.z = z;
    this.rot = rot;
    this.fwd = new THREE.Vector3(Math.sin(rot), 0, Math.cos(rot));
    // used from straight on; once locked the hunter steps back to `stand`, far enough out that
    // they don't cover the hatch from the top-down camera
    this.right = new THREE.Vector3(Math.cos(rot), 0, -Math.sin(rot));
    this.stand = new THREE.Vector3(x, 0, z).addScaledVector(this.fwd, STAND_OUT);
    this.state = 'idle';
    this.t = 0;
    this.idleT = 0;
    this.build(map.scene, map.world);
    this.ui = {
      root: document.getElementById('oddui'),
      status: document.getElementById('oddstatus'),
      bar: document.getElementById('oddbar'),
      cards: [...document.querySelectorAll('#oddui .oddcard')],
    };
    this.ui.root.querySelector('.oddhead > span').textContent = this.name.toUpperCase();
    this.setUi('');
    this.ui.cards.forEach((el, i) => el.addEventListener('pointerdown', (e) => {
      e.stopPropagation();
      this.choose(i);
    }));
  }

  // what this machine is called and how it talks (the Reliquary overrides these)
  get name() { return 'Odditron'; }
  get uiClass() { return ''; }
  get idleColor() { return '#5ff0d0'; }
  get words() {
    return {
      rolling: (n) => `CALCULATING ODDS… · INFUSION ${n}/${MAX_INFUSIONS}`,
      pick2: 'PICK ONE  ·  1 / 2  or click',
      pick1: 'ONE LEFT  ·  1  or click',
      infusing: (perk) => `INFUSING ${perk}…`,
      take: 'take it',
      spent: `ODDITRON · <b>this bow can't take any more</b> (${MAX_INFUSIONS}/${MAX_INFUSIONS})`,
      out: 'ODDITRON <b>out of tricks</b>',
      offer: (n, cost, poor) => `<kbd>E</kbd> ODDITRON · roll 2 perks, ×2 damage &amp; quiver (${n}/${MAX_INFUSIONS}) <b class="${poor ? 'poor' : ''}">${cost}</b>`,
    };
  }
  /** Where the landing flash pops when a reel stops (machine-local). */
  get flashAt() { return [0, 1.7, 0.8]; }

  setUi(state) {
    this.ui.root.className = `${state ? `on ${state}` : ''} ${this.uiClass}`.trim();
  }

  pullSound() {
    sfx.lever();
  }

  // ------------------------------------------------------------ model (front faces local +z)
  build(scene, world) {
    const g = (this.group = new THREE.Group());
    g.position.set(this.x, 0, this.z);
    g.rotation.y = this.rot;
    g.scale.setScalar(SCALE); // reads as a real piece of furniture from the top-down camera
    scene.add(g);
    const body = (this.body = new THREE.Group()); // shakes while charging
    g.add(body);
    part(g, B(1.9, 0.22, 1.35), IRON, 0, 0.11, 0);
    part(g, B(2.0, 0.06, 1.45), BRASS_D, 0, 0.24, 0);
    // cabinet with a rounded crown
    part(body, B(1.5, 1.8, 1.0), TEAL, 0, 1.17, 0);
    part(body, CY(0.5, 0.5, 1.5, 12), TEAL_D, 0, 2.07, 0, [0, 0, Math.PI / 2]).scale.set(1, 1, 1);
    for (const y of [0.32, 1.02, 2.04]) part(body, B(1.56, 0.07, 1.06), BRASS, 0, y, 0);
    for (const [px, pz] of [[-0.75, 0.5], [0.75, 0.5], [-0.75, -0.5], [0.75, -0.5]]) part(body, CY(0.06, 0.06, 1.8, 6), BRASS, px, 1.17, pz);
    for (let i = 0; i < 6; i++) for (const s of [-1, 1]) part(body, B(0.04, 0.04, 0.04), BRASS_D, s * 0.66, 0.45 + i * 0.27, 0.51);
    // reel screen (CRT) in a brass frame
    this.reelCanvas = document.createElement('canvas');
    this.reelCanvas.width = 256;
    this.reelCanvas.height = 112;
    this.reelTex = new THREE.CanvasTexture(this.reelCanvas);
    this.reelTex.colorSpace = THREE.SRGBColorSpace;
    part(body, B(1.12, 0.56, 0.06), BRASS, 0, 1.62, 0.5);
    this.screen = part(body, new THREE.PlaneGeometry(1.0, 0.44), null, 0, 1.62, 0.535, null, new THREE.MeshBasicMaterial({ map: this.reelTex, fog: false }));
    // gauges
    this.needles = [];
    for (const s of [-1, 1]) {
      part(body, CY(0.15, 0.15, 0.04, 14), BRASS, s * 0.5, 1.2, 0.51, [Math.PI / 2, 0, 0]);
      part(body, CY(0.12, 0.12, 0.02, 14), '#e8e0c8', s * 0.5, 1.2, 0.535, [Math.PI / 2, 0, 0]);
      const n = new THREE.Group();
      n.position.set(s * 0.5, 1.2, 0.55);
      part(n, B(0.015, 0.1, 0.01), '#8a1a10', 0, 0.045, 0);
      body.add(n);
      this.needles.push(n);
    }
    // intake hatch: dark mouth, sliding door, tray that slides out
    part(body, B(0.92, 0.5, 0.1), '#0a0a0a', 0, 0.7, 0.47);
    part(body, B(1.0, 0.06, 0.12), BRASS, 0, 0.98, 0.5);
    part(body, B(1.0, 0.06, 0.12), BRASS, 0, 0.42, 0.5);
    this.door = part(body, B(0.9, 0.5, 0.04), '#3a4a46', 0, 0.7, 0.53);
    for (let i = 0; i < 4; i++) part(this.door, B(0.86, 0.02, 0.01), BRASS_D, 0, -0.18 + i * 0.12, 0.025);
    this.tray = new THREE.Group();
    this.tray.position.set(0, 0.5, 0.25);
    part(this.tray, B(0.8, 0.04, 0.45), BRASS, 0, 0, 0);
    body.add(this.tray);
    this.trayGlow = part(this.tray, B(0.7, 0.01, 0.35), null, 0, 0.026, 0, null, new THREE.MeshBasicMaterial({ color: '#5ff0d0', transparent: true, opacity: 0, blending: THREE.AdditiveBlending, depthWrite: false }));
    // lever on the right flank
    this.lever = new THREE.Group();
    this.lever.position.set(0.82, 1.25, 0.1);
    part(this.lever, CY(0.03, 0.03, 0.7, 6), '#9aa0a6', 0, 0.35, 0);
    part(this.lever, new THREE.SphereGeometry(0.09, 8, 6), '#b8231c', 0, 0.72, 0);
    body.add(this.lever);
    part(body, CY(0.1, 0.1, 0.12, 10), BRASS_D, 0.79, 1.25, 0.1, [0, 0, Math.PI / 2]);
    // crown: vacuum tubes, a Jacob's ladder, marquee bulbs, the sign
    this.tubes = [];
    for (const s of [-1, 1]) {
      part(body, CY(0.12, 0.12, 0.08, 10), BRASS_D, s * 0.5, 2.5, -0.15);
      const tm = new THREE.MeshBasicMaterial({ color: '#ff9a3a', transparent: true, opacity: 0.85 });
      this.tubes.push(part(body, CY(0.08, 0.1, 0.42, 10), null, s * 0.5, 2.75, -0.15, null, tm));
    }
    for (const s of [-1, 1]) part(body, CY(0.022, 0.022, 1.0, 5), BRASS, s * 0.11, 3.0, -0.25, [0, 0, -s * 0.18]);
    part(body, B(0.4, 0.12, 0.25), IRON, 0, 2.52, -0.25);
    this.arcY = 2.6;
    this.bulbs = [];
    for (let i = 0; i < 9; i++) {
      const bm = new THREE.MeshBasicMaterial({ color: '#ffd36b' });
      this.bulbs.push(part(body, new THREE.SphereGeometry(0.045, 6, 4), null, -0.6 + i * 0.15, 2.18, 0.47, null, bm));
    }
    this.sign = part(body, new THREE.PlaneGeometry(1.3, 0.32), null, 0, 2.38, 0.36, [-0.35, 0, 0], new THREE.MeshBasicMaterial({ map: signTexture(), fog: false, transparent: true }));
    // copper feed pipe into the ground
    part(g, CY(0.07, 0.07, 1.2, 8), '#a0522d', -0.95, 0.85, -0.3);
    part(g, CY(0.07, 0.07, 0.5, 8), '#a0522d', -0.82, 1.45, -0.3, [0, 0, Math.PI / 2]);
    // a glow it doesn't have any business giving off
    this.light = new THREE.PointLight('#5ff0d0', 5, 9, 1.6);
    this.light.position.set(0, 2.2, 1.2);
    g.add(this.light);
    // display bow for the hatch sequence
    this.bowModel = bowModel('slung');
    this.bowModel.group.visible = false;
    scene.add(this.bowModel.group);
    const hw = (Math.abs(Math.sin(this.rot)) > 0.5 ? [0.72, 1.0] : [1.0, 0.72]).map((v) => v * SCALE);
    world.box(this.x - hw[0], this.x + hw[0], this.z - hw[1], this.z + hw[1], 3.2, 'building');
    this.drawReels([null, null], [0, 0]);
  }

  // ------------------------------------------------------------ helpers
  local(x, y, z, out = new THREE.Vector3()) {
    return this.group.localToWorld(out.set(x, y, z));
  }

  /** In front of the machine (a box out from its face), with nothing in between. */
  near(pos) {
    const dx = pos.x - this.x, dz = pos.z - this.z;
    const out = dx * this.fwd.x + dz * this.fwd.z, side = dx * this.right.x + dz * this.right.z;
    return out > 0.9 && out < 3.4 && Math.abs(side) < 1.5 && !this.game.world.wallBetween(pos.x, pos.z, this.stand.x, this.stand.z);
  }

  /** HUD prompt while standing at the machine (null = nothing to say). */
  prompt() {
    const g = this.game;
    if (this.state !== 'idle') return null; // the panel says what to do while it's running
    const W = this.words;
    if (this.spent(g.bow)) return W.spent;
    if (!g.debug?.rig && !perkOffers(g.bow).length) return W.out;
    const cost = perkCost(g.bow);
    return W.offer(g.bow.infusions || 0, cost, g.points < cost);
  }

  spent(bow) {
    return (bow.infusions || 0) >= MAX_INFUSIONS;
  }

  // ------------------------------------------------------------ flow
  use() {
    const g = this.game;
    if (this.state === 'ready') return this.take();
    if (this.state !== 'idle') return;
    const offers = g.debug?.rig || perkOffers(g.bow); // the debug menu can rig the reels
    const cost = perkCost(g.bow);
    if (this.spent(g.bow) || !offers.length || g.points < cost) return g.denyPrompt();
    g.debug?.rigUsed();
    g.points -= cost;
    g.bow.rolls++;
    this.offers = offers;
    this.state = 'roll';
    this.t = 0;
    this.reel = [0, 0];
    this.reelAt = [0, 0];
    this.reelShow = [pick(Object.keys(PERKS)), pick(Object.keys(PERKS))];
    this.landed = [false, offers.length < 2];
    g.lock = { x: this.x, z: this.z, machine: this, stand: this.stand };
    g.player.setHolstered(true);
    this.bowModel.setGlow(perkColors(g.bow));
    this.pullSound();
    sfx.buy();
    this.setUi('rolling');
    this.ui.status.textContent = this.words.rolling((g.bow.infusions || 0) + 1);
    this.ui.bar.style.width = '0%';
    this.ui.cards.forEach((el, i) => {
      el.style.display = i < offers.length ? '' : 'none';
      el.classList.remove('landed', 'picked', 'dim');
    });
  }

  choose(i) {
    if (this.state !== 'choose' || i >= this.offers.length) return;
    const g = this.game;
    this.pick = this.offers[i];
    this.state = 'process';
    this.t = 0;
    this.colorNow = PERKS[this.pick].color;
    this.setUi('processing');
    this.ui.cards.forEach((el, k) => el.classList.toggle(k === i ? 'picked' : 'dim', true));
    this.ui.status.textContent = this.words.infusing(PERKS[this.pick].name);
    // bow leaves the hunter's hands for the hatch
    g.player.root.updateMatrixWorld(true);
    this.flyFrom = g.player.pos.clone().setY(1.2);
    this.bowModel.group.visible = true;
    sfx.reelStop();
    sfx.hatch();
  }

  take() {
    const g = this.game;
    this.state = 'closing';
    this.t = 0;
    this.bowModel.group.visible = false;
    g.lock = null;
    g.player.setHolstered(false);
    g.slot = 0;
    g.player.equip('bow');
    g.player.setBowGlow(perkColors(g.bow));
    this.setUi('');
    sfx.pickupWeapon();
    g.popup(g.bow.name.toUpperCase(), 'name', this.colorNow);
    g.popup(`+ ${PERKS[this.pick].name}${this.replaced ? ` (replaces ${PERKS[this.replaced].name})` : ''}`, true);
    g.popup(`DAMAGE ${g.bow.dmg} · QUIVER ${g.bow.quiver}`, true);
    g.lastSlotKey = null;
  }

  // ------------------------------------------------------------ per frame
  update(dt) {
    const g = this.game;
    this.t += dt;
    this.idleT += dt;
    this.ambient(dt, this.state === 'process');
    if (!g.lock || g.lock.machine !== this) {
      if (this.state !== 'idle' && this.state !== 'closing') this.abort();
    }
    if (this.state === 'idle') this.idleLife(dt);
    else if (this.state === 'roll') this.updateRoll(dt);
    else if (this.state === 'choose') {
      this.chase(dt, '#ffffff', 3);
      this.ui.bar.style.width = '0%';
    } else if (this.state === 'process') this.updateProcess(dt);
    else if (this.state === 'ready') this.readyLife(dt);
    else if (this.state === 'closing') {
      this.closeLife(dt);
      if (this.t > 1) this.state = 'idle';
    }
  }

  /** Always running: needles wander, tubes breathe, the ladder sparks now and then, sign flickers, lever. */
  ambient(dt, busy) {
    this.needles.forEach((n, i) => (n.rotation.z = Math.sin(this.idleT * (0.7 + i * 0.4)) * 0.6 + (busy ? rand(-0.8, 0.8) : 0)));
    for (const tb of this.tubes) tb.material.opacity = 0.55 + 0.3 * Math.sin(this.idleT * 3 + tb.position.x * 5) + (busy ? rand(0, 0.4) : 0);
    this.sign.material.opacity = Math.random() < (busy ? 0.25 : 0.02) ? 0.35 : 1;
    this.updateArc(dt, busy);
    const L = this.lever.rotation;
    L.x += ((this.state === 'roll' && this.t < 0.6 ? 1.6 : 0) - L.x) * (1 - Math.exp(-dt * 14));
  }

  idleLife(dt) {
    this.chase(dt, '#ffd36b', 0.8);
    this.light.color.set(this.idleColor);
    this.light.intensity = 5 + Math.sin(this.idleT * 2) * 0.8;
    if (Math.random() < dt * 0.3) this.drawReels([pick(Object.keys(PERKS)), pick(Object.keys(PERKS))], [0, 0], true);
  }

  /** The finished bow waits to be taken, glowing and shedding sparks. */
  readyLife(dt) {
    const g = this.game, b = this.bowModel.group;
    // lying across the tray (an upright bow is a dot from the top-down camera), rocking gently
    b.rotation.set(0.35, this.rot + Math.sin(this.t * 1.6) * 0.35, Math.PI / 2);
    b.position.copy(this.local(0, 0.95 + Math.sin(this.t * 2.5) * 0.05, 0.75, _v));
    this.trayGlow.material.opacity = 0.5 + 0.3 * Math.sin(this.t * 4);
    this.chase(dt, this.colorNow, 5);
    this.sparkle();
  }

  sparkle() {
    if (Math.random() >= 0.6) return;
    this.bowModel.limbPoint(rand(-1, 1), _w);
    this.game.fx.spawn(_w.x, _w.y, _w.z, rand(-0.2, 0.2), rand(0.2, 0.7), rand(-0.2, 0.2), rand(0.02, 0.05), rand(0.4, 0.8), new THREE.Color(pick(perkColors(this.game.bow))), 0, 1.5);
  }

  closeLife(dt) {
    this.tray.position.z += (0.25 - this.tray.position.z) * (1 - Math.exp(-dt * 6));
    this.tray.position.y += (0.5 - this.tray.position.y) * (1 - Math.exp(-dt * 6));
    this.door.position.y += (0.7 - this.door.position.y) * (1 - Math.exp(-dt * 6));
    this.trayGlow.material.opacity *= Math.exp(-dt * 6);
  }

  /** The chosen perk takes hold on the bow (the doubled quiver comes back filled). */
  infuse() {
    const g = this.game;
    const q0 = g.bow.quiver;
    this.replaced = grantPerk(g.bow, this.pick);
    g.addArrows(g.bow.quiver - q0);
    this.newName = g.bow.name;
    this.bowModel.setGlow(perkColors(g.bow));
    this.ui.status.innerHTML = `<span style="color:${this.colorNow}">${this.newName.toUpperCase()}</span>`;
  }

  /** Sequence over: the bow is out and waiting. */
  presented() {
    this.state = 'ready';
    this.t = 0;
    this.setUi('ready');
    this.ui.status.innerHTML = `<span style="color:${this.colorNow}">${this.newName.toUpperCase()}</span> · <kbd>E</kbd> ${this.words.take}`;
  }

  updateRoll(dt) {
    const g = this.game;
    const stops = [T.roll1, T.roll2];
    for (let r = 0; r < 2; r++) {
      if (this.landed[r]) continue;
      const k = Math.min(1, this.t / stops[r]);
      const gap = 0.045 + 0.3 * k * k * k;
      this.reelAt[r] -= dt;
      this.reel[r] = (this.reel[r] + dt / gap) % 1;
      if (this.reelAt[r] <= 0) {
        this.reelAt[r] = gap;
        const ids = Object.keys(PERKS);
        this.reelShow[r] = ids[(ids.indexOf(this.reelShow[r]) + 1) % ids.length];
        sfx.reelTick(r);
      }
      if (this.t >= stops[r]) {
        this.landed[r] = true;
        this.reelShow[r] = this.offers[r];
        this.reel[r] = 0;
        sfx.reelStop();
        g.fx.flash(this.local(...this.flashAt), PERKS[this.offers[r]].color, 6, 0.3);
      }
    }
    this.drawReels(this.reelShow, this.reel);
    this.renderCards();
    this.chase(dt, '#ffd36b', 9);
    this.light.intensity = 5 + rand(0, 3);
    this.ui.bar.style.width = `${Math.min(100, (this.t / T.roll2) * 100)}%`;
    if (this.landed[0] && this.landed[1]) {
      this.state = 'choose';
      this.setUi('choosing');
      this.ui.status.textContent = this.offers.length > 1 ? this.words.pick2 : this.words.pick1;
    }
  }

  renderCards() {
    const g = this.game;
    this.ui.cards.forEach((el, r) => {
      if (r >= this.offers.length) return;
      const id = this.landed[r] ? this.offers[r] : this.reelShow[r];
      const P = PERKS[id];
      el.style.setProperty('--c', P.color);
      el.querySelector('b').textContent = P.name;
      el.querySelector('p').textContent = this.landed[r] ? P.desc : '';
      const gone = this.landed[r] ? conflictWith(g.bow, id) : null;
      el.querySelector('i').textContent = gone ? `replaces ${PERKS[gone].name}` : '';
      if (this.landed[r] && !el.classList.contains('landed')) el.classList.add('landed');
    });
  }

  updateProcess(dt) {
    const g = this.game, t = this.t, col = this.colorNow;
    const bm = this.bowModel.group;
    const mouth = this.local(0, 0.72, 0.45, _w);
    // 1) bow arcs from the hunter into the hatch
    if (t < T.fly) {
      const k = t / T.fly, e = k * k * (3 - 2 * k);
      bm.position.lerpVectors(this.flyFrom, mouth, e);
      bm.position.y += Math.sin(Math.PI * k) * 0.9;
      bm.rotation.set(0, this.rot + e * Math.PI, Math.PI / 2 * e);
      bm.scale.setScalar(1);
    } else bm.visible = false;
    // 2) door slams
    const shut = Math.min(1, Math.max(0, (t - T.fly) / (T.shut - T.fly)));
    const open = Math.min(1, Math.max(0, (t - T.charge) / (T.open - T.charge)));
    // door drops into the plinth to open
    const openness = t < T.fly ? Math.min(1, t / 0.2) : Math.max(1 - shut, open);
    this.door.position.y = 0.7 - 0.45 * openness;
    if (t >= T.fly && t - dt < T.fly) sfx.hatch();
    // 3) charge: hum, lightning, shaking, bulbs racing in the perk colour
    if (t >= T.shut && t < T.charge) {
      if (t - dt < T.shut) sfx.hum(T.charge - T.shut);
      const k = (t - T.shut) / (T.charge - T.shut);
      this.body.position.set(rand(-1, 1) * 0.02 * k, rand(0, 1) * 0.015 * k, rand(-1, 1) * 0.02 * k);
      this.chase(dt, col, 10 + 20 * k);
      this.light.color.set(col);
      this.light.intensity = 4 + rand(0, 12) * k;
      this.screenPulse(col, k);
      if (Math.random() < dt * (4 + 14 * k)) {
        const a = this.local(rand(-0.2, 0.2), 3.3, -0.25, new THREE.Vector3());
        const ang = rand(0, Math.PI * 2), r = rand(1.2, 3.2);
        const b = new THREE.Vector3(this.x + Math.cos(ang) * r, rand(0, 0.4), this.z + Math.sin(ang) * r);
        g.effects.bolt(a, b);
        g.fx.burst(b, 8, { speed: 3, up: 2, colors: [new THREE.Color(col), new THREE.Color('#ffffff')], size: [0.03, 0.06], life: [0.2, 0.4], grav: 8 });
        sfx.zap(0.5);
      }
      if (Math.random() < 0.5) {
        const p = this.local(rand(-0.6, 0.6), 2.3, rand(-0.4, 0.4), _v);
        g.fx.spawn(p.x, p.y, p.z, rand(-1.5, 1.5), rand(1, 3), rand(-1.5, 1.5), rand(0.02, 0.05), rand(0.2, 0.5), pick([new THREE.Color(col), new THREE.Color('#ffffff')]), 9, 1);
      }
    }
    // 4) bang
    if (t >= T.charge && t - dt < T.charge) {
      this.body.position.set(0, 0, 0);
      const c = this.local(0, 1.6, 0.6);
      g.fx.flash(c, col, 40, 0.7);
      g.fx.burst(c, 90, { speed: 7, up: 3, colors: [new THREE.Color(col), new THREE.Color('#ffffff'), new THREE.Color(col).lerp(new THREE.Color('#000000'), 0.3)], size: [0.03, 0.09], life: [0.4, 1], grav: 6, drag: 1.4 });
      g.fx.burst(this.local(0, 0.7, 0.6), 24, { speed: 1.5, up: 1.5, colors: [new THREE.Color('#8a8a8a'), new THREE.Color('#5a5a5a')], size: [0.2, 0.4], life: [0.8, 1.5], grow: 0.8, drag: 1.5 });
      g.shake(0.45);
      sfx.machineBlast();
      sfx.hatch();
      this.infuse(); // the perk takes hold now
    }
    // 5) tray slides out with the bow hovering on it
    if (t >= T.open) {
      const k = Math.min(1, (t - T.open) / (T.present - T.open)), e = 1 - (1 - k) ** 3;
      this.tray.position.z = 0.25 + 0.4 * e;
      this.tray.position.y = 0.5 + 0.12 * e;
      this.trayGlow.material.color.set(col);
      this.trayGlow.material.opacity = 0.7 * e;
      bm.visible = true;
      bm.scale.setScalar(0.5 + 0.7 * e);
      bm.position.copy(this.local(0, 0.65 + 0.3 * e, 0.45 + 0.3 * e, _v));
      bm.rotation.set(0.35, this.rot, Math.PI / 2);
      this.chase(dt, col, 6);
      this.light.intensity = 6;
    }
    this.ui.bar.style.width = `${Math.min(100, (t / T.present) * 100)}%`;
    if (t >= T.present) this.presented();
  }

  /** Hunter died or the lock was cleared mid-sequence: put everything back. */
  abort() {
    this.state = 'idle';
    this.bowModel.group.visible = false;
    this.body.position.set(0, 0, 0);
    this.door.position.y = 0.7;
    this.tray.position.set(0, 0.5, 0.25);
    this.trayGlow.material.opacity = 0;
    this.setUi('');
  }

  chase(dt, color, speed) {
    this.chaseT = (this.chaseT || 0) + dt * speed;
    const n = this.bulbs.length;
    this.bulbs.forEach((b, i) => {
      const on = ((Math.floor(this.chaseT) + i) % 3) === 0;
      b.material.color.set(on ? color : '#2a2418');
    });
  }

  updateArc(dt, busy) {
    // Jacob's ladder: an arc that climbs the rods and snaps back
    this.arcGap = (this.arcGap ?? 0) - dt;
    const live = busy || this.arcGap > 0;
    if (!busy && this.arcGap < -rand(2, 5)) {
      this.arcGap = rand(0.5, 1.2);
      this.arcY = 2.6;
    }
    if (!live) return;
    this.arcY += dt * (busy ? 2.2 : 1.2);
    if (this.arcY > 3.45) this.arcY = 2.6;
    this.arcJ = (this.arcJ || 0) - dt;
    if (this.arcJ > 0) return;
    this.arcJ = 0.05;
    const h = this.arcY - 2.5, half = 0.11 + h * Math.tan(0.18);
    this.game.effects.bolt(this.local(-half, this.arcY, -0.25), this.local(half, this.arcY + 0.03, -0.25, _w), 0.07, false);
  }

  screenPulse(col, k) {
    const c = this.reelCanvas.getContext('2d');
    c.fillStyle = '#04100c';
    c.fillRect(0, 0, 256, 112);
    c.globalAlpha = 0.4 + 0.6 * Math.random() * k;
    c.fillStyle = col;
    c.fillRect(8, 8, 240, 96);
    c.globalAlpha = 1;
    this.scanlines(c);
    this.reelTex.needsUpdate = true;
  }

  scanlines(c) {
    c.fillStyle = 'rgba(0,0,0,.35)';
    for (let y = 0; y < 112; y += 3) c.fillRect(0, y, 256, 1);
  }

  drawReels(ids, offs, dim = false) {
    const c = this.reelCanvas.getContext('2d');
    c.fillStyle = '#04100c';
    c.fillRect(0, 0, 256, 112);
    for (let r = 0; r < 2; r++) {
      const x0 = 8 + r * 124;
      c.fillStyle = '#0c1f19';
      c.fillRect(x0, 8, 116, 96);
      const id = ids[r];
      if (id) {
        const P = PERKS[id], dy = (offs[r] || 0) * 96;
        c.save();
        c.beginPath();
        c.rect(x0, 8, 116, 96);
        c.clip();
        c.globalAlpha = dim ? 0.5 : 1;
        c.fillStyle = P.color;
        c.fillRect(x0 + 10, 22 - dy, 96, 40);
        c.fillStyle = '#04100c';
        c.font = 'bold 12px monospace';
        c.textAlign = 'center';
        c.fillText(P.name.split(' ')[0], x0 + 58, 47 - dy);
        c.fillStyle = P.color;
        c.fillRect(x0 + 10, 118 - dy, 96, 40);
        c.restore();
      }
    }
    this.scanlines(c);
    this.reelTex.needsUpdate = true;
  }
}
