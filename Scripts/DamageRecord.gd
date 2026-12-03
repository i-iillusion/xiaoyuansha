# 一次伤害的记录。转移防止原伤害，另建记录；原目标始终不变。
class_name DamageRecord
extends RefCounted

var original_source: Player
var source: Player
var pre_hijack_source: Player
var jack_bird_hijacked: bool = false
var original_target: Player
var target: Player
var card: CardBase
var element: int = 0
var amount: int = 0
var applied_amount: int = 0
var rage_bonus: int = 0
var lieqi_source_bonus_applied := false
var lieqi_target_bonus_applied := false
var woman_source_bonus_applied := false
var from_strike: bool = false
var is_chain: bool = false
var is_transferred: bool = false
var is_buqu_settlement: bool = false
var deferred_to_buqu: bool = false
var committed: bool = false
var converted_to_hp_loss := false
var smoking_hp_protected := false
var sacrifice_offered: bool = false
# One optional Simba reaction for one committed damage instance, not per HP.
var emergency_offered: bool = false
var transfer_target: Player
var transfer_amount: int = 0
var transferred_damage: DamageRecord
var transfer_action: CardActionEvent
var prior_sacrifice: CardActionEvent

var source_modifiers_applied: bool = false
var target_modifiers_applied: bool = false
var hp_before: int = 0
var hp_after: int = 0
var events: Array[String] = []

func dealt_damage() -> bool:
	return committed and not converted_to_hp_loss

func final_damage() -> DamageRecord:
	var current = self
	while current.transferred_damage != null:
		current = current.transferred_damage
	return current

func _init(attacker: Player, victim: Player, source_card: CardBase, value: int):
	original_source = attacker
	source = attacker
	original_target = victim
	target = victim
	card = source_card
	amount = value
	from_strike = card != null and card.sub_type in [CardData.CardSubType.STRIKE,
		CardData.CardSubType.FIRE_STRIKE, CardData.CardSubType.THUNDER_STRIKE]

func refresh_source():
	# TIME-04 / I03-Q9: dying is not final death. Attached disappearance also
	# removes future attribution, without faking unit death or cancelling the card.
	if source != null and (not is_instance_valid(source) or source.is_dead() or source.unit_disappeared):
		source = null
	if pre_hijack_source != null and (not is_instance_valid(pre_hijack_source) or pre_hijack_source.is_dead() or pre_hijack_source.unit_disappeared):
		pre_hijack_source = null

func _revenge_source() -> Player:
	return pre_hijack_source if jack_bird_hijacked else source

func amount_with_jack_revenge(value: int) -> int:
	if is_buqu_settlement:
		return value
	var rev_src := _revenge_source()
	if value > 0 and not is_chain and not is_transferred \
			and is_instance_valid(rev_src) and rev_src.has_jack_revenge() \
			and rev_src.jack_revenge_source_id == target.get_instance_id():
		return value * 2
	return value

func commit() -> bool:
	refresh_source()
	if committed or target == null or target.is_dead() or amount <= 0:
		return false
	committed = true
	hp_before = target.hp
	# JA-Q4–Q6 / I05q-Q1: spend Revenge on pre-hijack source when Fear hijacked attribution.
	applied_amount = amount_with_jack_revenge(amount)
	var rev_src := _revenge_source()
	if applied_amount > amount and is_instance_valid(rev_src):
		rev_src.jack_revenge_source_id = 0
		rev_src.jack_prestige += 1
		events.append("jack_revenge")
	if converted_to_hp_loss:
		target.lose_hp(applied_amount)
		hp_after = target.hp
		return true
	# SA-Q10/Q11: count actual damage, including propagation/transfers; a
	# prevented original never commits. Do this before any nested HP reactions.
	if source != null:
		source.note_sally_damage_to(target)
		if not smoking_hp_protected:
			source.note_benny_damage_to(target)
	target.note_sally_damage_taken()
	# JA-Q2: only committed damage with a valid source replaces Revenge.
	if source != null and target.has_jack_revenge():
		target.jack_revenge_source_id = source.get_instance_id()
	if smoking_hp_protected:
		events.append("smoking_hp_protected")
	else:
		target.take_damage(applied_amount)
	hp_after = target.hp
	return true
