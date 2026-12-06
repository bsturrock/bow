class_name MonkLock
extends Node3D
## The sealed door's lock (user, 2026-12-05): four stone brothers on plinths before the door in the Undercroft, each
## turned a quarter round by E (clockwise from above: south, west, north, east), each his own by what he holds
## (modelled in Forma: MONKS.model): the Lamplighter (a lantern held out, still burning), the Gravedigger (leaning on
## his spade), the Fisher (a fish held up, his net over his shoulder), the Reader (his cowl down, a book held open).
## Each must face his own way, random each game. The way is shown in the old tomb's vault (MapBuilder._tomb_vault):
## its nine upright tombs each hold a brother's carved figure in a niche; the four abbots' tombs, in the middle of
## each side, hold the brothers who must face that way (the west abbot's: the one who faces west); the other niches
## hold brothers at random. No signs: the figures are the clue (user: "no symbols we need visualizations"). All four
## turned right, the lock gives. What's behind the door is the user's to design: it stays shut.
##
## `near` gives the prompt ({ prompt, use, ok }); `events`: "turn" { i }, "solved".

const MONKS := [   # model: tools/forma/<model>.forma
	{ "name": "LAMPLIGHTER", "model": "monk_lamp" },
	{ "name": "GRAVEDIGGER", "model": "monk_spade" },
	{ "name": "FISHER", "model": "monk_fish" },
	{ "name": "READER", "model": "monk_book" },
]
const DIRS := ["S", "W", "N", "E"]   # facing 0..3: each turn goes on to the next (clockwise from above)
const REACH := 1.2
const TURN_T := 0.7

var statues: Array = []         # plinth tops (Vector3), one per brother
var tombs: Array = []           # the vault's: { niche, scale, key, fallen }
var door := {}
var stand: Array = []           # plinth i -> which brother stands on it (0..3)
var want: Array = []            # brother -> the way he must face (0..3)
var facing: Array = []          # plinth i -> the way its brother faces now
var figures: Array = []         # tomb i -> the brother whose figure stands in its niche
var solved := false
var opened := false             # the door's open (Lab): nothing more to say there
var events: Array = []
var sfx: Sfx
var _nodes: Array = []          # plinth i -> its statue's Node3D
var _turn_t: Array = []         # plinth i -> s into a turn, -1 still
var shapes := Shapes.new()


func setup(quest: Dictionary, sfx_: Sfx, seed_ := -1) -> MonkLock:
	sfx = sfx_
	statues = quest.get("monks", {}).get("statues", [])
	door = quest.get("monks", {}).get("door", {})
	tombs = quest.get("tomb", {}).get("tombs", [])
	var rng := RandomNumberGenerator.new()
	if seed_ >= 0:
		rng.seed = seed_
	else:
		rng.randomize()
	stand = _shuffled([0, 1, 2, 3], rng)
	want = _shuffled([0, 1, 2, 3], rng)
	facing = []
	for i in 4:
		facing.append(rng.randi_range(0, 3))
	if is_set():   # (never set at the start)
		facing[0] = (int(facing[0]) + 1) % 4
	for t: Dictionary in tombs:
		var key := String(t.key)
		figures.append(want.find(DIRS.find(key)) if key != "" else rng.randi_range(0, 3))
	_turn_t = [-1.0, -1.0, -1.0, -1.0]
	if statues.size() == 4:
		_build_statues()
	if not tombs.is_empty():
		_build_figures()
	return self


static func _shuffled(a: Array, rng: RandomNumberGenerator) -> Array:
	var out := a.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: Variant = out[i]
		out[i] = out[j]
		out[j] = t
	return out


## Whether every brother faces his way.
func is_set() -> bool:
	for i in 4:
		if int(facing[i]) != int(want[stand[i]]):
			return false
	return true


func near(pos: Vector3) -> Dictionary:
	for i in statues.size():
		var p: Vector3 = statues[i]
		if absf(p.x - pos.x) < 0.45 + REACH and absf(p.z - pos.z) < 0.45 + REACH and Vector2(p.x - pos.x, p.z - pos.z).length() < 0.45 + REACH:
			if solved:
				return { "prompt": "THE %s" % MONKS[stand[i]].name, "use": func() -> void: pass, "ok": false }
			return { "prompt": "TURN THE %s" % MONKS[stand[i]].name, "use": turn.bind(i), "ok": true }
	if not door.is_empty() and not opened and Quests._to_rect(door.rect, pos) < REACH:
		if solved:   # (with the power on too, Lab offers to open it first)
			return { "prompt": "THE LOCK HAS GIVEN  ·  THE DOOR NEEDS POWER", "use": func() -> void: pass, "ok": false }
		return { "prompt": "SEALED  ·  FOUR BROTHERS KEEP IT", "use": func() -> void: pass, "ok": false }
	return {}


