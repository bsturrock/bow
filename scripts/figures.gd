class_name Figures
extends Node3D

const BREATH_T := 2.0
const HIP := 0.9
const SIT := 0.52
const KNEEL := 0.49
const LIE := 0.14
const HAND := Vector3(0, -0.34, 0)
const LANTERN_DROP := Vector3(0, -0.44, 0)
const LANTERN_SINK := 1.6
const LANTERN_LIGHT := 3.6
const LANTERN_REACH := 2.6
const RAW := 1.0
const FLAME_GLOW := 1.35
const FLAME := ["#c8501c", "#f08a2c", "#ffc860", "#fff0c0"]
const FIRE_LIGHT := Color("#ff9a48")
const FIRE_RANGE := 7.0
const RIBBON_OFF_THE_POLE := 0.16
const RIBBON_MID := 0.55
const RIBBON_SAG := 0.22
const RIBBON_W := 0.05
const RIBBON_T := 0.008

const BUILDS := {
	"man": { "w": 0.4, "d": 0.24, "sh": 0.27, "hips": 0.11, "scale": 1.0, "head": 1.0 },
	"woman": { "w": 0.34, "d": 0.21, "sh": 0.235, "hips": 0.1, "scale": 0.95, "head": 1.0 },
	"heavy": { "w": 0.54, "d": 0.36, "sh": 0.335, "hips": 0.13, "scale": 1.03, "head": 1.05 },
	"child": { "w": 0.34, "d": 0.2, "sh": 0.23, "hips": 0.1, "scale": 0.62, "head": 1.22 },
}

const LOOKS := {
	"reeve": { "build": "heavy", "shirt": "#7a2a24", "coat": "#742a22", "gown": "#742a22", "hose": "#2a2420", "hair": "#1e1612" },
	"yeoman": { "build": "man", "shirt": "#6a5a3a", "hose": "#3a3a2a", "hair": "#3a2a1a" },
	"smith": { "build": "man", "shirt": "#3a3a3a", "hose": "#2a2a26", "hair": "#1a1612", "apron": "#5a3a22" },
	"carter": { "build": "man", "shirt": "#4a5a6a", "hose": "#4a3a2a", "hat": "#3a3226" },
	"elder": { "build": "man", "shirt": "#5a4a4a", "coat": "#3e3632", "hose": "#2a2622", "hair": "#c8c0b0" },
	"goodwife": { "build": "woman", "shirt": "#8a3a3a", "skirt": "#6a2a2a", "coif": "#e8e0cc" },
	"maid": { "build": "woman", "shirt": "#c8b890", "skirt": "#4a5a7a", "hair": "#6a4a2a", "apron": "#e8e0cc" },
	"dancer": { "build": "woman", "shirt": "#e0d4b0", "skirt": "#3a6a4a", "hair": "#8a5a2a" },
	"dancer_red": { "build": "woman", "shirt": "#e8dcc0", "skirt": "#8a2a2a", "coif": "#f0e8d8" },
	"lad": { "build": "man", "shirt": "#a89a6a", "hose": "#5a3a2a", "hair": "#7a5a2a" },
	"fiddler": { "build": "man", "shirt": "#6a2a4a", "hose": "#2a2a3a", "hat": "#4a2a2a" },
	"boy": { "build": "child", "shirt": "#8a7a5a", "hose": "#4a3a2a", "hair": "#8a6a3a" },
	"girl": { "build": "child", "shirt": "#c8b8a0", "skirt": "#6a4a6a", "hair": "#5a3a1a" },
	"pilgrim": { "build": "man", "shirt": "#5a4a36", "coat": "#4a3c2c", "hose": "#3a3024", "hood": "#4e4030" },
	"pilgrim_wife": { "build": "woman", "shirt": "#5e5040", "skirt": "#4a3c2c", "hood": "#56483a" },
	"lamplighter": { "build": "man", "shirt": "#7a6a4a", "coat": "#3e4636", "hose": "#3a3024", "hair": "#6a4a2a" },
	"innkeeper": { "build": "heavy", "shirt": "#c8b8a0", "hose": "#3a3026", "hair": "#2a2018", "apron": "#d8d0b8" },
}

const SKIN := "#d8b898"
const SHOE := "#2a2018"

