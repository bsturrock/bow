class_name InnDress
extends ChapelDress
## The Drowned Lantern, and its cellar.
##
## The inn: the taproom (west) with the bar along its north wall, casks on a stillage behind it and shelves of
## bottles and crocks (the lamp glass stands among them: the inn kept spares for the lamp it's named for), a slate
## of chalked tallies over the casks, struck through row by row; the hearth on the west wall between two settles,
## antlers over it; trestle tables laid for a meal nobody finished, one tipped over, one regular still at his.
## The wake room (north-east), where the village laid out its dead for the graveyard next door: biers, shrouds,
## candle stands, a coffin, salt across the threshold of the door out to the graves. The kitchen (south-east):
## the range and bread oven, the work table, flour, a churn, and the back stair up, barricaded at the top.
## Outside: the sign over the front door, the yard (a trough, benches, a brewer's dray), and round the back, on the
## graveyard side behind the woodpile, the slanted doors of the cellar (Cellar opens them).
##
## The cellar (built off the map like the Undercroft): the stair down from the doors, casks along the west wall,
## stores, and through an arch the brewhouse, where a lead pipe comes in through the wall from the lake and feeds
## the copper. Its joints weep the lake's light once the mill's power runs. Coordinates below are each building's own.

const OAK := "#6b5236"
const OAK_PALE := "#7a5c3a"
const PEWTER := "#8a8c86"
const BRASS := "#8a7040"
const CLAY := "#b8ad90"
const BREAD := "#a8743a"
const BONE := "#e3dac4"
const CLOTH := "#cfc6b0"
const HEARTH_STONE := "#6e665a"
const GLOW := "#6fe8d8"
const BOTTLES := ["#2f4a32", "#3a2a1a", "#4a3220", "#5a6a5c", "#26382a"]


static func dress(mb_: MapBuilder, key: String, o_: Vector2) -> void:
	var d := InnDress.new()
	d.mb = mb_
	d.g = key
	d.o = o_
	d.rng.seed = 31
	d._bar()
	d._back_shelf()
	d._tally()
	d._hearth()
	d._tables()
	d._regular()
	d._taproom_odds()
	d._wake_room()
	d._kitchen()
	d._stair()
	d._sign()
	d.g = "V"
	d._yard()
	d.g = "G"
	d._round_back()


static func cellar(mb_: MapBuilder, key: String, o_: Vector2) -> void:
	var d := InnDress.new()
	d.mb = mb_
	d.g = key
	d.o = o_
	d.rng.seed = 37
	d._cellar_stair()
	d._cellar_casks()
	d._cellar_stores()
	d._brewhouse()


## The old passage under the graveyard, from the cellar's north wall to the Undercroft's charnel: the brewer's way to
## sell to the church (or the church's to drink unseen), shored with timber, walled up at both ends when the church fell out with the inn. A cask they
## never fetched, a lantern gone cold, a crate stove in, rat bones, a candle stub in a niche, a puddle.
static func passage(mb_: MapBuilder, key: String, o_: Vector2) -> void:
	var d := InnDress.new()
	d.mb = mb_
	d.g = key
	d.o = o_
	d.rng.seed = 41
	d._passage()


## The inn's upper floor (built off the map; Upstairs walks the back stair up to it): the landing, five rooms let
## to travellers and the innkeeper's own, the linen store. The barricade at the stairhead broken through and thrown
## back across the landing. In the rooms what was left: a shared room's two beds, one room wrecked (the bed over, the
## feathers everywhere), a guest who died in his bed and was left under a sheet with the candles burnt down, the
## maid's room, the innkeeper's room with his ledger open by a candle still burning, the linen store, and the corner
## room someone shut himself into, the wardrobe pushed against its door and pushed over again.
static func upstairs(mb_: MapBuilder, key: String, o_: Vector2) -> void:
	var d := InnDress.new()
	d.mb = mb_
	d.g = key
	d.o = o_
	d.rng.seed = 43
	d._stairhead()
	d._landing()
	d._shared_room()
	d._smiths_room()
	d._innkeeper()
	d._dead_guest()
	d._maids_room()
	d._linen()
	d._shut_room()


const LINEN := "#d8d0bc"
const TICKING := "#b8ad90"
const WOOL := ["#6a3a2a", "#4a5a6a", "#6a6a4a", "#5a4a6a"]


## A bed, its head against the `head` wall ("n", "s", "e", "w") in the rect: frame, mattress, a blanket over the
## foot two thirds (`made`; else thrown back), a pillow, the headboard.
func _bed(x0: float, z0: float, x1: float, z1: float, head: String, made := true, wool := "#6a3a2a") -> void:
	_box(x0, z0, x1, z1, 0.32, WOOD)
	_box(x0 + 0.04, z0 + 0.04, x1 - 0.04, z1 - 0.04, 0.14, TICKING, 0.32)
	var hx := { "n": 0.0, "s": 0.0, "e": 1.0, "w": -1.0 }[head] as float
	var hz := { "n": -1.0, "s": 1.0, "e": 0.0, "w": 0.0 }[head] as float
	var cx := (x0 + x1) / 2.0
	var cz := (z0 + z1) / 2.0
	var lx := x1 - x0
	var lz := z1 - z0
	# the pillow at the head
	_ob(Vector3(cx + hx * (lx / 2.0 - 0.3), 0.52, cz + hz * (lz / 2.0 - 0.3)), Vector3(0.45 if hx != 0.0 else lx - 0.3, 0.1, lz - 0.3 if hx != 0.0 else 0.4),
		Vector3.ZERO, LINEN)
	# the blanket, over the foot two thirds, or thrown back to the foot
	var k := 0.62 if made else 0.3
	var bc := Vector3(cx - hx * lx * (1.0 - k) / 2.0, 0.49, cz - hz * lz * (1.0 - k) / 2.0)
	_ob(bc, Vector3(lx * (k if hx != 0.0 else 1.0) + 0.06, 0.05, lz * (k if hz != 0.0 else 1.0) + 0.06), Vector3.ZERO, wool)
	# the headboard
	var hb := Vector3(cx + hx * lx / 2.0, 0.5, cz + hz * lz / 2.0)
	_ob(hb, Vector3(0.07 if hx != 0.0 else lx + 0.06, 1.0, lz + 0.06 if hx != 0.0 else 0.07), Vector3.ZERO, WOOD_DARK)
	_collide(x0, z0, x1, z1, 0.55)


## A chest: iron-bound oak, `lid` open (thrown back) or shut.
func _chest(cx: float, cz: float, along_x := true, lid := false) -> void:
	var w := 0.9 if along_x else 0.5
	var dpt := 0.5 if along_x else 0.9
	_box(cx - w / 2.0, cz - dpt / 2.0, cx + w / 2.0, cz + dpt / 2.0, 0.45, OAK)
	for f: float in [-0.3, 0.3]:
		_ob(Vector3(cx + (f * w if along_x else 0.0), 0.23, cz + (0.0 if along_x else f * dpt)), Vector3(0.05 if along_x else w + 0.02, 0.46, dpt + 0.02 if along_x else 0.05),
			Vector3.ZERO, IRON)
	if lid:
		_ob(Vector3(cx, 0.68, cz - (dpt / 2.0 if along_x else 0.0)) + (Vector3.ZERO if along_x else Vector3(-w / 2.0, 0, 0)),
			Vector3(w if along_x else 0.05, 0.46, 0.05 if along_x else dpt), Vector3.ZERO, OAK)
		_ob(Vector3(cx, 0.4, cz), Vector3(w - 0.12, 0.08, dpt - 0.12), Vector3(0, 0.2, 0), "#7a6a5a")   # clothes in it, turned over
	else:
		_box(cx - w / 2.0 - 0.02, cz - dpt / 2.0 - 0.02, cx + w / 2.0 + 0.02, cz + dpt / 2.0 + 0.02, 0.06, WOOD_DARK, 0.45)
	_collide(cx - w / 2.0, cz - dpt / 2.0, cx + w / 2.0, cz + dpt / 2.0, 0.5)


## A washstand: a small table, its bowl and jug, a cloth over the rail.
func _washstand(cx: float, cz: float) -> void:
	_box(cx - 0.35, cz - 0.25, cx + 0.35, cz + 0.25, 0.05, OAK, 0.75)
	for sx: float in [-0.3, 0.3]:
		for sz: float in [-0.2, 0.2]:
			_box(cx + sx - 0.025, cz + sz - 0.025, cx + sx + 0.025, cz + sz + 0.025, 0.75, WOOD)
	_bowl(cx - 0.08, cz, 0.8)
	_jug(cx + 0.2, cz + 0.05, 0.8)
	_ob(Vector3(cx, 0.6, cz + 0.27), Vector3(0.5, 0.3, 0.02), Vector3.ZERO, LINEN)
	_collide(cx - 0.35, cz - 0.25, cx + 0.35, cz + 0.25, 0.8)


## A wardrobe stood in the rect, its doors' seam and handles.
func _wardrobe(x0: float, z0: float, x1: float, z1: float, front: Vector3) -> void:
	_box(x0, z0, x1, z1, 2.0, WOOD_DARK)
	var c := Vector3((x0 + x1) / 2.0, 1.0, (z0 + z1) / 2.0) + front * (((x1 - x0) if front.x != 0.0 else (z1 - z0)) / 2.0 + 0.005)
	_ob(c, Vector3(0.012 if front.x != 0.0 else 0.02, 1.8, 0.02 if front.x != 0.0 else 0.012), Vector3.ZERO, "#1e140c")
	_collide(x0, z0, x1, z1, 2.0)


## The barricade the innkeeper built at the stairhead, broken through from below: the table thrown back on its side
## across the landing, the chairs flung, the planks torn off; his blood up the wall where it caught him.
func _stairhead() -> void:
	# the stair coming up through the floor from the kitchen, its lower steps lost in the dark
	var top := 20.58
	var run := 0.43
	var rise := 0.205
	for k in 14:
		var x0 := top + k * run
		_box(x0, 9.15, x0 + run, 10.3, 0.06, "#5a4030" if k % 2 == 0 else "#543c2c", -(k + 1) * rise - 0.06)
		_box(x0, 9.15, x0 + 0.03, 10.3, rise, "#3e2a1c", -(k + 1) * rise)
	_box(top + 0.1, 9.1, 26.65, 9.15, 0.02, "#2e2016", -0.02)
	for k in range(0, 15, 2):   # the rail round the well, its balusters
		_box(top + 0.05 + k * 0.42, 10.34, top + 0.1 + k * 0.42, 10.39, 0.9, WOOD_DARK)
	_box(top, 10.32, 26.65, 10.42, 0.07, OAK, 0.9)
	_box(top - 0.12, 10.25, top + 0.08, 10.45, 1.15, WOOD_DARK)   # the newel post
	_pose([[Vector3(0, 0.38, 0), Vector3(1.6, 0.07, 0.85)], [Vector3(-0.6, 0.0, -0.3), Vector3(0.08, 0.7, 0.08)], [Vector3(0.6, 0.0, -0.3), Vector3(0.08, 0.7, 0.08)],
		[Vector3(-0.6, 0.0, 0.3), Vector3(0.08, 0.7, 0.08)], [Vector3(0.6, 0.0, 0.3), Vector3(0.08, 0.7, 0.08)]],
		W(15.6, 0, 10.75), Basis(Vector3.UP, 0.25) * Basis(Vector3.RIGHT, 1.5), [OAK, WOOD])
	_collide(14.7, 10.3, 16.5, 11.2, 0.9)
	_chair(17.6, 10.9, Basis(Vector3.UP, 2.2) * Basis(Vector3.FORWARD, 1.5))
	_chair(19.4, 11.05, Basis(Vector3.UP, -0.8) * Basis(Vector3.RIGHT, 1.4))
	for k in 5:
		_ob(Vector3(rng.randf_range(15.5, 21.0), 0.06, rng.randf_range(9.4, 11.1)), Vector3(rng.randf_range(0.8, 1.3), 0.04, 0.14),
			Vector3(0, rng.randf() * TAU, 0), "#6a5038")
	_ob(Vector3(20.2, 1.3, 9.13), Vector3(0.6, 0.9, 0.01), Vector3(0, 0, 0.3), "#3a1612")   # the smear up the wall
	_ob(Vector3(19.9, 0.04, 9.6), Vector3(0.9, 0.004, 0.6), Vector3(0, 0.4, 0), "#2a100c")


