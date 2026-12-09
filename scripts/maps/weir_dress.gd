class_name WeirDress
extends ChapelDress

const LAMPLIT := "#f2a850"
const PANE_BACK := 0.017
const PANE_FRONT := 0.027
const PANE_INSET := 0.002
const VENT_BOARD := "#3a2e22"
const VENT_CAP := "#4a3c28"
const STACK := "#3e3934"
const DOOR_LAMP := Vector2(2.4, 0.7)


static func dress(mb_: MapBuilder) -> void:
	var d := WeirDress.new()
	d.mb = mb_
	d.rng.seed = 151
	var mill: Dictionary = mb_.layout.data.get("mill", {})
	if mill.is_empty():
		return
	var mk := String(mill.get("building", "M"))
	var gk := String(mill.gatehouse.building)
	for key: String in [mk, gk]:
		d.g = key
		d.o = MapLayout._v2(mb_.layout.buildings[key].at)
		d._lamplit_windows(mb_.layout.buildings[key])
	d.g = mk
	d.o = MapLayout._v2(mb_.layout.buildings[mk].at)
	d._roofline(mb_.layout.buildings[mk])
	d._door_lamp(mb_.layout.buildings[mk])


func _lamplit_windows(b: Dictionary) -> void:
	for wall: Dictionary in b.walls:
		if String(wall.kind) != "outer":
			continue
		var a := o + MapLayout._v2(wall.from)
		var c := o + MapLayout._v2(wall.to)
		var vertical := is_equal_approx(a.x, c.x)
		var e := a.x if vertical else a.y
		var base := o.y if vertical else o.x
		var size := MapLayout._v2(b.size)
		var out := signf(e - ((o.x + size.x / 2.0) if vertical else (o.y + size.y / 2.0)))
		var t0 := e + out * PANE_BACK
		var t1 := e + out * PANE_FRONT
		for w: Array in wall.get("windows", []):
			var s0 := base + float(w[0]) - float(w[1]) / 2.0 + PANE_INSET
			var s1 := base + float(w[0]) + float(w[1]) / 2.0 - PANE_INSET
			var r := [minf(t0, t1), s0, maxf(t0, t1), s1] if vertical else [s0, minf(t0, t1), s1, maxf(t0, t1)]
			mb.piece("glass", g, r, float(w[3]) - float(w[2]) - PANE_INSET * 2.0, LAMPLIT, float(w[2]) + PANE_INSET,
				{ "line": [1.0, e] if vertical else [2.0, e] })


func _roofline(b: Dictionary) -> void:
	var size := MapLayout._v2(b.size)
	var rf: Dictionary = b.roof
	var wh := float(b.wall_h)
	var rise := float(rf.rise)
	var ridge := wh + rise
	var mid_z := o.y + size.y / 2.0
	var vx := o.x + size.x * 0.58
	mb.piece("roof", g, [vx - 0.8, mid_z - 0.6, vx + 0.8, mid_z + 0.6], 0.75, VENT_BOARD, ridge - 0.2)
	mb.piece("roof", g, [vx - 0.7, mid_z - 0.62, vx + 0.7, mid_z + 0.62], 0.36, "#1a1612", ridge + 0.08)
	mb.piece("roof", g, [vx - 0.9, mid_z - 0.75, vx + 0.9, mid_z + 0.75], 0.55, VENT_CAP, ridge + 0.55,
		{ "ridge": "x", "ov": 0.15, "shingle": String(rf.shingle), "gable": VENT_BOARD })
	var sx := o.x + size.x * 0.82
	var sz := mid_z + size.y * 0.22
	var sy := wh + rise * (1.0 - absf(sz - mid_z) / (size.y / 2.0))
	mb.piece("roof", g, [sx - 0.4, sz - 0.4, sx + 0.4, sz + 0.4], 1.5, STACK, sy - 0.6)
	mb.piece("roof", g, [sx - 0.48, sz - 0.48, sx + 0.48, sz + 0.48], 0.14, "#4a443c", sy + 0.9)
	for k in 2:
		mb.piece("roof", g, [sx - 0.3 + k * 0.38, sz - 0.12, sx - 0.08 + k * 0.38, sz + 0.12], 0.3, "#3a342c", sy + 1.04)


func _door_lamp(b: Dictionary) -> void:
	var size := MapLayout._v2(b.size)
	for id: String in b.doors:
		var dp := MapLayout._v2(b.doors[id])
		if not is_equal_approx(dp.y, size.y):
			continue
		var p := o + dp + DOOR_LAMP
		var ga := mb.layout.area_at(p.x, p.y)
		mb.round_piece("pole", ga, p.x, p.y, 0.07, 2.3, WOOD_DARK)
		mb.circle(p.x, p.y, 0.12, 2.3, "prop", { "surface": "wood" })
		mb.obox(ga, Vector3(p.x - 0.22, 2.22, p.y), Vector3(0.5, 0.05, 0.05), Vector3.ZERO, WOOD_DARK)
		mb.obox(ga, Vector3(p.x - 0.42, 2.1, p.y), Vector3(0.02, 0.2, 0.02), Vector3.ZERO, IRON)
		mb.obox(ga, Vector3(p.x - 0.42, 1.98, p.y), Vector3(0.2, 0.04, 0.2), Vector3.ZERO, IRON)
		mb.obox(ga, Vector3(p.x - 0.42, 1.68, p.y), Vector3(0.22, 0.04, 0.22), Vector3.ZERO, IRON)
		for c: Vector2 in [Vector2(-0.09, -0.09), Vector2(0.09, -0.09), Vector2(-0.09, 0.09), Vector2(0.09, 0.09)]:
			mb.obox(ga, Vector3(p.x - 0.42 + c.x, 1.83, p.y + c.y), Vector3(0.02, 0.32, 0.02), Vector3.ZERO, IRON)
		mb.pieces.append({ "kind": "glow", "group": ga, "rect": [p.x - 0.5, p.y - 0.08, p.x - 0.34, p.y + 0.08], "h": 0.26, "color": "#ffb45a", "y0": 1.71 })
		mb._late_lights.append({ "type": "point", "pos": [p.x - 0.42, 1.85, p.y + 0.3], "color": "ffb45a", "intensity": 4.5, "distance": 10.0,
			"decay": 1.3, "area": ga })
