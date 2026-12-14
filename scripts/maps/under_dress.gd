class_name UnderDress
extends ChapelDress

const ROCK := "#3a3632"
const ROCK_DARK := "#2a2724"
const TORCH := "#ff9a4a"
const METAL := "#2b2a28"
const METAL_EDGE := "#3d3a35"
const RIVET := "#4a4640"
const BRASS := "#7a6438"
const COPPER := "#7a4a2e"
const PORCELAIN := "#d8d4c8"
const LAB := "X"
const ABOVE_FLAGS := 0.031


static func dress(mb_: MapBuilder, key: String, o_: Vector2) -> void:
	var d := UnderDress.new()
	d.mb = mb_
	d.g = key
	d.o = o_
	d.rng.seed = 23
	d._cells()
	d._charnel()
	d._antechamber()
	d._well()
	d._rubble_under()
	d._damp()
	d._masons()
	d._gaolers_corner()
	d._stores()
	FloorWear.rooms(d, mb_.layout.buildings[key], {}, 0.35)


func _torch(x: float, z: float, n: Vector2, wall: Dictionary, y := 2.1, lit := false) -> void:
	_ob(Vector3(x, y - 0.25, z), Vector3(0.1, 0.3, 0.1), Vector3.ZERO, IRON, wall)
	_ob(Vector3(x + n.x * 0.12, y - 0.1, z + n.y * 0.12), Vector3(0.06, 0.06, 0.24), Vector3(0, atan2(n.x, n.y), 0), IRON, wall)
	if not lit:
		_ob(Vector3(x + n.x * 0.22, y - 0.2, z + n.y * 0.22), Vector3(0.08, 0.16, 0.08), Vector3(-n.y * 0.25, 0, n.x * 0.25), "#1a1612", wall)
		return
	_ob(Vector3(x + n.x * 0.22, y - 0.12, z + n.y * 0.22), Vector3(0.09, 0.32, 0.09), Vector3(-n.y * 0.25, 0, n.x * 0.25), "#4a3626", wall)
	var fire := W(x + n.x * 0.24, y + 0.15, z + n.y * 0.24)
	_flame(x + n.x * 0.24, z + n.y * 0.24, y + 0.04, 0.13, fire)
	mb._late_lights.append(Lamp.light(W(x + n.x * 0.62, y + 0.16, z + n.y * 0.62), g, "torch", 5.5, 9.0, TORCH, 1.5, fire))


func _cells() -> void:
	_dead_cleric(Vector3(20.0, 0, 0.55), "#1c1a1e", "#141216", "#e8e4da", false)
	_ob(Vector3(22.0, 0.02, 2.6), Vector3(0.3, 0.03, 0.22), Vector3(0, 0.5, 0), "#3a2418")
	for s: float in [-1.0, 1.0]:
		_ob(Vector3(22.0 + s * 0.06, 0.045, 2.6 + s * 0.035), Vector3(0.13, 0.01, 0.2), Vector3(0, 0.5, -s * 0.06), "#d8cfb4")
	mb._journal("journal_priest", Vector2(o.x + 22.0, o.y + 2.6), [o.x + 21.75, o.y + 2.35, o.x + 22.25, o.y + 2.85])
	var hinge := Vector3(19.4, 0, 5.0)
	var b := Basis(Vector3.UP, -1.75) * Basis(Vector3.FORWARD, 0.06)
	var bars: Array = []
	for k in 7:
		bars.append([Vector3(0.1 + 0.17 * k, 1.05, 0), Vector3(0.04, 2.1, 0.04)])
	bars.append([Vector3(0.6, 0.1, 0), Vector3(1.2, 0.06, 0.06)])
	bars.append([Vector3(0.6, 2.05, 0), Vector3(1.2, 0.06, 0.06)])
	bars.append([Vector3(0.6, 1.1, 0), Vector3(1.2, 0.05, 0.05)])
	for p: Array in bars:
		var c: Vector3 = b * (p[0] as Vector3)
		_ob(hinge + c + Vector3(0, 0.02, 0), p[1], b.get_euler(), IRON)
	_collide(19.15, 5.0, 19.45, 6.2, 2.0, "prop")
	_ferryman(Vector3(14.6, 0, 0.45))
	_straw(13.2, 3.4)
	_ob(Vector3(16.6, 0.18, 4.2), Vector3(0.3, 0.36, 0.3), Vector3(0, 0.3, 0), "#4a4038")
	_collide(16.45, 4.05, 16.75, 4.35, 0.36)
	_cell_door()
	for s: float in [-1.0, 1.0]:
		_ob(Vector3(25.3 + s * 0.4, 1.3, 0.2), Vector3(0.12, 0.08, 0.12), Vector3.ZERO, IRON)
		_ob(Vector3(25.3 + s * 0.4, 0.9, 0.24), Vector3(0.03, 0.8, 0.03), Vector3(0, 0, s * 0.1), IRON)
	_straw(26.5, 2.8)
	_ob(Vector3(24.0, 0.015, 3.6), Vector3(0.26, 0.03, 0.26), Vector3(0, 0.4, 0), "#6a6a66")
	_torch(14.5, 7.85, Vector2(0, -1), { "occ": g, "line": [2.0, o.y + 8.0] })


