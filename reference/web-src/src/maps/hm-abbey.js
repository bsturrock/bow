import * as THREE from 'three';
import * as P from '../props.js';
import { Q, grp, mesh, candle, textPlate, blocks, fadeMat, mat, glowMat } from './hm-kit.js';
import { jitterGeo } from '../world.js';

// The Abbey: the church (an interior: bell tower, side chapels, a nave half fallen in, the rood
// screen and the chancel with the Reliquary), the crypt and ossuary under the graveyard (an
// interior: a maze of burial passages, roots, a wall of skulls), and the grounds outside.

// 1 m cells, x -8..32, z -48..-32. '#' pier / wall, 'T' tower wall, 'd' desk, 't' tomb, 'r' rubble,
// 'p' pew, 's' stall or rail. Markers: L ladder, Y bell rope, f font, A altar, c candle stand.
const CHURCH = [
  '.L.T.....#.....#.rrr.#........#.........',
  '.Y.T.ddd.#.ttt.#.rr..#........#.tt......',
  '...T..d..#.....#.....#..................',
  'T..T..........................#.........',
  '....#.#...#...#...#...#...#...#.....c...',
  '....#.......r..............sss#.........',
  '....#..ppp.ppprppp.pp.........#....c..c.',
  '....#.........r..................s......',
  '.......ppp.ppp.ppp.pp............s......',
  '......................r.......#......A..',
  '.......pp.......pp.....r...sss#.........',
  '......#...#...#...#...#...#...#....c..c.',
  '....#..............rr.........#.........',
  '.f..#....rrrr...tt.rr.........#.tt......',
  '....#....rrrrr..tt............#.tt......',
  '....#....rrrrr.......rrr......#.........',
];

// 1 m cells, x 36..52, z -48..-32. '#' wall, 'c' sarcophagus, R roots, B bone wall, S the star skull.
// Markers: K the clapper.
const CRYPT = [
  '.....#....#..K..',
  '.....#.c..#.....',
  '##.###....#BBSBB',
  '..........#.....',
  '..........#.....',
  '.#..##.##.##RR##',
  '.#.........#....',
  '.#..c..c...#....',
  '.####.###..#.c..',
  '............#...',
  '.##.##.##.......',
  '...........##.##',
  '.c.#.c.#.c.#....',
  '...#...#...#....',
  '##.#...#...#.c..',
  '....#.....#.....',
];

export function buildAbbey(map) {
  map.hm.candles = [];
  church(map);
  tower(map);
  crypt(map);
  grounds(map);
}

