extends RefCounted
## Horde: wave numbers, where zombies come up, the alive cap, wave end / break / N, recycling.

const DT := 1.0 / 30.0

var looks: Array = []
var defs: Array = []
var clips: ZombieClips


func setup() -> void:
	looks = Zombie.load_looks(null)
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/slice/meta.json"))
	defs = meta.zombie.parts
	clips = ZombieClips.load_file()


func teardown() -> void:
	for l: Node in looks:
		if is_instance_valid(l):
			l.free()
	looks.clear()


func _box(x0: float, z0: float, x1: float, z1: float) -> Dictionary:
	return { "type": "box", "min": [x0, z0], "max": [x1, z1], "h": 2.5, "kind": "building" }


## A sealed 6 x 6 room around (30, 30): walkable inside, no way in.
func _room() -> Array:
	return [_box(27, 27, 33, 27.4), _box(27, 32.6, 33, 33), _box(27, 27, 27.4, 33), _box(32.6, 27, 33, 33)]


func _horde(spawns: Array, cols := []) -> Horde:
	var g := WorldGrid.new(cols)
	g.bounds = Rect2(-60, -60, 120, 120)
	var h := Horde.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(h)
	h.setup(g, spawns, looks.map(func(l: Node3D) -> Node3D: return l.duplicate()), defs, clips)
	return h


func _ctx(pl: Player) -> Dictionary:
	return { "player": pl, "grid": null, "hurt_player": func(_d: float, _z: Zombie) -> void: pass }


func _run(h: Horde, pl: Player, secs: float) -> void:
	var ctx := _ctx(pl)
	ctx.grid = h.grid
	for i in int(round(secs / DT)):
		h.update(DT, ctx)


func test_wave_numbers() -> String:
	var counts := []
	for r in range(1, 8):
		counts.append(Horde.wave_count(r))
	if counts != [6, 8, 13, 18, 24, 29, 34] or Horde.wave_count(10) != 31 or Horde.wave_count(18) != 42 or Horde.wave_count(30) != Horde.CAP:
		return "counts %s" % [counts]
	if Horde.wave_hp(1) != 60.0 or Horde.wave_hp(2) != 66.0 or Horde.base_hp(10) != 114.0:
		return "hp %s %s %s" % [Horde.wave_hp(1), Horde.wave_hp(2), Horde.base_hp(10)]
	if absf(Horde.base_hp(12) - 114.0 * 1.13 * 1.13) > 1e-3:
		return "hp 12 %s" % Horde.base_hp(12)
	# fewer, tougher: from wave 8 a wave's whole health is as it was (to rounding), each zombie holding more
	for r in [7, 10, 15, 20, 30]:
		var was := Horde.raw_count(r) * Horde.base_hp(r)
		var now := Horde.wave_count(r) * Horde.wave_hp(r)
		if absf(now - was) > was * 0.001:
			return "wave %d: %.0f health in all, was %.0f" % [r, now, was]
	if Horde.max_alive(1) != 7 or Horde.max_alive(10) != 16 or Horde.max_alive(14) != 24 or Horde.max_alive(30) != 24:
		return "max alive %d %d %d" % [Horde.max_alive(1), Horde.max_alive(10), Horde.max_alive(14)]
	if not is_equal_approx(Horde.spawn_gap(1), 2.14) or not is_equal_approx(Horde.spawn_gap(10), 1.6) or Horde.spawn_gap(25) != 0.5:
		return "gap %s %s %s" % [Horde.spawn_gap(1), Horde.spawn_gap(10), Horde.spawn_gap(25)]
	return ""


func test_walkers_only_at_first() -> String:
	for i in 60:
		if Horde.pick_variant(1) != "walker" or Horde.pick_variant(2) != "walker":
			return "not a walker in round 1-2"
	# the easy waves (to 10): walkers and a few joggers, no sprinters, brutes, hulks or knights; all of them by 17
	for r in range(1, Horde.EASY + 1):
		for i in 200:
			var v := Horde.pick_variant(r)
			if v in ["runner", "brute", "hulk", "knight"]:
				return "a %s in wave %d" % [v, r]
	var seen := {}
	for i in 800:
		seen[Horde.pick_variant(17)] = true
	return "" if seen.size() == 6 else "round 17 mix %s" % [seen.keys()]


