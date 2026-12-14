class_name Player
extends RefCounted

const WALK := 3.2
const SPRINT := 5.6
const FACE_SHOT := 1.2
const HIP_SPREAD := 1.5
const AIM_SPREAD := 0.85
const RADIUS := 0.4
const STAMINA_DRAIN := 1.0 / 6.0
const STAMINA_REGEN := 1.0 / 4.0
const STAMINA_DELAY := 1.0
const STAMINA_RECOVER := 0.4
const GRAVITY := 4.5
const FIRE_BUFFER := 0.25
const HEAL_DELAY := 8.0
const HEAL_RATE := 50.0
const DOWN_T := 2.0
const BOW_SLOT := 0
const MELEE_SLOT := 1

var bow: Dictionary
var pos := Vector3.ZERO
var vel := Vector3.ZERO
var step := Vector2.ZERO
var facing := 0.0
var hp := 100.0
var max_hp := 100.0
var alive := true
var stamina := 1.0
var since_sprint := 99.0
var exhausted := false
var sprinting := false
var aim := 0.0
var aim_ease := 0.0
var aim_hold := 0.0
var spread := 0.07
var shot_range := 11.0
var draw_k := 0.72
var cool := 0.0
var cool_max := 1.0
var since_shot := 99.0
var since_dry := 99.0
var last_hurt := 99.0
var fire_buffer := 0.0
var shots_n := 0
var charged := false
var volley_left := 0
var volley_t := 0.0
var trigger := false
var ammo := 30
var infinite_ammo := false
var cells := float(Bow.CELLS)
var god := false
var aim_point := Vector3.ZERO
var events: Array = []
var deliberate := false
var slots := ["bow", "knife"]
var slot := 0
var last_slot := 1
var weapon := "bow"
var melee: Dictionary
var switch_t := 0.0
var swing_t := -1.0
var combo := 0
var since_swing := 99.0
var hit_done := false
var hasted := false
var swing_rate := 1.0
var buffs: Array = []
var walk_k := 1.0
var sprint_k := 1.0
var drain_k := 1.0
var regen_k := 1.0
var heal_delay := HEAL_DELAY
var heal_rate := HEAL_RATE
var sense := Sight.NEAR
var cone := Sight.CONE
var glean := 0.0
var locked := false
var riding := false
var hammer_t := -1.0
var kindle_t := -1.0
var walked := false
var lantern := false
var downed := 0.0
var lantern_in_set := false


func _init(b: Dictionary = {}) -> void:
	bow = b if not b.is_empty() else Bow.create()
	ammo = int(bow.quiver)
	melee = Melee.create("knife")


func can_draw(i: int) -> bool:
	return slots[i] != "" or (i == MELEE_SLOT and lantern_in_set)


func lantern_drawn() -> bool:
	return lantern_in_set and slot == MELEE_SLOT


func carry_lantern(has: bool) -> void:
	if has == lantern_in_set:
		return
	lantern_in_set = has
	if has:
		select(MELEE_SLOT)
	else:
		_draw_another_if_bare(slot)


func give_up(i: int) -> void:
	slots[i] = ""
	if i == slot:
		weapon = ""
		swing_t = -1.0
		aim = 0.0
	_draw_another_if_bare(i)


func _draw_another_if_bare(i: int) -> void:
	if i == slot and not can_draw(i):
		select((i + 1) % slots.size())


func swings() -> bool:
	return weapon != "bow" and weapon != ""


func since_attack() -> float:
	return since_swing if swings() else since_shot


func wield(w: Dictionary) -> Dictionary:
	var old := melee if slots[MELEE_SLOT] != "" else {}
	melee = w
	hasted = false
	slots[MELEE_SLOT] = String(w.id)
	if slot == MELEE_SLOT:
		weapon = slots[MELEE_SLOT]
		switch_t = Melee.SWITCH_T
		swing_t = -1.0
	since_swing = 99.0
	return old


func held() -> Dictionary:
	return bow if weapon == "bow" else melee


func select(i: int) -> void:
	if i < 0 or i >= slots.size() or i == slot or not can_draw(i) or not alive:
		return
	last_slot = slot
	slot = i
	weapon = slots[i]
	switch_t = Melee.SWITCH_T
	swing_t = -1.0
	since_swing = 99.0
	aim = 0.0


