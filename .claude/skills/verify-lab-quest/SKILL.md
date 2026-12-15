---
name: verify-lab-quest
description: Exhaustively check Anselm's laboratory quest (scripts/lab.gd, Brother Edmund) for softlocks and for the trap door, alarm, cage and pylons getting out of step, across every order of player actions. Use it whenever a change touches scripts/lab.gd, the lab's gates in scripts/maps/gates.gd, the lab's data in assets/maps/hallowmere.json, or how scripts/game.gd and scripts/edmund.gd call into Lab.
---

# Verify the lab quest

The lab quest runs from the sealed door to Edmund's death: open the door, meet him raving, give him the Lantern Stout, take Anselm's key, kill the cage's bars, unlock the cage. The bars die when five bodies touch them inside six seconds: each burns one of the five power cells on the cage's front rail, and a burnt cell relights after `CELL_BACK`. The dead walking into the bars do it, or the hunter pressing E at them with the key, at `TOUCH_DMG` a touch. Then the trap shuts the door behind the hunter, the alarm sounds, the pylons wake, the fight runs, and his death opens the door again. Tests walk one path through that. This check walks **all of them**. It runs the real `Lab` and `Gates` code headless and tries every action in every reachable state, breadth first.

## Properties

Each is one sentence on what it promises and the harm if broken.

| Name | Promise | Harm if broken |
|---|---|---|
| `TRAP_DOOR` | The lab door is open exactly when the quest state is `open`, `asking`, `told` or `done`. | The hunter is shut in for good, or the trap doesn't close. |
| `ALARM` | The alarm sounds exactly while the trap holds (`freed`, `fight`). | The alarm never stops, or the trap stays silent. |
| `CAGE` | The cage is open exactly from the freeing on (`freed`, `fight`, `done`). | Edmund walks out early, or never does. |
| `DARK_AFTER` | Once he's dead (`done`) no pylon is up. | The pylons feed a dead boss and the room never goes quiet. |
| `NEVER_WALLED_IN` | With the lab sealed and the cave shut, he is outside. | He is shut in a lab he never opened. |
| `NO_WAY_IN` | The cave is open only with him in it. | The past outside the wall lets him into the cave. |
| `TRAP_HOLDS_THE_LIGHT` | The cave is never open while the trap holds (`freed`, `fight`). | He leaves the boss fight for sixty years ago. |
| `NOTHING_FROM_THEN` | Nothing he does inside the open cave changes the quest. | The lab is solved from sixty years ago. |
| `NO_SOFTLOCK` | From every reachable state, Edmund's death can still be reached. | A save that can never finish the quest. |

## Run it

```bash
tools/bow formal lab             # about 1 s, ~3,500 states (plain `formal` checks the lantern quest too)
```

It exits 0 on `PASS`. Output goes to `.verify/formal/<time>/lab.log` plus `lab_quest.json`. The checker is `tools/formal/lab_quest.gd`, with no tools to install beyond Godot 4.7.2, the same binary `verify-bow` uses. Ignore the engine's `leaked at exit` lines.

A failure prints the property, the state it broke in, and the **shortest** action path from a fresh game, in the quest's own words:

```
FAIL: TRAP_DOOR: state done with the lab door shut
   1. monks solved     2. mill powered     3. strongbox opened   4. E at door
   5. E at item_stout  6. E at item_key    7-11. a dead man walks into the bars (x5)
  12. 1 s pass, he's by the cage          13. E at cage          14. E at cage
  15-18. 1 s pass ...                     19. Edmund turns: the fight
  20-22. he charges pylon 0/1/2           23. he dies
```

When the whole quest is unwinnable, `NO_SOFTLOCK` says so and gives the path to the furthest stage it reaches instead.

## What it models

Actions, in `_list_actions`:
- **E at a spot**, the way `Game._press_e` reaches Lab: `lab.near(pos)`, then its `use`. Spots: the door, each item in `data.items` (not the ring: nothing reads it), by the cage (with the key and live bars that's the hunter's touch, `touch_bars`), at the desk.
- **The world:** monks solved and mill powered (`lab.solved` / `lab.powered`, from `game.gd` `_lab_frame`), the strongbox opened (`lab.reveal("key")`, from LightLock), and a dead man walks into the bars (`lab.arc` at the front bars, as `_lab_frame` calls it for every live zombie while the bars are live and the lab is open).
- **The past:** he goes in and out while the door is open and the cave shut, the past comes to him inside (refused while the trap holds) and the cave opens round him, and it ends.
- **Time:** 1 s of `lab.update` with the hunter by the cage, or away from the lab.
- **The fight** (from `game.gd` and `edmund.gd`): Edmund turns (`start_fight`), only once the pylons have woken, because `OUT_WAIT` 10.6 s + `TURN_T` 4.5 s > `WAKE_AFTER` 3.6 s. Then an arrow into each lit capacitor (`lab.shot`), his charge into one (`overload(i, true)`), phase two (`burst_tanks`), phase three (`flood`). He dies (`finish`) only while no pylon feeds him, because `Edmund.on_damage` blocks harm while `lab.fed() > 0`.

