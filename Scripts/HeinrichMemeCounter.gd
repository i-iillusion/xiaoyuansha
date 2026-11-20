class_name HeinrichMemeCounter
extends RefCounted

# One counter per character. The rule caller supplies the accepted card name
# after deciding whether the action qualifies. No hand scans or card payments.
var turn_id := -1
var _counts: Dictionary = {}

func count(sub_type: CardData.CardSubType) -> int:
	return _counts.get(_group(sub_type), 0)

func record(turn: int, sub_type: CardData.CardSubType) -> bool:
	# Suspended continuations from the prior turn cannot reset current counts.
	if turn < 0 or turn < turn_id:
		return false
	if turn != turn_id:
		reset()
		turn_id = turn
	var group = _group(sub_type)
	var current = int(_counts.get(group, 0)) + 1
	_counts[group] = current
	return current % 3 == 0

func reset() -> void:
	turn_id = -1
	_counts.clear()

static func _group(sub_type: CardData.CardSubType) -> CardData.CardSubType:
	if sub_type in [CardData.CardSubType.FIRE_STRIKE, CardData.CardSubType.THUNDER_STRIKE]:
		return CardData.CardSubType.STRIKE
	return sub_type
