import * as THREE from 'three';
import { PAL } from './fx.js';
import { sfx, distVol } from './audio.js';
import { rand } from './util.js';
import { TEAL } from './maps/hm-faith.js';

// Hallowmere's three seals and the bell. State lives in `flags`; everything in the world (cage,
// sluice, wheel, wedges, roots, bone wall, clapper, bell) is driven from it, and each seal can be
// forced to its end state for debugging.

const C = (a) => a.map((c) => new THREE.Color(c));
const WATER = C(['#cfefff', '#ffffff', '#9fd8e8']);
const BLUE = C(['#9ff0ff', '#cffaff', '#6fe0ff']);
const BONE = C(['#cbbf9f', '#b5a98a', '#e0d6bc']);
const ORDERS = [
  'Chain the sluice. Hang its crank where the crows can watch.',
  'Drive iron into the wheel, and one spike above where no hand can reach.',
  'Take the tongue from the bell and wall it up with the bones. Mark the brother who keeps it.',
  'Let it sleep.',
];
// her, at the landing stone (first contact), and when the Reliquary wakes after that
const FIRST_WORDS = ['…you bring back what fell…', 'four I mended sleep under borrowed faces', 'let them know you, child of the shore'];
const HEART_WORDS = ['they pinned the heart of my vessel… it beats again'];
const TEALS = C([TEAL, '#bffff6', '#ffffff']);
const _v = new THREE.Vector3();

export function hallowmereQuest(game) {
  return new Quest(game);
}

class Quest {
  constructor(game) {
    this.game = game;
    this.hm = game.map.hm;
    this.ix = game.interact;
    this.flags = { crank: 'hung', sluice: false, wedges: [true, true, true], roots: true, clapper: 'walled', awake: false };
    this.anims = [];
    this.t = 0;
    this.wheelSpeed = 0;
    this.strainT = 2;
    this.ringCool = 0;
    this.water = 0; // 0 trickle .. 1 full river below the weir
    this.sparkT = 0;
    this.lineT = -1; // a pulse travelling down the Brothers' line (seconds since it started)
    this.candleBlue = 0;
    this.setupSluice();
    this.setupWheel();
    this.setupClapper();
    this.setupBell();
    this.setupOrders();
    this.setupFaith();
  }

  get powered() {
    return this.flags.sluice && this.flags.wedges.every((w) => !w);
  }

  vol(x, z) {
    const p = this.game.player.pos;
    return distVol(Math.hypot(p.x - x, p.z - z), 70);
  }

  anim(dur, fn, done) {
    this.anims.push({ t: 0, dur, fn, done });
  }

  // ================================================================ seal 1: the sluice
  setupSluice() {
    const g = this.hm.gibbet, sl = this.hm.sluice;
    this.chainTarget = this.ix.addShootable({ x: g.x, y: g.chainY, z: g.z, r: 0.32, over: true, hit: () => (this.dropCage(), 'stop') });
    this.crankSpot = this.ix.addSpot({
      x: g.x + 0.8,
      z: g.z + 0.6,
      r: 1.6,
      label: () => (this.flags.crank === 'free' ? 'take the <b>crank</b>' : null),
      use: () => this.takeCrank(),
    });
    this.socketSpot = this.ix.addSpot({
      x: sl.stand.x,
      z: sl.stand.z,
      r: 1.5,
      label: () => (this.flags.crank === 'belt' ? 'fit the <b>crank</b>' : this.flags.crank === 'fitted' && !this.flags.sluice ? 'crank the <b>sluice</b>' : null),
      hold: () => (this.flags.crank === 'fitted' ? 4 : 0),
      onHold: (game, k) => {
        sl.crank.rotation.x = k * Math.PI * 10;
        sl.board.position.y = sl.y0 + (sl.y1 - sl.y0) * k * 0.25;
        if (Math.random() < 0.12) sfx.crankTick();
      },
      use: () => (this.flags.crank === 'belt' ? this.fitCrank() : this.openSluice()),
    });
  }

