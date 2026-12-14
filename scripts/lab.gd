class_name Lab
extends Node3D

const REACH := 1.3
const TALK_R := 2.2
const BEHIND_THE_DOOR := Vector2(0.8, 2.2)
const BEFORE_THE_DOOR := Vector2(1.0, 1.0)
const CAP_HITS := 3
const CAP_R := 0.45
const REBOOT_T := 28.0
const REBOOT_T3 := 20.0
const PAIN_T := 15.0
const WARN_T := 3.0
const CHANNEL_EVERY := 7.0
const CHANNEL_WARN := 1.3
const CHANNEL_BURN := 0.9
const CHANNEL_DMG := 25.0
const CHANNEL_W := 0.55
const GIFTS := ["stout"]
const WANTS_ALE := "edmund_ramble_13"
const LOOSENED := "edmund_free"
const TAKE_PROMPTS := { "stout": "DRAW A BOTTLE OF THE LANTERN STOUT", "key": "LOOK IN THE BIBLE", "penitent": "TAKE THE PENITENT" }
const PENITENT_YAW := 0.6
const TAKE_CUES := { "penitent": { "big": true, "color": Color("#7fe8ff") } }
const WAKE_AFTER := 3.6
const CELLS := 5
const CELL_BACK := 6.0
const ARC_R := 0.85
const TOUCH_DMG := 25.0
const CELL_SAG := 0.08
const CELL_GAP := 0.9
const CELL_Y := 2.86
const BOLT_T := 0.14
const BOLT_W := 0.06
const BODY_Y := 1.2
const RAMBLE := ["edmund_ramble_01", "edmund_ramble_02", "edmund_ramble_03", "edmund_ramble_04", "edmund_ramble_05",
	"edmund_ramble_06", "edmund_ramble_07", "edmund_ramble_08", "edmund_ramble_09", "edmund_ramble_10", "edmund_ramble_11",
	"edmund_ramble_12", "edmund_ramble_13"]
const RAMBLE_GAP := [2.5, 5.5]
const CYAN := Color("#5ff2e0")
const DEAD := Color("#2a3a3a")

var data := {}
var gates: Gates
var sfx: Sfx
var fx: Fx
var state := "sealed"
var cage_live := true
var _freed_t := -1.0
var _bar_meshes: Array = []
var _bar_live: StandardMaterial3D
var _bar_dead: Material
var _flashes: Array = []
var cells: Array = []
var _cell_meshes: Array = []
var _cell_lit: StandardMaterial3D
var _bolts: Array = []
var _lamps_said := false
var _ale_asked := false
var _hunter_here := false
var _bolt_mat: StandardMaterial3D
var alarm_t := -1.0
var _alarm: Array = []
var _bell_t := 0.0
var solved := false
var powered := false
var met := false
var items := {}
var pylons: Array = []
var target := Vector3.INF
var pain_t := -1.0
var flooded := false
var channel_t := 0.0
var channel_phase := ""
var last_read := false
var events: Array = []
var ramble_i := 0
var _ramble_t := 4.0
var shapes := Shapes.new()
var _t := 0.0
var _bars: Node3D
var _cage_light: OmniLight3D
var _orb: MeshInstance3D
var _well_mat: StandardMaterial3D
var _font_light: OmniLight3D
var _channels: Array = []
var today: Array[Node] = []
var era: EraWorld
var _tanks: Array = []
var _item_nodes := {}


