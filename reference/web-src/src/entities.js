import * as THREE from 'three';
import { buildRig, Ragdoll } from './rig.js';
import { HUNTER, ZOMBIE, zombieColors, bowModel } from './characters.js';
import { rand, clamp, angleLerp } from './util.js';
import { GRAVITY } from './arrows.js';
import { sfx, distVol } from './audio.js';
import { mat } from './rig.js';
import { makeMachete } from './weapons.js';
import { arrowPerks } from './perks.js';

const _v = new THREE.Vector3();
const _up = new THREE.Vector3(0, 1, 0);
const _side = new THREE.Vector3();
const tri = () => Math.random() + Math.random() - 1; // -1..1, centre-weighted
const _nav = { x: 0, z: 0 };
const RISE = 1.5; // seconds to claw out of the ground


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
    this.pos.y = Math.max(0, this.pos.y); // never spawn ragdoll bodies under the ground plane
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
    this.pos.y = Math.max(0, this.pos.y);
    this.root.updateMatrixWorld(true);
    part.severed = true;
    this.dropLayer(sub);
    return new Ragdoll(this.game, sub, this.vel, this.kind);
  }

  moveToward(dx, dz, speed, accel, dt) {
    const a = 1 - Math.exp(-dt * accel);
    const x0 = this.pos.x, z0 = this.pos.z;
    this.vel.x += (dx * speed - this.vel.x) * a;
    this.vel.z += (dz * speed - this.vel.z) * a;
    this.pos.x += this.vel.x * dt;
    this.pos.z += this.vel.z * dt;
    this.game.world.resolveCircle(this.pos, this.radius);
    // real displacement (after collision) drives the legs, so walking into a wall doesn't moonwalk
    this.stepX = this.pos.x - x0;
    this.stepZ = this.pos.z - z0;
  }

  /**
   * Stride-matched gait with no foot sliding.
   * Each leg runs a cycle: stance (fraction `duty`), where the planted foot sweeps linearly from
   * +A to -A under the hip, then a smoothstep swing back with a knee lift. The cycle advances by
   * real distance travelled, so a planted foot moves backward exactly as fast as the body moves
   * forward. Hip height follows the planted leg (√(L²-x²)), giving a heavy, grounded bob.
   * `along` = signed distance moved along the legs' facing this frame (negative = backpedal).
   * Returns how far the hips should drop below standing height.
   */
  gait(names, along, sp, L, maxSw, swPerSpeed, dt, lean = 0) {
    const target = sp > 0.15 ? Math.min(maxSw, 0.12 + sp * swPerSpeed) : 0;
    this.sw = (this.sw ?? 0) + (target - (this.sw ?? 0)) * (1 - Math.exp(-dt * 9));
    const sw = this.sw;
    const A = L * Math.sin(sw); // half stride
    const duty = clamp(0.62 - (sp - 2.8) * 0.07, 0.38, 0.62); // walking: double support, running: flight
    this.duty = this.duty === undefined ? duty : this.duty + (duty - this.duty) * (1 - Math.exp(-dt * 4));
    this.phase += (along * Math.PI * 2 * this.duty) / (2 * Math.max(A, 0.05));
    const P = this.P;
    const [ul, ll, ur, lr] = names;
    let hip = 0;
    const st = (this.stance ??= [false, false]);
    for (const [u, l, off, i] of [[ul, ll, 0, 0], [ur, lr, 0.5, 1]]) {
      let t = (this.phase / (Math.PI * 2) + off) % 1;
      if (t < 0) t += 1;
      let x, lift = 0;
      if (t < this.duty) x = A - (2 * A * t) / this.duty;
      else {
        const k = (t - this.duty) / (1 - this.duty);
        x = -A + 2 * A * k * k * (3 - 2 * k);
        lift = Math.sin(Math.PI * k);
      }
      const ang = Math.asin(clamp(x / L, -0.95, 0.95));
      P[u].pivot.rotation.x = -ang - lean - lift * sw * 0.55;
      P[l].pivot.rotation.x = lift * sw * 1.9;
      st[i] = t < this.duty;
      if (st[i]) hip = Math.max(hip, Math.sqrt(L * L - x * x));
    }
    // run flight phase (no planted foot): ease the hips instead of popping up
    const drop = hip ? L - hip : (this.lastDrop ?? 0) * Math.exp(-dt * 6);
    this.lastDrop = drop;
    return drop;
  }
}

