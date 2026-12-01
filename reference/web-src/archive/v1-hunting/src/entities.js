import * as THREE from 'three';
import { buildRig, Ragdoll } from './rig.js';
import { HUNTER, ZOMBIE, DEER, zombieColors } from './characters.js';
import { rand, clamp, angleLerp } from './util.js';
import { sfx, distVol } from './audio.js';

const _v = new THREE.Vector3();

export const RELOAD = 0.55; // seconds to nock the next arrow after a shot

export class Actor {
  constructor(game, spec, opts = {}) {
    this.game = game;
    this.rig = buildRig(spec, opts);
    this.root = this.rig.root;
    this.P = this.rig.parts;
    for (const p of this.rig.list) p.owner = this;
    this.pos = this.root.position;
    this.vel = new THREE.Vector3();
    this.facing = 0;
    this.alive = true;
    this.scale = opts.scale ?? 1;
    this.radius = (opts.radius ?? 0.4) * this.scale;
    this.steerDir = { x: 0, z: 1 };
    this.steerT = 0;
    this.phase = Math.random() * 6;
    this.t = 0;
    this.layer = opts.layer ?? 0;
    if (this.layer) this.root.traverse((o) => o.layers.enable(this.layer));
    game.scene.add(this.root);
  }

  dropLayer(parts) {
    if (this.layer) for (const p of parts) p.mesh.traverse((o) => o.layers.disable(this.layer));
  }

  liveParts() {
    return this.rig.list.filter((p) => !p.body && !p.destroyed);
  }

  hitMeshes(out) {
    for (const p of this.rig.list) if (!p.body && !p.destroyed) out.push(p.mesh);
  }

  die() {
    this.alive = false;
    this.root.updateMatrixWorld(true);
    const parts = this.liveParts();
    this.dropLayer(parts);
    const rd = new Ragdoll(this.game, parts, this.vel, this.kind);
    this.root.removeFromParent();
    return rd;
  }

  /** Detach a limb subtree while still alive (it becomes its own ragdoll). */
  severLive(part) {
    const sub = [];
    const walk = (p) => {
      if (p.body || p.destroyed) return;
      sub.push(p);
      p.children.forEach(walk);
    };
    walk(part);
    this.root.updateMatrixWorld(true);
    part.severed = true;
    this.dropLayer(sub);
    return new Ragdoll(this.game, sub, this.vel, this.kind);
  }

  moveToward(dx, dz, speed, accel, dt) {
    const a = 1 - Math.exp(-dt * accel);
    this.vel.x += (dx * speed - this.vel.x) * a;
    this.vel.z += (dz * speed - this.vel.z) * a;
    this.pos.x += this.vel.x * dt;
    this.pos.z += this.vel.z * dt;
    this.game.world.resolveCircle(this.pos, this.radius);
  }

  walkLegs(names, sw, phase, lean = 0) {
    const P = this.P;
    const [ul, ll, ur, lr] = names;
    const s = Math.sin(phase), c = Math.cos(phase);
    P[ul].pivot.rotation.x = s * sw - lean;
    P[ur].pivot.rotation.x = -s * sw - lean;
    P[ll].pivot.rotation.x = Math.max(0, -c) * sw * 1.5;
    P[lr].pivot.rotation.x = Math.max(0, c) * sw * 1.5;
  }
}

// ======================================================================= player
export class Player extends Actor {
  constructor(game) {
    super(game, HUNTER, { radius: 0.4 });
    this.kind = 'player';
    this.hp = this.maxHp = 100;
    this.draw = 0;
    this.drawing = false;
    this.cool = 0;
    this.lastHurt = 99;
    this.aimBlend = 0;
    this.sinceShot = 99;
    this.bow = this.P.armLL.mesh.userData.bow;
    this.P.armUL.pivot.rotation.order = 'YXZ';
    this.P.armUR.pivot.rotation.order = 'YXZ';
  }

