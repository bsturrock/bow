extends RefCounted
## The altar's element swap and the powers that go with the elements: HOMING, RICOCHET, REAPER, TRINITY.

const PATH := "res://assets/maps/hallowmere.json"

var b: MapBuilder


func setup() -> void:
	b = MapBuilder.build(MapLayout.load_file(PATH))


## An awake Odditron whose dice give `rolls` in turn (then 0.5).
func _odd(rolls: Array) -> Odditron:
	var o := Odditron.new().setup(b.quest, null)
	var n := [0]
	o.roll = func() -> float:
		n[0] += 1
		return float(rolls[n[0] - 1]) if n[0] <= rolls.size() else 0.5
	o.wake()
	return o


func _offer(o: Odditron, bow: Dictionary) -> Dictionary:
	var altar := Vector3(o.data.front.x, 0, o.data.front.y)
	o.near(altar, "bow", bow).use.call()
	var t := 0.0
	while t < Odditron.TAKE_T + Odditron.WORK_T + 0.2:
		o._process(0.05)
		t += 0.05
	for e: Dictionary in o.events:
		if e.kind == "granted":
			return e
	return {}


func test_element_upgrade() -> String:
	var bow := Bow.create()
	Bow.grant_perk(bow, "rime")
	Bow.grant_perk(bow, "lance")
	var open := Odditron.open_perks(bow)
	if not "rime" in open or "ember" in open:
		return "open: %s" % [open]
	if Odditron.weight("rime", bow) != float(Bow.elements().size()):   # every element's weight
		return "RIME + weighs %.2f" % Odditron.weight("rime", bow)
	var r := 0.0
	while Odditron.pick(open, r, bow) != "rime":
		r += 0.01
	var o := _odd([r + 0.005])
	var e := _offer(o, bow)
	var shown := o.showing()
	o.free()
	if String(e.get("id", "")) != "rime" or not bool(e.get("upgrade", false)) or String(shown.get("text", "")) != "RIME +":
		return "offered %s, shown %s" % [e, shown]
	Bow.grant_perk(bow, "rime")
	if bow.perks != ["rime", "lance", "rime"] or not bow.element_plus or Bow.element_of(bow) != "rime":
		return "after: %s plus %s" % [bow.perks, bow.element_plus]
	Bow.drop_perk(bow, "rime")
	return "" if not bow.element_plus and bow.perks == ["lance"] else "dropped: %s" % [bow.perks]


func test_element_plus_odds() -> String:
	var ef := Effects.new()
	var plain := [ef._major(), ef._any()]
	ef.bow = { "element_plus": true }
	var plus := [ef._major(), ef._any()]
	ef.free()
	return "" if plain == [0.15, 0.4] and plus == [0.25, 0.6] else "odds %s plain, %s plus" % [plain, plus]


func test_trinity_and_splinter_are_one_or_the_other() -> String:
	var bow := Bow.create()
	Bow.grant_perk(bow, "splinter")
	if "trinity" in Odditron.open_perks(bow):
		return "trinity offered with splinter"
	Bow.grant_perk(bow, "trinity")
	return "" if not Bow.has_perk(bow, "splinter") and int(bow.shots) == 1 and bool(bow.converge) else "both: %s" % [bow.perks]


func test_trinity_meets_on_the_mark() -> String:
	var p := Player.new()
	Bow.grant_perk(p.bow, "trinity")
	var ammo := p.ammo
	var shot := p._fire()
	shot.spread = 0.0
	var ar := Arrows.new()
	ar.bounds = Rect2(-500, -500, 1000, 1000)
	var mark := Vector3(0, 1.2, -12)
	ar.volley(Vector3(0, 1.4, 0), Vector3(0, 0, -1), shot, Callable(), mark)
	if ar.flying.size() != 3 or p.ammo != ammo - 1:
		ar.free()
		return "%d arrows for %d" % [ar.flying.size(), ammo - p.ammo]
	var dmg_ok := ar.flying.all(func(a: Dictionary) -> bool: return absf(float(a.dmg) - float(p.bow.dmg) * Bow.CONVERGE_DMG) < 0.01)
	var recover := ar.flying.filter(func(a: Dictionary) -> bool: return a.recoverable).size()
	# out wide first: the middle of the flight is well off the line
	var widest := 0.0
	var closest := INF
	for k in 90:
		ar.update(1.0 / 120.0, null)
		for a: Dictionary in ar.flying:
			widest = maxf(widest, Vector2(a.pos.x, a.pos.y - 1.3).length())
			closest = minf(closest, (a.pos as Vector3).distance_to(mark))
	ar.free()
	if not dmg_ok or recover != 1:
		return "dmg ok %s, recoverable %d" % [dmg_ok, recover]
	return "" if widest > 1.5 and closest < 0.5 else "widest %.2f m, closest to the mark %.2f m" % [widest, closest]