// ======================================================================= player
const WALK = 2.5; // m/s, deliberately plodding
const SPRINT = 5.6;
const STAMINA_DRAIN = 1 / 2.2; // a full bar lasts 2.2 s of sprinting
const STAMINA_REGEN = 1 / 3.5; // 3.5 s to refill from empty
const STAMINA_DELAY = 1.0; // pause after sprinting before regen starts
const STAMINA_RECOVER = 0.4; // when exhausted, must refill to this before sprinting again
const HUNTER_LEG = 0.88; // hip joint to sole
const SWITCH_T = 0.35; // seconds to swap weapons

/** The bow, unstrung from the hand and slung diagonally across the back. */
function makeSlungBow() {
  const m = bowModel('slung');
  m.group.position.set(-0.02, 0.06, -0.24);
  m.group.rotation.z = 0.75;
  return m;
}

export class Player extends Actor {
  constructor(game) {
    super(game, HUNTER, { radius: 0.4 });
    this.kind = 'player';
    this.hp = this.maxHp = 100;
    this.mods = { maxHp: 100, drain: 1, regen: 1, sprint: SPRINT }; // personal buffs change these
    this.gesture = null; // { kind: 'drink' | 'kneel' | 'down', t, dur, done }: a short scripted pose, no control
    this.cool = 0;
    this.coolMax = 1;
    this.lastHurt = 99;
    this.aimBlend = 0;
    this.sinceShot = 99;
    this.drawVis = 0.5;
    this.stamina = 1;
    this.sinceSprint = 99;
    this.exhausted = false;
    this.legYaw = 0;
    this.stepX = this.stepZ = 0;
    // aiming: aim = raw progress 0..1 (RMB held), aimEase = smoothed, aimHold = how hard we're braking for it
    this.aim = this.aimEase = this.aimHold = 0;
    this.spread = 0.07;
    this.range = 15;
    this.drawK = 0.72;
    this.bow = this.P.armLL.mesh.userData.bow;
    for (const n of ['armUL', 'armUR', 'legUL', 'legUR']) this.P[n].pivot.rotation.order = 'YXZ';
    // weapons: bow in the left hand, melee in the right; the idle one is stowed
    this.weaponId = 'bow';
    this.switchT = 0;
    this.swingT = -1; // 0..1 through a melee swing, -1 when idle
    this.swingSide = -1; // alternates forehand / backhand
    this.hitDone = false;
    this.machete = makeMachete();
    this.machete.position.set(0, -0.17, 0.02);
    this.machete.rotation.set(Math.PI - 0.55, 0, 0);
    this.machete.visible = false;
    this.P.armLR.mesh.add(this.machete);
    this.slungBow = makeSlungBow();
    // perked bow throws a little coloured light around the hunter (lives from the start: no shader recompile later)
    this.bowLight = new THREE.PointLight('#ffffff', 0, 4, 1.8);
    this.bowLight.position.set(0, 1.1, 0.2);
    this.root.add(this.bowLight);
    this.slung = this.slungBow.group;
    this.slung.visible = false;
    this.P.torso.mesh.add(this.slung);
    this.holstered = false; // both weapons put away (e.g. the bow is inside the Odditron)
  }

  equip(id) {
    this.weaponId = id;
    this.switchT = SWITCH_T;
    this.swingT = -1;
    this.aim = 0;
    this.showWeapons();
    sfx.equip(id);
  }

  showWeapons() {
    const id = this.weaponId, h = this.holstered;
    this.bow.group.visible = !h && id === 'bow';
    this.slung.visible = !h && id !== 'bow';
    this.machete.visible = !h && id === 'machete';
  }

  setHolstered(h) {
    this.holstered = h;
    this.showWeapons();
  }

  /** Perk colours onto both bow models (in hand and slung). */
  setBowGlow(colors) {
    this.bow.setGlow(colors);
    this.slungBow.setGlow(colors);
    this.glowColors = colors;
    if (colors.length) this.bowLight.color.set(colors[colors.length - 1]);
    this.bowLight.intensity = colors.length ? 2.2 : 0;
  }

