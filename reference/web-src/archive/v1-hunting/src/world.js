import * as THREE from 'three';
import * as CANNON from 'cannon-es';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { physics } from './physics.js';
import { mulberry32, fbm, valueNoise, hash2 } from './util.js';

export const WORLD_HALF = 125;
const CELL = 4;

// Screen-space dithered cut-out so the canopy never hides the hunter.
export const occlusion = {
  uPlayerScreen: { value: new THREE.Vector2(-9999, -9999) },
  uPlayerDepth: { value: 0 },
  uFadeRadius: { value: 160 },
  uAimScreen: { value: new THREE.Vector2(-9999, -9999) },
  uAimDepth: { value: 0 },
  uAimRadius: { value: 120 },
};

export function applyOcclusionFade(material) {
  material.onBeforeCompile = (shader) => {
    shader.uniforms.uPlayerScreen = occlusion.uPlayerScreen;
    shader.uniforms.uPlayerDepth = occlusion.uPlayerDepth;
    shader.uniforms.uFadeRadius = occlusion.uFadeRadius;
    shader.uniforms.uAimScreen = occlusion.uAimScreen;
    shader.uniforms.uAimDepth = occlusion.uAimDepth;
    shader.uniforms.uAimRadius = occlusion.uAimRadius;
    shader.vertexShader = shader.vertexShader
      .replace('#include <common>', '#include <common>\nvarying float vViewDepth;')
      .replace('#include <project_vertex>', '#include <project_vertex>\nvViewDepth = -mvPosition.z;');
    shader.fragmentShader = shader.fragmentShader
      .replace(
        '#include <common>',
        `#include <common>
        uniform vec2 uPlayerScreen; uniform float uPlayerDepth; uniform float uFadeRadius;
        uniform vec2 uAimScreen; uniform float uAimDepth; uniform float uAimRadius; varying float vViewDepth;`
      )
      .replace(
        'void main() {',
        `void main() {
        {
          float keep = 1.0;
          if (vViewDepth < uPlayerDepth - 1.0)
            keep = smoothstep(0.45, 1.0, length(gl_FragCoord.xy - uPlayerScreen) / uFadeRadius);
          if (vViewDepth < uAimDepth - 1.0)
            keep = min(keep, smoothstep(0.3, 1.0, length(gl_FragCoord.xy - uAimScreen) / uAimRadius));
          if (keep < 1.0) {
            float dither = fract(sin(dot(floor(gl_FragCoord.xy), vec2(12.9898, 78.233))) * 43758.5453);
            if (dither > keep) discard;
          }
        }`
      );
  };
  material.customProgramCacheKey = () => 'occl-fade';
  return material;
}

function jitterGeo(geo, amt, seed = 1) {
  const pos = geo.attributes.position;
  const v = new THREE.Vector3();
  for (let i = 0; i < pos.count; i++) {
    v.fromBufferAttribute(pos, i);
    const k = hash2(Math.round(v.x * 997) + seed * 31, Math.round(v.y * 991) * 7 + Math.round(v.z * 983));
    const len = v.length() || 1;
    v.multiplyScalar(1 + (k - 0.5) * 2 * amt / len);
    pos.setXYZ(i, v.x, v.y, v.z);
  }
  geo.computeVertexNormals();
  return geo;
}

function coneAt(r, h, y, seg, rot) {
  const g = new THREE.ConeGeometry(r, h, seg, 1);
  g.rotateY(rot);
  g.translate(0, y + h / 2, 0);
  return g;
}

export class World {
  constructor(scene) {
    this.scene = scene;
    this.grid = new Map();
    this.colliders = [];
    this.stamp = 0;
    this._out = [];
    this.rng = mulberry32(90210);
    this.buildGround();
    this.buildForest();
  }

  key(cx, cz) {
    return cx * 100003 + cz;
  }

  addCollider(c) {
    this.colliders.push(c);
    c._s = 0;
    const x0 = Math.floor((c.x - c.r) / CELL), x1 = Math.floor((c.x + c.r) / CELL);
    const z0 = Math.floor((c.z - c.r) / CELL), z1 = Math.floor((c.z + c.r) / CELL);
    for (let cx = x0; cx <= x1; cx++)
      for (let cz = z0; cz <= z1; cz++) {
        const k = this.key(cx, cz);
        let arr = this.grid.get(k);
        if (!arr) this.grid.set(k, (arr = []));
        arr.push(c);
      }
  }

