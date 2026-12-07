class_name LakeChart
extends RefCounted
## Brother Anselm's chart of the mere (user, 2026-12-07: "a depth map of the lake where the artifact was pulled
## from, three depth integers in order left to right is the combination ... make it look like a real map / chart"):
## spread on the chart table in his study (Study), shown large on screen (Hud).
##
## Drawn, not painted, like an engraved sea chart: laid paper with its folds and stains, a graduated border, the
## mere's shore inked with water-lining inside it, shallows tinted, dotted depth contours with their fathoms, the
## soundings in italic figures all over the water, the wreck's mark where the ship was raised, the village's
## landmarks on the south shore and woods on the north, a compass rose, a scale of furlongs, a title cartouche.
## And Anselm's red ink: three soundings round the wreck circled, bearings drawn from them to it, and "the
## Raising" in his hand. Those three, west to east, are the safe's combination (`plan`).
##
## Everything comes from one seed (`plan`), a new one every game. The chart's own units: x 0..ASPECT, y 0..1 (y
## down the page, north up).

const ASPECT := 1.42
const CENTRE := Vector2(0.71, 0.5)
const RX := 0.5
const RY := 0.33
const DEEP := 44.0              # fathoms at the deepest
const FALL := 1.5               # how the bottom falls away from the shore (depth by distance in, to this power)
const CONTOURS := [2, 5, 10, 20, 30]
const PAPER := Color("#e7d9b9")
const INK := Color("#2b2219")
const SEPIA := Color("#5a4632")
const RED := Color("#9e2418")
const SHALLOW := Color("#a9c4c4")
const MID := Color("#c4d5cf")

static var _serif: SystemFont
static var _italic: SystemFont


static func _fonts() -> void:
	if _serif:
		return
	var names := PackedStringArray(["Georgia", "Palatino Linotype", "Book Antiqua", "Times New Roman", "Liberation Serif", "DejaVu Serif", "serif"])
	_serif = SystemFont.new()
	_serif.font_names = names
	_italic = SystemFont.new()
	_italic.font_names = names
	_italic.font_italic = true


## Everything the chart and the safe need from `seed_`: the shore's wobble, the wreck, the three marks ({ p, d })
## west to east, and `combo`, their depths.
static func plan(seed_: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var waves: Array = []
	for k in range(2, 8):
		waves.append([k, rng.randf_range(0.012, 0.055) / sqrt(k - 1.0), rng.randf() * TAU])
	var bumps: Array = []           # the bottom's own lumps (a few fathoms either way)
	for k in 5:
		bumps.append([Vector2(rng.randf_range(4.0, 11.0), rng.randf_range(4.0, 11.0)), rng.randf() * TAU, rng.randf() * TAU])
	var p := { "seed": seed_, "waves": waves, "bumps": bumps }
	var wa := rng.randf() * TAU
	p.wreck = CENTRE + Vector2(cos(wa) * RX, sin(wa) * RY) * rng.randf_range(0.08, 0.22)
	# three marks round the wreck, west to east, well apart, their depths all different
	for attempt in 200:
		var marks: Array = []
		for i in 3:
			var a := rng.randf() * TAU
			var r := rng.randf_range(0.14, 0.3)
			var at: Vector2 = p.wreck + Vector2(cos(a) * r * 1.25, sin(a) * r * 0.85)
			marks.append({ "p": at, "d": depth(p, at) })
		marks.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a.p as Vector2).x < (b.p as Vector2).x)
		var ok := true
		var seen := {}
		for i in 3:
			var m: Dictionary = marks[i]
			if rho(p, m.p) > 0.85 or int(m.d) < 4 or seen.has(int(m.d)):
				ok = false
			seen[int(m.d)] = true
			if i > 0 and (m.p as Vector2).x - (marks[i - 1].p as Vector2).x < 0.11:
				ok = false
			if (m.p as Vector2).distance_to(p.wreck) < 0.08 or not _clear_of_words(p, m.p):
				ok = false
		if ok:
			p.marks = marks
			p.combo = marks.map(func(m: Dictionary) -> int: return int(m.d))
			return p
	# (never in practice) a fixed fall-back
	p.marks = [{ "p": p.wreck + Vector2(-0.2, 0.05), "d": 0 }, { "p": p.wreck + Vector2(0.0, -0.12), "d": 0 }, { "p": p.wreck + Vector2(0.2, 0.06), "d": 0 }]
	for m: Dictionary in p.marks:
		m.d = depth(p, m.p)
	p.combo = p.marks.map(func(m: Dictionary) -> int: return int(m.d))
	return p


