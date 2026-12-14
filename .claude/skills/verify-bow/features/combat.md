# Combat

The hunter shoots arrows at the mouse with the left button (right button held to aim). A zombie hit enough times drops, the kill pays points and the arrows stay stuck in the world until picked up.

## Sub-features

- `shoot-click`: a left click fires an arrow toward the mouse, and the quiver count goes down.
- `shoot-kill`: arrows that hit bring a zombie down. The kill counts and pays points.
- `shoot-aim`: holding the right button aims (slower walk, tighter spread).
- `shoot-full-draw`: the string comes back to full draw and stays there for as long as he aims, after the first draw and after every shot.

## How to get to it (user POV)

- Wait for a wave (or press N to call it), or spawn one from the debug panel's SPAWN row.
- Put the mouse on a zombie and left-click.

## Driving it with tools/bow

Preconditions:

- A fresh launch, with waves held and god mode on so only the spawned walker is in play.

- **Set up.** Open the panel, then click `Hold waves`, `God mode` and `Walker`. Steps `press BACKTICK`, then `click_button` on each label, then `press BACKTICK`. `horde.zombies.size() == 1 and horde.zombies[0].alive`.
- **Aim.** Put the mouse on the walker. Step `aim_at expr horde.zombies[0].pos + Vector3(0, 1.2, 0)`. The screenshot shows the reticle on it.
- **Shoot.** Click until it drops. Step `fire_until until combat.stats.kills == 1, aim (same), every 0.6`. The log shows the number of clicks (about 6 at wave 1's health).
- **Paid.** `combat.stats.kills == 1`, `combat.points > 0`, `player.ammo < 50`.
- **Whole journey:** `tools/bow drive shoot-zombie [--headless]`.
- **Hold the aim.** Steps `mouse_down button 2`, then `steady expr rig.nock.y`. `rig.nock` is the string's middle in the bow's own frame, so it doesn't move with him. Journey `bow-holds-full-draw` does it before a shot and after one, and films the hold when windowed.

## Gotchas

- A dead zombie leaves `horde.zombies` once its body goes to ragdoll, so `horde.zombies[0]` fails after the kill. Count kills with `combat.stats.kills`.
- Expressions don't short-circuit: `list.is_empty() or list[0].alive` still indexes the empty list.
- A spawned walker stands right ahead of the hunter, so `aim_at` its torso, not the ground.
