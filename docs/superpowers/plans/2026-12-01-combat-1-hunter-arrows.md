# Combat step 1: hunter, aim, iso camera, HUD basics, arrows — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** In the Hallowmere slice, the hunter walks/sprints in the isometric camera, aims with the
mouse (hip and RMB aim), shoots arrows that fly, drop past range, stick in walls/trees/ground with
the right surface, and can be walked over to pick back up; HUD shows health, stamina, ammo and the
crosshair.

**Architecture:** The look test's `main.gd` is split: `Slice` (environment, geometry, lights,
roofs, materials) becomes a reusable node; `look.tscn` keeps the look test; `game.tscn` becomes the
main scene. Gameplay classes are plain GDScript with an explicit `update(dt, …)` called from
`Game`, so headless tests can drive them frame by frame. Numbers come from the web game
(`/Users/brandon/bowhunter/src/upgrades.js` createBow, `entities.js` Player, `arrows.js`).

**Tech Stack:** Godot 4.7.1 (GDScript, Forward+, Jolt not needed yet), web exporter
(`/Users/brandon/bowhunter/src/exportslice.js`), puppeteer capture script
(scratchpad `pt/godotref.mjs`).

## Global Constraints

- Camera: isometric only — orthographic, yaw 45°, pitch 30°.
- No see-through cut-out around the hunter (`bh_fade_mode` 0).
- No points sound; sounds come in step 6.
- Look stays as the look test made it (`BhMat`).
- Godot binary: `/Applications/Godot.app/Contents/MacOS/Godot`.
- Typed GDScript: never `:=` on a value from a Dictionary/Array/JSON; declare the type.

---

## File structure

| File | Responsibility |
|---|---|
| `scripts/slice.gd` (new, from main.gd) | `class_name Slice extends Node3D`: meta, textures, environment, moon, slice meshes, sprites, lights, roofs + cut, anim materials; `material()`, `update(dt, hunter_pos)`, `set_view_globals(cam, focus)` |
| `scripts/world_grid.gd` (new) | `class_name WorldGrid`: colliders in a 4 m grid, `resolve()`, `ray_segment()`, `surface()` |
| `scripts/hunter.gd` → `scripts/hunter_rig.gd` | `class_name HunterRig extends Node3D`: rig, gait, full pose (legs toward travel, torso to aim, bow arms, reload reach, bow string/nocked arrow) |
| `scripts/player.gd` (new) | `class_name Player extends RefCounted`: control state — stamina, sprint, aim, spread/range/draw, cooldown, fire buffer, health; `update(dt, input, world)` returns a shot Dictionary or `{}` |
| `scripts/bow.gd` (new) | `class_name Bow`: `static func create() -> Dictionary` (web createBow numbers) |
| `scripts/arrows.gd` (new) | `class_name Arrows extends Node3D`: flight, stick, wobble, pickup, glints |
| `scripts/iso_camera.gd` (new) | `class_name IsoCamera extends Camera3D`: follow with aim lead, `cursor_on_plane()` |
| `scripts/hud.gd` (new) | `class_name Hud extends CanvasLayer`: bars, ammo, crosshair arcs, popups |
| `scripts/game.gd`, `game.tscn` (new) | input → Player → HunterRig/Arrows/IsoCamera/Hud; main scene |
| `scripts/look.gd`, `look.tscn` (renamed) | the look test, now on top of `Slice` |
| `tests/run.gd`, `tests/test_*.gd` (new) | headless runner + scenario tests |
| web `src/exportslice.js` | name bow/nocked/machete/slung nodes; collider surface tags |

---

### Task 1: Slice + WorldGrid extraction, look test still works

**Files:** Create `scripts/slice.gd`, `scripts/world_grid.gd`, `look.tscn`; rename `scripts/main.gd` → `scripts/look.gd`; modify `project.godot` (main scene stays look.tscn until Task 6).

**Interfaces — Produces:**
- `Slice.new()` then `add_child`; `slice.meta: Dictionary`, `slice.grid: WorldGrid`,
  `slice.material(mi: int, vc: bool, uv: bool, recv: bool) -> ShaderMaterial`,
  `slice.update(dt: float, hunter_pos: Vector3) -> void` (roofs, cut, anims),
  `slice.set_view_globals(cam: Camera3D, focus: Vector3) -> void` (bh_cam_pos, fade/aim screen+depth, fog offset for ortho).
- `WorldGrid.new(colliders: Array)`, `resolve(p: Vector3, r: float) -> Vector3`,
  `ray_segment(p0: Vector3, p1: Vector3) -> Dictionary` (`{}` or `{t, point, normal, collider}`; same maths as web `world.raySegment`: boxes and circles, y must be within 0..h),
  `surface(c: Dictionary) -> String` (`"wood" | "stone" | "metal" | "earth"`; from `c.surface` if exported, else by kind: tree/prop/building → wood, masonry/rock/stone → stone).

- [ ] Write `tests/run.gd` (SceneTree runner: loads every `res://tests/test_*.gd`, calls each `test_*` method, a method fails if it returns a non-empty String; prints `PASS`/`FAIL name · reason`, quits with exit code = failures) and `tests/test_world.gd`:

