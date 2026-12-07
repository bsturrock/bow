class_name Lab
extends Node3D
## Anselm's laboratory beyond the sealed door, and the quest to free Brother Edmund (spec
## docs/superpowers/specs/2026-12-06-edmund-lab-design.md; the room is LabDress).
##
## The door: the four brothers turned right (MonkLock) and the mill's power on, E opens it: the motor strains, the
## bar inside snaps, the leaves slide apart (Gates "sealed"). Inside, Edmund in his cage: its bars live, crackling
## (the mill's power through the board on the wall by the door). He's raving till he has the Lantern Stout from the
## inn's brewhouse; with it he's himself enough to say how: the cage's breaker on the board by the door (Anselm burnt
## the switch on; four breakers, each cable traced along the ceiling to what it feeds, wired a new way each game:
## `throw`; the cage's cuts the power, `cut_power`; a wrong one bites the hand on it and does its own harm: a tank
## cracks and what's in it gets out, the font surges, the pylons flare into him; it springs back), then
## Anselm's key (in a hollowed Bible in his strongbox, in his rooms over the chapel: the light lock, LightLock). Unlocked (`unlock`), the cage
## falls and he walks out, and Anselm's trap closes: the three pylons, dark till now, wake (`wake`) and pour it all
## into him. He turns (Edmund).
##
## The fight's mechanic is here: while any pylon is up its beam feeds him and he feels nothing (Edmund reads
## `fed()`); all three down at once (their capacitors shot, CAP_HITS arrows each: `shot`, Game, as the mill's log;
## or his charge into one: `overload`), he's in pain for PAIN_T, then they all come back. One down alone comes back
## after REBOOT_T. In phase three (`flood`) the floor's channels flare every CHANNEL_EVERY s: whoever's on them burns.
##
## `near` gives the prompt ({ prompt, use, ok }); `events` ({ kind, ... }): "say" { line }, "say_after" { line },
## "door", "took" { id, name }, "given" { id }, "power_cut", "shocked" { dmg }, "breaker" { load }, "tank" { at },
## "wrong", "freed", "woke", "pylon" { i, rammed },
## "pain", "pain_end", "burn" { dmg }, "done".

const REACH := 1.3
const TALK_R := 2.2             # from the cage's bars
const CAP_HITS := 3
const CAP_R := 0.45
const REBOOT_T := 28.0
const REBOOT_T3 := 20.0
const PAIN_T := 15.0
const WARN_T := 3.0             # a downed pylon flickers this long before it's back
const CHANNEL_EVERY := 7.0
const CHANNEL_WARN := 1.3
const CHANNEL_BURN := 0.9
const CHANNEL_DMG := 25.0
const CHANNEL_W := 0.55         # m either side of a channel's line that burns
const GIFTS := ["stout"]        # what he's given (the key's for the cage, not for him)
const WAKE_AFTER := 3.6         # s after he's out before the pylons wake (his line: "the pillars...")
const SHOCK_DMG := 12.0         # the live bars, touched; a wrong breaker thrown
const LOADS := ["cage", "tanks", "font", "hub"]   # what the board's breakers feed
const SPARK_T := 0.9            # s a spark takes along a thrown breaker's cable
const FLARE_T := 2.6            # s the pylons flare, their breaker thrown
const CABLE_Y := [4.35, 4.5, 4.65, 4.8]   # each breaker's cable's height along the ceiling (so crossings read)
const CABLE_X := [26.2, 24.0, 22.8, 21.3] # (building x) where each turns off the wall
const RAMBLE := ["edmund_ramble_01", "edmund_ramble_02", "edmund_ramble_03", "edmund_ramble_04", "edmund_ramble_05",
	"edmund_ramble_06", "edmund_ramble_07", "edmund_ramble_08", "edmund_ramble_09", "edmund_ramble_10", "edmund_ramble_11",
	"edmund_ramble_12", "edmund_ramble_13"]   # raving, round and round (`ramble`: the user's take, in its order)
const RAMBLE_GAP := [2.5, 5.5]  # s of quiet between them
const CYAN := Color("#5ff2e0")
const DEAD := Color("#2a3a3a")

var data := {}
var gates: Gates
var sfx: Sfx
var fx: Fx
var state := "sealed"           # sealed, open, asking, told, freed, fight, done
var cage_live := true           # the bars carry the mill's power till the cage's breaker is thrown
var _freed_t := -1.0
var _bar_meshes: Array = []
var _bar_live: StandardMaterial3D
var _bar_dead: Material
var _flashes: Array = []        # [bar mesh, s left]: a live bar lit a moment
var wiring: Array = []          # breaker i -> the load its cable feeds (LOADS, shuffled each game)
var cables: Array = []          # breaker i -> its cable's points (world)
var _levers: Array = []         # breaker i -> its lever's Node3D
var _lever_t: Array = []        # breaker i -> s since thrown (a wrong one springs back), -1 at rest
var _sparks: Array = []         # { i, t, mesh }
var _flare_t := -1.0
var alarm_t := -1.0             # s since the trap closed (the alarm: bells, red light), -1 none
var _alarm: Array = []          # its red lights round the room
var _bell_t := 0.0
var _surge := false
var solved := false             # the four brothers turned right (Game, from MonkLock)
var powered := false            # the mill's running (Game, from Mill)
var met := false
var items := {}                 # id -> "hidden" | "lying" | "carried" | "given" (the stout, Anselm's keys, the cage key; the Penitent at the end)
var pylons: Array = []          # { at, up, hits, t, cap, mat, light, beam, beam_mat }
var target := Vector3.INF       # where the beams go (the cage, then him); INF: none
var pain_t := -1.0
var flooded := false
var channel_t := 0.0
var channel_phase := ""         # "", "warn", "burn"
var last_read := false          # Anselm's last page, read
var events: Array = []
var ramble_i := 0
var _ramble_t := 4.0
var shapes := Shapes.new()
var _t := 0.0
var _bars: Node3D
var _cage_light: OmniLight3D
var _bars_t := -1.0
var _orb: MeshInstance3D
var _well_mat: StandardMaterial3D
var _font_light: OmniLight3D
var _channels: Array = []       # [mesh, mat]
var _tanks: Array = []          # { at, glass, burst }
var _item_nodes := {}


