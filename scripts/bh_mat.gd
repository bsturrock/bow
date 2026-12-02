class_name BhMat
## Materials that render exactly like the web game's Three.js (r187) materials.
##
## Three's MeshLambertMaterial: albedo/π · (Σ lights + hemisphere fill) + emissive, optional flat
## normals from screen-space derivatives, FogExp2, plus the game's own occlusion dither and
## interior wall cut. One shader is generated per variant (render modes and #defines differ) and
## cached; each web material becomes one ShaderMaterial.

static var _shaders := {}

const HEADER := """
global uniform vec2 bh_player_screen;
global uniform float bh_player_depth;
global uniform float bh_fade_radius;
global uniform vec2 bh_aim_screen;
global uniform float bh_aim_depth;
global uniform float bh_aim_radius;
global uniform int bh_fade_mode;
global uniform vec3 bh_cam_pos;
global uniform vec3 bh_fog_color;
global uniform float bh_fog_density;
global uniform float bh_fog_offset;
global uniform vec3 bh_hemi_sky;
global uniform vec3 bh_hemi_ground;
global uniform sampler2D bh_dark_map;
global uniform vec4 bh_dark_box;
global uniform vec4 bh_hunter;
global uniform vec2 bh_face;     // where the hunter faces (x, z), for his cone of vision (Sight)
global uniform vec4 bh_cone;     // cos of the cone's half angle, the sense ring's radius, the dim outside, on
global uniform vec4 bh_room_fog; // a hidden room's fog: its colour (linear), and how bright the room is under it

// Whether a cut piece stands between the hunter and the camera, which sits south-east of him (+x, +z).
// MapMeshes puts each piece's line in CUSTOM0: 1 a wall on x = y, 2 a wall on z = y, 3 a post at
// (y, z) (in front only if both its walls are), 0 or none: always. A whole wall goes one way, so
// nothing slides along it as he moves; one he stands in the doorway of still counts as in front.
bool bh_front(vec4 l) {
	const float GRACE = 0.4;
	if (l.x > 0.5 && l.x < 1.5) return l.y > bh_hunter.x - GRACE;
	if (l.x > 1.5 && l.x < 2.5) return l.y > bh_hunter.y - GRACE;
	if (l.x > 2.5) return l.y > bh_hunter.x - GRACE && l.z > bh_hunter.y - GRACE;
	return true;
}

// The dark map (Occlusion.paint): R how hidden a room is, G its top / 20 m, B a tree's fade, A whether
// he's been in it (its fog shows what's there only then).
vec4 bh_dark_at(vec3 p) {
	if (bh_dark_box.w < 0.5) return vec4(0.0);
	ivec2 sz = textureSize(bh_dark_map, 0);
	ivec2 c = ivec2(floor((p.xz - bh_dark_box.xy) * bh_dark_box.z));
	if (c.x < 0 || c.y < 0 || c.x >= sz.x || c.y >= sz.y) return vec4(0.0);
	return texelFetch(bh_dark_map, c, 0);
}

float bh_dark(vec4 dk, float y) {
	return y < dk.g * 20.0 ? dk.r : 0.0;
}

float bh_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float bh_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(bh_hash(i), bh_hash(i + vec2(1.0, 0.0)), f.x), mix(bh_hash(i + vec2(0.0, 1.0)), bh_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// The fog lying in a hidden room (0..1 thick): curling as it drifts. `eye` points at the camera: p is
// taken down its line of sight to the fog's middle, so the floor and the walls' feet show one fog, and
// it stays put as the camera moves.
float bh_swirl(vec3 p, vec3 eye, float t) {
	vec2 q = p.xz - eye.xz * ((p.y - 0.25) / max(eye.y, 0.05));
	vec2 w = vec2(bh_noise(q * 0.5 + vec2(0.07 * t, 0.0)), bh_noise(q * 0.5 + vec2(5.2, 0.06 * t)));
	q += (w - 0.5) * 2.4;   // warped by itself: it curls
	return 0.65 * bh_noise(q * 0.7 + vec2(0.05, 0.03) * t) + 0.35 * bh_noise(q * 1.7 - vec2(0.04, -0.06) * t);
}
"""

