import { PERKS, conflictWith, weaponName } from './perks.js';

// Bow progression. Tool benches sell the basic stat lines below; the Odditron grants perks.
// The bow is always rebuilt from scratch (base -> bench tiers -> perks) so everything stacks predictably.
export function createBow() {
  return {
    dmg: 45, // damage per body hit (head x2.6, limbs x0.55)
    speed: 58, // arrow launch speed, m/s
    power: 0.55, // impact 0-1: knockback and gore (head pops >0.5, limb sever >0.8, pinning >0.85)
    cooldown: 0.9, // seconds between shots
    // hip fire vs. aimed (RMB held): accuracy, reach and draw blend with aim progress
    aimTime: 1.0, // seconds to settle into a full aim
    hipSpread: 0.07, // max cone half-angle (rad) when shooting from the hip
    aimSpread: 0.014, // ...and when fully aimed
    hipRange: 11, // m before an arrow runs out of steam and dives
    aimRange: 20,
    hipDraw: 0.72, // fraction of launch speed from a hip shot (partial draw)
    aimSlow: 0.5, // move speed multiplier while aiming
    quiver: 20, // arrows carried
    pickup: 1.7, // walk-over pickup radius, m
    shots: 1, // arrows per release
    pierce: 0, // extra bodies an arrow passes through
    // perk effects (set by PERKS[...].apply)
    explosive: false,
    shock: false,
    burn: false,
    chill: false,
    perks: [], // perk ids, in the order they were granted
    name: null, // given by the Odditron
    rolls: 0, // Odditron uses (drives its price)
    infusions: 0, // completed Odditron infusions: each one doubles damage and quiver size
    tiers: {}, // bench line key -> tiers bought
  };
}

// descriptions that depend on the bow (Odditron doubling) are worked out from a preview of the purchase
const DMG_DESC = (b, next) => `Damage ${b.dmg} → ${next.dmg}`;
const QUIVER_DESC = (b, next) => `Carry ${next.quiver} arrows, wider pickup`;

export const LINES = {
  broadheads: {
    name: 'Broadheads',
    stat: 'Damage',
    tiers: [
      { cost: 750, desc: DMG_DESC, apply: (b) => (b.dmg = 60) },
      { cost: 1750, desc: DMG_DESC, apply: (b) => (b.dmg = 80) },
      { cost: 3500, desc: DMG_DESC, apply: (b) => (b.dmg = 110) },
      { cost: 6000, desc: DMG_DESC, apply: (b) => (b.dmg = 150) },
    ],
  },
  drawweight: {
    name: 'Heavy Limbs',
    stat: 'Arrow velocity',
    tiers: [
      { cost: 1000, desc: 'Faster arrows, harder hits', apply: (b) => ((b.speed = 72), (b.power = 0.66)) },
      { cost: 2250, desc: 'Faster still; arrows start taking limbs', apply: (b) => ((b.speed = 88), (b.power = 0.8)) },
      { cost: 4500, desc: 'Near-flat flight; arrows pin bodies', apply: (b) => ((b.speed = 110), (b.power = 0.9)) },
    ],
  },
  quickdraw: {
    name: 'Quick Draw',
    stat: 'Reload',
    tiers: [
      { cost: 1000, desc: 'Nock time 0.9s → 0.72s', apply: (b) => (b.cooldown = 0.72) },
      { cost: 2250, desc: 'Nock time → 0.58s', apply: (b) => (b.cooldown = 0.58) },
      { cost: 4500, desc: 'Nock time → 0.44s', apply: (b) => (b.cooldown = 0.44) },
    ],
  },
  steady: {
    name: 'Steady Hands',
    stat: 'Accuracy',
    tiers: [
      { cost: 1000, desc: 'Tighter spread, aim settles in 0.8s', apply: (b) => ((b.hipSpread = 0.055), (b.aimSpread = 0.01), (b.aimTime = 0.8)) },
      { cost: 2250, desc: 'Tighter again, aim in 0.65s', apply: (b) => ((b.hipSpread = 0.043), (b.aimSpread = 0.007), (b.aimTime = 0.65)) },
      { cost: 4500, desc: 'Dead steady, aim in 0.5s', apply: (b) => ((b.hipSpread = 0.032), (b.aimSpread = 0.004), (b.aimTime = 0.5)) },
    ],
  },
  quiver: {
    name: 'Deep Quiver',
    stat: 'Capacity',
    tiers: [
      { cost: 1000, desc: QUIVER_DESC, apply: (b) => ((b.quiver = 30), (b.pickup = 2.4)) },
      { cost: 2500, desc: QUIVER_DESC, apply: (b) => ((b.quiver = 45), (b.pickup = 3.2)) },
    ],
  },
};

export function tierOf(b, key) {
  return b.tiers[key] || 0;
}

export function nextTier(b, key) {
  return LINES[key].tiers[tierOf(b, key)] || null;
}

export function rebuild(b) {
  const fresh = createBow();
  fresh.tiers = b.tiers;
  fresh.perks = b.perks;
  fresh.name = b.name;
  fresh.rolls = b.rolls;
  fresh.infusions = b.infusions || 0;
  for (const [k, n] of Object.entries(b.tiers)) for (let i = 0; i < n; i++) LINES[k].tiers[i].apply(fresh);
  // every Odditron infusion doubles damage and quiver size, on top of the bench tiers
  fresh.dmg *= 2 ** fresh.infusions;
  fresh.quiver *= 2 ** fresh.infusions;
  for (const id of b.perks) PERKS[id].apply(fresh);
  Object.assign(b, fresh);
}

/** Buy the next tier of a bench line; returns the tier bought or null. */
export function buy(b, key) {
  const tier = nextTier(b, key);
  if (!tier) return null;
  b.tiers[key] = tierOf(b, key) + 1;
  rebuild(b);
  return tier;
}

/** What the bow would look like after buying the next tier of a line (for the bench text). */
export function preview(b, key) {
  const c = JSON.parse(JSON.stringify(b));
  buy(c, key);
  return c;
}

/** Text for a bench tier, which may depend on the bow. */
export function tierDesc(b, key) {
  const t = nextTier(b, key);
  if (!t) return 'Maxed out';
  return typeof t.desc === 'function' ? t.desc(b, preview(b, key)) : t.desc;
}

/**
 * Odditron: add a perk (replacing a mutually exclusive one) and rename the bow. Returns the replaced id.
 * infuse: a real Odditron run also doubles damage and quiver size (the debug menu skips that).
 */
export function grantPerk(b, id, infuse = true) {
  const gone = conflictWith(b, id);
  b.perks = b.perks.filter((p) => p !== gone && p !== id);
  b.perks.push(id);
  if (infuse) b.infusions = Math.min(MAX_INFUSIONS, (b.infusions || 0) + 1);
  b.name = weaponName(b.name);
  rebuild(b);
  return gone;
}

// a bow survives three trips through the Odditron (so damage / quiver top out at ×8)
export const MAX_INFUSIONS = 3;
export const PERK_COSTS = [2500, 4000, 6000];
export const perkCost = (b) => PERK_COSTS[Math.min(PERK_COSTS.length - 1, b.rolls)];

export const ROMAN = ['I', 'II', 'III', 'IV', 'V'];
