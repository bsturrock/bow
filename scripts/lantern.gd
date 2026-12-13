class_name Lantern
extends RefCounted

const REACH := 1.0
const BURN := 90.0
const EBB := 15.0
const FEAST := 60.0
const BREATH := 40.0
const GLOW_R := 4.0
const FACTS := {
	"rope": ["capstan", "carried", "tied"],
	"lamp": ["drowned", "carried", "stowed", "hung"],
	"light": ["pool", "lantern"],
	"chest": ["strongroom", "carried", "returned"],
	"hatch": ["bolted", "open"],
	"feast": ["none", "on", "done"],
	"place": ["above", "below", "attic"],
}
const SPOTS := {
	"hook": "above", "board": "above", "capstan": "above", "well": "above", "hatch_above": "above", "ladder": "above", "stand": "above",
	"rope_below": "below", "lantern": "below", "pool": "below", "chest": "below", "hatch_below": "below",
	"attic_hatch": "attic", "rafter": "attic",
}
const FEAST_WAYS := ["well", "rope_below", "hatch_above", "hatch_below", "ladder", "attic_hatch"]
const STAGES := ["rope in hand", "rope tied", "lantern in hand", "chest in hand", "chest returned", "round walked", "Feast Night",
	"the morning after"]

var data := {}
var rope := "capstan"
var lamp := "drowned"
var light := "pool"
var fuel := 0.0
var chest := "strongroom"
var hatch := "bolted"
var round := 0
var feast := "none"
var place := "above"
var feast_t := 0.0
var seen := {}
var events: Array = []


func setup(quest: Dictionary) -> Lantern:
	data = quest.get("lantern", {})
	return self


func done() -> bool:
	return feast == "done"


func with_him() -> bool:
	return lamp in ["carried", "stowed"]


func lit() -> bool:
	return lamp == "carried" and (fuel > 0.0 or done())


func ebb() -> float:
	if lamp != "carried" or done():
		return 0.0
	return clampf((EBB - fuel) / EBB, 0.0, 1.0)


func no_sprint() -> bool:
	return chest == "carried"


func well_glows(night: bool) -> bool:
	return night and light == "pool" and data.has("well")


func lamps() -> Array:
	return data.get("lamps", [])


func near(pos: Vector3, ctx := {}) -> Dictionary:
	if data.is_empty():
		return {}
	var best := {}
	var best_d := REACH
	for id: String in SPOTS:
		if SPOTS[id] != place or not data.has(id) or (feast == "on" and not id in FEAST_WAYS):
			continue
		var d := _reach(data[id], pos)
		if d >= best_d:
			continue
		var o := _offer(id)
		if not o.is_empty():
			best = o
			best_d = d
	if place == "above" and lit() and not done():
		var ls := lamps()
		for i in range(round, ls.size()):
			var d := _flat(ls[i], pos)
			if d < best_d:
				best = { "prompt": "TOUCH THE LAMP", "use": touch.bind(i, bool(ctx.get("night", false))), "ok": true }
				best_d = d
	if not best.is_empty():
		return best
	if lamp == "carried" and light == "lantern" and not done() and (bool(ctx.get("wet", false)) or _at_water(pos)):
		return { "prompt": "DIP THE LANTERN", "use": dip, "ok": true }
	return {}


