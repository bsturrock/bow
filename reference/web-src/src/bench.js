import { LINES, tierOf, nextTier, buy, tierDesc } from './upgrades.js';
import { sfx } from './audio.js';

// Tool bench: E opens a small panel of the bow's basic stat lines. 1-5 or click to buy.
// Shooting is held while it's open; moving, E or Esc closes it (so it never traps you mid-fight).
const KEYS = Object.keys(LINES);

export class BenchUI {
  constructor(game) {
    this.game = game;
    this.bench = null;
    this.root = document.getElementById('benchui');
    this.rows = document.getElementById('benchrows');
    this.pts = document.getElementById('benchpts');
    this.rows.innerHTML = KEYS.map(
      (k, i) => `<div class="brow" data-k="${k}"><kbd>${i + 1}</kbd><span class="bn">${LINES[k].name}<small>${LINES[k].stat}</small></span><span class="pips"></span><span class="bd"></span><b></b></div>`,
    ).join('');
    this.rowEls = [...this.rows.children];
    this.rowEls.forEach((el, i) => el.addEventListener('pointerdown', (e) => {
      e.stopPropagation();
      this.buy(i);
    }));
  }

  get open() {
    return !!this.bench;
  }

  /** Bench the hunter can use from here (stand in front of it, nothing in the way). */
  near(pos) {
    for (const b of this.game.map.benches) {
      const sx = b.x + Math.sin(b.rot) * 1.15, sz = b.z + Math.cos(b.rot) * 1.15;
      if (Math.hypot(pos.x - sx, pos.z - sz) < 1.3 && !this.game.world.wallBetween(pos.x, pos.z, sx, sz)) return b;
    }
    return null;
  }

  show(bench) {
    this.bench = bench;
    this.game.menu = this;
    this.root.classList.add('on');
    sfx.equip('bow');
    this.render();
  }

  close() {
    if (!this.bench) return;
    this.bench = null;
    this.game.menu = null;
    this.root.classList.remove('on');
  }

  buy(i) {
    const g = this.game, k = KEYS[i];
    if (!k || !this.bench) return;
    const t = nextTier(g.bow, k);
    const el = this.rowEls[i];
    if (!t || g.points < t.cost) {
      sfx.deny();
      el.classList.remove('deny');
      void el.offsetWidth;
      el.classList.add('deny');
      return;
    }
    const oldQuiver = g.bow.quiver;
    g.points -= t.cost;
    buy(g.bow, k);
    if (g.bow.quiver > oldQuiver) g.addArrows(g.bow.quiver - oldQuiver); // new space comes filled
    sfx.buy();
    g.popup(`${LINES[k].name.toUpperCase()} ${tierOf(g.bow, k)}`, true);
    el.classList.remove('bought');
    void el.offsetWidth;
    el.classList.add('bought');
    this.render();
  }

  render() {
    const g = this.game;
    this.pts.textContent = g.points;
    KEYS.forEach((k, i) => {
      const el = this.rowEls[i], n = tierOf(g.bow, k), max = LINES[k].tiers.length, t = nextTier(g.bow, k);
      el.querySelector('.pips').innerHTML = Array.from({ length: max }, (_, j) => `<i class="${j < n ? 'on' : ''}"></i>`).join('');
      el.querySelector('.bd').textContent = tierDesc(g.bow, k);
      const c = el.querySelector('b');
      c.textContent = t ? t.cost : '';
      c.className = t && g.points < t.cost ? 'poor' : '';
      el.classList.toggle('maxed', !t);
    });
  }

  update() {
    if (!this.bench) return;
    const g = this.game;
    if (!g.player.alive || this.near(g.player.pos) !== this.bench) return this.close();
    if (+this.pts.textContent !== g.points) this.render();
  }
}
