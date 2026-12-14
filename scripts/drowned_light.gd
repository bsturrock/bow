class_name DrownedLight
extends RefCounted

const NAME := "The Drowned Light"
const COLOR := Color(LanternLook.TIME_GLASS)
const LASTS := { "coming": 2.2, "kindling": 0.6, "open": 30.0, "closing": 1.1, "gathering": 90.0 }
const NEXT := { "coming": "ready", "kindling": "open", "open": "closing", "closing": "gathering", "gathering": "ready" }
const STATES := ["none", "coming", "ready", "kindling", "open", "closing", "gathering"]
const RUSH_T := 3.0
const RUSH_LEAP := 9.0
const RUSH_POWER := 2.3
const BEYOND := 3.0
const GUTTER := 4.0

var state := "none"
var t := 0.0
var events: Array = []


func receive() -> void:
	if state == "none":
		_enter("coming")


func kindle(smothered: bool) -> void:
	if state == "gathering" or (state == "ready" and smothered):
		events.append({ "kind": "refused" })
	elif state == "ready":
		_enter("kindling")


func lose() -> void:
	state = "none"
	t = 0.0


func refill() -> void:
	if state == "gathering":
		_enter("ready")


func update(dt: float) -> void:
	if not LASTS.has(state):
		return
	t += dt
	if t >= float(LASTS[state]):
		_enter(String(NEXT[state]))


func _enter(next: String) -> void:
	events.append({ "kind": next, "from": state })
	state = next
	t = 0.0


func his() -> bool:
	return not state in ["none", "coming"]


func given() -> float:
	return through() if state == "coming" else float(his())


func shows_past() -> bool:
	return state in ["open", "closing"]


func through() -> float:
	return clampf(t / float(LASTS[state]), 0.0, 1.0) if LASTS.has(state) else 0.0


func radius(far: float) -> float:
	var whole := far + BEYOND
	match state:
		"open":
			return minf(whole, RUSH_LEAP * t + whole * pow(t / RUSH_T, RUSH_POWER))
		"closing":
			return whole * pow(1.0 - through(), 3.0)
	return 0.0


func front() -> float:
	match state:
		"open":
			return 1.0 - smoothstep(RUSH_T * 0.7, RUSH_T, t)
		"closing":
			return 1.0
	return 0.0


func ebb() -> float:
	match state:
		"open":
			return clampf((t - float(LASTS.open) + GUTTER) / GUTTER, 0.0, 1.0)
		"closing":
			return 1.0
	return 0.0


func fill() -> float:
	match state:
		"ready", "kindling":
			return 1.0
		"open":
			return 1.0 - through()
		"gathering":
			return through()
	return 0.0
