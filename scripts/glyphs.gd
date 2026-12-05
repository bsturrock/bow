class_name Glyphs
extends RefCounted
## Glyphs drawn as strokes: the shrine's three symbols (the sun, the water, the earth: carved under the
## bells and lit on its face) and one per buff (the HUD's row, the shrine's cards). Each is a list of
## polylines in a square from -1 to 1, y up. 3D: `strokes` turns one into thin boxes on a face (MapBuilder
## obox pieces, or the shrine's own glowing meshes); 2D: `draw` on a CanvasItem.

const SYMBOLS := ["sun", "water", "earth"]
## The organ's stops and the chapel's three windows (Odditron): the shrine's three and three more of the same make.
const ORGAN := ["sun", "water", "earth", "moon", "flame", "star"]
const NAMES := { "sun": "THE SUN", "water": "THE WATER", "earth": "THE EARTH", "moon": "THE MOON", "flame": "THE FLAME", "star": "THE STAR" }


## The polylines of glyph `id` (Array of PackedVector2Array).
static func lines(id: String) -> Array:
	match id:
		"sun":   # a disc's rim and eight rays
			var out: Array = [_ring(0.36, 14)]
			for k in 8:
				var a := TAU * k / 8.0
				out.append(PackedVector2Array([Vector2.from_angle(a) * 0.58, Vector2.from_angle(a) * 0.9]))
			return out
		"water":   # three waves
			var out: Array = []
			for y: float in [0.5, 0.0, -0.5]:
				var w := PackedVector2Array()
				for i in 9:
					var x := -0.85 + 1.7 * i / 8.0
					w.append(Vector2(x, y + 0.16 * sin(x * PI * 1.25)))
				out.append(w)
			return out
		"moon":   # a crescent: two arcs meeting at the horns
			var outer := PackedVector2Array()
			var inner := PackedVector2Array()
			for i in 11:
				var a := lerpf(PI * 0.3, PI * 1.7, i / 10.0)
				outer.append(Vector2.from_angle(a) * 0.82)
				inner.append(Vector2.from_angle(a) * 0.82 * Vector2(0.55, 1.0) + Vector2(0.1, 0) * (1.0 - absf(sin(a))) - Vector2(0.12, 0))
			return [outer, inner]
		"flame":   # a flame: a pointed drop, a smaller tongue inside it
			var f := PackedVector2Array()
			for i in 13:
				var t := i / 12.0 * TAU
				f.append(Vector2(sin(t) * 0.5 * (1.0 - 0.35 * (1.0 - cos(t)) * 0.5), -cos(t) * 0.85 + 0.1 * (1.0 - cos(t))) * Vector2(1, -1) + Vector2(0, -0.05))
			return [f, PackedVector2Array([Vector2(-0.18, -0.55), Vector2(-0.05, 0.0), Vector2(0.15, -0.3), Vector2(0.0, -0.55)])]
		"star":   # a six-pointed star: two triangles crossed
			return [PackedVector2Array([Vector2(0, 0.88), Vector2(0.76, -0.44), Vector2(-0.76, -0.44), Vector2(0, 0.88)]),
				PackedVector2Array([Vector2(0, -0.88), Vector2(0.76, 0.44), Vector2(-0.76, 0.44), Vector2(0, -0.88)])]
		"earth":   # a triangle on its point, barred across (the old sign for earth)
			return [PackedVector2Array([Vector2(-0.8, 0.62), Vector2(0.8, 0.62), Vector2(0, -0.78), Vector2(-0.8, 0.62)]),
				PackedVector2Array([Vector2(-0.82, 0.08), Vector2(0.82, 0.08)])]
		# the buffs': strange, half like a church's marks
		"flesh":   # a ring, a staff through it, crossed
			return [_ring(0.42, 12), PackedVector2Array([Vector2(0, -0.9), Vector2(0, 0.9)]),
				PackedVector2Array([Vector2(-0.62, 0.22), Vector2(0.62, 0.22)])]
		"stride":   # three chevrons onward
			var out: Array = []
			for x: float in [-0.55, -0.05, 0.45]:
				out.append(PackedVector2Array([Vector2(x - 0.2, 0.6), Vector2(x + 0.25, 0), Vector2(x - 0.2, -0.6)]))
			return out
		"vigil":   # an eye, open
			var top := PackedVector2Array()
			var bottom := PackedVector2Array()
			for i in 9:
				var x := -0.9 + 1.8 * i / 8.0
				var y := 0.5 * (1.0 - x * x / 0.81)
				top.append(Vector2(x, y))
				bottom.append(Vector2(x, -y))
			return [top, bottom, _ring(0.2, 8), PackedVector2Array([Vector2(0, 0.62), Vector2(0, 0.9)])]
		"watch":   # an eye with its lids flung wide, rays fanned out round it
			var top := PackedVector2Array()
			var bottom := PackedVector2Array()
			for i in 7:
				var x := -0.5 + 1.0 * i / 6.0
				var y := 0.32 * (1.0 - x * x / 0.25)
				top.append(Vector2(x, y))
				bottom.append(Vector2(x, -y))
			var out: Array = [top, bottom, _ring(0.12, 6)]
			for k in 7:
				var a := PI * (0.05 + 0.9 * k / 6.0)
				out.append(PackedVector2Array([Vector2.from_angle(a) * 0.5, Vector2.from_angle(a) * 0.9]))
			return out
		"rising":   # up from the ground, an arc over it
			var arc := PackedVector2Array()
			for i in 7:
				arc.append(Vector2.from_angle(PI * (0.15 + 0.7 * i / 6.0)) * 0.78 + Vector2(0, -0.2))
			return [PackedVector2Array([Vector2(-0.7, -0.75), Vector2(0.7, -0.75)]),
				PackedVector2Array([Vector2(0, -0.75), Vector2(0, 0.35)]),
				PackedVector2Array([Vector2(-0.3, 0.05), Vector2(0, 0.35), Vector2(0.3, 0.05)]), arc]
		"gleaning":   # six strokes drawn in to a point
			var out: Array = [_ring(0.14, 6)]
			for k in 6:
				var a := TAU * k / 6.0 + PI / 6.0
				out.append(PackedVector2Array([Vector2.from_angle(a) * 0.88, Vector2.from_angle(a) * 0.42]))
			return out
		"wrath":   # a point, and the world bending away from it in broken rings
			var out: Array = [_ring(0.13, 8)]
			for ring: Array in [[0.48, 3, 0.2], [0.86, 4, 0.75]]:
				for k in int(ring[1]):
					var arc := PackedVector2Array()
					for i in 5:
						arc.append(Vector2.from_angle(float(ring[2]) + TAU * k / float(ring[1]) + (TAU / float(ring[1]) - 0.55) * i / 4.0) * float(ring[0]))
					out.append(arc)
			return out
		"quickened":   # a drop, a pulse through it
			var drop := PackedVector2Array([Vector2(0, 0.9)])
			for i in 9:
				drop.append(Vector2.from_angle(PI * 0.15 - PI * 1.3 * i / 8.0) * 0.48 + Vector2(0, -0.32))
			drop.append(Vector2(0, 0.9))
			return [drop, PackedVector2Array([Vector2(-0.3, -0.3), Vector2(-0.1, -0.3), Vector2(0, -0.05), Vector2(0.1, -0.55), Vector2(0.18, -0.3), Vector2(0.32, -0.3)])]
		"lucy":   # a dish with two eyes on it (the saint's), a ray up from each
			var dish := PackedVector2Array()
			for i in 9:
				dish.append(Vector2.from_angle(PI * (1.1 - 1.2 * i / 8.0)) * 0.85 * Vector2(1, -0.45) + Vector2(0, -0.2))
			return [dish, Transform2D(0, Vector2(0.32, 0.12)) * _ring(0.17, 8), Transform2D(0, Vector2(-0.32, 0.12)) * _ring(0.17, 8),
				PackedVector2Array([Vector2(-0.32, 0.38), Vector2(-0.38, 0.85)]), PackedVector2Array([Vector2(0.32, 0.38), Vector2(0.38, 0.85)])]
		"gambler":   # a die, its five pips
			var die := PackedVector2Array([Vector2(-0.6, -0.6), Vector2(0.6, -0.6), Vector2(0.6, 0.6), Vector2(-0.6, 0.6), Vector2(-0.6, -0.6)])
			var out: Array = [die]
			for c: Vector2 in [Vector2(-0.3, -0.3), Vector2(0.3, -0.3), Vector2(0, 0), Vector2(-0.3, 0.3), Vector2(0.3, 0.3)]:
				out.append(Transform2D(0, c) * _ring(0.08, 6))
			return out
		"tithe":   # a cup, and a drop over it
			return [PackedVector2Array([Vector2(-0.55, 0.45), Vector2(-0.42, 0.0), Vector2(0, -0.2), Vector2(0.42, 0.0), Vector2(0.55, 0.45), Vector2(-0.55, 0.45)]),
				PackedVector2Array([Vector2(0, -0.2), Vector2(0, -0.66)]), PackedVector2Array([Vector2(-0.35, -0.75), Vector2(0.35, -0.75)]),
				PackedVector2Array([Vector2(0, 0.95), Vector2(0.1, 0.72), Vector2(0, 0.62), Vector2(-0.1, 0.72), Vector2(0, 0.95)])]
	return []


