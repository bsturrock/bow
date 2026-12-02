# Line of sight (2026-12-02)

The user: "zombies can only be seen if they are in your cone of vision", and line of sight decides what
you see of buildings: through glass windows and doorways, a room you can see into shows whole (its layout
and furniture), but only the zombies in your actual line of sight show.

## Settled with the user

| Question | Answer |
|---|---|
| Cone width | 120°, pointing where the hunter faces (toward the cursor) |
| Close by | Zombies within about 2 m show outside the cone (he senses them) |
| Showing the cone | The world outside it dims a little, so the cone reads and zombies don't vanish at random |
| Windows from outside | Looking into a building through a window or doorway lifts its roof; the room seen shows, the rest stay dark |
| Appearing | Try both a fade and a plain pop (a debug toggle) |

## Rules

- **Seen:** a living zombie is seen when it's within 2 m, or inside the cone, and in both cases nothing at
  eye height stands between them: building walls, shut doors and tall stone stop the eye; windows (above
  the sill), doorways, trees and furniture don't. A small margin past the cone's edge keeps one that's
  seen from flickering at it.
- **Unseen zombies** aren't drawn: not their bodies, the arrows in them, their shadows. They still groan
  and snarl, so sound warns of them. A body is always drawn: the dead show wherever they fall.
- **Fade or pop:** fading dissolves a zombie in or out over a quarter second (a dither, like the trees);
  popping shows or hides it at once.
- **Aim:** an arrow doesn't bend toward a zombie the hunter can't see.
- **The cone on screen:** the ground, buildings and everything else outside the cone (past the 2 m ring)
  are drawn darker, with a soft edge.
- **Rooms:** a room is seen when a sight line reaches one of its sample points through the cone (or
  within 2 m), or the hunter is in it. A seen room shows whole. Rooms of an opened building that aren't
  seen go dark, as now, so a room behind him darkens when he turns away from its doorway.
- **Peeking in:** a building whose room he can see into from outside, within 12 m, opens like one he's
  inside (roof off, the walls on the camera's side down), and closes again a moment after he looks away.

## Not now

- Light: the dark (night, unlit rooms) doesn't hide zombies yet; the belt torch and night visibility
  come with it.
- Hearing as a game mechanic (zombies hearing him): later.
