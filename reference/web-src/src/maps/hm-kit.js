import * as THREE from 'three';
import { mat } from '../rig.js';
import { glowMat } from '../props.js';
import { applyOcclusionFade } from '../world.js';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

// Shared pieces for Hallowmere: water, chains, candles, carved text, posts.

export const Q = Math.PI / 2;

export function grp(parent, x, y, z, ry = 0) {
  const g = new THREE.Group();
  g.position.set(x, y, z);
  g.rotation.y = ry;
  parent.add(g);
  return g;
}

export function mesh(parent, geo, color, x, y, z, { rot, material, shadow = true } = {}) {
  const m = new THREE.Mesh(geo, material || mat(color));
  m.position.set(x, y, z);
  if (rot) m.rotation.set(...rot);
  m.castShadow = shadow;
  m.receiveShadow = true;
  parent.add(m);
  return m;
}

/**
 * Water surface over every ground triangle whose (wobbled) tile is water and passes `keep`,
 * so its edge follows the shoreline the ground is painted with.
 */
export function waterMesh(map, keep, material, y = 0.06, step = 1) {
  const S = 2 * 64 + 8;
  const geo = new THREE.PlaneGeometry(S, S, S / step, S / step).rotateX(-Math.PI / 2).toNonIndexed();
  const src = geo.attributes.position;
  const out = [];
  for (let t = 0; t < src.count; t += 3) {
    const x = (src.getX(t) + src.getX(t + 1) + src.getX(t + 2)) / 3;
    const z = (src.getZ(t) + src.getZ(t + 1) + src.getZ(t + 2)) / 3;
    if (map.soft(x, z) !== '~' || !keep(x, z)) continue;
    for (let v = 0; v < 3; v++) out.push(src.getX(t + v), y, src.getZ(t + v));
  }
  geo.dispose();
  const g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.Float32BufferAttribute(out, 3));
  g.computeVertexNormals();
  const m = new THREE.Mesh(g, material);
  m.receiveShadow = true;
  map.scene.add(m);
  return m;
}

/** Hanging chain: alternating links from the top down, `len` metres long. */
export function chain(parent, x, yTop, z, len, color = '#3a3a3e') {
  const g = grp(parent, x, yTop, z);
  const n = Math.max(2, Math.round(len / 0.09));
  const geo = new THREE.TorusGeometry(0.045, 0.014, 4, 8);
  const m = mat(color);
  for (let i = 0; i < n; i++) {
    const l = new THREE.Mesh(geo, m);
    l.position.y = -i * 0.09 - 0.045;
    l.rotation.y = i % 2 ? Q : 0;
    l.castShadow = true;
    g.add(l);
  }
  return g;
}

/** Chain between two points (lying or slung). */
export function chainBetween(parent, a, b, color = '#3a3a3e') {
  const d = new THREE.Vector3().subVectors(b, a), len = d.length();
  const g = new THREE.Group();
  g.position.copy(a);
  g.quaternion.setFromUnitVectors(new THREE.Vector3(0, -1, 0), d.normalize());
  parent.add(g);
  chain(g, 0, 0, 0, len, color);
  return g;
}

// candles share one wax material; flames get their own so they can be lit, tinted and guttered
const WAX = '#d9cfb4';
const flameGeo = new THREE.ConeGeometry(0.035, 0.11, 5).translate(0, 0.055, 0);
export function candle(parent, x, z, h = 0.25, y = 0) {
  const r = 0.035 + Math.random() * 0.02;
  mesh(parent, new THREE.CylinderGeometry(r, r * 1.1, h, 6), WAX, x, y + h / 2, z, { shadow: false });
  const f = new THREE.Mesh(flameGeo, new THREE.MeshBasicMaterial({ color: '#9ff0ff', transparent: true, opacity: 0.95 }));
  f.position.set(x, y + h + 0.01, z);
  f.visible = false;
  parent.add(f);
  return f;
}

/** Text carved / painted on a plate (canvas texture). */
export function textPlate(text, w, h, { bg = '#5a574f', fg = '#2a2824', font = 'bold 64px Georgia, serif', glow = null } = {}) {
  const c = document.createElement('canvas');
  c.width = 512;
  c.height = Math.round((512 * h) / w);
  const x = c.getContext('2d');
  x.fillStyle = bg;
  x.fillRect(0, 0, c.width, c.height);
  x.font = font;
  x.textAlign = 'center';
  x.textBaseline = 'middle';
  if (glow) (x.shadowColor = glow), (x.shadowBlur = 18);
  x.fillStyle = fg;
  const lines = text.split('\n');
  lines.forEach((l, i) => x.fillText(l, 256, (c.height * (i + 0.5)) / lines.length + 4));
  const t = new THREE.CanvasTexture(c);
  t.colorSpace = THREE.SRGBColorSpace;
  return new THREE.Mesh(new THREE.PlaneGeometry(w, h), new THREE.MeshLambertMaterial({ map: t }));
}