func test_homing_bends_to_a_zombie() -> String:
	var ar := Arrows.new()
	ar.bounds = Rect2(-500, -500, 1000, 1000)
	var target := Vector3(3, 1.2, -12)
	ar.seek = func(pos: Vector3, _dir: Vector3, _ig: Array) -> Variant: return target if pos.z > target.z else null
	var a := ar.fire(Vector3(0, 1.2, 0), Vector3(0, 0, -1), { "speed": 40.0, "power": 0.5, "dmg": 10.0, "homing": true })
	var closest := INF
	for k in 40:
		ar.update(1.0 / 60.0, null)
		closest = minf(closest, (a.pos as Vector3).distance_to(target))
	ar.free()
	return "" if closest < 0.6 else "passed %.2f m off" % closest


func test_ricochet_springs_to_the_next() -> String:
	var ar := Arrows.new()
	ar.bounds = Rect2(-500, -500, 1000, 1000)
	var first := Node.new()
	var hits := [0]
	ar.flesh_ray = func(p0: Vector3, p1: Vector3, ignore: Array) -> Dictionary:
		if ignore.has(first) or p1.z > -5.0:
			return {}
		var t := (p0.z + 5.0) / (p0.z - p1.z)
		return { "target": first, "part": "torso", "mesh": null, "t": t, "point": p0.lerp(p1, t), "normal": Vector3.BACK }
	ar.on_flesh = func(_a: Dictionary, _h: Dictionary, _d: Vector3) -> String:
		hits[0] += 1
		return "stick"
	var next := Vector3(4, 1.2, -6)
	ar.next_target = func(_p: Vector3, ignore: Array) -> Variant: return null if ignore.size() > 1 else next
	var a := ar.fire(Vector3(0, 1.2, 0), Vector3(0, 0, -1), { "speed": 40.0, "power": 0.5, "dmg": 10.0, "ricochet": 2 })
	for k in 20:
		ar.update(1.0 / 60.0, null)
	var still := ar.flying.has(a)
	var heading := (a.vel as Vector3).normalized()
	ar.free()
	first.free()
	if hits[0] != 1 or not still:
		return "hits %d, still flying %s" % [hits[0], still]
	return "" if heading.x > 0.8 and int(a.ricochet) == 1 else "heading %s, left %d" % [heading, a.ricochet]


func test_reaper_and_the_new_powers_carry() -> String:
	var p := Player.new()
	for id: String in ["homing", "ricochet", "reaper"]:
		Bow.grant_perk(p.bow, id)
	var shot := p._fire()
	if not shot.homing or int(shot.ricochet) != Bow.PERKS.ricochet.set.ricochet or not p.bow.reaper:
		return "shot %s" % shot
	p.ammo = 10
	p.reap(3)
	if p.ammo != 13:
		return "reaped to %d" % p.ammo
	p.ammo = int(p.bow.quiver)
	p.reap(2)
	if p.ammo != int(p.bow.quiver):
		return "over the quiver: %d" % p.ammo
	Bow.grant_perk(p.bow, "rift")   # a fourth power for the test: RIFT's battery
	p.cells = 4.0
	p.reap(2)
	return "" if absf(p.cells - 6.0) < 0.01 else "cells %.1f" % p.cells


