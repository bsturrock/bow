import * as THREE from 'three';
import * as CANNON from 'cannon-es';
import { stepPhysics } from './physics.js';
import { World, occlusion } from './world.js';
import { GameMap, SANDBOX } from './map.js';
import { HALLOWMERE } from './maps/hallowmere.js';
import { Nav } from './nav.js';
import { Fx } from './fx.js';
import { Gore } from './gore.js';
import { Arrows } from './arrows.js';
import { Player, Zombie } from './entities.js';
import { createBow } from './upgrades.js';
import { Effects, perkColors } from './perks.js';
import { BenchUI } from './bench.js';
import { Interact } from './interact.js';
import { Buffs } from './buffs.js';
import { Voice } from './voice.js';
import { Inventory } from './inventory.js';
import { DebugMenu } from './debug.js';
import { WEAPONS, createWeapon, makeMachete, glintSprite } from './weapons.js';
import { sfx, initAudio, distVol } from './audio.js';
import { rand } from './util.js';

const CAM_OFFSET = new THREE.Vector3(0, 27, 18);
const MAX_CORPSES = 36;
const AIM_HEIGHT = 1.15;
const START_POINTS = 5000;
const MAPS = { sandbox: SANDBOX, hallowmere: HALLOWMERE };
const POINTS = { hit: 10, kill: 60, head: 100 };
const MINI = 168;
const DMG_MULT = { head: 2.6, vital: 1, limb: 0.55 };

