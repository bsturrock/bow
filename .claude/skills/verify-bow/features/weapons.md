# Weapons

The hunter carries the bow (slot 1) and the machete (slot 2). The HUD's bottom-left shows both, with the one in hand lit, and his hands change what they hold.

## Sub-features

- `weapon-keys`: 1 takes the bow, 2 the machete.
- `weapon-last`: Q goes back to the last weapon.
- `weapon-wheel`: the mouse wheel cycles to the next.

## How to get to it (user POV)

- Press 1, 2 or Q, or roll the mouse wheel, at any time outside a menu.

## Driving it with verify.sh

Preconditions:

- A fresh launch: the bow in hand.

- **Machete.** Press 2. Step `press 2`. `player.weapon == 'machete'`, and the screenshot shows the blade.
- **Back.** Press Q. Step `press Q`. `player.weapon == 'bow'`.
- **Wheel.** Roll the wheel down. Step `click button 5 at (640, 400)`. `player.weapon == 'machete'`.
- **Bow.** Press 1. Step `press 1`. `player.weapon == 'bow'`.
- **Whole journey:** `tools/verify/verify.sh drive switch-weapons [--headless]`.

## Gotchas

- The wheel switches at most once every 0.18 s (`wheel_t`). Wait between wheel clicks.
- Inside the workbench, organ or shrine panels the number keys belong to those panels, not the weapons.
