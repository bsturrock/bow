class_name Lamp
extends RefCounted

const FLAME := "ffb45a"
const GLOW := "#ffb45a"


static func light(at: Vector3, area: String, burn: String, intensity: float, reach: float, color := FLAME, decay := 1.3, fire := at) -> Dictionary:
	return { "type": "point", "pos": [at.x, at.y, at.z], "color": color, "intensity": intensity, "distance": reach,
		"decay": decay, "area": area, "burn": burn, "fire": fire }


static func omni(at: Vector3, color: Color, energy: float, reach: float, decay := 1.3) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = color
	l.light_energy = energy
	l.light_specular = 0.0
	l.omni_range = reach
	l.omni_attenuation = decay
	l.shadow_enabled = false
	return l


static func head(mb: MapBuilder, area: String, foot: Vector3) -> void:
	var iron := ChapelDress.IRON
	mb.obox(area, foot + Vector3(0, 0.0, 0), Vector3(0.1, 0.04, 0.1), Vector3.ZERO, iron)
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		mb.obox(area, foot + Vector3(c.x * 0.125, 0.19, c.y * 0.125), Vector3(0.028, 0.38, 0.028), Vector3(c.y * 0.12, 0, -c.x * 0.12), iron)
	mb.pane(area, foot + Vector3(0, 0.03, 0), 0.105, 0.32)
	mb.obox(area, foot + Vector3(0, 0.39, 0), Vector3(0.36, 0.04, 0.36), Vector3.ZERO, iron)
	mb.obox(area, foot + Vector3(0, 0.45, 0), Vector3(0.22, 0.09, 0.22), Vector3.ZERO, iron)
	mb.obox(area, foot + Vector3(0, 0.52, 0), Vector3(0.08, 0.07, 0.08), Vector3(0, 0.785, 0), iron)


static func hanging(mb: MapBuilder, area: String, hook: Vector3, k := 1.0) -> Vector3:
	var iron := ChapelDress.IRON
	mb.obox(area, hook + Vector3(0, -0.02, 0) * k, Vector3(0.012, 0.16, 0.012) * k, Vector3.ZERO, iron)
	mb.obox(area, hook + Vector3(0, -0.12, 0) * k, Vector3(0.17, 0.05, 0.17) * k, Vector3(0, 0.785, 0), iron)
	mb.pane(area, hook + Vector3(0, -0.355, 0) * k, 0.065 * k, 0.215 * k)
	mb.obox(area, hook + Vector3(0, -0.36, 0) * k, Vector3(0.16, 0.03, 0.16) * k, Vector3.ZERO, iron)
	for c in 4:
		mb.obox(area, hook + Vector3(0.06 if c & 1 else -0.06, -0.24, 0.06 if c & 2 else -0.06) * k, Vector3(0.015, 0.24, 0.015) * k, Vector3.ZERO, iron)
	return hook + Vector3(0, -0.3, 0) * k


static func bracket_lantern(mb: MapBuilder, area: String, hook: Vector3, out: Vector3, power: float) -> void:
	mb.obox(area, hook + out * 0.15 + Vector3(0, 0.06, 0), Vector3(0.03 + absf(out.x) * 0.3, 0.03, 0.03 + absf(out.z) * 0.3), Vector3.ZERO, ChapelDress.IRON)
	var wick := hanging(mb, area, hook + out * 0.28)
	mb._late_lights.append(light(wick + out * 0.3, area, "lantern", power, 7.0, FLAME, 1.3, wick))


static func box_lantern(mb: MapBuilder, area: String, at: Vector3, yaw: float, k: float) -> void:
	var iron := ChapelDress.IRON
	var s := 0.26 * k
	var h := 0.42 * k
	mb.obox(area, at + Vector3(0, 0.02 * k, 0), Vector3(s + 0.04, 0.04 * k, s + 0.04), Vector3(0, yaw, 0), iron)
	var b := Basis(Vector3.UP, yaw)
	for cx: float in [-1.0, 1.0]:
		for cz: float in [-1.0, 1.0]:
			mb.obox(area, at + b * Vector3(cx * s / 2.0, h / 2.0, cz * s / 2.0), Vector3(0.025 * k, h, 0.025 * k), Vector3(0, yaw, 0), iron)
	mb.pane(area, at + Vector3(0, 0.06 * k, 0), s * 0.3, h * 0.55)
	mb.obox(area, at + Vector3(0, h + 0.03 * k, 0), Vector3(s + 0.06, 0.05 * k, s + 0.06), Vector3(0, yaw, 0), iron)
	mb.obox(area, at + Vector3(0, h + 0.1 * k, 0), Vector3(s * 0.6, s * 0.6, s * 0.6), Vector3(0.785, yaw + 0.785, 0), iron)
	mb.obox(area, at + Vector3(0, h + 0.22 * k, 0), Vector3(0.03, 0.1 * k, 0.1 * k), Vector3(0, yaw, 0), iron)