  update(dt) {
    const g = this.game, k = g.keys;
    // locked at a machine: no moving, no shooting; an open menu just holds the trigger
    // holding E on something (a crank, a wedge) roots you; carrying something keeps your hands full
    const holding = !!g.interact?.hold, carrying = !!this.carrying;
    const gest = this.gesture;
    if (gest) {
      gest.t += dt;
      if (gest.dur && gest.kind !== 'down' && gest.t >= gest.dur) {
        this.gesture = null;
        gest.done?.();
      }
    }
    const locked = !!g.lock || holding || !!gest, busy = locked || !!g.menu || carrying;
    let mx = locked ? 0 : (k.KeyD || k.ArrowRight ? 1 : 0) - (k.KeyA || k.ArrowLeft ? 1 : 0);
    let mz = locked ? 0 : (k.KeyS || k.ArrowDown ? 1 : 0) - (k.KeyW || k.ArrowUp ? 1 : 0);
    if (g.lock?.stand) {
      // step to the machine's spot (slowing in so it settles instead of jittering)
      const dx = g.lock.stand.x - this.pos.x, dz = g.lock.stand.z - this.pos.z, d = Math.hypot(dx, dz);
      if (d > 0.06) (mx = (dx / d) * Math.min(1, d * 2.5)), (mz = (dz / d) * Math.min(1, d * 2.5));
    }
    const len = Math.hypot(mx, mz);
    if (len > 1) (mx /= len), (mz /= len);

    const want = g.slots[g.slot] || 'bow';
    if (want !== this.weaponId) this.equip(want);
    if (this.switchT > 0) this.switchT = Math.max(0, this.switchT - dt);
    const melee = this.weaponId !== 'bow';

    const bow = g.bow;
    const aimHeld = !!g.aimDown && !melee && this.switchT <= 0 && !busy;
    const wasAim = this.aim;
    this.aim = aimHeld ? Math.min(1, this.aim + dt / bow.aimTime) : Math.max(0, this.aim - dt * 4);
    if (aimHeld && wasAim === 0) sfx.creak();
    if (this.aim >= 1 && wasAim < 1) sfx.aimLock();
    this.aimEase = this.aim * this.aim * (3 - 2 * this.aim);
    this.aimHold += ((aimHeld ? 1 : 0) - this.aimHold) * (1 - Math.exp(-dt * 10));

    const wantSprint = !!(k.ShiftLeft || k.ShiftRight) && len > 0 && !aimHeld && !carrying;
    this.sprinting = wantSprint && !this.exhausted && this.stamina > 0;
    if (this.sprinting) {
      this.stamina = Math.max(0, this.stamina - STAMINA_DRAIN * this.mods.drain * dt);
      this.sinceSprint = 0;
      if (this.stamina <= 0) {
        this.exhausted = true;
        sfx.pant();
      }
    } else {
      this.sinceSprint += dt;
      if (this.sinceSprint > STAMINA_DELAY) this.stamina = Math.min(1, this.stamina + STAMINA_REGEN * this.mods.regen * dt);
      if (this.exhausted && this.stamina >= STAMINA_RECOVER) this.exhausted = false;
    }
    let speed = this.sprinting ? this.mods.sprint : WALK * (this.exhausted ? 0.85 : 1);
    speed *= 1 - (1 - bow.aimSlow) * this.aimHold;
    if (this.swingT >= 0) speed *= 0.7; // planted for the swing
    if (carrying) speed *= 0.6;
    this.moveToward(mx, mz, speed, this.sprinting ? 4.5 : 7, dt);

    // current shot quality: tighter, longer and harder the more settled the aim; moving shakes it
    const e = this.aimEase;
    const moving = dt > 0 ? Math.min(1, Math.hypot(this.stepX || 0, this.stepZ || 0) / dt / WALK) : 0;
    this.spread = (bow.hipSpread + (bow.aimSpread - bow.hipSpread) * e) * (1 + 0.6 * moving) * (this.sprinting ? 1.6 : 1);
    this.range = bow.hipRange + (bow.aimRange - bow.hipRange) * e;
    this.drawK = bow.hipDraw + (1 - bow.hipDraw) * e;

    const ax = g.lock ? g.lock.x - this.pos.x : g.aimPoint.x - this.pos.x, az = g.lock ? g.lock.z - this.pos.z : g.aimPoint.z - this.pos.z;
    if (ax * ax + az * az > 0.05) this.facing = angleLerp(this.facing, Math.atan2(ax, az), 1 - Math.exp(-dt * 16));
    this.root.rotation.y = this.facing;

    if (this.cool > 0) {
      this.cool -= dt;
      if (this.cool <= 0) sfx.nock();
    }
    this.sinceShot += dt;
    this.lastHurt += dt;
    g.fireBuffer = Math.max(0, (g.fireBuffer || 0) - dt);
    // click fires; holding repeats as fast as the bow allows; a click just before the nock is buffered
    if (busy) g.fireBuffer = 0;
    if (melee) this.updateMelee(dt, busy);
    else if (!busy && this.switchT <= 0 && this.cool <= 0 && (g.mouseDown || g.fireBuffer > 0)) {
      g.fireBuffer = 0;
      if (g.ammo > 0) this.fire();
      else if (this.sinceDry > 0.35) {
        sfx.dryfire();
        this.sinceDry = 0;
        g.onEmpty();
      }
    }
    this.sinceDry = (this.sinceDry ?? 9) + dt;

    if (this.lastHurt > 4 && this.hp < this.maxHp) this.hp = Math.min(this.maxHp, this.hp + 5 * dt);
    this.animate(dt);
  }

