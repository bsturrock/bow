import * as THREE from 'three';
import { mat, geoBox } from './rig.js';
import { jitterGeo } from './world.js';

// ---------------------------------------------------------------- primitives
export function box(parent, w, h, d, x, y, z, color, { rot, material, shadow = true, receive = true } = {}) {
  const m = new THREE.Mesh(geoBox(w, h, d), material || mat(color));
  m.position.set(x, y, z);
  if (rot) m.rotation.set(...rot);
  m.castShadow = shadow;
  m.receiveShadow = receive;
  parent.add(m);
  return m;
}

export function cyl(parent, rt, rb, h, seg, x, y, z, color, { rot, material, shadow = true } = {}) {
  const m = new THREE.Mesh(new THREE.CylinderGeometry(rt, rb, h, seg), material || mat(color));
  m.position.set(x, y, z);
  if (rot) m.rotation.set(...rot);
  m.castShadow = shadow;
  m.receiveShadow = true;
  parent.add(m);
  return m;
}

export function glowMat(color, intensity = 1) {
  return new THREE.MeshLambertMaterial({ color, emissive: color, emissiveIntensity: intensity, flatShading: true });
}

function group(scene, x, z, rot = 0) {
  const g = new THREE.Group();
  g.position.set(x, 0, z);
  g.rotation.y = rot;
  scene.add(g);
  return g;
}

// ---------------------------------------------------------------- glyphs / labels
export const GLYPHS = ['circle', 'triangle', 'cross', 'diamond', 'eye', 'fork'];

export function drawGlyph(ctx, glyph, cx, cy, r, color = '#9fffd0', lw = 10) {
  ctx.strokeStyle = color;
  ctx.fillStyle = color;
  ctx.lineWidth = lw;
  ctx.lineCap = 'round';
  ctx.beginPath();
  switch (glyph) {
    case 'circle':
      ctx.arc(cx, cy, r, 0, Math.PI * 2);
      ctx.moveTo(cx + r * 0.3, cy);
      ctx.arc(cx, cy, r * 0.3, 0, Math.PI * 2);
      break;
    case 'triangle':
      ctx.moveTo(cx, cy - r);
      ctx.lineTo(cx + r * 0.9, cy + r * 0.7);
      ctx.lineTo(cx - r * 0.9, cy + r * 0.7);
      ctx.closePath();
      break;
    case 'cross':
      ctx.moveTo(cx - r, cy - r);
      ctx.lineTo(cx + r, cy + r);
      ctx.moveTo(cx + r, cy - r);
      ctx.lineTo(cx - r, cy + r);
      break;
    case 'diamond':
      ctx.moveTo(cx, cy - r);
      ctx.lineTo(cx + r * 0.7, cy);
      ctx.lineTo(cx, cy + r);
      ctx.lineTo(cx - r * 0.7, cy);
      ctx.closePath();
      ctx.moveTo(cx - r, cy);
      ctx.lineTo(cx + r, cy);
      break;
    case 'eye':
      ctx.moveTo(cx - r, cy);
      ctx.quadraticCurveTo(cx, cy - r, cx + r, cy);
      ctx.quadraticCurveTo(cx, cy + r, cx - r, cy);
      ctx.moveTo(cx + r * 0.25, cy);
      ctx.arc(cx, cy, r * 0.25, 0, Math.PI * 2);
      break;
    case 'fork':
      ctx.moveTo(cx, cy + r);
      ctx.lineTo(cx, cy - r * 0.2);
      ctx.moveTo(cx - r * 0.8, cy - r);
      ctx.lineTo(cx, cy - r * 0.2);
      ctx.lineTo(cx + r * 0.8, cy - r);
      break;
  }
  ctx.stroke();
}

export function glyphTexture(glyph, bg = '#3d4140', color = '#9fffd0') {
  const c = document.createElement('canvas');
  c.width = c.height = 128;
  const ctx = c.getContext('2d');
  ctx.fillStyle = bg;
  ctx.fillRect(0, 0, 128, 128);
  drawGlyph(ctx, glyph, 64, 64, 40, color, 11);
  const t = new THREE.CanvasTexture(c);
  t.colorSpace = THREE.SRGBColorSpace;
  return t;
}

