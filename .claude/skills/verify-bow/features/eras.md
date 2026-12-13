# Eras

The lantern's ring shows Hallowmere as it stood sixty years ago. Inside the ring the past is drawn and solid; outside it the present. The edge is a dithered band that drifts a little with the field's pulse, so a building it crosses is half ruin, half whole, shimmering where they meet. When the quest is done, the outside world becomes the after-quest one for good. The first case is the lake-shore hostel: a ruin today, whole in the light and after the quest.

## Sub-features

- `eras-light`: the ring of 5.5 m round the hunter; inside it the hostel stands whole, and walls and floors are solid as drawn.
- `eras-edge`: the edge is a dithered band 1.4 m wide, the past thinning out across it, where the field's sea-glass glow, brightest at the lantern, has faded to nothing, with pulses of the same light running out toward it every 2.4 s; it breathes in and out by 0.15 m every four seconds. The look is `lantern-field` in [lantern.md](lantern.md).
- `eras-inside`: inside the whole hostel its roof goes and its camera-side walls drop, as in the sheds.
- `eras-whole-map`: the ring grows to cover the map.
- `eras-done`: the hostel stands outside the ring for good; the ruin is gone.
- `eras-old-village`: the light shows one Midsummer night: frozen people of the light (`Figures`), the feast and maypole in the square, the reeve at the well, the furnished hostel and its fire, the reeve's house whole (in the light only), a full taproom.

## How to get to it (user POV)

- The ring follows the Drowned Lantern (`scripts/lantern.gd`): lit while the lantern is carried and burning, the whole map through Feast Night, the after world from the morning after on. The player gets it by climbing down the well for the lantern. The debug panel's stage actions skip there: `Lantern: lantern in hand`, `Lantern: Feast Night`, `Lantern: the morning after`, and `tools/bow play --do "Lantern: lantern in hand"` starts lit.

## Driving it with tools/bow

Preconditions:

- A fresh launch. `God mode` and `Hold waves` from the debug panel. The hunter staged south of the hostel ruin at (-49, -36.5).

- **Unlit.** An arrow at head height flies over the ruin's low wall: `slice.grid.ray_segment(Vector3(-52, 2, -37), Vector3(-52, 2, -43)).is_empty()`. The burnt bunks block the floor: `not slice.grid.is_clear(-48, -45.1, 0.4)`.
- **Light.** Click `Lantern: lantern in hand`. `slice.era.strength == 1.0`; the arrow now stops at the whole wall. The light dies with its fuel (`Lantern.BURN`); the journey stages the last half second of it.
- **Inside.** Walk in through the south door. `slice.roofs['hostel'].opacity == 0.0`, `slice.occ_cut['hostel'] < 1.0`. Walk up to where the burnt bunks lie: in the light and after, whole bunks stand there instead (`not slice.grid.is_clear(-48.2, -45.1, 0.1)`, the gap at x -49.3 open).
- **Whole map.** Click `Lantern: Feast Night`. `slice.era.radius > 200`.
- **Done.** Click `Lantern: the morning after`; the lantern hangs on its hook, so no light. The arrow stops at the hostel's wall, the bunks are gone.
- **Whole journey:** `tools/bow drive ring-at-the-hostel [--headless]`.
- **The old village:** `tools/bow drive lantern-the-old-village [--headless]`: the reeve at the well, the maypole, the reeve's house and its chain, the hostel, one breath. `tools/bow demo past` shoots every picture by day and night, and the breath.

## Gotchas

- The dead's nav keeps to the present: every rebuild of their map (nav, patrol nav, sight) runs inside `EraWorld.present`, so the light never changes it. Inside the ring the dead still collide with what the ring makes solid.
- A collider swaps when its nearest point is inside the ring's radius, so the swap happens 5.5 m ahead of the hunter.
- Lights have an era. A light built inside `MapBuilder.in_era` burns only where its era is shown: the squatters' fire is the present's, so the light puts it out; the Reeve's Way's niche candles are the past's, so only the light lights them.
- The ring can stand somewhere other than the hunter: `EraWorld.anchor` and `reach`. The drowned lantern on its stone holds a 2.8 m ring of its own.
- When the light goes out the ring closes over `EraWorld.CLOSE_T` (half a second) and what it made solid comes back. `EraWorld.unstuck` moves the hunter out of anything that came back on top of him, to the nearer clear side.
- People in the light are `Figures` (`scripts/figures.gd`, data under `past` in the map): one MultiMesh per era and roof, unshaded candle-gold tints, edges dissolved with the ring's dither, no shadow, no collider. Their things (tables, maypole, bunks, the reeve's furniture) are ordinary map pieces in `Era.PAST`, built by `scripts/maps/past_dress.gd`. A whole ruin with `"after": false` (the reeve's house) stands in the light only.
- `Figures.breathe()` moves each figure once to its `then` pose over `Figures.BREATH_T`; the debug action `Lantern: one breath` calls it. Feast Night is meant to.
- A sight with a `rect` (the reeve's chain) is seen only from inside it, so not through a wall.
- The gibbet's arm, cage, board and crows are `BEFORE|AFTER`, its bones `BEFORE`; its post is shared and is the maypole's foot. The inn's skeleton regular is `BEFORE|AFTER`: the taproom in the light is full of the living.
- The logic is `scripts/era.gd` and `scripts/era_world.gd`, the shader in `scripts/bh_mat.gd`, its unit tests `tests/test_era.gd` and `tests/test_past.gd`.