  updateMelee(dt, busy) {
    const g = this.game, w = g.melee;
    if (!busy && this.swingT < 0 && this.switchT <= 0 && (g.mouseDown || g.fireBuffer > 0)) {
      g.fireBuffer = 0;
      this.swingT = 0;
      this.swingSide = -this.swingSide;
      this.hitDone = false;
      sfx.swing();
    }
    if (this.swingT < 0) return;
    this.swingT += dt / w.swing;
    if (!this.hitDone && this.swingT >= w.hitAt) {
      this.hitDone = true;
      g.meleeStrike(this, w);
    }
    if (this.swingT >= 1) this.swingT = -1;
  }

  /** Right-arm machete pose: guard -> wind-up -> fast cut -> recover. Returns the torso twist. */
  meleePose(armSwing) {
    const P = this.P, s = this.swingT, side = this.swingSide;
    const G = [-0.5 + armSwing * 0.3, 0.15, -1.0, 0]; // armUR.x, armUR.y, armLR.x, torso yaw
    // flat sweeps read best from the top-down camera: blade stays near shoulder height
    const W = side > 0 ? [-1.9, -1.25, -1.1, -0.65] : [-1.45, 1.35, -1.6, 0.6];
    const F = side > 0 ? [-1.45, 1.2, -0.2, 0.65] : [-1.4, -1.3, -0.15, -0.65];
    const mix = (a, b, k) => a.map((v, i) => v + (b[i] - v) * k);
    const sm = (k) => k * k * (3 - 2 * k);
    let p = G;
    if (s >= 0) {
      if (s < 0.3) p = mix(G, W, sm(s / 0.3));
      else if (s < 0.5) p = mix(W, F, 1 - (1 - (s - 0.3) / 0.2) ** 3);
      else p = mix(F, G, sm((s - 0.5) / 0.5));
    }
    const up = this.switchT / SWITCH_T; // weapon comes up from the hip while switching
    P.armUR.pivot.rotation.set(p[0] + up * 0.9, p[1], -0.1);
    P.armLR.pivot.rotation.set(p[2] * (1 - up * 0.5), 0, 0);
    P.armUL.pivot.rotation.set(-0.45 - armSwing * 0.4 + (s >= 0 ? -0.35 : 0), -p[1] * 0.3, 0.15);
    P.armLL.pivot.rotation.set(-0.7, 0, 0);
    return p[3];
  }

  fire() {
    const g = this.game, bow = g.bow;
    const shot = { ...bow, speed: bow.speed * this.drawK, power: bow.power * (0.8 + 0.2 * this.aimEase), range: this.range, fx: arrowPerks(bow) };
    g.ammo--;
    this.cool = this.coolMax = bow.cooldown;
    this.sinceShot = 0;
    this.root.updateMatrixWorld(true);
    const origin = this.bow.tipWorld(new THREE.Vector3());
    const to = _v.copy(g.aimPoint).sub(origin);
    const flat = Math.hypot(to.x, to.z);
    const dir = new THREE.Vector3();
    if (flat < 2.5) dir.set(Math.sin(this.facing), -0.02, Math.cos(this.facing));
    else {
      // lead for arrow drop so slow arrows still land where the cursor is (only out to the shot's range;
      // past that the arrow dives short)
      const L = to.length();
      const t = Math.min(L, this.range) / shot.speed;
      dir.copy(to).divideScalar(L / shot.speed);
      dir.y += 0.5 * GRAVITY * t;
    }
    dir.normalize();
    // accuracy: random deviation inside the current spread cone
    _side.crossVectors(dir, _up).normalize();
    dir.applyAxisAngle(_up, tri() * this.spread).applyAxisAngle(_side, tri() * this.spread * 0.6).normalize();
    this.aim = Math.max(0, this.aim - 0.35); // the release jolts the aim; it re-settles while nocking
    const n = bow.shots;
    for (let i = 0; i < n; i++) {
      const a = n > 1 ? (i / (n - 1) - 0.5) * 0.34 : 0; // Splintershot fan: ±10° either side
      const d = dir.clone().applyAxisAngle(_up, a);
      g.arrows.fire(origin, d, shot, i === (n - 1) >> 1); // a volley costs one arrow; only the centre one is recoverable
    }
    this.bow.release();
    this.drawVis = 0;
    sfx.twang(shot.power);
  }

