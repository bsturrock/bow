import * as THREE from 'three';
import * as P from '../props.js';
import { Building, door, win } from '../buildings.js';
import { Q, grp, mesh, waterMesh, chainBetween, linePost, strap, blocks, mat, glowMat } from './hm-kit.js';
import { crankMesh } from './hallowmere.js';

// The Mill & Weir: the river, the weir with its chained sluice, the mill (an indoor zone) with its
// wheel out over the water, and the Brothers' coil house. Plus the copper line all the way to the church.

export function buildMill(map) {
  const hm = map.hm;
  river(map);
  weir(map);
  mill(map);
  coilHouse(map);
  brothersLine(map);
  for (const [x, z, l] of [[-36, 14, 8], [-46, 22, 0], [-28, 30, 0], [-44, -8, 0], [-30, -10, 0]]) map.addLantern('m', x, z, l);
  for (const [x, z] of [[-30, 20], [-29, 21.2], [-47, 14]]) P.crate(map.scene, map.world, x, z, 0.9, map.rng());
  hm.millLight = map.addZoneLight('n', -45, 2.8, 6, '#ffb45a', 5, 11);
}

function river(map) {
  const hm = map.hm;
  const full = new THREE.MeshLambertMaterial({ color: '#12343a', emissive: '#0d4a4a', emissiveIntensity: 0.35, transparent: true, opacity: 0.86, depthWrite: false });
  waterMesh(map, (x, z) => x < -50.5 && z >= 28, full);
  // below the weir the river is a trickle over stones until the sluice is opened
  const low = full.clone();
  low.opacity = 0.3;
  low.emissiveIntensity = 0.08;
  hm.riverLow = waterMesh(map, (x, z) => x < -50.5 && z > -40 && z < 28, low, 0.02);
  hm.riverLow.userData = { full };
  const rocks = [];
  const r = map.rng;
  for (let i = 0; i < 26; i++) rocks.push({ x: -59 + r() * 6, y: 0.05, z: -34 + r() * 60, s: 0.3 + r() * 0.4, sy: 0.4 + r() * 0.3, rot: r() * 6, color: ['#4e504b', '#5f625c', '#45474a'][i % 3] });
  map.world.scatter(new THREE.DodecahedronGeometry(0.6, 0), rocks, { shadow: true, receive: true });
}

/** Weir across the river; the sluice board in its frame, chained shut; the crank socket on the bank. */
function weir(map) {
  const s = map.scene, hm = map.hm, z = 28;
  for (const [x, w] of [[-58.6, 3.0], [-53.4, 2.9]]) {
    mesh(s, new THREE.BoxGeometry(w, 1.1, 1.3), '#6a675e', x, 0.45, z);
    mesh(s, new THREE.BoxGeometry(w + 0.1, 0.12, 1.4), '#56534c', x, 1.05, z);
  }
  for (const x of [-57.15, -54.85]) mesh(s, new THREE.BoxGeometry(0.32, 3.6, 0.42), '#4a3622', x, 1.8, z);
  mesh(s, new THREE.BoxGeometry(2.7, 0.3, 0.46), '#3e2c1c', -56, 3.5, z);
  const board = grp(s, -56, 0.6, z);
  mesh(board, new THREE.BoxGeometry(1.95, 1.6, 0.16), '#4e3a24', 0, 0, 0);
  for (const y of [-0.5, 0, 0.5]) mesh(board, new THREE.BoxGeometry(2.0, 0.1, 0.2), '#2a2a2e', 0, y, 0);
  // rack up the frame post, shaft to the bank
  mesh(s, new THREE.BoxGeometry(0.12, 2.6, 0.12), '#2a2a2e', -55.0, 1.9, z + 0.28);
  mesh(s, new THREE.CylinderGeometry(0.07, 0.07, 3.8, 6), '#2a2a2e', -53.0, 1.1, z + 0.35, { rot: [0, 0, Q] });
  const chains = [
    chainBetween(s, new THREE.Vector3(-56.8, 1.3, z + 0.12), new THREE.Vector3(-58.3, 1.0, z + 0.5)),
    chainBetween(s, new THREE.Vector3(-55.2, 1.3, z + 0.12), new THREE.Vector3(-53.8, 1.0, z + 0.5)),
  ];
  // socket post on the east bank: a gearbox with an empty square socket
  const sock = grp(s, -51.1, 0, z + 0.35);
  mesh(sock, new THREE.BoxGeometry(0.7, 0.9, 0.7), '#5f5d58', 0, 0.45, 0);
  mesh(sock, new THREE.BoxGeometry(0.55, 0.45, 0.55), '#2e2e32', 0, 1.12, 0);
  mesh(sock, new THREE.BoxGeometry(0.18, 0.18, 0.08), '#0e0e10', 0.29, 1.12, 0, { rot: [0, Q, 0] });
  map.world.circle(-51.1, z + 0.35, 0.45, 1.3, 'stone');
  const crank = crankMesh();
  crank.position.set(-50.8, 1.12, z + 0.35);
  crank.rotation.set(0, 0, -Q); // shaft points east, out of the socket
  crank.visible = false;
  s.add(crank);
  hm.sluice = { board, chains, crank, socket: { x: -51.1, z: z + 0.35 }, stand: { x: -49.9, z: z + 0.35 }, y0: 0.6, y1: 2.5, gap: new THREE.Vector3(-56, 0.3, z - 0.8) };
}

