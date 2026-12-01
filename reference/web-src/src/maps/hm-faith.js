import * as THREE from 'three';
import { Q, grp, mesh, chain, textPlate, mat } from './hm-kit.js';
import { glowMat } from '../props.js';

// The Old Faith: the dead oak with the star-glass caught in it, the standing stone at the
// landing it belongs to, and the sealed vault deep in the crypt (scenery, for now).

export const TEAL = '#5ff2e0';
const OAK = [12.5, 12];
const STONE = [-41, -46.3];
const VAULT = [38.5, -47.92];

let glowTex = null;
function glowTexture() {
  if (glowTex) return glowTex;
  const c = document.createElement('canvas');
  c.width = c.height = 64;
  const x = c.getContext('2d');
  const gr = x.createRadialGradient(32, 32, 0, 32, 32, 32);
  gr.addColorStop(0, 'rgba(255,255,255,1)');
  gr.addColorStop(0.25, 'rgba(255,255,255,.45)');
  gr.addColorStop(1, 'rgba(255,255,255,0)');
  x.fillStyle = gr;
  x.fillRect(0, 0, 64, 64);
  return (glowTex = new THREE.CanvasTexture(c));
}

/** A soft additive halo. */
export function halo(color, size) {
  const s = new THREE.Sprite(new THREE.SpriteMaterial({ map: glowTexture(), color, transparent: true, depthWrite: false, blending: THREE.AdditiveBlending }));
  s.scale.setScalar(size);
  s.renderOrder = 3;
  return s;
}

/** The star-glass: a long teal crystal, too clean to be anything made here. */
export function shardMesh() {
  const g = new THREE.Group();
  const m = new THREE.Mesh(new THREE.OctahedronGeometry(0.16, 0), glowMat(TEAL, 1.6));
  m.scale.set(0.8, 2.0, 0.55);
  g.add(m);
  const chip = new THREE.Mesh(new THREE.OctahedronGeometry(0.07, 0), m.material);
  chip.position.set(0.09, -0.12, 0.03);
  chip.scale.set(0.8, 1.6, 0.6);
  g.add(chip);
  return g;
}

export function buildFaith(map) {
  const hm = map.hm;
  hm.oak = deadOak(map, ...OAK);
  hm.stone = standingStone(map, ...STONE);
  hm.vault = vault(map, ...VAULT);
}

function deadOak(map, x, z) {
  const s = map.scene, rot = Math.PI - 0.3; // the long limb reaches out over the square
  const g = grp(s, x, 0, z, rot);
  const bark = '#3d362d', dark = '#2c2721';
  mesh(g, new THREE.CylinderGeometry(0.42, 0.62, 2.4, 7), bark, 0, 1.2, 0);
  mesh(g, new THREE.CylinderGeometry(0.28, 0.42, 1.6, 7), bark, 0.08, 3.1, 0.04, { rot: [0.05, 0, -0.1] });
  // roots splayed over the ground
  for (let i = 0; i < 5; i++) {
    const a = (i / 5) * Math.PI * 2 + 0.3;
    mesh(g, new THREE.CylinderGeometry(0.06, 0.2, 1.3, 5), dark, Math.cos(a) * 0.65, 0.12, Math.sin(a) * 0.65, { rot: [Math.sin(a) * 1.35, 0, -Math.cos(a) * 1.35] });
  }
  // limbs: [base, length, r0, r1, euler x, euler z]; returns the world point a fraction of the way along
  const e = new THREE.Euler(), up = new THREE.Vector3();
  const limb = (bx, by, bz, len, r0, r1, rx, rz, color = dark) => {
    mesh(g, new THREE.CylinderGeometry(r1, r0, len, 5).translate(0, len / 2, 0), color, bx, by, bz, { rot: [rx, 0, rz] });
    return (f) => {
      up.set(0, len * f, 0).applyEuler(e.set(rx, 0, rz)).add(new THREE.Vector3(bx, by, bz));
      return g.localToWorld(up.clone());
    };
  };
  g.updateMatrixWorld(true);
  const main = limb(0.1, 3.6, 0, 2.6, 0.22, 0.07, 0.25, -0.8);
  limb(0, 3.3, 0, 2.3, 0.2, 0.06, -0.55, 0.65);
  limb(0.12, 3.85, 0.05, 2.0, 0.18, 0.05, 0.75, 0.15);
  limb(0.05, 2.6, 0, 1.9, 0.18, 0.05, -0.3, -1.15);
  limb(0.14, 3.8, 0.06, 1.7, 0.16, 0.04, -0.18, 0.12);
  // twigs off the long limb
  g.updateMatrixWorld(true);
  const tip = main(0.85);
  for (const [rx, rz, len] of [[0.6, -0.2, 0.9], [-0.5, -0.5, 0.8], [0.2, -1.4, 0.7]]) {
    const local = g.worldToLocal(main(0.6 + Math.random() * 0.3));
    mesh(g, new THREE.CylinderGeometry(0.02, 0.05, len, 4).translate(0, len / 2, 0), dark, local.x, local.y, local.z, { rot: [rx, 0, rz] });
  }
  map.world.circle(x, z, 0.62, 5, 'tree');
  // the star-glass, wedged where the long limb forks
  const shard = shardMesh();
  shard.position.copy(tip);
  shard.rotation.set(0.3, 0, 0.9);
  s.add(shard);
  const glow = halo(TEAL, 2.2);
  glow.position.copy(tip);
  s.add(glow);
  return { x, z, shard, glow, home: tip.clone() };
}

