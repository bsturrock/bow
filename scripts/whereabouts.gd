class_name Whereabouts
extends RefCounted

const SETTLE := 0.5

var layout: MapLayout
var era: EraWorld
var wholes: Array = []
var area := ""
var room := ""
var _seen := {}
var _seen_t := 0.0


func _init(layout_: MapLayout) -> void:
	layout = layout_
	for d: Dictionary in layout.data.get("dressing", []):
		if String(d.kind) == "ruin" and d.has("whole"):
			var r := MapBuilder._floats(d.rect)
			wholes.append({ "name": String(d.whole.name), "rect": Rect2(r[0], r[1], r[2] - r[0], r[3] - r[1]), "era": MapBuilder.whole_era(d) })


func place_at(x: float, z: float) -> Dictionary:
	var at := Vector2(x, z)
	for w: Dictionary in wholes:
		if (w.rect as Rect2).has_point(at) and _drawn(int(w.era), at):
			return { "area": String(w.name), "room": "" }
	var a := layout.area_at(x, z)
	return { "area": a, "room": room_at(a, x, z) }


func _drawn(tag: int, at: Vector2) -> bool:
	return era != null and Era.shown(tag, era.done)[0 if era.lit_at(at) else 1] > 0.5


func _name(a: String) -> String:
	return String(layout.areas[a].name) if layout.areas.has(a) else a


func room_at(a: String, x: float, z: float) -> String:
	var b: Dictionary = layout.buildings.get(a, {})
	if b.is_empty():
		return ""
	var local := Vector2(x - float(b.at[0]), z - float(b.at[1]))
	for r: Array in b.get("rooms", []):
		if local.x >= float(r[1]) and local.x < float(r[3]) and local.y >= float(r[2]) and local.y < float(r[4]):
			return String(r[0])
	return ""


func update(dt: float, x: float, z: float) -> String:
	var p := place_at(x, z)
	if p.area == area and p.room in ["", room]:
		_seen = {}
		return ""
	if p.area == "":
		_seen = {}
		return ""
	if p != _seen:
		_seen = p
		_seen_t = 0.0
	_seen_t += dt
	if _seen_t < SETTLE:
		return ""
	_seen = {}
	var was_area := area
	var was_room := room
	area = p.area
	room = p.room
	if area != was_area:
		if bool(layout.areas.get(area, {}).get("by_room", false)) and room != "":
			return room.to_upper()
		return _name(area).to_upper()
	if was_room == "":
		return ""
	return room.to_upper()
