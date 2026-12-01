# Map stage 1: Hallowmere greybox — plan

**Spec:** `docs/superpowers/specs/2026-12-01-hallowmere-map-design.md`. The user approved it on
2026-12-01 ("looks awesome"). Their five open questions were taken at the recommended answers:
- keep the three added areas;
- arrows pass railings and water;
- costs 750 to 1500;
- greybox first;
- names kept.

**Goal:** walk and fight the whole loop in Godot. The layout comes from the spec, built in plain
greybox materials but with real collision, nav, wall lowering, dark rooms, gates and spawns. Art
comes later, once the user has playtested the loop.

## How it fits the game

Today `Slice` loads the web export. That gives `meta.json`, with world data (box, colliders,
occluders, roofs, trees, spawns, lights) and character data (materials, rig, zombie, bow), plus
`slice.glb` with the meshes. The game reads the world data through `slice.meta`.

The greybox swaps only the **world** half:
- **`MapBuilder`** turns the layout into a dictionary with the same keys and shapes as the
  export's world data, plus greybox meshes.
- **`Slice`** takes that in place of `slice.glb` and the world keys of `meta.json`. It keeps
  `meta.json` for the hunter, the zombies and their materials.
- **`game.gd`** reads world data through `slice.world`, not `slice.meta`.
- **`--map slice`** keeps the old village-to-church section for comparison. Hallowmere becomes the
  default once it walks.

## Steps (commit each)

1. **Layout data.**
   - `assets/maps/hallowmere.json` holds the tile grid, areas, gates, buildings (rooms, walls,
     openings, door gates), boundaries, landmarks, later-hooks and the start point.
   - The sketch tool reads it too, so the drawings and the game can't drift apart.
   - `scripts/maps/map_layout.gd` loads it.
   - Tests: the grid is 32 × 32; every gate sits on the border between the two areas it names;
     every building fits its tiles; every building door lines up with its gate.
2. **World data (pure).** `scripts/maps/map_builder.gd` produces:
   - colliders: forest as trees, `water` and `bog` (block walking, not arrows or sight), building
     walls with real openings, railings, the vault row, the terrace, the barricade, the hedge, the
     crown's wall, low cover props;
   - occluders (one building occluder per building, with its rooms and walls);
   - roofs, trees, spawns (area edges, the bog's shore, graves, indoor walls and biers), the map
     box and a few lights.

   Tests:
   - with every gate shut, nav from the camp reaches only the camp;
   - opening the gates one by one in ring order adds each area in turn;
   - with all gates open, every area is reachable both ways round;
   - no spawn sits inside a collider;
   - railings and water stop a walker but not an arrow ray.
3. **Gates.** `scripts/maps/gates.gd`:
   - a gate's collider sits in `WorldGrid` and in its own static body;
   - opening one removes both, rebuilds nav and opens the areas on both sides (spawns there go
     live);
   - E buys the gate in reach when the points cover it; the HUD shows the prompt and cost;
   - the debug panel gets "Open all gates".

   Tests: buying deducts points and opens nav; a gate can be bought from either side; a gate can't
   be bought without the points; spawns only come from open areas.
4. **Greybox meshes and the switch.**
   - Meshes for ground tinted per area, water (the lake keeps its breathing glow), the bog, simple
     trees, building floors and walls with openings, roof slabs, boundaries, cover props and gate
     blocks with cost labels. All are BhMat materials, merged per area or building so culling
     works.
   - `Slice` takes a built map, and `game.gd` moves to `slice.world`.
   - The default map becomes Hallowmere. `-- --tour <dir>` writes a screenshot of each area.
5. **Playtest pass.**
   - `--horde-perf` on the new map; tune spawn density and the darkness and lowering on the big
     buildings.
   - Update `HANDOFF.md` and hand the build to the user to walk.

## Not in this stage

Art and props beyond cover, the shrines, machines and bench, up/down areas, shortcuts, sounds new to
the map, the minimap.
