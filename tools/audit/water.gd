extends SceneTree
## What stands in the water (cleanup pass): pieces whose middle is over a water rect, by the line that made them.
func _init() -> void:
	MapBuilder.trace = true
	var b := MapBuilder.build(MapLayout.load_file("res://assets/maps/hallowmere.json"))
	var water := b.pieces.filter(func(p: Dictionary) -> bool: return p.kind == "water")
	var hits := {}
	for p: Dictionary in b.pieces:
		if p.kind in ["water", "ground", "pad", "weed", "tussock", "glow", "path", "tuft"]:
			continue
		var c := Vector2.INF
		if p.has("rect"):
			c = Vector2((float(p.rect[0]) + float(p.rect[2])) / 2.0, (float(p.rect[1]) + float(p.rect[3])) / 2.0)
		elif p.has("at"):
			c = Vector2(float(p.at[0]), float(p.at[2])) if (p.at as Array).size() == 3 else Vector2(float(p.at[0]), float(p.at[1]))
		for w: Dictionary in water:
			var r: Array = w.rect
			if c.x > float(r[0]) + 0.6 and c.x < float(r[2]) - 0.6 and c.y > float(r[1]) + 0.6 and c.y < float(r[3]) - 0.6:
				var k := "%s %s %s" % [p.group, p.kind, p.get("src", p.get("name", ""))]
				if not hits.has(k):
					hits[k] = [0, c]
				hits[k][0] += 1
				break
	for k: String in hits:
		print("  %s  x%d  e.g. %s" % [k, hits[k][0], hits[k][1]])
	quit()