const POSES := {
	"standing": { "armUL": Vector3(0.05, 0, 0.07), "armUR": Vector3(0.05, 0, -0.07), "armLL": Vector3(-0.12, 0, 0),
		"armLR": Vector3(-0.12, 0, 0) },
	"walking mid-stride": { "hip": 0.87, "torso": Vector3(0.06, 0, 0), "legUL": Vector3(-0.5, 0, 0), "legLL": Vector3(0.25, 0, 0),
		"legUR": Vector3(0.38, 0, 0), "legLR": Vector3(0.55, 0, 0), "armUL": Vector3(0.45, 0, 0.08), "armLL": Vector3(-0.35, 0, 0),
		"armUR": Vector3(-0.5, 0, -0.08), "armLR": Vector3(-0.5, 0, 0) },
	"striding": { "hip": 0.87, "torso": Vector3(0.06, 0, 0), "legUR": Vector3(-0.5, 0, 0), "legLR": Vector3(0.25, 0, 0),
		"legUL": Vector3(0.38, 0, 0), "legLL": Vector3(0.55, 0, 0), "armUR": Vector3(0.45, 0, -0.08), "armLR": Vector3(-0.35, 0, 0),
		"armUL": Vector3(-0.5, 0, 0.08), "armLL": Vector3(-0.5, 0, 0) },
	"running": { "hip": 0.86, "lift": 0.06, "torso": Vector3(0.22, 0, 0), "legUL": Vector3(-0.85, 0, 0), "legLL": Vector3(0.6, 0, 0),
		"legUR": Vector3(0.55, 0, 0), "legLR": Vector3(1.15, 0, 0), "armUL": Vector3(0.8, 0, 0.12), "armLL": Vector3(-0.9, 0, 0),
		"armUR": Vector3(-0.9, 0, -0.12), "armLR": Vector3(-1.1, 0, 0), "head": Vector3(-0.2, 0, 0) },
	"dancing arm up": { "hip": 0.87, "lift": 0.04, "torso": Vector3(0.0, 0.15, 0.08), "armUL": Vector3(-2.75, 0, 0.3),
		"armLL": Vector3(-0.2, 0, 0), "armUR": Vector3(0.25, 0, -0.65), "armLR": Vector3(-1.7, 0, 0), "legUL": Vector3(-0.6, 0, 0.05),
		"legLL": Vector3(0.95, 0, 0), "legUR": Vector3(0.12, 0, 0), "legLR": Vector3(0.12, 0, 0), "head": Vector3(-0.15, 0.25, 0.1) },
	"dancing arm out": { "hip": 0.88, "torso": Vector3(0.02, -0.15, -0.06), "armUL": Vector3(-0.35, 0, 1.3),
		"armLL": Vector3(-0.35, 0, 0), "armUR": Vector3(0.15, 0, -0.45), "armLR": Vector3(-0.5, 0, 0), "legUL": Vector3(0.25, 0, 0),
		"legLL": Vector3(0.3, 0, 0), "legUR": Vector3(-0.6, 0, -0.05), "legLR": Vector3(0.85, 0, 0), "head": Vector3(-0.1, 0.35, 0) },
	"seated": { "hip": SIT, "legUL": Vector3(-1.5, 0, 0.04), "legLL": Vector3(1.45, 0, 0), "legUR": Vector3(-1.5, 0, -0.04),
		"legLR": Vector3(1.45, 0, 0), "armUL": Vector3(-0.55, 0, 0.1), "armLL": Vector3(-0.95, 0, 0), "armUR": Vector3(-0.55, 0, -0.1),
		"armLR": Vector3(-0.95, 0, 0) },
	"seated drinking": { "base": "seated", "torso": Vector3(-0.08, 0, 0), "armUR": Vector3(-1.05, 0, -0.25),
		"armLR": Vector3(-1.95, 0, 0), "head": Vector3(-0.3, 0, 0) },
	"seated raising": { "base": "seated", "torso": Vector3(-0.05, 0.1, 0), "armUR": Vector3(-2.6, 0, -0.3),
		"armLR": Vector3(-0.35, 0, 0), "head": Vector3(-0.25, -0.1, 0) },
	"slumped": { "base": "seated", "torso": Vector3(1.05, 0, 0), "armUL": Vector3(-2.0, 0, 0.25), "armLL": Vector3(-1.6, 0, 0),
		"armUR": Vector3(-2.0, 0, -0.25), "armLR": Vector3(-1.6, 0, 0), "head": Vector3(0.2, 1.0, 0) },
	"lying asleep": { "hip": LIE, "root": Vector3(-PI / 2.0, 0, 0), "head": Vector3(0, 0.7, 0), "armUL": Vector3(0.1, 0, 0.12),
		"armLL": Vector3(-0.3, 0, 0), "armUR": Vector3(-0.6, 0, -0.1), "armLR": Vector3(-1.2, 0, 0), "legUL": Vector3(-0.25, 0, 0.05),
		"legLL": Vector3(0.4, 0, 0), "legUR": Vector3(0.0, 0, -0.05), "legLR": Vector3(0.05, 0, 0) },
	"sitting up": { "hip": LIE, "torso": Vector3(-0.12, 0, 0), "head": Vector3(0.15, -0.35, 0), "legUL": Vector3(-1.5, 0, 0.05),
		"legLL": Vector3(0.12, 0, 0), "legUR": Vector3(-1.45, 0, -0.04), "legLR": Vector3(0.2, 0, 0), "armUL": Vector3(0.35, 0, 0.3),
		"armLL": Vector3(-0.2, 0, 0), "armUR": Vector3(0.3, 0, -0.3), "armLR": Vector3(-0.25, 0, 0) },
	"asleep, arm over his face": { "base": "lying asleep", "armUR": Vector3(-2.35, 0, 0.55), "armLR": Vector3(-1.75, 0, 0),
		"head": Vector3(0, -0.5, 0.1) },
	"kneeling": { "hip": KNEEL, "torso": Vector3(0.12, 0, 0), "legUL": Vector3(0.05, 0, 0), "legLL": Vector3(1.55, 0, 0),
		"legUR": Vector3(0.05, 0, 0), "legLR": Vector3(1.55, 0, 0), "armUL": Vector3(-0.55, 0, -0.32), "armLL": Vector3(-1.55, 0, 0),
		"armUR": Vector3(-0.55, 0, 0.32), "armLR": Vector3(-1.55, 0, 0), "head": Vector3(0.4, 0, 0) },
	"arms thrown up": { "torso": Vector3(-0.1, 0, 0), "armUL": Vector3(-2.8, 0, 0.5), "armLL": Vector3(-0.25, 0, 0),
		"armUR": Vector3(-2.8, 0, -0.5), "armLR": Vector3(-0.25, 0, 0), "head": Vector3(-0.35, 0, 0) },
	"carrying": { "torso": Vector3(-0.07, 0, 0), "armUL": Vector3(-0.35, 0, 0.14), "armLL": Vector3(-1.2, 0, 0),
		"armUR": Vector3(-0.35, 0, -0.14), "armLR": Vector3(-1.2, 0, 0), "legUL": Vector3(-0.3, 0, 0), "legLL": Vector3(0.15, 0, 0),
		"legUR": Vector3(0.22, 0, 0), "legLR": Vector3(0.3, 0, 0), "hip": 0.89 },
	"fiddling": { "base": "seated", "torso": Vector3(-0.05, 0.25, 0.04), "armUL": Vector3(-1.35, 0.4, 0.6), "armLL": Vector3(-0.7, 0, 0),
		"armUR": Vector3(-0.7, 0, -1.05), "armLR": Vector3(-1.25, 0, 0), "head": Vector3(0.2, 0.3, 0.35) },
	"toasting": { "base": "standing", "torso": Vector3(-0.05, 0.1, 0), "armUR": Vector3(-2.5, 0, -0.3), "armLR": Vector3(-0.4, 0, 0),
		"head": Vector3(-0.2, 0, 0) },
	"letting go, looking back": { "torso": Vector3(0.4, 0.55, 0), "armUL": Vector3(-1.95, -0.55, -0.12), "armLL": Vector3(-0.05, 0, 0),
		"armUR": Vector3(-1.95, -0.55, 0.12), "armLR": Vector3(-0.05, 0, 0), "head": Vector3(-0.35, 1.2, 0), "legUL": Vector3(-0.2, 0, 0.03),
		"legLL": Vector3(0.15, 0, 0), "legUR": Vector3(0.3, 0, -0.03), "legLR": Vector3(0.1, 0, 0) },
	"pointing": { "torso": Vector3(0, -0.2, 0), "armUR": Vector3(-1.8, 0, -0.12), "armLR": Vector3(-0.05, 0, 0),
		"armUL": Vector3(0.1, 0, 0.1), "armLL": Vector3(-0.2, 0, 0), "head": Vector3(-0.12, -0.15, 0) },
}

