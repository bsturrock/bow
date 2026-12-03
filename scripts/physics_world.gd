class_name PhysicsWorld
extends Node3D
## The static world ragdolls land in (spec "Physics — Godot's Jolt"): every slice collider as a solid at
## its full height, a slab over every roofed room at wall height (overhanging the walls) so nothing
## ends up on or through a roof, and the ground plane. One static body holds all the shapes.

const LAYER_WORLD := 1
const LAYER_BODY := 2
const LAYER_GROUND := 4         # the ground plane alone: a body over the lake leaves it (Ragdoll, floating)
const ROOF_T := 0.8             # roof slab thickness
const EAVE := 0.4               # slabs reach this far past the room so they lie over the wall tops (no seam)
const FRICTION := 0.6           # web physics.js contact material
const BOUNCE := 0.06

var body: StaticBody3D
var ground: StaticBody3D
var material := PhysicsMaterial.new()


func _init() -> void:
	material.friction = FRICTION
	material.bounce = BOUNCE


## colliders: meta.colliders; roofs: meta.roofs ({ key: { kind, h?, rects: [[x0, x1, z0, z1]...] } }).
func build(colliders: Array, roofs: Dictionary = {}) -> PhysicsWorld:
	ground = _static("ground")
	ground.collision_layer = LAYER_GROUND
	var plane := CollisionShape3D.new()
	plane.shape = WorldBoundaryShape3D.new()
	ground.add_child(plane)
	body = _static("world")
	for c: Dictionary in colliders:
		if c.get("noPhysics", false):
			continue  # water and bog: bodies sink to the ground under them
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
		for rect: Array in r.rects:
			var h := float(r.h) if r.has("h") else _wall_height(colliders, rect)
			if h > 0.0:
				# over the walls, not between them: a body jammed into the corner where a slab edge met a
				# wall top could squeeze through the seam and out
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


## A building's roof sits on its walls: the tallest building wall touching the rect.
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
