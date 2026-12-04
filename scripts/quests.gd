class_name Quests
extends Node
## The village's first quest (user, 2026-12-02): unlocking the smithy, where the anvil is. Its doors are
## locked: trying them rattles the latch and the Ranger says so. The key is with the smith, pinned under
## his cart, overturned in the square: searching it, the key clinks and he says what he's found. Back at
## the doors with it, the key turns, and as it finishes the doors creak open. Each line waits for its sound effect to
## finish, and at least SAY_GAP (user: the line after the sound, "at least a second"), and each is said
## once: the doors tried again only rattle (user: lines "only the first time"). Game asks near()
## what E does where the hunter stands, and calls its `use`.

const CART_REACH := 1.0         # m from the cart's box: right up to it, like the doors (Gates.REACH)
const RATTLE_EVERY := 1.2       # s: E mashed at a locked door rattles it this often at most
const SAY_GAP := 1.0            # s: the least a line waits after its sound effect starts
const LINES := { "locked": "smithy_locked", "key": "smithy_key", "opened": "smithy_open" }

var gates: Gates
var dialogue: Dialogue          # null: no lines (tests)
var sfx: Sfx                    # null: no sounds (tests)
var door := {}                  # the smithy's gate (an entry of gates.list)
var cart := {}                  # { at: Vector2, rect: [x0, z0, x1, z1] }
var has_key := false
var opened := false
var events: Array = []          # { kind: "locked" | "key" | "opened" }
var _rattle_t := 0.0
var said := {}                  # lines already said (or waiting to be): each only once
var say_id := ""                # the line waiting for its sound effect to end
var _say_t := 0.0
var _then: Array = []           # [s to go, Callable]: what happens when a sound before it ends
var latched: Array = []         # doors only latched (the tool shed's): E opens them


## `quest` as MapBuilder.quest has it; Gates already set up with the builder's gates.
func setup(quest: Dictionary, gates_: Gates, dialogue_: Dialogue, sfx_: Sfx) -> Quests:
	gates = gates_
	dialogue = dialogue_
	sfx = sfx_
	cart = quest.get("cart", {})
	var id := int(quest.get("smithy", {}).get("door", -1))
	for g: Dictionary in gates.list:
		if int(g.id) == id:
			door = g
		if String(g.get("lock", "")) in ["latch", "bar"]:
			latched.append(g)
	return self


func _process(dt: float) -> void:
	_rattle_t = maxf(0.0, _rattle_t - dt)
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


## What E does where the hunter stands: { prompt, use: Callable } or {} if nothing.
func near(pos: Vector3) -> Dictionary:
	for g: Dictionary in latched:
		if not g.open and is_same(gates.near(pos), g):
			if String(g.lock) == "bar":
				return _bar(g, pos)
			return { "prompt": "OPEN THE %s" % String(g.name).to_upper(), "use": open_latched.bind(g) }
	if not cart.is_empty() and not has_key and _to_rect(cart.rect, pos) < CART_REACH:
		return { "prompt": "SEARCH THE CART", "use": search_cart }
	if not door.is_empty() and not opened and is_same(gates.near(pos), door):
		return { "prompt": "UNLOCK THE SMITHY" if has_key else "TRY THE SMITHY DOOR", "use": use_door }
	return {}


## A door barred on the inside (the floodgate house's back door, user 2026-12-04: "so we don't have to run
## around every time"): it joins two areas, so it's only a short cut: lifted from inside, and only once the
## far side's been reached the long way (one of its `needs` gates bought). From outside it doesn't give.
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


## A door only latched (the tool shed's): it opens.
func open_latched(g: Dictionary) -> void:
	if g.open:
		return
	var c: Dictionary = g.collider
	_sound("door_open", Vector3((float(c.min[0]) + float(c.max[0])) / 2.0, 1.2, (float(c.min[1]) + float(c.max[1])) / 2.0))
	gates.open(g)


## The cart: the key, its clink, and the Ranger's line.
func search_cart() -> void:
	if has_key:
		return
	has_key = true
	_then_say(_sound("key_pickup", Vector3(float(cart.at.x), 0.4, float(cart.at.y))), LINES.key)
	events.append({ "kind": "key" })


## The smithy's doors: locked (tried, and a line), or with the key: it turns in the lock, and when it's
## done the doors creak open, and then the line.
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


## Play a cue; how long it lasts (s), 0 without one.
func _sound(cue: String, at: Vector3) -> float:
	var p: AudioStreamPlayer3D = sfx.play(cue, at) if sfx else null
	return p.stream.get_length() if p and p.stream else 0.0


## Do `f` once a sound `after` s long is over (now, if there's none).
func _when(after: float, f: Callable) -> void:
	if after <= 0.0:
		f.call()
	else:
		_then.append([after, f])


## Say line `id` once a sound `after` s long is over, and SAY_GAP at least from now; never twice.
func _then_say(after: float, id: String) -> void:
	if said.has(id):
		return
	said[id] = true
	say_id = id
	_say_t = maxf(SAY_GAP, after)


static func _to_rect(r: Array, pos: Vector3) -> float:
	var q := Vector2(clampf(pos.x, float(r[0]), float(r[2])), clampf(pos.z, float(r[1]), float(r[3])))
	return q.distance_to(Vector2(pos.x, pos.z))
