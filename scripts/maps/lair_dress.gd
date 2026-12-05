class_name LairDress
extends ChapelDress
## Where the dead come from, drawn so the hunter can read it (MapBuilder.lairs; user, 2026-12-05: "strategic zombie
## spawn locations built into the environment").
##
## The trails (MapBuilder._plan_trails): a track trodden out of the trees, brambles either side of its mouth, two
## trees standing over it and the dark going back under them, a snapped branch. The bog's edge: black hollows in
## the mud where something sucked down and came up again, bubbles, a reed bed flattened. The shallows: a wet scar
## up the strand or the bank, weed dragged out of the water with it. The poacher's carcass pit in the camp's east:
## the offal he threw in, limed, and what climbs back out. A ruin's cellar hatch, its door thrown back.
##
## World coordinates (o = 0). Lairs this adds go on MapBuilder.lairs; the trails' and graves' are there already.

const BRAMBLE := ["#2a3620", "#33401f", "#24301c"]
const THORN := "#4a3a2a"
const MUD := ["#1c1a14", "#221e16", "#18160f"]
const MIRE_GAP := 11.0
const STRAND_GAP := 13.0


static func dress(mb_: MapBuilder) -> void:
	var d := LairDress.new()
	d.mb = mb_
	d.g = "forest"
	d.o = Vector2.ZERO
	d.rng.seed = 97
	for t: Dictionary in mb_.trails:
		d._trail(t)
	d._mires()
	d._strands()
	for e: Dictionary in mb_.layout.data.get("dressing", []):
		match String(e.kind):
			"pit":
				d._carcass_pit(e)
			"hatch":
				d._hatch(e)


