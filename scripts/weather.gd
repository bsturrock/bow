class_name Weather
extends Node3D
## Rain, as ambience for now (no gameplay effects yet): clear, drizzle, rain or storm, rolled at each
## wave (Game) or set from the debug panel, easing in over EASE s. Streaks fall round the view and stop at
## roofs; the scene dims and the fog thickens a little; a loop plays, muffled indoors; a storm adds wind
## (slanting the rain), lightning and thunder a moment after it. Any rain makes the paths mud
## (Slice.raining).

const STATES := {
	"clear": { "rain": 0.0, "dim": 0.0, "fog": 1.0, "wind": 0.0 },
	"drizzle": { "rain": 0.2, "dim": 0.1, "fog": 1.15, "wind": 0.0 },
	"rain": { "rain": 0.6, "dim": 0.22, "fog": 1.35, "wind": 0.08 },
	"storm": { "rain": 1.0, "dim": 0.38, "fog": 1.6, "wind": 0.3 },
}
const ORDER := ["clear", "drizzle", "rain", "storm"]
const ROLL := { "clear": 0.45, "drizzle": 0.22, "rain": 0.2, "storm": 0.13 }   # chances at each wave
const EASE := 6.0               # seconds to move between states
const DROPS := 14000            # streaks at full storm (amount_ratio scales them)
const FALL := 18.0              # m/s
const SPAN := 24.0              # half the square the rain falls over, round the view
const TOP := 10.0               # m above the ground it starts (higher, and more of what's seen over a room is
                                # rain falling outside it: the camera looks down at 30°)
const INDOOR_RAIN := 0.2        # inside, the rain shown thins to this (the streaks over a room are mostly
                                # outside it, between it and the camera)
const LOOPS := { "drizzle": "drizzle", "rain": "rain", "storm": "storm" }
const DIR := "res://assets/audio/weather/"
const BUS := "Rain"
# the takes came in at -55 (drizzle), -49.5 (rain), -21 (storm) dB RMS: these bring them to about -42,
# -36 and -30, under the footsteps and the fight
const LOOP_DB := { "drizzle": 13.0, "rain": 13.5, "storm": -9.0 }
const INDOOR_DB := -9.0         # inside, the rain is through the roof: quieter...
const INDOOR_HZ := 900.0        # ...and muffled
const THUNDER_DB := -3.0        # the takes are about -21 dB RMS
const FLASH_EVERY := Vector2(7.0, 18.0)   # seconds between a storm's lightning

var state := "clear"
var level := { "rain": 0.0, "dim": 0.0, "fog": 1.0, "wind": 0.0 }
var slice: Slice
var space_at: Callable          # func(pos) -> "" outdoors (Slice.space_at): the loop is muffled indoors
var rng := RandomNumberGenerator.new()
var drops: GPUParticles3D
var loops := {}                 # state -> AudioStreamPlayer
var thunder: Array = []         # AudioStream takes
var thunder_player: AudioStreamPlayer
var events: Array = []          # { kind: "flash" | "thunder" } (tests read them)
var _flash := 0.0               # 0..1, the lightning's light, decaying
var _next_flash := 0.0
var _thunder_in := -1.0
var _base := {}                 # the scene's own fog density, hemi colours, moon energy
var _indoors := 0.0


func _ready() -> void:
	name = "Weather"
	rng.randomize()
	_build_drops()
	_build_audio()


## Take the scene's own atmosphere as clear weather, and put roofs over the rain. Call once it's built.
func setup(slice_: Slice) -> void:
	slice = slice_
	var g: Dictionary = slice.meta.globals
	_base = { "fog": float(g.fog.density), "sky": Slice.lin(g.hemi.sky) * float(g.hemi.intensity),
		"ground": Slice.lin(g.hemi.ground) * float(g.hemi.intensity), "moon": slice.moon.light_energy if slice.moon else 1.0 }
	for id: String in slice.world.roofs:
		var r: Dictionary = slice.world.roofs[id]
		for rc: Array in r.rects:
			var box := GPUParticlesCollisionBox3D.new()
			var top := float(r.h) + 2.5   # walls, and the roof over them
			box.size = Vector3(float(rc[1]) - float(rc[0]) + 0.6, top, float(rc[3]) - float(rc[2]) + 0.6)
			box.position = Vector3((float(rc[0]) + float(rc[1])) / 2.0, top / 2.0, (float(rc[2]) + float(rc[3])) / 2.0)
			add_child(box)


## Change the weather (it eases over EASE s).
func set_state(s: String) -> void:
	if not STATES.has(s):
		return
	state = s
	if s == "storm" and _next_flash <= 0.0:
		_next_flash = rng.randf_range(2.0, 6.0)


## A new wave: the weather rolls (ROLL).
func roll() -> String:
	var r := rng.randf()
	for s: String in ORDER:
		r -= float(ROLL[s])
		if r < 0.0:
			set_state(s)
			return s
	set_state("clear")
	return "clear"


func raining() -> bool:
	return float(STATES[state].rain) > 0.0


func _build_drops() -> void:
	drops = GPUParticles3D.new()
	drops.amount = DROPS
	drops.amount_ratio = 0.0
	drops.lifetime = (TOP + 2.0) / FALL
	drops.preprocess = drops.lifetime
	drops.local_coords = false
	drops.visibility_aabb = AABB(Vector3(-SPAN - 4, -TOP - 4, -SPAN - 4), Vector3(2 * SPAN + 8, TOP + 8, 2 * SPAN + 8))
	drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drops.collision_base_size = 0.02
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(SPAN, 0.5, SPAN)
	pm.direction = Vector3(0, -1, 0)
	pm.spread = 0.0
	pm.initial_velocity_min = FALL * 0.9
	pm.initial_velocity_max = FALL * 1.1
	pm.gravity = Vector3.ZERO
	pm.particle_flag_align_y = true
	pm.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT
	drops.process_material = pm
	var streak := BoxMesh.new()
	streak.size = Vector3(0.018, 0.55, 0.018)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.72, 0.78, 0.88, 0.32)
	mat.disable_fog = true
	streak.material = mat
	drops.draw_pass_1 = streak
	add_child(drops)


