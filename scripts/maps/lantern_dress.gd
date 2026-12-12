class_name LanternDress
extends ChapelDress

const HOOK := Vector3(1.39, 2.46, 12.3)
const HEARTH_FACE := 1.25
const SOOT := ["#151311", "#36322c", "#4a453d"]
const BOARD := "#4e4232"
const SCORED := "#16100a"
const SHAFT := "#0a0b0c"
const SHAFT_R := 0.78
const SPOT_HALF := 0.15
const BUCKET := Vector2(0.75, 0.85)
const HATCH_LAND := 1.5
const ROPE_T := 2.6
const STAIR_T := 2.2
const POST_H := 2.15
const POST_OLD := "#4a463c"
const POST_FOOT := "#56524a"
const ARM := 0.28
const ROUND := [
	[Vector2(-50.5, -39.35), Vector3(1, 0, 0)],
	[Vector2(-37.5, -32.0), Vector3(0, 0, 1)],
	[Vector2(-21.8, -27.0), Vector3(0, 0, 1)],
	[Vector2(-28.0, 15.5), Vector3(0, 0, 1)],
	[Vector2(-2.0, 32.6), Vector3(1, 0, 0)],
	[Vector2(-1.2, 20.2), Vector3(0, 0, 1)],
	[Vector2(36.35, 20.42), Vector3(-1, 0, 0)],
]


static func dress(mb_: MapBuilder) -> void:
	var d := LanternDress.new()
	d.mb = mb_
	var spots := {}
	for key: String in mb_.layout.buildings:
		if String(mb_.layout.buildings[key].get("dress", "")) == "inn":
			d.g = key
			d.o = MapLayout._v2(mb_.layout.buildings[key].at)
			spots.hook = d._hook()
	d.o = Vector2.ZERO
	spots.water = [_rect_spot(Vector3(MapBuilder.TROUGH.position.x + MapBuilder.TROUGH.size.x / 2.0, 0.5,
		MapBuilder.TROUGH.position.y + MapBuilder.TROUGH.size.y / 2.0), MapBuilder.TROUGH.size / 2.0)]
	for p: Dictionary in mb_.layout.data.get("dressing", []):
		if not String(p.kind) in ["gibbet", "well", "hatch", "butt"]:
			continue
		var at := Vector2(float(p.at[0]), float(p.at[1]))
		d.g = String(p.area)
		match String(p.kind):
			"gibbet":
				mb_.in_era(Era.BEFORE | Era.AFTER, func() -> void: spots.merge(d._gibbet_board_and_cleat(at + Vector2(MapBuilder.GIBBET_POST, 0))))
			"well":
				spots.well = d._well_shaft(at, float(p.r))
				spots.water.append({ "at": Vector3(at.x + BUCKET.x, 1.15, at.y + BUCKET.y), "r": 0.17 })
			"hatch":
				spots.hatch_above = _hatch_mouth(at)
			"butt":
				spots.water.append({ "at": Vector3(at.x, 0.95, at.y), "r": 0.38 })
	var below: Dictionary = mb_.quest.get("reeve_way", {})
	for id: String in below:
		if id == "water":
			spots.water.append_array(below.water)
		else:
			spots[id] = below[id]
	var attic: Dictionary = mb_.quest.get("attic", {})
	for id: String in attic:
		spots[id] = attic[id]
	spots.climbs = []
	if spots.has("well") and spots.has("rope_below"):
		spots.climbs.append({ "ends": ["well", "rope_below"], "t": ROPE_T, "sound": "lantern_rope_creak" })
	if spots.has("hatch_above") and spots.has("hatch_below"):
		spots.climbs.append({ "ends": ["hatch_below", "hatch_above"], "t": STAIR_T, "sound": "lantern_ladder" })
	if spots.has("ladder") and spots.has("attic_hatch"):
		spots.climbs.append({ "ends": ["ladder", "attic_hatch"], "t": STAIR_T, "sound": "lantern_ladder" })
	spots.lamps = ROUND.map(func(r: Array) -> Vector3: return d._round_lamp(r[0], r[1]))
	spots.rafter_map = RafterMap.plan(mb_, spots.lamps, (spots.hook.at as Vector3) if spots.has("hook") else Vector3.INF)
	spots.sights = []
	mb_.quest.lantern = spots


func _round_lamp(p: Vector2, out: Vector3) -> Vector3:
	g = mb.layout.area_at(p.x, p.y)
	_ob(Vector3(p.x, POST_H / 2.0, p.y), Vector3(0.1, POST_H, 0.1), Vector3(0, 0.12, 0.012), POST_OLD)
	_ob(Vector3(p.x, 0.11, p.y), Vector3(0.22, 0.22, 0.22), Vector3(0, 0.5, 0), POST_FOOT)
	mb.circle(p.x, p.y, 0.12, POST_H, "prop", { "surface": "wood" })
	var hook := Vector3(p.x, POST_H - 0.08, p.y)
	var across := Vector3(absf(out.x), 0, absf(out.z))
	_ob(hook + out * (ARM / 2.0 + 0.03) + Vector3(0, 0.06, 0), Vector3(0.028, 0.03, 0.028) + across * (ARM - 0.02), Vector3.ZERO, LanternLook.BRONZE_DARK)
	var brace := hook + out * (ARM * 0.4) - Vector3(0, 0.08, 0)
	var tilt := Vector3(-out.z, 0, out.x) * 0.62
	_ob(brace, Vector3(0.02, 0.022, 0.02) + across * ARM * 0.62, tilt, LanternLook.BRONZE_DARK)
	return hook + out * ARM


