extends RefCounted

func test_ray_hits_box_face() -> String:
	var g := WorldGrid.new([{ "type": "box", "min": [0.0, 0.0], "max": [1.0, 1.0], "h": 2.0, "kind": "building" }])
	var h := g.ray_segment(Vector3(-2, 1, 0.5), Vector3(2, 1, 0.5))
	if h.is_empty():
		return "no hit"
	if absf(h.point.x) > 1e-4:
		return "hit at %s" % h.point
	if h.normal != Vector3(-1, 0, 0):
		return "normal %s" % h.normal
	return ""


func test_ray_hits_box_z_face() -> String:
	var g := WorldGrid.new([{ "type": "box", "min": [0.0, 0.0], "max": [1.0, 1.0], "h": 2.0, "kind": "building" }])
	var h := g.ray_segment(Vector3(0.5, 1, 3), Vector3(0.5, 1, -3))
	if h.is_empty():
		return "no hit"
	if absf(h.point.z - 1.0) > 1e-4 or h.normal != Vector3(0, 0, 1):
		return "hit %s normal %s" % [h.point, h.normal]
	return ""


func test_ray_passes_over_low_box() -> String:
	var g := WorldGrid.new([{ "type": "box", "min": [0.0, 0.0], "max": [1.0, 1.0], "h": 0.5, "kind": "prop" }])
	return "" if g.ray_segment(Vector3(-2, 1, 0.5), Vector3(2, 1, 0.5)).is_empty() else "hit a 0.5 m box at 1 m"


func test_ray_stops_short() -> String:
	var g := WorldGrid.new([{ "type": "box", "min": [0.0, 0.0], "max": [1.0, 1.0], "h": 2.0, "kind": "building" }])
	return "" if g.ray_segment(Vector3(-3, 1, 0.5), Vector3(-1, 1, 0.5)).is_empty() else "segment hit past its end"


func test_ray_hits_circle() -> String:
	var g := WorldGrid.new([{ "type": "circle", "pos": [0.0, 0.0], "r": 0.5, "h": 5.0, "kind": "tree" }])
	var h := g.ray_segment(Vector3(-3, 1, 0), Vector3(3, 1, 0))
	if h.is_empty() or absf(h.point.x + 0.5) > 1e-3:
		return "circle miss %s" % h
	if h.normal.distance_to(Vector3(-1, 0, 0)) > 1e-3:
		return "normal %s" % h.normal
	return ""


func test_ray_skips_no_ray() -> String:
	var g := WorldGrid.new([{ "type": "box", "min": [0.0, 0.0], "max": [1.0, 1.0], "h": 6.0, "kind": "tree", "noRay": true }])
	return "" if g.ray_segment(Vector3(-2, 1, 0.5), Vector3(2, 1, 0.5)).is_empty() else "hit a noRay box"


func test_resolve_pushes_out() -> String:
	var g := WorldGrid.new([{ "type": "box", "min": [0.0, 0.0], "max": [1.0, 1.0], "h": 2.0, "kind": "building" }])
	var p := g.resolve(Vector3(-0.2, 0, 0.5), 0.4)
	return "" if absf(p.x + 0.4) < 1e-4 else "resolved to %s" % p


func test_resolve_circle() -> String:
	var g := WorldGrid.new([{ "type": "circle", "pos": [0.0, 0.0], "r": 0.5, "h": 5.0, "kind": "tree" }])
	var p := g.resolve(Vector3(0.6, 0, 0), 0.4)
	return "" if absf(p.x - 0.9) < 1e-4 else "resolved to %s" % p


func test_surface_tags() -> String:
	var g := WorldGrid.new([
		{ "type": "box", "min": [0.0, 0.0], "max": [1.0, 1.0], "h": 2.0, "kind": "building" },
		{ "type": "box", "min": [5.0, 0.0], "max": [6.0, 1.0], "h": 2.0, "kind": "rock" },
		{ "type": "box", "min": [9.0, 0.0], "max": [10.0, 1.0], "h": 2.0, "kind": "building", "surface": "stone" },
	])
	var got: Array = []
	for c in g.cols:
		got.append(g.surface(c))
	return "" if got == ["wood", "stone", "stone"] else "surfaces %s" % [got]