func _offer(id: String) -> Dictionary:
	match id:
		"hook":
			if lamp == "drowned":
				return { "prompt": "TRY THE HOOK", "use": _say.bind("hook_tried", id), "ok": true }
			if lamp == "carried" or (lamp == "stowed" and done()):
				return { "prompt": "HANG THE LANTERN", "use": hang, "ok": true }
			if done():
				return { "prompt": "TAKE THE LANTERN", "use": unhook, "ok": true }
		"board":
			return { "prompt": "READ THE BOARD", "use": _say.bind("board_read", id), "ok": true }
		"capstan":
			if rope == "capstan":
				return { "prompt": "TAKE THE ROPE", "use": take_rope, "ok": true }
		"well":
			match rope:
				"capstan":
					return { "prompt": "TRY THE WELL", "use": _say.bind("well_dry", id), "ok": true }
				"carried":
					return { "prompt": "LOWER THE ROPE", "use": lower_rope, "ok": true }
				"tied":
					if data.has("rope_below"):
						return { "prompt": "CLIMB DOWN", "use": _climb.bind(id, "rope_below"), "ok": true }
		"rope_below":
			if data.has("well"):
				return { "prompt": "CLIMB UP", "use": _climb.bind(id, "well"), "ok": true }
		"lantern":
			if lamp == "drowned":
				return { "prompt": "TAKE THE LANTERN", "use": take_lantern, "ok": true }
		"pool":
			if lamp == "carried" and light == "pool":
				return { "prompt": "DIP THE LANTERN", "use": dip, "ok": true }
		"chest":
			if chest == "strongroom" and lit():
				return { "prompt": "TAKE THE CHEST", "use": take_chest, "ok": true }
			if chest == "carried":
				return { "prompt": "PUT THE CHEST BACK", "use": set_chest_down, "ok": true }
		"stand":
			if chest == "carried" and lit():
				return { "prompt": "PUT THE CHEST BACK", "use": return_chest, "ok": true }
		"hatch_below":
			if data.has("hatch_above"):
				return { "prompt": "CLIMB UP", "use": _climb.bind(id, "hatch_above"), "ok": true }
		"hatch_above":
			if hatch == "bolted":
				return { "prompt": "TRY THE HATCH", "use": _say.bind("hatch_barred", id), "ok": true }
			if data.has("hatch_below"):
				return { "prompt": "CLIMB DOWN", "use": _climb.bind(id, "hatch_below"), "ok": true }
		"ladder":
			if (lit() or feast == "on") and data.has("attic_hatch"):
				return { "prompt": "CLIMB THE LADDER", "use": _climb.bind(id, "attic_hatch"), "ok": true }
		"attic_hatch":
			if data.has("ladder"):
				return { "prompt": "CLIMB DOWN", "use": _climb.bind(id, "ladder"), "ok": true }
		"rafter":
			return { "prompt": "LOOK AT THE RAFTER", "use": _say.bind("rafter_read", id), "ok": true }
	return {}


func update(dt: float, pos: Vector3, ctx := {}) -> void:
	if feast == "on":
		var was := feast_t
		feast_t += dt
		if was < BREATH and feast_t >= BREATH:
			events.append({ "kind": "feast_breath" })
		if feast_t >= FEAST:
			feast = "done"
			lamp = "hung"
			place = "above"
			events.append({ "kind": "feast_end", "at": _at("hook") })
		return
	var rained_on := bool(ctx.get("rain", false)) and bool(ctx.get("outdoors", false))
	if lamp == "carried" and not done() and fuel > 0.0 and not rained_on:
		fuel = maxf(0.0, fuel - dt)
		if fuel == 0.0:
			events.append({ "kind": "died", "at": pos })
			_lose_round(pos)
	_sights(pos, bool(ctx.get("night", false)), ctx.get("past", _everywhere))


static func _everywhere(_p: Vector2) -> bool:
	return true


func _sights(pos: Vector3, night: bool, past: Callable) -> void:
	if place == "above" and well_glows(night) and _flat(_at("well"), pos) < GLOW_R:
		_see("lantern_well_glow")
	if not lit():
		return
	for s: Dictionary in data.get("sights", []):
		if String(s.get("place", "above")) == place and _flat(s.at, pos) < float(s.reach) and _within(s, pos) and past.call(Vector2(s.at.x, s.at.z)):
			_see(String(s.cue))


static func _within(sight: Dictionary, pos: Vector3) -> bool:
	return not sight.has("rect") or Quests._to_rect(sight.rect, pos) == 0.0


func _see(cue: String) -> void:
	if seen.has(cue):
		return
	seen[cue] = true
	events.append({ "kind": "seen", "line": cue })


func _say(kind: String, id: String) -> void:
	events.append({ "kind": kind, "at": _at(id) })


func take_rope() -> void:
	if rope != "capstan":
		return
	rope = "carried"
	events.append({ "kind": "rope_taken", "at": _at("capstan") })


