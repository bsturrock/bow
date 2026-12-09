class_name Lift
extends Node

const REACH := 1.2
const RIDE_T := 7.0
const CUT_HEAD := 2.4
const SWEEP := 3.0
const LEAVE := 3.5
const SINK_FLOOR := -4.0

var coded := false
var data := {}
var parts := {}
var level := "up"
var t := -1.0
var call_t := -1.0
var _call_to := ""
var going := "down"
var events: Array = []
var sfx: Sfx
var grid: WorldGrid
var on_grid_change: Callable
var powered := false
var _hole := {}


func setup(quest: Dictionary, sfx_: Sfx, broken: Variant = null) -> Lift:
	data = quest.get("lift", {})
	sfx = sfx_
	var b: bool = bool(data.get("broken", true)) if broken == null else bool(broken)
	for id: String in data.get("parts", {}):
		parts[id] = ("held" if data.parts[id].has("held") else Items.LYING) if b else "fitted"
	return self


func drop(id: String, at: Vector3) -> void:
	if parts.get(id, "") != "held":
		return
	var p: Dictionary = data.parts[id]
	p.at = Vector3(at.x, 0, at.z)
	p.rect = [at.x - 0.45, at.z - 0.45, at.x + 0.45, at.z + 0.45]
	parts[id] = Items.LYING
	_sound("armor_fall", p.at)
	events.append({ "kind": "dropped", "id": id, "name": p.name, "popup": "SOMETHING FELL FROM HIM" })


func held() -> bool:
	return parts.values().has("held")


func fixed() -> bool:
	return not parts.is_empty() and parts.values().all(func(s: String) -> bool: return s == "fitted")


func carrying() -> Array:
	return Items.carried(parts)


func riding() -> bool:
	return t >= 0.0


func depth() -> float:
	return float(data.get("depth", 10.0))


func spot(lv: String) -> Vector3:
	return data.top if lv == "up" else data.bottom


func on_platform(pos: Vector3) -> bool:
	var s := spot(level)
	var h := float(data.half) - 0.15
	return absf(pos.x - s.x) < h and absf(pos.z - s.z) < h


func near(pos: Vector3) -> Dictionary:
	if data.is_empty() or riding() or call_t >= 0.0:
		return {}
	var pick := Items.offer(parts, data.get("parts", {}), pos, REACH, take)
	if not pick.is_empty():
		return pick
	if level == "up" and not fixed() and Quests._to_rect(data.winch, pos) < REACH:
		var c := carrying()
		if not c.is_empty():
			return { "prompt": "FIT THE %s" % " AND THE ".join(c.map(func(id: String) -> String: return String(data.parts[id].name))), "use": fit, "ok": true }
		return { "prompt": "THE WINCH IS MISSING A PART", "use": broken, "ok": false }
	if on_platform(pos):
		if not fixed():
			return { "prompt": "THE LIFT IS BROKEN", "use": broken, "ok": false }
		return { "prompt": "LOWER THE LIFT" if level == "up" else "RAISE THE LIFT", "use": ride, "ok": true }
	if fixed():
		var other := "down" if level == "up" else "up"
		var s := spot(other)
		var h := float(data.half) + REACH
		if absf(pos.x - s.x) < h and absf(pos.z - s.z) < h:
			return { "prompt": "CALL THE LIFT", "use": call_lift.bind(other), "ok": true }
	var door: Dictionary = data.get("door", {})
	if not door.is_empty() and not coded and Quests._to_rect(door.rect, pos) < REACH + 0.6:
		return { "prompt": "BARRED FROM WITHIN" if powered else "SEALED  ·  NO POWER", "use": try_door, "ok": false }
	return {}


func take(id: String) -> void:
	Items.take(parts, data.get("parts", {}), id, sfx, events)


func fit() -> void:
	var c := carrying()
	if c.is_empty():
		return
	for id: String in c:
		parts[id] = "fitted"
	_sound("lift_fit", data.drum)
	var names := c.map(func(id: String) -> String: return String(data.parts[id].name))
	events.append({ "kind": "fitted", "names": names, "popup": "FITTED: %s" % ", ".join(names), "shake": 0.15 })
	if fixed():
		events.append({ "kind": "fixed", "popup": "THE LIFT IS MENDED" })


