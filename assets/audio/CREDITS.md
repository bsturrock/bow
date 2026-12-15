# Audio credits

All files under `assets/audio/sfx/` were generated with ElevenLabs Sound Effects
(`eleven_text_to_sound_v3`) on the project owner's paid Creator plan, 2026-12-01.
ElevenLabs grants paid-plan users commercial-use rights to generated output, so no
attribution is required in the shipped game. Check ElevenLabs' current terms before release.

| Folder | Prompt (short) | Used in game |
|---|---|---|
| `arrow/shoot` | recurve bow shot, string twang + launch whoosh | `bow_shoot_05`–`_08`, random per shot (heavy bow thwack / tight-string snap; `_04` retired as too plucky) |
| `arrow/fly` | arrow flight, soft air whoosh, no whistle | `arrow_whoosh_01`–`_04`, random per shot |
| `arrow/impact_zombie` | arrow into rotting flesh, wet thunk | `hit_zombie_01` |
| `arrow/impact_wood` | arrow into tree trunk, thunk + wobble | `hit_wood_01` (also pitched down for earth) |
| `arrow/impact_stone` | arrow glancing off stone, clack + clatter | `hit_stone_01` |
| `arrow/impact_metal` | arrowhead off metal armour, ping + clang | `hit_metal_01` |
| `footsteps/<floor>` | the user's own ElevenLabs takes, a single leather or hard-soled boot step on each floor: dry grass, lush grass, dirt, mud, wood, indoor stone tile, outdoor stone | all 21 (three a floor), as WAV: lead-in trimmed (up to 0.17 s), cut to 0.6 s, every take at -24 dB RMS (`tools/sfx/tidy_takes.gd`) |
| `footsteps/wet_stone`, `footsteps/puddle` | the user's own ElevenLabs takes for the cave sixty years ago (2026-12-14): a boot on wet rock, a boot into a shallow puddle | all six (three each), as WAV by `tools/sfx/tidy_takes.gd`: wet stone cut to 0.6 s, puddles to 0.8 s so the splash after the step rings out; the loudest wet-stone take brought down 2.6 dB to match; puddles played 2 dB above the other floors because the boot lands softer |
| `melee` | object swung through the air; machete chopping into a carcass (trimmed) | `machete_swing_02`, both hits |
| `gore` | wet blood splatter; head exploding (silence trimmed) | all |
| `explosive` | burning fuse fizz; body bursting from inside (wet thump, no boom); small charge in the ground (dirt/stone chips); big firecracker bang + crackle layered on every blast (replaced a grenade boom, too artillery); the body and ground blasts played as WAV cuts starting on their main hit (`flesh_*`, `ground_*`: the splat had trailed the crack by 0.15 s) — trimmed, ground takes peak-normalised | all |
| `zombie` | groans, moans, snarls, hurt grunts | not yet |
| `zombie/voice` | the user's ElevenLabs takes: a single undead male groan (`groan_*`), a single aggressive snarl (`aggro_*`), four each | all, trimmed (0.12-0.24 s lead-in) and levelled; played by `scripts/voices.gd` |
| `arrow/impact_earth` | arrow thudding into packed dirt, short dull thump, dry, close field recording (via the ElevenLabs plugin) | all four, trimmed to 0.45 s (WAV) |
| `arrow/fly/flight_*`, `arrow/impact_wood/wood_*` | the arrow_whoosh and hit_wood takes above | WAV cuts by `tools/sfx/tidy_takes.gd`: the whoosh starting on release (it began 0.12-0.28 s in), wood 01 stopped at 0.4 s (it struck again at 0.45 s); 02 and 04 ring (a 775 Hz tone, a 2.1 kHz squeak), not used |
| `explosive/boom` | the user's four ElevenLabs takes: a wet explosion (body), a firecracker explosion, a grenade explosion, a gunpowder explosion | a backup explosion (tried, then reverted to the blast_flesh / blast_ground / cracker set): all four layered in a body, the three dry ones in the ground; the wet one's 0.25 s lead-in trimmed so they hit together |
| `perks` | petrol-soaked cloth igniting, deep low whump then rough crackling burn, close field recording; ice freezing fast, crackling frost; block of ice shattering; short electric arc zap, sharp crackle and buzz (the first round: the user's pick over an arc flashover and a short circuit / stun gun / spark gap round) (`eleven_text_to_sound_v3` through the ElevenLabs Claude Code plugin, 4 takes each, flow "Bowhunter perk sounds") | all, as WAV: silence trimmed, capped at 1.0 to 1.8 s with a fade, takes of a cue matched in loudness (`tools/sfx/tidy_takes.gd`) |

Takes named `_long5s` came back 5 s long instead of short. They are kept only for reference.

## Music

`assets/audio/music/beneath_the_old_stones.mp3` and `_2.mp3`: two takes of "Beneath the Old Stones", the
user's tracks (2026-12-01). Played by `scripts/music.gd` one after the other, crossfading, on a low
"Music" bus (-30 dB, top end down 6 dB above 3 kHz) so it stays behind the sound effects.

`assets/audio/music/ruin_of_the_sanctum.mp3`: "Ruin of the Sanctum", the user's track for the boss battle
(2026-12-06, Edmund). `Music.boss` crossfades it in over the others when he turns and loops it, the Music bus up to
-9 dB for it; `Music.boss_end` takes it back out when he dies.

## Weather

`assets/audio/weather/`, layered by `scripts/weather.gd`:
- Rain beds: `drizzle` and `heavy_rain` are the user's ElevenLabs takes ("little rain drizzle", "intense
  continuous heavy rain"); `rain` is a seamless 20 s loop made through the plugin (steady rain on grass,
  leaves and dirt). Kept as the stereo MP3s they came as; each crossfades into itself at its end.
