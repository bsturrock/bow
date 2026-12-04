class_name ChapelDress
extends RefCounted
## The chapel's insides (user, 2026-12-02): ornate but run down. The north aisle is gone into the nave, so the
## nave runs from the north wall to the south arcade, and at its back, against the north wall where the camera
## looks, the high altar: a stepped dais, a stone altar dressed in red and gold, a carved reredos with saints in
## its niches, and on the altar the Odditron, the alien machine the monks took in and dressed as a relic: a
## dark cradle with three talons, the orb they hold, and a gilded sunburst behind it, a monstrance round a
## thing that isn't a host. To its right the organ, whose crank charges it (Odditron); the channel cut in the
## floor runs from the organ to the altar. In front, a communion rail, half of it broken; down the nave a few
## pews still standing, some tipped over, some in pieces, most gone to scraps (user: the full rows made
## walking hard); a chandelier still hanging and one come down; lanterns on the arcade, banners, a saint on a
## plinth, an eagle lectern, rubble where the south aisle's roof came in. The organ's crank handle is down in the
## Undercroft, across the knees of a dead priest in a cell (UnderDress; user, 2026-12-03).
##
## Static: MapBuilder pieces and colliders. What moves or lights (the cradle, orb, rings, the glowing inlays,
## the organ's pipes, the crank, the candles' flames) OdditronLook builds, from `quest.odditron`.
## Coordinates below are the building's own (x east, z south from its north-west corner).

const WOOD := "#5a4030"
const WOOD_DARK := "#3e2a1c"
const WOOD_PEW := "#634a32"
const GOLD := "#c9a640"
const GOLD_DIM := "#a8843a"
const RED := "#7a1a1e"
const IRON := "#2a2b2f"
const STONE := "#a89e86"
const STONE_PALE := "#bdb39a"
const STONE_STEP := ["#7c776b", "#88826f"]
const WAX := ["#e6dcc2", "#d8cba8", "#efe6cf"]

var mb: MapBuilder
var g: String                   # the building's key (its group)
var o: Vector2                  # its north-west corner, in the world
var rng := RandomNumberGenerator.new()   # its own: the map's rng feeds the trees after the buildings
var candles: Array = []         # [top (world), r]: OdditronLook lights them as it wakes


static func build(mb_: MapBuilder, key: String, o_: Vector2, at: Vector2) -> void:
	var d := ChapelDress.new()
	d.mb = mb_
	d.g = key
	d.o = o_
	d.rng.seed = 11
	d._sanctuary(at)
	d._organ()
	d._rail()
	d._lectern(Vector2(13.0, 5.7))
	d._pews()
	d._chandeliers()
	d._lanterns()
	d._hangings()
	d._saint(Vector2(9.2, 0.95))
	d._rubble()
	d._old_chancel()
	d._votives(Vector2(7.2, 16.9))
	mb_.quest.odditron.candles = d.candles


# ------------------------------------------------------------------ helpers
func W(x: float, y: float, z: float) -> Vector3:
	return Vector3(o.x + x, y, o.y + z)


func R(x0: float, z0: float, x1: float, z1: float) -> Array:
	return [o.x + x0, o.y + z0, o.x + x1, o.y + z1]


func _box(x0: float, z0: float, x1: float, z1: float, h: float, col: String, y0 := 0.0, kind := "furn") -> void:
	mb.piece(kind, g, R(x0, z0, x1, z1), h, col, y0)


func _ob(at: Vector3, size: Vector3, rot: Vector3, col: String, extra := {}) -> void:
	mb.obox(g, W(at.x, at.y, at.z), size, rot, col, extra)


func _round(x: float, z: float, r: float, h: float, col: String, y0 := 0.0, kind := "furn") -> void:
	mb.round_piece(kind, g, o.x + x, o.y + z, r, h, col)
	mb.pieces[-1].y0 = y0


func _flame(x: float, z: float, y: float, r: float) -> void:
	mb.pieces.append({ "kind": "flame", "group": g, "at": [o.x + x, o.y + z], "r": r, "h": r * 2.6, "y0": y, "color": "#ffb24a" })


## A candle at (x, z) standing on y0: OdditronLook lights it (unless `lit`: burning already, the monks' last).
func _candle(x: float, z: float, y0: float, r: float, h: float, lit := false) -> void:
	_round(x, z, r, h, WAX[candles.size() % WAX.size()], y0, "candle")
	if lit:
		_flame(x, z, y0 + h, r * 0.7)
	else:
		candles.append([W(x, y0 + h, z), r])


func _collide(x0: float, z0: float, x1: float, z1: float, h: float, kind := "prop") -> void:
	mb.box(R(x0, z0, x1, z1), h, kind, { "surface": "wood" } if kind == "prop" else {})


## A long thing lying turned (`yaw`, as Basis(UP, yaw) turns +x): boxes along it, a metre or so each, so what
## stops the hunter follows it rather than the square round it (user, 2026-12-04: no invisible barriers).
func _collide_along(c: Vector2, yaw: float, length: float, depth: float, h: float, kind := "prop") -> void:
	var ax3 := Vector3.RIGHT.rotated(Vector3.UP, yaw)
	var ax := Vector2(ax3.x, ax3.z)
	var n := maxi(1, ceili(length / 0.9))
	var seg := length / n
	for k in n:
		var m := c + ax * (-length / 2.0 + seg * (k + 0.5))
		var hx := absf(ax.x) * seg / 2.0 + absf(ax.y) * depth / 2.0
		var hz := absf(ax.y) * seg / 2.0 + absf(ax.x) * depth / 2.0
		_collide(m.x - hx, m.y - hz, m.x + hx, m.y + hz, h, kind)


