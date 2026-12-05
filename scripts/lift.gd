class_name Lift
extends Node
## The lift from the chapel down to the Undercroft.
##
## Broken: the winch's cog and its chain are gone. The cog lies on the mill's grinding floor, the chain in the inn's
## kitchen (MapBuilder._lift, the map's `lift.parts`). E takes one; E at the winch fits what he carries. Mended, E on
## the platform rides it: down from the lift house into its shaft, the world above sliced away over his head (BhMat
## `bh_cut_y`) and the light going to the dark below; half way down, out of sight in the shaft, the platform and he
## cross into the Undercroft (built off to the south of the map, `under` metres from the shaft, so nothing above ground
## ever needs moving), where the shaft comes down through the ceiling and the room below is shown from its ceiling down
## as he sinks into it (`bh_floor_y`). E on it below rides it back up the same way. No load, no fade: one shaft, two
## ends.
##
## Down there, the sealed door: E gets nothing but a dead clunk till it has power (the mill: Mill, `powered`); powered,
## its motor strains against something barring it from within, and something shifts behind it.
##
## `near` gives the prompt here ({ prompt, use?, ok }); `events` ({ kind,... }) tell Game what happened:
## "took" { id, name }, "fitted" { names }, "fixed", "broken" { missing }, "start", "swap", "landed", "door", "barred".

const REACH := 1.2
const RIDE_T := 7.0             # s from rest to rest
const CUT_HEAD := 2.4           # m over the platform the world is cut away while riding
const SWEEP := 3.0              # how fast the cut comes down over the first metres (see cut)
const LEAVE := 3.5              # m down by when everything above ground is gone
const SINK_FLOOR := -4.0        # bh_floor_y when he's landed (all of the room shown)

var coded := false              # the sealed door has its code lock (CodeLock: it says what E does there)
var data := {}                  # MapBuilder.quest.lift
var parts := {}                 # id -> "held" (one of the dead has it) | "lying" | "carried" | "fitted"
var level := "up"               # where the platform is: "up" (the lift house) or "down" (the Undercroft)
var t := -1.0                   # s into a ride, -1 at rest
var call_t := -1.0              # s till a called platform comes to his end empty (-1: not called)
var _call_to := ""
var going := "down"
var events: Array = []
var sfx: Sfx
var grid: WorldGrid             # the hole's collider while the platform's away below (null: none)
var on_grid_change: Callable    # (rect: Rect2) the nav's to rebuild there
var powered := false            # the mill's running (Game sets it from Mill)
var _hole := {}


## `broken`: whether it starts wanting its parts (the map's `lift.broken`; false: it
## starts mended and the parts aren't out).
func setup(quest: Dictionary, sfx_: Sfx, broken: Variant = null) -> Lift:
	data = quest.get("lift", {})
	sfx = sfx_
	var b: bool = bool(data.get("broken", true)) if broken == null else bool(broken)
	for id: String in data.get("parts", {}):
		parts[id] = ("held" if data.parts[id].has("held") else "lying") if b else "fitted"
	return self


## The one who held part `id` is down at `at`: it lies there now, to be taken.
func drop(id: String, at: Vector3) -> void:
	if parts.get(id, "") != "held":
		return
	var p: Dictionary = data.parts[id]
	p.at = Vector3(at.x, 0, at.z)
	p.rect = [at.x - 0.45, at.z - 0.45, at.x + 0.45, at.z + 0.45]
	parts[id] = "lying"
	_sound("armor_fall", p.at)
	events.append({ "kind": "dropped", "id": id, "name": p.name })


## Whether one of the dead still carries a part (the gaoler walks the dark rounds till it's taken off him).
func held() -> bool:
	return parts.values().has("held")


func fixed() -> bool:
	return not parts.is_empty() and parts.values().all(func(s: String) -> bool: return s == "fitted")


func carrying() -> Array:
	return parts.keys().filter(func(id: String) -> bool: return parts[id] == "carried")


func riding() -> bool:
	return t >= 0.0


func depth() -> float:
	return float(data.get("depth", 10.0))


## Where the platform rests at each end.
func spot(lv: String) -> Vector3:
	return data.top if lv == "up" else data.bottom


func on_platform(pos: Vector3) -> bool:
	var s := spot(level)
	var h := float(data.half) - 0.15
	return absf(pos.x - s.x) < h and absf(pos.z - s.z) < h


