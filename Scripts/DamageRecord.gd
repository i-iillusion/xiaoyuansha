# 一次伤害的记录。转移防止原伤害，另建记录；原目标始终不变。
class_name DamageRecord
extends RefCounted

var original_source: Player
var source: Player
var original_target: Player
var target: Player
var card: CardBase
var element: int = 0
var amount: int = 0
var applied_amount: int = 0
var from_strike: bool = false
var is_chain: bool = false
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

func commit() -> bool:
	refresh_source()
	if committed or target == null or target.is_dead() or amount <= 0:
		return false
	committed = true
	hp_before = target.hp
	applied_amount = amount
	if converted_to_hp_loss:
		target.lose_hp(amount)
		hp_after = target.hp
		return true
	# SA-Q10/Q11: count actual damage, including propagation/transfers; a
	# prevented original never commits. Do this before any nested HP reactions.
	if source != null: source.note_sally_damage_to(target)
	target.note_sally_damage_taken()
	# JA-Q2: only committed damage with a valid source replaces Revenge.
	if source != null and target.has_jack_angle_skills():
		target.jack_revenge_source_id = source.get_instance_id()
	if smoking_hp_protected:
		events.append("smoking_hp_protected")
	else:
		target.take_damage(amount)
	hp_after = target.hp
	return true
