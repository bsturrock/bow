import * as THREE from 'three';
import * as CANNON from 'cannon-es';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { physics } from './physics.js';
import { hash2 } from './util.js';

const CELL = 4;

// Screen-space dithered cut-outs so canopy never hides the hunter or the aim point.
export const occlusion = {
  uPlayerScreen: { value: new THREE.Vector2(-9999, -9999) },
  uPlayerDepth: { value: 0 },
  uFadeRadius: { value: 160 },
  uAimScreen: { value: new THREE.Vector2(-9999, -9999) },
  uAimDepth: { value: 0 },
  uAimRadius: { value: 120 },
};

/**
 * Dither geometry away around the hunter (and, with `aim`, around the crosshair). Roofs and the walls
 * of interiors pass aim: false so the crosshair can't be used to peek into rooms.
 * `cut` ({ value }) slices everything above that height off, drawing the inside of the cut dark, so an
 * interior reads like a floor plan while you're in it.
 */
export function applyOcclusionFade(material, { aim = true, cut = null } = {}) {
  if (cut) material.side = THREE.DoubleSide;
  material.userData.occl = { aim, cut }; // read by the Godot slice exporter
  material.onBeforeCompile = (shader) => {
    for (const k of Object.keys(occlusion)) shader.uniforms[k] = occlusion[k];
    if (cut) shader.uniforms.uCut = cut;
    shader.vertexShader = shader.vertexShader
      .replace('#include <common>', `#include <common>\nvarying float vViewDepth;${cut ? '\nvarying float vCutY;' : ''}`)
      .replace(
        '#include <project_vertex>',
        `#include <project_vertex>\nvViewDepth = -mvPosition.z;${
          cut ? '\n{ vec4 cw = vec4(transformed, 1.0);\n#ifdef USE_INSTANCING\ncw = instanceMatrix * cw;\n#endif\nvCutY = (modelMatrix * cw).y; }' : ''
        }`
      );
    shader.fragmentShader = shader.fragmentShader
      .replace(
        '#include <common>',
        `#include <common>
        uniform vec2 uPlayerScreen; uniform float uPlayerDepth; uniform float uFadeRadius;
        uniform vec2 uAimScreen; uniform float uAimDepth; uniform float uAimRadius; varying float vViewDepth;
        ${cut ? 'uniform float uCut; varying float vCutY;' : ''}`
      )
      .replace(
        'void main() {',
        `void main() {
        ${cut ? 'if (vCutY > uCut) discard; if (!gl_FrontFacing) { gl_FragColor = vec4(0.075, 0.07, 0.065, 1.0); return; }' : ''}
        {
          float keep = 1.0;
          if (vViewDepth < uPlayerDepth - 1.0)
            keep = smoothstep(0.45, 1.0, length(gl_FragCoord.xy - uPlayerScreen) / uFadeRadius);
          ${aim ? '' : '//'}if (vViewDepth < uAimDepth - 1.0)
            ${aim ? '' : '//'}keep = min(keep, smoothstep(0.3, 1.0, length(gl_FragCoord.xy - uAimScreen) / uAimRadius));
          if (keep < 1.0) {
            float dither = fract(sin(dot(floor(gl_FragCoord.xy), vec2(12.9898, 78.233))) * 43758.5453);
            if (dither > keep) discard;
          }
        }`
      );
  };
  material.customProgramCacheKey = () => `occl-fade${aim ? '' : '-noaim'}${cut ? '-cut' : ''}`;
  return material;
}

