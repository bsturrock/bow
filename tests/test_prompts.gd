extends RefCounted

const VERBS := ["CALL", "CLIMB", "CRAFT", "DIG", "DIP", "DRAW", "FIT", "GIVE", "HAMMER", "HANG", "HOLD", "LAY", "LIFT", "LOOK", "LOOP", "LOWER", "MAKE",
	"OFFER", "OPEN", "PLACE", "PLAY", "PRISE", "PULL", "PUT", "RAISE", "READ", "RING", "SMASH", "STAND", "STUDY", "TAKE",
	"TOUCH", "TRY", "TURN", "UNLOCK", "USE", "WORK"]
const KEY_HINTS := ["E   PUT THE CHART DOWN", "E   STEP BACK", "1 - 6   PLAY      E   STEP BACK", "CLICK OR 1 - %d   UPGRADE      E   CLOSE",
	"A D   CHOOSE A DIAL      W S   TURN IT      E   TRY THE HANDLE      ESC   STEP BACK"]
const SPARED := ["res://scripts/demos.gd"]


func _scripts(dir: String) -> Array:
	var out: Array = []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd") and not SPARED.has(dir.path_join(f)):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		out += _scripts(dir.path_join(d))
	return out


func _literals(key: String) -> Array:
	var re := RegEx.create_from_string("\"%s\":\\s*\"([^\"]*)\"" % key)
	var out: Array = []
	for path: String in _scripts("res://scripts"):
		for m in re.search_all(FileAccess.get_file_as_string(path)):
			out.append([path.get_file(), m.get_string(1)])
	return out


func test_a_prompt_names_what_e_does_and_never_tells_the_world() -> String:
	var bad: Array = []
	var seen := 0
	for hit: Array in _literals("prompt"):
		var text := String(hit[1])
		seen += 1
		if text.contains("·"):
			bad.append(hit)
		elif text != "" and not KEY_HINTS.has(text) and not VERBS.has(text.get_slice(" ", 0)):
			bad.append(hit)
	if seen < 30:
		return "only %d prompt literals found: the scan has gone blind" % seen
	return "" if bad.is_empty() else "prompts that aren't an action: %s" % [bad]


func test_quest_events_carry_no_text_to_pop() -> String:
	var re := RegEx.create_from_string("\\{[^}\\n]*\"popup\":")
	var bad: Array = []
	for path: String in _scripts("res://scripts"):
		if re.search(FileAccess.get_file_as_string(path)):
			bad.append(path.get_file())
	return "" if bad.is_empty() else "events still carry popup text in %s" % [bad]
