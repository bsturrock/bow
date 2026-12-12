class_name PhysicsWorld
extends Node3D

const LAYER_WORLD := 1
const LAYER_BODY := 2
const LAYER_GROUND := 4
const ROOF_T := 0.8
const EAVE := 0.4
const FRICTION := 0.6
const BOUNCE := 0.06

var body: StaticBody3D
var ground: StaticBody3D
var material := PhysicsMaterial.new()


func _init() -> void:
	material.friction = FRICTION
	material.bounce = BOUNCE


func build(colliders: Array, roofs: Dictionary = {}) -> PhysicsWorld:
	ground = _static("ground")
	ground.collision_layer = LAYER_GROUND
	var plane := CollisionShape3D.new()
	plane.shape = WorldBoundaryShape3D.new()
	ground.add_child(plane)
	body = _static("world")
	for c: Dictionary in colliders:
		if c.get("noPhysics", false):
			continue
		var h := float(c.h)
		if c.type == "box":
			var mn: Array = c.min
			var mx: Array = c.max
			_box(Vector3(mn[0], 0, mn[1]), Vector3(mx[0], h, mx[1]))
		else:
			var cs := CollisionShape3D.new()
			var cyl := CylinderShape3D.new()
			cyl.radius = float(c.r)
			cyl.height = h
			cs.shape = cyl
			cs.position = Vector3(float(c.pos[0]), h * 0.5, float(c.pos[1]))
			body.add_child(cs)
	for key in roofs:
		var r: Dictionary = roofs[key]
		if not Era.in_present(r):
			continue
		for rect: Array in r.rects:
			var h := float(r.h) if r.has("h") else _wall_height(colliders, rect)
			if h > 0.0:
				_box(Vector3(rect[0] - EAVE, h, rect[2] - EAVE), Vector3(rect[1] + EAVE, h + ROOF_T, rect[3] + EAVE))
	return self


func _static(nm: String) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.name = nm
	b.collision_layer = LAYER_WORLD
	b.collision_mask = 0
	b.physics_material_override = material
	add_child(b)
	return b


func _box(lo: Vector3, hi: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = hi - lo
	cs.shape = bs
	cs.position = (lo + hi) * 0.5
	body.add_child(cs)


static func _wall_height(colliders: Array, rect: Array) -> float:
	var h := 0.0
	for c: Dictionary in colliders:
		if c.kind != "building" or c.type != "box":
			continue
		var mn: Array = c.min
		var mx: Array = c.max
		if mx[0] >= rect[0] - 0.4 and mn[0] <= rect[1] + 0.4 and mx[1] >= rect[2] - 0.4 and mn[1] <= rect[3] + 0.4:
			h = maxf(h, float(c.h))
	return h
