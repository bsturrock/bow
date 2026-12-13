class_name Odditron
extends Node

const REACH := 1.0
const CRANK_T := 7.0
const EBB := 0.04
const FLOW_T := 2.4
const TAKE_T := 0.8
const WORK_T := 3.6
const RETURN_T := 0.45
const PRICE := 5000
const STEP := 3000
const MAX_PERKS := 3
const STARVED := 0.3
const STARVE_EVERY := 2.5

var data := {}
var sfx: Sfx
var look: OdditronLook
var state := "dormant"
var has_handle := false
var handle_taken := false
var fitted := false
var charge := 0.0
var cranking := false
var use := ""
var era: EraWorld
var use_t := 0.0
var perk := ""
var shown := ""
var upgrade := false
var reel: Array = []
var bought := 0
var weapon := "bow"
var held: Dictionary = {}
var pool: Array = []
var events: Array = []
var roll: Callable = randf
var _tick := 0.0
var _then: Array = []
var _ratchet := 0.0
var powered := true
var handle_reachable: Callable = func() -> bool: return true
var _starve_t := 0.0
const NOTES := [1.0, 9.0 / 8.0, 5.0 / 4.0, 3.0 / 2.0, 5.0 / 3.0, 2.0]
const READY_T := 40.0
var order: Array = []
var played: Array = []