func setup(quest: Dictionary, gates_: Gates, sfx_: Sfx, fx_: Fx) -> Lab:
	data = quest.get("lab", {})
	gates = gates_
	sfx = sfx_
	fx = fx_
	if data.is_empty():
		return self
	for id: String in data.get("items", {}):
		items[id] = "hidden" if bool(data.items[id].get("hidden", false)) else Items.LYING
	cells.resize(CELLS)
	cells.fill(0.0)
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
	for s: Array in data.channels:
		var a: Vector2 = s[0]
		var b: Vector2 = s[1]
		var bm := BoxMesh.new()
		bm.size = Vector3(a.distance_to(b), 0.01, 0.2)
		var mat := _glow(CYAN, 0.6, 0.55)
		var mi := _mesh(bm, mat, Vector3((a.x + b.x) / 2.0, 0.045, (a.y + b.y) / 2.0))
		mi.rotation.y = -atan2(b.y - a.y, b.x - a.x)
		_channels.append([mi, mat])
	today = get_children()
	if _gate(int(data.door)).has("node"):
		today.append(_gate(int(data.door)).node)
	_bars = Node3D.new()
	_bars.position = data.cage
	(_gate(int(data.cage_gate)).get("node", self) as Node).add_child(_bars)
	_bar_live = _glow(Color("#bfe8ff"), 2.2, 0.95)
	_bar_dead = Grey.mat("#3a3c42")
	var bar_mat := _bar_dead
	var h: Vector2 = data.cage_half
	_cage_light = OmniLight3D.new()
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
	var n_x := roundi(h.x * 2.0 / 0.45)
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
	for y: float in [0.22, 2.78]:
		for e: Array in [[Vector3(0, y, -h.y), Vector3(h.x * 2.0 + 0.05, 0.06, 0.06)], [Vector3(0, y, h.y), Vector3(h.x * 2.0 + 0.05, 0.06, 0.06)],
				[Vector3(-h.x, y, 0), Vector3(0.06, 0.06, h.y * 2.0 + 0.05)], [Vector3(h.x, y, 0), Vector3(0.06, 0.06, h.y * 2.0 + 0.05)]]:
			var bm := BoxMesh.new()
			bm.size = e[1]
			_bar_meshes.append(_mesh(bm, bar_mat, e[0], _bars))
	_cell_lit = _glow(CYAN, 2.0)
	var glass := CylinderMesh.new()
	glass.top_radius = 0.06
	glass.bottom_radius = 0.06
	glass.height = 0.18
	glass.radial_segments = 8
	for i in CELLS:
		_cell_meshes.append(_mesh(glass, _cell_lit, _cell_at(i) - (data.cage as Vector3), _bars))
	_bolt_mat = _glow(Color("#bfe8ff"), 2.6)
	for t: Vector3 in data.tanks:
		var g := Node3D.new()
		g.position = t
		add_child(g)
		today.append(g)
		var cm := CylinderMesh.new()
		cm.top_radius = 0.55
		cm.bottom_radius = 0.55
		cm.height = 1.94
		_mesh(cm, _glow(Color("#3fa89a"), 0.7, 0.35), Vector3(0, 1.3, 0), g)
		var thing := BoxMesh.new()
		thing.size = Vector3(0.36, 0.7, 0.3)
		_mesh(thing, Grey.mat("#1c2a26"), Vector3(0, 1.2, 0), g).rotation = Vector3(0.3, 0.6, 0.2)
		var tl := OmniLight3D.new()
		tl.light_color = Color("#6fe8a0")
		tl.light_energy = 1.6
		tl.omni_range = 4.5
		tl.position = Vector3(0.9, 1.4, 0)
		g.add_child(tl)
		_tanks.append({ "at": t, "glass": g, "burst": false })
	var it: Dictionary = data.get("items", {})
	if it.has("key"):
		var n := Node3D.new()
		n.position = it.key.at
		n.rotation.y = 0.3
		add_child(n)
		var st := Shapes.begin()
		shapes.ob(st, Vector3(0, 0.05, 0), Vector3(0.26, 0.1, 0.36), Vector3.ZERO, "#1a1416")
		shapes.ob(st, Vector3(0, 0.101, 0), Vector3(0.03, 0.004, 0.16), Vector3.ZERO, "#b8943a")
		shapes.ob(st, Vector3(0, 0.101, -0.03), Vector3(0.1, 0.004, 0.03), Vector3.ZERO, "#b8943a")
		shapes.ob(st, Vector3(0.132, 0.05, 0), Vector3(0.01, 0.085, 0.34), Vector3.ZERO, "#d8ccae")
		shapes.mesh(st, Grey.mat("#ffffff", "", true), n)
		n.visible = items.key != "hidden"
		_item_nodes.key = n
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
		var gl := OmniLight3D.new()
		gl.light_color = Color("#ffd89a")
		gl.light_energy = 0.8
		gl.omni_range = 1.2
		gl.position = Vector3(0, 0.25, 0)
		n.add_child(gl)
		_item_nodes.ring = n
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
	if _gate(int(data.cage_gate)).has("node"):
		today.append(_gate(int(data.cage_gate)).node)


