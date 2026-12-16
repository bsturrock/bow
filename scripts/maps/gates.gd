class_name Gates
extends Node3D

const REACH := 1.2
const DOOR_T := [1.5, 0.8]
const LINTEL := 2.17
const JAMB := 0.02
const MEET := 0.01
const SILL := 0.26
const GATE_TOP := 2.3
const VINES_DEEP := 0.22
const BRAMBLE_DEEP := 1.5
const LEAF_LAG := 0.07
const GATE_WIDE := deg_to_rad(112.0)
const DOOR_WIDE := deg_to_rad(94.0)
const HITS_THE_STOP := 0.72
const BOUNCE := 0.07
const BALES: Array[Vector3] = [Vector3(-1.15, 0, 0.78), Vector3(1.2, 0, 0.8), Vector3(-1.1, 0, -0.8), Vector3(1.1, 0, -0.78), Vector3(1.15, 0.6, 0.76)]
const CAGE_T := 1.7
const CAGE_FALL_T := 1.6
const CAGE_DROP := 2.9
const MOTION_T := { "cell": [0.8, 0.8], "sealed": [3.2, 0.7], "bricks": [1.6, 0.0], "cage": [CAGE_T, CAGE_T],
	"carts and hay": [2.2, 0.8], "bramble": [2.4, 0.8] }

signal opened(gate: Dictionary)
signal closed(gate: Dictionary)

var list: Array = []
var grid: WorldGrid
var nav: Nav
var era: EraWorld
var hunter: Callable

var _bodies := true


func setup(gates_: Array, grid_: WorldGrid, with_bodies := true) -> Gates:
	grid = grid_
	_bodies = with_bodies
	for src: Dictionary in gates_:
		var g := src.duplicate()
		g.live = _stand(g.collider)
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
	if g.style == "sealed":
		return _sealed(g)
	if g.style == "cage":
		var empty := Node3D.new()
		g.label = Label3D.new()
		g.label.visible = false
		empty.add_child(g.label)
		return empty
	return _hung(g)


func _hung(g: Dictionary) -> Node3D:
	var make: Dictionary = DoorLook.MAKES[g.get("make", "plank")]
	var indoors: bool = g.building != ""
	var h := minf(float(g.collider.h), LINTEL) if indoors else GATE_TOP
	var w := float(g.width) - (JAMB * 2.0 if indoors else 0.0)
	var root := Node3D.new()
	root.position = mid(g, 0.0)
	root.rotation.y = 0.0 if g.axis == "x" else -PI / 2.0
	g.normal = root.basis.z
	g.along = root.basis.x
	g.parts = []
	g.swings = []
	g.reach = SILL if indoors else 0.0
	g.wide = DOOR_WIDE if indoors else GATE_WIDE
	var count := int(make.leaves)
	var leaf_w := w / count - MEET
	for k in count:
		var side := -1.0 if k == 0 else 1.0
		var hinge := Node3D.new()
		hinge.name = "Leaf%d" % k
		hinge.position = Vector3(side * w / 2.0, 0, 0)
		hinge.rotation.y = 0.0 if k == 0 else PI
		root.add_child(hinge)
		var parts := DoorLook.leaf(make, leaf_w, h)
		if g.style == "carts and hay" and k == 0:
			parts.append_array(DoorLook.cartwheel(Vector3(leaf_w * 0.5, 0.75, 0.42), 0.62))
		DoorLook.mesh(parts, hinge)
		for p: Dictionary in parts:
			if (p.rot as Vector3) == Vector3.ZERO:
				g.parts.append([root.transform * hinge.transform * (p.at as Vector3), (root.basis * hinge.basis * (p.size as Vector3)).abs()])
		g.swings.append({ "node": hinge, "shut": hinge.rotation.y, "way": side, "lag": LEAF_LAG * k })
	if make.get("posts", false):
		DoorLook.mesh(DoorLook.posts(w, h, String(make.trim)), root)
	_obstruct(g, root, w, h)
	if g.style == "vines":
		var size := Vector3(w, h, VINES_DEEP)
		_vines(root, Vector3(0, h / 2.0, 0), size, true)
	root.add_child(_price(g))
	return root