## Whether a mark at `q` keeps clear of the mere's name across the north and of "the Raising" by the wreck.
static func _clear_of_words(p: Dictionary, q: Vector2) -> bool:
	var name := shore_at(p, PI * 1.5, 0.62)
	if absf(q.x - name.x) < 0.4 and absf(q.y - name.y) < 0.075:
		return false
	var note: Vector2 = p.wreck + Vector2(0.053, -0.042)
	return not Rect2(note - Vector2(0.04, 0.06), Vector2(0.21, 0.09)).has_point(q)


## How far the shore stands from the centre the way `a` points (as a share of the plain ellipse's).
static func shore_k(p: Dictionary, a: float) -> float:
	var k := 1.0
	for w: Array in p.waves:
		k += float(w[1]) * sin(float(w[0]) * a + float(w[2]))
	return k


## The shore's point the way `a` points, `k` of the way out (1: on it).
static func shore_at(p: Dictionary, a: float, k := 1.0) -> Vector2:
	var s := shore_k(p, a) * k
	return CENTRE + Vector2(cos(a) * RX * s, sin(a) * RY * s)


## How far out `q` is, centre 0 to shore 1 (past 1: ashore).
static func rho(p: Dictionary, q: Vector2) -> float:
	var d := q - CENTRE
	var a := atan2(d.y / RY, d.x / RX)
	return Vector2(d.x / RX, d.y / RY).length() / shore_k(p, a)


## The depth in whole fathoms at `q` (0 ashore).
static func depth(p: Dictionary, q: Vector2) -> int:
	var r := rho(p, q)
	if r >= 1.0:
		return 0
	var lump := 0.0
	for b: Array in p.bumps:
		var f: Vector2 = b[0]
		lump += sin(q.x * f.x + float(b[1])) * sin(q.y * f.y + float(b[2]))
	var d := DEEP * (1.0 - pow(r, FALL)) + lump * 1.6 * (1.0 - r)
	return maxi(1, roundi(d))


## The depth contour at `fathoms` as a ring of chart points (where the plain fall gives that depth).
static func contour(p: Dictionary, fathoms: float, n := 120) -> PackedVector2Array:
	var k := pow(1.0 - fathoms / DEEP, 1.0 / FALL)
	var out := PackedVector2Array()
	for i in n:
		out.append(shore_at(p, TAU * i / n, k))
	return out


