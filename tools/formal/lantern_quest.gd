extends SceneTree

const DT := 15.0
const LAMPS := 3
const MAX_STATES_DEFAULT := 400000
const TRACKED := ["data", "rope", "lamp", "light", "fuel", "chest", "hatch", "round", "feast", "place", "feast_t", "events"]
const LINES_ONLY := ["seen"]
const ONE_WAY := ["rope", "light", "hatch", "feast"]
const ZONE_GAP := 100.0
const SPOT_GAP := 5.0

var lantern: Lantern
var zone := "village"
var night := false
var rain := false
var opened := false
var caught: Array = []
var spots := {}
var origins := {}
var actions: Array = []
var max_states := MAX_STATES_DEFAULT
var _t0 := 0


func _initialize() -> void:
	process_frame.connect(_main, CONNECT_ONE_SHOT)


func _main() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--max-states")
	if i >= 0:
		max_states = int(args[i + 1])
	_t0 = Time.get_ticks_msec()
	var unknown := _untracked_vars()
	if not unknown.is_empty():
		_report({ "pass": false, "error": "Lantern has variables the check doesn't know: %s. Add each to TRACKED (logic) or LINES_ONLY in tools/formal/lantern_quest.gd." % [unknown] })
		return
	lantern = Lantern.new().setup({ "lantern": _village() })
	_list_actions()
	var r := _explore()
	r.ms = Time.get_ticks_msec() - _t0
	_report(r)


func _untracked_vars() -> Array:
	var out: Array = []
	for p: Dictionary in Lantern.new().get_script().get_script_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and not (p.name in TRACKED or p.name in LINES_ONLY):
			out.append(p.name)
	return out


func _village() -> Dictionary:
	var v := { "water": [], "lamps": [] }
	var zi := 0
	for z: String in LanternZones.ZONES:
		var zd: Dictionary = LanternZones.ZONES[z]
		var o := Vector3(zi * ZONE_GAP, 0, 0)
		origins[z] = o
		var k := 1
		for s: String in zd.spots:
			var at := o + Vector3(k * SPOT_GAP, 0, 0)
			v[s] = { "at": at, "rect": [at.x - 0.3, at.z - 0.3, at.x + 0.3, at.z + 0.3], "land": at + Vector3(0, 0, 0.6) }
			spots[s] = at
			k += 1
		if bool(zd.water):
			var w: Vector3 = spots.pool if (zd.spots as Array).has("pool") else o + Vector3(k * SPOT_GAP, 0, 0)
			(v.water as Array).append({ "at": w, "rect": [w.x - 0.3, w.z - 0.3, w.x + 0.3, w.z + 0.3], "place": zd.place,
				"era": Era.PAST if bool(zd.get("past_only", false)) else Era.ALWAYS })
			spots["water in " + z] = w
			k += 1
		if bool(zd.get("lamps", false)):
			for n in LAMPS:
				var p := o + Vector3((k + n) * SPOT_GAP, 0, 0)
				(v.lamps as Array).append(p)
				spots["lamp %d" % n] = p
		zi += 1
	return v


func _ctx() -> Dictionary:
	return { "night": night, "rain": rain, "outdoors": lantern.place == "above", "wet": false, "opened": opened, "past": _past_shown }


func _past_shown(_at := Vector2.ZERO) -> bool:
	return lantern.lit() or opened


func _list_actions() -> void:
	actions = []
	for z: String in LanternZones.ZONES:
		var names: Array = (LanternZones.ZONES[z].spots as Array).duplicate()
		if bool(LanternZones.ZONES[z].water):
			names.append("water in " + z)
		if bool(LanternZones.ZONES[z].get("lamps", false)):
			for n in LAMPS:
				names.append("lamp %d" % n)
		for s: String in names:
			var at: Vector3 = spots[s]
			actions.append(["E at the " + s, func() -> bool: return zone == z and not lantern.near(at, _ctx()).is_empty(),
				func() -> void: (lantern.near(at, _ctx()).use as Callable).call()])
	for w: Dictionary in LanternZones.WAYS:
		for dir: Array in [[w.a, w.b], [w.b, w.a]]:
			var from: String = dir[0]
			var to: String = dir[1]
			actions.append(["walk through %s to the %s" % [w.name, to],
				func() -> bool: return zone == from and LanternZones.passable(w, _past_shown() or lantern.feast == "on", lantern.done()),
				func() -> void: zone = to])
	actions.append(["draw the bow", func() -> bool: return lantern.lamp == "carried", lantern.hold.bind(false)])
	actions.append(["draw the blade", func() -> bool: return lantern.lamp == "stowed", lantern.hold.bind(true)])
	actions.append(["%.0f s pass" % DT, func() -> bool: return true, func() -> void: lantern.update(DT, origins[zone], _ctx())])
	actions.append(["night falls", func() -> bool: return not night, func() -> void: night = true])
	actions.append(["day breaks", func() -> bool: return night, func() -> void: night = false])
	actions.append(["the drowned light opens the past", func() -> bool: return lantern.light == "hunter" and not opened, func() -> void: opened = true])
	actions.append(["the past closes", func() -> bool: return opened, func() -> void: opened = false])
	actions.append(["rain starts", func() -> bool: return not rain, func() -> void: rain = true])
	actions.append(["rain stops", func() -> bool: return rain, func() -> void: rain = false])


