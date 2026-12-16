class_name MapBuilder
extends RefCounted

const WALL_T := 0.3
const PATH_LIFT := 0.012
const PATH_ZFIGHT_STEP := 0.006
const WATER_H := 0.6
const RAILING_H := 2.2
const GATE_H := 2.6
const NEAR_GATE := 3.0
const FOREST_GROUND := "#1b2a1e"
const BLOCKED := ["#", "~", "=", ","]
const SMITHY_DOOR := 101
const SHED_DOOR := 103
const KEEPER_DOOR := 102
const BRICKS := 105
const LAB_DOOR := 121
const LAB_CAGE := 122
const TOMB_DOOR := 120
const CELL_DOOR := 104
const GIBBET_POST := 2.8
const WELL_WINDLASS_Y := 1.75
const TROUGH := Rect2(-2.0, 24.6, 2.2, 0.7)

var layout: MapLayout
var colliders: Array = []
var era_colliders: Array = []
var occluders := {}
var roofs := {}
var trees: Array = []
var spawns: Array = []
var lights: Array = []
var gates: Array = []
var pieces: Array = []
var homes := {}
var carve: Array = []
var lairs: Array = []
var silt: Array = []
var trails: Array = []
var trail_cuts: Array = []
const TRAIL_GAP := 15.0
const TRAIL_DEEP := 3.4
const TRAIL_W := 2.4
const EMBER := "#ff5a1e"
var quest := {}
var underfoot: Array = []
var _late_lights: Array = []
var _late_gates: Array = []
var rng := RandomNumberGenerator.new()
var _grass_rng := RandomNumberGenerator.new()


static func build(l: MapLayout, seed_ := 7) -> MapBuilder:
	var b := MapBuilder.new()
	b.layout = l
	b.rng.seed = seed_
	b._grass_rng.seed = seed_ + 1
	for d: Dictionary in l.data.get("dressing", []):
		if d.kind == "jetty":
			b.carve.append(_floats(d.rect))
	b._plan_trails()
	b._tiles()
	b._paths()
	b._borders()
	b._crown_wall()
	b._bog_dress()
	b._water_dress()
	b._shore_dress()
	for key: String in l.buildings:
		b._building(key)
	b._lift()
	b._cellar()
	b._upstairs()
	b._offerings()
	b._monk_statues()
	LabDress.items(b)
	b._dressing()
	ShoreDress.dress(b)
	CampDress.dress(b)
	GraveDress.dress(b)
	VillageDress.dress(b)
	LanternDress.dress(b)
	PastDress.dress(b)
	LairDress.dress(b)
	WaterDress.dress(b)
	BogDress.dress(b)
	b._crafting()
	MacheteDress.dress(b)
	b.in_era(Era.PRESENT, b._power)
	b._mill()
	WeirDress.dress(b)
	b._forest_edge()
	b._ruins_in_the_present()
	b._sixty_years_younger()
	b._gates()
	b._lights()
	b._the_lab_is_this_summers()
	var grid := b.full_grid()
	b._spawns(grid)
	b._homes(grid)
	return b


func world() -> Dictionary:
	var r := layout.bounds()
	return { "box": { "x0": r.position.x, "x1": r.end.x, "z0": r.position.y, "z1": r.end.y },
		"colliders": colliders, "era_colliders": era_colliders, "occluders": occluders, "roofs": roofs, "trees": trees,
		"spawns": spawns, "lights": lights }


func full_grid() -> WorldGrid:
	var all: Array = colliders.duplicate()
	for g: Dictionary in gates:
		all.append(g.collider)
	var grid := WorldGrid.new(all)
	grid.bounds = layout.bounds()
	return grid


static func _floats(a: Array) -> Array:
	return a.map(func(v: Variant) -> float: return float(v))


func box(r: Array, h: float, kind: String, extra := {}) -> Dictionary:
	var c := { "type": "box", "min": [minf(r[0], r[2]), minf(r[1], r[3])], "max": [maxf(r[0], r[2]), maxf(r[1], r[3])],
		"h": h, "kind": kind }
	c.merge(extra)
	if trace:
		var s := get_stack()
		c.src = "%s:%d" % [String(s[1].source).get_file(), int(s[1].line)] if s.size() > 1 else ""
	_collide(c)
	return c


func _collide(c: Dictionary) -> void:
	(colliders if Era.in_present(c) else era_colliders).append(c)


func in_era(tag: int, build: Callable) -> void:
	var from_piece := pieces.size()
	var from_collider := colliders.size()
	var from_era := era_colliders.size()
	var had_roofs := roofs.keys()
	var had_occluders := occluders.keys()
	var from_light := lights.size()
	var from_late_light := _late_lights.size()
	var from_journal := (quest.get("journals", []) as Array).size()
	var had_gates := gates.size() + _late_gates.size()
	build.call()
	assert(gates.size() + _late_gates.size() == had_gates, "gates have no era")
	for l: Dictionary in lights.slice(from_light) + _late_lights.slice(from_late_light):
		if not l.has("era"):
			l.era = tag
	for p: Dictionary in pieces.slice(from_piece) + (quest.get("journals", []) as Array).slice(from_journal):
		if not p.has("era"):
			p.era = tag
	var made: Array = colliders.slice(from_collider) + era_colliders.slice(from_era)
	colliders.resize(from_collider)
	era_colliders.resize(from_era)
	for c: Dictionary in made:
		if not c.has("era"):
			c.era = tag
		_collide(c)
	for id: String in roofs:
		if not had_roofs.has(id) and not roofs[id].has("era"):
			roofs[id].era = tag
	for id: String in occluders:
		if not had_occluders.has(id) and not occluders[id].has("era"):
			occluders[id].era = tag


func for_quest(name: String, make: Callable) -> Variant:
	var from_piece := pieces.size()
	var from_collider := colliders.size()
	var spot: Variant = make.call()
	for made: Dictionary in pieces.slice(from_piece) + colliders.slice(from_collider):
		made.quest = name
	return spot


static var trace := false


func circle(x: float, z: float, r: float, h: float, kind: String, extra := {}) -> Dictionary:
	var c := { "type": "circle", "pos": [x, z], "r": r, "h": h, "kind": kind }
	c.merge(extra)
	if trace:
		var s := get_stack()
		c.src = "%s:%d" % [String(s[1].source).get_file(), int(s[1].line)] if s.size() > 1 else ""
	_collide(c)
	return c


func piece(kind: String, group: String, r: Array, h: float, color: String, y0 := 0.0, extra := {}) -> void:
	var p := { "kind": kind, "group": group, "rect": r, "h": h, "color": color, "y0": y0 }
	p.merge(extra)
	pieces.append(p)


func flame(group: String, at: Vector3, r: float, h: float, fire := at) -> void:
	pieces.append({ "kind": "flame", "group": group, "burn": "flame", "fire": fire, "at": [at.x, at.z], "r": r, "h": h, "color": Lamp.GLOW, "y0": at.y })


func coals(group: String, r: Array, h: float, y0: float, fire: Vector3) -> void:
	piece("glow", group, r, h, EMBER, y0, { "burn": "coals", "fire": fire })


func pane(group: String, foot: Vector3, half: float, h: float) -> void:
	piece("glow", group, [foot.x - half, foot.z - half, foot.x + half, foot.z + half], h, Lamp.GLOW, foot.y, { "burn": "pane", "fire": foot })


func obox(group: String, at: Vector3, size: Vector3, rot: Vector3, color: String, extra := {}) -> void:
	if size.y <= 0.02 and at.y < 0.03 and absf(rot.x) < 0.01 and absf(rot.z) < 0.01:
		at.y += float(absi(hash(Vector2i(roundi(at.x * 100.0), roundi(at.z * 100.0)))) % 41) * 0.0001
	var p := { "kind": "obox", "group": group, "at": [at.x, at.y, at.z], "size": [size.x, size.y, size.z],
		"rot": [rot.x, rot.y, rot.z], "y0": 0.0, "h": size.y, "color": color }
	p.merge(extra)
	if trace:
		var st := get_stack()
		var up: Dictionary = st[1] if st.size() > 1 and String(st[1].function) not in ["_ob", "_pose", "put"] else (st[2] if st.size() > 2 else {})
		p.src = "%s:%d %s" % [String(up.get("source", "")).get_file(), int(up.get("line", 0)), up.get("function", "")]
	pieces.append(p)


func model(group: String, name: String, at: Vector3, rot := Vector3.ZERO, scale := Vector3.ONE, color := "") -> void:
	pieces.append({ "kind": "model", "group": group, "name": name, "at": [at.x, at.y, at.z], "rot": [rot.x, rot.y, rot.z],
		"scale": [scale.x, scale.y, scale.z], "color": color, "y0": at.y, "h": 0.0 })


func b_style(style: String) -> void:
	pieces[-1].style = style


func round_piece(kind: String, group: String, x: float, z: float, r: float, h: float, color: String) -> void:
	pieces.append({ "kind": kind, "group": group, "at": [x, z], "r": r, "h": h, "color": color, "y0": 0.0 })


static func cut(r: Array, cuts: Array) -> Array:
	var out: Array = [r]
	for c: Array in cuts:
		var next: Array = []
		for a: Array in out:
			if c[0] >= a[2] or c[2] <= a[0] or c[1] >= a[3] or c[3] <= a[1]:
				next.append(a)
				continue
			if c[1] > a[1]:
				next.append([a[0], a[1], a[2], c[1]])
			if c[3] < a[3]:
				next.append([a[0], c[3], a[2], a[3]])
			var z0 := maxf(a[1], c[1])
			var z1 := minf(a[3], c[3])
			if c[0] > a[0]:
				next.append([a[0], z0, c[0], z1])
			if c[2] < a[2]:
				next.append([c[2], z0, a[2], z1])
		out = next
	return out


static func grid_cells(d: Dictionary) -> Array:
	var r: Array = d.rect
	var skip := {}
	for p: Array in d.get("skip", []):
		skip[Vector2(float(p[0]), float(p[1]))] = true
	var out: Array = []
	var z := float(r[1])
	while z < float(r[3]):
		var x := float(r[0])
		while x < float(r[2]):
			if not skip.has(Vector2(x, z)):
				out.append(Vector2(x, z))
			x += float(d.step[0])
		z += float(d.step[1])
	return out


func _gate_cuts() -> Array:
	var out: Array = []
	for g: Dictionary in layout.gates:
		var p: Vector2 = g.at
		var hw: float = g.width / 2.0
		out.append([p.x - hw, p.y - 2.0, p.x + hw, p.y + 2.0] if g.axis == "x" else [p.x - 2.0, p.y - hw, p.x + 2.0, p.y + hw])
	return out


func _tiles() -> void:
	var l := layout
	for j in l.h:
		var i := 0
		while i < l.w:
			var c := l.tile(i, j)
			var k := i
			while k < l.w and l.tile(k, j) == c:
				k += 1
			var t := l.tile_rect(i, j)
			var r := [t.position.x, t.position.y, t.position.x + (k - i) * l.cell, t.end.y]
			match c:
				MapLayout.FOREST:
					for rc: Array in cut(r, trail_cuts):
						box(rc, 6.0, "tree", { "noRay": true })
					piece("ground", "forest", r, 0.0, FOREST_GROUND)
				MapLayout.LAKE, MapLayout.WATER, MapLayout.BOG:
					var kind := "bog" if c == MapLayout.BOG else ("lake" if c == MapLayout.LAKE else "river")
					for rc: Array in cut(r, carve):
						box(rc, WATER_H, "water", { "noRay": true, "noPhysics": true, "surface": kind })
					piece("water", kind, r, 0.0, "")
				_:
					if l.is_area(c) and l.areas[c].kind == "outdoor":
						_ground(c, r)
			i = k


func _ground(area: String, r: Array) -> void:
	if _pits.is_empty():
		_pits = [[]]
		for key: String in layout.buildings:
			var b: Dictionary = layout.buildings[key]
			if b.has("pit"):
				var o := MapLayout._v2(b.at)
				_pits.append([o.x + float(b.pit[0]), o.y + float(b.pit[1]), o.x + float(b.pit[2]), o.y + float(b.pit[3])])
	var a: Dictionary = layout.areas[area]
	var floor: Array = a.get("floor", [a.color])
	var grass: Array = a.get("grass", [])
	var x: float = r[0]
	while x < r[2] - 0.01:
		var z: float = r[1]
		while z < r[3] - 0.01:
			var k := absi(int(hash(Vector2i(int(x * 2.0), int(z * 2.0))))) % floor.size()
			if _in_pit(x + 1.0, z + 1.0):
				z += 2.0
				continue
			piece("ground", area, [x, z, x + 2.0, z + 2.0], 0.0, String(floor[k]))
			if not grass.is_empty():
				_grass(area, grass, x, z)
			z += 2.0
		x += 2.0


const FAR_FROM_PATH := 6.0


func _grass(area: String, grass: Array, x: float, z: float) -> void:
	var g := _grass_rng
	var mid := Vector2(x + 1.0, z + 1.0)
	var mid_d := path_dist(mid.x, mid.y)
	for c in 4:
		var cx := x + (c % 2) + g.randf_range(0.1, 0.9)
		var cz := z + floorf(c / 2.0) + g.randf_range(0.1, 0.9)
		var d := mid_d if mid_d > FAR_FROM_PATH else path_dist(cx, cz)
		if d > 1.6 and g.randf() < Ground.grass_chance(cx, cz, d):
			var clump := g.randf() < 0.12 * Ground.lush(cx, cz)
			pieces.append({ "kind": "tuft", "group": area, "at": [cx, cz], "r": g.randf_range(0.14, 0.26) * (1.4 if clump else 1.0),
				"h": g.randf_range(0.5, 0.75) if clump else g.randf_range(0.2, 0.45), "color": grass[g.randi() % grass.size()], "y0": 0.0 })
	if Ground.lush(mid.x, mid.y) > 0.6 and mid_d > Ground.TALL_CLEAR and g.randf() < Ground.TALL_PATCH_CHANCE:
		_tall_patch(area, grass, mid, g.randf_range(1.0, 1.9))


func _tall_patch(area: String, grass: Array, c: Vector2, rad: float) -> void:
	var g := _grass_rng
	var n := int(rad * rad * 9.0)
	for k in n:
		var p := c + Vector2.from_angle(g.randf() * TAU) * rad * sqrt(g.randf())
		if layout.area_at(p.x, p.y) != area or _in_pit(p.x, p.y) or path_dist(p.x, p.y) < Ground.TALL_CLEAR - 0.6:
			continue
		var edge := 1.0 - p.distance_to(c) / rad
		pieces.append({ "kind": "tuft", "group": area, "at": [p.x, p.y], "r": g.randf_range(0.16, 0.28), "tall": true,
			"h": lerpf(0.95, 1.25, edge) * g.randf_range(0.85, 1.0), "color": grass[g.randi() % grass.size()], "y0": 0.0 })


var _pits: Array = []


func _in_pit(x: float, z: float) -> bool:
	for r: Array in _pits:
		if not r.is_empty() and x > float(r[0]) and x < float(r[2]) and z > float(r[1]) and z < float(r[3]):
			return true
	return false


func route_point_in(key: String) -> Array:
	var route: Array = layout.data.get("route", [])
	for i in range(route.size() - 1):
		var m := (Vector2(float(route[i][0]), float(route[i][1])) + Vector2(float(route[i + 1][0]), float(route[i + 1][1]))) / 2.0
		if layout.area_at(m.x, m.y) == key:
			return [m.x, m.y]
	return []


const PATH_CLEAR := 1.5


func rect_path_dist(r: Array) -> float:
	var best := INF
	for i in 5:
		for j in 5:
			best = minf(best, path_dist(lerpf(float(r[0]), float(r[2]), i / 4.0), lerpf(float(r[1]), float(r[3]), j / 4.0)))
	return best


func off_path(p: Vector2, clear: float) -> Vector2:
	var route: Array = layout.data.get("route", [])
	var best := INF
	var near := p
	var along := Vector2.RIGHT
	for i in range(route.size() - 1):
		var a := Vector2(float(route[i][0]), float(route[i][1]))
		var b := Vector2(float(route[i + 1][0]), float(route[i + 1][1]))
		var q := Geometry2D.get_closest_point_to_segment(p, a, b)
		if q.distance_to(p) < best:
			best = q.distance_to(p)
			near = q
			along = (b - a).normalized()
	if best >= clear:
		return p
	var out := (p - near).normalized() if best > 0.01 else along.orthogonal()
	return near + out * clear


func path_dist(x: float, z: float) -> float:
	var route: Array = layout.data.get("route", [])
	var best := INF
	for i in range(route.size() - 1):
		var a := Vector2(float(route[i][0]), float(route[i][1]))
		var b := Vector2(float(route[i + 1][0]), float(route[i + 1][1]))
		best = minf(best, Geometry2D.get_closest_point_to_segment(Vector2(x, z), a, b).distance_to(Vector2(x, z)))
	return best


func _paths() -> void:
	var route: Array = layout.data.get("route", [])
	var cols: Array = layout.data.get("path_color", ["#5a4a34"])
	for i in range(route.size() - 1):
		var a := Vector2(float(route[i][0]), float(route[i][1]))
		var b := Vector2(float(route[i + 1][0]), float(route[i + 1][1]))
		var mid := (a + b) / 2.0
		var area := layout.area_at(mid.x, mid.y)
		if area == "" or layout.areas[area].kind != "outdoor":
			continue
		for d: Dictionary in layout.data.get("dressing", []):
			if d.kind == "campfire":
				var f := Vector2(float(d.at[0]), float(d.at[1]))
				var stop := float(d.get("r", 0.7)) + 1.4
				if a.distance_to(f) < stop:
					a = a.move_toward(b, stop - a.distance_to(f))
				if b.distance_to(f) < stop:
					b = b.move_toward(a, stop - b.distance_to(f))
		pieces.append({ "kind": "path", "group": area, "a": [a.x, a.y], "b": [b.x, b.y], "w": 2.2,
			"color": cols[i % cols.size()], "h": 0.0, "y0": PATH_LIFT + PATH_ZFIGHT_STEP * (i % 2) })


func _borders() -> void:
	var l := layout
	var gate_cuts := _gate_cuts()
	for j in l.h:
		for i in l.w:
			var a := l.tile(i, j)
			for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
				var b := l.tile(i + d.x, j + d.y)
				if a == b:
					continue
				var kind := l.border(a, b)
				if kind == "":
					continue
				var t := l.tile_rect(i, j)
				var vertical := d.x == 1
				var e := t.end.x if vertical else t.end.y
				var s0 := t.position.y if vertical else t.position.x
				var s1 := s0 + l.cell
				_border_seg(kind, vertical, e, s0, s1, a, b, gate_cuts)


func _border_seg(kind: String, vertical: bool, e: float, s0: float, s1: float, a: String, b: String, gate_cuts: Array) -> void:
	var band := func(t0: float, t1: float) -> Array:
		return [e + t0, s0, e + t1, s1] if vertical else [s0, e + t0, s1, e + t1]
	match kind:
		"railing":
			var r: Array = band.call(-0.06, 0.06)
			box(r, RAILING_H, "railing", { "noRay": true, "surface": "metal" })
			piece("railing", "G", r, RAILING_H, "#c9ced6")
		"barricade":
			for r: Array in cut(band.call(-0.5, 0.5), gate_cuts):
				box(r, 1.2, "prop", { "surface": "wood" })
				_barricade(r, vertical)
		"hedge":
			for r: Array in cut(band.call(-0.6, 0.6), gate_cuts):
				box(r, 1.4, "tree", { "surface": "wood" })
				_hedge(r, vertical)
		"terrace":
			var r: Array = band.call(-0.2, 0.2)
			box(r, 1.4, "stone")
			piece("wall", "V", r, 1.4, "#6e6a62")
		"fence":
			_fence_seg(vertical, e, s0, s1)
		"reeds":
			pass


func _open_grave(g: String, p: Vector2, w: float, len_: float, r2: RandomNumberGenerator) -> void:
	var c := Vector3(p.x + w / 2.0, 0, p.y + 0.25 + (len_ - 0.25) / 2.0)
	obox(g, c + Vector3(0, 0.006, 0), Vector3(w * 0.8, 0.01, len_ - 0.45), Vector3(0, r2.randf_range(-0.05, 0.05), 0), "#0e0c0a")
	for sx: float in [-1.0, 1.0]:
		obox(g, c + Vector3(sx * w * 0.42, 0.02, 0), Vector3(0.08, 0.04, len_ - 0.4), Vector3.ZERO, "#5a4a34")
	var heap := c + Vector3(w * 0.5 + 0.55, 0, r2.randf_range(-0.3, 0.3))
	for k in 4:
		obox(g, heap + Vector3(r2.randf_range(-0.2, 0.2), 0.1 + k * 0.05, r2.randf_range(-0.5, 0.5)), Vector3(0.7 - k * 0.12, 0.2, 1.1 - k * 0.2),
			Vector3(0, r2.randf_range(-0.4, 0.4), r2.randf_range(-0.1, 0.1)), ["#4a3c2a", "#3e3224", "#54442e"][k % 3])
	if r2.randf() < 0.5:
		obox(g, c + Vector3(0, 0.05, len_ * 0.38), Vector3(w + 0.3, 0.04, 0.22), Vector3(0, 0.1, 0), "#5a4a36")


func _gibbet(g: String, p: Vector2) -> void:
	var px := p.x + GIBBET_POST
	var wood := "#3a2a1c"
	circle(px, p.y, 0.24, 5.6, "tree")
	obox(g, Vector3(px, 2.8, p.y), Vector3(0.26, 5.6, 0.26), Vector3.ZERO, wood)
	for k in 5:
		var a := TAU * k / 5.0 + 0.3
		obox(g, Vector3(px + cos(a) * 0.32, 0.1, p.y + sin(a) * 0.32), Vector3(0.32, 0.2, 0.26), Vector3(0, a, 0), ["#6a665e", "#5a564e"][k % 2])
	in_era(Era.PRESENT, _gibbet_cage.bind(g, p))
	in_era(Era.BEFORE, _gibbet_bones.bind(g, p))


const CAGE_TOP := 3.55
const CAGE_FLOOR := 1.85


func _gibbet_cage(g: String, p: Vector2) -> void:
	var px := p.x + GIBBET_POST
	var wood := "#3a2a1c"
	var iron := "#26272b"
	obox(g, Vector3(p.x + 1.15, 5.3, p.y), Vector3(4.0, 0.22, 0.22), Vector3.ZERO, wood)
	obox(g, Vector3(px - 0.55, 4.75, p.y), Vector3(0.12, 1.45, 0.12), Vector3(0, 0, -0.78), wood)
	var top := CAGE_TOP
	var y := 5.18
	var k := 0
	while y > top + 0.05:
		obox(g, Vector3(p.x, y - 0.06, p.y), Vector3(0.05 if k % 2 == 0 else 0.015, 0.12, 0.015 if k % 2 == 0 else 0.05), Vector3.ZERO, iron)
		y -= 0.1
		k += 1
	var cr := 0.36
	var c0 := CAGE_FLOOR
	for i in 8:
		var a := TAU * i / 8.0
		obox(g, Vector3(p.x + cos(a) * cr, (c0 + top) / 2.0, p.y + sin(a) * cr), Vector3(0.035, top - c0, 0.035), Vector3.ZERO, iron)
	for hy: float in [c0, c0 + 0.6, top - 0.15]:
		for i in 8:
			var a := TAU * (i + 0.5) / 8.0
			obox(g, Vector3(p.x + cos(a) * cr, hy, p.y + sin(a) * cr), Vector3(0.05, 0.05, 2.0 * cr * sin(PI / 8.0) + 0.04), Vector3(0, -a, 0), iron)
	for i in 4:
		obox(g, Vector3(p.x, top + 0.05, p.y), Vector3(2.0 * cr * 0.9, 0.04, 0.04), Vector3(0, PI / 4.0 * i, 0.0), iron)
	obox(g, Vector3(p.x, c0 - 0.03, p.y), Vector3(0.6, 0.04, 0.6), Vector3(0, 0.39, 0), iron)
	obox(g, Vector3(p.x, 0.008, p.y), Vector3(1.3, 0.01, 1.0), Vector3(0, 0.3, 0), "#2a241c")


func _gibbet_bones(g: String, p: Vector2) -> void:
	var c0 := CAGE_FLOOR
	var cr := 0.36
	obox(g, Vector3(p.x - 0.04, c0 + 0.55, p.y), Vector3(0.3, 0.6, 0.22), Vector3(0, 0, 0.12), "#4a4236")
	obox(g, Vector3(p.x + 0.06, c0 + 1.0, p.y + 0.04), Vector3(0.2, 0.22, 0.2), Vector3(0.4, 0.3, 0.2), "#d8cfb8")
	obox(g, Vector3(p.x + 0.3, c0 + 0.6, p.y + 0.12), Vector3(0.38, 0.06, 0.06), Vector3(0, -0.4, -0.5), "#d8cfb8")
	obox(g, Vector3(p.x - 0.1, c0 + 0.12, p.y - 0.05), Vector3(0.28, 0.24, 0.24), Vector3.ZERO, "#3e382e")
	for i in 3:
		var a := TAU * i / 3.0 + 0.6
		obox(g, Vector3(p.x + cos(a) * (cr + 0.04), c0 + 0.35 + i * 0.25, p.y + sin(a) * (cr + 0.04)), Vector3(0.12, 0.35, 0.02), Vector3(0, -a, 0.15), "#5a5040")
	obox(g, Vector3(p.x + 0.25, 0.03, p.y - 0.1), Vector3(0.32, 0.04, 0.05), Vector3(0, 0.9, 0), "#d8cfb8")


func _barricade(r: Array, vertical: bool) -> void:
	var r2 := RandomNumberGenerator.new()
	r2.seed = hash(Vector2i(int(r[0] * 10.0), int(r[1] * 10.0))) + 5
	var g := "S"
	var len_: float = (r[3] - r[1]) if vertical else (r[2] - r[0])
	var at := func(s: float, across := 0.0) -> Vector3:
		return Vector3((r[0] + r[2]) / 2.0 + across, 0, r[1] + s) if vertical else Vector3(r[0] + s, 0, (r[1] + r[3]) / 2.0 + across)
	var yaw := PI / 2.0 if vertical else 0.0
	var s := 0.1
	while s < len_ - 0.3:
		var kind := r2.randi() % 5
		var room := len_ - s
		if kind == 0 and room > 1.0:
			for k in 2:
				var p: Vector3 = at.call(s + 0.4 + k * 0.82, r2.randf_range(-0.1, 0.1))
				_crate(g, p, 0.8, yaw + r2.randf_range(-0.1, 0.1))
			_crate(g, (at.call(s + 0.8, 0.0) as Vector3) + Vector3(0, 0.8, 0), 0.7, yaw + r2.randf_range(-0.3, 0.3))
			s += 1.7
		elif kind == 1:
			for k in 2:
				model(g, "barrel", at.call(s + 0.32 + k * 0.62, r2.randf_range(-0.15, 0.15)), Vector3(0, r2.randf() * TAU, 0))
			s += 1.3
		elif kind == 2 and room > 1.6:
			for row in 3:
				for k in 3 - row:
					model(g, "log", (at.call(s + 0.8, -0.3 + (k + row * 0.5) * 0.3) as Vector3) + Vector3(0, row * 0.26, 0),
						Vector3(0, yaw + r2.randf_range(-0.08, 0.08), 0), Vector3(1.6, 1.0, 1.0))
			s += 1.7
		elif kind == 3 and room > 1.1:
			for k in 2:
				obox(g, (at.call(s + 0.5, -0.2 + k * 0.45) as Vector3) + Vector3(0, 0.25, 0), Vector3(1.0, 0.5, 0.45), Vector3(0, yaw + r2.randf_range(-0.1, 0.1), 0), STRAW_BALE)
			obox(g, (at.call(s + 0.55, 0.0) as Vector3) + Vector3(0, 0.75, 0), Vector3(1.0, 0.5, 0.45), Vector3(0, yaw + r2.randf_range(-0.3, 0.3), 0), "#9a8650")
			s += 1.15
		else:
			var p: Vector3 = at.call(s + 0.6, 0.0)
			obox(g, p + Vector3(0, 0.55, 0), Vector3(1.3, 1.1, 0.08), Vector3(0, yaw, r2.randf_range(-0.05, 0.05)), "#5a4430")
			for k in 3:
				obox(g, p + Vector3(0, 0.2 + k * 0.38, 0) + Basis(Vector3.UP, yaw) * Vector3(0, 0, 0.05), Vector3(1.32, 0.04, 0.02), Vector3(0, yaw, 0), "#3e2e20")
			s += 1.3
	var k := 0
	var st := 0.25
	while st < len_ - 0.1:
		var p: Vector3 = at.call(st, -0.45)
		var lean := Vector3(-0.7, yaw, 0) if not vertical else Vector3(0, 0, 0.7)
		var l := r2.randf_range(1.4, 1.9)
		var b := Basis.from_euler(lean)
		obox(g, p + b * Vector3(0, l / 2.0, 0), Vector3(0.07, l, 0.07), lean, "#5a4a36" if k % 2 == 0 else "#4e3e2c")
		obox(g, p + b * Vector3(0, l + 0.04, 0), Vector3(0.05, 0.12, 0.05), lean, "#b8a07a")
		st += r2.randf_range(0.45, 0.75)
		k += 1


const STRAW_BALE := "#a8945a"


func _crate(g: String, p: Vector3, w: float, yaw: float) -> void:
	obox(g, p + Vector3(0, w / 2.0, 0), Vector3(w, w, w), Vector3(0, yaw, 0), "#6b5236")
	for y: float in [0.045, w - 0.045]:
		obox(g, p + Vector3(0, y, 0), Vector3(w + 0.02, 0.08, w + 0.02), Vector3(0, yaw, 0), "#4e3a26")
	obox(g, p + Vector3(0, w / 2.0, 0), Vector3(w + 0.015, w * 0.9, 0.06), Vector3(0, yaw + PI / 4.0, 0), "#5a4430")


func _hedge(r: Array, vertical: bool) -> void:
	var r2 := RandomNumberGenerator.new()
	r2.seed = hash(Vector2i(int(r[0] * 10.0), int(r[1] * 10.0))) + 9
	var g := "O"
	var len_: float = (r[3] - r[1]) if vertical else (r[2] - r[0])
	var greens := ["#3e5a2c", "#36502a", "#46622f", "#33492a"]
	var s := 0.0
	while s < len_:
		var w := r2.randf_range(0.8, 1.3)
		var h := r2.randf_range(1.25, 1.65)
		var m := minf(s + w / 2.0, len_ - 0.3)
		var c := Vector3((r[0] + r[2]) / 2.0 + r2.randf_range(-0.1, 0.1), h / 2.0, r[1] + m) if vertical else Vector3(r[0] + m, h / 2.0, (r[1] + r[3]) / 2.0 + r2.randf_range(-0.1, 0.1))
		var sz := Vector3(1.25, h, w) if vertical else Vector3(w, h, 1.25)
		obox(g, c, sz, Vector3(0, r2.randf_range(-0.12, 0.12), 0), greens[r2.randi() % greens.size()])
		obox(g, c + Vector3(r2.randf_range(-0.2, 0.2), h / 2.0 + 0.08, r2.randf_range(-0.2, 0.2)), sz * Vector3(0.6, 0.0, 0.6) + Vector3(0, 0.2, 0),
			Vector3(0, r2.randf() * TAU, 0), greens[(r2.randi() + 1) % greens.size()])
		for k in 3:
			obox(g, c + Vector3(r2.randf_range(-0.4, 0.4), h / 2.0 + 0.2, r2.randf_range(-0.4, 0.4)), Vector3(0.05, 0.35, 0.05),
				Vector3(r2.randf_range(-0.4, 0.4), 0, r2.randf_range(-0.4, 0.4)), "#4a6a34")
		s += w * 0.8


