class_name Odditron
extends Node
## The Odditron on the chapel's high altar (user, 2026-12-02): an alien machine the monks took in and dressed as
## a relic. It takes the weapon in his hands (the bow only, for now: user) and gives it a power at random, a
## bow perk it doesn't have yet (Bow.PERKS), for points, dearer each time.
##
## It's dead to begin with: E at it only gets a dry click. Its power is the organ beside it: the organ's crank
## handle is gone: Father Aldric threw it in the floodgate pond (his journal: "in the water, where the wheel drinks"). Fitted back in its socket, the
## crank is turned by holding E (HOLD: the organ's pipes fill with light; let go and it ebbs, slowly), and at
## full charge the organ is ready to be played (the hymn, below), and played right the light runs along the
## channel in the floor to the altar, and it wakes.
## But the pipes only fill a third of the way till the Weir Mill's running and its power comes along the cable
## to the organ (Mill; `powered`, which Game sets).
## Awake, E with the bow in hand (Game takes the price): the bow leaves his hands and hangs over the altar, the
## machine works on it while the perks cycle over it (he fights on with the machete), it lands on one, and E
## takes the bow back with its new power.
##
## Game asks near() what E does where he stands ({ prompt, use?, cost?, hold? }), calls crank() each frame with
## whether E is held there, and reads `events` ({ kind }: "click", "handle", "fitted", "charged", "awake",
## "take", "granted", "ready", "returned") each frame, then clears them. `look` (null in tests) shows it all.

const REACH := 1.0              # m: right up to a thing (user: no hand-holding)
const CRANK_T := 7.0            # s of cranking from empty to full
const EBB := 0.04               # of the charge a second, let go
const FLOW_T := 2.4             # s: the light running from the organ to the altar
const TAKE_T := 0.8             # s: the bow flying from his hands to over the altar
const WORK_T := 3.6             # s: the machine at work, the perks cycling over it
const RETURN_T := 0.45          # s: back to his hands
const PRICE := 5000             # the first power; each after it dearer by STEP (user, 2026-12-03: "pack a punch
const STEP := 3000              # cost needs to go up"; was 2500 + 1500): 5000, 8000, 11000
const MAX_PERKS := 3            # powers a bow can hold (user)
## Now and then it takes the bow's element and gives another in its place (user, 2026-12-02: "RIME -> ACID",
## rare): a power still bought, the bow's count the same.
const SWAP_CHANCE := 1.0 / 6.0
## Without the mill's power (Mill: user, 2026-12-03, its next step) the crank fills the pipes this far and no
## farther: they flicker, wheeze and won't hold more.
const STARVED := 0.3
const STARVE_EVERY := 2.5       # s between its wheezes, cranked against the limit

var data := {}                  # MapBuilder.quest.odditron
var sfx: Sfx                    # null: no sounds (tests)
var look: OdditronLook          # null: nothing shown (tests)
var state := "dormant"          # dormant | charging (the handle in) | ready (full: play it) | flowing | awake
var has_handle := false         # he's carrying it
var handle_taken := false
var fitted := false
var charge := 0.0               # 0..1, the organ's
var cranking := false           # turning it this frame
var use := ""                   # "" | take | work | ready | back: the bow's trip through the machine
var use_t := 0.0
var perk := ""                  # what the machine is giving it (the roll's landing)
var shown := ""                 # what it shows now, cycling
var swap_from := ""             # the element it's taking away for `perk` ("": a new power, no swap)
var bought := 0
var events: Array = []
var roll: Callable = randf      # the dice (tests load them)
var _tick := 0.0
var _then: Array = []           # [s, Callable]
var _ratchet := 0.0             # s to the crank's next click
var powered := true             # the mill's running (Game sets it from Mill; tests leave it on)
var handle_reachable: Callable = func() -> bool: return true   # Game: the pond it's in has drained (Mill.drained)
var _starve_t := 0.0
## The hymn (user, 2026-12-03): cranked full, the organ's ready; its keyboard is played (E at it opens the
## keys: Game, HUD), six keys on a pentatonic scale (NOTES), and the hymn is three of them in order, read from
## the chapel's three windows door end to altar, each window's glass showing a rank of pipes long to short with
## its note's pipe in gold (OdditronLook). `order`: random each game. The right three: the light runs and it
## wakes. Three played and not the hymn: it sounds sour and the charge is gone (crank again). Judged after the
## three, not note by note, so it can't be found a key at a time; no zombies for it (user, 2026-12-03: not "a
## zombie farming strat"). Ready, the charge ebbs on its own (READY_T); cranking keeps it up.
const NOTES := [1.0, 9.0 / 8.0, 5.0 / 4.0, 3.0 / 2.0, 5.0 / 3.0, 2.0]   # C D E G A C': pitch against the take's
const READY_T := 40.0           # s for a full, ready charge to run out uncranked
var order: Array = []           # the windows' notes (indices into NOTES), door end to altar
var played: Array = []          # the keys played this charge, up to three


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