## The chart drawn on `ci` into `rect` (its height sets the scale; it's centred across).
static func draw(ci: CanvasItem, rect: Rect2, p: Dictionary) -> void:
	_fonts()
	var s := minf(rect.size.y, rect.size.x / ASPECT)
	if s < 150.0:   # (no room to draw it: a headless run's screen)
		return
	var o := rect.position + (rect.size - Vector2(ASPECT, 1.0) * s) * 0.5
	var at := func(q: Vector2) -> Vector2: return o + q * s
	var page := Rect2(o, Vector2(ASPECT, 1.0) * s)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(p.seed) * 7 + 3
	# the paper: its colour, darker to the edges, stains, the folds
	ci.draw_rect(page.grow(6), Color(0, 0, 0, 0.55))
	ci.draw_rect(page, PAPER)
	for k in 14:
		ci.draw_rect(page.grow(-k * 3.0), Color(0.35, 0.22, 0.08, 0.035), false, 3.0)
	for k in 9:
		var c := o + Vector2(rng.randf_range(0.0, ASPECT), rng.randf()) * s
		var r := rng.randf_range(0.03, 0.12) * s
		ci.draw_circle(c, r, Color(0.45, 0.3, 0.12, 0.05))
		ci.draw_arc(c, r, 0, TAU, 40, Color(0.4, 0.26, 0.1, 0.08), 1.5)
	for f: Array in [[Vector2(ASPECT * 0.5, 0), Vector2(ASPECT * 0.5, 1)], [Vector2(0, 0.5), Vector2(ASPECT, 0.5)]]:
		ci.draw_line(at.call(f[0]), at.call(f[1]), Color(0.3, 0.2, 0.1, 0.12), 2.0)
		ci.draw_line(at.call(f[0]) + Vector2(1.5, 1.5), at.call(f[1]) + Vector2(1.5, 1.5), Color(1, 1, 0.95, 0.18), 1.0)
	# the land's stipple, and woods along the north shore
	for k in 900:
		var q := Vector2(rng.randf_range(0.05, ASPECT - 0.05), rng.randf_range(0.05, 0.95))
		if rho(p, q) > 1.04:
			ci.draw_circle(at.call(q), 0.7, Color(SEPIA, 0.28))
	for k in 70:
		var a := rng.randf_range(PI * 1.05, PI * 1.95)
		var q := shore_at(p, a, rng.randf_range(1.08, 1.4))
		if q.y < 0.06 or q.x < 0.06 or q.x > ASPECT - 0.06:
			continue
		_tree(ci, at.call(q), s * 0.012)
	# the water: shallows tinted, deep water the paper's own
	var shore := contour(p, 0.0, 180)
	var px := PackedVector2Array()
	for q in shore:
		px.append(at.call(q))
	ci.draw_colored_polygon(px, Color(SHALLOW, 0.75))
	var five := PackedVector2Array()
	for q in contour(p, 5.0, 180):
		five.append(at.call(q))
	ci.draw_colored_polygon(five, Color(MID, 0.85))
	var ten := PackedVector2Array()
	for q in contour(p, 10.0, 180):
		ten.append(at.call(q))
	ci.draw_colored_polygon(ten, Color(PAPER.lightened(0.04), 0.9))
	# water-lining inside the shore, the shore itself
	for k in 5:
		var ring := PackedVector2Array()
		for i in 180:
			ring.append(at.call(shore_at(p, TAU * i / 180.0, 1.0 - 0.016 * (k + 1))))
		ring.append(ring[0])
		ci.draw_polyline(ring, Color(INK, 0.32 - k * 0.055), 1.0, true)
	var line := px.duplicate()
	line.append(px[0])
	ci.draw_polyline(line, INK, 2.4, true)
	# the depth contours, dotted, each with its fathoms
	for lv: int in CONTOURS:
		var ring := contour(p, float(lv), 240)
		for i in ring.size():
			if i % 3 == 0:
				ci.draw_line(at.call(ring[i]), at.call(ring[(i + 1) % ring.size()]), Color(INK, 0.5), 1.0, true)
		var la := 0.35 + lv * 0.11
		_text(ci, _italic, at.call(shore_at(p, la, pow(1.0 - lv / DEEP, 1.0 / FALL))), str(lv), int(s * 0.016), Color(INK, 0.65), true)
	# the title cartouche (north-west, ashore), the compass rose (south-east), the scale (south-west)
	var boxes: Array = []
	boxes.append(_cartouche(ci, Rect2(o + Vector2(0.035, 0.045) * s, Vector2(0.36, 0.215) * s), s))
	var rose := o + Vector2(ASPECT - 0.15, 0.8) * s
	_rose(ci, rose, s * 0.095)
	boxes.append(Rect2(rose - Vector2.ONE * s * 0.12, Vector2.ONE * s * 0.24))
	boxes.append(_scale(ci, o + Vector2(0.06, 0.9) * s, s))
	# the village's things on the south shore, the mere's name across the north of it
	var marks := [[1.25, "The Drowned Lantern", "inn"], [1.62, "Chapel", "church"], [1.95, "the Jetty", "jetty"], [2.45, "Weir Mill", "mill"]]
	for m: Array in marks:
		boxes.append(_landmark(ci, p, at, s, float(m[0]), String(m[1]), String(m[2])))
	var name_at: Vector2 = at.call(shore_at(p, PI * 1.5, 0.62))
	_spaced(ci, name_at, "HALLOWMERE", int(s * 0.034), Color(INK, 0.7))
	boxes.append(Rect2(name_at - Vector2(s * 0.34, s * 0.045), Vector2(s * 0.68, s * 0.07)))
	var w: Vector2 = at.call(p.wreck)
	var ws := s * 0.022
	var note := w + Vector2(ws * 2.4, -ws * 1.9)   # his note by the wreck: keep the figures off it
	boxes.append(Rect2(note - Vector2(s * 0.01, s * 0.035), Vector2(s * 0.13, s * 0.05)))
	# Anselm's red ink: bearings from his marks to the wreck (drawn under the figures)
	for m: Dictionary in p.marks:
		_dashed(ci, at.call(m.p), at.call(p.wreck), Color(RED, 0.55), 1.2, 6.0, 5.0)
	# the soundings: figures all over the water, but not over a mark, the wreck or a label
	var step := 0.042
	var y := CENTRE.y - RY * 1.2
	var row := 0
	while y < CENTRE.y + RY * 1.2:
		var x := CENTRE.x - RX * 1.2 + (step * 0.5 if row % 2 == 1 else 0.0)
		while x < CENTRE.x + RX * 1.2:
			var q := Vector2(x + rng.randf_range(-0.01, 0.01), y + rng.randf_range(-0.008, 0.008))
			x += step
			if rho(p, q) > 0.94 or q.distance_to(p.wreck) < 0.085:
				continue
			var near := false
			for m: Dictionary in p.marks:
				if q.distance_to(m.p) < 0.055:
					near = true
			for b: Rect2 in boxes:
				if b.has_point(at.call(q)):
					near = true
			if near:
				continue
			_text(ci, _italic, at.call(q), str(depth(p, q)), int(s * 0.019), Color(INK, 0.82), true)
		y += step * 0.8
		row += 1
	# the wreck: its mark, a dotted ring, and his note
	ci.draw_line(w - Vector2(ws, 0), w + Vector2(ws, 0), INK, 2.0, true)
	for k in 3:
		var x := (k - 1) * ws * 0.55
		ci.draw_line(w + Vector2(x, -ws * 0.45), w + Vector2(x, ws * 0.45), INK, 1.6, true)
	for k in 24:
		if k % 2 == 0:
			ci.draw_arc(w, ws * 1.9, TAU * k / 24.0, TAU * (k + 1) / 24.0, 3, INK, 1.2, true)
	_text(ci, _italic, w + Vector2(0, ws * 2.9), "Wk", int(s * 0.016), INK, true)
	_text(ci, _italic, note, "the Raising", int(s * 0.024), RED, false)
	# his three circled soundings (the safe's figures), in red over everything
	for m: Dictionary in p.marks:
		var c: Vector2 = at.call(m.p)
		var r := s * 0.026
		ci.draw_arc(c + Vector2(0.5, -1.0), r, 0.2, TAU + 0.5, 40, RED, 1.8, true)
		ci.draw_arc(c + Vector2(-0.8, 0.6), r * 1.06, -0.4, TAU - 0.9, 40, Color(RED, 0.7), 1.2, true)
		_text(ci, _italic, c, str(int(m.d)), int(s * 0.024), RED, true)
	# the graduated border over the lot
	_border(ci, page, s)