const HOLDS := {
	"mug": { "on": "handR", "boxes": [[Vector3(0, -0.03, 0.075), Vector3(0.085, 0.12, 0.085), Vector3.ZERO, "#8a8a7a"],
		[Vector3(0, -0.03, 0.03), Vector3(0.02, 0.07, 0.025), Vector3.ZERO, "#8a8a7a"]] },
	"fiddle": { "on": "torso", "boxes": [[Vector3(0.14, 0.5, 0.22), Vector3(0.2, 0.06, 0.34), Vector3(0.25, 0.6, 0.35), "#8a4a22"],
		[Vector3(0.27, 0.62, 0.46), Vector3(0.04, 0.04, 0.3), Vector3(0.25, 0.6, 0.35), "#3a2412"]] },
	"bow": { "on": "handR", "boxes": [[Vector3(0, -0.03, 0.12), Vector3(0.015, 0.015, 0.62), Vector3(0, 0.6, 0), "#5a3a22"]] },
	"platter": { "on": "hands", "boxes": [[Vector3(0, 0.05, 0.08), Vector3(0.5, 0.03, 0.34), Vector3.ZERO, "#8a6a42"],
		[Vector3(-0.08, 0.13, 0.08), Vector3(0.24, 0.14, 0.18), Vector3(0, 0.3, 0), "#a8743a"],
		[Vector3(0.14, 0.11, 0.06), Vector3(0.1, 0.12, 0.1), Vector3.ZERO, "#8a8a7a"]] },
	"torch": { "on": "handR", "boxes": [[Vector3(0, 0.12, 0.02), Vector3(0.04, 0.6, 0.04), Vector3(0.15, 0, 0), "#4a3422"],
		[Vector3(0, 0.47, 0.07), Vector3(0.09, 0.12, 0.08), Vector3(0.15, 0, 0), "#f08a2c", true],
		[Vector3(0, 0.56, 0.085), Vector3(0.06, 0.12, 0.05), Vector3(0.3, 0.4, 0), "#ffc860", true],
		[Vector3(0, 0.64, 0.1), Vector3(0.03, 0.08, 0.03), Vector3(0.4, 0.8, 0), "#fff0c0", true]] },
	"staff": { "on": "handR", "boxes": [[Vector3(0, 0.05, 0.03), Vector3(0.04, 1.7, 0.04), Vector3.ZERO, "#4a3a26"]] },
	"ribbon": { "on": "handL", "boxes": [[Vector3(0, -0.08, 0.01), Vector3(0.03, 0.14, 0.012), Vector3(0.1, 0, 0), "#e8dcc0"]] },
	"lantern": { "on": "hands", "thing": "lantern" },
}

