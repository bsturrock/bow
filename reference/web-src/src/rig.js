import * as THREE from 'three';
import * as CANNON from 'cannon-es';
import { physics } from './physics.js';

// ---------- shared geometry / material caches ----------
const geoCache = new Map();
export function geoBox(w, h, d) {
  const k = `${w.toFixed(3)}|${h.toFixed(3)}|${d.toFixed(3)}`;
  let g = geoCache.get(k);
  if (!g) geoCache.set(k, (g = new THREE.BoxGeometry(w, h, d)));
  return g;
}
const matCache = new Map();
export function mat(color, basic = false) {
  const k = color + (basic ? '#b' : '');
  let m = matCache.get(k);
  if (!m) {
    m = basic ? new THREE.MeshBasicMaterial({ color }) : new THREE.MeshLambertMaterial({ color, flatShading: true });
    matCache.set(k, m);
  }
  return m;
}
export function addBox(parent, size, pos, color, { rot, basic = false, shadow = true } = {}) {
  const m = new THREE.Mesh(geoBox(...size), mat(color, basic));
  m.position.set(...pos);
  if (rot) m.rotation.set(...rot);
  m.castShadow = shadow;
  parent.add(m);
  return m;
}

/**
 * Build a hierarchical box rig. Each part = pivot Group (joint) + box Mesh (bone).
 * Part box sizes map 1:1 to physics boxes when the rig goes ragdoll.
 */
export function buildRig(spec, { scale = 1, colors = {} } = {}) {
  const pal = { ...spec.colors, ...colors };
  const root = new THREE.Group();
  const parts = {};
  const list = [];
  for (const def of spec.parts) {
    const pivot = new THREE.Group();
    pivot.position.set(...def.joint).multiplyScalar(scale);
    const parent = def.parent ? parts[def.parent] : null;
    (parent ? parent.pivot : root).add(pivot);
    const size = def.size.map((v) => v * scale);
    const mesh = new THREE.Mesh(geoBox(...size), mat(pal[def.color] ?? def.color));
    mesh.position.set(...def.offset).multiplyScalar(scale);
    if (def.rot) mesh.rotation.set(...def.rot);
    mesh.castShadow = true;
    pivot.add(mesh);
    const part = {
      name: def.name, def, pivot, mesh, size, scale, parent,
      children: [], body: null, constraint: null, severed: false, destroyed: false,
      owner: null, ragdoll: null, restPos: pivot.position.clone(),
    };
    mesh.userData.part = part;
    if (parent) parent.children.push(part);
    if (def.decor) def.decor(mesh, scale, pal);
    parts[def.name] = part;
    list.push(part);
  }
  return { root, parts, list };
}

const _jw = new CANNON.Vec3();
const _dw = new CANNON.Vec3();

export class Ragdoll {
  constructor(game, parts, velocity, kind) {
    this.game = game;
    this.kind = kind;
    this.parts = parts;
    this.extra = [];
    this.age = 0;
    this.pooled = false;
    this.sinking = 0;
    this.removed = false;
    this.pinned = false;
    const W = physics.world;
    const info = parts.map((p) => ({
      pos: p.mesh.getWorldPosition(new THREE.Vector3()),
      quat: p.mesh.getWorldQuaternion(new THREE.Quaternion()),
      joint: p.pivot.getWorldPosition(new THREE.Vector3()),
    }));
    const set = new Set(parts);
    parts.forEach((p, i) => {
      const { pos, quat } = info[i];
      const [sx, sy, sz] = p.size;
      const body = new CANNON.Body({
        mass: (p.def.mass ?? 1) * p.scale * p.scale,
        shape: new CANNON.Box(new CANNON.Vec3(sx / 2, sy / 2, sz / 2)),
        linearDamping: 0.04,
        angularDamping: 0.22,
        allowSleep: true,
        sleepSpeedLimit: 0.35,
        sleepTimeLimit: 0.6,
      });
      body.position.set(pos.x, pos.y, pos.z);
      body.quaternion.set(quat.x, quat.y, quat.z, quat.w);
      if (velocity) body.velocity.set(velocity.x, velocity.y || 0, velocity.z);
      W.addBody(body);
      p.body = body;
      p.ragdoll = this;
      game.scene.attach(p.mesh);
    });
    parts.forEach((p, i) => {
      if (!p.parent || !set.has(p.parent)) return;
      const j = info[i].joint;
      const dir = info[i].pos.clone().sub(j);
      if (dir.lengthSq() < 1e-8) dir.set(0, -1, 0);
      dir.normalize();
      const A = p.parent.body, B = p.body;
      _jw.set(j.x, j.y, j.z);
      _dw.set(dir.x, dir.y, dir.z);
      const c = new CANNON.ConeTwistConstraint(A, B, {
        pivotA: A.pointToLocalFrame(_jw, new CANNON.Vec3()),
        pivotB: B.pointToLocalFrame(_jw, new CANNON.Vec3()),
        axisA: A.vectorToLocalFrame(_dw, new CANNON.Vec3()),
        axisB: B.vectorToLocalFrame(_dw, new CANNON.Vec3()),
        angle: p.def.cone ?? 0.9,
        twistAngle: p.def.twist ?? 0.4,
        collideConnected: false,
      });
      W.addConstraint(c);
      p.constraint = c;
    });
    this.main = parts[0];
    const m = this.main.body.position;
    game.world.ensureBodiesNear(m.x, m.z, 7);
    game.addCorpse(this);
  }

