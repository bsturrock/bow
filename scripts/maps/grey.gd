class_name Grey
extends RefCounted

static var _mats := {}
static var _trail := Vector2.INF

const TRAIL_EASE := 3.5
const TRAIL_SNAP := 6.0
const FOAM := Color("#c4cfc2")
const LAKE_FOAM_DEPTH := 0.4
const RIVER_FOAM_DEPTH := 0.3
const SHORE_FOAM_WIDTH := 1.0
const SHORE_UNDER_STRAND := 0.7


static func mat(color: String, occl := "", vc := false) -> ShaderMaterial:
	var key := "%s|%s|%s" % [color, occl, vc]
	if not _mats.has(key):
		_mats[key] = BhMat.make(BhMat.info({ "color": color }), vc, false, true, [], occl)
	return _mats[key]


static func grass() -> ShaderMaterial:
	if not _mats.has("grass"):
		_mats["grass"] = BhMat.make(BhMat.info({ "side": "double", "bend": true }), true, false, true, [])
	return _mats["grass"]


static func trail(hunter: Vector3, delta: float) -> void:
	var at := Vector2(hunter.x, hunter.z)
	_trail = at if _trail.distance_to(at) > TRAIL_SNAP else _trail.lerp(at, 1.0 - exp(-delta * TRAIL_EASE))
	RenderingServer.global_shader_parameter_set("bh_trail", _trail)


static func glow(color: String) -> ShaderMaterial:
	var key := "glow|" + color
	if not _mats.has(key):
		_mats[key] = BhMat.make(BhMat.info({ "color": color, "emissive": color, "emissiveIntensity": 1.6 }), false, false, false, [])
	return _mats[key]


const BURNING := {
	"FLAME": { "side": "double" },
	"COALS": {},
	"PANE": {},
	"SMOKE": { "color": "#8a8782", "flat": false, "transparent": true, "depthWrite": false },
}


static func burning(shader: String) -> ShaderMaterial:
	if not _mats.has(shader):
		_mats[shader] = BhMat.make(BhMat.info(BURNING[shader].merged({ "burn": shader })), true, false, false, [])
	return _mats[shader]


const GLASS_GLOW := 0.55


static func glass(color: String, cut := true, glow := GLASS_GLOW) -> ShaderMaterial:
	var key := "glass|%s|%s|%s" % [color, cut, glow]
	if not _mats.has(key):
		_mats[key] = BhMat.make(BhMat.info({ "color": color, "emissive": color, "emissiveIntensity": glow }), true, false, true, [],
			"cut" if cut else "")
	return _mats[key]


static func set_mouths(mouths: Array) -> void:
	for kind: String in ["lake", "river"]:
		var m := water(kind)
		var arr: Array = mouths.duplicate()
		while arr.size() < 8:
			arr.append(Vector4.ZERO)
		m.set_shader_parameter("mouths", arr)
		m.set_shader_parameter("mouth_n", mini(mouths.size(), 8))


static func set_shore(l: MapLayout) -> void:
	var img := Image.create(l.w, l.h, false, Image.FORMAT_L8)
	for j in l.h:
		for i in l.w:
			img.set_pixel(i, j, Color.WHITE if _open_water(l, i, j) else Color.BLACK)
	var tex := ImageTexture.create_from_image(img)
	for kind: String in ["lake", "river"]:
		var m := water(kind)
		m.set_shader_parameter("shore_mask", tex)
		m.set_shader_parameter("shore_box", Vector4(l.origin.x, l.origin.y, l.w * l.cell, l.h * l.cell))


static func _open_water(l: MapLayout, i: int, j: int) -> bool:
	var wet := [MapLayout.LAKE, MapLayout.WATER]
	if l.tile(i, j) not in wet:
		return false
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if l.tile(i + d.x, j + d.y) in wet:
			return true
	return false


static func water(kind: String) -> ShaderMaterial:
	var key := "water|" + kind
	if not _mats.has(key):
		var over: Dictionary = {
			"lake": { "color": "#0f2c33", "emissive": "#0d5a5a", "emissiveIntensity": 0.5, "anim": "lake", "transparent": true, "opacity": 0.84 },
			"river": { "color": "#1a4448", "emissive": "#0b3a3e", "emissiveIntensity": 0.2, "transparent": true, "opacity": 0.62 },
			"bog": { "color": "#2c3022", "emissive": "#141c10", "emissiveIntensity": 0.15 },
		}.get(kind, {})
		_mats[key] = BhMat.make(BhMat.info(over), false, false, true, [])
		if kind == "bog":
			_bog_water(_mats[key])
		elif kind == "river" or kind == "lake":
			_clear_water(_mats[key], kind)
	return _mats[key]


