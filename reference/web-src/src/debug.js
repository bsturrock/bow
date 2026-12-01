import { PERKS, perkColors } from './perks.js';
import { grantPerk, rebuild, MAX_INFUSIONS, LINES, tierOf } from './upgrades.js';
import { sfx } from './audio.js';
import { BUFFS, BUFF_IDS } from './buffs.js';

// Debug panel (` key): pick any perks, then either put them straight on the bow or rig the next
// Odditron roll so its two reels land on exactly those two. Below that, set any bench tier (free)
// and the Odditron doubling count directly.
const IDS = Object.keys(PERKS);
const BENCH = [...Object.keys(LINES), 'odd']; // 'odd' = Odditron infusions (×2 each)

export class DebugMenu {
  constructor(game) {
    this.game = game;
    this.sel = [];
    this.rig = null; // [id, id] the next Odditron roll will offer
    this.root = document.getElementById('dbg');
    this.list = document.getElementById('dbglist');
    this.info = document.getElementById('dbginfo');
    this.list.innerHTML = IDS.map((id, i) => `<div class="drow" style="--c:${PERKS[id].color}"><kbd>${i + 1}</kbd><b>${PERKS[id].name}</b><span></span></div>`).join('');
    this.rows = [...this.list.children];
    this.rows.forEach((el, i) => el.addEventListener('pointerdown', (e) => {
      e.stopPropagation();
      this.toggle(i);
    }));
    const btn = (id, fn) => document.getElementById(id).addEventListener('pointerdown', (e) => {
      e.stopPropagation();
      fn();
    });
    btn('dbgapply', () => this.apply());
    btn('dbgrig', () => this.rigNext());
    btn('dbgstrip', () => this.strip());
    btn('dbgcoins', () => this.coins());
    this.benchEl = document.getElementById('dbgbench');
    this.benchEl.innerHTML = BENCH.map(
      (k) => `<div class="dbrow" data-k="${k}"><span>${k === 'odd' ? `${game.map.machine?.name || 'Odditron'} ×2` : LINES[k].name}<small>${k === 'odd' ? 'Damage + quiver' : LINES[k].stat}</small></span><span class="pips"></span><button data-d="-1">−</button><button data-d="1">+</button></div>`,
    ).join('');
    this.benchRows = [...this.benchEl.children];
    this.benchEl.querySelectorAll('button').forEach((bt) => bt.addEventListener('pointerdown', (e) => {
      e.stopPropagation();
      this.step(bt.parentElement.dataset.k, +bt.dataset.d);
    }));
    btn('dbgmax', () => this.setBench(true));
    btn('dbgreset', () => this.setBench(false));
    this.buildBuffs();
    this.buildQuest();
    this.buildGates();
    this.root.addEventListener('pointerdown', (e) => e.stopPropagation());
  }

  /** Any buff on or off for free; and Second Wind's saves back to zero. */
  buildBuffs() {
    const b = this.game.buffs, el = document.getElementById('dbgbuffs');
    el.innerHTML = BUFF_IDS.map((id) => `<button data-k="${id}">${BUFFS[id].name}</button>`).join('') + '<button data-k="windreset" class="wide">Second Wind saves → 0</button>';
    this.buffBtns = [...el.children];
    this.buffBtns.forEach((btn) => btn.addEventListener('pointerdown', (e) => {
      e.stopPropagation();
      const id = btn.dataset.k;
      if (id === 'windreset') b.windSaves = 0;
      else if (b.has(id)) b.take(id);
      else b.grant(id);
      this.render();
    }));
  }

