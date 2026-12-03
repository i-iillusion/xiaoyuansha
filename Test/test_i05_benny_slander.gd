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
	var game = fixture.fixture(self, 1)
	game.lan_enabled = false
	game._ai_response_override = func(_view, _kind, _options): return -1
	var benny: Player = game.players[2]
	var target: Player = game.players[1]
	var protector: Player = game.players[0]
	var linked: Player = game.players[3]
	var nathaniel: Player = game.players[4]
	benny.general_name = "本尼·康绸尔"
	benny.capture_game_start_state()
	target.hp = 9
	await game._deal_damage_result(benny, target, 1, PHYSICAL)
	check(benny.benny_damage_count(target) == 0, "I05m changing a name after opening does not enable skills")
	benny.benny_slander_enabled = true
	target.hp = 9
	benny.wine_stacks = 1
	benny.hand.assign([null])
	await game._resolve_borrowed_strike(benny, [target], CardData.CardSubType.STRIKE, func(): return true)
	check(target.hp == 7 and benny.benny_damage_count(target) == 1 and not benny.consume_benny_slander(target),
		"BN-Q1 one paid Wine Strike causes two damage but records only one event")
	await game._deal_damage_result(benny, target, 1, PHYSICAL)
	check(benny.benny_damage_count(target) == 2, "BN-Q1 second committed damage reaches the threshold")
	for repeat in 2:
		await game._deal_damage_result(benny, target, 1, PHYSICAL)
		check(benny.benny_damage_count(target) == 2, "BN-Q4 further damage preserves unspent eligibility")
	check(benny.consume_benny_slander(target) and not benny.consume_benny_slander(target),
		"BN-Q4 a confirmed use consumes the threshold exactly once")
	await game._deal_damage_result(benny, target, 1, PHYSICAL)
	check(benny.benny_damage_count(target) == 1, "BN-Q4 next damage starts a fresh pair")
	protector.hand.assign([null])
	game._sacrifice_actor_override = func(p, _t, _n): return p == protector
	await game._deal_damage_result(benny, target, 1, PHYSICAL)
	check(benny.benny_damage_count(target) == 1 and benny.benny_damage_count(protector) == 1,
		"I05m transferred damage counts only for the body that actually received it")
	game._sacrifice_actor_override = func(_p, _t, _n): return false
	target.chained = true
	linked.chained = true
	await game._deal_damage_result(benny, target, 1, EffectChain.DamageType.FIRE)
	check(benny.benny_damage_count(target) == 2 and benny.benny_damage_count(linked) == 1,
		"I05m elemental propagation records separate real damage to the two bodies")
	await game._deal_damage_result(null, linked, 1, PHYSICAL)
	check(benny.benny_damage_count(linked) == 1, "I05m source-less damage cannot advance Benny's count")
	nathaniel.general_name = "纳撒尼尔·艾尔可霍"
	nathaniel.nathaniel_enabled = true
	await game._deal_damage_result(benny, nathaniel, 1, PHYSICAL)
	check(nathaniel.hp == 4 and benny.benny_damage_count(nathaniel) == 0,
		"I05m Meat Forest HP loss does not count as damage")
	benny.restore_game_start_state()
	check(benny.benny_damage_count(target) == 0 and benny.benny_damage_count(linked) == 0 and benny.has_benny_slander(),
		"I05m Sage resets Benny's ledger without changing his configured capability")
	await fixture.dispose(self, game)
	await check_skill_loss(fixture)
	await check_max_hp_choice(fixture)
	await check_steve_slander_choices(fixture)
	await check_steve_borrowed_slander(fixture)
	await check_steve_follower_study_loss(fixture)
	await check_follower_placement(fixture)
	await check_follower_dodge_order(fixture)
	await check_follower_strike_order(fixture)
	await check_follower_snatch_order(fixture, false)
	await check_follower_snatch_order(fixture, true)
	await check_follower_duel_order(fixture)
	for mode in ["manual", "partial_timeout", "both_timeout"]:
		await check_follower_spy_order(mode)
	for mode in ["partial_timeout", "region_timeout", "two_pairs_timeout"]:
		await check_follower_swap_order(fixture, mode)
	await check_speech(fixture)
	await check_david_skill_loss(fixture)
	await check_christine_skill_loss(fixture)
	await check_zero_max_hp(fixture)
	await check_facedown_expiration(fixture)
	await check_optional_reaction_losses(fixture)
	await check_spent_kneel_loss(fixture)
	await check_smoking_slander(fixture)
	await check_campus_loss(fixture)
	await check_mountain_skill_losses()
	await check_bill_skill_losses(fixture)
	await check_sunny_spy_skill_losses(fixture)
	await check_max_skill_losses(fixture)
	await check_jack_skill_losses(fixture)
	await check_heinrich_skill_loss(fixture)
	await check_suppressed_dragon_turn()
	await check_simba_skill_losses(fixture)
	await check_tony_match_dependency(fixture)
	await check_philipp_han_skill_loss(fixture)
	await check_native_sao_skill_loss(fixture)
	await check_steve_sao_skill_loss(fixture)
	await check_phase_dive_skill_loss(fixture)
	await check_sally_smoke_skill_loss(fixture)
	await check_sally_surgery_skill_loss(fixture)
	await check_sealed_slander_default(fixture)
	await check_benny_ai_slander(fixture)
	await check_benny_ai_active_skills(fixture)
	await check_solo_benny_dodge_order(fixture)
	await check_solo_benny_play_order(fixture)
	await check_benny_opening()
	print("RESULT: %d asserts, %d failures" % [checks, failures])
	quit(int(failures > 0))

func check_skill_loss(fixture):
	var game = fixture.fixture(self, 2)
	var stephen: Player = game.players[1]
	var anchor: Player = game.players[2]
	stephen.general_name = "史蒂芬·彼特先斯"
	stephen.capture_game_start_state()
	stephen.awoken = true
	stephen.awake_choice = 1
	stephen.awaken_effects_applied = true
	var immunity = GameManager.STEPHEN_AWAKENED_IMMUNITIES[1]
	check(game._benny_supported_skill_losses(stephen) == ["装逼", "拍胸脯", immunity] and not game._apply_benny_skill_loss(stephen, "觉醒"),
		"BN-Q5 targets may select learned immunity or Showing Off but never Awakening itself")
	check(game._awake_blocks(stephen, 1) and game._apply_benny_skill_loss(stephen, immunity)
		and not game._awake_blocks(stephen, 1) and game._skill_active_for_turn(stephen, "装逼")
		and stephen.awoken and stephen.awake_choice == 1,
		"BN-Q5 loss disables only the learned immunity")
	game._expire_benny_skill_losses(anchor)
	check(not game._awake_blocks(stephen, 1), "BN-Q6 the original turn start cannot release a new loss")
	game.turn_manager.turn_id += 1
	game._expire_benny_skill_losses(game.players[3])
	check(not game._awake_blocks(stephen, 1), "BN-Q6 another actor's turn does not release the loss")
	game.turn_manager.turn_id += 1
	game._expire_benny_skill_losses(anchor)
	check(game._awake_blocks(stephen, 1), "BN-Q6 the original actor's next normal start restores the same immunity")
	check(game._apply_benny_skill_loss(stephen, "装逼"), "BN-Q6 records a loss before the reference actor's death")
	anchor.mark_dead()
	game.turn_manager.ordinary_origin = anchor.seat_index
	game.turn_manager.turn_id += 1
	game._expire_benny_skill_losses(game.players[3])
	check(not game._skill_active_for_turn(stephen, "装逼"), "BN-Q6 leaving the deceased actor's turn does not restore the skill")
	game.turn_manager.ordinary_origin = stephen.seat_index
	game.turn_manager.turn_id += 1
	game._expire_benny_skill_losses(game.players[3])
	check(game._skill_active_for_turn(stephen, "装逼"), "BN-Q6 the next traversal of the dead spatial slot restores the skill")
	anchor.reset_death_state()

	anchor.general_name = "桑尼·泰姆"
	check(game._apply_benny_skill_loss(stephen, "装逼") and not game._skill_active_for_turn(stephen, "装逼")
		and game._awake_blocks(stephen, 1), "BN-Q5 temporarily losing Showing Off leaves the learned immunity intact")
	var ledger = game.turn_manager.rounds
	check(ledger.relocate_before(anchor.seat_index, game.players[0].seat_index),
		"BN-Q6 Sunny changes spatial position after the loss was applied")
	game.turn_manager.turn_id += 1
	game._expire_benny_skill_losses(anchor)
	check(not game._skill_active_for_turn(stephen, "装逼"), "BN-Q6 Sunny's own start in the new position does not restore the skill")
	game.turn_manager.turn_id += 1
	game._expire_benny_skill_losses(stephen)
	check(game._skill_active_for_turn(stephen, "装逼"), "BN-Q6 the actor at Sunny's original position restores the skill")
	check(game._apply_benny_skill_loss(stephen, "装逼"), "BN-Q6 Sage fixture applies another skill loss")
	await game._do_sage_save(stephen)
	check(stephen.has_general_skill("史蒂芬·彼特先斯") and game._skill_active_for_turn(stephen, "装逼"),
		"BN-Q6 Sage immediately clears incoming temporary skill losses")
	await fixture.dispose(self, game)

func start_slander_damage(game, source: Player, target: Player, outcomes: Array) -> void:
	outcomes.append(await game._deal_damage_result(source, target, 1, PHYSICAL))

func check_max_hp_choice(fixture):
	var game = fixture.fixture(self)
	var benny: Player = game.players[0]
	var target: Player = game.players[1]
	benny.general_name = "本尼·康绸尔"
	benny.benny_slander_enabled = true
	target.max_hp = 4
	target.hp = 7
	await game._deal_damage_result(benny, target, 1, PHYSICAL)
	check(not game._commit_benny_slander_choice(benny, target, "") and target.max_hp == 4,
		"BN-Q1 an early penalty cannot spend an unearned use")
	var bridge = LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
	var outcomes: Array = []
	start_slander_damage(game, benny, target, outcomes)
	check(bridge.submit(0, controls.token(bridge, 0, "取消")) and benny.benny_damage_count(target) == 2,
		"BN-Q4 declining the actual damage reaction preserves eligibility")
	start_slander_damage(game, benny, target, outcomes)
	check(bridge.submit(0, controls.token(bridge, 0, "发动")) and bridge.input_owner() == target.seat_index
		and controls.token(bridge, 1, "取消").is_empty(),
		"BN-Q11 only the target can choose, without a cancel option")
	game._countdown_on_timeout.call()
	check(target.hp == 3 and target.max_hp == 3 and benny.benny_damage_count(target) == 0 and outcomes.size() == 2,
		"BN-Q7 and Q11 the real target timeout reduces 4/4 to 3/3 and consumes the earned use")
	bridge.game = null
	bridge.queue_free()
	await fixture.dispose(self, game)

