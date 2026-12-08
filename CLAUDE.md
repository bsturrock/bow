# Bowhunter

A Godot 4.7 port (GDScript, Forward+, Jolt) of the web game Bowhunter: an isometric zombie-wave shooter on the map Hallowmere, with quests in its buildings. The main scene is `game.tscn` (`scripts/game.gd`). The map's layout is `assets/maps/hallowmere.json`. The web game is frozen as reference in `reference/web-src/`.

Run everything through `tools/bow` in Git Bash: play, demos, tests, journeys, the formal check, soak, perf, audits, asset builds. `tools/bow help` lists the commands. Godot isn't on PATH on this PC.

## Rules

| Rule | Enforced by |
|---|---|
| The user plays the game while you work. Never open a Godot window over theirs, and never close it. | `tools/bow` refuses windowed runs while their game is open, and `tools/bow cleanup` kills only what the CLI started. |
| Prove a gameplay change in the real game, not only in unit tests. | The `verify-bow` skill (`tools/bow drive`). |
| A change to the lab quest keeps it finishable, and its door, alarm and cage in step. | The `verify-lab-quest` skill (`tools/bow formal`). |
| No faces flush with each other in different colours: they flicker. | `test_no_flush_faces_in_different_colours`. |
| Never commit or redistribute the raw Mixamo FBX. | `.gitignore` (`assets/src/`). |
| Stage files by explicit path, never `git add -A`. Untracked audio got swept into a commit once. | Judgment. |
| Commit each step, and push to `origin master` when work lands. | Judgment. |
| Name each new sound file for the user to approve before it's generated or downloaded, then credit it in `assets/audio/CREDITS.md`. | Judgment. |
| Keep the look (the BhMat shaders) and the camera: isometric, orthographic, yaw 45°, pitch 30°. | `IsoCamera.YAW` / `PITCH`; judgment for the look. |
| A building's walls between the hunter and the camera drop whole to ankle height. Door frames stay up, front doors go on south or east walls, and there's no see-through cut-out around the hunter. | Judgment. |
| Quests: the E prompt shows only right up against a thing (about 1 m), each line is said once, and the scene tells its own story. | `test_gates.test_either_side_and_out_of_reach`, `test_barks.test_once_waits_for_quiet_and_only_once`; judgment for the rest. |
| Sounds are visceral. There's no points sound. | Judgment. |
| Tuning the user set (walk 3.2 m/s, quiver 50, sprint 6 s / refill 4 s, aim speeds) changes only on their word. | The constants in `scripts/player.gd` and `scripts/bow.gd`. |

## Comments

- Default to zero comments. Write self-documenting code via clear variable and function names.
- Never write comments that narrate what the code does or summarize changes you just made.
- Only add a comment to explain *why* a non-obvious workaround, business rule, or edge case exists.
