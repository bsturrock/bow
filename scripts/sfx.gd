class_name Sfx
extends Node3D
## Game sound effects (ElevenLabs-generated, assets/audio/sfx). One pool of 3D players; each cue picks
## a random take (never the same take twice in a row) with a little pitch jitter. The iso camera sits
## 60 m out, so distance falloff is done by hand from the hunter rather than from the listener.
## Game calls shoot() on release, arrow_events() with Arrows.update()'s events, listen() per frame and
## step() as each of the hunter's feet comes down (HunterRig.stepped).

const DIR := "res://assets/audio/sfx/"
const CUES := {
	"shoot": { "files": ["arrow/shoot/bow_shoot_05", "arrow/shoot/bow_shoot_06", "arrow/shoot/bow_shoot_07",
		"arrow/shoot/bow_shoot_08"], "db": -8.0 },   # up 4 dB (user: "bring up bow sounds a bit")
	# the arrow_whoosh MP3s started 0.12-0.28 s in and ran on after the arrow had landed (heard as a late
	# landing): trimmed to start on release (WAV), and cut off when the arrow lands (arrow_events)
	"flight": { "files": ["arrow/fly/flight_01", "arrow/fly/flight_02", "arrow/fly/flight_03", "arrow/fly/flight_04"], "db": -19.0 },
	"hit_flesh": { "files": ["arrow/impact_zombie/hit_zombie_01"], "db": 2.0 },
	# hit_wood_01 cut at 0.4 s: it struck again 0.45 s in (heard as an echo). hit_wood_02 and _04 ring
	# (a 775 Hz tone, a 2.1 kHz squeak on the hit: user, "sounds terrible"), so they're out
	"hit_water": { "files": ["arrow/impact_water/water_01"], "db": -8.0, "synth": "hiss", "pitch": 1.8 },   # (synth stand-in)
	"hit_wood": { "files": ["arrow/impact_wood/wood_01"], "db": -4.0 },
	"hit_stone": { "files": ["arrow/impact_stone/hit_stone_01"], "db": -1.0 },
	"hit_metal": { "files": ["arrow/impact_metal/hit_metal_01"], "db": -2.0 },
	# an arrow into packed dirt (it was the wood thunk pitched down, echo and all)
	"hit_earth": { "files": ["arrow/impact_earth/hit_earth_01", "arrow/impact_earth/hit_earth_02",
		"arrow/impact_earth/hit_earth_03", "arrow/impact_earth/hit_earth_04"], "db": -4.0 },
	"machete_swing": { "files": ["melee/machete_swing_02"], "db": -6.0 },
	"machete_hit": { "files": ["melee/machete_hit_01", "melee/machete_hit_02"], "db": -2.0 },
	# limbs off, decapitations: the generic wet splatter; heads bursting get their own
	"splatter": { "files": ["gore/splatter_01", "gore/splatter_02"], "db": -2.0 },
	"head_burst": { "files": ["gore/head_burst_01", "gore/head_burst_02"], "db": 0.0 },
	# explosive arrows: the fuse once it lodges; a body bursting from inside, or a charge in the ground/wall
	"fuse": { "files": ["explosive/fuse_01", "explosive/fuse_02"], "db": 6.0 },
	# a backup explosion (the user's four layers, tried and reverted 2026-12-01; LAYERED_BLASTS, the debug
	# panel's 4-layer blast), all at once: in a body a wet burst, a firecracker crack, a grenade boom and a
	# gunpowder blast; in the ground or a wall the three dry ones. Each layer put back to the level it came
	# in at, the lot 4 dB down so four together don't slam the limiter.
	"blast_layers": { "files": ["explosive/boom/boom_wet_01"], "db": -4.1, "bus": "Blast", "falloff": 0.5,
		"with": ["boom_fire", "boom_grenade", "boom_powder"] },
	"blast_ground_layers": { "files": ["explosive/boom/boom_grenade_01"], "db": -4.3, "bus": "Blast", "falloff": 0.5,
		"with": ["boom_fire", "boom_powder"] },
	"boom_fire": { "files": ["explosive/boom/boom_fire_01"], "db": -4.4, "bus": "Blast", "falloff": 0.5 },
	"boom_grenade": { "files": ["explosive/boom/boom_grenade_01"], "db": -4.3, "bus": "Blast", "falloff": 0.5 },
	"boom_powder": { "files": ["explosive/boom/boom_powder_01"], "db": -8.2, "bus": "Blast", "falloff": 0.5 },
	# blasts carry: half the usual fall-off with distance, and the body up for weight (user: muffled, "like
	# it's far away", after the shelf and the softer crack). The body and ground takes are cut to start on
	# their main hit (blast_flesh_* built up for 0.15 s: the splat trailed the crack)
	"blast": { "files": ["explosive/ground_01", "explosive/ground_02"], "db": 3.0, "bus": "Blast",
		"with": ["explosion", "explosion_sub", "blast_wet"], "falloff": 0.5 },
	# a body bursting is the same explosion with the wet splat on top (it was built on the splat, a low
	# thump 5 dB over the debris: body blasts came out deeper than the rest, user)
	"blast_wet": { "files": ["explosive/flesh_01", "explosive/flesh_02"], "db": -6.0, "bus": "Blast", "falloff": 0.5 },
	# the firecracker layer under every blast: down and a touch lower in pitch, so it pops less (user: "too
	# poppy"), but not so low it goes dull (0.88 was)
	"explosion": { "files": ["explosive/cracker_01", "explosive/cracker_02", "explosive/cracker_03", "explosive/cracker_04"], "db": -3.0, "bus": "Blast",
		"pitch": 0.94, "falloff": 0.5 },
	"blast_ground": { "files": ["explosive/ground_01", "explosive/ground_02"], "db": 3.0, "bus": "Blast", "with": ["explosion", "explosion_sub"],
		"falloff": 0.5 },
	# the rumble under every blast: the user's grenade take through a 200 Hz low-pass (SUB_BUS), its bang gone
	"explosion_sub": { "files": ["explosive/boom/boom_grenade_01"], "db": -2.0, "bus": "BlastSub", "falloff": 0.5 },
	# bow perks (Effects; ElevenLabs takes tidied by tools/sfx/tidy_takes.gd): catching fire, freezing
	# solid, a frozen body breaking, lightning. Levels against hit_flesh (RMS about -22 dB): fire is dense
	# (-18), the zap -23, the shatter -30, the frost sparse crackles (-36) with full peaks, so no boost
	"ignite": { "files": ["perks/ignite_01", "perks/ignite_02", "perks/ignite_03", "perks/ignite_04"], "db": -2.0 },
	"freeze": { "files": ["perks/freeze_01", "perks/freeze_02", "perks/freeze_03", "perks/freeze_04"], "db": 4.0 },
	"shatter": { "files": ["perks/shatter_01", "perks/shatter_02", "perks/shatter_03", "perks/shatter_04"], "db": 3.0 },
	# LIVEWIRE arcing or locking one up: the first round's short arc zaps (the user's pick of three rounds)
	"zap": { "files": ["perks/zap_01", "perks/zap_02", "perks/zap_03", "perks/zap_04"], "db": 1.0 },
	# the zombies' voices (Voices; the user's takes, trimmed and levelled): a groan now and then, an
	# aggressive snarl when one swings or gets very close
	"zombie_groan": { "files": ["zombie/voice/groan_01", "zombie/voice/groan_02", "zombie/voice/groan_03", "zombie/voice/groan_04"], "db": -6.0 },
	"zombie_aggro": { "files": ["zombie/voice/aggro_01", "zombie/voice/aggro_02", "zombie/voice/aggro_03", "zombie/voice/aggro_04"], "db": -2.0 },
	# footsteps, one cue per floor (Slice.floor_surface): the user's takes, three each, evened out and
	# trimmed to land on the footfall (tools/sfx/tidy_takes.gd); 4 dB down after a playtest ("footsteps quieter")
	"step_dry_grass": { "files": ["footsteps/dry_grass/dry_grass_01", "footsteps/dry_grass/dry_grass_02", "footsteps/dry_grass/dry_grass_03"], "db": -21.0 },
	"step_lush_grass": { "files": ["footsteps/lush_grass/lush_grass_01", "footsteps/lush_grass/lush_grass_02", "footsteps/lush_grass/lush_grass_03"], "db": -22.0 },
	"step_dirt": { "files": ["footsteps/dirt/dirt_01", "footsteps/dirt/dirt_02", "footsteps/dirt/dirt_03"], "db": -21.0 },
	"step_mud": { "files": ["footsteps/mud/mud_01", "footsteps/mud/mud_02", "footsteps/mud/mud_03"], "db": -20.0 },
	"step_stone": { "files": ["footsteps/stone/stone_01", "footsteps/stone/stone_02", "footsteps/stone/stone_03"], "db": -20.0 },
	"step_tile": { "files": ["footsteps/tile/tile_01", "footsteps/tile/tile_02", "footsteps/tile/tile_03"], "db": -20.0 },
	"step_wood": { "files": ["footsteps/wood/wood_01", "footsteps/wood/wood_02", "footsteps/wood/wood_03"], "db": -20.0 },
	# doors and keys (the user's takes; first for the smithy quest, Quests, and kept apart for reuse): a
	# locked door tried, a key picked up, a key turned in a lock, a door creaking open
	"door_try_locked": { "files": ["doors/try_locked_01"], "db": 0.0 },
	"key_pickup": { "files": ["pickups/key_01"], "db": -2.0 },
	"keys_jangle": { "files": ["gaoler/keys_jangle_01", "gaoler/keys_jangle_02", "gaoler/keys_jangle_03"], "db": -8.0, "synth": "keys", "takes": 4 },   # the gaoler's ring of keys (the user's takes, 2026-12-04; Tones' synth if they go missing)
	# (2026-12-04: was the key pickup's one clink, every ~0.7 s: "like repeating footsteps but its not footsteps")
	"key_unlock": { "files": ["doors/key_unlock_01"], "db": 0.0 },
	"door_open": { "files": ["doors/open_01"], "db": -1.0 },
	# the workbench: a rank bought (the user's take, "Three heavy, percuss…" #3: four heavy strikes, 2 s;
	# trimmed and peak-normalised by tools/sfx/tidy_takes.gd, RMS -27 dB like the doors), with the user's
	# chime on the first strike ("stylized upgrade chi…" #4, 0.6 s). The chime is a note, so it keeps its
	# pitch; 3 dB down, as it's denser than the strikes (RMS -21)
	"upgrade": { "files": ["workbench/upgrade_01"], "db": 0.0, "with": "upgrade_chime" },
	"upgrade_chime": { "files": ["workbench/upgrade_chime_01"], "db": -3.0, "jitter": 0.0 },
	# the shrine's quest and its gifts (Shrine; spec 2026-12-02-shrine-buffs-design): ElevenLabs takes (names
	# approved by the user, 2026-12-02; flow "Bowhunter shrine sounds", the other three takes of each there),
	# trimmed and levelled by tools/sfx/tidy_takes.gd. "falloff" 0: heard across the map, from the shrine's
	# way. "synth": the stand-in (Tones) if a file goes missing
	"shrine_click": { "files": ["shrine/click_01"], "db": -6.0, "synth": "click" },
	"shrine_power": { "files": ["shrine/power_on_01"], "db": -1.0, "synth": "power" },
	"candle_light": { "files": ["shrine/candle_01", "shrine/candle_02", "shrine/candle_03"], "db": -8.0, "synth": "candle" },
	"shrine_hum": { "files": ["shrine/hum_loop_01"], "db": -6.0, "synth": "hum", "jitter": 0.0 },
	"bell_sun": { "files": ["bells/church_01"], "db": 0.0, "synth": "bell_low", "jitter": 0.0, "falloff": 0.4 },
	"bell_water": { "files": ["bells/lake_01"], "db": 0.0, "synth": "bell_mid", "jitter": 0.0, "falloff": 0.5 },
	"bell_earth": { "files": ["bells/graveyard_01"], "db": 0.0, "synth": "bell_high", "jitter": 0.0, "falloff": 0.5 },
	"shrine_answer": { "files": ["shrine/answer_01"], "db": -2.0, "synth": "answer", "jitter": 0.0, "falloff": 0.0 },
	"shrine_wrong": { "files": ["shrine/wrong_01"], "db": -2.0, "synth": "wrong", "jitter": 0.0, "falloff": 0.0 },
	"shrine_arc": { "files": ["shrine/arc_01"], "db": 0.0, "synth": "arc" },
	"shrine_wake": { "files": ["shrine/wake_01"], "db": 0.0, "synth": "wake", "jitter": 0.0, "falloff": 0.0 },
	"shrine_whirr": { "files": ["shrine/whirr_01"], "db": -3.0, "synth": "whirr" },
	"glyph_tick": { "files": ["shrine/glyph_tick_01"], "db": -10.0, "synth": "tick" },
	"glyph_settle": { "files": ["shrine/glyph_settle_01"], "db": -4.0, "synth": "settle", "jitter": 0.0 },
	"buff_engulf": { "files": ["buffs/engulf_01"], "db": 0.0, "synth": "engulf", "jitter": 0.0 },
	"vine_cut": { "files": ["shed/vine_cut_01", "shed/vine_cut_02", "shed/vine_cut_03"], "db": -2.0, "synth": "vine_cut" },
	"vines_fall": { "files": ["shed/vines_fall_01"], "db": -1.0, "synth": "vines_fall" },
	"cell_take": { "files": ["pickups/cell_01"], "db": -3.0, "synth": "cell_take" },
	"cell_pulse": { "files": ["shed/cell_pulse_01"], "db": -10.0, "synth": "cell_pulse" },
	# the Odditron on the chapel's altar and the organ that powers it (Odditron): the names wait on the user's
	# approval, so for now each plays its synthesised stand-in (Tones). The handle's pickup and fitting are the
	# key's sounds (the user's)
	"odd_dead": { "files": ["odditron/dead_01"], "db": -6.0, "synth": "click" },
	"organ_dead": { "files": ["odditron/organ_dead_01"], "db": -4.0, "synth": "wheeze" },
	"crank_turn": { "files": ["odditron/crank_ratchet_01"], "db": -8.0, "synth": "ratchet" },
	"organ_chord": { "files": ["odditron/organ_chord_01"], "db": 0.0, "synth": "wake", "jitter": 0.0, "falloff": 0.5 },
	# a key of the organ: one take on middle C, pitched to the note (Odditron.NOTES); no jitter, it's music
	"organ_note": { "files": ["odditron/organ_note_01"], "db": -3.0, "synth": "organ_note", "jitter": 0.0, "falloff": 0.3 },
	"odd_wake": { "files": ["odditron/wake_01"], "db": -1.0, "synth": "power", "jitter": 0.0 },
	# the lake's surge (LakeGlow): a deep hum, near the water only, rising and falling with the light
	"hand_bell": { "files": ["pickups/hand_bell_01"], "db": -4.0, "synth": "hand_bell", "jitter": 0.02, "falloff": 0.3 },   # the gaoler's (HandBell; stand-in)
	"lurker_splash": { "files": ["lake/splash_01"], "db": -4.0, "synth": "vines_fall", "pitch": 0.6 },   # a lake alien out of the water (stand-in)
	"lake_hum": { "files": ["lake/hum_01"], "db": -6.0, "synth": "drone", "jitter": 0.0, "pitch": 0.7 },
	"odd_hum": { "files": ["odditron/hum_loop_01"], "db": -8.0, "synth": "hum", "jitter": 0.0 },
	"odd_take": { "files": ["odditron/take_01"], "db": -2.0, "synth": "engulf" },
	"odd_work": { "files": ["odditron/work_01"], "db": -3.0, "synth": "whirr" },
	"armor_clang": { "files": ["arrow/impact_metal/hit_metal_01"], "db": 2.0 },
	"armor_pierce": { "files": ["arrow/impact_metal/hit_metal_01"], "db": -3.0, "pitch": 0.7 },
	"armor_fall": { "files": ["armor/fall_01"], "db": 0.0, "synth": "clatter" },
	# the lift (Lift): stand-ins till takes come
	"lift_fit": { "files": ["lift/fit_01"], "db": -2.0, "synth": "clatter", "pitch": 0.7 },
	"lift_clunk": { "files": ["lift/clunk_01"], "db": 0.0, "synth": "clatter", "pitch": 0.45, "jitter": 0.0 },
	"lift_chain": { "files": ["lift/chain_01"], "db": -9.0, "synth": "ratchet", "pitch": 0.55 },
	"door_dead": { "files": ["under/door_dead_01"], "db": -3.0, "synth": "wrong", "pitch": 0.6, "jitter": 0.0 },
	"door_strain": { "files": ["under/door_strain_01"], "db": -3.0, "synth": "wheeze", "pitch": 0.35, "jitter": 0.0 },   # powered, barred from within
	# the mill (Mill): stand-ins till takes come
	"sluice_open": { "files": ["mill/sluice_01"], "db": -2.0, "synth": "ratchet", "pitch": 0.35, "jitter": 0.0 },
	"stone_prise": { "files": ["mill/stone_01"], "db": -1.0, "synth": "clatter", "pitch": 0.5 },
	"log_break": { "files": ["mill/log_01"], "db": 0.0, "synth": "clatter", "pitch": 0.8 },
	"wheel_strain": { "files": ["mill/strain_01"], "db": -3.0, "synth": "wheeze", "pitch": 0.3 },
	"wheel_creak": { "files": ["mill/creak_01"], "db": -12.0, "synth": "ratchet", "pitch": 0.25 },
	"mill_run": { "files": ["mill/run_01"], "db": -14.0, "synth": "hum", "jitter": 0.0, "pitch": 0.6 },
	"power_on": { "files": ["mill/power_on_01"], "db": -2.0, "synth": "power", "jitter": 0.0 },
	# RIFT's beam (user's takes: "use all three laser_gun_shot sounds for rift"): in place of the bow's twang
	# and the arrow's flight
	"rift_shot": { "files": ["perks/rift_shot_01", "perks/rift_shot_02", "perks/rift_shot_03"], "db": -8.0 },
	# GRAVITON's wave going out (a stand-in, the gravity shockwave's synth, till there's a take)
	"graviton": { "files": ["perks/graviton_01"], "db": -4.0, "synth": "shockwave", "falloff": 0.5 },
	"acid_hiss": { "files": ["perks/acid_hiss_01"], "db": -2.0, "synth": "hiss" },
	"acid_melt": { "files": ["perks/acid_melt_01"], "db": 0.0, "synth": "melt" },
	"odd_ready": { "files": ["odditron/ready_01"], "db": -2.0, "synth": "settle", "jitter": 0.0 },
	# the gravity shockwave: Second Rising getting up, and Heaven's Wrath
	"second_rising": { "files": ["buffs/second_rising_01"], "db": 0.0, "synth": "shockwave", "falloff": 0.5 },
}
const MERGE_T := 0.06           # the same impact again this soon and this close is one sound (a volley's
const MERGE_R := 3.0            # three arrows landing together would flam, like an echo)
## Floors with no footstep or impact cue of their own (the old slice says "earth"; arrows into a tile
## floor hit stone).
const STEP_ALIAS := { "earth": "dry_grass", "grass": "lush_grass" }
const HIT_ALIAS := { "tile": "stone", "dry_grass": "earth", "lush_grass": "earth", "dirt": "earth", "mud": "earth" }
## Indoors a sound rings (Slice.space_at): the chapel's stone hall, a wood-floored room. Each has a
## blast twin: the high shelf, then the room.
const SPACES := {
	"hall": { "room_size": 0.75, "damping": 0.35, "wet": 0.28, "predelay": 40.0, "feedback": 0.2, "hipass": 0.1 },
	"room": { "room_size": 0.4, "damping": 0.7, "wet": 0.18, "predelay": 15.0, "feedback": 0.1, "hipass": 0.15 },
}
## The four-layer explosion, for the debug panel's 4-layer blast.
const LAYERED_BLASTS := { "blast": "blast_layers", "blast_ground": "blast_ground_layers" }
const POOL := 24
const PITCH_JITTER := 0.07      # each play a little higher or lower; a cue's "jitter" overrides (0: a note)
const BLAST_BUS := "Blast"      # cues with "bus": "Blast" play through a high shelf
const BLAST_SHELF_HZ := 4500.0  # some top end off the blasts (user: "take some high end off"); -9 dB from
const BLAST_SHELF_DB := -4.0    # 2.5 kHz was too much: muffled, far away
const BLAST_LOW_HZ := 180.0     # and the bottom up (user: "needs way more low end"; +6 was then a bit much,
const BLAST_LOW_DB := 3.0       # "more medium")
const BLAST_MID_DB := [0.0, 0.0, 2.0, 4.0, 0.0, 0.0]   # EQ6 bands 32, 100, 320, 1k, 3.2k, 10k Hz: the mids up
const SUB_BUS := "BlastSub"     # a low-passed boom under every blast (explosion_sub)
const SUB_HZ := 200.0
const FALLOFF_DB := 0.35       # quieter per metre from the hunter (0.6 buried the fight under his own
const FALLOFF_MAX := 14.0      # footsteps: a hit 12 m out came out 7 dB down)