func check_steve_slander_choices(fixture):
	for skill in ["学习", "复习"]:
		var game: GameManager = fixture.fixture(self)
		var benny: Player = game.players[0]
		var steve: Player = game.players[1]
		benny.general_name = "本尼·康绸尔"
		benny.benny_slander_enabled = true
		steve.general_name = "史蒂夫·UB"
		steve.steve_learning_enabled = true
		steve.steve_learned_skill = "信徒"
		steve.awoken = true
		steve.awake_choice = 1
		steve.max_hp = 4
		steve.hp = 4
		var follower: Player = game.players[2]
		follower.hand.assign([null])
		game._benny_followers[follower] = steve
		check(not game._benny_strike_orders(steve).is_empty(),
			"UB-Q35 Steve can command his own follower while Study holds Follower")
		await game._deal_damage_result(benny, steve, 1, PHYSICAL)
		var bridge = LanGameBridge.new()
		root.add_child(bridge)
		bridge.game = game
		var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
		var outcomes: Array = []
		start_slander_damage(game, benny, steve, outcomes)
		check(bridge.submit(0, controls.token(bridge, 0, "发动"))
			and game._benny_supported_skill_losses(steve) == ["学习", "复习"]
			and controls.token(bridge, 1, "暂失【信徒】").is_empty(),
			"UB-Q34 Steve can select only Study or Review for temporary loss")
		check(steve.has_steve_borrowed_skill("恶意中伤他人") and outcomes.is_empty(),
			"UB-Q38 Steve learns Slander before the forced penalty choice")
		check(bridge.submit(1, controls.token(bridge, 1, "暂失【%s】" % skill))
			and outcomes.size() == 1 and game._benny_has_skill_loss(steve, skill)
			and steve.steve_learned_skill == "恶意中伤他人"
			and steve.has_steve_borrowed_skill("恶意中伤他人") == (skill == "复习"),
			"UB-Q38 loss of Study suspends the learned Slander without clearing its record")
		check(game._benny_strike_orders(steve).is_empty() and game._benny_followers.get(follower) == steve,
			"UB-Q35 learning Slander changes the command qualification and retains the mark")
		await game._learn_steve_skill(benny, "科学演讲")
		check(game._benny_strike_orders(steve).is_empty(),
			"UB-Q35 no command when current learning is Speech or Study is suspended")
		check(steve.steve_learned_skill == ("恶意中伤他人" if skill == "学习" else "科学演讲"),
			"UB-Q34 losing Study pauses new learning; losing Review leaves learning active")
		var dodge = CardBase.create(CardData.CardSubType.DODGE)
		steve.determined_cards.append(dodge)
		game._steve_review_override = func(_actor, _card, allowed): return 0 if allowed.call() else -1
		var mode = await game._ask_basic_card_responses(steve, CardData.CardSubType.DODGE, Callable(), 2, func(): return true)
		check(mode == (GameManager.BasicResponseOutcome.PAID if skill == "学习" else GameManager.BasicResponseOutcome.DECLINED),
			"UB-Q34 only the Review loss blocks the second Dodge from discard")
		game.turn_manager.turn_id += 1
		game._expire_benny_skill_losses(benny)
		if skill == "学习":
			check(steve.has_steve_borrowed_skill("恶意中伤他人"),
				"UB-Q38 the learned Slander automatically becomes available after expiry")
		await game._learn_steve_skill(benny, "信徒")
		check(not game._benny_has_skill_loss(steve, skill) and steve.steve_learned_skill == "信徒",
			"UB-Q34 Benny's next normal turn clears the selected loss")
		check(not game._benny_strike_orders(steve).is_empty() and game._benny_followers.get(follower) == steve,
			"UB-Q35 active Study holding Follower can command the retained marker again")
		bridge.game = null
		bridge.queue_free()
		await fixture.dispose(self, game)

func check_steve_borrowed_slander(fixture):
	for relearn in [false, true]:
		var game: GameManager = fixture.fixture(self, 1)
		var observer: Player = game.players[0]
		var steve: Player = game.players[1]
		var target: Player = game.players[2]
		steve.general_name = "史蒂夫·UB"
		steve.steve_learning_enabled = true
		steve.steve_learned_skill = "恶意中伤他人" if relearn else "信徒"
		target.max_hp = 8
		target.hp = 8
		await game._deal_damage_result(steve, target, 2, PHYSICAL)
		check(steve.benny_damage_count(target) == 1,
			"UB-Q39 one two-point damage event counts once even before learning Slander")
		if relearn: await game._learn_steve_skill(observer, "信徒")
		check(not steve.has_benny_slander() and steve.benny_damage_count(target) == 1,
			"UB-Q39 switching away preserves the recorded hit")
		var bridge = LanGameBridge.new()
		root.add_child(bridge)
		bridge.game = game
		var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
		await game._learn_steve_skill(observer, "恶意中伤他人")
		check(steve.has_benny_slander() and controls.token(bridge, steve.seat_index, "发动").is_empty(),
			"UB-Q39 learning alone cannot open a Slander window")
		var outcomes: Array = []
		start_slander_damage(game, steve, target, outcomes)
		var token = controls.token(bridge, steve.seat_index, "发动")
		check(steve.benny_damage_count(target) == 2 and not token.is_empty()
			and not bridge.submit(observer.seat_index, token) and bridge.submit(steve.seat_index, token),
			"UB-Q39 two real hits open the actual confirmation for Steve's seat")
		check(bridge.submit(target.seat_index, controls.token(bridge, target.seat_index, "失去1点体力上限"))
			and outcomes.size() == 1 and steve.benny_damage_count(target) == 0 and target.max_hp == 7,
			"UB-Q39 the borrowed activation applies the penalty and spends the count")
		await game._deal_damage_result(steve, target, 1, PHYSICAL)
		check(steve.benny_damage_count(target) == 1 and controls.token(bridge, steve.seat_index, "发动").is_empty(),
			"UB-Q39 another real hit begins a fresh pair")
		bridge.game = null
		bridge.queue_free()
		await fixture.dispose(self, game)

func check_steve_follower_study_loss(fixture):
	for skill in ["学习", "复习"]:
		var game: GameManager = fixture.fixture(self)
		var current_actor: Player = game.players[0]
		var steve: Player = game.players[1]
		var follower: Player = game.players[2]
		steve.general_name = "史蒂夫·UB"
		steve.steve_learning_enabled = true
		steve.steve_learned_skill = "信徒"
		follower.hand.assign([null])
		game._benny_followers[follower] = steve
		check(game._apply_benny_skill_loss(steve, skill)
			and game._benny_strike_orders(steve).is_empty() == (skill == "学习")
			and game._benny_followers.get(follower) == steve,
			"UB-Q35 only Study loss pauses commands for a recorded Follower skill")
		game.turn_manager.turn_id += 1
		game._expire_benny_skill_losses(current_actor)
		check(not game._benny_strike_orders(steve).is_empty() and game._benny_followers.get(follower) == steve,
			"UB-Q35 expiry restores command access to the retained marker")
		await fixture.dispose(self, game)

func check_follower_placement(fixture):
	var game = fixture.fixture(self)
	var benny: Player = game.players[0]
	var target: Player = game.players[1]
	var chris: Player = game.players[2]
	benny.general_name = "本尼·康绸尔"
	benny.benny_follower_enabled = true
	benny.hand.assign([null, null, null])
	chris.general_name = "克里斯·西弗"
	var dragon = FireDragonState.create_body()
	var dragon_id: String = game._register_unit_body(UnitRegistry.Kind.FIRE_DRAGON, dragon, chris)
	check(not dragon_id.is_empty() and game.fire_dragon_state.attach(dragon_id)
		and not game._benny_follower_candidates(benny).has(dragon)
		and not game._benny_follower_candidates(benny).has(benny),
		"BN-Q8 a hidden dragon and Benny himself cannot be marked")
	var revealed_to: Array[Player] = [benny]
	check(game.fire_dragon_state.record_use(dragon_id, 1, revealed_to) and game._benny_follower_candidates(benny).has(dragon),
		"BN-Q8 a dragon revealed to Benny is a valid follower target")
	var bridge = LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
	var label = "对%s施加【信徒】" % target.player_name
	var open = controls.token(bridge, 0, "施加信徒")
	check(not open.is_empty() and not bridge.submit(1, open) and bridge.submit(0, open),
		"I05m only the active follower skill holder can open the LAN choice")
	check(bridge.submit(0, controls.token(bridge, 0, label)) and benny.hand_size() == 2
		and game._benny_followers.get(target) == benny, "BN-Q10 the placement pays one card and records the owner")
	var next = controls.token(bridge, 0, "施加信徒")
	check(not bridge.submit(0, open) and bridge.submit(0, next)
		and bridge.submit(0, controls.token(bridge, 0, label)) and benny.hand_size() == 1
		and game._benny_followers.size() == 1 and game._benny_followers.get(target) == benny,
		"BN-Q10 a new application pays again without changing the existing marker")
	check(bridge.submit(0, controls.token(bridge, 0, "施加信徒"))
		and bridge.submit(0, controls.token(bridge, 0, "对火龙施加【信徒】"))
		and benny.hand_size() == 0 and game._benny_followers.get(dragon) == benny,
		"BN-Q8 a revealed dragon can actually receive the status through the LAN choice")
	var benny_view = bridge.snapshot(0)
	var other_view = bridge.snapshot(1)
	check(benny_view.players[1].benny_follower_owner == 0 and other_view.players[1].benny_follower_owner == 0,
		"I05m-5c public player follower markers identify the owning seat")
	check(benny_view.units[0].benny_follower_owner == 0 and not other_view.units[0].has("benny_follower_owner")
		and UnitObservation.valid(benny_view.units, game.players.size(), 0),
		"I05m-5c follower status on a dragon is visible only where its stealth allows")
	await game._do_sage_save(target)
	check(not game._benny_followers.has(target) and game._benny_followers.has(dragon),
		"BN-Q10 Sage clears only the restored player's incoming follower marker")
	check(not bridge.snapshot(0).players[1].has("benny_follower_owner"),
		"I05m-5c removing a marker removes it from the next observation")
	benny.hp = 0
	await game._resolve_dying(benny, null, "follower_owner_death")
	check(benny.is_dead() and game._benny_followers.is_empty(), "BN-Q10 final death removes the owner's followers")
	bridge.game = null
	bridge.queue_free()
	await fixture.dispose(self, game)

func start_follower_strike(game, source: Player, target: Player, outcomes: Array) -> void:
	outcomes.append(await game._resolve_borrowed_strike(source, [target], CardData.CardSubType.STRIKE,
		func(): return true))

func check_follower_dodge_order(fixture):
	for remove_payment in [false, true]:
		var game = fixture.fixture(self, 2)
		var benny: Player = game.players[0]
		var target: Player = game.players[1]
		var attacker: Player = game.players[2]
		benny.general_name = "本尼·康绸尔"
		benny.benny_follower_enabled = true
		var steve: Player = game.players[4]
		steve.general_name = "史蒂夫·UB"
		steve.steve_learning_enabled = true
		steve.steve_learned_skill = "女人"
		game._benny_followers[target] = benny
		target.hand.assign([null])
		attacker.hand.assign([null])
		game._dodge_override = Callable()
		if remove_payment:
			var christine: Player = game.players[3]
			christine.general_name = "克莉丝汀·艾"
			christine.christine_ei_enabled = true
			game._christine_ei_override = func(_c, _a, skill, _valid):
				if skill == "信徒": target.take_hand_card_at(0)
				return ""
		var bridge = LanGameBridge.new()
		root.add_child(bridge)
		bridge.game = game
		var outcomes: Array = []
		start_follower_strike(game, attacker, target, outcomes)
		var token: String = bridge.snapshot(0).benny_dodge
		check(bridge.input_owner() == 1 and not token.is_empty() and bridge.snapshot(1).benny_dodge.is_empty()
			and not bridge.submit(1, token), "BN-Q8 only Benny can command from another player's Dodge prompt")
		check(bridge.submit(0, token) and not bridge.submit(0, token) and not game._benny_followers.has(target),
			"BN-Q8 a confirmed command spends the follower marker exactly once")
		check(outcomes.size() == 1 and target.hp == (4 if remove_payment else 5) and target.hand_size() == 0
			and game.deck._discard.any(func(card): return card.sub_type == CardData.CardSubType.DODGE) != remove_payment,
			"BN-Q8 the original Dodge uses a real card or fails when interruption removes payment")
		check(steve.has_steve_borrowed_skill("信徒"), "I05o-2l a committed network Dodge order teaches Steve")
		bridge.game = null
		bridge.queue_free()
		await fixture.dispose(self, game)

func check_follower_strike_order(fixture):
	var game = fixture.fixture(self, 3)
	var benny: Player = game.players[0]
	var follower: Player = game.players[1]
	var target: Player = game.players[2]
	var active: Player = game.players[3]
	benny.general_name = "本尼·康绸尔"
	benny.benny_follower_enabled = true
	var steve: Player = target
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	steve.steve_learned_skill = "女人"
	follower.hand.assign([null, null])
	game._benny_followers[follower] = benny
	game._restore_play_skill_buttons()
	game._start_play_countdown(17.0)
	game.turn_manager.use_strike(active.seat_index)
	game.players[4].general_name = "蒂姆·斯哈"
	game.players[4].tim_breath_enabled = true
	var breath_windows: Array = []
	game._tim_breath_ask_override = func(_tim, actor, skill_id, _valid):
		if actor == benny and skill_id == "信徒":
			breath_windows.append([game._benny_followers.has(follower), follower.hand_size(), target.hp, steve.steve_learned_skill])
		return false
	var bridge = LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
	var token: String = bridge.snapshot(0).benny_strike
	check(not token.is_empty() and not bridge.submit(active.seat_index, token) and bridge.submit(0, token)
		and bridge.input_owner() == 0 and not game._end_play_btn.visible,
		"BN-Q2 Benny can pause someone else's idle play to choose a follower strike")
	var selected = controls.token(bridge, 0, "令%s对%s使用【杀】" % [follower.player_name, target.player_name])
	check(bridge.submit(0, selected) and target.hp == 4 and follower.hand_size() == 1
		and not game._benny_followers.has(follower), "BN-Q2 confirmation uses the follower's physical hand and marker")
	check(breath_windows == [[false, 2, 5, "信徒"]], "I05n-Q1 Breath sees the spent follower mark before the ordered Strike")
	check(game.turn_manager._get_turn_count("strike", follower.seat_index) == 1
		and game.turn_manager._get_turn_count("strike", active.seat_index) == 1
		and game.turn_manager._get_turn_count("strike", benny.seat_index) == 0,
		"BN-Q2 only the follower's ordinary quota is spent")
	check(bridge.input_owner() == active.seat_index and game._play_actor() == active and game._step_remaining == 17.0,
		"BN-Q2 the original actor and exact play timer are restored")
	game._benny_followers[follower] = benny
	check(bridge.snapshot(0).benny_strike.is_empty(), "BN-Q2 a follower already at the ordinary strike limit cannot be ordered again")
	bridge.game = null
	bridge.queue_free()
	await fixture.dispose(self, game)

