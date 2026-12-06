class_name CampDress
extends ChapelDress
## The Poacher's Camp, where the hunter starts (user, 2026-12-05: "update the starting area to look nice").
##
## A poacher's camp in a clearing: the fire with a pot hung over it on a tripod and logs drawn up round it to sit
## on, the ground trodden bare about it; his lean-to, roofed with a hide and boughs, open to the south, his bedroll
## and pack under it and a gin trap hung on its post; a ridge tent beyond; a frame with a hide laced into it to
## cure and a pole hung with the night's take, rabbits and a brace of pheasants; the woodpile, the chopping stump
## with the axe in it; stumps where he cleared the trees, ferns at the wood's edge. The old watch post's timbers
## standing over its walls, its ladder fallen. To the north his barricade against the village: crates, barrels,
## logs, hay, carts' worth of whatever came to hand, stakes driven in it pointing north; to the west the hedge.
##
## World coordinates (o = 0). Pieces from MapBuilder (the fire's ring, the fletcher's bench, the ruin's walls) stay.

const CANVAS := "#8a7e62"
const HIDE := ["#7a5a3a", "#8a6a48", "#6a4a30"]
const BOUGH := ["#2e3e24", "#36482a", "#28361f"]
const BARE := ["#3f3a2b", "#3a3527", "#433e2e"]
const STRAW := "#a8945a"


static func dress(mb_: MapBuilder) -> void:
	var d := CampDress.new()
	d.mb = mb_
	d.g = "S"
	d.o = Vector2.ZERO
	d.rng.seed = 67
	for e: Dictionary in mb_.layout.data.get("dressing", []):
		if String(e.get("area", "")) != "S":
			continue
		match String(e.kind):
			"campfire":
				d._fire(Vector2(float(e.at[0]), float(e.at[1])))
			"leanto":
				d._lean_to(MapBuilder._floats(e.rect))
			"ruin":
				d._watch_post(MapBuilder._floats(e.rect))
	d._tent(Vector2(13.2, 52.0))
	d._hide_frame(Vector2(-3.4, 43.2))
	d._game_pole(Vector2(7.8, 50.8))
	d._woodpile(Vector2(15.2, 45.6))
	d._clearing()
	d._high_seat(Vector2(35.5, 60.5))
	d._skinning(Vector2(23.5, 48.0))
	d._fallen_tree(Vector2(33.5, 51.0), 0.5)
	d._snares()
	d._handcart(Vector2(26.5, 58.5), 0.7)


func _model(name: String, at: Vector3, rot := Vector3.ZERO, scale := Vector3.ONE, col := "") -> void:
	mb.model(g, name, at, rot, scale, col)


## Whether a collider at `p` would stand on the path (the loop's route, 1.8 m either side).
func _on_path(p: Vector2, r := 0.0) -> bool:
	return mb.path_dist(p.x, p.y) < 1.8 + r