func setup(quest: Dictionary, gates_: Gates, sfx_: Sfx, fx_: Fx, seed_ := -1) -> Lab:
	data = quest.get("lab", {})
	gates = gates_
	sfx = sfx_
	fx = fx_
	if data.is_empty():
		return self
	for id: String in data.get("items", {}):
		items[id] = "hidden" if bool(data.items[id].get("hidden", false)) else "lying"
	var rng := RandomNumberGenerator.new()
	if seed_ >= 0:
		rng.seed = seed_
	else:
		rng.randomize()
	wiring = LOADS.duplicate()
	for i in range(wiring.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: Variant = wiring[i]
		wiring[i] = wiring[j]
		wiring[j] = t
	_build()
	target = data.cage + Vector3(0, 1.3, 0)
	return self


static func _glow(c: Color, k := 1.0, alpha := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(c.r * k, c.g * k, c.b * k, alpha)
	m.disable_fog = true
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m


func _mesh(m: Mesh, mat: Material, at: Vector3, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent else self).add_child(mi)
	return mi


func _build() -> void:
	# the capacitors, their lights and their beams
	for p: Vector3 in data.pylons:
		var sm := SphereMesh.new()
		sm.radius = 0.28
		sm.height = 0.56
		var mat := _glow(CYAN, 1.6)
		var cap := _mesh(sm, mat, p + Vector3(0, float(data.cap_y), 0))
		var light := OmniLight3D.new()
		light.light_color = CYAN
		light.light_energy = 2.6
		light.omni_range = 9.5
		light.position = p + Vector3(0, float(data.cap_y), 0)
		add_child(light)
		var bm := BoxMesh.new()
		bm.size = Vector3(0.07, 0.07, 1.0)
		var beam_mat := _glow(CYAN, 2.2, 0.85)
		var beam := _mesh(bm, beam_mat, p)
		pylons.append({ "at": p, "up": false, "hits": 0, "t": 0.0, "cap": cap, "mat": mat, "light": light, "beam": beam, "beam_mat": beam_mat })
	# the font's well, its orb, its light
	var f: Vector3 = data.font
	var disc := CylinderMesh.new()
	disc.top_radius = 1.68
	disc.bottom_radius = 1.68
	disc.height = 0.02
	_well_mat = _glow(CYAN, 1.2)
	_mesh(disc, _well_mat, f + Vector3(0, 0.3, 0))
	var orb := SphereMesh.new()
	orb.radius = 0.42
	orb.height = 0.84
	orb.radial_segments = 10
	orb.rings = 5
	_orb = _mesh(orb, _glow(CYAN, 1.8), f + Vector3(0, 2.55, 0))
	_font_light = OmniLight3D.new()
	_font_light.light_color = CYAN
	_font_light.light_energy = 6.0
	_font_light.omni_range = 22.0
	_font_light.position = f + Vector3(0, 1.6, 0)
	add_child(_font_light)
	# the channels' light, along their grooves
	for s: Array in data.channels:
		var a: Vector2 = s[0]
		var b: Vector2 = s[1]
		var bm := BoxMesh.new()
		bm.size = Vector3(a.distance_to(b), 0.01, 0.2)
		var mat := _glow(CYAN, 0.6, 0.55)
		var mi := _mesh(bm, mat, Vector3((a.x + b.x) / 2.0, 0.045, (a.y + b.y) / 2.0))
		mi.rotation.y = -atan2(b.y - a.y, b.x - a.x)
		_channels.append([mi, mat])
	# the cage's iron bars, rails top and bottom (live, a bar flashes now and then: `update`; user, 2026-12-07: "his
	# cage doesn't have to be so bright / electrified")
	_bars = Node3D.new()
	_bars.position = data.cage
	add_child(_bars)
	_bar_live = _glow(Color("#bfe8ff"), 2.2, 0.95)
	_bar_dead = Grey.mat("#3a3c42")
	var bar_mat := _bar_dead
	var h: Vector2 = data.cage_half
	_cage_light = OmniLight3D.new()   # over the cage, on him: he's seen from across the room; and one over each end
	_cage_light.light_color = Color("#e8e4d8")
	_cage_light.light_energy = 2.6
	_cage_light.omni_range = 6.5
	_cage_light.position = Vector3(0, 3.2, 0.6)
	_bars.add_child(_cage_light)
	for sx: float in [-1.0, 1.0]:
		var el := OmniLight3D.new()
		el.light_color = Color("#e8e4d8")
		el.light_energy = 1.8
		el.omni_range = 4.5
		el.position = Vector3(sx * h.x * 0.65, 2.8, 0.4)
		_bars.add_child(el)
	var n_x := roundi(h.x * 2.0 / 0.45)   # bars a hand and a half apart round the long rectangle
	var n_z := roundi(h.y * 2.0 / 0.45)
	var at: Array = []
	for i in n_x + 1:
		var x := -h.x + h.x * 2.0 * i / n_x
		at.append(Vector2(x, -h.y))
		at.append(Vector2(x, h.y))
	for i in range(1, n_z):
		var zz := -h.y + h.y * 2.0 * i / n_z
		at.append(Vector2(-h.x, zz))
		at.append(Vector2(h.x, zz))
	for b: Vector2 in at:
		var bm := BoxMesh.new()
		bm.size = Vector3(0.05, 2.6, 0.05)
		_bar_meshes.append(_mesh(bm, bar_mat, Vector3(b.x, 1.48, b.y), _bars))
	for y: float in [0.22, 2.78]:   # rails top and bottom, all the way round
		for e: Array in [[Vector3(0, y, -h.y), Vector3(h.x * 2.0 + 0.05, 0.06, 0.06)], [Vector3(0, y, h.y), Vector3(h.x * 2.0 + 0.05, 0.06, 0.06)],
				[Vector3(-h.x, y, 0), Vector3(0.06, 0.06, h.y * 2.0 + 0.05)], [Vector3(h.x, y, 0), Vector3(0.06, 0.06, h.y * 2.0 + 0.05)]]:
			var bm := BoxMesh.new()
			bm.size = e[1]
			_bar_meshes.append(_mesh(bm, bar_mat, e[0], _bars))
	# the specimen tanks' glass and what's in it
	for t: Vector3 in data.tanks:
		var g := Node3D.new()
		g.position = t
		add_child(g)
		var cm := CylinderMesh.new()
		cm.top_radius = 0.55
		cm.bottom_radius = 0.55
		cm.height = 1.94
		_mesh(cm, _glow(Color("#3fa89a"), 0.7, 0.35), Vector3(0, 1.3, 0), g)
		var thing := BoxMesh.new()   # something curled in the murk
		thing.size = Vector3(0.36, 0.7, 0.3)
		_mesh(thing, Grey.mat("#1c2a26"), Vector3(0, 1.2, 0), g).rotation = Vector3(0.3, 0.6, 0.2)
		var tl := OmniLight3D.new()   # each lit green from inside
		tl.light_color = Color("#6fe8a0")
		tl.light_energy = 1.6
		tl.omni_range = 4.5
		tl.position = Vector3(0.9, 1.4, 0)
		g.add_child(tl)
		_tanks.append({ "at": t, "glass": g, "burst": false })
	# the key, in Anselm's hollowed Bible on his desk (the stout's cask is the map's)
	var it: Dictionary = data.get("items", {})
	if it.has("key"):
		var n := Node3D.new()
		n.position = it.key.at
		n.rotation.y = 0.3
		add_child(n)
		var st := Shapes.begin()
		shapes.ob(st, Vector3(0, 0.05, 0), Vector3(0.26, 0.1, 0.36), Vector3.ZERO, "#1a1416")   # black boards, a gilt cross
		shapes.ob(st, Vector3(0, 0.101, 0), Vector3(0.03, 0.004, 0.16), Vector3.ZERO, "#b8943a")
		shapes.ob(st, Vector3(0, 0.101, -0.03), Vector3(0.1, 0.004, 0.03), Vector3.ZERO, "#b8943a")
		shapes.ob(st, Vector3(0.132, 0.05, 0), Vector3(0.01, 0.085, 0.34), Vector3.ZERO, "#d8ccae")
		shapes.mesh(st, Grey.mat("#ffffff", "", true), n)
		n.visible = items.key != "hidden"
		_item_nodes.key = n
	# Anselm's keys on his desk here (the grille on his stair, Study): an iron ring, three keys on it
	if it.has("ring"):
		var n := Node3D.new()
		n.position = it.ring.at
		n.rotation.y = 0.7
		add_child(n)
		var st := Shapes.begin()
		shapes.ring(st, Vector3(0, 0.012, 0), Vector3.UP, 0.035, 0.045, 0.01, Color("#3a3b40"), 14)
		for k in 3:
			var a := 0.5 + k * 0.6
			var d := Vector3(cos(a), 0, sin(a))
			shapes.ob(st, d * 0.09 + Vector3(0, 0.008, 0), Vector3(0.1, 0.008, 0.018), Vector3(0, -a, 0), "#6a5a3a")
			shapes.ob(st, d * 0.14 + Vector3(0, 0.008, 0), Vector3(0.02, 0.008, 0.035), Vector3(0, -a, 0), "#6a5a3a")
		shapes.mesh(st, Grey.mat("#ffffff", "", true), n)
		var gl := OmniLight3D.new()   # a glint on them, so they're seen on the desk
		gl.light_color = Color("#ffd89a")
		gl.light_energy = 0.8
		gl.omni_range = 1.2
		gl.position = Vector3(0, 0.25, 0)
		n.add_child(gl)
		_item_nodes.ring = n
	# the breakers: a knife lever in each slot of the board (the board's the map's), and the cable from each, up the
	# wall, along the ceiling at its own height, to whatever it feeds; porcelain cleats along it
	if data.has("breakers"):
		var o: Vector3 = (data.board as Vector3) - Vector3(27.6, 0, 17.0)   # the building's corner
		for i in data.breakers.size():
			var b: Vector3 = data.breakers[i]
			var lv := Node3D.new()
			lv.position = b + Vector3(-0.05, 1.3, 0)
			add_child(lv)
			var st := Shapes.begin()
			shapes.ob(st, Vector3(0, 0.0, 0), Vector3(0.08, 0.05, 0.05), Vector3.ZERO, "#2e2f33")    # its pivot
			shapes.ob(st, Vector3(-0.12, 0.0, 0), Vector3(0.24, 0.025, 0.035), Vector3.ZERO, "#b87a4e")   # the blade
			shapes.ob(st, Vector3(-0.27, 0.0, 0), Vector3(0.08, 0.06, 0.12), Vector3.ZERO, "#5a2a1e")   # its grip
			shapes.mesh(st, Grey.mat("#ffffff", "", true), lv)
			lv.rotation.z = -0.5   # up: in
			_levers.append(lv)
			_lever_t.append(-1.0)
			var load: Array = data.loads[wiring[i]]
			var end: Vector3 = load[0]
			var y: float = CABLE_Y[i]
			var x := o.x + float(CABLE_X[i])
			var pts := [b + Vector3(0.12, 1.75, 0), b + Vector3(0.12, y, 0), Vector3(x, y, b.z), Vector3(x, y, end.z), Vector3(end.x, y, end.z),
				Vector3(end.x, float(load[1]), end.z)]
			cables.append(pts)
			var cs := Shapes.begin()
			for k in pts.size() - 1:
				var a: Vector3 = pts[k]
				var c: Vector3 = pts[k + 1]
				if a.distance_to(c) < 0.01:
					continue
				shapes.tube(cs, a, c, 0.035, Color("#7a4a2e"), 6)
				var n := int(a.distance_to(c) / 1.6)
				for m in range(1, n + 1):   # cleats
					shapes.ob(cs, a.lerp(c, float(m) / (n + 1)) + Vector3(0, 0.08, 0), Vector3(0.08, 0.1, 0.08), Vector3.ZERO, "#d8d4c8")
			shapes.mesh(cs, Grey.mat("#ffffff", "", true), self)
	# the alarm's red lights round the walls (Anselm's trap: off till it springs)
	var r: Array = data.rect
	for p: Vector2 in [Vector2(float(r[0]) + 3.0, float(r[1]) + 3.0), Vector2(float(r[2]) - 3.0, float(r[1]) + 3.0),
			Vector2(float(r[0]) + 3.0, float(r[3]) - 3.0), Vector2(float(r[2]) - 3.0, float(r[3]) - 3.0), (data.door_at as Vector3).x * Vector2(1, 0) + Vector2(-2.0, (data.door_at as Vector3).z)]:
		var al := OmniLight3D.new()
		al.light_color = Color("#ff3020")
		al.light_energy = 0.0
		al.omni_range = 11.0
		al.position = Vector3(p.x, 3.6, p.y)
		add_child(al)
		_alarm.append(al)
	shapes.free_root()


func _sound(cue: String, at: Vector3) -> void:
	if sfx:
		sfx.play(cue, at)


func _say(line: String) -> void:
	events.append({ "kind": "say", "line": line })


func _gate(id: int) -> Dictionary:
	if gates:
		for g: Dictionary in gates.list:
			if int(g.id) == id:
				return g
	return {}


## What E does here.
func near(pos: Vector3) -> Dictionary:
	if data.is_empty():
		return {}
	var door: Vector3 = data.door_at
	if state == "sealed" and solved and powered and Vector2(pos.x - door.x, pos.z - door.z).length() < 2.2:
		return { "prompt": "OPEN THE DOOR", "use": open_door, "ok": true }
	for id: String in items:
		if items[id] == "lying" and Quests._to_rect(data.items[id].rect, pos) < REACH:
			var nm: String = { "stout": "DRAW A BOTTLE OF THE LANTERN STOUT", "key": "LOOK IN THE BIBLE", "penitent": "TAKE THE PENITENT" }.get(id, "TAKE %s" % data.items[id].name)
			return { "prompt": nm, "use": take.bind(id), "ok": true }
	var bi := breaker_at(pos)
	if state != "sealed" and bi >= 0:
		if wiring[bi] == "cage" and not cage_live:
			return { "prompt": "BREAKER %d  ·  THROWN" % (bi + 1), "use": func() -> void: pass, "ok": false }
		return { "prompt": "THROW BREAKER %d" % (bi + 1), "use": throw.bind(bi), "ok": true }
	if state in ["asking", "told"] and _in_room(pos):
		if cage_dist(pos) < TALK_R:
			if items.get("stout", "") == "carried":
				return { "prompt": "GIVE HIM THE LANTERN STOUT", "use": give.bind("stout"), "ok": true }
			if state == "told" and items.get("key", "") == "carried":
				if cage_live:
					return { "prompt": "THE BARS ARE LIVE", "use": touch_bars, "ok": false }
				return { "prompt": "UNLOCK THE CAGE", "use": unlock, "ok": true }
	if state == "done" and not last_read:
		var d: Vector3 = data.desk
		if Vector2(pos.x - d.x, pos.z - d.z).length() < 1.6:
			return { "prompt": "READ THE TORN PAGE", "use": read_last, "ok": true }
	return {}


static func _short(id: String) -> String:
	return { "stout": "LANTERN STOUT", "beads": "BEADS", "psalter": "PSALTER" }.get(id, id.to_upper())


## A point `k` (0..1) of the way round the cage's bars (x z, y 0), from its north-west corner clockwise.
func _on_bars(k: float) -> Vector3:
	var h: Vector2 = data.cage_half
	var c: Vector3 = data.cage
	var d := fposmod(k, 1.0) * (h.x + h.y) * 4.0
	var p: Vector2
	if d < h.x * 2.0:
		p = Vector2(-h.x + d, -h.y)
	elif d < h.x * 2.0 + h.y * 2.0:
		p = Vector2(h.x, -h.y + d - h.x * 2.0)
	elif d < h.x * 4.0 + h.y * 2.0:
		p = Vector2(h.x - (d - h.x * 2.0 - h.y * 2.0), h.y)
	else:
		p = Vector2(-h.x, h.y - (d - h.x * 4.0 - h.y * 2.0))
	return Vector3(c.x + p.x, 0, c.z + p.y)


## How far `pos` stands from the cage's bars (x z; 0 inside it).
func cage_dist(pos: Vector3) -> float:
	var h: Vector2 = data.cage_half
	var c: Vector3 = data.cage
	return Vector2(maxf(0.0, absf(pos.x - c.x) - h.x), maxf(0.0, absf(pos.z - c.z) - h.y)).length()


func _in_room(pos: Vector3) -> bool:
	var r: Array = data.rect
	return pos.x > float(r[0]) and pos.x < float(r[2]) and pos.z > float(r[1]) and pos.z < float(r[3])


func open_door() -> void:
	if state != "sealed":
		return
	state = "open"
	var g := _gate(int(data.door))
	if not g.is_empty():
		gates.open(g)
	_sound("door_strain", data.door_at)
	_sound("lock_break", data.door_at)
	events.append({ "kind": "door" })


func take(id: String) -> void:
	if items.get(id, "") != "lying":
		return
	items[id] = "carried"
	if _item_nodes.has(id):
		(_item_nodes[id] as Node3D).visible = false
	_sound("key_pickup", data.items[id].at)
	events.append({ "kind": "took", "id": id, "name": String(data.items[id].name) })


## A hidden thing comes to light (the key: Anselm's strongbox opened, LightLock): it can be taken now.
func reveal(id: String) -> void:
	if items.get(id, "") != "hidden":
		return
	items[id] = "lying"
	if _item_nodes.has(id):
		(_item_nodes[id] as Node3D).visible = true


func carried() -> Array:
	return items.keys().filter(func(id: String) -> bool: return items[id] == "carried")


func given_count() -> int:
	return items.values().filter(func(v: String) -> bool: return v == "given").size()


func give(id: String) -> void:
	if items.get(id, "") != "carried" or not state in ["asking", "told"]:
		return
	items[id] = "given"
	_sound("key_pickup", data.cage)
	events.append({ "kind": "given", "id": id })
	if given_count() >= GIFTS.size() and state == "asking":
		state = "told"   # (no lines of his past the ale yet: only the user's recorded ones are in, 2026-12-07)


## Raving, he talks on whether anyone's listening: while the hunter's in the room and nothing's being said (`quiet`),
## after a breath (RAMBLE_GAP) the next of his lines, round and round. "" for none now.
func ramble(dt: float, hunter: Vector3, quiet: bool) -> String:
	if state != "asking" or not quiet or not _in_room(hunter):
		return ""
	_ramble_t -= dt
	if _ramble_t > 0.0:
		return ""
	_ramble_t = randf_range(RAMBLE_GAP[0], RAMBLE_GAP[1])
	ramble_i += 1
	return RAMBLE[(ramble_i - 1) % RAMBLE.size()]


## Spoken to (raving): the next of his rambles.
func talk() -> void:
	if state == "asking":
		_say(RAMBLE[ramble_i % RAMBLE.size()])
		ramble_i += 1


## The breaker he's standing at on the board (the nearest along it, within reach), -1 if none.
func breaker_at(pos: Vector3) -> int:
	if not data.has("breakers"):
		return -1
	var b: Vector3 = data.board
	if absf(pos.x - b.x) > REACH + 0.4:
		return -1
	var best := -1
	var bd := 0.6
	for i in data.breakers.size():
		var d := absf(pos.z - (data.breakers[i] as Vector3).z)
		if d < bd:
			bd = d
			best = i
	return best


## Breaker `i` thrown: a spark runs along its cable to what it feeds. The cage's: its bars go dead (and the
## breaker stays down). Any other: the board bites the hand on it, and what it fed does its harm when the spark gets
## there; it springs back up.
func throw(i: int) -> void:
	if i < 0 or i >= wiring.size() or float(_lever_t[i]) >= 0.0 or (wiring[i] == "cage" and not cage_live):
		return
	_lever_t[i] = 0.0
	(_levers[i] as Node3D).rotation.z = 0.9
	var b: Vector3 = data.breakers[i]
	_sound("lift_clunk", b)
	_sound("zap", b)
	var sm := SphereMesh.new()
	sm.radius = 0.08
	sm.height = 0.16
	_sparks.append({ "i": i, "t": 0.0, "mesh": _mesh(sm, _glow(Color("#bfe8ff"), 2.6), b) })
	if fx:
		fx.burst(b + Vector3(0, 1.3, 0), 14, { "colors": "zap", "speed": 3.0, "up": 1.0, "size": [0.02, 0.05], "life": [0.15, 0.4] })
	events.append({ "kind": "breaker", "load": String(wiring[i]) })
	if wiring[i] == "cage":
		cut_power()
	else:
		events.append({ "kind": "shocked", "dmg": SHOCK_DMG })
		if state in ["open", "asking", "told"]:
			events.append({ "kind": "wrong" })


## What a wrong breaker's cable does at its end (the spark's there).
func _harm(load: String) -> void:
	match load:
		"tanks":   # its pumps stop: a tank cracks, and what's in it is out
			for t: Dictionary in _tanks:
				if not t.burst:
					_burst(t)
					events.append({ "kind": "tank", "at": (t.at as Vector3) + Vector3(1.4, 0, 0) })
					break
		"font":   # it surges: the floor's channels flare once
			if channel_phase == "":
				_surge = true
				channel_phase = "warn"
				channel_t = CHANNEL_WARN
				_sound("lake_hum", data.font)
		"hub":   # the pylons' damper: they flare and pour into him a moment
			if not state in ["freed", "fight", "done"]:
				_flare_t = 0.0
				for p: Dictionary in pylons:
					p.up = true
				_sound("power_on", data.font)


## The cage's bars go dead (its breaker thrown).
func cut_power() -> void:
	if not cage_live:
		return
	cage_live = false
	_sound("zap", data.cage)
	for m: MeshInstance3D in _bar_meshes:
		m.material_override = _bar_dead
	if fx:
		fx.burst((data.cage as Vector3) + Vector3(0, 2.8, 0), 20, { "colors": "zap", "speed": 4.0, "up": 1.0, "size": [0.02, 0.05], "life": [0.2, 0.5] })
	events.append({ "kind": "power_cut" })


## The live bars, touched: they bite.
func touch_bars() -> void:
	_sound("zap", data.cage)
	if fx:
		fx.burst((data.cage as Vector3) + Vector3(1.3, 1.2, 1.3), 16, { "colors": "zap", "speed": 5.0, "up": 1.0, "size": [0.02, 0.06], "life": [0.15, 0.4] })
	events.append({ "kind": "shocked", "dmg": SHOCK_DMG })


## The key turned: the cage opens, he's out; the trap's to close (`update` wakes the pylons).
func unlock() -> void:
	if state != "told" or cage_live or items.get("key", "") != "carried":
		return
	items.key = "given"
	_sound("key_unlock", data.cage)
	_free()


## Anselm's trap: the pylons wake and pour it into him.
func wake() -> void:
	for p: Dictionary in pylons:
		if not p.up:
			_reboot(p)
	events.append({ "kind": "woke" })


func read_last() -> void:
	last_read = true
	_say("notes_anselm_last")


## Whether the beams still feed him (how many pylons are up).
func fed() -> int:
	return pylons.filter(func(p: Dictionary) -> bool: return p.up).size()


## An arrow's step through the air (p0 to p1): if it strikes a lit capacitor (they can be shot once he's said how,
## and in the fight), it's spent there. Returns whether it struck.
func shot(p0: Vector3, p1: Vector3) -> bool:
	if state != "fight":
		return false
	for i in pylons.size():
		var p: Dictionary = pylons[i]
		if not p.up:
			continue
		var c: Vector3 = (p.at as Vector3) + Vector3(0, float(data.cap_y), 0)
		var q := Geometry3D.get_closest_point_to_segment(c, p0, p1)
		if q.distance_to(c) > CAP_R:
			continue
		p.hits = int(p.hits) + 1
		_sound("zap", c)
		if fx:
			fx.burst(c, 14, { "colors": "zap", "speed": 4.0, "up": 1.0, "size": [0.02, 0.05], "life": [0.15, 0.4] })
		if int(p.hits) >= CAP_HITS:
			overload(i)
		return true
	return false


## The lit capacitor nearest the cursor's ray (o to e), within 0.7 m of it: aim up at it. INF if none.
func cap_under(o: Vector3, e: Vector3) -> Vector3:
	var best := INF
	var out := Vector3.INF
	for p: Dictionary in pylons:
		if not p.up:
			continue
		var c: Vector3 = (p.at as Vector3) + Vector3(0, float(data.cap_y), 0)
		var d := Geometry3D.get_closest_point_to_segment(c, o, e).distance_to(c)
		if d < 0.7 and d < best:
			best = d
			out = c
	return out


## Pylon `i` overloads (shot out, or rammed by his charge): its light bursts, its beam snaps. All three down: in
## the freeing, the cage falls; in the fight, he's in pain.
func overload(i: int, rammed := false) -> void:
	var p: Dictionary = pylons[i]
	if not p.up:
		return
	p.up = false
	p.hits = 0
	p.t = REBOOT_T3 if flooded else REBOOT_T
	var c: Vector3 = (p.at as Vector3) + Vector3(0, float(data.cap_y), 0)
	_sound("shatter", c)
	_sound("zap", c)
	if fx:
		fx.burst(c, 40, { "colors": "zap", "speed": 7.0, "up": 2.0, "size": [0.03, 0.08], "life": [0.3, 0.9], "grav": 4.0 })
		fx.flash(c, CYAN, 6.0, 0.5, 10.0)
	events.append({ "kind": "pylon", "i": i, "rammed": rammed })
	if fed() > 0:
		return
	if state == "fight":
		pain_t = PAIN_T
		for q: Dictionary in pylons:
			q.t = PAIN_T
		events.append({ "kind": "pain" })


## Anselm's trap (user, 2026-12-07): the door slams shut behind the hunter and the alarm goes, till Edmund's dead.
func _trap() -> void:
	var g := _gate(int(data.door))
	if not g.is_empty() and gates:
		gates.close(g)
	_sound("door_strain", data.door_at)
	_sound("lift_clunk", data.door_at)
	_sound("lock_break", data.door_at)
	alarm_t = 0.0
	events.append({ "kind": "trapped" })


func _free() -> void:
	_trap()
	state = "freed"
	_freed_t = 0.0
	_bars_t = 0.0
	var g := _gate(int(data.cage_gate))
	if not g.is_empty():
		gates.open(g)
	_sound("lift_clunk", data.cage)
	events.append({ "kind": "freed" })


## The fight begins (he's turned): the pylons, woken, go on feeding him.
func start_fight() -> void:
	state = "fight"
	for p: Dictionary in pylons:
		if not p.up:
			_reboot(p)


func _reboot(p: Dictionary) -> void:
	p.up = true
	p.hits = 0
	p.t = 0.0
	_sound("power_on", p.at)


## Phase two: the tanks burst (Game lets what was in them out).
func burst_tanks() -> void:
	var at: Array = []
	for t: Dictionary in _tanks:
		if t.burst:
			continue
		_burst(t)
		at.append((t.at as Vector3) + Vector3(1.4, 0, 0))
	events.append({ "kind": "tanks", "at": at })


## An intact specimen tank within `r` of `p` (x z), -1 if none.
func tank_near(p: Vector3, r: float) -> int:
	for i in _tanks.size():
		var t: Dictionary = _tanks[i]
		if not t.burst and Vector2(p.x - (t.at as Vector3).x, p.z - (t.at as Vector3).z).length() < r:
			return i
	return -1


## Tank `i` smashed (his charge into it, Edmund): the glass goes and what it held, the green of the lake's things,
## splashes over him.
func smash_tank(i: int) -> void:
	var t: Dictionary = _tanks[i]
	if t.burst:
		return
	_burst(t)
	if fx:
		var c: Vector3 = (t.at as Vector3) + Vector3(0, 1.2, 0)
		fx.burst(c, 40, { "colors": "acid", "speed": 6.0, "up": 2.5, "size": [0.05, 0.14], "life": [0.6, 1.4], "grav": 10.0 })
		fx.flash(c, Color("#6fe8a0"), 5.0, 0.4, 8.0)


func _burst(t: Dictionary) -> void:
	t.burst = true
	(t.glass as Node3D).visible = false
	var c: Vector3 = (t.at as Vector3) + Vector3(0, 1.2, 0)
	_sound("shatter", c)
	_sound("lurker_splash", c)
	if fx:
		fx.burst(c, 30, { "colors": "ice", "speed": 5.0, "up": 1.5, "size": [0.03, 0.08], "life": [0.4, 1.0], "grav": 9.0 })


## Phase three: the font floods the channels; they flare every CHANNEL_EVERY s from now on.
func flood() -> void:
	flooded = true
	channel_t = 2.0


## Over: he's dead. The pylons die for good, the font goes dark; where he fell, his censer flail, the Penitent
## (Melee "penitent"), lies lit for the taking.
func finish(at := Vector3.INF) -> void:
	if at != Vector3.INF:
		_drop_penitent(at)
	state = "done"
	alarm_t = -1.0   # the trap lets go: the alarm's out, the door grinds open again
	for al: OmniLight3D in _alarm:
		al.light_energy = 0.0
	var g := _gate(int(data.door))
	if not g.is_empty() and gates and not g.open:
		gates.open(g)
		_sound("door_strain", data.door_at)
	events.append({ "kind": "released" })
	pain_t = -1.0
	flooded = false
	for p: Dictionary in pylons:
		p.up = false
		p.t = INF
	target = Vector3.INF
	_sound("power_on", data.font)
	events.append({ "kind": "done" })


func _drop_penitent(at: Vector3) -> void:
	var p := Vector3(at.x, 0.0, at.z)
	if not data.has("items"):
		data.items = {}
	data.items.penitent = { "name": "THE PENITENT", "at": p, "rect": [p.x - 0.7, p.z - 0.5, p.x + 0.7, p.z + 0.5] }
	items.penitent = "lying"
	var n := Node3D.new()
	n.position = p
	n.rotation.y = 0.6
	add_child(n)
	var st := Shapes.begin()
	shapes.ob(st, Vector3(-0.35, 0.03, 0), Vector3(0.5, 0.05, 0.05), Vector3.ZERO, "#3e2c1e")   # the haft, brass-bound
	for x: float in [-0.55, -0.32, -0.12]:
		shapes.ob(st, Vector3(x, 0.03, 0), Vector3(0.05, 0.06, 0.06), Vector3.ZERO, "#b8943a")
	shapes.ob(st, Vector3(0.15, 0.015, 0.06), Vector3(0.5, 0.02, 0.02), Vector3(0, -0.3, 0), "#5a5850")   # its chain, slack
	shapes.lathe(st, Vector3(0.52, 0.11, 0.18), [[0.0, -0.1], [0.1, -0.04], [0.11, 0.0], [0.09, 0.05], [0.04, 0.1], [0.0, 0.12]], Color("#b8943a"), 12)
	shapes.mesh(st, Grey.mat("#ffffff", "", true), n)
	var gs := Shapes.begin()
	shapes.ring(gs, Vector3(0.52, 0.11, 0.18), Vector3.UP, 0.0, 0.112, 0.012, Color.WHITE, 12)
	shapes.mesh(gs, _glow(Color("#7fe8ff"), 2.4), n)
	shapes.free_root()
	var l := OmniLight3D.new()
	l.light_color = Color("#7fd0ff")
	l.light_energy = 1.6
	l.omni_range = 4.0
	l.position = Vector3(0.5, 0.5, 0.2)
	n.add_child(l)
	_item_nodes.penitent = n


## The point `k` (0..1) of the way along `pts` by length.
static func _along(pts: Array, k: float) -> Vector3:
	var total := 0.0
	for i in range(1, pts.size()):
		total += (pts[i] as Vector3).distance_to(pts[i - 1])
	var want := k * total
	for i in range(1, pts.size()):
		var a: Vector3 = pts[i - 1]
		var b: Vector3 = pts[i]
		var l := a.distance_to(b)
		if want <= l or i == pts.size() - 1:
			return a.lerp(b, clampf(want / maxf(l, 1e-4), 0.0, 1.0))
		want -= l
	return pts[-1]


## Distance from `p` to the nearest channel (x z).
func channel_dist(p: Vector3) -> float:
	var best := INF
	for s: Array in data.channels:
		best = minf(best, Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), s[0], s[1]).distance_to(Vector2(p.x, p.z)))
	return best