func _ferryman(p: Vector3) -> void:
	var bone := "#e3dac4"
	var coat := "#4e4630"
	_ob(p + Vector3(0, 0.32, 0.1), Vector3(0.6, 0.62, 0.42), Vector3(-0.2, 0.05, 0), coat)
	_ob(p + Vector3(0, 0.12, 0.5), Vector3(0.52, 0.22, 0.6), Vector3(0, 0.05, 0), "#3e3826")
	_ob(p + Vector3(0, 0.64, 0.02), Vector3(0.4, 0.12, 0.26), Vector3(-0.2, 0, 0), "#5a5038")
	_ob(p + Vector3(0.0, 0.76, 0.08), Vector3(0.2, 0.22, 0.22), Vector3(0.45, -0.2, 0.1), bone)
	_ob(p + Vector3(0.02, 0.65, 0.17), Vector3(0.14, 0.05, 0.12), Vector3(0.4, -0.2, 0.1), bone)
	for s: float in [-1.0, 1.0]:
		_ob(p + Vector3(s * 0.34, 0.85, 0.02), Vector3(0.07, 0.5, 0.07), Vector3(0, 0, s * 0.4), coat)
		_ob(p + Vector3(s * 0.46, 1.16, 0.0), Vector3(0.12, 0.07, 0.12), Vector3.ZERO, IRON)
		var ring := Vector3(s * 0.46, 1.8, 0.15 - p.z)
		var link := ring - Vector3(s * 0.46, 1.2, 0.0)
		_ob(p + ring + Vector3(0, 0, 0.03), Vector3(0.06, 0.06, 0.08), Vector3.ZERO, IRON)
		_ob(p + ring - link / 2.0, Vector3(0.03, link.length(), 0.03), Vector3(atan2(link.z, link.y), 0, 0), IRON)
		_ob(p + Vector3(s * 0.14, 0.11, 0.98), Vector3(0.13, 0.15, 0.5), Vector3(0, s * 0.15, 0), "#2a2018")
	_ob(p + Vector3(0.12, 0.25, 0.52), Vector3(0.36, 0.05, 0.07), Vector3(0, 0.1, 0), "#2e2216")
	_round(p.x - 0.6, p.z + 0.85, 0.32, 0.04, "#2e2a1e")
	_round(p.x - 0.6, p.z + 0.85, 0.17, 0.16, "#2e2a1e", 0.04)
	_collide(p.x - 0.45, p.z - 0.4, p.x + 0.45, p.z + 1.3, 0.7)


