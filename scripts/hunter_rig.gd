class_name HunterRig
extends Node3D
## The hunter: the web game's box rig (exported with its pivots) walking with the same
## stride-matched gait (entities.js Actor.gait). Upper body keeps the exported idle pose.

const WALK := 2.5
const SPRINT := 5.6
const RADIUS := 0.4

var P := {}            # part name -> pivot Node3D
var rest := {}         # part name -> rest position
var order := {}        # part name -> Three euler order
var eul := {}          # part name -> current Three euler angles (Vector3)
var leg := 0.88
var vel := Vector3.ZERO
var facing := 0.0
var phase := 0.0
var sw := 0.0
var duty := 0.62
var last_drop := 0.0
var sprinting := false


func setup(model: Node3D, rig: Array, hunter_leg: float) -> void:
	add_child(model)
	leg = hunter_leg
	for r in rig:
		var n := model.find_child("P_" + r.name, true, false)
		P[r.name] = n
		rest[r.name] = Vector3(r.rest[0], r.rest[1], r.rest[2])
		order[r.name] = r.order
		eul[r.name] = Vector3(r.rot[0], r.rot[1], r.rot[2])


## Three's Euler (default order XYZ: R = Rx·Ry·Rz; YXZ: R = Ry·Rx·Rz) applied to a pivot.
func set_rot(name: String, x: float, y: float, z: float) -> void:
	var qx := Quaternion(Vector3.RIGHT, x)
	var qy := Quaternion(Vector3.UP, y)
	var qz := Quaternion(Vector3.BACK, z)
	var q := qy * qx * qz if order[name] == "YXZ" else qx * qy * qz
	var n: Node3D = P[name]
	n.quaternion = q
	eul[name] = Vector3(x, y, z)


func euler_of(name: String) -> Vector3:
	return eul[name]


func gait(along: float, sp: float, dt: float, lean: float) -> float:
	var target := minf(0.62, 0.12 + sp * 0.17) if sp > 0.15 else 0.0
	sw += (target - sw) * (1.0 - exp(-dt * 9.0))
	var A := leg * sin(sw)
	var d := clampf(0.62 - (sp - 2.8) * 0.07, 0.38, 0.62)
	duty += (d - duty) * (1.0 - exp(-dt * 4.0))
	phase += (along * TAU * duty) / (2.0 * maxf(A, 0.05))
	var hip := 0.0
	for side in [["legUL", "legLL", 0.0], ["legUR", "legLR", 0.5]]:
		var t := fposmod(phase / TAU + side[2], 1.0)
		var x := 0.0
		var lift := 0.0
		if t < duty:
			x = A - (2.0 * A * t) / duty
		else:
			var k := (t - duty) / (1.0 - duty)
			x = -A + 2.0 * A * k * k * (3.0 - 2.0 * k)
			lift = sin(PI * k)
		var ang := asin(clampf(x / leg, -0.95, 0.95))
		var eu := euler_of(side[0])
		set_rot(side[0], -ang - lean - lift * sw * 0.55, eu.y, eu.z)
		var el := euler_of(side[1])
		set_rot(side[1], lift * sw * 1.9, el.y, el.z)
		if t < duty:
			hip = maxf(hip, sqrt(leg * leg - x * x))
	var drop := leg - hip if hip > 0.0 else last_drop * exp(-dt * 6.0)
	last_drop = drop
	return drop


## move: wanted direction on the ground (length 0..1). collide(pos, radius) -> pushed-out pos.
func step(move: Vector3, sprint: bool, dt: float, collide: Callable) -> void:
	sprinting = sprint and move.length() > 0.1
	var speed := SPRINT if sprinting else WALK
	var want := move * speed
	vel = vel.lerp(want, 1.0 - exp(-dt * 12.0))
	var p0 := position
	var p := position + vel * dt
	p = collide.call(p, RADIUS)
	position = p
	var dx := p.x - p0.x
	var dz := p.z - p0.z
	var dist := sqrt(dx * dx + dz * dz)
	var sp := dist / maxf(dt, 1e-4)
	if move.length() > 0.1:
		var want_f := atan2(move.x, move.z)
		facing = lerp_angle(facing, want_f, 1.0 - exp(-dt * 12.0))
	rotation.y = facing
	var along := dx * sin(facing) + dz * cos(facing)
	var pitch := 0.22 if sprinting else 0.04 * sw
	var drop := gait(along, sp, dt, pitch)
	var torso: Node3D = P["torso"]
	torso.position.y = rest["torso"].y - drop
	var et := euler_of("torso")
	set_rot("torso", pitch, et.y, et.z)