func _obstruct(g: Dictionary, root: Node3D, w: float, h: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(g.id) * 7919
	match String(g.style):
		"carts and hay":
			g.chunks = DoorLook.nailed_across(w, h, rng)
			for at: Vector3 in BALES:
				g.chunks.append_array(DoorLook.hay_bale(at, rng))
			for c: Dictionary in g.chunks:
				var mi := DoorLook.mesh([DoorLook.part(Vector3.ZERO, c.size, String(c.c))], root)
				mi.position = c.p
				mi.rotation = c.rot
				c.node = mi
		"bramble":
			g.clumps = DoorLook.thicket(w, BRAMBLE_DEEP, rng)
			for c: Dictionary in g.clumps:
				var mi := DoorLook.mesh(c.parts, root)
				mi.position = c.at
				mi.rotation.y = c.turn
				c.node = mi


func _price(g: Dictionary) -> Label3D:
	var label := Label3D.new()
	label.text = "%s\n%d" % [String(g.name).to_upper(), int(g.cost)]
	label.font_size = 40
	label.pixel_size = 0.012
	label.outline_size = 10
	label.modulate = Color("#ffcf7a")
	label.outline_modulate = Color(0, 0, 0, 0.8)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.position = Vector3(0, 3.4, 0)
	label.visible = not locked(g)
	g.label = label
	return label


func _sealed(g: Dictionary) -> Node3D:
	const METAL := "#2b2a28"
	const EDGE := "#3d3a35"
	const RIVET := "#4a4640"
	const BRASS := "#7a6438"
	var lv: Dictionary = g.leaves
	var root := Node3D.new()
	var half := float(lv.half)
	var h := float(lv.h)
	g.leaf_nodes = []
	for s: float in [-1.0, 1.0]:
		var leaf := Node3D.new()
		leaf.position = Vector3(float(lv.x), 0, float(lv.z) + s * half / 2.0)
		root.add_child(leaf)
		_box_into(leaf, Vector3(0, h / 2.0, 0), Vector3(0.3, h, half - 0.02), METAL)
		for y: float in [0.45, h - 0.45]:
			_box_into(leaf, Vector3(0.17, y, 0), Vector3(0.04, 0.14, half - 0.12), EDGE)
			for k in 5:
				_box_into(leaf, Vector3(0.2, y, s * (0.12 + k * (half - 0.3) / 4.0) - s * half / 2.0), Vector3(0.04, 0.05, 0.05), RIVET)
		g.leaf_nodes.append(leaf)
	var wheel := Node3D.new()
	wheel.position = Vector3(0.21, h * 0.48, 0.0)
	(g.leaf_nodes[1] as Node3D).add_child(wheel)
	_box_into(wheel, Vector3.ZERO, Vector3(0.12, 0.16, 0.16), BRASS)
	for k in 6:
		var a := TAU * k / 6.0
		var sp := _box_into(wheel, Vector3(0.02, sin(a) * 0.2, cos(a) * 0.2), Vector3(0.03, 0.04, 0.4), EDGE)
		sp.rotation.x = a
	for k in 16:
		var a := TAU * (k + 0.5) / 16.0
		var rim := _box_into(wheel, Vector3(0.04, sin(a) * 0.4, cos(a) * 0.4), Vector3(0.05, 0.05, 0.17), EDGE)
		rim.rotation.x = a + PI / 2.0
	g.wheel = wheel
	var label := Label3D.new()
	label.visible = false
	root.add_child(label)
	g.label = label
	return root


func _box_into(parent: Node3D, at: Vector3, size: Vector3, col: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = at
	mi.material_override = Grey.mat(col)
	parent.add_child(mi)
	return mi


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
	parts.append([Vector3(w - 0.08, 1.05, 0.06), Vector3(0.12, 0.16, 0.04), "#3a3836"])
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


func _bricks(g: Dictionary) -> Node3D:
	var root := Node3D.new()
	var r: Array = g.rect
	var vert := String(g.axis) == "z"
	var e := (float(r[0]) + float(r[2])) / 2.0 if vert else (float(r[1]) + float(r[3])) / 2.0
	var a := float(r[1]) if vert else float(r[0])
	var b := float(r[3]) if vert else float(r[2])
	var look: Dictionary = g.get("look", {})
	var wall_c := String(look.get("wall", "#4a4640"))
	var seam_c := String(look.get("seam", "#3c3934"))
	var jl := float(look.get("joints", 1.0))
	if jl <= 0.0:
		jl = 1.0
	var t := float(g.get("thick", 0.3))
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
	var w := b - a
	var mid := (a + b) / 2.0
	var shade := func(k: float) -> String: return "#" + Color(wall_c).darkened(k).to_html(false)
	sh.ob(st, at.call(mid, top / 2.0, 0.0), sz.call(w, top, t), Vector3.ZERO, wall_c)
	var chunks: Array = []
	var c := 0
	while c * 0.5 < top:
		var cy0 := c * 0.5
		var cy1 := minf(cy0 + 0.5, top)
		var stg := jl * 0.5 * float(c % 2)
		for side: float in [-1.0, 1.0]:
			var off := side * (t / 2.0 + 0.008)
			if c > 0:
				sh.ob(st, at.call(mid, cy0, off), sz.call(w, 0.06, 0.02), Vector3.ZERO, seam_c)
			var sj := ceilf((a + 0.02 - stg) / jl) * jl + stg
			while sj < b - 0.02:
				sh.ob(st, at.call(sj, (cy0 + cy1) / 2.0, off), sz.call(0.02, cy1 - cy0, 0.02), Vector3.ZERO, seam_c)
				sj += jl
		var hole := 0.0 if c >= 4 else w * (0.62 if c < 3 else 0.4) + rng.randf_range(-0.18, 0.18)
		var h0 := mid - hole / 2.0 + rng.randf_range(-0.1, 0.1)
		var h1 := h0 + hole
		for span: Array in [[a, h0], [h1, b]]:
			if hole <= 0.0 and span[0] == h1:
				continue
			var s0: float = span[0] if hole > 0.0 else a
			var s1: float = span[1] if hole > 0.0 else b
			if s1 - s0 > 0.03:
				sh.ob(bst, at.call((s0 + s1) / 2.0, (cy0 + cy1) / 2.0, 0.0), sz.call(s1 - s0, cy1 - cy0 - 0.02, t), Vector3.ZERO, wall_c)
		if hole > 0.0:
			var s := h0
			while s < h1 - 0.05 and chunks.size() < 48:
				var l := minf(rng.randf_range(0.22, 0.45), h1 - s)
				for half in 2:
					chunks.append({ "p": at.call(s + l / 2.0, cy0 + 0.13 + 0.24 * half, 0.0), "size": sz.call(l - 0.02, 0.22, t * rng.randf_range(0.5, 0.95)),
						"c": shade.call(rng.randf_range(0.0, 0.25)),
						"ax": Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized(),
						"spin": rng.randf_range(3.0, 9.0), "v": rng.randf_range(1.2, 3.6), "side": rng.randf_range(-0.9, 0.9), "up": rng.randf_range(0.0, 2.2) })
				s += l
		c += 1
	sh.mesh(st, Grey.mat("#ffffff", "", true), wall)
	sh.mesh(bst, Grey.mat("#ffffff", "", true), broken)
	var rst := Shapes.begin()
	for side: float in [-1.0, 1.0]:
		for k in 7:
			var p: Vector3 = at.call(mid + rng.randf_range(-w * 0.35, w * 0.35), 0.05, side * rng.randf_range(0.25, 0.9))
			sh.ob(rst, p, sz.call(rng.randf_range(0.1, 0.25), rng.randf_range(0.05, 0.1), rng.randf_range(0.1, 0.22)),
				Vector3(rng.randf() * 0.3, rng.randf() * TAU, rng.randf() * 0.3), shade.call(0.1 + 0.05 * (k % 3)))
		sh.ob(rst, at.call(mid, 0.012, side * 0.55), sz.call(w * 0.8, 0.02, 0.8), Vector3.ZERO, shade.call(0.3))
	sh.mesh(rst, Grey.mat("#ffffff", "", true), broken)
	var cn := Node3D.new()
	cn.name = "Chunks"
	cn.visible = false
	root.add_child(cn)
	for ch: Dictionary in chunks:
		var cst := Shapes.begin()
		sh.ob(cst, Vector3.ZERO, ch.size, Vector3.ZERO, String(ch.c))
		var mi := sh.mesh(cst, Grey.mat("#ffffff", "", true), cn)
		mi.position = ch.p
		ch.node = mi
	sh.free_root()
	g.chunks = chunks
	g.normal = Vector3(1, 0, 0) if vert else Vector3(0, 0, 1)
	g.along = Vector3(0, 0, 1) if vert else Vector3(1, 0, 0)
	var label := Label3D.new()
	label.visible = false
	root.add_child(label)
	g.label = label
	return root


func _bricks_fly(g: Dictionary, dt: float) -> void:
	var n: Node3D = g.node
	(n.get_node("Wall") as Node3D).visible = false
	(n.get_node("Broken") as Node3D).visible = true
	(n.get_node("Chunks") as Node3D).visible = true
	_fly(g, dt)


func _fly(g: Dictionary, dt: float) -> void:
	var across := (g.node as Node3D).basis.inverse() * (g.normal as Vector3)
	var along := (g.node as Node3D).basis.inverse() * (g.along as Vector3)
	var push := float(g.get("push", 1.0))
	for c: Dictionary in g.chunks:
		var mi: MeshInstance3D = c.node
		if not c.has("vel"):
			c.vel = across * push * float(c.v) + along * float(c.side) + Vector3(0, float(c.up), 0)
			c.rest = false
		if c.rest:
			continue
		var half := minf((c.size as Vector3).y, minf((c.size as Vector3).x, (c.size as Vector3).z)) / 2.0
		c.vel += Vector3(0, -9.8, 0) * dt
		mi.position += (c.vel as Vector3) * dt
		mi.rotate((c.ax as Vector3), float(c.spin) * dt)
		if mi.position.y < half:
			mi.position.y = half
			c.vel = Vector3(c.vel.x * 0.45, absf(c.vel.y) * 0.25, c.vel.z * 0.45)
			c.spin = float(c.spin) * 0.4
			if (c.vel as Vector3).length() < 0.4 or g.anim >= 1.0:
				c.rest = true
				mi.rotation = Vector3(float(c.get("lay", 0.0)), mi.rotation.y, 0)
		if float(g.anim) >= 1.0 and not c.rest:
			mi.position.y = half
			mi.rotation = Vector3(float(c.get("lay", 0.0)), mi.rotation.y, 0)
			c.rest = true


func _bricks_mend(g: Dictionary) -> void:
	var n: Node3D = g.node
	(n.get_node("Wall") as Node3D).visible = true
	(n.get_node("Broken") as Node3D).visible = false
	(n.get_node("Chunks") as Node3D).visible = false
	_put_back(g)


func _put_back(g: Dictionary) -> void:
	for c: Dictionary in g.chunks:
		var mi: MeshInstance3D = c.node
		mi.position = c.p
		mi.rotation = c.get("rot", Vector3.ZERO)
		c.erase("vel")
		c.erase("rest")


func _vines(root: Node3D, c: Vector3, size: Vector3, along_x: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var along := Vector3(1, 0, 0) if along_x else Vector3(0, 0, 1)
	var across := Vector3(0, 0, 1) if along_x else Vector3(1, 0, 0)
	var w := size.dot(along)
	var d := size.dot(across)
	var mm := MapMeshes.new()
	mm._role = MapMeshes.ROLE_FLOOR
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var greens := ["#2f5a24", "#3d6a2a", "#264a1e", "#4a7a30", "#355f26"]
	var put := func(at: Vector3, sz: Vector3, b: Basis, col: String) -> void:
		mm._obox(st, { "at": [at.x, at.y, at.z], "size": [sz.x, sz.y, sz.z], "rot": [b.get_euler().x, b.get_euler().y, b.get_euler().z],
			"color": col })
	var base := c - along * w / 2.0 - Vector3(0, size.y / 2.0, 0)
	for k in 9:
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


func buy(g: Dictionary, points: int) -> int:
	if g.is_empty() or g.open or points < int(g.cost) or locked(g):
		return 0
	open(g)
	return int(g.cost)


func open(g: Dictionary, from := Vector3.INF) -> void:
	if g.open:
		return
	g.open = true
	if from == Vector3.INF and hunter.is_valid():
		from = hunter.call()
	if from != Vector3.INF and g.has("normal"):
		g.push = 1.0 if (mid(g) - from).dot(g.normal) >= 0.0 else -1.0
	_fall(g.live)
	if g.has("body"):
		g.body.queue_free()
		g.erase("body")
	g.label.visible = false
	_renav(g)
	opened.emit(g)


func _stand(c: Dictionary) -> Dictionary:
	return era.stand(c) if era and c.has("era") else grid.add(c)


func _fall(live: Dictionary) -> void:
	if era and live.has("source") and live.has("live"):
		era.fall(live)
	else:
		grid.remove(live)


func close(g: Dictionary) -> void:
	if not g.open:
		return
	g.open = false
	g.live = _stand(g.collider)
	if _bodies:
		g.body = _body(g)
		add_child(g.body)
	g.label.visible = not locked(g)
	_renav(g)
	closed.emit(g)


static func locked(g: Dictionary) -> bool:
	return String(g.get("lock", "")) != ""


func by_id(id: int) -> Dictionary:
	for g: Dictionary in list:
		if int(g.id) == id:
			return g
	return {}


static func mid(g: Dictionary, y := 1.0) -> Vector3:
	var c: Dictionary = g.collider
	return Vector3((float(c.min[0]) + float(c.max[0])) / 2.0, y, (float(c.min[1]) + float(c.max[1])) / 2.0)


func _renav(g: Dictionary) -> void:
	if nav:
		var c: Dictionary = g.collider
		nav.rebuild_rect(Rect2(float(c.min[0]), float(c.min[1]), float(c.max[0]) - float(c.min[0]), float(c.max[1]) - float(c.min[1])))


func open_all() -> void:
	for g: Dictionary in list:
		open(g)


func shut_count() -> int:
	return list.filter(func(g: Dictionary) -> bool: return not g.open).size()


func _process(dt: float) -> void:
	for g: Dictionary in list:
		var to := 1.0 if g.open else 0.0
		if float(g.anim) == to:
			continue
		var t: float = MOTION_T.get(g.style, DOOR_T)[0 if g.open else 1]
		g.anim = move_toward(float(g.anim), to, dt / t) if t > 0.0 else to
		_pose(g, dt)


func _pose(g: Dictionary, dt: float) -> void:
	var n: Node3D = g.node
	var a := float(g.anim)
	match String(g.style):
		"cell":
			n.rotation.y = 1.5 * (1.0 - pow(1.0 - a, 3.0))
		"sealed":
			var k: float = smoothstep(0.25, 1.0, a)
			(g.wheel as Node3D).rotation.x = a * TAU * 1.5
			for i in (g.leaf_nodes as Array).size():
				var leaf: Node3D = g.leaf_nodes[i]
				leaf.position.z = float(g.leaves.z) + (-1.0 if i == 0 else 1.0) * float(g.leaves.half) * (0.5 + 0.92 * k)
		"cage":
			n.position.y = -CAGE_DROP * smoothstep(0.0, CAGE_FALL_T, a * CAGE_T)
			n.visible = a < 1.0
		"bricks":
			if g.open:
				_bricks_fly(g, dt)
			else:
				_bricks_mend(g)
		_:
			_swing(g, a)
			if g.has("clumps"):
				_clear_thicket(g, a)
			if g.has("chunks"):
				_fly(g, dt) if g.open else _put_back(g)
			if n.has_node("Vines"):
				(n.get_node("Vines") as Node3D).visible = not g.open


static func swung(a: float) -> float:
	if a < HITS_THE_STOP:
		return smoothstep(0.0, 1.0, a / HITS_THE_STOP)
	return 1.0 - BOUNCE * sin(PI * (a - HITS_THE_STOP) / (1.0 - HITS_THE_STOP))


func _swing(g: Dictionary, a: float) -> void:
	var push := float(g.get("push", 1.0))
	for s: Dictionary in g.swings:
		var k := swung(clampf((a - float(s.lag)) / (1.0 - LEAF_LAG), 0.0, 1.0))
		var hinge: Node3D = s.node
		hinge.rotation.y = float(s.shut) + float(s.way) * push * float(g.wide) * k
		hinge.position.z = push * float(g.reach) * smoothstep(0.0, 0.5, k)


func _clear_thicket(g: Dictionary, a: float) -> void:
	for c: Dictionary in g.clumps:
		var k := smoothstep(float(c.lag), float(c.lag) + 0.6, a)
		var mi: Node3D = c.node
		mi.position = (c.at as Vector3).lerp(c.to, k)
		mi.scale = Vector3(1.0, lerpf(1.0, 0.3, k), 1.0)
		mi.rotation.y = float(c.turn) + k * signf((c.to as Vector3).x) * 0.8
