class_name OdditronLook
extends Node3D
## What the Odditron looks like as it goes (Odditron drives it; ChapelDress built the stone, wood and gilt round
## it). On the altar, the machine: a dark six-sided cradle with three talons, the orb they hold (banded, an eye
## in its face), two rings round it and a broken circle of stone blocks behind; the cross in the altar's face;
## the channel in the floor from the organ and the veins round the dais. The organ's crystal pipes, filling
## with light as the crank turns; the crank, and the handle on the dead monk's knees. Candles lit as it wakes.
## And the bow's trip through it: up out of his hands, turning over the altar in the beam while the machine
## works, its new colour, back to him.

const GLOW := "#6ae8ff"         # its cold light (the shrine's: they're the same make)
const METAL := "#20232a"
const STONE := "#3a3d46"
const CANDLE := "#ffb24a"
const HUM_R := 20.0

var q := {}                     # MapBuilder.quest.odditron
var fx: Fx
var effects: Effects            # lightning (null: none)
var sfx: Sfx
var hunter := Vector3.ZERO      # where he is (Game, each frame)
var hand := Vector3.ZERO        # where the bow is in his hands (Game, each frame)
var known := true               # he knows the nave (Game, each frame): till then none of it shows
var handle_known := true        # and the Lady chapel, where the handle is
var charge := 0.0               # the organ's (Odditron.crank)
var cranking := false
var state := "dormant"          # dormant | flowing | awake
var use := ""                   # "" | take | work | ready | back
var shapes := Shapes.new()
var nave: Node3D                # all of it but the handle
var orb_root: Node3D            # the orb and its rings: down in the talons asleep, up over them awake
var orb: Node3D
var rings: Array = []           # [spinner, rad/s awake]
var segs: Node3D                # the broken outer circle
var seam_mat: ShaderMaterial    # the machine's lines of light
var orb_mat: ShaderMaterial
var cross_mat: ShaderMaterial
var vein_mat: ShaderMaterial
var conduit: Array = []         # [mat, from (m along), to]
var conduit_len := 0.0
var pipes: Array = []           # [glow node, fill offset]
var pipe_mat: ShaderMaterial
var crank: Node3D
var handle: Node3D
var glint: Node3D               # its glint in the pond's mud (user, 2026-12-04: "very hard to see where it is")
var flames: Array = []          # [node, lit at (s after waking), base scale]
var beam: MeshInstance3D
var beam_mat: StandardMaterial3D
var aura: MeshInstance3D
var aura_mat: StandardMaterial3D
var bow_pivot: Node3D           # the bow's copy, in the machine
var bow_copy: Node3D
var machine_light: OmniLight3D
var candle_light: OmniLight3D
var organ_light: OmniLight3D
var bow_light: OmniLight3D
var hum: AudioStreamPlayer3D
var talon_tips: Array = []
var flow_t := -1.0              # s since the charge set off down the channel
var flow_dur := 2.4
var wake_t := -1.0              # s since it woke
var use_t := 0.0
var spin := 0.0                 # the rings' speed now
var _t := 0.0
var _bolt_t := 0.0
var _rise := 0.0                # 0 resting in the talons, 1 up
var waiting := false            # cranked full, waiting to be played (Odditron "ready")
var key_lit: Array = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]   # per key, 1 as it's played, fading (Hud's keyboard reads it)
var note_mats: Array = []       # per note, the glow of the pipes that sound it (long ones low, short high)
var _sour := 0.0                # 1 as it sours, fading


func setup(quest: Dictionary, fx_: Fx, effects_: Effects, sfx_: Sfx) -> OdditronLook:
	q = quest.get("odditron", {})
	fx = fx_
	effects = effects_
	sfx = sfx_
	if q.is_empty():
		return self
	nave = Node3D.new()
	add_child(nave)
	seam_mat = shapes.glow_mat("#4a7a80", GLOW, 0.0)
	_build_cradle()
	_build_orb()
	_build_cross()
	_build_conduit()
	_build_veins()
	_build_organ()
	_build_crank()
	_build_handle()
	_build_flames()
	_build_beam()
	_build_bow()
	machine_light = _light(q.light, Color(GLOW), 8.0)
	candle_light = _light(q.light + Vector3(0, 0.2, 0.6), Color("#ffb060"), 10.0)
	organ_light = _light(q.organ.light, Color(GLOW), 6.0)
	bow_light = _light(q.float, Color(GLOW), 5.0)
	hum = AudioStreamPlayer3D.new()
	hum.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	hum.panning_strength = 0.6
	hum.position = q.orb
	nave.add_child(hum)
	return self


## The hymn's windows (Odditron.order: a note for each, door end to altar).
func build_hymn(order: Array) -> void:
	var wins: Array = q.get("windows", [])
	for i in mini(wins.size(), order.size()):
		_hymn_window(wins[i], int(order[i]), i)


## Key `i` played: it and its pipes flare.
func note(i: int) -> void:
	key_lit[i] = 1.0


## A sour hymn: the pipes flare red and gutter out.
func sour() -> void:
	_sour = 1.0


## One of the hymn's windows (user, 2026-12-03: "look like stained glass windows", the note "in the windows"):
## a ruby-and-gold border, a field of small panes in blue, green and amber with a broken one or two, and in the
## upper half a roundel: a ruby ring round a blue disc, a rank of six organ pipes leaded into it, long to short
## as the keys go low to high, the window's note's pipe in gold, the rest pale.
## A small red boss low down. Lit from behind like the chapel's other glass; lead between every piece.
const HYMN_FIELD := ["#1f3f8a", "#24356e", "#2a6a3a", "#b8862a", "#1f3f8a", "#5a2a7a"]
const RUBY := "#8a1e24"
const AMBER := "#c89a2a"
const LEAD := "#15181a"