## The landing: a runner down it, a long-case clock stopped at the west end, a lamp on a bracket still burning.
func _landing() -> void:
	_ob(Vector3(9.0, 0.035, 10.25), Vector3(15.5, 0.01, 1.0), Vector3.ZERO, "#5a2a22")
	_ob(Vector3(9.0, 0.04, 10.25), Vector3(15.2, 0.004, 0.7), Vector3.ZERO, "#7a4a2a")
	_box(0.25, 9.95, 0.7, 10.55, 2.1, WOOD_DARK)   # the clock
	_ob(Vector3(0.72, 1.75, 10.25), Vector3(0.02, 0.32, 0.32), Vector3.ZERO, "#d8d0b4")
	_ob(Vector3(0.74, 1.78, 10.22), Vector3(0.01, 0.12, 0.02), Vector3(0.6, 0, 0), "#1a1a1a")
	_ob(Vector3(0.74, 1.72, 10.28), Vector3(0.01, 0.1, 0.02), Vector3(-1.2, 0, 0), "#1a1a1a")
	_collide(0.2, 9.9, 0.75, 10.6, 2.1)
	_ob(Vector3(10.6, 1.9, 9.2), Vector3(0.14, 0.06, 0.3), Vector3.ZERO, IRON)   # the lamp's bracket
	_ob(Vector3(10.6, 1.78, 9.36), Vector3(0.16, 0.24, 0.16), Vector3.ZERO, "#3a3a36")
	mb.pieces.append({ "kind": "glow", "group": g, "rect": R(10.54, 9.3, 10.66, 9.42), "h": 0.16, "color": "#ffc070", "y0": 1.7 })
	_light(10.6, 1.9, 9.7, "ffc27a", 5.0, 11.0)
	for lx: float in [3.5, 17.6]:   # two more lamps along it, so the landing's lit end to end
		_ob(Vector3(lx, 1.9, 9.2), Vector3(0.14, 0.06, 0.3), Vector3.ZERO, IRON)
		_ob(Vector3(lx, 1.78, 9.36), Vector3(0.16, 0.24, 0.16), Vector3.ZERO, "#3a3a36")
		mb.pieces.append({ "kind": "glow", "group": g, "rect": R(lx - 0.06, 9.3, lx + 0.06, 9.42), "h": 0.16, "color": "#ffc070", "y0": 1.7 })
		_light(lx, 1.9, 9.7, "ffc27a", 4.2, 10.0)
	_light(23.4, 1.9, 10.6, "ffc27a", 2.6, 7.0)   # (what comes up the stairwell)


## The north room: two narrow beds for travellers sharing, a chest between, a washstand.
func _shared_room() -> void:
	_bed(0.4, 0.35, 1.4, 2.4, "n", true, WOOL[1])
	_bed(5.8, 0.35, 6.8, 2.4, "n", false, WOOL[2])
	_chest(3.6, 0.6, true, true)
	_washstand(8.4, 4.0)
	_rug(3.6, 4.5, 2.4, 1.6)
	_stool(1.0, 6.5)
	_light(4.5, 2.0, 4.5, "a8b8d8", 3.0, 9.0)   # the window's grey


## The smith's room: he lodged here, not over the forge (the inn kept him, and his custom). The bed under the north
## wall and the nightstand by it with the smithy's key on it; his leather apron and a scorched coat on pegs, his
## hammer and tongs laid on the chest at the bed's foot with a pair of burnt gloves, a bick iron on a stump for the
## small work, horseshoes nailed over the door the right way up, a bucket of quench water, a dish of nails. The
## chair's over and the door's scored from inside: he's still in here (Game: the smith, turned; quest.smith).
func _smiths_room() -> void:
	_bed(9.45, 0.4, 10.7, 2.5, "n", false, "#5a4a3a")
	_box(10.85, 0.4, 11.45, 0.95, 0.58, OAK)   # the nightstand
	_box(10.83, 0.38, 11.47, 0.97, 0.04, WOOD_DARK, 0.58)
	_collide(10.85, 0.4, 11.45, 0.95, 0.62)
	_candle(11.3, 0.55, 0.62, 0.025, 0.06)
	mb.quest.smith_key = { "at": W(11.08, 0.63, 0.7), "rect": R(10.85, 0.4, 11.45, 0.95) }
	_chest(10.1, 3.1, true)
	_ob(Vector3(9.9, 0.5, 3.1), Vector3(0.45, 0.05, 0.05), Vector3(0, 0.3, 0), "#6b5236")   # his hammer on it
	_ob(Vector3(10.08, 0.53, 3.02), Vector3(0.09, 0.09, 0.16), Vector3(0, 0.3, 0), IRON)
	for k in 2:   # tongs
		_ob(Vector3(10.35, 0.48 + k * 0.01, 3.2), Vector3(0.5, 0.02, 0.025), Vector3(0, 0.5 + k * 0.15, 0), IRON)
	for k in 2:   # the gloves
		_ob(Vector3(9.75 + k * 0.18, 0.48, 3.3), Vector3(0.14, 0.04, 0.22), Vector3(0, 0.4 * k, 0), "#3a2418")
	_ob(Vector3(16.85, 1.6, 2.2), Vector3(0.06, 0.06, 0.08), Vector3.ZERO, WOOD_DARK)   # pegs, the apron, the coat
	_ob(Vector3(16.8, 1.05, 2.2), Vector3(0.06, 1.0, 0.6), Vector3.ZERO, "#4a2e1c")
	_ob(Vector3(16.85, 1.6, 3.4), Vector3(0.06, 0.06, 0.08), Vector3.ZERO, WOOD_DARK)
	_ob(Vector3(16.78, 1.0, 3.4), Vector3(0.12, 1.1, 0.55), Vector3.ZERO, "#2a2622")
	# the bick iron on its stump, a hammer's worth of small work about it
	_round(15.6, 6.2, 0.26, 0.55, "#5a4630")
	_ob(Vector3(15.6, 0.62, 6.2), Vector3(0.36, 0.12, 0.14), Vector3(0, 0.4, 0), "#2e2f33")
	_ob(Vector3(15.6 + 0.24, 0.63, 6.2 + 0.1), Vector3(0.18, 0.05, 0.05), Vector3(0, 0.4, 0.3), "#2e2f33")
	_collide(15.3, 5.9, 15.9, 6.5, 0.6)
	for k in 6:   # nails and shoes about it
		_ob(Vector3(15.6 + rng.randf_range(-0.6, 0.6), 0.03, 6.2 + rng.randf_range(-0.6, 0.6)), Vector3(0.05, 0.01, 0.01), Vector3(0, rng.randf() * TAU, 0), IRON)
	for k in 3:   # horseshoes over the door, inside, the right way up (the luck kept in)
		var x := 12.15 + k * 0.6
		for part: Array in [[Vector3(-0.07, 2.35, 8.88), Vector3(0.025, 0.14, 0.02), 0.2], [Vector3(0.07, 2.35, 8.88), Vector3(0.025, 0.14, 0.02), -0.2],
				[Vector3(0, 2.27, 8.88), Vector3(0.12, 0.025, 0.02), 0.0]]:
			_ob(Vector3(x, 0, 0) + (part[0] as Vector3), part[1], Vector3(0, 0, float(part[2])), "#4a4a4e")
	_model("bucket", W(14.2, 0, 1.0))
	_ob(Vector3(14.2, 0.27, 1.0), Vector3(0.26, 0.01, 0.26), Vector3.ZERO, "#1a2a2a")
	_washstand(16.4, 0.8)
	_ob(Vector3(16.4, 0.6, 1.09), Vector3(0.52, 0.31, 0.02), Vector3.ZERO, "#6a6050")   # its towel, black with his hands (over the clean one)
	_chair(13.2, 4.4, Basis(Vector3.UP, 0.8) * Basis(Vector3.RIGHT, -1.45))   # over
	for k in 5:   # the door scored from inside
		_ob(Vector3(12.25 + k * 0.22, 1.1 + rng.randf_range(-0.2, 0.2), 8.88), Vector3(0.02, 0.5, 0.01), Vector3(0, 0, rng.randf_range(-0.2, 0.2)), "#c8b090")
	_ob(Vector3(12.0, 2.05, 9.1), Vector3(0.14, 0.06, 0.3), Vector3.ZERO, IRON)   # a lamp in the room, low
	_light(13.0, 2.0, 4.0, "ffb46a", 3.4, 9.0)
	mb.quest.smith = { "at": W(14.0, 0, 6.6), "face": W(12.75, 0, 9.0), "in": g }


func _model(name: String, at: Vector3, rot := Vector3.ZERO) -> void:
	mb.model(g, name, at, rot)


## The innkeeper's room: the big bed against the east wall, his desk under the north window with the ledger open and
## a candle still burning down beside it, the strongbox, his coat on its peg, a rug.
func _innkeeper() -> void:
	_bed(25.6, 0.6, 27.7, 2.6, "e", false, WOOL[3])
	_rug(23.0, 4.5, 2.6, 2.0)
	_box(20.6, 0.35, 22.4, 1.05, 0.06, OAK, 0.74)   # the desk
	for sx: float in [20.7, 22.3]:
		_box(sx - 0.04, 0.4, sx + 0.04, 1.0, 0.74, WOOD)
	_collide(20.6, 0.35, 22.4, 1.05, 0.8)
	_ob(Vector3(21.3, 0.81, 0.7), Vector3(0.5, 0.025, 0.36), Vector3(0, 0.1, 0), "#d8cca8")   # the ledger, open
	_ob(Vector3(21.3, 0.815, 0.7), Vector3(0.012, 0.03, 0.36), Vector3(0, 0.1, 0), "#6a4a2a")
	_ob(Vector3(21.9, 0.8, 0.55), Vector3(0.06, 0.06, 0.06), Vector3.ZERO, "#1a1a2a")   # ink
	_ob(Vector3(21.95, 0.88, 0.58), Vector3(0.01, 0.16, 0.01), Vector3(0.3, 0, 0.3), "#e8e0d0")
	_candle(22.15, 0.85, 0.77, 0.03, 0.09, true)
	_light(22.15, 1.1, 0.95, "ffb24a", 3.0, 8.0)
	_chair(21.5, 1.6, Basis(Vector3.UP, PI + 0.3))
	_box(17.4, 7.8, 18.3, 8.6, 0.5, "#3a3a3c")   # the strongbox, its lid prised
	_ob(Vector3(17.85, 0.72, 7.8), Vector3(0.9, 0.04, 0.45), Vector3(-1.2, 0, 0), "#3a3a3c")
	_collide(17.4, 7.8, 18.3, 8.6, 0.5)
	_ob(Vector3(27.85, 1.6, 6.0), Vector3(0.08, 0.06, 0.06), Vector3.ZERO, WOOD_DARK)   # his coat on its peg
	_ob(Vector3(27.78, 1.1, 6.0), Vector3(0.12, 1.0, 0.5), Vector3.ZERO, "#3a3028")
	_wardrobe(25.9, 7.7, 27.8, 8.7, Vector3(0, 0, -1))
	_light(23.0, 2.0, 4.0, "a8b8d8", 2.8, 9.0)


## The south room: a guest who died in his bed and was left, the sheet drawn up over him, the candles at his head
## burnt down to their sticks; his boots by the bed, his chair.
func _dead_guest() -> void:
	_bed(0.5, 17.4, 2.6, 19.6, "w", true, LINEN)
	_ob(Vector3(1.55, 0.62, 18.5), Vector3(1.7, 0.22, 0.5), Vector3.ZERO, LINEN)   # under the sheet
	_ob(Vector3(0.85, 0.66, 18.5), Vector3(0.3, 0.26, 0.32), Vector3.ZERO, LINEN)
	for sz: float in [17.1, 19.9]:
		_round(0.6, sz, 0.05, 0.06, "#6a5a4a", 0.0)
		_candle(0.6, sz, 0.06, 0.03, 0.05)
	_ob(Vector3(2.9, 0.12, 17.5), Vector3(0.14, 0.24, 0.3), Vector3.ZERO, "#2a2018")
	_ob(Vector3(3.1, 0.12, 17.45), Vector3(0.14, 0.24, 0.3), Vector3(0, 0.3, 0), "#2a2018")
	_chair(3.5, 18.9, Basis(Vector3.UP, -PI / 2.0))
	_chest(7.6, 19.3, true)
	_washstand(8.4, 14.0)


