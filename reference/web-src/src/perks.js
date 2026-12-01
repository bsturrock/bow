import * as THREE from 'three';
import { PAL } from './fx.js';
import { sfx, distVol } from './audio.js';
import { rand, pick } from './util.js';

// Bow perks from the Odditron. Stat perks change the bow on rebuild; effect perks set a flag the
// arrows carry and Effects acts on. Perks sharing an `excl` group replace each other.
export const PERKS = {
  splinter: {
    id: 'splinter',
    name: 'SPLINTERSHOT',
    color: '#ffd36b',
    desc: 'Every release looses a fan of three arrows. Costs one.',
    apply: (b) => (b.shots = Math.max(b.shots, 3)),
  },
  lance: {
    id: 'lance',
    name: 'LANCE',
    color: '#c9ecff',
    desc: 'Arrows punch clean through three bodies and keep going.',
    apply: (b) => (b.pierce += 3),
  },
  powder: {
    id: 'powder',
    name: 'POWDER KEG',
    color: '#ff5a2a',
    desc: 'Arrows stick, hiss for a moment, then blow everything near them apart.',
    apply: (b) => (b.explosive = true),
  },
  livewire: {
    id: 'livewire',
    name: 'LIVEWIRE',
    color: '#6fb8ff',
    desc: 'Hits arc lightning through up to four more zombies and lock them up.',
    apply: (b) => (b.shock = true),
  },
  ember: {
    id: 'ember',
    name: 'EMBER',
    color: '#ff8a1a',
    excl: 'element',
    desc: 'Sets zombies ablaze. Burning ones light up whoever they touch.',
    apply: (b) => (b.burn = true),
  },
  rime: {
    id: 'rime',
    name: 'RIME',
    color: '#9ff0ff',
    excl: 'element',
    desc: 'Chills and slows. Three hits freeze solid; frozen ones shatter.',
    apply: (b) => (b.chill = true),
  },
};

/** Up to n different perks the bow doesn't have yet. */
export function perkOffers(bow, n = 2) {
  const pool = Object.keys(PERKS).filter((id) => !bow.perks.includes(id));
  for (let i = pool.length - 1; i > 0; i--) {
    const j = (Math.random() * (i + 1)) | 0;
    [pool[i], pool[j]] = [pool[j], pool[i]];
  }
  return pool.slice(0, n);
}

/** The owned perk a new one would replace, if any. */
export function conflictWith(bow, id) {
  const ex = PERKS[id].excl;
  return ex ? bow.perks.find((p) => p !== id && PERKS[p].excl === ex) || null : null;
}

const NAME_A = ["Widow's", 'Saint', 'Hollow', 'Marrow', 'Gloam', "Old Man's", 'Velvet', 'Ninefold', 'Brother', 'Copper', 'Gallows', 'Lucky', 'Static', 'Bitter', 'Pale', 'Sister', 'Crooked', 'Midnight'];
const NAME_B = ['Lullaby', 'Reckoning', 'Kiss', 'Sermon', 'Harp', 'Requiem', 'Jubilee', 'Dowry', 'Hymn', 'Mercy', 'Whisper', 'Lantern', 'Waltz', 'Heresy', 'Promise', 'Verdict', 'Grin', 'Parlor Trick'];
const NAME_C = ['the Nine Pines', 'Black Creek', 'Last Summer', 'Mother Gray', 'the Deep Wood', 'Saint Agnes', 'the Long Night', 'Hollow Ridge'];
const ROMAN = ['II', 'III', 'IV', 'V', 'VI', 'VII', 'IX', 'XII'];

// Hallowmere's Reliquary names what it blesses like a chronicle would
const MED_A = ['Saint', 'Brother', 'Sister', 'Abbess', 'Pilgrim', 'Lady', 'Black', 'Drowned', 'Lantern', 'Bell', 'Martyr', 'Hollow', 'Mere', 'Penitent'];
const MED_B = ['Vigil', 'Psalm', 'Absolution', 'Litany', 'Tithe', 'Compline', 'Benison', 'Relic', 'Vespers', 'Penance', 'Requiem', 'Oath', 'Matins', 'Reliquary'];
const MED_C = ['Hallowmere', 'the Drowned Star', 'Saint Odo', 'the Mere', 'the Ninth Bell', 'the Charnel', 'the Weir', 'Lantern Hill'];
const MED_T = ['the Blessed', 'the Unquiet', 'the Thrice-Struck', 'the Drowned', 'the Last', 'the Lantern-Born'];

