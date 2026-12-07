extends RefCounted
## Anselm's laboratory beyond the sealed door and Brother Edmund (Lab, LabDress, Edmund; spec
## docs/superpowers/specs/2026-12-06-edmund-lab-design.md): the door, his three things, the pylons, the cage, the
## arena, the boss and how he's hurt.

const PATH := "res://assets/maps/hallowmere.json"
const DT := 1.0 / 30.0

var b: MapBuilder
var looks: Array = []
var defs: Array = []
var clips: ZombieClips


func setup() -> void:
	b = MapBuilder.build(MapLayout.load_file(PATH))
	looks = Zombie.load_looks(null)
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/slice/meta.json"))
	defs = meta.zombie.parts
	clips = ZombieClips.load_file()


func teardown() -> void:
	for l: Node in looks:
		if is_instance_valid(l):
			l.free()


func _world() -> Array:   # [grid, gates]
	var grid := WorldGrid.new(b.colliders.duplicate())
	grid.bounds = b.layout.bounds()
	var gates := Gates.new()
	gates.setup(b.gates, grid, false)
	return [grid, gates]


func _lab(gates: Gates) -> Lab:
	var lab := Lab.new().setup(b.quest, gates, null, null)
	(Engine.get_main_loop() as SceneTree).root.add_child(lab)
	return lab


## Whether a body (r 0.3) can walk from `a` to `b` (0.25 m steps, within `far` of `b`).
static func _walk(grid: WorldGrid, a: Vector2, b_: Vector2, far := 30.0) -> bool:
	var step := 0.25
	var seen := { Vector2i(roundi(a.x / step), roundi(a.y / step)): true }
	var todo: Array = [a]
	while not todo.is_empty():
		var p: Vector2 = todo.pop_back()
		if p.distance_to(b_) < 0.35:
			return true
		for d: Vector2 in [Vector2(step, 0), Vector2(-step, 0), Vector2(0, step), Vector2(0, -step)]:
			var q := p + d
			var key := Vector2i(roundi(q.x / step), roundi(q.y / step))
			if seen.has(key) or q.distance_to(b_) > far or not grid.is_clear(q.x, q.y, 0.3):
				continue
			seen[key] = true
			todo.append(q)
	return false


func test_the_lab_lies_beyond_the_sealed_door() -> String:
	var lab: Dictionary = b.quest.get("lab", {})
	if lab.is_empty() or not b.layout.buildings.has("X"):
		return "no laboratory"
	var w := _world()
	var grid: WorldGrid = w[0]
	var gates: Gates = w[1]
	var ante := Vector2(19.0, 146.0)
	var inside := Vector2(10.0, 146.0)
	if b.layout.area_at(ante.x, ante.y) != "U" or b.layout.area_at(inside.x, inside.y) != "X":
		return "the antechamber '%s', the lab '%s'" % [b.layout.area_at(ante.x, ante.y), b.layout.area_at(inside.x, inside.y)]
	var err := ""
	if _walk(grid, ante, inside):
		err = "walked into the lab with the door shut"
	else:
		for g: Dictionary in gates.list:
			if int(g.id) == MapBuilder.LAB_DOOR:
				gates.open(g)
		if not _walk(grid, ante, inside):
			err = "can't walk into the lab with the door open"
	gates.free()
	return err


## Nothing on the lab's floor stands outside its walls, nor anything of it up in the world above.
func test_underground_out_of_sight() -> String:
	var r: Rect2 = b.layout.buildings["X"].rect
	var off: Vector2 = MapLayout._v2(b.layout.data.lift.under)
	var up := r.get_center() - off
	if b.layout.area_at(up.x, up.y) in ["U", "D", "H", "P"]:
		return "the lab's under another underground room"
	for k: String in ["U", "D", "H", "P"]:
		if (b.layout.buildings[k].rect as Rect2).grow(-0.01).intersects(r.grow(-0.01)):
			return "the lab overlaps %s" % k
	return ""


func test_the_door_opens_only_with_the_lock_and_the_power() -> String:
	var w := _world()
	var gates: Gates = w[1]
	var lab := _lab(gates)
	var at: Vector3 = lab.data.door_at + Vector3(1.2, 0, 0)
	var err := ""
	for c: Array in [[false, false], [true, false], [false, true]]:
		lab.solved = c[0]
		lab.powered = c[1]
		if not lab.near(at).is_empty():
			err = "the door offered with solved %s, powered %s" % c
	lab.solved = true
	lab.powered = true
	var q := lab.near(at)
	if err == "" and String(q.get("prompt", "")) != "OPEN THE DOOR":
		err = "the door: %s" % [q]
	elif err == "":
		(q.use as Callable).call()
		var open := gates.list.filter(func(g: Dictionary) -> bool: return int(g.id) == MapBuilder.LAB_DOOR and g.open)
		if lab.state != "open" or open.is_empty():
			err = "not opened (%s)" % lab.state
	lab.free()
	gates.free()
	return err


