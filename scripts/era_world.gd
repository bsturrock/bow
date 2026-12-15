class_name EraWorld
extends RefCounted

const LIGHT_R := 5.5
const FADE_T := 0.4
const CLOSE_T := 0.5
const SMALLEST := 3.0
const BREATH := 0.15
const BREATH_T := 4.0
const PULSE_T := 2.4
const OPENING := 3.5
const STAR_OPENING := 9.0
const EDGE := 0.7
const CLEAR := 0.02
const COLD := Color(0.52, 1.0, 1.52, 0.62)
const CRASH_R := 14.0
const STAR_SEEN_FROM := 16.0
const CAVE_R := 20.2
const SEARCH_STEP := 0.25
const SEARCH_RINGS := 24
const VEIL := { "light_cull_mask": 0, "layers": 0, "stream_paused": true }

var grid: WorldGrid
var done := false
var lit := false
var drawn := false
var reach := LIGHT_R
var anchor := Vector3.INF
var centre := Vector2.ZERO
var radius := 0.0
var floor_y := 0.0
var strength := 0.0
var front := 0.0
var field := 1.0
var crash := Vector2.INF
var beyond := Vector2.ZERO
var beyond_r := 0.0
var cold := COLD
var cave := Rect2()
var cave_open := false
var on_cave := func() -> void: pass
var hidden := {}
var on_present_change := func(_r: Rect2) -> void: pass
var everywhere := false:
	set(on):
		if on == everywhere:
			return
		everywhere = on
		for c: Dictionary in _cols:
			if _stands(c) != (Era.shown(c.era, done).y > 0.5):
				on_present_change.call(c.rect)
var _nodes := {}
var _cols: Array = []
var _cave_cols: Array = []
var _lights: Array = []
var _veiled: Array = []
var _veil_up := true
var _t := 0.0
var _closing := 0.0


func setup(grid_: WorldGrid, nodes: Dictionary, absent: Array) -> EraWorld:
	grid = grid_
	_nodes = nodes
	for c: Dictionary in grid.cols:
		if c.has("source"):
			_record(c.source, c)
	for s: Dictionary in absent:
		_record(s, {})
	ring(Vector2.ZERO, 0.0, 0.0)
	_paint()
	return self


func _record(source: Dictionary, live: Dictionary) -> Dictionary:
	var c := { "source": source, "era": int(source.era), "live": live, "rect": rect_of(source) }
	(_cave_cols if cave.has_point((c.rect as Rect2).get_center()) else _cols).append(c)
	return c


func stand(source: Dictionary) -> Dictionary:
	var c := _record(source, {})
	var in_the_past := cave_open if _cave_cols.has(c) else _past_within(c.rect)
	_hold(c, _shown_in(c, in_the_past))
	return c


func fall(record: Dictionary) -> void:
	_hold(record, false)
	_cave_cols.erase(record)
	_cols.erase(record)


func add_light(node: Light3D, era: int, at := Vector2.INF, area := "") -> void:
	_lights.append({ "node": node, "era": era, "at": Vector2(node.position.x, node.position.z) if at == Vector2.INF else at, "area": area })
	_settle()


func add_node(node: GeometryInstance3D, era: int) -> void:
	if not _nodes.has(era):
		_nodes[era] = []
	_nodes[era].append(node)
	node.set_instance_shader_parameter("bh_era", Era.shown(era, done))


func add_thing(root: Node3D, era: int) -> void:
	for n: Node in [root] + root.find_children("*", "Node3D", true, false):
		if n is GeometryInstance3D and _dissolves(n as GeometryInstance3D):
			add_node(n as GeometryInstance3D, era)
		elif VEIL.has(_veil_of(n)):
			_veiled.append({ "node": n, "era": era, "by": _veil_of(n), "shown": n.get(_veil_of(n)), "hidden": false })


static func _dissolves(n: GeometryInstance3D) -> bool:
	var m := n.material_override as ShaderMaterial
	return m != null and m.shader != null and m.shader.code.contains("bh_era_drawn(bh_era")


static func _veil_of(n: Node) -> String:
	if n is Light3D:
		return "light_cull_mask"
	if n is GeometryInstance3D:
		return "layers"
	return "stream_paused" if n is AudioStreamPlayer3D else ""


