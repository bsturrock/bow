class_name Gore
extends Node3D
## Blood and bits (web gore.js): droplets flung from wounds that leave stains where they land, ground
## decals and streaks, pools that spread under bodies, gibs that bounce and drip, arterial spurts that
## pulse from stumps and follow them, and wound marks stuck on body parts. Droplets, decals and gibs
## are three MultiMeshes with fixed capacities; decals and gibs wrap around and reuse the oldest.
## Game calls update(dt) with the game's (slow-motion) dt.
## With `grid` set, walls stop it (user, 2026-12-02: "gore goes through walls"): each droplet and gib
## looks once, as it's flung, for the wall in its way (`_wall_dist`) and stops there (a gib bounces off);
## stains are cut short of walls, and a burst's streaks aren't thrown past one.

const MAXP := 6000              # droplets
const MAXD := 3000              # ground decals
const MAXG := 700               # gibs
const GRAV := 18.0
const WOUND_SIZE := Vector3(0.11, 0.11, 0.014)

const BLOOD := {
	"zombie": ["#5c0d0a", "#6e1410", "#4a0a08", "#3d1a08"],
	"player": ["#a30d0d", "#8a0a0a", "#c41a14"],
	"ice": ["#bfefff", "#8fd8f0", "#e6fbff"],      # a frozen body breaking (bow perk RIME)
}
const DECAL := {
	"zombie": ["#3a0806", "#2e0a04", "#451008", "#2a1404"],
	"player": ["#5a0606", "#6b0909"],
	"dirt": ["#2a2116", "#33281a", "#231c12"],
	"scorch": ["#141210", "#1c1915", "#0f0d0b"],
}
const GIBS := {
	"zombie": ["#4d5e36", "#5c0d0a", "#7a2a20", "#ddd0b0", "#3f4a2c"],
	"player": ["#8c1414", "#b04848", "#e8d6bd", "#6e0d0d"],
	"ice": ["#c8f3ff", "#9fe0f5", "#e8fcff", "#7fc8e0", "#4d5e36"],
}
const WOUND := { "zombie": "#2e0a04", "player": "#4a0404", "ice": "#5a7a86" }

# droplets (packed, swap-removed)
var p_pos := PackedVector3Array()
var p_vel := PackedVector3Array()
var p_life := PackedFloat32Array()
var p_size := PackedFloat32Array()
var p_col := PackedColorArray()
var p_kind := PackedStringArray()
var p_org := PackedVector2Array()  # where each was flung from (x, z)
var p_lim := PackedFloat32Array()  # how far from there it can get before a wall (INF: none in reach)
var p_n := 0
# decals (ring)
var d_idx := 0
var d_count := 0
var d_xf: Array[Transform3D] = []  # each decal's transform (what the MultiMesh shows)
var pools: Array = []           # { i, x, z, r, t, dur, ang, y }
# gibs (ring)
var gibs_list: Array = []       # { pos, vel, q, ang, size, rest, kind, active }
var g_idx := 0
var g_count := 0
var emitters: Array = []        # { obj, local, dir, dur, rate, strength, kind, t, acc }

var drops_mm: MultiMesh
var decals_mm: MultiMesh
var gibs_mm: MultiMesh
var _palettes := {}             # "blood|zombie" -> PackedColorArray (linear)
var _wound_mesh: BoxMesh
var _wound_mats := {}
var grid: WorldGrid             # the walls (null: none, gore goes anywhere)

const WALL_GAP := 0.04          # a stain stops this short of a wall
const FAN := 16                 # a burst looks for walls this many ways round, once, not per droplet
const FAN_REACH := 10.0
var _fan := PackedFloat32Array()   # while a burst flings: how far each way round to a wall (INF: none)
var _fan_at := Vector3.INF