## Parts [centre, size] in a frame of their own put down at `at` turned by `b`, lifted so the lowest corner
## rests on the floor (a tipped pew, a fallen half).
func _pose(parts: Array, at: Vector3, b: Basis, col: Array, rest := true) -> void:
	var low := INF
	for p: Array in parts:
		var c: Vector3 = p[0]
		var s: Vector3 = p[1]
		for k in 8:
			var corner := c + Vector3(s.x * (0.5 if k & 1 else -0.5), s.y * (0.5 if k & 2 else -0.5), s.z * (0.5 if k & 4 else -0.5))
			low = minf(low, (b * corner).y)
	var lift := (-low + 0.005) if rest else 0.0
	var eu := b.get_euler()
	for i in parts.size():
		var p: Array = parts[i]
		_ob(at + Vector3(0, lift, 0) + b * (p[0] as Vector3), p[1], eu, String(col[i % col.size()]))


# ------------------------------------------------------------------ the high altar
func _sanctuary(at: Vector2) -> void:
	var cx := at.x                  # 17: the nave's middle
	# the dais: two steps, wall to wall of the altar's bay
	_box(13.4, 0.15, 20.6, 3.7, 0.16, STONE_STEP[0], 0.0, "plinth")
	_box(14.0, 0.15, 20.0, 3.05, 0.16, STONE_STEP[1], 0.16, "plinth")
	mb.box(R(13.4, 0.15, 20.6, 3.7), 0.32, "stone")
	# the altar: a pale block on a moulded base, the mensa over it
	_box(cx - 1.6, 0.85, cx + 1.6, 2.5, 0.12, "#968c76", 0.32, "altar")
	_box(cx - 1.5, 0.9, cx + 1.5, 2.4, 1.0, STONE_PALE, 0.32, "altar")
	_box(cx - 1.65, 0.8, cx + 1.65, 2.55, 0.1, "#cfc4a8", 1.32, "altar")
	_box(cx - 1.65, 2.55, cx + 1.65, 2.57, 0.06, GOLD, 1.34)          # gilt along the mensa's edge
	mb.box(R(cx - 1.65, 0.8, cx + 1.65, 2.55), 1.42, "stone")
	# its face: the alien panel set in it, slanted (the cross in it lights: OdditronLook), red frontals either side
	_ob(Vector3(cx, 0.86, 2.43), Vector3(1.0, 0.74, 0.05), Vector3(-0.16, 0, 0), "#14161a")
	_ob(Vector3(cx, 0.86, 2.415), Vector3(1.12, 0.86, 0.03), Vector3(-0.16, 0, 0), GOLD_DIM)   # its gilt frame
	for side: float in [-1.0, 1.0]:
		var fx := cx + side * 1.05
		var drop := 0.55 if side < 0.0 else 0.82     # the right one torn short
		_box(fx - 0.33, 2.41, fx + 0.33, 2.44, 1.32 - drop, RED, drop)
		_box(fx - 0.33, 2.44, fx + 0.33, 2.455, 0.06, GOLD, drop)
		_box(fx - 0.03, 2.44, fx + 0.03, 2.455, 0.34, GOLD, drop + 0.16)
		_box(fx - 0.13, 2.44, fx + 0.13, 2.455, 0.05, GOLD, drop + 0.36)
	# the reredos against the wall behind: three niches, saints in the side ones, gilt lines, pinnacles
	_box(cx - 2.1, 0.15, cx + 2.1, 0.55, 3.4, STONE, 0.32, "altar")
	_box(cx - 2.15, 0.15, cx + 2.15, 0.62, 0.14, "#8e846e", 3.72, "altar")
	for s: float in [-1.0, 1.0]:
		_box(cx + s * 2.1 - 0.15, 0.15, cx + s * 2.1 + 0.15, 0.6, 4.0, "#9a917a", 0.32, "altar")
		_ob(Vector3(cx + s * 2.1, 4.45, 0.375), Vector3(0.24, 0.24, 0.24), Vector3(0.6, 0.785, 0.6), GOLD_DIM)
	mb.box(R(cx - 2.25, 0.15, cx + 2.25, 0.62), 4.0, "stone")
	var niche := "#2a2622"
	_box(cx - 0.75, 0.55, cx + 0.75, 0.57, 1.5, niche, 1.5, "altar")
	_ob(Vector3(cx, 3.0, 0.56), Vector3(1.06, 1.06, 0.02), Vector3(0, 0, 0.785), niche)
	for s: float in [-1.0, 1.0]:
		var nx := cx + s * 1.37
		_box(nx - 0.37, 0.55, nx + 0.37, 0.57, 1.2, niche, 1.7, "altar")
		_ob(Vector3(nx, 2.9, 0.56), Vector3(0.53, 0.53, 0.02), Vector3(0, 0, 0.785), niche)
		# a saint in it, robed, a gilt halo behind his head; the right one's head knocked off, down on the step
		_ob(Vector3(nx, 2.12, 0.72), Vector3(0.34, 0.84, 0.24), Vector3.ZERO, "#cfc6ae")
		_ob(Vector3(nx, 1.74, 0.75), Vector3(0.42, 0.08, 0.3), Vector3.ZERO, "#b8ae96")
		_ob(Vector3(nx, 2.72, 0.6), Vector3(0.3, 0.3, 0.02), Vector3(0, 0, 0.785), GOLD)
		if s < 0.0:
			_ob(Vector3(nx, 2.66, 0.74), Vector3(0.16, 0.19, 0.16), Vector3(0, 0.2, 0), "#d8cfb8")
		else:
			_ob(Vector3(cx + 2.4, 0.4, 2.75), Vector3(0.16, 0.19, 0.16), Vector3(1.3, 0.6, 0.2), "#d8cfb8")
	for y: float in [1.38, 3.5]:
		_box(cx - 2.1, 0.55, cx + 2.1, 0.565, 0.05, GOLD, y, "altar")
	# the monks' dressing for it: a red cloth under it, and a gilt sunburst on a stem behind the orb, rays
	# round a ring, the way a monstrance holds the host
	var orb := Vector3(cx, 2.6, 1.7)
	_ob(Vector3(cx, 1.425, 1.7), Vector3(1.3, 0.01, 1.0), Vector3(0, 0.04, 0), RED)
	_ob(Vector3(cx, 1.95, 0.95), Vector3(0.07, 1.06, 0.07), Vector3.ZERO, GOLD)
	_ob(Vector3(cx, 1.5, 0.95), Vector3(0.34, 0.1, 0.26), Vector3.ZERO, GOLD_DIM)
	var sb := Vector3(cx, orb.y, 0.95)
	for k in 24:
		var a := TAU * k / 24.0
		var l := 0.62 if k % 2 == 0 else 0.38
		var d := Vector3(sin(a), cos(a), 0)
		_ob(sb + d * (0.5 + l / 2.0), Vector3(0.045 if k % 2 == 0 else 0.035, l, 0.02), Vector3(0, 0, -a), GOLD if k % 2 == 0 else GOLD_DIM)
	for k in 16:
		var a := TAU * (k + 0.5) / 16.0
		_ob(sb + Vector3(sin(a), cos(a), 0) * 0.46, Vector3(0.2, 0.06, 0.03), Vector3(0, 0, -a + PI / 2.0), GOLD)
	# candles: six gilt sticks on the mensa, tall iron prickets at the dais's corners, clusters on the steps
	for x: float in [-1.4, -1.05, 1.05, 1.4]:
		_round(cx + x, 1.05, 0.07, 0.03, GOLD, 1.42)
		_round(cx + x, 1.05, 0.025, 0.26, GOLD, 1.45)
		_candle(cx + x, 1.05, 1.71, 0.035, 0.2 + 0.06 * absf(x))
	for s: float in [-1.0, 1.0]:
		var px := cx + s * 3.1
		_round(px, 3.3, 0.16, 0.05, IRON, 0.16)
		_round(px, 3.3, 0.035, 1.45, IRON, 0.16)
		_round(px, 3.3, 0.15, 0.03, IRON, 1.61)
		_candle(px, 3.3, 1.64, 0.06, 0.34)
		mb.circle(o.x + px, o.y + 3.3, 0.18, 1.9, "prop", { "surface": "wood" })
	for c: Array in [[-2.5, 2.8, 0.32, 0.05, 0.22], [-2.3, 2.95, 0.32, 0.04, 0.14], [-2.65, 2.62, 0.32, 0.045, 0.3],
			[2.6, 2.75, 0.32, 0.05, 0.18], [2.4, 2.9, 0.32, 0.04, 0.26], [-3.35, 3.5, 0.16, 0.05, 0.12], [3.3, 3.55, 0.16, 0.045, 0.2],
			[-1.9, 3.85, 0.0, 0.055, 0.24], [-1.7, 4.0, 0.0, 0.04, 0.12], [2.0, 3.95, 0.0, 0.05, 0.3]]:
		_candle(cx + float(c[0]), float(c[1]), float(c[2]), float(c[3]), float(c[4]))
	# a reliquary casket, a chalice and a book on the altar's ends
	_ob(Vector3(cx + 1.25, 1.52, 2.05), Vector3(0.3, 0.18, 0.2), Vector3(0, 0.3, 0), GOLD_DIM)
	_ob(Vector3(cx + 1.25, 1.64, 2.05), Vector3(0.24, 0.06, 0.14), Vector3(0, 0.3, 0), GOLD)
	_round(cx - 1.25, 2.1, 0.06, 0.02, GOLD, 1.42)
	_round(cx - 1.25, 2.1, 0.018, 0.12, GOLD, 1.44)
	_round(cx - 1.25, 2.1, 0.065, 0.08, GOLD, 1.56)
	_ob(Vector3(cx - 0.85, 1.45, 2.15), Vector3(0.36, 0.06, 0.26), Vector3(0, -0.2, 0), "#4a2a1c")
	# the channel cut in the floor from the organ to the dais (its light: OdditronLook)
	var line: Array = [Vector2(22.45, 1.6), Vector2(22.45, 5.4), Vector2(cx, 5.4), Vector2(cx, 3.7)]
	for i in line.size() - 1:
		var a: Vector2 = line[i]
		var b: Vector2 = line[i + 1]
		var r := [minf(a.x, b.x) - 0.08, minf(a.y, b.y) - 0.08, maxf(a.x, b.x) + 0.08, maxf(a.y, b.y) + 0.08]
		_box(r[0], r[1], r[2], r[3], 0.012, "#2a2420", 0.03, "inlay")
	var conduit: Array = line.map(func(p: Vector2) -> Vector3: return W(p.x, 0.045, p.y))
	conduit.append(W(cx, 0.17, 3.38))
	conduit.append(W(cx, 0.33, 2.9))
	conduit.append(W(cx, 0.6, 2.45))
	var dais := R(13.4, 0.15, 20.6, 3.7)
	mb.quest.odditron = {
		"at": Vector2(o.x + cx, o.y + at.y), "rect": dais, "front": Vector2(o.x + cx, o.y + 4.0),
		"cradle": W(cx, 1.42, orb.z), "orb": W(orb.x, orb.y, orb.z), "rest": W(orb.x, 1.98, orb.z),
		"float": W(cx, 3.9, 1.95), "panel": W(cx, 0.86, 2.47), "panel_tilt": -0.16, "conduit": conduit,
		"light": W(cx, 2.4, 2.8), "beam_top": W(cx, 5.1, orb.z),
	}