var streams := {}              # cue -> [AudioStream]
var last_take := {}            # cue -> index played last
var players: Array[AudioStreamPlayer3D] = []
var next := 0
var focus := Vector3.ZERO      # the hunter: cues fade with distance from here
var played: Array = []         # cue names, newest last (tests read it; capped)
var _last_hit := {}            # impact cue -> [msec, where]
var layered_blasts := false    # play the four-layer explosion (LAYERED_BLASTS) instead
var space_at: Callable          # func(pos) -> "hall" | "room" | "" (Slice.space_at); invalid: all outdoors


func _init() -> void:
	if AudioServer.get_bus_effect_count(0) == 0:
		# the master catches the loud moments (a blast among hits) instead of clipping
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = -0.5
		AudioServer.add_bus_effect(0, lim)
	for space: String in SPACES:
		var r: Dictionary = SPACES[space]
		var rv := AudioEffectReverb.new()
		rv.room_size = r.room_size
		rv.damping = r.damping
		rv.wet = r.wet
		rv.dry = 1.0
		rv.predelay_msec = r.predelay
		rv.predelay_feedback = r.feedback
		rv.hipass = r.hipass
		_bus(space.capitalize(), "Master", [rv])
	# blasts: their own filtering, then (indoors) the room they're in
	for base: String in [BLAST_BUS, SUB_BUS]:
		_bus(base, "Master", _blast_fx(base))
		for space: String in SPACES:
			_bus(base + space.capitalize(), space.capitalize(), _blast_fx(base))
	for cue: String in CUES:
		var list: Array = []
		for f: String in CUES[cue].files:
			# MP3 or WAV; a take that isn't there yet is skipped (the cue stays silent without any)
			for ext: String in [".mp3", ".wav"]:
				if ResourceLoader.exists(DIR + f + ext):
					var s: AudioStream = load(DIR + f + ext)
					if s:
						list.append(s)
					break
		streams[cue] = list
	for i in POOL:
		players.append(_player())


