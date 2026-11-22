extends RefCounted

func launch(game, owner: Player, result: Array):
	result.append(await game._perform_philipp_lantern(owner))

func run(t):
	var fixture = load("res://Test/i05_sally_jiegui_cases.gd").new()
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
	for mode in ["cancel", "fatal", "return", "dead_successor_skips", "sage_reset"]:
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
		if mode == "sage_reset":
			owner.capture_game_start_state()
			owner.equip_card_to_slot("armor", CardBase.create(CardData.CardSubType.SAGE_PROTECTION))
			owner.sage_activated = true
			game._sage_save_override = func(): return true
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
		elif mode == "sage_reset":
			t.check(result == [GameManager.CHOICE_INVALID] and owner.hp == 4 and not owner.sage_activated
				and not target.philipp_sealed and game._philipp_seals.is_empty(),
				"I05g-Q13 Sage restoration aborts the unestablished seal")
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
	await check_equipment(t, fixture)
	await check_sealed_sage(t, fixture)
	await check_retained_effects(t, fixture)
	await check_general_skills(t, fixture)
	await check_smoking_duration(t, fixture)

func check_equipment(t, fixture):
	var game = fixture.fixture(t)
	var attacker: Player = game.players[0]
	var target: Player = game.players[1]
	var sword = CardBase.create(CardData.CardSubType.LIANNU)
	var armor = CardBase.create(CardData.CardSubType.TENGJIA)
	var mount = CardBase.create(CardData.CardSubType.MOUNT_PLUS)
	target.equip_card_to_slot("weapon", sword)
	target.equip_card_to_slot("armor", armor)
	target.equip_mount_card(mount)
	t.check(target.strike_limit() == 2 and attacker.attack_distance_to(target) == 2,
		"I05g4b attached weapon and mount normally affect play")
	var strike = CardBase.create(CardData.CardSubType.STRIKE)
	var attempt = await game._execute_single_strike(attacker, target, strike, strike.sub_type, EffectChain.DamageType.PHYSICAL, 1)
	t.check(not attempt and target.hp == 5, "I05g4b active Tengjia rejects Strike")
	target.philipp_sealed = true
	t.check(target.strike_limit() == 1 and attacker.attack_distance_to(target) == 1
		and target.get_equipment_card("armor") == armor and target.get_equipment_card("weapon") == sword
		and target.get_equipment_card("mount_1") == mount, "I05g4b seal detaches effects while preserving slots and originals")
	attempt = await game._execute_single_strike(attacker, target, strike, strike.sub_type, EffectChain.DamageType.PHYSICAL, 1)
	t.check(attempt == true and target.hp == 4, "I05g4b sealed Tengjia does not reject Strike")
	target.philipp_sealed = false
	t.check(target.strike_limit() == 2 and attacker.attack_distance_to(target) == 2 and not game._get_strike_targets(attacker).has(target),
		"I05g4b release restores the original equipment effects")
	var lion = CardBase.create(CardData.CardSubType.SILVER_LION)
	target.remove_equipment("armor")
	target.equip_card_to_slot("armor", lion)
	target.philipp_sealed = true
	t.check(target.remove_equipment("armor") == lion and target.hp == 4, "I05g4b sealed Silver Lion can leave without healing")
	await fixture.dispose(t, game)

func check_sealed_sage(t, fixture):
	for rescued in [true, false]:
		var game = fixture.fixture(t)
		var target: Player = game.players[1]
		var helper: Player = game.players[2]
		var armor = CardBase.create(CardData.CardSubType.SAGE_PROTECTION)
		target.equip_card_to_slot("armor", armor)
		target.sage_activated = true
		target.philipp_sealed = true
		target.hp = 0
		var calls: Array = []
		game._sage_save_override = func():
			calls.append(true)
			return true
		if rescued: helper.hand.append(null)
		game._rescue_choice_override = func(rescuer, dying, _options):
			return CardData.CardSubType.PEACH if rescuer == helper and dying == target else -1
		await game._resolve_dying(target, null, "test")
		t.check(calls.is_empty(), "I05g-Q12 sealed Sage cannot be used")
		if rescued:
			t.check(target.hp == 1 and target.sage_activated and target.get_equipment_card("armor") == armor,
				"I05g-Q12 ordinary rescue preserves the activated armor")
			target.philipp_sealed = false
			target.hp = 0
			await game._resolve_dying(target, null, "test")
			t.check(target.is_alive() and calls == [true], "I05g-Q12 Sage is usable after release")
		else:
			t.check(target.is_dead(), "I05g-Q12 sealed dying actor cannot escape death with Sage")
		await fixture.dispose(t, game)


