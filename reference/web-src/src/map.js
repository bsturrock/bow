import * as THREE from 'three';
import { mulberry32, fbm, hash2, rand } from './util.js';
import { jitterGeo, applyOcclusionFade } from './world.js';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { mat, geoBox as geoBoxCache } from './rig.js';
import { PAL } from './fx.js';
import { sfx } from './audio.js';
import * as P from './props.js';
import { rangerStation, trapperShack, workshop, outhouse } from './buildings.js';
import { Odditron } from './machine.js';
import { buildBuffSpots } from './buffspots.js';

export const CELL = 4;
export const HALF = 64;
const CUT = 1.8; // interior walls slice down to this height while you're inside

// 32 x 32 tiles, 4 m each. Row 0 = north (top of screen), column 0 = west.
//   #  forest wall (impassable)
//   c  camp (start)   s  sawmill   g  graveyard   r  chapel ruins
//   A-D  gates: buy with points to open the next zone
const LAYOUT = [
  '################################', // 0
  '################################', // 1
  '###########rrrrrrrrrr###########', // 2
  '#########rrrrrrrrrrrrrr#########', // 3
  '########rrrrrrrrrrrrrrrr########', // 4
  '#######rrrrrrrrrrrrrrrrrr#######', // 5
  '###rrrrrrrrrrrrrrrrrrrrrrrrrr###', // 6
  '###rrrrrrrrrrrrrrrrrrrrrrrrrr###', // 7
  '###rr##rrrrrrrrrrrrrrrrrr##rr###', // 8
  '###rr###rrrrrrrrrrrrrrrr###rr###', // 9
  '###rr####rrrrrrrrrrrrrr####rr###', // 10
  '###rr######rrrrrrrrrr######rr###', // 11
  '###CC######################DD###', // 12
  '##ssss####################gggg##', // 13
  '#ssssssss####cccccc####gggggggg#', // 14
  '#ssssssss###cccccccc###gggggggg#', // 15
  '#ssssssss##cccccccccc##gggggggg#', // 16
  '#ssssssss##cccccccccc##gggggggg#', // 17
  '#ssssssss##cccccccccc##gggggggg#', // 18
  '#ssssssss##cccccccccc##gggggggg#', // 19
  '#ssssssss##cccccccccc##gggggggg#', // 20
  '#ssssssssAccccccccccccBgggggggg#', // 21
  '#ssssssssAccccccccccccBgggggggg#', // 22
  '#ssssssss##cccccccccc##gggggggg#', // 23
  '#ssssssss##cccccccccc##gggggggg#', // 24
  '#ssssssss###cccccccc###gggggggg#', // 25
  '#sssssss#####cccccc#####ggggggg#', // 26
  '##sssss##################ggggg##', // 27
  '################################', // 28
  '################################', // 29
  '################################', // 30
  '################################', // 31
];

const C = (arr) => arr.map((c) => new THREE.Color(c));

const ZONES = {
  c: { name: 'THE CAMP', floor: C(['#3d4529', '#46472c', '#413f29', '#3a4227']), grass: ['#3f5a2c', '#4a6630', '#36502a'], mini: '#8a7448' },
  s: { name: 'THE SAWMILL', floor: C(['#54452d', '#4c3f29', '#5e4d33', '#463a26']), grass: ['#4a5a2c', '#5a6634'], mini: '#a67c46' },
  g: { name: 'THE GRAVEYARD', floor: C(['#383d31', '#3f4337', '#33372d', '#3b3a30']), grass: ['#4a5038', '#545a40', '#3e4430'], mini: '#7d8a78' },
  r: { name: 'CHAPEL RUINS', flicker: true, floor: C(['#333b30', '#3a4134', '#2d342a', '#363a30']), grass: ['#34502e', '#2e4a34', '#3d5a36'], mini: '#8a74a6' },
};

const GATES = {
  A: { name: 'Log Barricade', cost: 750, opens: 's', style: 'logs' },
  B: { name: 'Graveyard Gate', cost: 1000, opens: 'g', style: 'iron' },
  C: { name: 'Fallen Pine', cost: 1250, opens: 'r', style: 'pine' },
  D: { name: 'Bramble Thicket', cost: 1250, opens: 'r', style: 'bramble' },
};

// dirt trails linking the zones (also keeps props and trees off the walking lines)
const PATHS = [
  [[0, 42], [0, 24], [-12, 24], [-26, 24], [-36, 22], [-46, 18], [-48, 6], [-48, -14], [-48, -30], [-44, -36], [-20, -36], [0, -36], [0, -46]],
  [[0, 24], [12, 24], [26, 24], [36, 23], [44, 20], [46, 6], [48, -6], [48, -14], [48, -30], [44, -36], [20, -36], [0, -36]],
  [[0, 24], [-1, 12], [-2, 6.5]], // campfire -> ranger station porch
];

const FOREST_FLOOR = C(['#1f2b1b', '#233020', '#1b2618', '#28311f']);
const DIRT = C(['#4a3c28', '#54442e', '#3f3322', '#4e3f2a']);
const FLAG = C(['#5a5a54', '#4e4f4a', '#63625a', '#55564f']);
const SHORE = C(['#16302f', '#1a3634', '#132a2a']);

/** The original map: hunting camp, sawmill, graveyard, chapel ruins. Kept as the sandbox. */
export const SANDBOX = {
  id: 'sandbox',
  title: 'THE CAMP',
  layout: LAYOUT,
  zones: ZONES,
  gates: GATES,
  paths: PATHS,
  flagstones: [{ minX: -7, maxX: 7, minZ: -52, maxZ: -34 }],
  start: [0, 31],
  startZone: 'c',
  trees: { c: 5, s: 4, g: 3, r: 16 },
  rocks: { c: 6, s: 6, g: 5, r: 10 },
  // tonic cabinets: one per buff, none in the camp
  buffSpots: [
    { id: 'stride', x: -57.8, z: 8, rot: 0.8 },
    { id: 'gleaner', x: 57.8, z: 22, rot: -0.8 },
    { id: 'bearhide', x: -5.4, z: -46, rot: 0.8 },
    { id: 'wind', x: 5.4, z: -50, rot: -0.8 },
  ],
  build(map) {
    map.buildCamp();
    map.buildSawmill();
    map.buildGraveyard();
    map.buildChapel();
  },
  update(map, dt) {
    const t = map.t, fx = map.game.fx;
    const f = map.fire;
    f.light.intensity = 16 + Math.sin(t * 13) * 2.5 + Math.sin(t * 7.3) * 2 + Math.random() * 1.5;
    f.flames.forEach((m, i) => {
      m.scale.y = 1 + Math.sin(t * (9 + i * 3) + i) * 0.18;
      m.rotation.y = t * (1 + i);
    });
    if (Math.random() < dt * 14) fx.spawn(rand(-0.4, 0.4), 0.7, 24 + rand(-0.4, 0.4), rand(-0.3, 0.3), rand(1.2, 2.6), rand(-0.3, 0.3), rand(0.03, 0.06), rand(1, 2.2), PAL.fire[(Math.random() * 4) | 0], -0.4, 0.6);
    if (map.lit.has('s')) map.saw.blade.rotation.y += dt * 18;
    const cr = map.altar.crystal;
    cr.rotation.y += dt * 0.8;
    cr.position.y = 2.1 + Math.sin(t * 1.6) * 0.12;
    if (map.lit.has('r')) map.altar.crystalMat.emissive.setRGB(0.35 + Math.sin(t * 2.1) * 0.1, 0.15, 0.6);
  },
};