func _build_audio() -> void:
	if AudioServer.get_bus_index(BUS) < 0:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, BUS)
		AudioServer.set_bus_send(i, "Master")
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = 20000.0
		AudioServer.add_bus_effect(i, lp)
	for s: String in LOOPS:
		var path := _audio(String(LOOPS[s]))
		if path == "":
			continue
		var st: AudioStream = load(path)
		if st is AudioStreamWAV:
			var w := st as AudioStreamWAV
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w.loop_begin = 0
			w.loop_end = w.data.size() / (2 * (2 if w.stereo else 1))
		elif st is AudioStreamMP3:
			(st as AudioStreamMP3).loop = true
		var p := AudioStreamPlayer.new()
		p.stream = st
		p.bus = BUS
		p.volume_db = -80.0
		add_child(p)
		loops[s] = p
	for n in range(1, 10):
		var path := _audio("thunder_%02d" % n)
		if path != "":
			thunder.append(load(path))
	thunder_player = AudioStreamPlayer.new()
	thunder_player.bus = BUS
	add_child(thunder_player)


static func _audio(base: String) -> String:
	for ext: String in [".wav", ".mp3"]:
		if ResourceLoader.exists(DIR + base + ext):
			return DIR + base + ext
	return ""


## Ease toward the state, follow the view, lightning, the loops. `focus`: the hunter (indoors or not);
## `view`: where the camera looks (the rain falls round it).
func update(dt: float, focus: Vector3, view: Vector3) -> void:
	var want: Dictionary = STATES[state]
	for k: String in level:
		level[k] = move_toward(float(level[k]), float(want[k]), dt / EASE * maxf(1.0, absf(float(want[k]) - float(STATES.clear[k]))))
	if slice:
		slice.raining = raining()
	var inside := 1.0 if space_at.is_valid() and String(space_at.call(focus)) != "" else 0.0
	_indoors = move_toward(_indoors, inside, dt * 2.0)
	# the rain
	drops.amount_ratio = float(level.rain) * lerpf(1.0, INDOOR_RAIN, _indoors)
	drops.emitting = float(level.rain) > 0.001
	drops.global_position = Vector3(view.x, TOP, view.z)
	var pm := drops.process_material as ParticleProcessMaterial
	pm.direction = Vector3(float(level.wind), -1.0, float(level.wind) * 0.4).normalized()
	# lightning: a storm flashes now and then, and the thunder follows (later the further off it is)
	if state == "storm":
		_next_flash -= dt
		if _next_flash <= 0.0:
			_next_flash = rng.randf_range(FLASH_EVERY.x, FLASH_EVERY.y)
			_flash = 1.0
			_thunder_in = rng.randf_range(0.3, 2.2)
			events.append({ "kind": "flash" })
	if _thunder_in >= 0.0:
		_thunder_in -= dt
		if _thunder_in < 0.0:
			_play_thunder()
	_flash = maxf(0.0, _flash - dt * 3.5)
	_apply_light()
	# the loops: each state's own, crossfading with the levels; indoors, quieter and muffled
	var bus := AudioServer.get_bus_index(BUS)
	(AudioServer.get_bus_effect(bus, 0) as AudioEffectLowPassFilter).cutoff_hz = lerpf(20000.0, INDOOR_HZ, _indoors)
	AudioServer.set_bus_volume_db(bus, INDOOR_DB * _indoors)
	for s: String in loops:
		var p: AudioStreamPlayer = loops[s]
		var w := _weight(s)
		if w > 0.001:
			if not p.playing:
				p.play(rng.randf() * maxf(0.1, p.stream.get_length() - 1.0))
			p.volume_db = float(LOOP_DB[s]) + linear_to_db(w)
		elif p.playing:
			p.stop()


## How much of state `s`'s loop is in the mix: the rain level between its neighbours.
func _weight(s: String) -> float:
	var r := float(level.rain)
	var at := float(STATES[s].rain)
	var i := ORDER.find(s)
	var lo := float(STATES[ORDER[i - 1]].rain) if i > 0 else 0.0
	var hi := float(STATES[ORDER[i + 1]].rain) if i + 1 < ORDER.size() else at + 1.0
	if r <= lo or r >= hi:
		return 0.0
	return (r - lo) / (at - lo) if r <= at else (hi - r) / (hi - at)


func _apply_light() -> void:
	if _base.is_empty():
		return
	var dim := float(level.dim)
	var flash := _flash * _flash
	var k := (1.0 - dim) + flash * 2.5
	RenderingServer.global_shader_parameter_set("bh_fog_density", float(_base.fog) * float(level.fog))
	RenderingServer.global_shader_parameter_set("bh_hemi_sky", (_base.sky as Vector3) * k)
	RenderingServer.global_shader_parameter_set("bh_hemi_ground", (_base.ground as Vector3) * k)
	if slice and slice.moon:
		slice.moon.light_energy = float(_base.moon) * ((1.0 - dim) + flash * 3.0)


func _play_thunder() -> void:
	events.append({ "kind": "thunder" })
	if thunder.is_empty():
		return
	thunder_player.stream = thunder[rng.randi() % thunder.size()]
	thunder_player.volume_db = THUNDER_DB + rng.randf_range(-4.0, 0.0)
	thunder_player.pitch_scale = rng.randf_range(0.9, 1.05)
	thunder_player.play()
