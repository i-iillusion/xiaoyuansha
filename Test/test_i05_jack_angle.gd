extends SceneTree

const PHYSICAL = EffectChain.DamageType.PHYSICAL

var checks := 0
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok: failures += 1
	print(("PASS: " if ok else "FAIL: ") + description)

func run():
	var fixture = load("res://Test/i05_sally_jiegui_cases.gd").new()
	var game = fixture.fixture(self)
	var jack: Player = game.players[0]
	var first: Player = game.players[1]
	var second: Player = game.players[2]
	jack.general_name = "杰克·安格"
	check(not jack.has_jack_angle_skills() and LanSession.GENERALS.count(jack.general_name) == 1
		and GeneralData.get_available_random_generals().count(jack.general_name) == 1
		and not GeneralData.METADATA_ONLY_GENERALS.has(jack.general_name),
		"I05j Jack is listed once and only a configured character acquires the capability")
	jack.jack_angle_enabled = true
	jack.max_hp = 4
	jack.hp = 4
	jack.capture_game_start_state()

	await game._deal_damage_result(first, jack, 1, PHYSICAL)
	check(jack.hp == 3 and jack.jack_revenge_source_id == first.get_instance_id(),
		"I05j committed damage records its source")
	await game._deal_damage_result(null, jack, 1, EffectChain.DamageType.FIRE)
	check(jack.hp == 2 and jack.jack_revenge_source_id == first.get_instance_id(),
		"I05j-Q2 source-less fire damage preserves Revenge")
	var prevented = DamageRecord.new(second, jack, null, 0)
	check(not prevented.commit() and jack.jack_revenge_source_id == first.get_instance_id(),
		"I05j uncommitted damage cannot change the recorded source")

	var converted = DamageRecord.new(second, jack, null, 1)
	converted.converted_to_hp_loss = true
	check(converted.commit() and jack.hp == 1 and jack.jack_revenge_source_id == first.get_instance_id(),
		"I05j converted HP loss cannot change the recorded source")
	jack.heal(2)
	await game._deal_damage_result(second, jack, 1, PHYSICAL)
	check(jack.hp == 2 and jack.jack_revenge_source_id == second.get_instance_id(),
		"I05j a different valid attacker becomes the latest source")
	jack.jack_prestige = 4
	jack.restore_game_start_state()
	check(jack.hp == 4 and jack.jack_prestige == 0 and jack.jack_revenge_source_id == 0
		and jack.has_jack_angle_skills(), "I05j Sage clears the general's resources and source")
	await fixture.dispose(self, game)
	await check_revenge(fixture)
	await check_speak_up_choices(fixture)
	await check_speak_up_settlement(fixture)
	await check_gang_prompt_suspension(fixture)
	await check_gang_payment(fixture)
	await check_nested_gang(fixture)
	await check_gang_yudaxi_priority(fixture)
	await check_gang_rescue(fixture)
	await check_gang_active_card(fixture)
	await check_gang_mid_judgment(fixture)
	await check_gang_prep_quota(fixture)
	await check_gang_equipment(fixture)
	await check_idle_gang(fixture)
	await check_ai_speak_up(fixture)
	await check_empty_gang_rescue(fixture)
	await check_gang_dodge_resume(fixture)
	await check_gang_declaration_resume(fixture)
	await check_native_opening()
	print("RESULT: %d asserts, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func check_revenge(fixture):
	for variant in ["sacrifice", "zhangba", "lion", "fate", "meat_forest"]:
		var game = fixture.fixture(self)
		var jack: Player = game.players[0]
		var attacker: Player = game.players[1]
		var protector: Player = game.players[2]
		jack.general_name = "杰克·安格"
		jack.jack_angle_enabled = true
		jack.max_hp = 4
		jack.hp = 4
		await game._deal_damage_result(attacker, jack, 1, PHYSICAL)
		var sacrifice_amounts: Array[int] = []
		if variant == "sacrifice":
			protector.hand.append(CardBase.create(CardData.CardSubType.SACRIFICE))
			game._sacrifice_actor_override = func(rescuer, _target, amount):
				if rescuer != protector: return false
				sacrifice_amounts.append(amount)
				return true
		if variant == "zhangba":
			jack.equip_card_to_slot("weapon", CardBase.create(CardData.CardSubType.ZHANGBA_SPEAR))
			game._zhangba_override = func(): return 1
		if variant == "lion":
			attacker.equip_card_to_slot("armor", CardBase.create(CardData.CardSubType.SILVER_LION))
			attacker.chained = true
			protector.chained = true
		if variant == "fate":
			attacker.hp = 2
			attacker.equip_card_to_slot("weapon", CardBase.create(CardData.CardSubType.FATE_BLADE))
			game._fate_blade_override = func(): return true
		if variant == "meat_forest":
			attacker.general_name = "纳撒尼尔·艾尔可霍"
			attacker.nathaniel_enabled = true
			attacker.max_hp = 8
			attacker.hp = 8
		var elemental = variant == "lion"
		var strike = CardBase.create(CardData.CardSubType.FIRE_STRIKE if elemental else CardData.CardSubType.STRIKE)
		var chain: EffectChain = game._new_damage_chain(jack, attacker, strike, 2 if elemental else 1,
			EffectChain.DamageType.FIRE if elemental else PHYSICAL)
		chain.skip_response = true
		chain.skip_targeting = true
		await chain.start()
		await game._finish_damage_chain(chain)
		match variant:
			"sacrifice":
				check(attacker.hp == 5 and protector.hp == 3 and sacrifice_amounts == [2],
					"I05j-Q4 Sacrifice inherits the doubled amount and protects the original target")
				check(jack.jack_revenge_source_id == attacker.get_instance_id() and jack.jack_prestige == 0,
					"I05j-Q4 transfer preserves Revenge without awarding prestige")
				game._sacrifice_actor_override = func(_p, _target, _amount): return false
				await game._deal_damage_result(jack, attacker, 1, PHYSICAL)
				check(attacker.hp == 3 and jack.jack_revenge_source_id == 0 and jack.jack_prestige == 1,
					"I05j a later actual hit uses the retained Revenge")
			"zhangba":
				check(jack.hp == 2 and attacker.hp == 1 and chain.damage.applied_amount == 4,
					"I05j-Q5 the final multiplier includes the paid Zhangba bonus")
				await game._deal_damage_result(jack, attacker, 1, PHYSICAL)
				check(attacker.is_dead() and jack.jack_revenge_source_id == 0 and jack.jack_prestige == 1,
					"I05j Revenge is consumed exactly once and only once grants prestige")
			"lion":
				check(attacker.hp == 3 and chain.damage.applied_amount == 2 and jack.jack_prestige == 1,
					"I05j-Q5 normal armor adjusts the amount before it doubles")
				check(protector.hp == 3 and not protector.chained and jack.jack_prestige == 1,
					"I05j elemental propagation carries the final applied amount without another award")
			"fate":
				check(attacker.hp == 2 and attacker.get_equipment_card("weapon") == null \
					and jack.jack_revenge_source_id == attacker.get_instance_id() and jack.jack_prestige == 0,
					"I05j Fate Blade can prevent lethal doubled damage without consuming Revenge")
			"meat_forest":
				check(attacker.hp == 6 and chain.damage.converted_to_hp_loss and chain.damage.applied_amount == 2
					and not chain.damage.dealt_damage(), "I05j-Q6 Meat Forest converts the full doubled amount to HP loss")
				check(jack.jack_revenge_source_id == 0 and jack.jack_prestige == 1
					and attacker.wine_attack_bonus() == 2, "I05j-Q6 Revenge succeeds and Wine Pool still responds to the HP loss")
				await game._deal_damage_result(jack, attacker, 1, PHYSICAL)
				check(attacker.hp == 5 and jack.jack_prestige == 1,
					"I05j-Q6 a second hit cannot collect the already consumed Revenge")
		await fixture.dispose(self, game)

func check_speak_up_choices(fixture):
	var game = fixture.fixture(self)
	var jack: Player = game.players[0]
	var source: Player = game.players[2]
	var victim: Player = game.players[3]
	jack.general_name = "杰克·安格"
	jack.jack_angle_enabled = true
	var strike = CardBase.create(CardData.CardSubType.STRIKE)
	var chain: EffectChain = game._new_damage_chain(source, victim, null, 1, PHYSICAL)
	chain.skip_targeting = true
	chain.skip_response = true
	await chain.start()
	await game._finish_damage_chain(chain)
	jack.hand.assign([strike])
	check(not game._get_strike_targets(jack).has(source) and game._jack_speak_up_choices(jack, chain.damage) == [strike.sub_type],
		"I05j Speak Up can use a concrete Strike against a distant actual source")
	check(jack.hand == [strike] and jack.jack_prestige == 0, "I05j checking eligibility spends no card or prestige")
	source.equip_card_to_slot("armor", CardBase.create(CardData.CardSubType.TENGJIA))
	check(game._jack_speak_up_choices(jack, chain.damage).is_empty(),
		"I05j distance bypass preserves protection against Strike targeting")
	source.remove_equipment("armor")
	jack.hand.clear()
	check(game._jack_speak_up_choices(jack, chain.damage).is_empty(), "I05j Speak Up requires a payable card")
	jack.hand.append(strike)
	var source_less = DamageRecord.new(null, victim, null, 1)
	source_less.commit()
	check(game._jack_speak_up_choices(jack, source_less).is_empty(), "I05j source-less damage provides no target")
	var jim: Player = game.players[4]
	check(game._spawn_mountain_at(jim, 1, 2) != null and game._spawn_mountain_at(jim, 3, 4) != null
		and game._jack_speak_up_choices(jack, chain.damage).is_empty(), "I05j distance bypass preserves mountain partitions")
	await fixture.dispose(self, game)

func check_gang_equipment(fixture):
	for scenario in ["replace", "cancel", "preempt"]:
		var game = fixture.fixture(self)
		var jack: Player = game.players[0]
		var responder: Player = game.players[1]
		jack.general_name = "杰克·安格"
		jack.jack_angle_enabled = true
		jack.jack_prestige = 4
		jack.hp = 2
		var lion = CardBase.create(CardData.CardSubType.SILVER_LION)
		jack.equip_card_to_slot("armor", lion)
		if scenario == "preempt":
			var sao: Player = game.players[2]
			sao.general_name = "安普提·斯丢皮得"
			var hidden = CardBase.create(CardData.CardSubType.HIDDEN_EQUIPMENT)
			hidden.hidden_category = "armor"
			sao.equip_hidden_card_to_slot("armor", hidden)
			game._sao_reveal_override = func(): return true
		var bridge = LanGameBridge.new()
		root.add_child(bridge)
		bridge.game = game
		var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
		game._set_input_player(responder)
		var results: Array = []
		start_gang_dodge(game, results)
		game._step_remaining = 7.0
		check(bridge.submit(0, bridge.snapshot(0).gang) and bridge.submit(0,
			controls.token(bridge, 0, "使用【八卦阵】")), "I05j Gang offers an unclaimed armor out of turn")
		if scenario == "replace":
			check(bridge.submit(0, controls.token(bridge, 0, "用【八卦阵】替换【白银狮子】"))
				and jack.get_armor() == CardData.CardSubType.BAGUA_ZHEN and jack.hp == 3
				and game.equipment_pool.is_claimed(CardData.CardSubType.BAGUA_ZHEN)
				and game.deck._discard.count(lion) == 1 and jack.hand.is_empty(),
				"I05j Gang consumes one card on confirmation and applies the ordinary loss effect")
		else:
			if scenario == "cancel":
				check(bridge.submit(0, controls.token(bridge, 0, "取消")),
					"I05j Gang allows backing out of the armor replacement")
			check(jack.get_equipment_card("armor") == lion and jack.hp == 2 and jack.hand == [null]
				and game.equipment_pool.is_claimed(CardData.CardSubType.BAGUA_ZHEN) == (scenario == "preempt"),
				"I05j Gang leaves the hand and the old equipment intact after cancellation or Sao preemption")
		check(jack.jack_prestige == 0 and bridge.input_owner() == responder.seat_index
			and game._step_remaining == 7.0 and results.is_empty(),
			"I05j equipment restores the suspended response and remaining time")
		bridge.submit(responder.seat_index, controls.token(bridge, responder.seat_index, "出【闪】"))
		bridge.game = null
		bridge.queue_free()
		await fixture.dispose(self, game)

func check_idle_gang(fixture):
	var game = fixture.fixture(self, 1)
	var jack: Player = game.players[0]
	var current: Player = game.players[1]
	jack.general_name = "杰克·安格"
	jack.jack_angle_enabled = true
	jack.jack_prestige = 4
	current.hand.assign([null])
	game._restore_play_skill_buttons()
	game._start_play_countdown(13.0)
	var revision = game.turn_manager.get_context_revision()
	var bridge = LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
	var old_play = controls.token(bridge, 1, "出牌")
	var gang = bridge.snapshot(0).gang
	check(not old_play.is_empty() and not gang.is_empty() and not bridge.submit(1, gang),
		"I05j idle Gang is offered only to Jack during another player's active turn")
	check(bridge.submit(0, gang) and bridge.input_owner() == 0 and not bridge.submit(1, old_play)
		and not game._end_play_btn.visible,
		"I05j idle Gang temporarily takes ownership and rejects the old play input")
	check(bridge.submit(0, controls.token(bridge, 0, "对%s使用【酒】" % jack.player_name)) and jack.wine_attack_bonus() > 0
		and bridge.input_owner() == 1 and game._play_actor() == current and game._step_remaining == 13.0
		and game._countdown_active and game._end_play_btn.visible
		and game.turn_manager.get_context_revision() == revision and game.turn_manager.current_phase == TurnManager.Phase.PLAY,
		"I05j idle Gang restores the same turn, play controls and remaining time")
	bridge.game = null
	bridge.queue_free()
	await fixture.dispose(self, game)

func check_ai_speak_up(fixture):
	for revealed in [false, true]:
		var game = fixture.fixture(self)
		game.lan_enabled = false
		game.game_mode = GameModes.CLASSIC
		var jack: Player = game.players[1]
		var attacker: Player = game.players[2]
		var victim: Player = game.players[3]
		jack.general_name = "杰克·安格"
		jack.jack_angle_enabled = true
		jack.identity = "忠臣"
		attacker.identity = "反贼"
		attacker.identity_revealed = revealed
		var strike = CardBase.create(CardData.CardSubType.STRIKE)
		jack.hand.assign([strike, CardBase.create(CardData.CardSubType.NULLIFICATION)])
		await game._deal_damage_result(attacker, victim, 1, PHYSICAL)
		check(attacker.hp == (4 if revealed else 5) and jack.hand_size() == (1 if revealed else 2)
			and jack.jack_prestige == int(revealed) and not game.turn_manager._get_turn_count("strike", jack.seat_index),
			"I05j AI Speak Up pays a real card only against the publicly hostile source")
		var row: Dictionary = PlayerObservation.capture(game.players, victim, TurnManager.Phase.PLAY, 0).players[jack.seat_index]
		check(row.jack_prestige == jack.jack_prestige and row.identity == "" and not row.has("jack_revenge_source_id"),
			"I05j observes public prestige without exposing identity or a private revenge handle")
		await fixture.dispose(self, game)

func check_empty_gang_rescue(fixture):
	for human in [false, true]:
		var game = fixture.fixture(self, 1)
		game.lan_enabled = human
		game._rescue_choice_override = Callable()
		var jack: Player = game.players[1]
		jack.general_name = "杰克·安格"
		jack.jack_angle_enabled = true
		jack.jack_prestige = 4
		jack.hp = 0
		var outcomes: Array = []
		if human:
			var bridge = LanGameBridge.new()
			root.add_child(bridge)
			bridge.game = game
			var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
			start_jack_dying(game, jack, outcomes)
			check(not bridge.snapshot(1).gang.is_empty() and bridge.submit(1, bridge.snapshot(1).gang)
				and bridge.submit(1, controls.token(bridge, 1, "使用【酒】")),
				"I05j empty-handed Jack can activate Gang even when nobody holds a rescue card")
			bridge.game = null
			bridge.queue_free()
		else:
			outcomes.append(await game._resolve_dying(jack, null, "gang_test"))
		check(outcomes == [0] and jack.hp == 1 and jack.jack_prestige == 0 and jack.hand.is_empty(),
			"I05j empty-handed Jack completes ordinary rescue exactly once after Gang")
		await fixture.dispose(self, game)

func start_paid_strike(game, attacker: Player, jack: Player, outcomes: Array) -> void:
	outcomes.append(await game._resolve_borrowed_strike(attacker, [jack], CardData.CardSubType.STRIKE,
		func(): return true))

func check_gang_dodge_resume(fixture):
	for had_dodge in [false, true]:
		var game = fixture.fixture(self, 1)
		game._dodge_override = Callable()
		var jack: Player = game.players[0]
		var attacker: Player = game.players[1]
		jack.general_name = "杰克·安格"
		jack.jack_angle_enabled = true
		jack.jack_prestige = 4
		if had_dodge: jack.hand.assign([CardBase.create(CardData.CardSubType.DODGE)])
		attacker.hand.assign([CardBase.create(CardData.CardSubType.STRIKE)])
		var bridge = LanGameBridge.new()
		root.add_child(bridge)
		bridge.game = game
		var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
		var outcomes: Array = []
		start_paid_strike(game, attacker, jack, outcomes)
		var old_dodge = controls.token(bridge, 0, "出【闪】")
		game._step_remaining = 12.0
		check(old_dodge.is_empty() != had_dodge and bridge.submit(0, bridge.snapshot(0).gang)
			and not bridge.submit(0, old_dodge) and controls.token(bridge, 0, "出【闪】").is_empty(),
			"I05j-Q20 Gang cannot directly pay the suspended Dodge response")
		check(bridge.submit(0, controls.token(bridge, 0, "取消")) and game._step_remaining == 12.0
			and jack.jack_prestige == 0 and jack.hand_size() == 1 + int(had_dodge),
			"I05j-Q20 Gang keeps the new card and restores the original Dodge timer")
		check(bridge.submit(0, controls.token(bridge, 0, "出【闪】")) and not outcomes.is_empty()
			and jack.hp == 5 and jack.hand_size() == int(had_dodge),
			"I05j-Q20 the restored original response can use present cards without taking damage")
		bridge.game = null
		bridge.queue_free()
		await fixture.dispose(self, game)

func check_native_opening():
	var previous = [GameManager.selected_players, GameManager.selected_mode, GameManager.selected_general,
		GameManager.random_general, GameManager.random_identity, MainMenu.random_mode]
	MainMenu.random_mode = false
	var menu = load("res://Scenes/MainMenu.tscn").instantiate()
	menu.set_script(load("res://Test/leo_menu_observer.gd"))
	root.add_child(menu)
	await process_frame
	menu._start_test_game(3, GameModes.FREE_FOR_ALL)
	await process_frame
	var buttons = menu.get_node("Center/Box/Page").get_children().filter(func(node):
		return node is Button and not node.is_queued_for_deletion() and "杰克·安格" in node.text)
	check(buttons.size() == 1 and "【杠】" in buttons[0].text, "I05j actual native opening exposes Jack's skills")
	if buttons.size() == 1:
		buttons[0].pressed.emit()
		var game: GameManager = load("res://Scenes/Game.tscn").instantiate()
		game.auto_start = false
		root.add_child(game)
		await process_frame
		game.start_game()
		var jack: Player = game.players[0]
		check(jack.has_jack_angle_skills() and jack.hp == 4, "I05j native game creates the selected Jack with base health")
		jack.jack_prestige = 4
		await process_frame
		await process_frame
		check(game._jack_gang_btn.is_visible_in_tree(), "I05j single-player Jack has a visible Gang button")
		game._jack_gang_btn.pressed.emit()
		check(jack.jack_prestige == 0 and not game._choice_prompt_stack.is_empty(),
			"I05j actual native Gang control pays and opens the card menu")
		if not game._choice_prompt_stack.is_empty(): game._choice_prompt_stack.back().answer.submit(-1)
		game.queue_free()
		await process_frame
	menu.queue_free()
	await process_frame
	GameManager.selected_players = previous[0]
	GameManager.selected_mode = previous[1]
	GameManager.selected_general = previous[2]
	GameManager.random_general = previous[3]
	GameManager.random_identity = previous[4]
	MainMenu.random_mode = previous[5]

func check_gang_declaration_resume(fixture):
	for mode in ["selector", "target", "reset"]:
		var game = fixture.fixture(self, 1)
		var jack: Player = game.players[0]
		var actor: Player = game.players[1]
		actor.hand.assign([null])
		jack.general_name = "杰克·安格"
		jack.jack_angle_enabled = true
		jack.jack_prestige = 4
		game._restore_play_skill_buttons()
		game._start_play_countdown(16.0)
		var bridge = LanGameBridge.new()
		root.add_child(bridge)
		bridge.game = game
		var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
		if mode != "target":
			check(bridge.submit(1, controls.token(bridge, 1, "出牌")), "I05j normal card selector opens before Gang")
		else:
			game._enter_targeting_mode(CardData.CardSubType.STRIKE)
		var selector = game._active_play_selector()
		var original = bridge.snapshot(1)
		var old_token = original.targets.get("2", "") if mode == "target" else controls.token(bridge, 1, "基本牌")
		check(not old_token.is_empty() and bridge.submit(0, bridge.snapshot(0).gang)
			and not bridge.submit(1, old_token) and game._active_play_selector() == null,
			"I05j Gang pauses a normal declaration without accepting its prior input")
		if mode == "reset":
			var old_cancel = controls.token(bridge, 0, "取消")
			game.reset_game_over_state()
			await process_frame
			await process_frame
			check(game._jack_gang_frames.is_empty() and game._active_play_selector() == null
				and not bridge.submit(0, old_cancel), "I05j resetting idle Gang drops both the old selector and lease")
		else:
			check(bridge.submit(0, controls.token(bridge, 0, "取消")) and bridge.input_owner() == 1
				and game._step_remaining == 16.0 and game._active_play_selector() == selector
				and game._is_targeting == (mode == "target"), "I05j resumes the original valid selection after Gang")
		bridge.game = null
		bridge.queue_free()
		await fixture.dispose(self, game)

func start_speak_up(game, source, victim, outcomes: Array) -> void:
	outcomes.append(await game._deal_damage_result(source, victim, 1, PHYSICAL))

func check_speak_up_settlement(fixture):
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
	for mode in ["confirm", "timeout", "dodged", "cancel"]:
		var game = fixture.fixture(self)
		var jack: Player = game.players[0]
		var victim: Player = game.players[1]
		var source: Player = game.players[2]
		var extra: Player = game.players[3]
		jack.general_name = "杰克·安格"
		jack.jack_angle_enabled = true
		jack.jack_prestige = 3
		if mode in ["confirm", "timeout"]:
			jack.equip_card_to_slot("weapon", CardBase.create(CardData.CardSubType.FANGTIAN_HALBERD))
		var strike = CardBase.create(CardData.CardSubType.STRIKE)
		jack.hand.assign([strike])
		source.hand.assign([CardBase.create(CardData.CardSubType.DODGE)])
		extra.hand.assign([CardBase.create(CardData.CardSubType.DODGE)])
		victim.general_name = "凯文·罗本"
		game._kaiwen_override = func(): return true
		game._rps_override = func(p): return GameManager.RPS_ROCK if p == victim else GameManager.RPS_SCISSORS
		var dodge_prestige: Array[int] = []
		game._dodge_override = func():
			dodge_prestige.append(jack.jack_prestige)
			return dodge_prestige.size() == 1
		if mode == "dodged":
			game.turn_manager.current_player_idx = source.seat_index
			game.turn_manager.play_actor_idx = source.seat_index
		game.turn_manager._set_turn_count("strike", 1, jack.seat_index)
		var bridge = LanGameBridge.new()
		root.add_child(bridge)
		bridge.game = game
		var results: Array = []
		start_speak_up(game, source, victim, results)
		await process_frame
		var choice = controls.token(bridge, 0, "取消" if mode == "cancel" else "使用【杀】")
		check(not choice.is_empty() and not bridge.submit(1, choice) and victim.hand_size() == 2,
			"I05j-Q9 Kevin completes the draw first and the Speak Up prompt belongs to Jack")
		check(bridge.submit(0, choice), "I05j Jack can submit the real Speak Up choice")
		if mode in ["confirm", "timeout"]:
			await process_frame
			var extra_token = controls.token(bridge, 0, extra.player_name)
			check(not game._get_strike_targets(jack).has(extra) and bridge.submit(0, extra_token),
				"I05j-Q7 Fangtian can add a target beyond the ordinary range")
			if mode == "timeout":
				game._countdown_on_timeout.call()
			else:
				var confirm = controls.token(bridge, 0, "确认出杀")
				check(bridge.submit(0, confirm), "I05j confirmed extra Strike uses the real Fangtian window")
		for _frame in 3: await process_frame
		check(results.size() == 1 and not results[0].invalidated
			and game.turn_manager._get_turn_count("strike", jack.seat_index) == 1,
			"I05j-Q1 Speak Up settles without changing the spent regular Strike count")
		if mode == "confirm":
			check(jack.hand.is_empty() and source.hp == 5 and extra.hp == 4 and game.deck._discard.count(strike) == 1,
				"I05j both Fangtian targets share one paid Strike; the first target dodges")
			check(dodge_prestige == [3, 3] and jack.jack_prestige == 4,
				"I05j-Q8 prestige arrives only after the entire Strike")
		elif mode == "timeout":
			check(source.hand.is_empty() and extra.hand_size() == 1 and dodge_prestige == [3]
				and game.deck._discard.count(strike) == 1 and jack.jack_prestige == 4,
				"I05j-Q10 timing out after checking extra targets strikes only the fixed target")
		elif mode == "dodged":
			check(source.hp == 5 and dodge_prestige == [3] and jack.jack_prestige == 4
				and game.deck._discard.count(strike) == 1 and bridge.input_owner() == source.seat_index,
				"I05j-Q8 a fully dodged out-of-turn Strike grants prestige and restores the turn owner's input")
		else:
			check(jack.hand == [strike] and jack.jack_prestige == 3 and dodge_prestige.is_empty(),
				"I05j declining Speak Up leaves cards and prestige unchanged")
		bridge.game = null
		bridge.queue_free()
		await fixture.dispose(self, game)

func start_gang_dodge(game, results: Array) -> void:
	results.append(await game._show_dodge_prompt("攻击者", "杀"))

func start_gang_inner(game, results: Array) -> void:
	results.append(await game._show_choice_popup("【杠】测试插入窗口", ["完成插入窗口"]))

func check_gang_prompt_suspension(fixture):
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
	for mode in ["nested", "immediate", "invalidated"]:
		var game = fixture.fixture(self)
		var bridge = LanGameBridge.new()
		root.add_child(bridge)
		bridge.game = game
		game._set_input_player(game.players[2])
		var results: Array = []
		start_gang_dodge(game, results)
		var old_token = controls.token(bridge, 2, "出【闪】")
		var old_timeout = game._countdown_on_timeout
		game._step_remaining = 12.0
		var pending = game._pause_choice_for_jack_gang()
		pending.answer.submit(1)
		old_timeout.call()
		check(results.is_empty() and pending.answer.paused and not game._countdown_active,
			"I05j-Q3 pause ignores original input and timeout: " + mode)
		if mode == "nested":
			check(not bridge.submit(2, old_token) and not pending.overlay.visible,
				"I05j-Q3 the suspended window exposes no usable LAN control")
			game._set_input_player(game.players[0])
			var inner: Array = []
			start_gang_inner(game, inner)
			var inner_token = controls.token(bridge, 0, "完成插入窗口")
			check(bridge.input_owner() == 0 and not bridge.submit(2, inner_token) and bridge.submit(0, inner_token),
				"I05j-Q3 nested choices belong to the interrupting seat")
			check(inner == [0] and results.is_empty() and not game._countdown_active,
				"I05j-Q3 closing the inner window does not start the suspended clock")
		if mode == "invalidated":
			game.turn_manager.play_actor_idx = 1
			game.turn_manager.play_actor_idx = 0
		game._resume_choice_after_jack_gang(pending)
		if mode == "invalidated":
			check(results == [GameManager.CHOICE_INVALID] and game._choice_prompt_stack.is_empty(),
				"I05j-Q3 a changed original context cannot be restored")
		else:
			check(bridge.input_owner() == 2 and game._step_remaining == 12.0 and not bridge.submit(2, old_token),
				"I05j-Q3 resume restores the original owner and budget with a fresh token")
			var current_token = controls.token(bridge, 2, "出【闪】")
			check(not current_token.is_empty() and bridge.submit(2, current_token) and results == [1],
				"I05j-Q3 the original response can be submitted once after resuming")
		bridge.game = null
		bridge.queue_free()
		await fixture.dispose(self, game)

func check_gang_payment(fixture):
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
	for stolen in [false, true]:
		var game = fixture.fixture(self)
		var jack: Player = game.players[0]
		var sunny: Player = game.players[1]
		jack.general_name = "杰克·安格"
		jack.jack_angle_enabled = true
		jack.jack_prestige = 4
		if stolen:
			sunny.general_name = "桑尼·斯派"
			game._corruption_choice_override = func(_actor, _batch, _stage, _valid): return 0
			game._rps_override = func(p): return GameManager.RPS_ROCK if p == sunny else GameManager.RPS_SCISSORS
		var bridge = LanGameBridge.new()
		root.add_child(bridge)
		bridge.game = game
		game._set_input_player(game.players[2])
		var results: Array = []
		start_gang_dodge(game, results)
		game._step_remaining = 9.0
		var frame = await game._begin_jack_gang(jack)
		check(not frame.is_empty() and jack.jack_prestige == 0 and results.is_empty() and not game._countdown_active,
			"I05j Gang pays four prestige and pauses the original Dodge before drawing")
		check(jack.hand_size() == (0 if stolen else 1) and sunny.hand_size() == (1 if stolen else 0),
			"I05j-Q12 the actual extra draw can be taken by Corruption")
		game._finish_jack_gang(frame)
		var response = controls.token(bridge, 2, "出【闪】")
		check(jack.jack_prestige == 0 and game._step_remaining == 9.0
			and not response.is_empty() and bridge.submit(2, response) and results == [1],
			"I05j-Q12 finishing restores the Dodge without refunding the paid prestige")
		bridge.game = null
		bridge.queue_free()
		await fixture.dispose(self, game)

func check_nested_gang(fixture):
	var game = fixture.fixture(self)
	var jack: Player = game.players[0]
	jack.general_name = "杰克·安格"
	jack.jack_angle_enabled = true
	jack.jack_prestige = 8
	var bridge = LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
	var dodge: Array = []
	game._set_input_player(game.players[2])
	start_gang_dodge(game, dodge)
	game._step_remaining = 11.0
	var first = await game._begin_jack_gang(jack)
	game._set_input_player(jack)
	var selector: Array = []
	start_gang_inner(game, selector)
	game._step_remaining = 7.0
	var second = await game._begin_jack_gang(jack)
	check(not first.is_empty() and not second.is_empty() and game._jack_gang_frames.size() == 2
		and jack.jack_prestige == 0 and jack.hand_size() == 2, "I05j-Q15 both Gang invocations independently pay and draw")
	game._finish_jack_gang(first)
	check(game._jack_gang_frames.size() == 2 and not game._countdown_active,
		"I05j-Q15 the outer Gang cannot finish before the inner Gang")
	game._finish_jack_gang(second)
	var inner_token = controls.token(bridge, 0, "完成插入窗口")
	check(game._step_remaining == 7.0 and dodge.is_empty() and bridge.submit(0, inner_token) and selector == [0],
		"I05j-Q15 the inner Gang first restores the outer Gang selector and its own clock")
	game._finish_jack_gang(first)
	var dodge_token = controls.token(bridge, 2, "出【闪】")
	check(game._jack_gang_frames.is_empty() and game._step_remaining == 11.0
		and bridge.submit(2, dodge_token) and dodge == [1], "I05j-Q15 the outer Gang finally restores the original Dodge")
	bridge.game = null
	bridge.queue_free()
	await fixture.dispose(self, game)

func start_yudaxi_rescue(game, rescuer: Player, dying: Player, results: Array) -> void:
	game._set_input_player(rescuer)
	var options: Array[int] = [CardData.CardSubType.PEACH]
	results.append(await game._show_rescue_prompt(rescuer, dying, options))

func check_gang_yudaxi_priority(fixture):
	var game = fixture.fixture(self)
	var jack: Player = game.players[0]
	var owner: Player = game.players[1]
	var victim: Player = game.players[2]
	var rescuer: Player = game.players[3]
	jack.general_name = "杰克·安格"
	jack.jack_angle_enabled = true
	jack.jack_prestige = 4
	rescuer.hand.assign([CardBase.create(CardData.CardSubType.PEACH)])
	victim.hp = 2
	var targets: Array[Player] = [victim]
	var settle = func(dying: Player):
		var answers: Array = []
		start_yudaxi_rescue(game, rescuer, dying, answers)
		var window = game._choice_prompt_stack.back()
		var blocked = await game._begin_jack_gang(jack)
		check(game.yudaxi.is_active() and blocked.is_empty() and jack.jack_prestige == 4
			and jack.hand.is_empty() and answers.is_empty() and not window.answer.paused,
			"I05j-Q14 active Yudaxi rescue rejects Gang without paying or suspending")
		window.answer.submit(CardData.CardSubType.PEACH)
		await game._use_rescue_card(rescuer, dying, answers[0])
	await game.yudaxi.resolve(owner, func(_p): return targets, settle,
		func(_p, _n): pass, func(): return false, func(): pass)
	var results: Array = []
	game._set_input_player(rescuer)
	start_gang_dodge(game, results)
	var frame = await game._begin_jack_gang(jack)
	check(not game.yudaxi.is_active() and not frame.is_empty() and jack.jack_prestige == 0,
		"I05j-Q14 Gang is available again after Yudaxi finishes")
	game._finish_jack_gang(frame)
	game._choice_prompt_stack.back().answer.submit(0)
	await fixture.dispose(self, game)

func start_jack_dying(game, jack: Player, results: Array) -> void:
	results.append(await game._resolve_dying(jack, null, "gang_test"))

func check_gang_rescue(fixture):
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
	for mode in ["confirm", "timeout", "own_timeout"]:
		var rescue_seat = 0 if mode == "own_timeout" else 1
		var game = fixture.fixture(self, rescue_seat)
		var jack: Player = game.players[0]
		var rescuer: Player = game.players[rescue_seat]
		jack.general_name = "杰克·安格"
		jack.jack_angle_enabled = true
		jack.jack_prestige = 4
		jack.hp = 0
		var peach = CardBase.create(CardData.CardSubType.PEACH)
		rescuer.hand.assign([peach])
		game._rescue_choice_override = Callable()
		var bridge = LanGameBridge.new()
		root.add_child(bridge)
		bridge.game = game
		var outcomes: Array = []
		start_jack_dying(game, jack, outcomes)
		game._step_remaining = 8.0
		var token = bridge.snapshot(0).gang
		check(bridge.input_owner() == rescue_seat and not token.is_empty() and bridge.snapshot(1).gang.is_empty()
			and not bridge.submit(1, token) and bridge.submit(0, token),
			"I05j-Q16 only dying Jack can interrupt the other seat's real rescue window")
		var use = controls.token(bridge, 0, "使用【桃】")
		check(not use.is_empty() and jack.jack_prestige == 0 and jack.hand_size() == (2 if mode == "own_timeout" else 1),
			"I05j-Q16 Jack pays and can turn the drawn wildcard into Peach")
		if mode != "confirm":
			game._countdown_on_timeout.call()
			var state = bridge.snapshot(rescue_seat)
			var option = state.controls.filter(func(control): return "桃" in control.text and not control.disabled)
			check(bridge.input_owner() == rescue_seat and jack.is_dying() and game._step_remaining == 8.0
				and option.size() == 1 and bridge.submit(rescue_seat, option[0].id),
				"I05j-Q13 timeout keeps Jack's card and restores the original rescuer")
		else:
			check(bridge.submit(0, use), "I05j-Q16 Jack submits Peach through the real LAN input")
		for _frame in 3: await process_frame
		check(jack.hp == 1 and outcomes.size() == 1 and outcomes[0] != GameManager.CHOICE_INVALID
			and game._dying_contexts.is_empty() and game._jack_gang_frames.is_empty(),
			"I05j-Q16 the original dying resolution completes successfully")
		if mode == "confirm":
			check(rescuer.hand == [peach] and jack.hand.is_empty(),
				"I05j-Q16 an unnecessary original rescue uses no card")
		else:
			check(jack.hand_size() == 1 and jack.jack_prestige == 0,
				"I05j-Q13 Gang's drawn card remains after the resumed rescue")
		bridge.game = null
		bridge.queue_free()
		await fixture.dispose(self, game)

func start_gang_nullification(game, results: Array) -> void:
	results.append(await game._ask_nullification_round_result("【决斗】是否打出无懈？"))

func check_gang_active_card(fixture):
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
	for mode in ["hold", "current_responder", "peach", "strike", "wine", "multi", "multi_timeout"]:
		var game = fixture.fixture(self)
		var current: Player = game.players[1]
		var jack: Player = current if mode == "current_responder" else game.players[2]
		jack.general_name = "杰克·安格"
		jack.jack_angle_enabled = true
		jack.jack_prestige = 4
		jack.hp = 3
		var extra: Player = game.players[3]
		var fangtian = mode in ["multi", "multi_timeout"]
		if fangtian: jack.equip_card_to_slot("weapon", CardBase.create(CardData.CardSubType.FANGTIAN_HALBERD))
		game.turn_manager._set_turn_count("strike", 1, jack.seat_index)
		game.turn_manager._set_turn_count("wine", 1, jack.seat_index)
		current.hand.assign([CardBase.create(CardData.CardSubType.NULLIFICATION)])
		game._nullify_override = Callable()
		var bridge = LanGameBridge.new()
		root.add_child(bridge)
		bridge.game = game
		var results: Array = []
		start_gang_nullification(game, results)
		game._step_remaining = 9.0
		var gang = bridge.snapshot(jack.seat_index).gang
		check(bridge.input_owner() == current.seat_index and not gang.is_empty()
			and bridge.submit(jack.seat_index, gang), "I05j-Q17 Jack may interrupt a real Nullification window")
		var active_controls = bridge.snapshot(jack.seat_index).controls
		check(not active_controls.any(func(control): return "无懈" in control.text)
			and jack.hand_size() == (2 if mode == "current_responder" else 1)
			and jack.jack_prestige == 0 and results.is_empty(),
			"I05j-Q17 no Nullification is available as Gang's active card")
		var button = "取消"
		if mode == "peach": button = "对%s使用【桃】" % jack.player_name
		if mode in ["strike", "multi", "multi_timeout"]: button = "对%s使用【杀】" % current.player_name
		if mode == "wine": button = "对%s使用【酒】" % jack.player_name
		var select = controls.token(bridge, jack.seat_index, button)
		game._step_remaining = 6.0
		check(bridge.submit(jack.seat_index, select), "I05j Gang can select or decline a basic active card: " + mode)
		if fangtian:
			var additional = controls.token(bridge, jack.seat_index, extra.player_name)
			check(game._step_remaining == 6.0 and bridge.submit(jack.seat_index, additional),
				"I05j Gang Fangtian keeps the same selection budget and can add a legal target")
			if mode == "multi_timeout":
				game._countdown_on_timeout.call()
			else:
				check(bridge.submit(jack.seat_index, controls.token(bridge, jack.seat_index, "确认出杀")),
					"I05j Gang confirms its single Strike with multiple legal targets")
		check(game._step_remaining == 9.0 and bridge.input_owner() == current.seat_index and results.is_empty(),
			"I05j finishing Gang restores the original Nullification window and its timer")
		if mode != "current_responder":
			var skip = controls.token(bridge, current.seat_index, "放弃")
			check(bridge.submit(current.seat_index, skip), "I05j the original responder can resolve its own window")
		if mode in ["hold", "current_responder", "multi_timeout"]:
			var nullify = controls.token(bridge, jack.seat_index, "打出【无懈可击】")
			check(bridge.submit(jack.seat_index, nullify) and results.size() == 1 and results[0].actor == jack
				and jack.hand_size() == (1 if mode == "current_responder" else 0),
				"I05j-Q17 Jack can pay after resuming the normal chain: " + mode)
			if mode == "multi_timeout":
				check(current.hp == 5 and extra.hp == 5, "I05j-Q13 Fangtian timeout keeps the card without declaring any Strike")
		else:
			check(jack.hand.is_empty() and results.size() == 1 \
				and jack.hp == (4 if mode == "peach" else 3) and current.hp == (4 if mode in ["strike", "multi"] else 5)
				and extra.hp == (4 if mode == "multi" else 5) and jack.wine_attack_bonus() == (1 if mode == "wine" else 0)
				and game.turn_manager._get_turn_count("strike", jack.seat_index) == 1
				and game.turn_manager._get_turn_count("wine", jack.seat_index) == 1,
				"I05j Gang resolves one active basic card without spending an ordinary Strike or Wine allowance")
		bridge.game = null
		bridge.queue_free()
		await fixture.dispose(self, game)

func start_gang_judgment(game, holder: Player, results: Array) -> void:
	results.append(await game._run_judgment(holder, false))

func check_gang_mid_judgment(fixture):
	var game = fixture.fixture(self)
	var jack: Player = game.players[0]
	var responder: Player = game.players[1]
	jack.general_name = "杰克·安格"
	jack.jack_angle_enabled = true
	jack.jack_prestige = 4
	jack.max_hp = 4
	jack.hp = 4
	var indulgence = CardBase.create(CardData.CardSubType.INDULGENCE)
	jack.judgment_cards.assign([indulgence])
	responder.hand.assign([CardBase.create(CardData.CardSubType.NULLIFICATION)])
	game._nullify_override = Callable()
	game.turn_manager.current_phase = TurnManager.Phase.JUDGE
	var bridge = LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
	var results: Array = []
	start_gang_judgment(game, jack, results)
	game._step_remaining = 9.0
	var gang = bridge.snapshot(jack.seat_index).gang
	check(bridge.input_owner() == responder.seat_index and bridge.submit(jack.seat_index, gang),
		"I05j-Q18 Jack interrupts his own in-progress judgment")
	var use_lightning = controls.token(bridge, jack.seat_index, "对%s使用【闪电】" % jack.player_name)
	check(bridge.submit(jack.seat_index, use_lightning) and jack.judgment_cards.size() == 2
		and jack.judgment_cards[0] == indulgence and not game.turn_manager.skip_play_phase,
		"I05j-Q18 Lightning is appended while the original judgment remains pending")
	var lightning: CardBase = jack.judgment_cards.back()
	check(bridge.snapshot(responder.seat_index).labels.any(func(label): return "闪电" in label)
		and bridge.submit(responder.seat_index, controls.token(bridge, responder.seat_index, "放弃"))
		and not game.turn_manager.skip_play_phase and jack.judgment_cards == [indulgence] and jack.hp == 1
		and results.is_empty() and game._step_remaining == 9.0,
		"I05j-Q18 Lightning resolves first, then restores the original Indulgence timer")
	check(bridge.submit(responder.seat_index, controls.token(bridge, responder.seat_index, "放弃"))
		and results == [true] and game.turn_manager.skip_play_phase and jack.hp == 1 and jack.judgment_cards.is_empty()
		and game.deck._discard.count(indulgence) == 1 and game.deck._discard.count(lightning) == 1,
		"I05j-Q18 Lightning resolves in the same JUDGE phase without repeating either card")
	bridge.game = null
	bridge.queue_free()
	await fixture.dispose(self, game)

func check_gang_prep_quota(fixture):
	var game = fixture.fixture(self)
	var jack: Player = game.players[0]
	var target: Player = game.players[1]
	var leo: Player = game.players[3]
	jack.general_name = "杰克·安格"
	jack.jack_angle_enabled = true
	jack.jack_prestige = 4
	leo.general_name = "里奥·普利威尔"
	leo.prep_tokens = 1
	var held = CardBase.create(CardData.CardSubType.NULLIFICATION)
	target.hand.assign([held])
	game.turn_manager._set_turn_count("duel", 2, jack.seat_index)
	game.turn_manager._set_turn_count("steal", 2, jack.seat_index)
	game._zone_pick_override = func(): return "hand"
	var offered: Array = []
	game._prep_replace_override = func(_leo, _user, fixed, sub, options):
		if fixed == target and sub == CardData.CardSubType.DISMANTLE:
			offered.assign(options)
			return CardData.CardSubType.DUEL
		return -1
	var bridge = LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	game._set_input_player(game.players[2])
	var results: Array = []
	start_gang_dodge(game, results)
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
	check(bridge.submit(0, bridge.snapshot(0).gang) and bridge.submit(0,
		controls.token(bridge, 0, "对%s使用【过河拆桥】" % target.player_name)),
		"I05j-Q19 Gang can use a normal trick after its ordinary allowance is exhausted")
	check(offered.has(CardData.CardSubType.DUEL) and target.hp == 4 and target.hand == [held]
		and game.deck._discard.any(func(card): return card.sub_type == CardData.CardSubType.DISMANTLE),
		"I05j-Q19 Prep changes the already paid Gang Dismantle into a Duel at the same target")
	check(game.turn_manager._get_turn_count("duel", 0) == 2 and game.turn_manager._get_turn_count("steal", 0) == 2
		and bridge.input_owner() == 2 and game._jack_gang_frames.is_empty(),
		"I05j-Q19 neither the original trick nor its replacement changes the ordinary counts")
	bridge.submit(2, controls.token(bridge, 2, "出【闪】"))
	bridge.game = null
	bridge.queue_free()
	await fixture.dispose(self, game)
