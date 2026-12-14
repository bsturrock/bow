extends SceneTree

const DT := 1.0 / 60.0
const CELL := Vector2i(300, 360)
const CENTER := Vector3(4, 0, 56)
const LOW := 0.12
const UNDER_THE_TREES := 5.0
const CLOSE := 2.7
const TURNS := 8
const FRAMES := 10
const FACING := { "right": IsoCamera.YAW + PI / 2.0, "left": IsoCamera.YAW - PI / 2.0, "down": IsoCamera.YAW, "away": IsoCamera.YAW + PI }
const FILMS := {
	"walk": { "facing": "right", "speed": 3.2, "from": 1.0, "every": 5 },
	"walk_away": { "facing": "away", "speed": 3.2, "from": 0.6, "every": 5 },
	"sprint": { "facing": "right", "speed": 5.6, "from": 0.0, "every": 5 },
	"sprint_down": { "facing": "down", "speed": 5.6, "from": 2.0, "every": 4 },
	"sprint_away": { "facing": "away", "speed": 5.6, "from": 2.0, "every": 4 },
	"stop": { "facing": "left", "speed": 5.6, "from": 1.0, "every": 5, "stop": 1.1 },
	"turn": { "facing": "right", "speed": 3.2, "from": 1.0, "every": 5, "turn": 1.1 },
	"aim": { "facing": "right", "speed": 0.0, "from": 0.3, "every": 8, "aim": true },
	"melee": { "facing": "away", "speed": 0.0, "from": 0.3, "every": 4, "melee": true },
	"laden": { "facing": "away", "speed": 3.2, "from": 0.0, "every": 5, "laden": true },
	"kindle": { "facing": "down", "speed": 0.0, "from": 0.0, "every": 8, "kindles": true },
	"kindle_walk": { "facing": "right", "speed": 3.2, "from": 1.0, "every": 8, "kindles": true },
	"death": { "facing": "left", "speed": 3.2, "from": 0.9, "every": 7, "dies": 1.0 },
}

var slice: Slice
var weather := Weather.new()
var daylight := Daylight.new()
var lens := Lens.new()
var cam := IsoCamera.new()
var out := ""


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[args.find("--out") + 1]
	var only := Array(args).filter(func(a: String) -> bool: return FILMS.has(a) or a == "turnaround")
	root.size = CELL
	slice = Slice.new()
	slice.use_map(MapBuilder.build(MapLayout.load_file("res://assets/maps/hallowmere.json")))
	root.add_child(slice)
	root.add_child(daylight)
	daylight.set_time(0.0 if args.has("night") else 1.0)
	root.add_child(weather)
	weather.setup(slice)
	weather.daylight = daylight
	lens.setup(slice.env, cam, daylight, Lens.ORDER[0])
	root.add_child(lens)
	root.add_child(cam)
	cam.make_current()
	if only.is_empty() or only.has("turnaround"):
		await _turnaround()
	for film: String in FILMS:
		if only.is_empty() or only.has(film):
			await _film(film, FILMS[film])
	quit()


func _hunter() -> HunterRig:
	var model := Slice.load_glb(Slice.DIR + "hunter.glb")
	slice.dress(model)
	var rig := HunterRig.new()
	root.add_child(rig)
	rig.setup(model, slice.meta.rig, float(slice.meta.hunterLeg), slice.meta.bow)
	rig.clips = ZombieClips.load_file("res://assets/anims/hunter_clips.json")
	return rig


func _shoot(at: Vector3, size: float, pitch := IsoCamera.PITCH) -> Image:
	var mid := at + Vector3(0, 0.95, 0)
	var dir := Vector3(cos(pitch) * sin(IsoCamera.YAW), sin(pitch), cos(pitch) * cos(IsoCamera.YAW))
	cam.size = size
	cam.look_at_from_position(mid + dir * (UNDER_THE_TREES if pitch == LOW else IsoCamera.DIST), mid, Vector3.UP)
	weather.update(DT, at, at)
	slice.set_view_globals(cam, at + Vector3(0, 1.1, 0), at, at)
	for k in 2:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.resize(CELL.x, CELL.y, Image.INTERPOLATE_LANCZOS)
	img.convert(Image.FORMAT_RGB8)
	return img


func _sheet(name: String, shots: Array, columns: int) -> void:
	var sheet := Image.create(CELL.x * columns, CELL.y * ceili(float(shots.size()) / columns), false, Image.FORMAT_RGB8)
	for k in shots.size():
		sheet.blit_rect(shots[k], Rect2i(Vector2i.ZERO, CELL), Vector2i(k % columns, k / columns) * CELL)
	sheet.save_png(out.path_join(name + ".png"))
	print("sheet ", out.path_join(name + ".png"))


func _turnaround() -> void:
	var rig := _hunter()
	var pl := Player.new()
	pl.pos = CENTER
	slice.update(0.016, CENTER)
	var shots: Array = []
	for pitch: float in [LOW, IsoCamera.PITCH]:
		for k in TURNS:
			pl.facing = IsoCamera.YAW + TAU * k / TURNS
			for f in 90:
				rig.pose(DT, pl)
			shots.append(await _shoot(CENTER, CLOSE, pitch))
	_sheet("turnaround", shots, TURNS)
	rig.free()


func _film(name: String, film: Dictionary) -> void:
	var rig := _hunter()
	var pl := Player.new()
	pl.pos = CENTER
	pl.facing = float(FACING[film.facing])
	if film.has("melee"):
		pl.select(Player.MELEE_SLOT)
	if film.has("laden"):
		rig.set_rope(true)
		rig.set_lantern(true)
		rig.carry("alms_chest", true, LanternLook.alms_chest, LanternLook.BACK_AT, LanternLook.BACK_ROT)
	var still := pl.facing
	for f in 60:
		rig.pose(DT, pl)
	var shots: Array = []
	var f := 0
	while shots.size() < FRAMES:
		var t := f * DT
		if film.has("turn") and t > float(film.turn):
			still = float(FACING[film.facing]) + PI
		var go := float(film.speed) > 0.0 and t < float(film.get("stop", INF))
		var ahead := Vector2(sin(still), cos(still))
		if film.has("dies") and t > float(film.dies):
			pl.alive = false
		pl.update(DT, { "move": ahead if go else Vector2.ZERO, "sprint": float(film.speed) > 4.0, "aim_down": film.has("aim"),
			"fire_down": film.has("melee") or (film.has("aim") and f % 70 == 50), "aim_point": pl.pos + Vector3(ahead.x, 0, ahead.y) * 6.0 }, null)
		if film.has("kindles") and t >= float(film.from):
			pl.kindle_t = t - float(film.from) if t - float(film.from) < HunterRig.kindle_lasts() else -1.0
		rig.pose(DT, pl)
		if t >= float(film.from) and f % int(film.every) == 0:
			slice.update(0.016, pl.pos)
			shots.append(await _shoot(pl.pos, 3.0))
		f += 1
	_sheet(name, shots, FRAMES / 2)
	rig.free()