## The fire: a tripod over it, the pot hung from it on a chain; logs drawn up round it, south and east (the path
## runs off north and west); the ground trodden bare and ashy about it.
func _fire(c: Vector2) -> void:
	for k in 16:   # trodden earth
		var a := TAU * k / 16.0 + rng.randf_range(-0.3, 0.3)
		var d := rng.randf_range(0.9, 2.5)
		_ob(Vector3(c.x + cos(a) * d, 0.006 + 0.002 * (k % 3), c.y + sin(a) * d), Vector3(rng.randf_range(0.8, 1.4), 0.01, rng.randf_range(0.6, 1.0)),
			Vector3(0, rng.randf() * TAU, 0), BARE[k % BARE.size()])
	_ob(Vector3(c.x, 0.014, c.y), Vector3(1.5, 0.012, 1.5), Vector3(0, 0.4, 0), "#2a2622")   # ash
	var top := Vector3(c.x, 1.55, c.y)
	for k in 3:   # the tripod
		var a := TAU * k / 3.0 + 0.5
		var foot := Vector3(c.x + cos(a) * 1.0, 0, c.y + sin(a) * 1.0)
		var mid := (foot + top) / 2.0
		var dir := (top - foot).normalized()
		var x_axis := dir.cross(Vector3.UP).normalized()
		var eu := Basis(x_axis, dir, x_axis.cross(dir)).get_euler()
		_ob(mid, Vector3(0.05, foot.distance_to(top) + 0.15, 0.05), eu, WOOD_DARK)
	_ob(Vector3(c.x, 1.2, c.y), Vector3(0.015, 0.7, 0.015), Vector3.ZERO, IRON)   # the chain
	_model("cauldron", Vector3(c.x, 0.52, c.y), Vector3(0, 0.6, 0))
	# logs to sit on, south-west and south-east of it
	for seat: Array in [[2.35, 0.2], [0.75, 0.0], [-0.55, 0.15]]:   # [angle (0: +x, +z is south), turn]
		var a: float = seat[0]
		var p := c + Vector2(cos(a), sin(a)) * 2.0
		var yaw := -a + PI / 2.0 + float(seat[1])
		_model("log", Vector3(p.x, 0, p.y), Vector3(0, yaw, 0), Vector3(1.5, 1.1, 1.1))
		if not _on_path(p):
			_collide_along(p, yaw, 1.4, 0.4, 0.4)
	# by it: a kettle-black pan, a bone or two, a skin of water
	_ob(Vector3(c.x + 1.2, 0.03, c.y + 0.9), Vector3(0.3, 0.05, 0.3), Vector3(0, 0.3, 0), IRON)
	_ob(Vector3(c.x + 1.45, 0.025, c.y + 1.05), Vector3(0.28, 0.025, 0.04), Vector3(0, 0.3, 0), IRON)
	for k in 3:
		_ob(Vector3(c.x - 1.3 + k * 0.2, 0.02, c.y + 1.2 + k * 0.1), Vector3(0.2, 0.035, 0.035), Vector3(0, k * 1.1, 0), "#d8cfb8")
	_ob(Vector3(c.x - 1.0, 0.1, c.y - 0.95), Vector3(0.32, 0.2, 0.22), Vector3(0, 0.6, 0.2), "#5a4028")


## The lean-to: two posts on its west side (to the fire), a pole between them, rafters down to the ground on the
## east, a hide stretched over them and boughs laid on that; under it the bedroll, a blanket thrown back, the pack,
## a lantern; a gin trap hung on a post.
func _lean_to(r: Array) -> void:
	var xw: float = r[0] + 0.25   # the high side
	var xe: float = r[2] - 0.2
	var z0: float = r[1] + 0.3
	var z1: float = r[3] - 0.3
	var hi := 1.8
	for z: float in [z0, z1]:
		_ob(Vector3(xw, hi / 2.0, z), Vector3(0.12, hi + 0.15, 0.12), Vector3(0.03, 0, 0), WOOD_DARK)
	_ob(Vector3(xw, hi, (z0 + z1) / 2.0), Vector3(0.1, 0.1, z1 - z0 + 0.6), Vector3.ZERO, WOOD)
	var run := xe - xw
	var len_ := sqrt(run * run + hi * hi)
	var tilt := -atan2(hi, run)
	var mx := (xw + xe) / 2.0
	var z := z0
	while z <= z1 + 0.01:   # rafters
		_ob(Vector3(mx, hi / 2.0, z), Vector3(len_ + 0.3, 0.07, 0.07), Vector3(0, 0, tilt), WOOD_DARK)
		z += (z1 - z0) / 3.0
	_ob(Vector3(mx, hi / 2.0 + 0.05, (z0 + z1) / 2.0), Vector3(len_, 0.03, z1 - z0 + 0.3), Vector3(0, 0, tilt), HIDE[0])
	var lift := Vector3(sin(-tilt), cos(-tilt), 0) * 0.08   # off the hide, along its normal
	for k in 12:   # boughs laid on it, in rows down the slope
		var u := (k / 3) / 4.0 + 0.1 + rng.randf_range(-0.04, 0.04)
		var bz := z0 + (z1 - z0) * ((k % 3) + 0.5) / 3.0 + rng.randf_range(-0.2, 0.2)
		var at := Vector3(xw + run * u, hi * (1.0 - u), bz) + lift
		_ob(at, Vector3(1.4, 0.08, rng.randf_range(0.7, 1.0)), Vector3(0, rng.randf_range(-0.2, 0.2), tilt + rng.randf_range(-0.05, 0.05)), BOUGH[k % BOUGH.size()])
	# under it
	var bed := Vector3(xw + 0.9, 0, (z0 + z1) / 2.0 - 0.2)
	_ob(bed + Vector3(0, 0.05, 0), Vector3(0.8, 0.1, 1.9), Vector3.ZERO, "#5a5040")   # the bedroll laid out
	_ob(bed + Vector3(0.05, 0.13, 0.45), Vector3(0.82, 0.06, 1.0), Vector3(0.04, 0.05, 0), "#6a3a2a")   # a blanket thrown back
	_ob(bed + Vector3(0, 0.14, -0.85), Vector3(0.6, 0.18, 0.3), Vector3.ZERO, "#4a4234")   # a rolled coat for a pillow
	_ob(Vector3(xw + 1.6, 0.25, z1 - 0.3), Vector3(0.35, 0.5, 0.5), Vector3(0, 0.3, 0), "#4a3e2c")   # the pack
	_ob(Vector3(xw + 1.6, 0.53, z1 - 0.3), Vector3(0.3, 0.08, 0.42), Vector3(0, 0.3, 0), "#3a3022")
	_ob(Vector3(xw + 0.3, 0.15, z0 + 0.3), Vector3(0.14, 0.3, 0.14), Vector3.ZERO, "#3a3a36")   # a lantern, cold
	_ob(Vector3(xw + 0.3, 0.33, z0 + 0.3), Vector3(0.08, 0.06, 0.08), Vector3.ZERO, "#3a3a36")
	# a gin trap hung on the south post: its jaws, its chain
	var tp := Vector3(xw, 1.2, z1 + 0.08)
	for k in 6:
		var a := TAU * k / 6.0
		_ob(tp + Vector3(sin(a) * 0.17, cos(a) * 0.17 - 0.3, 0.04), Vector3(0.02, 0.1, 0.02), Vector3(0, 0, -a), IRON)
	_ob(tp + Vector3(0, -0.1, 0.04), Vector3(0.015, 0.25, 0.015), Vector3.ZERO, IRON)