/** The mill: an interior of gears, millstones and grain, its wheel hanging out over the river. */
function mill(map) {
  const s = map.scene, w = map.world, hm = map.hm;
  const AX = 2.3, AZ = 6; // axle height and line
  // wheel over the river
  const wheel = grp(s, -53.6, AX, AZ);
  const wood = mat('#4e3a24'), dark = mat('#3a2a1a');
  for (const x of [-0.42, 0.42]) mesh(wheel, new THREE.TorusGeometry(2.35, 0.09, 4, 20), null, x, 0, 0, { rot: [0, Q, 0], material: dark });
  for (let i = 0; i < 8; i++) mesh(wheel, new THREE.BoxGeometry(0.1, 4.6, 0.14), null, 0, 0, 0, { rot: [(i / 8) * Math.PI, 0, 0], material: wood });
  for (let i = 0; i < 18; i++) {
    const a = (i / 18) * Math.PI * 2;
    mesh(wheel, new THREE.BoxGeometry(0.95, 0.08, 0.5), null, 0, Math.cos(a) * 2.35, Math.sin(a) * 2.35, { rot: [a, 0, 0], material: wood });
  }
  mesh(wheel, new THREE.CylinderGeometry(0.32, 0.32, 1.0, 8), '#2e2e32', 0, 0, 0, { rot: [0, 0, Q] });
  // the axle runs through the wall into the gear pit
  const axle = grp(s, 0, AX, AZ);
  mesh(axle, new THREE.CylinderGeometry(0.17, 0.17, 4.4, 8), '#4a3622', -51.6, 0, 0, { rot: [0, 0, Q] });
  mesh(s, new THREE.BoxGeometry(0.4, AX, 0.4), '#3e2c1c', -52.75, AX / 2, AZ); // bearing post on the bank edge
  // inside: pit wheel (vertical gear), wallower on a shaft, millstones on a hurst
  const pit = grp(s, -50.6, AX, AZ);
  mesh(pit, new THREE.CylinderGeometry(1.25, 1.25, 0.22, 16), '#5a4430', 0, 0, 0, { rot: [0, 0, Q] });
  for (let i = 0; i < 16; i++) {
    const a = (i / 16) * Math.PI * 2;
    mesh(pit, new THREE.BoxGeometry(0.3, 0.18, 0.12), '#3a2a1a', 0.12, Math.cos(a) * 1.32, Math.sin(a) * 1.32, { rot: [a, 0, 0] });
  }
  w.box(-51.0, -50.2, AZ - 1.45, AZ + 1.45, 3, 'prop');
  mesh(s, new THREE.BoxGeometry(1.0, 0.05, 3.2), '#120e0a', -50.6, 0.03, AZ, { shadow: false }); // the pit
  const wallower = grp(s, -49.4, 0, AZ);
  mesh(wallower, new THREE.CylinderGeometry(0.12, 0.12, 3.5, 6), '#4a3622', 0, 1.75, 0);
  mesh(wallower, new THREE.CylinderGeometry(0.72, 0.72, 0.3, 10), '#5a4430', 0, AX + 0.9, 0);
  for (let i = 0; i < 10; i++) {
    const a = (i / 10) * Math.PI * 2;
    mesh(wallower, new THREE.BoxGeometry(0.1, 0.36, 0.1), '#3a2a1a', Math.cos(a) * 0.72, AX + 0.9, Math.sin(a) * 0.72);
  }
  w.circle(-49.4, AZ, 0.55, 3, 'prop');
  mesh(s, new THREE.BoxGeometry(3.0, 0.9, 3.0), '#4a3622', -46.5, 0.45, AZ);
  const stone = grp(s, -46.5, 0, AZ);
  mesh(stone, new THREE.CylinderGeometry(1.1, 1.1, 0.3, 14), '#77746c', 0, 1.05, 0);
  mesh(stone, new THREE.CylinderGeometry(1.05, 1.05, 0.28, 14), '#6a675e', 0, 1.35, 0);
  mesh(stone, new THREE.CylinderGeometry(0.15, 0.15, 0.05, 8), '#1a1612', 0, 1.5, 0);
  mesh(s, new THREE.ConeGeometry(0.8, 0.9, 4, 1, true), '#5a4430', -46.5, 2.6, AZ, { rot: [Math.PI, Math.PI / 4, 0] });
  w.box(-48, -45, AZ - 1.5, AZ + 1.5, 1.5, 'prop');
  // three iron wedges: in the pit wheel, in the wallower, and one up on the axle outside
  const wedgeGeo = new THREE.BoxGeometry(0.16, 0.42, 0.26);
  const wedge = (x, y, z, rot) => mesh(s, wedgeGeo, '#5a5a60', x, y, z, { rot });
  hm.wedges = [
    { mesh: wedge(-50.45, 1.15, AZ - 1.18, [0.6, 0, 0]), stand: { x: -50.3, z: 3.5 }, inside: true },
    { mesh: wedge(-49.4, AX + 0.9, AZ + 0.8, [0, 0, 0.4]), stand: { x: -49.0, z: 8.5 }, inside: true },
    { mesh: wedge(-52.7, AX + 0.32, AZ, [0, 0, Q]), high: true },
  ];
  for (const wd of hm.wedges) wd.home = wd.mesh.position.clone();
  // grain, bins and the loft stair packed in around the machinery
  blocks(map, -52, 0, [
    '##ss.##..ss.',
    '#.......#...',
    '...ss.......',
    '............',
    '............',
    '............',
    '............',
    '............',
    '............',
    '....s##.....',
    '##..s##..ss.',
    '##.....#ss..',
  ], {
    '#': { h: 1.5, color: '#5a4430', kind: 'prop' },
    s: { h: 0.65, color: '#a08a5e', kind: 'prop' },
  }, 'n');
  hm.wheel = { group: wheel, axle, pit, wallower, stone, x: -53.6, z: AZ };
}

