import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { geoBox, mat } from './rig.js';
import { applyOcclusionFade } from './world.js';
import { glowMat } from './props.js';

// Enterable buildings. Each one is authored in local coordinates (front door on +z) and turned in
// quarter steps so colliders stay axis-aligned. Meshes are staged, then merged per material so a
// whole building costs a handful of draw calls.
//
// Nav note: the zombie flow field runs on a 1 m grid with cell centres on half-integers, so every
// doorway is centred on a world half-integer (e.g. z = -4.5) and is at least 0.9 m wide.

const Q = Math.PI / 2;

// walls (and anything tall) dither away around the hunter like the canopy does
const fadeCache = new Map();
function fadeMat(color) {
  let m = fadeCache.get(color);
  if (!m) fadeCache.set(color, (m = applyOcclusionFade(new THREE.MeshLambertMaterial({ color, flatShading: true }))));
  return m;
}

function signMaterial(text, bg = '#3a2a1a', fg = '#e8d8b0') {
  const c = document.createElement('canvas');
  c.width = 512;
  c.height = 112;
  const x = c.getContext('2d');
  x.fillStyle = bg;
  x.fillRect(0, 0, 512, 112);
  x.strokeStyle = 'rgba(0,0,0,.45)';
  x.lineWidth = 8;
  x.strokeRect(6, 6, 500, 100);
  x.fillStyle = fg;
  x.font = 'bold 54px Georgia, serif';
  x.textAlign = 'center';
  x.textBaseline = 'middle';
  x.fillText(text, 256, 60);
  const tex = new THREE.CanvasTexture(c);
  tex.colorSpace = THREE.SRGBColorSpace;
  return new THREE.MeshLambertMaterial({ map: tex });
}

export const win = (at, w, o = {}) => ({ kind: 'window', at, w, ...o });
export const door = (at, w, o = {}) => ({ kind: 'door', at, w, ...o });

export class Building {
  constructor(map, name, x, z, turns = 0, o = {}) {
    this.map = map;
    this.world = map.world;
    this.name = name;
    this.x = x;
    this.z = z;
    this.turns = ((turns % 4) + 4) % 4;
    this.wallH = o.wallH ?? 2.7;
    this.wallColor = o.wall ?? '#5f4630';
    this.seamColor = o.seam ?? '#4a3523';
    this.trimColor = o.trim ?? '#3a281a';
    this.root = new THREE.Group();
    this.root.position.set(x, 0, z);
    this.root.rotation.y = this.turns * Q;
    map.scene.add(this.root);
    this.stage = { solid: [], fade: [], roof: [] };
    this.rooms = []; // interior rects (world): roof hides while the hunter is inside
    this.areas = []; // footprint rects (world): keeps grass, rocks, trees and spawns out
    this.walls = []; // wall rects (world) for the minimap
    this.spots = []; // machete anchors
    this.roofMats = new Map();
    this.roofOpacity = 1;
    this.inside = false;
  }

  // ------------------------------------------------------------ coordinates
  /** local (x, z) -> world [x, z] */
  w(lx, lz) {
    const c = [1, 0, -1, 0][this.turns], s = [0, 1, 0, -1][this.turns];
    return [this.x + lx * c + lz * s, this.z - lx * s + lz * c];
  }
  rect(x0, z0, x1, z1) {
    const [ax, az] = this.w(x0, z0), [bx, bz] = this.w(x1, z1);
    return [Math.min(ax, bx), Math.max(ax, bx), Math.min(az, bz), Math.max(az, bz)];
  }
  collide(x0, z0, x1, z1, h, kind = 'building') {
    const [a, b, c, d] = this.rect(x0, z0, x1, z1);
    return this.world.box(a, b, c, d, h, kind);
  }
  room(x0, z0, x1, z1) {
    this.rooms.push(this.rect(x0, z0, x1, z1));
    this.area(x0, z0, x1, z1);
  }
  area(x0, z0, x1, z1) {
    this.areas.push(this.rect(x0, z0, x1, z1));
  }