func check_speech(fixture):
	for outcome in ["loss", "rescue", "death"]:
		var game: GameManager
		if outcome == "death":
			game = load("res://Test/h02_integration_cases.gd").new().fixture(self, 6, GameModes.AMBITIOUS)
			game.lan_enabled = true
			game._set_input_player(game.players[0])
			game.players[0].identity = "主公"
			game.players[1].identity = "反贼"
			game.players[2].identity = "反贼"
			for body in game.players:
				body.hand.clear()
		else:
			game = fixture.fixture(self)
		var benny: Player = game.players[0]
		var follower: Player = game.players[1]
		var rescuer: Player = game.players[4]
		benny.general_name = "本尼·康绸尔"
		benny.benny_follower_enabled = true
		follower.hp = 3
		for index in [1, 2]:
			game._benny_followers[game.players[index]] = benny
		var dragon: Player
		if outcome == "loss":
			var chris: Player = game.players[2]
			chris.general_name = "克里斯·西弗"
			dragon = FireDragonState.create_body()
			var dragon_id: String = game._register_unit_body(UnitRegistry.Kind.FIRE_DRAGON, dragon, chris)
			var revealed_to: Array[Player] = [benny]
			check(game.fire_dragon_state.attach(dragon_id) and game.fire_dragon_state.record_use(dragon_id, 1, revealed_to)
				and game._paid_skill_target_allowed(benny, dragon), "BN-Q13 the dragon is visible, legal for general targeting")
			game._benny_followers[dragon] = benny
		var bridge = LanGameBridge.new()
		root.add_child(bridge)
		bridge.game = game
		var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
		check(controls.token(bridge, 0, "科学演讲").is_empty(), "BN-Q9 two of four or five other players is not enough")
		game._benny_followers[game.players[3]] = benny
		var hands = [0, 0, 0 if outcome == "loss" else 1, 1 if outcome == "loss" else 0]
		var count = [0]
		game._rps_override = func(_body):
			check(not game._benny_followers.has(follower), "I05m the selected mark is removed before each RPS choice")
			count[0] += 1
			return hands.pop_front()
		if outcome == "rescue":
			rescuer.hand.assign([null])
		game._rescue_choice_override = func(body, target, _options):
			check(target.hp == 0, "BN-Q3 speech enters ordinary dying at zero HP")
			return CardData.CardSubType.PEACH if body == rescuer and outcome == "rescue" else -1
		var token = controls.token(bridge, 0, "科学演讲")
		check(not token.is_empty() and not bridge.submit(1, token) and bridge.submit(0, token),
			"BN-Q9 three other players unlock the host's actor-owned speech")
		if dragon != null:
			check(controls.token(bridge, 0, "对%s发动【科学演讲】" % dragon.player_name).is_empty(),
				"BN-Q13 a revealed follower dragon is excluded from the actual host choice")
		var selected = controls.token(bridge, 0, "对%s发动【科学演讲】" % follower.player_name)
		check(not selected.is_empty() and bridge.submit(0, selected), "I05m selecting the follower commits the speech")
		check(count[0] == 4 and game.turn_manager.phase_skill_used("benny_speech", benny.seat_index),
			"I05m a tied RPS retries and the play phase allowance is spent")
		match outcome:
			"loss":
				check(follower.hp == 3 and game._benny_followers.is_empty(), "I05m loss clears all marks without changing HP")
			"rescue":
				check(follower.hp == 1 and rescuer.hand_size() == 0 and game._benny_followers.size() == 2,
					"BN-Q3 one real Peach saves the follower and the other marks remain")
			"death":
				check(follower.is_dead() and game._benny_followers.size() == 2, "I05m no rescue leads to final death")
				check(benny.hand_size() == 3, "BN-Q7 Benny receives the identity-mode kill reward")
		bridge.game = null
		bridge.queue_free()
		await fixture.dispose(self, game)

func check_david_skill_loss(fixture):
	for lost in ["种田", "我要跟你摔角"]:
		var game = fixture.fixture(self, 1)
		var david: Player = game.players[1]
		david.general_name = "大卫·法米尔"
		david.capture_game_start_state()
		david.farm_empty_fields = 1
		david.hand.assign([null, null])
		check(game._benny_supported_skill_losses(david) == ["种田", "我要跟你摔角"]
			and game._apply_benny_skill_loss(david, lost), "BN-Q5 David can choose either of his two skills")
		check(game._wrestling_ready(david) == (lost != "我要跟你摔角"),
			"BN-Q5 only loss of Wrestling disables its reaction")
		check(game._ai_farming_upgrade_eligible(david) == (lost != "种田"),
			"BN-Q5 only loss of Farming disables conversion")
		var actions: Array[CardActionEvent] = []
		for i in 2:
			actions.append(game._record_card_action(david, CardBase.create(CardData.CardSubType.STRIKE)))
		game._complete_card_actions(actions)
		check(david.farm_empty_fields == (1 if lost == "种田" else 2),
			"BN-Q5 disabled Farming does not earn fields from committed card actions")
		await fixture.dispose(self, game)

func check_christine_skill_loss(fixture):
	for lost in ["有容", "èi"]:
		var game = fixture.fixture(self, 1)
		var christine: Player = game.players[1]
		christine.general_name = "克莉丝汀·艾"
		christine.christine_yourong_enabled = true
		christine.christine_ei_enabled = true
		var offered = [0]
		game._christine_ei_override = func(_owner, _actor, _skill, _valid):
			offered[0] += 1
			return ""
		game._christine_yourong_override = func(_owner, _granted, _valid): return true
		check(game._benny_supported_skill_losses(christine) == ["有容", "èi"]
			and game._apply_benny_skill_loss(christine, lost), "BN-Q5 Christine can choose either of her two skills")
		check(await game._ask_christine_yourong(christine, false) == (0 if lost == "有容" else 1),
			"BN-Q5 only loss of Yourong hides the extra-draw offer")
		check(await game._check_christine_ei(game.players[0], "装逼") == 0
			and offered[0] == (0 if lost == "èi" else 1), "BN-Q5 only loss of ei skips the interruption offer")
		await fixture.dispose(self, game)

func check_zero_max_hp(fixture):
	for mode in ["sage", "leo", "reward"]:
		var game: GameManager = fixture.fixture(self)
		var benny: Player = game.players[0]
		var target: Player = game.players[1]
		var rescuer: Player = game.players[4]
		benny.general_name = "本尼·康绸尔"
		benny.benny_slander_enabled = true
		benny.hand.clear()
		if mode == "reward":
			game.game_mode = GameModes.CLASSIC
			benny.identity = "主公"
			target.identity = "反贼"
			game.players[2].identity = "反贼"
			game.players[3].identity = "忠臣"
			rescuer.identity = "内奸"
		if mode == "leo":
			target.general_name = "里奥·普利威尔"
			game.players[2].hp = 2
		target.capture_game_start_state()
		var restore_max = target.max_hp
		var ordinary = []
		game._rescue_choice_override = func(body, dying, _options):
			if dying == target and body == rescuer:
				ordinary.append(target.max_hp)
				return CardData.CardSubType.PEACH
			return -1
		await game._deal_damage_result(benny, target, 1, PHYSICAL)
		target.max_hp = 1
		target.hp = 1
		rescuer.hand.assign([null, null])
		if mode == "sage":
			target.equip_card_to_slot("armor", CardBase.create(CardData.CardSubType.SAGE_PROTECTION))
			target.sage_activated = true
			game._sage_save_override = func(): return true
		var bridge = LanGameBridge.new()
		root.add_child(bridge)
		bridge.game = game
		var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
		var outcomes: Array = []
		start_slander_damage(game, benny, target, outcomes)
		check(bridge.submit(0, controls.token(bridge, 0, "发动"))
			and bridge.submit(1, controls.token(bridge, 1, "失去1点体力上限")), "BN-Q7 paid Peach followed by confirmed max HP loss")
		check(ordinary == [1], "BN-Q7 zero max HP does not make a second ordinary rescue offer")
		match mode:
			"sage":
				check(target.max_hp == restore_max and target.is_alive(), "BN-Q7 Sage can restore from zero max HP")
			"leo":
				check(target.is_dead() and target.hp == 0 and game.players[2].is_dead() and not game.yudaxi.results.is_empty()
					and game.yudaxi.results.back().deaths == 1, "BN-Q7 zero-max-HP Leo still runs Yudaxi without healing")
			"reward":
				check(target.is_dead() and benny.hand_size() == 3, "BN-Q7 Benny receives the zero-max-HP kill reward")
		bridge.game = null
		bridge.queue_free()
		await fixture.dispose(self, game)

func check_facedown_expiration(fixture):
	var game: GameManager = fixture.fixture(self, 3)
	var stephen: Player = game.players[1]
	var anchor: Player = game.players[3]
	stephen.general_name = "史蒂芬·彼特先斯"
	check(game._apply_benny_skill_loss(stephen, "装逼"), "BN-Q6 D's turn anchors the temporary loss")
	var turns = game.turn_manager
	# Drive START through GameManager while keeping this fixture in control of rotation.
	turns.phase_changed.disconnect(game._on_phase_changed)
	var applied_turn = turns.turn_id
	turns.turn_id = applied_turn + 5
	turns.current_phase = TurnManager.Phase.START
	anchor.facedown = true
	await game._do_start(anchor.seat_index)
	check(not anchor.facedown and not game._skill_active_for_turn(stephen, "装逼"),
		"BN-Q6 D flipping face-up and skipping does not release the temporary loss")
	turns.current_player_idx = 4
	turns.current_phase = TurnManager.Phase.START
	turns.turn_id += 1
	var gift = turns.begin_standalone_play(stephen.seat_index)
	check(game._play_actor() == stephen and not game._skill_active_for_turn(stephen, "装逼"),
		"BN-Q6 Stephen is still blocked in the granted play after D's skipped turn")
	turns.cancel_standalone_play(gift)
	turns.current_player_idx = anchor.seat_index
	turns.current_phase = TurnManager.Phase.START
	turns.turn_id = applied_turn + 10
	turns.skip_full_turn = false
	await game._do_start(anchor.seat_index)
	check(game._skill_active_for_turn(stephen, "装逼"), "BN-Q6 D's following normal START restores Showing Off")
	await fixture.dispose(self, game)

func check_follower_duel_order(fixture):
	var game: GameManager = fixture.fixture(self, 3)
	var benny: Player = game.players[0]
	var follower: Player = game.players[1]
	var target: Player = game.players[2]
	var other: Player = game.players[3]
	var duel = CardBase.create(CardData.CardSubType.DUEL)
	benny.general_name = "本尼·康绸尔"
	benny.benny_follower_enabled = true
	follower.determined_cards.append(duel)
	game._benny_followers[follower] = benny
	var is_duel = func(order): return order.get("sub", -1) == CardData.CardSubType.DUEL
	check(not game._benny_strike_orders(benny).any(is_duel), "BN-Q8 another player's PLAY cannot authorize commanded Duel")
	game.turn_manager.current_player_idx = follower.seat_index
	game.turn_manager.play_actor_idx = follower.seat_index
	game._set_input_player(follower)
	game._restore_play_skill_buttons()
	game._start_play_countdown(17.0)
	game.turn_manager.use_card("duel", follower.seat_index)
	var bridge = LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
	var token: String = bridge.snapshot(0).benny_strike
	check(not bridge.submit(3, token) and bridge.submit(0, token), "BN-Q8 Benny can order during the follower's own PLAY")
	var order = controls.token(bridge, 0, "令%s对%s使用【决斗】" % [follower.player_name, target.player_name])
	check(bridge.submit(0, order) and target.hp == 4 and follower.hand_size() == 0
		and game.deck._discard.count(duel) == 1 and not game._benny_followers.has(follower),
		"BN-Q8 commanded Duel pays the follower's concrete card and deals normal damage")
	check(game.turn_manager._get_turn_count("duel", follower.seat_index) == 2
		and game.turn_manager._get_turn_count("duel", benny.seat_index) == 0
		and game.turn_manager._get_turn_count("duel", other.seat_index) == 0
		and bridge.input_owner() == follower.seat_index and game._step_remaining == 17.0,
		"BN-Q8 commanded Duel uses the follower's normal quota and restores their timer")
	follower.hand.append(null)
	game._benny_followers[follower] = benny
	check(not game._benny_strike_orders(benny).any(is_duel), "BN-Q8 exhausted normal Duel quota blocks the order")
	bridge.game = null
	bridge.queue_free()
	await fixture.dispose(self, game)

