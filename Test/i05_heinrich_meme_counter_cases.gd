extends RefCounted

func run(t):
	var counter = HeinrichMemeCounter.new()
	var strike_types = [
		CardData.CardSubType.STRIKE,
		CardData.CardSubType.FIRE_STRIKE,
		CardData.CardSubType.THUNDER_STRIKE,
	]
	var offers: Array[int] = []
	for i in 7:
		if counter.record(10, strike_types[i % 3]):
			offers.append(i + 1)
		if i < 2:
			t.check(not counter.record(10, CardData.CardSubType.DUEL), "I05f-3a a different card name does not borrow Strike progress")
	t.check(offers == [3,6] and counter.count(CardData.CardSubType.THUNDER_STRIKE) == 7, "I05f-3a three Strike variants share thresholds three and six")
	t.check(counter.record(10, CardData.CardSubType.DUEL), "I05f-3a Duel has its own third-card opportunity")
	t.check(not counter.record(11, CardData.CardSubType.FIRE_STRIKE) and counter.count(CardData.CardSubType.DUEL) == 0, "I05f-3a new real turn clears all previous name counts")
	t.check(not counter.record(10, CardData.CardSubType.STRIKE) and counter.turn_id == 11 and counter.count(CardData.CardSubType.STRIKE) == 1, "I05f-3a a stale prior-turn action cannot alter current counts")
	counter.reset()
	t.check(counter.turn_id == -1 and counter.count(CardData.CardSubType.STRIKE) == 0, "I05f-3a resetting the counter discards previous progress")
	var other = HeinrichMemeCounter.new()
	t.check(not other.record(11, CardData.CardSubType.STRIKE) and counter.count(CardData.CardSubType.STRIKE) == 0, "I05f-3a different bodies never share progress")
