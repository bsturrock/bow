class_name Hud
extends CanvasLayer
## HUD (web index.html styles): health and stamina bars, points with +N pops, arrow count, weapon
## slots, the crosshair (bow: spread brackets / lock pulse / reload ring; machete: a dot that goes
## red when a swing would connect, ring tracking the swing), an aim vignette, the red hurt flash,
## popups, the key hint and the YOU DIED screen.

const INK := Color("#f1ead8")
const GOLD := Color("#ffcf7a")
const DIAL_R := 30.0            # the time-of-day dial's dome, px
const SKY_DAY := Color("#5f8fbf")
const SKY_DUSK := Color("#b8643c")
const SKY_NIGHT := Color("#141b30")
const MOON := Color("#e8ecf4")
const BENCH_PIC := 116.0        # the workbench panel's picture of the weapon, px square
const BENCH_ROW0 := 160.0       # its first stat row's text line, from the panel's top
const CARD := Vector2(210, 270)  # the shrine's cards, px
const CARD_GAP := 28.0
const HOLY := Color("#6ae8ff")   # the shrine's light
## a weapon's level as a colour: white at 1, green at 10, blue at 20, magenta at 30
const LEVEL_COLORS := [[1, Color("#f1ead8")], [10, Color("#6fd36b")], [20, Color("#5aa8ff")], [30, Color("#e05ae0")]]
const STARS := [Vector2(-0.62, -0.3), Vector2(-0.3, -0.72), Vector2(0.05, -0.42), Vector2(0.38, -0.78),
	Vector2(0.66, -0.36), Vector2(-0.12, -0.16), Vector2(0.3, -0.14)]   # on the dome, x its radius
const VIGNETTE := """
shader_type canvas_item;
uniform float amount = 0.0;
void fragment() {
	vec2 d = (UV - 0.5) * 2.0;
	float r = length(d);
	COLOR = vec4(0.0, 0.0, 0.0, clamp((r / 1.4142 - 0.45) / 0.55, 0.0, 1.0) * 0.55 * amount);
}
"""
# web #flash: radial gradient, clear inside 40%, rgba(140,0,0,.75) at the corners
const FLASH := """
shader_type canvas_item;
uniform float amount = 0.0;
void fragment() {
	float r = length((UV - 0.5) * 2.0) / 1.4142;
	COLOR = vec4(0.549, 0.0, 0.0, clamp((r - 0.4) / 0.6, 0.0, 1.0) * 0.75 * amount);
}
"""

var font: FontVariation
var font_bold: FontVariation
var font_title: FontVariation    # wide-spaced, for YOU DIED
var font_wave: SystemFont        # the wave number (web: Georgia, heavy)
var font_sub: FontVariation      # letter-spaced small caps line under it
var canvas: Control
var vignette: ColorRect
var vignette_mat: ShaderMaterial
var flash_mat: ShaderMaterial
var hint: Label
var blackout: ColorRect
var dark := 0.0                  # the screen going black (down or up the cellar stairs)

var pl: Player
var mouse := Vector2.ZERO
var cross_r := -1.0
var oor := false
var was_locked := false
var lock_t := 9.0
var t := 0.0
var pops: Array = []            # { text, t, big, color }
var points := 0
var wave := 0                   # round number (0 before the first)
var wave_sub := ""
var pt_pops: Array = []         # { n, t }
var slots: Array = []           # weapon names, slot 1 first
var slot := 0
var melee_hot := false
var flash_t := 9.0
var dead_t := -1.0              # seconds since the hunter died (-1 alive)
var dead_stats := ""
var prompt := ""                # E and what it does here (a gate and its cost)
var dial := 0.0                 # where the sun/moon wheel should stand (Daylight.wheel), eased into _dial
var sky_t := 1.0                # the light (Daylight.t): 1 day, 0 night
var phase := ""                 # DAY, DUSK, NIGHT or DAWN, under the dial
var bench := {}                 # the workbench's panel while it's open (Game._bench_panel), {} shut
var keys := {}                  # the organ's keyboard while it's open (Game: { lit: [0..1 per key], notes }), {} shut
var boss := {}                  # a boss fighting (Game: { name, k: health 0..1, fed: the pylons feed him })
var chart := {}                 # Anselm's chart of the mere, up on screen (LakeChart.plan), {} put down
var safe := {}                  # the safe's dials while he's at them ({ dials, sel }), {} not
var clue := {}                  # a sign looked at (Game: { sym, n (notches, 0 none), t }): shown a while, large
var _weapon_vp: SubViewport
var _weapon_spin: Node3D
var _dial := 0.0
var prompt_ok := true           # the points cover it
var subtitle := ""              # what's being said now (Dialogue.sub), bottom centre
var subtitle_who := ""
var _sub_text := ""             # the last said, kept while it fades
var _sub_who := ""
var _sub_a := 0.0
var buffs: Array = []           # the buffs he holds (Player.buffs), as glyphs right of the health bar
var buff_cool := {}             # buff id -> 0..1 back (Heaven's Wrath's wait): its tile fills up as it comes
var inventory: Array = []       # what he carries: { name, color } (Game._inventory); the lantern isn't one, it's his
var meter := -1.0               # the organ's charge while he cranks it, 0..1 (-1: none)
var bow_title := ""             # the bow's name, from its powers (BowNames), over the weapon slots
var bow_title_color := GOLD
var roll := {}                  # what the Odditron gives the bow: { text, color, settled, desc } (Odditron.showing)
var cards: Array = []           # the shrine's cards while he's before it (Shrine.cards), [] none
var cards_choosing := false     # they've landed: 1 / 2 or a click picks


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
	font_title = FontVariation.new()
	font_title.base_font = sysb
	font_title.spacing_glyph = 12
	font_wave = SystemFont.new()
	font_wave.font_names = PackedStringArray(["Georgia", "Times New Roman", "serif"])
	font_wave.font_weight = 900
	font_sub = FontVariation.new()
	font_sub.base_font = sys
	font_sub.spacing_glyph = 3

	vignette = ColorRect.new()
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vignette_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = VIGNETTE
	vignette_mat.shader = sh
	vignette.material = vignette_mat
	add_child(vignette)
	var flash := ColorRect.new()
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash_mat = ShaderMaterial.new()
	var fsh := Shader.new()
	fsh.code = FLASH
	flash_mat.shader = fsh
	flash.material = flash_mat
	add_child(flash)
	blackout = ColorRect.new()
	blackout.set_anchors_preset(Control.PRESET_FULL_RECT)
	blackout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	blackout.color = Color(0, 0, 0, 0)
	add_child(blackout)

	canvas = Control.new()
	canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.draw.connect(_draw_hud)
	add_child(canvas)

	hint = Label.new()
	hint.text = "WASD move · SHIFT sprint · LMB shoot / swing · RMB aim · 1 / 2 / Q / wheel switch · walk over arrows to pick them up · E open a gate · ` debug"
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


