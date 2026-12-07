# Handoff: 2026-12-02

The Godot 4.7 port of Bowhunter (a low-poly bowhunter zombie survival game) is aimed at Steam. This
note is for picking the work up on another machine. The web game (Three.js, repo `bowhunter`)
stays frozen as the visual and behavioural reference. New gameplay work goes here.

## Where things stand

**Latest session (2026-12-02, evening, PC):** the user's playtest fixes and the handoff's open bugs (see Open
items: all fixed, awaiting the user's look), the perf rerun on the new CPU, and the sprint, which now plays the
user's Mixamo Fast Run. The user also sent concept art for the Odditron (below, "Next up"). The user
liked the build ("game is great fun to play").

The **combat stage is complete** (spec `docs/superpowers/specs/2026-12-01-combat-design.md`):

| Step | What | Commit |
|---|---|---|
| 1 | Hunter, aim, iso camera, HUD, arrows into the world | 63af05b … 990363c |
| 2 | Zombies (Mixamo-baked walks/attacks), nav flow field, waves, arrow and machete combat, death | 93c3dbc, be6a793 |
| 3 | Jolt ragdolls that stay inside walls, pins, head bursts, gore, live arm/leg loss, crawlers | 5441ec7 |
| 4 | Explosive arrow: lodges, 0.6 s fuse, bursts from inside, 2.5 m blast, detonation flash | 5f90250, 93835f8 |
| 5 | Walls in front of the hunter drop to 1 m; rooms he can't see into go black; trees in front thin out | b12ad5d, fb0363a |
| 6 | Debug panel on the backtick key, perf pass | 198d6d1 |

Sound effects (ElevenLabs-generated, `assets/audio/sfx`, cues in `scripts/sfx.gd`) were done by a
second Claude session in parallel.

**The map stage is under way** (plan `docs/superpowers/plans/2026-12-01-map-1-hallowmere-greybox.md`).
Hallowmere's main loop is now the default map, as a greybox: eight areas in a ring, three walk-through
buildings and eight paid gates (E buys one). Steps 1 to 4 are done:
- step 1: the layout data;
- step 2: the world data;
- step 3: gates;
- step 4: the meshes and the switch.

Step 5 is the playtest pass. The old village-to-church section (`assets/slice/`, exported from the
web game) is still there behind `--map slice`, and the demos and `--horde-perf` use it.
The rough build-out (plan `2026-12-01-map-2-hallowmere-buildout.md`) has steps 1 to 3 in: building
looks, ground palettes and paths, tree shapes, cover with shape. Polish passes come later.

**The fletcher** (user, 2026-12-02: "a craft arrows option at camp that costs like 750"; `scripts/fletcher.gd`,
`MapBuilder._fletcher`): a table by the camp's fire (shafts, fletching, a glue pot, a stool). E right at it
fills the quiver for 750 points (not with it full, or short); for now it plays the workbench's upgrade sound.

**The workbench** (user, 2026-12-02; `scripts/workbench.gd`, `Bow.STATS`): against the smithy's back
wall (the anvil is scenery, to be dressed in a polish pass). Standing in the smithy, E at it opens a panel
for the weapon in hand: its picture (a copy of the bow turning in a SubViewport of its own), its name
("Longbow") and level, coloured by the level (white at 1, green at 10, blue at 20, magenta at 30; gold is
kept for the powers), the next upgrade's price against his points, and five stats, each with six ranks:
each line its own way to kill faster (user, 2026-12-02: "if you aren't building damage all the way up
you are wasting your time"): damage (45 to 70, 100, 140, 190, 260, 350, about +40% a rank; the user needed
four shots and more by wave 10 with upgrades; and waves 1-10 are "basically easy mode" (user: farming and opening up the map; `Horde.EASY`):
health 60 to 114, walkers and a few joggers, 7 to 16 up at once; sprinters and brutes from 11, hulks 15,
health x1.13 a wave after), velocity (speed and impact together, so harder shoves and staggers too; arrows
pierce one more body at ranks 2, 4 and 6; impact passes limb-severing at rank 5 and pinning at 6), accuracy
(the spread, and headshots x2.6 to x4.6, the bow's `head`), shoot speed (0.9 s to 0.32), quiver (50 to 175
arrows, wider pickup). Each rank
is a weapon level, 30 in all. The price goes by the level, not the stat: 500, then 250 more each time (the
last 7,750; 123,750 for all 30), so every route costs the same and only the order is a choice. The mouse
shows while it's open: click a stat (or 1-5) to buy, E or Esc closes, walking off closes it; the bow
doesn't fire or turn meanwhile; the game doesn't pause (user). Steady growth on purpose: the perks
(powers) are the big spikes, and zombie health grows 8% a wave past wave 10. Only the bow so far: the
machete's upgrades come later. No sound on buying yet (it needs a name approved).

**Bow perks** come from the Odditron on the chapel's altar (below) and the debug panel. `scripts/bow.gd` holds the
workbench's ranks and the perks; the bow is rebuilt from scratch (base, ranks, perks) in place. `scripts/effects.gd`
ports the web's perk effects:
- Statuses are dice rolls per hit, none rare (`Effects` IGNITE / FREEZE / SLOW / ARC / STUN_CHANCE): fire
  45%; RIME freezes 25%, else slows 50%; LIVEWIRE arcs 65%, and locks each one it touches up 40%.
- A miss just lands: no fire or frost left on the ground (the web game's patches are gone).
- SPLINTERSHOT: a fan of three, costing one arrow; only the middle one can be picked up. An arrow
  whose line passes within 0.6 m of a zombie (`Combat.on_line`) goes for it, so aiming past one, or a
  side arrow brushing one, hits like aiming at it.
- LANCE: through three bodies.
- POWDER KEG: the explosive arrow, on 45% of shots (`Effects.EXPLODE_CHANCE`, rolled as it's loosed; the rest
  are ordinary arrows). The one it lodges in takes 1.5x the centre damage (`Combat.HOST_MULT`), not a
  certain kill: it bursts only if that kills it. Its blast carries the arrow's other perks.
- LIVEWIRE: arcs on through up to four more, never through walls, and locks them up.
- EMBER: burns and spreads to whoever a burning zombie touches; the body keeps burning.
- RIME: zombies wade at 45%, or freeze solid for a while; a chilled one shatters when it dies.
EMBER and RIME replace each other. Perk sounds (ignite, freeze, shatter, zap: ElevenLabs,
`assets/audio/sfx/perks/`) play only when a status takes, at the zombie (user: "just on effect when they
happen"): a perked arrow sounds like any other in flight and where it lands. A blast's fire or frost is
heard once, if it took on anyone.
Flight sounds stop when the arrow lands. Same-cue impacts within 60 ms and 3 m are one sound (a
volley would flam). A blast is the body or ground thump with the firecracker layer; the user's four-layer one (`explosive/boom`)
was tried and reverted, kept behind `Sfx.layered_blasts` (debug: 4-layer blast). Blasts play through the "Blast" bus, high-shelved -4 dB above 4.5 kHz (-9 from 2.5 kHz sounded muffled and far off) and low-shelved +3 dB below 180 Hz, the mids up (+2 dB at 320 Hz, +4 at 1 kHz), with a sub boom under them (the grenade take low-passed at 200 Hz, "BlastSub"); they fall off with distance at half the rate.

**Footsteps and rooms:** each step plays the floor under the foot (`Slice.floor_surface`): an outdoor
area's `step` in the map file (dry grass at the camp and the shore, lush grass in the graveyard and the
orchard, stone in the village square), dirt on the paths (mud while `Slice.raining`, a debug toggle until
weather exists), wood on the jetty and in the inn and mill, tile in the chapel. Indoors, sounds ring
(`Slice.space_at`): the chapel through the "Hall" reverb bus, the wood-floored buildings through "Room";
blasts go through the high shelf first ("BlastHall", "BlastRoom").

**Weather (rain, ambience only so far):** `scripts/weather.gd`: clear, drizzle, rain or storm, easing in
over 6 s. The user's rules (2026-12-02): the first wave is clear; each wave the weather moves one step at
most along clear <=> drizzle <=> rain <=> storm; it most likely holds (clear 75%, the rest 60%) until it
has held 3 waves, then more likely changes (clear holds 40%, the rest 30%); a rainy spell leans wetter
for its first 3 waves and drier after; after 6 wet waves in a row it only steps back toward clear
(`Weather.next_state`, tuned in a simulation: clear about 38% of waves, drizzle 41, rain 18, storm 4).
The debug panel's WEATHER row picks one and starts the count over. Rain streaks
(GPU particles round the view, thinned to a fifth while he's indoors) land on what's under them (a
heightmap of the scene round the view, plus a box over every roof) with a splash by what they hit (a
particle shader reading a 1 m map baked at setup): full on stone, boards and anything standing on the
ground, one small faint speck in ten on grass, dirt and mud, a ripple on water, nothing on or in a building
(its outline grown 0.8 m: the roof box's edge over a near wall shows on screen over the room). The scene
dims (to about 40% in a storm) and the fog thickens; lightning lights it by how close it struck. The rain
itself is unlit, so it's coloured by the scene's light (`Weather._apply_light`): down to 22% bright at the
darkest, its streaks 0.6 as opaque in a full storm (user, 2026-12-02: "heavy rain at night is pretty tough
to see"; it was a bright curtain over the dark). Sound in layers (user): a rain bed per state
crossfading with the rain, a wind bed on its own level (none in drizzle, 0.3 in rain, full in a storm)
that gusts and slants the rain with it, and lightning strikes, each a flash and its thunder: close (bright,
the crack at once), near (0.4-1 s after), distant (a flicker, 1.5-3 s after). A storm strikes every 7-18 s,
any kind; plain rain rolls far off every 30-70 s. All on the "Rain" bus, quieter and low-passed indoors
(the user likes that). Any rain makes the paths mud. Wet footsteps for other floors, and gameplay
effects, come later.

**Day and night:** `scripts/daylight.gd` (user, 2026-12-02): waves 1-5 day, 6-8 night, round again. Only
the light changes (the fight doesn't), and only between waves: dusk falls over the 22 s after wave 5,
dawn after wave 8, and a wave called early hurries what's left (3 s). Each hour (`Daylight.LOOKS`: day,
dusk, night) is set against today's look (the web's moonlit one): day about 1.65x brighter, so day under
rain (Weather dims 40%) comes out about today's ("rain is sort of the current darkness"); dusk warm; night
much darker (a tad more after the user's first look: sky 0.08, moon 0.21 against today's 0.45 and 0.90),
with the lanterns, fires and room lights up 1.4x ("light sources actually being helpful"),
and turned down to 0.35 by day. Weather dims whichever hour it is; lightning lights the scene as today's
look does, so a strike at night shows everything. The HUD's dial, top right (user: "a rotating sun/moon"):
the sun crosses its sky over the day's waves and the moon over the night's, moving as each wave's zombies
die, so it tells how long until dark. The debug panel's Time button (TOGGLES) steps day, dusk, night. The belt torch
(the old plan's craftable light) comes later. The user has played it and is happy with the night (2026-12-02).

**Line of sight** (user, 2026-12-02; spec `docs/superpowers/specs/2026-12-02-line-of-sight-design.md`,
`scripts/sight.gd`, Occlusion): the hunter sees a 120° cone where he faces, and a 2 m ring round him (he
senses those). A living zombie is drawn only if it's in one and nothing at eye height stands between them
(Occlusion's sight grid: building walls, shut doors, tall stone; windows above the sill and doorways let the
eye through), checked every 0.1 s each; else it isn't drawn at all (nor its arrows or shadow), though it
still groans. Bodies always show. It fades in and out over 0.25 s (a dither, `bh_seen`), or pops (debug
"Sight fade"). The cursor's aim assist and an arrow's bend only pick zombies he sees. Outside the cone
the world is drawn at 0.6 (`bh_face`, `bh_cone` shader globals; "a little", 0.7 hardly read). Rooms follow
the cone too: a room behind him goes dark when he turns from its doorway; one he looks into from outside
through a window or doorway, within 12 m, opens its building (roof off) like being in it. But only rooms he
knows (user): one he's been in, or in a building whose door or gate has been opened (`Occlusion.opened`).
From outside, a room he doesn't know stays dark and hides its zombies, so the smithy can't be seen into
before it's unlocked, nor the chapel before its gate is bought. Without a cone (debug "Sight" off) all of it
is off and buildings open as before. Cost: about 0.1-0.3 ms a frame (60 zombies). Not yet: darkness (night,
unlit rooms) hiding zombies; that comes with the torch.
- A room he can't see into is just drawn darker, not black (`bh_room_dim`, a project shader global; user,
  2026-12-02, after trying black and a few fogs: "lets just have it be dark in there, but not black -
  simple"). Its zombies aren't drawn while it's dark, even in a room he knows (`Occlusion.sees_into`;
  user: "rendered but darker than it actually is, no zombies"). In a room he's never been in, nothing in it is drawn (nor its shadow) and the building shows plain: one
  wall colour, no seams, trims or frames. MapMeshes tags each piece's role in its vertex alpha (the
  building, its floor, what's in it); the dark map's alpha says whether he's been in the room. Sweeping the
  cone used to blink a room seen through a window lit and black (user's recording): a lit room now stays
  seen until the cone is 15° past it (`Occlusion.ROOM_KEEP`), waits 0.6 s, and fogs over in 0.45 s.

**Zombie voices:** `scripts/voices.gd`: each zombie in earshot (26 m) groans every 6-16 s, and snarls
when it starts a swing or is within 2.2 m (every 2.5-4.5 s at most). Voices start at least 0.5 s apart and
no more than four in 2.5 s, so a horde never groans in chorus.

**Dialogue:** `scripts/dialogue.gd`: spoken lines (the user's, in the Ranger's voice) with subtitles timed
from a transcript, on a "Voice" bus, one at a time; the HUD draws the subtitle bottom centre. A map's
"<map>_intro" line plays 1 s in, and the first wave waits for it (Game._intro); the debug panel's VOICE row
plays any line, and the round-start sting (the user's, at every wave's start). The user doesn't like the
subtitles' look yet: a polish item.

**The first quest, the smithy** (user, 2026-12-02; `scripts/quests.gd`, `MapBuilder._smithy` / `_cart`): the
anvil, where the bow gets upgraded, is in the smithy, which stands closed in the village square's south-east
(where the open shed was): stone, 12 x 8.5 m inside, built like a map building (walls, frames, windows,
flagstones, roof) but standing in the village area, with a lamp inside, and windows in its east, south
and north walls (the north ones so he can see out the back: line of sight). Its double doors (2.6 m, no
bottleneck) are in the east wall, which the camera sees; they're a gate of their own (`SMITHY_DOOR` 101, a
`lock`, no cost or label, can't be bought). E at them: the door tried (`door_try_locked`) and "Locked. Bloody
typical. Must be a key about somewhere." The smith's cart lies on its back in the square's north-west (a
new turned-box piece, `obox`, for it and his skeleton pinned under it, dressed as the smith (user): a torn
leather apron, linen rags, a boot out past the cart, his hammer just past his reach, tongs): E there, the key's clink
(`key_pickup`) and "What's this, then? An old iron key. About time." Back at the doors, E: the key turns
(`key_unlock`), and when it's done the doors creak open (`door_open`; the door drops like the paid ones)
and "There we are. Let's see what the old smith left behind." The four door and key sounds are the
user's, kept apart for reuse on other doors. Each line waits for its sound effect to finish, and a second
at least (user): 1 s after the door's tried, 1.1 s after the key, 1.8 s after the doors open; and only the
first time (tried again, the doors just make their sound). E prompts only right up against a thing (1 m; paid gates 1.2 m, was 2.4:
user, no hand-holding). Over the doors hangs the smithy's sign: a board on an iron bracket, an anvil with
a hammer and tongs crossed over it (it drops with the wall). Inside: the forge and its hood, the anvil on a stump, a quench barrel, a bench of
tools. The anvil is scenery for now; its upgrade menu (the bench lines, for points) is next. The rest of the
square (the other shops) can be reworked, and the user may want the area and the interiors bigger after
seeing this first pass. The other takes of the three sounds are on the ElevenLabs flow "Bowhunter smithy
quest lines" if the user wants to swap one.

**The shrine and the hunter's buffs** (user, 2026-12-02; spec `docs/superpowers/specs/2026-12-02-shrine-buffs-design.md`;
`scripts/shrine.gd` the quest, `shrine_look.gd` what moves and lights, `buffs.gd`, `glyphs.gd`, `tones.gd`;
`MapBuilder._shrine` / `_keeper_shed` / `_bell` / `_desk`): a dormant open-air shrine in the orchard's south-west
(-53.6, 31.5), its back to the river, its face east to the camera, about 20 m off the path (two apple trees
skipped for its clearing). E there only clicks. The monk's journal on a lectern beside it plays the user's line
("The Lord will not bestow His gifts..."), subtitled; a second journal (the user's second take, about Brother Edmund and how the groundskeeper
took the heart out) is on a desk in the chapel's vestry. The Ranger has his say four times, once each (the
user's takes, 2026-12-02; `Shrine.LINES`, each after the sound it follows and a second): as the heart goes in
("Stone and metal should not move of their own accord..."), when the bells' energy wakes it ("Such power from
the ringing of bells?..."), coming within 4 m of it awake ("I should destroy this thing...") and after his
first gift ("A gift or a curse?..."). The heart, the power cell, pulses (a new colour
each time) on a bench against the back wall of the groundskeeper's shed in the graveyard's north-east corner
(it was on the west wall, where the door frame hid it); vines choke its door (a locked gate, `VINES_DOOR` 102,
style "vines"): three machete blows clear them (`Shrine.strike`) and the door stays shut till E opens it (it
drops like the others; user). Put back: candles light one by one, the wheel's two rings and the gears turn,
three symbols light in a random order (left to right) on big bronze medallions in an altarpiece over the altar
(user: the first small plates were hard to see), a hum. The bells, each with its symbol carved under it: the sun under the church's rope in the tower
(E pulls it; the bell is heard from the belfry), the water on the jetty's end, the earth before the charnel
house. Rung in order, the shrine answers (heard across the map, from its way) and that symbol stays bright; a
wrong one: a discord, and it starts over. The third sends a ball of energy arcing over the sky into the shrine
(3.4 s), and it wakes. Then E ("STAND IN JUDGEMENT", 1500, then 1000 more each time): he's held facing it (the
game doesn't pause), it whirs, lightning plays over it, two glyph cards cycle and land (1.6 s, 2.3 s) on two
buffs he doesn't hold; click or 1/2 picks; a column of light and lightning takes him. Buffs (names and numbers
mine, to be confirmed): Hallowed Flesh (health 200), Pilgrim's Stride (walk x1.15, sprint 6.4, stamina twice as
long, refill x1.5), The Vigil (zombies sensed within 8 m, not 2), Second Rising (a killing blow knocks him down
2 s, then the dead within 5 m are thrown back and he's up at half health; used up), The Gleaning (arrows fly back
from 8 m), Heaven's Wrath (struck, a gravity wave: `GravityWave` runs a purple ring out over the ground and
heaves the ground as it passes, BhMat's `bh_quake` lifting flat geometry in a ring; the dead within 5.5 m are
thrown up and back as limp ragdolls, `Zombie.launch`, and stand up where they land, dazed; then 10 s before it
can come again, its HUD glyph filling back up; user: "less electricity and more gravity/purple/shockwave"),
and two extras: Quickened Blood (healing 1.5 s after a blow, 12/s) and Blood Tithe (5 health a kill). Held buffs
show as glyphs right of the health bar; the cell, while carried, under the arrows.
- **Sounds:** ElevenLabs takes, names approved by the user (CREDITS.md; four takes of each on the flow "Bowhunter
  shrine sounds", one picked by level and onset: the others can be swapped in). Each cue keeps a synthesised
  stand-in (`Tones`) for a missing file. The gravity wave (Wrath and Second Rising) is `second_rising_01`.
- A zombie thrown in the air is out of play till it lands: arrows pass it, the cursor and the machete skip it,
  its statuses wait; killed in the air (a blast), its ragdoll becomes its corpse.
- The debug panel has a BUFFS section (a toggle each) and, under WORLD, "Shrine cell", "Ring next" (powers it
  first if need be) and "Wake shrine". With them it outgrew an 800 px window, so it now scrolls (mouse wheel)
  when taller than the window, with a note under its bottom edge.

**Music:** `scripts/music.gd` plays the tracks in `assets/audio/music` one after the other, round again,
crossfading 4 s, on the "Music" bus at -27 dB (-30 until the user asked for "a touch" more) with its top end
down: ambience behind the effects (user).
The debug panel turns it off.

**Making sounds:** the ElevenLabs Claude Code plugin is installed and signed in (MCP `creative_*` tools,
node type `sfx`, model `eleven_text_to_sound_v3`). Download the takes, then
`godot --headless --path . -s res://tools/sfx/tidy_takes.gd -- <mp3 dir> <wav dir> <cue>=<max s> ...`
trims, caps, matches loudness and writes WAV (`-- <dir> -` prints the levels of existing MP3s).
`tools/sfx/elevenlabs_sfx.py` does the same over the REST API with `ELEVENLABS_API_KEY`.

## Run it

- **Godot 4.7** (4.7.1 on the Mac, 4.7.2 on the PC; Forward+, Jolt physics). On a fresh checkout, import once:
  `godot --headless --path . --import`
- **Play:** `godot --path .` (the main scene is `game.tscn`). Add `-- --map slice` for the old section.
  - On the PC, Godot isn't on PATH: it's `C:\Users\brand\Desktop\Godot_v4.7.2-stable_win64.exe`, with
    `..._console.exe` for headless runs.
- **Tests:** `godot --headless --fixed-fps 60 --path . -s res://tests/run.gd [-- name_filter]`.
  All 246 should pass. `test_corpse.test_strong_kill_shot_pins_the_body...` has failed once in a full run and
    passed on its own and on a rerun (physics timing). `--fixed-fps 60` is required because the physics tests await frames.
  - A test that hits a script error fails, even when it's typed `-> String`. A crash used to return
    "" and read as a pass.
- **Windowed demos** (each writes screenshots to `<dir>`):
  `godot --path . --resolution 1280x800 -- --shots|--combat|--waves|--gore|--blast|--perks|--walls|--debug <dir>`
  - `-- --weather <dir>` (Hallowmere): the camp in drizzle, rain, storm and a lightning flash, and the inn
    in a storm.
  - `-- --shrine <dir>` (Hallowmere): the shrine's quest played through: dormant, the journal, the vines cut,
    the cell, powered (day and night), a wrong bell then the right ones, the energy's arc, awake, a gift chosen
    and the light. Runs headless too (no shots), to catch errors along the whole path.
  - `-- --smithy <dir>` (Hallowmere): the smithy quest played through: the doors from the square, tried
    (locked), the cart and its skeleton, the key, the doors unlocked, inside by day and at night.
  - `-- --sight <dir>` (Hallowmere): line of sight: zombies round him in the square facing north, then
    turned south (mid-fade and after); the inn's window from outside before and after its doors are bought;
    popping; night. `-- --no-sight` with any run turns it off (e.g. `--horde-perf` both ways).
  - These are staged in the old section. `--perks` shows EMBER, RIME (frozen, then shattered),
    LIVEWIRE and SPLINTERSHOT.
  - `-- --tour <dir>` runs on Hallowmere. It shoots the start with the gates shut, buys the barricade
    as a player would, then opens every gate and shoots each area.
- **Soak:** `godot --headless --fixed-fps 60 --path . -- --soak [secs] [area] [shoot]`: every gate
  open, god mode, waves back to back at an area's home. It reports where zombies rose, how long they took
  to reach him and any that got stuck. With `shoot` he fires at the nearest one every 0.35 s, cycling
  through perk sets. Count the `SCRIPT ERROR` lines: there should be none.
  - On Windows, run it with `Start-Process ... -RedirectStandardOutput`; capturing `& godot ... 2>&1` in
    PowerShell came back empty.
- **Perf:** `godot --disable-vsync --path . -- --horde-perf [zombies] [bodies]` (default 30 / 20). It
  prints the average and worst frame, the CPU split per frame (process, physics, render, other: they
  sum to the frame), physics per tick, GPU time, the game's own sections and any frame over 18 ms.
  - Per-frame process and physics come from `FrameTimer`. Don't use `Performance.TIME_PROCESS` or
    `TIME_PHYSICS_PROCESS` for this: they hold the slowest frame of the last second.

**Keys:**
- WASD move, Shift sprint.
- Left mouse shoots or swings; right mouse aims. Since 2026-12-02 (user) aiming is only which way he faces:
  with the bow he faces the way he walks (WASD) unless he aims, shoots or just shot (`Player.deliberate`,
  `FACE_SHOT` 1.2 s); aiming slows him to 0.7 (0.5 once, then 0.85: user), the view no longer zooms or leans, and
  every shot has the bow's full range and speed (hip shots were 11 m at 0.72 speed). The spread is 1.5x the
  bow's `hipSpread` from the hip and 0.85x settled into an aim (`Player.HIP_SPREAD`, `AIM_SPREAD`; user: "aiming
  does reduce spread a bit but not nearly as much before", it was 5x); moving and sprinting still widen it. The reticle stays the hip brackets; the Accuracy
  upgrade reads as spread. The blade still faces the mouse.
- 1 / 2 / Q / mouse wheel switch weapons.
- N calls the next wave early.
- E buys the gate in reach (its name and cost show at the bottom of the screen).
- Backtick (`) opens the debug panel. X toggles POWDER KEG (explosive arrows), I toggles endless arrows.
- R restarts after death.

**Debug panel:** god mode, endless arrows, hold waves, music, the 4-layer blast, the time of day, line of
sight and its fade; the six bow perks; the workbench's stats (a click buys the next rank free; the
label shows the rank) and a plain-bow reset; spawn any variant or a crawler;
skip wave, kill all, open all gates, +5000 points, a 10-body ragdoll test, sink all bodies; a live perf
readout. It has to fit an 800 px window, so short labels go three to a row.

## Code map

| File | Role |
|---|---|
| `scripts/game.gd` | Main loop, input, demos, debug panel wiring |
| `scripts/slice.gd` | Loads the exported slice (meshes, lights, sprites, colliders), roofs, applies Occlusion |
| `scripts/bh_mat.gd` | Shaders that reproduce the web look (Lambert, flat, fog, hemi fill); wall cut, dark map, tree fade |
| `scripts/occlusion.gd` | Which buildings lower, which rooms are dark, which trees fade (pure logic) |
| `scripts/world_grid.gd` | Static colliders, circle resolution, ray tests |
| `scripts/player.gd`, `hunter_rig.gd`, `melee.gd` | The hunter |
| `scripts/arrows.gd`, `bombs.gd` | Arrows in flight and stuck, volleys; explosive fuses |
| `scripts/bow.gd`, `effects.gd` | Bow stats, bench tiers, perks; perk effects (burn, chill and freeze, lightning, ground fire and frost) |
| `scripts/zombie.gd`, `zombie_clips.gd`, `horde.gd`, `nav.gd` | Zombies, their animation, waves, flow-field nav |
| `scripts/combat.gd` | Hits, kills, severing, blasts, points, popups |
| `scripts/ragdoll.gd`, `corpses.gd`, `physics_world.gd` | Jolt ragdolls and the static physics world |
| `scripts/gore.gd`, `fx.gd` | Blood, decals, gibs; dust, smoke, embers, flashes, fireballs |
| `scripts/hud.gd`, `debug_panel.gd`, `iso_camera.gd`, `sfx.gd` | HUD, debug panel, camera, sound |
| `scripts/frame_timer.gd` | Per-frame process and physics time, from the engine's frame signals |
| `scripts/maps/map_layout.gd` | Loads a map's layout (`assets/maps/hallowmere.json`, shared with `tools/map_sketch`) |
| `scripts/maps/map_builder.gd` | Layout → world data (colliders, occluders, roofs, trees, spawns, lights), gates, mesh pieces |
| `scripts/maps/map_meshes.gd`, `grey.gd` | The greybox meshes and materials |
| `scripts/maps/gates.gd` | Paid gates: walk grid, physics, nav, labels, opening |
| `scripts/quests.gd`, `workbench.gd` | The smithy quest; the workbench (bow upgrades) |
| `scripts/shrine.gd`, `shrine_look.gd` | The shrine's quest (cell, bells, its gifts); what of it moves and lights |
| `scripts/odditron.gd`, `odditron_look.gd`, `maps/chapel_dress.gd`, `shapes.gd` | The chapel's altar machine and its organ quest; what of it moves and lights; the chapel's insides; mesh helpers |
| `scripts/buffs.gd`, `glyphs.gd`, `tones.gd` | The hunter's buffs; stroke glyphs (symbols, buffs); synthesised stand-in sounds |

## Asset pipeline

- **Slice export:**
  - The exporter is `src/exportslice.js` in the web repo (branch `feedback-1`, latest c38cfcf).
  - It's driven by `tools/web_export/godotref.mjs`:
    1. Serve the web repo with `npx vite --port 5317`.
    2. In `tools/web_export`, run `npm install`, then `node godotref.mjs`.
  - That refreshes `assets/slice/` (slice.glb, hunter.glb, zombies.glb, meta.json) and the reference shots in `compare/web/`.
  - Chrome path and URL can be set with the `CHROME` and `WEB_URL` environment variables.
  - **The web repo has no git remote**, so it only exists on the Mac. Copy it over or give it a remote before re-exporting elsewhere.
- **Web asset source:** `reference/web-src/` holds a read-only copy of the web modules that build the meshes (buildings, props, the Hallowmere kit, terrain, characters, weapons). Its README maps each file to what it builds. Godot skips the folder (`.gdignore`).
- **Zombie animation:**
  - Raw Mixamo FBX files sit in `assets/src/mixamo/`. That folder is gitignored; **never commit or redistribute the raw FBX**.
  - `tools/bake_zombie_clips.gd` bakes them into `assets/anims/zombie_clips.json`, which is committed. Re-baking needs the FBX files.
- **Sounds:** ElevenLabs takes in `assets/audio/sfx/`, credits in `CREDITS.md`.

## Working agreements (from the user)

**Git**
- Commit each step, and push to `origin` (`github.com/bsturrock/bow`, branch `master`) when work lands.
- Stage files by explicit path, never `git add -A`. Untracked audio got swept into a commit once.
- Commit messages end with the co-author line used throughout the history.

**Look and camera**
- Keep today's look (BhMat). Godot's fancier lighting may come later as an opt-in.
- Isometric camera only: orthographic, yaw 45°, pitch 30°.
- No see-through cut-out around the hunter.
- A building drops once it hides him, he's inside, or he's close behind it (user, 2026-12-01): the
  walls between him and the camera (south or east of him) go down to ankle height (0.35 m, black),
  the ones behind him stay up. Each wall drops or stays whole, never a cut sliding along it as he
  moves: MapBuilder tags every wall piece with its line, BhMat `bh_front` tests it. Door frames
  stay up so doors can be found. Put front doors on walls the camera sees (south or east).
  A lowered wall leaves its pieces' own ends out (`ends_hidden`, CUSTOM0.w): seen down through its open
  top, the flush ends either side of each window z-fought, specks blinking along its foot (user, 2026-12-02).
- No faces flush with each other in different colours: they flicker. `test_no_flush_faces_in_different_colours`
  checks the map's pieces and the gate blocks.

**Gameplay**
- The quiver holds 50 arrows (30 until 2026-12-02: it ran out too fast once kills took 4+ arrows).
- Walking is 3.2 m/s, up from the web's 2.5: the user found it plodding. Keep foot sliding to a
  minimum. With the bow in hand his whole body plays the user's Mixamo Pro Longbow Pack (2026-12-02;
  `tools/bake_hunter_clips.gd` bakes `assets/src/mixamo/hunter/pack/*.fbx`, gitignored, into
  `assets/anims/hunter_clips.json`; `scripts/hunter_anim.gd` plays it): side-on as made, the body facing
  `Player.facing`, so the way he moves against it picks forward / back / left / right (each loop turned the
  last few degrees to go his way, the nearer of two having it). Not aiming he faces the way he walks, so
  that's mostly the loop ahead, and those are the user's plain upright clips (`HunterAnim.UPRIGHT`: the
  pack's were "too crouched"; `upright jog / run forward.fbx`, `upright idle.fbx`), whole, arms and all: jog
  (1.85 m/s as made) when slow, the Standard Run (2.78) from 2.4-3.0 m/s, so his 3.2 is a run near as made and
  the sprint the user's Fast Run (`upright_sprint`, 3.70 m/s as made; `upright sprint forward.fbx` in the
  pack folder, from "Fast Run.fbx"), its own set taking over from the run between 4.0 and 4.8 m/s
  (`HunterAnim.SPRINT_FROM` / `SPRINT_AT`), played up to 1.35x quick and 1.15x wide to reach his 5.6. Strides widen the thighs at most 1.15x, then it steps quicker (1.4x had him
  lunging, hips sunk: user). The first walk the user sent was a gunman's (chest 45 degrees round, arms up) and
  is gone; borrowing the pack's arms onto these hung them stiff ("regular walk and run is not ideal"). The
  bow is carried in the left fist as a hanging hand grips it (`_carry`): running ahead and back, front end
  dipped 0.5 rad, string on top, belly down (user: "facing down in idle - consider where the bow is being
  gripped"), swinging with 0.4 of the forearm's swing ahead and back. To the sides, the pack's walks and runs.
  Aiming, the aim walks ("movement while aiming looks great"),
  their legs going over to the runs' between 1.5 and 2.3 m/s (he aims at 2.7). Standing, the upright idle
  (its own arms, the bow carried) or the aim hold (overdraw); with the bow down, no arrow and the string slack. Over the upper body, the draw as he reloads (it reaches back to the quiver
  on his back) and the recoil after a shot. The loops share a phase moved on by the planted sole's sweep on
  the posed legs; the hips sit so the lower sole is on the ground, plus the clip's "air" (how far its own
  hips ride above that: a run's flight, baked into the hip slot's y, shrinking as a loop is slowed), rising
  at most 1.2 m/s (without both, a run sank as a foot came down and jumped 5-10 cm a frame as it landed:
  user, "jerky when feet land"); strides widen the thighs alone
  (`ZombieClips.widen_only`: widening the knees too bent them backwards). The bow rides the left hand's own baked orientation ("handL"), set so at full draw it stands
  upright with its string toward him (on the forearm alone it lay flat, then had its string outside his arm:
  user). The machete is still the procedural body (crossfading 0.25 s on a switch), as is dying. Debug
  "Mixamo anims" turns it off. `-- --anim <dir>` shoots each state close up. The pack also has turns, dodges,
  deaths, hit reactions and equip / disarm, not used yet. First try, legs only under the forward torso:
  "awful" (the pack walks side-on).

**Quests** (user, 2026-12-02, on the smithy)
- No hand-holding: an E prompt shows only right up against the thing (about 1 m).
- A voice line waits for the sound effect it follows to finish, and a second at least; but 2 s at most
  (`Shrine.SAY_MAX`: the shrine's power and waking sounds, 6 and 8 s, held its lines "a bit too delayed").
- Sprinting lasts 6 s from full and refills in 4 (`Player.STAMINA_*`; 2.2 and 3.5 were far too short: user).
- Each quest line is said once: tried again, a thing only makes its sound.
- Make the scene tell its story (the smith dressed as a smith, his tools by him; a sign that reads as a
  smithy at a glance).

**Sound**
- Sounds should be visceral. No points sound.
- Name each new sound file for the user to approve before it's downloaded or generated.

## Open items

- **Bugs the user saw (2026-12-02), fixed, awaiting the user's look:**
  - *The shed cell's glow before he's been in:* the cell and its light stay hidden till he knows the shed's
    room (`Occlusion.knows_at`, `ShrineLook.shed_known`, set by Game each frame).
  - *A tree through the inn's wall by its graveyard door:* a forest-edge tree, (53.6, 7.2). Forest-edge trees
    whose canopy reaches a building aren't placed (`MapBuilder._crosses_building`; each is still rolled, so
    the rest stay put). `test_no_tree_grows_into_a_building`.
  - *Feet in the jetty:* decks sit with their tops just over y 0, where walkers are (the jetty 3 cm, its bell's
    `base` 0.03; the mill's bridge 4 cm, clear of the floor seams at 3). `test_decks_are_underfoot`.
  - *Gore through walls:* `Gore.grid`. A burst casts 16 ways round once (`FAN`) and each droplet dies at the
    wall its way; each gib casts its own and bounces off; stains and pools are cut short of walls
    (`_room`), and thrown stains (`decal_from`) aren't put past one. Walls: buildings, shut doors, masonry 2 m+.
  - *The bowstring:* through his forearm when carried (on top, 24 cm over the fist): rolled out 0.7 rad to his
    left (`HunterAnim.BOW_CARRY_OUT`). It was near-white at night (unshaded #efe6cf): now lit by the hemi
    globals (`HunterRig.STRING_SHADER`), so it dims with the hour and the weather.
    Drawn (user, 2026-12-07: "the arm pull back sync with the arrow/bowstring pulling back"): on the clips the
    string's in the right fist's fingers (`HunterRig._string_to_hand`) from 0.46 of the reload (the draw clip's nock)
    and all through the aim hold; the nocked arrow lies from it through the grip, stretched up to about 1.5x at the
    cheek anchor. The draw clip fades into the pose under it over the reload's last 12% (no jump into the hold).
  - *HUD dial errors:* "Invalid polygon data" spam as the sun or moon crossed the horizon (a sliver under
    1 px): `Hud._disc` now treats those as hidden or whole.
- **Flicker inside buildings:** the user saw some while step 5 was being built. Hysteresis and a back-face fix went in (b12ad5d, fb0363a), but the user hasn't confirmed it's gone.
- **Exit leak warning:** "ObjectDB instances leaked at exit" shows up now and then on quit. It was there before step 6 and doesn't affect play.
- **Perf, measured on the PC (2026-12-01):** Ryzen 5 5600X, RTX 4070 SUPER, Godot 4.7.2, the
  default 1280×800 window, vsync off. The CPU may have been heat-throttling (a new cooler is on the
  way), so CPU times are an upper bound; rerun once it's fitted.

  | ms per frame | 60 zombies, 36 bodies | 30 zombies, 20 bodies |
  |---|---|---|
  | Frame, avg (fps) | 7.34 (136) | 4.13 (242) |
  | Frame, worst | 15.5 | 10.1 |
  | Process | 4.95 (zombie code 2.90) | 2.46 (zombie code 1.61) |
  | Physics (per tick) | 0.24 (0.55) | 0.09 (0.37) |
  | Render CPU | 1.00 | 0.74 |
  | Other | 1.15 | 0.84 |
  | GPU | 0.40 | 0.39 |
  | Draw calls | ~990 | ~940 |

  - **Rerun 2026-12-02 on the new CPU and cooler** (Ryzen 7 5700X, same GPU and window): 60/36 averaged
    8.90 ms (112 fps), worst 16.1, process 5.94 (zombies 2.98), physics 0.31, render 0.85, other 1.79, GPU 0.46,
    gore+fx 0.12; 30/20 averaged 5.51 ms (181 fps), worst 30.5 (one spike, nothing in the game's sections),
    process 3.39 (zombies 1.29), other 1.33. Slower than the 12-01 numbers on the old CPU, even though
    throttling may have inflated those: the game has grown since (weather, line of sight, daylight, the
    shrine). Not looked into yet; still CPU-bound with lots of headroom.
  - The game is CPU-bound with lots of headroom: the GPU is idle for 95% of the frame.
  - Draw calls hardly change with the horde size, so they come from the slice. A full-size map
    multiplies them, which belongs in the map stage's scale check.
  - The Mac's "about 4 ms of CPU" figure predates `FrameTimer` and may come from the per-second-peak
    monitors, so don't compare it with these.
- **Zombie vocals:** generated but parked (not wired in).

## The chapel and the Odditron (2026-12-02, built; awaiting the user's look)

The user (from their phone, by screenshots): build the church out, its main altar the weapon power-up, "an
alien artifact taken in and dressed up as a religious artifact... distinctly alien", off until some quest steps
power it; the altar at the back of the main room (north wall); fewer pews ("they make walking difficult"):
scraps, some standing; church furniture, lamps, artifacts, stained glass; "ornate but run down". It takes the
weapon in hand, the bow only for now (user: "no machete for now"). The concept art (above, in git history) was a
guide, not a rule.

- **The room** (`assets/maps/hallowmere.json`, `scripts/maps/chapel_dress.gd`, `ChapelDress.build` from
  `MapBuilder._building` on the building's `odditron` key): the north aisle and its arcade are gone into the
  nave (8..26 x 0..18 in the chapel's own coordinates; 7 rooms now). At its north wall: a two-step dais, the
  altar (red and gold frontals, the alien panel in its face with a cross of light), a reredos with saints in
  niches (one's head knocked off onto the step) and pinnacles, a gilt sunburst on a stem behind the orb (a
  monstrance round a thing that isn't a host), candles everywhere (unlit till it wakes). The organ in the
  nave's north-east corner, its pipes crystal. A communion rail, its right half broken down. The pews: of 12,
  four standing, two tipped on their backs, two broken in half, four gone to scraps; the rest in a heap
  against the west wall; a worn red carpet down a clear aisle (`test_the_nave_is_easy_to_walk`). One iron
  chandelier hanging (half lit), one fallen. Lanterns on the south arcade's columns (two lit), banners
  (north wall, the tower's wall; one torn), a saint on a plinth in the north-west corner, an eagle lectern,
  rubble and a fallen beam in the south aisle, a votive rack by the west doors. The old chancel: stripped,
  its altar bare, a statue under a dust sheet, pews stacked. Stained glass in the chapel's windows
  (`MapBuilder._stained`: a window's 5th field "glass" or "rose"; panes as `glass` pieces, lit a little,
  `Grey.glass`), the rose window over the reredos.
- **The quest** (`scripts/odditron.gd`): E at the altar asleep: a dry click. The organ powers it; its crank
  handle is gone: Father Aldric hid it in the rain barrel (`butt` dressing, `handle: true`) by his door, the end cottage by the stalls, before they locked him in a cell below (2026-12-03; his journal says so). E takes it, E at the organ's
  socket fits it, then **hold E** to crank (7 s from empty; let go and it ebbs 4%/s; a bar over the prompt).
  Full: the organ's chord, the light runs down the channel cut in the floor (organ to dais, 2.4 s), and it
  wakes: the orb rises out of the talons, the rings turn, the broken circle gathers, candles light, veins of
  light in the floor round the dais.
- **The power-up:** awake, with the bow in hand, E "OFFER THE BOW" for 2500, then 1500 more each time
  (`Odditron.PRICE`, `STEP`; my numbers, to be confirmed). The bow flies out of his hands to hang in the beam
  over the orb (he has the machete meanwhile; the bow slot is empty), the machine works 3.6 s while the perk
  names cycle over the screen, lands on a random perk the bow lacks (not RIME with EMBER held: `open_perks`),
  shows what it does; E takes the bow back with it. Three powers at most (user; `Odditron.MAX_PERKS`). Not ported from the web's Reliquary: doubling damage and the quiver, 3 uses (ask before adding).
  Dying mid-use gives it straight back.
- **The powered bow** (user: "visibly glow and look alien... floating particles, halos, rings... kind of
  random"): `scripts/bow_aura.gd`, a child of the rig's bow, the slung bow and the copy in the machine. Per
  power, in its colour: a pulsing vein down both limbs, a gyroscope ring round the grip, orbiting motes, and its
  own particles (embers rise, frost falls, sparks, gold, streaks, sparks and smoke). With any power: crystals
  on the tips, the bow's own mesh again in light over it (a glowing shell), a light. (A halo round the whole
  bow was tried: "too much", user; `_build_halo` is kept but unused.) Its looks are seeded from the bow's name, so they change only when it's powered again.
- **Damage:** every power multiplies the bow's damage the same, x1.3 each (`Bow.PERK_DMG`; user: "all buffs
  should give the same damage multiplier"), so three is x2.2.
- **Arrows off a powered bow** (user): a glow over the shaft in its powers' colours mixed and a brighter head
  in the newest's (`Arrows._glow`), the streak in the newest's colour; the nocked arrow glows too
  (`BowAura.glow_over`). No element sparks off arrows and no motes off the bow any more (Effects `_trails`,
  `_motes` kept, uncalled): "might get too busy with stacked powers".
- **RIFT** (user: "turns arrows into lasers... a light beam basically"): `Bow.PERKS.rift`, violet. The shot is
  a beam (`Player._fire`, `Bow.BEAM_*`): x3.2 speed whatever the draw, +0.3 impact (at least
  0.84), x0.15 spread, no arc and no range limit (`Arrows`: no shaft, a 9 m beam with a hot core; it ends
  against what it hits with a flash and sparks, `Game._beam_end`, never sticks or pins). No arrows: a battery
  (`player.cells`, `Bow.CELLS` 10, one back every `CELL_T` 1 s), shown in place of the arrow count; the
  crosshair says CHARGING when it's empty. Rare at the altar (`weight` 0.25, `Odditron.pick`). Not with POWDER
  KEG (user: beams don't stick): `excl: "head"`.
- **Elements, one to a bow** (user, 2026-12-02): EMBER, RIME, LIVEWIRE, ACID (`excl: "element"`); the rest go
  with any of them. **ACID** (green): hits corrode (`Effects.corrode`, 0.3x the arrow's damage a second for
  3 s, fumes) and roll a melt (6%, +20% under a third of health): it dies melting, the body slumping and
  shrinking into the ground under fumes (`Effects.melt`, `_update_melts`). Synth sounds `acid_hiss`,
  `acid_melt` (takes: `perks/acid_hiss_01`, `perks/acid_melt_01`). Its armour-eating is for the armour work.
  Demo: `-- --acid <dir> --no-sight`.
- **Armour** (`scripts/armor.gd`, user 2026-12-02): by piece (head, torso, each limb's two halves), its own
  strength (x the wave's base health: scrap 0.8, plate 2.0). An arrow into an armoured part glances off (sparks,
  a clang, it bounces away; it chips the piece 0.5x / 0.3x its damage) unless its impact reaches the piece's
  `pen` (scrap 0.7, plate 0.85: Velocity ranks, RIFT): then it punches through for 0.6x / 0.5x to the body.
  RIFT goes through but barely marks it; ACID eats it (2.5x on the hit, and the acid on a zombie eats every
  piece while it lasts); blasts batter every piece in reach; the machete rings off a breastplate (0.3x gets
  through). Worn pieces darken and hang looser; at nothing a piece falls off as a loose body (a clatter, synth
  `clatter`; take `armor/fall_01`), cleared after 14 s. Explosive arrows lodge in it as ever.
  **Scrap** (user: random amounts, "some only a helmet, some a couple pieces, some a bunch"): walkers, joggers
  and brutes from wave 6 (`Horde.scrap_chance`, 6% a wave to half); a lone piece is mostly a helmet (a bucket or
  a pot), then a car door or barrel lid on the chest, bands of sheet metal on limbs. **Knights** ("always done
  up fully"): a `knight` variant (x3 health, slow, hits for 30, brute-sized), from wave 12, rare (to 8%), full
  plate: a great helm, a breastplate under a rotted crusader's tabard, a skirt of lames, plate down every limb.
  Demo: `-- --armor <dir> --no-sight`. Numbers are mine: a knight's helm takes about 15 arrows from a bare
  bow, far fewer from an upgraded one.
- **Element swap** (user, 2026-12-02: "RIME -> ACID", rare): once a bow has an element, 1 in 6 offers
  (`Odditron.SWAP_CHANCE`) take it and give another element instead: same price, the count the same. The
  roll then cycles only the elements and lands on "RIME  →  ACID" (`Odditron.swap_from`; the "granted" event
  carries `from`). Not on a full bow (nothing to offer).
- **Powers to go with the elements** (user, 2026-12-02/03; numbers mine):
  - **HOMING** (#ff5fd2): arrows bend toward the nearest seen zombie within 14 m in a 0.6 rad cone ahead,
    8 rad/s (`Bow.HOMING_*`, `Arrows.seek` = `Game._seek`). Beams don't bend: at the release they take a
    zombie 4x as far off the line (`Game._aim_arrow`).
  - **RICOCHET** (#3dffc4): an arrow that stops in a zombie (or glances off its armour) springs on to the
    nearest other seen one within 9 m, twice (`Arrows._ricochet`, `Game._next_target`). Beams too (a flash at
    each). Not powder arrows.
  - **REAPER** (#e0204a): every kill (any weapon) gives back an arrow, or a RIFT cell (`Player.reap`); a
    few red motes fly from the body to him (`Game._reap`, `Combat.kill_spots`).
  - **TRINITY** (#fff1c4; user: "three smaller arrows that arc out and then converge on the crosshairs",
    "Maybe three"): three lesser arrows (x0.7 size, 0.5x damage each, one arrow spent, one recoverable) on
    curves out left, right and over, meeting on the crosshair (`Arrows.converge`; quadratic curves, out
    0.3x the distance), then on straight. If the crosshair's on a zombie part the meeting point follows it
    (the first hit staggers it). Beams start apart and meet straight. One or the other with SPLINTERSHOT
    (`excl: "volley"`). An arc can clip a post or a gallows on the way: that's left physical.
  - Names (`BowNames.WORDS`) and the bow's particles (`BowAura`: homing motes drawn in, ricochet sparks,
    reaper smoke) for each. Demo: `-- --powers <dir> --no-sight`. Tests: `tests/test_powers.gd`.
  - **GRAVITON** (#8f7dff; user, 2026-12-03: "shoots gravity waves that go through all enemies... no arrow...
    incompatible with rift/homing/powderkeg"): each release is a wave (`scripts/grav_waves.gd`): a bowed
    band of light along the ground, 24 m/s, out to 15 m, 0.6 to 2.8 m either side, hitting every living zombie
    it sweeps once (`Combat.wave_hit`: the bow's damage, ignoring armour, its element as an arrow's would, a
    hard shove; kills are thrown) and flinging bodies on the ground. A wall between the bow and one keeps it
    out. On RIFT's battery (my call: no arrows to spend), "GRAV" on the HUD. Rare (weight 0.25, as RIFT).
    `not: [rift, homing, powder]` (new: a perk's `not` list rules others out either way round,
    `Bow.conflicts`). SPLINTERSHOT fans three waves; LANCE, RICOCHET, TRINITY do nothing with it (not
    excluded: ask the user). Sound: the shockwave synth till a take (`perks/graviton_01`).
  - **ACID's odds are RIME's** (user, 2026-12-03): one roll a hit, melted under 25% (as frozen), corroding
    under 75% (as slowed), else nothing (`Effects.acid`). Off armour it can corrode but not melt.
  - CHAIN (a kill launches an arrow from the body) still parked: "something there but not sure yet".
- **The lake surges** (`scripts/lake_glow.gd`, user 2026-12-03: "does the lake glow sometimes from the ufo"
  -> yes): every 60-150 s by day, half that at night, and when the Odditron wakes, light comes up from the
  lake's middle and rolls out as a ring to the shore (an additive overlay on the lake's water quads,
  `MapMeshes.lake_rects`), a cold shore light, the water's own glow raised, a deep hum near the water only
  (`lake_hum`, the hum synth at 0.7 pitch; take `lake/hum_01`). Debug: "Lake surge". Nothing's under there
  yet.
- **Pause menu** (`scripts/pause_menu.gd`, user 2026-12-03): Esc (after the workbench and the debug panel
  have had it) pauses the tree: resume, master volume, the controls, restart, quit.
- **Fixed:** the slung bow's glow (BowAura) stuck out through his chest: the slung mesh lies another way
  (limbs along Y), so its aura is turned to it (`Game.SLUNG_FRAME`).
- **Fixed:** zombies hidden by line of sight couldn't be hit (`Hitbox.ray_parts` skipped meshes not visible
  in the tree; now only a hidden part is skipped).
- **Its name** (`scripts/bow_names.gd`): a new one each power, built from its powers' words, church words and
  a few alien ones ("Cindermourn, Impaling Absolution of Brimstone"). In `bow.title`; shown over the weapon
  slots in the newest power's colour, under the landed power at the altar, as a popup when it's taken back,
  and as the workbench's name for it.
- **Look** (`scripts/odditron_look.gd`; the mesh helpers moved from ShrineLook into `scripts/shapes.gd`): it
  and the handle stay hidden till he knows their rooms, as the shed's cell does.
- **Sounds:** the handle's pickup and fitting are the key's sounds. The rest play synthesised stand-ins
  (`Tones`; new `ratchet` and `wheeze`) until the user approves names for takes: `odditron/dead_01`,
  `organ_dead_01`, `crank_ratchet_01`, `organ_chord_01`, `wake_01`, `hum_loop_01`, `take_01`, `work_01`,
  `ready_01`.
- **Voice:** no Ranger lines yet (they're the user's recordings). Hooks would go where the shrine's are.
- **Debug panel** (WORLD): "Organ handle", "Wake relic". **Demo:** `-- --odditron <dir>` plays it all through
  and shoots it (runs headless too). Tests: `tests/test_odditron.gd`.
- **Not done:** the crypt stair in the Lady chapel is still only a mark; the hunter has no cranking pose.

## The lift and the Undercroft (2026-12-03, built; not yet seen on screen)

The user: "another room of the church that is basically a crank elevator (think dark souls) that goes to the
dungeon. Its going to be broken so we need to find some parts to fix it. when its fixed, stand on it, e to
lever and it goes down - I'd love a super clean lowering... legit just be another level underneath that doesn't
require a loading screen... down here is where the dead priest and crank should be, in a cell. also a metal door
that looks sort of alien that is locked - will need power from the mill eventually".

- **The lift house** (`K`, 8 x 12 m, `assets/maps/hallowmere.json`): east of the chancel through a new doorway
  in the chapel's east wall (its glass window there is gone). A 3 m shaft in its floor (`holes`, cut out of the
  floor by `MapBuilder._floor`), the winch by its east wall (frame and beam: `MapBuilder._lift`; drum, gear,
  cog, chains: `scripts/lift_look.gd`).
- **Broken** (`scripts/lift.gd`; off for now, user 2026-12-03: "keep the elevator working and we'll do the quest later": the map's `lift.broken` is false, so it starts mended and the parts aren't out): the winch's IRON COG lies on the mill's grinding floor, the LIFT CHAIN in the
  inn's kitchen (`lift.parts` in the map; my picks). E takes each; E at the winch fits what he carries; E at the
  winch or on the platform before then says what's missing.
- **The ride**: E on the platform ("LOWER THE LIFT" / "RAISE THE LIFT"), 7 s rest to rest, eased. He's held
  and can't be hurt. The view goes down with him (`IsoCamera.lift_y`). Two global clips in every BhMat
  material: `bh_cut_y` (nothing above) sweeps down from far overhead through the lift house's roof and walls
  and settles 2.4 m over his head as the floor goes; `bh_floor_y` (nothing below). The light goes underground
  as he sinks (`Weather.under`: no sky fill or moon, black haze, no rain or wind, the torches as at night).
- **Another level underneath, no load:** the Undercroft (`U`, `"under": true`) is built off the map to the
  south (`lift.under` = 160 m on from the shaft, out of view of anything above ground; `MapLayout.bounds`
  takes it in, `area_at` finds it off the grid). Half way down, inside the shaft where only its walls and the
  platform show, he and the platform cross to the Undercroft's end of the shaft, with the view moved by the same
  amount; the two shafts are built a depth apart so the two halves look the same. Below, the room is drawn
  from its ceiling down as he comes through it (`bh_floor_y`), and its torches come up (`Slice.area_dim`). One
  grid, one nav: nothing else had to know.
- **The Undercroft** (`scripts/maps/under_dress.gd`): the lift well (east), a passage, three cells behind
  iron bars (a new wall kind, `bars`: stops walkers, not eyes or arrows), the middle one's door wrenched open:
  the dead priest against its back wall with the organ's crank handle (the Odditron quest's handle moved here
  from the Lady chapel's monk), a skeleton in irons next door; the charnel (bones in niches, a table, barrels);
  the antechamber, with the **sealed door** in its west wall: dark metal in a ribbed frame, seams barely
  breathing light (no power), a ring of dead candles. E there: "SEALED · NO POWER", a dead clunk. Power from
  the mill is for later. Torches in sconces, no ceiling lights, no roof.
- **Zombies**: the Undercroft's outer walls give spawns like any building's, so waves go on down there;
  zombies left above get lost and go back in the pot (Horde's LOST rule) to rise below. Ask the user.
- **Sounds** (stand-ins till takes): `lift/fit_01`, `lift/clunk_01`, `lift/chain_01` (the rattle while it rides),
  `under/door_dead_01`.
- **Debug:** "Mend lift", "Ride lift". **Demo:** `-- --lift <dir>` (the parts, the ride in ten shots, the
  Undercroft, back up; headless it plays through). Tests: `tests/test_lift.gd`.

## Next steps (the user's order, 2026-12-01)

Quests are skipped for now. Do the **map**, then **weather and day/night**. Each gets the usual flow:
brainstorm, spec in `docs/superpowers/specs`, plan in `docs/superpowers/plans`, build, commit per step.

### 1. Map: Hallowmere in full, reworked

The user's playtest feedback:
- Hallowmere becomes **one big loop once its doors/gates are open**. Side paths and dead ends are fine.
- The **church and crypt are roomier**. They felt cramped because of room shapes, not because of 1 m corridors.

Settled with the user (2026-12-01, on the PC):
- **The map is authored natively in Godot.** The kit's generators (`src/maps/hallowmere.js`, the
  `hm-*.js` pieces, `hm-kit.js` and what they import) get ported to GDScript, and the web game stays
  frozen. Read them in `reference/web-src/` (its README maps each file to what it builds).
- **Gates stay as they are:** spending points opens paths.
- **Landmarks:** the web layout's landmarks (the bell tower, mill, crypt, the Reliquary, the shrines)
  are the starting point, but nothing is set in stone. Quests come back later, and the story is to
  end in the crypt tomb and the UFO in the lake.

**Draft design:** `docs/superpowers/specs/2026-12-01-hallowmere-map-design.md`, waiting for the
user's review. It proposes 8 areas in a ring around a drowned bog, with walk-through buildings and
8 paid gates. It ends with open questions for the user.

Still open:
- **Scale.** At full map size, check the flow-field nav bounds, the dark-map texture (0.25 m texels
  over the map box), the occlusion cost and the draw calls (about 1,000 for the slice alone, see
  the perf numbers above).

### 2. Weather and day/night (one atmosphere project)

Earlier direction from the user (web roadmap):
- **Weather** rolls each round, with chained chances: clear, overcast, fog, rain, storm. Each has gameplay effects.
- **Day/night:** rounds 1–3 are day, 4–6 night, changing only between rounds. The first night should make the player think "oh no, it's dark".
- **Belt torch,** craftable:
  - Find two or more parts (for example a broken lantern, oil, rope) in each map's starting area.
  - The craft is obvious and simple; the torch hangs on the belt.
  - One interaction at any fire lights it for good.
  - It matters most in unlit places (caves, old buildings).
- **Levers already in place:**
  - BhMat globals (`bh_fog_*`, `bh_hemi_*`), the moon in `slice.gd`, the lantern OmniLights.
  - The dark map. Night darkness and unseen rooms must read as different things.

### Not in scope right now

- The rest of the story (the web game's): later. The buffs now come from the shrine (above).

**The bench, the belt lantern, the hints below the church** (user, 2026-12-03):
- **Millwright's bench** (`scripts/crafting.gd`, `MapBuilder._crafting`, the map's `crafting`): in the mill's
  office, against its east wall (vise, tool board, a shelf of cogs). No unlock but getting into the mill: the
  miller kept his own machinery, so his is the one bench that makes anything finer than a horseshoe. E there
  without the parts: "WANTS  OLD LAMP · LAMP GLASS · LAMP OIL".
- **Belt lantern** = OLD LAMP (the groundskeeper's, on his bench in the shed, its glass long gone; it replaced
  the lantern prop that stood there) + LAMP GLASS (on the bar of the Drowned Lantern inn: spares for its
  namesake) + LAMP OIL (user: "lantern oil maybe also?"; a stoppered flask in the fishermen's ruined hostel
  by the lake, where they trimmed their lamps for night fishing). Made, it hangs off his left hip (`HunterRig.set_lantern`, on the torso pivot) with a warm light
  (7.5 m) for the rest of his life (`Player.lantern`; a restart starts without it). Debug: the "Lantern" toggle.
- **Saint Lucy's Eyes** (`Buffs` "lucy"): a ninth shrine gift, night vision: Weather adds a cold green-grey fill
  to the sky and ground in proportion to how dark it is (nothing by day), eased in over ~1 s.
- **The Undercroft is dark now**: only the lift well's torch burns (`UNDER_SKY` 0.025); the rest are burnt-out
  stubs. Lantern or Lucy's Eyes to see the cells, the charnel and the door.
- **The door** is no longer alien and no longer glows: a riveted iron bulkhead door with a ship's handwheel and
  a dead brass dial, a copper cable in porcelain cleats running up the wall and off north toward the mill.
- **Hints, not hand-holding**: the organist's notebook open on the organ's keydesk (`journal_organ`: forty turns
  of the crank, the light runs from the pipes to the altar), and Father Aldric's journal in the straw of his cell
  (`journal_priest`: locked below by the brothers; he took the organ's handle so the thing on the altar would
  sleep, and hid it in the rain barrel by his door, the end cottage by the market stalls; he helped carry it up from the lake).
  The user's takes: `assets/audio/voice/monk/journal_3.wav`, `priest/journal_1.wav`.
- **The gaoler's register** (user, 2026-12-03: "how would the player know that the crank is in the dungeon"): a
  desk against the lift house's north wall with the register open on it (`register_cells`, the user's take
  `monk/register_1`): first cell Walter Crane, ferryman, spoke against the relic; second cell
  Father Aldric, "defacing the organ"; third cell Brother
  Edmund, for his own protection; "do not open the cells after dark". The chain of hints: the organ's notebook
  (it has a crank) → the register (Aldric took it, he's below) → Aldric's own journal in his cell (why).

- **The lift is broken again** (user, 2026-12-03: "lets do the broken elevator now"; the map's `lift.broken` true):
  the IRON COG on the mill's grinding floor, the LIFT CHAIN in the new **tool shed** (`_toolshed`, the village's
  east side by the inn, open to the south: a rack of rakes, scythe and fork, a barrow, sacks), which also holds a
  SHOVEL (Crafting `KEPT`: taken and kept, no use yet; "for later").
- **The bow's glow** with more than one power pulses from one power's colour to the next (BowAura.CYCLE 1.6 s each).
- **The door's power, shown not told** (user, 2026-12-03; `MapBuilder._power`, the map's `power`): in the mill's
  wheel room an engine no millwright built (riveted iron drum, copper windings, brass caps, a dead dial: the
  sealed door's metals), a pulley on the wheel's axle, the belt off and slack on the floor (a later quest:
  put it back). A copper cable climbs from it, out the mill's north wall, along twelve wooden poles with
  porcelain insulators by the lake shore and the chapel's south side, into the lift house's south wall, down
  its face, across the floor and over the shaft's lip; below it comes out of the ceiling over the door.
- **Balance after an 18-round playtest** (user, 2026-12-03): GRAVITON's wave does `Bow.WAVE_DMG` 0.3x the bow's
  damage to each zombie it passes (it was the full body hit, through armour, to all of them: knights fell in two
  at round 18; "because graviton is aoe the damage should be less than single target arrows"). The Odditron
  costs 5000, +3000 each after (was 2500 + 1500). The shrine gives one gift a round (`Shrine.bought_round`:
  "IT IS SILENT · RETURN NEXT ROUND"). Debug perk toggles don't stack damage: `Bow.rebuild` starts from scratch.
- **Dusk, night and dawn rounds** (user, 2026-12-03): waves 1-5 day, 6 dusk, 7 night, 8 dawn, then round
  again. The dusk wave starts in daylight and darkens all through it, as dark as night 3 min in
  (`Daylight.ROUND_TURN` 180 s); the dawn wave starts dark and brightens to day the same way. A dusk or dawn
  wave over sooner finishes its turn in the following break (`TURN_TIME` 22 s). NIGHT FALLS and DAYBREAK pop
  up as the light passes half way, mid-wave.

## The lake round, lake aliens, ammo refill (2026-12-03)
- The night wave of each cycle (`Daylight.is_night`, `Horde.lake_round`) is the lake's: `Horde.round_count` is
  0.6 of `wave_count`, and every one is a **lake alien** (`Zombie` variant `lurker`, `quad`): weak (0.45 hp),
  fast (4.4–5.2 m/s), on all fours (`Zombie._quad`, diagonal trot on the humanoid skeleton so hits/ragdolls
  still work), leaping at him from within `LEAP_R` (`leap_t`, `hop`). Its own body (`_alien_look`, cached per
  part): pink limbs, moss plates and spikes on its back, a toothed maw; cyan eyes (`light_eyes`, LakeGlow colour).
- They come out of the lake: `Horde.set_lake(lake_rects)` finds shore spots (water 1.4 m out, clear land 1.6 m
  in); `_spawn_from_lake` picks one near him, `Zombie.emerge_from` bounds it from under the water onto the land
  (`EMERGE_T`), and a `splash` event makes Game throw spray and play `lurker_splash` (synth stand-in).
- `LakeGlow.frenzy` (eased to `frenzy_to`, set by Game while the lake round is active): glow held high and
  pulsing, surges back to back, a louder far-carrying hum (`_frenzy_hum`), brighter light.
- `--lurker [dir]` frames of them (sight off, so none are hidden).
- `Player.refill()` (quiver and cells full) on every workbench rank (`_bench_upgrade`) and Odditron gift.

## Water: floating bodies, sinking arrows (2026-12-03)
- `LakeGlow.water` (static, the lake's rects, set by Slice) and `LakeGlow.wet(p)`; surface at `LakeGlow.SURFACE`.
- The ground plane has its own layer (`PhysicsWorld.LAYER_GROUND`); a ragdoll part over the lake drops it from
  its mask and `Ragdoll._float` holds it up (buoyancy by depth, water drag, a swell bob): it plunges, bobs,
  floats. First touch calls `Ragdoll.on_splash` (Game `_splash`: spray and `lurker_splash`). No blood pool on water.
- An arrow coming down on the water goes into `Arrows.sinking`: slows, tips level, sinks, shrinks out (`SINK_T`),
  lost. Its hit sound is `hit_water` (synth stand-in, no file yet).

## Lake round fixes (2026-12-03, after the first playtest)
- Nothing spawned: every lake shore spot was behind unopened gates (Nav FAR). Now `LakeGlow.water` and the alien
  spots cover all water (`MapMeshes.water_rects`: lake, river, bog); with no reachable water a lurker comes up
  at a normal spawn point (`Horde._spawn_on_land`). `--lake-probe` logs wave 7 spawning headless.
- The hum: LakeGlow owns a looping player (`_hum_frame`), never restarted (Sfx's pooled players got stolen,
  which cut and restarted it); a steady `drone` synth (no beating partials, 4 s whole-cycle loop) instead of
  the pulsing `hum`; full distance falloff, so it's quiet away from the water.
- Close aim: `Player.lead` under 2.5 m keeps his facing but pitches to the target (low aliens were shot over).
- Lake aliens are four-legged water spiders: small body and head, long thin splayed legs (`SPLAY`), skeleton
  scale 1.2–1.32; hit boxes trimmed to the small body. Not yet seen rendered (the user's game was open).
- The lake round is mixed (2026-12-03): `Horde.LAKE_ALIENS` (0.4) of picks are lurkers out of the water, the
  rest the round's usual zombies from the ground spawns with cyan eyes. Lurkers light their own eyes in setup.

## The Weir Mill (2026-12-03) — the Odditron's next step

`scripts/mill.gd` (map `mill`, `power.branch`; MapBuilder `_mill`). Four things stand between the race and the cable,
in any order: open the **sluice** (chained: its key is in the straw of Walter Crane's cell under the church, in reach through the bars; then E on the sluice walk), prise the **stone** out of the axle's pulley (E from the
gantry, only with the tool shed's shovel), shoot the **log** jammed over the wheel outside (Game tests each flying
arrow's step against it: `Mill.shot`), loop on the **belt** at the engine. Race running + jams clear = the wheel
turns (jammed, it strains and groans); + belt = powered: sparks run the cable, a branch runs into the chapel to the
organ. `Odditron.powered`: without it the crank fills the pipes to STARVED (0.3) and wheezes "IT NEEDS POWER".
`Lift.powered`: the sealed door turns "BARRED FROM WITHIN" (the insane brother's room, for later: keep it shut).
Debug: "Run mill". Demo: `-- --mill <dir>`. Sounds are synth stand-ins (`mill/*` takes go in assets).

## THE GAMBLER (2026-12-03)

Bow perk `gambler`: arrow headshot kills in a row multiply the kill's points x1..x5 (`Bow.GAMBLER_MAX`); an arrow
kill below the neck loses the streak (`Combat.gamble`, `Combat.streak`). Kills by blasts, waves or the machete
don't touch it.

## The Drowned Lantern rebuilt, its cellar, the graveyard fence (2026-12-04)
- **Moved** 8 m north and 4 m west, up against the graveyard (`I` at (28, 0), 28 x 20): the Wake Door opens straight
  onto the graves at (49.75, 0), the Inn Doors face south at (34.5, 20) onto a new inn yard (V, z 20..32). The
  graveyard keeps a pocket west of the inn (x 12..28, z 0..8). Route, graves (a second small plot in the pocket),
  yews and `later` updated.
- **The fence** (user: "an actual fence instead of the blocks"): border kind `fence` (`MapBuilder._fence_seg`) on
  every graveyard edge (G|V, G|L, G|,), replacing the vault blocks and the railing: stone plinth, iron pickets with
  spear points between two rails, capped piers with a ball (one per corner, `_fence_piers`), a missing picket here
  and there. Stops feet, not eyes or arrows (collider kind `railing`, noRay).
- **Floor plan and dressing** (`scripts/maps/inn_dress.gd`, building `dress: "inn"`): taproom (west: the bar along
  the north wall, open at its east end, casks on a stillage and the back shelf behind it, a chalk tally slate struck
  through row by row, the hearth on the west wall with settles, rug, antlers, laid tables, one tipped over, a dead
  regular slumped at his supper), wake room (NE: three shrouded biers, candle stands, a coffin, salt across the
  threshold of the door to the graves), kitchen (SE: range and bread oven, work table, dresser, flour, churn, and
  the back stair up its north wall, barricaded at the top). Outside: the sign (a lantern under painted water), a
  yard with a trough, hitching rail, tables, a brewer's dray, barrels, woodpile, midden.
- **Upstairs**: not built. The stair is there, barricaded, as a hook for later (`later` "Inn upstairs").
- **LAMP GLASS** now stands on the back shelf behind the bar among the bottles (`crafting.parts.glass` at
  (10.55, 0.36), y 1.43), opaque and dusty like them (no emissive glass): only the prompt gives it away, and only
  from behind the bar.
- **The cellar** (user: "not obvious, out back/around"): slanted doors against the inn's west wall on the graveyard
  side, behind the woodpile (`cellar.hatch`; `MapBuilder._cellar`, kerb in `InnDress._round_back`). `scripts/cellar.gd`:
  E opens them (leaves swing up against the wall), E again: the screen goes black (`Hud.dark`), he's moved to the
  stair's foot below, it comes up with the light underground (`Weather.under`); E at the stair's foot: back up.
  The cellar (`D`, off the map like the Undercroft, `InnDress.cellar`): stair down with grey daylight at its head,
  casks along the west wall, stores and hams, a stove-in cask, and through an arch the brewhouse: copper, two vats,
  the dead brewer, and a lead pipe in from the lake whose joints weep the lake's light and drip into a pool
  **only once the mill's power runs** (user; `Cellar.powered` from `Mill.powered`, lights on area `Cellar.PIPE`
  through `Slice.area_dim`). No prompt anywhere says there's a cellar till he's at its doors.
- Demo: `-- --cellar <dir>` (the inn's rooms, yard, fence, round the back, down, the cellar, the pipe dark, with the
  lantern, powered, back up). Tests: `tests/test_cellar.gd`.
- **Underground lies under what's over it** (user): the lift's `under` offset, (0, +160), holds for all of it. The
  Undercroft (U) was already under the chapel and lift house; the cellar (D) is now under the inn, at (30, 160), its
  stair rising west toward the doors outside the inn's west wall; **the old passage** (`P`, x 37.3..39.7,
  z 132..160, 28 m, room for more down there) runs north-south under the graveyard from the Undercroft's charnel
  (south wall, between the ossuary shelves) to the cellar's north wall (east of the stores). Test:
  `test_underground_lies_under_what_is_over_it`.
- **One stone for all three** (user): D, P and U share the Undercroft's look with `"joints": 1.0` (ashlar: upright
  joints 1 m apart, staggered course by course on the world's grid, `MapBuilder._wall`).
- **The bricked-up ends** (user: "if you have the sledge hammer, you can interact with (no prompt) ... (needs
  sledgehammer on the other side too)"): a gap `[a, b, "bricked"]` (`MapBuilder._bricked`) has no frame; its infill
  is a late gate (`BRICKS` 105, 106; style and lock "bricks"; `quest.bricks`) built by `Gates._bricks` in the same
  stone, blocks and courses as the wall, so it doesn't show. `Quests.wall_near` / `hit_wall` from `Game._press_e`:
  without the sledgehammer E knocks (hit_stone, a puff); with it the wall comes down, its middle flying away from
  him as pieces of block that settle as rubble (dust, shake). Nothing is said either way.
- Underground light and `Cellar.below` now go by **where he is** (`Game._underground`: an `under` building), not by
  which way he came down, so he can go down the lift and come up the cellar stair or the other way. The lift can be
  **called** (CALL THE LIFT) from the end it isn't at (`Lift.call_lift`, about 4 s of chain).

## New Odditron powers (2026-12-04)
User's list, all in `Bow.PERKS` (weights: elements 1, middling 0.5, "pretty rare" 0.3, rare 0.2):
- **OVERLOAD** (0.3): every `OVERLOAD_EVERY` (5th) release is charged: x2 speed, x2 damage, a bigger arrow
  (`Player._shot`, counted by `shots_n`).
- **DEADEYE** (0.3): damage x1 within 4 m of the release, rising to x2.5 at 24 m (`Combat.deadeye`).
- **TRAILBLAZER** (0.3, `needs: "element"`: only offered with one): 35% of arrows drop patches of the element
  every 0.9 m of flight (`Arrows.on_trail` -> `Effects.patch`): 3.5 s, they ignite / chill / stun / corrode /
  VOID-mark and nibble at whatever stands in them.
- **SPLINTER** (id `shrapnel`, 0.3; not SPLINTERSHOT): where an arrow stops (flesh, wall, ground, beam's end:
  `Arrows.on_stop`), shards fly on its way 6 m in a cone, through bodies and walls (`Effects.shrapnel`, 0.45 x dmg).
- Debug menu (BOW PERKS): a "+" toggle under every element and every perk with a `plus`.
- HOMING toned down (2026-12-04): 10 m ahead, a 0.3 rad cone, 3 rad/s of bend.
- **SPLINTERSHOT +** (5 arrows, a wider shotgun fan), **TRINITY +** (5 converging), **BARRAGE +** (5): a perk with
  `plus` can be bought a second time like an element (`Bow.can_upgrade`), only once it's held; its `plus` applies
  in `Bow.rebuild`; the Odditron shows `plus_desc`.
- **VOID** (element, 1): hits mark (the element odds: 40%, 60% with VOID +) for 8 s; a marked zombie bursts when it
  dies (3.4 m, 1.1 x the marking damage, not through walls; a burst can kill and set off other marked ones);
  the major (15% / 25%): it collapses into a **black hole** that drags everything within 8 m in for 2.8 s and gnaws at
  the ones in its eye (`Effects._void`, `_open_hole`). Zombie: `void_mark`, `void_dmg`, `void_hole`.
- **BARRAGE** (0.2): a set slow rate (`BARRAGE_CD` 1.7 s, 5% less a Shoot speed rank: 1.19 s at the top), each release costs one arrow and
  looses 3 (BARRAGE + 5) in a rush, `BARRAGE_GAP` x the Shoot-speed cooldown apart (`Player.volley_left`). It stacks
  with SPLINTERSHOT / TRINITY (a fan each) and GRAVITON (a volley of waves on one cell).
- Demo: `-- --newpowers <dir>`. Tests in `tests/test_powers.gd`.

## The cellar stair is walked (2026-12-04)
No E and no long black once the doors are open: walking into them (`Cellar.walk_in`, 1 m/s toward the hatch) takes him
down; walking west into the cellar stair from its foot takes him up. A trip is two legs at 3 m/s (`Cellar.pose`, y from
`_height`: down the doors' steps above, up the stair's 0.6 slope below). It goes black only for `DIP` (0.22 s) either
side of the swap, and he comes into the cellar 2 m up its stair. Game drives his position, legs and facing from `pose`.
The lift never had a black: it's a ride.

## Sledgehammer swing, OVERLOAD's orb (2026-12-04)
- **Hammer**: E at a bricked wall (with the hammer) or SMASH THE PADLOCK (`hammer` in Quests.near's dict) runs
  `Game._swing_hammer`: he's held 1.35 s (`Player.hammer_t`), HunterRig builds a sledgehammer in the machete's grip and
  poses both arms over the clips (`HAMMER_KEYS`: out, overhead, down, hold, away); the blow lands at `HAMMER_HIT` 0.74 s.
- **OVERLOAD**: `Player.overload_next()`; HunterRig hangs a breathing ball of light (+ light) on the nocked arrow's head.
- **Roofs**: seeing in through a doorway or window no longer opens a building (the old PEEK rule is gone).
- **Veils**: tried (unexplored areas black from indoors) and taken out (user, 2026-12-05: "doesn't work").

## Modelled props (Forma)

Some props are modelled in Forma (github.com/wrong-nebula/forma, a headless CSG modeller, run through npm:
no install). Sources: `tools/forma/<name>.forma`; `sh tools/forma/build.sh [name...]` writes
`assets/models/<name>.glb` (committed) and a 4-view `tools/forma/<name>.png` to look at (not committed).
`MapMeshes.MODELED` names which piece kinds are drawn from models instead of boxes (so far the graveyard's
headstones: round with a carved cross, or peaked with a sunk panel, picked by position). `MapMeshes._model`
fits a model to its piece's rect and height, colours it the piece's colour and bakes box-style shading, into the
same vertex-coloured mesh as everything else; colliders are still the piece's box. Forma is Z-up with its front
on -y, which comes out as +z in the glb: the camera's side. tests/test_models.gd checks every glb is closed,
faces out.

More models (tools/forma): boat, oar, barrel, bucket, cauldron, eeltrap, rope, log, stump, axe, capstan, tent,
rock_a/b/c (decimated: faceted and light). `MapBuilder.model(group, name, at, rot, scale, color)` puts one anywhere
(a "model" piece: its foot's middle at `at`); `MapMeshes._model_xf` bakes it into the area's mesh.

## The camp, the lake shore, the river (2026-12-05)

- **Ground** (`MapMeshes._ground_quad`, `ground_color`): outdoor ground's corners coloured from the area's palette by
  value noise, with darker grassy patches from its `grass` colours: no more checkerboard of 2 m squares.
- **Shores** (`MapBuilder._shore_dress`, like `_bog_dress`): every lake and river edge onto open ground or forest.
  Lake: a strand of sand and shingle over the straight edge, pebbles, Forma boulders (`_boulder`; big ones on dry
  land get a collider unless near the path), reeds, driftwood. River: dark cut bank, grass leaning out, reeds,
  tussocks, stones in the current. Skipped by buildings and the jetty's foot (`_by_shore_works`). Under the water
  the beds now shelve up to a shore (`MapMeshes._shelf`, `SHELF`, `SHALLOWS`) instead of a sheer wall.
- **ShoreDress** (scripts/maps/shore_dress.gd): the boats (one beached with its oars, one keel-up on trestles being
  tarred), net racks hung with nets, crates with barrels, eel traps and rope, the winch, mooring posts, the jetty's
  planks, stringers, piles, ladder, a boat tied alongside and a lantern (a light) by the bell; the hostel ruin's
  broken posts, fallen beam, slates, chimney stack (collider), bunks (collider), and a fish drying rack outside.
  The lamp oil's corner (north-west inside) is kept clear.
- **CampDress** (scripts/maps/camp_dress.gd): the fire's tripod and pot, log seats, trodden earth; the lean-to (open
  west to the fire, hide and boughs, bedroll, pack, gin trap); tent; hide frame; game pole; woodpile, chopping stump
  and axe; the watch post's timbers; stumps; ferns along the south edge.
- **Ruin walls** (`MapBuilder._ragged`): every ruin's walls in stretches of their own heights, coping stones, moss,
  fallen stones. **Barricade** (`_barricade`): crates, barrels, logs, hay, plank walls, stakes leaning at the
  village. **Hedge** (`_hedge`): lumps and sprigs. Colliders unchanged.
- New dressing uses its own RandomNumberGenerators, so the rest of the map (graves, trees) is laid out as before.

## Bigger map, and lairs (2026-12-05)

- **Grown** to 36 x 36 cells (144 m): zones grew out into the forest rather than anything moving. The camp east (to
  x 40) and south (to z 68, past the crown wall, now a ragged wall across it), the graveyard east (to x 72), the
  village east (to x 72). The orchard's south stays forest (the hidden glade). Underground moved 24 m further south
  (`lift.under` [0, 184]) to stay out of sight of the new south edge. Long-term the user wants the map round a
  round lake.
- **Lairs** (`MapBuilder.lairs`, user: "strategic zombie spawn locations built into the environment"): outdoors the
  dead now come only from places in the scenery (an area with fewer than four keeps the old edge spots):
  - `trail`: `_plan_trails` (before the tiles) cuts notches TRAIL_W x TRAIL_DEEP into the forest's colliders every
    TRAIL_GAP m along outdoor edges, only where trees are all round; a zombie appears standing at the back and walks
    out (Horde.WALK_OUT). LairDress draws the track, brambles with rags, trees over it.
  - `grave`: open graves (`graves` dressing `open` share: `_open_grave`) and restless ones (`restless`, default 0.12:
    split turf). `cross: true` makes paupers' wooden crosses. The graveyard's east half has both.
  - `mire` (the bog's reed edges, a black hollow), `strand` (lake and river, a wet scar and dragged weed), `pit` (the
    camp's carcass pit, dressing kind "pit"), `hatch` (a cellar hatch, dressing kind "hatch": in the reeve's house ruin).
  - Spawns are [x, z, area, kind]; Horde.spawn_kinds; a "lair" event; Game._lair_cue throws earth, mud, water or
    leaves and plays a sound.
- Camp east: carcass pit, high seat, skinning frame and table, pelts, fallen tree, cart, snare line; ferns follow the
  wood's edge.

## The inn's upper floor (2026-12-05)

- Building **H**, "The Lantern's Upper Floor": off the map like the cellar (`"under": true`, at [-60, 140], 48 m
  clear of the Undercroft), the inn's footprint: a landing, the north/middle/south/small/corner rooms, the
  innkeeper's room, the linen store; a hole in its floor for the stairwell (`holes`). Dressed by `InnDress.upstairs`:
  the stair coming up through the well with its rail, the stairhead barricade broken through, the stopped clock, a
  lamp, beds (`_bed`), chests, washstands, a wardrobe; window light as cold lights, a lamp and a candle warm.
- **Upstairs** (scripts/upstairs.gd), walked like the cellar's stair: `MapBuilder._upstairs` (map `upstairs`: the
  kitchen stair's rect, rise, run, the swap x) gives `low` (kitchen floor, bottom step, swap) and `high` (the swap's
  height under the upper floor, the stairhead, onto the landing); walking north into the stair's side from the
  kitchen (`foot_zone`) goes up, east into the stairhead (`head_zone`) comes down. `Game._upstairs_frame`.
  tests/test_upstairs.gd walks it and checks every room can be reached from the landing.
- The map's `later` list still has the mill loft and the bell tower: the same treatment would give them floors.

## Feedback pass (2026-12-05, evening)

- **Veils** reverted (a60aa00). The old passage is `known` (map buildings: shown from the start, not black till
  stood in).
- **The smith**: the smithy key is on the nightstand in the smith's room upstairs at the inn (`quest.smith_key`,
  Quests.take_key: TAKE THE KEY; a key mesh till taken). The smith himself, turned (Smith.dress: apron, cap,
  hammer), is raised the first time the hunter comes up (`Game._raise_smith`, `quest.smith`): a brute,
  `Zombie.resident` (not in any wave's count, not recycled), `dormant` (stands still) while the hunter's out of H.
  The square's cart no longer has the smith under it (`smith` on the cart dressing); `_cart` no longer sets
  `quest.cart` (the last cart built took the key: the duplicates are gone, the camp has a handcart instead).
- Upper floor lit (three lamps on the landing, brighter rooms); the kitchen stair is 1.25 m off the east wall
  (foot 26.6; `foot_end` takes him up walking west into it); its stairhead barricade is only upstairs now.
- The orchard's cart tracks are gone. The graveyard shed is a stone tomb (`style: tomb`, THE OLD TOMB; vines door,
  lamp and shrine cell kept on its altar slab; purpose to rework). The gibbet rebuilt (`_gibbet`): cage on a chain;
  the notice board moved back to (0.5, 13.2).
- **Flicker**: flat obox patches near the ground get a position-hashed height offset (MapBuilder.obox).
- **OVERLOAD orb on every arrow**: BowAura.glow_over on the nocked arrow copies only the arrow (it had copied the
  orb hung on it).
- **RIME's first-use hitch**: Effects.prewarm draws the ice materials under the hunter's feet for three frames.
- **Lake**: four rows north (origin z -80); bed 4 m deep (shelves to it at the shores); the water tinted by its
  depth from the depth buffer (Grey._clear_water: clear and pale in the shallows, dark over the deep); the crash at
  (-15, -66), 1.7x, a ring of dim lights round its rim; surges (LakeGlow) are a flash at the crash and four pulses
  rolling out in circles (PULSES, PULSE_V, REACH); the whole lake's glow only rises a little with them. `--look surge`
  shoots one.
- The stars far east of the square: the sky past the map's east edge (it's wider now); no purpose yet.

## Offerings, the shrine's price, Velocity (2026-12-05)

- **Velocity** no longer pierces: `shred` (x what an arrow takes off armour, 1.2 to 2.3) and `bypass` (the chance
  it slips past armour into the body for full damage, 6% to 36%; Armor.arrow "bypass"). Speed and impact still rise
  (limbs, pins). LANCE keeps pierce.
- **Offerings** (scripts/offerings.gd, map `offerings`: buff id -> [x, y, z]; names Offerings.ITEMS): one innocuous
  thing per gift (the crow's feather under the gibbet: Pilgrim's Stride; the hand mirror on the wake room's basin:
  The Vigil; the egg in the burnt house: Second Rising; barley and a fleece on the square's stalls; the stained
  glass by the chapel's south wall; honey by the hives; a silver coin on the old tomb's step; the innkeeper's
  spectacles upstairs; dice on a taproom table; a spyglass in the camp's watch post). E takes it (CARRYING lists it);
  at the awake shrine LAY THE ... (Shrine.lay, `placed`): the next judgement offers that gift alone.
- **The shrine turns** (Buffs.FREE 3, Buffs.taint): past the third gift ShrineLook.set_taint reddens the machine's
  light, the candle light and flames, the engulfing beam, and wells a red light at its foot. (Banes with the later
  gifts were tried and taken out: "they just counter the point of the buffs". The user's thinking about another cost.)

## The sealed door's lock: four brothers, the old tomb's vault (2026-12-05)

- **MonkLock** (scripts/monk_lock.gd) replaced the dial code: four stone brothers on plinths before the sealed door
  in the Undercroft's antechamber (`MapBuilder._monk_statues`, `quest.monks`), each turned a quarter round clockwise
  by E (S, W, N, E). Modelled in Forma (tools/forma/monk_*.forma, one shared robed body: scapular, folds, cord,
  pendant cross). The Lamplighter (lantern, lit), the Gravedigger (spade), the Fisher (fish, net), the Reader (cowl
  down, book). Which plinth each stands on,
  which way each must face and their starting turns are random each game (`stand`, `want`, `facing`).
- **The old tomb** (`_tomb_building`, the charnel dressing with `style: tomb`, rect [43.5, -18.5, 52.5, -8], clear of
  the groundskeeper's shed): enterable, ashlar walls, flags, a slab roof, iron doors latched (TOMB_DOOR 120, E opens).
  Its vault (`_tomb_vault`, `quest.tomb.tombs`): nine upright tombs (Forma: tomb_upright, tomb_abbot) in three rows of
  three, facing south, lanes round them all. No signs (user: "no symbols we need visualizations - vertical tombs"):
  each niche holds a brother's figure, the statue models at 0.6 (MonkLock._build_figures). The abbots' tombs, always
  the middle of each side, taller, candles on their ledges, hold the brother who must face that way; the others hold
  brothers at random; a corner one is broken, its figure fallen out before it (a lair). Set right: THE LOCK GIVES;
  with the mill's power on too, the door opens into Anselm's laboratory (below).
  tests/test_monk_lock.gd.

## Fewer, tougher late waves (2026-12-06)

User: "its a bit tedious killing 60+ zombies". `Horde.wave_count` = the old curve (`raw_count`) x `trim`: whole to
wave 7, tapering to 0.65 by wave 15, capped at 45 (CAP). `wave_hp` = the old health (`base_hp`) x `toughen`
(raw / new count), so each wave's total health is unchanged. Wave 10: 31 (was 36), x1.16 health; 15: 35 (54),
x1.54; 20: 45 (72), x1.6; 30: 45 (108), x2.4. `max_alive` and spawn gaps unchanged.

## Offerings are laid with F (2026-12-06)

User: "the shrine should still give 2 buffs to choose from unless you offer an item". Carrying an offering used to
turn the shrine's E into LAY THE ..., so pressing E twice gave one card. Now E always stands in judgement (two
cards); `Shrine.near` adds `alt` { prompt, use } when an offering's carried, shown as "F   LAY THE ..." and used
by KEY_F in Game. Laid, the prompt reads STAND IN JUDGEMENT · THE ... LAID, and that judgement offers its gift alone.

## Cleanup pass (2026-12-06)

User: "a path by definition shouldn't have things in the middle of it"; floating meshes, indoor flicker, the inn's
stair foot. Audit tools in tools/audit (headless: `-s res://tools/audit/audit.gd -- paths|float|flush`,
`water.gd`, `near.gd -- x z r`); `MapBuilder.trace` now also tags each obox with the line that made it (`src`).
- Paths: graves skip any plot within PATH_CLEAR (1.5 m) of the route (`rect_path_dist`); area lamp posts stand at
  the path's edge clear of anything (`off_path`, `_lamp_spot`); the path stops at the campfire's ring; the
  village's middle stall (and its cloth) moved off the road to [-10.5, 28, -7, 30]; the camp's watch-post ruin
  south off the path; a graveyard yew off it; the route's corner by the Floodgate House eased to [-25.4, -21.4]
  off its corner. test_map_builder.test_nothing_stands_in_the_paths keeps them clear.
- Inn stair: taken head on only (Upstairs.STRAIGHT): west onto its foot (`foot_end`), east into the stairhead;
  the side trigger (`foot_zone`) is gone; the two barrels that shut the floor before its foot moved down the wall;
  coming down he steps off its foot.
- Floating: house trade signs (the bracket ran along the wall 0.45 m out; now out from it, the board hung from it,
  its picture on both faces), the floodgate desk (sizes turned twice: its top across its legs), linen shelves
  (uprights), the kitchen spit (firedogs), the yard's fallen wheel, the shut room's sheet rope, a shelf, the
  mill's barrow and stool (legs), the skinning frame's hook, scrap iron, the taproom lamp's hook.
- Flicker (flush faces): crate bands, the bath's water, the smith's towel over the washstand's, the tomb's name
  plate and cornice, the passage's corbels.

## Beyond the sealed door: Anselm's laboratory, Brother Edmund, the boss (2026-12-06)

Spec: docs/superpowers/specs/2026-12-06-edmund-lab-design.md (story, room, boss, quest line; the user's to edit).
- **The room** (building X, "Anselm's Laboratory", off the map west of the antechamber, under the lake shore;
  `LabDress`): one 28 x 26 m hall: the font (Forma lab_font, a collider: the fight circles it), three pylons
  (lab_pylon) 7 m round it, the cage on its dais (north-west), four specimen tanks (west wall), three piers, Anselm's
  desk and shelves (north), the operating table (south-east), Anselm dead under the snapped bar by the door, scripture
  on the walls, floor channels from the font. `quest.lab` has it all in world coordinates.
- **The door**: the Undercroft's west wall has a gap marked "sealed" (no frame: the dressing's riveted frame stands in
  it); its leaves are a gate (LAB_DOOR 121, Gates style "sealed": the wheel spins, the leaves slide apart). Opened by
  `Lab.open_door` (E: OPEN THE DOOR) once the four brothers are right (MonkLock) and the mill runs. Before:
  SEALED · FOUR BROTHERS KEEP IT / THE LOCK HAS GIVEN · THE DOOR NEEDS POWER.
- **Lab** (scripts/lab.gd): the door, his three things (map `lab.items`: the LANTERN STOUT's cask in the inn's
  brewhouse, his BEADS in the straw of the third cell, reached through the bars, his PSALTER on the vestry desk), talk
  and give at the cage, the pylons' capacitors (three arrows each: `shot`, hooked like the mill's log, with aim-up
  `cap_under`), the cage (gate LAB_CAGE 122, style "cage"; its bars of light sink), the font, the tanks
  (`burst_tanks`), the channels (`flood`: every 7 s they glow then burn, 25), the pain window (`fed()`, PAIN_T 15 s,
  REBOOT_T 28 / 20). Hidden till he knows the room.
- **Edmund** (scripts/edmund.gd; Zombie variants `edmund`, `edmund_boss`): a Zombie driven by it (`Zombie.driver`;
  new hooks: `dmg_in` scales every blow through `hp`'s setter, `heavy`: no shove, launch, freeze, black hole or
  severing). Caged he paces and faces you (not in the horde: arrows pass him). Freed he walks out, talks, and the
  font takes him (TURN_T 4.5 s, 2.3x, cyan veins and eyes). The boss: swipe (90), rift (a lit crack out toward you,
  1.1 s, then 55), charge (a roar, then 7.5 m/s: you 70 and knocked flat; a wall or pier stuns 1.5 s; a lit pylon
  breaks and stuns 3 s), throw (a slab, a ring where it lands, 45); 60%: the tanks burst (four lurkers, residents of
  X); 30%: the channels flood, he's quicker. Fed (any pylon up): a tenth of every blow, heals 0.5%/s a pylon; none
  up: kneels, takes it all for 15 s. Health max(8000, 55 x base_hp(round)). Horde held while he's up.
  Dead: 5000 points, the font and pylons die, READ THE LAST PAGE at the desk (points to the crypt).
- **Lines**: Dialogue `edmund_*` (17, "retake": text only till recorded: files voice/edmund/<name>.wav drop in),
  `notes_anselm`, `notes_anselm_last` (text). HUD: the boss bar (`hud.boss`). Debug (WORLD): Lab: open, gifts /
  free Edmund / pylons down / wound Edmund. Demo: `-- --lab [dir]` (headless plays it through). tests/test_lab.gd.
- Not seen on screen yet (no windowed runs this session).
- **Premise change (user, later the same day)**: the ship carried the virus; the Visitors aren't the enemy; Anselm
  worked with them, tortured Edmund, turned on them, wants the dead as slaves, and is alive (gone below through the
  crypt). Edmund's lines and Anselm's notes rewritten for it (the torn page points below). The dressed body under the
  bar was Anselm: still to change (a Visitor he killed is the suggestion).
- **After the first look (user)**: brighter and more colourful (the font, pylons and cage lights up; each tank lit
  green; violet and blue fills in the corners; four hanging lamps; a light over the cage and one in him once
  turned). Re-laid: the cage on a two-step dais in the middle of the north wall (the room's back from the camera)
  with Anselm's machine on the wall behind it; the font at (14, 14.5) with the pylons W, E and S of it; four piers;
  the corners furnished: his study (NE), the surgery (SE), the ship's things and an empty pod (NW), stores and his
  cot (SW). Boss 3.0x (was 2.3), reach 3.3. No creatures from the tanks any more: phase two lights his eyes cyan
  (dark till then) and he's faster each phase (Edmund.SPEEDS 1.1 / 1.45 / 1.7, moves 1 / 0.85 / 0.7 as often).
- **Edmund, second look (user)**: always drawn (Sight skips `heavy` zombies: no cone, no dark rooms); ACID's melt
  never rolls on him (he corrodes); turning, he rots in three tears (Edmund._zombify: sleeves, the habit off his
  chest with ribs and wounds, then rot patches, bone, his jaw; blood bursts each time, fx palettes "blood", "rot"),
  hunches over (`_hunch`, 0.42 rad, head thrust out) and takes the brutes' heavy walk.
- **His reward: THE PENITENT** (user): a censer flail (Melee "penitent": 170 damage, 2.6 m reach, a wide arc, three
  at a swing, 0.9 s, `hit_metal`), every blow rolling LIVEWIRE at its + odds (Combat.melee_strike -> Effects.post_hit
  with `element_plus`: arcs on through four, the major locking them all up). It drops where he falls
  (Lab.finish(at): TAKE THE PENITENT) and goes in the melee slot for the machete. HunterRig builds it in the
  machete's grip: a brass-bound haft; the chain and censer hang free on a verlet pendulum (`penitent_frame`), the
  lake's light at its seam, incense and sparks off it (Game). The 5000 points are gone.
- **The quest (user)**: the ale is a good step; the rest should be about freeing him from the cage, not bringing him
  things. To be worked out with the user (the beads and psalter are placeholders).
- **The quest, reworked (user)**: "he should be in some electric cage ... get him ale, then cut the power to the cage,
  and then find the key (in Anselm's office in the church)"; the pylons stay dark till he's out. Now: the cage's bars
  are live (they crackle; E with the key: THE BARS ARE LIVE, a 12-point shock); the ale (Lab.GIFTS is just "stout")
  makes him lucid and he says how (edmund_free); the switch on the wall south of the door (LabDress._switch,
  `quest.lab.switch`, Lab.cut_power: THROW THE SWITCH, the bars go dead); the key in a hollowed Bible on Anselm's desk
  in his study, the chapel's Lady chapel (map `lab.office`, LabDress._office: desk, shelves, the lake map with the ship
  marked, his drawings of the Visitors, a trunk, a prie-dieu; the crypt's way down in its floor); UNLOCK THE CAGE
  (Lab.unlock): he walks out, and WAKE_AFTER 3.6 s later the pylons wake on him (Lab.wake, Anselm's trap) and he
  turns. Talked to again once lucid, he tells of the grey ones he saw (edmund_seen: he doesn't know what they are).
  The beads, psalter and their lines are gone.

- **Second rework (user, 2026-12-07; spec "Second rework")**: the switch and the Lady chapel's office are gone.
  - Cage: 7.2 x 3.8 along the north wall (LabDress CAGE_HALF, `quest.lab.cage_half`; Lab draws its bars round it,
    `cage_dist` for talk range). Edmund paces it drunk on the user's Mixamo clips, baked with
    `tools/bake_zombie_clips.gd -- edmund_walk edmund_drink` (a merge: the zombies' own FBX are on the Mac; the raw
    FBX are in `assets/src/mixamo/edmund/`, gitignored). Variant `edmund` walks `edmund_walk`, its "attack" is
    `edmund_drink` (Edmund.drink plays it with a bottle in his left hand; turning, `Zombie.pick_clips` gives him the
    boss's). Before the ale he rambles (Lab.ramble, Lab.RAMBLE, Game plays one when nothing's being said); his
    after-the-ale lines wait till he's drunk it.
  - Power: the board by the door (LabDress._board, `quest.lab.breakers`, `loads`), four breakers wired a new way each
    game (Lab.wiring), cables built by Lab along the ceiling. Lab.throw: the cage's cuts the power; a wrong one shocks
    (12), Edmund shouts (edmund_wrong), and its harm lands when the spark does (Lab._harm: a tank cracks and Game
    spawns a lurker; the font surges; the pylons flare). Debug-free test: test_lab.test_the_breakers.
  - Anselm's rooms (building A, StudyDress, Study): up the Lady chapel's stair (map `loft`, a second Upstairs; the
    builder's `_upstairs` takes a `shift` for where the stairwell is in the floor above), behind a grille whose key
    ring ("ring") is on his lab desk. The cage key is "hidden" in his safe till it opens (Lab.reveal). The safe's
    three dials (Hud.safe; A D, W S or wheel, E tries); the combination is LakeChart.plan(seed): the chart on the
    chart table, E shows it (Hud.chart, drawn by LakeChart.draw). Debug: "Study: go up", "Study: the combination".
    Tests: tests/test_study.gd. New text-only lines (retake): edmund_ramble_*, edmund_wrong, edmund_free (new), notes_study.
- **Edmund's lines (user, 2026-12-07: "I only want edmunds lines to be the voice in Downloads ... the voiced lines
  have everything we need")**: only his recorded lines are in: `edmund_first` and `edmund_ramble_01..13` (the
  user's take, cut at its pauses) and the six boss lines. The scripted ones (after the ale, how to get him out, "not
  that one", the grey ones, the bars quiet, open it, the pillars) are gone, and with them the SPEAK prompt once he's
  had the ale. The way on is told by the world: the grille's prompt names Anselm's keys, the chart and the notes.
