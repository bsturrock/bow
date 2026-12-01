# Buffs and the Old Faith Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Four personal buffs bought at spots across each map. On Hallowmere the spots are shrines woken by placing a star-glass shard at the lake stone, which is the player's first contact with the telepathic voice.

**Architecture:**
- `src/buffs.js` owns buff state and player modifiers and builds the spots (cabinet or shrine) on top of the existing `Interact` spots.
- `src/voice.js` is a standalone overlay.
- Hallowmere wiring (shard, stone, waking) lives in a new `src/maps/hm-faith.js`, called from the map's `build`.
- Small hooks go in `Player` (mods, gesture), `Zombie` (kneel), `arrows.updatePickup` (Gleaner) and `main.hurtPlayer` (Second Wind).

**Tech Stack:** three@0.187, Vite 8. Tests are puppeteer-core scripts in the scratchpad `pt/` folder against http://localhost:5317.

## Global Constraints

- Original names only; generic zombies.
- No hand-holding on Hallowmere: the stone shows no prompt without the shard; the shard shows no prompt until it's on the ground.
- Costs: Long Stride 1500, Gleaner 2000, Bearhide 2500, Second Wind 1500/3000/4500, at most 3 saves.
- Both maps hold 60 fps in the soak, with no page errors. Existing quest.mjs, relic.mjs and dbgq.mjs still pass.

---

### Task 1: Buff state, player modifiers, Gleaner, HUD, debug toggles

**Files:**
- Create: `src/buffs.js`
- Modify: `src/entities.js` (Player stamina, sprint and maxHp read `this.mods`), `src/arrows.js` (updatePickup), `src/main.js` (`this.buffs = new Buffs(this)`, HUD), `index.html` (`#buffs` row, CSS), `src/debug.js` (BUFFS section).

**Interfaces (produces):**
- `BUFFS: { stride, gleaner, bearhide, wind }`, each `{ id, name, color, desc, cost(buffs) }`.
- `class Buffs(game)`:
  - `has(id)`, `grant(id)`, `take(id)`, `list: string[]`
  - `windSaves: number`, `downed: number` (seconds left)
  - `apply()` recomputes `player.mods = { maxHp, drain, regen, sprint }`
  - `update(dt)`, `render()`
- `Player.mods` defaults: `{ maxHp: 100, drain: 1, regen: 1, sprint: 5.6 }`.

Steps:
- [x] Test `pt/buffs.mjs`:
  - grant bearhide gives maxHp 200 and hp +100; take it gives maxHp 100 and hp ≤ 100.
  - grant stride gives sprint 6.4, drain 0.5, regen 1.5.
  - gleaner: an arrow stuck in the ground 6 m away is collected without walking; the same arrow is not collected without gleaner.
  - `#buffs` shows one icon per buff.
  - The debug BUFFS toggles grant and take.
- [x] Implement; run; commit `feat(buffs): buff state, player mods, Gleaner, HUD`.

### Task 2: Second Wind

**Files:** `src/buffs.js` (`secondWind()`), `src/main.js` (hurtPlayer hook), `src/entities.js` (downed pose; Player locked while `game.buffs.downed > 0`).

- [x] Test (in `buffs.mjs`):
  - With wind + stride + bearhide, a 999 hit leaves the player alive, `downed > 0` and hp ≥ 1.
  - During `downed`, hits do nothing.
  - After 2 s, hp is half of max, a zombie placed 2 m away has been pushed further than 2.5 m away, wind is gone, and exactly one of stride or bearhide remains.
  - Price 1500 → 3000 → 4500; after 3 saves `cost` is `null` (refused).
- [x] Implement; run; commit `feat(buffs): Second Wind`.

### Task 3: Spots: sandbox cabinets and Hallowmere shrines

**Files:** `src/buffs.js` (`buffSpot(map, spec)`, `Player.gesture`), `src/entities.js` (gesture lock and drink/kneel pose), `src/map.js` (SANDBOX `buffSpots`), `src/maps/hallowmere.js` (`buffSpots`, `shrinesAsleep`).

**Interfaces:**
- `def.buffSpots: [{ id, x, z, rot, mended }]`
- `game.buffs.spots[]: { id, x, z, awake, wake(instant), group }`
- `game.buffs.wakeShrines(instant)`

- [x] Test `pt/spots.mjs`:
  - Sandbox: at each spot, E buys (points drop by cost, buff held, player locked about 1.2 s); buying again is refused; with too few points it's refused.
  - Hallowmere: the prompt says "THE OLD ONES DO NOT FAVOUR YOU" and E does nothing; after `wakeShrines(true)` buying works.
  - Spot positions are clear and reachable (`nav` reaches them once all gates are open).
- [x] Implement; run; commit `feat(buffs): tonic cabinets and shrines of the Mended`.

### Task 4: Voice

**Files:** create `src/voice.js`; modify `index.html` (`#voice`, `#voiceedge`), `src/audio.js` (`whisper(dur)`), `src/main.js` (`this.voice`).

**Interface:** `voice.say(lines: string[], { clarity = 0.5, each = 3.5 })`; `voice.busy`.

- [x] Test: `say(['abc def'], { clarity: 0 })` renders no Latin letters; clarity 1 renders the exact text; the overlay hides after the lines finish.
- [x] Implement; run; commit `feat: the voice`.

### Task 5: Hallowmere: the shard, the stone, waking the Mended, the vault

**Files:**
- Create `src/maps/hm-faith.js`: `buildFaith(map)` builds the dead oak and shard, the landing stone, the crypt vault and `hm.faith` state.
- Modify:
  - `src/maps/hallowmere.js`: call it.
  - `src/entities.js`: `Zombie.kneelT`.
  - `src/quest.js`: the voice line on waking, only if `hm.faith.met`.
  - `src/debug.js`: Give shard, Wake shrines.
  - `index.html`: shard icon.

- [x] Test `pt/faith.mjs`:
  - The stone has no prompt without the shard.
  - Shooting the shard drops it; "take it" appears; taking it sets `game.items.shard`.
  - At the stone, "place the shard" appears; E: the voice speaks, zombies within 15 m have `kneelT > 0`, and all spots are awake within 6 s.
  - `wakeNow` after first contact queues the Reliquary line; on a fresh load, `wakeNow` without first contact queues no line.
  - The debug buttons work.
- [x] Implement; run; commit `feat(hallowmere): the Old Faith`.

### Task 6: Verification

- [x] Run quest.mjs, relic.mjs, dbgq.mjs, buffs.mjs, spots.mjs and faith.mjs: all pass.
- [x] Soak both maps for 60 s: 60 fps, no errors.
- [x] Contact sheet of the cabinets, shrines asleep and awake, shard, stone and voice.
- [x] `npx vite build` passes. Tick this plan and commit.

### Added during the build

- [x] High shots: arrows aimed at a high target keep flying until they reach it; high targets get a wider hit radius. The oak also drops the shard after two hits on its trunk (arrow or machete).
- [x] Satchel (`src/inventory.js`): pocketed quest items (crank, shard) show above the weapon slots. Things carried in both arms don't show. Test: `pt/inv.mjs`.
