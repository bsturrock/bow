extends RefCounted
## Sfx: every cue has its takes, arrow events map to the right impact, footsteps land with the feet.


func _sfx() -> Sfx:
	var s := Sfx.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(s)
	return s


func test_every_cue_loads() -> String:
	var s := _sfx()
	for cue: String in Sfx.CUES:
		var want: int = Sfx.CUES[cue].files.size()
		if Sfx.CUES[cue].has("synth") and s.streams[cue].is_empty():
			continue   # its files wait on the user's say-so; a stand-in plays (test_stand_ins_synthesise)
		if s.streams[cue].size() != want:
			return "%s: %d of %d takes loaded" % [cue, s.streams[cue].size(), want]
	return ""


## Every cue still waiting on its files has a stand-in that builds (Tones).
func test_stand_ins_synthesise() -> String:
	for cue: String in Sfx.CUES:
		if Sfx.CUES[cue].has("synth"):
			var w := Tones.make(String(Sfx.CUES[cue].synth))
			if w == null or w.data.size() < 200:
				return "%s: no stand-in (%s)" % [cue, Sfx.CUES[cue].synth]
	return ""


func test_arrow_events_pick_impact_by_surface() -> String:
	var s := _sfx()
	s.arrow_events([
		{ "kind": "stick", "surface": "flesh", "point": Vector3(0, 0, 0) },
		{ "kind": "pass", "surface": "flesh", "point": Vector3(10, 0, 0) },
		{ "kind": "stick", "surface": "wood", "point": Vector3(20, 0, 0) },
		{ "kind": "bounce", "surface": "stone", "point": Vector3(30, 0, 0) },
		{ "kind": "stick", "surface": "metal", "point": Vector3(40, 0, 0) },
		{ "kind": "stick", "surface": "earth", "point": Vector3(50, 0, 0) },
		{ "kind": "stick", "surface": "jelly", "point": Vector3(60, 0, 0) },
	])
	var want := ["hit_flesh", "hit_flesh", "hit_wood", "hit_stone", "hit_metal", "hit_earth", "hit_earth"]
	return "" if s.played == want else "played %s" % [s.played]


func test_shoot_plays_string_and_flight_on_the_arrow() -> String:
	var s := _sfx()
	var arrow := Node3D.new()
	s.add_child(arrow)
	s.shoot(Vector3.ZERO, { "node": arrow })
	if s.played != ["shoot", "flight"]:
		return "played %s" % [s.played]
	return "" if arrow.get_child_count() == 1 else "flight not riding the arrow"


func test_a_step_on_the_floor_under_it() -> String:
	var s := _sfx()
	var floor := func(p: Vector3) -> String: return "stone" if p.x > 5.0 else "earth"
	s.step(Vector3(1, 0, 0), false, floor)
	s.step(Vector3(6, 0, 0), true, floor)
	s.step(Vector3(6, 0, 0), false, func(_p: Vector3) -> String: return "jelly")
	s.step(Vector3(6, 0, 0), false, func(_p: Vector3) -> String: return "tile")
	var want := ["step_dry_grass", "step_stone", "step_dry_grass", "step_tile"]
	return "" if s.played == want else "played %s" % [s.played]


## The hunter's legs: a footfall each time a foot comes down, walking or backpedalling, none standing.
func test_footfalls_follow_the_legs() -> String:
	var rig := HunterRig.new()
	for n: String in ["legUL", "legLL", "legUR", "legLR"]:
		rig.P[n] = Node3D.new()
		rig.order[n] = "XYZ"
		rig.eul[n] = Vector3.ZERO
	var dt := 1.0 / 60.0
	var count := func(v: float, secs: float) -> int:
		var n := 0
		for i in roundi(secs / dt):
			rig.gait(v * dt, absf(v), dt, 0.0)
			n += rig.stepped
		return n
	count.call(3.2, 2.0)   # settle into the stride
	var fwd: int = count.call(3.2, 10.0)
	var want := 32.0 * rig.duty / (rig.leg * sin(rig.sw))   # two footfalls a cycle
	var back: int = count.call(-3.2, 10.0)
	count.call(0.0, 1.0)
	var still: int = count.call(0.0, 2.0)
	for n: String in rig.P:
		(rig.P[n] as Node).free()
	if absf(fwd - want) > 2.0:
		return "%d footfalls over 32 m, the legs make %.1f" % [fwd, want]
	if absf(back - want) > 3.0:
		return "%d backpedalling, want %.1f" % [back, want]
	return "" if still == 0 else "%d footfalls standing still" % still


