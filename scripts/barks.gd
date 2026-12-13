class_name Barks
extends RefCounted

const WAIT := 8.0
const COMBAT := ["combat_q1", "combat_q2", "combat_q3", "combat_q4", "combat_q5", "combat_q6"]
const NIGHT_ONLY := ["combat_q2", "combat_q5"]
const COMBAT_CHANCE := 0.06
const COMBAT_GAP := 150.0
const COMBAT_FIRST := 90.0
const UNDER_DARK := 7.0
const UNDER_DARK_MORE := 16.0
const UNDER_GAP := 14.0
const ON := {
	"mill": { "chained": ["try_floodgate", 0.3], "dry": ["race_dry", 0.3], "sluice": ["wheel_idle", 2.5], "wedged": ["stone_no_shovel", 0.3] },
	"lift": { "broken": ["lift_broken", 0.3], "door": ["door_dead", 0.3] },
	"monk_lock": { "sealed": ["monk_door", 0.3], "dead": ["door_dead", 0.3] },
	"odditron": { "starved": ["organ_starved", 0.3], "sour": ["organ_sour", 0.6] },
	"shrine": { "waiting": ["shrine_marks", 0.3], "wrong": ["shrine_wrong", 1.4] },
	"quests": { "padlocked": ["padlock_rusted", 0.3], "barred": ["back_door", 0.3] },
	"crafting": { "wanting": ["bench_idle", 0.3] },
	"machete": { "mired": ["stone_no_shovel", 0.3] },
	"lantern": { "hook_tried": ["lantern_hook", 0.3], "board_read": ["lantern_board", 0.3], "well_dry": ["lantern_well_dry", 0.3],
		"rope_taken": ["lantern_rope", 0.6], "lantern_taken": ["lantern_found", 0.8], "woken": ["lantern_woken", 1.6], "died": ["lantern_dry", 0.6],
		"chest_taken": ["lantern_chest", 0.8], "day": ["lantern_day", 0.3], "hang_refused": ["lantern_gutter", 0.6],
		"hung": ["lantern_hung", 1.0], "feast_end": ["lantern_morning", 1.0], "seen": ["", 0.8] },
}

var dialogue: Dialogue
var said := {}
var roll: Callable = randf
var _q: Array = []
var _combat_t := COMBAT_FIRST
var _used: Array = []
var _under_at := Vector3.INF
var _under_t := 0.0


func _init(dialogue_: Dialogue) -> void:
	dialogue = dialogue_


func once(id: String, delay := 0.0, wait := WAIT) -> void:
	if said.has(id) or not Dialogue.LINES.has(id):
		return
	said[id] = true
	_q.append([id, delay, wait])


func heard(system: String, e: Dictionary) -> void:
	var line: Array = (ON.get(system, {}) as Dictionary).get(String(e.kind), [])
	if not line.is_empty():
		once(String(e.get("line", line[0])), float(line[1]), INF)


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


func landed_below(at: Vector3) -> void:
	_under_at = at
	once("under_first", 0.8)


func below(pos: Vector3, lit: bool) -> void:
	if _under_at == Vector3.INF or lit:
		return
	var d := Vector2(pos.x - _under_at.x, pos.z - _under_at.z).length()
	if d >= UNDER_DARK and not said.has("under_dark") and said.has("under_first"):
		once("under_dark")
		_under_t = 0.0
	elif d >= UNDER_DARK_MORE and said.has("under_dark") and not said.has("under_dark_more") and _under_t >= UNDER_GAP:
		once("under_dark_more")
