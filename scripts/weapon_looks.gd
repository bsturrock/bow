class_name WeaponLooks
extends RefCounted

const KNIFE_STEEL := "#8f9498"
const KNIFE_GRIP := "#3a2a1c"
const KNIFE_WRAP := "#6b5236"
const KNIFE_GUARD := "#5a5850"
const PENITENT_GLOW := Color("#7fe8ff")
const PENITENT_LIGHT := Color("#7fd0ff")
const PENITENT_SPARK := Color("#9fe8ff")
const FLAT := Vector3(-PI / 2.0, 0.0, 0.0)
const TRAIL_STEEL := Color("#c8d0dc")


static func knife() -> Node3D:
	var n := Node3D.new()
	n.name = "knife"
	var sh := Shapes.new()
	var st := Shapes.begin()
	sh.ob(st, Vector3(0, 0.0, 0), Vector3(0.026, 0.11, 0.022), Vector3.ZERO, KNIFE_GRIP)
	for y: float in [-0.03, 0.0, 0.03]:
		sh.ob(st, Vector3(0, y, 0), Vector3(0.03, 0.012, 0.026), Vector3.ZERO, KNIFE_WRAP)
	sh.ob(st, Vector3(0, -0.06, 0), Vector3(0.032, 0.014, 0.028), Vector3.ZERO, KNIFE_GUARD)
	sh.ob(st, Vector3(0, 0.06, 0), Vector3(0.07, 0.014, 0.03), Vector3.ZERO, KNIFE_GUARD)
	sh.ob(st, Vector3(0, 0.152, 0), Vector3(0.034, 0.172, 0.008), Vector3.ZERO, KNIFE_STEEL)
	sh.ob(st, Vector3(0, 0.238, 0), Vector3(0.024, 0.024, 0.008), Vector3(0, 0, PI / 4.0), KNIFE_STEEL)
	sh.mesh(st, Grey.mat("#ffffff", "", true), n)
	sh.free_root()
	return n


static func penitent_lying(glow := PENITENT_GLOW) -> Node3D:
	var n := Node3D.new()
	var sh := Shapes.new()
	var st := Shapes.begin()
	sh.ob(st, Vector3(-0.35, 0.03, 0), Vector3(0.5, 0.05, 0.05), Vector3.ZERO, "#3e2c1e")
	for x: float in [-0.55, -0.32, -0.12]:
		sh.ob(st, Vector3(x, 0.03, 0), Vector3(0.05, 0.06, 0.06), Vector3.ZERO, "#b8943a")
	sh.ob(st, Vector3(0.15, 0.015, 0.06), Vector3(0.5, 0.02, 0.02), Vector3(0, -0.3, 0), "#5a5850")
	sh.lathe(st, Vector3(0.52, 0.11, 0.18), [[0.0, -0.1], [0.1, -0.04], [0.11, 0.0], [0.09, 0.05], [0.04, 0.1], [0.0, 0.12]], Color("#b8943a"), 12)
	sh.mesh(st, Grey.mat("#ffffff", "", true), n)
	var gs := Shapes.begin()
	sh.ring(gs, Vector3(0.52, 0.11, 0.18), Vector3.UP, 0.0, 0.112, 0.012, Color.WHITE, 12)
	sh.mesh(gs, Lab._glow(glow, 2.4), n)
	sh.free_root()
	var l := OmniLight3D.new()
	l.light_color = PENITENT_LIGHT if glow == PENITENT_GLOW else glow
	l.light_energy = 1.6
	l.omni_range = 4.0
	l.position = Vector3(0.5, 0.5, 0.2)
	n.add_child(l)
	return n


static func trail(w: Dictionary) -> Color:
	if String(w.id) == "penitent":
		return Melee.glow(w)
	var gifts: Array = w.get("perks", [])
	return Color(String(Melee.gift(gifts[-1]).color)) if not gifts.is_empty() else TRAIL_STEEL


static func spark(w: Dictionary) -> Color:
	return PENITENT_SPARK if String(w.get("form", "")) == "" else Melee.glow(w)


static func lying(id: String, rig: HunterRig, glow := PENITENT_GLOW) -> Node3D:
	match id:
		"penitent":
			return penitent_lying(glow)
		"knife":
			return _flat(knife(), 0.016)
		"machete":
			if rig and rig.machete:
				var m := rig.machete.duplicate() as Node3D
				m.transform = Transform3D.IDENTITY
				m.visible = true
				return _flat(m, 0.02)
	return Node3D.new()


static func _flat(blade: Node3D, lift: float) -> Node3D:
	var n := Node3D.new()
	blade.rotation = FLAT
	blade.position = Vector3(0, lift, 0)
	n.add_child(blade)
	return n
