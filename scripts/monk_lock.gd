class_name MonkLock
extends Node3D
## The sealed door's lock (user, 2026-12-05): four stone brothers on plinths before the door in the Undercroft, each
## turned a quarter round by E (clockwise from above: south, west, north, east). Each (modelled in Forma: MONKS.model)
## is his own by what he holds and
## by his sign, cut in his plinth's face: the Lamplighter (a lantern held out; flame), the Gravedigger (leaning on his
## spade; earth), the Fisher (a fish in his hand, his net over his shoulder; water), the Reader (his cowl down, a book
## held open; star). Each must face his own way, random each game. The way is told in the monks' vault in the old
## tomb (MapBuilder._tomb_vault): of its three rows of three coffins, the four abbots' in the middle of each side carry
## the sign of the brother who must face that way (the west abbot's: the one who faces west); the rest carry signs
## at random. All four turned right, the lock gives. What's behind the door is the user's to design: it stays shut.
##
## `near` gives the prompt ({ prompt, use, ok }); `events`: "clue" { sym }, "turn" { i }, "solved".

const MONKS := [   # model: tools/forma/<model>.forma
	{ "name": "LAMPLIGHTER", "sym": "flame", "model": "monk_lamp" },
	{ "name": "GRAVEDIGGER", "sym": "earth", "model": "monk_spade" },
	{ "name": "FISHER", "sym": "water", "model": "monk_fish" },
	{ "name": "READER", "sym": "star", "model": "monk_book" },
]
const SYMS := ["sun", "water", "earth", "moon", "flame", "star"]
const DIRS := ["S", "W", "N", "E"]   # facing 0..3: each turn goes on to the next (clockwise from above)
const REACH := 1.2
const TURN_T := 0.7
const STONE := "#8e8a80"
const STONE_DARK := "#6e6a62"
const CUT := "#231d16"

var statues: Array = []         # plinth tops (Vector3), one per brother
var coffins: Array = []         # the tomb's: { at, foot, half, key, yaw }
var door := {}
var stand: Array = []           # plinth i -> which brother stands on it (0..3)
var want: Array = []            # brother -> the way he must face (0..3)
var facing: Array = []          # plinth i -> the way its brother faces now
var signs: Array = []           # coffin i -> its sign
var solved := false
var events: Array = []
var sfx: Sfx
var _nodes: Array = []          # plinth i -> its statue's Node3D
var _turn_t: Array = []         # plinth i -> s into a turn, -1 still
var shapes := Shapes.new()


func setup(quest: Dictionary, sfx_: Sfx, seed_ := -1) -> MonkLock:
	sfx = sfx_
	statues = quest.get("monks", {}).get("statues", [])
	door = quest.get("monks", {}).get("door", {})
	coffins = quest.get("tomb", {}).get("coffins", [])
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
	for c: Dictionary in coffins:
		var key := String(c.key)
		if key != "":
			signs.append(String(MONKS[want.find(DIRS.find(key))].sym))
		else:
			signs.append(String(SYMS[rng.randi_range(0, SYMS.size() - 1)]))
	_turn_t = [-1.0, -1.0, -1.0, -1.0]
	if statues.size() == 4:
		_build_statues()
	if not coffins.is_empty():
		_cut_signs()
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
	for i in coffins.size():
		var f: Vector3 = coffins[i].foot
		if Vector2(f.x - pos.x, f.z - pos.z).length() < REACH:
			return { "prompt": "LOOK CLOSER", "use": look.bind(i), "ok": true }
	if not door.is_empty() and Quests._to_rect(door.rect, pos) < REACH:
		if solved:
			return { "prompt": "THE LOCK HAS GIVEN  ·  IT WILL NOT OPEN YET", "use": func() -> void: pass, "ok": false }
		return { "prompt": "SEALED  ·  FOUR BROTHERS KEEP IT", "use": func() -> void: pass, "ok": false }
	return {}


func look(i: int) -> void:
	events.append({ "kind": "clue", "sym": signs[i] })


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


## The four brothers in stone, each on his plinth (facing +z at rest: south), his sign cut in the plinth's face.
func _build_statues() -> void:
	var mat := Grey.mat("#ffffff", "", true)
	for i in 4:
		var p: Vector3 = statues[i]
		var m: int = stand[i]
		var n := Node3D.new()
		n.position = p
		add_child(n)
		var st := Shapes.begin()
		shapes.mm._model_xf(st, String(MONKS[m].model), Transform3D(), Color.WHITE)
		shapes.mesh(st, mat, n)
		_nodes.append(n)
		# his sign on the plinth's south face (it doesn't turn)
		var cut := Shapes.begin()
		for s: Dictionary in Glyphs.strokes(MONKS[m].sym, Vector3(p.x, 0.32, p.z + 0.456), Vector3.RIGHT, Vector3.UP, Vector3.BACK, 0.17, 0.025, 0.006):
			shapes.ob(cut, s.at, s.size, s.rot, CUT)
		shapes.mesh(cut, mat, self)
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


## Each coffin's sign cut at its lid's foot.
func _cut_signs() -> void:
	var st := Shapes.begin()
	for i in coffins.size():
		var c: Dictionary = coffins[i]
		var b := Basis(Vector3.UP, float(c.get("yaw", 0.0)))
		for s: Dictionary in Glyphs.strokes(signs[i], c.foot, b * Vector3.RIGHT, b * Vector3.FORWARD, Vector3.UP, float(c.half), float(c.half) * 0.13, 0.008):
			shapes.ob(st, s.at, s.size, s.rot, CUT)
	shapes.mesh(st, Grey.mat("#ffffff", "", true), self)
	shapes.free_root()
