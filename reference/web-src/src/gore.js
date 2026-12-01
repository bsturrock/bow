import * as THREE from 'three';
import { rand, pick } from './util.js';
import { addBox } from './rig.js';

const MAXP = 6000; // blood droplets
const MAXD = 3000; // ground decals
const MAXG = 700; // gibs
const GRAV = 18;

const toColors = (arr) => arr.map((c) => new THREE.Color(c));
const BLOOD = {
  deer: toColors(['#a30d0d', '#8a0a0a', '#c41a14', '#7a0606']),
  zombie: toColors(['#5c0d0a', '#6e1410', '#4a0a08', '#3d1a08']),
  player: toColors(['#a30d0d', '#8a0a0a', '#c41a14']),
  ice: toColors(['#bfefff', '#8fd8f0', '#e6fbff']),
};
const DECAL = {
  deer: toColors(['#5a0606', '#6b0909', '#4a0404', '#7a0c0c']),
  zombie: toColors(['#3a0806', '#2e0a04', '#451008', '#2a1404']),
  player: toColors(['#5a0606', '#6b0909']),
  dirt: toColors(['#2a2116', '#33281a', '#231c12']),
  scorch: toColors(['#141210', '#1c1915', '#0f0d0b']),
  ice: toColors(['#5a7a86', '#6b8c99']),
};
const GIBS = {
  deer: toColors(['#8c1414', '#b04848', '#e8d6bd', '#6e0d0d', '#c96a6a']),
  zombie: toColors(['#4d5e36', '#5c0d0a', '#7a2a20', '#ddd0b0', '#3f4a2c']),
  player: toColors(['#8c1414', '#b04848', '#e8d6bd', '#6e0d0d']),
  ice: toColors(['#c8f3ff', '#9fe0f5', '#e8fcff', '#7fc8e0', '#4d5e36']),
};

const _m = new THREE.Matrix4();
const _q = new THREE.Quaternion();
const _q2 = new THREE.Quaternion();
const _p = new THREE.Vector3();
const _s = new THREE.Vector3();
const _v = new THREE.Vector3();
const _d = new THREE.Vector3();
const _e = new THREE.Euler();
const _up = new THREE.Vector3(0, 1, 0);
const _id = new THREE.Quaternion();

function randDir(out) {
  const u = Math.random() * 2 - 1, t = Math.random() * Math.PI * 2, r = Math.sqrt(1 - u * u);
  return out.set(r * Math.cos(t), u, r * Math.sin(t));
}

export class Gore {
  constructor(scene) {
    this.scene = scene;

    // droplets
    this.pMesh = new THREE.InstancedMesh(new THREE.BoxGeometry(1, 1, 1), new THREE.MeshBasicMaterial({ color: 0xffffff }), MAXP);
    this.pMesh.instanceColor = new THREE.InstancedBufferAttribute(new Float32Array(MAXP * 3), 3);
    this.pMesh.count = 0;
    this.pMesh.frustumCulled = false;
    scene.add(this.pMesh);
    this.pPos = new Float32Array(MAXP * 3);
    this.pVel = new Float32Array(MAXP * 3);
    this.pLife = new Float32Array(MAXP);
    this.pSize = new Float32Array(MAXP);
    this.pKind = new Array(MAXP);
    this.pN = 0;

    // decals
    const dg = new THREE.CircleGeometry(1, 7).rotateX(-Math.PI / 2);
    this.dMesh = new THREE.InstancedMesh(
      dg,
      new THREE.MeshLambertMaterial({ color: 0xffffff, polygonOffset: true, polygonOffsetFactor: -2, polygonOffsetUnits: -4 }),
      MAXD
    );
    this.dMesh.instanceColor = new THREE.InstancedBufferAttribute(new Float32Array(MAXD * 3), 3);
    this.dMesh.count = 0;
    this.dMesh.receiveShadow = true;
    this.dMesh.frustumCulled = false;
    scene.add(this.dMesh);
    this.dIdx = 0;
    this.pools = [];
    this.melts = []; // ice splashes shrink away instead of staining the ground

    // gibs
    this.gMesh = new THREE.InstancedMesh(new THREE.IcosahedronGeometry(1, 0), new THREE.MeshLambertMaterial({ color: 0xffffff, flatShading: true }), MAXG);
    this.gMesh.instanceColor = new THREE.InstancedBufferAttribute(new Float32Array(MAXG * 3), 3);
    this.gMesh.count = 0;
    this.gMesh.castShadow = true;
    this.gMesh.frustumCulled = false;
    scene.add(this.gMesh);
    this.gIdx = 0;
    this.gibList = [];
    for (let i = 0; i < MAXG; i++)
      this.gibList.push({ pos: new THREE.Vector3(), vel: new THREE.Vector3(), q: new THREE.Quaternion(), ang: new THREE.Vector3(), size: new THREE.Vector3(), rest: true, kind: 'deer', active: false });

    this.emitters = [];
    this.wounds = [];
  }