# ------------------------------------------------------------------ the organ (its pipes and crank: OdditronLook)
func _organ() -> void:
	_box(21.95, 0.15, 25.65, 1.5, 0.12, "#2e1f14")
	_box(22.0, 0.15, 25.6, 1.45, 1.25, WOOD_DARK)
	_box(22.0, 1.45, 25.6, 1.47, 0.06, GOLD, 1.1)
	_box(22.0, 0.15, 25.6, 0.85, 3.3, WOOD_DARK, 1.25)
	_box(21.9, 0.15, 25.7, 0.95, 0.18, "#2e1f14", 4.55)
	_box(21.9, 0.95, 25.7, 0.97, 0.06, GOLD, 4.6)
	for x: float in [22.05, 25.55]:
		_box(x - 0.2, 0.15, x + 0.2, 1.2, 3.6, "#4a3222", 1.25)
		_ob(Vector3(x, 5.0, 0.675), Vector3(0.26, 0.26, 0.26), Vector3(0.6, 0.785, 0.6), GOLD_DIM)
	# the organist's notebook, dropped open on the floor out in front of the organ's west tower (Dialogue
	# journal_organ): well off the crank and the keydesk (user, 2026-12-04: "journal + play/touch + add crank is
	# too much for one object": by the crank, it took E there and the handle couldn't be fitted)
	var nb := Vector3(21.6, 0.02, 4.1)
	_ob(nb, Vector3(0.3, 0.03, 0.22), Vector3(0, 0.5, 0), "#3a2418")
	for s: float in [-1.0, 1.0]:
		_ob(nb + Vector3(0, 0.02, 0) + Basis(Vector3.UP, 0.5) * Vector3(s * 0.07, 0, 0), Vector3(0.13, 0.01, 0.2), Vector3(0, 0.5, -s * 0.06), "#e8dfc6")
	mb._journal("journal_organ", Vector2(o.x + nb.x, o.y + nb.z), R(nb.x - 0.2, nb.z - 0.2, nb.x + 0.2, nb.z + 0.2))
	# the keydesk: two manuals, a music desk, carved panels in the case below
	_box(23.0, 1.45, 25.2, 1.85, 0.1, "#3a281a", 0.72)
	_box(23.05, 1.5, 25.15, 1.82, 0.025, "#d8cfb4", 0.82)
	_box(23.05, 1.45, 25.15, 1.62, 0.12, "#3a281a", 0.86)
	_box(23.05, 1.47, 25.15, 1.6, 0.02, "#d8cfb4", 0.98)
	for k in 14:
		_ob(Vector3(23.15 + 0.15 * k, 0.86, 1.72), Vector3(0.05, 0.025, 0.16), Vector3.ZERO, "#1a1614")
	_ob(Vector3(24.1, 1.42, 1.5), Vector3(1.1, 0.42, 0.03), Vector3(-0.35, 0, 0), "#3a281a")
	_ob(Vector3(24.0, 1.44, 1.52), Vector3(0.5, 0.3, 0.012), Vector3(-0.35, 0.05, 0), "#e8dfc6")   # music left open
	for x: float in [23.1, 24.0, 24.9]:
		_ob(Vector3(x, 0.45, 1.465), Vector3(0.6, 0.5, 0.02), Vector3.ZERO, "#4a3222")
	# the crank's socket, low on the case's front left: an iron boss with the spindle in it
	_ob(Vector3(22.45, 0.62, 1.47), Vector3(0.24, 0.24, 0.04), Vector3(0, 0, 0.785), IRON)
	_ob(Vector3(22.45, 0.62, 1.52), Vector3(0.06, 0.06, 0.1), Vector3.ZERO, "#4a4b50")
	_collide(21.85, 0.15, 25.75, 1.5, 4.7)
	_collide(23.0, 1.5, 25.2, 1.85, 0.85)
	# the bench, pushed well back askew (room to stand and play)
	_ob(Vector3(24.2, 0.43, 3.25), Vector3(1.7, 0.06, 0.36), Vector3(0, 0.12, 0), WOOD)
	for s: float in [-1.0, 1.0]:
		_ob(Vector3(24.2, 0.2, 3.25) + Basis(Vector3.UP, 0.12) * Vector3(s * 0.75, 0, 0), Vector3(0.06, 0.4, 0.32), Vector3(0, 0.12, 0), WOOD_DARK)
	_collide(23.3, 3.0, 25.1, 3.5, 0.46)
	var pipes: Array = []
	var n := 11
	for i in n:
		var x := 22.4 + 2.8 * i / (n - 1)
		var mid := absf(i - (n - 1) / 2.0) / ((n - 1) / 2.0)
		var h := lerpf(1.6, 3.0, mid)                    # short in the middle, rising to the towers
		pipes.append({ "at": W(x, 1.35, 1.0), "h": h, "r": 0.07 if i % 2 == 0 else 0.055 })
	mb.quest.odditron.organ = {
		"rect": R(21.85, 0.15, 25.75, 1.85), "crank_use": R(22.15, 1.45, 22.75, 1.7), "spindle": W(22.45, 0.62, 1.57),
		"pipes": pipes, "light": W(23.8, 2.6, 1.6),
		"keys_use": R(23.1, 1.85, 25.1, 2.9),   # standing at the manuals to play (Odditron.at_keys)
	}
	# the windows the hymn is read from: the north wall's glass west of the rose, door end (west) to the altar
	var c: Dictionary = mb.layout.buildings.C
	var wins: Array = []
	for op: Array in (c.walls[0] as Dictionary).get("windows", []):
		if op.size() > 4 and String(op[4]) == "hymn":
			wins.append(op)
	wins.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	# each: its opening's middle on the glass's plane (just inside the lead), its width and height
	mb.quest.odditron.windows = wins.map(func(op: Array) -> Dictionary: return {
		"at": W(float(op[0]), (float(op[1]) + float(op[3])) / 2.0, 0.012), "w": float(op[2]), "h": float(op[3]) - float(op[1]) })