export function jitterGeo(geo, amt, seed = 1) {
  const pos = geo.attributes.position;
  const v = new THREE.Vector3();
  for (let i = 0; i < pos.count; i++) {
    v.fromBufferAttribute(pos, i);
    const k = hash2(Math.round(v.x * 997) + seed * 31, Math.round(v.y * 991) * 7 + Math.round(v.z * 983));
    const len = v.length() || 1;
    v.multiplyScalar(1 + ((k - 0.5) * 2 * amt) / len);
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

const STEER_ANGLES = [0, 0.45, -0.45, 0.9, -0.9, 1.4, -1.4, 2.0, -2.0, 2.6, -2.6];

/**
 * Collision world: circles (trunks, posts, rocks) and axis-aligned boxes (wall tiles,
 * gates, buildings) in a uniform spatial hash. Shared by movement, AI and arrows.
 */
export class World {
  constructor(scene) {
    this.scene = scene;
    this.grid = new Map();
    this.colliders = [];
    this.stamp = 0;
    this._out = [];
    this.bounds = { minX: -60, maxX: 60, minZ: -60, maxZ: 60 };
  }

  key(cx, cz) {
    return cx * 100003 + cz;
  }

  ext(c) {
    return c.type === 'box' ? [c.minX, c.maxX, c.minZ, c.maxZ] : [c.x - c.r, c.x + c.r, c.z - c.r, c.z + c.r];
  }

  addCollider(c) {
    c.type ??= 'circle';
    c._s = 0;
    this.colliders.push(c);
    const [x0, x1, z0, z1] = this.ext(c).map((v) => Math.floor(v / CELL));
    for (let cx = x0; cx <= x1; cx++)
      for (let cz = z0; cz <= z1; cz++) {
        const k = this.key(cx, cz);
        let arr = this.grid.get(k);
        if (!arr) this.grid.set(k, (arr = []));
        arr.push(c);
      }
    return c;
  }

  box(minX, maxX, minZ, maxZ, h, kind) {
    return this.addCollider({ type: 'box', minX, maxX, minZ, maxZ, h, kind });
  }

  circle(x, z, r, h, kind) {
    return this.addCollider({ type: 'circle', x, z, r, h, kind });
  }

  removeCollider(c) {
    const [x0, x1, z0, z1] = this.ext(c).map((v) => Math.floor(v / CELL));
    for (let cx = x0; cx <= x1; cx++)
      for (let cz = z0; cz <= z1; cz++) {
        const arr = this.grid.get(this.key(cx, cz));
        if (arr) {
          const i = arr.indexOf(c);
          if (i >= 0) arr.splice(i, 1);
        }
      }
    const i = this.colliders.indexOf(c);
    if (i >= 0) this.colliders.splice(i, 1);
    if (c.body) physics.world.removeBody(c.body), (c.body = null);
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
    for (let pass = 0; pass < 2; pass++) {
      const cols = this.query(pos.x, pos.z, radius + 1.5);
      for (const c of cols) {
        if (c.type === 'box') {
          const qx = Math.max(c.minX, Math.min(pos.x, c.maxX));
          const qz = Math.max(c.minZ, Math.min(pos.z, c.maxZ));
          const dx = pos.x - qx, dz = pos.z - qz;
          const d2 = dx * dx + dz * dz;
          if (d2 > radius * radius) continue;
          if (d2 > 1e-8) {
            const d = Math.sqrt(d2);
            pos.x += (dx / d) * (radius - d);
            pos.z += (dz / d) * (radius - d);
          } else {
            // centre inside the box: shove out along the shallowest axis
            const l = pos.x - c.minX, r = c.maxX - pos.x, t = pos.z - c.minZ, b = c.maxZ - pos.z;
            const m = Math.min(l, r, t, b);
            if (m === l) pos.x = c.minX - radius;
            else if (m === r) pos.x = c.maxX + radius;
            else if (m === t) pos.z = c.minZ - radius;
            else pos.z = c.maxZ + radius;
          }
        } else {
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
      }
    }
    const b = this.bounds;
    pos.x = Math.max(b.minX + 1, Math.min(b.maxX - 1, pos.x));
    pos.z = Math.max(b.minZ + 1, Math.min(b.maxZ - 1, pos.z));
  }

  isClear(x, z, r) {
    const b = this.bounds;
    if (x < b.minX + 1 || x > b.maxX - 1 || z < b.minZ + 1 || z > b.maxZ - 1) return false;
    const cols = this.query(x, z, r + 1.5);
    for (const c of cols) {
      if (c.type === 'box') {
        const qx = Math.max(c.minX, Math.min(x, c.maxX)), qz = Math.max(c.minZ, Math.min(z, c.maxZ));
        if ((x - qx) ** 2 + (z - qz) ** 2 < r * r) return false;
      } else {
        const dx = x - c.x, dz = z - c.z, m = r + c.r;
        if (dx * dx + dz * dz < m * m) return false;
      }
    }
    return true;
  }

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

  /** Segment vs vertical cylinders and boxes. */
  raySegment(p0, p1) {
    const dx = p1.x - p0.x, dz = p1.z - p0.z, dy = p1.y - p0.y;
    const a = dx * dx + dz * dz;
    if (a < 1e-10) return null;
    const x0 = Math.floor(Math.min(p0.x, p1.x) / CELL), x1 = Math.floor(Math.max(p0.x, p1.x) / CELL);
    const z0 = Math.floor(Math.min(p0.z, p1.z) / CELL), z1 = Math.floor(Math.max(p0.z, p1.z) / CELL);
    const s = ++this.stamp;
    let best = null, bestT = Infinity, bestAxis = 0;
    for (let cx = x0; cx <= x1; cx++)
      for (let cz = z0; cz <= z1; cz++) {
        const arr = this.grid.get(this.key(cx, cz));
        if (!arr) continue;
        for (const c of arr) {
          if (c._s === s) continue;
          c._s = s;
          if (c.noRay) continue;
          let t, axis = 0;
          if (c.type === 'box') {
            let tmin = -Infinity, tmax = Infinity;
            if (Math.abs(dx) < 1e-9) {
              if (p0.x < c.minX || p0.x > c.maxX) continue;
            } else {
              let t1 = (c.minX - p0.x) / dx, t2 = (c.maxX - p0.x) / dx;
              if (t1 > t2) [t1, t2] = [t2, t1];
              tmin = t1;
              tmax = t2;
            }
            if (Math.abs(dz) < 1e-9) {
              if (p0.z < c.minZ || p0.z > c.maxZ) continue;
            } else {
              let t1 = (c.minZ - p0.z) / dz, t2 = (c.maxZ - p0.z) / dz;
              if (t1 > t2) [t1, t2] = [t2, t1];
              if (t1 > tmin) (tmin = t1), (axis = 1);
              tmax = Math.min(tmax, t2);
            }
            if (tmin > tmax || tmin < 0 || tmin > 1) continue;
            t = tmin;
          } else {
            const fx = p0.x - c.x, fz = p0.z - c.z;
            const b = 2 * (fx * dx + fz * dz);
            const cc = fx * fx + fz * fz - c.r * c.r;
            if (cc < 0) continue;
            const disc = b * b - 4 * a * cc;
            if (disc < 0) continue;
            t = (-b - Math.sqrt(disc)) / (2 * a);
            if (t < 0 || t > 1) continue;
          }
          if (t >= bestT) continue;
          const y = p0.y + dy * t;
          if (y < 0 || y > c.h) continue;
          bestT = t;
          best = c;
          bestAxis = axis;
        }
      }
    if (!best) return null;
    const point = new THREE.Vector3(p0.x + dx * bestT, p0.y + dy * bestT, p0.z + dz * bestT);
    let normal;
    if (best.type === 'box') normal = bestAxis === 0 ? new THREE.Vector3(-Math.sign(dx), 0, 0) : new THREE.Vector3(0, 0, -Math.sign(dz));
    else normal = new THREE.Vector3(point.x - best.x, 0, point.z - best.z).normalize();
    return { t: bestT, point, normal, collider: best };
  }

  /** A building wall or window sill between two ground points (furniture and trees don't count). */
  /** Distance along a horizontal segment before a wall, masonry or closed gate blocks sight (furniture doesn't). */
  sightDist(x0, z0, x1, z1, y = 1.2) {
    const a = new THREE.Vector3(x0, y, z0), b = new THREE.Vector3(x1, y, z1);
    const dx = x1 - x0, dz = z1 - z0, L = Math.hypot(dx, dz);
    if (L < 0.05) return L;
    for (let n = 0; n < 8; n++) {
      const hit = this.raySegment(a, b);
      if (!hit) return L;
      const k = hit.collider.kind;
      if (k === 'building' || k === 'stone' || k === 'gate' || k === 'roots') return Math.hypot(hit.point.x - x0, hit.point.z - z0);
      a.set(hit.point.x + (dx / L) * 0.01, y, hit.point.z + (dz / L) * 0.01);
    }
    return L;
  }

  wallBetween(x0, z0, x1, z1, y = 0.5) {
    const a = new THREE.Vector3(x0, y, z0), b = new THREE.Vector3(x1, y, z1);
    const dx = x1 - x0, dz = z1 - z0, L = Math.hypot(dx, dz);
    if (L < 0.05) return false;
    for (let i = 0; i < 8; i++) {
      const hit = this.raySegment(a, b);
      if (!hit) return false;
      if (hit.collider.kind === 'building') return true;
      a.set(hit.point.x + (dx / L) * 0.01, y, hit.point.z + (dz / L) * 0.01); // step past furniture
    }
    return false;
  }

  /** Static physics colliders are created lazily, only where ragdolls go. */
  ensureBodiesNear(x, z, r) {
    const cols = this.query(x, z, r);
    for (const c of cols) {
      if (c.body || c.noPhysics) continue;
      let body;
      if (c.type === 'box') {
        const hx = (c.maxX - c.minX) / 2, hz = (c.maxZ - c.minZ) / 2;
        body = new CANNON.Body({ type: CANNON.Body.STATIC, shape: new CANNON.Box(new CANNON.Vec3(hx, c.h / 2, hz)) });
        body.position.set(c.minX + hx, c.h / 2, c.minZ + hz);
      } else {
        body = new CANNON.Body({ type: CANNON.Body.STATIC, shape: new CANNON.Cylinder(c.r, c.r, c.h, 6) });
        body.position.set(c.x, c.h / 2, c.z);
      }
      physics.world.addBody(body);
      c.body = body;
    }
  }

  // ---------------------------------------------------------------- instanced vegetation
  /** trees: [{x,z,s,rot,round,color,collide}] */
  plantTrees(trees, rng) {
    const pines = trees.filter((t) => !t.round), rounds = trees.filter((t) => t.round);
    const m4 = new THREE.Matrix4(), q = new THREE.Quaternion(), p = new THREE.Vector3(), sc = new THREE.Vector3(), up = new THREE.Vector3(0, 1, 0);
    const col = new THREE.Color();
    const pick = (arr) => arr[(rng() * arr.length) | 0];
    const fadeMat = () => applyOcclusionFade(new THREE.MeshLambertMaterial({ color: 0xffffff, flatShading: true }));
    const trunkGeo = new THREE.CylinderGeometry(0.62, 1, 1, 6).translate(0, 0.5, 0);
    const trunks = new THREE.InstancedMesh(trunkGeo, fadeMat(), Math.max(1, trees.length));
    const pineGeo = mergeGeometries([coneAt(1.4, 2.3, 1.75, 7, 0), coneAt(1.1, 2.0, 2.9, 7, 0.4), coneAt(0.75, 1.8, 4.0, 6, 0.9)]);
    const pineMesh = new THREE.InstancedMesh(pineGeo, fadeMat(), Math.max(1, pines.length));
    const ico = (r, x, y, z, seed) => jitterGeo(new THREE.IcosahedronGeometry(r, 0), 0.18, seed).translate(x, y, z);
    const roundGeo = mergeGeometries([ico(1.4, 0, 3.7, 0, 1), ico(0.95, 0.65, 4.6, 0.3, 2), ico(0.9, -0.6, 4.3, -0.45, 3)]);
    const roundMesh = new THREE.InstancedMesh(roundGeo, fadeMat(), Math.max(1, rounds.length));
    const trunkCols = ['#3a2a1c', '#2f2217', '#46342a', '#261c14'];
    const pineCols = ['#1f3d2a', '#24452a', '#1b3626', '#2a4d30', '#1d3a33'];
    const roundCols = ['#34522a', '#3e5e2c', '#2f4a28', '#5a3e22', '#6b4a22'];
    let ti = 0;
    pines.forEach((t, i) => {
      q.setFromAxisAngle(up, t.rot);
      m4.compose(p.set(t.x, 0, t.z), q, sc.set(t.s, t.s * (0.9 + rng() * 0.35), t.s));
      pineMesh.setMatrixAt(i, m4);
      pineMesh.setColorAt(i, col.set(t.color || pick(pineCols)).multiplyScalar(0.85 + rng() * 0.3));
      const tr = 0.2 * t.s;
      m4.compose(p.set(t.x, 0, t.z), q, sc.set(tr, 2.3 * t.s, tr));
      trunks.setMatrixAt(ti, m4);
      trunks.setColorAt(ti++, col.set(pick(trunkCols)));
      if (t.collide) this.circle(t.x, t.z, tr, 5.8 * t.s, 'tree').noPhysics = t.collide === 'ray';
    });
    rounds.forEach((t, i) => {
      q.setFromAxisAngle(up, t.rot);
      m4.compose(p.set(t.x, 0, t.z), q, sc.set(t.s, t.s, t.s));
      roundMesh.setMatrixAt(i, m4);
      roundMesh.setColorAt(i, col.set(t.color || pick(roundCols)).multiplyScalar(0.85 + rng() * 0.3));
      const tr = 0.22 * t.s;
      m4.compose(p.set(t.x, 0, t.z), q, sc.set(tr, 3.3 * t.s, tr));
      trunks.setMatrixAt(ti, m4);
      trunks.setColorAt(ti++, col.set(pick(trunkCols)));
      if (t.collide) this.circle(t.x, t.z, tr, 5.5 * t.s, 'tree').noPhysics = t.collide === 'ray';
    });
    if (!pines.length) pineMesh.count = 0;
    if (!rounds.length) roundMesh.count = 0;
    for (const im of [trunks, pineMesh, roundMesh]) {
      im.name = 'trees'; // the Godot exporter tags them for the see-through fade
      im.castShadow = true;
      im.receiveShadow = im === trunks;
      im.frustumCulled = false;
      this.scene.add(im);
    }
  }

  /** Generic instanced scatter: items [{x,y,z,s,sy,sz,rot,color}] */
  scatter(geo, items, { shadow = false, receive = false, material } = {}) {
    if (!items.length) return null;
    const im = new THREE.InstancedMesh(geo, material || new THREE.MeshLambertMaterial({ color: 0xffffff, flatShading: true }), items.length);
    const m4 = new THREE.Matrix4(), q = new THREE.Quaternion(), p = new THREE.Vector3(), sc = new THREE.Vector3(), up = new THREE.Vector3(0, 1, 0);
    const col = new THREE.Color();
    items.forEach((it, i) => {
      q.setFromAxisAngle(up, it.rot || 0);
      m4.compose(p.set(it.x, it.y || 0, it.z), q, sc.set(it.s, it.sy ?? it.s, it.sz ?? it.s));
      im.setMatrixAt(i, m4);
      im.setColorAt(i, col.set(it.color));
    });
    im.castShadow = shadow;
    im.receiveShadow = receive;
    im.frustumCulled = false;
    this.scene.add(im);
    return im;
  }
}
