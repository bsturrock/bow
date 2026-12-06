class_name LabDress
extends ChapelDress
## Anselm's laboratory, beyond the sealed door (user, 2026-12-06: "an alienish laboratory where the brother who
## went crazy is locked up in a cell ... this room also has to function and be designed as a boss arena"; spec
## docs/superpowers/specs/2026-12-06-edmund-lab-design.md). Built off the map like the Undercroft, west of its
## antechamber: under the lake's shore. The church's stone with the thing's metal grown into it.
##
## One room (28 x 26), so it fights as an arena: the font in the middle (Forma lab_font: it can't be walked through,
## the fight goes round it), three pylons round it (lab_pylon) whose capacitors feed whatever's tied to them, the
## cage on its dais in the north-west where Edmund is kept, specimen tanks along the west wall, three stone piers to
## break a charge on, Anselm's desk and shelves by the north wall, the operating table south-east, and Anselm
## himself under the bar he braced across the door. Grooves run from the font to the pylons and the cage (Lab lights
## them). What moves or glows is Lab's: the capacitors, the beams, the cage's bars, the tanks' glass, the font's well.
## Coordinates are the building's own (x east, z south).

const FONT := Vector2(12.5, 13.0)
const FONT_R := 2.25
const PYLONS := [Vector2(12.5, 6.0), Vector2(6.44, 16.5), Vector2(18.56, 16.5)]
const PYLON_R := 0.6
const CAP_Y := 2.75             # the capacitor's middle, in its cradle
const CAGE := Vector2(4.6, 4.6)
const CAGE_R := 1.3
const TANKS := [Vector2(1.0, 10.0), Vector2(1.0, 13.5), Vector2(1.0, 17.0), Vector2(1.0, 20.5)]
const PIERS := [Vector2(22.0, 6.0), Vector2(5.0, 22.0), Vector2(20.5, 21.5)]
const DOOR_Z := 13.0
const METAL := "#22242a"
const METAL_LIGHT := "#34373e"
const COPPER := "#7a4a2e"
const PORCELAIN := "#d8d4c8"
const PIER := "#4a4743"
const PAINT := "#5a1a16"         # the scripture on the walls, in something dark red
const ROBE := "#1c1a1e"


static func dress(mb_: MapBuilder, key: String, o_: Vector2) -> void:
	var d := LabDress.new()
	d.mb = mb_
	d.g = key
	d.o = o_
	d.rng.seed = 121
	d._font()
	d._pylons()
	d._channels()
	d._cage()
	d._tanks()
	d._piers()
	d._desk()
	d._table()
	d._anselm()
	d._scripture()
	d._odds()
	var w := func(p: Vector2) -> Vector3: return Vector3(o_.x + p.x, 0, o_.y + p.y)
	mb_.quest.lab = {
		"room": key, "rect": [o_.x, o_.y, o_.x + 28.0, o_.y + 26.0],
		"door": MapBuilder.LAB_DOOR, "cage_gate": MapBuilder.LAB_CAGE,
		"door_at": Vector3(o_.x + 28.0, 0, o_.y + DOOR_Z),
		"font": w.call(FONT), "font_r": FONT_R,
		"pylons": PYLONS.map(func(p: Vector2) -> Vector3: return w.call(p)), "cap_y": CAP_Y,
		"cage": w.call(CAGE), "cage_r": CAGE_R,
		"tanks": TANKS.map(func(p: Vector2) -> Vector3: return w.call(p)),
		"piers": PIERS.map(func(p: Vector2) -> Vector3: return w.call(p)),
		"channels": d._channel_lines().map(func(s: Array) -> Array: return [o_ + s[0], o_ + s[1]]),
		"desk": w.call(Vector2(23.0, 1.0)),
	}


## The font: the ring round its well (Forma), its collider, the plates bolted over the flags round it.
func _font() -> void:
	mb.model(g, "lab_font", W(FONT.x, 0, FONT.y))
	mb.circle(o.x + FONT.x, o.y + FONT.y, FONT_R, 1.0, "stone")
	for k in 16:   # plates round it, a hand apart
		var a := TAU * (k + 0.5) / 16.0
		var c := FONT + Vector2(cos(a), sin(a)) * 3.5
		_ob(Vector3(c.x, 0.032, c.y), Vector3(1.1, 0.02, 1.25), Vector3(0, -a, 0), METAL if k % 2 == 0 else "#26282e")
		for s: float in [-0.4, 0.4]:   # its bolts
			var b := c + Vector2(cos(a), sin(a)) * s
			_ob(Vector3(b.x, 0.05, b.y), Vector3(0.06, 0.02, 0.06), Vector3.ZERO, METAL_LIGHT)


