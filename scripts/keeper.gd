class_name Keeper
extends RefCounted

const COAT := "#4a4632"
const COAT_DARK := "#38351f"
const STRAW := "#b89a58"
const BAND := "#4e2a1e"
const SHAFT := "#7a5a3a"
const IRON := "#5a5c62"
const BRASS := "#d0a848"
const TOUGH := 3.0
const CARRIES := "shed"


static func dress(z: Zombie) -> void:
	z.carries = CARRIES
	z.calm = 1.0
	z.dull_eyes()
	var shapes := Shapes.new()
	var mat := BhMat.make(BhMat.info({ "color": "#ffffff" }), true, false, true, [])
	var head := z.mesh_of("head")
	if head:
		var h: Vector3 = z.half[z.parts.find("head")]
		var st := Shapes.begin()
		shapes.ob(st, Vector3(0, h.y * 1.12, 0), Vector3(h.x * 5.2, 0.03, h.z * 4.2), Vector3(0.06, 0, 0.04), STRAW)
		shapes.ob(st, Vector3(0, h.y * 1.12, 0), Vector3(h.x * 4.2, 0.028, h.z * 5.2), Vector3(0.06, 0, 0.04), STRAW)
		shapes.ob(st, Vector3(0, h.y * 1.6, 0), Vector3(h.x * 2.3, h.y * 1.0, h.z * 2.2), Vector3(0.06, 0, 0.04), STRAW)
		shapes.ob(st, Vector3(0, h.y * 1.28, 0), Vector3(h.x * 2.45, h.y * 0.28, h.z * 2.35), Vector3(0.06, 0, 0.04), BAND)
		Gaoler._hang(shapes, st, mat, head, "Keeper_hat")
	var torso := z.mesh_of("torso")
	if torso == null:
		return
	var h: Vector3 = z.half[z.parts.find("torso")]
	var st := Shapes.begin()
	shapes.ob(st, Vector3(0, -h.y * 0.02, 0), h * 2.0 * Vector3(1.12, 1.0, 1.16), Vector3.ZERO, COAT)
	shapes.ob(st, Vector3(0, -h.y * 1.35, -h.z * 0.95), Vector3(h.x * 2.2, h.y * 0.9, 0.035), Vector3(0.1, 0, 0), COAT_DARK)
	for s: float in [-1.0, 1.0]:
		shapes.ob(st, Vector3(s * h.x * 1.08, -h.y * 1.3, -h.z * 0.1), Vector3(0.035, h.y * 0.8, h.z * 1.7), Vector3(0, 0, s * 0.1), COAT_DARK)
	shapes.ob(st, Vector3(0, -h.y * 0.8, 0), h * 2.0 * Vector3(1.18, 0.1, 1.22), Vector3.ZERO, "#21170f")
	var slung := Vector3(0, 0, 0.6)
	var across := Basis.from_euler(slung)
	var back := Vector3(0, h.y * 0.2, -h.z * 1.45)
	shapes.ob(st, back, Vector3(0.05, 1.25, 0.05), slung, SHAFT)
	shapes.ob(st, back + across * Vector3(0, 0.72, 0), Vector3(0.24, 0.32, 0.03), slung, IRON)
	shapes.ob(st, back + across * Vector3(0, -0.64, 0), Vector3(0.18, 0.045, 0.05), slung, SHAFT)
	shapes.ob(st, Vector3(0, h.y * 0.1, h.z * 1.18), Vector3(0.05, h.y * 2.2, 0.02), Vector3(0, 0, -0.6), "#2a1e14")
	var ring := Vector3(h.x * 1.2, -h.y * 1.0, h.z * 0.5)
	shapes.ring(st, ring, Vector3.RIGHT, 0.07, 0.095, 0.016, Color(IRON), 14)
	shapes.ob(st, ring + Vector3(0.02, -0.2, 0), Vector3(0.025, 0.24, 0.03), Vector3.ZERO, BRASS)
	for y: float in [-0.26, -0.31]:
		shapes.ob(st, ring + Vector3(0.02, y, 0.04), Vector3(0.025, 0.025, 0.07), Vector3.ZERO, BRASS)
	Gaoler._hang(shapes, st, mat, torso, "Keeper_coat")