  dropCage(instant = false) {
    if (this.flags.crank !== 'hung') return;
    const g = this.hm.gibbet;
    this.flags.crank = 'free';
    this.ix.removeShootable(this.chainTarget);
    g.chain.visible = false;
    const cage = g.cage, y0 = cage.position.y;
    const land = () => {
      cage.position.y = 0.38;
      cage.rotation.set(0, 0.4, 1.35);
      // the crank spills out onto the cobbles, still glinting
      cage.remove(g.crank, g.glint);
      g.crank.position.set(g.x + 0.8, 0.06, g.z + 0.6);
      g.crank.rotation.set(Math.PI / 2, 0, 0.7);
      g.glint.position.set(g.x + 0.8, 0.4, g.z + 0.6);
      this.game.scene.add(g.crank, g.glint);
      this.game.world.circle(g.x, g.z, 0.55, 0.8, 'prop');
      if (instant) return;
      sfx.crash();
      sfx.clang(0.8);
      this.game.shake(0.35);
      this.game.fx.burst(_v.set(g.x, 0.3, g.z), 40, { colors: PAL.dirt, speed: 5, up: 2, size: [0.08, 0.2], life: [0.5, 1.1], grav: 8, drag: 2 });
      this.game.fx.burst(_v, 14, { colors: BONE, speed: 4, up: 3, size: [0.05, 0.1], life: [0.6, 1.2], grav: 12 });
    };
    if (instant) return land();
    sfx.chainSnap(this.vol(g.x, g.z));
    this.game.fx.burst(_v.set(g.x, g.chainY, g.z), 16, { colors: PAL.spark, speed: 5, up: 2, size: [0.03, 0.06], life: [0.3, 0.6], grav: 10 });
    this.anim(Math.sqrt((2 * y0) / 18), (k, t) => (cage.position.y = Math.max(0, y0 - 9 * t * t)), land);
  }

  takeCrank() {
    const g = this.hm.gibbet;
    this.flags.crank = 'belt';
    this.game.inventory.add('crank');
    g.crank.removeFromParent();
    g.glint.removeFromParent();
    sfx.pickup();
  }

  fitCrank() {
    this.flags.crank = 'fitted';
    this.game.inventory.remove('crank');
    this.hm.sluice.crank.visible = true;
    sfx.lever();
  }

  openSluice(instant = false) {
    if (this.flags.sluice) return;
    const sl = this.hm.sluice;
    this.flags.sluice = true;
    this.flags.crank = 'fitted';
    this.game.inventory.remove('crank');
    sl.crank.visible = true;
    for (const c of sl.chains) c.visible = false;
    const y = sl.board.position.y;
    this.anim(instant ? 0.01 : 1.4, (k) => (sl.board.position.y = y + (sl.y1 - y) * (1 - (1 - k) ** 3)));
    if (!instant) {
      sfx.chainSnap(this.vol(sl.gap.x, sl.gap.z));
      sfx.waterRoar(Math.max(0.35, this.vol(sl.gap.x, sl.gap.z)));
      this.game.fx.burst(_v.set(-56, 1.2, sl.gap.z + 0.8), 30, { colors: PAL.spark, speed: 6, up: 3, size: [0.03, 0.06], life: [0.3, 0.7], grav: 12 });
      this.game.shake(0.3);
    }
    this.checkPower();
  }

