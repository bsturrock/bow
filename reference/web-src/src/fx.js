import * as THREE from 'three';
import { rand, pick } from './util.js';

const MAX = 6000;
const _m = new THREE.Matrix4();
const _q = new THREE.Quaternion();
const _p = new THREE.Vector3();
const _s = new THREE.Vector3();
const _e = new THREE.Euler();

export const PAL = {
  fire: ['#ffb02e', '#ff7a1a', '#ffd86b', '#ff4d12'].map((c) => new THREE.Color(c)),
  smoke: ['#2b2b2b', '#3a3835', '#4a4642'].map((c) => new THREE.Color(c)),
  dirt: ['#4a3a26', '#3b2e1e', '#5a4a32', '#2e2418'].map((c) => new THREE.Color(c)),
  wood: ['#7a5a3a', '#5e4128', '#8c6a44'].map((c) => new THREE.Color(c)),
  spark: ['#fff1b0', '#ffd34d', '#ffffff'].map((c) => new THREE.Color(c)),
  arcane: ['#c07bff', '#8a4dff', '#e6c8ff', '#5b2bd6'].map((c) => new THREE.Color(c)),
  ghost: ['#7dffb0', '#3dff8a', '#c8ffe0'].map((c) => new THREE.Color(c)),
  bad: ['#ff2a2a', '#ff6b6b'].map((c) => new THREE.Color(c)),
};

/** Unlit glowing/dusty particles: embers, smoke, dirt, sparks, explosions + pooled flash lights. */
export class Fx {
  constructor(scene) {
    this.mesh = new THREE.InstancedMesh(new THREE.BoxGeometry(1, 1, 1), new THREE.MeshBasicMaterial({ color: 0xffffff }), MAX);
    this.mesh.instanceColor = new THREE.InstancedBufferAttribute(new Float32Array(MAX * 3), 3);
    this.mesh.count = 0;
    this.mesh.frustumCulled = false;
    scene.add(this.mesh);
    this.p = [];
    this.lights = [];
    for (let i = 0; i < 3; i++) {
      const l = new THREE.PointLight('#ffaa44', 0, 14, 1.6);
      l.layers.enableAll();
      scene.add(l);
      this.lights.push({ l, t: 0, dur: 1, peak: 0 });
    }
  }

  spawn(x, y, z, vx, vy, vz, size, life, color, grav = 0, drag = 1, grow = 0) {
    if (this.p.length >= MAX) return;
    this.p.push({ x, y, z, vx, vy, vz, size, life, max: life, color, grav, drag, grow, rx: rand(0, 6), ry: rand(0, 6) });
  }

  burst(pt, n, { speed = 4, up = 2, colors = PAL.fire, size = [0.05, 0.14], life = [0.4, 1], grav = 0, drag = 1.5, grow = 0, spread = 1 } = {}) {
    if (this.p.length > MAX * 0.55) n = Math.ceil(n * 0.4); // heavy load (chained explosions): thin out, keep the shape
    for (let i = 0; i < n; i++) {
      const u = Math.random() * 2 - 1, t = Math.random() * 6.283, r = Math.sqrt(1 - u * u);
      const sp = speed * rand(0.3, 1);
      this.spawn(pt.x, pt.y, pt.z, r * Math.cos(t) * sp * spread, u * sp * 0.6 + rand(0, up), r * Math.sin(t) * sp * spread, rand(size[0], size[1]), rand(life[0], life[1]), pick(colors), grav, drag, grow);
    }
  }

  explosion(pt, radius = 3) {
    this.burst(pt, 60 + radius * 12, { speed: radius * 4.5, up: 3, colors: PAL.fire, size: [0.08, 0.26], life: [0.25, 0.7], drag: 3 });
    this.burst(pt, 30, { speed: radius * 1.5, up: 2.5, colors: PAL.smoke, size: [0.3, 0.6], life: [0.8, 1.8], drag: 2, grow: 0.9 });
    this.burst(pt, 26, { speed: radius * 3, up: 5, colors: PAL.spark, size: [0.03, 0.06], life: [0.4, 0.9], grav: 14, drag: 0.6 });
    this.flash(pt, '#ffa040', 12 + radius * 4, 0.35);
  }

  flash(pt, color, intensity, dur) {
    const slot = this.lights.reduce((a, b) => (a.t / a.dur > b.t / b.dur ? a : b));
    slot.l.position.set(pt.x, pt.y + 1.2, pt.z);
    slot.l.color.set(color);
    slot.t = 0;
    slot.dur = dur;
    slot.peak = intensity;
  }

  dirt() {
    return pick(PAL.dirt);
  }

  update(dt) {
    const P = this.p;
    for (let i = P.length - 1; i >= 0; i--) {
      const q = P[i];
      q.life -= dt;
      if (q.life <= 0) {
        P[i] = P[P.length - 1];
        P.pop();
        continue;
      }
      q.vy -= q.grav * dt;
      const d = Math.exp(-q.drag * dt);
      q.vx *= d;
      q.vy *= d;
      q.vz *= d;
      q.x += q.vx * dt;
      q.y += q.vy * dt;
      q.z += q.vz * dt;
      if (q.y < 0.03) (q.y = 0.03), (q.vy = Math.abs(q.vy) * 0.2);
      q.rx += dt * 3;
    }
    const ca = this.mesh.instanceColor.array;
    for (let i = 0; i < P.length; i++) {
      const q = P[i];
      const k = q.life / q.max;
      const s = q.size * (q.grow ? 1 + (1 - k) * q.grow * 3 : 0.3 + 0.7 * k);
      _m.compose(_p.set(q.x, q.y, q.z), _q.setFromEuler(_e.set(q.rx, q.ry, 0)), _s.set(s, s, s));
      this.mesh.setMatrixAt(i, _m);
      ca[i * 3] = q.color.r;
      ca[i * 3 + 1] = q.color.g;
      ca[i * 3 + 2] = q.color.b;
    }
    this.mesh.count = P.length;
    this.mesh.instanceMatrix.needsUpdate = true;
    this.mesh.instanceColor.needsUpdate = true;
    for (const s of this.lights) {
      s.t += dt;
      const k = Math.max(0, 1 - s.t / s.dur);
      s.l.intensity = s.peak * k * k;
    }
  }
}
