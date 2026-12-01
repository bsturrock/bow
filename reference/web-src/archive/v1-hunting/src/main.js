import * as THREE from 'three';
import * as CANNON from 'cannon-es';
import { stepPhysics } from './physics.js';
import { World, WORLD_HALF, occlusion } from './world.js';
import { Gore } from './gore.js';
import { Arrows } from './arrows.js';
import { Player, Zombie, Deer } from './entities.js';
import { sfx, initAudio, distVol } from './audio.js';
import { rand } from './util.js';

const CAM_OFFSET = new THREE.Vector3(0, 27, 18);
const MAX_CORPSES = 36;
const AIM_HEIGHT = 1.15;

const _v = new THREE.Vector3();
const _v2 = new THREE.Vector3();
const _plane = new THREE.Plane(new THREE.Vector3(0, 1, 0), -AIM_HEIGHT);

class Game {
  constructor() {
    const r = (this.renderer = new THREE.WebGLRenderer({ antialias: true, powerPreference: 'high-performance' }));
    r.setPixelRatio(Math.min(devicePixelRatio, 2));
    r.setSize(innerWidth, innerHeight);
    r.shadowMap.enabled = true;
    r.shadowMap.type = THREE.PCFShadowMap;
    document.getElementById('app').appendChild(r.domElement);

    const scene = (this.scene = new THREE.Scene());
    const fog = new THREE.Color('#2b3a2a');
    scene.background = fog;
    scene.fog = new THREE.FogExp2(fog, 0.0135);
    this.camera = new THREE.PerspectiveCamera(32, innerWidth / innerHeight, 1, 260);

    const hemi = new THREE.HemisphereLight('#c9dcb0', '#2b3320', 1.6);
    hemi.layers.enableAll();
    scene.add(hemi);
    const sun = (this.sun = new THREE.DirectionalLight('#ffe8c0', 2.6));
    sun.castShadow = true;
    sun.layers.enableAll();
    sun.shadow.mapSize.set(2048, 2048);
    const sc = sun.shadow.camera;
    sc.left = sc.bottom = -34;
    sc.right = sc.top = 34;
    sc.near = 1;
    sc.far = 140;
    sun.shadow.bias = -0.0006;
    sun.shadow.normalBias = 0.03;
    scene.add(sun, sun.target);

    const sil = (color, opacity) => new THREE.MeshBasicMaterial({ color, transparent: true, opacity, depthFunc: THREE.GreaterDepth, depthWrite: false, fog: false });
    this.silMats = [[1, sil('#ff2a12', 0.5)], [2, sil('#ffc46b', 0.45)]];

    this.world = new World(scene);
    this.gore = new Gore(scene);
    this.arrows = new Arrows(this);
    this.zombies = [];
    this.deer = [];
    this.corpses = [];
    this.player = new Player(this);

    this.keys = {};
    this.mouse = new THREE.Vector2(innerWidth / 2, innerHeight / 2 - 80);
    this.ndc = new THREE.Vector2();
    this.mouseDown = false;
    this.aimPoint = new THREE.Vector3(0, AIM_HEIGHT, 6);
    this.aimPart = null;
    this.raycaster = new THREE.Raycaster();
    this.stats = { zombies: 0, deer: 0, heads: 0, limbs: 0, pinned: 0, shots: 0 };
    this.time = 0;
    this.timeScale = 1;
    this.slowT = 0;
    this.shakeAmt = 0;
    this.spawnT = 3;
    this.running = false;
    this.camTarget = new THREE.Vector3();
    this.lastT = performance.now();
    this.hud = {
      hp: document.getElementById('hp'),
      score: document.getElementById('score'),
      cross: document.getElementById('cross'),
      ring: document.getElementById('ring'),
      dot: document.getElementById('dot'),
      flash: document.getElementById('flash'),
      pops: document.getElementById('pops'),
    };
    this.lastScore = '';

    this.bindInput();
    for (let i = 0; i < 9; i++) this.spawnDeer(rand(16, 70));
    for (let i = 0; i < 3; i++) this.spawnZombie();
    this.camTarget.copy(this.player.pos);
    this.frame = this.frame.bind(this);
    requestAnimationFrame(this.frame);
  }