  /** 0 = just fired, 1 = arrow nocked and ready. */
  get reload() {
    return this.cool > 0 ? 1 - this.cool / this.coolMax : 1;
  }

  /** Scripted poses: a tonic to the lips, a knee at a shrine, knocked down by Second Wind. */
  gesturePose() {
    const P = this.P, gs = this.gesture;
    const fadeOut = gs.dur && gs.kind !== 'down' ? Math.min(1, (gs.dur - gs.t) / 0.25) : 1;
    const k = Math.min(1, gs.t / 0.25) * Math.max(0, fadeOut);
    if (gs.kind === 'drink') {
      P.torso.pivot.rotation.x = -0.18 * k;
      P.armUR.pivot.rotation.set(-2.55 * k, 0, -0.45 * k);
      P.armLR.pivot.rotation.set(-1.9 * k, 0, 0);
      P.armUL.pivot.rotation.set(-0.1, 0, 0.12);
      P.armLL.pivot.rotation.set(-0.25, 0, 0);
      return;
    }
    // kneel / down: sink, fold the legs, bow the head
    const down = gs.kind === 'down';
    P.torso.pivot.position.y = P.torso.restPos.y - (down ? 0.5 : 0.38) * k;
    P.torso.pivot.rotation.x = (down ? 0.85 : 0.3) * k;
    P.legUL.pivot.rotation.set(-(down ? 0.9 : 1.6) * k, 0, 0);
    P.legLL.pivot.rotation.set((down ? 0.6 : 1.55) * k, 0, 0);
    P.legUR.pivot.rotation.set((down ? -0.4 : -0.1) * k, 0, 0);
    P.legLR.pivot.rotation.set((down ? 1.7 : 1.5) * k, 0, 0);
    P.armUL.pivot.rotation.set((down ? -0.4 : -0.6) * k, 0, 0.3 * k);
    P.armUR.pivot.rotation.set((down ? -0.4 : -0.6) * k, 0, -0.3 * k);
    P.armLL.pivot.rotation.set(-0.8 * k, 0, 0);
    P.armLR.pivot.rotation.set(-0.8 * k, 0, 0);
  }

