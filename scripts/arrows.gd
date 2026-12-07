class_name Arrows
extends Node3D
## Arrows in flight, stuck in the world, and on their way back to the quiver (web arrows.js).
## Flight: light gravity until the shot's range, then it bleeds speed and drops out of the air.
## Hits zombies and bodies (`flesh_ray` finds the part, `on_flesh` deals the damage; the arrow then
## rides in that part, flies on, or carries the body to a wall and pins it there), the world grid
## (stone and rock bounce, the rest takes the arrow) or the ground. Stuck arrows wobble, glint, and fly
## back to the hip when the hunter walks over them; one in a zombie can only be pulled out once it's
## dead, and goes when the body sinks; pulling a pinning arrow out of the wall drops the body.

const GRAVITY := 4.5            # light: flat-ish trajectory
const BEAM_LEN := 9.0           # m of light behind a RIFT beam's head
const FAN := 0.21               # SPLINTERSHOT's fan, rad edge to edge: 6° either side
const MAX_STUCK := 240
const PICKUP_HEIGHT := 2.6      # arrows stuck higher than this (up a trunk) are out of reach
const GLINT_SIZE := 0.34        # web points of size 1.2 at fov 32 ≈ a 0.34 m quad
const GLINT_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform float opacity = 0.7;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX.z += 0.3;  // toward the camera: a glint on a wall isn't cut in half by it (web points use the centre's depth)
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	// radial gradient: white core, warm halo, gone at the edge (web glintTexture)
	vec4 g = r < 0.25 ? mix(vec4(1.0), vec4(1.0, 0.941, 0.745, 0.7), r / 0.25)
		: mix(vec4(1.0, 0.941, 0.745, 0.7), vec4(1.0, 0.863, 0.549, 0.0), clamp((r - 0.25) / 0.75, 0.0, 1.0));
	vec3 tint = vec3(1.0, 0.851, 0.541);
	ALBEDO = g.rgb * tint;
	ALPHA = g.a * opacity;
}
"""

var arrow_mesh: Mesh
var arrow_mat: Material
var trail_mesh: ArrayMesh
var beam_mesh: ArrayMesh
## A beam (RIFT) has ended against something: func(point: Vector3, color: Color) (Game: a flash, sparks).
var on_beam_end: Callable
var trail_mat: Material
var _trail_mats := {}           # perk colour -> trail material
var flying: Array = []          # { node, trail, pos, vel, v0, power, dmg, range, pierce, ignore, age, travel, since, bounces, recoverable }
var stuck: Array = []           # { node, at, recoverable, live, riding? (in a body part), pin? { ragdoll, id } }
var collecting: Array = []      # { node, t, from }
var wobbles: Array = []         # { node, q, t }
## Into the lake: an arrow that comes down on the water doesn't stick: it goes under, slowing, tipping
## toward level, drifting down and out of sight, lost (SINK_T).
var sinking: Array = []         # { node, v: Vector3, t }
const SINK_T := 2.2
var glints: MultiMeshInstance3D
var glint_mat: ShaderMaterial
var glint_t := 0.0
var bounds := Rect2(-64, -64, 128, 128)
var floor_surface: Callable = func(_p: Vector3) -> String: return "earth"
## func(p0, p1, ignore: Array) -> { target (Zombie | Ragdoll), part, mesh, t, point, normal } or {}
## (Combat.ray_flesh)
var flesh_ray: Callable
## func(arrow, hit, dir) -> "stick" | "pierce" | "pass" | "pinned" (Combat.arrow_hit)
var on_flesh: Callable
## func(rec: Dictionary, a: Dictionary, surface: String): an arrow just stuck (rec is its stuck record,
## a its flight record) — explosive arrows arm here.
var on_land: Callable
## Where an arrow stopped, whatever in (flesh, the world, the ground, a beam's end): func(a, point, dir) (SPLINTER).
var on_stop: Callable
## TRAILBLAZER: a patch of the arrow's element dropped under it: func(at: Vector3, element, a).
var on_trail: Callable
const TRAIL_STEP := 0.9         # m of flight between TRAILBLAZER's patches
## func(pos: Vector3, dir: Vector3, ignore: Array) -> Vector3 or null: the point a HOMING arrow bends toward
## (Game: the nearest seen zombie's torso in a cone ahead).
var seek: Callable
## func(point: Vector3, ignore: Array) -> Vector3 or null: where a RICOCHET arrow springs to next (Game: the
## nearest other zombie in reach, in sight of the point).
var next_target: Callable


func _init() -> void:
	if not arrow_mesh:
		var b := BoxMesh.new()
		b.size = Vector3(0.03, 0.03, 0.97)
		arrow_mesh = b
	trail_mesh = _box(Vector3(0.035, 0.035, 1.0), Vector3(0, 0, -0.5))
	beam_mesh = _box(Vector3(0.11, 0.11, 1.0), Vector3(0, 0, -0.5))
	if not trail_mat:
		trail_mat = BhMat.make(BhMat.info({ "kind": "basic", "color": "#fff6e0", "opacity": 0.4, "transparent": true,
			"depthWrite": false, "flat": false }), false, false, false, [])
	glint_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = GLINT_SHADER
	glint_mat.shader = sh
	var quad := QuadMesh.new()
	quad.size = Vector2(GLINT_SIZE, GLINT_SIZE)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	mm.instance_count = MAX_STUCK
	mm.visible_instance_count = 0
	glints = MultiMeshInstance3D.new()
	glints.multimesh = mm
	glints.material_override = glint_mat
	glints.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glints.custom_aabb = AABB(Vector3(-200, -10, -200), Vector3(400, 40, 400))
	add_child(glints)


## The arrow as the hunter's model has it (tip at the origin, shaft along -Z, slice material).
func use_model(mesh: Mesh, mat: Material) -> void:
	arrow_mesh = mesh
	arrow_mat = mat


static func _box(size: Vector3, offset: Vector3) -> ArrayMesh:
	var b := BoxMesh.new()
	b.size = size
	var arrays := b.get_mesh_arrays()
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in v.size():
		v[i] += offset
	arrays[Mesh.ARRAY_VERTEX] = v
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


func _new_arrow_node() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = arrow_mesh
	if arrow_mat:
		mi.material_override = arrow_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mi)
	return mi


## shot: { speed (m/s), power (0-1), dmg, range (m before the arrow dives), pierce?, and the bow's perk
## effects: explosive?, burn?, chill?, shock?, color? (the trail's, the newest perk's) }
func fire(origin: Vector3, dir: Vector3, shot: Dictionary, recoverable := true) -> Dictionary:
	var trail := MeshInstance3D.new()
	trail.mesh = trail_mesh
	trail.material_override = _trail_for(String(shot.get("color", "")))
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(trail)
	var glow := _glow(shot.get("colors", []))
	var a := {
		"glow": glow,
		"node": _new_arrow_node(), "trail": trail, "pos": origin, "vel": dir.normalized() * float(shot.speed),
		"power": float(shot.power), "dmg": float(shot.get("dmg", 0.0)), "head": float(shot.get("head", Combat.DMG_MULT.head)),
		"range": float(shot.get("range", INF)),
		"pierce": int(shot.get("pierce", 0)), "shred": float(shot.get("shred", 1.0)), "bypass": float(shot.get("bypass", 0.0)), "ignore": [], "age": 0.0, "travel": 0.0, "bounces": 0, "recoverable": recoverable,
		"v0": float(shot.speed), "since": 0.0,
		"explosive": bool(shot.get("explosive", false)),
		"burn": bool(shot.get("burn", false)), "chill": bool(shot.get("chill", false)), "shock": bool(shot.get("shock", false)),
		"beam": bool(shot.get("beam", false)),
		"acid": bool(shot.get("acid", false)),
		"homing": bool(shot.get("homing", false)),
		"ricochet": int(shot.get("ricochet", 0)),
		"small": bool(shot.get("small", false)),
		"origin": origin, "deadeye": bool(shot.get("deadeye", false)), "shrapnel": bool(shot.get("shrapnel", false)),
		"void": bool(shot.get("void", false)), "blaze": shot.trail if shot.get("trail") is String else "", "blaze_d": 0.0,
		"overload": bool(shot.get("overload", false)),
	}
	if a.overload and glow:   # OVERLOAD's charged shot: a bigger arrow, white-hot, lighting the ground as it goes
		(a.node as Node3D).scale = Vector3(1.35, 1.35, 1.2)
		for part: Array in [[Vector3(0.05, 0.05, 1.15), Vector3.ZERO, Color(1, 1, 0.92), 0.95],
				[Vector3(0.2, 0.2, 1.2), Vector3(0, 0, -0.1), Color("#fff36a"), 0.25],
				[0.12, Vector3(0, 0, 0.55), Color(1, 1, 0.9), 1.0],      # the head: a ball of light
				[0.26, Vector3(0, 0, 0.55), Color("#fff36a"), 0.35]]:
			var mi := MeshInstance3D.new()
			if part[0] is float:
				var sm := SphereMesh.new()
				sm.radius = part[0]
				sm.height = float(part[0]) * 2.0
				sm.radial_segments = 12
				sm.rings = 6
				mi.mesh = sm
			else:
				var bm := BoxMesh.new()
				bm.size = part[0]
				mi.mesh = bm
			mi.position = part[1]
			mi.material_override = _glow_mat(part[2], part[3])
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			glow.add_child(mi)
		var l := OmniLight3D.new()
		l.light_color = Color("#fff0a0")
		l.light_energy = 3.5
		l.omni_range = 6.0
		l.light_specular = 0.0
		l.shadow_enabled = false
		glow.add_child(l)
	if shot.get("small", false):
		(a.node as Node3D).scale = Vector3(0.7, 0.7, 0.35)
		if glow:
			glow.scale = Vector3(0.7, 0.7, 0.35)
	if shot.has("curve"):
		# TRINITY: on a curve to the mark (quadratic: from here, out past `curve.via`, to `curve.to`), then on
		# straight as it leaves it
		var c: Dictionary = shot.curve
		a.curve = { "p0": origin, "p1": c.via, "p2": c.to, "s": 0.0, "len": _bez_len(origin, c.via, c.to) }
		if c.has("track"):
			a.curve.track = c.track
			a.curve.off = c.off
	if a.beam:
		(a.node as Node3D).visible = false
		trail.mesh = beam_mesh
		trail.material_override = _glow_mat(Color(String(shot.get("color", "#dc1430"))), 0.85)
		var core := MeshInstance3D.new()
		core.mesh = trail_mesh
		core.material_override = _glow_mat(Color(1, 0.95, 1), 0.9)
		core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		trail.add_child(core)
	_orient(a)
	flying.append(a)
	return a


## A release: one arrow, or a fan of `shot.shots` FAN wide about `dir` (SPLINTERSHOT). A fan costs
## one arrow, so only the middle one can be picked up again (web Player.shoot). `aim`, if given, has the
## last word on each arrow: func(dir, middle: bool) -> Vector3 (Game: who it's going for, the spread).
## Returns the middle one.
func volley(origin: Vector3, dir: Vector3, shot: Dictionary, aim := Callable(), to = null, track: Node3D = null) -> Dictionary:
	if shot.get("converge", false):
		return converge(origin, dir, shot, to, track)
	var n := maxi(1, int(shot.get("shots", 1)))
	var mid := (n - 1) >> 1
	var out := {}
	var fan := FAN * (2.2 if n >= 5 else 1.0)   # SPLINTERSHOT + : a shotgun's spread
	for k in n:
		var d := dir.rotated(Vector3.UP, (float(k) / (n - 1) - 0.5) * fan) if n > 1 else dir
		if aim.is_valid():
			d = aim.call(d, k == mid)
		var a := fire(origin, d, shot, k == mid)
		if k == mid:
			out = a
	return out


const SMALL_TRAIL := 0.35       # TRINITY: its arrows' streaks (and beams), x a full arrow's
const CONVERGE_SPREAD := 0.3    # TRINITY: how far out the arrows swing, x the distance to the mark
const CONVERGE_MIN := 3.0       # m: nearer than this, straight at it


## TRINITY: three lesser arrows (Bow.CONVERGE_DMG each) out left, right and over, curving in to meet on `to` (the
## mark: a Vector3, or null for the shot's range along `dir`), then flying on as one would. Costs one arrow: only
## the middle (the left) comes back. Beams don't bend: they start apart and meet there straight. `track`: the
## zombie part the mark is on, if it is: the mark moves with it (the first to land staggers it; the others still
## meet on it). Returns the first.
func converge(origin: Vector3, dir: Vector3, shot: Dictionary, to = null, track: Node3D = null) -> Dictionary:
	var reach := 40.0   # they meet on the crosshair wherever it is, a hip shot's range or not
	var mark: Vector3 = to if to is Vector3 else origin + dir.normalized() * reach
	var flat := mark - origin
	var dist := flat.length()
	if dist > reach:
		mark = origin + flat / dist * reach
		dist = reach
	var fwd := (mark - origin).normalized()
	var side := fwd.cross(Vector3.UP).normalized()
	if side.length_squared() < 0.5:
		side = Vector3.RIGHT
	var up := side.cross(fwd).normalized()
	var spread := float(shot.get("spread", 0.0))
	var sub := shot.duplicate()
	sub.dmg = float(shot.get("dmg", 0.0)) * Bow.CONVERGE_DMG
	sub.small = true
	var out := {}
	var k := 0
	var offs: Array = [-side, side, up * 0.8]
	if int(shot.get("converge_n", 3)) >= 5:   # TRINITY + : five, round the mark
		offs = [-side, side, up * 0.85, (-side + up) * 0.62, (side + up) * 0.62]
	for off: Vector3 in offs:
		var s := sub.duplicate()
		# each its own wobble about the mark: the spread still counts, a little
		var m := mark + (Gore.rand_dir() * dist * spread * 0.35 if spread > 0.0 else Vector3.ZERO)
		var a: Dictionary
		if shot.get("beam", false):
			var o := origin + off * 0.45
			a = fire(o, (m - o).normalized(), s, k == 0)
		elif dist < CONVERGE_MIN:
			a = fire(origin, (m - origin).normalized(), s, k == 0)
		else:
			s.curve = { "via": (origin + m) * 0.5 + off * dist * CONVERGE_SPREAD * 2.0, "to": m }
			if track and track.is_inside_tree():
				s.curve.track = track
				s.curve.off = m - track.global_position
			a = fire(origin, ((s.curve.via as Vector3) - origin).normalized(), s, k == 0)
		if k == 0:
			out = a
		k += 1
	return out


static func _bez(p0: Vector3, p1: Vector3, p2: Vector3, t: float) -> Vector3:
	var u := 1.0 - t
	return p0 * u * u + p1 * 2.0 * u * t + p2 * t * t


static func _bez_len(p0: Vector3, p1: Vector3, p2: Vector3) -> float:
	var l := 0.0
	var prev := p0
	for i in range(1, 17):
		var q := _bez(p0, p1, p2, i / 16.0)
		l += q.distance_to(prev)
		prev = q
	return maxf(l, 0.01)


## A powered bow's arrow in flight: a skin of light over the shaft in its powers' colours mixed, the head
## brighter in the newest's. Gone when it lands. null: plain.
func _glow(colors: Array) -> Node3D:
	if colors.is_empty():
		return null
	var mix := Color(0, 0, 0)
	for c: String in colors:
		mix += Color(c)
	mix /= colors.size()
	var g := Node3D.new()
	for part: Array in [[Vector3(0.075, 0.075, 1.0), Vector3.ZERO, mix, 0.45], [Vector3(0.14, 0.14, 0.2), Vector3(0, 0, 0.45), Color(String(colors[-1])).lightened(0.2), 0.8]]:
		var mi := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = part[0]
		mi.mesh = b
		mi.position = part[1]
		mi.material_override = _glow_mat(part[2], part[3])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(mi)
	add_child(g)
	return g


var _glow_mats := {}


func _glow_mat(c: Color, a: float) -> Material:
	var key := "%s/%s" % [c.to_html(), a]
	if not _glow_mats.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.disable_fog = true
		m.albedo_color = Color(c.r, c.g, c.b, a)
		_glow_mats[key] = m
	return _glow_mats[key]


## A perked bow's arrows trail its newest perk's colour (web trailFor).
func _trail_for(color: String) -> Material:
	if color == "":
		return trail_mat
	if not _trail_mats.has(color):
		_trail_mats[color] = BhMat.make(BhMat.info({ "kind": "basic", "color": color, "opacity": 0.75, "transparent": true,
			"blend": "add", "depthWrite": false, "flat": false }), false, false, false, [])
	return _trail_mats[color]


## How long an arrow's streak is: up to 1.5 + 4 power² m at its launch speed, shrinking with the square of
## what speed it has left, and never longer than it has flown since launch or its last bounce.
static func trail_len(a: Dictionary) -> float:
	# TRINITY's lesser arrows keep short whatever else the bow has: their streak or beam a third as long
	var short := SMALL_TRAIL if a.get("small", false) else 1.0
	if a.get("beam", false):
		return BEAM_LEN * short
	var k := minf(1.0, (a.vel as Vector3).length() / maxf(1.0, float(a.v0)))
	return (1.5 + 4.0 * a.power * a.power) * k * k * short


func _orient(a: Dictionary) -> void:
	var dir: Vector3 = a.vel.normalized()
	var q := Quaternion(Vector3.BACK, dir)
	var node: Node3D = a.node
	node.position = a.pos
	node.quaternion = q
	var trail: Node3D = a.trail
	trail.position = a.pos - dir * 0.85
	trail.quaternion = q
	trail.scale = Vector3(1, 1, maxf(0.01, minf(a.since, trail_len(a))))
	if a.get("glow"):
		(a.glow as Node3D).position = a.pos
		(a.glow as Node3D).quaternion = q


## Advance arrows in flight. Returns what landed this frame:
## [{ kind: "stick" | "bounce" | "pierce" | "pass" | "pinned", surface: "wood" | "stone" | "metal" | "earth" |
##    "flesh", point: Vector3, on: "world" | "ground" | "flesh", target?, part?, power, node? (the
##    arrow, where it came to rest or passed through) }]
func update(dt: float, grid: WorldGrid) -> Array:
	var events: Array = []
	for i in range(flying.size() - 1, -1, -1):
		var a: Dictionary = flying[i]
		a.age += dt
		var p: Vector3 = a.pos
		if a.age > 4.0 or p.x < bounds.position.x - 20.0 or p.x > bounds.end.x + 20.0 or p.z < bounds.position.y - 20.0 or p.z > bounds.end.y + 20.0:
			_kill(i, true)
			continue
		var v: Vector3 = a.vel
		var curving := false
		if a.has("curve"):
			var c: Dictionary = a.curve
			if c.has("track") and is_instance_valid(c.track) and (c.track as Node3D).is_inside_tree():
				c.p2 = (c.track as Node3D).global_position + (c.off as Vector3)
			var spd := v.length()
			c.s = minf(1.0, float(c.s) + spd * dt / float(c.len))
			var q := _bez(c.p0, c.p1, c.p2, c.s)
			var tan: Vector3 = ((c.p1 - c.p0) * (1.0 - c.s) + (c.p2 - c.p1) * c.s).normalized()
			v = tan * spd
			if c.s >= 1.0:
				a.erase("curve")
			curving = true
			a.curve_to = q
		if curving:
			pass
		elif a.beam:
			pass   # light: no arc, never runs out of steam
		elif a.travel > a.range:
			var k := exp(-dt * 1.6)
			v.x *= k
			v.z *= k
			v.y -= GRAVITY * 6.0 * dt
		else:
			v.y -= GRAVITY * dt
		if a.homing and not a.beam and not curving and seek.is_valid() and a.travel > 1.0:
			var t = seek.call(p, v.normalized(), a.ignore)
			if t is Vector3:
				var want := ((t as Vector3) - p).normalized()
				var have := v.normalized()
				var ang := have.angle_to(want)
				if ang > 1e-4:
					var ax := have.cross(want)
					if ax.length_squared() > 1e-8:
						v = v.rotated(ax.normalized(), minf(ang, Bow.HOMING_TURN * dt))
		a.vel = v
		var stp: Vector3 = (a.curve_to - p) if curving else v * dt
		var len := stp.length()
		if len < 1e-6:
			continue
		var dir := stp / len
		var nxt := p + stp

		var best := {}
		if grid:
			var th := grid.ray_segment(p, nxt)
			if not th.is_empty():
				best = { "kind": th.collider.kind, "dist": th.t * len, "point": th.point, "normal": th.normal, "collider": th.collider }
		if nxt.y <= 0.0:
			var t := p.y / (p.y - nxt.y)
			var d := t * len
			if best.is_empty() or d < best.dist:
				best = { "kind": "ground", "dist": d, "point": p + dir * d, "normal": Vector3.UP }
		if flesh_ray.is_valid():
			var fh: Dictionary = flesh_ray.call(p, nxt, a.ignore)
			if not fh.is_empty() and (best.is_empty() or float(fh.t) * len < float(best.dist)):
				best = { "kind": "flesh", "dist": float(fh.t) * len, "point": fh.point, "normal": fh.normal, "hit": fh }
		if best.is_empty():
			a.pos = nxt
			a.travel += len
			a.since += len
			if a.blaze != "" and on_trail.is_valid() and nxt.y < 3.5:   # (TRAILBLAZER's element: "trail" is its streak)
				a.blaze_d = float(a.blaze_d) + len
				if a.blaze_d >= TRAIL_STEP:
					a.blaze_d = 0.0
					on_trail.call(Vector3(nxt.x, 0.0, nxt.z), a.blaze, a)
			_orient(a)
			continue

		a.erase("curve")
		if best.kind == "flesh":
			var hit: Dictionary = best.hit
			var res: String = on_flesh.call(a, hit, dir) if on_flesh.is_valid() else "stick"
			events.append({ "kind": res, "surface": "flesh", "point": best.point, "on": "flesh", "target": hit.target,
				"part": hit.part, "power": a.power, "node": a.node })
			if (res == "stick" or res == "deflect") and _ricochet(a, hit.target, best.point, v):
				if a.beam and on_beam_end.is_valid():
					var bm := a.trail.material_override as StandardMaterial3D
					on_beam_end.call(best.point, Color(bm.albedo_color, 1.0) if bm else Color("#dc1430"))
				_orient(a)
				continue
			if res == "pierce" or res == "pass":
				a.ignore.append(hit.target)
				a.pos = best.point + dir * 0.02
				a.vel = v * (0.9 if res == "pierce" else 0.55)
				_orient(a)
				continue
			if res == "deflect":
				# off armour: it glances away, slower, and won't come back at the same one
				a.ignore.append(hit.target)
				var nn: Vector3 = best.normal
				if a.beam:
					_beam_end(i, best.point)
					continue
				var rv := (v - 2.0 * v.dot(nn) * nn) * 0.35
				a.vel = rv + Vector3(0, 1.5, 0)
				a.pos = best.point + nn * 0.05
				a.since = 0.0
				a.bounces += 1
				_orient(a)
				continue
			if a.beam and res == "stick" and not a.explosive:
				_stopped(a, best.point, dir)
				_beam_end(i, best.point)
				continue
			_stopped(a, best.point, dir)
			var rec: Dictionary
			if res == "pinned":
				rec = _stick_to(a, a.pin_point, dir, 0.28)
				rec.pin = a.pin
			else:
				rec = _stick_to(a, best.point, dir, 0.1 + 0.42 * float(a.power), hit.mesh)
			_kill(i, false)
			if on_land.is_valid():
				on_land.call(rec, a, "flesh")
		elif a.beam and not a.explosive:
			var surf0: String = floor_surface.call(best.point) if best.kind == "ground" else grid.surface(best.collider)
			events.append({ "kind": "bounce", "surface": surf0, "point": best.point, "on": "world" })
			_stopped(a, best.point, dir)
			_beam_end(i, best.point)
		elif (best.kind == "rock" or best.kind == "stone") and not a.explosive:
			a.bounces += 1
			if a.bounces == 1:
				_stopped(a, best.point, dir)
			var n: Vector3 = best.normal
			v = (v - 2.0 * v.dot(n) * n) * 0.3
			v.y += 2.0
			a.vel = v
			a.pos = best.point + n * 0.05
			a.since = 0.0
			events.append({ "kind": "bounce", "surface": "stone", "point": best.point, "on": "world" })
			if a.bounces > 2:
				_kill(i, true)
			else:
				_orient(a)
		elif best.kind == "ground" and LakeGlow.wet(best.point) and not a.explosive:
			var node: Node3D = a.node
			node.position = best.point
			sinking.append({ "node": node, "v": v * 0.12, "t": 0.0 })
			events.append({ "kind": "stick", "surface": "water", "point": best.point, "on": "water", "node": node })
			_stopped(a, best.point, dir)
			_kill(i, false)
		else:
			var ground: bool = best.kind == "ground"
			var depth: float = 0.22 + 0.25 * a.power if ground else 0.16 + 0.22 * a.power
			if not ground and (best.kind == "rock" or best.kind == "stone"):
				depth = 0.06  # an explosive head lodges in a crack, it doesn't sink in
			var rec := _stick_to(a, best.point, dir, depth)
			var surf: String = floor_surface.call(best.point) if ground else grid.surface(best.collider)
			events.append({ "kind": "stick", "surface": surf, "point": best.point, "on": "ground" if ground else "world",
				"node": a.node })
			_stopped(a, best.point, dir)
			_kill(i, false)
			if on_land.is_valid():
				on_land.call(rec, a, surf)

	for i in range(sinking.size() - 1, -1, -1):
		var s: Dictionary = sinking[i]
		var node := s.node as Node3D
		s.t = float(s.t) + dt
		if not is_instance_valid(node) or float(s.t) > SINK_T:
			if is_instance_valid(node):
				node.queue_free()
			sinking.remove_at(i)
			continue
		var sv: Vector3 = s.v
		sv = sv * exp(-dt * 2.5) + Vector3(0, -0.35, 0) * dt * 2.5
		s.v = sv
		node.position += sv * dt
		var fwd := node.quaternion * Vector3.BACK
		var flat := Vector3(fwd.x, fwd.y * 0.2, fwd.z)
		if flat.length() > 0.01:
			node.quaternion = node.quaternion.slerp(Quaternion(Vector3.BACK, flat.normalized()), 1.0 - exp(-dt * 1.5))
		node.scale = Vector3.ONE * clampf((SINK_T - float(s.t)) / 0.6, 0.0, 1.0)
	for i in range(wobbles.size() - 1, -1, -1):
		var w: Dictionary = wobbles[i]
		if not is_instance_valid(w.node):
			# gone with the zombie it was in (recycled, sunk): a freed node in the typed variable below is a
			# script error, which cut this off before it returned the frame's hits (and their sounds)
			wobbles.remove_at(i)
			continue
		w.t += dt
		var k := maxf(0.0, 1.0 - w.t / 0.45)
		var node: Node3D = w.node
		node.quaternion = w.q * Quaternion(Vector3.RIGHT, sin(w.t * 70.0) * 0.09 * k)
		if k <= 0.0:
			wobbles.remove_at(i)
	return events


## An arrow's flight ended at `point` going `dir` (once each: SPLINTER's shards).
func _stopped(a: Dictionary, point: Vector3, dir: Vector3) -> void:
	if a.get("stopped", false):
		return
	a.stopped = true
	if on_stop.is_valid():
		on_stop.call(a, point, dir)


## RICOCHET: an arrow that stopped in (or glanced off) `from` springs on to the next zombie in reach, at the
## speed it had (no slower than most of its launch). Not a powder arrow (it sticks to go off). True if it went.
func _ricochet(a: Dictionary, from: Object, point: Vector3, v: Vector3) -> bool:
	if int(a.get("ricochet", 0)) <= 0 or a.explosive or not next_target.is_valid():
		return false
	if not a.ignore.has(from):
		a.ignore.append(from)
	var t = next_target.call(point, a.ignore)
	if not (t is Vector3):
		return false
	a.ricochet -= 1
	var d := ((t as Vector3) - point).normalized()
	a.vel = d * maxf(v.length(), float(a.v0) * 0.8)
	a.pos = point + d * 0.05
	a.since = 0.0
	a.travel = 0.0   # a fresh flight from here: it doesn't dive straight away
	a.age = minf(float(a.age), 2.5)
	return true


func _beam_end(i: int, point: Vector3) -> void:
	if on_beam_end.is_valid():
		var m := flying[i].trail.material_override as StandardMaterial3D
		on_beam_end.call(point, Color(m.albedo_color, 1.0) if m else Color("#dc1430"))
	_kill(i, true)


func _kill(i: int, remove_mesh: bool) -> void:
	var a: Dictionary = flying[i]
	a.trail.queue_free()
	if a.get("glow"):
		a.glow.queue_free()
	if remove_mesh:
		a.node.queue_free()
	flying.remove_at(i)


## Leave the arrow in the world (or in `part`, moving with it from now on) `depth` past `point`.
func _stick_to(a: Dictionary, point: Vector3, dir: Vector3, depth: float, part: Node3D = null) -> Dictionary:
	var node: Node3D = a.node
	node.position = point + dir * depth
	node.quaternion = Quaternion(Vector3.BACK, dir)
	var rec := { "node": node, "at": point, "recoverable": a.recoverable, "live": false }
	if part:
		node.reparent(part, true)
		rec.riding = true
		rec.live = not host_still(node)
	wobbles.append({ "node": node, "q": node.quaternion, "t": 0.0 })
	stuck.append(rec)
	if stuck.size() > MAX_STUCK:
		# cull clutter first, never an arrow the hunter could still pick up
		var j := 0
		for k in stuck.size():
			if not stuck[k].recoverable:
				j = k
				break
		if is_instance_valid(stuck[j].node):
			_forget_wobble(stuck[j].node)
			stuck[j].node.queue_free()
		stuck.remove_at(j)
	return rec


## A body that's taken too many (a boss, Edmund): past `keep` riding in `host`, the oldest work loose and fall to
## the floor round him, to be picked up as ever. `grid` keeps them out of walls. Returns how many fell.
func shed(host: Node, keep: int, grid: WorldGrid = null) -> int:
	var in_him: Array = []
	for rec: Dictionary in stuck:
		if rec.get("riding", false) and is_instance_valid(rec.node) and host_of(rec.node) == host:
			in_him.append(rec)
	var n := 0
	var at: Vector3 = (host as Node3D).global_position
	for rec: Dictionary in in_him.slice(0, maxi(0, in_him.size() - keep)):
		var node: Node3D = rec.node
		var a := randf() * TAU
		var p := at + Vector3(cos(a), 0, sin(a)) * randf_range(1.0, 2.4)
		if grid and not grid.is_clear(p.x, p.z, 0.05):
			p = Vector3(at.x, 0, at.z)
		_forget_wobble(node)
		_unpin(rec)
		node.reparent(self, true)
		node.global_position = Vector3(p.x, 0.04, p.z)
		var d := Vector3(cos(a + 1.3), 0.0, sin(a + 1.3))
		node.quaternion = Quaternion(Vector3.BACK, d)
		rec.erase("riding")
		rec.live = false
		rec.at = node.global_position
		n += 1
	return n


## Take a stuck arrow out of play for good (an explosive one going off).
func consume(node: Node3D) -> void:
	for i in range(stuck.size() - 1, -1, -1):
		if stuck[i].node == node:
			_unpin(stuck[i])
			stuck.remove_at(i)
	if is_instance_valid(node):
		_forget_wobble(node)
		node.queue_free()


static func _unpin(rec: Dictionary) -> void:
	if rec.has("pin") and is_instance_valid(rec.pin.ragdoll):
		(rec.pin.ragdoll as Ragdoll).unpin(int(rec.pin.id))
	rec.erase("pin")


## The body an arrow rides in: the Zombie or Ragdoll above it in the tree (null in the world).
static func host_of(node: Node) -> Node:
	var n := node.get_parent()
	while n:
		if n is Zombie or n is Ragdoll:
			return n
		n = n.get_parent()
	return null


## An arrow in a body can be pulled out once the body lies still: dead and not sinking away.
static func host_still(node: Node) -> bool:
	var h := host_of(node)
	if h is Zombie:
		return not (h as Zombie).alive
	if h is Ragdoll:
		return (h as Ragdoll).sinking <= 0.0
	return true


func _forget_wobble(node: Node3D) -> void:
	for k in range(wobbles.size() - 1, -1, -1):
		if wobbles[k].node == node:
			wobbles.remove_at(k)


## Walk over stuck arrows to pull them back into the quiver. Returns how many came back.
func update_pickup(dt: float, pl: Player) -> int:
	var space: int = int(pl.bow.quiver) - pl.ammo if pl.alive else 0
	var reach: float = maxf(float(pl.bow.pickup), pl.glean)
	var got := 0
	for i in range(stuck.size() - 1, -1, -1):
		var rec: Dictionary = stuck[i]
		if rec.get("riding", false):
			# riding in a body part: gone with it, out of reach while it walks or sinks
			if not is_instance_valid(rec.node) or not (rec.node as Node3D).is_inside_tree():
				stuck.remove_at(i)
				continue
			rec.at = (rec.node as Node3D).global_position
			rec.live = not host_still(rec.node)
		if not rec.recoverable or rec.live:
			continue
		var node: Node3D = rec.node
		var p: Vector3 = rec.at
		if space <= 0 or p.y > PICKUP_HEIGHT:
			continue
		var dx := p.x - pl.pos.x
		var dz := p.z - pl.pos.z
		if dx * dx + dz * dz > reach * reach:
			continue
		stuck.remove_at(i)
		_forget_wobble(node)
		_unpin(rec)
		if node.get_parent() != self:
			node.reparent(self, true)
		collecting.append({ "node": node, "t": 0.0, "from": node.position })
		pl.ammo += 1
		space -= 1
		got += 1

	var mm := glints.multimesh
	var n := 0
	for rec in stuck:
		if not rec.recoverable or rec.live:
			continue
		var p: Vector3 = rec.at
		if p.y > PICKUP_HEIGHT:
			continue
		mm.set_instance_transform(n, Transform3D(Basis.IDENTITY, p + Vector3(0, 0.12, 0)))
		n += 1
	mm.visible_instance_count = n
	glint_t += dt
	glint_mat.set_shader_parameter("opacity", (0.7 if pl.ammo < int(pl.bow.quiver) else 0.35) + 0.25 * sin(glint_t * 4.5))

	for i in range(collecting.size() - 1, -1, -1):
		var c: Dictionary = collecting[i]
		c.t += dt * 5.0
		var k := minf(1.0, c.t)
		var e := k * k
		var node: Node3D = c.node
		node.position = (c.from as Vector3).lerp(Vector3(pl.pos.x, 1.2, pl.pos.z), e)
		node.scale = Vector3.ONE * (1.0 - 0.7 * e)
		if k >= 1.0:
			node.queue_free()
			collecting.remove_at(i)
	return got


func clear() -> void:
	for a in flying:
		a.node.queue_free()
		a.trail.queue_free()
		if a.get("glow"):
			a.glow.queue_free()
	for r in stuck:
		_unpin(r)
		if is_instance_valid(r.node):
			r.node.queue_free()
	for c in collecting:
		c.node.queue_free()
	flying.clear()
	stuck.clear()
	wobbles.clear()
	collecting.clear()