let nameStyle = 'funky';
/** 'funky' (the Odditron) or 'medieval' (the Reliquary). */
export function setNameStyle(style) {
  nameStyle = style;
}

/** Name for a bow fresh out of the machine (never the same as the last one). */
export function weaponName(prev) {
  for (;;) {
    const r = Math.random();
    const n =
      nameStyle === 'medieval'
        ? r < 0.4
          ? `${pick(MED_A)}'s ${pick(MED_B)}`
          : r < 0.75
            ? `The ${pick(MED_B)} of ${pick(MED_C)}`
            : `${pick(MED_B)} ${pick(MED_T)}`
        : r < 0.5
          ? `${pick(NAME_A)} ${pick(NAME_B)}`
          : r < 0.75
            ? `The ${pick(NAME_B)} of ${pick(NAME_C)}`
            : `Mk. ${pick(ROMAN)} ${pick(NAME_A)} ${pick(NAME_B)}`;
    if (n !== prev) return n;
  }
}

export const perkColors = (bow) => bow.perks.map((id) => PERKS[id].color);

// ======================================================================= effects
const C = (a) => a.map((c) => new THREE.Color(c));
const ICE = C(['#c8f7ff', '#8fe3ff', '#effdff', '#6fcfff']);
const ZAP = C(['#ffffff', '#b8dcff', '#6fb0ff']);
const FROST_MIST = C(['#9fdcf0', '#c4ecf7']);
const POINTS_KILL = 60;
const _v = new THREE.Vector3();
const _w = new THREE.Vector3();
const _up = new THREE.Vector3(0, 1, 0);

/** Snapshot of what an arrow does beyond damage (null when the bow has no effect perks). */
export function arrowPerks(bow) {
  if (!bow.explosive && !bow.shock && !bow.burn && !bow.chill && !bow.perks.length) return null;
  const colors = perkColors(bow);
  return { explosive: bow.explosive, shock: bow.shock, burn: bow.burn, chill: bow.chill, color: colors[colors.length - 1] || '#ffffff', colors };
}

const BOLT_MAX = 1200, BOLT_SEG = 9;
const BOLT_STRANDS = [
  { w: 0.045, color: new THREE.Color('#ffffff') },
  { w: 0.09, color: new THREE.Color('#8fc6ff').multiplyScalar(0.8) },
  { w: 0.16, color: new THREE.Color('#3d6dff').multiplyScalar(0.45) },
];
const _a = new THREE.Vector3(), _b = new THREE.Vector3(), _d = new THREE.Vector3(), _s = new THREE.Vector3(), _Z = new THREE.Vector3(0, 0, 1);
const _q = new THREE.Quaternion(), _m = new THREE.Matrix4(), _col = new THREE.Color();

export class Effects {
  constructor(game) {
    this.game = game;
    this.bombs = [];
    this.bolts = [];
    this.patches = [];
    this.pyres = [];
    this.moteT = 0;
    // lightning: thick additive segments (1px lines vanish at this camera distance)
    this.boltMesh = new THREE.InstancedMesh(new THREE.BoxGeometry(1, 1, 1), new THREE.MeshBasicMaterial({ color: 0xffffff, transparent: true, blending: THREE.AdditiveBlending, depthWrite: false, fog: false }), BOLT_MAX);
    this.boltMesh.instanceColor = new THREE.InstancedBufferAttribute(new Float32Array(BOLT_MAX * 3), 3);
    this.boltMesh.count = 0;
    this.boltMesh.frustumCulled = false;
    this.boltMesh.renderOrder = 5;
    game.scene.add(this.boltMesh);
    this.rings = [];
    this.ringGeo = new THREE.RingGeometry(0.82, 1, 28).rotateX(-Math.PI / 2);
    this.crustGeo = new THREE.BoxGeometry(1, 1, 1);
    this.shellMat = new THREE.MeshLambertMaterial({ color: '#d8f8ff', emissive: '#4aa8cc', transparent: true, opacity: 0.6, depthWrite: false, flatShading: true });
    this.crustMat = new THREE.MeshLambertMaterial({ color: '#c6f3ff', emissive: '#2a7090', transparent: true, opacity: 0.8, flatShading: true });
    this.blinkGeo = new THREE.BoxGeometry(0.07, 0.07, 0.07);
    this.blinkMat = new THREE.MeshBasicMaterial({ color: '#ff3a1a', fog: false });
  }

  // ------------------------------------------------------------ arrow hooks
  /** Before damage: statuses go on first so a killing blow can burn / shatter the corpse. */
  preHit(arrow, z) {
    const p = arrow.perks;
    if (!p || !z.alive) return;
    if (p.burn) this.ignite(z, arrow.dmg);
    if (p.chill) this.chillHit(z, 1);
  }