## Brother on plinth `i` turned a quarter round, clockwise; all four right, the lock gives.
func turn(i: int) -> void:
	if solved or i < 0 or i >= 4 or float(_turn_t[i]) >= 0.0:
		return
	facing[i] = (int(facing[i]) + 1) % 4
	_turn_t[i] = 0.0
	if sfx:
		sfx.play("stone_prise", statues[i])
	events.append({ "kind": "turn", "i": i })
	if is_set():
		solved = true
		if sfx:
			sfx.play("lock_break", door.get("at", statues[i]))
		events.append({ "kind": "solved" })


func update(dt: float) -> void:
	for i in _nodes.size():
		var target := -float(facing[i]) * PI / 2.0
		var n: Node3D = _nodes[i]
		if float(_turn_t[i]) >= 0.0:
			_turn_t[i] = float(_turn_t[i]) + dt
			var k := clampf(float(_turn_t[i]) / TURN_T, 0.0, 1.0)
			var from := target + PI / 2.0
			n.rotation.y = lerp_angle(from, target, k * k * (3.0 - 2.0 * k))
			if k >= 1.0:
				_turn_t[i] = -1.0
		else:
			n.rotation.y = target


## Model `name` put by `k` (scale) and `at`, its robe's middle (not its box's: what he holds out stretches that) on
## the point, facing +z, `lying` on his back (a figure fallen out of its niche).
func _figure(st: SurfaceTool, name: String, at: Vector3, k: float, yaw := 0.0, lying := false) -> void:
	var box: AABB = MapMeshes.model(name).box
	var off := Vector3(box.get_center().x, 0, box.get_center().z) * k
	var b := Basis(Vector3.UP, yaw)
	if lying:
		b = b * Basis(Vector3.RIGHT, -PI / 2.0)
		off = b * (off + Vector3(0, 0, 0)) + Vector3(0, 0.22 * k, 0)
	shapes.mm._model_xf(st, name, Transform3D(b.scaled_local(Vector3.ONE * k), at + (off if lying else b * off)), Color.WHITE)


## The four brothers in stone, each on his plinth (facing +z at rest: south).
func _build_statues() -> void:
	var mat := Grey.mat("#ffffff", "", true)
	for i in 4:
		var p: Vector3 = statues[i]
		var m: int = stand[i]
		var n := Node3D.new()
		n.position = p
		add_child(n)
		var st := Shapes.begin()
		_figure(st, String(MONKS[m].model), Vector3.ZERO, 1.0)
		shapes.mesh(st, mat, n)
		_nodes.append(n)
		n.rotation.y = -float(facing[i]) * PI / 2.0
		if m == 0:   # the Lamplighter's lantern still burns
			var l := OmniLight3D.new()
			l.position = Vector3(0.22, 1.05, 0.52)
			l.light_color = Color("#ffb46a")
			l.light_energy = 0.9
			l.omni_range = 3.5
			l.shadow_enabled = false
			n.add_child(l)
			var g := Shapes.begin()
			shapes.ob(g, Vector3(0.22, 1.0, 0.52), Vector3(0.09, 0.12, 0.09), Vector3.ZERO, "#ffffff")
			shapes.mesh(g, Grey.glow("#ffb46a"), n)
	shapes.free_root()


## The figures in the vault's niches, each a brother (`figures`), small; the broken tomb's lying fallen before it.
func _build_figures() -> void:
	var st := Shapes.begin()
	for i in tombs.size():
		var t: Dictionary = tombs[i]
		var name := String(MONKS[figures[i]].model)
		var k := float(t.scale)
		if bool(t.get("fallen", false)):
			_figure(st, name, (t.niche as Vector3) * Vector3(1, 0, 1) + Vector3(0.2, 0, 1.3), k, 1.2, true)
		else:
			_figure(st, name, t.niche, k)
	shapes.mesh(st, Grey.mat("#ffffff", "", true), self)
	shapes.free_root()