# ------------------------------------------------------------------ the rail, the lectern
func _rail() -> void:
	var z0 := 4.35
	var z1 := 4.5
	for span: Array in [[12.8, 15.9, true], [18.1, 19.7, true]]:
		var a: float = span[0]
		var b: float = span[1]
		_box(a, z0 - 0.03, b, z1 + 0.03, 0.08, "#4a3424", 0.84)
		_box(a, z0 + 0.02, b, z1 - 0.02, 0.07, "#4a3424", 0.0)
		var x := a + 0.12
		while x < b - 0.05:
			_round(x, (z0 + z1) / 2.0, 0.028, 0.77, "#5a4030", 0.07)
			x += 0.24
		_collide(a, z0, b, z1, 0.92)
	# the rest of the right half broken off and down: its top rail on the floor, balusters strewn
	_ob(Vector3(20.5, 0.06, 4.75), Vector3(1.5, 0.08, 0.19), Vector3(0, 0.35, 0.05), "#4a3424")
	_ob(Vector3(20.9, 0.035, 4.3), Vector3(1.3, 0.07, 0.11), Vector3(0, -0.15, 0), "#4a3424")
	for k in 5:
		_ob(Vector3(19.9 + 0.3 * k + rng.randf_range(-0.1, 0.1), 0.03, 5.0 + rng.randf_range(-0.3, 0.4)), Vector3(0.06, 0.06, 0.7),
			Vector3(0, rng.randf_range(-1.5, 1.5), PI / 2.0), "#5a4030")
	_ob(Vector3(21.15, 0.4, 4.42), Vector3(0.07, 0.8, 0.07), Vector3(0, 0, 0.25), "#5a4030")   # one baluster still up, leaning