  query(x, z, r) {
    const out = this._out;
    out.length = 0;
    const s = ++this.stamp;
    const x0 = Math.floor((x - r) / CELL), x1 = Math.floor((x + r) / CELL);
    const z0 = Math.floor((z - r) / CELL), z1 = Math.floor((z + r) / CELL);
    for (let cx = x0; cx <= x1; cx++)
      for (let cz = z0; cz <= z1; cz++) {
        const arr = this.grid.get(this.key(cx, cz));
        if (!arr) continue;
        for (const c of arr) {
          if (c._s === s) continue;
          c._s = s;
          out.push(c);
        }
      }
    return out;
  }

  resolveCircle(pos, radius) {
    const cols = this.query(pos.x, pos.z, radius + 1.5);
    for (const c of cols) {
      const dx = pos.x - c.x, dz = pos.z - c.z;
      const min = radius + c.r;
      const d2 = dx * dx + dz * dz;
      if (d2 < min * min && d2 > 1e-8) {
        const d = Math.sqrt(d2);
        const push = (min - d) / d;
        pos.x += dx * push;
        pos.z += dz * push;
      }
    }
    const lim = WORLD_HALF - 1;
    pos.x = Math.max(-lim, Math.min(lim, pos.x));
    pos.z = Math.max(-lim, Math.min(lim, pos.z));
  }

  isClear(x, z, r) {
    const lim = WORLD_HALF - 2;
    if (x < -lim || x > lim || z < -lim || z > lim) return false;
    const cols = this.query(x, z, r + 1.5);
    for (const c of cols) {
      const dx = x - c.x, dz = z - c.z, m = r + c.r;
      if (dx * dx + dz * dz < m * m) return false;
    }
    return true;
  }

  // Probe a fan of headings, return first unobstructed one.
  steer(pos, dx, dz, r, look, out) {
    for (const a of STEER_ANGLES) {
      const ca = Math.cos(a), sa = Math.sin(a);
      const rx = dx * ca - dz * sa, rz = dx * sa + dz * ca;
      if (this.isClear(pos.x + rx * look, pos.z + rz * look, r) && this.isClear(pos.x + rx * look * 0.5, pos.z + rz * look * 0.5, r)) {
        out.x = rx;
        out.z = rz;
        return out;
      }
    }
    out.x = dx;
    out.z = dz;
    return out;
  }

  // Segment vs vertical cylinders (trunks, rocks).
  raySegment(p0, p1) {
    const dx = p1.x - p0.x, dz = p1.z - p0.z, dy = p1.y - p0.y;
    const a = dx * dx + dz * dz;
    if (a < 1e-10) return null;
    const x0 = Math.floor(Math.min(p0.x, p1.x) / CELL), x1 = Math.floor(Math.max(p0.x, p1.x) / CELL);
    const z0 = Math.floor(Math.min(p0.z, p1.z) / CELL), z1 = Math.floor(Math.max(p0.z, p1.z) / CELL);
    const s = ++this.stamp;
    let best = null, bestT = Infinity;
    for (let cx = x0; cx <= x1; cx++)
      for (let cz = z0; cz <= z1; cz++) {
        const arr = this.grid.get(this.key(cx, cz));
        if (!arr) continue;
        for (const c of arr) {
          if (c._s === s) continue;
          c._s = s;
          const fx = p0.x - c.x, fz = p0.z - c.z;
          const b = 2 * (fx * dx + fz * dz);
          const cc = fx * fx + fz * fz - c.r * c.r;
          if (cc < 0) continue;
          const disc = b * b - 4 * a * cc;
          if (disc < 0) continue;
          const t = (-b - Math.sqrt(disc)) / (2 * a);
          if (t < 0 || t > 1 || t >= bestT) continue;
          const y = p0.y + dy * t;
          if (y < 0 || y > c.h) continue;
          bestT = t;
          best = c;
        }
      }
    if (!best) return null;
    const point = new THREE.Vector3(p0.x + dx * bestT, p0.y + dy * bestT, p0.z + dz * bestT);
    const normal = new THREE.Vector3(point.x - best.x, 0, point.z - best.z).normalize();
    return { t: bestT, point, normal, collider: best };
  }