func _hymn_window(w: Dictionary, note_: int, n: int) -> void:
	var at: Vector3 = w.at
	var ww: float = w.w
	var wh: float = w.h
	var glass := {}   # colour -> SurfaceTool (each colour its own glow)
	var lead := Shapes.begin()
	var tool := func(col: String) -> SurfaceTool:
		if not glass.has(col):
			glass[col] = Shapes.begin()
		return glass[col]
	var pane := func(x0: float, y0: float, x1: float, y1: float, col: String) -> void:
		shapes.ob(tool.call(col), at + Vector3((x0 + x1) / 2.0, (y0 + y1) / 2.0, 0.0), Vector3(x1 - x0, y1 - y0, 0.012), Vector3.ZERO, col)
	var bar := func(a: Vector2, b: Vector2) -> void:
		var d := b - a
		shapes.ob(lead, at + Vector3((a.x + b.x) / 2.0, (a.y + b.y) / 2.0, 0.01), Vector3(d.length() + 0.022, 0.022, 0.016),
			Vector3(0, 0, d.angle()), LEAD)
	var hx := ww / 2.0
	var hy := wh / 2.0
	var bw := 0.1   # the border's width
	# the border: up each side in short lengths, ruby and gold by turns; ruby across the top and bottom
	var k := 0
	var y := -hy + bw
	while y < hy - bw - 0.01:
		var y1 := minf(y + 0.28, hy - bw)
		for s: float in [-1.0, 1.0]:
			pane.call(minf(s * hx, s * (hx - bw)), y, maxf(s * hx, s * (hx - bw)), y1, RUBY if (k + int(s > 0)) % 2 == 0 else AMBER)
			bar.call(Vector2(s * (hx - bw), y1), Vector2(s * hx, y1))
		y = y1
		k += 1
	for s: float in [-1.0, 1.0]:
		pane.call(-hx, minf(s * hy, s * (hy - bw)), hx, maxf(s * hy, s * (hy - bw)), RUBY)
		bar.call(Vector2(s * (hx - bw), -hy), Vector2(s * (hx - bw), hy))
		bar.call(Vector2(-hx, s * (hy - bw)), Vector2(hx, s * (hy - bw)))
	# the field: small panes, two or three knocked out low down (the lead's dark behind: run down)
	var cols := 3
	var rows := 7
	var fx0 := -hx + bw
	var fy0 := -hy + bw
	var pw := (ww - bw * 2.0) / cols
	var ph := (wh - bw * 2.0) / rows
	for c in cols:
		for r in rows:
			if r < 2 and (n * 5 + c * 7 + r * 3) % 5 == 1:
				continue
			pane.call(fx0 + c * pw, fy0 + r * ph, fx0 + (c + 1) * pw, fy0 + (r + 1) * ph,
				HYMN_FIELD[(n + c * 2 + r * 3 + c * r) % HYMN_FIELD.size()])
	for c in range(1, cols):
		bar.call(Vector2(fx0 + c * pw, fy0), Vector2(fx0 + c * pw, -fy0))
	for r in range(1, rows):
		bar.call(Vector2(fx0, fy0 + r * ph), Vector2(-fx0, fy0 + r * ph))
	# the roundel, standing just in front of the field: a ruby ring, a blue disc, the sign in gold
	var rc := at + Vector3(0, hy * 0.28, 0.02)
	var ro := hx - bw - 0.03
	var ri := ro - 0.1
	shapes.ring(tool.call(RUBY), rc, Vector3.BACK, ri, ro, 0.012, Color(RUBY), 32)
	var disc := Shapes.begin()
	shapes.ring(disc, rc, Vector3.BACK, 0.0, ri, 0.012, Color("#2c58b0"), 32)
	for r: float in [ri, ro]:
		shapes.ring(lead, rc + Vector3(0, 0, 0.01), Vector3.BACK, r - 0.013, r + 0.013, 0.014, Color(LEAD), 32)
	var gold := Shapes.begin()
	var pale := Shapes.begin()
	var kn := Odditron.NOTES.size()
	var gap := ri * 1.2 / kn
	var foot := -ri * 0.55
	for i in kn:
		var x := (i - (kn - 1) / 2.0) * gap
		var tall := lerpf(ri * 1.2, ri * 0.5, float(i) / (kn - 1))
		var bw2 := gap * 0.8
		var body := rc + Vector3(x, foot + 0.07 + tall / 2.0, 0.008)
		shapes.ob(lead, body, Vector3(bw2 + 0.03, tall + 0.03, 0.006), Vector3.ZERO, LEAD)   # its lead
		var st: SurfaceTool = gold if i == note_ else pale
		var col := "#ffffff"
		shapes.ob(st, body + Vector3(0, 0, 0.004), Vector3(bw2, tall, 0.006), Vector3.ZERO, col)
		shapes.ob(st, rc + Vector3(x, foot + 0.035, 0.012), Vector3(bw2 * 0.55, 0.055, 0.006), Vector3.ZERO, col)   # its foot
		shapes.ob(lead, rc + Vector3(x, foot + 0.07 + tall * 0.18, 0.014), Vector3(bw2 * 0.7, 0.018, 0.004), Vector3.ZERO, LEAD)   # its mouth
	_glass_mesh(pale, "#6f8296", 0.35)
	# a small boss low down: a red disc, four gold lobes
	var lc := at + Vector3(0, -hy * 0.55, 0.02)
	shapes.ring(tool.call(RUBY), lc, Vector3.BACK, 0.0, 0.17, 0.012, Color(RUBY), 20)
	shapes.ring(lead, lc + Vector3(0, 0, 0.01), Vector3.BACK, 0.158, 0.184, 0.014, Color(LEAD), 20)
	for q4 in 4:
		var d := Vector3(cos(TAU * q4 / 4.0), sin(TAU * q4 / 4.0), 0)
		shapes.ring(tool.call(AMBER), lc + d * 0.065 + Vector3(0, 0, 0.005), Vector3.BACK, 0.0, 0.05, 0.012, Color(AMBER), 12)
	for col: String in glass:
		_glass_mesh(glass[col], col, 0.6)
	_glass_mesh(disc, "#2c58b0", 0.8)
	var gm := shapes.mesh(gold, BhMat.make(BhMat.info({ "color": "#ffd060", "emissive": "#ffc040", "emissiveIntensity": 1.6 }), true, false, true, []), nave)
	gm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lm := shapes.mesh(lead, BhMat.make(BhMat.info({ "color": "#ffffff" }), true, false, true, []), nave)
	lm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _glass_mesh(st: SurfaceTool, col: String, k: float) -> void:
	var m := shapes.mesh(st, BhMat.make(BhMat.info({ "color": col, "emissive": col, "emissiveIntensity": k }), true, false, true, []), nave)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _exit_tree() -> void:
	shapes.free_root()


