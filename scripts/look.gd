extends Node3D
## Look test: Hallowmere village-to-church slice, exported from the web game, rendered to match it.
## WASD move (screen-relative), Shift sprint, C toggles today's camera / isometric, wheel zooms iso.
## `godot --path . res://look.tscn -- --shots <dir>` saves the six comparison views (both cameras) and quits.

const VIEWS := {
	"square": Vector2(4, 18), "oak": Vector2(10, 15), "door": Vector2(-15, -38),
	"nave": Vector2(4, -37), "graveyard": Vector2(24, -24), "shore": Vector2(-17, -42),
}
const ISO_YAW := deg_to_rad(45.0)
const ISO_PITCH := deg_to_rad(30.0)
const ISO_DIST := 60.0

var slice: Slice
var hunter: HunterRig
var player := Player.new()
var cam: Camera3D
var cam_target := Vector3.ZERO
var cam_offset := Vector3(0, 27, 18)
var look_y := 0.6
var iso := false
var iso_size := 18.6
var fade_mode := 0             # 0 off (default), 1 clean circle, 2 web dither
const FADE_NAMES := ["NO CUT-OUT", "CLEAN CUT-OUT", "DITHER CUT-OUT (WEB)"]
var t := 0.0
var hud: Label


func _ready() -> void:
	slice = Slice.new()
	add_child(slice)
	var model := Slice.load_glb(Slice.DIR + "hunter.glb")
	slice.dress(model)
	hunter = HunterRig.new()
	add_child(hunter)
	hunter.setup(model, slice.meta.rig, float(slice.meta.hunterLeg), slice.meta.bow)
	cam = Camera3D.new()
	cam.fov = slice.meta.globals.camera.fov
	cam.near = slice.meta.globals.camera.near
	cam.far = slice.meta.globals.camera.far
	add_child(cam)
	cam.make_current()
	hud = Label.new()
	hud.position = Vector2(12, 8)
	hud.add_theme_color_override("font_color", Color(0.95, 0.92, 0.85, 0.8))
	var layer := CanvasLayer.new()
	layer.add_child(hud)
	add_child(layer)
	var args := OS.get_cmdline_user_args()
	var i := args.find("--shots")
	if i >= 0:
		hud.visible = false
		_shots(args[i + 1] if i + 1 < args.size() else "res://compare/godot")
	else:
		_place(VIEWS.square)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_C:
		iso = not iso
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_V:
		fade_mode = (fade_mode + 1) % 3
		RenderingServer.global_shader_parameter_set("bh_fade_mode", fade_mode)
	if e is InputEventMouseButton and e.pressed and iso:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			iso_size = maxf(8.0, iso_size * 0.92)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			iso_size = minf(40.0, iso_size / 0.92)


func _process(dt: float) -> void:
	t += dt
	var input := Vector2(
		float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)),
		float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W)))
	var move := Vector3.ZERO
	if input.length() > 0.0:
		input = input.normalized()
		var right := cam.global_transform.basis.x
		var fwd := -cam.global_transform.basis.z
		right.y = 0.0
		fwd.y = 0.0
		move = (right.normalized() * input.x - fwd.normalized() * input.y).normalized()
	if OS.get_cmdline_user_args().has("--fps"):
		# perf probe: walk a lap of the slice in each camera, report each second, quit
		var lap := [Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 0, 1)]
		if int(t) != int(t - dt):
			print("fps ", Engine.get_frames_per_second(), " iso " if iso else " web ", player.pos)
			if int(t) == 8:
				iso = true
			if int(t) == 16:
				get_tree().quit()
		move = lap[int(t / 2.0) % 4]
	var aim := player.pos + Vector3(sin(player.facing), 0, cos(player.facing)) * 4.0
	if move != Vector3.ZERO:
		aim = player.pos + move * 4.0
	player.update(dt, { "move": Vector2(move.x, move.z), "aim_point": aim,
		"sprint": Input.is_key_pressed(KEY_SHIFT) or OS.get_cmdline_user_args().has("--fps") }, slice.grid)
	hunter.pose(dt, player)
	cam_target = cam_target.lerp(Vector3(player.pos.x, 0, player.pos.z), 1.0 - exp(-dt * 6.0))
	_update_camera()
	slice.update(dt, player.pos)
	hud.text = "%s camera · C to switch%s\n%s · V to switch\n%d fps" % ["ISO" if iso else "TODAY'S", " · wheel zooms" if iso else "", FADE_NAMES[fade_mode], Engine.get_frames_per_second()]


func _update_camera() -> void:
	if iso:
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = iso_size
		var dir := Vector3(cos(ISO_PITCH) * sin(ISO_YAW), sin(ISO_PITCH), cos(ISO_PITCH) * cos(ISO_YAW))
		cam.position = cam_target + dir * ISO_DIST
	else:
		cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		cam.position = cam_target + cam_offset
	cam.look_at(Vector3(cam_target.x, look_y, cam_target.z), Vector3.UP)
	var focus := Vector3(player.pos.x, 1.1, player.pos.z)
	var aim := Vector3(player.pos.x, 1.15, player.pos.z)
	slice.set_view_globals(cam, focus, aim, cam_target)


func _place(v: Vector2) -> void:
	player.pos = Vector3(v.x, 0, v.y)
	player.vel = Vector3.ZERO
	player.facing = 0.0
	player.aim_point = player.pos + Vector3(0, 0, 4)
	hunter.pose(1.0 / 60.0, player)
	cam_target = player.pos


func _shots(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	set_process(false)
	for mode in [false, true]:
		iso = mode
		for name in VIEWS:
			_place(VIEWS[name])
			for _f in 20:
				_update_camera()
				slice.update(0.1, player.pos)
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.save_png("%s/%s%s.png" % [out, name, "_iso" if mode else ""])
			print("shot ", name, " iso" if mode else "")
	get_tree().quit()
