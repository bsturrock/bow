# Gates

Paid gates (barricades, brambles, doors) close the paths between Hallowmere's areas. Up against one, the bottom of the screen shows `E  <NAME>  <cost>` and a label floats over it. With enough points, E opens it, the points go down by its cost, dust flies, and the hunter can walk through.

## Sub-features

- `gate-prompt`: the prompt and the floating name and cost show within reach (1.2 m of the gate).
- `gate-buy`: E with enough points opens the gate and spends its cost.
- `gate-poor`: E without enough points pops `NOT ENOUGH POINTS` and the gate stays shut.
- `gate-through`: the opened gate no longer blocks the walk.

- `gate-swing`: every door is hinged and swings away from the hunter. The Barricade's boards and bales break off and its gates swing. The brambles at Bramble Gap draw back to the sides.

## The looks

Each gate in `hallowmere.json` names a `make`, a row in `DoorLook.MAKES` (`scripts/maps/door_look.gd`): wood, trim, bracing, straps and extras. `Gates` hangs and swings it. The cell, the sealed lab door, the bricked doorways and the cage have builders of their own.

`tools/bow demo doors` films every one of them shut, opening and open.

## How to get to it (user POV)

- Walk up to a gate. The first, `The Barricade` (750), is north of the camp at (2, 36).
- Press E.

## Driving it with tools/bow

Preconditions:

- A fresh launch: 0 points, every gate shut.
- `tools/bow doctor` passes.

- **Points.** Open the panel and click `+5000 pts`. Steps `press BACKTICK`, `click_button "+5000 pts"`, `press BACKTICK`. `combat.points == 5000`.
- **Walk up.** Go round the campfire, then to the gate. Steps `walk_to (3.8, 46)`, then `walk_to (2, 37.6) within 0.5`. `gates.near(player.pos).name == 'The Barricade'`, and the screenshot shows the `E THE BARRICADE 750` prompt.
- **Buy.** Press E. Step `press E`. `gates.list[0].open` turns true within 3 s, and `combat.points == 4250`.
- **Through.** Walk north past the gate line. Step `walk_to (2, 32)`. `player.pos.z < 34.5`.
- **Whole journey:** `tools/bow drive buy-gate` (windowed, 3 screenshots) or `... drive buy-gate --headless`.

## Gotchas

- The campfire at (2, 48) blocks the straight line from the start. `walk_to` reports it as `stuck at (2.0, 49.0)`.
- `gates.list` follows the map's order (`assets/maps/hallowmere.json` `gates`), so index 0 is the Barricade. Assert the name before relying on the index.
- Quest doors are gates with a `lock` (the smithy, the groundskeeper's shed, the cell). E never buys them, and `gates.near` still returns them.
- `NOT ENOUGH POINTS` is only a popup, so prove `gate-poor` by the gate staying shut and the points not changing.
