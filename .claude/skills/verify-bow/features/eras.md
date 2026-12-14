# Eras

The lantern's ring shows Hallowmere as it stood sixty years ago. Inside the ring the past is drawn and solid; outside it the present. The ring doesn't slide along with the hunter. It stands where the lantern's last pulse left it, and each new pulse runs out from the lantern and repaints it: the past comes up as the wave passes and goes behind him where the new ring doesn't reach. The edge is a dithered band that drifts a little, so a building it crosses is half ruin, half whole, shimmering where they meet. When the quest is done, the outside world becomes the after-quest one for good. The first case is the lake-shore hostel: a ruin today, whole in the light and after the quest.

## Sub-features

- `eras-light`: the ring of 5.5 m round where the last pulse left the lantern; inside it the hostel stands whole, and walls and floors are solid as drawn.
- `eras-pulse`: the pulse is what changes the years. `EraWorld` keeps two still rings, `now` (the latest pulse's) and `was` (the one before), and `front`, how far the latest pulse has run; a point nearer `now`'s centre than the front is judged by `now`, any other by `was`, for colliders, lights, `lit_at` and the shader alike. Standing still it beats every `PULSE_T` (2.4 s); a pulse also leaves once he has gone `STRAYED` (0.6) of the radius from `now`'s centre, so walking it beats about once a second. The wave runs at `WAVE` (9 m/s), and faster when he does: it is always done by the time he has gone that far. Lit again, its first pulse leaves at once. From dark that first wave runs at `FIRST_WAVE` (3.5 m/s), so a wall is seen to come apart in sea-glass grains as it passes.
- `eras-edge`: the edge is a dithered band 1.4 m wide, the past thinning out across it; it breathes in and out by 0.15 m every four seconds. The look is `lantern-field` in [lantern.md](lantern.md).
- `eras-inside`: inside the whole hostel its roof goes and its camera-side walls drop, as in the sheds.
- `eras-whole-map`: the ring grows to cover the map.
- `eras-done`: the hostel stands outside the ring for good; the ruin is gone.
- `eras-old-village`: the light shows one Midsummer night: frozen people of the light (`Figures`), the feast and maypole in the square, the reeve at the well, the furnished hostel and its fire, the reeve's house whole (in the light only), a full taproom.

## How to get to it (user POV)

- The ring follows the Drowned Lantern (`scripts/lantern.gd`): lit while `lantern.lit()`, the whole map through Feast Night, the after world from the morning after on. The player gets it by climbing down the well for the lantern. The debug panel's stage actions skip there: `Lantern: lantern in hand`, `Lantern: Feast Night`, `Lantern: the morning after`, and `tools/bow play --do "Lantern: lantern in hand"` starts lit.

## Driving it with tools/bow

Preconditions:

- A fresh launch. `God mode` and `Hold waves` from the debug panel. The hunter staged south of the hostel ruin at (-49, -36.5).

- **Unlit.** An arrow at head height flies over the ruin's low wall: `slice.grid.ray_segment(Vector3(-52, 2, -37), Vector3(-52, 2, -43)).is_empty()`. The burnt bunks block the floor: `not slice.grid.is_clear(-48, -45.1, 0.4)`.
- **Light.** Click `Lantern: lantern in hand`. The first wave takes 1.6 s to the edge: wait for `slice.era.radius > 5.45`; the arrow now stops at the whole wall. The light dies with its fuel (`Lantern.BURN`); the journey stages the last half second of it.
- **Inside.** Walk in through the south door. `slice.roofs['hostel'].opacity == 0.0`, `slice.occ_cut['hostel'] < 1.0`. Walk up to where the burnt bunks lie: in the light and after, whole bunks stand there instead (`not slice.grid.is_clear(-48.2, -45.1, 0.1)`, the gap at x -49.3 open).
- **Whole map.** Click `Lantern: Feast Night`. `slice.era.radius > 200`.
- **Done.** Click `Lantern: the morning after`; the lantern hangs on its hook, so no light. The arrow stops at the hostel's wall, the bunks are gone.
- **The pulses, looked at:** `tools/bow drive time-field-pulse` (windowed) films them as strips of frames: the first wave from dark opening the cistern's bricked arch, one pulse standing still in the square by night and the rest after it, and walking past the hostel by night and by day.
- **Whole journey:** `tools/bow drive ring-at-the-hostel [--headless]`.
- **The old village:** `tools/bow drive lantern-the-old-village [--headless]`: the reeve at the well, the maypole, the reeve's house and its chain, the hostel, one breath. `tools/bow demo past` shoots every picture by day and night, and the breath.
- **No lab behind the wall:** `tools/bow drive lantern-no-lab-behind-the-wall [--headless]`: the sealed door unlit and lit, the lab entered, the lantern dark inside, the wall closing behind him and stopping him, the door back with the bow. Windowed, it also shoots the hymn windows and a bell in both times.
- **What sixty years changed, looked at:** `tools/bow drive lantern-sixty-years-look` (windowed): eleven places shot with the lantern on its hook and in his hand.

## Gotchas

- The dead's nav keeps to the present: every rebuild of their map (nav, patrol nav, sight) runs inside `EraWorld.present`, so the light never changes it. Inside the ring the dead still collide with what the ring makes solid.
- A collider swaps as the wave reaches its nearest point. Lit and walking, that is always ahead of him: the ground under him is always the past, and what stands only in the present opens before he touches it, at any pace (`test_era`).
- The ring shrinks at once (the ebb's gutters, the hook's flinch) but grows only on a pulse. One leaves straight away when the lantern's reach is `OUTGROWN` (1.5) times the ring, as after a dip. So wait for `slice.era.radius`, and for `slice.era.centre` to be where he stands, before checking what the ring covers.
- Carried somewhere its ring doesn't touch (a climb, a staged move), the lantern starts again from dark there: a first wave, nothing left behind.
- Feast Night drives the ring (`EraWorld.drawn`): it follows `reach` every frame, and the pulses carry only their glow.
- Lights have an era. A light built inside `MapBuilder.in_era` burns only where its era is shown: the squatters' fire is the present's, so the light puts it out; the Reeve's Way's niche candles are the past's, so only the light lights them.
- The ring can stand somewhere other than the hunter: `EraWorld.anchor` and `reach`. Only Feast Night uses it, under the hook.
- When the light goes out the ring closes over `EraWorld.CLOSE_T` (half a second) and what it made solid comes back. `EraWorld.unstuck` moves the hunter out of anything that came back on top of him, to the nearer clear side.
- People in the light are `Figures` (`scripts/figures.gd`, data under `past` in the map): one MultiMesh per era and roof, unshaded candle-gold tints, edges dissolved with the ring's dither, no shadow, no collider. Their things (tables, maypole, bunks, the reeve's furniture) are ordinary map pieces in `Era.PAST`, built by `scripts/maps/past_dress.gd`. A whole ruin with `"after": false` (the reeve's house) stands in the light only.
- `Figures.breathe()` moves each figure once to its `then` pose over `Figures.BREATH_T`; the debug action `Lantern: one breath` calls it. Feast Night is meant to.
- A sight with a `rect` (the reeve's chain) is seen only from inside it, so not through a wall.
- The gibbet's arm, cage, board and crows are `BEFORE|AFTER`, its bones `BEFORE`; its post is shared and is the maypole's foot. The inn's skeleton regular is `BEFORE|AFTER`: the taproom in the light is full of the living.
- The logic is `scripts/era.gd` and `scripts/era_world.gd`, the shader in `scripts/bh_mat.gd`, its unit tests `tests/test_era.gd` and `tests/test_past.gd`.
- The years change the whole map, not only the lantern quest's places. Shrine, alien machines, grown trees and the sunken wreck are `Era.PRESENT`; young trees, whole houses and the falling star are `Era.PAST`.
- Live machine parts (glows, lights, hums) take an era through `EraWorld.add_thing`. Their scripts keep their own `visible` and energy. The light hides them by layers, cull mask and pause.
- The falling star has a second disc of the past, `EraWorld.crash`, so it shows from the jetty while the carried lantern burns.
- The shrine, the shed's cell, the relic and the mill's belt offer no prompt in the light. Drawing the bow or hanging the lantern brings them back. A weapon left on the relic can always be taken back.
- The lab was built this summer, so in the light its door is plain wall, shut or open (`MapBuilder._wall` fills the `sealed` gap in `Era.PAST`; the frame, leaves and seam are `Era.PRESENT`). Neither `MonkLock` nor `Lab` offers the door there. While the wall stands the lab is shut off: `Occlusion.shut_off` fades it, its dead and its bodies to black, then its area is hidden.
- `Lab.smothers` keeps the light out anywhere in the lab, and in its doorway until he is clear of the wall, so it can't close on him. Coming the other way with the light lit, the wall stops him; with the bow drawn the door is back.
- The wall between the Undercroft and the lab belongs to the Undercroft and is only lowered with the lab (`cut_X_U`). Before, hiding the lab hid that wall too.
- The hymn windows are common glass in the light, and the bells' plinths have no signs: both came after the star. The bells themselves hang in both times.
- The dead are people in the light (`scripts/living.gd`). Only the look changes: they attack, take damage and wear armour as before.
- `MapBuilder.in_era` tags pieces by position in the list. Don't remove pieces inside it (`_clear_tufts`); use `_grass_before`.
