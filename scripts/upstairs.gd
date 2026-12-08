class_name Upstairs
extends Node

const SPEED := 2.4
const DIP := 0.22
const PUSH := 1.0
const STRAIGHT := 0.6

var data := {}
var up := false
var t := -1.0
var going := ""
var events: Array = []
var _first: Array = []
var _second: Array = []
var _split := 0.0
var _total := 0.0
var _swapped := false


func setup(quest: Dictionary, key := "upstairs") -> Upstairs:
	data = quest.get(key, {})
	return self


func busy() -> bool:
	return t >= 0.0


static func _in(r: Array, p: Vector3) -> bool:
	return p.x >= float(r[0]) and p.x <= float(r[2]) and p.z >= float(r[1]) and p.z <= float(r[3])


func walk_in(pos: Vector3, vel: Vector2) -> String:
	if data.is_empty() or busy() or vel.length() < PUSH:
		return ""
	if not up and _in(data.foot_end, pos) and vel.x < -PUSH and absf(vel.y) < -vel.x * STRAIGHT:
		return "up"
	if up and _in(data.head_zone, pos) and vel.x > PUSH and absf(vel.y) < vel.x * STRAIGHT:
		return "down"
	return ""


func go(to: String, from: Vector3) -> void:
	if busy() or data.is_empty() or (to == "up") == up:
		return
	going = to
	t = 0.0
	_swapped = false
	var low: Array = data.low
	var high: Array = data.high
	var flat := Vector3(from.x, 0, from.z)
	if to == "up":
		_first = [flat, low[1], low[2]]
		_second = [high[0], high[1], high[2]]
	else:
		_first = [flat, high[1], high[0]]
		_second = [low[2], low[1], low[0]]
	_split = maxf(DIP + 0.15, _length(_first) / SPEED)
	_total = _split + maxf(DIP + 0.15, _length(_second) / SPEED)
	events.append({ "kind": "start", "to": to })


static func _length(pts: Array) -> float:
	var n := 0.0
	for i in range(1, pts.size()):
		n += Vector2((pts[i] as Vector3).x - (pts[i - 1] as Vector3).x, (pts[i] as Vector3).z - (pts[i - 1] as Vector3).z).length()
	return n


static func _along(pts: Array, k: float) -> Vector3:
	var want := clampf(k, 0.0, 1.0) * _length(pts)
	for i in range(1, pts.size()):
		var a: Vector3 = pts[i - 1]
		var b: Vector3 = pts[i]
		var seg := Vector2(b.x - a.x, b.z - a.z).length()
		if want <= seg or i == pts.size() - 1:
			return a.lerp(b, clampf(want / maxf(seg, 1e-4), 0.0, 1.0))
		want -= seg
	return pts[-1]


func pose() -> Vector3:
	if not busy() or _first.is_empty():
		return Vector3.INF
	if t < _split:
		return _along(_first, t / _split)
	return _along(_second, (t - _split) / maxf(_total - _split, 1e-3))


func heading() -> Vector2:
	if not busy():
		return Vector2.ZERO
	var a := pose()
	var pts := _first if t < _split else _second
	var k := (t / _split) if t < _split else (t - _split) / maxf(_total - _split, 1e-3)
	var b := _along(pts, minf(k + 0.05, 1.0))
	var d := Vector2(b.x - a.x, b.z - a.z)
	return d.normalized() if d.length() > 1e-4 else Vector2.ZERO


func update(dt: float) -> void:
	if not busy():
		return
	t += dt
	if not _swapped and t >= _split:
		_swapped = true
		up = going == "up"
		events.append({ "kind": "swap", "to": going, "at": pose() })
	if t >= _total:
		t = -1.0
		events.append({ "kind": "landed", "to": going })


func dark() -> float:
	if not busy():
		return 0.0
	if t < _split:
		return smoothstep(_split - DIP, _split, t)
	return 1.0 - smoothstep(_split, _split + DIP, t)
