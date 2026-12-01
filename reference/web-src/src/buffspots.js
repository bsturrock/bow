import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { mat } from './rig.js';
import { glowMat } from './props.js';
import { textPlate, candle } from './maps/hm-kit.js';
import { BUFFS } from './buffs.js';
import { sfx, distVol } from './audio.js';

// Where buffs are bought. The sandbox has plain tonic cabinets that work from the start; Hallowmere
// has wayside shrines to the Mended, asleep (a monk's saint carved over each) until she wakes them.

const GESTURE_T = 1.2;
const TEAL = '#5ff2e0';
const MENDED = {
  shepherd: 'THE LAME SHEPHERD',
  widow: 'THE WIDOW',
  woodcutter: 'THE WOODCUTTER',
  girl: 'THE DROWNED GIRL',
};

/** Boxes, cylinders etc. gathered per colour and merged into one mesh each (a handful of draw calls per prop). */
function kit(parent) {
  const by = new Map();
  const e = new THREE.Euler(), mtx = new THREE.Matrix4();
  const put = (geo, x, y, z, color, rot) => {
    if (rot) geo.applyMatrix4(mtx.makeRotationFromEuler(e.set(...rot)));
    geo.translate(x, y, z);
    if (!by.has(color)) by.set(color, []);
    by.get(color).push(geo.index ? geo.toNonIndexed() : geo);
  };
  return {
    box: (w, h, d, x, y, z, color, rot) => put(new THREE.BoxGeometry(w, h, d), x, y, z, color, rot),
    cyl: (rt, rb, h, seg, x, y, z, color, rot) => put(new THREE.CylinderGeometry(rt, rb, h, seg), x, y, z, color, rot),
    geo: put,
    flush(material = mat) {
      const out = [];
      for (const [color, list] of by) {
        const m = new THREE.Mesh(mergeGeometries(list), typeof color === 'string' ? material(color) : color);
        m.castShadow = m.receiveShadow = true;
        parent.add(m);
        out.push(m);
      }
      by.clear();
      return out;
    },
  };
}

/** A small carved figure (about 0.6 m) standing at the origin of its own group, facing +z. */
function figure(kind, color) {
  const g = new THREE.Group();
  const k = kit(g);
  const girl = kind === 'girl', wood = kind === 'woodcutter';
  const s = girl ? 0.85 : 1;
  k.cyl(0.07 * s, (wood ? 0.16 : 0.13) * s, 0.42 * s, 7, 0, 0.21 * s, 0, color); // robe
  k.geo(new THREE.SphereGeometry(0.075 * s, 7, 5), 0, 0.5 * s, 0, color); // head
  if (kind === 'saint') {
    k.box(0.06, 0.1, 0.06, 0, 0.36, 0.08, color); // hands at prayer
    k.geo(new THREE.TorusGeometry(0.1, 0.014, 4, 12), 0, 0.53, -0.05, color); // halo
  } else if (kind === 'shepherd') {
    k.cyl(0.012, 0.012, 0.62, 4, 0.13, 0.31, 0.04, color); // crook
    k.geo(new THREE.TorusGeometry(0.045, 0.012, 4, 8, Math.PI), 0.085, 0.62, 0.04, color);
    k.box(0.05, 0.16, 0.05, 0.1, 0.32, 0.05, color, [0, 0, 0.9]); // hand on it
  } else if (kind === 'widow') {
    k.geo(new THREE.ConeGeometry(0.11, 0.3, 7), 0, 0.5, -0.01, color); // veil over the head
    k.box(0.14, 0.05, 0.05, 0, 0.3, 0.09, color); // hands folded at the waist
  } else if (wood) {
    k.cyl(0.012, 0.012, 0.42, 4, 0.1, 0.42, -0.02, color, [0, 0, -0.7]); // axe over the shoulder
    k.box(0.04, 0.1, 0.09, 0.22, 0.56, -0.02, color, [0, 0, -0.7]);
  } else if (girl) {
    k.box(0.04, 0.2, 0.04, -0.08, 0.5, 0.02, color, [0, 0, 0.35]); // arms raised
    k.box(0.04, 0.2, 0.04, 0.08, 0.5, 0.02, color, [0, 0, -0.35]);
    k.box(0.11, 0.2, 0.04, 0, 0.36, -0.05, color); // long wet hair down the back
  }
  k.flush();
  return g;
}