  // ---------------------------------------------------------------- droplets
  drop(x, y, z, vx, vy, vz, size, life, kind) {
    if (this.pN >= MAXP) return;
    const i = this.pN++;
    const i3 = i * 3;
    this.pPos[i3] = x; this.pPos[i3 + 1] = y; this.pPos[i3 + 2] = z;
    this.pVel[i3] = vx; this.pVel[i3 + 1] = vy; this.pVel[i3 + 2] = vz;
    this.pSize[i] = size;
    this.pLife[i] = life;
    this.pKind[i] = kind;
    const c = pick(BLOOD[kind] || BLOOD.deer);
    this.pMesh.instanceColor.setXYZ(i, c.r, c.g, c.b);
  }

  killDrop(i) {
    const last = --this.pN;
    if (i === last) return;
    const i3 = i * 3, l3 = last * 3;
    for (let k = 0; k < 3; k++) {
      this.pPos[i3 + k] = this.pPos[l3 + k];
      this.pVel[i3 + k] = this.pVel[l3 + k];
    }
    this.pSize[i] = this.pSize[last];
    this.pLife[i] = this.pLife[last];
    this.pKind[i] = this.pKind[last];
    const ca = this.pMesh.instanceColor.array;
    ca[i3] = ca[l3]; ca[i3 + 1] = ca[l3 + 1]; ca[i3 + 2] = ca[l3 + 2];
  }

  /** Directional spray: most along the arrow (exit), some back-spatter. */
  burst(point, dir, n, speed, kind = 'deer') {
    for (let i = 0; i < n; i++) {
      const fwd = Math.random() < 0.72;
      if (fwd) _v.copy(dir).multiplyScalar(speed * rand(0.2, 1));
      else _v.copy(dir).multiplyScalar(-rand(1, 4));
      randDir(_d);
      _v.addScaledVector(_d, rand(0.6, 3.6));
      _v.y += rand(0.5, 3.5);
      this.drop(point.x, point.y, point.z, _v.x, _v.y, _v.z, rand(0.025, 0.085), rand(0.8, 2.2), kind);
    }
    // ground splatter streaks thrown along the shot
    const k = 2 + Math.min(10, n / 12);
    const ang = Math.atan2(dir.x, dir.z);
    for (let i = 0; i < k; i++) {
      const t = rand(0.4, 1) * (1.5 + speed * 0.12);
      this.decal(point.x + dir.x * t + rand(-0.4, 0.4), point.z + dir.z * t + rand(-0.4, 0.4), rand(0.1, 0.38), ang + rand(-0.3, 0.3), rand(1.4, 3.2), kind);
    }
  }

  gibs(point, dir, n, speed, kind = 'deer') {
    const cols = GIBS[kind] || GIBS.deer;
    for (let i = 0; i < n; i++) {
      const gi = this.gIdx;
      this.gIdx = (this.gIdx + 1) % MAXG;
      if (this.gMesh.count < MAXG) this.gMesh.count++;
      const g = this.gibList[gi];
      g.active = true;
      g.rest = false;
      g.kind = kind;
      g.pos.copy(point);
      randDir(_d);
      g.vel.copy(dir).multiplyScalar(speed * rand(0.15, 0.8)).addScaledVector(_d, rand(2, 6));
      g.vel.y += rand(2, 6);
      const s = rand(0.04, 0.13);
      g.size.set(s * rand(0.7, 1.4), s * rand(0.6, 1.2), s * rand(0.7, 1.4));
      g.q.setFromEuler(_e.set(rand(0, 6), rand(0, 6), rand(0, 6)));
      randDir(g.ang).multiplyScalar(rand(5, 20));
      const c = pick(cols);
      this.gMesh.instanceColor.setXYZ(gi, c.r, c.g, c.b);
    }
    this.gMesh.instanceColor.needsUpdate = true;
  }

