extends RefCounted
## The fletcher's table at the camp (user: "a craft arrows option at camp that costs like 750"): it's built
## by the camp, E there fills the quiver for its price, not with a full quiver or short of points.

func test_the_camp_has_a_fletcher() -> String:
	var b := MapBuilder.build(MapLayout.load_file("res://assets/maps/hallowmere.json"))
	var f := Fletcher.new().setup(b.quest)
	if f.table.is_empty():
		return "no fletcher's table on the map"
	var fire := Vector2(2, 48)
	var at: Vector2 = b.quest.fletcher.at
	if at.distance_to(fire) > 6.0:
		return "the table is %.1f m from the campfire" % at.distance_to(fire)
	if not f.near(Vector3(at.x, 0, float(f.table[3]) + 0.5)) or f.near(Vector3(at.x, 0, float(f.table[3]) + 2.0)):
		return "its reach is off"
	return ""


func test_crafting_fills_the_quiver_for_its_price() -> String:
	var pl := Player.new()
	var quiver := int(pl.bow.quiver)
	pl.ammo = 5
	var r := Fletcher.craft(pl, 700)
	if r.error != "NOT ENOUGH POINTS" or pl.ammo != 5:
		return "short of points: %s, ammo %d" % [r, pl.ammo]
	r = Fletcher.craft(pl, 1000)
	if r.error != "" or int(r.spent) != Fletcher.COST or pl.ammo != quiver or int(r.made) != quiver - 5:
		return "crafting: %s, ammo %d of %d" % [r, pl.ammo, quiver]
	r = Fletcher.craft(pl, 1000)
	if r.error != "QUIVER FULL" or int(r.spent) != 0:
		return "with a full quiver: %s" % r
	return ""
