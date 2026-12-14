extends SceneTree

const SHELL := ["ground", "tuft", "path", "water", "floor", "floorseam", "glow", "flame", "roof", "wall", "trim", "glass", "post",
	"doorpost", "threshold", "rail", "weed", "pad", "tussock", "mound"]
const POKE := 0.12
const OVERHEAD := 2.0
const TRUNK := 0.35
const TREES := ["tree", "fruit_tree", "deadtree"]
const FLAT := ["ground", "tuft", "path", "water", "floor", "floorseam", "glow", "weed", "pad", "inlay", "threshold", "roof",
	"flame", "mound"]

var b: MapBuilder


func _init() -> void:
	MapBuilder.trace = true
	b = MapBuilder.build(MapLayout.load_file("res://assets/maps/hallowmere.json"))
	var what := OS.get_cmdline_user_args()
	if what.is_empty() or what.has("paths"):
		_paths()
	if what.is_empty() or what.has("float"):
		_float()
	if what.is_empty() or what.has("flush"):
		_flush()
	if what.is_empty() or what.has("poke"):
		_poke()
	quit()


func box(p: Dictionary) -> Array:
	var y0 := float(p.get("y0", 0.0))
	if p.has("rect"):
		var r: Array = p.rect
		return [float(r[0]), float(r[1]), float(r[2]), float(r[3]), y0, y0 + float(p.h)]
	if p.kind == "obox":
		var at := _v3(p.at)
		var s := _v3(p.size)
		var bs := Basis.from_euler(_v3(p.rot)).scaled_local(s)
		var e := Vector3(absf(bs.x.x) + absf(bs.y.x) + absf(bs.z.x), absf(bs.x.y) + absf(bs.y.y) + absf(bs.z.y),
			absf(bs.x.z) + absf(bs.y.z) + absf(bs.z.z)) / 2.0
		return [at.x - e.x, at.z - e.z, at.x + e.x, at.z + e.z, at.y - e.y, at.y + e.y]
	if p.kind == "model":
		var m: Dictionary = MapMeshes.model(String(p.name))
		var bx: AABB = m.box
		var at := _v3(p.at)
		var sc: Variant = p.get("scale", 1.0)
		var k := Vector3.ONE * float(sc) if (sc is float or sc is int) else _v3(sc)
		var rv: Variant = p.get("rot", 0.0)
		var basis := Basis(Vector3.UP, float(rv)) if (rv is float or rv is int) else Basis.from_euler(_v3(rv))
		var xf := Transform3D(basis * Basis.from_scale(k), at)
		var a := xf * bx
		return [a.position.x, a.position.z, a.end.x, a.end.z, a.position.y, a.end.y]
	if p.has("at"):
		var at: Array = [p.at[0], p.at[1]] if p.at is Array else [p.at.x, p.at.z]
		var r := float(p.get("r", 0.2))
		return [float(at[0]) - r, float(at[1]) - r, float(at[0]) + r, float(at[1]) + r, y0, y0 + float(p.get("h", 0.0))]
	return []


static func _yaw(v: Variant) -> float:
	if v is float or v is int:
		return float(v)
	return _v3(v).y


static func _v3(v: Variant) -> Vector3:
	return v if v is Vector3 else Vector3(float(v[0]), float(v[1]), float(v[2]))


func _what(p: Dictionary, bx: Array) -> String:
	var n := String(p.get("name", ""))
	return "%s %s%s at (%.1f, %.1f) y %.2f-%.2f" % [p.group, p.kind, (" " + n) if n != "" else "", (bx[0] + bx[2]) / 2.0,
		(bx[1] + bx[3]) / 2.0, bx[4], bx[5]]