  // ---------------------------------------------------------------- decals
  decal(x, z, r, angle = Math.random() * 6.28, stretch = 1, kind = 'deer') {
    const i = this.dIdx;
    this.dIdx = (this.dIdx + 1) % MAXD;
    if (this.dMesh.count < MAXD) this.dMesh.count++;
    const y = 0.015 + (i % 48) * 0.0007;
    _m.compose(_p.set(x, y, z), _q.setFromAxisAngle(_up, angle), _s.set(r, 1, r * stretch));
    this.dMesh.setMatrixAt(i, _m);
    const c = pick(DECAL[kind] || DECAL.deer);
    this.dMesh.setColorAt(i, c);
    this.dMesh.instanceMatrix.needsUpdate = true;
    this.dMesh.instanceColor.needsUpdate = true;
    // if this slot was a growing pool / melting ice, drop it
    this.pools = this.pools.filter((p) => p.i !== i);
    if (this.melts.length) this.melts = this.melts.filter((p) => p.i !== i);
    if (kind === 'ice') this.melts.push({ i, x, y, z, r, ang: angle, st: stretch, t: 0, dur: rand(2.5, 4.5) });
    return i;
  }

  /** Growing blood pool under a corpse. */
  pool(x, z, r, kind) {
    const i = this.decal(x, z, 0.05, Math.random() * 6.28, 1, kind);
    this.pools.push({ i, x, z, r, t: 0, dur: rand(5, 9), ang: Math.random() * 6.28, y: 0.012 });
  }

  // ---------------------------------------------------------------- spurts
  /** Pulsing arterial spray attached to an object (stump). Local point + local dir. */
  spurt(obj, local, localDir, dur, rate, strength, kind) {
    this.emitters.push({ obj, local: local.clone(), dir: localDir.clone().normalize(), dur, rate, strength, kind, t: 0, acc: 0 });
  }

  /** Wound mark stuck on a body part. */
  wound(mesh, worldPoint, localNormal, kind) {
    const lp = mesh.worldToLocal(worldPoint.clone());
    const w = addBox(mesh, [0.11, 0.11, 0.014], [lp.x, lp.y, lp.z], kind === 'zombie' ? '#2e0a04' : '#4a0404', { shadow: false });
    w.quaternion.setFromUnitVectors(new THREE.Vector3(0, 0, 1), localNormal);
    w.rotateZ(Math.random() * 3);
    w.scale.setScalar(rand(0.7, 1.4));
  }

