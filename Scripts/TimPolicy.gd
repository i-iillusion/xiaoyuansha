# I05n-2: Pure public-observation AI policy for Tim Siha (蒂姆·斯哈).
# Never reads live Player/CardBase references or hidden identities.
class_name TimPolicy
extends RefCounted

const HIGH_VALUE_SKILLS := [
	"九莲宝灯", "恶龙咆哮", "篮球比赛", "玩烂梗", "装逼", "拍片",
	"做好事", "急救", "贪污", "偷药品", "神速", "Gay", "日式英语",
	"篮球", "火龙", "聚山", "我要跟你摔角", "抽烟", "肺部手术", "校园霸主",
	"出头", "杠", "科学演讲", "恶意中伤他人", "信徒", "有容", "英姿",
	"时空断裂", "没用", "烂忠厚",
]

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

static func should_use_breath(observation: Dictionary, actor_seat: int, skill_id: String) -> bool:
	if _allied(observation, actor_seat):
		return false
	var me = _self_row(observation)
	var target = _row_by_seat(observation, actor_seat)
	if me.is_empty() or target.is_empty() or target.get("dead", false):
		return false
	if int(me.get("hp", 0)) < 2:
		return false
	return HIGH_VALUE_SKILLS.has(skill_id)

static func choose_breath_reward(observation: Dictionary, target_seat: int, card_options: Array) -> Dictionary:
	if _allied(observation, target_seat):
		return {"mode": "damage"}
	var target = _row_by_seat(observation, target_seat)
	var has_equip: bool = not target.get("equipment", {}).is_empty()
	var preference: Array[int] = [
		CardData.CardSubType.DUEL,
		CardData.CardSubType.FIRE_STRIKE,
		CardData.CardSubType.THUNDER_STRIKE,
		CardData.CardSubType.STRIKE,
		CardData.CardSubType.INDULGENCE,
	]
	if has_equip:
		preference.append(CardData.CardSubType.DISARM)
		preference.append(CardData.CardSubType.DISMANTLE)
	for sub in preference:
		for i in card_options.size():
			if int(card_options[i].get("sub", -1)) == sub:
				return {"mode": "card", "index": i}
	return {"mode": "damage"}

static func choose_penalty_targets(observation: Dictionary, candidate_seats: Array[int]) -> Array[int]:
	var me = _self_row(observation)
	var picked: Array[int] = []
	for seat in candidate_seats:
		var row = _row_by_seat(observation, seat)
		if row.is_empty() or row.get("dead", false) or _allied(observation, seat):
			continue
		if not row.get("equipment", {}).is_empty():
			picked.append(seat)
	return picked
