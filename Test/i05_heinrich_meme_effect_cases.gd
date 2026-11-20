extends RefCounted

func strike(game, target, completed: Array) -> void:
	await game.execute_card_on_target(target, CardData.CardSubType.STRIKE)
	completed.append(true)

func duel(game, target, completed: Array) -> void:
	await game.execute_card_on_target(target, CardData.CardSubType.DUEL)
	completed.append(true)

func virtual_duel(game, owner, target, completed: Array) -> void:
	await game._resolve_wrestling_counter(owner, target)
	completed.append(true)

func run(t) -> void:
	var saved = [GameManager.selected_players, GameManager.selected_mode, GameManager.selected_general, GameManager.random_general, GameManager.random_identity]
	var fixture = load("res://Test/i05_sally_jiegui_cases.gd").new()
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
	for mode in ["confirm", "extra", "timeout", "virtual", "replacement"]:
		var game = fixture.fixture(t)
		var owner: Player = game.players[0]
		var target: Player = game.players[4]
		var isolated: Player = game.players[1]
		owner.general_name = "海因里希·迷因"
		owner.heinrich_meme_enabled = true
		owner.max_hp = 5
		owner.hp = 4
		var bridge = LanGameBridge.new()
		t.root.add_child(bridge)
		bridge.game = game
		var completed: Array = []
		var dragon: Player
		if mode == "replacement":
			var leo: Player = game.players[2]
			leo.general_name = "里奥·普利威尔"
			leo.prep_tokens = 1
			game._prep_replace_override = func(_who, _actor, _fixed, _current, _options):
				return CardData.CardSubType.PEACH_GARDEN
			owner.heinrich_meme_counter.record(game.turn_manager.turn_id, CardData.CardSubType.PEACH_GARDEN)
			owner.heinrich_meme_counter.record(game.turn_manager.turn_id, CardData.CardSubType.PEACH_GARDEN)
			owner.hand.append(CardBase.create(CardData.CardSubType.DUEL))
			duel(game, target, completed)
		elif mode == "virtual":
			# Feed the existing virtual Duel boundary, with future copied skills
			# represented by the enabled test body rather than opening the roster.
			owner.heinrich_meme_counter.record(game.turn_manager.turn_id, CardData.CardSubType.DUEL)
			owner.heinrich_meme_counter.record(game.turn_manager.turn_id, CardData.CardSubType.DUEL)
			virtual_duel(game, owner, target, completed)
		else:
			owner.heinrich_meme_counter.record(game.turn_manager.turn_id, CardData.CardSubType.FIRE_STRIKE)
			owner.heinrich_meme_counter.record(game.turn_manager.turn_id, CardData.CardSubType.THUNDER_STRIKE)
			owner.hand.append(CardBase.create(CardData.CardSubType.STRIKE))
			if mode == "extra": owner.heinrich_meme_uses = 2
			game._spawn_mountain_at(target, 0, 1)
			game._spawn_mountain_at(target, 3, 4)
			dragon = load("res://Test/i03_summon_cases.gd").new().seed_dragon(game, target)
			if mode == "extra":
				var witnesses: Array[Player] = [owner]
				game.fire_dragon_state.record_use(game.unit_registry.id_for(dragon), 1, witnesses)
			strike(game, target, completed)
		await t.process_frame
		var confirm = controls.token(bridge, 0, "发动玩烂梗")
		t.check(not confirm.is_empty() and owner.hand.is_empty() and target.hp == 5 and completed.is_empty(), "I05f-3b accepted card opens skill before effect: " + mode)
		if not confirm.is_empty():
			t.check(not bridge.submit(4, confirm), "I05f-3b skill prompt belongs to the actual card actor")
			if mode == "timeout": game._countdown_on_timeout.call()
			else: bridge.submit(0, confirm)
		if mode == "extra":
			await t.process_frame
			var add = controls.token(bridge, 0, "追加一轮")
			t.check(not add.is_empty() and target.hp == 5 and not bridge.submit(0, confirm), "I05f-3b third activation asks before either damage round")
			if not add.is_empty(): bridge.submit(0, add)
		for _frame in 4: await t.process_frame
		var expected_hp = {"confirm": 3, "extra": 2, "timeout": 4, "virtual": 3, "replacement": 5}
		t.check(completed == [true] and target.hp == expected_hp[mode] and game._pending_card_actions.is_empty(), "I05f-3b finish original card after skill: " + mode)
		var uses = 3 if mode == "extra" else int(mode != "timeout")
		t.check(owner.heinrich_meme_uses == uses, "I05f-3b only confirmation counts as activation: " + mode)
		if mode == "replacement":
			t.check(owner.hp == 5 and owner.heinrich_meme_counter.count(CardData.CardSubType.DUEL) == 0, "I05f-3b only final replacement name counts")
		elif mode == "virtual":
			t.check(owner.heinrich_meme_counter.count(CardData.CardSubType.DUEL) == 3, "I05f-3b no-hand virtual use counts exactly once")
		else:
			t.check(dragon.hp == (1 if mode == "extra" else 3), "I05f-3b only revealed Dragon takes damage")
			t.check(isolated.hp == 5 and owner.heinrich_meme_counter.count(CardData.CardSubType.STRIKE) == 3, "I05f-3b isolated target excluded and three Strike names grouped")
		bridge.game = null
		bridge.queue_free()
		await fixture.dispose(t, game)
	await check_bonus_tiers(t, fixture, controls, false)
	await check_bonus_tiers(t, fixture, controls, true)
	await check_remaining_entries(t, fixture, controls)
	await check_ai_and_stale_window(t, fixture, controls)
	await check_self_rescue(t, fixture, controls)
	await check_committed_aoe_after_source_death(t, fixture, controls)
	GameManager.selected_players = saved[0]
	GameManager.selected_mode = saved[1]
	GameManager.selected_general = saved[2]
	GameManager.random_general = saved[3]
	GameManager.random_identity = saved[4]