  update(dt) {
    const g = this.game, k = g.keys;
    let mx = (k.KeyD || k.ArrowRight ? 1 : 0) - (k.KeyA || k.ArrowLeft ? 1 : 0);
    let mz = (k.KeyS || k.ArrowDown ? 1 : 0) - (k.KeyW || k.ArrowUp ? 1 : 0);
    const len = Math.hypot(mx, mz);
    if (len) (mx /= len), (mz /= len);
    this.sprinting = !!(k.ShiftLeft || k.ShiftRight) && len > 0 && !this.drawing;
    const speed = 5.2 * (this.sprinting ? 1.65 : 1) * (this.drawing ? 0.55 : 1);
    this.moveToward(mx, mz, speed, 14, dt);

    const ax = g.aimPoint.x - this.pos.x, az = g.aimPoint.z - this.pos.z;
    if (ax * ax + az * az > 0.05) this.facing = angleLerp(this.facing, Math.atan2(ax, az), 1 - Math.exp(-dt * 22));
    this.root.rotation.y = this.facing;

    if (this.cool > 0) {
      this.cool -= dt;
      if (this.cool <= 0) sfx.nock();
    }
    this.sinceShot += dt;
    this.lastHurt += dt;
    if (g.mouseDown) {
      if (!this.drawing && this.cool <= 0) {
        this.drawing = true;
        this.draw = 0;
        sfx.creak();
      }
      if (this.drawing) this.draw = Math.min(1, this.draw + dt / 0.55);
    } else if (this.drawing) this.fire();

    if (this.lastHurt > 4 && this.hp < this.maxHp) this.hp = Math.min(this.maxHp, this.hp + 5 * dt);
    this.animate(dt);
  }

  fire() {
    const g = this.game;
    const power = Math.max(0.12, this.draw);
    this.drawing = false;
    this.draw = 0;
    this.cool = RELOAD;
    this.sinceShot = 0;
    this.root.updateMatrixWorld(true);
    const origin = this.bow.tipWorld(new THREE.Vector3());
    const dir = _v.copy(g.aimPoint).sub(origin);
    const flat = Math.hypot(dir.x, dir.z);
    if (flat < 2.5) dir.set(Math.sin(this.facing), -0.02, Math.cos(this.facing));
    dir.normalize();
    g.arrows.fire(origin, dir, power);
    this.bow.release();
    sfx.twang(power);
    if (power > 0.95) g.shake(0.08);
  }

  /** 0 = just fired, 1 = arrow nocked and ready. */
  get reload() {
    return this.cool > 0 ? 1 - this.cool / RELOAD : 1;
  }

  animate(dt) {
    const P = this.P;
    const sp = Math.hypot(this.vel.x, this.vel.z);
    this.phase += dt * sp * 1.9;
    const sw = Math.min(1, sp / 4) * 0.75;
    this.walkLegs(['legUL', 'legLL', 'legUR', 'legLR'], sw, this.phase);
    P.torso.pivot.position.y = P.torso.restPos.y + Math.abs(Math.sin(this.phase)) * 0.05 * sw;

    const aiming = this.drawing || this.sinceShot < 0.7;
    this.aimBlend += ((aiming ? 1 : 0) - this.aimBlend) * (1 - Math.exp(-dt * 16));
    const b = this.aimBlend, d = this.draw;
    const idleSwing = Math.sin(this.phase) * sw * 0.6;
    P.armUL.pivot.rotation.set(-0.35 + idleSwing * 0.5 + (-Math.PI / 2 + 0.35) * b, -0.2 * b, 0.12 * (1 - b));
    P.armLL.pivot.rotation.set(-0.5 * (1 - b), 0, 0);
    P.armUR.pivot.rotation.set(-0.15 - idleSwing * 0.5 + (-Math.PI / 2 + 0.25) * b, 0.45 * b, -0.12 * (1 - b));
    P.armLR.pivot.rotation.set(-0.4 * (1 - b), 0, (0.4 + 2.3 * d) * b);
    // reloading: draw hand reaches over the shoulder to the quiver and back
    const reach = this.cool > 0 ? Math.sin(Math.PI * this.reload) : 0;
    if (reach > 0) {
      const r = P.armUR.pivot.rotation, f = P.armLR.pivot.rotation;
      r.set(r.x + (-2.75 - r.x) * reach, r.y + (0.35 - r.y) * reach, r.z);
      f.set(f.x + (-1.1 - f.x) * reach, f.y, f.z * (1 - reach));
    }
    P.torso.pivot.rotation.y = -0.25 * b;
    this.bow.setDraw(d, this.drawing, this.cool <= 0, dt);
  }
}

