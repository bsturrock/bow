class_name MapLayout
extends RefCounted
## A map as authored in assets/maps/<name>.json (tools/map_sketch draws the same file): a grid of 4 m
## tiles (areas, water, bog, forest), the areas, the gates between them, and the buildings with
## their rooms and walls in metres from the building's north-west corner. World metres: x east,
## z south; row 0 of the grid is the north edge.

const LAKE := "~"
const WATER := "="
const BOG := ","
const FOREST := "#"
const UNDER_MARGIN := 8.0        # m of nothing kept round an underground building inside the bounds

var name := ""
var cell := 4.0
var origin := Vector2(-64, -64)
var rows := PackedStringArray()
var w := 0
var h := 0
var areas := {}                 # key -> { name, short, color, kind ("outdoor" | "building"), label }
var gates: Array = []           # { id, between [a, b], name, style, cost, at: Vector2, axis, width, building }
var buildings := {}             # key -> the file's building, plus rect: Rect2 (world)
var borders := {}               # "a|b" -> border kind
var start := Vector2.ZERO
var data := {}


static func load_file(path: String) -> MapLayout:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	assert(d is Dictionary, "could not read " + path)
	return MapLayout.new().setup(d)


func setup(d: Dictionary) -> MapLayout:
	data = d
	name = String(d.name)
	cell = float(d.cell)
	origin = Vector2(float(d.origin[0]), float(d.origin[1]))
	for r: String in d.rows:
		rows.append(r)
	h = rows.size()
	w = rows[0].length()
	areas = d.areas
	borders = d.get("borders", {})
	start = Vector2(float(d.start[0]), float(d.start[1]))
	for key: String in d.buildings:
		var b: Dictionary = d.buildings[key]
		b.rect = Rect2(float(b.at[0]), float(b.at[1]), float(b.size[0]), float(b.size[1]))
		buildings[key] = b
	for g: Dictionary in d.gates:
		var gate := g.duplicate()
		gate.id = int(g.id)          # JSON numbers load as floats
		gate.cost = int(g.cost)
		gate.at = Vector2(float(g.at[0]), float(g.at[1]))
		gate.width = cell
		gate.building = ""
		for key: String in buildings:
			var b: Dictionary = buildings[key]
			if b.doors.has(str(int(g.id))):
				gate.building = key
				gate.width = _door_width(b, _v2(b.doors[str(int(g.id))]))
		gates.append(gate)
	return self


static func _v2(a: Array) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))


## The width of the opening in an outer wall that a door point (local metres) sits in, 0 if none.
static func _door_width(b: Dictionary, p: Vector2) -> float:
	for wall: Dictionary in b.walls:
		if wall.kind != "outer":
			continue
		var a := _v2(wall.from)
		var c := _v2(wall.to)
		var horiz := is_equal_approx(a.y, c.y)
		if horiz and not is_equal_approx(p.y, a.y) or not horiz and not is_equal_approx(p.x, a.x):
			continue
		var along := p.x if horiz else p.y
		for gap: Array in wall.gaps:
			if along > float(gap[0]) and along < float(gap[1]):
				return float(gap[1]) - float(gap[0])
	return 0.0


func tile(i: int, j: int) -> String:
	if i < 0 or j < 0 or i >= w or j >= h:
		return FOREST
	return rows[j][i]


func ij(x: float, z: float) -> Vector2i:
	return Vector2i(floori((x - origin.x) / cell), floori((z - origin.y) / cell))


func tile_at(x: float, z: float) -> String:
	var c := ij(x, z)
	return tile(c.x, c.y)


func tile_rect(i: int, j: int) -> Rect2:
	return Rect2(origin.x + i * cell, origin.y + j * cell, cell, cell)


## The grid, and any building laid out off it (the Undercroft, under the chapel: `"under": true`) with
## UNDER_MARGIN round it.
func bounds() -> Rect2:
	var r := Rect2(origin, Vector2(w, h) * cell)
	for key: String in buildings:
		if buildings[key].get("under", false):
			r = r.merge((buildings[key].rect as Rect2).grow(UNDER_MARGIN))
	return r


func is_area(c: String) -> bool:
	return areas.has(c)


## The area (an outdoor area or a building) under a point, "" for water, bog or forest.
func area_at(x: float, z: float) -> String:
	var c := tile_at(x, z)
	if is_area(c):
		return c
	for key: String in buildings:   # off the grid (underground): its own rect
		var b: Dictionary = buildings[key]
		if b.get("under", false) and (b.rect as Rect2).has_point(Vector2(x, z)):
			return key
	return ""


## How the border between two tile kinds is built ("railing", "reeds"...), "" if it has no special kind.
func border(a: String, b: String) -> String:
	return String(borders.get(a + "|" + b, borders.get(b + "|" + a, "")))


## The areas either side of a gate, across its barrier (half a tile out each way).
func gate_sides(g: Dictionary) -> Array:
	var n := Vector2(0, 1) if g.axis == "x" else Vector2(1, 0)
	var p: Vector2 = g.at
	return [area_at(p.x - n.x * cell / 2, p.y - n.y * cell / 2), area_at(p.x + n.x * cell / 2, p.y + n.y * cell / 2)]


func gate(id: int) -> Dictionary:
	for g: Dictionary in gates:
		if int(g.id) == id:
			return g
	return {}


func to_world(key: String, local: Vector2) -> Vector2:
	var b: Dictionary = buildings[key]
	return Vector2(float(b.at[0]), float(b.at[1])) + local


## A building's door for a gate, in world metres.
func door_world(key: String, gate_id: int) -> Vector2:
	return to_world(key, _v2(buildings[key].doors[str(gate_id)]))