func check_bonus_tiers(t, fixture, controls, decline_first: bool) -> void:
	var game = fixture.fixture(t)
	var owner: Player = game.players[0]
	var target: Player = game.players[4]
	owner.general_name = "海因里希·迷因"
	owner.heinrich_meme_enabled = true
	owner.capture_game_start_state()
	for player in game.players:
		if player != owner:
			player.hp = 100
			player.max_hp = 100
	var bridge = LanGameBridge.new()
	t.root.add_child(bridge)
	bridge.game = game

	var last_activation = 9 if decline_first else 27
	for activation in range(1, last_activation + 1):
		# Supply the first two accepted names of the new actual turn. The third
		# is paid and resolved through the same server entry as ordinary play.
		game.turn_manager.turn_id += 1
		game.turn_manager.strike_count_this_turn = 0
		owner.heinrich_meme_counter.record(game.turn_manager.turn_id, CardData.CardSubType.FIRE_STRIKE)
		owner.heinrich_meme_counter.record(game.turn_manager.turn_id, CardData.CardSubType.THUNDER_STRIKE)
		owner.hand.append(CardBase.create(CardData.CardSubType.STRIKE))
		var completed: Array = []
		var hp_before = target.hp
		strike(game, target, completed)
		await t.process_frame
		var confirm = controls.token(bridge, 0, "发动玩烂梗")
		t.check(not confirm.is_empty() and bridge.submit(0, confirm), "I05f recursive progression: confirm base %d" % activation)
		var expected = 1
		if decline_first:
			if activation in [6, 9]: expected = 2
			if activation == 3:
				await t.process_frame
				var cancel = controls.token(bridge, 0, "取消")
				t.check(target.hp == hp_before and not cancel.is_empty() and bridge.submit(0, cancel),
					"I05f recursive progression: decline the first bonus")
		else:
			for threshold in [3, 9, 27]:
				if activation % threshold == 0: expected += 1
		for tier in range(1, expected):
			await t.process_frame
			var bonus = controls.token(bridge, 0, "追加一轮")
			t.check(target.hp == hp_before and not bonus.is_empty() and bridge.submit(0, bonus), "I05f recursive progression: confirm tier %d before damage" % tier)
		await t.process_frame
		t.check(completed == [true] and target.hp == hp_before - expected - 1 and owner.heinrich_meme_uses == activation,
			"I05f recursive progression: exact tier damage and independent base count at %d" % activation)
	var expected_totals = [2] if decline_first else [9, 3, 1]
	t.check(owner.heinrich_meme_bonus_uses == expected_totals, "I05f recursive progression: all bonus tiers have independent totals")
	owner.restore_game_start_state()
	t.check(owner.heinrich_meme_uses == 0 and owner.heinrich_meme_bonus_uses.is_empty(), "I05f recursive progression: Sage clears all activation tiers")
	bridge.game = null
	bridge.queue_free()
	await fixture.dispose(t, game)

func play_remaining(game, target, sub: int, completed: Array, mode: String) -> void:
	if mode in ["delayed", "dead_target"]:
		await game.execute_card_on_target(target, sub)
	elif mode == "rescue":
		await game._use_rescue_card(game.players[0], target, sub)
	elif mode == "sacrifice":
		await game._deal_damage_result(game.players[1], target, 1, EffectChain.DamageType.PHYSICAL)
	else:
		await game.play_card(sub)
	completed.append(true)

