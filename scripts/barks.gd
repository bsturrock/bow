class_name Barks
extends RefCounted
## The Ranger's asides (the user's takes, 2026-12-04): things he says once, when something first happens, and
## the quips he lets slip in a fight. A line that's due waits for the voice to be free (one at a time, never
## over another) and is dropped if it can't be said within WAIT, so nothing's said long after its moment.
##
## The combat quips (user: "randomly used and very sparingly"): on a kill, a small chance, never within
## COMBAT_GAP of the last, each said once before any is said again; the two that speak of the night only in
## the night rounds.
##
## The Undercroft in the dark (user: "pacing of the basement lines in the darkness - maybe location gated, how
## far into the basement the player goes"): `under_first` as he steps off the lift; then, without the lantern,
## `under_dark` once he's UNDER_DARK m from where he landed, and `under_dark_more` once he's UNDER_DARK_MORE m,
## at least UNDER_GAP s after the last.

const WAIT := 8.0
const COMBAT := ["combat_q1", "combat_q2", "combat_q3", "combat_q4", "combat_q5", "combat_q6"]
const NIGHT_ONLY := ["combat_q2", "combat_q5"]
const COMBAT_CHANCE := 0.06     # a kill's chance of a quip, once he's allowed one
const COMBAT_GAP := 150.0       # s at least between quips
const COMBAT_FIRST := 90.0      # s into the game before the first
const UNDER_DARK := 7.0
const UNDER_DARK_MORE := 16.0
const UNDER_GAP := 14.0

var dialogue: Dialogue
var said := {}                  # lines said (or queued) once already
var roll: Callable = randf
var _q: Array = []              # [id, s till it's due, s it can still wait]
var _combat_t := COMBAT_FIRST
var _used: Array = []           # quips said this time round
var _under_at := Vector3.INF    # where he landed below
var _under_t := 0.0             # s since the last of the dark lines


func _init(dialogue_: Dialogue) -> void:
	dialogue = dialogue_


## Say `id` once ever, `delay` s from now (or as soon after as the voice is free).
func once(id: String, delay := 0.0) -> void:
	if said.has(id) or not Dialogue.LINES.has(id):
		return
	said[id] = true
	_q.append([id, delay, WAIT])


func update(dt: float) -> void:
	_combat_t -= dt
	_under_t += dt
	var i := 0
	while i < _q.size():
		var q: Array = _q[i]
		q[1] = float(q[1]) - dt
		if float(q[1]) > 0.0:
			i += 1
			continue
		if dialogue and dialogue.line == "":
			dialogue.play(String(q[0]))
			_q.remove_at(i)
			continue
		q[2] = float(q[2]) - dt
		if float(q[2]) <= 0.0:
			_q.remove_at(i)
			continue
		i += 1


## Something's been killed (`night`: in a night round): now and then, a quip.
func killed(night: bool) -> void:
	if _combat_t > 0.0 or not _q.is_empty() or (dialogue and dialogue.line != ""):
		return
	if float(roll.call()) >= COMBAT_CHANCE:
		return
	var pool: Array = COMBAT.filter(func(id: String) -> bool: return not _used.has(id) and (night or not NIGHT_ONLY.has(id)))
	if pool.is_empty():
		_used.clear()
		pool = COMBAT.filter(func(id: String) -> bool: return night or not NIGHT_ONLY.has(id))
	var id: String = pool[int(float(roll.call()) * 1000.0) % pool.size()]
	_used.append(id)
	_combat_t = COMBAT_GAP
	if dialogue:
		dialogue.play(id)


## He's landed in the Undercroft at `at`.
func landed_below(at: Vector3) -> void:
	_under_at = at
	once("under_first", 0.8)


## Below, each frame: `lit` whether he has the lantern.
func below(pos: Vector3, lit: bool) -> void:
	if _under_at == Vector3.INF or lit:
		return
	var d := Vector2(pos.x - _under_at.x, pos.z - _under_at.z).length()
	if d >= UNDER_DARK and not said.has("under_dark") and said.has("under_first"):
		once("under_dark")
		_under_t = 0.0
	elif d >= UNDER_DARK_MORE and said.has("under_dark") and not said.has("under_dark_more") and _under_t >= UNDER_GAP:
		once("under_dark_more")
