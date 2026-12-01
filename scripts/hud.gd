class_name Hud
extends CanvasLayer
## Minimal HUD (web index.html styles): health and stamina bars, arrow count, the crosshair with
## spread brackets / lock pulse / reload ring, an aim vignette, popups and the key hint.

const INK := Color("#f1ead8")
const GOLD := Color("#ffcf7a")
const VIGNETTE := """
shader_type canvas_item;
uniform float amount = 0.0;
void fragment() {
	vec2 d = (UV - 0.5) * 2.0;
	float r = length(d);
	COLOR = vec4(0.0, 0.0, 0.0, clamp((r / 1.4142 - 0.45) / 0.55, 0.0, 1.0) * 0.55 * amount);
}
"""

var font: FontVariation
var font_bold: FontVariation
var canvas: Control
var vignette: ColorRect
var vignette_mat: ShaderMaterial
var hint: Label

# state for drawing
var pl: Player
var mouse := Vector2.ZERO
var cross_r := -1.0
var oor := false
var was_locked := false
var lock_t := 9.0
var t := 0.0
var pops: Array = []            # { text, t, big, color }


func _init() -> void:
	var sys := SystemFont.new()
	sys.font_names = PackedStringArray(["Menlo", "Monaco", "monospace"])
	font = FontVariation.new()
	font.base_font = sys
	font.spacing_glyph = 2
	var sysb := SystemFont.new()
	sysb.font_names = sys.font_names
	sysb.font_weight = 800
	font_bold = FontVariation.new()
	font_bold.base_font = sysb
	font_bold.spacing_glyph = 1

	vignette = ColorRect.new()
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vignette_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = VIGNETTE
	vignette_mat.shader = sh
	vignette.material = vignette_mat
	add_child(vignette)

	canvas = Control.new()
	canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.draw.connect(_draw_hud)
	add_child(canvas)

	hint = Label.new()
	hint.text = "WASD move · SHIFT sprint · LMB shoot · RMB aim · walk over arrows to pick them up"
	hint.add_theme_font_override("font", font)
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", Color(INK, 0.45))
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint.position.y -= 26
	add_child(hint)


func popup(text: String, big := true, color := Color("#ff3b2a")) -> void:
	pops.append({ "text": text, "t": 0.0, "big": big, "color": color })
	while pops.size() > 3:
		pops.pop_front()


func update(dt: float, player: Player, cam: Camera3D, aim_point: Vector3, mouse_pos: Vector2) -> void:
	t += dt
	pl = player
	mouse = mouse_pos
	lock_t += dt
	for i in range(pops.size() - 1, -1, -1):
		pops[i].t += dt
		if pops[i].t > 1.3:
			pops.remove_at(i)
	# brackets sit where the shot can land: the spread cone's width at the cursor, in pixels
	var d := maxf(2.5, Vector2(aim_point.x - pl.pos.x, aim_point.z - pl.pos.z).length())
	var s0 := cam.unproject_position(aim_point)
	var s1 := cam.unproject_position(aim_point + Vector3(d * tan(pl.spread), 0, 0))
	var e := pl.aim_ease
	var rt := minf(72.0, maxf(12.0 + 16.0 * (1.0 - e), s0.distance_to(s1)))
	cross_r = rt if cross_r < 0.0 else cross_r + (rt - cross_r) * 0.35
	oor = pl.alive and d > pl.shot_range
	var locked := pl.aim >= 1.0
	if locked and not was_locked:
		lock_t = 0.0
	was_locked = locked
	vignette_mat.set_shader_parameter("amount", 0.75 * e if pl.alive else 0.0)
	canvas.queue_redraw()