func _sound(cue: String, at: Vector3) -> void:
	if sfx and not walled_off():
		sfx.play(cue, at)


func _say(line: String) -> void:
	events.append({ "kind": "say", "line": line })


func _gate(id: int) -> Dictionary:
	return gates.by_id(id) if gates else {}


func near(pos: Vector3) -> Dictionary:
	if data.is_empty():
		return {}
	var door: Vector3 = data.door_at
	if state == "sealed" and solved and powered and Vector2(pos.x - door.x, pos.z - door.z).length() < 2.2 and not walled_off():
		return { "prompt": "OPEN THE DOOR", "use": open_door, "ok": true }
	if walled_off() and _in_room(pos):
		return {}
	var pick := Items.offer(items, data.get("items", {}), pos, REACH, take, TAKE_PROMPTS, "TAKE %s")
	if not pick.is_empty():
		return pick
	if state in ["asking", "told"] and _in_room(pos):
		if cage_dist(pos) < TALK_R:
			if items.get("stout", "") == Items.CARRIED:
				return { "prompt": "GIVE HIM THE LANTERN STOUT", "use": give.bind("stout"), "ok": true }
			if items.get("key", "") == Items.CARRIED:
				return { "prompt": "UNLOCK THE CAGE", "use": _try_the_key.bind(pos), "ok": true }
	if state == "done" and not last_read:
		var d: Vector3 = data.desk
		if Vector2(pos.x - d.x, pos.z - d.z).length() < 1.6:
			return { "prompt": "READ THE TORN PAGE", "use": read_last, "ok": true }
	return {}


static func _short(id: String) -> String:
	return { "stout": "LANTERN STOUT", "beads": "BEADS", "psalter": "PSALTER" }.get(id, id.to_upper())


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


func cage_dist(pos: Vector3) -> float:
	var h: Vector2 = data.cage_half
	var c: Vector3 = data.cage
	return Vector2(maxf(0.0, absf(pos.x - c.x) - h.x), maxf(0.0, absf(pos.z - c.z) - h.y)).length()


func smothers(pos: Vector3, burning: bool) -> bool:
	return _in_room(pos) and not burning


func walled_off() -> bool:
	return era != null and era.cave_open


func still_sealed() -> bool:
	return state == "sealed" and not bool(_gate(int(data.door)).get("open", false))


func walls_in(pos: Vector3) -> bool:
	return still_sealed() and not walled_off() and behind_the_door(pos)


func behind_the_door(pos: Vector3) -> bool:
	var door: Vector3 = data.door_at
	return _in_room(pos) or (absf(pos.z - door.z) < BEHIND_THE_DOOR.y and pos.x < door.x + BEHIND_THE_DOOR.x)


func before_the_door(pos: Vector3) -> Vector3:
	var door: Vector3 = data.door_at
	return Vector3(door.x + BEFORE_THE_DOOR.x, pos.y, clampf(pos.z, door.z - BEFORE_THE_DOOR.y, door.z + BEFORE_THE_DOOR.y))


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
	events.append({ "kind": "door", "shake": 0.4 })