  bodies() {
    return this.parts.filter((p) => p.body && !p.destroyed).map((p) => p.body);
  }

  wake() {
    for (const b of this.bodies()) b.wakeUp();
  }

  addVelocity(x, y, z) {
    for (const b of this.bodies()) {
      b.velocity.x += x;
      b.velocity.y += y;
      b.velocity.z += z;
    }
  }

  // world-space joint position of a part's connection to its parent
  jointWorld(p) {
    if (!p.constraint) return null;
    const v = p.body.pointToWorldFrame(p.constraint.pivotB, new CANNON.Vec3());
    return new THREE.Vector3(v.x, v.y, v.z);
  }

  sever(p) {
    if (!p.constraint) return false;
    physics.world.removeConstraint(p.constraint);
    p.constraint = null;
    p.severed = true;
    return true;
  }

  destroyPart(p) {
    if (p.destroyed) return;
    p.destroyed = true;
    const W = physics.world;
    if (p.constraint) W.removeConstraint(p.constraint), (p.constraint = null);
    for (const c of p.children) if (c.constraint) W.removeConstraint(c.constraint), (c.constraint = null);
    this.extra = this.extra.filter((c) => {
      if (c.bodyA === p.body || c.bodyB === p.body) {
        W.removeConstraint(c);
        return false;
      }
      return true;
    });
    if (p.body) W.removeBody(p.body);
    p.mesh.removeFromParent();
  }

  pin(p, hitPoint, anchorPoint) {
    const g = physics.ground;
    const pivotA = p.body.pointToLocalFrame(new CANNON.Vec3(hitPoint.x, hitPoint.y, hitPoint.z), new CANNON.Vec3());
    const pivotB = g.pointToLocalFrame(new CANNON.Vec3(anchorPoint.x, anchorPoint.y, anchorPoint.z), new CANNON.Vec3());
    const c = new CANNON.PointToPointConstraint(p.body, pivotA, g, pivotB, 1400);
    physics.world.addConstraint(c);
    this.extra.push(c);
    this.pinned = true;
    return c;
  }

  /** Pulling the pinning arrow out drops the body. */
  unpin(c) {
    const i = this.extra.indexOf(c);
    if (i < 0) return;
    physics.world.removeConstraint(c);
    this.extra.splice(i, 1);
    this.pinned = this.extra.some((x) => x instanceof CANNON.PointToPointConstraint);
    this.wake();
  }

  update(dt) {
    this.age += dt;
    if (this.sinking > 0) {
      this.sinking += dt;
      for (const p of this.parts) p.mesh.position.y -= dt * 0.5;
      if (this.sinking > 2.6) this.dispose();
      return;
    }
    for (const p of this.parts) {
      if (!p.body || p.destroyed) continue;
      p.mesh.position.copy(p.body.interpolatedPosition);
      p.mesh.quaternion.copy(p.body.interpolatedQuaternion);
    }
    const mb = this.main.body;
    if (!this.main.destroyed && mb) {
      if (!this.pooled && this.age > 0.9 && mb.position.y < 0.9) {
        this.pooled = true;
        const r = Math.min(1.5, Math.max(...this.main.size) * 1.25) * (0.8 + Math.random() * 0.5);
        this.game.gore.pool(mb.position.x, mb.position.z, r, this.kind);
      }
      if (this.age < 5 && ((this.age * 4) | 0) !== (((this.age - dt) * 4) | 0)) {
        this.game.world.ensureBodiesNear(mb.position.x, mb.position.z, 5);
      }
    }
  }

  startSink() {
    if (this.sinking > 0 || this.removed) return;
    const W = physics.world;
    for (const c of this.extra) W.removeConstraint(c);
    this.extra.length = 0;
    for (const p of this.parts) {
      if (p.constraint) W.removeConstraint(p.constraint), (p.constraint = null);
      if (p.body && !p.destroyed) W.removeBody(p.body);
      p.destroyed = true;
    }
    this.sinking = 0.0001;
  }

  dispose() {
    for (const p of this.parts) p.mesh.removeFromParent();
    this.removed = true;
  }
}
