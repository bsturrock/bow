import * as THREE from 'three';
import { sfx } from './audio.js';

// Personal buffs: gifts to the hunter, not the bow (the bench does the bow's numbers, the
// Odditron/Reliquary its tricks). One spot per buff on each map; kept until death, except as
// Second Wind takes them.

export const BUFFS = {
  stride: { id: 'stride', name: 'Long Stride', color: '#8fd16a', desc: 'sprint longer and faster', cost: () => 1500 },
  gleaner: { id: 'gleaner', name: 'Gleaner', color: '#e8c25a', desc: 'your arrows come back to you', cost: () => 2000 },
  bearhide: { id: 'bearhide', name: 'Bearhide', color: '#c07a4a', desc: 'twice the health', cost: () => 2500 },
  wind: { id: 'wind', name: 'Second Wind', color: '#9fd8ff', desc: 'a killing blow knocks you down instead', cost: (b) => [1500, 3000, 4500][b.windSaves] ?? null },
};
export const BUFF_IDS = Object.keys(BUFFS);
export const MAX_WIND = 3;

const DOWN_T = 2; // seconds knocked down by Second Wind
const SHOVE_R = 5;
const GLEAN_R = 8;
export { GLEAN_R };

// little HUD glyphs (24×24 viewBox)
const ICON = {
  stride: '<path d="M4 16l6-8 3 4 4-6 3 3" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linejoin="round"/><path d="M3 20h18" stroke="currentColor" stroke-width="2"/>',
  gleaner: '<path d="M5 19L18 6" stroke="currentColor" stroke-width="2.2"/><path d="M12 5h7v7" fill="none" stroke="currentColor" stroke-width="2.2"/><path d="M4 14v6h6" fill="none" stroke="currentColor" stroke-width="2"/>',
  bearhide: '<path d="M12 3l7 3v5c0 5-3 8-7 10-4-2-7-5-7-10V6z" fill="none" stroke="currentColor" stroke-width="2.2"/><path d="M9 11l1.5 4M12 10v5M15 11l-1.5 4" stroke="currentColor" stroke-width="1.6"/>',
  wind: '<path d="M3 9h11a3 3 0 1 0-3-3M3 14h15a3 3 0 1 1-3 3M3 19h7" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round"/>',
};
export const buffIcon = (id) => `<svg viewBox="0 0 24 24" width="16" height="16">${ICON[id]}</svg>`;

export class Buffs {
  constructor(game) {
    this.game = game;
    this.list = [];
    this.windSaves = 0;
    this.downed = 0;
    this.spots = [];
    this.el = document.getElementById('buffs');
  }

  has(id) {
    return this.list.includes(id);
  }

  /** Price of a buff now, or null if it can't be had (held already, or Second Wind spent). */
  cost(id) {
    if (this.has(id)) return null;
    return BUFFS[id].cost(this);
  }

  grant(id, { quiet = false } = {}) {
    if (this.has(id)) return;
    this.list.push(id);
    const p = this.game.player;
    this.apply();
    if (id === 'bearhide') p.hp = Math.min(p.maxHp, p.hp + 100);
    if (!quiet) this.game.popup(BUFFS[id].name.toUpperCase(), 'name', BUFFS[id].color);
    this.render();
  }

  take(id, { quiet = false } = {}) {
    const i = this.list.indexOf(id);
    if (i < 0) return;
    this.list.splice(i, 1);
    this.apply();
    if (!quiet) this.game.popup(`${BUFFS[id].name} lost`, true);
    this.render();
  }

  /** Recompute the hunter's modifiers from the held buffs. */
  apply() {
    const p = this.game.player;
    if (!p) return;
    const stride = this.has('stride');
    p.mods = { maxHp: this.has('bearhide') ? 200 : 100, drain: stride ? 0.5 : 1, regen: stride ? 1.5 : 1, sprint: stride ? 6.4 : 5.6 };
    p.maxHp = p.mods.maxHp;
    p.hp = Math.min(p.hp, p.maxHp);
  }

  // ------------------------------------------------------------------ Second Wind
  /** Called on a hit that would kill: true if Second Wind took it instead. */
  saveFromDeath() {
    if (!this.has('wind')) return false;
    const g = this.game, p = g.player;
    p.hp = 1;
    this.downed = DOWN_T;
    this.windSaves++;
    // lose Second Wind; of the rest, one stays (picked at random)
    const others = this.list.filter((id) => id !== 'wind');
    const keep = others.length ? others[(Math.random() * others.length) | 0] : null;
    for (const id of [...this.list]) if (id !== keep) this.take(id, { quiet: true });
    g.popup('SECOND WIND', 'name', BUFFS.wind.color);
    if (others.length > 1) g.popup(`kept ${BUFFS[keep].name}`, true);
    p.gesture = { kind: 'down', t: 0, dur: DOWN_T };
    g.mouseDown = g.aimDown = false;
    g.interact.interrupt();
    if (g.interact.carry) g.interact.drop();
    g.slowmo?.(0.6);
    sfx.choir?.(DOWN_T + 0.5, 0.5);
    return true;
  }

  getUp() {
    const g = this.game, p = g.player;
    this.downed = 0;
    p.hp = Math.max(p.hp, Math.ceil(p.maxHp / 2));
    p.gesture = null;
    // the shockwave: everything close is thrown back
    const c = p.pos.clone().setY(1);
    g.fx.flash(c, BUFFS.wind.color, 30, 0.5);
    g.fx.burst(c, 60, { speed: 8, up: 1, colors: [new THREE.Color(BUFFS.wind.color), new THREE.Color('#ffffff')], size: [0.04, 0.09], life: [0.3, 0.7], drag: 2 });
    g.effects.ring(p.pos.clone().setY(0.1), SHOVE_R, BUFFS.wind.color, 0.45);
    g.shake(0.4);
    sfx.machineBlast?.();
    const dir = new THREE.Vector3();
    for (const z of g.zombies) {
      if (!z.alive) continue;
      dir.copy(z.pos).sub(p.pos).setY(0);
      const d = dir.length();
      if (d > SHOVE_R) continue;
      dir.multiplyScalar(1 / (d || 1));
      z.stagger = Math.max(z.stagger, 1.4);
      z.vel.addScaledVector(dir, 20 * (1 - (d / SHOVE_R) * 0.5));
    }
  }

  update(dt) {
    if (this.downed > 0) {
      this.downed -= dt;
      if (this.downed <= 0) this.getUp();
    }
    for (const s of this.spots) s.update(dt);
    if (this.wakeT > 0 && (this.wakeT -= dt) <= 0) this.game.popup('THE MENDED WAKE', 'name', '#5ff2e0');
  }

  get shrinesAwake() {
    return this.spots.every((s) => s.awake);
  }

  /** Crack the shrines open one after another (or all at once with `instant`). */
  wakeShrines(instant = false, gap = 0.9) {
    const asleep = this.spots.filter((s) => !s.awake && s.crack < 0 && s.wakeIn < 0);
    if (!asleep.length) return;
    asleep.forEach((s, i) => (instant ? s.wake(true) : (s.wakeIn = i * gap)));
    if (!instant) this.wakeT = (asleep.length - 1) * gap + 1.6;
  }

  // ------------------------------------------------------------------ HUD
  render() {
    document.getElementById('hpwrap')?.classList.toggle('big', this.has('bearhide'));
    if (!this.el) return;
    this.el.innerHTML = this.list.map((id) => `<i title="${BUFFS[id].name}" style="--c:${BUFFS[id].color}">${buffIcon(id)}</i>`).join('');
  }
}
