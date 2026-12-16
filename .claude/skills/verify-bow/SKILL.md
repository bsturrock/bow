---
name: verify-bow
description: Drive Bowhunter (the Godot 4.7 isometric zombie game in Z:\brand\godot\bow) the way a player does, with real key and mouse input, and capture proof (screenshots, a step log, a pass/fail result). Use it to prove a gameplay change works in the real game, not just in unit tests: walking, E prompts, gates, shooting, weapon switching, menus, quests.
---

# Verify Bowhunter

Bowhunter is a single-player Godot game. Players touch it with WASD, Shift, the mouse (aim, shoot, wheel) and keys (E use, F offer, 1/2/Q weapons, N next wave, Esc pause, backtick debug panel). The verification harness plays **journeys**: JSON lists of steps that press those keys and click that mouse through `Input.parse_input_event`, so the game reads them on its own input path. Expectations are GDScript expressions evaluated on the `Game` node (`scripts/game.gd`).

Everything goes through the repo CLI, `tools/bow` (`tools/bow help` for the rest):

```bash
tools/bow doctor                         # is this machine ready to drive the game?
tools/bow journeys                       # list the journeys
tools/bow drive <journey> [--headless] [-- <game args>]
tools/bow test [name_filter]             # the unit tests (tests/run.gd)
tools/bow soak [secs] [area] [shoot] [lit] [--do "<debug action>"]   # waves back to back, counts script errors; lit keeps a carried lantern burning
tools/bow cleanup                        # kill Godot instances the CLI started
```

Each command exits 0 on pass.

## The user plays while you work

The user often has their own build of the game open. **A windowed run steals focus from their game.** `doctor` reports a `Bowhunter` Godot window that this script did not start, and `drive` refuses to open a window while one exists. Then drive with `--headless` (everything but screenshots works) and leave windowed proof for later. Never close or kill their game.

## Launch

There is no server. Each `drive` starts its own Godot, loads `game.tscn` (Hallowmere, the default map), plays the journey, writes evidence and quits. The game is ready when `player` and `hud` exist on the Game node. `drive.gd` waits for that, then 30 frames for shaders.

- On a fresh checkout, or after assets change: `tools/bow import` (headless `--import`, about a minute).
- Windowed runs are 1280×800 at `--fixed-fps 60`. Headless runs size the root viewport to 1280×800, so GUI clicks land where they would on screen.
- Game args after `--` reach `game.gd`, e.g. `drive buy-gate -- --map slice`. Don't pass the game's demo flags (`--smithy`, `--tour`...): they take over the game and ignore input.

## Doctor

`tools/bow doctor` is read-only. It checks the Godot binary and its version (4.7.2), that the project is imported, the commit (and whether `scripts/` or `assets/` have uncommitted changes, which the run will include), whether the user's game is open, and whether stray verification instances are still running. Run it first, and again whenever a run behaves strangely.

## Drive

A journey is `.claude/skills/verify-bow/journeys/<name>.json`: `{ "feature": "...", "timeout": secs, "steps": [...] }`. Each step has `"do"` and an optional `"label"`. A failing step aborts the journey unless it has `"fatal": false`.

| do | fields | what it does |
|---|---|---|
| `press` | `key` | taps a key: W A S D E F Q N R X I 1-6 SHIFT ESCAPE ENTER BACKTICK UP DOWN LEFT RIGHT |
| `hold` | `keys`, `secs` | holds keys down for a while |
| `walk_to` | `x`, `z` or `expr` (a Vector3), `within`, `timeout`, `sprint` | steers with WASD (the nearest of 8 screen directions) until within reach; fails if stuck 1.5 s |
| `aim_at` | `x`,`y`,`z` or `expr` (a Vector3) | moves the mouse onto a world point |
| `click` | `button` (1 left, 2 right, 4/5 wheel), `x`,`y` screen or `world: [x,y,z]` | a mouse click |
| `mouse_down`, `mouse_up` | `button` | holds a mouse button where the mouse is, and lets it go (2 held is the aim) |
| `click_button` | `text` | clicks the visible GUI Button whose text starts with `text` (debug panel, pause menu), scrolling it into view |
| `fire_until` | `until`, `aim`, `every`, `timeout` | left-clicks at `aim` (re-evaluated each shot) until `until` holds |
| `wait` | `secs` | game time (with `--fixed-fps 60`, independent of the wall clock) |
| `wait_until` | `expr`, `timeout` | waits for an expression to be true |
| `expect` | `expr` | an assertion: must evaluate to the bool `true` |
| `steady` | `expr`, `secs`, `within` | an assertion: read every frame for `secs`, the number never spreads wider than `within` |
| `note` | `expr` | logs a value |
| `stage` | `expr` | calls into the game directly to set up a precondition. Logged as `STAGED (not proof)` |
| `shot` | `name` | a screenshot (skipped headless) |
| `film` | `name`, `frames`, `every`, `cols`, `size`, `keys` (held meanwhile), `x`,`y`,`z` or `expr` (else the hunter) | a strip of frames cropped round him, as one PNG (headless only passes the time) |