  // ================================================================ seal 2: the wheel
  setupWheel() {
    const W = this.hm.wedges;
    this.wedgeSpots = W.map((wd, i) =>
      wd.high
        ? null
        : this.ix.addSpot({
            x: wd.stand.x,
            z: wd.stand.z,
            r: 1.4,
            label: () => (this.flags.wedges[i] ? 'hammer out the <b>wedge</b>' : null),
            hold: () => 2,
            onHold: (game, k) => {
              wd.mesh.position.copy(wd.home).add(_v.set(rand(-1, 1), rand(-1, 1), rand(-1, 1)).multiplyScalar(0.02 + 0.03 * k));
              if (Math.random() < 0.08) sfx.clang(0.35);
            },
            use: () => this.knockWedge(i),
          })
    );
    const hi = W.findIndex((w) => w.high);
    const h = W[hi].home;
    this.highWedge = this.ix.addShootable({ x: h.x, y: h.y, z: h.z, r: 0.3, over: true, hit: () => (this.knockWedge(hi), 'stop') });
  }

  knockWedge(i, instant = false) {
    if (!this.flags.wedges[i]) return;
    this.flags.wedges[i] = false;
    const wd = this.hm.wedges[i];
    if (wd.high) this.ix.removeShootable(this.highWedge);
    const m = wd.mesh;
    if (instant) m.visible = false;
    else {
      sfx.clang(Math.max(0.4, this.vol(m.position.x, m.position.z)));
      this.game.fx.burst(m.position, 18, { colors: PAL.spark, speed: 5, up: 2, size: [0.03, 0.06], life: [0.25, 0.6], grav: 12 });
      const v = new THREE.Vector3(rand(-2, 2), 3.5, rand(-2, 2)), p0 = m.position.clone();
      this.anim(0.9, (k, t) => {
        m.position.set(p0.x + v.x * t, Math.max(0.08, p0.y + v.y * t - 6 * t * t), p0.z + v.z * t);
        m.rotation.x += 0.4;
        m.rotation.z += 0.3;
      });
    }
    this.checkPower();
  }

  checkPower() {
    if (!this.powered || this.poweredOn) return;
    this.poweredOn = true;
    const sl = this.hm.sluice;
    sfx.wheelStart(Math.max(0.4, this.vol(-50, 6)));
    this.lineT = 0; // the line crackles all the way to the church
    for (const c of this.hm.coils) c.mesh.material.emissive?.set('#7ff6ff');
    void sl;
  }

  // ================================================================ seal 3: the clapper
  setupClapper() {
    const hm = this.hm, r = hm.roots, bw = hm.boneWall, cl = hm.clapper;
    // arrows thunk into the roots' own collider; only the blade gets through
    this.rootsTarget = this.ix.addShootable({ x: r.x, y: 1.15, z: r.z, r: 1.0, arrows: false, melee: true, hit: () => (this.chopRoots(), 'stop') });
    const sk = bw.skull;
    this.skullTarget = this.ix.addShootable({ x: sk.x, y: sk.y, z: sk.z, r: 0.24, melee: true, hit: () => (this.collapseWall(), 'stop') });
    this.clapperSpot = this.ix.addSpot({
      x: cl.x,
      z: cl.z,
      r: 1.5,
      label: () => (this.flags.clapper === 'free' && !this.ix.carry ? 'lift the <b>clapper</b>' : null),
      use: () => this.liftClapper(),
    });
  }

  chopRoots(n = 1) {
    if (!this.flags.roots) return;
    const r = this.hm.roots;
    r.hits += n;
    const p = _v.set(r.x, 1.2, r.z);
    sfx.chop();
    sfx.wood(0.9);
    this.game.fx.burst(p, 26, { colors: PAL.wood, speed: 5, up: 2, size: [0.05, 0.12], life: [0.4, 0.9], grav: 10, spread: 1.2 });
    this.game.shake(0.15);
    // cords drop away with each cut
    const kids = r.group.children;
    for (let k = 0; k < Math.ceil(kids.length / 3) && kids.length; k++) kids[(Math.random() * kids.length) | 0].removeFromParent();
    if (r.hits < 3) return;
    this.flags.roots = false;
    r.group.removeFromParent();
    this.ix.removeShootable(this.rootsTarget);
    this.game.world.removeCollider(r.collider);
    this.refundArrowsNear(r.x, r.z, 1.4, 1);
    this.game.fx.burst(p, 50, { colors: PAL.dirt, speed: 4, up: 2, size: [0.08, 0.2], life: [0.6, 1.3], grav: 6, drag: 2, spread: 1.4 });
    this.game.nav.rebuild();
  }

