class_name Daylight
extends Node

const DAY_WAVES := 5
const NIGHT_WAVES := 3
const TURN_TIME := 22.0
const HURRY := 3.0
const ROUND_TURN := 180.0

const LOOKS := {
	"day": { "sky": ["b9c6d6", 0.74], "ground": ["4a4434", 0.05], "sun": ["fff2dc", 1.49],
		"fog": "6b7773", "density": 0.009, "lamps": 0.35 },
	"dusk": { "sky": ["9a88a8", 0.31], "ground": ["2c2220", 0.015], "sun": ["ff9a5c", 0.54],
		"fog": "2e2630", "density": 0.012, "lamps": 1.0 },
	"night": { "sky": ["7088c0", 0.08], "ground": ["0e1218", 0.003], "sun": ["a9b9ff", 0.21],
		"fog": "05080a", "density": 0.013, "lamps": 1.4 },
}

const MIDSUMMER := { "sky": ["8c7c9c", 0.2], "ground": ["3a2618", 0.025], "sun": ["ffcf9a", 0.42],
	"fog": "1c1218", "density": 0.006, "lamps": 1.4 }

var t := 1.0
var warm := 0.0
var held := false
var target := 1.0
var speed := 0.0
var dawn := false
var events: Array = []


static func hour(r: int) -> float:
	if r < 1:
		return 1.0
	var k := (r - 1) % (DAY_WAVES + NIGHT_WAVES)
	if k < DAY_WAVES:
		return 1.0
	return [0.5, 0.0, 0.5][k - DAY_WAVES]


static func is_night(r: int) -> bool:
	return hour(r) == 0.0


static func is_dawn(r: int) -> bool:
	return r >= 1 and (r - 1) % (DAY_WAVES + NIGHT_WAVES) == DAY_WAVES + 2


static func light_at_start(r: int) -> float:
	return 1.0 if hour(r) == 0.5 and not is_dawn(r) else 0.0 if is_dawn(r) else hour(r)


static func light_at_end(r: int) -> float:
	return 0.0 if hour(r) == 0.5 and not is_dawn(r) else 1.0 if is_dawn(r) else hour(r)


func wave_ended(r: int) -> void:
	target = light_at_start(r + 1)
	if target != t:
		speed = maxf(speed, absf(target - t) / TURN_TIME)


func wave_started(r: int) -> void:
	var a := light_at_start(r)
	target = light_at_end(r)
	dawn = is_dawn(r)
	if target != a:
		speed = 1.0 / ROUND_TURN
	elif absf(t - target) > 0.0:
		speed = maxf(speed, absf(t - target) / HURRY)


func set_time(v: float) -> void:
	t = clampf(v, 0.0, 1.0)
	target = t
	dawn = false
	speed = 0.0


func update(dt: float) -> void:
	if t == target or held:
		return
	var was := t
	t = move_toward(t, target, speed * dt)
	if was >= 0.5 and t < 0.5:
		events.append({ "kind": "nightfall" })
	elif was <= 0.5 and t > 0.5:
		events.append({ "kind": "daybreak" })


func night() -> bool:
	return t < 0.5


func phase() -> String:
	if t == target:
		return "NIGHT" if t <= 0.0 else "DAY" if t >= 1.0 else ("DAWN" if dawn else "DUSK")
	return "DUSK" if target < t else "DAWN"


static func wheel(r: int, active: bool, progress: float) -> float:
	if r <= 0:
		return 0.0
	var cycle := DAY_WAVES + NIGHT_WAVES
	var p := float((r - 1) % cycle) + (clampf(progress, 0.0, 1.0) if active else 1.0)
	if p <= DAY_WAVES:
		return PI * p / DAY_WAVES
	return PI + PI * (p - DAY_WAVES) / NIGHT_WAVES


func look() -> Dictionary:
	var now := blend(t)
	if warm <= 0.0:
		return now
	var summer := Daylight.between(MIDSUMMER, MIDSUMMER, 0.0)
	var out := {}
	for key: String in now:
		out[key] = lerp(now[key], summer[key], warm)
	return out


static func span(v: float) -> Array:
	var k := v * 2.0 if v < 0.5 else (v - 0.5) * 2.0
	return ["night" if v < 0.5 else "dusk", "dusk" if v < 0.5 else "day", k * k * (3.0 - 2.0 * k)]


static func blend(v: float) -> Dictionary:
	var s := span(v)
	return Daylight.between(LOOKS[s[0]], LOOKS[s[1]], s[2])


static func between(a: Dictionary, b: Dictionary, k: float) -> Dictionary:
	var sun_a := _light(a.sun)
	var sun_b := _light(b.sun)
	var sun := sun_a.lerp(sun_b, k)
	var energy := maxf(1e-4, maxf(sun.x, maxf(sun.y, sun.z)))
	return {
		"sky": _light(a.sky).lerp(_light(b.sky), k),
		"ground": _light(a.ground).lerp(_light(b.ground), k),
		"sun": Color(sun.x / energy, sun.y / energy, sun.z / energy).linear_to_srgb(),
		"sun_energy": energy,
		"fog": Slice.lin(a.fog).lerp(Slice.lin(b.fog), k),
		"density": lerpf(float(a.density), float(b.density), k),
		"lamps": lerpf(float(a.lamps), float(b.lamps), k),
	}


static func _light(c: Array) -> Vector3:
	var v := Slice.lin(String(c[0]))
	return v * (float(c[1]) / maxf(1e-6, _lum(v)))


static func _lum(v: Vector3) -> float:
	return 0.2126 * v.x + 0.7152 * v.y + 0.0722 * v.z