## The easy waves: the plain bow kills in three torso shots at most, a damage rank in two, three ranks in
## one.
func test_shots_to_kill_up_to_wave_10() -> String:
	var most := { 0: 3, 1: 2, 2: 2, 3: 1 }
	for ranks: int in most:
		var b := Bow.create()
		for i in ranks:
			Bow.buy(b, "damage")
		for r in range(1, Horde.EASY + 1):
			var shots := ceili(Horde.wave_hp(r) / (float(b.dmg) * Combat.mult("torso")))
			if shots > int(most[ranks]):
				return "%d damage rank(s), wave %d: %d torso shots" % [ranks, r, shots]
	return ""


func test_spawns_in_range_and_reachable() -> String:
	# 5 m (too close), 20 and 30 m (fine), 55 m (too far), 20 m but sealed in a room
	var spawns := [[5, 0, "v"], [20, 0, "v"], [0, -30, "v"], [55, 0, "v"], [30, 30, "v"]]
	var h := _horde(spawns, _room())
	var pl := Player.new()
	h.nav.update(0, 0)
	var at := {}
	for i in 40:
		var z := h.spawn("walker", 90.0, pl.pos)
		if z:
			at[Vector2(roundf(z.pos.x / 5.0) * 5.0, roundf(z.pos.z / 5.0) * 5.0)] = true
			h.zombies.erase(z)
			z.queue_free()
	h.queue_free()
	var want := { Vector2(20, 0): true, Vector2(0, -30): true }
	return "" if at.keys().size() == 2 and at.has(Vector2(20, 0)) and at.has(Vector2(0, -30)) else "spawned at %s, want %s" % [at.keys(), want.keys()]


func test_no_double_spawn_on_one_point() -> String:
	var h := _horde([[20, 0, "v"]])
	var pl := Player.new()
	h.nav.update(0, 0)
	var a := h.spawn("walker", 90.0, pl.pos)
	var b := h.spawn("walker", 90.0, pl.pos)
	h.queue_free()
	return "" if a != null and b == null else "second zombie came up on top of the first"


func test_first_wave_after_eight_seconds() -> String:
	var h := _horde([[20, 0, "v"]])
	var pl := Player.new()
	_run(h, pl, 7.9)
	var early := h.state
	_run(h, pl, 0.2)
	var out := ""
	if early != "break":
		out = "started early"
	elif h.state != "active" or h.round != 1 or h.to_spawn != 6:
		out = "state %s round %d to_spawn %d" % [h.state, h.round, h.to_spawn]
	h.queue_free()
	return out


func test_alive_cap() -> String:
	var spawns: Array = []
	for i in 24:
		var a := TAU * i / 24.0
		spawns.append([sin(a) * 30.0, cos(a) * 30.0, "v"])
	var h := _horde(spawns)
	var pl := Player.new()
	h.start_wave(1)
	h.to_spawn = 30
	var most := 0
	var ctx := _ctx(pl)
	ctx.grid = h.grid
	for i in int(32.0 / DT):
		h.update(DT, ctx)
		most = maxi(most, h.alive_count())
	h.queue_free()
	return "" if most == Horde.max_alive(1) else "most alive %d" % most


func test_wave_end_break_and_call_next() -> String:
	var h := _horde([[20, 0, "v"]])
	var pl := Player.new()
	h.start_wave(1)
	h.to_spawn = 0
	_run(h, pl, DT)
	var out := ""
	if h.state != "break" or absf(h.timer - Horde.BREAK) > 0.01:
		out = "state %s timer %.2f" % [h.state, h.timer]
	elif not h.events.any(func(e: Dictionary) -> bool: return e.kind == "wave_end"):
		out = "no wave_end event"
	elif not h.call_next():
		out = "N refused"
	else:
		_run(h, pl, DT * 2.0)
		if h.state != "active" or h.round != 2 or h.to_spawn != Horde.wave_count(2):
			out = "after N: state %s round %d to_spawn %d" % [h.state, h.round, h.to_spawn]
	h.queue_free()
	return out


func test_wave_waits_for_the_living() -> String:
	var h := _horde([[20, 0, "v"]])
	var pl := Player.new()
	h.start_wave(1)
	h.to_spawn = 0
	var z := h.spawn_at("walker", Vector3(0, 0, 15), 90.0, false)
	_run(h, pl, DT)
	if h.state != "active":
		return "ended with one still walking"
	z.die(Vector3.FORWARD, 0.5)
	_run(h, pl, DT)
	var st := h.state
	h.queue_free()
	return "" if st == "break" else "didn't end once it died"


