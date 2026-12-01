import * as THREE from 'three';
import * as P from '../props.js';
import { Building, door, win } from '../buildings.js';
import { glintSprite } from '../weapons.js';
import { setNameStyle } from '../perks.js';
import { PAL } from '../fx.js';
import { rand } from '../util.js';
import { Q, grp, mesh, waterMesh, chain, textPlate, hullPlate, mat, glowMat } from './hm-kit.js';
import { buildMill } from './hm-mill.js';
import { buildAbbey } from './hm-abbey.js';
import { hallowmereQuest } from '../quest.js';
import { Reliquary } from '../reliquary.js';
import { buildFaith } from './hm-faith.js';

// Hallowmere: a walled-off medieval valley on a lake. Something fell into the lake centuries ago.
// Zones (south to north): the Breach (start), the Village, the Mill & Weir (west), the Abbey and
// Pilgrims' Landing on the shore. The lake itself is out of bounds.

const C = (arr) => arr.map((c) => new THREE.Color(c));

/** 32 x 32 tiles of 4 m, drawn as rectangles; row 0 = north. '%' is solid masonry between interiors. */
function makeLayout() {
  const N = 32, g = Array.from({ length: N }, () => Array(N).fill('#'));
  const fill = (c, i0, j0, i1, j1) => {
    for (let j = j0; j <= j1; j++) for (let i = i0; i <= i1; i++) g[j][i] = c;
  };
  for (let j = 1; j < N; j++) for (let i = 1; i < N - 1; i++) if (((i - 15.5) / 14) ** 2 + ((j - 2.2) / 3) ** 2 < 1) g[j][i] = '~';
  fill('~', 1, 3, 2, 27); // the river, down from the southern hills into the lake
  fill('p', 3, 4, 9, 9); // Pilgrims' Landing
  fill('a', 11, 4, 12, 8); // abbey grounds: west walk...
  fill('a', 13, 8, 23, 8); // ...the strip along the church's south wall...
  fill('a', 11, 9, 29, 12); // ...cloister and graveyard
  fill('c', 14, 4, 23, 7); // THE CHURCH (indoor)
  fill('k', 25, 4, 28, 7); // THE CRYPT (indoor)
  fill('%', 13, 4, 13, 7); // the church's thick west front
  fill('%', 24, 4, 24, 8); // church / crypt party wall
  fill('%', 25, 8, 28, 8); // crypt's south wall
  fill('m', 3, 13, 9, 25); // the Mill & Weir (yard)
  fill('n', 3, 16, 5, 18); // THE MILL (indoor)
  fill('%', 6, 16, 6, 18); // mill's thick east wall
  fill('v', 11, 14, 22, 24); // Hallowmere Village
  fill('b', 13, 26, 20, 30); // the Breach
  for (const [i, j] of [[29, 12], [29, 9], [11, 12], [3, 25], [9, 25], [11, 24], [22, 24], [22, 14], [13, 30], [20, 30], [9, 4]]) g[j][i] = '#';
  fill('A', 16, 25, 17, 25);
  fill('B', 10, 18, 10, 19);
  fill('C', 17, 13, 18, 13);
  fill('D', 10, 6, 10, 7);
  fill('E', 6, 17, 6, 17);
  fill('F', 13, 6, 13, 6);
  fill('G', 24, 5, 24, 5);
  fill('H', 26, 8, 26, 8);
  return g.map((r) => r.join(''));
}

const STONE = C(['#5a5a54', '#4e4f4a', '#63625a', '#55564f']);