func check_follower_snatch_order(fixture, timeout: bool):
	var game: GameManager = fixture.fixture(self, 3)
	var benny: Player = game.players[0]
	var follower: Player = game.players[1]
	var target: Player = game.players[2]
	var active: Player = game.players[3]
	benny.general_name = "本尼·康绸尔"
	benny.benny_follower_enabled = true
	follower.hand.assign([null, null])
	target.hand.assign([null, null])
	var armor = CardBase.create(CardData.CardSubType.BAGUA_ZHEN)
	target.equip_card_to_slot("armor", armor)
	var far: Player = game.players[4]
	far.hand.assign([null])
	game._benny_followers[follower] = benny
	game._restore_play_skill_buttons()
	game._start_play_countdown(17.0)
	game.turn_manager.use_card("steal", active.seat_index)
	game.turn_manager.use_card("steal", active.seat_index)
	game.turn_manager.use_card("steal", follower.seat_index)
	var bridge = LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
	var token: String = bridge.snapshot(0).benny_strike
	check(not token.is_empty() and bridge.submit(0, token), "BN-Q12 the active player's exhausted quota does not block Benny")
	check(controls.token(bridge, 0, "令%s对%s使用【顺手牵羊】" % [follower.player_name, far.player_name]).is_empty(),
		"BN-Q12 cannot order Snatch against an out-of-range player")
	var order = controls.token(bridge, 0, "令%s对%s使用【顺手牵羊】" % [follower.player_name, target.player_name])
	check(not order.is_empty() and bridge.submit(0, order) and bridge.input_owner() == follower.seat_index
		and not game._benny_followers.has(follower), "BN-Q12 order consumes the mark and opens the follower's own choice")
	var card_choice = controls.token(bridge, 1, "护甲：八卦阵")
	check(not card_choice.is_empty() and not bridge.submit(0, card_choice) and not bridge.submit(3, card_choice)
		and controls.token(bridge, 1, "取消").is_empty(), "BN-Q12 only the follower can choose; no cancel action is issued")
	game._process(1.0)
	check(bridge.input_owner() == follower.seat_index and game._countdown_active and target.hand_size() == 2
		and target.get_equipment_card("armor") == armor and not game._end_play_btn.visible,
		"BN-Q12 Snatch waits for the follower under the active countdown")
	if timeout:
		game._countdown_on_timeout.call()
		check(target.hand_size() == 1 and target.get_equipment_card("armor") == armor and follower.hand.size() == 2,
			"BN-Q12 on timeout the system takes the first legal choice")
	else:
		card_choice = controls.token(bridge, 1, "护甲：八卦阵")
		check(bridge.submit(1, card_choice) and not bridge.submit(1, card_choice)
			and target.get_equipment_card("armor") == null and follower.determined_cards.has(armor)
			and follower.hand.size() == 1 and target.hand_size() == 2, "BN-Q12 the follower can choose a different legal card")
	check(bridge.input_owner() == active.seat_index and game._play_actor() == active and game._step_remaining == 17.0,
		"BN-Q12 the original actor and exact play timer resume")
	check(game.turn_manager._get_turn_count("steal", follower.seat_index) == 2
		and game.turn_manager._get_turn_count("steal", active.seat_index) == 2
		and game.turn_manager._get_turn_count("steal", benny.seat_index) == 0, "BN-Q12 only the follower's quota increases")
	game._benny_followers[follower] = benny
	check(not game._benny_strike_orders(benny).any(func(option): return option.sub == CardData.CardSubType.SNATCH),
		"BN-Q12 a renewed mark cannot bypass the follower's exhausted Snatch quota")
	bridge.game = null
	bridge.queue_free()
	await fixture.dispose(self, game)

func check_optional_reaction_losses(fixture):
	var game: GameManager = fixture.fixture(self, 3)
	var stephen: Player = game.players[0]
	var kevin: Player = game.players[1]
	var peter: Player = game.players[2]
	var source: Player = game.players[3]
	stephen.general_name = "史蒂芬·彼特先斯"
	kevin.general_name = "凯文·罗本"
	peter.general_name = "彼得·伊茨·朗·欧弗·约尔·欧耳·麦·彼茨尼兹"
	var seen = {"stephen": 0, "kevin": 0, "peter_ignore": 0, "peter_exclude": 0}
	game._paixiong_override = func(): seen.stephen += 1; return false
	game._kaiwen_override = func(): seen.kevin += 1; return false
	game._peter_ignore_override = func(_a, _b, _c, _d): seen.peter_ignore += 1; return 0
	game._peter_exclusion_override = func(_a, _b, _c, _d): seen.peter_exclude += 1; return []
	var audience: Array[Player] = [peter, source]
	var others: Array[Player] = [source]
	var allowed = func(): return true
	await game._try_paixiong_block(stephen, source)
	await game._try_kaiwen_receive(kevin, source, 1)
	await game._peter_ignore_effect(peter, audience, "duel", allowed)
	await game._choose_peter_exclusions(peter, others, "test", "nullification", allowed)
	check(seen == {"stephen": 1, "kevin": 1, "peter_ignore": 1, "peter_exclude": 1},
		"BN-Q5 the baseline can offer each optional reaction")
	check(game._apply_benny_skill_loss(stephen, "拍胸脯") and game._skill_active_for_turn(stephen, "装逼"),
		"BN-Q5 suppressing Pat Chest leaves Showing Off")
	check(game._apply_benny_skill_loss(kevin, "你个壊货") and not game._apply_benny_skill_loss(kevin, "裸奔")
		and not game._get_strike_targets(stephen).has(kevin), "BN-Q5 Kevin keeps his locked targeting immunity")
	check(game._apply_benny_skill_loss(peter, "关我屁事"), "BN-Q5 Peter can lose his own immunity")
	await game._try_paixiong_block(stephen, source)
	await game._try_kaiwen_receive(kevin, source, 1)
	await game._try_kaiwen_deal(kevin, source, 1)
	await game._peter_ignore_effect(peter, audience, "duel", allowed)
	await game._choose_peter_exclusions(peter, others, "test", "nullification", allowed)
	check(seen == {"stephen": 1, "kevin": 1, "peter_ignore": 1, "peter_exclude": 2},
		"BN-Q5 lost reactions are not offered and Peter can still exclude third parties")
	check(game._apply_benny_skill_loss(peter, "关你屁事"), "BN-Q5 third-party restriction is independently selectable")
	await game._choose_peter_exclusions(peter, others, "test", "nullification", allowed)
	check(seen.peter_exclude == 2, "BN-Q5 Peter cannot restrict third parties while the skill is absent")
	await fixture.dispose(self, game)

func check_spent_kneel_loss(fixture):
	var game: GameManager = fixture.fixture(self)
	var benny: Player = game.players[0]
	var bruce: Player = game.players[1]
	benny.general_name = "本尼·康绸尔"
	benny.benny_slander_enabled = true
	bruce.general_name = "布鲁斯·萨维奇"
	bruce.kneel_used = true
	bruce.kneeling = false
	bruce.hp = 4
	bruce.hand.clear()
	await game._deal_damage_result(benny, bruce, 1, PHYSICAL)
	var bridge = LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
	var outcomes: Array = []
	start_slander_damage(game, benny, bruce, outcomes)
	check(bridge.submit(0, controls.token(bridge, 0, "发动"))
		and bridge.submit(1, controls.token(bridge, 1, "暂失【下跪】")) and outcomes.size() == 1,
		"BN-Q5 the actual mandatory choice includes the already-spent Kneel")
	check(game._benny_has_skill_loss(bruce, "下跪") and bruce.max_hp == 5 and bruce.kneel_used
		and game._rage_bonus(bruce) == 3, "BN-Q5 losing spent Kneel preserves max HP and the locked Rage")
	game.turn_manager.turn_id += 1
	game._expire_benny_skill_losses(benny)
	check(not game._benny_has_skill_loss(bruce, "下跪") and bruce.kneel_used
		and not game._kneel_conditions_met(bruce), "BN-Q5 expiry does not refresh the spent limited use")
	bridge.game = null
	bridge.queue_free()
	await fixture.dispose(self, game)

func check_smoking_slander(fixture):
	var game: GameManager = fixture.fixture(self)
	var benny: Player = game.players[0]
	var sally: Player = game.players[1]
	benny.general_name = "本尼·康绸尔"
	benny.benny_slander_enabled = true
	sally.general_name = "萨利·赛克斯"
	sally.sally_lieqi_enabled = true
	sally.sally_smoking_enabled = true
	sally.sally_smoke_active = true
	await game._deal_damage_result(benny, sally, 1, PHYSICAL)
	check(benny.benny_damage_count(sally) == 0 and sally.hp == 5 and sally.sally_first_taken,
		"BN-Q5 smoking prevents slander credit but still consumes first damage received")
	sally.sally_smoke_active = false
	await game._deal_damage_result(benny, sally, 1, PHYSICAL)
	check(benny.benny_damage_count(sally) == 1 and sally.hp == 4,
		"BN-Q5 ordinary damage after protection expires counts again without a repeated Hunt Oddity bonus")
	benny.note_benny_damage_to(sally)
	sally.sally_smoke_active = true
	await game._deal_damage_result(benny, sally, 1, PHYSICAL)
	check(benny.benny_damage_count(sally) == 2 and sally.hp == 4,
		"BN-Q5 a protected hit preserves stored slander eligibility")
	# The candidate menu remains gated until the other Smoking effects are decided.
	game._benny_skill_losses[sally] = {"抽烟": {"actor": sally}}
	var prior_hp = sally.hp
	game._lose_non_cost_hp(sally, 1)
	check(sally.hp == prior_hp - 1 and sally.sally_smoke_active,
		"BN-Q5 temporarily lost Smoking allows HP loss without clearing the established state")
	await game._deal_damage_result(game.players[2], sally, 1, PHYSICAL)
	check(sally.hp == prior_hp - 2, "BN-Q5 ordinary damage reduces HP during temporary Smoking loss")
	await fixture.dispose(self, game)

func check_campus_loss(fixture):
	var game: GameManager = fixture.fixture(self)
	var jackie: Player = game.players[0]
	var target: Player = game.players[1]
	jackie.general_name = "杰基·斯特朗"
	jackie.hand.assign([null, null])
	target.hand.assign([null, null])
	game._rps_override = func(p): return GameManager.RPS_PAPER if p == jackie else GameManager.RPS_ROCK
	check(game._benny_supported_skill_losses(jackie) == ["校园霸主"]
		and game._apply_benny_skill_loss(jackie, "校园霸主"), "BN-Q5 Jackie can only select the non-locked Campus Dominator")
	game._on_campus_skill_clicked(jackie)
	await game._execute_campus_dominator(jackie, target)
	check(not game._is_campus_targeting and jackie.hand_size() == 2 and target.hand_size() == 2 and target.hp == 5,
		"BN-Q5 disabled Campus Dominator cannot open or pay from the execution entry")
	var distant: Player = game.players[2]
	distant.equip_card_to_slot("mount_1", CardBase.create(CardData.CardSubType.MOUNT_PLUS))
	check(jackie.attack_distance_to(distant) > 2 and game._get_duel_targets(jackie).has(distant),
		"BN-Q5 Jackie's locked Duel reach still applies")
	game.turn_manager.turn_id += 1
	game._expire_benny_skill_losses(jackie)
	await game._execute_campus_dominator(jackie, target)
	check(jackie.hand_size() == 1 and target.hand_size() == 1 and target.hp == 4,
		"BN-Q6 Campus Dominator pays and resolves normally after expiry")
	await fixture.dispose(self, game)