func check_remaining_entries(t, fixture, controls) -> void:
	var cases = {
		"wine": CardData.CardSubType.WINE,
		"peach": CardData.CardSubType.PEACH,
		"mount": CardData.CardSubType.MOUNT_PLUS,
		"delayed": CardData.CardSubType.INDULGENCE,
		"lightning": CardData.CardSubType.LIGHTNING,
		"dead_target": CardData.CardSubType.INDULGENCE,
		"rescue": CardData.CardSubType.PEACH,
		"sacrifice": CardData.CardSubType.SACRIFICE,
	}
	for mode in cases:
		var game = fixture.fixture(t)
		var owner: Player = game.players[0]
		var target: Player = game.players[4]
		owner.general_name = "海因里希·迷因"
		owner.heinrich_meme_enabled = true
		owner.max_hp = 5
		owner.hp = 4
		if mode == "dead_target": target.hp = 1
		if mode == "rescue": target.hp = 0
		if mode == "sacrifice":
			game._sacrifice_actor_override = func(responder, protected, _amount):
				return responder == owner and protected == target and not owner.hand.is_empty()
		var sub: int = cases[mode]
		var card = CardBase.create(sub)
		owner.hand.append(card)
		owner.heinrich_meme_counter.record(game.turn_manager.turn_id, sub)
		owner.heinrich_meme_counter.record(game.turn_manager.turn_id, sub)
		var bridge = LanGameBridge.new()
		t.root.add_child(bridge)
		bridge.game = game
		var completed: Array = []
		play_remaining(game, target, sub, completed, mode)
		await t.process_frame
		var confirm = controls.token(bridge, 0, "发动玩烂梗")
		t.check(not confirm.is_empty() and completed.is_empty() and owner.hand.is_empty() \
			and owner.wine_stacks == 0 and owner.mount_count() == 0 and owner.hp == 4 \
			and target.judgment_cards.is_empty() and owner.judgment_cards.is_empty() \
			and (mode != "rescue" or target.hp == 0), "I05f-3c paid before original effect: " + mode)
		if not confirm.is_empty(): bridge.submit(0, confirm)
		for _frame in 4: await t.process_frame
		var effective = false
		match mode:
			"wine": effective = owner.wine_stacks == 1
			"peach": effective = owner.hp == 5
			"mount": effective = owner.mount_count() == 1
			"delayed": effective = target.judgment_cards == [card] and target.hp == 4
			"lightning": effective = owner.judgment_cards == [card]
			"dead_target": effective = target.is_dead() and target.judgment_cards.is_empty() and game.deck._discard.count(card) == 1
			"rescue": effective = target.hp == 1
			"sacrifice": effective = target.hp == 4 and owner.hp == 3
		t.check(effective and completed == [true] and game._pending_card_actions.is_empty(), "I05f-3c original effect or dead target cleanup: " + mode)
		bridge.game = null
		bridge.queue_free()
		await fixture.dispose(t, game)

func check_ai_and_stale_window(t, fixture, controls) -> void:
	for mode in ["ffa", "identity", "stale"]:
		var game = fixture.fixture(t, 1)
		var owner: Player = game.players[1]
		var target: Player = game.players[2]
		owner.general_name = "海因里希·迷因"
		owner.heinrich_meme_enabled = true
		owner.heinrich_meme_counter.record(game.turn_manager.turn_id, CardData.CardSubType.FIRE_STRIKE)
		owner.heinrich_meme_counter.record(game.turn_manager.turn_id, CardData.CardSubType.THUNDER_STRIKE)
		var card = CardBase.create(CardData.CardSubType.STRIKE)
		owner.hand.append(card)
		if mode == "identity":
			game.game_mode = GameModes.CLASSIC
			owner.identity = "反贼"
			target.identity = "主公"
			target.identity_revealed = true
		game.lan_enabled = mode == "stale"
		var completed: Array = []
		if mode == "stale":
			var bridge = LanGameBridge.new()
			t.root.add_child(bridge)
			bridge.game = game
			strike(game, target, completed)
			await t.process_frame
			var confirm = controls.token(bridge, 1, "发动玩烂梗")
			t.check(not confirm.is_empty() and not bridge.submit(0, confirm), "I05f-5 wrong LAN seat cannot confirm")
			game.turn_manager.current_phase = TurnManager.Phase.START
			t.check(not bridge.submit(1, confirm), "I05f-5 old LAN token cannot confirm after the context changes")
			for _frame in 4: await t.process_frame
			t.check(completed == [true] and owner.heinrich_meme_uses == 0 and target.hp == 5 \
				and game.deck._discard.count(card) == 1 and game._pending_card_actions.is_empty(),
				"I05f-5 invalidated window keeps payment and stops stale original effect")
			bridge.game = null
			bridge.queue_free()
		else:
			await strike(game, target, completed)
			t.check(completed == [true] and owner.heinrich_meme_uses == int(mode == "ffa") \
				and target.hp == (3 if mode == "ffa" else 4), "I05f-5 live AI decision uses public information: " + mode)
		await fixture.dispose(t, game)