func broken() -> void:
	_sound("shrine_click", data.drum if level == "up" else spot(level))
	var missing := parts.keys().filter(func(id: String) -> bool: return parts[id] != "fitted").map(
		func(id: String) -> String: return String(data.parts[id].name))
	events.append({ "kind": "broken", "missing": missing, "popup": "MISSING: %s" % ", ".join(missing), "color": Hud.REFUSED })


func try_door() -> void:
	_sound("door_strain" if powered else "door_dead", data.door.at)
	if powered:
		events.append({ "kind": "barred", "popup": "SOMETHING SHIFTS BEHIND IT", "color": Hud.REFUSED })
	else:
		events.append({ "kind": "door", "popup": "IT NEEDS POWER", "color": Hud.POWER })


func mend() -> void:
	for id: String in parts:
		parts[id] = "fitted"
	events.append({ "kind": "fixed", "popup": "THE LIFT IS MENDED" })


func call_lift(to: String) -> void:
	if riding() or call_t >= 0.0 or to == level or not fixed():
		return
	_call_to = to
	call_t = RIDE_T * 0.6
	_sound("lift_clunk", spot(to))
	_sound("lift_chain", spot(to))
	events.append({ "kind": "calling", "popup": "THE CHAIN RUNS" })


func ride() -> void:
	if riding() or not fixed() or call_t >= 0.0:
		return
	going = "down" if level == "up" else "up"
	t = 0.0
	events.append({ "kind": "start", "shake": 0.2 })


func d() -> float:
	if not riding():
		return 0.0 if level == "up" else depth()
	var u := clampf(t / RIDE_T, 0.0, 1.0)
	var s := u * u * u * (u * (u * 6.0 - 15.0) + 10.0)
	return depth() * (s if going == "down" else 1.0 - s)


func frame() -> String:
	if not riding():
		return level
	return "up" if d() < depth() / 2.0 else "down"


func y() -> float:
	return -d() if frame() == "up" else depth() - d()


func at() -> Vector3:
	var s := spot(frame())
	return Vector3(s.x, y(), s.z)


func cut() -> float:
	if not riding():
		return 10000.0
	var dd := d()
	if frame() == "up":
		return y() + CUT_HEAD + pow(maxf(0.0, LEAVE - dd), 2.0) * SWEEP
	return y() + CUT_HEAD + pow(maxf(0.0, dd - (depth() - 1.0)), 2.0) * 30.0


func floor_cut() -> float:
	if not riding() or frame() == "up":
		return -10000.0
	return lerpf(SINK_FLOOR, float(data.ceiling) + 0.03, clampf(y() / (depth() / 2.0), 0.0, 1.0))


func reveal() -> float:
	if not riding():
		return 1.0
	if frame() == "up":
		return 0.0
	return 1.0 - clampf(y() / (depth() / 2.0), 0.0, 1.0)


func under() -> float:
	if not riding():
		return 1.0 if level == "down" else 0.0
	if frame() == "down":
		return 1.0
	return smoothstep(1.5, LEAVE - 0.3, d())


func upper_shaft() -> bool:
	return riding() and frame() == "down" and d() < depth() - 1.0


func update(dt: float) -> void:
	if call_t >= 0.0:
		call_t -= dt
		if call_t < 0.0:
			level = _call_to
			_hole_on(level == "down")
			_sound("lift_clunk", spot(level))
			events.append({ "kind": "called", "level": level })
	if not riding():
		return
	var was := frame()
	t += dt
	if frame() != was:
		_hole_on(frame() == "down")
		events.append({ "kind": "swap", "frame": frame() })
	if t >= RIDE_T:
		t = -1.0
		level = going
		events.append({ "kind": "landed", "level": level, "shake": 0.2 })


func _hole_on(on: bool) -> void:
	if grid == null:
		return
	var r: Array = data.rect
	if on and _hole.is_empty():
		_hole = grid.add({ "type": "box", "min": [r[0], r[1]], "max": [r[2], r[3]], "h": 1.2, "kind": "prop", "noRay": true })
	elif not on and not _hole.is_empty():
		grid.remove(_hole)
		_hole = {}
	if on_grid_change.is_valid():
		on_grid_change.call(Rect2(float(r[0]) - 1.0, float(r[1]) - 1.0, float(r[2]) - float(r[0]) + 2.0, float(r[3]) - float(r[1]) + 2.0))


func _sound(cue: String, p: Vector3) -> void:
	if sfx:
		sfx.play(cue, p)