func _cell_door() -> void:
	var cd: Dictionary = mb.layout.data.get("cell_door", {})
	if cd.is_empty() or String(cd.get("in", "")) != g:
		return
	var x0 := float(cd.door[0])
	var x1 := float(cd.door[1])
	var z := float(cd.wall_z)
	var gr := R(x0, z - 0.06, x1, z + 0.06)
	mb._late_gates.append({ "id": MapBuilder.CELL_DOOR, "between": [g, g], "name": "Cell door", "style": "cell", "cost": 0, "lock": "cell",
		"at": Vector2(o.x + (x0 + x1) / 2.0, o.y + z), "axis": "x", "width": x1 - x0, "building": g, "rect": gr,
		"hinge": W(x0, 0.0, z), "collider": { "type": "box", "min": [gr[0], gr[1]], "max": [gr[2], gr[3]], "h": 2.2,
			"kind": "bars", "noRay": true, "surface": "metal" } })
	_collide(x0 - 0.06, z - (x1 - x0), x0 + 0.08, z - 0.06, 2.2)
	var spots: Array = []
	for s: Array in cd.tool.spots:
		spots.append([W(float(s[0]), float(s[2]), float(s[1])), float(s[3])])
	mb.quest.cell = { "door": MapBuilder.CELL_DOOR, "tool": String(cd.tool.name), "spots": spots }


func _straw(x: float, z: float) -> void:
	for k in 6:
		_ob(Vector3(x + rng.randf_range(-0.5, 0.5), 0.03, z + rng.randf_range(-0.4, 0.4)), Vector3(rng.randf_range(0.4, 0.8), 0.05, rng.randf_range(0.3, 0.6)),
			Vector3(0, rng.randf() * TAU, 0), ["#8a7a48", "#7a6a3c", "#968650"][k % 3])


func _charnel() -> void:
	for x0: float in [12.4, 16.6, 23.4]:
		var w := 4.0
		_box(x0, 19.45, x0 + w, 19.85, 2.6, ROCK_DARK)
		for y: float in [0.5, 1.3, 2.1]:
			_box(x0 + 0.04, 19.1, x0 + w - 0.04, 19.8, 0.08, ROCK, y)
			var x := x0 + 0.3
			while x < x0 + w - 0.2:
				if rng.randf() < 0.55:
					_ob(Vector3(x, y + 0.18, 19.35), Vector3(0.2, 0.2, 0.22), Vector3(0, rng.randf_range(-0.5, 0.5), 0), "#ddd3bb")
				else:
					_ob(Vector3(x, y + 0.1, 19.4), Vector3(0.5, 0.06, 0.07), Vector3(0, rng.randf_range(-0.2, 0.2), 0), "#cfc5ab")
				x += 0.32
		_collide(x0, 19.1, x0 + w, 19.85, 2.6, "stone")
	_box(16.0, 14.6, 20.5, 15.6, 0.08, "#4a3626", 0.82)
	for c: Vector2 in [Vector2(16.2, 14.8), Vector2(20.3, 14.8), Vector2(16.2, 15.4), Vector2(20.3, 15.4)]:
		_box(c.x - 0.06, c.y - 0.06, c.x + 0.06, c.y + 0.06, 0.82, "#3a2a1c")
	_collide(16.0, 14.6, 20.5, 15.6, 0.9)
	_ob(Vector3(17.3, 0.92, 15.0), Vector3(0.2, 0.2, 0.22), Vector3(0, 0.6, 0), "#ddd3bb")
	_ob(Vector3(18.6, 0.88, 15.2), Vector3(0.3, 0.1, 0.2), Vector3(0, 0.2, 0), "#3a3b40")
	for c: Array in [[25.6, 17.4], [26.6, 17.8], [26.2, 16.6]]:
		_round(float(c[0]), float(c[1]), 0.4, 1.0, "#4a3a28")
		_round(float(c[0]), float(c[1]), 0.42, 0.06, IRON, 0.75)
		mb.circle(o.x + float(c[0]), o.y + float(c[1]), 0.4, 1.0, "prop", { "surface": "wood" })
	_torch(20.0, 19.8, Vector2(0, -1), { "occ": g, "line": [2.0, o.y + 20.0] }, 3.1)
	_bone_heap(13.2, 13.0)


