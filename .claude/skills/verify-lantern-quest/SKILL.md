---
name: verify-lantern-quest
description: Exhaustively check the Drowned Lantern quest (scripts/lantern.gd, the Reeve's Way zones in scripts/lantern_zones.gd) for softlocks, a hunter stranded below ground, lost items and a dishonest round or hook, across every order of player actions. Use it whenever a change touches scripts/lantern.gd, scripts/lantern_zones.gd, or how scripts/game.gd calls into Lantern.
---

# Verify the lantern quest

The quest runs from the inn's empty hook to the morning after Feast Night: take the gibbet's rope, lower it down the well, climb down, take the drowned lantern, carry it lit through the Reeve's Way (whose bricked arch, rubble falls and strongroom door stand only in the present), take the chest, climb out by the reeve's hatch, put the chest back in the hostel, catch the lamps of the round in order at night, hang the lantern. The light burns `Lantern.BURN` seconds and water relights it. This check drives the real `Lantern` through `near().use` in every order, breadth first, on a village built from `LanternZones`.

## Properties

| Name | Promise | Harm if broken |
|---|---|---|
| `NO_SOFTLOCK` | From every reachable state the morning after (`done()`) can be reached. | A save that can never finish. |
| `ALWAYS_A_WAY_UP` | From every reachable state the hunter can get back above ground. | Stranded below with a dead light. |
| `NEVER_LOST` | Rope, chest, hatch and Feast Night only move forward; the lantern never goes back in the water and is on the hook only from Feast Night on. | An item gone for good, a stage undone. |
| `ROUND_IS_HONEST` | Before Feast Night, lamps burn only while the lantern is lit, and the lamps caught are the first `round`, in order, as the events told it. | Lamps the look and the machine disagree on. |
| `HOOK_IS_HONEST` | Feast Night starts only with the chest returned and every lamp caught. | The ending without the work. |
| `CLOSED`, `PLACE` | Every fact stays in its set in `Lantern.FACTS`; the lantern's `place` agrees with the zone the hunter is in. | A state the looks can't draw. |

## Run it

```bash
tools/bow formal lantern        # about 2 s, ~5,000 states
tools/bow formal                # the lab, then the lantern
```

Output: `.verify/formal/<time>/lantern.log` and `lantern_quest.json`. A failure prints the property and the shortest action path from a fresh game.

## What it models

- **The world** is `LanternZones.ZONES` and `WAYS`: the village, the cistern, three tunnel pockets, the strongroom, the attic. Each way is passable while the lantern is lit or the quest is done (`LanternZones.passable`). Every zone but the attic has water to dip at. The model lays each zone's spots out on a line far from the next zone's, so `near()` at a spot answers for that spot alone. Three lamps.
- **Actions:** E at every spot, lamp and water of the hunter's zone, walking each passable way, 15 s passing (`update`), night falling and breaking, rain starting and stopping. Climbs move the hunter by the `climbed` event's `to` spot.
- **Limits:** only the 15 s tick spends fuel, so every other action is instant. Whether the real distances fit in one burn (the round, the tunnel) is the level's to prove, with its journeys. Sights and lines (`seen`) are left out of the state key.

## Teeth

Both of these fail with a readable path. Restore with `git checkout --`.
- `LanternZones.passable`: keep the bricked arch shut when lit. Result: `NO_SOFTLOCK: the morning after can't be reached at all ... (in the village)`.
- `Lantern.dip`: drop `fuel = BURN`. Result: `ALWAYS_A_WAY_UP: ... (in the pocket_west, lantern carried, fuel 0 s)`.

`ERROR: Lantern has variables the check doesn't know` means Lantern gained state: add it to `TRACKED` (and `_key`) or `LINES_ONLY` in `tools/formal/lantern_quest.gd`.