export class GameMap {
  constructor(game, def = SANDBOX) {
    this.game = game;
    this.def = def;
    this.layout = def.layout;
    this.zones = def.zones;
    this.gateDefs = def.gates;
    this.paths = def.paths;
    this.scene = game.scene;
    this.world = game.world;
    this.rng = mulberry32(1337);
    this.W = this.layout[0].length;
    this.H = this.layout.length;
    this.layout.forEach((row, j) => {
      if (row.length !== this.W) throw new Error(`map row ${j} has ${row.length} columns, expected ${this.W}`);
    });
    this.world.bounds = { minX: -HALF, maxX: HALF, minZ: -HALF, maxZ: HALF };
    this.unlocked = new Set([def.startZone]);
    this.lit = new Set();
    this.gates = [];
    const perZone = () => Object.fromEntries(Object.keys(this.zones).map((k) => [k, []]));
    this.spawns = perZone();
    this.zoneLights = perZone();
    this.lanterns = perZone();
    this.benches = [];
    this.buildings = [];
    this.macheteSpots = [];
    this.trees = [];
    this.start = new THREE.Vector3(def.start[0], 0, def.start[1]);
    this.t = 0;

    this.indoorWalls = []; // wall rects of indoor zones, for the minimap
    this.roofs = {}; // indoor zone -> { group, mats, opacity }
    this.buildGround();
    this.buildWalls();
    this.buildGates();
    this.buildIndoor();
    def.build(this);
    buildBuffSpots(this, def.buffSpots, def.shrinesAsleep);
    this.buildForest();
    this.buildScatter();
    this.buildSpawns();
    this.lightZone(def.startZone, true);
  }

  // ------------------------------------------------------------------ queries
  ch(i, j) {
    return i < 0 || j < 0 || i >= this.W || j >= this.H ? '#' : this.layout[j][i];
  }
  /** Forest, water or solid masonry: nobody walks there. */
  blocked(c) {
    return c === '#' || c === '~' || c === '%';
  }
  /** Zone letter for an indoor zone, else null. */
  indoorAt(x, z) {
    const c = this.zoneAt(x, z);
    return c && this.zones[c].indoor ? c : null;
  }
  idx(v) {
    return Math.floor((v + HALF) / CELL);
  }
  at(x, z) {
    return this.ch(this.idx(x), this.idx(z));
  }
  center(i) {
    return -HALF + i * CELL + CELL / 2;
  }
  /** Tile under a point, with the organic edge wobble the ground and water are painted with. */
  soft(x, z) {
    const wx = x + (fbm(x * 0.3 + 40, z * 0.3) - 0.5) * 4, wz = z + (fbm(x * 0.3, z * 0.3 - 40) - 0.5) * 4;
    return this.at(wx, wz);
  }
  zoneAt(x, z) {
    const c = this.at(x, z);
    return this.zones[c] ? c : null;
  }
  nearWalk(i, j, r = 1) {
    for (let dj = -r; dj <= r; dj++) for (let di = -r; di <= r; di++) if (!this.blocked(this.ch(i + di, j + dj))) return true;
    return false;
  }
  pathDist(x, z) {
    let best = Infinity;
    for (const path of this.paths)
      for (let k = 0; k < path.length - 1; k++) {
        const [ax, az] = path[k], [bx, bz] = path[k + 1];
        const dx = bx - ax, dz = bz - az;
        const t = Math.max(0, Math.min(1, ((x - ax) * dx + (z - az) * dz) / (dx * dx + dz * dz)));
        const d = Math.hypot(x - ax - dx * t, z - az - dz * t);
        if (d < best) best = d;
      }
    return best;
  }
  /** On a flagstone floor (chapel, church, square). */
  onFlags(x, z, pad = 0) {
    for (const r of this.def.flagstones) if (x > r.minX - pad && x < r.maxX + pad && z > r.minZ - pad && z < r.maxZ + pad) return true;
    return false;
  }
  /** Inside (or within pad of) any building footprint. */
  inBuilding(x, z, pad = 0) {
    for (const b of this.buildings) for (const r of b.areas) if (x > r[0] - pad && x < r[1] + pad && z > r[2] - pad && z < r[3] + pad) return true;
    return false;
  }
  nearGate(x, z, r) {
    for (const g of this.gates) if (Math.abs(x - g.cx) < g.hw + r && Math.abs(z - g.cz) < g.hd + r) return true;
    return false;
  }
  /** Locked gate within interaction range of a position. */
  gateNear(pos, r = 2.4) {
    for (const g of this.gates) {
      if (g.open) continue;
      const c = g.collider;
      const qx = Math.max(c.minX, Math.min(pos.x, c.maxX)), qz = Math.max(c.minZ, Math.min(pos.z, c.maxZ));
      if (Math.hypot(pos.x - qx, pos.z - qz) < r) return g;
    }
    return null;
  }
  /** Rejection-sample a free spot inside a zone. */
  spot(zone, clear, { pathPad = 2.5, tries = 60, x0 = -HALF, x1 = HALF, z0 = -HALF, z1 = HALF } = {}) {
    const rng = this.rng;
    for (let i = 0; i < tries; i++) {
      const x = x0 + rng() * (x1 - x0), z = z0 + rng() * (z1 - z0);
      if (this.zoneAt(x, z) !== zone) continue;
      // keep a margin from the tree line so props don't clip into the wall
      if (this.at(x + 1.2, z) === '#' || this.at(x - 1.2, z) === '#' || this.at(x, z + 1.2) === '#' || this.at(x, z - 1.2) === '#') continue;
      if (this.pathDist(x, z) < pathPad || this.nearGate(x, z, 4) || this.onFlags(x, z, 1.5) || this.inBuilding(x, z, 1.5)) continue;
      if (Math.hypot(x - this.start.x, z - this.start.z) < 5) continue;
      if (!this.world.isClear(x, z, clear)) continue;
      return [x, z];
    }
    return null;
  }

  // ------------------------------------------------------------------ ground
  buildGround() {
    const S = 2 * HALF + 40;
    const geo = new THREE.PlaneGeometry(S, S, S / 1, S / 1).rotateX(-Math.PI / 2).toNonIndexed();
    const pos = geo.attributes.position;
    const col = new Float32Array(pos.count * 3);
    const c = new THREE.Color();
    for (let t = 0; t < pos.count; t += 3) {
      const x = (pos.getX(t) + pos.getX(t + 1) + pos.getX(t + 2)) / 3;
      const z = (pos.getZ(t) + pos.getZ(t + 1) + pos.getZ(t + 2)) / 3;
      const n = fbm(x * 0.12, z * 0.12);
      // wobble the sample point so tile edges read as organic, not 4 m squares
      const ch = this.soft(x, z);
      const h = hash2(Math.floor(x * 0.8), Math.floor(z * 0.8)) * 0.6 + hash2(Math.floor(x * 2.3), Math.floor(z * 2.3)) * 0.4;
      let pal, k = 0.84 + n * 0.32;
      if (this.onFlags(x, z)) {
        pal = FLAG;
        const hx = hash2(Math.floor(x / 2), Math.floor(z / 2) + 999);
        c.copy(pal[(hx * pal.length) | 0]).multiplyScalar(0.7 + hx * 0.35);
      } else {
        if (ch === '#') pal = FOREST_FLOOR;
        else if (ch === '~') pal = SHORE;
        else if (ch === '%') pal = FLAG;
        else if (this.zones[ch]?.indoor) pal = this.zones[ch].floor;
        else if (this.pathDist(x, z) < 1.3 + n * 1.1 || this.gateDefs[ch]) pal = DIRT;
        else pal = this.zones[ch].floor;
        c.copy(pal[(h * pal.length) | 0]).multiplyScalar(k);
      }
      for (let v = 0; v < 3; v++) col.set([c.r, c.g, c.b], (t + v) * 3);
    }
    geo.setAttribute('color', new THREE.BufferAttribute(col, 3));
    geo.computeVertexNormals();
    const m = new THREE.Mesh(geo, new THREE.MeshLambertMaterial({ vertexColors: true }));
    m.receiveShadow = true;
    this.scene.add(m);
  }

