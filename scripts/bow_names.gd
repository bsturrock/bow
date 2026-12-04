class_name BowNames
extends RefCounted
## A name for the bow each time the Odditron gives it a power. Built from its powers: the newest gives the
## name's root, the others its colour, over a church's words and a few that came from somewhere else (the
## machine's). Never the same as the last.

## per perk: a compound's root, adjectives, and a "... of the" tail
const WORDS := {
	"ember": { "root": ["Cinder", "Pyre", "Ash", "Ember", "Censer"], "adj": ["Ashen", "Kindled", "Smouldering", "Burning", "Cindered"],
		"tail": ["the Pyre", "the Last Embers", "the Burning Choir", "Ash and Psalm"] },
	"rime": { "root": ["Hoar", "Rime", "Winter", "Frost", "Glass"], "adj": ["Frostbound", "Winterborn", "Hoarfrost", "Glacial", "Pale"],
		"tail": ["the Long Winter", "the Frozen Saints", "the White Vigil", "Still Water"] },
	"livewire": { "root": ["Storm", "Thunder", "Arc", "Tempest", "Wrath"], "adj": ["Stormwrought", "Galvanic", "Thundering", "Crackling", "Voltaic"],
		"tail": ["the Storm", "the Tenth Thunder", "the Wrathful Sky", "the Lightning Saint"] },
	"splinter": { "root": ["Thrice", "Trine", "Many", "Choir", "Triad"], "adj": ["Threefold", "Triune", "Manifold", "Thrice-Blessed", "Splintered"],
		"tail": ["the Trinity", "Three Martyrs", "the Many", "the Threefold Way"] },
	"lance": { "root": ["Spear", "Nail", "Thorn", "Pike", "Lance"], "adj": ["Piercing", "Unbroken", "Impaling", "Longinus'", "Pinioning"],
		"tail": ["the Nail", "the Holy Lance", "the Pierced Heart", "Seven Swords"] },
	"acid": { "root": ["Blight", "Gall", "Bile", "Rot", "Venom"], "adj": ["Caustic", "Blighted", "Corroding", "Festering", "Bitter"],
		"tail": ["the Bitter Cup", "the Seventh Plague", "Wormwood", "the Poisoned Well"] },
	"rift": { "root": ["Rift", "Star", "Void", "Halo", "Ray"], "adj": ["Radiant", "Starborn", "Unmade", "Riven", "Lucent"],
		"tail": ["the Riven Sky", "the Open Heaven", "the Last Light", "the First Dawn"] },
	"homing": { "root": ["Seeker", "Hound", "Psalm", "Shepherd", "Finder"], "adj": ["Seeking", "Unerring", "Hunting", "Faithful", "Guiding"],
		"tail": ["the Lost Sheep", "the Good Shepherd", "the Guiding Star", "the Hound of Heaven"] },
	"ricochet": { "root": ["Echo", "Carom", "Answer", "Return", "Rebound"], "adj": ["Returning", "Answering", "Wandering", "Echoing", "Errant"],
		"tail": ["the Second Coming", "the Answered Prayer", "the Echoing Nave", "the Prodigal"] },
	"reaper": { "root": ["Reaper", "Harvest", "Scythe", "Sickle", "Tithe"], "adj": ["Reaping", "Harvesting", "Grim", "Gleaning", "Soul-Bound"],
		"tail": ["the Harvest", "the Pale Rider", "the Last Sheaf", "the Gathered Souls"] },
	"trinity": { "root": ["Trinity", "Triune", "Godhead", "Crown", "Tri"], "adj": ["Thrice-Met", "Converging", "Triune", "Holy", "Gathering"],
		"tail": ["the Holy Trinity", "Father, Son and Ghost", "the Three in One", "the Meeting Place"] },
	"graviton": { "root": ["Weight", "Grave", "Mass", "Pull", "Undertow"], "adj": ["Crushing", "Leaden", "Unbearable", "Sinking", "Heavy-Laden"],
		"tail": ["the Fall", "the Millstone", "the Weight of Sin", "the Abyss"] },
	"gambler": { "root": ["Gambler", "Wager", "Dice", "Lot", "Fortune"], "adj": ["Lucky", "Reckless", "Fortunate", "Doubling", "High-Staking"],
		"tail": ["the Cast Lots", "the Thirty Pieces", "Fortune's Wheel", "the Last Wager"] },
	"overload": { "root": ["Surge", "Charge", "Spark", "Dynamo", "Volt"], "adj": ["Overcharged", "Surging", "Brimming", "Charged", "Fifth-Struck"],
		"tail": ["the Fifth Seal", "the Gathering Storm", "the Breaking Dam", "the Full Measure"] },
	"deadeye": { "root": ["Eye", "Watcher", "Far", "Sight", "Steady"], "adj": ["Far-Seeing", "Patient", "Watchful", "Steady", "Long-Sighted"],
		"tail": ["the Long Watch", "the Far Hill", "the Patient Eye", "the Watchtower"] },
	"trailblazer": { "root": ["Wake", "Path", "Way", "Track", "Furrow"], "adj": ["Trailing", "Blazing", "Wayward", "Scorched", "Pathfinding"],
		"tail": ["the Burning Road", "the Narrow Way", "the Long Road", "the Way of Sorrows"] },
	"shrapnel": { "root": ["Shard", "Sliver", "Splinter", "Shiver", "Flint"], "adj": ["Shattering", "Splintering", "Shivered", "Riven", "Broken"],
		"tail": ["the Broken Bread", "the Shattered Glass", "the Sundered Veil", "a Thousand Pieces"] },
	"void": { "root": ["Void", "Hollow", "Abyss", "Null", "Maw"], "adj": ["Hollow", "Starless", "Devouring", "Empty", "Unmade"],
		"tail": ["the Abyss", "the Outer Dark", "the Empty Tomb", "the Hungering Deep"] },
	"barrage": { "root": ["Volley", "Hail", "Storm", "Rain", "Torrent"], "adj": ["Hailing", "Raining", "Relentless", "Pouring", "Unceasing"],
		"tail": ["the Rain of Arrows", "the Hail of Heaven", "the Forty Days", "the Flood"] },
	"powder": { "root": ["Brim", "Ruin", "Doom", "Blast", "Sulphur"], "adj": ["Brimstone", "Sundering", "Volatile", "Thunderous", "Shattering"],
		"tail": ["Brimstone", "the Seventh Seal", "the Last Trumpet", "the Breaking"] },
}
const SUFFIX := ["hymn", "psalm", "vigil", "song", "rite", "bane", "saint", "caller", "mourn", "fall", "kiss"]
const NOUN := ["Psalm", "Hymn", "Litany", "Vespers", "Requiem", "Covenant", "Benediction", "Seraph", "Herald", "Vigil", "Penitent",
	"Apostle", "Martyr", "Canticle", "Sacrament", "Absolution", "Reliquary", "Communion", "Gospel", "Anointed"]