/** Pilgrims' Landing: an old standing stone at the waterline, a hollow worn into its face that glows like the lake. */
function standingStone(map, x, z) {
  const s = map.scene;
  const g = grp(s, x, 0, z, 0.15);
  const st = '#6b6a62';
  const body = new THREE.BoxGeometry(1.0, 2.6, 0.7, 1, 3, 1);
  const p = body.attributes.position;
  for (let i = 0; i < p.count; i++) {
    const y = p.getY(i);
    const k = 1 - (y + 1.3) / 2.6; // taper to the top
    p.setX(i, p.getX(i) * (0.7 + 0.3 * k) + Math.sin(i * 3.7) * 0.04);
    p.setZ(i, p.getZ(i) * (0.75 + 0.25 * k) + Math.cos(i * 2.3) * 0.03);
  }
  body.computeVertexNormals();
  mesh(g, body, st, 0, 1.3, 0, { rot: [0.04, 0, -0.06] });
  mesh(g, new THREE.BoxGeometry(1.3, 0.25, 1.0), '#55544d', 0, 0.1, 0, { rot: [0, 0.3, 0] });
  // the hollow: dark lip, a teal glow deep in it
  mesh(g, new THREE.CylinderGeometry(0.2, 0.2, 0.08, 8), '#2a2a28', 0, 1.35, 0.31, { rot: [Q, 0, 0], shadow: false });
  const glowM = glowMat(TEAL, 0.9);
  mesh(g, new THREE.CircleGeometry(0.13, 8), null, 0, 1.35, 0.355, { material: glowM, shadow: false });
  // worn spiral lines around it (the oldest marks in the valley)
  const ring = new THREE.Mesh(new THREE.TorusGeometry(0.3, 0.018, 4, 16), mat('#4e4d47'));
  ring.position.set(0, 1.35, 0.33);
  g.add(ring);
  const ring2 = ring.clone();
  ring2.scale.setScalar(1.45);
  g.add(ring2);
  const glow = halo(TEAL, 1.1);
  glow.position.set(0, 1.35, 0.5);
  g.add(glow);
  map.world.box(x - 0.55, x + 0.55, z - 0.42, z + 0.42, 2.6, 'stone');
  g.updateMatrixWorld(true);
  const socket = g.localToWorld(new THREE.Vector3(0, 1.35, 0.36));
  const front = g.localToWorld(new THREE.Vector3(0, 0, 1.25));
  return { x, z, group: g, glowMat: glowM, glow, socket, front };
}

/** Deep in the crypt: an iron door in the north wall, chained, spiked, and told to stay shut. */
function vault(map, x, z) {
  const s = map.scene;
  const g = grp(s, x, 0, z);
  const stone = '#5a574f', iron = '#2e2f31';
  // frame
  mesh(g, new THREE.BoxGeometry(1.9, 0.22, 0.4), stone, 0, 1.6, 0.05);
  for (const sx of [-0.84, 0.84]) mesh(g, new THREE.BoxGeometry(0.22, 1.6, 0.4), stone, sx, 0.8, 0.05);
  mesh(g, new THREE.BoxGeometry(1.9, 0.08, 0.5), stone, 0, 0.04, 0.12);
  // the door: riveted iron plates
  mesh(g, new THREE.BoxGeometry(1.46, 1.5, 0.1), iron, 0, 0.77, 0.02);
  for (const y of [0.3, 0.77, 1.24]) mesh(g, new THREE.BoxGeometry(1.46, 0.06, 0.04), '#3c3d40', 0, y, 0.09);
  for (const sx of [-0.62, 0.62]) for (const y of [0.15, 0.55, 0.95, 1.35]) mesh(g, new THREE.SphereGeometry(0.03, 5, 3), '#4a4b4e', sx, y, 0.09, { shadow: false });
  // spikes driven into the seams
  for (const [sx, y, rz] of [[-0.74, 0.4, -Q], [-0.74, 1.1, -Q], [0.74, 0.6, Q], [0.74, 1.25, Q], [0, 1.53, Math.PI]]) {
    mesh(g, new THREE.ConeGeometry(0.035, 0.3, 4), '#5a5048', sx, y, 0.12, { rot: [0, 0, rz] });
    mesh(g, new THREE.BoxGeometry(0.08, 0.08, 0.08), '#4a4038', sx + Math.sin(-rz) * 0.17, y + Math.cos(rz) * 0.17, 0.12);
  }
  // chains across it, crossed, and a lock
  for (const [a, b] of [[[-0.8, 1.45], [0.8, 0.2]], [[0.8, 1.45], [-0.8, 0.2]]]) {
    const len = Math.hypot(b[0] - a[0], b[1] - a[1]);
    const c = chain(g, 0, 0, 0, len, '#3a3a3e');
    c.position.set(a[0], a[1], 0.14);
    c.rotation.z = Math.atan2(b[0] - a[0], -(b[1] - a[1]));
  }
  mesh(g, new THREE.BoxGeometry(0.2, 0.24, 0.1), '#4a4236', 0, 0.82, 0.2);
  // carved over it
  const words = textPlate('LET IT SLEEP', 1.6, 0.26, { bg: '#55524a', fg: '#262420', font: 'bold 72px Georgia, serif' });
  words.position.set(0, 1.86, 0.08);
  g.add(words);
  mesh(g, new THREE.BoxGeometry(1.7, 0.3, 0.12), stone, 0, 1.86, 0.0);
  map.world.box(x - 0.95, x + 0.95, z - 0.1, z + 0.3, 2.0, 'stone');
  return { x, z, group: g };
}