// ------------------------------------------------------------------ the church
function church(map) {
  const s = map.scene, hm = map.hm;
  const rubble = [];
  const rocks = (cx, cz, w) => {
    for (let k = 0; k < w * 3; k++)
      rubble.push({ x: cx - w / 2 + map.rng() * w, y: 0.2 + map.rng() * 0.5, z: cz - 0.45 + map.rng() * 0.9, s: 0.35 + map.rng() * 0.35, sy: 0.5 + map.rng() * 0.4, rot: map.rng() * 6, color: ['#6e6a62', '#5f5d58', '#77746c'][k % 3] });
  };
  const marks = blocks(map, -8, -48, CHURCH, {
    '#': { h: 5.4, color: '#6e6a62' },
    T: { h: 7.4, color: '#66625a', cut: false },
    d: { h: 0.8, color: '#4a3622', kind: 'prop' },
    t: { h: 0.9, color: '#7a776e' },
    p: { h: 0.55, color: '#4e3a24', kind: 'prop' },
    s: { h: 1.2, color: '#4a3622', kind: 'prop' },
    r: { h: 1.0, kind: 'stone', make: rocks },
  }, 'c');
  map.world.scatter(jitterGeo(new THREE.DodecahedronGeometry(0.7, 0), 0.18, 3), rubble, { shadow: true, receive: true });
  // a fallen beam across the collapsed south aisle
  mesh(s, new THREE.BoxGeometry(6.5, 0.35, 0.4), '#3e2c1c', 6, 1.2, -34.2, { rot: [0, 0.35, 0.3] });

  // scriptorium desk in the first chapel: one of the places the machete turns up
  const desk = new THREE.Object3D();
  desk.position.set(-1.5, 0.84, -46.5);
  desk.rotation.set(0, 0.4, -Q);
  s.add(desk);
  map.macheteSpots.push({ name: 'scriptorium desk', anchor: desk, stand: { x: -1.5, z: -45.2 } });
  for (const [x, z] of [[-2.6, -46.4], [-0.6, -46.6]]) mesh(s, new THREE.BoxGeometry(0.5, 0.06, 0.36), '#c9bc98', x, 0.83, z, { rot: [0, 0.2, 0] });

  // the font by the west door
  const [fx, fz] = marks.f[0];
  mesh(s, new THREE.CylinderGeometry(0.55, 0.4, 0.9, 8), '#77746c', fx, 0.45, fz);
  mesh(s, new THREE.CylinderGeometry(0.45, 0.45, 0.05, 8), '#173a40', fx, 0.91, fz, { material: glowMat('#1d5a5a', 0.4) });
  map.world.circle(fx, fz, 0.55, 1, 'stone');

  // altar and the place the Reliquary stands
  // the altar stands just in front of the Reliquary's cradle (the core sits at ax + 0.6)
  const [ax, az] = marks.A[0];
  mesh(s, new THREE.BoxGeometry(0.7, 1.05, 2.4), '#8a867c', ax - 0.3, 0.52, az);
  mesh(s, new THREE.BoxGeometry(0.9, 0.1, 2.6), '#77746c', ax - 0.3, 1.08, az);
  const carving = textPlate('LET IT SLEEP', 2.2, 0.5, { bg: '#8a867c', fg: '#3a3833', font: 'bold 70px Georgia, serif' });
  carving.position.set(ax - 0.66, 0.6, az);
  carving.rotation.y = -Q;
  s.add(carving);
  map.world.box(ax - 0.65, ax + 0.05, az - 1.2, az + 1.2, 1.1, 'stone');
  hm.altar = { x: ax + 0.6, z: az, yaw: -Q };
  // salt circle round the cradle
  mesh(s, new THREE.RingGeometry(1.0, 1.12, 24), '#d8d4c8', ax + 0.6, 0.03, az, { rot: [-Q, 0, 0], shadow: false });

  // candle stands round the chancel (relit blue when the Reliquary wakes)
  for (const [x, z] of marks.c) {
    const g = grp(s, x, 0, z);
    mesh(g, new THREE.CylinderGeometry(0.05, 0.08, 1.1, 5), '#3a3020', 0, 0.55, 0);
    mesh(g, new THREE.CylinderGeometry(0.28, 0.1, 0.08, 8), '#3a3020', 0, 1.12, 0);
    for (let k = 0; k < 4; k++) hm.candles.push(candle(g, Math.cos(k * 1.6) * 0.17, Math.sin(k * 1.6) * 0.17, 0.12 + map.rng() * 0.2, 1.16));
    map.world.circle(x, z, 0.25, 1.2, 'prop');
  }
  for (let k = 0; k < 14; k++) hm.candles.push(candle(s, ax - 0.62 + map.rng() * 0.25, az - 1.1 + map.rng() * 2.2, 0.1 + map.rng() * 0.2, 1.13));

  // tall windows down the south wall, dark until it wakes; they go with the roof while you're inside
  hm.windows = glowMat('#2a3a48', 0.15);
  const roof = map.roofs.c.group;
  for (const x of [4, 10, 16, 22, 28]) {
    mesh(roof, new THREE.BoxGeometry(1.1, 2.4, 0.1), null, x, 3.5, -31.78, { material: hm.windows, shadow: false });
    mesh(roof, new THREE.ConeGeometry(0.78, 0.6, 4, 1), null, x, 4.95, -31.78, { rot: [0, Math.PI / 4, 0], material: hm.windows, shadow: false });
  }

  map.addZoneLight('c', 2, 3.6, -40, '#ffb45a', 3, 14);
  map.addZoneLight('c', 18, 3.6, -40, '#ffb45a', 3, 14);
  hm.altarLight = new THREE.PointLight('#bff6ff', 0, 14, 1.2);
  hm.altarLight.position.set(ax, 3, az);
  s.add(hm.altarLight);
}