func _antechamber() -> void:
	var dz := 10.0
	var half := 1.5
	var h := 3.2
	mb.in_era(Era.PRESENT, _metal_frame.bind(dz, half, h))
	var gr := R(-0.15, dz - half, 0.45, dz + half)
	mb._late_gates.append({ "id": MapBuilder.LAB_DOOR, "between": [g, LAB], "name": "The sealed door", "style": "sealed", "cost": 0,
		"lock": "sealed", "at": Vector2(o.x, o.y + dz), "axis": "z", "width": 2.0 * half, "building": "", "rect": gr,
		"leaves": { "x": o.x + 0.3, "z": o.y + dz, "half": half, "h": h },
		"collider": { "type": "box", "min": [gr[0], gr[1]], "max": [gr[2], gr[3]], "h": h, "kind": "building", "surface": "metal", "era": Era.PRESENT } })
	var lab_wall := { "occ": LAB, "line": [1.0, o.x] }
	mb.in_era(Era.PRESENT, _power_to_the_door.bind(dz, half, h, lab_wall))
	for k in 8:
		var p := Vector3(1.2 + rng.randf_range(0.0, 1.4), 0.0, dz + rng.randf_range(-2.8, 2.8))
		if absf(p.z - dz) < 1.6:
			p.z += 2.0 * signf(p.z - dz + 0.01)
		var sz := rng.randf_range(0.15, 0.4)
		_ob(p + Vector3(0, sz * 0.4, 0), Vector3(sz, sz * 0.7, sz * 0.9), Vector3(rng.randf(), rng.randf() * TAU, rng.randf()), [ROCK, ROCK_DARK, "#4a4640"][k % 3])
	_torch(0.2, 6.6, Vector2(1, 0), lab_wall)
	_torch(0.2, 13.4, Vector2(1, 0), lab_wall)
	_ob(Vector3(8.6, 0.25, 3.2), Vector3(0.5, 0.5, 1.7), Vector3(0, 0.5, 0.1), "#8a8474")
	_ob(Vector3(9.5, 0.17, 2.0), Vector3(0.3, 0.32, 0.3), Vector3(0.3, 0.9, 0.2), "#8a8474")
	_collide(8.0, 2.2, 9.3, 4.2, 0.5, "stone")


func _metal_frame(dz: float, half: float, h: float) -> void:
	for s: float in [-1.0, 1.0]:
		_ob(Vector3(0.45, h / 2.0 + 0.1, dz + s * (half + 0.3)), Vector3(0.6, h + 0.2, 0.55), Vector3.ZERO, METAL_EDGE)
		for k in 7:
			_ob(Vector3(0.76, 0.3 + k * 0.48, dz + s * (half + 0.3)), Vector3(0.05, 0.06, 0.06), Vector3.ZERO, RIVET)
	_ob(Vector3(0.45, h + 0.35, dz), Vector3(0.6, 0.5, 2.0 * half + 1.2), Vector3.ZERO, METAL_EDGE)
	for k in 9:
		_ob(Vector3(0.76, h + 0.35, dz - half - 0.3 + k * (2.0 * half + 0.6) / 8.0), Vector3(0.05, 0.06, 0.06), Vector3.ZERO, RIVET)
	for s: float in [-1.0, 1.0]:
		_collide(0.0, dz + (half if s > 0 else -half - 0.6), 0.8, dz + (half + 0.6 if s > 0 else -half), h + 0.6, "stone")
	for k in 9:
		var a := TAU * k / 9.0
		_round(2.6 + cos(a) * 1.3, dz + sin(a) * 1.3, 0.05, 0.1 + 0.08 * float(k % 3), WAX[k % 3], 0.0, "candle")


