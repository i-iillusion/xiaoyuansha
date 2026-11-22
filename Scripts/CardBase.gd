# ============================================================
# CardBase.gd — 单张卡牌的数据资源
# 简化版：无花色点数，只有类型
# ============================================================
extends Resource
class_name CardBase

@export var card_id: String = ""
@export var card_name: String = ""
@export var sub_type: CardData.CardSubType = CardData.CardSubType.STRIKE
@export_multiline var description: String = ""

# 延时锦囊放置者的座位（闪电伤害来源用）
var source_seat: int = -1
# Recorded at placement and retained if the original delayed card moves.
var judgment_nullification_count: int = 1
var judgment_unrespondable := false
# 【苕】暗置资源保留原对象与类别；具体牌原名仅内部记录，明置前不公开。
var hidden_category: String = ""
var hidden_original_sub_type: int = -1

# E-06：离开装备区后仍跟随原牌的持久状态。佩戴期间由 Player 维护，卸下时保存。
var soul_blade_activated: bool = false
var sage_tokens: int = 0
var sage_activated: bool = false

static func create(sub: CardData.CardSubType) -> CardBase:
	var card = CardBase.new()
	card.card_id = "card_%d" % Time.get_ticks_usec()
	card.card_name = CardData.get_type_name(sub)
	card.sub_type = sub
	card.description = CardData.CARD_DESCRIPTIONS.get(sub, "")
	return card
