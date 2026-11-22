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
	check(not owner.has_nathaniel_skills(),
		"I05i2 changing the displayed name alone does not grant the capability")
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
	await check_ai_yingzi(fixture)
	await check_positive_threshold(fixture)
	await check_meat_forest(fixture)
	await check_paid_wine(fixture)
	await check_automatic_wine(fixture)
	await load("res://Test/i05_nathaniel_public_opening_cases.gd").new().run(self)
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
	check(not controls.token(bridge, 0, "多摸一张牌").is_empty() and controls.token(bridge, 0, "取消").is_empty(),
		"I05i-Q11 Yingzi offers both choices without cancellation")
	var observer = bridge.snapshot(1)
	check(observer.controls.is_empty() and observer.players[0].nathaniel == {"slim": true, "extra_draw": false},
		"I05i spectators see the public form without receiving Yingzi controls")
	game._countdown_on_timeout.call()
	for _frame in 3: await process_frame
	check(result == [true] and owner.nathaniel_extra_draw and owner.hand_size() == 3,
		"I05i-Q6 real START timeout defaults to three cards for the draw phase")
	check(bridge.snapshot(1).players[0].nathaniel.extra_draw and not bridge.submit(0, plus),
		"I05i observers receive the draw choice and expired controls cannot be reused")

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

func check_ai_yingzi(fixture):
	var game = fixture.fixture(self, 1)
	var owner: Player = game.players[1]
	owner.general_name = "纳撒尼尔·艾尔可霍"
	owner.nathaniel_enabled = true
	owner.nathaniel_slim = true
	owner.hp = 2
	owner.max_hp = 2
	game.lan_enabled = false
	game.turn_manager.current_phase = TurnManager.Phase.START
	await game._do_start(1)
	check(owner.nathaniel_extra_draw and owner.hand_size() == 3 and owner.max_hp == 2,
		"I05i AI selects the default Yingzi draw through a normal START")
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
			var leo: Player = game.players[0]
			leo.hp = 0
			var targets: Array[Player] = [owner]
			await game.yudaxi.resolve(leo, func(_p): return targets, game._settle_yudaxi_target,
				game._draw_yudaxi_reward, func(): return false, func(): pass, game._settle_yudaxi_target)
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
			# The lethal loss is this turn’s second loss, so Wine Pool was already spent.
			owner.lose_hp(1)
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
				var meat_log = "%s 的【肉林】将伤害改为流失 1 点体力" % owner.player_name
				check(game.action_history.entries.any(func(entry): return entry.kind == "result" and entry.text == meat_log),
					"I05i Meat Forest publishes the converted HP loss")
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
		check(owner.wine_stacks == bonus and owner.raging_wine_stacks == (bonus if axe else 0)
			and owner.hand_size() == (1 if axe else 2),
			"I05i paid attack Wine is limited to one unless Raging Axe allows a second card")
		await game.execute_card_on_target(target, CardData.CardSubType.STRIKE)
		check(target.hp == 7 - bonus and owner.wine_stacks == 0 and owner.raging_wine_stacks == 0,
			"I05i-Q5 the real Strike consumes all paid Wine bonuses")
		if not axe:
			await game.play_card(CardData.CardSubType.WINE)
			check(owner.hand_size() == 1 and owner.wine_stacks == 0,
				"I05i consuming the Strike bonus does not restore the turn's attack Wine allowance")
		await fixture.dispose(self, game)
	var game = fixture.fixture(self)
	var owner: Player = game.players[0]
	owner.general_name = "纳撒尼尔·艾尔可霍"
	owner.nathaniel_enabled = true
	owner.nathaniel_slim = true
	owner.max_hp = 2
	var wine = CardBase.create(CardData.CardSubType.WINE)
	var second_wine = CardBase.create(CardData.CardSubType.WINE)
	owner.hand.assign([CardBase.create(CardData.CardSubType.WINE), wine, second_wine])
	await game.play_card(CardData.CardSubType.WINE)
	owner.hp = -3
	game._rescue_choice_override = func(rescuer, _target, options):
		return CardData.CardSubType.WINE if rescuer == owner and options.has(CardData.CardSubType.WINE) else -1
	await game._resolve_dying(owner, null, "wine_test")
	check(owner.is_alive() and owner.hp == 1 and owner.hand.is_empty()
		and game.deck._discard.count(wine) == 1 and game.deck._discard.count(second_wine) == 1
		and owner.wine_stacks == 2 and game.turn_manager.wine_count_this_turn == 1,
		"I05i two rescue Wines each heal two after spending the attack Wine allowance")
	await fixture.dispose(self, game)

