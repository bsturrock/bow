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
| `footsteps/grass`, `footsteps/dirt`, `footsteps/stone` | single boot footstep per surface | all takes except `step_dirt_04_long5s` |
| `melee` | object swung through the air; machete chopping into a carcass (trimmed) | `machete_swing_02`, both hits |
| `gore` | wet blood splatter; head exploding (silence trimmed) | all |
| `explosive` | burning fuse fizz; body bursting from inside (wet thump, no boom); small charge in the ground (dirt/stone chips); big firecracker bang + crackle layered on every blast (replaced a grenade boom, too artillery) — trimmed, ground takes peak-normalised | all |
| `zombie` | groans, moans, snarls, hurt grunts | not yet |
| `arrow/impact_earth` | arrow thudding into packed dirt, short dull thump, dry, close field recording (via the ElevenLabs plugin) | all four, trimmed to 0.45 s (WAV) |
| `arrow/fly/flight_*`, `arrow/impact_wood/wood_*` | the arrow_whoosh and hit_wood takes above | WAV cuts by `tools/sfx/tidy_takes.gd`: the whoosh starting on release (it began 0.12-0.28 s in), wood 01 stopped at 0.4 s (it struck again at 0.45 s); 02 and 04 ring (a 775 Hz tone, a 2.1 kHz squeak), not used |
| `perks/zap_01`-`06` | electrical short circuit, loud snap and spitting spark crackle (01, 02); stun gun discharge, harsh rapid clicking electric crackle (03, 04); high-voltage spark gap discharge, one violent snap with a short buzzing sizzle (05, 06); all close field recordings (the first two rounds of zaps didn't work) | all six, lead-in (0.2-0.4 s) trimmed, 1 s |
| `perks/fire_flight`, `perks/frost_flight` | burning arrow whooshing past, fluttering fire roar; fast cold whoosh with brittle crackling ice hiss (close field recordings) | all, 1 s, riding a perked arrow |
| `perks` | petrol-soaked cloth igniting, deep low whump then rough crackling burn, close field recording; ice freezing fast, crackling frost; block of ice shattering; high-voltage electrical arc flashover, harsh snapping crackle and sizzling hum, close field recording (the first fire and zap, a quick whoosh and a short arc zap, were too cartoony) (`eleven_text_to_sound_v3` through the ElevenLabs Claude Code plugin, 4 takes each, flow "Bowhunter perk sounds") | all, as WAV: silence trimmed, capped at 1.0 to 1.8 s with a fade, takes of a cue matched in loudness (`tools/sfx/tidy_takes.gd`) |

Takes named `_long5s` came back 5 s long instead of short. They are kept only for reference.