const SHADER := """
shader_type spatial;
render_mode unshaded, shadows_disabled, cull_back;
%s
instance uniform vec2 bh_era = vec2(1.0, 0.0);
uniform vec3 deep : source_color = vec3(0.62, 0.36, 0.12);
uniform vec3 candle : source_color = vec3(0.95, 0.66, 0.28);
uniform vec3 pale : source_color = vec3(1.0, 0.88, 0.6);
uniform float edge_w = 0.035;
uniform float edge_keep = 0.4;
varying vec3 world_p;
varying vec3 box_p;
varying vec3 box_size;
varying vec4 tint;
varying vec2 kind;
void vertex() {
	world_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	box_p = VERTEX;
	box_size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	tint = COLOR;
	kind = INSTANCE_CUSTOM.rg;
}
void fragment() {
	float de = bh_hash(FRAGCOORD.xy);
	float turning;
	if (!bh_era_drawn(bh_era, world_p, de, false, turning)) discard;
	vec3 a = abs(box_p);
	vec3 d = (0.5 - a) * box_size;
	float e = a.x >= a.y && a.x >= a.z ? min(d.y, d.z) : (a.y >= a.z ? min(d.x, d.z) : min(d.x, d.y));
	float near_edge = 1.0 - smoothstep(0.0, edge_w, e);
	vec3 n = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float shade = 0.84 + 0.16 * n.y + 0.06 * (n.z - n.x);
	float lum = dot(tint.rgb, vec3(0.299, 0.587, 0.114));
	float t = smoothstep(0.04, 0.7, lum);
	vec3 ramp = t < 0.5 ? mix(deep, candle, t * 2.0) : mix(candle, pale, t * 2.0 - 1.0);
	if (de > mix(1.0, edge_keep, near_edge)) discard;
	vec3 col = kind.x > 0.5 ? tint.rgb * kind.y : mix(ramp, ramp * tint.rgb / max(lum, 0.05), 0.22) * shade;
	if (bh_cone.w > 0.5) {
		vec2 v = world_p.xz - bh_hunter.xy;
		float dist = length(v);
		float cone = smoothstep(bh_cone.x - 0.1, bh_cone.x + 0.1, dot(v, bh_face) / max(dist, 1e-4));
		float ring = 1.0 - smoothstep(bh_cone.y - 0.4, bh_cone.y + 0.4, dist);
		col *= mix(bh_cone.z, 1.0, max(cone, ring));
	}
	if (bh_ring.w > 0.0) {
		col += bh_field(world_p, turning);
	}
	ALBEDO = col;
}
"""

class Figure:
	var data: Dictionary
	var now: Dictionary
	var then: Dictionary
	var first: int
	var count: int
	var thing: Node3D
	var thing_at: Transform3D


class Fire:
	var data: Dictionary
	var first: int
	var count: int
	var shapes: Array = []
	var light: OmniLight3D


var era_world: EraWorld
var figures: Array[Figure] = []
var fires: Array[Fire] = []
var material: ShaderMaterial
var groups := {}
var breathed := false
var breath := 0.0
var _boxes: Array = []
var _layers: Array = []