// ======================================================================= zombie
export class Zombie extends Actor {
  constructor(game, x, z) {
    const r = Math.random();
    const variant = r < 0.12 ? 'brute' : r < 0.3 ? 'runner' : 'walker';
    const scale = variant === 'brute' ? 1.28 : rand(0.9, 1.06);
    super(game, ZOMBIE, { scale, colors: zombieColors(), radius: 0.36, layer: 1 });
    this.kind = 'zombie';
    this.variant = variant;
    this.hp = variant === 'brute' ? 280 : 100;
    this.speed = variant === 'runner' ? rand(4.2, 5) : variant === 'brute' ? rand(1.3, 1.7) : rand(1.2, 2.2);
    this.dmg = variant === 'brute' ? 24 : 11;
    this.pos.set(x, 0, z);
    this.attackT = 0.6;
    this.swing = 0;
    this.stagger = 0;
    this.groanT = rand(1, 7);
    this.seed = Math.random() * 10;
  }

  update(dt) {
    const g = this.game, pl = g.player;
    this.t += dt;
    let tx, tz, dist;
    if (pl.alive) {
      tx = pl.pos.x - this.pos.x;
      tz = pl.pos.z - this.pos.z;
      dist = Math.hypot(tx, tz) || 1;
      tx /= dist;
      tz /= dist;
    } else {
      tx = Math.sin(this.seed + this.t * 0.2);
      tz = Math.cos(this.seed + this.t * 0.2);
      dist = 99;
    }
    this.steerT -= dt;
    if (this.steerT <= 0) {
      this.steerT = 0.2 + Math.random() * 0.1;
      if (dist > 2.2) g.world.steer(this.pos, tx, tz, this.radius, 1.8, this.steerDir);
      else (this.steerDir.x = tx), (this.steerDir.z = tz);
    }
    let dx = this.steerDir.x, dz = this.steerDir.z;
    for (const o of g.zombies) {
      if (o === this) continue;
      const ox = this.pos.x - o.pos.x, oz = this.pos.z - o.pos.z;
      const d2 = ox * ox + oz * oz;
      const m = this.radius + o.radius + 0.15;
      if (d2 < m * m && d2 > 1e-6) {
        const d = Math.sqrt(d2);
        dx += (ox / d) * (m - d) * 3;
        dz += (oz / d) * (m - d) * 3;
      }
    }
    const reach = 1.15 * this.scale;
    this.stagger = Math.max(0, this.stagger - dt);
    const sp = this.speed * (this.stagger > 0 ? 0.1 : 1) * (dist < reach * 0.85 ? 0 : 1);
    this.moveToward(dx, dz, sp, 6, dt);
    this.facing = angleLerp(this.facing, Math.atan2(tx, tz), 1 - Math.exp(-dt * 6));
    this.root.rotation.y = this.facing;

    this.swing = Math.max(0, this.swing - dt);
    if (pl.alive && dist < reach + 0.25 && this.stagger <= 0) {
      this.attackT -= dt;
      if (this.attackT <= 0) {
        this.attackT = 1.0;
        this.swing = 0.35;
        g.hurtPlayer(this.dmg, this);
      }
    } else this.attackT = Math.min(this.attackT + dt, 0.5);

    this.groanT -= dt;
    if (this.groanT <= 0) {
      this.groanT = rand(4, 11);
      sfx.groan(distVol(dist, 30) * 0.9);
    }
    this.animate(dt);
  }

  onHurt(dir, power) {
    this.stagger = 0.25 + 0.45 * power;
    this.vel.addScaledVector(dir, 2 + 5 * power);
  }

