# Pure value-only strategy for Tony's basketball skills and passing decisions.
# Never inspects Nodes, secret identities, or opponent hands.
class_name TonyPolicy
extends RefCounted

static func _row(view: Dictionary, key: Variant) -> Dictionary:
	return SimbaPolicy.body(view, key)

static func _owner_seat(view: Dictionary, key: Variant) -> int:
	if typeof(key) == TYPE_INT: return key
	return int(_row(view, key).get("controller", -1))

static func allied(view: Dictionary, key: Variant) -> bool:
	if typeof(key) == typeof(view.actor) and key == view.actor: return true
	var a_seat = _owner_seat(view, view.actor)
	var b_seat = _owner_seat(view, key)
	if a_seat >= 0 and a_seat == b_seat: return true
	if view.get("mode", "") == GameModes.FREE_FOR_ALL: return false
	var own = _row(view, a_seat)
	var other = _row(view, b_seat)
	if own.is_empty() or other.is_empty(): return false
	var a = own.get("identity", "")
	var b = other.get("identity", "")
	return (a in ["主公", "忠臣"] and b in ["主公", "忠臣"]) or (a == "反贼" and b == "反贼")

static func _is_mountain(view: Dictionary, key: Variant) -> bool:
	var row = _row(view, key)
	return typeof(key) == TYPE_STRING and row.get("kind", -1) == UnitRegistry.Kind.MOUNTAIN

static func choose_give_target(view: Dictionary, candidate_keys: Array) -> int:
	var best := -1
	var best_score := -2147483648
	for i in candidate_keys.size():
		var key = candidate_keys[i]
		var row = _row(view, key)
		if row.is_empty(): continue
		if row.get("playing_basketball", false): continue
		var enemy_bonus = 0 if allied(view, key) else 1000
		var score = enemy_bonus - int(row.get("hp", 4))
		if score > best_score:
			best_score = score
			best = i
	return best

static func should_start_match(view: Dictionary, participant_keys: Array) -> bool:
	if participant_keys.is_empty(): return false
	if view.get("mode", "") == GameModes.FREE_FOR_ALL: return true
	for key in participant_keys:
		if not allied(view, key): return true
	return false

static func choose_match_initial_pass(view: Dictionary, candidate_keys: Array, marks: int) -> Dictionary:
	if marks <= 0 or candidate_keys.is_empty():
		return {"index": -1, "amount": 0}
	var best := -1
	var best_score := -2147483648
	for i in candidate_keys.size():
		var key = candidate_keys[i]
		if allied(view, key): continue
		var row = _row(view, key)
		if row.is_empty(): continue
		var score = 1000 + int(row.get("basketball_marks", 0)) * 10 - int(row.get("hp", 4))
		if score > best_score:
			best_score = score
			best = i
	if best < 0:
		return {"index": -1, "amount": 0}
	return {"index": best, "amount": marks}

static func choose_match_forced_pass(view: Dictionary, candidate_keys: Array) -> int:
	if candidate_keys.is_empty(): return -1
	var best := 0
	var best_score := -2147483648
	for i in candidate_keys.size():
		var key = candidate_keys[i]
		var row = _row(view, key)
		var enemy_bonus = 0 if allied(view, key) else 1000
		var score = enemy_bonus + int(row.get("basketball_marks", 0)) * 10 - int(row.get("hp", 4))
		if score > best_score:
			best_score = score
			best = i
	return best

static func choose_strike_targets(view: Dictionary, candidate_keys: Array, multi: bool) -> Array:
	var enemies: Array = []
	for key in candidate_keys:
		if _is_mountain(view, key): continue
		if allied(view, key): continue
		enemies.append(key)
	if enemies.is_empty(): return []
	if multi: return enemies
	var best_key = enemies[0]
	var best_score := -2147483648
	for key in enemies:
		var row = _row(view, key)
		var score = (200 if not row.get("playing_basketball", false) else 0) - int(row.get("hp", 4))
		if score > best_score:
			best_score = score
			best_key = key
	return [best_key]