static func _text(ci: CanvasItem, f: Font, c: Vector2, t: String, size: int, col: Color, centred: bool) -> void:
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
	var pos := c + (Vector2(-w.x * 0.5, size * 0.35) if centred else Vector2(0, size * 0.35))
	ci.draw_string(f, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


## Letters spaced wide, centred on `c` (the mere's name).
static func _spaced(ci: CanvasItem, c: Vector2, t: String, size: int, col: Color) -> void:
	var gap := size * 0.55
	var total := 0.0
	for ch in t:
		total += _serif.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + gap
	var x := c.x - (total - gap) * 0.5
	for ch in t:
		ci.draw_string(_serif, Vector2(x, c.y + size * 0.35), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
		x += _serif.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + gap


static func _dashed(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, w: float, dash: float, gap: float) -> void:
	var l := a.distance_to(b)
	var d := (b - a) / maxf(l, 0.001)
	var t := 0.0
	while t < l:
		ci.draw_line(a + d * t, a + d * minf(t + dash, l), col, w, true)
		t += dash + gap


## A tree as the engravers drew them: a little round crown on a stroke, shaded to one side.
static func _tree(ci: CanvasItem, c: Vector2, r: float) -> void:
	ci.draw_line(c, c + Vector2(0, r * 1.4), Color(INK, 0.6), 1.0, true)
	ci.draw_arc(c, r, 0, TAU, 14, Color(INK, 0.6), 1.0, true)
	ci.draw_arc(c + Vector2(r * 0.25, r * 0.2), r * 0.6, 0.0, PI * 0.8, 8, Color(INK, 0.45), 1.0, true)


## A landmark on the south shore the way `a` points: its sign ashore and its name under it. Returns the box it
## takes up (no soundings there).
static func _landmark(ci: CanvasItem, p: Dictionary, at: Callable, s: float, a: float, name: String, kind: String) -> Rect2:
	var q: Vector2 = at.call(shore_at(p, a, 1.1))
	var r := s * 0.011
	match kind:
		"church":
			ci.draw_rect(Rect2(q - Vector2(r, r * 0.6), Vector2(r * 2.0, r * 1.6)), INK, false, 1.2)
			ci.draw_line(q + Vector2(0, -r * 0.6), q + Vector2(0, -r * 2.4), INK, 1.4, true)
			ci.draw_line(q + Vector2(-r * 0.6, -r * 1.8), q + Vector2(r * 0.6, -r * 1.8), INK, 1.4, true)
		"mill":
			ci.draw_arc(q, r, 0, TAU, 16, INK, 1.2, true)
			for k in 4:
				var d := Vector2.from_angle(PI * k / 4.0) * r * 1.6
				ci.draw_line(q - d, q + d, INK, 1.0, true)
		"inn":
			ci.draw_rect(Rect2(q - Vector2(r, r * 0.7), Vector2(r * 2.0, r * 1.4)), INK)
		"jetty":   # out from the shore into the water
			ci.draw_line(at.call(shore_at(p, a, 1.0)), at.call(shore_at(p, a, 0.86)), INK, 2.6, true)
			ci.draw_line(at.call(shore_at(p, a, 0.88)) + Vector2(-r * 0.5, 0), at.call(shore_at(p, a, 0.88)) + Vector2(r * 0.5, 0), INK, 2.0, true)
	var size := int(s * 0.019)
	_text(ci, _italic, q + Vector2(0, r * 3.0), name, size, INK, true)
	var w := _italic.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	return Rect2(q - Vector2(maxf(w * 0.5, r * 3.0), r * 3.0), Vector2(maxf(w, r * 6.0), r * 6.0 + size))


## The title in its box: a double rule round it, a flourish under the first line.
static func _cartouche(ci: CanvasItem, r: Rect2, s: float) -> Rect2:
	ci.draw_rect(r, Color(PAPER.lightened(0.05), 0.95))
	ci.draw_rect(r, INK, false, 2.0)
	ci.draw_rect(r.grow(-5), INK, false, 0.8)
	var c := r.position.x + r.size.x * 0.5
	var y := r.position.y + r.size.y * 0.19
	_text(ci, _serif, Vector2(c, y), "A CHART", int(s * 0.03), INK, true)
	ci.draw_line(Vector2(c - s * 0.06, y + s * 0.022), Vector2(c + s * 0.06, y + s * 0.022), INK, 1.0, true)
	_text(ci, _italic, Vector2(c, y + s * 0.05), "of the Mere at", int(s * 0.02), INK, true)
	_text(ci, _serif, Vector2(c, y + s * 0.088), "HALLOWMERE", int(s * 0.028), INK, true)
	_text(ci, _italic, Vector2(c, y + s * 0.125), "with the Soundings in Fathoms", int(s * 0.017), Color(INK, 0.85), true)
	_text(ci, _italic, Vector2(c, y + s * 0.152), "taken from the boat by Br. Anselm", int(s * 0.016), Color(INK, 0.8), true)
	return r


## A compass rose: rings with their ticks, sixteen points, the cardinal four long and half shaded, N at the top.
static func _rose(ci: CanvasItem, c: Vector2, r: float) -> void:
	ci.draw_arc(c, r, 0, TAU, 64, INK, 1.4, true)
	ci.draw_arc(c, r * 0.9, 0, TAU, 64, INK, 0.8, true)
	for k in 64:
		var d := Vector2.from_angle(TAU * k / 64.0)
		ci.draw_line(c + d * r * 0.9, c + d * r * (0.96 if k % 4 else 1.0), INK, 0.8, true)
	for k in 16:
		var a := TAU * k / 16.0 - PI / 2.0
		var long := r * (0.86 if k % 4 == 0 else (0.6 if k % 2 == 0 else 0.42))
		var wide := r * (0.11 if k % 4 == 0 else 0.07)
		var tip := c + Vector2.from_angle(a) * long
		var l := c + Vector2.from_angle(a - PI / 2.0) * wide
		var rr := c + Vector2.from_angle(a + PI / 2.0) * wide
		ci.draw_colored_polygon(PackedVector2Array([c, tip, l]), INK if k % 4 == 0 else Color(INK, 0.55))
		ci.draw_colored_polygon(PackedVector2Array([c, tip, rr]), PAPER.lightened(0.08))
		ci.draw_polyline(PackedVector2Array([l, tip, rr]), INK, 0.9, true)
	ci.draw_circle(c, r * 0.06, INK)
	_text(ci, _serif, c + Vector2(0, -r * 1.16), "N", int(r * 0.3), INK, true)


## The scale: a bar in black and white blocks, furlongs under it. Returns its box.
static func _scale(ci: CanvasItem, o: Vector2, s: float) -> Rect2:
	var seg := s * 0.045
	for k in 5:
		var r := Rect2(o + Vector2(k * seg, 0), Vector2(seg, s * 0.009))
		ci.draw_rect(r, INK if k % 2 == 0 else PAPER)
		ci.draw_rect(r, INK, false, 1.0)
		_text(ci, _italic, o + Vector2(k * seg, -s * 0.012), str(k), int(s * 0.014), INK, true)
	_text(ci, _italic, o + Vector2(5 * seg, -s * 0.012), "5", int(s * 0.014), INK, true)
	_text(ci, _italic, o + Vector2(2.5 * seg, s * 0.03), "Furlongs", int(s * 0.016), INK, true)
	return Rect2(o - Vector2(s * 0.02, s * 0.03), Vector2(seg * 5 + s * 0.04, s * 0.07))


## The frame: a heavy rule outside, a fine one in, and between them the graduations in black and white.
static func _border(ci: CanvasItem, page: Rect2, s: float) -> void:
	var outer := page.grow(-s * 0.012)
	var inner := page.grow(-s * 0.024)
	ci.draw_rect(outer, INK, false, 2.0)
	ci.draw_rect(inner, INK, false, 1.0)
	var band := s * 0.012
	var seg := s * 0.05
	var k := 0
	var x := inner.position.x
	while x < inner.end.x - 1.0:
		var w := minf(seg, inner.end.x - x)
		if k % 2 == 0:
			ci.draw_rect(Rect2(x, outer.position.y, w, band), INK)
			ci.draw_rect(Rect2(x, inner.end.y, w, band), INK)
		x += seg
		k += 1
	k = 0
	var y := inner.position.y
	while y < inner.end.y - 1.0:
		var h := minf(seg, inner.end.y - y)
		if k % 2 == 0:
			ci.draw_rect(Rect2(outer.position.x, y, band, h), INK)
			ci.draw_rect(Rect2(inner.end.x, y, band, h), INK)
		y += seg
		k += 1
