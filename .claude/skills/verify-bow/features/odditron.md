# The Odditron

The relic on the chapel's altar, once its organ is cranked and its hymn played, takes the weapon in the hunter's hand, turns a reel of gifts over the altar and gives the weapon back changed. The bow gets a power. The knife and the machete get one of their own four gifts, two at most. The Penitent isn't given a gift: it is remade into one of three forms with a new name and colour, keeping its lightning.

## Sub-features

- `odditron-bow`: OFFER THE BOW (5000, then 3000 more each time): one of the bow's powers, three at most, and a new name for the bow. Unit tests `test_odditron`, `test_powers`.
- `odditron-blade`: OFFER THE KNIFE or OFFER THE MACHETE (3000, then 2000 more each time, counted on the blade): the relic takes it, the bow comes to his hands, the reel lands on one of the blade's gifts and TAKE THE KNIFE gives it back with that gift. The knife's: LEECH (10 health a kill), QUICKSILVER (the cut after a kill twice as fast), BLOODLETTER (a cut bleeds as much again over 3 s; a bleed kill pays the knife's points), COLD STEEL (cuts chill, now and then freeze). The machete's: CARVER (a cut that doesn't kill takes a limb about one time in three; armless can't strike, legless crawl), FIREBRAND (cuts burn), HEADSMAN (every kill beheads, and everything within 3 m staggers), VERDIGRIS (cuts corrode, now and then melt). Data in `Melee.PERKS`, effects in `Combat.melee_strike`. Journey `odditron-melee`, unit tests `test_melee_gifts`.
- `odditron-penitent`: OFFER THE PENITENT (same ladder as a blade): the relic remakes it into THE ZEALOT (its lightning burns), THE ANCHORITE (its lightning freezes) or THE HERETIC (its lightning marks with the void); offered again, into one of the other two. The HUD's slot 2, the relic's prompts, the laid Penitent and the censer's glow follow the form (`Melee.FORMS`, `Melee.glow`). Journey `odditron-melee`.
- `odditron-blade-away`: while a blade is with the relic his melee slot is empty, so a weapon that comes to his hand meanwhile (the Penitent off its rack, the machete made at the mill's bench, a laid weapon taken) lays nothing down. Taking the blade back from the relic lays whatever he took meanwhile 1.2 m below the altar's front, out of the relic's reach (`Game._below_the_relic`). Ranks and gifts ride on the weapon wherever it lies. Journey `weapons-together` (the machete made, ranked, gifted, laid and taken back; the Penitent remade, laid and taken back), unit test `test_melee.test_a_blade_away_with_the_relic_is_never_laid_down`.
- `odditron-full-hands`: with the Drowned Lantern in his other hand the bow can't take over, so a blade isn't taken: E is TOUCH THE RELIC, as when it has nothing to give. Unit test `test_melee_gifts.test_the_odditron_takes_a_blade_and_names_its_gift`.
- Element odds belong to the hitting weapon: a blade's COLD STEEL rolls the plain odds even when the bow's element is a +; the Penitent's forms roll the + odds (`Effects.plus_of`).

## How to get to it (user POV)

- The chapel is at the north of the map, up its aisle to the altar (the relic's front is `odditron.data.front`, about (29, -48)). It wakes after the organ: the iron handle from the floodgate house fitted to the crank, the crank held until the organ is charged, then the hymn's three notes.
- Hold the weapon to offer, stand right up against the altar, and E.

## Driving it with tools/bow

Preconditions:

- A fresh launch. From the debug panel: `Hold waves`, `God mode`, `+5000 pts` twice, `Open gates` (for the walk) and `Wake relic`.

- **To the chapel.** Walk from the camp by waypoints round the campfire and up through the Barricade, the smithy's lane and the east side of the village: (0.5, 47.5), (3.5, 30), (6.5, 27), (18.5, 22), (33, 22), (45, 6), (48.5, 1), (49, -1), (42.5, -7.5), (34.5, -22.5), (31, -26), (29.5, -28), (29.5, -29), then the altar front. About 45 s of walking.
- **Offer the knife.** Press 2, then at the altar `hud.prompt == 'E   OFFER THE KNIFE   3000'`; E: `odditron.use == 'take'`, `player.weapon == 'bow'`, `player.slots[1] == ''`, 3000 spent.
- **Its gift.** Wait for `odditron.use == 'ready'`: `player.melee.perks == [odditron.perk]`, the reel's `hud.roll.text` is the gift's name, the prompt is `E   TAKE THE KNIFE`.
- **Back.** E: `player.weapon == 'knife'`, `rig.knife.visible`, and the next offering costs 5000.
- **Remade.** `Penitent in hand` from the debug panel (the knife laid at his feet), E at the altar (`OFFER THE PENITENT   3000`), wait for `ready`: `player.melee.form` is one of the three and `player.melee.name` its name; E takes it back: `hud.slots[1].name == player.melee.name`, `rig._pen_color` the form's colour.
- **Whole journey:** `tools/bow drive odditron-melee [--headless]`.

## Gotchas

- The reel is random: assert membership (`['leech', 'quicksilver', 'bloodletter', 'cold_steel'].has(odditron.perk)`), not a particular gift.
- The gift lands on the weapon when the reel settles (`granted`), before it is taken back. If he dies mid-offer, `cancel` grants it and gives the weapon back.
- `walk_to` goes straight: keep the waypoints, the village's houses and fences sit between them. The inn's back door at (48.5..51, 0) catches a hunter who reaches (48.5, 1) loosely and turns for (49, -1) on its west post; `weapons-together` squares on to it at (49.75, 1.2) first.
- Journey expressions can't reach `Melee`; read `player.melee` or call `odditron.gift_info(id)` on the instance.
