extends RefCounted
## The sealed door's lock (MonkLock): four brothers before it, turned a quarter at a time; the way each must face told
## by the abbots' coffins in the old tomb's vault (the west abbot carries the sign of the one who faces west...).

var b: MapBuilder


func setup() -> void:
	b = MapBuilder.build(MapLayout.load_file("res://assets/maps/hallowmere.json"))


func test_the_vault_holds_three_rows_of_three_and_its_abbots_say_the_ways() -> String:
	var ml := MonkLock.new().setup(b.quest, null, 3)
	var err := ""
	var coffins: Array = b.quest.tomb.coffins
	var keys := {}
	for i in coffins.size():
		var k := String(coffins[i].key)
		if k != "":
			keys[k] = i
	if coffins.size() != 9 or keys.size() != 4:
		err = "%d coffins, abbots %s" % [coffins.size(), keys]
	else:
		var c: Dictionary = coffins[keys.W]
		var e: Dictionary = coffins[keys.E]
		var n: Dictionary = coffins[keys.N]
		var s: Dictionary = coffins[keys.S]
		if not ((c.at as Vector3).x < (n.at as Vector3).x and (e.at as Vector3).x > (n.at as Vector3).x and (n.at as Vector3).z < (s.at as Vector3).z):
			err = "the abbots aren't on their sides"
		for d: String in keys:
			var brother: int = ml.want.find(MonkLock.DIRS.find(d))
			if err == "" and ml.signs[keys[d]] != MonkLock.MONKS[brother].sym:
				err = "the %s abbot says %s, but the %s faces %s" % [d, ml.signs[keys[d]], MonkLock.MONKS[brother].name, d]
	var grid := b.full_grid()
	for i in coffins.size():
		var f: Vector3 = coffins[i].foot
		var can := false
		for k in 24:
			var p := f + Vector3(cos(TAU * k / 24.0), 0, sin(TAU * k / 24.0)) * 0.95
			if grid.is_clear(p.x, p.z, 0.3) and not ml.near(Vector3(p.x, 0, p.z)).is_empty():
				can = true
		if err == "" and not can:
			err = "coffin %d's sign can't be read" % i
	ml.free()
	var tomb_door := b.gates.filter(func(g: Dictionary) -> bool: return int(g.id) == MapBuilder.TOMB_DOOR)
	if err == "" and (tomb_door.is_empty() or String(tomb_door[0].lock) != "latch"):
		err = "the tomb's doors: %s" % [tomb_door]
	return err


func test_the_four_turned_right_open_the_lock() -> String:
	var ml := MonkLock.new().setup(b.quest, null, 7)
	var err := ""
	var grid := b.full_grid()
	for i in 4:
		var p: Vector3 = ml.statues[i]
		var reach := false
		for k in 16:
			var q := p + Vector3(cos(TAU * k / 16.0), 0, sin(TAU * k / 16.0)) * 1.1
			if grid.is_clear(q.x, q.z, 0.3) and String(ml.near(Vector3(q.x, 0, q.z)).get("prompt", "")).begins_with("TURN THE"):
				reach = true
		if not reach:
			err = "statue %d can't be turned from anywhere" % i
	if err == "" and ml.is_set():
		err = "set at the start"
	for i in 4:
		var guard := 0
		while int(ml.facing[i]) != int(ml.want[ml.stand[i]]) and guard < 8:
			ml.turn(i)
			ml.update(MonkLock.TURN_T + 0.1)
			guard += 1
	if err == "" and not ml.solved:
		err = "facing %s, want %s: not solved" % [ml.facing, ml.want]
	ml.free()
	return err
