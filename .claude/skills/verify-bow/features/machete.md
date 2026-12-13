# The machete quest

The machete isn't found: the hunter makes it at the mill's crafting bench from three parts gathered across the map, and the knife he carried till then is laid on the bench. The smith's wooden blade pattern hangs by a cord high over the lip of the smithy's forge; an arrow brings it down. The bog iron lies under a rust-red seep at the bog's south edge and wants the shovel; the forge smelts it while he works the bellows, and the anvil turns the bloom into a blade. The antler comes off a stag's skull nailed to the poacher's lean-to.

## Sub-features

- `pattern`: the pattern hangs from a bracket on the hood's face (`machete.data.hang`, `machete.data.strike`). An arrow passing within `Machete.STRIKE_R` of the cord or the board brings it down (`machete.shot`), the aim settling on it like the mill's log (`machete.strike_under`). It falls onto the forge's lip (`machete.parts.pattern` `hung` → `falling` → `lying`), where the prompt is TAKE THE SMITH'S PATTERN.
- `bog-iron`: at the red mud (`machete.data.seep`) the prompt is TRY THE RED MUD without the shovel (a squelch and the Ranger's `stone_no_shovel`, once) and DIG IN THE RED MUD with it (`crafting.parts.shovel == 'carried'`), which gives BOG IRON and keeps the shovel.
- `forge`: carrying the iron, the forge offers PUT THE BOG IRON IN THE FORGE (`machete.forge` `cold` → `smelting`). At the bellows on the forge's east side, HOLD E   WORK THE BELLOWS raises the coals' heat (`machete.heat`, dull red to white); let go, it ebbs. Above `Machete.SMELT_FROM` the ore smelts (`machete.melt`) until the bloom is ready (`bloom`).
- `blade`: at the anvil, HAMMER THE BLOOM swings his hammer (`player.hammer_t`); the blow leaves a glowing blade blank on the anvil (`machete.parts.blade` `hot`) that is offered (TAKE THE BLADE) once it has cooled (`lying`, `Machete.COOL_T`).
- `antler`: TAKE THE STAG ANTLER under the skull on the lean-to's beam end; one antler comes away, the skull and the other stay.
- `the-bench`: the mill's bench offers the recipe whose parts he carries (`crafting.pick()`): MAKE THE MACHETE with the pattern, the blade and the antler. The machete goes in slot 2 and into his hand, and whatever was there (the knife, ranks and all) is laid on the bench's end (`machete.data.lay`, `laid`): TAKE THE KNIFE / TAKE THE MACHETE swap them. A ready recipe outranks a laid weapon, and a laid weapon outranks the bench's idle WORK AT THE BENCH (offers with `idle`).
- The parts show in the HUD's carried list (`hud.inventory`) while carried. No popups, no new sounds, no voice lines.

## How to get to it (user POV)

- The smithy (behind its locked east door): the stone forge against the north wall between its first two windows, the pattern hung from its hood, the bellows on its east side, the anvil in the middle of the room. The timber workbench against the west wall is a separate thing ([weapons.md](./weapons.md)).
- The tool shed in the square (latched): the shovel.
- The bog's south edge, north of the square, east of the gibbet: the red mud at about (8.3, 7.5); stand on the bank at (8.3, 8.75).
- The Poacher's Camp: the lean-to east of the campfire; the skull on its ridge beam's south end, at (8.25, 1.75, 47.0).
- The Weir Mill's office (through the Mill Door): the crafting bench.

## Driving it with tools/bow

Preconditions: a fresh launch; the debug panel's God mode, Hold waves and Open gates (the Barricade, the smithy's door, the shed's latch, Bramble Gap and the Mill Door).

- **The pattern.** From (19.5, 31.0) in the smithy, `aim_at` the hanging pattern (`machete.data.strike[0].lerp(machete.data.strike[1], 0.4)`) three times 0.8 s apart while the camera leans, then `fire_until` `machete.parts.pattern != 'hung'`. In front of the forge (14.2, 28.75): `E   TAKE THE SMITH'S PATTERN`, then E.
- **The iron.** E at (22.9, 13.9) in the shed takes the shovel; at (8.3, 8.75): `E   DIG IN THE RED MUD`, E: `machete.parts.iron == 'carried'`.
- **The smelt.** In front of the workbench (11.75, 30.75), the iron on him: `E   USE THE WORKBENCH`, nothing about the iron. At (14.2, 28.75): `E   PUT THE BOG IRON IN THE FORGE`, E. At (16.8, 28.4): `HOLD E   WORK THE BELLOWS`; `hold` E 2 s raises `machete.heat` above 0.6, a second's rest lowers it, 7 s more brings `machete.forge == 'bloom'`.
- **The blade.** At (15.6, 30.75): `E   HAMMER THE BLOOM`, E: `machete.parts.blade == 'hot'`, then `lying` within 3 s: `E   TAKE THE BLADE`, E.
- **The antler.** At (8.3, 47.9): `E   TAKE THE STAG ANTLER`, E.
- **The machete.** At (-29.8, -9.2) by the mill's bench: `E   MAKE THE MACHETE`, E: `player.weapon == 'machete'`, `laid.laid[0].weapon.id == 'knife'`. At (-29.9, -11.0): `E   TAKE THE KNIFE` and back.
- **Whole journey:** `tools/bow drive machete-the-whole-quest [--headless]`. Stage shortcuts for other journeys: the debug panel's `Machete: the pattern`, `the iron`, `the blade`, `the antler`, `all parts`.

## Gotchas

- The isometric camera leans toward the aim point, so one `aim_at` lands off a small target: aim again after the camera settles. Hip-fired arrows scatter (`hipSpread`): `fire_until` may take a few.
- Hold E only works while the forge is smelting: before the iron is in, the bellows offer nothing and E there does nothing.
- The workbench and the forge are two things, about 2 m apart: the forge never offers USE THE WORKBENCH, and the workbench never takes the iron. With neither the iron on him nor the pattern on its lip, the forge offers nothing.
- The laid knife lies at the bench's north end. Within its reach E takes it unless a recipe is ready, so the bench's idle WORK AT THE BENCH answers only from the bench's south half, (-29.8, -9.2).