func test_lost_zombie_recycled() -> String:
	var h := _horde([[20, 0, "v"]], _room())
	var pl := Player.new()
	h.start_wave(1)
	h.to_spawn = 0
	var z := h.spawn_at("walker", Vector3(30, 0, 30), 90.0, false)  # shut in, no path to the hunter
	_run(h, pl, 7.5)
	var kept := h.zombies.has(z)
	_run(h, pl, 1.0)
	var out := ""
	if not kept:
		out = "recycled too soon"
	elif h.zombies.has(z):
		out = "still there"
	elif h.to_spawn + h.zombies.size() != 1:
		out = "not put back in the pot: to_spawn %d zombies %d" % [h.to_spawn, h.zombies.size()]
	h.queue_free()
	return out


## The lake round: the night wave is lake aliens, fewer; one bounds out of the water onto the shore, runs
## at him on all fours, leaps, bites, and an arrow through it finds its body.
func test_lake_aliens() -> String:
	var night := 0
	for r in range(1, 9):
		if Horde.lake_round(r):
			night = r
	var aliens := 0
	for k in 400:
		if Horde.pick_variant(night) == "lurker":
			aliens += 1
	if night == 0 or Horde.round_count(night) >= Horde.wave_count(night) or aliens > 0:
		return "the night wave isn't the lake's: wave %d, %d of %d, %d/400 aliens" % [night, Horde.round_count(night), Horde.wave_count(night), aliens]
	var h := _horde([])
	h.set_lake([[-20.0, -10.0, -10.0, 10.0]])
	if h.lake_spots.is_empty():
		h.free()
		return "no shore spots"
	var pl := Player.new()
	pl.pos = Vector3(4, 0, 0)
	var z := h.spawn("lurker", 60.0, pl.pos)
	if z == null or not z.quad or z.emerge_t < 0.0:
		h.free()
		return "didn't come out of the water: %s" % [z]
	var start: Vector3 = z.emerge.from
	var hurt := [0.0]
	var ctx := { "player": pl, "grid": h.grid, "hurt_player": func(d: float, _z: Zombie) -> void: hurt[0] += d }
	var landed := false
	var leapt := false
	var err0 := ""
	for i in 300:
		ctx.nav = h.nav
		ctx.others = h.zombies
		z.update(DT, ctx)
		if not landed and z.emerge_t < 0.0:
			landed = true
			if Vector2(z.pos.x, z.pos.z).distance_to(Vector2(start.x, start.z)) < 2.0:
				err0 = "it didn't get out of the water"
		if z.leap_t >= 0.0:
			leapt = true
	var err := err0
	if err != "":
		pass
	elif not landed:
		err = "never landed"
	elif not leapt:
		err = "never leapt (dist %.1f)" % z.dist
	elif hurt[0] <= 0.0:
		err = "never bit"
	else:
		var head := z.mesh_of("torso").global_position
		var hit := z.ray(head + Vector3(0, 2, 0), head - Vector3(0, 2, 0))
		if hit.is_empty():
			err = "an arrow straight down through it found nothing"
	h.free()
	return err


## A workbench rank or the Odditron's gift fills him up again.
func test_refill() -> String:
	var p := Player.new()
	p.ammo = 3
	p.cells = 0.5
	p.refill()
	return "" if p.ammo == int(p.bow.quiver) and p.cells == float(Bow.CELLS) else "ammo %d, cells %.1f" % [p.ammo, p.cells]


## The gaoler: only the round after his bell is rung; with the cog still on him he rises first, on his beat
## (not the spawn nearer the hunter), dressed (lantern lit, keys); not once it's off him, not twice at once.
func test_gaoler_walks_only_when_called() -> String:
	var h := _horde([[15, 0, "v"], [-30, 0, "v"]])
	h.gaoler_beat = { "beat": Vector2(-30, 0), "r": 6.0 }
	h.gaoler_wanted = true
	var pl := Player.new()
	var out := ""
	var walked: Array = []
	for r in range(1, 7):
		h.start_wave(r)
		walked.append(h.gaoler_due())
	if walked.has(true):
		out = "never called, and he walks: %s" % [walked]
	h.gaoler_called = true   # the bell
	h.start_wave(7)
	if out == "" and not h.gaoler_due():
		out = "called and not due"
	h.spawn_t = 0.0
	_run(h, pl, DT)
	var g := h.gaoler
	if out == "" and (g == null or g.variant != "gaoler" or Vector2(g.pos.x, g.pos.z).distance_to(Vector2(-30, 0)) > 1.0):
		out = "not on his beat: %s" % (g.pos if g else "none")
	if out == "" and (g.find_child("Gaoler_light", true, false) == null or g.find_child("Gaoler_jerkin", true, false) == null):
		out = "not dressed"
	if out == "" and h.gaoler_due():
		out = "due while he's up"
	if out == "":
		h.gaoler_wanted = false
		g.alive = false
		if h.gaoler_due():
			out = "due once the cog's off him"
	h.queue_free()
	return out