func _lectern(p: Vector2) -> void:
	var brass := GOLD_DIM
	_round(p.x, p.y, 0.26, 0.08, "#5a4a2a")
	_round(p.x, p.y, 0.06, 1.0, brass, 0.08)
	_round(p.x, p.y, 0.1, 0.1, brass, 1.05)
	# the eagle, facing the nave, its spread wings the book's rest; the book open on them
	_ob(Vector3(p.x, 1.26, p.y + 0.05), Vector3(0.16, 0.3, 0.3), Vector3(0.5, 0, 0), brass)
	_ob(Vector3(p.x, 1.45, p.y + 0.2), Vector3(0.1, 0.12, 0.14), Vector3(0.2, 0, 0), brass)
	_ob(Vector3(p.x, 1.43, p.y + 0.3), Vector3(0.03, 0.04, 0.08), Vector3(0.5, 0, 0), "#7a5a2a")
	for s: float in [-1.0, 1.0]:
		_ob(Vector3(p.x + s * 0.22, 1.33, p.y - 0.02), Vector3(0.34, 0.03, 0.34), Vector3(-0.35, 0, s * 0.18), brass)
	_ob(Vector3(p.x, 1.4, p.y - 0.04), Vector3(0.6, 0.05, 0.42), Vector3(-0.35, 0, 0), "#4a2a1c")
	for s: float in [-1.0, 1.0]:
		_ob(Vector3(p.x + s * 0.14, 1.43, p.y - 0.05), Vector3(0.27, 0.02, 0.38), Vector3(-0.35, 0, -s * 0.05), "#e8dfc6")
	mb.circle(o.x + p.x, o.y + p.y, 0.3, 1.5, "prop", { "surface": "wood" })


# ------------------------------------------------------------------ pews, what's left of them
## A pew's parts, facing north (its back to the south), `l` long: [centre, size], centred on its seat's middle.
static func _pew_parts(l: float, ends := [true, true]) -> Array:
	var p: Array = [
		[Vector3(0, 0.45, 0), Vector3(l, 0.06, 0.42)],
		[Vector3(0, 0.72, 0.24), Vector3(l, 0.5, 0.05)],
		[Vector3(0, 0.98, 0.24), Vector3(l + 0.04, 0.05, 0.1)],
		[Vector3(0, 0.3, -0.18), Vector3(l, 0.22, 0.03)],
		[Vector3(0, 0.07, -0.45), Vector3(l, 0.06, 0.14)],
	]
	for i in 2:
		if ends[i]:
			var s := -1.0 if i == 0 else 1.0
			p.append([Vector3(s * (l / 2.0 + 0.03), 0.48, 0.02), Vector3(0.06, 0.96, 0.58)])
			p.append([Vector3(s * (l / 2.0 + 0.03), 1.0, 0.2), Vector3(0.08, 0.1, 0.16)])
	return p


