class_name Gates
extends Node3D
## The paid gates between a map's areas (web map.js gates). Each starts shut: its collider in the walk
## grid, a static body for ragdolls, a block and a cost label in the scene. Buying one (in reach, with
## the points) takes them away, rebuilds nav round it and opens the area behind it. Spawns there come
## live by themselves, since zombies only rise where nav reaches the hunter. A gate with a `lock` (the
## smithy's door) has no cost and no label and can't be bought: Quests opens it.

const REACH := 1.2              # m from the gate's collider to the hunter: right up to it
const OPEN_T := 0.8             # seconds the block takes to drop away
const BRICK_T := 1.6            # seconds a broken wall's bricks take to fly and settle
const BRICK := ["#6a4a3a", "#5e3f31", "#76523f", "#553a2e", "#644437"]
const MORTAR := "#3a3129"

signal opened(gate: Dictionary)

var list: Array = []            # MapBuilder gates + { live, body, node, label, open, anim }
var grid: WorldGrid
var nav: Nav                    # set once the horde has one
var after_open: Callable        # e.g. the sight lines and the dark map catching up


func setup(gates_: Array, grid_: WorldGrid, with_bodies := true) -> Gates:
	grid = grid_
	for src: Dictionary in gates_:
		var g := src.duplicate()
		g.live = grid.add(g.collider)
		g.open = false
		g.anim = 0.0
		g.node = _block(g)
		add_child(g.node)
		if with_bodies:
			g.body = _body(g)
			add_child(g.body)
		list.append(g)
	return self


func _block(g: Dictionary) -> Node3D:
	if g.style == "cell":
		return _cell(g)
	if g.style == "bricks":
		return _bricks(g)
	var root := Node3D.new()
	var c: Dictionary = g.collider
	var lo := Vector3(float(c.min[0]), 0, float(c.min[1]))
	var hi := Vector3(float(c.max[0]), float(c.h), float(c.max[1]))
	var color: String = { "door": "#5a3d24", "bramble": "#2f4a24", "carts and hay": "#8a6a3a", "vines": "#5a3d24" }.get(g.style, "#6a5a44")
	var door: bool = g.building != ""
	# a door fills its frame up to the lintel (MapBuilder._door_frame): any higher and its faces lie
	# flush with the lintel's and flicker
	var top := hi.y if not door else minf(hi.y, 2.4) - 0.22
	if door:   # and a little behind the frame's faces, for the same reason
		if g.axis == "x":
			lo.z += 0.03
			hi.z -= 0.03
		else:
			lo.x += 0.03
			hi.x -= 0.03
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(hi.x - lo.x, top, hi.z - lo.z)
	mi.mesh = bm
	mi.position = Vector3((lo.x + hi.x) / 2.0, top / 2.0, (lo.z + hi.z) / 2.0)
	mi.material_override = Grey.mat(color)
	root.add_child(mi)
	if g.get("double", false):
		# two leaves: a dark seam down the middle, an iron ring either side of it, standing proud of both faces
		var along := Vector3(1, 0, 0) if g.axis == "x" else Vector3(0, 0, 1)
		var across := Vector3(0, 0, 1) if g.axis == "x" else Vector3(1, 0, 0)
		var depth := (hi - lo).dot(across) + 0.04
		var bits := [
			[mi.position, along * 0.05 + Vector3(0, top, 0), "#2a1c10"],
			[Vector3(mi.position.x, 1.05, mi.position.z) - along * 0.3, along * 0.12 + Vector3(0, 0.12, 0), "#2e2f33"],
			[Vector3(mi.position.x, 1.05, mi.position.z) + along * 0.3, along * 0.12 + Vector3(0, 0.12, 0), "#2e2f33"],
		]
		for b: Array in bits:
			var part := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = (b[1] as Vector3) + across * depth
			part.mesh = pm
			part.position = b[0]
			part.material_override = Grey.mat(String(b[2]))
			root.add_child(part)
	if g.style == "vines":   # a door under them (the machete clears them: Shrine; then E opens it)
		_vines(root, mi.position, Vector3(hi.x - lo.x, top, hi.z - lo.z), g.axis == "x")
	var label := Label3D.new()
	label.text = "%s\n%d" % [String(g.name).to_upper(), int(g.cost)]
	label.font_size = 40
	label.pixel_size = 0.012
	label.outline_size = 10
	label.modulate = Color("#ffcf7a")
	label.outline_modulate = Color(0, 0, 0, 0.8)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.position = Vector3((lo.x + hi.x) / 2.0, 3.4, (lo.z + hi.z) / 2.0)
	label.visible = String(g.get("lock", "")) == ""
	root.add_child(label)
	g.label = label
	return root


