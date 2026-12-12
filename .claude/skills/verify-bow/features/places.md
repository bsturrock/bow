# Places

The HUD names the place the hunter is in, once he has stood in it for half a second: an area, a building, one of the underground or upper places, or a room inside a building. Nothing else is named. Quest events pop no text.

## Sub-features

- `places-start`: the starting place (Poacher's Camp) is named once.
- `places-area`: walking into another area or building names it.
- `places-room`: moving between a building's named rooms names the room.
- `places-steady`: standing on a threshold, or stepping onto unnamed ground and back, names nothing.

## How to get to it (user POV)

- Start a game and wait half a second, then walk anywhere through an open gate or door.

## Driving it with tools/bow

Preconditions:

- A fresh launch. `Open gates`, `God mode` and `Hold waves` from the debug panel.

- **Start.** Wait. Step `wait_until` on the last popup's text. `POACHER'S CAMP`.
- **Out into the square.** Walk north through where the Barricade stood. `VILLAGE SQUARE`.
- **Into the inn.** Walk in through the Inn Doors. `THE DROWNED LANTERN`, and `whereabouts.room == 'Taproom'`.
- **Back out.** `VILLAGE SQUARE` again.
- **Whole journey:** `tools/bow drive place-names [--headless]`.

## Gotchas

- `str()` of the popups escapes an apostrophe as `\'`. Compare the last popup's `text` (`(hud.pops.slice(-1) + [{ 'text': '' }])[0].text`) rather than searching its string.
- The square has props on its diagonal from the Barricade to the inn: go up its west side first.
- The names and rooms come from `assets/maps/hallowmere.json` (`areas[k].name`, `buildings[k].rooms`). The logic is `scripts/whereabouts.gd`, its unit tests `tests/test_whereabouts.gd`.
