# Weapons

The hunter carries the bow (slot 1) and one melee weapon (slot 2): the knife at the start, the Penitent once he takes it from Edmund's body, the machete once he makes it at the mill's bench ([machete.md](./machete.md)). The HUD's bottom-left names both, with the one in hand lit, and his hands change what they hold. The smithy's workbench ranks up whichever weapon is in his hand.

## Sub-features

- `weapon-keys`: 1 takes the bow, 2 the melee weapon, with the Drowned Lantern beside it if he carries it.
- `weapon-last`: Q goes back to the last weapon.
- `weapon-wheel`: the mouse wheel cycles to the next.
- `weapon-off-hand`: slot 2 is the melee set: the blade, and the Drowned Lantern in his other hand once he has it (`player.lantern_in_set`). What he holds follows the slot alone: with slot 2 drawn the lantern is in hand (`player.lantern_drawn()`), with slot 1 it is out and on his belt. 1, 2, Q and the wheel always work. Taking the lantern draws the set. Offering the blade to the Odditron leaves the lantern alone in the set, his weapon hand empty (`player.weapon == ''`): nothing to loose or swing, and a burning lantern keeps burning. Without the lantern the bow is drawn (`Player.give_up`). A bow coming back from the Odditron is drawn unless the lantern is burning in his hand. Slot 2 wears a small lantern mark, lit or dark (`hud.lantern`). Journeys `lantern-in-the-off-hand`, `lantern-with-the-blade-away`, `odditron-with-the-lantern`, `lantern-put-away-in-the-tunnel`, unit tests in `test_player`.
- `knife`: short (1.3 m), one zombie a stab, the nearest in front even with more in reach (`cleave` 1). 60 flat damage: one stab drops a round-1 walker, two from round 2 to 9, three or more from round 10 (`Horde.wave_hp`). Its moves are in `melee-swings`; the machete's sounds higher and quieter (`knife_swing`, `knife_hit`). Journey `knife-bench-and-penitent`.
- `melee-swings`: each blade plays a run of real moves, one a click, the next move each cut and back to the first after 0.6 s idle (`Player.combo`, `Swings.COMBO_RESET`): the knife a hook, a backhand and a diagonal stab; the machete a flat sweep, a rising backhand and an overhead chop; the Penitent an overhead slam and a horizontal wheel, its head landing in front at the hit. Every weapon in the right fist sits in a hammer grip (`HunterRig.in_fist`): the handle's centre (`HANDLES`) in the fist, the weapon across the forearm and out of the thumb side, so a hanging arm points it forward and a raised forearm points it up, tilted by the wrist's `ulnar` deviation and turned by its `pronation`. The moves are a table of keyed channels (torso, arm, forearm, ulnar, pronation, the free arm) in `Swings.MOVES`; the hit still lands at the weapon's `hitAt`, mapped onto each move's contact. A faint trail follows the blade for 0.12 s (`BladeTrail`): steel, a gift's colour, or the Penitent's glow. `tools/bow swings` draws every move from the game camera headless (filmstrips, the hit frame boxed red, per-move metrics, the grip's angle to the forearm among them); unit tests in `test_swings`; journey `melee-swings-look` (windowed, slowed to an eighth) shoots each knife and machete move mid-cut.
- `melee-aim`: a blade aims like the bow. Walking free he faces the way he moves with the blade carried low; a click turns him to the cursor at once and the cut lands there; he stays turned to it for `Player.FACE_SHOT` after the last cut; right click holds a raised guard squared to the cursor at `Melee.GUARD_SLOW` of the walk, no sprint, the legs on the bow's aim gait. The red cursor dot asks whether a cut toward the cursor would land (`player.reaches`). Unit tests in `test_melee_aim`.
- `melee-ranks`: at the workbench, the panel and keys 1 to n follow the weapon in hand (`Workbench.keys(player.weapon)`): the bow's five rows, the knife's Damage and Swing speed (4 ranks each, 300 + 150 a level), the machete's Damage, Swing speed and Edge (500 + 250 a level). The Penitent has no rows: the bench can't work a relic. With it in hand, E at the bench rings the relic on the anvil (`hit_metal`) and opens nothing, and taking it up with the panel open closes the panel. Ranks live on the weapon (`w.ranks`, `Melee.LADDERS`, `Ranks`). Journeys `knife-bench-and-penitent`, `bench-refuses-the-relic`.
- `laid-weapon`: gaining a melee weapon never loses the old one. Taking the Penitent lays the knife (ranks and all) where the Penitent lay; E there offers TAKE THE KNIFE, which swaps them back and leaves the Penitent in its place (`LaidWeapons`, `player.wield`). Two weapons never lie on each other: one laid where another lies goes beside it, so each is offered from its own side. The prompt shows within 1 m of the weapon's own footprint (its mesh's bounds), not of a fixed square. Journey `knife-bench-and-penitent`, unit tests in `test_melee`.
- `odditron-gifts`: the Odditron takes the knife, the machete or the Penitent as it takes the bow: gifts for the blades, forms for the Penitent. See [odditron.md](./odditron.md).