func check_mountain_skill_losses():
	var fixture = load("res://Test/i04_gather_cases.gd").new()
	for lost in ["护山", "移山", "聚山"]:
		var game: GameManager = fixture.fixture(self)
		var jim: Player = game.players[0]
		jim.hp = 5
		game._jim_mountain_target_override = func(_p,_t,_v): return 0
		game._jim_mountain_destination_override = func(_p,_b,_o,_v): return 0
		var hills = game.unit_registry.active_units()
		hills[0].hp = 3
		var hand_size = jim.hand_size()
		var markers = game.mountain_space.markers()
		check(game._benny_supported_skill_losses(jim) == ["护山", "移山", "聚山"]
			and game._apply_benny_skill_loss(jim, lost), "BN-Q5 Jim may choose a single optional mountain skill: " + lost)
		var failed: int
		match lost:
			"护山": failed = await game._activate_hushan(jim)
			"移山": failed = await game._activate_yishan(jim)
			"聚山": failed = await game._activate_jushan(jim)
		check(failed == 0 and jim.hand_size() == hand_size and jim.jim_mountains_started
			and game.mountain_space.markers() == markers and hills[0].hp == 3,
			"BN-Q5 a lost mountain skill does not pay or change the terrain: " + lost)
		var other = await game._activate_hushan(jim) if lost == "聚山" else await game._activate_jushan(jim)
		check(other == 1 and jim.hand_size() == hand_size - 1,
			"BN-Q5 a different mountain skill can still pay and resolve: " + lost)
		await fixture.dispose(self, game)

func check_bill_skill_losses(fixture):
	var game: GameManager = fixture.fixture(self)
	var bill: Player = game.players[0]
	var target: Player = game.players[1]
	bill.general_name = "比尔·盖伊"
	bill.gender = target.gender
	bill.hp = 2
	target.hp = 3
	bill.shensu_penalty = 1
	game._gay_x_override = func(): return 1
	var offered = [0]
	game._shensu_override = func(): offered[0] += 1; return false
	check(game._benny_supported_skill_losses(bill) == ["神速", "Gay"]
		and game._apply_benny_skill_loss(bill, "神速"), "BN-Q5 Bill may lose either non-locked skill")
	game.turn_manager.current_phase = TurnManager.Phase.START
	check(await game._maybe_shensu(bill) == 0 and offered[0] == 0, "BN-Q5 a lost Speed cannot open the START prompt")
	game.turn_manager.current_phase = TurnManager.Phase.DRAW
	check(await game._draw_phase_cards(bill) and bill.hand_size() == 3 and bill.shensu_penalty == 1,
		"BN-Q5 Speed debt waits while locked extra draw still works")
	game.turn_manager.current_phase = TurnManager.Phase.PLAY
	await game._execute_gay(bill, target)
	check(bill.hand_size() == 2 and bill.hp == 3 and target.hp == 4, "BN-Q5 Gay still resolves during a Speed loss")
	game.turn_manager.turn_id += 1
	game._expire_benny_skill_losses(bill)
	game.turn_manager.current_phase = TurnManager.Phase.START
	game._shensu_override = func(): return true
	game._shensu_option_override = func(): return 2
	check(await game._maybe_shensu(bill) == 1 and bill.shensu_penalty == 2,
		"BN-Q5 restored Speed can create a new debt before drawing")
	game.turn_manager.current_phase = TurnManager.Phase.DRAW
	check(await game._draw_phase_cards(bill) and bill.hand_size() == 4 and bill.shensu_penalty == 1
		and bill.shensu_postponed_penalty == 0, "BN-Q5 the first restored draw pays only the deferred debt")
	check(game._apply_benny_skill_loss(bill, "Gay"), "BN-Q5 Gay can be lost independently")
	game._gay_used = false
	game.turn_manager.current_phase = TurnManager.Phase.PLAY
	await game._execute_gay(bill, target)
	check(bill.hand_size() == 4 and target.hp == 4, "BN-Q5 losing Gay prevents payment and healing")
	await fixture.dispose(self, game)

func check_philipp_han_skill_loss(fixture):
	var game: GameManager = fixture.fixture(self)
	var philipp: Player = game.players[1]
	var anchor: Player = game.players[0]
	philipp.general_name = "菲利普·霓虹"
	philipp.philipp_han_enabled = true
	philipp.philipp_han_marks = 2
	philipp.philipp_han_pending_marks = 1
	philipp.philipp_han_paid_turn = game.turn_manager.turn_id - 1
	check(game._benny_supported_skill_losses(philipp) == ["日式英语", "下番", "九莲宝灯"]
		and game._apply_benny_skill_loss(philipp, "下番"), "BN-Q5 Philipp may temporarily lose Han")
	game.turn_manager.current_player_idx = 1
	game.turn_manager.current_phase = TurnManager.Phase.START
	game.turn_manager.skip_full_turn = true
	game._collect_philipp_han(philipp)
	check(philipp.philipp_han_pending_marks == 1, "BN-Q5 skipped turns do not process pending Han")
	game.turn_manager.skip_full_turn = false
	game._collect_philipp_han(philipp)
	check(philipp.philipp_han_pending_marks == 0 and philipp.philipp_han_marks == 2,
		"BN-Q5 an eligible START during temporary Han loss forfeits only the pending markers")
	game.turn_manager.turn_id += 1
	game._expire_benny_skill_losses(anchor)
	game._collect_philipp_han(philipp)
	check(not game._benny_has_skill_loss(philipp, "下番") and philipp.philipp_han_marks == 2,
		"BN-Q5 restoring Han does not return the forfeited markers")
	philipp.philipp_han_pending_marks = 1
	game._collect_philipp_han(philipp)
	check(philipp.philipp_han_pending_marks == 0 and philipp.philipp_han_marks == 3,
		"BN-Q5 a newly registered marker can be collected after Han returns")
	await fixture.dispose(self, game)

func check_steve_sao_skill_loss(fixture):
	var game: GameManager = fixture.fixture(self)
	var benny: Player = game.players[0]
	var steve: Player = game.players[1]
	benny.general_name = "本尼·康绸尔"
	benny.benny_slander_enabled = true
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	steve.steve_learned_skill = "苕"
	var weapon = CardBase.create(CardData.CardSubType.HIDDEN_EQUIPMENT)
	weapon.hidden_category = "weapon"
	steve.equip_hidden_card_to_slot("weapon", weapon)
	benny.note_benny_damage_to(steve)
	var bridge = LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
	var outcomes: Array = []
	check(game._has_sao_skill(steve), "UB-Q36 a borrowed Sao is available before Slander")
	start_slander_damage(game, benny, steve, outcomes)
	check(bridge.submit(0, controls.token(bridge, 0, "发动"))
		and controls.token(bridge, 1, "暂失【学习】").is_empty() and outcomes.is_empty(),
		"UB-Q38 replacing Sao waits for declaration before the penalty choices")
	var picked = CardData.CardSubType.CALAMITY_SWORD
	var token = controls.token(bridge, 1, CardData.get_type_name(picked))
	check(not token.is_empty() and not bridge.submit(0, token) and bridge.submit(1, token)
		and steve.equipment_cards.get("weapon") == weapon and weapon.sub_type == picked
		and not steve.has_hidden_equip() and outcomes.is_empty(),
		"UB-Q36 the owner's declaration preserves the physical weapon before the effect resumes")
	check(bridge.submit(1, controls.token(bridge, 1, "暂失【学习】"))
		and not game._has_sao_skill(steve) and outcomes.size() == 1
		and steve.steve_learned_skill == "恶意中伤他人",
		"UB-Q38 the new learned skill is suspended only after the physical declaration")
	game.turn_manager.turn_id += 1
	game._expire_benny_skill_losses(benny)
	await game._learn_steve_skill(game.players[2], "苕")
	check(game._has_sao_skill(steve) and steve.equipment.get("weapon") == picked,
		"UB-Q36 restoration and learning Sao again keep the declared weapon")
	bridge.game = null
	bridge.queue_free()
	await fixture.dispose(self, game)

func check_native_sao_skill_loss(fixture):
	var game: GameManager = fixture.fixture(self)
	var benny: Player = game.players[0]
	var amp: Player = game.players[1]
	benny.general_name = "本尼·康绸尔"
	benny.benny_slander_enabled = true
	amp.general_name = "安普提·斯丢皮得"
	amp.hand.clear()
	for slot in ["weapon", "armor"]:
		var hidden = CardBase.create(CardData.CardSubType.HIDDEN_EQUIPMENT)
		hidden.hidden_category = slot
		amp.equip_hidden_card_to_slot(slot, hidden)
	benny.note_benny_damage_to(amp)
	var bridge = LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
	var outcomes: Array = []
	start_slander_damage(game, benny, amp, outcomes)
	check(bridge.submit(0, controls.token(bridge, 0, "发动"))
		and bridge.submit(1, controls.token(bridge, 1, "暂失【苕】")) and outcomes.is_empty(),
		"BN-Q5 native Sao loss pauses the outer effect for mandatory declarations")
	check(bridge.submit(1, controls.token(bridge, 1, "防具位")),
		"BN-Q5 the forced slot chooser lets Amp declare armor before weapon")
	check(bridge.submit(1, controls.token(bridge, 1, CardData.get_type_name(CardData.CardSubType.SILVER_LION)))
		and amp.equipment.get("armor") == CardData.CardSubType.SILVER_LION and outcomes.is_empty(),
		"BN-Q5 Amp picks the physical slot and first equipment name")
	check(bridge.submit(1, controls.token(bridge, 1, "取消"))
		and amp.equipment.get("weapon") == CardData.CardSubType.CALAMITY_SWORD and not amp.has_hidden_equip()
		and outcomes.size() == 1 and game._skill_active_for_turn(amp, "是~啊~"),
		"BN-Q5 cancelling the name picker uses the existing default and resumes the effect")
	bridge.game = null
	bridge.queue_free()
	await fixture.dispose(self, game)

func check_phase_dive_skill_loss(fixture):
	var game: GameManager = fixture.fixture(self)
	var sunny: Player = game.players[0]
	var benny: Player = game.players[1]
	var opponent: Player = game.players[2]
	sunny.general_name = "桑尼·泰姆"
	sunny.sunny_time_phase_dive_enabled = true
	benny.general_name = "本尼·康绸尔"
	benny.benny_slander_enabled = true
	game.turn_manager.current_player_idx = benny.seat_index
	await game._deal_damage_result(benny, sunny, 1, PHYSICAL)
	check(sunny.hp == 2 and benny.benny_damage_count(sunny) == 1,
		"BN-Q5 Benny prepares one committed hit on Sunny")
	game.turn_manager.current_player_idx = sunny.seat_index
	game.turn_manager.current_phase = TurnManager.Phase.START
	game._sunny_time_phase_dive_override = func(_p, _valid): return 2
	var current = func(): return true
	await game._run_sunny_time_phase_dive(sunny, current)
	check(sunny.active_phase_dive_mode(game.turn_manager.turn_id) == 2
		and game._benny_supported_skill_losses(sunny) == ["相位俯冲"],
		"BN-Q5 only the non-locked Phase Dive may be temporarily lost")
	game.turn_manager.current_phase = TurnManager.Phase.PLAY
	sunny.hand.assign([null, null])
	benny.hand.assign([null])
	benny.equip_card_to_slot("weapon", CardBase.create(CardData.CardSubType.LIANNU))
	game._borrowed_second_target_override = func(options): return options.find(sunny)
	game._borrowed_strike_override = func(_p, _t, _options): return CardData.CardSubType.STRIKE
	var bridge = LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
	var completed: Array = []
	run_benny_test_card(game, benny, CardData.CardSubType.BORROWED_SWORD, completed)
	check(sunny.hp == 1 and benny.benny_damage_count(sunny) == 2 and bridge.input_owner() == benny.seat_index,
		"BN-Q5 Sunny can borrow a weapon against himself and Benny owns the second hit")
	check(bridge.submit(1, controls.token(bridge, 1, "发动"))
		and bridge.submit(0, controls.token(bridge, 0, "暂失【相位俯冲】")) and completed.size() == 1
		and game._benny_has_skill_loss(sunny, "相位俯冲") and game._play_actor() == sunny,
		"BN-Q5 the in-turn hit offers real slander and returns control to Sunny")
	var before = opponent.hp
	await game.execute_card_on_target(opponent, CardData.CardSubType.DUEL)
	check(opponent.hp == before - 1 and sunny.hand_size() == 0,
		"BN-Q5 the next paid Duel deals only one point after losing the selected boost")
	bridge.game = null
	bridge.queue_free()
	await fixture.dispose(self, game)