export function labelSprite(text, color = '#ffcf7a', scale = 1) {
  const c = document.createElement('canvas');
  c.width = 512;
  c.height = 96;
  const ctx = c.getContext('2d');
  ctx.font = 'bold 52px ui-monospace, Menlo, monospace';
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.lineWidth = 10;
  ctx.strokeStyle = 'rgba(0,0,0,.85)';
  ctx.strokeText(text, 256, 50);
  ctx.fillStyle = color;
  ctx.fillText(text, 256, 50);
  const t = new THREE.CanvasTexture(c);
  t.colorSpace = THREE.SRGBColorSpace;
  const s = new THREE.Sprite(new THREE.SpriteMaterial({ map: t, transparent: true, depthWrite: false, fog: false }));
  s.scale.set(4.2 * scale, 0.8 * scale, 1);
  s.renderOrder = 10;
  return s;
}

// ---------------------------------------------------------------- buildings & props
export function cabin(scene, world, x, z, rot = 0) {
  const g = group(scene, x, z, rot);
  const wall = '#5a3f28', dark = '#3a281a', roof = '#3b3330';
  box(g, 7, 0.3, 5, 0, 0.15, 0, dark);
  box(g, 7, 2.8, 0.3, 0, 1.6, -2.35, wall);
  box(g, 0.3, 2.8, 5, -3.35, 1.6, 0, wall);
  box(g, 0.3, 2.8, 5, 3.35, 1.6, 0, wall);
  box(g, 2.6, 2.8, 0.3, -2.2, 1.6, 2.35, wall);
  box(g, 2.6, 2.8, 0.3, 2.2, 1.6, 2.35, wall);
  box(g, 1.8, 0.7, 0.3, 0, 2.65, 2.35, wall);
  box(g, 7.6, 0.25, 3.3, 0, 3.6, -1.35, roof, { rot: [0.55, 0, 0] });
  box(g, 7.6, 0.25, 3.3, 0, 3.6, 1.35, roof, { rot: [-0.55, 0, 0] });
  box(g, 0.7, 1.6, 0.7, 2.3, 4.0, -1.0, '#4a4644');
  for (let i = 0; i < 5; i++) box(g, 7.05, 0.08, 0.32, 0, 0.5 + i * 0.55, -2.35, '#4a321f', { shadow: false });
  box(g, 1.0, 0.7, 0.05, -2.2, 1.9, 2.52, '#e8b04a', { material: glowMat('#e8a040', 0.6), shadow: false }); // lit window
  const w = rot % Math.PI === 0 ? [3.5, 2.5] : [2.5, 3.5];
  world.box(x - w[0], x + w[0], z - w[1], z + w[1], 3, 'building');
  return g;
}

export function campfire(scene, world, x, z) {
  const g = group(scene, x, z);
  const stoneGeo = jitterGeo(new THREE.DodecahedronGeometry(0.22, 0), 0.06, 4);
  for (let i = 0; i < 9; i++) {
    const a = (i / 9) * Math.PI * 2;
    const s = new THREE.Mesh(stoneGeo, mat('#6a6a64'));
    s.position.set(Math.cos(a) * 0.85, 0.12, Math.sin(a) * 0.85);
    s.castShadow = true;
    g.add(s);
  }
  for (let i = 0; i < 4; i++) cyl(g, 0.09, 0.11, 1.3, 5, 0, 0.2, 0, '#3a2818', { rot: [Math.PI / 2 - 0.3, (i * Math.PI) / 2, 0] });
  const flames = [];
  const fm = [glowMat('#ff8a1a', 1.6), glowMat('#ffcf4a', 1.8)];
  for (let i = 0; i < 3; i++) {
    const f = new THREE.Mesh(new THREE.ConeGeometry(0.35 - i * 0.08, 1.1 - i * 0.2, 5), fm[i % 2]);
    f.position.set((i - 1) * 0.15, 0.6, (i % 2) * 0.12);
    g.add(f);
    flames.push(f);
  }
  const light = new THREE.PointLight('#ff9a3a', 18, 18, 1.5);
  light.position.set(0, 1.4, 0);
  light.layers.enableAll();
  g.add(light);
  world.circle(x, z, 0.9, 0.6, 'prop');
  return { group: g, flames, light };
}

