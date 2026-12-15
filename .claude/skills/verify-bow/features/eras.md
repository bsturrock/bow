# Eras

The lantern's ring shows Hallowmere as it stood sixty years ago. Inside the ring the past is drawn and solid; outside it the present. The ring goes where the hunter goes: the past comes up ahead of him and goes behind him as he walks. The edge is a dithered band that drifts a little, so a building it crosses is half ruin, half whole, shimmering where they meet. When the quest is done, the outside world becomes the after-quest one for good. The first case is the lake-shore hostel: a ruin today, whole in the light and after the quest.

## Sub-features

- `eras-light`: the ring of 5.5 m round the hunter; inside it the hostel stands whole, and walls and floors are solid as drawn.
- `eras-opening`: lit from dark the ring opens out from the lantern at `EraWorld.OPENING` (3.5 m/s, 1.6 s to the edge), so a wall is seen to come apart as it passes. The same when the light swells back after a dip. It shrinks at once. The lantern's pulses are only light: they change nothing that is drawn or solid (a build where each pulse repainted the years was tried on 2026-12-13 and undone on 2026-12-14, on the user's word).
- `eras-edge`: the edge is a dithered band 1.4 m wide, the past thinning out across it; it breathes in and out by 0.15 m every four seconds. The look is `lantern-field` in [lantern.md](lantern.md).
- `eras-cold`: everything in the light is cast cold and blue (`EraWorld.COLD`, `bh_cast` in `scripts/bh_mat.gd`), its colours and the light on them, fading in from the edge over `BH_COLD_FADE` so no line shows. Flames and the people of the light (`Figures`) keep their warmth. It thaws through Feast Night (`EraWorld.thaw`).
- `eras-saplings`: the orchard's young trees, then and now, are too low to hide him, so they never thin out in front of him. Grown trees do.
- `eras-inside`: inside the whole hostel its roof goes and its camera-side walls drop, as in the sheds.
- `eras-whole-map`: the ring grows to cover the map.
- `eras-done`: the hostel stands outside the ring for good; the ruin is gone.
- `eras-old-village`: the light shows one Midsummer night: frozen people of the light (`Figures`), the feast and maypole in the square, the reeve at the well, the furnished hostel and its fire, the reeve's house whole (in the light only), a full taproom.
- `eras-cave`: sixty years ago the lab was a cave, shut all round. In the past the lab's door is wall to the church basement, so the only way into the cave is to be in the open lab when the past comes, and the only way out is the past ending. The whole room turns at once, not only the ring. Inside: a fall hanging still over a black pool that mirrors it, a rock across the west, and behind it a room of hanging rain. Nothing moves or drips. The floor is wet rock and puddles, and his steps say which. Nothing is in there yet; the west room is kept for the user.

## How to get to it (user POV)

- The ring follows the Drowned Lantern (`scripts/lantern.gd`): lit while `lantern.lit()`, the whole map through Feast Night, the after world from the morning after on. After the quest the hunter opens the past himself, over the whole map ([the Drowned Light](./drowned-light.md)). The player gets it by climbing down the well for the lantern. The debug panel's stage actions skip there: `Lantern: lantern in hand`, `Lantern: Feast Night`, `Lantern: the morning after`, and `tools/bow play --do "Lantern: lantern in hand"` starts lit.

## Driving it with tools/bow

Preconditions:

- A fresh launch. `God mode` and `Hold waves` from the debug panel. The hunter staged south of the hostel ruin at (-49, -36.5).

