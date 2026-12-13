class_name BladeTrail
extends MeshInstance3D

const LIFE := 0.12
const OPACITY := 0.3

var _strip := ImmediateMesh.new()
var _edges: Array = []


func _init() -> void:
	mesh = _strip
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material_override = BhMat.make(BhMat.info({ "kind": "basic", "color": "#ffffff", "opacity": OPACITY, "blend": "add",
		"depthWrite": false, "flat": false, "side": "double" }), true, false, false, [])


func update(dt: float, edge: Array, color: Color) -> void:
	for e: Dictionary in _edges:
		e.age += dt
	_edges = _edges.filter(func(e: Dictionary) -> bool: return e.age < LIFE)
	if not edge.is_empty():
		_edges.append({ "base": edge[0], "tip": edge[1], "age": 0.0 })
	_strip.clear_surfaces()
	if _edges.size() < 2:
		return
	_strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for e: Dictionary in _edges:
		var k := 1.0 - float(e.age) / LIFE
		_strip.surface_set_color(color * k * k)
		_strip.surface_add_vertex(e.base)
		_strip.surface_add_vertex(e.tip)
	_strip.surface_end()