export function logPile(scene, world, x, z, rot = 0) {
  const g = group(scene, x, z, rot);
  const rows = [5, 4, 3];
  rows.forEach((n, r) => {
    for (let i = 0; i < n; i++) cyl(g, 0.26, 0.26, 3.2, 7, (i - (n - 1) / 2) * 0.52, 0.26 + r * 0.45, 0, i % 2 ? '#6b4a2c' : '#5a3d24', { rot: [Math.PI / 2, 0, 0] });
  });
  const hw = rot % Math.PI === 0 ? [1.4, 1.6] : [1.6, 1.4];
  world.box(x - hw[0], x + hw[0], z - hw[1], z + hw[1], 1.4, 'prop');
  return g;
}

export function crate(scene, world, x, z, s = 1, rot = 0) {
  const g = group(scene, x, z, rot);
  box(g, s, s, s, 0, s / 2, 0, '#7a5a34');
  box(g, s * 1.02, s * 0.12, s * 1.02, 0, s * 0.2, 0, '#5a3f22', { shadow: false });
  box(g, s * 1.02, s * 0.12, s * 1.02, 0, s * 0.8, 0, '#5a3f22', { shadow: false });
  world.box(x - s / 2, x + s / 2, z - s / 2, z + s / 2, s, 'prop');
  return g;
}

export function sawmill(scene, world, x, z) {
  const g = group(scene, x, z);
  const post = '#4a3420';
  for (const [px, pz] of [[-4, -3], [4, -3], [-4, 3], [4, 3]]) {
    box(g, 0.35, 3.6, 0.35, px, 1.8, pz, post);
    world.circle(x + px, z + pz, 0.3, 3.6, 'tree');
  }
  box(g, 9, 0.25, 7, 0, 3.7, 0, '#3e3a36', { rot: [0, 0, 0.06] });
  box(g, 5, 0.9, 1.4, 0, 0.45, 0, '#5e4128');
  const blade = cyl(g, 0.9, 0.9, 0.05, 14, 0.5, 1.2, 0, '#b8b8b0', { rot: [Math.PI / 2, 0, 0] });
  cyl(g, 0.5, 0.5, 4.5, 7, -0.8, 1.15, 0, '#7a5a34', { rot: [0, 0, Math.PI / 2] });
  world.box(x - 2.5, x + 2.5, z - 0.7, z + 0.7, 1.2, 'prop');
  return { group: g, blade };
}

export function tombstone(scene, world, x, z, rot = 0, tint = '#6d706a') {
  const g = group(scene, x, z, rot);
  box(g, 0.8, 1.0, 0.22, 0, 0.5, 0, tint);
  cyl(g, 0.4, 0.4, 0.22, 8, 0, 1.0, 0, tint, { rot: [Math.PI / 2, 0, 0] });
  box(g, 0.9, 0.08, 1.8, 0, 0.04, 1.0, '#3a3020', { shadow: false });
  world.box(x - 0.45, x + 0.45, z - 0.2, z + 0.2, 1.2, 'stone');
  return g;
}

export function ruinWall(scene, world, x0, z0, x1, z1, h = 2.6) {
  const len = Math.hypot(x1 - x0, z1 - z0);
  const g = group(scene, (x0 + x1) / 2, (z0 + z1) / 2, -Math.atan2(z1 - z0, x1 - x0));
  const n = Math.max(1, Math.round(len / 1.1));
  for (let i = 0; i < n; i++) {
    const hh = h * (0.55 + 0.45 * Math.abs(Math.sin(i * 1.7 + x0)));
    box(g, len / n + 0.02, hh, 0.7, -len / 2 + (i + 0.5) * (len / n), hh / 2, 0, i % 3 ? '#6e6c66' : '#5f5d58');
  }
  const t = 0.4;
  world.box(Math.min(x0, x1) - t, Math.max(x0, x1) + t, Math.min(z0, z1) - t, Math.max(z0, z1) + t, h, 'stone');
  return g;
}

export function lantern(scene, x, z) {
  const g = group(scene, x, z);
  box(g, 0.14, 2.2, 0.14, 0, 1.1, 0, '#2e2218');
  box(g, 0.7, 0.1, 0.1, 0.3, 2.15, 0, '#2e2218');
  const off = new THREE.MeshLambertMaterial({ color: '#3a3a30', emissive: '#000000', flatShading: true });
  const lamp = box(g, 0.26, 0.34, 0.26, 0.6, 1.9, 0, null, { material: off });
  return { group: g, lamp, pos: new THREE.Vector3(x + 0.6, 1.9, z) };
}

