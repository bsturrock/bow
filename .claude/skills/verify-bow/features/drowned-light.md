# The Drowned Light

The lantern quest's reward. The morning after Feast Night the sea-glass light streams off the lantern on its hook into the hunter, and an ordinary amber flame stays behind. From then on F sends the whole map sixty years back for 30 seconds: motes spiral in to his chest, he curls over them and flings his arms wide, and the past runs out from him to every corner behind a bright edge. He carries no lantern, so the bow is his to use, and the dead only walk. At the end the past gutters and rushes back into him, and the light takes 90 seconds to gather. The rules are one machine, `scripts/drowned_light.gd`; its looks and sounds are `scripts/drowned_light_look.gd`; his pose is `KINDLE_KEYS` in `scripts/hunter_rig.gd`; the front's glow is `BH_FRONT` in `scripts/bh_mat.gd`.

## Sub-features

- `light-comes`: once the morning's dark has lifted, `drowned_light.state` goes `coming` (2.2 s) and then `ready`. Motes run from the hook's glass to his chest, `LanternLook.GLASS_LIT` replaces the sea-glass, `buff_engulf` swells, and THE DROWNED LIGHT pops once, as the shrine's gifts do.
- `light-chip`: a chip after the weapon slots (`hud.power`): F, the glyph, the name. It is full and edged when ready, drains while the past is open, and rises dimly while it gathers.
- `light-kindle`: F when ready: `kindling` for 0.6 s (no shooting, he can walk), then `open`. The burst stops time for a moment (`KINDLED_SLOW`), heaves the ground (`GravityWave.heave`) and throws up a column of light.
- `light-rush`: the past's radius grows faster and faster (`DrownedLight.radius`) and covers the map in 3 s (`RUSH_T`).
- `light-open`: everything the lantern's ring does, everywhere: walls, people, the attic's ladder, the falling star. The lantern's hum plays and soft pulses leave his feet. The dead walk at 3.2 m/s at most and follow the past's walls.
- `light-gutters`: over the last 4 s the blue falters and the chip beats faster. Then `closing` (1.1 s): the front comes home, `lantern_lamps_out`, `lantern_die`.
- `light-refused`: F while it gathers, or inside the lab: `lantern_die` and a scatter of motes. It costs nothing.
- `light-shrine`: at the shrine, F lays an offering whenever the prompt says so. The light is kindled only when there is nothing to lay.

## How to get to it (user POV)

- Finish the Drowned Lantern: hang the lantern, live through Feast Night, wake at the hearth.
- `tools/bow play --do "Lantern: the morning after"`, or `The Drowned Light` under BUFFS in the debug panel at any time. `Gather it again` there ends the wait.

## Driving it with tools/bow

Preconditions:

- A fresh launch. `Open gates`, `Hold waves` and `God mode` from the debug panel.

- **Coming.** Click `Lantern: the morning after`. `drowned_light.state == 'coming'`, `lantern.light == 'hunter'`, `hud.prompt == ''`; 2.2 s later `'ready'` and `hud.power.key == 'F'`. E under the hook does nothing.
- **Opening.** F. Wait for `slice.era.radius > slice.era.farthest(Vector2(player.pos.x, player.pos.z))`. `not player.lantern_in_set`, and a runner's `vel.length() <= 3.25`.
- **Closing.** 30 s on, `drowned_light.state == 'gathering'`, then `slice.era.strength == 0.0` and `not slice.era.everywhere`. A runner runs again.
- **Refused.** F: `drowned_light.t` carries on and `lantern_die` is heard.
- **Whole journey:** `tools/bow drive drowned-light [--headless]`. Windowed, it films the light coming to him, the kindling, the end and the refusal, and shoots the square today and sixty years ago by night and by day.
- **His pose, close up:** `tools/bow hunter kindle kindle_walk` (windowed).
- **Under load:** `tools/bow perf 40 20 past` (windowed) starts measuring as he kindles it. `tools/bow soak 90 S lit --do "Lantern: the morning after"` keeps the past open through a wave.

## Gotchas

- One thing drives the ring each frame: Feast Night, else the Drowned Light, else the lantern (`_past_from_him` in `scripts/game.gd`).
- `Lab.smothers` alone decides whether the light may be lit in the lab: anywhere in it but while the trap holds him (`freed`, `fight`). The refusal goes through it. Lit in the open lab, it brings the cave that stood there round him ([eras](./eras.md)).
- `EraWorld.everywhere` is on only while this past is open. The dead's nav (`EraWorld.ground_of_the_dead`) then reads the walls that stand, and each wall that comes or goes redraws its patch. Sight still reads the present (`EraWorld.present`).
- With every gate open, filling the dead's paths takes about 12 ms, as it does whenever he walks into a new metre. While the edge runs they fill once a second, not four times (`Horde.NAV_EVERY_WHILE_THE_YEARS_TURN`).
- What stands only today is gone for those 30 s: the shrine, the relic, the mill's belt, the hostel's fletcher.
- Time slows at the burst, so wait on the state or the radius, not on seconds.
