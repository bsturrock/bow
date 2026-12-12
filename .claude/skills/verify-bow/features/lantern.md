# The Drowned Lantern

The inn is named for a lantern it hasn't got. Over its hearth hangs an empty iron hook with a lantern's soot shadow behind it. At the gibbet a scored board gives the lamplighter's sentence and a cleat holds the hanging rope. The well has no rope until the hunter brings that one; on nights while the lantern still lies below, a faint warm light breathes up its shaft. The rules are one machine, `scripts/lantern.gd`; its looks and sounds are `scripts/lantern_look.gd`.

## Sub-features

- `lantern-hook`: E at the hook with no lantern: TRY THE HOOK, the Ranger's `lantern_hook` once; the prompt stays.
- `lantern-board`: E at the board on the post's south face: READ THE BOARD, `lantern_board` once.
- `lantern-rope`: E at the cleat on the post's east face: TAKE THE ROPE. The coil leaves the cleat, `lantern_rope_creak` plays, `lantern_rope` is said, the rope is slung across the hunter and listed as ROPE.
- `lantern-well`: E at the well: TRY THE WELL with no rope (`lantern_well_dry`), LOWER THE ROPE with it (`lantern_rope_drop`; the rope is tied to the west post and runs over the rim into the shaft, for good). CLIMB DOWN only once the Reeve's Way exists.
- `lantern-glow`: at night with the lantern still drowned, the well's mouth glows; the first time the hunter comes within 4 m, `lantern_well_glow`.

## How to get to it (user POV)

- Walk into the Drowned Lantern (the inn's doors are a bought gate) to the hearth; walk to the gibbet in the village square; walk to the well.
- `tools/bow play --do "Lantern: rope in hand"` (or any stage in `Lantern.STAGES`) starts at that stage.

## Driving it with tools/bow

Preconditions:

- A fresh launch. `God mode`, `Hold waves` and `Open gates` from the debug panel. The intro line said.

- **Hook.** Walk in at (34.5, 18.5), past (32.6, 16.0) and (32.6, 12.3) to (29.95, 12.3). `hud.prompt == 'E   TRY THE HOOK'`; E; `dialogue.line == 'lantern_hook'`; E again says nothing.
- **Board.** At (8.6, 16.65): `hud.prompt == 'E   READ THE BOARD'`; E; `dialogue.line == 'lantern_board'`.
- **Rope.** At (9.45, 15.75): `hud.prompt == 'E   TAKE THE ROPE'`; E; `lantern.rope == 'carried'`, `not lantern_look.cleat_coil.visible`, `rig.rope.visible`, `sfx.played.has('lantern_rope_creak')`.
- **Well.** At (-4.0, 23.6): `hud.prompt == 'E   LOWER THE ROPE'`; E; `lantern.rope == 'tied'`, `lantern_look.well_rope.visible`, `sfx.played.has('lantern_rope_drop')`, then no prompt.
- **Glow.** Night (`daylight.set_time(0.0)`, staged) with the lantern drowned: `lantern_look.glowing()`; by day it is not.
- **Whole journey:** `tools/bow drive lantern-the-name [--headless]`.

## Gotchas

- The board and the cleat sit on two faces of one post: the nearer spot wins, so stand south for the board and east for the cleat.
- The well's reach is measured from its round stone (`r`), not a box, so the prompt shows about a metre out all round.
- The HUD never narrates: the lines are the Ranger's, said once each by `Barks` (`ON.lantern`).
- The formal check for the quest's rules is `tools/bow formal lantern` (skill `verify-lantern-quest`).