/** The bell tower in the church's north-west corner: rope and ladder below, the bell up in the belfry. */
function tower(map) {
  const s = map.scene, hm = map.hm;
  const stone = fadeMat('#66625a');
  // outer walls rise above the church roof
  for (const [w, d, x, z] of [[4.3, 0.5, -6, -48], [0.5, 4.3, -8, -46]]) mesh(s, new THREE.BoxGeometry(w, 7.4, d), null, x, 3.7, z, { material: stone });
  // belfry: corner piers, a cornice, a pyramid cap
  for (const [x, z] of [[-7.75, -47.75], [-4.25, -47.75], [-7.75, -44.25], [-4.25, -44.25]]) mesh(s, new THREE.BoxGeometry(0.5, 2.6, 0.5), null, x, 8.7, z, { material: stone });
  mesh(s, new THREE.BoxGeometry(4.6, 0.3, 4.6), null, -6, 10.1, -46, { material: fadeMat('#56534c') });
  mesh(s, new THREE.ConeGeometry(3.3, 2.4, 4), null, -6, 11.45, -46, { rot: [0, Math.PI / 4, 0], material: fadeMat('#3a3c40') });
  // the bell on its headstock
  const y = 8.6;
  mesh(s, new THREE.BoxGeometry(3.6, 0.3, 0.3), '#3e2c1c', -6, y + 0.95, -46);
  const bell = grp(s, -6, y + 0.8, -46);
  const bronze = new THREE.MeshPhongMaterial({ color: '#7a5a2a', specular: '#c9a46c', shininess: 40, flatShading: true });
  const pts = [[0.05, 0], [0.42, -0.05], [0.55, -0.4], [0.62, -0.95], [0.85, -1.3], [0.82, -1.38], [0, -1.38]].map(([r, h]) => new THREE.Vector2(r, h));
  mesh(bell, new THREE.LatheGeometry(pts, 12), null, 0, 0, 0, { material: bronze });
  const clapper = clapperMesh();
  clapper.position.set(0, -0.2, 0);
  clapper.visible = false;
  bell.add(clapper);
  // rope down the shaft, ladder up the wall
  const rope = mesh(s, new THREE.CylinderGeometry(0.03, 0.03, y - 0.9, 4), '#b8a27a', -6.5, (y + 0.9) / 2, -46.5, { shadow: false });
  mesh(s, new THREE.TorusGeometry(0.12, 0.05, 4, 8), '#b8a27a', -6.5, 0.85, -46.5, { rot: [Q, 0, 0] });
  const lad = grp(s, -6.5, 0, -47.6);
  for (const x of [-0.3, 0.3]) mesh(lad, new THREE.BoxGeometry(0.08, 7.6, 0.08), '#4a3622', x, 3.8, 0);
  for (let k = 0; k < 18; k++) mesh(lad, new THREE.BoxGeometry(0.6, 0.05, 0.06), '#4a3622', 0, 0.35 + k * 0.42, 0);
  map.world.box(-7.6, -6.6, -46.9, -46.1, 0.1, 'prop'); // rope's coil on the floor (doesn't block)
  hm.bell = { group: bell, clapper, rope, x: -6, y: y + 0.1, z: -46, ropeSpot: { x: -6.5, z: -45.6 }, ladder: { x: -6.5, z: -46.9 }, swing: 0 };
}

export function clapperMesh() {
  const g = new THREE.Group();
  const iron = mat('#3a3a3e');
  mesh(g, new THREE.CylinderGeometry(0.06, 0.06, 1.0, 6), null, 0, -0.5, 0, { material: iron });
  mesh(g, new THREE.SphereGeometry(0.17, 8, 6), null, 0, -1.02, 0, { material: iron });
  mesh(g, new THREE.TorusGeometry(0.08, 0.025, 4, 8), null, 0, 0.02, 0, { material: iron });
  return g;
}

