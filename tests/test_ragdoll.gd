extends RefCounted
## Ragdolls on Jolt: falling limp, joints holding, walls and roofs holding, severing, the corpse cap.
## Physics tests await real physics frames: run the suite with --fixed-fps 60.

var looks: Array = []
var defs: Array = []
var clips: ZombieClips


func setup() -> void:
	looks = Zombie.load_looks(null)
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/slice/meta.json"))
	defs = meta.zombie.parts
	clips = ZombieClips.load_file()


func teardown() -> void:
	for l: Node in looks:
		if is_instance_valid(l):
			l.free()
	looks.clear()


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _steps(n: int) -> void:
	for i in n:
		await _tree().physics_frame


func _world(cols := [], roofs := {}) -> Array:
	var w := PhysicsWorld.new()
	_tree().root.add_child(w)
	w.build(cols, roofs)
	var c := Corpses.new()
	c.world = w
	_tree().root.add_child(c)
	return [w, c]


func _free(nodes: Array) -> void:
	for n: Node in nodes:
		n.queue_free()


func _zombie(at: Vector3, corpses: Corpses, facing := 0.0) -> Zombie:
	var z := Zombie.new()
	z.corpses = corpses
	_tree().root.add_child(z)
	z.setup((looks[randi() % looks.size()] as Node3D).duplicate(), defs, clips, "walker", 90.0, at, false,
		at + Vector3(sin(facing), 0, cos(facing)))
	return z


## A box "corpse" of one torso-sized part (cheap, for counting).
func _box_ragdoll(corpses: Corpses, at: Vector3) -> Ragdoll:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.5, 0.68, 0.28)
	m.mesh = bm
	_tree().root.add_child(m)
	m.global_position = at
	return corpses.make([{ "name": "torso", "def": { "size": [0.5, 0.68, 0.28], "mass": 6.0 }, "mesh": m,
		"joint": at, "parent": "" }], 1.0, Vector3.ZERO)


func _room(x0: float, z0: float, w: float, h: float) -> Array:
	var t := 0.3
	var x1 := x0 + w
	var z1 := z0 + w
	return [
		{ "type": "box", "min": [x0 - t, z0 - t], "max": [x1 + t, z0], "h": h, "kind": "building" },
		{ "type": "box", "min": [x0 - t, z1], "max": [x1 + t, z1 + t], "h": h, "kind": "building" },
		{ "type": "box", "min": [x0 - t, z0], "max": [x0, z1], "h": h, "kind": "building" },
		{ "type": "box", "min": [x1, z0], "max": [x1 + t, z1], "h": h, "kind": "building" },
	]


func test_falls_limp_and_stays_jointed() -> String:
	var wc := _world()
	var c: Corpses = wc[1]
	var z := _zombie(Vector3.ZERO, c)
	var rd := z.die(Vector3.ZERO, 0.0)
	z.queue_free()
	await _steps(150)
	var out := ""
	var torso: RigidBody3D = rd.part("torso").body
	if torso.global_position.y > 0.6:  # standing it'd be ~1.1
		out = "still up: torso at %.2f" % torso.global_position.y
	for p in rd.parts:
		var y := (p.body as Node3D).global_position.y
		if out == "" and y < -0.02:
			out = "%s under the ground (%.2f)" % [p.name, y]
		var gap := rd.joint_gap(p.name)
		if out == "" and gap > 0.05:
			out = "%s joint pulled %.3f apart" % [p.name, gap]
	if out == "" and rd.parts.size() != 10:
		out = "%d parts" % rd.parts.size()
	_free(wc)
	return out


func test_walls_and_roofs_hold_flung_bodies() -> String:
	var cols: Array = []
	var roofs := {}
	var rooms: Array = []
	for k in 3:
		var x0 := k * 12.0
		cols.append_array(_room(x0, 0, 6.0, 2.6))
		roofs["r%d" % k] = { "kind": "zone", "h": 2.6, "rects": [[x0, x0 + 6.0, 0, 6.0]] }
		rooms.append(Rect2(x0, 0, 6, 6))
	var wc := _world(cols, roofs)
	var c: Corpses = wc[1]
	var rds: Array = []
	for k in 3:
		var r: Rect2 = rooms[k]
		for i in 12:
			var at := Vector3(r.position.x + randf_range(1.0, 5.0), 0, r.position.y + randf_range(1.0, 5.0))
			var z := _zombie(at, c, randf() * TAU)
			var rd := z.die(Vector3.ZERO, 0.0)
			z.queue_free()
			rd.add_velocity(Vector3(randf_range(-1, 1), randf_range(0.2, 1.0), randf_range(-1, 1)).normalized() * 40.0)
			rds.append([rd, r])
	await _steps(240)
	var out := ""
	for e in rds:
		var rd: Ragdoll = e[0]
		var r: Rect2 = e[1]
		for p in rd.parts:
			var b: Vector3 = (p.body as Node3D).global_position
			if b.x < r.position.x or b.x > r.end.x or b.z < r.position.y or b.z > r.end.y or b.y < -0.05 or b.y > 2.6:
				out = "%s got out of its room to %s (room %s)" % [p.name, b, r]
				break
		if out != "":
			break
	_free(wc)
	return out


func test_sever_cuts_a_part_loose() -> String:
	var wc := _world()
	var c: Corpses = wc[1]
	var z := _zombie(Vector3(0, 0, 0), c)
	var rd := z.die(Vector3.ZERO, 0.0)
	z.queue_free()
	if not rd.sever("armUL") or rd.sever("armUL"):
		_free(wc)
		return "sever didn't report once"
	var arm: RigidBody3D = rd.part("armUL").body
	rd.impulse("armUL", Vector3(8, 4, 0), arm.global_position)
	await _steps(60)
	var torso: RigidBody3D = rd.part("torso").body
	var d := arm.global_position.distance_to(torso.global_position)
	var fore := rd.joint_gap("armLL")
	_free(wc)
	if d < 1.0:
		return "arm still at the shoulder (%.2f m)" % d
	return "" if fore >= 0.0 and fore < 0.05 else "forearm came off the arm too (%.3f)" % fore


func test_speed_is_capped() -> String:
	var wc := _world()
	var c: Corpses = wc[1]
	var rd := _box_ragdoll(c, Vector3(0, 3, 0))
	rd.add_velocity(Vector3(0, 0, 300))
	var v := (rd.main().body as RigidBody3D).linear_velocity.length()
	_free(wc)
	return "" if v <= Ragdoll.MAX_SPEED + 1e-3 else "speed %.1f" % v


func test_oldest_corpse_sinks_past_the_cap() -> String:
	var wc := _world()
	var c: Corpses = wc[1]
	var first := _box_ragdoll(c, Vector3(0, 0.5, 0))
	for i in Corpses.MAX:
		_box_ragdoll(c, Vector3(2.0 + (i % 6) * 1.5, 0.5, (i / 6) * 1.5))
	var sinking := first.sinking > 0.0
	await _steps(int((Ragdoll.SINK_TIME + 0.3) * 60.0))
	var freed := not is_instance_valid(first)
	var n := c.list.size()
	_free(wc)
	if not sinking:
		return "oldest didn't start sinking"
	return "" if freed and n == Corpses.MAX else "freed %s, %d left" % [freed, n]
