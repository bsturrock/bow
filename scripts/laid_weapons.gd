class_name LaidWeapons
extends Node3D

const REACH := 1.0
const HALF := 0.5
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
	var spot := { "weapon": w, "at": at, "yaw": yaw, "node": null }
	laid.append(spot)
	_dress(spot)


func near(pos: Vector3) -> Dictionary:
	for spot: Dictionary in laid:
		var at: Vector3 = spot.at
		if Quests._to_rect([at.x - HALF, at.z - HALF, at.x + HALF, at.z + HALF], pos) < REACH:
			return { "prompt": "TAKE " + Melee.the(spot.weapon), "use": take.bind(spot), "ok": true }
	return {}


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
	n.position = spot.at
	n.rotation.y = float(spot.yaw)
	add_child(n)
	spot.node = n