## The tent, its open end south, its guy ropes out to pegs.
func _tent(c: Vector2) -> void:
	_model("tent", Vector3(c.x, 0, c.y))
	_collide(c.x - 1.15, c.y - 1.35, c.x + 1.15, c.y + 1.35, 1.5)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var peg := Vector3(c.x + sx * 1.9, 0.05, c.y + sz * 1.6)
			var from := Vector3(c.x, 1.5, c.y + sz * 1.35)
			var mid := (peg + from) / 2.0
			var dir := (from - peg).normalized()
			var xa := dir.cross(Vector3.UP).normalized()
			_ob(mid, Vector3(0.012, peg.distance_to(from), 0.012), Basis(xa, dir, xa.cross(dir)).get_euler(), "#b8a880")
			_ob(peg, Vector3(0.04, 0.12, 0.04), Vector3.ZERO, WOOD)
	_ob(Vector3(c.x + 0.2, 0.04, c.y + 1.8), Vector3(0.6, 0.06, 0.4), Vector3(0, 0.4, 0), "#5a4a36")   # boots left out
	_model("bucket", Vector3(c.x - 1.4, 0, c.y + 1.5))


## A frame of poles with a hide laced into it to cure, a second leant against it; scraps under it.
func _hide_frame(c: Vector2) -> void:
	var w := 1.7
	for sx: float in [-w / 2.0, w / 2.0]:
		_ob(Vector3(c.x + sx, 1.0, c.y), Vector3(0.07, 2.0, 0.07), Vector3(0.08, 0, 0), WOOD_DARK)
	for y: float in [0.3, 1.85]:
		_ob(Vector3(c.x, y, c.y + 0.04 * (y - 1.0)), Vector3(w + 0.25, 0.06, 0.06), Vector3.ZERO, WOOD_DARK)
	_ob(Vector3(c.x, 1.07, c.y + 0.02), Vector3(w - 0.3, 1.35, 0.02), Vector3(0.08, 0, 0), HIDE[1])   # the hide
	for k in 4:   # its legs stretched to the corners
		var sx := -1.0 if k % 2 == 0 else 1.0
		var sy := 1.75 if k < 2 else 0.4
		_ob(Vector3(c.x + sx * (w / 2.0 - 0.22), sy - (0.12 if k < 2 else -0.1), c.y + 0.03), Vector3(0.18, 0.12, 0.02), Vector3(0.08, 0, sx * 0.6), HIDE[1])
	for k in 10:   # the lacing
		var y := 0.45 + k * 0.14
		_ob(Vector3(c.x - w / 2.0 + 0.12, y, c.y + 0.03), Vector3(0.18, 0.01, 0.01), Vector3(0, 0, 0.3), "#c8b890")
		_ob(Vector3(c.x + w / 2.0 - 0.12, y, c.y + 0.03), Vector3(0.18, 0.01, 0.01), Vector3(0, 0, -0.3), "#c8b890")
	_ob(Vector3(c.x + 1.3, 0.6, c.y + 0.4), Vector3(0.9, 1.2, 0.04), Vector3(0.0, 0.5, -0.35), HIDE[2])   # another leant on it
	_collide(c.x - 1.0, c.y - 0.25, c.x + 1.0, c.y + 0.25, 1.9)