const ZONES = {
  b: { name: 'THE BREACH', floor: C(['#3d4529', '#46472c', '#413f29', '#3a4227']), grass: ['#3f5a2c', '#4a6630', '#36502a'], mini: '#8a7448' },
  v: { name: 'HALLOWMERE VILLAGE', floor: C(['#4a4230', '#433c2b', '#4f4633', '#3e3828']), grass: ['#4a5a2c', '#56602f', '#3f5028'], mini: '#a68a5a' },
  m: { name: 'THE MILL & WEIR', floor: C(['#36432f', '#3c4a33', '#33402c', '#404a35']), grass: ['#3d5a2e', '#466632', '#35502c'], mini: '#6a9a7a' },
  n: { name: 'THE MILL', indoor: { h: 3.6, wall: '#7a6a52', roof: '#5a4a32' }, floor: C(['#4a3d2c', '#433726', '#4f422f', '#47392a']), grass: [], mini: '#b08a5a' },
  a: { name: 'THE ABBEY', floor: C(['#383d33', '#3f4339', '#33372e', '#3b3c33']), grass: ['#44523a', '#4c5a40', '#3a4632'], mini: '#8f8aa0' },
  c: { name: 'THE CHURCH', indoor: { h: 5.4, wall: '#6e6a62', roof: '#3a3c40', open: [[14, 4], [23, 5], [23, 6]] }, floor: STONE, grass: [], mini: '#b0a0c8' },
  k: { name: 'THE CRYPT', indoor: { h: 3.2, wall: '#4f4c46', roof: '#2e2e30' }, floor: C(['#3a3834', '#33312d', '#403d38', '#37352f']), grass: [], mini: '#6a6078' },
  p: { name: "PILGRIMS' LANDING", floor: C(['#3b4237', '#424a3d', '#363d33', '#3e4439']), grass: ['#3a5236', '#42583a', '#344a30'], mini: '#7aa0b0' },
};

const GATES = {
  A: { name: 'Rotten Palisade', cost: 750, opens: 'v', style: 'logs' },
  B: { name: 'Overgrown Lane', cost: 1000, opens: 'm', style: 'bramble' },
  C: { name: 'Chained Abbey Gate', cost: 1250, opens: 'a', style: 'iron' },
  D: { name: 'Collapsed Passage', cost: 1250, opens: 'p', style: 'rubble' },
  E: { name: 'Mill Door', cost: 750, opens: 'n', style: 'door' },
  F: { name: 'Church Doors', cost: 1000, opens: 'c', style: 'door' },
  G: { name: 'Crypt Stair', cost: 1000, opens: 'k', style: 'door' },
  H: { name: 'Charnel Door', cost: 1250, opens: 'k', style: 'door' },
};

const PATHS = [
  [[4, 54], [4, 38], [4, 14], [6, 0], [8, -10], [8, -18], [-4, -20], [-16, -28], [-16, -38], [-12, -38]], // Breach -> crossroads -> abbey -> church doors
  [[4, 14], [-10, 13], [-22, 12], [-30, 9], [-36, 6]], // crossroads -> mill door
  [[-34, 9], [-42, 20], [-49, 28]], // -> sluice
  [[-31, 9], [-29, -6]], // -> coil house
  [[4, 24], [10, 27.5], [13.5, 27.5]], // -> tavern
  [[-16, -30], [-22, -36], [-30, -36], [-36, -44], [-36, -48]], // -> landing, jetty
  [[8, -18], [30, -21], [42, -26], [42, -28]], // -> charnel door
];