const ALIEN := ["the Fallen Star", "the Hollow Sky", "the Far Light", "the Silent Star", "the Drowned Star", "the Pale Light",
	"the Watchers", "the Star Below the Lake"]


## A name for a bow with `perks` (in the order given; the last the newest). `rnd`: the dice, 0..1.
static func make(perks: Array, rnd: Callable = randf, last := "") -> String:
	if perks.is_empty():
		return ""
	for _try in 8:
		var n := _one(perks, rnd)
		if n != last:
			return n
	return _one(perks, rnd)


static func _pick(a: Array, rnd: Callable) -> String:
	return String(a[mini(int(float(rnd.call()) * a.size()), a.size() - 1)])


static func _compound(id: String, rnd: Callable) -> String:
	var root := _pick(WORDS[id].root, rnd)
	var suf := _pick(SUFFIX, rnd)
	if root.to_lower().ends_with(suf.substr(0, 1)):
		suf = _pick(SUFFIX, rnd)
	return root + suf


static func _one(perks: Array, rnd: Callable) -> String:
	var new: String = perks[-1]
	var older: Array = perks.slice(0, perks.size() - 1)
	var w: Dictionary = WORDS[new]
	match perks.size():
		1:
			match int(float(rnd.call()) * 3.0):
				0:
					return "%s %s" % [_pick(w.adj, rnd), _pick(NOUN, rnd)]
				1:
					return "The %s" % _compound(new, rnd)
				_:
					return "%s of %s" % [_pick(NOUN, rnd), _pick(w.tail + ALIEN, rnd)]
		2:
			var o: Dictionary = WORDS[older[0]]
			if float(rnd.call()) < 0.5:
				return "%s, %s %s" % [_compound(new, rnd), _pick(o.adj, rnd), _pick(NOUN, rnd)]
			return "%s %s of %s" % [_pick(w.adj, rnd), _pick(NOUN, rnd), _pick(o.tail, rnd)]
		_:
			var a: Dictionary = WORDS[older[0]]
			var b: Dictionary = WORDS[older[1]]
			if float(rnd.call()) < 0.5:
				return "%s, %s %s of %s" % [_compound(new, rnd), _pick(a.adj, rnd), _pick(NOUN, rnd), _pick(b.tail, rnd)]
			return "%s, %s of %s" % [_compound(new, rnd), _pick(NOUN, rnd), _pick(ALIEN, rnd)]
