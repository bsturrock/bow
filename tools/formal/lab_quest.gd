extends SceneTree
## Exhaustive check of Anselm's laboratory (scripts/lab.gd): every order of the player's actions and the game's
## calls into Lab, from the sealed door to Edmund's death, for one or more of the ways the breakers can be wired. It runs
## the real Lab and Gates code, snapshotting the Lab's state between actions, and checks:
##   TRAP_DOOR  the lab door is open exactly when the state is open, asking, told or done
##   ALARM      the alarm sounds exactly while the trap holds (freed, fight)
##   CAGE       the cage is open exactly from the freeing on (freed, fight, done)
##   DARK_AFTER once he's dead no pylon is up
##   NO_SOFTLOCK from every reachable state, Edmund's death (done) can still be reached
## godot --headless --path . -s res://tools/formal/lab_quest.gd [-- --wirings N (1-24, default 1)] [--max-states N]
## Prints PASS or the shortest action path to the first violation; writes .verify/formal/lab_quest.json.

const DT := 1.0
const MAX_STATES_DEFAULT := 400000

## Lab variables the check tracks (the quest's logic). Every other variable must be in VISUAL_ONLY, or the run stops:
## a new variable in Lab is new state the check doesn't know about yet.
const TRACKED := ["data", "state", "cage_live", "_freed_t", "wiring", "_lever_t", "_sparks", "_flare_t", "alarm_t",
	"_surge", "solved", "powered", "met", "items", "pylons", "pain_t", "flooded", "channel_t", "channel_phase",
	"last_read", "_tanks", "events"]
const VISUAL_ONLY := ["gates", "sfx", "fx", "_bar_meshes", "_bar_live", "_bar_dead", "_flashes", "cables", "_levers",
	"_alarm", "_bell_t", "ramble_i", "_ramble_t", "shapes", "_t", "_bars", "_cage_light", "_bars_t", "_orb",
	"_well_mat", "_font_light", "_channels", "_item_nodes", "target"]
const DOOR_OPEN_IN := ["open", "asking", "told", "done"]
const TRAPPED_IN := ["freed", "fight"]
const CAGE_OPEN_IN := ["freed", "fight", "done"]
const STAGES := ["sealed", "open", "asking", "told", "freed", "fight", "done"]

var b: MapBuilder
var gates: Gates
var lab: Lab
var door: Dictionary
var cage_gate: Dictionary
var spots := {}
var actions: Array = []
var max_states := MAX_STATES_DEFAULT
var _t0 := 0


func _initialize() -> void:
	process_frame.connect(_main, CONNECT_ONE_SHOT)


func _main() -> void:
	var args := OS.get_cmdline_user_args()
	var want_wirings := 1
	var i := args.find("--wirings")
	if i >= 0:
		want_wirings = int(args[i + 1])
	i = args.find("--max-states")
	if i >= 0:
		max_states = int(args[i + 1])
	b = MapBuilder.build(MapLayout.load_file("res://assets/maps/hallowmere.json"))
	var t0 := Time.get_ticks_msec()
	_t0 = t0
	var unknown := _untracked_vars()
	if not unknown.is_empty():
		_report({ "pass": false, "error": "Lab has variables the check doesn't know: %s. Add each to TRACKED (logic) or VISUAL_ONLY in tools/formal/lab_quest.gd." % [unknown] })
		return
	var seen_wirings := {}
	var results: Array = []
	var total := 0
	var seed_ := 0
	while seen_wirings.size() < want_wirings and seed_ < 2000:
		_fresh(seed_)
		var w := ",".join(PackedStringArray(lab.wiring))
		if not seen_wirings.has(w):
			seen_wirings[w] = true
			var r := _explore()
			r.wiring = w
			r.seed = seed_
			results.append(r)
			total += int(r.states)
			print("wiring %-22s seed %4d: %6d states, %s" % [w, seed_, r.states, "PASS" if r.pass else "FAIL"])
			if not r.pass:
				_report({ "pass": false, "violation": r, "wirings_checked": results.size(), "states": total,
					"ms": Time.get_ticks_msec() - t0 })
				return
		seed_ += 1
	_report({ "pass": true, "wirings_checked": results.size(), "states": total, "ms": Time.get_ticks_msec() - t0,
		"bounded": results.any(func(r: Dictionary) -> bool: return r.bounded) })


