class_name PauseMenu
extends CanvasLayer
## Esc pauses (user, 2026-12-03: "a pause menu with esc would be great"). The whole tree stops (zombies,
## arrows, bodies, sounds); this runs on regardless. Resume (or Esc again), a volume slider, the controls,
## restart, quit. Game opens it (its own Esc goes to the workbench and the debug panel first).

const INK := Color("#f1ead8")
const GOLD := Color("#ffcf7a")
const CONTROLS := [
	["WASD", "move"], ["SHIFT", "sprint"], ["LEFT MOUSE", "shoot / swing"], ["RIGHT MOUSE", "aim"],
	["1 / 2 / Q / WHEEL", "switch weapon"], ["E", "use"], ["N", "call the next wave"], ["`", "debug panel"],
]

var open := false
var _mode := Input.MOUSE_MODE_HIDDEN
var _box: Control
var _font: Font
var _font_bold: Font


func _init() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var sys := SystemFont.new()
	sys.font_names = PackedStringArray(["Menlo", "Monaco", "monospace"])
	_font = sys
	var sysb := SystemFont.new()
	sysb.font_names = sys.font_names
	sysb.font_weight = 800
	var fv := FontVariation.new()
	fv.base_font = sysb
	fv.spacing_glyph = 10
	_font_bold = fv
	_build()


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.03, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.065, 0.06, 0.94)
	sb.border_color = Color(GOLD, 0.45)
	sb.set_border_width_all(1)
	sb.set_content_margin_all(28)
	panel.add_theme_stylebox_override("panel", sb)
	centre.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.custom_minimum_size = Vector2(360, 0)
	panel.add_child(v)
	_box = v
	var title := _label("PAUSED", 30, GOLD, _font_bold)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	v.add_child(_gap(6))
	v.add_child(_button("RESUME", close))
	# volume: the master bus
	var row := HBoxContainer.new()
	row.add_child(_label("VOLUME", 13, INK, _font))
	var sl := HSlider.new()
	sl.min_value = 0.0
	sl.max_value = 1.0
	sl.step = 0.01
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sl.value = db_to_linear(AudioServer.get_bus_volume_db(0))
	sl.value_changed.connect(func(x: float) -> void: AudioServer.set_bus_volume_db(0, linear_to_db(maxf(x, 0.0001))))
	row.add_child(sl)
	v.add_child(row)
	v.add_child(_gap(4))
	for c: Array in CONTROLS:
		var r := HBoxContainer.new()
		var k := _label(String(c[0]), 12, GOLD, _font)
		k.custom_minimum_size = Vector2(170, 0)
		r.add_child(k)
		r.add_child(_label(String(c[1]), 12, Color(INK, 0.8), _font))
		v.add_child(r)
	v.add_child(_gap(6))
	v.add_child(_button("RESTART", _restart))
	v.add_child(_button("QUIT", func() -> void: get_tree().quit()))


func _label(text: String, size: int, col: Color, f: Font) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


func _gap(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c


func _button(text: String, fn: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override("font", _font_bold)
	b.add_theme_font_size_override("font_size", 16)
	b.add_theme_color_override("font_color", INK)
	b.add_theme_color_override("font_hover_color", GOLD)
	for st: String in ["normal", "hover", "pressed", "focus"]:
		var s := StyleBoxFlat.new()
		s.bg_color = Color(0.16, 0.14, 0.12) if st == "normal" else Color(0.24, 0.2, 0.15)
		s.border_color = Color(GOLD, 0.6 if st != "normal" else 0.2)
		s.set_border_width_all(1)
		s.set_content_margin_all(8)
		b.add_theme_stylebox_override(st, s)
	b.pressed.connect(fn)
	return b


func show_menu() -> void:
	if open:
		return
	open = true
	visible = true
	_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true


func close() -> void:
	if not open:
		return
	open = false
	visible = false
	Input.mouse_mode = _mode
	get_tree().paused = false


func _restart() -> void:
	close()
	get_tree().reload_current_scene()


func _unhandled_input(e: InputEvent) -> void:
	if open and e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()
