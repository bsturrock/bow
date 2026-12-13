# Fires and lamps

Campfires, hearths, torches, lanterns and candles flicker, and each one's light pulses with its flames. The three nearest strong ones cast shadows. Rain beats an open fire down: the harder it rains, the lower and redder it burns, with fewer sparks and thicker smoke, but it never goes out. Lanterns behind glass and fires under a roof don't mind the rain.

## Sub-features

- `fires-flicker`: flames, coals and lamp glass move, and the light round them moves with them.
- `fires-rain`: an open fire's light falls with the rain, to no less than a third of its clear-weather strength in a storm.
- `fires-sheltered`: lanterns and indoor fires burn the same in every weather.
- `fires-shadows`: at most three fires cast shadows, the nearest to the hunter, and their shadows fade in and out.
- `fires-quest-candles`: the shrine's and the Odditron's candles catch one by one when the machine wakes.

## How to get to it (user POV)

- The campfire burns by the start, at (2, 48). The weather moves by itself each wave, or from the debug panel's `WEATHER` buttons: `Clear`, `Drizzle`, `Rain`, `Storm`. `Time:` steps the hour.
- Indoors: the taproom's hearth and the kitchen range in the inn, the torch in the Undercroft. Outdoors: the squatters' fire in the hostel ruin, and a lamp post in every area.

## Driving it with tools/bow

Preconditions:

- A fresh launch. `God mode`, `Hold waves`, `Time:` (twice, for night) and `Clear` from the debug panel, then eight seconds for the weather to settle.

- **Clear.** Stand at the start. `slice.fires.in_area('S')[1]` is the campfire's light and `[0]` the camp's lamp post. Each `light_energy / slice.fires.level` is its strength without the hour: the campfire near 13, the post near 8.
- **Storm.** Click `Storm` and wait eight seconds. `weather.level.rain == 1.0`, the campfire between 4.2 and 6.5, the post still near 8.
- **Whole journey:** `tools/bow drive fires-in-the-rain [--headless]`.
- **The look:** `tools/bow fires` films the campfire in every weather, the hearth, the range, the hostel, the torch, the square, the graves, the shore and the jetty: a wide shot and a filmstrip each (windowed). `tools/bow fires <name:x:z:lookx:looky:lookz:day|night[:weather]>` films any other spot.
- **The shrine's candles:** `tools/bow drive shrine-candles-look` shoots them clear, in a storm and tainted red (windowed).

## Gotchas

- The weather takes six seconds (`Weather.EASE`) to change. Read the light after that.
- A light flickers, so compare with a margin or over time. `tests/test_firelight.gd` samples ten minutes of it.
- What each light and burning piece is comes from its burn, a row of `Burn.TABLE` (`scripts/burn.gd`). Whether rain reaches it comes from its area and that row (`Burn.in_the_rain`), never from the place that builds it.
- The fires in the lantern's past (`Figures`) hold still on purpose, and the hunter's own lanterns have their own flicker.