export const HALLOWMERE = {
  id: 'hallowmere',
  title: 'HALLOWMERE',
  layout: makeLayout(),
  zones: ZONES,
  gates: GATES,
  paths: PATHS,
  flagstones: [
    { minX: -1, maxX: 9, minZ: 9.5, maxZ: 19.5 }, // crossroads square
    { minX: 17, maxX: 27, minZ: -25, maxZ: -15 }, // cloister garth
    { minX: -12, maxX: 32, minZ: -32, maxZ: -29.5 }, // walk along the church
  ],
  start: [4, 53],
  startZone: 'b',
  trees: { b: 4, v: 3, m: 6, a: 4, p: 3 },
  rocks: { b: 5, v: 3, m: 6, a: 4, p: 4 },
  // shrines to the Mended, asleep until the star-glass is given back to the lake
  buffSpots: [
    { id: 'stride', x: -17, z: 12, rot: 0.5, saint: 'shepherd' },
    { id: 'gleaner', x: -44, z: 34, rot: 0.5, saint: 'widow' },
    { id: 'bearhide', x: -12.7, z: -40, rot: -0.55, saint: 'woodcutter' },
    { id: 'wind', x: 40.5, z: -44.62, rot: 0, saint: 'girl', low: true },
  ],
  shrinesAsleep: true,
  build(map) {
    setNameStyle('medieval');
    map.hm = {};
    buildLake(map);
    buildBreach(map);
    buildVillage(map);
    buildMill(map);
    buildAbbey(map);
    buildLanding(map);
    buildFaith(map);
    map.machine = new Reliquary(map, map.hm.altar.x, map.hm.altar.z, map.hm.altar.yaw);
  },
  update(map, dt) {
    const hm = map.hm, t = map.t;
    const f = hm.fire;
    f.light.intensity = 16 + Math.sin(t * 13) * 2.5 + Math.sin(t * 7.3) * 2 + Math.random() * 1.5;
    f.flames.forEach((m, i) => {
      m.scale.y = 1 + Math.sin(t * (9 + i * 3) + i) * 0.18;
      m.rotation.y = t * (1 + i);
    });
    if (Math.random() < dt * 14) map.game.fx.spawn(9 + rand(-0.4, 0.4), 0.7, 50 + rand(-0.4, 0.4), rand(-0.3, 0.3), rand(1.2, 2.6), rand(-0.3, 0.3), rand(0.03, 0.06), rand(1, 2.2), PAL.fire[(Math.random() * 4) | 0], -0.4, 0.6);
    // the Lantern: the lake breathes, and flares when the dead stand up
    hm.lakeFlare = Math.max(0, (hm.lakeFlare || 0) - dt * 0.7);
    const k = 0.45 + Math.sin(t * 0.7) * 0.08 + hm.lakeFlare * 2.2;
    hm.lake.material.emissiveIntensity = k;
    hm.shipMat.emissiveIntensity = 0.6 + Math.sin(t * 1.3) * 0.25 + hm.lakeFlare * 3;
    hm.lakeLight.intensity = hm.lakeFlare * 60;
    // forge coals
    hm.coals.material.emissiveIntensity = 1.2 + Math.sin(t * 3.1) * 0.3 + Math.random() * 0.2;
    // the crank glints in the cage
    const gl = hm.gibbet.glint;
    if (gl.parent) {
      gl.material.opacity = Math.max(0, Math.sin(t * 1.7)) ** 6;
      gl.material.rotation = t * 0.6;
    }
  },
  quest: (game) => hallowmereQuest(game),
  /** Each wave the Lantern pulses. */
  onWave(map) {
    map.hm.lakeFlare = 1;
  },
};

// ======================================================================= lake
function buildLake(map) {
  const hm = map.hm;
  const lakeMat = new THREE.MeshLambertMaterial({ color: '#0f2c33', emissive: '#0d5a5a', emissiveIntensity: 0.5, transparent: true, opacity: 0.84, depthWrite: false });
  hm.lake = waterMesh(map, (x, z) => !(x < -50.5 && z > -40), lakeMat);
  // the "star": a disc with a ring of lights, lying on the lakebed
  const ship = grp(map.scene, 6, -0.35, -53);
  hm.shipMat = glowMat('#8ff6ff', 0.6);
  mesh(ship, new THREE.CylinderGeometry(8.5, 9.5, 0.3, 24), '#0a1618', 0, 0, 0, { shadow: false });
  mesh(ship, new THREE.CylinderGeometry(3, 4, 0.5, 16), '#0d1d20', 0, 0.2, 0, { shadow: false });
  for (let i = 0; i < 14; i++) {
    const a = (i / 14) * Math.PI * 2;
    mesh(ship, new THREE.BoxGeometry(0.5, 0.2, 0.5), null, Math.cos(a) * 7, 0.2, Math.sin(a) * 7, { material: hm.shipMat, shadow: false });
  }
  ship.rotation.set(0.06, 0.4, -0.04); // settled at a tilt
  hm.lakeLight = new THREE.PointLight('#7ff0ff', 0, 60, 1.2);
  hm.lakeLight.position.set(6, 6, -50);
  hm.lakeLight.layers.enableAll();
  map.scene.add(hm.lakeLight);
}

