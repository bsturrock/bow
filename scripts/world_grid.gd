class_name WorldGrid
extends RefCounted
## Static colliders on a 4 m grid: circle-vs-world resolution for walkers, and the segment test
## arrows use. A port of the web game's world.js (resolveCircle, raySegment).
##
## Collider (as exported): box { type, min [x,z], max [x,z], h, kind, surface?, noRay? }
##                         circle { type, pos [x,z], r, h, kind, surface?, noRay? }

const CELL := 4.0

var cols: Array = []           # normalised colliders (Dictionaries with float fields)
var grid := {}                 # Vector2i -> Array of colliders
var stamp := 0
var bounds := Rect2(-64, -64, 128, 128)


func _init(src: Array) -> void:
	for s in src:
		add(s)


func add(s: Dictionary) -> Dictionary:
	var c := { "type": s.type, "h": float(s.h), "kind": String(s.get("kind", "")), "surface": String(s.get("surface", "")),
		"noRay": bool(s.get("noRay", false)), "noPhysics": bool(s.get("noPhysics", false)), "s": 0 }
	if s.type == "box":
		c.x0 = float(s.min[0]); c.z0 = float(s.min[1]); c.x1 = float(s.max[0]); c.z1 = float(s.max[1])
	else:
		c.x = float(s.pos[0]); c.z = float(s.pos[1]); c.r = float(s.r)
		c.x0 = c.x - c.r; c.x1 = c.x + c.r; c.z0 = c.z - c.r; c.z1 = c.z + c.r
	cols.append(c)
	for cx in range(floori(c.x0 / CELL), floori(c.x1 / CELL) + 1):
		for cz in range(floori(c.z0 / CELL), floori(c.z1 / CELL) + 1):
			var k := Vector2i(cx, cz)
			if not grid.has(k):
				grid[k] = []
			grid[k].append(c)
	return c


func remove(c: Dictionary) -> void:
	for cx in range(floori(c.x0 / CELL), floori(c.x1 / CELL) + 1):
		for cz in range(floori(c.z0 / CELL), floori(c.z1 / CELL) + 1):
			var arr: Array = grid.get(Vector2i(cx, cz), [])
			arr.erase(c)
	cols.erase(c)


func query(x: float, z: float, r: float) -> Array:
	stamp += 1
	var out: Array = []
	for cx in range(floori((x - r) / CELL), floori((x + r) / CELL) + 1):
		for cz in range(floori((z - r) / CELL), floori((z + r) / CELL) + 1):
			for c in grid.get(Vector2i(cx, cz), []):
				if c.s == stamp:
					continue
				c.s = stamp
				out.append(c)
	return out


## Push a walker of radius r out of everything it overlaps (two passes), then keep it in bounds.
func resolve(p: Vector3, r: float) -> Vector3:
	for _pass in 2:
		for c in query(p.x, p.z, r + 1.5):
			if c.type == "box":
				var qx := clampf(p.x, c.x0, c.x1)
				var qz := clampf(p.z, c.z0, c.z1)
				var dx := p.x - qx
				var dz := p.z - qz
				var d2 := dx * dx + dz * dz
				if d2 > r * r:
					continue
				if d2 > 1e-8:
					var d := sqrt(d2)
					p.x += dx / d * (r - d)
					p.z += dz / d * (r - d)
				else:
					var l: float = p.x - c.x0
					var rr: float = c.x1 - p.x
					var t: float = p.z - c.z0
					var b: float = c.z1 - p.z
					var m := minf(minf(l, rr), minf(t, b))
					if m == l: p.x = c.x0 - r
					elif m == rr: p.x = c.x1 + r
					elif m == t: p.z = c.z0 - r
					else: p.z = c.z1 + r
			else:
				var dx: float = p.x - c.x
				var dz: float = p.z - c.z
				var mn: float = r + c.r
				var d2 := dx * dx + dz * dz
				if d2 < mn * mn and d2 > 1e-8:
					var d := sqrt(d2)
					var push := (mn - d) / d
					p.x += dx * push
					p.z += dz * push
	p.x = clampf(p.x, bounds.position.x + 1.0, bounds.end.x - 1.0)
	p.z = clampf(p.z, bounds.position.y + 1.0, bounds.end.y - 1.0)
	return p


func is_clear(x: float, z: float, r: float) -> bool:
	if x < bounds.position.x + 1.0 or x > bounds.end.x - 1.0 or z < bounds.position.y + 1.0 or z > bounds.end.y - 1.0:
		return false
	for c in query(x, z, r + 1.5):
		if c.type == "box":
			var dx := x - clampf(x, c.x0, c.x1)
			var dz := z - clampf(z, c.z0, c.z1)
			if dx * dx + dz * dz < r * r:
				return false
		else:
			var dx: float = x - c.x
			var dz: float = z - c.z
			var mn: float = r + c.r
			if dx * dx + dz * dz < mn * mn:
				return false
	return true


