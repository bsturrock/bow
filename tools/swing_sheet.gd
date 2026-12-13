extends SceneTree

const DT := 1.0 / 60.0
const WEAPONS := ["knife", "machete", "penitent"]
const FACINGS := { "right": IsoCamera.YAW + PI / 2.0, "down": IsoCamera.YAW, "away": IsoCamera.YAW + PI }
const CHEST := Vector3(0, 1.45, 0)
const STANCE_FRAMES := 72
const CELL := 200
const SCALE := 70.0
const MARGIN := 12
const COLUMNS := 12
const BONES := [
	["torso", "head", 9, "c9b89a"], ["head", "headTop", 12, "e0cfae"],
	["armUR", "armLR", 6, "d08a5a"], ["armLR", "handR", 5, "e0a070"],
	["armUL", "armLL", 6, "7a8fb0"], ["armLL", "handL", 5, "93a8c8"],
	["legUR", "legLR", 6, "8a6a4a"], ["legLR", "footR", 5, "9a7a5a"],
	["legUL", "legLL", 6, "5a6a80"], ["legLL", "footL", 5, "6a7a90"],
	["armUR", "armUL", 5, "b8a888"], ["legUR", "legUL", 5, "8a7a68"],
]
const BLADE := Color("f4f8ff")
const FLAIL := Color("7fe8ff")
const HIT := Color("ff3030")
const EDGE := Color("4a5a3a")
const TRAIL_FRAMES := roundi(BladeTrail.LIFE / DT)
const BACK := Color("141414")