const BODY := """
uniform vec3 albedo : source_color = vec3(1.0);
uniform vec3 emissive : source_color = vec3(0.0);
uniform float emissive_intensity = 1.0;
uniform float opacity = 1.0;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
#ifdef CUT
// per mesh, so each building lowers on its own (Occlusion.cut_for)
instance uniform float cut_h = 1000.0;
varying flat vec4 cut_line;
#endif

// line of sight (Sight): an unseen zombie, and the arrows in it, dissolve out (1 drawn, 0 gone)
instance uniform float bh_seen = 1.0;

varying vec3 world_p;

void vertex() {
	world_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
#ifdef CUT
	cut_line = CUSTOM0;
#endif
}

void fragment() {
	// the shadow pass renders from the light: no dither, no cut there (Three's depth pass has neither)
	bool shadow_pass = distance(CAMERA_POSITION_WORLD, bh_cam_pos) > 0.05;
	float depth = -VERTEX.z;
	vec4 dk = shadow_pass ? vec4(0.0) : bh_dark_at(world_p);
	// in a hidden room he's never been in (the dark map's A), what's in it isn't drawn, nor its shadow; it
	// dissolves as the room hides (user, 2026-12-02: "don't render them unless we've been in the room")
	float role = COLOR.a;   // MapMeshes: 1 the building itself, 0.5 its floor, 0.25 what's in it
	if (role < 0.4) {
		vec4 dc = shadow_pass ? bh_dark_at(world_p) : dk;
		float dd = bh_dark(dc, world_p.y);
		if (dd > 0.0 && dc.a < 0.5) {
			float hs = fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.9898, 78.233))) * 43758.5453);
			if (shadow_pass ? dd > 0.5 : hs < dd) discard;
		}
	}
	if (bh_seen < 1.0) {   // its shadow too, or a shadow would give it away
		float ds = fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.9898, 78.233))) * 43758.5453);
		if (ds > bh_seen) discard;
	}
#ifdef CUT
	// a lowered building drops the walls in front of the hunter to cut_h, each wall whole (a cut along
	// a line through him slid along the walls as he moved, which the user found distracting); the
	// walls behind him stay up, so the room still reads
	float ch = bh_front(cut_line) ? cut_h : 1000.0;
	if (!shadow_pass && world_p.y > ch) discard;
	// a building wall's own ends never show (MapBuilder._wall: posts and trims cover them, or they meet the
	// next piece flush inside it); down through a lowered wall's open top those flush ends z-fought, specks
	// blinking along its foot as the camera moved (user, 2026-12-02). So once it's lowered they're left out
	if (!shadow_pass && ch < 999.0 && cut_line.w > 0.5 && cut_line.x > 0.5 && cut_line.x < 2.5) {
		vec3 fn = cross(dFdx(world_p), dFdy(world_p));
		if (abs(cut_line.x < 1.5 ? fn.z : fn.x) > 0.9 * length(fn)) discard;
	}
#endif
#ifdef CUT_CAP
	// single-sided walls draw both sides only so a sliced wall shows its inside (and the end of a
	// wall cut part-way along); anywhere else a back face would fight with the faces flush in front of
	// it (and shadows stay one-sided as before)
	if (!FRONT_FACING && (shadow_pass || world_p.y < ch - 0.6)) discard;
#endif
#ifdef TREE
	// a canopy between the hunter and the camera dithers out to 30%
	if (dk.b > 0.0) {
		float d = fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.9898, 78.233))) * 43758.5453);
		if (d > 1.0 - 0.7 * dk.b) discard;
	}
#endif
#ifdef FADE
	// fade mode 0: off; 1: clean see-through circle; 2: the web game's dither
	if (!shadow_pass && bh_fade_mode == 1) {
		if (depth < bh_player_depth - 1.0 && length(FRAGCOORD.xy - bh_player_screen) / bh_fade_radius < 0.7) discard;
	} else if (!shadow_pass && bh_fade_mode == 2) {
		float keep = 1.0;
		if (depth < bh_player_depth - 1.0)
			keep = smoothstep(0.45, 1.0, length(FRAGCOORD.xy - bh_player_screen) / bh_fade_radius);
#ifdef FADE_AIM
		if (depth < bh_aim_depth - 1.0)
			keep = min(keep, smoothstep(0.3, 1.0, length(FRAGCOORD.xy - bh_aim_screen) / bh_aim_radius));
#endif
		if (keep < 1.0) {
			float d = fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.9898, 78.233))) * 43758.5453);
			if (d > keep) discard;
		}
	}
#endif
	vec3 base = albedo;
	float a = opacity;
#ifdef VC
	base *= COLOR.rgb;
#endif
#ifdef MAP
	vec4 t = texture(tex, vec2(UV.x, 1.0 - UV.y));
	base *= t.rgb;
	a *= t.a;
#endif
	// and the building itself plain: one wall colour, no seams, trims or frames to read (user: "like generic
	// walls though no detail")
	float dark = bh_dark(dk, world_p.y);
	if (dark > 0.0 && dk.a < 0.5 && role > 0.9) {
		base = mix(base, vec3(0.43, 0.415, 0.385), dark);
	}
	vec3 n = NORMAL;
#ifdef FLAT
	n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(n, VIEW) < 0.0) n = -n;
	NORMAL = n;
#endif
	ALBEDO = base;
#ifdef LIT
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	float w = 0.5 * dot(n, up) + 0.5;
	EMISSION = base * mix(bh_hemi_ground, bh_hemi_sky, w) / PI + emissive * emissive_intensity;
#endif
#ifdef ALPHA_ON
	ALPHA = a;
#endif
#ifdef FOG_ON
	float fd = max(depth - bh_fog_offset, 0.0);
	FOG = vec4(bh_fog_color, 1.0 - exp(-bh_fog_density * bh_fog_density * fd * fd));
#endif
#ifdef CUT
	// inside of a sliced wall: flat dark, like looking down into masonry
	if (!FRONT_FACING) {
		ALBEDO = vec3(0.0);
		EMISSION = vec3(0.00654, 0.00604, 0.00544);
#ifdef FOG_ON
		FOG = vec4(0.0);
#endif
	}
#endif
	// a room the hunter can't see into: darker (bh_room_fog.a), with a fog lying on its floor a foot or two
	// deep, curling, its top rolling along the walls (user, 2026-12-02: "the walls as normal but darker, and
	// a swirling fog on the ground"), in the colour he liked; the floor itself all fog
	if (dark > 0.0) {
		vec3 eye = PROJECTION_MATRIX[3][3] > 0.5 ? INV_VIEW_MATRIX[2].xyz : normalize(CAMERA_POSITION_WORLD - world_p);
		float sw = bh_swirl(world_p, eye, TIME);
		float top = 0.5 * mix(0.55, 1.45, sw);
		float fa = (1.0 - smoothstep(top * 0.3, top, world_p.y)) * dark;
		vec3 fog = bh_room_fog.rgb * mix(0.5, 1.6, sw);
		float dim = mix(1.0, bh_room_fog.a, dark);
		ALBEDO *= dim * (1.0 - fa);
#ifdef LIT
		EMISSION = mix(EMISSION * dim, fog, fa);
#else
		ALBEDO += fog * fa;
#endif
#ifdef FOG_ON
		FOG.a *= 1.0 - dark;
#endif
	}
	// outside his cone of vision (and its ring round him) everything is drawn a little darker, the edge soft
	if (!shadow_pass && bh_cone.w > 0.5) {
		vec2 v = world_p.xz - bh_hunter.xy;
		float dist = length(v);
		float cone = smoothstep(bh_cone.x - 0.1, bh_cone.x + 0.1, dot(v, bh_face) / max(dist, 1e-4));
		float ring = 1.0 - smoothstep(bh_cone.y - 0.4, bh_cone.y + 0.4, dist);
		float k = mix(bh_cone.z, 1.0, max(cone, ring));
		ALBEDO *= k;
#ifdef LIT
		EMISSION *= k;
#endif
	}
}
"""