  // ------------------------------------------------------------ meshes
  matFor(layer, color) {
    if (layer === 'fade') return fadeMat(color);
    if (layer === 'roof') {
      let m = this.roofMats.get(color);
      if (!m) this.roofMats.set(color, (m = applyOcclusionFade(new THREE.MeshLambertMaterial({ color, flatShading: true, transparent: true }), { aim: false })));
      return m;
    }
    return mat(color);
  }
  add(layer, geo, x, y, z, color, { rot, material } = {}) {
    const m = new THREE.Mesh(geo, material || this.matFor(layer, color));
    m.position.set(x, y, z);
    if (rot) m.rotation.set(...rot);
    this.stage[layer].push(m);
    return m;
  }
  box(layer, w, h, d, x, y, z, color, o) {
    return this.add(layer, geoBox(w, h, d), x, y, z, color, o);
  }
  cyl(layer, rt, rb, h, seg, x, y, z, color, o) {
    return this.add(layer, new THREE.CylinderGeometry(rt, rb, h, seg), x, y, z, color, o);
  }
  glow(w, h, d, x, y, z, color, k = 1) {
    return this.box('solid', w, h, d, x, y, z, null, { material: glowMat(color, k) });
  }
  /** Box that also blocks movement (footprint collider, local axis-aligned). */
  solid(w, h, d, x, y, z, color, { layer = 'solid', kind = 'prop' } = {}) {
    this.box(layer, w, h, d, x, y, z, color);
    this.collide(x - w / 2, z - d / 2, x + w / 2, z + d / 2, y + h / 2, kind);
  }
  /** Leaning board or door leaf from a hinge point toward a direction (local yaw). */
  leaf(hx, hz, yaw, len, h, color, thick = 0.06) {
    const dx = Math.sin(yaw), dz = Math.cos(yaw);
    this.box('fade', thick, h, len, hx + (dx * len) / 2, h / 2 + 0.03, hz + (dz * len) / 2, color, { rot: [0, yaw, 0] });
  }
  post(x, z, h = this.wallH + 0.05, s = 0.3) {
    this.box('fade', s, h, s, x, h / 2, z, this.trimColor);
  }
  floor(x0, z0, x1, z1, color, seam, alongX = true) {
    const w = x1 - x0, d = z1 - z0, cx = (x0 + x1) / 2, cz = (z0 + z1) / 2;
    this.box('solid', w, 0.06, d, cx, -0.022, cz, color);
    if (!seam) return;
    if (alongX) for (let z = z0 + 0.45; z < z1 - 0.1; z += 0.45) this.box('solid', w, 0.004, 0.025, cx, 0.009, z, seam);
    else for (let x = x0 + 0.45; x < x1 - 0.1; x += 0.45) this.box('solid', 0.025, 0.004, d, x, 0.009, cz, seam);
  }

  // ------------------------------------------------------------ walls
  wallX(z, x0, x1, ops = [], o) {
    this.wall(true, z, x0, x1, ops, o);
  }
  wallZ(x, z0, z1, ops = [], o) {
    this.wall(false, x, z0, z1, ops, o);
  }
  /** Wall along one local axis with door / window openings. Windows block walking, not arrows. */
  wall(alongX, c, a0, a1, ops, { t = 0.22, h = this.wallH, color = this.wallColor } = {}) {
    const piece = (s0, s1, y0, y1, col, depth = t, off = 0) => {
      const len = s1 - s0;
      if (len < 0.005 || y1 - y0 < 0.005) return;
      const m = (s0 + s1) / 2, my = (y0 + y1) / 2;
      if (alongX) this.box('fade', len, y1 - y0, depth, m, my, c + off, col);
      else this.box('fade', depth, y1 - y0, len, c + off, my, m, col);
    };
    const solid = (s0, s1, y0, y1, collH) => {
      if (s1 - s0 < 0.005) return;
      piece(s0, s1, y0, y1, color);
      for (let y = 0.5; y < y1 - 0.1; y += 0.5) if (y > y0 + 0.08) for (const sg of [-1, 1]) piece(s0, s1, y - 0.03, y + 0.03, this.seamColor, 0.02, sg * (t / 2 + 0.008));
      if (collH > 0) {
        if (alongX) this.collide(s0, c - t / 2, s1, c + t / 2, collH);
        else this.collide(c - t / 2, s0, c + t / 2, s1, collH);
      }
    };
    const trim = this.trimColor, ft = t + 0.06;
    let cur = a0;
    for (const op of [...ops].sort((p, q) => p.at - q.at)) {
      const o0 = op.at - op.w / 2, o1 = op.at + op.w / 2;
      solid(cur, o0, 0, h, h);
      if (op.kind === 'window') {
        const sill = op.sill ?? 0.95, head = op.head ?? 2.0;
        solid(o0, o1, 0, sill, sill);
        solid(o0, o1, head, h, 0);
        piece(o0 - 0.08, o1 + 0.08, sill - 0.05, sill + 0.03, trim, ft + 0.1);
        piece(o0 - 0.07, o0, sill, head, trim, ft);
        piece(o1, o1 + 0.07, sill, head, trim, ft);
        piece(o0 - 0.07, o1 + 0.07, head, head + 0.07, trim, ft);
        if (!op.broken) {
          piece(op.at - 0.025, op.at + 0.025, sill, head, trim, 0.05);
          piece(o0, o1, (sill + head) / 2 - 0.025, (sill + head) / 2 + 0.025, trim, 0.05);
        }
        if (op.board) piece(o0 - 0.05, o1 + 0.05, sill + 0.25, sill + 0.4, '#6b5236', 0.04, (t / 2 + 0.04) * op.board);
      } else {
        const head = op.head ?? 2.1;
        solid(o0, o1, head, h, 0);
        piece(o0 - 0.08, o0, 0, head, trim, ft);
        piece(o1, o1 + 0.08, 0, head, trim, ft);
        piece(o0 - 0.08, o1 + 0.08, head, head + 0.09, trim, ft);
      }
      cur = o1;
    }
    solid(cur, a1, 0, h, h);
    this.walls.push(alongX ? this.rect(a0, c - t / 2, a1, c + t / 2) : this.rect(c - t / 2, a0, c + t / 2, a1));
  }

