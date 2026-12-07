class_name Lab
extends Node3D
## Anselm's laboratory beyond the sealed door, and the quest to free Brother Edmund (spec
## docs/superpowers/specs/2026-12-06-edmund-lab-design.md; the room is LabDress).
##
## The door: the four brothers turned right (MonkLock) and the mill's power on, E opens it: the motor strains, the
## bar inside snaps, the leaves slide apart (Gates "sealed"). Inside, Edmund in his cage asks for three things (his
## things: the Lantern Stout from the inn's brewhouse, his beads from his old cell, his psalter from the vestry);
## given all three, he says how: break the lights on the three pylons. Each pylon's capacitor takes CAP_HITS arrows
## (`shot`, Game, as the mill's log); the last down, the cage falls and Edmund comes out, and turns (Edmund).
##
## The fight's mechanic is here: while any pylon is up its beam feeds him and he feels nothing (Edmund reads
## `fed()`); all three down at once (shot, or his charge into one: `overload`), he's in pain for PAIN_T, then they
## all come back. One down alone comes back after REBOOT_T. In phase three (`flood`) the floor's channels flare
## every CHANNEL_EVERY s: whoever's on them burns.
##
## `near` gives the prompt ({ prompt, use, ok }); `events` ({ kind, ... }): "say" { line }, "door", "took" { id },
## "given" { id }, "pylon" { i, rammed }, "freed", "pain", "pain_end", "tanks" { at: [Vector3] }, "burn" { dmg },
## "done".

const REACH := 1.3
const TALK_R := 3.6             # from the cage's middle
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
const GIFTS := ["stout", "beads", "psalter"]
const CYAN := Color("#5ff2e0")
const DEAD := Color("#2a3a3a")

var data := {}
var gates: Gates
var sfx: Sfx
var fx: Fx
var state := "sealed"           # sealed, open, asking, told, freed, fight, done
var solved := false             # the four brothers turned right (Game, from MonkLock)
var powered := false            # the mill's running (Game, from Mill)
var met := false
var items := {}                 # gift id -> "lying" | "carried" | "given"
var pylons: Array = []          # { at, up, hits, t, cap, mat, light, beam, beam_mat }
var target := Vector3.INF       # where the beams go (the cage, then him); INF: none
var pain_t := -1.0
var flooded := false
var channel_t := 0.0
var channel_phase := ""         # "", "warn", "burn"
var last_read := false          # Anselm's last page, read
var events: Array = []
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


func setup(quest: Dictionary, gates_: Gates, sfx_: Sfx, fx_: Fx) -> Lab:
	data = quest.get("lab", {})
	gates = gates_
	sfx = sfx_
	fx = fx_
	if data.is_empty():
		return self
	for id: String in data.get("items", {}):
		items[id] = "lying"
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
		pylons.append({ "at": p, "up": true, "hits": 0, "t": 0.0, "cap": cap, "mat": mat, "light": light, "beam": beam, "beam_mat": beam_mat })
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
	# the cage's bars of light, and rings top and bottom
	_bars = Node3D.new()
	_bars.position = data.cage
	add_child(_bars)
	var bar_mat := _glow(CYAN, 2.4, 0.9)
	_cage_light = OmniLight3D.new()   # over the cage, on him: he's seen from across the room
	_cage_light.light_color = Color("#d8fbff")
	_cage_light.light_energy = 3.5
	_cage_light.omni_range = 6.5
	_cage_light.position = Vector3(0, 3.0, 0.4)
	_bars.add_child(_cage_light)
	var r := float(data.cage_r)
	for k in 16:
		var a := TAU * k / 16.0
		var bm := BoxMesh.new()
		bm.size = Vector3(0.05, 2.6, 0.05)
		_mesh(bm, bar_mat, Vector3(cos(a) * r, 1.48, sin(a) * r), _bars)
	for y: float in [0.22, 2.78]:
		var tm := TorusMesh.new()
		tm.inner_radius = r - 0.04
		tm.outer_radius = r + 0.04
		_mesh(tm, bar_mat, Vector3(0, y, 0), _bars)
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
	# his things, where they lie (the stout's cask is the map's)
	var it: Dictionary = data.get("items", {})
	if it.has("beads"):
		var n := Node3D.new()
		n.position = it.beads.at
		add_child(n)
		var st := Shapes.begin()
		for k in 14:
			var a := TAU * k / 14.0
			shapes.ob(st, Vector3(cos(a) * 0.09, 0.012, sin(a) * 0.06), Vector3(0.022, 0.022, 0.022), Vector3.ZERO, "#3a2a1c")
		shapes.ob(st, Vector3(0.15, 0.01, 0), Vector3(0.07, 0.015, 0.02), Vector3.ZERO, "#8a7444")
		shapes.ob(st, Vector3(0.15, 0.01, 0), Vector3(0.02, 0.015, 0.05), Vector3.ZERO, "#8a7444")
		shapes.mesh(st, Grey.mat("#ffffff", "", true), n)
		n.scale = Vector3.ONE * 1.6
		_item_nodes.beads = n
	if it.has("psalter"):
		var n := Node3D.new()
		n.position = it.psalter.at
		n.rotation.y = 0.4
		add_child(n)
		var st := Shapes.begin()
		shapes.ob(st, Vector3(0, 0.03, 0), Vector3(0.22, 0.05, 0.3), Vector3.ZERO, "#3a1e18")
		shapes.ob(st, Vector3(0.005, 0.03, 0), Vector3(0.2, 0.035, 0.29), Vector3.ZERO, "#d8ccae")
		shapes.ob(st, Vector3(0, 0.057, 0), Vector3(0.04, 0.004, 0.18), Vector3.ZERO, "#8a7444")
		shapes.mesh(st, Grey.mat("#ffffff", "", true), n)
		_item_nodes.psalter = n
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
			var nm := "DRAW A BOTTLE OF THE LANTERN STOUT" if id == "stout" else "TAKE %s" % data.items[id].name
			if id == "penitent":
				nm = "TAKE THE PENITENT"
			return { "prompt": nm, "use": take.bind(id), "ok": true }
	if state in ["asking", "told"] and _in_room(pos):
		var c: Vector3 = data.cage
		if Vector2(pos.x - c.x, pos.z - c.z).length() < TALK_R:
			for id: String in GIFTS:
				if items.get(id, "") == "carried":
					return { "prompt": "GIVE HIM THE %s" % _short(id), "use": give.bind(id), "ok": true }
			return { "prompt": "SPEAK WITH BROTHER EDMUND", "use": talk, "ok": true }
	if state == "done" and not last_read:
		var d: Vector3 = data.desk
		if Vector2(pos.x - d.x, pos.z - d.z).length() < 1.6:
			return { "prompt": "READ THE TORN PAGE", "use": read_last, "ok": true }
	return {}


