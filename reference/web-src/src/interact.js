import * as THREE from 'three';

// Things in the world you shoot, hit, hold E on, or carry. Maps register them; the arrow code, the
// machete and the E key ask this layer first.

const AIM = 1.15; // arrows fly about this high; the crosshair sits on this plane
const OVER_PAD = 0.35; // high targets are small on screen and far off on the arrow plane: be generous
const _v = new THREE.Vector3();
const _d = new THREE.Vector3();

export class Interact {
  constructor(game) {
    this.game = game;
    this.shootables = [];
    this.spots = [];
    this.hold = null; // { spot } while E is held on a hold spot
    this.carry = null; // item in the hunter's arms
  }

  /**
   * A target. x, y, z: where it really is; r: hit radius. Arrows are tested against where it *looks*
   * to be from the camera (its projection onto the arrow plane), so high things are hit where you
   * see them. over: walls between don't block it (things up high). melee: the machete can hit it.
   * arrows: false to ignore arrows. hit(kind, arrow) -> 'stop' | 'stick' | 'pass'.
   */
  addShootable(o) {
    o.r ??= 0.4;
    o.app = new THREE.Vector3(o.x, AIM, o.z);
    this.shootables.push(o);
    this.project(o);
    return o;
  }

  removeShootable(o) {
    const i = this.shootables.indexOf(o);
    if (i >= 0) this.shootables.splice(i, 1);
  }

  /** Where a target appears on the arrow plane, seen from the camera. */
  project(o) {
    const cam = this.game.camera.position;
    const dy = o.y - cam.y;
    if (Math.abs(o.y - AIM) < 0.05 || Math.abs(dy) < 1e-3) return o.app.set(o.x, AIM, o.z);
    const t = (AIM - cam.y) / dy;
    o.app.set(cam.x + (o.x - cam.x) * t, AIM, cam.z + (o.z - cam.z) * t);
  }

  /** First target an arrow segment passes through: { s, dist, point } or null. */
  shootHit(p0, p1, ignore) {
    let best = null;
    const dx = p1.x - p0.x, dz = p1.z - p0.z, L2 = dx * dx + dz * dz;
    if (L2 < 1e-10) return null;
    const L = Math.sqrt(L2 + (p1.y - p0.y) ** 2);
    for (const s of this.shootables) {
      if (s.arrows === false || ignore?.has(s)) continue;
      const a = s.app;
      // segment vs circle in the ground plane
      const fx = p0.x - a.x, fz = p0.z - a.z, r = s.r + (s.over ? OVER_PAD : 0);
      const b = fx * dx + fz * dz, c = fx * fx + fz * fz - r * r;
      let t;
      if (c <= 0) t = 0;
      else {
        const disc = b * b - L2 * c;
        if (disc < 0) continue;
        t = (-b - Math.sqrt(disc)) / L2;
        if (t < 0 || t > 1) continue;
      }
      const y = p0.y + (p1.y - p0.y) * t;
      if (y < -0.2 || y > 3.2) continue;
      if (!best || t < best.t) best = { s, t, dist: t * L, point: new THREE.Vector3(p0.x + dx * t, y, p0.z + dz * t) };
    }
    return best;
  }

  /** The nearest high ('over') target an arrow fired from o along dir is heading for: { s, dist } or null. */
  overTarget(o, dir, range) {
    const dl = Math.hypot(dir.x, dir.z);
    if (dl < 1e-6) return null;
    const dx = dir.x / dl, dz = dir.z / dl;
    let best = null;
    for (const s of this.shootables) {
      if (!s.over || s.arrows === false) continue;
      const ax = s.app.x - o.x, az = s.app.z - o.z, along = ax * dx + az * dz;
      if (along < 0 || along > range || Math.abs(ax * dz - az * dx) > s.r + OVER_PAD) continue;
      if (!best || along < best.dist) best = { s, dist: along };
    }
    return best;
  }

  /** The machete: the closest melee target in reach and arc, not through a wall. */
  meleeHit(p, w) {
    let best = null, bd = Infinity;
    for (const s of this.shootables) {
      if (!s.melee) continue;
      const dx = s.x - p.pos.x, dz = s.z - p.pos.z, d = Math.hypot(dx, dz);
      if (d - s.r > w.range + 0.3) continue;
      if (d > 0.5 && Math.acos(Math.max(-1, Math.min(1, (dx * Math.sin(p.facing) + dz * Math.cos(p.facing)) / d))) > w.arc + 0.2) continue;
      if (this.game.world.wallBetween(p.pos.x, p.pos.z, s.x - (dx / d) * s.r, s.z - (dz / d) * s.r)) continue;
      if (d < bd) (bd = d), (best = s);
    }
    if (best) best.hit('melee');
    return best;
  }