  /**
   * Merge each row's blocked run into one movement-blocking box. Forest and water let arrows through
   * (trunks catch them); masonry stops them like stone.
   */
  buildWalls() {
    const cls = (c) => (c === '%' ? 2 : this.blocked(c) ? 1 : 0);
    for (let j = 0; j < this.H; j++) {
      let i = 0;
      while (i < this.W) {
        const k0 = cls(this.ch(i, j));
        if (!k0) {
          i++;
          continue;
        }
        let k = i;
        while (k < this.W && cls(this.ch(k, j)) === k0) k++;
        const c = this.world.box(-HALF + i * CELL, -HALF + k * CELL, -HALF + j * CELL, -HALF + (j + 1) * CELL, 6, k0 === 2 ? 'stone' : 'tree');
        if (k0 === 1) c.noRay = true;
        i = k;
      }
    }
  }

  // ------------------------------------------------------------------ indoor zones
  /**
   * Zones flagged `indoor` are whole interiors: a wall on every edge that doesn't lead into the same
   * zone or one of its doors, masonry blocks for '%' cells, and a roof that lifts while you're inside.
   */
  buildIndoor() {
    // one material per colour per zone: each zone's walls slice down while you're in (or looking into) it
    const fadeMats = new Map();
    const fade = (color, zone) => {
      const key = `${zone}${color}`;
      if (!fadeMats.has(key)) fadeMats.set(key, applyOcclusionFade(new THREE.MeshLambertMaterial({ color, flatShading: true }), { aim: false, cut: this.roofs[zone]?.cut }));
      return fadeMats.get(key);
    };
    const geos = new Map(); // material -> geometries
    const add = (material, w, h, d, x, y, z) => {
      const g = new THREE.BoxGeometry(w, h, d).translate(x, y, z);
      if (!geos.has(material)) geos.set(material, []);
      geos.get(material).push(g);
    };
    const T = 0.3; // thin enough that the 1 m nav cells along the wall stay walkable
    for (const [zone, def] of Object.entries(this.zones)) {
      if (!def.indoor) continue;
      const { h, wall, roof } = def.indoor;
      const open = new Set((def.indoor.open || []).map(([i, j]) => `${i},${j}`));
      const roofMat = applyOcclusionFade(new THREE.MeshLambertMaterial({ color: roof, flatShading: true, transparent: true }), { aim: false });
      const roofGroup = new THREE.Group();
      this.scene.add(roofGroup);
      this.roofs[zone] = { group: roofGroup, mat: roofMat, opacity: 1, h, cut: { value: h + 1 } };
      const wm = fade(wall, zone);
      for (let j = 0; j < this.H; j++)
        for (let i = 0; i < this.W; i++) {
          if (this.ch(i, j) !== zone) continue;
          const x0 = -HALF + i * CELL, z0 = -HALF + j * CELL;
          for (const [di, dj] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
            const n = this.ch(i + di, j + dj);
            if (n === zone) continue;
            const gd = this.gateDefs[n];
            if (gd && this.gateSides(i + di, j + dj).includes(zone)) continue; // a doorway
            const ex = di ? (di > 0 ? x0 + CELL : x0) : x0 + CELL / 2, ez = dj ? (dj > 0 ? z0 + CELL : z0) : z0 + CELL / 2;
            const w = di ? T : CELL + T, d = di ? CELL + T : T;
            add(wm, w, h, d, ex, h / 2, ez);
            // a stone course along the top so the wall reads from above
            add(fade('#4a4844', zone), w + 0.12, 0.18, d + 0.12, ex, h - 0.09, ez);
            const r = [ex - w / 2, ex + w / 2, ez - d / 2, ez + d / 2];
            this.indoorWalls.push(r);
            if (!this.blocked(n)) this.world.box(r[0], r[1], r[2], r[3], h, 'building');
          }
          if (open.has(`${i},${j}`)) continue;
          const slab = new THREE.Mesh(geoBoxCache(CELL + 0.2, 0.25, CELL + 0.2), roofMat);
          slab.position.set(x0 + CELL / 2, h + 0.12, z0 + CELL / 2);
          slab.castShadow = true;
          roofGroup.add(slab);
        }
      // roof beams in a slightly darker tone so the slab isn't one flat colour
      for (const m of [...roofGroup.children]) {
        const b = new THREE.Mesh(geoBoxCache(CELL + 0.2, 0.12, 0.3), roofMat);
        b.position.copy(m.position).setY(h + 0.3);
        roofGroup.add(b);
      }
    }
    // masonry: solid blocks, as tall as the interior next to them
    for (let j = 0; j < this.H; j++)
      for (let i = 0; i < this.W; i++) {
        if (this.ch(i, j) !== '%') continue;
        let h = 4, col = '#5f5d58', zone = null;
        for (const [di, dj] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
          const c = this.ch(i + di, j + dj), z = this.zones[c];
          if (z?.indoor && z.indoor.h > h - 0.01) (h = z.indoor.h), (col = z.indoor.wall), (zone = c);
        }
        const x = -HALF + i * CELL + CELL / 2, z = -HALF + j * CELL + CELL / 2;
        add(fade(col, zone), CELL, h + 0.2, CELL, x, (h + 0.2) / 2, z);
        add(fade('#4a4844', zone), CELL + 0.12, 0.2, CELL + 0.12, x, h + 0.2, z);
        this.indoorWalls.push([x - CELL / 2, x + CELL / 2, z - CELL / 2, z + CELL / 2]);
      }
    for (const [material, list] of geos) {
      const m = new THREE.Mesh(mergeGeometries(list, false), material);
      for (const g of list) g.dispose();
      m.castShadow = m.receiveShadow = true;
      this.scene.add(m);
    }
  }

  /**
   * The hunter's line of sight this frame: from the hunter toward the crosshair, at most SIGHT metres,
   * cut short by the first wall, masonry or closed gate. Rooms it reaches have their roofs lifted.
   */
  updateSight(pp) {
    const SIGHT = 9, a = this.game.aimPoint;
    let dx = a.x - pp.x, dz = a.z - pp.z;
    const d = Math.hypot(dx, dz);
    const s = (this.sight ??= {});
    if (d < 0.3) return void (s.len = 0);
    dx /= d;
    dz /= d;
    s.x = pp.x;
    s.z = pp.z;
    s.dx = dx;
    s.dz = dz;
    s.len = this.world.sightDist(pp.x, pp.z, pp.x + dx * SIGHT, pp.z + dz * SIGHT); // stops at the wall face, never past it
  }

