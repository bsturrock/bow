class_name Firelight
extends Node3D

const SHADOWS := 3
const NEAR := 26.0
const FADE := 3.0
const SHADOW := 0.85
const SOFT := 0.06
const RAIN_DIM := 0.62
const LOWEST := 0.33
const LOWEST_EASE := 0.04
const SPARKS_DROWNED := 0.75
const BREEZE := Vector2(0.05, 0.02)

class Lit:
	var node: OmniLight3D
	var burn: Dictionary
	var area: String
	var power: float
	var home: Vector3
	var fire: Vector3
	var seed_: float
	var open: bool
	var spark := randf()

var t := 0.0
var level := 1.0
var dims := {}
var wind := Vector2.ZERO
var rain := 0.0
var fx: Fx
var all: Array[Lit] = []
var casters: Array[Lit] = []


func strength(burn: Dictionary, seed_: float, open: bool) -> float:
	var wet := rain if open else 0.0
	var k := (1.0 + float(burn.flicker) * Burn.flicker(t, seed_, wet)) * (1.0 - RAIN_DIM * wet)
	return LOWEST + LOWEST_EASE * log(1.0 + exp((k - LOWEST) / LOWEST_EASE))


func add(light: Dictionary, open: bool) -> OmniLight3D:
	var l := Lit.new()
	l.home = Vector3(light.pos[0], light.pos[1], light.pos[2])
	l.node = Lamp.omni(l.home, Color.html(light.color), light.intensity, light.distance if float(light.distance) > 0.0 else 200.0, light.decay)
	l.node.light_size = SOFT
	l.node.shadow_bias = 0.04
	l.node.shadow_normal_bias = 1.0
	l.burn = Burn.TABLE[light.get("burn", "still")]
	l.area = light.get("area", "")
	l.power = light.intensity
	l.fire = light.get("fire", l.home)
	l.seed_ = Burn.seed_at(l.fire.x, l.fire.z)
	l.open = open
	add_child(l.node)
	all.append(l)
	if l.power >= float(l.burn.casts_from):
		casters.append(l)
	return l.node


func in_area(key: String) -> Array:
	return all.filter(func(l: Lit) -> bool: return l.area == key).map(func(l: Lit) -> OmniLight3D: return l.node)


func update(dt: float, hunter: Vector3) -> void:
	t += dt
	RenderingServer.global_shader_parameter_set("bh_fire", Vector4(t, wind.x + BREEZE.x, wind.y + BREEZE.y, rain))
	for l: Lit in all:
		l.node.light_energy = l.power * level * float(dims.get(l.area, 1.0)) * strength(l.burn, l.seed_, l.open)
		if l.node.visible and hunter.distance_to(l.home) < NEAR:
			var wet := rain if l.open else 0.0
			var f := Burn.flicker(t, l.seed_, wet)
			var x := t + l.seed_ * Burn.SEED_SPREAD
			l.node.position = l.home + Vector3(sin(x * 5.3) + 0.5 * sin(x * 11.9), 0.6 * f, cos(x * 4.7) + 0.5 * sin(x * 9.1)) * float(l.burn.sway)
			if fx:
				_throw_sparks(dt, l, f, wet)
	_cast_shadows(dt, hunter)


func _cast_shadows(dt: float, hunter: Vector3) -> void:
	var near := casters.filter(func(l: Lit) -> bool: return l.node.visible and hunter.distance_to(l.home) < NEAR)
	near.sort_custom(func(a: Lit, b: Lit) -> bool: return hunter.distance_squared_to(a.home) < hunter.distance_squared_to(b.home))
	near = near.slice(0, SHADOWS)
	var free := SHADOWS
	for l: Lit in casters:
		if l.node.shadow_enabled and not near.has(l):
			_fade_shadow(l.node, 0.0, dt)
		if l.node.shadow_enabled:
			free -= 1
	for l: Lit in near:
		if l.node.shadow_enabled or free > 0:
			free -= int(not l.node.shadow_enabled)
			_fade_shadow(l.node, SHADOW, dt)


static func _fade_shadow(node: OmniLight3D, to: float, dt: float) -> void:
	node.shadow_opacity = move_toward(node.shadow_opacity if node.shadow_enabled else 0.0, to, dt * FADE)
	node.shadow_enabled = node.shadow_opacity > 0.0


func _throw_sparks(dt: float, l: Lit, f: float, wet: float) -> void:
	l.spark += dt * float(l.burn.sparks) * (1.0 - SPARKS_DROWNED * wet) * maxf(0.0, 1.0 + f)
	while l.spark >= 1.0:
		l.spark -= 1.0
		var cols := fx.palette("fire")
		var out := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
		fx.spawn(l.fire + out * 0.18, Vector3(wind.x, 0, wind.y) * 1.5 + out * 0.35 + Vector3(0, randf_range(0.9, 2.0), 0), randf_range(0.012, 0.032),
			randf_range(0.7, 1.9), cols[randi() % cols.size()], -0.5, 0.5)