func check_self_rescue(t, fixture, controls) -> void:
	for accept in [true, false]:
		var game = fixture.fixture(t)
		var owner: Player = game.players[0]
		var witness: Player = game.players[1]
		var peach = CardBase.create(CardData.CardSubType.PEACH)
		owner.general_name = "海因里希·迷因"
		owner.heinrich_meme_enabled = true
		owner.hp = 0
		owner.hand.append(peach)
		for _prior in 2:
			owner.heinrich_meme_counter.record(game.turn_manager.turn_id, peach.sub_type)
		game._rescue_choice_override = func(rescuer, dying, _options):
			return peach.sub_type if rescuer == owner and dying == owner else -1
		var bridge = LanGameBridge.new()
		t.root.add_child(bridge)
		bridge.game = game
		game._resolve_dying(owner, null, "heinrich_test")
		await t.process_frame
		var confirm = controls.token(bridge, 0, "发动玩烂梗")
		t.check(owner.is_dying() and owner.hp == 0 and witness.hp == 5 \
			and game.deck._discard.count(peach) == 1 and not confirm.is_empty(),
			"I05f-Q9 paid self-rescue Peach waits for skill while still dying")
		var selected = confirm if accept else controls.token(bridge, 0, "取消")
		if not selected.is_empty(): bridge.submit(0, selected)
		for _frame in 3: await t.process_frame
		t.check(owner.hp == 1 and owner.is_alive() and witness.hp == (4 if accept else 5) \
			and owner.heinrich_meme_uses == int(accept) and game._pending_card_actions.is_empty(),
			"I05f-Q9 same Peach resolves once after confirming or declining")
		if accept:
			var damages = game.action_history.entries.filter(func(event): return event.kind == "damage")
			t.check(damages.size() == 4 and damages.all(func(event): return event.text.begins_with(owner.player_name + " 对")),
				"I05f-Q9 the dying skill owner is still the source")
		bridge.game = null
		bridge.queue_free()
		await fixture.dispose(t, game)

func check_committed_aoe_after_source_death(t, fixture, controls) -> void:
	var game = fixture.fixture(t)
	var owner: Player = game.players[0]
	var leo: Player = game.players[1]
	owner.general_name = "海因里希·迷因"
	owner.heinrich_meme_enabled = true
	owner.hp = 2
	leo.general_name = "里奥·普利威尔"
	leo.hp = 1
	leo.equip_card_to_slot("armor", CardBase.create(CardData.CardSubType.RENWANG_DUN))
	for player in game.players.slice(2):
		player.max_hp = 8
		player.hp = 8
	var sub = CardData.CardSubType.BARBARIAN_INVASION
	for _prior in 2:
		owner.hand.append(CardBase.create(sub))
		await game.play_card(sub)
	var card = CardBase.create(sub)
	owner.hand.append(card)
	var actions: Array[CardActionEvent] = []
	game.card_action_committed.connect(func(event): actions.append(event))
	var history_start = game.action_history.entries.size()
	var bridge = LanGameBridge.new()
	t.root.add_child(bridge)
	bridge.game = game
	game.play_card(sub)
	await t.process_frame
	var confirm = controls.token(bridge, 0, "发动玩烂梗")
	t.check(not confirm.is_empty() and leo.hp == 1 and game.turn_manager.aoe_count_this_turn == 2 \
		and game.deck._discard.count(card) == 1, "I05f-Q10 third South is paid before its later effects")
	if not confirm.is_empty(): bridge.submit(0, confirm)
	for _frame in 3: await t.process_frame
	t.check(owner.is_dead() and leo.is_alive() and not game._game_over and not game.yudaxi.is_active(),
		"I05f-Q10 Leo's actual Yudaxi kills only the source and resumes the pending effect")
	t.check(actions.size() == 1 and actions[0].card == card and actions[0].settlement_completed \
		and game.players.slice(2).all(func(player): return player.hp == 2),
		"I05f-Q10 already paid South completes once and damages all its remaining targets")
	var damages = game.action_history.entries.slice(history_start).filter(func(event): return event.kind == "damage")
	t.check(damages.size() == 7 and damages.slice(4).all(func(event): return event.text.begins_with("无来源 对")),
		"I05f-Q10 final three South damage events are sourceless")
	bridge.game = null
	bridge.queue_free()
	await fixture.dispose(t, game)