## The pylons (Forma), each a collider, a cable up from its head to the ceiling and over to the door's.
func _pylons() -> void:
	var hub := Vector2(24.5, 10.6)
	for i in PYLONS.size():
		var p: Vector2 = PYLONS[i]
		mb.model(g, "lab_pylon", W(p.x, 0, p.y), Vector3(0, 0.3 * i, 0))
		mb.circle(o.x + p.x, o.y + p.y, PYLON_R, 3.2, "stone")
		_ob(Vector3(p.x, 4.15, p.y), Vector3(0.07, 1.7, 0.07), Vector3.ZERO, COPPER)
		_run(Vector3(p.x, 4.95, p.y), Vector3(hub.x, 4.95, hub.y))
	_run(Vector3(hub.x, 4.95, hub.y), Vector3(27.7, 4.95, hub.y))
	for k in 5:   # porcelain cleats along the run to the door
		_ob(Vector3(25.0 + k * 0.6, 4.88, hub.y), Vector3(0.1, 0.1, 0.1), Vector3.ZERO, PORCELAIN)
	# the monks' mark on it all: a crucifix nailed to the north pylon's column, facing the room
	var n: Vector2 = PYLONS[0]
	_ob(Vector3(n.x, 1.55, n.y + 0.29), Vector3(0.06, 0.55, 0.03), Vector3(0.12, 0, 0), "#6a5236")
	_ob(Vector3(n.x, 1.68, n.y + 0.3), Vector3(0.3, 0.06, 0.03), Vector3(0.12, 0, 0), "#6a5236")


## A copper cable straight from `a` to `b` (along the ceiling).
func _run(a: Vector3, b: Vector3) -> void:
	var d := b - a
	_ob((a + b) / 2.0, Vector3(d.length() + 0.07, 0.07, 0.07), Vector3(0, -atan2(d.z, d.x), 0), COPPER)


## The grooves from the font out to each pylon and to the cage: dark channels in the floor (Lab lights them).
func _channel_lines() -> Array:
	var out: Array = []
	for t: Vector2 in PYLONS + [CAGE]:
		var dir := (t - FONT).normalized()
		var far := (PYLON_R + 0.25) if t != CAGE else 2.1
		out.append([FONT + dir * (FONT_R + 0.15), t - dir * far])
	return out


func _channels() -> void:
	for s: Array in _channel_lines():
		var a: Vector2 = s[0]
		var b: Vector2 = s[1]
		var d := b - a
		var m := (a + b) / 2.0
		_ob(Vector3(m.x, 0.029, m.y), Vector3(d.length(), 0.012, 0.34), Vector3(0, -atan2(d.y, d.x), 0), "#141518")
		for side: float in [-1.0, 1.0]:   # its lips, metal
			var n := Vector2(-d.y, d.x).normalized() * side * 0.23
			_ob(Vector3(m.x + n.x, 0.036, m.y + n.y), Vector3(d.length(), 0.026, 0.1), Vector3(0, -atan2(d.y, d.x), 0), METAL_LIGHT)