static func problems(past: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for i in (past.get("figures", []) as Array).size():
		var f: Dictionary = past.figures[i]
		for state: Dictionary in [f, f.get("then", {})]:
			if state.has("pose") and not POSES.has(String(state.pose)):
				out.append("figure %d: no pose '%s'" % [i, state.pose])
			if String(state.get("hold", "")) != "" and not HOLDS.has(String(state.hold)):
				out.append("figure %d: no hold '%s'" % [i, state.hold])
		if not LOOKS.has(String(f.get("look", ""))):
			out.append("figure %d: no look '%s'" % [i, f.get("look", "")])
		if not f.has("pose"):
			out.append("figure %d: no pose" % i)
	return out


static func pose(name: String) -> Dictionary:
	var p: Dictionary = POSES[name]
	if not p.has("base"):
		return p
	var out: Dictionary = pose(String(p.base)).duplicate()
	out.merge(p, true)
	return out


static func state_of(f: Dictionary, second := false) -> Dictionary:
	var at := _v3(f.at)
	var s := { "pose": String(f.pose), "at": at, "yaw": _yaw(f.get("face", 0.0), at), "hold": String(f.get("hold", "")) }
	if second and f.has("then"):
		var t: Dictionary = f.then
		if t.has("at"):
			s.at = _v3(t.at)
		if t.has("pose"):
			s.pose = String(t.pose)
		if t.has("face"):
			s.yaw = _yaw(t.face, s.at)
		if t.has("hold"):
			s.hold = String(t.hold)
	s.p = pose(String(s.pose))
	return s


static func _v3(a: Variant) -> Vector3:
	var v: Array = a
	return Vector3(float(v[0]), float(v[1]), float(v[2])) if v.size() > 2 else Vector3(float(v[0]), 0, float(v[1]))


static func _yaw(face: Variant, at: Vector3) -> float:
	if face is Array:
		var to := _v3(face)
		return atan2(to.x - at.x, to.z - at.z)
	return PI - deg_to_rad(float(face))


static func frames(f: Dictionary, s: Dictionary) -> Dictionary:
	var b: Dictionary = BUILDS[String(LOOKS[String(f.look)].build)]
	var p: Dictionary = s.p
	var rot := func(part: String) -> Basis: return Basis.from_euler(p.get(part, Vector3.ZERO))
	var root := Transform3D(Basis(Vector3.UP, float(s.yaw)).scaled(Vector3.ONE * float(b.scale)), s.at as Vector3)
	var hip := float(p.get("hip", HIP)) + float(p.get("lift", 0.0))
	var fr := {}
	var pelvis := root * Transform3D(Basis.from_euler(p.get("root", Vector3.ZERO)), Vector3(0, hip, 0))
	fr.torso = pelvis * Transform3D(rot.call("torso"), Vector3.ZERO)
	fr.head = fr.torso * Transform3D(rot.call("head"), Vector3(0, 0.6, 0))
	for side: String in ["L", "R"]:
		var sx := 1.0 if side == "L" else -1.0
		fr["armU" + side] = fr.torso * Transform3D(rot.call("armU" + side), Vector3(sx * float(b.sh), 0.55, 0))
		fr["armL" + side] = fr["armU" + side] * Transform3D(rot.call("armL" + side), Vector3(0, -0.31, 0))
		fr["hand" + side] = fr["armL" + side] * Transform3D(Basis(), HAND)
		fr["legU" + side] = pelvis * Transform3D(rot.call("legU" + side), Vector3(sx * float(b.hips), 0, 0))
		fr["legL" + side] = fr["legU" + side] * Transform3D(rot.call("legL" + side), Vector3(0, -0.43, 0))
	var thigh := (rot.call("legUL") as Basis).get_rotation_quaternion().slerp((rot.call("legUR") as Basis).get_rotation_quaternion(), 0.5)
	fr.skirt = pelvis * Transform3D(Basis(thigh), Vector3.ZERO)
	var shin := (fr.legLL as Transform3D).basis.get_rotation_quaternion().slerp((fr.legLR as Transform3D).basis.get_rotation_quaternion(), 0.5)
	var knees := ((fr.legLL as Transform3D).origin + (fr.legLR as Transform3D).origin) / 2.0
	fr.hem = Transform3D(Basis(shin).scaled(Vector3.ONE * float(b.scale)), knees)
	fr.hands = Transform3D(root.basis, ((fr.handL as Transform3D).origin + (fr.handR as Transform3D).origin) / 2.0)
	return fr


static func kit(f: Dictionary) -> Array:
	var l: Dictionary = LOOKS[String(f.look)]
	var b: Dictionary = BUILDS[String(l.build)]
	var w := float(b.w)
	var d := float(b.d)
	var hs := float(b.head)
	var shirt := String(l.shirt)
	var hose := String(l.get("hose", shirt))
	var out: Array = []
	var add := func(part: String, c: Vector3, s: Vector3, col: String, r := Vector3.ZERO) -> void:
		out.append([part, c, s, col, r, false])
	if l.has("coat"):
		add.call("torso", Vector3(0, 0.2, 0), Vector3(w + 0.04, 0.8, d + 0.04), String(l.coat))
		add.call("torso", Vector3(0, 0.5, d / 2.0 + 0.02), Vector3(w * 0.42, 0.2, 0.012), shirt)
	else:
		add.call("torso", Vector3(0, 0.3, 0), Vector3(w, 0.6, d), shirt)
		add.call("torso", Vector3(0, 0.07, 0), Vector3(w + 0.02, 0.06, d + 0.02), "#2a2018")
	if l.has("apron"):
		add.call("torso", Vector3(0, 0.06 if not l.has("skirt") else -0.1, d / 2.0 + 0.016), Vector3(w * 0.8, 0.62 if not l.has("skirt") else 0.86, 0.012),
			String(l.apron))
	add.call("head", Vector3(0, 0.14 * hs, 0), Vector3(0.22, 0.26, 0.23) * hs, SKIN)
	if l.has("hood"):
		add.call("head", Vector3(0, 0.12 * hs, -0.03 * hs), Vector3(0.27, 0.3, 0.25) * hs, String(l.hood))
		add.call("torso", Vector3(0, 0.6, -0.02), Vector3(w + 0.08, 0.1, d + 0.06), String(l.hood))
	elif l.has("coif"):
		add.call("head", Vector3(0, 0.16 * hs, -0.025 * hs), Vector3(0.25, 0.25, 0.21) * hs, String(l.coif))
	elif l.has("hat"):
		add.call("head", Vector3(0, 0.27 * hs, 0), Vector3(0.36, 0.025, 0.36) * hs, String(l.hat))
		add.call("head", Vector3(0, 0.33 * hs, -0.01), Vector3(0.21, 0.12, 0.21) * hs, String(l.hat))
		add.call("head", Vector3(0, 0.18 * hs, -0.04 * hs), Vector3(0.235, 0.17, 0.18) * hs, "#3a2a1a")
	elif l.has("hair"):
		add.call("head", Vector3(0, 0.18 * hs, -0.03 * hs), Vector3(0.24, 0.2, 0.2) * hs, String(l.hair))
	for side: String in ["L", "R"]:
		var sleeve := String(l.get("coat", shirt))
		add.call("armU" + side, Vector3(0, -0.15, 0), Vector3(0.11, 0.32, 0.11), sleeve)
		add.call("armL" + side, Vector3(0, -0.15, 0), Vector3(0.095, 0.3, 0.095), sleeve)
		add.call("hand" + side, Vector3(0, 0.0, 0), Vector3(0.08, 0.1, 0.07), SKIN)
		if not l.has("skirt"):
			add.call("legU" + side, Vector3(0, -0.21, 0), Vector3(0.15, 0.44, 0.15), hose)
			add.call("legL" + side, Vector3(0, -0.22, 0), Vector3(0.13, 0.44, 0.13), hose)
		add.call("legL" + side, Vector3(0, -0.44, 0.05), Vector3(0.11, 0.07, 0.22), SHOE)
	if l.has("gown"):
		add.call("skirt", Vector3(0, -0.22, 0), Vector3(w + 0.06, 0.46, d + 0.08), String(l.gown))
	if l.has("skirt"):
		add.call("skirt", Vector3(0, -0.2, 0), Vector3(w + 0.08, 0.46, d + 0.1), String(l.skirt))
		add.call("hem", Vector3(0, -0.2, 0), Vector3(w + 0.14, 0.4, d + 0.16), String(l.skirt))
	return out


static func hold_boxes(name: String) -> Array:
	if name == "" or not HOLDS.has(name):
		return []
	var h: Dictionary = HOLDS[name]
	return (h.get("boxes", []) as Array).map(func(bx: Array) -> Array:
		return [String(h.on), bx[0], bx[1], bx[3], bx[2], bx.size() > 4 and bool(bx[4])])


static func placed(f: Dictionary, s: Dictionary) -> Array:
	var fr := frames(f, s)
	var out: Array = []
	for bx: Array in kit(f) + hold_boxes(String(s.hold)):
		var t: Transform3D = fr[String(bx[0])] * Transform3D(Basis.from_euler(bx[4]) * Basis.from_scale(bx[2]), bx[1])
		out.append([t, Color(String(bx[3])), bool(bx[5])])
	if f.has("ribbon") and String(s.hold) == "ribbon":
		out.append_array(ribbon((fr.handL as Transform3D).origin, _v3(f.ribbon.pole), Color(String(f.ribbon.col))))
	return out


static func ribbon(hand: Vector3, pole: Vector3, col: Color) -> Array:
	var flat := Vector3(hand.x - pole.x, 0, hand.z - pole.z).normalized()
	var top := pole + flat * RIBBON_OFF_THE_POLE
	var mid := top.lerp(hand, RIBBON_MID) + Vector3(0, -RIBBON_SAG, 0)
	var out: Array = []
	for seg: Array in [[top, mid], [mid, hand + Vector3(0, 0.02, 0)]]:
		var a: Vector3 = seg[0]
		var d: Vector3 = (seg[1] as Vector3) - a
		var up := Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.RIGHT
		var basis := Basis.looking_at(d.normalized(), up) * Basis.from_scale(Vector3(RIBBON_W, RIBBON_T, d.length()))
		out.append([Transform3D(basis, a + d / 2.0), col, false])
	return out


static func hand(f: Dictionary, side: String, second := false) -> Vector3:
	return (frames(f, state_of(f, second))["hand" + side] as Transform3D).origin


static func flame_boxes(fire: Dictionary) -> Array:
	var at := _v3(fire.at)
	var r := float(fire.get("r", 0.3))
	var h := float(fire.get("h", r * 2.6))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(roundi(at.x * 100.0), roundi(at.y * 100.0), roundi(at.z * 100.0)))
	var spread: Vector3 = _v3(fire.spread) if fire.has("spread") else Vector3(r, 0, r)
	var tongues := clampi(roundi((spread.x + spread.z) * 7.0), 1, 18)
	var out: Array = []
	for k in tongues:
		var base := at + (Vector3(rng.randf_range(-spread.x, spread.x), 0, rng.randf_range(-spread.z, spread.z)) if tongues > 1 else Vector3.ZERO)
		var tall := h * rng.randf_range(0.55, 1.0)
		var lean := Vector3(rng.randf_range(-0.25, 0.25), rng.randf() * TAU, rng.randf_range(-0.25, 0.25))
		var wide := r * rng.randf_range(0.35, 0.6) if tongues > 1 else r
		var y := 0.0
		for layer in 4:
			var lh: float = tall * [0.32, 0.3, 0.24, 0.16][layer]
			var lw: float = wide * [1.0, 0.78, 0.52, 0.28][layer]
			var up := Basis.from_euler(lean)
			var c := base + up * Vector3(0, y + lh / 2.0, 0)
			out.append([Transform3D(up * Basis.from_scale(Vector3(lw, lh, lw * 0.8)), c), Color(String(FLAME[layer if tongues > 1 or layer > 0 else 1])), true])
			y += lh * 0.86
	return out


