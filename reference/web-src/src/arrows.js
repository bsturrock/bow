import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { sfx, distVol } from './audio.js';
import { PAL } from './fx.js';
import { GLEAN_R } from './buffs.js';

const TRAIL_FX = {
  burn: PAL.fire,
  chill: ['#c8f7ff', '#8fe3ff', '#effdff'].map((c) => new THREE.Color(c)),
  shock: ['#ffffff', '#b8dcff', '#6fb0ff'].map((c) => new THREE.Color(c)),
  explosive: PAL.spark,
};

const Z = new THREE.Vector3(0, 0, 1);
export const GRAVITY = 4.5; // light: flat-ish trajectory
const MAX_STUCK = 240;
const PICKUP_HEIGHT = 2.6; // arrows stuck higher than this (up a trunk) are out of reach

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
const _hand = new THREE.Vector3();

function glintTexture() {
  const c = document.createElement('canvas');
  c.width = c.height = 64;
  const x = c.getContext('2d');
  const gr = x.createRadialGradient(32, 32, 0, 32, 32, 32);
  gr.addColorStop(0, 'rgba(255,255,255,1)');
  gr.addColorStop(0.25, 'rgba(255,240,190,0.7)');
  gr.addColorStop(1, 'rgba(255,220,140,0)');
  x.fillStyle = gr;
  x.fillRect(0, 0, 64, 64);
  return new THREE.CanvasTexture(c);
}

export class Arrows {
  constructor(game) {
    this.game = game;
    this.flying = [];
    this.stuck = []; // { mesh, recoverable, pos, live, pin }
    this.collecting = [];
    this.pickupSfxT = 0;
    // soft pulsing glints mark arrows lying around to collect
    this.glintPos = new Float32Array(MAX_STUCK * 3);
    const gGeo = new THREE.BufferGeometry();
    gGeo.setAttribute('position', new THREE.BufferAttribute(this.glintPos, 3).setUsage(THREE.DynamicDrawUsage));
    gGeo.setDrawRange(0, 0);
    this.glint = new THREE.Points(
      gGeo,
      new THREE.PointsMaterial({ map: glintTexture(), color: 0xffd98a, size: 1.2, transparent: true, depthWrite: false, blending: THREE.AdditiveBlending }),
    );
    this.glint.frustumCulled = false;
    this.glint.renderOrder = 3;
    this.glintT = 0;
    this.wobbles = [];
    this.ray = new THREE.Raycaster();
    this.trailGeo = new THREE.BoxGeometry(0.035, 0.035, 1).translate(0, 0, -0.5);
    this.trailMat = new THREE.MeshBasicMaterial({ color: 0xfff6e0, transparent: true, opacity: 0.4, depthWrite: false });
    this.trailMats = new Map(); // perk colour -> brighter trail
  }

  trailFor(perks) {
    if (!perks) return this.trailMat;
    let m = this.trailMats.get(perks.color);
    if (!m) this.trailMats.set(perks.color, (m = new THREE.MeshBasicMaterial({ color: perks.color, transparent: true, opacity: 0.75, depthWrite: false, blending: THREE.AdditiveBlending })));
    return m;
  }

  mesh() {
    const m = new THREE.Mesh(makeArrowGeometry(), arrowMaterial());
    m.castShadow = true;
    return m;
  }