## The maid's room: a narrow bed under the window, her chair with the mending in a basket beside it, a little shelf.
func _maids_room() -> void:
	_bed(9.4, 18.0, 11.4, 19.6, "w", true, WOOL[1])
	_chair(13.2, 18.6, Basis(Vector3.UP, PI))
	_round(14.0, 19.1, 0.22, 0.25, "#8a7448")
	_ob(Vector3(14.0, 0.28, 19.1), Vector3(0.3, 0.06, 0.25), Vector3(0, 0.4, 0), "#9a8a7a")
	_box(16.5, 12.2, 16.9, 14.0, 0.03, OAK, 1.5)   # (into the wall)
	for k in 3:
		_ob(Vector3(16.6, 1.62, 12.5 + k * 0.5), Vector3(0.12, 0.2, 0.08), Vector3.ZERO, [CLAY, PEWTER, "#4a3a2a"][k])
	_light(13.0, 2.0, 16.0, "a8b8d8", 2.8, 8.0)


## The linen store: shelves round it stacked with folded sheets, a tin bath, a basket.
func _linen() -> void:
	for side: Array in [[17.3, 12.0, 17.8, 19.6], [21.2, 12.0, 21.7, 19.6]]:
		for zz: float in [float(side[1]) + 0.04, (float(side[1]) + float(side[3])) / 2.0, float(side[3]) - 0.04]:   # its uprights (in from its edges)
			for xx: float in [float(side[0]) + 0.04, float(side[2]) - 0.04]:
				_box(xx - 0.025, zz - 0.025, xx + 0.025, zz + 0.025, 1.78, WOOD_DARK)
		for y: float in [0.5, 1.1, 1.7]:
			_box(side[0], side[1], side[2], side[3], 0.04, OAK, y)
			var z: float = side[1] + 0.15
			while z < float(side[3]) - 0.4:
				_box(side[0] + 0.05, z, side[2] - 0.05, z + 0.4, rng.randf_range(0.12, 0.3), [LINEN, "#cfc6b0", "#c8bea8"][rng.randi() % 3], y + 0.04)
				z += 0.48
		_collide(side[0], side[1], side[2], side[3], 2.0)
	_ob(Vector3(19.5, 0.22, 17.5), Vector3(1.5, 0.44, 0.75), Vector3.ZERO, "#6a6c6e")   # the bath
	_ob(Vector3(19.5, 0.39, 17.5), Vector3(1.36, 0.02, 0.6), Vector3.ZERO, "#2a2c2e")   # (the water under the rim)
	_collide(18.75, 17.1, 20.25, 17.9, 0.45)
	_round(19.5, 13.5, 0.3, 0.4, "#8a7448")


## The corner room: someone shut himself in, the wardrobe dragged across the door; it was pushed over from outside
## and lies on its face across the floor. The bed stripped to the boards and its sheets knotted at the window.
func _shut_room() -> void:
	_pose([[Vector3(0, 0.25, 0), Vector3(1.0, 0.5, 2.0)]], W(25.0, 0, 13.6), Basis(Vector3.UP, 0.3), [WOOD_DARK])
	_collide(24.3, 12.5, 25.8, 14.7, 0.6)
	_box(23.0, 17.6, 24.0, 19.6, 0.32, WOOD)   # the bed stripped
	_box(22.95, 19.62, 24.05, 19.7, 0.9, WOOD_DARK)
	_collide(23.0, 17.6, 24.0, 19.6, 0.4)
	for k in 5:   # the sheets knotted into a rope, up off the floor to the window
		_ob(Vector3(26.2 + k * 0.22, 0.2 + k * 0.24, 19.6 - k * 0.04), Vector3(0.12, 0.4, 0.12), Vector3(0.2, 0, 0.4), LINEN)
	_ob(Vector3(25.0, 1.2, 19.85), Vector3(0.9, 0.03, 0.03), Vector3.ZERO, WOOD)
	_chair(26.8, 15.6, Basis(Vector3.UP, 1.0) * Basis(Vector3.RIGHT, 1.45))


func _passage() -> void:
	const PROP := "#4a3a28"
	var n := 8
	for k in n:   # the props every 3.5 m: a post against each wall, a corbel on each, a sill across the floor
		var z := 1.9 + k * 3.5
		for x: float in [0.24, 2.16]:
			_box(x - 0.07, z - 0.08, x + 0.07, z + 0.08, 2.3, PROP)
			_ob(Vector3(x + (0.06 if x < 1.0 else -0.06), 2.26, z), Vector3(0.25, 0.1, 0.18), Vector3.ZERO, "#3e3022")
		_box(0.16, z - 0.1, 2.24, z + 0.1, 0.04, "#3e3022")
	# a cask they never fetched, on its side against the east wall
	_cask(Vector3(1.7, 0.36, 20.4), 0.15, 0.75, 0.34, "#5a4030")
	_collide(1.28, 19.95, 2.25, 20.85, 0.7)
	# a crate stove in, its boards about
	_box(0.18, 8.7, 0.75, 9.3, 0.42, "#6a5236")
	_box(0.22, 8.74, 0.71, 9.26, 0.02, "#241c14", 0.41)
	_ob(Vector3(1.0, 0.03, 9.6), Vector3(0.1, 0.03, 0.6), Vector3(0, 0.7, 0), "#6a5236")
	_ob(Vector3(1.25, 0.03, 9.2), Vector3(0.1, 0.03, 0.5), Vector3(0, -0.3, 0), "#6a5236")
	_collide(0.15, 8.65, 0.8, 9.35, 0.45)
	# the lantern, on its side, cold
	_ob(Vector3(1.4, 0.08, 14.2), Vector3(0.16, 0.16, 0.14), Vector3(0, 0.4, PI / 2.0), "#3a3a36")
	_ob(Vector3(1.4, 0.08, 14.2), Vector3(0.1, 0.12, 0.1), Vector3(0, 0.4, PI / 2.0), "#5a6058")
	# rat bones, a candle stub in a niche in the west wall, a puddle where it seeps, a rope coiled
	for k in 5:
		_ob(Vector3(1.0 + rng.randf_range(-0.08, 0.08), 0.015, 4.6 + k * 0.05), Vector3(0.015, 0.015, 0.09), Vector3(0, rng.randf() * PI, 0), BONE)
	_box(0.1, 16.8, 0.16, 17.1, 0.02, "#2a241e", 1.4)
	_round(0.13, 16.95, 0.025, 0.06, "#d8ceb2", 1.42)
	_box(0.6, 23.6, 1.9, 25.2, 0.004, "#2c3236", 0.01)
	for k in 3:
		_round(1.85, 11.6, 0.22 - k * 0.04, 0.04, "#8a7a5a", k * 0.04)


# --- small things ---------------------------------------------------------------------------------------------

## A cask on its side: an octagon in section, `length` along its axis (yaw turns the axis from z), iron hoops.
## `tap`: a brass spigot in the end toward +axis.
func _cask(c: Vector3, yaw: float, length: float, r: float, col: String, tap := false) -> void:
	for k in 4:
		_ob(c, Vector3(2.0 * r, 0.83 * r, length), Vector3(0, yaw, PI / 4.0 * k), col)
	var ax := Basis(Vector3.UP, yaw)
	for f: float in [-0.4, -0.14, 0.14, 0.4]:
		for k in 4:
			_ob(c + ax * Vector3(0, 0, f * length), Vector3(2.1 * r, 0.87 * r, 0.04), Vector3(0, yaw, PI / 4.0 * k), IRON)
	if tap:
		_ob(c + ax * Vector3(0, -r * 0.45, length / 2.0 + 0.06), Vector3(0.05, 0.05, 0.12), Vector3(0, yaw, 0), BRASS)
		_ob(c + ax * Vector3(0, -r * 0.45 + 0.06, length / 2.0 + 0.1), Vector3(0.02, 0.09, 0.02), Vector3(0, yaw, 0), BRASS)


## A barrel stood up: staves, two hoops, a lid.
func _barrel(x: float, z: float, r: float, h: float, col := "#5a4430", y0 := 0.0) -> void:
	_round(x, z, r, h, col, y0)
	for hy: float in [0.18, h - 0.22]:
		_round(x, z, r + 0.012, 0.045, IRON, y0 + hy)
	_round(x, z, r - 0.03, 0.02, "#4a3626", y0 + h)


func _plate(x: float, z: float, y: float, col := PEWTER) -> void:
	_round(x, z, 0.12, 0.015, col, y)


func _tankard(x: float, z: float, y: float, col := PEWTER) -> void:
	_round(x, z, 0.05, 0.13, col, y)
	_ob(Vector3(x + 0.065, y + 0.07, z), Vector3(0.02, 0.08, 0.02), Vector3.ZERO, col)


## A tankard knocked over, rolled a little, and what was in it soaked into the wood.
func _spilt(x: float, z: float, y: float, yaw: float) -> void:
	_ob(Vector3(x, y + 0.05, z), Vector3(0.13, 0.1, 0.1), Vector3(0, yaw, 0), PEWTER)
	_ob(Vector3(x + cos(yaw) * 0.22, y + 0.002, z - sin(yaw) * 0.22), Vector3(0.32, 0.004, 0.2), Vector3(0, yaw + 0.3, 0), "#2a1e14")


func _bottle(x: float, z: float, y: float, h: float, col: String) -> void:
	_round(x, z, 0.045, h * 0.68, col, y)
	_round(x, z, 0.018, h * 0.32, col, y + h * 0.68)


func _jug(x: float, z: float, y: float, col := CLAY) -> void:
	_round(x, z, 0.08, 0.2, col, y)
	_round(x, z, 0.045, 0.07, col, y + 0.2)
	_ob(Vector3(x + 0.09, y + 0.14, z), Vector3(0.025, 0.12, 0.03), Vector3.ZERO, col)


## A candle stuck in the neck of a bottle, wax run down it.
func _bottle_candle(x: float, z: float, y: float) -> void:
	_bottle(x, z, y, 0.24, BOTTLES[0])
	_round(x, z, 0.022, 0.07, WAX[0], y + 0.24)
	_round(x, z, 0.05, 0.012, WAX[1], y + 0.16)


func _bread(x: float, z: float, y: float, yaw: float) -> void:
	_ob(Vector3(x, y + 0.055, z), Vector3(0.26, 0.11, 0.15), Vector3(0, yaw, 0), BREAD)
	for k in 3:
		_ob(Vector3(x, y + 0.11, z) + Basis(Vector3.UP, yaw) * Vector3(-0.07 + 0.07 * k, 0, 0), Vector3(0.02, 0.006, 0.13),
			Vector3(0, yaw + 0.25, 0), "#c8925a")


func _cheese(x: float, z: float, y: float) -> void:
	_round(x, z, 0.15, 0.1, "#d8b048", y)
	_ob(Vector3(x + 0.24, y + 0.04, z + 0.05), Vector3(0.14, 0.08, 0.07), Vector3(0, 0.4, 0), "#e2c060")


## A joint on a board, the bone out of one end.
func _joint(x: float, z: float, y: float, yaw: float) -> void:
	_ob(Vector3(x, y + 0.012, z), Vector3(0.42, 0.024, 0.28), Vector3(0, yaw, 0), OAK_PALE)
	_ob(Vector3(x, y + 0.1, z), Vector3(0.28, 0.15, 0.19), Vector3(0, yaw, 0), "#7a3424")
	_ob(Vector3(x, y + 0.11, z) + Basis(Vector3.UP, yaw) * Vector3(0.2, 0, 0), Vector3(0.14, 0.035, 0.035), Vector3(0, yaw, 0.2), BONE)


func _pie(x: float, z: float, y: float) -> void:
	_round(x, z, 0.13, 0.06, "#a8703a", y)
	_round(x, z, 0.1, 0.006, "#8a5a2a", y + 0.06)


func _bowl(x: float, z: float, y: float) -> void:
	_round(x, z, 0.09, 0.05, "#6a4a30", y)
	_round(x, z, 0.075, 0.006, "#4a3018", y + 0.044)


func _apples(x: float, z: float, y: float, n: int) -> void:
	for k in n:
		_round(x + rng.randf_range(-0.12, 0.12), z + rng.randf_range(-0.12, 0.12), 0.04, 0.07, ["#8a2a22", "#6a7a2a", "#a8402a"][k % 3], y)


