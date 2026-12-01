class_name Fx
extends Node3D
## Unlit dusty and glowing particles (web fx.js): smoke, dirt, chips, embers, plus a few pooled flash
## lights. Boxes in one MultiMesh, each with its own colour, gravity, drag and growth. Blood stays in
## Gore; this is everything else a blast throws.

const MAX := 3000
const LIGHTS := 3

const PAL := {
	"fire": ["#ffb02e", "#ff7a1a", "#ffd86b", "#ff4d12"],
	"smoke": ["#2b2b2b", "#3a3835", "#4a4642"],
	"dirt": ["#4a3a26", "#3b2e1e", "#5a4a32", "#2e2418"],
	"wood": ["#7a5a3a", "#5e4128", "#8c6a44"],
	"stone": ["#6f6a62", "#58544d", "#857f75", "#4a4741"],
	"spark": ["#fff1b0", "#ffd34d", "#ffffff"],
	"ember": ["#ff5a1e", "#c8320f", "#ff8a3a"],
}

var pos := PackedVector3Array()
var vel := PackedVector3Array()
var life := PackedFloat32Array()
var max_life := PackedFloat32Array()
var size := PackedFloat32Array()
var grav := PackedFloat32Array()
var drag := PackedFloat32Array()
var grow := PackedFloat32Array()
var rot := PackedVector2Array()
var n := 0
var mm: MultiMesh
var lights: Array = []          # { light: OmniLight3D, t, dur, peak }
var _pal := {}                  # name -> PackedColorArray (linear)


func _init() -> void:
	name = "Fx"
	pos.resize(MAX)
	vel.resize(MAX)
	life.resize(MAX)
	max_life.resize(MAX)
	size.resize(MAX)
	grav.resize(MAX)
	drag.resize(MAX)
	grow.resize(MAX)
	rot.resize(MAX)
	mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	mm.mesh = box
	mm.instance_count = MAX
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = BhMat.make(BhMat.info({ "kind": "basic", "flat": false }), true, false, false, [])
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-1e4, -100, -1e4), Vector3(2e4, 200, 2e4))
	add_child(mi)
	for i in LIGHTS:
		var l := OmniLight3D.new()
		l.light_energy = 0.0
		l.light_specular = 0.0
		l.omni_range = 8.0
		l.omni_attenuation = 1.6
		l.shadow_enabled = false
		l.visible = false
		add_child(l)
		lights.append({ "light": l, "t": 1.0, "dur": 1.0, "peak": 0.0 })


func palette(nm: String) -> PackedColorArray:
	if not _pal.has(nm):
		var cols := PackedColorArray()
		for h: String in PAL.get(nm, PAL.smoke):
			cols.append(Color.html(h).srgb_to_linear())
		_pal[nm] = cols
	return _pal[nm]


func spawn(p: Vector3, v: Vector3, sz: float, lf: float, col: Color, g := 0.0, dr := 1.0, gr := 0.0) -> void:
	if n >= MAX:
		return
	var i := n
	n += 1
	pos[i] = p
	vel[i] = v
	size[i] = sz
	life[i] = lf
	max_life[i] = lf
	grav[i] = g
	drag[i] = dr
	grow[i] = gr
	rot[i] = Vector2(randf() * 6.0, randf() * 6.0)
	mm.set_instance_color(i, col)


## A ball of particles (web Fx.burst): o = { speed, up, colors (PAL name), size [lo, hi], life [lo, hi],
## grav, drag, grow, spread }.
func burst(pt: Vector3, count: int, o: Dictionary) -> void:
	if n > MAX * 0.55:
		count = ceili(count * 0.4)  # heavy load: thin out, keep the shape
	var sp: float = o.get("speed", 4.0)
	var up: float = o.get("up", 2.0)
	var cols := palette(o.get("colors", "smoke"))
	var sz: Array = o.get("size", [0.05, 0.14])
	var lf: Array = o.get("life", [0.4, 1.0])
	var spread: float = o.get("spread", 1.0)
	for i in count:
		var d := Gore.rand_dir()
		var s := sp * randf_range(0.3, 1.0)
		var v := Vector3(d.x * s * spread, d.y * s * 0.6 + randf_range(0.0, up), d.z * s * spread)
		spawn(pt, v, randf_range(sz[0], sz[1]), randf_range(lf[0], lf[1]), cols[randi() % cols.size()],
			o.get("grav", 0.0), o.get("drag", 1.5), o.get("grow", 0.0))