static func _bog_water(m: ShaderMaterial) -> void:
	var code: String = m.shader.code
	var parts := [
		["void fragment() {", """float bog_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = fract(sin(dot(i, vec2(127.1, 311.7))) * 43758.5453);
	float b = fract(sin(dot(i + vec2(1.0, 0.0), vec2(127.1, 311.7))) * 43758.5453);
	float c = fract(sin(dot(i + vec2(0.0, 1.0), vec2(127.1, 311.7))) * 43758.5453);
	float d = fract(sin(dot(i + vec2(1.0, 1.0), vec2(127.1, 311.7))) * 43758.5453);
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	float bog_sheen = 0.0;"""],
		["ALBEDO = base;", """	{
		vec2 q = world_p.xz;
		float t = TIME;
		float m = bog_noise(q * 0.15 + vec2(t * 0.012, t * 0.008)) * 0.6 + bog_noise(q * 0.5 - vec2(t * 0.01)) * 0.4;
		base *= mix(0.7, 1.3, m);
		vec2 r = q * 0.9 + vec2(t * 0.12, -t * 0.08);
		float h0 = bog_noise(r) + 0.5 * bog_noise(r * 2.3 + 7.0);
		float hx = bog_noise(r + vec2(0.08, 0.0)) + 0.5 * bog_noise((r + vec2(0.08, 0.0)) * 2.3 + 7.0);
		float hz = bog_noise(r + vec2(0.0, 0.08)) + 0.5 * bog_noise((r + vec2(0.0, 0.08)) * 2.3 + 7.0);
		vec3 tilt = (VIEW_MATRIX * vec4(h0 - hx, 0.0, h0 - hz, 0.0)).xyz * 1.1;
		n = normalize(n + tilt);
		NORMAL = n;
		bog_sheen = smoothstep(0.55, 0.85, bog_noise(q * 0.35 + vec2(-t * 0.02, t * 0.015))) * (0.6 + 0.4 * h0);
	}
	ALBEDO = base;"""],
		["EMISSION = base * mix(bh_hemi_ground, bh_hemi_sky, w) / PI + emissive * emissive_intensity;",
			"EMISSION = base * mix(bh_hemi_ground, bh_hemi_sky, w) / PI + emissive * emissive_intensity + bh_hemi_sky * bog_sheen * 0.045;"],
		["DIFFUSE_LIGHT += bh_cast(LIGHT_COLOR, in_past) * ATTENUATION * max(dot(NORMAL, LIGHT), 0.0) / (PI * PI);",
			"""DIFFUSE_LIGHT += bh_cast(LIGHT_COLOR, in_past) * ATTENUATION * max(dot(NORMAL, LIGHT), 0.0) / (PI * PI);
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * pow(max(dot(reflect(-LIGHT, NORMAL), VIEW), 0.0), 40.0) * 0.012;"""],
		["specular_disabled", "specular_schlick_ggx"],
	]
	for pr: Array in parts:
		var old := String(pr[0]).replace("\\t", "\t").replace("\\n", "\n")
		if code.find(old) < 0:
			push_error("Grey._bog_water: no %s in the shader" % old.substr(0, 40))
			return
		code = code.replace(old, String(pr[1]))
	var sh := Shader.new()
	sh.code = code
	m.shader = sh