## The gaoler doesn't hunt: he walks his beat's points, not toward the hunter; he never hurts him even stood
## beside him; the wave's count leaves him out and ends without him; and at its end, still up, he sinks away
## and is gone.
func test_gaoler_walks_his_beat_and_fades() -> String:
	var h := _horde([[15, 0, "v"], [-30, 0, "v"]])
	h.gaoler_beat = { "beat": Vector2(-30, 0), "r": 6.0, "patrol": [Vector2(-30, 10), Vector2(-20, 10)] }
	h.gaoler_wanted = true
	h.gaoler_called = true
	var pl := Player.new()
	pl.pos = Vector3(15, 0, 0)
	var hits := [0]
	var ctx := _ctx(pl)
	ctx.grid = h.grid
	ctx.hurt_player = func(_d: float, _z: Zombie) -> void: hits[0] += 1
	h.start_wave(3)
	h.to_spawn = 0   # nobody but him
	var out := ""
	for i in 3:
		h.update(DT, ctx)
	var g := h.gaoler
	if g == null:
		h.queue_free()
		return "he didn't rise"
	if h.alive_count() != 0 or h.left() != 0:
		out = "counted in the wave: %d left" % h.left()
	g.rise = 0.0
	# the wave's over without him: he's fading
	if out == "" and (h.state != "break" or g.fade_t < 0.0):
		out = "wave %s, fade %.2f" % [h.state, g.fade_t]
	g.fade_t = -1.0   # (hold him up to watch him walk)
	h.state = "active"
	h.to_spawn = 1
	h.spawn_t = 999.0
	for i in int(8.0 / DT):
		h.update(DT, ctx)
	var at := Vector2(g.pos.x, g.pos.z)
	if out == "" and at.distance_to(Vector2(-30, 10)) > 2.0 and at.distance_to(Vector2(-20, 10)) > 2.0 and at.y < 4.0:
		out = "not walking his beat: at %s" % at
	pl.pos = g.pos + Vector3(0.8, 0, 0)
	for i in int(3.0 / DT):
		h.update(DT, ctx)
	if out == "" and hits[0] > 0:
		out = "he swung at the hunter"
	if out == "":
		g.fade_out()
		for i in int((Zombie.FADE_T + 0.5) / DT):
			h.update(DT, ctx)
		if is_instance_valid(g) and h.zombies.has(g):
			out = "faded but still here"
	h.queue_free()
	return out


## Killed, the gaoler says where: Horde's gaoler_killed, even shot down as he sinks away at a round's end;
## sunk, no such word.
func test_gaoler_killed_says_where() -> String:
	var out := ""
	for sinking: bool in [false, true]:
		var h := _horde([[15, 0, "v"], [-30, 0, "v"]])
		h.gaoler_beat = { "beat": Vector2(-30, 0), "r": 6.0 }
		h.gaoler_wanted = true
		h.gaoler_called = true
		var pl := Player.new()
		h.start_wave(3)
		h.spawn_t = 999.0
		_run(h, pl, DT)
		var g := h.gaoler
		if g == null:
			h.queue_free()
			return "he didn't rise"
		g.rise = 0.0
		if sinking:
			g.fade_out()
		h.events.clear()
		g.alive = false
		_run(h, pl, DT)
		var killed := h.events.filter(func(e: Dictionary) -> bool: return e.kind == "gaoler_killed")
		if killed.size() != 1 or (killed[0].at as Vector3).distance_to(g.pos) > 0.01:
			out = "sinking %s: %s" % [sinking, h.events]
		elif h.gaoler != null:
			out = "still his after he's down"
		h.queue_free()
		if out != "":
			return out
	return ""


