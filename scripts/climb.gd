class_name Climb
extends Node

const DIP := 0.22

var spots := {}
var link := {}
var t := -1.0
var events: Array = []
var _first: Array = []
var _second: Array = []
var _split := 0.0
var _total := 0.0
var _swapped := false


func setup(spots_: Dictionary) -> Climb:
	spots = spots_
	return self


func busy() -> bool:
	return t >= 0.0


func stop() -> void:
	t = -1.0


func link_of(a: String, b: String) -> Dictionary:
	for l: Dictionary in spots.get("climbs", []):
		var ends: Array = l.ends
		if a != b and ends.has(a) and ends.has(b):
			return l
	return {}


func go(from: String, to: String, hunter: Vector3) -> bool:
	var l := link_of(from, to)
	if busy() or l.is_empty():
		return false
	link = l
	var leave: Array = (spots[from].way as Array).duplicate()
	leave.reverse()
	leave[0] = Vector3(hunter.x, 0.0, hunter.z)
	_first = leave
	_second = (spots[to].way as Array).duplicate()
	_total = float(l.t)
	_split = _total * _length(_first) / maxf(_length(_first) + _length(_second), 1e-3)
	_split = clampf(_split, DIP + 0.2, _total - DIP - 0.2)
	t = 0.0
	_swapped = false
	events.append({ "kind": "start", "sound": String(l.sound), "at": spots[from].at })
	return true


static func _length(pts: Array) -> float:
	var n := 0.0
	for i in range(1, pts.size()):
		n += (pts[i] as Vector3).distance_to(pts[i - 1])
	return n


static func _along(pts: Array, k: float) -> Vector3:
	var want := clampf(k, 0.0, 1.0) * _length(pts)
	for i in range(1, pts.size()):
		var a: Vector3 = pts[i - 1]
		var b: Vector3 = pts[i]
		var seg := a.distance_to(b)
		if want <= seg or i == pts.size() - 1:
			return a.lerp(b, clampf(want / maxf(seg, 1e-4), 0.0, 1.0))
		want -= seg
	return pts[-1]


func _leg() -> Array:
	return [_first, t / _split] if t < _split else [_second, (t - _split) / maxf(_total - _split, 1e-3)]


func pose() -> Vector3:
	if not busy():
		return Vector3.INF
	var leg := _leg()
	return _along(leg[0], leg[1])


func heading() -> Vector2:
	if not busy():
		return Vector2.ZERO
	var leg := _leg()
	var a := _along(leg[0], leg[1])
	var b := _along(leg[0], minf(float(leg[1]) + 0.05, 1.0))
	var d := Vector2(b.x - a.x, b.z - a.z)
	return d.normalized() if d.length() > 1e-3 else Vector2.ZERO


func update(dt: float) -> void:
	if not busy():
		return
	t += dt
	if not _swapped and t >= _split:
		_swapped = true
		events.append({ "kind": "swap", "at": pose() })
	if t >= _total:
		t = -1.0
		events.append({ "kind": "landed", "at": (_second[-1] as Vector3) })


func dark() -> float:
	if not busy():
		return 0.0
	if t < _split:
		return smoothstep(_split - DIP, _split, t)
	return 1.0 - smoothstep(_split, _split + DIP, t)