- **Unlit.** An arrow at head height flies over the ruin's low wall: `slice.grid.ray_segment(Vector3(-52, 2, -37), Vector3(-52, 2, -43)).is_empty()`. The burnt bunks block the floor: `not slice.grid.is_clear(-48, -45.1, 0.4)`.
- **Light.** Click `Lantern: lantern in hand`. The ring takes 1.6 s to open: wait for `slice.era.radius > 5.45`; the arrow now stops at the whole wall. The light dies with its fuel (`Lantern.BURN`); the journey stages the last half second of it.
- **Inside.** Walk in through the south door. `slice.roofs['hostel'].opacity == 0.0`, `slice.occ_cut['hostel'] < 1.0`. Walk up to where the burnt bunks lie: in the light and after, whole bunks stand there instead (`not slice.grid.is_clear(-48.2, -45.1, 0.1)`, the gap at x -49.3 open).
- **Whole map.** Click `Lantern: Feast Night`. `slice.era.radius > 200`.
- **Done.** Click `Lantern: the morning after`; the lantern hangs on its hook, so no light. The arrow stops at the hostel's wall, the bunks are gone.
- **The past moving with him, looked at:** `tools/bow drive time-field-moving` (windowed) films it as strips of frames: the past opening out from the first dip through the cistern's bricked arch, one pulse of light standing still in the square by night, and walking past the hostel by night and by day.
- **Whole journey:** `tools/bow drive ring-at-the-hostel [--headless]`.
- **The old village:** `tools/bow drive lantern-the-old-village [--headless]`: the reeve at the well, the maypole, the reeve's house and its chain, the hostel, one breath. `tools/bow demo past` shoots every picture by day and night, and the breath.
- **The wall:** `tools/bow drive lantern-no-lab-behind-the-wall [--headless]`: the lab's door, sealed and then opened, is plain wall in the lantern's light: no prompt, no way through, no cave behind it, nothing of the lab. The bow drawn, the open door is back and he walks in. Windowed, it also shoots the hymn windows and a bell in both times.
- **The cave:** `tools/bow drive drowned-light-in-the-cave [--headless]`: F before the sealed door leaves wall there; in through the open door today and F in the lab: the cave round him, rock where the door will be; behind the fall and round to the raining room, the 15 s running out there and the lab back round him; F refused with Edmund loose. Windowed, it shoots the cave.
- **What sixty years changed, looked at:** `tools/bow drive lantern-sixty-years-look` (windowed): eleven places shot today and in the Drowned Light's past.

## Gotchas

- The dead's nav keeps to the present: every rebuild of their map (nav, patrol nav, sight) runs inside `EraWorld.present`, so the lantern's light never changes it. Only the Drowned Light does (`EraWorld.everywhere`). Inside the ring the dead still collide with what the ring makes solid.
- A collider swaps as the ring reaches its nearest point, always well ahead of him: the ground under him is always the past, and what stands only in the present opens before he touches it, at any pace (`test_era`).
- The ring shrinks at once (the ebb's gutters, the hook's flinch) and opens again at `OPENING`, so wait for `slice.era.radius` after a dip before checking what it covers.
- A climb or a staged move takes the ring with him at its full size.
- Feast Night drives the ring (`EraWorld.drawn`): it follows `reach` every frame.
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
- The falling star has a second disc of the past, `EraWorld.crash`, wider than the ring. It opens only with the lantern lit within `STAR_SEEN_FROM` (16 m) of it, which is the outer two thirds of the jetty and nowhere on the shore.
- The shrine, the shed's cell, the relic and the mill's belt offer no prompt in the light. Drawing the bow brings them back. A weapon left on the relic can always be taken back.
- The lab was built this summer: everything in it is `Era.PRESENT`, and `scripts/maps/cave_dress.gd` builds the cave in `Era.PAST` in the same room. The cave opens when the past comes to him while he is in the room and closes when the past ends (`EraWorld.cave_open`, `on_cave`); the past drawn outside the room never opens it. While it is open, or while the past is drawn on the lab's door, there is no lab: no Edmund, bars, prompts, sounds or sparks (`Lab.walled_off`, `Occlusion.stand_aside`).
- The cave's lights are the area `cave`, shown only while the cave is open.
- What is underfoot in the cave comes from `MapBuilder.underfoot`, read by `Slice.floor_surface` only where the past is drawn. `wet_stone` and `puddle` have their own steps, the user's takes (`step_wet_stone`, `step_puddle`).
- Each wet tone, film, puddle and ring on the cave's floor has its own height (`WET_TOP` to `RINGS_TOP`); `test_cave` holds that, and that whatever stops him there is drawn.
- `Lab.smothers`: the past comes to him anywhere in the lab but while the trap holds him (`freed`, `fight`). Whenever the cave comes or goes round him, `EraWorld.unstuck` moves him to the nearest clear spot on his own side of the cave's edge, with a blink if it is over 1 m (`Game._clear_of_what_came_back`).
- The wall between the Undercroft and the lab belongs to the Undercroft and is only lowered with the lab (`cut_X_U`). Before, hiding the lab hid that wall too.
- The hymn windows are common glass in the light, and the bells' plinths have no signs: both came after the star. The bells themselves hang in both times.
- The dead are people in the light (`scripts/living.gd`). Only the look changes: they attack, take damage and wear armour as before.
- `MapBuilder.in_era` tags pieces by position in the list. Don't remove pieces inside it (`_clear_tufts`); use `_grass_before`.
