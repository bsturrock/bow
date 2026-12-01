class_name MapBuilder
extends RefCounted
## Turns a MapLayout into the world data the game runs on, in the shapes the web export's meta.json
## uses (box, colliders, occluders, roofs, trees, spawns, lights). Gates come separately, each with
## its own collider, so Gates can add and take them away. `pieces` are what the greybox meshes are
## made from. Pure data and no nodes, so tests build it headless.
##
## Rects in pieces and carves are [x0, z0, x1, z1]; occluder and roof rects are [x0, x1, z0, z1] like
## the export's.

const WALL_T := 0.3             # building walls: thin enough that the 1 m nav cells beside them stay walkable
const WATER_H := 0.6            # water and the bog stop walkers; arrows and eyes pass (noRay)
const RAILING_H := 2.2
const GATE_H := 2.6
const NEAR_GATE := 3.0          # no spawns this close to a gate
const FOREST_GROUND := "#1b2a1e"
const BLOCKED := ["#", "~", "=", ","]

var layout: MapLayout
var colliders: Array = []
var occluders := {}
var roofs := {}
var trees: Array = []           # [x, z, canopy r, h]
var spawns: Array = []          # [x, z, area]
var lights: Array = []
var gates: Array = []           # the layout's gate + { collider, rect }
var pieces: Array = []          # { kind, group, rect | at + r, y0, h, color }
var homes := {}                 # area -> Vector2: a clear spot inside it
var carve: Array = []           # rects cut out of the water (the jetty)
var rng := RandomNumberGenerator.new()


static func build(l: MapLayout, seed_ := 7) -> MapBuilder:
	var b := MapBuilder.new()
	b.layout = l
	b.rng.seed = seed_
	for d: Dictionary in l.data.get("dressing", []):
		if d.kind == "jetty":
			b.carve.append(_floats(d.rect))
	b._tiles()
	b._borders()
	b._crown_wall()
	for key: String in l.buildings:
		b._building(key)
	b._dressing()
	b._forest_edge()
	b._gates()
	var grid := b.full_grid()
	b._spawns(grid)
	b._lights()
	b._homes(grid)
	return b


## The world data in the export's shapes (gates not included: Gates adds their colliders).
func world() -> Dictionary:
	var r := layout.bounds()
	return { "box": { "x0": r.position.x, "x1": r.end.x, "z0": r.position.y, "z1": r.end.y },
		"colliders": colliders, "occluders": occluders, "roofs": roofs, "trees": trees, "spawns": spawns,
		"lights": lights }


## Every collider with every gate shut.
func full_grid() -> WorldGrid:
	var all: Array = colliders.duplicate()
	for g: Dictionary in gates:
		all.append(g.collider)
	var grid := WorldGrid.new(all)
	grid.bounds = layout.bounds()
	return grid


static func _floats(a: Array) -> Array:
	return a.map(func(v: Variant) -> float: return float(v))


# ------------------------------------------------------------------ building blocks
func box(r: Array, h: float, kind: String, extra := {}) -> Dictionary:
	var c := { "type": "box", "min": [minf(r[0], r[2]), minf(r[1], r[3])], "max": [maxf(r[0], r[2]), maxf(r[1], r[3])],
		"h": h, "kind": kind }
	c.merge(extra)
	colliders.append(c)
	return c


func circle(x: float, z: float, r: float, h: float, kind: String, extra := {}) -> Dictionary:
	var c := { "type": "circle", "pos": [x, z], "r": r, "h": h, "kind": kind }
	c.merge(extra)
	colliders.append(c)
	return c


func piece(kind: String, group: String, r: Array, h: float, color: String, y0 := 0.0) -> void:
	pieces.append({ "kind": kind, "group": group, "rect": r, "h": h, "color": color, "y0": y0 })


func round_piece(kind: String, group: String, x: float, z: float, r: float, h: float, color: String) -> void:
	pieces.append({ "kind": kind, "group": group, "at": [x, z], "r": r, "h": h, "color": color, "y0": 0.0 })


## A rect less the parts any of `cuts` cover, as up to four rects per cut.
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


## Spots of a patterned dressing item (rows of graves, orchard trees): a step grid over its rect,
## x and z ends excluded, minus the skipped spots. tools/map_sketch expands it the same way.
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