## The cage's dais: a round step of the thing's metal, a ring of rivets, the monks' candles round its foot (lit:
## someone still tends them? Edmund can't reach). The bars are Lab's; their collider's the gate LAB_CAGE.
func _cage() -> void:
	_round(CAGE.x, CAGE.y, 2.0, 0.18, METAL, 0.0, "furn")
	_round(CAGE.x, CAGE.y, 1.55, 0.06, "#1a1b1f", 0.18, "furn")
	for k in 12:
		var a := TAU * k / 12.0
		_ob(Vector3(CAGE.x + cos(a) * 1.8, 0.19, CAGE.y + sin(a) * 1.8), Vector3(0.07, 0.03, 0.07), Vector3.ZERO, METAL_LIGHT)
	for k in 7:
		var a := 0.9 + k * 0.32
		_candle(CAGE.x + cos(a) * 2.3, CAGE.y + sin(a) * 2.3, 0.0, 0.045, rng.randf_range(0.1, 0.24), true)
	_light(CAGE.x + 1.8, 0.6, CAGE.y + 1.8, "ffb46a", 1.4, 4.0)
	var r := R(CAGE.x - CAGE_R - 0.1, CAGE.y - CAGE_R - 0.1, CAGE.x + CAGE_R + 0.1, CAGE.y + CAGE_R + 0.1)
	mb._late_gates.append({ "id": MapBuilder.LAB_CAGE, "between": [g, g], "name": "The cage", "style": "cage", "cost": 0, "lock": "cage",
		"at": Vector2(o.x + CAGE.x, o.y + CAGE.y), "axis": "x", "width": CAGE_R * 2.0, "building": "", "rect": r,
		"collider": { "type": "box", "min": [r[0], r[1]], "max": [r[2], r[3]], "h": 3.0, "kind": "prop", "surface": "metal" } })


## The specimen tanks' plinths and caps (the glass and what's in it are Lab's: they burst), and their colliders.
func _tanks() -> void:
	for t: Vector2 in TANKS:
		_round(t.x, t.y, 0.62, 0.32, METAL, 0.0, "furn")
		_round(t.x, t.y, 0.62, 0.18, METAL, 2.28, "furn")
		for k in 3:   # its frame: the cap stands on it when the glass is gone
			var ang := TAU * k / 3.0 + 0.5
			_ob(Vector3(t.x + cos(ang) * 0.58, 1.3, t.y + sin(ang) * 0.58), Vector3(0.06, 1.96, 0.06), Vector3.ZERO, METAL_LIGHT)
		_ob(Vector3(t.x - 0.3, 2.75, t.y), Vector3(0.07, 0.5, 0.07), Vector3.ZERO, COPPER)   # its feed, up into the wall's cable
		mb.circle(o.x + t.x, o.y + t.y, 0.65, 2.5, "prop", { "surface": "metal" })
	_run(Vector3(0.7, 3.0, TANKS[0].y), Vector3(0.7, 3.0, TANKS[-1].y))


## Three stone piers holding the vault up (and stopping a charge).
func _piers() -> void:
	for p: Vector2 in PIERS:
		_box(p.x - 0.55, p.y - 0.55, p.x + 0.55, p.y + 0.55, 5.0, PIER, 0.0, "wall")
		_box(p.x - 0.68, p.y - 0.68, p.x + 0.68, p.y + 0.68, 0.3, "#3a3834", 0.0, "plinth")
		_collide(p.x - 0.68, p.y - 0.68, p.x + 0.68, p.y + 0.68, 5.0, "stone")