## The ale (the inn's brewhouse) and the key (Anselm's study, the chapel's Lady chapel) each have somewhere to stand.
func test_his_things_can_be_reached() -> String:
	var w := _world()
	var grid: WorldGrid = w[0]
	var items: Dictionary = b.quest.lab.items
	var homes := { "stout": "D", "key": "C" }
	for id: String in ["stout", "key"]:
		if not items.has(id):
			return "no %s" % id
		var r: Array = items[id].rect
		var at: Vector3 = items[id].at
		if b.layout.area_at(at.x, at.z) != homes[id]:
			return "the %s lies in '%s'" % [id, b.layout.area_at(at.x, at.z)]
		var found := false
		for k in 48:
			var a := TAU * k / 48.0
			for d: float in [0.5, 0.8, 1.1]:
				var p := Vector3(at.x + cos(a) * (d + 0.4), 0, at.z + sin(a) * (d + 0.4))
				if grid.is_clear(p.x, p.z, 0.3) and Quests._to_rect(r, p) < Lab.REACH and b.layout.area_at(p.x, p.z) == homes[id]:
					found = true
		if not found:
			return "nowhere to stand by the %s" % id
	w[1].free()
	return ""


## The ale steadies him; the live bars bite till the switch is thrown; the key opens the cage; out, the pylons
## (dark till then) wake on him.
func test_the_ale_the_switch_the_key() -> String:
	var w := _world()
	var gates: Gates = w[1]
	var lab := _lab(gates)
	lab.solved = true
	lab.powered = true
	lab.open_door()
	var inside: Vector3 = lab.data.cage + Vector3(2.4, 0, 2.6)
	lab.update(DT, inside)
	var err := ""
	if lab.state != "asking" or lab.fed() != 0:
		err = "walked in: %s, %d pylons lit" % [lab.state, lab.fed()]
	lab.take("stout")
	var q := lab.near(inside)
	if err == "" and String(q.get("prompt", "")) != "GIVE HIM THE LANTERN STOUT":
		err = "with the ale: %s" % [q]
	elif err == "":
		(q.use as Callable).call()
	if err == "" and lab.state != "told":
		err = "the ale given: %s" % lab.state
	lab.take("key")
	q = lab.near(inside)
	if err == "" and String(q.get("prompt", "")) != "THE BARS ARE LIVE":
		err = "the key, the bars live: %s" % [q]
	var sw: Vector3 = lab.data.switch
	q = lab.near(sw + Vector3(-1.0, 0, 0))
	if err == "" and String(q.get("prompt", "")) != "THROW THE SWITCH":
		err = "by the switch: %s" % [q]
	elif err == "":
		(q.use as Callable).call()
	q = lab.near(inside)
	if err == "" and String(q.get("prompt", "")) != "UNLOCK THE CAGE":
		err = "the bars dead, the key: %s" % [q]
	elif err == "":
		(q.use as Callable).call()
	var cage := gates.list.filter(func(g: Dictionary) -> bool: return int(g.id) == MapBuilder.LAB_CAGE)
	if err == "" and (lab.state != "freed" or cage.is_empty() or not cage[0].open):
		err = "unlocked: %s, the cage %s" % [lab.state, cage]
	for k in int((Lab.WAKE_AFTER + 0.2) / DT):
		lab.update(DT, inside)
	if err == "" and lab.fed() != 3:
		err = "out: %d pylons woke" % lab.fed()
	lab.free()
	gates.free()
	return err


## The arena: round the font all the way, room to circle it, every pylon's capacitor seen from the floor.
func test_the_arena_goes_round_the_font() -> String:
	var w := _world()
	var grid: WorldGrid = w[0]
	var lab: Dictionary = b.quest.lab
	var f: Vector3 = lab.font
	for k in 24:
		var a := TAU * k / 24.0
		var p := Vector2(f.x + cos(a) * 4.4, f.z + sin(a) * 4.4)
		var q := Vector2(f.x + cos(a + TAU / 24.0) * 4.4, f.z + sin(a + TAU / 24.0) * 4.4)
		if not _walk(grid, p, q, 8.0):
			w[1].free()
			return "the ring round the font is cut at %s" % p
	w[1].free()
	return ""