# ------------------------------------------------------------------ tiles: forest, water, ground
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
					box(r, 6.0, "tree", { "noRay": true })
					piece("ground", "forest", r, 0.0, FOREST_GROUND)
				MapLayout.LAKE, MapLayout.WATER, MapLayout.BOG:
					var kind := "bog" if c == MapLayout.BOG else ("lake" if c == MapLayout.LAKE else "river")
					for rc: Array in cut(r, carve):
						box(rc, WATER_H, "water", { "noRay": true, "noPhysics": true, "surface": kind })
					piece("water", kind, r, 0.0, "")
				_:
					if l.is_area(c) and l.areas[c].kind == "outdoor":
						piece("ground", c, r, 0.0, String(l.areas[c].color))
			i = k


# ------------------------------------------------------------------ borders between areas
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
				var e := t.end.x if vertical else t.end.y        # the edge's x (vertical) or z
				var s0 := t.position.y if vertical else t.position.x
				var s1 := s0 + l.cell
				_border_seg(kind, vertical, e, s0, s1, a, b, gate_cuts)


## One 4 m border segment, along x (vertical: at x = e, z s0..s1) or z.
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
				piece("barricade", "S", r, 1.2, "#8a5a2e")
		"hedge":
			for r: Array in cut(band.call(-0.6, 0.6), gate_cuts):
				box(r, 1.4, "tree", { "surface": "wood" })
				piece("hedge", "O", r, 1.4, "#3e5a2c")
		"terrace":
			var r: Array = band.call(-0.2, 0.2)
			box(r, 1.4, "stone")
			piece("wall", "V", r, 1.4, "#6e6a62")
		"vaults":
			# mausoleums shoulder to shoulder on the graveyard's side; low enough (1.8 m) to see over
			var inside := -1.0 if a == "G" else 1.0
			var r: Array = band.call(minf(0.0, inside * 2.4), maxf(0.0, inside * 2.4))
			box(r, 1.8, "stone")
			var w := s1 - s0
			for k in 2:  # two tombs a segment, for the look
				var q: Array = r.duplicate()
				if vertical:
					q[1] = s0 + w * k / 2.0 + 0.1
					q[3] = s0 + w * (k + 1) / 2.0 - 0.1
				else:
					q[0] = s0 + w * k / 2.0 + 0.1
					q[2] = s0 + w * (k + 1) / 2.0 - 0.1
				piece("tomb", "G", q, 1.8, "#77738a")
		"reeds":
			piece("reeds", ",", band.call(-0.8, 0.8), 0.9, "#55683c")


func _crown_wall() -> void:
	var cw: Dictionary = layout.data.get("crown_wall", {})
	for s: Array in cw.get("spans", []):
		var r := [float(s[0]), float(cw.z) - 0.9, float(s[1]), float(cw.z) - 0.1]
		box(r, 1.2, "stone")
		piece("wall", "S", r, 1.2, "#6e6c66")


# ------------------------------------------------------------------ buildings you walk through
func _building(key: String) -> void:
	var b: Dictionary = layout.buildings[key]
	var o := Vector2(float(b.at[0]), float(b.at[1]))
	var wh := float(b.wall_h)
	var rect: Rect2 = b.rect
	var foot := [rect.position.x, rect.end.x, rect.position.y, rect.end.y]
	var rooms: Array = []
	for rm: Array in b.rooms:
		var rr := [o.x + float(rm[1]), o.x + float(rm[3]), o.y + float(rm[2]), o.y + float(rm[4])]
		rooms.append(rr)
		piece("floor", key, [rr[0], rr[2], rr[1], rr[3]], 0.0, String(b.color))
	occluders[key] = { "kind": "building", "name": b.name, "h": wh, "areas": [foot], "rooms": rooms }
	roofs[key] = { "kind": "building", "h": wh, "rects": [foot] }
	piece("roof", key, [foot[0], foot[2], foot[1], foot[3]], 0.25, "#3a3c40", wh)
	for wall: Dictionary in b.walls:
		_wall(key, o, wall, wh)
	for c: Array in b.get("columns", []):
		circle(o.x + float(c[0]), o.y + float(c[1]), 0.45, wh, "stone")
		round_piece("column", key, o.x + float(c[0]), o.y + float(c[1]), 0.45, wh, "#8a867c")
	for t: Dictionary in b.get("things", []):
		_thing(key, o, t)
	for m: Array in b.get("millstones", []):
		circle(o.x + float(m[0]), o.y + float(m[1]), 1.4, 0.9, "stone")
		round_piece("millstone", key, o.x + float(m[0]), o.y + float(m[1]), 1.4, 0.9, "#77736a")
	var bridges: Array = []
	for br: Dictionary in b.get("bridges", []):
		var r: Array = br.rect
		bridges.append([o.x + float(r[0]), o.y + float(r[1]), o.x + float(r[2]), o.y + float(r[3])])
		piece("deck", key, bridges[-1], 0.12, "#6b5536")
	for wr: Array in b.get("water", []):
		var r := [o.x + float(wr[0]), o.y + float(wr[1]), o.x + float(wr[2]), o.y + float(wr[3])]
		for rc: Array in cut(r, bridges):
			box(rc, WATER_H, "water", { "noRay": true, "noPhysics": true, "surface": "river" })
		piece("water", "river", r, 0.0, "")
	for m: Dictionary in b.get("marks", []):
		var p := o + Vector2(float(m.at[0]), float(m.at[1]))
		if m.kind == "altar":
			var r := [p.x - 0.5, p.y - 0.9, p.x + 0.5, p.y + 0.9]
			box(r, 1.0, "stone")
			piece("altar", key, r, 1.0, "#c9c0a8")
		elif m.name == "font":
			circle(p.x, p.y, 0.5, 1.0, "stone")
			round_piece("font", key, p.x, p.y, 0.5, 1.0, "#8a867c")
	if b.has("wheel"):
		var p := o + Vector2(float(b.wheel[0]), float(b.wheel[1]))
		piece("wheel", key, [p.x - 0.6, p.y - 3.6, p.x + 0.6, p.y + 3.6], 7.2, "#4a3826", -3.0)