  // ---------------------------------------------------------------- input
  bindInput() {
    addEventListener('resize', () => {
      this.camera.aspect = innerWidth / innerHeight;
      this.camera.updateProjectionMatrix();
      this.renderer.setSize(innerWidth, innerHeight);
    });
    addEventListener('keydown', (e) => {
      this.keys[e.code] = true;
      if (e.code === 'KeyR' && !this.player.alive) location.reload();
    });
    addEventListener('keyup', (e) => (this.keys[e.code] = false));
    addEventListener('blur', () => {
      this.keys = {};
      this.mouseDown = false;
    });
    addEventListener('pointermove', (e) => this.mouse.set(e.clientX, e.clientY));
    addEventListener('pointerdown', (e) => {
      if (e.button === 0 && this.running) this.mouseDown = true;
    });
    addEventListener('pointerup', (e) => {
      if (e.button === 0) this.mouseDown = false;
    });
    addEventListener('contextmenu', (e) => e.preventDefault());
    document.getElementById('start').addEventListener('click', () => {
      initAudio();
      document.getElementById('start').style.display = 'none';
      this.running = true;
      this.lastT = performance.now();
    });
  }

  // ---------------------------------------------------------------- spawning
  spawnZombie() {
    const p = this.player.pos;
    for (let i = 0; i < 25; i++) {
      const a = Math.random() * Math.PI * 2, d = rand(30, 44);
      const x = p.x + Math.sin(a) * d, z = p.z + Math.cos(a) * d;
      if (this.world.isClear(x, z, 0.7)) {
        this.zombies.push(new Zombie(this, x, z));
        return;
      }
    }
  }

  spawnDeer(dist) {
    const p = this.player.pos;
    for (let i = 0; i < 25; i++) {
      const a = Math.random() * Math.PI * 2, d = dist ?? rand(40, 80);
      const x = p.x + Math.sin(a) * d, z = p.z + Math.cos(a) * d;
      if (this.world.isClear(x, z, 0.9)) {
        this.deer.push(new Deer(this, x, z));
        return;
      }
    }
  }

  spawnTick(dt) {
    this.spawnT -= dt;
    const maxZ = Math.min(42, 4 + Math.floor(this.time / 9));
    if (this.spawnT <= 0 && this.zombies.length < maxZ) {
      this.spawnT = rand(0.5, 1.6);
      this.spawnZombie();
    }
    if (this.deer.length < 13 && Math.random() < dt * 0.4) this.spawnDeer();
    const p = this.player.pos;
    for (const list of [this.zombies, this.deer]) {
      for (let i = list.length - 1; i >= 0; i--) {
        const e = list[i];
        if (Math.abs(e.pos.x - p.x) > 95 || Math.abs(e.pos.z - p.z) > 95) {
          e.root.removeFromParent();
          list.splice(i, 1);
        }
      }
    }
  }

  addCorpse(rd) {
    this.corpses.push(rd);
    const live = this.corpses.filter((c) => !c.sinking);
    if (live.length > MAX_CORPSES) live[0].startSink();
  }

  // ---------------------------------------------------------------- hit queries
  hitCandidates(p0, p1, len) {
    const out = [];
    const mx = (p0.x + p1.x) / 2, mz = (p0.z + p1.z) / 2;
    const r = len / 2 + 3;
    const r2 = r * r;
    for (const list of [this.zombies, this.deer]) {
      for (const e of list) {
        const dx = e.pos.x - mx, dz = e.pos.z - mz;
        if (dx * dx + dz * dz < r2) e.hitMeshes(out);
      }
    }
    for (const c of this.corpses) {
      if (c.sinking || c.removed) continue;
      for (const p of c.parts) {
        if (p.destroyed) continue;
        const b = p.body.position;
        const dx = b.x - mx, dz = b.z - mz;
        if (dx * dx + dz * dz < r2) out.push(p.mesh);
      }
    }
    return out;
  }

  allTargets() {
    const out = [];
    for (const e of this.zombies) e.hitMeshes(out);
    for (const e of this.deer) e.hitMeshes(out);
    for (const c of this.corpses) if (!c.sinking) for (const p of c.parts) if (!p.destroyed) out.push(p.mesh);
    return out;
  }

