class_name Quests
extends Node

const CART_REACH := 1.0
const RATTLE_EVERY := 1.2
const SAY_GAP := 1.0
const OLD_IRON := "#5a5a5e"
const WORN_BRASS := "#d8b25a"
const KEYED := {
	"smithy": { "name": "SMITHY KEY", "try": "TRY THE SMITHY DOOR", "unlock": "UNLOCK THE SMITHY",
		"lines": { "locked": "smithy_locked", "key": "smithy_key", "opened": "smithy_open" } },
	"shed": { "name": "SHED KEY", "try": "TRY THE SHED DOOR", "unlock": "UNLOCK THE SHED",
		"lines": { "locked": "smithy_locked", "key": "smithy_key" } },
}

var gates: Gates
var dialogue: Dialogue
var sfx: Sfx
var keyed := {}
var events: Array = []
var _rattle_t := 0.0
var said := {}
var say_id := ""
var _say_t := 0.0
var _then: Array = []
var latched: Array = []
var cell := {}
var tool := {}
var bricks: Array = []
var has_tool := false
var tool_known := false
var tool_n: Node3D


func setup(quest: Dictionary, gates_: Gates, dialogue_: Dialogue, sfx_: Sfx) -> Quests:
	gates = gates_
	dialogue = dialogue_
	sfx = sfx_
	for id: String in KEYED:
		var door := gates.by_id(int(quest.get(id, {}).get("door", -1)))
		if not door.is_empty():
			keyed[id] = { "door": door, "spot": quest.get(id + "_key", {}), "node": null, "has": false, "opened": false }
	latched = gates.list.filter(func(g: Dictionary) -> bool: return String(g.get("lock", "")) in ["latch", "bar"])
	bricks = gates.list.filter(func(g: Dictionary) -> bool: return String(g.get("lock", "")) == "bricks")
	var cq: Dictionary = quest.get("cell", {})
	if not cq.is_empty():
		cell = gates.by_id(int(cq.door))
		var spots: Array = cq.spots
		place_tool(String(cq.tool), spots[randi() % spots.size()])
	return self


func place_tool(tool_name: String, spot: Array) -> void:
	var at: Vector3 = spot[0]
	tool = { "name": tool_name, "at": at, "yaw": float(spot[1]), "rect": [at.x - 0.5, at.z - 0.5, at.x + 0.5, at.z + 0.5] }
	if tool_n:
		tool_n.position = at
		tool_n.rotation.y = tool.yaw


func _ready() -> void:
	for id: String in keyed:
		if not (keyed[id].spot as Dictionary).is_empty():
			_show_key(id, OLD_IRON, 1.6)
	if tool.is_empty():
		return
	tool_n = Node3D.new()
	add_child(tool_n)
	tool_n.position = tool.at
	tool_n.rotation.y = tool.yaw
	var st := Shapes.begin()
	var shapes := Shapes.new()
	shapes.ob(st, Vector3(0, 0.035, 0), Vector3(0.9, 0.05, 0.05), Vector3.ZERO, "#5a4630")
	shapes.ob(st, Vector3(0.48, 0.07, 0), Vector3(0.12, 0.12, 0.26), Vector3.ZERO, "#3a3a3c")
	shapes.ob(st, Vector3(0.48, 0.07, 0), Vector3(0.14, 0.1, 0.06), Vector3.ZERO, "#2a2b2f")
	shapes.mesh(st, Grey.mat("#ffffff", "", true), tool_n)
	tool_n.visible = false


func _show_key(id: String, metal: String, size: float) -> void:
	var n := Node3D.new()
	add_child(n)
	n.position = keyed[id].spot.at
	n.rotation.y = 0.5
	n.scale = Vector3.ONE * size
	keyed[id].node = n
	var st := Shapes.begin()
	var shapes := Shapes.new()
	shapes.ring(st, Vector3(-0.07, 0.008, 0), Vector3.UP, 0.02, 0.035, 0.012, Color(metal), 10)
	shapes.ob(st, Vector3(0.03, 0.008, 0), Vector3(0.14, 0.014, 0.016), Vector3.ZERO, metal)
	shapes.ob(st, Vector3(0.09, 0.008, 0.015), Vector3(0.03, 0.014, 0.03), Vector3.ZERO, metal)
	shapes.mesh(st, Grey.mat("#ffffff", "", true), n)


func drop_key(id: String, at: Vector3) -> void:
	if not keyed.has(id) or not (keyed[id].spot as Dictionary).is_empty():
		return
	keyed[id].spot = { "at": at + Vector3(0, 0.07, 0), "rect": [at.x - 0.3, at.z - 0.3, at.x + 0.3, at.z + 0.3] }
	_show_key(id, WORN_BRASS, 3.2)
	var glint := OmniLight3D.new()
	glint.light_color = Color(WORN_BRASS)
	glint.light_energy = 1.1
	glint.omni_range = 1.8
	glint.position = Vector3(0, 0.14, 0)
	keyed[id].node.add_child(glint)


func carried_keys() -> Array:
	return keyed.keys().filter(func(id: String) -> bool:
		return keyed[id].has and not keyed[id].opened and not keyed[id].door.open)


func _process(dt: float) -> void:
	_rattle_t = maxf(0.0, _rattle_t - dt)
	if tool_n:
		tool_n.visible = tool_known and not has_tool
	for i in range(_then.size() - 1, -1, -1):
		_then[i][0] -= dt
		if _then[i][0] <= 0.0:
			var f: Callable = _then[i][1]
			_then.remove_at(i)
			f.call()
	if say_id != "":
		_say_t -= dt
		if _say_t <= 0.0:
			if dialogue:
				dialogue.play(say_id)
			say_id = ""


