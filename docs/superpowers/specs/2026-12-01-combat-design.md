# Godot port, stage 2: combat — design

**Goal:** the core loop plays in Godot: the hunter fights waves of zombies with bow and machete in
the isometric camera, with ragdolls, gore, crawlers and the reworked explosive arrow. Built on the
look test project (`/Users/brandon/bowhunter-godot`) and its Hallowmere slice as the arena.

**Reference:** the web game (`/Users/brandon/bowhunter`, branch `feedback-1`). Unless this spec says
otherwise, numbers and behaviour match it — the source file is named for each system so the port
can copy constants rather than re-tune them.

## Decisions already made

- Camera: **isometric** only (orthographic, yaw 45°, pitch 30°). Today's camera stays in the look
  test for comparison but nothing is designed for it.
- **No see-through cut-out** around the hunter.
- **Walls lower instead** (Zomboid style) when a building hides the hunter, and **interiors the hunter
  cannot see into are black**.
- Sound: **real recordings, visceral** (user feedback); the web synth only as a stopgap.
- The look stays as the look test made it (shared `BhMat` shaders).

## Scope

In: hunter (move, sprint/stamina, bow hip/aim, machete, slot switch, health, death), arrows
(flight, drop past range, sticking, pinning, pickup), zombies (5 variants, rise, flow-field
chase, attack, stagger, recycle when lost), waves (counts, HP, spawn gaps, 30 s break, N to call),
damage model (parts, headshots, live arm loss), ragdolls and gore, **crawlers**, **explosive arrow
(reworked)**, wall lowering + interior darkness, sounds, a minimal HUD (health, stamina, ammo,
wave, points, crosshair, popups), a debug panel.

Out (later stages): bench, perks other than the explosive toggle, machines, buffs, quests, satchel,
voice, minimap, the real maps.

## Systems

### Hunter — port of `entities.js` Player, `weapons.js`, `characters.js`
Same speeds (walk 2.5, sprint 5.6), stamina (2.2 s drain, 3.5 s refill, 1 s delay, 0.4 recover),
hip range 11 m / aim range 20 m, spread, draw and cooldown, machete swing arcs and damage. Mouse
aims by projecting the cursor onto the y = 1.15 plane through the orthographic camera. The camera
leads toward the cursor and widens slightly while aiming, as today. WASD is screen-relative.

### Arrows — port of `arrows.js`
Flight, gravity dive past range, stick in world/bodies, pin ragdoll parts to walls, pickup radius,
quiver count. High-target projection logic (`overTarget`) is not needed in this stage.

### Zombies and waves — port of `entities.js` Zombie/VARIANTS, `nav.js`, `main.js` wave code
Walker, jogger, runner, brute, hulk with today's speeds/HP/damage and wave curves (`waveCount`,
`waveHp`, `maxAlive`, `spawnGap`, `pickVariant`). Flow field on the same 1 m grid built from the
exported colliders. Rise-from-ground spawns at points along the slice edge and in the graveyard.
Stragglers more than 64 m (path distance) away for 8 s are recycled — the user likes this, keep it.

