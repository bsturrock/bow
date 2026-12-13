class_name Candles
extends Node3D

var flames: Array[MeshInstance3D] = []
var lights_at: Array[float] = []
var fx: Fx
var sfx: Sfx
var sparks := 0
var heard_every := 1


func setup(spots: Array, open: bool, fx_: Fx, sfx_: Sfx, slimmest: float, first: float, apart: float, sparks_: int, heard_every_: int) -> Candles:
	fx = fx_
	sfx = sfx_
	sparks = sparks_
	heard_every = heard_every_
	var order := range(spots.size())
	order.shuffle()
	for i in spots.size():
		var flame := Flames.candle(open)
		flame.position = spots[i][0]
		flame.scale = Vector3.ONE * maxf(slimmest, float(spots[i][1]) * 0.7)
		flame.visible = false
		add_child(flame)
		flames.append(flame)
		lights_at.append(first + apart * order.find(i))
	return self


func light_by(t: float) -> void:
	for i in flames.size():
		var flame := flames[i]
		if flame.visible or t < lights_at[i]:
			continue
		flame.visible = true
		if fx:
			fx.burst(flame.position + Vector3(0, 0.05, 0), sparks, { "speed": 1.0, "up": 1.0, "colors": "spark", "size": [0.02, 0.05], "life": [0.2, 0.5] })
		if sfx and i % heard_every == 0:
			sfx.play("candle_light", flame.position)


func redden(k: float) -> void:
	for flame in flames:
		flame.set_instance_shader_parameter("bh_tainted", k)