func _edmund(gates: Gates, grid: WorldGrid) -> Array:   # [edmund, lab, horde, player]
	var h := Horde.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(h)
	h.setup(grid, [], looks.map(func(l: Node3D) -> Node3D: return l.duplicate()), defs, clips)
	var lab := _lab(gates)
	var c: Vector3 = lab.data.cage
	var z := Edmund.make(h, c, c + Vector3(1, 0, 1))
	var ed := Edmund.new().setup(z, lab)
	h.add_child(ed)
	var pl := Player.new()
	pl.pos = (lab.data.font as Vector3) + Vector3(0, 0, 6.0)
	return [ed, lab, h, pl]


func _ctx(pl: Player, grid: WorldGrid) -> Dictionary:
	return { "player": pl, "grid": grid, "hurt_player": func(_d: float, _z: Zombie) -> void: pass, "others": [] }


## Turned: bigger than a hulk, slower, heavy; fed by the pylons he takes a tenth and heals; all three down, he
## takes it all.
func test_the_boss_feels_nothing_while_fed() -> String:
	var w := _world()
	var grid: WorldGrid = w[0]
	var gates: Gates = w[1]
	var all := _edmund(gates, grid)
	var ed: Edmund = all[0]
	var lab: Lab = all[1]
	var pl: Player = all[3]
	var z := ed.z
	ed.release((lab.data.font as Vector3) + Vector3(-3.5, 0, 0))
	ed.turn(10000.0)
	var ctx := _ctx(pl, grid)
	for k in int((Edmund.TURN_T + 0.5) / DT):
		z.update(DT, ctx)
	var err := ""
	if ed.mode != "boss" or z.body_scale <= float(Zombie.VARIANTS.hulk.scale[1]) or float(Edmund.SPEEDS[0]) >= float(Zombie.VARIANTS.hulk.speed[0]):
		err = "%s, %.2fx, %.1f m/s" % [ed.mode, z.body_scale, float(Edmund.SPEEDS[0])]
	lab.start_fight()
	z.update(DT, ctx)
	z.hp -= 1000.0
	if err == "" and absf(z.hp - (10000.0 - 1000.0 * Edmund.FED_TAKE)) > 30.0:
		err = "fed, a 1000 blow took %.0f" % (10000.0 - z.hp)
	if err == "" and (z.launch(Vector3.UP * 5.0) or not z.heavy):
		err = "thrown"
	for i in lab.pylons.size():
		lab.overload(i)
	z.update(DT, ctx)
	var was := z.hp
	z.hp -= 1000.0
	if err == "" and (lab.fed() != 0 or lab.pain_t <= 0.0 or absf(was - z.hp - 1000.0) > 1.0):
		err = "all three down: fed %d, pain %.1f, a 1000 blow took %.0f" % [lab.fed(), lab.pain_t, was - z.hp]
	# the pain passes and they're all back
	for k in int((Lab.PAIN_T + 0.5) / DT):
		lab.update(DT, pl.pos, ed.chest())
	if err == "" and lab.fed() != 3:
		err = "after the pain: %d up" % lab.fed()
	all[2].queue_free()
	lab.queue_free()
	gates.free()
	return err


## His charge into a lit pylon breaks it and stuns him.
func test_his_charge_breaks_a_pylon() -> String:
	var w := _world()
	var grid: WorldGrid = w[0]
	var gates: Gates = w[1]
	var all := _edmund(gates, grid)
	var ed: Edmund = all[0]
	var lab: Lab = all[1]
	var pl: Player = all[3]
	var z := ed.z
	ed.turn(10000.0)
	ed.mode = "boss"
	ed._grow(Edmund.SCALE)
	lab.start_fight()
	var p: Vector3 = lab.pylons[0].at
	var from := p + Vector3(0, 0, 5.0)
	z.pos = from
	ed.dir = Vector2(0, -1)
	ed._start("charge", Edmund.CHARGE_T)
	pl.pos = p + Vector3(0, 0, -12.0)
	var ctx := _ctx(pl, grid)
	for k in int(1.5 / DT):
		z.update(DT, ctx)
		if ed.st == "stunned":
			break
	var err := ""
	if lab.pylons[0].up or ed.st != "stunned":
		err = "charged into pylon 0: up %s, %s" % [lab.pylons[0].up, ed.st]
	all[2].queue_free()
	lab.queue_free()
	gates.free()
	return err