func _exit_tree() -> void:
	Tones.finish()


## Takes for `cue` made elsewhere (Tones' stand-ins), used while it has none of its own.
func add_takes(cue: String, list: Array) -> void:
	if (streams.get(cue, []) as Array).is_empty():
		streams[cue] = list


## A bus sending to `send` through `effects`, unless it's there already (every Sfx shares them).
static func _bus(name_: String, send: String, effects: Array) -> void:
	if AudioServer.get_bus_index(name_) >= 0:
		return
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, name_)
	AudioServer.set_bus_send(i, send)
	for e: AudioEffect in effects:
		AudioServer.add_bus_effect(i, e)


## The blast bus: some top end off (user: "take some high end off"), the bottom and the mids up (user: more
## low end, then "a bit less low end ... and more medium"). The sub bus: only the rumble of what goes
## through it.
static func _blast_fx(base: String) -> Array:
	if base == SUB_BUS:
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = SUB_HZ
		lp.db = AudioEffectFilter.FILTER_24DB
		return [lp]
	var hi := AudioEffectHighShelfFilter.new()
	hi.cutoff_hz = BLAST_SHELF_HZ
	hi.gain = db_to_linear(BLAST_SHELF_DB)
	var lo := AudioEffectLowShelfFilter.new()
	lo.cutoff_hz = BLAST_LOW_HZ
	lo.gain = db_to_linear(BLAST_LOW_DB)
	var eq := AudioEffectEQ6.new()
	for band in BLAST_MID_DB.size():
		eq.set_band_gain_db(band, float(BLAST_MID_DB[band]))
	return [hi, lo, eq]