## A barred cell door (along x), hung from `hinge`: uprights, three bands, a hasp and a padlock (its child
## "Lock", which Quests drops when it's smashed). It swings in on the hinge as it opens (_process).
func _cell(g: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.position = g.hinge
	var w := float(g.width)
	var h := float(g.collider.h) - 0.1
	var parts: Array = []
	var x := 0.08
	while x < w - 0.04:
		parts.append([Vector3(x, h / 2.0, 0), Vector3(0.045, h, 0.045), "#2a2b2f"])
		x += 0.17
	for y: float in [0.12, 1.05, h - 0.06]:
		parts.append([Vector3(w / 2.0, y, 0), Vector3(w - 0.04, 0.06, 0.06), "#2a2b2f"])
	parts.append([Vector3(w - 0.08, 1.05, 0.06), Vector3(0.12, 0.16, 0.04), "#3a3836"])   # the hasp
	for p: Array in parts:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = p[1]
		mi.mesh = bm
		mi.position = p[0]
		mi.material_override = Grey.mat(String(p[2]))
		root.add_child(mi)
	var lock := Node3D.new()
	lock.name = "Lock"
	lock.position = Vector3(w - 0.08, 0.95, 0.11)
	for p: Array in [[Vector3(0, 0, 0), Vector3(0.12, 0.13, 0.06), "#5a4a32"], [Vector3(0, 0.1, 0), Vector3(0.09, 0.08, 0.025), "#3a3836"]]:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = p[1]
		mi.mesh = bm
		mi.position = p[0]
		mi.material_override = Grey.mat(String(p[2]))
		lock.add_child(mi)
	root.add_child(lock)
	var label := Label3D.new()
	label.visible = false
	root.add_child(label)
	g.label = label
	return root


## A bricked-up doorway: courses of brick on a bed of mortar, filling the gap to the head of the old door ("Wall").
## Broken (Quests.smash_wall, which sets `push`, the side they go to: +1 or -1 along the wall's normal), it's gone
## and its middle flies through as chunks that tumble and settle as rubble ("Chunks"); ragged bricks stay in the
## jambs and under the head ("Broken").
func _bricks(g: Dictionary) -> Node3D:
	var root := Node3D.new()
	var r: Array = g.rect
	var vert := String(g.axis) == "z"
	var e := (float(r[0]) + float(r[2])) / 2.0 if vert else (float(r[1]) + float(r[3])) / 2.0
	var a := float(r[1]) if vert else float(r[0])
	var b := float(r[3]) if vert else float(r[2])
	var t := float(g.get("thick", 0.3)) - 0.04
	var top := 2.39
	var at := func(s_: float, y: float, n: float) -> Vector3:
		return Vector3(e + n, y, s_) if vert else Vector3(s_, y, e + n)
	var sz := func(ss: float, sy: float, sn: float) -> Vector3:
		return Vector3(sn, sy, ss) if vert else Vector3(ss, sy, sn)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(g.id) * 7919
	var sh := Shapes.new()
	var wall := Node3D.new()
	wall.name = "Wall"
	root.add_child(wall)
	var broken := Node3D.new()
	broken.name = "Broken"
	broken.visible = false
	root.add_child(broken)
	var st := Shapes.begin()
	var bst := Shapes.begin()
	sh.ob(st, at.call((a + b) / 2.0, top / 2.0, 0.0), sz.call(b - a, top, t), Vector3.ZERO, MORTAR)
	var course := 0.2
	var blen := 0.42
	var w := b - a
	var mid := (a + b) / 2.0
	var rows := int(round(top / course))
	var chunks: Array = []
	for k in rows:
		var y := k * course + course / 2.0
		var s0 := a - (blen / 2.0 if k % 2 == 1 else 0.0)
		# the hole: narrower at the top, a ragged line down each side
		var hole := w * (0.42 if k < rows - 2 else 0.3) + rng.randf_range(-0.12, 0.12)
		var s := s0
		while s < b - 0.01:
			var lo := maxf(s + 0.01, a + 0.005)
			var hi := minf(s + blen - 0.01, b - 0.005)
			if hi - lo > 0.05:
				var c := String(BRICK[rng.randi() % BRICK.size()])
				var cs := (lo + hi) / 2.0
				for side: float in [-1.0, 1.0]:
					sh.ob(st, at.call(cs, y, side * (t / 2.0 + 0.006)), sz.call(hi - lo, course - 0.025, 0.014), Vector3.ZERO, c)
				if absf(cs - mid) > hole / 2.0 or k >= rows - 1:   # stays when broken
					sh.ob(bst, at.call(cs, y, 0.0), sz.call(hi - lo, course - 0.02, t + 0.01), Vector3.ZERO, c)
				elif chunks.size() < 40:
					chunks.append({ "p": at.call(cs, y, 0.0), "size": sz.call(hi - lo, course - 0.02, t * rng.randf_range(0.5, 1.0)),
						"c": c, "ax": Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized(),
						"spin": rng.randf_range(3.0, 9.0), "v": rng.randf_range(1.2, 3.6), "side": rng.randf_range(-0.9, 0.9), "up": rng.randf_range(0.0, 2.2) })
			s += blen
	sh.mesh(st, Grey.mat("#ffffff", "", true), wall)
	sh.mesh(bst, Grey.mat("#ffffff", "", true), broken)
	# rubble at the foot of the hole on both sides: low heaps of broken brick and mortar dust
	var rst := Shapes.begin()
	for side: float in [-1.0, 1.0]:
		for k in 7:
			var p: Vector3 = at.call(mid + rng.randf_range(-w * 0.35, w * 0.35), 0.05, side * rng.randf_range(0.2, 0.9))
			sh.ob(rst, p, sz.call(rng.randf_range(0.12, 0.3), rng.randf_range(0.06, 0.12), rng.randf_range(0.1, 0.25)),
				Vector3(rng.randf() * 0.3, rng.randf() * TAU, rng.randf() * 0.3), String(BRICK[k % BRICK.size()]))
		sh.ob(rst, at.call(mid, 0.012, side * 0.5), sz.call(w * 0.8, 0.02, 0.9), Vector3.ZERO, "#4a4038")
	sh.mesh(rst, Grey.mat("#ffffff", "", true), broken)
	var cn := Node3D.new()
	cn.name = "Chunks"
	cn.visible = false
	root.add_child(cn)
	for c: Dictionary in chunks:
		var cst := Shapes.begin()
		sh.ob(cst, Vector3.ZERO, c.size, Vector3.ZERO, String(c.c))
		var mi := sh.mesh(cst, Grey.mat("#ffffff", "", true), cn)
		mi.position = c.p
		c.node = mi
	sh.free_root()
	g.chunks = chunks
	g.normal = Vector3(1, 0, 0) if vert else Vector3(0, 0, 1)
	g.along = Vector3(0, 0, 1) if vert else Vector3(1, 0, 0)
	var label := Label3D.new()
	label.visible = false
	root.add_child(label)
	g.label = label
	return root


## The bricks this frame as the wall comes down: each chunk flies off through the hole (`push` side), tumbles,
## lands and slides to a stop.
func _bricks_fly(g: Dictionary, dt: float) -> void:
	var n: Node3D = g.node
	(n.get_node("Wall") as Node3D).visible = false
	(n.get_node("Broken") as Node3D).visible = true
	(n.get_node("Chunks") as Node3D).visible = true
	var push := float(g.get("push", 1.0))
	for c: Dictionary in g.chunks:
		var mi: MeshInstance3D = c.node
		if not c.has("vel"):
			c.vel = (g.normal as Vector3) * push * float(c.v) + (g.along as Vector3) * float(c.side) + Vector3(0, float(c.up), 0)
			c.rest = false
		if c.rest:
			continue
		var half := minf((c.size as Vector3).y, minf((c.size as Vector3).x, (c.size as Vector3).z)) / 2.0
		c.vel += Vector3(0, -9.8, 0) * dt
		mi.position += (c.vel as Vector3) * dt
		mi.rotate((c.ax as Vector3), float(c.spin) * dt)
		if mi.position.y < half:   # down: bounce a little, slide, stop
			mi.position.y = half
			c.vel = Vector3(c.vel.x * 0.45, absf(c.vel.y) * 0.25, c.vel.z * 0.45)
			c.spin = float(c.spin) * 0.4
			if (c.vel as Vector3).length() < 0.4 or g.anim >= 1.0:
				c.rest = true
				mi.rotation = Vector3(0, mi.rotation.y, 0)
		if float(g.anim) >= 1.0 and not c.rest:   # time's up: down where it is
			mi.position.y = half
			mi.rotation = Vector3(0, mi.rotation.y, 0)
			c.rest = true


## A door choked with vines (the groundskeeper's shed): strands hanging across it and leaves standing out from
## both faces. One mesh, the block's child "Vines" (Shrine hides it once they're cut through).
func _vines(root: Node3D, c: Vector3, size: Vector3, along_x: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var along := Vector3(1, 0, 0) if along_x else Vector3(0, 0, 1)
	var across := Vector3(0, 0, 1) if along_x else Vector3(1, 0, 0)
	var w := size.dot(along)
	var d := size.dot(across)
	var mm := MapMeshes.new()
	mm._role = MapMeshes.ROLE_FLOOR   # drawn (dimmed) even half inside a room he's never been in
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var greens := ["#2f5a24", "#3d6a2a", "#264a1e", "#4a7a30", "#355f26"]
	var put := func(at: Vector3, sz: Vector3, b: Basis, col: String) -> void:
		mm._obox(st, { "at": [at.x, at.y, at.z], "size": [sz.x, sz.y, sz.z], "rot": [b.get_euler().x, b.get_euler().y, b.get_euler().z],
			"color": col })
	var base := c - along * w / 2.0 - Vector3(0, size.y / 2.0, 0)
	for k in 9:   # strands, top to bottom, wandering
		var s := (k + 0.5) / 9.0 * w
		var p := base + along * s + Vector3(0, size.y + 0.1, 0)
		for side: float in [-1.0, 1.0]:
			var q0 := p + across * side * (d / 2.0 + 0.01)
			var y := size.y + 0.1
			while y > 0.05:
				var l := minf(0.3, y)
				var q1 := q0 + Vector3(0, -l, 0) + along * rng.randf_range(-0.1, 0.1)
				var dir := (q0 - q1).normalized()
				put.call((q0 + q1) / 2.0, Vector3(0.05, q0.distance_to(q1) + 0.02, 0.035), Basis(dir.cross(across).normalized(), dir, across), "#2a3a1c")
				for j in 3:
					var lp := q0.lerp(q1, rng.randf()) + along * rng.randf_range(-0.08, 0.08) + across * side * 0.02
					put.call(lp, Vector3(rng.randf_range(0.12, 0.2), rng.randf_range(0.08, 0.13), 0.03),
						Basis(along, Vector3.UP, across).rotated(across, rng.randf_range(-1.3, 1.3)), greens[rng.randi() % greens.size()])
				q0 = q1
				y -= l
	mm.root.free()
	var vm := MeshInstance3D.new()
	vm.name = "Vines"
	vm.mesh = st.commit()
	vm.material_override = Grey.mat("#ffffff", "", true)
	root.add_child(vm)


func _body(g: Dictionary) -> StaticBody3D:
	var c: Dictionary = g.collider
	var b := StaticBody3D.new()
	b.collision_layer = PhysicsWorld.LAYER_WORLD
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(float(c.max[0]) - float(c.min[0]), float(c.h), float(c.max[1]) - float(c.min[1]))
	cs.shape = bs
	cs.position = Vector3((float(c.min[0]) + float(c.max[0])) / 2.0, float(c.h) / 2.0, (float(c.min[1]) + float(c.max[1])) / 2.0)
	b.add_child(cs)
	return b


## The nearest shut gate within reach of a point, {} if none.
func near(pos: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var bd := REACH
	for g: Dictionary in list:
		if g.open:
			continue
		var c: Dictionary = g.collider
		var q := Vector2(clampf(pos.x, float(c.min[0]), float(c.max[0])), clampf(pos.z, float(c.min[1]), float(c.max[1])))
		var d := q.distance_to(Vector2(pos.x, pos.z))
		if d < bd:
			bd = d
			best = g
	return best


## Pay for a gate: its cost if `points` cover it (and it opens), else 0.
func buy(g: Dictionary, points: int) -> int:
	if g.is_empty() or g.open or points < int(g.cost) or String(g.get("lock", "")) != "":
		return 0
	open(g)
	return int(g.cost)


func open(g: Dictionary) -> void:
	if g.open:
		return
	g.open = true
	grid.remove(g.live)
	if g.has("body"):
		g.body.queue_free()
		g.erase("body")
	g.label.visible = false
	if nav:
		var c: Dictionary = g.collider
		nav.rebuild_rect(Rect2(float(c.min[0]), float(c.min[1]), float(c.max[0]) - float(c.min[0]), float(c.max[1]) - float(c.min[1])))
	if after_open.is_valid():
		after_open.call(g)
	opened.emit(g)


func open_all() -> void:
	for g: Dictionary in list:
		open(g)


func shut_count() -> int:
	return list.filter(func(g: Dictionary) -> bool: return not g.open).size()


func _process(dt: float) -> void:
	for g: Dictionary in list:
		if not g.open or g.anim >= 1.0:
			continue
		g.anim = minf(1.0, g.anim + dt / OPEN_T)
		var n: Node3D = g.node
		if g.style == "cell":   # swings in on its hinge, and stays
			n.rotation.y = 1.5 * (1.0 - pow(1.0 - float(g.anim), 3.0))
			continue
		if g.style == "bricks":   # broken through: the bricks fly, and stay where they land
			g.anim = minf(1.0, float(g.anim) - dt / OPEN_T + dt / BRICK_T)
			_bricks_fly(g, dt)
			continue
		var e: float = g.anim * g.anim
		n.position.y = -e * float(g.collider.h)
		if g.anim >= 1.0:
			n.visible = false