## Anselm's desk against the north wall: his notes, open (a journal: Game reads it), a lamp, jars; shelves of
## jars beside it on uprights, things from the lake in them.
func _desk() -> void:
	var c := Vector2(23.0, 1.0)
	_box(c.x - 1.2, c.y - 0.42, c.x + 1.2, c.y + 0.42, 0.06, "#3e2c1e", 0.74)
	for sx: float in [-1.1, 1.1]:
		for sz: float in [-0.34, 0.34]:
			_box(c.x + sx - 0.04, c.y + sz - 0.04, c.x + sx + 0.04, c.y + sz + 0.04, 0.74, "#2e2016")
	_collide(c.x - 1.2, c.y - 0.42, c.x + 1.2, c.y + 0.42, 0.85)
	_ob(Vector3(c.x - 0.2, 0.815, c.y + 0.05), Vector3(0.5, 0.03, 0.34), Vector3(0, 0.1, 0), "#3a2418")
	for s: float in [-1.0, 1.0]:
		_ob(Vector3(c.x - 0.2 + s * 0.11, 0.835, c.y + 0.05), Vector3(0.21, 0.012, 0.3), Vector3(0, 0.1, -s * 0.05), "#ded4ba")
	for k in 5:   # loose pages, drawings of the font and of a man's body opened
		_ob(Vector3(c.x + 0.5 + rng.randf_range(-0.2, 0.4), 0.802 + 0.002 * k, c.y + rng.randf_range(-0.25, 0.2)), Vector3(0.21, 0.003, 0.29),
			Vector3(0, rng.randf_range(-0.6, 0.6), 0), "#d8ccae")
	_candle(c.x - 0.95, c.y - 0.15, 0.8, 0.045, 0.12, true)
	_light(c.x - 0.9, 1.3, c.y + 0.4, "ffb46a", 1.2, 4.5)
	for k in 3:
		_round(c.x + 0.8 + k * 0.14, c.y - 0.25, 0.05, 0.16, ["#3f6a64", "#5a7a4a", "#3a5a6a"][k], 0.8)
	mb._journal("notes_anselm", Vector2(o.x + c.x - 0.2, o.y + c.y + 0.05), R(c.x - 0.5, c.y - 0.3, c.x + 0.1, c.y + 0.4), "READ HIS NOTES")
	# the shelves west of it: three boards on four uprights, jars
	var s0 := 16.2
	var s1 := 19.6
	for x: float in [s0 + 0.04, (s0 + s1) / 2.0, s1 - 0.04]:
		_box(x - 0.03, 0.2, x + 0.03, 0.62, 2.1, "#2e2016")
	for y: float in [0.5, 1.15, 1.8]:
		_box(s0, 0.18, s1, 0.64, 0.04, "#3e2c1e", y)
		var x := s0 + 0.2
		while x < s1 - 0.2:
			if rng.randf() < 0.75:
				var h := rng.randf_range(0.14, 0.32)
				_round(x, 0.42, rng.randf_range(0.06, 0.1), h, ["#3f6a64", "#4a6a5a", "#5a6a3a", "#3a4a5a", "#6a7a6a"][rng.randi() % 5], y + 0.04)
			x += rng.randf_range(0.22, 0.34)
	_collide(s0, 0.15, s1, 0.68, 2.2)


## The operating table, south-east: a stone slab on two pedestals, leather straps, a tray of the instruments,
## a bucket under it; dark old stains on the floor round it.
func _table() -> void:
	var c := Vector2(24.0, 19.0)
	_box(c.x - 1.15, c.y - 0.45, c.x + 1.15, c.y + 0.45, 0.14, "#5a5650", 0.78)
	for sx: float in [-0.7, 0.7]:
		_box(c.x + sx - 0.2, c.y - 0.25, c.x + sx + 0.2, c.y + 0.25, 0.78, "#4a4743")
	for sx: float in [-0.75, -0.1, 0.55]:   # straps over it, buckled
		_ob(Vector3(c.x + sx, 0.93, c.y), Vector3(0.08, 0.02, 0.96), Vector3.ZERO, "#2a1a10")
		_ob(Vector3(c.x + sx, 0.94, c.y + 0.3), Vector3(0.1, 0.03, 0.06), Vector3.ZERO, "#8a7444")
	_collide(c.x - 1.15, c.y - 0.45, c.x + 1.15, c.y + 0.45, 0.92)
	_box(c.x - 1.7, c.y + 0.7, c.x - 1.0, c.y + 1.1, 0.04, "#2e2f33", 0.85)   # the tray on its stand
	_box(c.x - 1.38, c.y + 0.86, c.x - 1.32, c.y + 0.94, 0.85, "#2e2f33")
	for k in 5:
		_ob(Vector3(c.x - 1.6 + k * 0.12, 0.9, c.y + 0.9), Vector3(0.015, 0.01, 0.22), Vector3(0, 0.1 * (k - 2), 0), "#a8a8a0")
	for k in 6:
		_ob(Vector3(c.x + rng.randf_range(-1.4, 1.4), 0.0, c.y + rng.randf_range(-1.0, 1.0)), Vector3(rng.randf_range(0.3, 0.8), 0.006, rng.randf_range(0.2, 0.6)),
			Vector3(0, rng.randf() * TAU, 0), "#2a1210")


