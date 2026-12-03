class_name UnderDress
extends ChapelDress
## The Undercroft (user, 2026-12-03): under the chapel, reached by the lift. "Down here is where the dead priest
## and crank should be, in a cell. Also a metal door that looks sort of alien that is locked - will need power
## from the mill eventually."
##
## Five rooms: the lift well (east), a passage west from it, three cells off the passage's north side behind
## iron bars (the middle one's door hangs open: the priest is in there, slumped against the back wall with the
## his journal by him says where he hid the organ's crank handle), the charnel south of it, the handle on its bottom shelf (bones shelved in niches, a table, barrels),
## and the antechamber (west), where the sealed door stands in the far wall: dark metal that isn't iron, seams
## that should glow (LiftLook lights them, faintly: no power). Torches in sconces, lit (someone still comes
## down?). Coordinates are the building's own.

const ROCK := "#3a3632"
const ROCK_DARK := "#2a2724"
const TORCH := "#ff9a4a"
const METAL := "#2b2a28"         # the door's iron, darkened with age
const METAL_EDGE := "#3d3a35"
const RIVET := "#4a4640"
const BRASS := "#7a6438"
const COPPER := "#7a4a2e"
const PORCELAIN := "#d8d4c8"
const HANDLE_X := 25.75          # the crank handle on the charnel's bottom shelf (x, building coordinates)


static func dress(mb_: MapBuilder, key: String, o_: Vector2) -> void:
	var d := UnderDress.new()
	d.mb = mb_
	d.g = key
	d.o = o_
	d.rng.seed = 23
	d._cells()
	d._charnel()
	d._antechamber()
	d._well()
	d._rubble_under()


## A torch in an iron sconce on a wall at (x, z), its flame at y; `n` the way the wall faces (into the room).
## `lit` false: burnt down to a black stub, no flame, no light (user, 2026-12-03: "the area under the church
## should have less light sources, requiring the player to have the lantern, night vision..."). Only the
## lift well's torch still burns.
func _torch(x: float, z: float, n: Vector2, y := 2.1, lit := false) -> void:
	_ob(Vector3(x, y - 0.25, z), Vector3(0.1, 0.3, 0.1), Vector3.ZERO, IRON)
	_ob(Vector3(x + n.x * 0.12, y - 0.1, z + n.y * 0.12), Vector3(0.06, 0.06, 0.24), Vector3(0, atan2(n.x, n.y), 0), IRON)
	if not lit:
		_ob(Vector3(x + n.x * 0.22, y - 0.2, z + n.y * 0.22), Vector3(0.08, 0.16, 0.08), Vector3(-n.y * 0.25, 0, n.x * 0.25), "#1a1612")
		return
	_ob(Vector3(x + n.x * 0.22, y - 0.12, z + n.y * 0.22), Vector3(0.09, 0.32, 0.09), Vector3(-n.y * 0.25, 0, n.x * 0.25), "#4a3626")
	_flame(x + n.x * 0.24, z + n.y * 0.24, y + 0.04, 0.1)
	mb._late_lights.append({ "type": "point", "pos": [o.x + x + n.x * 0.5, y + 0.3, o.y + z + n.y * 0.5], "color": TORCH,
		"intensity": 7.0, "distance": 9.0, "decay": 1.5, "area": g })


