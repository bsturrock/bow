class_name AtticDress
extends InnDress

const UPSTAIRS := "H"
const TRAP := Vector2(19.5, 15.0)
const TRAP_SIZE := Vector2(0.8, 0.74)
const JOISTS := [14.55, 15.45]
const CEILING := 2.42
const JOIST_H := 0.14
const LINEN_STORE := [17.0, 22.0]
const FOOT := Vector2(19.5, 16.05)
const LADDER_W := 0.44
const LADDER_TOP := Vector3(19.5, 2.4, 14.92)
const LADDER_LAND := Vector2(19.5, 16.6)
const RUNG_EVERY := 0.3
const HATCH := Vector2(6.0, 4.4)
const HATCH_HALF := 0.45
const HATCH_LAND := Vector2(5.3, 3.5)
const SLOPE_FOOT := 1.15
const SLOPE_TOP := 2.4
const SLOPE_DEEP := 1.25
const RAFTERS := [0.55, 1.65, 2.75, 3.85, 4.95, 6.05, 7.2]
const SCRATCHED := 2
const PALLET := Rect2(1.45, 0.3, 2.0, 0.85)
const PALLET_H := 0.14
const STRAW_TICK := "#8a7a4c"
const STRAW_OLD := "#5e5236"
const SLATE := "#2a2826"
const BOARDS_OLD := ["#4e3e2c", "#5a4632", "#463626"]
const SIGNS := [["#2e3e3a", "#8a7440"], ["#4a2a24", "#b8a070"], ["#2a3040", "#c8b890"]]
const LAMP_GLASS := "#9aa8a2"
const WICK := "#d8ccb0"
const POLE := "#5a4630"
const BRASS_OLD := "#8a7448"
const MOON := "8a9ab8"
const LADDER_WOOD := "#7a5c3a"
const RAFTER := "#4a3826"
const BOLT := "#3a3a3c"
const BOLT_RUST := "#4a3428"
const RAFTER_PALE := "#56422c"

var spots := {}


static func dress(mb_: MapBuilder, key: String, o_: Vector2) -> void:
	var d := AtticDress.new()
	d.mb = mb_
	d.g = key
	d.o = o_
	d.rng.seed = 67
	d._slope()
	d._pallet()
	d._hatch()
	d._lumber()
	d._window_light()
	mb_.in_era(Era.PAST, d._his_things)
	FloorWear.rooms(d, mb_.layout.buildings[key], {}, 0.3, [Rect2(HATCH - Vector2.ONE * 0.6, Vector2.ONE * 1.2)])
	d.spots.rafter = { "at": d.W(RAFTERS[SCRATCHED], SLOPE_FOOT + 0.35, 0.3), "rect": d.R(PALLET.position.x, PALLET.end.y - 0.05, PALLET.end.x,
		PALLET.end.y + 0.05) }
	if mb_.layout.buildings.has(UPSTAIRS):
		var up := AtticDress.new()
		up.mb = mb_
		up.g = UPSTAIRS
		up.o = MapLayout._v2(mb_.layout.buildings[UPSTAIRS].at)
		d.spots.ladder = up._linen_store_trap()
	mb_.quest.attic = d.spots


func _slope() -> void:
	var rise := SLOPE_TOP - SLOPE_FOOT
	var tilt := atan2(rise, SLOPE_DEEP)
	var run := Vector2(SLOPE_DEEP, rise).length()
	var mid := Vector3(0, (SLOPE_FOOT + SLOPE_TOP) / 2.0 - 0.06, 0.2 + SLOPE_DEEP / 2.0)
	for x: float in RAFTERS:
		_ob(Vector3(x, mid.y, mid.z), Vector3(0.11, 0.13, run + 0.1), Vector3(-tilt, 0, 0), RAFTER if x != RAFTERS[SCRATCHED] else RAFTER_PALE)
	_box(0.16, 0.16, 7.84, 0.3, 0.1, "#3a2c1e", SLOPE_FOOT - 0.12)
	var face := Basis.from_euler(Vector3(-tilt, 0, 0))
	var scored: float = RAFTERS[SCRATCHED]
	for k in 9:
		var along := -0.5 + k * 0.1
		var at := Vector3(scored + 0.058, mid.y, mid.z) + face * Vector3(0, rng.randf_range(-0.04, 0.04), along)
		_ob(at, Vector3(0.004, 0.012, 0.05 + 0.03 * (k % 3)), Vector3(-tilt + rng.randf_range(-0.6, 0.6), 0, 0), "#b8a47c")


