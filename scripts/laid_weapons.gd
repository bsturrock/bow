class_name LaidWeapons
extends Node3D

const REACH := 1.0
const APART := 0.1
const TAKE_CUE := "key_pickup"

var player: Player
var rig: HunterRig
var sfx: Sfx
var laid: Array[Dictionary] = []


func setup(player_: Player, rig_: HunterRig, sfx_: Sfx) -> LaidWeapons:
	player = player_
	rig = rig_
	sfx = sfx_
	return self


func lay(w: Dictionary, at: Vector3, yaw: float) -> void:
	if w.is_empty():
		return
	var spot := { "weapon": w, "at": at, "yaw": yaw, "node": null, "rect": [] }
	_dress(spot)
	var widest: float = laid.reduce(func(m: float, o: Dictionary) -> float: return maxf(m, _width(o)), _width(spot))
	var stride := Basis(Vector3.UP, yaw).x * (APART + widest)
	var step := 0
	while _crowded(spot):
		step += 1
		spot.at = at + stride * ceili(step / 2.0) * (1 if step % 2 == 1 else -1)
		_place(spot)
	laid.append(spot)


func near(pos: Vector3) -> Dictionary:
	var best := {}
	var best_d := REACH
	for spot: Dictionary in laid.filter(_lies_there):
		var d := Quests._to_rect(spot.rect, pos)
		if d < best_d:
			best = spot
			best_d = d
	if best.is_empty():
		return {}
	return { "prompt": "TAKE " + Melee.the(best.weapon), "use": take.bind(best), "ok": true }


static func _lies_there(spot: Dictionary) -> bool:
	return (spot.node as Node3D).visible


func put_away(room: Rect2, away: bool) -> void:
	for spot: Dictionary in laid:
		if room.has_point(Vector2(spot.at.x, spot.at.z)):
			(spot.node as Node3D).visible = not away


func take(spot: Dictionary) -> void:
	spot.weapon = player.wield(spot.weapon)
	if spot.weapon.is_empty():
		laid.erase(spot)
		(spot.node as Node3D).queue_free()
	else:
		_dress(spot)
	if sfx:
		sfx.play(TAKE_CUE, spot.at)


func _dress(spot: Dictionary) -> void:
	if spot.node:
		(spot.node as Node3D).queue_free()
	var n := WeaponLooks.lying(String(spot.weapon.id), rig, Melee.glow(spot.weapon))
	n.rotation.y = float(spot.yaw)
	add_child(n)
	spot.node = n
	_place(spot)


func _place(spot: Dictionary) -> void:
	var n: Node3D = spot.node
	n.position = spot.at
	var box := _box(n, n.transform)
	spot.rect = [box.position.x, box.position.z, box.end.x, box.end.z]


func _crowded(spot: Dictionary) -> bool:
	var mine := _rect2(spot.rect).grow(APART)
	return laid.any(func(other: Dictionary) -> bool: return mine.intersects(_rect2(other.rect)))


func _width(spot: Dictionary) -> float:
	var r := _rect2(spot.rect)
	return maxf(r.size.x, r.size.y)


static func _rect2(r: Array) -> Rect2:
	return Rect2(float(r[0]), float(r[1]), float(r[2]) - float(r[0]), float(r[3]) - float(r[1]))


static func _box(n: Node, xf: Transform3D) -> AABB:
	var box := AABB(xf.origin, Vector3.ZERO)
	if n is MeshInstance3D:
		box = xf * (n as MeshInstance3D).get_aabb()
	for c: Node in n.get_children():
		if c is Node3D:
			box = box.merge(_box(c, xf * (c as Node3D).transform))
	return box