## Three cells behind bars off the passage; the priest in the middle one, its door open.
func _cells() -> void:
	# the priest: against the middle cell's back wall
	_dead_cleric(Vector3(20.0, 0, 0.55), "#1c1a1e", "#141216", "#e8e4da", false)
	# his journal, dropped open in the straw by the side wall (Dialogue journal_priest: why he's here and why
	# he has the crank)
	_ob(Vector3(22.0, 0.02, 2.6), Vector3(0.3, 0.03, 0.22), Vector3(0, 0.5, 0), "#3a2418")
	for s: float in [-1.0, 1.0]:
		_ob(Vector3(22.0 + s * 0.06, 0.045, 2.6 + s * 0.035), Vector3(0.13, 0.01, 0.2), Vector3(0, 0.5, -s * 0.06), "#d8cfb4")
	mb._journal("journal_priest", Vector2(o.x + 22.0, o.y + 2.6), [o.x + 21.75, o.y + 2.35, o.x + 22.25, o.y + 2.85])
	# his cell's door, wrenched open into the passage, hanging off its bottom hinge
	var hinge := Vector3(19.4, 0, 5.0)
	var b := Basis(Vector3.UP, -1.75) * Basis(Vector3.FORWARD, 0.06)
	var bars: Array = []
	for k in 7:
		bars.append([Vector3(0.1 + 0.17 * k, 1.05, 0), Vector3(0.04, 2.1, 0.04)])
	bars.append([Vector3(0.6, 0.1, 0), Vector3(1.2, 0.06, 0.06)])
	bars.append([Vector3(0.6, 2.05, 0), Vector3(1.2, 0.06, 0.06)])
	bars.append([Vector3(0.6, 1.1, 0), Vector3(1.2, 0.05, 0.05)])
	for p: Array in bars:
		var c: Vector3 = b * (p[0] as Vector3)
		_ob(hinge + c + Vector3(0, 0.02, 0), p[1], b.get_euler(), IRON)
	_collide(19.3, 5.0, 19.6, 6.25, 2.0, "prop")
	# the west cell: a skeleton chained to the wall, straw
	var sk := Vector3(14.6, 0, 0.45)
	_ob(sk + Vector3(0, 0.25, 0.25), Vector3(0.28, 0.5, 0.18), Vector3(-0.3, 0, 0), "#d8cfb8")   # ribs
	_ob(sk + Vector3(0, 0.62, 0.1), Vector3(0.18, 0.2, 0.2), Vector3(0.5, 0.2, 0), "#e3dac4")      # skull, hung forward
	for s: float in [-1.0, 1.0]:
		_ob(sk + Vector3(s * 0.32, 0.95, 0.02), Vector3(0.05, 0.5, 0.05), Vector3(0, 0, s * 0.35), "#d8cfb8")   # arms up in the irons
		_ob(sk + Vector3(s * 0.42, 1.25, 0.0), Vector3(0.1, 0.06, 0.1), Vector3.ZERO, IRON)
		_ob(sk + Vector3(s * 0.12, 0.05, 0.55), Vector3(0.06, 0.06, 0.5), Vector3(0, s * 0.2, 0), "#d8cfb8")
	_straw(13.2, 3.4)
	_ob(Vector3(16.6, 0.18, 4.2), Vector3(0.3, 0.36, 0.3), Vector3(0, 0.3, 0), "#4a4038")   # a bucket
	# the east cell: empty, irons on the wall, straw, a tin plate
	for s: float in [-1.0, 1.0]:
		_ob(Vector3(25.3 + s * 0.4, 1.3, 0.2), Vector3(0.12, 0.08, 0.12), Vector3.ZERO, IRON)
		_ob(Vector3(25.3 + s * 0.4, 0.9, 0.24), Vector3(0.03, 0.8, 0.03), Vector3(0, 0, s * 0.1), IRON)
	_straw(26.5, 2.8)
	_ob(Vector3(24.0, 0.015, 3.6), Vector3(0.26, 0.03, 0.26), Vector3(0, 0.4, 0), "#6a6a66")
	_torch(14.5, 7.85, Vector2(0, -1))


func _straw(x: float, z: float) -> void:
	for k in 6:
		_ob(Vector3(x + rng.randf_range(-0.5, 0.5), 0.03, z + rng.randf_range(-0.4, 0.4)), Vector3(rng.randf_range(0.4, 0.8), 0.05, rng.randf_range(0.3, 0.6)),
			Vector3(0, rng.randf() * TAU, 0), ["#8a7a48", "#7a6a3c", "#968650"][k % 3])


