class_name WaterDress
extends ChapelDress

const SHINGLE := ["#5d5b53", "#55534c", "#66645b", "#4b4a44", "#6e6b61", "#48463f"]
const WET_SHINGLE := ["#3b3a35", "#34332f", "#41403a"]
const PADS := ["#3a5228", "#45602e", "#32491f", "#4e6a34"]
const BLOOMS := ["#e2d6e4", "#d8a8b8", "#efe8d0"]
const PAD_Y := -0.072
const PEBBLE_STEP := 0.3
const LAIR_CLEAR := 2.0
const STRAND_DEEP := 1.7
const PAD_BEDS := 14
const HOSTEL_FIRE := Vector2(-51.6, -43.3)
const EMBER := "#ff7a2a"
const PILES := [Vector2(-50.6, -48.6), Vector2(-50.5, -50.4), Vector2(-50.8, -52.3), Vector2(-48.9, -48.8), Vector2(-49.1, -50.7),
	Vector2(-48.8, -54.1)]


static func dress(mb_: MapBuilder) -> void:
	var d := WaterDress.new()
	d.mb = mb_
	d.g = "lake"
	d.o = Vector2.ZERO
	d.rng.seed = 131
	var edges := d._lake_edges()
	for e: Array in edges:
		d._shingle(e[0], e[1], e[2])
	d._pads(edges)
	d._old_jetty()
	mb_.in_era(Era.BEFORE, d._squatters_fire.bind(HOSTEL_FIRE))


func _lake_edges() -> Array:
	var l := mb.layout
	var out: Array = []
	for j in l.h:
		for i in l.w:
			if l.tile(i, j) != MapLayout.LAKE:
				continue
			for dv: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nc := l.tile(i + dv.x, j + dv.y)
				if not (l.is_area(nc) and l.areas[nc].kind == "outdoor"):
					continue
				var land := Vector2(dv)
				out.append([l.tile_rect(i, j).get_center() + land * l.cell / 2.0, land, nc])
	return out


func _shingle(mid: Vector2, land: Vector2, ga: String) -> void:
	var side := Vector2(-land.y, land.x)
	var s := -mb.layout.cell / 2.0
	while s < mb.layout.cell / 2.0:
		var at := mid + side * s
		s += PEBBLE_STEP
		if mb._by_shore_works(at) or mb.path_dist(at.x, at.y) < 1.2 or _by_lair(at):
			continue
		for k in 3:
			var reach := pow(rng.randf(), 1.6) * STRAND_DEEP
			var p := at + land * reach + side * rng.randf_range(-0.15, 0.15)
			var big := 1.0 - reach / STRAND_DEEP
			var sz := rng.randf_range(0.1, 0.22) + big * rng.randf_range(0.0, 0.18)
			var wet := reach < 0.35
			var col: String = WET_SHINGLE[rng.randi() % WET_SHINGLE.size()] if wet else SHINGLE[rng.randi() % SHINGLE.size()]
			mb.obox(ga, Vector3(p.x, sz * 0.18, p.y), Vector3(sz, sz * rng.randf_range(0.35, 0.6), sz * rng.randf_range(0.55, 0.9)),
				Vector3(rng.randf_range(-0.25, 0.25), rng.randf() * TAU, rng.randf_range(-0.25, 0.25)), col)
		if rng.randf() < 0.12:
			var p := at + land * rng.randf_range(0.2, 1.0)
			var len_ := rng.randf_range(0.5, 1.1)
			mb.obox(ga, Vector3(p.x, 0.035, p.y), Vector3(len_, 0.07, 0.035), Vector3(0, rng.randf() * TAU, 0), ["#2c3a20", "#3a4a26"][rng.randi() % 2])


func _pads(edges: Array) -> void:
	var picks: Array = []
	for k in PAD_BEDS:
		var e: Array = edges[rng.randi() % edges.size()]
		var land: Vector2 = e[1]
		var at: Vector2 = (e[0] as Vector2) - land * rng.randf_range(1.6, 4.5) + Vector2(-land.y, land.x) * rng.randf_range(-1.8, 1.8)
		if mb._by_shore_works(at) or picks.any(func(p: Vector2) -> bool: return p.distance_to(at) < 3.0):
			continue
		picks.append(at)
		for q in rng.randi_range(5, 11):
			var p := at + Vector2(rng.randf_range(-1.1, 1.1), rng.randf_range(-0.8, 0.8))
			var r := rng.randf_range(0.14, 0.3)
			mb.round_piece("pad", g, p.x, p.y, r, 0.012, PADS[rng.randi() % PADS.size()])
			mb.pieces[-1].y0 = PAD_Y
			mb.obox(g, Vector3(p.x + r * 0.45, PAD_Y + 0.013, p.y), Vector3(r * 0.9, 0.004, 0.035), Vector3(0, rng.randf_range(-0.3, 0.3), 0), "#1f2e18")
			if rng.randf() < 0.22:
				var b: String = BLOOMS[rng.randi() % BLOOMS.size()]
				for petal in 4:
					mb.obox(g, Vector3(p.x - r * 0.3, PAD_Y + 0.05, p.y), Vector3(0.1, 0.05, 0.04), Vector3(0.0, TAU * petal / 8.0, 0.5), b)
				mb.obox(g, Vector3(p.x - r * 0.3, PAD_Y + 0.07, p.y), Vector3(0.04, 0.04, 0.04), Vector3.ZERO, "#d8b040")


