class_name Smith
extends RefCounted
## The smith: he lodged at the Drowned Lantern, not over his forge, and he's still in his room upstairs, turned,
## the smithy's key on his nightstand (Quests.key_spot). Game raises him the first time the hunter comes up the
## back stair (quest.smith); he's no part of any wave (Zombie.resident), he doesn't go looking, he stands in his
## room while the hunter's elsewhere (Zombie.dormant), and once he's killed he's done. A big man: a brute, in his
## leather apron, scorched, his hammer at his belt.

const LEATHER := "#4a2e1c"
const SCORCH := "#2a1a10"
const IRON := "#2e2f33"


static func dress(z: Zombie) -> void:
	var shapes := Shapes.new()
	var mat := BhMat.make(BhMat.info({ "color": "#ffffff" }), true, false, true, [])
	var torso := z.mesh_of("torso")
	if torso:
		var h: Vector3 = z.half[z.parts.find("torso")]
		var st := Shapes.begin()
		# the apron: a bib up the chest, the skirt down past the hips, its neck strap and ties; burnt holes
		shapes.ob(st, Vector3(0, h.y * 0.1, h.z * 1.08), Vector3(h.x * 1.5, h.y * 1.8, 0.03), Vector3.ZERO, LEATHER)
		shapes.ob(st, Vector3(0, -h.y * 1.25, h.z * 1.12), Vector3(h.x * 1.9, h.y * 1.2, 0.03), Vector3(-0.12, 0, 0), LEATHER)
		for s: float in [-1.0, 1.0]:
			shapes.ob(st, Vector3(s * h.x * 0.55, h.y * 1.0, h.z * 0.3), Vector3(0.03, 0.03, h.z * 1.6), Vector3(0.4, 0, 0), LEATHER)
		shapes.ob(st, Vector3(0, -h.y * 0.8, 0), h * 2.0 * Vector3(1.16, 0.1, 1.16), Vector3.ZERO, "#21170f")
		for k in 3:
			shapes.ob(st, Vector3(h.x * (0.5 - 0.45 * k), h.y * (0.4 - 0.5 * k), h.z * 1.1), Vector3(0.05, 0.04, 0.01), Vector3(0, 0, 0.6 * k), SCORCH)
		# the hammer at his right hip, head down
		var hp := Vector3(h.x * 1.15, -h.y * 1.3, h.z * 0.2)
		shapes.ob(st, hp, Vector3(0.035, 0.42, 0.035), Vector3(0, 0, 0.12), "#6b5236")
		shapes.ob(st, hp + Vector3(0.02, -0.22, 0), Vector3(0.1, 0.09, 0.2), Vector3(0, 0, 0.12), IRON)
		Gaoler._hang(shapes, st, mat, torso, "Smith_apron")
	var head := z.mesh_of("head")
	if head:
		var h: Vector3 = z.half[z.parts.find("head")]
		var st := Shapes.begin()
		shapes.ob(st, Vector3(0, h.y * 0.75, -h.z * 0.05), h * 2.0 * Vector3(1.08, 0.3, 1.08), Vector3.ZERO, "#3a2a1e")   # a leather cap, singed
		Gaoler._hang(shapes, st, mat, head, "Smith_cap")
