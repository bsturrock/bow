class_name Shrine
extends Node

const REACH := 1.0
const CUT_REACH := 1.8
const CUTS := 3
const RING_EVERY := 1.6
const ANSWER_AFTER := 1.2
const ARC_T := 3.4
const SETTLE := [1.6, 2.3]
const ENGULF_T := 1.2
const BELL_CUES := { "sun": "bell_sun", "water": "bell_water", "earth": "bell_earth" }
const SAY_GAP := 1.0
const SAY_MAX := 2.0
const NOTICE := 4.0
const LINES := { "powered": "shrine_heart", "awake": "shrine_bells", "near": "shrine_awake", "gift": "shrine_first_buff" }

var data := {}
var gates: Gates
var dialogue: Dialogue
var sfx: Sfx
var look: ShrineLook
var vines := {}
var state := "dormant"
var order: Array = []
var got := 0
var has_cell := false
var cell_taken := false
var cuts := 0
var vines_cleared := false
var bought := 0
var round := 0
var bought_round := -1
var use_t := -1.0
var offer: Array = []
var shown: Array = []
var picked := ""
var events: Array = []
var _bell_t := {}
var _tick := [0.0, 0.0]
var _then: Array = []
var roll: Callable = randf
var offerings: Offerings
var placed := ""
var said := {}
var _to_say := 0


