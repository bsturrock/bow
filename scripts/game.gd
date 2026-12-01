extends Node3D
## The game: the hunter with his bow and machete in the Hallowmere slice, isometric camera, zombies.
## WASD move (screen-relative), Shift sprint, LMB shoot / swing (hold repeats), RMB aim,
## 1 / 2 / Q / mouse wheel switch weapons, N calls the next wave, R restarts after death.
## `-- --shots <dir>` runs a scripted shooting demo, saves screenshots and quits;
## `-- --combat <dir>` does the same against a few walkers (headshot, machete, dying);
## `-- --waves <dir>` calls wave 1 and watches it rise and close in;
## `-- --horde-perf` times 30 zombies on the hunter and quits.

const START := Vector3(4, 0, 18)
const AIM_HEIGHT := 1.15

var slice: Slice
var player: Player
var rig: HunterRig
var arrows: Arrows
var sfx: Sfx
var cam: IsoCamera
var hud: Hud
var aim_point := Vector3.ZERO
var combat := Combat.new()
var gore: Gore
var physics: PhysicsWorld
var corpses: Corpses
var horde: Horde
var zombies: Array:             # alive and dead, until the bodies sink (Horde owns them)
	get:
		return horde.zombies
var slow_t := 0.0               # slow motion left (the hunter's death, a pin, a big shot)
var time_scale := 1.0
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
	arrows.flesh_ray = func(p0: Vector3, p1: Vector3, ig: Array) -> Dictionary:
		return Combat.ray_flesh(zombies, corpses, p0, p1, ig)
	arrows.on_flesh = combat.arrow_hit
	combat.grid = slice.grid
	add_child(arrows)
	sfx = Sfx.new()
	add_child(sfx)
	gore = Gore.new()
	add_child(gore)
	combat.gore = gore
	physics = PhysicsWorld.new()
	add_child(physics)
	physics.build(slice.meta.colliders, slice.meta.roofs)
	corpses = Corpses.new()
	corpses.world = physics
	corpses.on_pool = func(x: float, z: float, r: float) -> void: gore.pool(x, z, r)
	add_child(corpses)
	horde = Horde.new()
	horde.corpses = corpses
	add_child(horde)
	horde.setup(slice.grid, slice.meta.spawns, Zombie.load_looks(slice), slice.meta.zombie.parts, ZombieClips.load_file())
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
	i = args.find("--waves")
	if i >= 0:
		_waves_demo(args[i + 1] if i + 1 < args.size() else "res://compare/waves")
	if args.has("--horde-perf"):
		_horde_perf()


func _unhandled_input(e: InputEvent) -> void:
	if scripted:
		return  # demos run on their own; keys typed elsewhere while the window has focus don't count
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
			KEY_N:
				if player.alive:
					horde.call_next()
			KEY_R:
				if not player.alive:
					get_tree().reload_current_scene()


## A zombie placed by hand (demos): rising out of the ground facing the hunter, or standing.
func spawn_zombie(variant: String, at: Vector3, base_hp: float, rising := true) -> Zombie:
	return horde.spawn_at(variant, at, base_hp, rising, player.pos)


## A zombie's blow lands: knocked back, shake, red flash; at 0 hp he goes down.
func hurt_player(dmg: float, src: Zombie) -> void:
	if not player.alive:
		return
	var died := player.hurt(dmg, src.pos)
	var away := Vector3(player.pos.x - src.pos.x, 0, player.pos.z - src.pos.z).normalized()
	gore.burst(player.pos + Vector3(0, 1.3, 0), away, 22, 4.0, "player")
	cam.shake = minf(1.2, cam.shake + 0.45)
	hud.flash()
	if died:
		gore.burst(player.pos + Vector3(0, 1.2, 0), away, 90, 7.0, "player")
		slow_t = maxf(slow_t, 1.2)
		var s := combat.stats
		var rounds := horde.round - (1 if horde.state == "active" else 0)
		hud.dead_stats = "survived %d wave%s · %d kills · %d headshots · %d points earned" % [
			rounds, "" if rounds == 1 else "s", s.kills, s.heads, s.earned]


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
	# web slowmo: a fifth speed while it lasts, then easing back
	if slow_t > 0.0:
		slow_t = maxf(0.0, slow_t - dt)
		time_scale = 0.2
	else:
		time_scale = minf(1.0, time_scale + dt * 3.0)
	dt *= time_scale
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
		sfx.shoot(origin, arrows.fire(origin, dir, shot))
		rig.release()
	_update_zombies(dt)
	rig.pose(dt, player)
	sfx.arrow_events(arrows.update(dt, slice.grid))
	sfx.footsteps(player.pos, player.sprinting, player.alive, slice.floor_surface)
	arrows.update_pickup(dt, player)
	_drain_combat()
	gore.update(dt)
	cam.follow(dt, player.pos, aim_point, player.aim_ease)
	slice.update(dt, player.pos)
	slice.set_view_globals(cam, player.pos + Vector3(0, 1.1, 0), aim_point, cam.target)
	hud.points = combat.points
	hud.wave = horde.round
	if horde.state == "break" and horde.timer > 1e6:
		hud.wave_sub = ""  # scripted demos hold the waves off
	elif horde.state == "break":
		hud.wave_sub = "%s IN %d · N TO CALL IT" % ["NEXT WAVE" if horde.round > 0 else "FIRST WAVE", ceili(horde.timer)]
	else:
		hud.wave_sub = "%d LEFT" % horde.left()
	hud.slots = player.slots.map(func(id: String) -> String: return Melee.WEAPONS[id].name if Melee.WEAPONS.has(id) else id.to_upper())
	hud.slot = player.slot
	hud.melee_hot = player.alive and player.weapon != "bow" and not Melee.targets(player.pos, player.facing, zombies, null, player.melee).is_empty()
	hud.update(dt, player, cam, aim_point, mouse)


