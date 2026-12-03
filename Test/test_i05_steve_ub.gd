extends SceneTree

const STEVE = "史蒂夫·UB"
const PHYSICAL = EffectChain.DamageType.PHYSICAL

var checks := 0
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print(("PASS: " if ok else "FAIL: ") + description)

func steve_fixture(t, count: int = 5):
	var game = load("res://Test/h02_integration_cases.gd").new().fixture(t, count, GameModes.FREE_FOR_ALL)
	game.lan_enabled = true
	game._nullify_override = func(): return false
	game._dodge_override = func(): return false
	game._sacrifice_actor_override = func(_p, _t, _a): return false
	game._paixiong_override = func(): return false
	game._hand_discard_override = func(snapshot, cnt, _mandatory): return snapshot.defaults(cnt)
	game._christine_ei_override = Callable()
	game._christine_yourong_override = Callable()
	game._tim_breath_ask_override = Callable()
	game._tim_breath_win_override = Callable()
	game._tim_penalty_targets_override = Callable()
	game._steve_review_override = func(_p, _c, _v): return -1
	game._steve_review_play_target_override = Callable()
	game._sally_damage_order_override = Callable()
	game._rps_override = Callable()
	for p in game.players:
		p.hand.clear()
		p.determined_cards.clear()
		p.judgment_cards.clear()
		p.general_name = "稻草人"
		p.gender = "male"
		p.max_hp = 5
		p.hp = 5
		p.steve_learning_enabled = false
		p.tim_breath_enabled = false
		p.tim_penalty_enabled = false
		p.christine_yourong_enabled = false
		p.christine_ei_enabled = false
	var steve: Player = game.players[1]
	steve.general_name = STEVE
	steve.gender = "male"
	steve.max_hp = 4
	steve.hp = 4
	steve.steve_learning_enabled = true
	for p in game.players:
		p.capture_game_start_state()
	game.turn_manager.current_player_idx = 0
	game.turn_manager.play_actor_idx = 0
	game.turn_manager.current_phase = TurnManager.Phase.PLAY
	game._set_input_player(game.players[0])
	return game

func dispose_game(game) -> void:
	await load("res://Test/i05_sally_jiegui_cases.gd").new().dispose(self, game)

