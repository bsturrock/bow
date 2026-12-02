class_name Quests
extends Node
## The village's first quest (user, 2026-12-02): unlocking the smithy, where the anvil is. Its doors are
## locked: trying them rattles the latch and the Ranger says so. The key is with the smith, pinned under
## his cart, overturned in the square: searching it, the key clinks and he says what he's found. Back at
## the doors with it, the lock turns, they open, and he goes in. Game asks near() what E does where the
## hunter stands, and calls its `use`.

const CART_REACH := 1.6         # m from the cart's box
const RATTLE_EVERY := 1.2       # s: E mashed at a locked door rattles it this often at most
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
	return self


func _process(dt: float) -> void:
	_rattle_t = maxf(0.0, _rattle_t - dt)


## What E does where the hunter stands: { prompt, use: Callable } or {} if nothing.
func near(pos: Vector3) -> Dictionary:
	if not cart.is_empty() and not has_key and _to_rect(cart.rect, pos) < CART_REACH:
		return { "prompt": "SEARCH THE CART", "use": search_cart }
	if not door.is_empty() and not door.open and is_same(gates.near(pos), door):
		return { "prompt": "UNLOCK THE SMITHY" if has_key else "TRY THE SMITHY DOOR", "use": use_door }
	return {}


## The cart: the key, its clink, and the Ranger's line.
func search_cart() -> void:
	if has_key:
		return
	has_key = true
	_sound("key_pickup", Vector3(float(cart.at.x), 0.4, float(cart.at.y)))
	_say(LINES.key)
	events.append({ "kind": "key" })


## The smithy's doors: locked (a rattle and a line), or with the key, the lock turns and they open.
func use_door() -> void:
	if door.is_empty() or door.open:
		return
	var at := _door_at()
	if has_key:
		opened = true
		gates.open(door)
		_sound("door_unlock", at)
		_say(LINES.opened)
		events.append({ "kind": "opened" })
		return
	if _rattle_t > 0.0:
		return
	_rattle_t = RATTLE_EVERY
	_sound("door_locked", at)
	if not dialogue or dialogue.line != LINES.locked:   # not again over itself if E is mashed
		_say(LINES.locked)
	events.append({ "kind": "locked" })


func _door_at() -> Vector3:
	var c: Dictionary = door.collider
	return Vector3((float(c.min[0]) + float(c.max[0])) / 2.0, 1.2, (float(c.min[1]) + float(c.max[1])) / 2.0)


func _sound(cue: String, at: Vector3) -> void:
	if sfx:
		sfx.play(cue, at)


func _say(id: String) -> void:
	if dialogue:
		dialogue.play(id)


static func _to_rect(r: Array, pos: Vector3) -> float:
	var q := Vector2(clampf(pos.x, float(r[0]), float(r[2])), clampf(pos.z, float(r[1]), float(r[3])))
	return q.distance_to(Vector2(pos.x, pos.z))