## Blood on the water (user, 2026-12-03: "gore lands on the water which shouldn't happen... should maybe stain
## the water but not land like its ground"): no stain on it as on the ground; a cloud of red in it that spreads
## and thins away. { i (slot), x, z, r, t, dur, col }.
const MAXW := 96
const WATER_Y := -0.065         # just over the water's surface (-0.08)
const CLOUD_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
void fragment() {
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a;
	ROUGHNESS = 0.25;
}
"""
var clouds: Array = []
var clouds_mm: MultiMesh
var _cloud_i := 0


func _init() -> void:
	name = "Gore"
	p_pos.resize(MAXP)
	p_vel.resize(MAXP)
	p_life.resize(MAXP)
	p_size.resize(MAXP)
	p_col.resize(MAXP)
	p_kind.resize(MAXP)
	p_org.resize(MAXP)
	p_lim.resize(MAXP)
	d_xf.resize(MAXD)
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	drops_mm = _multimesh(box, MAXP, BhMat.make(BhMat.info({ "kind": "basic", "flat": false }), true, false, false, []), false)
	decals_mm = _multimesh(_disc(7), MAXD, BhMat.make(BhMat.info({ "flat": false }), true, false, true, []), false)
	gibs_mm = _multimesh(_icosahedron(), MAXG, BhMat.make(BhMat.info({}), true, false, true, []), true)
	var cm := ShaderMaterial.new()
	cm.shader = Shader.new()
	cm.shader.code = CLOUD_SHADER
	clouds_mm = _multimesh(_disc(10), MAXW, cm, false)
	clouds_mm.visible_instance_count = MAXW
	for k in MAXW:
		clouds_mm.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3(0.001, 1, 0.001)), Vector3(0, -50, 0)))
	for i in MAXG:
		gibs_list.append({ "pos": Vector3.ZERO, "vel": Vector3.ZERO, "q": Quaternion.IDENTITY, "ang": Vector3.ZERO,
			"size": Vector3.ONE, "rest": true, "kind": "zombie", "active": false,
			"org": Vector2.ZERO, "lim": INF, "n": Vector3.ZERO })
	_wound_mesh = BoxMesh.new()
	_wound_mesh.size = WOUND_SIZE


func _multimesh(mesh: Mesh, n: int, mat: Material, shadows: bool) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = n
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-1e4, -100, -1e4), Vector3(2e4, 200, 2e4))  # never culled (web frustumCulled false)
	add_child(mi)
	return mm


## A flat n-gon of radius 1 facing up (web CircleGeometry(1, 7) laid down).
static func _disc(n: int) -> ArrayMesh:
	var v := PackedVector3Array()
	var nr := PackedVector3Array()
	for k in n:
		var a0 := TAU * k / n
		var a1 := TAU * (k + 1) / n
		v.append_array([Vector3.ZERO, Vector3(cos(a1), 0, -sin(a1)), Vector3(cos(a0), 0, -sin(a0))])
		nr.append_array([Vector3.UP, Vector3.UP, Vector3.UP])
	return _mesh(v, nr)


## Radius-1 icosahedron, flat faces (web IcosahedronGeometry(1, 0)).
static func _icosahedron() -> ArrayMesh:
	var t := (1.0 + sqrt(5.0)) / 2.0
	var p: Array[Vector3] = [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	var f := [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6],
		[7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	var v := PackedVector3Array()
	var nr := PackedVector3Array()
	for tri: Array in f:
		var a := p[tri[0]].normalized()
		var b := p[tri[1]].normalized()
		var c := p[tri[2]].normalized()
		var n := (b - a).cross(c - a).normalized()
		# Godot front faces wind clockwise seen from outside
		v.append_array([a, c, b])
		nr.append_array([n, n, n])
	return _mesh(v, nr)


static func _mesh(v: PackedVector3Array, nr: PackedVector3Array) -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nr
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


func _palette(set_name: String, src: Dictionary, kind: String) -> PackedColorArray:
	var key := set_name + "|" + kind
	if not _palettes.has(key):
		var cols := PackedColorArray()
		for h: String in src.get(kind, src.zombie):
			cols.append(Color.html(h).srgb_to_linear())
		_palettes[key] = cols
	return _palettes[key]


static func _pick(cols: PackedColorArray) -> Color:
	return cols[randi() % cols.size()]


static func rand_dir() -> Vector3:
	var u := randf() * 2.0 - 1.0
	var t := randf() * TAU
	var r := sqrt(1.0 - u * u)
	return Vector3(r * cos(t), u, r * sin(t))


# ------------------------------------------------------------------ droplets
func drop(pos: Vector3, vel: Vector3, size: float, life: float, kind: String) -> void:
	if p_n >= MAXP:
		return
	var i := p_n
	p_n += 1
	p_pos[i] = pos
	p_vel[i] = vel
	p_size[i] = size
	p_life[i] = life
	p_kind[i] = kind
	p_org[i] = Vector2(pos.x, pos.z)
	if _fan.size() == FAN and pos == _fan_at:
		# between two of the fan's rays: the nearer wall of the two (never past the real one)
		var a := fposmod(atan2(vel.x, vel.z), TAU) / TAU * FAN
		p_lim[i] = minf(_fan[int(floor(a)) % FAN], _fan[int(ceil(a)) % FAN])
	else:
		p_lim[i] = _wall_dist(pos, vel, life).x
	p_col[i] = _pick(_palette("blood", BLOOD, kind))
	drops_mm.set_instance_color(i, p_col[i])


func _kill_drop(i: int) -> void:
	p_n -= 1
	var last := p_n
	if i == last:
		return
	p_pos[i] = p_pos[last]
	p_vel[i] = p_vel[last]
	p_size[i] = p_size[last]
	p_life[i] = p_life[last]
	p_kind[i] = p_kind[last]
	p_org[i] = p_org[last]
	p_lim[i] = p_lim[last]
	p_col[i] = p_col[last]
	drops_mm.set_instance_color(i, p_col[i])


## Directional spray: most along the shot (the exit wound), some back-spatter, and streaks on the
## ground thrown along it.
func burst(point: Vector3, dir: Vector3, n: int, speed: float, kind := "zombie") -> void:
	_fan_round(point)
	for i in n:
		var v := dir * speed * randf_range(0.2, 1.0) if randf() < 0.72 else dir * -randf_range(1.0, 4.0)
		v += rand_dir() * randf_range(0.6, 3.6)
		v.y += randf_range(0.5, 3.5)
		drop(point, v, randf_range(0.025, 0.085), randf_range(0.8, 2.2), kind)
	_fan.clear()
	var k := 2.0 + minf(10.0, n / 12.0)
	var ang := atan2(dir.x, dir.z)
	var i := 0
	while i < k:
		var t := randf_range(0.4, 1.0) * (1.5 + speed * 0.12)
		decal_from(point, point.x + dir.x * t + randf_range(-0.4, 0.4), point.z + dir.z * t + randf_range(-0.4, 0.4),
			randf_range(0.1, 0.38), ang + randf_range(-0.3, 0.3), randf_range(1.4, 3.2), kind)
		i += 1


func gibs(point: Vector3, dir: Vector3, n: int, speed: float, kind := "zombie") -> void:
	var cols := _palette("gibs", GIBS, kind)
	for i in n:
		var gi := g_idx
		g_idx = (g_idx + 1) % MAXG
		g_count = mini(MAXG, g_count + 1)
		var g: Dictionary = gibs_list[gi]
		g.active = true
		g.rest = false
		g.kind = kind
		g.pos = point
		g.vel = dir * speed * randf_range(0.15, 0.8) + rand_dir() * randf_range(2.0, 6.0)
		g.vel.y += randf_range(2.0, 6.0)
		_gib_aim(g)
		var s := randf_range(0.04, 0.13)
		g.size = Vector3(s * randf_range(0.7, 1.4), s * randf_range(0.6, 1.2), s * randf_range(0.7, 1.4))
		g.q = Quaternion.from_euler(Vector3(randf() * 6.0, randf() * 6.0, randf() * 6.0))
		g.ang = rand_dir() * randf_range(5.0, 20.0)
		gibs_mm.set_instance_color(gi, _pick(cols))
	gibs_mm.visible_instance_count = g_count


# ------------------------------------------------------------------ decals
## A stain on the ground: radius r, stretched along `angle` (radians from +z toward +x). Returns its slot.
func decal(x: float, z: float, r: float, angle := NAN, stretch := 1.0, kind := "zombie") -> int:
	if LakeGlow.wet(Vector3(x, 0, z)):
		cloud(x, z, r * maxf(1.0, stretch * 0.7), kind)   # on the water: a cloud in it, not a stain
		return -1
	if is_nan(angle):
		angle = randf() * TAU
	# cut short of a wall, so it doesn't show through on the far side
	var room := _room(x, z, r * maxf(stretch, 1.0))
	if room < r * maxf(stretch, 1.0):
		var k := room / (r * maxf(stretch, 1.0))
		if k < 0.15:
			return d_idx   # hard against it: none (the slot is untouched)
		r *= k
	var i := d_idx
	d_idx = (d_idx + 1) % MAXD
	d_count = mini(MAXD, d_count + 1)
	var y := 0.015 + (i % 48) * 0.0007  # stacked a hair apart so overlaps don't fight
	_set_decal(i, Transform3D(Basis(Vector3.UP, angle) * Basis.from_scale(Vector3(r, 1, r * stretch)), Vector3(x, y, z)))
	decals_mm.set_instance_color(i, _pick(_palette("decal", DECAL, kind)))
	decals_mm.visible_instance_count = d_count
	# this slot may have been a growing pool
	for k in range(pools.size() - 1, -1, -1):
		if pools[k].i == i:
			pools.remove_at(k)
	return i


## A red cloud in the water at x, z: it spreads to a few times `r` and thins away over some seconds.
func cloud(x: float, z: float, r: float, kind := "zombie") -> void:
	if kind == "ice":
		return
	var i := _cloud_i
	_cloud_i = (_cloud_i + 1) % MAXW
	for k in range(clouds.size() - 1, -1, -1):
		if clouds[k].i == i:
			clouds.remove_at(k)
	var c := _pick(_palette("decal", DECAL, kind))
	clouds.append({ "i": i, "x": x, "z": z, "r": maxf(0.08, r), "t": 0.0, "dur": randf_range(6.0, 11.0), "col": c,
		"ang": randf() * TAU, "y": WATER_Y + (i % 24) * 0.0006 })


func _update_clouds(dt: float) -> void:
	for k in range(clouds.size() - 1, -1, -1):
		var c: Dictionary = clouds[k]
		c.t += dt
		var u: float = minf(1.0, c.t / c.dur)
		var r: float = c.r * (1.0 + 2.6 * (1.0 - (1.0 - u) * (1.0 - u)))
		var col: Color = c.col
		col.a = 0.6 * pow(1.0 - u, 1.6) * minf(1.0, c.t * 6.0)
		clouds_mm.set_instance_transform(c.i, Transform3D(Basis(Vector3.UP, c.ang + u * 0.4) * Basis.from_scale(Vector3(r, 1, r * 0.85)), Vector3(c.x, c.y, c.z)))
		clouds_mm.set_instance_color(c.i, col)
		if u >= 1.0:
			clouds_mm.set_instance_transform(c.i, Transform3D(Basis.from_scale(Vector3(0.001, 1, 0.001)), Vector3(0, -50, 0)))
			clouds.remove_at(k)


func _set_decal(i: int, xf: Transform3D) -> void:
	d_xf[i] = xf
	decals_mm.set_instance_transform(i, xf)


## A pool spreading under a body to radius r over 5–9 s.
func pool(x: float, z: float, r: float, kind := "zombie") -> void:
	if LakeGlow.wet(Vector3(x, 0, z)):
		cloud(x, z, r * 0.6, kind)
		return
	r = minf(r, _room(x, z, r + 0.05) - 0.05)   # it grows from 0.05 to 0.05 + r
	if r < 0.08:
		return
	var i := decal(x, z, 0.05, randf() * TAU, 1.0, kind)
	pools.append({ "i": i, "x": x, "z": z, "r": r, "t": 0.0, "dur": randf_range(5.0, 9.0), "ang": randf() * TAU, "y": 0.0135 })   # over the paths (0.012), under the stains (0.015+)


# ------------------------------------------------------------------ spurts and wounds
## Pulsing arterial spray from `local` on `obj` (a stump), along `local_dir` in obj's frame; follows it.
func spurt(obj: Node3D, local: Vector3, local_dir: Vector3, dur: float, rate: float, strength: float, kind := "zombie") -> void:
	var d := local_dir.normalized() if local_dir.length() > 1e-5 else Vector3.UP
	emitters.append({ "obj": obj, "local": local, "dir": d, "dur": dur, "rate": rate, "strength": strength, "kind": kind,
		"t": 0.0, "acc": 0.0 })


## A dark mark stuck on a body part where something went in.
func wound(mesh: Node3D, world_point: Vector3, world_normal: Vector3, kind := "zombie") -> MeshInstance3D:
	if mesh == null or not is_instance_valid(mesh):
		return null
	var w := MeshInstance3D.new()
	w.mesh = _wound_mesh
	if not _wound_mats.has(kind):
		_wound_mats[kind] = BhMat.make(BhMat.info({ "color": WOUND.get(kind, WOUND.zombie) }), false, false, true, [])
	w.material_override = _wound_mats[kind]
	w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.add_child(w)
	var inv := mesh.global_transform.affine_inverse()
	var n := (inv.basis * world_normal)
	n = n.normalized() if n.length() > 1e-5 else Vector3.BACK
	w.position = inv * world_point
	w.quaternion = Quaternion(Vector3.BACK, n) * Quaternion(Vector3.BACK, randf() * 3.0)
	w.scale = Vector3.ONE * randf_range(0.7, 1.4)
	return w


# ------------------------------------------------------------------ walls
## How far (x) something flung from `pos` at `vel` gets across the ground before a wall, if one is in
## reach (else INF), and that wall's normal (y, z, w: unused when INF). Looked at once, as it's flung.
func _wall_dist(pos: Vector3, vel: Vector3, life: float, lands := true) -> Vector4:
	if grid == null:
		return Vector4(INF, 0, 0, 0)
	var vh := Vector2(vel.x, vel.z)
	var sp := vh.length()
	if sp < 0.05:
		return Vector4(INF, 0, 0, 0)
	# till it lands (or fades): drag 0.6/s eases the reach a little
	var t_fall := (vel.y + sqrt(maxf(0.0, vel.y * vel.y + 2.0 * GRAV * maxf(pos.y, 0.0)))) / GRAV
	var reach := sp * (minf(life, t_fall + 0.1) if lands else life) + 0.1   # a gib bounces and slides on
	var to := Vector3(pos.x + vh.x / sp * reach, 0.0, pos.z + vh.y / sp * reach)
	var y := clampf(pos.y, 0.2, 2.0)
	var hit := _wall_hit(Vector3(pos.x, y, pos.z), Vector3(to.x, y, to.z))
	if hit.is_empty():
		return Vector4(INF, 0, 0, 0)
	var pt: Vector3 = hit.point
	var n: Vector3 = hit.normal
	return Vector4(maxf(0.0, Vector2(pt.x - pos.x, pt.z - pos.z).length() - 0.03), n.x, n.y, n.z)


func _fan_round(point: Vector3) -> void:
	_fan.clear()
	if grid == null:
		return
	_fan_at = point
	var y := clampf(point.y, 0.2, 2.0)
	for k in FAN:
		var a := TAU * k / FAN
		var to := Vector3(point.x + sin(a) * FAN_REACH, y, point.z + cos(a) * FAN_REACH)
		var hit := _wall_hit(Vector3(point.x, y, point.z), to)
		var pt: Vector3 = hit.get("point", Vector3.INF)
		_fan.append(INF if hit.is_empty() else maxf(0.0, Vector2(pt.x - point.x, pt.z - point.z).length() - 0.03))


func _gib_aim(g: Dictionary) -> void:
	g.org = Vector2(g.pos.x, g.pos.z)
	var w := _wall_dist(g.pos, g.vel, 1.5, false)
	g.lim = w.x
	g.n = Vector3(w.y, w.z, w.w)


## The first wall (a building's, a shut door, masonry 2 m and up: what Sight and Occlusion call a wall)
## on the segment a-b, stepping past props and low things. {} if none.
func _wall_hit(a: Vector3, b: Vector3) -> Dictionary:
	var d := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
	for i in 6:
		var hit := grid.ray_segment(a, b)
		if hit.is_empty():
			return {}
		var c: Dictionary = hit.collider
		if c.kind == "building" or (c.kind == "stone" and float(c.h) >= 2.0):
			return hit
		var pt: Vector3 = hit.point
		a = Vector3(pt.x + d.x * 0.01, a.y, pt.z + d.z * 0.01)
	return {}


## A stain thrown from `from` to (x, z): none if a wall stands between.
func decal_from(from: Vector3, x: float, z: float, r: float, angle := NAN, stretch := 1.0, kind := "zombie") -> void:
	if grid and not _wall_hit(Vector3(from.x, 0.5, from.z), Vector3(x, 0.5, z)).is_empty():
		return
	decal(x, z, r, angle, stretch, kind)


## How far a stain at (x, z) can spread (up to `want`) before a wall.
func _room(x: float, z: float, want: float) -> float:
	if grid == null:
		return want
	var best := want
	for c: Dictionary in grid.query(x, z, want):
		if not (c.kind == "building" or (c.kind == "stone" and float(c.h) >= 2.0)):
			continue
		var dd: float
		if c.type == "box":
			dd = Vector2(x, z).distance_to(Vector2(clampf(x, c.x0, c.x1), clampf(z, c.z0, c.z1)))
		else:
			dd = Vector2(x, z).distance_to(Vector2(c.x, c.z)) - float(c.r)
		best = minf(best, maxf(0.0, dd - WALL_GAP))
	return best


# ------------------------------------------------------------------ update
func update(dt: float) -> void:
	_update_clouds(dt)
	_update_drops(dt)
	_update_gibs(dt)
	_update_pools(dt)
	_update_spurts(dt)


func _update_drops(dt: float) -> void:
	var drag := 1.0 - dt * 0.6
	var i := p_n - 1
	while i >= 0:
		p_life[i] -= dt
		var v := p_vel[i]
		v.y -= GRAV * dt
		v.x *= drag
		v.z *= drag
		p_vel[i] = v
		var p := p_pos[i] + v * dt
		p_pos[i] = p
		if p_lim[i] < INF and Vector2(p.x, p.z).distance_squared_to(p_org[i]) >= p_lim[i] * p_lim[i]:
			_kill_drop(i)   # into a wall
		elif p.y <= 0.02:
			if randf() < 0.45 and p_kind[i] != "ice":   # ice melts away, it doesn't stain
				var sp := Vector2(v.x, v.z).length()
				decal(p.x, p.z, p_size[i] * randf_range(1.6, 3.8), atan2(v.x, v.z), 1.0 + minf(3.0, sp * 0.25), p_kind[i])
			_kill_drop(i)
		elif p_life[i] <= 0.0:
			_kill_drop(i)
		i -= 1
	for k in p_n:
		var v := p_vel[k]
		var sp := v.length()
		var s := p_size[k]
		var b := Basis(Quaternion(Vector3.UP, v / sp)) if sp > 0.001 else Basis.IDENTITY
		drops_mm.set_instance_transform(k, Transform3D(b * Basis.from_scale(Vector3(s, s * (1.0 + minf(4.0, sp * 0.18)), s)), p_pos[k]))
	drops_mm.visible_instance_count = p_n


func _update_gibs(dt: float) -> void:
	for gi in g_count:
		var g: Dictionary = gibs_list[gi]
		if not g.active or g.rest:
			continue
		g.vel.y -= GRAV * dt
		g.pos += g.vel * dt
		if g.lim < INF and Vector2(g.pos.x, g.pos.z).distance_squared_to(g.org) >= g.lim * g.lim:
			# off the wall: back to where it struck, the push into it turned round and mostly lost
			var d: Vector2 = Vector2(g.pos.x, g.pos.z) - g.org
			d = d.normalized() * maxf(0.0, g.lim - 0.02)
			g.pos = Vector3(g.org.x + d.x, g.pos.y, g.org.y + d.y)
			var n: Vector3 = g.n
			var into: float = (g.vel as Vector3).dot(n)
			if into < 0.0:
				g.vel -= n * into * 1.35
				g.vel.x *= 0.6
				g.vel.z *= 0.6
			_gib_aim(g)
		g.q = (g.q * Quaternion.from_euler(g.ang * dt)).normalized()
		var floor_y: float = g.size.y * 0.6
		if g.pos.y < floor_y and LakeGlow.wet(g.pos):
			# into the water: a cloud where it went in, and it sinks out of sight
			cloud(g.pos.x, g.pos.z, randf_range(0.1, 0.2), g.kind)
			g.active = false
			g.rest = true
			gibs_mm.set_instance_transform(gi, Transform3D(Basis.from_scale(Vector3(0.001, 0.001, 0.001)), Vector3(0, -50, 0)))
			continue
		if g.pos.y < floor_y:
			g.pos.y = floor_y
			if g.vel.y < -2.5 and g.kind != "ice":
				decal(g.pos.x, g.pos.z, randf_range(0.08, 0.22), atan2(g.vel.x, g.vel.z), randf_range(1.0, 2.4), g.kind)
			g.vel = Vector3(g.vel.x * 0.55, g.vel.y * -0.3, g.vel.z * 0.55)
			g.ang *= 0.5
			if g.vel.length_squared() < 0.25:
				g.rest = true
		elif randf() < 0.35:
			drop(g.pos, g.vel * 0.2, randf_range(0.02, 0.05), 0.8, g.kind)
		gibs_mm.set_instance_transform(gi, Transform3D(Basis(g.q) * Basis.from_scale(g.size), g.pos))


func _update_pools(dt: float) -> void:
	for i in range(pools.size() - 1, -1, -1):
		var p: Dictionary = pools[i]
		p.t += dt
		var k := minf(1.0, p.t / p.dur)
		var r: float = 0.05 + p.r * (1.0 - (1.0 - k) * (1.0 - k))
		_set_decal(p.i, Transform3D(Basis(Vector3.UP, p.ang) * Basis.from_scale(Vector3(r, 1, r * 0.85)), Vector3(p.x, p.y, p.z)))
		if k >= 1.0:
			pools.remove_at(i)


func _update_spurts(dt: float) -> void:
	for i in range(emitters.size() - 1, -1, -1):
		var e: Dictionary = emitters[i]
		e.t += dt
		if e.t > e.dur or not is_instance_valid(e.obj) or not (e.obj as Node3D).is_inside_tree():
			emitters.remove_at(i)
			continue
		var fade: float = 1.0 - e.t / e.dur
		var pulse := 0.5 + 0.5 * sin(e.t * 15.0)
		e.acc += e.rate * fade * (0.25 + 0.75 * pulse) * dt
		if e.acc < 1.0:
			continue
		var xf := (e.obj as Node3D).global_transform
		var wp: Vector3 = xf * (e.local as Vector3)
		var wd: Vector3 = (xf.basis.orthonormalized() * (e.dir as Vector3)).normalized()
		while e.acc >= 1.0:
			e.acc -= 1.0
			var sp := randf_range(1.5, 4.5) * float(e.strength) * (0.4 + pulse * fade)
			var j := rand_dir()
			drop(wp, Vector3(wd.x * sp + j.x * 0.6, wd.y * sp + j.y * 0.6 + 0.5, wd.z * sp + j.z * 0.6), randf_range(0.025, 0.06), 1.5, e.kind)


func clear() -> void:
	p_n = 0
	drops_mm.visible_instance_count = 0
	d_count = 0
	d_idx = 0
	decals_mm.visible_instance_count = 0
	g_count = 0
	g_idx = 0
	gibs_mm.visible_instance_count = 0
	pools.clear()
	emitters.clear()
	for c: Dictionary in clouds:
		clouds_mm.set_instance_transform(c.i, Transform3D(Basis.from_scale(Vector3(0.001, 1, 0.001)), Vector3(0, -50, 0)))
	clouds.clear()