func _well() -> void:
	var c := Vector2(32.0, 10.5)
	var hf := 1.5
	for e: Array in [[c.x - hf - 0.15, c.y - hf - 0.15, c.x + hf + 0.15, c.y - hf], [c.x - hf - 0.15, c.y + hf, c.x + hf + 0.15, c.y + hf + 0.15],
			[c.x + hf, c.y - hf, c.x + hf + 0.15, c.y + hf]]:
		_box(float(e[0]), float(e[1]), float(e[2]), float(e[3]), 0.08, ROCK)
	_torch(33.6, 0.2, Vector2(0, 1), {}, 2.1, true)
	_torch(35.8, 17.0, Vector2(-1, 0), { "occ": g, "line": [1.0, o.x + 36.0] })


func _rubble_under() -> void:
	for k in 14:
		var p := Vector2(rng.randf_range(13.0, 27.0), rng.randf_range(8.6, 11.4)) if k < 5 else Vector2(rng.randf_range(1.5, 11.0), rng.randf_range(1.0, 19.0))
		if k >= 5 and p.distance_to(Vector2(2.6, 10.0)) < 2.4:
			continue
		var sz := rng.randf_range(0.08, 0.22)
		_ob(Vector3(p.x, sz * 0.35, p.y), Vector3(sz, sz * 0.6, sz * 0.8), Vector3(rng.randf(), rng.randf() * TAU, 0), [ROCK, ROCK_DARK][k % 2])

func _damp() -> void:
	var grime := "#2a2824"
	for e: Array in [[0.2, 0.2, 35.8, 0.45], [0.2, 19.55, 35.8, 19.8], [0.2, 0.2, 0.45, 19.8], [35.55, 0.2, 35.8, 19.8],
			[11.55, 0.2, 11.8, 8.4], [11.55, 11.6, 11.8, 19.8], [12.2, 0.2, 12.45, 8.4], [12.2, 11.6, 12.45, 19.8],
			[27.55, 0.2, 27.8, 8.4], [27.55, 11.6, 27.8, 19.8], [28.2, 0.2, 28.45, 8.4], [28.2, 11.6, 28.45, 19.8],
			[12.2, 8.2, 18.4, 8.45], [21.6, 8.2, 27.8, 8.45], [12.2, 11.55, 18.4, 11.8], [21.6, 11.55, 27.8, 11.8]]:
		_box(float(e[0]), float(e[1]), float(e[2]), float(e[3]), 0.004, grime, ABOVE_FLAGS)
	for p: Array in [[6.2, 8.0, 1.6], [4.0, 15.2, 1.1], [9.0, 12.4, 0.8], [15.5, 10.6, 0.9], [24.0, 9.4, 1.2], [31.0, 15.5, 1.3],
			[33.5, 5.0, 0.8], [22.5, 16.8, 0.9]]:
		_puddle(float(p[0]), float(p[1]), float(p[2]))
	var dc := Vector2(20.0, 10.0)
	_box(dc.x - 0.4, dc.y - 0.4, dc.x + 0.4, dc.y + 0.4, 0.008, "#121110", ABOVE_FLAGS)
	for k in 5:
		_box(dc.x - 0.34 + k * 0.16, dc.y - 0.38, dc.x - 0.3 + k * 0.16, dc.y + 0.38, 0.03, IRON, 0.006)
	_box(dc.x - 0.42, dc.y - 0.42, dc.x + 0.42, dc.y - 0.36, 0.035, IRON, 0.006)
	_box(dc.x - 0.42, dc.y + 0.36, dc.x + 0.42, dc.y + 0.42, 0.035, IRON, 0.006)
	_puddle(dc.x + 0.6, dc.y + 0.3, 0.7)


func _puddle(x: float, z: float, r: float) -> void:
	for k in 3:
		var a := rng.randf() * TAU
		var c := Vector3(x + cos(a) * r * 0.3, ABOVE_FLAGS + 0.002 + 0.002 * k, z + sin(a) * r * 0.3)
		_ob(c, Vector3(r * rng.randf_range(0.9, 1.4), 0.006, r * rng.randf_range(0.5, 0.8)), Vector3(0, rng.randf() * TAU, 0),
			["#24282a", "#202426", "#282c2c"][k])