### Physics — Godot's Jolt
Ragdolls are box bodies per rig part with cone-twist joints (limits from the rig defs). The
**static world is complete**: every collider becomes a static body at its full height, every room
gets a ceiling slab at wall height, the ground is a plane. Rig parts use continuous collision
detection and impulses are capped, so **nothing passes through walls or roofs** (feedback #6).
Corpses sink after the same delay as today.

### Gore — port of `gore.js`, `fx.js`
Wounds on parts, spurts from stumps, blood pools, sprays, particle bursts (simple box particles,
same palette).

### Crawlers (new)
A zombie that loses a leg (upper or lower) drops and crawls:
- Leg loss from an arrow: legs hit with a strong shot (power > 0.7) sever 15% of the time.
- Leg loss from an explosion: each leg within the blast has a 50% chance.
- Crawling: pulled along by the arms at 0.9 m/s (walker) to 1.4 m/s (faster variants), low profile,
  bite range 1.1 m, same damage; a crawl pose and gait of its own.
- Crawlers still count for the wave and are still recycled when lost.

### Explosive arrow (reworked, feedback #5)
- Lodges in whatever it hits. In a zombie: a 0.6 s fuse with a fizz and a dull glow under the skin.
- Then that zombie **bursts from the inside**: most joints sever, parts fly with the blast, gore
  chunks and a heavy blood spray, a brief dark-red flash and a puff of smoke — **no fireball**.
- Smaller blast: radius **2.5 m** (today 4.2), damage falling off with distance, walls block it,
  can take legs off (crawlers) and arms off.
- Lodged in the world: a small burst of dirt or stone chips, same radius and damage.
- In this stage it is a debug toggle; the perks stage hooks it to the real perk.

### Wall lowering and interior darkness (new)
- **Occluders** are the buildings and indoor zones of the slice. The exporter tags every mesh group
  with its occluder id (building root or indoor zone) and exports each occluder's footprint rects,
  wall height and room rects.
- Each frame a ray runs from the hunter's chest toward the camera. If it passes through an
  occluder's footprint below its wall height, that occluder is **lowered**: its roof hides and its
  walls slice down to the 1.8 m cut with dark tops, exactly like being inside. It rises back when
  the hunter is clear. Changes ease over 0.15 s.
- Trees the ray passes through fade to 30% opacity (the trees nearest the camera only).
- **Darkness:** every room rect whose roof is off is checked for line of sight from the hunter
  (rays to sample points in the room, blocked by walls, masonry and closed gates but not
  furniture). A room the hunter can't see into renders **black**: floor, furniture and any zombie
  inside. Rooms he stands in or sees into through a door or window render normally. Darkness eases
  in and out over 0.25 s. Implemented in the shared shader (up to 16 nearby room rects as uniforms),
  so zombies hidden in dark rooms vanish with them.

### Sound (user feedback: more visceral, less arcade)
Real recordings, licensed for a commercial release (CC0 first; CC-BY only with an entry in
`assets/sfx/CREDITS.md`; never NC). Each file is named before download for the user to approve.
- **No points sound** at all.
- **Bow:** draw creak, release thrum, string slap.
- **Arrow in flight:** a short whoosh that follows the arrow, pitched by speed.
- **Impacts by surface:** flesh = wet thud / slosh with gore on heavy hits; wood = thunk;
  stone and metal = clink / chip; earth = dull thud. Every collider and floor carries a surface tag
  (exported: building walls wood, church/crypt/masonry stone, gates by style, iron fittings metal,
  ground by zone floor).
- **Pickup:** an arrow pulled free and slid into the quiver (soft wood/leather), not a chime.
- **Gore:** limb tear, the explosive burst, blood splatter, bodies hitting the ground.
- **Machete:** swing whoosh, chop into flesh, hit on wood/stone.
- **Zombies:** groans, attack lunges, deaths; footsteps on earth and stone for the hunter.
Several variations per sound, random pitch ±6%, played positionally through a pool of
`AudioStreamPlayer3D`s. Whatever the combat stage needs and isn't sourced yet falls back to the web
game's synth rendered to WAV (`OfflineAudioContext`), so nothing is silent while sourcing goes on.

### HUD and debug
HUD: health and stamina bars, ammo, wave number and "N LEFT" / "NEXT WAVE IN" (with "N TO CALL IT"),
points, crosshair with aim ring, popups (HEADSHOT, DISMEMBERED, CRAWLER…), same fonts and colours as
the web HUD. Debug panel on ` : god mode, infinite arrows, spawn variant, skip wave, explosive
arrows on/off, ragdoll test.

## Testing

Logic runs headless: `godot --headless --path . -s res://tests/run.gd` runs scenario tests
(waves start and end, zombies reach and hurt the hunter, arrows kill and stick, leg shots make
crawlers, explosive arrow bursts and only within 2.5 m, ragdolls never end up inside a wall or
above a ceiling after 300 random explosions, recycle of lost zombies). Rendering checks use the
`--shots` mode: wall lowering and darkness from fixed spots. Performance: 60 fps with 30 zombies and
20 ragdolls on screen.

## Build order

1. Hunter, aim, camera, HUD basics, arrows into the world.
2. Zombies, nav, waves, melee, damage, death.
3. Ragdolls on Jolt, gore, live arm loss, crawlers.
4. Explosive arrow rework.
5. Wall lowering and darkness.
6. Sounds, debug panel, performance pass.