  // ------------------------------------------------------------ roofs
  /** Gable roof over a rect; ridge along local x (ridgeX) or z. Gable end triangles included. */
  gable(x0, z0, x1, z1, { ridgeX = true, rise = 1.4, ov = 0.35, color = '#3b3330', shingle = '#2e2724', gableColor = this.wallColor, y = this.wallH } = {}) {
    const [a0, a1, b0, b1] = ridgeX ? [x0, x1, z0, z1] : [z0, z1, x0, x1]; // a = along ridge, b = across
    const half = (b1 - b0) / 2, bm = (b0 + b1) / 2, ang = Math.atan2(rise, half);
    const run = half + ov, L = run / Math.cos(ang) + 0.05, len = a1 - a0 + 2 * ov, am = (a0 + a1) / 2;
    const cy = y + rise - (run * Math.tan(ang)) / 2 + 0.1;
    for (const s of [-1, 1]) {
      const cb = bm + (s * run) / 2;
      if (ridgeX) this.box('roof', len, 0.16, L, am, cy, cb, color, { rot: [s * ang, 0, 0] });
      else this.box('roof', L, 0.16, len, cb, cy, am, color, { rot: [0, 0, -s * ang] });
      // shingle rows down the slope so the roof doesn't read as one flat slab
      for (let v = -L / 2 + 0.3; v < L / 2 - 0.05; v += 0.42) {
        if (ridgeX) {
          const th = s * ang;
          this.box('roof', len, 0.03, 0.07, am, cy + 0.09 * Math.cos(th) - v * Math.sin(th), cb + 0.09 * Math.sin(th) + v * Math.cos(th), shingle, { rot: [th, 0, 0] });
        } else {
          const ph = -s * ang;
          this.box('roof', 0.07, 0.03, len, cb + v * Math.cos(ph) - 0.09 * Math.sin(ph), cy + v * Math.sin(ph) + 0.09 * Math.cos(ph), am, shingle, { rot: [0, 0, ph] });
        }
      }
    }
    if (ridgeX) this.box('roof', len, 0.14, 0.2, am, y + rise + 0.17, bm, this.trimColor);
    else this.box('roof', 0.2, 0.14, len, bm, y + rise + 0.17, am, this.trimColor);
    // gable triangles
    const shape = new THREE.Shape([new THREE.Vector2(b0 - bm, 0), new THREE.Vector2(b1 - bm, 0), new THREE.Vector2(0, rise)]);
    for (const a of [a0, a1]) {
      const g = new THREE.ExtrudeGeometry(shape, { depth: 0.2, bevelEnabled: false });
      if (ridgeX) g.rotateY(-Q).translate(a + 0.1, 0, bm);
      else g.translate(bm, 0, a - 0.1);
      this.add('roof', g, 0, y, 0, gableColor);
    }
  }
  /** Single-slope roof. low: which edge drops ('+z' | '-z' | '+x' | '-x'). */
  shed(x0, z0, x1, z1, { hi, lo, low = '+z', ov = 0.25, color = '#3b3330', layer = 'roof' } = {}) {
    const alongZ = low === '+z' || low === '-z';
    const run = alongZ ? z1 - z0 : x1 - x0, drop = hi - lo, ang = Math.atan2(drop, run);
    const L = (run + 2 * ov) / Math.cos(ang), w = (alongZ ? x1 - x0 : z1 - z0) + 2 * ov;
    const cx = (x0 + x1) / 2, cz = (z0 + z1) / 2, cy = (hi + lo) / 2 + 0.08;
    const sg = low[0] === '+' ? 1 : -1;
    if (alongZ) this.box(layer, w, 0.12, L, cx, cy, cz, color, { rot: [sg * ang, 0, 0] });
    else this.box(layer, L, 0.12, w, cx, cy, cz, color, { rot: [0, 0, -sg * ang] });
  }

  // ------------------------------------------------------------ machete spots
  /** An intentional place the machete can turn up. pose: 'flat' | 'hang' | 'buried'.
   *  stand: open floor beside it (local x, z); the hunter needs a clear line to it to reach. */
  spot(name, x, y, z, pose, yaw, stand) {
    const o = new THREE.Object3D();
    o.position.set(x, y, z);
    if (pose === 'flat') o.rotation.set(0, yaw, -Q); // lying on its side, blade along +x
    else if (pose === 'hang') o.rotation.set(Math.PI, yaw, 0.08); // blade down, flat to the wall
    else o.rotation.set(Math.PI + 0.32, yaw, 0.12); // blade sunk into wood, handle up
    this.root.add(o);
    const [sx, sz] = this.w(stand[0], stand[1]);
    this.spots.push({ name, anchor: o, stand: { x: sx, z: sz } });
  }

  // ------------------------------------------------------------ finish
  bake() {
    for (const [layer, meshes] of Object.entries(this.stage)) {
      const byMat = new Map();
      for (const m of meshes) {
        m.updateMatrix();
        const g = m.geometry.index ? m.geometry.toNonIndexed() : m.geometry.clone();
        g.applyMatrix4(m.matrix);
        for (const k of Object.keys(g.attributes)) if (k !== 'position' && k !== 'normal' && k !== 'uv') g.deleteAttribute(k);
        if (!byMat.has(m.material)) byMat.set(m.material, []);
        byMat.get(m.material).push(g);
        if (!m.geometry.parameters || m.geometry.type !== 'BoxGeometry') m.geometry.dispose();
      }
      const holder = layer === 'roof' ? (this.roof = new THREE.Group()) : this.root;
      if (holder !== this.root) this.root.add(holder);
      for (const [material, geos] of byMat) {
        const mesh = new THREE.Mesh(mergeGeometries(geos, false), material);
        for (const g of geos) g.dispose();
        mesh.castShadow = mesh.receiveShadow = true;
        holder.add(mesh);
      }
    }
    this.stage = null;
    this.root.updateMatrixWorld(true);
    return this;
  }

