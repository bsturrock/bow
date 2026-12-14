extends SceneTree

const DT := 1.0
const MAX_STATES_DEFAULT := 400000

const TRACKED := ["data", "state", "cage_live", "cells", "_freed_t", "alarm_t", "solved", "powered", "met", "items",
	"pylons", "pain_t", "flooded", "channel_t", "channel_phase", "last_read", "_tanks", "events"]
const VISUAL_ONLY := ["gates", "sfx", "fx", "_bar_meshes", "_bar_live", "_bar_dead", "_flashes", "_cell_meshes", "_cell_lit", "_bolts", "_bolt_mat", "_lamps_said", "_hunter_here", "_ale_asked",
	"_alarm", "_bell_t", "ramble_i", "_ramble_t", "shapes", "_t", "_bars", "_cage_light", "_orb",
	"_well_mat", "_font_light", "_channels", "today", "era", "_item_nodes", "target"]
const DOOR_OPEN_IN := ["open", "asking", "told", "done"]
const TRAPPED_IN := ["freed", "fight"]
const CAGE_OPEN_IN := ["freed", "fight", "done"]
const ELSEWHERE := ["item_key", "item_stout", "door"]
const STAGES := ["sealed", "open", "asking", "told", "freed", "fight", "done"]

var b: MapBuilder
var gates: Gates
var lab: Lab
var door: Dictionary
var cage_gate: Dictionary
var spots := {}
var era := EraWorld.new()
var inside := false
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
	b = MapBuilder.build(MapLayout.load_file("res://assets/maps/hallowmere.json"))
	_t0 = Time.get_ticks_msec()
	var unknown := _untracked_vars()
	if not unknown.is_empty():
		_report({ "pass": false, "error": "Lab has variables the check doesn't know: %s. Add each to TRACKED (logic) or VISUAL_ONLY in tools/formal/lab_quest.gd." % [unknown] })
		return
	_fresh()
	var r := _explore()
	r.ms = Time.get_ticks_msec() - _t0
	_report(r)


func _untracked_vars() -> Array:
	var probe := Lab.new()
	var out: Array = []
	for p: Dictionary in probe.get_script().get_script_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and not (p.name in TRACKED or p.name in VISUAL_ONLY):
			out.append(p.name)
	probe.free()
	return out


func _fresh() -> void:
	var grid := WorldGrid.new(b.colliders.duplicate())
	grid.bounds = b.layout.bounds()
	gates = Gates.new()
	gates.setup(b.gates, grid, false)
	if lab:
		lab.free()
	lab = Lab.new().setup(b.quest, gates, null, null)
	root.add_child(lab)
	lab.era = era
	era.cave_open = false
	inside = false
	door = lab._gate(int(lab.data.door))
	cage_gate = lab._gate(int(lab.data.cage_gate))
	_place_spots()
	_list_actions()


func _place_spots() -> void:
	var d: Dictionary = lab.data
	spots = { "door": d.door_at, "desk": d.desk }
	for id: String in d.items:
		var r: Array = d.items[id].rect
		spots["item_" + id] = Vector3((float(r[0]) + float(r[2])) / 2.0, 0, (float(r[1]) + float(r[3])) / 2.0)
	var c: Vector3 = d.cage
	var h: Vector2 = d.cage_half
	spots["cage"] = Vector3(c.x + h.x + 1.0, 0, c.z)
	if not lab._in_room(spots.cage):
		spots["cage"] = Vector3(c.x - h.x - 1.0, 0, c.z)
	spots["outside"] = Vector3(-60, 0, 60)