## A brief light at `pt`, fading out over `dur` (the oldest of the pooled lights is reused).
func flash(pt: Vector3, color: Color, energy: float, dur: float, reach := 8.0) -> void:
	var best: Dictionary = lights[0]
	for s: Dictionary in lights:
		if s.t / s.dur > best.t / best.dur:
			best = s
	var l: OmniLight3D = best.light
	l.position = pt + Vector3(0, 0.6, 0)
	l.light_color = color
	l.omni_range = reach
	l.visible = true
	best.t = 0.0
	best.dur = dur
	best.peak = energy
	l.light_energy = energy


func update(dt: float) -> void:
	var i := n - 1
	while i >= 0:
		life[i] -= dt
		if life[i] <= 0.0:
			_remove(i)
			i -= 1
			continue
		var v := vel[i]
		v.y -= grav[i] * dt
		v *= exp(-drag[i] * dt)
		vel[i] = v
		var p := pos[i] + v * dt
		if p.y < 0.03:
			p.y = 0.03
			v.y = absf(v.y) * 0.2
			v.x *= 0.6
			v.z *= 0.6
			vel[i] = v
		pos[i] = p
		rot[i] += Vector2(dt * 3.0, 0.0)
		i -= 1
	for k in n:
		var f := life[k] / max_life[k]
		# puffs swell, then shrink away over their last quarter instead of popping out at full size
		var s := size[k] * ((1.0 + (1.0 - f) * grow[k] * 3.0) * minf(1.0, f * 4.0) if grow[k] > 0.0 else 0.3 + 0.7 * f)
		var b := Basis.from_euler(Vector3(rot[k].x, rot[k].y, 0.0)) * Basis.from_scale(Vector3(s, s, s))
		mm.set_instance_transform(k, Transform3D(b, pos[k]))
	mm.visible_instance_count = n
	for s: Dictionary in lights:
		var l: OmniLight3D = s.light
		if not l.visible:
			continue
		s.t += dt
		var k := maxf(0.0, 1.0 - s.t / s.dur)
		l.light_energy = s.peak * k * k
		if k <= 0.0:
			l.visible = false


func _remove(i: int) -> void:
	n -= 1
	if i == n:
		return
	pos[i] = pos[n]
	vel[i] = vel[n]
	life[i] = life[n]
	max_life[i] = max_life[n]
	size[i] = size[n]
	grav[i] = grav[n]
	drag[i] = drag[n]
	grow[i] = grow[n]
	rot[i] = rot[n]
	mm.set_instance_color(i, mm.get_instance_color(n))


## How a blast looks. In a body: a brief dark-red flash and a puff of smoke (the blood is Gore's).
## In the world: dirt, stone or wood chips thrown up and a puff of dust. Never a fireball.
func blast(at: Vector3, inside: bool, surface := "earth") -> void:
	if inside:
		flash(at, Color("#8a1a10"), 14.0, 0.2, 7.0)
		burst(at, 20, { "speed": 1.8, "up": 1.4, "colors": "smoke", "size": [0.12, 0.24], "life": [0.6, 1.1], "drag": 2.2,
			"grow": 0.4, "grav": -0.5 })
		return
	var chips := { "stone": "stone", "wood": "wood", "metal": "stone" }.get(surface, "dirt") as String
	flash(at, Color("#6a2a14"), 6.0, 0.14, 5.0)
	burst(at, 55, { "speed": 9.0, "up": 6.0, "colors": chips, "size": [0.05, 0.15], "life": [0.6, 1.3], "grav": 18.0,
		"drag": 0.6 })
	burst(at, 24, { "speed": 2.2, "up": 1.6, "colors": "smoke", "size": [0.12, 0.26], "life": [0.6, 1.2], "drag": 2.0,
		"grow": 0.4, "grav": -0.4 })


func clear() -> void:
	n = 0
	mm.visible_instance_count = 0