  /** Lift the roof off while the hunter is inside, or looking in through a doorway from close by. */
  update(dt, px, pz, sees) {
    const inRoom = (x, z) => this.rooms.some((r) => x > r[0] && x < r[1] && z > r[2] && z < r[3]);
    this.inside = inRoom(px, pz);
    const t = this.inside || (sees && this.rooms.length && sees(inRoom)) ? 0 : 1;
    if (this.roofOpacity === t || !this.roof) return;
    this.roofOpacity += (t - this.roofOpacity) * (1 - Math.exp(-dt * 10));
    if (Math.abs(t - this.roofOpacity) < 0.01) this.roofOpacity = t;
    for (const m of this.roofMats.values()) m.opacity = this.roofOpacity;
    this.roof.visible = this.roofOpacity > 0.01;
  }
}

// ======================================================================= the camp

/** Big and roomy: open hall, side office, cramped supply closet, covered porch. Faces the campfire. */
export function rangerStation(map) {
  const b = new Building(map, 'RANGER STATION', 0, -3, 0, { wallH: 2.8, wall: '#5f4630', seam: '#4b3725', trim: '#35261a' });
  b.floor(-7, -3.5, 7, 3.5, '#4a3524', '#3a291c');
  b.floor(-7, 3.5, 7, 5.6, '#56412c', '#433220', false);
  b.area(-7.3, 3.5, 7.3, 5.8);

  b.wallX(3.5, -7, 7, [win(-5.2, 1.2), door(-2, 2.0), win(1.0, 1.2), win(5.5, 0.9, { broken: true })]);
  b.wallX(-3.5, -7, 7, [win(-3.6, 1.6), win(4.6, 1.1)]);
  b.wallZ(-7, -3.5, 3.5, [win(0, 1.4)]);
  b.wallZ(7, -3.5, 3.5, [win(-1.6, 1.1), door(2.5, 1.2)]);
  b.wallZ(2, -3.5, 0.5, [door(-1.5, 1.2)]); // hall | office
  b.wallX(0.5, 2, 7); // office | closet
  b.wallZ(4, 0.5, 3.5, [door(1.6, 1.05)]); // alcove | closet
  for (const [x, z] of [[-7, -3.5], [7, -3.5], [-7, 3.5], [7, 3.5]]) b.post(x, z);
  b.room(-7, -3.5, 7, 3.5);
  b.gable(-7, -3.5, 7, 3.5, { rise: 1.7, ov: 0.4, color: '#5a4b42', shingle: '#43372f' });
  // double doors swung in against the wall
  b.leaf(-3, 3.4, Math.PI + 0.15, 0.95, 2.0, '#4a3220');
  b.leaf(-1, 3.4, Math.PI - 0.15, 0.95, 2.0, '#4a3220');

  // -- hall: wood stove, long table, map board, lockers, antlers, rug
  b.solid(0.8, 0.75, 0.7, -6.3, 0.375, -2.8, '#2a2a2a');
  b.glow(0.4, 0.2, 0.02, -6.3, 0.36, -2.44, '#ff7a2a', 1.3);
  b.cyl('fade', 0.09, 0.09, 3.1, 6, -6.3, 2.3, -2.95, '#2a2a2a');
  b.box('solid', 3.2, 0.08, 1.0, -3.2, 0.76, -0.6, '#6b4a2c');
  for (const [x, z] of [[-4.65, -1.0], [-1.75, -1.0], [-4.65, -0.2], [-1.75, -0.2]]) b.box('solid', 0.09, 0.72, 0.09, x, 0.36, z, '#4a3220');
  b.collide(-4.8, -1.1, -1.6, -0.1, 0.8, 'prop');
  for (const z of [-1.55, 0.35]) {
    b.box('solid', 3.0, 0.07, 0.32, -3.2, 0.44, z, '#5e4128');
    for (const x of [-4.5, -1.9]) b.box('solid', 0.07, 0.42, 0.26, x, 0.21, z, '#4a3220');
    b.collide(-4.7, z - 0.16, -1.7, z + 0.16, 0.45, 'prop');
  }
  b.box('solid', 3.9, 0.003, 2.7, -3.2, 0.0095, -0.6, '#6a2e22');
  b.box('solid', 3.5, 0.003, 2.3, -3.2, 0.0105, -0.6, '#7d4a30');
  // map board: pinned notes and red string
  b.box('fade', 1.9, 1.1, 0.05, -3.4, 1.65, -3.36, '#8a6a44');
  for (const [x, y, r] of [[-4.0, 1.9, 0.1], [-3.4, 1.5, -0.15], [-2.8, 1.85, 0.05], [-3.9, 1.35, 0.2], [-2.75, 1.4, -0.1]]) b.box('fade', 0.26, 0.2, 0.01, x, y, -3.33, '#e8e0cc', { rot: [0, 0, r] });
  b.box('fade', 1.1, 0.02, 0.01, -3.4, 1.7, -3.325, '#b8231c', { rot: [0, 0, -0.38] });
  b.box('fade', 0.9, 0.02, 0.01, -3.35, 1.6, -3.325, '#b8231c', { rot: [0, 0, 0.42] });
  // empty gun rack: the rangers took everything that shoots
  b.box('fade', 1.2, 0.9, 0.05, 0.4, 1.45, -3.36, '#4a3220');
  for (const x of [-0.05, 0.25, 0.55, 0.85]) for (const y of [1.15, 1.75]) b.box('fade', 0.05, 0.05, 0.14, x, y, -3.28, '#2b1d12');
  b.solid(0.5, 1.9, 0.5, 1.6, 0.95, -3.0, '#59604f', { layer: 'fade' });
  b.solid(0.5, 1.9, 0.5, 1.6, 0.95, -2.45, '#4f5646', { layer: 'fade' });
  // antler mount
  b.box('fade', 0.12, 0.3, 0.22, -6.84, 2.05, 2.2, '#d8d0bc');
  for (const s of [-1, 1]) {
    b.box('fade', 0.04, 0.42, 0.04, -6.8, 2.32, 2.2 + s * 0.16, '#cbbf9e', { rot: [s * 0.6, 0, 0] });
    b.box('fade', 0.04, 0.22, 0.04, -6.8, 2.42, 2.2 + s * 0.3, '#cbbf9e', { rot: [-s * 0.3, 0, 0] });
  }
  b.box('solid', 0.18, 0.12, 0.18, -3.2, 2.45, -0.6, '#2a2a2a');
  b.glow(0.12, 0.1, 0.12, -3.2, 2.35, -0.6, '#ffcf7a', 1.1);
  b.solid(0.7, 0.7, 0.7, 2.65, 0.35, 3.0, '#7a5a34');

  // -- office: desk with radio, chair, filing cabinet
  b.box('solid', 1.9, 0.06, 0.8, 4.6, 0.76, -2.95, '#6b4a2c');
  b.box('solid', 0.5, 0.72, 0.74, 3.85, 0.36, -2.95, '#5a3d24');
  b.box('solid', 0.06, 0.72, 0.74, 5.5, 0.36, -2.95, '#5a3d24');
  b.collide(3.65, -3.35, 5.55, -2.55, 0.8, 'prop');
  b.box('solid', 0.55, 0.32, 0.3, 5.15, 0.95, -3.05, '#3a3d36');
  b.glow(0.14, 0.08, 0.01, 5.0, 0.98, -2.895, '#9fffb0', 0.9);
  b.box('solid', 0.02, 0.5, 0.02, 5.35, 1.35, -3.1, '#2a2a2a');
  b.box('solid', 0.3, 0.005, 0.22, 4.55, 0.795, -2.75, '#e8e0cc', { rot: [0, 0.25, 0] });
  b.solid(0.45, 0.45, 0.45, 4.5, 0.225, -2.15, '#4a3220');
  b.box('solid', 0.45, 0.5, 0.06, 4.5, 0.7, -1.95, '#4a3220');
  b.solid(0.6, 1.2, 0.55, 6.55, 0.6, 0.05, '#4d5248', { layer: 'fade' });
  b.spot('ranger desk', 4.05, 0.8, -2.9, 'flat', 0.35, [3.5, -1.9]);

  // -- closet: crammed shelves, barrel, sacks
  b.solid(2.6, 1.9, 0.4, 5.5, 0.95, 0.75, '#4a3220', { layer: 'fade' });
  const cans = ['#8a3a2a', '#c9b27a', '#4d6b8a', '#6b8a4d', '#d0d0c0'];
  for (const y of [0.5, 1.05, 1.6]) for (let i = 0; i < 6; i++) b.box('fade', 0.22, 0.24, 0.22, 4.45 + i * 0.42, y + 0.12, 0.8, cans[(i + y * 7) % 5 | 0]);
  b.cyl('solid', 0.32, 0.3, 0.9, 8, 4.55, 0.45, 3.05, '#6b4a2c');
  b.collide(4.2, 2.7, 4.9, 3.4, 0.9, 'prop');
  b.solid(0.8, 0.45, 0.5, 6.45, 0.22, 1.05, '#9a8a62');

  // -- porch: posts, railings (gap for the steps), shed roof, lamp, firewood, sign
  for (const x of [-6.85, -3.3, -0.7, 3.3, 6.85]) {
    b.box('fade', 0.2, 2.5, 0.2, x, 1.25, 5.45, b.trimColor);
    b.collide(x - 0.1, 5.35, x + 0.1, 5.55, 2.5, 'building');
  }
  for (const [x0, x1] of [[-6.85, -3.3], [-0.7, 6.85]]) {
    b.box('fade', x1 - x0, 0.07, 0.1, (x0 + x1) / 2, 0.92, 5.45, '#4a3220');
    b.box('fade', x1 - x0, 0.06, 0.08, (x0 + x1) / 2, 0.45, 5.45, '#4a3220');
    b.collide(x0, 5.38, x1, 5.52, 0.95, 'prop');
  }
  for (const x of [-6.9, 6.9]) {
    b.box('fade', 0.1, 0.07, 1.95, x, 0.92, 4.48, '#4a3220');
    b.collide(x - 0.06, 3.5, x + 0.06, 5.45, 0.95, 'prop');
  }
  b.shed(-7.2, 3.5, 7.2, 5.6, { hi: 2.75, lo: 2.45, low: '+z', ov: 0.2, color: '#433b36', layer: 'fade' });
  b.glow(0.16, 0.2, 0.16, -2, 2.15, 4.9, '#ffcf7a', 1.4);
  b.box('solid', 0.02, 0.3, 0.02, -2, 2.4, 4.9, '#2a2a2a');
  for (let i = 0; i < 7; i++) b.cyl('solid', 0.11, 0.11, 0.9, 6, 5.0 + (i % 4) * 0.24 + (i >= 4 ? 0.12 : 0), 0.12 + (i >= 4 ? 0.2 : 0), 3.85, '#6b4a2c', { rot: [Q, 0, 0] });
  b.collide(4.85, 3.4, 6.0, 4.3, 0.45, 'prop');
  b.box('solid', 2.4, 0.5, 0.06, -2, 2.95, 5.75, null, { material: signMaterial('RANGER STATION') });
  return b.bake();
}