func _masons() -> void:
	for b: Array in [[3.4, 1.2, 1.2, 0.7, 0.0, 0.1], [4.7, 1.15, 1.1, 0.7, 0.0, -0.05], [4.0, 1.2, 1.15, 0.65, 0.6, 0.2]]:
		_ob(Vector3(float(b[0]), float(b[4]) + 0.3, float(b[1])), Vector3(float(b[2]), 0.6, float(b[3])), Vector3(0, float(b[5]), 0), "#5a564e")
	_collide(2.7, 0.7, 5.35, 1.65, 1.2, "stone")
	for s: float in [-1.0, 1.0]:
		var tx := 5.5 + s * 0.8
		_ob(Vector3(tx, 0.4, 18.3), Vector3(0.08, 0.8, 0.7), Vector3(0, 0, 0), "#3a2c20")
		_ob(Vector3(tx, 0.78, 18.3), Vector3(0.12, 0.06, 0.12), Vector3.ZERO, "#3a2c20")
	_ob(Vector3(5.5, 0.84, 18.3), Vector3(2.2, 0.06, 0.4), Vector3(0, 0.03, 0), "#4a3626")
	_ob(Vector3(5.1, 0.92, 18.25), Vector3(0.3, 0.1, 0.2), Vector3(0, 0.4, 0), "#5a564e")
	_ob(Vector3(6.0, 0.89, 18.35), Vector3(0.22, 0.02, 0.03), Vector3(0, 1.1, 0), IRON)
	_collide(4.5, 18.0, 6.5, 18.6, 0.9)
	for c: Vector2 in [Vector2(6.5, 5.5), Vector2(7.0, 14.0), Vector2(23.0, 15.8)]:
		_chain(c.x, c.y)


func _chain(x: float, z: float) -> void:
	var y := 4.0
	var k := 0
	while y > 2.5:
		_ob(Vector3(x, y - 0.06, z), Vector3(0.05 if k % 2 == 0 else 0.015, 0.12, 0.015 if k % 2 == 0 else 0.05), Vector3.ZERO, IRON)
		y -= 0.1
		k += 1
	_ob(Vector3(x + 0.03, y - 0.08, z), Vector3(0.02, 0.16, 0.02), Vector3(0, 0, 0.4), IRON)


func _gaolers_corner() -> void:
	_box(25.6, 7.1, 27.0, 7.75, 0.05, "#3a2c20", 0.72)
	for c: Vector2 in [Vector2(25.7, 7.2), Vector2(26.9, 7.2), Vector2(25.7, 7.65), Vector2(26.9, 7.65)]:
		_box(c.x - 0.04, c.y - 0.04, c.x + 0.04, c.y + 0.04, 0.72, "#2e2218")
	_round(26.0, 7.4, 0.05, 0.1, "#5a5a56", 0.77)
	_round(26.6, 7.45, 0.035, 0.06, WAX[0], 0.77, "candle")
	_collide(25.6, 7.1, 27.0, 7.8, 0.8)
	_round(26.3, 6.5, 0.2, 0.45, "#3a2c20")
	mb.circle(o.x + 26.3, o.y + 6.5, 0.2, 0.45, "prop", { "surface": "wood" })
	var passage_wall := { "occ": g, "line": [2.0, o.y + 8.0] }
	_ob(Vector3(24.4, 1.6, 7.84), Vector3(0.9, 0.3, 0.04), Vector3.ZERO, "#3a2c20", passage_wall)
	for k in 5:
		_ob(Vector3(24.05 + k * 0.18, 1.55, 7.8), Vector3(0.02, 0.06, 0.05), Vector3.ZERO, IRON, passage_wall)
	_round(13.1, 7.3, 0.2, 0.34, "#3e3830")
	mb.circle(o.x + 13.1, o.y + 7.3, 0.2, 0.34, "prop", { "surface": "wood" })