  /** After damage: lightning jumps on from the hit. */
  postHit(arrow, z, point) {
    const p = arrow.perks;
    if (!p) return;
    if (p.shock) {
      if (z.alive) this.stun(z, 0.9);
      this.chain(point, z, p, arrow.dmg, 4, 6);
    }
  }

  /** Arrow stuck into something (ground, tree, wall, flesh). */
  onLand(arrow, stuck, point, flesh) {
    const p = arrow.perks;
    if (!p) return;
    if (p.explosive) return this.arm(stuck, arrow);
    if (flesh) return;
    if (p.burn) this.patch(point.x, point.z, 1.3, 4, 'fire', arrow.dmg);
    if (p.chill) this.patch(point.x, point.z, 1.5, 4, 'frost', arrow.dmg);
    if (p.shock) this.chain(point, null, p, arrow.dmg, 1, 3.5);
  }

  /** A zombie died (any cause): burning corpses keep burning, chilled ones shatter. */
  onKill(z, rd, dir) {
    if (z.burn > 0) this.pyres.push({ rd, t: 4 });
    if (z.chill > 0 || z.frozen > 0) this.shatter(rd, dir, z.frozen > 0);
    z.burn = z.chill = z.frozen = z.shock = 0;
  }

  // ------------------------------------------------------------ statuses
  ignite(z, dmg) {
    if (!z.alive) return;
    if (!(z.burn > 0)) sfx.ignite(distVol(z.pos.distanceTo(this.game.player.pos), 40));
    z.burn = 4;
    z.burnDps = Math.max(z.burnDps || 0, 10 + 0.28 * dmg);
    z.burnTick = z.burnTick || 0;
    z.spreadT = z.spreadT || 0;
    if (z.chill > 0 || z.frozen > 0) {
      // fire thaws
      z.chill = z.frozen = 0;
      this.uncrust(z);
    }
  }

  chillHit(z, n) {
    if (!z.alive) return;
    z.burn = 0;
    z.chill = 3.5;
    z.chillStacks = (z.chillStacks || 0) + n;
    if (z.chillStacks >= 3 && !(z.frozen > 0)) {
      z.frozen = 2.6;
      z.chillStacks = 0;
      sfx.freeze(distVol(z.pos.distanceTo(this.game.player.pos), 40));
      this.encase(z);
    }
    this.crust(z, z.frozen > 0 ? 18 : 7);
  }

  /** Frozen solid: every body part gets a translucent ice shell. */
  encase(z) {
    z.crust ??= [];
    for (const k of ['torso', 'head', 'armUL', 'armUR', 'armLL', 'armLR', 'legUL', 'legUR', 'legLL', 'legLR']) {
      const p = z.P[k];
      if (!p || p.destroyed || p.severed) continue;
      const m = new THREE.Mesh(this.crustGeo, this.shellMat);
      m.scale.set(p.size[0] * 1.3 + 0.04, p.size[1] * 1.15 + 0.04, p.size[2] * 1.3 + 0.04);
      m.rotation.set(rand(-0.1, 0.1), rand(-0.2, 0.2), rand(-0.1, 0.1));
      p.mesh.add(m);
      z.crust.push(m);
    }
    this.game.fx.burst(z.pos.clone().setY(1), 30, { speed: 2.5, up: 1.5, colors: ICE, size: [0.05, 0.11], life: [0.4, 0.9], drag: 2 });
  }

  stun(z, t) {
    z.stagger = Math.max(z.stagger, t);
    z.shock = Math.max(z.shock || 0, t);
  }

  /** Ice crystals stuck to the body (per-zombie meshes; zombie materials are shared). */
  crust(z, n) {
    z.crust ??= [];
    const parts = ['torso', 'head', 'armUL', 'armUR', 'armLL', 'armLR', 'legUL', 'legUR', 'legLL', 'legLR'].map((k) => z.P[k]).filter((p) => p && !p.destroyed && !p.severed);
    while (z.crust.length < n && parts.length) {
      const p = pick(parts), sz = p.size;
      const m = new THREE.Mesh(this.crustGeo, this.crustMat);
      const ax = (Math.random() * 3) | 0, sg = Math.random() < 0.5 ? -1 : 1;
      const v = [rand(-0.5, 0.5) * sz[0], rand(-0.5, 0.5) * sz[1], rand(-0.5, 0.5) * sz[2]];
      v[ax] = sg * sz[ax] * 0.5;
      m.position.set(...v);
      m.rotation.set(rand(0, 3), rand(0, 3), rand(0, 3));
      m.scale.setScalar(rand(0.1, 0.19) * (n > 8 ? 1.25 : 1));
      p.mesh.add(m);
      z.crust.push(m);
    }
  }

