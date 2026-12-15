class_name Sfx
extends Node3D

const DIR := "res://assets/audio/sfx/"
const CUES := {
	"shoot": { "files": ["arrow/shoot/bow_shoot_05", "arrow/shoot/bow_shoot_06", "arrow/shoot/bow_shoot_07",
		"arrow/shoot/bow_shoot_08"], "db": -8.0 },
	"flight": { "files": ["arrow/fly/flight_01", "arrow/fly/flight_02", "arrow/fly/flight_03", "arrow/fly/flight_04"], "db": -19.0 },
	"hit_flesh": { "files": ["arrow/impact_zombie/hit_zombie_01"], "db": 2.0 },
	"splash_large": { "files": ["water/splash_large_01"], "db": -2.0 },
	"splash_small": { "files": ["water/splash_small_01", "water/splash_small_02"], "db": -6.0 },
	"hit_wood": { "files": ["arrow/impact_wood/wood_01"], "db": -4.0 },
	"hit_stone": { "files": ["arrow/impact_stone/hit_stone_01"], "db": -1.0 },
	"hit_metal": { "files": ["arrow/impact_metal/hit_metal_01"], "db": -2.0 },
	"hit_earth": { "files": ["arrow/impact_earth/hit_earth_01", "arrow/impact_earth/hit_earth_02",
		"arrow/impact_earth/hit_earth_03", "arrow/impact_earth/hit_earth_04"], "db": -4.0 },
	"machete_swing": { "files": ["melee/machete_swing_02"], "db": -6.0 },
	"machete_hit": { "files": ["melee/machete_hit_01", "melee/machete_hit_02"], "db": -2.0 },
	"knife_swing": { "files": ["melee/machete_swing_02"], "db": -9.0, "pitch": 1.45 },
	"knife_hit": { "files": ["melee/machete_hit_01", "melee/machete_hit_02"], "db": -5.0, "pitch": 1.35 },
	"splatter": { "files": ["gore/splatter_01", "gore/splatter_02"], "db": -2.0 },
	"head_burst": { "files": ["gore/head_burst_01", "gore/head_burst_02"], "db": 0.0 },
	"fuse": { "files": ["explosive/fuse_01", "explosive/fuse_02"], "db": 6.0 },
	"blast_layers": { "files": ["explosive/boom/boom_wet_01"], "db": -4.1, "bus": "Blast", "falloff": 0.5,
		"with": ["boom_fire", "boom_grenade", "boom_powder"] },
	"blast_ground_layers": { "files": ["explosive/boom/boom_grenade_01"], "db": -4.3, "bus": "Blast", "falloff": 0.5,
		"with": ["boom_fire", "boom_powder"] },
	"boom_fire": { "files": ["explosive/boom/boom_fire_01"], "db": -4.4, "bus": "Blast", "falloff": 0.5 },
	"boom_grenade": { "files": ["explosive/boom/boom_grenade_01"], "db": -4.3, "bus": "Blast", "falloff": 0.5 },
	"boom_powder": { "files": ["explosive/boom/boom_powder_01"], "db": -8.2, "bus": "Blast", "falloff": 0.5 },
	"blast": { "files": ["explosive/ground_01", "explosive/ground_02"], "db": 3.0, "bus": "Blast",
		"with": ["explosion", "explosion_sub", "blast_wet"], "falloff": 0.5 },
	"blast_wet": { "files": ["explosive/flesh_01", "explosive/flesh_02"], "db": -6.0, "bus": "Blast", "falloff": 0.5 },
	"explosion": { "files": ["explosive/cracker_01", "explosive/cracker_02", "explosive/cracker_03", "explosive/cracker_04"], "db": -3.0, "bus": "Blast",
		"pitch": 0.94, "falloff": 0.5 },
	"blast_ground": { "files": ["explosive/ground_01", "explosive/ground_02"], "db": 3.0, "bus": "Blast", "with": ["explosion", "explosion_sub"],
		"falloff": 0.5 },
	"explosion_sub": { "files": ["explosive/boom/boom_grenade_01"], "db": -2.0, "bus": "BlastSub", "falloff": 0.5 },
	"ignite": { "files": ["perks/ignite_01", "perks/ignite_02", "perks/ignite_03", "perks/ignite_04"], "db": -2.0 },
	"freeze": { "files": ["perks/freeze_01", "perks/freeze_02", "perks/freeze_03", "perks/freeze_04"], "db": 4.0 },
	"shatter": { "files": ["perks/shatter_01", "perks/shatter_02", "perks/shatter_03", "perks/shatter_04"], "db": 3.0 },
	"zap": { "files": ["perks/zap_01", "perks/zap_02", "perks/zap_03", "perks/zap_04"], "db": 1.0 },
	"zombie_groan": { "files": ["zombie/voice/groan_01", "zombie/voice/groan_02", "zombie/voice/groan_03", "zombie/voice/groan_04"], "db": -6.0 },
	"zombie_aggro": { "files": ["zombie/voice/aggro_01", "zombie/voice/aggro_02", "zombie/voice/aggro_03", "zombie/voice/aggro_04"], "db": -2.0 },
	"step_dry_grass": { "files": ["footsteps/dry_grass/dry_grass_01", "footsteps/dry_grass/dry_grass_02", "footsteps/dry_grass/dry_grass_03"], "db": -21.0 },
	"step_lush_grass": { "files": ["footsteps/lush_grass/lush_grass_01", "footsteps/lush_grass/lush_grass_02", "footsteps/lush_grass/lush_grass_03"], "db": -22.0 },
	"step_dirt": { "files": ["footsteps/dirt/dirt_01", "footsteps/dirt/dirt_02", "footsteps/dirt/dirt_03"], "db": -21.0 },
	"step_mud": { "files": ["footsteps/mud/mud_01", "footsteps/mud/mud_02", "footsteps/mud/mud_03"], "db": -20.0 },
	"step_stone": { "files": ["footsteps/stone/stone_01", "footsteps/stone/stone_02", "footsteps/stone/stone_03"], "db": -20.0 },
	"step_tile": { "files": ["footsteps/tile/tile_01", "footsteps/tile/tile_02", "footsteps/tile/tile_03"], "db": -20.0 },
	"step_wood": { "files": ["footsteps/wood/wood_01", "footsteps/wood/wood_02", "footsteps/wood/wood_03"], "db": -20.0 },
	"step_wet_stone": { "files": ["footsteps/wet_stone/wet_stone_01", "footsteps/wet_stone/wet_stone_02", "footsteps/wet_stone/wet_stone_03"], "db": -20.0 },
	"step_puddle": { "files": ["footsteps/puddle/puddle_01", "footsteps/puddle/puddle_02", "footsteps/puddle/puddle_03"], "db": -18.0 },
	"door_try_locked": { "files": ["doors/try_locked_01"], "db": 0.0 },
	"lock_break": { "files": ["arrow/impact_metal/hit_metal_01", "arrow/impact_metal/hit_metal_03"], "db": 2.0, "pitch": 0.75 },
	"key_pickup": { "files": ["pickups/key_01"], "db": -2.0 },
	"keys_jangle": { "files": ["gaoler/keys_jangle_01", "gaoler/keys_jangle_02", "gaoler/keys_jangle_03"], "db": -8.0, "synth": "keys", "takes": 4 },
	"key_unlock": { "files": ["doors/key_unlock_01"], "db": 0.0 },
	"door_open": { "files": ["doors/open_01"], "db": -1.0 },
	"upgrade": { "files": ["workbench/upgrade_01"], "db": 0.0, "with": "upgrade_chime" },
	"upgrade_chime": { "files": ["workbench/upgrade_chime_01"], "db": -3.0, "jitter": 0.0 },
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
	"odd_dead": { "files": ["odditron/dead_01"], "db": -6.0, "synth": "click" },
	"organ_dead": { "files": ["odditron/organ_dead_01"], "db": -4.0, "synth": "wheeze" },
	"crank_turn": { "files": ["odditron/crank_ratchet_01"], "db": -8.0, "synth": "ratchet" },
	"organ_chord": { "files": ["odditron/organ_chord_01"], "db": 0.0, "synth": "wake", "jitter": 0.0, "falloff": 0.5 },
	"organ_note": { "files": ["odditron/organ_note_01"], "db": -3.0, "synth": "organ_note", "jitter": 0.0, "falloff": 0.3 },
	"odd_wake": { "files": ["odditron/wake_01"], "db": -1.0, "synth": "power", "jitter": 0.0 },
	"hand_bell": { "files": ["pickups/hand_bell_01"], "db": -4.0, "synth": "hand_bell", "jitter": 0.02, "falloff": 0.3 },
	"lake_hum": { "files": ["lake/hum_01"], "db": -6.0, "synth": "drone", "jitter": 0.0, "pitch": 0.7 },
	"odd_hum": { "files": ["odditron/hum_loop_01"], "db": -8.0, "synth": "hum", "jitter": 0.0 },
	"odd_take": { "files": ["odditron/take_01"], "db": -2.0, "synth": "engulf" },
	"odd_work": { "files": ["odditron/work_01"], "db": -3.0, "synth": "whirr" },
	"armor_clang": { "files": ["arrow/impact_metal/hit_metal_01"], "db": 2.0 },
	"armor_pierce": { "files": ["arrow/impact_metal/hit_metal_01"], "db": -3.0, "pitch": 0.7 },
	"armor_fall": { "files": ["arrow/impact_metal/hit_metal_01", "arrow/impact_metal/hit_metal_02", "arrow/impact_metal/hit_metal_03", "arrow/impact_metal/hit_metal_04"], "db": -2.0, "pitch": 0.6 },
	"lift_fit": { "files": ["lift/fit_01"], "db": -2.0, "synth": "clatter", "pitch": 0.7 },
	"lift_clunk": { "files": ["lift/clunk_01"], "db": 0.0, "synth": "clatter", "pitch": 0.45, "jitter": 0.0 },
	"lift_chain": { "files": ["lift/chain_01"], "db": -9.0, "synth": "ratchet", "pitch": 0.55 },
	"door_dead": { "files": ["under/door_dead_01"], "db": -3.0, "synth": "wrong", "pitch": 0.6, "jitter": 0.0 },
	"door_strain": { "files": ["under/door_strain_01"], "db": -3.0, "synth": "wheeze", "pitch": 0.35, "jitter": 0.0 },
	"sluice_open": { "files": ["mill/sluice_01"], "db": -2.0, "synth": "ratchet", "pitch": 0.35, "jitter": 0.0 },
	"stone_prise": { "files": ["mill/stone_01"], "db": -1.0, "synth": "clatter", "pitch": 0.5 },
	"log_break": { "files": ["mill/log_01"], "db": 0.0, "synth": "clatter", "pitch": 0.8 },
	"wheel_strain": { "files": ["mill/strain_01"], "db": -3.0, "synth": "wheeze", "pitch": 0.3 },
	"wheel_creak": { "files": ["mill/creak_01"], "db": -12.0, "synth": "ratchet", "pitch": 0.25 },
	"mill_run": { "files": ["mill/run_01"], "db": -14.0, "synth": "hum", "jitter": 0.0, "pitch": 0.6 },
	"power_on": { "files": ["mill/power_on_01"], "db": -2.0, "synth": "power", "jitter": 0.0 },
	"overload_shot": { "files": ["perks/overload_01", "perks/overload_02", "perks/overload_03"], "db": -4.0 },
	"rift_shot": { "files": ["perks/rift_shot_01", "perks/rift_shot_02", "perks/rift_shot_03"], "db": -8.0 },
	"graviton": { "files": ["perks/graviton_01"], "db": -4.0, "synth": "shockwave", "falloff": 0.5 },
	"acid_hiss": { "files": ["perks/acid_hiss_01"], "db": -2.0, "synth": "hiss" },
	"acid_melt": { "files": ["perks/acid_melt_01"], "db": 0.0, "synth": "melt" },
	"odd_ready": { "files": ["odditron/ready_01"], "db": -2.0, "synth": "settle", "jitter": 0.0 },
	"second_rising": { "files": ["buffs/second_rising_01"], "db": 0.0, "synth": "shockwave", "falloff": 0.5 },
	"lantern_lift": { "files": ["lantern/lift_01", "lantern/lift_02", "lantern/lift_03"], "db": -2.0, "synth": "clatter" },
	"lantern_dip": { "files": ["lantern/dip_01", "lantern/dip_02", "lantern/dip_03"], "db": 0.0, "synth": "hiss" },
	"lantern_die": { "files": ["lantern/die_01", "lantern/die_02", "lantern/die_03"], "db": -6.0, "synth": "candle" },
	"lantern_hum": { "files": ["lantern/hum_loop_01"], "db": -8.0, "synth": "hum", "jitter": 0.0 },
	"lantern_rope_creak": { "files": ["lantern/rope_creak_01", "lantern/rope_creak_02", "lantern/rope_creak_03"], "db": -3.0, "synth": "ratchet" },
	"lantern_lamp_catch": { "files": ["lantern/lamp_catch_01", "lantern/lamp_catch_02", "lantern/lamp_catch_03"], "db": -2.0, "synth": "candle" },
	"lantern_lamps_out": { "files": ["lantern/lamps_out_01", "lantern/lamps_out_02", "lantern/lamps_out_03"], "db": -9.0, "synth": "hiss" },
	"lantern_chest_lift": { "files": ["lantern/chest_lift_01", "lantern/chest_lift_02"], "db": -2.0, "synth": "clatter" },
	"lantern_chest_set": { "files": ["lantern/chest_set_01", "lantern/chest_set_02", "lantern/chest_set_03"], "db": -2.0, "synth": "clatter" },
	"lantern_rope_drop": { "files": ["lantern/rope_drop_01", "lantern/rope_drop_02", "lantern/rope_drop_03"], "db": 3.0, "synth": "vines_fall" },
	"lantern_hang": { "files": ["lantern/hang_01", "lantern/hang_02", "lantern/hang_03"], "db": 1.0, "synth": "keys" },
	"lantern_feast_crowd": { "files": ["lantern/feast_crowd_loop_01"], "db": -10.0, "synth": "drone", "jitter": 0.0 },
	"lantern_ladder": { "files": ["lantern/ladder_01", "lantern/ladder_02", "lantern/ladder_03"], "db": -4.0, "synth": "ratchet" },
	"lantern_fire_out": { "files": ["lantern/fire_out_01", "lantern/fire_out_02"], "db": -8.0, "synth": "wheeze" },
}
const MERGE_T := 0.06
const MERGE_R := 3.0
const STEP_ALIAS := { "earth": "dry_grass", "grass": "lush_grass" }
const HIT_ALIAS := { "tile": "stone", "wet_stone": "stone", "dry_grass": "earth", "lush_grass": "earth", "dirt": "earth", "mud": "earth" }
const HIT_CUE := { "water": "splash_small", "puddle": "splash_small" }
const WADE := { "water": ["splash_small", -13.0] }
const SPACES := {
	"hall": { "room_size": 0.75, "damping": 0.35, "wet": 0.28, "predelay": 40.0, "feedback": 0.2, "hipass": 0.1 },
	"room": { "room_size": 0.4, "damping": 0.7, "wet": 0.18, "predelay": 15.0, "feedback": 0.1, "hipass": 0.15 },
}
const LAYERED_BLASTS := { "blast": "blast_layers", "blast_ground": "blast_ground_layers" }
const POOL := 24
const PITCH_JITTER := 0.07
const BLAST_BUS := "Blast"
const BLAST_SHELF_HZ := 4500.0
const BLAST_SHELF_DB := -4.0
const BLAST_LOW_HZ := 180.0
const BLAST_LOW_DB := 3.0
const BLAST_MID_DB := [0.0, 0.0, 2.0, 4.0, 0.0, 0.0]
const SUB_BUS := "BlastSub"
const SUB_HZ := 200.0
const FALLOFF_DB := 0.35
const FALLOFF_MAX := 14.0