func _player() -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	p.panning_strength = 0.6
	add_child(p)
	return p


## Plays a cue at a point. Returns the player (or null when the cue has no takes).
func play(cue: String, at: Vector3, db := 0.0, parent: Node3D = null) -> AudioStreamPlayer3D:
	if layered_blasts and LAYERED_BLASTS.has(cue):
		cue = LAYERED_BLASTS[cue]
	var list: Array = streams.get(cue, [])
	played.append(cue)
	if played.size() > 64:
		played.remove_at(0)
	if list.is_empty():
		return null
	var i := randi() % list.size()
	if list.size() > 1 and i == last_take.get(cue, -1):
		i = (i + 1) % list.size()
	last_take[cue] = i
	var c: Dictionary = CUES[cue]
	if c.has("with"):  # layered cue: its partners play alongside, at the same spot
		for w: Variant in (c.with if c.with is Array else [c.with]):
			play(String(w), at, db, parent)
	var p: AudioStreamPlayer3D
	if parent:
		# rides along with something that moves (an arrow in flight) and goes when it does
		p = AudioStreamPlayer3D.new()
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		p.panning_strength = 0.6
		parent.add_child(p)
		p.finished.connect(p.queue_free)
	else:
		p = players[next]
		next = (next + 1) % players.size()
		p.global_position = at
	var bus := String(c.get("bus", "Master"))
	var space: String = space_at.call(at) if space_at.is_valid() else ""
	if space != "":
		bus = space.capitalize() if bus == "Master" else bus + space.capitalize()
	p.bus = bus
	p.stream = list[i]
	var jitter := float(c.get("jitter", PITCH_JITTER))
	p.pitch_scale = float(c.get("pitch", 1.0)) * randf_range(1.0 - jitter, 1.0 + jitter)
	p.volume_db = float(c.get("db", 0.0)) + db - minf(FALLOFF_MAX, focus.distance_to(at) * FALLOFF_DB * float(c.get("falloff", 1.0)))
	p.play()
	return p