  uncrust(z) {
    if (!z.crust) return;
    for (const m of z.crust) m.removeFromParent();
    z.crust = null;
  }

  shatter(rd, dir, frozen) {
    const g = this.game;
    const torso = rd.parts.find((p) => p.def.name === 'torso') || rd.parts[0];
    const at = new THREE.Vector3().copy(torso.body.position);
    g.fx.burst(at, frozen ? 70 : 35, { speed: 6, up: 3, colors: ICE, size: [0.05, 0.16], life: [0.5, 1.2], grav: 12, drag: 1 });
    g.gore.gibs(at, dir, frozen ? 14 : 6, 7, 'ice');
    sfx.shatter(distVol(at.distanceTo(g.player.pos), 45));
    // frozen solid: it breaks into pieces
    for (const p of rd.parts) {
      if (p === torso || !p.constraint || p.destroyed) continue;
      if (frozen ? Math.random() < 0.85 : p.def.limb && Math.random() < 0.4) g.severRagdollPart(rd, p, _v.set(rand(-1, 1), 0.6, rand(-1, 1)).normalize(), 0.6, 'ice', null);
    }
    if (frozen) g.popup('SHATTERED', true);
  }

  // ------------------------------------------------------------ lightning
  /** Arc from a point through up to `hops` zombies, each within `reach` of the last. */
  chain(from, first, perks, dmg, hops, reach) {
    const g = this.game;
    const hit = new Set(first ? [first] : []);
    let last = from.clone();
    let n = 0;
    for (let i = 0; i < hops; i++) {
      let best = null, bd = reach;
      for (const z of g.zombies) {
        if (!z.alive || hit.has(z) || z.rise > 0) continue;
        const d = Math.hypot(z.pos.x - last.x, z.pos.z - last.z);
        if (d < bd && !g.world.wallBetween(last.x, last.z, z.pos.x, z.pos.z)) (bd = d), (best = z);
      }
      if (!best) break;
      hit.add(best);
      best.root.updateMatrixWorld(true);
      const to = best.P.torso.mesh.getWorldPosition(new THREE.Vector3());
      this.bolt(last, to);
      g.fx.burst(to, 14, { speed: 4, up: 1, colors: ZAP, size: [0.03, 0.07], life: [0.15, 0.35], drag: 4 });
      if (perks.burn) this.ignite(best, dmg);
      if (perks.chill) this.chillHit(best, 1);
      this.stun(best, 0.9);
      const dir = _v.copy(to).sub(last).setY(0).normalize().clone();
      g.hurtZombie(best, 0.6 * dmg + 15, dir, 0.45, { points: POINTS_KILL });
      last = to;
      n++;
    }
    if (n || first) {
      sfx.zap(distVol(from.distanceTo(g.player.pos), 45));
      g.fx.flash(from, '#7fb8ff', 9, 0.2);
    }
    return n;
  }

  bolt(a, b, life = 0.24, sparks = true) {
    const strands = BOLT_STRANDS.map(() => new Float32Array(BOLT_SEG * 3));
    const bolt = { a: a.clone(), b: b.clone(), strands, t: 0, jit: 0, life };
    this.jitter(bolt);
    this.bolts.push(bolt);
    if (!sparks) return;
    // glowing beads along the arc so it reads at top-down distance
    const L = a.distanceTo(b);
    for (let s = 0; s < L; s += 0.18) {
      _w.lerpVectors(a, b, s / L);
      this.game.fx.spawn(_w.x + rand(-0.12, 0.12), _w.y + rand(-0.12, 0.12), _w.z + rand(-0.12, 0.12), rand(-0.5, 0.5), rand(-0.5, 0.5), rand(-0.5, 0.5), rand(0.05, 0.1), rand(0.1, 0.25), pick(ZAP), 0, 1);
    }
    this.game.fx.burst(b, 10, { speed: 4, up: 2, colors: ZAP, size: [0.04, 0.09], life: [0.15, 0.35], grav: 9 });
  }