func test_never_same_take_twice_in_a_row() -> String:
	var s := _sfx()
	var prev := -1
	for i in 40:
		s.play("step_dry_grass", Vector3.ZERO)
		if s.last_take.step_dry_grass == prev:
			return "take %d repeated" % prev
		prev = s.last_take.step_dry_grass
	return ""


## An explosion plays its firecracker layer and the low-passed boom alongside, in a body the wet splat too; the user's four-layer one is a backup behind
## layered_blasts (all four in a body, the three dry ones in the ground).
func test_layered_cue_plays_its_partners() -> String:
	var s := _sfx()
	s.play("blast", Vector3.ZERO)
	s.play("blast_ground", Vector3.ZERO)
	if s.played != ["blast", "explosion", "explosion_sub", "blast_wet", "blast_ground", "explosion", "explosion_sub"]:
		return "the explosion: %s" % [s.played]
	s.played.clear()
	s.layered_blasts = true
	s.play("blast", Vector3.ZERO)
	if s.played != ["blast_layers", "boom_fire", "boom_grenade", "boom_powder"]:
		return "four layers in a body: %s" % [s.played]
	s.played.clear()
	s.play("blast_ground", Vector3.ZERO)
	return "" if s.played == ["blast_ground_layers", "boom_fire", "boom_powder"] else "in the ground: %s" % [s.played]



## A volley's arrows landing together are one impact, not a flam that sounds like an echo; the same
## impact elsewhere still plays.
func test_impacts_landing_together_are_one_sound() -> String:
	var s := _sfx()
	s.arrow_events([
		{ "kind": "stick", "surface": "earth", "point": Vector3(0, 0, 0) },
		{ "kind": "stick", "surface": "earth", "point": Vector3(1.2, 0, 0) },
		{ "kind": "stick", "surface": "earth", "point": Vector3(-1.1, 0, 0.4) },
		{ "kind": "stick", "surface": "earth", "point": Vector3(12, 0, 0) },
	])
	return "" if s.played == ["hit_earth", "hit_earth"] else "played %s" % [s.played]


## A landed arrow's whoosh fades out with it (the trimmed takes still ran on after a short flight). A
## perked arrow sounds like any other in flight for now: its element is heard where it lands.
func test_a_landed_arrows_flight_sound_goes() -> String:
	var s := _sfx()
	var arrow := Node3D.new()
	s.add_child(arrow)
	s.shoot(Vector3.ZERO, { "node": arrow, "burn": true })
	if s.played != ["shoot", "flight"] or arrow.get_child_count() != 1:
		return "riding: %s, %d" % [s.played, arrow.get_child_count()]
	s.arrow_events([{ "kind": "stick", "surface": "earth", "point": Vector3.ZERO, "node": arrow }])
	for i in 12:
		await (Engine.get_main_loop() as SceneTree).process_frame
	return "" if arrow.get_child_count() == 0 else "%d still riding the landed arrow" % arrow.get_child_count()



## Indoors a sound rings: the chapel's hall or a wood-floored room, blasts through the shelf first.
func test_indoor_sounds_ring() -> String:
	var s := _sfx()
	s.space_at = func(p: Vector3) -> String: return "hall" if p.x < 0.0 else ("room" if p.x < 10.0 else "")
	var out: Array = []
	for at: Vector3 in [Vector3(-5, 0, 0), Vector3(5, 0, 0), Vector3(20, 0, 0)]:
		out.append(String(s.play("hit_flesh", at).bus))
	out.append(String(s.play("blast_ground", Vector3(-5, 0, 0)).bus))
	if out != ["Hall", "Room", "Master", "BlastHall"]:
		return "buses %s" % [out]
	for bus: String in ["Hall", "Room", "BlastHall", "BlastRoom"]:
		if AudioServer.get_bus_index(bus) < 0:
			return "no %s bus" % bus
	return "" if AudioServer.get_bus_effect(AudioServer.get_bus_index("Hall"), 0) is AudioEffectReverb else "the hall has no reverb"
