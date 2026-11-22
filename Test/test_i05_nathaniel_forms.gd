extends SceneTree

var checks := 0
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok: bool, label: String):
	checks += 1
	if not ok: failures += 1
	print(("PASS: " if ok else "FAIL: ") + label)

func run():
	var fixture = load("res://Test/i05_sally_jiegui_cases.gd").new()
	var game = fixture.fixture(self)
	var owner: Player = game.players[0]
	owner.general_name = "纳撒尼尔·艾尔可霍"
	owner.max_hp = 8
	owner.hp = 8
	owner.capture_game_start_state()
	check(not owner.has_nathaniel_skills() and not GeneralData.GENERALS.has(owner.general_name),
		"I05i2 private capability is off in the actual roster")
	owner.nathaniel_enabled = true
	owner.hp = 3
	await game._resolve_nathaniel_form(owner)
	check(not owner.nathaniel_slim and owner.hand_size() == 0, "I05i2 3 HP remains in initial form")
	owner.hp = -1
	var rescue_snapshots: Array = []
	game._rescue_choice_override = func(rescuer, dying, options):
		if rescuer == owner and dying == owner:
			rescue_snapshots.append([owner.hp, owner.max_hp, owner.hand_size(), owner.nathaniel_slim])
			if options.has(CardData.CardSubType.PEACH): return CardData.CardSubType.PEACH
		return -1
	await game._resolve_dying(owner, null, "nathaniel_test")
	check(rescue_snapshots == [[-1, 2, 2, true], [0, 2, 1, true]] and owner.hp == 1 and owner.is_alive(),
		"I05i-Q2 real pre-rescue awakening produces both Peaches before the rescue choices")
	check(owner.hand_size() == 0 and game._dying_contexts.is_empty(), "I05i2 committed rescue drains the original context")
	owner.max_hp = 5
	await game._resolve_nathaniel_form(owner)
	check(owner.nathaniel_slim and owner.max_hp == 2 and owner.hp == 1 and owner.hand_size() == 2,
		"I05i-Q6 max HP 5 immediately switches back and reawakens without raising actual HP")
	await game._resolve_nathaniel_form(owner)
	check(owner.hand_size() == 2, "I05i2 repeated evaluation cannot award the same draw twice")
	owner.philipp_sealed = true
	owner.max_hp = 5
	await game._resolve_nathaniel_form(owner)
	check(owner.max_hp == 5 and owner.hand_size() == 2, "I05i2 sealed player cannot change form")
	owner.restore_game_start_state()
	check(not owner.nathaniel_slim and owner.nathaniel_enabled and owner.philipp_sealed
		and owner.max_hp == 8 and owner.hp == 8, "I05i2 Sage resets private form and retains external capability and seal")
	await fixture.dispose(self, game)
	await check_start_rules(fixture)
	await check_positive_threshold(fixture)
	await check_meat_forest(fixture)
	await check_paid_wine(fixture)
	print("RESULT: %d asserts, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func start(game, owner, result: Array):
	await game._do_start(owner.seat_index)
	result.append(true)

func check_start_rules(fixture):
	for mode in ["unique", "tied", "higher", "hidden_dragon", "revealed_dragon"]:
		var game = fixture.fixture(self)
		var owner: Player = game.players[0]
		owner.general_name = "纳撒尼尔·艾尔可霍"
		owner.nathaniel_enabled = true
		owner.max_hp = 8
		owner.hp = 4 if mode == "higher" else 3
		if mode in ["tied", "higher"]: game.players[1].hp = 3
		if mode in ["hidden_dragon", "revealed_dragon"]:
			var dragon = load("res://Test/i03_summon_cases.gd").new().seed_dragon(game, game.players[2])
			dragon.hp = 1
			if mode == "revealed_dragon":
				var seen: Array[Player] = [owner]
				game.fire_dragon_state.record_use(game.unit_registry.id_for(dragon), 1, seen)
		var mountain = Player.new()
		mountain.max_hp = 5
		game.add_child(mountain)
		mountain.hp = 1
		game.unit_registry.register(UnitRegistry.Kind.MOUNTAIN, mountain, game.players[3])
		var pays = mode in ["unique", "hidden_dragon"]
		var before = owner.hp
		game.turn_manager.current_phase = TurnManager.Phase.START
		await game._do_start(owner.seat_index)
		check(owner.hp == before - int(pays), "I05i-Q1 START correctly compares living visible characters: " + mode)
		if pays:
			check(owner.nathaniel_slim and owner.max_hp == 2 and not owner.nathaniel_extra_draw
				and owner.hand_size() == 4 and game._choice_prompt_stack.is_empty(),
				"I05i-Q8 awakening START gives two cards and its ordinary DRAW gives two; no Yingzi")
		await fixture.dispose(self, game)

	var game = fixture.fixture(self)
	var owner: Player = game.players[0]
	var max: Player = game.players[1]
	owner.general_name = "纳撒尼尔·艾尔可霍"
	owner.nathaniel_enabled = true
	owner.nathaniel_slim = true
	owner.hp = 2
	owner.max_hp = 2
	max.general_name = "麦克斯·欧尼斯特"
	var bridge = LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
	var result: Array = []
	game.turn_manager.current_phase = TurnManager.Phase.START
	start(game, owner, result)
	await process_frame
	var plus = controls.token(bridge, 0, "增加一点体力上限")
	check(not plus.is_empty() and not bridge.submit(1, plus), "I05i3 Yingzi slot belongs to Nathaniel")
	game._countdown_on_timeout.call()
	for _frame in 3: await process_frame
	check(result == [true] and owner.nathaniel_extra_draw and owner.hand_size() == 3,
		"I05i-Q6 real START timeout defaults to three cards for the draw phase")

	game.turn_manager.current_player_idx = 1
	game.turn_manager.play_actor_idx = 1
	game.turn_manager.current_phase = TurnManager.Phase.START
	game._meiyong_execution_generation = 1
	game._meiyong_execution_owner = 1
	var gifted = await game._run_meiyong_granted_nonplay(max, owner, 1, TurnManager.Phase.DRAW)
	check(gifted == 1 and owner.hand_size() == 6, "I05i-Q7 Max's granted DRAW also gives three cards")
	game._meiyong_execution_owner = -1

	game.turn_manager.current_player_idx = 0
	game.turn_manager.play_actor_idx = 0
	game.turn_manager.turn_id += 1
	game.turn_manager.current_phase = TurnManager.Phase.START
	result.clear()
	start(game, owner, result)
	await process_frame
	plus = controls.token(bridge, 0, "增加一点体力上限")
	check(not plus.is_empty() and bridge.submit(0, plus), "I05i3 Nathaniel chooses max HP next START")
	for _frame in 3: await process_frame
	check(result == [true] and owner.max_hp == 3 and owner.hp == 2
		and not owner.nathaniel_extra_draw and owner.hand_size() == 8,
		"I05i-Q7 choosing max HP at next START clears the prior extra draw")
	bridge.game = null
	bridge.queue_free()
	await fixture.dispose(self, game)

func check_positive_threshold(fixture):
	for cause in ["damage", "yudaxi"]:
		var game = fixture.fixture(self)
		var owner: Player = game.players[1]
		owner.general_name = "纳撒尼尔·艾尔可霍"
		owner.nathaniel_enabled = true
		owner.max_hp = 8
		owner.hp = 3 if cause == "damage" else 4
		if cause == "damage":
			await game._deal_damage(game.players[0], owner, 1, EffectChain.DamageType.PHYSICAL)
		else:
			owner.hp -= 2
			await game._settle_yudaxi_target(owner)
		check(owner.is_alive() and owner.hp == 2 and owner.max_hp == 2
			and owner.nathaniel_slim and owner.hand_size() == 2 and game._dying_contexts.is_empty(),
			"I05i awakening is immediate without entering dying: " + cause)
		await fixture.dispose(self, game)

func check_meat_forest(fixture):
	for mode in ["chain", "sacrifice", "death", "sealed"]:
		var game = fixture.fixture(self)
		var source: Player = game.players[0]
		var owner: Player = game.players[1]
		var linked: Player = game.players[2]
		var protector: Player = game.players[3]
		owner.general_name = "纳撒尼尔·艾尔可霍"
		owner.nathaniel_enabled = true
		owner.equip_card_to_slot("armor", CardBase.create(CardData.CardSubType.SILVER_LION))
		source.equip_card_to_slot("weapon", CardBase.create(CardData.CardSubType.POFENG_SPEAR))
		var offered: Array = []
		if mode == "sacrifice":
			protector.hand.append(CardBase.create(CardData.CardSubType.SACRIFICE))
			game._sacrifice_actor_override = func(actor, victim, amount):
				if actor == protector and victim == owner:
					offered.append(amount)
					return true
				return false
		elif mode == "chain":
			owner.chained = true
			linked.chained = true
		elif mode == "death":
			game.game_mode = GameModes.CLASSIC
			source.identity = "主公"
			owner.identity = "反贼"
			linked.identity = "反贼"
			protector.identity = "忠臣"
			game.players[4].identity = "内奸"
			owner.nathaniel_slim = true
			owner.hp = 1
			game._rescue_choice_override = func(_rescuer, _target, _options): return -1
		else:
			owner.philipp_sealed = true
		var chain = game._new_damage_chain(source, owner, CardBase.create(CardData.CardSubType.FIRE_STRIKE),
			2, EffectChain.DamageType.FIRE)
		chain.skip_response = true
		chain.skip_targeting = true
		await chain.start()
		await game._finish_damage_chain(chain)
		var record: DamageRecord = chain.damage.final_damage()
		match mode:
			"chain":
				check(owner.hp == 4 and record.committed and not record.dealt_damage()
					and record.converted_to_hp_loss and record.applied_amount == 1,
					"I05i-Q3 Silver Lion caps the amount before it becomes HP loss")
				check(linked.hp == 4 and not owner.chained and not linked.chained and source.hand_limit_bonus == 1,
					"I05i-Q3 one point propagates as actual damage and only that point triggers the source weapon")
			"sacrifice":
				check(offered == [2] and owner.hp == 5 and protector.hp == 3 and record.target == protector
					and record.dealt_damage(), "I05i-Q3 Sacrifice receives the unmodified two points")
			"death":
				check(owner.is_dead() and source.hand_size() == 0 and source.hand_limit_bonus == 0
					and record.converted_to_hp_loss, "I05i-Q3 converted lethal health loss grants no kill or weapon reward")
			"sealed":
				check(owner.hp == 3 and record.dealt_damage() and source.hand_limit_bonus == 2,
					"I05i4 Lantern blocks Meat Forest and armor effects")
		await fixture.dispose(self, game)

func check_paid_wine(fixture):
	for axe in [false, true]:
		var game = fixture.fixture(self)
		var owner: Player = game.players[0]
		var target: Player = game.players[1]
		owner.general_name = "纳撒尼尔·艾尔可霍"
		owner.nathaniel_enabled = true
		target.max_hp = 8
		target.hp = 8
		if axe: owner.equip_card_to_slot("weapon", CardBase.create(CardData.CardSubType.RAGING_AXE))
		owner.hand.assign([CardBase.create(CardData.CardSubType.WINE), CardBase.create(CardData.CardSubType.WINE),
			CardBase.create(CardData.CardSubType.STRIKE)])
		await game.play_card(CardData.CardSubType.WINE)
		await game.play_card(CardData.CardSubType.WINE)
		var bonus = 4 if axe else 2
		check(owner.wine_stacks == bonus and owner.raging_wine_stacks == (bonus if axe else 0),
			"I05i-Q5 paid Wine adds two per card and only Raging Axe stacks")
		await game.execute_card_on_target(target, CardData.CardSubType.STRIKE)
		check(target.hp == 7 - bonus and owner.wine_stacks == 0 and owner.raging_wine_stacks == 0,
			"I05i-Q5 the real Strike consumes all paid Wine bonuses")
		await fixture.dispose(self, game)
	var game = fixture.fixture(self)
	var owner: Player = game.players[0]
	owner.general_name = "纳撒尼尔·艾尔可霍"
	owner.nathaniel_enabled = true
	owner.nathaniel_slim = true
	owner.max_hp = 2
	owner.hp = -1
	var wine = CardBase.create(CardData.CardSubType.WINE)
	owner.hand.append(wine)
	game._rescue_choice_override = func(rescuer, _target, options):
		return CardData.CardSubType.WINE if rescuer == owner and options.has(CardData.CardSubType.WINE) else -1
	await game._resolve_dying(owner, null, "wine_test")
	check(owner.is_alive() and owner.hp == 1 and owner.hand.is_empty()
		and game.deck._discard.count(wine) == 1 and owner.wine_stacks == 0,
		"I05i-Q5 one paid Wine heals two in a real dying response without creating a Strike bonus")
	await fixture.dispose(self, game)