// ======================================================================= the breach
function buildBreach(map) {
  const s = map.scene, w = map.world, hm = map.hm;
  // the crown's wall, fallen in where the poacher came through
  P.ruinWall(s, w, -12, 58.6, 1, 58.6, 3.8);
  P.ruinWall(s, w, 8, 58.6, 20, 58.6, 3.8);
  const r = map.rng;
  for (let i = 0; i < 9; i++) P.box(s, 0.6 + r() * 0.6, 0.4 + r() * 0.5, 0.6 + r() * 0.5, 1.5 + r() * 6, 0.2, 57.5 + r() * 2, ['#6e6c66', '#5f5d58'][i % 2], { rot: [r() * 0.4, r() * 3, r() * 0.3] });
  // poacher's camp
  hm.fire = P.campfire(s, w, 9, 50);
  P.box(s, 0.9, 0.12, 2.0, 12, 0.06, 52.5, '#5a4a32', { rot: [0, 0.3, 0] });
  P.box(s, 0.5, 0.45, 0.35, 12.6, 0.22, 50.6, '#4a3a26');
  const lean = grp(s, 12.5, 0, 53.8, 0.3);
  P.box(lean, 2.6, 0.06, 1.8, 0, 1.0, 0, '#3e4a2e', { rot: [0.75, 0, 0] });
  for (const x of [-1.2, 1.2]) P.box(lean, 0.08, 1.7, 0.08, x, 0.85, -0.55, '#3a2818');
  w.box(11, 14, 53, 55, 1.4, 'prop');
  map.bench('b', 17.6, 46, -Q, '#c9a46c');
  watchPost(map);
  map.addLantern('b', 1, 44, 8);
  map.addLantern('b', 14, 42);
  map.addLantern('b', -9, 54);
}

/** The crown's watch post: half-fallen, and the abbot's last orders still pinned to the wall. */
function watchPost(map) {
  const b = new Building(map, 'WATCH POST', -5, 48, 1, { wallH: 2.6, wall: '#6a675e', seam: '#57544c', trim: '#3a3026' });
  b.floor(-2.5, -2, 2.5, 2, '#4a473f');
  b.wallX(2, -2.5, 2.5, [door(0.5, 1.2)]);
  b.wallX(-2, -2.5, 2.5, [win(1, 0.6, { sill: 1.3, broken: true })]);
  b.wallZ(-2.5, -2, 2, [], { h: 1.5 }); // tumbled
  b.wallZ(2.5, -2, 2, [win(0, 0.7, { board: -1 })]);
  for (const [x, z] of [[-2.5, -2], [2.5, -2], [-2.5, 2], [2.5, 2]]) b.post(x, z, 2.65, 0.32);
  b.room(-2.5, -2, 2.5, 2);
  b.shed(-2.5, -2, 2.5, 2, { hi: 3.0, lo: 2.6, low: '+z', color: '#4a4440' });
  // table, stool, a rusted helmet
  b.solid(1.4, 0.75, 0.7, 1.2, 0.375, -1.4, '#5a4430');
  b.box('solid', 0.36, 0.22, 0.36, 0.8, 0.86, -1.4, '#6a6a6a');
  b.box('solid', 0.4, 0.45, 0.4, 1.2, 0.22, -0.6, '#4a3a28');
  b.spot('watch post table', 1.5, 0.78, -1.3, 'flat', 0.4, [1.2, 0.3]);
  // the orders, pinned up: parchment on the inside of the back wall
  const note = textPlate("THE ABBOT'S\nLAST ORDERS", 0.62, 0.8, { bg: '#d8c9a0', fg: '#4a3420', font: 'bold 44px Georgia, serif' });
  const [nx, nz] = b.w(-1.2, -1.86);
  note.position.set(nx, 1.5, nz);
  note.rotation.y = b.turns * Q;
  map.scene.add(note);
  const [sx, sz] = b.w(-1.2, -0.9);
  map.hm.orders = { x: sx, z: sz, note };
  map.buildings.push(b.bake());
  map.macheteSpots.push(...b.spots);
}

// ======================================================================= the village
function buildVillage(map) {
  const s = map.scene, w = map.world, hm = map.hm;
  gibbet(map, 4, 14.6);
  // the well (its lid is no lid anyone in the valley could have made)
  const well = grp(s, -4, 0, 22);
  mesh(well, new THREE.CylinderGeometry(1.0, 1.1, 0.85, 10), '#6a675e', 0, 0.42, 0);
  hullPlate(well, 1.7, 1.7, 0, 0.9, 0, [0, 0.4, 0]);
  for (const x of [-1, 1]) mesh(well, new THREE.BoxGeometry(0.14, 2.2, 0.14), '#4a3622', x, 1.1, 0);
  mesh(well, new THREE.BoxGeometry(2.3, 0.14, 0.14), '#4a3622', 0, 2.2, 0);
  w.circle(-4, 22, 1.15, 1.0, 'stone');

  tavern(map);
  smithy(map);
  cottage(map, 'COTTAGE', -12, 27, 1);
  const c2 = cottage(map, 'COTTAGE', 19, 9, 3, { bake: false });
  const [hx, hz] = c2.w(-1.5, 2.75);
  hullPlate(s, 1.1, 2.0, hx, 1.0, hz, [Q - 0.25, c2.turns * Q, 0]); // salvaged plate for a door
  map.buildings.push(c2.bake());
  cottage(map, 'COTTAGE', -6, -1, 0, { wall: '#7a6e5a' });
  cottage(map, 'COTTAGE', -12, 18, 0, { wall: '#6e6250' });
  // orchard
  for (const [x, z] of [[16, -4], [20, -1.5], [23.5, -4.5], [18, 2], [24, 1.5], [13.5, 2.5], [26, -1]]) map.trees.push({ x, z, s: 0.62 + map.rng() * 0.2, rot: map.rng() * 6, round: true, color: ['#3e5a2a', '#4a6630', '#36502a'][(map.rng() * 3) | 0], collide: true });
  for (const [x, z, l] of [[-2, 9, 8], [11, 19, 0], [0, 31, 0], [-15, 11, 0], [14, -2, 0], [-17, 31, 0]]) map.addLantern('v', x, z, l);
}