  update(dt) {
    // droplets
    const P = this.pPos, V = this.pVel;
    for (let i = this.pN - 1; i >= 0; i--) {
      const i3 = i * 3;
      this.pLife[i] -= dt;
      V[i3 + 1] -= GRAV * dt;
      const drag = 1 - dt * 0.6;
      V[i3] *= drag; V[i3 + 2] *= drag;
      P[i3] += V[i3] * dt;
      P[i3 + 1] += V[i3 + 1] * dt;
      P[i3 + 2] += V[i3 + 2] * dt;
      if (P[i3 + 1] <= 0.02) {
        if (Math.random() < 0.45) {
          const sp = Math.hypot(V[i3], V[i3 + 2]);
          this.decal(P[i3], P[i3 + 2], this.pSize[i] * rand(1.6, 3.8), Math.atan2(V[i3], V[i3 + 2]), 1 + Math.min(3, sp * 0.25), this.pKind[i]);
        }
        this.killDrop(i);
        continue;
      }
      if (this.pLife[i] <= 0) this.killDrop(i);
    }
    for (let i = 0; i < this.pN; i++) {
      const i3 = i * 3;
      _v.set(V[i3], V[i3 + 1], V[i3 + 2]);
      const sp = _v.length();
      const s = this.pSize[i];
      if (sp > 0.001) _q.setFromUnitVectors(_up, _v.divideScalar(sp));
      else _q.identity();
      _m.compose(_p.set(P[i3], P[i3 + 1], P[i3 + 2]), _q, _s.set(s, s * (1 + Math.min(4, sp * 0.18)), s));
      this.pMesh.setMatrixAt(i, _m);
    }
    this.pMesh.count = this.pN;
    this.pMesh.instanceMatrix.needsUpdate = true;
    this.pMesh.instanceColor.needsUpdate = true;

    // gibs
    let gDirty = false;
    for (let gi = 0; gi < this.gMesh.count; gi++) {
      const g = this.gibList[gi];
      if (!g.active || g.rest) continue;
      gDirty = true;
      g.vel.y -= GRAV * dt;
      g.pos.addScaledVector(g.vel, dt);
      _q2.setFromEuler(_e.set(g.ang.x * dt, g.ang.y * dt, g.ang.z * dt));
      g.q.multiply(_q2);
      const floor = g.size.y * 0.6;
      if (g.pos.y < floor) {
        g.pos.y = floor;
        if (g.vel.y < -2.5) this.decal(g.pos.x, g.pos.z, rand(0.08, 0.22), Math.atan2(g.vel.x, g.vel.z), rand(1, 2.4), g.kind);
        g.vel.y *= -0.3;
        g.vel.x *= 0.55;
        g.vel.z *= 0.55;
        g.ang.multiplyScalar(0.5);
        if (g.vel.lengthSq() < 0.25) g.rest = true;
      } else if (Math.random() < 0.35) {
        this.drop(g.pos.x, g.pos.y, g.pos.z, g.vel.x * 0.2, g.vel.y * 0.2, g.vel.z * 0.2, rand(0.02, 0.05), 0.8, g.kind);
      }
      _m.compose(g.pos, g.q, g.size);
      this.gMesh.setMatrixAt(gi, _m);
    }
    if (gDirty) this.gMesh.instanceMatrix.needsUpdate = true;

    // pools
    let dDirty = false;
    for (let i = this.pools.length - 1; i >= 0; i--) {
      const p = this.pools[i];
      p.t += dt;
      const k = Math.min(1, p.t / p.dur);
      const r = 0.05 + p.r * (1 - (1 - k) * (1 - k));
      _m.compose(_p.set(p.x, p.y, p.z), _q.setFromAxisAngle(_up, p.ang), _s.set(r, 1, r * 0.85));
      this.dMesh.setMatrixAt(p.i, _m);
      dDirty = true;
      if (k >= 1) this.pools.splice(i, 1);
    }
    for (let i = this.melts.length - 1; i >= 0; i--) {
      const p = this.melts[i];
      p.t += dt;
      const k = Math.min(1, p.t / p.dur), r = p.r * (1 - k * k);
      _m.compose(_p.set(p.x, k >= 1 ? -5 : p.y, p.z), _q.setFromAxisAngle(_up, p.ang), _s.set(Math.max(r, 1e-3), 1, Math.max(r, 1e-3) * p.st));
      this.dMesh.setMatrixAt(p.i, _m);
      dDirty = true;
      if (k >= 1) this.melts.splice(i, 1);
    }
    if (dDirty) this.dMesh.instanceMatrix.needsUpdate = true;

    // arterial spurts
    for (let i = this.emitters.length - 1; i >= 0; i--) {
      const e = this.emitters[i];
      e.t += dt;
      if (e.t > e.dur || !e.obj.parent) {
        this.emitters.splice(i, 1);
        continue;
      }
      const fade = 1 - e.t / e.dur;
      const pulse = 0.5 + 0.5 * Math.sin(e.t * 15);
      e.acc += e.rate * fade * (0.25 + 0.75 * pulse) * dt;
      if (e.acc < 1) continue;
      e.obj.updateWorldMatrix(true, false);
      const wp = _p.copy(e.local).applyMatrix4(e.obj.matrixWorld);
      e.obj.getWorldQuaternion(_q);
      const wd = _d.copy(e.dir).applyQuaternion(_q);
      while (e.acc >= 1) {
        e.acc -= 1;
        const sp = rand(1.5, 4.5) * e.strength * (0.4 + pulse * fade);
        randDir(_v);
        this.drop(wp.x, wp.y, wp.z, wd.x * sp + _v.x * 0.6, wd.y * sp + _v.y * 0.6 + 0.5, wd.z * sp + _v.z * 0.6, rand(0.025, 0.06), 1.5, e.kind);
      }
    }
  }

  clear() {
    this.pN = 0;
    this.pMesh.count = 0;
    this.dMesh.count = 0;
    this.dIdx = 0;
    this.gMesh.count = 0;
    this.gIdx = 0;
    this.pools.length = 0;
    this.emitters.length = 0;
  }
}
