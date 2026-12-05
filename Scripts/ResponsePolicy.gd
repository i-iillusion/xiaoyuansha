# 保守策略，不是规则限制。只读取公开值快照及合法响应选项。
class_name ResponsePolicy
extends RefCounted

static func choose(view: Dictionary, kind: String, options: Array) -> int:
	if kind in ["simba_give", "simba_reclaim", "simba_emergency"]: return SimbaPolicy.choose(view, kind, options)
	if options.is_empty():
		return -1
	if kind in ["basic", "awaken", "corruption_activate", "corruption_tie", "nathaniel_yingzi"]:
		return options[0]
	if kind in ["heinrich_meme", "benny_slander", "benny_speech"]:
		return options[0] if _all_targets_hostile(view) else -1
	if kind == "terry_share":
		return _terry_share_partner(view, options)
	if kind == "terry_reflect":
		var harmful = ["杀", "火杀", "雷杀", "过河拆桥", "顺手牵羊", "决斗", "借刀杀人",
			"乐不思蜀", "兵粮寸断", "火烧连营", "南蛮入侵", "万箭齐发", "装逼"]
		return options[0] if view.response.get("effect", "") in harmful and _all_targets_hostile(view) else -1
	if kind == "jack_speak_up":
		if not _all_targets_hostile(view): return -1
		var target = SimbaPolicy.body(view, view.response.targets[0])
		var own = SimbaPolicy.body(view, view.actor)
		return options[0] if target.get("hp", 0) == 1 or own.get("hand_count", 0) > 1 else -1
	if kind == "philipp_english":
		if not _all_targets_hostile(view): return -1
		var target = SimbaPolicy.body(view, view.response.targets[0])
		return options[0] if not target.is_empty() and target.hp > 0 \
			and target.hp <= int(view.response.damage) and target.hand_count > 0 else -1
	if kind != "rescue":
		# 无懈/舍己默认保守放弃；可注入策略不会改变规则入口。
		return -1
	var target: Variant = view.response.get("target", -1)
	if typeof(target) == typeof(view.actor) and target == view.actor:
		return options[0]
	if typeof(target) != TYPE_INT or typeof(view.actor) != TYPE_INT: return -1
	if view.mode != GameManager.MODE_CLASSIC_IDENTITY:
		return -1
	var own: Dictionary = {}
	var other: Dictionary = {}
	for p in view.players:
		if p.seat == view.actor:
			own = p
		if p.seat == target:
			other = p
	if own.is_empty() or other.is_empty() or other.identity == "":
		return -1
	var allies = (own.identity in ["主公", "忠臣"] and other.identity in ["主公", "忠臣"]) \
		or (own.identity == "反贼" and other.identity == "反贼")
	if allies:
		for cost in [CardData.CardSubType.PEACH, GameManager.RESCUE_FIELD_PEACH, GameManager.RESCUE_HAN]:
			if options.has(cost): return cost
	return -1

static func _terry_share_partner(view: Dictionary, options: Array) -> int:
	var own = SimbaPolicy.body(view, view.actor)
	var own_identity = own.get("identity", "")
	var selected := -1
	var most_cards = own.get("hand_count", 0) if view.mode == GameModes.FREE_FOR_ALL else -1
	for seat in options:
		var other = SimbaPolicy.body(view, seat)
		var identity = other.get("identity", "")
		var allied = ((own_identity in ["主公", "忠臣"] and identity in ["主公", "忠臣"])
			or (own_identity == "反贼" and identity == "反贼"))
		if view.mode != GameModes.FREE_FOR_ALL and not allied:
			continue
		var cards = other.get("hand_count", 0)
		if cards > most_cards:
			most_cards = cards
			selected = seat
	return selected

# In identity games only confirm when all eligible fixed-seat targets are
# publicly hostile. A hidden identity or a unit with no known side is enough
# for this optional AI action to pass.
static func _all_targets_hostile(view: Dictionary) -> bool:
	var targets: Array = view.response.get("targets", [])
	if targets.is_empty(): return false
	if view.mode == GameModes.FREE_FOR_ALL: return true
	var own = SimbaPolicy.body(view, view.actor).get("identity", "")
	var hostile: Array = []
	if own in ["主公", "忠臣"]: hostile = ["反贼"]
	elif own == "反贼": hostile = ["主公", "忠臣"]
	if hostile.is_empty(): return false
	return targets.all(func(key):
		return typeof(key) == TYPE_INT and SimbaPolicy.body(view, key).get("identity", "") in hostile)