  updateAim() {
    const W = innerWidth, H = innerHeight;
    this.ndc.set((this.mouse.x / W) * 2 - 1, -(this.mouse.y / H) * 2 + 1);
    this.raycaster.setFromCamera(this.ndc, this.camera);
    const hits = this.raycaster.intersectObjects(this.allTargets(), false);
    this.aimPart = null;
    if (hits.length) {
      this.aimPoint.copy(hits[0].point);
      this.aimPart = hits[0].object.userData.part;
      return;
    }
    if (this.raycaster.ray.intersectPlane(_plane, _v)) this.aimPoint.copy(_v);
    // aim assist: snap to a nearby torso in screen space
    let best = 38 * 38;
    for (const list of [this.zombies, this.deer]) {
      for (const e of list) {
        const t = e.P.torso || e.P.body;
        t.mesh.getWorldPosition(_v2);
        _v.copy(_v2).project(this.camera);
        const sx = (_v.x * 0.5 + 0.5) * W, sy = (-_v.y * 0.5 + 0.5) * H;
        const d2 = (sx - this.mouse.x) ** 2 + (sy - this.mouse.y) ** 2;
        if (d2 < best) {
          best = d2;
          this.aimPoint.copy(_v2);
          this.aimPart = t;
        }
      }
    }
  }

  // ---------------------------------------------------------------- combat
  onArrowImpact(point, kind, power) {
    for (const d of this.deer) if (d.pos.distanceTo(point) < 10) d.flee(this.player.pos);
  }

  onArrowHitFlesh(arrow, part, point, dir, normal) {
    const power = arrow.power;
    const owner = part.owner;
    const kind = owner.kind;
    const vol = distVol(point.distanceTo(this.player.pos), 50);
    this.gore.burst(point, dir, Math.round(16 + 55 * power), 5 + 16 * power, kind);
    sfx.flesh(power, vol);
    this.shake(0.12 + 0.22 * power);

    if (owner.alive && !part.body) {
      const base = part.def.head ? 260 : part.def.vital ? 115 : 55;
      owner.hp -= base * (0.35 + 0.65 * power);
      if (owner.hp <= 0) return this.kill(owner, part, point, dir, power, arrow);
      owner.onHurt(dir, power, part);
      if (kind === 'zombie' && part.def.arm && power > 0.7 && Math.random() < 0.65) {
        this.severLive(owner, part, point, dir, power);
        this.gore.wound(part.mesh, point, normal, kind);
        return 'stick';
      }
      this.gore.wound(part.mesh, point, normal, kind);
      return 'stick';
    }

    // corpse / severed limb
    const rd = part.ragdoll;
    if (!rd || part.destroyed) return 'pass';
    rd.wake();
    const b = part.body;
    const J = (3 + 9 * power) * Math.min(3, b.mass);
    b.applyImpulse(new CANNON.Vec3(dir.x * J, dir.y * J + J * 0.25, dir.z * J), new CANNON.Vec3(point.x - b.position.x, point.y - b.position.y, point.z - b.position.z));
    if (part.def.head && power > 0.55) {
      this.explodePart(rd, part, dir, kind);
      return 'pass';
    }
    if (part.def.limb && part.constraint && power > 0.6 && Math.random() < 0.5) this.severRagdollPart(rd, part, dir, power, kind);
    this.gore.wound(part.mesh, point, normal, kind);
    return 'stick';
  }

