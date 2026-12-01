# Map stage 2: Hallowmere build-out (rough) — plan

**Spec:** `docs/superpowers/specs/2026-12-01-hallowmere-map-design.md`.

**Go-ahead:** on 2026-12-01, after two playtests of the greybox, the user said: "once these changes
are made you're good to build though. Can still be relatively rough, we'll do several environment
polish passes down the road."

**Goal:** the greybox turns into a place, in the web game's low-poly style. Buildings get walls with
seams, trim, windows and real roofs. The ground gets variety and paths. Trees and cover get shapes.
The layout and the rules stay as playtested: doors on camera-side walls, all-or-nothing cutaways,
door frames that stay up. Rough is fine; polish passes come later.

## Steps (commit each)

1. **Buildings in the web kit's look** (`buildings.js` Building.wall, gable).
   - Per-building wall, seam, trim and roof colours in the layout file.
   - Seam strips every 0.5 m on both faces, and trim posts at the outer corners.
   - Windows in walls, with a sill (walkers stopped, eyes and arrows pass above), frame and mullions.
   - Gable roofs with shingle rows, a ridge and gable ends.
   - The chapel's bell tower rises above the nave with a spire.
   - Floors: planks in the inn and the mill, flagstones in the chapel.
2. **Ground and trees.**
   - Each area's ground varies tile by tile; dirt paths follow the loop between the gates.
   - Pines are stacked cones; orchard trees are rounded; the yews are dark.
3. **Cover and dressing with shape.**
   - Graves become a mound with a headstone (the headstone is the cover).
   - Lantern posts stand at the lights; the campfire gets stones, logs and flames.
   - Stalls get awnings; the gibbet gets its arm and cage; the shore gets crates.
4. **Check and hand over.** Tests, the soak in every area, a tour, `--horde-perf` on the map (when
   no game window is open), `HANDOFF.md`.

## Not in this stage

New gameplay (shrines, machines, bench, quests), up/down areas, sound for the map, the minimap.
