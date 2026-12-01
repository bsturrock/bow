# Combat step 2: zombies, nav, waves, melee, damage, death — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Waves of the five zombie variants rise in the slice, path to the hunter through doors,
lunge and hurt him; arrows and the machete wound and kill them (head ×2.6, body ×1, limbs ×0.55);
the HUD shows wave, points, slots; the hunter can die and restart. Walkers, brutes and hulks move
with the user's Mixamo zombie clips retargeted onto the box rig.

**Architecture:** The web exporter also writes `zombies.glb` (8 random zombie looks, box rig with
`P_`/`M_` names) and zombie rig/spawn meta. A bake tool turns the Mixamo FBX clips into per-part
rotation curves for that rig (`assets/anims/zombie_clips.json`). Gameplay stays plain GDScript
driven by `Game`: `Nav` (flow field), `Zombie` (one body: AI + pose), `Horde` (all zombies: spawn,
separation, hits, waves), `Melee`. Ragdolls are step 3 — a killed zombie topples (scripted fall)
and sinks.

**Tech Stack:** Godot 4.7.1 GDScript, `FBXDocument` for the bake, web exporter + puppeteer.

## Global Constraints

- Camera isometric only; no see-through cut-out; look via `BhMat`.
- No points sound (sounds are step 6).
- Numbers from the web game (`entities.js` VARIANTS/Zombie, `main.js` waves/combat, `nav.js`).
- Mixamo source FBX stay out of git (`assets/src/`, gitignored); only baked curves are committed.
- Commit after every task.

## File structure

| File | Responsibility |
|---|---|
| web `src/exportslice.js` | + `zombies.glb` looks, `meta.zombie` (rig defs, colors), `meta.spawns`; no frozen zombies in the slice |
| `tools/bake_zombie_clips.gd` | FBX → retargeted clips JSON (run headless) |
| `scripts/retarget.gd` | `class_name Retarget`: bone directions → box-rig local rotations (pure maths, tested) |
| `scripts/zombie_clips.gd` | `class_name ZombieClips`: load JSON, sample a clip at time t with stride scale |
| `scripts/nav.gd` | `class_name Nav`: 1 m flow field (port of nav.js) |
| `scripts/world_grid.gd` | + `steer()`, `wall_between()` |
| `scripts/zombie.gd` | `class_name Zombie extends Node3D`: variant stats, rise, chase, attack, stagger, pose, hit boxes, death fall |
| `scripts/horde.gd` | `class_name Horde extends Node3D`: zombies list, spawning, waves, recycle, flesh ray query, corpses |
| `scripts/melee.gd` | `class_name Melee`: machete stats, reach/arc, strike |
| `scripts/player.gd`, `hunter_rig.gd` | + weapon slots, switch, machete swing + pose, hurt/death |
| `scripts/hud.gd` | + wave, points, +N pops, slots, hurt flash, death screen |
| `scripts/game.gd` | wiring, restart, demo |

### Task 1: Export zombies, spawns; clean slice

- [x] `exportslice.js`: build 8 zombies with `new Zombie(game, 0, 0, false, 'walker')`, reset scale to 1 and pose to rest, name root `Z<k>`, pivots/meshes `P_`/`M_`, export as one `zombies.glb` (materials as `BH<n>`). `meta.zombie = { parts: ZOMBIE.parts (name, parent, joint, size, offset, mass, cone, twist, head, vital, limb, arm, leg), leg: 0.93, radius: 0.36 }`. `meta.spawns = [[x, z], …]` for every unlocked zone's spawn inside BOX. `meta.box` already there.
- [x] `godotref.mjs`: stop spawning the three frozen zombies (their meshes went into slice.glb).
- [x] Godot `Slice`: `grid.bounds` = meta.box. Re-export, check `zombies.glb` loads with 8 roots and 10 pivots each.
- [x] Commit web + Godot.

### Task 2: Mixamo clips onto the box rig