- `wind`: the user's ("strong sustained outdoor wind"), its own gusting layer.
- `thunder_close_*`, `thunder_near_*`, `thunder_distant_*`: the user's takes, four a kind (a violent
  close-range strike, a single powerful nearby one, a single distant one), trimmed to WAV and levelled
  within each kind. The first round (three generated thunder takes, a drizzle and a storm loop) is gone.

## Voice and round start

- `assets/audio/voice/ranger/hallowmere_intro.wav`: the user's ElevenLabs line in the Ranger's voice ("Not a
  soul on the road. No smoke from the chimneys. Even the bloody birds have gone quiet. What in God's name has
  happened here?"), lead-in trimmed, levelled to -20 dB RMS. Subtitle times from an ElevenLabs Scribe
  transcript of it. Played by `scripts/dialogue.gd`.
- `assets/audio/sfx/round/round_start.wav`: the user's ("a short, ominous" sting), trimmed and levelled; at
  each wave's start.
- `assets/audio/voice/ranger/smithy_locked.wav`, `smithy_key.wav`, `smithy_open.wav`: the user's lines for the
  smithy quest ("Locked. Bloody typical. Must be a key about somewhere." / "What's this, then? An old iron
  key. About time." / "There we are. Let's see what the old smith left behind."), lead-in trimmed, levelled to
  the intro's -22.3 dB RMS (tools/sfx/tidy_takes.gd). Subtitle times from ElevenLabs Scribe transcripts.
- `assets/audio/voice/monk/journal_1.wav`, `journal_2.wav`: the user's two monk's journal lines (2026-12-02;
  "monk journal 1/2"): the shrine's ("The Lord will not bestow His gifts upon those who merely ask...") and
  the one in the chapel's vestry ("Brother Edmund received the Lord's strength on Tuesday... I've had the groundskeeper remove the heart...";
  the user's second take, "new monk journal 2", replaced the first), lead-in
  trimmed, levelled to -22.3 dB RMS. Subtitle times from ElevenLabs Scribe transcripts (flow "Bowhunter monk
  journal lines").
- `assets/audio/voice/edmund/first.wav`, `ramble_01.wav` ... `ramble_13.wav`: the user's ElevenLabs take of Brother
  Edmund raving in his cage (2026-12-07, "Edmund_gen_s50_sim75_v4", about 3 minutes), levelled to -22.3 dB RMS and
  cut at its own pauses: its last part ("Brother, is that you? ...") is his first line, the rest his rambles before
  the ale. Subtitle times from an ElevenLabs Scribe transcript (flow "Bowhunter: Edmund takes transcription").
- `assets/audio/voice/monk/journal_3.wav`: the organist's notebook ("Brother Anselm says the Lord stirs only when
  the organ sings. So I crank. ... no one I would care to meet."), the hymn's clue in the windows. Generated
  2026-12-11 with the user's ElevenLabs voice "organist_2" on Eleven v4, one take, replacing the take whose words
  no longer matched, levelled to -22.3 dB RMS with `tools/bow takes`. Subtitle times from the generation's own word
  timings.
- `assets/audio/voice/priest/journal_1.wav`: Father Aldric's journal ("They have locked me below with the bones.
  ... I helped them carry it up from the lake."), where the organ's handle went. Generated 2026-12-11 with the
  user's ElevenLabs voice "aldric" on Eleven v4, one take, replacing the take whose words no longer matched,
  levelled to -22.3 dB RMS with `tools/bow takes`. Subtitle times from the generation's own word timings.
- `assets/audio/voice/ranger/try_floodgate.wav`, `race_dry.wav`, `wheel_idle.wav`, `door_dead.wav`,
  `organ_starved.wav`, `monk_door.wav`, `padlock_rusted.wav`, `bench_idle.wav`, `back_door.wav`,
  `shrine_marks.wav`, `shrine_wrong.wav`, `organ_sour.wav`: the Ranger on a first failed try at the chained
  floodgate, the dry race, the idle wheel, a door with no power, the starved organ, the monks' sealed door, the
  rusted padlock, the bench without its parts, the barred back door, the shrine waiting for its bells, a wrong
  bell, and a wrong hymn (lines as in `scripts/dialogue.gd`). Generated 2026-12-11 with the user's ElevenLabs voice
  "Ranger" on Eleven v4, one take each, levelled to -22.3 dB RMS with `tools/bow takes`. Subtitle times from the
  generations' own word timings.
- `assets/audio/voice/ranger/lantern_hook.wav`, `lantern_well_glow.wav`, `lantern_well_dry.wav`, `lantern_board.wav`,
  `lantern_rope.wav`, `lantern_found.wav`, `lantern_dry.wav`, `lantern_reeve.wav`, `lantern_chest.wav`,
  `lantern_chain.wav`, `lantern_attic.wav`, `lantern_maypole.wav`, `lantern_day.wav`, `lantern_gutter.wav`,
  `lantern_hung.wav`, `lantern_morning.wav`: the Ranger through the Drowned Lantern side quest, from the inn's bare
  hook and the glowing well to the lamplighter's verdict (lines as in `scripts/dialogue.gd`). Generated 2026-12-11
  with the user's ElevenLabs voice "Ranger" on Eleven v4, the better of two takes each, levelled to -22.3 dB RMS with
  `tools/bow takes`. Subtitle times from the generations' own word timings.
- `assets/audio/voice/ranger/lantern_well_dry.wav`, `lantern_rope.wav`, `lantern_found.wav` (second takes, new words) and
  `lantern_woken.wav`: the well with nothing to hold on to, the rope off the lake shore's boat, the dark lantern by
  its lit puddle, and the bricked arch gone. Generated 2026-12-13 with the user's ElevenLabs voice "Ranger" on
  Eleven v4, one take each, levelled to -22.3 dB RMS with `tools/bow takes`. Subtitle times from the generations'
  own word timings.

## Smithy quest

The user's ElevenLabs takes (2026-12-02, replacing the first generated ones), trimmed and peak-normalised by
tools/sfx/tidy_takes.gd; kept apart so other doors can use them:
- `assets/audio/voice/edmund/free.wav`: Brother Edmund after his ale ("Ahh. There he is. The man I was. Brief
  fellow. ... believe nothing I say."), where the cage key went and whose keys lie on the desk. Generated 2026-12-11
  with the user's ElevenLabs voice "Edmund" on Eleven v4, the first of two takes, levelled to -22.3 dB RMS with
  `tools/bow takes`. Subtitle times from the generation's own word timings.
- `assets/audio/voice/edmund/bars.wav`: Brother Edmund on the cage's five lamps ("Five little lamps upon the rail...
  I have never once seen all five asleep."), the clue to the live bars. Generated 2026-12-11 with the user's ElevenLabs
  voice "Edmund" on Eleven v4 (the voice and model of his ramble take), the second of two takes, levelled to -22.3 dB
  RMS with `tools/bow takes`. Subtitle times from the generation's own word timings.
- `sfx/doors/try_locked_01.wav`: someone trying a locked door ("Someone attempting t…" take 3).
- `sfx/pickups/key_01.wav`: a key picked up ("A short, satisfying…" take 4).
- `sfx/doors/key_unlock_01.wav`: an antique iron key turned in its lock ("An antique iron key…" take 4).
- `sfx/doors/open_01.wav`: an old wooden door creaking open ("An old wooden cottag…" take 3).

## Workbench

- `sfx/workbench/upgrade_01.wav`: the user's ElevenLabs take ("Three heavy, percuss…" take 3, 2026-12-02): four
  heavy strikes when a rank is bought at the workbench. Lead-in trimmed, peak-normalised by
  tools/sfx/tidy_takes.gd (2.0 s, RMS -27 dB, about the doors' level).
- `sfx/workbench/upgrade_chime_01.wav`: the user's ElevenLabs take ("stylized upgrade chi…" take 4,
  2026-12-02): a chime on the first strike. Peak-normalised by tools/sfx/tidy_takes.gd (0.6 s, RMS -21 dB),
  played 3 dB down and at its own pitch.

## The shrine and the buffs

ElevenLabs sound effects (eleven_text_to_sound_v3, 2026-12-02; names approved by the user), four takes each on
the flow "Bowhunter shrine sounds", one picked by level and onset (the others there to swap in), trimmed and
levelled by tools/sfx/tidy_takes.gd:
- `sfx/shrine/`: `click_01` (a faint latch in the stone), `power_on_01` (the heart going back in), `candle_01`-`03`,
  `hum_loop_01` (the drone, its end crossfaded into its start to loop), `answer_01` / `wrong_01` (the shrine
  answering a bell), `arc_01` (the third bell's energy), `wake_01`, `whirr_01` (at work), `glyph_tick_01`,
  `glyph_settle_01` (the cards).
- `sfx/bells/`: `church_01`, `lake_01`, `graveyard_01`.
- `sfx/buffs/`: `engulf_01` (the gift's light), `second_rising_01` (the gravity wave: Second Rising and Heaven's
  Wrath).
- `sfx/shed/`: `vine_cut_01`-`03`, `vines_fall_01`, `cell_pulse_01`; `sfx/pickups/cell_01`.


## Splashes

The user's ElevenLabs takes (2026-12-07), trimmed and peak-normalised by tools/sfx/tidy_takes.gd:
- `sfx/water/splash_large_01.wav`: "heavy object falling" into water: a body into the lake, a lake thing out of it,
  the mill's log off the wheel, a lab tank bursting (`splash_large`).
- `sfx/water/splash_small_01.wav`, `splash_small_02.wav`: "group of small objects" into water: a severed limb, gibs,
  an arrow (`splash_small`).

## The Drowned Lantern

ElevenLabs sound effects (`eleven_text_to_sound_v3`, generated 2026-12-11 through the ElevenLabs plugin, four takes
each). Picked by measurement only (nobody listened): no clipping, a single event inside the cap, a clean onset and
decay. Lead-in trimmed, peak-normalised and capped with a fade by tools/sfx/tidy_takes.gd; the takes of a cue then
matched to within 2 dB of the quietest. Mono 16-bit 44.1 kHz WAV:
- `sfx/lantern/lift_01`-`03`: a heavy glass lantern lifted out of shallow water, streaming, drips (takes 2, 4, 1; 3.0 s).
- `sfx/lantern/dip_01`-`03`: a hot iron lantern plunged into water, hiss, a flame catching (takes 2, 1, 3; 2.2 s).
- `sfx/lantern/die_01`-`03`: a lantern flame snuffed out, wet hiss and a puff (a second generation, because the
  first four came out 30 dB too quiet; takes 2, 3, 1; 1.4 s).
- `sfx/lantern/rope_creak_01`-`03`: thick hemp rope creaking under a man's weight in a well (takes 2, 4, 3; 2.5 s).
- `sfx/lantern/lamp_catch_01`-`03`: an oil street lamp lighting, whump and glass ting (takes 1, 2, 3; 1.4 s).
- `sfx/lantern/lamps_out_01`-`03`: several lamp flames snuffed at once (takes 2, 3, 1; 1.6 s).
- `sfx/lantern/chest_lift_01`-`02`: a heavy iron-bound chest lifted off stone, creak, coins shifting (takes 2, 4; 2.0 s).
- `sfx/lantern/chest_set_01`-`03`: the chest set down on wood, thud, coins settling (takes 1, 2, 3; up to 2.0 s).
- `sfx/lantern/rope_drop_01`-`03`: a coil of rope dropped down a stone well, slap, small splash (takes 1, 2, 3; 3.0 s).
- `sfx/lantern/hang_01`-`03`: an iron lantern hung on a wall hook, clink, chain rattle, ting (takes 2, 4, 1; 2.0 s).
- `sfx/lantern/ladder_01`-`03`: an old wooden ladder creaking under slow steps (takes 4, 2, 1; 2.5 s).
- `sfx/lantern/fire_out_01`-`02`: a large fire dying in one long exhale (takes 4, 1; 3.5 s, faded at the cap).
- `sfx/lantern/hum_loop_01`: a soft glass-rim drone (take 1): 5.0 s from 7.0 s in, its last 0.5 s crossfaded
  (equal power) into its start to loop, at -30 dB RMS like the shrine's hum.
- `sfx/lantern/feast_crowd_loop_01`: a village feast crowd, murmur and laughter (take 1): 10.0 s from 6.0 s in, the
  steadiest stretch of the four takes, its last 1.5 s crossfaded into its start, at -30 dB RMS.

`assets/audio/music/midsummer_feast.mp3`: "Midsummer Feast", an instrumental medieval fiddle dance for the feast
(`eleven_music_v2_5`, generated 2026-12-11 through the ElevenLabs plugin; take 3 of 4, the steadiest in level, 150 s,
kept as generated).
