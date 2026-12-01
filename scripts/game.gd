extends Node3D
## The game: the hunter with his bow and machete in the Hallowmere slice, isometric camera, zombies.
## WASD move (screen-relative), Shift sprint, LMB shoot / swing (hold repeats), RMB aim,
## 1 / 2 / Q / mouse wheel switch weapons, R restarts after death.
## `-- --shots <dir>` runs a scripted shooting demo, saves screenshots and quits;
## `-- --combat <dir>` does the same against a few walkers (headshot, machete, dying).

const START := Vector3(4, 0, 18)
const AIM_HEIGHT := 1.15

var slice: Slice
var player: Player
var rig: HunterRig
var arrows: Arrows
var cam: IsoCamera
var hud: Hud
var aim_point := Vector3.ZERO
var combat := Combat.new()
var zombies: Array = []
var looks: Array = []
var zombie_defs: Array = []
var clips: ZombieClips
var nav: Nav
var nav_t := 0.0
var slow_t := 0.0               # slow motion (the hunter's death)
var wheel_t := 0.0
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
	arrows.flesh_ray = func(p0: Vector3, p1: Vector3, ig: Array) -> Dictionary: return Combat.ray_zombies(zombies, p0, p1, ig)
	arrows.on_flesh = _on_arrow_flesh
	add_child(arrows)
	looks = Zombie.load_looks(slice)
	zombie_defs = slice.meta.zombie.parts
	clips = ZombieClips.load_file()
	nav = Nav.new(slice.grid, slice.grid.bounds)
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
	i = args.find("--combat")
	if i >= 0:
		_combat_demo(args[i + 1] if i + 1 < args.size() else "res://compare/combat")


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_LEFT:
			fire_pressed = true
		elif e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and wheel_t <= 0.0:
			wheel_t = 0.18
			player.select((player.slot + 1) % player.slots.size())
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_1:
				player.select(0)
			KEY_2:
				player.select(1)
			KEY_Q:
				player.select(player.last_slot)
			KEY_R:
				if not player.alive:
					get_tree().reload_current_scene()


## A zombie (Horde decides which and where): rising out of the ground facing the hunter, or standing.
func spawn_zombie(variant: String, at: Vector3, base_hp: float, rising := true) -> Zombie:
	var z := Zombie.new()
	add_child(z)
	z.setup((looks[randi() % looks.size()] as Node3D).duplicate(), zombie_defs, clips, variant, base_hp, at, rising, player.pos)
	zombies.append(z)
	return z


func _on_arrow_flesh(a: Dictionary, z: Zombie, part: String, dir: Vector3) -> String:
	cam.shake = minf(1.2, cam.shake + 0.12 + 0.22 * float(a.power))
	return combat.arrow_hit(a, z, part, dir)


## A zombie's blow lands: knocked back, shake, red flash; at 0 hp he goes down.
func hurt_player(dmg: float, src: Zombie) -> void:
	if not player.alive:
		return
	var died := player.hurt(dmg, src.pos)
	cam.shake = minf(1.2, cam.shake + 0.45)
	hud.flash()
	if died:
		slow_t = 1.2
		var s := combat.stats
		hud.dead_stats = "%d kills · %d headshots · %d points earned" % [s.kills, s.heads, s.earned]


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
	if slow_t > 0.0:
		slow_t -= dt
		dt *= 0.35
	wheel_t -= dt
	var mouse := get_viewport().get_mouse_position()
	if scripted:
		# a point up off the ground is aimed at directly; a ground point at the aim plane above it
		mouse = cam.unproject_position(script_target) if script_target.y > 0.01 else _over(script_target)
	aim_point = _aim(mouse)
	var input := _input_state()
	fire_pressed = false
	var shot := player.update(dt, input, slice.grid)
	if shot.has("strike"):
		if combat.melee_strike(player, zombies, slice.grid) > 0:
			cam.shake = minf(1.2, cam.shake + 0.28)
	elif not shot.is_empty():
		var origin := rig.bow_tip()
		var dir := Player.aim_dir(origin, aim_point, player.facing, shot.speed, shot.range, shot.spread)
		arrows.fire(origin, dir, shot)
		rig.release()
	_update_zombies(dt)
	rig.pose(dt, player)
	arrows.update(dt, slice.grid)
	arrows.update_pickup(dt, player)
	_drain_combat()
	cam.follow(dt, player.pos, aim_point, player.aim_ease)
	slice.update(dt, player.pos)
	slice.set_view_globals(cam, player.pos + Vector3(0, 1.1, 0), aim_point, cam.target)
	hud.points = combat.points
	hud.slots = player.slots.map(func(id: String) -> String: return Melee.WEAPONS[id].name if Melee.WEAPONS.has(id) else id.to_upper())
	hud.slot = player.slot
	hud.melee_hot = player.alive and player.weapon != "bow" and not Melee.targets(player.pos, player.facing, zombies, null, player.melee).is_empty()
	hud.update(dt, player, cam, aim_point, mouse)