func setup(past: Dictionary, era_world_: EraWorld) -> Figures:
	name = "Figures"
	era_world = era_world_
	var sh := Shader.new()
	sh.code = SHADER % BhMat.HEADER
	material = ShaderMaterial.new()
	material.shader = sh
	for f: Dictionary in past.get("figures", []):
		var fig := Figure.new()
		fig.data = f
		fig.now = state_of(f)
		fig.then = state_of(f, true)
		var era := int(f.get("era", Era.PAST))
		var placed_ := placed(f, fig.now)
		fig.count = maxi(placed_.size(), placed(f, fig.then).size())
		fig.first = _reserve(era, "", fig.count)
		_put(era, "", fig.first, placed_)
		if String(HOLDS.get(fig.now.hold, {}).get("thing", "")) == "lantern":
			_lantern(fig, era)
		figures.append(fig)
	for d: Dictionary in past.get("fires", []):
		var fire := Fire.new()
		fire.data = d
		fire.shapes = flame_boxes(d)
		var era := int(d.get("era", Era.PAST))
		var roof := String(d.get("roof", ""))
		fire.first = _reserve(era, roof, fire.shapes.size())
		fire.count = fire.shapes.size()
		_put(era, roof, fire.first, fire.shapes)
		if float(d.get("light", 0.0)) > 0.0:
			var at := _v3(d.at)
			fire.light = Lamp.omni(at + Vector3(0, float(d.get("h", 0.8)) * 0.5, 0), FIRE_LIGHT, float(d.light), FIRE_RANGE, 1.2)
			add_child(fire.light)
			if era_world:
				era_world.add_light(fire.light, era, Vector2(at.x, at.z))
		fires.append(fire)
	_commit()
	return self