const FENCE_H := 2.0
var _fence_piers := {}


func _fence_seg(vertical: bool, e: float, s0: float, s1: float) -> void:
	const STONE := "#6e6a62"
	const CAP := "#7c776d"
	const IRON := "#26272b"
	var span := func(a0: float, a1: float, t0: float, t1: float) -> Array:
		return [e + t0, a0, e + t1, a1] if vertical else [a0, e + t0, a1, e + t1]
	var p3 := func(s: float, y: float) -> Vector3:
		return Vector3(e, y, s) if vertical else Vector3(s, y, e)
	box(span.call(s0, s1, -0.14, 0.14), FENCE_H, "railing", { "noRay": true, "surface": "metal" })
	piece("wall", "G", span.call(s0, s1, -0.16, 0.16), 0.32, STONE)
	piece("wall", "G", span.call(s0, s1, -0.18, 0.18), 0.05, CAP, 0.32)
	var yaw := 0.0 if vertical else PI / 2.0
	var r2 := RandomNumberGenerator.new()
	r2.seed = hash(Vector2(e, s0))
	var gap := r2.randi_range(3, 18) if r2.randf() < 0.3 else -1
	for y: float in [0.62, 1.5]:
		obox("G", p3.call((s0 + s1) / 2.0, y), Vector3(0.03, 0.04, s1 - s0 - 0.5), Vector3(0, yaw, 0), IRON)
	var s := s0 + 0.4
	var k := 0
	while s < s1 - 0.3:
		if k != gap:
			obox("G", p3.call(s, 1.0), Vector3(0.028, 1.26, 0.028), Vector3.ZERO, IRON)
			obox("G", p3.call(s, 1.66), Vector3(0.05, 0.05, 0.05), Vector3(0, yaw, PI / 4.0), IRON)
			obox("G", p3.call(s, 1.72), Vector3(0.012, 0.08, 0.012), Vector3.ZERO, IRON)
		s += 0.16
		k += 1
	for p: float in [s0, s1]:
		var key := Vector2(e, p) if vertical else Vector2(p, e)
		if _fence_piers.has(key) or _on_building(key):
			continue
		_fence_piers[key] = true
		box([key.x - 0.26, key.y - 0.26, key.x + 0.26, key.y + 0.26], FENCE_H, "stone")
		piece("block", "G", [key.x - 0.24, key.y - 0.24, key.x + 0.24, key.y + 0.24], 1.78, STONE)
		piece("block", "G", [key.x - 0.3, key.y - 0.3, key.x + 0.3, key.y + 0.3], 0.1, CAP, 1.78)
		round_piece("furn", "G", key.x, key.y, 0.13, 0.22, CAP)
		pieces[-1].y0 = 1.88


func _on_building(p: Vector2) -> bool:
	for key: String in layout.buildings:
		if (layout.buildings[key].rect as Rect2).grow(0.3).has_point(p):
			return true
	return false


func _bog_dress() -> void:
	var l := layout
	var g := ","
	var shore_c := ["#3b3326", "#332c22", "#43392b", "#2e281f"]
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var r2 := RandomNumberGenerator.new()
	r2.seed = 41
	var mud := func(at: Vector2, len_: float, wid: float, ang: float, col: String, y := 0.01) -> void:
		obox(g, Vector3(at.x, y, at.y), Vector3(len_, 0.012, wid), Vector3(0, ang, 0), col)
	for j in l.h:
		for i in l.w:
			if l.tile(i, j) != MapLayout.BOG:
				continue
			var t := l.tile_rect(i, j)
			for d: Vector2i in dirs:
				var ni := i + d.x
				var nj := j + d.y
				if ni < 0 or nj < 0 or ni >= l.w or nj >= l.h:
					continue
				var nc := l.tile(ni, nj)
				if nc == MapLayout.BOG or nc == MapLayout.LAKE or nc == MapLayout.WATER:
					continue
				var land := Vector2(d)
				var side := Vector2(-land.y, land.x)
				var mid := t.get_center() + land * l.cell / 2.0
				var open_ground: bool = l.is_area(nc) and l.areas[nc].kind == "outdoor"
				var s := -l.cell / 2.0
				while s < l.cell / 2.0:
					var at := mid + side * (s + r2.randf_range(0.2, 1.2))
					s += r2.randf_range(0.9, 1.6)
					if open_ground:
						var reach := r2.randf_range(0.6, 2.8) * (1.6 if nc == "V" else 1.0)
						var c: String = shore_c[r2.randi() % shore_c.size()]
						mud.call(at + land * (reach / 2.0 - 0.5), r2.randf_range(1.0, 2.0), reach + 0.6, atan2(side.y, -side.x) + r2.randf_range(-0.5, 0.5), c)
						if r2.randf() < 0.3:
							mud.call(at + land * r2.randf_range(0.3, 1.2), r2.randf_range(0.4, 0.9), r2.randf_range(0.3, 0.6), r2.randf() * TAU, "#1c201a", 0.018)
					_reed_clump(g, at - land * r2.randf_range(0.2, 1.2), r2, r2.randi_range(8, 16))
					if r2.randf() < 0.5:
						_reed_clump(g, at - land * r2.randf_range(1.4, 3.0) + side * r2.randf_range(-0.8, 0.8), r2, r2.randi_range(4, 9))
					if r2.randf() < 0.35:
						_tussock(g, at - land * r2.randf_range(0.8, 2.2), r2)
			var c0 := t.position
			if r2.randf() < 0.45:
				_reed_clump(g, c0 + Vector2(r2.randf_range(0.5, 3.5), r2.randf_range(0.5, 3.5)), r2, r2.randi_range(5, 12))
			if r2.randf() < 0.25:
				_tussock(g, c0 + Vector2(r2.randf_range(0.5, 3.5), r2.randf_range(0.5, 3.5)), r2)
			for k in r2.randi_range(0, 3):
				var p := c0 + Vector2(r2.randf_range(0.3, 3.7), r2.randf_range(0.3, 3.7))
				if r2.randf() < 0.5:
					for q in 3:
						round_piece("weed", g, p.x + r2.randf_range(-0.4, 0.4), p.y + r2.randf_range(-0.4, 0.4), r2.randf_range(0.25, 0.55), 0.01,
							["#222b17", "#283018", "#1f2714"][q])
						pieces[-1].y0 = -0.075
				else:
					for q in r2.randi_range(1, 3):
						round_piece("pad", g, p.x + r2.randf_range(-0.5, 0.5), p.y + r2.randf_range(-0.5, 0.5), r2.randf_range(0.12, 0.22), 0.012, "#2a3a20")
						pieces[-1].y0 = -0.075
	var bz := 8.0
	var x := -19.0
	while x < 11.5:
		var depth := r2.randf_range(1.0, 5.5)
		var z := bz + 0.3
		while z < bz + depth:
			mud.call(Vector2(x + r2.randf_range(-0.6, 0.6), z), r2.randf_range(1.2, 2.4), r2.randf_range(0.8, 1.6), r2.randf() * TAU,
				shore_c[r2.randi() % shore_c.size()], 0.006)
			z += r2.randf_range(0.9, 1.6)
		x += r2.randf_range(1.0, 1.8)
	for k in 9:
		var p := Vector2(-6.5 + k * 0.08, 10.6 - k * 0.32)
		mud.call(p + Vector2(-0.55, 0), 0.12, 0.3, 0.1, "#262019", 0.016)
		mud.call(p + Vector2(0.55, 0), 0.12, 0.3, 0.1, "#262019", 0.016)


func _water_dress() -> void:
	var l := layout
	var r2 := RandomNumberGenerator.new()
	r2.seed = 77
	var weeds := ["#3a5a2a", "#4a6a30", "#2e4a24", "#5a7a3a", "#44602c"]
	for j in l.h:
		for i in l.w:
			var c := l.tile(i, j)
			if c != MapLayout.WATER and c != MapLayout.LAKE:
				continue
			var t := l.tile_rect(i, j)
			var river := c == MapLayout.WATER
			var deep := MapMeshes.BED_DEPTH["river" if river else "lake"] as float
			var g := "river" if river else "lake"
			for k in (r2.randi_range(2, 4) if river else (1 if r2.randf() < 0.3 else 0)):
				var at := t.position + Vector2(r2.randf_range(0.3, 3.7), r2.randf_range(0.3, 3.7))
				for s in r2.randi_range(3, 7):
					var h := r2.randf_range(0.35, 0.85) * (1.0 if river else 1.7)
					var lean := Vector3(r2.randf_range(0.25, 0.6) if river else r2.randf_range(-0.2, 0.2), r2.randf() * 0.6 - 0.3, r2.randf_range(-0.15, 0.15))
					var base := Vector3(at.x + r2.randf_range(-0.3, 0.3), -deep, at.y + r2.randf_range(-0.3, 0.3))
					var up := Basis.from_euler(lean) * Vector3.UP
					obox(g, base + up * h / 2.0, Vector3(0.05, h, 0.015), lean, weeds[r2.randi() % weeds.size()])
			for k in (r2.randi_range(1, 3) if river else (1 if r2.randf() < 0.35 else 0)):
				var at := t.position + Vector2(r2.randf_range(0.3, 3.7), r2.randf_range(0.3, 3.7))
				var sz := r2.randf_range(0.2, 0.5) * (1.0 if river else 2.0)
				obox(g, Vector3(at.x, -deep + sz * 0.2, at.y), Vector3(sz, sz * 0.5, sz * 0.8), Vector3(0, r2.randf() * TAU, r2.randf_range(-0.2, 0.2)),
					["#55574e", "#4a4c44", "#606258"][k % 3])
	var cd: Dictionary = l.data.get("lake_crash", {})
	if cd.is_empty():
		return
	var cp := MapLayout._v2(cd.at)
	var yaw := float(cd.get("yaw", 0.0))
	var deep := MapMeshes.BED_DEPTH["lake"] as float
	var frame := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, 0.28) * Basis(Vector3.FORWARD, 0.12)
	var k_ := VESSEL_K
	var c := Vector3(cp.x, -deep + 0.1 * k_, cp.y)
	var put := func(local: Vector3, size: Vector3, spin: float, col: String) -> void:
		var b := frame * Basis(Vector3.UP, spin)
		obox("lake", c + frame * (local * k_), size * k_, b.get_euler(), col)
	in_era(Era.PRESENT, _sunk.bind(c, frame, put, cp, yaw, deep, r2))
	in_era(Era.PAST, _splash.bind(cp, yaw))


func _vessel(put: Callable, rim: Callable) -> void:
	for k in 4:
		put.call(Vector3.ZERO, Vector3(5.6, 0.32, 2.32), PI / 4.0 * k, HULL)
		put.call(Vector3(0, -0.16, 0), Vector3(4.6, 0.3, 1.9), PI / 4.0 * k + PI / 8.0, "#1b1e22")
	for k in 2:
		put.call(Vector3(0, 0.38, 0), Vector3(2.1, 0.5, 0.88), PI / 2.0 * k + PI / 4.0, "#2a2f35")
	put.call(Vector3(0, 0.68, 0), Vector3(0.9, 0.22, 0.9), 0.3, "#2a2f35")
	for k in 12:
		var a := TAU * k / 12.0
		rim.call(Vector3(cos(a) * 2.65, 0.05, sin(a) * 2.65), "#9ffcff" if k % 3 else "#d0b8ff")


func _rim_light(at: Vector3, half: float, col: String) -> void:
	piece("glow", "lake", [at.x - half, at.z - half, at.x + half, at.z + half], half * 1.4, col, at.y)


func _sunk(c: Vector3, frame: Basis, put: Callable, cp: Vector2, yaw: float, deep: float, r2: RandomNumberGenerator) -> void:
	var k_ := VESSEL_K
	_vessel(put, func(local: Vector3, col: String) -> void: _rim_light(c + frame * (local * k_), 0.13, col))
	for k in 3:
		var a := yaw + PI + r2.randf_range(-0.8, 0.8)
		var d := r2.randf_range(3.4, 5.5) * k_
		obox("lake", Vector3(cp.x + sin(a) * d, -deep + 0.05, cp.y + cos(a) * d), Vector3(r2.randf_range(0.6, 1.2), 0.06, r2.randf_range(0.4, 0.8)) * k_,
			Vector3(r2.randf_range(-0.3, 0.3), r2.randf() * TAU, r2.randf_range(-0.3, 0.3)), HULL)
	var back := Vector2(-sin(yaw), -cos(yaw))
	for k in 5:
		var p := cp + back * (3.4 + k * 1.3) * k_
		obox("lake", Vector3(p.x, -deep + 0.005, p.y), Vector3(1.6 - k * 0.2, 0.01, 1.5) * k_, Vector3(0, yaw, 0), "#121815")
		for s: float in [-1.0, 1.0]:
			var q := p + Vector2(back.y, -back.x) * s * (1.0 - k * 0.1) * k_
			obox("lake", Vector3(q.x, -deep + 0.12 * k_, q.y), Vector3(0.4, 0.25, 1.3) * k_, Vector3(0, yaw, s * 0.3), "#232b26")


const HULL := "#22262b"
const HULL_HOT := "#3a4048"
const VESSEL_K := 1.7
const CRATER_R := 6.4
const CRATER_DEEP := 2.2
const SPLASH_SIDES := 34
const TO_THE_CAMERA := Vector3(0.7071, 0, 0.7071)
const WATER_DARK := ["#1d4a50", "#23565c", "#194248"]
const WATER_PALE := ["#5a9a9c", "#79b4b2", "#4a8a8e"]
const FOAM_PALE := ["#d8ecea", "#c2dfdc", "#eef8f6"]
const SHEET := [[1.1, 0.12, 1.3, 0.3, WATER_PALE], [0.9, 0.42, 1.25, 0.24, WATER_PALE], [0.7, 0.8, 0.95, 0.18, FOAM_PALE], [0.35, 1.2, 0.6, 0.14, FOAM_PALE]]
const STAR_LIGHT := "8ffff0"
const STAR_FIRE := "ffb060"
const STEAM := ["#b8c0c4", "#a4adb2", "#ccd2d4"]


func _splash(cp: Vector2, yaw: float) -> void:
	var r2 := RandomNumberGenerator.new()
	r2.seed = 1749
	var frame := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, 0.62) * Basis(Vector3.FORWARD, 0.2)
	var c := Vector3(cp.x, 0.9, cp.y)
	for l: Array in [[Vector3(0, 2.6, 0), 9.0, 15.0, STAR_LIGHT], [Vector3(0, -1.6, 0) + TO_THE_CAMERA * 4.6, 7.0, 9.0, STAR_LIGHT],
			[Vector3(-sin(yaw), 0, -cos(yaw)) * 3.4 + Vector3(0, 4.2, 0), 6.0, 9.0, STAR_FIRE]]:
		_late_lights.append(Lamp.light(c + l[0], "lake", "still", l[1], l[2], l[3], 1.0))
	_vessel(func(local: Vector3, size: Vector3, spin: float, col: String) -> void:
		obox("lake", c + frame * (local * VESSEL_K), size * VESSEL_K, (frame * Basis(Vector3.UP, spin)).get_euler(), col),
		func(local: Vector3, col: String) -> void: _rim_light(c + frame * (local * VESSEL_K), 0.2, col))
	_crater(cp, r2)
	_crown(cp, r2)
	_trail(c, Vector3(-sin(yaw), 0, -cos(yaw)), r2)


func _crater(cp: Vector2, r2: RandomNumberGenerator) -> void:
	var slope := sqrt(CRATER_R * CRATER_R * 0.25 + CRATER_DEEP * CRATER_DEEP)
	var tilt := atan2(CRATER_DEEP, CRATER_R * 0.5)
	for k in SPLASH_SIDES:
		var a := TAU * k / SPLASH_SIDES
		var out := Vector3(sin(a), 0, cos(a))
		var mid := Vector3(cp.x, -CRATER_DEEP / 2.0 - 0.1, cp.y) + out * CRATER_R * 0.76
		obox("lake", mid, Vector3(TAU * CRATER_R / SPLASH_SIDES * 1.06, 0.3, slope + 0.2), Vector3(-tilt, a, 0), WATER_DARK[k % 3])
		obox("lake", mid + Vector3(0, 0.17, 0) + out * r2.randf_range(-0.6, 0.6), Vector3(0.14, 0.05, slope * 0.6), Vector3(-tilt, a, 0), WATER_PALE[k % 3])
	for k in 4:
		obox("lake", Vector3(cp.x, -CRATER_DEEP - 0.12 - 0.01 * k, cp.y), Vector3(CRATER_R * 1.1, 0.2, CRATER_R * 0.46), Vector3(0, PI / 4.0 * k, 0), WATER_DARK[k % 3])


func _crown(cp: Vector2, r2: RandomNumberGenerator) -> void:
	var arc := TAU * CRATER_R / SPLASH_SIDES
	for k in SPLASH_SIDES:
		var a := TAU * k / SPLASH_SIDES
		var out := Vector3(sin(a), 0, cos(a))
		var far_side := 0.5 - 0.5 * out.dot(TO_THE_CAMERA)
		var tall := lerpf(0.5, 1.25, far_side) * (1.0 + 0.22 * sin(a * 5.0) + r2.randf_range(-0.12, 0.12))
		var foot := Vector3(cp.x, -0.2, cp.y) + out * CRATER_R
		for i in SHEET.size():
			var tier: Array = SHEET[i]
			var lean := float(tier[1]) + r2.randf_range(-0.04, 0.04)
			var h := float(tier[0]) * tall
			var up := Vector3.UP * cos(lean) + out * sin(lean)
			var wide := arc * float(tier[2]) * (r2.randf_range(0.75, 1.1) if i > 1 else 1.0)
			obox("lake", foot + up * h * 0.5, Vector3(wide, h * 1.12, float(tier[3])), Vector3(lean, a, 0), (tier[4] as Array)[k % 3])
			foot += up * h
		for j in 5:
			var d := r2.randf_range(0.07, 0.22)
			var fly := foot + out * r2.randf_range(-0.2, 2.2) + Vector3(0, r2.randf_range(-0.6, 1.8) * tall, 0)
			obox("lake", fly, Vector3(d, d * 1.6, d), Vector3(r2.randf(), r2.randf() * TAU, r2.randf()), (FOAM_PALE if j % 2 else WATER_PALE)[k % 3])
	for ring: Array in [[0.7, 0.9, 40], [2.0, 0.5, 46], [3.6, 0.3, 50]]:
		for k in int(ring[2]):
			var a := TAU * (k + r2.randf_range(-0.2, 0.2)) / int(ring[2])
			var r := CRATER_R + float(ring[0]) + r2.randf_range(-0.2, 0.2)
			obox("lake", Vector3(cp.x + sin(a) * r, -0.06, cp.y + cos(a) * r), Vector3(TAU * r / int(ring[2]) * r2.randf_range(0.7, 1.15), 0.05, float(ring[1]) * r2.randf_range(0.6, 1.1)),
				Vector3(0, a, 0), (FOAM_PALE if ring[0] < 1.0 else WATER_PALE)[k % 3])


func _trail(c: Vector3, from: Vector3, r2: RandomNumberGenerator) -> void:
	for k in 26:
		var t := k / 25.0
		var at := c + from * (2.0 + t * 8.5) + Vector3(0, 2.2 + t * 8.0, 0)
		var s := lerpf(1.5, 0.45, t)
		for j in 2:
			var off := Vector3(r2.randf_range(-1, 1), r2.randf_range(-1, 1), r2.randf_range(-1, 1)) * s * 0.55
			obox("lake", at + off, Vector3.ONE * s * r2.randf_range(0.5, 0.9), Vector3(r2.randf(), r2.randf() * TAU, r2.randf()),
				STEAM[(k + j) % 3] if k > 5 or j == 0 else ["#f0a050", "#ffd890"][k % 2])


const SAND := ["#4a4638", "#454134", "#4f4a3b", "#413d31"]
const SHINGLE := ["#55534c", "#4b4a44", "#5d5b53", "#44433e", "#504e47"]
const BANK_EARTH := ["#3a3226", "#32291f", "#40372a", "#2c261d"]
const ROCKS := ["rock_a", "rock_b", "rock_c"]


func _shore_dress() -> void:
	var l := layout
	var r2 := RandomNumberGenerator.new()
	r2.seed = 91
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for j in l.h:
		for i in l.w:
			var c := l.tile(i, j)
			if c != MapLayout.LAKE and c != MapLayout.WATER:
				continue
			var river := c == MapLayout.WATER
			var g := "river" if river else "lake"
			var t := l.tile_rect(i, j)
			for d: Vector2i in dirs:
				var ni := i + d.x
				var nj := j + d.y
				if ni < 0 or nj < 0 or ni >= l.w or nj >= l.h:
					continue
				var nc := l.tile(ni, nj)
				if nc in [MapLayout.LAKE, MapLayout.WATER, MapLayout.BOG] or (l.is_area(nc) and l.areas[nc].kind != "outdoor"):
					continue
				var land := Vector2(d)
				var side := Vector2(-land.y, land.x)
				var mid := t.get_center() + land * l.cell / 2.0
				var s := -l.cell / 2.0 + r2.randf_range(0.0, 0.6)
				while s < l.cell / 2.0:
					var at := mid + side * s
					s += r2.randf_range(0.9, 1.5)
					if _by_shore_works(at):
						continue
					if river:
						_river_bank(g, at, land, side, r2, nc == MapLayout.FOREST)
					else:
						_lake_strand(g, at, land, side, r2, nc == MapLayout.FOREST)


func _by_shore_works(p: Vector2) -> bool:
	for key: String in layout.buildings:
		if (layout.buildings[key].rect as Rect2).grow(1.5).has_point(p):
			return true
	for r: Array in carve:
		if Rect2(r[0], r[1], r[2] - r[0], r[3] - r[1]).grow(2.2).has_point(p):
			return true
	return false


func _lake_strand(g: String, at: Vector2, land: Vector2, side: Vector2, r2: RandomNumberGenerator, wood: bool) -> void:
	var ang := atan2(side.y, -side.x)
	if not wood:
		var band := at + land * 0.35
		obox(g, Vector3(band.x, 0.005, band.y), Vector3(1.9, 0.01, 1.5), Vector3(0, ang, 0), "#3e3b31")
		var reach := r2.randf_range(1.6, 3.4)
		obox(g, Vector3((at + land * (reach / 2.0 - 0.7)).x, 0.008, (at + land * (reach / 2.0 - 0.7)).y), Vector3(r2.randf_range(1.8, 2.6), 0.012, reach + 0.6),
			Vector3(0, ang + r2.randf_range(-0.25, 0.25), 0), SAND[r2.randi() % SAND.size()])
		var wet := at + land * r2.randf_range(-0.5, 0.0) + side * r2.randf_range(-0.4, 0.4)
		obox(g, Vector3(wet.x, 0.014, wet.y), Vector3(r2.randf_range(1.4, 2.2), 0.012, r2.randf_range(0.6, 1.0)),
			Vector3(0, ang + r2.randf_range(-0.2, 0.2), 0), "#322f27")
		for k in r2.randi_range(2, 5):
			var q := at + land * r2.randf_range(-0.6, reach - 0.6) + side * r2.randf_range(-0.7, 0.7)
			var sz := r2.randf_range(0.07, 0.2)
			obox(g, Vector3(q.x, sz * 0.2, q.y), Vector3(sz, sz * 0.5, sz * r2.randf_range(0.6, 1.0)),
				Vector3(r2.randf_range(-0.2, 0.2), r2.randf() * TAU, r2.randf_range(-0.2, 0.2)), SHINGLE[r2.randi() % SHINGLE.size()])
	if r2.randf() < (0.3 if not wood else 0.5):
		var q := at + land * r2.randf_range(-1.2, 1.0) + side * r2.randf_range(-0.5, 0.5)
		_boulder(g, q, r2.randf_range(0.5, 1.25), r2, q.dot(land) - at.dot(land) > 0.2)
	if r2.randf() < (0.22 if not wood else 0.45):
		_reed_clump(g, at - land * r2.randf_range(0.2, 0.9), r2, r2.randi_range(4, 9))
	if not wood and r2.randf() < 0.08:
		var q := at + land * r2.randf_range(0.4, 1.6)
		var a := ang + r2.randf_range(-0.5, 0.5)
		var len_ := r2.randf_range(1.4, 2.6)
		obox(g, Vector3(q.x, 0.08, q.y), Vector3(len_, 0.15, 0.17), Vector3(0, a, r2.randf_range(-0.05, 0.05)), "#7e766a")
		var stub := q + Vector2(cos(a), -sin(a)) * len_ * 0.25
		obox(g, Vector3(stub.x, 0.14, stub.y), Vector3(0.5, 0.07, 0.08), Vector3(0, a + 0.8, 0.25), "#8a8274")


func _river_bank(g: String, at: Vector2, land: Vector2, side: Vector2, r2: RandomNumberGenerator, wood: bool) -> void:
	var ang := atan2(side.y, -side.x)
	var reach := r2.randf_range(0.5, 1.3)
	obox(g, Vector3((at + land * (reach / 2.0 - 0.3)).x, 0.008, (at + land * (reach / 2.0 - 0.3)).y), Vector3(r2.randf_range(1.1, 1.8), 0.012, reach + 0.4),
		Vector3(0, ang + r2.randf_range(-0.3, 0.3), 0), BANK_EARTH[r2.randi() % BANK_EARTH.size()])
	for k in r2.randi_range(1, 3):
		var q := at + land * r2.randf_range(0.1, 0.6) + side * r2.randf_range(-0.6, 0.6)
		pieces.append({ "kind": "tuft", "group": g, "at": [q.x, q.y], "r": r2.randf_range(0.2, 0.32), "h": r2.randf_range(0.35, 0.6),
			"color": ["#4a5e30", "#56683a", "#3e5028"][k % 3], "y0": 0.0 })
	if r2.randf() < 0.6:
		_reed_clump(g, at - land * r2.randf_range(0.15, 0.7), r2, r2.randi_range(6, 12))
	if r2.randf() < 0.25:
		_tussock(g, at - land * r2.randf_range(0.3, 0.9), r2)
	if r2.randf() < 0.22:
		_boulder(g, at - land * r2.randf_range(0.3, 1.6) + side * r2.randf_range(-0.5, 0.5), r2.randf_range(0.3, 0.6), r2, false)
	if wood and r2.randf() < 0.3:
		_boulder(g, at + land * r2.randf_range(0.2, 0.8), r2.randf_range(0.5, 0.9), r2, true)


func _boulder(g: String, p: Vector2, k: float, r2: RandomNumberGenerator, dry: bool) -> void:
	var name: String = ROCKS[r2.randi() % ROCKS.size()]
	var col: String = ["#5c5c56", "#52524c", "#66655c", "#4a4a46"][r2.randi() % 4]
	model(g, name, Vector3(p.x, -0.12 * k, p.y), Vector3(r2.randf_range(-0.12, 0.12), r2.randf() * TAU, r2.randf_range(-0.12, 0.12)), Vector3.ONE * k, col)
	if dry and k > 0.6 and path_dist(p.x, p.y) > 1.8:
		circle(p.x, p.y, 0.42 * k, 0.5 * k, "stone")


func _reed_clump(g: String, at: Vector2, r2: RandomNumberGenerator, n: int) -> void:
	var cols := ["#4e6236", "#5a6e3a", "#6a7442", "#8a8250", "#a89a62", "#46582e"]
	var placed := pieces.size()
	for k in n:
		var o := Vector2(r2.randf_range(-0.35, 0.35), r2.randf_range(-0.35, 0.35))
		var h := r2.randf_range(0.8, 1.9)
		var lean := Vector3(r2.randf_range(-0.22, 0.22), r2.randf() * TAU, r2.randf_range(-0.22, 0.22))
		var c: String = cols[r2.randi() % cols.size()]
		var base := Vector3(at.x + o.x, -0.08, at.y + o.y)
		var up := Basis.from_euler(lean) * Vector3.UP
		if r2.randf() < 0.3:
			lean.x *= 2.2
			lean.z *= 2.2
			up = Basis.from_euler(lean) * Vector3.UP
			obox(g, base + up * h * 0.35, Vector3(0.07, h * 0.7, 0.012), lean, c)
			continue
		obox(g, base + up * h / 2.0, Vector3(0.028, h, 0.028), lean, c)
		if r2.randf() < 0.22:
			obox(g, base + up * (h - 0.2), Vector3(0.065, 0.24, 0.065), lean, "#5a3a22")
	if _on_building(at):
		pieces.resize(placed)


func _tussock(g: String, at: Vector2, r2: RandomNumberGenerator) -> void:
	var r := r2.randf_range(0.35, 0.6)
	round_piece("tussock", g, at.x, at.y, r, 0.22, "#3e4a2a")
	pieces[-1].y0 = -0.1
	for k in 5:
		var a := TAU * k / 5.0 + r2.randf()
		var p := at + Vector2(cos(a), sin(a)) * r * 0.5
		pieces.append({ "kind": "tuft", "group": g, "at": [p.x, p.y], "r": r2.randf_range(0.15, 0.25),
			"h": r2.randf_range(0.35, 0.6), "color": ["#5a6a3a", "#6a7040", "#4a5a30"][k % 3], "y0": 0.1 })


func _crown_wall() -> void:
	var cw: Dictionary = layout.data.get("crown_wall", {})
	for s: Array in cw.get("spans", []):
		var r := [float(s[0]), float(cw.z) - 0.9, float(s[1]), float(cw.z) - 0.1]
		box(r, 1.2, "stone")
		piece("wall", "S", r, 1.2, "#6e6c66")


