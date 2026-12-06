class_name Shrine
extends Node
## The shrine in the orchard and its quest. Dormant, E at it only clicks. Its heart, the power cell, is in the groundskeeper's shed in the graveyard, its door choked with vines the
## machete cuts away (`strike`); then E opens the door. Put back, the candles light, the wheel turns and three symbols light in a random order: the bells' (the sun the church's, the
## water the lake's, the earth the graveyard's). Rung in that order, each answers from the shrine; a wrong one answers discordant and starts it over. The third sends its energy
## arcing to the shrine, which wakes. Then E there, for points (each gift dearer: Buffs.price): he's held, two cards cycle and settle on two buffs he doesn't hold; he picks one, and
## the light takes him. The two monks' journals (by the shrine, in the vestry) play their lines; the Ranger has his say (LINES) as the heart goes in, when the bells' energy wakes it,
## coming up to it awake, and after the first gift.
##
## Game asks near what E does where he stands ({ prompt, use, cost? }), calls strike on machete blows, calls notice each frame with where he is, and reads `events` ({ kind }:
## "click", "cell", "powered", "answer", "wrong", "arc", "awake", "use", "chosen", "done", "vines_cut", "vines") each frame, then clears them. `look` (null in tests) does the
## showing.

const REACH := 1.0              # m: right up to a thing
const CUT_REACH := 1.8          # m from the vines a machete blow lands
const CUTS := 3                 # blows through the vines
const RING_EVERY := 1.6         # s: a bell can't be rung faster than this
const ANSWER_AFTER := 1.2       # s: the shrine answers a bell this long after it's rung, far off
const ARC_T := 3.4              # s: the third bell's energy in flight to the shrine
const SETTLE := [1.6, 2.3]      # s into a use: the cards land, one after the other
const ENGULF_T := 1.2           # s of light round him once he's chosen
const BELL_CUES := { "sun": "bell_sun", "water": "bell_water", "earth": "bell_earth" }
const SAY_GAP := 1.0            # s: the least a line waits after the sound it follows starts (as Quests)
const SAY_MAX := 2.0            # s: and the most (its long sounds, the power and the waking, 6 and 8 s, held the lines back too long)
const NOTICE := 4.0             # m from the awake shrine he has his say about it, the first time
const LINES := { "powered": "shrine_heart", "awake": "shrine_bells", "near": "shrine_awake", "gift": "shrine_first_buff" }

var data := {}                  # MapBuilder.quest's shrine, shed, bells, journals
var gates: Gates
var dialogue: Dialogue          # null: no lines (tests)
var sfx: Sfx                    # null: no sounds (tests)
var look: ShrineLook            # null: nothing shown (tests)
var vines := {}                 # the shed doorway's gate
var state := "dormant"          # dormant | powered | waking (the energy in flight) | awake
var order: Array = []           # the symbols in the shrine's order (random each game)
var got := 0                    # how many rung right so far
var has_cell := false           # he's carrying it
var cell_taken := false
var cuts := 0
var vines_cleared := false      # cut through: the shed's door shows, and E opens it
var bought := 0                 # gifts given: the price climbs
var round := 0                  # the wave now (Game sets it)
var bought_round := -1          # the wave of the last gift: one a round
var use_t := -1.0               # s into a use, -1 none
var offer: Array = []           # the buffs on the cards
var shown: Array = []           # what each card shows now (cycling until it settles)
var picked := ""
var events: Array = []
var _bell_t := {}               # symbol -> s until it rings again
var _tick := [0.0, 0.0]
var _then: Array = []           # [s, Callable]
var roll: Callable = randf      # the dice (tests load them)
var offerings: Offerings        # what he can lay on it (null: none)
var placed := ""                # the gift an offering laid on it calls (Offerings): the next judgement offers it alone
var said := {}                  # line id -> true: each said once
var _to_say := 0                # lines waiting for their sound to end


## `quest` as MapBuilder.quest has it; Gates already set up. `seed_`: the order (random when < 0).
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
	var id := int(quest.get("shed", {}).get("door", -1))
	for g: Dictionary in gates.list:
		if int(g.id) == id:
			vines = g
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


