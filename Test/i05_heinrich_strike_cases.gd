extends RefCounted

func attack(game, target, completed: Array):
	await game.execute_card_on_target(target, CardData.CardSubType.STRIKE)
	completed.append(true)

func run(t):
	var saved = [GameManager.selected_players, GameManager.selected_mode, GameManager.selected_general, GameManager.random_general, GameManager.random_identity]
	var fixture = load("res://Test/i05_sally_jiegui_cases.gd").new()
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
	for mode in ["empty", "shield_timeout", "clash", "discard", "decline", "real", "hidden", "opposite", "stale"]:
		var game = fixture.fixture(t)
		var heinrich = game.players[0]
		var target = game.players[1]
		heinrich.general_name = "海因里希·迷因"
		heinrich.gender = "male"
		heinrich.heinrich_homophobia_enabled = true
		var strike = CardBase.create(CardData.CardSubType.STRIKE)
		heinrich.hand.append(strike)
		var expense = CardBase.create(CardData.CardSubType.PEACH)
		if mode in ["shield_timeout", "discard", "stale"]: target.hand.append(expense)
		if mode == "opposite": target.gender = "female"
		var sword = CardBase.create(CardData.CardSubType.QINGGANG_SWORD)
		var shield = CardBase.create(CardData.CardSubType.QINGGANG_SHIELD)
		if mode in ["clash", "shield_timeout"]: target.equip_card_to_slot("armor",shield)
		if mode == "clash": heinrich.equip_card_to_slot("weapon",sword)
		if mode == "real": heinrich.equip_card_to_slot("weapon",CardBase.create(CardData.CardSubType.LIANNU))
		if mode == "hidden":
			var hidden = CardBase.create(CardData.CardSubType.HIDDEN_EQUIPMENT)
			hidden.hidden_category = "weapon"
			heinrich.equip_hidden_card_to_slot("weapon",hidden)
		var bridge = LanGameBridge.new()
		t.root.add_child(bridge)
		bridge.game = game
		var completed: Array = []
		attack(game,target,completed)
		await t.process_frame
		var first = controls.token(bridge,0,"发动恐同")
		var offered = mode not in ["real", "hidden", "opposite"]
		t.check(not first.is_empty() == offered, "I05f-2 same-gender empty-slot skill availability: " + mode)
		if mode == "clash":
			t.check(game.deck._discard.count(sword) == 1 and game.deck._discard.count(shield) == 1, "I05f-2 both clash cards leave first")
		if not first.is_empty():
			t.check(not bridge.submit(1,first), "I05f-2 responder cannot activate Heinrich's skill")
			var confirm = controls.token(bridge,0,"取消") if mode == "decline" else first
			bridge.submit(0,confirm)
		for i in 3: await t.process_frame
		if mode in ["shield_timeout", "discard", "stale"]:
			var second = controls.token(bridge,1,"弃置一张手牌")
			t.check(not second.is_empty() and not bridge.submit(0,first), "I05f-2 actual timed target choice owns a new token")
			if not second.is_empty():
				if mode == "shield_timeout":
					game._countdown_on_timeout.call()
				elif mode == "stale":
					heinrich.equip_card_to_slot("weapon",sword)
					bridge.submit(1,second)
				else:
					bridge.submit(1,second)
			for i in 3: await t.process_frame
		var drew = mode in ["empty", "shield_timeout", "clash"]
		t.check(completed == [true] and target.hp == (5 if mode == "stale" else 4) and heinrich.hand_size() == int(drew), "I05f-2 optional branch and Strike settlement: " + mode)
		t.check(game.deck._discard.count(strike) == 1 and game.deck._discard.count(expense) == int(mode == "discard") and game._pending_card_actions.is_empty(), "I05f-2 pays original cards without duplicate use: " + mode)
		bridge.game = null
		bridge.queue_free()
		await fixture.dispose(t,game)
	GameManager.selected_players = saved[0]; GameManager.selected_mode = saved[1]; GameManager.selected_general = saved[2]; GameManager.random_general = saved[3]; GameManager.random_identity = saved[4]