func _list_actions() -> void:
	actions = []
	_list_the_light()
	actions.append(["monks solved", func() -> bool: return not inside and not lab.solved, func() -> void: lab.solved = true])
	actions.append(["mill powered", func() -> bool: return not inside and not lab.powered, func() -> void: lab.powered = true])
	actions.append(["strongbox opened", func() -> bool: return not inside and lab.items.get("key", "") == "hidden",
		func() -> void: lab.reveal("key")])
	for s: String in spots:
		if s in ["outside", "item_ring"]:
			continue
		var at: Vector3 = spots[s]
		var there := not s in ELSEWHERE
		actions.append(["E at " + s, func() -> bool: return inside == there and not lab.near(at).is_empty(),
			func() -> void: (lab.near(at).use as Callable).call()])
	var bars: Vector3 = lab.data.cage + Vector3(0, 0, (lab.data.cage_half as Vector2).y + Lab.ARC_R / 2.0)
	actions.append(["a dead man walks into the bars", func() -> bool: return lab.cage_live and lab.state != "sealed" and not era.cave_open,
		func() -> void: lab.arc(bars)])
	actions.append(["%.0f s pass, he's by the cage" % DT, func() -> bool: return inside,
		func() -> void: lab.update(DT, spots.cage)])
	actions.append(["%.0f s pass, he's away" % DT, func() -> bool: return not inside,
		func() -> void: lab.update(DT, spots.outside)])
	actions.append(["Edmund turns: the fight", _edmund_turns_after_the_pylons_wake,
		func() -> void: lab.start_fight()])
	for k in (lab.pylons as Array).size():
		var cap: Vector3 = (lab.pylons[k].at as Vector3) + Vector3(0, float(lab.data.cap_y), 0)
		actions.append(["arrow into pylon %d" % k, func() -> bool: return lab.state == "fight" and lab.pylons[k].up,
			func() -> void: lab.shot(cap + Vector3(-1, 0, 0), cap + Vector3(1, 0, 0))])
		actions.append(["he charges pylon %d" % k, func() -> bool: return lab.state == "fight" and lab.pylons[k].up,
			func() -> void: lab.overload(k, true)])
	actions.append(["phase two: tanks burst", func() -> bool: return lab.state == "fight",
		func() -> void: lab.burst_tanks()])
	actions.append(["phase three: the font floods", func() -> bool: return lab.state == "fight" and not lab.flooded,
		func() -> void: lab.flood()])
	actions.append(["he dies", _edmund_dies_only_unfed,
		func() -> void: lab.finish(spots.cage)])


func _list_the_light() -> void:
	actions.append(["he goes in", func() -> bool: return not inside and (door.open or era.cave_open), func() -> void: inside = true])
	actions.append(["he comes out", func() -> bool: return inside and (door.open or era.cave_open), func() -> void: inside = false])
	actions.append(["the light comes to the door", func() -> bool: return not inside and not era.cave_open, func() -> void: era.cave_open = true])
	actions.append(["he lights it inside", func() -> bool: return inside and not era.cave_open and not lab.smothers(spots.cage, false),
		func() -> void: era.cave_open = true])
	actions.append(["the light goes out", func() -> bool: return era.cave_open, _the_light_goes])


func _the_light_goes() -> void:
	era.cave_open = false
	var at: Vector3 = spots.cage if inside else spots.outside
	if lab.walls_in(at):
		inside = lab.behind_the_door(lab.before_the_door(at))


func _quest() -> String:
	return var_to_str([lab.state, lab.cage_live, lab.met, lab.last_read, lab.items, lab.solved, lab.powered, door.open, cage_gate.open])


func _edmund_turns_after_the_pylons_wake() -> bool:
	return lab.state == "freed" and lab._freed_t < 0.0


func _edmund_dies_only_unfed() -> bool:
	return lab.state == "fight" and lab.fed() == 0


func _snapshot() -> Dictionary:
	var s := {}
	for v: String in TRACKED:
		if v == "data":
			continue
		var val = lab.get(v)
		s[v] = val.duplicate(true) if (val is Array or val is Dictionary) else val
	s["@items_data"] = (lab.data.get("items", {}) as Dictionary).duplicate(true)
	s["@light"] = [inside, era.cave_open]
	s["@door"] = [door.open, door.get("live", -1)]
	s["@cage"] = [cage_gate.open, cage_gate.get("live", -1)]
	return s


func _restore(s: Dictionary) -> void:
	for v: String in TRACKED:
		if v == "data":
			continue
		var val = s[v]
		lab.set(v, val.duplicate(true) if (val is Array or val is Dictionary) else val)
	lab.data.items = (s["@items_data"] as Dictionary).duplicate(true)
	inside = s["@light"][0]
	era.cave_open = s["@light"][1]
	door.open = s["@door"][0]
	door.live = s["@door"][1]
	cage_gate.open = s["@cage"][0]
	cage_gate.live = s["@cage"][1]


static func _r(x: float) -> float:
	return -1.0 if x < 0.0 else (INF if is_inf(x) else snappedf(x, 0.001))


func _key() -> String:
	var py: Array = []
	var fight := lab.state == "fight"
	for p: Dictionary in lab.pylons:
		var t := float(p.t)
		py.append([p.up, int(p.hits), 0.0 if p.up else (("back soon" if t <= Lab.WARN_T else "down") if fight else _r(t))])
	var burnt := lab.cells.filter(func(t: float) -> bool: return t > 0.0)
	var cells := [lab.cells.count(0.0), ceili(burnt.min()) if lab.cage_live and not burnt.is_empty() else 0]
	var it: Array = []
	for id: String in lab.items:
		it.append(id + "=" + String(lab.items[id]))
	it.sort()
	var channels_live := lab.flooded
	var sealed := lab.state == "sealed"
	return var_to_str([lab.state, lab.cage_live, lab.met if lab.state == "open" else false,
		lab.solved if sealed else true, lab.powered if sealed else true, lab.last_read, it,
		_r(lab._freed_t), cells, lab.alarm_t >= 0.0, py, lab.pain_t >= 0.0 if fight else _r(lab.pain_t),
		lab.flooded, lab.channel_phase, _r(lab.channel_t) if channels_live and not fight else 0.0, door.open, cage_gate.open, inside, era.cave_open])