## The charnel: bones shelved in niches along the south wall, a long table, barrels.
func _charnel() -> void:
	for x0: float in [13.0, 17.4, 22.6]:
		var w := 4.0
		_box(x0, 19.45, x0 + w, 19.85, 2.6, ROCK_DARK)
		for y: float in [0.5, 1.3, 2.1]:
			_box(x0 + 0.04, 19.1, x0 + w - 0.04, 19.8, 0.08, ROCK, y)
			var x := x0 + 0.3
			while x < x0 + w - 0.2:
				if y == 0.5 and absf(x - HANDLE_X) < 0.45:   # the gap where Aldric's handle lies, behind
					x += 0.32
					continue
				if rng.randf() < 0.55:
					_ob(Vector3(x, y + 0.18, 19.35), Vector3(0.2, 0.2, 0.22), Vector3(0, rng.randf_range(-0.5, 0.5), 0), "#ddd3bb")   # a skull
				else:
					_ob(Vector3(x, y + 0.1, 19.4), Vector3(0.5, 0.06, 0.07), Vector3(0, rng.randf_range(-0.2, 0.2), 0), "#cfc5ab")   # long bones
				x += 0.32
		_collide(x0, 19.1, x0 + w, 19.85, 2.6, "stone")
	# a table and its bench
	_box(16.0, 14.6, 20.5, 15.6, 0.08, "#4a3626", 0.82)
	for c: Vector2 in [Vector2(16.2, 14.8), Vector2(20.3, 14.8), Vector2(16.2, 15.4), Vector2(20.3, 15.4)]:
		_box(c.x - 0.06, c.y - 0.06, c.x + 0.06, c.y + 0.06, 0.82, "#3a2a1c")
	_collide(16.0, 14.6, 20.5, 15.6, 0.9)
	_ob(Vector3(17.3, 0.92, 15.0), Vector3(0.2, 0.2, 0.22), Vector3(0, 0.6, 0), "#ddd3bb")    # a skull on it
	_ob(Vector3(18.6, 0.88, 15.2), Vector3(0.3, 0.1, 0.2), Vector3(0, 0.2, 0), "#3a3b40")     # a lamp, cold
	for c: Array in [[25.6, 17.4], [26.6, 17.8], [26.2, 16.6]]:
		_round(float(c[0]), float(c[1]), 0.4, 1.0, "#4a3a28")
		_round(float(c[0]), float(c[1]), 0.42, 0.06, IRON, 0.75)
		mb.circle(o.x + float(c[0]), o.y + float(c[1]), 0.4, 1.0, "prop", { "surface": "wood" })
	_torch(20.0, 19.0, Vector2(0, -1))
	# the organ's crank handle, hidden by Father Aldric before they took him (user, 2026-12-03: "it wouldn't be
	# in the jail with him"; his journal says where): on the bottom shelf at the charnel's east end, pushed in
	# behind the skulls either side. In the dark: the lantern or Saint Lucy's Eyes to find it.
	mb.quest.odditron.handle = { "at": W(HANDLE_X, 0.62, 19.45), "rect": R(HANDLE_X - 0.4, 19.1, HANDLE_X + 0.4, 19.8), "rot": Vector3(PI / 2.0, PI / 2.0, 0) }


