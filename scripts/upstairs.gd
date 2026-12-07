class_name Upstairs
extends Node
## A stair up to a floor built off the map (MapBuilder._upstairs): the Drowned Lantern's back stair, up from the
## kitchen to its upper floor (the map's `upstairs`), and the stair in the chapel's Lady chapel up to Anselm's rooms
## (`loft`). Walked like the cellar's stair (Cellar): into the stair from the floor at its foot, up it into the dark
## for a blink (`DIP` either side of the swap), and out of the stairwell onto the floor above; into the stairwell's
## head from up there takes him back down. Both climb west.
##
## `walk_in` says whether he's walking into it; `pose` where he is while `busy`. `events` ({ kind,... }) tell Game:
## "start" { to }, "swap" { to, at } (move him now: the screen's black), "landed" { to }.

const SPEED := 2.4              # m/s along the way (a walk)
const DIP := 0.22               # s to black before the swap, and back after it
const PUSH := 1.0               # m/s he must be walking into it to take it
const STRAIGHT := 0.6           # across / along his walk at most (about 30 degrees): a stair's taken head on

var data := {}                  # MapBuilder.quest.upstairs
var up := false                 # he's on the upper floor
var t := -1.0                   # s into a trip, -1 at rest
var going := ""
var events: Array = []
var _first: Array = []          # this trip's points (Vector3, y the height) before the swap, and after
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


## "up" if he's walking (`vel`, x z) west onto the stair's foot in the kitchen, "down" east into the stairwell's
## head upstairs, else "". Head on only (user, 2026-12-06: "only do stairs animation when approaching the stairs
## straight"): not from its side, not slanting across it.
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


## The point `k` (0..1) of the way along `pts` by distance walked (x z), its height eased with it.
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


## Where he is while `busy` (y: how far up the stair, or below the upper floor).
func pose() -> Vector3:
	if not busy() or _first.is_empty():
		return Vector3.INF
	if t < _split:
		return _along(_first, t / _split)
	return _along(_second, (t - _split) / maxf(_total - _split, 1e-3))


## The way he's going now (x z), for his facing.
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


## How black the screen is (Hud.dark).
func dark() -> float:
	if not busy():
		return 0.0
	if t < _split:
		return smoothstep(_split - DIP, _split, t)
	return 1.0 - smoothstep(_split, _split + DIP, t)