/** Cramped and cluttered: low ceiling, narrow door, a workroom full of hides and a back bunk room. */
export function trapperShack(map) {
  const b = new Building(map, "TRAPPER'S SHACK", -15.5, 8, 1, { wallH: 2.4, wall: '#5a4a3a', seam: '#463a2c', trim: '#2e2419' });
  b.floor(-3, -3.5, 3, 3.5, '#3f2e20', '#33251a', false);
  b.wallX(3.5, -3, 3, [door(0.5, 1.3), win(-2.1, 0.8, { board: 1 })]);
  b.wallX(-3.5, -3, 3, [win(1.2, 0.8, { sill: 1.1 })]);
  b.wallZ(-3, -3.5, 3.5, [win(-1.8, 0.8, { broken: true })]);
  b.wallZ(3, -3.5, 3.5);
  b.wallX(0, -3, 3, [door(-1.5, 1.1)]); // workroom | bunk room
  for (const [x, z] of [[-3, -3.5], [3, -3.5], [-3, 3.5], [3, 3.5]]) b.post(x, z, 2.45, 0.26);
  b.room(-3, -3.5, 3, 3.5);
  b.gable(-3, -3.5, 3, 3.5, { ridgeX: false, rise: 1.15, ov: 0.3, color: '#525a40', shingle: '#3d4530' });
  b.leaf(1.15, 3.42, -Q * 0.7, 1.2, 1.95, '#4a3828');

  // -- workroom: skinning table, hides, barrels, stretching rack, firewood
  b.box('solid', 2.2, 0.08, 0.75, 1.6, 0.8, 0.55, '#5a4430');
  for (const x of [0.6, 2.6]) for (const z of [0.25, 0.85]) b.box('solid', 0.08, 0.76, 0.08, x, 0.38, z, '#3a2a1c');
  b.collide(0.5, 0.18, 2.7, 0.93, 0.85, 'prop');
  b.box('solid', 0.9, 0.004, 0.5, 1.4, 0.842, 0.55, '#5c140e');
  b.box('solid', 0.25, 0.02, 0.04, 2.2, 0.85, 0.5, '#b9bcc0', { rot: [0, 0.5, 0] });
  b.box('fade', 0.75, 0.95, 0.03, 1.0, 1.6, 0.14, '#6b4e34', { rot: [0, 0, 0.06] });
  b.box('fade', 0.65, 0.85, 0.03, 2.1, 1.55, 0.14, '#8a8478', { rot: [0, 0, -0.1] });
  b.cyl('solid', 0.33, 0.3, 0.9, 8, -2.45, 0.45, 2.95, '#5a3d24');
  b.cyl('solid', 0.3, 0.28, 0.8, 8, -2.5, 0.4, 2.2, '#4a3a2a');
  b.collide(-2.82, 1.88, -2.1, 3.3, 0.9, 'prop');
  for (const x of [2.0, 2.75]) b.box('fade', 0.07, 1.7, 0.07, x, 0.85, 2.8, '#3a2a1c', { rot: [0.12, 0, 0] });
  b.box('fade', 0.85, 1.0, 0.03, 2.38, 1.0, 2.82, '#9a7a52', { rot: [0.12, 0, 0] });
  b.collide(1.9, 2.6, 2.85, 3.05, 1.6, 'prop');
  for (let i = 0; i < 5; i++) b.cyl('solid', 0.09, 0.09, 0.7, 6, -1.35 + (i % 3) * 0.2 + (i >= 3 ? 0.1 : 0), 0.1 + (i >= 3 ? 0.16 : 0), 3.1, '#6b4a2c', { rot: [0, 0, Q] });
  b.collide(-1.7, 2.85, -0.6, 3.35, 0.4, 'prop');
  // traps on the wall
  for (const z of [0.9, 1.6, 2.3]) {
    b.box('fade', 0.05, 0.3, 0.3, 2.86, 1.7, z, '#2b2b2b');
    b.box('fade', 0.06, 0.06, 0.06, 2.84, 1.9, z, '#4a4a4a');
  }
  // machete hooks by the door
  for (const z of [1.32, 1.48]) b.box('fade', 0.12, 0.04, 0.04, -2.84, 1.79, z, '#2b2b2b');
  b.spot('trapper hooks', -2.86, 1.78, 1.4, 'hang', 0, [-2.2, 1.4]);

  // -- bunk room: cot, candle table, shelf of jars, trunk
  b.box('solid', 2.0, 0.25, 0.85, 1.4, 0.3, -2.95, '#4a3828');
  b.box('solid', 1.9, 0.1, 0.8, 1.4, 0.47, -2.95, '#6a3a2a');
  b.box('solid', 0.4, 0.1, 0.55, 2.15, 0.56, -2.95, '#cfc6b0');
  b.collide(0.4, -3.4, 2.4, -2.5, 0.5, 'prop');
  b.box('solid', 0.6, 0.05, 0.55, -0.6, 0.62, -3.05, '#5a4430');
  b.box('solid', 0.06, 0.6, 0.06, -0.6, 0.3, -3.05, '#3a2a1c');
  b.collide(-0.9, -3.35, -0.3, -2.75, 0.65, 'prop');
  b.glow(0.05, 0.1, 0.05, -0.65, 0.71, -3.0, '#ffcf7a', 1.6);
  b.solid(0.35, 1.7, 0.9, -2.75, 0.85, -0.75, '#4a3828', { layer: 'fade' });
  const jars = ['#7a8a5a', '#a07a50', '#5a6a7a', '#8a5a4a'];
  let k = 0;
  for (const y of [0.55, 1.0, 1.45]) for (const z of [-1.05, -0.75, -0.45]) b.box('fade', 0.16, 0.22, 0.16, -2.7, y + 0.11, z, jars[k++ % 4]);
  b.solid(0.7, 0.5, 0.5, 2.55, 0.25, -0.9, '#5a3d24');
  return b.bake();
}

