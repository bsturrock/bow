class_name Ranks
extends RefCounted


static func rank_of(w: Dictionary, key: String) -> int:
	return int(w.get("ranks", {}).get(key, 0))


static func level(w: Dictionary) -> int:
	var n := 0
	for key: String in w.get("ranks", {}):
		n += int(w.ranks[key])
	return n


static func top(ladder: Dictionary, key: String) -> int:
	return (ladder.stats[key].ranks as Array).size()


static func max_level(ladder: Dictionary) -> int:
	var n := 0
	for key: String in ladder.stats:
		n += top(ladder, key)
	return n


static func cost(w: Dictionary, ladder: Dictionary) -> int:
	var lv := level(w)
	return 0 if lv >= max_level(ladder) else int(ladder.first) + int(ladder.step) * lv


static func next_rank(ladder: Dictionary, w: Dictionary, key: String) -> Dictionary:
	var ranks: Array = ladder.stats[key].ranks
	var n := rank_of(w, key)
	return ranks[n] if n < ranks.size() else {}


static func bump(ladder: Dictionary, w: Dictionary, key: String) -> Dictionary:
	var r := next_rank(ladder, w, key)
	if r.is_empty():
		return {}
	if not w.has("ranks"):
		w.ranks = {}
	w.ranks[key] = rank_of(w, key) + 1
	return r


static func apply_owned(w: Dictionary, ladder: Dictionary) -> void:
	for key: String in w.get("ranks", {}):
		for i in int(w.ranks[key]):
			apply(w, ladder.stats[key].ranks[i])


static func apply(w: Dictionary, mod: Dictionary) -> void:
	var s: Dictionary = mod.get("set", {})
	for k: String in s:
		w[k] = s[k]
	var add: Dictionary = mod.get("add", {})
	for k: String in add:
		w[k] = w[k] + add[k]
	var lo: Dictionary = mod.get("min", {})
	for k: String in lo:
		w[k] = maxi(int(w[k]), int(lo[k]))
