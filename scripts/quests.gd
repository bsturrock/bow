class_name Quests
extends Node

const CART_REACH := 1.0
const RATTLE_EVERY := 1.2
const SAY_GAP := 1.0
const LINES := { "locked": "smithy_locked", "key": "smithy_key", "opened": "smithy_open" }

var gates: Gates
var dialogue: Dialogue
var sfx: Sfx
var door := {}
var key_spot := {}
var key_n: Node3D
var has_key := false
var opened := false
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
	key_spot = quest.get("smith_key", {})
	var id := int(quest.get("smithy", {}).get("door", -1))
	var cq: Dictionary = quest.get("cell", {})
	for g: Dictionary in gates.list:
		if int(g.id) == id:
			door = g
		if String(g.get("lock", "")) in ["latch", "bar"]:
			latched.append(g)
		if not cq.is_empty() and int(g.id) == int(cq.door):
			cell = g
		if String(g.get("lock", "")) == "bricks":
			bricks.append(g)
	if not cq.is_empty():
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
	if not key_spot.is_empty():
		key_n = Node3D.new()
		add_child(key_n)
		key_n.position = key_spot.at
		key_n.rotation.y = 0.5
		var ks := Shapes.begin()
		var ksh := Shapes.new()
		ksh.ring(ks, Vector3(-0.07, 0.008, 0), Vector3.UP, 0.02, 0.035, 0.012, Color("#5a5a5e"), 10)
		ksh.ob(ks, Vector3(0.03, 0.008, 0), Vector3(0.14, 0.014, 0.016), Vector3.ZERO, "#5a5a5e")
		ksh.ob(ks, Vector3(0.09, 0.008, 0.015), Vector3(0.03, 0.014, 0.03), Vector3.ZERO, "#5a5a5e")
		ksh.mesh(ks, Grey.mat("#ffffff", "", true), key_n)
		key_n.scale = Vector3.ONE * 1.6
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


func _process(dt: float) -> void:
	_rattle_t = maxf(0.0, _rattle_t - dt)
	if tool_n:
		tool_n.visible = tool_known and not has_tool
	if key_n:
		key_n.visible = not has_key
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
			return { "prompt": "SMASH THE PADLOCK", "use": smash_cell, "hammer": _gate_mid(cell) }
		return { "prompt": "PADLOCKED  ·  THE LOCK IS RUSTED", "use": rattle_cell }
	if not key_spot.is_empty() and not has_key and _to_rect(key_spot.rect, pos) < CART_REACH:
		return { "prompt": "TAKE THE KEY", "use": take_key }
	if not door.is_empty() and not opened and is_same(gates.near(pos), door):
		return { "prompt": "UNLOCK THE SMITHY" if has_key else "TRY THE SMITHY DOOR", "use": use_door }
	return {}


func wall_near(pos: Vector3) -> Dictionary:
	var g := gates.near(pos) if gates else {}
	return g if bricks.has(g) else {}


func hit_wall(g: Dictionary, from: Vector3) -> void:
	if g.is_empty() or g.open:
		return
	var at := _gate_mid(g)
	if not has_tool:
		_sound("hit_stone", at)
		events.append({ "kind": "knock", "at": at })
		return
	var n: Vector3 = g.get("normal", Vector3(1, 0, 0) if String(g.axis) == "z" else Vector3(0, 0, 1))
	g.push = 1.0 if (at - from).dot(n) >= 0.0 else -1.0
	_sound("stone_prise", at)
	_sound("log_break", at)
	gates.open(g)
	events.append({ "kind": "broke", "at": at, "push": n * float(g.push) })


func _bar(g: Dictionary, pos: Vector3) -> Dictionary:
	var r: Array = g.get("inside", [])
	var rattle := func() -> void:
		var c: Dictionary = g.collider
		_sound("lift_clunk", Vector3((float(c.min[0]) + float(c.max[0])) / 2.0, 1.2, (float(c.min[1]) + float(c.max[1])) / 2.0))
	if r.is_empty() or not (pos.x > float(r[0]) and pos.x < float(r[2]) and pos.z > float(r[1]) and pos.z < float(r[3])):
		return { "prompt": "BARRED FROM INSIDE", "use": rattle }
	var ok := false
	for h: Dictionary in gates.list:
		if (g.get("needs", []) as Array).has(float(h.id)) or (g.get("needs", []) as Array).has(int(h.id)):
			ok = ok or bool(h.open)
	if not ok:
		return { "prompt": "BARRED  ·  OPENS ONTO THE LAKE SHORE, NOT YET REACHED", "use": rattle }
	return { "prompt": "LIFT THE BAR", "use": open_latched.bind(g) }


func open_latched(g: Dictionary) -> void:
	if g.open:
		return
	var c: Dictionary = g.collider
	_sound("door_open", Vector3((float(c.min[0]) + float(c.max[0])) / 2.0, 1.2, (float(c.min[1]) + float(c.max[1])) / 2.0))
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
	_sound("door_try_locked", _gate_mid(cell))
	events.append({ "kind": "padlocked" })


func smash_cell() -> void:
	if cell.is_empty() or cell.open:
		return
	var at := _gate_mid(cell)
	_sound("lock_break", at)
	var lk: Node3D = (cell.node as Node).get_node_or_null("Lock") if cell.has("node") else null
	if lk:
		lk.visible = false
	gates.open(cell)
	events.append({ "kind": "smashed", "at": at })


func _gate_mid(g: Dictionary) -> Vector3:
	var c: Dictionary = g.collider
	return Vector3((float(c.min[0]) + float(c.max[0])) / 2.0, 1.0, (float(c.min[1]) + float(c.max[1])) / 2.0)


func take_key() -> void:
	if has_key:
		return
	has_key = true
	if key_n:
		key_n.visible = false
	_then_say(_sound("key_pickup", key_spot.at if not key_spot.is_empty() else Vector3.ZERO), LINES.key)
	events.append({ "kind": "key" })


func use_door() -> void:
	if door.is_empty() or door.open or opened:
		return
	var at := _door_at()
	if has_key:
		opened = true
		_when(_sound("key_unlock", at), func() -> void:
			gates.open(door)
			_then_say(_sound("door_open", at), LINES.opened))
		events.append({ "kind": "opened" })
		return
	if _rattle_t > 0.0:
		return
	_rattle_t = RATTLE_EVERY
	_then_say(_sound("door_try_locked", at), LINES.locked)
	events.append({ "kind": "locked" })


func _door_at() -> Vector3:
	var c: Dictionary = door.collider
	return Vector3((float(c.min[0]) + float(c.max[0])) / 2.0, 1.2, (float(c.min[1]) + float(c.max[1])) / 2.0)


func _sound(cue: String, at: Vector3) -> float:
	var p: AudioStreamPlayer3D = sfx.play(cue, at) if sfx else null
	return p.stream.get_length() if p and p.stream else 0.0


func _when(after: float, f: Callable) -> void:
	if after <= 0.0:
		f.call()
	else:
		_then.append([after, f])


func _then_say(after: float, id: String) -> void:
	if said.has(id):
		return
	said[id] = true
	say_id = id
	_say_t = maxf(SAY_GAP, after)


static func _to_rect(r: Array, pos: Vector3) -> float:
	var q := Vector2(clampf(pos.x, float(r[0]), float(r[2])), clampf(pos.z, float(r[1]), float(r[3])))
	return q.distance_to(Vector2(pos.x, pos.z))