var right := Vector3(cos(IsoCamera.YAW), 0.0, -sin(IsoCamera.YAW))
var up := right.cross(-IsoCamera.view_dir()).normalized()
var shin := 0.46
var _scale := SCALE
var _mid := Vector2.ZERO
var _clip := Rect2i()


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var out := "res://.verify/swing_sheet"
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--out" and i + 1 < args.size():
			out = args[i + 1]
	out = ProjectSettings.globalize_path(out)
	DirAccess.make_dir_recursive_absolute(out)
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/slice/meta.json"))
	var rig := HunterRig.new()
	root.add_child(rig)
	rig.setup(Slice.load_glb(Slice.DIR + "hunter.glb"), meta.rig, float(meta.hunterLeg), meta.bow)
	rig.clips = ZombieClips.load_file("res://assets/anims/hunter_clips.json")
	rig.use_clips = not args.has("--procedural")
	shin = float(meta.hunterLeg) - 0.42
	var doc := { "dt": DT, "runs": [] }
	for id: String in WEAPONS:
		for f: String in FACINGS:
			var run := _record(rig, id, f, float(FACINGS[f]))
			doc.runs.append(run)
			var png := out.path_join("%s_%s.png" % [id, f])
			_render(run).save_png(png)
			print("sheet ", png)
			if f == "right":
				_print_metrics(run)
	var stances: Array = []
	for id: String in WEAPONS:
		for held: bool in [false, true]:
			stances.append(_walk(rig, id, held))
			print("metric %s %-10s %s" % [id, "guard" if held else "carry", _grip_line(stances[-1].frames)])
	var sp := out.path_join("stances.png")
	_render_stances(stances).save_png(sp)
	print("sheet ", sp)
	var file := FileAccess.open(out.path_join("poses.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(doc))
	file.close()
	quit(0)


func _record(rig: HunterRig, id: String, facing_name: String, facing: float) -> Dictionary:
	var pl := Player.new()
	pl.wield(Melee.create(id))
	pl.select(Player.MELEE_SLOT)
	pl.switch_t = 0.0
	pl.facing = facing
	pl.aim_point = Vector3(sin(facing), 0, cos(facing)) * 4.0
	var swings := 3
	var frames: Array = []
	var started := 0
	var idle := 0
	var settle := 20
	var was := false
	while frames.size() < 900:
		var fire := settle <= 0 and pl.swing_t < 0.0 and started < swings
		var shot := pl.update(DT, { "fire_pressed": fire, "fire_down": fire, "aim_point": pl.aim_point }, null)
		pl.step = Vector2.ZERO
		pl.pos = Vector3.ZERO
		rig.pose(DT, pl)
		rig.penitent_frame(DT)
		settle -= 1
		if pl.swing_t >= 0.0 and not was:
			started += 1
		was = pl.swing_t >= 0.0
		if started >= swings and pl.swing_t < 0.0:
			idle += 1
			if idle > 12:
				break
		if started > 0:
			frames.append(_frame(rig, pl, not shot.is_empty(), started))
	return { "weapon": id, "facing": facing_name, "yaw": facing, "frames": frames }


func _walk(rig: HunterRig, id: String, held: bool) -> Dictionary:
	var pl := Player.new()
	pl.wield(Melee.create(id))
	pl.select(Player.MELEE_SLOT)
	pl.switch_t = 0.0
	var screen_right := Vector2(right.x, right.z)
	var screen_down := Vector2(sin(IsoCamera.YAW), cos(IsoCamera.YAW))
	var mv := screen_down if held else screen_right
	pl.facing = atan2(mv.x, mv.y)
	var frames: Array = []
	for i in 60 + STANCE_FRAMES:
		pl.aim_point = pl.pos + Vector3(screen_right.x, 0, screen_right.y) * 4.0 if held else pl.pos + Vector3(mv.x, 0, mv.y) * 4.0
		pl.update(DT, { "move": mv, "aim_down": held, "aim_point": pl.aim_point }, null)
		if held:
			pl.aim_hold = 1.0
		var walked := pl.pos
		pl.pos = Vector3.ZERO
		rig.pose(DT, pl)
		rig.penitent_frame(DT)
		pl.pos = walked
		if i >= 60:
			frames.append(_frame(rig, pl, false, 1))
	return { "weapon": id, "held": held, "frames": frames }


func _render_stances(runs: Array) -> Image:
	var img := Image.create(CELL * COLUMNS, CELL * runs.size(), false, Image.FORMAT_RGB8)
	img.fill(BACK)
	var all: Array = []
	for run: Dictionary in runs:
		all.append_array(run.frames)
	_fit(all)
	for r in runs.size():
		var frames: Array = runs[r].frames
		for c in COLUMNS:
			var i := roundi(c * (frames.size() - 1) / float(COLUMNS - 1))
			var o := _cell(c, r)
			if runs[r].held:
				_box(img, Rect2i(c * CELL + 1, r * CELL + 1, CELL - 2, CELL - 2), Color("3a5a8a"))
			_draw(img, frames[i], o, [], [])
	return img


func _print_metrics(run: Dictionary) -> void:
	var frames: Array = run.frames
	for row: Array in _swings(frames):
		var tips: Array = []
		var travel := 0.0
		var hit := {}
		var hit_at := 0
		var peak := 0.0
		var peak_at := 0
		for i: int in row:
			var f: Dictionary = frames[i]
			tips.append(_tip(f))
			if tips.size() > 1:
				var step := (tips[-1] as Vector3).distance_to(tips[-2])
				travel += step
				if step > peak:
					peak = step
					peak_at = tips.size() - 1
			if f.hit:
				hit = f
				hit_at = tips.size() - 1
		var sweep := 0.0
		for a: Vector3 in tips:
			for b: Vector3 in tips:
				sweep = maxf(sweep, (a - CHEST).angle_to(b - CHEST))
		var fwd := NAN
		var high := NAN
		if not hit.is_empty():
			var t := _tip(hit)
			fwd = t.dot(Vector3(sin(hit.facing), 0, cos(hit.facing)))
			high = t.y
		var picked: Array = []
		for i: int in row:
			picked.append(frames[i])
		print("metric %s %-10s sweep %5.0f deg  travel %4.2f m  hit forward %5.2f m  height %4.2f m  fastest %4.1f m/s at hit %+d frames  %s" % [
			run.weapon, String(frames[row[0]].move), rad_to_deg(sweep), travel, fwd, high, peak / DT, peak_at - hit_at, _grip_line(picked)])


func _grip_line(frames: Array) -> String:
	var lo := INF
	var hi := -INF
	var thumb := 0
	var in_fist := 0
	for f: Dictionary in frames:
		if (f.grip as Dictionary).is_empty():
			continue
		lo = minf(lo, f.grip.deg)
		hi = maxf(hi, f.grip.deg)
		thumb += 1 if f.grip.thumb else 0
		in_fist += 1 if f.grip.in_fist else 0
	return "grip %3.0f..%3.0f deg from the forearm  thumb side %d/%d  handle in fist %d/%d" % [lo, hi, thumb, frames.size(), in_fist, frames.size()]


func _grip(rig: HunterRig, id: String, w: Node3D) -> Dictionary:
	if w == null or not w.visible:
		return {}
	var hand: Node3D = w.get_parent()
	var fist_box: MeshInstance3D
	for c: Node in hand.get_children():
		if c is MeshInstance3D:
			fist_box = c
	var axis := _long_axis(w)
	var along: Vector3 = axis[1] - axis[0]
	var fist: Vector3 = fist_box.global_position
	var forearm := fist - (rig.P.armLR as Node3D).global_position
	var handle := fist_box.global_transform.affine_inverse() * (w.global_transform * Vector3(0, float(HunterRig.HANDLES[id].at), 0))
	return { "deg": rad_to_deg(along.angle_to(forearm)), "thumb": along.dot(hand.global_basis.z) > 0.0,
		"in_fist": fist_box.get_aabb().grow(0.001).has_point(handle) }


func _frame(rig: HunterRig, pl: Player, hit: bool, swing_n: int) -> Dictionary:
	var j := {}
	for part: String in rig.P:
		j[part] = (rig.P[part] as Node3D).global_position
	j.handR = (rig.P.armLR as Node3D).global_transform * Vector3(0, -HunterRig.HAND_AT, 0)
	j.handL = (rig.P.armLL as Node3D).global_transform * Vector3(0, -HunterRig.HAND_AT, 0)
	j.footR = (rig.P.legLR as Node3D).global_transform * Vector3(0, -shin, 0)
	j.footL = (rig.P.legLL as Node3D).global_transform * Vector3(0, -shin, 0)
	j.headTop = (rig.P.head as Node3D).global_transform * Vector3(0, 0.28, 0)
	var id := String(pl.melee.id)
	var w: Node3D = { "knife": rig.knife, "machete": rig.machete, "penitent": rig.penitent }.get(id)
	var head := rig.penitent_head()
	return { "s": pl.swing_t, "hit": hit, "n": swing_n, "facing": pl.facing, "j": j, "move": rig.swing_move.get("name", ""), "edge": rig.cutting_edge(),
		"blade": _long_axis(w) if w and w.visible else [], "flail": head, "grip": _grip(rig, id, w) }


func _long_axis(w: Node3D) -> Array:
	var box := AABB()
	var first := true
	for mi: MeshInstance3D in w.find_children("*", "MeshInstance3D", true, false):
		if mi.top_level:
			continue
		var b := (w.global_transform.affine_inverse() * mi.global_transform) * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	if first:
		return []
	var ax := box.get_longest_axis_index()
	var lo := box.get_center()
	var hi := lo
	lo[ax] = box.position[ax]
	hi[ax] = box.end[ax]
	if absf(lo[ax]) > absf(hi[ax]):
		var t := lo
		lo = hi
		hi = t
	return [w.global_transform * lo, w.global_transform * hi]


func _tip(f: Dictionary) -> Vector3:
	if f.flail != Vector3.INF:
		return f.flail
	return (f.blade as Array)[1] if not (f.blade as Array).is_empty() else f.j.handR


func _swings(frames: Array) -> Array:
	var out: Array = []
	for i in frames.size():
		var f: Dictionary = frames[i]
		if f.s < 0.0:
			continue
		if out.is_empty() or int(frames[(out[-1] as Array)[-1]].n) != int(f.n):
			out.append([])
		(out[-1] as Array).append(i)
	return out


func _render(run: Dictionary) -> Image:
	var frames: Array = run.frames
	var rows := _swings(frames)
	var img := Image.create(CELL * COLUMNS, CELL * rows.size(), false, Image.FORMAT_RGB8)
	img.fill(BACK)
	_fit(frames)
	for r in rows.size():
		var idx: Array = rows[r]
		var picks: Array = []
		for k in COLUMNS:
			picks.append(idx[roundi(k * (idx.size() - 1) / float(COLUMNS - 1))])
		var hit := -1
		for i: int in idx:
			if frames[i].hit:
				hit = i
		if hit >= 0 and not picks.has(hit):
			var near := 0
			for k in COLUMNS:
				if absi(picks[k] - hit) < absi(picks[near] - hit):
					near = k
			picks[near] = hit
		for c in COLUMNS:
			var i: int = picks[c]
			var o := _cell(c, r)
			if i == hit:
				_box(img, Rect2i(c * CELL + 1, r * CELL + 1, CELL - 2, CELL - 2), HIT)
			var trail: Array = []
			var edges: Array = []
			for k: int in idx:
				if k <= i:
					trail.append(_tip(frames[k]))
				if k <= i and i - k < TRAIL_FRAMES and not (frames[k].edge as Array).is_empty():
					edges.append(frames[k].edge)
			_draw(img, frames[i], o, trail.slice(maxi(0, trail.size() - 14)), edges)
	return img


func _draw(img: Image, f: Dictionary, o: Vector2, trail: Array, edges: Array) -> void:
	var g := _px(Vector3.ZERO, o)
	for e: Array in edges:
		_line(img, _px(e[0], o), _px(e[1], o), 3, EDGE)
	var face := Vector3(sin(f.facing), 0, cos(f.facing)) * 0.6
	_line(img, g, _px(face, o), 2, Color("555555"))
	for i in range(1, trail.size()):
		var k := float(i) / trail.size()
		_line(img, _px(trail[i - 1], o), _px(trail[i], o), 2, Color(0.3 + 0.3 * k, 0.3 + 0.3 * k, 0.6 + 0.4 * k))
	var items: Array = []
	for b: Array in BONES:
		var pa: Vector3 = f.j[b[0]]
		var pb: Vector3 = f.j[b[1]]
		items.append([((pa + pb) * 0.5).dot(IsoCamera.view_dir()), pa, pb, int(b[2]), Color(String(b[3]))])
	if not (f.blade as Array).is_empty():
		items.append([(f.blade[1] as Vector3).dot(IsoCamera.view_dir()) + 0.05, f.blade[0], f.blade[1], 4, BLADE])
	if f.flail != Vector3.INF:
		var hand: Vector3 = f.blade[1] if not (f.blade as Array).is_empty() else f.j.handR
		items.append([(f.flail as Vector3).dot(IsoCamera.view_dir()), hand, f.flail, 2, Color("8a8878")])
		items.append([(f.flail as Vector3).dot(IsoCamera.view_dir()), f.flail, f.flail, 16, FLAIL])
	items.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for it: Array in items:
		_line(img, _px(it[1], o), _px(it[2], o), it[3], it[4])


func _fit(frames: Array) -> void:
	var box := Rect2(_screen(Vector3.ZERO), Vector2.ZERO)
	for f: Dictionary in frames:
		var pts: Array = (f.j as Dictionary).values() + (f.blade as Array)
		if f.flail != Vector3.INF:
			pts.append(f.flail)
		for p: Vector3 in pts:
			box = box.expand(_screen(p))
	_scale = minf(SCALE, (CELL - 2 * MARGIN) / maxf(box.size.x, box.size.y))
	_mid = box.get_center()


func _cell(c: int, r: int) -> Vector2:
	_clip = Rect2i(c * CELL, r * CELL, CELL, CELL)
	return Vector2(c * CELL + CELL / 2.0, r * CELL + CELL / 2.0) - _mid * _scale


func _screen(p: Vector3) -> Vector2:
	return Vector2(p.dot(right), -p.dot(up))


func _px(p: Vector3, o: Vector2) -> Vector2:
	return o + _screen(p) * _scale


func _line(img: Image, a: Vector2, b: Vector2, w: int, c: Color) -> void:
	var n := maxi(1, ceili(a.distance_to(b)))
	var r := maxi(1, w / 2)
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		var rect := Rect2i(roundi(p.x) - r, roundi(p.y) - r, r * 2, r * 2).intersection(_clip)
		if rect.has_area():
			img.fill_rect(rect, c)


func _box(img: Image, r: Rect2i, c: Color) -> void:
	for e: Rect2i in [Rect2i(r.position, Vector2i(r.size.x, 3)), Rect2i(r.position + Vector2i(0, r.size.y - 3), Vector2i(r.size.x, 3)),
			Rect2i(r.position, Vector2i(3, r.size.y)), Rect2i(r.position + Vector2i(r.size.x - 3, 0), Vector2i(3, r.size.y))]:
		img.fill_rect(e, c)