export class BuffSpot {
  /** spec: { id, x, z, rot, saint?, low? } (saint makes it a shrine to that one of the Mended). */
  constructor(map, spec, asleep) {
    this.map = map;
    this.game = map.game;
    this.id = spec.id;
    this.def = BUFFS[spec.id];
    this.shrine = !!spec.saint;
    this.saint = spec.saint;
    this.x = spec.x;
    this.z = spec.z;
    this.rot = spec.rot || 0;
    this.awake = !(asleep && this.shrine);
    this.crack = -1; // seconds into cracking open (-1: not cracking)
    this.wakeIn = -1;
    this.flare = 0;
    this.t = Math.random() * 10;
    this.debris = [];
    const g = (this.group = new THREE.Group());
    g.position.set(spec.x, 0, spec.z);
    g.rotation.y = this.rot;
    map.scene.add(g);
    const hw = this.shrine ? 0.45 : 0.5, hd = this.shrine ? 0.36 : 0.26;
    if (this.shrine) this.buildShrine(!!spec.low);
    else this.buildCabinet();
    // footprint collider (axis-aligned around the turned box)
    const c = Math.abs(Math.cos(this.rot)), s = Math.abs(Math.sin(this.rot));
    const ex = hw * c + hd * s, ez = hw * s + hd * c;
    map.world.box(spec.x - ex, spec.x + ex, spec.z - ez, spec.z + ez, this.shrine ? 2.4 : 1.8, this.shrine ? 'stone' : 'wood');
    // the place to stand, in front
    const f = this.local(0, 0, 0.95);
    this.front = f;
    this.spot = this.game.interact.addSpot({ x: f.x, z: f.z, r: 1.5, label: (gm) => this.label(gm), use: (gm) => this.use(gm) });
  }

  local(x, y, z) {
    return new THREE.Vector3(x, y, z).applyAxisAngle(new THREE.Vector3(0, 1, 0), this.rot).add(this.group.position);
  }

  get title() {
    return this.shrine ? MENDED[this.saint] : `${this.def.name.toUpperCase()} TONIC`;
  }