## Heading (x, z) that clears what's ahead: the wanted one if open, else the nearest of a fan of
## turns either side (web world.steer). `look` = how far ahead to probe.
const STEER_ANGLES := [0.0, 0.45, -0.45, 0.9, -0.9, 1.4, -1.4, 2.0, -2.0, 2.6, -2.6]

func steer(pos: Vector3, dx: float, dz: float, r: float, look: float) -> Vector2:
	for a: float in STEER_ANGLES:
		var ca := cos(a)
		var sa := sin(a)
		var rx := dx * ca - dz * sa
		var rz := dx * sa + dz * ca
		if is_clear(pos.x + rx * look, pos.z + rz * look, r) and is_clear(pos.x + rx * look * 0.5, pos.z + rz * look * 0.5, r):
			return Vector2(rx, rz)
	return Vector2(dx, dz)


## A wall between two ground points: any building wall or window sill, or masonry 2 m and up
## (church walls, pillars — not graves). Furniture and trees don't count.
func wall_between(x0: float, z0: float, x1: float, z1: float, y := 0.5) -> bool:
	var a := Vector3(x0, y, z0)
	var b := Vector3(x1, y, z1)
	var d := Vector2(x1 - x0, z1 - z0)
	var L := d.length()
	if L < 0.05:
		return false
	d /= L
	for i in 8:
		var hit := ray_segment(a, b)
		if hit.is_empty():
			return false
		var c: Dictionary = hit.collider
		if c.kind == "building" or (c.kind == "stone" and float(c.h) >= 2.0):
			return true
		var pt: Vector3 = hit.point
		a = Vector3(pt.x + d.x * 0.01, y, pt.z + d.y * 0.01)   # step past furniture
	return false


## First collider a segment touches: { t (0..1), point, normal, collider } or {}. Colliders flagged
## noRay (water, railings: they stop feet, not arrows or eyes) only count when `all` is set (nav).
func ray_segment(p0: Vector3, p1: Vector3, all := false) -> Dictionary:
	var dx := p1.x - p0.x
	var dz := p1.z - p0.z
	var dy := p1.y - p0.y
	var a := dx * dx + dz * dz
	if a < 1e-10:
		return {}
	stamp += 1
	var best: Dictionary = {}
	var best_t := INF
	var best_axis := 0
	for cx in range(floori(minf(p0.x, p1.x) / CELL), floori(maxf(p0.x, p1.x) / CELL) + 1):
		for cz in range(floori(minf(p0.z, p1.z) / CELL), floori(maxf(p0.z, p1.z) / CELL) + 1):
			for c in grid.get(Vector2i(cx, cz), []):
				if c.s == stamp:
					continue
				c.s = stamp
				if c.noRay and not all:
					continue
				var t := 0.0
				var axis := 0
				if c.type == "box":
					var tmin := -INF
					var tmax := INF
					if absf(dx) < 1e-9:
						if p0.x < c.x0 or p0.x > c.x1:
							continue
					else:
						var t1: float = (c.x0 - p0.x) / dx
						var t2: float = (c.x1 - p0.x) / dx
						if t1 > t2:
							var sw := t1; t1 = t2; t2 = sw
						tmin = t1
						tmax = t2
					if absf(dz) < 1e-9:
						if p0.z < c.z0 or p0.z > c.z1:
							continue
					else:
						var t1: float = (c.z0 - p0.z) / dz
						var t2: float = (c.z1 - p0.z) / dz
						if t1 > t2:
							var sw := t1; t1 = t2; t2 = sw
						if t1 > tmin:
							tmin = t1
							axis = 1
						tmax = minf(tmax, t2)
					if tmin > tmax or tmin < 0.0 or tmin > 1.0:
						continue
					t = tmin
				else:
					var fx: float = p0.x - c.x
					var fz: float = p0.z - c.z
					var b := 2.0 * (fx * dx + fz * dz)
					var cc: float = fx * fx + fz * fz - c.r * c.r
					if cc < 0.0:
						continue
					var disc := b * b - 4.0 * a * cc
					if disc < 0.0:
						continue
					t = (-b - sqrt(disc)) / (2.0 * a)
					if t < 0.0 or t > 1.0:
						continue
				if t >= best_t:
					continue
				var y := p0.y + dy * t
				if y < 0.0 or y > c.h:
					continue
				best_t = t
				best = c
				best_axis = axis
	if best.is_empty():
		return {}
	var point := Vector3(p0.x + dx * best_t, p0.y + dy * best_t, p0.z + dz * best_t)
	var normal: Vector3
	if best.type == "box":
		normal = Vector3(-signf(dx), 0, 0) if best_axis == 0 else Vector3(0, 0, -signf(dz))
	else:
		normal = Vector3(point.x - best.x, 0, point.z - best.z).normalized()
	return { "t": best_t, "point": point, "normal": normal, "collider": best }


## What an arrow (or a foot) sounds like on this collider.
func surface(c: Dictionary) -> String:
	if c.surface != "":
		return c.surface
	match c.kind:
		"masonry", "rock", "stone", "wall":
			return "stone"
		"gate":
			return "metal"
	return "wood"