func _paths() -> void:
	var paths := b.pieces.filter(func(p: Dictionary) -> bool: return p.kind == "path")
	print("== PATHS: %d strips" % paths.size())
	var hits := []
	for p: Dictionary in b.pieces:
		if p.kind in FLAT:
			continue
		var bx := box(p)
		if bx.is_empty() or bx[5] < 0.12 or bx[4] > OVERHEAD:
			continue
		var c := Vector2((bx[0] + bx[2]) / 2.0, (bx[1] + bx[3]) / 2.0)
		var rad := TRUNK if p.kind in TREES else minf(bx[2] - bx[0], bx[3] - bx[1]) / 2.0
		for q: Dictionary in paths:
			var a := Vector2(q.a[0], q.a[1])
			var e := Vector2(q.b[0], q.b[1])
			var d := Geometry2D.get_closest_point_to_segment(c, a, e).distance_to(c)
			var into := float(q.w) / 2.0 + rad - d
			if into > 0.25:
				hits.append([into, _what(p, bx) + "  (%.2f m into the %s path, w %.1f)" % [into, q.group, q.w]])
				break
	hits.sort_custom(func(x: Array, y: Array) -> bool: return x[1] < y[1])
	for h: Array in hits:
		print("  ", h[1])
	print("  %d in the paths" % hits.size())


func _float() -> void:
	var boxes: Array = []
	for p: Dictionary in b.pieces:
		if p.kind in ["ground", "tuft", "path", "water", "roof", "flame", "glow", "floorseam", "weed", "pad"]:
			continue
		var bx := box(p)
		if not bx.is_empty():
			boxes.append([bx, p])
	var cells := {}
	for i in boxes.size():
		var bx: Array = boxes[i][0]
		for cx in range(floori(bx[0] / 2.0), floori(bx[2] / 2.0) + 1):
			for cz in range(floori(bx[1] / 2.0), floori(bx[3] / 2.0) + 1):
				var k := Vector2i(cx, cz)
				if not cells.has(k):
					cells[k] = []
				cells[k].append(i)
	var grounded := {}
	var todo: Array = []
	for i in boxes.size():
		if float(boxes[i][0][4]) < 0.06 or boxes[i][1].kind in ["wall", "floor", "block", "deck", "post", "doorpost"]:
			grounded[i] = true
			todo.append(i)
	const G := 0.03
	while not todo.is_empty():
		var i: int = todo.pop_back()
		var bx: Array = boxes[i][0]
		for cx in range(floori(bx[0] / 2.0), floori(bx[2] / 2.0) + 1):
			for cz in range(floori(bx[1] / 2.0), floori(bx[3] / 2.0) + 1):
				for j: int in cells.get(Vector2i(cx, cz), []):
					if grounded.has(j):
						continue
					var o: Array = boxes[j][0]
					if o[0] - G <= bx[2] and o[2] + G >= bx[0] and o[1] - G <= bx[3] and o[3] + G >= bx[1] and o[4] - G <= bx[5] and o[5] + G >= bx[4]:
						grounded[j] = true
						todo.append(j)
	var loose: Array = []
	for i in boxes.size():
		if not grounded.has(i):
			loose.append(i)
	var used := {}
	var n := 0
	for i: int in loose:
		if used.has(i):
			continue
		var group := [i]
		used[i] = true
		var k := 0
		while k < group.size():
			var a2: Array = boxes[group[k]][0]
			for j: int in loose:
				if used.has(j):
					continue
				var o: Array = boxes[j][0]
				if o[0] - 0.6 <= a2[2] and o[2] + 0.6 >= a2[0] and o[1] - 0.6 <= a2[3] and o[3] + 0.6 >= a2[1]:
					used[j] = true
					group.append(j)
			k += 1
		var lo := Vector3(INF, INF, INF)
		var hi := -lo
		var kinds := {}
		for j: int in group:
			var o: Array = boxes[j][0]
			lo = Vector3(minf(lo.x, o[0]), minf(lo.y, o[4]), minf(lo.z, o[1]))
			hi = Vector3(maxf(hi.x, o[2]), maxf(hi.y, o[5]), maxf(hi.z, o[3]))
			var p: Dictionary = boxes[j][1]
			var kk := "%s %s" % [p.group, p.kind] + ((" " + String(p.name)) if p.has("name") else "") + (" " + String(p.get("src", "")) if p.kind == "obox" else "")
			kinds[kk] = int(kinds.get(kk, 0)) + 1
		n += 1
		print("  (%.1f, %.1f) y %.2f-%.2f  %.1fx%.1f  %s" % [(lo.x + hi.x) / 2, (lo.z + hi.z) / 2, lo.y, hi.y, hi.x - lo.x, hi.z - lo.z, kinds])
	print("== FLOATING: %d loose pieces in %d clusters" % [loose.size(), n])