  animate(dt) {
    const P = this.P;
    const sp = Math.hypot(this.vel.x, this.vel.z);
    const runner = this.variant === 'runner';
    this.phase += dt * (1.2 + sp * (runner ? 1.6 : 2.2));
    const sw = 0.2 + Math.min(1, sp / 2) * (runner ? 0.8 : 0.45);
    const lean = 0.2 + (runner ? 0.3 : 0) - this.stagger * 0.9;
    this.walkLegs(['legUL', 'legLL', 'legUR', 'legLR'], sw, this.phase, lean);
    P.torso.pivot.rotation.x = lean;
    P.torso.pivot.rotation.z = Math.sin(this.phase * 0.5) * 0.09;
    P.torso.pivot.position.y = P.torso.restPos.y + Math.abs(Math.sin(this.phase)) * 0.05;
    P.head.pivot.rotation.set(-0.15 + Math.sin(this.t * 0.9 + this.seed) * 0.15, Math.sin(this.t * 0.7) * 0.2, Math.sin(this.t * 1.3 + this.seed) * 0.3);
    const atk = this.swing > 0 ? Math.sin((1 - this.swing / 0.35) * Math.PI) : 0;
    const armBase = runner ? -0.6 : -1.35;
    P.armUL.pivot.rotation.set(armBase + Math.sin(this.phase * 0.5 + this.seed) * 0.15 - atk * 0.9, 0, 0.15 + atk * 0.3);
    P.armUR.pivot.rotation.set(armBase + Math.sin(this.phase * 0.5 + this.seed + 2) * 0.15 - atk * 0.6, 0, -0.15 - atk * 0.3);
    P.armLL.pivot.rotation.x = -0.25 - atk * 0.6;
    P.armLR.pivot.rotation.x = -0.25 - atk * 0.6;
    if (runner) {
      P.armUL.pivot.rotation.x = -Math.sin(this.phase) * 0.9 - 0.3;
      P.armUR.pivot.rotation.x = Math.sin(this.phase) * 0.9 - 0.3;
    }
  }
}

// ======================================================================= deer
export class Deer extends Actor {
  constructor(game, x, z) {
    super(game, DEER, { scale: rand(0.88, 1.12), radius: 0.45, layer: 2 });
    this.kind = 'deer';
    this.hp = 70;
    this.pos.set(x, 0, z);
    this.facing = Math.random() * 6.28;
    this.state = 'graze';
    this.stateT = rand(2, 6);
    this.target = new THREE.Vector3();
    this.threat = new THREE.Vector3();
    this.bleed = 0;
    this.bleedT = 0;
    this.neckX = 1.5;
    this.headX = 0.4;
    this.tail = this.P.body.mesh.userData.tail;
  }

  flee(from, dur = rand(4, 7)) {
    if (this.state !== 'flee') sfx.bleat(distVol(this.pos.distanceTo(this.game.player.pos), 40));
    this.state = 'flee';
    this.stateT = dur;
    this.threat.copy(from);
  }

  onHurt(dir, power) {
    this.bleed = 12;
    this.flee(_v.copy(this.pos).addScaledVector(dir, -5), rand(7, 10));
  }

