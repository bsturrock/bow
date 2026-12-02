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
		"arrow/shoot/bow_shoot_08"], "db": -12.0 },
	"flight": { "files": ["arrow/fly/arrow_whoosh_01", "arrow/fly/arrow_whoosh_02", "arrow/fly/arrow_whoosh_03", "arrow/fly/arrow_whoosh_04"], "db": -20.0 },
	"hit_flesh": { "files": ["arrow/impact_zombie/hit_zombie_01"], "db": 2.0 },
	"hit_wood": { "files": ["arrow/impact_wood/hit_wood_01"], "db": 0.0 },
	"hit_stone": { "files": ["arrow/impact_stone/hit_stone_01"], "db": -1.0 },
	"hit_metal": { "files": ["arrow/impact_metal/hit_metal_01"], "db": -2.0 },
	# no ground-impact take yet: the wood thunk, pitched down and softer
	"hit_earth": { "files": ["arrow/impact_wood/hit_wood_01"], "db": -6.0, "pitch": 0.72 },
	"machete_swing": { "files": ["melee/machete_swing_02"], "db": -6.0 },
	"machete_hit": { "files": ["melee/machete_hit_01", "melee/machete_hit_02"], "db": -2.0 },
	# limbs off, decapitations: the generic wet splatter; heads bursting get their own
	"splatter": { "files": ["gore/splatter_01", "gore/splatter_02"], "db": -2.0 },
	"head_burst": { "files": ["gore/head_burst_01", "gore/head_burst_02"], "db": 0.0 },
	# explosive arrows: the fuse once it lodges; a body bursting from inside, or a charge in the ground/wall
	"fuse": { "files": ["explosive/fuse_01", "explosive/fuse_02"], "db": 6.0 },
	"blast": { "files": ["explosive/blast_flesh_01", "explosive/blast_flesh_02"], "db": -4.0, "with": "explosion" },
	# the firecracker layer under every blast: down and a little lower in pitch, so it cracks less and
	# pops less (user, 2026-12-01: "too poppy")
	"explosion": { "files": ["explosive/cracker_01", "explosive/cracker_02", "explosive/cracker_03", "explosive/cracker_04"], "db": -3.0,
		"pitch": 0.88 },
	"blast_ground": { "files": ["explosive/blast_ground_01", "explosive/blast_ground_02"], "db": 0.0, "with": "explosion" },
	# bow perks (Effects; ElevenLabs takes tidied by tools/sfx/tidy_takes.gd): catching fire, freezing
	# solid, a frozen body breaking, lightning. Levels against hit_flesh (RMS about -22 dB): fire is dense
	# (-18), the zap -23, the shatter -30, the frost sparse crackles (-36) with full peaks, so no boost
	"ignite": { "files": ["perks/ignite_01", "perks/ignite_02", "perks/ignite_03", "perks/ignite_04"], "db": -2.0 },
	"freeze": { "files": ["perks/freeze_01", "perks/freeze_02", "perks/freeze_03", "perks/freeze_04"], "db": 4.0 },
	"shatter": { "files": ["perks/shatter_01", "perks/shatter_02", "perks/shatter_03", "perks/shatter_04"], "db": 3.0 },
	"zap": { "files": ["perks/zap_01", "perks/zap_02", "perks/zap_03", "perks/zap_04"], "db": 5.0 },
	# the slice's floor is "earth" or "stone"; earth mixes the grass and dirt takes
	"step_earth": { "files": ["footsteps/grass/step_grass_01", "footsteps/grass/step_grass_02",
		"footsteps/grass/step_grass_03", "footsteps/grass/step_grass_04", "footsteps/dirt/step_dirt_01",
		"footsteps/dirt/step_dirt_02", "footsteps/dirt/step_dirt_03"], "db": -15.0 },
	"step_stone": { "files": ["footsteps/stone/step_stone_01", "footsteps/stone/step_stone_02",
		"footsteps/stone/step_stone_03", "footsteps/stone/step_stone_04"], "db": -16.0 },
}
## A perked arrow's impact: the element's cue under the hit, and how much quieter than on its own.
const LAYERS := { "burn": ["ignite", 0.0], "chill": ["freeze", 0.0], "shock": ["zap", 0.0] }
const POOL := 24
const FALLOFF_DB := 0.35       # quieter per metre from the hunter (0.6 buried the fight under his own
const FALLOFF_MAX := 14.0      # footsteps: a hit 12 m out came out 7 dB down)

var streams := {}              # cue -> [AudioStream]
var last_take := {}            # cue -> index played last
var players: Array[AudioStreamPlayer3D] = []
var next := 0
var focus := Vector3.ZERO      # the hunter: cues fade with distance from here
var played: Array = []         # cue names, newest last (tests read it; capped)


func _init() -> void:
	if AudioServer.get_bus_effect_count(0) == 0:
		# the master catches the loud moments (a blast among hits) instead of clipping
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = -0.5
		AudioServer.add_bus_effect(0, lim)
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


func _player() -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	p.panning_strength = 0.6
	add_child(p)
	return p


## Plays a cue at a point. Returns the player (or null when the cue has no takes).
func play(cue: String, at: Vector3, db := 0.0, parent: Node3D = null) -> AudioStreamPlayer3D:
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
	if c.has("with"):  # layered cue: plays alongside, at the same spot
		play(String(c.with), at, db, parent)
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
	p.stream = list[i]
	p.pitch_scale = float(c.get("pitch", 1.0)) * randf_range(0.93, 1.07)
	p.volume_db = float(c.get("db", 0.0)) + db - minf(FALLOFF_MAX, focus.distance_to(at) * FALLOFF_DB)
	p.play()
	return p


## Bow release: the string, then the arrow's whoosh riding the arrow (Arrows.fire's returned entry).
func shoot(origin: Vector3, arrow: Dictionary = {}) -> void:
	play("shoot", origin)
	var node: Node3D = arrow.get("node")
	if node and is_instance_valid(node):
		play("flight", origin, 0.0, node)
	else:
		play("flight", origin)


## Arrows.update() events -> impact cues, keyed on surface (flesh, wood, stone, metal, earth), with a
## perked arrow's element over the hit where it takes (`layers`: burn, chill, shock).
func arrow_events(events: Array) -> void:
	for e: Dictionary in events:
		var cue := "hit_" + String(e.get("surface", "earth"))
		if not streams.has(cue):
			cue = "hit_earth"
		var at: Vector3 = e.get("point", focus)
		play(cue, at)
		for l: String in e.get("layers", []):
			play(String(LAYERS[l][0]), at, float(LAYERS[l][1]))


## Where the hunter is: cues fade with distance from here. Call once a frame.
func listen(pos: Vector3) -> void:
	focus = pos


## One footfall at `pos`, on the floor under it (a little harder sprinting).
func step(pos: Vector3, sprinting: bool, floor_surface: Callable) -> void:
	var surf: String = floor_surface.call(pos) if floor_surface.is_valid() else "earth"
	var cue := "step_" + surf if streams.has("step_" + surf) else "step_earth"
	play(cue, pos, 2.0 if sprinting else 0.0)