func update(dt: float, input: Dictionary, grid: WorldGrid) -> Dictionary:
	events.clear()
	var mv: Vector2 = input.get("move", Vector2.ZERO)
	var held := locked or downed > 0.0
	if not alive or held:
		mv = Vector2.ZERO
	if downed > 0.0:
		downed = maxf(0.0, downed - dt)
		if downed <= 0.0:
			hp = max_hp * 0.5
			events.append("risen")
	if mv.length() > 1.0:
		mv = mv.normalized()
	trigger = bool(input.get("fire_down", false)) and alive and not held
	if bool(input.get("fire_pressed", false)) and alive and not held:
		fire_buffer = FIRE_BUFFER
	if held:
		fire_buffer = 0.0
	aim_point = input.get("aim_point", aim_point)
	if switch_t > 0.0:
		switch_t = maxf(0.0, switch_t - dt)
	var is_melee := swings()
	var is_bow := weapon == "bow"

	var aim_held: bool = bool(input.get("aim_down", false)) and alive and not held and is_bow and switch_t <= 0.0
	var was := aim
	aim = minf(1.0, aim + dt / float(bow.aimTime)) if aim_held else maxf(0.0, aim - dt * 4.0)
	if aim_held and was == 0.0:
		events.append("creak")
	aim_ease = aim * aim * (3.0 - 2.0 * aim)
	var guard_held: bool = bool(input.get("aim_down", false)) and alive and not held and is_melee and switch_t <= 0.0
	aim_hold += ((1.0 if aim_held or guard_held else 0.0) - aim_hold) * (1.0 - exp(-dt * 10.0))

	var want_sprint: bool = bool(input.get("sprint", false)) and mv.length() > 0.0 and not aim_held and not guard_held
	sprinting = want_sprint and not exhausted and stamina > 0.0
	if sprinting:
		stamina = maxf(0.0, stamina - STAMINA_DRAIN * drain_k * dt)
		since_sprint = 0.0
		if stamina <= 0.0:
			exhausted = true
			events.append("pant")
	else:
		since_sprint += dt
		if since_sprint > STAMINA_DELAY:
			stamina = minf(1.0, stamina + STAMINA_REGEN * regen_k * dt)
		if exhausted and stamina >= STAMINA_RECOVER:
			exhausted = false
	var speed := SPRINT * sprint_k if sprinting else WALK * walk_k * (0.85 if exhausted else 1.0)
	speed *= 1.0 - (1.0 - (Melee.GUARD_SLOW if is_melee else float(bow.aimSlow))) * aim_hold
	if swing_t >= 0.0:
		speed *= 0.7
	if not walked:
		_move_toward(mv, speed, 4.5 if sprinting else 7.0, dt, grid)

	var moving := minf(1.0, step.length() / dt / WALK) if dt > 0.0 else 0.0
	spread = float(bow.hipSpread) * lerpf(HIP_SPREAD, AIM_SPREAD, aim_ease) * (1.0 + 0.6 * moving) * (1.6 if sprinting else 1.0)
	shot_range = float(bow.aimRange)
	draw_k = 1.0

	var ax := aim_point.x - pos.x
	var az := aim_point.z - pos.z
	deliberate = aim_held or guard_held or trigger or fire_buffer > 0.0 or since_attack() < FACE_SHOT
	if alive and not held:
		if deliberate and ax * ax + az * az > 0.05:
			facing = lerp_angle(facing, atan2(ax, az), 1.0 - exp(-dt * 16.0))
		elif not deliberate and mv.length() > 0.1:
			facing = lerp_angle(facing, atan2(mv.x, mv.y), 1.0 - exp(-dt * 12.0))

	if cool > 0.0:
		cool -= dt
		if cool <= 0.0:
			events.append("nock")
	since_shot += dt
	last_hurt += dt
	fire_buffer = maxf(0.0, fire_buffer - dt)
	cells = minf(float(Bow.CELLS), cells + dt / Bow.CELL_T)
	var shot := {}
	if volley_left > 0 and (not is_bow or not alive):
		volley_left = 0
	if is_melee:
		shot = _update_melee(dt)
		if "swing" in events:
			facing = aim_yaw()
	elif volley_left > 0:
		volley_t -= dt
		if volley_t <= 0.0:
			volley_left -= 1
			volley_t = _volley_gap()
			shot = _shot()
			events.append("twang")
	elif is_bow and alive and switch_t <= 0.0 and cool <= 0.0 and (trigger or fire_buffer > 0.0):
		fire_buffer = 0.0
		if (cells >= 1.0) if Bow.on_cells(bow) != "" else (ammo > 0):
			shot = _fire()
		elif since_dry > 0.35:
			events.append("dryfire")
			since_dry = 0.0
	since_dry += dt

	if alive and downed <= 0.0 and last_hurt > heal_delay and hp < max_hp:
		hp = minf(max_hp, hp + heal_rate * dt)
	return shot