/** Gibbet over the crossroads: a cage on a chain, a skeleton in it, and the sluice crank under its ribs. */
function gibbet(map, x, z) {
  const s = map.scene, hm = map.hm;
  const g = grp(s, 0, 0, 0);
  mesh(g, new THREE.BoxGeometry(0.32, 5.6, 0.32), '#3a2a1c', x + 2.8, 2.8, z);
  mesh(g, new THREE.BoxGeometry(3.4, 0.24, 0.24), '#3a2a1c', x + 1.2, 5.3, z);
  mesh(g, new THREE.BoxGeometry(0.16, 1.6, 0.16), '#3a2a1c', x + 2.25, 4.75, z, { rot: [0, 0, -0.75] });
  map.world.circle(x + 2.8, z, 0.24, 5.6, 'tree');
  const top = 5.18, cageTop = 3.75;
  const ch = chain(s, x, top, z, top - cageTop);
  const cage = grp(s, x, cageTop - 1.65, z);
  const iron = mat('#2a2a2e');
  for (let i = 0; i < 10; i++) {
    const a = (i / 10) * Math.PI * 2;
    mesh(cage, new THREE.BoxGeometry(0.035, 1.6, 0.035), null, Math.cos(a) * 0.42, 0.8, Math.sin(a) * 0.42, { material: iron });
  }
  for (const y of [0.02, 0.8, 1.6]) mesh(cage, new THREE.TorusGeometry(0.42, 0.025, 4, 14), null, 0, y, 0, { rot: [Q, 0, 0], material: iron });
  mesh(cage, new THREE.ConeGeometry(0.44, 0.3, 10), null, 0, 1.72, 0, { material: iron });
  mesh(cage, new THREE.CylinderGeometry(0.42, 0.42, 0.03, 10), '#2e2620', 0, 0.02, 0);
  // what's left of the last poor soul
  const bone = '#cfc6ad';
  mesh(cage, new THREE.BoxGeometry(0.2, 0.2, 0.2), bone, 0.05, 1.05, -0.08, { rot: [0.4, 0.3, 0.2] });
  for (let i = 0; i < 4; i++) mesh(cage, new THREE.BoxGeometry(0.28, 0.025, 0.04), bone, 0, 0.7 - i * 0.09, -0.12, { rot: [0.3, 0, 0] });
  mesh(cage, new THREE.BoxGeometry(0.05, 0.5, 0.05), bone, 0, 0.55, -0.18, { rot: [0.3, 0, 0] });
  for (const sx of [-1, 1]) mesh(cage, new THREE.BoxGeometry(0.04, 0.6, 0.04), bone, sx * 0.16, 0.3, 0.05, { rot: [1.3, 0, sx * 0.3] });
  // the crank: a bent iron handle, lying across the cage floor
  const crank = crankMesh();
  crank.position.set(0.1, 0.08, 0.12);
  crank.rotation.set(Q, 0.6, 0);
  cage.add(crank);
  const glint = glintSprite();
  glint.position.set(0.1, 0.35, 0.12);
  cage.add(glint);
  hm.gibbet = { x, z, chain: ch, cage, crank, glint, chainY: (top + cageTop) / 2, post: g };
}