func _heard() -> void:
	for e: Dictionary in lantern.events:
		match String(e.kind):
			"climbed":
				zone = LanternZones.zone_of(String(e.to))
			"feast_end":
				zone = LanternZones.zone_of("hook")
			"lamp_caught":
				caught.append(int(e.i))
			"round_lost":
				caught.clear()
	lantern.events.clear()
	if bool(LanternZones.ZONES[zone].get("past_only", false)) and not _past_shown():
		zone = "village"


func _snapshot() -> Dictionary:
	var s := {}
	for v: String in TRACKED + LINES_ONLY:
		if v in ["data", "events"]:
			continue
		var val = lantern.get(v)
		s[v] = val.duplicate(true) if (val is Array or val is Dictionary) else val
	s["@zone"] = zone
	s["@night"] = night
	s["@rain"] = rain
	s["@opened"] = opened
	s["@caught"] = caught.duplicate()
	return s


func _restore(s: Dictionary) -> void:
	for v: String in s:
		if not v.begins_with("@"):
			var val = s[v]
			lantern.set(v, val.duplicate(true) if (val is Array or val is Dictionary) else val)
	zone = s["@zone"]
	night = s["@night"]
	rain = s["@rain"]
	opened = s["@opened"]
	caught = (s["@caught"] as Array).duplicate()
	lantern.events.clear()


func _key() -> String:
	return var_to_str([lantern.rope, lantern.lamp, lantern.light, snappedf(lantern.fuel, 0.001), lantern.chest, lantern.hatch, lantern.round,
		lantern.feast, lantern.place, snappedf(lantern.feast_t, 0.001), zone, night, rain, opened, caught])


func _progress() -> int:
	var l := lantern
	return (Lantern.FACTS.rope as Array).find(l.rope) + (0 if l.lamp == "drowned" else 3) + (Lantern.FACTS.light as Array).find(l.light) + (Lantern.FACTS.chest as Array).find(l.chest) * 3 \
		+ l.round + (Lantern.FACTS.feast as Array).find(l.feast) * 10


func _check(before: Dictionary) -> String:
	var l := lantern
	for fact: String in Lantern.FACTS:
		if not (Lantern.FACTS[fact] as Array).has(l.get(fact)):
			return "CLOSED: %s is '%s'" % [fact, l.get(fact)]
	if l.fuel < 0.0 or l.fuel > Lantern.BURN or l.round < 0 or l.round > LAMPS:
		return "CLOSED: fuel %.1f, round %d" % [l.fuel, l.round]
	if String(LanternZones.ZONES[zone].place) != l.place:
		return "PLACE: the hunter is in the %s but the lantern thinks he is %s" % [zone, l.place]
	if l.light == "pool" and l.fuel > 0.0:
		return "LIGHT_IS_ONE: the lantern burns and its light is still in the pool"
	if l.lamp == "stowed" and (l.fuel > 0.0 or l.lit()):
		return "BOW_PUTS_IT_OUT: the bow is drawn and the lantern still holds %.0f s of light" % l.fuel
	if l.feast == "none" and l.round > 0 and not l.lit():
		return "ROUND_IS_HONEST: %d lamp(s) burn with the lantern dark" % l.round
	if caught != range(l.round):
		return "ROUND_IS_HONEST: round %d but the lamps caught, in order, were %s" % [l.round, caught]
	if before.is_empty():
		return ""
	for fact: String in ONE_WAY:
		var order: Array = Lantern.FACTS[fact]
		if order.find(l.get(fact)) < order.find(before[fact]):
			return "NEVER_LOST: %s went back from '%s' to '%s'" % [fact, before[fact], l.get(fact)]
	if before.chest == "returned" and l.chest != "returned":
		return "NEVER_LOST: the alms went back from the hostel to the %s" % l.chest
	if before.lamp != "drowned" and l.lamp == "drowned":
		return "NEVER_LOST: the lantern went back into the water"
	if l.lamp == "hung" and l.feast == "none":
		return "NEVER_LOST: the lantern is on the hook with no Feast Night"
	if before.lamp == "hung" and l.lamp != "hung":
		return "HUNG_FOR_GOOD: the lantern came off its hook and is %s" % l.lamp
	if (l.light == "hunter") != l.done():
		return "HUNG_FOR_GOOD: Feast Night is '%s' and the light is in the %s" % [l.feast, l.light]
	if before.feast == "none" and l.feast == "on" and not (before.chest == "returned" and int(before.round) == LAMPS):
		return "HOOK_IS_HONEST: Feast Night began with the chest %s and %d of %d lamps" % [before.chest, before.round, LAMPS]
	return ""