## What E does where the hunter stands: { prompt, use: Callable, cost? (points it takes first) } or {}.
## `held`: the buffs he has (none left to give, the shrine has nothing to offer).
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
			# E always stands in judgement (two cards, user 2026-12-06); an offering carried is laid by F, its own
			# choice: the next judgement then offers its gift alone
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


## A monk's journal: his line (again, if he reads it again, but not over itself).
func read(line: String) -> void:
	if dialogue and dialogue.line != line:
		dialogue.play(line)
	events.append({ "kind": "read", "line": line })


## Dormant (or waiting on its bells): a faint mechanical click, and nothing.
func click() -> void:
	_sound("shrine_click", _dial())
	events.append({ "kind": "click" })


## A machete blow from `pos`, facing `facing` (rad): into the vines, if it reaches them. True if it did.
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
		events.append({ "kind": "vines", "at": at })
	else:
		_sound("vine_cut", at)
		events.append({ "kind": "vines_cut", "at": at })
	return true


## The shed's door, clear of its vines: it creaks open and drops like the others.
func open_shed() -> void:
	if not vines_cleared or vines.open:
		return
	var r: Array = vines.rect
	_sound("door_open", Vector3((float(r[0]) + float(r[2])) / 2.0, 1.2, (float(r[1]) + float(r[3])) / 2.0))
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
	events.append({ "kind": "cell" })


## The heart back in its socket: the candles light, the wheel turns, the symbols light in their order.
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


## A bell rung. Powered, the shrine answers it from afar: right, its symbol stays lit; wrong, a discord and
## the order starts over. The third right one sends its energy to the shrine.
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


## The energy's come: awake (or straight there, from the debug panel).
func wake() -> void:
	state = "awake"
	got = order.size()
	has_cell = false
	cell_taken = true
	_say(LINES.awake, _sound("shrine_wake", _dial()))
	if look:
		look.wake(order)
	events.append({ "kind": "awake" })


## An offering laid on it: the next judgement offers its gift alone.
func lay(id: String) -> void:
	if offerings == null or not offerings.carried().has(id):
		return
	offerings.lay(id)
	placed = id
	_sound("shrine_click", _dial())
	if look:
		look.laid()
	events.append({ "kind": "laid", "id": id })


## E at the awake shrine (Game has taken the price): he's held; the cards cycle and settle on what's on offer
## (the offering's gift alone, if one's been laid).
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


## Whether the cards have landed and he can choose.
func choosing() -> bool:
	return use_t >= float(SETTLE[mini(offer.size(), SETTLE.size()) - 1]) and picked == ""


## Card i picked: the light takes him (Game grants it on "chosen", lets him go on "done").
func choose(i: int) -> void:
	if not choosing() or i < 0 or i >= offer.size():
		return
	picked = offer[i]
	var engulf := _sound("buff_engulf", _dial())
	if bought == 1:
		_say(LINES.gift, maxf(engulf, ENGULF_T))
	if look:
		look.engulf()
	events.append({ "kind": "chosen", "id": picked })
	_after(ENGULF_T, func() -> void:
		use_t = -1.0
		offer = []
		if look:
			look.use_end()
		events.append({ "kind": "done" }))


## He fell mid-use: it's over (the price stays paid).
func cancel() -> void:
	if use_t < 0.0:
		return
	use_t = -1.0
	offer = []
	picked = ""
	if look:
		look.use_end()


## The cards: [{ id: shown now, settled, k: 0..1 to its landing }].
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


## He's at `pos`: coming up to the shrine awake the first time (and nothing else being said), he has his say.
func notice(pos: Vector3) -> void:
	if state != "awake" or said.has(LINES.near) or _to_say > 0 or use_t >= 0.0 or (dialogue and dialogue.line != ""):
		return
	var sh: Dictionary = data.get("shrine", {})
	if not sh.is_empty() and Quests._to_rect(sh.rect, pos) < NOTICE:
		_say(LINES.near, 0.0, 0.0)


## Say line `id` once a sound `after` s long is over, and `gap` at least from now; never twice.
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
