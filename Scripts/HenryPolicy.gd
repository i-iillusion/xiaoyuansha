# I05s-2: Pure public-observation AI policy for Henry Thirty (亨利·瑟提).
# Never reads live Player/CardBase references or hidden identities.
class_name HenryPolicy
extends RefCounted

const YOUBEI_PRIORITY: Array[String] = ["蓄意轰拳·升", "屈人之威·升", "蓄意轰拳", "屈人之威", "叹为观止", "强首裂颅"]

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
	if (my_id == "忠臣" and target_id == "主公") or (my_id == "主公" and target_id == "忠臣"):
		return true
	return my_id == "反贼" and target_id == "反贼"

static func choose_haoqing(observation: Dictionary) -> Dictionary:
	var me = _self_row(observation)
	if me.is_empty():
		return {}
	var max_hp: int = int(me.get("max_hp", 0))
	var hp: int = int(me.get("hp", 0))
	var henry: Dictionary = me.get("henry", {})
	var slots: int = int(henry.get("slots", 0))
	var equipped_count: int = (me.get("equipment", {}) as Dictionary).size()
	var hskills: Array = henry.get("skills", [])
	# Injured with excess empty slots -> trade up to 2 empty slots for max_hp (never reduce slots below equipped if avoidable).
	var free_slots: int = maxi(0, slots - equipped_count)
	if hp < max_hp and free_slots >= 2 and hskills.has("强首裂颅"):
		var k := mini(2, free_slots)
		return {"dir": "slot_to_hp", "amount": k}
	# Healthy with surplus max_hp and few slots -> trade max_hp for slots.
	if max_hp >= 5 and slots < 4 and not henry.get("tanwei", false):
		return {"dir": "hp_to_slot", "amount": 1}
	return {}

static func choose_excess_equip_discards(_observation: Dictionary, occupied_slots: Array[String], excess_count: int) -> Array[String]:
	var picked: Array[String] = []
	for s in occupied_slots:
		if picked.size() >= excess_count:
			break
		picked.append(s)
	return picked

static func choose_youbei(observation: Dictionary, options: Array, empty_slots: Array[String], occupied_slots: Array[String]) -> Dictionary:
	var me = _self_row(observation)
	if me.is_empty() or options.is_empty():
		return {}
	var henry: Dictionary = me.get("henry", {})
	var total_slots: int = int(henry.get("slots", 0))
	var opt_by_skill: Dictionary = {}
	for opt in options:
		opt_by_skill[str(opt.get("skill", ""))] = opt
	for skill_name in YOUBEI_PRIORITY:
		if not opt_by_skill.has(skill_name):
			continue
		var opt: Dictionary = opt_by_skill[skill_name]
		var cost: int = int(opt.get("cost", 1))
		if skill_name == "强首裂颅" and total_slots < cost + 1 and not henry.get("tanwei", false):
			continue
		if empty_slots.size() < cost and occupied_slots.size() + empty_slots.size() >= cost:
			# Avoid discarding equipped items just to learn non-urgent skills when few empty slots remain.
			if skill_name in ["强首裂颅", "叹为观止"] and not henry.get("tanwei", false) and total_slots > cost:
				continue
		var picked_slots: Array[String] = []
		for es in empty_slots:
			if picked_slots.size() < cost:
				picked_slots.append(es)
		for os in occupied_slots:
			if picked_slots.size() < cost:
				picked_slots.append(os)
		if picked_slots.size() == cost:
			return {"skill": skill_name, "slots": picked_slots}
	return {}

static func should_replay_pindian(_observation: Dictionary, _skill_name: String) -> bool:
	return true

static func choose_xuyi_strike(observation: Dictionary, source_seat: int, strike_subs: Array[int], bonus_dmg: int) -> int:
	if strike_subs.is_empty():
		return -1
	if _allied(observation, source_seat):
		return -1
	var target = _row_by_seat(observation, source_seat)
	if target.is_empty() or target.get("dead", false):
		return -1
	# Prefer Fire/Thunder Strike when bonus damage is significant, otherwise basic Strike.
	if bonus_dmg >= 1:
		for pref in [CardData.CardSubType.STRIKE, CardData.CardSubType.FIRE_STRIKE, CardData.CardSubType.THUNDER_STRIKE]:
			if strike_subs.has(pref):
				return pref
	return strike_subs[0]

static func choose_qiangshou_targets(observation: Dictionary, candidate_seats: Array[int]) -> Array[int]:
	if candidate_seats.size() < 2:
		return []
	var enemies: Array[int] = []
	var others: Array[int] = []
	for s in candidate_seats:
		if _allied(observation, s):
			others.append(s)
		else:
			enemies.append(s)
	var picked: Array[int] = []
	for s in enemies:
		if picked.size() < 2:
			picked.append(s)
	for s in others:
		if picked.size() < 2:
			picked.append(s)
	return picked if picked.size() == 2 else []

static func choose_qiangshou_response(observation: Dictionary, other_seat: int, strike_subs: Array[int]) -> int:
	if strike_subs.is_empty():
		return -1
	if _allied(observation, other_seat):
		return -1
	for pref in [CardData.CardSubType.STRIKE, CardData.CardSubType.FIRE_STRIKE, CardData.CardSubType.THUNDER_STRIKE]:
		if strike_subs.has(pref):
			return pref
	return strike_subs[0]

static func choose_borrowed_weapon(_observation: Dictionary, weapon_slots: Array[String]) -> String:
	return weapon_slots[0] if not weapon_slots.is_empty() else ""