func _building(key: String) -> void:
	var b: Dictionary = layout.buildings[key]
	var o := Vector2(float(b.at[0]), float(b.at[1]))
	var wh := float(b.wall_h)
	var rect: Rect2 = b.rect
	var foot := [rect.position.x, rect.end.x, rect.position.y, rect.end.y]
	var rooms: Array = []
	var look: Dictionary = b.get("look", {})
	var holes: Array = []
	for hr: Array in b.get("holes", []):
		holes.append([o.x + float(hr[0]), o.y + float(hr[1]), o.x + float(hr[2]), o.y + float(hr[3])])
	for rm: Array in b.rooms:
		var rr := [o.x + float(rm[1]), o.x + float(rm[3]), o.y + float(rm[2]), o.y + float(rm[4])]
		rooms.append(rr)
		_floor(key, [rr[0], rr[2], rr[1], rr[3]], look, holes)
	occluders[key] = { "kind": "building", "name": b.name, "h": wh, "areas": [foot], "rooms": rooms }
	roofs[key] = { "kind": "building", "h": wh, "rects": [foot] }
	var rf: Dictionary = b.get("roof", {})
	if not b.get("under", false):
		piece("roof", key, [foot[0], foot[2], foot[1], foot[3]], float(rf.get("rise", 0.25)), String(rf.get("color", "#3a3c40")), wh,
		{ "ridge": rf.get("ridge", "x"), "ov": float(rf.get("ov", 0.3)), "shingle": rf.get("shingle", "#2e2a28"),
			"gable": look.get("wall", "#8a8478") })
	if b.get("posts", true):
		_corner_posts(key, [foot[0], foot[2], foot[1], foot[3]], 0.2, wh, String(look.get("trim", "#4a3a2a")))
	if b.has("tower"):
		_tower(key, o, b.tower, wh, look, rf)
	for wall: Dictionary in b.walls:
		_wall(key, o, wall, wh)
	for sh: Array in b.get("silt", []):
		silt.append(Rect2(o.x + float(sh[0]), o.y + float(sh[1]), float(sh[2]) - float(sh[0]), float(sh[3]) - float(sh[1])))
	for c: Array in b.get("columns", []):
		circle(o.x + float(c[0]), o.y + float(c[1]), 0.45, wh, "stone")
		round_piece("column", key, o.x + float(c[0]), o.y + float(c[1]), 0.45, wh, "#8a867c")
	for t: Dictionary in b.get("things", []):
		_thing(key, o, t)
	for m: Array in b.get("millstones", []):
		circle(o.x + float(m[0]), o.y + float(m[1]), 1.1, 0.9, "stone")
		round_piece("millstone", key, o.x + float(m[0]), o.y + float(m[1]), 1.1, 0.9, "#77736a")
	var bridges: Array = []
	for br: Dictionary in b.get("bridges", []):
		var r: Array = br.rect
		bridges.append([o.x + float(r[0]), o.y + float(r[1]), o.x + float(r[2]), o.y + float(r[3])])
		piece("deck", key, bridges[-1], 0.12, "#6b5536", -0.08)
	for wr: Array in b.get("water", []):
		var r := [o.x + float(wr[0]), o.y + float(wr[1]), o.x + float(wr[2]), o.y + float(wr[3])]
		for rc: Array in cut(r, bridges):
			box(rc, WATER_H, "water", { "noRay": true, "noPhysics": true, "surface": "river" })
		piece("water", "river", r, 0.0, "", 0.0, { "flow": [-1.0, 0.0] if r[2] - r[0] > r[3] - r[1] else [0.0, 1.0] })
	if b.has("pond"):
		_pond(key, o, b.pond)
	if b.has("pit"):
		var pr: Array = b.pit
		var r := [o.x + float(pr[0]), o.y + float(pr[1]), o.x + float(pr[2]), o.y + float(pr[3])]
		box(r, WATER_H, "water", { "noRay": true, "noPhysics": true, "surface": "river" })
		piece("water", "river", r, 0.0, "", 0.0, { "flow": [-1.0, 0.0] if r[2] - r[0] > r[3] - r[1] else [0.0, 1.0] })
		for e: Array in [[r[0], r[1], r[2], r[1] + 0.25], [r[0], r[3] - 0.25, r[2], r[3]], [r[0], r[1], r[0] + 0.25, r[3]]]:
			piece("furn", key, e, 0.25, "#6a655a", -0.1)
	for m: Dictionary in b.get("marks", []):
		var p := o + Vector2(float(m.at[0]), float(m.at[1]))
		if m.kind == "altar":
			var r := [p.x - 0.5, p.y - 0.9, p.x + 0.5, p.y + 0.9]
			box(r, 1.0, "stone")
			piece("altar", key, r, 1.0, "#c9c0a8")
		elif m.name == "font":
			circle(p.x, p.y, 0.5, 1.0, "stone")
			round_piece("font", key, p.x, p.y, 0.5, 1.0, "#8a867c")
	if b.has("odditron"):
		ChapelDress.build(self, key, o, MapLayout._v2(b.odditron.at))
	match String(b.get("dress", "")):
		"under":
			UnderDress.dress(self, key, o)
		"lab":
			LabDress.dress(self, key, o)
		"inn":
			InnDress.dress(self, key, o)
		"cellar":
			InnDress.cellar(self, key, o)
		"passage":
			InnDress.passage(self, key, o)
		"reeve":
			ReeveDress.dress(self, key, o)
		"upstairs":
			InnDress.upstairs(self, key, o)
		"study":
			StudyDress.dress(self, key, o)
		"attic":
			AtticDress.dress(self, key, o)
	if b.has("past"):
		in_era(Era.PAST, CaveDress.dress.bind(self, o))
	if b.has("wheel") and not layout.data.has("mill"):
		var p := o + Vector2(float(b.wheel[0]), float(b.wheel[1]))
		piece("wheel", key, [p.x - 0.6, p.y - 3.6, p.x + 0.6, p.y + 3.6], 7.2, "#4a3826", -3.0)


func _corner_posts(key: String, r: Array, half: float, wh: float, color: String) -> void:
	for corner: Vector2 in [Vector2(r[0], r[1]), Vector2(r[2], r[1]), Vector2(r[0], r[3]), Vector2(r[2], r[3])]:
		piece("post", key, [corner.x - half, corner.y - half, corner.x + half, corner.y + half], wh + 0.05, color, 0.0,
			{ "line": [3.0, corner.x, corner.y] })


func _small_building(id: String, g: String, d: Dictionary, gate_id: int) -> Dictionary:
	var r := _floats(d.rect)
	var w: float = r[2] - r[0]
	var dd: float = r[3] - r[1]
	var wh := float(d.wall_h)
	var look: Dictionary = d.look
	var rf: Dictionary = d.roof
	var door: Dictionary = d.door
	var side: String = door.side
	var across := side == "e" or side == "w"
	var u := float(door.get("at", (dd if across else w) / 2.0))
	var dw := float(door.w)
	var windows: Dictionary = d.get("windows", {})
	var foot := [r[0], r[2], r[1], r[3]]
	occluders[id] = { "kind": "building", "name": String(d.name), "h": wh, "areas": [foot], "rooms": [foot] }
	roofs[id] = { "kind": "building", "h": wh, "rects": [foot] }
	piece("roof", id, r, float(rf.rise), String(rf.color), wh, { "ridge": String(rf.get("ridge", "x")), "ov": float(rf.ov),
		"shingle": String(rf.shingle), "gable": look.wall })
	_corner_posts(id, r, float(d.post), wh, String(look.get("post", look.trim)))
	if d.has("clear"):
		var pad: Array = d.clear
		_clear_tufts([r[0] - float(pad[0]), r[1] - float(pad[1]), r[2] + float(pad[2]), r[3] + float(pad[3])])
	_floor(id, r, look)
	var ends := { "n": [[0, 0], [w, 0]], "e": [[w, 0], [w, dd]], "s": [[0, dd], [w, dd]], "w": [[0, 0], [0, dd]] }
	for k: String in ends:
		_wall(id, Vector2(r[0], r[1]), { "from": ends[k][0], "to": ends[k][1], "kind": "outer", "windows": windows.get(k, []),
			"gaps": [[u - dw / 2.0, u + dw / 2.0]] if k == side else [] }, wh, look)
	var at := { "e": Vector2(r[2], r[1] + u), "w": Vector2(r[0], r[1] + u), "n": Vector2(r[0] + u, r[1]),
		"s": Vector2(r[0] + u, r[3]) }[side] as Vector2
	var gr := [at.x - 0.2, at.y - dw / 2.0, at.x + 0.2, at.y + dw / 2.0] if across else [at.x - dw / 2.0, at.y - 0.2, at.x + dw / 2.0, at.y + 0.2]
	var gate := { "id": gate_id, "between": [g, g], "name": String(door.name), "style": String(door.style), "cost": 0,
		"lock": String(door.lock), "at": at, "axis": "z" if across else "x", "width": dw, "building": id, "rect": gr,
		"collider": { "type": "box", "min": [gr[0], gr[1]], "max": [gr[2], gr[3]], "h": wh, "kind": "building",
			"surface": String(door.get("surface", "wood")) } }
	gate.make = String(door.get("make", "plank"))
	_late_gates.append(gate)
	return gate


func _wall(key: String, o: Vector2, wall: Dictionary, wh: float, look_ := {}) -> void:
	var kind: String = wall.kind
	if kind == "arcade":
		return
	if kind == "bars":
		_bars(key, o, wall, wh)
		return
	var look: Dictionary = look_ if not look_.is_empty() else layout.buildings[key].get("look", {})
	var a := o + Vector2(float(wall.from[0]), float(wall.from[1]))
	var c := o + Vector2(float(wall.to[0]), float(wall.to[1]))
	var vertical := is_equal_approx(a.x, c.x)
	var base := o.y if vertical else o.x
	var lo := minf(a.y, c.y) if vertical else minf(a.x, c.x)
	var hi := maxf(a.y, c.y) if vertical else maxf(a.x, c.x)
	var e := a.x if vertical else a.y
	var ln := { "line": [1.0, e] if vertical else [2.0, e] }
	var walled := kind == "outer" or kind == "wall"
	var ln_body := { "line": ln.line, "ends_hidden": true } if walled else ln
	var t := { "outer": WALL_T, "wall": WALL_T, "screen": 0.25, "rail": 0.1 }[kind] as float
	var h := { "outer": wh, "wall": wh, "screen": 1.3, "rail": 1.0 }[kind] as float
	var color: String = { "screen": "#6b4e34", "rail": "#9aa3ad" }.get(kind, look.get("wall", "#8a8478"))
	var seam: String = look.get("seam", "")
	var trim: String = look.get("trim", "#4a3a2a")
	var opens: Array = []
	for g: Array in wall.gaps:
		var gap_kind := String(g[2]) if g.size() > 2 else ""
		opens.append({ "a": base + float(g[0]), "b": base + float(g[1]), "door": true, "bricked": gap_kind == "bricked",
			"sealed": gap_kind == "sealed", "bare": gap_kind == "bare" })
	for w: Array in wall.get("windows", []):
		var at := base + float(w[0])
		opens.append({ "a": at - float(w[1]) / 2.0, "b": at + float(w[1]) / 2.0, "door": false, "sill": float(w[2]), "head": float(w[3]),
			"style": String(w[4]) if w.size() > 4 else "" })
	opens.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p.a < q.a)
	var band := func(s0: float, s1: float, t0: float, t1: float) -> Array:
		return [e + t0, s0, e + t1, s1] if vertical else [s0, e + t0, s1, e + t1]
	var solid := func(s0: float, s1: float, y0: float, y1: float, coll_h: float) -> void:
		if s1 - s0 < 0.01 or y1 - y0 < 0.01:
			return
		var r: Array = band.call(s0, s1, -t / 2.0, t / 2.0)
		if coll_h > 0.0:
			match kind:
				"outer", "wall":
					box(r, coll_h, "building")
				"screen":
					box(r, coll_h, "prop", { "surface": "wood" })
		piece("wall" if kind != "rail" else "rail", key, r, y1 - y0, color, y0, ln_body)
		if walled and seam != "":
			var y := 0.5
			while y < y1 - 0.1:
				if y > y0 + 0.08:
					for side: float in [-1.0, 1.0]:
						var off := side * (t / 2.0 + 0.008)
						piece("wall", key, band.call(s0, s1, off - 0.01, off + 0.01), 0.06, seam, y - 0.03, ln_body)
				y += 0.5
			var jl := float(look.get("joints", 0.0))
			if jl > 0.0:
				var crs := floori(y0 / 0.5)
				while crs * 0.5 < y1 - 0.01:
					var cy0 := maxf(crs * 0.5, y0)
					var cy1 := minf(crs * 0.5 + 0.5, y1 - 0.003)
					var st := jl * 0.5 * float(crs % 2)
					var sj := ceilf((s0 + 0.2 - st) / jl) * jl + st
					while sj < s1 - 0.2:
						for side: float in [-1.0, 1.0]:
							var off := side * (t / 2.0 + 0.008)
							piece("wall", key, band.call(sj - 0.01, sj + 0.01, off - 0.01, off + 0.01), cy1 - cy0, seam, cy0, ln_body)
						sj += jl
					crs += 1
	var cur := lo - t / 2.0
	for op: Dictionary in opens:
		solid.call(cur, op.a, 0.0, h, h)
		if op.door:
			if op.bricked:
				_bricked(key, vertical, e, op.a, op.b, t)
			if op.sealed:
				solid.call(op.a, op.b, 3.85, h, 0.0)
				in_era(Era.PAST, solid.bind(op.a, op.b, 0.0, 3.85, h))
			elif walled and not op.bricked and not op.bare:
				_door_frame(key, vertical, e, op.a, op.b, minf(2.4, wh), kind == "outer")
			if walled and not op.sealed:
				if h > 2.6 and not _is_water_gap(key, vertical, e, op.a, op.b):
					solid.call(op.a, op.b, 2.4, h, 0.0)
		else:
			solid.call(op.a, op.b, 0.0, op.sill, op.sill)
			solid.call(op.a, op.b, op.head, h, 0.0)
			_window(key, band, op, t, trim, ln)
		cur = op.b
	solid.call(cur, hi + t / 2.0, 0.0, h, h)


func _bricked(key: String, vertical: bool, e: float, a: float, b: float, t: float) -> void:
	if not quest.has("bricks"):
		quest.bricks = []
	var id: int = BRICKS + (quest.bricks as Array).size()
	var r := [e - t / 2.0 + 0.02, a, e + t / 2.0 - 0.02, b] if vertical else [a, e - t / 2.0 + 0.02, b, e + t / 2.0 - 0.02]
	_late_gates.append({ "id": id, "between": [key, key], "name": "Bricked-up doorway", "style": "bricks", "cost": 0, "lock": "bricks",
		"at": Vector2(e, (a + b) / 2.0) if vertical else Vector2((a + b) / 2.0, e), "axis": "z" if vertical else "x", "width": b - a,
		"building": key, "rect": r, "thick": t, "look": layout.buildings[key].get("look", {}),
		"collider": { "type": "box", "min": [r[0], r[1]], "max": [r[2], r[3]], "h": 2.4, "kind": "building", "surface": "stone" } })
	quest.bricks.append(id)


func _bars(key: String, o: Vector2, wall: Dictionary, wh: float) -> void:
	const IRON := "#2c2d31"
	const GAP := 0.17
	var a := o + MapLayout._v2(wall.from)
	var c := o + MapLayout._v2(wall.to)
	var vertical := is_equal_approx(a.x, c.x)
	var lo := minf(a.y, c.y) if vertical else minf(a.x, c.x)
	var hi := maxf(a.y, c.y) if vertical else maxf(a.x, c.x)
	var e := a.x if vertical else a.y
	var base := o.y if vertical else o.x
	var ln := { "line": [1.0, e] if vertical else [2.0, e] }
	var at := func(s0: float, s1: float, t: float) -> Array:
		return [e - t, s0, e + t, s1] if vertical else [s0, e - t, s1, e + t]
	var runs: Array = []
	var cur := lo + WALL_T / 2.0 + 0.01
	var gaps: Array = wall.gaps.duplicate()
	gaps.sort_custom(func(p: Array, q: Array) -> bool: return float(p[0]) < float(q[0]))
	for g: Array in gaps:
		runs.append([cur, base + float(g[0])])
		cur = base + float(g[1])
	runs.append([cur, hi - WALL_T / 2.0 - 0.01])
	for r: Array in runs:
		var s0: float = r[0]
		var s1: float = r[1]
		if s1 - s0 < 0.05:
			continue
		box(at.call(s0, s1, 0.05), wh, "bars", { "noRay": true })
		var s := s0 + 0.04
		while s < s1 - 0.02:
			var bar: Array = at.call(s - 0.022, s + 0.022, 0.022)
			if not _in_wall(bar):
				piece("rail", key, bar, wh - 0.01, IRON, 0.0, ln)
			s += GAP
		for y: float in [0.12, 2.1, wh - 0.12]:
			piece("rail", key, at.call(s0, s1, 0.035), 0.06, IRON, y - 0.03, ln)


func _crafting() -> void:
	var d: Dictionary = layout.data.get("crafting", {})
	if d.is_empty():
		return
	var bd: Dictionary = d.bench
	var g := String(bd.in)
	var o := layout.to_world(g, Vector2.ZERO)
	var br: Array = bd.rect
	var r := [o.x + float(br[0]), o.y + float(br[1]), o.x + float(br[2]), o.y + float(br[3])]
	const WOOD := "#5a4030"
	const IRON := "#2e2f33"
	box(r, 0.9, "prop", { "surface": "wood" })
	piece("bench", g, [r[0], r[1], r[2], r[3]], 0.08, "#6b5236", 0.82)
	for c: Vector2 in [Vector2(r[0] + 0.08, r[1] + 0.08), Vector2(r[0] + 0.08, r[3] - 0.08), Vector2(r[2] - 0.08, r[1] + 0.08), Vector2(r[2] - 0.08, r[3] - 0.08)]:
		piece("bench", g, [c.x - 0.06, c.y - 0.06, c.x + 0.06, c.y + 0.06], 0.82, "#4a3626")
	piece("bench", g, [r[0] + 0.1, r[1] + 0.1, r[2] - 0.1, r[3] - 0.1], 0.04, "#4a3626", 0.25)
	var top := 0.9
	var x0: float = r[0]
	var z0: float = r[1]
	obox(g, Vector3(x0 + 0.12, top + 0.1, z0 + 0.5), Vector3(0.18, 0.2, 0.3), Vector3.ZERO, IRON)
	obox(g, Vector3(x0 - 0.04, top + 0.1, z0 + 0.5), Vector3(0.06, 0.04, 0.4), Vector3(0, PI / 2.0, 0), "#5a5c62")
	obox(g, Vector3(x0 + 0.3, top + 0.12, z0 + 0.5), Vector3(0.2, 0.12, 0.1), Vector3.ZERO, "#8a6a42")
	obox(g, Vector3(x0 + 0.5, top + 0.02, z0 + 1.2), Vector3(0.3, 0.03, 0.04), Vector3(0, 0.3, 0), "#6a4a30")
	obox(g, Vector3(x0 + 0.62, top + 0.035, z0 + 1.1), Vector3(0.06, 0.05, 0.12), Vector3(0, 0.3, 0), IRON)
	obox(g, Vector3(x0 + 0.4, top + 0.01, z0 + 1.6), Vector3(0.26, 0.015, 0.03), Vector3(0, -0.4, 0), "#7a7c82")
	obox(g, Vector3(x0 + 0.55, top + 0.015, z0 + 1.9), Vector3(0.16, 0.02, 0.05), Vector3(0, 0.9, 0), "#5a5c62")
	round_piece("tin", g, x0 + 0.3, z0 + 2.2, 0.06, 0.07, "#8a8c92")
	pieces[-1].y0 = top
	round_piece("cog", g, x0 + 0.6, z0 + 2.4, 0.16, 0.03, "#7a6a52")
	pieces[-1].y0 = top
	for k in 5:
		obox(g, Vector3(x0 + 0.2 + rng.randf() * 0.5, top + 0.004, z0 + 0.9 + rng.randf() * 1.4), Vector3(0.05, 0.006, 0.02),
			Vector3(0, rng.randf() * TAU, 0), "#c8a878")
	var wx: float = r[2] + 0.02
	obox(g, Vector3(wx, 1.75, (z0 + r[3]) / 2.0), Vector3(0.03, 0.9, float(r[3]) - z0 - 0.2), Vector3.ZERO, "#4a3626")
	var zz := z0 + 0.35
	for t: Array in [[0.5, 0.05, 0.36, "#8a8c92"], [0.4, 0.03, 0.5, "#6a4a30"], [0.3, 0.02, 0.3, "#7a7c82"], [0.3, 0.02, 0.3, "#7a7c82"],
			[0.25, 0.02, 0.28, "#7a7c82"], [0.45, 0.04, 0.4, "#5a5c62"]]:
		obox(g, Vector3(wx - 0.04, 1.75, zz), Vector3(0.02, float(t[0]), float(t[2]) * 0.4), Vector3(0, 0, 0.0), String(t[3]))
		zz += 0.38
	obox(g, Vector3(wx - 0.15, 2.35, (z0 + r[3]) / 2.0), Vector3(0.3, 0.04, float(r[3]) - z0), Vector3.ZERO, "#4a3626")
	for k in 4:
		obox(g, Vector3(wx - 0.15, 2.45, z0 + 0.4 + k * 0.6), Vector3(0.16, 0.18, 0.04), Vector3(0, 0, 0), "#6a6458")
	round_piece("stool", g, x0 - 0.5, z0 + 1.4, 0.2, 0.5, "#6b5236")
	quest.crafting = { "bench": r, "at": Vector3((r[0] + r[2]) / 2.0, top, (r[1] + r[3]) / 2.0), "parts": {} }
	for id: String in d.parts:
		var pd: Dictionary = d.parts[id]
		var at: Vector3
		if pd.has("on") and String(pd.on) == "shed" and quest.has("shed"):
			var sb: Array = quest.shed.bench
			at = Vector3(float(sb[0]) + 0.25, 0.85, float(sb[1]) + 0.35)
		elif pd.has("world"):
			at = Vector3(float(pd.world[0]), float(pd.get("y", 0.0)), float(pd.world[1]))
		else:
			var p := layout.to_world(String(pd.in), MapLayout._v2(pd.at))
			at = Vector3(p.x, float(pd.get("y", 0.0)), p.y)
		quest.crafting.parts[id] = { "name": pd.name, "at": at, "rect": [at.x - 0.35, at.z - 0.35, at.x + 0.35, at.z + 0.35] }


func _in_wall(r: Array) -> bool:
	for c: Dictionary in colliders:
		if c.kind == "building" and c.type == "box" and float(r[0]) < float(c.max[0]) and float(r[2]) > float(c.min[0]) 				and float(r[1]) < float(c.max[1]) and float(r[3]) > float(c.min[1]):
			return true
	return false


func _cellar() -> void:
	var d: Dictionary = layout.data.get("cellar", {})
	if d.is_empty():
		return
	var h := _floats(d.hatch)
	box(h, 0.8, "prop", { "surface": "wood" })
	var foot := layout.to_world(String(d.in), MapLayout._v2(d.foot))
	var st: Array = d.stair
	var s0 := layout.to_world(String(d.in), Vector2(float(st[0]), float(st[1])))
	var s1 := layout.to_world(String(d.in), Vector2(float(st[2]), float(st[3])))
	quest.cellar = { "in": String(d.in), "hatch": h, "wall_x": float(h[2]),
		"top": Vector3(float(h[0]) - 0.7, 0, (float(h[1]) + float(h[3])) / 2.0),
		"foot": Vector3(foot.x, 0, foot.y), "stair": [s0.x, s0.y, s1.x, s1.y], "glow": quest.get("pipe_glow", []) }


func _upstairs() -> void:
	for key: String in ["upstairs", "loft"]:
		var d: Dictionary = layout.data.get(key, {})
		if d.is_empty():
			continue
		var lo := MapLayout._v2(layout.buildings[d.from].at)
		var hi := MapLayout._v2(layout.buildings[d.in].at) + MapLayout._v2(d.get("shift", [0, 0]))
		var off := MapLayout._v2(d.get("off", [-0.9, 0.8]))
		var st := _floats(d.stair)
		var z: float = (st[1] + st[3]) / 2.0
		var top_x: float = st[0]
		var foot_x: float = st[2]
		var per := float(d.rise) / float(d.run)
		var full := (foot_x - top_x) * per
		var sw := float(d.swap)
		var h_sw := (foot_x - sw) * per
		quest[key] = { "in": String(d.in), "from": String(d.from),
			"low": [Vector3(lo.x + foot_x + 0.75, 0, lo.y + z), Vector3(lo.x + foot_x - 0.3, 0.1, lo.y + z), Vector3(lo.x + sw, h_sw, lo.y + z)],
			"high": [Vector3(hi.x + sw, h_sw - full, hi.y + z), Vector3(hi.x + top_x, 0, hi.y + z), Vector3(hi.x + top_x + off.x, 0, hi.y + z + off.y)],
			"foot_end": [lo.x + foot_x - 0.05, lo.y + st[1] - 0.05, lo.x + foot_x + 1.25, lo.y + st[3] + 0.25],
			"head_zone": [hi.x + top_x - 1.1, hi.y + st[1], hi.x + top_x + 0.1, hi.y + st[3]] }
		box([hi.x + top_x, hi.y + st[1] - 0.05, hi.x + foot_x + 0.05, hi.y + st[3] + 0.08], 1.0, "prop", { "surface": "wood" })


func _monk_statues() -> void:
	if not quest.has("lift") or not quest.lift.has("door") or not layout.buildings.has("U"):
		return
	var o := MapLayout._v2(layout.buildings.U.at)
	var at: Array = []
	for p: Vector2 in [Vector2(4.6, 6.4), Vector2(8.0, 6.4), Vector2(4.6, 13.6), Vector2(8.0, 13.6)]:
		var c := o + p
		box([c.x - 0.45, c.y - 0.45, c.x + 0.45, c.y + 0.45], 2.2, "stone")
		piece("plinth", "U", [c.x - 0.45, c.y - 0.45, c.x + 0.45, c.y + 0.45], 0.6, "#6e6a62")
		piece("plinth", "U", [c.x - 0.52, c.y - 0.52, c.x + 0.52, c.y + 0.52], 0.08, "#5e5a54", 0.6)
		for sx: float in [-0.32, 0.32]:
			var cp := Vector2(c.x + sx, c.y + 0.62)
			round_piece("candle", "U", cp.x, cp.y, 0.04, 0.2, "#e6dcc2")
			flame("U", Vector3(cp.x, 0.2, cp.y), 0.035, 0.09)
		_late_lights.append(Lamp.light(Vector3(c.x, 1.1, c.y + 1.1), "U", "candle", 2.8, 5.5, "ffb46a"))
		at.append(Vector3(c.x, 0.68, c.y))
	quest.monks = { "statues": at, "door": quest.lift.door }


func _offerings() -> void:
	var d: Dictionary = layout.data.get("offerings", {})
	if d.is_empty():
		return
	quest.offerings = {}
	for id: String in d:
		var at := Vector3(float(d[id][0]), float(d[id][1]), float(d[id][2]))
		quest.offerings[id] = { "name": String(Offerings.ITEMS.get(id, id.to_upper())), "at": at,
			"rect": [at.x - 0.3, at.z - 0.3, at.x + 0.3, at.z + 0.3] }


func _lift() -> void:
	var d: Dictionary = layout.data.get("lift", {})
	if d.is_empty():
		return
	var up: Dictionary = layout.buildings[d.up]
	var down: Dictionary = layout.buildings[d.down]
	var at := MapLayout._v2(d.at)
	var under := MapLayout._v2(d.under)
	var half := float(d.half)
	var o := Vector2(float(up.at[0]), float(up.at[1]))
	var wr: Array = d.winch
	var winch := [o.x + float(wr[0]), o.y + float(wr[1]), o.x + float(wr[2]), o.y + float(wr[3])]
	const WOOD := "#4a3626"
	const IRON := "#2a2b2f"
	var g: String = d.up
	var wh := float(up.wall_h)
	var cx := (float(winch[0]) + float(winch[2])) / 2.0
	for z: float in [float(winch[1]) + 0.25, float(winch[3]) - 0.25]:
		for s: float in [-1.0, 1.0]:
			obox(g, Vector3(cx + s * 0.32, 0.8, z), Vector3(0.16, 1.7, 0.16), Vector3(0, 0, s * 0.32), WOOD)
		obox(g, Vector3(cx, 0.08, z), Vector3(1.3, 0.16, 0.22), Vector3.ZERO, WOOD)
	obox(g, Vector3(cx, 0.1, (float(winch[1]) + float(winch[3])) / 2.0), Vector3(0.22, 0.2, float(winch[3]) - float(winch[1]) - 0.3), Vector3.ZERO, WOOD)
	obox(g, Vector3(cx - 0.55, 0.9, float(winch[1]) + 0.25), Vector3(0.12, 0.5, 0.3), Vector3.ZERO, IRON)
	box(winch, 1.6, "prop", { "surface": "wood" })
	var beam_y := wh - 0.55
	piece("beam", g, [o.x + 0.0, at.y - 0.16, o.x + float(up.size[0]), at.y + 0.16], 0.32, WOOD, beam_y)
	for x: float in [o.x + 0.26, o.x + float(up.size[0]) - 0.26]:
		obox(g, Vector3(x, beam_y / 2.0, at.y), Vector3(0.2, beam_y, 0.2), Vector3.ZERO, WOOD)
	obox(g, Vector3(at.x, beam_y - 0.2, at.y), Vector3(0.12, 0.4, 0.36), Vector3.ZERO, IRON)
	for e: Array in [[at.x - half - 0.08, at.y - half - 0.08, at.x + half + 0.08, at.y - half], [at.x - half - 0.08, at.y + half, at.x + half + 0.08, at.y + half + 0.08],
			[at.x - half - 0.08, at.y - half, at.x - half, at.y + half], [at.x + half, at.y - half, at.x + half + 0.08, at.y + half]]:
		piece("furn", g, e, 0.05, IRON)
	quest.lift = {
		"up": d.up, "down": d.down, "half": half, "under": under, "depth": float(d.get("depth", 10.0)),
		"top": Vector3(at.x, 0, at.y), "bottom": Vector3(at.x + under.x, 0, at.y + under.y),
		"rect": [at.x - half, at.y - half, at.x + half, at.y + half],
		"winch": winch, "drum": Vector3(cx, 1.05, (float(winch[1]) + float(winch[3])) / 2.0), "pulley": Vector3(at.x, beam_y - 0.35, at.y),
		"ceiling": float(down.wall_h), "wall_h": wh, "parts": {}, "broken": bool(d.get("broken", true)),
	}
	for id: String in d.parts:
		var pd: Dictionary = d.parts[id]
		if pd.has("held"):
			quest.lift.parts[id] = { "name": pd.name, "held": String(pd.held), "at": Vector3.ZERO, "rect": [1e6, 1e6, 1e6, 1e6] }
			continue
		var p: Vector2 = MapLayout._v2(pd.world) if pd.has("world") else layout.to_world(String(pd.in), MapLayout._v2(pd.at))
		quest.lift.parts[id] = { "name": pd.name, "at": Vector3(p.x, 0, p.y), "rect": [p.x - 0.45, p.y - 0.45, p.x + 0.45, p.y + 0.45] }
	if d.has("bell_hook"):
		var bh: Array = d.bell_hook
		quest.lift.bell_hook = Vector3(float(bh[0]), float(bh[2]), float(bh[1]) + WALL_T / 2.0 + 0.04)
	var gd: Dictionary = d.get("gaoler", {})
	if not gd.is_empty():
		quest.lift.gaoler = { "beat": MapLayout._v2(gd.beat), "r": float(gd.r),
			"patrol": (gd.get("patrol", []) as Array).map(func(p: Array) -> Vector2: return MapLayout._v2(p)) }
	var dd: Dictionary = d.get("door", {})
	if not dd.is_empty():
		var dp := layout.to_world(String(d.down), MapLayout._v2(dd.at))
		var w := float(dd.width)
		quest.lift.door = { "at": Vector3(dp.x, 0, dp.y), "width": w, "h": float(dd.h), "rect": [dp.x - 0.3, dp.y - w / 2.0, dp.x + 0.6, dp.y + w / 2.0] }