func _light(at: Vector3, col: Color, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = col
	l.light_energy = 0.0
	l.light_specular = 0.0
	l.omni_range = reach
	l.omni_attenuation = 1.3
	l.shadow_enabled = false
	l.visible = false
	nave.add_child(l)
	return l


func _node(at: Vector3, parent: Node3D = null) -> Node3D:
	var n := Node3D.new()
	n.position = at
	(parent if parent else nave).add_child(n)
	return n


static func _vc() -> ShaderMaterial:
	return Grey.mat("#ffffff", "", true)


## A strip from a to b, `w` wide and `t` thick, lying flat (its width level).
func _strip(st: SurfaceTool, a: Vector3, b: Vector3, w: float, t: float, col: String) -> void:
	var z := (b - a).normalized()
	var x := Vector3.UP.cross(z).normalized()
	var y := z.cross(x)
	shapes.ob(st, (a + b) / 2.0, Vector3(w, t, a.distance_to(b) + w * 0.5), Basis(x, y, z).get_euler(), col)


# ------------------------------------------------------------------ building
func _build_cradle() -> void:
	var c: Vector3 = q.cradle
	var root := _node(c)
	var st := Shapes.begin()
	# a squat six-sided base, stepped in and out: nothing a mason made
	shapes.lathe(st, Vector3.ZERO, [[0.0, 0.0], [0.38, 0.0], [0.42, 0.05], [0.35, 0.15], [0.22, 0.21], [0.27, 0.29], [0.19, 0.34],
		[0.0, 0.35]], Color(METAL), 6)
	# three talons from its shoulders, out and up and curling in over where the orb sits
	for k in 3:
		var a := -PI / 2.0 + TAU * k / 3.0
		var d := Vector3(cos(a), 0, sin(a))
		var path := [[0.3, 0.22], [0.44, 0.42], [0.46, 0.62], [0.38, 0.8], [0.25, 0.9]]
		for i in path.size() - 1:
			var p0 := d * float(path[i][0]) + Vector3(0, float(path[i][1]), 0)
			var p1 := d * float(path[i + 1][0]) + Vector3(0, float(path[i + 1][1]), 0)
			shapes.tube(st, p0, p1, lerpf(0.055, 0.022, float(i) / 3.0), Color(METAL).lightened(0.05 * i), 6)
		talon_tips.append(c + d * 0.25 + Vector3(0, 0.9, 0))
	shapes.mesh(st, _vc(), root)
	# its seams: a ring round the waist, a line up each talon's inside, the tips
	st = Shapes.begin()
	shapes.ring(st, Vector3(0, 0.15, 0), Vector3.UP, 0.33, 0.365, 0.03, Color.WHITE, 6)
	shapes.ring(st, Vector3(0, 0.3, 0), Vector3.UP, 0.2, 0.24, 0.02, Color.WHITE, 6)
	for k in 3:
		var a := -PI / 2.0 + TAU * k / 3.0
		var d := Vector3(cos(a), 0, sin(a))
		shapes.tube(st, d * 0.41 + Vector3(0, 0.42, 0), d * 0.415 + Vector3(0, 0.62, 0), 0.012, Color.WHITE, 4)
		shapes.tube(st, d * 0.25 + Vector3(0, 0.89, 0), d * 0.22 + Vector3(0, 0.95, 0), 0.02, Color.WHITE, 5)
	shapes.mesh(st, seam_mat, root)


func _build_orb() -> void:
	orb_root = _node(q.rest)
	orb = _node(Vector3.ZERO, orb_root)
	var st := Shapes.begin()
	var prof: Array = []
	for i in 13:
		var a := PI * i / 12.0
		prof.append([sin(a) * 0.3, -cos(a) * 0.3])
	shapes.lathe(st, Vector3.ZERO, prof, Color(STONE), 14)
	shapes.mesh(st, _vc(), orb)
	# its bands and its eye: a ring round the middle, one tilted across, and in its face a ring and a dot
	orb_mat = shapes.glow_mat("#4a7a80", GLOW, 0.0)
	st = Shapes.begin()
	shapes.ring(st, Vector3.ZERO, Vector3.UP, 0.29, 0.315, 0.05, Color.WHITE, 24)
	shapes.ring(st, Vector3.ZERO, Vector3(0.5, 0.2, 0.84).normalized(), 0.292, 0.312, 0.03, Color.WHITE, 24)
	shapes.ring(st, Vector3(0, 0.06, 0.29), Vector3(0, 0.2, 1).normalized(), 0.05, 0.085, 0.02, Color.WHITE, 12)
	shapes.ring(st, Vector3(0, 0.06, 0.3), Vector3(0, 0.2, 1).normalized(), 0.0, 0.025, 0.025, Color.WHITE, 8)
	shapes.mesh(st, orb_mat, orb)
	# two rings round it, each on its own tilt, turning
	for r: Array in [[0.5, 0.56, Vector3(0.45, 0, 0.2), 0.9], [0.63, 0.69, Vector3(-0.3, 0, -0.55), -0.6]]:
		var tilt := _node(Vector3.ZERO, orb_root)
		tilt.rotation = r[2]
		var spinner := _node(Vector3.ZERO, tilt)
		st = Shapes.begin()
		shapes.ring(st, Vector3.ZERO, Vector3.UP, float(r[0]), float(r[1]), 0.035, Color(METAL).lightened(0.08), 36)
		for k in 6:   # studs round it
			var a := TAU * k / 6.0
			shapes.ob(st, Vector3(cos(a), 0, sin(a)) * (float(r[1]) + 0.015), Vector3(0.05, 0.06, 0.05), Vector3(0, -a, 0), STONE)
		shapes.mesh(st, _vc(), spinner)
		st = Shapes.begin()
		shapes.ring(st, Vector3.ZERO, Vector3.UP, (float(r[0]) + float(r[1])) / 2.0 - 0.006, (float(r[0]) + float(r[1])) / 2.0 + 0.006,
			0.042, Color.WHITE, 36)
		shapes.mesh(st, seam_mat, spinner)
		rings.append([spinner, float(r[3])])
	# the broken circle behind: blocks on a ring facing out of the altar, gaps between runs of them
	segs = _node(Vector3(0, 0, -0.12), orb_root)
	st = Shapes.begin()
	var st2 := Shapes.begin()
	var runs := [[0.15, 0.75], [0.95, 1.6], [1.85, 2.2], [2.5, 3.3], [3.55, 4.1], [4.45, 5.25], [5.5, 6.0]]
	for run: Array in runs:
		var a := float(run[0])
		while a < float(run[1]):
			var d := Vector3(sin(a), cos(a), 0)
			shapes.ob(st, d * 0.9, Vector3(0.2, 0.11, 0.08), Vector3(0, 0, -a), STONE)
			shapes.ob(st2, d * 0.9 + Vector3(0, 0, 0.045), Vector3(0.16, 0.025, 0.012), Vector3(0, 0, -a), "#ffffff")
			a += 0.24
	shapes.mesh(st, _vc(), segs)
	shapes.mesh(st2, seam_mat, segs)
	segs.scale = Vector3.ONE * 0.001
	segs.visible = false


func _build_cross() -> void:
	cross_mat = shapes.glow_mat("#4a7a80", GLOW, 0.0)
	var b := Basis(Vector3.RIGHT, float(q.panel_tilt))
	var p: Vector3 = q.panel
	var st := Shapes.begin()
	shapes.ob(st, b * Vector3(0, 0.03, 0.0), Vector3(0.07, 0.52, 0.02), b.get_euler(), "#ffffff")
	shapes.ob(st, b * Vector3(0, 0.12, 0.0), Vector3(0.38, 0.07, 0.02), b.get_euler(), "#ffffff")
	shapes.ring(st, b * Vector3(0, 0.12, 0.005), b * Vector3.BACK, 0.09, 0.11, 0.02, Color.WHITE, 16)   # and a circle through it
	shapes.mesh(st, cross_mat, _node(p))


func _build_conduit() -> void:
	var pts: Array = q.conduit
	var at := 0.0
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var st := Shapes.begin()
		_strip(st, a, b, 0.05, 0.012, "#ffffff")
		var m := shapes.glow_mat("#2a4a50", GLOW, 0.0)
		shapes.mesh(st, m, nave)
		var l := a.distance_to(b)
		conduit.append([m, at, at + l])
		at += l
	conduit_len = at


## Cracks of light out from the dais into the floor, like roots.
func _build_veins() -> void:
	vein_mat = shapes.glow_mat("#2a4a50", GLOW, 0.0)
	var r: Array = q.rect
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var st := Shapes.begin()
	var starts: Array = []
	for k in 5:
		starts.append([Vector3(lerpf(float(r[0]) + 0.6, float(r[2]) - 0.6, (k + 0.5) / 5.0), 0.043, float(r[3])), PI / 2.0])
	starts.append([Vector3(float(r[0]), 0.043, float(r[3]) - 1.2), PI])
	starts.append([Vector3(float(r[2]), 0.043, float(r[3]) - 0.8), 0.0])
	for s: Array in starts:
		var p: Vector3 = s[0]
		var a: float = s[1] + rng.randf_range(-0.4, 0.4)
		for i in rng.randi_range(3, 5):
			a += rng.randf_range(-0.7, 0.7)
			var n := p + Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.3, 0.6)
			_strip(st, p, n, 0.022, 0.006, "#ffffff")
			p = n
	shapes.mesh(st, vein_mat, nave)