  kill(owner, part, point, dir, power, arrow) {
    const kind = owner.kind;
    const list = kind === 'zombie' ? this.zombies : this.deer;
    const idx = list.indexOf(owner);
    if (idx >= 0) list.splice(idx, 1);
    if (kind === 'zombie') this.stats.zombies++;
    else this.stats.deer++;

    const rd = owner.die();
    // whole-body shove + launch: high-velocity arrow = big impact
    rd.addVelocity(dir.x * (1.5 + 5.5 * power), 0.8 + 2.6 * power, dir.z * (1.5 + 5.5 * power));
    const b = part.body;
    const J = (3 + 9 * power) * Math.min(3, b.mass);
    b.applyImpulse(new CANNON.Vec3(dir.x * J, dir.y * J, dir.z * J), new CANNON.Vec3(point.x - b.position.x, point.y - b.position.y, point.z - b.position.z));
    this.gore.gibs(point, dir, Math.round(2 + 5 * power), 4 + 8 * power, kind);
    this.onArrowImpact(point, 'kill', power);
    for (const d of this.deer) if (d.pos.distanceTo(point) < 28) d.flee(point);

    let result = 'stick';
    let popped = false;
    if (part.def.head && power > 0.5) {
      this.explodePart(rd, part, dir, kind);
      this.stats.heads++;
      this.popup('HEADSHOT');
      this.slowmo(0.55);
      popped = true;
      result = 'pass';
    } else if (part.def.head) {
      this.stats.heads++;
      this.popup('HEADSHOT');
      popped = true;
    } else if (part.def.limb && power > 0.8 && Math.random() < 0.6) {
      this.severRagdollPart(rd, part, dir, power, kind);
      popped = true;
    }

    // pin to a tree behind the target
    if (result === 'stick' && power > 0.85) {
      const end = _v.copy(point).addScaledVector(dir, 3.6);
      const th = this.world.raySegment(point, end);
      if (th && th.collider.kind === 'tree') {
        this.world.ensureBodiesNear(th.point.x, th.point.z, 4);
        rd.pin(part, point.clone().addScaledVector(dir, 0.08), th.point);
        arrow.pinPoint = th.point.clone();
        this.gore.spurt(part.mesh, part.mesh.worldToLocal(point.clone()), new THREE.Vector3(0, -1, 0), 4, 25, 0.4, kind);
        this.stats.pinned++;
        this.popup('PINNED');
        if (!popped) this.slowmo(0.35);
        result = 'pinned';
      }
    }
    if (result === 'stick') this.gore.wound(part.mesh, point, part.mesh.worldToLocal(point.clone()).normalize(), kind);
    if (!popped && result === 'stick') this.popup(kind === 'deer' ? '+1 DEER' : 'KILL', true);
    if (power > 0.9 && Math.random() < 0.18 && !this.slowT) this.slowmo(0.3);
    return result;
  }

  explodePart(rd, part, dir, kind) {
    const pos = new THREE.Vector3().copy(part.body.position);
    const joint = rd.jointWorld(part);
    const parent = part.parent;
    this.gore.burst(pos, dir, 140, 11, kind);
    this.gore.burst(pos, _v.set(0, 1, 0), 40, 5, kind);
    this.gore.gibs(pos, dir, 16, 9, kind);
    for (let i = 0; i < 6; i++) this.gore.decal(pos.x + dir.x * rand(1, 4) + rand(-1, 1), pos.z + dir.z * rand(1, 4) + rand(-1, 1), rand(0.25, 0.6), Math.atan2(dir.x, dir.z), rand(1.5, 3), kind);
    if (joint && parent && !parent.destroyed) {
      parent.mesh.updateWorldMatrix(true, false);
      const lp = parent.mesh.worldToLocal(joint.clone());
      this.gore.spurt(parent.mesh, lp, lp.clone(), 4.5, 110, 1.3, kind);
    }
    rd.destroyPart(part);
    sfx.splat(1);
    this.shake(0.5);
  }

  severRagdollPart(rd, part, dir, power, kind) {
    const joint = rd.jointWorld(part);
    if (!joint || !rd.sever(part)) return;
    this.stumpFx(part, joint, dir, power, kind);
    const b = part.body;
    const J = (5 + 10 * power) * b.mass;
    b.applyImpulse(new CANNON.Vec3(dir.x * J, J * 0.4, dir.z * J), new CANNON.Vec3());
    this.stats.limbs++;
    this.popup('DISMEMBERED');
  }

  severLive(owner, part, point, dir, power) {
    owner.root.updateMatrixWorld(true);
    const joint = part.pivot.getWorldPosition(new THREE.Vector3());
    const rd = owner.severLive(part);
    rd.addVelocity(dir.x * (4 + 7 * power), 2 + 2 * power, dir.z * (4 + 7 * power));
    this.stumpFx(part, joint, dir, power, owner.kind);
    this.stats.limbs++;
    this.popup('ARM OFF');
  }

