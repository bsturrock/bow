# Pause

Esc pauses the game and shows a menu (RESUME, RESTART, QUIT). RESUME, or Esc again, carries on where it stopped.

## Sub-features

- `pause-open`: Esc pauses the scene tree and shows the menu.
- `pause-resume`: RESUME unpauses and hides the menu.
- `pause-restart`: RESTART reloads the scene.

## How to get to it (user POV)

- Press Esc with no panel open (Esc closes the debug panel first if it's open).

## Driving it with verify.sh

Preconditions:

- A fresh launch with no panel open.

- **Pause.** Press Esc. Step `press ESCAPE`. `get_tree().paused and pause_menu.visible`, and the screenshot shows the menu.
- **Resume.** Click RESUME. Step `click_button "RESUME"`. `not get_tree().paused and not pause_menu.visible`.
- **Whole journey:** `tools/verify/verify.sh drive pause-menu [--headless]`.

## Gotchas

- Esc closes the debug panel before it pauses. Close the panel first.
- `pause-restart` and QUIT end the run's scene, so a journey can't make assertions after them. Put them last, or leave them out.