func _reserve(era: int, roof: String, n: int) -> int:
	var key := "%d|%s" % [era, roof]
	if not groups.has(key):
		groups[key] = { "era": era, "roof": roof, "items": [] }
	var items: Array = groups[key].items
	var first := items.size()
	for i in n:
		items.append([])
	return first


func _put(era: int, roof: String, first: int, boxes: Array) -> void:
	var items: Array = groups["%d|%s" % [era, roof]].items
	for i in boxes.size():
		items[first + i] = boxes[i]


func _commit() -> void:
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	for key: String in groups:
		var g: Dictionary = groups[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = box
		mm.instance_count = (g.items as Array).size()
		var mi := MultiMeshInstance3D.new()
		mi.name = "Light_" + key.replace("|", "_")
		mi.multimesh = mm
		mi.material_override = material
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		g.node = mi
		if era_world:
			era_world.add_node(mi, int(g.era))
		else:
			mi.set_instance_shader_parameter("bh_era", Era.shown(int(g.era), false))
		for i in (g.items as Array).size():
			_write(g, i)


func _write(g: Dictionary, i: int) -> void:
	var it: Array = g.items[i]
	var mm := (g.node as MultiMeshInstance3D).multimesh
	if it.is_empty():
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
		return
	mm.set_instance_transform(i, it[0])
	mm.set_instance_color(i, it[1])
	mm.set_instance_custom_data(i, Color(RAW if it[2] else 0.0, FLAME_GLOW if it[2] else 1.0, 0, 0))


func roof_nodes() -> Dictionary:
	var out := {}
	for key: String in groups:
		var g: Dictionary = groups[key]
		if String(g.roof) != "":
			out[String(g.roof)] = g.node
	return out


func _lantern(fig: Figure, era: int) -> void:
	fig.thing = LanternLook.old_lantern()
	fig.thing.name = "ReevesLantern"
	add_child(fig.thing)
	fig.thing_at = _thing_at(fig.data, fig.now)
	fig.thing.transform = fig.thing_at
	for n: Node in fig.thing.find_children("*", "GeometryInstance3D", true, false):
		if era_world:
			era_world.add_node(n as GeometryInstance3D, era)
	fig.thing.get_node("GlassDark").visible = false
	var l := fig.thing.get_node("Light") as OmniLight3D
	l.light_energy = LANTERN_LIGHT
	l.omni_range = LANTERN_REACH
	if era_world:
		era_world.add_light(l, era, Vector2(fig.thing_at.origin.x, fig.thing_at.origin.z))


static func _thing_at(f: Dictionary, s: Dictionary) -> Transform3D:
	var fr := frames(f, s)
	return Transform3D(Basis(Vector3.UP, float(s.yaw)), (fr.hands as Transform3D).origin + LANTERN_DROP)


func breathe() -> bool:
	if breathed:
		return false
	breathed = true
	breath = 0.0
	return true


func breathing() -> bool:
	return breathed and breath < 1.0


func _process(dt: float) -> void:
	advance(dt)


func advance(dt: float) -> void:
	if not breathing():
		return
	breath = minf(1.0, breath + dt / BREATH_T)
	var k := smoothstep(0.0, 1.0, breath)
	for fig: Figure in figures:
		if not fig.data.has("then"):
			continue
		var s := _between(fig.now, fig.then, k)
		var era := int(fig.data.get("era", Era.PAST))
		var g: Dictionary = groups["%d|" % era]
		var boxes := placed(fig.data, s)
		for i in fig.count:
			g.items[fig.first + i] = boxes[i] if i < boxes.size() else []
			_write(g, fig.first + i)
		if fig.thing and fig.now.hold != fig.then.hold:
			fig.thing.position = fig.thing_at.origin + Vector3(0, -LANTERN_SINK * k * k, 0)
			fig.thing.visible = k < 1.0
			(fig.thing.get_node("Light") as OmniLight3D).light_energy = LANTERN_LIGHT * (1.0 - k)
	for fire: Fire in fires:
		if String(fire.data.get("then", "")) != "out":
			continue
		var era := int(fire.data.get("era", Era.PAST))
		var g: Dictionary = groups["%d|%s" % [era, String(fire.data.get("roof", ""))]]
		var at := _v3(fire.data.at)
		for i in fire.count:
			var t: Transform3D = fire.shapes[i][0]
			var shrunk := Transform3D(t.basis.scaled(Vector3(1.0, 1.0 - k, 1.0)), at + (t.origin - at) * Vector3(1.0, 1.0 - k, 1.0))
			g.items[fire.first + i] = [shrunk, fire.shapes[i][1], true] if k < 1.0 else []
			_write(g, fire.first + i)
		if fire.light:
			fire.light.light_energy = float(fire.data.light) * (1.0 - k)


static func _between(a: Dictionary, b: Dictionary, k: float) -> Dictionary:
	if k >= 1.0:
		return b
	var pa: Dictionary = a.p
	var pb: Dictionary = b.p
	var mixed := {}
	for key: String in ["torso", "head", "armUL", "armLL", "armUR", "armLR", "legUL", "legLL", "legUR", "legLR", "root"]:
		var qa := Basis.from_euler(pa.get(key, Vector3.ZERO)).get_rotation_quaternion()
		var qb := Basis.from_euler(pb.get(key, Vector3.ZERO)).get_rotation_quaternion()
		mixed[key] = Basis(qa.slerp(qb, k)).get_euler()
	mixed.hip = lerpf(float(pa.get("hip", HIP)), float(pb.get("hip", HIP)), k)
	mixed.lift = lerpf(float(pa.get("lift", 0.0)), float(pb.get("lift", 0.0)), k)
	return { "pose": b.pose, "p": mixed, "at": (a.at as Vector3).lerp(b.at, k), "yaw": lerp_angle(float(a.yaw), float(b.yaw), k),
		"hold": a.hold if k < 0.5 else b.hold }