  jitter(bolt) {
    const { a, b } = bolt;
    const L = a.distanceTo(b), amp = Math.min(0.45, 0.12 + L * 0.06);
    // strand 0 is the white-hot core; the others are wider, bluer, wilder
    bolt.strands.forEach((arr, k) => {
      const N = BOLT_SEG - 1;
      for (let i = 0; i <= N; i++) {
        const t = i / N, e = i === 0 || i === N ? 0 : amp * (k === 0 ? 0.55 : 1) * Math.sin(Math.PI * t) ** 0.5;
        arr[i * 3] = a.x + (b.x - a.x) * t + rand(-e, e);
        arr[i * 3 + 1] = a.y + (b.y - a.y) * t + rand(-e, e);
        arr[i * 3 + 2] = a.z + (b.z - a.z) * t + rand(-e, e);
      }
    });
  }

  /** Lay every live bolt's strands into the instanced segment mesh. */
  drawBolts() {
    const M = this.boltMesh;
    let n = 0;
    for (const bolt of this.bolts) {
      const k = Math.max(0, 1 - bolt.t / bolt.life), flick = 0.6 + 0.4 * Math.random();
      bolt.strands.forEach((arr, s) => {
        const S = BOLT_STRANDS[s];
        _col.copy(S.color).multiplyScalar(k * flick);
        for (let i = 0; i < BOLT_SEG - 1 && n < BOLT_MAX; i++) {
          _a.fromArray(arr, i * 3);
          _b.fromArray(arr, i * 3 + 3);
          const len = _a.distanceTo(_b);
          if (len < 1e-4) continue;
          _q.setFromUnitVectors(_Z, _d.subVectors(_b, _a).divideScalar(len));
          _m.compose(_a.add(_b).multiplyScalar(0.5), _q, _s.set(S.w, S.w, len + S.w * 0.6));
          M.setMatrixAt(n, _m);
          M.setColorAt(n, _col);
          n++;
        }
      });
    }
    M.count = n;
    M.instanceMatrix.needsUpdate = true;
    if (M.instanceColor) M.instanceColor.needsUpdate = true;
  }

  // ------------------------------------------------------------ powder keg
  arm(stuck, arrow) {
    stuck.recoverable = false; // this one's going up
    const blink = new THREE.Mesh(this.blinkGeo, this.blinkMat);
    blink.position.set(0, 0, -0.84);
    stuck.mesh.add(blink);
    this.bombs.push({ stuck, mesh: stuck.mesh, blink, t: 0, fuse: 0.95, beep: 0, perks: arrow.perks, dmg: arrow.dmg });
    sfx.fuse(distVol(stuck.pos.distanceTo(this.game.player.pos), 40));
  }

  explode(pos, perks, dmg) {
    const g = this.game, R = 4.2;
    const d0 = pos.distanceTo(g.player.pos);
    g.fx.explosion(pos, 3.4);
    // fireball core, a column of flame, dirt and sparks thrown far, then a pall of smoke
    g.fx.burst(pos, 70, { speed: 4.5, up: 2.5, colors: PAL.fire, size: [0.14, 0.28], life: [0.16, 0.38], drag: 4, grow: 0.35 });
    g.fx.burst(_w.copy(pos).setY(pos.y + 0.6), 30, { speed: 1.6, up: 6, colors: PAL.fire, size: [0.12, 0.24], life: [0.25, 0.5], drag: 3, grow: 0.25, grav: -2 });
    g.fx.burst(pos, 70, { speed: 12, up: 8, colors: PAL.dirt, size: [0.07, 0.2], life: [0.7, 1.5], grav: 18, drag: 0.6 });
    g.fx.burst(pos, 40, { speed: 16, up: 5, colors: PAL.spark, size: [0.04, 0.08], life: [0.3, 0.7], grav: 10, drag: 0.5 });
    g.fx.burst(pos, 22, { speed: 2.5, up: 2, colors: PAL.smoke, size: [0.3, 0.5], life: [1.4, 2.6], drag: 1.8, grow: 0.4, grav: -0.6 });
    g.fx.flash(pos, '#ffb060', 60, 0.6);
    this.ring(pos, R * 1.15, '#ffc070', 0.38);
    this.ring(pos, R * 0.7, '#ffffff', 0.22);
    for (let i = 0; i < 4; i++) g.gore.decal(pos.x + rand(-0.6, 0.6), pos.z + rand(-0.6, 0.6), rand(0.9, 1.6), undefined, rand(1, 1.5), 'scorch');
    sfx.boom(distVol(d0, 70));
    g.shake(Math.max(0.15, 1.1 - d0 * 0.05));
    const base = 170 + 2 * dmg;
    let kills = 0;
    for (const z of [...g.zombies]) {
      if (!z.alive || z.rise > 0) continue;
      const dx = z.pos.x - pos.x, dz = z.pos.z - pos.z, d = Math.hypot(dx, dz);
      if (d > R + z.radius || g.world.wallBetween(pos.x, pos.z, z.pos.x, z.pos.z)) continue;
      const k = Math.max(0, 1 - d / R);
      const dir = new THREE.Vector3(dx, 0, dz).normalize();
      if (perks.burn) this.ignite(z, dmg);
      if (perks.chill) this.chillHit(z, 3);
      if (g.hurtZombie(z, base * (0.35 + 0.65 * k), dir, 1, { points: POINTS_KILL, blast: 0.4 + 0.6 * k })) kills++;
      else {
        z.vel.addScaledVector(dir, 4 + 8 * k);
        z.stagger = Math.max(z.stagger, 0.5 + k);
      }
    }
    // bodies already on the ground get thrown too
    for (const rd of g.corpses) {
      if (rd.removed || rd.sinking) continue;
      const b = rd.parts.find((p) => p.body && !p.destroyed)?.body;
      if (!b) continue;
      const dx = b.position.x - pos.x, dz = b.position.z - pos.z, d = Math.hypot(dx, dz);
      if (d > R) continue;
      const k = 1 - d / R;
      rd.wake();
      rd.addVelocity((dx / (d || 1)) * 9 * k, 4 + 6 * k, (dz / (d || 1)) * 9 * k);
    }
    if (perks.shock) this.chain(pos, null, perks, dmg, 5, R + 3);
    if (perks.burn) this.patch(pos.x, pos.z, 2.6, 5, 'fire', dmg);
    if (perks.chill) {
      this.patch(pos.x, pos.z, 3, 5, 'frost', dmg);
      g.fx.burst(pos, 60, { speed: 8, up: 1, colors: ICE, size: [0.05, 0.14], life: [0.4, 1], drag: 2.5 });
    }
    if (kills >= 3) g.popup(`${kills}× BOOM`, true);
  }