func near(pos: Vector3) -> Dictionary:
	for g: Dictionary in latched:
		if not g.open and is_same(gates.near(pos), g):
			if String(g.lock) == "bar":
				return _bar(g, pos)
			return { "prompt": "OPEN THE %s" % String(g.name).to_upper(), "use": open_latched.bind(g) }
	if not tool.is_empty() and not has_tool and _to_rect(tool.rect, pos) < CART_REACH:
		return { "prompt": "TAKE THE %s" % tool.name, "use": take_tool }
	if not cell.is_empty() and not cell.open and is_same(gates.near(pos), cell):
		if has_tool:
			return { "prompt": "SMASH THE PADLOCK", "use": smash_cell, "hammer": Gates.mid(cell) }
		return { "prompt": "TRY THE PADLOCK", "use": rattle_cell }
	for id: String in keyed:
		var k: Dictionary = keyed[id]
		if not (k.spot as Dictionary).is_empty() and not k.has and _to_rect(k.spot.rect, pos) < CART_REACH:
			return { "prompt": "TAKE THE KEY", "use": take_key.bind(id) }
		if not k.opened and is_same(gates.near(pos), k.door):
			return { "prompt": KEYED[id].unlock if k.has else KEYED[id]["try"], "use": use_door.bind(id) }
	return {}


func wall_near(pos: Vector3) -> Dictionary:
	var g := gates.near(pos) if gates else {}
	return g if bricks.has(g) else {}


func hit_wall(g: Dictionary, from: Vector3) -> void:
	if g.is_empty() or g.open:
		return
	var at := Gates.mid(g)
	if not has_tool:
		_sound("hit_stone", at)
		events.append({ "kind": "knock", "at": at })
		return
	_sound("stone_prise", at)
	_sound("log_break", at)
	gates.open(g, from)
	events.append({ "kind": "broke", "at": at, "push": (g.normal as Vector3) * float(g.push), "shake": 0.35 })


func _bar(g: Dictionary, pos: Vector3) -> Dictionary:
	var r: Array = g.get("inside", [])
	var rattle := func() -> void:
		_sound("lift_clunk", Gates.mid(g, 1.2))
		events.append({ "kind": "barred" })
	var inside := not r.is_empty() and pos.x > float(r[0]) and pos.x < float(r[2]) and pos.z > float(r[1]) and pos.z < float(r[3])
	var onto_reached := (g.get("needs", []) as Array).any(func(id: Variant) -> bool: return bool(gates.by_id(int(id)).get("open", false)))
	if not (inside and onto_reached):
		return { "prompt": "TRY THE %s" % String(g.name).to_upper(), "use": rattle }
	return { "prompt": "LIFT THE BAR", "use": open_latched.bind(g) }


func open_latched(g: Dictionary) -> void:
	if g.open:
		return
	_sound("door_open", Gates.mid(g, 1.2))
	gates.open(g)


func take_tool() -> void:
	if has_tool:
		return
	has_tool = true
	if tool_n:
		tool_n.visible = false
	_sound("key_pickup", tool.at)
	events.append({ "kind": "tool", "name": tool.name })


func rattle_cell() -> void:
	if _rattle_t > 0.0:
		return
	_rattle_t = RATTLE_EVERY
	_sound("door_try_locked", Gates.mid(cell))
	events.append({ "kind": "padlocked" })


func smash_cell() -> void:
	if cell.is_empty() or cell.open:
		return
	var at := Gates.mid(cell)
	_sound("lock_break", at)
	var lk: Node3D = (cell.node as Node).get_node_or_null("Lock") if cell.has("node") else null
	if lk:
		lk.visible = false
	gates.open(cell)
	events.append({ "kind": "smashed", "at": at })


func take_key(id: String) -> void:
	var k: Dictionary = keyed[id]
	if k.has:
		return
	k.has = true
	if k.node:
		k.node.visible = false
	_then_say(_sound("key_pickup", k.spot.get("at", Vector3.ZERO)), KEYED[id].lines.key)
	events.append({ "kind": "key", "id": id })


func use_door(id: String) -> void:
	var k: Dictionary = keyed[id]
	if k.door.open or k.opened:
		return
	var at := Gates.mid(k.door, 1.2)
	if k.has:
		k.opened = true
		_when(_sound("key_unlock", at), func() -> void:
			gates.open(k.door)
			_then_say(_sound("door_open", at), KEYED[id].lines.get("opened", "")))
		events.append({ "kind": "opened", "id": id })
		return
	if _rattle_t > 0.0:
		return
	_rattle_t = RATTLE_EVERY
	_then_say(_sound("door_try_locked", at), KEYED[id].lines.locked)
	events.append({ "kind": "locked", "id": id })


func _sound(cue: String, at: Vector3) -> float:
	var p: AudioStreamPlayer3D = sfx.play(cue, at) if sfx else null
	return p.stream.get_length() if p and p.stream else 0.0


func _when(after: float, f: Callable) -> void:
	if after <= 0.0:
		f.call()
	else:
		_then.append([after, f])


func _then_say(after: float, id: String) -> void:
	if id == "" or said.has(id):
		return
	said[id] = true
	say_id = id
	_say_t = maxf(SAY_GAP, after)


static func _to_rect(r: Array, pos: Vector3) -> float:
	var q := Vector2(clampf(pos.x, float(r[0]), float(r[2])), clampf(pos.z, float(r[1]), float(r[3])))
	return q.distance_to(Vector2(pos.x, pos.z))