/** The Brothers' coil house: four hand-wound copper coils under bare rafters. */
function coilHouse(map) {
  const hm = map.hm;
  const b = new Building(map, 'COIL HOUSE', -33, -5, 1, { wallH: 2.7, wall: '#6a675e', seam: '#57544c', trim: '#3a2c1e' });
  b.floor(-3, -2.5, 3, 2.5, '#45423b');
  b.wallX(2.5, -3, 3, [door(0.5, 1.2)]);
  b.wallX(-2.5, -3, 3, [win(0, 1.0, { broken: true })]);
  b.wallZ(-3, -2.5, 2.5, []);
  b.wallZ(3, -2.5, 2.5, [win(-1, 0.8)]);
  for (const x of [-2, 0, 2]) b.box('fade', 0.18, 0.18, 5.4, x, 2.75, 0, '#3a2c1e');
  b.box('fade', 0.18, 0.18, 6.2, 0, 2.95, 1.2, '#3a2c1e', { rot: [0, Q, 0.2] });
  map.buildings.push(b.bake());
  hm.coils = [];
  for (const [x, z] of [[-34.6, -7.1], [-34.6, -2.9], [-32.4, -7.2], [-32.4, -2.8]]) {
    const g = grp(map.scene, x, 0, z);
    mesh(g, new THREE.BoxGeometry(0.9, 0.25, 0.9), '#5f5d58', 0, 0.12, 0);
    mesh(g, new THREE.CylinderGeometry(0.3, 0.32, 1.4, 12), '#b06a3a', 0, 0.95, 0);
    for (let i = 0; i < 9; i++) mesh(g, new THREE.TorusGeometry(0.33, 0.03, 4, 12), '#8a4a26', 0, 0.35 + i * 0.15, 0, { rot: [Q, 0, 0] });
    mesh(g, new THREE.CylinderGeometry(0.04, 0.04, 0.4, 5), '#2a2a2e', 0, 1.85, 0);
    const top = mesh(g, new THREE.SphereGeometry(0.15, 8, 6), null, 0, 2.08, 0, { material: glowMat('#3a2a20', 0.2) });
    map.world.circle(x, z, 0.45, 2, 'prop');
    hm.coils.push({ top: new THREE.Vector3(x, 2.08, z), mesh: top });
  }
}

/** Copper strap on oak posts: coil house -> village orchard -> abbey -> church wall. */
function brothersLine(map) {
  const s = map.scene, w = map.world;
  const pts = [new THREE.Vector3(-30.5, 2.6, -7.4)];
  for (const [x, z] of [[-27, -7.5], [-20, -6.5], [-12, -6.5], [-4, -6.5], [4, -6.5], [13, -10], [13, -15], [13, -24]]) pts.push(linePost(s, w, x, z));
  pts.push(new THREE.Vector3(14, 4.2, -31.8));
  strap(s, pts);
  map.hm.line = pts;
}