func run_benny_test_card(game: GameManager, target: Player, sub: int, completed: Array) -> void:
	await game.execute_card_on_target(target, sub)
	completed.append(true)

func check_sally_smoke_skill_loss(fixture):
	var game: GameManager = fixture.fixture(self)
	var sally: Player = game.players[0]
	var benny: Player = game.players[1]
	var turn = game.turn_manager.turn_id
	sally.sally_smoking_enabled = true
	sally.gender = "male"
	sally.sally_boost_turn = turn
	sally.sally_female_end_turn = turn
	sally.sally_smoke_last_start = turn
	sally.hand.assign([null, null])
	benny.general_name = "本尼·康绸尔"
	benny.benny_slander_enabled = true
	benny.note_benny_damage_to(sally)
	benny.hand.assign([null, null])
	benny.equip_card_to_slot("weapon", CardBase.create(CardData.CardSubType.LIANNU))
	game._borrowed_second_target_override = func(options): return options.find(sally)
	game._borrowed_strike_override = func(_p, _t, _options): return CardData.CardSubType.STRIKE
	var bridge = LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
	var borrowed: Array = []
	run_benny_test_card(game, benny, CardData.CardSubType.BORROWED_SWORD, borrowed)
	check(bridge.submit(1, controls.token(bridge, 1, "发动"))
		and bridge.submit(0, controls.token(bridge, 0, "暂失【抽烟】")) and borrowed == [true]
		and sally.hp == 2 and game._sally_response_count(sally) == 1,
		"BN-Q5 borrowed damage temporarily removes Smoking from the boosted active turn")
	game._dodge_override = Callable()
	var strike: Array = []
	var prior_hp = benny.hp
	run_benny_test_card(game, benny, CardData.CardSubType.STRIKE, strike)
	await process_frame
	check(bridge.submit(1, controls.token(bridge, 1, "出【闪】")), "BN-Q5 the target can use one Dodge")
	for i in 4: await process_frame
	check(strike == [true] and benny.hand_size() == 0 and benny.hp == prior_hp,
		"BN-Q5 one Dodge completes the new Strike while Smoking is absent")
	game.turn_manager.phase_changed.disconnect(game._on_phase_changed)
	game.turn_manager.current_phase = TurnManager.Phase.END
	await game._do_end(sally.seat_index)
	check(sally.gender == "male" and sally.sally_female_end_turn == -1 and sally.sally_boost_turn == -1,
		"BN-Q5 actual END consumes the gender change without changing Sally back to female")
	bridge.game = null
	bridge.queue_free()
	await fixture.dispose(self, game)

func check_sally_surgery_skill_loss(fixture):
	var game: GameManager = fixture.fixture(self)
	var sally: Player = game.players[0]
	sally.sally_smoking_enabled = true
	sally.sally_surgery_enabled = true
	sally.sally_smoke_uses = 3
	sally.sally_surgery_active = true
	sally.hand.assign([null])
	check(game._benny_supported_skill_losses(sally) == ["抽烟", "肺部手术"]
		and game._apply_benny_skill_loss(sally, "肺部手术"), "BN-Q5 Sally's locked skills are excluded")
	check(await game._perform_sally_smoking(sally, true) == GameManager.SallySkillOutcome.DECLINED and sally.hand_size() == 1,
		"BN-Q5 lost Surgery cannot be initiated again")
	var bridge = LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
	var smoked: Array = []
	controls.begin(game, sally, false, smoked)
	check(bridge.submit(0, controls.token(bridge, 0, "确认抽烟"))
		and smoked == [GameManager.SallySkillOutcome.APPLIED] and sally.hp == 3
		and sally.sally_smoke_uses == 4 and sally.sally_surgery_active,
		"BN-Q5 established Surgery still waives the cost of a real Smoking activation")
	bridge.game = null
	bridge.queue_free()
	await fixture.dispose(self, game)

func check_sealed_slander_default(fixture):
	var game: GameManager = fixture.fixture(self)
	var benny: Player = game.players[0]
	var nathaniel: Player = game.players[1]
	benny.general_name = "本尼·康绸尔"
	benny.benny_slander_enabled = true
	benny.hand.assign([null, null])
	nathaniel.general_name = "纳撒尼尔·艾尔可霍"
	nathaniel.nathaniel_enabled = true
	nathaniel.nathaniel_slim = true
	nathaniel.hp = 4
	nathaniel.max_hp = 4
	nathaniel.philipp_sealed = true
	await game.execute_card_on_target(nathaniel, CardData.CardSubType.STRIKE)
	check(nathaniel.hp == 3 and benny.benny_damage_count(nathaniel) == 1,
		"BN-Q5 sealed Meat Forest allows the first ordinary damage to count")
	var bridge = LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
	var duel: Array = []
	run_benny_test_card(game, nathaniel, CardData.CardSubType.DUEL, duel)
	check(nathaniel.hp == 2 and benny.benny_damage_count(nathaniel) == 2
		and bridge.submit(0, controls.token(bridge, 0, "发动")),
		"BN-Q5 the second hit offers Slander against sealed Nathaniel")
	check(duel == [true] and bridge.input_owner() == 0 and game._choice_prompt_stack.is_empty()
		and nathaniel.max_hp == 3 and nathaniel.hp == 2 and not game._benny_skill_losses.has(nathaniel)
		and benny.benny_damage_count(nathaniel) == 0,
		"BN-Q5 the sealed target receives the default max HP loss without a choice window")
	nathaniel.philipp_sealed = false
	await game._deal_damage_result(benny, nathaniel, 1, PHYSICAL)
	check(nathaniel.hp == 1 and benny.benny_damage_count(nathaniel) == 0 and nathaniel.nathaniel_slim
		and game._skill_active_for_turn(nathaniel, "英姿"),
		"BN-Q5 the seal ending restores Meat Forest and leaves Yingzi available")
	bridge.game = null
	bridge.queue_free()
	await fixture.dispose(self, game)

func check_benny_ai_slander(fixture):
	var game: GameManager = fixture.fixture(self)
	game.lan_enabled = false
	game.game_mode = GameModes.CLASSIC
	var benny: Player = game.players[1]
	var target: Player = game.players[2]
	benny.general_name = "本尼·康绸尔"
	benny.benny_slander_enabled = true
	game.players[0].identity = "主公"
	benny.identity = "忠臣"
	target.identity = "反贼"
	target.identity_revealed = false
	game.players[3].identity = "反贼"
	game.players[4].identity = "内奸"
	await game._deal_damage_result(benny, target, 1, PHYSICAL)
	await game._deal_damage_result(benny, target, 1, PHYSICAL)
	check(target.max_hp == 5 and benny.benny_damage_count(target) == 2,
		"I05m-5a AI Slander declines against a hidden identity")
	target.identity_revealed = true
	await game._deal_damage_result(benny, target, 1, PHYSICAL)
	check(target.max_hp == 4 and benny.benny_damage_count(target) == 0 and game._choice_prompt_stack.is_empty(),
		"I05m-5a AI accepts Slander after public hostility and pays the normal activation threshold")
	await fixture.dispose(self, game)

func check_benny_ai_active_skills(fixture):
	var game: GameManager = fixture.fixture(self, 1)
	game.lan_enabled = false
	var benny: Player = game.players[1]
	benny.general_name = "本尼·康绸尔"
	benny.benny_follower_enabled = true
	benny.hand.assign([null, null, null])
	game._benny_followers[game.players[0]] = benny
	game._benny_followers[game.players[2]] = benny
	var actions = game._ai_play_candidates(game._ai_observation(benny)).filter(func(action): return action.get("skill") == "benny_follower")
	check(actions.size() == 1 and actions[0].recipient == 3,
		"I05m-5a the AI places only on an unmarked player from the normal candidate list")
	if actions.size() == 1: await game._execute_ai_action(actions[0])
	check(benny.hand_size() == 2 and game._benny_followers.get(game.players[3]) == benny,
		"I05m-5a AI Follower pays one real card and assigns the same ownership as human use")
	game._rps_override = func(p): return GameManager.RPS_ROCK if p == benny else GameManager.RPS_SCISSORS
	var speeches = game._ai_play_candidates(game._ai_observation(benny)).filter(func(action): return action.get("skill") == "benny_speech")
	check(speeches.size() == 1 and speeches[0].recipient == 0,
		"I05m-5a AI Speech opens only after crossing the strict majority")
	if speeches.size() == 1: await game._execute_ai_action(speeches[0])
	check(game.players[0].is_dead() and not game._benny_followers.has(game.players[0])
		and game.turn_manager.phase_skill_used("benny_speech", benny.seat_index) and game._choice_prompt_stack.is_empty(),
		"I05m-5a AI Speech shares real target consumption, RPS and death settlement")
	await fixture.dispose(self, game)

func check_solo_benny_dodge_order(fixture):
	var game: GameManager = fixture.fixture(self)
	game.lan_enabled = false
	var benny: Player = game.players[0]
	var follower: Player = game.players[1]
	benny.general_name = "本尼·康绸尔"
	benny.benny_follower_enabled = true
	benny.hand.assign([null, null])
	game._open_player_detail(benny)
	var skill_buttons = game._detail_popup_root.find_children("*", "Button", true, false)
	var mark_buttons = skill_buttons.filter(func(button): return button.text.begins_with("· 【信徒】"))
	check(mark_buttons.size() == 1
		and skill_buttons.any(func(button): return button.text.begins_with("· 【科学演讲】")),
		"I05m-5b solo detail supplies the two human action buttons")
	if mark_buttons.size() == 1: mark_buttons[0].pressed.emit()
	var bridge = LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
	check(bridge.submit(0, controls.token(bridge, 0, "对%s施加【信徒】" % follower.player_name))
		and game._benny_followers.get(follower) == benny and benny.hand_size() == 1,
		"I05m-5b solo detail action uses the regular Follower payment")
	var steve: Player = game.players[2]
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	steve.steve_learned_skill = "女人"
	follower.hand.assign([null])
	game._dodge_override = Callable()
	game._ai_response_override = func(_view, _kind, _options): return -1
	var original_hp = follower.hp
	game.players[4].general_name = "蒂姆·斯哈"
	game.players[4].tim_breath_enabled = true
	var breath_windows: Array = []
	game._tim_breath_ask_override = func(_tim, actor, skill_id, _valid):
		if actor == benny and skill_id == "信徒":
			breath_windows.append([game._benny_followers.has(follower), follower.hand_size(), steve.steve_learned_skill])
		return false
	var finished: Array = []
	run_benny_test_card(game, follower, CardData.CardSubType.STRIKE, finished)
	check(finished.is_empty() and bridge.submit(0, controls.token(bridge, 0, "命令信徒出闪")),
		"I05m-5b solo Benny can direct the AI follower before its ordinary Dodge decision")
	check(finished == [true] and follower.hp == original_hp and follower.hand_size() == 0
		and not game._benny_followers.has(follower) and game._choice_prompt_stack.is_empty(),
		"I05m-5b the follower pays its own Dodge and the original Strike resumes")
	check(breath_windows == [[false, 1, "信徒"]], "I05n-Q1 solo Benny's Dodge order offers Breath before the Dodge is paid")
	bridge.game = null
	bridge.queue_free()
	await fixture.dispose(self, game)

func check_solo_benny_play_order(fixture):
	var game: GameManager = fixture.fixture(self, 1)
	game.lan_enabled = false
	game.turn_manager.phase_changed.disconnect(game._on_phase_changed)
	var benny: Player = game.players[0]
	var actor: Player = game.players[1]
	var follower: Player = game.players[2]
	var target: Player = game.players[3]
	benny.general_name = "本尼·康绸尔"
	benny.benny_follower_enabled = true
	follower.hand.assign([null])
	game._benny_followers[follower] = benny
	game._play_btn.hide()
	game._end_play_btn.hide()
	game._halt_countdown()
	game.ai_driver.chooser = func(_view, _options): return -1
	var bridge = LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
	game._run_ai_play(actor)
	await process_frame
	await process_frame
	var label = "令%s对%s使用【杀】" % [follower.player_name, target.player_name]
	check(game._play_actor() == actor and bridge.submit(0, controls.token(bridge, 0, label)),
		"I05m-5b solo Benny can issue a legal Strike during another actor's AI PLAY")
	for i in 4: await process_frame
	check(target.hp == 4 and follower.hand_size() == 0 and not game._benny_followers.has(follower),
		"I05m-5b the idle AI turn command uses the follower's real hand")
	check(game.turn_manager.current_phase != TurnManager.Phase.PLAY and not game._countdown_active,
		"I05m-5b the AI continues its own turn after the command")
	bridge.game = null
	bridge.queue_free()
	await fixture.dispose(self, game)