  stumpFx(part, joint, dir, power, kind) {
    const parent = part.parent;
    if (parent && !parent.destroyed) {
      parent.mesh.updateWorldMatrix(true, false);
      const lp = parent.mesh.worldToLocal(joint.clone());
      this.gore.spurt(parent.mesh, lp, lp.clone(), 3.5, 85, 1.1, kind);
    }
    part.mesh.updateWorldMatrix(true, false);
    const lp2 = part.mesh.worldToLocal(joint.clone());
    this.gore.spurt(part.mesh, lp2, lp2.clone(), 2, 45, 0.7, kind);
    this.gore.burst(joint, dir, 45, 7, kind);
    this.gore.gibs(joint, dir, 5, 6, kind);
    sfx.splat(0.8);
  }

  hurtPlayer(dmg, src) {
    const p = this.player;
    if (!p.alive) return;
    p.hp -= dmg;
    p.lastHurt = 0;
    const dir = _v.copy(p.pos).sub(src.pos).setY(0).normalize();
    p.vel.addScaledVector(dir, 5);
    this.gore.burst(_v2.copy(p.pos).setY(1.3), dir.clone(), 22, 4, 'player');
    sfx.hurt();
    this.shake(0.45);
    this.hud.flash.style.opacity = 1;
    clearTimeout(this.flashT);
    this.flashT = setTimeout(() => (this.hud.flash.style.opacity = 0), 140);
    if (p.hp <= 0) {
      p.hp = 0;
      const rd = p.die();
      rd.addVelocity(dir.x * 6, 3, dir.z * 6);
      this.gore.burst(_v2.copy(p.pos).setY(1.2), dir.clone(), 90, 7, 'player');
      this.deadRd = rd;
      this.slowmo(1.2);
      this.mouseDown = false;
      setTimeout(() => {
        document.getElementById('deadstats').textContent =
          `${this.stats.zombies} zombies · ${this.stats.deer} deer · ${this.stats.heads} headshots · ${this.stats.limbs} limbs · ${this.stats.pinned} pinned · survived ${Math.floor(this.time)}s`;
        document.getElementById('dead').style.display = 'flex';
      }, 1600);
    }
  }

  // ---------------------------------------------------------------- juice
  shake(a) {
    this.shakeAmt = Math.min(1.2, this.shakeAmt + a);
  }

  slowmo(t) {
    this.slowT = Math.max(this.slowT, t);
  }

  popup(text, small = false) {
    const el = document.createElement('div');
    el.className = 'pop' + (small ? ' small' : '');
    el.textContent = text;
    this.hud.pops.appendChild(el);
    while (this.hud.pops.children.length > 3) this.hud.pops.firstChild.remove();
    setTimeout(() => el.remove(), 1300);
  }

  // ---------------------------------------------------------------- loop
  updateCamera(dt) {
    const p = this.player;
    let focus = p.pos;
    if (!p.alive && this.deadRd && this.deadRd.main.body) focus = _v2.copy(this.deadRd.main.body.position).setY(0);
    const lx = this.aimPoint.x - focus.x, lz = this.aimPoint.z - focus.z;
    const ll = Math.hypot(lx, lz);
    const lead = Math.min(ll, 12) * 0.22 / (ll || 1);
    _v.set(focus.x + lx * lead, 0, focus.z + lz * lead);
    this.camTarget.lerp(_v, 1 - Math.exp(-dt * 6));
    const s = this.shakeAmt * this.shakeAmt * 0.6;
    this.camera.position.copy(this.camTarget).add(CAM_OFFSET);
    this.camera.position.x += (Math.random() - 0.5) * s;
    this.camera.position.y += (Math.random() - 0.5) * s;
    this.camera.position.z += (Math.random() - 0.5) * s;
    this.camera.lookAt(this.camTarget.x, 0.6, this.camTarget.z);
    this.camera.updateMatrixWorld();
    this.shakeAmt = Math.max(0, this.shakeAmt - dt * 2.2);

    this.sun.position.set(this.camTarget.x + 22, 42, this.camTarget.z + 10);
    this.sun.target.position.set(this.camTarget.x, 0, this.camTarget.z);

    // canopy cut-out around hunter
    _v.copy(focus).setY(1.1).applyMatrix4(this.camera.matrixWorldInverse);
    occlusion.uPlayerDepth.value = -_v.z;
    _v.copy(focus).setY(1.1).project(this.camera);
    const pr = this.renderer.getPixelRatio();
    occlusion.uPlayerScreen.value.set((_v.x * 0.5 + 0.5) * innerWidth * pr, (_v.y * 0.5 + 0.5) * innerHeight * pr);
    occlusion.uFadeRadius.value = innerHeight * pr * 0.24;
    // second cut-out where the hunter is aiming, so kills stay visible
    _v.copy(this.aimPoint).applyMatrix4(this.camera.matrixWorldInverse);
    occlusion.uAimDepth.value = -_v.z;
    _v.copy(this.aimPoint).project(this.camera);
    occlusion.uAimScreen.value.set((_v.x * 0.5 + 0.5) * innerWidth * pr, (_v.y * 0.5 + 0.5) * innerHeight * pr);
    occlusion.uAimRadius.value = innerHeight * pr * 0.15;
  }