## A trail's mouth: the track out of the trees, brambles either side, trees standing over it, the dark under them.
func _trail(t: Dictionary) -> void:
	var m: Vector2 = t.mouth
	var dv: Vector2 = t.dir
	var side := Vector2(-dv.y, dv.x)
	var ga := String(t.area)
	var yaw := -atan2(dv.y, dv.x)
	for k in 8:   # the track: trodden earth from the dark out onto the open ground, spreading as it comes
		var p := m + dv * (2.6 - k * 1.0) + side * rng.randf_range(-0.25, 0.25)
		mb.obox(ga if k >= 3 else "forest", Vector3(p.x, 0.008 + 0.002 * (k % 2), p.y), Vector3(1.2, 0.01, 1.2 + maxf(0.0, k - 3) * 0.2),
			Vector3(0, yaw + rng.randf_range(-0.25, 0.25), 0), ["#2a241a", "#30281c", "#262018"][k % 3])
	for sx: float in [-1.0, 1.0]:   # brambles grown out from the trees onto the open ground, flanking it, rags caught on them
		for k in 2:
			var bp := m + side * sx * rng.randf_range(1.5, 2.2) - dv * rng.randf_range(0.3, 1.4)
			mb.obox(ga, Vector3(bp.x, 0.3, bp.y), Vector3(rng.randf_range(0.8, 1.2), rng.randf_range(0.45, 0.7), rng.randf_range(0.7, 1.0)),
				Vector3(rng.randf_range(-0.2, 0.2), rng.randf() * TAU, rng.randf_range(-0.2, 0.2)), BRAMBLE[(k + 1) % BRAMBLE.size()])
			for q in 3:
				mb.obox(ga, Vector3(bp.x, 0.55, bp.y) + Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4)), Vector3(0.025, 0.9, 0.025),
					Vector3(rng.randf_range(-0.8, 0.8), 0, rng.randf_range(-0.8, 0.8)), THORN)
		var rag := m + side * sx * 1.6 - dv * 0.6
		mb.obox(ga, Vector3(rag.x, 0.55, rag.y), Vector3(0.22, 0.3, 0.02), Vector3(0, rng.randf() * TAU, 0.2), ["#8a8274", "#6a5a4a"][int(sx > 0.0)])
	_ob(Vector3((m + dv * 2.4).x, 0.01, (m + dv * 2.4).y), Vector3(2.0, 0.01, 1.6), Vector3(0, yaw, 0), "#141410")   # the dark under the trees
	for sx: float in [-1.0, 1.0]:
		var tp := m + side * sx * (TRAIL_HALF + 0.9) + dv * rng.randf_range(0.6, 1.4)
		var cr := rng.randf_range(1.5, 2.0)
		var h := rng.randf_range(5.0, 6.5)
		mb.trees.append([tp.x, tp.y, cr, h])
		mb.round_piece("tree", "forest", tp.x, tp.y, cr, h, ["#1f3220", "#22351f", "#1c2e1c"][rng.randi() % 3])
		mb.b_style("pine")
		for k in 3:   # brambles at the mouth, arching out over the track's edge
			var bp := m + side * sx * rng.randf_range(1.2, 1.9) + dv * rng.randf_range(-0.6, 0.8)
			_ob(Vector3(bp.x, 0.35, bp.y), Vector3(rng.randf_range(0.6, 1.0), rng.randf_range(0.5, 0.8), rng.randf_range(0.5, 0.8)),
				Vector3(rng.randf_range(-0.2, 0.2), rng.randf() * TAU, rng.randf_range(-0.2, 0.2)), BRAMBLE[k % BRAMBLE.size()])
			for q in 2:   # canes
				_ob(Vector3(bp.x, 0.6, bp.y) + Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3)), Vector3(0.025, 0.9, 0.025),
					Vector3(rng.randf_range(-0.7, 0.7), 0, rng.randf_range(-0.7, 0.7)), THORN)
	var back := m + dv * (TRAIL_DEEP + 1.2)   # one more over the back of it, closing the dark in
	mb.trees.append([back.x, back.y, 2.2, 6.5])
	mb.round_piece("tree", "forest", back.x, back.y, 2.2, 6.5, "#1a2b1a")
	mb.b_style("pine")
	var br := m + dv * rng.randf_range(0.4, 1.6) + side * rng.randf_range(-0.6, 0.6)   # a branch snapped and trodden
	_ob(Vector3(br.x, 0.04, br.y), Vector3(1.1, 0.06, 0.07), Vector3(0, rng.randf() * TAU, 0), "#4a3a2a")
	_ob(Vector3(br.x + 0.2, 0.05, br.y + 0.1), Vector3(0.4, 0.04, 0.04), Vector3(0, rng.randf() * TAU, 0), "#5a4a36")


const TRAIL_HALF := MapBuilder.TRAIL_W / 2.0
const TRAIL_DEEP := MapBuilder.TRAIL_DEEP


## Along the bog's edges where reeds meet open ground: every MIRE_GAP m or so, on the dry side, a black hollow in the
## mud where something comes up: a lair.
func _mires() -> void:
	var l := mb.layout
	var placed: Array = []
	for j in l.h:
		for i in l.w:
			if l.tile(i, j) != MapLayout.BOG:
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nc := l.tile(i + d.x, j + d.y)
				if not (l.is_area(nc) and l.areas[nc].kind == "outdoor") or l.border(MapLayout.BOG, nc) == "fence":
					continue
				var land := Vector2(d)
				var at := l.tile_rect(i, j).get_center() + land * (l.cell / 2.0 + 1.3) + Vector2(-land.y, land.x) * rng.randf_range(-1.2, 1.2)
				if placed.any(func(p: Vector2) -> bool: return p.distance_to(at) < MIRE_GAP) or mb._near_gate(at.x, at.y) or mb.path_dist(at.x, at.y) < 1.2:
					continue
				placed.append(at)
				mb.lairs.append({ "kind": "mire", "at": at, "area": nc })
				_hollow(nc, at)


