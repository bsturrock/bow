class_name Player
extends RefCounted
## The hunter's control state (web entities.js Player.update / fire / updateMelee): movement with
## sprint and stamina, hip fire vs. aimed shots, cooldown with a buffered click, the machete in slot 2
## (switching takes 0.35 s; a swing plants him and the blade connects partway through), getting hurt
## and knocked back, health regen. Pure logic: HunterRig poses from it, Game feeds it input.

const WALK := 3.2               # the gait is stride-matched: no sliding
const SPRINT := 5.6
const FACE_SHOT := 1.2          # s after a shot he keeps facing where he shot, bow up
## The spread, x the bow's hipSpread: from the hip, and settled into an aim (over aimTime). Aiming tightens it
## a little, not the 5x it once did
const HIP_SPREAD := 1.5
const AIM_SPREAD := 0.85
const RADIUS := 0.4
const STAMINA_DRAIN := 1.0 / 6.0   # a full bar lasts 6 s of sprinting
const STAMINA_REGEN := 1.0 / 4.0   # 4 s to refill from empty
const STAMINA_DELAY := 1.0         # pause after sprinting before regen starts
const STAMINA_RECOVER := 0.4       # exhausted: refill to this before sprinting again
const GRAVITY := 4.5               # arrows (Arrows.GRAVITY)
const FIRE_BUFFER := 0.25          # a click this long before the nock still fires
const HEAL_DELAY := 8.0            # s after a blow before he starts to heal
const HEAL_RATE := 50.0            # health a second: back to full in 2-3 s
const DOWN_T := 2.0                # Second Rising: s on the ground, untouchable

var bow: Dictionary
var pos := Vector3.ZERO
var vel := Vector3.ZERO
var step := Vector2.ZERO           # real displacement last frame (after collision), x/z
var facing := 0.0
var hp := 100.0
var max_hp := 100.0
var alive := true
var stamina := 1.0
var since_sprint := 99.0
var exhausted := false
var sprinting := false
var aim := 0.0                     # raw aim progress 0..1 (RMB held)
var aim_ease := 0.0                # smoothstep of aim
var aim_hold := 0.0                # how hard we're braking for the aim
var spread := 0.07
var shot_range := 11.0
var draw_k := 0.72
var cool := 0.0
var cool_max := 1.0
var since_shot := 99.0
var since_dry := 99.0
var last_hurt := 99.0
var fire_buffer := 0.0
var shots_n := 0                   # releases so far (OVERLOAD charges every Bow.OVERLOAD_EVERY-th; a BARRAGE volley is one)
var charged := false               # this release is OVERLOAD's: every arrow of it (a whole volley) is charged
var volley_left := 0               # BARRAGE: arrows still to come in this volley
var volley_t := 0.0                # s till the next of them
var trigger := false               # LMB held (the pose keeps the bow up)
var ammo := 30
var infinite_ammo := false      # debug: shots don't use arrows up
var cells := float(Bow.CELLS)   # RIFT's battery, in beams (Bow.CELLS full)
var god := false                # debug: blows don't land
var aim_point := Vector3.ZERO
var events: Array = []             # this frame: "creak", "pant", "nock", "twang", "dryfire", "swing"
var deliberate := false            # facing the mouse: aiming, shooting or just shot (or the blade out); else he faces the way he walks
# weapons: slot 1 the bow, slot 2 the machete (in hand from the start until pickups exist)
var slots := ["bow", "machete"]
var slot := 0
var last_slot := 1
var weapon := "bow"
var melee: Dictionary
var switch_t := 0.0                # > 0 while the new weapon comes up
var swing_t := -1.0                # 0..1 through a swing, -1 idle
var swing_side := -1               # alternates forehand / backhand
var hit_done := false
# buffs (Buffs: the shrine's gifts; Buffs.apply sets these from `buffs`)
var buffs: Array = []
var walk_k := 1.0
var sprint_k := 1.0
var drain_k := 1.0                 # stamina used sprinting, x
var regen_k := 1.0                 # and its refill, x
var heal_delay := HEAL_DELAY
var heal_rate := HEAL_RATE
var sense := Sight.NEAR            # m: the dead this close are seen wherever he faces (Sight.NEAR)
var cone := Sight.CONE             # degrees: his cone of sight (The Watchman's Eye opens it)
var banes: Array = []              # the shrine's price: [{ id, level }] (Buffs.curse)
var spread_k := 1.0                # x his spread (The Palsy)
var glean := 0.0                   # m: spent arrows this close fly back (The Gleaning; 0 none)
var locked := false                # held in place (at the shrine): no moving, turning, shooting or swinging
var riding := false                # on the lift as it moves (Lift): held, and nothing can reach him
var hammer_t := -1.0               # s into a swing of the sledgehammer (Game: the walls, the padlock), -1 none
var walked := false                # taken down or up the cellar stair (Cellar.pose): Game moves him, the walls don't push
var lantern := false               # the belt lantern, made at the millwright's bench (Crafting): his till he dies
var downed := 0.0                  # s left on the ground (Second Rising); untouchable meanwhile