// ------------------------------------------------------------------ the crypt and ossuary
function crypt(map) {
  const s = map.scene, hm = map.hm;
  const bones = [];
  const boneWall = { colliders: [], items: [] };
  const marks = blocks(map, 36, -48, CRYPT, {
    '#': { h: 3.2, color: '#4f4c46' },
    c: { h: 0.8, color: '#6a675e' },
    R: {
      h: 3.2,
      kind: 'roots',
      make: (cx, cz, w, col) => (hm.roots = { group: roots(s, cx, cz, w, map.rng), collider: col, x: cx, z: cz, hits: 0 }),
    },
    B: { h: 3.2, kind: 'stone', make: (cx, cz, w, col) => (boneWall.colliders.push(col), bones.push([cx, cz, w])) },
    S: { h: 3.2, kind: 'stone', make: (cx, cz, w, col) => (boneWall.colliders.push(col), bones.push([cx, cz, w]), (boneWall.star = [cx, cz])) },
  }, 'k');
  // the bone wall: skulls stacked between rows of long bones
  const skullGeo = skullGeometry();
  const boneGeo = new THREE.CylinderGeometry(0.05, 0.05, 0.9, 5).rotateZ(Q);
  const ROWS = 4; // kept under the cutaway height so the wall still reads from inside
  const n = bones.reduce((a, b) => a + b[2] * 3 * ROWS, 0);
  const skulls = new THREE.InstancedMesh(skullGeo, mat('#cbbf9f'), n);
  const longs = new THREE.InstancedMesh(boneGeo, mat('#b5a98a'), bones.reduce((a, b) => a + b[2] * ROWS, 0));
  skulls.castShadow = longs.castShadow = true;
  const o = new THREE.Object3D();
  let si = 0, li = 0;
  for (const [cx, cz, w] of bones)
    for (let r = 0; r < ROWS; r++)
      for (let k = 0; k < w * 3; k++) {
        const x = cx - w / 2 + (k + 0.5) / 3 + (r % 2 ? 0.08 : -0.08), y = 0.2 + r * 0.5, z = cz + 0.38;
        if (boneWall.star && Math.abs(x - boneWall.star[0]) < 0.2 && r === 2) continue; // the star skull's place
        o.position.set(x, y, z);
        o.rotation.set(0, (map.rng() - 0.5) * 0.3, (map.rng() - 0.5) * 0.2);
        o.updateMatrix();
        skulls.setMatrixAt(si, o.matrix);
        boneWall.items.push({ mesh: skulls, i: si++, pos: o.position.clone(), rot: o.rotation.clone() });
        if (k % 3 === 0) {
          o.position.set(cx - w / 2 + (k / 3 + 0.5), y + 0.24, z + 0.02);
          o.rotation.set(0, 0, (map.rng() - 0.5) * 0.1);
          o.updateMatrix();
          longs.setMatrixAt(li, o.matrix);
          boneWall.items.push({ mesh: longs, i: li++, pos: o.position.clone(), rot: o.rotation.clone() });
        }
      }
  skulls.count = si;
  longs.count = li;
  s.add(skulls, longs);
  // the backing: packed earth and bone behind the face
  boneWall.backing = bones.map(([cx, cz, w]) => mesh(s, new THREE.BoxGeometry(w, 3.2, 0.5), null, cx, 1.6, cz - 0.15, { material: fadeMat('#4a443a', map.roofs.k.cut, 'k') }));
  // one skull with a star cut into its brow
  const [sx, sz] = boneWall.star;
  const star = new THREE.Mesh(skullGeo, mat('#d8ccab'));
  star.position.set(sx, 1.2, sz + 0.4);
  star.castShadow = true;
  s.add(star);
  const cut = new THREE.Mesh(new THREE.PlaneGeometry(0.16, 0.16), new THREE.MeshBasicMaterial({ map: starTexture(), transparent: true }));
  cut.position.set(sx, 1.33, sz + 0.58);
  s.add(cut);
  boneWall.skull = { mesh: star, cut, x: sx, y: 1.2, z: sz + 0.4 };
  hm.boneWall = boneWall;
  // the clapper behind the wall, laid on a slab
  const [kx, kz] = marks.K[0];
  mesh(s, new THREE.BoxGeometry(1.6, 0.6, 0.9), '#5f5d58', kx, 0.3, kz);
  map.world.box(kx - 0.8, kx + 0.8, kz - 0.45, kz + 0.45, 0.6, 'stone');
  const clapper = clapperMesh();
  clapper.position.set(kx, 0.7, kz);
  clapper.rotation.set(0, 0, Q);
  s.add(clapper);
  hm.clapper = { mesh: clapper, x: kx, z: kz + 0.9, home: clapper.position.clone() };
  // skulls in niches along the passages, and the odd candle stub
  const niche = new THREE.InstancedMesh(skullGeo, mat('#b9ad8c'), 40);
  let ni = 0;
  CRYPT.forEach((row, j) => {
    for (let i = 0; i < row.length; i++) {
      if (row[i] !== '#' || ni >= 40 || (i * 7 + j * 3) % 4) continue;
      const below = CRYPT[j + 1]?.[i];
      if (below !== '.') continue;
      o.position.set(36 + i + 0.5, 1.1 + ((i + j) % 2) * 0.6, -48 + j + 1.12);
      o.rotation.set(0, (map.rng() - 0.5) * 0.8, 0);
      o.updateMatrix();
      niche.setMatrixAt(ni++, o.matrix);
    }
  });
  niche.count = ni;
  s.add(niche);
  map.addZoneLight('k', 41, 2.4, -42, '#7fd6c0', 2.4, 10);
  map.addZoneLight('k', 42, 2.4, -35, '#ffb45a', 2, 9);
}

/** A rough skull: cranium, jaw, two dark sockets (one geometry, for instancing). */
function skullGeometry() {
  const parts = [new THREE.BoxGeometry(0.26, 0.22, 0.26).translate(0, 0.11, 0), new THREE.BoxGeometry(0.18, 0.08, 0.14).translate(0, -0.02, 0.05)];
  const g = new THREE.BufferGeometry();
  const pos = [];
  for (const p of parts) {
    const ni = p.toNonIndexed();
    pos.push(...ni.attributes.position.array);
  }
  g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
  g.computeVertexNormals();
  return g;
}