## Brother Anselm, dead against the wall north of the door, the bar he braced across it snapped in two over him;
## its brackets either side of the door.
func _anselm() -> void:
	var p := Vector2(27.35, 10.3)
	_ob(Vector3(p.x, 0.32, p.y), Vector3(0.42, 0.62, 0.58), Vector3(0, 0, 0.28), ROBE)           # slumped, back to the wall
	_ob(Vector3(p.x - 0.55, 0.12, p.y + 0.05), Vector3(0.75, 0.22, 0.5), Vector3.ZERO, ROBE)    # legs out
	_ob(Vector3(p.x + 0.05, 0.72, p.y - 0.02), Vector3(0.2, 0.22, 0.2), Vector3(0.3, 0, 0.4), "#e8e0cc")   # his skull, fallen to his shoulder
	_ob(Vector3(p.x - 0.1, 0.66, p.y), Vector3(0.36, 0.2, 0.36), Vector3(0, 0, 0.35), "#141216")   # the hood
	for s: float in [-1.0, 1.0]:
		_ob(Vector3(p.x - 0.3, 0.14, p.y + s * 0.32), Vector3(0.16, 0.05, 0.08), Vector3(0, 0.3 * s, 0), "#e0d8c4")   # hands
	_ob(Vector3(p.x - 0.95, 0.06, p.y + 0.15), Vector3(0.18, 0.12, 0.3), Vector3(0, 0.4, 0), "#1a1410")   # a sandal
	_collide(p.x - 0.4, p.y - 0.35, p.x + 0.4, p.y + 0.35, 0.6)
	# the bar: an iron beam, snapped, its halves down across the threshold's ends
	_ob(Vector3(26.9, 0.08, DOOR_Z - 1.15), Vector3(0.16, 0.16, 1.6), Vector3(0, 0.25, 0.1), "#2e2f33")
	_ob(Vector3(26.7, 0.08, DOOR_Z + 1.25), Vector3(0.16, 0.16, 1.4), Vector3(0, -0.35, -0.1), "#2e2f33")
	for s: float in [-1.0, 1.0]:
		_ob(Vector3(27.75, 1.4, DOOR_Z + s * 1.85), Vector3(0.18, 0.3, 0.2), Vector3.ZERO, "#2e2f33")


## His scripture round the walls, in something dark red: lines of it at head height, a band under the vault; the
## font's sign painted large on the west wall.
func _scripture() -> void:
	for wall: Array in [[0.17, 1.0, 0.0, 27.0], [25.83, -1.0, 1.0, 27.0]]:   # north and south walls' faces: z, facing, x0, x1
		var z: float = wall[0]
		for row in 3:
			var x: float = wall[2] + rng.randf_range(0.0, 0.6)
			var y := 2.6 + row * 0.24
			while x < float(wall[3]):
				var w := rng.randf_range(0.08, 0.32)
				if rng.randf() < 0.85:
					_ob(Vector3(x + w / 2.0, y + rng.randf_range(-0.02, 0.02), z), Vector3(w, 0.05, 0.01), Vector3(0, 0, rng.randf_range(-0.05, 0.05)), PAINT)
				x += w + rng.randf_range(0.06, 0.14)
	for row in 3:   # the west wall's
		var zz := 1.0 + rng.randf_range(0.0, 0.6)
		var y := 3.4 + row * 0.24
		while zz < 25.0:
			var w := rng.randf_range(0.08, 0.32)
			if rng.randf() < 0.85:
				_ob(Vector3(0.17, y, zz + w / 2.0), Vector3(0.01, 0.05, w), Vector3.ZERO, PAINT)
			zz += w + rng.randf_range(0.06, 0.14)
	for k in 24:   # the sign: a ring with three spokes out of it, as the pylons stand round the font
		var a := TAU * k / 24.0
		_ob(Vector3(0.17, 2.2 + sin(a) * 0.7, DOOR_Z + cos(a) * 0.7), Vector3(0.01, 0.2, 0.06), Vector3(a, 0, 0), PAINT)
	for k in 3:
		var a := TAU * k / 3.0 + PI / 2.0
		_ob(Vector3(0.17, 2.2 + sin(a) * 1.0, DOOR_Z + cos(a) * 1.0), Vector3(0.01, 0.06, 0.6), Vector3(a, 0, 0), PAINT)