Assumptions and limits (what a PASS does **not** cover):
- **Timing in the fight is coarse.** Pylon reboots, pain and the channels' cycle are kept only as "down / back soon", "in pain or not". A pass covers every *order* of fight events, not every exact timing. Before the fight, timers step exactly in 1 s ticks, so a sub-second race between two of the player's own presses isn't explored.
- **Left out of the state key** because nothing the properties depend on reads them: `solved`/`powered` once the door is open, `met` past `open`, which tanks have burst. If a change makes the logic read one of them, move it into `_key`.
- **Goo kills aren't modelled.** Edmund dying from tank goo while still fed isn't an action. Safety properties don't depend on it, and leaving it out makes `NO_SOFTLOCK` stricter.
- **The cells are keyed coarsely:** how many are lit, and the whole seconds until the next one relights. Two states with the same lit count and the same next relight but different later relights are one state, and the first one found stands for both. Arcs land only on the 1 s ticks, so several bodies inside one second, or an arc in the same frame as a relight, aren't explored apart. Which zombies reach the bars, and how often, isn't modelled at all: any number may arrive at any tick (`verify-bow` journey `lab-cells` and the measured rate there cover the real walk).
- **Not covered:** walking (whether the spots can be reached: that's `verify-bow` and `tests/test_lab.gd`), the boss AI in `edmund.gd`, sound, visuals, and `game.gd`'s debug-panel shortcuts.

## Real bug or modelling error?

On a FAIL, replay the printed path by hand against `scripts/lab.gd` before believing it:
- If every step is something a player or the game can really do in that order, it's a **real bug**. Report it with the path, and don't weaken a property to make it pass.
- If a step is impossible in the real game (a guard in `game.gd` or `edmund.gd` that `_list_actions` lacks), the **model is too loose**. Add that guard as a named method (like `_edmund_turns_after_the_pylons_wake`), list it and the code that imposes it under "What it models" here, and rerun. The repo allows no comments.
- `ERROR: Lab has variables the check doesn't know: [...]` means Lab gained state. Put each new variable in `TRACKED` (quest logic: snapshotted, and in `_key` if it changes what can happen next) or `VISUAL_ONLY` (looks and sound only). Never put logic state in `VISUAL_ONLY` to silence the error.

## When the quest changes on purpose

For any intended change:
1. Update `_place_spots` and `_list_actions` for the new interactions (new things to press E at, new calls from `game.gd`), and `TRACKED` / `VISUAL_ONLY` / `_key` for new Lab state.
2. If the stages change, update `DOOR_OPEN_IN`, `TRAPPED_IN`, `CAGE_OPEN_IN` and `STAGES`.
3. Prove the check still fails: make a scratch break in `scripts/lab.gd` and run it. These two are known to fail at the sync commit:
   - In `finish()`, stop the door reopening (`gates.open(g)`). Result: `TRAP_DOOR: state done with the lab door shut`.
   - In `give()`, accept gifts only in `"told"`. Result: `NO_SOFTLOCK ... no further than 'asking'`.
   - In `arc()`, never call `cut_power()`. Result: `NO_SOFTLOCK ... no further than 'told'`.
   Restore with `git checkout -- scripts/lab.gd`, then run again: PASS.
4. Move the sync commit below forward.

## Coverage record

| Covered | Where |
|---|---|
| `Lab`: `near`, `open_door`, `take`, `reveal`, `give`, `arc`, `cut_power`, `touch_bars`, `unlock`, `wake`, `read_last`, `fed`, `shot`, `overload`, `_trap`, `_free`, `start_fight`, `_reboot`, `burst_tanks`, `flood`, `finish`, `update` (logic parts) | `scripts/lab.gd` |
| `Gates.open`, `Gates.close` (the lab door and the cage) | `scripts/maps/gates.gd` |
| The lab's data: door, cage, items, pylons | `assets/maps/hallowmere.json` via `MapBuilder` |
| When the game calls in: `_lab_frame` (solved, powered, the dead on the bars, boss), `Edmund.on_damage`, `OUT_WAIT`/`TURN_T`, the charge and the flood | `scripts/game.gd`, `scripts/edmund.gd` |

**Sync commit: `72aef12`**, the last commit at which the verification was confirmed to describe the code above: by the cage with the key, `near()` offers "UNLOCK THE CAGE" in `asking` and `told`, and its `use` is `_try_the_key`: `touch_bars` while the bars are live, `unlock` once they are dead in `told`, and a refusal that changes no quest state in `asking`. The model presses E through `near().use`, so it takes the same three paths. `_ale_asked` and `_lamps_said` gate lines only (`VISUAL_ONLY`). The `arc()` scratch break failed there (`NO_SOFTLOCK ... no further than 'told'`) and the clean run passed (1,100 states). All three breaks last failed together at `e02b63d`.

To see whether the covered code has moved since: `git diff --stat 72aef12 -- scripts/lab.gd scripts/maps/gates.gd scripts/edmund.gd assets/maps/hallowmere.json` (and the `_lab_frame` part of `scripts/game.gd`). Only after you've confirmed the model still matches the code at a newer commit (actions, guards, tracked state), and the check passes there, replace the sync commit with that one.