## A sucking hollow of black mud, bubbles at its middle, reeds pressed flat round it.
func _hollow(ga: String, at: Vector2) -> void:
	for k in 4:
		mb.obox(ga, Vector3(at.x + rng.randf_range(-0.4, 0.4), 0.016 + 0.002 * k, at.y + rng.randf_range(-0.4, 0.4)),
			Vector3(rng.randf_range(0.8, 1.3), 0.012, rng.randf_range(0.6, 1.0)), Vector3(0, rng.randf() * TAU, 0), MUD[k % MUD.size()])
	for k in 5:
		var b := at + Vector2(rng.randf_range(-0.35, 0.35), rng.randf_range(-0.35, 0.35))
		var r := rng.randf_range(0.03, 0.07)
		mb.obox(ga, Vector3(b.x, 0.025 + r * 0.4, b.y), Vector3(r * 2.0, r, r * 2.0), Vector3(0, rng.randf(), 0), "#2a3024")
	for k in 6:   # reeds laid flat, pointing out of it
		var a := TAU * k / 6.0 + rng.randf_range(-0.3, 0.3)
		var p := at + Vector2(cos(a), sin(a)) * rng.randf_range(0.7, 1.1)
		mb.obox(ga, Vector3(p.x, 0.03, p.y), Vector3(rng.randf_range(0.6, 1.0), 0.015, 0.03), Vector3(0, -a, 0), ["#6a7442", "#8a8250", "#a89a62"][k % 3])


## Along the lake's and river's shores (MapBuilder._shore_dress) every STRAND_GAP m or so, up from the water on clear
## ground: a wet scar dragged up out of the shallows, weed trailing from it: a lair.
func _strands() -> void:
	var l := mb.layout
	var placed: Array = []
	for j in l.h:
		for i in l.w:
			var c := l.tile(i, j)
			if c != MapLayout.LAKE and c != MapLayout.WATER:
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nc := l.tile(i + d.x, j + d.y)
				if not (l.is_area(nc) and l.areas[nc].kind == "outdoor"):
					continue
				var land := Vector2(d)
				var edge := l.tile_rect(i, j).get_center() + land * l.cell / 2.0 + Vector2(-land.y, land.x) * rng.randf_range(-1.2, 1.2)
				var at := edge + land * 1.5
				if mb._by_shore_works(at) or placed.any(func(p: Vector2) -> bool: return p.distance_to(at) < STRAND_GAP):
					continue
				if mb._near_gate(at.x, at.y) or mb.path_dist(at.x, at.y) < 1.2:
					continue
				placed.append(at)
				mb.lairs.append({ "kind": "strand", "at": at, "area": nc })
				var yaw := -atan2(land.y, land.x)
				var ga := nc
				mb.obox(ga, Vector3((edge + land * 0.7).x, 0.02, (edge + land * 0.7).y), Vector3(2.2, 0.012, 0.9), Vector3(0, yaw + rng.randf_range(-0.15, 0.15), 0), "#26241c")
				for k in 4:   # weed dragged up with it
					var p := edge + land * rng.randf_range(0.2, 1.6) + Vector2(-land.y, land.x) * rng.randf_range(-0.4, 0.4)
					mb.obox(ga, Vector3(p.x, 0.03, p.y), Vector3(rng.randf_range(0.4, 0.8), 0.012, 0.06), Vector3(0, yaw + rng.randf_range(-0.5, 0.5), 0),
						["#2e4a24", "#3a5a2a", "#4a6a30"][k % 3])