func _untracked_vars() -> Array:
	var probe := Lab.new()
	var out: Array = []
	for p: Dictionary in probe.get_script().get_script_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and not (p.name in TRACKED or p.name in VISUAL_ONLY):
			out.append(p.name)
	probe.free()
	return out


func _fresh(seed_: int) -> void:
	var grid := WorldGrid.new(b.colliders.duplicate())
	grid.bounds = b.layout.bounds()
	gates = Gates.new()
	gates.setup(b.gates, grid, false)
	if lab:
		lab.free()
	lab = Lab.new().setup(b.quest, gates, null, null, seed_)
	root.add_child(lab)
	door = lab._gate(int(lab.data.door))
	cage_gate = lab._gate(int(lab.data.cage_gate))
	_place_spots()
	_list_actions()


## Where the hunter stands to press E: at the door, at each thing to take, at each breaker, by the cage, at the desk;
## and one spot outside the lab, for time passing while he's away.
func _place_spots() -> void:
	var d: Dictionary = lab.data
	spots = { "door": d.door_at, "desk": d.desk }
	for id: String in d.items:
		var r: Array = d.items[id].rect
		spots["item_" + id] = Vector3((float(r[0]) + float(r[2])) / 2.0, 0, (float(r[1]) + float(r[3])) / 2.0)
	for k in (d.get("breakers", []) as Array).size():
		spots["breaker_%d" % k] = d.breakers[k]
	var c: Vector3 = d.cage
	var h: Vector2 = d.cage_half
	spots["cage"] = Vector3(c.x + h.x + 1.0, 0, c.z)
	if not lab._in_room(spots.cage):
		spots["cage"] = Vector3(c.x - h.x - 1.0, 0, c.z)
	spots["outside"] = Vector3(-60, 0, 60)