static func _ring(r: float, n: int) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in n + 1:
		p.append(Vector2.from_angle(TAU * i / n) * r)
	return p


## Glyph `id` as obox strokes (MapBuilder.obox's shape: { at, size, rot }) on a face: `center` its middle,
## `right` and `up` the face's axes (unit), `normal` out of it, `half` the glyph's half size (m), `width`
## the stroke's (m), `depth` how far it stands out of the face (m: a carving's groove sits just proud).
static func strokes(id: String, center: Vector3, right: Vector3, up: Vector3, normal: Vector3, half: float,
		width: float, depth: float) -> Array:
	var out: Array = []
	for line: PackedVector2Array in lines(id):
		for i in line.size() - 1:
			var a := center + (right * line[i].x + up * line[i].y) * half
			var b := center + (right * line[i + 1].x + up * line[i + 1].y) * half
			var l := a.distance_to(b)
			if l < 1e-4:
				continue
			var x := (b - a) / l
			var y := normal.normalized()
			var z := x.cross(y).normalized()
			out.append({ "at": (a + b) / 2.0 + y * depth / 2.0, "size": Vector3(l + width * 0.9, depth, width),
				"rot": Basis(x, y, z).get_euler() })
	return out


## Draw glyph `id` on `ci` centred at `c`, `half` px to an edge, in `col`, strokes `w` px wide; a soft
## glow under it when `glow` > 0.
static func draw(ci: CanvasItem, id: String, c: Vector2, half: float, col: Color, w := 2.0, glow := 0.0) -> void:
	for line: PackedVector2Array in lines(id):
		var p := PackedVector2Array()
		for v: Vector2 in line:
			p.append(c + Vector2(v.x, -v.y) * half)
		if glow > 0.0:
			ci.draw_polyline(p, Color(col, col.a * 0.16 * glow), w * 4.0, true)
			ci.draw_polyline(p, Color(col, col.a * 0.3 * glow), w * 2.2, true)
		ci.draw_polyline(p, col, w, true)