func _veil() -> void:
	if strength <= 0.0 and not _veil_up:
		return
	_veil_up = strength > 0.0
	for v: Dictionary in _veiled:
		if not is_instance_valid(v.node) or not (v.node as Node3D).is_inside_tree():
			continue
		var at := (v.node as Node3D).global_position
		if v.node is MeshInstance3D:
			at = (v.node as MeshInstance3D).global_transform * (v.node as MeshInstance3D).get_aabb().get_center()
		var hide := not drawn_at(int(v.era), Vector2(at.x, at.z))
		if hide != bool(v.hidden) or (hide and v.by == "stream_paused"):
			v.hidden = hide
			(v.node as Node).set(String(v.by), VEIL[v.by] if hide else v.shown)


static func rect_of(s: Dictionary) -> Rect2:
	if s.type == "box":
		return Rect2(float(s.min[0]), float(s.min[1]), float(s.max[0]) - float(s.min[0]), float(s.max[1]) - float(s.min[1]))
	var r := float(s.r)
	return Rect2(float(s.pos[0]) - r, float(s.pos[1]) - r, r * 2.0, r * 2.0)


static func gap_to(r: Rect2, p: Vector2) -> float:
	return p.distance_to(Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y)))


func update(dt: float, at: Vector3) -> void:
	_t += dt
	var c := at if anchor == Vector3.INF else anchor
	floor_y = c.y
	_open_beyond(dt, Vector2(c.x, c.z))
	if lit:
		_closing = 0.0
		strength = move_toward(strength, 1.0, dt / FADE_T)
		radius = reach if drawn else minf(reach, radius + dt * OPENING)
	else:
		_close(dt)
	ring(Vector2(c.x, c.z), radius, strength)


func _open_beyond(dt: float, at: Vector2) -> void:
	var full := 0.0
	if lit and cave_open and not drawn:
		beyond = cave.get_center()
		full = CAVE_R
	elif lit and at.distance_to(crash) < STAR_SEEN_FROM:
		beyond = crash
		full = CRASH_R
	beyond_r = move_toward(beyond_r, full, dt * (STAR_OPENING if full > 0.0 else CAVE_R / CLOSE_T))


func _close(dt: float) -> void:
	if _closing == 0.0:
		_closing = maxf(radius, SMALLEST) / CLOSE_T
	radius = move_toward(radius, 0.0, dt * _closing)
	if radius <= 0.0:
		strength = 0.0


func ring(at: Vector2, r: float, k: float) -> void:
	centre = at
	radius = r
	strength = k
	RenderingServer.global_shader_parameter_set("bh_ring", Vector4(at.x, at.y, _drawn_radius(), k * field))
	RenderingServer.global_shader_parameter_set("bh_ring_pulse", pulse())
	RenderingServer.global_shader_parameter_set("bh_ring_floor", floor_y)
	RenderingServer.global_shader_parameter_set("bh_ring_front", front)
	RenderingServer.global_shader_parameter_set("bh_cold", Vector4(cold.r, cold.g, cold.b, cold.a))
	RenderingServer.global_shader_parameter_set("bh_crash", Vector4(beyond.x, beyond.y, beyond_r, 0.0) if beyond_r > 0.0 else Vector4.ZERO)
	var moved := _settle()
	if everywhere:
		for rect: Rect2 in moved:
			on_present_change.call(rect)
	_turn_cave()
	_veil()


func _turn_cave() -> void:
	if _cave_shown() == cave_open:
		return
	cave_open = not cave_open
	_settle_cave()
	on_cave.call()


func _cave_shown() -> bool:
	return strength > 0.0 and radius > 0.0 and cave.has_point(centre)


func _settle_cave() -> void:
	for c: Dictionary in _cave_cols:
		_hold(c, _shown_in(c, cave_open))


func cave_whole() -> bool:
	var middle := cave.get_center()
	var corner := cave.size.length() / 2.0
	return middle.distance_to(centre) + corner < radius or middle.distance_to(beyond) + corner < beyond_r


func _drawn_radius() -> float:
	return minf(radius, 2.0 * radius - EDGE) + BREATH * sin(TAU * _t / BREATH_T) * minf(radius, 1.0)


func thaw(k: float) -> void:
	cold.a = COLD.a * (1.0 - k)


func pulse() -> float:
	return fposmod(_t / PULSE_T, 1.0)


