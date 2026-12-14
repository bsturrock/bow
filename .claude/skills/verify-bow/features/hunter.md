# The hunter

An old ranger in a green hood and cape, grey-bearded, in brown leather, with a quiver on his back and a recurve bow. His cape is simulated cloth: it hangs when he stands, streams out behind him as he walks and further as he sprints, lags a turn and swings on when he stops.

## Sub-features

- `hunter-look`: the faceted body, hood, beard, belt, quiver and bow, hung on the same skeleton and clips as before.
- `hunter-cape`: the cape trails by his speed, stays off the floor and out of his body, and lies over him when he falls.
- `hunter-laden`: the quiver, the slung bow, the alms chest and the rope all sit over the cape.

## How to get to it (user POV)

- Walk, sprint (Shift), turn and stop anywhere. Press 2 for the knife and the bow goes onto his back.

## Driving it with tools/bow

Preconditions:

- A fresh launch. `Hold waves` and `God mode` from the debug panel.

- **The cape.** Hold A and Shift. `(rig.cape.hem() - player.pos).dot(player.vel.normalized())` is below -0.5. Let go for 2.5 s and `rig.cape.hem()` is within 0.7 m of `player.pos`.
- **Whole journey:** `tools/bow drive hunter-cape-look` (windowed for its shots).
- **The look:** `tools/bow hunter` films him close up: all the way round, then walking, sprinting, stopping, turning, aiming, swinging, laden and dying (windowed). `tools/bow hunter sprint turn` films only those.

## Gotchas

- The cloth steps at a fixed 120 a second whatever the frame rate, and comes round with his shoulders, at most `Cape.LAGS_AT_MOST` radians behind. Without that a sharp turn leaves it caught in front of him or over his shoulders.
- The cape runs on game time inside `HunterRig.pose`, so it freezes with the pause.
- A move of more than `Cape.JUMP` in one frame carries the cape along whole, so being put somewhere never whips it.
- The body is built by `scripts/hunter_look.gd` over the parts of `hunter.glb`. The hand boxes in `armLR` and the `bow`, `slung`, `nocked` and `machete` nodes are read by the rig and the grip tests: keep their names.