  // ------------------------------------------------------------------ models
  buildCabinet() {
    const g = this.group, k = kit(g), col = this.def.color;
    const W = '#6a4630', D = '#3e2818';
    for (const sx of [-0.4, 0.4]) for (const sz of [-0.18, 0.18]) k.box(0.07, 0.16, 0.07, sx, 0.08, sz, D);
    k.box(0.92, 1.4, 0.05, 0, 0.86, -0.21, D); // back
    for (const sx of [-0.435, 0.435]) k.box(0.05, 1.4, 0.47, sx, 0.86, 0, W); // sides
    k.box(1.0, 0.08, 0.54, 0, 1.6, 0, W); // top
    k.box(0.92, 0.06, 0.47, 0, 0.19, 0, W); // floor
    for (const y of [0.62, 1.06]) k.box(0.84, 0.035, 0.42, 0, y, 0, D); // shelves
    k.box(1.0, 0.2, 0.05, 0, 1.74, 0.2, D); // crown
    // glazed doors: frames, then the glass
    for (const sx of [-0.21, 0.21]) {
      k.box(0.03, 1.36, 0.03, sx - 0.2, 0.88, 0.235, W);
      k.box(0.03, 1.36, 0.03, sx + 0.2, 0.88, 0.235, W);
      for (const y of [0.22, 1.54]) k.box(0.42, 0.03, 0.03, sx, y, 0.235, W);
    }
    k.box(0.04, 0.06, 0.04, -0.04, 0.88, 0.26, '#b8923a'); // brass catch
    k.flush();
    const glass = new THREE.Mesh(new THREE.PlaneGeometry(0.82, 1.3), new THREE.MeshBasicMaterial({ color: '#cfe8f0', transparent: true, opacity: 0.12, depthWrite: false }));
    glass.position.set(0, 0.88, 0.235);
    g.add(glass);
    // bottles in the buff's colour, three shelves of them
    const bottle = mergeGeometries([new THREE.CylinderGeometry(0.06, 0.068, 0.24, 7).translate(0, 0.12, 0).toNonIndexed(), new THREE.CylinderGeometry(0.022, 0.026, 0.09, 5).translate(0, 0.285, 0).toNonIndexed()]);
    this.bottleMat = glowMat(col, 1);
    const spots = [];
    for (const y of [0.22, 0.64, 1.08]) for (const x of [-0.3, -0.1, 0.1, 0.3]) spots.push([x + (Math.random() - 0.5) * 0.03, y, 0.05 + (Math.random() - 0.5) * 0.1]);
    this.bottles = new THREE.InstancedMesh(bottle, this.bottleMat, spots.length);
    const o = new THREE.Object3D();
    spots.forEach(([x, y, z], i) => {
      o.position.set(x, y, z);
      o.scale.setScalar(0.85 + Math.random() * 0.3);
      o.updateMatrix();
      this.bottles.setMatrixAt(i, o.matrix);
    });
    this.bottleCount = spots.length;
    g.add(this.bottles);
    const name = this.def.name.toUpperCase();
    const plate = textPlate(name, 0.96, 0.17, { bg: '#22160e', fg: col, font: `bold ${name.length > 9 ? 54 : 70}px Georgia, serif`, glow: col });
    plate.position.set(0, 1.74, 0.226);
    g.add(plate);
    this.pool = this.groundGlow(col, 0.95, 0.28);
  }

  buildShrine(low) {
    const g = this.group, k = kit(g);
    const ST = '#5d5b54', DK = '#46443e', y0 = low ? 0.22 : 1.1; // niche sill height
    k.box(0.9, 0.24, 0.72, 0, 0.12, 0, DK); // plinth
    if (!low) k.box(0.52, y0 - 0.24, 0.42, 0, (y0 + 0.24) / 2, -0.04, ST); // shaft
    // the niche: back, sides, sill and lintel, open to the front
    k.box(0.8, 0.12, 0.62, 0, y0 + 0.06, 0, ST);
    k.box(0.8, 0.86, 0.1, 0, y0 + 0.55, -0.26, ST);
    for (const sx of [-0.35, 0.35]) k.box(0.1, 0.86, 0.62, sx, y0 + 0.55, 0, ST);
    k.box(0.86, 0.12, 0.66, 0, y0 + 1.03, 0, ST);
    k.geo(new THREE.ConeGeometry(0.66, 0.36, 4), 0, y0 + 1.27, 0, DK, [0, Math.PI / 4, 0]); // little pitched cap
    k.flush();
    // her teal, behind the figure: dark until the shrine wakes
    this.backMat = glowMat(TEAL, 0);
    this.backMat.color.set('#2a2e2c');
    const back = new THREE.Mesh(new THREE.PlaneGeometry(0.58, 0.78), this.backMat);
    back.position.set(0, y0 + 0.52, -0.205);
    g.add(back);
    // the Mended one underneath, and the monks' saint carved over it
    this.mended = figure(this.saint, '#6f8a83');
    this.mended.position.set(0, y0 + 0.12, -0.08);
    this.mended.visible = this.awake;
    g.add(this.mended);
    this.saintFig = figure('saint', '#9a968a');
    this.saintFig.position.set(0, y0 + 0.12, 0.06);
    this.saintFig.visible = !this.awake;
    g.add(this.saintFig);
    this.flame = candle(g, -0.24, 0.2, 0.18, y0 + 0.12);
    this.flame.visible = this.awake;
    this.y0 = y0;
    this.pool = this.groundGlow(TEAL, 1.2, this.awake ? 0.35 : 0);
    if (this.awake) this.backMat.emissiveIntensity = 0.8;
  }