  // ------------------------------------------------------------ ground patches
  ring(pos, r, color, life) {
    const mesh = new THREE.Mesh(this.ringGeo, new THREE.MeshBasicMaterial({ color, transparent: true, blending: THREE.AdditiveBlending, depthWrite: false, side: THREE.DoubleSide, fog: false }));
    mesh.position.set(pos.x, 0.08, pos.z);
    mesh.renderOrder = 4;
    this.game.scene.add(mesh);
    this.rings.push({ mesh, r, life, t: 0 });
  }

  patch(x, z, r, t, kind, dmg) {
    // overlapping patches merge (a fan of explosive arrows would otherwise stack dozens)
    const near = this.patches.find((p) => p.kind === kind && Math.hypot(p.x - x, p.z - z) < Math.max(p.r, r) * 0.75);
    if (near) {
      near.r = Math.min(4, Math.max(near.r, r));
      near.t = Math.max(near.t, t);
      near.dmg = Math.max(near.dmg, dmg);
      return;
    }
    if (this.patches.length >= 14) this.patches.shift();
    this.patches.push({ x, z, r, t, max: t, kind, dmg, tick: 0, acc: 0 });
    if (kind === 'fire') sfx.ignite(distVol(Math.hypot(x - this.game.player.pos.x, z - this.game.player.pos.z), 40));
  }