func near(pos: Vector3) -> Dictionary:
	if data.is_empty() or riding() or call_t >= 0.0:
		return {}
	for id: String in parts:
		if parts[id] == "lying" and Quests._to_rect(data.parts[id].rect, pos) < REACH:
			return { "prompt": "TAKE THE %s" % data.parts[id].name, "use": take.bind(id), "ok": true }
	if level == "up" and not fixed() and Quests._to_rect(data.winch, pos) < REACH:
		var c := carrying()
		if not c.is_empty():
			return { "prompt": "FIT THE %s" % " AND THE ".join(c.map(func(id: String) -> String: return String(data.parts[id].name))), "use": fit, "ok": true }
		return { "prompt": "THE WINCH IS MISSING A PART", "use": broken, "ok": false }
	if on_platform(pos):
		if not fixed():
			return { "prompt": "THE LIFT IS BROKEN", "use": broken, "ok": false }
		return { "prompt": "LOWER THE LIFT" if level == "up" else "RAISE THE LIFT", "use": ride, "ok": true }
	if fixed():   # at the end it isn't (he came the other way, by the old passage): call it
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
	if parts.get(id, "") != "lying":
		return
	parts[id] = "carried"
	_sound("key_pickup", data.parts[id].at)
	events.append({ "kind": "took", "id": id, "name": data.parts[id].name })


func fit() -> void:
	var c := carrying()
	if c.is_empty():
		return
	for id: String in c:
		parts[id] = "fitted"
	_sound("lift_fit", data.drum)
	events.append({ "kind": "fitted", "names": c.map(func(id: String) -> String: return String(data.parts[id].name)) })
	if fixed():
		events.append({ "kind": "fixed" })


func broken() -> void:
	_sound("shrine_click", data.drum if level == "up" else spot(level))
	var missing := parts.keys().filter(func(id: String) -> bool: return parts[id] != "fitted").map(
		func(id: String) -> String: return String(data.parts[id].name))
	events.append({ "kind": "broken", "missing": missing })


func try_door() -> void:
	_sound("door_strain" if powered else "door_dead", data.door.at)
	events.append({ "kind": "barred" if powered else "door" })


## All parts in (debug, demos).
func mend() -> void:
	for id: String in parts:
		parts[id] = "fitted"
	events.append({ "kind": "fixed" })


## Bring the platform to `to` empty: the chain runs a while, it arrives.
func call_lift(to: String) -> void:
	if riding() or call_t >= 0.0 or to == level or not fixed():
		return
	_call_to = to
	call_t = RIDE_T * 0.6
	_sound("lift_clunk", spot(to))
	_sound("lift_chain", spot(to))
	events.append({ "kind": "calling" })


func ride() -> void:
	if riding() or not fixed() or call_t >= 0.0:
		return
	going = "down" if level == "up" else "up"
	t = 0.0
	events.append({ "kind": "start" })


## How far down the shaft it is, 0 (the lift house) to depth (the Undercroft), eased at both ends.
func d() -> float:
	if not riding():
		return 0.0 if level == "up" else depth()
	var u := clampf(t / RIDE_T, 0.0, 1.0)
	var s := u * u * u * (u * (u * 6.0 - 15.0) + 10.0)   # smootherstep
	return depth() * (s if going == "down" else 1.0 - s)


## Which end's frame the platform is drawn in now: the top half of the shaft is the lift house's, the bottom
## half the Undercroft's.
func frame() -> String:
	if not riding():
		return level
	return "up" if d() < depth() / 2.0 else "down"


## The platform's height in its frame: 0 at rest at either end.
func y() -> float:
	return -d() if frame() == "up" else depth() - d()


## Where the platform (and he) is now.
func at() -> Vector3:
	var s := spot(frame())
	return Vector3(s.x, y(), s.z)


## bh_cut_y: nothing drawn above it. Off at rest; on the way down it comes in from far overhead and sweeps
## down through the roofs and walls of the lift house to settle CUT_HEAD over his head as the floor goes
## (LEAVE m down); below, it rides over him till the last metre, then lifts off as he lands.
func cut() -> float:
	if not riding():
		return 10000.0
	var dd := d()
	if frame() == "up":
		return y() + CUT_HEAD + pow(maxf(0.0, LEAVE - dd), 2.0) * SWEEP
	return y() + CUT_HEAD + pow(maxf(0.0, dd - (depth() - 1.0)), 2.0) * 30.0


## bh_floor_y: nothing drawn below it. Below, as he comes through the ceiling the room shows from the top
## down; it's all there by the time he lands.
func floor_cut() -> float:
	if not riding() or frame() == "up":
		return -10000.0
	return lerpf(SINK_FLOOR, float(data.ceiling) + 0.03, clampf(y() / (depth() / 2.0), 0.0, 1.0))


## How lit the Undercroft's torches are: out while the switch half way could show their light on the shaft,
## up as he comes down into the room.
func reveal() -> float:
	if not riding():
		return 1.0
	if frame() == "up":
		return 0.0
	return 1.0 - clampf(y() / (depth() / 2.0), 0.0, 1.0)


## How far underground the light is: 0 the world's, 1 the Undercroft's (dark, torches).
func under() -> float:
	if not riding():
		return 1.0 if level == "down" else 0.0
	if frame() == "down":
		return 1.0
	return smoothstep(1.5, LEAVE - 0.3, d())


## The Undercroft's shaft over its ceiling shows only while he's riding in it (above it the cut hides it
## anyway, at the switch it hides nothing).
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
		events.append({ "kind": "landed", "level": level })


## The empty shaft up top: walkers keep out of it while the platform's below.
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