  // Static physics colliders are created lazily, only where ragdolls go.
  ensureBodiesNear(x, z, r) {
    const cols = this.query(x, z, r);
    for (const c of cols) {
      if (c.body) continue;
      const body = new CANNON.Body({ type: CANNON.Body.STATIC, shape: new CANNON.Cylinder(c.r, c.r, c.h, 6) });
      body.position.set(c.x, c.h / 2, c.z);
      physics.world.addBody(body);
      c.body = body;
    }
  }

  buildGround() {
    const size = 460, seg = 115;
    const g = new THREE.PlaneGeometry(size, size, seg, seg).rotateX(-Math.PI / 2).toNonIndexed();
    const pos = g.attributes.position;
    for (let i = 0; i < pos.count; i++) {
      const x = pos.getX(i), z = pos.getZ(i);
      pos.setY(i, -fbm(x * 0.21 + 50, z * 0.21 + 50) * 0.14);
    }
    const colors = new Float32Array(pos.count * 3);
    const moss = new THREE.Color('#3d5a2a'), moss2 = new THREE.Color('#4c6a30'), dirt = new THREE.Color('#5a4a30'), litter = new THREE.Color('#6b5434');
    const c = new THREE.Color();
    for (let i = 0; i < pos.count; i += 3) {
      const cx = (pos.getX(i) + pos.getX(i + 1) + pos.getX(i + 2)) / 3;
      const cz = (pos.getZ(i) + pos.getZ(i + 1) + pos.getZ(i + 2)) / 3;
      const n = valueNoise(cx * 0.07, cz * 0.07);
      const r = this.rng();
      c.copy(moss).lerp(moss2, valueNoise(cx * 0.2 + 9, cz * 0.2));
      c.lerp(n > 0.55 ? litter : dirt, Math.max(0, n - 0.35) * 1.4);
      c.multiplyScalar(0.88 + r * 0.22);
      for (let k = 0; k < 3; k++) colors.set([c.r, c.g, c.b], (i + k) * 3);
    }
    g.setAttribute('color', new THREE.BufferAttribute(colors, 3));
    g.computeVertexNormals();
    const m = new THREE.Mesh(g, new THREE.MeshLambertMaterial({ vertexColors: true, flatShading: true }));
    m.receiveShadow = true;
    this.scene.add(m);
  }