  animate(dt) {
    const P = this.P;
    const dx = this.stepX || 0, dz = this.stepZ || 0;
    const dist = Math.hypot(dx, dz);
    const sp = dt > 0 ? dist / dt : 0;
    // legs turn toward the travel direction (torso keeps aiming); past 90° we backpedal instead
    let yaw = this.legYaw;
    if (dist > 1e-4) {
      // two ways to cover this direction: walk it (y1) or backpedal it (y2); keep whichever is
      // closer to the current hip angle so a pure strafe doesn't flicker between the two
      const wrap = (a) => Math.atan2(Math.sin(a), Math.cos(a));
      const y1 = wrap(Math.atan2(dx, dz) - this.facing), y2 = wrap(y1 + Math.PI);
      const lim = Math.PI / 2 + 0.35;
      const ok1 = Math.abs(y1) <= lim, ok2 = Math.abs(y2) <= lim;
      if (ok1 && ok2) yaw = Math.abs(wrap(y1 - this.legYaw)) <= Math.abs(wrap(y2 - this.legYaw)) ? y1 : y2;
      else yaw = ok1 ? y1 : y2;
    } else if (sp < 0.1) yaw = 0;
    this.legYaw = angleLerp(this.legYaw, yaw, 1 - Math.exp(-dt * 10));
    const legDir = this.facing + this.legYaw;
    const along = dx * Math.sin(legDir) + dz * Math.cos(legDir);
    // legs hang off the torso, so they counter its forward pitch to keep feet planted
    const e = this.aimEase;
    const pitch = this.sprinting ? 0.22 : 0.04 * (this.sw || 0) + 0.08 * e; // aimed: lean into the shot
    const drop = this.gait(['legUL', 'legLL', 'legUR', 'legLR'], along, sp, HUNTER_LEG, 0.62, 0.17, dt, pitch);
    const sw = this.sw;
    P.torso.pivot.position.y = P.torso.restPos.y - drop - 0.05 * e;
    P.torso.pivot.rotation.x = pitch;

    const aiming = this.aimHold > 0.1 || ((this.sinceShot < 1.4 || this.game.mouseDown) && !(this.sprinting && this.sinceShot > 0.4));
    this.aimBlend += ((aiming ? 1 : 0) - this.aimBlend) * (1 - Math.exp(-dt * 12));
    const b = this.aimBlend;
    const melee = this.weaponId !== 'bow';
    const armSwing = Math.sin(this.phase) * sw * (this.sprinting ? 1.4 : 0.7);
    const idle = this.holstered; // hands empty (bow is in the machine)
    const torsoYaw = idle ? 0 : melee ? this.meleePose(armSwing) : -0.25 * b - 0.2 * e;
    P.torso.pivot.rotation.y = torsoYaw;
    // turn the hips (leg joints + swing plane) toward travel so strafing legs don't cross
    const hy = this.legYaw - torsoYaw;
    for (const n of ['legUL', 'legUR']) {
      const r = P[n].restPos;
      P[n].pivot.position.set(r.x * Math.cos(hy), r.y, -r.x * Math.sin(hy));
      P[n].pivot.rotation.y = hy;
    }

    if (this.gesture) return this.gesturePose();
    if (idle && this.carrying) {
      // both arms out in front, under the load
      P.armUL.pivot.rotation.set(-1.0, 0, 0.3);
      P.armUR.pivot.rotation.set(-1.0, 0, -0.3);
      P.armLL.pivot.rotation.set(-0.6, 0, 0);
      P.armLR.pivot.rotation.set(-0.6, 0, 0);
      return;
    }
    if (idle) {
      P.armUL.pivot.rotation.set(-0.1 + armSwing * 0.5, 0, 0.12);
      P.armUR.pivot.rotation.set(-0.1 - armSwing * 0.5, 0, -0.12);
      P.armLL.pivot.rotation.set(-0.25, 0, 0);
      P.armLR.pivot.rotation.set(-0.25, 0, 0);
      return;
    }
    // bow held at a ready half-draw once an arrow is nocked; string snaps forward on release
    const ready = this.cool <= 0 && this.game.ammo > 0;
    if (melee) return;
    // hip: loose half-draw; aimed: drawn to the cheek
    this.drawVis += ((ready ? 0.5 + 0.5 * e : 0) - this.drawVis) * (1 - Math.exp(-dt * (ready ? 10 : 30)));
    const d = this.drawVis;
    const up = this.switchT / SWITCH_T; // bow comes up from the hip while switching
    // from the hip the bow sits low and canted; aiming brings it up to eye line
    const low = (1 - e) * b;
    P.armUL.pivot.rotation.set(-0.3 + armSwing * 0.5 * (1 - b) + (-Math.PI / 2 + 0.35) * b + 0.32 * low + up * 0.9, -0.2 * b, 0.12 * (1 - b) + 0.3 * low);
    P.armLL.pivot.rotation.set(-0.5 * (1 - b), 0, 0);
    P.armUR.pivot.rotation.set(-0.15 - armSwing * 0.5 * (1 - b) + (-Math.PI / 2 + 0.25) * b, 0.45 * b, -0.12 * (1 - b));
    P.armLR.pivot.rotation.set(-0.4 * (1 - b) - (this.sprinting ? 0.9 : 0), 0, (0.4 + 2.3 * d) * b);
    // reloading: draw hand reaches over the shoulder to the quiver and back
    const reach = this.cool > 0 ? Math.sin(Math.PI * this.reload) : 0;
    if (reach > 0) {
      const r = P.armUR.pivot.rotation, f = P.armLR.pivot.rotation;
      r.set(r.x + (-2.75 - r.x) * reach, r.y + (0.35 - r.y) * reach, r.z);
      f.set(f.x + (-1.1 - f.x) * reach, f.y, f.z * (1 - reach));
    }
    this.bow.setDraw(d, false, ready, dt);
  }
}

