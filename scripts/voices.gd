class_name Voices
extends RefCounted

const EARSHOT := 26.0
const GROAN_EVERY := Vector2(6.0, 16.0)
const CLOSE := 2.2
const AGGRO_EVERY := Vector2(2.5, 4.5)
const GAP := 0.5
const AT_ONCE := 4
const LAST := 2.5

var sfx: Sfx
var rng := RandomNumberGenerator.new()
var played: Array = []
var _z := {}
var _gap := 0.0
var _clock := 0.0
var _started: Array = []


func _init() -> void:
	rng.randomize()


func update(dt: float, zombies: Array) -> void:
	_clock += dt
	_gap -= dt
	while not _started.is_empty() and _clock - float(_started[0]) > LAST:
		_started.pop_front()
	var seen := {}
	for item: Variant in zombies:
		if not is_instance_valid(item):
			continue
		var z := item as Zombie
		if not z.alive or z.rise > 0.0 or z.at_peace:
			continue
		var id := z.get_instance_id()
		seen[id] = true
		if not _z.has(id):
			_z[id] = { "groan": rng.randf_range(1.0, GROAN_EVERY.y), "aggro": 0.0, "swinging": false }
		var r: Dictionary = _z[id]
		r.groan -= dt
		r.aggro -= dt
		var swung: bool = z.atk >= 0.0 and not r.swinging
		r.swinging = z.atk >= 0.0
		if (swung or z.dist < CLOSE) and r.aggro <= 0.0 and _free():
			_say("zombie_aggro", z)
			r.aggro = rng.randf_range(AGGRO_EVERY.x, AGGRO_EVERY.y)
			r.groan = maxf(r.groan, 3.0)
		elif r.groan <= 0.0 and z.dist < EARSHOT and _free():
			_say("zombie_groan", z)
			r.groan = rng.randf_range(GROAN_EVERY.x, GROAN_EVERY.y)
		elif r.groan <= 0.0:
			r.groan = rng.randf_range(0.5, 2.0)
	for id: int in _z.keys():
		if not seen.has(id):
			_z.erase(id)


func _free() -> bool:
	return _gap <= 0.0 and _started.size() < AT_ONCE


func _say(cue: String, z: Zombie) -> void:
	_gap = GAP
	_started.append(_clock)
	played.append(cue)
	if played.size() > 64:
		played.remove_at(0)
	if sfx:
		var head := z.mesh_of("head")
		sfx.play(cue, head.global_position if head else z.pos + Vector3(0, 1.6, 0))