var streams := {}
var last_take := {}
var players: Array[AudioStreamPlayer3D] = []
var next := 0
var focus := Vector3.ZERO
var played: Array = []
var _last_hit := {}
var layered_blasts := false
var space_at: Callable


func _init() -> void:
	if AudioServer.get_bus_effect_count(0) == 0:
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
	for base: String in [BLAST_BUS, SUB_BUS]:
		_bus(base, "Master", _blast_fx(base))
		for space: String in SPACES:
			_bus(base + space.capitalize(), space.capitalize(), _blast_fx(base))
	for cue: String in CUES:
		var list: Array = []
		for f: String in CUES[cue].files:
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


func add_takes(cue: String, list: Array) -> void:
	if (streams.get(cue, []) as Array).is_empty():
		streams[cue] = list


static func _bus(name_: String, send: String, effects: Array) -> void:
	if AudioServer.get_bus_index(name_) >= 0:
		return
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, name_)
	AudioServer.set_bus_send(i, send)
	for e: AudioEffect in effects:
		AudioServer.add_bus_effect(i, e)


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
	if c.has("with"):
		for w: Variant in (c.with if c.with is Array else [c.with]):
			play(String(w), at, db, parent)
	var p: AudioStreamPlayer3D
	if parent:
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


func shoot(origin: Vector3, arrow: Dictionary = {}) -> void:
	if arrow.get("beam", false):
		play("rift_shot", origin)
		return
	play("shoot", origin)
	var node: Node3D = arrow.get("node")
	play("flight", origin, 0.0, node if node and is_instance_valid(node) else null)


