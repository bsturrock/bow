import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { sfx, distVol } from './audio.js';
import { WORLD_HALF } from './world.js';

const Z = new THREE.Vector3(0, 0, 1);
const GRAVITY = 4.5; // light: high-velocity, flat trajectory
const MAX_STUCK = 240;

function colored(geo, color) {
  const c = new THREE.Color(color);
  const n = geo.attributes.position.count;
  const arr = new Float32Array(n * 3);
  for (let i = 0; i < n; i++) arr.set([c.r, c.g, c.b], i * 3);
  geo.setAttribute('color', new THREE.BufferAttribute(arr, 3));
  return geo;
}

let _geo = null;
let _mat = null;
// Arrow local frame: tip at origin, shaft along -Z.
export function makeArrowGeometry() {
  if (_geo) return _geo;
  const tip = colored(new THREE.ConeGeometry(0.045, 0.14, 4).rotateX(Math.PI / 2).translate(0, 0, -0.07), '#d9d9d9');
  const shaft = colored(new THREE.BoxGeometry(0.024, 0.024, 0.78).translate(0, 0, -0.14 - 0.39), '#c9a46c');
  const f1 = colored(new THREE.BoxGeometry(0.004, 0.1, 0.17).translate(0, 0, -0.83), '#d23a2a');
  const f2 = colored(new THREE.BoxGeometry(0.1, 0.004, 0.17).translate(0, 0, -0.83), '#f0e6d0');
  _geo = mergeGeometries([tip, shaft, f1, f2]);
  return _geo;
}
export function arrowMaterial() {
  return (_mat ??= new THREE.MeshLambertMaterial({ vertexColors: true, flatShading: true }));
}

const _step = new THREE.Vector3();
const _dir = new THREE.Vector3();
const _next = new THREE.Vector3();

export class Arrows {
  constructor(game) {
    this.game = game;
    this.flying = [];
    this.stuck = [];
    this.wobbles = [];
    this.ray = new THREE.Raycaster();
    this.trailGeo = new THREE.BoxGeometry(0.035, 0.035, 1).translate(0, 0, -0.5);
    this.trailMat = new THREE.MeshBasicMaterial({ color: 0xfff6e0, transparent: true, opacity: 0.4, depthWrite: false });
  }

  mesh() {
    const m = new THREE.Mesh(makeArrowGeometry(), arrowMaterial());
    m.castShadow = true;
    return m;
  }

  fire(origin, dir, power) {
    const speed = 32 + 98 * power; // up to 130 m/s
    const a = {
      mesh: this.mesh(),
      trail: new THREE.Mesh(this.trailGeo, this.trailMat),
      pos: origin.clone(),
      vel: dir.clone().multiplyScalar(speed),
      power,
      age: 0,
      travel: 0,
      bounces: 0,
      ignore: new Set(),
    };
    this.game.scene.add(a.mesh, a.trail);
    this.orient(a);
    this.flying.push(a);
  }

  orient(a) {
    _dir.copy(a.vel).normalize();
    a.mesh.position.copy(a.pos);
    a.mesh.quaternion.setFromUnitVectors(Z, _dir);
    a.trail.position.copy(a.pos).addScaledVector(_dir, -0.85);
    a.trail.quaternion.copy(a.mesh.quaternion);
    a.trail.scale.z = Math.max(0.01, Math.min(a.travel, 1.5 + 4 * a.power * a.power));
  }