func _build_organ() -> void:
	pipe_mat = shapes.glow_mat("#5a8a90", GLOW, 0.0)
	for b in Odditron.NOTES.size():
		note_mats.append(shapes.glow_mat("#5a8a90", GLOW, 0.0))
	var glass := Color("#5a6a72")
	var st := Shapes.begin()
	var i := 0
	for p: Dictionary in q.organ.pipes:
		var at: Vector3 = p.at
		var h: float = p.h
		var r: float = p.r
		shapes.tube(st, at, at + Vector3(0, h, 0), r, glass, 8)
		shapes.ring(st, at + Vector3(0, 0.08, 0), Vector3.UP, r * 0.9, r * 1.25, 0.05, Color(ChapelDress.GOLD), 8)
		shapes.ring(st, at + Vector3(0, h - 0.03, 0), Vector3.UP, r * 0.9, r * 1.15, 0.04, Color(ChapelDress.GOLD_DIM), 8)
		shapes.ob(st, at + Vector3(0, 0.42, r * 0.9), Vector3(r * 1.1, 0.12, 0.02), Vector3.ZERO, "#101214")   # its mouth
		# the light in it: a sleeve over the glass, scaled up from its foot as it fills
		var g := _node(at + Vector3(0, 0.16, 0))
		var gs := Shapes.begin()
		shapes.tube(gs, Vector3.ZERO, Vector3(0, h - 0.22, 0), r * 1.04, Color.WHITE, 8)
		var rank := 0
		for o: Dictionary in q.organ.pipes:
			if float(o.h) > h + 1e-3:
				rank += 1
		var b := mini(Odditron.NOTES.size() - 1, rank * Odditron.NOTES.size() / q.organ.pipes.size())
		shapes.mesh(gs, note_mats[b], g)
		g.scale = Vector3(1, 0.001, 1)
		g.visible = false
		pipes.append([g, absf(i - (q.organ.pipes.size() - 1) / 2.0) / ((q.organ.pipes.size() - 1) / 2.0)])
		i += 1
	shapes.mesh(st, _vc(), nave)