  /** Does this frame's line of sight reach a point passing `test(x, z)`? */
  sees(test) {
    const s = this.sight;
    if (!s?.len) return false;
    for (let t = 0.4; t <= s.len; t += 0.4) if (test(s.x + s.dx * t, s.z + s.dz * t)) return true;
    return false;
  }

  /** The (up to two) zones a gate cell connects, along its passage axis. */
  gateSides(i, j) {
    const id = this.ch(i, j);
    let i0 = i, i1 = i, j0 = j, j1 = j;
    while (this.ch(i0 - 1, j) === id) i0--;
    while (this.ch(i1 + 1, j) === id) i1++;
    while (this.ch(i, j0 - 1) === id) j0--;
    while (this.ch(i, j1 + 1) === id) j1++;
    const passX = !this.blocked(this.ch(i0 - 1, j)) && !this.blocked(this.ch(i1 + 1, j));
    const a = passX ? this.ch(i0 - 1, j) : this.ch(i, j0 - 1), b = passX ? this.ch(i1 + 1, j) : this.ch(i, j1 + 1);
    return [a, b].filter((c) => this.zones[c]);
  }

  // ------------------------------------------------------------------ gates
  buildGates() {
    const cells = {};
    for (let j = 0; j < this.H; j++) for (let i = 0; i < this.W; i++) if (this.gateDefs[this.ch(i, j)]) (cells[this.ch(i, j)] ??= []).push([i, j]);
    for (const [id, list] of Object.entries(cells)) {
      const def = this.gateDefs[id];
      const is = list.map((c) => c[0]), js = list.map((c) => c[1]);
      const minX = -HALF + Math.min(...is) * CELL, maxX = -HALF + (Math.max(...is) + 1) * CELL;
      const minZ = -HALF + Math.min(...js) * CELL, maxZ = -HALF + (Math.max(...js) + 1) * CELL;
      // barrier runs north-south when you walk through it east-west
      const [i0, j0] = list[0];
      const sides = this.gateSides(i0, j0);
      const spanZ = !this.blocked(this.ch(Math.min(...is) - 1, j0)) && !this.blocked(this.ch(Math.max(...is) + 1, j0));
      const cx = (minX + maxX) / 2, cz = (minZ + maxZ) / 2;
      const W = spanZ ? maxZ - minZ : maxX - minX;
      const T = 0.9;
      const collider = spanZ ? this.world.box(cx - T, cx + T, minZ, maxZ, 2.6, 'gate') : this.world.box(minX, maxX, cz - T, cz + T, 2.6, 'gate');
      const group = new THREE.Group();
      group.position.set(cx, 0, cz);
      if (spanZ) group.rotation.y = Math.PI / 2;
      this.scene.add(group);
      const extra = this[`gate_${def.style}`](group, W) || {};
      const label = P.labelSprite(`${def.cost}`, '#ffcf7a', 0.75);
      label.position.set(cx, 3.6, cz);
      this.scene.add(label);
      const hw = spanZ ? T : W / 2, hd = spanZ ? W / 2 : T;
      this.gates.push({ id, def, group, collider, label, cx, cz, hw, hd, spanZ, W, sides, open: false, anim: 0, done: false, ...extra });
    }
  }

  gate_logs(g, W) {
    const r = this.rng;
    for (let i = 0; i < 4; i++) {
      const y = 0.34 + i * 0.52;
      P.cyl(g, 0.3, 0.34, W + 0.6 - i * 0.6, 7, (r() - 0.5) * 0.6, y, (i % 2 ? 0.18 : -0.18), i % 2 ? '#5e4128' : '#6b4a2c', { rot: [r() * 0.5, 0, Math.PI / 2 + (r() - 0.5) * 0.08] });
    }
    for (const x of [-W / 2 + 0.6, -W / 6, W / 6, W / 2 - 0.6]) {
      P.box(g, 0.14, 2.6, 0.14, x, 1.0, 0.55, '#4a3420', { rot: [0.45, 0, 0.4] });
      P.box(g, 0.14, 2.6, 0.14, x, 1.0, -0.55, '#4a3420', { rot: [-0.45, 0, -0.4] });
    }
    for (let i = 0; i < 5; i++) P.box(g, 0.08, 0.08, 1.4, (r() - 0.5) * W, 2.3, 0, '#3a2818', { rot: [r(), r() * 3, 0] });
  }

  gate_iron(g, W) {
    const stone = '#5d5f5a', iron = '#26272b';
    for (const s of [-1, 1]) {
      P.box(g, 0.9, 3.0, 0.9, s * (W / 2 + 0.3), 1.5, 0, stone);
      P.box(g, 1.1, 0.25, 1.1, s * (W / 2 + 0.3), 3.1, 0, '#4e504b');
    }
    const ironMat = new THREE.MeshLambertMaterial({ color: iron, flatShading: true });
    const hinges = [];
    for (const s of [-1, 1]) {
      const h = new THREE.Group();
      h.position.set(s * (W / 2), 0, 0);
      g.add(h);
      const L = W / 2 - 0.05;
      const dir = -s; // leaf extends toward the middle
      P.box(h, L, 0.1, 0.08, dir * L / 2, 0.35, 0, null, { material: ironMat });
      P.box(h, L, 0.1, 0.08, dir * L / 2, 2.15, 0, null, { material: ironMat });
      const n = Math.round(L / 0.32);
      for (let i = 0; i <= n; i++) {
        const x = dir * (i / n) * L;
        const tall = 2.4 + Math.sin((i / n) * Math.PI) * 0.35 * (s > 0 ? 1 : 1);
        P.box(h, 0.06, tall, 0.06, x, tall / 2, 0, null, { material: ironMat, receive: false });
        const spike = new THREE.Mesh(new THREE.ConeGeometry(0.06, 0.2, 4), ironMat);
        spike.position.set(x, tall + 0.1, 0);
        h.add(spike);
      }
      hinges.push(h);
    }
    // chain + padlock in the middle
    P.box(g, 0.3, 0.36, 0.14, 0, 1.25, 0.12, '#6b5a2a');
    return { hinges };
  }

  gate_pine(g, W) {
    const r = this.rng;
    const trunk = P.cyl(g, 0.42, 0.62, W + 3.4, 8, 0.6, 0.6, 0, '#3e2c1c', { rot: [0, 0, Math.PI / 2 - 0.04] });
    trunk.rotation.y = 0.08;
    const roots = new THREE.Mesh(jitterGeo(new THREE.DodecahedronGeometry(1.35, 0), 0.25, 12), mat('#2e2216'));
    roots.position.set(W / 2 + 2.1, 1.1, 0.1);
    roots.scale.set(0.45, 1, 1);
    roots.castShadow = true;
    g.add(roots);
    for (let i = 0; i < 9; i++) {
      const x = -W / 2 - 1 + i * ((W + 1) / 8);
      const cone = new THREE.Mesh(new THREE.ConeGeometry(0.7 + r() * 0.4, 2.2, 6), mat(i % 2 ? '#1f3d2a' : '#24452a'));
      const side = i % 2 ? 1 : -1;
      cone.position.set(x, 0.9 + r() * 0.5, side * (0.8 + r() * 0.4));
      cone.rotation.set(side * (1.1 + r() * 0.4), r(), 0);
      cone.castShadow = true;
      g.add(cone);
    }
  }