func test_trinity_follows_a_staggered_one() -> String:
	var root := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(root)
	var part := Node3D.new()
	root.add_child(part)
	part.global_position = Vector3(0, 1.2, -12)
	var ar := Arrows.new()
	root.add_child(ar)
	ar.bounds = Rect2(-500, -500, 1000, 1000)
	var shot := { "speed": 42.0, "power": 0.5, "dmg": 10.0, "converge": true, "spread": 0.0, "range": 11.0 }
	ar.volley(Vector3(0, 1.4, 0), Vector3(0, 0, -1), shot, Callable(), part.global_position, part)
	part.global_position = Vector3(0.8, 1.2, -12.3)   # knocked back as the first lands
	var closest := [INF, INF, INF]
	for k in 90:
		ar.update(1.0 / 120.0, null)
		for i in ar.flying.size():
			closest[i] = minf(closest[i], (ar.flying[i].pos as Vector3).distance_to(part.global_position))
	root.free()
	return "" if closest.max() < 0.3 else "missed it by %s" % [closest]


func test_graviton_wont_go_with_rift_homing_powder() -> String:
	for other: String in ["rift", "homing", "powder"]:
		var bow := Bow.create()
		Bow.grant_perk(bow, other)
		if "graviton" in Odditron.open_perks(bow):
			return "graviton offered with %s" % other
		Bow.grant_perk(bow, "graviton")
		if Bow.has_perk(bow, other) or not bool(bow.wave):
			return "graviton kept %s: %s" % [other, bow.perks]
	var b2 := Bow.create()
	Bow.grant_perk(b2, "graviton")
	for other: String in ["rift", "homing", "powder"]:
		if other in Odditron.open_perks(b2):
			return "%s offered with graviton" % other
	return "" if "ember" in Odditron.open_perks(b2) else "no elements with graviton"


func test_graviton_runs_on_the_battery() -> String:
	var p := Player.new()
	Bow.grant_perk(p.bow, "graviton")
	var ammo := p.ammo
	var shot := p._fire()
	if not shot.get("wave", false) or shot.get("beam", false) or p.ammo != ammo or absf(p.cells - (Bow.CELLS - 1)) > 0.01:
		return "shot %s, ammo %d -> %d, cells %.1f" % [shot.get("wave"), ammo, p.ammo, p.cells]
	return "" if Bow.on_cells(p.bow) == "graviton" else "not on cells"


func test_graviton_wave_goes_through_a_line() -> String:
	var root := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(root)
	var gw := GravWaves.new()
	root.add_child(gw)
	var line: Array = []
	# four in a line, one off to the side out of its path, one behind it
	for at: Vector3 in [Vector3(0, 0, -3), Vector3(0.3, 0, -6), Vector3(-0.5, 0, -9), Vector3(1.0, 0, -12), Vector3(8, 0, -6), Vector3(0, 0, 3)]:
		var z := Zombie.new()
		z.pos = at
		z.alive = true
		z.hp = 1000.0
		z.max_hp = 1000.0
		line.append(z)
	gw.zombies = line
	var w := gw.fire(Vector3(0, 1.4, 0), Vector3(0, 0, -1), { "dmg": 50.0, "power": 0.9 })
	for k in 120:
		gw.update(1.0 / 60.0)
	var hit := line.map(func(z: Zombie) -> bool: return w.hit.has(z))
	var gone := gw.flying.is_empty()
	root.free()
	for z: Zombie in line:
		z.free()
	return "" if hit == [true, true, true, true, false, false] and gone else "hit %s, done %s" % [hit, gone]


func test_graviton_weakens_and_slows_with_distance() -> String:
	if absf(GravWaves.strength(0.0) - 1.0) > 0.01 or absf(GravWaves.strength(GravWaves.RANGE) - GravWaves.FAR) > 0.01:
		return "strength %.2f .. %.2f" % [GravWaves.strength(0.0), GravWaves.strength(GravWaves.RANGE)]
	if GravWaves.speed_at(GravWaves.RANGE) >= GravWaves.speed_at(0.0) * 0.5:
		return "no slower far out"
	var gw := GravWaves.new()
	var w := gw.fire(Vector3.ZERO, Vector3(0, 0, -1), { "dmg": 50.0 })
	var t := 0.0
	while not gw.flying.is_empty() and t < 5.0:
		gw.update(1.0 / 60.0)
		t += 1.0 / 60.0
	gw.free()
	# a constant SPEED would take RANGE / SPEED s; slowing, it takes longer, but it still ends
	return "" if t > GravWaves.RANGE / GravWaves.SPEED * 1.3 and t < 5.0 else "took %.2f s" % t