const LIGHT := """
void light() {
	// Three: directDiffuse += albedo/π · colour·intensity · NdotL · attenuation; Godot's LIGHT_COLOR carries an extra π
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * max(dot(NORMAL, LIGHT), 0.0) / (PI * PI);
}
"""


## info: one entry of meta.materials; group: one entry of meta.groups (vc / uv / recv), or the
## equivalent for the hunter. occl: "cut" for a building's or indoor zone's meshes (they slice down
## when lowered), "tree" for trees (they dither out between the hunter and the camera).
static func shader_for(info: Dictionary, vc: bool, uv: bool, recv: bool, occl := "") -> Shader:
	var lit: bool = info.kind != "basic"
	var alpha: bool = info.transparent or info.blend == "add"
	var defs := PackedStringArray()
	var modes := PackedStringArray()
	if lit:
		defs.append("LIT")
		modes.append("ambient_light_disabled")
		modes.append("specular_disabled")
	else:
		modes.append("unshaded")
	if info.flat:
		defs.append("FLAT")
	if vc:
		defs.append("VC")
	if uv and info.map >= 0:
		defs.append("MAP")
	if alpha:
		defs.append("ALPHA_ON")
		modes.append("blend_add" if info.blend == "add" else "blend_mix")
		modes.append("depth_draw_always" if info.depthWrite else "depth_draw_never")
	if not info.depthTest:
		modes.append("depth_test_disabled")
	if info.fog:
		defs.append("FOG_ON")
	else:
		modes.append("fog_disabled")
	if info.fade != "":
		defs.append("FADE")
		if info.fade == "aim":
			defs.append("FADE_AIM")
	var cut: bool = info.cut != "" or occl == "cut"
	if cut:
		defs.append("CUT")
	if occl == "tree":
		defs.append("TREE")
	if cut and info.side == "front":
		defs.append("CUT_CAP")
	if cut and info.side != "back":
		modes.append("cull_disabled")  # the sliced wall's inside shows, dark
	else:
		match info.side:
			"double":
				modes.append("cull_disabled")
			"back":
				modes.append("cull_front")
	if not recv:
		modes.append("shadows_disabled")
	var key := ",".join(defs) + "|" + ",".join(modes)
	if _shaders.has(key):
		return _shaders[key]
	var code := "shader_type spatial;\nrender_mode " + ", ".join(modes) + ";\n"
	for d in defs:
		code += "#define " + d + "\n"
	code += HEADER + BODY + (LIGHT if lit else "")
	var sh := Shader.new()
	sh.code = code
	_shaders[key] = sh
	return sh