func check_automatic_wine(fixture):
	for mode in ["borrowed", "dying", "axe", "normal", "fire_shield"]:
		var game = fixture.fixture(self)
		var actor: Player = game.players[0]
		var owner: Player = game.players[1] if mode in ["borrowed", "fire_shield"] else actor
		var target: Player = game.players[2]
		owner.general_name = "纳撒尼尔·艾尔可霍"
		owner.nathaniel_enabled = true
		owner.max_hp = 8
		owner.hp = 3 if mode == "dying" else 7
		if mode in ["axe", "normal"]:
			if mode == "axe":
				owner.equip_card_to_slot("weapon", CardBase.create(CardData.CardSubType.RAGING_AXE))
			owner.hand.append(CardBase.create(CardData.CardSubType.WINE))
			await game.play_card(CardData.CardSubType.WINE)
		var wine_uses: Array[CardActionEvent] = []
		game.card_action_completed.connect(func(event):
			if event.actor_body == owner and event.sub_type == CardData.CardSubType.WINE and event.is_virtual:
				wine_uses.append(event))
		if mode == "dying":
			owner.lose_hp(4)
			var prompted: Array = []
			game._rescue_choice_override = func(_rescuer, _target, _options):
				prompted.append(true)
				return -1
			await game._resolve_dying(owner, null, "automatic_wine_test")
			check(owner.hp == 1 and owner.nathaniel_slim and owner.hand_size() == 2
				and owner.wine_attack_bonus() == 0 and prompted.is_empty() and wine_uses.size() == 1,
				"I05i-Q9 automatic Wine heals two before anyone pays a rescue card")
			owner.lose_hp(1)
			check(owner.is_dying() and not owner.nathaniel_wine_rescue_pending,
				"I05i-Q9 a second loss in the same turn cannot rescue again")
		else:
			if mode == "fire_shield":
				owner.equip_card_to_slot("armor", CardBase.create(CardData.CardSubType.LIEHUO_SHIELD))
				game._liehuo_override = func(): return true
				var result = await game._try_liehuo_nullify_result(owner, CardData.CardSubType.DISMANTLE)
				check(result == GameManager.LiehuoOutcome.PREVENTED and owner.hp == 6,
					"I05i-Q4 actual off-turn Fire Shield pays one and triggers Wine Pool")
			else:
				owner.lose_hp(1)
			var bonus = 4 if mode == "axe" else 2
			check(owner.wine_attack_bonus() == bonus and wine_uses.size() == 1, "I05i-Q10 first surviving loss yields one virtual Wine worth two: " + mode)
			if mode == "borrowed":
				owner.hand.append(CardBase.create(CardData.CardSubType.STRIKE))
				var paid = await game._resolve_borrowed_strike(owner, [target], CardData.CardSubType.STRIKE, func(): return true)
				check(paid != GameManager.CHOICE_INVALID and target.hp == 2 and owner.wine_attack_bonus() == 0,
					"I05i-Q9 borrowed out-of-turn Strike consumes the two-point bonus")
				owner.lose_hp(1)
				check(owner.wine_attack_bonus() == 0, "I05i-Q9 a second loss cannot restore spent Wine")
			else:
				game._reset_turn_flags()
				var retained = 2 if mode == "axe" else 0
				check(owner.wine_attack_bonus() == retained, "I05i-Q9 automatic Wine expires independently of physical Axe layers")
		await fixture.dispose(self, game)