// ======================================================================= zombie
// hp is a multiplier on the wave's base health
export const VARIANTS = {
  walker: { speed: [0.85, 1.35], hp: 1, dmg: 10, scale: [0.9, 1.05], lean: 0.2, arms: -1.35 },
  jogger: { speed: [2.0, 2.6], hp: 1, dmg: 12, scale: [0.92, 1.05], lean: 0.32, arms: -1.1 },
  runner: { speed: [3.8, 4.6], hp: 0.8, dmg: 12, scale: [0.88, 1.0], lean: 0.5, arms: null },
  brute: { speed: [1.2, 1.6], hp: 3, dmg: 25, scale: [1.3, 1.36], lean: 0.25, arms: -1.2 },
  hulk: { speed: [1.6, 2.0], hp: 7, dmg: 40, scale: [1.62, 1.7], lean: 0.3, arms: -0.9 },
};
const ZOMBIE_LEG = 0.93;

export class Zombie extends Actor {
  constructor(game, x, z, rise = false, variant = 'walker', baseHp = 100) {
    const V = VARIANTS[variant];
    const scale = rand(...V.scale);
    super(game, ZOMBIE, { scale, colors: zombieColors(), radius: 0.36, layer: 1 });
    this.kind = 'zombie';
    this.variant = variant;
    this.V = V;
    this.hp = this.maxHp = baseHp * V.hp;
    this.speed = rand(...V.speed);
    this.dmg = V.dmg;
    this.lost = 0;
    this.stepX = this.stepZ = 0;
    this.pos.set(x, 0, z);
    this.attackT = 0.6;
    this.swing = 0;
    this.stagger = 0;
    this.groanT = rand(1, 7);
    this.seed = Math.random() * 10;
    this.rise = rise ? RISE : 0;
    if (rise) {
      this.pos.y = -1.9 * this.scale;
      this.facing = Math.atan2(game.player.pos.x - x, game.player.pos.z - z);
      sfx.rise(distVol(Math.hypot(game.player.pos.x - x, game.player.pos.z - z), 35));
    }
  }

  updateRise(dt) {
    const g = this.game;
    this.rise = Math.max(0, this.rise - dt);
    this.stepX = this.stepZ = 0;
    const k = 1 - this.rise / RISE;
    this.pos.y = -1.9 * this.scale * (1 - k) * (1 - k);
    if (Math.random() < dt * 40 * (1 - k * 0.6)) {
      const a = Math.random() * 6.28, r = rand(0.2, 0.7);
      g.fx.spawn(this.pos.x + Math.cos(a) * r, 0.05, this.pos.z + Math.sin(a) * r, Math.cos(a) * rand(0.5, 2), rand(1.5, 4), Math.sin(a) * rand(0.5, 2), rand(0.06, 0.14), rand(0.5, 0.9), g.fx.dirt(), 12, 1);
    }
    if (Math.random() < dt * 3) g.gore.decal(this.pos.x + rand(-0.5, 0.5), this.pos.z + rand(-0.5, 0.5), rand(0.3, 0.5), Math.random() * 6, 1, 'dirt');
    this.root.rotation.y = this.facing;
    this.animate(dt);
    // clawing up: arms thrust skyward, torso hunched
    const P = this.P, claw = Math.sin(this.t * 9 + this.seed) * 0.35;
    P.armUL.pivot.rotation.set(-2.7 + claw, 0, 0.3);
    P.armUR.pivot.rotation.set(-2.7 - claw, 0, -0.3);
    P.torso.pivot.rotation.x = 0.5 * (1 - k);
  }