func setup(quest: Dictionary, gates_: Gates, dialogue_: Dialogue, sfx_: Sfx, seed_ := -1) -> Shrine:
	data = quest
	gates = gates_
	dialogue = dialogue_
	sfx = sfx_
	var rng := RandomNumberGenerator.new()
	if seed_ >= 0:
		rng.seed = seed_
	else:
		rng.randomize()
	order = Glyphs.SYMBOLS.duplicate()
	for i in range(order.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: String = order[i]
		order[i] = order[j]
		order[j] = t
	vines = gates.by_id(int(quest.get("shed", {}).get("door", -1)))
	return self


func _process(dt: float) -> void:
	for k: String in _bell_t:
		_bell_t[k] = maxf(0.0, float(_bell_t[k]) - dt)
	for i in range(_then.size() - 1, -1, -1):
		_then[i][0] -= dt
		if _then[i][0] <= 0.0:
			var f: Callable = _then[i][1]
			_then.remove_at(i)
			f.call()
	if use_t >= 0.0:
		_using(dt)


func near(pos: Vector3, held: Array = []) -> Dictionary:
	if use_t >= 0.0:
		return {}
	for j: Dictionary in data.get("journals", []):
		if Quests._to_rect(j.rect, pos) < REACH:
			return { "prompt": String(j.get("prompt", "READ THE JOURNAL")), "use": read.bind(String(j.line)) }
	if vines_cleared and not vines.open and is_same(gates.near(pos), vines):
		return { "prompt": "OPEN THE DOOR", "use": open_shed }
	var shed: Dictionary = data.get("shed", {})
	if not shed.is_empty() and not cell_taken and _inside(shed.rect, pos):
		var c: Vector3 = shed.cell
		if Vector2(c.x - pos.x, c.z - pos.z).length() < REACH + 0.4:
			return { "prompt": "TAKE THE STRANGE OBJECT", "use": take_cell }
	for sym: String in data.get("bells", {}):
		var b: Dictionary = data.bells[sym]
		if Quests._to_rect(b.use, pos) < REACH:
			return { "prompt": "PULL THE BELL ROPE" if b.style == "rope" else "RING THE BELL", "use": ring.bind(sym) }
	var sh: Dictionary = data.get("shrine", {})
	if sh.is_empty() or Quests._to_rect(sh.rect, pos) >= REACH or pos.x < float(sh.rect[2]) - 0.1:
		return {}
	match state:
		"dormant":
			if has_cell:
				return { "prompt": "PLACE THE OBJECT IN THE SHRINE", "use": place_cell }
			return { "prompt": "TOUCH THE SHRINE", "use": click }
		"awake":
			if Buffs.offer(held, 1, roll).is_empty():
				return { "prompt": "IT HAS NOTHING MORE TO GIVE", "use": click }
			if bought_round == round:
				return { "prompt": "IT IS SILENT  ·  RETURN NEXT ROUND", "use": click }
			var out := { "prompt": "STAND IN JUDGEMENT", "cost": Buffs.price(bought), "use": begin.bind(held) }
			if placed != "":
				out.prompt = "STAND IN JUDGEMENT  ·  THE %s LAID" % offerings.data[placed].name
			elif offerings:
				for id: String in offerings.carried():
					if not held.has(id):
						out.alt = { "prompt": "LAY THE %s" % offerings.data[id].name, "use": lay.bind(id) }
						break
			return out
	return { "prompt": "TOUCH THE SHRINE", "use": click }


static func _inside(r: Array, pos: Vector3) -> bool:
	return pos.x > float(r[0]) and pos.x < float(r[2]) and pos.z > float(r[1]) and pos.z < float(r[3])


func read(line: String) -> void:
	if dialogue and dialogue.line != line:
		dialogue.play(line)
	events.append({ "kind": "read", "line": line })


func click() -> void:
	_sound("shrine_click", _dial())
	events.append({ "kind": "click" })


func strike(pos: Vector3, facing: float) -> bool:
	if vines.is_empty() or vines.open or vines_cleared:
		return false
	var r: Array = vines.rect
	var mid := Vector2((float(r[0]) + float(r[2])) / 2.0, (float(r[1]) + float(r[3])) / 2.0)
	var to := mid - Vector2(pos.x, pos.z)
	if Quests._to_rect(r, pos) > CUT_REACH or (to.length() > 0.3 and to.normalized().dot(Vector2(sin(facing), cos(facing))) < 0.3):
		return false
	cuts += 1
	var at := Vector3(mid.x, 1.2, mid.y)
	if cuts >= CUTS:
		vines_cleared = true
		_sound("vines_fall", at)
		var vn: Node = (vines.node as Node).get_node_or_null("Vines") if vines.has("node") else null
		if vn:
			(vn as Node3D).visible = false
		events.append({ "kind": "vines", "at": at, "shake": 0.15 })
	else:
		_sound("vine_cut", at)
		events.append({ "kind": "vines_cut", "at": at })
	return true


func open_shed() -> void:
	if not vines_cleared or vines.open:
		return
	_sound("door_open", Gates.mid(vines, 1.2))
	gates.open(vines)
	events.append({ "kind": "shed_open" })


func take_cell() -> void:
	if cell_taken:
		return
	cell_taken = true
	has_cell = true
	_sound("cell_take", data.shed.cell)
	if look:
		look.cell_taken()
	events.append({ "kind": "cell", "popup": "A STRANGE OBJECT", "color": Hud.HOLY })


func place_cell() -> void:
	if not has_cell or state != "dormant":
		return
	has_cell = false
	state = "powered"
	got = 0
	_say(LINES.powered, _sound("shrine_power", _dial()))
	if look:
		look.power_on(order)
	events.append({ "kind": "powered" })


func ring(sym: String) -> void:
	if float(_bell_t.get(sym, 0.0)) > 0.0:
		return
	_bell_t[sym] = RING_EVERY
	var b: Dictionary = data.bells[sym]
	_sound(BELL_CUES[sym], b.ring)
	if look:
		look.ring(sym)
	events.append({ "kind": "bell", "symbol": sym })
	if state != "powered":
		return
	if order[got] == sym:
		got += 1
		var n := got
		_after(ANSWER_AFTER, func() -> void:
			_sound("shrine_answer", _dial())
			if look:
				look.answered(n))
		events.append({ "kind": "answer", "n": got })
		if got == order.size():
			state = "waking"
			var from: Vector3 = b.ring
			_after(ANSWER_AFTER * 0.6, func() -> void:
				_sound("shrine_arc", from)
				if look:
					look.arc(from, _dial(), ARC_T)
				_after(ARC_T, wake))
			events.append({ "kind": "arc" })
	else:
		got = 0
		_after(ANSWER_AFTER, func() -> void:
			_sound("shrine_wrong", _dial())
			if look:
				look.answered(0))
		events.append({ "kind": "wrong" })


func wake() -> void:
	state = "awake"
	got = order.size()
	has_cell = false
	cell_taken = true
	_say(LINES.awake, _sound("shrine_wake", _dial()))
	if look:
		look.wake(order)
	events.append({ "kind": "awake", "popup": "THE SHRINE AWAKENS", "color": Hud.HOLY, "shake": 0.3 })


func lay(id: String) -> void:
	if offerings == null or not offerings.carried().has(id):
		return
	offerings.lay(id)
	placed = id
	_sound("shrine_click", _dial())
	if look:
		look.laid()
	events.append({ "kind": "laid", "id": id })


func begin(held: Array) -> void:
	offer = Buffs.offer(held, 2, roll)
	if placed != "" and not held.has(placed):
		offer = [placed]
	placed = ""
	if offer.is_empty() or use_t >= 0.0:
		return
	bought += 1
	bought_round = round
	use_t = 0.0
	picked = ""
	shown = []
	for i in offer.size():
		shown.append(Buffs.LIST.keys()[i])
	_tick = [0.0, 0.0]
	_sound("shrine_whirr", _dial())
	if look:
		look.use_start()
	events.append({ "kind": "use" })


func choosing() -> bool:
	return use_t >= float(SETTLE[mini(offer.size(), SETTLE.size()) - 1]) and picked == ""


func choose(i: int) -> void:
	if not choosing() or i < 0 or i >= offer.size():
		return
	picked = offer[i]
	var engulf := _sound("buff_engulf", _dial())
	if bought == 1:
		_say(LINES.gift, maxf(engulf, ENGULF_T))
	if look:
		look.engulf()
	var buff: Dictionary = Buffs.LIST[picked]
	events.append({ "kind": "chosen", "id": picked, "popup": String(buff.name).to_upper(), "big": true, "color": Color(String(buff.color)), "shake": 0.35 })
	_after(ENGULF_T, func() -> void:
		use_t = -1.0
		offer = []
		if look:
			look.use_end()
		events.append({ "kind": "done" }))


func cancel() -> void:
	if use_t < 0.0:
		return
	use_t = -1.0
	offer = []
	picked = ""
	if look:
		look.use_end()


func cards() -> Array:
	var out: Array = []
	for i in offer.size():
		var at: float = SETTLE[i]
		out.append({ "id": shown[i], "settled": use_t >= at, "k": clampf(use_t / at, 0.0, 1.0), "picked": picked == offer[i] })
	return out


func _using(dt: float) -> void:
	use_t += dt
	var ids: Array = Buffs.LIST.keys()
	for i in offer.size():
		var at: float = SETTLE[i]
		if use_t >= at:
			if shown[i] != offer[i]:
				shown[i] = offer[i]
				_sound("glyph_settle", _dial())
			continue
		_tick[i] -= dt
		if _tick[i] <= 0.0:
			var k := use_t / at
			_tick[i] = lerpf(0.05, 0.3, k * k)
			var next: String = shown[i]
			while next == shown[i]:
				next = ids[mini(int(float(roll.call()) * ids.size()), ids.size() - 1)]
			shown[i] = next
			if i == 0:
				_sound("glyph_tick", _dial())


func notice(pos: Vector3) -> void:
	if state != "awake" or said.has(LINES.near) or _to_say > 0 or use_t >= 0.0 or (dialogue and dialogue.line != ""):
		return
	var sh: Dictionary = data.get("shrine", {})
	if not sh.is_empty() and Quests._to_rect(sh.rect, pos) < NOTICE:
		_say(LINES.near, 0.0, 0.0)


func _say(id: String, after: float, gap := SAY_GAP) -> void:
	if said.has(id):
		return
	said[id] = true
	events.append({ "kind": "say", "line": id })
	_to_say += 1
	_after(clampf(after, gap, maxf(gap, SAY_MAX)), func() -> void:
		_to_say -= 1
		if dialogue:
			dialogue.play(id))


func _dial() -> Vector3:
	return data.get("shrine", {}).get("dial", Vector3.ZERO)


func _sound(cue: String, at: Vector3) -> float:
	var p: AudioStreamPlayer3D = sfx.play(cue, at) if sfx else null
	return p.stream.get_length() if p and p.stream else 0.0


func _after(t: float, f: Callable) -> void:
	_then.append([t, f])