export function stump(scene, world, x, z, s = 1) {
  const g = group(scene, x, z);
  cyl(g, 0.38 * s, 0.48 * s, 0.6 * s, 7, 0, 0.3 * s, 0, '#4a3422');
  cyl(g, 0.37 * s, 0.37 * s, 0.02, 7, 0, 0.61 * s, 0, '#a07a50', { shadow: false });
  world.circle(x, z, 0.45 * s, 0.6 * s, 'prop');
  return g;
}

export function fence(scene, world, x0, z0, x1, z1) {
  const len = Math.hypot(x1 - x0, z1 - z0);
  const g = group(scene, (x0 + x1) / 2, (z0 + z1) / 2, -Math.atan2(z1 - z0, x1 - x0));
  const n = Math.max(2, Math.round(len / 1.6) + 1);
  for (let i = 0; i < n; i++) box(g, 0.14, 1.1, 0.14, -len / 2 + (i / (n - 1)) * len, 0.55, 0, '#4a3420');
  box(g, len, 0.1, 0.08, 0, 0.85, 0, '#5a4028', { rot: [0, 0, 0.02] });
  box(g, len, 0.1, 0.08, 0, 0.45, 0, '#5a4028', { rot: [0, 0, -0.02] });
  return g;
}

export function benchMesh(scene, world, x, z, rot, accent) {
  const g = group(scene, x, z, rot);
  box(g, 2.2, 0.15, 1.0, 0, 0.9, 0, '#6b4a2c');
  for (const [px, pz] of [[-0.95, -0.4], [0.95, -0.4], [-0.95, 0.4], [0.95, 0.4]]) box(g, 0.12, 0.9, 0.12, px, 0.45, pz, '#4a3420');
  box(g, 2.2, 1.6, 0.1, 0, 1.75, -0.48, '#4a3420');
  // tool rack: arrows fanned on the backboard in the line's accent colour
  for (let i = 0; i < 5; i++) box(g, 0.04, 1.1, 0.04, -0.6 + i * 0.3, 1.75, -0.42, '#c9a46c', { rot: [0, 0, (i - 2) * 0.12], shadow: false });
  const glow = box(g, 1.9, 0.12, 0.06, 0, 2.45, -0.42, null, { material: glowMat(accent, 0.9), shadow: false });
  box(g, 0.5, 0.25, 0.35, 0.5, 1.1, 0.1, '#3d3d3d');
  box(g, 0.08, 0.5, 0.08, -0.5, 1.2, 0.1, '#c9a46c', { rot: [0, 0, 1.2] });
  const wv = Math.abs(Math.sin(rot)) > 0.5 ? [0.55, 1.15] : [1.15, 0.55];
  world.box(x - wv[0], x + wv[0], z - wv[1], z + wv[1], 2.5, 'building');
  return { group: g, glow };
}

export function generatorMesh(scene, world, x, z) {
  const g = group(scene, x, z);
  box(g, 2.2, 1.4, 1.4, 0, 0.7, 0, '#4b5a4a');
  box(g, 2.3, 0.2, 1.5, 0, 1.45, 0, '#2e3a30');
  cyl(g, 0.12, 0.12, 1.6, 6, -0.7, 2.2, -0.3, '#3a3a3a');
  cyl(g, 0.18, 0.12, 0.25, 6, -0.7, 3.05, -0.3, '#2a2a2a');
  box(g, 0.9, 0.5, 0.06, 0.4, 0.9, 0.71, '#1e1e1e');
  const sockets = [];
  for (let i = 0; i < 3; i++) {
    const m = new THREE.MeshLambertMaterial({ color: '#202020', emissive: '#000000', flatShading: true });
    sockets.push(box(g, 0.18, 0.3, 0.1, -0.7 + i * 0.32, 0.9, 0.72, null, { material: m, shadow: false }));
  }
  const light = new THREE.MeshLambertMaterial({ color: '#401010', emissive: '#300000', flatShading: true });
  const bulb = box(g, 0.2, 0.2, 0.2, 0.9, 1.65, 0.5, null, { material: light });
  world.box(x - 1.15, x + 1.15, z - 0.75, z + 0.75, 1.5, 'building');
  return { group: g, sockets, bulb };
}