## +N beside the points (web.ptpop).
func add_points(n: int) -> void:
	pt_pops.append({ "n": n, "t": 0.0 })
	while pt_pops.size() > 5:
		pt_pops.pop_front()


## The red edge flash when the hunter takes a hit: full for 0.14 s, then a 0.25 s fade.
func flash() -> void:
	flash_t = 0.0


func update(dt: float, player: Player, cam: Camera3D, aim_point: Vector3, mouse_pos: Vector2) -> void:
	t += dt
	pl = player
	mouse = mouse_pos
	blackout.color.a = dark
	lock_t += dt
	flash_t += dt
	if subtitle != "":
		_sub_text = subtitle
		_sub_who = subtitle_who
	_sub_a = move_toward(_sub_a, 1.0 if subtitle != "" else 0.0, dt * 6.0)
	_dial += wrapf(dial - _dial, -PI, PI) * minf(1.0, dt * 2.5)
	if _weapon_vp:
		_weapon_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if not bench.is_empty() else SubViewport.UPDATE_DISABLED
		_weapon_spin.rotate_y(dt * 0.9)
	flash_mat.set_shader_parameter("amount", 1.0 if flash_t < 0.14 else clampf(1.0 - (flash_t - 0.14) / 0.25, 0.0, 1.0))
	if not pl.alive:
		dead_t = 0.0 if dead_t < 0.0 else dead_t + dt
	else:
		dead_t = -1.0
	for i in range(pops.size() - 1, -1, -1):
		pops[i].t += dt
		if pops[i].t > 1.3:
			pops.remove_at(i)
	for i in range(pt_pops.size() - 1, -1, -1):
		pt_pops[i].t += dt
		if pt_pops[i].t > 0.9:
			pt_pops.remove_at(i)
	# brackets sit where the shot can land: the spread cone's width at the cursor, in pixels
	var d := maxf(2.5, Vector2(aim_point.x - pl.pos.x, aim_point.z - pl.pos.z).length())
	var s0 := cam.unproject_position(aim_point)
	var s1 := cam.unproject_position(aim_point + Vector3(d * tan(pl.spread), 0, 0))
	var rt := minf(72.0, maxf(28.0, s0.distance_to(s1)))   # the hip's: aiming doesn't tighten it
	cross_r = rt if cross_r < 0.0 else cross_r + (rt - cross_r) * 0.35
	oor = pl.alive and d > pl.shot_range
	vignette_mat.set_shader_parameter("amount", 0.0)
	canvas.queue_redraw()