  /** bow: { speed (m/s), power (0-1 impact/gore), dmg, range (m before the arrow dives), pierce, fx (perk snapshot) } */
  fire(origin, dir, bow, recoverable = true) {
    const { speed, power, dmg, range = Infinity, pierce = 0, fx = null } = bow;
    const a = {
      recoverable,
      range,
      perks: fx,
      pierceLeft: pierce,
      mesh: this.mesh(),
      trail: new THREE.Mesh(this.trailGeo, this.trailFor(fx)),
      pos: origin.clone(),
      vel: dir.clone().multiplyScalar(speed),
      power,
      dmg,
      age: 0,
      travel: 0,
      bounces: 0,
      ignore: new Set(),
    };
    // aimed at something high (a bell, a chain): the arrow arcs over walls on the way there
    // high targets look further away than they are (the camera projects them onto the arrow plane), so an
    // arrow aimed at one keeps its steam until it gets there instead of diving at the usual range
    const ot = this.game.interact.overTarget(origin, dir, 45);
    if (ot) {
      a.overDist = ot.dist + 0.6;
      a.range = Math.max(a.range, ot.dist + 1.5);
    }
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
      const B = g.world.bounds;
      if (a.age > 4 || a.pos.x < B.minX - 20 || a.pos.x > B.maxX + 20 || a.pos.z < B.minZ - 20 || a.pos.z > B.maxZ + 20) {
        this.kill(i, true);
        continue;
      }
      if (a.travel > a.range) {
        // out of steam: bleeds speed and drops out of the air
        const k = Math.exp(-dt * 1.6);
        a.vel.x *= k;
        a.vel.z *= k;
        a.vel.y -= GRAVITY * 6 * dt;
      } else a.vel.y -= GRAVITY * dt;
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
      const th = a.overDist > a.travel ? null : g.world.raySegment(a.pos, _next);
      if (th && (!best || th.t * len < best.dist)) best = { kind: th.collider.kind, dist: th.t * len, point: th.point, normal: th.normal, collider: th.collider };
      if (_next.y <= 0) {
        const t = a.pos.y / (a.pos.y - _next.y);
        const d = t * len;
        if (!best || d < best.dist) best = { kind: 'ground', dist: d, point: a.pos.clone().addScaledVector(_dir, d) };
      }

      // map targets (chains, wedges, skulls, the bell) are hit where they appear from the camera
      const sh = g.interact.shootHit(a.pos, _next, a.ignoreS);
      if (sh && (!best || sh.dist < best.dist || (sh.s.over && best.kind !== 'flesh'))) {
        const res = sh.s.hit('arrow', a);
        if (res === 'pass') (a.ignoreS ??= new Set()).add(sh.s);
        else {
          if (res === 'stick') {
            const rec = this.stickTo(a, null, sh.point, _dir.clone(), 0.16 + 0.22 * a.power);
            sfx.wood(distVol(sh.point.distanceTo(g.player.pos), 50));
            g.effects.onLand(a, rec, sh.point, false);
            this.kill(i, false);
          } else {
            this.kill(i, true);
            if (a.recoverable !== false) g.addArrows(1);
          }
          continue;
        }
      }
      if (a.perks) this.perkTrail(a, len);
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
        if (res === 'pass' || res === 'pierce') {
          // straight through: a Lance arrow ignores the whole body it just went through
          if (res === 'pierce' && best.part.owner) for (const p of Object.values(best.part.owner.P)) a.ignore.add(p.mesh);
          a.ignore.add(best.part.mesh);
          a.pos.copy(best.point).addScaledVector(dir, 0.02);
          a.vel.multiplyScalar(res === 'pierce' ? 0.9 : 0.55);
          this.orient(a);
          continue;
        }
        let rec = null;
        if (res === 'stick') rec = this.stickTo(a, best.part.mesh, best.point, dir, 0.1 + 0.42 * a.power);
        else if (res === 'pinned') rec = this.stickTo(a, null, a.pinPoint, dir, 0.28, a.pin);
        if (rec) g.effects.onLand(a, rec, best.point, true);
        this.kill(i, false);
      } else if (best.kind === 'rock' || best.kind === 'stone') {
        sfx.clack(vol);
        a.bounces++;
        const n = best.normal;
        a.vel.addScaledVector(n, -2 * a.vel.dot(n)).multiplyScalar(0.3);
        a.vel.y += 2;
        a.pos.copy(best.point).addScaledVector(n, 0.05);
        if (a.bounces > 2) this.kill(i, true);
        else this.orient(a);
      } else {
        const isTree = best.kind !== 'ground';
        const rec = this.stickTo(a, null, best.point, dir, isTree ? 0.16 + 0.22 * a.power : 0.22 + 0.25 * a.power);
        if (isTree) sfx.wood(vol);
        else sfx.dirt(vol);
        g.effects.onLand(a, rec, best.point, false);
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

  stickTo(a, parent, point, dir, depth, pin = null) {
    const m = a.mesh;
    m.position.copy(point).addScaledVector(dir, depth);
    m.quaternion.setFromUnitVectors(Z, dir);
    if (parent) {
      parent.updateWorldMatrix(true, false);
      parent.attach(m);
    } else {
      this.wobbles.push({ mesh: m, q: m.quaternion.clone(), axis: new THREE.Vector3(1, 0, 0), t: 0 });
    }
    const rec = { mesh: m, recoverable: a.recoverable !== false, pos: point.clone(), live: false, pin };
    this.stuck.push(rec);
    if (this.stuck.length > MAX_STUCK) {
      // cull clutter first, never an arrow the hunter could still pick up
      let i = this.stuck.findIndex((r) => !r.recoverable);
      if (i < 0) i = 0;
      this.stuck[i].mesh.removeFromParent();
      this.stuck.splice(i, 1);
    }
    return rec;
  }

  /** Element sparks streaming off a perked arrow in flight. */
  perkTrail(a, len) {
    const p = a.perks, fx = this.game.fx;
    const cols = p.burn ? TRAIL_FX.burn : p.chill ? TRAIL_FX.chill : p.shock ? TRAIL_FX.shock : p.explosive ? TRAIL_FX.explosive : null;
    if (!cols) return;
    const n = Math.min(4, 1 + Math.floor(len / 0.4));
    for (let k = 0; k < n; k++) {
      const t = Math.random();
      fx.spawn(a.pos.x + _step.x * t + (Math.random() - 0.5) * 0.08, a.pos.y + _step.y * t + (Math.random() - 0.5) * 0.08, a.pos.z + _step.z * t + (Math.random() - 0.5) * 0.08, 0, p.burn ? 0.6 : 0, 0, 0.03 + Math.random() * 0.04, 0.12 + Math.random() * 0.2, cols[(Math.random() * cols.length) | 0], 0, 2);
    }
  }

  /** Walk over stuck arrows to pull them back into the quiver. */
  updatePickup(dt) {
    const g = this.game, p = g.player, scene = g.scene;
    let space = p.alive ? g.bow.quiver - g.ammo : 0;
    const glean = g.buffs?.has('gleaner');
    const reach = glean ? Math.max(g.bow.pickup, GLEAN_R) : g.bow.pickup;
    const r2 = reach * reach;
    this.pickupSfxT -= dt;
    for (let i = this.stuck.length - 1; i >= 0; i--) {
      const rec = this.stuck[i];
      if (!rec.recoverable) continue;
      const m = rec.mesh;
      let root = m;
      while (root.parent) root = root.parent;
      if (root !== scene) {
        // its corpse sank or its barricade was cleared
        this.stuck.splice(i, 1);
        continue;
      }
      const part = m.parent.userData.part;
      rec.live = !!(part && !part.body && part.owner && part.owner.alive); // still walking around in a zombie
      if (rec.live) continue;
      m.getWorldPosition(rec.pos);
      if (space <= 0 || rec.pos.y > PICKUP_HEIGHT) continue;
      const dx = rec.pos.x - p.pos.x, dz = rec.pos.z - p.pos.z;
      // Gleaner: arrows in a fallen zombie come home from anywhere
      const corpse = glean && part && part.owner;
      if (!corpse && dx * dx + dz * dz > r2) continue;
      this.stuck.splice(i, 1);
      if (rec.pin) rec.pin.rd.unpin(rec.pin.c);
      for (let k = this.wobbles.length - 1; k >= 0; k--) if (this.wobbles[k].mesh === m) this.wobbles.splice(k, 1);
      scene.attach(m);
      this.collecting.push({ mesh: m, t: 0, from: m.position.clone() });
      space -= g.addArrows(1);
      if (this.pickupSfxT <= 0) {
        sfx.pickup();
        this.pickupSfxT = 0.06;
      }
    }
    // glints on every arrow still out there
    if (!this.glint.parent) scene.add(this.glint);
    let n = 0;
    for (const rec of this.stuck) {
      if (!rec.recoverable || rec.live || rec.pos.y > PICKUP_HEIGHT) continue;
      this.glintPos[n * 3] = rec.pos.x;
      this.glintPos[n * 3 + 1] = rec.pos.y + 0.12;
      this.glintPos[n * 3 + 2] = rec.pos.z;
      n++;
    }
    this.glint.geometry.setDrawRange(0, n);
    this.glint.geometry.attributes.position.needsUpdate = true;
    this.glintT += dt;
    this.glint.material.opacity = (g.ammo < g.bow.quiver ? 0.7 : 0.35) + 0.25 * Math.sin(this.glintT * 4.5);

    // collected arrows zip to the hunter's hip
    for (let i = this.collecting.length - 1; i >= 0; i--) {
      const c = this.collecting[i];
      c.t += dt * 5;
      const k = Math.min(1, c.t), e = k * k;
      c.mesh.position.lerpVectors(c.from, _hand.set(p.pos.x, 1.2, p.pos.z), e);
      c.mesh.scale.setScalar(1 - 0.7 * e);
      if (k >= 1) {
        c.mesh.removeFromParent();
        this.collecting.splice(i, 1);
      }
    }
  }

  clear() {
    for (const a of this.flying) a.mesh.removeFromParent(), a.trail.removeFromParent();
    for (const r of this.stuck) r.mesh.removeFromParent();
    for (const c of this.collecting) c.mesh.removeFromParent();
    this.flying.length = this.stuck.length = this.wobbles.length = this.collecting.length = 0;
  }
}
