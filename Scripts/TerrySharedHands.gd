extends RefCounted

# Store the initiator separately because the last-card restriction is directional.
var _partners_by_initiator: Dictionary[Player, Array] = {}
var _previous_initiators: Dictionary[Player, bool] = {}


func connect_players(initiator: Player, partner: Player) -> bool:
	if not is_instance_valid(initiator) or not is_instance_valid(partner) or initiator == partner:
		return false
	if initiator.is_dead() or partner.is_dead() or initiated_connection(initiator, partner):
		return false
	if not _partners_by_initiator.has(initiator):
		_partners_by_initiator[initiator] = []
	_partners_by_initiator[initiator].append(partner)
	_previous_initiators[initiator] = true
	return true


func has_connection(first: Player, second: Player) -> bool:
	return initiated_connection(first, second) or initiated_connection(second, first)

func has_shared_pairs() -> bool:
	return not _partners_by_initiator.is_empty()


func initiated_connection(initiator: Player, partner: Player) -> bool:
	return _partners_by_initiator.get(initiator, []).has(partner)


func has_initiated_connections(initiator: Player) -> bool:
	return _partners_by_initiator.has(initiator)

func can_choose_partner(player: Player) -> bool:
	if not _previous_initiators.has(player):
		return true
	if has_initiated_connections(player):
		return false
	for initiator in _partners_by_initiator:
		if initiated_connection(initiator, player):
			return false
	return true


func protects_last_card(owner: Player, borrower: Player) -> bool:
	if not initiated_connection(owner, borrower):
		return false
	return owner.general_name == "泰瑞·谢尔" or owner.steve_learned_skill == "共享"


# The receipt identifies the original card even if an earlier blank card moves.
func matching_cards(owner: Player, sub: int, response: bool = false) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var hand_epoch = owner.draw_hand_epoch()
	var hand_ids = owner.draw_hand_ids(0, owner.hand.size())
	for index in owner.hand.size():
		var card = owner.hand[index]
		if _matches(card, sub, response):
			result.append({"owner": owner, "zone": "hand", "index": index, "card": card,
				"draw_epoch": hand_epoch, "draw_id": hand_ids[index]})
	for index in owner.determined_cards.size():
		var card = owner.determined_cards[index]
		if _matches(card, sub, response):
			result.append({"owner": owner, "zone": "determined", "index": index, "card": card})
	return result


func _matches(card: CardBase, sub: int, response: bool) -> bool:
	return sub < 0 or card == null or card.sub_type == sub or (response and sub == CardData.CardSubType.STRIKE \
		and card.sub_type in [CardData.CardSubType.FIRE_STRIKE, CardData.CardSubType.THUNDER_STRIKE])


func current_card_index(receipt: Dictionary) -> int:
	var owner: Player = receipt.owner
	if not is_instance_valid(owner):
		return -1
	if receipt.zone == "determined":
		return owner.determined_cards.find(receipt.card) if receipt.card != null else -1
	var index = owner.draw_hand_index(receipt.draw_id, receipt.draw_epoch)
	return index if index >= 0 and owner.hand[index] == receipt.card else -1


func disconnect_player(player: Player) -> void:
	_previous_initiators.erase(player)
	_partners_by_initiator.erase(player)
	for initiator in _partners_by_initiator.keys():
		var partners: Array = _partners_by_initiator[initiator]
		partners.erase(player)
		if partners.is_empty():
			_partners_by_initiator.erase(initiator)


func clear() -> void:
	_partners_by_initiator.clear()
	_previous_initiators.clear()