## The crank: an iron arm off the spindle and a wooden grip.
func _crank_mesh(parent: Node3D) -> void:
	var st := Shapes.begin()
	shapes.ob(st, Vector3(0, -0.17, 0.03), Vector3(0.06, 0.4, 0.04), Vector3.ZERO, "#3a3b40")
	shapes.ob(st, Vector3(0, 0, 0.0), Vector3(0.1, 0.1, 0.08), Vector3(0, 0, 0.785), "#3a3b40")
	shapes.tube(st, Vector3(0, -0.34, 0.03), Vector3(0, -0.34, 0.24), 0.03, Color("#6a5034"), 8)
	shapes.mesh(st, _vc(), parent)


func _build_crank() -> void:
	crank = _node(q.organ.spindle)
	_crank_mesh(crank)
	crank.visible = false


func _build_handle() -> void:
	handle = Node3D.new()
	handle.position = q.handle.at
	add_child(handle)
	_crank_mesh(handle)
	handle.rotation = q.handle.get("rot", Vector3(PI / 2.0, 0.5, 0))   # lying across a lap, or where it's hidden
	if q.handle.get("pond", false):
		# in the mud: bigger than life (read from the game's height), a wet glint flashing off its iron now and then,
		# and a faint cold light on the mud round it
		handle.scale = Vector3.ONE * 1.6
		glint = Node3D.new()
		glint.position = q.handle.at + Vector3(0, 0.12, 0)
		add_child(glint)
		var gs := Shapes.begin()
		shapes.ob(gs, Vector3.ZERO, Vector3(0.5, 0.025, 0.025), Vector3.ZERO, "#ffffff")
		shapes.ob(gs, Vector3.ZERO, Vector3(0.025, 0.025, 0.5), Vector3.ZERO, "#ffffff")
		shapes.ob(gs, Vector3.ZERO, Vector3(0.08, 0.08, 0.08), Vector3(0.6, 0.785, 0), "#ffffff")
		var gm := shapes.mesh(gs, shapes.glow_mat("#cfe6ff", "#e8f4ff", 3.0), glint)
		gm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var gl := OmniLight3D.new()
		gl.light_color = Color("#bcd8ff")
		gl.light_energy = 0.8
		gl.omni_range = 2.2
		gl.position = Vector3(0, 0.4, 0)
		glint.add_child(gl)


func _build_flames() -> void:
	var st := Shapes.begin()
	shapes.mm._cone(st, 0.0, 0.0, 1.0, 0.0, 2.6, Color.WHITE, 5)
	var outer_m := st.commit()
	st = Shapes.begin()
	shapes.mm._cone(st, 0.0, 0.0, 0.55, 0.0, 1.7, Color.WHITE, 5)
	var core_m := st.commit()
	var cs: Array = q.get("candles", [])
	var order: Array = range(cs.size())
	order.shuffle()
	for k in cs.size():
		var cd: Array = cs[k]
		var node := _node(cd[0])
		for part: Array in [[outer_m, CANDLE], [core_m, "#fff1b0"]]:
			var mi := MeshInstance3D.new()
			mi.mesh = part[0]
			mi.material_override = Grey.glow(String(part[1]))
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(mi)
		var s := maxf(0.03, float(cd[1]) * 0.7)
		node.scale = Vector3(s, s, s)
		node.visible = false
		flames.append([node, 0.6 + 0.09 * float(order.find(k)), s])


func _build_beam() -> void:
	beam = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	var bot: Vector3 = q.cradle
	var top: Vector3 = q.beam_top
	cm.top_radius = 0.1
	cm.bottom_radius = 0.16
	cm.height = top.y - bot.y
	cm.radial_segments = 12
	cm.cap_top = false
	cm.cap_bottom = false
	beam.mesh = cm
	beam.position = (bot + top) / 2.0
	beam_mat = _additive(Color(0.55, 0.95, 1.0, 0.0))
	beam.material_override = beam_mat
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.visible = false
	nave.add_child(beam)