func _is_water_gap(key: String, vertical: bool, e: float, g0: float, g1: float) -> bool:
	var mid := (g0 + g1) / 2.0
	var p := Vector2(e, mid) if vertical else Vector2(mid, e)
	if not layout.buildings.has(key):
		return false
	var bd: Dictionary = layout.buildings[key]
	var o := Vector2(float(bd.at[0]), float(bd.at[1]))
	for wr: Array in bd.get("water", []) + ([bd.pond] if bd.has("pond") else []):
		if Rect2(o.x + float(wr[0]), o.y + float(wr[1]), float(wr[2]) - float(wr[0]), float(wr[3]) - float(wr[1])).grow(0.01).has_point(p):
			return true
	return false


func _window(key: String, band: Callable, op: Dictionary, t: float, trim: String, ln: Dictionary) -> void:
	var a: float = op.a
	var b: float = op.b
	var sill: float = op.sill
	var head: float = op.head
	var ft := t / 2.0 + 0.04
	if String(op.get("style", "")) != "":
		_stained(key, band, op, ln)
	else:
		piece("trim", key, band.call(a, b, -0.015, 0.015), head - sill, "#1a2228", sill, ln)
	piece("trim", key, band.call(a - 0.08, b + 0.08, -ft - 0.05, ft + 0.05), 0.08, trim, sill - 0.05, ln)
	piece("trim", key, band.call(a - 0.07, a + 0.005, -ft, ft), head - sill, trim, sill, ln)
	piece("trim", key, band.call(b - 0.005, b + 0.07, -ft, ft), head - sill, trim, sill, ln)
	piece("trim", key, band.call(a - 0.07, b + 0.07, -ft, ft), 0.07, trim, head, ln)
	match String(op.get("style", "")):
		"rose":
			return
		"hymn":
			in_era(Era.PAST, _mullions.bind(key, band, op, trim, ln))
		_:
			_mullions(key, band, op, trim, ln)


func _mullions(key: String, band: Callable, op: Dictionary, trim: String, ln: Dictionary) -> void:
	var a: float = op.a
	var b: float = op.b
	var sill: float = op.sill
	var head: float = op.head
	var mid := (a + b) / 2.0
	piece("trim", key, band.call(mid - 0.025, mid + 0.025, -0.03, 0.03), head - sill, trim, sill, ln)
	piece("trim", key, band.call(a, b, -0.03, 0.03), 0.05, trim, (sill + head) / 2.0 - 0.025, ln)


const GLASS := ["#8a1e24", "#1f3f8a", "#b8862a", "#2a6a3a", "#5a2a7a", "#a84a1a"]


func _stained(key: String, band: Callable, op: Dictionary, ln: Dictionary) -> void:
	var a: float = op.a
	var b: float = op.b
	var sill: float = op.sill
	var head: float = op.head
	var lead := "#15181a"
	piece("trim", key, band.call(a, b, -0.01, 0.01), head - sill, lead, sill, ln)
	if op.style == "hymn":
		in_era(Era.PAST, _panes.bind(key, band, op, ln))
	else:
		_panes(key, band, op, ln)


func _panes(key: String, band: Callable, op: Dictionary, ln: Dictionary) -> void:
	var a: float = op.a
	var b: float = op.b
	var sill: float = op.sill
	var head: float = op.head
	var cols := 2
	var rows := maxi(2, roundi((head - sill) / 0.42))
	if op.style == "rose":
		cols = 5
		rows = 3
	var pw := (b - a) / cols
	var ph := (head - sill) / rows
	var seed_ := int(absf(a) * 13.0 + absf(sill) * 7.0)
	for i in cols:
		for j in rows:
			var k := (seed_ + i * 3 + j * 5 + (i * j)) % GLASS.size()
			if (seed_ + i * 7 + j * 11) % 9 == 0:
				continue
			var col: String = GLASS[k]
			if op.style == "rose":
				var d := Vector2((i + 0.5) / cols - 0.5, (j + 0.5) / rows - 0.5) * Vector2(1.0, 0.55 * rows / cols * 2.0)
				col = "#c89a2a" if d.length() < 0.12 else (GLASS[(i + j) % 2] if d.length() < 0.36 else GLASS[(i * 2 + j) % GLASS.size()])
			piece("glass", key, band.call(a + i * pw + 0.025, a + (i + 1) * pw - 0.025, -0.02, 0.02), ph - 0.05, col,
				sill + j * ph + 0.025, ln)


func _floor(key: String, r: Array, look: Dictionary, holes := []) -> void:
	for rc: Array in cut(r, holes):
		piece("floor", key, rc, 0.0, String(look.get("floor", "#4a3d2c")))
	var sc: String = look.get("floor_seam", "")
	if sc == "":
		return
	var seams: Array = []
	if look.get("floor_kind", "planks") == "flags":
		var x: float = r[0] + 1.0
		while x < r[2] - 0.05:
			seams.append([x - 0.02, r[1], x + 0.02, r[3]])
			x += 1.0
		var z: float = r[1] + 1.0
		while z < r[3] - 0.05:
			seams.append([r[0], z - 0.02, r[2], z + 0.02])
			z += 1.0
	else:
		var z: float = r[1] + 0.45
		while z < r[3] - 0.1:
			seams.append([r[0], z - 0.0125, r[2], z + 0.0125])
			z += 0.45
	for sr: Array in seams:
		for rc: Array in cut(sr, holes):
			piece("floorseam", key, rc, 0.0, sc)


func _tower(key: String, o: Vector2, tw: Dictionary, wh: float, look: Dictionary, rf: Dictionary) -> void:
	var r: Array = tw.rect
	var x0 := o.x + float(r[0])
	var z0 := o.y + float(r[1])
	var x1 := o.x + float(r[2])
	var z1 := o.y + float(r[3])
	var th := float(tw.h)
	var t := WALL_T
	var col: String = look.get("wall", "#8a8478")
	for s: Array in [[x0 - t / 2, z0 - t / 2, x1 + t / 2, z0 + t / 2], [x0 - t / 2, z1 - t / 2, x1 + t / 2, z1 + t / 2],
			[x0 - t / 2, z0, x0 + t / 2, z1], [x1 - t / 2, z0, x1 + t / 2, z1]]:
		piece("wall", key, s, th - wh, col, wh, { "line": [0.0] })
	for corner: Vector2 in [Vector2(x0, z0), Vector2(x1, z0), Vector2(x0, z1), Vector2(x1, z1)]:
		piece("post", key, [corner.x - 0.22, corner.y - 0.22, corner.x + 0.22, corner.y + 0.22], th + 0.1 - wh, look.get("trim", "#4a4844"), wh,
			{ "line": [0.0] })
	piece("roof", key, [x0 - 0.3, z0 - 0.3, x1 + 0.3, z1 + 0.3], float(tw.spire), String(rf.get("color", "#3a3c40")), th, { "spire": true })


const DOOR_H := 2.4


func _door_frame(key: String, vertical: bool, e: float, g0: float, g1: float, h: float, outside: bool, t := 0.2) -> void:
	if _is_water_gap(key, vertical, e, g0, g1):
		return
	var post := 0.22
	var wood: String = (layout.buildings.get(key, {}) as Dictionary).get("look", {}).get("frame", "#9a7448")
	var along := [[g0 - post, g0 + 0.01], [g1 - 0.01, g1 + post], [g0 - post, g1 + post]]
	for k in 3:
		var s0: float = along[k][0]
		var s1: float = along[k][1]
		var r := [e - t, s0, e + t, s1] if vertical else [s0, e - t, s1, e + t]
		if k < 2:
			piece("doorpost", key, r, h, wood)
		else:
			piece("doorpost", key, r, 0.22, wood, h - 0.22)
	if outside:
		var r := [e - 0.7, g0, e + 0.7, g1] if vertical else [g0, e - 0.7, g1, e + 0.7]
		piece("threshold", key, r, 0.04, "#b9ae96")


func _thing(key: String, o: Vector2, t: Dictionary) -> void:
	var r: Array = t.rect
	var x0 := o.x + float(r[0])
	var z0 := o.y + float(r[1])
	var x1 := o.x + float(r[2])
	var z1 := o.y + float(r[3])
	match String(t.kind):
		"pews":
			var mid := (x0 + x1) / 2.0
			var z := z0
			while z < z1 - 0.2:
				for span: Array in [[x0, mid - 0.8], [mid + 0.8, x1]]:
					var p := [span[0], z, span[1], z + 0.5]
					box(p, 0.9, "prop", { "surface": "wood" })
					piece("pew", key, p, 0.9, "#6b5236")
				z += 1.1
		_:
			var h := { "bar": 1.1, "biers": 0.8, "sacks": 1.0 }.get(t.kind, 1.0) as float
			box([x0, z0, x1, z1], h, "prop", { "surface": "wood" })
			piece(String(t.kind), key, [x0, z0, x1, z1], h, "#6b5236")


func _dressing() -> void:
	var n := 0
	for d: Dictionary in layout.data.get("dressing", []):
		var g: String = d.area
		n += 1
		match String(d.kind):
			"campfire":
				var p := Vector2(float(d.at[0]), float(d.at[1]))
				circle(p.x, p.y, 0.6, 0.4, "stone")
				for k in 8:
					var a := TAU * k / 8.0
					round_piece("stone", g, p.x + cos(a) * 0.62, p.y + sin(a) * 0.62, 0.16, 0.2, ["#34312d", "#3e3a35"][k % 2])
				for k in 5:
					var a := TAU * k / 5.0 + 0.3
					obox(g, Vector3(p.x + cos(a) * 0.24, 0.13, p.y + sin(a) * 0.24), Vector3(0.52, 0.1, 0.1), Vector3(0, -a, -0.3), ["#2a1e16", "#1c1512"][k % 2])
				var fire := Vector3(p.x, 0.1, p.y)
				flame(g, fire, 0.36, 0.6)
				coals(g, [p.x - 0.4, p.y - 0.4, p.x + 0.4, p.y + 0.4], 0.04, 0.03, fire)
			"leanto", "boat":
				var h := { "leanto": 1.0, "boat": 0.8 }[d.kind] as float
				box(_floats(d.rect), h, "prop", { "surface": "wood" })
			"stall":
				var r := _floats(d.rect)
				box(r, 1.0, "prop", { "surface": "wood" })
				piece("stall", g, r, 1.0, "#6a5236")
				for corner: Vector2 in [Vector2(r[0], r[1]), Vector2(r[2], r[1]), Vector2(r[0], r[3]), Vector2(r[2], r[3])]:
					round_piece("post", g, corner.x, corner.y, 0.06, 2.1, "#3a2a1c")
				piece("awning", g, [r[0] - 0.3, r[1] - 0.3, r[2] + 0.3, r[3] + 0.3], 0.08, ["#7a3a2a", "#3a5a6a", "#6a5a2a"][n % 3], 2.1)
			"crate":
				var p := Vector2(float(d.at[0]), float(d.at[1]))
				var r := [p.x - 0.4, p.y - 0.4, p.x + 0.4, p.y + 0.4]
				box(r, 0.8, "prop", { "surface": "wood" })
				piece("crate", g, r, 0.8, "#6b5236")
			"netrack":
				box(_floats(d.rect), 1.8, "prop", { "noRay": true, "surface": "wood" })
			"ruin":
				var ruin := func() -> void:
					_ruin(g, _floats(d.rect), String(d.get("door", "s")), String(d.get("wall", "#6e6c66")), float(d.get("h", 1.0)))
					if bool(d.get("burnt", false)):
						_burnt(g, _floats(d.rect))
				if d.has("whole"):
					in_era(Era.ALWAYS & ~whole_era(d), ruin)
					in_era(whole_era(d), _whole.bind(String(d.name), _floats(d.rect), String(d.get("door", "s")), d.whole))
				else:
					ruin.call()
			"cottage":
				var r := _floats(d.rect)
				box(r, 2.6, "building")
				piece("block", g, r, 2.6, "#7a6a52")
				var id := "cot%d" % n
				occluders[id] = { "kind": "building", "name": "COTTAGE", "h": 2.6, "areas": [[r[0], r[2], r[1], r[3]]], "rooms": [] }
				roofs[id] = { "kind": "building", "h": 2.6, "rects": [[r[0], r[2], r[1], r[3]]] }
				piece("roof", id, r, 1.6, "#6e5a34", 2.6, { "ridge": "z", "ov": 0.35, "shingle": "#58482a", "gable": "#7a6a52" })
			"charnel":
				var r := _floats(d.rect)
				if String(d.get("style", "")) == "tomb":
					_tomb_building(g, d)
					continue
				box(r, 3.0, "building")
				piece("block", g, r, 3.0, "#6c677c")
				occluders["charnel"] = { "kind": "building", "name": d.name, "h": 3.0, "areas": [[r[0], r[2], r[1], r[3]]], "rooms": [] }
				roofs["charnel"] = { "kind": "building", "h": 3.0, "rects": [[r[0], r[2], r[1], r[3]]] }
				piece("roof", "charnel", r, 1.4, "#3a3c40", 3.0, { "ridge": "x", "ov": 0.3, "shingle": "#2e3034", "gable": "#6c677c" })
			"shed":
				_shed("shed%d" % n, g, d)
			"toolshed":
				_toolshed(g, d)
			"house":
				_house(g, d, n)
			"square":
				_square_dress(g)
			"smithy":
				_smithy(g, d)
			"cart":
				_cart(g, d)
			"shrine":
				in_era(Era.PRESENT, _shrine.bind(g, d))
			"keeper_shed":
				_keeper_shed(g, d)
			"bell":
				_bell(g, d)
			"desk":
				_desk(g, d)
			"fletcher":
				_fletcher(g, d)
			"gibbet":
				_gibbet(g, Vector2(float(d.at[0]), float(d.at[1])))
			"well":
				circle(float(d.at[0]), float(d.at[1]), float(d.r), 1.0, "stone")
				round_piece("well", g, float(d.at[0]), float(d.at[1]), float(d.r), 1.0, "#6a675e")
			"graves":
				GraveDress.graves(self, g, d)
			"yew":
				var p := Vector2(float(d.at[0]), float(d.at[1]))
				circle(p.x, p.y, 0.5, 4.5, "tree")
				trees.append([p.x, p.y, float(d.r), 4.8])
				round_piece("tree", g, p.x, p.y, float(d.r), 4.8, "#22331f")
				b_style("pine")
			"orchard":
				_orchard(g, d)
			"glade":
				_glade(g, d)
			"hive":
				circle(float(d.at[0]), float(d.at[1]), 0.35, 0.8, "prop", { "surface": "wood" })
				round_piece("hive", g, float(d.at[0]), float(d.at[1]), 0.35, 0.8, "#b08a3a")
			"butt":
				var bx := float(d.at[0])
				var bz := float(d.at[1])
				circle(bx, bz, 0.38, 1.0, "prop", { "surface": "wood" })
				round_piece("barrel", g, bx, bz, 0.38, 0.95, "#5a4430")
				for hy: float in [0.2, 0.75]:
					round_piece("hoop", g, bx, bz, 0.395, 0.05, "#3a3b40")
					pieces[-1].y0 = hy
				round_piece("lid", g, bx, bz, 0.36, 0.04, "#4a3626")
				pieces[-1].y0 = 0.95
				if d.get("handle", false) and quest.has("odditron"):
					quest.odditron.handle = { "at": Vector3(bx, 0.5, bz), "rect": [bx - 0.4, bz - 0.4, bx + 0.4, bz + 0.4], "hidden": true }
			"jetty":
				piece("deck", g, _floats(d.rect), 0.3, "#6b5536", -0.27)
			"deadtree":
				var at := MapLayout._v2(d.at)
				in_era(Era.PRESENT, _dead_tree.bind(g, at))
				in_era(Era.PAST, _before_it_died.bind(g, at))
			"drowned_roof":
				var xs: Array = d.poly.map(func(p: Array) -> float: return float(p[0]))
				var zs: Array = d.poly.map(func(p: Array) -> float: return float(p[1]))
				var r := [xs.min(), zs.min(), xs.max(), zs.max()]
				in_era(Era.PRESENT, _drowned_roof.bind(g, r))
				in_era(Era.PAST, _whole.bind(String(d.name), r, "s", d.whole))


const RUIN_T := 0.4
const RUIN_DOOR := 1.8


static func ruin_sides(r: Array) -> Dictionary:
	return {
		"n": [r[0], r[1], r[2], r[1] + RUIN_T], "s": [r[0], r[3] - RUIN_T, r[2], r[3]],
		"w": [r[0], r[1], r[0] + RUIN_T, r[3]], "e": [r[2] - RUIN_T, r[1], r[2], r[3]],
	}


static func ruin_door(r: Array, door: String) -> Vector2:
	var horiz := door == "n" or door == "s"
	var mid: float = (r[0] + r[2]) / 2.0 if horiz else (r[1] + r[3]) / 2.0
	return Vector2(mid - RUIN_DOOR / 2.0, mid + RUIN_DOOR / 2.0)


static func ruin_walls(r: Array, door: String) -> Array:
	var out: Array = []
	var sides := ruin_sides(r)
	for k: String in sides:
		var s: Array = sides[k]
		if k != door:
			out.append(s)
			continue
		var gap := ruin_door(r, door)
		out.append_array(cut(s, [[gap.x, s[1] - 1, gap.y, s[3] + 1]] if k == "n" or k == "s" else [[s[0] - 1, gap.x, s[2] + 1, gap.y]]))
	return out


func _ruin(g: String, r: Array, door: String, col := "#6e6c66", h := 1.0) -> void:
	for p: Array in ruin_walls(r, door):
		box(p, h, "stone")
		_ragged(g, p, h, col)


static func wholes(layout_: MapLayout) -> Array:
	var out: Array = []
	for d: Dictionary in layout_.data.get("dressing", []):
		if String(d.kind) == "ruin" and d.has("whole"):
			var r := _floats(d.rect)
			out.append({ "name": String(d.whole.name), "rect": Rect2(r[0], r[1], r[2] - r[0], r[3] - r[1]), "era": whole_era(d) })
	for key: String in layout_.buildings:
		var b: Dictionary = layout_.buildings[key]
		if b.has("past"):
			out.append({ "name": String(b.past.name), "rect": b.rect, "era": Era.PAST })
	return out


static func whole_era(d: Dictionary) -> int:
	return Era.PAST | (Era.AFTER if bool(d.whole.get("after", true)) else 0)


func _ruins_in_the_present() -> void:
	for d: Dictionary in layout.data.get("dressing", []):
		if d.kind != "ruin" or not d.has("whole"):
			continue
		var present := Era.ALWAYS & ~whole_era(d)
		var r := _floats(d.rect)
		var inside := Rect2(r[0], r[1], r[2] - r[0], r[3] - r[1])
		for p: Dictionary in pieces:
			if not p.has("era") and p.kind != "ground" and inside.has_point(_centre(p)):
				p.era = present
		for c: Dictionary in colliders:
			if not c.has("era") and inside.has_point(EraWorld.rect_of(c).get_center()):
				c.era = present


func _the_lab_is_this_summers() -> void:
	if not quest.has("lab"):
		return
	var key := String(quest.lab.room)
	var r: Array = quest.lab.rect
	var room := Rect2(r[0], r[1], r[2] - r[0], r[3] - r[1])
	var dated := pieces.filter(func(p: Dictionary) -> bool: return String(p.group) == key)
	dated.append_array(lights.filter(func(l: Dictionary) -> bool: return String(l.get("area", "")) == key))
	dated.append_array((quest.get("journals", []) as Array).filter(func(j: Dictionary) -> bool: return room.has_point(j.at)))
	var within_its_walls := room.grow(-WALL_T)
	dated.append_array(colliders.filter(func(c: Dictionary) -> bool: return within_its_walls.has_point(EraWorld.rect_of(c).get_center())))
	for d: Dictionary in dated:
		if not d.has("era"):
			d.era = Era.PRESENT


const YOUNGER := { "tall": 0.55, "wide": 0.6, "trunk": 0.6, "lighter": 0.12 }
const SAPLING := { "h": 2.3, "r": 0.62, "color": "#5a7a3a" }


func _sixty_years_younger() -> void:
	var not_planted_yet := {}
	for p: Dictionary in pieces.filter(func(q: Dictionary) -> bool: return q.kind in ["tree", "fruit_tree", "stump"] and not q.has("era")):
		p.era = Era.PRESENT
		if String(p.get("style", "")) == "young":
			not_planted_yet[Vector2(float(p.at[0]), float(p.at[1]))] = true
			continue
		var y := p.duplicate()
		y.era = Era.PAST
		if p.kind == "tree":
			y.h = float(p.h) * YOUNGER.tall
			y.r = float(p.r) * YOUNGER.wide
			y.trunk = YOUNGER.trunk
			y.color = Color(String(p.color)).lightened(YOUNGER.lighter).to_html(false)
		else:
			y.merge({ "kind": "fruit_tree", "style": "young", "seed": hash(p.at), "y0": 0.0 }, true)
			y.merge(SAPLING, true)
		pieces.append(y)
	for c: Dictionary in colliders:
		if c.type == "circle" and not c.has("era") and not_planted_yet.has(Vector2(float(c.pos[0]), float(c.pos[1]))):
			c.era = Era.PRESENT


func _before_it_died(g: String, at: Vector2) -> void:
	round_piece("tree", g, at.x, at.y, 1.3, 3.6, "#4a5a2e")
	b_style("round")


static func _centre(p: Dictionary) -> Vector2:
	if p.has("rect"):
		return Vector2((float(p.rect[0]) + float(p.rect[2])) / 2.0, (float(p.rect[1]) + float(p.rect[3])) / 2.0)
	if p.has("at"):
		var at: Array = p.at
		return Vector2(float(at[0]), float(at[2] if at.size() > 2 else at[1]))
	return Vector2.INF


func _whole(id: String, r: Array, door: String, w: Dictionary) -> void:
	var wh := float(w.wall_h)
	var wall := String(w.wall)
	var foot := [r[0], r[2], r[1], r[3]]
	occluders[id] = { "kind": "building", "name": String(w.name), "h": wh, "areas": [foot], "rooms": [] }
	roofs[id] = { "kind": "building", "h": wh, "rects": [foot] }
	var rf: Dictionary = w.roof
	piece("roof", id, r, float(rf.rise), String(rf.color), wh, { "ridge": "x" if r[2] - r[0] >= r[3] - r[1] else "z",
		"ov": float(rf.ov), "shingle": String(rf.shingle), "gable": wall })
	var t := RUIN_T
	for p: Array in ruin_walls(r, door):
		box(p, wh, "building")
		var along_x: bool = p[2] - p[0] > p[3] - p[1]
		var lo: float = p[0] if along_x else p[1]
		var hi: float = p[2] if along_x else p[3]
		lo += t if is_equal_approx(lo, r[0] if along_x else r[1]) else 0.0
		hi -= t if is_equal_approx(hi, r[2] if along_x else r[3]) else 0.0
		var body := [lo, p[1], hi, p[3]] if along_x else [p[0], lo, p[2], hi]
		var ln := [2.0, (p[1] + p[3]) / 2.0] if along_x else [1.0, (p[0] + p[2]) / 2.0]
		piece("wall", id, body, wh, wall, 0.0, { "line": ln, "ends_hidden": true })
	_corner_posts(id, [r[0] + t / 2.0, r[1] + t / 2.0, r[2] - t / 2.0, r[3] - t / 2.0], t / 2.0 + 0.05, wh, String(w.post))
	var gap := ruin_door(r, door)
	var sides := ruin_sides(r)
	var s: Array = sides[door]
	var vertical := door == "e" or door == "w"
	var e: float = (s[0] + s[2]) / 2.0 if vertical else (s[1] + s[3]) / 2.0
	_door_frame(id, vertical, e, gap.x, gap.y, DOOR_H, true, t / 2.0 + 0.06)
	piece("wall", id, [e - t / 2.0, gap.x, e + t / 2.0, gap.y] if vertical else [gap.x, e - t / 2.0, gap.y, e + t / 2.0], wh - DOOR_H, wall,
		DOOR_H, { "line": [1.0, e] if vertical else [2.0, e] })
	_floor(id, [r[0] + t, r[1] + t, r[2] - t, r[3] - t], w, (w.get("holes", []) as Array).map(_floats))


func _ragged(g: String, r: Array, h: float, col: String) -> void:
	var r2 := RandomNumberGenerator.new()
	r2.seed = hash(Vector2i(int(r[0] * 10.0), int(r[1] * 10.0)))
	var along_x: bool = r[2] - r[0] >= r[3] - r[1]
	var len_: float = (r[2] - r[0]) if along_x else (r[3] - r[1])
	var t: float = (r[3] - r[1]) if along_x else (r[2] - r[0])
	var c0 := Color(col)
	var s := 0.0
	while s < len_ - 0.01:
		var w := minf(r2.randf_range(0.55, 1.3), len_ - s)
		var hh := h * r2.randf_range(0.5, 1.25)
		var m: float = s + w / 2.0
		var at := Vector3(r[0] + m, hh / 2.0, (r[1] + r[3]) / 2.0) if along_x else Vector3((r[0] + r[2]) / 2.0, hh / 2.0, r[1] + m)
		var sz := Vector3(w + 0.02, hh, t) if along_x else Vector3(t, hh, w + 0.02)
		var c := c0.darkened(r2.randf_range(0.0, 0.14)) if r2.randf() < 0.6 else c0.lightened(r2.randf_range(0.0, 0.06))
		obox(g, at, sz, Vector3.ZERO, c.to_html(false))
		if r2.randf() < 0.35:
			obox(g, at + Vector3(r2.randf_range(-0.1, 0.1), hh / 2.0 + 0.06, 0), Vector3(sz.x * 0.7 + 0.08, 0.12, sz.z * 0.7 + 0.08) if along_x
				else Vector3(sz.x * 0.7 + 0.08, 0.12, sz.z * 0.7 + 0.08), Vector3(0, r2.randf_range(-0.1, 0.1), 0), c0.darkened(0.1).to_html(false))
		elif r2.randf() < 0.4:
			obox(g, at + Vector3(0, hh / 2.0 + 0.012, 0), Vector3(sz.x * 0.8, 0.025, sz.z * 0.8), Vector3(0, r2.randf_range(-0.2, 0.2), 0), "#3e4e2c")
		if r2.randf() < 0.3:
			var side := 1.0 if r2.randf() < 0.5 else -1.0
			var q := at + (Vector3(0, 0, side * (t / 2.0 + r2.randf_range(0.25, 0.6))) if along_x else Vector3(side * (t / 2.0 + r2.randf_range(0.25, 0.6)), 0, 0))
			obox(g, Vector3(q.x, 0.1, q.z), Vector3(r2.randf_range(0.25, 0.4), 0.2, r2.randf_range(0.18, 0.3)),
				Vector3(r2.randf_range(-0.2, 0.2), r2.randf() * TAU, r2.randf_range(-0.2, 0.2)), c.darkened(0.05).to_html(false))
		s += w


func _burnt(g: String, r: Array) -> void:
	var c := Vector2((r[0] + r[2]) / 2.0, (r[1] + r[3]) / 2.0)
	piece("floor", g, [r[0] + 0.4, r[1] + 0.4, r[2] - 0.4, r[3] - 0.4], 0.0, "#2a2622")
	for k in 6:
		var a := rng.randf_range(-0.6, 0.6) + (PI / 2.0 if k % 2 == 0 else 0.0)
		var p := Vector3(c.x + rng.randf_range(-1.6, 1.6), 0.12 + 0.12 * (k % 3), c.y + rng.randf_range(-1.4, 1.4))
		obox(g, p, Vector3(3.2, 0.2, 0.22), Vector3(0, a, rng.randf_range(-0.25, 0.25)), ["#1a1614", "#241e1a", "#2e2620"][k % 3])
	for k in 5:
		obox(g, Vector3(c.x + rng.randf_range(-2.0, 2.0), 0.03, c.y + rng.randf_range(-1.8, 1.8)), Vector3(0.7, 0.05, 0.5),
			Vector3(0, rng.randf() * TAU, 0), "#4a4642")
	var st := Vector2(r[0] + 0.75, c.y + 1.2)
	box([st.x - 0.45, st.y - 0.45, st.x + 0.45, st.y + 0.45], 3.6, "stone")
	obox(g, Vector3(st.x, 1.8, st.y), Vector3(0.9, 3.6, 0.9), Vector3.ZERO, "#3a3632")
	obox(g, Vector3(st.x, 3.66, st.y), Vector3(1.0, 0.12, 1.0), Vector3.ZERO, "#2a2622")


func _shed(id: String, g: String, d: Dictionary) -> void:
	var r := _floats(d.rect)
	var t := WALL_T
	var open: String = d.get("open", "w")
	var sides := {
		"n": [r[0], r[1], r[2], r[1] + t], "s": [r[0], r[3] - t, r[2], r[3]],
		"w": [r[0], r[1], r[0] + t, r[3]], "e": [r[2] - t, r[1], r[2], r[3]],
	}
	for k: String in sides:
		if k == open:
			continue
		box(sides[k], 2.5, "building")
		piece("wall", g, sides[k], 2.5, "#7a746a")
	var rr := [r[0], r[2], r[1], r[3]]
	occluders[id] = { "kind": "building", "name": d.name, "h": 2.5, "areas": [rr], "rooms": [rr] }
	roofs[id] = { "kind": "building", "h": 2.5, "rects": [rr] }
	piece("floor", g, r, 0.0, "#4a4238")
	piece("roof", id, r, 1.2, "#4e4842", 2.5, { "ridge": "x" if r[2] - r[0] >= r[3] - r[1] else "z", "ov": 0.3,
		"shingle": "#3e3a36", "gable": "#7a746a" })