## A trestle table along x, its top at 0.76, and a bench each side; `n`: the benches (0 none, 1 north, 2 both).
func _table(cx: float, cz: float, l: float, n := 2) -> void:
	var top := 0.76
	_box(cx - l / 2.0, cz - 0.42, cx + l / 2.0, cz + 0.42, 0.07, OAK, top - 0.07)
	for s: float in [-1.0, 1.0]:
		_box(cx + s * (l / 2.0 - 0.35) - 0.05, cz - 0.32, cx + s * (l / 2.0 - 0.35) + 0.05, cz + 0.32, top - 0.07, WOOD)
		_box(cx + s * (l / 2.0 - 0.35) - 0.09, cz - 0.36, cx + s * (l / 2.0 - 0.35) + 0.09, cz + 0.36, 0.06, WOOD_DARK)
	_box(cx - l / 2.0 + 0.4, cz - 0.04, cx + l / 2.0 - 0.4, cz + 0.04, 0.07, WOOD_DARK, 0.18)
	_collide(cx - l / 2.0, cz - 0.42, cx + l / 2.0, cz + 0.42, top)
	for b in n:
		_bench(cx, cz + (-0.72 if b == 0 else 0.72), l - 0.2)


func _bench(cx: float, cz: float, l: float) -> void:
	_box(cx - l / 2.0, cz - 0.15, cx + l / 2.0, cz + 0.15, 0.05, OAK, 0.4)
	for s: float in [-1.0, 1.0]:
		_box(cx + s * (l / 2.0 - 0.2) - 0.04, cz - 0.12, cx + s * (l / 2.0 - 0.2) + 0.04, cz + 0.12, 0.4, WOOD)
	_collide(cx - l / 2.0, cz - 0.15, cx + l / 2.0, cz + 0.15, 0.45)


func _stool(x: float, z: float) -> void:
	_round(x, z, 0.19, 0.05, OAK, 0.42)
	for k in 3:
		var a := TAU * k / 3.0 + 0.4
		_ob(Vector3(x + cos(a) * 0.11, 0.21, z + sin(a) * 0.11), Vector3(0.04, 0.42, 0.04), Vector3(sin(a) * 0.12, 0, -cos(a) * 0.12), WOOD)


## A chair with a back, `yaw` the way it faces (0: +z); parts for _pose.
static func _chair_parts() -> Array:
	return [[Vector3(0, 0.44, 0), Vector3(0.42, 0.05, 0.42)], [Vector3(-0.18, 0.22, -0.18), Vector3(0.05, 0.44, 0.05)],
		[Vector3(0.18, 0.22, -0.18), Vector3(0.05, 0.44, 0.05)], [Vector3(-0.18, 0.22, 0.18), Vector3(0.05, 0.44, 0.05)],
		[Vector3(0.18, 0.22, 0.18), Vector3(0.05, 0.44, 0.05)], [Vector3(-0.18, 0.72, -0.19), Vector3(0.05, 0.56, 0.05)],
		[Vector3(0.18, 0.72, -0.19), Vector3(0.05, 0.56, 0.05)], [Vector3(0, 0.88, -0.19), Vector3(0.42, 0.16, 0.04)]]


func _chair(x: float, z: float, b: Basis) -> void:
	_pose(_chair_parts(), Vector3(x, 0, z), b, [OAK, WOOD, WOOD, WOOD, WOOD, WOOD, WOOD, OAK])


## Logs stacked against a wall, ends out: `rows` high, `n` along z, each `len` long along x.
func _logs(x0: float, z0: float, n: int, rows: int, len_: float, y0 := 0.0) -> void:
	for j in rows:
		for k in n - (j % 2):
			var z := z0 + 0.09 + k * 0.17 + (0.085 if j % 2 == 1 else 0.0)
			_ob(Vector3(x0 + len_ / 2.0 + rng.randf_range(-0.04, 0.04), y0 + 0.08 + j * 0.145, z), Vector3(len_, 0.15, 0.15),
				Vector3(rng.randf_range(-0.6, 0.6), 0, 0), ["#5a4630", "#4e3c28", "#665036"][(j + k) % 3])
			_ob(Vector3(x0 + len_ + 0.002, y0 + 0.08 + j * 0.145, z), Vector3(0.004, 0.12, 0.12), Vector3.ZERO, "#a88a5a")


func _light(x: float, y: float, z: float, col: String, intensity: float, dist: float, area := "") -> void:
	mb._late_lights.append({ "type": "point", "pos": [o.x + x, y, o.y + z], "color": col, "intensity": intensity,
		"distance": dist, "decay": 1.4, "area": area if area != "" else g })


## A glow in the lake pipe's joints: dark till the mill's power runs (Cellar lights it), so not a map piece.
func _glow(x0: float, z0: float, x1: float, z1: float, h: float, y0: float, col := GLOW) -> void:
	if not mb.quest.has("pipe_glow"):
		mb.quest.pipe_glow = []
	mb.quest.pipe_glow.append({ "rect": R(x0, z0, x1, z1), "h": h, "color": col, "y0": y0 })


# --- the taproom ----------------------------------------------------------------------------------------------

## The bar along the north of the taproom, open at its east end; casks stacked to close its west end.
func _bar() -> void:
	var x0 := 3.2
	var x1 := 12.6
	_box(x0, 3.98, x1, 4.72, 1.02, "#4e3826")
	_box(x0 - 0.08, 3.9, x1 + 0.08, 4.84, 0.06, OAK_PALE, 1.02)
	var x := x0 + 0.4
	while x < x1 - 0.2:   # the planks of its front
		_box(x - 0.025, 4.72, x + 0.025, 4.75, 0.96, "#3a2a1c", 0.03)
		x += 0.7
	_box(x0, 4.7, x1, 4.8, 0.12, "#33261a")
	_ob(Vector3((x0 + x1) / 2.0, 0.2, 5.0), Vector3(x1 - x0 - 0.3, 0.04, 0.04), Vector3.ZERO, BRASS)   # the foot rail
	for k in 6:
		_ob(Vector3(x0 + 0.6 + k * 1.65, 0.1, 4.9), Vector3(0.03, 0.2, 0.16), Vector3.ZERO, BRASS)
	_collide(x0 - 0.08, 3.9, x1 + 0.08, 4.84, 1.08)
	var y := 1.08
	for t: Array in [[3.8, 4.3], [4.5, 4.45], [7.9, 4.25], [8.15, 4.35], [11.6, 4.3]]:
		_tankard(float(t[0]), float(t[1]), y)
	_spilt(6.2, 4.35, y, 0.6)
	_jug(5.3, 4.3, y)
	_bottle_candle(9.6, 4.35, y)
	_plate(10.6, 4.4, y, OAK_PALE)
	_bread(10.6, 4.4, y + 0.015, 0.3)
	for k in 5:   # coins left on the bar
		_round(7.0 + rng.randf_range(-0.15, 0.15), 4.4 + rng.randf_range(-0.1, 0.1), 0.02, 0.006, "#a8903a", y)
	# its west end shut by a stack of casks, two up
	for k in 3:
		_barrel(0.65 + k * 0.92, 4.35, 0.42, 0.95)
	for k in 2:
		_barrel(1.1 + k * 0.92, 4.35, 0.33, 0.62, "#4e3a28", 0.97)
	_collide(0.15, 3.85, x0, 4.85, 1.6)
	# behind it, against the north wall: the casks on their stillage, taps toward the bar
	_box(0.4, 0.35, 5.8, 0.5, 0.32, WOOD_DARK)
	_box(0.4, 1.25, 5.8, 1.4, 0.32, WOOD_DARK)
	for k in 4:
		_cask(Vector3(1.0 + k * 1.3, 0.9, 0.9), 0.0, 1.1, 0.55, ["#5a4430", "#4e3a28", "#5e4632", "#523e2c"][k], true)
	_collide(0.15, 0.15, 5.9, 1.55, 1.45)
	# a cloth and a tray on the floor behind the bar, a broom
	_ob(Vector3(8.2, 0.035, 2.6), Vector3(0.4, 0.01, 0.3), Vector3(0, 0.7, 0), "#8a8270")
	_ob(Vector3(12.1, 0.8, 0.4), Vector3(0.03, 1.5, 0.03), Vector3(0.12, 0, 0.1), "#8a6a42")
	_ob(Vector3(12.2, 0.08, 0.5), Vector3(0.26, 0.16, 0.1), Vector3(0, 0.2, 0.1), "#a8925a")


## Shelves on the north wall behind the bar: bottles, crocks and jugs, plates stood on edge, tankards on pegs.
## The lamp glass (Crafting) stands on the middle shelf with the bottles round it, no gap left to point it out.
func _back_shelf() -> void:
	var x0 := 6.2
	var x1 := 12.5
	for x: float in [x0, (x0 + x1) / 2.0, x1]:
		_box(x - 0.05, 0.15, x + 0.05, 0.58, 2.4, WOOD_DARK)
	var tops := [0.9, 1.43, 1.96]
	for y: float in tops:
		_box(x0 - 0.03, 0.15, x1 + 0.03, 0.6, 0.04, OAK, y - 0.04)
	_box(x0, 0.15, x1, 0.55, 0.5, "#3e2c1e")   # a cupboard under
	_collide(x0 - 0.05, 0.15, x1 + 0.05, 0.62, 2.4)
	var glass_x := 10.55
	for i in tops.size():
		var y: float = tops[i]
		var x := x0 + 0.18
		while x < x1 - 0.12:
			if i == 1 and absf(x - glass_x) < 0.16:
				x = glass_x + 0.17
				continue
			if x > (x0 + x1) / 2.0 - 0.1 and x < (x0 + x1) / 2.0 + 0.1:
				x += 0.16
				continue
			var z := 0.33 + rng.randf_range(-0.06, 0.06)
			var roll := rng.randf()
			if i == 2 and roll < 0.45:
				_ob(Vector3(x, y + 0.125, 0.24), Vector3(0.24, 0.24, 0.015), Vector3(-0.18, 0, 0), PEWTER)   # a plate on edge
				x += 0.28
				continue
			if roll < 0.55:
				_bottle(x, z, y, rng.randf_range(0.22, 0.3), BOTTLES[rng.randi() % BOTTLES.size()])
				x += rng.randf_range(0.11, 0.16)
			elif roll < 0.75:
				_jug(x, z, y, [CLAY, "#8a6a4a", "#a89878"][rng.randi() % 3])
				x += 0.22
			elif roll < 0.9:
				_round(x, z, 0.07, 0.16, ["#6a5a48", "#8a7a5a"][rng.randi() % 2], y)   # a crock
				_round(x, z, 0.075, 0.02, "#3a2e22", y + 0.16)
				x += 0.19
			else:
				_tankard(x, z, y)
				x += 0.16
	for k in 7:   # tankards on pegs under the top shelf
		var px := x0 + 0.5 + k * 0.85
		_ob(Vector3(px, 1.78, 0.3), Vector3(0.02, 0.02, 0.18), Vector3.ZERO, WOOD_DARK)
		_round(px, 0.38, 0.05, 0.13, PEWTER if k % 3 else "#6a4a30", 1.62)


## The slate over the casks: rows of chalked tallies, one row to a regular, and across row after row the stroke
## that ends a slate's account for good.
func _tally() -> void:
	var x0 := 0.9
	var x1 := 4.9
	_box(x0 - 0.06, 0.15, x1 + 0.06, 0.2, 0.86, WOOD_DARK, 1.6)
	_box(x0, 0.2, x1, 0.21, 0.74, "#26282a", 1.66)
	for r in 6:
		var y := 2.3 - r * 0.12
		var n := rng.randi_range(4, 14)
		for k in n:
			var x := x0 + 0.85 + k * 0.08 + int(k / 5.0) * 0.06
			if k % 5 == 4:
				_ob(Vector3(x - 0.16, y - 0.03, 0.215), Vector3(0.36, 0.012, 0.004), Vector3(0, 0, 0.35), "#c8c4b8")
			else:
				_ob(Vector3(x, y - 0.03, 0.215), Vector3(0.012, 0.075, 0.004), Vector3.ZERO, "#c8c4b8")
		_ob(Vector3(x0 + 0.42, y - 0.03, 0.215), Vector3(0.5, 0.03, 0.004), Vector3.ZERO, "#a8a498")   # a name, too faint to read
		if r != 3:
			_ob(Vector3((x0 + x1) / 2.0, y - 0.03, 0.218), Vector3(x1 - x0 - 0.2, 0.014, 0.004), Vector3(0, 0, rng.randf_range(-0.04, 0.04)), "#e8e4d8")