## [name, enabled() -> bool, apply()]. E at a spot does what Game._press_e does with Lab: near(), then its use.
## The rest are the game's own calls into Lab and when it makes them (scripts/game.gd _lab_frame, scripts/edmund.gd).
func _list_actions() -> void:
	actions = []
	actions.append(["monks solved", func() -> bool: return not lab.solved, func() -> void: lab.solved = true])
	actions.append(["mill powered", func() -> bool: return not lab.powered, func() -> void: lab.powered = true])
	actions.append(["strongbox opened", func() -> bool: return lab.items.get("key", "") == "hidden",
		func() -> void: lab.reveal("key")])
	for s: String in spots:
		if s in ["outside", "item_ring"]:   # (the ring: taken, never given or asked for; nothing reads it)
			continue
		var at: Vector3 = spots[s]
		actions.append(["E at " + s, func() -> bool: return not lab.near(at).is_empty(),
			func() -> void: (lab.near(at).use as Callable).call()])
	actions.append(["%.0f s pass, he's by the cage" % DT, func() -> bool: return true,
		func() -> void: lab.update(DT, spots.cage)])
	actions.append(["%.0f s pass, he's away" % DT, func() -> bool: return true,
		func() -> void: lab.update(DT, spots.outside)])
	# Edmund turns (OUT_WAIT 10.6 s + TURN_T 4.5 s after he's out) long after the pylons wake (WAKE_AFTER 3.6 s).
	actions.append(["Edmund turns: the fight", func() -> bool: return lab.state == "freed" and lab._freed_t < 0.0,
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
	# He's hurt only while no pylon feeds him (Edmund.on_damage), so that's when he can die.
	actions.append(["he dies", func() -> bool: return lab.state == "fight" and lab.fed() == 0,
		func() -> void: lab.finish(spots.cage)])


func _snapshot() -> Dictionary:
	var s := {}
	for v: String in TRACKED:
		if v == "data":
			continue
		var val = lab.get(v)
		s[v] = val.duplicate(true) if (val is Array or val is Dictionary) else val
	s["@items_data"] = (lab.data.get("items", {}) as Dictionary).duplicate(true)
	s["@door"] = [door.open, door.get("closing", false), door.get("live", -1)]
	s["@cage"] = [cage_gate.open, cage_gate.get("live", -1)]
	return s


func _restore(s: Dictionary) -> void:
	for v: String in TRACKED:
		if v == "data":
			continue
		var val = s[v]
		lab.set(v, val.duplicate(true) if (val is Array or val is Dictionary) else val)
	lab.data.items = (s["@items_data"] as Dictionary).duplicate(true)
	door.open = s["@door"][0]
	door.closing = s["@door"][1]
	door.live = s["@door"][2]
	cage_gate.open = s["@cage"][0]
	cage_gate.live = s["@cage"][1]


static func _r(x: float) -> float:
	return -1.0 if x < 0.0 else (INF if is_inf(x) else snappedf(x, 0.001))


## The state the quest's logic can tell apart. Timers that only count up past their last use are cut to their sentinel.
## Left out, because nothing the properties depend on reads them: `solved` and `powered` once the door's open (only
## `near` reads them, and only while sealed), `met` past "open" (only `update` reads it, in "open"), and which tanks
## have burst (only the bursting reads it).
## In the fight its countdowns (a pylon's reboot, his pain, the channels' cycle) are kept only coarsely: a pylon down
## or about to come back, in pain or not. States that differ only in how far a countdown has run are explored once,
## so a pass covers every order of events in the fight, not every timing of them.
func _key() -> String:
	var py: Array = []
	var fight := lab.state == "fight"
	for p: Dictionary in lab.pylons:
		var t := float(p.t)
		py.append([p.up, int(p.hits), 0.0 if p.up else (("back soon" if t <= Lab.WARN_T else "down") if fight else _r(t))])
	var sp: Array = []
	for x: Dictionary in lab._sparks:
		sp.append([int(x.i), _r(float(x.t))])
	var lv: Array = []
	for t in lab._lever_t:
		lv.append(_r(float(t)))
	var it: Array = []
	for id: String in lab.items:
		it.append(id + "=" + String(lab.items[id]))
	it.sort()
	var channels_live := lab.flooded or lab._surge
	var sealed := lab.state == "sealed"
	return var_to_str([lab.state, lab.cage_live, lab.met if lab.state == "open" else false,
		lab.solved if sealed else true, lab.powered if sealed else true, lab.last_read, it,
		_r(lab._freed_t), lv, sp, _r(lab._flare_t), lab.alarm_t >= 0.0, lab._surge, py, lab.pain_t >= 0.0 if fight else _r(lab.pain_t),
		lab.flooded, lab.channel_phase, _r(lab.channel_t) if channels_live and not fight else 0.0, door.open, cage_gate.open])


func _check() -> String:
	if door.open != (lab.state in DOOR_OPEN_IN):
		return "TRAP_DOOR: state %s with the lab door %s" % [lab.state, "open" if door.open else "shut"]
	if (lab.alarm_t >= 0.0) != (lab.state in TRAPPED_IN):
		return "ALARM: state %s with the alarm %s" % [lab.state, "on" if lab.alarm_t >= 0.0 else "off"]
	if cage_gate.open != (lab.state in CAGE_OPEN_IN):
		return "CAGE: state %s with the cage %s" % [lab.state, "open" if cage_gate.open else "shut"]
	if lab.state == "done" and lab.fed() > 0:
		return "DARK_AFTER: he's dead and %d pylon(s) up" % lab.fed()
	return ""


## Breadth first over every reachable state: the first violation found is at its shortest path.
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
			(a[2] as Callable).call()
			lab.events.clear()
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


## The first state (in breadth-first order, so the shortest path) from which no path leads to a done state; -1 if none.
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


## Replays a path from the start so the report can describe the state it ends in.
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
		print("PASS: %d wirings, %d states%s, %d ms" % [r.wirings_checked, r.states,
			" (BOUNDED: hit --max-states, not every state was explored)" if r.bounded else "", r.ms])
	elif r.has("error"):
		print("ERROR: ", r.error)
	else:
		var v: Dictionary = r.violation
		print("FAIL (wiring %s, seed %d): %s" % [v.wiring, v.seed, v.why])
		print("shortest path from the start (%d steps):" % (v.path as Array).size())
		var n := 1
		for step: String in v.path:
			print("  %2d. %s" % [n, step])
			n += 1
	var dir := ProjectSettings.globalize_path("res://.verify/formal")
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(dir + "/lab_quest.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(r, "  "))
	f.close()
	quit(0 if r.pass else 1)