  update(dt) {
    const g = this.game;
    for (let i = this.flying.length - 1; i >= 0; i--) {
      const a = this.flying[i];
      a.age += dt;
      if (a.age > 4 || Math.abs(a.pos.x) > WORLD_HALF + 20 || Math.abs(a.pos.z) > WORLD_HALF + 20) {
        this.kill(i, true);
        continue;
      }
      a.vel.y -= GRAVITY * dt;
      _step.copy(a.vel).multiplyScalar(dt);
      const len = _step.length();
      if (len < 1e-6) continue;
      _dir.copy(_step).divideScalar(len);
      _next.copy(a.pos).add(_step);

      let best = null;
      const meshes = g.hitCandidates(a.pos, _next, len);
      if (meshes.length) {
        this.ray.set(a.pos, _dir);
        this.ray.far = len;
        const hits = this.ray.intersectObjects(meshes, false);
        for (const h of hits) {
          if (a.ignore.has(h.object)) continue;
          best = { kind: 'flesh', dist: h.distance, point: h.point, part: h.object.userData.part, normal: h.face.normal.clone() };
          break;
        }
      }
      const th = g.world.raySegment(a.pos, _next);
      if (th && (!best || th.t * len < best.dist)) best = { kind: th.collider.kind, dist: th.t * len, point: th.point, normal: th.normal, collider: th.collider };
      if (_next.y <= 0) {
        const t = a.pos.y / (a.pos.y - _next.y);
        const d = t * len;
        if (!best || d < best.dist) best = { kind: 'ground', dist: d, point: a.pos.clone().addScaledVector(_dir, d) };
      }

      if (!best) {
        a.pos.copy(_next);
        a.travel += len;
        this.orient(a);
        continue;
      }

      const dir = _dir.clone();
      const vol = distVol(best.point.distanceTo(g.player.pos), 50);
      if (best.kind === 'flesh') {
        const res = g.onArrowHitFlesh(a, best.part, best.point, dir, best.normal);
        if (res === 'pass') {
          a.ignore.add(best.part.mesh);
          a.pos.copy(best.point).addScaledVector(dir, 0.02);
          a.vel.multiplyScalar(0.55);
          this.orient(a);
          continue;
        }
        if (res === 'stick') this.stickTo(a, best.part.mesh, best.point, dir, 0.1 + 0.42 * a.power);
        else if (res === 'pinned') this.stickTo(a, null, a.pinPoint, dir, 0.28);
        this.kill(i, false);
      } else if (best.kind === 'rock') {
        sfx.clack(vol);
        a.bounces++;
        const n = best.normal;
        a.vel.addScaledVector(n, -2 * a.vel.dot(n)).multiplyScalar(0.3);
        a.vel.y += 2;
        a.pos.copy(best.point).addScaledVector(n, 0.05);
        if (a.bounces > 2) this.kill(i, true);
        else this.orient(a);
      } else {
        const isTree = best.kind === 'tree';
        this.stickTo(a, null, best.point, dir, isTree ? 0.16 + 0.22 * a.power : 0.22 + 0.25 * a.power);
        if (isTree) sfx.wood(vol);
        else sfx.dirt(vol);
        g.onArrowImpact(best.point, best.kind, a.power);
        this.kill(i, false);
      }
    }

    for (let i = this.wobbles.length - 1; i >= 0; i--) {
      const w = this.wobbles[i];
      w.t += dt;
      const k = Math.max(0, 1 - w.t / 0.45);
      w.mesh.quaternion.copy(w.q).multiply(new THREE.Quaternion().setFromAxisAngle(w.axis, Math.sin(w.t * 70) * 0.09 * k));
      if (k <= 0) this.wobbles.splice(i, 1);
    }
  }

  kill(i, removeMesh) {
    const a = this.flying[i];
    a.trail.removeFromParent();
    if (removeMesh) a.mesh.removeFromParent();
    this.flying.splice(i, 1);
  }

  stickTo(a, parent, point, dir, depth) {
    const m = a.mesh;
    m.position.copy(point).addScaledVector(dir, depth);
    m.quaternion.setFromUnitVectors(Z, dir);
    if (parent) {
      parent.updateWorldMatrix(true, false);
      parent.attach(m);
    } else {
      this.wobbles.push({ mesh: m, q: m.quaternion.clone(), axis: new THREE.Vector3(1, 0, 0), t: 0 });
    }
    this.stuck.push(m);
    if (this.stuck.length > MAX_STUCK) this.stuck.shift().removeFromParent();
  }

  clear() {
    for (const a of this.flying) a.mesh.removeFromParent(), a.trail.removeFromParent();
    for (const m of this.stuck) m.removeFromParent();
    this.flying.length = this.stuck.length = this.wobbles.length = 0;
  }
}
