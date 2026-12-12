# Eras

The lantern's ring shows Hallowmere as it stood sixty years ago. Inside the ring the past is drawn and solid; outside it the present. The edge is a dithered band, so a building it crosses is half ruin, half whole. When the quest is done, the outside world becomes the after-quest one for good. The first case is the lake-shore hostel: a ruin today, whole in the light and after the quest.

## Sub-features

- `eras-light`: the ring of 5.5 m round the hunter; inside it the hostel stands whole, and walls and floors are solid as drawn.
- `eras-edge`: the edge is a dithered band with a rim of embers that breathes in and out by 0.15 m every four seconds.
- `eras-inside`: inside the whole hostel its roof goes and its camera-side walls drop, as in the sheds.
- `eras-whole-map`: the ring grows to cover the map.
- `eras-done`: the hostel stands outside the ring for good; the ruin is gone.

## How to get to it (user POV)

- The ring follows the Drowned Lantern (`scripts/lantern.gd`): lit while the lantern is carried and burning, the whole map through Feast Night, the after world from the morning after on. The player gets it by climbing down the well for the lantern. The debug panel's stage actions skip there: `Lantern: lantern in hand`, `Lantern: Feast Night`, `Lantern: the morning after`, and `tools/bow play --do "Lantern: lantern in hand"` starts lit.

## Driving it with tools/bow

Preconditions:

- A fresh launch. `God mode` and `Hold waves` from the debug panel. The hunter staged south of the hostel ruin at (-49, -36.5).

- **Unlit.** An arrow at head height flies over the ruin's low wall: `slice.grid.ray_segment(Vector3(-52, 2, -37), Vector3(-52, 2, -43)).is_empty()`. The burnt bunks block the floor: `not slice.grid.is_clear(-48, -45.1, 0.4)`.
- **Light.** Click `Lantern: lantern in hand`. `slice.era.strength == 1.0`; the arrow now stops at the whole wall. The light dies with its fuel (`Lantern.BURN`); the journey stages the last half second of it.
- **Inside.** Walk in through the south door. `slice.roofs['hostel'].opacity == 0.0`, `slice.occ_cut['hostel'] < 1.0`. Walk over where the bunks lie.
- **Whole map.** Click `Lantern: Feast Night`. `slice.era.radius > 200`.
- **Done.** Click `Lantern: the morning after`; the lantern hangs on its hook, so no light. The arrow stops at the hostel's wall, the bunks are gone.
- **Whole journey:** `tools/bow drive ring-at-the-hostel [--headless]`.

## Gotchas

- The dead's nav keeps to the present: every rebuild of their map (nav, patrol nav, sight) runs inside `EraWorld.present`, so the light never changes it. Inside the ring the dead still collide with what the ring makes solid.
- A collider swaps when its nearest point is inside the ring's radius, so the swap happens 5.5 m ahead of the hunter.
- Lights have an era. A light built inside `MapBuilder.in_era` burns only where its era is shown: the squatters' fire is the present's, so the light puts it out; the Reeve's Way's niche candles are the past's, so only the light lights them.
- The ring can stand somewhere other than the hunter: `EraWorld.anchor` and `reach`. The drowned lantern on its stone holds a 2.8 m ring of its own.
- When the light goes out the ring closes over `EraWorld.CLOSE_T` (half a second) and what it made solid comes back. `EraWorld.unstuck` moves the hunter out of anything that came back on top of him, to the nearer clear side.
- The logic is `scripts/era.gd` and `scripts/era_world.gd`, the shader in `scripts/bh_mat.gd`, its unit tests `tests/test_era.gd`.