/** The sluice crank (shared with the socket model). Shaft along +y, handle out along +x. */
export function crankMesh() {
  const g = new THREE.Group();
  const m = mat('#3a3734');
  mesh(g, new THREE.BoxGeometry(0.07, 0.7, 0.07), null, 0, 0.35, 0, { material: m });
  mesh(g, new THREE.BoxGeometry(0.5, 0.07, 0.07), null, 0.22, 0.68, 0, { material: m });
  mesh(g, new THREE.CylinderGeometry(0.045, 0.045, 0.26, 6), '#5a4430', 0.45, 0.8, 0);
  mesh(g, new THREE.BoxGeometry(0.14, 0.14, 0.14), null, 0, 0.02, 0, { material: m });
  return g;
}

export function cottage(map, name, x, z, turns, { w = 6, d = 5, wall = '#7a6a52', roof = '#7a6a3a', bake = true } = {}) {
  const b = new Building(map, name, x, z, turns, { wallH: 2.5, wall, seam: '#5e5040', trim: '#3a2c1e' });
  const hw = w / 2, hd = d / 2;
  b.floor(-hw, -hd, hw, hd, '#4a3d2c', '#3d3224');
  b.wallX(hd, -hw, hw, [door(0.5, 1.2), win(-1.7, 0.8)]);
  b.wallX(-hd, -hw, hw, [win(1.2, 0.8, { sill: 1.1 })]);
  b.wallZ(-hw, -hd, hd, [win(0, 0.8, { board: 1 })]);
  b.wallZ(hw, -hd, hd);
  for (const [px, pz] of [[-hw, -hd], [hw, -hd], [-hw, hd], [hw, hd]]) b.post(px, pz, 2.55, 0.28);
  b.room(-hw, -hd, hw, hd);
  b.gable(-hw, -hd, hw, hd, { rise: 1.9, ov: 0.45, color: roof, shingle: '#5e5230' });
  // hearth, cot, table
  b.solid(1.2, 0.8, 0.6, -hw + 0.9, 0.4, -hd + 0.45, '#5f5d58');
  b.glow(0.6, 0.06, 0.3, -hw + 0.9, 0.82, -hd + 0.55, '#ff8a3a', 0.6);
  b.solid(0.9, 0.35, 1.8, hw - 0.6, 0.18, -hd + 1.3, '#5a4430');
  b.solid(0.9, 0.7, 0.7, 0.4, 0.35, -0.2, '#6b4e34');
  if (bake) {
    map.buildings.push(b.bake());
    map.macheteSpots.push(...b.spots);
  }
  return b;
}

function tavern(map) {
  const b = new Building(map, 'THE DROWNED LANTERN', 17, 27, 3, { wallH: 2.9, wall: '#8a7c62', seam: '#6e624c', trim: '#3a2a1c' });
  b.floor(-4.5, -3.5, 4.5, 3.5, '#4a3524', '#3a291c');
  b.wallX(3.5, -4.5, 4.5, [door(0.5, 1.4), win(-2.6, 1.1), win(3.0, 0.9)]);
  b.wallX(-3.5, -4.5, 4.5, [win(-1.5, 0.9), win(2, 0.9)]);
  b.wallZ(-4.5, -3.5, 3.5, [win(0, 0.9, { broken: true })]);
  b.wallZ(4.5, -3.5, 3.5, [door(-1.5, 1.0)]);
  for (const [x, z] of [[-4.5, -3.5], [4.5, -3.5], [-4.5, 3.5], [4.5, 3.5]]) b.post(x, z, 2.95, 0.3);
  b.room(-4.5, -3.5, 4.5, 3.5);
  b.gable(-4.5, -3.5, 4.5, 3.5, { rise: 2.0, ov: 0.4, color: '#6e5a34', shingle: '#58482a' });
  // bar along the back, barrels behind it, tables
  b.solid(4.2, 1.05, 0.6, -1.6, 0.52, -1.8, '#5a3d24');
  b.box('solid', 4.3, 0.06, 0.7, -1.6, 1.07, -1.8, '#6b4a2c');
  for (const x of [-3.4, -2.6, -1.8]) b.cyl('solid', 0.32, 0.32, 0.8, 8, x, 0.4, -3.0, '#5a3d24', { rot: [Q, 0, 0] });
  b.collide(-3.8, -3.4, -1.4, -2.6, 0.8, 'prop');
  b.spot('tavern bar', -0.6, 1.1, -1.8, 'flat', 0.2, [-0.6, -0.9]);
  for (const [x, z] of [[1.8, 1.4], [-2.2, 1.6], [3.2, -1.2]]) {
    b.cyl('solid', 0.55, 0.55, 0.06, 8, x, 0.74, z, '#6b4a2c');
    b.cyl('solid', 0.08, 0.1, 0.72, 6, x, 0.36, z, '#4a3420');
    b.collide(x - 0.45, z - 0.45, x + 0.45, z + 0.45, 0.8, 'prop');
    for (const [dx, dz] of [[0.75, 0], [-0.75, 0]]) b.cyl('solid', 0.18, 0.18, 0.42, 6, x + dx, 0.21, z + dz, '#4a3420');
  }
  b.solid(1.4, 1.1, 0.6, 3.6, 0.55, -3.0, '#5f5d58');
  b.glow(0.7, 0.1, 0.3, 3.6, 0.5, -2.68, '#ff7a2a', 0.8);
  // the sign: a lantern sinking under waves
  const sign = textPlate('THE DROWNED\nLANTERN', 1.2, 0.55, { bg: '#3a2a1a', fg: '#d8c9a0', font: 'bold 52px Georgia, serif' });
  const [sx, sz] = b.w(-1.8, 4.1);
  sign.position.set(sx, 2.3, sz);
  sign.rotation.y = b.turns * Q;
  map.scene.add(sign);
  map.buildings.push(b.bake());
  map.macheteSpots.push(...b.spots);
}