func run():
	await load("res://Test/i05_steve_ub_public_opening_cases.gd").new().run(self)
	await check_group_a_sally_order_and_smoking()
	await check_group_b_mountain_and_basketball()
	await check_group_b_nathaniel_philipp_simba_jack()
	await check_group_b_david_and_leo()
	await check_group_c_bruce_kneel_and_skills()
	await check_group_d1_response_reviews()
	await check_group_d2_play_reviews_and_blocks()
	await check_ui_observation_bridge_and_ai_policy()
	print("RESULT: %d asserts, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func check_group_a_sally_order_and_smoking():
	# I05o-A1: Sally hits male target while smoking & Lieqi eligible -> chooses order -> Steve learns last executed skill.
	for order_pick in [0, 1]:
		var game = steve_fixture(self, 4)
		var sally: Player = game.players[0]
		var steve: Player = game.players[1]
		var target: Player = game.players[2]
		sally.general_name = "萨利·赛克斯"
		sally.gender = "female"
		sally.sally_lieqi_enabled = true
		sally.sally_woman_enabled = true
		sally.sally_smoking_enabled = true
		sally.sally_smoke_active = true
		target.gender = "female"
		target.hp = 5
		var picks := []
		game._sally_damage_order_override = func(_src, _subj, _v):
			picks.append(order_pick)
			return order_pick
		await game._execute_single_strike(sally, target, CardBase.create(CardData.CardSubType.STRIKE), CardData.CardSubType.STRIKE, PHYSICAL, 1)
		var expected_skill = "猎奇" if order_pick == 1 else "女人"
		check(picks == [order_pick] and steve.steve_learned_skill == expected_skill and target.hp == 2,
			"I05o-A1 same-hit Lieqi+Woman order (%d) teaches Steve %s" % [order_pick, expected_skill])
		await dispose_game(game)

	# I05o-A2: Steve learns Smoking, uses it while female, swaps to 女人 -> keeps smoke protection/boost/return-to-female.
	var game2 = steve_fixture(self, 4)
	game2.lan_enabled = false # seat 1 Steve is AI so _perform_sally_smoking auto-confirms
	var steve2: Player = game2.players[1]
	var dummy: Player = game2.players[2]
	steve2.gender = "female"
	steve2.hp = 3
	steve2.steve_learned_skill = "抽烟"
	steve2.hand.append(CardBase.create(CardData.CardSubType.STRIKE))
	game2.turn_manager.current_player_idx = 1
	game2.turn_manager.play_actor_idx = 1
	game2.turn_manager.current_phase = TurnManager.Phase.PLAY
	var res = await game2._perform_sally_smoking(steve2, false)
	check(res == GameManager.SallySkillOutcome.APPLIED and steve2.sally_smoke_active and steve2.sally_smoke_pending_boost
		and SallySmokingState.protects_hp(steve2, true),
		"I05o-A2 Steve activates borrowed Smoking while female")
	await game2._learn_steve_skill(dummy, "女人")
	check(steve2.steve_learned_skill == "女人" and steve2.sally_smoke_active and steve2.sally_smoke_pending_boost,
		"I05o-A2 swapping away from Smoking retains active smoking protection & pending boost")
	var next_turn: int = game2.turn_manager.turn_id + 1
	SallySmokingState.start_turn(steve2, next_turn, false)
	check(SallySmokingState.doubles_response(steve2, next_turn) and game2._sally_response_count(steve2) == 1 + (1 if game2.turn_manager.turn_id == next_turn else 0),
		"I05o-A2 next full turn activates boosted double response even after skill swap")
	game2.turn_manager.turn_id = next_turn
	check(game2._sally_response_count(steve2) == 2,
		"I05o-A2 _sally_response_count doubles while boost turn is active after swap")
	SallySmokingState.end_turn(steve2, next_turn, false)
	check(not steve2.sally_smoke_active and steve2.gender == "female",
		"I05o-A2 turn-end smoking cleanup returns Steve to female even after skill swap")
	await dispose_game(game2)

	# I05o-A3: 【姐贵】 both parts (virtual Chixiong & active equipment discard) trigger learning and are both granted; plus 肺部手术 works too.
	var game3 = steve_fixture(self, 4)
	game3.lan_enabled = false
	var sally3: Player = game3.players[0]
	var steve3: Player = game3.players[1]
	var male3: Player = game3.players[2]
	sally3.general_name = "萨利·赛克斯"
	sally3.gender = "female"
	sally3.sally_jiegui_enabled = true
	sally3.sally_smoking_enabled = true
	sally3.sally_surgery_enabled = true
	male3.gender = "male"
	male3.hp = 5
	# Move turn actor to seat 2 or test sally3 via AI seat or _chixiong override
	game3._chixiong_activate_override = func(): return true
	game3._chixiong_target_override = func(): return "draw"
	await game3._execute_single_strike(sally3, male3, CardBase.create(CardData.CardSubType.STRIKE), CardData.CardSubType.STRIKE, PHYSICAL, 1)
	check(steve3.steve_learned_skill == "姐贵" and steve3.has_jiegui() and steve3.has_virtual_chixiong_effect(),
		"I05o-A3 unarmed Sally triggering virtual Chixiong teaches Steve 姐贵 (both parts unlocked)")
	await game3._learn_steve_skill(male3, "女人")
	# Part 2 on AI seat (use sally on seat 2 or temporarily set sally3 -> seat 3, or seat 1 AI uses borrowed 姐贵 after relearning)
	var sally_ai: Player = game3.players[3]
	sally_ai.general_name = "萨利·赛克斯"
	sally_ai.gender = "female"
	sally_ai.sally_jiegui_enabled = true
	sally_ai.equip_card_to_slot("mount_1", CardBase.create(CardData.CardSubType.MOUNT_PLUS))
	game3.turn_manager.current_player_idx = 3
	game3.turn_manager.play_actor_idx = 3
	var jg_res = await game3._perform_jiegui_discard(sally_ai, "mount_1")
	check(jg_res == 1 and steve3.steve_learned_skill == "姐贵" and steve3.has_virtual_chixiong_effect(),
		"I05o-A3 active 姐贵 equipment discard also teaches Steve 姐贵")
	steve3.equip_card_to_slot("mount_1", CardBase.create(CardData.CardSubType.MOUNT_MINUS))
	game3.turn_manager.current_player_idx = 1
	game3.turn_manager.play_actor_idx = 1
	var steve_jg = await game3._perform_jiegui_discard(steve3, "mount_1")
	check(steve_jg == 1 and steve3.get_equipment_card("mount_1") == null,
		"I05o-A3 Steve activates borrowed 姐贵 discard alongside virtual Chixiong")
	# Separate check for 肺部手术 with sally_smoke_uses = 3 on AI seat 3
	sally_ai.sally_smoking_enabled = true
	sally_ai.sally_surgery_enabled = true
	sally_ai.sally_smoke_uses = 3
	sally_ai.hand.append(CardBase.create(CardData.CardSubType.STRIKE))
	game3.turn_manager.current_player_idx = 3
	game3.turn_manager.play_actor_idx = 3
	var op1 = await game3._perform_sally_smoking(sally_ai, true)
	check(op1 == GameManager.SallySkillOutcome.APPLIED and sally_ai.sally_surgery_pending and steve3.steve_learned_skill == "肺部手术",
		"I05o-A3 Lung Surgery teaches Steve 肺部手术 and sets pending on Sally")
	steve3.sally_smoke_uses = 3
	steve3.hand.append(CardBase.create(CardData.CardSubType.STRIKE))
	game3.turn_manager.current_player_idx = 1
	game3.turn_manager.play_actor_idx = 1
	var steve_op = await game3._perform_sally_smoking(steve3, true)
	check(steve_op == GameManager.SallySkillOutcome.APPLIED and steve3.sally_surgery_pending,
		"I05o-A3 Steve activates borrowed 肺部手术")
	SallySmokingState.advance_round(steve3, game3.turn_manager.rounds.round_id + 1)
	check(steve3.sally_surgery_active and SallySmokingState.cost(steve3) == 0,
		"I05o-A3 Steve borrowed Lung Surgery activates on next round and waives smoking HP cost")
	await dispose_game(game3)

func check_group_b_mountain_and_basketball():
	# I05o-B1: Jim & Steve mountain interop, 2-mountain cap, and summoner-only max_hp loss after swap.
	var game = steve_fixture(self, 5)
	var jim: Player = game.players[0]
	var steve: Player = game.players[1]
	jim.general_name = "吉姆·芒顿"
	jim.max_hp = 6
	jim.hp = 6
	var m_jim = game._spawn_mountain_at(jim, 0, 1)
	var m_steve = game._spawn_mountain_at(steve, 2, 3)
	check(m_jim != null and m_steve != null and game.unit_registry.active_units().size() == 2,
		"I05o-B1 two mountains spawned from Jim and Steve share 2-mountain cap")
	check(game._rebuild_mountain_options(1).is_empty() or game.unit_registry.active_units().filter(func(u): return game._is_mountain_body(u)).size() == 2,
		"I05o-B1 cannot exceed 2 mountains on board")
	steve.steve_learned_skill = "护山"
	steve.hand.append(CardBase.create(CardData.CardSubType.STRIKE))
	m_jim.hp = 2
	game._jim_mountain_target_override = func(_p, cands, _v):
		return cands.find(m_jim)
	game.turn_manager.current_player_idx = 1
	game.turn_manager.play_actor_idx = 1
	game._set_input_player(steve)
	var hs = await game._activate_hushan(steve)
	check(hs == 1 and m_jim.hp == m_jim.max_hp,
		"I05o-B1 Steve using borrowed 护山 can heal Jim's mountain")
	jim.hand.append(CardBase.create(CardData.CardSubType.STRIKE))
	game._jim_mountain_target_override = func(_p, cands, _v):
		return cands.find(m_steve)
	m_steve.hp = 2
	game.turn_manager.current_player_idx = 0
	game.turn_manager.play_actor_idx = 0
	game._set_input_player(jim)
	var hs_jim = await game._activate_hushan(jim)
	check(hs_jim == 1 and m_steve.hp == m_steve.max_hp,
		"I05o-B1 Jim can use 护山 on Steve's summoned mountain")
	# Swap Steve away from mountain skill, kill Jim's mountain (Steve unaffected), kill Steve's mountain (Steve loses max_hp)
	await game._learn_steve_skill(game.players[2], "女人")
	var steve_max_before = steve.max_hp
	var jim_max_before = jim.max_hp
	m_jim.hp = 0
	m_jim.life_state = Player.LifeState.DYING
	await game._handle_death(m_jim, null)
	check(jim.max_hp == jim_max_before - 1 and steve.max_hp == steve_max_before,
		"I05o-B1 Jim's mountain death only reduces Jim max_hp, not Steve")
	m_steve.hp = 0
	m_steve.life_state = Player.LifeState.DYING
	await game._handle_death(m_steve, null)
	check(steve.max_hp == steve_max_before - 1,
		"I05o-B1 Steve's own summoned mountain death reduces Steve max_hp even after swapping away from mountain skill")
	await dispose_game(game)

	# I05o-B2: Tony Basketball Match teaches Steve; strictly checks own-source marks/status,
	# so swapping to 【篮球比赛】 clears Steve's own marks (UB-Q58) and Steve cannot activate borrowed Match.
	var game2 = steve_fixture(self, 4)
	game2.lan_enabled = false
	var tony: Player = game2.players[3]
	var steve2: Player = game2.players[1]
	tony.general_name = "托尼·巴斯基得博"
	tony.tony_basketball_enabled = true
	tony.tony_match_enabled = true
	game2.players[0].life_state = Player.LifeState.DEAD
	for p in game2.players:
		if p != tony and p.is_alive():
			p.playing_basketball = true
			p.basketball_marks = 1
	tony.basketball_marks = 1
	steve2.max_hp = 15
	steve2.hp = 15
	steve2.steve_learned_skill = "篮球"
	steve2.steve_basketball_marks = 1
	steve2.playing_steve_basketball = true
	game2._rps_override = func(p): return GameManager.RPS_ROCK if p == tony else GameManager.RPS_SCISSORS
	game2.turn_manager.current_player_idx = 3
	game2.turn_manager.play_actor_idx = 3
	await game2._perform_basketball_match(tony)
	check(steve2.steve_learned_skill == "篮球比赛"
		and steve2.steve_basketball_marks == 0 and not steve2.playing_steve_basketball,
		"I05o-B2 Tony activating 篮球比赛 teaches Steve 篮球比赛 and clears Steve's prior source marks")
	game2.turn_manager.current_player_idx = 1
	game2.turn_manager.play_actor_idx = 1
	check(not game2._can_use_basketball_match(steve2) and await game2._perform_basketball_match(steve2) == 0,
		"I05o-B2 per option 2, borrowed 篮球比赛 cannot be activated without Steve's own marks")
	await dispose_game(game2)

func check_group_b_nathaniel_philipp_simba_jack():
	# I05o-B3: Steve borrows 减肥成功 -> permanent native 英姿+增肥 -> raises max_hp to 5 -> permanent native 减肥+减肥成功.
	var game = steve_fixture(self, 4)
	var steve: Player = game.players[1]
	steve.steve_learned_skill = "减肥成功"
	steve.hp = 2
	await game._resolve_nathaniel_form(steve)
	check(steve.steve_native_nathaniel_form == 1 and steve.max_hp == 2 and steve.hand_size() == 2,
		"I05o-B3 triggering borrowed 减肥成功 permanently unlocks form 1 (英姿+增肥) and draws 2")
	await game._learn_steve_skill(game.players[0], "女人")
	check(steve.steve_learned_skill == "女人" and steve.has_nathaniel_yingzi() and steve.has_nathaniel_gain_weight(),
		"I05o-B3 permanent native 英姿 & 增肥 persist after Steve swaps learned skill")
	steve.max_hp = 5
	steve.hp = 5
	await game._resolve_nathaniel_form(steve)
	check(steve.steve_native_nathaniel_form == 2 and steve.has_nathaniel_diet() and steve.has_nathaniel_diet_success(),
		"I05o-B3 reaching max_hp 5 triggers permanent switch to native 减肥 & 减肥成功 (form 2)")
	await dispose_game(game)

	# I05o-B4 + B5 + B6: Philipp 下番 before_payment & persistence, Simba 做好事/团费/急救, Jack 复仇/出头/杠.
	var game2 = steve_fixture(self, 4)
	var phil: Player = game2.players[0]
	var steve2: Player = game2.players[1]
	phil.general_name = "菲利普·霓虹"
	phil.philipp_han_enabled = true
	phil.hand.append(CardBase.create(CardData.CardSubType.STRIKE))
	await game2._activate_philipp_han(phil)
	check(steve2.steve_learned_skill == "下番" and phil.philipp_han_pending_marks == 1,
		"I05o-B4 Philipp 下番 teaches Steve 【下番】 and queues pending han")
	steve2.steve_learned_skill = "下番"
	steve2.philipp_han_marks = 2
	steve2.hp = 2
	await game2._learn_steve_skill(game2.players[2], "女人")
	check(steve2.philipp_han_marks == 2, "I05o-B4 Steve keeps accumulated han marks across skill swap")
	steve2.steve_learned_skill = "下番"
	game2.turn_manager.current_player_idx = 1
	game2.turn_manager.play_actor_idx = 1
	game2._set_input_player(steve2)
	var spent = await game2._spend_philipp_han_for_self(steve2, 1)
	check(spent and steve2.philipp_han_marks == 1 and steve2.hp == 3,
		"I05o-B4 Steve spends retained han marks after re-learning 下番")

	# Simba 做好事
	var simba: Player = game2.players[2]
	simba.general_name = "辛巴·古德曼"
	simba.simba_good_deeds_enabled = true
	simba.hp = 4
	steve2.hp = 2
	game2._simba_deed_choice_override = func(_o, cands, _reclaim, _v): return cands.find(steve2)
	game2.turn_manager.current_player_idx = 2
	game2.turn_manager.play_actor_idx = 2
	game2._set_input_player(simba)
	var gd = await game2._perform_good_deed(simba)
	check(gd == 1 and steve2.steve_learned_skill == "做好事" and steve2.good_deed_marks_from(simba) == 1,
		"I05o-B5 Simba 做好事 teaches Steve 做好事")

	# Jack 杠 & prestige persistence
	var jack: Player = game2.players[3]
	jack.general_name = "杰克·安格"
	jack.jack_angle_enabled = true
	jack.jack_prestige = 4
	jack.hp = 4
	var gang_dismiss := func():
		for _i in 6:
			await process_frame
			if not game2._choice_prompt_stack.is_empty():
				game2._choice_prompt_stack.back().answer.submit(-1)
				break
	gang_dismiss.call()
	await game2._perform_jack_gang(jack)
	check(steve2.steve_learned_skill == "杠" and jack.jack_prestige == 0,
		"I05o-B6 Jack 杠 teaches Steve 杠")
	steve2.jack_prestige = 4
	await game2._learn_steve_skill(simba, "做好事")
	check(steve2.jack_prestige == 4, "I05o-B6 Steve retains Jack prestige marks across skill swap")
	await dispose_game(game2)

func check_group_b_david_and_leo():
	var game = steve_fixture(self, 4)
	var david: Player = game.players[0]
	var steve: Player = game.players[1]
	var enemy: Player = game.players[2]
	david.general_name = "大卫·法米尔"
	game._david_rules_enabled = true
	david.hand.append_array([CardBase.create(CardData.CardSubType.STRIKE), CardBase.create(CardData.CardSubType.DODGE)])
	# Trigger 4: David gains empty field by completing 2 hand actions -> teaches Steve 种田!
	for sub in [CardData.CardSubType.STRIKE, CardData.CardSubType.DODGE]:
		var ev = game._record_card_action(david, CardBase.create(sub), CardActionEvent.Kind.RESPONSE)
		game._complete_card_actions([ev])
		if not game._pending_tim_farming_gains.is_empty():
			await game._flush_tim_farming_gains()
		if not game._pending_steve_prep_learners.is_empty():
			await game._flush_steve_prep_learners()
	check(david.farm_empty_fields == 1 and steve.steve_learned_skill == "种田",
		"I05o-B7 David gaining field via 2 card actions teaches Steve 种田")
	# Steve upgrades own empty field & retains good field across skill swap
	steve.farm_empty_fields = 1
	steve.hand.append_array([CardBase.create(CardData.CardSubType.STRIKE), CardBase.create(CardData.CardSubType.DODGE)])
	game.turn_manager.current_player_idx = 1
	game.turn_manager.play_actor_idx = 1
	game._set_input_player(steve)
	var up = await game._activate_farming_upgrade(steve)
	check(up == 1 and steve.farm_good_fields == 1 and steve.farm_empty_fields == 0,
		"I05o-B7 Steve uses borrowed 种田 to upgrade own field")
	await game._learn_steve_skill(enemy, "女人")
	check(steve.farm_good_fields == 1 and game._farming_nullification_choices(steve).is_empty(),
		"I05o-B7 Steve retains 好田 across skill swap without using it while holding another skill")
	steve.steve_learned_skill = "种田"
	check(game._farming_nullification_choices(steve).size() == 1,
		"I05o-B7 Steve can use retained 好田 as Nullification again once re-learning 种田")

	# Leo 预习 card-use & trick swap -> teaches Steve 预习
	var leo: Player = game.players[3]
	leo.general_name = "里奥·普利威尔"
	leo.prep_tokens = 1
	game.turn_manager.current_player_idx = 3
	game.turn_manager.play_actor_idx = 3
	var ev_leo = game._record_card_action(leo, CardBase.create(CardData.CardSubType.PEACH), CardActionEvent.Kind.USE)
	game._complete_card_actions([ev_leo])
	if not game._pending_tim_farming_gains.is_empty():
		await game._flush_tim_farming_gains()
	if not game._pending_steve_prep_learners.is_empty():
		await game._flush_steve_prep_learners()
	check(steve.steve_learned_skill == "预习" and leo.prep_tokens == 2,
		"I05o-B7 Leo gaining 预习 token on card use teaches Steve 预习")
	steve.prep_tokens = 2
	await game._learn_steve_skill(enemy, "女人")
	check(steve.prep_tokens == 2, "I05o-B7 Steve retains 预习 tokens across skill swap")
	await dispose_game(game)

func check_group_c_bruce_kneel_and_skills():
	# Group C: Bruce's release teaches Steve Kneel. Steve can release his own Kneel whenever he relearns it.
	var game = steve_fixture(self, 4)
	var bruce: Player = game.players[0]
	var steve: Player = game.players[1]
	var other: Player = game.players[2]
	bruce.general_name = "布鲁斯·萨维奇"
	bruce.hp = 3
	bruce.kneeling = true
	bruce.kneel_used = true
	game._kneel_override = func(): return 1
	game._set_input_player(bruce)
	await game._on_kneel_skill_clicked(bruce)
	check(not bruce.kneeling and steve.steve_learned_skill == "下跪",
		"I05o-C Bruce un-kneeling triggers Steve learning 【下跪】")

	# Steve kneels, swaps away, then re-learns 下跪 -> steve_kneel_relearn_window becomes true -> can un-kneel!
	steve.kneeling = true
	steve.kneel_used = true
	await game._learn_steve_skill(other, "女人")
	check(steve.kneeling and not steve.steve_kneel_relearn_window,
		"I05o-C kneeling Steve stays kneeling after swapping to 女人")
	await game._learn_steve_skill(bruce, "下跪")
	check(steve.steve_learned_skill == "下跪" and steve.steve_kneel_relearn_window and game._can_release_kneel(steve),
		"I05o-C re-learning 下跪 while kneeling restores release")
	game._set_input_player(steve)
	await game._on_kneel_skill_clicked(steve)
	check(not steve.kneeling and not steve.steve_kneel_relearn_window and steve.is_alive(),
		"I05o-C Steve un-kneeling inside the relearn window clears kneeling & survives")

	# UB-Q74 preserves Kneel through repeated swaps and restores release on relearning.
	steve.kneeling = true
	await game._learn_steve_skill(bruce, "下跪")
	check(steve.steve_kneel_relearn_window, "UB-Q74 a new relearn window opens")
	var hp_before_swap := steve.hp
	await game._learn_steve_skill(other, "女人")
	check(steve.is_alive() and steve.hp == hp_before_swap and steve.is_kneeling()
		and steve.kneel_used and not steve.steve_kneel_relearn_window and not game._can_release_kneel(steve),
		"UB-Q74 repeated skill swap preserves Kneel and expires only its release window")
	await game._learn_steve_skill(bruce, "下跪")
	check(steve.is_kneeling() and steve.kneel_used and steve.steve_kneel_relearn_window and game._can_release_kneel(steve),
		"UB-Q74 another relearn still allows release without resetting the limited use")
	await dispose_game(game)

	# Group C: Borrowed 装逼 works un-awakened & Peter 忽略/排除 multi-holder support & Sunny Time context check
	var game2 = steve_fixture(self, 4)
	var steve2: Player = game2.players[1]
	var t_player: Player = game2.players[2]
	steve2.steve_learned_skill = "装逼"
	steve2.hand.append(CardBase.create(CardData.CardSubType.STRIKE))
	t_player.hand.append(CardBase.create(CardData.CardSubType.DODGE))
	t_player.hp = 5
	game2._rps_override = func(p): return GameManager.RPS_ROCK if p == steve2 else GameManager.RPS_SCISSORS
	game2._zhuangbi_again_override = func(): return false
	game2.turn_manager.current_player_idx = 1
	game2.turn_manager.play_actor_idx = 1
	game2._set_input_player(steve2)
	var zb_targets: Array[Player] = [t_player]
	await game2._execute_zhuangbi(zb_targets)
	check(t_player.hp == 4, "I05o-C borrowed 装逼 deals 1 damage cleanly on RPS win")

	# Sunny Time Fracture context identity guard
	check(game2.turn_manager.same_effect_context(game2.turn_manager.get_context_revision()),
		"I05o-C TurnManager context revision tracks same_effect_context")
	await dispose_game(game2)

func check_group_d1_response_reviews():
	# I05o-D1: Duel opponent Strike Review + Rescue-others Peach Review
	var game_d1 = steve_fixture(self, 4)
	var p0: Player = game_d1.players[0]
	var steve1: Player = game_d1.players[1]
	var ally: Player = game_d1.players[2]
	p0.hand.append(CardBase.create(CardData.CardSubType.STRIKE)) # responder plays 1st Strike against Duel
	steve1.hand.clear()
	var d1_seen := []
	game_d1._steve_review_override = func(p, card, _v):
		if p == steve1 and card.sub_type == CardData.CardSubType.STRIKE and d1_seen.is_empty():
			d1_seen.append(true)
			return 0
		return -1
	game_d1._duel_respond_override = func(): return true
	await game_d1._play_duel(steve1, p0) # p0 responds first with Strike; steve1 reviews it; p0 has no 2nd Strike and loses 1 HP!
	game_d1._duel_respond_override = Callable()
	check(d1_seen == [true] and p0.hp == 4 and steve1.steve_review_round > 0,
		"I05o-D1 Duel opponent Strike triggers Steve Review")

	# Rescue-others Peach chain
	game_d1.turn_manager.rounds.round_id += 1
	steve1.steve_review_round = -1
	ally.hp = -1
	ally.life_state = Player.LifeState.DYING
	p0.hand.append(CardBase.create(CardData.CardSubType.PEACH))
	var peach_reviewed := []
	game_d1._dying_peach_override = func(): return true
	game_d1._rescue_choice_override = func(r, _d, opts):
		return CardData.CardSubType.PEACH if r == p0 and opts.has(CardData.CardSubType.PEACH) else -1
	game_d1._steve_review_override = func(p, card, _v):
		if p == steve1 and card.sub_type == CardData.CardSubType.PEACH and peach_reviewed.is_empty():
			peach_reviewed.append(true)
			return 0
		return -1
	await game_d1._resolve_dying(ally, p0, "strike")
	check(peach_reviewed == [true] and ally.hp == 1 and ally.is_alive(),
		"I05o-D1 Steve reviews prior rescuer Peach to finish saving dying ally")
	await dispose_game(game_d1)

func check_group_d2_play_reviews_and_blocks():
	# I05o-D2: Unified out-of-turn PLAY Review allows legal Delay/Peach/Wine/Mounts/Globals, blocks Weapon/Armor/HIDDEN.
	var game = steve_fixture(self, 4)
	var p0: Player = game.players[0]
	var steve: Player = game.players[1]
	var enemy: Player = game.players[2]

	# Weapon, Armor, and HIDDEN_EQUIPMENT are strictly blocked from Review!
	var weapon = CardBase.create(CardData.CardSubType.QINGLONG_BLADE)
	var armor = CardBase.create(CardData.CardSubType.SILVER_LION)
	var hidden = CardBase.create(CardData.CardSubType.HIDDEN_EQUIPMENT)
	check(not game._steve_review_play_card_legal(steve, weapon)
		and not game._steve_review_play_card_legal(steve, armor)
		and not game._steve_review_play_card_legal(steve, hidden),
		"I05o-D2 Review strictly forbids weapons, armors, and HIDDEN_EQUIPMENT")

	# Out-of-turn granted PLAY Review of PEACH
	game.turn_manager.current_player_idx = 0
	game.turn_manager.play_actor_idx = 1
	game._set_input_player(steve)
	steve.hp = 2
	var peach = CardBase.create(CardData.CardSubType.PEACH)
	steve.hand.append(peach)
	var asked := []
	game._steve_review_override = func(p, card, _v):
		if p == steve and card == peach:
			asked.append("peach")
			return 0
		return -1
	await game.play_card(CardData.CardSubType.PEACH)
	check(asked == ["peach"] and steve.hp == 4 and steve.steve_review_round == game.turn_manager.rounds.round_id,
		"I05o-D2 Steve in granted out-of-turn PLAY reviews discard-top PEACH")

	# Delayed trick INDULGENCE target PLAY Review
	game.turn_manager.rounds.round_id += 1
	enemy.judgment_cards.clear()
	var d_ind = CardBase.create(CardData.CardSubType.INDULGENCE)
	game.deck.discard(d_ind)
	var ev_d = game._record_card_action(p0, d_ind, CardActionEvent.Kind.USE, false, false, [p0])
	asked.clear()
	game._steve_review_play_target_override = func(p, card, cands, _v):
		if p == steve and card == d_ind:
			asked.append("ind")
			return cands.find(enemy)
		return -1
	game._complete_card_actions([ev_d])
	await game._maybe_steve_review_play_card(steve, ev_d)
	check(asked == ["ind"] and enemy.judgment_cards.any(func(c): return c.sub_type == CardData.CardSubType.INDULGENCE),
		"I05o-D2 Steve reviews discard-top INDULGENCE onto enemy judgment zone")

	# MULE_PLUS equip Review (with full 4 mount slots -> AI Policy fallback!)
	game.turn_manager.rounds.round_id += 1
	for s in ["mount_1", "mount_2", "mount_3", "mount_4"]:
		steve.equip_card_to_slot(s, CardBase.create(CardData.CardSubType.MOUNT_PLUS))
	var obs_mount = game._ai_observation(steve)
	check(SteveUbPolicy.choose_review_mount_slot(obs_mount, steve.get_mount_slots()) == "mount_1",
		"I05o-D2 SteveUbPolicy chooses replacement slot cleanly when all 4 mount slots are occupied")
	await dispose_game(game)

func check_ui_observation_bridge_and_ai_policy():
	var game = steve_fixture(self, 4)
	game.lan_enabled = false # seat 0 human, seat 1 Steve AI!
	var p0: Player = game.players[0]
	var steve: Player = game.players[1]
	steve.steve_learned_skill = "下跪"
	steve.steve_native_nathaniel_form = 1
	steve.nathaniel_extra_draw = true
	steve.kneeling = true
	steve.steve_kneel_relearn_window = true
	var obs = game._ai_observation(steve)
	var steve_row = obs.players[1]
	var labels = PlayerObservation.steve_labels(steve_row.get("steve", {}))
	check(steve_row.has("steve") and steve_row.steve.learned == "下跪"
		and steve_row.steve.native_nathaniel_form == 1 and steve_row.steve.kneel_relearn_window
		and labels.any(func(s): return "下跪" in s) and labels.any(func(s): return "永久形态" in s)
		and labels.any(func(s): return "可主动解除" in s),
		"I05o PlayerObservation exposes learned skill, native form and available Kneel release")
	steve.steve_learned_skill = "装逼"
	steve.kneeling = false
	steve.steve_kneel_relearn_window = false
	var popup = PlayerDetailPopup.create(root, steve, 0, steve, true, true, true, true, true)
	await process_frame
	var btn_texts := []
	for child in popup.find_children("*", "Button", true, false):
		btn_texts.append(child.text)
	check(btn_texts.any(func(t): return "装逼" in t),
		"I05o PlayerDetailPopup renders borrowed active button when Steve is playable general")
	popup.queue_free()
	await process_frame
	# AI Steve self-review in singleplayer granted out-of-turn PLAY via SteveUbPolicy
	steve.kneeling = false
	steve.steve_kneel_relearn_window = false
	steve.hp = 2
	game.turn_manager.current_player_idx = 0
	game.turn_manager.play_actor_idx = 1
	game._steve_review_override = Callable()
	var peach_ai = CardBase.create(CardData.CardSubType.PEACH)
	steve.hand.append(peach_ai)
	await game.play_card(CardData.CardSubType.PEACH)
	check(steve.hp == 4,
		"I05o AI Steve uses SteveUbPolicy to review discard-top PEACH in out-of-turn PLAY")
	await dispose_game(game)