func take(id: String) -> void:
	Items.take(items, data.get("items", {}), id, sfx, events, _item_nodes, TAKE_CUES.get(id, {}))


func reveal(id: String) -> void:
	if items.get(id, "") != "hidden":
		return
	items[id] = Items.LYING
	if _item_nodes.has(id):
		(_item_nodes[id] as Node3D).visible = true


func carried() -> Array:
	return Items.carried(items)


func given_count() -> int:
	return items.values().filter(func(v: String) -> bool: return v == "given").size()


func give(id: String) -> void:
	if items.get(id, "") != Items.CARRIED or not state in ["asking", "told"]:
		return
	items[id] = "given"
	_sound("key_pickup", data.cage)
	events.append({ "kind": "given", "id": id })
	if given_count() >= GIFTS.size() and state == "asking":
		state = "told"
		events.append({ "kind": "say_after", "line": LOOSENED })


func ramble(dt: float, hunter: Vector3, quiet: bool) -> String:
	if state != "asking" or not quiet or walled_off() or not _in_room(hunter):
		return ""
	_ramble_t -= dt
	if _ramble_t > 0.0:
		return ""
	_ramble_t = randf_range(RAMBLE_GAP[0], RAMBLE_GAP[1])
	ramble_i += 1
	return RAMBLE[(ramble_i - 1) % RAMBLE.size()]


func _try_the_key(at: Vector3) -> void:
	if cage_live:
		touch_bars(at)
	elif state == "told":
		unlock()
	else:
		_wants_his_ale()


func _wants_his_ale() -> void:
	_sound("door_try_locked", data.cage)
	if not _ale_asked:
		_ale_asked = true
		_say(WANTS_ALE)


func cut_power() -> void:
	if not cage_live:
		return
	cage_live = false
	cells.fill(CELL_BACK)
	_sound("zap", data.cage)
	for m: MeshInstance3D in _bar_meshes:
		m.material_override = _bar_dead
	if fx:
		fx.burst((data.cage as Vector3) + Vector3(0, 2.8, 0), 20, { "colors": "zap", "speed": 4.0, "up": 1.0, "size": [0.02, 0.05], "life": [0.2, 0.5] })
	events.append({ "kind": "power_cut", "shake": 0.15 })


func arc(at: Vector3) -> bool:
	if not cage_live or cage_dist(at) > ARC_R:
		return false
	var spent := _lit_cell_nearest(at)
	cells[spent] = CELL_BACK
	_sound("zap", at)
	_bolt(_cell_at(spent), _bar_point(at) + Vector3(0, BODY_Y, 0))
	if fx:
		fx.burst(_bar_point(at) + Vector3(0, BODY_Y, 0), 16, { "colors": "zap", "speed": 5.0, "up": 1.0, "size": [0.02, 0.06], "life": [0.15, 0.4] })
		fx.flash(_cell_at(spent), CYAN, 4.0, 0.25, 5.0)
	events.append({ "kind": "arc", "at": at, "cell": spent })
	if not _lamps_said and _hunter_here and state in ["asking", "told"] and items.get("key", "") == Items.CARRIED:
		_lamps_said = true
		events.append({ "kind": "say_after", "line": "edmund_bars" })
	if not cells.has(0.0):
		cut_power()
	return true


func _cell_at(i: int) -> Vector3:
	var h: Vector2 = data.cage_half
	return (data.cage as Vector3) + Vector3((i - (CELLS - 1) / 2.0) * CELL_GAP, CELL_Y, h.y)


func _lit_cell_nearest(at: Vector3) -> int:
	var nearest := -1
	for i in CELLS:
		if float(cells[i]) == 0.0 and (nearest < 0 or _cell_at(i).distance_to(at) < _cell_at(nearest).distance_to(at)):
			nearest = i
	return nearest