func farthest(from: Vector2) -> float:
	var b := grid.bounds
	var out := 0.0
	for corner: Vector2 in [b.position, b.end, Vector2(b.position.x, b.end.y), Vector2(b.end.x, b.position.y)]:
		out = maxf(out, from.distance_to(corner))
	return out


func _past_within(r: Rect2) -> bool:
	return gap_to(r, centre) < radius


func lit_at(p: Vector2) -> bool:
	return _past_within(Rect2(p, Vector2.ZERO)) or (strength > 0.0 and p.distance_to(beyond) < beyond_r) or (cave_open and cave.has_point(p))


func touches(p: Vector2, r: float) -> bool:
	return p.distance_to(centre) < radius + r or p.distance_to(beyond) < beyond_r + r or (cave_open and cave.has_point(p))


static func shows(era: EraWorld, tag: int, p: Vector2) -> bool:
	return era == null or era.drawn_at(tag, p)


func drawn_at(tag: int, p: Vector2) -> bool:
	return Era.shown(tag, done)[0 if lit_at(p) else 1] > 0.5


func pace_at(p: Vector3) -> float:
	return Player.WALK if lit_at(Vector2(p.x, p.z)) else INF


func ground_of_the_dead(work: Callable) -> void:
	if everywhere:
		work.call()
	else:
		present(work)


func present(work: Callable) -> void:
	_settle(false)
	work.call()
	_settle()


func unstuck(p: Vector3, r: float) -> Vector3:
	for c: Dictionary in _cols + _cave_cols:
		if not _stands(c) or _gap(c, Vector2(p.x, p.z)) >= r - CLEAR:
			continue
		var rc: Rect2 = c.rect
		var outs := [Vector3(rc.position.x - r - CLEAR, p.y, p.z), Vector3(rc.end.x + r + CLEAR, p.y, p.z),
			Vector3(p.x, p.y, rc.position.y - r - CLEAR), Vector3(p.x, p.y, rc.end.y + r + CLEAR)]
		outs.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_to(p) < b.distance_to(p))
		for o: Vector3 in outs:
			if grid.is_clear(o.x, o.z, r) and _same_side(p, o):
				return o
		return _nearest_clear(p, r)
	return p


func _nearest_clear(p: Vector3, r: float) -> Vector3:
	for k in range(1, SEARCH_RINGS + 1):
		var n := 8 * k
		for i in n:
			var o := p + Vector3(cos(TAU * i / n), 0.0, sin(TAU * i / n)) * (k * SEARCH_STEP)
			if grid.is_clear(o.x, o.z, r) and _same_side(p, o):
				return o
	return p


func _same_side(a: Vector3, b: Vector3) -> bool:
	return cave.has_point(Vector2(a.x, a.z)) == cave.has_point(Vector2(b.x, b.z))


static func _gap(c: Dictionary, p: Vector2) -> float:
	if c.source.type == "circle":
		return p.distance_to((c.rect as Rect2).get_center()) - float(c.source.r)
	return gap_to(c.rect, p)


func _shown_in(dated: Dictionary, in_the_past: bool) -> bool:
	return Era.shown(int(dated.era), done)[0 if in_the_past else 1] > 0.5


func _settle(burning := true) -> Array[Rect2]:
	var moved: Array[Rect2] = []
	for c: Dictionary in _cols:
		if _hold(c, _shown_in(c, burning and _past_within(c.rect))):
			moved.append(c.rect)
	for l: Dictionary in _lights:
		(l.node as Light3D).visible = not hidden.has(l.area) and _shown_in(l, burning and lit_at(l.at))
	return moved


static func _stands(c: Dictionary) -> bool:
	return not (c.live as Dictionary).is_empty()


func _hold(c: Dictionary, want: bool) -> bool:
	if want == _stands(c):
		return false
	if want:
		c.live = grid.add(c.source)
	else:
		grid.remove(c.live)
		c.live = {}
	return true


func finish() -> void:
	if done:
		return
	done = true
	_settle(false)
	for c: Dictionary in _cols:
		if Era.shown(c.era, false).y != Era.shown(c.era, true).y:
			on_present_change.call(c.rect)
	_settle()
	_settle_cave()
	_paint()


func _paint() -> void:
	for era: int in _nodes:
		var v := Era.shown(era, done)
		for n: Variant in _nodes[era]:
			if is_instance_valid(n):
				(n as GeometryInstance3D).set_instance_shader_parameter("bh_era", v)