static func _additive(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true
	m.albedo_color = c
	return m


func _build_bow() -> void:
	bow_pivot = _node(q.float)
	bow_pivot.visible = false
	aura = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.32
	sm.height = 0.64
	aura.mesh = sm
	aura_mat = _additive(Color(0.55, 0.95, 1.0, 0.0))
	aura.material_override = aura_mat
	aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bow_pivot.add_child(aura)


## A copy of the bow in his hands (Game, at the start), to send through the machine: laid level, centred.
func set_weapon(src: Node3D) -> void:
	if src == null or bow_pivot == null:
		return
	if bow_copy:
		bow_copy.queue_free()
	bow_copy = src.duplicate() as Node3D
	bow_copy.transform = Transform3D.IDENTITY
	bow_copy.visible = true
	var old := bow_copy.get_node_or_null("BowAura")
	if old:
		bow_copy.remove_child(old)
		old.free()
	dress_copy(_perks_of(src), _seed_of(src), null)
	var holder := Node3D.new()
	bow_pivot.add_child(holder)
	holder.scale = src.global_transform.basis.get_scale() if src.is_inside_tree() else Vector3.ONE   # the rig's own scale
	holder.add_child(bow_copy)
	var box := AABB()
	var first := true
	for mi: MeshInstance3D in bow_copy.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var bb := _rel(mi, bow_copy) * mi.get_aabb()
		box = bb if first else box.merge(bb)
		first = false
	bow_copy.position = -box.get_center()
	# its longest side level, across the altar
	var s := box.size
	if s.y >= s.x and s.y >= s.z:
		holder.rotation = Vector3(0, 0, PI / 2.0)
	elif s.z >= s.x:
		holder.rotation = Vector3(0, PI / 2.0, 0)
	holder.scale *= 1.15   # a touch big, to read over the altar


static func _perks_of(src: Node3D) -> Array:
	var a := src.get_node_or_null("BowAura") as BowAura
	return a.perks if a else []


static func _seed_of(src: Node3D) -> int:
	var a := src.get_node_or_null("BowAura") as BowAura
	return int(a.rng.seed) if a else 0


## The copy in the machine in its powers' looks (its new ones as it lands).
func dress_copy(perks: Array, seed_: int, fx_: Fx) -> void:
	if bow_copy == null:
		return
	var a := bow_copy.get_node_or_null("BowAura") as BowAura
	if a == null:
		a = BowAura.new()
		bow_copy.add_child(a)
	a.setup(fx_ if fx_ else fx)
	a.set_perks(perks, seed_)


static func _rel(n: Node3D, top: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var c: Node = n
	while c and c != top:
		t = (c as Node3D).transform * t
		c = c.get_parent()
	return t


# ------------------------------------------------------------------ what Odditron tells it
func handle_taken() -> void:
	if glint:
		glint.queue_free()
		glint = null
	if handle:
		handle.queue_free()
		handle = null


func fitted() -> void:
	crank.visible = true
	organ_light.visible = true
	for p: Array in pipes:
		(p[0] as Node3D).visible = true


## Full: the organ's chord, and the light runs down the channel to the altar.
func flow(dur: float) -> void:
	state = "flowing"
	flow_t = 0.0
	flow_dur = dur
	if fx:
		fx.flash(q.organ.light, Color(GLOW), 6.0, 0.8, 9.0)
	if effects:
		for p: Array in pipes:
			var g: Node3D = p[0]
			effects.bolt(g.global_position + Vector3(0, 1.4, 0), g.global_position + Vector3(randf_range(-0.6, 0.6), 2.6, 0.4), 0.3)


func wake() -> void:
	state = "awake"
	charge = 1.0
	flow_t = -1.0
	wake_t = 0.0
	segs.visible = true
	crank.visible = true
	organ_light.visible = true
	for p: Array in pipes:
		(p[0] as Node3D).visible = true
	machine_light.visible = true
	candle_light.visible = true
	beam.visible = true
	handle_taken()
	if fx:
		fx.flash(q.orb, Color(GLOW), 10.0, 1.2, 14.0)
		fx.burst(q.cradle + Vector3(0, 0.5, 0.3), 120, { "speed": 7.0, "up": 5.0, "colors": "holy", "size": [0.05, 0.14], "life": [0.5, 1.4], "drag": 1.4 })
	_sparks(6)


func take() -> void:
	use = "take"
	use_t = 0.0
	bow_pivot.visible = true
	bow_pivot.position = hand
	bow_light.visible = true
	bow_light.light_color = Color(GLOW)


func work() -> void:
	use = "work"
	use_t = 0.0


func flicker(color: String) -> void:
	var c := Color(color)
	aura_mat.albedo_color = Color(c.r, c.g, c.b, 0.1)
	bow_light.light_color = c


func landed(color: String) -> void:
	use = "ready"
	use_t = 0.0
	var c := Color(color)
	aura_mat.albedo_color = Color(c.r, c.g, c.b, 0.12)
	bow_light.light_color = c
	if fx:
		fx.flash(q.float, c, 8.0, 0.8, 10.0)
		fx.burst(q.float, 70, { "speed": 4.0, "up": 2.5, "colors": "holy", "size": [0.04, 0.1], "life": [0.4, 1.0], "drag": 1.6 })


func give_back() -> void:
	use = "back"
	use_t = 0.0


func returned() -> void:
	use = ""
	bow_pivot.visible = false
	bow_light.visible = false
	aura_mat.albedo_color.a = 0.0


# ------------------------------------------------------------------ per frame
func _process(dt: float) -> void:
	if q.is_empty():
		return
	_t += dt
	nave.visible = known
	if handle:
		handle.visible = handle_known and not bool(q.handle.get("hidden", false))
		if glint:
			glint.visible = handle.visible
			var f := fmod(_t, 1.9) / 0.35   # a flash every 1.9 s, a dim gleam between
			var k := 0.35 + (sin(f * PI) if f < 1.0 else 0.0) * 1.1
			glint.scale = Vector3.ONE * k
			glint.rotation.y = _t * 0.6
	_organ(dt)
	_flow(dt)
	_machine(dt)
	_bow(dt)
	_hum()


func _organ(dt: float) -> void:
	if crank.visible and cranking:
		crank.rotate_z(-dt * 5.5)
	var k := maxf(charge, _sour)   # (soured, the pipes stay lit red a moment, draining)
	for p: Array in pipes:
		var g: Node3D = p[0]
		var fill := clampf(k * 1.25 - float(p[1]) * 0.25, 0.0, 1.0)
		g.scale.y = maxf(0.001, fill)
	var on := 1.0 if state == "awake" else k
	var shimmer := 0.85 + 0.15 * sin(_t * (14.0 if cranking else 3.0))
	if waiting:   # full and waiting: a slow breath through the pipes
		shimmer = 0.8 + 0.2 * sin(_t * 2.2)
	_sour = move_toward(_sour, 0.0, dt * 0.8)
	for b in note_mats.size():
		key_lit[b] = move_toward(float(key_lit[b]), 0.0, dt * 2.2)
		var m: ShaderMaterial = note_mats[b]
		m.set_shader_parameter("emissive_intensity", on * (0.8 + 1.6 * k) * shimmer + 3.0 * float(key_lit[b]) + 2.5 * _sour)
		m.set_shader_parameter("emissive", Color(GLOW).lerp(Color("#ffd27a"), float(key_lit[b])).lerp(Color("#ff4a30"), _sour))
	if _sour > 0.0:
		organ_light.light_color = Color(GLOW).lerp(Color("#ff4a30"), _sour)
	organ_light.light_energy = move_toward(organ_light.light_energy, on * (0.5 + 1.5 * k) * shimmer, dt * 4.0)
	if cranking and effects and randf() < dt * 2.0 * k:
		var g: Node3D = pipes[randi() % pipes.size()][0]
		effects.bolt(g.global_position + Vector3(0, 0.3, 0.1), g.global_position + Vector3(randf_range(-0.4, 0.4), 1.2 * k + 0.3, 0.1), 0.12, false)


func _flow(dt: float) -> void:
	var front := -1.0                # m along the channel the light's reached
	if flow_t >= 0.0:
		flow_t += dt
		front = conduit_len * clampf(flow_t / flow_dur, 0.0, 1.0)
		if fx:
			var pts: Array = q.conduit
			var p := _along(pts, front)
			var cols := fx.palette("holy")
			fx.spawn(p + Vector3(0, 0.05, 0), Vector3(randf_range(-0.5, 0.5), randf_range(0.5, 1.5), randf_range(-0.5, 0.5)), randf_range(0.05, 0.12),
				randf_range(0.3, 0.7), cols[randi() % cols.size()], 0.0, 1.0)
		if effects and randf() < dt * 10.0:
			var p := _along(q.conduit, front)
			effects.bolt(p, p + Vector3(randf_range(-0.5, 0.5), randf_range(0.2, 0.7), randf_range(-0.5, 0.5)), 0.1, false)
	for c: Array in conduit:
		var m: ShaderMaterial = c[0]
		var k := 0.04 + 0.1 * charge
		if state == "awake":
			# pulses running from the organ to the altar
			k = 0.9 + 0.6 * maxf(0.0, sin(_t * 3.0 - float(c[1]) * 0.9))
		elif front >= 0.0:
			k = 3.0 if front >= float(c[1]) else k
		m.set_shader_parameter("emissive_intensity", k)


static func _along(pts: Array, d: float) -> Vector3:
	var left := d
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var l := a.distance_to(b)
		if left <= l:
			return a.lerp(b, left / maxf(l, 0.001))
		left -= l
	return pts[-1]


func _machine(dt: float) -> void:
	var working := use == "work"
	var awake := state == "awake"
	if wake_t >= 0.0:
		wake_t += dt
	# the orb rises out of the talons as it wakes, and the broken circle gathers behind it
	_rise = move_toward(_rise, 1.0 if awake else 0.0, dt * 0.7)
	var e := _rise * _rise * (3.0 - 2.0 * _rise)
	orb_root.position = (q.rest as Vector3).lerp(q.orb, e) + Vector3(0, 0.04 * sin(_t * 1.3) * e, 0)
	segs.scale = Vector3.ONE * maxf(0.001, clampf((_rise - 0.3) / 0.7, 0.0, 1.0))
	var want := 6.0 if working else (1.0 if awake else 0.0)
	spin = move_toward(spin, want, dt * (3.0 if working else 0.6))
	for r: Array in rings:
		(r[0] as Node3D).rotate_y(float(r[1]) * spin * dt)
	segs.rotate_z(0.08 * spin * dt)
	orb.rotate_y(0.3 * spin * dt)
	var pulse := 0.5 + 0.5 * sin(_t * (10.0 if working else 1.8))
	var on := clampf(wake_t / 1.5, 0.0, 1.0) if awake else 0.0
	var dim := 0.12 + 0.06 * sin(_t * 0.7)        # asleep, a breath of light in its seams: something's in there
	seam_mat.set_shader_parameter("emissive_intensity", dim + on * (1.4 + 0.8 * pulse + (2.5 if working else 0.0)))
	orb_mat.set_shader_parameter("emissive_intensity", dim + on * (1.8 + 1.2 * pulse + (3.0 if working else 0.0)))
	cross_mat.set_shader_parameter("emissive_intensity", dim * 0.6 + on * (2.0 + 0.6 * pulse))
	vein_mat.set_shader_parameter("emissive_intensity", on * (0.7 + 0.5 * pulse))
	beam_mat.albedo_color.a = on * (0.5 + 0.3 * pulse if working else 0.12 + 0.04 * pulse)
	machine_light.light_energy = move_toward(machine_light.light_energy, on * ((3.0 + randf()) if working else 1.2 + 0.4 * pulse), dt * 6.0)
	for i in flames.size():
		var f: Array = flames[i]
		var node: Node3D = f[0]
		if not node.visible and awake and wake_t >= float(f[1]):
			node.visible = true
			if fx:
				fx.burst(node.position + Vector3(0, 0.05, 0), 5, { "speed": 1.0, "up": 1.0, "colors": "spark", "size": [0.02, 0.05], "life": [0.2, 0.5] })
			if sfx and i % 5 == 0:
				sfx.play("candle_light", node.position)
		if node.visible:
			var s: float = f[2]
			node.scale = Vector3(s, s * (0.85 + 0.3 * absf(sin(_t * 11.0 + i * 1.7) * sin(_t * 7.3 + i))), s)
	candle_light.light_energy = clampf((wake_t - 0.6) / 2.0, 0.0, 1.0) * (1.5 + 0.25 * sin(_t * 13.0) * sin(_t * 7.0)) if awake else 0.0
	_bolt_t -= dt
	if _bolt_t <= 0.0 and (awake or working):
		_bolt_t = randf_range(0.05, 0.14) if working else randf_range(2.5, 5.0)
		_sparks(2 if working else 1)


## Lightning about the machine: talon to talon, and at work, from the talons into the bow.
func _sparks(n: int) -> void:
	if not effects or talon_tips.is_empty():
		return
	for k in n:
		var a: Vector3 = talon_tips[randi() % talon_tips.size()]
		var b: Vector3 = talon_tips[randi() % talon_tips.size()] + Vector3(0, randf_range(0.0, 0.5), 0)
		if use == "work" and randf() < 0.6:
			b = bow_pivot.global_position + Vector3(randf_range(-0.6, 0.6), randf_range(-0.1, 0.1), randf_range(-0.1, 0.1))
		elif use != "work" and randf() < 0.4:
			b = orb_root.global_position + Vector3(randf_range(-0.3, 0.3), randf_range(-0.3, 0.3), 0.3)
		effects.bolt(a, b, 0.16, randf() < 0.5)


func _bow(dt: float) -> void:
	if not bow_pivot.visible:
		return
	use_t += dt
	var to: Vector3 = q.float
	match use:
		"take":
			var k := clampf(use_t / Odditron.TAKE_T, 0.0, 1.0)
			var s := k * k * (3.0 - 2.0 * k)
			bow_pivot.position = hand.lerp(to, s) + Vector3(0, 1.2 * sin(k * PI), 0)
			bow_pivot.rotate_y(dt * 4.0)
			aura_mat.albedo_color.a = 0.08 * k
			bow_light.light_energy = 1.5 * k
		"work", "ready":
			bow_pivot.position = to + Vector3(0, 0.05 * sin(_t * 2.0), 0)
			bow_pivot.rotate_y(dt * (3.0 if use == "work" else 0.8))
			var a := (0.07 + 0.06 * randf()) if use == "work" else 0.1 + 0.04 * sin(_t * 3.0)
			aura_mat.albedo_color.a = a
			aura.scale = Vector3.ONE * (0.9 + 0.1 * sin(_t * 6.0))
			bow_light.light_energy = (2.5 + randf()) if use == "work" else 2.0
			if fx and use == "ready" and randf() < dt * 12.0:
				var c := bow_light.light_color
				fx.spawn(to + Vector3(randf_range(-0.6, 0.6), randf_range(-0.2, 0.1), randf_range(-0.2, 0.2)), Vector3(0, randf_range(0.4, 1.0), 0),
					randf_range(0.03, 0.07), randf_range(0.4, 0.8), c, 0.0, 0.6)
		"back":
			var k := clampf(use_t / Odditron.RETURN_T, 0.0, 1.0)
			bow_pivot.position = to.lerp(hand, k * k)
			aura_mat.albedo_color.a = 0.12 * (1.0 - k)
			bow_light.light_energy = 2.0 * (1.0 - k)


func _hum() -> void:
	if not sfx or hum == null:
		return
	if hum.stream == null and not (sfx.streams.get("odd_hum", []) as Array).is_empty():
		hum.stream = sfx.streams.odd_hum[0]
		var w := hum.stream as AudioStreamWAV
		if w and w.loop_mode == AudioStreamWAV.LOOP_DISABLED:
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w.loop_begin = 0
			w.loop_end = int(w.get_length() * w.mix_rate)
	if hum.stream == null:
		return
	# awake it hums by the altar; charging, the organ does, rising with the charge
	var src: Vector3 = q.orb if state == "awake" else q.organ.light
	var level := 1.0 if state == "awake" else charge
	var d := src.distance_to(hunter)
	var vol := level * clampf(1.0 - (d - 2.0) / (HUM_R - 2.0), 0.0, 1.0) * (1.0 if known else 0.0)
	hum.position = src
	if vol > 0.01 and not hum.playing:
		hum.play()
	elif vol <= 0.01 and hum.playing:
		hum.stop()
	hum.volume_db = float(Sfx.CUES.odd_hum.db) + linear_to_db(maxf(vol, 0.001)) + (5.0 if use == "work" else 0.0)
	hum.pitch_scale = (0.55 + 0.55 * charge) if state != "awake" else (1.0 + (0.4 if use == "work" else 0.0))
