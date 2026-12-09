class_name BogDress
extends ChapelDress

const FOXFIRE := ["#b4f2b8", "#86e0cc"]
const FOXFIRE_LIGHTS := 2
const CAP_STEP := 0.004
const SUNK_CART := Vector2(-6.5, -15.0)
const BOG := ","


static func dress(mb_: MapBuilder) -> void:
	var d := BogDress.new()
	d.mb = mb_
	d.g = BOG
	d.o = Vector2.ZERO
	d.rng.seed = 173
	d._foxfire()
	d._sunk_cart(SUNK_CART, 0.6)


func _foxfire() -> void:
	var lit := 0
	for e: Dictionary in mb.layout.data.get("dressing", []):
		if String(e.kind) != "deadtree":
			continue
		var c := MapLayout._v2(e.at)
		for k in rng.randi_range(9, 14):
			var a := rng.randf() * TAU
			var p := c + Vector2(cos(a), sin(a)) * rng.randf_range(0.18, 0.55)
			var w := rng.randf_range(0.05, 0.11)
			mb.pieces.append({ "kind": "glow", "group": BOG, "rect": [p.x - w, p.y - w * 0.8, p.x + w, p.y + w * 0.8], "h": 0.025,
				"color": FOXFIRE[k % FOXFIRE.size()], "y0": rng.randf_range(-0.04, 0.35) if k % 3 == 0 else -0.04 + k * CAP_STEP })
		if lit < FOXFIRE_LIGHTS:
			mb._late_lights.append({ "type": "point", "pos": [c.x, 0.4, c.y], "color": "9ff0c0", "intensity": 1.4, "distance": 4.5, "decay": 1.6, "area": BOG })
			lit += 1


func _sunk_cart(c: Vector2, yaw: float) -> void:
	var tilt := Basis(Vector3.UP, yaw) * Basis(Vector3.FORWARD, 0.32)
	var put := func(local: Vector3, size: Vector3, col: String) -> void:
		mb.obox(BOG, Vector3(c.x, -0.3, c.y) + tilt * local, size, tilt.get_euler(), col)
	put.call(Vector3(0, 0, 0), Vector3(2.0, 0.08, 1.2), "#3e3022")
	for s: float in [-1.0, 1.0]:
		put.call(Vector3(0, 0.2, s * 0.58), Vector3(2.0, 0.35, 0.06), "#46382a")
	put.call(Vector3(1.0, 0.2, 0), Vector3(0.06, 0.35, 1.2), "#46382a")
	put.call(Vector3(-1.6, 0.05, 0.3), Vector3(1.4, 0.06, 0.06), "#3a2e22")
	put.call(Vector3(-1.6, 0.05, -0.3), Vector3(1.4, 0.06, 0.06), "#3a2e22")
	var hub := Vector3(c.x, 0.0, c.y) + Basis(Vector3.UP, yaw) * Vector3(0.3, 0, 0.75)
	for k in 6:
		mb.obox(BOG, hub, Vector3(0.05, 1.0, 0.05), Vector3(TAU * k / 12.0, yaw + PI / 2.0, 0), "#3a2e22")
	for k in 10:
		var a := TAU * k / 10.0
		mb.obox(BOG, hub + Basis(Vector3.UP, yaw) * Vector3(cos(a) * 0.5, sin(a) * 0.5, 0), Vector3(0.33, 0.07, 0.07),
			Vector3(0, yaw, a + PI / 2.0), "#4a3a2a")
	put.call(Vector3(0.3, 0.35, -0.1), Vector3(0.55, 0.4, 0.4), "#7a6a48")
	put.call(Vector3(-0.3, 0.3, 0.15), Vector3(0.5, 0.35, 0.38), "#6a5c40")
	for k in 4:
		mb.round_piece("weed", BOG, c.x + rng.randf_range(-1.2, 1.2), c.y + rng.randf_range(-0.9, 0.9), rng.randf_range(0.25, 0.5), 0.01, "#222b17")
		mb.pieces[-1].y0 = -0.075