## Out of a lair (MapBuilder.lairs): up a trail it walks out standing, out of a grave it claws up; either way Game
## hears where and what (a "lair" event) for its cue.
func test_lairs_say_how_they_come() -> String:
	var err := ""
	for lair: String in ["trail", "grave"]:
		var h := _horde([[20, 0, "g", lair]])
		var pl := Player.new()
		h.nav.update(0, 0)
		var z := h.spawn("walker", 90.0, pl.pos)
		var ev: Array = h.events.filter(func(e: Dictionary) -> bool: return e.kind == "lair")
		if z == null:
			err = "nothing out of the %s" % lair
		elif (z.rise > 0.0) != (lair == "grave"):
			err = "out of the %s: rising %.2f" % [lair, z.rise]
		elif ev.size() != 1 or String(ev[0].lair) != lair:
			err = "the %s's events: %s" % [lair, h.events]
		h.queue_free()
		if err != "":
			break
	return err


## A resident (the smith upstairs at the inn) is no part of the waves: not counted, so a wave can end with him up;
## dormant (the hunter out of his building), he stands where he is.
func test_a_resident_keeps_out_of_the_waves() -> String:
	var h := _horde([[20, 0, "v"]])
	var pl := Player.new()
	h.nav.update(0, 0)
	var z := h.spawn_at("brute", Vector3(5, 0, 5), 300.0, false, Vector3.ZERO)
	z.resident = "H"
	z.dormant = true
	var err := ""
	if h.alive_count() != 0:
		err = "counted: %d" % h.alive_count()
	else:
		var was := z.pos
		var ctx := _ctx(pl)
		ctx.grid = h.grid
		ctx.nav = h.nav
		ctx.others = h.zombies
		for i in 60:
			z.update(DT, ctx)
		if z.pos.distance_to(was) > 0.01:
			err = "dormant, it walked %.2f m" % z.pos.distance_to(was)
	h.queue_free()
	return err


## The wave's last zombie, left alone: after LONE_RUN s it runs faster than it walked; after LONE_END s it sinks
## away and the wave ends.
func test_the_last_one_runs_then_the_wave_ends() -> String:
	var h := _horde([[20, 0, "v"]])
	var pl := Player.new()
	h.start_wave(1)
	h.to_spawn = 0
	h.nav.update(0, 0)
	var z := h.spawn_at("walker", Vector3(20, 0, 0), 60.0, false, Vector3.ZERO)
	var walk := z.speed
	var err := ""
	_run(h, pl, Horde.LONE_RUN - 1.0)
	if not is_equal_approx(z.speed, walk):
		err = "running early: %.2f" % z.speed
	else:
		_run(h, pl, 12.0)
		if z.speed < walk * 1.6:
			err = "after %.0f s alone, pace x%.2f" % [Horde.LONE_RUN + 11.0, z.speed / walk]
		else:
			_run(h, pl, Horde.LONE_END - Horde.LONE_RUN - 8.0)
			if h.state != "break":
				err = "after %.0f s alone the wave's still %s (%d up)" % [Horde.LONE_END + 3.0, h.state, h.alive_count()]
	h.queue_free()
	return err


## A dead zombie's eyes go out: the model's own red ones and any lit ones grey, the halos gone.
func test_dead_eyes_go_grey() -> String:
	var h := _horde([[20, 0, "v"]])
	var z := h.spawn_at("walker", Vector3(5, 0, 5), 60.0, false, Vector3.ZERO)
	z.light_eyes(Color("#ff3020"))
	var lit: Array = z.eyes.duplicate()
	var own: Array = []
	for c: Node in z.mesh_of("head").find_children("*", "MeshInstance3D", true, false):
		var src: Material = (c as MeshInstance3D).mesh.surface_get_material(0)
		if src and Zombie.EYE_MATS.has(src.resource_name):
			own.append(c)
	z.die(Vector3.ZERO, 0.0)
	var err := "" if not own.is_empty() else "no eyes found on the model"
	for e: Variant in lit + own:
		if not is_instance_valid(e):
			continue
		var mi := e as MeshInstance3D
		if mi.mesh is QuadMesh and mi.visible:
			err = "a halo still glows"
		elif not (mi.mesh is QuadMesh) and mi.material_override != Zombie._dead_eye:
			err = "an eye still red"
	h.queue_free()
	return err