// ---------------------------------------------------------------- waves
const FIRST_DELAY = 8;
const BREAK = 30; // time between waves to bench, roll, quest (N calls the next wave early)
const waveCount = (r) => Math.round(6 + 3 * (r - 1) + 0.25 * (r - 1) ** 2); // 6, 9, 13, 17, 22, 27, 33...
const waveHp = (r) => (r <= 10 ? 90 + 25 * (r - 1) : 315 * 1.08 ** (r - 10));
const maxAlive = (r) => Math.min(24, 6 + 2 * r);
const spawnGap = (r) => Math.max(0.5, 2.0 - 0.12 * r);
// slow walkers only at first; faster, tougher and bigger types blend in as rounds climb
function waveMix(r) {
  return {
    walker: Math.max(0.25, 1 - 0.08 * (r - 1)),
    jogger: r >= 3 ? Math.min(0.6, 0.15 * (r - 2)) : 0,
    runner: r >= 5 ? Math.min(0.45, 0.08 * (r - 4)) : 0,
    brute: r >= 6 ? Math.min(0.25, 0.05 * (r - 5)) : 0,
    hulk: r >= 10 ? Math.min(0.12, 0.03 * (r - 9)) : 0,
  };
}
function pickVariant(r) {
  const mix = waveMix(r);
  let total = 0;
  for (const k in mix) total += mix[k];
  let x = Math.random() * total;
  for (const k in mix) if ((x -= mix[k]) <= 0) return k;
  return 'walker';
}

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

    // dusk: cold moonlight, warm firelight
    const scene = (this.scene = new THREE.Scene());
    const fog = new THREE.Color('#17201f');
    scene.background = fog;
    scene.fog = new THREE.FogExp2(fog, 0.012);
    this.camera = new THREE.PerspectiveCamera(32, innerWidth / innerHeight, 1, 260);

    const hemi = new THREE.HemisphereLight('#8ea3c4', '#1d2318', 1.25);
    hemi.layers.enableAll();
    scene.add(hemi);
    const moon = (this.sun = new THREE.DirectionalLight('#b4c4ff', 1.6));
    moon.castShadow = true;
    moon.layers.enableAll();
    moon.shadow.mapSize.set(2048, 2048);
    const sc = moon.shadow.camera;
    sc.left = sc.bottom = -34;
    sc.right = sc.top = 34;
    sc.near = 1;
    sc.far = 140;
    moon.shadow.bias = -0.0006;
    moon.shadow.normalBias = 0.03;
    scene.add(moon, moon.target);

    this.silMat = new THREE.MeshBasicMaterial({ color: '#ff2a12', transparent: true, opacity: 0.5, depthFunc: THREE.GreaterDepth, depthWrite: false, fog: false });

    this.world = new World(scene);
    this.fx = new Fx(scene);
    this.effects = new Effects(this);
    this.gore = new Gore(scene);
    // ?map=hallowmere (or the start screen) picks the map; the camp is the sandbox
    const mapParam = new URLSearchParams(location.search).get('map');
    this.mapId = MAPS[mapParam] ? mapParam : 'sandbox';
    this.interact = new Interact(this); // shootables, hold-E spots, carrying (maps register into it)
    this.buffs = new Buffs(this); // personal buffs (maps place the spots)
    this.voice = new Voice(); // her, in your head
    this.inventory = new Inventory(this); // pocketed quest things
    this.map = new GameMap(this, MAPS[this.mapId]);
    this.nav = new Nav(this.world, this.world.bounds, 1);
    this.arrows = new Arrows(this);
    this.zombies = [];
    this.corpses = [];
    this.slashes = [];
    this.player = new Player(this);
    this.player.pos.copy(this.map.start);
    this.player.facing = Math.PI;
    this.buffs.apply();

    this.keys = {};
    this.mouse = new THREE.Vector2(innerWidth / 2, innerHeight / 2 - 80);
    this.ndc = new THREE.Vector2();
    this.mouseDown = false;
    this.aimDown = false;
    this.aimPoint = new THREE.Vector3(this.map.start.x, AIM_HEIGHT, this.map.start.z - 6);
    this.aimPart = null;
    this.raycaster = new THREE.Raycaster();
    // ?points=50000 in the URL to try out upgrades and perks right away
    this.points = +new URLSearchParams(location.search).get('points') || START_POINTS;
    this.lock = null; // { x, z, machine }: hunter is busy at a machine
    this.menu = null; // open bench panel
    this.bow = createBow();
    this.ammo = this.bow.quiver;
    // loadout: slot 1 bow, slot 2 melee (empty until found)
    this.slots = ['bow', null];
    this.slot = 0;
    this.lastSlot = 0;
    this.melee = null;
    this.pickups = [];
    this.placeMachete();
    this.benchUI = new BenchUI(this);
    this.quest = this.map.def.quest?.(this) || null; // Hallowmere's seals and the waking
    this.debug = new DebugMenu(this);
    this.fireBuffer = 0;
    this.wave = { round: 0, state: 'break', timer: FIRST_DELAY, toSpawn: 0, spawnT: 0 };
    this.stats = { kills: 0, heads: 0, limbs: 0, pinned: 0, earned: 0, zones: 1, rounds: 0 };
    this.time = 0;
    this.timeScale = 1;
    this.slowT = 0;
    this.shakeAmt = 0;
    this.running = false;
    this.camTarget = new THREE.Vector3().copy(this.player.pos);
    this.camZoom = 1;
    this.lastT = performance.now();
    const $ = (id) => document.getElementById(id);
    this.hud = { st: $('st'), stwrap: $('stwrap'), wavenum: $('wavenum'), wavesub: $('wavesub'), hp: $('hp'), ammo: $('ammo'), ammon: $('ammon'), ammoc: $('ammoc'), score: $('score'), pts: $('pts'), ptsfx: $('ptsfx'), cross: $('cross'), slots: [...document.querySelectorAll('#slots .slot')], ring: $('ring'), ringbg: $('ringbg'), dot: $('dot'), arcs: [...$('arcs').children], lockp: $('lockp'), rangec: $('rangec'), focus: $('focus'), flash: $('flash'), pops: $('pops'), prompt: $('prompt'), mini: $('mini') };
    this.hud.mini.width = this.hud.mini.height = MINI;
    this.miniCtx = this.hud.mini.getContext('2d');
    this.lastScore = '';
    this.lastPrompt = '';

    this.bindInput();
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
      if (e.code === 'KeyE' && !e.repeat && this.running && this.player.alive) this.pressE();
      if (e.code === 'KeyN' && !e.repeat && this.running && this.player.alive && this.wave.state === 'break' && this.wave.timer > 1) this.wave.timer = 0.01;
      if (!e.repeat && this.running && this.player.alive) {
        const num = /^(Digit|Numpad)([1-9])$/.exec(e.code);
        const n = num ? +num[2] - 1 : -1;
        if (e.code === 'Backquote' && this.menu !== this.debug) this.debug.show();
        else if (this.menu?.key) this.menu.key(e.code, n);
        else if (this.menu) {
          // bench open: numbers buy, moving or Esc walks away
          if (n >= 0) this.menu.buy(n);
          if (e.code === 'Escape' || /^(KeyW|KeyA|KeyS|KeyD|Arrow)/.test(e.code)) this.menu.close();
        } else if (this.lock) {
          if (n >= 0) this.lock.machine.choose(n);
        } else {
          if (n === 0 || n === 1) this.selectSlot(n);
          if (e.code === 'KeyQ') this.selectSlot(this.lastSlot);
        }
      }
    });
    addEventListener(
      'wheel',
      (e) => {
        if (!this.running || !this.player.alive || this.lock || this.menu || Math.abs(e.deltaY) < 4) return;
        if (this.wheelT > performance.now()) return;
        this.wheelT = performance.now() + 180;
        this.selectSlot((this.slot + (e.deltaY > 0 ? 1 : this.slots.length - 1)) % this.slots.length);
      },
      { passive: true }
    );
    addEventListener('keyup', (e) => (this.keys[e.code] = false));
    addEventListener('blur', () => {
      this.keys = {};
      this.mouseDown = this.aimDown = false;
    });
    // Read the whole button bitmask on every pointer event: with one button already held, pressing or
    // releasing another fires a chorded pointermove (not pointerdown/up), e.g. LMB while RMB-aiming.
    const syncButtons = (e) => {
      const left = (e.buttons & 1) !== 0, right = (e.buttons & 2) !== 0;
      if (!this.running) {
        this.mouseDown = this.aimDown = false;
        return;
      }
      if (left && !this.mouseDown) this.fireBuffer = 0.25;
      this.mouseDown = left;
      this.aimDown = right;
    };
    addEventListener('pointermove', (e) => {
      this.mouse.set(e.clientX, e.clientY);
      syncButtons(e);
    });
    addEventListener('pointerdown', syncButtons);
    addEventListener('pointerup', syncButtons);
    addEventListener('contextmenu', (e) => e.preventDefault());
    // map picker: the map is built up front, so choosing another one reloads with ?map=
    for (const b of document.querySelectorAll('#start .maps button')) {
      b.classList.toggle('on', b.dataset.map === this.mapId);
      b.addEventListener('click', (e) => {
        e.stopPropagation();
        if (b.dataset.map === this.mapId) return;
        const q = new URLSearchParams(location.search);
        q.set('map', b.dataset.map);
        location.search = q.toString();
      });
    }
    document.getElementById('start').addEventListener('click', () => {
      initAudio();
      document.getElementById('start').style.display = 'none';
      this.running = true;
      this.lastT = performance.now();
    });
  }

  // ---------------------------------------------------------------- points & map
  addPoints(n) {
    this.points += n;
    this.stats.earned += n;
    const el = document.createElement('div');
    el.className = 'ptpop';
    el.textContent = `+${n}`;
    this.hud.ptsfx.appendChild(el);
    while (this.hud.ptsfx.children.length > 5) this.hud.ptsfx.firstChild.remove();
    setTimeout(() => el.remove(), 900);
  }

  // ---------------------------------------------------------------- weapons
  selectSlot(i) {
    if (i === this.slot || !this.slots[i] || this.lock) return;
    this.lastSlot = this.slot;
    this.slot = i;
    this.mouseDown = false; // don't carry a held trigger into the new weapon
    this.fireBuffer = 0;
  }

  /** The machete turns up in one of the map's hand-picked spots, different each game. */
  placeMachete() {
    const spots = this.map.macheteSpots;
    const spot = spots[(Math.random() * spots.length) | 0];
    const mesh = makeMachete();
    spot.anchor.add(mesh);
    spot.anchor.updateWorldMatrix(true, true);
    const pos = spot.anchor.getWorldPosition(new THREE.Vector3());
    const glint = glintSprite();
    glint.position.copy(pos).setY(pos.y + 0.35);
    this.scene.add(glint);
    this.pickups.push({ id: 'machete', where: spot.name, mesh, glint, pos, stand: spot.stand, t: Math.random() * 6 });
  }

  pickupNear(pos, r = 1.7) {
    let best = null, bd = r;
    for (const k of this.pickups) {
      const d = Math.hypot(k.pos.x - pos.x, k.pos.z - pos.z);
      if (d < bd && this.canReach(pos, k.stand)) (bd = d), (best = k);
    }
    return best;
  }

  /** No wall or window sill between the hunter and a point (furniture doesn't count). */
  canReach(from, to) {
    return !this.world.wallBetween(from.x, from.z, to.x, to.z);
  }

  takePickup(k) {
    this.pickups.splice(this.pickups.indexOf(k), 1);
    k.mesh.removeFromParent();
    k.glint.removeFromParent();
    this.slots[1] = k.id;
    this.melee = createWeapon(k.id);
    this.selectSlot(1);
    sfx.pickupWeapon();
    this.popup(WEAPONS[k.id].name);
    this.popup('1 / 2 or wheel to switch', true);
  }

  updatePickups(dt) {
    for (const k of this.pickups) {
      k.t += dt;
      const s = 0.55 + 0.2 * Math.sin(k.t * 3.2);
      k.glint.scale.setScalar(s);
      k.glint.material.rotation = k.t * 0.6;
      k.glint.material.opacity = 0.65 + 0.35 * Math.sin(k.t * 3.2);
    }
  }

  /** Zombie inside the blade's reach and swing arc (ignores walls). */
  inReach(p, z, w) {
    if (!z.alive) return false;
    const dx = z.pos.x - p.pos.x, dz = z.pos.z - p.pos.z, d = Math.hypot(dx, dz);
    if (d - z.radius > w.range) return false;
    return d < 0.5 || Math.acos(Math.max(-1, Math.min(1, (dx * Math.sin(p.facing) + dz * Math.cos(p.facing)) / d))) <= w.arc;
  }

  /** Blade connects: the closest zombies inside the swing arc, not through walls. */
  meleeStrike(p, w) {
    const hits = [];
    for (const z of this.zombies) {
      if (!this.inReach(p, z, w) || this.world.wallBetween(p.pos.x, p.pos.z, z.pos.x, z.pos.z)) continue;
      const d = Math.hypot(z.pos.x - p.pos.x, z.pos.z - p.pos.z);
      hits.push([d, z]);
    }
    hits.sort((a, b) => a[0] - b[0]);
    for (const [d, z] of hits.slice(0, w.cleave)) this.meleeHit(z, new THREE.Vector3(z.pos.x - p.pos.x, 0, z.pos.z - p.pos.z).normalize(), w);
    this.interact.meleeHit(p, w);
    this.slash(p, w);
  }

  meleeHit(z, dir, w) {
    const part = z.P.torso, kind = z.kind;
    z.root.updateMatrixWorld(true);
    const point = part.mesh.getWorldPosition(new THREE.Vector3()).addScaledVector(dir, -0.15);
    this.gore.burst(point, dir, 38, 7, kind);
    sfx.chop();
    sfx.flesh(w.power, 1);
    this.shake(0.28);
    z.hp -= w.dmg;
    if (z.hp > 0) {
      this.addPoints(POINTS.hit);
      z.onHurt(dir, w.power, part);
      this.gore.wound(part.mesh, point, part.mesh.worldToLocal(point.clone()).normalize(), kind);
      return;
    }
    // kill: the machete takes something with it now and then
    const roll = Math.random();
    const take = roll < 0.3 ? z.P.head : roll < 0.55 ? z.P[Math.random() < 0.5 ? 'armUL' : 'armUR'] : null;
    this.kill(z, part, point, dir, w.power, { power: w.power, dmg: w.dmg, points: w.points });
    if (take && take.ragdoll && take.constraint && !take.destroyed) this.severRagdollPart(take.ragdoll, take, dir, 0.9, kind, take.def.head ? 'DECAPITATED' : 'DISMEMBERED');
  }

  /** Damage from anything that isn't an arrow (blast, lightning, fire). Returns true if it killed. */
  hurtZombie(z, dmg, dir, power = 0.5, o = {}) {
    if (!z.alive) return false;
    z.hp -= dmg;
    if (z.hp > 0) {
      if (!o.quiet) z.onHurt(dir, power * 0.5);
      return false;
    }
    z.root.updateMatrixWorld(true);
    const part = z.P.torso, point = part.mesh.getWorldPosition(new THREE.Vector3());
    this.kill(z, part, point, dir, power, { power, dmg, points: o.points, noPin: true, quiet: o.quiet || o.blast });
    const rd = z.corpse;
    if (o.blast && rd) {
      // thrown, and not in one piece
      const k = o.blast;
      rd.addVelocity(dir.x * 7 * k, 3 + 6 * k, dir.z * 7 * k);
      for (const p of rd.parts) {
        if (p.destroyed || !p.constraint) continue;
        if (p.def.head && Math.random() < 0.3 * k) this.explodePart(rd, p, dir, z.kind);
        else if (p.def.limb && Math.random() < 0.5 * k) this.severRagdollPart(rd, p, dir, 0.9, z.kind, null);
      }
    }
    return true;
  }

  /** Quick fading arc through the swing so the cut reads at top-down scale. */
  slash(p, w) {
    const side = p.swingSide;
    const geo = new THREE.RingGeometry(0.7, w.range + 0.1, 18, 1, -w.arc, w.arc * 2);
    const m = new THREE.Mesh(geo, new THREE.MeshBasicMaterial({ color: '#f4efe4', transparent: true, opacity: 0.5, side: THREE.DoubleSide, depthWrite: false }));
    m.rotation.set(-Math.PI / 2 + side * 0.25, 0, 0);
    const holder = new THREE.Group();
    holder.position.set(p.pos.x, 1.15, p.pos.z);
    holder.rotation.y = p.facing - Math.PI / 2;
    holder.add(m);
    this.scene.add(holder);
    this.slashes.push({ holder, m, t: 0 });
  }

  updateSlashes(dt) {
    for (let i = this.slashes.length - 1; i >= 0; i--) {
      const s = this.slashes[i];
      s.t += dt;
      s.m.material.opacity = 0.5 * (1 - s.t / 0.18);
      if (s.t >= 0.18) {
        s.holder.removeFromParent();
        s.m.geometry.dispose();
        s.m.material.dispose();
        this.slashes.splice(i, 1);
      }
    }
  }

  /** Single entry point for every ammo source (pickup now; drops, crates etc. later). Returns arrows actually added. */
  addArrows(n) {
    const add = Math.max(0, Math.min(n, this.bow.quiver - this.ammo));
    this.ammo += add;
    if (add) {
      this.hud.ammo.classList.remove('gain');
      void this.hud.ammo.offsetWidth;
      this.hud.ammo.classList.add('gain');
    }
    return add;
  }

  onEmpty() {
    this.hud.ammo.classList.remove('deny');
    void this.hud.ammo.offsetWidth;
    this.hud.ammo.classList.add('deny');
  }

  denyPrompt() {
    sfx.deny();
    this.hud.prompt.classList.remove('deny');
    void this.hud.prompt.offsetWidth;
    this.hud.prompt.classList.add('deny');
  }

  /** E: the one "use" key. Menus and machines first, then map spots, pick-ups, carrying, bench, gates. */
  pressE() {
    const p = this.player.pos;
    if (this.menu) return this.menu.close();
    if (this.player.gesture) return; // drinking, kneeling, knocked down
    if (this.lock) return this.lock.machine.use(); // only does anything once the bow is ready to take
    if (this.interact.press(p)) return;
    const carrying = !!this.interact.carry;
    const k = !carrying && this.pickupNear(p);
    if (k) return this.takePickup(k);
    if (carrying) return this.interact.drop();
    const odd = this.map.machine;
    if (odd && odd.near(p)) return odd.use();
    const bench = this.benchUI.near(p);
    if (bench) return this.benchUI.show(bench);
    const gate = this.map.gateNear(p);
    if (!gate) return;
    const cost = gate.def.cost;
    if (this.points < cost) return this.denyPrompt();
    this.points -= cost;
    sfx.buy();
    this.openGate(gate);
  }

  /** Clear a barrier (paid for already, or free from the debug panel) and open up what's behind it. */
  openGate(gate) {
    if (gate.open) return;
    const zone = this.map.openGate(gate);
    // arrows stuck in the barricade go with it, back into the quiver
    for (let i = this.arrows.stuck.length - 1; i >= 0; i--) {
      const r = this.arrows.stuck[i], m = r.mesh;
      if (m.parent === this.scene && Math.abs(m.position.x - gate.cx) < gate.hw + 1.2 && Math.abs(m.position.z - gate.cz) < gate.hd + 1.2) {
        m.removeFromParent();
        this.arrows.stuck.splice(i, 1);
        if (r.recoverable) this.addArrows(1);
      }
    }
    this.nav.rebuild();
    this.nav.update(this.player.pos.x, this.player.pos.z);
    if (zone) {
      this.stats.zones++;
      this.popup(this.map.zones[zone].name);
    } else this.popup('PATH CLEARED', true);
  }

  // ---------------------------------------------------------------- waves & spawning
  spawnZombie(variant, hp) {
    const p = this.player.pos;
    const cands = [];
    for (const zone of this.map.unlocked)
      for (const s of this.map.spawns[zone]) {
        const d = Math.hypot(s.x - p.x, s.z - p.z);
        if (d < 11 || d > 48 || this.nav.distAt(s.x, s.z) >= 1e9) continue;
        cands.push({ s, d });
      }
    if (!cands.length) return false;
    // bias toward spawns near the hunter so pressure follows them through the map
    cands.sort((a, b) => a.d - b.d);
    const { s } = cands[(Math.random() * Math.min(10, cands.length)) | 0];
    for (const z of this.zombies) if (Math.abs(z.pos.x - s.x) < 1 && Math.abs(z.pos.z - s.z) < 1) return false;
    this.zombies.push(new Zombie(this, s.x + rand(-0.4, 0.4), s.z + rand(-0.4, 0.4), true, variant, hp));
    return true;
  }

  startWave(r) {
    const w = this.wave;
    w.round = r;
    w.state = 'active';
    w.toSpawn = waveCount(r);
    w.spawnT = 1.5;
    this.popup(`WAVE ${r}`);
    sfx.waveStart();
    this.map.def.onWave?.(this.map, r);
  }

  /** A horde on top of whatever the wave is doing (Hallowmere's waking). Spawns fast, break or not. */
  surge(n) {
    const w = this.wave;
    w.surge = (w.surge || 0) + n;
    w.surgeT = 0;
  }

  surgeSize() {
    return waveCount(Math.max(1, this.wave.round));
  }

  endWave() {
    const w = this.wave;
    w.state = 'break';
    w.timer = BREAK;
    this.stats.rounds = w.round;
    this.popup('WAVE CLEARED', true);
    sfx.waveEnd();
  }

  updateWaves(dt) {
    const w = this.wave;
    if (w.surge > 0) {
      const r = Math.max(1, w.round);
      w.surgeT -= dt;
      if (w.surgeT <= 0 && this.zombies.length < Math.min(30, maxAlive(r) + 8)) {
        if (this.spawnZombie(pickVariant(r), waveHp(r))) {
          w.surge--;
          w.surgeT = 0.22;
        } else w.surgeT = 0.3;
      }
    }
    if (w.state === 'break') {
      w.timer -= dt;
      if (w.timer <= 0) this.startWave(w.round + 1);
      return;
    }
    w.spawnT -= dt;
    if (w.toSpawn > 0 && w.spawnT <= 0 && this.zombies.length < maxAlive(w.round)) {
      if (this.spawnZombie(pickVariant(w.round), waveHp(w.round))) {
        w.toSpawn--;
        w.spawnT = spawnGap(w.round) * rand(0.6, 1.3);
      } else w.spawnT = 0.3;
    }
    // stragglers that are lost, stuck or left far behind get recycled closer so a wave can always end
    for (let i = this.zombies.length - 1; i >= 0; i--) {
      const z = this.zombies[i];
      if (z.rise > 0) continue;
      const far = this.nav.distAt(z.pos.x, z.pos.z) * this.nav.cell > 64;
      z.lost = far ? z.lost + dt : 0;
      if (z.lost > 8) {
        z.root.removeFromParent();
        this.zombies.splice(i, 1);
        w.toSpawn++;
      }
    }
    if (w.toSpawn === 0 && !(w.surge > 0) && this.zombies.length === 0) this.endWave();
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
    for (const e of this.zombies) {
      const dx = e.pos.x - mx, dz = e.pos.z - mz;
      if (dx * dx + dz * dz < r2) e.hitMeshes(out);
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
    for (const e of this.zombies) {
      const t = e.P.torso;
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

  // ---------------------------------------------------------------- combat
  onArrowHitFlesh(arrow, part, point, dir, normal) {
    const power = arrow.power;
    const owner = part.owner;
    const kind = owner.kind;
    const vol = distVol(point.distanceTo(this.player.pos), 50);
    this.gore.burst(point, dir, Math.round(16 + 55 * power), 5 + 16 * power, kind);
    sfx.flesh(power, vol);
    this.shake(0.12 + 0.22 * power);

    if (owner.alive && !part.body) {
      this.effects.preHit(arrow, owner);
      owner.hp -= arrow.dmg * (part.def.head ? DMG_MULT.head : part.def.vital ? DMG_MULT.vital : DMG_MULT.limb);
      const pierce = arrow.pierceLeft > 0;
      if (pierce) arrow.pierceLeft--;
      if (owner.hp <= 0) {
        // a Lance arrow keeps going, so it can't pin this one
        const res = this.kill(owner, part, point, dir, power, pierce ? { power, dmg: arrow.dmg, noPin: true } : arrow);
        this.effects.postHit(arrow, owner, point);
        return pierce ? 'pierce' : res;
      }
      this.addPoints(POINTS.hit);
      owner.onHurt(dir, power, part);
      this.effects.postHit(arrow, owner, point);
      if (pierce) {
        this.gore.wound(part.mesh, point, normal, kind);
        return 'pierce';
      }
      if (part.def.arm && power > 0.7 && Math.random() < 0.65) {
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
    const idx = this.zombies.indexOf(owner);
    if (idx >= 0) this.zombies.splice(idx, 1);
    this.stats.kills++;
    this.addPoints(arrow?.points ?? (part.def.head ? POINTS.head : POINTS.kill));

    const rd = owner.die();
    owner.corpse = rd;
    this.effects.onKill(owner, rd, dir);
    // whole-body shove + launch: high-velocity arrow = big impact
    rd.addVelocity(dir.x * (1.5 + 5.5 * power), 0.8 + 2.6 * power, dir.z * (1.5 + 5.5 * power));
    const b = part.body;
    const J = (3 + 9 * power) * Math.min(3, b.mass);
    b.applyImpulse(new CANNON.Vec3(dir.x * J, dir.y * J, dir.z * J), new CANNON.Vec3(point.x - b.position.x, point.y - b.position.y, point.z - b.position.z));
    this.gore.gibs(point, dir, Math.round(2 + 5 * power), 4 + 8 * power, kind);

    let result = 'stick';
    let popped = false;
    if (part.def.head && power > 0.5) {
      this.explodePart(rd, part, dir, kind);
      this.stats.heads++;
      this.popup('HEADSHOT');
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

    // pin to a tree, wall or post behind the target
    if (result === 'stick' && power > 0.85 && !arrow?.noPin) {
      const end = _v.copy(point).addScaledVector(dir, 3.6);
      const th = this.world.raySegment(point, end);
      if (th && th.collider.kind !== 'rock' && th.collider.kind !== 'stone') {
        this.world.ensureBodiesNear(th.point.x, th.point.z, 4);
        arrow.pin = { rd, c: rd.pin(part, point.clone().addScaledVector(dir, 0.08), th.point) };
        arrow.pinPoint = th.point.clone();
        this.gore.spurt(part.mesh, part.mesh.worldToLocal(point.clone()), new THREE.Vector3(0, -1, 0), 4, 25, 0.4, kind);
        this.stats.pinned++;
        this.popup('PINNED');
        if (!popped) this.slowmo(0.35);
        result = 'pinned';
      }
    }
    if (result === 'stick') this.gore.wound(part.mesh, point, part.mesh.worldToLocal(point.clone()).normalize(), kind);
    if (!popped && result === 'stick' && !arrow?.quiet) this.popup('KILL', true);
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

  severRagdollPart(rd, part, dir, power, kind, label = 'DISMEMBERED') {
    const joint = rd.jointWorld(part);
    if (!joint || !rd.sever(part)) return;
    this.stumpFx(part, joint, dir, power, kind);
    const b = part.body;
    const J = (5 + 10 * power) * b.mass;
    b.applyImpulse(new CANNON.Vec3(dir.x * J, J * 0.4, dir.z * J), new CANNON.Vec3());
    this.stats.limbs++;
    if (label) this.popup(label);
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
    if (!p.alive || this.buffs.downed > 0) return; // knocked down by Second Wind: nothing lands
    p.hp -= dmg;
    p.lastHurt = 0;
    this.interact.interrupt(); // a hit knocks you off whatever you were holding E on
    const dir = _v.copy(p.pos).sub(src.pos).setY(0).normalize();
    p.vel.addScaledVector(dir, 5);
    this.gore.burst(_v2.copy(p.pos).setY(1.3), dir.clone(), 22, 4, 'player');
    sfx.hurt();
    this.shake(0.45);
    this.hud.flash.style.opacity = 1;
    clearTimeout(this.flashT);
    this.flashT = setTimeout(() => (this.hud.flash.style.opacity = 0), 140);
    if (p.hp <= 0 && this.buffs.saveFromDeath()) return;
    if (p.hp <= 0) {
      p.hp = 0;
      const rd = p.die();
      rd.addVelocity(dir.x * 6, 3, dir.z * 6);
      this.gore.burst(_v2.copy(p.pos).setY(1.2), dir.clone(), 90, 7, 'player');
      this.deadRd = rd;
      this.slowmo(1.2);
      this.mouseDown = this.aimDown = false;
      setTimeout(() => {
        const s = this.stats;
        document.getElementById('deadstats').textContent =
          `survived ${s.rounds} wave${s.rounds === 1 ? '' : 's'} · ${s.kills} kills · ${s.heads} headshots · ${s.limbs} limbs · ${s.pinned} pinned · ${s.earned} points earned · ${s.zones}/4 zones`;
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

  popup(text, small = false, color = null) {
    const el = document.createElement('div');
    el.className = 'pop' + (small === true ? ' small' : small ? ` ${small}` : '');
    el.textContent = text;
    if (color) el.style.setProperty('--c', color);
    this.hud.pops.appendChild(el);
    while (this.hud.pops.children.length > 3) this.hud.pops.firstChild.remove();
    setTimeout(() => el.remove(), small === "name" ? 2200 : 1300);
  }

  // ---------------------------------------------------------------- loop
  updateCamera(dt) {
    const p = this.player;
    let focus = p.pos;
    if (!p.alive && this.deadRd && this.deadRd.main.body) focus = _v2.copy(this.deadRd.main.body.position).setY(0);
    const lx = this.aimPoint.x - focus.x, lz = this.aimPoint.z - focus.z;
    const ll = Math.hypot(lx, lz);
    // aiming pushes the view out toward the cursor and pulls back a touch, so long shots are on screen
    const e = p.alive ? p.aimEase : 0;
    const lead = (Math.min(ll, 12 + 14 * e) * (0.22 + 0.33 * e)) / (ll || 1);
    _v.set(focus.x + lx * lead, 0, focus.z + lz * lead);
    this.camTarget.lerp(_v, 1 - Math.exp(-dt * (6 - 3 * e)));
    this.camZoom += (1 + 0.14 * e - this.camZoom) * (1 - Math.exp(-dt * 4));
    const s = this.shakeAmt * this.shakeAmt * 0.6;
    this.camera.position.copy(this.camTarget).addScaledVector(CAM_OFFSET, this.camZoom);
    this.camera.position.x += (Math.random() - 0.5) * s;
    this.camera.position.y += (Math.random() - 0.5) * s;
    this.camera.position.z += (Math.random() - 0.5) * s;
    this.camera.lookAt(this.camTarget.x, 0.6, this.camTarget.z);
    this.camera.updateMatrixWorld();
    this.shakeAmt = Math.max(0, this.shakeAmt - dt * 2.2);

    this.sun.position.set(this.camTarget.x - 18, 42, this.camTarget.z + 14);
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
    this.hud.st.style.width = `${(p.stamina * 100).toFixed(1)}%`;
    this.hud.stwrap.className = p.exhausted ? 'exhausted' : p.stamina >= 1 ? 'full' : '';
    const w = this.wave;
    const wn = w.round ? String(w.round) : '';
    if (this.hud.wavenum.textContent !== wn) this.hud.wavenum.textContent = wn;
    const sub = w.state === 'break' ? `${w.round ? 'NEXT WAVE' : 'FIRST WAVE'} IN ${Math.ceil(w.timer)} · N TO CALL IT` : `${w.toSpawn + this.zombies.length} LEFT`;
    if (this.hud.wavesub.textContent !== sub) this.hud.wavesub.textContent = sub;
    this.hud.pts.textContent = this.points;
    const ammoTxt = `${this.ammo}`;
    if (this.hud.ammon.textContent !== ammoTxt) {
      this.hud.ammon.textContent = ammoTxt;
      this.hud.ammo.dataset.level = this.ammo === 0 ? 'empty' : this.ammo <= 5 ? 'low' : '';
      this.hud.ammoc.textContent = this.ammo === 0 ? 'EMPTY' : this.ammo <= 5 ? ammoTxt : '';
      this.hud.ammoc.setAttribute('fill', this.ammo === 0 ? '#ff5a44' : '#ffcf7a');
    }
    const maxTxt = `/ ${this.bow.quiver}`;
    if (this.hud.ammo.lastChild.textContent !== maxTxt) this.hud.ammo.lastChild.textContent = maxTxt;
    const s = this.stats;
    const zone = this.map.zoneAt(p.pos.x, p.pos.z);
    const html = `${zone ? this.map.zones[zone].name : '&nbsp;'}<br><span class="dim">KILLS <b>${s.kills}</b> · HEADSHOTS <b>${s.heads}</b><br>LIMBS <b>${s.limbs}</b> · PINNED <b>${s.pinned}</b></span>`;
    if (html !== this.lastScore) this.hud.score.innerHTML = this.lastScore = html;

    const live = p.alive && this.running;
    const odd = this.map.machine;
    let prompt = '';
    if (live && this.lock) prompt = this.lock.machine.prompt() || '';
    else if (live && !this.menu && (prompt = this.interact.prompt(p.pos))); // map spots and carried things come first
    else if (live && !this.menu) {
      const pick = this.pickupNear(p.pos);
      const bench = !pick && this.benchUI.near(p.pos);
      const gate = !pick && !bench && this.map.gateNear(p.pos);
      if (pick) prompt = `<kbd>E</kbd> pick up <b>${WEAPONS[pick.id].name}</b>`;
      else if (odd && odd.near(p.pos)) prompt = odd.prompt() || '';
      else if (bench) prompt = `<kbd>E</kbd> TOOL BENCH · upgrade the bow`;
      else if (gate) prompt = `<kbd>E</kbd> ${gate.def.name} <b class="${this.points >= gate.def.cost ? '' : 'poor'}">${gate.def.cost}</b>`;
    }
    // weapon slots (the bow shows its Odditron name and colour)
    const slotKey = `${this.slot}|${this.slots.join(',')}|${this.bow.name}`;
    if (slotKey !== this.lastSlotKey) {
      this.lastSlotKey = slotKey;
      const glow = perkColors(this.bow).at(-1) || '';
      this.hud.slots.forEach((el, i) => {
        const id = this.slots[i];
        el.classList.toggle('active', i === this.slot);
        el.classList.toggle('empty', !id);
        el.querySelector('span').textContent = id === 'bow' && this.bow.name ? this.bow.name.toUpperCase() : id ? WEAPONS[id].name : '—';
        el.style.setProperty('--glow', id === 'bow' && glow ? glow : '');
        el.classList.toggle('named', id === 'bow' && !!this.bow.name);
        el.dataset.w = id || '';
      });
    }
    if (prompt !== this.lastPrompt) {
      this.hud.prompt.innerHTML = this.lastPrompt = prompt;
      this.hud.prompt.style.opacity = prompt ? 1 : 0;
    }

    const h = this.hud, c = h.cross;
    c.style.transform = `translate(${this.mouse.x}px, ${this.mouse.y}px)`;
    const melee = p.weaponId !== 'bow';
    if (melee !== this.wasMelee) c.classList.toggle('melee', (this.wasMelee = melee));
    if (melee && this.melee) {
      // blade: no spread brackets; dot goes red when a swing would connect, ring tracks the swing
      const w = this.melee, hot = p.alive && this.zombies.some((z) => this.inReach(p, z, w));
      h.dot.setAttribute('fill', hot ? '#ff3b2a' : '#ffffff');
      h.ring.setAttribute('stroke-dashoffset', (100 * (1 - Math.max(0, p.swingT))).toFixed(1));
      h.ring.style.opacity = h.ringbg.style.opacity = p.swingT >= 0 ? 1 : 0;
      c.style.opacity = 1;
      h.focus.style.opacity = 0;
      this.map.drawMinimap(this.miniCtx, MINI, p, this.zombies, this.arrows.stuck, this.pickups);
      return;
    }
    // arcs sit where the shot can actually land: the spread cone's width at the cursor, in pixels
    const D = Math.max(2.5, Math.hypot(this.aimPoint.x - p.pos.x, this.aimPoint.z - p.pos.z));
    _v.copy(this.aimPoint).project(this.camera);
    _v2.copy(this.aimPoint);
    _v2.x += D * Math.tan(p.spread);
    _v2.project(this.camera);
    // floor keeps hip brackets readably wide even at point-blank, where the true cone is tiny
    const Rt = Math.min(72, Math.max(12 + 16 * (1 - p.aimEase), Math.hypot((_v2.x - _v.x) * 0.5 * innerWidth, (_v2.y - _v.y) * 0.5 * innerHeight)));
    this.crossR = (this.crossR ?? Rt) + (Rt - (this.crossR ?? Rt)) * 0.35;
    const R = this.crossR;
    const e = p.aimEase, locked = p.aim >= 1;
    const oor = p.alive && D > p.range;
    const reloading = p.cool > 0;
    // hip: short brackets on the diagonals; aiming: they swing to the cardinals and lengthen into a ring
    const rot = (Math.PI / 4) * (1 - e), half = ((12 + 31 * e) * Math.PI) / 180;
    const arcCol = reloading ? '#8a8a8a' : oor ? '#ff9a4a' : locked ? '#ffd36b' : '#ffffff';
    const sw = (2 + 1.2 * e).toFixed(2);
    for (let i = 0; i < 4; i++) {
      const a = rot + (i * Math.PI) / 2 - Math.PI / 2;
      const x0 = 80 + R * Math.cos(a - half), y0 = 80 + R * Math.sin(a - half);
      const x1 = 80 + R * Math.cos(a + half), y1 = 80 + R * Math.sin(a + half);
      const d = `M${x0.toFixed(1)} ${y0.toFixed(1)}A${R.toFixed(1)} ${R.toFixed(1)} 0 0 1 ${x1.toFixed(1)} ${y1.toFixed(1)}`;
      const sh = h.arcs[i], fg = h.arcs[i + 4];
      sh.setAttribute('d', d);
      fg.setAttribute('d', d);
      sh.setAttribute('stroke-width', (+sw + 2).toFixed(2));
      fg.setAttribute('stroke-width', sw);
      fg.setAttribute('stroke', arcCol);
      fg.setAttribute('stroke-dasharray', oor ? '3 4' : 'none');
    }
    if (locked && !this.wasLocked) {
      h.lockp.setAttribute('r', R.toFixed(1));
      h.lockp.classList.remove('lock');
      void h.lockp.getBoundingClientRect();
      h.lockp.classList.add('lock');
    }
    this.wasLocked = locked;
    h.rangec.textContent = oor ? 'OUT OF RANGE' : '';
    h.rangec.setAttribute('y', (80 + R + 15).toFixed(1));
    h.ammoc.setAttribute('y', (80 + R + (oor ? 28 : 16)).toFixed(1));
    // small ring round the dot refills while the next arrow is nocked
    h.ring.setAttribute('stroke-dashoffset', (100 * (1 - (reloading ? p.reload : 1))).toFixed(1));
    h.ring.style.opacity = h.ringbg.style.opacity = reloading ? 1 : 0;
    h.ring.setAttribute('stroke', '#bdbdbd');
    h.dot.setAttribute('fill', reloading ? '#8a8a8a' : this.aimPart ? '#ff3b2a' : arcCol);
    c.style.opacity = reloading ? 0.7 : 1;
    h.focus.style.opacity = p.alive ? (0.75 * e).toFixed(3) : 0;

    this.map.drawMinimap(this.miniCtx, MINI, p, this.zombies, this.arrows.stuck, this.pickups);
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
      if (this.player.alive) {
        this.player.update(dt);
        this.nav.update(this.player.pos.x, this.player.pos.z);
      }
      for (const z of this.zombies) z.update(dt);
      this.arrows.update(dt);
      this.arrows.updatePickup(dt);
      this.updatePickups(dt);
      this.updateSlashes(dt);
      this.interact.update(dt);
      this.buffs.update(dt);
      this.quest?.update(dt);
      this.effects.update(dt);
      this.benchUI.update();
      stepPhysics(dt);
      for (const c of this.corpses) c.update(dt);
      this.corpses = this.corpses.filter((c) => !c.removed);
      this.gore.update(dt);
      if (this.player.alive) this.updateWaves(dt);
    } else {
      this.player.animate(0.016);
    }
    this.map.update(dt || raw);
    this.fx.update(dt || raw);
    this.updateCamera(raw);
    this.updateHud();
    this.render();
  }

  // Normal pass, then x-ray silhouettes of live zombies wherever foliage or walls hide them,
  // then re-draw the zombies so their visible parts cover their own silhouette.
  render() {
    const r = this.renderer, s = this.scene, cam = this.camera;
    r.render(s, cam);
    const bg = s.background;
    s.background = null;
    r.autoClear = false;
    r.shadowMap.autoUpdate = false;
    cam.layers.set(1);
    s.overrideMaterial = this.silMat;
    r.render(s, cam);
    s.overrideMaterial = null;
    r.render(s, cam);
    cam.layers.set(0);
    r.autoClear = true;
    r.shadowMap.autoUpdate = true;
    s.background = bg;
  }
}

window.game = new Game();
// Godot look test: ?export exposes window.exportSlice() (see exportslice.js)
if (new URLSearchParams(location.search).has('export')) import('./exportslice.js').then((m) => (window.exportSlice = () => m.exportSlice(window.game)));
