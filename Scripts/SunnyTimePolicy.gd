class_name SunnyTimePolicy
extends RefCounted

# Pure value-only AI policy for 6.26 桑尼·泰姆.
# Never reads Player/CardBase references or hidden identities.

static func choose_phase_dive(obs: Dictionary) -> int:
	var cards: Array = obs.get("own_cards", [])
	var has_duel := false
	for c in cards:
		var sub = int(c.get("sub", -1))
		if sub == -1 or sub == CardData.CardSubType.DUEL:
			has_duel = true
			break
	if not has_duel:
		return 0
	# Prefer option 1 (unrespondable + distance 3) when hand is small or to
	# guarantee a hit; option 2 (+1 Duel damage) when holding extra strikes/cards.
	return 1 if cards.size() <= 3 else 2

static func should_insert_timeweave(obs: Dictionary, _after_extra: bool = false) -> bool:
	var actor_seat = int(obs.get("actor", -1))
	for row in obs.get("players", []):
		if int(row.get("seat", -1)) == actor_seat:
			return not bool(row.get("dead", false)) and not bool(row.get("facedown", false))
	return false