static func _clear_water(m: ShaderMaterial, kind: String) -> void:
	var code: String = m.shader.code
	var river := kind == "river"
	var other := Color("#0f2c33" if river else "#1a4448").srgb_to_linear()
	var other_em := Color.BLACK if river else Color("#0b3a3e").srgb_to_linear() * 0.2
	var body := """	{
		vec2 q = world_p.xz;
		float t = TIME;
		float md = 1e6;
		for (int i = 0; i < mouth_n; i++) {
			vec2 a0 = mouths[i].xy;
			vec2 ab = mouths[i].zw - a0;
			float h = clamp(dot(q - a0, ab) / max(dot(ab, ab), 1e-4), 0.0, 1.0);
			md = min(md, length(q - a0 - ab * h));
		}
		md += (bog_noise(q * 0.35) - 0.5) * 3.0 + (bog_noise(q * 1.3 + 5.0) - 0.5) * 0.8;
		mouth_k = 0.5 * (1.0 - smoothstep(0.0, MOUTH_R, md));
		base = mix(base, OTHER, mouth_k);""".replace("OTHER", "vec3(%f, %f, %f)" % [other.r, other.g, other.b]) + """
		vec2 fd = COLOR.rg * 2.0 - 1.0;
		if (length(fd) < 0.5) fd = vec2(0.0, 1.0);
		fd = normalize(fd);
		vec2 side = vec2(-fd.y, fd.x);
		vec2 u = vec2(dot(q, side), dot(q, fd));
		float run = SPEED;
		float s1 = bog_noise(vec2(u.x * 1.1, u.y * 0.35 - t * run));
		float s2 = bog_noise(vec2(u.x * 2.6 + 3.0, u.y * 0.9 - t * run * 1.5));
		float m = bog_noise(q * 0.12 + vec2(t * 0.01, -t * 0.007));
		base *= mix(0.8, 1.2, m) * (0.9 + 0.2 * s1);
		vec2 r = vec2(u.x * 1.4, u.y * 0.8 - t * run * 1.2);
		float h0 = bog_noise(r) + 0.5 * bog_noise(r * 2.3 + 7.0);
		float hx = bog_noise(r + vec2(0.08, 0.0)) + 0.5 * bog_noise((r + vec2(0.08, 0.0)) * 2.3 + 7.0);
		float hz = bog_noise(r + vec2(0.0, 0.08)) + 0.5 * bog_noise((r + vec2(0.0, 0.08)) * 2.3 + 7.0);
		vec2 g = (h0 - hx) * side + (h0 - hz) * fd;
		n = normalize(n + (VIEW_MATRIX * vec4(g.x, 0.0, g.y, 0.0)).xyz * TILT);
		NORMAL = n;
		bog_sheen = smoothstep(0.66, 0.92, s1 * 0.6 + s2 * 0.4);
		a = clamp(a * (0.85 + 0.35 * s1) + bog_sheen * 0.15, 0.0, 1.0);
		a = mix(a, OTHER_A, mouth_k);
		// how deep the water is here (to the bed under it, from the depth buffer): clear and lit with the bed's
		// colour in the shallows, closing to dark murk over the deep (user, 2026-12-05: "capture depth in the lake")
		{
			float raw = texture(water_depth, SCREEN_UV).r;
			vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
			vp.xyz /= vp.w;
			float bed_y = (INV_VIEW_MATRIX * vec4(vp.xyz, 1.0)).y;
			float deep = clamp(world_p.y - bed_y, 0.0, 16.0);
			float dk = 1.0 - exp(-deep * DEPTH_K);
			base = mix(base * 1.3 + vec3(0.02, 0.03, 0.025), base * DEEP_DIM, dk);
			a = mix(a * 0.5, max(a, 0.82), dk);
			float churn = bog_noise(q * 1.6 + vec2(t * 0.21, -t * 0.17));
			float wet = texture(shore_mask, (q - shore_box.xy) / shore_box.zw).r;
			float shore = (wet < 0.4 || wet > 0.99) ? 9.0 : (wet - 0.5) * shore_box.z / float(textureSize(shore_mask, 0).x);
			float edge = min(wet < 0.4 ? 9.0 : deep, max(shore - SHORE_HIDDEN, 0.0) * FOAM_D / SHORE_W) + (churn - 0.5) * FOAM_D * 0.6;
			float lap = 0.5 + 0.5 * sin(edge * 14.0 / FOAM_D - t * 1.4 + bog_noise(q * 0.5) * 5.0);
			float wash = 1.0 - smoothstep(FOAM_D * 0.1, FOAM_D, edge);
			float foam = clamp(wash * (0.35 + 0.65 * pow(lap, 5.0)) * smoothstep(0.2, 0.55, churn + 0.15), 0.0, 1.0);
			base = mix(base, FOAM_COL, foam);
			a = max(a, foam * 0.9);
		}
		GLOW
	}
	ALBEDO = base;"""
	body = body.replace("OTHER_A", "0.84" if river else "0.62").replace("MOUTH_R", "%.1f" % MapMeshes.MOUTH_RAMP)
	body = body.replace("DEPTH_K", "1.1" if river else "0.3").replace("DEEP_DIM", "0.42" if river else "0.26")
	var foam_col := FOAM.srgb_to_linear()
	body = body.replace("SHORE_W", "%.2f" % SHORE_FOAM_WIDTH).replace("SHORE_HIDDEN", "%.2f" % SHORE_UNDER_STRAND).replace("FOAM_D", "%.2f" % (RIVER_FOAM_DEPTH if river else LAKE_FOAM_DEPTH)).replace("FOAM_COL", "vec3(%f, %f, %f)" % [foam_col.r, foam_col.g, foam_col.b])
	if river:
		body = body.replace("SPEED", "0.55").replace("TILT", "1.3").replace("GLOW", "")
	else:
		body = body.replace("SPEED", "0.05").replace("TILT", "0.8").replace("GLOW", """// the crash: the glow round it, the thing in it
		vec2 rel = q - glow_at.xz;
		float cs = cos(glow_yaw);
		float sn = sin(glow_yaw);
		vec2 l = vec2(rel.x * cs - rel.y * sn, rel.x * sn + rel.y * cs);
		float murk = bog_noise(q * 0.9 + vec2(t * 0.05, t * 0.03));
		float e = length(l / vec2(5.1, 3.6)) + (murk - 0.5) * 0.25;
		float shape = 1.0 - smoothstep(0.82, 1.1, e);
		shape = max(shape * 0.75, 1.0 - smoothstep(0.35, 0.6, length(l / vec2(2.0, 1.7)) + (murk - 0.5) * 0.3));
		float rim = exp(-pow((e - 1.08) * 5.0, 2.0));
		float d = length(rel) / glow_r;
		// (user, 2026-12-04: "circular glows coming from the ufo and out, pulsing. Not straight across the whole
		// lake"): a core that breathes, and rings rolling out from it, dimming as they go; the far water near dark
		float pulse = 0.8 + 0.2 * sin(TIME * 1.3);
		float rd = length(rel) + (murk - 0.5) * 0.6;
		float wave = 0.5 + 0.5 * sin(rd * 0.9 - TIME * 1.7);
		float rings = pow(wave, 8.0) * exp(-d * 1.6) * smoothstep(0.08, 0.3, d);
		glow_k = 0.02 + exp(-d * d * 4.0) * (1.0 - shape * 0.4) * pulse + rings * 0.9 + rim * exp(-d * d) * 0.22;
		base *= 1.0 - shape * 0.25 * exp(-d * d);
		float fell = bh_ring.w > 0.0 ? bh_in_ring(world_p) : 0.0;
		glow_k *= 1.0 - fell;
		if (length(rel) < CRATER && bh_hash(FRAGCOORD.xy) < fell) discard;""".replace("CRATER", "%.2f" % MapBuilder.CRATER_R))
	var parts := [
		["void fragment() {", """float bog_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = fract(sin(dot(i, vec2(127.1, 311.7))) * 43758.5453);
	float b = fract(sin(dot(i + vec2(1.0, 0.0), vec2(127.1, 311.7))) * 43758.5453);
	float c = fract(sin(dot(i + vec2(0.0, 1.0), vec2(127.1, 311.7))) * 43758.5453);
	float d = fract(sin(dot(i + vec2(1.0, 1.0), vec2(127.1, 311.7))) * 43758.5453);
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}
uniform sampler2D water_depth : hint_depth_texture, filter_nearest;
uniform vec3 glow_at = vec3(0.0);
uniform float glow_r = 14.0;
uniform float glow_yaw = 0.5;
uniform vec4 mouths[8];
uniform int mouth_n = 0;
uniform sampler2D shore_mask : hint_default_white, filter_linear, repeat_disable;
uniform vec4 shore_box = vec4(0.0, 0.0, 1.0, 1.0);

void fragment() {
	float bog_sheen = 0.0;
	float glow_k = 1.0;
	float mouth_k = 0.0;"""],
		["ALBEDO = base;", body],
		["EMISSION = base * mix(bh_hemi_ground, bh_hemi_sky, w) / PI + emissive * emissive_intensity;",
			"EMISSION = base * mix(bh_hemi_ground, bh_hemi_sky, w) / PI + mix(emissive * emissive_intensity * glow_k, vec3(%f, %f, %f), mouth_k) + bh_hemi_sky * bog_sheen * %s;" % [other_em.r, other_em.g, other_em.b, "0.09" if river else "0.04"]],
		["DIFFUSE_LIGHT += bh_cast(LIGHT_COLOR, in_past) * ATTENUATION * max(dot(NORMAL, LIGHT), 0.0) / (PI * PI);",
			"""DIFFUSE_LIGHT += bh_cast(LIGHT_COLOR, in_past) * ATTENUATION * max(dot(NORMAL, LIGHT), 0.0) / (PI * PI);
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * pow(max(dot(reflect(-LIGHT, NORMAL), VIEW), 0.0), 40.0) * 0.02;"""],
		["specular_disabled", "specular_schlick_ggx"],
	]
	for pr: Array in parts:
		if code.find(String(pr[0])) < 0:
			push_error("Grey._clear_water: no %s in the shader" % String(pr[0]).substr(0, 40))
			return
		code = code.replace(String(pr[0]), String(pr[1]))
	var sh := Shader.new()
	sh.code = code
	m.shader = sh