static func _short(id: String) -> String:
	return { "stout": "LANTERN STOUT", "beads": "BEADS", "psalter": "PSALTER" }.get(id, id.to_upper())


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
	_say("edmund_given_" + id)
	if given_count() >= GIFTS.size() and state == "asking":
		state = "told"
		events.append({ "kind": "say_after", "line": "edmund_free" })


## Spoken to: what he still needs (the first of them), or how to free him once he has it all.
func talk() -> void:
	if state == "told":
		_say("edmund_free")
		return
	for id: String in GIFTS:
		if items.get(id, "") != "given":
			_say("edmund_need_" + id)
			return


func read_last() -> void:
	last_read = true
	_say("notes_anselm_last")


## Whether the beams still feed him (how many pylons are up).
func fed() -> int:
	return pylons.filter(func(p: Dictionary) -> bool: return p.up).size()


## An arrow's step through the air (p0 to p1): if it strikes a lit capacitor (they can be shot once he's said how,
## and in the fight), it's spent there. Returns whether it struck.
func shot(p0: Vector3, p1: Vector3) -> bool:
	if not state in ["told", "fight"]:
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
		if state == "told" and fed() == 2:
			_say("edmund_pylon")
		return
	if state == "told":
		_free()
	elif state == "fight":
		pain_t = PAIN_T
		for q: Dictionary in pylons:
			q.t = PAIN_T
		events.append({ "kind": "pain" })


func _free() -> void:
	state = "freed"
	_bars_t = 0.0
	var g := _gate(int(data.cage_gate))
	if not g.is_empty():
		gates.open(g)
	_sound("lift_clunk", data.cage)
	events.append({ "kind": "freed" })


## The fight begins (he's turned): the pylons all come back and feed him.
func start_fight() -> void:
	state = "fight"
	for p: Dictionary in pylons:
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
		t.burst = true
		(t.glass as Node3D).visible = false
		var c: Vector3 = (t.at as Vector3) + Vector3(0, 1.2, 0)
		_sound("shatter", c)
		_sound("lurker_splash", c)
		if fx:
			fx.burst(c, 30, { "colors": "ice", "speed": 5.0, "up": 1.5, "size": [0.03, 0.08], "life": [0.4, 1.0], "grav": 9.0 })
		at.append((t.at as Vector3) + Vector3(1.4, 0, 0))
	events.append({ "kind": "tanks", "at": at })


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
	if state == "open" and _in_room(hunter) and not met:
		met = true
		state = "asking"
		_say("edmund_first")
		events.append({ "kind": "say_after", "line": "edmund_needs" })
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
	if flooded and state == "fight":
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
	elif state == "done":
		glow = 0.0
	for ch: Array in _channels:
		(ch[1] as StandardMaterial3D).albedo_color = Color(CYAN.r * glow, CYAN.g * glow, CYAN.b * glow, 0.55) if glow > 0.0 else Color(0, 0, 0, 0)