```gdscript
extends RefCounted
func test_ray_hits_box_face() -> String:
	var g := WorldGrid.new([{ "type": "box", "min": [0.0, 0.0], "max": [1.0, 1.0], "h": 2.0, "kind": "building" }])
	var h := g.ray_segment(Vector3(-2, 1, 0.5), Vector3(2, 1, 0.5))
	if h.is_empty(): return "no hit"
	if absf(h.point.x - 0.0) > 1e-4: return "hit at %s" % h.point
	if h.normal != Vector3(-1, 0, 0): return "normal %s" % h.normal
	return ""
func test_ray_passes_over_low_box() -> String:
	var g := WorldGrid.new([{ "type": "box", "min": [0.0, 0.0], "max": [1.0, 1.0], "h": 0.5, "kind": "prop" }])
	return "" if g.ray_segment(Vector3(-2, 1, 0.5), Vector3(2, 1, 0.5)).is_empty() else "hit a 0.5 m box at 1 m"
func test_ray_hits_circle() -> String:
	var g := WorldGrid.new([{ "type": "circle", "pos": [0.0, 0.0], "r": 0.5, "h": 5.0, "kind": "tree" }])
	var h := g.ray_segment(Vector3(-3, 1, 0), Vector3(3, 1, 0))
	return "" if not h.is_empty() and absf(h.point.x + 0.5) < 1e-3 else "circle miss %s" % h
func test_resolve_pushes_out() -> String:
	var g := WorldGrid.new([{ "type": "box", "min": [0.0, 0.0], "max": [1.0, 1.0], "h": 2.0, "kind": "building" }])
	var p := g.resolve(Vector3(-0.2, 0, 0.5), 0.4)
	return "" if absf(p.x + 0.4) < 1e-4 else "resolved to %s" % p
```

- [ ] Run `godot --headless --path . -s res://tests/run.gd` → FAIL (WorldGrid missing).
- [ ] Implement `world_grid.gd` (port of `world.js` grid/raySegment; `resolve` moved from look test `_collide`), `slice.gd` (everything from main.gd `_build_*`, `_material`, `_roof`, `_update_roofs`, anims, globals), `look.gd` (cameras, hunter walk, shots, using Slice).
- [ ] Run tests → PASS. Run look test shots (`--shots compare/godot` on look.tscn) and confirm the 12 images are unchanged by eye.
- [ ] Commit `refactor: Slice and WorldGrid out of the look test`.

### Task 2: Exporter names + surfaces, re-export

**Files:** web `src/exportslice.js`; re-run `godotref.mjs`.

- [ ] In the hunter export, name `p.bow.group` → `bow`, the nocked arrow → `nocked`, `p.machete` → `machete`, `p.slungBow.group` → `slung`, the bow limb → `bow_limb`; export the bow string endpoints for 'held' (`[0,0.24,-0.66]`, `[0,0.24,0.66]`) and tip `[0,-0.12,0]` in `meta.bow`.
- [ ] Collider `surface`: indoor-zone walls (`kind === 'building'` inside a zone rect with `indoor`) and masonry → `stone`; gates by style (`iron` → metal, `logs` → wood, `bramble` → wood); trees → wood; building walls → wood; rocks → stone. Floors: `meta.floors` = per 4 m cell `stone` for indoor zones and the village square paving, else `earth`.
- [ ] Re-run `node godotref.mjs`; check meta has `bow`, `floors`, colliders with `surface`.
- [ ] Commit web side `feat(export): name bow parts, tag collider surfaces`.

### Task 3: HunterRig full pose + Player control

**Files:** `scripts/hunter_rig.gd` (from hunter.gd), `scripts/player.gd`, `scripts/bow.gd`, `tests/test_player.gd`.