## Whether he's at the keyboard (in front of it, past the crank).
func at_keys(pos: Vector3) -> bool:
	var og: Dictionary = data.get("organ", {})
	return og.has("keys_use") and Quests._to_rect(og.keys_use, pos) <= 0.0


## Key `i` (0..5, low to high) pressed: its note, and the hymn checked.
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
		# not the hymn: sour, and the charge gone
		played.clear()
		state = "charging"
		charge = 0.0
		_sound("shrine_wrong", data.organ.light)
		_sound("organ_dead", data.organ.light)
		if look:
			look.charge = 0.0
			look.waiting = false
			look.sour()
		events.append({ "kind": "sour" })
		return
	played.clear()
	state = "flowing"
	if look:
		look.waiting = false
	_after(0.45, func() -> void:
		_sound("organ_chord", data.organ.light)
		if look:
			look.flow(FLOW_T))
	events.append({ "kind": "charged" })
	_after(FLOW_T + 0.45, wake)


## Note `i` on the organ.
func _note(i: int) -> void:
	var p: AudioStreamPlayer3D = sfx.play("organ_note", data.organ.light) if sfx else null
	if p:
		p.pitch_scale = NOTES[i]


## The hymn played for him (debug, demos, tests): from ready, the three right keys.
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


## The perks a bow could still be given: not held, and not one its held perks rule out (EMBER and RIME).
static func open_perks(bow: Dictionary) -> Array:
	if (bow.get("perks", []) as Array).size() >= MAX_PERKS:
		return []
	return Bow.PERKS.keys().filter(func(id: String) -> bool: return not Bow.has_perk(bow, id) and Bow.conflict_with(bow, id) == "")


## One of `open` for a roll r (0..1), by each perk's `weight` (1 unless set: RIFT is rare, user).
static func pick(open: Array, r: float) -> String:
	var total := 0.0
	for id: String in open:
		total += float(Bow.PERKS[id].get("weight", 1.0))
	var x := r * total
	for id: String in open:
		x -= float(Bow.PERKS[id].get("weight", 1.0))
		if x < 0.0:
			return id
	return open[-1]


## What E does where he stands: { prompt, use: Callable, cost? } or { prompt, hold: true } at the crank, or {}.
## `weapon`: what's in his hands; `bow`: the bow (for what it can still be given).
func near(pos: Vector3, weapon: String, bow: Dictionary) -> Dictionary:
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
	if Quests._to_rect(data.rect, pos) >= REACH:
		return {}
	match use:
		"take", "work", "back":
			return {}
		"ready":
			return { "prompt": "TAKE THE BOW", "use": take_back }
	if state != "awake":
		return { "prompt": "TOUCH THE RELIC", "use": click }
	if weapon != "bow":
		return { "prompt": "IT WANTS THE BOW", "use": click }   # only the bow for now (user)
	if open_perks(bow).is_empty():
		return { "prompt": "IT HAS NOTHING MORE TO GIVE", "use": click }
	return { "prompt": "OFFER THE BOW", "cost": price(bought), "use": begin.bind(bow) }