func _pallet() -> void:
	var p := PALLET
	_box(p.position.x, p.position.y, p.end.x, p.end.y, 0.06, "#3a2e20")
	_box(p.position.x + 0.05, p.position.y + 0.04, p.end.x - 0.05, p.end.y - 0.04, PALLET_H - 0.06, STRAW_TICK, 0.06)
	for k in 10:
		var at := Vector2(rng.randf_range(p.position.x - 0.1, p.end.x + 0.1), p.end.y + rng.randf_range(-0.02, 0.2))
		_ob(Vector3(at.x, 0.012, at.y), Vector3(0.26, 0.012, 0.03), Vector3(0, rng.randf() * TAU, 0), STRAW_OLD)
	_ob(Vector3(p.position.x + 0.25, PALLET_H + 0.04, p.get_center().y), Vector3(0.36, 0.08, 0.5), Vector3(0, 0.1, 0), "#9a8a64")
	_collide(p.position.x, p.position.y, p.end.x, p.end.y, PALLET_H + 0.1)


func _hatch() -> void:
	var h := HATCH
	var w := HATCH_HALF
	_box(h.x - w, h.y - w, h.x + w, h.y + w, 0.6, "#050506", -0.62)
	for e: Array in [[-w - 0.06, -w - 0.06, w + 0.06, -w], [-w - 0.06, w, w + 0.06, w + 0.06], [-w - 0.06, -w, -w, w], [w, -w, w + 0.06, w]]:
		_box(h.x + float(e[0]), h.y + float(e[1]), h.x + float(e[2]), h.y + float(e[3]), 0.045, "#2e2418")
	var lid := Vector3(h.x + w + 0.08, 0.36, h.y)
	_ob(lid, Vector3(0.05, 0.72, w * 2.0), Vector3(0, 0, -0.2), "#4e3c28")
	for z: float in [-0.25, 0.25]:
		_ob(lid + Vector3(-0.03, 0.05, z), Vector3(0.02, 0.5, 0.05), Vector3(0, 0, -0.2), IRON)
	spots.attic_hatch = { "at": W(h.x, 0, h.y), "rect": R(h.x - w, h.y - w, h.x + w, h.y + w), "land": W(HATCH_LAND.x, 0, HATCH_LAND.y),
		"way": [W(h.x, -1.7, h.y), W(h.x - 0.05, 0.0, h.y - 0.1), W(HATCH_LAND.x, 0, HATCH_LAND.y)] }


func _lumber() -> void:
	for k in SIGNS.size():
		var s: Array = SIGNS[k]
		_leaning(0.42 + k * 0.1, 4.45 + k * 0.12, Vector2(0.9 - k * 0.08, 1.0 - k * 0.14), 0.24 + k * 0.03, s[0], s[1])
	_leaning(0.78, 5.25, Vector2(0.84, 0.7), 0.4, BOARDS_OLD[0], "")
	_collide(0.15, 3.85, 1.0, 5.7, 0.9)
	var shelf := Rect2(5.2, 0.32, 2.4, 0.36)
	_box(shelf.position.x, shelf.position.y, shelf.end.x, shelf.end.y, 0.04, BOARDS_OLD[1], 0.62)
	for x: float in [shelf.position.x + 0.06, shelf.end.x - 0.06]:
		_box(x - 0.03, shelf.position.y + 0.02, x + 0.03, shelf.end.y - 0.02, 0.62, BOARDS_OLD[2])
	_collide(shelf.position.x, shelf.position.y, shelf.end.x, shelf.end.y, 0.66)
	for k in 7:
		var x := shelf.position.x + 0.22 + k * 0.32
		var y := 0.66
		_round(x, shelf.get_center().y, 0.055, 0.025, BRASS_OLD, y)
		_round(x, shelf.get_center().y, 0.048, 0.17 + 0.02 * (k % 3), LAMP_GLASS, y + 0.025)
	for k in 3:
		var at := Vector2(7.3 - k * 0.22, 1.2 + (k % 2) * 0.16)
		_ob(Vector3(at.x, 0.045, at.y), Vector3(0.24, 0.07, 0.07), Vector3(0, 0.4 + k, 0), BOTTLES[(k + 2) % BOTTLES.size()])
	_barrel(7.3, 5.4, 0.28, 0.62, "#4a3a28")
	mb.circle(o.x + 7.3, o.y + 5.4, 0.3, 0.65, "prop", { "surface": "wood" })


func _leaning(foot_x: float, z: float, size: Vector2, lean: float, col: String, paint: String) -> void:
	var b := Basis.from_euler(Vector3(0, 0, lean))
	var c := Vector3(foot_x, 0, z) + b * Vector3(0, size.x / 2.0, 0)
	_ob(c, Vector3(0.04, size.x, size.y), Vector3(0, 0, lean), col)
	if paint != "":
		_ob(c + b * Vector3(0.023, 0.04, 0), Vector3(0.006, size.x * 0.55, size.y * 0.6), Vector3(0, 0, lean), paint)


func _window_light() -> void:
	_light(0.6, 1.5, 3.0, "still", MOON, 1.1, 4.5)


