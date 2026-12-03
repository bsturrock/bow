class_name Grey
extends RefCounted
## Flat greybox materials in the game's own shader (BhMat), one per colour and occlusion kind.
## occl "cut": slices down with its building; "tree": dithers out in front of the hunter.

static var _mats := {}


static func mat(color: String, occl := "", vc := false) -> ShaderMaterial:
	var key := "%s|%s|%s" % [color, occl, vc]
	if not _mats.has(key):
		_mats[key] = BhMat.make(BhMat.info({ "color": color }), vc, false, true, [], occl)
	return _mats[key]


## Something that gives off light: a lantern's glass, flames.
static func glow(color: String) -> ShaderMaterial:
	var key := "glow|" + color
	if not _mats.has(key):
		_mats[key] = BhMat.make(BhMat.info({ "color": color, "emissive": color, "emissiveIntensity": 1.6 }), false, false, false, [])
	return _mats[key]


## Stained glass: lit a little by its own colour (the day behind it); `cut` with its building's walls.
static func glass(color: String, cut := true) -> ShaderMaterial:
	var key := "glass|%s|%s" % [color, cut]
	if not _mats.has(key):
		_mats[key] = BhMat.make(BhMat.info({ "color": color, "emissive": color, "emissiveIntensity": 0.55 }), true, false, true, [],
			"cut" if cut else "")
	return _mats[key]


## A water surface: the lake's teal glow (it breathes in Slice), the river darker, the bog murky.
static func water(kind: String) -> ShaderMaterial:
	var key := "water|" + kind
	if not _mats.has(key):
		var over: Dictionary = {
			"lake": { "color": "#0f2c33", "emissive": "#0d5a5a", "emissiveIntensity": 0.5, "anim": "lake" },
			"river": { "color": "#123a40", "emissive": "#0b3a3e", "emissiveIntensity": 0.25 },
			"bog": { "color": "#1f281f", "emissive": "#1a2a14", "emissiveIntensity": 0.2 },
		}.get(kind, {})
		_mats[key] = BhMat.make(BhMat.info(over), false, false, true, [])
	return _mats[key]
