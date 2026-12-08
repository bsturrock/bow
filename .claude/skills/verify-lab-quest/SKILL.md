---
name: verify-lab-quest
description: Exhaustively check Anselm's laboratory quest (scripts/lab.gd, Brother Edmund) for softlocks and for the trap door, alarm, cage and pylons getting out of step, across every order of player actions. Use it whenever a change touches scripts/lab.gd, the lab's gates in scripts/maps/gates.gd, the lab's data in assets/maps/hallowmere.json, or how scripts/game.gd and scripts/edmund.gd call into Lab.
---

# Verify the lab quest

The lab quest runs from the sealed door to Edmund's death: open the door, meet him raving, give him the Lantern Stout, throw the cage's breaker, take Anselm's key, unlock the cage. Then the trap shuts the door behind the hunter, the alarm sounds, the pylons wake, the fight runs, and his death opens the door again. Tests walk one path through that. This check walks **all of them**. It runs the real `Lab` and `Gates` code headless and tries every action in every reachable state, breadth first.

## Properties

Each is one sentence on what it promises and the harm if broken.

| Name | Promise | Harm if broken |
|---|---|---|
| `TRAP_DOOR` | The lab door is open exactly when the quest state is `open`, `asking`, `told` or `done`. | The hunter is shut in for good, or the trap doesn't close. |
| `ALARM` | The alarm sounds exactly while the trap holds (`freed`, `fight`). | The alarm never stops, or the trap stays silent. |
| `CAGE` | The cage is open exactly from the freeing on (`freed`, `fight`, `done`). | Edmund walks out early, or never does. |
| `DARK_AFTER` | Once he's dead (`done`) no pylon is up. | The pylons feed a dead boss and the room never goes quiet. |
| `NO_SOFTLOCK` | From every reachable state, Edmund's death can still be reached. | A save that can never finish the quest. |

## Run it

```bash
tools/bow formal                 # one breaker wiring, about 50 s, ~45,500 states
tools/bow formal --wirings 24    # every wiring, about 20 min (breaker changes only)
```

It exits 0 on `PASS`. Output goes to `.verify/formal/<time>/stdout.log` plus `lab_quest.json`. The checker is `tools/formal/lab_quest.gd`, with no tools to install beyond Godot 4.7.2, the same binary `verify-bow` uses. Ignore the engine's `leaked at exit` lines.

A failure prints the property, the state it broke in, and the **shortest** action path from a fresh game, in the quest's own words:

```
FAIL (wiring tanks,font,cage,hub, seed 0): TRAP_DOOR: state done with the lab door shut
   1. monks solved     2. mill powered     3. strongbox opened   4. E at door
   5. E at item_stout  6. E at item_key    7. E at breaker_2     8. 1 s pass, he's by the cage
   9. E at cage       10. E at cage       11-14. 1 s pass ...   15. Edmund turns: the fight
  16-18. he charges pylon 0/1/2           19. he dies
```

When the whole quest is unwinnable, `NO_SOFTLOCK` says so and gives the path to the furthest stage it reaches instead.

## What it models

Actions, in `_list_actions`:
- **E at a spot**, the way `Game._press_e` reaches Lab: `lab.near(pos)`, then its `use`. Spots: the door, each item in `data.items` (not the ring: nothing reads it), each breaker in `data.breakers`, by the cage, at the desk.
- **The world:** monks solved and mill powered (`lab.solved` / `lab.powered`, from `game.gd` `_lab_frame`), and the strongbox opened (`lab.reveal("key")`, from LightLock).
- **Time:** 1 s of `lab.update` with the hunter by the cage, or away from the lab.
- **The fight** (from `game.gd` and `edmund.gd`): Edmund turns (`start_fight`), only once the pylons have woken, because `OUT_WAIT` 10.6 s + `TURN_T` 4.5 s > `WAKE_AFTER` 3.6 s. Then an arrow into each lit capacitor (`lab.shot`), his charge into one (`overload(i, true)`), phase two (`burst_tanks`), phase three (`flood`). He dies (`finish`) only while no pylon feeds him, because `Edmund.on_damage` blocks harm while `lab.fed() > 0`.