## The hearth on the west wall: a stone breast, the fire long cold, a pot on the hearthstone, antlers over the
## mantel, logs by it; a settle each side and a rug before it.
func _hearth() -> void:
	var z0 := 8.4
	var z1 := 13.6
	_box(0.15, z0, 1.25, z1, 2.9, HEARTH_STONE, 0.0, "block")
	_box(1.24, 9.5, 1.27, 12.5, 1.25, "#141210")   # the firebox's mouth
	_box(1.22, 9.3, 1.36, 12.7, 0.24, "#3e2a1c", 1.25)   # its lintel
	_box(1.25, z0, 1.5, z1, 0.08, OAK, 1.72)   # the mantel
	_box(1.25, 9.0, 2.35, 13.0, 0.06, "#5a554c")   # the hearthstone
	_ob(Vector3(1.22, 0.07, 11.0), Vector3(0.5, 0.02, 2.4), Vector3.ZERO, "#4a4642")   # ash
	for k in 3:   # charred ends
		_ob(Vector3(1.25, 0.12, 10.4 + k * 0.6), Vector3(0.55, 0.1, 0.1), Vector3(0, 0.3 * (k - 1), 0.1), "#1e1a16")
	for s: float in [-1.0, 1.0]:   # the fire dogs
		_ob(Vector3(1.4, 0.18, 11.0 + s * 0.9), Vector3(0.3, 0.04, 0.04), Vector3.ZERO, IRON)
		_ob(Vector3(1.52, 0.28, 11.0 + s * 0.9), Vector3(0.04, 0.28, 0.04), Vector3.ZERO, IRON)
	_round(1.85, 10.1, 0.24, 0.3, "#1e1e20", 0.06)   # the pot, and its lid ajar
	_ob(Vector3(1.88, 0.38, 10.1), Vector3(0.4, 0.02, 0.4), Vector3(0.12, 0, 0.1), "#2a2a2c")
	_ob(Vector3(1.95, 0.42, 12.2), Vector3(0.03, 0.85, 0.03), Vector3(0.4, 0, 0.15), IRON)   # a poker against the stone
	_ob(Vector3(1.7, 0.2, 12.6), Vector3(0.3, 0.06, 0.5), Vector3(0, 0.3, 0.2), "#5a3a26")   # the bellows
	for k in 2:   # candlesticks and a jug on the mantel
		_round(1.38, 9.0 + k * 4.0, 0.04, 0.05, BRASS, 1.8)
		_round(1.38, 9.0 + k * 4.0, 0.02, 0.14, WAX[k], 1.85)
	_jug(1.38, 11.6, 1.8, "#8a6a4a")
	_plate(1.36, 10.4, 1.8)
	# a stag's antlers on a shield of oak over the mantel
	_ob(Vector3(1.27, 2.3, 11.0), Vector3(0.04, 0.34, 0.28), Vector3.ZERO, OAK_PALE)
	for s: float in [-1.0, 1.0]:
		var base := Vector3(1.32, 2.38, 11.0 + s * 0.06)
		var beam := Vector3(0, 0.42, s * 0.3)
		_ob(base + beam * 0.5, Vector3(0.035, beam.length(), 0.035), Vector3(atan2(beam.z, beam.y), 0, 0), "#d8ccb0")
		for t: Array in [[0.3, Vector3(0, 0.12, s * 0.16)], [0.6, Vector3(0, 0.16, s * 0.06)], [0.95, Vector3(0, 0.14, -s * 0.05)],
				[0.95, Vector3(0, 0.08, s * 0.14)]]:
			var at: Vector3 = base + beam * float(t[0])
			var d: Vector3 = t[1]
			_ob(at + d * 0.5, Vector3(0.025, d.length(), 0.025), Vector3(atan2(d.z, d.y), 0, 0), "#d8ccb0")
	_collide(0.15, z0, 1.3, z1, 2.9, "stone")
	_logs(0.15, 13.7, 5, 5, 0.9)
	_collide(0.15, 13.65, 1.1, 14.6, 0.85)
	_rug(3.0, 11.0, 1.8, 2.8)
	for side: float in [-1.0, 1.0]:   # the settles: high backs to keep the draught off
		var z := 11.0 + side * 2.55
		_box(1.6, z - 0.22, 3.8, z + 0.22, 0.06, OAK, 0.42)
		_box(1.6, z + side * 0.22 - 0.04, 3.8, z + side * 0.22 + 0.04, 1.45, WOOD, 0.0)
		_box(1.56, z - 0.24, 1.64, z + 0.24, 0.75, WOOD)
		_box(3.76, z - 0.24, 3.84, z + 0.24, 0.75, WOOD)
		_collide(1.6, z - 0.26, 3.8, z + 0.26, 1.45)
	_round(3.0, 11.0, 0.42, 0.05, OAK, 0.6)   # a round table between them, a game of dice left on it
	_round(3.0, 11.0, 0.07, 0.6, WOOD)
	_round(3.0, 11.0, 0.25, 0.04, WOOD_DARK)
	_collide(2.6, 10.6, 3.4, 11.4, 0.65)
	_tankard(2.8, 10.85, 0.65)
	_tankard(3.25, 11.2, 0.65, "#6a4a30")
	for k in 3:
		_ob(Vector3(3.0 + k * 0.06, 0.67, 11.05 - k * 0.05), Vector3(0.03, 0.03, 0.03), Vector3(0, rng.randf() * TAU, 0), "#e0d8c0")


func _rug(cx: float, cz: float, w: float, l: float) -> void:
	_ob(Vector3(cx, 0.04, cz), Vector3(w, 0.012, l), Vector3(0, 0.04, 0), "#6a2e24")
	_ob(Vector3(cx, 0.047, cz), Vector3(w - 0.24, 0.004, l - 0.24), Vector3(0, 0.04, 0), "#7e4a2a")
	_ob(Vector3(cx, 0.05, cz), Vector3(w - 0.6, 0.004, l - 0.6), Vector3(0, 0.04, 0), "#5a2a22")


## Tables laid for a meal nobody finished.
func _tables() -> void:
	var y := 0.76
	_table(6.0, 8.4, 2.6)
	_plate(5.2, 8.25, y)
	_joint(6.0, 8.45, y, 0.2)
	_bread(6.9, 8.6, y, -0.4)
	_tankard(5.0, 8.65, y)
	_tankard(7.1, 8.2, y)
	_bowl(5.6, 8.65, y)
	_apples(6.6, 8.2, y, 3)
	_table(11.2, 9.6, 2.6)
	_cheese(10.5, 9.5, y)
	_pie(11.5, 9.7, y)
	_plate(12.1, 9.4, y)
	_plate(12.1, 9.85, y)
	_bottle_candle(11.0, 9.3, y)
	_jug(12.35, 9.75, y + 0.015)
	_spilt(10.4, 9.85, y, 2.2)
	_table(7.2, 14.4, 2.6)
	_bread(6.4, 14.3, y, 0.2)
	_bowl(7.0, 14.6, y)
	_bowl(7.8, 14.2, y)
	_tankard(7.6, 14.65, y)
	_tankard(6.6, 14.6, y, "#6a4a30")
	_bottle_candle(7.4, 14.3, y)
	# the last table over on its side, its benches kicked away, its supper on the floor
	var b := Basis(Vector3.UP, 0.25) * Basis(Vector3.RIGHT, PI / 2.0)
	_pose([[Vector3(0, 0, 0), Vector3(2.4, 0.07, 0.84)], [Vector3(-0.85, 0.35, 0), Vector3(0.1, 0.7, 0.64)],
		[Vector3(0.85, 0.35, 0), Vector3(0.1, 0.7, 0.64)]], Vector3(12.6, 0, 15.6), b, [OAK, WOOD, WOOD])
	_collide_along(Vector2(12.6, 15.6), 0.25, 2.4, 0.5, 0.85)
	_ob(Vector3(13.4, 0.22, 14.6), Vector3(2.0, 0.05, 0.3), Vector3(0.0, 0.9, 1.1), OAK)
	_collide_along(Vector2(13.4, 14.6), 0.9, 2.0, 0.35, 0.45)
	_chair(11.0, 16.8, Basis(Vector3.UP, 1.2) * Basis(Vector3.FORWARD, PI / 2.0))
	_plate(11.6, 14.9, 0.035)
	_spilt(12.2, 17.0, 0.03, 0.9)
	_bread(13.9, 16.6, 0.035, 1.1)
	_apples(10.9, 15.3, 0.035, 2)
	_round(14.2, 15.9, 0.13, 0.015, PEWTER, 0.035)
	# a barrel by the door with a board on it, stools round it
	_barrel(3.0, 17.8, 0.4, 0.9)
	_round(3.0, 17.8, 0.5, 0.04, OAK, 0.92)
	_collide(2.55, 17.35, 3.45, 18.25, 0.96)
	_tankard(3.1, 17.7, 0.96)
	_stool(2.1, 18.4)
	_stool(3.9, 18.3)
	_stool(3.6, 16.9)
	_chair(4.4, 7.4, Basis(Vector3.UP, PI + 0.2))
	_chair(13.0, 7.9, Basis(Vector3.UP, PI - 0.4))
	_collide(4.15, 7.15, 4.65, 7.65, 0.9)
	_collide(12.75, 7.65, 13.25, 8.15, 0.9)


## A regular who never got up: at the near table's south bench, slumped over his supper.
func _regular() -> void:
	var x := 7.9
	var bz := 15.12
	var shirt := "#4e4232"
	_ob(Vector3(x, 0.55, bz), Vector3(0.36, 0.2, 0.28), Vector3(-0.3, 0, 0), shirt)                 # hips on the bench
	_ob(Vector3(x, 0.74, bz - 0.24), Vector3(0.38, 0.22, 0.5), Vector3(-1.05, 0, 0), shirt)        # back, bent over
	_ob(Vector3(x - 0.02, 0.86, bz - 0.62), Vector3(0.2, 0.2, 0.22), Vector3(0.3, 0.5, 1.4), BONE)  # his skull on the table, on its side
	_ob(Vector3(x + 0.1, 0.82, bz - 0.74), Vector3(0.14, 0.04, 0.1), Vector3(0, 0.5, 1.2), BONE)
	for s: float in [-1.0, 1.0]:
		_ob(Vector3(x + s * 0.24, 0.8, bz - 0.6), Vector3(0.06, 0.06, 0.4), Vector3(0, s * 0.3, 0), shirt)   # arms on the table
		_ob(Vector3(x + s * 0.3, 0.79, bz - 0.86), Vector3(0.05, 0.04, 0.12), Vector3(0, s * 0.6, 0), BONE)
		_ob(Vector3(x + s * 0.11, 0.47, bz + 0.22), Vector3(0.12, 0.1, 0.42), Vector3.ZERO, "#3a3226")    # thighs
		_ob(Vector3(x + s * 0.12, 0.24, bz + 0.42), Vector3(0.09, 0.44, 0.09), Vector3(0.1, 0, 0), "#3a3226")
		_ob(Vector3(x + s * 0.12, 0.05, bz + 0.5), Vector3(0.12, 0.09, 0.24), Vector3.ZERO, "#2a2018")   # boots
	_tankard(x + 0.42, bz - 0.78, 0.76)


