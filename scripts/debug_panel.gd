class_name DebugPanel
extends CanvasLayer
## The debug panel on ` (web debug.js look: dark box, dashed pink edge, two-column buttons). Generic:
## Game fills it with toggles (a getter and a setter), actions and a perf readout, so the panel knows
## nothing about the game. Play goes on while it's open; clicks on it don't reach the bow.

const PINK := Color("#ff6ad0")
const PINK_SOFT := Color("#ff9ae0")
const INK := Color("#f1ead8")
const WIDTH := 300.0

var box: Control                # the panel (dashed edge drawn by _edge)
var body: VBoxContainer
var perf_label: Label
var toggles: Array = []         # { button, get }
var labels: Array = []          # { button, text: Callable } (buttons whose text follows the game)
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
	body = VBoxContainer.new()
	body.position = Vector2(10, 8)
	body.custom_minimum_size = Vector2(WIDTH - 20, 0)
	body.add_theme_constant_override("separation", 3)   # 5 grew it past 800 px once the sight toggles came
	body.resized.connect(func() -> void: box.size = Vector2(WIDTH, body.size.y + 16))
	box.add_child(body)
	heading("DEBUG", "` / Esc close")


func _edge() -> void:
	var r := Rect2(Vector2.ZERO, box.size)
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


## A section title (pink, letter-spaced) with a dim note on the right; later buttons go under it,
## `columns` to a row.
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


## An on/off button: lit while get() is true; a click calls set(not get()).
func toggle(text: String, get_fn: Callable, set_fn: Callable) -> Button:
	var b := _button(text)
	b.toggle_mode = true
	b.button_pressed = bool(get_fn.call())
	b.toggled.connect(func(on: bool) -> void:
		if on != bool(get_fn.call()):
			set_fn.call(on))
	toggles.append({ "button": b, "get": get_fn })
	return b


func action(text: String, fn: Callable) -> Button:
	var b := _button(text)
	b.pressed.connect(fn)
	return b


## A button whose text follows the game (`text_fn` is asked again on refresh()); a click calls `fn`.
func live_action(text_fn: Callable, fn: Callable) -> Button:
	var b := _button(String(text_fn.call()))
	b.pressed.connect(fn)
	labels.append({ "button": b, "text": text_fn })
	return b


## A block of text under the last heading (the perf readout).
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


## Toggles and live labels follow the game (a key like X may have flipped one while the panel was shut).
func refresh() -> void:
	for t: Dictionary in toggles:
		var b: Button = t.button
		b.set_pressed_no_signal(bool((t.get as Callable).call()))
	for l: Dictionary in labels:
		(l.button as Button).text = String((l.text as Callable).call())


## Is the cursor over the panel (so a click there is the panel's, not the bow's)?
func has_point(p: Vector2) -> bool:
	return visible and Rect2(box.position, box.size).has_point(p)