func _text(pos: Vector2, text: String, size: int, color: Color, bold := false, align := HORIZONTAL_ALIGNMENT_LEFT, outline := 0) -> void:
	var f: Font = font_bold if bold else font
	var w := -1.0
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		w = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		pos.x -= w * 0.5
	if outline > 0:
		canvas.draw_string_outline(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, Color(0, 0, 0, color.a))
	else:
		canvas.draw_string(f, pos + Vector2(0, 1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0, 0, 0, color.a * 0.9))
	canvas.draw_string(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _draw_hud() -> void:
	if not pl:
		return
	var c := canvas
	# health
	_text(Vector2(18, 16 + 11), "HUNTER", 11, Color(INK, 0.8))
	var hp_r := Rect2(18, 33, 220, 14)
	c.draw_rect(hp_r.grow(2), Color(INK, 0.6))
	c.draw_rect(hp_r, Color(0.1, 0.1, 0.1))
	var k := clampf(pl.hp / pl.max_hp, 0.0, 1.0)
	var n := 24
	for i in n:
		var a := float(i) / n
		if a >= k:
			break
		var w := minf(1.0 / n, k - a) * hp_r.size.x
		c.draw_rect(Rect2(hp_r.position.x + a * hp_r.size.x, hp_r.position.y, w + 0.5, hp_r.size.y), Color("#8a1010").lerp(Color("#d33a2a"), a))
	# stamina
	var st_a := 0.35 if pl.stamina >= 1.0 else 1.0
	var st_r := Rect2(18, 53, 220, 6)
	c.draw_rect(st_r.grow(1), Color(INK, 0.35 * st_a))
	c.draw_rect(st_r, Color(0, 0, 0, 0.45 * st_a))
	var st_col := Color("#d9c36a")
	if pl.exhausted:
		st_col = Color("#8a4a2a")
		st_col.a = 1.0 if fmod(t, 0.5) < 0.25 else 0.35
	st_col.a *= st_a
	c.draw_rect(Rect2(st_r.position, Vector2(st_r.size.x * pl.stamina, st_r.size.y)), st_col)
	# arrows
	var ammo_col := INK
	if pl.ammo == 0:
		ammo_col = Color("#ff5a44")
	elif pl.ammo <= 5:
		ammo_col = Color("#ffb347")
	_text(Vector2(18, 92), "ARROWS", 10, Color(INK, 0.65))
	_text(Vector2(80, 94), str(pl.ammo), 22, ammo_col, true)
	_text(Vector2(84 + font_bold.get_string_size(str(pl.ammo), HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x, 93), "/ %d" % int(pl.bow.quiver), 14, Color(INK, 0.55))
	# popups
	var vs := c.size
	for i in pops.size():
		var p: Dictionary = pops[i]
		var f := clampf(p.t / 0.15, 0.0, 1.0) * clampf((1.3 - p.t) / 0.4, 0.0, 1.0)
		var col: Color = p.color
		col.a = f
		_text(Vector2(vs.x * 0.5, vs.y * 0.28 + 36 * i - 18.0 * p.t), p.text, 30 if p.big else 18, col, true, HORIZONTAL_ALIGNMENT_CENTER, 4)
	_draw_cross()


func _draw_cross() -> void:
	var c := canvas
	var e := pl.aim_ease
	var locked := pl.aim >= 1.0
	var reloading := pl.cool > 0.0
	var alpha := 0.7 if reloading else 1.0
	var r := cross_r
	var m := mouse
	# hip: short brackets on the diagonals; aiming: they swing to the cardinals and lengthen into a ring
	var rot := PI / 4.0 * (1.0 - e)
	var half := deg_to_rad(12.0 + 31.0 * e)
	var col := Color("#8a8a8a") if reloading else Color("#ff9a4a") if oor else Color("#ffd36b") if locked else Color.WHITE
	col.a = alpha
	var sw := 2.0 + 1.2 * e
	for i in 4:
		var a := rot + i * PI / 2.0 - PI / 2.0
		_arc(m, r, a - half, a + half, sw + 2.0, Color(0, 0, 0, 0.35 * alpha), oor)
		_arc(m, r, a - half, a + half, sw, col, oor)
	# lock pulse
	if lock_t < 0.4:
		var k := lock_t / 0.4
		c.draw_arc(m, r * lerpf(0.7, 1.7, k), 0, TAU, 48, Color(1.0, 0.827, 0.42, 0.95 * (1.0 - k)), 2.0, true)
	# reload ring round the dot
	if reloading:
		c.draw_arc(m, 7, 0, TAU, 32, Color(1, 1, 1, 0.2), 2.0, true)
		c.draw_arc(m, 7, -PI / 2.0, -PI / 2.0 + TAU * pl.reload(), 32, Color("#bdbdbd"), 2.0, true)
	c.draw_circle(m, 2.2, Color("#8a8a8a") if reloading else col)
	if oor:
		_text(m + Vector2(0, r + 15), "OUT OF RANGE", 9, Color("#ff9a4a"), true, HORIZONTAL_ALIGNMENT_CENTER, 3)
	var at := "EMPTY" if pl.ammo == 0 else str(pl.ammo) if pl.ammo <= 5 else ""
	if at != "":
		_text(m + Vector2(0, r + (28 if oor else 16)), at, 10, Color("#ff5a44") if pl.ammo == 0 else GOLD, true, HORIZONTAL_ALIGNMENT_CENTER, 3)


## An arc, solid or dashed (3 px on, 4 px off like the web's stroke-dasharray).
func _arc(center: Vector2, r: float, a0: float, a1: float, width: float, col: Color, dashed: bool) -> void:
	if not dashed:
		canvas.draw_arc(center, r, a0, a1, 16, col, width, true)
		return
	var step_on := 3.0 / r
	var step := 7.0 / r
	var a := a0
	while a < a1:
		canvas.draw_arc(center, r, a, minf(a + step_on, a1), 3, col, width, true)
		a += step