/** Roomy and half-open: wide garage mouth, the upgrade bench, rafters with a canoe, a woodshed lean-to. */
export function workshop(map) {
  const b = new Building(map, 'WORKSHOP', 15.5, 7.5, 3, { wallH: 2.9, wall: '#6a5238', seam: '#54402b', trim: '#3a2a1c' });
  b.floor(-3.5, -3.5, 3.5, 3.5, '#4b4842');
  b.wallX(3.5, -3.5, 3.5, [door(0, 4.0, { head: 2.45 })]);
  b.wallX(-3.5, -3.5, 3.5, [win(2.3, 1.0, { sill: 1.1 })]);
  b.wallZ(3.5, -3.5, 3.5, [win(0.5, 1.2)]);
  b.wallZ(-3.5, -3.5, 3.5, [door(-1.0, 1.2)]);
  for (const [x, z] of [[-3.5, -3.5], [3.5, -3.5], [-3.5, 3.5], [3.5, 3.5]]) b.post(x, z);
  b.room(-3.5, -3.5, 3.5, 3.5);
  b.gable(-3.5, -3.5, 3.5, 3.5, { rise: 1.5, ov: 0.35, color: '#6e655b', shingle: '#57504a' });
  // rafters with a canoe stored upside down
  for (const z of [-1.8, 0, 1.8]) b.box('fade', 7, 0.14, 0.14, 0, 2.62, z, b.trimColor);
  b.box('fade', 3.6, 0.32, 0.7, 0.4, 2.85, 0.0, '#7a3e22');
  b.box('fade', 3.0, 0.08, 0.5, 0.4, 2.68, 0.0, '#5a2a16');

  // -- upgrade bench against the back wall, pegboard of tools above it
  const [bx, bz] = b.w(-0.4, -2.85);
  map.bench('c', bx, bz, b.turns * Q, '#d9d9d9');
  b.box('fade', 2.2, 1.0, 0.04, -0.4, 1.75, -3.37, '#8a6a44');
  b.box('fade', 0.06, 0.4, 0.05, -1.2, 1.75, -3.33, '#6b4a2c');
  b.box('fade', 0.22, 0.08, 0.06, -1.2, 1.97, -3.33, '#4a4a4a');
  b.box('fade', 0.55, 0.16, 0.02, -0.5, 1.95, -3.33, '#9aa0a6');
  b.box('fade', 0.12, 0.1, 0.03, -0.81, 1.95, -3.33, '#6b4a2c');
  b.box('fade', 0.05, 0.38, 0.03, 0.25, 1.6, -3.33, '#7a7d80', { rot: [0, 0, 0.3] });
  b.cyl('fade', 0.18, 0.18, 0.08, 10, 0.45, 1.95, -3.32, '#b89a5a', { rot: [Q, 0, 0] });
  b.glow(0.2, 0.1, 0.2, -0.4, 2.3, -2.4, '#ffe0a0', 1.2);
  b.box('solid', 0.02, 0.3, 0.02, -0.4, 2.5, -2.4, '#2a2a2a');

  // -- sawhorses + plank, grindstone, oil drums
  for (const x of [-2.3, -0.6]) {
    b.box('solid', 0.08, 0.75, 0.08, x - 0.18, 0.36, 0.8, '#6b4a2c', { rot: [0, 0, 0.25] });
    b.box('solid', 0.08, 0.75, 0.08, x + 0.18, 0.36, 0.8, '#6b4a2c', { rot: [0, 0, -0.25] });
    b.box('solid', 0.12, 0.06, 0.5, x, 0.72, 0.8, '#5a3d24');
  }
  b.box('solid', 2.6, 0.05, 0.32, -1.45, 0.77, 0.8, '#a07a50');
  b.collide(-2.75, 0.55, -0.15, 1.05, 0.8, 'prop');
  b.cyl('solid', 0.4, 0.4, 0.12, 12, 2.5, 0.75, -2.6, '#8a8478', { rot: [0, 0, Q] });
  b.box('solid', 0.5, 0.55, 0.3, 2.5, 0.27, -2.6, '#4a3220');
  b.collide(2.15, -2.95, 2.85, -2.25, 1.0, 'prop');
  b.cyl('solid', 0.3, 0.3, 0.9, 10, 2.85, 0.45, 2.85, '#3d5a3a');
  b.cyl('solid', 0.3, 0.3, 0.9, 10, 2.2, 0.45, 2.95, '#7a3a2a');
  b.collide(1.85, 2.55, 3.2, 3.3, 0.9, 'prop');

  // -- woodshed lean-to on the side: open, firewood stacks, chopping block
  b.room(-6.6, -3.6, -3.5, 3.6);
  for (const z of [-3.3, 0, 3.3]) {
    b.box('fade', 0.18, 2.05, 0.18, -6.35, 1.02, z, b.trimColor);
    b.collide(-6.44, z - 0.09, -6.26, z + 0.09, 2.0, 'building');
  }
  b.shed(-6.6, -3.6, -3.5, 3.6, { hi: 2.45, lo: 1.9, low: '-x', ov: 0.2, color: '#4e4236' });
  for (const [z0, z1] of [[-3.3, -2.0], [0.8, 3.3]]) {
    const n = Math.round((z1 - z0) / 0.24);
    for (let r = 0; r < 4; r++) for (let i = 0; i < n - (r & 1); i++) b.cyl('solid', 0.11, 0.11, 0.55, 6, -3.95, 0.11 + r * 0.2, z0 + 0.12 + i * 0.24 + (r & 1) * 0.12, r % 2 ? '#6b4a2c' : '#5e4128', { rot: [0, 0, Q] });
    b.collide(-4.25, z0, -3.65, z1, 0.8, 'prop');
  }
  b.cyl('solid', 0.36, 0.42, 0.62, 8, -5.3, 0.31, -0.6, '#4a3422');
  b.cyl('solid', 0.35, 0.35, 0.02, 8, -5.3, 0.625, -0.6, '#a07a50');
  b.collide(-5.7, -1.0, -4.9, -0.2, 0.62, 'prop');
  for (const [x, z, r] of [[-4.75, -0.1, 0.4], [-5.8, -0.05, 2.1], [-5.55, -1.15, 1.2]]) b.box('solid', 0.18, 0.16, 0.42, x, 0.08, z, '#a07a50', { rot: [0, r, 0.3] });
  b.spot('chopping block', -5.3, 0.97, -0.6, 'buried', 0.4, [-4.5, -0.6]);
  return b.bake();
}