## A pole between two forked posts, the night's take hung from it on strings: rabbits head-down, a brace of
## pheasants by the neck.
func _game_pole(c: Vector2) -> void:
	for sx: float in [-1.0, 1.0]:
		_ob(Vector3(c.x + sx, 0.95, c.y), Vector3(0.09, 1.9, 0.09), Vector3(0, 0, sx * 0.04), WOOD_DARK)
	_ob(Vector3(c.x, 1.86, c.y), Vector3(2.3, 0.06, 0.06), Vector3.ZERO, WOOD)
	for k in 5:
		var x := c.x - 0.75 + k * 0.38
		var hang := 0.18 + 0.06 * (k % 2)
		_ob(Vector3(x, 1.86 - hang / 2.0, c.y), Vector3(0.008, hang, 0.008), Vector3.ZERO, "#b8a880")
		var y := 1.86 - hang
		if k in [1, 3]:   # a pheasant: copper body, a long barred tail, the green head down
			_ob(Vector3(x, y - 0.1, c.y), Vector3(0.05, 0.12, 0.05), Vector3.ZERO, "#2a4a3a")
			_ob(Vector3(x, y - 0.26, c.y), Vector3(0.16, 0.24, 0.14), Vector3(0, 0, 0.1), "#8a4a22")
			_ob(Vector3(x + 0.02, y - 0.55, c.y), Vector3(0.05, 0.42, 0.02), Vector3(0, 0, -0.08), "#a88a5a")
		else:   # a rabbit: its hind legs tied, the long body, ears hanging
			_ob(Vector3(x, y - 0.06, c.y), Vector3(0.06, 0.12, 0.05), Vector3.ZERO, "#7a6a54")
			_ob(Vector3(x, y - 0.3, c.y), Vector3(0.13, 0.36, 0.12), Vector3(0, 0, 0.05), "#8a7a62")
			_ob(Vector3(x, y - 0.53, c.y), Vector3(0.09, 0.1, 0.09), Vector3.ZERO, "#7a6a54")
			_ob(Vector3(x - 0.02, y - 0.66, c.y), Vector3(0.03, 0.16, 0.02), Vector3(0, 0, 0.1), "#6a5a44")
			_ob(Vector3(x + 0.03, y - 0.66, c.y), Vector3(0.03, 0.16, 0.02), Vector3(0, 0, -0.1), "#6a5a44")
	_collide(c.x - 1.1, c.y - 0.2, c.x + 1.1, c.y + 0.2, 1.9)


## Split logs stacked between stakes, the chopping stump by them with the axe in it, chips about it.
func _woodpile(c: Vector2) -> void:
	for half: float in [-0.62, 0.62]:   # two stacks end to end, logs along z
		for row in 3:
			for k in 4 - row:
				_model("log", Vector3(c.x - 0.45 + (k + row * 0.5) * 0.3, row * 0.25, c.y + half + rng.randf_range(-0.05, 0.05)),
					Vector3(0, PI / 2.0 + rng.randf_range(-0.05, 0.05), 0), Vector3(1.2, 1.0, 1.0))
	_collide(c.x - 0.65, c.y - 1.3, c.x + 0.65, c.y + 1.3, 0.8)
	var st := c + Vector2(-1.0, 2.4)
	_model("stump", Vector3(st.x, 0, st.y), Vector3(0, 0.7, 0), Vector3(0.9, 1.1, 0.9))
	var ax_rot := Vector3(0, 0.4, PI - 0.9)   # head down in the stump's top, the haft up and out
	_model("axe", Vector3(st.x, 0.47, st.y) - Basis.from_euler(ax_rot) * Vector3(0, 0.74, 0), ax_rot)
	mb.circle(st.x, st.y, 0.32, 0.45, "prop", { "surface": "wood" })
	for k in 9:
		_ob(Vector3(st.x + rng.randf_range(-0.9, 0.9), 0.012, st.y + rng.randf_range(-0.9, 0.9)), Vector3(0.1, 0.02, 0.05),
			Vector3(0, rng.randf() * TAU, 0), "#a88a5a")