func _init(b: Dictionary = {}) -> void:
	bow = b if not b.is_empty() else Bow.create()
	ammo = int(bow.quiver)
	melee = Melee.create("machete")


## Switch to slot i (0 bow, 1 melee); Q goes back to `last_slot`.
func select(i: int) -> void:
	if i == slot or i < 0 or i >= slots.size() or slots[i] == "" or not alive:
		return
	last_slot = slot
	slot = i
	weapon = slots[i]
	switch_t = Melee.SWITCH_T
	swing_t = -1.0
	aim = 0.0


## input: move (Vector2, world x/z, length <= 1), sprint, fire_down, fire_pressed, aim_down, aim_point.
## Returns a shot { speed, power, dmg, range, pierce, shots, explosive, burn, chill, shock, color?, spread }
## when the bow fires this frame, else {}.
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
	var is_melee := weapon != "bow"

	var aim_held: bool = bool(input.get("aim_down", false)) and alive and not held and not is_melee and switch_t <= 0.0
	var was := aim
	aim = minf(1.0, aim + dt / float(bow.aimTime)) if aim_held else maxf(0.0, aim - dt * 4.0)
	if aim_held and was == 0.0:
		events.append("creak")
	aim_ease = aim * aim * (3.0 - 2.0 * aim)
	aim_hold += ((1.0 if aim_held else 0.0) - aim_hold) * (1.0 - exp(-dt * 10.0))

	var want_sprint: bool = bool(input.get("sprint", false)) and mv.length() > 0.0 and not aim_held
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
	speed *= 1.0 - (1.0 - float(bow.aimSlow)) * aim_hold
	if swing_t >= 0.0:
		speed *= 0.7  # planted for the swing
	if not walked:
		_move_toward(mv, speed, 4.5 if sprinting else 7.0, dt, grid)

	# shot quality: the bow's full range and speed aimed or not (right-click is the default way to aim now);
	# the spread wider from the hip, a little tighter settled into an aim (HIP_SPREAD, AIM_SPREAD); moving
	# shakes it
	var moving := minf(1.0, step.length() / dt / WALK) if dt > 0.0 else 0.0
	spread = float(bow.hipSpread) * lerpf(HIP_SPREAD, AIM_SPREAD, aim_ease) * (1.0 + 0.6 * moving) * (1.6 if sprinting else 1.0) * spread_k
	shot_range = float(bow.aimRange)
	draw_k = 1.0

	# facing: the mouse only when he means it (aiming, shooting, just shot; the blade always), else the way
	# he walks, so the legs walk ahead and the body turns only to aim
	var ax := aim_point.x - pos.x
	var az := aim_point.z - pos.z
	deliberate = is_melee or aim_held or trigger or fire_buffer > 0.0 or since_shot < FACE_SHOT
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
	if volley_left > 0 and (is_melee or not alive):
		volley_left = 0
	if is_melee:
		shot = _update_melee(dt)
	elif volley_left > 0:   # BARRAGE: the rest of the volley, one after another, on the one arrow
		volley_t -= dt
		if volley_t <= 0.0:
			volley_left -= 1
			volley_t = _volley_gap()
			shot = _shot()
			events.append("twang")
	elif alive and switch_t <= 0.0 and cool <= 0.0 and (trigger or fire_buffer > 0.0):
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


## Click swings (holding keeps swinging); returns { strike: weapon } the frame the blade connects.
func _update_melee(dt: float) -> Dictionary:
	if alive and not locked and downed <= 0.0 and swing_t < 0.0 and switch_t <= 0.0 and (trigger or fire_buffer > 0.0):
		fire_buffer = 0.0
		swing_t = 0.0
		swing_side = -swing_side
		hit_done = false
		events.append("swing")
	if swing_t < 0.0:
		return {}
	swing_t += dt / float(melee.swing)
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
	# real displacement drives the legs, so walking into a wall doesn't moonwalk
	step = Vector2(pos.x - p0.x, pos.z - p0.z)


## Full again: the quiver and RIFT's battery (a workbench rank, the Odditron's gift).
func refill() -> void:
	ammo = int(bow.quiver)
	cells = float(Bow.CELLS)


## REAPER: `n` kills give back as many arrows, or cells on the battery (RIFT, GRAVITON), up to full.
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
	if int(bow.get("barrage", 0)) > 1:   # (GRAVITON too: a volley of waves on one cell)
		volley_left = int(bow.barrage) - 1
		volley_t = _volley_gap()
	aim = maxf(0.0, aim - 0.35)  # the release jolts the aim; it re-settles while nocking
	events.append("twang")
	return shot