func _text(pos: Vector2, text: String, size: int, color: Color, bold := false, align := HORIZONTAL_ALIGNMENT_LEFT, outline := 0) -> void:
	var f: Font = font_bold if bold else font
	var w := -1.0
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		w = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		pos.x -= w * 0.5
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		pos.x -= f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	if outline > 0:
		canvas.draw_string_outline(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, Color(0, 0, 0, color.a))
	else:
		canvas.draw_string(f, pos + Vector2(0, 1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0, 0, 0, color.a * 0.9))
	canvas.draw_string(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _draw_hud() -> void:
	if not pl:
		return
	var c := canvas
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
	var pts := str(points)
	_text(Vector2(18, 92), pts, 30, GOLD, true, HORIZONTAL_ALIGNMENT_LEFT, 4)
	var px := 18.0 + font_bold.get_string_size(pts, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x + 10.0
	for pp in pt_pops:
		var kp: float = pp.t / 0.9
		var a := clampf(kp / 0.15, 0.0, 1.0) * (1.0 - kp)
		_text(Vector2(px, 80 + 6 - 32.0 * kp), "+%d" % pp.n, 15, Color(1.0, 0.902, 0.659, a), true, HORIZONTAL_ALIGNMENT_LEFT, 3)
	var ammo_col := INK
	if pl.ammo == 0:
		ammo_col = Color("#ff5a44")
	elif pl.ammo <= 5:
		ammo_col = Color("#ffb347")
	var bat := Bow.on_cells(pl.bow)
	if bat != "" and pl.weapon == "bow":
		var rc := Color(String(Bow.PERKS[bat].color))
		_text(Vector2(18, 120), "RIFT" if bat == "rift" else "GRAV", 10, Color(rc, 0.85))
		for cell in Bow.CELLS:
			var f := clampf(pl.cells - cell, 0.0, 1.0)
			var r := Rect2(Vector2(58 + cell * 15, 108), Vector2(11, 16))
			c.draw_rect(r, Color(0, 0, 0, 0.45))
			if f > 0.0:
				var full := f >= 1.0
				c.draw_rect(Rect2(r.position + Vector2(0, r.size.y * (1.0 - f)), Vector2(r.size.x, r.size.y * f)),
					Color(rc.lightened(0.25) if full else rc, 1.0 if full else 0.55))
			c.draw_rect(r, Color(rc, 0.6), false, 1.0)
	else:
		_text(Vector2(18, 120), "ARROWS", 10, Color(INK, 0.65))
		_text(Vector2(80, 122), str(pl.ammo), 22, ammo_col, true)
		_text(Vector2(84 + font_bold.get_string_size(str(pl.ammo), HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x, 121), "/ %d" % int(pl.bow.quiver), 14, Color(INK, 0.55))
	var vs0 := c.size
	if wave > 0:
		var wn := str(wave)
		var ww := font_wave.get_string_size(wn, HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x
		var wp := Vector2(vs0.x * 0.5 - ww * 0.5, 12 + 40)
		c.draw_string(font_wave, wp + Vector2(0, 3), wn, HORIZONTAL_ALIGNMENT_LEFT, -1, 46, Color.BLACK)
		c.draw_string(font_wave, wp, wn, HORIZONTAL_ALIGNMENT_LEFT, -1, 46, Color("#b3170f"))
	if wave_sub != "":
		var sw := font_sub.get_string_size(wave_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var sp := Vector2(vs0.x * 0.5 - sw * 0.5, (12 + 46 + 4 + 10) if wave > 0 else 24)
		c.draw_string(font_sub, sp + Vector2(0, 1), wave_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0, 0, 0, 0.8))
		c.draw_string(font_sub, sp, wave_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(INK, 0.75))
	_draw_dial(vs0)
	if not boss.is_empty():
		_draw_boss(vs0)
	_draw_buffs()
	if not bench.is_empty():
		_draw_bench(vs0)
	if not keys.is_empty():
		_draw_keys(vs0)
	if not clue.is_empty():
		_draw_clue(vs0)
	if not safe.is_empty():
		_draw_safe(vs0)
	if not chart.is_empty():
		c.draw_rect(Rect2(Vector2.ZERO, vs0), Color(0, 0, 0, 0.6))
		LakeChart.draw(c, _chart_rect(vs0), chart)
	if not cards.is_empty():
		_draw_cards(vs0)
	if bow_title != "":
		_text(Vector2(18, vs0.y - 38 - 34), bow_title.to_upper(), 12, Color(bow_title_color, 0.75 + 0.25 * sin(t * 2.0)), true, HORIZONTAL_ALIGNMENT_LEFT, 3)
	for i in slots.size():
		var r := Rect2(16 + i * 92, vs0.y - 38 - 26, 86, 26)
		var on := i == slot
		c.draw_rect(r, Color(0.157, 0.11, 0.055, 0.6) if on else Color(0, 0, 0, 0.45))
		c.draw_rect(r, GOLD if on else Color(INK, 0.18), false, 1.0)
		_text(r.position + Vector2(7, 14), str(i + 1), 10, Color(INK, 0.7))
		_text(r.position + Vector2(22, 17), str(slots[i]), 11, INK if on else Color(INK, 0.55))
	if _sub_a > 0.01 and _sub_text != "":
		var sy := vs0.y - 108.0
		var tw := font.get_string_size(_sub_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		c.draw_rect(Rect2(vs0.x * 0.5 - tw * 0.5 - 16.0, sy - 36.0, tw + 32.0, 48.0), Color(0, 0, 0, 0.5 * _sub_a))
		var wn := _sub_who.to_upper()
		var ww := font_sub.get_string_size(wn, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		c.draw_string(font_sub, Vector2(vs0.x * 0.5 - ww * 0.5, sy - 19.0), wn, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(GOLD, 0.9 * _sub_a))
		_text(Vector2(vs0.x * 0.5, sy + 2.0), _sub_text, 18, Color(INK, _sub_a), false, HORIZONTAL_ALIGNMENT_CENTER, 3)
	var vs := c.size
	for i in pops.size():
		var p: Dictionary = pops[i]
		var f := clampf(p.t / 0.15, 0.0, 1.0) * clampf((1.3 - p.t) / 0.4, 0.0, 1.0)
		var col: Color = p.color
		col.a = f
		_text(Vector2(vs.x * 0.5, vs.y * 0.28 + 36 * i - 18.0 * p.t), p.text, 30 if p.big else 18, col, true, HORIZONTAL_ALIGNMENT_CENTER, 4)
	if prompt != "" and dead_t < 0.0:
		_text(Vector2(vs.x * 0.5, vs.y - 70), prompt, 18, GOLD if prompt_ok else Color("#c96a4a"), true, HORIZONTAL_ALIGNMENT_CENTER, 4)
	if meter >= 0.0 and dead_t < 0.0:
		var w := 240.0
		var r := Rect2(vs.x * 0.5 - w * 0.5, vs.y - 104, w, 10)
		c.draw_rect(r, Color(0, 0, 0, 0.55))
		c.draw_rect(Rect2(r.position, Vector2(w * meter, r.size.y)), Color(HOLY, 0.65 + 0.35 * sin(t * 8.0) * meter))
		c.draw_rect(r, Color(INK, 0.35), false, 1.0)
	if not roll.is_empty() and dead_t < 0.0:
		var col: Color = roll.color
		var big := 34 if roll.settled else 26
		_text(Vector2(vs.x * 0.5, vs.y * 0.2), String(roll.text), big, Color(col, 1.0 if roll.settled else 0.75), true, HORIZONTAL_ALIGNMENT_CENTER, 5)
		if String(roll.desc) != "":
			_text(Vector2(vs.x * 0.5, vs.y * 0.2 + 30), String(roll.desc), 15, Color(INK, 0.9), false, HORIZONTAL_ALIGNMENT_CENTER, 3)
		if String(roll.get("name", "")) != "":
			_text(Vector2(vs.x * 0.5, vs.y * 0.2 + 62), "—  %s  —" % String(roll.name).to_upper(), 20, GOLD, true, HORIZONTAL_ALIGNMENT_CENTER, 4)
	if dead_t >= 1.6:
		_draw_dead(vs)
		return
	if pl.alive and bench.is_empty() and cards.is_empty() and chart.is_empty() and safe.is_empty():   # at the workbench or the shrine the mouse is a pointer
		_draw_cross()


## web #dead overlay: dim the world, YOU DIED, the run's stats, how to go again. The time of day, top right:
## a dome of sky over the horizon with the sun and the moon on a wheel behind it that turns once a day and a
## night (Daylight.wheel: the sun crosses over the day's waves, the moon over the night's), the sky's colour
## following the light, stars at night.
func _draw_dial(vs: Vector2) -> void:
	var c := canvas
	var o := Vector2(vs.x - 24.0 - DIAL_R, 16.0 + DIAL_R)
	var sky := SKY_NIGHT.lerp(SKY_DUSK, sky_t * 2.0) if sky_t < 0.5 else SKY_DUSK.lerp(SKY_DAY, (sky_t - 0.5) * 2.0)
	var dome := PackedVector2Array()
	for i in 33:
		dome.append(o + Vector2.from_angle(PI + PI * i / 32.0) * DIAL_R)
	c.draw_colored_polygon(dome, sky)
	var stars := clampf(1.0 - sky_t * 2.0, 0.0, 1.0)
	for st: Vector2 in STARS:
		if stars > 0.0:
			c.draw_circle(o + st * DIAL_R, 1.0, Color(INK, 0.75 * stars), true, -1.0, true)
	var up := Vector2(-cos(_dial), -sin(_dial)) * DIAL_R * 0.6
	var sun := o + up
	for i in 8:
		var a := TAU * i / 8.0 + t * 0.25
		var p0 := sun + Vector2.from_angle(a) * 9.5
		var p1 := sun + Vector2.from_angle(a) * 12.5
		if p0.y < o.y and p1.y < o.y:
			c.draw_line(p0, p1, GOLD, 1.5, true)
	_disc(sun, 7.0, o.y, GOLD)
	var moon := o - up
	_disc(moon, 6.5, o.y, MOON)
	_disc(moon + Vector2(3.4, -2.2), 5.4, o.y, sky)
	c.draw_line(o - Vector2(DIAL_R + 7.0, 0), o + Vector2(DIAL_R + 7.0, 0), Color(INK, 0.7), 1.5, true)
	c.draw_arc(o, DIAL_R, PI, TAU, 33, Color(INK, 0.5), 1.0, true)
	if phase != "":
		var w := font_sub.get_string_size(phase, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var tp := Vector2(o.x - w * 0.5, o.y + 15.0)
		c.draw_string(font_sub, tp + Vector2(0, 1), phase, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0, 0, 0, 0.8))
		c.draw_string(font_sub, tp, phase, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(INK, 0.75))


## The workbench's panel, right of centre: the weapon's picture, its name and level (coloured by the level:
## LEVEL_COLORS), what the next upgrade costs against his points, and each stat with its key, its ranks as
## pips and what the next rank does. The mouse picks a row (bench_row_at); hovering one lights it.
func _draw_bench(vs: Vector2) -> void:
	var c := canvas
	var box := _bench_box(vs)
	var o := box.position
	var w := box.size.x
	var rows: Array = bench.get("rows", [])
	var bow: bool = bench.weapon == "bow"
	var hover := bench_row_at(mouse)
	c.draw_rect(box, Color(0.06, 0.05, 0.04, 0.88))
	c.draw_rect(box, Color(GOLD, 0.5), false, 1.0)
	var pic := Rect2(o + Vector2(14, 14), Vector2(BENCH_PIC, BENCH_PIC))
	c.draw_rect(pic, Color(0, 0, 0, 0.35))
	c.draw_rect(pic, Color(INK, 0.15), false, 1.0)
	if bow and _weapon_vp:
		c.draw_texture_rect(_weapon_vp.get_texture(), pic, false)
	var lv := int(bench.get("level", 0))
	var col := level_color(lv)
	var tx := pic.end.x + 16.0
	c.draw_string(font_sub, Vector2(o.x + w - 16 - font_sub.get_string_size("WORKBENCH", HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x, o.y + 26),
		"WORKBENCH", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(GOLD, 0.8))
	_text(Vector2(tx, o.y + 50), String(bench.get("name", "")).to_upper(), 24, col, true)
	if not bow:
		_text(Vector2(tx, o.y + 84), "Can't be upgraded yet.", 15, Color(INK, 0.8))
		return
	_text(Vector2(tx, o.y + 80), "LEVEL %d" % lv, 17, col, true)
	_text(Vector2(tx + font_bold.get_string_size("LEVEL %d" % lv, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 8, o.y + 80),
		"/ %d" % int(bench.max), 13, Color(INK, 0.45))
	var cost := int(bench.cost)
	var can := cost > 0 and int(bench.points) >= cost
	var price := "MAXED OUT" if cost == 0 else "NEXT UPGRADE   %d" % cost
	_text(Vector2(tx, o.y + 114), price, 14, GOLD if can or cost == 0 else Color("#c96a4a"), true)
	_text(Vector2(o.x + w - 16, o.y + 114), "POINTS   %d" % int(bench.points), 13, Color(INK, 0.7), false, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in rows.size():
		var r: Dictionary = rows[i]
		var y := o.y + BENCH_ROW0 + i * 34.0
		var maxed := int(r.rank) >= Bow.MAX_RANK
		if i == hover and not maxed:
			c.draw_rect(_bench_row(box, i), Color(GOLD, 0.12))
			c.draw_rect(_bench_row(box, i), Color(GOLD, 0.5), false, 1.0)
		c.draw_rect(Rect2(o.x + 14, y - 15, 22, 20), Color(INK, 0.12 if maxed else 0.22))
		_text(Vector2(o.x + 25, y), str(i + 1), 13, Color(INK, 0.5 if maxed else 1.0), true, HORIZONTAL_ALIGNMENT_CENTER)
		_text(Vector2(o.x + 46, y), String(r.name).to_upper(), 14, Color(INK, 0.6 if maxed else 1.0), true)
		for k in Bow.MAX_RANK:
			c.draw_rect(Rect2(o.x + 166 + k * 13, y - 11, 9, 9), GOLD if k < int(r.rank) else Color(INK, 0.18))
		_text(Vector2(o.x + 258, y), String(r.desc), 11, Color(INK, 0.45 if maxed else 0.75))


## The buffs he holds, right of the health bar: each its glyph in its colour on a dark tile; and the shrine's
## cell while he carries it, under the arrows.
func _draw_buffs() -> void:
	var c := canvas
	for i in buffs.size():
		var id: String = buffs[i]
		var r := Rect2(252 + i * 27, 28, 23, 23)
		c.draw_rect(r, Color(0, 0, 0, 0.5))
		var col := Color(String(Buffs.LIST[id].color))
		var back: float = clampf(float(buff_cool.get(id, 1.0)), 0.0, 1.0)
		if back < 1.0:
			c.draw_rect(Rect2(r.position + Vector2(0, r.size.y * (1.0 - back)), Vector2(r.size.x, r.size.y * back)), Color(col, 0.22))
			col = Color(col, 0.4)
		c.draw_rect(r, Color(col, 0.55), false, 1.0)
		Glyphs.draw(c, id, r.get_center(), 8.0, col, 1.4, 0.6 if back >= 1.0 else 0.0)
	_draw_inventory()


## What he's carrying, always up under the arrows: a small header and a row for each thing, a swatch in its
## colour; "nothing" when his hands are empty.
## The boss's name and his health across the top, under the wave: cyan-edged while the pylons feed him (he feels
## nothing), red while he's in pain.
func _draw_boss(vs: Vector2) -> void:
	var c := canvas
	var w := minf(460.0, vs.x * 0.5)
	var r := Rect2(vs.x * 0.5 - w * 0.5, 96, w, 9)
	var fed: bool = boss.get("fed", false)
	_text(Vector2(vs.x * 0.5, r.position.y - 6), String(boss.name), 12, Color(INK, 0.9), true, HORIZONTAL_ALIGNMENT_CENTER, 3)
	c.draw_rect(r.grow(2), Color(0, 0, 0, 0.6))
	c.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(float(boss.k), 0.0, 1.0), r.size.y)), Color("#8a1a14") if fed else Color("#e0303a"))
	c.draw_rect(r.grow(2), HOLY if fed else Color("#ff8a7a"), false, 1.5)
	if fed:
		_text(Vector2(vs.x * 0.5, r.end.y + 14), "THE PYLONS FEED HIM", 10, Color(HOLY, 0.8), false, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_inventory() -> void:
	var c := canvas
	var y := 146.0
	var rows := maxi(1, inventory.size())
	c.draw_rect(Rect2(12, y - 14, 160, 28 + rows * 18), Color(0, 0, 0, 0.32))
	_text(Vector2(18, y), "CARRYING", 10, Color(INK, 0.65))
	c.draw_line(Vector2(18, y + 4), Vector2(150, y + 4), Color(INK, 0.18), 1.0)
	y += 20.0
	if inventory.is_empty():
		_text(Vector2(18, y), "nothing", 11, Color(INK, 0.4))
		return
	for it: Dictionary in inventory:
		var col: Color = it.get("color", INK)
		var r := Rect2(18, y - 9, 10, 10)
		c.draw_rect(r, Color(col, 0.35))
		c.draw_rect(r, Color(col, 0.9), false, 1.0)
		_text(Vector2(34, y), String(it.name), 11, Color(INK, 0.92))
		y += 18.0


## The shrine's two cards, in the middle of the screen: while they cycle, a pale glyph flickering; landed,
## the buff's glyph in its colour, its name and what it does, and its key. The one he picks glows; the
## other fades. The mouse picks one too (card_at).
func _draw_cards(vs: Vector2) -> void:
	var c := canvas
	var title := "CHOOSE HIS GIFT" if cards_choosing else "HE JUDGES YOU"
	if cards.any(func(cd: Dictionary) -> bool: return cd.picked):
		title = "IT IS GIVEN"
	var tw := font_sub.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	var top := _card_rect(vs, 0).position.y
	c.draw_string(font_sub, Vector2(vs.x * 0.5 - tw * 0.5, top - 18) + Vector2(0, 2), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0, 0, 0, 0.8))
	c.draw_string(font_sub, Vector2(vs.x * 0.5 - tw * 0.5, top - 18), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, HOLY)
	var hover := card_at(mouse) if cards_choosing else -1
	var any_picked := cards.any(func(cd: Dictionary) -> bool: return cd.picked)
	for i in cards.size():
		var cd: Dictionary = cards[i]
		var r := _card_rect(vs, i)
		var id: String = cd.id
		var settled: bool = cd.settled
		var col := Color(String(Buffs.LIST[id].color)) if settled else Color("#cfefff")
		var fade := 0.35 if any_picked and not cd.picked else 1.0
		c.draw_rect(r, Color(0.03, 0.05, 0.06, 0.9 * fade))
		var edge := col if settled else HOLY
		if cd.picked or i == hover:
			c.draw_rect(r.grow(3), Color(edge, 0.25))
		c.draw_rect(r, Color(edge, (0.9 if settled else 0.4 + 0.3 * randf()) * fade), false, 2.0 if settled else 1.0)
		var gc := r.position + Vector2(r.size.x * 0.5, 96)
		var flick := 1.0 if settled else 0.55 + 0.45 * randf()
		Glyphs.draw(c, id, gc, 52.0, Color(col, flick * fade), 3.0 if settled else 2.0, (1.6 if cd.picked else 1.0) * fade)
		_text(Vector2(r.position.x + 16, r.position.y + 24), str(i + 1), 14, Color(INK, (0.8 if cards_choosing else 0.3) * fade), true)
		if settled:
			var nm := String(Buffs.LIST[id].name).to_upper()
			_text(Vector2(gc.x, r.position.y + 186), nm, 16, Color(col, fade), true, HORIZONTAL_ALIGNMENT_CENTER, 3)
			c.draw_multiline_string(font, Vector2(r.position.x + 14, r.position.y + 212), String(Buffs.LIST[id].desc),
				HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 28, 12, 3, Color(INK, 0.8 * fade))
	if cards_choosing:
		_text(Vector2(vs.x * 0.5, _card_rect(vs, 0).end.y + 30), "CLICK OR 1 - %d   CHOOSE" % cards.size(), 14, GOLD, true, HORIZONTAL_ALIGNMENT_CENTER, 3)


func _card_rect(vs: Vector2, i: int) -> Rect2:
	var n := cards.size()
	var w := n * CARD.x + (n - 1) * CARD_GAP
	return Rect2(Vector2(vs.x * 0.5 - w * 0.5 + i * (CARD.x + CARD_GAP), vs.y * 0.42 - CARD.y * 0.5), CARD)


## The card under a screen point while they're up, -1 if none.
func card_at(p: Vector2) -> int:
	for i in cards.size():
		if _card_rect(canvas.size, i).has_point(p):
			return i
	return -1


## A weapon's level as a colour: white at level 1, green at 10, blue at 20, magenta at 30 (gold is kept
## for the powers, later).
static func level_color(lv: int) -> Color:
	for i in range(LEVEL_COLORS.size() - 1):
		var a: Array = LEVEL_COLORS[i]
		var b: Array = LEVEL_COLORS[i + 1]
		if lv <= int(b[0]):
			return (a[1] as Color).lerp(b[1] as Color, clampf(float(lv - int(a[0])) / float(int(b[0]) - int(a[0])), 0.0, 1.0))
	return LEVEL_COLORS.back()[1]


## Where the workbench's panel sits: right of centre, its header and its rows. The organ's keyboard, low in
## the middle: over each of its six keys the pipe it sounds, long to short as in the windows' glass, so a
## window's gold pipe is a key; a key lights, and its pipe with it, as it's played. 1-6 or a click plays; it
## shuts if he's hit or steps away (Game).
const KEY_W := 46.0
const KEY_H := 92.0

func _keys_box(vs: Vector2) -> Rect2:
	var n := int(keys.get("notes", 6))
	var w := n * KEY_W + 40.0
	var h := KEY_H + 150.0
	return Rect2(vs.x * 0.5 - w * 0.5, vs.y - h - 110.0, w, h)


func _key_rect(box: Rect2, i: int) -> Rect2:
	return Rect2(box.position.x + 20.0 + i * KEY_W + 2.0, box.end.y - KEY_H - 16.0, KEY_W - 4.0, KEY_H)


func key_at(p: Vector2) -> int:
	if keys.is_empty():
		return -1
	var box := _keys_box(canvas.size)
	for i in int(keys.get("notes", 6)):
		if _key_rect(box, i).has_point(p):
			return i
	return -1


func _draw_keys(vs: Vector2) -> void:
	var c := canvas
	var box := _keys_box(vs)
	var n := int(keys.get("notes", 6))
	var lit: Array = keys.get("lit", [])
	c.draw_rect(box, Color(0.06, 0.05, 0.04, 0.88))
	c.draw_rect(box, Color(HOLY, 0.45), false, 1.0)
	var title := "THE ORGAN"
	c.draw_string(font_sub, Vector2(box.position.x + box.size.x * 0.5 - font_sub.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x * 0.5,
		box.position.y + 20), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(HOLY, 0.8))
	var hover := key_at(mouse)
	for i in n:
		var k := float(lit[i]) if i < lit.size() else 0.0
		var kr := _key_rect(box, i)
		var ph := lerpf(96.0, 34.0, float(i) / maxf(1.0, n - 1.0))
		var foot := kr.position.y - 12.0
		var pr := Rect2(kr.get_center().x - 8.0, foot - ph, 16.0, ph)
		var pc := Color("#8a96a0").lerp(GOLD, k)
		c.draw_rect(pr, pc)
		c.draw_rect(Rect2(pr.position.x + 3, foot - 14, 10, 4), Color(0, 0, 0, 0.6))
		c.draw_rect(Rect2(pr.position.x - 2, foot - 2, 20, 4), Color("#5a4a30"))
		if k > 0.0:
			c.draw_rect(pr.grow(3.0 * k), Color(GOLD, 0.25 * k), false, 3.0)
		var down := kr
		down.position.y += 4.0 * k
		c.draw_rect(down, Color("#e8dfc6").lerp(Color("#fff2c0"), k))
		if i == hover:
			c.draw_rect(down, Color(GOLD, 0.6), false, 2.0)
		c.draw_rect(Rect2(down.position.x, down.end.y - 6, down.size.x, 6), Color(0, 0, 0, 0.18))
		_text(Vector2(down.get_center().x, down.end.y - 14), str(i + 1), 14, Color("#2a1e14"), true, HORIZONTAL_ALIGNMENT_CENTER)


## Where the chart goes on screen: as big as fits, above the prompt.
static func _chart_rect(vs: Vector2) -> Rect2:
	return Rect2(Vector2(vs.x * 0.04, vs.y * 0.025), Vector2(vs.x * 0.92, vs.y * 0.76))   # (clear of the subtitles)


## The safe's door close up: three dials side by side, each its figure large in a window over a strip of the
## figures either side running past, the one in hand ringed in gold.
func _draw_safe(vs: Vector2) -> void:
	var c := canvas
	var box := _safe_box(vs)
	c.draw_rect(box.grow(4), Color(0, 0, 0, 0.5))
	c.draw_rect(box, Color("#25272c"))
	c.draw_rect(box.grow(-8), Color("#8a6a2a"), false, 1.5)
	_text(Vector2(box.get_center().x, box.position.y + 30), "ANSELM'S SAFE", 13, Color(INK, 0.7), true, HORIZONTAL_ALIGNMENT_CENTER)
	var dials: Array = safe.get("dials", [0, 0, 0])
	for i in 3:
		var r := _safe_dial(box, i)
		var on := i == int(safe.get("sel", 0))
		var ctr := r.get_center()
		var rad := r.size.x * 0.5
		c.draw_circle(ctr, rad, Color("#1a1b1f"))
		c.draw_arc(ctr, rad, 0, TAU, 48, Color("#b8943a"), 3.0, true)
		for k in 50:   # its graduations, turned with the figure
			var a := TAU * (k * 2.0 - float(dials[i])) / 100.0 - PI / 2.0
			var d := Vector2.from_angle(a)
			c.draw_line(ctr + d * rad * (0.8 if k % 5 == 0 else 0.88), ctr + d * rad * 0.95, Color(INK, 0.55), 1.2, true)
		c.draw_line(ctr + Vector2(0, -rad - 10), ctr + Vector2(0, -rad + 4), Color("#e8d8a0"), 3.0)   # the index mark
		var n := "%02d" % int(dials[i])
		_text(ctr + Vector2(0, 12), n, 34, GOLD if on else INK, true, HORIZONTAL_ALIGNMENT_CENTER)
		_text(ctr + Vector2(0, -rad * 0.45), "%02d" % posmod(int(dials[i]) + 1, 100), 12, Color(INK, 0.35), false, HORIZONTAL_ALIGNMENT_CENTER)
		_text(ctr + Vector2(0, rad * 0.62), "%02d" % posmod(int(dials[i]) - 1, 100), 12, Color(INK, 0.35), false, HORIZONTAL_ALIGNMENT_CENTER)
		if on:
			c.draw_arc(ctr, rad + 8, 0, TAU, 48, GOLD, 2.0, true)


func _safe_box(vs: Vector2) -> Rect2:
	return Rect2(vs.x * 0.5 - 250, vs.y * 0.42 - 130, 500, 260)


static func _safe_dial(box: Rect2, i: int) -> Rect2:
	var d := 120.0
	var x := box.get_center().x + (i - 1) * 150.0 - d * 0.5
	return Rect2(x, box.position.y + 70, d, d)


## The dial under a screen point while the safe's up, -1 if none.
func safe_dial_at(p: Vector2) -> int:
	if safe.is_empty():
		return -1
	var box := _safe_box(canvas.size)
	for i in 3:
		if _safe_dial(box, i).grow(10).has_point(p):
			return i
	return -1


## A sign looked at (a coffin's, MonkLock): large, any notches beside it, fading after a few seconds.
func _draw_clue(vs: Vector2) -> void:
	clue.t = float(clue.get("t", 0.0)) + get_process_delta_time()
	var a := clampf(4.5 - float(clue.t), 0.0, 1.0)
	if a <= 0.0:
		clue = {}
		return
	var c := canvas
	var ctr := Vector2(vs.x * 0.5, vs.y * 0.38)
	c.draw_rect(Rect2(ctr - Vector2(130, 90), Vector2(260, 180)), Color(0.06, 0.05, 0.04, 0.8 * a))
	var col := Color("#d8cfb8", a)
	Glyphs.draw(c, String(clue.sym), ctr - Vector2(30 if int(clue.n) > 0 else 0, 0), 56.0, col, 3.0)
	for j in int(clue.n):
		var x := ctr.x + 52.0 + j * 14.0
		c.draw_line(Vector2(x, ctr.y - 28), Vector2(x, ctr.y + 28), col, 3.0)
	_text(Vector2(ctr.x, ctr.y + 78), "CUT IN THE STONE", 10, Color(INK, 0.6 * a), true, HORIZONTAL_ALIGNMENT_CENTER)


func _bench_box(vs: Vector2) -> Rect2:
	var bow: bool = bench.get("weapon", "") == "bow"
	var h := BENCH_ROW0 + ((bench.get("rows", []) as Array).size() * 34.0 - 10.0 if bow else -40.0)
	var w := 490.0
	return Rect2(vs.x - w - 24.0, vs.y * 0.5 - h * 0.5, w, h)


## Row i's band in the panel (its text sits on y = BENCH_ROW0 + 34 i).
static func _bench_row(box: Rect2, i: int) -> Rect2:
	return Rect2(box.position.x + 8, box.position.y + BENCH_ROW0 + i * 34.0 - 22.0, box.size.x - 16, 30)


## The stat row under a screen point while the workbench's panel is open, -1 if none.
func bench_row_at(p: Vector2) -> int:
	if bench.is_empty() or bench.get("weapon", "") != "bow":
		return -1
	var box := _bench_box(canvas.size)
	for i in (bench.get("rows", []) as Array).size():
		if _bench_row(box, i).has_point(p):
			return i
	return -1


## The picture of the weapon for the workbench's panel: a copy of the bow (Game hands its node over)
## turning in a little world of its own, lit by its own two lights with plain materials, so fog, night,
## the dark map and the cone's dim never touch it. Rendered only while the panel is open.
func set_weapon_model(src: Node3D) -> void:
	if src == null:
		return
	_weapon_vp = SubViewport.new()
	_weapon_vp.size = Vector2i(int(BENCH_PIC) * 2, int(BENCH_PIC) * 2)
	_weapon_vp.transparent_bg = true
	_weapon_vp.own_world_3d = true
	_weapon_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_weapon_vp)
	_weapon_spin = Node3D.new()
	_weapon_vp.add_child(_weapon_spin)
	var copy := src.duplicate() as Node3D
	copy.transform = Transform3D.IDENTITY
	_weapon_spin.add_child(copy)
	var box := AABB()
	var first := true
	for mi: MeshInstance3D in copy.find_children("*", "MeshInstance3D", true, false):
		var m := StandardMaterial3D.new()
		var was := mi.material_override
		if was is ShaderMaterial:
			m.albedo_color = (was as ShaderMaterial).get_shader_parameter("albedo")
		elif was is StandardMaterial3D:
			m.albedo_color = (was as StandardMaterial3D).albedo_color
		m.vertex_color_use_as_albedo = true
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mi.mesh == null:
			continue
		var b := copy.global_transform.affine_inverse() * mi.global_transform * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	copy.position = -box.get_center()
	var cam := Camera3D.new()
	cam.fov = 30.0
	var reach := maxf(box.size.x, maxf(box.size.y, box.size.z))
	cam.position = Vector3(0, 0, reach * 0.5 / tan(deg_to_rad(15.0)) * 1.15)
	_weapon_vp.add_child(cam)
	for l: Array in [[Vector3(-0.6, -0.8, 0.0), 1.3], [Vector3(0.8, 0.3, 0.0), 0.45]]:
		var light := DirectionalLight3D.new()
		light.rotation = l[0]
		light.light_energy = l[1]
		_weapon_vp.add_child(light)


## A disc of `r` at `p`, cut off at the horizon `h` (screen y): only what's above it shows.
func _disc(p: Vector2, r: float, h: float, col: Color) -> void:
	# Slivers under ~1 px (just rising, or nearly whole) are near-degenerate polygons that fail to
	# triangulate, so treat them as hidden or whole.
	if p.y - r >= h - 1.0:
		return
	if p.y + r <= h + 1.0:
		canvas.draw_circle(p, r, col, true, -1.0, true)
		return
	# above the horizon where sin(a) <= s: from PI - b over the top (3PI/2) to TAU + b
	var b := asin(clampf((h - p.y) / r, -1.0, 1.0))
	var pts := PackedVector2Array()
	for i in 17:
		pts.append(p + Vector2.from_angle(lerpf(PI - b, TAU + b, i / 16.0)) * r)
	canvas.draw_colored_polygon(pts, col)


func _draw_dead(vs: Vector2) -> void:
	var a := clampf((dead_t - 1.6) / 0.4, 0.0, 1.0)
	canvas.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.047, 0.063, 0.043, 0.72 * a))
	var mid := vs * 0.5
	var title := "YOU DIED"
	var tw := font_title.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x
	var tp := mid + Vector2(-tw * 0.5 + 6.0, -10)
	canvas.draw_string(font_title, tp + Vector2(0, 4), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 64, Color(0, 0, 0, a))
	canvas.draw_string(font_title, tp, title, HORIZONTAL_ALIGNMENT_LEFT, -1, 64, Color(Color("#c0221a"), a))
	_text(mid + Vector2(0, 30), dead_stats, 14, Color(INK, 0.85 * a), false, HORIZONTAL_ALIGNMENT_CENTER)
	_text(mid + Vector2(0, 70), "PRESS R TO RESTART", 14, Color(GOLD, a * (0.6 + 0.4 * sin(t * 3.0))), true, HORIZONTAL_ALIGNMENT_CENTER, 3)


func _draw_cross() -> void:
	var c := canvas
	if pl.weapon != "bow":
		if pl.swing_t >= 0.0:
			c.draw_arc(mouse, 9, 0, TAU, 32, Color(1, 1, 1, 0.2), 2.0, true)
			c.draw_arc(mouse, 9, -PI / 2.0, -PI / 2.0 + TAU * pl.swing_t, 32, Color.WHITE, 2.0, true)
		c.draw_circle(mouse, 3.4, Color(0, 0, 0, 0.4))
		c.draw_circle(mouse, 2.6, Color("#ff3b2a") if melee_hot else Color.WHITE)
		return
	var e := 0.0   # the hip brackets always: aiming doesn't settle the shot
	var locked := false
	var reloading := pl.cool > 0.0
	var alpha := 0.7 if reloading else 1.0
	var r := cross_r
	var m := mouse
	var rot := PI / 4.0 * (1.0 - e)
	var half := deg_to_rad(12.0 + 31.0 * e)
	var col := Color("#8a8a8a") if reloading else Color("#ff9a4a") if oor else Color("#ffd36b") if locked else Color.WHITE
	col.a = alpha
	var sw := 2.0 + 1.2 * e
	for i in 4:
		var a := rot + i * PI / 2.0 - PI / 2.0
		_arc(m, r, a - half, a + half, sw + 2.0, Color(0, 0, 0, 0.35 * alpha), oor)
		_arc(m, r, a - half, a + half, sw, col, oor)
	if lock_t < 0.4:
		var k := lock_t / 0.4
		c.draw_arc(m, r * lerpf(0.7, 1.7, k), 0, TAU, 48, Color(1.0, 0.827, 0.42, 0.95 * (1.0 - k)), 2.0, true)
	if reloading:
		c.draw_arc(m, 7, 0, TAU, 32, Color(1, 1, 1, 0.2), 2.0, true)
		c.draw_arc(m, 7, -PI / 2.0, -PI / 2.0 + TAU * pl.reload(), 32, Color("#bdbdbd"), 2.0, true)
	c.draw_circle(m, 2.2, Color("#8a8a8a") if reloading else col)
	if oor:
		_text(m + Vector2(0, r + 15), "OUT OF RANGE", 9, Color("#ff9a4a"), true, HORIZONTAL_ALIGNMENT_CENTER, 3)
	var at := "EMPTY" if pl.ammo == 0 else str(pl.ammo) if pl.ammo <= 5 else ""
	if Bow.on_cells(pl.bow) != "":
		at = "CHARGING" if pl.cells < 1.0 else ""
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