func _power() -> void:
	var d: Dictionary = layout.data.get("power", {})
	if d.is_empty():
		return
	const COPPER := "#8a5232"
	const IRON := "#2b2a28"
	const EDGE := "#3d3a35"
	const BRASS := "#8a7040"
	const PORC := "#e0dcd0"
	const POLE := "#4a3a2a"
	var e := MapLayout._v2(d.engine)
	var g := layout.area_at(e.x, e.y)
	box([e.x - 0.7, e.y - 1.0, e.x + 0.7, e.y + 1.0], 1.4, "prop", { "surface": "metal" })
	obox(g, Vector3(e.x, 0.15, e.y), Vector3(1.4, 0.3, 2.0), Vector3.ZERO, "#5a5650")
	obox(g, Vector3(e.x, 0.8, e.y), Vector3(1.0, 1.0, 1.5), Vector3.ZERO, IRON)
	for k in 5:
		obox(g, Vector3(e.x, 0.8, e.y - 0.5 + k * 0.25), Vector3(1.06, 1.06, 0.09), Vector3.ZERO, COPPER)
	for s: float in [-1.0, 1.0]:
		obox(g, Vector3(e.x, 0.8, e.y + s * 0.8), Vector3(0.8, 0.8, 0.1), Vector3(0, 0, 0.785), BRASS)
		for k in 8:
			var a := TAU * k / 8.0
			obox(g, Vector3(e.x + cos(a) * 0.42, 0.8 + sin(a) * 0.42, e.y + s * 0.77), Vector3(0.05, 0.05, 0.05), Vector3.ZERO, EDGE)
	obox(g, Vector3(e.x, 0.8, e.y + 0.95), Vector3(0.12, 0.12, 0.25), Vector3.ZERO, EDGE)
	obox(g, Vector3(e.x + 0.6, 1.2, e.y - 0.9), Vector3(0.06, 1.2, 0.06), Vector3.ZERO, EDGE)
	obox(g, Vector3(e.x + 0.6, 1.85, e.y - 0.9), Vector3(0.3, 0.3, 0.07), Vector3.ZERO, BRASS)
	obox(g, Vector3(e.x + 0.6, 1.85, e.y - 0.86), Vector3(0.22, 0.22, 0.01), Vector3.ZERO, "#2a2a24")
	var ax := Vector3(float(d.axle[0]), float(d.axle[2]), float(d.axle[1]))
	var px := ax.x + 2.2
	if not layout.data.has("mill"):
		obox(g, Vector3(e.x, 0.8, e.y + 1.1), Vector3(0.5, 0.5, 0.1), Vector3(0, 0, 0.3), "#5a4430")
		obox(g, Vector3(e.x + 0.58, 1.82, e.y - 0.85), Vector3(0.012, 0.1, 0.008), Vector3(0, 0, 0.6), "#b03a2a")
		obox(g, Vector3((ax.x + px) / 2.0, ax.y, ax.z), Vector3(px - ax.x, 0.22, 0.22), Vector3.ZERO, "#4a3826")
		for k in 6:
			obox(g, Vector3(px, ax.y, ax.z), Vector3(0.14, 1.3, 0.22), Vector3(TAU * k / 12.0, 0, 0), "#5a4430")
		var bz: float = e.y + 1.6
		for k in 9:
			var a := TAU * k / 9.0
			obox(g, Vector3(e.x + 0.9 + cos(a) * 0.45, 0.02, bz + sin(a) * 0.3), Vector3(0.14, 0.015, 0.35), Vector3(0, a + PI / 2.0, 0), "#3a2418")
	var lines: Array = []
	var main_pts: Array = []
	for pd: Dictionary in d.get("pipes", []):
		var pts := _pipe(pd.pts, float(pd.get("w", 1.0)))
		var d0 := 0.0
		if not main_pts.is_empty():
			var st0 := MapLayout._v2(pd.pts[0])
			var run := 0.0
			for i in main_pts.size():
				if i > 0:
					run += (main_pts[i] as Vector3).distance_to(main_pts[i - 1])
				if Vector2((main_pts[i] as Vector3).x, (main_pts[i] as Vector3).z).distance_to(st0) < 0.6:
					d0 = run
					break
		else:
			main_pts = pts
		lines.append({ "name": String(pd.name), "pts": pts, "w": float(pd.get("w", 1.0)), "d0": d0 })
	var organ := []
	var tops: Array = []
	for i in range(0, main_pts.size(), 4):
		if (main_pts[i] as Vector3).y > 0.0:
			tops.append((main_pts[i] as Vector3) + Vector3(0, 0.15, 0))
	quest.power = { "engine": Vector3(e.x, 0, e.y), "pipes": lines, "tops": tops, "organ": organ,
		"axle": ax, "pulley": Vector3(px, ax.y, ax.z), "engine_pulley": Vector3(e.x, 0.8, e.y + 1.1),
		"dial": Vector3(e.x + 0.6, 1.85, e.y - 0.85), "belt": Vector3(e.x + 0.9, 0.02, e.y + 1.6) }


func _dead_tree(g: String, at: Vector2) -> void:
	const BARK := "#3a3326"
	var r2 := RandomNumberGenerator.new()
	r2.seed = hash(Vector2i(roundi(at.x * 10.0), roundi(at.y * 10.0)))
	var lean := Vector3(r2.randf_range(-0.14, 0.14), r2.randf_range(0.0, TAU), 0.0)
	var up := Basis.from_euler(lean) * Vector3.UP
	var h := r2.randf_range(2.6, 3.4)
	var base := Vector3(at.x, -0.4, at.y)
	obox(g, base + up * (h / 2.0), Vector3(0.34, h, 0.34), lean, BARK)
	var snag := lean + Vector3(r2.randf_range(-0.3, 0.3), 0.0, r2.randf_range(-0.3, 0.3))
	obox(g, base + up * h + Basis.from_euler(snag) * Vector3.UP * 0.3, Vector3(0.18, 0.6, 0.18), snag, BARK)
	for k in 3:
		var arm := Vector3(r2.randf_range(0.75, 1.1), lean.y + TAU * k / 3.0 + r2.randf_range(-0.5, 0.5), 0.0)
		var dir := Basis.from_euler(arm) * Vector3.UP
		var root := base + up * (h * r2.randf_range(0.5, 0.85))
		var l := r2.randf_range(0.8, 1.4)
		obox(g, root + dir * (l / 2.0), Vector3(0.11, l, 0.11), arm, BARK)
		var twig := Vector3(arm.x * 0.4, arm.y, 0.0)
		obox(g, root + dir * l + Basis.from_euler(twig) * Vector3.UP * 0.25, Vector3(0.06, 0.5, 0.06), twig, BARK)


func _drowned_roof(g: String, r: Array) -> void:
	const SHINGLE := "#4a3e2c"
	const RAFTER := "#33281c"
	const STONE := "#5a554c"
	const RIDGE_Y := 0.8
	const EAVE_Y := -0.25
	var x0 := float(r[0]) + 1.0
	var x1 := float(r[2]) - 1.0
	var zr := (float(r[1]) + float(r[3])) / 2.0
	var run := (float(r[3]) - float(r[1])) / 2.0
	var pitch := atan2(RIDGE_Y - EAVE_Y, run)
	var slope := Vector2(run, RIDGE_Y - EAVE_Y).length()
	var mid := (RIDGE_Y + EAVE_Y) / 2.0
	var torn := x1 - 2.2
	obox(g, Vector3((x0 + torn) / 2.0, mid, zr + run / 2.0), Vector3(torn - x0, 0.1, slope), Vector3(pitch, 0, 0), SHINGLE)
	obox(g, Vector3((x0 + x1) / 2.0, mid, zr - run / 2.0), Vector3(x1 - x0, 0.1, slope), Vector3(-pitch, 0, 0), SHINGLE)
	obox(g, Vector3((x0 + x1) / 2.0, RIDGE_Y + 0.05, zr), Vector3(x1 - x0 + 0.3, 0.16, 0.16), Vector3.ZERO, RAFTER)
	var x := torn + 0.35
	while x < x1:
		obox(g, Vector3(x, mid - 0.04, zr + run / 2.0), Vector3(0.1, 0.1, slope + 0.2), Vector3(pitch, 0, 0), RAFTER)
		x += 0.6
	obox(g, Vector3(x0 + 2.5, 0.7, zr - run * 0.45), Vector3(0.6, 1.4, 0.6), Vector3.ZERO, STONE)


const PIPE_UNDER_PATH := 1.3


func _pipe_y(x: float, z: float) -> float:
	match layout.tile_at(x, z):
		MapLayout.BOG:
			return -0.55
		MapLayout.WATER:
			return -0.6
		MapLayout.LAKE:
			return -1.1
	if path_dist(x, z) < PIPE_UNDER_PATH and not _on_building(Vector2(x, z)):
		return -0.35
	return 0.05


func _pipe(pts2: Array, w: float) -> Array:
	const IRON := "#2c2d30"
	const CUT := "#231f1a"
	const COLLAR := "#4a4038"
	var r := 0.09 * (0.6 + 0.4 * w)
	var out: Array = []
	for i in pts2.size() - 1:
		var a := MapLayout._v2(pts2[i])
		var b := MapLayout._v2(pts2[i + 1])
		var n := maxi(1, int(ceil(a.distance_to(b) / 0.8)))
		for k in n + (1 if i == pts2.size() - 2 else 0):
			var q := a.lerp(b, float(k) / n)
			out.append(Vector3(q.x, _pipe_y(q.x, q.y), q.y))
	if w >= 1.0:
		var last: Vector3 = out[out.size() - 1]
		out.append(last + Vector3(0, 0.55, 0))
	var run := 0.0
	for i in range(1, out.size()):
		var p0: Vector3 = out[i - 1]
		var p1: Vector3 = out[i]
		var g := layout.area_at(p1.x, p1.z)
		var dv := p1 - p0
		var l := dv.length()
		if l < 0.01:
			continue
		var yaw := atan2(dv.x, dv.z)
		var pitch := -atan2(dv.y, Vector2(dv.x, dv.z).length())
		obox(g, (p0 + p1) / 2.0, Vector3(r * 2.0, r * 1.7, l + 0.04), Vector3(pitch, yaw, 0), IRON)
		if p0.y > 0.0 and p1.y > 0.0 and absf(dv.y) < 0.01:
			obox(g, Vector3((p0.x + p1.x) / 2.0, 0.008, (p0.z + p1.z) / 2.0), Vector3(r * 3.6, 0.012, l + 0.1), Vector3(0, yaw, 0), CUT)
		run += l
		if fmod(run, 3.2) < l and p1.y > -0.2:
			obox(g, p1, Vector3(r * 2.7, r * 2.4, 0.09), Vector3(pitch, yaw, 0), COLLAR)
	var tail: Vector3 = out[out.size() - 1]
	if w < 0.7:
		var gg := layout.area_at(tail.x, tail.z)
		obox(gg, tail + Vector3(0, -0.02, 0.1), Vector3(0.7, 0.04, 0.7), Vector3.ZERO, "#1e1f22")
		for k in 5:
			obox(gg, tail + Vector3(-0.28 + k * 0.14, 0.01, 0.1), Vector3(0.04, 0.03, 0.66), Vector3.ZERO, "#3a3b3e")
		obox(gg, tail + Vector3(0, -0.3, 0.1), Vector3(r * 2.0, 0.6, r * 2.0), Vector3.ZERO, IRON)
	return out


func _mill() -> void:
	var d: Dictionary = layout.data.get("mill", {})
	if d.is_empty() or not quest.has("power"):
		return
	var mb: Dictionary = layout.buildings.get(String(d.get("building", "M")), {})
	var o := MapLayout._v2(mb.at)
	var w := o + Vector2(float(mb.wheel[0]), float(mb.wheel[1]))
	var race: Array = mb.water[0]
	var gh: Dictionary = d.gatehouse
	var gb: Dictionary = layout.buildings[String(gh.building)]
	var go := MapLayout._v2(gb.at)
	var gr: Array = gb.water[0]
	var gx := go.x + float(gh.gate)
	var hw := go + MapLayout._v2(gh.wheel)
	_gatehouse_dress(String(gh.building), go, float(gb.wall_h), gb.size)
	_mill_dress(String(d.get("building", "M")))
	if gh.has("handle") and quest.has("odditron"):
		var hp := go + MapLayout._v2(gh.handle)
		quest.odditron.handle = { "at": Vector3(hp.x, -POND_DEEP + 0.06, hp.y), "rect": [hp.x - 0.35, hp.y - 0.35, hp.x + 0.35, hp.y + 0.35],
			"rot": Vector3(PI / 2.0, 0.9, 0), "pond": true }
	var st := MapLayout._v2(d.stone)
	var hl := o + MapLayout._v2(d.get("hatch", [21.85, 10]))
	var la: Array = d.log[0]
	var lb: Array = d.log[1]
	var kd: Dictionary = d.get("key", {})
	var ko := MapLayout._v2(layout.buildings[String(kd.in)].at) if kd.has("in") else Vector2.ZERO
	var k := ko + MapLayout._v2(kd.at) if kd.has("at") else Vector2.INF
	quest.mill = {
		"wheel": Vector3(w.x, float(quest.power.axle.y), w.y), "radius": 3.5,
		"race": [o.y + float(race[1]), o.y + float(race[3])], "race_x": [o.x + float(race[0]), o.x + float(race[2])],
		"sluice": { "at": Vector3(hw.x, 0, hw.y), "gate_x": gx, "out_x": gx - 0.3, "house": String(gh.building),
			"race": [go.y + float(gr[1]), go.y + float(gr[3])], "wheel": Vector3(hw.x, 1.55, hw.y),
			"rect": [hw.x - 0.5, hw.y - 0.5, hw.x + 0.5, hw.y + 0.5] },
		"pond": quest.get("pond", {}),
		"hatch": { "at": Vector3(hl.x, 0, hl.y), "board_x": hl.x + 0.25, "race": [o.y + float(race[1]), o.y + float(race[3])],
			"rect": [hl.x - 0.45, hl.y - 0.6, hl.x + 0.25, hl.y + 0.6] },
		"key": {} if k == Vector2.INF else { "at": Vector3(k.x, 0.32 if kd.has("on") else 0.02, k.y), "rect": [k.x - 0.3, k.y - 0.3, k.x + 0.3, k.y + 0.3],
			"on": String(kd.get("on", "")) },
		"stone": { "at": Vector3(st.x, 0.3, st.y), "rect": [st.x - 0.4, st.y - 0.6, st.x + 1.2, st.y + 0.6] },
		"log": { "a": Vector3(float(la[0]), float(la[1]), float(la[2])), "b": Vector3(float(lb[0]), float(lb[1]), float(lb[2])) },
		"engine": quest.power.engine, "engine_rect": [quest.power.engine.x - 0.8, quest.power.engine.z - 1.1, quest.power.engine.x + 0.8, quest.power.engine.z + 1.8],
		"axle": quest.power.axle, "pulley": quest.power.pulley, "engine_pulley": quest.power.engine_pulley,
		"dial": quest.power.dial, "belt": quest.power.belt, "tops": quest.power.tops, "organ": quest.power.organ,
		"pipes": quest.power.get("pipes", []),
	}


const POND_DEEP := 0.6
const MUD := "#2f2a22"
func _pond(key: String, o: Vector2, pr: Array) -> void:
	var r := [o.x + float(pr[0]), o.y + float(pr[1]), o.x + float(pr[2]), o.y + float(pr[3])]
	box(r, WATER_H, "water", { "noRay": true, "noPhysics": true, "surface": "river" })
	var c := Vector3((r[0] + r[2]) / 2.0, 0, (r[1] + r[3]) / 2.0)
	var w: float = r[2] - r[0]
	var d: float = r[3] - r[1]
	obox(key, c + Vector3(0, -POND_DEEP - 0.05, 0), Vector3(w, 0.1, d), Vector3.ZERO, MUD)
	for k in 7:
		var p := Vector3(r[0] + 0.4 + rng.randf() * (w - 0.8), -POND_DEEP, r[1] + 0.4 + rng.randf() * (d - 0.8))
		obox(key, p, Vector3(0.5 + rng.randf() * 0.6, 0.1, 0.4 + rng.randf() * 0.5), Vector3(0, rng.randf() * TAU, 0), "#3a3328")
	obox(key, c + Vector3(-0.3, -POND_DEEP + 0.06, -2.0), Vector3(0.08, 0.08, 1.8), Vector3(0, 0.6, 0.1), "#3a2c1e")
	for e: Array in [[c + Vector3(0, -POND_DEEP / 2.0, -d / 2.0), Vector3(w, POND_DEEP, 0.12)], [c + Vector3(0, -POND_DEEP / 2.0, d / 2.0), Vector3(w, POND_DEEP, 0.12)],
			[c + Vector3(-w / 2.0, -POND_DEEP / 2.0, 0), Vector3(0.12, POND_DEEP, d)], [c + Vector3(w / 2.0, -POND_DEEP / 2.0, 0), Vector3(0.12, POND_DEEP, d)]]:
		obox(key, e[0], e[1], Vector3.ZERO, "#4a463e")
	obox(key, Vector3(r[0] - 0.08, 0.07, c.z), Vector3(0.22, 0.14, d), Vector3.ZERO, "#6a655a")
	quest.pond = { "rect": r, "at": c, "deep": POND_DEEP }


func _gatehouse_dress(g: String, o: Vector2, wh: float, size: Array) -> void:
	const WOOD := "#4a3826"
	const IRON := "#2b2a28"
	var w := float(size[0])
	var dz := float(size[1])
	var crane := func(at: Vector3, s: float, yaw: float, col: String) -> void:
		var f := func(v: Vector3) -> Vector3: return at + v.rotated(Vector3.UP, yaw) * s
		obox(g, f.call(Vector3(-0.04, 0.2, 0)), Vector3(0.025, 0.4, 0.025) * s, Vector3(0, yaw, 0.1), col)
		obox(g, f.call(Vector3(0.05, 0.2, 0)), Vector3(0.025, 0.4, 0.025) * s, Vector3(0, yaw, -0.15), col)
		obox(g, f.call(Vector3(0, 0.45, 0)), Vector3(0.34, 0.14, 0.03) * s, Vector3(0, yaw, -0.15), col)
		obox(g, f.call(Vector3(-0.2, 0.42, 0)), Vector3(0.14, 0.06, 0.03) * s, Vector3(0, yaw, 0.5), col)
		obox(g, f.call(Vector3(0.18, 0.62, 0)), Vector3(0.04, 0.32, 0.03) * s, Vector3(0, yaw, -0.25), col)
		obox(g, f.call(Vector3(0.24, 0.78, 0)), Vector3(0.08, 0.06, 0.03) * s, Vector3(0, yaw, 0), col)
		obox(g, f.call(Vector3(0.36, 0.77, 0)), Vector3(0.18, 0.02, 0.02) * s, Vector3(0, yaw, -0.08), col)
	var top := Vector3(o.x + w * 0.65, wh + 1.6, o.y + dz / 2.0)
	obox(g, top + Vector3(0, 0.35, 0), Vector3(0.05, 0.7, 0.05), Vector3.ZERO, IRON)
	obox(g, top + Vector3(0, 0.45, 0), Vector3(0.5, 0.03, 0.03), Vector3.ZERO, IRON)
	obox(g, top + Vector3(0, 0.45, 0), Vector3(0.03, 0.03, 0.5), Vector3.ZERO, IRON)
	crane.call(top + Vector3(0, 0.7, 0), 1.1, 0.4, IRON)
	var door := Vector3(o.x + 1.8, 2.45, o.y + dz + 0.2)
	obox(g, door + Vector3(0, 0.35, -0.04), Vector3(1.1, 0.75, 0.05), Vector3.ZERO, "#5a4632")
	crane.call(door + Vector3(-0.1, 0.0, 0.0), 0.85, 0.0, "#2e2216")
	obox(g, Vector3(o.x + 0.35, 1.7, o.y + 0.5), Vector3(0.07, 3.4, 0.07), Vector3(0.12, 0, -0.08), "#6a5236")
	obox(g, Vector3(o.x + 0.5, 3.35, o.y + 0.7), Vector3(0.09, 0.2, 0.09), Vector3(0.12, 0, -0.08), IRON)
	obox(g, Vector3(o.x + 0.22, 2.0, o.y + 1.7), Vector3(0.16, 0.05, 0.05), Vector3.ZERO, WOOD)
	obox(g, Vector3(o.x + 0.3, 1.45, o.y + 1.7), Vector3(0.14, 1.05, 0.6), Vector3(0.04, 0, 0), "#4a4a2a")
	obox(g, Vector3(o.x + 0.32, 1.95, o.y + 1.7), Vector3(0.16, 0.1, 0.3), Vector3.ZERO, "#3e3e24")
	obox(g, Vector3(o.x + 0.22, 2.0, o.y + 2.4), Vector3(0.16, 0.05, 0.05), Vector3.ZERO, WOOD)
	obox(g, Vector3(o.x + 0.36, 1.95, o.y + 2.4), Vector3(0.36, 0.04, 0.36), Vector3.ZERO, "#3e3e24")
	obox(g, Vector3(o.x + 0.36, 2.03, o.y + 2.4), Vector3(0.2, 0.12, 0.2), Vector3.ZERO, "#3e3e24")
	obox(g, Vector3(o.x + 3.45, 1.6, o.y + 0.2), Vector3(0.9, 0.7, 0.04), Vector3.ZERO, "#2a2620")
	for r in 4:
		for k in 1 + (r * 3) % 5:
			obox(g, Vector3(o.x + 3.13 + k * 0.08, 1.82 - r * 0.15, o.y + 0.23), Vector3(0.012, 0.09, 0.01), Vector3(0, 0, 0.1), "#b8b0a0")
	circle(o.x + 3.4, o.y + 1.0, 0.22, 0.5, "prop", { "surface": "wood" })
	round_piece("stool", g, o.x + 3.4, o.y + 1.0, 0.22, 0.5, WOOD)
	for k in 3:
		round_piece("rope", g, o.x + 3.6, o.y + 3.3, 0.28 - k * 0.05, 0.05, "#7a6a4a")
		pieces[-1].y0 = 0.05 * k
	var tb := Vector2(o.x + 3.4, o.y + 2.2)
	box([tb.x - 0.4, tb.y - 0.32, tb.x + 0.4, tb.y + 0.32], 0.75, "prop", { "surface": "wood" })
	obox(g, Vector3(tb.x, 0.72, tb.y), Vector3(0.8, 0.06, 0.64), Vector3.ZERO, "#5a4430")
	for c: Vector2 in [Vector2(-0.34, -0.26), Vector2(0.34, -0.26), Vector2(-0.34, 0.26), Vector2(0.34, 0.26)]:
		obox(g, Vector3(tb.x + c.x, 0.35, tb.y + c.y), Vector3(0.06, 0.7, 0.06), Vector3.ZERO, WOOD)
	round_piece("bowl", g, tb.x - 0.15, tb.y + 0.05, 0.12, 0.06, "#7a6a54")
	pieces[-1].y0 = 0.75
	obox(g, Vector3(tb.x + 0.12, 0.8, tb.y - 0.12), Vector3(0.18, 0.1, 0.11), Vector3(0, 0.4, 0), "#a07440")
	round_piece("jug", g, tb.x + 0.22, tb.y + 0.16, 0.07, 0.2, "#6a5040")
	pieces[-1].y0 = 0.75
	round_piece("candle", g, tb.x - 0.28, tb.y - 0.2, 0.025, 0.07, "#d8ccb0")
	pieces[-1].y0 = 0.75
	box([o.x + 0.15, o.y + 3.3, o.x + 0.85, o.y + 3.85], 0.5, "prop", { "surface": "wood" })
	obox(g, Vector3(o.x + 0.5, 0.25, o.y + 3.575), Vector3(0.7, 0.5, 0.55), Vector3.ZERO, "#5a4430")
	for s: float in [-0.22, 0.22]:
		obox(g, Vector3(o.x + 0.5 + s, 0.26, o.y + 3.575), Vector3(0.05, 0.52, 0.57), Vector3.ZERO, IRON)
	for s: float in [4.0, 8.0]:
		obox(g, Vector3(o.x + w + 0.05, 0.25, o.y + s), Vector3(0.22, 1.1, 0.22), Vector3.ZERO, WOOD)
	for k in 3:
		obox(g, Vector3(o.x + w + 0.05, -0.35 + k * 0.17, o.y + 6.0), Vector3(0.12, 0.15, 4.0), Vector3(0.02 * (k - 1), 0, 0), "#5a4632" if k % 2 else WOOD)
	box([o.x + 0.1, o.y + 1.2, o.x + 0.9, o.y + 3.2], 0.25, "prop", { "surface": "wood" })
	obox(g, Vector3(o.x + 0.5, 0.1, o.y + 2.2), Vector3(0.8, 0.2, 2.0), Vector3.ZERO, "#8a7a4a")
	obox(g, Vector3(o.x + 0.52, 0.22, o.y + 2.6), Vector3(0.82, 0.05, 1.1), Vector3(0, 0.04, 0), "#5a3a2a")
	obox(g, Vector3(o.x + 0.78, 0.205, o.y + 1.38), Vector3(0.2, 0.012, 0.15), Vector3(0, 0.5, 0.06), "#d8ceb0")
	obox(g, Vector3(o.x + 0.74, 0.214, o.y + 1.34), Vector3(0.12, 0.006, 0.006), Vector3(0, 0.5, 0.06), "#3a3428")
	_journal("note_ferryman", Vector2(o.x + 0.78, o.y + 1.38), [o.x + 0.55, o.y + 1.15, o.x + 1.0, o.y + 1.6], "LOOK UNDER THE STRAW")
	for k in 6:
		obox(g, Vector3(o.x + 0.12, 1.1 + 0.18 * (k % 3), o.y + 9.2 + 0.4 * k), Vector3(0.03, 1.4 - 0.15 * (k % 2), 0.02), Vector3(0.3 * (k % 2 - 0.5), 0, 0), "#6a6450")
	obox(g, Vector3(o.x + 0.12, 1.4, o.y + 10.3), Vector3(0.02, 0.02, 2.3), Vector3.ZERO, "#6a6450")
	circle(o.x + 0.5, o.y + 11.4, 0.32, 0.9, "prop", { "surface": "wood" })
	round_piece("barrel", g, o.x + 0.5, o.y + 11.4, 0.32, 0.85, "#5a4430")
	obox(g, Vector3(o.x + 3.9, 2.1, o.y + 11.85), Vector3(0.04, 0.04, 0.2), Vector3.ZERO, IRON)
	obox(g, Vector3(o.x + 3.9, 1.85, o.y + 11.75), Vector3(0.14, 0.22, 0.14), Vector3.ZERO, IRON)
	var dk := Vector2(o.x + 3.5, o.y + 11.5)
	box([dk.x - 0.62, dk.y - 0.32, dk.x + 0.62, dk.y + 0.32], 0.8, "prop", { "surface": "wood" })
	var desk := func(at: Vector3, size: Vector3, ry: float, col: String) -> void:
		var v := at - Vector3(dk.x, 0, dk.y)
		obox(g, Vector3(dk.x - v.z, at.y, dk.y + v.x), Vector3(size.z, size.y, size.x), Vector3(0, ry, 0), col)
	desk.call(Vector3(dk.x, 0.77, dk.y), Vector3(0.62, 0.06, 1.24), 0.0, "#5e4630")
	desk.call(Vector3(dk.x + 0.25, 0.4, dk.y), Vector3(0.1, 0.72, 1.2), 0.0, WOOD)
	for c: float in [-0.56, 0.56]:
		desk.call(Vector3(dk.x - 0.26, 0.37, dk.y + c), Vector3(0.06, 0.74, 0.06), 0.0, WOOD)
	desk.call(Vector3(dk.x - 0.05, 0.805, dk.y + 0.05), Vector3(0.34, 0.008, 0.46), 0.12, "#e0d4b4")
	desk.call(Vector3(dk.x - 0.05, 0.815, dk.y - 0.2), Vector3(0.36, 0.035, 0.05), 0.12, "#d0c4a0")
	desk.call(Vector3(dk.x - 0.1, 0.811, dk.y + 0.22), Vector3(0.08, 0.012, 0.08), 0.0, "#8a1e1e")
	desk.call(Vector3(dk.x - 0.1, 0.806, dk.y + 0.3), Vector3(0.03, 0.004, 0.12), 0.3, "#8a1e1e")
	desk.call(Vector3(dk.x + 0.12, 0.83, dk.y - 0.42), Vector3(0.28, 0.07, 0.34), -0.1, "#4a2e1e")
	desk.call(Vector3(dk.x + 0.18, 0.84, dk.y + 0.4), Vector3(0.06, 0.08, 0.06), 0.0, "#2a2420")
	desk.call(Vector3(dk.x + 0.12, 0.88, dk.y + 0.44), Vector3(0.012, 0.012, 0.24), 0.4, "#d8d0c0")
	desk.call(Vector3(dk.x + 0.16, 0.808, dk.y + 0.12), Vector3(0.13, 0.015, 0.13), 0.0, "#6a6a66")
	desk.call(Vector3(dk.x + 0.16, 0.875, dk.y + 0.12), Vector3(0.04, 0.12, 0.04), 0.0, "#d8ccb0")
	for k in 3:
		desk.call(Vector3(dk.x - 0.12 + k * 0.05, 0.802 + k * 0.002, dk.y - 0.36 + k * 0.08), Vector3(0.2, 0.004, 0.26), 0.3 * (k - 1), "#d8ccae")
	var ch := Vector2(dk.x - 0.45, dk.y - 0.7)
	circle(ch.x, ch.y, 0.24, 0.9, "prop", { "surface": "wood" })
	obox(g, Vector3(ch.x, 0.45, ch.y), Vector3(0.42, 0.05, 0.42), Vector3(0, 0.35, 0), "#5a4430")
	for c: Vector2 in [Vector2(-0.17, -0.17), Vector2(0.17, -0.17), Vector2(-0.17, 0.17), Vector2(0.17, 0.17)]:
		var cr := c.rotated(-0.35)
		obox(g, Vector3(ch.x + cr.x, 0.22, ch.y + cr.y), Vector3(0.04, 0.45, 0.04), Vector3(0, 0.35, 0), WOOD)
	obox(g, Vector3(ch.x, 0.72, ch.y - 0.2), Vector3(0.42, 0.55, 0.04), Vector3(-0.08, 0.35, 0), "#5a4430")
	_journal("deed_floodgate", dk, [dk.x - 0.62, dk.y - 0.32, dk.x + 0.62, dk.y + 0.32], "READ THE DEED")
	obox(g, Vector3(o.x + 0.18, 1.75, o.y + 8.65), Vector3(0.26, 0.04, 0.9), Vector3.ZERO, WOOD)
	for k in 4:
		round_piece("jar", g, o.x + 0.18, o.y + 8.3 + k * 0.22, 0.06 + 0.01 * (k % 2), 0.14 + 0.06 * (k % 3), ["#6a5a40", "#3a4a3a", "#8a7a5a", "#4a3a30"][k])
		pieces[-1].y0 = 1.77
	for k in 2:
		var tp := Vector3(o.x + 0.35, 0.22, o.y + 8.4 + k * 0.55)
		obox(g, tp, Vector3(0.7, 0.36, 0.36), Vector3(0, 0.1 * k, 0), "#8a7448")
		obox(g, tp + Vector3(0.36, 0, 0), Vector3(0.04, 0.22, 0.22), Vector3(0, 0.1 * k, 0), "#6a5636")


