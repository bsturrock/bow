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
const FAN := 0.21               # SPLINTERSHOT's fan, rad edge to edge: 6° either side (the web's 10° was too wide)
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
		"pierce": int(shot.get("pierce", 0)), "ignore": [], "age": 0.0, "travel": 0.0, "bounces": 0, "recoverable": recoverable,
		"v0": float(shot.speed), "since": 0.0,
		"explosive": bool(shot.get("explosive", false)),
		"burn": bool(shot.get("burn", false)), "chill": bool(shot.get("chill", false)), "shock": bool(shot.get("shock", false)),
		"beam": bool(shot.get("beam", false)),
		"acid": bool(shot.get("acid", false)),
	}
	if a.beam:
		# RIFT: no shaft, just light: a long bright beam with a hot core
		(a.node as Node3D).visible = false
		trail.mesh = beam_mesh
		trail.material_override = _glow_mat(Color(String(shot.get("color", "#c77dff"))), 0.85)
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
func volley(origin: Vector3, dir: Vector3, shot: Dictionary, aim := Callable()) -> Dictionary:
	var n := maxi(1, int(shot.get("shots", 1)))
	var mid := (n - 1) >> 1
	var out := {}
	for k in n:
		var d := dir.rotated(Vector3.UP, (float(k) / (n - 1) - 0.5) * FAN) if n > 1 else dir
		if aim.is_valid():
			d = aim.call(d, k == mid)
		var a := fire(origin, d, shot, k == mid)
		if k == mid:
			out = a
	return out


## A powered bow's arrow in flight (user: "the arrows get the same glow? No particles"): a skin of light over
## the shaft in its powers' colours mixed, the head brighter in the newest's. Gone when it lands. null: plain.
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
## what speed it has left, and never longer than it has flown since launch or its last bounce (user: arrows
## off stone "become very long and look unrealistic": the streak used to keep its full length, flipped the
## new way, behind an arrow going a third as fast).
static func trail_len(a: Dictionary) -> float:
	if a.get("beam", false):
		return BEAM_LEN
	var k := minf(1.0, (a.vel as Vector3).length() / maxf(1.0, float(a.v0)))
	return (1.5 + 4.0 * a.power * a.power) * k * k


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
		if a.beam:
			pass   # light: no arc, never runs out of steam
		elif a.travel > a.range:
			# out of steam: bleeds speed and drops out of the air
			var k := exp(-dt * 1.6)
			v.x *= k
			v.z *= k
			v.y -= GRAVITY * 6.0 * dt
		else:
			v.y -= GRAVITY * dt
		a.vel = v
		var stp := v * dt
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
			_orient(a)
			continue

		if best.kind == "flesh":
			var hit: Dictionary = best.hit
			var res: String = on_flesh.call(a, hit, dir) if on_flesh.is_valid() else "stick"
			events.append({ "kind": res, "surface": "flesh", "point": best.point, "on": "flesh", "target": hit.target,
				"part": hit.part, "power": a.power, "node": a.node })
			if res == "pierce" or res == "pass":
				# straight through: on to whatever is behind, minus this body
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
				_beam_end(i, best.point)
				continue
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
			# light against the world: it ends there, scorching (no arrow to stick)
			var surf0: String = floor_surface.call(best.point) if best.kind == "ground" else grid.surface(best.collider)
			events.append({ "kind": "bounce", "surface": surf0, "point": best.point, "on": "world" })
			_beam_end(i, best.point)
		elif (best.kind == "rock" or best.kind == "stone") and not a.explosive:
			a.bounces += 1
			var n: Vector3 = best.normal
			v = (v - 2.0 * v.dot(n) * n) * 0.3
			v.y += 2.0
			a.vel = v
			a.pos = best.point + n * 0.05
			a.since = 0.0   # its streak starts again the new way
			events.append({ "kind": "bounce", "surface": "stone", "point": best.point, "on": "world" })
			if a.bounces > 2:
				_kill(i, true)
			else:
				_orient(a)
		else:
			var ground: bool = best.kind == "ground"
			var depth: float = 0.22 + 0.25 * a.power if ground else 0.16 + 0.22 * a.power
			if not ground and (best.kind == "rock" or best.kind == "stone"):
				depth = 0.06  # an explosive head lodges in a crack, it doesn't sink in
			var rec := _stick_to(a, best.point, dir, depth)
			var surf: String = floor_surface.call(best.point) if ground else grid.surface(best.collider)
			events.append({ "kind": "stick", "surface": surf, "point": best.point, "on": "ground" if ground else "world",
				"node": a.node })
			_kill(i, false)
			if on_land.is_valid():
				on_land.call(rec, a, surf)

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


func _beam_end(i: int, point: Vector3) -> void:
	if on_beam_end.is_valid():
		var m := flying[i].trail.material_override as StandardMaterial3D
		on_beam_end.call(point, Color(m.albedo_color, 1.0) if m else Color("#c77dff"))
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
	var reach: float = maxf(float(pl.bow.pickup), pl.glean)   # The Gleaning: they fly back from further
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

	# glints on every arrow still out there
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

	# collected arrows zip to the hunter's hip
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
