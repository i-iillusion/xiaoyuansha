# I05q-2: Pure public-observation AI policy for Jack Bird (杰克·伯德).
# Never reads live Player/CardBase references or hidden identities.
class_name JackBirdPolicy
extends RefCounted

const MATH_CALC_ORDER: Array[String] = ["除法", "乘方", "加法", "乘法", "开方", "减法"]
const BLOOD_CALC_ORDER: Array[String] = ["乘方", "加法", "乘法", "除法", "开方", "减法"]
const DISMANTLE_THREAT_ORDER: Array[String] = ["乘方", "加法", "乘法", "开方", "减法", "除法"]

static func _self_row(observation: Dictionary) -> Dictionary:
	var seat: int = int(observation.get("actor", -1))
	for row in observation.get("players", []):
		if int(row.get("seat", -1)) == seat:
			return row
	return {}

static func _row_by_seat(observation: Dictionary, seat: int) -> Dictionary:
	for row in observation.get("players", []):
		if int(row.get("seat", -1)) == seat:
			return row
	return {}

static func _allied(observation: Dictionary, target_seat: int) -> bool:
	var me = _self_row(observation)
	var target = _row_by_seat(observation, target_seat)
	if me.is_empty() or target.is_empty():
		return false
	var my_id: String = str(me.get("identity", ""))
	var target_id: String = str(target.get("identity", ""))
	if my_id.is_empty() or target_id.is_empty():
		return false
	if my_id == "忠臣" and target_id == "主公":
		return true
	if my_id == "主公" and target_id == "忠臣":
		return true
	if my_id == "反贼" and target_id == "反贼":
		return true
	return false

static func should_hijack_damage(observation: Dictionary, victim_seat: int, current_source_seat: int, amount: int) -> bool:
	if amount <= 0 or victim_seat == int(observation.get("actor", -1)):
		return false
	if current_source_seat == int(observation.get("actor", -1)):
		return false
	var victim = _row_by_seat(observation, victim_seat)
	if victim.is_empty() or victim.get("dead", false):
		return false
	return not _allied(observation, victim_seat)

static func should_decline_card_target(observation: Dictionary, _card_sub: int, harmful: bool) -> bool:
	if harmful:
		return true
	var me = _self_row(observation)
	if me.is_empty():
		return false
	return int(me.get("hp", 0)) >= int(me.get("max_hp", 0))

static func choose_math_calc(observation: Dictionary, options: Array) -> Dictionary:
	var me = _self_row(observation)
	if me.is_empty() or options.is_empty():
		return {}
	var hand_count: int = int(me.get("hand_count", 0))
	var hp: int = int(me.get("hp", 0))
	for kind in MATH_CALC_ORDER:
		for opt in options:
			if str(opt.get("type", "")) != kind:
				continue
			var cost: int = int(opt.get("cost", 99))
			var mounts: int = int(opt.get("mount_count", 1))
			if kind == "除法" and mounts < 2:
				continue
			if cost <= hand_count and not (hand_count <= cost and hp <= 1):
				return {"slot": str(opt.get("slot", "")), "type": kind}
	return {}

static func choose_blood_calc(observation: Dictionary, options: Array) -> Dictionary:
	var me = _self_row(observation)
	if me.is_empty() or options.is_empty():
		return {}
	if int(me.get("max_hp", 0)) < 3 or int(me.get("hp", 0)) < 2:
		return {}
	var best := {}
	var max_missing := 0
	for opt in options:
		var missing: Array = opt.get("missing", [])
		if missing.size() >= 3 and missing.size() > max_missing:
			max_missing = missing.size()
			best = opt
	if best.is_empty():
		return {}
	var chosen: Array[String] = []
	var best_missing: Array = best.get("missing", [])
	for kind in BLOOD_CALC_ORDER:
		if best_missing.has(kind):
			chosen.append(kind)
			if chosen.size() == 3:
				break
	if chosen.is_empty():
		return {}
	return {"slot": str(best.get("slot", "")), "types": chosen}

static func choose_dismantle_enchants(_observation: Dictionary, enchant_types: Array) -> Array[String]:
	var picked: Array[String] = []
	for kind in DISMANTLE_THREAT_ORDER:
		if enchant_types.has(kind):
			picked.append(kind)
			if picked.size() == 2:
				break
	for kind in enchant_types:
		var k: String = str(kind)
		if not picked.has(k):
			picked.append(k)
			if picked.size() == 2:
				break
	return picked