  gate_bramble(g, W) {
    const r = this.rng;
    const thorn = mat('#3a2a1a');
    for (let i = 0; i < 18; i++) {
      const x = (r() - 0.5) * W, z = (r() - 0.5) * 1.4;
      const s = 0.6 + r() * 0.6;
      const b = new THREE.Mesh(jitterGeo(new THREE.IcosahedronGeometry(s, 0), 0.3, 20 + i), mat(['#2a3320', '#33301e', '#262c1c'][i % 3]));
      b.position.set(x, s * 0.9, z);
      b.scale.y = 1.2 + r() * 0.6;
      b.castShadow = true;
      g.add(b);
      for (let k = 0; k < 3; k++) {
        const sp = new THREE.Mesh(new THREE.ConeGeometry(0.05, 0.7, 3), thorn);
        sp.position.set(x + (r() - 0.5) * s * 1.6, s * (0.6 + r() * 1.2), z + (r() - 0.5) * s * 1.6);
        sp.rotation.set(r() * 3, r() * 3, r() * 3);
        g.add(sp);
      }
    }
  }

  /** Iron-banded double doors in a stone frame (indoor zones). */
  gate_door(g, W) {
    const wood = mat('#4a3420'), band = mat('#26272b');
    for (const s of [-1, 1]) {
      P.box(g, 0.7, 4.6, 1.3, s * (W / 2 - 0.35), 2.3, 0, '#5f5d58');
    }
    P.box(g, W, 0.7, 1.3, 0, 4.25, 0, '#56544e');
    const hinges = [];
    for (const s of [-1, 1]) {
      const h = new THREE.Group();
      h.position.set(s * (W / 2 - 0.7), 0, 0);
      g.add(h);
      const L = W / 2 - 0.72, dir = -s;
      P.box(h, L, 3.8, 0.16, (dir * L) / 2, 1.9, 0, null, { material: wood });
      for (const y of [0.7, 1.9, 3.1]) P.box(h, L, 0.12, 0.2, (dir * L) / 2, y, 0, null, { material: band });
      hinges.push(h);
    }
    // the chain and lock across both leaves
    P.box(g, 1.2, 0.1, 0.3, 0, 1.9, 0.12, '#3a3a3e', { rot: [0, 0, 0.2] });
    P.box(g, 0.28, 0.34, 0.16, 0, 1.75, 0.2, '#6b5a2a');
    return { hinges };
  }

  gate_rubble(g, W) {
    const r = this.rng;
    const stones = ['#6e6c66', '#5f5d58', '#77746c', '#55534e'];
    for (let i = 0; i < 16; i++) {
      const s = 0.5 + r() * 0.7;
      P.box(g, s * 1.3, s, s, (r() - 0.5) * (W - 0.6), s / 2 + (i > 9 ? 0.6 + r() * 0.6 : 0), (r() - 0.5) * 1.2, stones[i % 4], { rot: [r() * 0.4, r() * 3, r() * 0.4] });
    }
    // what's left of the arch
    for (const s of [-1, 1]) P.box(g, 0.9, 2.8 + r(), 0.9, s * (W / 2 - 0.2), 1.5, 0, stones[1]);
    P.box(g, 2.2, 0.6, 0.8, -W / 4, 2.2, 0.1, stones[2], { rot: [0, 0, 0.5] });
  }

  /** Opens a gate. Returns the zone letter if this unlocked a new zone, else null. */
  openGate(g) {
    if (g.open) return null;
    g.open = true;
    this.world.removeCollider(g.collider);
    g.label.removeFromParent();
    // a door can be bought from either side: whatever's behind it opens up
    const fresh = g.sides.filter((z) => !this.unlocked.has(z));
    for (const z of fresh) {
      this.unlocked.add(z);
      this.lightZone(z);
    }
    if (!g.hinges)
      g.group.traverse((m) => {
        if (m === g.group || m.parent !== g.group) return;
        m.userData.v = new THREE.Vector3(rand(-2.5, 2.5), rand(3, 8), (Math.random() < 0.5 ? -1 : 1) * rand(2, 6));
        m.userData.w = new THREE.Vector3(rand(-5, 5), rand(-5, 5), rand(-5, 5));
      });
    const fx = this.game.fx, p = new THREE.Vector3(g.cx, 0.8, g.cz);
    fx.burst(p, 80, { colors: PAL.dirt, speed: 7, up: 3, size: [0.1, 0.3], life: [0.6, 1.4], grav: 8, drag: 2, spread: 1.4 });
    fx.burst(p, 30, { colors: g.def.style === 'iron' ? PAL.spark : PAL.wood, speed: 6, up: 4, size: [0.05, 0.12], life: [0.5, 1], grav: 12 });
    sfx.crash();
    this.game.shake(0.5);
    this.miniDirty = true;
    return fresh[0] || null;
  }

  // ------------------------------------------------------------------ zone dressing
  addLantern(zone, x, z, light = 0) {
    const l = P.lantern(this.scene, x, z);
    this.lanterns[zone].push(l);
    this.world.circle(x, z, 0.12, 2.2, 'prop');
    if (light) this.addZoneLight(zone, l.pos.x, l.pos.y + 0.3, l.pos.z, '#ffb45a', light, 16);
    return l;
  }

  addZoneLight(zone, x, y, z, color, peak, dist) {
    const light = new THREE.PointLight(color, 0, dist, 1.3);
    light.position.set(x, y, z);
    light.layers.enableAll();
    this.scene.add(light);
    this.zoneLights[zone].push({ light, peak });
  }

  lightZone(zone, instant = false) {
    this.lit.add(zone);
    for (const l of this.lanterns[zone]) {
      l.lamp.material.color.set('#ffd9a0');
      l.lamp.material.emissive.set('#ffb45a');
      l.lamp.material.emissiveIntensity = 1.6;
    }
    if (instant) for (const z of this.zoneLights[zone]) z.light.intensity = z.peak;
  }

  bench(zone, x, z, rot, accent) {
    const b = P.benchMesh(this.scene, this.world, x, z, rot, accent);
    this.benches.push({ ...b, zone, x, z, rot });
  }

  tent(x, z, rot) {
    const g = new THREE.Group();
    g.position.set(x, 0, z);
    g.rotation.y = rot;
    this.scene.add(g);
    P.box(g, 1.7, 0.06, 2.8, -0.58, 0.72, 0, '#7a6a4a', { rot: [0, 0, 0.85] });
    P.box(g, 1.7, 0.06, 2.8, 0.58, 0.72, 0, '#6e5f42', { rot: [0, 0, -0.85] });
    for (const s of [-1, 1]) P.box(g, 0.08, 1.5, 0.08, 0, 0.75, s * 1.42, '#3a2818');
    P.box(g, 0.9, 0.6, 0.02, 0, 0.35, 1.41, '#2a2418', { shadow: false });
    const hx = Math.abs(Math.cos(rot)) * 1.15 + Math.abs(Math.sin(rot)) * 1.45;
    const hz = Math.abs(Math.sin(rot)) * 1.15 + Math.abs(Math.cos(rot)) * 1.45;
    this.world.box(x - hx, x + hx, z - hz, z + hz, 1.4, 'prop');
  }