## Bow release: the string, then the arrow's whoosh riding the arrow (Arrows.fire's returned entry). A
## perked arrow sounds like any other: its element is heard only when a status takes (Effects; user,
## 2026-12-01: no element sounds in flight or on landing, "just on effect when they happen").
func shoot(origin: Vector3, arrow: Dictionary = {}) -> void:
	if arrow.get("beam", false):
		play("rift_shot", origin)   # light: no twang, nothing whistling through the air
		return
	play("shoot", origin)
	var node: Node3D = arrow.get("node")
	play("flight", origin, 0.0, node if node and is_instance_valid(node) else null)


## Arrows.update() events -> impact cues, keyed on surface (flesh, wood, stone, metal, earth). An arrow
## that stops (`node` in the event) takes its flight sound down with it.
func arrow_events(events: Array) -> void:
	var now := Time.get_ticks_msec()
	for e: Dictionary in events:
		var node: Variant = e.get("node")
		if node is Node and is_instance_valid(node) and e.get("kind", "") in ["stick", "pinned"]:
			_hush_riders(node)
		var surf := String(e.get("surface", "earth"))
		var cue := "hit_" + String(HIT_ALIAS.get(surf, surf))
		if not streams.has(cue):
			cue = "hit_earth"
		var at: Vector3 = e.get("point", focus)
		var last: Array = _last_hit.get(cue, [-100000, Vector3.INF])
		if now - int(last[0]) < MERGE_T * 1000.0 and at.distance_to(last[1]) < MERGE_R:
			continue
		_last_hit[cue] = [now, at]
		play(cue, at)


## Fade out and drop the sounds riding a node (an arrow's whoosh once it has landed).
func _hush_riders(node: Node) -> void:
	for c in node.get_children():
		if c is AudioStreamPlayer3D:
			var p := c as AudioStreamPlayer3D
			var tw := p.create_tween()
			tw.tween_property(p, "volume_db", p.volume_db - 30.0, 0.06)
			tw.tween_callback(p.queue_free)


## Where the hunter is: cues fade with distance from here. Call once a frame.
func listen(pos: Vector3) -> void:
	focus = pos


## One footfall at `pos`, on the floor under it (a little harder sprinting).
func step(pos: Vector3, sprinting: bool, floor_surface: Callable) -> void:
	var surf: String = floor_surface.call(pos) if floor_surface.is_valid() else "earth"
	surf = String(STEP_ALIAS.get(surf, surf))
	var cue := "step_" + surf if streams.has("step_" + surf) else "step_dry_grass"
	play(cue, pos, 2.0 if sprinting else 0.0)