export function altarMesh(scene, world, x, z) {
  const g = group(scene, x, z);
  box(g, 2.6, 0.4, 1.6, 0, 0.2, 0, '#55534e');
  box(g, 2.0, 0.8, 1.1, 0, 0.8, 0, '#6a6862');
  box(g, 2.4, 0.15, 1.4, 0, 1.25, 0, '#4a4844');
  const crystalMat = new THREE.MeshLambertMaterial({ color: '#3a2a50', emissive: '#100820', flatShading: true });
  const crystal = new THREE.Mesh(new THREE.OctahedronGeometry(0.4, 0), crystalMat);
  crystal.position.set(0, 2.1, 0);
  crystal.scale.y = 1.6;
  crystal.castShadow = true;
  g.add(crystal);
  for (const sx of [-1, 1]) cyl(g, 0.06, 0.08, 0.35, 5, sx * 0.9, 1.5, 0.4, '#e6dcc0');
  world.box(x - 1.3, x + 1.3, z - 0.8, z + 0.8, 1.4, 'stone');
  return { group: g, crystal, crystalMat };
}

export function skullMesh() {
  const g = new THREE.Group();
  const bone = glowMat('#cfe8d0', 0.25);
  const s = box(g, 0.36, 0.32, 0.34, 0, 0.16, 0, null, { material: bone });
  box(g, 0.26, 0.12, 0.2, 0, -0.02, 0.06, null, { material: bone });
  const eye = glowMat('#3dff8a', 2);
  box(g, 0.09, 0.08, 0.02, 0.08, 0.18, 0.171, null, { material: eye, shadow: false });
  box(g, 0.09, 0.08, 0.02, -0.08, 0.18, 0.171, null, { material: eye, shadow: false });
  return { group: g, hit: s };
}

export function runeStone(scene, world, x, z, glyph) {
  const g = group(scene, x, z);
  const body = new THREE.Mesh(jitterGeo(new THREE.CylinderGeometry(0.5, 0.65, 2.2, 6), 0.06, 9), mat('#5c5f5a'));
  body.position.y = 1.1;
  body.castShadow = body.receiveShadow = true;
  g.add(body);
  const tex = glyphTexture(glyph, '#2c302e', '#7a8a84');
  const plateMat = new THREE.MeshLambertMaterial({ map: tex, emissive: '#ffffff', emissiveMap: tex, emissiveIntensity: 0.15 });
  const plate = new THREE.Mesh(new THREE.PlaneGeometry(0.75, 0.75), plateMat);
  plate.position.set(0, 1.35, 0.58);
  g.add(plate);
  world.circle(x, z, 0.65, 2.2, 'stone');
  return { group: g, body, plate, plateMat };
}

export function clueBoard(scene, world, x, z, rot, seq) {
  const g = group(scene, x, z, rot);
  box(g, 0.14, 2.2, 0.14, -1.1, 1.1, 0, '#3a2818');
  box(g, 0.14, 2.2, 0.14, 1.1, 1.1, 0, '#3a2818');
  const c = document.createElement('canvas');
  c.width = 512;
  c.height = 160;
  const ctx = c.getContext('2d');
  ctx.fillStyle = '#5a4128';
  ctx.fillRect(0, 0, 512, 160);
  ctx.fillStyle = 'rgba(0,0,0,.25)';
  for (let i = 0; i < 6; i++) ctx.fillRect(0, i * 28 + 8, 512, 3);
  seq.forEach((gl, i) => {
    drawGlyph(ctx, gl, 64 + i * 128, 72, 38, '#e6dcc0', 9);
    ctx.font = 'bold 22px monospace';
    ctx.fillStyle = '#e6dcc0';
    ctx.fillText(String(i + 1), 56 + i * 128, 150);
  });
  const tex = new THREE.CanvasTexture(c);
  tex.colorSpace = THREE.SRGBColorSpace;
  const board = new THREE.Mesh(new THREE.BoxGeometry(2.4, 0.75, 0.08), [mat('#4a321f'), mat('#4a321f'), mat('#4a321f'), mat('#4a321f'), new THREE.MeshLambertMaterial({ map: tex }), mat('#4a321f')]);
  board.position.set(0, 1.75, 0);
  board.castShadow = true;
  g.add(board);
  world.box(x - 1.2, x + 1.2, z - 0.15, z + 0.15, 2.2, 'prop');
  return g;
}