  updateHud() {
    const p = this.player;
    this.hud.hp.style.width = `${Math.max(0, (p.hp / p.maxHp) * 100)}%`;
    const s = this.stats;
    const html = `ZOMBIES <b>${s.zombies}</b><br>DEER <b>${s.deer}</b><br>HEADSHOTS <b>${s.heads}</b><br>LIMBS <b>${s.limbs}</b> · PINNED <b>${s.pinned}</b><br><span style="opacity:.6">HORDE ${this.zombies.length}</span>`;
    if (html !== this.lastScore) this.hud.score.innerHTML = this.lastScore = html;
    const c = this.hud.cross;
    c.style.transform = `translate(${this.mouse.x}px, ${this.mouse.y}px)`;
    // ring: grey refill while reloading, then fills with draw strength
    const reloading = p.cool > 0;
    const fill = reloading ? p.reload : p.drawing ? p.draw : 0;
    this.hud.ring.setAttribute('stroke-dashoffset', (106.8 * (1 - fill)).toFixed(1));
    const col = reloading ? '#7d7d7d' : this.aimPart ? '#ff3b2a' : fill >= 1 ? '#ffcf7a' : '#ffffff';
    this.hud.ring.setAttribute('stroke', col);
    this.hud.dot.setAttribute('fill', col);
    this.hud.cross.style.opacity = reloading ? 0.6 : 1;
  }

  frame() {
    requestAnimationFrame(this.frame);
    const now = performance.now();
    const raw = Math.min((now - this.lastT) / 1000, 0.05);
    this.lastT = now;
    if (this.slowT > 0) {
      this.slowT = Math.max(0, this.slowT - raw);
      this.timeScale = 0.2;
    } else this.timeScale = Math.min(1, this.timeScale + raw * 3);
    const dt = raw * this.timeScale;

    if (this.running) {
      this.time += dt;
      this.updateAim();
      if (this.player.alive) this.player.update(dt);
      for (const z of this.zombies) z.update(dt);
      for (const d of this.deer) d.update(dt);
      this.arrows.update(dt);
      stepPhysics(dt);
      for (const c of this.corpses) c.update(dt);
      this.corpses = this.corpses.filter((c) => !c.removed);
      this.gore.update(dt);
      this.spawnTick(dt);
    } else {
      this.player.animate(0.016);
    }
    this.updateCamera(raw);
    this.updateHud();
    this.render();
  }

  // Normal pass, then x-ray silhouettes of live zombies/deer wherever foliage hides them,
  // then re-draw the creatures so their visible parts cover their own silhouette.
  render() {
    const r = this.renderer, s = this.scene, cam = this.camera;
    r.render(s, cam);
    const bg = s.background;
    s.background = null;
    r.autoClear = false;
    r.shadowMap.autoUpdate = false;
    for (const [layer, m] of this.silMats) {
      cam.layers.set(layer);
      s.overrideMaterial = m;
      r.render(s, cam);
    }
    s.overrideMaterial = null;
    cam.layers.set(1);
    cam.layers.enable(2);
    r.render(s, cam);
    cam.layers.set(0);
    r.autoClear = true;
    r.shadowMap.autoUpdate = true;
    s.background = bg;
  }
}

window.game = new Game();
