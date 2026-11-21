extends RefCounted

func launch(game, owner: Player, result: Array):
	result.append(await game._perform_philipp_lantern(owner))

func run(t):
	var fixture = load("res://Test/i05_sally_jiegui_cases.gd").new()
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
	for mode in ["cancel", "fatal", "return", "dead_successor_skips"]:
		var game = fixture.fixture(t)
		var owner: Player = game.players[0]
		var target: Player = game.players[1]
		var helper: Player = game.players[2]
		owner.general_name = "菲利普·霓虹"
		owner.philipp_lantern_enabled = true
		owner.hp = 4
		owner.max_hp = 4
		var original = CardBase.create(CardData.CardSubType.DODGE)
		target.hand.append(original)
		var successes: Array[int] = []
		if mode in ["return", "dead_successor_skips"]:
			for _card in 6: helper.hand.append(null)
			game._rescue_choice_override = func(rescuer, dying, _options):
				if dying == owner and rescuer == helper:
					successes.append(owner.hp if not target.philipp_sealed else 999)
					return CardData.CardSubType.PEACH
				return -1
		var bridge = LanGameBridge.new()
		t.root.add_child(bridge)
		bridge.game = game
		var result: Array = []
		launch(game, owner, result)
		await t.process_frame
		var select = controls.token(bridge, 0, target.player_name)
		t.check(not select.is_empty() and not bridge.submit(1, select) and owner.hp == 4,
			"I05g4 selection belongs to owner and does not pay before confirmation")
		var choice = controls.token(bridge, 0, "取消") if mode == "cancel" else select
		if not choice.is_empty(): bridge.submit(0, choice)
		await t.process_frame
		if mode == "cancel":
			t.check(result == [0] and owner.hp == 4 and not target.philipp_sealed, "I05g4 cancel leaves both actors untouched")
		elif mode == "fatal":
			t.check(owner.is_dead() and not target.philipp_sealed and game._philipp_seals.is_empty(),
				"I05g-Q2 final cost death never creates a seal")
		else:
			t.check(result == [1] and owner.hp == 1 and target.philipp_sealed and successes == [-5, -4, -3, -2, -1, 0],
				"I05g-Q2 payment reaches minus five, and only successful rescue seals")
			t.check(bridge.snapshot(2).players[1].get("philipp_sealed", false), "I05g4 seal is public room state")
			var response = await game._ask_basic_card_response_result(target, CardData.CardSubType.DODGE, Callable(), func(): return true)
			t.check(response == GameManager.BasicResponseOutcome.DECLINED and target.hand == [original],
				"I05g4 sealed target cannot pay a Dodge")
			var tm: TurnManager = game.turn_manager
			tm.turn_id += 1
			if mode == "return":
				game._expire_philipp_seals(target, true)
				t.check(target.philipp_sealed, "I05g4 living source seal lasts through another player's turn")
				game._expire_philipp_seals(owner, false)
			else:
				owner.mark_dead()
				game._expire_philipp_seals(target, false)
				t.check(target.philipp_sealed, "I05g-Q6 after source death the seal lasts through successor START")
				tm.current_player_idx = target.seat_index
				tm.play_actor_idx = target.seat_index
				tm.current_phase = TurnManager.Phase.START
				target.facedown = true
				await game._do_start(target.seat_index)
			t.check(not target.philipp_sealed and target.hand.has(original),
				"I05g4 release restores legality without moving existing cards")
		bridge.game = null
		bridge.queue_free()
		await fixture.dispose(t, game)