## The watch post that stood here: its walls are MapBuilder._ruin's; over them the tower's corner posts, two still
## standing broken off, two rotted to stumps, the platform's planks come down across the floor, the ladder fallen
## against the north wall.
func _watch_post(r: Array) -> void:
	var x0: float = r[0] + 0.55
	var z0: float = r[1] + 0.55
	var x1: float = r[2] - 0.55
	var z1: float = r[3] - 0.55
	var hs := [3.1, 0.5, 2.2, 0.7]
	var corners := [Vector2(x0, z0), Vector2(x1, z0), Vector2(x0, z1), Vector2(x1, z1)]
	for i in 4:
		var p: Vector2 = corners[i]
		var h: float = hs[i]
		_ob(Vector3(p.x, h / 2.0, p.y), Vector3(0.24, h, 0.24), Vector3(rng.randf_range(-0.05, 0.05), 0, rng.randf_range(-0.05, 0.05)), "#4a3c2c")
		_ob(Vector3(p.x, h + 0.05, p.y), Vector3(0.2, 0.1, 0.2), Vector3(0.4, 0.3, -0.3), "#3a2e22")
	_ob(Vector3(x0 + 0.5, 0.08, (z0 + z1) / 2.0 + 0.4), Vector3(0.14, 0.14, z1 - z0 - 0.4), Vector3(0, 0.25, 0), "#3e3226")   # a brace fallen
	for k in 6:   # the platform's planks, come down in a slope from the north-west post
		_ob(Vector3(x0 + 1.2 + k * 0.27, 0.45 - k * 0.04, z0 + 1.4 + rng.randf_range(-0.1, 0.1)), Vector3(0.25, 0.05, 2.4),
			Vector3(0.32 + rng.randf_range(-0.05, 0.05), rng.randf_range(-0.08, 0.08), 0.05), ["#5a4630", "#4e3c28"][k % 2])
	var lad := Vector3((x0 + x1) / 2.0 + 0.6, 0, z0 + 0.25)   # the ladder fallen against the north wall
	for sx: float in [-0.22, 0.22]:
		_ob(lad + Vector3(sx, 0.75, 0), Vector3(0.06, 1.7, 0.06), Vector3(-0.45, 0, 0), WOOD)
	for k in 5:
		_ob(lad + Vector3(0, 0.15 + k * 0.32, 0.25 - k * 0.15), Vector3(0.5, 0.04, 0.04), Vector3.ZERO, WOOD)