func _update_melee(dt: float) -> Dictionary:
	if alive and not locked and downed <= 0.0 and swing_t < 0.0 and switch_t <= 0.0 and (trigger or fire_buffer > 0.0):
		fire_buffer = 0.0
		swing_t = 0.0
		combo = combo + 1 if since_swing < Swings.COMBO_RESET else 0
		hit_done = false
		swing_rate = Melee.QUICK if hasted else 1.0
		hasted = false
		events.append("swing")
	if swing_t < 0.0:
		since_swing += dt
		return {}
	since_swing = 0.0
	swing_t += dt * swing_rate / float(melee.swing)
	var out := {}
	if not hit_done and swing_t >= float(melee.hitAt):
		hit_done = true
		out = { "strike": melee }
	if swing_t >= 1.0:
		swing_t = -1.0
	return out


func _move_toward(mv: Vector2, speed: float, accel: float, dt: float, grid: WorldGrid) -> void:
	var a := 1.0 - exp(-dt * accel)
	var p0 := pos
	vel.x += (mv.x * speed - vel.x) * a
	vel.z += (mv.y * speed - vel.z) * a
	pos.x += vel.x * dt
	pos.z += vel.z * dt
	if grid:
		pos = grid.resolve(pos, RADIUS)
	step = Vector2(pos.x - p0.x, pos.z - p0.z)


func refill() -> void:
	ammo = int(bow.quiver)
	cells = float(Bow.CELLS)


func reap(n: int) -> void:
	if Bow.on_cells(bow) != "":
		cells = minf(float(Bow.CELLS), cells + n)
	else:
		ammo = mini(int(bow.quiver), ammo + n)


func _fire() -> Dictionary:
	shots_n += 1
	charged = bool(bow.get("overload", false)) and shots_n % Bow.OVERLOAD_EVERY == 0
	var shot := _shot()
	var beam := bool(shot.get("beam", false))
	var wave := bool(shot.get("wave", false))
	if infinite_ammo:
		pass
	elif beam or wave:
		cells -= 1.0
	else:
		ammo -= 1
	cool = float(bow.cooldown)
	cool_max = cool
	since_shot = 0.0
	if int(bow.get("barrage", 0)) > 1:
		volley_left = int(bow.barrage) - 1
		volley_t = _volley_gap()
	aim = maxf(0.0, aim - 0.35)
	events.append("twang")
	return shot


func _volley_gap() -> float:
	var cd := float(Bow.create().cooldown)
	for i in Ranks.rank_of(bow, "speed"):
		cd = float(Bow.STATS.speed.ranks[i].set.cooldown)
	return cd * Bow.BARRAGE_GAP


func overload_next() -> bool:
	return bool(bow.get("overload", false)) and (shots_n + 1) % Bow.OVERLOAD_EVERY == 0