func _bolt(from: Vector3, to: Vector3) -> void:
	var bm := BoxMesh.new()
	bm.size = Vector3(BOLT_W, BOLT_W, from.distance_to(to))
	var mi := _mesh(bm, _bolt_mat, (from + to) / 2.0)
	mi.look_at_from_position((from + to) / 2.0, to, Vector3.RIGHT if absf((to - from).normalized().y) > 0.99 else Vector3.UP)
	_bolts.append([mi, BOLT_T])


func _relit(i: int) -> void:
	_sound("cell_pulse", _cell_at(i))
	if fx and not walled_off():
		fx.flash(_cell_at(i), CYAN, 2.0, 0.3, 4.0)


func _bar_point(at: Vector3) -> Vector3:
	var h: Vector2 = data.cage_half
	var c: Vector3 = data.cage
	return Vector3(clampf(at.x, c.x - h.x, c.x + h.x), 0, clampf(at.z, c.z - h.y, c.z + h.y))


func touch_bars(at: Vector3) -> void:
	if arc(_bar_point(at)):
		events.append({ "kind": "shocked", "dmg": TOUCH_DMG })


func unlock() -> void:
	if state != "told" or cage_live or items.get("key", "") != Items.CARRIED:
		return
	items.key = "given"
	_sound("key_unlock", data.cage)
	_free()


func wake() -> void:
	for p: Dictionary in pylons:
		if not p.up:
			_reboot(p)
	events.append({ "kind": "woke", "shake": 0.5 })


func read_last() -> void:
	last_read = true
	_say("notes_anselm_last")


func fed() -> int:
	return pylons.filter(func(p: Dictionary) -> bool: return p.up).size()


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
	events.append({ "kind": "pylon", "i": i, "rammed": rammed, "shake": 0.3 })
	if fed() > 0:
		return
	if state == "fight":
		pain_t = PAIN_T
		for q: Dictionary in pylons:
			q.t = PAIN_T
		events.append({ "kind": "pain" })


func _trap() -> void:
	var g := _gate(int(data.door))
	if not g.is_empty() and gates:
		gates.close(g)
	_sound("door_strain", data.door_at)
	_sound("lift_clunk", data.door_at)
	_sound("lock_break", data.door_at)
	alarm_t = 0.0
	events.append({ "kind": "trapped", "shake": 0.5 })


func _free() -> void:
	_trap()
	state = "freed"
	_freed_t = 0.0
	var g := _gate(int(data.cage_gate))
	if not g.is_empty():
		gates.open(g)
	_sound("lift_clunk", data.cage)
	events.append({ "kind": "freed" })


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


func burst_tanks() -> void:
	var at: Array = []
	for t: Dictionary in _tanks:
		if t.burst:
			continue
		_burst(t)
		at.append((t.at as Vector3) + Vector3(1.4, 0, 0))
	events.append({ "kind": "tanks", "at": at })


func tank_near(p: Vector3, r: float) -> int:
	for i in _tanks.size():
		var t: Dictionary = _tanks[i]
		if not t.burst and Vector2(p.x - (t.at as Vector3).x, p.z - (t.at as Vector3).z).length() < r:
			return i
	return -1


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
	_sound("splash_large", c)
	if fx:
		fx.burst(c, 30, { "colors": "ice", "speed": 5.0, "up": 1.5, "size": [0.03, 0.08], "life": [0.4, 1.0], "grav": 9.0 })


func flood() -> void:
	flooded = true
	channel_t = 2.0


func finish(at := Vector3.INF) -> void:
	if at != Vector3.INF:
		_drop_penitent(at)
	state = "done"
	alarm_t = -1.0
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
	items.penitent = Items.LYING
	var n := WeaponLooks.penitent_lying()
	n.position = p
	n.rotation.y = PENITENT_YAW
	add_child(n)
	_item_nodes.penitent = n


func channel_dist(p: Vector3) -> float:
	var best := INF
	for s: Array in data.channels:
		best = minf(best, Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), s[0], s[1]).distance_to(Vector2(p.x, p.z)))
	return best