## The clearing itself: stumps where he felled for the fire, ferns along the wood's edge to the south, a path
## trodden from the fire to the tent and the lean-to.
func _clearing() -> void:
	for p: Vector2 in [Vector2(-9.0, 54.5), Vector2(-15.5, 40.0), Vector2(16.5, 40.5), Vector2(-5.0, 57.0), Vector2(17.5, 55.0), Vector2(-17.0, 52.0)]:
		_model("stump", Vector3(p.x, 0, p.y), Vector3(0, rng.randf() * TAU, 0), Vector3.ONE * rng.randf_range(0.7, 1.1))
		if not _on_path(p, 0.4):
			mb.circle(p.x, p.y, 0.3, 0.42, "prop", { "surface": "wood" })
	var l := mb.layout   # ferns along the edge of the trees, south and east (not across a trail's mouth)
	for j in l.h:
		for i in l.w:
			if l.tile(i, j) != "S":
				continue
			for dd: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
				if l.tile(i + dd.x, j + dd.y) != MapLayout.FOREST:
					continue
				var t := l.tile_rect(i, j)
				var dv := Vector2(dd)
				var s := -1.6
				while s < 1.8:
					var p := t.get_center() + dv * rng.randf_range(0.6, 1.8) + Vector2(-dv.y, dv.x) * (s + rng.randf_range(-0.3, 0.3))
					if not mb._in_trail(p, 2.0):
						_fern(p)
					s += rng.randf_range(1.2, 2.2)
	for seg: Array in [[Vector2(2.0, 48.0), Vector2(12.5, 50.2)], [Vector2(2.0, 48.0), Vector2(9.5, 47.6)]]:
		var a: Vector2 = seg[0]
		var b: Vector2 = seg[1]
		var n := int(a.distance_to(b) / 1.1)
		for k in n:
			var p := a.lerp(b, (k + 0.5) / n) + Vector2(rng.randf_range(-0.2, 0.2), rng.randf_range(-0.2, 0.2))
			_ob(Vector3(p.x, 0.006, p.y), Vector3(0.9, 0.01, 0.55), Vector3(0, -atan2(b.y - a.y, b.x - a.x) + rng.randf_range(-0.4, 0.4), 0), BARE[k % BARE.size()])


## A fern: fronds fanned out and arching from its crown.
func _fern(p: Vector2) -> void:
	var n := rng.randi_range(5, 8)
	var a0 := rng.randf() * TAU
	for k in n:
		var a := a0 + TAU * k / n + rng.randf_range(-0.2, 0.2)
		var l := rng.randf_range(0.5, 0.8)
		var d := Vector3(cos(a), 0, sin(a))
		_ob(Vector3(p.x, 0.2, p.y) + d * l * 0.45, Vector3(l, 0.02, 0.16), Vector3(0, -a, -0.55), ["#3e5a2a", "#4a6630", "#365026"][k % 3])


## A high seat at the wood's edge: four splayed legs, a ladder, a railed platform up where he could see the clearing
## and shoot down into it; a sack on it, his spare bow.
func _high_seat(c: Vector2) -> void:
	var top := 2.6
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var foot := Vector3(c.x + sx * 0.95, 0, c.y + sz * 0.95)
			var head := Vector3(c.x + sx * 0.6, top, c.y + sz * 0.6)
			var dir := (head - foot).normalized()
			var xa := dir.cross(Vector3.FORWARD).normalized()
			_ob((foot + head) / 2.0, Vector3(0.1, foot.distance_to(head) + 0.1, 0.1), Basis(xa, dir, xa.cross(dir)).get_euler(), WOOD_DARK)
			mb.circle(foot.x, foot.z, 0.1, 2.6, "prop", { "surface": "wood" })
	for y: float in [0.9, 1.7]:   # cross braces
		_ob(Vector3(c.x, y, c.y - 0.82 + y * 0.1), Vector3(1.7, 0.06, 0.06), Vector3(0, 0, 0.5 if y < 1.0 else -0.5), WOOD)
	_ob(Vector3(c.x, top, c.y), Vector3(1.5, 0.08, 1.5), Vector3.ZERO, "#5a4630")
	for k in 4:   # rails
		var a := PI / 2.0 * k
		_ob(Vector3(c.x + cos(a) * 0.72, top + 0.55, c.y + sin(a) * 0.72), Vector3(1.5 if k % 2 else 0.06, 0.06, 0.06 if k % 2 else 1.5), Vector3.ZERO, WOOD_DARK)
		_ob(Vector3(c.x + cos(a + PI / 4.0) * 1.0, top + 0.28, c.y + sin(a + PI / 4.0) * 1.0), Vector3(0.06, 0.56, 0.06), Vector3.ZERO, WOOD_DARK)
	for sx: float in [-0.25, 0.25]:   # the ladder up its south side
		_ob(Vector3(c.x + sx, top / 2.0, c.y + 1.35), Vector3(0.06, top + 0.3, 0.06), Vector3(-0.32, 0, 0), WOOD)
	for k in 7:
		var y := 0.3 + k * 0.36
		_ob(Vector3(c.x, y, c.y + 1.35 - (y - top / 2.0) * 0.33), Vector3(0.5, 0.04, 0.04), Vector3.ZERO, WOOD)
	_ob(Vector3(c.x - 0.3, top + 0.2, c.y - 0.3), Vector3(0.35, 0.32, 0.28), Vector3(0, 0.4, 0), "#6a5a3e")
	_ob(Vector3(c.x + 0.45, top + 0.4, c.y), Vector3(0.03, 0.03, 1.2), Vector3(0.4, 0, 0.3), "#5a4028")