func _mill_dress(key: String) -> void:
	var b: Dictionary = layout.buildings[key]
	var o := MapLayout._v2(b.at)
	var wh := float(b.wall_h)
	const WOOD := "#5a4430"
	const DARK := "#3a2c1e"
	const FLOUR := "#c8c0a8"
	const SACK := "#9a8a62"
	const IRON := "#2b2a28"
	var W := func(x: float, y: float, z: float) -> Vector3: return Vector3(o.x + x, y, o.y + z)
	var sack := func(x: float, y: float, z: float, yaw: float) -> void:
		obox(key, W.call(x, y + 0.2, z), Vector3(0.55, 0.4, 0.4), Vector3(0, yaw, 0), SACK)
		obox(key, W.call(x, y + 0.42, z), Vector3(0.3, 0.08, 0.2), Vector3(0, yaw, 0), "#8a7a52")
	var barrel := func(x: float, z: float) -> void:
		circle(o.x + x, o.y + z, 0.34, 0.9, "prop", { "surface": "wood" })
		round_piece("barrel", key, o.x + x, o.y + z, 0.34, 0.9, WOOD)
		for hy: float in [0.18, 0.7]:
			round_piece("hoop", key, o.x + x, o.y + z, 0.35, 0.05, IRON)
			pieces[-1].y0 = hy
	for m: Array in b.get("millstones", []):
		var c: Vector3 = W.call(float(m[0]), 0.0, float(m[1]))
		obox(key, c + Vector3(0, 2.15, 0), Vector3(0.9, 0.5, 0.9), Vector3.ZERO, WOOD)
		obox(key, c + Vector3(0, 1.75, 0), Vector3(0.5, 0.35, 0.5), Vector3.ZERO, DARK)
		obox(key, c + Vector3(0, 1.3, 0), Vector3(0.14, 0.6, 0.14), Vector3(0.15, 0, 0), WOOD)
		for s: float in [-1.0, 1.0]:
			obox(key, c + Vector3(s * 0.42, (2.4 + wh) / 2.0, 0), Vector3(0.05, wh - 2.4, 0.05), Vector3.ZERO, DARK)
		for k in 5:
			var a := TAU * k / 5.0 + 0.4
			obox(key, c + Vector3(cos(a) * 1.45, 0.012, sin(a) * 1.3), Vector3(0.9, 0.01, 0.6), Vector3(0, a, 0), FLOUR)
	obox(key, W.call(15.0, 0.012, 4.6), Vector3(2.4, 0.01, 1.0), Vector3(0, 0.2, 0), FLOUR)
	box([o.x + 22.6, o.y + 6.6, o.x + 23.8, o.y + 7.8], 0.9, "prop", { "surface": "wood" })
	for s: Array in [[22.95, 0.0, 6.95, 0.2], [23.5, 0.0, 7.0, -0.3], [23.2, 0.0, 7.5, 1.4], [23.2, 0.4, 7.15, 0.6]]:
		sack.call(s[0], s[1], s[2], s[3])
	box([o.x + 8.6, o.y + 6.3, o.x + 9.8, o.y + 7.4], 1.0, "prop", { "surface": "wood" })
	obox(key, W.call(9.2, 0.45, 6.85), Vector3(1.2, 0.9, 1.1), Vector3.ZERO, WOOD)
	obox(key, W.call(9.2, 0.9, 6.85), Vector3(1.1, 0.02, 1.0), Vector3.ZERO, FLOUR)
	obox(key, W.call(9.2, 1.25, 7.4), Vector3(1.2, 0.7, 0.05), Vector3(-0.35, 0, 0), DARK)
	circle(o.x + 15.6, o.y + 7.0, 0.45, 0.6, "prop", { "surface": "wood" })
	obox(key, W.call(15.6, 0.14, 7.0), Vector3(0.7, 0.25, 1.0), Vector3(0, 1.3, 0.04), WOOD)
	sack.call(15.6, 0.26, 7.0, 1.3)
	obox(key, W.call(22.0, 1.5, 0.2), Vector3(1.8, 0.05, 0.3), Vector3.ZERO, WOOD)
	for k in 5:
		round_piece("tin", key, o.x + 21.3 + k * 0.33, o.y + 0.2, 0.07, 0.14 + 0.04 * (k % 2), "#7a7c82")
		pieces[-1].y0 = 1.53
	box([o.x + 8.6, o.y + 18.7, o.x + 10.85, o.y + 19.55], 1.4, "prop", { "surface": "wood" })
	for r in 3:
		for k in 4 - r:
			sack.call(8.9 + k * 0.55 + r * 0.25, r * 0.42, 19.0 + (k % 2) * 0.25, 0.1 * k)
	box([o.x + 16.4, o.y + 18.9, o.x + 17.6, o.y + 19.3], 1.6, "prop", { "surface": "wood" })
	obox(key, W.call(17.0, 0.75, 19.1), Vector3(0.1, 1.5, 0.1), Vector3.ZERO, DARK)
	obox(key, W.call(17.0, 1.5, 19.1), Vector3(1.2, 0.06, 0.06), Vector3(0, 0, 0.08), IRON)
	for s: float in [-1.0, 1.0]:
		obox(key, W.call(17.0 + s * 0.55, 1.15, 19.1), Vector3(0.02, 0.7, 0.02), Vector3.ZERO, IRON)
		obox(key, W.call(17.0 + s * 0.55, 0.8, 19.1), Vector3(0.36, 0.04, 0.36), Vector3.ZERO, "#7a6a42")
	barrel.call(14.4, 19.4)
	barrel.call(15.2, 19.45)
	box([o.x + 18.6, o.y + 18.7, o.x + 20.3, o.y + 19.7], 0.85, "prop", { "surface": "wood" })
	obox(key, W.call(19.45, 0.78, 19.2), Vector3(1.7, 0.06, 1.0), Vector3.ZERO, WOOD)
	for c: Vector2 in [Vector2(18.7, 18.8), Vector2(20.2, 18.8), Vector2(18.7, 19.6), Vector2(20.2, 19.6)]:
		obox(key, W.call(c.x, 0.38, c.y), Vector3(0.07, 0.76, 0.07), Vector3.ZERO, DARK)
	obox(key, W.call(19.3, 0.83, 19.1), Vector3(0.5, 0.03, 0.34), Vector3(0, 0.15, 0), "#d8ccb0")
	obox(key, W.call(19.3, 0.84, 19.1), Vector3(0.02, 0.035, 0.34), Vector3(0, 0.15, 0), "#5a3a2a")
	round_piece("inkpot", key, o.x + 19.9, o.y + 19.3, 0.04, 0.06, "#1a1a1c")
	pieces[-1].y0 = 0.81
	round_piece("candle", key, o.x + 18.9, o.y + 19.4, 0.04, 0.14, "#e8e0c8")
	pieces[-1].y0 = 0.81
	circle(o.x + 19.4, o.y + 18.2, 0.24, 0.5, "prop", { "surface": "wood" })
	obox(key, W.call(19.4, 0.45, 18.2), Vector3(0.45, 0.06, 0.45), Vector3.ZERO, WOOD)
	obox(key, W.call(19.4, 0.8, 17.98), Vector3(0.45, 0.6, 0.05), Vector3.ZERO, WOOD)
	for lx: float in [-0.19, 0.19]:
		for lz: float in [-0.19, 0.19]:
			obox(key, W.call(19.4 + lx, 0.21, 18.2 + lz), Vector3(0.04, 0.42, 0.04), Vector3.ZERO, WOOD)
	obox(key, W.call(6.0, 1.6, 0.18), Vector3(1.8, 0.1, 0.06), Vector3.ZERO, WOOD)
	for k in 5:
		obox(key, W.call(5.3 + k * 0.35, 1.2, 0.24), Vector3(0.05, 0.8 - 0.1 * (k % 3), 0.04), Vector3(0, 0, 0.05 * (k - 2)), IRON if k % 2 == 0 else WOOD)
	barrel.call(7.3, 1.0)
	round_piece("grease", key, o.x + 7.3, o.y + 1.0, 0.3, 0.02, "#1a1814")
	pieces[-1].y0 = 0.9
	for c: Vector2 in [Vector2(0.7, 0.8), Vector2(1.25, 0.65)]:
		round_piece("bucket", key, o.x + c.x, o.y + c.y, 0.18, 0.35, "#4a4a46")
	for k in 3:
		obox(key, W.call(0.25, 1.0, 1.6 + k * 0.45), Vector3(0.06, 2.0, 0.4), Vector3(0, 0, -0.12), WOOD if k % 2 == 0 else DARK)
	box([o.x + 0.6, o.y + 18.4, o.x + 2.8, o.y + 19.7], 1.1, "prop", { "surface": "wood" })
	obox(key, W.call(1.2, 0.35, 19.0), Vector3(0.9, 0.7, 0.9), Vector3(0, 0.1, 0), "#6a5236")
	obox(key, W.call(2.3, 0.3, 19.1), Vector3(0.7, 0.6, 0.7), Vector3(0, -0.2, 0), "#5e4a30")
	obox(key, W.call(1.3, 0.9, 19.0), Vector3(0.6, 0.4, 0.6), Vector3(0, 0.5, 0), "#6a5236")
	for k in 3:
		round_piece("rope", key, o.x + 4.2, o.y + 19.2, 0.32 - k * 0.06, 0.05, "#7a6a4a")
		pieces[-1].y0 = 0.05 * k
	box([o.x + 2.0, o.y + 20.1, o.x + 6.0, o.y + 20.8], 1.1, "prop", { "surface": "wood" })
	for r in 4:
		for k in 8:
			obox(key, W.call(2.25 + k * 0.5 + (r % 2) * 0.2, 0.12 + r * 0.24, 20.45), Vector3(0.22, 0.22, 0.6), Vector3(0, 0, 0.3 * k), "#6a5236" if (k + r) % 3 else "#8a6a46")
	circle(o.x + 24.5, o.y + 0.9, 0.6, 1.4, "stone")
	obox(key, W.call(24.45, 0.7, 0.9), Vector3(0.28, 1.4, 1.4), Vector3(0, 0, -0.18), "#77736a")


func _cable(g: String, a: Vector3, b: Vector3, col: String) -> void:
	var dvec := b - a
	var l := dvec.length()
	if l < 0.01:
		return
	var yaw := atan2(dvec.x, dvec.z)
	var pitch := -atan2(dvec.y, Vector2(dvec.x, dvec.z).length())
	obox(g, (a + b) / 2.0, Vector3(0.045, 0.045, l + 0.02), Vector3(pitch, yaw, 0), col)


func _sag(g: String, a: Vector3, b: Vector3, col: String) -> void:
	var n := 6
	var dip := 0.04 * a.distance_to(b)
	var prev := a
	for i in range(1, n + 1):
		var t := float(i) / n
		var p := a.lerp(b, t) - Vector3(0, dip * 4.0 * t * (1.0 - t), 0)
		_cable(g, prev, p, col)
		prev = p


const HOUSE_DROPS_WHOLE := 0.0


func _house(g: String, d: Dictionary, n: int) -> void:
	var r := _floats(d.rect)
	var h := float(d.get("storey", 2.6))
	var wall: String = d.get("wall", "#7a6a52")
	var id := "house%d" % n
	box(r, h, "building")
	piece("block", g, r, h, wall)
	occluders[id] = { "kind": "building", "name": String(d.get("name", "HOUSE")).to_upper(), "h": h, "areas": [[r[0], r[2], r[1], r[3]]], "rooms": [] }
	roofs[id] = { "kind": "building", "h": h, "rects": [[r[0], r[2], r[1], r[3]]] }
	var ridge := "z" if r[3] - r[1] > r[2] - r[0] else "x"
	piece("roof", id, r, float(d.get("roof_h", 1.7)), String(d.get("roof", "#6e5a34")), h,
		{ "ridge": ridge, "ov": 0.35, "shingle": String(d.get("shingle", "#58482a")), "gable": wall })
	var occ := { "occ": id, "line": [HOUSE_DROPS_WHOLE] }
	var face: String = d.get("face", "e")
	var out := { "e": Vector3(1, 0, 0), "w": Vector3(-1, 0, 0), "n": Vector3(0, 0, -1), "s": Vector3(0, 0, 1) }[face] as Vector3
	var along := Vector3(0, 0, 1) if face == "e" or face == "w" else Vector3(1, 0, 0)
	var plane: float = { "e": r[2], "w": r[0], "n": r[1], "s": r[3] }[face]
	var a0: float = r[1] if along.z > 0.5 else r[0]
	var a1: float = r[3] if along.z > 0.5 else r[2]
	var yaw := atan2(out.x, out.z)
	var at := func(u: float, y: float, o: float) -> Vector3:
		return along * u + Vector3(0, y, 0) + out * o + (Vector3(plane, 0, 0) if out.x != 0.0 else Vector3(0, 0, plane))
	var put := func(u: float, y: float, o: float, size: Vector3, col: String, roll := 0.0) -> void:
		obox(id, at.call(u, y, o), Vector3(size.z, size.y, size.x), Vector3(0, yaw, roll), col, occ)
	var dark := "#3a2a1c"
	var mid := (a0 + a1) / 2.0
	var door_u := mid + float(d.get("door_off", 0.0))
	if bool(d.get("timber", false)):
		put.call(mid, 0.12, 0.03, Vector3(0.24, 0.24, a1 - a0 - 0.02), dark)
		put.call(mid, h - 0.11, 0.03, Vector3(0.24, 0.2, a1 - a0 - 0.02), dark)
		if h > 3.0:
			put.call(mid, h * 0.5, 0.03, Vector3(0.24, 0.18, a1 - a0 - 0.02), dark)
		var u := a0 + 0.1
		while u <= a1 - 0.05:
			if absf(u - door_u) > 0.75:
				put.call(u, h / 2.0, 0.03, Vector3(0.14, h, 0.16), dark)
			u += 1.0
		for s: float in [-1.0, 1.0]:
			var bu := (a0 + 0.6) if s < 0 else (a1 - 0.6)
			var hy := h * (0.25 if h > 3.0 else 0.5)
			put.call(bu, hy, 0.035, Vector3(0.12, minf(h, 3.0) * 0.55, 0.12), dark, s * 0.6)
	put.call(door_u, 1.05, 0.04, Vector3(0.12, 2.15, 1.25), dark)
	put.call(door_u, 1.0, 0.055, Vector3(0.06, 1.95, 0.95), String(d.get("door", "#5a4030")))
	for k in 3:
		put.call(door_u - 0.3 + k * 0.3, 1.0, 0.09, Vector3(0.01, 1.9, 0.02), "#3e2c1e")
	put.call(door_u + 0.3, 1.0, 0.1, Vector3(0.03, 0.1, 0.1), "#2e2f33")
	put.call(door_u, 0.06, 0.35, Vector3(0.5, 0.12, 1.3), "#6a675e")
	var wins: Array = [[door_u - 1.6, 1.3], [door_u + 1.6, 1.3]]
	if h > 3.0:
		wins.append_array([[door_u - 1.4, h * 0.5 + 0.8], [door_u + 1.4, h * 0.5 + 0.8], [door_u, h * 0.5 + 0.85]])
	for i in wins.size():
		var wu: float = wins[i][0]
		var wy: float = wins[i][1]
		if wu < a0 + 0.5 or wu > a1 - 0.5:
			continue
		put.call(wu, wy, 0.04, Vector3(0.1, 0.85, 0.75), dark)
		put.call(wu, wy, 0.05, Vector3(0.04, 0.7, 0.6), "#20262a")
		if bool(d.get("lit", false)):
			var g0: Vector3 = at.call(wu - 0.29, 0.0, 0.072)
			var g1: Vector3 = at.call(wu + 0.29, 0.0, 0.082)
			piece("glass", id, [minf(g0.x, g1.x), minf(g0.z, g1.z), maxf(g0.x, g1.x), maxf(g0.z, g1.z)], 0.66, "#ffcc77", wy - 0.33,
				{ "line": [HOUSE_DROPS_WHOLE] })
		put.call(wu, wy, 0.08, Vector3(0.03, 0.7, 0.04), dark)
		put.call(wu, wy - 0.48, 0.1, Vector3(0.2, 0.06, 0.85), dark)
		var sh: String = d.get("shutter", "#4a5a4a")
		match 0 if bool(d.get("lit", false)) else (i + n) % 3:
			0:
				put.call(wu - 0.62, wy, 0.015, Vector3(0.04, 0.75, 0.38), sh)
				put.call(wu + 0.62, wy, 0.015, Vector3(0.04, 0.75, 0.38), sh)
			1:
				put.call(wu - 0.55, wy - 0.12, 0.12, Vector3(0.04, 0.75, 0.38), sh, 0.5)
			2:
				put.call(wu - 0.16, wy, 0.1, Vector3(0.04, 0.72, 0.31), sh)
				put.call(wu + 0.16, wy, 0.1, Vector3(0.04, 0.72, 0.31), sh)
		if i == 0 and bool(d.get("flowers", false)):
			put.call(wu, wy - 0.62, 0.2, Vector3(0.22, 0.2, 0.7), "#5a4030")
			for k in 5:
				put.call(wu - 0.25 + k * 0.12, wy - 0.45, 0.2, Vector3(0.05, 0.12, 0.05), ["#6a5a3a", "#7a4a3a", "#5a5a3a"][k % 3])
	var sign: String = d.get("sign", "")
	if sign != "":
		var sy := minf(h - 0.25, 2.55)
		put.call(door_u + 1.2, sy, 0.5, Vector3(1.0, 0.05, 0.05), "#2e2f33")
		for ho: float in [0.5, 1.0]:
			put.call(door_u + 1.2, sy - 0.07, ho, Vector3(0.02, 0.1, 0.02), "#2e2f33")
		put.call(door_u + 1.2, sy - 0.42, 0.75, Vector3(0.62, 0.62, 0.05), "#6a5236", 0.0)
		var pc: String = { "bread": "#c8964a", "candle": "#e8dcb8", "barrel": "#7a5a3a", "spindle": "#c8b48a" }.get(sign, "#c8b48a")
		match sign:
			"bread":
				put.call(door_u + 1.2, sy - 0.42, 0.79, Vector3(0.36, 0.18, 0.08), pc)
				for k in 3:
					put.call(door_u + 1.2, sy - 0.36, 0.69 + k * 0.12, Vector3(0.03, 0.08, 0.09), "#8a5a2a", 0.6)
			"candle":
				put.call(door_u + 1.2, sy - 0.48, 0.79, Vector3(0.1, 0.32, 0.08), pc)
				put.call(door_u + 1.2, sy - 0.24, 0.8, Vector3(0.06, 0.1, 0.08), "#e8a040")
			"barrel":
				put.call(door_u + 1.2, sy - 0.42, 0.79, Vector3(0.3, 0.36, 0.08), pc)
				for k in 2:
					put.call(door_u + 1.2, sy - 0.54 + k * 0.24, 0.79, Vector3(0.32, 0.03, 0.09), "#2e2f33")
			"spindle":
				put.call(door_u + 1.2, sy - 0.42, 0.79, Vector3(0.05, 0.4, 0.08), "#6a4a30")
				put.call(door_u + 1.2, sy - 0.42, 0.8, Vector3(0.18, 0.16, 0.085), pc)
	var cu: float = a0 + 0.9 if bool(d.get("chimney_start", true)) else a1 - 0.9
	var cbase := at.call(cu, 0.0, -0.6) as Vector3
	var rh := float(d.get("roof_h", 1.7))
	obox(id, Vector3(cbase.x, h + rh * 0.55, cbase.z), Vector3(0.7, rh * 1.1 + 0.6, 0.7), Vector3.ZERO, String(d.get("chimney", "#6a6458")), occ)
	obox(id, Vector3(cbase.x, h + rh * 1.1 + 0.33, cbase.z), Vector3(0.82, 0.12, 0.82), Vector3.ZERO, "#4a4640", occ)


func _square_dress(g: String) -> void:
	var wood := "#6a4a30"
	var dark := "#3a2a1c"
	var stone := "#8a8478"
	var mc := Vector2(0.0, 16.5)
	circle(mc.x, mc.y, 1.15, 0.5, "stone")
	round_piece("step", g, mc.x, mc.y, 1.15, 0.25, "#7a756a")
	round_piece("step", g, mc.x, mc.y, 0.8, 0.25, stone)
	pieces[-1].y0 = 0.25
	obox(g, Vector3(mc.x, 0.5 + 1.25, mc.y), Vector3(0.28, 2.5, 0.28), Vector3.ZERO, stone)
	obox(g, Vector3(mc.x, 2.75, mc.y), Vector3(0.9, 0.22, 0.22), Vector3.ZERO, stone)
	obox(g, Vector3(mc.x, 3.15, mc.y), Vector3(0.22, 0.6, 0.22), Vector3.ZERO, stone)
	obox(g, Vector3(mc.x, 0.55, mc.y + 0.5), Vector3(0.5, 0.06, 0.3), Vector3(0, 0.3, 0), "#5a3a2a")
	var wl := Vector2(-4.0, 22.0)
	for s: float in [-1.0, 1.0]:
		obox(g, Vector3(wl.x + s * 1.0, 1.15, wl.y), Vector3(0.16, 2.3, 0.16), Vector3.ZERO, dark)
	obox(g, Vector3(wl.x, WELL_WINDLASS_Y, wl.y), Vector3(2.1, 0.12, 0.12), Vector3.ZERO, wood)
	obox(g, Vector3(wl.x + 1.2, 1.6, wl.y), Vector3(0.06, 0.4, 0.06), Vector3(0, 0, 0.4), "#2e2f33")
	for s: float in [-1.0, 1.0]:
		obox(g, Vector3(wl.x, 2.45, wl.y + s * 0.45), Vector3(2.4, 0.05, 1.0), Vector3(s * 0.5, 0, 0), "#4e4842")
	obox(g, Vector3(wl.x + 0.2, WELL_WINDLASS_Y - 0.14, wl.y), Vector3(0.025, 0.22, 0.025), Vector3.ZERO, "#8a7450")
	obox(g, Vector3(wl.x + 0.2, WELL_WINDLASS_Y - 0.26, wl.y), Vector3(0.04, 0.03, 0.04), Vector3(0.3, 0.5, 0.2), "#a8926a")
	round_piece("bucket", g, wl.x + 0.75, wl.y + 0.85, 0.17, 0.3, "#5a4430")
	pieces[-1].y0 = 1.0
	var tr := [TROUGH.position.x, TROUGH.position.y, TROUGH.end.x, TROUGH.end.y]
	box(tr, 0.55, "stone")
	piece("trough", g, tr, 0.55, "#6a675e")
	obox(g, Vector3((tr[0] + tr[2]) / 2.0, 0.5, (tr[1] + tr[3]) / 2.0), Vector3(tr[2] - tr[0] - 0.2, 0.02, tr[3] - tr[1] - 0.2), Vector3.ZERO, "#1e2a2a")
	var nb := Vector2(0.5, 13.2)
	circle(nb.x, nb.y, 0.5, 2.0, "prop", { "surface": "wood" })
	for s: float in [-1.0, 1.0]:
		obox(g, Vector3(nb.x + s * 0.75, 1.0, nb.y), Vector3(0.12, 2.0, 0.12), Vector3.ZERO, dark)
	obox(g, Vector3(nb.x, 1.45, nb.y + 0.02), Vector3(1.5, 0.9, 0.06), Vector3.ZERO, "#5a4030")
	obox(g, Vector3(nb.x, 2.05, nb.y + 0.1), Vector3(1.8, 0.05, 0.4), Vector3(0.35, 0, 0), "#4e4842")
	for p: Array in [[-0.45, 1.6, 0.1], [0.05, 1.5, -0.08], [0.45, 1.62, 0.05], [-0.2, 1.22, 0.12], [0.35, 1.2, -0.1]]:
		obox(g, Vector3(nb.x + float(p[0]), float(p[1]), nb.y + 0.06), Vector3(0.32, 0.38, 0.01), Vector3(0, 0, float(p[2])), "#e0d6bc")
	in_era(Era.PRESENT, func() -> void:
		for c: Array in [[6.6, 0.5], [7.5, -0.3], [8.2, 1.1]]:
			var cp := Vector3(float(c[0]), 5.42, 16.0)
			obox(g, cp, Vector3(0.22, 0.12, 0.1), Vector3(0, float(c[1]), 0.2), "#141416")
			obox(g, cp + Vector3(0.12, 0.08, 0), Vector3(0.08, 0.08, 0.08), Vector3(0, float(c[1]), 0), "#141416"))
	var stalls := [[-4.25, 29.0, "turnips"], [-8.75, 29.0, "cloth"], [7.75, 29.0, "apples"]]
	for st: Array in stalls:
		var sx := float(st[0])
		var sz := float(st[1])
		match String(st[2]):
			"turnips", "apples":
				var col := "#c8b8c8" if st[2] == "turnips" else "#8a2a1e"
				for k in 2:
					var cx := sx - 0.8 + k * 1.2
					obox(g, Vector3(cx, 1.12, sz), Vector3(0.7, 0.24, 0.5), Vector3(0, 0.1 * k, 0), "#6b5236")
					for j in 6:
						obox(g, Vector3(cx - 0.22 + (j % 3) * 0.22, 1.27, sz - 0.1 + (j / 3) * 0.2), Vector3(0.12, 0.1, 0.12), Vector3(0, j, 0), col)
			"cloth":
				for k in 3:
					obox(g, Vector3(sx - 0.9 + k * 0.7, 1.12, sz), Vector3(0.5, 0.22, 0.6), Vector3(0, 0.2 * (k - 1), 0), ["#6a3a4a", "#3a4a6a", "#8a7a4a"][k])
				for k in 3:
					round_piece("pot", g, sx + 1.3 - k * 0.3, sz + 0.75, 0.14, 0.3, "#8a5a3a")
	obox(g, Vector3(9.2, 0.18, 31.0), Vector3(0.5, 0.36, 0.4), Vector3(0, 0.4, 1.3), "#a8884a")
	for k in 7:
		obox(g, Vector3(9.45 + sin(k * 1.7) * 0.22, 0.06, 31.35 + k * 0.28), Vector3(0.12, 0.11, 0.12), Vector3(0, k, 0), "#8a2a1e")
	for hb: Array in [[-8.6, 11.6, 0.2], [-7.6, 11.1, -0.3], [-8.1, 11.4, 0.0]]:
		var y := 0.75 if float(hb[2]) == 0.0 else 0.25
		var p := Vector3(float(hb[0]), y, float(hb[1]))
		obox(g, p, Vector3(0.9, 0.5, 0.5), Vector3(0, float(hb[2]), 0), "#b8a050")
	box([-9.2, 10.7, -7.1, 12.0], 0.9, "prop", { "surface": "wood" })
	var wp := [-13.9, 31.0, -13.2, 33.6]
	box(wp, 1.1, "prop", { "surface": "wood" })
	for k in 12:
		var lz: float = wp[1] + 0.25 + (k % 6) * 0.42
		var ly := 0.18 + (k / 6) * 0.32
		obox(g, Vector3(-13.55, ly, lz), Vector3(0.6, 0.3, 0.3), Vector3(0, 0, 0), ["#7a5a3a", "#6a4a30", "#8a6a42"][k % 3])
	round_piece("block", g, -12.4, 30.2, 0.3, 0.55, "#6a4a30")
	circle(-12.4, 30.2, 0.3, 0.55, "prop", { "surface": "wood" })
	obox(g, Vector3(-12.3, 0.85, 30.2), Vector3(0.04, 0.6, 0.04), Vector3(0, 0, -0.4), "#6a4a30")
	obox(g, Vector3(-12.45, 0.6, 30.2), Vector3(0.18, 0.12, 0.03), Vector3(0, 0, -0.4), "#7a7c82")
	for pz: float in [23.4, 27.4]:
		round_piece("pole", g, -12.6, pz, 0.05, 2.2, dark)
		circle(-12.6, pz, 0.08, 2.2, "prop", { "surface": "wood" })
	obox(g, Vector3(-12.6, 2.05, 25.4), Vector3(0.015, 0.015, 4.0), Vector3.ZERO, "#8a7a5a")
	for k in 5:
		obox(g, Vector3(-12.6, 1.72, 23.9 + k * 0.72), Vector3(0.02, 0.62, 0.5), Vector3(0, 0, 0.05 * (k % 2)), ["#d8d0bc", "#8a6a5a", "#c8c0a8", "#5a6a7a", "#d8d0bc"][k])


func _toolshed(g: String, d: Dictionary) -> void:
	var id := "toolshed"
	_small_building(id, g, d, SHED_DOOR)
	var r := _floats(d.rect)
	var w: float = r[2] - r[0]
	var wood := "#7a5a3a"
	var iron := "#4a4b50"
	var occ := { "occ": id }
	var bz: float = r[1] + WALL_T / 2.0 + 0.05
	obox(id, Vector3(r[0] + w / 2.0, 1.6, bz), Vector3(w - 0.5, 0.07, 0.05), Vector3.ZERO, "#5a4030", occ)
	var x: float = r[0] + 0.55
	for t: String in ["rake", "fork", "scythe"]:
		obox(id, Vector3(x, 0.95, bz + 0.04), Vector3(0.035, 1.45, 0.035), Vector3(0, 0, 0.05), wood, occ)
		match t:
			"rake":
				obox(id, Vector3(x, 1.7, bz + 0.05), Vector3(0.36, 0.045, 0.045), Vector3.ZERO, iron, occ)
				for k in 5:
					obox(id, Vector3(x - 0.15 + k * 0.075, 1.63, bz + 0.06), Vector3(0.014, 0.1, 0.014), Vector3.ZERO, iron, occ)
			"fork":
				for k in 3:
					obox(id, Vector3(x - 0.06 + k * 0.06, 1.78, bz + 0.05), Vector3(0.014, 0.2, 0.014), Vector3.ZERO, iron, occ)
			"scythe":
				obox(id, Vector3(x + 0.26, 1.7, bz + 0.06), Vector3(0.55, 0.055, 0.012), Vector3(0, 0, -0.25), "#8a8c92", occ)
		x += 0.62
	var wx: float = r[0] + WALL_T / 2.0 + 0.03
	obox(id, Vector3(wx, 1.45, r[1] + 0.9), Vector3(0.01, 0.16, 0.6), Vector3(0.1, 0, 0), "#8a8c92", occ)
	obox(id, Vector3(wx + 0.01, 1.42, r[1] + 1.25), Vector3(0.03, 0.12, 0.1), Vector3.ZERO, "#6a4a30", occ)
	obox(id, Vector3(wx, 1.6, r[1] + 1.6), Vector3(0.01, 0.22, 0.04), Vector3(0.6, 0, 0), "#8a8c92", occ)
	obox(id, Vector3(wx + 0.01, 1.45, r[1] + 1.66), Vector3(0.03, 0.12, 0.03), Vector3.ZERO, "#6a4a30", occ)
	obox(id, Vector3(r[2] - 0.3, 0.7, r[1] + 0.35), Vector3(0.035, 1.35, 0.035), Vector3(0.12, 0, -0.1), wood, occ)
	obox(id, Vector3(r[2] - 0.38, 0.06, r[1] + 0.42), Vector3(0.16, 0.12, 0.03), Vector3(0, 0.4, 0), iron, occ)
	obox(id, Vector3(r[2] - 0.5, 0.75, r[1] + 0.3), Vector3(0.03, 1.4, 0.03), Vector3(0.08, 0, 0.12), wood, occ)
	obox(id, Vector3(r[2] - 0.58, 0.12, r[1] + 0.32), Vector3(0.2, 0.24, 0.1), Vector3(0, 0.2, 0.12), "#a8904a", occ)
	round_piece("bucket", id, r[2] - 0.45, r[3] - 0.5, 0.16, 0.3, "#5a4430")
	round_piece("hoop", id, r[2] - 0.45, r[3] - 0.5, 0.165, 0.03, iron)
	pieces[-1].y0 = 0.22
	round_piece("rope", id, r[0] + 1.3, r[1] + 0.5, 0.22, 0.08, "#8a7450")
	round_piece("stool", id, r[0] + 0.45, r[3] - 0.55, 0.17, 0.45, "#6b5236")
	obox(id, Vector3(r[0] + 0.45, 0.49, r[3] - 0.55), Vector3(0.2, 0.06, 0.07), Vector3(0, 0.5, 0), "#7a7a72", occ)
	round_piece("sack", id, r[2] - 0.35, r[1] + 1.05, 0.2, 0.45, "#8a7a5a")
	box([r[2] - 0.7, r[1] + 0.15, r[2] - 0.15, r[1] + 0.6], 0.6, "prop", { "surface": "wood" })
	circle(r[2] - 0.35, r[1] + 1.05, 0.22, 0.45, "prop", { "surface": "wood" })
	quest.toolshed = { "rect": r, "door": SHED_DOOR }