func _pews() -> void:
	# (user, 2026-12-04: "a bit cramped by the organ and up front"): the front row back from the rail, the rows
	# a little closer together
	var rows := [8.0, 9.55, 11.1, 12.65, 14.2, 15.75]
	var blocks := [[9.6, 15.4], [18.6, 24.4]]
	# what's become of each: up, tipped (over on its back), broken (half standing, half down), gone (scraps)
	# (no "tipped" now: user, 2026-12-04, a pew on its back "looks walkable but is actually a barrier": gone to
	# scraps instead, nothing to stop him)
	var fate := [["up", "gone", "gone", "up", "broken", "gone"], ["broken", "up", "gone", "gone", "up", "gone"]]
	var woods := [WOOD_PEW, "#5c442e", "#6a5036"]
	for bi in 2:
		var x0: float = blocks[bi][0]
		var x1: float = blocks[bi][1]
		var l := x1 - x0
		for ri in rows.size():
			var z: float = rows[ri]
			var cx := (x0 + x1) / 2.0
			match String(fate[bi][ri]):
				"up":
					var yaw := rng.randf_range(-0.03, 0.03)
					_pose(_pew_parts(l), Vector3(cx, 0, z), Basis(Vector3.UP, yaw), woods, false)
					_collide(x0 - 0.06, z - 0.52, x1 + 0.06, z + 0.32, 0.98)
				"tipped":
					# over backwards: lying on its back, seat up on edge, swung a little off the row
					var yaw := rng.randf_range(-0.2, 0.2)
					var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, PI / 2.0 - 0.08)
					_pose(_pew_parts(l), Vector3(cx, 0, z + 0.1), b, woods)
					_collide_along(Vector2(cx, z + 0.45), yaw, l, 0.8, 0.6)
				"broken":
					# the aisle end still up, the other half down at an angle, splinters
					var keep := l * 0.5
					var side := 1.0 if bi == 0 else -1.0       # the end by the aisle stays
					var kc := cx + side * (l - keep) / 2.0
					_pose(_pew_parts(keep, [side < 0.0, side > 0.0]), Vector3(kc, 0, z), Basis.IDENTITY, woods, false)
					_collide(kc - keep / 2.0 - 0.06, z - 0.52, kc + keep / 2.0 + 0.06, z + 0.32, 0.98)
					var dc := cx - side * keep / 2.0 - side * 0.2
					var b := Basis(Vector3.UP, side * 0.35) * Basis(Vector3.FORWARD, side * 0.32)
					_pose(_pew_parts(keep * 0.85, [side < 0.0, side > 0.0]).slice(0, 3), Vector3(dc, 0, z + 0.25), b, woods)
					for k in 4:
						_ob(Vector3(kc - side * keep / 2.0 + rng.randf_range(-0.4, 0.4), 0.02, z + rng.randf_range(-0.5, 0.6)),
							Vector3(rng.randf_range(0.2, 0.5), 0.03, 0.05), Vector3(0, rng.randf(), 0), "#7a5e40")
				"gone":
					# scraps: planks, an end panel flat, a kneeler; nothing to stop him
					for k in rng.randi_range(2, 4):
						_ob(Vector3(rng.randf_range(x0 + 0.5, x1 - 0.5), 0.02 + 0.002 * k, z + rng.randf_range(-0.3, 0.5)),
							Vector3(rng.randf_range(0.8, 1.9), 0.035, rng.randf_range(0.1, 0.22)), Vector3(0, rng.randf_range(-0.6, 0.6), 0),
							String(woods[k % woods.size()]))
					if rng.randf() < 0.7:
						_ob(Vector3(rng.randf_range(x0 + 0.3, x1 - 0.3), 0.03, z + 0.2), Vector3(0.58, 0.05, 0.96),
							Vector3(0, rng.randf_range(-1, 1), 0), WOOD_DARK)
	# the rest stacked against the west wall, broken up: a heap someone meant for a barricade
	var heap := Vector3(9.0, 0, 16.6)
	for k in 9:
		var l := rng.randf_range(1.0, 2.2)
		_ob(heap + Vector3(rng.randf_range(-0.4, 0.5), 0.08 + 0.13 * (k / 2), rng.randf_range(-0.6, 0.6)), Vector3(l, 0.06, 0.4),
			Vector3(rng.randf_range(-0.25, 0.25), rng.randf_range(-0.6, 0.6) + PI / 2.0, rng.randf_range(-0.2, 0.2)), String(woods[k % 3]))
	_ob(heap + Vector3(0.6, 0.55, 0.2), Vector3(0.06, 0.96, 0.58), Vector3(0.3, 0.2, -0.5), WOOD_DARK)
	_collide(8.2, 15.7, 10.0, 17.6, 1.2)
	# a strip of red carpet down the aisle, worn through in places
	var z := 6.2
	while z < 17.4:
		var l := rng.randf_range(1.2, 3.0)
		var e := minf(z + l, 17.4)
		_box(16.35 + rng.randf_range(-0.04, 0.04), z, 17.65 + rng.randf_range(-0.04, 0.04), e, 0.01, "#4e1a1c", 0.031, "inlay")
		z = e + rng.randf_range(0.25, 0.8)


# ------------------------------------------------------------------ light
## One iron chandelier still hanging over the aisle (half its candles lit: the room's light), one come down
## through the pews, its candles strewn.
func _chandeliers() -> void:
	var c := Vector3(17.0, 3.7, 10.0)
	var r := 0.75
	for k in 12:
		var a := TAU * k / 12.0
		_ob(c + Vector3(cos(a), 0, sin(a)) * r, Vector3(0.05, 0.05, TAU * r / 12.0 + 0.03), Vector3(0, -a, 0), IRON)
	for k in 4:
		var a := TAU * k / 4.0 + 0.4
		var p := c + Vector3(cos(a), 0, sin(a)) * r
		var top := c + Vector3(0, 0.8, 0)
		var y := (top - p).normalized()
		var x := y.cross(Vector3.FORWARD).normalized()
		_ob((p + top) / 2.0, Vector3(0.025, p.distance_to(top), 0.025), Basis(x, y, x.cross(y)).get_euler(), IRON)
	_ob(c + Vector3(0, 0.8 + (5.4 - c.y - 0.8) / 2.0, 0), Vector3(0.03, 5.4 - c.y - 0.8, 0.03), Vector3.ZERO, IRON)
	for k in 8:
		var a := TAU * k / 8.0 + 0.2
		var p := c + Vector3(cos(a), 0, sin(a)) * r
		_round(p.x, p.z, 0.035, 0.18 if k % 3 else 0.1, WAX[k % 3], c.y + 0.03, "candle")
		if k % 2 == 0:
			_flame(p.x, p.z, c.y + 0.03 + (0.18 if k % 3 else 0.1), 0.03)
	# the fallen one: its ring buckled on the floor, candles rolled away
	var f := Vector3(21.4, 0.03, 10.6)
	for k in 12:
		var a := TAU * k / 12.0
		var rr := r * (1.0 + 0.18 * sin(a * 2.0))
		_ob(f + Vector3(cos(a) * rr, 0.02 * (k % 3), sin(a) * rr * 0.8), Vector3(0.05, 0.05, TAU * r / 12.0 + 0.05), Vector3(0.1 * (k % 2), -a, 0), IRON)
	_ob(f + Vector3(-0.2, 0.05, 0.1), Vector3(1.4, 0.03, 0.03), Vector3(0, 0.6, 0), IRON)
	for k in 5:
		_ob(f + Vector3(rng.randf_range(-1.4, 1.4), 0.03, rng.randf_range(-0.9, 0.9)), Vector3(0.07, 0.07, rng.randf_range(0.1, 0.2)),
			Vector3(PI / 2.0, rng.randf_range(0, TAU), 0), WAX[k % 3])