func _shot() -> Dictionary:
	var shot := {
		"speed": float(bow.speed) * draw_k,
		"power": float(bow.power),
		"dmg": float(bow.dmg),
		"head": float(bow.head),
		"range": shot_range,
		"pierce": int(bow.pierce),
		"shred": float(bow.get("shred", 1.0)), "bypass": float(bow.get("bypass", 0.0)),
		"shots": int(bow.get("shots", 1)),
		"explosive": bool(bow.get("explosive", false)) and randf() < Effects.EXPLODE_CHANCE,
		"burn": bool(bow.get("burn", false)),
		"chill": bool(bow.get("chill", false)),
		"shock": bool(bow.get("shock", false)),
		"acid": bool(bow.get("acid", false)),
		"homing": bool(bow.get("homing", false)),
		"ricochet": int(bow.get("ricochet", 0)),
		"converge": bool(bow.get("converge", false)),
		"converge_n": int(bow.get("converge_n", 3)),
		"deadeye": bool(bow.get("deadeye", false)),
		"shrapnel": bool(bow.get("shrapnel", false)),
		"void": bool(bow.get("void", false)),
		"trail": Bow.element_of(bow) if bool(bow.get("trail", false)) and randf() < Bow.TRAIL_CHANCE else "",
	}
	var cols := Bow.perk_colors(bow)
	if not cols.is_empty():
		shot.color = cols[-1]
		shot.colors = cols
	var beam := bool(bow.get("beam", false))
	if beam:
		shot.beam = true
		shot.color = Bow.PERKS.rift.color
		shot.speed = float(bow.speed) * Bow.BEAM_SPEED
		shot.power = clampf(float(bow.power) + Bow.BEAM_POWER, 0.84, 1.0)
		shot.range = INF
	var wave := bool(bow.get("wave", false))
	if wave:
		shot.wave = true
		shot.dmg = float(shot.get("dmg", 0.0)) * Bow.WAVE_DMG
		shot.color = Bow.PERKS.graviton.color
		shot.power = maxf(float(bow.power), GravWaves.POWER)
	if charged:
		shot.overload = true
		shot.speed = float(shot.speed) * 2.0
		shot.dmg = float(shot.dmg) * 2.0
		shot.power = minf(1.0, float(shot.power) + 0.2)
		shot.color = Bow.PERKS.overload.color
		shot.colors = (shot.get("colors", []) as Array) + [Bow.PERKS.overload.color]
	shot.spread = spread * (Bow.BEAM_SPREAD if beam else 1.0)
	return shot


func reaches(zombies: Array) -> bool:
	return alive and swings() and not Melee.targets(pos, aim_yaw(), zombies, null, melee).is_empty()


func aim_yaw() -> float:
	var a := Vector2(aim_point.x - pos.x, aim_point.z - pos.z)
	return atan2(a.x, a.y) if a.length_squared() > 0.05 else facing


static func aim_dir(origin: Vector3, target: Vector3, facing_: float, speed: float, range_: float, spread_: float) -> Vector3:
	return scatter(lead(origin, target, facing_, speed, range_), spread_)


static func lead(origin: Vector3, target: Vector3, facing_: float, speed: float, range_: float) -> Vector3:
	var to := target - origin
	var flat := Vector2(to.x, to.z).length()
	var dir: Vector3
	if flat < 2.5:
		var pitch := clampf(atan2(to.y, maxf(flat, 0.6)), -1.1, 1.0)
		dir = Vector3(sin(facing_) * cos(pitch), sin(pitch) - 0.02, cos(facing_) * cos(pitch))
	else:
		var l := to.length()
		var t := minf(l, range_) / speed
		dir = to / (l / speed)
		dir.y += 0.5 * GRAVITY * t
	return dir.normalized()


static func scatter(dir: Vector3, spread_: float) -> Vector3:
	if spread_ > 0.0:
		var side := dir.cross(Vector3.UP).normalized()
		dir = dir.rotated(Vector3.UP, _tri() * spread_)
		dir = dir.rotated(side, _tri() * spread_ * 0.6).normalized()
	return dir


static func _tri() -> float:
	return randf() + randf() - 1.0


func reload() -> float:
	return 1.0 - cool / cool_max if cool > 0.0 else 1.0


func hurt(dmg: float, from := Vector3.INF) -> bool:
	if not alive or god or downed > 0.0 or riding:
		return false
	hp -= dmg
	last_hurt = 0.0
	if from != Vector3.INF:
		var d := Vector3(pos.x - from.x, 0, pos.z - from.z)
		if d.length() > 1e-4:
			vel += d.normalized() * 5.0
	if hp <= 0.0 and buffs.has("rising"):
		Buffs.take(self, "rising")
		hp = 1.0
		downed = DOWN_T
		swing_t = -1.0
		aim = 0.0
		return false
	if hp <= 0.0:
		hp = 0.0
		alive = false
		swing_t = -1.0
		aim = 0.0
		return true
	return false
