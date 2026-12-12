class_name EraWorld
extends RefCounted

enum Look { EDGE, RIM, BREATH }
const LOOK_NAMES := ["A: dithered edge", "B: edge and warm rim", "C: rim and breath"]
const LIGHT_R := 5.5
const FADE_T := 0.4
const GROW := 60.0
const SOLID_AT := 0.5
const BREATH := 0.15
const BREATH_T := 4.0

var grid: WorldGrid
var done := false
var lit := false
var whole := false
var look := Look.RIM
var centre := Vector2.ZERO
var radius := LIGHT_R
var strength := 0.0
var on_present_change := func(_r: Rect2) -> void: pass
var _nodes := {}
var _cols: Array = []
var _map_r := 0.0
var _t := 0.0


func setup(grid_: WorldGrid, nodes: Dictionary, absent: Array) -> EraWorld:
	grid = grid_
	_nodes = nodes
	_map_r = grid.bounds.size.length()
	for c: Dictionary in grid.cols:
		if c.has("source"):
			_cols.append({ "source": c.source, "era": int(c.source.era), "live": c, "rect": rect_of(c.source) })
	for s: Dictionary in absent:
		_cols.append({ "source": s, "era": int(s.era), "live": {}, "rect": rect_of(s) })
	set_look(look)
	ring(centre, radius, 0.0)
	_paint()
	return self


static func rect_of(s: Dictionary) -> Rect2:
	if s.type == "box":
		return Rect2(float(s.min[0]), float(s.min[1]), float(s.max[0]) - float(s.min[0]), float(s.max[1]) - float(s.min[1]))
	var r := float(s.r)
	return Rect2(float(s.pos[0]) - r, float(s.pos[1]) - r, r * 2.0, r * 2.0)


static func _reach(r: Rect2, p: Vector2) -> float:
	return p.distance_to(Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y)))


func update(dt: float, hunter: Vector3) -> void:
	_t += dt
	strength = move_toward(strength, 1.0 if lit or whole else 0.0, dt / FADE_T)
	radius = move_toward(radius, _map_r if whole else LIGHT_R, dt * GROW) if strength > 0.0 else LIGHT_R
	ring(Vector2(hunter.x, hunter.z), radius, strength)


func ring(at: Vector2, r: float, k: float) -> void:
	centre = at
	radius = r
	strength = k
	var drawn := r + (BREATH * sin(TAU * _t / BREATH_T) if look == Look.BREATH else 0.0)
	RenderingServer.global_shader_parameter_set("bh_ring", Vector4(at.x, at.y, drawn, k))
	_settle()


func solid_inside(c: Dictionary) -> bool:
	return strength >= SOLID_AT and _reach(c.rect, centre) < radius


func _settle() -> void:
	for c: Dictionary in _cols:
		_hold(c, Era.shown(c.era, done)[0 if solid_inside(c) else 1] > 0.5)


func _hold(c: Dictionary, want: bool) -> void:
	if want == not (c.live as Dictionary).is_empty():
		return
	if want:
		c.live = grid.add(c.source)
	else:
		grid.remove(c.live)
		c.live = {}


func finish() -> void:
	if done:
		return
	var k := strength
	strength = 0.0
	done = true
	_settle()
	for c: Dictionary in _cols:
		if Era.shown(c.era, false).y != Era.shown(c.era, true).y:
			on_present_change.call(c.rect)
	strength = k
	_settle()
	_paint()


func _paint() -> void:
	for era: int in _nodes:
		var v := Era.shown(era, done)
		for n: GeometryInstance3D in _nodes[era]:
			n.set_instance_shader_parameter("bh_era", v)


func set_look(l: Look) -> void:
	look = l
	RenderingServer.global_shader_parameter_set("bh_ring_rim", 0.0 if l == Look.EDGE else 1.0)


func next_look() -> void:
	set_look(((look + 1) % Look.size()) as Look)


func look_name() -> String:
	return LOOK_NAMES[look]