## Iron lanterns on the south arcade's columns, facing into the nave: two still lit.
func _lanterns() -> void:
	var cols := [11.0, 15.5, 20.0, 24.5]
	for i in cols.size():
		var x: float = cols[i]
		var z := 18.0 - 0.45
		var lit := i == 0 or i == 2
		_ob(Vector3(x, 2.55, z - 0.18), Vector3(0.04, 0.04, 0.4), Vector3.ZERO, IRON)
		var lz := z - 0.36
		var tilt := 0.0 if i != 3 else 0.5
		_ob(Vector3(x, 2.25, lz), Vector3(0.2, 0.04, 0.2), Vector3(0, 0, tilt), IRON)
		_ob(Vector3(x, 2.5, lz), Vector3(0.16, 0.05, 0.16), Vector3(0, 0.785, tilt), IRON)
		if lit:
			mb.pieces.append({ "kind": "glow", "group": g, "rect": R(x - 0.07, lz - 0.07, x + 0.07, lz + 0.07), "h": 0.2,
				"color": "#ffb45a", "y0": 2.27 })
			mb._late_lights.append({ "type": "point", "pos": [o.x + x, 2.4, o.y + lz - 0.3], "color": "ffb45a", "intensity": 3.0,
				"distance": 8.0, "decay": 1.3, "area": g })
		else:
			_ob(Vector3(x, 2.37, lz), Vector3(0.13, 0.2, 0.13), Vector3(0, 0, tilt), "#2a2c26")


## Banners: red and gold, one between the north windows, two on the tower's wall; one torn. They hang on
## their walls, so they drop with them.
func _hangings() -> void:
	var north := { "occ": g, "line": [2.0, o.y] }
	_banner(Vector3(12.45, 0, 0.17), 0.0, 2.2, north)   # (between the hymn's second and third windows)
	var west := { "occ": g, "line": [1.0, o.x + 8.0] }
	_banner(Vector3(8.17, 0, 2.6), PI / 2.0, 2.4, west)
	_banner(Vector3(8.17, 0, 6.4), PI / 2.0, 1.5, west)


func _banner(at: Vector3, yaw: float, drop: float, extra: Dictionary) -> void:
	var b := Basis(Vector3.UP, yaw)
	var top := 4.6
	var put := func(u: float, y: float, size: Vector3, roll: float, col: String, out := 0.0) -> void:
		_ob(at + b * Vector3(u, 0, out), Vector3(size.x, size.y, size.z), Vector3(0, yaw, roll), col, extra)
		mb.pieces[-1].at[1] = y
	put.call(0.0, top + 0.04, Vector3(0.86, 0.05, 0.05), 0.0, IRON, 0.03)                     # its rod
	put.call(0.0, top - drop / 2.0, Vector3(0.7, drop, 0.02), 0.0, RED)
	put.call(0.0, top - 0.06, Vector3(0.7, 0.08, 0.02), 0.0, GOLD, 0.012)
	put.call(0.0, top - drop + 0.06, Vector3(0.7, 0.08, 0.02), 0.0, GOLD, 0.012)
	put.call(0.0, top - drop * 0.45, Vector3(0.08, minf(0.9, drop * 0.5), 0.02), 0.0, GOLD, 0.014)
	put.call(0.0, top - drop * 0.38, Vector3(0.42, 0.08, 0.02), 0.0, GOLD, 0.014)
	if drop < 2.0:   # torn: a ragged tail hanging off one side
		put.call(0.22, top - drop - 0.25, Vector3(0.22, 0.5, 0.02), 0.25, RED)


## A saint on a plinth in the nave's north-west corner, a staff in his hand, his halo gilt; cracked and leaning.
func _saint(p: Vector2) -> void:
	_box(p.x - 0.55, p.y - 0.55, p.x + 0.55, p.y + 0.55, 0.9, "#8e8676", 0.0, "plinth")
	_box(p.x - 0.62, p.y - 0.62, p.x + 0.62, p.y + 0.62, 0.1, "#7a7466", 0.9, "plinth")
	mb.box(R(p.x - 0.62, p.y - 0.62, p.x + 0.62, p.y + 0.62), 2.6, "stone")
	var lean := Basis(Vector3.FORWARD, 0.06) * Basis(Vector3.UP, 0.15)
	var base := W(p.x, 1.0, p.y)
	var parts := [[Vector3(0, 0.6, 0), Vector3(0.42, 1.2, 0.3)], [Vector3(0, 1.3, 0.02), Vector3(0.2, 0.24, 0.2)],
		[Vector3(0.24, 0.85, 0.1), Vector3(0.1, 0.5, 0.1)], [Vector3(0.36, 0.95, 0.12), Vector3(0.04, 1.8, 0.04)],
		[Vector3(0, 0.03, 0), Vector3(0.5, 0.06, 0.36)]]
	var cols := ["#cfc6ae", "#d8cfb8", "#cfc6ae", "#6a5038", "#b8ae96"]
	for i in parts.size():
		var pp: Array = parts[i]
		mb.obox(g, base + lean * (pp[0] as Vector3), pp[1], lean.get_euler(), String(cols[i]))
	mb.obox(g, base + lean * Vector3(0, 1.32, -0.12), Vector3(0.36, 0.36, 0.02), (lean * Basis(Vector3.BACK, 0.785)).get_euler(), GOLD)
	for c: Array in [[-0.4, 0.75, 0.04, 0.16], [-0.25, 0.85, 0.05, 0.24], [0.45, 0.8, 0.045, 0.1]]:
		_candle(p.x + float(c[0]), p.y + float(c[1]), 0.0, float(c[2]), float(c[3]))


## Where the south aisle's roof came in: stones, a fallen beam, slates.
func _rubble() -> void:
	var c := Vector3(22.0, 0, 22.8)
	_ob(c + Vector3(0, 0.35, -0.1), Vector3(4.2, 0.26, 0.26), Vector3(0.0, 0.32, 0.16), "#3a2a1c")
	for k in 16:
		var s := rng.randf_range(0.2, 0.5)
		_ob(c + Vector3(rng.randf_range(-1.8, 1.8), s * 0.35, rng.randf_range(-0.8, 0.8)), Vector3(s, s * 0.7, s * 0.8),
			Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(0, TAU), rng.randf_range(-0.3, 0.3)), "#8a8478" if k % 3 else "#77736a")
	for k in 8:
		_ob(c + Vector3(rng.randf_range(-2.2, 2.2), 0.03, rng.randf_range(-1.1, 0.9)), Vector3(0.3, 0.02, 0.22), Vector3(0.1, rng.randf_range(0, TAU), 0.05), "#2e3034")
	_collide_along(Vector2(c.x, c.z - 0.1), 0.32, 4.2, 0.4, 0.6, "stone")   # the beam; the stones are underfoot