function smithy(map) {
  const b = new Building(map, 'SMITHY', -12, 4, 1, { wallH: 2.7, wall: '#5f5c54', seam: '#4c4a44', trim: '#3a2a1c' });
  b.floor(-3.5, -3, 3.5, 3, '#3f3c36');
  b.wallX(3, -3.5, 3.5, [door(0, 4.4, { head: 2.4 })]);
  b.wallX(-3, -3.5, 3.5, [win(1.5, 0.9)]);
  b.wallZ(-3.5, -3, 3, []);
  b.wallZ(3.5, -3, 3, [win(0, 0.9)]);
  for (const [x, z] of [[-3.5, -3], [3.5, -3], [-3.5, 3], [3.5, 3]]) b.post(x, z, 2.75, 0.3);
  b.room(-3.5, -3, 3.5, 3);
  b.gable(-3.5, -3, 3.5, 3, { rise: 1.4, ov: 0.35, color: '#4e4842', shingle: '#3e3a36' });
  const [bx, bz] = b.w(0.8, -2.4);
  map.bench('v', bx, bz, b.turns * Q, '#ffb347');
  // forge and anvil
  b.solid(1.4, 0.9, 1.2, -2.5, 0.45, -1.9, '#55534e');
  map.hm.coals = b.glow(1.0, 0.08, 0.8, -2.5, 0.92, -1.9, '#ff6a1a', 1.3);
  b.box('solid', 0.6, 1.4, 0.6, -2.5, 1.6, -2.2, '#4a4844');
  b.solid(0.7, 0.55, 0.35, 2.2, 0.28, 0.3, '#3a3a3e');
  b.box('solid', 0.9, 0.18, 0.4, 2.2, 0.62, 0.3, '#2e2e32');
  b.spot('anvil', 2.2, 0.72, 0.3, 'flat', 0.1, [1.2, 1.1]);
  const [lx, lz] = b.w(-2.5, -1.2);
  map.addZoneLight('v', lx, 1.4, lz, '#ff7a2a', 5, 7);
  const bk = b.bake();
  // the coals glow is baked into a merged mesh; keep a handle on its material
  map.hm.coals = { material: bk.root.children.find((m) => m.material?.emissiveIntensity > 1)?.material || glowMat('#ff6a1a', 1.3) };
  map.buildings.push(bk);
  map.macheteSpots.push(...b.spots);
}

