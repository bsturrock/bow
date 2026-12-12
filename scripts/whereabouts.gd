class_name Whereabouts
extends RefCounted

const SETTLE := 0.5

var layout: MapLayout
var area := ""
var room := ""
var _seen := {}
var _seen_t := 0.0


func _init(layout_: MapLayout) -> void:
	layout = layout_


func place_at(x: float, z: float) -> Dictionary:
	var a := layout.area_at(x, z)
	return { "area": a, "room": room_at(a, x, z) }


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
		if bool(layout.areas[area].get("by_room", false)) and room != "":
			return room.to_upper()
		return String(layout.areas[area].name).to_upper()
	if was_room == "":
		return ""
	return room.to_upper()