  collapseWall(instant = false) {
    if (this.flags.clapper !== 'walled') return;
    const bw = this.hm.boneWall, g = this.game;
    this.flags.clapper = 'free';
    this.ix.removeShootable(this.skullTarget);
    for (const c of bw.colliders) g.world.removeCollider(c);
    g.nav.rebuild();
    const o = new THREE.Object3D();
    const meshes = new Set(bw.items.map((it) => it.mesh));
    if (instant) {
      for (const m of meshes) m.visible = false;
      bw.skull.mesh.visible = bw.skull.cut.visible = false;
    } else {
      sfx.bones(this.vol(bw.skull.x, bw.skull.z));
      sfx.crash();
      g.shake(0.4);
      g.fx.burst(_v.set(bw.skull.x, 1.2, bw.skull.z), 60, { colors: PAL.smoke, speed: 3, up: 1.5, size: [0.2, 0.45], life: [0.8, 1.8], drag: 2, grow: 0.6, spread: 2 });
      // every skull and bone tumbles forward and settles on the floor
      const fall = bw.items.map((it) => ({ it, v: new THREE.Vector3(rand(-1.2, 1.2), rand(0, 2), rand(1, 3.2)), w: new THREE.Vector3(rand(-6, 6), rand(-6, 6), rand(-6, 6)), p: it.pos.clone(), r: it.rot.clone() }));
      const st = bw.skull, sp = st.mesh.position.clone();
      this.anim(1.1, (k, t) => {
        for (const f of fall) {
          const y = Math.max(0.1, f.p.y + f.v.y * t - 7 * t * t);
          o.position.set(f.p.x + f.v.x * t, y, f.p.z + f.v.z * t);
          o.rotation.set(f.r.x + f.w.x * t, f.r.y + f.w.y * t, f.r.z + f.w.z * t);
          o.updateMatrix();
          f.it.mesh.setMatrixAt(f.it.i, o.matrix);
        }
        for (const m of meshes) m.instanceMatrix.needsUpdate = true;
        st.mesh.position.set(sp.x + 0.4 * t, Math.max(0.12, sp.y - 6 * t * t), sp.z + 2 * t);
        st.mesh.rotation.x = t * 5;
        st.cut.visible = false;
      });
    }
    // the backing comes down too: the clapper lies beyond
    for (const m of bw.backing) m.visible = false;
  }

  liftClapper() {
    const cl = this.hm.clapper;
    this.flags.clapper = 'carried';
    this.ix.pick({ id: 'clapper', name: 'clapper', mesh: cl.mesh });
    sfx.clang(0.5);
  }

  // ================================================================ the bell
  setupBell() {
    const b = this.hm.bell;
    this.bellTarget = this.ix.addShootable({ x: b.x, y: b.y, z: b.z, r: 0.8, over: true, hit: () => (this.ring('arrow'), 'stop') });
    this.ix.addSpot({ x: b.ropeSpot.x, z: b.ropeSpot.z, r: 1.3, label: () => (this.ix.carry ? null : 'ring the <b>bell</b>'), use: () => this.ring('rope') });
    this.ix.addSpot({
      x: b.ladder.x,
      z: b.ladder.z,
      r: 1.6,
      label: () => (this.ix.carry?.id === 'clapper' ? 'hang the <b>clapper</b>' : null),
      use: () => this.hangClapper(),
    });
  }

  hangClapper() {
    if (this.ix.carry?.id === 'clapper') this.ix.consume();
    this.flags.clapper = 'hung';
    this.hm.bell.clapper.visible = true;
    sfx.clang(0.7);
  }

