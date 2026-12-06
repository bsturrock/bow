extends RefCounted
## The sealed door's lock (MonkLock): four brothers before it, turned a quarter at a time; the way each must face shown
## by the figures in the abbots' tombs in the old tomb's vault (the west abbot's niche holds the one who faces west...).

var b: MapBuilder


func setup() -> void:
	b = MapBuilder.build(MapLayout.load_file("res://assets/maps/hallowmere.json"))


func test_the_vault_holds_three_rows_of_three_and_its_abbots_show_the_ways() -> String:
	var ml := MonkLock.new().setup(b.quest, null, 3)
	var err := ""
	var tombs: Array = b.quest.tomb.tombs
	var keys := {}
	for i in tombs.size():
		var k := String(tombs[i].key)
		if k != "":
			keys[k] = i
	if tombs.size() != 9 or keys.size() != 4:
		err = "%d tombs, abbots %s" % [tombs.size(), keys]
	else:
		var w: Vector3 = tombs[keys.W].niche
		var e: Vector3 = tombs[keys.E].niche
		var n: Vector3 = tombs[keys.N].niche
		var s: Vector3 = tombs[keys.S].niche
		if not (w.x < n.x and e.x > n.x and n.z < s.z):
			err = "the abbots aren't on their sides"
		for d: String in keys:
			var brother: int = ml.want.find(MonkLock.DIRS.find(d))
			if err == "" and int(ml.figures[keys[d]]) != brother:
				err = "the %s abbot's niche holds the %s, but the %s faces %s" % [d, MonkLock.MONKS[ml.figures[keys[d]]].name,
					MonkLock.MONKS[brother].name, d]
	# room to walk between and round them all: every tomb's front can be stood before, and the lanes are clear
	var grid := b.full_grid()
	for i in tombs.size():
		var p: Vector3 = (tombs[i].niche as Vector3) + Vector3(0, 0, 1.0)
		if err == "" and not grid.is_clear(p.x, p.z, 0.3):
			err = "nowhere to stand before tomb %d" % i
		for side: float in [-1.25, 1.25]:
			var q := Vector3(p.x + side, 0, (tombs[i].niche as Vector3).z - 0.4)
			if err == "" and not grid.is_clear(q.x, q.z, 0.3):
				err = "no lane beside tomb %d at %s" % [i, q]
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