func _check() -> String:
	if door.open != (lab.state in DOOR_OPEN_IN):
		return "TRAP_DOOR: state %s with the lab door %s" % [lab.state, "open" if door.open else "shut"]
	if (lab.alarm_t >= 0.0) != (lab.state in TRAPPED_IN):
		return "ALARM: state %s with the alarm %s" % [lab.state, "on" if lab.alarm_t >= 0.0 else "off"]
	if cage_gate.open != (lab.state in CAGE_OPEN_IN):
		return "CAGE: state %s with the cage %s" % [lab.state, "open" if cage_gate.open else "shut"]
	if inside and lab.state == "sealed" and not door.open and not era.cave_open:
		return "NEVER_WALLED_IN: he is in the sealed lab with the light out"
	if era.cave_open and lab.state in TRAPPED_IN:
		return "TRAP_HOLDS_THE_LIGHT: state %s with the cave open" % lab.state
	if lab.state == "done" and lab.fed() > 0:
		return "DARK_AFTER: he's dead and %d pylon(s) up" % lab.fed()
	return ""


func _explore() -> Dictionary:
	var ids := {}
	var snaps: Array = []
	var parent: Array = []
	var via: Array = []
	var done: Array = []
	var edges: Array = []
	var k0 := _key()
	ids[k0] = 0
	snaps.append(_snapshot())
	parent.append(-1)
	via.append("")
	done.append(lab.state == "done")
	edges.append([])
	var bad := _check()
	if bad != "":
		return { "pass": false, "states": 1, "why": bad, "path": [] }
	var head := 0
	var bounded := false
	var by_stage := { lab.state: 1 }
	var first_at := { lab.state: 0 }
	while head < snaps.size():
		var here: Dictionary = snaps[head]
		for a: Array in actions:
			_restore(here)
			if not (a[1] as Callable).call():
				continue
			var then := _quest() if inside and era.cave_open else ""
			(a[2] as Callable).call()
			lab.events.clear()
			if then != "" and _quest() != then:
				return { "pass": false, "states": snaps.size(), "path": _path(head, parent, via) + [a[0]],
					"why": "NOTHING_FROM_THEN: in the cave he changed the quest from %s to %s" % [then, _quest()] }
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
				done.append(lab.state == "done")
				edges.append([])
				if not by_stage.has(lab.state):
					first_at[lab.state] = id
				by_stage[lab.state] = int(by_stage.get(lab.state, 0)) + 1
				bad = _check()
				if bad != "":
					return { "pass": false, "states": snaps.size(), "why": bad, "path": _path(id, parent, via) }
			(edges[head] as Array).append(id)
		snaps[head] = {} if head > 0 else snaps[head]
		head += 1
		if head % 20000 == 0:
			print("  %d expanded, %d found, %d ms" % [head, snaps.size(), Time.get_ticks_msec() - _t0])
	print("  states by stage: ", by_stage)
	if bounded:
		return { "pass": true, "states": snaps.size(), "bounded": true }
	var stuck := _stuck(done, edges)
	if stuck == 0:
		var furthest := 0
		for st: String in STAGES:
			if first_at.has(st):
				furthest = first_at[st]
		_restore_path(snaps[0], _path(furthest, parent, via))
		return { "pass": false, "states": snaps.size(), "path": _path(furthest, parent, via),
			"why": "NO_SOFTLOCK: Edmund's death can't be reached at all; the quest gets no further than '%s' (items %s, cage %s). The path there:" % [
				lab.state, lab.items, "live" if lab.cage_live else "dead"] }
	if stuck > 0:
		_restore_path(snaps[0], _path(stuck, parent, via))
		return { "pass": false, "states": snaps.size(), "path": _path(stuck, parent, via),
			"why": "NO_SOFTLOCK: from here Edmund's death can't be reached (state %s, items %s, cage %s, pylons up %d)" % [
				lab.state, lab.items, "live" if lab.cage_live else "dead", lab.fed()] }
	return { "pass": true, "states": snaps.size(), "bounded": bounded }


func _stuck(done: Array, edges: Array) -> int:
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
	for i in done.size():
		if done[i]:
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


func _restore_path(start: Dictionary, path: Array) -> void:
	_restore(start)
	for name: String in path:
		for a: Array in actions:
			if a[0] == name and (a[1] as Callable).call():
				(a[2] as Callable).call()
				break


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
	var f := FileAccess.open(dir + "/lab_quest.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(r, "  "))
	f.close()
	quit(0 if r.pass else 1)