## Where the cursor aims: the zombie part under it, else a torso within 38 px (aim assist), else the
## aim plane.
func _aim(mouse: Vector2) -> Vector3:
	var hit := Combat.under_cursor(mouse, zombies, cam, corpses)
	if not hit.is_empty():
		return hit.point
	var z := Combat.assist(mouse, zombies, cam)
	if z:
		return z.meshes[z.parts.find("torso")].global_transform.origin
	return cam.cursor_on_plane(mouse, AIM_HEIGHT)


func _update_zombies(dt: float) -> void:
	horde.update(dt, { "player": player, "grid": slice.grid, "hurt_player": hurt_player })
	for e: Dictionary in horde.events:
		if e.kind == "wave_start":
			hud.popup("WAVE %d" % e.round)
		elif e.kind == "wave_end":
			hud.popup("WAVE CLEARED", false, Hud.GOLD)
	horde.events.clear()


func _drain_combat() -> void:
	for e: Dictionary in combat.events:
		if e.kind == "points":
			hud.add_points(int(e.n))
		elif e.kind == "popup":
			if e.big:
				hud.popup(e.text)
			else:
				hud.popup(e.text, false, Hud.GOLD)
		elif e.kind == "shake":
			cam.shake = minf(1.2, cam.shake + float(e.amount))
		elif e.kind == "slowmo":
			slow_t = maxf(slow_t, float(e.t))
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
	horde.timer = INF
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
	horde.timer = INF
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
	print("after headshot: lead alive ", is_instance_valid(a) and a.alive, " points ", combat.points)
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


func _waves_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	scripted = true
	player.pos = Vector3(4, 0, 20)
	cam.snap(player.pos)
	script_target = Vector3(4, 0, 14)
	await _secs(1.0)
	await _shot(out, "w1_break")
	horde.call_next()
	await _secs(0.5)
	await _shot(out, "w2_wave_1")
	while horde.alive_count() < 3:
		await get_tree().process_frame
	await _secs(0.5)
	# look toward the newest riser
	var z: Zombie = horde.zombies[-1]
	script_target = Vector3(z.pos.x, 0, z.pos.z)
	await _secs(0.4)
	await _shot(out, "w3_rising")
	print("rising at ", z.pos, " dist ", z.pos.distance_to(player.pos))
	var t_end := Time.get_ticks_msec() + 14000
	while Time.get_ticks_msec() < t_end:
		var n := _nearest_alive()
		if n and n.pos.distance_to(player.pos) < 7.0:
			break
		if n:
			script_target = Vector3(n.pos.x, 0, n.pos.z)
		await get_tree().process_frame
	await _shot(out, "w4_closing_in")
	var near := _nearest_alive()
	print("closing: alive ", horde.alive_count(), " left ", horde.left(), " nearest ", near.pos.distance_to(player.pos) if near else -1.0)
	get_tree().quit()


## 30 zombies on the hunter (he can't die): average and worst frame over 6 s.
func _horde_perf() -> void:
	scripted = true
	horde.timer = INF
	player.pos = Vector3(4, 0, 20)
	player.max_hp = 1e9
	player.hp = 1e9
	cam.snap(player.pos)
	script_target = Vector3(4, 0, 14)
	for k in 30:
		var a := TAU * k / 30.0
		var r := 6.0 + 8.0 * float(k % 3) / 2.0
		spawn_zombie(["walker", "walker", "jogger", "runner", "brute"][k % 5], player.pos + Vector3(sin(a), 0, cos(a)) * r, 90.0, false)
	await _secs(1.0)
	var frames := 0
	var worst := 0.0
	var t0 := Time.get_ticks_usec()
	var last := t0
	while Time.get_ticks_usec() - t0 < 6000000:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		worst = maxf(worst, (now - last) / 1000.0)
		last = now
		frames += 1
	var avg := (Time.get_ticks_usec() - t0) / 1000.0 / frames
	print("horde perf: %d zombies, %d frames, avg %.2f ms (%.0f fps), worst %.2f ms" % [horde.alive_count(), frames, avg, 1000.0 / avg, worst])
	get_tree().quit()