## The antechamber, and in its west wall the sealed door: dark metal set in a heavy frame, ribbed, seams in it
## (LiftLook lights them). A ring of candles before it gone out; rubble from where the frame was cut in.
func _antechamber() -> void:
	var dz := 10.0
	var half := 1.5
	var h := 3.2
	# (user, 2026-12-03: "less alien than we currently have it, but out of place and interesting"): a riveted
	# iron bulkhead door like nothing a mason ever made, set in a frame of the same, a ship's handwheel on it,
	# a brass dial with its needle on nothing, and a copper cable in porcelain cleats running from it up the wall
	# and off through the ceiling north, toward the mill. Dark till there's power.
	for s: float in [-1.0, 1.0]:
		_ob(Vector3(0.45, h / 2.0 + 0.1, dz + s * (half + 0.3)), Vector3(0.6, h + 0.2, 0.55), Vector3.ZERO, METAL_EDGE)
		for k in 7:   # rivets down each jamb
			_ob(Vector3(0.76, 0.3 + k * 0.48, dz + s * (half + 0.3)), Vector3(0.05, 0.06, 0.06), Vector3.ZERO, RIVET)
	_ob(Vector3(0.45, h + 0.35, dz), Vector3(0.6, 0.5, 2.0 * half + 1.2), Vector3.ZERO, METAL_EDGE)
	for k in 9:
		_ob(Vector3(0.76, h + 0.35, dz - half - 0.3 + k * (2.0 * half + 0.6) / 8.0), Vector3(0.05, 0.06, 0.06), Vector3.ZERO, RIVET)
	# the door: two leaves of plate, a strap across each at top and bottom, rivets along the straps
	for s: float in [-1.0, 1.0]:
		_ob(Vector3(0.3, h / 2.0, dz + s * half / 2.0), Vector3(0.3, h, half - 0.02), Vector3.ZERO, METAL)
		for y: float in [0.45, h - 0.45]:
			_ob(Vector3(0.47, y, dz + s * half / 2.0), Vector3(0.04, 0.14, half - 0.12), Vector3.ZERO, METAL_EDGE)
			for k in 5:
				_ob(Vector3(0.5, y, dz + s * (0.12 + k * (half - 0.3) / 4.0)), Vector3(0.04, 0.05, 0.05), Vector3.ZERO, RIVET)
	# the handwheel at the meeting: a hub, a rim, six spokes
	var wc := Vector3(0.55, h * 0.48, dz)
	_ob(wc, Vector3(0.12, 0.16, 0.16), Vector3.ZERO, BRASS)
	for k in 6:
		var a := TAU * k / 6.0
		_ob(wc + Vector3(0.02, sin(a) * 0.2, cos(a) * 0.2), Vector3(0.03, 0.04, 0.4), Vector3(a, 0, 0), METAL_EDGE)
	for k in 16:
		var a := TAU * (k + 0.5) / 16.0
		_ob(wc + Vector3(0.04, sin(a) * 0.4, cos(a) * 0.4), Vector3(0.05, 0.05, 0.17), Vector3(a + PI / 2.0, 0, 0), METAL_EDGE)
	# the dial over it, in a brass case: its face dark, its needle at rest
	var dc := Vector3(0.5, h * 0.82, dz)
	_ob(dc, Vector3(0.08, 0.36, 0.36), Vector3.ZERO, BRASS)
	_ob(dc + Vector3(0.045, 0, 0), Vector3(0.01, 0.28, 0.28), Vector3.ZERO, "#2a2a24")
	_ob(dc + Vector3(0.055, -0.04, -0.05), Vector3(0.008, 0.12, 0.014), Vector3(0.7, 0, 0), "#b03a2a")
	# the cable: out of the frame's top, up the wall in cleats, along the ceiling and away north
	var cy := float(h) + 0.72
	var cz := dz - half - 0.55
	_ob(Vector3(0.28, (cy + 4.0) / 2.0, cz), Vector3(0.06, 4.0 - cy + 0.06, 0.06), Vector3.ZERO, COPPER)
	_ob(Vector3(0.28, 3.93, (cz + 0.3) / 2.0), Vector3(0.06, 0.06, cz - 0.3), Vector3.ZERO, COPPER)
	for k in 4:
		_ob(Vector3(0.22, 3.93, 1.0 + k * 2.0), Vector3(0.1, 0.1, 0.1), Vector3.ZERO, PORCELAIN)
	_collide(0.0, dz - half - 0.6, 0.8, dz + half + 0.6, h + 0.6, "stone")
	# a ring of candles before it, burnt out
	for k in 9:
		var a := TAU * k / 9.0
		_round(2.6 + cos(a) * 1.3, dz + sin(a) * 1.3, 0.05, 0.1 + 0.08 * float(k % 3), WAX[k % 3], 0.0, "candle")
	# rubble from cutting the frame in
	for k in 8:
		var p := Vector3(1.2 + rng.randf_range(0.0, 1.4), 0.0, dz + rng.randf_range(-2.8, 2.8))
		if absf(p.z - dz) < 1.6:
			p.z += 2.0 * signf(p.z - dz + 0.01)
		var sz := rng.randf_range(0.15, 0.4)
		_ob(p + Vector3(0, sz * 0.4, 0), Vector3(sz, sz * 0.7, sz * 0.9), Vector3(rng.randf(), rng.randf() * TAU, rng.randf()), [ROCK, ROCK_DARK, "#4a4640"][k % 3])
	_torch(0.3, 6.6, Vector2(1, 0))
	_torch(0.3, 13.4, Vector2(1, 0))
	# a toppled saint, the church's even down here
	_ob(Vector3(8.6, 0.25, 3.2), Vector3(0.5, 0.5, 1.7), Vector3(0, 0.5, 0.1), "#8a8474")
	_ob(Vector3(9.5, 0.17, 2.0), Vector3(0.3, 0.32, 0.3), Vector3(0.3, 0.9, 0.2), "#8a8474")
	_collide(8.0, 2.2, 9.3, 4.2, 0.5, "stone")


## The lift well: a kerb round where the platform comes to rest, a torch, the winch's chain coming down.
func _well() -> void:
	var c := Vector2(32.0, 10.5)
	var hf := 1.5
	for e: Array in [[c.x - hf - 0.15, c.y - hf - 0.15, c.x + hf + 0.15, c.y - hf], [c.x - hf - 0.15, c.y + hf, c.x + hf + 0.15, c.y + hf + 0.15],
			[c.x + hf, c.y - hf, c.x + hf + 0.15, c.y + hf]]:
		_box(float(e[0]), float(e[1]), float(e[2]), float(e[3]), 0.08, ROCK)
	_torch(35.7, 3.0, Vector2(-1, 0), 2.1, true)
	_torch(35.7, 17.0, Vector2(-1, 0))


func _rubble_under() -> void:
	for k in 14:
		var p := Vector2(rng.randf_range(13.0, 27.0), rng.randf_range(8.6, 11.4)) if k < 5 else Vector2(rng.randf_range(1.5, 11.0), rng.randf_range(1.0, 19.0))
		if k >= 5 and p.distance_to(Vector2(2.6, 10.0)) < 2.4:
			continue
		var sz := rng.randf_range(0.08, 0.22)
		_ob(Vector3(p.x, sz * 0.35, p.y), Vector3(sz, sz * 0.6, sz * 0.8), Vector3(rng.randf(), rng.randf() * TAU, 0), [ROCK, ROCK_DARK][k % 2])