func setup(quest: Dictionary, sfx_: Sfx, seed_ := -1) -> Odditron:
	data = quest.get("odditron", {})
	sfx = sfx_
	var rng := RandomNumberGenerator.new()
	if seed_ >= 0:
		rng.seed = seed_
	else:
		rng.randomize()
	var notes: Array = range(NOTES.size())
	for i in range(notes.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: Variant = notes[i]
		notes[i] = notes[j]
		notes[j] = t
	order = notes.slice(0, 3)
	return self


func at_keys(pos: Vector3) -> bool:
	var og: Dictionary = data.get("organ", {})
	return og.has("keys_use") and Quests._to_rect(og.keys_use, pos) <= 0.0


func play(i: int) -> void:
	if state != "ready" or i < 0 or i >= NOTES.size():
		return
	_note(i)
	events.append({ "kind": "note", "i": i })
	if look:
		look.note(i)
	played.append(i)
	if played.size() < order.size():
		return
	if played != order:
		played.clear()
		state = "charging"
		charge = 0.0
		_sound("shrine_wrong", data.organ.light)
		_sound("organ_dead", data.organ.light)
		if look:
			look.charge = 0.0
			look.waiting = false
			look.sour()
		events.append({ "kind": "sour", "shake": 0.2 })
		return
	played.clear()
	state = "flowing"
	if look:
		look.waiting = false
	_after(0.45, func() -> void:
		_sound("organ_chord", data.organ.light)
		if look:
			look.flow(FLOW_T))
	events.append({ "kind": "charged", "shake": 0.25 })
	_after(FLOW_T + 0.45, wake)


func _note(i: int) -> void:
	var p: AudioStreamPlayer3D = sfx.play("organ_note", data.organ.light) if sfx else null
	if p:
		p.pitch_scale = NOTES[i]


func play_hymn() -> void:
	for i: int in order:
		play(i)


func _process(dt: float) -> void:
	for i in range(_then.size() - 1, -1, -1):
		_then[i][0] -= dt
		if _then[i][0] <= 0.0:
			var f: Callable = _then[i][1]
			_then.remove_at(i)
			f.call()
	if use != "":
		_using(dt)


static func price(n: int) -> int:
	return PRICE + STEP * n


static func open_perks(bow: Dictionary) -> Array:
	if (bow.get("perks", []) as Array).size() >= MAX_PERKS:
		return []
	return Bow.PERKS.keys().filter(func(id: String) -> bool:
		return Bow.can_upgrade(bow, id) or (not Bow.has_perk(bow, id) and Bow.conflict_with(bow, id) == "" and Bow.needs_met(bow, id)))


static func pick(open: Array, r: float, bow: Dictionary = {}) -> String:
	var total := 0.0
	for id: String in open:
		total += weight(id, bow)
	var x := r * total
	for id: String in open:
		x -= weight(id, bow)
		if x < 0.0:
			return id
	return open[-1]


static func weight(id: String, bow: Dictionary) -> float:
	if not Bow.PERKS.has(id):
		return 1.0
	if Bow.can_upgrade(bow, id) and Bow.PERKS[id].get("excl", "") == "element":
		var all := 0.0
		for el: String in Bow.elements():
			all += float(Bow.PERKS[el].get("weight", 1.0))
		return all
	return float(Bow.PERKS[id].get("weight", 1.0))


static func gift_info(id: String) -> Dictionary:
	return Bow.PERKS[id] if Bow.PERKS.has(id) else Melee.gift(id)


static func gifts(kind: String, w: Dictionary) -> Array:
	return open_perks(w) if kind == "bow" else Melee.open_gifts(w)


func cost(kind: String, w: Dictionary) -> int:
	return price(bought) if kind == "bow" else Melee.offer_price(w)


static func offered_name(kind: String, w: Dictionary) -> String:
	return "THE BOW" if kind == "bow" else Melee.the(w)


func near(pos: Vector3, kind: String, w: Dictionary, can_swap := true) -> Dictionary:
	if data.is_empty():
		return {}
	if state == "ready" and at_keys(pos):
		return { "prompt": "PLAY THE ORGAN", "use": func() -> void: events.append({ "kind": "keys" }) }
	var h: Dictionary = data.get("handle", {})
	if not h.is_empty() and not handle_taken and Quests._to_rect(h.rect, pos) < REACH and handle_reachable.call():
		return { "prompt": "TAKE THE IRON HANDLE", "use": take_handle }
	var og: Dictionary = data.get("organ", {})
	if not og.is_empty() and Quests._to_rect(og.crank_use, pos) < REACH:
		if not fitted:
			if has_handle:
				return { "prompt": "FIT THE HANDLE", "use": fit }
			return { "prompt": "TRY THE ORGAN", "use": organ_dead }
		if state == "charging" or state == "ready":
			return { "prompt": "HOLD E   TURN THE CRANK", "hold": true }
	elif not og.is_empty() and Quests._to_rect(og.rect, pos) < REACH:
		if not fitted:
			return { "prompt": "TRY THE ORGAN", "use": organ_dead }
	if Quests._to_rect(data.rect, pos) >= REACH or (use == "" and not EraWorld.shows(era, Era.PRESENT, data.at)):
		return {}
	match use:
		"take", "work", "back":
			return {}
		"ready":
			return { "prompt": "TAKE " + offered_name(weapon, held), "use": take_back }
	if state != "awake" or gifts(kind, w).is_empty() or (kind != "bow" and not can_swap):
		return { "prompt": "TOUCH THE RELIC", "use": click }
	return { "prompt": "OFFER " + offered_name(kind, w), "cost": cost(kind, w), "use": begin.bind(kind, w) }


func click() -> void:
	_sound("odd_dead", data.get("cradle", Vector3.ZERO))
	events.append({ "kind": "click" })


func organ_dead() -> void:
	_sound("organ_dead", data.organ.light)
	events.append({ "kind": "organ_dead" })


func take_handle() -> void:
	if handle_taken:
		return
	handle_taken = true
	has_handle = true
	_sound("key_pickup", data.handle.at)
	if look:
		look.handle_taken()
	events.append({ "kind": "handle" })


func fit() -> void:
	if not has_handle or fitted:
		return
	has_handle = false
	fitted = true
	state = "charging"
	_sound("key_unlock", data.organ.spindle)
	if look:
		look.fitted()
	events.append({ "kind": "fitted" })


func crank(dt: float, held: bool) -> void:
	cranking = held and (state == "charging" or state == "ready")
	if state == "ready":
		charge = minf(1.0, charge + dt / CRANK_T) if cranking else charge - dt / READY_T
		if cranking:
			_ratchet -= dt
			if _ratchet <= 0.0:
				_ratchet = 0.32
				_sound("crank_turn", data.organ.spindle)
		if charge <= 0.0:
			charge = 0.0
			state = "charging"
			played.clear()
			_sound("organ_dead", data.organ.light)
			events.append({ "kind": "ebbed" })
		if look:
			look.charge = charge
			look.cranking = cranking
			look.waiting = state == "ready"
		return
	if state != "charging":
		return
	_starve_t -= dt
	if cranking:
		var top := 1.0 if powered else STARVED
		charge = minf(top, charge + dt / CRANK_T)
		if charge >= top and not powered and _starve_t <= 0.0:
			_starve_t = STARVE_EVERY
			_sound("organ_dead", data.organ.light)
			events.append({ "kind": "starved" })
		_ratchet -= dt
		if _ratchet <= 0.0:
			_ratchet = 0.32
			_sound("crank_turn", data.organ.spindle)
	else:
		charge = maxf(0.0, charge - EBB * dt)
	if look:
		look.charge = charge
		look.cranking = cranking
	if charge >= 1.0:
		charge = 1.0
		state = "ready"
		played.clear()
		_note(0)
		if look:
			look.waiting = true
		events.append({ "kind": "organ_ready" })


func wake() -> void:
	state = "awake"
	charge = 1.0
	fitted = true
	handle_taken = true
	has_handle = false
	_sound("odd_wake", data.cradle)
	if look:
		look.wake()
	events.append({ "kind": "awake", "shake": 0.3 })


func begin(kind: String, w: Dictionary) -> void:
	if use != "" or state != "awake":
		return
	var open := gifts(kind, w)
	if open.is_empty():
		return
	weapon = kind
	held = w
	perk = pick(open, float(roll.call()), w)
	reel = open
	pool = Bow.PERKS.keys() if kind == "bow" else Melee.pool(w)
	upgrade = kind == "bow" and Bow.has_perk(w, perk)
	shown = ""
	if kind == "bow":
		bought += 1
	else:
		w.offered = int(w.get("offered", 0)) + 1
	use = "take"
	use_t = 0.0
	_sound("odd_take", data.float)
	if look:
		look.take()
	events.append({ "kind": "take" })


func take_back() -> void:
	if use != "ready":
		return
	use = "back"
	use_t = 0.0
	_sound("odd_take", data.float)
	if look:
		look.give_back()


func _using(dt: float) -> void:
	use_t += dt
	match use:
		"take":
			if use_t >= TAKE_T:
				use = "work"
				use_t = 0.0
				_tick = 0.0
				_sound("odd_work", data.orb)
				if look:
					look.work()
		"work":
			var k := use_t / WORK_T
			if k >= 1.0:
				use = "ready"
				shown = perk
				_sound("odd_ready", data.float)
				if look:
					look.landed(String(gift_info(perk).color))
				events.append({ "kind": "granted", "id": perk, "upgrade": upgrade, "weapon": weapon, "shake": 0.3 })
				events.append({ "kind": "ready" })
				return
			_tick -= dt
			if _tick <= 0.0:
				_tick = lerpf(0.06, 0.34, k * k)
				var ids: Array = reel if reel.size() > 1 else pool
				var next := shown
				for _try in 8:
					next = ids[mini(int(float(roll.call()) * ids.size()), ids.size() - 1)]
					if next != shown:
						break
				shown = next
				_sound("glyph_tick", data.orb)
				if look:
					look.flicker(String(gift_info(shown).color))
		"back":
			if use_t >= RETURN_T:
				use = ""
				shown = ""
				events.append({ "kind": "returned", "weapon": weapon })
				if look:
					look.returned()


func showing() -> Dictionary:
	if shown == "" or not (use in ["work", "ready"]):
		return {}
	var p: Dictionary = gift_info(shown)
	if use == "ready" and upgrade:
		return { "text": String(p.name) + " +", "color": Color(String(p.color)), "settled": true,
			"desc": String(p.plus_desc) if p.has("plus_desc") else
				"Stronger: its effects take far more often (%d%% / %d%%)." % [roundi(Effects.MAJOR_PLUS * 100.0), roundi(Effects.MINOR_PLUS * 100.0)] }
	return { "text": String(p.name), "color": Color(String(p.color)), "settled": use == "ready", "desc": String(p.desc) if use == "ready" else "" }


func cancel() -> void:
	if use == "":
		return
	if use in ["take", "work"]:
		events.append({ "kind": "granted", "id": perk, "upgrade": upgrade, "weapon": weapon, "shake": 0.3 })
	use = ""
	shown = ""
	events.append({ "kind": "returned", "weapon": weapon })
	if look:
		look.returned()


func _sound(cue: String, at: Vector3) -> float:
	var p: AudioStreamPlayer3D = sfx.play(cue, at) if sfx else null
	return p.stream.get_length() if p and p.stream else 0.0


func _after(t: float, f: Callable) -> void:
	_then.append([t, f])