## Each frame: `hunter` where the hunter is (he walks in: Edmund speaks); `feed_to` where the beams go now (his
## chest), INF for none.
func update(dt: float, hunter: Vector3, feed_to := Vector3.INF) -> void:
	if data.is_empty():
		return
	_t += dt
	if feed_to != Vector3.INF:
		target = feed_to
	if _freed_t >= 0.0:
		_freed_t += dt
		if _freed_t >= WAKE_AFTER:
			_freed_t = -1.0
			wake()
	for i in _lever_t.size():   # a thrown breaker springs back (not the cage's, once it's dead)
		if float(_lever_t[i]) >= 0.0:
			_lever_t[i] = float(_lever_t[i]) + dt
			if wiring[i] == "cage":
				_lever_t[i] = -1.0
			elif float(_lever_t[i]) > SPARK_T + 0.6:
				_lever_t[i] = -1.0
				(_levers[i] as Node3D).rotation.z = -0.5
				_sound("lift_clunk", data.breakers[i])
	for k in range(_sparks.size() - 1, -1, -1):
		var sp: Dictionary = _sparks[k]
		sp.t = float(sp.t) + dt
		var pts: Array = cables[int(sp.i)]
		var at := _along(pts, clampf(float(sp.t) / SPARK_T, 0.0, 1.0))
		(sp.mesh as MeshInstance3D).position = at
		if fx and randf() < dt * 40.0:
			fx.spawn(at, Vector3(randf_range(-1.0, 1.0), randf_range(-0.5, 1.0), randf_range(-1.0, 1.0)), 0.03, 0.25, Color("#bfe8ff"), 6.0, 2.0)
		if float(sp.t) >= SPARK_T:
			(sp.mesh as MeshInstance3D).queue_free()
			_sparks.remove_at(k)
			if wiring[int(sp.i)] != "cage":
				_harm(String(wiring[int(sp.i)]))
	if alarm_t >= 0.0:   # the alarm: the bell at first, the red light pulsing (fast, then slow), till he's dead
		alarm_t += dt
		var fast := alarm_t < 6.0
		var pulse := absf(sin(alarm_t * (7.0 if fast else 2.2)))
		for al: OmniLight3D in _alarm:
			al.light_energy = (2.6 if fast else 1.1) * pulse
		_bell_t -= dt
		if alarm_t < 5.0 and _bell_t <= 0.0:
			_bell_t = 0.42
			_sound("hand_bell", data.door_at + Vector3(-3.0, 3.0, 0))
	if _flare_t >= 0.0:
		_flare_t += dt
		if _flare_t >= FLARE_T:
			_flare_t = -1.0
			if not state in ["freed", "fight", "done"]:
				for p: Dictionary in pylons:
					p.up = false
	for k in range(_flashes.size() - 1, -1, -1):   # a bar lit by a jolt goes back to iron
		var f: Array = _flashes[k]
		f[1] = float(f[1]) - dt
		if float(f[1]) <= 0.0 or not cage_live:
			(f[0] as MeshInstance3D).material_override = _bar_dead
			_flashes.remove_at(k)
	if cage_live and _bars.is_visible_in_tree():   # the live bars: now and then a jolt runs up one, and a spark jumps off them
		if randf() < dt * 2.5 and _bar_meshes.size() > 0:
			var m: MeshInstance3D = _bar_meshes[randi() % _bar_meshes.size()]
			m.material_override = _bar_live
			_flashes.append([m, randf_range(0.05, 0.14)])
		if fx and randf() < dt * 3.0:
			fx.spawn(_on_bars(randf()) + Vector3(0, randf_range(0.4, 2.6), 0),
				Vector3(randf_range(-1.5, 1.5), 1.0, randf_range(-1.5, 1.5)), 0.04, 0.3, Color("#bfe8ff"), 4.0, 2.0)
	_cage_light.light_energy = 2.6
	if state == "open" and _in_room(hunter) and not met:
		met = true
		state = "asking"
		_say("edmund_first")
	# the pylons: their reboots, their lights, their beams
	for p: Dictionary in pylons:
		if not p.up and state == "fight":
			p.t = float(p.t) - dt
			if pain_t < 0.0 and float(p.t) <= 0.0:
				_reboot(p)
		var c: Vector3 = (p.at as Vector3) + Vector3(0, float(data.cap_y), 0)
		var lit := 1.0 if p.up else 0.0
		if not p.up and state == "fight" and float(p.t) < WARN_T:
			lit = 0.25 + 0.25 * signf(sin(_t * 18.0))   # flickering back
		var k := lit * (0.85 + 0.15 * sin(_t * 3.0 + c.x))
		(p.mat as StandardMaterial3D).albedo_color = CYAN * (0.3 + 1.4 * k) if lit > 0.0 else DEAD
		(p.light as OmniLight3D).light_energy = 1.4 * k
		var beam: MeshInstance3D = p.beam
		beam.visible = p.up and target != Vector3.INF and state != "done"
		if beam.visible:
			var d := target - c
			beam.position = c + d * 0.5
			beam.scale = Vector3(1, 1, d.length())
			beam.look_at(target, Vector3.UP if absf(d.normalized().y) < 0.99 else Vector3.RIGHT)
			var bm := p.beam_mat as StandardMaterial3D
			bm.albedo_color = Color(CYAN.r * 2.0, CYAN.g * 2.0, CYAN.b * 2.0, 0.55 + 0.35 * sin(_t * 20.0 + c.z))
	if pain_t >= 0.0:
		pain_t -= dt
		if pain_t < 0.0:
			for p: Dictionary in pylons:
				if state == "fight":
					_reboot(p)
			events.append({ "kind": "pain_end" })
	# the font
	var alive := state != "done"
	_orb.visible = alive
	_orb.rotation.y += dt * 0.8
	_orb.position.y = float((data.font as Vector3).y) + 2.55 + sin(_t * 1.3) * 0.12
	_font_light.light_energy = (6.0 + 1.0 * sin(_t * 2.0)) if alive else 0.4
	_well_mat.albedo_color = CYAN * (1.0 + 0.3 * sin(_t * 2.0)) if alive else DEAD
	# the cage's bars sinking into the dais
	if _bars_t >= 0.0:
		_bars_t += dt
		_bars.position.y = float((data.cage as Vector3).y) - 2.9 * smoothstep(0.0, 1.6, _bars_t)
		if _bars_t > 1.7:
			_bars.visible = false
			_bars_t = -1.0
	# the channels: dim, or flooding in phase three
	var glow := 0.6
	if (flooded and state == "fight") or _surge:
		channel_t -= dt
		match channel_phase:
			"":
				if channel_t <= 0.0:
					channel_phase = "warn"
					channel_t = CHANNEL_WARN
					_sound("lake_hum", data.font)
			"warn":
				glow = 0.8 + 1.2 * absf(sin(_t * 14.0))
				if channel_t <= 0.0:
					channel_phase = "burn"
					channel_t = CHANNEL_BURN
					_sound("zap", data.font)
					if channel_dist(hunter) < CHANNEL_W:
						events.append({ "kind": "burn", "dmg": CHANNEL_DMG })
			"burn":
				glow = 3.5
				if channel_t <= 0.0:
					channel_phase = ""
					channel_t = CHANNEL_EVERY - CHANNEL_WARN - CHANNEL_BURN
					_surge = false
	elif state == "done":
		glow = 0.0
	for ch: Array in _channels:
		(ch[1] as StandardMaterial3D).albedo_color = Color(CYAN.r * glow, CYAN.g * glow, CYAN.b * glow, 0.55) if glow > 0.0 else Color(0, 0, 0, 0)
