class_name Ground
extends RefCounted

const WEAR_NEAR := 1.0
const WEAR_FAR := 2.4
const WEAR_WOBBLE := 1.4
const HUG_REACH := 1.4
const HUG_DARK := 0.42
const HUG_MIN_HEIGHT := 0.5
const DAMP := Color("#221f17")
const DRY_LIFT := 0.16
const LUSH_PULL := 0.72
const GRASS_CHANCE := { "bare": 0.05, "lush": 0.95 }
const TALL_PATCH_CHANCE := 0.16
const TALL_CLEAR := 3.2

var route: Array = []
var path_color := Color("#5a4a34")
var _path_at := {}
var _hug_at := {}
var _color_at := {}


static func of(b: MapBuilder) -> Ground:
	var g := Ground.new()
	g.route = b.layout.data.get("route", [])
	g.path_color = Color(String((b.layout.data.get("path_color", ["#5a4a34"]) as Array)[0]))
	for c: Dictionary in b.colliders:
		if c.get("noPhysics", false) or float(c.h) < HUG_MIN_HEIGHT:
			continue
		if c.type == "box":
			g._hug_rect(float(c.min[0]), float(c.min[1]), float(c.max[0]), float(c.max[1]))
		else:
			var r := float(c.r)
			g._hug_rect(float(c.pos[0]) - r, float(c.pos[1]) - r, float(c.pos[0]) + r, float(c.pos[1]) + r)
	return g


static func noise(x: float, z: float) -> float:
	var ix := floorf(x)
	var iz := floorf(z)
	var fx := x - ix
	var fz := z - iz
	fx = fx * fx * (3.0 - 2.0 * fx)
	fz = fz * fz * (3.0 - 2.0 * fz)
	return lerpf(lerpf(_hash(ix, iz), _hash(ix + 1.0, iz), fx), lerpf(_hash(ix, iz + 1.0), _hash(ix + 1.0, iz + 1.0), fx), fz)


static func _hash(i: float, j: float) -> float:
	return fposmod(sin(i * 127.1 + j * 311.7) * 43758.5453, 1.0)


static func lush(x: float, z: float) -> float:
	var n := noise(x * 0.13 - 23.0, z * 0.13 + 41.0) * 0.8 + noise(x * 0.45 + 7.0, z * 0.45 - 3.0) * 0.2
	return smoothstep(0.42, 0.72, n)


static func damp(x: float, z: float) -> float:
	return smoothstep(0.55, 0.85, noise(x * 0.085 + 71.0, z * 0.085 - 13.0))


static func dry(x: float, z: float) -> float:
	return smoothstep(0.58, 0.88, noise(x * 0.11 - 5.0, z * 0.11 + 97.0))


static func wear_at(x: float, z: float, path_d: float) -> float:
	var reach := WEAR_FAR + (noise(x * 0.6 + 31.0, z * 0.6 - 17.0) - 0.5) * WEAR_WOBBLE
	return 1.0 - smoothstep(WEAR_NEAR, maxf(reach, WEAR_NEAR + 0.3), path_d)


static func grass_chance(x: float, z: float, path_d: float) -> float:
	var keep := 1.0 - wear_at(x, z, path_d + 0.6)
	return lerpf(GRASS_CHANCE.bare, GRASS_CHANCE.lush, lush(x, z)) * keep


func path_dist(x: float, z: float) -> float:
	var key := Vector2i(roundi(x * 4.0), roundi(z * 4.0))
	if _path_at.has(key):
		return _path_at[key]
	var p := Vector2(x, z)
	var best := INF
	for i in range(route.size() - 1):
		var a := Vector2(float(route[i][0]), float(route[i][1]))
		var b := Vector2(float(route[i + 1][0]), float(route[i + 1][1]))
		best = minf(best, Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p))
	_path_at[key] = best
	return best


func hug(x: float, z: float) -> float:
	return float(_hug_at.get(Vector2i(roundi(x), roundi(z)), 0.0))


func color(x: float, z: float, palette: Array, grass: Array) -> Color:
	var key := Vector3i(roundi(x * 4.0), roundi(z * 4.0), palette.hash())
	if not _color_at.has(key):
		_color_at[key] = _color(x, z, palette, grass)
	return _color_at[key]


func _color(x: float, z: float, palette: Array, grass: Array) -> Color:
	var n := palette.size()
	var u := noise(x * 0.11, z * 0.11) * 0.75 + noise(x * 0.37 + 11.0, z * 0.37 + 5.0) * 0.25
	var f := clampf(u, 0.0, 0.999) * (n - 1)
	var i := int(f)
	var c := Color(palette[i]).lerp(Color(palette[mini(i + 1, n - 1)]), f - i)
	c = c.lerp(c.lightened(DRY_LIFT).lerp(path_color, 0.25), dry(x, z))
	c = c.lerp(DAMP, damp(x, z) * 0.7)
	if not grass.is_empty():
		c = c.lerp(Color(grass[0]).darkened(0.18), lush(x, z) * LUSH_PULL)
	c = c.lerp(path_color.lightened(0.04), wear_at(x, z, path_dist(x, z)) * 0.8)
	var m := (noise(x * 0.9 + 3.0, z * 0.9 - 7.0) - 0.5) * 2.0
	c = c.darkened(m * 0.1) if m > 0.0 else c.lightened(-m * 0.07)
	return c.darkened(hug(x, z) * HUG_DARK)


func _hug_rect(x0: float, z0: float, x1: float, z1: float) -> void:
	for i in range(floori(x0 - HUG_REACH), ceili(x1 + HUG_REACH) + 1):
		for j in range(floori(z0 - HUG_REACH), ceili(z1 + HUG_REACH) + 1):
			var d := Vector2(maxf(maxf(x0 - i, i - x1), 0.0), maxf(maxf(z0 - j, j - z1), 0.0)).length()
			if d >= HUG_REACH:
				continue
			var k := Vector2i(i, j)
			_hug_at[k] = maxf(float(_hug_at.get(k, 0.0)), 1.0 - smoothstep(0.0, HUG_REACH, d))
