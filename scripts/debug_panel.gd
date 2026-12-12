class_name DebugPanel
extends CanvasLayer

const PINK := Color("#ff6ad0")
const PINK_SOFT := Color("#ff9ae0")
const INK := Color("#f1ead8")
const WIDTH := 300.0
const NO_WINDOW_BELOW := 200.0

var box: Control
var body: VBoxContainer
var scroll: ScrollContainer
var perf_label: Label
var toggles: Array = []
var labels: Array = []
var actions := {}
var _grid: GridContainer
var _cols := 2
var _font: FontVariation
var _font_head: FontVariation


func _init() -> void:
	name = "DebugPanel"
	layer = 20
	visible = false
	var sys := SystemFont.new()
	sys.font_names = PackedStringArray(["Menlo", "Monaco", "monospace"])
	_font = FontVariation.new()
	_font.base_font = sys
	_font.spacing_glyph = 1
	_font_head = FontVariation.new()
	_font_head.base_font = sys
	_font_head.spacing_glyph = 3
	box = Control.new()
	box.position = Vector2(18, 150)
	box.size = Vector2(WIDTH, 100)
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	box.draw.connect(_edge)
	add_child(box)
	scroll = ScrollContainer.new()
	scroll.position = Vector2(10, 8)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	box.add_child(scroll)
	body = VBoxContainer.new()
	body.custom_minimum_size = Vector2(WIDTH - 20, 0)
	body.add_theme_constant_override("separation", 3)
	body.resized.connect(_fit)
	scroll.add_child(body)
	heading("DEBUG", "` / Esc close")


func _ready() -> void:
	get_viewport().size_changed.connect(_fit)
	scroll.get_v_scroll_bar().value_changed.connect(func(_v: float) -> void: box.queue_redraw())
	_fit()


func _fit() -> void:
	var room := INF
	if is_inside_tree():
		room = get_viewport().get_visible_rect().size.y - box.position.y - 10.0
		if room < NO_WINDOW_BELOW:
			room = INF
	var inner := body.get_combined_minimum_size()
	var w := maxf(WIDTH - 20.0, inner.x)
	var h := minf(inner.y, room - 16.0)
	scroll.size = Vector2(w, h)
	box.size = Vector2(w + 20.0, h + 16.0)
	box.queue_redraw()


func _edge() -> void:
	var r := Rect2(Vector2.ZERO, box.size)
	var full := body.get_combined_minimum_size().y
	if full > scroll.size.y + 1.0:
		var more := "wheel: more " + ("▾" if scroll.scroll_vertical < full - scroll.size.y - 1.0 else "▴")
		box.draw_string(_font, Vector2(r.size.x - 96, r.size.y + 12), more, HORIZONTAL_ALIGNMENT_RIGHT, 90, 10, Color(PINK, 0.8))
	box.draw_rect(r, Color(10.0 / 255.0, 10.0 / 255.0, 14.0 / 255.0, 0.9))
	var c := Color(1.0, 90.0 / 255.0, 200.0 / 255.0, 0.6)
	var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for i in 4:
		box.draw_dashed_line(corners[i], corners[(i + 1) % 4], c, 1.0, 4.0)


func _label(text: String, size: int, col: Color, font: Font) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


func heading(title: String, note := "", columns := 2) -> void:
	_cols = columns
	if body.get_child_count() > 0:
		var rule := ColorRect.new()
		rule.color = Color(1.0, 90.0 / 255.0, 200.0 / 255.0, 0.3)
		rule.custom_minimum_size = Vector2(0, 1)
		body.add_child(rule)
	var row := HBoxContainer.new()
	row.add_child(_label(title, 11, PINK, _font_head))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	if note != "":
		row.add_child(_label(note, 10, Color(INK, 0.5), _font))
	body.add_child(row)
	_grid = null


func _button(text: String) -> Button:
	if _grid == null:
		_grid = GridContainer.new()
		_grid.columns = _cols
		_grid.add_theme_constant_override("h_separation", 5)
		_grid.add_theme_constant_override("v_separation", 3)
		body.add_child(_grid)
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, 21)
	b.add_theme_font_override("font", _font)
	b.add_theme_font_size_override("font_size", 10)
	for st in ["font_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(st, INK)
	b.add_theme_color_override("font_hover_color", PINK_SOFT)
	b.add_theme_color_override("font_hover_pressed_color", PINK_SOFT)
	b.add_theme_stylebox_override("normal", _style(Color(1, 1, 1, 0.06), Color(INK, 0.3)))
	b.add_theme_stylebox_override("hover", _style(Color(1, 1, 1, 0.06), PINK))
	b.add_theme_stylebox_override("pressed", _style(Color(PINK, 0.16), PINK))
	b.add_theme_stylebox_override("hover_pressed", _style(Color(PINK, 0.22), PINK))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_grid.add_child(b)
	return b


static func _style(bg: Color, edge: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = edge
	s.set_border_width_all(1)
	s.content_margin_left = 4
	s.content_margin_right = 4
	return s


func toggle(text: String, get_fn: Callable, set_fn: Callable) -> Button:
	var b := _button(text)
	b.toggle_mode = true
	b.button_pressed = bool(get_fn.call())
	b.toggled.connect(func(on: bool) -> void:
		if on != bool(get_fn.call()):
			set_fn.call(on))
	toggles.append({ "button": b, "get": get_fn })
	actions[text] = b
	return b


func action(text: String, fn: Callable) -> Button:
	var b := _button(text)
	b.pressed.connect(fn)
	actions[text] = b
	return b


func press(text: String) -> bool:
	if not actions.has(text):
		return false
	var b: Button = actions[text]
	if b.toggle_mode:
		b.button_pressed = not b.button_pressed
	else:
		b.pressed.emit()
	return true


func live_action(text_fn: Callable, fn: Callable, key := "") -> Button:
	var b := _button(String(text_fn.call()))
	b.pressed.connect(fn)
	b.pressed.connect(refresh)
	labels.append({ "button": b, "text": text_fn })
	if key != "":
		actions[key] = b
	return b


func readout() -> Label:
	_grid = null
	perf_label = _label("", 10, Color(INK, 0.85), _font)
	body.add_child(perf_label)
	return perf_label


func open() -> void:
	visible = true
	refresh()


func close() -> void:
	visible = false


func refresh() -> void:
	for t: Dictionary in toggles:
		var b: Button = t.button
		b.set_pressed_no_signal(bool((t.get as Callable).call()))
	for l: Dictionary in labels:
		(l.button as Button).text = String((l.text as Callable).call())


func has_point(p: Vector2) -> bool:
	return visible and Rect2(box.position, box.size).has_point(p)