func _his_things() -> void:
	var p := PALLET
	_ob(Vector3(p.get_center().x + 0.2, 0.018, p.end.y + 0.32), Vector3(2.6, 0.035, 0.035), Vector3(0, 0.04, 0), POLE)
	var tip := Vector3(p.get_center().x + 1.5, 0.05, p.end.y + 0.37)
	_ob(tip, Vector3(0.12, 0.03, 0.03), Vector3(0, 0.04, 0), BRASS_OLD)
	_ob(tip + Vector3(0.06, 0.03, 0.0), Vector3(0.03, 0.08, 0.03), Vector3(0, 0, 0.5), BRASS_OLD)
	for k in 3:
		_round(p.position.x - 0.25, p.end.y + 0.15, 0.12 - k * 0.025, 0.025, WICK, k * 0.025)
	_round(p.position.x - 0.25, p.end.y + 0.15, 0.035, 0.005, "#3a3024", 0.075)
	_bottle(p.end.x + 0.15, p.position.y + 0.2, 0.0, 0.3, BOTTLES[0])
	_bottle(p.end.x + 0.3, p.position.y + 0.42, 0.0, 0.28, BOTTLES[2])
	_ob(Vector3(p.end.x + 0.05, 0.045, p.end.y + 0.12), Vector3(0.24, 0.07, 0.07), Vector3(0, 0.8, 0), BOTTLES[1])


func _linen_store_trap() -> Dictionary:
	var t := TRAP
	var ls: Array = LINEN_STORE
	for z: float in JOISTS:
		_box(ls[0] + 0.16, z - 0.06, ls[1] - 0.16, z + 0.06, JOIST_H, "#4a3826", CEILING)
	_box(t.x - TRAP_SIZE.x / 2.0, t.y - TRAP_SIZE.y / 2.0, t.x + TRAP_SIZE.x / 2.0, t.y + TRAP_SIZE.y / 2.0, 0.04, "#2a2016", CEILING + 0.06)
	for k in 4:
		var x := t.x - TRAP_SIZE.x / 2.0 + 0.04 + k * 0.19
		_box(x, t.y - TRAP_SIZE.y / 2.0 + 0.03, x + 0.17, t.y + TRAP_SIZE.y / 2.0 - 0.03, 0.02, "#5a4630", CEILING + 0.1)
	for z: float in JOISTS:
		_box(t.x + 0.18, z - 0.035, t.x + 0.3, z + 0.035, 0.03, IRON, CEILING - 0.03)
	mb.in_era(Era.PAST, _bolt_shot)
	mb.in_era(Era.BEFORE | Era.AFTER, _bolt_drawn)
	mb.in_era(Era.PAST, _ladder)
	var land := W(LADDER_LAND.x, 0, LADDER_LAND.y)
	return { "at": W(FOOT.x, 0, FOOT.y), "rect": R(FOOT.x - LADDER_W / 2.0, FOOT.y, FOOT.x + LADDER_W / 2.0, FOOT.y + 0.2), "land": land,
		"way": [W(LADDER_TOP.x, LADDER_TOP.y - 0.1, LADDER_TOP.z + 0.15), W(FOOT.x, 0.0, FOOT.y + 0.25), land] }


func _bolt_shot() -> void:
	var t := TRAP
	_box(t.x + 0.2, JOISTS[0] - 0.12, t.x + 0.28, JOISTS[1] + 0.12, 0.05, BOLT, CEILING - 0.08)
	_box(t.x + 0.215, JOISTS[1] + 0.12, t.x + 0.265, JOISTS[1] + 0.17, 0.14, BOLT, CEILING - 0.2)


func _bolt_drawn() -> void:
	var t := TRAP
	_box(t.x + 0.195, JOISTS[1] + 0.06, t.x + 0.285, JOISTS[1] + 0.7, 0.04, BOLT_RUST, CEILING - 0.075)


func _ladder() -> void:
	var top := LADDER_TOP
	var foot := Vector3(FOOT.x, 0.0, FOOT.y)
	var along := top - foot
	var tilt := atan2(along.z, along.y)
	var length := along.length()
	for side: float in [-1.0, 1.0]:
		var mid := (foot + top) / 2.0 + Vector3(side * LADDER_W / 2.0, 0, 0)
		_ob(mid, Vector3(0.06, length, 0.05), Vector3(tilt, 0, 0), LADDER_WOOD)
	var n := int(length / RUNG_EVERY)
	for k in range(1, n):
		var at := foot + along * (float(k) / n)
		_ob(at, Vector3(LADDER_W - 0.02, 0.035, 0.035), Vector3(tilt, 0, 0), "#6a4e30")
	_collide(FOOT.x - LADDER_W / 2.0 - 0.04, FOOT.y - 0.12, FOOT.x + LADDER_W / 2.0 + 0.04, FOOT.y + 0.06, 1.0)