  /** Pull the rope or put an arrow into the bronze. */
  ring(src) {
    if (this.ringCool > 0) return;
    this.ringCool = 1.4;
    const b = this.hm.bell;
    b.swing = 1;
    if (this.flags.clapper !== 'hung') {
      sfx.bellKnock(Math.max(0.5, this.vol(b.x, b.z)));
      b.swing = 0.35;
      return;
    }
    sfx.bellToll(Math.max(0.55, this.vol(b.x, b.z)));
    this.game.map.hm.lakeFlare = Math.max(this.game.map.hm.lakeFlare || 0, 0.5);
    if (this.flags.awake) return;
    if (!this.powered) {
      // power's missing: the shrine's seams flicker, then nothing
      this.game.map.machine?.flicker?.();
      return;
    }
    this.wake(true);
  }

  wake(surge = true) {
    if (this.flags.awake) return;
    const g = this.game, hm = this.hm;
    this.flags.awake = true;
    hm.lakeFlare = 1.6;
    this.lineT = 0;
    g.map.machine?.wake?.();
    hm.windows.emissive?.set('#bff6ff');
    hm.windows.emissiveIntensity = 2.2;
    for (const f of hm.candles) {
      f.visible = true;
      f.material.color.set('#9ff0ff');
    }
    sfx.choir(4.5, 1);
    g.shake(0.6);
    g.popup('THE RELIQUARY STIRS');
    if (surge) g.surge(g.surgeSize());
    // she only speaks of it once she's spoken to you at all
    if (this.flags.met) this.anim(2.4, () => {}, () => g.voice.say(HEART_WORDS, { clarity: 0.6, each: 4 }));
  }

  // ================================================================ the Old Faith
  setupFaith() {
    const oak = this.hm.oak, st = this.hm.stone;
    this.flags.shard = oak ? 'oak' : null; // oak | falling | ground | pocket | placed
    this.flags.met = false;
    if (!oak) return;
    this.shardTarget = this.ix.addShootable({ x: oak.home.x, y: oak.home.y, z: oak.home.z, r: 0.42, over: true, hit: () => (this.dropShard(), 'stop') });
    // or knock it loose from below: the dead wood shudders, and a second blow brings it down
    this.oakHits = 0;
    this.trunkTarget = this.ix.addShootable({ x: oak.x, y: 1.15, z: oak.z, r: 0.75, melee: true, hit: (kind) => (this.shakeOak(), kind === 'arrow' ? 'stick' : 'stop') });
    this.stoneSpot = this.ix.addSpot({ x: st.front.x, z: st.front.z, r: 1.5, label: () => (this.flags.shard === 'pocket' ? 'place the <b>shard</b>' : null), use: () => this.placeShard() });
  }

  shakeOak() {
    if (this.flags.shard !== 'oak') return;
    const g = this.game, oak = this.hm.oak, m = oak.shard;
    sfx.wood(Math.max(0.5, this.vol(oak.x, oak.z)));
    if (++this.oakHits >= 2) return this.dropShard();
    // first blow: it rattles in the fork and sheds sparks
    sfx.clack(0.6);
    const r0 = m.rotation.z;
    this.anim(0.6, (k) => (m.rotation.z = r0 + Math.sin(k * 40) * 0.2 * (1 - k)));
    g.fx.burst(m.position, 14, { colors: TEALS, speed: 1.5, up: 0, size: [0.03, 0.05], life: [0.5, 1], grav: 4 });
    g.fx.burst(_v.set(oak.x, 4.2, oak.z), 12, { colors: PAL.dirt, speed: 2, up: 0.5, size: [0.03, 0.07], life: [0.6, 1.2], grav: 9 });
  }

