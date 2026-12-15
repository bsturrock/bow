class_name Living
extends RefCounted

const NEAR := 1.5
const FOLK := ["yeoman", "smith", "carter", "elder", "goodwife", "maid", "dancer", "dancer_red", "lad", "pilgrim", "pilgrim_wife",
	"lamplighter"]
const BIG_FOLK := ["innkeeper", "reeve"]
const BIG := ["brute", "knight", "hulk"]
const HAIR := "#3a2a1a"
const EYE := "#1c1410"
const BELT := "#2a2018"

static var _cut := {}

var era: EraWorld
var bodies: Array = []
var _shown := false


func setup(era_: EraWorld) -> Living:
	era = era_
	return self


func dress(z: Zombie) -> void:
	if z.quad:
		return
	var folk: Array = BIG_FOLK if BIG.has(z.variant) else FOLK
	var look: String = folk[randi() % folk.size()]
	var skins: Array = []
	for i in z.parts.size():
		var dead := z.meshes[i]
		for n: Node in [dead] + dead.find_children("*", "GeometryInstance3D", true, false):
			(n as GeometryInstance3D).set_instance_shader_parameter("bh_era", Era.shown(Era.PRESENT, false))
		var skin := MeshInstance3D.new()
		skin.name = "Living_" + z.parts[i]
		skin.mesh = _tailored(look, z.parts[i], z.half[i])
		skin.material_override = Grey.mat("#ffffff", "", true)
		skin.visible = false
		dead.add_child(skin)
		skin.set_instance_shader_parameter("bh_era", Era.shown(Era.PAST, false))
		skins.append(skin)
	bodies.append({ "skins": skins, "eyes": z.eyes })


func worn_at(p: Vector2) -> bool:
	return era.strength > 0.0 and era.touches(p, NEAR)


func at_peace(p: Vector2) -> bool:
	return era.everywhere and worn_at(p)


func update() -> void:
	var up := era.strength > 0.0
	if not up and not _shown:
		return
	_shown = up
	for k in range(bodies.size() - 1, -1, -1):
		var b: Dictionary = bodies[k]
		var left := false
		for s: Variant in b.skins:
			if is_instance_valid(s):
				left = true
				(s as MeshInstance3D).visible = worn_at(_flat(s))
		for e: Variant in b.eyes:
			if is_instance_valid(e):
				(e as MeshInstance3D).layers = 0 if era.lit_at(_flat(e)) else 1
		if not left:
			bodies.remove_at(k)


static func _flat(n: Node3D) -> Vector2:
	return Vector2(n.global_position.x, n.global_position.z) if n.is_inside_tree() else Vector2.INF


static func _tailored(look: String, part: String, h: Vector3) -> ArrayMesh:
	var key := "%s %s %s" % [look, part, h]
	if not _cut.has(key):
		var shapes := Shapes.new()
		var st := Shapes.begin()
		for b: Array in cloth(Figures.LOOKS[look], part, h):
			shapes.ob(st, b[0], b[1], Vector3.ZERO, b[2])
		_cut[key] = st.commit()
		shapes.free_root()
	return _cut[key]


static func cloth(l: Dictionary, part: String, h: Vector3) -> Array:
	var whole := h * 2.0
	var shirt := String(l.shirt)
	var over := String(l.get("coat", shirt))
	match part:
		"head":
			return _head(l, h)
		"torso":
			var out := [[Vector3.ZERO, whole * (Vector3(1.08, 1.06, 1.12) if l.has("coat") else Vector3.ONE), over]]
			if l.has("coat"):
				out.append([Vector3(0, h.y * 0.45, h.z * 1.13), Vector3(whole.x * 0.4, h.y * 0.7, 0.012), shirt])
			out.append([Vector3(0, -h.y * 0.72, 0), Vector3(whole.x * 1.12, h.y * 0.2, whole.z * 1.18), BELT])
			if l.has("apron"):
				out.append([Vector3(0, -h.y * 0.35, h.z * 1.2), Vector3(whole.x * 0.78, whole.y * 0.85, 0.014), String(l.apron)])
			return out
		"armUL", "armUR":
			return [[Vector3.ZERO, whole * Vector3(1.04, 1.0, 1.04), over]]
		"armLL", "armLR":
			return [[Vector3(0, h.y * 0.22, 0), whole * Vector3(1.04, 0.78, 1.04), over],
				[Vector3(0, -h.y * 0.78, 0), whole * Vector3(0.8, 0.24, 0.8), Figures.SKIN]]
		"legUL", "legUR":
			if l.has("skirt") or l.has("gown"):
				return [[Vector3.ZERO, whole * Vector3(1.4, 1.06, 1.5), String(l.get("skirt", l.get("gown", "")))]]
			return [[Vector3.ZERO, whole, String(l.hose)]]
	var foot := [Vector3(0, -h.y * 0.88, h.z * 0.15), whole * Vector3(1.06, 0.14, 1.12), Figures.SHOE]
	if l.has("skirt"):
		return [[Vector3(0, h.y * 0.2, 0), whole * Vector3(1.5, 0.86, 1.5), String(l.skirt)], foot]
	return [[Vector3(0, h.y * 0.04, 0), whole * Vector3(0.98, 0.94, 0.98), String(l.hose)], foot]


static func _head(l: Dictionary, h: Vector3) -> Array:
	var whole := h * 2.0
	var out := [[Vector3.ZERO, whole * 0.97, Figures.SKIN], [Vector3(0, -h.y * 0.12, h.z * 1.02), whole * Vector3(0.14, 0.2, 0.12), Figures.SKIN]]
	for s: float in [-1.0, 1.0]:
		out.append([Vector3(s * h.x * 0.42, h.y * 0.16, h.z * 0.98), Vector3(h.x * 0.24, h.y * 0.16, 0.012), EYE])
	if l.has("hood"):
		out.append([Vector3(0, h.y * 0.08, -h.z * 0.28), whole * Vector3(1.2, 1.16, 0.96), String(l.hood)])
	elif l.has("coif"):
		out.append([Vector3(0, h.y * 0.14, -h.z * 0.24), whole * Vector3(1.1, 1.04, 0.92), String(l.coif)])
	else:
		out.append([Vector3(0, h.y * 0.3, -h.z * 0.28), whole * Vector3(1.08, 0.84, 0.86), String(l.get("hair", HAIR))])
	if l.has("hat"):
		out.append([Vector3(0, h.y * 0.82, 0), whole * Vector3(1.6, 0.1, 1.6), String(l.hat)])
		out.append([Vector3(0, h.y * 1.1, 0), whole * Vector3(0.98, 0.5, 0.98), String(l.hat)])
	return out