**Interfaces:** `Retarget.fix(part_dir, bone_rest_dir) -> Basis`, `Retarget.follow(bone_pose, bone_rest, fix) -> Basis` (part follows its bone's rotation away from the T-pose rest), `Retarget.torso(hips, neck, shoulder_line, hip_line) -> Basis`, `Retarget.local(parent_world, world) -> Quaternion`, `Retarget.hip_height(torso_world, legs, thigh, shin, lift) -> float`; `ZombieClips.load_file(path)`, `clips.sample(name, t, stride) -> { q: Array[Quaternion] (parts order), hip: Vector3 }`, `clips.info(name) -> { length, speed (m/s at scale 1), loop, hit (s from window start, attacks) }`.

- [x] Tests: rest pose gives the fix; T-pose arm swung forward points +z palm down; torso upright = identity, lean = +x rotation, twist blends hips; local under parent; hip height from straight / bent legs; sampler interpolates, wraps, clamps, stride widens leg swing.
- [x] Bake: for each FBX in `assets/src/mixamo`, sample the skeleton at 30 fps (bone global poses), hips xz removed (in place), hip height → `drop` scaled to leg 0.93, root speed from the hips' z drift, attacks' `hit` = frame of fastest hand. Names: `walk_a` (Zombie Walk), `walk_b` (Walking), `walk_c` (Walking (1)), `attack_a` (Zombie Attack), `attack_b` (Zombie Punching).
- [x] Visual: `tools/clip_view.gd` (windowed) renders a zombie playing each clip at 6 phases; check the sheet.
- [ ] Commit (`assets/anims/zombie_clips.json`, tools, scripts, tests; `.gitignore` gets `assets/src/`).

### Task 3: Nav and steering

- [x] Tests: flow field routes around a wall through its gap; `dir_to` never cuts a corner; unreachable cells return false; `steer` turns away from a post; `wall_between` true through a building wall, false through a prop.
- [x] Port `nav.js` (cell 1 m, clearR 0.3, edges by `ray_segment` at y 0.3, BFS on the hunter's cell, 8-way descent with no corner cutting, `dist_at`) and `world.steer` / `wallBetween` (building walls/sills and stone 2 m and up block; graves don't).
- [x] Commit.

### Task 4: Zombie

**Interfaces:** `Zombie.new(look: Node3D, meta_zombie: Dictionary, clips: ZombieClips, variant: String, hp: float, pos: Vector3, rise: bool)`; `update(dt, ctx)` where ctx = `{ player: Player, grid: WorldGrid, nav: Nav, others: Array, hurt_player: Callable }`; `hit_boxes() -> Array` of `{ part, xform: Transform3D, half: Vector3 }`; `ray(p0, p1) -> Dictionary` (`{ dist, point, normal, part }`); `hurt(dir, power)`; `die(dir, power)`; fields `alive`, `hp`, `variant`, `lost`.

- [x] Tests: a walker 10 m away on open ground reaches attack range in about distance / speed; once in reach and in sight it hurts the hunter every 1.0 s for `dmg`; a wall between stops the swipe; stagger slows it to 10%; rising takes 1.5 s and it can't attack meanwhile; `ray` hits the head box and reports part `head`.
- [x] Implement: VARIANTS table, scale, speeds, rise from below ground, steering (flow field beyond 3 m or out of sight, direct within 2.2 m), separation from others, face target, attack timer (1.0 s, damage at the clip's hit frame), pose: walk clip (walker/brute/hulk, stride-scaled, phase by distance) or web procedural gait (jogger/runner), attack clip blended over the pose, rise claw pose, head sway, stagger lean.
  Walks advance by distance over the baked planted-foot speed (time-warp, foot stays put) and the hips
  settle so the lower sole is on the ground. Lurch/limp clips: walkers only, capped at ~0.85 m/s
  (rate ≤ 2.4, no stride widening); brutes and hulks use the hunched shuffle (rate ≤ 2, stride ≤ 1.35).
  The blow lands 0.45 s into the swing; out of reach + 0.5 m by then dodges it; a hit during the
  wind-up spoils the swing.
- [x] Commit.

### Task 5: Combat — arrows, machete, hurting the hunter, death

- [x] Tests: body arrow 45 dmg, head ×2.6 (kills a 90 hp walker), limb ×0.55; arrow sticks to the part and stays with the zombie; after the kill the arrow can be picked up; machete 60 dmg to up to 2 zombies in a 1.1 rad arc within 2 m, not through walls; switching weapons takes 0.35 s; the hunter dies at 0 hp and can't act.
- [x] Implement: `Arrows` flesh hook (Horde ray query) + stick-to-part + live flag; `Player` slots (1 bow, 2 machete, Q/wheel switch), melee swing timing (0.72 s, hit at 0.42), `HunterRig` machete pose (web `meleePose`) and slung bow; `Game.hurt_player` (knockback 5, shake, red flash), death topple + "YOU DIED" + R restart; kill = points (hit 10 / kill 60 / head 100), popups (KILL, HEADSHOT), scripted fall + 6 s then sink; aim assist (cursor within 38 px of a torso snaps the aim point to it).
- [x] Commit.

Notes: rules live in `Combat` (damage multipliers, points, popups, melee strike, `ray_zombies`, aim assist /
cursor-on-zombie) so Game stays wiring; `Melee` holds the weapon table and the reach/arc test. Bow `pierce`
is honoured (the arrow goes on through, ignoring that body). Arrows in a zombie ride its part mesh and can be
pulled out once it is dead, until the body sinks. The machete is in slot 2 from the start until pickups
exist. Hunter death: topple about the feet + 1.2 s slow motion, YOU DIED after 1.6 s. `--combat <dir>`
windowed demo: walkers, aimed headshot, machete cleanup, overrun.

### Task 6: Waves, HUD, playable

- [x] Tests: wave counts 6, 9, 13…; HP 90 + 25(r−1); spawns only 11–48 m away and reachable; max alive; a wave ends when all are dead; break 30 s, N calls the next wave; lost zombies (> 64 m path for 8 s) are recycled.
- [x] Implement in `Horde`; HUD wave number + sub line, points, +N pops, slot boxes; first wave after 8 s.
- [x] Windowed demo `--shots`: wave 1 rising, a horde closing in (iso), a headshot kill, machete swing, death screen. Check 60 fps with 30 zombies (`--horde-perf`).
- [x] Commit, push to origin.

Notes: `Horde` (Node3D) owns the zombies, the flow field and the wave state; Game drains its events into
WAVE N / WAVE CLEARED popups. Wave HUD: number top centre, "FIRST/NEXT WAVE IN n · N TO CALL IT" or
"n LEFT". Demos: `--waves <dir>` (break, wave 1 called, risers, closing in), `--combat <dir>` (headshot,
machete, death), `--horde-perf`: 30 zombies on the hunter hold 60 fps (vsync), worst frame 19 ms on an M2.
Surge (Hallowmere's waking) left for the quest stage.