  buildForest() {
    const rng = this.rng;
    const pines = [], rounds = [], rocks = [], bushes = [], grass = [], shrooms = [];
    const spacing = 2.35;
    const H = WORLD_HALF + 14;
    for (let x = -H; x < H; x += spacing)
      for (let z = -H; z < H; z += spacing) {
        const px = x + (rng() - 0.5) * spacing * 0.85;
        const pz = z + (rng() - 0.5) * spacing * 0.85;
        const d0 = Math.hypot(px, pz);
        if (d0 < 6.5) continue;
        const n = fbm(px * 0.028 + 3, pz * 0.028 - 7);
        const edge = Math.max(Math.abs(px), Math.abs(pz)) > WORLD_HALF - 4;
        const density = edge ? 1 : n < 0.3 ? 0.06 : n < 0.38 ? 0.5 : 0.9;
        if (rng() > density) {
          if (rng() < 0.18) bushes.push([px, pz, 0.5 + rng() * 0.7]);
          continue;
        }
        const s = 0.75 + rng() * 0.8;
        if (rng() < (n < 0.45 ? 0.35 : 0.14)) rounds.push([px, pz, s, rng() * Math.PI * 2]);
        else pines.push([px, pz, s, rng() * Math.PI * 2]);
      }
    for (let i = 0; i < 260; i++) {
      const x = (rng() - 0.5) * 2 * WORLD_HALF, z = (rng() - 0.5) * 2 * WORLD_HALF;
      if (Math.hypot(x, z) < 8) continue;
      rocks.push([x, z, 0.35 + rng() * rng() * 1.6, rng() * 6.28]);
    }
    for (let i = 0; i < 9000; i++) {
      const x = (rng() - 0.5) * 2 * (WORLD_HALF + 10), z = (rng() - 0.5) * 2 * (WORLD_HALF + 10);
      grass.push([x, z, 0.6 + rng() * 0.9, rng() * 6.28]);
    }
    for (let i = 0; i < 260; i++) {
      const x = (rng() - 0.5) * 2 * WORLD_HALF, z = (rng() - 0.5) * 2 * WORLD_HALF;
      shrooms.push([x, z, 0.6 + rng() * 0.8, rng() * 6.28]);
    }

    const m4 = new THREE.Matrix4(), q = new THREE.Quaternion(), p = new THREE.Vector3(), sc = new THREE.Vector3(), up = new THREE.Vector3(0, 1, 0);
    const col = new THREE.Color();
    const pick = (arr) => arr[(rng() * arr.length) | 0];

    // trunks (shared by both tree kinds)
    const trunkGeo = new THREE.CylinderGeometry(0.62, 1, 1, 6).translate(0, 0.5, 0);
    const trunkMat = applyOcclusionFade(new THREE.MeshLambertMaterial({ color: 0xffffff, flatShading: true }));
    const trunks = new THREE.InstancedMesh(trunkGeo, trunkMat, pines.length + rounds.length);
    const trunkCols = ['#4a3423', '#3d2b1d', '#56402a', '#2f241a'];

    const pineGeo = mergeGeometries([coneAt(1.4, 2.3, 1.75, 7, 0), coneAt(1.1, 2.0, 2.9, 7, 0.4), coneAt(0.75, 1.8, 4.0, 6, 0.9)]);
    const pineMat = applyOcclusionFade(new THREE.MeshLambertMaterial({ color: 0xffffff, flatShading: true }));
    const pineMesh = new THREE.InstancedMesh(pineGeo, pineMat, pines.length);
    const pineCols = ['#2c5431', '#33602e', '#264a2c', '#3b6a34', '#2a4f3a', '#40703a'];

    const ico = (r, x, y, z, seed) => jitterGeo(new THREE.IcosahedronGeometry(r, 0), 0.18, seed).translate(x, y, z);
    const roundGeo = mergeGeometries([ico(1.4, 0, 3.7, 0, 1), ico(0.95, 0.65, 4.6, 0.3, 2), ico(0.9, -0.6, 4.3, -0.45, 3)]);
    const roundMat = applyOcclusionFade(new THREE.MeshLambertMaterial({ color: 0xffffff, flatShading: true }));
    const roundMesh = new THREE.InstancedMesh(roundGeo, roundMat, rounds.length);
    const roundCols = ['#4f7a33', '#5d8a3a', '#6b8f2e', '#47702f', '#a8662b', '#b98a32', '#8f4a24'];

    let ti = 0;
    pines.forEach(([x, z, s, r], i) => {
      q.setFromAxisAngle(up, r);
      m4.compose(p.set(x, 0, z), q, sc.set(s, s * (0.9 + rng() * 0.35), s));
      pineMesh.setMatrixAt(i, m4);
      pineMesh.setColorAt(i, col.set(pick(pineCols)).multiplyScalar(0.85 + rng() * 0.3));
      const tr = 0.2 * s;
      m4.compose(p.set(x, 0, z), q, sc.set(tr, 2.3 * s, tr));
      trunks.setMatrixAt(ti, m4);
      trunks.setColorAt(ti++, col.set(pick(trunkCols)));
      this.addCollider({ x, z, r: tr, h: 5.8 * s, kind: 'tree' });
    });
    rounds.forEach(([x, z, s, r], i) => {
      q.setFromAxisAngle(up, r);
      m4.compose(p.set(x, 0, z), q, sc.set(s, s, s));
      roundMesh.setMatrixAt(i, m4);
      roundMesh.setColorAt(i, col.set(pick(roundCols)).multiplyScalar(0.85 + rng() * 0.3));
      const tr = 0.22 * s;
      m4.compose(p.set(x, 0, z), q, sc.set(tr, 3.3 * s, tr));
      trunks.setMatrixAt(ti, m4);
      trunks.setColorAt(ti++, col.set(pick(trunkCols)).offsetHSL(0, 0, 0.05));
      this.addCollider({ x, z, r: tr, h: 5.5 * s, kind: 'tree' });
    });
    for (const im of [trunks, pineMesh, roundMesh]) {
      im.castShadow = true;
      im.receiveShadow = im === trunks;
      im.frustumCulled = false;
      this.scene.add(im);
    }

    // rocks
    const rockGeo = jitterGeo(new THREE.DodecahedronGeometry(1, 0), 0.22, 7);
    const rockMesh = new THREE.InstancedMesh(rockGeo, new THREE.MeshLambertMaterial({ color: 0xffffff, flatShading: true }), rocks.length);
    rocks.forEach(([x, z, s, r], i) => {
      q.setFromAxisAngle(up, r);
      m4.compose(p.set(x, s * 0.15, z), q, sc.set(s * 1.2, s * 0.75, s));
      rockMesh.setMatrixAt(i, m4);
      rockMesh.setColorAt(i, col.set(pick(['#6d706a', '#7c7d74', '#5d615b', '#6f6a5e'])));
      this.addCollider({ x, z, r: s * 0.95, h: s * 0.85, kind: 'rock' });
    });
    rockMesh.castShadow = rockMesh.receiveShadow = true;
    rockMesh.frustumCulled = false;
    this.scene.add(rockMesh);

    // bushes (no collision)
    const bushGeo = mergeGeometries([ico(0.8, 0, 0.35, 0, 11), ico(0.6, 0.55, 0.3, 0.2, 12), ico(0.55, -0.45, 0.25, -0.3, 13)]);
    const bushMesh = new THREE.InstancedMesh(bushGeo, new THREE.MeshLambertMaterial({ color: 0xffffff, flatShading: true }), bushes.length);
    bushes.forEach(([x, z, s], i) => {
      q.setFromAxisAngle(up, rng() * 6.28);
      m4.compose(p.set(x, 0, z), q, sc.set(s, s * 0.85, s));
      bushMesh.setMatrixAt(i, m4);
      bushMesh.setColorAt(i, col.set(pick(['#3f6b2e', '#4d7a33', '#365e2b', '#5a7f2f'])).multiplyScalar(0.85 + rng() * 0.3));
    });
    bushMesh.castShadow = bushMesh.receiveShadow = true;
    bushMesh.frustumCulled = false;
    this.scene.add(bushMesh);

    // grass tufts
    const blade = (rx, rz, x, z) => new THREE.ConeGeometry(0.05, 0.42, 3).translate(0, 0.21, 0).rotateX(rx).rotateZ(rz).translate(x, 0, z);
    const grassGeo = mergeGeometries([blade(0.2, 0.1, 0, 0), blade(-0.25, 0.3, 0.08, 0.05), blade(0.1, -0.35, -0.07, 0.04), blade(-0.1, -0.1, 0.02, -0.08)]);
    const grassMesh = new THREE.InstancedMesh(grassGeo, new THREE.MeshLambertMaterial({ color: 0xffffff, flatShading: true }), grass.length);
    grass.forEach(([x, z, s, r], i) => {
      q.setFromAxisAngle(up, r);
      m4.compose(p.set(x, 0, z), q, sc.set(s, s, s));
      grassMesh.setMatrixAt(i, m4);
      grassMesh.setColorAt(i, col.set(pick(['#4f7a2c', '#5e8a33', '#6b8f3a', '#46702a', '#7a8a3a'])));
    });
    grassMesh.frustumCulled = false;
    this.scene.add(grassMesh);

    // mushrooms
    const shroomGeo = mergeGeometries([
      new THREE.CylinderGeometry(0.03, 0.04, 0.14, 5).translate(0, 0.07, 0).toNonIndexed(),
      new THREE.ConeGeometry(0.11, 0.08, 6).translate(0, 0.17, 0).toNonIndexed(),
    ]);
    const shroomMesh = new THREE.InstancedMesh(shroomGeo, new THREE.MeshLambertMaterial({ color: 0xffffff, flatShading: true }), shrooms.length);
    shrooms.forEach(([x, z, s, r], i) => {
      q.setFromAxisAngle(up, r);
      m4.compose(p.set(x, 0, z), q, sc.set(s, s, s));
      shroomMesh.setMatrixAt(i, m4);
      shroomMesh.setColorAt(i, col.set(pick(['#c0392b', '#d35400', '#e8dcc0'])));
    });
    shroomMesh.frustumCulled = false;
    this.scene.add(shroomMesh);
  }
}

const STEER_ANGLES = [0, 0.45, -0.45, 0.9, -0.9, 1.4, -1.4, 2.0, -2.0, 2.6, -2.6];