func _wall(key: String, o: Vector2, wall: Dictionary, wh: float) -> void:
	var kind: String = wall.kind
	if kind == "arcade":
		return  # just the columns
	var a := o + Vector2(float(wall.from[0]), float(wall.from[1]))
	var c := o + Vector2(float(wall.to[0]), float(wall.to[1]))
	var vertical := is_equal_approx(a.x, c.x)
	var base := o.y if vertical else o.x
	var lo := minf(a.y, c.y) if vertical else minf(a.x, c.x)
	var hi := maxf(a.y, c.y) if vertical else maxf(a.x, c.x)
	var t := { "outer": WALL_T, "wall": WALL_T, "screen": 0.25, "rail": 0.1 }[kind] as float
	var h := { "outer": wh, "wall": wh, "screen": 1.3, "rail": 1.0 }[kind] as float
	var color := { "outer": "#8a8478", "wall": "#7a746a", "screen": "#6b4e34", "rail": "#9aa3ad" }[kind] as String
	var gaps: Array = wall.gaps.map(func(g: Array) -> Array: return [base + float(g[0]), base + float(g[1])])
	gaps.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	var cuts := [lo]
	for g: Array in gaps:
		cuts.append(g[0])
		cuts.append(g[1])
	cuts.append(hi)
	var e := a.x if vertical else a.y
	if kind == "outer" or kind == "wall":
		for g: Array in gaps:
			_door_frame(key, vertical, e, g[0], g[1], minf(2.4, wh), kind == "outer")
	for s in range(0, cuts.size(), 2):
		var s0: float = cuts[s]
		var s1: float = cuts[s + 1]
		if s1 - s0 < 0.01:
			continue
		# reach past the wall's own ends so corners close
		if s == 0:
			s0 -= t / 2.0
		if s + 1 == cuts.size() - 1:
			s1 += t / 2.0
		var r := [e - t / 2.0, s0, e + t / 2.0, s1] if vertical else [s0, e - t / 2.0, s1, e + t / 2.0]
		match kind:
			"outer", "wall":
				box(r, h, "building")
			"screen":
				box(r, h, "prop", { "surface": "wood" })
		piece("wall" if kind != "rail" else "rail", key, r, h, color)


## Posts either side of an opening (inside the wall's own length, so the doorway keeps its width) and
## a lintel over it, standing full height when the walls drop; a threshold across an outside door.
## Pieces only: the wall either side already stops walkers. Openings that carry water aren't doors.
func _door_frame(key: String, vertical: bool, e: float, g0: float, g1: float, h: float, outside: bool) -> void:
	var mid := (g0 + g1) / 2.0
	var p := Vector2(e, mid) if vertical else Vector2(mid, e)
	var bd: Dictionary = layout.buildings[key]
	var o := Vector2(float(bd.at[0]), float(bd.at[1]))
	for wr: Array in bd.get("water", []):
		if Rect2(o.x + float(wr[0]), o.y + float(wr[1]), float(wr[2]) - float(wr[0]), float(wr[3]) - float(wr[1])).grow(0.01).has_point(p):
			return
	var t := 0.2
	var post := 0.22
	var along := [[g0 - post, g0], [g1, g1 + post], [g0 - post, g1 + post]]
	for k in 3:
		var s0: float = along[k][0]
		var s1: float = along[k][1]
		var r := [e - t, s0, e + t, s1] if vertical else [s0, e - t, s1, e + t]
		if k < 2:
			piece("doorpost", key, r, h, "#9a7448")
		else:
			piece("doorpost", key, r, 0.22, "#9a7448", h - 0.22)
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