## Nothing kills him on a roll (ACID's melt), and he's drawn wherever he is (no sight cone, no dark).
func test_no_melt_and_always_seen() -> String:
	var w := _world()
	var grid: WorldGrid = w[0]
	var gates: Gates = w[1]
	var all := _edmund(gates, grid)
	var ed: Edmund = all[0]
	var z := ed.z
	z.heavy = true
	z.max_hp = 10000.0
	z.hp = 10000.0
	var fx := Effects.new()
	fx.roll = func() -> float: return 0.0   # every roll the major
	fx.combat = Combat.new()
	fx.acid(z, 100.0)
	var err := ""
	if not z.alive or z.melting or z.acid <= 0.0:
		err = "acid on him: alive %s, melting %s, corroding %.1f" % [z.alive, z.melting, z.acid]
	var sight := Sight.new()
	sight.on = true
	sight.update(0.1, z.pos + Vector3(0, 0, 20.0), Vector2(0, 1), [z])   # (facing away, far)
	if err == "" and (not z.seen_want or not z.visible):
		err = "facing away from him, he's hidden"
	fx.free()
	all[2].queue_free()
	all[1].queue_free()
	gates.free()
	return err


## His reward: the Penitent lies where he fell, taken it's a melee weapon whose blows roll LIVEWIRE at its + odds.
func test_the_penitent() -> String:
	var w := _world()
	var gates: Gates = w[1]
	var lab := _lab(gates)
	var at: Vector3 = (lab.data.font as Vector3) + Vector3(0, 0, 5.0)
	lab.finish(at)
	var err := ""
	var q := lab.near(at + Vector3(0.6, 0, 0))
	if String(q.get("prompt", "")) != "TAKE THE PENITENT":
		err = "by his body: %s" % [q]
	else:
		(q.use as Callable).call()
		if lab.items.get("penitent", "") != "carried" or not lab.events.any(func(e: Dictionary) -> bool: return e.kind == "took" and e.id == "penitent"):
			err = "not taken"
	var pw: Dictionary = Melee.WEAPONS.get("penitent", {})
	if err == "" and (pw.is_empty() or not pw.get("shock", false) or not pw.get("element_plus", false) or float(pw.dmg) <= float(Melee.WEAPONS.machete.dmg)):
		err = "the weapon: %s" % [pw]
	# a roll of 0.2 locks up at the + odds (0.25), not at the plain (0.15)
	if err == "":
		var all := _edmund(gates, w[0])
		var z: Zombie = all[0].z
		var fx := Effects.new()
		fx.roll = func() -> float: return 0.2
		fx.post_hit({ "shock": true, "dmg": 100.0, "element_plus": true }, z, z.pos)
		var plus_locked := z.shock > 0.0
		z.shock = 0.0
		fx.post_hit({ "shock": true, "dmg": 100.0 }, z, z.pos)
		if not plus_locked or z.shock > 0.0:
			err = "+ odds: locked %s, plain locked %s" % [plus_locked, z.shock > 0.0]
		fx.free()
		all[2].queue_free()
		all[1].queue_free()
	lab.free()
	gates.free()
	return err


## Past 20 arrows in him the oldest fall out onto the floor, to be picked up.
func test_he_sheds_arrows() -> String:
	var w := _world()
	var gates: Gates = w[1]
	var all := _edmund(gates, w[0])
	var z: Zombie = all[0].z
	var arrows := Arrows.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(arrows)
	var torso := z.mesh_of("torso")
	for k in 25:
		var node := MeshInstance3D.new()
		arrows.add_child(node)
		arrows._stick_to({ "node": node, "recoverable": true }, torso.global_position, Vector3.FORWARD, 0.1, torso)
	var fell := arrows.shed(z, 20, w[0])
	var still := arrows.stuck.filter(func(r: Dictionary) -> bool: return r.get("riding", false)).size()
	var loose := arrows.stuck.filter(func(r: Dictionary) -> bool: return not r.get("riding", false) and not r.live and (r.at as Vector3).y < 0.2).size()
	var err := "" if fell == 5 and still == 20 and loose == 5 else "fell %d, still in him %d, on the floor %d" % [fell, still, loose]
	arrows.queue_free()
	all[2].queue_free()
	all[1].queue_free()
	gates.free()
	return err