## Dead (or turned away): a dry click from somewhere inside it.
func click() -> void:
	_sound("odd_dead", data.get("cradle", Vector3.ZERO))
	events.append({ "kind": "click" })


## The organ without its handle: a few dead keys, a wheeze.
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


## Each frame: `held` is E held at the crank. Turning, the charge climbs; let go, it ebbs. Full, it's done.
## Unpowered (the mill's still) it climbs to STARVED and no higher.
func crank(dt: float, held: bool) -> void:
	cranking = held and (state == "charging" or state == "ready")
	if state == "ready":   # full: it holds a while, ebbing, cranking keeps it up; run out, crank again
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
		# full: the organ's ready to be played (a low C off it, and the keys light: OdditronLook)
		charge = 1.0
		state = "ready"
		played.clear()
		_note(0)
		if look:
			look.waiting = true
		events.append({ "kind": "organ_ready" })


## The light's reached the altar (or straight there, from the debug panel): awake.
func wake() -> void:
	state = "awake"
	charge = 1.0
	fitted = true
	handle_taken = true
	has_handle = false
	_sound("odd_wake", data.cradle)
	if look:
		look.wake()
	events.append({ "kind": "awake" })


## E with the bow, awake (Game has taken the price): the bow leaves him for the machine.
func begin(bow: Dictionary) -> void:
	if use != "" or state != "awake":
		return
	var open := open_perks(bow)
	if open.is_empty():
		return
	var el := Bow.element_of(bow)
	swap_from = ""
	if el != "" and float(roll.call()) < SWAP_CHANCE:
		var others := Bow.elements().filter(func(id: String) -> bool: return id != el)
		perk = others[mini(int(float(roll.call()) * others.size()), others.size() - 1)]
		swap_from = el
	else:
		perk = pick(open, float(roll.call()))
	shown = ""
	bought += 1
	use = "take"
	use_t = 0.0
	_sound("odd_take", data.float)
	if look:
		look.take()
	events.append({ "kind": "take" })


## E at it once it's done: the bow back in his hands, its power with it.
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
					look.landed(String(Bow.PERKS[perk].color))
				events.append({ "kind": "granted", "id": perk, "from": swap_from })
				events.append({ "kind": "ready" })
				return
			_tick -= dt
			if _tick <= 0.0:
				_tick = lerpf(0.06, 0.34, k * k)
				# a swap only ever turns over the elements
				var ids: Array = Bow.elements() if swap_from != "" else Bow.PERKS.keys()
				var next := shown
				for _try in 8:
					next = ids[mini(int(float(roll.call()) * ids.size()), ids.size() - 1)]
					if next != shown:
						break
				shown = next
				_sound("glyph_tick", data.orb)
				if look:
					look.flicker(String(Bow.PERKS[shown].color))
		"back":
			if use_t >= RETURN_T:
				use = ""
				shown = ""
				events.append({ "kind": "returned" })
				if look:
					look.returned()


## What the HUD shows over the work: the perk cycling, then landed. {} when nothing's on.
func showing() -> Dictionary:
	if shown == "" or not (use in ["work", "ready"]):
		return {}
	var p: Dictionary = Bow.PERKS[shown]
	if use == "ready" and swap_from != "":
		return { "text": "%s  →  %s" % [Bow.PERKS[swap_from].name, p.name], "color": Color(String(p.color)), "settled": true,
			"desc": String(p.desc) }
	return { "text": String(p.name), "color": Color(String(p.color)), "settled": use == "ready", "desc": String(p.desc) if use == "ready" else "" }


## He fell with the bow in it: it comes straight back (Game calls this; the power stays given).
func cancel() -> void:
	if use == "":
		return
	if use in ["take", "work"]:
		events.append({ "kind": "granted", "id": perk, "from": swap_from })
	use = ""
	shown = ""
	events.append({ "kind": "returned" })
	if look:
		look.returned()


func _sound(cue: String, at: Vector3) -> float:
	var p: AudioStreamPlayer3D = sfx.play(cue, at) if sfx else null
	return p.stream.get_length() if p and p.stream else 0.0


func _after(t: float, f: Callable) -> void:
	_then.append([t, f])