  buildCamp() {
    const s = this.scene, w = this.world;
    this.fire = P.campfire(s, w, 0, 24);
    for (const a of [0.7, 2.5, 4.3]) {
      const x = Math.sin(a) * 3, z = 24 + Math.cos(a) * 3;
      const g = new THREE.Group();
      g.position.set(x, 0, z);
      g.rotation.y = a + Math.PI / 2;
      s.add(g);
      P.cyl(g, 0.28, 0.3, 2, 7, 0, 0.28, 0, '#5a3d24', { rot: [0, 0, Math.PI / 2] });
      const tx = Math.cos(a), tz = -Math.sin(a);
      w.circle(x + tx * 0.6, z + tz * 0.6, 0.35, 0.6, 'prop');
      w.circle(x - tx * 0.6, z - tz * 0.6, 0.35, 0.6, 'prop');
    }
    // enterable buildings, each with a spot the machete might turn up in
    this.buildings.push(rangerStation(this), trapperShack(this), workshop(this), outhouse(this));
    for (const b of this.buildings) this.macheteSpots.push(...b.spots);
    // and something that has no business being out here
    this.machine = new Odditron(this, 10, 32.6, 0);
    this.tent(15, 16, -0.4);
    this.tent(-14.5, 15.5, 0.4);
    this.addLantern('c', -4.4, 6.4, 6);
    P.logPile(s, w, 14, 36, Math.PI / 2);
    P.crate(s, w, -14, 37);
    P.crate(s, w, -12.7, 37.5, 0.8, 0.4);
    P.crate(s, w, -14.3, 35.6, 0.7, 0.2);
    this.addLantern('c', -17, 19.5);
    this.addLantern('c', 17, 19.5);
    this.addLantern('c', -6, 37);
    this.addLantern('c', 7, 31);
    this.addLantern('c', -8, 15);
    P.stump(s, w, -15, 29, 1.1);
    // a stump by the fire seats someone left a blade in
    const stumpSpot = new THREE.Object3D();
    stumpSpot.position.set(-15, 1.02, 29);
    stumpSpot.rotation.set(Math.PI + 0.3, 2.2, 0.15);
    s.add(stumpSpot);
    this.macheteSpots.push({ name: 'campfire stump', anchor: stumpSpot, stand: { x: -15, z: 30 } });
    P.stump(s, w, 16, 41, 0.9);
    P.stump(s, w, 6, 39, 0.8);
  }

  buildSawmill() {
    const s = this.scene, w = this.world;
    this.saw = P.sawmill(s, w, -40, 10);
    P.logPile(s, w, -54, 30, 0);
    P.logPile(s, w, -34, 38, Math.PI / 2);
    P.logPile(s, w, -56, 4, 0);
    P.cabin(s, w, -35, -4, 0);
    this.generator = P.generatorMesh(s, w, -54, 40);
    this.bench('s', -58.3, 20, Math.PI / 2, '#7fd6ff');
    P.crate(s, w, -46, 28);
    P.crate(s, w, -44.8, 28.5, 0.8, 0.5);
    P.crate(s, w, -46.3, 29.4, 0.7, 0.3);
    this.addLantern('s', -42, 22, 10);
    this.addLantern('s', -51, -2);
    this.addLantern('s', -32, 28);
    this.addLantern('s', -52, 14);
    this.addLantern('s', -50, 36);
    // logged-out clearing: stumps everywhere
    for (let i = 0; i < 22; i++) {
      const p = this.spot('s', 1.3, { pathPad: 2 });
      if (p) P.stump(s, w, p[0], p[1], 0.8 + this.rng() * 0.6);
    }
  }

  buildGraveyard() {
    const s = this.scene, w = this.world, r = this.rng;
    for (const seg of [[32, 10, 44, 10], [48, 10, 56, 10], [56, 10, 56, 40], [32, 40, 56, 40], [32, 10, 32, 21], [32, 27, 32, 40]]) P.fence(s, w, ...seg);
    const tints = ['#6d706a', '#5f625c', '#7a7a70', '#585a55'];
    for (let x = 35.5; x <= 53.5; x += 3.4)
      for (let z = 13.5; z <= 37.5; z += 4.2) {
        if (r() < 0.18) continue;
        const gx = x + (r() - 0.5) * 0.8, gz = z + (r() - 0.5) * 0.6;
        if (this.pathDist(gx, gz) < 2.4) continue;
        P.tombstone(s, w, gx, gz, (r() - 0.5) * 0.3, tints[(r() * tints.length) | 0]).rotation.z = (r() - 0.5) * 0.25;
      }
    // open graves
    for (const [x, z] of [[41, 31], [51, 18]]) {
      P.box(s, 1.0, 0.05, 2.0, x, 0.02, z, '#120e0a', { shadow: false });
      P.box(s, 1.3, 0.35, 0.6, x + 1.1, 0.17, z, '#3a2e1e');
    }
    this.mausoleum(54, -3);
    this.bench('g', 58.3, 30, -Math.PI / 2, '#ffcf7a');
    this.addLantern('g', 39, 25.5, 10);
    this.addLantern('g', 52, 12);
    this.addLantern('g', 34, 37);
    this.addLantern('g', 45, -7);
    this.addLantern('g', 30, 4);
    for (const [x, z] of [[36, 2], [58, 45], [30, 45], [40, -9], [57, 8]]) this.trees.push({ x, z, s: 0.75 + r() * 0.3, rot: r() * 6, round: true, color: ['#4a3a28', '#3e3428', '#55452f'][(r() * 3) | 0], collide: true });
  }

  mausoleum(x, z) {
    const g = new THREE.Group();
    g.position.set(x, 0, z);
    this.scene.add(g);
    const st = '#6a6c66';
    P.box(g, 7, 0.4, 6.2, 0, 0.2, 0, '#55574f');
    P.box(g, 6, 3.4, 5, 0, 2.0, -0.2, st);
    P.box(g, 6.8, 0.45, 5.8, 0, 3.9, -0.1, '#5a5c56');
    P.box(g, 4.6, 0.9, 0.3, 0, 4.5, 2.5, '#5a5c56', { rot: [0, 0, 0] });
    for (const sx of [-2.4, -1.2, 1.2, 2.4]) P.cyl(g, 0.22, 0.25, 3.4, 8, sx, 2.0, 2.6, '#7a7c76');
    P.box(g, 1.4, 2.4, 0.1, 0, 1.4, 2.32, '#141414');
    this.world.box(x - 3.2, x + 3.2, z - 2.9, z + 2.9, 4, 'stone');
  }

