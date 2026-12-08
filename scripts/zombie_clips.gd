class_name ZombieClips
extends RefCounted

const PATH := "res://assets/anims/zombie_clips.json"
const LEGS := ["legUL", "legLL", "legUR", "legLR"]

var fps := 30.0
var parts := PackedStringArray()
var clips := {}
var _width := 0
var _legs := PackedInt32Array()


static func load_file(path := PATH) -> ZombieClips:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		push_error("ZombieClips: can't read " + path)
		return ZombieClips.new()
	return from_data(data)


static func from_data(data: Dictionary) -> ZombieClips:
	var c := ZombieClips.new()
	c.fps = float(data.get("fps", 30.0))
	c.parts = PackedStringArray(data.parts)
	c._width = int(data.get("width", c.parts.size() * 4 + 4))
	for l in LEGS:
		var i := c.parts.find(l)
		if i >= 0:
			c._legs.append(i)
	for name: String in data.clips:
		var src: Dictionary = data.clips[name]
		var flat := PackedFloat32Array(src.frames)
		var n := flat.size() / c._width
		var mean: Array = []
		for p in c.parts.size():
			var acc := Vector4.ZERO
			var first := Vector4.ZERO
			for f in n:
				var o := f * c._width + p * 4
				var q := Vector4(flat[o], flat[o + 1], flat[o + 2], flat[o + 3])
				if f == 0:
					first = q
				acc += q if q.dot(first) >= 0.0 else -q
			acc = acc.normalized()
			mean.append(Quaternion(acc.x, acc.y, acc.z, acc.w))
		c.clips[name] = {
			"loop": bool(src.loop), "length": float(src.length), "speed": float(src.get("speed", 0.0)),
			"hit": float(src.get("hit", -1.0)), "dir": float(src.get("dir", 0.0)), "n": n, "data": flat, "mean": mean,
		}
	return c


func widen_only(names: Array) -> void:
	_legs.clear()
	for l: String in names:
		var i := parts.find(l)
		if i >= 0:
			_legs.append(i)


func has(name: String) -> bool:
	return clips.has(name)


func index(part: String) -> int:
	return parts.find(part)


func info(name: String) -> Dictionary:
	var c: Dictionary = clips[name]
	return { "length": c.length, "speed": c.speed, "loop": c.loop, "hit": c.hit, "dir": c.dir }


func sample(name: String, t: float, stride := 1.0) -> Dictionary:
	var q: Array[Quaternion] = []
	q.resize(parts.size())
	var hip := sample_into(name, t, stride, q)
	return { "q": q, "hip": hip }


func sample_into(name: String, t: float, stride: float, q: Array[Quaternion]) -> Vector3:
	var c: Dictionary = clips[name]
	var f := _frames(c, t)
	var k: float = f.z
	var d: PackedFloat32Array = c.data
	var a := int(f.x) * _width
	var b := int(f.y) * _width
	for p in parts.size():
		var o := p * 4
		var qa := Quaternion(d[a + o], d[a + o + 1], d[a + o + 2], d[a + o + 3])
		var qb := Quaternion(d[b + o], d[b + o + 1], d[b + o + 2], d[b + o + 3])
		q[p] = qa.slerp(qb, k)
	if stride != 1.0:
		var mean: Array = c.mean
		for p in _legs:
			var m: Quaternion = mean[p]
			var off := m.inverse() * q[p]
			if off.w < 0.0:
				off = -off
			var ang := off.get_angle()
			if ang > 1e-5:
				q[p] = m * Quaternion(off.get_axis().normalized(), ang * stride)
	var h := _hip_at()
	return Vector3(d[a + h], d[a + h + 1], d[a + h + 2]).lerp(Vector3(d[b + h], d[b + h + 1], d[b + h + 2]), k)


func foot_speed(name: String, t: float) -> float:
	var c: Dictionary = clips[name]
	var f := _frames(c, t)
	var d: PackedFloat32Array = c.data
	var o := _hip_at() + 3
	return lerpf(d[int(f.x) * _width + o], d[int(f.y) * _width + o], f.z)


func planted(name: String, t: float) -> int:
	if _width <= _planted_at():
		return -1
	var c: Dictionary = clips[name]
	var f := _frames(c, t)
	return int((c.data as PackedFloat32Array)[int(f.x) * _width + _planted_at()])


func _frames(c: Dictionary, t: float) -> Vector3:
	var n: int = c.n
	var len_: float = c.length
	if c.loop:
		var f := fposmod(t, len_) / len_ * n
		var i0 := mini(int(f), n - 1)
		return Vector3(i0, (i0 + 1) % n, f - i0)
	var g := clampf(t, 0.0, len_) / len_ * (n - 1)
	var j0 := mini(int(g), n - 1)
	return Vector3(j0, mini(j0 + 1, n - 1), g - j0)


func _hip_at() -> int:
	return parts.size() * 4


func _planted_at() -> int:
	return _hip_at() + 4