func lower_rope() -> void:
	if rope != "carried":
		return
	rope = "tied"
	events.append({ "kind": "rope_lowered", "at": _at("well") })


func take_lantern() -> void:
	if lamp != "drowned":
		return
	lamp = "carried"
	events.append({ "kind": "lantern_taken", "at": _at("lantern") })


func hold(drawn: bool) -> void:
	if lamp == "stowed" and drawn:
		lamp = "carried"
		events.append({ "kind": "drawn" })
	elif lamp == "carried" and not drawn:
		events.append({ "kind": "put_out" if lit() else "stowed" })
		lamp = "stowed"
		fuel = 0.0
		_lose_round(Vector3.INF)


func dip() -> void:
	if lamp != "carried" or done():
		return
	fuel = BURN
	if light == "pool":
		light = "lantern"
		events.append({ "kind": "woken", "at": _at("pool") })
		return
	events.append({ "kind": "dipped" })
	_lose_round(Vector3.INF)


func touch(i: int, night: bool) -> void:
	if not lit() or done() or i < round or i >= lamps().size():
		return
	var at: Vector3 = lamps()[i]
	if not night:
		events.append({ "kind": "day", "at": at })
	elif i == round:
		round += 1
		events.append({ "kind": "lamp_caught", "i": i, "at": at })
	else:
		_lose_round(at)


func _lose_round(at: Vector3) -> void:
	if round == 0:
		return
	round = 0
	events.append({ "kind": "round_lost", "at": at })


func take_chest() -> void:
	if chest != "strongroom" or not lit():
		return
	chest = "carried"
	events.append({ "kind": "chest_taken", "at": _at("chest") })


func set_chest_down() -> void:
	if chest != "carried":
		return
	chest = "strongroom"
	events.append({ "kind": "chest_set", "at": _at("chest") })


func return_chest() -> void:
	if chest != "carried" or not lit():
		return
	chest = "returned"
	events.append({ "kind": "chest_returned", "at": _at("stand") })


func hang() -> void:
	if lamp != "carried" and not (lamp == "stowed" and done()):
		return
	if done():
		lamp = "hung"
		events.append({ "kind": "hooked", "at": _at("hook") })
	elif chest == "returned" and round == lamps().size():
		lamp = "hung"
		feast = "on"
		feast_t = 0.0
		events.append({ "kind": "hung", "at": _at("hook") })
	else:
		events.append({ "kind": "hang_refused" if lit() else "hang_dark", "at": _at("hook") })


func unhook() -> void:
	if lamp != "hung" or not done():
		return
	lamp = "carried"
	events.append({ "kind": "unhooked", "at": _at("hook") })


func _climb(from: String, to: String) -> void:
	var dest: Dictionary = data[to]
	place = SPOTS[to]
	if from == "hatch_below":
		hatch = "open"
	events.append({ "kind": "climbed", "from": from, "to": to, "place": place,
		"at": dest.get("land", dest.get("at", Vector3.ZERO)) })


func skip_to(stage: String) -> void:
	var upto := STAGES.find(stage)
	for k in upto + 1:
		match STAGES[k]:
			"rope in hand":
				take_rope()
			"rope tied":
				lower_rope()
			"lantern in hand":
				take_lantern()
				hold(true)
				light = "lantern"
				fuel = BURN
			"chest in hand":
				take_chest()
			"chest returned":
				return_chest()
			"round walked":
				for i in lamps().size():
					touch(i, true)
			"Feast Night":
				hang()
			"the morning after":
				update(FEAST, _at("hook"))


func _at(id: String) -> Vector3:
	return (data[id] as Dictionary).get("at", Vector3.ZERO) if data.has(id) else Vector3.ZERO


func _at_water(pos: Vector3) -> bool:
	for w: Dictionary in data.get("water", []):
		if String(w.get("place", "above")) == place and _reach(w, pos) < REACH:
			return true
	return false


static func _reach(spot: Dictionary, pos: Vector3) -> float:
	if spot.has("r"):
		return maxf(0.0, _flat(spot.at, pos) - float(spot.r))
	return Quests._to_rect(spot.rect, pos)


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