func test_graviton_breaks_on_a_wall() -> String:
	var root := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(root)
	var gw := GravWaves.new()
	root.add_child(gw)
	gw.grid = WorldGrid.new([{ "type": "box", "min": [-4.0, -6.0], "max": [4.0, -5.6], "h": 3.0, "kind": "building" }])
	var near := Zombie.new()
	near.pos = Vector3(0, 0, -3)
	var far := Zombie.new()
	far.pos = Vector3(0, 0, -9)   # behind the wall
	for z: Zombie in [near, far]:
		z.alive = true
		z.hp = 1000.0
		z.max_hp = 1000.0
	gw.zombies = [near, far]
	var w := gw.fire(Vector3.ZERO, Vector3(0, 0, -1), { "dmg": 50.0 })
	for k in 120:
		gw.update(1.0 / 60.0)
	var hit := [w.hit.has(near), w.hit.has(far)]
	var gone := gw.flying.is_empty()
	var stopped := float(w.d)
	root.free()
	near.free()
	far.free()
	return "" if hit == [true, false] and gone and stopped < 6.0 else "hit %s, gone %s, stopped at %.1f m" % [hit, gone, stopped]


## THE GAMBLER: arrow headshot kills in a row x1, x2, x3... to the cap; a body kill loses the streak; without it, nothing.
func test_gambler_streak() -> String:
	var c := Combat.new()
	var got: Array = []
	for head: bool in [true, true, true, true, true, true, false, true]:
		got.append(c.gamble(head))
	if got != [1, 2, 3, 4, 5, 5, 1, 1]:
		return "multipliers %s" % [got]
	# the shrine's buff, not a bow perk: it sets the bow he shoots
	var pl := Player.new()
	Buffs.grant(pl, "gambler")
	var on := bool(pl.bow.gambler)
	Buffs.take(pl, "gambler")
	return "" if on and not pl.bow.gambler and not Bow.PERKS.has("gambler") else "the buff doesn't set it"


func test_plus_powers_need_the_power_first() -> String:
	var b := Bow.create()
	var open := Odditron.open_perks(b)
	if not open.has("splinter") or not open.has("barrage") or Bow.can_upgrade(b, "splinter"):
		return "fresh: %s" % [open]
	Bow.grant_perk(b, "splinter")
	if int(b.shots) != 3 or not Bow.can_upgrade(b, "splinter") or not Odditron.open_perks(b).has("splinter"):
		return "splintershot: %d shots" % int(b.shots)
	Bow.grant_perk(b, "splinter")
	if int(b.shots) != 5 or Bow.can_upgrade(b, "splinter"):
		return "splintershot +: %d shots" % int(b.shots)
	var t := Bow.create()
	Bow.grant_perk(t, "trinity")
	Bow.grant_perk(t, "trinity")
	if int(t.converge_n) != 5:
		return "trinity +: %d" % int(t.converge_n)
	var r := Bow.create()
	Bow.grant_perk(r, "barrage")
	if int(r.barrage) != 3 or float(r.cooldown) != Bow.BARRAGE_CD:
		return "barrage: %d, %.2f s" % [int(r.barrage), float(r.cooldown)]
	Bow.grant_perk(r, "barrage")
	if int(r.barrage) != 5:
		return "barrage +: %d" % int(r.barrage)
	for k in Bow.MAX_RANK:
		Bow.buy(r, "speed")
	return "" if absf(float(r.cooldown) - Bow.BARRAGE_CD * 0.7) < 0.01 else "barrage at full Shoot speed: %.2f s" % float(r.cooldown)


func test_trailblazer_needs_an_element() -> String:
	var b := Bow.create()
	if Odditron.open_perks(b).has("trailblazer"):
		return "offered with no element"
	Bow.grant_perk(b, "void")
	return "" if Odditron.open_perks(b).has("trailblazer") else "not offered with VOID"


func test_barrage_looses_a_volley_on_one_arrow() -> String:
	var p := Player.new()
	p.bow = Bow.create()
	Bow.grant_perk(p.bow, "barrage")
	Bow.grant_perk(p.bow, "barrage")
	p.ammo = 10
	var shots := 0
	var grid := WorldGrid.new([])
	for k in 90:   # a second and a half: one volley (the next is BARRAGE_CD away)
		var s: Dictionary = p.update(1.0 / 60.0, { "fire_down": k == 0, "fire_pressed": k == 0 }, grid)
		if not s.is_empty():
			shots += 1
	return "" if shots == 5 and p.ammo == 9 else "%d arrows for %d spent" % [shots, 10 - p.ammo]