func arrow_events(events: Array) -> void:
	var now := Time.get_ticks_msec()
	for e: Dictionary in events:
		var node: Variant = e.get("node")
		if node is Node and is_instance_valid(node) and e.get("kind", "") in ["stick", "pinned"]:
			_hush_riders(node)
		var surf := String(e.get("surface", "earth"))
		var cue := String(HIT_CUE.get(surf, "hit_" + String(HIT_ALIAS.get(surf, surf))))
		if not streams.has(cue):
			cue = "hit_earth"
		var at: Vector3 = e.get("point", focus)
		var last: Array = _last_hit.get(cue, [-100000, Vector3.INF])
		if now - int(last[0]) < MERGE_T * 1000.0 and at.distance_to(last[1]) < MERGE_R:
			continue
		_last_hit[cue] = [now, at]
		play(cue, at)


func _hush_riders(node: Node) -> void:
	for c in node.get_children():
		if c is AudioStreamPlayer3D:
			var p := c as AudioStreamPlayer3D
			var tw := p.create_tween()
			tw.tween_property(p, "volume_db", p.volume_db - 30.0, 0.06)
			tw.tween_callback(p.queue_free)


func listen(pos: Vector3) -> void:
	focus = pos


func step(pos: Vector3, sprinting: bool, floor_surface: Callable) -> void:
	var surf: String = floor_surface.call(pos) if floor_surface.is_valid() else "earth"
	surf = String(STEP_ALIAS.get(surf, surf))
	var loud := 2.0 if sprinting else 0.0
	if WADE.has(surf):
		play(String(WADE[surf][0]), pos, loud + float(WADE[surf][1]))
		return
	var cue := "step_" + surf if streams.has("step_" + surf) else "step_dry_grass"
	play(cue, pos, loud)