## Crates and a bench south, rubble, a dropped lantern, the monks' candles here and there.
func _odds() -> void:
	mb._crate(g, W(23.8, 0, 23.6), 0.8, 0.3)
	mb._crate(g, W(24.6, 0, 24.5), 0.7, -0.2)
	_collide(23.2, 23.0, 25.2, 25.1, 0.9)
	_box(15.0, 24.6, 18.0, 25.1, 0.08, "#3e2c1e", 0.45)
	for sx: float in [15.3, 17.7]:
		_box(sx - 0.05, 24.65, sx + 0.05, 25.05, 0.45, "#2e2016")
	_collide(15.0, 24.6, 18.0, 25.1, 0.55)
	for k in 10:
		var p := Vector3(rng.randf_range(2.0, 26.0), 0.0, rng.randf_range(2.0, 24.0))
		if p.distance_to(Vector3(FONT.x, 0, FONT.y)) < 4.8:
			continue
		var sz := rng.randf_range(0.12, 0.3)
		_ob(p + Vector3(0, sz * 0.35, 0), Vector3(sz, sz * 0.7, sz * 0.9), Vector3(rng.randf(), rng.randf() * TAU, rng.randf()), [PIER, "#3a3834", METAL][k % 3])
	for c: Vector2 in [Vector2(9.0, 1.0), Vector2(1.0, 24.5), Vector2(14.0, 24.8)]:
		for k in 3:
			_candle(c.x + k * 0.14, c.y + (k % 2) * 0.1, 0.0, 0.04, rng.randf_range(0.1, 0.22), true)
		_light(c.x, 0.5, c.y + 0.3, "ffb46a", 0.9, 3.0)


func _light(x: float, y: float, z: float, col: String, intensity: float, dist: float) -> void:
	mb._late_lights.append({ "type": "point", "pos": [o.x + x, y, o.y + z], "color": col, "intensity": intensity,
		"distance": dist, "decay": 1.4, "area": g })


## Edmund's things out in the world (the map's `lab.items`): the Lantern Stout's cask in the inn's brewhouse (its
## lantern painted on the head, its brass tap); his beads and his psalter are Lab's to draw (they're taken).
static func items(mb: MapBuilder) -> void:
	var it: Dictionary = mb.layout.data.get("lab", {}).get("items", {})
	if it.is_empty() or not mb.quest.has("lab"):
		return
	var out := {}
	for id: String in it:
		var a: Array = it[id].at
		var p := Vector3(float(a[0]), float(a[1]), float(a[2]))
		out[id] = { "name": String(it[id].name), "at": p, "rect": [p.x - 0.4, p.z - 0.4, p.x + 0.4, p.z + 0.4] }
	if out.has("stout"):   # its cask, standing against the brewhouse's east wall
		var p: Vector3 = out.stout.at
		var g := "D"
		mb.circle(p.x, p.z, 0.5, 1.1, "prop", { "surface": "wood" })
		mb.round_piece("barrel", g, p.x, p.z, 0.48, 1.05, "#3e2a1c")
		for hy: float in [0.15, 0.85]:
			mb.round_piece("hoop", g, p.x, p.z, 0.495, 0.06, "#3a3b40")
			mb.pieces[-1].y0 = hy
		mb.round_piece("lid", g, p.x, p.z, 0.46, 0.03, "#4a3626")
		mb.pieces[-1].y0 = 1.05
		mb.obox(g, Vector3(p.x - 0.5, 0.45, p.z), Vector3(0.1, 0.06, 0.06), Vector3.ZERO, "#8a7444")   # the tap
		mb.obox(g, Vector3(p.x - 0.56, 0.42, p.z), Vector3(0.03, 0.08, 0.03), Vector3.ZERO, "#8a7444")
		# the lantern burnt into its staves, toward the room
		mb.obox(g, Vector3(p.x - 0.482, 0.72, p.z), Vector3(0.01, 0.18, 0.12), Vector3.ZERO, "#c8a040")
		mb.obox(g, Vector3(p.x - 0.483, 0.83, p.z), Vector3(0.01, 0.04, 0.06), Vector3.ZERO, "#c8a040")
		out.stout.rect = [p.x - 1.2, p.z - 0.5, p.x - 0.4, p.z + 0.5]
	if out.has("beads"):   # through the bars of his old cell: reach from the walk in front of them
		var p: Vector3 = out.beads.at
		out.beads.rect = [p.x - 0.5, p.z - 0.3, p.x + 0.5, p.z + 0.9]
	mb.quest.lab.items = out