## The carcass pit (`e.rect`): a hole the poacher threw his offal in, limed white at its lip, the spoil heaped round,
## bones; two lairs in it. Feet go round the heaps, not the hole.
func _carcass_pit(e: Dictionary) -> void:
	var r := MapBuilder._floats(e.rect)
	var ga := String(e.area)
	var c := Vector2((r[0] + r[2]) / 2.0, (r[1] + r[3]) / 2.0)
	var w: float = r[2] - r[0]
	var dp: float = r[3] - r[1]
	mb.obox(ga, Vector3(c.x, 0.008, c.y), Vector3(w, 0.01, dp), Vector3.ZERO, "#0c0a08")
	for k in 10:   # lime splashed round the lip
		var a := TAU * k / 10.0 + rng.randf_range(-0.2, 0.2)
		var p := c + Vector2(cos(a) * (w / 2.0 + 0.1), sin(a) * (dp / 2.0 + 0.1))
		mb.obox(ga, Vector3(p.x, 0.014, p.y), Vector3(rng.randf_range(0.3, 0.7), 0.01, rng.randf_range(0.2, 0.4)), Vector3(0, rng.randf() * TAU, 0), "#c8c4b0")
	for k in 7:   # the spoil, heaped on three sides (the south left open: the way he came to tip it)
		var a := PI + 0.3 + k * (PI * 1.4 / 6.0)
		var p := c + Vector2(cos(a) * (w / 2.0 + 0.9), sin(a) * (dp / 2.0 + 0.9))
		mb.obox(ga, Vector3(p.x, 0.22, p.y), Vector3(1.4, 0.45, 1.0), Vector3(0, -a + rng.randf_range(-0.3, 0.3), rng.randf_range(-0.1, 0.1)), ["#4a3c2a", "#3e3224"][k % 2])
		mb.circle(p.x, p.y, 0.55, 0.45, "stone")
	for k in 8:   # bones, a skull or two, in it and about it
		var p := c + Vector2(rng.randf_range(-w / 2.0, w / 2.0), rng.randf_range(-dp / 2.0, dp / 2.0)) * 1.2
		mb.obox(ga, Vector3(p.x, 0.03, p.y), Vector3(rng.randf_range(0.2, 0.45), 0.04, 0.05), Vector3(0, rng.randf() * TAU, rng.randf_range(-0.2, 0.2)), "#d8cfb8")
	for k in 2:
		var p := c + Vector2(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.4, 0.4))
		mb.obox(ga, Vector3(p.x, 0.07, p.y), Vector3(0.16, 0.13, 0.2), Vector3(0, rng.randf() * TAU, 0), "#e3dac4")
	_model("log", Vector3(c.x + w / 2.0 + 0.4, 0, c.y + dp / 2.0 + 0.2), Vector3(0, 0.4, 0), Vector3(1.4, 1.0, 1.0), ga)
	for k in 2:
		mb.lairs.append({ "kind": "pit", "at": c + Vector2(-0.6 + k * 1.2, 0.0), "area": ga })


## A ruin's cellar hatch (`e.at`): the stone kerb, the door flung back, the steps going down into the black.
func _hatch(e: Dictionary) -> void:
	var p := Vector2(float(e.at[0]), float(e.at[1]))
	var ga := String(e.area)
	mb.obox(ga, Vector3(p.x, 0.008, p.y), Vector3(1.3, 0.01, 1.6), Vector3.ZERO, "#0a0908")
	for k in 3:
		mb.obox(ga, Vector3(p.x, 0.012 + k * 0.001, p.y - 0.5 + k * 0.35), Vector3(1.1, 0.008, 0.18), Vector3.ZERO, ["#3a3630", "#2a2824", "#1a1816"][k])
	for sx: float in [-1.0, 1.0]:
		mb.obox(ga, Vector3(p.x + sx * 0.72, 0.08, p.y), Vector3(0.16, 0.16, 1.9), Vector3.ZERO, "#6a665e")
	for sz: float in [-1.0, 1.0]:
		mb.obox(ga, Vector3(p.x, 0.08, p.y + sz * 0.88), Vector3(1.6, 0.16, 0.16), Vector3.ZERO, "#6a665e")
	mb.obox(ga, Vector3(p.x, 0.55, p.y - 1.0), Vector3(1.3, 1.0, 0.07), Vector3(-0.25, 0, 0), "#4a3a28")   # the door, thrown back
	mb.obox(ga, Vector3(p.x, 0.55, p.y - 0.96), Vector3(0.08, 0.9, 0.08), Vector3(-0.25, 0, 0), "#2a2b2f")
	mb.lairs.append({ "kind": "hatch", "at": p, "area": ga })


func _model(name: String, at: Vector3, rot := Vector3.ZERO, scale := Vector3.ONE, ga := "forest") -> void:
	mb.model(ga, name, at, rot, scale)
