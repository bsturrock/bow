class_name Nav
extends RefCounted

const FAR := 1 << 30
const NB := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]

var grid: WorldGrid
var cell := 1.0
var clear_r := 0.3
var x0 := 0.0
var z0 := 0.0
var w := 0
var h := 0
var blocked := PackedByteArray()
var edges := PackedByteArray()
var dist := PackedInt32Array()
var queue := PackedInt32Array()
var target := -1
var mirror: Nav
var present := func(work: Callable) -> void: work.call()


func _init(grid_: WorldGrid, bounds: Rect2, cell_ := 1.0, present_ := Callable()) -> void:
	grid = grid_
	if present_.is_valid():
		present = present_
	cell = cell_
	clear_r = 0.45 if cell >= 2.0 else 0.3
	x0 = bounds.position.x
	z0 = bounds.position.y
	w = int(ceil(bounds.size.x / cell))
	h = int(ceil(bounds.size.y / cell))
	blocked.resize(w * h)
	edges.resize(w * h)
	dist.resize(w * h)
	queue.resize(w * h)
	rebuild()


func rebuild() -> void:
	_rebuild(0, w - 1, 0, h - 1)


func rebuild_rect(r: Rect2) -> void:
	if mirror:
		mirror.rebuild_rect(r)
	_rebuild(maxi(0, floori((r.position.x - x0) / cell) - 1), mini(w - 1, floori((r.end.x - x0) / cell) + 1),
		maxi(0, floori((r.position.y - z0) / cell) - 1), mini(h - 1, floori((r.end.y - z0) / cell) + 1))


func _rebuild(i0: int, i1: int, j0: int, j1: int) -> void:
	present.call(_scan.bind(i0, i1, j0, j1))


func _scan(i0: int, i1: int, j0: int, j1: int) -> void:
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			blocked[j * w + i] = 0 if grid.is_clear(x0 + (i + 0.5) * cell, z0 + (j + 0.5) * cell, clear_r) else 1
	for j in range(maxi(0, j0 - 1), j1 + 1):
		for i in range(maxi(0, i0 - 1), i1 + 1):
			var c := j * w + i
			var e := 0
			if not blocked[c]:
				var a := Vector3(x0 + (i + 0.5) * cell, 0.3, z0 + (j + 0.5) * cell)
				if i + 1 < w and not blocked[c + 1] and not grid.ray_segment(a, a + Vector3(cell, 0, 0), true).is_empty():
					e |= 1
				if j + 1 < h and not blocked[c + w] and not grid.ray_segment(a, a + Vector3(0, 0, cell), true).is_empty():
					e |= 2
			edges[c] = e
	target = -1


func open(c: int, k: int) -> bool:
	match k:
		0: return not (edges[c] & 1)
		1: return not (edges[c - 1] & 1)
		2: return not (edges[c] & 2)
		_: return not (edges[c - w] & 2)


func cell_of(x: float, z: float) -> int:
	var i := int(floor((x - x0) / cell))
	var j := int(floor((z - z0) / cell))
	if i < 0 or j < 0 or i >= w or j >= h:
		return -1
	return j * w + i


func update(px: float, pz: float) -> void:
	var c := cell_of(px, pz)
	if c < 0 or c == target:
		return
	target = c
	dist.fill(FAR)
	var head := 0
	var tail := 0
	dist[c] = 0
	queue[tail] = c
	tail += 1
	while head < tail:
		var cur := queue[head]
		head += 1
		var ci := cur % w
		var cj := cur / w
		var d := dist[cur] + 1
		for k in 4:
			var ni: int = ci + NB[k].x
			var nj: int = cj + NB[k].y
			if ni < 0 or nj < 0 or ni >= w or nj >= h:
				continue
			var n := nj * w + ni
			if blocked[n] or dist[n] <= d or not open(cur, k):
				continue
			dist[n] = d
			queue[tail] = n
			tail += 1


func dir_to(x: float, z: float) -> Vector2:
	var c := cell_of(x, z)
	if c < 0:
		return Vector2.ZERO
	var ci := c % w
	var cj := c / w
	var best := -1
	var best_d := float(dist[c])
	for k in 8:
		var ni: int = ci + NB[k].x
		var nj: int = cj + NB[k].y
		if ni < 0 or nj < 0 or ni >= w or nj >= h:
			continue
		var n := nj * w + ni
		if blocked[n]:
			continue
		if k < 4:
			if not open(c, k):
				continue
		else:
			var a := cj * w + ni
			var b := nj * w + ci
			if blocked[a] or blocked[b]:
				continue
			var kx := 0 if NB[k].x > 0 else 1
			var kz := 2 if NB[k].y > 0 else 3
			if not open(c, kx) or not open(a, kz) or not open(c, kz) or not open(b, kx):
				continue
		var d := float(dist[n]) + (0.4 if k >= 4 else 0.0)
		if d < best_d:
			best_d = d
			best = n
	if best < 0:
		return Vector2.ZERO
	var tx := x0 + (best % w + 0.5) * cell
	var tz := z0 + (best / w + 0.5) * cell
	var v := Vector2(tx - x, tz - z)
	return v.normalized() if v.length() > 1e-6 else Vector2.ZERO


func dist_at(x: float, z: float) -> int:
	var c := cell_of(x, z)
	return FAR if c < 0 else dist[c]