# ------------------------------------------------------------------ outdoor dressing
func _dressing() -> void:
	var n := 0
	for d: Dictionary in layout.data.get("dressing", []):
		var g: String = d.area
		n += 1
		match String(d.kind):
			"campfire":
				circle(float(d.at[0]), float(d.at[1]), 0.6, 0.4, "stone")
				round_piece("campfire", g, float(d.at[0]), float(d.at[1]), 0.6, 0.4, "#ff8a3a")
			"leanto", "boat", "stall":
				var h := { "leanto": 1.0, "boat": 0.8, "stall": 1.0 }[d.kind] as float
				box(_floats(d.rect), h, "prop", { "surface": "wood" })
				piece(d.kind, g, _floats(d.rect), h, "#6a5236")
			"netrack":
				box(_floats(d.rect), 1.8, "prop", { "noRay": true, "surface": "wood" })
				piece("netrack", g, _floats(d.rect), 1.8, "#a7b7bd")
			"ruin":
				_ruin(g, _floats(d.rect), String(d.get("door", "s")))
			"cottage":
				var r := _floats(d.rect)
				box(r, 2.6, "building")
				piece("block", g, r, 2.6, "#8a7458")
				occluders["cot%d" % n] = { "kind": "building", "name": "COTTAGE", "h": 2.6, "areas": [[r[0], r[2], r[1], r[3]]], "rooms": [] }
			"charnel":
				var r := _floats(d.rect)
				box(r, 3.0, "building")
				piece("block", g, r, 3.0, "#6c677c")
				occluders["charnel"] = { "kind": "building", "name": d.name, "h": 3.0, "areas": [[r[0], r[2], r[1], r[3]]], "rooms": [] }
			"shed":
				_shed("shed%d" % n, g, d)
			"gibbet":
				circle(float(d.at[0]) + 2.8, float(d.at[1]), 0.24, 5.6, "tree")
				round_piece("post", g, float(d.at[0]) + 2.8, float(d.at[1]), 0.18, 5.6, "#3a2a1c")
			"well":
				circle(float(d.at[0]), float(d.at[1]), float(d.r), 1.0, "stone")
				round_piece("well", g, float(d.at[0]), float(d.at[1]), float(d.r), 1.0, "#6a675e")
			"graves":
				for p: Vector2 in grid_cells(d):
					var r := [p.x, p.y, p.x + float(d.size[0]), p.y + float(d.size[1])]
					box(r, 0.7, "stone")
					piece("grave", g, r, 0.7, "#8f8a9c")
			"yew":
				var p := Vector2(float(d.at[0]), float(d.at[1]))
				circle(p.x, p.y, 0.5, 4.5, "tree")
				trees.append([p.x, p.y, float(d.r), 4.8])
				round_piece("tree", g, p.x, p.y, float(d.r), 4.8, "#22331f")
			"orchard":
				for p: Vector2 in grid_cells(d):
					circle(p.x, p.y, 0.3, 3.0, "tree")
					trees.append([p.x, p.y, 1.6, 3.4])
					round_piece("tree", g, p.x, p.y, 1.6, 3.4, "#3f6a3a")
			"hive":
				circle(float(d.at[0]), float(d.at[1]), 0.35, 0.8, "prop", { "surface": "wood" })
				round_piece("hive", g, float(d.at[0]), float(d.at[1]), 0.35, 0.8, "#b08a3a")
			"jetty":
				piece("deck", g, _floats(d.rect), 0.3, "#6b5536")
			"deadtree":
				round_piece("deadtree", g, float(d.at[0]), float(d.at[1]), 0.3, 3.0, "#3a3326")
			"drowned_roof":
				var xs: Array = d.poly.map(func(p: Array) -> float: return float(p[0]))
				var zs: Array = d.poly.map(func(p: Array) -> float: return float(p[1]))
				piece("roof_wreck", g, [xs.min(), zs.min(), xs.max(), zs.max()], 1.2, "#4a3e2c")