func _taproom_odds() -> void:
	# a bench under the south windows, a cloak dropped on it
	_bench(11.5, 19.45, 2.4)
	_ob(Vector3(11.0, 0.5, 19.4), Vector3(0.7, 0.06, 0.35), Vector3(0, 0.2, 0.05), "#3a4a3a")
	# by the door, pegs with a coat and a hat; pilgrims' badges nailed to the frame
	for k in 3:
		_ob(Vector3(4.0 + k * 0.35, 1.7, 19.8), Vector3(0.03, 0.03, 0.12), Vector3.ZERO, WOOD_DARK)
	_ob(Vector3(4.35, 1.3, 19.72), Vector3(0.36, 0.75, 0.08), Vector3.ZERO, "#4a3e2e")
	for k in 4:
		_ob(Vector3(4.9, 1.2 + k * 0.17, 19.83), Vector3(0.06, 0.08, 0.01), Vector3(0, 0, 0.3 * (k - 1)), ["#9a9a92", "#a8903a"][k % 2])
	# a rack of crooks and staffs by the east doorway; a lantern on a hook, cold
	_ob(Vector3(16.6, 0.9, 14.0), Vector3(0.04, 1.8, 0.04), Vector3(0.1, 0, 0.08), "#7a5c3a")
	_ob(Vector3(16.55, 0.85, 14.3), Vector3(0.04, 1.7, 0.04), Vector3(-0.06, 0, 0.1), "#6a4a30")
	_ob(Vector3(16.79, 2.05, 8.9), Vector3(0.24, 0.03, 0.03), Vector3.ZERO, IRON)   # (its bracket into the wall)
	_ob(Vector3(16.68, 2.0, 8.9), Vector3(0.015, 0.09, 0.015), Vector3.ZERO, IRON)   # the lamp's hook
	_ob(Vector3(16.68, 1.86, 8.9), Vector3(0.14, 0.2, 0.14), Vector3.ZERO, "#3a3a36")
	_ob(Vector3(16.68, 1.86, 8.9), Vector3(0.1, 0.14, 0.15), Vector3.ZERO, "#8a8a70")


# --- the wake room --------------------------------------------------------------------------------------------

## Where the village laid out its dead before they went next door to the graves: three biers, shrouded, candle
## stands at their heads, a coffin waiting, salt across the doorway out to the graveyard.
func _wake_room() -> void:
	for k in 3:
		_bier(25.1, 2.5 + k * 2.2, k)
	# the coffin on trestles along the west wall, its lid leant up beside it
	for z: float in [0.9, 2.3]:
		_box(17.35, z - 0.05, 18.35, z + 0.05, 0.55, WOOD)
	_ob(Vector3(17.85, 0.72, 1.6), Vector3(0.62, 0.34, 1.95), Vector3.ZERO, "#4a3626")
	_ob(Vector3(17.85, 0.9, 1.6), Vector3(0.5, 0.02, 1.8), Vector3.ZERO, "#2a1e14")
	_ob(Vector3(19.0, 1.0, 0.3), Vector3(0.62, 1.95, 0.05), Vector3(-0.12, 0, 0), "#4e3a28")
	_collide(17.3, 0.5, 18.45, 2.7, 0.9)
	_collide(18.6, 0.15, 19.4, 0.5, 1.9)
	# a basin on a stand, cloths folded on a stool, a cross on the north wall
	_round(26.9, 0.6, 0.06, 0.8, WOOD_DARK)
	_round(26.9, 0.6, 0.22, 0.08, "#8a8478", 0.8)
	_stool(26.6, 8.3)
	for k in 3:
		_ob(Vector3(26.6, 0.49 + k * 0.035, 8.3), Vector3(0.34, 0.03, 0.28), Vector3(0, 0.1 * k, 0), CLOTH)
	_ob(Vector3(25.0, 1.9, 0.18), Vector3(0.06, 0.7, 0.04), Vector3.ZERO, WOOD_DARK)
	_ob(Vector3(25.0, 2.05, 0.18), Vector3(0.36, 0.06, 0.04), Vector3.ZERO, WOOD_DARK)
	# lime sacks for the graves
	for k in 3:
		_ob(Vector3(19.0 + k * 0.5, 0.2, 8.5 - (k % 2) * 0.12), Vector3(0.45, 0.4, 0.38), Vector3(0, 0.2 * k, 0.05), "#c8c2b0")
	_collide(18.7, 8.2, 20.4, 8.85, 0.45)
	# a line of salt laid across the threshold of the door to the graves
	_box(20.3, 0.24, 23.2, 0.36, 0.012, "#dcd8cc", 0.03)
	for k in 8:
		_round(20.4 + k * 0.38, 0.3 + rng.randf_range(-0.05, 0.05), 0.04, 0.012, "#e8e4d8", 0.03)


func _bier(cx: float, cz: float, k: int) -> void:
	var l := 2.6
	_box(cx - l / 2.0, cz - 0.4, cx + l / 2.0, cz + 0.4, 0.06, WOOD, 0.62)
	for s: float in [-1.0, 1.0]:
		for t: float in [-1.0, 1.0]:
			_box(cx + s * (l / 2.0 - 0.15) - 0.04, cz + t * 0.32 - 0.04, cx + s * (l / 2.0 - 0.15) + 0.04, cz + t * 0.32 + 0.04, 0.62, WOOD_DARK)
	_collide(cx - l / 2.0, cz - 0.4, cx + l / 2.0, cz + 0.4, 0.95)
	# the body in its shroud, its head to the east
	var shroud: String = [CLOTH, "#c2b89e", "#d6cdb8"][k]
	_ob(Vector3(cx - 0.15, 0.8, cz), Vector3(1.6, 0.24, 0.46), Vector3.ZERO, shroud)
	_ob(Vector3(cx + 0.82, 0.8, cz), Vector3(0.26, 0.22, 0.24), Vector3.ZERO, shroud)
	_ob(Vector3(cx - 0.95, 0.83, cz), Vector3(0.12, 0.2, 0.36), Vector3.ZERO, shroud)
	_ob(Vector3(cx + 0.55, 0.81, cz), Vector3(0.06, 0.25, 0.5), Vector3.ZERO, "#8a8270")   # the tie at the neck
	_ob(Vector3(cx - 0.85, 0.81, cz), Vector3(0.06, 0.25, 0.5), Vector3.ZERO, "#8a8270")
	if k == 1:   # it seeped
		_ob(Vector3(cx + 0.1, 0.925, cz + 0.05), Vector3(0.5, 0.004, 0.25), Vector3(0, 0.3, 0), "#6a5a3a")
	# a candle stand at the head
	var hx := cx + l / 2.0 + 0.35
	_round(hx, cz, 0.18, 0.04, IRON)
	_round(hx, cz, 0.03, 1.1, IRON)
	_round(hx, cz, 0.08, 0.03, IRON, 1.1)
	_round(hx, cz, 0.04, 0.12 + 0.06 * k, WAX[k], 1.13)
	_round(hx, cz, 0.07, 0.01, WAX[(k + 1) % 3], 1.13)


# --- the kitchen ----------------------------------------------------------------------------------------------

func _kitchen() -> void:
	# the range on the west wall: an open fire under a hood, the bread oven beside it
	_box(17.15, 13.6, 18.55, 16.6, 0.5, HEARTH_STONE, 0.0, "block")
	_box(18.5, 13.9, 18.56, 16.3, 0.45, "#1a1612", 0.5)
	_box(17.15, 13.5, 18.9, 16.7, 0.9, "#8a7c62", 1.95)
	_box(17.15, 13.6, 18.55, 16.6, 1.0, HEARTH_STONE, 0.95, "block")
	_box(17.15, 16.7, 18.6, 18.8, 1.3, "#7a6650", 0.0, "block")
	_round(17.9, 17.75, 0.7, 0.35, "#7a6650", 1.3)
	_box(18.58, 17.3, 18.62, 18.2, 0.5, IRON, 0.55)
	_ob(Vector3(18.64, 0.8, 17.75), Vector3(0.04, 0.05, 0.14), Vector3.ZERO, IRON)
	_collide(17.15, 13.5, 18.9, 18.8, 2.85, "stone")
	_ob(Vector3(18.3, 1.3, 15.1), Vector3(0.03, 1.0, 0.03), Vector3.ZERO, IRON)   # the pot on its chain over the fire
	_round(18.2, 15.1, 0.2, 0.24, "#1e1e20", 0.55)
	_ob(Vector3(18.3, 0.75, 14.4), Vector3(0.03, 0.03, 0.9), Vector3.ZERO, IRON)  # the spit, a bird on it
	_ob(Vector3(18.3, 0.75, 14.35), Vector3(0.18, 0.14, 0.24), Vector3(0, 0, 0.3), "#8a4a2a")
	for sz: float in [13.97, 14.83]:   # the firedogs the spit turns on
		_ob(Vector3(18.3, 0.39, sz), Vector3(0.04, 0.78, 0.04), Vector3.ZERO, IRON)
	_logs(17.2, 18.9, 5, 4, 0.8)
	_collide(17.15, 18.85, 18.05, 19.85, 0.75)
	# the work table
	var cx := 22.6
	var cz := 14.9
	_box(cx - 1.3, cz - 0.5, cx + 1.3, cz + 0.5, 0.1, "#8a6e4a", 0.78)
	for s: float in [-1.0, 1.0]:
		for t: float in [-1.0, 1.0]:
			_box(cx + s * 1.18 - 0.06, cz + t * 0.4 - 0.06, cx + s * 1.18 + 0.06, cz + t * 0.4 + 0.06, 0.78, WOOD)
	_box(cx - 1.2, cz - 0.42, cx + 1.2, cz + 0.42, 0.04, WOOD_DARK, 0.2)
	_collide(cx - 1.3, cz - 0.5, cx + 1.3, cz + 0.5, 0.88)
	var y := 0.88
	_ob(Vector3(cx - 0.7, y + 0.06, cz - 0.1), Vector3(0.7, 0.12, 0.4), Vector3(0, 0.1, 0), "#7a5c3a")   # the dough trough
	_ob(Vector3(cx - 0.7, y + 0.11, cz - 0.1), Vector3(0.6, 0.02, 0.3), Vector3(0, 0.1, 0), "#d8ccb0")
	_ob(Vector3(cx - 0.4, y + 0.005, cz + 0.3), Vector3(0.5, 0.004, 0.3), Vector3(0, 0.6, 0), "#d8d2c0")   # flour
	_ob(Vector3(cx - 0.3, y + 0.03, cz + 0.3), Vector3(0.4, 0.05, 0.05), Vector3(0, 0.4, 0), "#a8885a")    # a rolling pin
	_ob(Vector3(cx + 0.4, y + 0.04, cz - 0.15), Vector3(0.36, 0.08, 0.24), Vector3(0, -0.2, 0), "#7a5c3a")   # a board, a cleaver in it
	_ob(Vector3(cx + 0.42, y + 0.15, cz - 0.15), Vector3(0.2, 0.12, 0.02), Vector3(0, -0.2, 0.2), "#8a8c92")
	_ob(Vector3(cx + 0.58, y + 0.2, cz - 0.17), Vector3(0.12, 0.03, 0.03), Vector3(0, -0.2, 0.2), WOOD_DARK)
	_ob(Vector3(cx + 0.9, y + 0.07, cz + 0.2), Vector3(0.3, 0.14, 0.2), Vector3(0, 0.5, 0), "#e8d8c0")     # a plucked bird
	_round(cx + 0.1, cz + 0.25, 0.12, 0.14, "#4a6a32", y)   # a cabbage
	for k in 5:   # turnips, onions
		_round(cx + 0.3 + rng.randf_range(-0.2, 0.3), cz + 0.3 + rng.randf_range(-0.1, 0.1), 0.045, 0.07, ["#d8c8b0", "#a8784a", "#c8b088"][k % 3], y)
	_bowl(cx + 1.0, cz - 0.25, y)
	_round(cx - 1.05, cz + 0.28, 0.08, 0.09, "#8a8478", y)   # the mortar and its pestle
	_ob(Vector3(cx - 1.02, y + 0.12, cz + 0.3), Vector3(0.03, 0.16, 0.03), Vector3(0.4, 0, 0.2), "#a8a090")
	# a low dresser along the south wall, its plates on edge
	_box(19.4, 19.3, 23.8, 19.85, 0.92, "#4e3826")
	_box(19.35, 19.25, 23.85, 19.85, 0.04, OAK, 0.92)
	_collide(19.35, 19.25, 23.85, 19.85, 0.96)
	for k in 8:
		_ob(Vector3(19.7 + k * 0.52, 1.08, 19.65), Vector3(0.24, 0.24, 0.015), Vector3(0.15, 0, 0), [PEWTER, CLAY][k % 2])
	# the east side: flour in barrels, sacks, a churn, the water butt, buckets
	# (down the wall from the stair's foot: the floor before it is clear to walk onto it straight)
	_barrel(27.3, 13.9, 0.4, 0.9, "#6a5440")
	_barrel(27.3, 14.8, 0.4, 0.9, "#5e4a38")
	_round(27.3, 13.9, 0.36, 0.006, "#e0d8c8", 0.92)
	_collide(26.85, 13.45, 27.85, 15.25, 0.95)
	for k in 4:
		_ob(Vector3(27.2 - (k % 2) * 0.4, 0.22 + int(k / 2.0) * 0.36, 18.9 + (k % 2) * 0.3), Vector3(0.55, 0.42, 0.45),
			Vector3(0, 0.3 * k, 0.05), "#a89a72")
	_collide(26.5, 18.4, 27.85, 19.85, 0.8)
	_round(26.0, 19.4, 0.2, 0.75, "#6a5440")   # the churn and its dasher
	_ob(Vector3(26.0, 0.95, 19.4), Vector3(0.03, 0.5, 0.03), Vector3(0.1, 0, 0), "#8a6a42")
	_collide(25.75, 19.15, 26.25, 19.65, 0.8)
	_barrel(27.3, 16.0, 0.45, 1.0, "#4e3a28")
	_round(27.3, 16.0, 0.41, 0.006, "#28363a", 0.94)
	_collide(26.8, 15.5, 27.85, 16.5, 1.0)
	_round(26.6, 16.9, 0.14, 0.28, "#6a5a48")
	_ob(Vector3(25.2, 0.12, 17.4), Vector3(0.3, 0.22, 0.3), Vector3(PI / 2.0, 0.4, 0), "#6a5a48")   # a bucket on its side
	# herbs hung to dry along the wall over the dresser
	for k in 6:
		_ob(Vector3(19.8 + k * 0.7, 2.25, 19.78), Vector3(0.12, 0.34, 0.08), Vector3(0, 0, rng.randf_range(-0.1, 0.1)),
			["#5a6a3a", "#6a6a42", "#4a5a32"][k % 3])