  buildChapel() {
    const s = this.scene, w = this.world, r = this.rng;
    for (const seg of [[-7, -52, 7, -52], [-7, -52, -7, -41], [-7, -38, -7, -34], [7, -52, 7, -45], [7, -42, 7, -34], [-7, -34, -2.2, -34], [2.2, -34, 7, -34]])
      P.ruinWall(s, w, ...seg, 3.2);
    this.altar = P.altarMesh(s, w, 0, -48);
    this.addZoneLight('r', 0, 2.6, -47, '#a070ff', 10, 18);
    for (const [x, z] of [[-4, -38], [4, -38], [-4, -44], [4, -44]]) {
      const h = 1 + r() * 1.6;
      P.cyl(s, 0.42, 0.48, h, 8, x, h / 2, z, '#6e6c66');
      w.circle(x, z, 0.48, h, 'stone');
    }
    // standing stones
    P.GLYPHS.forEach((gl, i) => {
      const a = (i / 6) * Math.PI * 2;
      const st = P.runeStone(s, w, -20 + Math.cos(a) * 5, -28 + Math.sin(a) * 5, gl);
      st.group.rotation.y = Math.atan2(-Math.cos(a), -Math.sin(a)); // glyph faces the circle centre
    });
    const tints = ['#5f625c', '#6d706a', '#55574f'];
    for (let i = 0; i < 12; i++) {
      const p = this.spot('r', 1.2, { x0: 12, x1: 26, z0: -31, z1: -19, pathPad: 2 });
      if (p) P.tombstone(s, w, p[0], p[1], (r() - 0.5) * 0.4, tints[i % 3]).rotation.z = (r() - 0.5) * 0.3;
    }
    this.bench('r', 14, -50, 0, '#c07bff');
    this.addLantern('r', -12, -33);
    this.addLantern('r', 12, -33);
    this.addLantern('r', -46, -24);
    this.addLantern('r', 46, -24);
    this.addLantern('r', -30, -38);
    this.addLantern('r', 30, -38);
  }

  // ------------------------------------------------------------------ vegetation
  buildForest() {
    const r = this.rng;
    const pad = 5;
    for (let j = -pad; j < this.H + pad; j++)
      for (let i = -pad; i < this.W + pad; i++) {
        if (this.ch(i, j) !== '#') continue;
        const edge = this.nearWalk(i, j, 1);
        const x0 = -HALF + i * CELL, z0 = -HALF + j * CELL;
        for (let k = 0; k < 4; k++) {
          if (r() < 0.22) continue;
          const x = x0 + (k & 1 ? 3 : 1) + (r() - 0.5) * 0.9;
          const z = z0 + (k & 2 ? 3 : 1) + (r() - 0.5) * 0.9;
          this.trees.push({ x, z, s: 0.95 + r() * 0.55, rot: r() * 6, round: r() < 0.28, collide: edge ? 'ray' : false });
        }
      }
    // a few trees inside zones for cover
    for (const [zone, n] of Object.entries(this.def.trees))
      for (let i = 0; i < n; i++) {
        const p = this.spot(zone, 2.2, { pathPad: 3.2 });
        if (p) this.trees.push({ x: p[0], z: p[1], s: 0.9 + r() * 0.4, rot: r() * 6, round: r() < 0.5, collide: true });
      }
    this.world.plantTrees(this.trees, r);
  }

  buildScatter() {
    const r = this.rng, w = this.world;
    // grass tufts
    const grass = [];
    const tuft = new THREE.ConeGeometry(0.1, 0.5, 3).translate(0, 0.25, 0);
    for (let j = -2; j < this.H + 2; j++)
      for (let i = -2; i < this.W + 2; i++) {
        const c = this.ch(i, j);
        const zone = this.zones[c];
        const n = zone ? (zone.indoor ? 0 : 9) : c === '#' && this.nearWalk(i, j, 1) ? 5 : 0;
        for (let k = 0; k < n; k++) {
          const x = -HALF + i * CELL + r() * CELL, z = -HALF + j * CELL + r() * CELL;
          if (zone && (this.pathDist(x, z) < 1.6 || this.onFlags(x, z, 0.5) || this.inBuilding(x, z, 0.3) || this.nearGate(x, z, 0.5))) continue;
          const cols = zone ? zone.grass : ['#2a4226', '#30482a'];
          grass.push({ x, z, s: 0.7 + r() * 0.8, sy: 0.6 + r() * 0.9, rot: r() * 6, color: cols[(r() * cols.length) | 0] });
        }
      }
    w.scatter(tuft, grass);

    // edge bushes soften the tree line
    const bushes = [];
    const bushGeo = jitterGeo(new THREE.IcosahedronGeometry(0.8, 0), 0.2, 7);
    for (let j = 0; j < this.H; j++)
      for (let i = 0; i < this.W; i++) {
        if (this.ch(i, j) !== '#') continue;
        for (const [di, dj] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
          const nz = this.zones[this.ch(i + di, j + dj)];
          if (!nz || nz.indoor) continue;
          for (let k = 0; k < 2; k++) {
            const along = (r() - 0.5) * 3.4;
            const x = this.center(i) + di * 1.6 + (dj ? along : 0), z = this.center(j) + dj * 1.6 + (di ? along : 0);
            bushes.push({ x, y: 0.3, z, s: 0.8 + r() * 0.6, sy: 0.6 + r() * 0.3, rot: r() * 6, color: ['#22401f', '#2a4a24', '#1e3a22', '#324d26'][(r() * 4) | 0] });
          }
        }
      }
    w.scatter(bushGeo, bushes, { shadow: true });

    // rocks: arrows glance off these
    const rocks = [];
    const rockGeo = jitterGeo(new THREE.DodecahedronGeometry(0.6, 0), 0.18, 3);
    for (const [zone, n] of Object.entries(this.def.rocks))
      for (let i = 0; i < n; i++) {
        const p = this.spot(zone, 1.4, { pathPad: 2.4 });
        if (!p) continue;
        const s = 0.6 + r() * 0.8;
        rocks.push({ x: p[0], y: 0.15 * s, z: p[1], s, sy: s * (0.6 + r() * 0.3), rot: r() * 6, color: ['#5f625c', '#6d706a', '#55574f'][(r() * 3) | 0] });
        w.circle(p[0], p[1], 0.55 * s, 0.7 * s, 'rock');
      }
    w.scatter(rockGeo, rocks, { shadow: true, receive: true });

    // mushrooms on the forest edge
    const shrooms = [];
    const capGeo = new THREE.ConeGeometry(0.16, 0.12, 6).translate(0, 0.2, 0);
    for (let k = 0; k < 220; k++) {
      const i = (r() * this.W) | 0, j = (r() * this.H) | 0;
      if (this.ch(i, j) !== '#' || !this.nearWalk(i, j, 1)) continue;
      shrooms.push({ x: -HALF + i * CELL + r() * CELL, z: -HALF + j * CELL + r() * CELL, s: 0.7 + r() * 0.8, rot: r() * 6, color: ['#b8432f', '#d9c9a0', '#9a6a3a'][(r() * 3) | 0] });
    }
    w.scatter(capGeo, shrooms);
  }

  /** Zombies claw out of the ground along each zone's tree line. */
  buildSpawns() {
    for (let j = 0; j < this.H; j++)
      for (let i = 0; i < this.W; i++) {
        const c = this.ch(i, j);
        if (!this.zones[c]) continue;
        const inside = this.zones[c].indoor;
        for (const [di, dj] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
          const n = this.ch(i + di, j + dj);
          if (inside) {
            // indoors they come out of the walls: a few points along every outer wall
            if (n === c || this.gateDefs[n]) continue;
            for (const t of [-1.2, 0, 1.2]) {
              const x = this.center(i) + di * 1.3 + (di ? 0 : t), z = this.center(j) + dj * 1.3 + (dj ? 0 : t);
              if (this.nearGate(x, z, 3) || !this.world.isClear(x, z, 0.5)) continue;
              this.spawns[c].push({ x, z });
            }
            continue;
          }
          // outdoors they claw up along the tree line
          if (!this.blocked(n)) continue;
          const x = this.center(i) + di * 1.1, z = this.center(j) + dj * 1.1;
          if (this.nearGate(x, z, 3) || this.inBuilding(x, z, 1.2) || !this.world.isClear(x, z, 0.7)) continue;
          this.spawns[c].push({ x, z });
        }
      }
  }