  /**
   * Somewhere to press E. label(game) -> prompt text, or null when there's nothing to do here.
   * hold(game) -> seconds to hold E (0/absent: a single press). use(game) runs when done.
   * Progress is kept on the spot, so letting go (or getting hit) doesn't lose it.
   */
  addSpot(o) {
    o.r ??= 1.4;
    o.progress ??= 0;
    this.spots.push(o);
    return o;
  }

  removeSpot(o) {
    const i = this.spots.indexOf(o);
    if (i >= 0) this.spots.splice(i, 1);
    if (this.hold?.spot === o) this.hold = null;
  }

  spotNear(pos) {
    let best = null, bd = Infinity;
    for (const s of this.spots) {
      const d = Math.hypot(s.x - pos.x, s.z - pos.z);
      if (d > s.r || d >= bd || !s.label(this.game)) continue;
      bd = d;
      best = s;
    }
    return best;
  }

  /** E pressed: start holding, or use straight away. Returns true if a spot took the press. */
  press(pos) {
    const s = this.spotNear(pos);
    if (!s) return false;
    const need = s.hold?.(this.game) || 0;
    if (need > 0) this.hold = { spot: s };
    else s.use(this.game);
    return true;
  }

  /** Hurt, moved off, or let go: stop holding but keep the progress. */
  interrupt() {
    this.hold = null;
  }

  update(dt) {
    for (const s of this.shootables) if (Math.abs(s.y - AIM) >= 0.05) this.project(s);
    const h = this.hold;
    if (!h) return;
    const g = this.game, s = h.spot, p = g.player.pos;
    if (!g.keys.KeyE || !p || Math.hypot(s.x - p.x, s.z - p.z) > s.r + 0.3 || !s.label(g)) return this.interrupt();
    const need = s.hold(g);
    s.progress = Math.min(need, s.progress + dt);
    s.onHold?.(g, s.progress / need, dt);
    if (s.progress >= need) {
      s.progress = 0;
      this.hold = null;
      s.use(g);
    }
  }

  /** Prompt for the nearest spot (with a progress bar for hold spots), or for dropping what you carry. */
  prompt(pos) {
    const s = this.spotNear(pos);
    if (s) {
      const need = s.hold?.(this.game) || 0;
      const bar = need > 0 ? ` <span class="holdbar"><i style="width:${Math.round((s.progress / need) * 100)}%"></i></span>` : '';
      return `<kbd>E</kbd> ${s.label(this.game)}${need > 0 ? ' <small>(hold)</small>' : ''}${bar}`;
    }
    if (this.carry) return `<kbd>E</kbd> put down <b>${this.carry.name}</b>`;
    return '';
  }

  // ------------------------------------------------------------------ carrying
  /** Take an item in both arms: bow away, slow, no sprint, no attacks. */
  pick(item) {
    const g = this.game, pl = g.player;
    if (this.carry) return;
    this.carry = item;
    if (item.spot) this.removeSpot(item.spot), (item.spot = null);
    item.mesh.removeFromParent();
    item.mesh.position.set(0, 0.95, 0.55);
    item.mesh.rotation.set(0, 0, Math.PI / 2);
    pl.root.add(item.mesh);
    pl.carrying = true;
    pl.setHolstered(true);
    item.onPick?.(g);
  }

  /** Put it down at the hunter's feet; it can be picked up again there. */
  drop() {
    const item = this.carry;
    if (!item) return;
    const pl = this.game.player;
    _d.set(Math.sin(pl.facing), 0, Math.cos(pl.facing));
    _v.copy(pl.pos).addScaledVector(_d, 0.7);
    this.place(item, _v);
    item.onDrop?.(this.game);
  }

  /** Lay a carried (or loose) item at a point, with a spot to pick it up again. */
  place(item, pos) {
    const g = this.game, pl = g.player;
    if (this.carry === item) {
      this.carry = null;
      pl.carrying = false;
      pl.setHolstered(!!g.lock);
    }
    item.mesh.removeFromParent();
    item.mesh.position.set(pos.x, 0.12, pos.z);
    item.mesh.rotation.set(0, Math.random() * 6, Math.PI / 2);
    g.scene.add(item.mesh);
    item.spot = this.addSpot({ x: pos.x, z: pos.z, r: 1.4, label: (g) => (this.carry ? null : `pick up <b>${item.name}</b>`), use: () => this.pick(item) });
  }

  /** Hand the carried item over to the world (hung, fitted...): no pick-up spot left behind. */
  consume() {
    const item = this.carry;
    if (!item) return null;
    const pl = this.game.player;
    this.carry = null;
    pl.carrying = false;
    pl.setHolstered(!!this.game.lock);
    item.mesh.removeFromParent();
    return item;
  }
}
