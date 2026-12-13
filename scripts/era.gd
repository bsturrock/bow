class_name Era

const PAST := 1
const BEFORE := 2
const AFTER := 4
const PRESENT := BEFORE | AFTER
const ALWAYS := PAST | PRESENT


static func shown(tag: int, done: bool) -> Vector2:
	var t := ALWAYS if tag == 0 else tag
	return Vector2(1.0 if t & PAST else 0.0, 1.0 if t & (AFTER if done else BEFORE) else 0.0)


static func distinct(tag: int) -> int:
	return 0 if tag == ALWAYS else tag


static func in_present(d: Dictionary, done := false) -> bool:
	return shown(int(d.get("era", 0)), done).y > 0.5


static func meet(a: int, b: int) -> bool:
	for done: bool in [false, true]:
		var both := shown(a, done) * shown(b, done)
		if both.x + both.y > 0.0:
			return true
	return false