func _flush() -> void:
	var faces := {}
	var add := func(key: String, f: Array) -> void:
		if not faces.has(key):
			faces[key] = []
		faces[key].append(f)
	for p: Dictionary in b.pieces:
		if p.kind in ["ground", "water", "roof", "path", "tuft", "tussock", "weed", "pad", "flame", "glow"]:
			continue
		if p.kind == "obox":
			var r := _v3(p.rot)
			if absf(r.x) > 0.01 or absf(r.z) > 0.01 or absf(fposmod(r.y, PI / 2.0)) > 0.01 and absf(fposmod(r.y, PI / 2.0) - PI / 2.0) > 0.01:
				continue
		elif not p.has("rect"):
			continue
		var bx := box(p)
		var top: float = bx[5]
		if p.kind in ["floor", "floorseam"]:
			top = { "floor": 0.02, "floorseam": 0.03 }[p.kind]
		var tag := [String(p.color), p, bx]
		add.call("y%d" % roundi(top * 500.0), [bx[0], bx[1], bx[2], bx[3]] + tag)
		if bx[5] - bx[4] > 0.01 and not p.kind in ["floor", "floorseam"]:
			add.call("x%d" % roundi(float(bx[2]) * 500.0), [bx[1], bx[4], bx[3], bx[5]] + tag)
			add.call("z%d" % roundi(float(bx[3]) * 500.0), [bx[0], bx[4], bx[2], bx[5]] + tag)
	var n := 0
	var seen := {}
	var out: Array = []
	for key: String in faces:
		var fs: Array = faces[key]
		if fs.size() > 4000:
			print("  (skipping plane %s: %d faces)" % [key, fs.size()])
			continue
		fs.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
		for i in fs.size():
			var f: Array = fs[i]
			for j in range(i + 1, fs.size()):
				var e: Array = fs[j]
				if e[0] >= f[2]:
					break
				if f[4] == e[4] or not Era.meet(int(f[5].get("era", 0)), int(e[5].get("era", 0))):
					continue
				var w := minf(f[2], e[2]) - maxf(f[0], e[0])
				var d := minf(f[3], e[3]) - maxf(f[1], e[1])
				if w > 0.08 and d > 0.08:
					var t := "%s|%s" % [_what(f[5], f[6]), _what(e[5], e[6])]
					if seen.has(t):
						continue
					seen[t] = true
					n += 1
					out.append([w * d, "  %s %s  /  %s  (%.2f x %.2f)" % [key[0], _what(f[5], f[6]), _what(e[5], e[6]), w, d]])
	out.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	for o: Array in out.slice(0, 250):
		print(o[1])
	print("== FLUSH faces: %d" % n)


func _poke() -> void:
	var hits: Array = []
	for key: String in b.layout.buildings:
		var bd: Dictionary = b.layout.buildings[key]
		var r: Rect2 = bd.rect
		var top := float(bd.wall_h)
		for p: Dictionary in b.pieces:
			if p.kind in SHELL or (bd.has("past") and not Era.meet(int(p.get("era", 0)), Era.PRESENT)):
				continue
			var bx := box(p)
			if bx.is_empty() or bx[4] >= top or bx[5] < 0.1:
				continue
			var lo := Vector2(bx[0], bx[1])
			var hi := Vector2(bx[2], bx[3])
			var inside := Rect2(lo, hi - lo).intersection(r)
			if inside.size.x <= POKE or inside.size.y <= POKE:
				continue
			var out := maxf(maxf(r.position.x - lo.x, hi.x - r.end.x), maxf(r.position.y - lo.y, hi.y - r.end.y))
			if out > POKE:
				hits.append("  %s  (%.2f m through the %s wall)" % [_what(p, bx), out, key])
	hits.sort()
	for h: String in hits:
		print(h)
	print("== THROUGH outer walls: %d" % hits.size())
