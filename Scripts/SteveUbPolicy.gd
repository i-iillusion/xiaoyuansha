# I05o-5: Pure public-observation AI policy for Steve UB (史蒂夫·UB).
# Never reads live Player/CardBase references or hidden identities.
class_name SteveUbPolicy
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
	if target_seat < 0:
		return false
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

static func _has_own_card(observation: Dictionary, sub_type: int) -> bool:
	for card in observation.get("own_cards", []):
		if int(card.get("sub", -1)) == sub_type:
			return true
	return false

static func _has_non_allied_living_other(observation: Dictionary) -> bool:
	var my_seat: int = int(observation.get("actor", -1))
	for row in observation.get("players", []):
		var seat: int = int(row.get("seat", -1))
		if seat == my_seat or row.get("dead", false):
			continue
		if not _allied(observation, seat):
			return true
	return false

static func should_review_card(observation: Dictionary, sub_type: int, target_seat: int = -1, dying_seat: int = -1, is_mount: bool = false) -> bool:
	var me = _self_row(observation)
	if me.is_empty() or me.get("dead", false):
		return false
	var my_seat: int = int(me.get("seat", -1))
	if is_mount:
		return sub_type in [CardData.CardSubType.MOUNT_PLUS, CardData.CardSubType.MOUNT_MINUS]
	if dying_seat >= 0:
		return dying_seat == my_seat or _allied(observation, dying_seat)
	match sub_type:
		CardData.CardSubType.PEACH:
			return int(me.get("hp", 0)) < int(me.get("max_hp", 0))
		CardData.CardSubType.SACRIFICE:
			return target_seat >= 0 and _allied(observation, target_seat) and int(me.get("hp", 0)) >= 3
		CardData.CardSubType.DODGE, CardData.CardSubType.STRIKE, CardData.CardSubType.FIRE_STRIKE, \
		CardData.CardSubType.THUNDER_STRIKE, CardData.CardSubType.WINE:
			return true
		CardData.CardSubType.NULLIFICATION:
			return int(me.get("hp", 0)) <= 2 or not _has_own_card(observation, CardData.CardSubType.NULLIFICATION)
		CardData.CardSubType.BARBARIAN_INVASION, CardData.CardSubType.VOLLEY_OF_ARROWS, \
		CardData.CardSubType.HARVEST, CardData.CardSubType.DISARM:
			return _has_non_allied_living_other(observation)
		CardData.CardSubType.PEACH_GARDEN:
			return int(me.get("hp", 0)) < int(me.get("max_hp", 0))
		CardData.CardSubType.LIGHTNING:
			return false
	return false

static func choose_review_target(observation: Dictionary, sub_type: int, candidate_seats: Array[int]) -> int:
	var best_idx := -1
	var best_score := -1000000
	for i in candidate_seats.size():
		var seat: int = candidate_seats[i]
		if seat >= 0:
			var row = _row_by_seat(observation, seat)
			if row.is_empty() or row.get("dead", false) or _allied(observation, seat):
				continue
			var score := 0
			if sub_type in [CardData.CardSubType.SNATCH, CardData.CardSubType.DISMANTLE]:
				var equip_count: int = row.get("equipment", {}).size()
				var hand_count: int = int(row.get("hand_count", 0))
				score = (1000 if equip_count > 0 else 0) + equip_count * 10 + hand_count
			else:
				score = 1000 - int(row.get("hp", 0))
			if score > best_score:
				best_score = score
				best_idx = i
		else:
			var unit_score := 500
			if unit_score > best_score:
				best_score = unit_score
				best_idx = i
	return best_idx

static func choose_review_mount_slot(observation: Dictionary, mount_slots: Array[String]) -> String:
	var me = _self_row(observation)
	var equip: Dictionary = me.get("equipment", {})
	for slot in mount_slots:
		var sub = equip.get(slot, -1)
		if sub in [CardData.CardSubType.MULE_MINUS, CardData.CardSubType.MULE_PLUS]:
			return slot
	return mount_slots[0] if not mount_slots.is_empty() else ""

static func choose_sally_damage_order(observation: Dictionary, _subject_seat: int) -> int:
	for row in observation.get("players", []):
		if row.get("dead", false):
			continue
		if str(row.get("general", "")) == "史蒂夫·UB":
			return 1 if _allied(observation, int(row.get("seat", -1))) else 0
	return 0