static func _rect_spot(at: Vector3, half: Vector2, land := Vector3.INF) -> Dictionary:
	var s := { "at": at, "rect": [at.x - half.x, at.z - half.y, at.x + half.x, at.z + half.y] }
	if land != Vector3.INF:
		s.land = land
	return s


func _hook() -> Dictionary:
	var face := HEARTH_FACE
	var h := HOOK
	var soot := [[0.22, 0.2, 0.0, 0.33, 2], [0.3, 0.26, 0.0, 0.12, 1], [0.3, 0.42, 0.0, -0.44, 0], [0.2, 0.2, 0.785, -0.2, 0]]
	for k in soot.size():
		var s: Array = soot[k]
		_ob(Vector3(face + 0.004 + k * 0.004, h.y + float(s[3]), h.z), Vector3(0.004, float(s[1]), float(s[0])), Vector3(float(s[2]), 0, 0),
			SOOT[int(s[4])])
	_ob(Vector3(face + 0.025, h.y + 0.04, h.z), Vector3(0.03, 0.12, 0.07), Vector3.ZERO, IRON)
	_ob(Vector3((face + h.x) / 2.0 + 0.01, h.y + 0.02, h.z), Vector3(h.x - face, 0.045, 0.045), Vector3(0, 0, -0.12), IRON)
	_ob(Vector3(h.x, h.y - 0.035, h.z), Vector3(0.04, 0.11, 0.04), Vector3.ZERO, IRON)
	_ob(Vector3(h.x - 0.035, h.y - 0.09, h.z), Vector3(0.09, 0.035, 0.04), Vector3.ZERO, IRON)
	_ob(Vector3(h.x - 0.07, h.y - 0.06, h.z), Vector3(0.035, 0.07, 0.04), Vector3.ZERO, IRON)
	return _rect_spot(W(h.x, h.y, h.z), Vector2(h.x - face + SPOT_HALF, 0.25), W(h.x + 0.6, 0, h.z))


func _gibbet_board_and_cleat(post: Vector2) -> Dictionary:
	var half := 0.13
	var south := post.y + half
	var b := Vector3(post.x - 0.06, 1.58, south + 0.018)
	_ob(b, Vector3(0.5, 0.34, 0.03), Vector3(0, 0, 0.04), BOARD)
	for n: Array in [[-0.2, 0.12], [0.2, 0.11], [-0.19, -0.13], [0.21, -0.12]]:
		_ob(b + Vector3(float(n[0]), float(n[1]), 0.017), Vector3(0.022, 0.022, 0.006), Vector3.ZERO, IRON)
	for s: Array in [[0.0, 0.09, 0.3, 0.03], [-0.02, 0.03, 0.36, -0.02], [0.01, -0.03, 0.22, 0.05], [-0.03, -0.09, 0.3, 0.0]]:
		_ob(b + Vector3(float(s[0]), float(s[1]), 0.018), Vector3(float(s[2]), 0.024, 0.004), Vector3(0, 0, 0.04 + float(s[3])), SCORED)
	var east := post.x + half
	var c := Vector3(east + 0.045, 1.15, post.y - 0.06)
	_ob(c, Vector3(0.035, 0.04, 0.26), Vector3.ZERO, WOOD_DARK)
	for e: float in [-0.07, 0.07]:
		_ob(Vector3(east + 0.016, 1.15, c.z + e), Vector3(0.03, 0.035, 0.035), Vector3.ZERO, WOOD_DARK)
	return {
		"board": _rect_spot(b, Vector2(0.25, 0.04)),
		"cleat": _rect_spot(c, Vector2(0.04, 0.14)),
	}


func _well_shaft(at: Vector2, r: float) -> Dictionary:
	mb.round_piece("shaft", g, at.x, at.y, SHAFT_R, 0.012, SHAFT)
	mb.pieces[-1].y0 = 1.0
	var land := Vector3(at.x, 0, at.y + r + 0.45)
	return { "at": Vector3(at.x, 1.0, at.y), "r": r, "land": land,
		"way": [Vector3(at.x - 0.3, -1.8, at.y + 0.2), Vector3(at.x, 1.0, at.y + SHAFT_R - 0.1), land] }


static func _hatch_mouth(at: Vector2) -> Dictionary:
	var land := Vector3(at.x - HATCH_LAND, 0, at.y)
	return { "at": Vector3(at.x, 0, at.y), "rect": [at.x - 0.65, at.y - 0.8, at.x + 0.65, at.y + 0.8], "land": land,
		"way": [Vector3(at.x, -1.7, at.y), Vector3(at.x, 0.0, at.y), land] }