// ======================================================================= pilgrims' landing
function buildLanding(map) {
  const s = map.scene, w = map.world;
  // jetty out over the water
  const jetty = grp(s, -36, 0, -47.5);
  for (let i = 0; i < 14; i++) mesh(jetty, new THREE.BoxGeometry(2.2, 0.08, 0.32), i % 3 ? '#5e4a32' : '#54422c', 0, 0.32, -i * 0.42 - 0.2, { rot: [0, (Math.random() - 0.5) * 0.05, 0] });
  for (let i = 0; i < 4; i++) for (const x of [-1.05, 1.05]) mesh(jetty, new THREE.CylinderGeometry(0.1, 0.12, 1.2, 6), '#3a2a1c', x, 0.1, -i * 1.8 - 0.3);
  mesh(jetty, new THREE.BoxGeometry(1.0, 0.3, 2.6), '#3e3020', 1.9, 0.1, -4.2, { rot: [0.08, 0.3, 0.12] }); // a sunk boat
  // hostel
  const h = new Building(map, "PILGRIMS' HOSTEL", -44, -28, 0, { wallH: 2.7, wall: '#7a7262', seam: '#625c4e', trim: '#3a2c1e' });
  h.floor(-4.5, -3, 4.5, 3, '#4a3d2c', '#3d3224');
  h.wallX(3, -4.5, 4.5, [door(0.5, 1.3), win(-2.6, 0.9), win(3.0, 0.8)]);
  h.wallX(-3, -4.5, 4.5, [win(-2, 0.8), win(2, 0.8)]);
  h.wallZ(-4.5, -3, 3, [win(0, 0.8)]);
  h.wallZ(4.5, -3, 3, []);
  for (const [x, z] of [[-4.5, -3], [4.5, -3], [-4.5, 3], [4.5, 3]]) h.post(x, z, 2.75, 0.3);
  h.room(-4.5, -3, 4.5, 3);
  h.gable(-4.5, -3, 4.5, 3, { rise: 1.9, ov: 0.4, color: '#5a5030', shingle: '#4a4228' });
  for (const x of [-3.4, -1.6, 2.0, 3.6]) {
    h.solid(0.9, 0.35, 1.9, x, 0.18, -1.9, '#5a4430');
    h.box('solid', 0.8, 0.06, 1.7, x, 0.38, -1.9, '#6a5a44');
  }
  h.spot('hostel bunk', 2.0, 0.42, -1.6, 'flat', 1.4, [2.0, -0.4]);
  // pilgrim badges nailed by the door (and a nail through the one with the star on it)
  for (let i = 0; i < 5; i++) h.box('fade', 0.12, 0.14, 0.02, -1 + i * 0.25, 1.7, 3.13, i === 2 ? '#a08a4a' : '#8a8478');
  map.buildings.push(h.bake());
  map.macheteSpots.push(...h.spots);
  // bottling house: racks of the lake's "holy water"
  const b = new Building(map, 'BOTTLING HOUSE', -29, -37, 0, { wallH: 2.5, wall: '#6a675e', seam: '#57544c', trim: '#3a2c1e' });
  b.floor(-3, -2.5, 3, 2.5, '#45423b');
  b.wallX(2.5, -3, 3, [door(0.5, 1.3)]);
  b.wallX(-2.5, -3, 3, [win(0, 1.0)]);
  b.wallZ(-3, -2.5, 2.5, []);
  b.wallZ(3, -2.5, 2.5, [win(0.5, 0.8)]);
  b.room(-3, -2.5, 3, 2.5);
  b.gable(-3, -2.5, 3, 2.5, { rise: 1.4, ov: 0.3, color: '#4e4842', shingle: '#3e3a36' });
  b.solid(0.5, 1.8, 3.6, -2.6, 0.9, -0.2, '#4a3828', { layer: 'fade' });
  for (let y = 0; y < 3; y++) for (let k = 0; k < 7; k++) b.box('fade', 0.1, 0.24, 0.1, -2.45, 0.45 + y * 0.55, -1.7 + k * 0.48, null, { material: glowMat('#4ad8c8', 0.35 + 0.2 * ((k + y) % 2)) });
  b.cyl('solid', 0.6, 0.6, 0.9, 10, 1.6, 0.45, -1.4, '#5a3d24');
  b.collide(0.95, -2.05, 2.25, -0.75, 0.9, 'prop');
  map.buildings.push(b.bake());
  hullPlate(s, 2.2, 1.4, -26.3, 0.75, -33.6, [Q - 0.35, 0.2, 0]); // leaned by the door
  map.bench('p', -30, -26.2, Math.PI, '#7fd6ff');
  for (const [x, z] of [[-26, -44], [-26.8, -45], [-50, -44], [-49.2, -45]]) P.crate(s, w, x, z, 0.8, map.rng());
  for (const [x, z, l] of [[-36, -34, 8], [-26, -30, 0], [-50, -36, 0]]) map.addLantern('p', x, z, l);
}

export { buildLake };