func _old_jetty() -> void:
	var deep := float(MapMeshes.BED_DEPTH.lake)
	for p: Vector2 in PILES:
		var up := rng.randf_range(0.15, 0.75)
		var lean := Vector3(rng.randf_range(-0.12, 0.12), 0, rng.randf_range(-0.12, 0.12))
		mb.obox(g, Vector3(p.x, (up - deep) / 2.0, p.y), Vector3(0.22, deep + up, 0.22), lean, "#2e261c")
		mb.obox(g, Vector3(p.x, up + 0.02, p.y), Vector3(0.26, 0.05, 0.26), lean, "#3e3428")
		mb.obox(g, Vector3(p.x, -0.06, p.y), Vector3(0.3, 0.04, 0.3), lean, "#22301c")
	mb.obox(g, Vector3(-49.8, 0.02, -49.6), Vector3(0.18, 0.08, 2.1), Vector3(0.05, 0.12, 0.1), "#3a3026")
	mb.obox(g, Vector3(-49.6, -0.05, -53.0), Vector3(1.6, 0.06, 0.2), Vector3(0, 0.3, 0.08), "#30281e")


func _squatters_fire(c: Vector2) -> void:
	var ga := mb.layout.area_at(c.x, c.y)
	for k in 8:
		var a := TAU * k / 8.0 + rng.randf_range(-0.15, 0.15)
		var p := c + Vector2(cos(a), sin(a)) * 0.5
		mb.obox(ga, Vector3(p.x, 0.07, p.y), Vector3(0.22, 0.14, 0.17), Vector3(rng.randf_range(-0.2, 0.2), -a, rng.randf_range(-0.2, 0.2)),
			["#4a4844", "#3e3c38", "#55524c"][k % 3])
	mb.obox(ga, Vector3(c.x, 0.012, c.y), Vector3(0.9, 0.01, 0.9), Vector3(0, 0.4, 0), "#141210")
	for k in 3:
		mb.obox(ga, Vector3(c.x, 0.07 + k * 0.03, c.y), Vector3(0.75, 0.08, 0.09), Vector3(0, TAU * k / 6.0 + 0.3, 0.1), "#241c16")
	mb.piece("glow", ga, [c.x - 0.2, c.y - 0.16, c.x + 0.2, c.y + 0.16], 0.05, EMBER, 0.05)
	mb.pieces[-1].coals = true
	mb.pieces.append({ "kind": "flame", "group": ga, "at": [c.x + 0.05, c.y], "r": 0.17, "h": 0.46, "y0": 0.1, "color": "#ffb24a", "open": true })
	mb._late_lights.append(Lamp.light(Vector3(c.x, 0.7, c.y), ga, 3.6, 9.0, "ff9a4a", 1.4).merged({ "burn": "fire", "fire": Vector3(c.x, 0.2, c.y) }))
	mb.obox(ga, Vector3(c.x + 0.9, 0.04, c.y + 0.5), Vector3(0.9, 0.05, 0.55), Vector3(0, 0.5, 0), "#5a4a38")
	mb.obox(ga, Vector3(c.x + 0.95, 0.075, c.y + 0.45), Vector3(0.7, 0.03, 0.4), Vector3(0, 0.6, 0), "#6a3a2a")
	mb.model(ga, "bucket", Vector3(c.x - 0.7, 0, c.y + 0.6), Vector3(0, 0.4, 0), Vector3.ONE, "#3a3a36")
	mb.obox(ga, Vector3(c.x - 0.55, 0.02, c.y - 0.6), Vector3(0.24, 0.03, 0.08), Vector3(0, 1.1, 0), "#c8c0a8")
	mb.obox(ga, Vector3(c.x - 0.45, 0.02, c.y - 0.75), Vector3(0.16, 0.03, 0.06), Vector3(0, -0.4, 0), "#c8c0a8")


func _by_lair(p: Vector2) -> bool:
	return mb.lairs.any(func(lr: Dictionary) -> bool: return String(lr.kind) == "strand" and (lr.at as Vector2).distance_to(p) < LAIR_CLEAR)