  // ------------------------------------------------------------ per frame
  update(dt) {
    const g = this.game, fx = g.fx;

    for (const z of [...g.zombies]) {
      if (!z.alive) continue;
      if (z.burn > 0) {
        z.burn -= dt;
        z.root.updateMatrixWorld(true);
        const t = z.P.torso.mesh.getWorldPosition(_v);
        z.flameT = (z.flameT || 0) + dt * 110 * z.scale;
        for (; z.flameT >= 1; z.flameT--) fx.spawn(t.x + rand(-0.25, 0.25), t.y + rand(-0.45, 0.6), t.z + rand(-0.25, 0.25), rand(-0.3, 0.3), rand(1.4, 3), rand(-0.3, 0.3), rand(0.1, 0.24), rand(0.22, 0.5), pick(PAL.fire), -1, 2.2);
        if (Math.random() < 0.25) fx.spawn(t.x, t.y + 0.8, t.z, rand(-0.2, 0.2), rand(1, 1.8), rand(-0.2, 0.2), rand(0.12, 0.22), rand(0.8, 1.4), pick(PAL.smoke), -0.5, 1.5, 0.3);
        z.burnTick += dt;
        if (z.burnTick >= 0.25) {
          z.burnTick -= 0.25;
          if (g.hurtZombie(z, z.burnDps * 0.25, _w.set(0, 1, 0), 0.2, { points: POINTS_KILL, quiet: true })) continue;
        }
        z.spreadT += dt;
        if (z.spreadT >= 0.5) {
          z.spreadT = 0;
          for (const o of g.zombies) if (o !== z && o.alive && !(o.burn > 0) && Math.hypot(o.pos.x - z.pos.x, o.pos.z - z.pos.z) < z.radius + o.radius + 0.45 && Math.random() < 0.4) this.ignite(o, z.burnDps * 2);
        }
      }
      if (z.frozen > 0) {
        z.frozen -= dt;
        if (z.frozen <= 0) {
          // thaw: the shell cracks off, a few crystals stay while it's still slow
          z.chill = Math.max(z.chill, 1.2);
          this.uncrust(z);
          this.crust(z, 5);
          fx.burst(z.pos.clone().setY(1), 16, { speed: 2, up: 1, colors: ICE, size: [0.05, 0.1], life: [0.3, 0.6], grav: 8 });
          sfx.shatter(0.25);
        }
      }
      if (z.chill > 0) {
        z.chill -= dt;
        if (Math.random() < 0.45) fx.spawn(z.pos.x + rand(-0.3, 0.3), rand(0.3, 1.6) * z.scale, z.pos.z + rand(-0.3, 0.3), 0, rand(-0.3, 0.1), 0, rand(0.05, 0.1), rand(0.4, 0.9), pick(ICE), 0, 1);
        if (z.chill <= 0 && !(z.frozen > 0)) {
          z.chillStacks = 0;
          this.uncrust(z);
        }
      }
      if (z.shock > 0) {
        z.shock -= dt;
        // locked up: twitching and spitting sparks
        z.P.torso.pivot.rotation.z += rand(-0.18, 0.18);
        z.P.head.pivot.rotation.x += rand(-0.3, 0.3);
        if (Math.random() < 0.5) {
          z.root.updateMatrixWorld(true);
          const t = z.P.torso.mesh.getWorldPosition(_v);
          fx.spawn(t.x + rand(-0.25, 0.25), t.y + rand(-0.3, 0.4), t.z + rand(-0.25, 0.25), rand(-2, 2), rand(-1, 2), rand(-2, 2), rand(0.04, 0.08), rand(0.08, 0.2), pick(ZAP), 4, 3);
          // little arcs crawling over the body
          if (Math.random() < 0.25) {
            z.P.head.mesh.getWorldPosition(_a);
            const legs = Math.random() < 0.5 ? z.P.legLL || z.P.legL : z.P.legLR || z.P.legR;
            if (legs) this.bolt(_a, legs.mesh.getWorldPosition(_b), 0.1, false);
          }
        }
      }
    }

    // burning corpses
    for (let i = this.pyres.length - 1; i >= 0; i--) {
      const p = this.pyres[i];
      p.t -= dt;
      if (p.t <= 0 || p.rd.removed) {
        this.pyres.splice(i, 1);
        continue;
      }
      const k = Math.min(1, p.t / 1.5);
      for (const part of p.rd.parts) {
        if (!part.body || part.destroyed || Math.random() > 0.35 * k) continue;
        const b = part.body.position;
        fx.spawn(b.x + rand(-0.12, 0.12), b.y + 0.05, b.z + rand(-0.12, 0.12), rand(-0.2, 0.2), rand(0.8, 2), rand(-0.2, 0.2), rand(0.09, 0.2), rand(0.25, 0.5), pick(PAL.fire), -1, 2);
      }
    }

    // fuses
    for (let i = this.bombs.length - 1; i >= 0; i--) {
      const b = this.bombs[i];
      b.t += dt;
      const left = b.fuse - b.t;
      b.blink.visible = Math.sin(b.t * (14 + 40 * (b.t / b.fuse))) > 0;
      b.mesh.getWorldPosition(_v);
      if (Math.random() < 0.7) fx.spawn(_v.x, _v.y + 0.05, _v.z, rand(-1, 1), rand(0.5, 2), rand(-1, 1), rand(0.02, 0.05), rand(0.1, 0.25), pick(PAL.spark), 6, 2);
      b.beep -= dt;
      if (b.beep <= 0 && left > 0.1) {
        b.beep = Math.max(0.09, left * 0.28);
        sfx.beep(distVol(_v.distanceTo(g.player.pos), 35));
      }
      let root = b.mesh;
      while (root.parent) root = root.parent;
      if (left <= 0 || root !== g.scene) {
        const pos = _v.clone();
        if (pos.y < 0.1) pos.y = 0.1;
        b.mesh.removeFromParent();
        const si = g.arrows.stuck.indexOf(b.stuck);
        if (si >= 0) g.arrows.stuck.splice(si, 1);
        if (b.stuck.pin) b.stuck.pin.rd.unpin(b.stuck.pin.c);
        this.bombs.splice(i, 1);
        this.explode(pos, b.perks, b.dmg);
      }
    }

    // fire / frost on the ground
    for (let i = this.patches.length - 1; i >= 0; i--) {
      const p = this.patches[i];
      p.t -= dt;
      if (p.t <= 0) {
        this.patches.splice(i, 1);
        continue;
      }
      // emission per second, so the density doesn't depend on frame rate
      p.acc += dt * p.r * p.r * (p.kind === 'fire' ? 55 : 28) * Math.min(1, p.t / 1.2);
      for (; p.acc >= 1; p.acc--) {
        const a = rand(0, 6.283), r = Math.sqrt(Math.random()) * p.r;
        const x = p.x + Math.cos(a) * r, z = p.z + Math.sin(a) * r;
        if (p.kind === 'fire') fx.spawn(x, 0.05, z, rand(-0.2, 0.2), rand(0.8, 2.2), rand(-0.2, 0.2), rand(0.1, 0.22), rand(0.25, 0.6), pick(PAL.fire), -1, 2);
        else fx.spawn(x, 0.06, z, rand(-0.2, 0.2), rand(0.05, 0.3), rand(-0.2, 0.2), rand(0.07, 0.15), rand(0.5, 1), pick(Math.random() < 0.6 ? ICE : FROST_MIST), 0, 1.5);
      }
      p.tick -= dt;
      if (p.tick > 0) continue;
      p.tick = 0.4;
      for (const z of g.zombies) {
        if (!z.alive || Math.hypot(z.pos.x - p.x, z.pos.z - p.z) > p.r + z.radius) continue;
        if (p.kind === 'fire') this.ignite(z, p.dmg * 0.6);
        else {
          z.chill = Math.max(z.chill || 0, 1.5);
          this.crust(z, 5);
        }
      }
    }

    // lightning strands flicker out
    for (let i = this.bolts.length - 1; i >= 0; i--) {
      const b = this.bolts[i];
      b.t += dt;
      b.jit -= dt;
      if (b.jit <= 0) {
        b.jit = 0.035;
        this.jitter(b);
      }
      if (b.t >= b.life) this.bolts.splice(i, 1);
    }
    this.drawBolts();

    // blast shockwaves
    for (let i = this.rings.length - 1; i >= 0; i--) {
      const r = this.rings[i];
      r.t += dt;
      const k = r.t / r.life;
      if (k >= 1) {
        r.mesh.removeFromParent();
        r.mesh.material.dispose();
        this.rings.splice(i, 1);
        continue;
      }
      r.mesh.scale.setScalar(0.4 + r.r * (1 - (1 - k) ** 3));
      r.mesh.material.opacity = 0.9 * (1 - k);
    }

    this.updateMotes(dt);
  }

