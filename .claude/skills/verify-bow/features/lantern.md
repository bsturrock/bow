# The Drowned Lantern

The inn is named for a lantern it hasn't got. Over its hearth hangs an empty iron hook with a lantern's soot shadow behind it. At the gibbet a scored board gives the lamplighter's sentence and a cleat holds the hanging rope. The well has no rope until the hunter brings that one; on nights while the lantern still lies below, a faint warm light breathes up its shaft. Down the well's rope is the Reeve's Way (area R, off the map at (-56, 163)): the cistern under the well with the lantern burning on its stone, a bricked arch in the cistern's north wall, a tunnel running east cut by two rubble falls, the strongroom behind a plastered doorway, and a stair up to the reeve's hatch in his ruin at (64.2, 24.6). He travels east below as he would above: the stair's foot is 68 m east of the rope's. In the lantern's light the past stands there instead: the arch open, the tunnel shored, the strongroom's iron-bound door open. The rules are one machine, `scripts/lantern.gd`, with the level's zones in `scripts/lantern_zones.gd`; its looks and sounds are `scripts/lantern_look.gd`; the climbs are `scripts/climb.gd`; the level is `scripts/maps/reeve_dress.gd`.

## Sub-features

- `lantern-hook`: E at the hook with no lantern: TRY THE HOOK, the Ranger's `lantern_hook` once; the prompt stays.
- `lantern-board`: E at the board on the post's south face: READ THE BOARD, `lantern_board` once.
- `lantern-rope`: E at the cleat on the post's east face: TAKE THE ROPE. The coil leaves the cleat, `lantern_rope_creak` plays, `lantern_rope` is said, the rope is slung across the hunter and listed as ROPE.
- `lantern-well`: E at the well: TRY THE WELL with no rope (`lantern_well_dry`), LOWER THE ROPE with it (`lantern_rope_drop`; the rope is tied to the west post and runs over the rim into the shaft, for good). Then CLIMB DOWN.
- `lantern-climb`: CLIMB DOWN / CLIMB UP at the well and the rope's foot (2.6 s, `lantern_rope_creak`), at the stair's foot and the hatch (2.2 s, `lantern_ladder`). He is held and can't be hurt while he climbs; the screen dips dark as he goes through.
- `lantern-stone`: in the cistern the lantern burns on its stone with a 2.8 m ring of its own; inside it the north wall shows the open arch, and the arch is open to walk through.
- `lantern-carried`: TAKE THE LANTERN (`lantern_lift`, `lantern_found`): an old green-bronze lantern at his left hip, a warm light reaching the 5.5 m ring, `lantern_hum` quietly looping. Over the last 15 s of fuel the ring sinks toward 3 m in gutters, the light dims and the hum drops. At zero the ring closes over half a second, `lantern_die`, `lantern_dry` the first time; a red ember stays in the wick. Listed as OLD LANTERN.
- `lantern-dip`: DIP THE LANTERN at any water: the cistern (and standing in it), each puddle under its crack of daylight, the strongroom's trough, the village trough, the rain butt, the lake's edge. `lantern_dip`, steam, the ring back to full.
- `lantern-chest`: TAKE THE CHEST on the strongroom's table, in the light only (`lantern_chest_lift`, `lantern_chest`): it rides on his back, no sprint, he still shoots. PUT THE CHEST BACK at the table. Listed as ALMS CHEST.
- `lantern-hatch`: from below CLIMB UP always works and unbolts the hatch; from above, bolted, TRY THE HATCH answers with `door_try_locked`; open, CLIMB DOWN. It stays a lair.
- Place names below: THE CISTERN, THE REEVE'S WAY, THE STRONGROOM (the area is named by its rooms).
- `lantern-glow`: at night with the lantern still drowned, the well's mouth glows; the first time the hunter comes within 4 m, `lantern_well_glow`.

## How to get to it (user POV)

