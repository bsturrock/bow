extends Node3D
## The game: the hunter with his bow in the Hallowmere slice, isometric camera.
## WASD move (screen-relative), Shift sprint, LMB shoot (hold repeats), RMB aim.
## `-- --shots <dir>` runs a scripted shooting demo, saves screenshots and quits.

const START := Vector3(4, 0, 18)
const AIM_HEIGHT := 1.15

var slice: Slice
var player: Player
var rig: HunterRig
var arrows: Arrows
var cam: IsoCamera
var hud: Hud
var aim_point := Vector3.ZERO
var fire_pressed := false
var script_input := {}          # scripted demo overrides (shots mode)
var scripted := false
var script_target := Vector3.ZERO  # scripted demo: the world point the cursor sits on


func _ready() -> void:
	slice = Slice.new()
	add_child(slice)
	var model := Slice.load_glb(Slice.DIR + "hunter.glb")
	slice.dress(model)
	rig = HunterRig.new()
	add_child(rig)
	rig.setup(model, slice.meta.rig, float(slice.meta.hunterLeg), slice.meta.bow)
	arrows = Arrows.new()
	var nk := rig.nocked as MeshInstance3D
	if nk:
		arrows.use_model(nk.mesh, nk.material_override)
	arrows.floor_surface = slice.floor_surface
	arrows.bounds = slice.grid.bounds
	add_child(arrows)
	player = Player.new()
	player.pos = START
	cam = IsoCamera.new()
	add_child(cam)
	cam.make_current()
	cam.snap(START)
	aim_point = START + Vector3(0, AIM_HEIGHT, -4)
	hud = Hud.new()
	add_child(hud)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	var args := OS.get_cmdline_user_args()
	var i := args.find("--shots")
	if i >= 0:
		_demo(args[i + 1] if i + 1 < args.size() else "res://compare/game")


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		fire_pressed = true


func _input_state() -> Dictionary:
	if scripted:
		var d := script_input.duplicate()
		d.aim_point = aim_point
		d.fire_pressed = fire_pressed or bool(d.get("fire_pressed", false))
		script_input.erase("fire_pressed")
		return d
	var k := Vector2(
		float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)),
		float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W)))
	var move := Vector2.ZERO
	if k.length() > 0.0:
		k = k.normalized()
		# screen-relative: right and "up the screen", flattened onto the ground
		var right := cam.global_transform.basis.x
		var fwd := -cam.global_transform.basis.z
		right.y = 0.0
		fwd.y = 0.0
		var m := right.normalized() * k.x - fwd.normalized() * k.y
		move = Vector2(m.x, m.z).normalized()
	return {
		"move": move,
		"sprint": Input.is_key_pressed(KEY_SHIFT),
		"fire_down": Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT),
		"fire_pressed": fire_pressed,
		"aim_down": Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT),
		"aim_point": aim_point,
	}


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	var mouse := _over(script_target) if scripted else get_viewport().get_mouse_position()
	aim_point = cam.cursor_on_plane(mouse, AIM_HEIGHT)
	var input := _input_state()
	fire_pressed = false
	var shot := player.update(dt, input, slice.grid)
	if not shot.is_empty():
		var origin := rig.bow_tip()
		var dir := Player.aim_dir(origin, aim_point, player.facing, shot.speed, shot.range, shot.spread)
		arrows.fire(origin, dir, shot)
		rig.release()
	rig.pose(dt, player)
	arrows.update(dt, slice.grid)
	arrows.update_pickup(dt, player)
	cam.follow(dt, player.pos, aim_point, player.aim_ease)
	slice.update(dt, player.pos)
	slice.set_view_globals(cam, player.pos + Vector3(0, 1.1, 0), aim_point, cam.target)
	hud.update(dt, player, cam, aim_point, mouse)


# ------------------------------------------------------------------ scripted demo
func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(out: String, name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("shot ", name)


func _secs(t: float) -> void:
	var end := Time.get_ticks_msec() + int(t * 1000.0)
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame


func _ready_to_fire() -> void:
	while player.cool > 0.0:
		await get_tree().process_frame


## One click (keeping `held` inputs down), waiting until the arrow is away.
func _release(held: Dictionary) -> void:
	await _ready_to_fire()
	var before := player.ammo
	script_input = held.duplicate()
	script_input.fire_pressed = true
	while player.ammo == before:
		await get_tree().process_frame
	script_input = held.duplicate()


## Mouse position over a world point (aim plane height).
func _over(w: Vector3) -> Vector2:
	return cam.unproject_position(Vector3(w.x, AIM_HEIGHT, w.z))


func _demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	scripted = true
	# west of the square: a house's east wall (faces the camera), 5 m in front of the hunter
	player.pos = Vector3(-3.5, 0, 18)
	cam.snap(player.pos)
	var wall := Vector3(-8.9, 0, 18)
	script_target = wall
	await _secs(0.5)
	# hip shot at the wall, caught in flight
	await _release({})
	await _frames(3)
	await _shot(out, "1_hip_in_flight")
	# aimed: hold RMB until locked, crosshair closed
	await _ready_to_fire()
	script_input = { "aim_down": true }
	script_target = wall + Vector3(0, 0, 1.5)
	await _secs(1.2)
	await _shot(out, "2_aimed")
	await _release({ "aim_down": true })
	# more into the wall, and one past hip range (11 m): it runs out of steam and dives short
	var far := Vector3(-3.5, 0, 4)
	for target in [wall + Vector3(0, 0, -1.4), far, wall + Vector3(0, 0, 1.0)]:
		script_target = target
		await _ready_to_fire()
		await _secs(0.2)
		await _release({})
	script_input = {}
	await _frames(40)
	await _shot(out, "3_stuck")
	print("ammo after volley ", player.ammo, " stuck ", arrows.stuck.size())
	# walk over them all to pick them back up
	for r in arrows.stuck:
		print("  stuck at ", (r.node as Node3D).position)
	var spots: Array = []
	for r in arrows.stuck:
		spots.append((r.at as Vector3) + Vector3(0.7, 0, 0.3))
	for target in spots:
		for f in 400:
			var d := Vector2(target.x - player.pos.x, target.z - player.pos.z)
			if d.length() < 0.3:
				break
			script_input = { "move": d.normalized() }
			script_target = target + Vector3(-2, 0, 0)
			await get_tree().process_frame
	script_input = {}
	await _frames(30)
	await _shot(out, "4_picked_up")
	for r in arrows.stuck:
		print("  left at ", (r.node as Node3D).position)
	print("ammo after pickup ", player.ammo, " stuck ", arrows.stuck.size())
	get_tree().quit()
