# Bowhunter verification map

This folder is the maintained source for verifying what a player of Bowhunter can do. Read this index before driving the game, then use the matching feature file as the recipe. The harness is `tools/bow` (see `../SKILL.md`).

## Baseline preconditions

- `tools/bow doctor` passes: Godot 4.7.2, the project imported, no stray verification instances.
- If the user's own Bowhunter window is open, drive with `--headless` only.
- Every `drive` is a fresh launch of `game.tscn` on Hallowmere: the hunter at the camp (2, 53), 0 points, a full quiver of 50, every gate shut, the first wave due after the intro line.
- Never drive a Godot instance this run did not start.

## Driving conventions

- Start every journey from that fresh launch. Journeys share no state.
- Set preconditions a player could set through the debug panel (backtick, then `click_button`): `Hold waves`, `God mode`, `+5000 pts`, `Open gates`, a spawn button. Use a `stage` step only for what no player could do. It never proves the behaviour under test.
- Move with `walk_to` (WASD steering) and waypoints round props. Act with the real keys (`press E`, `press 2`) and mouse (`aim_at`, `click`, `fire_until`).
- Buttons are found by their text: the debug panel's labels are mixed case (`God mode`, `+5000 pts`), and the pause menu's are upper case (`RESUME`, `RESTART`, `QUIT`).

## Proof and skip reporting

- A proof is a run directory under `.verify/<journey>/` whose `result.json` has `"pass": true` and `"script_errors": 0`.
- Assert the state before the action and after it, plus a second effect a player would notice (points spent, the hunter walking through, a kill counted).
- Visual claims need a windowed run, and someone has to look at its PNGs. A headless pass proves logic and input only.
- Report the entry point each run used. When an entry point could not be driven (the user's game was open, so no window), say so rather than counting a headless run as visual proof.

## Feature entry contract

Each feature file starts with an H1 and one paragraph on what the player sees, then exactly four H2s in this order: `Sub-features`, `How to get to it (user POV)`, `Driving it with tools/bow`, `Gotchas`. The driving section starts with `Preconditions:` and pairs each player action with the exact command or journey step and its observable result.

## Features

- [Gates](./gates.md): buying a paid gate with E, and walking through where it stood. Journey `buy-gate`.
- [Combat](./combat.md): aiming and shooting a zombie until it drops, points and kills; the bow held at full draw. Journeys `shoot-zombie`, `bow-holds-full-draw`.
- [The hunter](./hunter.md): his look, and the cape that streams behind him as he moves. Journey `hunter-cape-look` (windowed shots).
- [Weapons](./weapons.md): switching between the bow and the melee weapon (the knife, the Penitent) with 1, 2, Q and the wheel; the lantern that comes with the blade and goes out when the bow is drawn; the knife's one stab; ranks at the workbench for the weapon in hand; a replaced weapon laid down and taken back. Journeys `switch-weapons`, `lantern-in-the-off-hand`, `lantern-with-the-blade-away`, `odditron-with-the-lantern`, `knife-bench-and-penitent`, `bench-refuses-the-relic`.
- [The Odditron](./odditron.md): the relic on the chapel's altar takes the weapon in hand: a power for the bow, one of its own gifts for the knife or the machete, a new form for the Penitent. Journeys `odditron-melee`, `weapons-together`.
- [The machete quest](./machete.md): the smith's pattern shot down from over the hearth, bog iron dug from the red mud with the shovel, smelted under the bellows and hammered on the anvil, the antler off the lean-to's skull, the machete made at the mill's bench with the knife laid there. Journey `machete-the-whole-quest`.
- [Special zombies](./special-zombies.md): the groundskeeper on his rounds in the east graveyard, the shed key he drops, and the inn's room list. Journeys `groundskeeper-key`, `inn-room-list`.
- [Pause](./pause.md): Esc pauses the game, and the menu's RESUME carries on. Journey `pause-menu`.
- [Places](./places.md): the HUD names the area, building or room the hunter has settled in. Journey `place-names`.
- [Fires and lamps](./fires.md): open fires burn lower, redder and smokier the harder it rains, lanterns and indoor fires don't; the nearest cast shadows. Journeys `fires-in-the-rain`, `shrine-candles-look` (windowed shots).
- [Eras](./eras.md): the lantern's ring shows the past; the hostel whole inside it, solid as drawn. Journeys `ring-at-the-hostel`, `lantern-no-lab-behind-the-wall`, `drowned-light-in-the-cave`.
- [The Drowned Lantern](./lantern.md): the inn's empty hook, the gibbet's board, the rope on the strand's capstan, the rope down the well, the well's glow at night; then down into the Reeve's Way: the lantern dark on its stone, woken at the lit puddle, carried, dying and dipped, the falls, the strongroom's chest, the reeve's hatch. The lantern carried in the off hand. Journeys `lantern-the-name`, `lantern-down-the-well`, `lantern-in-the-off-hand`, `lantern-put-away-in-the-tunnel`, `lantern-reeves-way-look` (windowed shots).
- [The Drowned Light](./drowned-light.md): the lantern quest's reward: F sends the whole map sixty years back for 15 seconds, a reprieve: the dead it reaches walk at peace. Journeys `drowned-light`, `drowned-light-reprieve`.