  /** Shot out of the oak: it tumbles down and lies glowing in the grass. */
  dropShard(instant = false) {
    if (this.flags.shard !== 'oak') return;
    const g = this.game, oak = this.hm.oak, m = oak.shard;
    this.flags.shard = 'falling';
    this.ix.removeShootable(this.shardTarget);
    this.ix.removeShootable(this.trunkTarget);
    const p0 = m.position.clone();
    const land = new THREE.Vector3(p0.x + (p0.x - oak.x) * 0.5, 0.14, p0.z + (p0.z - oak.z) * 0.5 + 0.6);
    const rest = () => {
      this.flags.shard = 'ground';
      m.position.copy(land);
      m.rotation.set(Math.PI / 2 - 0.2, 0.5, 0.2);
      oak.glow.position.copy(land).setY(0.3);
      oak.glow.scale.setScalar(1.4);
      this.shardSpot = this.ix.addSpot({ x: land.x, z: land.z, r: 1.4, label: () => (this.flags.shard === 'ground' && !this.ix.carry ? 'take the <b>shard</b>' : null), use: () => this.takeShard() });
      if (instant) return;
      sfx.shatter(0.35 * Math.max(0.3, this.vol(land.x, land.z)));
      g.fx.burst(land, 18, { colors: TEALS, speed: 2.5, up: 2, size: [0.03, 0.06], life: [0.4, 0.9], grav: 6 });
    };
    if (instant) return rest();
    sfx.clack(0.8);
    g.fx.burst(p0, 22, { colors: TEALS, speed: 3, up: 1, size: [0.03, 0.07], life: [0.4, 0.9], grav: 8 });
    g.fx.burst(p0, 10, { colors: PAL.dirt, speed: 2, up: 1, size: [0.04, 0.09], life: [0.5, 1], grav: 10 });
    const T = Math.sqrt((2 * (p0.y - land.y)) / 14);
    this.anim(T, (k, t) => {
      m.position.set(p0.x + (land.x - p0.x) * k, p0.y - 7 * t * t, p0.z + (land.z - p0.z) * k);
      m.rotation.x += 0.25;
      m.rotation.z += 0.13;
      oak.glow.position.copy(m.position);
    }, rest);
  }

  takeShard() {
    if (this.flags.shard !== 'ground') return;
    const oak = this.hm.oak;
    this.flags.shard = 'pocket';
    oak.shard.removeFromParent();
    oak.glow.removeFromParent();
    if (this.shardSpot) this.ix.removeSpot(this.shardSpot);
    sfx.pickup();
    this.game.inventory.add('shard');
  }

  /** Given back at the landing stone: the lake answers, and so does she. */
  placeShard() {
    if (this.flags.shard !== 'pocket') return;
    const g = this.game, st = this.hm.stone, m = this.hm.oak.shard;
    this.flags.shard = 'placed';
    m.position.copy(st.socket);
    m.rotation.set(0, 0, 0.15);
    m.scale.setScalar(0.85);
    g.scene.add(m);
    st.glowMat.emissiveIntensity = 2.6;
    st.glow.scale.setScalar(2.2);
    g.inventory.remove('shard');
    this.firstContact();
  }

  firstContact() {
    const g = this.game, hm = this.hm, st = hm.stone, p = g.player;
    this.flags.met = true;
    if (!p.gesture && p.alive) {
      p.facing = Math.atan2(st.x - p.pos.x, st.z - p.pos.z);
      g.mouseDown = g.aimDown = false;
      p.gesture = { kind: 'kneel', t: 0, dur: 2.4 };
    }
    hm.lakeFlare = 2.4;
    g.shake(0.5);
    sfx.choir(6, 0.9);
    g.fx.flash(st.socket, TEAL, 40, 0.9);
    g.fx.burst(st.socket, 50, { colors: TEALS, speed: 4, up: 2, size: [0.03, 0.08], life: [0.6, 1.4], drag: 1.5 });
    // the dead nearby go down on their knees to her
    for (const z of g.zombies) if (z.alive && Math.hypot(z.pos.x - st.x, z.pos.z - st.z) < 15) z.kneel?.(3, st.x, st.z - 6);
    g.voice.say(FIRST_WORDS, { clarity: 0.45 });
    this.anim(1.8, () => {}, () => g.buffs.wakeShrines());
  }