## The back stair, up the kitchen's north wall from the east (its foot clear of the east wall: a step's turn of
## floor there), to the upper floor (Upstairs): the innkeeper's barricade across its top, a table on its end and
## chairs jammed in under the planks, and it didn't hold.
func _stair() -> void:
	var foot := 26.6
	var run := 0.43
	var rise := 0.205
	var n := 14
	for k in n:
		var x1 := foot - k * run
		_box(x1 - run, 9.15, x1, 10.3, (k + 1) * rise, "#5a4030" if k % 2 == 0 else "#543c2c")
		_box(x1 - run - 0.02, 9.15, x1 - run + 0.04, 10.32, 0.03, "#3e2a1c", (k + 1) * rise - 0.022)
	var top := foot - n * run
	var b := Basis(Vector3.FORWARD, -atan2(rise, run))
	var mid := Vector3((top + foot) / 2.0, n * rise / 2.0 + 0.85, 10.32)
	_ob(mid, Vector3(n * run * 1.08, 0.06, 0.06), b.get_euler(), WOOD_DARK)   # the handrail
	for k in range(1, n, 3):
		var x := foot - k * run - run / 2.0
		_ob(Vector3(x, (k + 1) * rise + 0.42, 10.3), Vector3(0.05, 0.85, 0.05), Vector3.ZERO, WOOD_DARK)
	_box(top + 0.3, 10.3, top + 1.3, 10.33, 1.4, "#3a2a1c", 0.1)   # a cupboard door under its high end
	_ob(Vector3(top + 1.1, 0.8, 10.36), Vector3(0.04, 0.08, 0.04), Vector3.ZERO, IRON)
	_collide(top, 9.15, foot, 10.35, 1.2)
	# (the innkeeper's barricade was at its head; it's broken through and thrown across the landing upstairs now:
	# _stairhead. Up here it hung in the air over the dropped walls.)


## The sign over the front door: a lantern half under painted water, on an iron bracket out from the wall.
func _sign() -> void:
	var door := Vector2(o.x + 9.2, o.y + 20.0)
	var wh := 2.9
	var ln := { "occ": g, "line": [2.0, door.y] }
	var base := Vector3(door.x, 0, door.y)
	var out := Vector3(0, 0, 1)
	var yaw := -PI / 2.0
	var put := func(u: float, y: float, size: Vector3, roll: float, col: String, fat := 0.0) -> void:
		mb.obox(g, base + out * u + Vector3(0, y, 0), Vector3(size.x, size.y, size.z + fat), Vector3(0, yaw, roll), col, ln)
	var iron := "#2a2b2f"
	var bw := 1.15
	var bh := 0.8
	var bu := 0.3 + bw / 2.0
	var by := wh - 0.25 - bh / 2.0
	put.call((bu + bw / 2.0 + 0.2) / 2.0, wh - 0.1, Vector3(bu + bw / 2.0 + 0.2, 0.06, 0.06), 0.0, iron)
	put.call(0.12, wh - 0.35, Vector3(0.06, 0.5, 0.06), 0.0, iron)
	put.call(0.34, wh - 0.3, Vector3(0.5, 0.04, 0.04), 0.78, iron)
	for u: float in [bu - bw / 2.0 + 0.1, bu + bw / 2.0 - 0.1]:
		put.call(u, wh - 0.17, Vector3(0.025, 0.12, 0.025), 0.0, iron)
	put.call(bu, by, Vector3(bw, bh, 0.05), 0.0, "#24302e")
	for e: float in [1.0, -1.0]:
		put.call(bu, by + e * bh / 2.0, Vector3(bw + 0.04, 0.04, 0.0), 0.0, "#5a4430", 0.07)
		put.call(bu + e * bw / 2.0, by, Vector3(0.04, bh + 0.04, 0.0), 0.0, "#5a4430", 0.07)
	var mark := func(du: float, dy: float, w: float, h: float, roll: float, col: String) -> void:
		put.call(bu + du, by + dy, Vector3(w, h, 0.0), roll, col, 0.07)
	# the lantern: its ring, cap, the cage and the light in it
	mark.call(0.0, 0.3, 0.07, 0.07, 0.785, "#b8943a")
	mark.call(0.0, 0.22, 0.26, 0.06, 0.0, "#b8943a")
	mark.call(0.0, 0.03, 0.2, 0.3, 0.0, "#e8c870")
	for s: float in [-1.0, 1.0]:
		mark.call(s * 0.12, 0.03, 0.035, 0.36, 0.0, "#b8943a")
	mark.call(0.0, -0.16, 0.28, 0.05, 0.0, "#b8943a")
	# the water over its foot, in two waves, and its light under the water
	for k in 4:
		mark.call(-0.42 + k * 0.28, -0.12, 0.3, 0.035, 0.35 if k % 2 == 0 else -0.35, "#6a9a98")
	mark.call(0.0, -0.26, 1.0, 0.16, 0.0, "#2e5a5a")
	mark.call(0.0, -0.24, 0.18, 0.08, 0.0, "#6fbfb0")


# --- outside --------------------------------------------------------------------------------------------------

## The yard in front: a step at the door, barrels by it, a bench under the windows, a trough and a rail for
## horses, two tables out in the open, the brewer's dray with its last load, a woodpile and a midden.
func _yard() -> void:
	_box(4.8, 20.15, 8.2, 20.85, 0.1, "#6e6a62")
	_barrel(4.2, 20.65, 0.38, 0.9)
	_barrel(3.4, 20.75, 0.34, 0.8, "#4e3a28")
	_collide(2.95, 20.2, 4.65, 21.15, 0.95)
	_bench(12.0, 20.55, 2.4)
	# trough and hitching rail
	_box(14.0, 22.1, 16.2, 22.8, 0.55, "#5a5650")
	_box(14.1, 22.2, 16.1, 22.7, 0.005, "#24302e", 0.5)
	_collide(14.0, 22.1, 16.2, 22.8, 0.6)
	for x: float in [17.0, 20.0]:
		_round(x, 22.45, 0.08, 1.0, WOOD_DARK)
	_ob(Vector3(18.5, 0.95, 22.45), Vector3(3.2, 0.08, 0.08), Vector3.ZERO, WOOD)
	_collide(16.9, 22.35, 20.1, 22.55, 1.0)
	# tables out front
	_table(10.0, 26.5, 2.4)
	_tankard(9.4, 26.4, 0.76)
	_tankard(10.6, 26.6, 0.76, "#6a4a30")
	_table(16.5, 28.2, 2.4, 1)
	_stool(17.0, 29.0)
	_bottle(16.2, 28.1, 0.76, 0.28, BOTTLES[1])
	# the dray: a flat cart, one wheel off, casks roped on
	var c := Vector3(23.6, 0.0, 25.8)
	var b := Basis(Vector3.UP, 0.35) * Basis(Vector3.FORWARD, 0.1)
	_pose([[Vector3(0, 0.62, 0), Vector3(2.8, 0.1, 1.4)], [Vector3(-1.9, 0.62, 0.35), Vector3(1.4, 0.07, 0.07)],
		[Vector3(-1.9, 0.62, -0.35), Vector3(1.4, 0.07, 0.07)], [Vector3(0.3, 0.42, 0), Vector3(0.1, 0.1, 1.7)]], c, b,
		[OAK, WOOD_DARK, WOOD_DARK, IRON], false)
	_wheel(c + b * Vector3(0.3, 0.45, 0.82), 0.35 + PI / 2.0, 0.45)
	_ob(c + Vector3(0.6, 0.04, -1.25), Vector3(0.9, 0.9, 0.08), Vector3(PI / 2.0, 0.4, 0), "#4a3626")   # the other, fallen flat
	for k in 3:
		_cask(c + b * Vector3(-0.85 + k * 0.85, 1.0, 0.0), 0.35, 0.95, 0.36, "#5a4430")
	_collide_along(Vector2(c.x - 0.3, c.z - 0.1), 0.35, 3.4, 1.4, 1.3)
	# empty barrels stacked in the corner, the woodpile under the east windows
	for k in 4:
		_barrel(26.0 + (k % 2) * 0.85, 21.0 + int(k / 2.0) * 0.85, 0.38, 0.85, ["#5a4430", "#4e3a28"][k % 2])
	_barrel(26.45, 21.4, 0.34, 0.7, "#5e4632", 0.86)
	_collide(25.55, 20.55, 27.3, 22.3, 1.6)
	_logs(22.0, 20.2, 5, 5, 3.0)
	_collide(22.0, 20.15, 25.0, 21.05, 0.8)
	# the midden by the trees
	_round(26.2, 30.6, 1.0, 0.35, "#3a3226")
	_round(26.0, 30.5, 0.6, 0.55, "#4a3e2c")


## A cart wheel stood on its rim: hub, spokes, felloe in eight straight pieces.
func _wheel(c: Vector3, yaw: float, r: float) -> void:
	for k in 8:
		var a := TAU * k / 8.0
		_ob(c + Basis(Vector3.UP, yaw) * Vector3(cos(a) * r, sin(a) * r, 0), Vector3(r * 0.8, 0.07, 0.06), Vector3(0, yaw, a + PI / 2.0), WOOD_DARK)
	for k in 4:
		_ob(c, Vector3(r * 1.9, 0.04, 0.04), Vector3(0, yaw, PI / 4.0 * k), WOOD)
	_ob(c, Vector3(0.12, 0.12, 0.18), Vector3(0, yaw, 0), IRON)


## Round the back, on the graveyard side, out of sight of the square: the woodpile against the west wall, a
## chopping block, a cart wheel leant by it, and past them the cellar's doors (Cellar draws and opens them; this
## is their stone kerb).
func _round_back() -> void:
	var hatch: Array = mb.layout.data.get("cellar", {}).get("hatch", [])
	if not hatch.is_empty():
		var x0 := float(hatch[0]) - o.x
		var z0 := float(hatch[1]) - o.y
		var x1 := float(hatch[2]) - o.x
		var z1 := float(hatch[3]) - o.y
		_box(x0 - 0.12, z0 - 0.12, x1, z0, 0.3, "#6e6a62")
		_box(x0 - 0.12, z1, x1, z1 + 0.12, 0.3, "#6e6a62")
		_box(x0 - 0.12, z0, x0, z1, 0.22, "#6e6a62")
	_logs(-1.0, 4.0, 20, 7, 0.85)
	_collide(-1.05, 3.95, -0.15, 7.6, 1.1)
	_round(-2.2, 6.7, 0.3, 0.45, "#5a4630")   # the block, the axe in it
	_ob(Vector3(-2.2, 0.62, 6.7), Vector3(0.05, 0.4, 0.04), Vector3(0, 0.3, 0.5), "#8a6a42")
	_ob(Vector3(-2.12, 0.48, 6.66), Vector3(0.18, 0.1, 0.02), Vector3(0, 0.3, 0.5), "#8a8c92")
	_collide(-2.5, 6.4, -1.9, 7.0, 0.5)
	_ob(Vector3(-0.32, 0.5, 3.75), Vector3(0.9, 0.9, 0.08), Vector3(0, PI / 2.0, 0.15), WOOD_DARK)   # a wheel leant on the wall
	_barrel(-0.5, 0.45, 0.28, 0.55, "#4e3a28")
	_collide(-0.8, 0.15, -0.15, 0.75, 0.6)