**Interfaces — Produces:**
- `Bow.create() -> Dictionary` with: dmg 45, speed 58, power 0.55, cooldown 0.9, aimTime 1.0, hipSpread 0.07, aimSpread 0.014, hipRange 11, aimRange 20, hipDraw 0.72, aimSlow 0.5, quiver 20, pickup 1.7, shots 1, pierce 0.
- `Player.new(bow: Dictionary)`; fields `pos: Vector3`, `vel`, `facing`, `hp`, `max_hp`, `stamina`, `exhausted`, `sprinting`, `aim`, `aim_ease`, `aim_hold`, `spread`, `range`, `draw_k`, `cool`, `cool_max`, `since_shot`, `ammo`.
- `Player.update(dt: float, input: Dictionary, grid: WorldGrid) -> Dictionary`. `input` keys: `move: Vector2` (screen-relative already turned into world x/z), `sprint: bool`, `fire_down: bool`, `fire_pressed: bool`, `aim_down: bool`, `aim_point: Vector3`. Returns `{}` or a shot `{origin_hint: "bow_tip", dir: Vector3, speed, power, dmg, range}` (origin filled by Game from the rig's bow tip).
- `HunterRig.pose(dt: float, player: Player) -> void` and `bow_tip() -> Vector3` (global).

- [ ] Write tests: stamina drains to 0 in 2.2 s of sprint and `exhausted` flips; refills after 1 s delay at 1/3.5 per s and `exhausted` clears at 0.4; aim reaches 1 after `aimTime`; spread/range/draw at aim 0 and 1 equal hip/aim values; firing needs `cool <= 0` and `ammo > 0`, sets `cool = 0.9`, decrements ammo; a click 0.2 s before nock (fire buffer 0.25 s) fires on nock; flat-target shot direction gets the `0.5·g·t` lift (g = 4.5) toward a point 15 m away.
- [ ] Run → FAIL. Implement `player.gd` as a port of `entities.js` Player.update/fire (minus machine lock, gestures, carrying, melee — melee is step 2) and `hunter_rig.gd` pose from `animate()` (legs, legYaw, hip turn, torso pitch/yaw, bow arms hip/aim, reload reach, string draw with release wobble, nocked arrow visible when ready).
- [ ] Run → PASS. Commit `feat: hunter control and pose (bow)`.

### Task 4: Arrows

**Files:** `scripts/arrows.gd`, `tests/test_arrows.gd`.

**Interfaces — Produces:** `Arrows.new(slice: Slice)`; `fire(origin: Vector3, dir: Vector3, shot: Dictionary, recoverable := true)`; `update(dt: float, grid: WorldGrid) -> Array` (landing events `{kind: "world"|"ground", surface: String, point: Vector3}` for sound/fx later); `update_pickup(dt, player: Player) -> int` (arrows collected); `flying: Array`, `stuck: Array`.

- [ ] Tests: gravity 4.5 until `travel > range`, then horizontal ×e^(−1.6·dt) and gravity ×6; an arrow fired at a wall 6 m away sticks at the wall face with depth `0.16 + 0.22·power` and reports surface `wood`/`stone` from the collider; an arrow hitting the ground sticks with depth `0.22 + 0.25·power`; stone colliders (rocks) bounce (max 2 bounces); walking within 1.7 m of a stuck arrow below 2.6 m collects it when the quiver has space and not when full; arrows older than 4 s or out of bounds vanish.
- [ ] Run → FAIL. Implement (arrow ArrayMesh: tip cone + shaft + two fletches with vertex colours, BhMat lambert flat vc; trail quad; stick wobble 0.45 s; glints as additive billboard sprites on recoverable arrows; collected arrows zip to the hip).
- [ ] Run → PASS. Commit `feat: arrows fly, stick, get picked up`.

### Task 5: IsoCamera + Hud

**Files:** `scripts/iso_camera.gd`, `scripts/hud.gd`, `tests/test_camera.gd`.

**Interfaces — Produces:** `IsoCamera.follow(dt: float, focus: Vector3, aim_point: Vector3, aim_ease: float)` — lead `min(dist, 12 + 14e)·(0.22 + 0.33e)` toward the cursor, lerp rate `6 − 3e`, size `18.6·(1 + 0.14e)`; `cursor_on_plane(screen: Vector2, y: float) -> Vector3`. `Hud.update(player: Player, cam: IsoCamera, aim_point: Vector3)`; `Hud.popup(text: String, big := false)`.

- [ ] Test: `cursor_on_plane` of the screen centre is the camera's look-at point moved to height y along the view ray; a point projected with `unproject_position` and unprojected again lands within 1 cm.
- [ ] Implement camera and HUD (health bar, stamina bar with exhausted/full states, ammo `n / quiver`, crosshair arcs: four brackets whose radius is the spread cone at the cursor, rotate from diagonals to cardinals with aim, grey when reloading, orange dashed out of range, gold when locked; popups rise and fade). Fonts/colours from web `index.html`.
- [ ] Commit `feat: iso camera with aim lead, HUD basics`.

### Task 6: Game scene, playable, verified

**Files:** `scripts/game.gd`, `game.tscn`, `project.godot` (main scene → game.tscn).

- [ ] Wire: mouse/keys → input Dictionary (WASD screen-relative through the camera basis, Shift, LMB down/pressed, RMB), `Player.update` → if shot: `Arrows.fire(rig.bow_tip(), …)`; `HunterRig.pose`; `Arrows.update`, `update_pickup`; `IsoCamera.follow`; `Slice.update` + `set_view_globals`; `Hud.update`. Escape releases the mouse; the cursor is hidden over the game.
- [ ] Add a `--play-test` user arg scenario for headless: fire 10 arrows at a wall and the ground from fixed spots, walk over them, assert ammo back to 20.
- [ ] Run all tests headless → PASS. Run the game windowed, take 3 screenshots (hip shot in flight, aimed crosshair, arrows stuck in a wall) and check them.
- [ ] Commit `feat: playable hunter and bow in the iso slice`.

## Self-review notes
- Spec "Hunter" and "Arrows" sections are covered by Tasks 3–4; camera lead by Task 5; HUD basics
  by Task 5 (wave/points HUD lands with waves in step 2). Machete, zombies, flesh hits, pinning
  are step 2/3 plans. Surface tags (needed for sounds in step 6) land now in Task 2 so arrows can
  report them.