  /** Debug: the shard straight into your pocket. */
  giveShard() {
    if (this.flags.shard === 'oak') this.dropShard(true);
    if (this.flags.shard === 'ground') this.takeShard();
  }

  // ================================================================ the orders
  setupOrders() {
    const o = this.hm.orders;
    if (!o) return;
    this.ix.addSpot({ x: o.x, z: o.z, r: 1.6, label: () => (this.note ? null : "read <b>the Abbot's last orders</b>"), use: () => this.showNote() });
  }

  showNote() {
    let el = document.getElementById('note');
    if (!el) {
      el = document.createElement('div');
      el.id = 'note';
      el.innerHTML = `<h3>THE ABBOT'S LAST ORDERS</h3><ol>${ORDERS.map((l) => `<li>${l}</li>`).join('')}</ol>`;
      document.body.appendChild(el);
    }
    el.style.opacity = 1;
    this.note = { el, x: this.hm.orders.x, z: this.hm.orders.z };
  }

  // ================================================================ debug
  /** Put one seal straight into its finished state. */
  setSeal(name) {
    if (name === 'sluice') {
      this.dropCage(true);
      if (this.flags.crank === 'free') this.takeCrank();
      this.openSluice();
    } else if (name === 'wheel') {
      for (let i = 0; i < 3; i++) this.knockWedge(i);
    } else if (name === 'clapper') {
      if (this.flags.roots) this.chopRoots(3);
      this.collapseWall(true);
      if (this.flags.clapper !== 'hung') {
        if (this.ix.carry?.id !== 'clapper') {
          const cl = this.hm.clapper;
          cl.mesh.removeFromParent();
          // a clapper left lying around somewhere has its own pick-up spot; clear those too
          for (const s of [...this.ix.spots]) if (s.label(this.game)?.includes('clapper') && s !== this.clapperSpot) this.ix.removeSpot(s);
        }
        this.hangClapper();
      }
    }
  }

  /** All three seals, then ring. */
  wakeNow(surge = true) {
    for (const s of ['sluice', 'wheel', 'clapper']) this.setSeal(s);
    this.ringCool = 0;
    this.wake(surge);
  }

  refundArrowsNear(x, z, r, h) {
    const a = this.game.arrows;
    for (let i = a.stuck.length - 1; i >= 0; i--) {
      const rec = a.stuck[i], m = rec.mesh;
      if (m.parent !== this.game.scene || Math.abs(m.position.x - x) > r + h || Math.abs(m.position.z - z) > r) continue;
      m.removeFromParent();
      a.stuck.splice(i, 1);
      if (rec.recoverable) this.game.addArrows(1);
    }
  }