  /** Hallowmere: put any seal straight into its finished state, or wake the Reliquary outright. */
  buildQuest() {
    const q = this.game.quest, wrap = document.getElementById('dbgqwrap');
    if (!q) return void (wrap.style.display = 'none');
    const el = document.getElementById('dbgquest');
    const items = [
      ['sluice', 'Seal: sluice', () => q.setSeal('sluice')],
      ['wheel', 'Seal: wheel', () => q.setSeal('wheel')],
      ['clapper', 'Seal: clapper', () => q.setSeal('clapper')],
      ['machete', 'Give machete', () => this.giveMachete()],
      ['wake', 'WAKE (with surge)', () => q.wakeNow(true)],
      ['wake0', 'WAKE (no surge)', () => q.wakeNow(false)],
      ['shard', 'Give shard', () => q.giveShard()],
      ['shrines', 'Wake shrines', () => this.game.buffs.wakeShrines()],
      ['reload', 'Reload map', () => location.reload(), 'wide'],
    ];
    el.innerHTML = items.map(([k, label, , cls]) => `<button data-k="${k}" class="${cls || ''}">${label}</button>`).join('');
    this.questBtns = [...el.children];
    this.questBtns.forEach((b, i) => b.addEventListener('pointerdown', (e) => {
      e.stopPropagation();
      items[i][2]();
      this.render();
    }));
  }

  /** Every gate on the map, opened for free (and the nav rebuilt), one at a time or all at once. */
  buildGates() {
    const g = this.game, el = document.getElementById('dbggates');
    const gates = g.map.gates;
    el.innerHTML = gates.map((gt) => `<button>${gt.def.name}<small style="opacity:.6"> · ${gt.def.cost}</small></button>`).join('') + '<button class="wide">Open all</button>';
    this.gateBtns = [...el.children];
    this.gateBtns.forEach((b, i) => b.addEventListener('pointerdown', (e) => {
      e.stopPropagation();
      if (i < gates.length) g.openGate(gates[i]);
      else for (const gt of gates) g.openGate(gt);
      this.render();
    }));
  }

  giveMachete() {
    const g = this.game;
    if (g.slots[1] === 'machete') return;
    const k = g.pickups.find((p) => p.id === 'machete');
    if (k) g.takePickup(k);
  }

  get open() {
    return this.game.menu === this;
  }

  show() {
    const g = this.game;
    if (g.lock) return;
    g.menu?.close();
    g.menu = this;
    this.root.classList.add('on');
    this.render();
  }

  close() {
    if (this.game.menu === this) this.game.menu = null;
    this.root.classList.remove('on');
  }

  /** Keys while open: 1-6 pick, Enter puts them on the bow, R rigs the Odditron, ` / Esc closes. */
  key(code, n) {
    if (n >= 0) this.toggle(n);
    else if (code === 'Enter' || code === 'NumpadEnter') this.apply();
    else if (code === 'KeyR') this.rigNext();
    else if (code === 'Escape' || code === 'Backquote') this.close();
  }

  toggle(i) {
    const id = IDS[i];
    if (!id) return;
    if (this.sel.includes(id)) this.sel = this.sel.filter((s) => s !== id);
    else {
      this.sel.push(id);
      if (this.sel.length > 2) this.sel.shift(); // two at a time, like the reels
    }
    sfx.reelTick(0);
    this.render();
  }

  /** Straight onto the bow (no damage / quiver doubling: that's the Odditron's job). */
  apply() {
    const g = this.game;
    if (!this.sel.length) return sfx.deny();
    for (const id of this.sel) grantPerk(g.bow, id, false);
    this.refreshBow();
    g.popup(g.bow.name.toUpperCase(), 'name', PERKS[this.sel[this.sel.length - 1]].color);
    g.popup(`+ ${g.bow.perks.map((p) => PERKS[p].name).join(' + ')}`, true);
    sfx.pickupWeapon();
    this.render();
  }

  rigNext() {
    if (!this.sel.length) return sfx.deny();
    this.rig = [...this.sel];
    sfx.lever();
    this.render();
  }

  /** Called by the Odditron once a rigged roll has been paid for. */
  rigUsed() {
    this.rig = null;
    if (this.open) this.render();
  }

  strip() {
    const g = this.game, b = g.bow;
    b.perks = [];
    b.name = null;
    b.infusions = 0;
    rebuild(b);
    g.ammo = Math.min(g.ammo, b.quiver);
    this.refreshBow();
    sfx.equip('bow');
    this.render();
  }

