class_name Items
extends RefCounted

const LYING := "lying"
const CARRIED := "carried"
const PICKUP := "key_pickup"


static func offer(state: Dictionary, defs: Dictionary, pos: Vector3, reach: float, take: Callable,
		prompts := {}, say := "TAKE THE %s") -> Dictionary:
	for id: String in state:
		if state[id] == LYING and Quests._to_rect(defs[id].rect, pos) < reach:
			return { "prompt": prompts.get(id, say % defs[id].name), "use": take.bind(id), "ok": true }
	return {}


static func take(state: Dictionary, defs: Dictionary, id: String, sfx: Sfx, events: Array, nodes := {}, cue := {}) -> bool:
	if state.get(id, "") != LYING:
		return false
	state[id] = CARRIED
	if nodes.has(id):
		(nodes[id] as Node3D).visible = false
	if sfx:
		sfx.play(PICKUP, defs[id].at)
	events.append({ "kind": "took", "id": id, "name": String(defs[id].name), "popup": String(defs[id].name) }.merged(cue, true))
	return true


static func carried(state: Dictionary) -> Array:
	return state.keys().filter(func(id: String) -> bool: return state[id] == CARRIED)