func _smithy(g: String, d: Dictionary) -> void:
	var at: Vector2 = _small_building(SmithyDress.ID, g, d, SMITHY_DOOR).at
	var wh := float(d.wall_h)
	quest.smithy = { "door": SMITHY_DOOR, "rect": _floats(d.rect) }.merged(SmithyDress.dress(self, d))
	var anvil: Vector2 = quest.smithy.anvil
	_smithy_sign(SmithyDress.ID, String(d.door.side), at, wh)
	_late_lights.append(Lamp.light(Vector3(anvil.x, wh - 0.6, anvil.y), SmithyDress.ID, "still", 4.0, 11.0, "ffcf9a"))


func _smithy_sign(id: String, side: String, door: Vector2, wh: float) -> void:
	var out := { "e": Vector3(1, 0, 0), "w": Vector3(-1, 0, 0), "s": Vector3(0, 0, 1), "n": Vector3(0, 0, -1) }[side] as Vector3
	var yaw := { "e": 0.0, "w": PI, "s": -PI / 2.0, "n": PI / 2.0 }[side] as float
	var ln := { "occ": id, "line": [1.0, door.x] if side == "e" or side == "w" else [2.0, door.y] }
	var base := Vector3(door.x, 0, door.y)
	var put := func(u: float, y: float, size: Vector3, roll: float, col: String, fat := 0.0) -> void:
		obox(id, base + out * u + Vector3(0, y, 0), Vector3(size.x, size.y, size.z + fat), Vector3(0, yaw, roll), col, ln)
	var iron := "#2a2b2f"
	var k := 1.25
	var bw := 1.0 * k
	var bh := 0.64 * k
	var bu := 0.3 + bw / 2.0
	var by := wh - 0.22 - bh / 2.0
	put.call((bu + bw / 2.0 + 0.2) / 2.0, wh - 0.1, Vector3(bu + bw / 2.0 + 0.2, 0.06, 0.06), 0.0, iron)
	put.call(0.12, wh - 0.35, Vector3(0.06, 0.5, 0.06), 0.0, iron)
	put.call(0.34, wh - 0.3, Vector3(0.5, 0.04, 0.04), 0.78, iron)
	for u: float in [bu - bw / 2.0 + 0.1, bu + bw / 2.0 - 0.1]:
		put.call(u, wh - 0.16, Vector3(0.025, 0.12, 0.025), 0.0, iron)
	put.call(bu, by, Vector3(bw, bh, 0.05), 0.0, "#b39a70")
	for e: float in [1.0, -1.0]:
		put.call(bu, by + e * bh / 2.0, Vector3(bw + 0.04, 0.04, 0.0), 0.0, "#5a4430", 0.07)
	var mark := func(du: float, dy: float, w: float, h: float, roll: float) -> void:
		put.call(bu + du * k, by + dy * k, Vector3(w * k, h * k, 0.0), roll, iron, 0.07)
	mark.call(0.04, -0.02, 0.42, 0.08, 0.0)
	mark.call(-0.24, 0.0, 0.14, 0.045, 0.0)
	mark.call(0.04, -0.1, 0.13, 0.09, 0.0)
	mark.call(0.04, -0.18, 0.32, 0.06, 0.0)
	mark.call(0.02, 0.15, 0.4, 0.03, 0.55)
	mark.call(0.18, 0.26, 0.06, 0.13, 0.55)
	mark.call(0.0, 0.15, 0.42, 0.025, -0.55)
	mark.call(0.03, 0.16, 0.42, 0.025, -0.45)


func _cart(g: String, d: Dictionary) -> void:
	var c := Vector2(float(d.at[0]), float(d.at[1]))
	var yaw := deg_to_rad(float(d.get("rot", 0.0)))
	var tilt := -0.32
	var frame := Basis.from_euler(Vector3(tilt, yaw, 0.0))
	var flat := Basis.from_euler(Vector3(0.0, yaw, 0.0))
	var base := Vector3(c.x, 0.55, c.y)
	var wood := "#6a5034"
	var dark := "#4e3a26"
	var on_cart := func(local: Vector3, size: Vector3, roll: float, col: String) -> void:
		obox(g, base + frame * local, size, Vector3(tilt, yaw, roll), col)
	on_cart.call(Vector3(0, 0, 0), Vector3(2.4, 0.08, 1.4), 0.0, wood)
	for zs: float in [-0.66, 0.66]:
		on_cart.call(Vector3(0, -0.22, zs), Vector3(2.4, 0.4, 0.06), 0.0, dark)
	for xs: float in [-1.17, 1.17]:
		on_cart.call(Vector3(xs, -0.22, 0), Vector3(0.06, 0.4, 1.26), 0.0, dark)
	on_cart.call(Vector3(0, 0.12, 0), Vector3(0.1, 0.1, 1.7), 0.0, dark)
	for k in 2:
		on_cart.call(Vector3(-1.2 - 0.9, 0.1, -0.35 + 0.7 * k), Vector3(1.8, 0.07, 0.07), 0.0, wood)
	var wr := 0.55
	for k in 10:
		var a := TAU * k / 10.0
		on_cart.call(Vector3(sin(a) * wr, 0.12 + cos(a) * wr, 0.88), Vector3(TAU * wr / 10.0 + 0.03, 0.08, 0.08), -a, dark)
	for k in 2:
		on_cart.call(Vector3(0, 0.12, 0.88), Vector3(2.0 * wr, 0.05, 0.05), PI / 2.0 * k, wood)
	var wp := Vector3(c.x, 0.04, c.y) + flat * Vector3(0.6, 0, -1.45)
	for k in 10:
		var a := TAU * k / 10.0
		obox(g, wp + flat * Vector3(sin(a) * wr, 0, cos(a) * wr), Vector3(TAU * wr / 10.0 + 0.03, 0.07, 0.08),
			Vector3(0, yaw + a, 0), dark)
	if bool(d.get("smith", false)):
		var bone := "#ece3cc"
		var lie := func(local: Vector3, size: Vector3, turn: float) -> void:
			obox(g, Vector3(c.x, 0, c.y) + flat * local, size, Vector3(0, yaw + turn, 0), bone)
		var spine := -0.45
		lie.call(Vector3(0.3, 0.06, 0.78), Vector3(0.7, 0.07, 0.07), spine)
		for k in 4:
			lie.call(Vector3(0.12 + 0.13 * k, 0.09, 0.7 + 0.06 * k), Vector3(0.06, 0.06, 0.46 - 0.05 * k), spine)
		lie.call(Vector3(-0.12, 0.07, 0.56), Vector3(0.3, 0.1, 0.3), spine)
		lie.call(Vector3(0.72, 0.16, 1.05), Vector3(0.32, 0.3, 0.34), 0.35)
		lie.call(Vector3(0.84, 0.05, 1.18), Vector3(0.2, 0.07, 0.17), 0.35)
		lie.call(Vector3(0.28, 0.05, 1.12), Vector3(0.44, 0.07, 0.07), 0.75)
		lie.call(Vector3(-0.06, 0.05, 1.42), Vector3(0.4, 0.06, 0.06), 1.05)
		lie.call(Vector3(-0.22, 0.03, 1.62), Vector3(0.16, 0.04, 0.14), 1.05)
		var wear := func(local: Vector3, size: Vector3, turn: float, col: String, roll := 0.0) -> void:
			obox(g, Vector3(c.x, 0, c.y) + flat * local, size, Vector3(roll, yaw + turn, 0), col)
		var leather := "#4a2e1c"
		var linen := "#9c917a"
		var iron := "#3a3b40"
		wear.call(Vector3(0.24, 0.135, 0.76), Vector3(0.32, 0.02, 0.24), spine + 0.12, leather)
		wear.call(Vector3(-0.08, 0.13, 0.72), Vector3(0.38, 0.02, 0.4), spine - 0.08, leather)
		wear.call(Vector3(0.06, 0.07, 1.0), Vector3(0.24, 0.02, 0.18), 0.6, leather, 0.45)
		wear.call(Vector3(0.48, 0.13, 0.92), Vector3(0.36, 0.02, 0.04), spine + 1.3, leather)
		wear.call(Vector3(0.3, 0.085, 1.1), Vector3(0.2, 0.09, 0.12), 0.75, linen)
		wear.call(Vector3(0.5, 0.012, 1.34), Vector3(0.2, 0.012, 0.12), 1.4, linen)
		wear.call(Vector3(-1.38, 0.09, 0.5), Vector3(0.3, 0.18, 0.13), 0.1, "#2a2018")
		wear.call(Vector3(-1.26, 0.05, 0.36), Vector3(0.14, 0.1, 0.12), 0.1, "#2a2018")
		var hd := Vector3(0.6, 0, -0.8)
		var hh := Vector3(-0.75, 0.06, 1.95)
		wear.call(hh + hd * 0.3 + Vector3(0, -0.025, 0), Vector3(0.52, 0.05, 0.05), 0.927, "#6b5236")
		wear.call(hh, Vector3(0.12, 0.11, 0.27), 0.927, iron)
		wear.call(Vector3(1.35, 0.02, 1.35), Vector3(0.6, 0.03, 0.035), 0.42, iron)
		wear.call(Vector3(1.37, 0.05, 1.33), Vector3(0.6, 0.03, 0.035), 0.68, iron)
	var cp := flat * Vector3(1.75, 0, 0.75)
	var cr := [c.x + cp.x - 0.32, c.y + cp.z - 0.32, c.x + cp.x + 0.32, c.y + cp.z + 0.32]
	box(cr, 0.6, "prop", { "surface": "wood" })
	piece("crate", g, cr, 0.6, "#7a5c38")
	for k in 3:
		obox(g, Vector3(c.x, 0.03, c.y) + flat * Vector3(1.2 + 0.12 * k, 0, -0.2 - 0.25 * k), Vector3(0.6, 0.05, 0.06),
			Vector3(0, yaw + 0.4 * k, 0), "#55565c")
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for q: Vector3 in [Vector3(-1.25, 0, -1.0), Vector3(1.25, 0, -1.0), Vector3(1.25, 0, 1.0), Vector3(-1.25, 0, 1.0)]:
		var p := flat * q
		lo = Vector2(minf(lo.x, c.x + p.x), minf(lo.y, c.y + p.z))
		hi = Vector2(maxf(hi.x, c.x + p.x), maxf(hi.y, c.y + p.z))
	var cb := [lo.x, lo.y, hi.x, hi.y]
	box(cb, 1.0, "prop", { "surface": "wood" })


func _shrine(g: String, d: Dictionary) -> void:
	var c := Vector2(float(d.at[0]), float(d.at[1]))
	var rr := func(u0: float, v0: float, u1: float, v1: float) -> Array: return [c.x + u0, c.y + v0, c.x + u1, c.y + v1]
	var at := func(u: float, y: float, v: float) -> Vector3: return Vector3(c.x + u, y, c.y + v)
	var stone := "#7a766c"
	var dark := "#5e5a52"
	var floor_r: Array = rr.call(-2.3, -3.0, 2.9, 3.0)
	_grass_before(floor_r)
	_floor(g, floor_r, { "floor": "#77736a", "floor_seam": "#55514a", "floor_kind": "flags" })
	var p1: Array = rr.call(-1.25, -1.6, 0.95, 1.6)
	box(p1, 2.6, "stone")
	piece("plinth", g, p1, 0.22, dark)
	piece("plinth", g, rr.call(-1.15, -1.4, 0.6, 1.4), 0.22, stone, 0.22)
	piece("altar", g, rr.call(-1.05, -1.15, 0.3, 1.15), 1.86, "#8a857a", 0.44)
	piece("altar", g, rr.call(-1.08, -1.18, 0.33, 1.18), 0.12, dark, 0.44)
	piece("altar", g, rr.call(-1.15, -1.28, 0.42, 1.28), 0.2, dark, 2.3)
	piece("altar", g, rr.call(-1.05, -1.35, -0.75, 1.35), 1.5, stone, 2.52)
	piece("altar", g, rr.call(-1.1, -1.45, -0.7, 1.45), 0.15, dark, 4.02)
	obox(g, at.call(-0.9, 4.42, 0.0), Vector3(0.3, 0.42, 0.42), Vector3(0.785, 0, 0), dark)
	var plates: Array = []
	for v: float in [0.86, 0.0, -0.86]:
		plates.append(at.call(-0.74, 3.27, v))
	var candles: Array = []
	var wax := ["#e6dcc2", "#d8cba8", "#efe6cf"]
	var spots := [[0.2, 2.5, -1.05, 0.05, 0.28], [0.2, 2.5, 1.05, 0.05, 0.22], [-0.25, 2.5, -0.85, 0.045, 0.18],
		[-0.25, 2.5, 0.85, 0.045, 0.3], [0.48, 0.44, -1.25, 0.045, 0.2], [0.48, 0.44, 1.22, 0.05, 0.26],
		[0.47, 0.44, -0.95, 0.04, 0.14], [0.8, 0.22, -1.45, 0.05, 0.3], [0.8, 0.22, -1.2, 0.04, 0.18],
		[0.8, 0.22, 1.42, 0.05, 0.22], [0.78, 0.22, 1.15, 0.04, 0.32], [1.2, 0.02, -2.0, 0.06, 0.36],
		[1.38, 0.02, -1.78, 0.05, 0.22], [1.05, 0.02, -2.25, 0.045, 0.16], [1.25, 0.02, 2.0, 0.06, 0.28],
		[1.42, 0.02, 1.8, 0.045, 0.4], [1.08, 0.02, 2.24, 0.05, 0.2], [1.55, 1.1, -2.1, 0.09, 0.22], [1.55, 1.1, 2.1, 0.09, 0.2]]
	for k in spots.size():
		var s: Array = spots[k]
		round_piece("candle", g, c.x + float(s[0]), c.y + float(s[2]), float(s[3]), float(s[4]), wax[k % wax.size()])
		pieces[-1].y0 = float(s[1])
		candles.append([at.call(float(s[0]), float(s[1]) + float(s[4]), float(s[2])), float(s[3])])
	for v: float in [-2.1, 2.1]:
		var post: Array = rr.call(1.38, v - 0.17, 1.72, v + 0.17)
		box(post, 1.1, "stone")
		piece("plinth", g, post, 1.0, dark)
		piece("plinth", g, rr.call(1.33, v - 0.22, 1.77, v + 0.22), 0.1, stone, 1.0)
	obox(g, at.call(0.78, 0.27, -0.55), Vector3(0.16, 0.1, 0.28), Vector3(0, 0.3, 0), "#a8743a")
	for a: Array in [[0.75, 0.35, "#a8322a"], [0.84, 0.47, "#b8402a"], [0.72, 0.53, "#6a8a2a"], [0.86, -0.85, "#a8322a"]]:
		obox(g, at.call(float(a[0]), 0.265, float(a[1])), Vector3(0.09, 0.09, 0.09), Vector3(0.3, float(a[1]) * 3.0, 0.2), String(a[2]))
	var gold := "#b8963a"
	round_piece("chalice", g, c.x + 0.47, c.y + 0.25, 0.06, 0.02, gold)
	pieces[-1].y0 = 0.44
	round_piece("chalice", g, c.x + 0.47, c.y + 0.25, 0.018, 0.12, gold)
	pieces[-1].y0 = 0.46
	round_piece("chalice", g, c.x + 0.47, c.y + 0.25, 0.07, 0.08, gold)
	pieces[-1].y0 = 0.58
	round_piece("bowl", g, c.x + 0.47, c.y - 0.35, 0.12, 0.06, "#6a5038")
	pieces[-1].y0 = 0.44
	for k in 4:
		obox(g, at.call(0.44 + 0.03 * (k % 2), 0.505, -0.38 + 0.04 * k), Vector3(0.05, 0.012, 0.05), Vector3(0, k, 0), "#c9a640")
	obox(g, at.call(0.52, 0.447, 0.0), Vector3(0.16, 0.012, 0.5), Vector3.ZERO, "#c8bca0")
	obox(g, at.call(0.606, 0.36, 0.0), Vector3(0.012, 0.17, 0.5), Vector3.ZERO, "#b8ac90")
	round_piece("jar", g, c.x + 1.25, c.y + 1.25, 0.08, 0.2, "#5a6a72")
	for f: Array in [[0.0, 0.0, "#e8e0c8"], [0.05, 0.4, "#e0c050"], [-0.05, -0.4, "#a070c0"]]:
		var tip: Vector3 = at.call(1.25 + float(f[0]) * 2.0, 0.44, 1.25 + float(f[1]) * 0.2)
		var root: Vector3 = at.call(1.25, 0.2, 1.25)
		obox(g, (root + tip) / 2.0, Vector3(0.015, 0.26, 0.015), Vector3(float(f[1]), 0, float(f[0]) * 4.0), "#3a5a2a")
		obox(g, tip, Vector3(0.07, 0.05, 0.07), Vector3(0, float(f[1]), 0), String(f[2]))
	var lp := Vector2(c.x + 2.2, c.y + 2.75)
	circle(lp.x, lp.y, 0.3, 1.0, "stone")
	round_piece("lectern", g, lp.x, lp.y, 0.3, 0.08, dark)
	round_piece("lectern", g, lp.x, lp.y, 0.13, 0.9, stone)
	var tilt := Vector3(-0.38, -0.6, 0.0)
	obox(g, Vector3(lp.x, 0.98, lp.y), Vector3(0.52, 0.05, 0.4), tilt, dark)
	var tb := Basis.from_euler(tilt)
	obox(g, Vector3(lp.x, 1.02, lp.y) + tb * Vector3(0, 0, 0), Vector3(0.46, 0.02, 0.32), tilt, "#4a2a1c")
	for s: float in [-1.0, 1.0]:
		obox(g, Vector3(lp.x, 1.04, lp.y) + tb * Vector3(s * 0.11, 0.0, 0.0), Vector3(0.2, 0.015, 0.28), tilt + Vector3(0, 0, -s * 0.06), "#e8dfc6")
	obox(g, Vector3(lp.x, 1.05, lp.y) + tb * Vector3(0.02, 0, 0.1), Vector3(0.012, 0.004, 0.2), tilt, "#7a2a22")
	_journal("journal_shrine", lp, [lp.x - 0.3, lp.y - 0.3, lp.x + 0.3, lp.y + 0.3])
	quest.shrine = { "at": c, "rect": p1, "front": Vector2(c.x + 1.55, c.y), "dial": at.call(0.3, 1.32, 0.0),
		"plates": plates, "candles": candles, "open": Burn.in_the_rain("candle", g, layout), "light": at.call(1.0, 1.4, 0.0) }


func _keeper_shed(g: String, d: Dictionary) -> void:
	var id := "keeper"
	var gate := _small_building(id, g, d, KEEPER_DOOR)
	var r := _floats(d.rect)
	var wh := float(d.wall_h)
	var at: Vector2 = gate.at
	var dw: float = gate.width
	var greens := ["#2f5a24", "#3d6a2a", "#264a1e", "#4a7a30"]
	var faces := [[Vector3(0, 0, 1), Vector3(1, 0, 0), r[3] + WALL_T / 2.0 + 0.02, r[0], r[2], { "occ": id, "line": [2.0, r[3]] }],
		[Vector3(1, 0, 0), Vector3(0, 0, 1), r[2] + WALL_T / 2.0 + 0.02, r[1], r[3], { "occ": id, "line": [1.0, r[2]] }]]
	for f: Array in faces:
		var n: Vector3 = f[0]
		var along: Vector3 = f[1]
		var e: float = f[2]
		var s := float(f[3]) + 0.3
		while s < float(f[4]) - 0.2:
			var p := along * s + n * e + Vector3(0, wh - 0.05, 0)
			_vine(id, p, rng.randf_range(0.6, 2.4) if absf(s - at.x) > dw / 2.0 or n.x > 0.5 else rng.randf_range(0.3, 0.55),
				along, n, greens, f[5])
			s += rng.randf_range(0.28, 0.5)
	var timber := ["#6a4e32", "#5a4028", "#7a5a3a", "#4e3a26"]
	for row in 4:
		for k in 11:
			var lz: float = r[1] + 1.2 + k * 0.19 + (0.09 if row % 2 == 1 else 0.0)
			obox(id, Vector3(r[0] + 0.5, 0.09 + row * 0.165, lz), Vector3(0.58, 0.16, 0.16), Vector3(0.785, 0, 0),
				timber[(k + row) % timber.size()])
	var ex: float = r[2] - WALL_T / 2.0 - 0.06
	var iron := "#45464c"
	for t: Array in [[r[1] + 0.9, "rake"], [r[1] + 1.5, "spade"], [r[1] + 2.1, "fork"], [r[1] + 3.9, "scythe"]]:
		var tz: float = t[0]
		var lean := Vector3(0, 0, 0.18)
		obox(id, Vector3(ex - 0.2, 0.8, tz), Vector3(0.05, 1.6, 0.05), lean, "#7a5a3a")
		match String(t[1]):
			"rake":
				obox(id, Vector3(ex - 0.06, 1.58, tz), Vector3(0.05, 0.05, 0.5), lean, iron)
				for k in 5:
					obox(id, Vector3(ex - 0.08, 1.52, tz - 0.2 + k * 0.1), Vector3(0.02, 0.1, 0.02), lean, iron)
			"spade":
				obox(id, Vector3(ex - 0.33, 0.12, tz), Vector3(0.03, 0.3, 0.22), lean, iron)
			"fork":
				for k in 3:
					obox(id, Vector3(ex - 0.33, 0.12, tz - 0.07 + k * 0.07), Vector3(0.02, 0.3, 0.02), lean, iron)
			"scythe":
				obox(id, Vector3(ex - 0.06, 1.55, tz - 0.3), Vector3(0.02, 0.06, 0.62), lean + Vector3(0.25, 0, 0), "#8a8c92")
	var bench := [r[0] + 2.0, r[1] + 0.2, r[0] + 4.6, r[1] + 0.95]
	box(bench, 0.85, "prop", { "surface": "wood" })
	piece("bench", id, bench, 0.85, "#6b5236")
	obox(id, Vector3(bench[0] + 0.45, 0.9, bench[1] + 0.4), Vector3(0.4, 0.1, 0.3), Vector3(0, 0.3, 0), "#7a6a52")
	for k in 2:
		round_piece("sack", id, r[0] + 0.5 + k * 0.55, r[3] - 0.6, 0.26, 0.55 - k * 0.1, "#8a7a5a")
	quest.shed = { "rect": r, "door": KEEPER_DOOR, "beat": (d.beat as Array).map(MapLayout._v2), "bench": bench, "cell": Vector3(bench[0] + 1.6, 0.85, bench[1] + 0.4) }


func _tomb_building(g: String, d: Dictionary) -> void:
	var id := "tomb"
	var gate := _small_building(id, g, d, TOMB_DOOR)
	var r := _floats(d.rect)
	var w: float = r[2] - r[0]
	var wh := float(d.wall_h)
	var at: Vector2 = gate.at
	var dw: float = gate.width
	var ln := { "occ": id, "line": [2.0, r[3]] }
	for side: Array in [[r[0], r[3], r[2], r[3], 0, 1], [r[0], r[1], r[2], r[1], 0, -1], [r[0], r[1], r[0], r[3], -1, 0], [r[2], r[1], r[2], r[3], 1, 0]]:
		var a2 := Vector2(float(side[0]), float(side[1]))
		var b2 := Vector2(float(side[2]), float(side[3]))
		var nrm := Vector2(float(side[4]), float(side[5]))
		var m := (a2 + b2) / 2.0 + nrm * 0.18
		var len_ := a2.distance_to(b2) + 0.3
		var sz := Vector3(len_, 0.3, 0.16) if nrm.x == 0.0 else Vector3(0.16, 0.3, len_)
		var lnk := { "occ": id, "line": [2.0, a2.y] if nrm.x == 0.0 else [1.0, a2.x] }
		if nrm.y > 0.0:
			for sx: float in [-1.0, 1.0]:
				var half_len := (w - dw) / 4.0 + 0.075
				obox(g, Vector3(at.x + sx * (dw / 2.0 + half_len), 0.15, m.y), Vector3(half_len * 2.0, 0.3, 0.16), Vector3.ZERO, "#66625a", lnk)
		else:
			obox(g, Vector3(m.x, 0.15, m.y), sz, Vector3.ZERO, "#66625a", lnk)
		obox(g, Vector3(m.x, wh - 0.09, m.y), sz, Vector3.ZERO, "#6e6a62", lnk)
	_tomb_front(id, r, at, dw, wh)
	for k in 9:
		var x: float = r[0] + 0.4 + k * (w - 0.8) / 8.0
		if absf(x - at.x) > dw / 2.0 + 0.2:
			obox(g, Vector3(x, 0.32, r[3] + 0.2), Vector3(rng_local(k, 0.5, 0.9), rng_local(k + 7, 0.15, 0.35), 0.02), Vector3.ZERO, "#3e4e2c", ln)
	var greens := ["#2f5a24", "#3d6a2a", "#264a1e", "#4a7a30"]
	var keep := rng.state
	var sv: float = r[0] + 0.4
	while sv < r[2] - 0.4:
		if absf(sv - at.x) > 1.7:
			_vine(id, Vector3(sv, wh - 0.15, r[3] + 0.06), 0.6 + fmod(sv * 3.7, 1.4), Vector3(1, 0, 0), Vector3(0, 0, 1), greens, ln)
		sv += 0.35 + fmod(sv * 1.3, 0.25)
	rng.state = keep
	_tomb_vault(id, r, at)


func _tomb_vault(id: String, r: Array, door: Vector2) -> void:
	var occ := { "occ": id }
	var tombs: Array = []
	var cx: float = (r[0] + r[2]) / 2.0
	for row in 3:
		for col in 3:
			var key := ""
			if row == 1 and col == 0:
				key = "W"
			elif row == 1 and col == 2:
				key = "E"
			elif row == 0 and col == 1:
				key = "N"
			elif row == 2 and col == 1:
				key = "S"
			var c := Vector2(cx + (col - 1) * 2.5, r[1] + 1.6 + row * 3.0)
			if key != "":
				model(id, "tomb_abbot", Vector3(c.x, 0, c.y))
				box([c.x - 0.75, c.y - 0.5, c.x + 0.75, c.y + 0.5], 3.0, "stone")
				for sx: float in [-0.72, 0.72]:
					var cp := Vector2(c.x + sx, c.y + 0.36)
					round_piece("candle", id, cp.x, cp.y, 0.035, 0.16, "#e6dcc2")
					pieces[-1].y0 = 1.03
					flame(id, Vector3(cp.x, 1.19, cp.y), 0.03, 0.08)
				_late_lights.append(Lamp.light(Vector3(c.x, 1.6, c.y + 1.0), id, "candle", 2.6, 6.5, "ffb46a", 1.4))
				tombs.append({ "niche": Vector3(c.x, 0.38, c.y + 0.36), "scale": 0.72, "key": key, "fallen": false })
				continue
			model(id, "tomb_upright", Vector3(c.x, 0, c.y))
			box([c.x - 0.6, c.y - 0.4, c.x + 0.6, c.y + 0.4], 2.4, "stone")
			var broken := row == 0 and col == 2
			if broken:
				obox(id, Vector3(c.x, 0.9, c.y + 0.02), Vector3(0.62, 0.9, 0.02), Vector3.ZERO, "#0e0c0a", occ)
				for k in 4:
					obox(id, Vector3(c.x + rng_local(k, -0.5, 0.5), 0.06, c.y + 0.9 + rng_local(k + 9, 0.0, 0.5)), Vector3(0.22, 0.12, 0.16),
						Vector3(0.3, rng_local(k + 20, 0.0, TAU), 0.2), "#5a5850", occ)
				lairs.append({ "kind": "grave", "at": c + Vector2(-0.9, 1.4), "area": "G" })
			tombs.append({ "niche": Vector3(c.x, 0.42, c.y + 0.3), "scale": 0.6, "key": "", "fallen": broken })
	for k in 6:
		obox(id, Vector3(rng_local(k, r[0] + 0.5, r[2] - 0.5), 0.03, rng_local(k + 30, r[1] + 0.5, r[3] - 1.4)), Vector3(0.3, 0.04, 0.05),
			Vector3(0, rng_local(k + 60, 0.0, TAU), 0), "#d8cfb8", occ)
	_late_lights.append(Lamp.light(Vector3(cx, 2.6, r[1] + 0.8), id, "still", 2.0, 9.0, "c8d8e0"))
	quest.tomb = { "tombs": tombs, "door": TOMB_DOOR }


static func rng_local(k: int, a: float, b: float) -> float:
	return a + (b - a) * fposmod(sin(k * 12.9898) * 43758.5453, 1.0)


func _tomb_front(id: String, r: Array, at: Vector2, dw: float, wh: float) -> void:
	var ln := { "occ": id, "line": [2.0, r[3]] }
	for sx: float in [-1.0, 1.0]:
		var px := at.x + sx * (dw / 2.0 + 0.35)
		obox(id, Vector3(px, wh / 2.0, r[3] + 0.25), Vector3(0.42, wh, 0.42), Vector3.ZERO, "#8a867c", ln)
		obox(id, Vector3(px, wh + 0.06, r[3] + 0.25), Vector3(0.56, 0.12, 0.56), Vector3.ZERO, "#6e6a62", ln)
		obox(id, Vector3(px, 0.08, r[3] + 0.25), Vector3(0.56, 0.16, 0.56), Vector3.ZERO, "#6e6a62", ln)
	obox(id, Vector3(at.x, wh + 0.2, r[3] + 0.25), Vector3(dw + 1.5, 0.28, 0.6), Vector3.ZERO, "#7a766c", ln)
	for sx: float in [-1.0, 1.0]:
		obox(id, Vector3(at.x + sx * 0.62, wh + 0.55, r[3] + 0.25), Vector3(1.45, 0.16, 0.62), Vector3(0, 0, -sx * 0.42), "#7a766c", ln)
	obox(id, Vector3(at.x, wh - 0.38, r[3] + 0.165), Vector3(1.1, 0.3, 0.04), Vector3.ZERO, "#5e5a52", ln)
	for k in 4:
		obox(id, Vector3(at.x - 0.35 + k * 0.24, wh - 0.38, r[3] + 0.19), Vector3(0.14, 0.04, 0.01), Vector3.ZERO, "#4a4740", ln)
	for k in 2:
		obox(id, Vector3(at.x, 0.08 + k * 0.0, r[3] + 0.75 + k * 0.4), Vector3(dw + 1.2 - k * 0.3, 0.16 - k * 0.07, 0.42), Vector3.ZERO, ["#6e6a62", "#66625a"][k])