## Where the cursor aims: the zombie part under it, else a torso within 38 px (aim assist), else the
## aim plane.
func _aim(mouse: Vector2) -> Vector3:
	var hit := Combat.under_cursor(mouse, zombies, cam)
	if not hit.is_empty() and (hit.zombie as Zombie).alive:
		return hit.point
	var z := Combat.assist(mouse, zombies, cam)
	if z:
		return z.meshes[z.parts.find("torso")].global_transform.origin
	return cam.cursor_on_plane(mouse, AIM_HEIGHT)


func _update_zombies(dt: float) -> void:
	nav_t -= dt
	if nav_t <= 0.0 and not zombies.is_empty():
		nav_t = 0.25
		nav.update(player.pos.x, player.pos.z)
	var ctx := { "player": player, "grid": slice.grid, "nav": nav, "others": zombies, "hurt_player": hurt_player }
	for i in range(zombies.size() - 1, -1, -1):
		var z: Zombie = zombies[i]
		z.update(dt, ctx)
		if z.gone():
			zombies.remove_at(i)
			z.queue_free()


func _drain_combat() -> void:
	for e: Dictionary in combat.events:
		if e.kind == "points":
			hud.add_points(int(e.n))
		elif e.kind == "popup":
			if e.big:
				hud.popup(e.text)
			else:
				hud.popup(e.text, false, Hud.GOLD)
	combat.events.clear()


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


func _nearest_alive() -> Zombie:
	var best: Zombie = null
	for z: Zombie in zombies:
		if z.alive and z.rise <= 0.0 and (best == null or z.pos.distance_to(player.pos) < best.pos.distance_to(player.pos)):
			best = z
	return best


func _part_pos(z: Zombie, part: String) -> Vector3:
	return z.meshes[z.parts.find(part)].global_transform.origin


func _combat_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	scripted = true
	player.pos = Vector3(4, 0, 20)
	cam.snap(player.pos)
	var a := spawn_zombie("walker", Vector3(4, 0, 11), 90.0, false)
	spawn_zombie("walker", Vector3(7.5, 0, 12), 90.0, false)
	spawn_zombie("walker", Vector3(0.5, 0, 12.5), 90.0, false)
	spawn_zombie("walker", Vector3(9, 0, 14), 90.0, true)
	script_target = Vector3(4, 0, 14)
	await _secs(1.6)
	await _shot(out, "c1_walkers")
	# aimed headshot on the lead walker
	script_input = { "aim_down": true }
	var t_end := Time.get_ticks_msec() + 1100
	while Time.get_ticks_msec() < t_end:
		script_target = _part_pos(a, "head")
		await get_tree().process_frame
	await _release({ "aim_down": true })
	script_input = {}
	await _frames(8)
	await _shot(out, "c2_headshot")
	print("after headshot: lead alive ", a.alive, " points ", combat.points)
	# out with the machete; cut down whoever gets close
	player.select(1)
	var swings := 0
	var shot3 := false
	t_end = Time.get_ticks_msec() + 9000
	while Time.get_ticks_msec() < t_end:
		var z := _nearest_alive()
		if z == null:
			break
		script_target = _part_pos(z, "torso")
		var close := Vector2(z.pos.x - player.pos.x, z.pos.z - player.pos.z).length() < 1.9
		script_input = { "fire_down": close }
		if player.swing_t >= 0.0 and player.swing_t < 0.05 and close:
			swings += 1
		if not shot3 and player.swing_t > 0.38 and player.swing_t < 0.5:
			shot3 = true
			await _shot(out, "c3_machete")
		await get_tree().process_frame
	script_input = {}
	await _frames(20)
	await _shot(out, "c4_cleared")
	print("after machete: kills ", combat.stats.kills, " points ", combat.points, " hp ", player.hp, " zombies ", zombies.size())
	# a crowd closes in and he stands there
	for k in 5:
		var ang := TAU * k / 5.0
		spawn_zombie("walker", player.pos + Vector3(sin(ang), 0, cos(ang)) * 2.4, 90.0, false)
	t_end = Time.get_ticks_msec() + 20000
	while player.alive and Time.get_ticks_msec() < t_end:
		script_target = player.pos + Vector3(0, 0, -3)
		await get_tree().process_frame
	await _secs(0.4)
	await _shot(out, "c5_down")
	await _secs(2.6)
	await _shot(out, "c6_you_died")
	print("dead: ", not player.alive, " stats ", combat.stats, " stuck ", arrows.stuck.size(), " ammo ", player.ammo)
	get_tree().quit()