func check_benny_opening():
	const BENNY = "本尼·康绸尔"
	var pool = GeneralData.get_available_random_generals()
	check(pool.size() == 27 and pool.count(BENNY) == 1 and LanSession.GENERALS.count(BENNY) == 1
		and not GeneralData.METADATA_ONLY_GENERALS.has(BENNY) and LanSession.PROTOCOL == "campus-lan-30",
		"I05m-5c the public selection pools and protocol agree")
	var saved = [GameManager.selected_players, GameManager.selected_mode, GameManager.selected_general,
		GameManager.random_general, GameManager.random_identity, MainMenu.random_mode]
	MainMenu.random_mode = false
	var menu = load("res://Scenes/MainMenu.tscn").instantiate()
	menu.set_script(load("res://Test/leo_menu_observer.gd"))
	root.add_child(menu)
	await process_frame
	for spec in [[3, GameModes.FREE_FOR_ALL], [5, GameModes.CLASSIC], [6, GameModes.AMBITIOUS]]:
		menu._start_test_game(spec[0], spec[1])
		await process_frame
		var buttons = menu.get_node("Center/Box/Page").get_children().filter(func(node):
			return node is Button and not node.is_queued_for_deletion() and BENNY in node.text)
		check(buttons.size() == 1, "I05m-5c native menu includes Benny once")
		if buttons.size() == 1:
			buttons[0].pressed.emit()
			check(menu.launches.back() == [spec[0], spec[1], BENNY, false, false], "I05m-5c native menu launches Benny")
		GameManager.selected_players = spec[0]
		GameManager.selected_mode = spec[1]
		GameManager.selected_general = BENNY
		GameManager.random_general = false
		GameManager.random_identity = false
		var game: GameManager = load("res://Scenes/Game.tscn").instantiate()
		game.auto_start = false
		root.add_child(game)
		game.start_game()
		game._halt_countdown()
		var hero = game.players[0]
		check(hero.general_name == BENNY and hero.hp == 3 + hero.identity_max_hp_bonus
			and hero.has_benny_slander() and hero.has_benny_follower_skill()
			and game.players.slice(1).all(func(p): return not p.benny_slander_enabled and not p.benny_follower_enabled),
			"I05m-5c native opening activates Benny only and preserves the identity bonus")
		game._game_over = true
		game.queue_free()
		for i in 3: await process_frame
	menu.queue_free()
	await process_frame
	GameManager.selected_players = saved[0]
	GameManager.selected_mode = saved[1]
	GameManager.selected_general = saved[2]
	GameManager.random_general = saved[3]
	GameManager.random_identity = saved[4]
	MainMenu.random_mode = saved[5]

func check_follower_spy_order(mode: String):
	var fixture = load("res://Test/h02_integration_cases.gd").new()
	var game: GameManager = fixture.fixture(self, 5, GameModes.CLASSIC)
	game.lan_enabled = true
	var benny: Player = game.players[0]
	var follower: Player = game.players[1]
	var active: Player = follower
	var other: Player = game.players[3]
	benny.general_name = "本尼·康绸尔"
	benny.benny_follower_enabled = true
	follower.general_name = "桑尼·斯派"
	var roles = ["主公", "反贼", "忠臣", "内奸", "反贼"]
	for i in roles.size():
		game.players[i].identity = roles[i]
		game.players[i].hand.clear()
	game.turn_manager.current_player_idx = active.seat_index
	game.turn_manager.play_actor_idx = active.seat_index
	game.turn_manager.current_phase = TurnManager.Phase.PLAY
	game._set_input_player(active)
	game._benny_followers[follower] = benny
	game._restore_play_skill_buttons()
	game._start_play_countdown(17.0)
	var bridge = LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
	for owner in [benny, other]:
		game.turn_manager.current_player_idx = owner.seat_index
		game.turn_manager.play_actor_idx = owner.seat_index
		game._set_input_player(owner)
		check(bridge.snapshot(0).benny_strike.is_empty(),
			"BN-Q8 Spy cannot be ordered during a different player's PLAY: " + mode)
	game.turn_manager.current_phase = TurnManager.Phase.START
	var grant = game.turn_manager.begin_standalone_play(follower.seat_index)
	game._set_input_player(follower)
	check(not grant.is_empty() and bridge.snapshot(0).benny_strike.is_empty(),
		"BN-Q8 a granted PLAY outside the follower's own turn does not authorize Spy: " + mode)
	game.turn_manager.cancel_standalone_play(grant)
	game.turn_manager.current_player_idx = active.seat_index
	game.turn_manager.play_actor_idx = active.seat_index
	game.turn_manager.current_phase = TurnManager.Phase.PLAY
	var token: String = bridge.snapshot(0).benny_strike
	check(game._spy_eligible(follower) and not token.is_empty() and bridge.submit(0, token),
		"BN-Q8 Benny can order Spy during Sunny's own PLAY: " + mode)
	var order = controls.token(bridge, 0, "令%s发动【间谍】" % follower.player_name)
	check(not order.is_empty() and bridge.submit(0, order) and bridge.input_owner() == 1
		and game._play_actor() == active and not game._benny_followers.has(follower),
		"BN-Q8 the follower owns the choice while the real PLAY actor stays fixed: " + mode)
	check(controls.token(bridge, 1, benny.player_name).is_empty()
		and controls.token(bridge, 1, "取消").is_empty(),
		"BN-Q8 the lord is excluded and confirmed Spy cannot be cancelled: " + mode)
	var first = 1
	var second = 2
	if mode == "both_timeout":
		game._countdown_on_timeout.call()
	else:
		first = 3
		second = 2 if mode == "manual" else 1
		var first_pick = controls.token(bridge, 1, other.player_name)
		game._process(4.0)
		check(not first_pick.is_empty() and not bridge.submit(0, first_pick) and bridge.submit(1, first_pick)
			and not follower.spy_used and game._step_remaining == GameManager.STEP_SECONDS - 4.0,
			"BN-Q8 Benny cannot select targets and both picks share the countdown: " + mode)
		if mode == "manual":
			var second_pick = controls.token(bridge, 1, game.players[second].player_name)
			check(not second_pick.is_empty() and bridge.submit(1, second_pick), "BN-Q8 the follower confirms two valid targets")
		else:
			game._countdown_on_timeout.call()
	check(follower.spy_used and game.players[first].identity == roles[second]
		and game.players[second].identity == roles[first] and benny.identity == "主公",
		"BN-Q8 Spy swaps only the selected or system-filled pair: " + mode)
	check(bridge.input_owner() == active.seat_index and game._play_actor() == active and game._step_remaining == 17.0,
		"BN-Q8 the original actor and play clock resume: " + mode)
	game._benny_followers[follower] = benny
	check(bridge.snapshot(0).benny_strike.is_empty(), "BN-Q8 Spy cannot be ordered again after its limited use")
	bridge.game = null
	bridge.queue_free()
	game._game_over = true
	game.queue_free()
	await process_frame

func check_sunny_spy_skill_losses(fixture):
	for lost in ["拍片", "间谍", "贪污"]:
		var game: GameManager = fixture.fixture(self)
		var sunny: Player = game.players[0]
		var first: Player = game.players[1]
		var second: Player = game.players[2]
		var drawer: Player = game.players[3]
		sunny.general_name = "桑尼·斯派"
		game.game_mode = GameModes.CLASSIC
		sunny.identity = "主公"
		first.identity = "反贼"
		second.identity = "忠臣"
		drawer.identity = "内奸"
		game.players[4].identity = "反贼"
		sunny.hand.assign([null])
		first.hp = 3
		second.hp = 3
		var picked: Array[Player] = [first, second]
		check(game._benny_supported_skill_losses(sunny) == ["拍片", "间谍", "贪污"]
			and game._apply_benny_skill_loss(sunny, lost), "BN-Q5 Sunny can select one of three skills: " + lost)
		var filming = await game._execute_paipian(sunny, picked)
		check(filming == (0 if lost == "拍片" else 1)
			and sunny.hand_size() == (1 if lost == "拍片" else 0)
			and first.hp == (3 if lost == "拍片" else 4) and second.hp == first.hp,
			"BN-Q5 only Filming loss suppresses payment and healing: " + lost)
		check(game._execute_spy(sunny, picked) == (0 if lost == "间谍" else 1)
			and sunny.spy_used == (lost != "间谍") and first.identity == ("反贼" if lost == "间谍" else "忠臣"),
			"BN-Q5 only Spy loss suppresses identity exchange: " + lost)
		var offers = [0]
		game._corruption_choice_override = func(_actor,_batch,_stage,_valid):
			offers[0] += 1
			return -1
		var batch = game._draw_blank_cards(drawer, 2)
		check(await game._resolve_corruption_batch(batch) == 0 and offers[0] == (0 if lost == "贪污" else 1)
			and drawer.hand_size() == 2, "BN-Q5 only Corruption loss suppresses the extra draw prompt: " + lost)
		await fixture.dispose(self, game)

func check_follower_swap_order(fixture, mode: String):
	var game: GameManager = fixture.fixture(self, 1)
	var benny: Player = game.players[0]
	var max_player: Player = game.players[1]
	var second: Player = game.players[2]
	benny.general_name = "本尼·康绸尔"
	benny.benny_follower_enabled = true
	max_player.general_name = "麦克斯·欧尼斯特"
	max_player.hand.assign([null, null])
	game._hand_discard_override = Callable()
	var weapon = CardBase.create(CardData.CardSubType.LIANNU)
	var armor = CardBase.create(CardData.CardSubType.SILVER_LION)
	second.equip_card_to_slot("weapon", weapon)
	second.equip_card_to_slot("armor", armor)
	game._benny_followers[max_player] = benny
	game._restore_play_skill_buttons()
	game._start_play_countdown(17.0)
	var bridge = LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
	game.turn_manager.current_player_idx = second.seat_index
	check(not game._benny_strike_orders(benny).any(func(option): return option.get("skill") == "没用"),
		"BN-Q8 cannot order Max in another character's turn")
	game.turn_manager.current_player_idx = max_player.seat_index
	check(bridge.submit(0, bridge.snapshot(0).benny_strike)
		and bridge.submit(0, controls.token(bridge, 0, "令%s发动【没用】" % max_player.player_name))
		and bridge.input_owner() == max_player.seat_index and not game._benny_followers.has(max_player),
		"BN-Q8 the real Max PLAY actor owns the exchange choices")
	var first = second if mode == "partial_timeout" else max_player
	var recipient = benny if mode == "partial_timeout" else max_player
	var first_pick = controls.token(bridge, 1, first.player_name)
	game._process(4.0)
	check(not bridge.submit(0, first_pick) and bridge.submit(1, first_pick)
		and game._step_remaining == GameManager.STEP_SECONDS - 4.0,
		"BN-Q8 Max alone selects and shares the original choice timer: " + mode)
	if mode != "partial_timeout":
		check(bridge.submit(1, controls.token(bridge, 1, second.player_name)),
			"BN-Q8 Max can specify the second target")
	if mode == "two_pairs_timeout":
		check(bridge.submit(1, controls.token(bridge, 1, "武器")) and bridge.submit(1, controls.token(bridge, 1, "防具"))
			and not controls.token(bridge, 1, "完成交换（弃 2 张牌）").is_empty(),
			"BN-Q8 Max may leave two complete pairs pending confirmation")
	game._countdown_on_timeout.call()
	var pays_two = mode == "two_pairs_timeout"
	check(game._lanzhonghou_used and recipient.get_equipment_card("weapon") == weapon
		and (recipient.get_equipment_card("armor") == armor) == pays_two
		and max_player.hand_size() == (0 if pays_two else 1),
		"BN-Q8 timeout fills one pair or preserves both complete pairs and pays the matching cost: " + mode)
	check(bridge.input_owner() == max_player.seat_index and game._play_actor() == max_player
		and game._step_remaining == 17.0, "BN-Q8 Max's original play window resumes")
	bridge.game = null
	bridge.queue_free()
	await fixture.dispose(self, game)