func _fletcher(g: String, d: Dictionary) -> void:
	var r := _floats(d.rect)
	box(r, 0.8, "prop", { "surface": "wood" })
	piece("bench", g, r, 0.75, "#6b5236")
	var top := 0.75
	var x0: float = r[0]
	var z0: float = r[1]
	for k in 5:
		var z := z0 + 0.18 + k * 0.1
		obox(g, Vector3(x0 + 0.95, top + 0.012, z), Vector3(0.82, 0.016, 0.016), Vector3(0, 0.04 * (k - 2), 0), "#a07a4a")
		obox(g, Vector3(x0 + 0.62, top + 0.02, z), Vector3(0.14, 0.03, 0.006), Vector3(0.785, 0, 0), "#c8402e" if k % 2 == 0 else "#e8e0d0")
		obox(g, Vector3(x0 + 1.37, top + 0.014, z), Vector3(0.06, 0.02, 0.03), Vector3.ZERO, "#3a3b40")
	round_piece("pot", g, x0 + 1.7, z0 + 0.3, 0.07, 0.1, "#4a3a2a")
	pieces[-1].y0 = top
	obox(g, Vector3(x0 + 1.65, top + 0.01, z0 + 0.6), Vector3(0.22, 0.015, 0.04), Vector3(0, 0.5, 0), "#8a8c92")
	for k in 4:
		obox(g, Vector3(x0 + 0.25 + k * 0.07, top + 0.005, z0 + 0.62 - k * 0.04), Vector3(0.1, 0.006, 0.025), Vector3(0, 0.6 * k, 0),
			"#e8e0d0" if k % 2 == 0 else "#8a6a4a")
	for k in 5:
		obox(g, Vector3(r[2] + 0.08 + k * 0.025, 0.55, z0 + 0.25 + k * 0.06), Vector3(0.018, 1.1, 0.018), Vector3(0.05 * (k - 2), 0, -0.25), "#9a7448")
	round_piece("stool", g, (r[0] + r[2]) / 2.0, r[3] + 0.55, 0.2, 0.42, "#6b5236")
	if not quest.has("fletchers"):
		quest.fletchers = []
	(quest.fletchers as Array).append({ "rect": r, "at": Vector2((r[0] + r[2]) / 2.0, (r[1] + r[3]) / 2.0), "era": int(d.get("era", 0)) })


func _desk(g: String, d: Dictionary) -> void:
	var r := _floats(d.rect)
	box(r, 0.8, "prop", { "surface": "wood" })
	piece("desk", g, r, 0.78, "#5a4030")
	var c := Vector2((r[0] + r[2]) / 2.0, (r[1] + r[3]) / 2.0)
	obox(g, Vector3(c.x - 0.1, 0.795, c.y + 0.05), Vector3(0.44, 0.03, 0.32), Vector3(0, 0.15, 0), "#3a2418")
	for s: float in [-1.0, 1.0]:
		obox(g, Vector3(c.x - 0.1 + s * 0.1, 0.815, c.y + 0.05 + s * 0.015), Vector3(0.19, 0.012, 0.28), Vector3(0, 0.15, -s * 0.05), "#e8dfc6")
	round_piece("inkwell", g, c.x + 0.42, c.y - 0.12, 0.04, 0.06, "#1c1e24")
	pieces[-1].y0 = 0.78
	obox(g, Vector3(c.x + 0.36, 0.86, c.y - 0.08), Vector3(0.02, 0.2, 0.02), Vector3(0.3, 0, -0.5), "#e8e0d0")
	round_piece("candle", g, c.x + 0.55, c.y + 0.1, 0.05, 0.08, "#d8cba8")
	pieces[-1].y0 = 0.78
	round_piece("stool", g, c.x - 0.1, r[3] + 0.5, 0.2, 0.45, "#6b5236")
	_journal(String(d.line), c, r)


func _journal(line: String, at: Vector2, rect: Array, prompt := "READ THE JOURNAL") -> void:
	if not quest.has("journals"):
		quest.journals = []
	quest.journals.append({ "line": line, "at": at, "rect": rect, "prompt": prompt })


func _vine(group: String, p0: Vector3, down: float, along: Vector3, n: Vector3, greens: Array, ln: Dictionary) -> void:
	var p := p0
	var left := down
	while left > 0.05:
		var l := minf(0.28, left)
		var q := p + Vector3(0, -l, 0) + along * rng.randf_range(-0.09, 0.09)
		var y := (p - q).normalized()
		obox(group, (p + q) / 2.0, Vector3(0.045, p.distance_to(q) + 0.02, 0.03), Basis(y.cross(n).normalized(), y, n).get_euler(),
			"#2a3a1c", ln)
		for k in 2:
			var lp := p.lerp(q, rng.randf()) + along * rng.randf_range(-0.07, 0.07) + n * 0.02
			obox(group, lp, Vector3(rng.randf_range(0.1, 0.17), rng.randf_range(0.07, 0.11), 0.025),
				Basis(along, Vector3.UP, n).rotated(n, rng.randf_range(-1.2, 1.2)).get_euler(), greens[rng.randi() % greens.size()], ln)
		p = q
		left -= l


func _bell(g: String, d: Dictionary) -> void:
	var p := Vector2(float(d.at[0]), float(d.at[1]))
	var sym: String = d.symbol
	var y0 := float(d.get("base", 0.0))
	var groove := "#2a2824"
	var b := { "symbol": sym, "style": String(d.style), "area": g, "at": p }
	_clear_tufts([p.x - 1.3, p.y - 0.9, p.x + 1.3, p.y + 0.9])
	if d.style == "rope":
		round_piece("slab", g, p.x, p.y, 0.8, 0.05, "#6a665e")
		in_era(Era.PRESENT, _carve.bind(g, sym, Vector3(p.x, 0.05, p.y), 0.6, 0.07, groove))
		b.rope = Vector3(p.x, 0, p.y)
		b.ring = Vector3(p.x, 9.0, p.y)
		b.use = [p.x - 0.1, p.y - 0.1, p.x + 0.1, p.y + 0.1]
	else:
		var pl := [p.x - 0.5, p.y - 0.5, p.x + 0.5, p.y + 0.5]
		box(pl, y0 + 0.4, "stone")
		piece("plinth", g, pl, 0.4, "#77736a", y0)
		in_era(Era.PRESENT, _carve.bind(g, sym, Vector3(p.x, y0 + 0.4, p.y), 0.36, 0.05, groove))
		var timber := "#3a2a1c"
		for s: float in [-0.85, 0.85]:
			circle(p.x + s, p.y, 0.1, 2.8, "prop", { "surface": "wood" })
			piece("post", g, [p.x + s - 0.08, p.y - 0.08, p.x + s + 0.08, p.y + 0.08], 2.8, timber, y0)
			obox(g, Vector3(p.x + s * 0.62, y0 + 2.45, p.y), Vector3(0.5, 0.07, 0.07), Vector3(0, 0, -s * 0.7), timber)
		piece("beam", g, [p.x - 1.05, p.y - 0.09, p.x + 1.05, p.y + 0.09], 0.18, timber, y0 + 2.7)
		b.hang = Vector3(p.x, y0 + 2.7, p.y)
		b.ring = Vector3(p.x, y0 + 2.1, p.y)
		b.use = pl
	if not quest.has("bells"):
		quest.bells = {}
	quest.bells[sym] = b


func _carve(group: String, sym: String, c: Vector3, half: float, width: float, color: String) -> void:
	for s: Dictionary in Glyphs.strokes(sym, c, Vector3.RIGHT, Vector3.FORWARD, Vector3.UP, half, width, 0.012):
		obox(group, s.at, s.size, s.rot, color)


func _grass_before(r: Array) -> void:
	for p: Dictionary in pieces:
		if p.kind == "tuft" and Rect2(r[0], r[1], r[2] - r[0], r[3] - r[1]).has_point(_centre(p)):
			p.era = Era.PAST


func _clear_tufts(r: Array) -> void:
	pieces = pieces.filter(func(p: Dictionary) -> bool:
		return not (p.kind == "tuft" and float(p.at[0]) > float(r[0]) and float(p.at[0]) < float(r[2])
			and float(p.at[1]) > float(r[1]) and float(p.at[1]) < float(r[3])))


func _orchard(g: String, d: Dictionary) -> void:
	var r := _floats(d.rect)
	var r2 := RandomNumberGenerator.new()
	r2.seed = 2026
	var side: Array = []
	for gd: Dictionary in layout.data.get("dressing", []):
		if String(gd.get("kind", "")) == "glade":
			side = gd.path
	var side_dist := func(x: float, z: float) -> float:
		var best := INF
		for i in range(side.size() - 1):
			best = minf(best, Geometry2D.get_closest_point_to_segment(Vector2(x, z), MapLayout._v2(side[i]), MapLayout._v2(side[i + 1])).distance_to(Vector2(x, z)))
		return best
	var plots := [[r[1] + 1.0, 12.6, ["apple"]], [16.0, 28.6, ["pear", "plum", "pear"]], [32.0, r[3] - 0.5, ["apple"]]]
	var leaves := { "apple": ["#3e5a2a", "#46622e", "#3a5428", "#4a5e2c"], "pear": ["#4a6230", "#526a34", "#466030"],
		"plum": ["#34482a", "#3a4a2c", "#30442a"], "young": ["#5a7a3a", "#567636"], "dead": ["#000000"] }
	var sizes := { "apple": [4.8, 6.2, 2.0, 2.6], "pear": [5.8, 7.2, 1.5, 1.9], "plum": [4.0, 5.2, 1.6, 2.0], "dead": [4.4, 5.6, 1.6, 1.8],
		"young": [2.0, 2.6, 0.55, 0.7] }
	var made: Array = []
	for pi in plots.size():
		var pl: Array = plots[pi]
		var z: float = float(pl[0]) + 1.6
		var row := 0
		while z < float(pl[1]) - 0.8:
			var x: float = r[0] + 1.8 + (2.6 if row % 2 == 1 else 0.0)
			var kinds: Array = pl[2]
			var kind: String = kinds[row % kinds.size()]
			while x < r[2] - 1.2:
				var px := x + r2.randf_range(-0.5, 0.5)
				var pz := z + r2.randf_range(-0.45, 0.45)
				x += 5.2
				var roll := r2.randf()
				if path_dist(px, pz) < 2.8 or side_dist.call(px, pz) < 2.6 or Vector2(px, pz).distance_to(Vector2(-28, 40)) < 3.2:
					continue
				var style := kind
				if pi == 0 and px > -31.0:
					style = "young"
				elif roll < 0.05:
					round_piece("stump", g, px, pz, 0.26, 0.4, "#4a3a2a")
					circle(px, pz, 0.26, 0.4, "prop", { "surface": "wood" })
					continue
				elif roll < 0.11:
					style = "dead"
				var sz: Array = sizes[style]
				var h := r2.randf_range(float(sz[0]), float(sz[1]))
				var cr := r2.randf_range(float(sz[2]), float(sz[3]))
				var cols: Array = leaves[style]
				circle(px, pz, 0.3 if style != "young" else 0.12, h, "tree")
				trees.append([px, pz, cr, h])
				pieces.append({ "kind": "fruit_tree", "group": g, "at": [px, pz], "h": h, "r": cr, "color": cols[r2.randi() % cols.size()],
					"style": style, "seed": r2.randi(), "y0": 0.0 })
				made.append([px, pz, style, h, cr])
				if style == "apple" and r2.randf() < 0.45:
					in_era(Era.PRESENT, _windfall.bind(g, Vector2(px, pz), cr, r2))
			z += 4.4
			row += 1
	in_era(Era.PRESENT, _picking.bind(g, made, r2))
	var cs := Vector2(-37.0, 15.6)
	box([cs.x - 0.9, cs.y - 0.35, cs.x + 0.9, cs.y + 0.35], 1.0, "prop", { "surface": "wood" })
	for k in 3:
		obox(g, Vector3(cs.x - 0.45 + 0.9 * (k % 2), 0.25 + 0.5 * int(k / 2), cs.y), Vector3(0.8, 0.48, 0.6), Vector3(0, r2.randf_range(-0.1, 0.1), 0), "#7a6040")
	var wb := Vector2(-44.0, 31.3)
	box([wb.x - 0.8, wb.y - 0.4, wb.x + 0.8, wb.y + 0.4], 0.7, "prop", { "surface": "wood" })
	obox(g, Vector3(wb.x, 0.5, wb.y), Vector3(1.0, 0.3, 0.7), Vector3(0, 0, 0.08), "#6a5236")
	obox(g, Vector3(wb.x + 0.65, 0.25, wb.y), Vector3(0.45, 0.45, 0.08), Vector3.ZERO, "#3a3a36")
	for s: float in [-0.25, 0.25]:
		obox(g, Vector3(wb.x - 0.7, 0.45, wb.y + s), Vector3(0.9, 0.05, 0.05), Vector3(0, 0, -0.2), "#5a4430")


func _windfall(g: String, at: Vector2, cr: float, r2: RandomNumberGenerator) -> void:
	for k in r2.randi_range(3, 7):
		var a := r2.randf() * TAU
		var dd := r2.randf_range(0.5, cr * 0.9)
		obox(g, Vector3(at.x + cos(a) * dd, 0.05, at.y + sin(a) * dd), Vector3(0.11, 0.1, 0.11), Vector3(0, a, 0),
			["#8a2a22", "#6a2a1e", "#9a4a2a"][k % 3])


func _picking(g: String, made: Array, r2: RandomNumberGenerator) -> void:
	var big := made.filter(func(m: Array) -> bool: return m[2] == "apple" or m[2] == "pear")
	for k in mini(3, big.size()):
		var m: Array = big[(k * 7 + 3) % big.size()]
		var a := r2.randf() * TAU
		var foot := Vector3(float(m[0]) + cos(a) * 1.3, 0, float(m[1]) + sin(a) * 1.3)
		var head := Vector3(float(m[0]) + cos(a) * 0.3, 3.0, float(m[1]) + sin(a) * 0.3)
		var up := (head - foot).normalized()
		var across := up.cross(Vector3.UP).normalized()
		var eu := Basis(across, up, across.cross(up)).get_euler()
		var len_ := foot.distance_to(head)
		for s: float in [-0.22, 0.22]:
			var c := (foot + head) / 2.0 + across * s
			obox(g, c, Vector3(0.06, len_, 0.06), eu, "#7a6040")
		for k2 in 8:
			var c := foot.lerp(head, (k2 + 0.7) / 8.5)
			obox(g, c, Vector3(0.44, 0.04, 0.04), eu, "#6a5236")
	for k in mini(5, made.size()):
		var m: Array = made[(k * 11 + 5) % made.size()]
		if m[2] == "young" or m[2] == "dead":
			continue
		var b := Vector2(float(m[0]) + 1.0, float(m[1]) + 0.6)
		round_piece("basket", g, b.x, b.y, 0.26, 0.3, "#a8884a")
		round_piece("apples", g, b.x, b.y, 0.22, 0.06, "#9a3a26" if m[2] != "pear" else "#a8a040")
		pieces[-1].y0 = 0.26


func _glade(g: String, d: Dictionary) -> void:
	var r := _floats(d.rect)
	var sh := MapLayout._v2(d.shrine)
	var path: Array = d.path
	var r2 := RandomNumberGenerator.new()
	r2.seed = 314
	in_era(Era.PRESENT, func() -> void:
		for i in range(path.size() - 1):
			pieces.append({ "kind": "path", "group": g, "a": path[i], "b": path[i + 1], "w": 1.3, "color": "#54452f", "h": 0.0, "y0": 0.014 + 0.005 * (i % 2) }))
	var gap := MapLayout._v2(path[path.size() - 2])
	var x: float = r[0] + 0.8
	while x < r[2] - 0.4:
		if absf(x - gap.x) > 1.6:
			var tz: float = r[1] + r2.randf_range(-0.3, 0.6)
			var tx := x + r2.randf_range(-0.3, 0.3)
			var h := r2.randf_range(4.5, 6.5)
			var cr := r2.randf_range(1.3, 1.8)
			circle(tx, tz, 0.35, h, "tree")
			trees.append([tx, tz, cr, h])
			round_piece("tree", "forest", tx, tz, cr, h, ["#22351f", "#26391f", "#1f3220"][r2.randi() % 3])
			b_style("pine")
		x += r2.randf_range(1.5, 2.0)
	in_era(Era.PRESENT, _before_the_shrine.bind(g, r, sh, path, gap, r2))


func _before_the_shrine(g: String, r: Array, sh: Vector2, path: Array, gap: Vector2, r2: RandomNumberGenerator) -> void:
	var c := Vector2(sh.x + 4.3, sh.y)
	for k in 9:
		var a := TAU * k / 9.0
		obox(g, Vector3(c.x + cos(a) * 1.6, 0.006, c.y + sin(a) * 1.8), Vector3(2.4, 0.01, 1.6), Vector3(0, a, 0), ["#4a4232", "#463e30"][k % 2])
	obox(g, Vector3(c.x, 0.007, c.y), Vector3(2.6, 0.01, 2.6), Vector3(0, 0.4, 0), "#4a4232")
	_grass_before([c.x - 3.5, c.y - 3.5, c.x + 3.5, c.y + 3.5])
	for v: float in [-1.2, 0.0, 1.2]:
		obox(g, Vector3(sh.x + 3.4, 0.06, sh.y + v), Vector3(0.5, 0.12, 0.7), Vector3(0, r2.randf_range(-0.1, 0.1), 0), "#8a857a")
		obox(g, Vector3(sh.x + 3.38, 0.125, sh.y + v), Vector3(0.3, 0.01, 0.45), Vector3.ZERO, "#6a665c")
	for v: float in [-2.3, 2.3]:
		var bz := c.y + v
		var bx := c.x + 1.6
		box([bx - 0.25, bz - 0.8, bx + 0.25, bz + 0.8], 0.5, "stone")
		obox(g, Vector3(bx, 0.42, bz), Vector3(0.48, 0.1, 1.6), Vector3(0, r2.randf_range(-0.05, 0.05), 0), "#7a766c")
		for s: float in [-0.6, 0.6]:
			obox(g, Vector3(bx, 0.19, bz + s), Vector3(0.36, 0.38, 0.22), Vector3.ZERO, "#6a665c")
	var fb := Vector2(c.x + 1.0, c.y)
	circle(fb.x, fb.y, 0.5, 0.35, "stone")
	for k in 8:
		var a := TAU * k / 8.0
		obox(g, Vector3(fb.x + cos(a) * 0.45, 0.12, fb.y + sin(a) * 0.45), Vector3(0.22, 0.22, 0.2), Vector3(0, a, r2.randf_range(-0.2, 0.2)), "#6e6a62")
	round_piece("ash", g, fb.x, fb.y, 0.36, 0.04, "#3a3836")
	for k in 4:
		obox(g, Vector3(fb.x + r2.randf_range(-0.15, 0.15), 0.07, fb.y + r2.randf_range(-0.15, 0.15)), Vector3(0.5, 0.05, 0.05),
			Vector3(0, r2.randf() * TAU, 0.1), "#1e1a16")
	for k in 9:
		var a := -PI / 2.0 + TAU * k / 9.0 + 0.35
		var p := c + Vector2(cos(a) * 3.6, sin(a) * 3.2)
		if p.x < sh.x + 2.6 or p.distance_to(gap) < 2.2 or p.distance_to(MapLayout._v2(path[path.size() - 1])) < 1.2:
			continue
		var hh := r2.randf_range(0.6, 1.25)
		circle(p.x, p.y, 0.22, hh, "stone")
		obox(g, Vector3(p.x, hh / 2.0, p.y), Vector3(0.36, hh, 0.26), Vector3(r2.randf_range(-0.08, 0.08), a, r2.randf_range(-0.1, 0.1)), "#7a766c")
	var c0 := Vector2(r[2] - 1.6, c.y - 2.6)
	var c1 := Vector2(r[2] - 1.6, c.y + 2.6)
	for q: Vector2 in [c0, c1]:
		circle(q.x, q.y, 0.1, 2.2, "prop", { "surface": "wood" })
		obox(g, Vector3(q.x, 1.1, q.y), Vector3(0.12, 2.2, 0.12), Vector3(0, 0, 0.03), "#4a3a2a")
	obox(g, Vector3(c0.x, 2.0, c.y), Vector3(0.015, 0.015, c1.y - c0.y), Vector3(0.0, 0, 0), "#8a7a5a")
	var rags := ["#c8bca0", "#8a2a22", "#4a5a7a", "#d8d0b8", "#6a7a3a", "#a8884a"]
	var rz := c0.y + 0.3
	while rz < c1.y - 0.2:
		var len_ := r2.randf_range(0.25, 0.6)
		obox(g, Vector3(c0.x, 2.0 - len_ / 2.0, rz), Vector3(0.01, len_, r2.randf_range(0.08, 0.16)), Vector3(r2.randf_range(-0.15, 0.15), 0, 0), rags[r2.randi() % rags.size()])
		rz += r2.randf_range(0.22, 0.4)
	var ca := gap + Vector2(1.3, 0.9)
	circle(ca.x, ca.y, 0.45, 0.7, "stone")
	for k in 9:
		var lvl := int(k / 4)
		var a := r2.randf() * TAU
		var dd := (0.32 - 0.1 * lvl) * r2.randf_range(0.5, 1.0)
		obox(g, Vector3(ca.x + cos(a) * dd, 0.1 + lvl * 0.2, ca.y + sin(a) * dd), Vector3(0.28 - 0.04 * lvl, 0.18, 0.22), Vector3(0, r2.randf() * TAU, r2.randf_range(-0.2, 0.2)),
			["#7a766c", "#8a857a", "#6a665c"][k % 3])


func _forest_edge() -> void:
	var l := layout
	for j in l.h:
		for i in l.w:
			if l.tile(i, j) != MapLayout.FOREST:
				continue
			var edge := false
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var c := l.tile(i + d.x, j + d.y)
				if l.is_area(c) and l.areas[c].kind == "outdoor":
					edge = true
			if not edge:
				continue
			var t := l.tile_rect(i, j)
			for k in 2:
				var x := t.position.x + rng.randf_range(0.6, 3.4)
				var z := t.position.y + rng.randf_range(0.6, 3.4)
				var cr := rng.randf_range(1.4, 2.0)
				var h := rng.randf_range(4.0, 6.0)
				var col: String = ["#22351f", "#26391f", "#1f3220"][rng.randi() % 3]
				if _crosses_building(Vector2(x, z), cr + 0.3) or _in_trail(Vector2(x, z), 0.9):
					continue
				circle(x, z, 0.35, h, "tree")
				trees.append([x, z, cr, h])
				round_piece("tree", "forest", x, z, cr, h, col)
				b_style("pine")


func _plan_trails() -> void:
	var l := layout
	var r2 := RandomNumberGenerator.new()
	r2.seed = 211
	var glades: Array = []
	for d: Dictionary in l.data.get("dressing", []):
		if d.kind == "glade":
			glades.append(Rect2(float(d.rect[0]), float(d.rect[1]), float(d.rect[2]) - float(d.rect[0]), float(d.rect[3]) - float(d.rect[1])).grow(6.0))
	var cands: Array = []
	for j in l.h:
		for i in l.w:
			if l.tile(i, j) != MapLayout.FOREST:
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var c := l.tile(i - d.x, j - d.y)
				if not (l.is_area(c) and l.areas[c].kind == "outdoor"):
					continue
				if l.tile(i + d.x, j + d.y) != MapLayout.FOREST:
					continue
				var dv := Vector2(d)
				cands.append([l.tile_rect(i, j).get_center() - dv * l.cell / 2.0, dv, c])
	for k in range(cands.size() - 1, 0, -1):
		var o := r2.randi_range(0, k)
		var tmp: Array = cands[k]
		cands[k] = cands[o]
		cands[o] = tmp
	for cd: Array in cands:
		var dv: Vector2 = cd[1]
		var side := Vector2(-dv.y, dv.x)
		var m: Vector2 = (cd[0] as Vector2) + side * r2.randf_range(-0.8, 0.8)
		if _near_gate(m.x, m.y) or _crosses_building(m + dv * 1.5, 5.0) or glades.any(func(g: Rect2) -> bool: return g.has_point(m)):
			continue
		if trails.any(func(t: Dictionary) -> bool: return (t.mouth as Vector2).distance_to(m) < TRAIL_GAP):
			continue
		var a := m - side * TRAIL_W / 2.0
		var b := m + side * TRAIL_W / 2.0 + dv * TRAIL_DEEP
		var deep_in := true
		for u: float in [0.3, 1.5, TRAIL_DEEP + 1.5]:
			for w: float in [-(TRAIL_W / 2.0 + 1.5), 0.0, TRAIL_W / 2.0 + 1.5]:
				var q := m + dv * u + side * w
				if l.tile(int(floor((q.x - l.origin.x) / l.cell)), int(floor((q.y - l.origin.y) / l.cell))) != MapLayout.FOREST:
					deep_in = false
		if not deep_in:
			continue
		trail_cuts.append([minf(a.x, b.x), minf(a.y, b.y), maxf(a.x, b.x), maxf(a.y, b.y)])
		trails.append({ "mouth": m, "dir": dv, "area": String(cd[2]) })
		var at := m + dv * 2.3
		lairs.append({ "kind": "trail", "at": at, "area": String(cd[2]) })


func _in_trail(p: Vector2, pad: float) -> bool:
	for r: Array in trail_cuts:
		if p.x > r[0] - pad and p.x < r[2] + pad and p.y > r[1] - pad and p.y < r[3] + pad:
			return true
	return false


func _crosses_building(c: Vector2, r: float) -> bool:
	for key: String in layout.buildings:
		var br: Rect2 = layout.buildings[key].rect
		if c.distance_to(Vector2(clampf(c.x, br.position.x, br.end.x), clampf(c.y, br.position.y, br.end.y))) < r:
			return true
	return false


func _gates() -> void:
	for g: Dictionary in layout.gates:
		var door: bool = g.building != ""
		var half_t := 0.2 if door else 0.9
		var hw: float = g.width / 2.0
		var p: Vector2 = g.at
		var r := [p.x - hw, p.y - half_t, p.x + hw, p.y + half_t] if g.axis == "x" else [p.x - half_t, p.y - hw, p.x + half_t, p.y + hw]
		var h := float(layout.buildings[g.building].wall_h) if door else GATE_H
		var gate := g.duplicate()
		gate.collider = { "type": "box", "min": [r[0], r[1]], "max": [r[2], r[3]], "h": h,
			"kind": "building" if door else "gate", "surface": "wood" }
		gate.rect = r
		if door and String(g.get("lock", "")) == "bar":
			var br: Rect2 = layout.buildings[g.building].rect
			gate.inside = [br.position.x, br.position.y, br.end.x, br.end.y]
		gates.append(gate)
	gates.append_array(_late_gates)


func _near_gate(x: float, z: float) -> bool:
	for g: Dictionary in layout.gates:
		if (g.at as Vector2).distance_to(Vector2(x, z)) < NEAR_GATE + float(g.width) / 2.0:
			return true
	return false


func _spawns(grid: WorldGrid) -> void:
	var l := layout
	var per := {}
	for lr: Dictionary in lairs:
		var at: Vector2 = lr.at
		if _near_gate(at.x, at.y) or not grid.is_clear(at.x, at.y, 0.5):
			continue
		spawns.append([at.x, at.y, String(lr.area), String(lr.kind), int(lr.get("era", 0))])
		per[lr.area] = int(per.get(lr.area, 0)) + 1
	for j in l.h:
		for i in l.w:
			var c := l.tile(i, j)
			if not (l.is_area(c) and l.areas[c].kind == "outdoor") or int(per.get(c, 0)) >= 4:
				continue
			var t := l.tile_rect(i, j)
			var ctr := t.get_center()
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if not l.tile(i + d.x, j + d.y) in BLOCKED:
					continue
				var x := ctr.x + d.x * 1.1
				var z := ctr.y + d.y * 1.1
				if _near_gate(x, z) or not grid.is_clear(x, z, 0.7):
					continue
				spawns.append([x, z, c])
	for key: String in l.buildings:
		var b: Dictionary = l.buildings[key]
		var rect: Rect2 = b.rect
		var mid := rect.get_center()
		for wall: Dictionary in b.walls:
			if wall.kind != "outer":
				continue
			var a := l.to_world(key, MapLayout._v2(wall.from))
			var c := l.to_world(key, MapLayout._v2(wall.to))
			var n := (a - c).length()
			var along := (c - a) / n
			var inward := Vector2(-along.y, along.x)
			if inward.dot(mid - a) < 0.0:
				inward = -inward
			var s := 1.5
			while s < n - 1.0:
				var p := a + along * s + inward * 1.0
				if _in_room(b, key, p) and not _near_gate(p.x, p.y) and grid.is_clear(p.x, p.y, 0.5):
					spawns.append([p.x, p.y, key])
				s += 3.0


func _in_room(b: Dictionary, key: String, p: Vector2) -> bool:
	for rm: Array in b.rooms:
		var lo := layout.to_world(key, Vector2(float(rm[1]), float(rm[2])))
		var hi := layout.to_world(key, Vector2(float(rm[3]), float(rm[4])))
		if p.x > lo.x and p.x < hi.x and p.y > lo.y and p.y < hi.y:
			return true
	return false


func _lamp_spot(want: Vector2, grid: WorldGrid) -> Vector2:
	var first := off_path(want, 1.8)
	for ring in 8:
		for k in (1 if ring == 0 else 8):
			var p := off_path(first + Vector2.from_angle(TAU * k / 8.0) * 0.6 * ring, 1.8)
			if grid.is_clear(p.x, p.y, 0.45):
				return p
	return first


const LAMP_CLEAR := 2.0


func _lights() -> void:
	var l := layout
	var grid := full_grid()
	for key: String in l.areas:
		var a: Dictionary = l.areas[key]
		if a.kind != "outdoor":
			continue
		var p := _lamp_spot(Vector2(float(a.label[0]), float(a.label[1]) + 3.0), grid)
		lights.append(Lamp.light(Vector3(p.x, 2.26, p.y), key, "lantern", 8.0, 18.0))
		pieces = pieces.filter(func(t: Dictionary) -> bool:
			return not (t.kind == "tuft" and t.get("tall", false) and p.distance_to(Vector2(float(t.at[0]), float(t.at[1]))) < LAMP_CLEAR))
		circle(p.x, p.y, 0.12, 2.3, "prop", { "surface": "wood" })
		round_piece("post", key, p.x, p.y, 0.06, 1.98, "#2e2a26")
		Lamp.head(self, key, Vector3(p.x, 2.0, p.y))
	for d: Dictionary in l.data.get("dressing", []):
		if d.kind == "campfire":
			lights.append(Lamp.light(Vector3(float(d.at[0]), 0.46, float(d.at[1])), d.area, "fire", 13.0, 16.0, "ff8a3a", 1.0))
	for key: String in l.buildings:
		var b: Dictionary = l.buildings[key]
		for rm: Array in b.rooms:
			var lo := l.to_world(key, Vector2(float(rm[1]), float(rm[2])))
			var hi := l.to_world(key, Vector2(float(rm[3]), float(rm[4])))
			if (hi.x - lo.x) * (hi.y - lo.y) < 30.0 or not b.get("lit", true):
				continue
			var c := (lo + hi) / 2.0
			lights.append(Lamp.light(Vector3(c.x, float(b.wall_h) - 0.6, c.y), key, "still", 5.0, 12.0, "ffcf9a"))
	lights.append_array(_late_lights)


func _homes(grid: WorldGrid) -> void:
	var l := layout
	for key: String in l.areas:
		var want := MapLayout._v2(l.areas[key].label)
		var best := Vector2.INF
		for j in l.h:
			for i in l.w:
				if l.tile(i, j) != key:
					continue
				var ctr := l.tile_rect(i, j).get_center()
				for off: Vector2 in [Vector2.ZERO, Vector2(1, 1), Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1)]:
					var p := ctr + off
					if grid.is_clear(p.x, p.y, 0.6) and p.distance_to(want) < best.distance_to(want):
						best = p
		homes[key] = best