# --- the cellar -----------------------------------------------------------------------------------------------

## The stair down from the doors: up along the north wall to the west, the day's grey at its head.
func _cellar_stair() -> void:
	var foot := 5.2
	var run := 0.35
	var rise := 0.21
	var n := 14
	for k in n:
		var x1 := foot - k * run
		_box(x1 - run, 0.15, x1, 2.0, (k + 1) * rise, "#5e564c" if k % 2 == 0 else "#56504a")
	_box(0.15, 2.0, foot, 2.12, 0.7, "#4c3c2e", n * rise - 0.4)
	_collide(0.15, 0.15, foot + 0.02, 2.1, 1.2, "stone")
	_light(1.0, 3.4, 1.1, "c8d8e0", 3.5, 6.0)
	# a rope for a handrail along the wall, a lantern on a nail at the foot, cold
	_ob(Vector3((foot + 0.3) / 2.0, n * rise / 2.0 + 0.9, 0.2), Vector3(foot - 0.3, 0.03, 0.03),
		Vector3(0, 0, atan2(rise, run)), "#8a7a5a")
	_ob(Vector3(foot + 0.2, 1.7, 0.2), Vector3(0.14, 0.2, 0.14), Vector3.ZERO, "#3a3a36")


## Along the west wall the big casks on their stillage, taps out; a pyramid of kegs, sacks of malt, one cask
## stove in and its beer long soaked away.
func _cellar_casks() -> void:
	_box(0.3, 3.1, 2.0, 3.25, 0.3, WOOD_DARK)
	_box(0.3, 3.1, 0.45, 11.6, 0.3, WOOD_DARK)
	_box(1.85, 3.1, 2.0, 11.6, 0.3, WOOD_DARK)
	for k in 5:
		_cask(Vector3(1.15, 0.95, 3.85 + k * 1.6), PI / 2.0, 1.3, 0.66, ["#5a4430", "#4e3a28", "#5e4632", "#523e2c", "#584230"][k], true)
	_collide(0.15, 3.0, 2.1, 11.75, 1.6)
	for j in 3:   # kegs in a pyramid
		for k in 3 - j:
			_cask(Vector3(6.4 + k * 0.62 + j * 0.31, 0.28 + j * 0.5, 6.9), 0.0, 0.6, 0.28, ["#5a4430", "#4e3a28"][(j + k) % 2])
	_collide(5.95, 6.5, 8.35, 7.3, 1.3)
	for k in 7:
		_ob(Vector3(8.8 + rng.randf_range(-0.5, 0.6), 0.22 + (0.3 if k > 4 else 0.0), 10.6 + rng.randf_range(-0.5, 0.6)),
			Vector3(0.6, 0.42, 0.45), Vector3(0, rng.randf() * TAU, rng.randf_range(-0.1, 0.1)), ["#a89a72", "#9a8c66"][k % 2])
	_collide(8.0, 9.8, 9.7, 11.5, 0.7)
	# the stove-in cask: its staves sprung, the stain round it
	_ob(Vector3(4.2, 0.03, 9.8), Vector3(1.6, 0.004, 1.1), Vector3(0, 0.3, 0), "#2a2218")
	for k in 9:
		var a := TAU * k / 9.0
		_ob(Vector3(4.2 + cos(a) * rng.randf_range(0.2, 0.7), 0.05, 9.8 + sin(a) * rng.randf_range(0.2, 0.6)), Vector3(0.9, 0.03, 0.12),
			Vector3(0, a + rng.randf_range(-0.4, 0.4), 0.05), "#5a4430")
	_ob(Vector3(4.3, 0.2, 9.7), Vector3(0.7, 0.04, 0.7), Vector3(0.4, 0.2, 0), IRON)


## Shelves on the north wall east of the stair: crocks, jars, cheeses, a side of bacon and hams on hooks.
func _cellar_stores() -> void:
	var x0 := 5.4   # (to the stair's east; past it, the bricked-up doorway in the north wall)
	var x1 := 7.3
	for x: float in [x0, (x0 + x1) / 2.0, x1]:
		_box(x - 0.04, 0.15, x + 0.04, 0.62, 2.3, WOOD_DARK)
	for y: float in [0.6, 1.2, 1.8]:
		_box(x0, 0.15, x1, 0.6, 0.04, OAK, y - 0.04)
		var x := x0 + 0.2
		while x < x1 - 0.15:
			var roll := rng.randf()
			if roll < 0.35:
				_round(x, 0.38, 0.1, 0.22, ["#6a5a48", "#8a7a5a", "#5a4a3a"][rng.randi() % 3], y)
				_round(x, 0.38, 0.105, 0.02, "#3a2e22", y + 0.22)
				x += 0.26
			elif roll < 0.55:
				_round(x + 0.05, 0.38, 0.15, 0.1, "#c8a040", y)
				_round(x + 0.05, 0.38, 0.13, 0.08, "#b89038", y + 0.1)
				x += 0.36
			elif roll < 0.8:
				_bottle(x, 0.36, y, 0.26, BOTTLES[rng.randi() % BOTTLES.size()])
				x += 0.13
			else:
				_jug(x, 0.36, y)
				x += 0.22
	_collide(x0 - 0.05, 0.15, x1 + 0.05, 0.65, 2.3)
	_box(x0, 0.95, x1, 1.05, 0.08, WOOD_DARK, 2.55)
	for k in 2:   # hams on hooks from the beam
		var hx := x0 + 0.5 + k * 0.9
		_ob(Vector3(hx, 2.42, 1.0), Vector3(0.02, 0.22, 0.02), Vector3.ZERO, IRON)
		_ob(Vector3(hx, 2.05, 1.0), Vector3(0.24, 0.5, 0.2), Vector3(0, 0.3 * k, 0.08), ["#7a3a2a", "#8a4a30"][k % 2])


## Through the arch: the brewhouse. The copper on its brick hearth, two tall vats, the mash paddles, the malt.
## A lead pipe comes in through the north wall from the lake to fill the copper, and from the copper to the
## vats. With the mill's power running, every joint in it weeps a little of the lake's cold light and it drips into a
## pool on the floor (Cellar lights them); till then it's dead lead.
## The brewer sits against the far vat with his last tankard.
func _brewhouse() -> void:
	var cp := Vector2(13.4, 2.0)
	_round(cp.x, cp.y, 1.05, 0.55, "#6a4a3a")
	_box(cp.x - 0.3, cp.y + 0.95, cp.x + 0.3, cp.y + 1.08, 0.35, "#141210", 0.06)   # its firebox
	_round(cp.x, cp.y, 0.92, 0.75, "#8a5530", 0.55)
	_round(cp.x, cp.y, 0.97, 0.06, "#6a4022", 1.28)
	_round(cp.x, cp.y, 0.84, 0.006, "#20261e", 1.3)
	mb.circle(o.x + cp.x, o.y + cp.y, 1.05, 1.35, "stone")
	for v: Array in [[16.6, 1.5, 0.95, 2.3], [16.6, 4.3, 0.85, 2.0]]:
		_barrel(float(v[0]), float(v[1]), float(v[2]), float(v[3]), "#5a4030")
		_round(float(v[0]), float(v[1]), float(v[2]) + 0.012, 0.05, IRON, float(v[3]) * 0.5)
		mb.circle(o.x + float(v[0]), o.y + float(v[1]), float(v[2]), float(v[3]), "prop", { "surface": "wood" })
	_ob(Vector3(15.5, 1.15, 2.6), Vector3(0.06, 2.4, 0.4), Vector3(0, 0, -0.32), WOOD)   # a ladder up the vat
	for k in 5:
		_ob(Vector3(15.5 + 0.38 * (k - 2) * 0.32, 0.3 + k * 0.45, 2.6), Vector3(0.06, 0.04, 0.42), Vector3.ZERO, WOOD)
	for k in 2:   # mash paddles leant on the copper
		_ob(Vector3(12.25 + k * 0.15, 0.9, 1.0), Vector3(0.05, 1.7, 0.05), Vector3(0.15, 0, 0.3 - 0.15 * k), "#8a6a42")
		_ob(Vector3(12.0 + k * 0.15, 0.15, 0.95), Vector3(0.2, 0.3, 0.03), Vector3(0.15, 0, 0.3 - 0.15 * k), "#8a6a42")
	for k in 5:   # malt sacks along the south wall
		_ob(Vector3(12.3 + k * 0.7, 0.24, 11.5), Vector3(0.6, 0.46, 0.5), Vector3(0, 0.15 * k, 0.04), "#a89a72")
	_collide(11.9, 11.15, 15.7, 11.85, 0.6)
	# the pipe: out of the north wall over the copper and down into it; another from its side into the vat
	const LEAD := "#55595e"
	var px := 13.8
	_ob(Vector3(px, 2.45, 0.7), Vector3(0.13, 0.13, 1.1), Vector3.ZERO, LEAD)
	_ob(Vector3(px, 1.85, 1.25), Vector3(0.13, 1.2, 0.13), Vector3.ZERO, LEAD)
	_ob(Vector3(15.0, 1.1, 1.85), Vector3(1.4, 0.11, 0.11), Vector3.ZERO, LEAD)
	_ob(Vector3(px, 2.45, 0.18), Vector3(0.3, 0.3, 0.05), Vector3.ZERO, "#3a3d40")   # its flange in the wall
	for j: Vector3 in [Vector3(px, 2.45, 0.24), Vector3(px, 2.45, 1.25), Vector3(14.32, 1.1, 1.85), Vector3(15.7, 1.1, 1.85)]:
		_glow(j.x - 0.1, j.z - 0.1, j.x + 0.1, j.z + 0.1, 0.06, j.y - 0.03)
	for k in 4:   # it drips from the joint under the pipe, into a pool
		_glow(14.88 + k * 0.01, 1.83, 14.92 + k * 0.01, 1.87, 0.05, 0.95 - k * 0.24, "#4fb8aa")
	_glow(14.45, 1.55, 15.4, 2.35, 0.004, 0.035, "#2a6a62")
	_glow(14.65, 1.7, 15.2, 2.15, 0.004, 0.04, "#3f9a8e")
	_light(14.4, 1.9, 1.5, "8ffff0", 3.0, 7.0, Cellar.PIPE)
	_light(14.9, 0.4, 2.0, "6fe8d8", 1.2, 3.5, Cellar.PIPE)
	# the brewer, sat against the nearer vat, his apron on, his last tankard by him
	var p := Vector3(15.65, 0, 4.3)
	_ob(p + Vector3(0.1, 0.32, 0), Vector3(0.4, 0.6, 0.55), Vector3(0, 0, 0.25), "#4a3a2a")
	_ob(p + Vector3(-0.05, 0.35, 0), Vector3(0.05, 0.55, 0.45), Vector3(0, 0, 0.25), "#6a5a40")
	_ob(p + Vector3(-0.0, 0.72, 0.02), Vector3(0.2, 0.22, 0.22), Vector3(0.2, 0.4, 0.45), BONE)
	for s: float in [-1.0, 1.0]:
		_ob(p + Vector3(-0.42, 0.1, s * 0.13), Vector3(0.45, 0.08, 0.08), Vector3(0, s * 0.15, 0), BONE)
		_ob(p + Vector3(-0.68, 0.05, s * 0.15), Vector3(0.2, 0.08, 0.12), Vector3(0, s * 0.2, 0), "#2a2018")
	_ob(p + Vector3(-0.15, 0.3, 0.32), Vector3(0.3, 0.05, 0.05), Vector3(0, 0.4, 0.3), BONE)
	_tankard(p.x - 0.45, p.z + 0.5, 0.0)
	_collide(p.x - 0.8, p.z - 0.35, p.x + 0.3, p.z + 0.55, 0.6)
