class_name Fx
extends Node3D
## Unlit dusty and glowing particles (web fx.js): smoke, dirt, chips, embers, plus a few pooled flash
## lights. Boxes in one MultiMesh, each with its own colour, gravity, drag and growth. Blood stays in
## Gore; this is everything else a blast throws.

const MAX := 3000
const LIGHTS := 3
const BALLS := 4                # fireballs on screen at once (pooled)
const BALL_T := 0.25

const PAL := {
	"fire": ["#ffb02e", "#ff7a1a", "#ffd86b", "#ff4d12"],
	"blood": ["#5a0a08", "#7a120e", "#3a0604", "#8a1a12"],
	"rot": ["#4a5a3a", "#3a4a2e", "#2a2a1e", "#5a4a32"],
	"smoke": ["#2b2b2b", "#3a3835", "#4a4642"],
	"dirt": ["#4a3a26", "#3b2e1e", "#5a4a32", "#2e2418"],
	"wood": ["#7a5a3a", "#5e4128", "#8c6a44"],
	"stone": ["#6f6a62", "#58544d", "#857f75", "#4a4741"],
	"spark": ["#fff1b0", "#ffd34d", "#ffffff"],
	"ember": ["#ff5a1e", "#c8320f", "#ff8a3a"],
	# bow perks (Effects): RIME's ice, LIVEWIRE's sparks
	"ice": ["#c8f7ff", "#8fe3ff", "#effdff", "#6fcfff"],
	"zap": ["#ffffff", "#b8dcff", "#6fb0ff"],
	"acid": ["#9dff3a", "#c8ff5a", "#6ad020", "#e2ffa0"],
	"fume": ["#4f6a2a", "#5d7a30", "#3e5222"],
	# the shrine (Shrine): its cold light, and the vines the machete cuts
	"holy": ["#ffffff", "#c8f8ff", "#6ae8ff", "#9fd8ff"],
	"leaf": ["#2f5a24", "#3d6a2a", "#264a1e", "#4a7a30", "#5a4a2a"],
	# a gravity wave (Heaven's Wrath, Second Rising)
	"void": ["#e0c8ff", "#b07aff", "#7a3aff", "#4a1a90"],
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
var balls: Array = []           # { core, edge (MeshInstance3D), t, r }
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
	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	sphere.radial_segments = 10
	sphere.rings = 5
	for i in BALLS:
		balls.append({ "core": _ball(sphere, Color("#fff4c8")), "edge": _ball(sphere, Color("#ff7a1a")), "t": BALL_T, "r": 1.0 })


func _ball(mesh: Mesh, col: Color) -> MeshInstance3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.no_depth_test = false
	m.disable_fog = true
	m.albedo_color = col
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	add_child(mi)
	return mi


## A small fireball at `at`: a white-yellow core inside an orange edge, swelling to `r` m and fading
## over BALL_T.
func fireball(at: Vector3, r := 0.9) -> void:
	var best: Dictionary = balls[0]
	for b: Dictionary in balls:
		if b.t > best.t:
			best = b
	best.t = 0.0
	best.r = r
	for k in ["core", "edge"]:
		var mi: MeshInstance3D = best[k]
		mi.position = at + Vector3(0, 0.25, 0)
		mi.visible = true
	_pose_ball(best)


func _pose_ball(b: Dictionary) -> void:
	var k: float = clampf(b.t / BALL_T, 0.0, 1.0)
	var grow := 1.0 - (1.0 - k) * (1.0 - k) * (1.0 - k)
	var fade := 1.0 - k
	var edge: MeshInstance3D = b.edge
	var core: MeshInstance3D = b.core
	edge.scale = Vector3.ONE * float(b.r) * 2.0 * (0.35 + 0.65 * grow)
	core.scale = Vector3.ONE * float(b.r) * 2.0 * (0.3 + 0.35 * grow) * (1.0 - 0.5 * k)
	((edge.material_override) as StandardMaterial3D).albedo_color.a = 0.85 * fade * fade
	((core.material_override) as StandardMaterial3D).albedo_color.a = fade
	if k >= 1.0:
		edge.visible = false
		core.visible = false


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
	for b: Dictionary in balls:
		if b.t < BALL_T:
			b.t += dt
			_pose_ball(b)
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


## How a blast looks: a small, real detonation under the gore. A bright warm flash that lights the
## walls and ground around it, a short fireball (white-yellow core, orange edge), embers thrown out
## and a darker smoke puff that hangs about a second. In the world, also dirt, stone or wood chips.
## Kept small: the blood (Gore's) is the star.
func blast(at: Vector3, inside: bool, surface := "earth") -> void:
	flash(at, Color("#ffc98a"), 26.0, 0.13, 9.0)
	fireball(at, 0.8 if inside else 0.65)
	burst(at, 22, { "speed": 3.2, "up": 1.5, "colors": "fire", "size": [0.07, 0.16], "life": [0.12, 0.3], "drag": 4.0,
		"grow": 0.3 })
	burst(at, 26, { "speed": 8.0, "up": 4.0, "colors": "ember", "size": [0.025, 0.06], "life": [0.35, 0.8], "grav": 7.0,
		"drag": 1.0 })
	burst(at + Vector3(0, 0.3, 0), 22, { "speed": 1.8, "up": 1.6, "colors": "smoke", "size": [0.14, 0.28], "life": [0.8, 1.3],
		"drag": 2.0, "grow": 0.45, "grav": -0.6 })
	if inside:
		return
	var chips := { "stone": "stone", "tile": "stone", "wood": "wood", "metal": "stone" }.get(surface, "dirt") as String
	burst(at, 50, { "speed": 9.0, "up": 6.0, "colors": chips, "size": [0.05, 0.15], "life": [0.6, 1.3], "grav": 18.0,
		"drag": 0.6 })


func clear() -> void:
	n = 0
	mm.visible_instance_count = 0
	for b: Dictionary in balls:
		b.t = BALL_T
		(b.core as Node3D).visible = false
		(b.edge as Node3D).visible = false