  update(dt) {
    const g = this.game, pl = g.player;
    this.t += dt;
    this.stateT -= dt;
    const dP = Math.hypot(pl.pos.x - this.pos.x, pl.pos.z - this.pos.z);

    if (this.state !== 'flee') {
      const notice = pl.sprinting ? 24 : pl.drawing ? 9 : 14;
      if (pl.alive && dP < notice) {
        if (dP < notice * 0.55 || (this.state === 'alert' && this.stateT <= 0)) this.flee(pl.pos);
        else if (this.state !== 'alert') {
          this.state = 'alert';
          this.stateT = rand(1.2, 2.2);
          this.threat.copy(pl.pos);
        }
      }
      for (const z of g.zombies) {
        if (Math.abs(z.pos.x - this.pos.x) < 9 && Math.abs(z.pos.z - this.pos.z) < 9) {
          this.flee(z.pos);
          break;
        }
      }
    }

    let dx = 0, dz = 0, speed = 0;
    switch (this.state) {
      case 'graze':
        if (this.stateT <= 0) {
          this.state = 'walk';
          this.stateT = rand(4, 8);
          const a = Math.random() * 6.28, r = rand(5, 14);
          this.target.set(this.pos.x + Math.sin(a) * r, 0, this.pos.z + Math.cos(a) * r);
        }
        break;
      case 'walk': {
        const tx = this.target.x - this.pos.x, tz = this.target.z - this.pos.z, d = Math.hypot(tx, tz);
        if (d < 1 || this.stateT <= 0) {
          this.state = 'graze';
          this.stateT = rand(3, 8);
        } else {
          dx = tx / d;
          dz = tz / d;
          speed = 1.3;
        }
        break;
      }
      case 'alert': {
        const tx = this.threat.x - this.pos.x, tz = this.threat.z - this.pos.z;
        this.facing = angleLerp(this.facing, Math.atan2(tx, tz), 1 - Math.exp(-dt * 5));
        if (this.stateT <= 0 && dP > 16) {
          this.state = 'graze';
          this.stateT = rand(2, 5);
        }
        break;
      }
      case 'flee': {
        let tx = this.pos.x - this.threat.x, tz = this.pos.z - this.threat.z;
        const d = Math.hypot(tx, tz) || 1;
        tx /= d;
        tz /= d;
        const wob = Math.sin(this.t * 1.7 + this.phase) * 0.5;
        const c = Math.cos(wob), s = Math.sin(wob);
        dx = tx * c - tz * s;
        dz = tx * s + tz * c;
        speed = (this.hp < 40 ? 7 : 10.5) * this.scale;
        if (this.stateT <= 0) {
          this.state = 'walk';
          this.stateT = rand(3, 6);
          this.target.set(this.pos.x + tx * 8, 0, this.pos.z + tz * 8);
        }
        break;
      }
    }

    if (speed > 0) {
      this.steerT -= dt;
      if (this.steerT <= 0) {
        this.steerT = 0.15;
        g.world.steer(this.pos, dx, dz, this.radius, speed > 3 ? 3 : 1.6, this.steerDir);
      }
      dx = this.steerDir.x;
      dz = this.steerDir.z;
      this.facing = angleLerp(this.facing, Math.atan2(dx, dz), 1 - Math.exp(-dt * (speed > 3 ? 9 : 4)));
    }
    this.moveToward(dx, dz, speed, speed > 3 ? 5 : 4, dt);
    this.root.rotation.y = this.facing;

    if (this.bleed > 0) {
      this.bleed -= dt;
      this.bleedT -= dt;
      if (this.bleedT <= 0) {
        this.bleedT = rand(0.08, 0.25);
        g.gore.decal(this.pos.x + rand(-0.3, 0.3), this.pos.z + rand(-0.3, 0.3), rand(0.06, 0.16), Math.random() * 6, 1.4, 'deer');
        g.gore.drop(this.pos.x, 0.9, this.pos.z, rand(-1, 1), 0, rand(-1, 1), rand(0.03, 0.05), 1, 'deer');
      }
    }
    this.animate(dt);
  }

  animate(dt) {
    const P = this.P;
    const sp = Math.hypot(this.vel.x, this.vel.z);
    const run = sp > 4;
    this.phase += dt * (sp * (run ? 1.5 : 2.6));
    const amp = clamp(sp / 2.5, 0, 1) * (run ? 0.95 : 0.45);
    const s = Math.sin(this.phase), c = Math.cos(this.phase);
    const off = run ? 0.6 : Math.PI;
    const legs = [
      ['legFL', 'legFLl', 0],
      ['legBR', 'legBRl', run ? off + 0.4 : 0],
      ['legFR', 'legFRl', run ? 0.35 : off],
      ['legBL', 'legBLl', run ? off + 0.75 : off],
    ];
    for (const [u, l, ph] of legs) {
      const ss = Math.sin(this.phase + ph), cc = Math.cos(this.phase + ph);
      P[u].pivot.rotation.x = ss * amp;
      P[l].pivot.rotation.x = Math.max(0, -cc) * amp * 1.3;
    }
    P.body.pivot.rotation.x = run ? s * 0.12 : 0;
    P.body.pivot.position.y = P.body.restPos.y + (run ? Math.abs(c) * 0.18 : 0);

    let nx = 0.1, hx = 0;
    if (this.state === 'graze') (nx = 1.75), (hx = 0.5);
    else if (this.state === 'alert') (nx = -0.35), (hx = -0.1);
    else if (this.state === 'flee') (nx = 0.35), (hx = -0.15);
    const k = 1 - Math.exp(-dt * 5);
    this.neckX += (nx - this.neckX) * k;
    this.headX += (hx - this.headX) * k;
    P.neck.pivot.rotation.x = this.neckX + (this.state === 'graze' ? Math.sin(this.t * 3) * 0.05 : 0);
    P.head.pivot.rotation.x = this.headX;
    P.head.pivot.rotation.y = this.state === 'alert' ? Math.sin(this.t * 2) * 0.3 : 0;
    if (this.tail) this.tail.rotation.x = this.state === 'flee' || this.state === 'alert' ? -1.6 : -0.5;
  }
}
