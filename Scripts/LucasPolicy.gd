# I05p-2: Pure public-observation AI policy for Lucas Talk (卢卡斯·托克).
# Never reads live Player/CardBase references, hidden hands, or hidden identities.
class_name LucasPolicy
extends RefCounted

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

static func _hostile_score(observation: Dictionary, seat: int) -> int:
	var me = _self_row(observation)
	var target = _row_by_seat(observation, seat)
	if me.is_empty() or target.is_empty() or seat == int(me.get("seat", -1)) or target.get("dead", false):
		return -999
	if _allied(observation, seat):
		return -999
	var my_id: String = str(me.get("identity", ""))
	var target_id: String = str(target.get("identity", ""))
	var score := 10
	if my_id == "反贼" and target_id == "主公":
		score += 40
	elif my_id in ["主公", "忠臣"] and target_id in ["反贼", "内奸"]:
		score += 30
	elif my_id == "内奸" and not target_id.is_empty():
		score += 20
	score += maxi(0, 6 - int(target.get("hp", 5))) * 3
	return score

static func _has_hostile_target(observation: Dictionary, targets: Array) -> int:
	var best_seat := -1
	var best_score := -1
	for s in targets:
		var seat := int(s)
		var sc := _hostile_score(observation, seat)
		if sc > best_score:
			best_score = sc
			best_seat = seat
	return best_seat

static func _has_any_enemy(observation: Dictionary, targets: Array) -> bool:
	return _has_hostile_target(observation, targets) >= 0

static func choose_interject_action(observation: Dictionary, candidates: Array) -> Dictionary:
	var me = _self_row(observation)
	if me.is_empty() or candidates.is_empty():
		return {}
	# Prioritize survival (Peach when injured), unequipped armor/weapon, and clear hostile plays.
	var hp := int(me.get("hp", 0))
	var max_hp := int(me.get("max_hp", 0))
	var pending := int(me.get("buqu_pending", 0))
	var equip: Dictionary = me.get("equipment", {})
	if hp + 1 <= max_hp or pending >= hp:
		for c in candidates:
			if int(c.get("sub", -1)) == CardData.CardSubType.PEACH:
				return {"sub": CardData.CardSubType.PEACH, "targets": []}
	if not equip.has("armor"):
		for c in candidates:
			var sub := int(c.get("sub", -1))
			if CardSelector.EQUIP_ARMOR.has(sub):
				return {"sub": sub, "targets": []}
	if not equip.has("weapon"):
		for c in candidates:
			var sub := int(c.get("sub", -1))
			if CardSelector.EQUIP_WEAPON.has(sub):
				return {"sub": sub, "targets": []}
	for sub in [CardData.CardSubType.SNATCH, CardData.CardSubType.DISMANTLE, CardData.CardSubType.DUEL, CardData.CardSubType.FIRE_STRIKE, CardData.CardSubType.THUNDER_STRIKE, CardData.CardSubType.STRIKE]:
		for c in candidates:
			if int(c.get("sub", -1)) != sub:
				continue
			var picked := _has_hostile_target(observation, c.get("targets", []))
			if picked >= 0:
				if sub in [CardData.CardSubType.SNATCH, CardData.CardSubType.DISMANTLE]:
					var row = _row_by_seat(observation, picked)
					if row.get("equipment", {}).is_empty() and int(row.get("hand_count", 0)) == 0 and row.get("judgments", []).is_empty():
						continue
				return {"sub": sub, "targets": [picked]}
	return {}

static func should_interject(observation: Dictionary, candidates: Array, _gap_label: String = "") -> bool:
	return not choose_interject_action(observation, candidates).is_empty()