  groundGlow(color, r, opacity) {
    const m = new THREE.Mesh(new THREE.CircleGeometry(r, 20), new THREE.MeshBasicMaterial({ color, transparent: true, opacity, blending: THREE.AdditiveBlending, depthWrite: false }));
    m.rotation.x = -Math.PI / 2;
    m.position.set(0, 0.03, 0.55);
    m.renderOrder = 1;
    this.group.add(m);
    m.userData.base = opacity;
    return m;
  }

  // ------------------------------------------------------------------ interaction
  label(g) {
    if (g.player.gesture) return null;
    if (!this.awake) return this.crack >= 0 || this.wakeIn >= 0 ? null : '<span class="dim">THE OLD ONES DO NOT FAVOUR YOU</span>';
    const b = g.buffs, name = this.def.name.toUpperCase();
    if (b.has(this.id)) return `${name} · <span class="dim">yours</span>`;
    const cost = b.cost(this.id);
    if (cost == null) return `${name} · <span class="dim">${this.shrine ? 'she will not answer again' : 'the bottle is empty'}</span>`;
    const what = this.shrine ? `${this.def.name}: ${this.def.desc}` : this.def.desc;
    return `${this.title} · ${what} <b class="${g.points >= cost ? '' : 'poor'}">${cost}</b>`;
  }

  use(g) {
    const b = g.buffs, cost = this.awake ? b.cost(this.id) : null;
    if (cost == null || g.points < cost || g.player.gesture) return g.denyPrompt();
    g.points -= cost;
    sfx.buy();
    b.grant(this.id, { quiet: true }); // it's yours from the moment you pay, even if the gesture gets interrupted
    const p = g.player;
    p.facing = Math.atan2(this.x - p.pos.x, this.z - p.pos.z);
    g.mouseDown = g.aimDown = false;
    g.interact.interrupt();
    p.gesture = {
      kind: this.shrine ? 'kneel' : 'drink',
      t: 0,
      dur: GESTURE_T,
      done: () => g.popup(this.def.name.toUpperCase(), 'name', this.def.color),
    };
    this.flare = 1;
    if (this.shrine) sfx.choir(1.6, 0.35);
    else {
      sfx.clack(0.6);
      // one bottle fewer on the shelf
      if (this.bottleCount > 1) this.bottles.count = --this.bottleCount;
    }
    const c = this.local(0, this.shrine ? this.y0 + 0.5 : 0.9, 0.3);
    g.fx.burst(c, 24, { speed: 1.6, up: 1.4, colors: [new THREE.Color(this.shrine ? TEAL : this.def.color), new THREE.Color('#ffffff')], size: [0.03, 0.06], life: [0.5, 1.1], drag: 2.5 });
  }

  /** Crack the saint off and light her candle; `instant` skips the show. */
  wake(instant = false) {
    if (this.awake || this.crack >= 0) return;
    if (instant) return this.finishWake();
    this.crack = 0;
  }

  finishWake() {
    this.awake = true;
    this.crack = -1;
    this.wakeIn = -1;
    this.saintFig.visible = false;
    this.mended.visible = true;
    this.flame.visible = true;
    this.backMat.color.set('#1e3a36');
    this.backMat.emissiveIntensity = 0.8;
    this.pool.userData.base = 0.35;
  }