Assumptions and limits (what a PASS does **not** cover):
- **Timing in the fight is coarse.** Pylon reboots, pain and the channels' cycle are kept only as "down / back soon", "in pain or not". A pass covers every *order* of fight events, not every exact timing. Before the fight, timers step exactly in 1 s ticks, so a sub-second race between two of the player's own presses isn't explored.
- **Left out of the state key** because nothing the properties depend on reads them: `solved`/`powered` once the door is open, `met` past `open`, which tanks have burst. If a change makes the logic read one of them, move it into `_key`.
- **Goo kills aren't modelled.** Edmund dying from tank goo while still fed isn't an action. Safety properties don't depend on it, and leaving it out makes `NO_SOFTLOCK` stricter.
- **The default run checks one breaker wiring.** Lab's logic depends on the load a breaker feeds, not on its number, so every wiring gives the same state graph relabelled. `--wirings 24` confirms that; it wasn't run at the sync commit (see below).
- **Not covered:** walking (whether the spots can be reached: that's `verify-bow` and `tests/test_lab.gd`), the boss AI in `edmund.gd`, sound, visuals, and `game.gd`'s debug-panel shortcuts.

## Real bug or modelling error?

On a FAIL, replay the printed path by hand against `scripts/lab.gd` before believing it:
- If every step is something a player or the game can really do in that order, it's a **real bug**. Report it with the path, and don't weaken a property to make it pass.
- If a step is impossible in the real game (a guard in `game.gd` or `edmund.gd` that `_list_actions` lacks), the **model is too loose**. Add that guard as a named method (like `_edmund_turns_after_the_pylons_wake`), list it and the code that imposes it under "What it models" here, and rerun. The repo allows no comments.
- `ERROR: Lab has variables the check doesn't know: [...]` means Lab gained state. Put each new variable in `TRACKED` (quest logic: snapshotted, and in `_key` if it changes what can happen next) or `VISUAL_ONLY` (looks and sound only). Never put logic state in `VISUAL_ONLY` to silence the error.

## When the quest changes on purpose

The breakers are being redesigned (user, 2026-12-08: they "don't fit the vibe"). When that lands, or for any other intended change:
1. Update `_place_spots` and `_list_actions` for the new interactions (new things to press E at, new calls from `game.gd`), and `TRACKED` / `VISUAL_ONLY` / `_key` for new Lab state. Drop `--wirings` if the wiring goes away (with no `data.breakers`, it already runs one pass).
2. If the stages change, update `DOOR_OPEN_IN`, `TRAPPED_IN`, `CAGE_OPEN_IN` and `STAGES`.
3. Prove the check still fails: make a scratch break in `scripts/lab.gd` and run it. These two are known to fail at the sync commit:
   - In `finish()`, stop the door reopening (`gates.open(g)`). Result: `TRAP_DOOR: state done with the lab door shut`.
   - In `give()`, accept gifts only in `"told"`. Result: `NO_SOFTLOCK ... no further than 'asking'`.
   Restore with `git checkout -- scripts/lab.gd`, then run again: PASS.
4. Move the sync commit below forward.

## Coverage record

| Covered | Where |
|---|---|
| `Lab`: `near`, `open_door`, `take`, `reveal`, `give`, `throw`, `_harm`, `cut_power`, `touch_bars`, `unlock`, `wake`, `read_last`, `fed`, `shot`, `overload`, `_trap`, `_free`, `start_fight`, `_reboot`, `burst_tanks`, `flood`, `finish`, `update` (logic parts) | `scripts/lab.gd` |
| `Gates.open`, `Gates.close` (the lab door and the cage) | `scripts/maps/gates.gd` |
| The lab's data: door, cage, items, breakers, pylons | `assets/maps/hallowmere.json` via `MapBuilder` |
| When the game calls in: `_lab_frame` (solved, powered, boss), `Edmund.on_damage`, `OUT_WAIT`/`TURN_T`, the charge and the flood | `scripts/game.gd`, `scripts/edmund.gd` |

**Sync commit: `95c9321`**, the last commit at which the verification was confirmed to describe the code above. `scripts/lab.gd` last changed there (comments removed), its logic in `6d28996`.

To see whether the covered code has moved since: `git diff --stat 95c9321 -- scripts/lab.gd scripts/maps/gates.gd scripts/edmund.gd assets/maps/hallowmere.json` (and the `_lab_frame` part of `scripts/game.gd`). Only after you've confirmed the model still matches the code at a newer commit (actions, guards, tracked state), and the check passes there, replace the sync commit with that one.