- Walk into the Drowned Lantern (the inn's doors are a bought gate) to the hearth; walk to the gibbet in the village square; walk to the well.
- `tools/bow play --do "Lantern: rope in hand"` (or any stage in `Lantern.STAGES`) starts at that stage.
- `Lantern: at the cistern` (rope tied, the hunter at the rope's foot, the lantern on its stone), `Lantern: in the tunnel` (lantern in hand, first pocket), `Lantern: at the strongroom` (lantern in hand, inside it).
- `Lantern: in the linen store` (lantern in hand, at the foot of the ladder in the inn's upper floor, H-local (19.5, 16.6)).

## Driving it with tools/bow

Preconditions:

- A fresh launch. `God mode`, `Hold waves` and `Open gates` from the debug panel. The intro line said.

- **Hook.** Walk in at (34.5, 18.5), past (32.6, 16.0) and (32.6, 12.3) to (29.95, 12.3). `hud.prompt == 'E   TRY THE HOOK'`; E; `dialogue.line == 'lantern_hook'`; E again says nothing.
- **Board.** At (8.6, 16.65): `hud.prompt == 'E   READ THE BOARD'`; E; `dialogue.line == 'lantern_board'`.
- **Rope.** At (9.45, 15.75): `hud.prompt == 'E   TAKE THE ROPE'`; E; `lantern.rope == 'carried'`, `not lantern_look.cleat_coil.visible`, `rig.rope.visible`, `sfx.played.has('lantern_rope_creak')`.
- **Well.** At (-4.0, 23.6): `hud.prompt == 'E   LOWER THE ROPE'`; E; `lantern.rope == 'tied'`, `lantern_look.well_rope.visible`, `sfx.played.has('lantern_rope_drop')`, then no prompt.
- **Glow.** Night (`daylight.set_time(0.0)`, staged) with the lantern drowned: `lantern_look.glowing()`; by day it is not.
- **Whole journey:** `tools/bow drive lantern-the-name [--headless]`.
- **Down the well:** `tools/bow drive lantern-down-the-well [--headless]`: from `Lantern: rope tied`, E at (-4.0, 23.6) climbs down (`climb.busy()`, then `lantern.place == 'below'`); E at (-47.4, 178.4), the stone's east side, takes the lantern (`rig.held.has('old_lantern')`, `slice.era.radius > 5.3`); north through the arch at (-48.4, 176) and east to (-39.0, 174.8); the fuel staged to 15 s, the ring sinks (`slice.era.radius < 4.8`), dies (`lantern_die`, `lantern_dry`), the first fall across the tunnel's north jog at x -28.4..-26, z 171.6..173.6 stops him; E at the puddle (-35.5, 174.95) dips; north past the fall and east to the strongroom, E at (-15.0, 165.6) takes the chest; east with SHIFT (`not player.sprinting`); north past the second fall (x -6.4..-4, z 167.2..169.2) and east to E at (19.0, 166.0), which climbs up to (62.6, 24.6), `lantern.hatch == 'open'`; E at (63.3, 24.6) climbs back down.
- **Looked at:** `tools/bow drive lantern-reeves-way-look` (windowed) shoots the cistern by day and night, each blocker lit and dark with him stopped at it, a dip's steam, the strongroom, the chest on his back and the stair.
- **The attic:** `tools/bow drive lantern-the-attic [--headless]`: from `Lantern: in the linen store`, `hud.prompt == 'E   CLIMB THE LADDER'` only while lit (the ladder is `PAST`, its foot solid only in the light); E climbs (`lantern_ladder`) to the attic (level `T`, `lantern.place == 'attic'`, named THE ATTIC); walking towards the pallet (63.6, 167.2) sees Thomas Wick (`lantern_attic`, once); at (62.75, 166.65) `E   LOOK AT THE RAFTER` opens the close view (`view.is_open()`, `view.plan == lantern.data.rafter_map`, prompt `E   STEP BACK`), E closes it; dark, the rafter is still offered and E at (65.3, 168.5) climbs down (`E   CLIMB DOWN`).
- **The round:** `tools/bow drive lantern-the-round [--headless]`: night, `Open gates`, `Lantern: chest in hand`, the hunter staged inside the hostel's door. E at the stand (-50.6, -41.64) puts the chest back (`lantern_chest_set`, `lantern_look.on_stand.visible`); then each lamp in order, walked along the waypoints in the journey (the hostel's porch, the lake path, through the mill's loading and mill doors, the orchard, Bramble Gap, the camp, the Barricade, the square, the well, the inn's door): `E   TOUCH THE LAMP`, E, `lantern.round` counts up, `lantern_look.lamps_alight()` grows. Fuel left at the seventh lamp is about 16 s. In through the inn's door, `E   HANG THE LANTERN` at the hearth hangs it (`lantern_hang`, `lantern_look.on_hook.visible`, Feast Night on).
- **The whole quest:** `tools/bow drive lantern-the-whole-quest --headless`: from a fresh game to the morning after with real walking and E presses, no stage skips; only God mode, Hold waves, Open gates and the hour set to night. Its route keeps the light alive with three dips (the last puddle before the reeve's stair, the trough by the well, the lake west of the hostel's porch before the round) and goes up to the attic straight from the reeve's hatch, next door. The inn's stair is walked into from the taproom's back (its foot is walled on the south) going west; the ladder's foot stands between its land and the linen store's door, so he steps round it.
- **The tells:** `tools/bow drive lantern-round-tells` (windowed): the hook refusing with the chest on his back (`lantern_look.lifted.visible`, `lantern_look.flinch() > 0.3`, the ring under 4.5 m, `lantern_gutter` said once); a dark lamp by day (`lantern_day`, once, nothing caught); a dip at the water west of the hostel's porch (-55.6, -37.6) drowns the round; a lamp caught again and the light let die: the lamp goes out in a pale wisp (`lantern_lamps_out`).

## Gotchas

- The board and the cleat sit on two faces of one post: the nearer spot wins, so stand south for the board and east for the cleat.
- The well's reach is measured from its round stone (`r`), not a box, so the prompt shows about a metre out all round.
- The HUD never narrates: the lines are the Ranger's, said once each by `Barks` (`ON.lantern`).
- The formal check for the quest's rules is `tools/bow formal lantern` (skill `verify-lantern-quest`).
- The level runs west to east, the way the village lies above. The camera sits south-east, so a blocker he walked east into would show him its unlit back and hide him; instead the tunnel steps north at each one (the arch in the cistern's north wall, a jog north through each fall, the strongroom's door in the north wall), and he walks north into its lit south face, in front of it. Coming back the other way he meets them from behind, and the wall-drop lowers them. Its south and east walls drop.
- Each jog's column is its own room that takes in the corner square he stands in, so the heap is drawn the moment he can see the corner: a room he has never seen into keeps its contents hidden, and the heap blocks sight into the column behind it.
- The bucket at the well is a water spot, but the well's own prompt is nearer, so a dip there is never offered. The trough two metres south serves.
- The round's lamps are `quest.lantern.lamps` (hook points, in order), built by `LanternDress.ROUND`; the rafter's map (`quest.lantern.rafter_map`, `RafterMap.plan`) is drawn from the same list. `test_round` measures the walk with the game's `Nav` over the lit grid (PAST pieces solid, the floodgate house's barred back door shut) and prints it.
- In the light the old village's feast tables and the hostel's bunks are solid, so a walk_to through the square or the hostel goes round them: the journey's waypoints come from `Nav` over that grid.
- `sfx.played` keeps only the last 64 cues and footsteps fill it: check a cue with `sfx.played.slice(-16).has(...)` straight after the press.
- Present-day blockers are BEFORE-era colliders. `test_reeves_way` walks the real grid between the zones dark, lit and with the lantern on its stone and checks it against `LanternZones`.