  /** Tiny sparks drifting off a perked bow, in its perks' colours. */
  updateMotes(dt) {
    const g = this.game, p = g.player, bow = g.bow;
    if (!bow.perks.length || !p.alive) return;
    const holder = p.weaponId === 'bow' && p.bow.group.visible ? p.bow : p.slung.visible ? p.slungBow : null;
    if (!holder) return;
    this.moteT -= dt;
    const colors = perkColors(bow);
    while (this.moteT <= 0) {
      this.moteT += 0.03;
      holder.limbPoint(rand(-1, 1), _v);
      g.fx.spawn(_v.x, _v.y, _v.z, rand(-0.2, 0.2), rand(0.3, 0.8), rand(-0.2, 0.2), rand(0.03, 0.06), rand(0.35, 0.8), new THREE.Color(pick(colors)), 0, 1.5);
    }
    // the light breathes and flickers in the perk colours
    const L = p.bowLight;
    if (L) {
      this.glowT = (this.glowT || 0) + dt;
      L.intensity = 1.8 + Math.sin(this.glowT * 3) * 0.5 + (Math.random() < 0.05 ? 1.2 : 0);
      if (colors.length > 1 && Math.random() < dt * 1.5) L.color.set(pick(colors));
    }
  }

  clear() {
    for (const r of this.rings) r.mesh.removeFromParent();
    this.rings.length = 0;
    this.boltMesh.count = 0;
    this.bombs.length = this.bolts.length = this.patches.length = this.pyres.length = 0;
  }
}