## Knee-high walls round a rect, a gap in the middle of one side.
func _ruin(g: String, r: Array, door: String) -> void:
	var t := 0.4
	var sides := {
		"n": [r[0], r[1], r[2], r[1] + t], "s": [r[0], r[3] - t, r[2], r[3]],
		"w": [r[0], r[1], r[0] + t, r[3]], "e": [r[2] - t, r[1], r[2], r[3]],
	}
	for k: String in sides:
		var s: Array = sides[k]
		var parts: Array = [s]
		if k == door:
			var horiz := k == "n" or k == "s"
			var mid: float = (s[0] + s[2]) / 2.0 if horiz else (s[1] + s[3]) / 2.0
			parts = cut(s, [[mid - 0.9, s[1] - 1, mid + 0.9, s[3] + 1]] if horiz else [[s[0] - 1, mid - 0.9, s[2] + 1, mid + 0.9]])
		for p: Array in parts:
			box(p, 1.0, "stone")
			piece("wall", g, p, 1.0, "#6e6c66")


## An open-fronted shed: walls on three sides, a roof, and one room to go dark.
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
	piece("roof", id, r, 0.25, "#3a3c40", 2.5)


## Trees along the forest's edge: the eye reads a wood, arrows hit trunks.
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
				circle(x, z, 0.35, h, "tree")
				trees.append([x, z, cr, h])
				round_piece("tree", "forest", x, z, cr, h, "#22351f")


# ------------------------------------------------------------------ gates, spawns, lights
func _gates() -> void:
	for g: Dictionary in layout.gates:
		var door: bool = g.building != ""
		var half_t := 0.2 if door else 0.9
		var hw: float = g.width / 2.0
		var p: Vector2 = g.at
		var r := [p.x - hw, p.y - half_t, p.x + hw, p.y + half_t] if g.axis == "x" else [p.x - half_t, p.y - hw, p.x + half_t, p.y + hw]
		var h := float(layout.buildings[g.building].wall_h) if door else GATE_H
		var gate := g.duplicate()
		# a shut door stops the eye like the wall it's in; a barricade or bramble doesn't
		gate.collider = { "type": "box", "min": [r[0], r[1]], "max": [r[2], r[3]], "h": h,
			"kind": "building" if door else "gate", "surface": "wood" }
		gate.rect = r
		gates.append(gate)


func _near_gate(x: float, z: float) -> bool:
	for g: Dictionary in layout.gates:
		if (g.at as Vector2).distance_to(Vector2(x, z)) < NEAR_GATE + float(g.width) / 2.0:
			return true
	return false


## Outdoors the dead claw up along the edge of the trees, the water and the bog; indoors they come
## out of the walls (web map.js buildSpawns).
func _spawns(grid: WorldGrid) -> void:
	var l := layout
	for j in l.h:
		for i in l.w:
			var c := l.tile(i, j)
			if not (l.is_area(c) and l.areas[c].kind == "outdoor"):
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


func _lights() -> void:
	var l := layout
	for key: String in l.areas:
		var a: Dictionary = l.areas[key]
		if a.kind != "outdoor":
			continue
		lights.append({ "type": "point", "pos": [float(a.label[0]), 2.4, float(a.label[1]) + 3.0], "color": "ffb45a",
			"intensity": 8.0, "distance": 18.0, "decay": 1.3, "area": key })
	for d: Dictionary in l.data.get("dressing", []):
		if d.kind == "campfire":
			lights.append({ "type": "point", "pos": [float(d.at[0]), 0.9, float(d.at[1])], "color": "ff8a3a",
				"intensity": 14.0, "distance": 16.0, "decay": 1.3, "area": d.area })
	for key: String in l.buildings:
		var b: Dictionary = l.buildings[key]
		for rm: Array in b.rooms:
			var lo := l.to_world(key, Vector2(float(rm[1]), float(rm[2])))
			var hi := l.to_world(key, Vector2(float(rm[3]), float(rm[4])))
			if (hi.x - lo.x) * (hi.y - lo.y) < 30.0:
				continue
			var c := (lo + hi) / 2.0
			lights.append({ "type": "point", "pos": [c.x, float(b.wall_h) - 0.6, c.y], "color": "ffcf9a",
				"intensity": 5.0, "distance": 12.0, "decay": 1.3, "area": key })


## A clear spot in each area, as near its label as can be (nav probes, prompts, tests).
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
