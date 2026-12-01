# Hallowmere Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A second, playable map (Hallowmere) whose first main goal is undoing three seals and ringing the bell to wake the Reliquary, plus debug shortcuts for the quest and the gates.

**Architecture:** `GameMap` becomes generic over a map definition (`layout`, `zones`, `gates`, `paths`, `build`, `update`); the current map becomes the `SANDBOX` definition and Hallowmere is a new one under `src/maps/`. A small `Interact` layer adds shootable targets, E-spots with hold progress and two-handed carrying; `Quest` uses it to run the seals and world changes. The Reliquary subclasses the Odditron and reuses its roll / choose / process / ready flow.

**Tech Stack:** three@0.187, cannon-es, Vite, puppeteer-core (headless Chrome) for checks.

Spec: `docs/superpowers/specs/2026-11-30-hallowmere-story-design.md`.

## Global Constraints


- Interiors (Mill, Church, Crypt) are indoor zones bought through paid `door` gates; roofs lift and walls cut to 1.8 m while inside or when the hunter's sight line (toward the crosshair, ≤ 9 m, stopped by walls/closed gates) reaches them; the crosshair cut-out never applies to roofs or interior walls.
- Sandbox map must keep working exactly as before (same layout, gates, Odditron, benches).
- Map chosen with `?map=hallowmere` or the start screen; default stays sandbox.
- No objective text, no markers. Prompts only when standing at something usable.
- Zombies stay generic risen dead. No trademarked names.
- Reliquary rules = Odditron rules: costs 2500 / 4000 / 6000, 3 uses per bow, each use ×2 damage and ×2 quiver, hunter locked throughout, same six effects ("boons" in UI).
- Debug panel (`` ` ``) must be able to: finish each seal, wake the Reliquary instantly (with or without the surge), open any gate or all gates for free, give the machete.
- Added after spec review (user request): the machete is required for one step. The ossuary doorway is choked with old roots; arrows thunk into them, only machete hits (3) clear them.
- 60 fps target on the soak test; no page errors.
- Commits end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

---

## File structure

| File | Responsibility |
|---|---|
| `src/map.js` (modify) | Generic `GameMap(game, def)`; water tiles (`~`); `SANDBOX` definition (existing layout and build methods). |
| `src/maps/hallowmere.js` (create) | `HALLOWMERE` definition: generated layout, zones, gates, paths; builds lake, Breach, Village, Landing; wires mill + abbey builders. |
| `src/maps/hm-mill.js` (create) | Mill & Weir: river, weir + sluice gate + crank socket, mill house with wheel and three wedges, coil house, Brothers' line posts. |
| `src/maps/hm-abbey.js` (create) | Abbey: church (Reliquary at east altar, candles), bell tower (bell, rope, frame), ossuary (bone wall, star skull, roots, clapper), graveyard. |
| `src/maps/hm-kit.js` (create) | Shared medieval pieces: cottage, stone wall run, gibbet, posts, candles, chain. |
| `src/interact.js` (create) | Shootables (arrow + melee hits), E-spots with hold progress, carrying. |
| `src/quest.js` (create) | Seal state, world reactions, sounds, ringing the bell, waking, debug setters. |
| `src/reliquary.js` (create) | `Reliquary extends Odditron`: dormant / flicker / waking states, new model, visions instead of reels. |
| `src/machine.js` (modify) | Text hooks (`label`, `term`) so the subclass can restyle strings. |
| `src/perks.js` (modify) | `setNameStyle('medieval')` word pools. |
| `src/main.js` (modify) | Map choice, `openGate(gate, free)`, interact / quest wiring, `surge(n)`, carry restrictions, prompt chain. |
| `src/entities.js` (modify) | Carry pose and speed / sprint / attack limits. |
| `src/debug.js`, `index.html` (modify) | QUEST and GATES sections; start-screen map choice; parchment Reliquary panel. |
| `src/audio.js` (modify) | water, groan, grind, toll, knock, chain snap, bones, clang, crank, choir. |

## Interfaces (shared names)

```js
// map definition
{ id, title, layout: string[32], zones: { [ch]: { name, floor: Color[], grass: string[], mini } },
  gates: { [ch]: { name, cost, opens, style } }, paths: [[x,z],...][], flagstones: [{minX,maxX,minZ,maxZ}],
  start: [x, z], trees: { [zone]: n }, rocks: { [zone]: n }, build(map), update?(map, dt) }

// GameMap additions
map.def; map.zones; map.gateDefs; map.layout; map.blocked(ch) -> bool; map.hm (Hallowmere handles)
map.machine  // Odditron or Reliquary (both: near(pos), prompt(), use(), choose(i), update(dt), x, z)

// Interact (game.interact)
addShootable({ x, y, z, r, top?, melee?: bool, arrows?: bool, hit(kind:'arrow'|'melee', arrow?) -> 'stop'|'stick'|'pass' }) -> obj
removeShootable(obj)
shootHit(p0, p1) -> { s, dist, point } | null       // apparent-position test (see Task 3)
meleeHit(player, reach) -> bool                      // true if a melee-able target was struck
addSpot({ x, z, r, label(game) -> string|null, hold?: seconds, use(game), progress?: 0..1 }) -> spot
spotNear(pos) -> spot | null
press(pos) -> bool ; update(dt) ; interrupt() ; prompt(pos) -> string|null
pick(item) ; drop() ; carrying -> item|null       // item: { id, mesh, name, onPick?, onDrop? }

// Quest (game.quest, Hallowmere only)
flags: { crank:'hung'|'belt'|'fitted', sluice, wedges:[bool,bool,bool], clapper:'walled'|'free'|'carried'|'hung', awake }
get powered()  // sluice && all wedges out
ring(src)      // 'rope' | 'arrow'
setSeal('sluice'|'wheel'|'clapper', true) ; wakeNow(surge=true)

// Game
game.openGate(gate, free=false) ; game.surge(n) ; game.mapId
```

---

### Task 1: Generic GameMap + map selection

**Files:** modify `src/map.js`, `src/main.js`, `index.html`; create stub `src/maps/hallowmere.js`.

- [ ] Step 1: Test script `pt/maps.mjs`: load `/` and `/?map=hallowmere`; assert `game.map.def.id`, gate count (4 / 4), zone count, `Object.values(game.map.spawns).flat().length > 40`, no page errors. Run: fails on hallowmere (no def).
- [ ] Step 2: In `map.js` move `LAYOUT/ZONES/GATES/PATHS/CHAPEL` into `export const SANDBOX = {...}` with `build(map)` calling the existing `buildCamp/buildSawmill/buildGraveyard/buildChapel` and `update(map, dt)` holding the campfire / saw / altar code. Replace global references with `this.layout`, `this.zones`, `this.gateDefs`, `this.paths`, `this.def.flagstones`. Add `~` water: blocked for movement (merged boxes, `noRay`), not forested, dark-water floor colour, never a spawn.
- [ ] Step 3: `main.js`: `const MAPS = { sandbox: SANDBOX, hallowmere: HALLOWMERE }`, pick by `?map=`, `new GameMap(this, def)`; replace `ZONES[...]` with `this.map.zones[...]`; extract `openGate(gate, free)` from `interact()`.
- [ ] Step 4: Start screen: two map buttons (current one highlighted; the other reloads with `?map=`). Title / blurb per map.
- [ ] Step 5: Run `pt/maps.mjs` (passes), `npx vite build` (passes). Commit `feat: map definitions and map selection`.

### Task 2: Hallowmere world

**Files:** `src/maps/hallowmere.js`, `src/maps/hm-kit.js`, `src/maps/hm-mill.js`, `src/maps/hm-abbey.js`.

Layout (32×32, 4 m cells, generated from rectangles; north = lake):

| Zone | Cells (i, j) | World x / z |
|---|---|---|
| Lake `~` | ellipse centre (15.5, 2.5), radii 14 × 4.2 | north edge |
| River `~` | i 1–2, j 4–27 | x −60..−52 |
| Pilgrims' Landing `p` | i 3–10, j 5–10 | x −52..−20, z −44..−20 |
| The Abbey `a` | i 12–29, j 5–12 | x −16..56, z −44..−12 |
| Mill & Weir `m` | i 3–9, j 13–25 | x −52..−24, z −12..40 |
| Hallowmere Village `v` | i 11–22, j 14–24 | x −20..28, z −8..36 |
| The Breach `b` | i 13–20, j 26–30 | x −12..20, z 40..60 |
| Gate A Rotten Palisade 750 (v) | i 16–17, j 25 | |
| Gate B Overgrown Bridge 1000 (m) | i 10, j 18–19 | |
| Gate C Abbey Gate 1250 (a) | i 17–18, j 13 | |
| Gate D Collapsed Passage 1250 (p) | i 11, j 7–8 | |

Contents (handles go on `map.hm`):
- Breach: broken crown wall along the south, watch post (Building) with the Abbot's Last Orders note (E reads it: four lines as popups), poacher camp fire, fletcher's bench. Start (4, 52).
- Village: cottages (Building), well, tavern, smithy with fletcher's bench, crossroads at (4, 14) with gibbet post + hanging cage + skeleton + crank inside (`hm.gibbet = { chain, cage, crank, x, z }`), copper line posts through the orchard.
- Mill & Weir: river water strip; weir across the river at z≈30 with sluice board + two chains + crank socket on the bank (`hm.sluice`); mill house at (−46, 4) with wheel in the river (`hm.wheel.group`), two inside wedges at the gears, one high on the outside axle (`hm.wedges[0..2]`); coil house at (−36, −6) with four copper coils (`hm.coils`); line posts from coil house → village → church (`hm.line`, array of top points).
- Abbey (as built): outdoor grounds zone `a` (cloister garth, graveyard, west walk); indoor zones `c` THE CHURCH (x −8..32, z −48..−32, 1 m block grid `CHURCH` in hm-abbey.js: bell tower NW with rope/ladder/bell `hm.bell`, chapels incl. scriptorium machete spot, nave piers/pews/rubble, rood screen, chancel altar `hm.altar = { x, z, yaw, front }`, candles `hm.candles`, roof open over the chancel) and `k` THE CRYPT (x 36..52, z −48..−32, grid `CRYPT`: maze, roots `hm.roots { group, collider, hits }`, bone wall `hm.boneWall { colliders, items, skull }`, clapper `hm.clapper { mesh, x, z, home }`); mill interior `n` (x −52..−40, z 0..12) in hm-mill.js. Doors: E Mill Door 750, F Church Doors 1000, G Crypt Stair 1000, H Charnel Door 1250 (style `door`).
- Landing: jetty over the lake, hostel, bottling house, fletcher's bench.
- Lake: glowing water plane, faint ship outline under it, `hm.lake.flare()` used at wave start.
- Machete spots: watch post, tavern, hostel, smithy (≥4).

- [ ] Step 1: Extend `pt/maps.mjs`: on hallowmere assert every `hm` handle exists, `map.machine` is a `Reliquary` placeholder or null, ≥4 machete spots, start not inside a collider (`world.isClear(start, 0.4)`), nav reaches the gibbet once gate A is open, the sluice once A+B open, the ossuary once A+C open. Screenshot each zone into a contact sheet (`pt/sheet.mjs`).
- [ ] Step 2: Build kit, then zones. Run test, inspect contact sheet, fix overlaps.
- [ ] Step 3: Commit `feat: Hallowmere map`.

### Task 3: Interact layer (shootables, hold-E, carry)

**Files:** create `src/interact.js`; modify `src/arrows.js`, `src/main.js`, `src/entities.js`, `index.html` (hold ring CSS).

Apparent-position rule: arrows fly about 1.15 m up and the camera looks down from (0, 27, 18). A target at height `y` is drawn over the ground point `z − (y − 1.15) · 18 / 27`, so a shootable is tested as a vertical cylinder (radius `r`, height up to 3 m) at that apparent point. The player hits what they see.

- [ ] Step 1: Test `pt/interact.mjs`: add a shootable at a known point, fire an arrow through it (`game.arrows.fire`), assert `hit('arrow')` called once and the arrow is refunded; melee strike next to a `melee:true` target hits it, an `arrows:false` target ignores arrows; spot with `hold: 1` completes after 1 s of `keys.KeyE`, `interrupt()` keeps progress; `pick(item)` → `player.carry` set, bow holstered, speed ≤ 0.6 × walk, `fire()` blocked, sprint blocked; `drop()` puts mesh on the ground and a pick-up spot appears.
- [ ] Step 2: Implement `Interact`; hook `arrows.update` (shootable beats world hit when nearer), `meleeStrike`, `hurtPlayer → interrupt()`, `interact()` priority: menu > lock > hold-spot press > pickup > carried drop > machine > bench > gate. Prompt chain adds `interact.prompt()`; hold spots render a ring with progress.
- [ ] Step 3: Run test, commit `feat: shootables, hold-E spots, carrying`.

### Task 4: Quest seals

**Files:** create `src/quest.js`; modify `src/audio.js`, `src/main.js`.

- Sluice: shoot `hm.gibbet.chain` → cage falls, bursts, crank spot (E: "take crank") → `crank='belt'`; at socket E "fit crank" → `'fitted'`; then hold-E 4 s "crank sluice" → `sluice=true`: board rises, chains snap, water roars, millrace particles, wheel strains (groan) while wedges remain.
- Wheel: inside wedges hold-E 2 s "hammer out wedge" each; high wedge `shootable` only. All three out + sluice → wheel turns, grind, coils arc, line crackles to the church, candles blue.
- Clapper: roots `melee:true`, 3 hits to clear (arrows stick and do nothing) → doorway collider removed. Star skull shootable (arrow or melee) → bone wall collapses → clapper spot (E: "lift clapper", carry). Bell frame spot when carrying: E "hang clapper" → `clapper='hung'`.
- Bell: rope spot E "ring bell"; bell shootable. Not hung: dull knock. Hung, not powered: deep toll + Reliquary flicker. Hung + powered: wake → Reliquary waking sequence, lake flare, `game.surge(waveCount(max(1, round)))`.
- Debug setters: `setSeal(name)` performs the end state of that seal (including giving up intermediate items); `wakeNow(surge)` sets all three and rings.

- [ ] Step 1: Test `pt/quest.mjs`: each seal alone via the real interactions (simulated arrow hits via `shootable.hit('arrow')`, hold via `keys.KeyE` + teleports), every order of the three (6 permutations via setSeal), bell before power → `awake === false` and Reliquary state back to `dormant`, full chain → `awake`, zombie count jumps by ≥ surge size (capped by spawn points), Reliquary usable (roll works), roots ignore arrows / clear after 3 melee hits, damage interrupts crank and keeps progress.
- [ ] Step 2: Implement; run; commit `feat: Hallowmere seals and waking`.

### Task 5: Reliquary

**Files:** create `src/reliquary.js`; modify `src/machine.js` (text hooks), `src/perks.js` (medieval names), `index.html` (`#oddui.relic` parchment style).

- States: `dormant` (prompt "THE RELIQUARY · cold and silent"), `flicker` (1 s), `waking` (3.5 s: spikes fly out, chains drop, core lifts and turns, windows light, candles relight blue), then the Odditron flow (`idle/roll/choose/process/ready/closing`) with: alms box clink, bow laid on altar, glyph visions on the core, petals open and bow rises, bell tolls, bow settles glowing.
- [x] Step 1: Test in `pt/quest.mjs`: dormant `use()` does nothing and costs nothing; after `wakeNow(false)` full roll → choose → take gives ×2 damage/quiver, medieval-style name (no "Mk."), panel has class `relic` and says BOON.
- [x] Step 2: Implement; run; commit `feat: the Reliquary`.

### Task 6: Debug QUEST / GATES + surge

**Files:** `src/debug.js`, `index.html`, `src/main.js`.

- QUEST section (Hallowmere only): Sluice, Wheel, Clapper, WAKE, WAKE (no surge), Machete, Reload map. GATES section (both maps): one button per gate + Open all (free, nav rebuilt).
- [x] Step 1: Test `pt/debug-quest.mjs`: click each button via DOM, assert flags / gates open / nav reaches zone / machete in slot 2.
- [x] Step 2: Implement; run; commit `feat: debug quest and gate controls`.

### Task 7: Verification

- [x] Soak both maps 60 s (`pt/soak.mjs`, `?map=hallowmere`): fps ≥ 55, no page errors.
- [x] Contact sheet of each seal's before/after and the waking.
- [x] `npx vite build` passes. Commit.