Expressions are Godot `Expression`s with the Game node as `self`: `player.pos`, `player.weapon`, `player.ammo`, `combat.points`, `combat.stats.kills`, `gates.list[0].open`, `gates.near(player.pos).name`, `horde.zombies`, `quests.keyed.smithy.has`, `pause_menu.visible`, `get_tree().paused`. `and`/`or` do **not** short-circuit, so guard indexes with state that persists (e.g. `combat.stats.kills`), not `list.is_empty() or list[0]...`.

Preconditions a player could set themselves go through the debug panel (backtick, then `click_button` on `God mode`, `Hold waves`, `+5000 pts`, `Open gates`, `Walker`...). That's a user path, so it counts. Use `stage` only for what no player could do, and never let a `stage` step stand in for the behaviour under test.

Read [features/README.md](features/README.md) before writing a journey. It lists each feature, its entry points and the journey that proves it.

## Evidence

Each run writes `.verify/<journey>/<YYYYMMDD-HHMMSS>/` (gitignored, kept by cleanup):

- `journey.log`: every step with game time, each expectation's result, staged steps marked.
- `result.json`: `pass`, `failures`, `script_errors`, `aborted`, `display` (headless or windows), `commit`.
- `stdout.log`: the engine's own output (script errors land here).
- `*.png`: screenshots from `shot` steps (windowed runs only).

Proof standards:
- Drive the real player path (keys, mouse, the E prompt), not the game's own demo functions. The `--smithy`/`--tour`/`--shrine` demos call quest functions directly (`quests.near(...).use.call()`); they're good for screenshots and smoke runs, not proof of input.
- Assert the state before and after the action (`gates.list[0].open` false, then true), and a second observable effect (points spent, the hunter walking through where the gate stood).
- Any `SCRIPT ERROR` fails the run (`script_errors` > 0), even when every expectation held.
- A visual change needs a windowed run and a look at the PNGs. Headless proves logic only.
- Report the run directory, `result.json` and the screenshots you looked at.

## Cleanup

`tools/bow cleanup` force-kills only the PIDs that `tools/bow` recorded in `.verify/.pids` when it started them. It never kills by process name, so the user's game is safe. It deletes no evidence. A finished `drive` removes its own PID. Cleanup is for runs you interrupted.

## Gotchas

- **Godot segfaults on quit** (exit 139 after `RESULT`), in the game's own demos too. The verdict is `result.json`, never Godot's exit code. `tools/bow` already reads it.
- `walk_to` goes in a straight line. Route around props with waypoints. The campfire at (2, 48) sits on the line from the start (2, 53) north to the Barricade.
- The quiver starts full (`player.ammo` 50).
- Waves start after the intro line. Click `Hold waves` and `God mode` first unless the journey is about waves.
- Held keys are pressed again every frame because the engine releases keys when the window loses focus.
- In a window the game polls the OS cursor, so a windowed run warps the real mouse pointer to each aim and click. Don't touch the mouse while one runs. Headless runs leave it alone.
- Points and kills are global: start journeys from a fresh launch (every `drive` is one) and assert exact values.
- The map is `assets/maps/hallowmere.json`: world x/z = `origin + cell * (col,row)`, cell 4 m, origin (-64, -80). Gates and their `at` positions are listed there.

## Helpers

- `tools/verify/drive.gd`: the journey player (`godot --path . -s res://tools/verify/drive.gd -- --journey <abs path> --out <abs dir> [game args]`). Add step kinds there when a journey needs one.
