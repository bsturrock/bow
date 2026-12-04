extends RefCounted
## Zombie: chasing, swiping on the clip's hit frame, walls, stagger, rising, hit boxes, death.

const DT := 1.0 / 30.0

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


func _grid(cols := []) -> WorldGrid:
	var g := WorldGrid.new(cols)
	g.bounds = Rect2(-30, -30, 60, 60)
	return g


func _zombie(variant: String, at: Vector3, rising := false, face := Vector3.ZERO) -> Zombie:
	var z := Zombie.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(z)
	z.setup((looks[0] as Node3D).duplicate(), defs, clips, variant, 90.0, at, rising, face)
	return z


func _player(at: Vector3) -> Player:
	var p := Player.new()
	p.pos = at
	return p


func _ctx(pl: Player, grid: WorldGrid, nav: Nav, zs: Array, hits: Array) -> Dictionary:
	return { "player": pl, "grid": grid, "nav": nav, "others": zs,
		"hurt_player": func(d: float, src: Zombie) -> void: hits.append([d, src]) }


func _run(z: Zombie, ctx: Dictionary, secs: float) -> void:
	for i in int(round(secs / DT)):
		z.update(DT, ctx)


func test_walker_closes_distance() -> String:
	var grid := _grid()
	var nav := Nav.new(grid, grid.bounds)
	var pl := _player(Vector3(0, 0, 10))
	nav.update(0, 10)
	var z := _zombie("walker", Vector3.ZERO)
	var hits: Array = []
	var ctx := _ctx(pl, grid, nav, [z], hits)
	var t := 0.0
	while z.dist > 1.2 and t < 30.0:
		z.update(DT, ctx)
		t += DT
	var want := (10.0 - 1.2) / z.speed
	z.queue_free()
	return "" if t > want * 0.95 and t < want * 1.15 + 0.4 else "took %.2f s, expected about %.2f" % [t, want]


func test_swipes_every_second_on_the_hit_frame() -> String:
	var grid := _grid()
	var pl := _player(Vector3.ZERO)
	var z := _zombie("walker", Vector3(0, 0, 0.9))
	var hits: Array = []
	var ctx := _ctx(pl, grid, null, [z], hits)
	var times: Array = []
	var t := 0.0
	while t < 3.5:
		var n := hits.size()
		z.update(DT, ctx)
		t += DT
		if hits.size() > n:
			times.append(t)
	z.queue_free()
	if hits.size() != 3:
		return "%d hits at %s" % [hits.size(), times]
	if float(hits[0][0]) != float(Zombie.VARIANTS.walker.dmg):
		return "dmg %s" % hits[0][0]
	# timer 0.6 s, then the blow lands one wind-up later; one swing a second after that
	if absf(times[0] - (0.6 + Zombie.WINDUP)) > 0.1 or absf(times[1] - times[0] - 1.0) > 0.1:
		return "hit times %s" % [times]
	return ""


func test_wall_stops_swipe() -> String:
	var grid := _grid([{ "type": "box", "min": [-2, 0.45], "max": [2, 0.7], "h": 2.5, "kind": "building" }])
	var pl := _player(Vector3.ZERO)
	var z := _zombie("walker", Vector3(0, 0, 1.2))
	var hits: Array = []
	_run(z, _ctx(pl, grid, null, [z], hits), 3.0)
	z.queue_free()
	return "" if hits.is_empty() else "%d hits through the wall" % hits.size()


func test_stepping_back_dodges() -> String:
	var grid := _grid()
	var pl := _player(Vector3.ZERO)
	var z := _zombie("walker", Vector3(0, 0, 0.9))
	var hits: Array = []
	var ctx := _ctx(pl, grid, null, [z], hits)
	var t := 0.0
	while z.atk < 0.0 and t < 2.0:
		z.update(DT, ctx)
		t += DT
	pl.pos = Vector3(0, 0, -2.0)    # hunter steps away during the wind-up
	_run(z, ctx, Zombie.WINDUP + 0.1)
	z.queue_free()
	return "" if hits.is_empty() else "hit anyway"


func test_stagger_slows() -> String:
	var grid := _grid()
	var pl := _player(Vector3.ZERO)
	var z := _zombie("walker", Vector3(0, 0, 8))
	z.stagger = 0.6
	var hits: Array = []
	var p0 := z.pos
	_run(z, _ctx(pl, grid, null, [z], hits), 0.4)
	var moved := z.pos.distance_to(p0)
	z.queue_free()
	return "" if moved < 0.1 * z.speed * 0.4 + 0.02 else "moved %.3f" % moved


func test_rising_takes_a_second_and_a_half() -> String:
	var grid := _grid()
	var pl := _player(Vector3.ZERO)
	var z := _zombie("walker", Vector3(0, 0, 0.9), true, pl.pos)
	var hits: Array = []
	var ctx := _ctx(pl, grid, null, [z], hits)
	_run(z, ctx, 1.4)
	var y_mid := z.pos.y
	_run(z, ctx, 0.2)
	var y_end := z.pos.y
	z.queue_free()
	if y_mid >= 0.0:
		return "out of the ground too soon (y %.2f)" % y_mid
	if not hits.is_empty():
		return "swiped while rising"
	return "" if y_end == 0.0 else "still rising (y %.2f)" % y_end


func test_ray_hits_parts() -> String:
	var grid := _grid()
	var pl := _player(Vector3(0, 0, 10))
	var z := _zombie("walker", Vector3.ZERO)
	var hits: Array = []
	z.update(DT, _ctx(pl, grid, null, [z], hits))
	var out := ""
	# from above for the head, from behind for the torso, from its own side for the left shin
	for probe in [["head", Vector3(0, 3, 0)], ["torso", Vector3(0, 0, -3)], ["legLL", Vector3(3, 0, 0)]]:
		var part: String = probe[0]
		var c := z.meshes[z.parts.find(part)].global_transform.origin
		var r := z.ray(c + probe[1], c - probe[1])
		if r.is_empty() or r.part != part:
			out = "%s ray got %s" % [part, r.get("part", "nothing")]
			break
	if out == "" and not z.ray(Vector3(-3, 3, 0), Vector3(3, 3, 0)).is_empty():
		out = "hit above the head"
	z.queue_free()
	return out


func test_dies_into_a_ragdoll() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var w := PhysicsWorld.new()
	tree.root.add_child(w)
	w.build([])
	var grid := _grid()
	var pl := _player(Vector3(0, 0, 10))
	var z := _zombie("walker", Vector3.ZERO)
	var hits: Array = []
	var ctx := _ctx(pl, grid, null, [z], hits)
	_run(z, ctx, 0.5)  # walking: the body keeps that momentum
	var rd := z.die(Vector3(0, 0, 1), 0.5)
	var out := ""
	if not z.gone():
		out = "zombie node not done with"
	elif rd == null or rd.parts.size() != 10:
		out = "ragdoll %s" % rd
	elif z.ray(Vector3(0, 3, 0), Vector3(0, -1, 0)).size() > 0:
		out = "zombie still has hit boxes"
	else:
		for i in 180:
			await tree.physics_frame
		var t: Vector3 = (rd.part("torso").body as Node3D).global_position
		if t.y > 0.6:  # standing it'd be ~1.1
			out = "torso still up at %.2f" % t.y
		elif t.z < 0.05:
			out = "lost its walking momentum (z %.2f)" % t.z
	z.queue_free()
	if rd:
		rd.queue_free()
	w.queue_free()
	return out