## Where he skinned and dressed what he took: a gambrel frame with a carcass hung from it, a trestle table with his
## knives, a stack of pelts, a bucket under the frame.
func _skinning(c: Vector2) -> void:
	for sx: float in [-0.9, 0.9]:
		_ob(Vector3(c.x + sx, 1.1, c.y), Vector3(0.1, 2.2, 0.1), Vector3(0, 0, -sx * 0.06), WOOD_DARK)
	_ob(Vector3(c.x, 2.15, c.y), Vector3(2.1, 0.08, 0.08), Vector3.ZERO, WOOD_DARK)
	# a roe deer, hung by the hind legs, skinned to the shoulders
	_ob(Vector3(c.x, 1.95, c.y), Vector3(0.5, 0.06, 0.04), Vector3.ZERO, IRON)
	_ob(Vector3(c.x, 2.04, c.y), Vector3(0.025, 0.14, 0.025), Vector3.ZERO, IRON)   # its hook up to the beam
	for sx: float in [-0.18, 0.18]:
		_ob(Vector3(c.x + sx, 1.75, c.y), Vector3(0.06, 0.4, 0.06), Vector3(0, 0, sx * 0.5), "#8a3a2a")
	_ob(Vector3(c.x, 1.3, c.y), Vector3(0.36, 0.7, 0.3), Vector3.ZERO, "#9a4a36")
	_ob(Vector3(c.x, 0.82, c.y), Vector3(0.32, 0.3, 0.28), Vector3.ZERO, "#7a5a3e")
	_ob(Vector3(c.x, 0.6, c.y + 0.04), Vector3(0.14, 0.24, 0.22), Vector3(0.3, 0, 0), "#6a4a32")
	_model("bucket", Vector3(c.x + 0.1, 0, c.y + 0.3))
	_ob(Vector3(c.x + 0.1, 0.006, c.y + 0.1), Vector3(1.0, 0.008, 0.8), Vector3(0, 0.3, 0), "#3a1a14")   # what dripped
	_collide(c.x - 1.0, c.y - 0.15, c.x + 1.0, c.y + 0.15, 2.2)
	var t := c + Vector2(2.4, 0.4)   # the trestle table
	_ob(Vector3(t.x, 0.78, t.y), Vector3(1.8, 0.06, 0.7), Vector3(0, 0.1, 0), "#6b5236")
	for sx: float in [-0.7, 0.7]:
		for sz: float in [-1.0, 1.0]:
			_ob(Vector3(t.x + sx, 0.38, t.y + sz * 0.25), Vector3(0.06, 0.78, 0.06), Vector3(sz * 0.15, 0, 0), WOOD_DARK)
	for k in 3:
		_ob(Vector3(t.x - 0.4 + k * 0.3, 0.82, t.y + 0.1), Vector3(0.26, 0.012, 0.04), Vector3(0, 0.3 * k, 0), "#8a8c92")
	_collide_along(t, -0.1, 1.8, 0.7, 0.8)
	for k in 5:   # pelts stacked, a fox's on top
		_ob(Vector3(t.x + 0.2, 0.04 + k * 0.05, t.y + 1.3), Vector3(1.0 - k * 0.06, 0.05, 0.7 - k * 0.04), Vector3(0, rng.randf_range(-0.3, 0.3), 0),
			HIDE[k % HIDE.size()] if k < 4 else "#b8642a")


