class_name DrownedLightLook
extends Node3D

const GLASS := Color(LanternLook.TIME_GLASS)
const PALETTE := "seaglass"
const NEAR_THE_HOOK := 14.0
const STREAM_UNTIL := 1.5
const STREAM_RATE := 60.0
const STREAM_LIFE := 0.8
const ENGULF_FROM := 1.3
const DRAWN_IN := 70
const DRAWN_FROM := Vector2(1.6, 3.8)
const DRAWN_LIFE := Vector2(0.28, 0.5)
const RETURNING := 80
const RETURN_FROM := Vector2(4.0, 10.0)
const RETURN_LIFE := Vector2(0.4, 0.55)
const TRAIL_LIFE := 0.16
const COLUMN_T := 0.8
const COLUMN_R := 0.8
const COLUMN_H := 11.0
const COLUMN_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec4 tint : source_color;
uniform float k = 0.0;
void fragment() {
	float rim = abs(dot(NORMAL, VIEW));
	float streaks = 0.75 + 0.25 * sin(UV.x * 62.8 + UV.y * 9.0 - TIME * 14.0) * sin(UV.x * 37.7 - UV.y * 5.0 + TIME * 9.0);
	ALBEDO = mix(tint.rgb, vec3(1.0), 0.5 * pow(rim, 6.0) * UV.y);
	ALPHA = k * rim * rim * streaks * pow(UV.y, 1.8);
}
"""
const HEART_UP := Vector3(0, 0.9, 0)
const HEART_REACH := 6.0
const HEART_RATE := 14.0
const HEART := { "coming": 1.4, "kindling": 3.2, "open": 1.1, "closing": 2.2 }
const FIELD := 0.4
const HUSH := 0.3
const GUTTER_THAW := 0.75
const HEAVE_REACH := 16.0
const EMBERS := 9.0
const FLUNG := 130
const FLUNG_FROM := Vector2(0.7, 1.1)
const FLUNG_SPEED := Vector2(3.0, 12.0)
const FLASH_UP := Vector3(0, 1.6, 0)
const SIGH := { "colors": PALETTE, "speed": 2.4, "up": 0.6, "size": [0.03, 0.07], "life": [0.4, 0.9], "grav": 2.2, "drag": 2.6 }
const SIGH_PUFFS := 26
const SOUNDS := {
	"coming": { "cell_pulse": 6.0 }, "kindling": { "buff_engulf": 0.0, "lantern_lamp_catch": 0.0 }, "open": { "second_rising": 0.0, "shrine_wake": -5.0 },
	"closing": { "lantern_lamps_out": 5.0 }, "gathering": { "lantern_die": 0.0 }, "refused": { "lantern_die": -5.0 }, "ready": { "lantern_lamp_catch": -4.0 },
}

class Mote:
	var from: Vector3
	var t: float
	var life: float
	var turn: float
	var lift: float
	var size: float

	func at(to: Vector3) -> Vector3:
		var k := clampf(t / life, 0.0, 1.0)
		var out := (from - to) * (1.0 - k * k)
		return to + out.rotated(Vector3.UP, turn * k) + Vector3(0, lift * 4.0 * k * (1.0 - k), 0)


var light: DrownedLight
var fx: Fx
var sfx: Sfx
var ground: GravityWave
var heart: OmniLight3D
var column: MeshInstance3D
var hook := Vector3.INF
var _motes: Array[Mote] = []
var _column_t := COLUMN_T
var _t := 0.0
var _owed := 0.0


func setup(light_: DrownedLight, fx_: Fx, sfx_: Sfx, ground_: GravityWave) -> DrownedLightLook:
	name = "DrownedLightLook"
	light = light_
	fx = fx_
	sfx = sfx_
	ground = ground_
	heart = Lamp.omni(Vector3.ZERO, GLASS, 0.0, HEART_REACH, LanternLook.LIGHT_DECAY)
	heart.visible = false
	add_child(heart)
	_build_column()
	return self


func _build_column() -> void:
	var tube := CylinderMesh.new()
	tube.top_radius = COLUMN_R
	tube.bottom_radius = COLUMN_R
	tube.height = COLUMN_H
	tube.radial_segments = 20
	tube.cap_top = false
	tube.cap_bottom = false
	var sh := Shader.new()
	sh.code = COLUMN_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("tint", GLASS)
	column = MeshInstance3D.new()
	column.mesh = tube
	column.material_override = mat
	column.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	column.visible = false
	add_child(column)


func heard(e: Dictionary, chest: Vector3) -> void:
	var kind := String(e.kind)
	var sounds: Dictionary = SOUNDS.get(kind, {})
	for cue: String in sounds:
		sfx.play(cue, chest, float(sounds[cue]))
	match kind:
		"ready":
			if e.from == "coming":
				fx.flash(chest + FLASH_UP, GLASS, 3.0, 0.9, 9.0)
				_fling(chest, FLUNG / 3, 0.35)
				_column_t = 0.0
			else:
				fx.burst(chest, SIGH_PUFFS, SIGH)
		"kindling":
			_draw_in(chest, DRAWN_IN, DRAWN_FROM, DRAWN_LIFE, float(DrownedLight.LASTS.kindling))
		"open":
			fx.flash(chest + FLASH_UP, GLASS, 5.0, 0.7, 14.0)
			_fling(chest, FLUNG, 1.0)
			ground.heave(Vector3(chest.x, 0, chest.z), HEAVE_REACH)
			_column_t = 0.0
		"closing":
			_draw_in(chest, RETURNING, RETURN_FROM, RETURN_LIFE, float(DrownedLight.LASTS.closing))
		"gathering":
			fx.flash(chest + FLASH_UP, GLASS, 2.0, 0.4, 7.0)
			fx.burst(chest, SIGH_PUFFS, SIGH)
		"refused":
			fx.flash(chest + FLASH_UP, GLASS, 1.6, 0.4, 5.0)
			_fling(chest, FLUNG / 3, 0.25)


func _fling(chest: Vector3, count: int, force: float) -> void:
	var cols := fx.palette(PALETTE)
	for i in count:
		var a := randf() * TAU
		var out := Vector3(cos(a), randf_range(-0.35, 0.6), sin(a))
		fx.spawn(chest + out * randf_range(FLUNG_FROM.x, FLUNG_FROM.y), (out * randf_range(FLUNG_SPEED.x, FLUNG_SPEED.y) + Vector3.UP * 1.5) * force,
			randf_range(0.04, 0.11), randf_range(0.5, 1.3), cols[randi() % cols.size()], 4.0 * force, 1.9)


func _draw_in(chest: Vector3, count: int, from: Vector2, life: Vector2, all_home_by: float) -> void:
	for i in count:
		var lasts := randf_range(life.x, life.y)
		var a := randf() * TAU
		var r := randf_range(from.x, from.y)
		_send(Vector3(chest.x + cos(a) * r, randf_range(0.1, 2.4), chest.z + sin(a) * r), lasts, randf_range(1.2, 2.6), 0.0,
			-randf_range(0.0, all_home_by - lasts))


func _send(from: Vector3, lasts: float, turn: float, lift: float, start := 0.0) -> void:
	var m := Mote.new()
	m.from = from
	m.t = start
	m.life = lasts
	m.turn = turn
	m.lift = lift
	m.size = randf_range(0.05, 0.1)
	_motes.append(m)


func update(dt: float, chest: Vector3) -> void:
	_t += dt
	if light.state == "coming":
		_stream(dt, chest)
	elif light.state == "open":
		_smoulder(dt, chest)
	_motes_frame(dt, chest)
	_heart_frame(dt, chest)
	_column_frame(dt, chest)


func _stream(dt: float, chest: Vector3) -> void:
	if light.t - dt < ENGULF_FROM and light.t >= ENGULF_FROM:
		sfx.play("buff_engulf", chest)
	if light.t > STREAM_UNTIL:
		return
	var from_hook := hook.distance_to(chest) < NEAR_THE_HOOK
	for i in _due(dt, STREAM_RATE):
		var a := randf() * TAU
		var from := hook + Vector3(randf_range(-0.06, 0.06), randf_range(-0.06, 0.06), randf_range(-0.06, 0.06)) if from_hook \
			else chest + Vector3(cos(a) * 3.0, randf_range(-1.0, 1.0), sin(a) * 3.0)
		_send(from, STREAM_LIFE * randf_range(0.75, 1.1), randf_range(-0.7, 0.7), randf_range(-0.1, 0.5))


func _smoulder(dt: float, chest: Vector3) -> void:
	var cols := fx.palette(PALETTE)
	for i in _due(dt, EMBERS * (1.0 - 0.7 * light.ebb())):
		var a := randf() * TAU
		var off := Vector3(cos(a), 0, sin(a)) * randf_range(0.15, 0.4)
		fx.spawn(chest + off + Vector3(0, randf_range(-0.7, 0.2), 0), off * 0.4 + Vector3(0, randf_range(0.4, 1.0), 0), randf_range(0.025, 0.055),
			randf_range(0.7, 1.4), cols[randi() % cols.size()], -0.2, 0.8)


func _due(dt: float, rate: float) -> int:
	_owed += dt * rate
	var n := floori(_owed)
	_owed -= n
	return n


func _motes_frame(dt: float, chest: Vector3) -> void:
	var cols := fx.palette(PALETTE)
	var still: Array[Mote] = []
	for m: Mote in _motes:
		m.t += dt
		if m.t >= m.life:
			continue
		still.append(m)
		if m.t > 0.0:
			fx.spawn(m.at(chest), Vector3.ZERO, m.size, TRAIL_LIFE, cols[randi() % cols.size()])
	_motes = still


func _heart_frame(dt: float, chest: Vector3) -> void:
	var want := float(HEART.get(light.state, 0.0))
	match light.state:
		"coming", "kindling", "closing":
			want *= pow(light.through(), 2.0)
		"open":
			want *= 1.0 - 0.8 * light.ebb() * LanternLook.guttering(_t)
	heart.light_energy = lerpf(heart.light_energy, want, 1.0 - exp(-dt * HEART_RATE))
	heart.visible = heart.light_energy > 0.01
	heart.position = chest + HEART_UP


func _column_frame(dt: float, chest: Vector3) -> void:
	_column_t = minf(COLUMN_T, _column_t + dt)
	var k := _column_t / COLUMN_T
	column.visible = k < 1.0
	column.position = Vector3(chest.x, COLUMN_H / 2.0, chest.z)
	column.scale = Vector3(0.35 + 0.9 * sqrt(k), 1.0, 0.35 + 0.9 * sqrt(k))
	(column.material_override as ShaderMaterial).set_shader_parameter("k", 0.9 * pow(1.0 - k, 1.5))


func hush() -> float:
	match light.state:
		"kindling":
			return HUSH * smoothstep(0.0, 0.7, light.through())
		"open":
			return HUSH * (1.0 - smoothstep(0.0, 0.12, light.t))
	return 0.0


func thaw() -> float:
	return GUTTER_THAW * light.ebb() * LanternLook.guttering(_t * 1.6) if light.state == "open" else 0.0