## BARRAGE: s between a volley's arrows: quicker the faster the bow would shoot without it.
func _volley_gap() -> float:
	var cd := float(Bow.create().cooldown)
	for i in Bow.rank_of(bow, "speed"):
		cd = float(Bow.STATS.speed.ranks[i].set.cooldown)
	return cd * Bow.BARRAGE_GAP


## Whether the next release is OVERLOAD's charged one (the arrow on the string glows: HunterRig).
func overload_next() -> bool:
	return bool(bow.get("overload", false)) and (shots_n + 1) % Bow.OVERLOAD_EVERY == 0


## One arrow's (or fan's, beam's, wave's) worth of the bow as it is now: what flies, not what it costs.
func _shot() -> Dictionary:
	var shot := {
		"speed": float(bow.speed) * draw_k,
		"power": float(bow.power),
		"dmg": float(bow.dmg),
		"head": float(bow.head),
		"range": shot_range,
		"pierce": int(bow.pierce),
		"shred": float(bow.get("shred", 1.0)), "bypass": float(bow.get("bypass", 0.0)),
		"shots": int(bow.get("shots", 1)),   # a fan of them (SPLINTERSHOT), for one arrow
		# POWDER KEG goes off on a roll, not every arrow; the rest fly as ordinary arrows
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
		# TRAILBLAZER: now and then, the element along the ground under it
		"trail": Bow.element_of(bow) if bool(bow.get("trail", false)) and randf() < Bow.TRAIL_CHANCE else "",
	}
	var cols := Bow.perk_colors(bow)
	if not cols.is_empty():
		shot.color = cols[-1]
		shot.colors = cols   # the arrow glows in them all (Arrows._glow)
	var beam := bool(bow.get("beam", false))
	if beam:
		# RIFT: a beam of light, straight and near instant, harder, true; no arrow spent (none left behind)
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
	# OVERLOAD: every fifth release charged (all of a volley), twice as fast and twice as hard
	if charged:
		shot.overload = true
		shot.speed = float(shot.speed) * 2.0
		shot.dmg = float(shot.dmg) * 2.0
		shot.power = minf(1.0, float(shot.power) + 0.2)
		shot.color = Bow.PERKS.overload.color
		shot.colors = (shot.get("colors", []) as Array) + [Bow.PERKS.overload.color]
	shot.spread = spread * (Bow.BEAM_SPREAD if beam else 1.0)
	return shot


## The way to the cursor (rad), or where he faces with it on top of him: where a shot goes, whichever way
## he's facing yet.
func aim_yaw() -> float:
	var a := Vector2(aim_point.x - pos.x, aim_point.z - pos.z)
	return atan2(a.x, a.y) if a.length_squared() > 0.05 else facing


## Launch direction from the bow tip toward the aim point, lifted for drop so slow arrows still land
## on the cursor (out to the shot's range), then scattered inside the spread cone.
static func aim_dir(origin: Vector3, target: Vector3, facing_: float, speed: float, range_: float, spread_: float) -> Vector3:
	return scatter(lead(origin, target, facing_, speed, range_), spread_)


## The launch direction that lands on `target` (lifted for drop out to the shot's range).
static func lead(origin: Vector3, target: Vector3, facing_: float, speed: float, range_: float) -> Vector3:
	var to := target - origin
	var flat := Vector2(to.x, to.z).length()
	var dir: Vector3
	if flat < 2.5:
		# close: his facing, but tipped down (or up) to what he's aiming at, so a low thing at his feet (a lake
		# alien) is shot at, not over
		var pitch := clampf(atan2(to.y, maxf(flat, 0.6)), -1.1, 1.0)   # (up to the log on the mill wheel, close under it)
		dir = Vector3(sin(facing_) * cos(pitch), sin(pitch) - 0.02, cos(facing_) * cos(pitch))
	else:
		var l := to.length()
		var t := minf(l, range_) / speed
		dir = to / (l / speed)
		dir.y += 0.5 * GRAVITY * t
	return dir.normalized()


## A direction thrown off by up to `spread_` (rad) inside the cone, centre-weighted.
static func scatter(dir: Vector3, spread_: float) -> Vector3:
	if spread_ > 0.0:
		var side := dir.cross(Vector3.UP).normalized()
		dir = dir.rotated(Vector3.UP, _tri() * spread_)
		dir = dir.rotated(side, _tri() * spread_ * 0.6).normalized()
	return dir


static func _tri() -> float:
	return randf() + randf() - 1.0  # -1..1, centre-weighted


## Seconds through the reload: 0 just fired, 1 nocked.
func reload() -> float:
	return 1.0 - cool / cool_max if cool > 0.0 else 1.0


## Takes a blow from `from` (knocked back 5 m/s away from it). Returns true if it killed him. With Second
## Rising a killing blow knocks him down instead (`downed`; the buff is used up): Game sees `downed` start.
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