  /** The saint breaks into pieces that fall out of the niche. */
  breakSaint() {
    const g = this.game, sc = this.map.scene;
    const pieces = [];
    this.saintFig.updateWorldMatrix(true, true);
    this.saintFig.traverse((o) => o.isMesh && pieces.push(o));
    const fwd = new THREE.Vector3(Math.sin(this.rot), 0, Math.cos(this.rot));
    const chip = new THREE.BoxGeometry(0.07, 0.06, 0.05);
    for (let i = 0; i < 9; i++) {
      const m = new THREE.Mesh(chip, mat('#9a968a'));
      m.position.copy(this.local((Math.random() - 0.5) * 0.2, this.y0 + 0.15 + Math.random() * 0.4, 0.1));
      sc.add(m);
      pieces.push(m);
    }
    for (const m of pieces) {
      if (m.parent !== sc) sc.attach(m);
      const v = fwd.clone().multiplyScalar(1 + Math.random() * 1.6).add(new THREE.Vector3((Math.random() - 0.5) * 1.6, 0.8 + Math.random() * 1.5, (Math.random() - 0.5) * 1.6));
      this.debris.push({ m, v, w: new THREE.Vector3(Math.random() * 8 - 4, Math.random() * 8 - 4, Math.random() * 8 - 4), t: 0 });
    }
    const c = this.local(0, this.y0 + 0.4, 0.15);
    g.fx.burst(c, 30, { speed: 1.8, up: 0.6, colors: [new THREE.Color('#8a867c'), new THREE.Color('#5d5b54')], size: [0.04, 0.1], life: [0.6, 1.4], drag: 2, grav: -2 });
    g.fx.burst(c, 30, { speed: 2.4, up: 1.6, colors: [new THREE.Color(TEAL), new THREE.Color('#ffffff')], size: [0.03, 0.06], life: [0.5, 1.2], drag: 2 });
    g.fx.flash(c, TEAL, 14, 0.5);
    const v = distVol(Math.hypot(g.player.pos.x - this.x, g.player.pos.z - this.z), 40);
    sfx.shatter(0.5 * v);
    sfx.dirt(0.8 * v);
  }

  update(dt) {
    this.t += dt;
    this.flare = Math.max(0, this.flare - dt * 1.4);
    if (this.wakeIn >= 0) {
      this.wakeIn -= dt;
      if (this.wakeIn < 0) this.wake();
    }
    if (this.crack >= 0) {
      const c0 = this.crack;
      this.crack += dt;
      // a tremor, then it breaks
      if (this.crack < 0.6) this.saintFig.position.x = Math.sin(this.crack * 70) * 0.012 * (this.crack / 0.6);
      if (c0 < 0.6 && this.crack >= 0.6) {
        this.breakSaint();
        this.mended.visible = true;
      }
      if (this.crack >= 0.6) {
        const k = Math.min(1, (this.crack - 0.6) / 0.8);
        this.backMat.emissiveIntensity = 0.8 * k;
        this.pool.material.opacity = 0.35 * k;
        if (k >= 1) {
          this.finishWake();
          this.flare = 1;
        }
      }
    }
    // falling bits of saint: bounce once, lie a while, sink away
    for (let i = this.debris.length - 1; i >= 0; i--) {
      const d = this.debris[i];
      d.t += dt;
      if (d.m.position.y > 0.04 || d.v.y > 0) {
        d.v.y -= 9.8 * dt;
        d.m.position.addScaledVector(d.v, dt);
        d.m.rotation.x += d.w.x * dt;
        d.m.rotation.z += d.w.z * dt;
        if (d.m.position.y < 0.04) {
          d.m.position.y = 0.04;
          d.v.multiplyScalar(0.3);
          d.v.y = Math.abs(d.v.y) > 0.6 ? Math.abs(d.v.y) : 0;
          d.w.multiplyScalar(0.4);
        }
      } else if (d.t > 6) {
        d.m.position.y -= dt * 0.05;
        if (d.t > 8) {
          d.m.removeFromParent();
          this.debris.splice(i, 1);
        }
      }
    }
    // living glow
    if (this.awake) {
      const f = this.flare;
      if (this.shrine) {
        this.backMat.emissiveIntensity = 0.75 + Math.sin(this.t * 1.7) * 0.1 + f * 1.5;
        this.flame.scale.y = 1 + Math.sin(this.t * 11) * 0.15 + Math.random() * 0.08;
      } else this.bottleMat.emissiveIntensity = 0.95 + Math.sin(this.t * 2.3) * 0.1 + f * 1.4;
      this.pool.material.opacity = this.pool.userData.base * (0.85 + Math.sin(this.t * 1.3) * 0.15) + f * 0.3;
    }
  }
}

export function buildBuffSpots(map, specs = [], asleep = false) {
  const b = map.game.buffs;
  for (const s of specs) b.spots.push(new BuffSpot(map, s, asleep));
}
