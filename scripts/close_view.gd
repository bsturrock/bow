class_name CloseView
extends RefCounted

const CLOSERS := [KEY_E, KEY_ESCAPE]
const HURT := 0.01

var draw := Callable()
var plan := {}
var prompt := ""
var _hp := 0.0


func open(view: Dictionary, hp: float) -> void:
	draw = view.draw
	plan = view.plan
	prompt = String(view.prompt)
	_hp = hp


func close() -> void:
	draw = Callable()
	plan = {}
	prompt = ""


func is_open() -> bool:
	return draw.is_valid()


func key(code: Key) -> bool:
	if is_open() and CLOSERS.has(code):
		close()
		return true
	return false


func watch(alive: bool, hp: float) -> void:
	if not is_open():
		return
	if not alive or hp < _hp - HURT:
		close()
	else:
		_hp = maxf(_hp, hp)
