# Web game asset source (reference only)

A read-only copy of the modules in the Three.js web game (repo `bowhunter`, branch `feedback-1`,
commit c38cfcf) that build the game's meshes: buildings, props, the Hallowmere kit and map pieces,
terrain and trees, the hunter and zombie models, weapons, arrows and the machines. It's here so the
port can see how each asset is put together. The web repo has no git remote.

- Nothing here runs from this repo. `reference/.gdignore` keeps Godot from scanning it.
- The layout mirrors the web repo's `src/`, so relative imports read the same.
- Gameplay-only modules were left out: `main`, `entities`, `gore`, `audio`, `voice`, `debug`,
  `interact`, `inventory`, `quest`, `perks`, `upgrades`, `bench`, `buffs`, `nav`, `physics`.
  Imports that point at them (`sfx`, `physics`, `PERKS`, `hallowmereQuest`, `setNameStyle`, ...)
  are game hooks, not geometry.
- These files are a snapshot. If the web game changes, copy them over again and note the commit here.

## Conventions shared by the builders

- Units are metres, +Y up. Most shapes are boxes (`geoBox`, `box`, `cyl`) with flat colours.
- `rig.js` `mat(color)` caches one flat-shaded material per colour. `props.js` `glowMat` is the
  emissive version.
- `world.js` `jitterGeo` nudges vertices for a hand-made look. `applyOcclusionFade` patches a material
  so it fades when it blocks the hunter.
- Static pieces get merged per material with `mergeGeometries` to cut draw calls.
- `util.js` holds the seeded random and noise (`mulberry32`, `hash2`, `fbm`) behind terrain and
  scatter, so the same seed builds the same map.
- `fx.js` `PAL` is the shared colour palette.

## Where each thing is built

| File | Builds |
|------|--------|
| `src/buildings.js` | `Building`: enterable buildings authored in local coordinates (front door on +z), turned in quarter steps so colliders stay axis-aligned. Floors, walls with `door` and `win` openings, posts, rooms; meshes merged per material. Prefabs `rangerStation`, `trapperShack`, `workshop`, `outhouse` |
| `src/props.js` | Props: `cabin`, `campfire`, `logPile`, `crate`, `sawmill`, `tombstone`, `ruinWall`, `lantern`, `stump`, `fence`, `benchMesh`, `generatorMesh`, `altarMesh`, `skullMesh`, `runeStone`, `clueBoard`. Glyph and label textures |
| `src/maps/hm-kit.js` | Hallowmere kit helpers: `Q`, `grp`, `mesh`, `waterMesh`, `chain`, `chainBetween`, `candle`, `textPlate`, `linePost`, `strap`, `hullPlate`, `blocks`, `fadeMat` |
| `src/maps/hallowmere.js` | The Hallowmere map layout (`HALLOWMERE`), `cottage`, `crankMesh` |
| `src/maps/hm-mill.js` | The mill (`buildMill`) |
| `src/maps/hm-abbey.js` | The abbey (`buildAbbey`), `clapperMesh` |
| `src/maps/hm-faith.js` | Old Faith shrine pieces (`buildFaith`, `halo`, `shardMesh`) |
| `src/map.js` | `GameMap`: the forest map as a 32 x 32 grid of 4 m tiles. Ground, trails, tree line, indoor zones (walls, roof beams, masonry), gates, zone dressing and building placement |
| `src/world.js` | `jitterGeo`, `applyOcclusionFade`, `occlusion`; `World` is the static collider grid |
| `src/rig.js` | `geoBox`, `mat`, `addBox`, `buildRig` (box-limb character rig), `Ragdoll` |
| `src/characters.js` | `HUNTER`, `ZOMBIE` and `zombieColors` (looks), `bowModel` |
| `src/weapons.js` | `WEAPONS`, `createWeapon`, `makeMachete`, `glintSprite` |
| `src/arrows.js` | `makeArrowGeometry`, `arrowMaterial` |
| `src/machine.js` | The Odditron: its model (front faces local +z) plus the perk-machine logic |
| `src/reliquary.js` | The Reliquary model |
| `src/buffspots.js` | Buff shrine models (`BuffSpot`, `buildBuffSpots`) |
| `src/exportslice.js` | The exporter behind `assets/slice/`: what gets named, grouped and written to meta.json |
| `src/util.js` | Seeded random and noise |
| `src/fx.js` | `PAL` palette (the rest is particle FX) |
