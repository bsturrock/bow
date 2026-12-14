---
name: verify-lantern-quest
description: Exhaustively check the Drowned Lantern quest (scripts/lantern.gd, the Reeve's Way zones in scripts/lantern_zones.gd) for softlocks, a hunter stranded below ground, lost items and a dishonest round or hook, across every order of player actions. Use it whenever a change touches scripts/lantern.gd, scripts/lantern_zones.gd, or how scripts/game.gd calls into Lantern.
---

# Verify the lantern quest

The quest runs from the inn's empty hook to the morning after Feast Night: take the rope off the strand's capstan, lower it down the well, climb down, take the drowned lantern, wake it in the lit pool, carry it lit through the Reeve's Way (whose bricked arch, rubble falls and strongroom door stand only in the present), take the chest, climb out by the reeve's hatch, put the chest back in the hostel, catch the lamps of the round in order at night, hang the lantern. The light burns `Lantern.BURN` seconds and water relights it. Drawing the bow puts it out and on his belt. This check drives the real `Lantern` through `near().use` in every order, breadth first, on a village built from `LanternZones`.

## Properties

| Name | Promise | Harm if broken |
|---|---|---|
| `NO_SOFTLOCK` | From every reachable state the morning after (`done()`) can be reached. | A save that can never finish. |
| `ALWAYS_A_WAY_UP` | From every reachable state the hunter can get back above ground. | Stranded below with a dead light. |
| `NEVER_LOST` | Rope, light, hatch and Feast Night only move forward: the light goes from the pool to the lantern to the hunter and never back. The chest is on its table or carried until it is put back in the hostel, and stays there from then on. The lantern never goes back in the water: in hand or on his belt it stays with him, and it is on the hook only from Feast Night on. | An item gone for good, a stage undone. |
| `ROUND_IS_HONEST` | Before Feast Night, lamps burn only while the lantern is lit, and the lamps caught are the first `round`, in order, as the events told it. | Lamps the look and the machine disagree on. |
| `LIGHT_IS_ONE` | The lantern never burns while its light is still in the pool. | The pool skipped, the arch opened without it. |
| `BOW_PUTS_IT_OUT` | A stowed lantern holds no fuel and no light. | A light saved by swapping weapons. |
| `HUNG_FOR_GOOD` | Once hung, the lantern never comes off its hook, and its light is the hunter's from the morning after on, not before. | The lantern carried again, or the gift never given. |
| `HOOK_IS_HONEST` | Feast Night starts only with the chest returned and every lamp caught. | The ending without the work. |
| `CLOSED`, `PLACE` | Every fact stays in its set in `Lantern.FACTS`; the lantern's `place` agrees with the zone the hunter is in. | A state the looks can't draw. |

## Run it

```bash
tools/bow formal lantern        # about 3 s, ~6,400 states
tools/bow formal                # the lab, then the lantern
```

Output: `.verify/formal/<time>/lantern.log` and `lantern_quest.json`. A failure prints the property and the shortest action path from a fresh game.

## What it models

- **The world** is `LanternZones.ZONES` and `WAYS`: the village, the cistern, three tunnel pockets, the strongroom, the attic, and the cave where the lab is today. The cave (`past_only`) is there only while a light burns, never because the quest is done; when the light ends in it he is back in the village. Each other way is passable while the lantern is lit or the quest is done (`LanternZones.passable`). Nothing else opens the bricked arch. The cistern's only water is the pool. Every zone but the attic has water to dip at. The model lays each zone's spots out on a line far from the next zone's, so `near()` at a spot answers for that spot alone. Three lamps.
- **Actions:** E at every spot, lamp and water of the hunter's zone, walking each passable way, drawing the bow or the blade anywhere (`Lantern.hold`), 15 s passing (`update`), night falling and breaking, rain starting and stopping, and, once the light is his, the Drowned Light opening and closing the past. Climbs move the hunter by the `climbed` event's `to` spot.
- **Limits:** only the 15 s tick spends fuel, so every other action is instant. Whether the real distances fit in one burn (the round, the tunnel) is the level's to prove, with its journeys. Sights and lines (`seen`) are left out of the state key.

## Teeth

Each of these fails with a readable path. Restore with `git checkout --`.
- `LanternZones.passable`: keep the bricked arch shut when lit. Result: `NO_SOFTLOCK: the morning after can't be reached at all ... (in the village)`.
- `Lantern.dip`: drop `fuel = BURN`. Result: `NO_SOFTLOCK: the morning after can't be reached at all ... (in the cistern)`. Keep it for the first dip only: `ALWAYS_A_WAY_UP: ... (in the pocket_arch, lantern stowed, fuel 0 s)`.
- `Lantern._offer` and `set_chest_down`: let the strongroom's table take the chest back once it is home (`chest != "strongroom"`). Result: `NEVER_LOST: the alms went back from the hostel to the strongroom`.
- `Lantern.hold`, the bow drawn: add `light = "pool"`. Result: `NEVER_LOST: light went back from 'lantern' to 'pool'`.
- `Lantern.hold`, the bow drawn: drop `fuel = 0.0`. Result: `BOW_PUTS_IT_OUT: the bow is drawn and the lantern still holds 90 s of light`.
- `Lantern.hold`, the bow drawn: drop `_lose_round`. Result: `ROUND_IS_HONEST: 1 lamp(s) burn with the lantern dark`.
- `Lantern.hold`, the blade drawn: drop `lamp = "carried"`. Result: `ALWAYS_A_WAY_UP: ... (in the pocket_arch, lantern stowed, fuel 0 s)`.
- `Lantern._offer`, the hook: offer `TAKE THE LANTERN` once `done()`. Result: `HUNG_FOR_GOOD: the lantern came off its hook and is carried`.
- `Lantern.update`, the end of Feast Night: drop `light = "hunter"`. Result: `HUNG_FOR_GOOD: Feast Night is 'done' and the light is in the lantern`.
- `Lantern._offer`, the attic's hatch: offer it only `in_the_past`. Result: `ALWAYS_A_WAY_UP: ... (in the attic, lantern stowed, fuel 0 s)`.

`ERROR: Lantern has variables the check doesn't know` means Lantern gained state: add it to `TRACKED` (and `_key`) or `LINES_ONLY` in `tools/formal/lantern_quest.gd`.