  // ================================================================ per frame
  update(dt) {
    this.t += dt;
    this.ringCool = Math.max(0, this.ringCool - dt);
    for (let i = this.anims.length - 1; i >= 0; i--) {
      const a = this.anims[i];
      a.t += dt;
      const k = Math.min(1, a.t / a.dur);
      a.fn(k, Math.min(a.t, a.dur));
      if (k >= 1) {
        this.anims.splice(i, 1);
        a.done?.();
      }
    }
    const hm = this.hm, g = this.game, f = this.flags;
    // the bell swings and settles
    const b = hm.bell;
    if (b.swing > 0.001) {
      b.swing *= Math.exp(-dt * 0.9);
      b.group.rotation.x = Math.sin(this.t * 3.1) * 0.22 * b.swing;
    }
    // the river fills below the weir once the sluice is open
    if (f.sluice && this.water < 1) {
      this.water = Math.min(1, this.water + dt / 3);
      const m = hm.riverLow.material, full = hm.riverLow.userData.full;
      m.opacity = 0.3 + (full.opacity - 0.3) * this.water;
      m.emissiveIntensity = 0.08 + (full.emissiveIntensity - 0.08) * this.water;
      hm.riverLow.position.y = 0.04 * this.water;
    }
    if (f.sluice && Math.random() < dt * 40) {
      const sl = hm.sluice;
      g.fx.spawn(sl.gap.x + rand(-0.8, 0.8), 0.4, sl.gap.z + rand(-0.2, 0.2), rand(-0.6, 0.6), rand(1, 2.5), rand(-3.5, -1.5), rand(0.05, 0.12), rand(0.4, 0.8), WATER[(Math.random() * 3) | 0], 9, 1);
    }
    // the wheel: strains against the wedges, then turns
    const W = hm.wheel;
    if (this.poweredOn) {
      this.wheelSpeed = Math.min(0.9, this.wheelSpeed + dt * 0.3);
      if (Math.random() < dt * 0.8) sfx.grind(this.vol(W.x, W.z) * 0.8);
    } else if (f.sluice) {
      this.strainT -= dt;
      W.group.rotation.x = Math.sin(this.t * 2.2) * 0.04;
      if (this.strainT <= 0) {
        this.strainT = rand(2.5, 4);
        sfx.wheelGroan(Math.max(0.2, this.vol(W.x, W.z)));
      }
    }
    if (this.wheelSpeed > 0) {
      const a = this.wheelSpeed * dt;
      W.group.rotation.x -= a;
      W.axle.rotation.x -= a;
      W.pit.rotation.x -= a;
      W.wallower.rotation.y += a * 1.6;
      W.stone.rotation.y += a * 1.6;
    }
    // the coils arc and the line crackles once the mill runs
    if (this.poweredOn) {
      for (const c of hm.coils) if (c.mesh.material.emissiveIntensity !== undefined) c.mesh.material.emissiveIntensity = 1.2 + Math.random() * 0.8;
      this.sparkT -= dt;
      if (this.sparkT <= 0) {
        this.sparkT = rand(0.25, 0.7);
        const cs = hm.coils, a = cs[(Math.random() * cs.length) | 0].top, c = cs[(Math.random() * cs.length) | 0].top;
        if (a !== c && this.vol(a.x, a.z) > 0.2) {
          g.effects.bolt(a, c, 0.2, false);
          sfx.zap(this.vol(a.x, a.z) * 0.4);
        }
      }
      if (Math.random() < dt * 6) this.lineSpark(Math.random());
    }
    if (this.lineT >= 0) {
      this.lineT += dt;
      const k = this.lineT / 3;
      if (k > 1) this.lineT = -1;
      else for (let n = 0; n < 3; n++) this.lineSpark(k + rand(-0.02, 0.02));
    }
    // church candles: blue flickers once the line is live, steady blue once it's awake
    if (this.poweredOn && !f.awake) for (const c of hm.candles) c.visible = Math.random() < 0.08;
    if (f.awake) for (const c of hm.candles) c.scale.y = 0.8 + Math.random() * 0.4;
    // the note comes down when you walk off
    if (this.note) {
      const p = g.player.pos;
      if (Math.hypot(p.x - this.note.x, p.z - this.note.z) > 2.2) {
        this.note.el.style.opacity = 0;
        this.note = null;
      }
    }
  }

  /** A spark at fraction k along the Brothers' line. */
  lineSpark(k) {
    const pts = this.hm.line, n = pts.length - 1;
    const s = Math.max(0, Math.min(0.9999, k)) * n, i = s | 0, t = s - i;
    _v.lerpVectors(pts[i], pts[i + 1], t);
    _v.y -= Math.sin(Math.PI * t) * 0.45;
    this.game.fx.spawn(_v.x, _v.y, _v.z, rand(-1, 1), rand(0, 1.5), rand(-1, 1), rand(0.03, 0.07), rand(0.15, 0.4), BLUE[(Math.random() * 3) | 0], 6, 1);
  }
}