## A tree come down across the clearing: its trunk, the root plate stood up at its foot with the earth in it, the
## stubs of its branches.
func _fallen_tree(c: Vector2, yaw: float) -> void:
	var len_ := 7.0
	_model("log", Vector3(c.x, 0.0, c.y), Vector3(0, yaw, 0), Vector3(len_, 2.4, 2.4))
	var ax := Vector2(cos(yaw), -sin(yaw))
	var foot := c - ax * len_ / 2.0
	_ob(Vector3(foot.x, 0.9, foot.y), Vector3(0.4, 1.9, 2.0), Vector3(0, yaw, 0), "#3a3024")
	for k in 5:
		var p := foot + Vector2(rng.randf_range(-0.2, 0.2), 0) + Vector2(-ax.y, ax.x) * rng.randf_range(-0.8, 0.8)
		_ob(Vector3(p.x, rng.randf_range(0.4, 1.6), p.y), Vector3(0.1, 0.5, 0.1), Vector3(rng.randf_range(-0.8, 0.8), 0, rng.randf_range(-0.8, 0.8)), "#4a3a28")
	for k in 5:
		var p := c + ax * rng.randf_range(-1.5, len_ / 2.0 - 0.3)
		var up := rng.randf() < 0.5
		_ob(Vector3(p.x, 0.55 if up else 0.3, p.y), Vector3(0.09, 0.8, 0.09), Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.9, 0.9) if up else 1.3), "#4a3a28")
	_collide_along(c, yaw, len_ - 0.4, 0.75, 0.8)


## His snare line along the south of the clearing, under the trees: pegs with wire loops set in the runs.
func _snares() -> void:
	var x := -16.0
	while x < 36.0:
		var p := Vector2(x + rng.randf_range(-0.5, 0.5), 65.6 + rng.randf_range(-0.6, 0.6))
		if not mb._in_trail(p, 1.5):
			_ob(Vector3(p.x, 0.15, p.y), Vector3(0.03, 0.3, 0.03), Vector3(0, 0, 0.1), WOOD)
			for k in 4:
				var a := TAU * k / 4.0
				_ob(Vector3(p.x + 0.095 + cos(a) * 0.08, 0.1 + sin(a) * 0.08, p.y), Vector3(0.008, 0.06, 0.008), Vector3(0, 0, a), "#9a9a98")   # (off the peg)
		x += rng.randf_range(3.5, 6.0)


## His handcart: a box bed on two wheels, its shafts down on the ground, loaded with what he takes to sell (pelts,
## a bundle of traps, a sack), a tarpaulin half over it.
func _handcart(c: Vector2, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	var tilt := Basis(Vector3.FORWARD, -0.18)   # the shafts down: its front lower
	var put := func(local: Vector3, size: Vector3, col: String) -> void:
		var bb := b * tilt
		_ob(Vector3(c.x, 0, c.y) + b * Vector3(0, 0.55, 0) + bb * local, size, bb.get_euler(), col)
	put.call(Vector3(0, 0, 0), Vector3(1.6, 0.06, 1.0), WOOD)
	for sz: float in [-0.47, 0.47]:
		put.call(Vector3(0, 0.18, sz), Vector3(1.6, 0.32, 0.05), WOOD_DARK)
	put.call(Vector3(0.78, 0.18, 0), Vector3(0.05, 0.32, 0.94), WOOD_DARK)
	for sz: float in [-0.35, 0.35]:   # the shafts, to the ground
		put.call(Vector3(-1.45, -0.05, sz), Vector3(1.5, 0.06, 0.06), WOOD)
	for sz: float in [-0.6, 0.6]:   # two wheels
		var w := Vector3(c.x, 0, c.y) + b * Vector3(0.2, 0.48, sz)
		for k in 8:
			var a := TAU * k / 8.0
			_ob(w + b * Vector3(cos(a) * 0.45, sin(a) * 0.45, 0), Vector3(0.38, 0.06, 0.06), Vector3(0, yaw, a + PI / 2.0), WOOD_DARK)
		_ob(w, Vector3(0.84, 0.04, 0.04), Vector3(0, yaw, 0.6), WOOD)
		_ob(w, Vector3(0.84, 0.04, 0.04), Vector3(0, yaw, -0.9), WOOD)
	for k in 4:   # its load
		put.call(Vector3(rng.randf_range(-0.4, 0.4), 0.12 + k * 0.06, rng.randf_range(-0.2, 0.2)), Vector3(0.9, 0.06, 0.7), HIDE[k % HIDE.size()])
	put.call(Vector3(0.45, 0.4, 0.15), Vector3(0.4, 0.4, 0.35), "#7a6a4a")
	put.call(Vector3(-0.2, 0.36, -0.1), Vector3(1.1, 0.04, 0.95), "#4a5038")   # the tarpaulin
	_collide_along(c, yaw, 2.4, 1.3, 1.0)