func _explore() -> Dictionary:
	var ids := {}
	var snaps: Array = []
	var parent: Array = []
	var via: Array = []
	var done: Array = []
	var above: Array = []
	var progress: Array = []
	var edges: Array = []
	ids[_key()] = 0
	snaps.append(_snapshot())
	parent.append(-1)
	via.append("")
	done.append(false)
	above.append(true)
	progress.append(_progress())
	edges.append([])
	var bad := _check({})
	if bad != "":
		return { "pass": false, "states": 1, "why": bad, "path": [] }
	var head := 0
	var bounded := false
	var by_feast := {}
	while head < snaps.size():
		var here: Dictionary = snaps[head]
		for a: Array in actions:
			_restore(here)
			if not (a[1] as Callable).call():
				continue
			(a[2] as Callable).call()
			_heard()
			var k := _key()
			var id: int
			if ids.has(k):
				id = ids[k]
			else:
				if snaps.size() >= max_states:
					bounded = true
					continue
				id = snaps.size()
				ids[k] = id
				snaps.append(_snapshot())
				parent.append(head)
				via.append(a[0])
				done.append(lantern.done())
				above.append(lantern.place == "above")
				progress.append(_progress())
				edges.append([])
				by_feast[lantern.feast] = int(by_feast.get(lantern.feast, 0)) + 1
			bad = _check(here)
			if bad != "":
				return { "pass": false, "states": snaps.size(), "why": bad, "path": _path(head, parent, via) + [a[0]] }
			(edges[head] as Array).append(id)
		head += 1
	print("  states by Feast Night: ", by_feast)
	if bounded:
		return { "pass": true, "states": snaps.size(), "bounded": true }
	var no_way_up := _cut_off(above, edges)
	if no_way_up >= 0:
		_restore(snaps[no_way_up])
		return { "pass": false, "states": snaps.size(), "path": _path(no_way_up, parent, via),
			"why": "ALWAYS_A_WAY_UP: from here he can never get back above ground (in the %s, lantern %s, fuel %.0f s)" % [zone, lantern.lamp, lantern.fuel] }
	var stuck := _cut_off(done, edges)
	if stuck == 0:
		var furthest := 0
		for n in progress.size():
			if int(progress[n]) > int(progress[furthest]):
				furthest = n
		_restore(snaps[furthest])
		return { "pass": false, "states": snaps.size(), "path": _path(furthest, parent, via),
			"why": "NO_SOFTLOCK: the morning after can't be reached at all; the quest gets no further than rope %s, lantern %s, its light in the %s, chest %s, %d lamp(s) (in the %s). The path there:" % [
				lantern.rope, lantern.lamp, lantern.light, lantern.chest, lantern.round, zone] }
	if stuck > 0:
		_restore(snaps[stuck])
		return { "pass": false, "states": snaps.size(), "path": _path(stuck, parent, via),
			"why": "NO_SOFTLOCK: from here the morning after can't be reached (in the %s, rope %s, lantern %s, fuel %.0f s, chest %s, hatch %s, %d lamp(s))" % [
				zone, lantern.rope, lantern.lamp, lantern.fuel, lantern.chest, lantern.hatch, lantern.round] }
	return { "pass": true, "states": snaps.size(), "bounded": false }


func _cut_off(goal: Array, edges: Array) -> int:
	var back: Array = []
	back.resize(edges.size())
	for i in edges.size():
		back[i] = []
	for i in edges.size():
		for j: int in edges[i]:
			(back[j] as Array).append(i)
	var reach := PackedByteArray()
	reach.resize(edges.size())
	var todo: Array = []
	for i in goal.size():
		if goal[i]:
			reach[i] = 1
			todo.append(i)
	while not todo.is_empty():
		var j: int = todo.pop_back()
		for i: int in back[j]:
			if reach[i] == 0:
				reach[i] = 1
				todo.append(i)
	for i in edges.size():
		if reach[i] == 0:
			return i
	return -1


func _path(id: int, parent: Array, via: Array) -> Array:
	var out: Array = []
	while id > 0:
		out.push_front(via[id])
		id = parent[id]
	return out


func _report(r: Dictionary) -> void:
	print("")
	if r.pass:
		print("PASS: %d states%s, %d ms" % [r.states,
			" (BOUNDED: hit --max-states, not every state was explored)" if r.bounded else "", r.ms])
	elif r.has("error"):
		print("ERROR: ", r.error)
	else:
		print("FAIL: %s" % r.why)
		print("shortest path from the start (%d steps):" % (r.path as Array).size())
		var n := 1
		for step: String in r.path:
			print("  %2d. %s" % [n, step])
			n += 1
	var dir := ProjectSettings.globalize_path("res://.verify/formal")
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(dir + "/lantern_quest.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(r, "  "))
	f.close()
	quit(0 if r.pass else 1)
