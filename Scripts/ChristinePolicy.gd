# I05k-4: Pure value-only AI policy for Christine (克莉丝汀·艾).
# Never reads live Player/CardBase references or hidden identities.
class_name ChristinePolicy
extends RefCounted

const HIGH_VALUE_SKILLS := [
	"九莲宝灯", "恶龙咆哮", "篮球比赛", "玩烂梗", "装逼", "拍片",
	"做好事", "急救", "贪污", "偷药品", "神速", "Gay", "日式英语",
	"篮球", "火龙", "聚山", "我要跟你摔角", "抽烟", "肺部手术", "校园霸主",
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
	if my_id == "反贼" and target_id == "反贼":
		return true
	return false

static func should_use_yourong(observation: Dictionary, is_granted_draw: bool, ei_used_this_turn: bool) -> bool:
	if is_granted_draw or ei_used_this_turn:
		return true
	var me = _self_row(observation)
	if me.is_empty():
		return false
	return int(me.get("hp", 0)) >= 2

# Returns "", "discard", or "hp".
static func choose_ei(observation: Dictionary, actor_seat: int, skill_id: String, can_discard: bool, yourong_penalty_pending: bool) -> String:
	if _allied(observation, actor_seat):
		return ""
	var me = _self_row(observation)
	if me.is_empty():
		return ""
	var hp := int(me.get("hp", 0))
	var hand := int(me.get("hand_count", 0))
	var high_impact := HIGH_VALUE_SKILLS.has(skill_id)
	# If Christine used Yourong this turn and hasn't used èi yet, discarding 1 card avoids losing 1 HP at END!
	if yourong_penalty_pending and can_discard and hand >= 1:
		return "discard"
	if high_impact and can_discard and hand >= 2:
		return "discard"
	if high_impact and hp >= 2 and (not can_discard or hand == 0):
		return "hp"
	return ""