func update(dt: float, hunter: Vector3, feed_to := Vector3.INF) -> void:
	if data.is_empty():
		return
	_t += dt
	_hunter_here = _in_room(hunter) and not walled_off()
	if feed_to != Vector3.INF:
		target = feed_to
	if _freed_t >= 0.0:
		_freed_t += dt
		if _freed_t >= WAKE_AFTER:
			_freed_t = -1.0
			wake()
	if alarm_t >= 0.0:
		alarm_t += dt
		var fast := alarm_t < 6.0
		var pulse := absf(sin(alarm_t * (7.0 if fast else 2.2)))
		for al: OmniLight3D in _alarm:
			al.light_energy = (2.6 if fast else 1.1) * pulse
		_bell_t -= dt
		if alarm_t < 5.0 and _bell_t <= 0.0:
			_bell_t = 0.42
			_sound("hand_bell", data.door_at + Vector3(-3.0, 3.0, 0))
	for k in range(_flashes.size() - 1, -1, -1):
		var f: Array = _flashes[k]
		f[1] = float(f[1]) - dt
		if float(f[1]) <= 0.0 or not cage_live:
			(f[0] as MeshInstance3D).material_override = _bar_dead
			_flashes.remove_at(k)
	if cage_live and _bars.is_visible_in_tree() and not walled_off():
		if randf() < dt * 2.5 and _bar_meshes.size() > 0:
			var m: MeshInstance3D = _bar_meshes[randi() % _bar_meshes.size()]
			m.material_override = _bar_live
			_flashes.append([m, randf_range(0.05, 0.14)])
		if fx and randf() < dt * 3.0:
			fx.spawn(_on_bars(randf()) + Vector3(0, randf_range(0.4, 2.6), 0),
				Vector3(randf_range(-1.5, 1.5), 1.0, randf_range(-1.5, 1.5)), 0.04, 0.3, Color("#bfe8ff"), 4.0, 2.0)
	if cage_live:
		for i in CELLS:
			var burnt := float(cells[i]) > 0.0
			cells[i] = maxf(0.0, float(cells[i]) - dt)
			if burnt and float(cells[i]) == 0.0:
				_relit(i)
	for k in range(_bolts.size() - 1, -1, -1):
		_bolts[k][1] = float(_bolts[k][1]) - dt
		if float(_bolts[k][1]) <= 0.0:
			(_bolts[k][0] as MeshInstance3D).queue_free()
			_bolts.remove_at(k)
	for i in _cell_meshes.size():
		(_cell_meshes[i] as MeshInstance3D).material_override = _cell_lit if float(cells[i]) == 0.0 else _bar_dead
	_cage_light.light_energy = 2.6 * (1.0 - CELL_SAG * (CELLS - cells.count(0.0)))
	if state == "open" and _hunter_here and not met:
		met = true
		state = "asking"
		_say("edmund_first")
	for p: Dictionary in pylons:
		if not p.up and state == "fight":
			p.t = float(p.t) - dt
			if pain_t < 0.0 and float(p.t) <= 0.0:
				_reboot(p)
		var c: Vector3 = (p.at as Vector3) + Vector3(0, float(data.cap_y), 0)
		var lit := 1.0 if p.up else 0.0
		if not p.up and state == "fight" and float(p.t) < WARN_T:
			lit = 0.25 + 0.25 * signf(sin(_t * 18.0))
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
	var alive := state != "done"
	_orb.visible = alive
	_orb.rotation.y += dt * 0.8
	_orb.position.y = float((data.font as Vector3).y) + 2.55 + sin(_t * 1.3) * 0.12
	_font_light.light_energy = (6.0 + 1.0 * sin(_t * 2.0)) if alive else 0.4
	_well_mat.albedo_color = CYAN * (1.0 + 0.3 * sin(_t * 2.0)) if alive else DEAD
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