/** Tiny. Door hanging open, a seat, a roll of paper on a nail, and maybe a machete. */
export function outhouse(map) {
  const b = new Building(map, 'OUTHOUSE', -9.5, 41.5, 2, { wallH: 2.15, wall: '#6a5a42', seam: '#55472f', trim: '#3a2c1e' });
  b.floor(-0.75, -0.75, 0.75, 0.75, '#4a3a28');
  b.wallX(0.75, -0.75, 0.75, [door(0, 0.9, { head: 1.95 })], { t: 0.14 });
  b.wallX(-0.75, -0.75, 0.75, [], { t: 0.14 });
  b.wallZ(-0.75, -0.75, 0.75, [], { t: 0.14 });
  b.wallZ(0.75, -0.75, 0.75, [], { t: 0.14 });
  b.room(-0.75, -0.75, 0.75, 0.75);
  b.shed(-0.75, -0.75, 0.75, 0.75, { hi: 2.35, lo: 2.05, low: '-z', ov: 0.2, color: '#3e3a32' });
  // door swung out on its hinge, crescent moon cut-out
  b.leaf(-0.45, 0.8, -0.35, 0.88, 1.85, '#5a4a32', 0.05);
  b.box('fade', 0.08, 0.16, 0.06, -0.45 + Math.sin(-0.35) * 0.44 - 0.02, 1.55, 0.8 + Math.cos(-0.35) * 0.44, '#1a140e', { rot: [0, -0.35, 0] });
  b.solid(1.3, 0.45, 0.4, 0, 0.225, -0.55, '#5a4430');
  b.cyl('solid', 0.13, 0.13, 0.01, 10, 0, 0.455, -0.55, '#120e0a');
  b.cyl('solid', 0.06, 0.06, 0.1, 8, 0.6, 1.0, -0.15, '#efe9dc', { rot: [Q, 0, 0] });
  b.box('fade', 0.03, 0.03, 0.1, -0.63, 1.58, 0.05, '#2b2b2b');
  b.spot('outhouse nail', -0.64, 1.56, 0.05, 'hang', 0, [0, 0.25]);
  return b.bake();
}