## How to get to it (user POV)

- Press 1, 2 or Q, or roll the mouse wheel, at any time outside a menu.
- The workbench is the timber bench with the vise against the smithy's west wall, under the tool board (behind the smithy's locked east door): E opens it, 1 to n or a click buys a rank for the weapon in hand, E closes it.
- The Penitent drops where Edmund falls in Anselm's lab.
- Debug panel (backtick): Knife in hand, Machete in hand, Penitent in hand draw that blade at once, laying the one it replaces beside him. Journey `debug-blades-in-hand`.

## Driving it with tools/bow

Preconditions:

- A fresh launch: the bow in hand, the knife in slot 2.

- **Knife.** Press 2. Step `press 2`. `player.weapon == 'knife'`, `rig.knife.visible`, and the screenshot shows the blade.
- **Back.** Press Q. Step `press Q`. `player.weapon == 'bow'`.
- **Wheel.** Roll the wheel down. Step `click button 5 at (640, 400)`. `player.weapon == 'knife'`.
- **Bow.** Press 1. Step `press 1`. `player.weapon == 'bow'`.
- **Whole journey:** `tools/bow drive switch-weapons [--headless]`.
- **One stab, the nearest only.** `Walker` from the debug panel, wait for `hud.melee_hot`, one left click: `combat.stats.kills == 1`. Two walkers, one stab: one falls, the other keeps `horde.wave_hp(1)`.
- **A knife rank.** With the knife in hand at the bench (`bench_front` (11.75, 30.75), the smithy's door opened with `Open gates`), E, then 1: `player.melee.dmg == 70.0`, 300 points spent, `player.bow.ranks` untouched.
- **Laid down and taken back.** `Lab: boss now`, wait for `edmund.mode == 'boss'`, `Lab: pylons down` and `Lab: wound Edmund` until `lab.state == 'done'`; walk to `lab.data.items.penitent.at`; E takes the Penitent (`laid.laid[0].weapon.id == 'knife'`), E again takes the knife back (`laid.laid[0].weapon.id == 'penitent'`).
- **Whole journey:** `tools/bow drive knife-bench-and-penitent [--headless]`.
- **The bench refuses the relic.** `Penitent in hand` from the debug panel, walk to the bench, E: `sfx.played.has('hit_metal')`, `not workbench.open`. 1 then E opens the bow's five rows; Q closes them. `tools/bow drive bench-refuses-the-relic [--headless]`.

## Gotchas

- The wheel switches at most once every 0.18 s (`wheel_t`). Wait between wheel clicks.
- Inside the workbench, organ or shrine panels the number keys belong to those panels, not the weapons: close the bench (E) before switching.
- A dead zombie leaves `horde.zombies` at once: assert on `horde.zombies.size()`, not on a dead one's index.
- Journey expressions can't reach global classes (`Melee`, `Ranks`, `Horde`): call statics through an instance (`horde.wave_hp(1)`) or read the dictionaries (`player.melee.ranks`).