## The old chancel behind its screen, stripped when the altar moved: dust sheets, stacked pews, crates.
func _old_chancel() -> void:
	_ob(Vector3(31.0, 0.85, 7.0), Vector3(0.6, 1.7, 0.6), Vector3(0, 0.3, 0.04), "#b8b2a2")
	_ob(Vector3(31.0, 1.72, 7.0), Vector3(0.4, 0.12, 0.4), Vector3(0, 0.6, 0.05), "#aca696")
	_pose(_pew_parts(3.6), Vector3(31.0, 0.0, 15.0), Basis(Vector3.UP, PI / 2.0), ["#5c442e", WOOD_PEW], false)
	_pose(_pew_parts(3.6), Vector3(31.0, 2.07, 15.1), Basis(Vector3.UP, PI / 2.0 + 0.05) * Basis(Vector3.RIGHT, PI), [WOOD_PEW, "#5c442e"], false)
	_collide(30.4, 13.0, 31.7, 17.0, 1.2)
	for c: Array in [[26.6, 16.9, 0.0], [27.3, 17.1, 0.4]]:   # (west of the doorway into the south room)
		_ob(Vector3(float(c[0]), 0.3, float(c[1])), Vector3(0.6, 0.6, 0.6), Vector3(0, float(c[2]), 0), "#6a5034")
	_ob(Vector3(26.8, 0.75, 17.0), Vector3(0.45, 0.3, 0.45), Vector3(0, 0.2, 0), "#5a4030")
	_collide(26.25, 16.55, 27.7, 17.45, 0.9)


## A dead cleric slumped against a north wall at `p` (building coordinates), the organ's crank handle across his
## knees (Odditron: he took it out of the organ and got no further). `robe`, `hood`: his cloth; `collar`: a
## priest's white band ("" none). `handle` false: not on him (Father Aldric hid it before they locked him up).
func _dead_cleric(p: Vector3, robe: String, hood: String, collar := "", handle := true) -> void:
	var bone := "#ece3cc"
	# his habit, slumped: a heap of dark cloth against the wall, a hood fallen back
	_ob(p + Vector3(0, 0.3, 0.1), Vector3(0.55, 0.6, 0.4), Vector3(-0.25, 0.1, 0), robe)
	_ob(p + Vector3(0, 0.12, 0.5), Vector3(0.5, 0.2, 0.6), Vector3(0, 0.1, 0), robe)
	_ob(p + Vector3(0, 0.66, -0.05), Vector3(0.36, 0.2, 0.2), Vector3(-0.4, 0.1, 0), hood)
	if collar != "":
		_ob(p + Vector3(0, 0.6, 0.08), Vector3(0.22, 0.04, 0.16), Vector3(-0.3, 0.1, 0), collar)
	_ob(p + Vector3(0.02, 0.74, 0.05), Vector3(0.2, 0.22, 0.22), Vector3(0.35, 0.3, 0.15), bone)     # skull, nodded forward
	_ob(p + Vector3(0.04, 0.63, 0.14), Vector3(0.14, 0.05, 0.12), Vector3(0.3, 0.3, 0.1), bone)      # jaw
	for s: float in [-1.0, 1.0]:
		_ob(p + Vector3(s * 0.14, 0.1, 0.95), Vector3(0.08, 0.06, 0.45), Vector3(0, s * 0.15, 0), bone)   # shins out of the habit
		_ob(p + Vector3(s * 0.15, 0.05, 1.2), Vector3(0.12, 0.08, 0.2), Vector3(0, s * 0.2, 0), "#2a201a")  # sandals
		_ob(p + Vector3(s * 0.2, 0.3, 0.55), Vector3(0.05, 0.05, 0.3), Vector3(0.3, s * 0.4, 0), bone)    # forearms, on his lap
	_ob(p + Vector3(-0.5, 0.03, 0.4), Vector3(0.2, 0.05, 0.28), Vector3(0, 0.6, 0), "#4a2a1c")          # his prayer book, dropped
	_ob(p + Vector3(-0.42, 0.035, 0.75), Vector3(0.02, 0.01, 0.3), Vector3(0, 0.9, 0), "#5a3a2a")       # a rosary's string
	for k in 3:   # burnt down long ago
		_round(p.x + 0.55 + 0.12 * k, p.z + 0.3 + 0.1 * (k % 2), 0.04, 0.08 + 0.05 * k, WAX[k], 0.0, "candle")
	mb.box(R(p.x - 0.4, p.z - 0.4, p.x + 0.4, p.z + 1.35), 0.7, "prop", { "surface": "wood" })
	if handle:
		mb.quest.odditron.handle = { "at": W(p.x, 0.36, p.z + 0.6), "rect": R(p.x - 0.4, p.z - 0.4, p.x + 0.4, p.z + 1.35) }


## A rack of votive candles by the west doors, a few still burning.
func _votives(p: Vector2) -> void:
	_box(p.x - 0.55, p.y - 0.25, p.x + 0.55, p.y + 0.25, 0.85, IRON)
	_box(p.x - 0.6, p.y - 0.3, p.x + 0.6, p.y + 0.3, 0.03, "#3a3b40", 0.85)
	for k in 10:
		var x := p.x - 0.48 + 0.107 * k
		var z := p.y + (0.1 if k % 2 == 0 else -0.1)
		_candle(x, z, 0.88, 0.03, 0.04 + 0.05 * float((k * 7) % 3), k in [1, 4, 5, 8])
	mb.box(R(p.x - 0.6, p.y - 0.3, p.x + 0.6, p.y + 0.3), 0.9, "prop", { "surface": "wood" })
	mb._late_lights.append({ "type": "point", "pos": [o.x + p.x, 1.4, o.y + p.y], "color": "ffb45a", "intensity": 1.6,
		"distance": 5.0, "decay": 1.3, "area": g })