  // ------------------------------------------------------------------ per frame
  update(dt) {
    this.t += dt;
    const pp = this.game.player.pos;
    this.updateSight(pp);
    const sees = (test) => this.sees(test);
    for (const b of this.buildings) b.update(dt, pp.x, pp.z, sees);
    this.machine?.update(dt);
    const t = this.t;
    this.def.update?.(this, dt);
    // indoor roofs lift while the hunter is inside, in one of the zone's doorways, or looking in from close by
    const inZone = this.zoneAt(pp.x, pp.z), here = this.ch(this.idx(pp.x), this.idx(pp.z));
    for (const [zone, r] of Object.entries(this.roofs)) {
      const inside =
        inZone === zone ||
        (this.gateDefs[here] && this.gateSides(this.idx(pp.x), this.idx(pp.z)).includes(zone)) ||
        (this.unlocked.has(zone) && this.sees((x, z) => this.zoneAt(x, z) === zone));
      const t = inside ? 0 : 1;
      if (r.opacity === t) continue;
      r.opacity += (t - r.opacity) * (1 - Math.exp(-dt * 10));
      if (Math.abs(t - r.opacity) < 0.01) r.opacity = t;
      r.mat.opacity = r.opacity;
      r.group.visible = r.opacity > 0.01;
      r.cut.value = r.opacity >= 1 ? r.h + 1 : CUT + (r.h + 0.6 - CUT) * r.opacity;
    }
    // zone lights fade up after unlock
    for (const z of this.lit)
      for (const l of this.zoneLights[z]) {
        l.light.intensity += (l.peak - l.light.intensity) * (1 - Math.exp(-dt * 1.5));
        if (this.zones[z].flicker) l.light.intensity = l.peak * (0.85 + Math.sin(t * 2.1) * 0.15);
      }

    for (const g of this.gates) {
      if (!g.open || g.done) continue;
      g.anim += dt;
      if (g.hinges) {
        const k = Math.min(1, g.anim / 0.9), e = 1 - (1 - k) ** 3;
        g.hinges[0].rotation.y = e * 1.45;
        g.hinges[1].rotation.y = -e * 1.45;
        if (k >= 1) g.done = true;
        continue;
      }
      for (const m of g.group.children) {
        const v = m.userData.v, w = m.userData.w;
        if (!v) continue;
        v.y -= 16 * dt;
        m.position.addScaledVector(v, dt);
        m.rotation.x += w.x * dt;
        m.rotation.y += w.y * dt;
        m.rotation.z += w.z * dt;
        if (m.position.y < 0.3 && v.y < 0) {
          v.multiplyScalar(0.45);
          v.y = Math.abs(v.y) * 0.3;
          w.multiplyScalar(0.5);
        }
      }
      if (g.anim > 1.4) g.group.position.y -= dt * 1.2;
      if (g.anim > 3) {
        g.group.removeFromParent();
        g.done = true;
      }
    }
  }

  // ------------------------------------------------------------------ minimap
  drawMiniBase(size) {
    const c = (this.miniBase ??= document.createElement('canvas'));
    c.width = c.height = size;
    const ctx = c.getContext('2d');
    const s = size / this.W;
    ctx.fillStyle = '#0b110c';
    ctx.fillRect(0, 0, size, size);
    for (let j = 0; j < this.H; j++)
      for (let i = 0; i < this.W; i++) {
        const ch = this.ch(i, j);
        if (ch === '#') continue;
        if (ch === '~') ctx.fillStyle = '#173a40';
        else if (ch === '%') ctx.fillStyle = '#3a3633';
        else if (this.zones[ch]) ctx.fillStyle = this.unlocked.has(ch) ? this.zones[ch].mini : '#2b302b';
        else {
          const g = this.gates.find((q) => q.id === ch);
          ctx.fillStyle = g && g.open ? '#6a5a40' : '#d0402e';
        }
        ctx.fillRect(i * s, j * s, s + 0.5, s + 0.5);
      }
    // building walls
    const k = size / (2 * HALF);
    ctx.fillStyle = '#2a1e12';
    for (const r of this.indoorWalls) ctx.fillRect((r[0] + HALF) * k, (r[2] + HALF) * k, Math.max(1, (r[1] - r[0]) * k), Math.max(1, (r[3] - r[2]) * k));
    for (const b of this.buildings) for (const r of b.walls) ctx.fillRect((r[0] + HALF) * k, (r[2] + HALF) * k, Math.max(1, (r[1] - r[0]) * k), Math.max(1, (r[3] - r[2]) * k));
    // tool benches (amber) and the Odditron (teal)
    const mark = (x, z, col) => {
      ctx.fillStyle = '#06121a';
      ctx.fillRect((x + HALF) * k - 3.5, (z + HALF) * k - 3.5, 7, 7);
      ctx.fillStyle = col;
      ctx.fillRect((x + HALF) * k - 2.5, (z + HALF) * k - 2.5, 5, 5);
    };
    for (const b of this.benches) mark(b.x, b.z, '#ffb347');
    if (this.machine) mark(this.machine.x, this.machine.z, '#5ff0d0');
    this.miniDirty = false;
    this.miniSize = size;
  }

  drawMinimap(ctx, size, player, zombies, arrows = [], pickups = []) {
    if (this.miniDirty || this.miniSize !== size || !this.miniBase) this.drawMiniBase(size);
    ctx.clearRect(0, 0, size, size);
    ctx.drawImage(this.miniBase, 0, 0);
    const k = size / (2 * HALF);
    // arrows lying around to collect
    ctx.fillStyle = '#ffe08a';
    for (const a of arrows) if (a.recoverable && !a.live) ctx.fillRect((a.pos.x + HALF) * k - 1, (a.pos.z + HALF) * k - 1, 2, 2);
    ctx.fillStyle = '#ff3b2a';
    for (const z of zombies) ctx.fillRect((z.pos.x + HALF) * k - 1.5, (z.pos.z + HALF) * k - 1.5, 3, 3);
    // weapons waiting to be picked up: pulsing cyan diamond, outlined so it reads on any tile
    const r = 3.5 + 1.2 * Math.sin(performance.now() / 180);
    ctx.lineWidth = 1.5;
    ctx.strokeStyle = '#06121a';
    ctx.fillStyle = '#6fe6ff';
    for (const w of pickups) {
      const x = (w.pos.x + HALF) * k, z = (w.pos.z + HALF) * k;
      ctx.beginPath();
      ctx.moveTo(x, z - r);
      ctx.lineTo(x + r, z);
      ctx.lineTo(x, z + r);
      ctx.lineTo(x - r, z);
      ctx.closePath();
      ctx.stroke();
      ctx.fill();
    }
    const px = (player.pos.x + HALF) * k, pz = (player.pos.z + HALF) * k, a = player.facing;
    ctx.save();
    ctx.translate(px, pz);
    ctx.rotate(-a);
    ctx.fillStyle = '#ffffff';
    ctx.beginPath();
    ctx.moveTo(0, 5);
    ctx.lineTo(3.5, -3.5);
    ctx.lineTo(-3.5, -3.5);
    ctx.closePath();
    ctx.fill();
    ctx.restore();
  }
}