function starTexture() {
  const c = document.createElement('canvas');
  c.width = c.height = 64;
  const x = c.getContext('2d');
  x.strokeStyle = '#3a3226';
  x.lineWidth = 5;
  x.beginPath();
  for (let k = 0; k <= 5; k++) {
    const a = -Math.PI / 2 + ((k * 2) % 5) * ((Math.PI * 2) / 5);
    const px = 32 + Math.cos(a) * 24, py = 34 + Math.sin(a) * 24;
    k ? x.lineTo(px, py) : x.moveTo(px, py);
  }
  x.stroke();
  const t = new THREE.CanvasTexture(c);
  t.colorSpace = THREE.SRGBColorSpace;
  return t;
}

/** Roots choking a doorway: thick twisted cords top to bottom, thinner ones across. */
function roots(scene, cx, cz, w, rng) {
  const g = grp(scene, cx, 0, cz);
  const m = mat('#3a2e22'), m2 = mat('#4a3a28');
  for (let k = 0; k < 9; k++) {
    const x = -w / 2 + 0.15 + (k / 8) * (w - 0.3);
    const r = 0.06 + rng() * 0.07;
    mesh(g, jitterGeo(new THREE.CylinderGeometry(r, r * 1.4, 3.2, 5, 4), 0.05, k), null, x, 1.6, (rng() - 0.5) * 0.3, { rot: [(rng() - 0.5) * 0.25, 0, (rng() - 0.5) * 0.3], material: k % 2 ? m : m2 });
  }
  for (let k = 0; k < 6; k++) mesh(g, new THREE.CylinderGeometry(0.035, 0.05, w * 1.1, 4), null, 0, 0.4 + k * 0.48, (rng() - 0.5) * 0.3, { rot: [0, 0, Q + (rng() - 0.5) * 0.5], material: m2 });
  return g;
}

// ------------------------------------------------------------------ the grounds
function grounds(map) {
  const s = map.scene, w = map.world;
  // cloister: arcade of short piers round the garth, a dry fountain in the middle
  for (let x = 17; x <= 27; x += 2.5)
    for (const z of [-25, -15]) {
      if (x === 22) continue; // gaps north and south
      mesh(s, new THREE.BoxGeometry(0.5, 2.4, 0.5), '#77746c', x, 1.2, z);
      w.circle(x, z, 0.3, 2.4, 'stone');
    }
  for (let z = -22.5; z <= -17.5; z += 2.5)
    for (const x of [17, 27]) {
      mesh(s, new THREE.BoxGeometry(0.5, 2.4, 0.5), '#77746c', x, 1.2, z);
      w.circle(x, z, 0.3, 2.4, 'stone');
    }
  mesh(s, new THREE.CylinderGeometry(1.4, 1.5, 0.7, 10), '#6e6a62', 22, 0.35, -20);
  mesh(s, new THREE.CylinderGeometry(0.25, 0.3, 1.6, 6), '#77746c', 22, 0.8, -20);
  w.circle(22, -20, 1.5, 0.7, 'stone');
  // graveyard east, with a lane up to the charnel door
  for (let x = 35; x <= 53; x += 2.6)
    for (let z = -26; z <= -14; z += 3.1) {
      if (x > 38.5 && x < 45.5 && z < -20) continue;
      if (map.rng() < 0.25 || map.zoneAt(x, z) !== 'a') continue;
      P.tombstone(s, w, x + (map.rng() - 0.5) * 0.6, z, (map.rng() - 0.5) * 0.3, ['#6d706a', '#5f625c', '#77746c'][(x + z) & 1 ? 0 : 2]);
    }
  // low walls along the west walk, and a broken cross
  P.ruinWall(s, w, -19, -30, -19, -24, 1.4);
  P.ruinWall(s, w, 30, -30, 34, -30, 1.6);
  const cross = grp(s, -16, 0, -44);
  mesh(cross, new THREE.BoxGeometry(0.3, 2.4, 0.3), '#77746c', 0, 1.2, 0);
  mesh(cross, new THREE.BoxGeometry(1.2, 0.28, 0.3), '#77746c', 0, 1.8, 0);
  w.circle(-16, -44, 0.3, 2.4, 'stone');
  for (const [x, z, l] of [[-14, -30, 8], [12, -22, 0], [33, -20, 8], [46, -13, 0], [-15, -46, 0]]) map.addLantern('a', x, z, l);
}