## A material description like the exporter's, from a few overrides (for things built in Godot).
static func info(over: Dictionary) -> Dictionary:
	var d := { "kind": "lambert", "color": "#ffffff", "emissive": "#000000", "emissiveIntensity": 0.0, "opacity": 1.0,
		"transparent": false, "blend": "normal", "flat": true, "map": -1, "depthWrite": true, "depthTest": true,
		"fog": true, "fade": "", "cut": "", "side": "front", "anim": "" }
	d.merge(over, true)
	return d


static func make(info: Dictionary, vc: bool, uv: bool, recv: bool, textures: Array, occl := "") -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader_for(info, vc, uv, recv, occl)
	m.set_shader_parameter("albedo", Color.html(info.color))
	m.set_shader_parameter("emissive", Color.html(info.emissive))
	m.set_shader_parameter("emissive_intensity", float(info.emissiveIntensity))
	m.set_shader_parameter("opacity", float(info.opacity))
	if uv and info.map >= 0:
		m.set_shader_parameter("tex", textures[int(info.map)])
	return m


static var _sprite_shaders := {}

## Three.js Sprite: a screen-aligned quad, world-sized, unlit, colour × texture, optional fog.
static func sprite(s: Dictionary, textures: Array) -> ShaderMaterial:
	var modes := PackedStringArray(["unshaded", "skip_vertex_transform", "cull_disabled", "shadows_disabled"])
	modes.append("blend_add" if s.blend == "add" else "blend_mix")
	modes.append("depth_draw_always" if s.depthWrite else "depth_draw_never")
	if not s.depthTest:
		modes.append("depth_test_disabled")
	if not s.fog:
		modes.append("fog_disabled")
	var key := ",".join(modes)
	if not _sprite_shaders.has(key):
		var code := "shader_type spatial;\nrender_mode " + ", ".join(modes) + ";\n" + HEADER + """
uniform vec3 color : source_color = vec3(1.0);
uniform float opacity = 1.0;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec2 scale = vec2(1.0);
uniform float rot = 0.0;
uniform vec2 center = vec2(0.5);
uniform bool use_fog = true;
void vertex() {
	vec2 p = (VERTEX.xy - (center - vec2(0.5))) * scale;
	float c = cos(rot), s = sin(rot);
	p = vec2(c * p.x - s * p.y, s * p.x + c * p.y);
	vec4 mv = MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	VERTEX = mv.xyz + vec3(p, 0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() {
	vec4 t = texture(tex, UV);
	ALBEDO = color * t.rgb;
	ALPHA = opacity * t.a;
	vec3 wp = MODEL_MATRIX[3].xyz;
	vec4 sdk = bh_dark_at(wp);
	ALBEDO *= 1.0 - bh_dark(sdk, wp.y) * (sdk.a < 0.5 ? 1.0 : 1.0 - bh_room_fog.a);   // never been in: gone
	if (use_fog) {
		float fd = max(-VERTEX.z - bh_fog_offset, 0.0);
		FOG = vec4(bh_fog_color, 1.0 - exp(-bh_fog_density * bh_fog_density * fd * fd));
	}
}
"""
		var sh := Shader.new()
		sh.code = code
		_sprite_shaders[key] = sh
	var m := ShaderMaterial.new()
	m.shader = _sprite_shaders[key]
	m.set_shader_parameter("color", Color.html(s.color))
	m.set_shader_parameter("opacity", float(s.opacity))
	m.set_shader_parameter("scale", Vector2(s.scale[0], s.scale[1]))
	m.set_shader_parameter("rot", float(s.rotation))
	m.set_shader_parameter("center", Vector2(s.center[0], s.center[1]))
	m.set_shader_parameter("use_fog", bool(s.fog))
	if int(s.tex) >= 0:
		m.set_shader_parameter("tex", textures[int(s.tex)])
	return m