func test_overload_every_fifth() -> String:
	var p := Player.new()
	p.bow = Bow.create()
	Bow.grant_perk(p.bow, "overload")
	var got: Array = []
	for k in 10:
		got.append(p._fire().get("overload", false))
	return "" if got == [false, false, false, false, true, false, false, false, false, true] else "%s" % [got]


func test_deadeye_grows_with_distance() -> String:
	var a := { "deadeye": true, "origin": Vector3.ZERO }
	var near := Combat.deadeye(a, Vector3(3, 1, 0))
	var mid := Combat.deadeye(a, Vector3(14, 1, 0))
	var far := Combat.deadeye(a, Vector3(40, 1, 0))
	return "" if near == 1.0 and mid > 1.4 and mid < 2.0 and far == Bow.DEADEYE_MAX else "%.2f %.2f %.2f" % [near, mid, far]


func test_barrage_with_graviton_looses_waves_on_one_cell() -> String:
	var p := Player.new()
	p.bow = Bow.create()
	Bow.grant_perk(p.bow, "graviton")
	Bow.grant_perk(p.bow, "barrage")
	var grid := WorldGrid.new([])
	var waves := 0
	for k in 90:
		var s: Dictionary = p.update(1.0 / 60.0, { "fire_down": k == 0, "fire_pressed": k == 0 }, grid)
		if s.get("wave", false):
			waves += 1
	return "" if waves == 3 and absf(p.cells - (float(Bow.CELLS) - 1.0)) < 0.01 + 1.5 / Bow.CELL_T else "%d waves, cells %.2f" % [waves, p.cells]


func test_barrage_with_trinity_and_splintershot() -> String:
	for pk: String in ["trinity", "splinter"]:
		var p := Player.new()
		p.bow = Bow.create()
		Bow.grant_perk(p.bow, pk)
		Bow.grant_perk(p.bow, "barrage")
		p.ammo = 10
		var grid := WorldGrid.new([])
		var got := 0
		for k in 90:
			var s: Dictionary = p.update(1.0 / 60.0, { "fire_down": k == 0, "fire_pressed": k == 0 }, grid)
			if not s.is_empty() and (bool(s.get("converge", false)) if pk == "trinity" else int(s.get("shots", 1)) == 3):
				got += 1
		if got != 3 or p.ammo != 9:
			return "%s: %d releases for %d arrows" % [pk, got, 10 - p.ammo]
	return ""


## BARRAGE + OVERLOAD: a volley is one release; the fifth volley comes all charged.
func test_overload_counts_barrage_volleys() -> String:
	var p := Player.new()
	p.bow = Bow.create()
	Bow.grant_perk(p.bow, "barrage")
	Bow.grant_perk(p.bow, "overload")
	p.infinite_ammo = true
	var grid := WorldGrid.new([])
	var volleys: Array = []
	var k := 0
	while volleys.size() < 5 and k < 2000:
		var s: Dictionary = p.update(1.0 / 60.0, { "fire_down": true, "fire_pressed": true }, grid)
		if not s.is_empty():
			if p.volley_left == int(p.bow.barrage) - 1:
				volleys.append([])
			volleys[-1].append(bool(s.get("overload", false)))
		k += 1
	if volleys.size() < 5:
		return "%d volleys" % volleys.size()
	for i in 5:
		var want := i == 4
		for o: bool in volleys[i]:
			if o != want:
				return "volley %d: %s" % [i + 1, volleys[i]]
	return ""


## The nocked arrow's power glow copies the arrow, never OVERLOAD's orb hung on it (copied at a rebuild, the orb
## glowed on every arrow after).
func test_the_arrow_glow_leaves_the_orb_out() -> String:
	var nocked := MeshInstance3D.new()
	nocked.mesh = BoxMesh.new()
	var orb := Node3D.new()
	nocked.add_child(orb)
	var ball := MeshInstance3D.new()
	ball.mesh = SphereMesh.new()
	orb.add_child(ball)
	BowAura.glow_over(nocked, [Color.WHITE])
	var g := nocked.get_node_or_null("PowerGlow")
	var n := g.get_child_count() if g else -1
	nocked.free()
	return "" if n == 1 else "%d glow copies on the nocked arrow" % n
