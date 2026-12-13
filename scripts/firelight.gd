class_name Firelight
extends Node3D

const BURNS := {
	"": { "flicker": 0.0, "sway": 0.0, "shadow": false, "sparks": 0.0, "smoke": 0.0 },
	"fire": { "flicker": 0.24, "sway": 0.07, "shadow": true, "sparks": 11.0, "smoke": 0.0 },
	"hearth": { "flicker": 0.24, "sway": 0.06, "shadow": true, "sparks": 4.0, "smoke": 0.0 },
	"torch": { "flicker": 0.2, "sway": 0.05, "shadow": true, "sparks": 3.0, "smoke": 0.0 },
	"lantern": { "flicker": 0.07, "sway": 0.012, "shadow": true, "sparks": 0.0, "smoke": 0.0 },
	"candle": { "flicker": 0.12, "sway": 0.01, "shadow": false, "sparks": 0.0, "smoke": 0.0 },
}
const SHADOWS := 3
const NEAR := 26.0
const FADE := 3.0
const SHADOW := 0.85
const SOFT := 0.06
const RAIN_DIM := 0.62
const BREEZE := Vector2(0.05, 0.02)

var t := 0.0
var level := 1.0
var dims := {}
var wind := Vector2.ZERO
var rain := 0.0
var fx: Fx
var all: Array = []


static func flicker(x: float) -> float:
	var f := 0.4 * sin(x * 3.1) + 0.28 * sin(x * 7.7 + 1.3) + 0.2 * sin(x * 13.9 + 0.4) + 0.12 * sin(x * 23.1 + 2.0)
	return f - maxf(0.0, sin(x * 0.61) * sin(x * 1.37) - 0.6) * 1.5


func add(node: OmniLight3D, d: Dictionary) -> void:
	var b: Dictionary = BURNS[String(d.get("burn", ""))]
	var at := node.position
	node.light_size = SOFT
	node.shadow_bias = 0.04
	node.shadow_normal_bias = 1.0
	all.append({ "node": node, "power": float(d.intensity), "area": String(d.get("area", "")), "burn": b, "at": at,
		"seed": Flames.seed_at(at.x, at.z) * 40.0, "fire": d.get("fire", at), "open": d.has("fire") and String(d.get("burn", "")) == "fire", "spark": randf(), "smoke": randf() })


func update(dt: float, hunter: Vector3) -> void:
	t += dt
	RenderingServer.global_shader_parameter_set("bh_fire", Vector4(t, wind.x + BREEZE.x, wind.y + BREEZE.y, rain))
	var near: Array = []
	for l: Dictionary in all:
		var b: Dictionary = l.burn
		var node: OmniLight3D = l.node
		var wet := rain if l.open else 0.0
		var f := flicker(t + float(l.seed)) * (1.0 + 0.7 * wet)
		node.light_energy = float(l.power) * level * float(dims.get(l.area, 1.0)) * (1.0 + float(b.flicker) * f) * (1.0 - RAIN_DIM * wet)
		var d := hunter.distance_to(l.at)
		if d < NEAR and node.visible:
			if b.shadow:
				near.append([d, l])
			var x := t + float(l.seed)
			node.position = (l.at as Vector3) + Vector3(sin(x * 5.3) + 0.5 * sin(x * 11.9), 0.6 * f, cos(x * 4.7) + 0.5 * sin(x * 9.1)) * float(b.sway)
			if fx:
				_breathe(dt, l, b)
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var picked := near.slice(0, SHADOWS).map(func(n: Array) -> Dictionary: return n[1])
	for l: Dictionary in all:
		if not l.burn.shadow:
			continue
		var node: OmniLight3D = l.node
		var k := move_toward(node.shadow_opacity if node.shadow_enabled else 0.0, SHADOW if picked.has(l) else 0.0, dt * FADE)
		node.shadow_opacity = k
		node.shadow_enabled = k > 0.0


func _breathe(dt: float, l: Dictionary, b: Dictionary) -> void:
	var at: Vector3 = l.fire
	var blown := Vector3(wind.x, 0, wind.y)
	l.spark += dt * float(b.sparks) * (1.0 - 0.75 * (rain if l.open else 0.0)) * (1.0 + flicker(t + float(l.seed)))
	while l.spark >= 1.0:
		l.spark -= 1.0
		var cols := fx.palette("fire")
		var out := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
		fx.spawn(at + out * 0.18, blown * 1.5 + out * 0.35 + Vector3(0, randf_range(0.9, 2.0), 0), randf_range(0.012, 0.032),
			randf_range(0.7, 1.9), cols[randi() % cols.size()], -0.5, 0.5)
	l.smoke += dt * float(b.smoke)
	while l.smoke >= 1.0:
		l.smoke -= 1.0
		var cols := fx.palette("smoke")
		fx.spawn(at + Vector3(randf_range(-0.12, 0.12), 0.9, randf_range(-0.12, 0.12)), blown * 1.2 + Vector3(0.12, randf_range(0.6, 0.9), 0),
			randf_range(0.05, 0.09), randf_range(1.6, 2.8), cols[randi() % cols.size()], -0.05, 0.25, 0.6)