  update(dt) {
    const g = this.game, pl = g.player;
    this.t += dt;
    if (this.rise > 0) return this.updateRise(dt);
    if (this.frozen > 0) return; // frozen solid: a statue until it thaws (Effects counts it down)
    if (this.kneelT > 0) return this.updateKneel(dt);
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
      // close up, a wall between us means go round by the door, and no swiping through it
      this.los = pl.alive && dist < 4 && !g.world.wallBetween(this.pos.x, this.pos.z, pl.pos.x, pl.pos.z);
      if (dist > 2.2 || !this.los) {
        // flow field around walls/gates, local probe around props and trunks
        let dx = tx, dz = tz;
        if (pl.alive && (dist > 3 || !this.los) && g.nav.dirTo(this.pos.x, this.pos.z, _nav)) (dx = _nav.x), (dz = _nav.z);
        g.world.steer(this.pos, dx, dz, this.radius, 1.4, this.steerDir);
      } else (this.steerDir.x = tx), (this.steerDir.z = tz);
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
    const cold = this.chill > 0 ? 0.45 : 1; // Rime: chilled zombies wade
    const sp = this.speed * cold * (this.stagger > 0 ? 0.1 : 1) * (dist < reach * 0.85 ? 0 : 1);
    this.moveToward(dx, dz, sp, 6, dt);
    const fx = dist > 4 ? this.steerDir.x : tx, fz = dist > 4 ? this.steerDir.z : tz;
    this.facing = angleLerp(this.facing, Math.atan2(fx, fz), 1 - Math.exp(-dt * 6));
    this.root.rotation.y = this.facing;

    this.swing = Math.max(0, this.swing - dt);
    if (pl.alive && dist < reach + 0.25 && this.stagger <= 0 && this.los && !(this.frozen > 0)) {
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

  /** Down on its knees for `dur` seconds, facing (fx, fz): no moving, no swiping. */
  kneel(dur, fx, fz) {
    this.kneelT = this.kneelDur = dur;
    this.kneelFace = Math.atan2(fx - this.pos.x, fz - this.pos.z);
    this.vel.set(0, 0, 0);
  }

  updateKneel(dt) {
    this.kneelT -= dt;
    this.facing = angleLerp(this.facing, this.kneelFace, 1 - Math.exp(-dt * 6));
    this.root.rotation.y = this.facing;
    const k = Math.max(0, Math.min(1, (this.kneelDur - this.kneelT) / 0.45, this.kneelT / 0.5));
    const P = this.P;
    P.torso.pivot.position.y = P.torso.restPos.y - 0.42 * k;
    P.torso.pivot.rotation.set(0.55 * k, 0, 0);
    P.legUL.pivot.rotation.set(-1.5 * k, 0, 0);
    P.legLL.pivot.rotation.set(1.5 * k, 0, 0);
    P.legUR.pivot.rotation.set(-0.15 * k, 0, 0);
    P.legLR.pivot.rotation.set(1.6 * k, 0, 0);
    P.armUL.pivot.rotation.set(-0.2 * k, 0, 0.1);
    P.armUR.pivot.rotation.set(-0.2 * k, 0, -0.1);
    P.head.pivot.rotation.set(0.45 * k, 0, 0);
  }

  onHurt(dir, power) {
    this.stagger = 0.25 + 0.45 * power;
    this.vel.addScaledVector(dir, 2 + 5 * power);
  }

  animate(dt) {
    const P = this.P, V = this.V;
    const runner = this.variant === 'runner';
    const dx = this.stepX || 0, dz = this.stepZ || 0;
    const sp = dt > 0 ? Math.hypot(dx, dz) / dt : 0;
    const along = dx * Math.sin(this.facing) + dz * Math.cos(this.facing);
    const L = ZOMBIE_LEG * this.scale;
    const lean = V.lean - this.stagger * 0.9;
    const drop = this.gait(['legUL', 'legLL', 'legUR', 'legLR'], along, sp, L, runner ? 0.85 : 0.6, (runner ? 0.15 : 0.2) / this.scale, dt, lean);
    const sw = this.sw;
    P.torso.pivot.rotation.x = lean;
    // heavy side-to-side lurch on the planted leg
    const roll = Math.sin(this.phase) * (0.05 + sw * 0.18) + Math.sin(this.t * 0.6 + this.seed) * 0.04;
    P.torso.pivot.rotation.z = roll;
    P.legUL.pivot.rotation.z = P.legUR.pivot.rotation.z = -roll; // lurch the body, not the planted feet
    P.torso.pivot.position.y = P.torso.restPos.y - drop;
    P.head.pivot.rotation.set(-0.15 + Math.sin(this.t * 0.9 + this.seed) * 0.15, Math.sin(this.t * 0.7) * 0.2, Math.sin(this.t * 1.3 + this.seed) * 0.3);
    const atk = this.swing > 0 ? Math.sin((1 - this.swing / 0.35) * Math.PI) : 0;
    const armBase = V.arms ?? -0.6;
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