func _stores() -> void:
	for c: Array in [[29.3, 1.0, 0.0, 0.1], [30.4, 1.05, 0.0, -0.08], [29.4, 2.05, 0.0, 0.05], [29.8, 1.5, 0.8, 0.3]]:
		var cc := Vector3(float(c[0]), float(c[2]) + 0.4, float(c[1]))
		_ob(cc, Vector3(0.9, 0.8, 0.9), Vector3(0, float(c[3]), 0), "#4a3a28")
		_ob(cc + Vector3(0, 0.0, 0.0), Vector3(0.94, 0.08, 0.94), Vector3(0, float(c[3]), 0), "#3a2c20")
	_collide(28.8, 0.5, 30.95, 2.55, 1.6)
	for k in 3:
		_ob(Vector3(31.4 + k * 0.45, 0.22, 0.75 + (k % 2) * 0.2), Vector3(0.5, 0.44, 0.4), Vector3(0.1, rng.randf() * 0.6, 0.05), "#6a5c44")
	_collide(31.1, 0.45, 32.6, 1.25, 0.5)
	for k in 4:
		_round(34.6, 1.4, 0.42 - k * 0.07, 0.05, "#7a6a48", k * 0.05)
	_round(34.6, 1.4, 0.14, 0.2, "#2e2a24")
	mb.circle(o.x + 34.6, o.y + 1.4, 0.42, 0.25, "prop", { "surface": "wood" })
	for k in 12:
		var a := rng.randf() * TAU
		var rr := rng.randf() * 0.35
		_ob(Vector3(34.8 + cos(a) * rr, 0.015 + 0.012 * (k % 3), 6.0 + sin(a) * rr), Vector3(0.1, 0.03, 0.05), Vector3(0, rng.randf() * TAU, 0), IRON)
	_round(29.0, 18.8, 0.4, 1.0, "#4a3a28")
	_round(29.0, 18.8, 0.42, 0.06, IRON, 0.75)
	mb.circle(o.x + 29.0, o.y + 18.8, 0.4, 1.0, "prop", { "surface": "wood" })


func _bone_heap(x: float, z: float) -> void:
	for k in 9:
		var a := rng.randf() * TAU
		var rr := rng.randf() * 0.45
		if k % 3 == 0:
			_ob(Vector3(x + cos(a) * rr, 0.1, z + sin(a) * rr), Vector3(0.18, 0.18, 0.2), Vector3(rng.randf(), rng.randf() * TAU, 0), "#d8cfb8")
		else:
			_ob(Vector3(x + cos(a) * rr, 0.05 + 0.04 * (k % 2), z + sin(a) * rr), Vector3(0.45, 0.05, 0.06), Vector3(0, rng.randf() * TAU, 0.1), "#cfc5ab")
	mb.circle(o.x + x, o.y + z, 0.5, 0.3, "prop", { "surface": "wood" })


func _power_to_the_door(dz: float, half: float, h: float, lab_wall: Dictionary) -> void:
	var dc := Vector3(0.78, h * 0.82, dz - half - 0.3)
	_ob(dc, Vector3(0.08, 0.36, 0.36), Vector3.ZERO, BRASS)
	_ob(dc + Vector3(0.045, 0, 0), Vector3(0.01, 0.28, 0.28), Vector3.ZERO, "#2a2a24")
	_ob(dc + Vector3(0.055, -0.04, -0.05), Vector3(0.008, 0.12, 0.014), Vector3(0.7, 0, 0), "#b03a2a")
	var cy := float(h) + 0.72
	var cz := dz - half - 0.55
	_ob(Vector3(0.28, (cy + 4.0) / 2.0, cz), Vector3(0.06, 4.0 - cy + 0.06, 0.06), Vector3.ZERO, COPPER, lab_wall)
	_ob(Vector3(0.28, 3.93, (cz + 0.3) / 2.0), Vector3(0.06, 0.06, cz - 0.3), Vector3.ZERO, COPPER, lab_wall)
	for k in 4:
		_ob(Vector3(0.22, 3.93, 1.0 + k * 2.0), Vector3(0.1, 0.1, 0.1), Vector3.ZERO, PORCELAIN, lab_wall)