  /** One bench tier (or Odditron infusion) up or down, free. */
  step(k, d) {
    const b = this.game.bow, q0 = b.quiver;
    if (k === 'odd') {
      const n = Math.max(0, Math.min(MAX_INFUSIONS, (b.infusions || 0) + d));
      if (n === (b.infusions || 0)) return sfx.deny();
      b.infusions = n;
    } else {
      const n = Math.max(0, Math.min(LINES[k].tiers.length, tierOf(b, k) + d));
      if (n === tierOf(b, k)) return sfx.deny();
      if (n) b.tiers[k] = n;
      else delete b.tiers[k];
    }
    this.restat(q0);
  }

  setBench(max) {
    const b = this.game.bow, q0 = b.quiver;
    b.tiers = {};
    if (max) for (const k of Object.keys(LINES)) b.tiers[k] = LINES[k].tiers.length;
    this.restat(q0);
  }

  /** Rebuild after a stat change; a bigger quiver comes filled, a smaller one drops the extras. */
  restat(q0) {
    const g = this.game, b = g.bow;
    rebuild(b);
    if (b.quiver > q0) g.addArrows(b.quiver - q0);
    else g.ammo = Math.min(g.ammo, b.quiver);
    sfx.buy();
    this.render();
  }

  coins() {
    this.game.points += 10000;
    sfx.buy();
    this.render();
  }

  refreshBow() {
    const g = this.game;
    g.player.setBowGlow(perkColors(g.bow));
    g.lastSlotKey = null;
  }

  render() {
    const b = this.game.bow, q = this.game.quest;
    this.buffBtns?.forEach((el) => el.classList.toggle('done', el.dataset.k === 'windreset' ? this.game.buffs.windSaves === 0 : this.game.buffs.has(el.dataset.k)));
    if (q && this.questBtns) {
      const f = q.flags, done = { sluice: f.sluice, wheel: f.wedges.every((w) => !w), clapper: f.clapper === 'hung', machete: this.game.slots[1] === 'machete', wake: f.awake, wake0: f.awake, shard: f.shard === 'pocket' || f.shard === 'placed', shrines: this.game.buffs.shrinesAwake };
      for (const el of this.questBtns) el.classList.toggle('done', !!done[el.dataset.k]);
    }
    this.gateBtns?.forEach((el, i) => el.classList.toggle('done', i < this.game.map.gates.length ? this.game.map.gates[i].open : this.game.map.gates.every((gt) => gt.open)));
    this.rows.forEach((el, i) => {
      const id = IDS[i];
      el.classList.toggle('sel', this.sel.includes(id));
      el.querySelector('span').textContent = [b.perks.includes(id) ? 'on bow' : '', this.rig?.includes(id) ? 'rigged' : ''].filter(Boolean).join(' · ');
    });
    this.benchRows.forEach((el) => {
      const k = el.dataset.k, n = k === 'odd' ? b.infusions || 0 : tierOf(b, k), max = k === 'odd' ? MAX_INFUSIONS : LINES[k].tiers.length;
      el.querySelector('.pips').innerHTML = Array.from({ length: max }, (_, j) => `<i class="${j < n ? 'on' : ''}"></i>`).join('');
    });
    const ex = this.sel.includes('ember') && this.sel.includes('rime') ? '<br><em>Ember + Rime can\'t share a bow: applying keeps the second.</em>' : '';
    this.info.innerHTML =
      `<b>${b.name ? b.name.toUpperCase() : 'PLAIN BOW'}</b> · infusions ${b.infusions || 0}/${MAX_INFUSIONS}` +
      `<br>dmg ${b.dmg} · speed ${b.speed} · reload ${b.cooldown}s · spread ${b.hipSpread}/${b.aimSpread} · quiver ${b.quiver}` +
      `<br>next Odditron roll: ${this.rig ? this.rig.map((p) => PERKS[p].name).join(' + ') : 'random'}${ex}`;
  }
}