func check_retained_effects(t, fixture):
	var game = fixture.fixture(t)
	var owner: Player = game.players[0]
	owner.general_name = "里奥·普利威尔"
	owner.philipp_sealed = true
	owner.hp = 0
	game.players[1].hp = 2
	game._rescue_choice_override = func(_rescuer, _dying, _options): return -1
	await game._resolve_dying(owner, null, "test")
	t.check(owner.hp == 1 and game.players[1].is_dead(), "I05g-Q10 sealed Leo still triggers Preps")
	await fixture.dispose(t, game)

	game = load("res://Test/i03_egg_cases.gd").new().fixture(t)
	game.lan_enabled = true
	owner = game.players[0]
	owner.hand.clear()
	owner.philipp_sealed = true
	var dragon = load("res://Test/i03_summon_cases.gd").new().seed_dragon(game, owner)
	game.end_play_phase()
	t.check(game._play_actor() == dragon and dragon.hand_size() == 1,
		"I05g-Q11 existing Fire Dragon gets its independent turn under a sealed controller")
	await fixture.dispose(t, game)

	game = fixture.fixture(t)
	owner = game.players[0]
	owner.general_name = "安普提·斯丢皮得"
	owner.philipp_sealed = true
	var hidden = CardBase.create(CardData.CardSubType.HIDDEN_EQUIPMENT)
	hidden.hidden_category = "weapon"
	owner.equip_hidden_card_to_slot("weapon", hidden)
	t.check(await game._do_sao_reveal(owner) == 0 and owner.get_hidden_equipment_card("weapon") == hidden,
		"I05g-Q14 seal retains the hidden equipment and disables active revelation")
	await fixture.dispose(t, game)

func check_general_skills(t, fixture):
	var game = fixture.fixture(t)
	var owner: Player = game.players[0]
	owner.general_name = "比尔·盖伊"
	owner.philipp_sealed = true
	await game._draw_phase_cards(owner)
	t.check(owner.hand_size() == 2, "I05g4c sealed Bill cannot apply the draw bonus")
	owner.philipp_sealed = false
	await game._draw_phase_cards(owner)
	t.check(owner.hand_size() == 5, "I05g4c the draw skill returns when released")
	owner.general_name = "史蒂芬·彼特先斯"
	owner.awoken = true
	owner.awake_choice = 1
	owner.philipp_sealed = true
	t.check(not game._awake_blocks(owner, 1) and owner.awoken and owner.awake_choice == 1,
		"I05g4c awakening immunity is suspended without clearing the choice")
	owner.philipp_sealed = false
	t.check(game._awake_blocks(owner, 1), "I05g4c awakening immunity resumes after release")
	await fixture.dispose(t, game)

func check_smoking_duration(t, fixture):
	var game = fixture.fixture(t)
	var sally: Player = game.players[0]
	var source: Player = game.players[1]
	sally.sally_smoking_enabled = true
	SallySmokingState.establish_after_rescue(sally)
	sally.philipp_sealed = true
	var turns: TurnManager = game.turn_manager
	game._philipp_seals[sally] = {"source": source, "turn": turns.turn_id}
	turns.turn_id += 1
	SallySmokingState.start_turn(sally, turns.turn_id, false)
	t.check(not SallySmokingState.doubles_response(sally, turns.turn_id)
		and SallySmokingState.protects_hp(sally, true) and not SallySmokingState.protects_hp(sally, false),
		"I05g-Q16 sealed normal START keeps protection exclusively outside Sally's turn")
	SallySmokingState.end_turn(sally, turns.turn_id, false)
	t.check(sally.gender == "male" and sally.sally_smoke_pending_boost,
		"I05g-Q16 sealed END does not end the pending smoking cycle")
	turns.turn_id += 1
	game._expire_philipp_seals(source, false)
	t.check(not sally.philipp_sealed and SallySmokingState.protects_hp(sally, true),
		"I05g-Q16 release itself does not end protection")
	turns.turn_id += 1
	SallySmokingState.start_turn(sally, turns.turn_id, true)
	t.check(SallySmokingState.protects_hp(sally, true), "I05g-Q16 skipped turn after release does not consume protection")
	turns.turn_id += 1
	SallySmokingState.start_turn(sally, turns.turn_id, false)
	t.check(not SallySmokingState.protects_hp(sally, true) and SallySmokingState.doubles_response(sally, turns.turn_id),
		"I05g-Q16 the first actual unsealed START switches protection to double responses")
	SallySmokingState.end_turn(sally, turns.turn_id, false)
	t.check(sally.gender == "female", "I05g-Q16 actual boosted END restores gender")
	await fixture.dispose(t, game)