func check_max_skill_losses(fixture):
	for lost in ["没用", "烂忠厚"]:
		var game: GameManager = fixture.fixture(self)
		var max_player: Player = game.players[0]
		var first: Player = game.players[1]
		var second: Player = game.players[2]
		max_player.general_name = "麦克斯·欧尼斯特"
		max_player.hand.assign([null, null])
		var weapon = CardBase.create(CardData.CardSubType.LIANNU)
		first.equip_card_to_slot("weapon", weapon)
		var zones = ["weapon", "done"]
		game._lanzhonghou_zone_override = func(): return zones.pop_front()
		check(game._benny_supported_skill_losses(max_player) == ["没用", "烂忠厚"]
			and game._apply_benny_skill_loss(max_player, lost), "BN-Q5 Max may lose either skill: " + lost)
		if lost == "没用":
			game._on_lanzhonghou_skill_clicked(max_player)
			check(not game._is_lanzhonghou_targeting, "BN-Q5 temporarily lost exchange cannot open its target picker")
		await game._run_lanzhonghou(first, second)
		var exchanged = lost != "没用"
		check(second.get_equipment_card("weapon") == (weapon if exchanged else null)
			and max_player.hand_size() == (1 if exchanged else 2), "BN-Q5 only exchange loss prevents equipment movement")
		var before = max_player.hand_size()
		game.turn_manager.current_phase = TurnManager.Phase.START
		var offers = [0]
		game._meiyong_override = func(): offers[0] += 1; return true
		game._meiyong_option_override = func(): return 1
		game._meiyong_target_override = func(): return first
		var donated = lost != "烂忠厚"
		check(await game._maybe_meiyong(max_player) == (1 if donated else 0)
			and offers[0] == (1 if donated else 0)
			and first.hand_size() == (2 if donated else 0) and max_player.hand_size() == before + (1 if donated else 0),
			"BN-Q5 only gift loss prevents the start prompt and draw")
		await fixture.dispose(self, game)

func check_jack_skill_losses(fixture):
	for lost in ["出头", "杠"]:
		var game: GameManager = fixture.fixture(self)
		var jack: Player = game.players[0]
		var attacker: Player = game.players[1]
		var target: Player = game.players[2]
		jack.general_name = "杰克·安格"
		jack.jack_angle_enabled = true
		jack.jack_prestige = 4
		jack.hand.assign([null])
		game._restore_play_skill_buttons()
		game._start_play_countdown(14.0)
		check(game._benny_supported_skill_losses(jack) == ["出头", "杠"]
			and game._apply_benny_skill_loss(jack, lost), "BN-Q5 Jack may lose only one optional skill: " + lost)
		var injury = DamageRecord.new(attacker, target, null, 1)
		injury.committed = true
		check(game._jack_speak_up_choices(jack, injury).is_empty() == (lost == "出头"),
			"BN-Q5 only Speak Up loss suppresses the retaliation choices: " + lost)
		check(game._can_start_jack_gang(jack) == (lost != "杠") and jack.jack_prestige == 4,
			"BN-Q5 only Gang loss suppresses its original entry: " + lost)
		if lost == "杠":
			jack.hand.clear()
			var asked = [false]
			var offer = func(): asked[0] = true; return false
			var response = await game._ask_basic_card_response_result(jack, CardData.CardSubType.DODGE, offer)
			check(response == GameManager.BasicResponseOutcome.DECLINED and not asked[0],
				"BN-Q5 a player without Dodge gets no placeholder prompt while Gang is absent")
		jack.jack_revenge_source_id = attacker.get_instance_id()
		var retaliation = DamageRecord.new(jack, attacker, null, 1)
		check(retaliation.amount_with_jack_revenge(1) == 2,
			"BN-Q5 locked Revenge doubles the matching damage while another skill is lost")
		await fixture.dispose(self, game)

func check_heinrich_skill_loss(fixture):
	var game: GameManager = fixture.fixture(self)
	var owner: Player = game.players[0]
	var target: Player = game.players[1]
	owner.general_name = "海因里希·迷因"
	owner.gender = target.gender
	owner.heinrich_homophobia_enabled = true
	owner.heinrich_meme_enabled = true
	owner.heinrich_meme_uses = 2
	game.turn_manager.use_card("aoe", owner.seat_index)
	game.turn_manager.use_card("aoe", owner.seat_index)
	check(game._can_use_attack_aoe(owner) and game._benny_supported_skill_losses(owner) == ["玩烂梗"]
		and game._apply_benny_skill_loss(owner, "玩烂梗"), "BN-Q5 only Meme is offered and its bonus limit starts available")
	var sub = CardData.CardSubType.STRIKE
	var action = game._record_card_action(owner, CardBase.create(sub))
	check(await game._before_heinrich_card_effect(action, sub) == 0 and owner.heinrich_meme_counter.count(sub) == 0
		and owner.heinrich_meme_uses == 2 and not game._can_use_attack_aoe(owner),
		"BN-Q5 loss pauses Meme counting and extra AOE use while preserving previous activation progress")
	game._complete_card_actions([action])
	check(game._heinrich_strike_choice_available(owner, target),
		"BN-Q5 the locked same-gender reaction remains eligible")
	game.turn_manager.turn_id += 1
	game._expire_benny_skill_losses(owner)
	var next_action = game._record_card_action(owner, CardBase.create(sub))
	check(await game._before_heinrich_card_effect(next_action, sub) == 0 and owner.heinrich_meme_counter.count(sub) == 1
		and game._can_use_attack_aoe(owner), "BN-Q6 Meme card counting and the additional AOE use resume")
	game._complete_card_actions([next_action])
	await fixture.dispose(self, game)

func check_suppressed_dragon_turn():
	var fixture = load("res://Test/i03_egg_cases.gd").new()
	var game: GameManager = fixture.fixture(self)
	game.lan_enabled = true
	var chris: Player = game.players[0]
	var anchor: Player = game.players[1]
	var dragon = load("res://Test/i03_summon_cases.gd").new().seed_dragon(game, chris)
	var id = game.unit_registry.id_for(dragon)
	var phases: Array = []
	var turns = game.turn_manager
	turns.phase_changed.disconnect(game._on_phase_changed)
	turns.phase_changed.connect(func(_old, phase, _seat):
		if turns.current_unit_id == id: phases.append(phase))
	turns.phase_changed.connect(game._on_phase_changed)
	game._medicine_choice_override = func(_p, _choices): return "cancel"
	chris.hand.clear()
	game.end_play_phase()
	check(game._play_actor() == dragon and game.fire_dragon_state.turn_count(id) == 1,
		"BN-Q5 an active Fire Dragon normally reaches its own PLAY")
	dragon.hand.clear()
	game.end_play_phase()
	check(game._play_actor() == anchor and game._benny_supported_skill_losses(chris) == ["偷药品", "火龙", "恶龙咆哮"]
		and game._apply_benny_skill_loss(chris, "火龙"), "BN-Q5 Chris can temporarily lose Fire Dragon during the next player's turn")
	var eggs = chris.fire_dragon_eggs
	for i in range(1, 5):
		game._play_actor().hand.clear()
		game.end_play_phase()
	check(game._play_actor() == chris and not game._can_play_egg(chris)
		and not game._roar_options(chris).is_empty(), "BN-Q5 egg healing pauses but Dragon Roar stays available")
	chris.hand.clear()
	phases.clear()
	game.end_play_phase()
	check(phases.has(TurnManager.Phase.JUDGE) and phases.has(TurnManager.Phase.DRAW)
		and phases.has(TurnManager.Phase.DISCARD) and not phases.has(TurnManager.Phase.PLAY),
		"BN-Q5 a suppressed dragon runs JUDGE, DRAW and DISCARD without entering PLAY")
	check(game._play_actor() == anchor and dragon.hand_size() == 1 and game.fire_dragon_state.turn_count(id) == 2
		and chris.fire_dragon_eggs == eggs and not game._benny_has_skill_loss(chris, "火龙"),
		"BN-Q5 missed second-turn egg is not granted and the normal next START restores the skill")
	for i in range(1, 5):
		game._play_actor().hand.clear()
		game.end_play_phase()
	chris.hand.clear()
	game.end_play_phase()
	check(game._play_actor() == dragon and game.fire_dragon_state.turn_count(id) == 3
		and chris.fire_dragon_eggs == eggs, "BN-Q5 restored dragon plays again without a catch-up egg")
	await fixture.dispose(self, game)

func check_simba_skill_losses(fixture):
	for lost in ["做好事", "急救"]:
		var game: GameManager = fixture.fixture(self)
		var simba: Player = game.players[0]
		var target: Player = game.players[1]
		simba.general_name = "辛巴·古德曼"
		simba.max_hp = 5
		simba.hp = 4
		simba.simba_good_deeds_enabled = true
		simba.simba_emergency_enabled = true
		target.hp = 4
		target.good_deed_marks = 1
		var choices = [0, 0]
		game._simba_deed_choice_override = func(_owner, candidates, reclaim, _valid):
			choices[1 if reclaim else 0] += 1
			return candidates.find(target)
		var emergency = [0]
		game._simba_emergency_choice_override = func(_owner, _target, _valid):
			emergency[0] += 1
			return 0
		check(game._benny_supported_skill_losses(simba) == ["做好事", "急救"]
			and game._apply_benny_skill_loss(simba, lost), "BN-Q5 only Simba's optional skills can be lost: " + lost)
		check(await game._perform_good_deed(simba) == (0 if lost == "做好事" else 1)
			and choices[0] == (0 if lost == "做好事" else 1), "BN-Q5 only Good Deed loss hides the active gift: " + lost)
		await game._deal_damage_result(game.players[2], target, 1, PHYSICAL)
		check(emergency[0] == (0 if lost == "急救" else 1) and target.hp == 4 and target.good_deed_marks == 2,
			"BN-Q5 a lost skill leaves old marks and the other skill works: " + lost)
		simba.hp = 0
		await game._try_reclaim_good_deeds(simba, func(): return true)
		check(choices[1] == (0 if lost == "做好事" else 1)
			and target.good_deed_marks == (2 if lost == "做好事" else 0)
			and simba.hp == (0 if lost == "做好事" else 2), "BN-Q5 only Good Deed loss prevents mark recovery: " + lost)
		await fixture.dispose(self, game)

func check_tony_match_dependency(fixture):
	var game: GameManager = fixture.fixture(self)
	var tony: Player = game.players[0]
	tony.general_name = "托尼·巴斯基得博"
	tony.tony_basketball_enabled = true
	tony.tony_match_enabled = true
	for body in game.players:
		body.gain_basketball_marks(1, true)
	check(game._can_use_basketball_match(tony) and game._benny_supported_skill_losses(tony) == ["篮球", "篮球比赛"]
		and game._apply_benny_skill_loss(tony, "篮球"), "BN-Q5 Basketball may be lost while Match normally has eligible participants")
	var round_before = tony.tony_match_round
	check(not game._can_use_basketball_match(tony) and await game._perform_basketball_match(tony) == 0
		and tony.tony_match_round == round_before and tony.basketball_marks == 1,
		"BN-Q5 Basketball loss blocks Match before payment or quota")
	var follower: Player = game.players[1]
	tony.hand.assign([null])
	check(await game._activate_tony_gain_basketball(tony) == 0
		and await game._activate_tony_give_basketball(tony, follower, 1) == 0
		and tony.hand_size() == 1 and tony.basketball_marks == 1,
		"BN-Q5 Basketball loss prevents its own gain and give costs")
	game.turn_manager.current_player_idx = follower.seat_index
	game.turn_manager.play_actor_idx = follower.seat_index
	check(not game._can_use_basketball_strike(follower) and await game._perform_basketball_strike(follower) == 0
		and follower.basketball_marks == 1 and follower.playing_basketball,
		"BN-Q5 existing marks and playing state survive, but cannot pay for a basketball strike")
	game.turn_manager.current_player_idx = tony.seat_index
	game.turn_manager.play_actor_idx = tony.seat_index
	game.turn_manager.turn_id += 1
	game._expire_benny_skill_losses(tony)
	check(game._can_use_basketball_match(tony) and game._apply_benny_skill_loss(tony, "篮球比赛")
		and not game._can_use_basketball_match(tony), "BN-Q5 recovery restores Match, which can also be lost on its own")
	game.turn_manager.current_player_idx = follower.seat_index
	game.turn_manager.play_actor_idx = follower.seat_index
	check(game._can_use_basketball_strike(follower) and follower.basketball_marks == 1 and follower.playing_basketball,
		"BN-Q5 the old state resumes after Basketball returns, even when Match is lost")
	await fixture.dispose(self, game)
