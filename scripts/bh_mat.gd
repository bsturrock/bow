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
"""

const BODY := """
uniform vec3 albedo : source_color = vec3(1.0);
uniform vec3 emissive : source_color = vec3(0.0);
uniform float emissive_intensity = 1.0;
uniform float opacity = 1.0;
uniform float cut_h = 1000.0;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;

varying float world_y;

void vertex() {
	world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	// the shadow pass renders from the light: no dither, no cut there (Three's depth pass has neither)
	bool shadow_pass = distance(CAMERA_POSITION_WORLD, bh_cam_pos) > 0.05;
	float depth = -VERTEX.z;
#ifdef CUT
	if (!shadow_pass && world_y > cut_h) discard;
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
}
"""

const LIGHT := """
void light() {
	// Three: directDiffuse += albedo/π · colour·intensity · NdotL · attenuation; Godot's LIGHT_COLOR carries an extra π
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * max(dot(NORMAL, LIGHT), 0.0) / (PI * PI);
}
"""


## info: one entry of meta.materials; group: one entry of meta.groups (vc / uv / recv), or the
## equivalent for the hunter.
static func shader_for(info: Dictionary, vc: bool, uv: bool, recv: bool) -> Shader:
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
	if info.cut != "":
		defs.append("CUT")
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


static func make(info: Dictionary, vc: bool, uv: bool, recv: bool, textures: Array) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader_for(info, vc, uv, recv)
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