/** Oak post with a copper strap clip on top; returns the strap point. */
export function linePost(scene, world, x, z, h = 3.2) {
  const g = grp(scene, x, 0, z, Math.random() * 3);
  mesh(g, new THREE.BoxGeometry(0.22, h, 0.22), '#4a3622', 0, h / 2, 0);
  mesh(g, new THREE.BoxGeometry(0.6, 0.12, 0.14), '#3e2c1c', 0, h - 0.15, 0);
  mesh(g, new THREE.CylinderGeometry(0.07, 0.07, 0.14, 6), '#b06a3a', 0, h + 0.02, 0);
  if (world) world.circle(x, z, 0.16, h, 'tree');
  return new THREE.Vector3(x, h + 0.08, z);
}

/** Copper strap slung between post tops (a few sagging segments). */
export function strap(scene, pts) {
  const m = mat('#9a5a30');
  for (let i = 0; i < pts.length - 1; i++) {
    const a = pts[i], b = pts[i + 1];
    const n = 5;
    for (let k = 0; k < n; k++) {
      const t0 = k / n, t1 = (k + 1) / n;
      const p0 = new THREE.Vector3().lerpVectors(a, b, t0), p1 = new THREE.Vector3().lerpVectors(a, b, t1);
      p0.y -= Math.sin(Math.PI * t0) * 0.45;
      p1.y -= Math.sin(Math.PI * t1) * 0.45;
      const d = p1.clone().sub(p0), len = d.length();
      const s = new THREE.Mesh(new THREE.BoxGeometry(0.05, 0.02, len), m);
      s.position.copy(p0).add(p1).multiplyScalar(0.5);
      s.lookAt(p1);
      scene.add(s);
    }
  }
}

/** A sag point on the strap between two posts (for sparks travelling along it). */
export function strapPoint(a, b, t, out = new THREE.Vector3()) {
  out.lerpVectors(a, b, t);
  out.y -= Math.sin(Math.PI * t) * 0.45;
  return out;
}

/** Smooth, unrusted, faintly glowing salvage: a plate off the ship. */
export function hullPlate(parent, w, d, x, y, z, rot) {
  const g = grp(parent, x, y, z);
  if (rot) g.rotation.set(...rot);
  mesh(g, new THREE.BoxGeometry(w, 0.05, d), null, 0, 0, 0, { material: new THREE.MeshPhongMaterial({ color: '#4a5258', specular: '#8fa0a8', shininess: 70, flatShading: true }) });
  const seam = glowMat('#7ff6e6', 1.2);
  mesh(g, new THREE.BoxGeometry(w * 0.86, 0.06, 0.025), null, 0, 0.005, d * 0.18, { material: seam, shadow: false });
  mesh(g, new THREE.BoxGeometry(0.025, 0.06, d * 0.7), null, w * 0.3, 0.005, 0, { material: seam, shadow: false });
  return g;
}

export { glowMat, mat };

/**
 * Author a cramped interior on a 1 m grid. Each row is a string; '.' is floor, a char in `spec` is a
 * solid block ({ h, color, kind, make? }), anything else is a marker returned as cell centres.
 * Runs of the same block merge into one mesh piece and one collider. Inside `zone` the blocks slice
 * down with the walls (unless the spec says cut: false).
 */
export function blocks(map, x0, z0, rows, spec, zone) {
  const out = {};
  const geos = new Map();
  rows.forEach((row, j) => {
    let i = 0;
    while (i < row.length) {
      const c = row[i], sp = spec[c];
      if (!sp) {
        if (c !== '.') (out[c] ??= []).push([x0 + i + 0.5, z0 + j + 0.5]);
        i++;
        continue;
      }
      let k = i;
      while (k < row.length && row[k] === c) k++;
      const cx = x0 + (i + k) / 2, cz = z0 + j + 0.5, w = k - i;
      const col = map.world.box(x0 + i, x0 + k, z0 + j, z0 + j + 1, sp.h, sp.kind || 'stone');
      if (sp.make) sp.make(cx, cz, w, col);
      else {
        const h = sp.h * (0.92 + ((i * 7 + j * 13) % 5) * 0.03);
        const g = new THREE.BoxGeometry(w, h, 1).translate(cx, h / 2, cz);
        const key = `${sp.color}|${sp.cut !== false}`;
        if (!geos.has(key)) geos.set(key, []);
        geos.get(key).push(g);
      }
      i = k;
    }
  });
  for (const [key, list] of geos) {
    const [color, cut] = key.split('|');
    const m = new THREE.Mesh(mergeGeometries(list, false), fadeMat(color, cut === 'true' ? map.roofs[zone]?.cut : null, zone));
    for (const g of list) g.dispose();
    m.castShadow = m.receiveShadow = true;
    map.scene.add(m);
  }
  return out;
}

const fades = new Map();
/** Lambert material that dithers away around the hunter; with `cut`, it also slices down with its zone's walls. */
export function fadeMat(color, cut = null, zone = '') {
  const key = cut ? `${zone}${color}` : color;
  if (!fades.has(key)) fades.set(key, applyOcclusionFade(new THREE.MeshLambertMaterial({ color, flatShading: true }), { cut }));
  return fades.get(key);
}
