extends SceneTree

const TIM = "蒂姆·斯哈"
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

func tim_fixture(t, count: int = 5):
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
	game._rps_override = Callable()
	for p in game.players:
		p.hand.clear()
		p.determined_cards.clear()
		p.judgment_cards.clear()
		p.general_name = "稻草人"
		p.gender = "male"
		p.max_hp = 5
		p.hp = 5
		p.tim_breath_enabled = false
		p.tim_penalty_enabled = false
		p.tim_equip_nullified = false
		p.christine_yourong_enabled = false
		p.christine_ei_enabled = false
	var tim: Player = game.players[1]
	tim.general_name = TIM
	tim.gender = "male"
	tim.max_hp = 4
	tim.hp = 4
	tim.tim_breath_enabled = true
	tim.tim_penalty_enabled = true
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
	await load("res://Test/i05_tim_public_opening_cases.gd").new().run(self)
	await check_breath_scope_and_ei_order()
	await check_steve_learning_at_skill_commit()
	await check_steve_breath_after_tim()
	await check_steve_breath_before_native_swap()
	await check_steve_woman_before_payment()
	await check_steve_sao_loss_during_equipment_swap()
	await check_steve_borrowed_swap()
	await check_steve_borrowed_gift(true)
	await check_steve_borrowed_gift(false)
	await check_steve_borrowed_judge_and_play_gifts()
	await check_steve_yourong_debt(false)
	await check_steve_yourong_debt(true)
	await check_steve_yourong_before_interception()
	await check_steve_summon_confirmation_before_interception()
	await check_steve_learns_from_basketball_strike()
	await check_steve_basketball_survives_tony()
	await check_basketball_source_choice()
	await check_inactive_steve_basketball_source()
	await check_phase_dive_teaches_steve_before_interception()
	await check_steve_phase_dive_after_breath()
	await check_steve_phase_dive_into_overlord()
	await check_steve_learns_from_english()
	await check_steve_learns_from_shensu()
	await check_steve_yingzi_versions()
	await check_steve_borrowed_prep()
	await check_steve_borrowed_yes_ah()
	await check_empty_hand_yes_ah_play()
	await check_steve_borrowed_zhuangsha()
	await check_steve_borrowed_kneel()
	await check_steve_borrowed_kaiwen_ping()
	await check_steve_borrowed_bruce_passives()
	await check_steve_borrowed_paixiong()
	await check_steve_cannot_learn_bare_running()
	await check_steve_borrowed_gay()
	await check_steve_borrowed_homophobia()
	await check_steve_borrowed_meme()
	await check_steve_borrowed_lieqi()
	await check_steve_learned_awakening()
	await check_steve_dual_overlord_duel()
	await check_steve_suspended_overlord()
	await check_steve_opening_dragon_egg()
	await check_steve_dragon_actions()
	await check_steve_sao_preemption()
	await check_steve_paid_sao_declaration()
	await check_steve_review_second_duel_strike()
	await check_steve_review_breath_rewards()
	await check_steve_review_dismantled_mount()
	await check_steve_review_granted_play()
	await check_steve_reviews_discarded_mount_after_equipping()
	await check_steve_review_granted_target_retained()
	await check_steve_review_attack_aoe()
	await check_steve_review_rescue_peach()
	await check_steve_review_nullification()
	await check_steve_review_nullification(true)
	await check_steve_review_after_double_counter()
	await check_steve_review_double_basic_response()
	await check_steve_review_dodge_breath_peach()
	await check_steve_borrowed_follower()
	await check_steve_follower_interception()
	await check_steve_follower_speech_scope()
	await check_steve_borrowed_speech()
	await check_paid_follower_and_woman_breath()
	await check_paid_skill_after_breath_dying()
	await check_good_deed_breath_window()
	await check_emergency_breath_window()
	await check_surgery_breath_window()
	await check_smoking_breath_rescue_order()
	await check_smoking_breath_source_death()
	await check_field_peach_breath_rescue()
	await check_field_nullification_breath()
	await check_lantern_breath_rescue_order()
	await check_lantern_breath_rescue_order(true)
	await check_han_paid_heal_breath()
	await check_yes_ah_breath_rescue_order()
	await check_egg_heal_breath_window()
	await check_summon_breath_window()
	await check_roar_after_breath_death()
	await check_steve_borrowed_medicine()
	await check_steve_borrowed_dragon_roar()
	await check_steve_borrowed_campus()
	await check_sao_hide_breath_replacement()
	await check_sao_mount_after_breath()
	await check_nathaniel_awakens_before_breath()
	await check_jiuchi_breath_before_awakening()
	await check_diet_threshold_before_breath()
	await check_awakening_releases_state_after_invalid_breath()
	await check_paid_marker_breath_windows()
	await check_mountain_breath_window()
	await check_woman_borrowed_sword_order()
	await check_breath_paixiong_interaction()
	await check_breath_win_cards()
	await check_remote_breath_reward_owner()
	await check_breath_lose_targets()
	await check_penalty_game_and_expiry()
	await check_steve_overlapping_penalties()
	await check_steve_penalty_replaced_by_breath()
	print("RESULT: %d asserts, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

func check_steve_learning_at_skill_commit():
	for scenario in ["cancelled", "same_region", "different_region", "breath"]:
		var game: GameManager = tim_fixture(self)
		game.lan_enabled = false
		var tim: Player = game.players[1]
		var target: Player = game.players[2]
		var sally: Player = game.players[3]
		var steve: Player = game.players[4]
		var christine: Player = game.players[0]
		steve.general_name = "史蒂夫·UB"
		steve.steve_learning_enabled = true
		steve.capture_game_start_state()
		steve.steve_learned_skill = "苕"
		var hidden = CardBase.create(CardData.CardSubType.HIDDEN_EQUIPMENT)
		hidden.hidden_category = "weapon"
		steve.equip_hidden_card_to_slot("weapon", hidden)
		sally.general_name = "萨利·赛克斯"
		sally.sally_woman_enabled = true
		var fee = CardBase.create(CardData.CardSubType.STRIKE)
		sally.determined_cards.append(fee)
		game.turn_manager.current_player_idx = sally.seat_index
		game.turn_manager.play_actor_idx = sally.seat_index
		if scenario == "different_region":
			christine.general_name = "吉姆·芒顿"
			game._spawn_mountain_at(christine, 0, 1)
			game._spawn_mountain_at(christine, 3, 4)
		var at_interception: Array = []
		if scenario == "cancelled":
			christine.general_name = "克莉丝汀·艾"
			christine.christine_ei_enabled = true
			game._christine_ei_override = func(_c, _actor, skill, _valid):
				at_interception.append([steve.steve_learned_skill, hidden.sub_type, sally.determined_cards.has(fee)])
				return "hp" if skill == "女人" else "decline"
		var offers: Array = []
		game._tim_breath_ask_override = func(responder, _actor, skill, _valid):
			if responder != tim: return false
			offers.append([skill, steve.steve_learned_skill, steve.has_hidden_equip(), target.gender])
			return scenario == "breath"
		var at_rps: Array[String] = []
		game._rps_override = func(p):
			at_rps.append(steve.steve_learned_skill)
			return GameManager.RPS_ROCK if p == tim else GameManager.RPS_SCISSORS
		var result = await game._perform_sally_woman(sally, target)
		if scenario == "cancelled":
			check(at_interception == [["女人", CardData.CardSubType.CALAMITY_SWORD, true]],
				"UB-Q42 Steve learns Woman and declares the same hidden weapon before Christine can intercept")
		var learned = "èi" if scenario == "cancelled" else ("苕" if scenario == "different_region" else "女人")
		var observed_skill = "èi" if scenario == "cancelled" else "女人"
		check(offers == [[observed_skill, learned, scenario == "different_region", "male"]],
			"I05o Learning %s observes committed skills before the parent effect without opening its own Breath" % scenario)
		check(result == (0 if scenario == "cancelled" else 1)
			and sally.determined_cards.has(fee) == (scenario == "cancelled")
			and target.gender == ("male" if scenario == "cancelled" else "female")
			and (steve.get_hidden_equipment_card("weapon") == hidden if scenario == "different_region"
				else steve.get_equipment_card("weapon") == hidden and hidden.sub_type == CardData.CardSubType.CALAMITY_SWORD),
			"I05o Learning %s preserves payment and the exact equipment instance" % scenario)
		check(steve.steve_learned_skill == ("呼吸" if scenario == "breath" else learned)
			and (at_rps == ["呼吸", "呼吸"] if scenario == "breath" else at_rps.is_empty()),
			"I05o Learning observes activated Breath before RPS")
		steve.restore_game_start_state()
		check(steve.steve_learned_skill.is_empty() and steve.has_steve_learning(),
			"I05o Sage snapshot clears borrowed state and retains native Learning")
		await dispose_game(game)

func check_steve_woman_before_payment():
	for accept in [false, true]:
		var game: GameManager = tim_fixture(self)
		game.lan_enabled = false
		var steve: Player = game.players[4]
		var target: Player = game.players[2]
		steve.general_name = "史蒂夫·UB"
		steve.steve_learning_enabled = true
		steve.steve_learned_skill = "女人"
		game.players[1].hand.append(null)
		var fee = CardBase.create(CardData.CardSubType.STRIKE)
		steve.determined_cards.append(fee)
		game.turn_manager.current_player_idx = steve.seat_index
		game.turn_manager.play_actor_idx = steve.seat_index
		var offers: Array = []
		game._tim_breath_ask_override = func(_tim, actor, skill, _valid):
			offers.append([actor == steve, skill, steve.determined_cards.has(fee), target.gender])
			return accept
		game._rps_override = func(p):
			return GameManager.RPS_SCISSORS if p == steve else GameManager.RPS_ROCK
		var during_breath: Array[String] = []
		game._tim_breath_win_override = func(_tim, _actor, _options, _valid):
			during_breath.append(steve.steve_learned_skill)
			return {"mode": "damage"}
		var result = await game._perform_sally_woman(steve, target)
		check(offers == [[true, "女人", true, "male"]], "UB-Q12 opens Breath before the borrowed Woman fee")
		check(result == 1 and not steve.determined_cards.has(fee)
			and steve.steve_learned_skill == ("呼吸" if accept else "女人")
			and target.gender == "female" and during_breath == (["女人"] if accept else []),
			"Study keeps Woman through Breath and changes only after payment and the original effect")
		await dispose_game(game)

func check_steve_breath_after_tim():
	var game: GameManager = tim_fixture(self)
	game.lan_enabled = false
	var tim: Player = game.players[1]
	var target: Player = game.players[2]
	var sally: Player = game.players[3]
	var steve: Player = game.players[4]
	sally.general_name = "萨利·赛克斯"
	sally.sally_woman_enabled = true
	sally.hp = sally.max_hp - 2
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	var fee = CardBase.create(CardData.CardSubType.STRIKE)
	var first_peach = CardBase.create(CardData.CardSubType.PEACH)
	var second_peach = CardBase.create(CardData.CardSubType.PEACH)
	sally.determined_cards.append(fee)
	tim.determined_cards.append(first_peach)
	steve.determined_cards.append(second_peach)
	game.turn_manager.current_player_idx = sally.seat_index
	game.turn_manager.play_actor_idx = sally.seat_index
	var offers: Array = []
	game._tim_breath_ask_override = func(responder, actor, skill, _valid):
		offers.append([responder, actor, skill, sally.hp, target.gender, game.deck.discard_top()])
		return true
	game._rps_override = func(body):
		return GameManager.RPS_SCISSORS if body == sally else GameManager.RPS_ROCK
	game._tim_breath_win_override = func(_responder, _actor, _options, _valid):
		return {"mode": "card", "sub": CardData.CardSubType.PEACH}
	check(await game._perform_sally_woman(sally, target) == 1
		and sally.hp == sally.max_hp and target.gender == "female" and game.deck.discard_top() == second_peach,
		"UB-Q46 two Breath rewards resolve before the original Woman effect")
	check(offers == [[tim, sally, "女人", sally.max_hp - 2, "male", fee],
		[steve, sally, "女人", sally.max_hp - 1, "male", first_peach]]
		and tim.hand_size() == 0 and steve.hand_size() == 0 and steve.has_tim_breath(),
		"UB-Q46 Steve is offered the same original Woman once after Tim's Peach has finished")
	check(await game._check_tim_breath(tim, "呼吸") == 0 and offers.size() == 2,
		"UB-Q48 a borrowed Breath cannot respond to Breath itself")
	await dispose_game(game)

func check_steve_breath_before_native_swap():
	var game: GameManager = tim_fixture(self)
	game.lan_enabled = false
	var tim: Player = game.players[1]
	var left: Player = game.players[2]
	var max_player: Player = game.players[3]
	var steve: Player = game.players[4]
	var right: Player = game.players[0]
	max_player.general_name = "麦克斯·欧尼斯特"
	max_player.hp = max_player.max_hp - 2
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	var fee = CardBase.create(CardData.CardSubType.STRIKE)
	var first_peach = CardBase.create(CardData.CardSubType.PEACH)
	var second_peach = CardBase.create(CardData.CardSubType.PEACH)
	max_player.determined_cards.append(fee)
	tim.determined_cards.append(first_peach)
	steve.determined_cards.append(second_peach)
	var crossbow = CardBase.create(CardData.CardSubType.LIANNU)
	var sword = CardBase.create(CardData.CardSubType.QINGGANG_SWORD)
	left.equip_card_to_slot("weapon", crossbow)
	right.equip_card_to_slot("weapon", sword)
	game.turn_manager.current_player_idx = max_player.seat_index
	game.turn_manager.play_actor_idx = max_player.seat_index
	var offers: Array = []
	game._tim_breath_ask_override = func(responder, actor, skill, _valid):
		offers.append([responder, actor, skill, game.deck.discard_top(), left.get_equipment_card("weapon"),
			right.get_equipment_card("weapon")])
		return true
	game._rps_override = func(body):
		return GameManager.RPS_SCISSORS if body == max_player else GameManager.RPS_ROCK
	game._tim_breath_win_override = func(_responder, _actor, _options, _valid):
		return {"mode": "card", "sub": CardData.CardSubType.PEACH}
	var pending = [{"zone": "weapon", "slot_a": "weapon", "slot_b": "weapon", "a": left, "b": right,
		"card_a": crossbow, "card_b": sword, "ok": true}]
	await game._commit_lanzhonghou_swap(max_player, left, right, pending, func(): return true)
	check(offers == [[tim, max_player, "没用", fee, crossbow, sword],
		[steve, max_player, "没用", first_peach, crossbow, sword]],
		"UB-Q47 Steve can respond to the original native Meiyong after Tim, before either weapon moves")
	check(left.get_equipment_card("weapon") == sword and right.get_equipment_card("weapon") == crossbow
		and max_player.hp == max_player.max_hp and steve.has_tim_breath() and game.deck.discard_top() == second_peach,
		"UB-Q47 the original weapon instances swap after both Breath rewards")
	await dispose_game(game)

func check_steve_sao_loss_during_equipment_swap():
	var game: GameManager = tim_fixture(self)
	game.lan_enabled = false
	var max_player: Player = game.players[3]
	var steve: Player = game.players[4]
	var target: Player = game.players[2]
	var christine: Player = game.players[0]
	max_player.general_name = "麦克斯·欧尼斯特"
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	steve.steve_learned_skill = "苕"
	game.turn_manager.current_player_idx = max_player.seat_index
	game.turn_manager.play_actor_idx = max_player.seat_index
	var hidden = CardBase.create(CardData.CardSubType.HIDDEN_EQUIPMENT)
	hidden.hidden_category = "weapon"
	steve.equip_hidden_card_to_slot("weapon", hidden)
	var visible = CardBase.create(CardData.CardSubType.LIANNU)
	target.equip_card_to_slot("weapon",visible)
	var fee = CardBase.create(CardData.CardSubType.STRIKE)
	max_player.determined_cards.append(fee)
	christine.general_name = "克莉丝汀·艾"
	christine.christine_ei_enabled = true
	var pre_swap: Array = []
	game._tim_breath_ask_override = func(_tim, _actor, skill, _valid):
		pre_swap.append([skill, steve.get_equipment_card("weapon"), target.get_equipment_card("weapon"), steve.steve_learned_skill])
		return false
	var pending = [{"zone": "weapon", "slot_a": "weapon", "slot_b": "weapon", "a": steve, "b": target,
		"card_a": hidden, "card_b": visible, "ok": true}]
	var intercepted: Array = []
	game._christine_ei_override = func(c, _actor, _skill, _valid):
		intercepted.append([c, steve.steve_learned_skill, hidden.sub_type, max_player.determined_cards.has(fee)])
		return "decline"
	game._hand_discard_override = func(_snapshot, _count, _mandatory): return []
	await game._commit_lanzhonghou_swap(max_player, steve, target, pending.duplicate(), func(): return true)
	check(intercepted.is_empty() and steve.steve_learned_skill == "苕" and max_player.determined_cards.has(fee),
		"UB-Q42 cancelling the fee selection leaves Study, the fee and the interception window untouched")
	game._hand_discard_override = Callable()
	await game._commit_lanzhonghou_swap(max_player, steve, target, pending, func(): return true)
	check(intercepted == [[christine, "没用", CardData.CardSubType.CALAMITY_SWORD, true]],
		"UB-Q42 Max's confirmed swap triggers Study and declares the hidden weapon before an unpaid interception")
	check(pre_swap == [["没用", hidden, visible, "没用"]]
		and hidden.sub_type == CardData.CardSubType.CALAMITY_SWORD,
		"C-S4c Steve declares in his original weapon slot before Max swaps")
	check(steve.get_equipment_card("weapon") == visible and target.get_equipment_card("weapon") == hidden
		and not max_player.determined_cards.has(fee) and pending.is_empty(),
		"C-S4c paid swap moves the same two equipment cards after declaration")
	game._lanzhonghou_used = false
	steve.steve_learned_skill = "èi"
	max_player.determined_cards.append(CardBase.create(CardData.CardSubType.STRIKE))
	var second_swap = [{"zone": "weapon", "slot_a": "weapon", "slot_b": "weapon", "a": steve, "b": target,
		"card_a": visible, "card_b": hidden, "ok": true}]
	intercepted.clear()
	await game._commit_lanzhonghou_swap(max_player, steve, target, second_swap, func(): return true)
	check(intercepted.size() == 1 and intercepted[0][0] == christine and intercepted[0][1] == "没用"
		and steve.get_equipment_card("weapon") == hidden,
		"UB-Q42 the next-seat Steve already holds Meiyong and receives no Ei offer")
	await dispose_game(game)

func check_steve_borrowed_swap():
	for outcome in ["decline", "win", "lose", "blocked"]:
		var game: GameManager = tim_fixture(self)
		var tim: Player = game.players[1]
		var christine: Player = game.players[0]
		var steve: Player = game.players[2]
		var left: Player = game.players[3]
		var right: Player = game.players[4]
		steve.general_name = "史蒂夫·UB"
		steve.steve_learning_enabled = true
		steve.steve_learned_skill = "没用"
		steve.hp = steve.max_hp - 1
		var fee = CardBase.create(CardData.CardSubType.STRIKE)
		var peach = CardBase.create(CardData.CardSubType.PEACH)
		var crossbow = CardBase.create(CardData.CardSubType.LIANNU)
		var sword = CardBase.create(CardData.CardSubType.QINGGANG_SWORD)
		var tim_weapon = CardBase.create(CardData.CardSubType.GUDING_BLADE)
		steve.determined_cards.append(fee)
		tim.determined_cards.append(peach)
		left.equip_card_to_slot("weapon", crossbow)
		right.equip_card_to_slot("weapon", sword)
		tim.equip_card_to_slot("weapon", tim_weapon)
		var at_learning: Array = []
		var note_learning = func():
			if game.action_history.entries.is_empty():
				return
			var event = game.action_history.entries.back()
			if event.actor == steve.seat_index and "【学习】取得【呼吸】" in event.text:
				at_learning.append([left.get_equipment_card("weapon"), right.get_equipment_card("weapon"),
					tim.get_equipment_card("weapon")])
		game.action_history.changed.connect(note_learning)
		game.turn_manager.current_player_idx = steve.seat_index
		game.turn_manager.play_actor_idx = steve.seat_index
		game._set_input_player(steve)
		game._hand_discard_override = Callable()
		game._tim_breath_ask_override = func(_tim, actor, skill, _valid):
			return outcome != "decline" and actor == steve and skill == "没用" and game._lanzhonghou_used
		christine.general_name = "克莉丝汀·艾"
		christine.christine_ei_enabled = outcome == "blocked"
		var blocked_at: Array[String] = []
		game._christine_ei_override = func(_responder, actor, skill, _valid):
			if outcome != "blocked" or actor != tim or skill != "呼吸": return "decline"
			blocked_at.append(steve.steve_learned_skill)
			return "hp"
		var rps_players: Array[Player] = []
		game._rps_override = func(body):
			rps_players.append(body)
			var winner = tim if outcome == "win" else steve
			return GameManager.RPS_ROCK if body == winner else GameManager.RPS_SCISSORS
		game._tim_breath_win_override = func(_tim, _actor, _options, _valid):
			return {"mode": "card", "sub": CardData.CardSubType.PEACH}
		var bridge = LanGameBridge.new()
		root.add_child(bridge)
		bridge.game = game
		var helper = load("res://Test/i04_paid_skill_lan_cases.gd").new()
		var controls = load("res://Test/i04_movement_cases.gd").new()
		var seat = steve.seat_index
		check(bridge.submit(seat, bridge.snapshot(seat).targets.get(str(seat), "")),
			"UB-Q44 Steve opens his own detail in the host bridge")
		await helper.frames(self)
		var token = controls.find(bridge.snapshot(seat), "【没用】")
		check(not token.is_empty() and not bridge.submit(tim.seat_index, token) and bridge.submit(seat, token),
			"UB-Q44 the borrowed swap menu uses a seat-owned command")
		await helper.frames(self)
		for target in [left, right]:
			check(bridge.submit(seat, bridge.snapshot(seat).targets.get(str(target.seat_index), "")),
				"UB-Q44 selected the original remote swap target")
			await helper.frames(self)
		await helper.click(self, bridge, seat, "武器")
		await helper.click(self, bridge, seat, "完成交换")
		await helper.pay(self, bridge, seat)
		check(game._lanzhonghou_used and not steve.determined_cards.has(fee)
			and game._lanzhonghou_execution_owner == -1 and bridge.input_owner() == seat,
			"UB-Q44 the confirmed payment and phase allowance persist after returning input")
		var final_weapons = [left.get_equipment_card("weapon"), right.get_equipment_card("weapon"),
			tim.get_equipment_card("weapon")]
		var expected_weapons = {
			"decline": [sword, crossbow, tim_weapon],
			"win": [sword, crossbow, tim_weapon],
			"lose": [tim_weapon, crossbow, sword],
			"blocked": [sword, crossbow, tim_weapon],
		}
		var expected_skill = {"decline": "没用", "win": "呼吸", "lose": "呼吸", "blocked": "èi"}
		check(final_weapons == expected_weapons[outcome] and tim.hp == tim.max_hp
			and steve.hp == (steve.max_hp if outcome == "win" else steve.max_hp - 1)
			and steve.has_steve_borrowed_skill(expected_skill[outcome]),
			"UB-Q44/Q45/Q55 borrowed swap settles the %s branch with the exact original weapons" % outcome)
		if outcome in ["win", "lose"]:
			check(at_learning == [expected_weapons[outcome]],
				"The original swap or three-card rotation finishes before Steve learns Breath")
		if outcome == "blocked":
			check(blocked_at == ["没用"] and rps_players.is_empty() and at_learning.is_empty()
				and christine.hp == christine.max_hp - 1 and tim.is_skill_disabled_by_ei("呼吸", game.turn_manager.turn_id),
				"UB-Q55 native Ei stops the RPS and teaches only Ei, preserving the two-way swap")
		await game._learn_steve_skill(tim, "没用")
		await game._on_lanzhonghou_skill_clicked(steve)
		check(not game._is_lanzhonghou_targeting and game._lanzhonghou_used,
			"UB-Q44 relearning the skill does not restore its phase allowance")
		game.action_history.changed.disconnect(note_learning)
		bridge.game = null
		bridge.queue_free()
		await dispose_game(game)

func check_steve_borrowed_gift(tim_wins: bool):
	var game: GameManager = tim_fixture(self)
	game.lan_enabled = false
	var tim: Player = game.players[1]
	var max_player: Player = game.players[2]
	var steve: Player = game.players[3]
	var recipient: Player = game.players[4]
	var turns = game.turn_manager
	turns.phase_changed.disconnect(game._on_phase_changed)
	max_player.general_name = "麦克斯·欧尼斯特"
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	steve.hp = steve.max_hp - 1
	var peach = CardBase.create(CardData.CardSubType.PEACH)
	tim.determined_cards.append(peach)
	game._meiyong_override = func(): return true
	game._meiyong_option_override = func(): return 1
	game._meiyong_target_override = func(): return recipient
	var offers: Array = []
	game._tim_breath_ask_override = func(responder, source, skill, _valid):
		if responder != tim or source != steve or skill != "烂忠厚": return false
		offers.append([steve.hand_size(), recipient.hand_size(), steve.steve_learned_skill])
		return true
	game._rps_override = func(body):
		var winner = tim if tim_wins else steve
		return GameManager.RPS_ROCK if body == winner else GameManager.RPS_SCISSORS
	game._tim_breath_win_override = func(_tim, _actor, _options, _valid):
		return {"mode": "card", "sub": CardData.CardSubType.PEACH}
	turns.current_player_idx = max_player.seat_index
	turns.current_phase = TurnManager.Phase.START
	check(await game._maybe_meiyong(max_player) == 1 and max_player.hand_size() == 1
		and recipient.hand_size() == 2 and steve.has_steve_borrowed_skill("烂忠厚"),
		"UB-Q49 Max's native committed gift teaches Steve through the real gift resolution")
	turns.current_phase = TurnManager.Phase.DRAW
	await game._do_draw(max_player.seat_index)
	var recipient_hand = recipient.hand_size()
	turns.turn_id += 1
	turns.current_player_idx = steve.seat_index
	turns.current_phase = TurnManager.Phase.START
	await game._do_start(steve.seat_index)
	check(offers == [[1, recipient_hand, "烂忠厚"]] and steve.has_steve_borrowed_skill("呼吸"),
		"UB-Q49/Q50 Steve borrows the START skill and learns Breath after the bonus draw")
	if tim_wins:
		check(steve.hp == steve.max_hp and game.deck.discard_top() == peach,
			"UB-Q49 Tim's Peach completes before the granted draw")
	else:
		check(tim.hp == tim.max_hp - 1 and tim.determined_cards == [peach] and tim.hand.is_empty()
			and steve.hp == steve.max_hp - 1,
			"UB-Q50 Tim loses one HP and does not receive an added draw phase")
	check(turns.granted_draw_completed and turns.granted_draw_target_idx == recipient.seat_index
		and recipient.hand_size() == recipient_hand + 2 and steve.hand_size() == 1,
		"UB-Q49 the granted draw finishes despite Study replacing the skill")
	turns.current_phase = TurnManager.Phase.DRAW
	await game._do_draw(steve.seat_index)
	check(steve.hand_size() == 1 and recipient.hand_size() == recipient_hand + 2
		and turns.current_phase == TurnManager.Phase.PLAY and not turns.granted_draw_completed,
		"UB-Q49 Steve skips his own draw and never repeats the granted draw")
	await dispose_game(game)

func check_steve_borrowed_judge_and_play_gifts():
	for option in [0, 2]:
		var game: GameManager = tim_fixture(self)
		game.lan_enabled = false
		var tim: Player = game.players[1]
		var steve: Player = game.players[3]
		var recipient: Player = game.players[4]
		var turns = game.turn_manager
		turns.phase_changed.disconnect(game._on_phase_changed)
		steve.general_name = "史蒂夫·UB"
		steve.steve_learning_enabled = true
		steve.steve_learned_skill = "烂忠厚"
		var tim_lightning = CardBase.create(CardData.CardSubType.LIGHTNING)
		var steve_lightning = CardBase.create(CardData.CardSubType.LIGHTNING)
		var recipient_lightning = CardBase.create(CardData.CardSubType.LIGHTNING)
		if option == 0:
			tim.judgment_cards.append(tim_lightning)
			steve.judgment_cards.append(steve_lightning)
			recipient.judgment_cards.append(recipient_lightning)
		var play_actors: Array = []
		turns.standalone_play_finished.connect(func(frame): play_actors.append(frame.actor))
		game._meiyong_override = func(): return true
		game._meiyong_option_override = func(): return option
		game._meiyong_target_override = func(): return recipient
		game._tim_breath_ask_override = func(responder, source, skill, _valid):
			return responder == tim and source == steve and skill == "烂忠厚"
		game._rps_override = func(body):
			return GameManager.RPS_ROCK if body == steve else GameManager.RPS_SCISSORS
		turns.current_player_idx = steve.seat_index
		turns.current_phase = TurnManager.Phase.START
		await game._do_start(steve.seat_index)
		check(tim.hp == tim.max_hp - 1 and steve.hand_size() == 1 and steve.has_tim_breath(),
			"UB-Q51 Tim loses exactly one HP while Steve keeps the gift bonus and learns Breath")
		if option == 0:
			check(turns.granted_judge_completed and turns.granted_judge_target_idx == recipient.seat_index
				and tim.judgment_cards == [tim_lightning] and recipient.judgment_cards.is_empty()
				and recipient.hp == recipient.max_hp - 3 and game.deck._discard.count(recipient_lightning) == 1,
				"UB-Q51 only the original recipient judges the original Lightning")
			turns.current_phase = TurnManager.Phase.JUDGE
			await game._do_judge(steve.seat_index)
			check(steve.judgment_cards == [steve_lightning] and steve.hp == steve.max_hp
				and not turns.granted_judge_completed and turns.current_phase == TurnManager.Phase.DRAW,
				"UB-Q51 Steve skips his own judgment after the original gift")
		else:
			check(turns.granted_play_completed and turns.granted_play_target_idx == recipient.seat_index
				and play_actors == [recipient.seat_index],
				"UB-Q51 only the original recipient completes an extra play phase")
			turns.current_phase = TurnManager.Phase.PLAY
			await game._do_play(steve.seat_index)
			check(play_actors == [recipient.seat_index] and not turns.granted_play_completed
				and turns.current_phase == TurnManager.Phase.DISCARD,
				"UB-Q51 Steve skips his own play phase after the original gift")
		await dispose_game(game)

func check_steve_yourong_debt(interrupted: bool):
	var game: GameManager = tim_fixture(self)
	game.lan_enabled = false
	var christine: Player = game.players[0]
	var tim: Player = game.players[1]
	var steve: Player = game.players[3]
	var jackie: Player = game.players[4]
	var turns = game.turn_manager
	turns.phase_changed.disconnect(game._on_phase_changed)
	christine.general_name = "克莉丝汀·艾"
	christine.christine_yourong_enabled = true
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	steve.hp -= 1
	jackie.general_name = "杰基·斯特朗"
	var peach = CardBase.create(CardData.CardSubType.PEACH)
	tim.determined_cards.append(peach)
	var response_hand_sizes: Array[int] = []
	game._christine_yourong_override = func(_who, _granted, _valid): return true
	game._tim_breath_ask_override = func(responder, actor, skill, _valid):
		if not interrupted or responder != tim or actor != steve or skill != "有容": return false
		response_hand_sizes.append(steve.hand_size())
		return true
	game._rps_override = func(body):
		return GameManager.RPS_ROCK if body == tim else GameManager.RPS_SCISSORS
	game._tim_breath_win_override = func(_tim, _actor, _options, _valid):
		return {"mode": "card", "sub": CardData.CardSubType.PEACH}
	turns.current_player_idx = christine.seat_index
	turns.current_phase = TurnManager.Phase.DRAW
	check(await game._draw_phase_cards(christine) and christine.hand_size() == 3
		and steve.has_steve_borrowed_skill("有容") and steve.christine_yourong_turn == -1,
		"UB-Q52 a real native Yourong teaches Steve without copying the owner's debt")
	turns.turn_id += 1
	turns.current_player_idx = steve.seat_index
	await game._do_draw(steve.seat_index)
	check(steve.hand_size() == 3 and steve.christine_yourong_turn == turns.turn_id,
		"UB-Q52 Steve receives the real extra draw and records his own debt")
	var expected_skill = "呼吸" if interrupted else "霸王"
	if interrupted:
		check(response_hand_sizes == [0] and steve.hp == steve.max_hp and game.deck.discard_top() == peach
			and steve.has_steve_borrowed_skill(expected_skill) and not steve.has_christine_yourong(),
			"Tim's Peach resolves before the draw, then Study replaces Yourong after the three cards")
	else:
		turns.play_actor_idx = steve.seat_index
		game._set_input_player(steve)
		game._ai_response_override = func(_view, _kind, _options): return -1
		await game.execute_card_on_target(jackie, CardData.CardSubType.DUEL)
		check(steve.has_steve_borrowed_skill(expected_skill) and not steve.has_christine_yourong()
			and steve.christine_yourong_turn == turns.turn_id and steve.hand_size() == 2,
			"UB-Q52 the paid Duel replaces Yourong with Overlord and retains the already-incurred debt")
	var hp_before_end = steve.hp
	turns.current_phase = TurnManager.Phase.END
	await game._do_end(steve.seat_index)
	check(steve.hp == hp_before_end - 1 and steve.christine_yourong_turn == -1
		and steve.has_steve_borrowed_skill(expected_skill),
		"UB-Q52 the original draw cost is paid once at the end despite the replacement")
	await dispose_game(game)

func check_steve_yourong_before_interception():
	for accept in [false, true]:
		var game: GameManager = tim_fixture(self)
		game.lan_enabled = false
		var christine: Player = game.players[0]
		var steve: Player = game.players[3]
		christine.general_name = "克莉丝汀·艾"
		christine.christine_yourong_enabled = true
		christine.christine_ei_enabled = true
		steve.general_name = "史蒂夫·UB"
		steve.steve_learning_enabled = true
		steve.steve_learned_skill = "èi"
		var fee = CardBase.create(CardData.CardSubType.PEACH)
		steve.determined_cards.append(fee)
		var offers: Array[Player] = []
		game._christine_yourong_override = func(_who, _granted, _valid): return accept
		game._tim_breath_ask_override = func(_tim, _actor, _skill, _valid): return false
		game._christine_ei_override = func(responder, _actor, _skill, _valid):
			offers.append(responder)
			return "discard"
		game.turn_manager.current_phase = TurnManager.Phase.DRAW
		check(await game._draw_phase_cards(christine) and christine.hand_size() == (3 if accept else 2)
			and steve.has_steve_borrowed_skill("有容" if accept else "èi")
			and steve.determined_cards == [fee] and offers.is_empty(),
			"UB-Q54 only confirmed Yourong teaches Steve before he could use the old Ei")
		await dispose_game(game)

func check_steve_summon_confirmation_before_interception():
	var game: GameManager = tim_fixture(self)
	game.lan_enabled = false
	var chris: Player = game.players[3]
	var steve: Player = game.players[4]
	chris.general_name = "克里斯·西弗"
	chris.fire_dragon_eggs = 1
	chris.hand.assign([null, null, null])
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	steve.steve_learned_skill = "èi"
	steve.hand.append(null)
	game.turn_manager.current_player_idx = chris.seat_index
	game.turn_manager.play_actor_idx = chris.seat_index
	game._tim_breath_ask_override = func(_tim, _actor, _skill, _valid): return false
	var offers: Array[Player] = []
	game._christine_ei_override = func(responder, _actor, _skill, _valid):
		offers.append(responder)
		return "discard"
	game._hand_discard_override = func(_snapshot, _count, _mandatory): return []
	check(await game._perform_summon_dragon(chris) == 0 and offers.is_empty()
		and steve.has_steve_borrowed_skill("èi") and chris.fire_dragon_eggs == 1 and chris.hand_size() == 3,
		"UB-Q54 unconfirmed hatching does not teach Fire Dragon or ask for Ei")
	game._hand_discard_override = func(snapshot, count, _mandatory): return snapshot.defaults(count)
	check(await game._perform_summon_dragon(chris) == 1 and offers.is_empty()
		and steve.has_steve_borrowed_skill("火龙") and steve.hand_size() == 1 and chris.hand_size() == 0
		and chris.fire_dragon_eggs == 0 and game.fire_dragon_state.has_dragon(chris),
		"UB-Q54 confirmed hatching teaches before Ei, then pays and summons")
	await dispose_game(game)

func check_steve_learns_from_basketball_strike():
	var game: GameManager = tim_fixture(self)
	game.lan_enabled = false
	var tony: Player = game.players[0]
	var striker: Player = game.players[2]
	var target: Player = game.players[3]
	var steve: Player = game.players[4]
	tony.general_name = "托尼·巴斯基得博"
	tony.tony_basketball_enabled = true
	striker.gain_basketball_marks(1, true)
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	steve.steve_learned_skill = "èi"
	var fee = CardBase.create(CardData.CardSubType.PEACH)
	steve.determined_cards.append(fee)
	game.turn_manager.current_player_idx = striker.seat_index
	game.turn_manager.play_actor_idx = striker.seat_index
	var offers: Array = []
	game._christine_ei_override = func(responder, actor, skill, _valid):
		offers.append([responder, actor, skill])
		return "discard"
	game._tim_breath_ask_override = func(_tim, _actor, _skill, _valid): return false
	var before_payment_marks: Array[int] = []
	var note_learning = func():
		if game.action_history.entries.is_empty(): return
		var event = game.action_history.entries.back()
		if event.actor == steve.seat_index and "【学习】取得【篮球】" in event.text:
			before_payment_marks.append(striker.basketball_marks)
	game.action_history.changed.connect(note_learning)
	var hp_before = target.hp
	check(await game._perform_basketball_strike(striker, [target]) == 1
		and steve.has_steve_borrowed_skill("篮球") and not steve.has_christine_ei(),
		"UB-Q56 the non-owner's confirmed basketball Strike teaches Steve")
	check(before_payment_marks == [1] and offers.is_empty() and steve.determined_cards == [fee]
		and striker.basketball_marks == 0 and target.hp == hp_before - 1
		and not tony.is_skill_disabled_by_ei("篮球", game.turn_manager.turn_id),
		"UB-Q56 Steve learns before payment and cannot block the original strike with his old Ei")
	game.action_history.changed.disconnect(note_learning)
	await dispose_game(game)

func check_steve_basketball_survives_tony():
	var game: GameManager = tim_fixture(self)
	game.lan_enabled = false
	var tony: Player = game.players[0]
	var native_recipient: Player = game.players[2]
	var borrowed_recipient: Player = game.players[3]
	var steve: Player = game.players[4]
	tony.general_name = "托尼·巴斯基得博"
	tony.tony_basketball_enabled = true
	tony.hp = 1
	native_recipient.gain_basketball_marks(1, true)
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	steve.steve_learned_skill = "篮球"
	steve.hand.append(null)
	game._tim_breath_ask_override = func(_tim, _actor, _skill, _valid): return false
	game._rescue_choice_override = func(_rescuer, _dying, _opts): return -1
	game.turn_manager.current_player_idx = steve.seat_index
	game.turn_manager.play_actor_idx = steve.seat_index
	check(await game._activate_tony_gain_basketball(steve) == 1 and steve.hand_size() == 0
		and steve.steve_basketball_marks == 1 and steve.basketball_marks == 0,
		"UB-Q57 Steve pays to gain a mark of his own source")
	check(await game._activate_tony_give_basketball(steve, borrowed_recipient, 1) == 1
		and borrowed_recipient.steve_basketball_marks == 1 and borrowed_recipient.playing_steve_basketball,
		"UB-Q57 Steve gives his own mark and playing status")
	await game._deal_damage_result(null, tony, 1, PHYSICAL)
	check(tony.is_dead() and native_recipient.total_basketball_marks() == 0
		and not native_recipient.has_playing_basketball_status() and borrowed_recipient.total_basketball_marks() == 1
		and borrowed_recipient.has_playing_basketball_status(),
		"UB-Q57 Tony's actual death clears his source and preserves Steve's")
	game.turn_manager.current_player_idx = borrowed_recipient.seat_index
	game.turn_manager.play_actor_idx = borrowed_recipient.seat_index
	check(await game._perform_basketball_strike(borrowed_recipient, [native_recipient]) == 1
		and native_recipient.steve_basketball_marks == 1 and native_recipient.basketball_marks == 0
		and borrowed_recipient.steve_basketball_marks == 0,
		"UB-Q57 the surviving source pays for a real basketball Strike after Tony's death")
	await game._learn_steve_skill(native_recipient, "女人")
	check(native_recipient.total_basketball_marks() == 0 and not native_recipient.has_playing_basketball_status()
		and not borrowed_recipient.has_playing_basketball_status() and not game._can_use_basketball_strike(borrowed_recipient),
		"UB-Q57 learning another skill clears the borrowed source, including zero-mark playing status")
	await dispose_game(game)

func _launch_basketball_strike(game: GameManager, actor: Player, target: Player, result: Array):
	result.append(await game._perform_basketball_strike(actor, [target]))

func check_basketball_source_choice():
	for choose_steve in [false, true]:
		var game: GameManager = tim_fixture(self)
		var tony: Player = game.players[0]
		var attacker: Player = game.players[2]
		var target: Player = game.players[3]
		var steve: Player = game.players[4]
		tony.general_name = "托尼·巴斯基得博"
		tony.tony_basketball_enabled = true
		steve.general_name = "史蒂夫·UB"
		steve.steve_learning_enabled = true
		steve.steve_learned_skill = "篮球"
		attacker.gain_basketball_marks(1, true)
		attacker.gain_steve_basketball_marks(1)
		game.turn_manager.current_player_idx = attacker.seat_index
		game.turn_manager.play_actor_idx = attacker.seat_index
		game._set_input_player(attacker)
		game._tim_breath_ask_override = func(_tim, _actor, _skill, _valid): return false
		var bridge = LanGameBridge.new()
		root.add_child(bridge)
		bridge.game = game
		var result: Array = []
		_launch_basketball_strike(game, attacker, target, result)
		await process_frame
		var source = steve if choose_steve else tony
		var control = load("res://Test/i04_movement_cases.gd").new().find(bridge.snapshot(attacker.seat_index),
			"使用 %s 来源的篮球标记" % source.player_name)
		var submitted = not control.is_empty() and not bridge.submit(steve.seat_index, control) \
			and bridge.submit(attacker.seat_index, control)
		check(submitted, "UB-Q59 the attacker selects the source with their own host token")
		for i in 3: await process_frame
		var spent = [attacker.basketball_marks, attacker.steve_basketball_marks]
		var awarded = [target.basketball_marks, target.steve_basketball_marks]
		check(result == [1] and spent == ([1, 0] if choose_steve else [0, 1])
			and awarded == ([0, 1] if choose_steve else [1, 0]),
			"UB-Q59 only the selected source is spent and its source is inherited by the hit reward")
		var native_holder = attacker if choose_steve else target
		var steve_holder = target if choose_steve else attacker
		var native_status = steve_holder.playing_basketball
		await game._learn_steve_skill(tony, "女人")
		check(tony.is_alive() and native_holder.basketball_marks == 1 and native_holder.has_playing_basketball_status()
			and steve_holder.total_basketball_marks() == 0 and not steve_holder.playing_steve_basketball
			and steve_holder.has_playing_basketball_status() == native_status,
			"UB-Q58 replacing Steve's held skill removes just his source while Tony lives")
		bridge.game = null
		bridge.queue_free()
		await dispose_game(game)

func check_inactive_steve_basketball_source():
	for transition in ["death", "sage", "seal"]:
		var game: GameManager = tim_fixture(self)
		game.lan_enabled = false
		var tony: Player = game.players[0]
		var holder: Player = game.players[2]
		var steve: Player = game.players[4]
		tony.general_name = "托尼·巴斯基得博"
		tony.tony_basketball_enabled = true
		steve.general_name = "史蒂夫·UB"
		steve.steve_learning_enabled = true
		steve.capture_game_start_state()
		steve.steve_learned_skill = "篮球"
		holder.gain_basketball_marks(1, true)
		holder.gain_steve_basketball_marks(1)
		game.turn_manager.current_player_idx = holder.seat_index
		game.turn_manager.play_actor_idx = holder.seat_index
		game._rescue_choice_override = func(_rescuer, _dying, _opts): return -1
		game._tim_breath_ask_override = func(_tim, _actor, _skill, _valid): return false
		check(game._basketball_strike_sources(holder) == [tony, steve], "both sources are initially usable")
		match transition:
			"death":
				steve.hp = 1
				await game._deal_damage_result(null, steve, 1, PHYSICAL)
				check(steve.is_dead(), "UB-Q61 Steve reaches final death")
			"sage":
				await game._do_sage_save(steve)
				check(steve.steve_learned_skill.is_empty(), "UB-Q61 Sage resets Steve's learned skill")
			"seal":
				steve.philipp_sealed = true
				game._on_tony_sealed(steve)
		check(holder.basketball_marks == 1 and holder.steve_basketball_marks == 1
			and holder.playing_basketball and holder.playing_steve_basketball
			and game._basketball_strike_sources(holder) == [tony],
			"UB-Q61/Q62 %s preserves issued markers but makes Steve's source unusable" % transition)
		if transition == "death":
			await dispose_game(game)
			continue
		if transition == "sage":
			tony.hp = 1
			await game._deal_damage_result(null, tony, 1, PHYSICAL)
			check(tony.is_dead() and holder.basketball_marks == 0 and holder.steve_basketball_marks == 1
				and game._basketball_strike_sources(holder).is_empty(),
				"UB-Q61 Tony later dies without deleting Steve's inactive marker")
			await game._learn_steve_skill(holder, "篮球")
		else:
			steve.philipp_sealed = false
		check(game._basketball_strike_sources(holder).has(steve) and holder.steve_basketball_marks == 1,
			"UB-Q61/Q62 Steve's existing marker becomes usable again with the active skill")
		await dispose_game(game)

func check_phase_dive_teaches_steve_before_interception():
	var game: GameManager = tim_fixture(self)
	game.lan_enabled = false
	var sunny: Player = game.players[0]
	var christine: Player = game.players[2]
	var steve: Player = game.players[4]
	sunny.general_name = "桑尼·泰姆"
	sunny.sunny_time_phase_dive_enabled = true
	christine.general_name = "克莉丝汀·艾"
	christine.christine_ei_enabled = true
	christine.hand.append(null)
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	steve.steve_learned_skill = "èi"
	steve.hand.append(null)
	var observed: Array = []
	game._christine_ei_override = func(responder, _actor, skill, _valid):
		observed.append([responder, skill, steve.steve_learned_skill, sunny.sunny_time_phase_dive_mode])
		return "discard"
	game._sunny_time_phase_dive_override = func(_actor, _valid): return 0
	var current = func(): return true
	check(await game._run_sunny_time_phase_dive(sunny, current) == 0 and observed.is_empty()
		and steve.steve_learned_skill == "èi",
		"UB-Q54 declining Phase Dive does not teach or offer interception")
	game._sunny_time_phase_dive_override = func(_actor, _valid): return 2
	check(await game._run_sunny_time_phase_dive(sunny, current) == 0
		and observed == [[christine, "相位俯冲", "相位俯冲", 0]] and steve.hand_size() == 1
		and sunny.is_skill_disabled_by_ei("相位俯冲", game.turn_manager.turn_id)
		and sunny.sunny_time_phase_dive_mode == 0,
		"UB-Q54 Phase Dive teaches Steve first and Christine intercepts before the bonus applies")
	await dispose_game(game)

func check_steve_phase_dive_after_breath():
	for breath in [false, true]:
		var game: GameManager = tim_fixture(self)
		game.lan_enabled = false
		var sunny: Player = game.players[0]
		var tim: Player = game.players[1]
		var target: Player = game.players[3]
		var steve: Player = game.players[4]
		sunny.general_name = "桑尼·泰姆"
		sunny.sunny_time_phase_dive_enabled = true
		steve.general_name = "史蒂夫·UB"
		steve.steve_learning_enabled = true
		steve.hp = 3
		tim.hand.append(null)
		game._sunny_time_phase_dive_override = func(_actor, _valid): return 2
		game._tim_breath_ask_override = func(_responder, actor, skill, _valid):
			return breath and actor == steve and skill == "相位俯冲"
		game._rps_override = func(p): return GameManager.RPS_ROCK if p == tim else GameManager.RPS_SCISSORS
		game._tim_breath_win_override = func(_tim, _actor, _options, _valid):
			return {"mode": "card", "sub": CardData.CardSubType.PEACH}
		var current = func(): return true
		await game._run_sunny_time_phase_dive(sunny, current)
		check(steve.has_steve_borrowed_skill("相位俯冲"), "UB-Q63 Steve learns through Sunny's confirmed Dive")
		game.turn_manager.current_player_idx = steve.seat_index
		game.turn_manager.play_actor_idx = steve.seat_index
		game.turn_manager.current_phase = TurnManager.Phase.START
		game.turn_manager.turn_id += 1
		check(await game._run_sunny_time_phase_dive(steve, current) == 0
			and steve.active_phase_dive_mode(game.turn_manager.turn_id) == (0 if breath else 2)
			and steve.steve_learned_skill == ("呼吸" if breath else "相位俯冲")
			and steve.hp == (4 if breath else 3),
			"UB-Q63 the borrowed START skill grants a bonus unless Breath changes Steve's learned skill")
		game.turn_manager.current_phase = TurnManager.Phase.PLAY
		var hp = target.hp
		await game._play_duel(steve, target)
		check(target.hp == hp - (1 if breath else 2),
			"UB-Q63 the later Duel deals one after losing Dive and two while keeping it")
		await dispose_game(game)

func check_steve_phase_dive_into_overlord():
	var game: GameManager = tim_fixture(self)
	game.lan_enabled = false
	var steve: Player = game.players[0]
	var sunny: Player = game.players[4]
	var jackie: Player = game.players[2]
	var next_target: Player = game.players[3]
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	sunny.general_name = "桑尼·泰姆"
	sunny.sunny_time_phase_dive_enabled = true
	jackie.general_name = "杰基·斯特朗"
	game._tim_breath_ask_override = func(_responder, _actor, _skill, _valid): return false
	game._sunny_time_phase_dive_override = func(_actor, _valid): return 2
	game.turn_manager.current_phase = TurnManager.Phase.START
	var current = func(): return true
	game.turn_manager.current_player_idx = sunny.seat_index
	await game._run_sunny_time_phase_dive(sunny, current)
	game.turn_manager.current_player_idx = steve.seat_index
	game.turn_manager.turn_id += 1
	await game._run_sunny_time_phase_dive(steve, current)
	game.turn_manager.current_phase = TurnManager.Phase.PLAY
	var jackie_hp = jackie.hp
	var steve_hp = steve.hp
	await game._play_duel(steve, jackie)
	check(steve.has_steve_borrowed_skill("霸王") and steve.active_phase_dive_mode(game.turn_manager.turn_id) == 0,
		"UB-Q64 Jackie's Overlord changes Steve's skill during the Duel")
	check(jackie.hp == jackie_hp - 2 and steve.hp == steve_hp,
		"UB-Q64 the committed Duel retains its bonus while an empty-handed Jackie responds first")
	var hp = next_target.hp
	await game._play_duel(steve, next_target)
	check(next_target.hp == hp - 1, "UB-Q64 a later Duel does not inherit the previous Duel's bonus")
	await dispose_game(game)

func check_steve_learns_from_english():
	var game: GameManager = tim_fixture(self)
	game.lan_enabled = false
	var philipp: Player = game.players[3]
	var steve: Player = game.players[4]
	var target: Player = game.players[2]
	philipp.general_name = "菲利普·霓虹"
	philipp.philipp_english_enabled = true
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	steve.steve_learned_skill = "èi"
	steve.hand.append(null)
	game.turn_manager.current_player_idx = philipp.seat_index
	game.turn_manager.play_actor_idx = philipp.seat_index
	game._tim_breath_ask_override = func(_responder, _actor, _skill, _valid): return false
	var strike = CardBase.create(CardData.CardSubType.STRIKE)
	var action = game._record_card_action(philipp, strike)
	game._ai_response_override = func(_view, _kind, _options): return -1
	check(await game._before_philipp_english(action, strike.sub_type, [target]) == 0
		and steve.steve_learned_skill == "èi" and not action.philipp_unrespondable,
		"UB-Q54 declining Japanese English keeps the old Study skill and the card response window")
	game._ai_response_override = func(_view, _kind, options): return options[0]
	check(await game._before_philipp_english(action, strike.sub_type, [target]) == 0
		and steve.has_steve_borrowed_skill("日式英语") and steve.hand_size() == 1
		and action.philipp_unrespondable and philipp.philipp_english_round == game.turn_manager.rounds.round_id,
		"UB-Q54 Japanese English teaches Steve before the interception window and then applies once")
	await game._complete_card_actions([action])
	game.turn_manager.current_player_idx = steve.seat_index
	game.turn_manager.play_actor_idx = steve.seat_index
	var steve_strike = CardBase.create(CardData.CardSubType.STRIKE)
	var steve_action = game._record_card_action(steve, steve_strike)
	check(await game._before_philipp_english(steve_action, steve_strike.sub_type, [target]) == 0
		and steve_action.philipp_unrespondable and steve.philipp_english_round == philipp.philipp_english_round,
		"UB-Q54 Steve can use borrowed Japanese English in the same round as Philipp")
	await game._complete_card_actions([steve_action])
	var duel = CardBase.create(CardData.CardSubType.DUEL)
	var second = game._record_card_action(steve, duel)
	check(await game._before_philipp_english(second, duel.sub_type, [target]) == 0 and not second.philipp_unrespondable,
		"UB-Q54 Steve's own once-per-round Japanese English limit still applies")
	await game._complete_card_actions([second])
	await dispose_game(game)

func check_steve_learns_from_shensu():
	for option in [1, 2]:
		var game: GameManager = tim_fixture(self)
		game.lan_enabled = false
		var bill: Player = game.players[0]
		var target: Player = game.players[2]
		var steve: Player = game.players[4]
		bill.general_name = "比尔·盖伊"
		bill.judgment_cards.append(CardBase.create(CardData.CardSubType.LIGHTNING))
		steve.general_name = "史蒂夫·UB"
		steve.steve_learning_enabled = true
		steve.steve_learned_skill = "èi"
		steve.hand.append(null)
		game.turn_manager.current_phase = TurnManager.Phase.START
		game._tim_breath_ask_override = func(_responder, _actor, _skill, _valid): return false
		game._shensu_override = func(): return false
		check(await game._maybe_shensu(bill) == 0 and steve.steve_learned_skill == "èi",
			"UB-Q54 declining Shensu does not change Study")
		game._shensu_override = func(): return true
		game._shensu_option_override = func(): return option
		game._shensu_target_override = func(): return target
		var hp = target.hp
		check(await game._maybe_shensu(bill) == 1 and steve.has_steve_borrowed_skill("神速") and steve.hand_size() == 1
			and game.turn_manager.skip_judge_phase == (option == 1) and target.hp == hp - (1 if option == 1 else 0)
			and game.turn_manager.skip_play_discard_phase == (option == 2) and bill.shensu_penalty == (1 if option == 2 else 0),
			"UB-Q54 each confirmed Shensu branch teaches Steve before interception and applies only its own result")
		game.turn_manager.current_player_idx = steve.seat_index
		game.turn_manager.play_actor_idx = steve.seat_index
		game.turn_manager.turn_id += 1
		game.turn_manager.skip_judge_phase = false
		game.turn_manager.skip_play_discard_phase = false
		steve.judgment_cards.append(CardBase.create(CardData.CardSubType.LIGHTNING))
		hp = target.hp
		check(await game._maybe_shensu(steve) == 1 and target.hp == hp - (1 if option == 1 else 0)
			and game.turn_manager.skip_judge_phase == (option == 1)
			and game.turn_manager.skip_play_discard_phase == (option == 2) and steve.shensu_penalty == (1 if option == 2 else 0),
			"UB-Q65 Steve can use either Shensu branch on his own START")
		if option == 1:
			var tim: Player = game.players[1]
			game._tim_breath_ask_override = func(responder, actor, skill, _valid):
				return responder == tim and actor == steve and skill == "神速"
			game._rps_override = func(actor): return GameManager.RPS_ROCK if actor == tim else GameManager.RPS_SCISSORS
			game._tim_breath_win_override = func(_tim, _actor, _options, _valid): return {"mode": "damage"}
			game.turn_manager.turn_id += 1
			game.turn_manager.skip_judge_phase = false
			hp = target.hp
			check(await game._maybe_shensu(steve) == 1 and steve.has_steve_borrowed_skill("呼吸")
				and target.hp == hp - 1 and game.turn_manager.skip_judge_phase and steve.judgment_cards.size() == 1,
				"UB-Q67 Tim's Breath finishes, then the confirmed Shensu loses no strike or judge skip")
		else:
			game.turn_manager.current_phase = TurnManager.Phase.DRAW
			var hand_before = steve.hand_size()
			check(await game._draw_phase_cards(steve) and steve.hand_size() == hand_before + 2 and steve.shensu_penalty == 1,
				"UB-Q65 the activation turn draws two and keeps the debt")
			game.turn_manager.current_player_idx = bill.seat_index
			await game._learn_steve_skill(bill, "女人")
			game.turn_manager.current_player_idx = steve.seat_index
			game.turn_manager.turn_id += 1
			game._reset_turn_flags()
			hand_before = steve.hand_size()
			check(steve.steve_learned_skill == "女人" and await game._draw_phase_cards(steve)
				and steve.hand_size() == hand_before + 1 and steve.shensu_penalty == 0,
				"UB-Q65 Steve repays the entire debt at the next draw despite changing skills")
			game.turn_manager.turn_id += 1
			hand_before = steve.hand_size()
			check(await game._draw_phase_cards(steve) and steve.hand_size() == hand_before + 2,
				"UB-Q65 normal draws resume after repayment")
		await dispose_game(game)

func check_steve_yingzi_versions():
	var game: GameManager = tim_fixture(self)
	game.lan_enabled = false
	var bill: Player = game.players[0]
	var nathaniel: Player = game.players[3]
	var steve: Player = game.players[4]
	bill.general_name = "比尔·盖伊"
	nathaniel.general_name = "纳撒尼尔·艾尔可霍"
	nathaniel.nathaniel_enabled = true
	nathaniel.nathaniel_slim = true
	nathaniel.max_hp = 2
	nathaniel.hp = 2
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	steve.capture_game_start_state()
	game._tim_breath_ask_override = func(_tim, _actor, _skill, _valid): return false
	var chosen: Array = []
	game._ai_response_override = func(view, skill, options):
		if skill != "nathaniel_yingzi": return -1
		chosen.append(view.actor)
		return options[1]
	game.turn_manager.current_phase = TurnManager.Phase.DRAW
	check(await game._draw_phase_cards(bill) and bill.hand_size() == 3
		and steve.has_steve_yingzi(Player.YingziVersion.BILL),
		"UB-Q70 the native Bill draw teaches the actual draw version")
	game.turn_manager.current_player_idx = steve.seat_index
	game.turn_manager.turn_id += 1
	game.turn_manager.current_phase = TurnManager.Phase.START
	await game._run_nathaniel_start(steve, func(): return true)
	game.turn_manager.current_phase = TurnManager.Phase.DRAW
	check(chosen.is_empty() and await game._draw_phase_cards(steve) and steve.hand_size() == 3,
		"UB-Q70 Bill's borrowed version draws three and offers no max-HP choice")
	game.turn_manager.current_player_idx = nathaniel.seat_index
	game.turn_manager.turn_id += 1
	game.turn_manager.current_phase = TurnManager.Phase.START
	await game._run_nathaniel_start(nathaniel, func(): return true)
	check(nathaniel.max_hp == 3 and steve.has_steve_yingzi(Player.YingziVersion.NATHANIEL),
		"UB-Q70 Nathaniel's native confirmed choice replaces the same-named Bill version")
	game.turn_manager.current_player_idx = steve.seat_index
	game.turn_manager.turn_id += 1
	var previous_max = steve.max_hp
	var previous_hp = steve.hp
	await game._run_nathaniel_start(steve, func(): return true)
	check(chosen == [nathaniel.seat_index, steve.seat_index] and steve.max_hp == previous_max + 1
		and steve.hp == previous_hp and not steve.nathaniel_slim,
		"UB-Q70 Steve can choose the actual max-HP option without inheriting the native form")
	game._ai_response_override = func(_view, _skill, options): return options[0] if not options.is_empty() else -1
	game.turn_manager.turn_id += 1
	await game._run_nathaniel_start(steve, func(): return true)
	game.turn_manager.current_phase = TurnManager.Phase.DRAW
	check(await game._draw_phase_cards(steve) and steve.hand_size() == 6 and steve.max_hp == previous_max + 1,
		"UB-Q70 the other Nathaniel option supplies one extra draw without increasing HP")
	game.turn_manager.current_player_idx = bill.seat_index
	game.turn_manager.turn_id += 1
	await game._draw_phase_cards(bill)
	check(steve.has_steve_yingzi(Player.YingziVersion.BILL), "UB-Q70 same-name replacement also works back to Bill")
	steve.restore_game_start_state()
	check(steve.steve_learned_skill.is_empty() and steve.steve_yingzi_version == Player.YingziVersion.NONE,
		"UB-Q70 Sage restores the original skill and version together")
	await dispose_game(game)

func check_steve_borrowed_prep():
	var game: GameManager = tim_fixture(self)
	game.lan_enabled = false
	game.players[1].tim_breath_enabled = false
	var leo: Player = game.players[1]
	var attacker: Player = game.players[2]
	var steve: Player = game.players[3]
	var target: Player = game.players[4]
	leo.general_name = "里奥·普利威尔"
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	var duel = CardData.CardSubType.DUEL
	var chain = CardData.CardSubType.IRON_CHAIN
	var garden = CardData.CardSubType.PEACH_GARDEN
	var allowed = func(): return true
	var replacements: Array = []
	var prompts: Array = []
	game._prep_replace_override = func(holder, _attacker, _target, current, options):
		prompts.append([holder.seat_index, current])
		var next = garden if holder == leo and current == chain else chain
		return next if options.has(next) else -1

	leo.prep_tokens = 1
	check(await game._maybe_prep_fixed_effect(attacker, target, duel, allowed, replacements) == chain
		and steve.has_steve_borrowed_skill("预习") and steve.prep_tokens == 0,
		"UB-Q71 a confirmed native replacement teaches Prep without sharing a mark")
	game.turn_manager.current_player_idx = steve.seat_index
	game.turn_manager.play_actor_idx = steve.seat_index
	steve.hp = steve.max_hp - 1
	steve.determined_cards.append(CardBase.create(CardData.CardSubType.PEACH))
	await game.play_card(CardData.CardSubType.PEACH)
	check(steve.hp == steve.max_hp and steve.prep_tokens == 1,
		"UB-Q71 a real hand card earns one borrowed Prep mark when settled")

	await game._replace_steve_learned_skill(steve, "女人")
	prompts.clear()
	replacements.clear()
	check(await game._maybe_prep_fixed_effect(attacker, target, duel, allowed, replacements) == duel
		and prompts.is_empty() and steve.prep_tokens == 1,
		"UB-Q71 an inactive borrowed skill retains its existing mark and cannot spend it")
	steve.hp = steve.max_hp - 1
	steve.determined_cards.append(CardBase.create(CardData.CardSubType.PEACH))
	await game.play_card(CardData.CardSubType.PEACH)
	check(steve.hp == steve.max_hp and steve.prep_tokens == 1, "UB-Q71 inactive Prep does not earn marks")

	leo.prep_tokens = 1
	await game._maybe_prep_fixed_effect(attacker, target, duel, allowed, replacements)
	check(steve.has_steve_borrowed_skill("预习") and steve.prep_tokens == 1,
		"UB-Q71 learning Prep again reactivates the retained mark")
	leo.prep_tokens = 1
	prompts.clear()
	replacements.clear()
	check(await game._maybe_prep_fixed_effect(attacker, target, duel, allowed, replacements) == garden
		and prompts == [[steve.seat_index, duel], [leo.seat_index, chain]]
		and replacements == [chain, garden] and steve.prep_tokens == 0 and leo.prep_tokens == 0,
		"UB-Q72 the clockwise next holder replaces first and the next sees the changed trick")

	steve.prep_tokens = 1
	leo.prep_tokens = 1
	prompts.clear()
	replacements.clear()
	game._prep_replace_override = func(holder, _attacker, _target, current, _options):
		prompts.append([holder.seat_index, current])
		return -1 if holder == steve else chain
	check(await game._maybe_prep_fixed_effect(attacker, target, duel, allowed, replacements) == chain
		and prompts == [[steve.seat_index, duel], [leo.seat_index, duel]]
		and replacements == [chain] and steve.prep_tokens == 1 and leo.prep_tokens == 0,
		"UB-Q72 declining preserves the mark and gives the next holder the still-current original trick")
	await dispose_game(game)

func check_steve_borrowed_yes_ah():
	for sacrifice in [false, true]:
		var game: GameManager = tim_fixture(self)
		var steve: Player = game.players[2]
		var native: Player = game.players[3]
		var target: Player = game.players[4]
		var tim: Player = game.players[1]
		steve.general_name = "史蒂夫·UB"
		steve.steve_learning_enabled = true
		native.general_name = "安普提·斯丢皮得"
		game._tim_breath_ask_override = func(_responder, actor, skill, _valid):
			return not sacrifice and actor == steve and skill == "是~啊~"
		check(await game._pay_yes_ah_cost_result(native) == 1
			and steve.has_steve_borrowed_skill("是~啊~") and native.hp == 4,
			"UB borrowed Yes-Ah observes a confirmed native activation")
		var actions: Array[CardActionEvent] = []
		game.card_action_committed.connect(func(action): actions.append(action))
		steve.hp = 1
		game._rescue_choice_override = func(_rescuer, _target, _options): return -1
		if sacrifice:
			game._yes_ah_override = func(): return "skill"
			game._sacrifice_actor_override = func(actor, _target, _amount): return actor == steve
			await game._deal_damage(game.players[0], target, 1, PHYSICAL)
			check(steve.is_dead() and target.hp == target.max_hp and not game._game_over,
				"UB borrowed Yes-Ah protects the original target even when the Sacrifice fee is fatal")
		else:
			var accepted = [false]
			game._nullify_override = func():
				if accepted[0] or game._input_seat != steve.seat_index: return false
				accepted[0] = true
				return true
			tim.determined_cards.append(CardBase.create(CardData.CardSubType.PEACH))
			game._rps_override = func(p): return GameManager.RPS_ROCK if p == tim else GameManager.RPS_SCISSORS
			game._tim_breath_win_override = func(_tim, _actor, _options, _valid):
				return {"mode": "card", "sub": CardData.CardSubType.PEACH}
			check(await game._ask_nullification_chain_result("【决斗】", func(): return true, game.players[0], target)
				== GameManager.NullificationOutcome.NULLIFIED and steve.hp == 1
				and steve.has_steve_borrowed_skill("呼吸") and steve.hand_size() == 0,
				"UB borrowed Yes-Ah settles the fee and Breath rescue before taking the new skill")
		var sub = CardData.CardSubType.SACRIFICE if sacrifice else CardData.CardSubType.NULLIFICATION
		check(actions.filter(func(action):
			return action.actor_body == steve and action.sub_type == sub and action.is_virtual and not action.from_hand
		).size() == 1, "UB borrowed Yes-Ah commits one virtual response without an entity in discard")
		await dispose_game(game)

func check_empty_hand_yes_ah_play():
	for borrowed in [false, true]:
		var game: GameManager = tim_fixture(self)
		var actor: Player = game.players[2]
		var target: Player = game.players[3]
		actor.general_name = "史蒂夫·UB" if borrowed else "安普提·斯丢皮得"
		actor.steve_learning_enabled = borrowed
		if borrowed: actor.steve_learned_skill = "是~啊~"
		actor.hp = 3
		game.turn_manager.current_player_idx = actor.seat_index
		game.turn_manager.play_actor_idx = actor.seat_index
		game._set_input_player(actor)
		game._tim_breath_ask_override = func(_tim, _actor, _skill, _valid): return false
		game._target_confirm_override = func(): return true
		game._duel_respond_override = func(): return false
		game._play_btn.visible = true
		game._sync_all_ui()
		var bridge = LanGameBridge.new()
		root.add_child(bridge)
		bridge.game = game
		var controls = load("res://Test/i05_sally_jiegui_bridge_cases.gd").new()
		var seat = actor.seat_index
		var play: String = controls.token(bridge, seat, game._play_btn.text)
		check(not play.is_empty() and not bridge.submit(0, play) and bridge.submit(seat, play),
			"UB-Q73 an empty-handed owner can open the host play menu with their own token")
		var selector = bridge._root() as CardSelector
		check(selector != null, "UB-Q73 the host opens the normal card selector")
		if selector != null:
			selector.confirmed.emit(CardData.CardSubType.DUEL)
			selector.queue_free()
		await process_frame
		var use: String = controls.token(bridge, seat, "发动【是~啊~】")
		check(controls.token(bridge, seat, "取消（视为没有打出）") != "" and not use.is_empty()
			and bridge.submit(seat, use) and actor.hp == 3,
			"UB-Q73 empty-hand payment offers cancel and waits until a legal target is confirmed")
		await process_frame
		var actions: Array[CardActionEvent] = []
		game.card_action_committed.connect(func(action): actions.append(action))
		check(bridge.submit(seat, bridge.snapshot(seat).targets.get(str(target.seat_index), "")),
			"UB-Q73 the host accepts the selected legal Duel target")
		for i in 3: await process_frame
		check(actor.hp == 2 and target.hp == 4 and actor.hand_size() == 0 and actions.size() == 1
			and actions[0].is_virtual and actions[0].sub_type == CardData.CardSubType.DUEL
			and game.turn_manager.duel_count_this_turn == 1,
			"UB-Q73 the trick costs HP, deals damage, and uses the normal Duel quota")
		game.turn_manager.use_card("duel")
		await game.play_card(CardData.CardSubType.DUEL)
		await game.play_card(CardData.CardSubType.STRIKE)
		check(actor.hp == 2 and actions.size() == 1 and not game._is_targeting,
			"UB-Q73 exhausted Duel and non-trick Strike do not use Yes-Ah")
		bridge.queue_free()
		await dispose_game(game)

func check_steve_borrowed_zhuangsha():
	var game: GameManager = tim_fixture(self)
	var native: Player = game.players[2]
	var steve: Player = game.players[3]
	var source: Player = game.players[0]
	native.general_name = "安普提·斯丢皮得"
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	game._rescue_choice_override = func(_rescuer, _dying, _options): return -1
	var choices: Array[int] = []
	game._rps_override = func(p):
		choices.append(p.seat_index)
		return GameManager.RPS_SCISSORS if p.seat_index < 2 else GameManager.RPS_ROCK
	native.hp = 1
	await game._deal_damage(source, native, 1, PHYSICAL)
	check(native.hp == 1 and steve.has_steve_borrowed_skill("装傻"),
		"UB Study observes the actual native Dumb Luck rescue")
	check(choices.count(native.seat_index) == 4 and choices.count(steve.seat_index) == 1,
		"UB native Dumb Luck settles one contest per opponent, with no replay on ties")
	choices.clear()
	steve.hp = 1
	await game._deal_damage(source, steve, 1, PHYSICAL)
	check(steve.hp == 1 and steve.is_alive() and game._dying_contexts.is_empty()
		and choices.count(steve.seat_index) == 4 and choices.count(native.seat_index) == 1,
		"UB borrowed Dumb Luck saves Steve at two wins out of four without replaying ties")
	await game._replace_steve_learned_skill(steve, "女人")
	choices.clear()
	await game._deal_damage(source, steve, 1, PHYSICAL)
	check(steve.is_dead() and choices.is_empty(), "UB Steve no longer attempts Dumb Luck after changing skills")
	await dispose_game(game)

func check_steve_borrowed_kneel():
	var game: GameManager = tim_fixture(self)
	var bruce: Player = game.players[2]
	var steve: Player = game.players[3]
	var sally: Player = game.players[0]
	bruce.general_name = "布鲁斯·萨维奇"
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	bruce.hp = 3
	steve.hp = 3
	game._tim_breath_ask_override = func(_tim, _actor, _skill, _valid): return false
	var bridge = LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	var controls = load("res://Test/i05_sally_jiegui_bridge_cases.gd").new()
	var bruce_seat = bruce.seat_index
	var steve_seat = steve.seat_index
	check(bridge.submit(bruce_seat, bridge.snapshot(bruce_seat).kneel)
		and bridge.submit(bruce_seat, controls.token(bridge, bruce_seat, "发动"))
		and bruce.is_kneeling() and steve.has_steve_borrowed_skill("下跪"),
		"UB-Q74 confirmed native Kneel teaches Steve before the status is applied")
	var activation: String = bridge.snapshot(steve_seat).kneel
	check(not activation.is_empty() and not bridge.submit(bruce_seat, activation)
		and bridge.submit(steve_seat, activation) and bridge.submit(steve_seat, controls.token(bridge, steve_seat, "发动")),
		"UB-Q74 Steve can activate borrowed Kneel through his owner-only command")
	check(steve.is_kneeling() and steve.kneel_used and steve.hand_limit() == 5 and bridge.input_owner() == sally.seat_index,
		"UB-Q74 borrowed Kneel applies the hand limit and restores the turn's input owner")
	var stale_release: String = bridge.snapshot(steve_seat).kneel
	await game._learn_steve_skill(sally, "女人")
	check(steve.is_kneeling() and steve.kneel_used and steve.hand_limit() == 5
		and not game.get_trick_targets(sally, CardData.CardSubType.DUEL).has(steve)
		and bridge.snapshot(steve_seat).kneel.is_empty() and not bridge.submit(steve_seat, stale_release),
		"UB-Q74 changing skills preserves protection and expires the release command")
	await game._learn_steve_skill(bruce, "下跪")
	check(bridge.submit(steve_seat, bridge.snapshot(steve_seat).kneel)
		and bridge.submit(steve_seat, controls.token(bridge, steve_seat, "解除")),
		"UB-Q74 learning the skill again makes release available")
	check(not steve.is_kneeling() and steve.kneel_used and steve.hand_limit() == 3
		and bridge.snapshot(steve_seat).kneel.is_empty(),
		"UB-Q74 releasing borrowed Kneel does not refresh its limited use")
	bridge.queue_free()
	await dispose_game(game)

func check_steve_borrowed_kaiwen_ping():
	var game: GameManager = tim_fixture(self)
	var native: Player = game.players[2]
	var steve: Player = game.players[3]
	var target: Player = game.players[4]
	native.general_name = "凯文·罗本"
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	steve.steve_learned_skill = "女人"
	game._kaiwen_override = func(): return false
	game._tim_breath_ask_override = func(_tim, _actor, _skill, _valid): return false
	await game._deal_damage(target, native, 1, PHYSICAL)
	check(steve.has_steve_borrowed_skill("女人"), "UB a declined Kevin prompt does not change Study")
	game._kaiwen_override = func(): return true
	var prompts: Array[Player] = []
	game._rps_override = func(p):
		prompts.append(p)
		return GameManager.RPS_ROCK
	await game._deal_damage(target, native, 1, PHYSICAL)
	check(steve.has_steve_borrowed_skill("你个壊货") and prompts == [native, target] and native.hand_size() == 0,
		"UB a confirmed native Kevin reaction teaches Steve, and a tie has no reward or replay")
	prompts.clear()
	game._rps_override = func(p):
		prompts.append(p)
		return GameManager.RPS_SCISSORS if p == target and prompts.size() == 4 else GameManager.RPS_ROCK
	await game._deal_damage(steve, target, 2, PHYSICAL)
	check(target.hp == 3 and prompts == [steve, target, steve, target] and steve.hand_size() == 2,
		"UB Steve uses borrowed Kevin on each actual damage point and draws only for the win")
	await dispose_game(game)

func check_steve_borrowed_bruce_passives():
	var game: GameManager = tim_fixture(self)
	var bruce: Player = game.players[0]
	var steve: Player = game.players[2]
	var target: Player = game.players[4]
	bruce.general_name = "布鲁斯·萨维奇"
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	steve.steve_learned_skill = "预习"
	bruce.hp = 3
	bruce.equip_card_to_slot("weapon", CardBase.create(CardData.CardSubType.LIANNU))
	bruce.hand.assign([null, null])
	target.hand.append(null)
	game._dodge_override = func(): return true
	await game.execute_card_on_target(target, CardData.CardSubType.STRIKE)
	check(steve.has_steve_borrowed_skill("预习") and target.hp == 5,
		"UB-Q75 an evaded strike does not teach Rage despite a positive declaration bonus")
	game._dodge_override = func(): return false
	await game.execute_card_on_target(target, CardData.CardSubType.STRIKE)
	check(steve.has_steve_borrowed_skill("暴怒") and target.hp == 2,
		"UB-Q75 committed Rage damage teaches Steve and preserves native damage")
	steve.hp = 4
	steve.hand.append(null)
	game.turn_manager.current_player_idx = steve.seat_index
	game.turn_manager.play_actor_idx = steve.seat_index
	game._duel_respond_override = func(): return false
	await game.execute_card_on_target(bruce, CardData.CardSubType.DUEL)
	check(bruce.hp == 1 and steve.has_steve_borrowed_skill("暴怒"),
		"UB-Q75 borrowed Rage adds Steve's own missing HP in Duel")

	bruce.hand.assign([null, null])
	game.turn_manager.current_player_idx = bruce.seat_index
	game.turn_manager.play_actor_idx = bruce.seat_index
	game.turn_manager.current_phase = TurnManager.Phase.DISCARD
	game.turn_manager.phase_changed.disconnect(game._on_phase_changed)
	check(bruce.hand_limit() == 0 and steve.has_steve_borrowed_skill("暴怒"),
		"UB-Q76 health loss and hand-limit queries do not teach the skill")
	var skills_before_payment: Array[String] = []
	game._hand_discard_override = func(snapshot, count, _mandatory):
		skills_before_payment.append(steve.steve_learned_skill)
		return snapshot.defaults(count)
	await game._do_discard(bruce.seat_index)
	check(bruce.hand_size() == 0 and skills_before_payment == ["暴怒", "暴怒"]
		and steve.has_steve_borrowed_skill("无谋") and steve.hand_limit() == 0,
		"UB-Q76 ordinary excess is discarded first and actual extra discard teaches Wumou")
	await game._replace_steve_learned_skill(steve, "预习")
	check(steve.hand_limit() == 4, "UB-Q76 changing skills restores Steve's ordinary hand limit")
	await dispose_game(game)

func check_steve_borrowed_paixiong():
	var game: GameManager = tim_fixture(self)
	var native: Player = game.players[3]
	var steve: Player = game.players[2]
	var source: Player = game.players[0]
	native.general_name = "史蒂芬·彼特先斯"
	native.hand.append(null)
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	game._tim_breath_ask_override = func(_tim, _actor, _skill, _valid): return false
	game._paixiong_override = func(): return true
	await game._deal_damage(source, native, 1, PHYSICAL)
	check(native.hp == 5 and steve.has_steve_borrowed_skill("拍胸脯"),
		"UB a confirmed native Chest Pat teaches Steve and protects against an empty-handed source")
	source.hand.assign([null, null])
	await game._deal_damage(source, steve, 3, PHYSICAL)
	check(steve.hp == 2 and source.hand_size() == 1,
		"UB paying one card allows all three damage through borrowed Chest Pat")
	game._hand_discard_override = func(_snapshot, _count, _mandatory): return []
	await game._deal_damage(source, steve, 3, PHYSICAL)
	check(steve.hp == 2 and source.hand_size() == 1,
		"UB declining the payment prevents the entire damage without moving the remaining card")
	await game._replace_steve_learned_skill(steve, "无谋")
	await game._deal_damage(source, steve, 1, PHYSICAL)
	check(steve.hp == 1 and source.hand_size() == 1, "UB a different borrowed skill cannot offer Chest Pat")
	await dispose_game(game)

func check_steve_cannot_learn_bare_running():
	var game: GameManager = tim_fixture(self)
	var attacker: Player = game.players[0]
	var kevin: Player = game.players[1]
	var steve: Player = game.players[2]
	var target: Player = game.players[4]
	kevin.general_name = "凯文·罗本"
	kevin.tim_breath_enabled = false
	var kevin_hp = kevin.hp
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	steve.steve_learned_skill = "预习"
	attacker.hand.append(null)
	game._target_confirm_override = func(): return true
	await game.play_card(CardData.CardSubType.STRIKE)
	check(game._is_targeting and not game._get_strike_targets(attacker).has(kevin)
		and game._get_strike_targets(attacker).has(target),
		"UB-Q77 persistent Bare Running excludes Kevin in the actual Strike target picker")
	await game._on_target_click(kevin)
	check(attacker.hand_size() == 1 and game._is_targeting and steve.has_steve_borrowed_skill("预习"),
		"UB-Q77 clicking the excluded target neither spends the card nor triggers Study")
	await game._on_target_click(target)
	check(target.hp == 4 and kevin.hp == kevin_hp and attacker.hand_size() == 0
		and steve.has_steve_borrowed_skill("预习"),
		"UB-Q77 striking a different legal target leaves Steve's previous skill in place")
	await dispose_game(game)

func check_steve_borrowed_gay():
	var game: GameManager = tim_fixture(self)
	var bill: Player = game.players[0]
	var steve: Player = game.players[2]
	var target: Player = game.players[4]
	bill.general_name = "比尔·盖伊"
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	steve.steve_learned_skill = "预习"
	bill.hp = 3
	steve.hp = 3
	target.hp = 2
	bill.hand.assign([null, null])
	steve.hand.assign([null, null])
	game._gay_x_override = func(): return 1
	game._tim_breath_ask_override = func(_tim, _actor, _skill, _valid): return false
	game._hand_discard_override = func(_snapshot, _count, _mandatory): return []
	await game._execute_gay(bill, target)
	check(steve.has_steve_borrowed_skill("预习") and bill.hp == 3 and bill.hand_size() == 2
		and target.hp == 2 and not game._gay_used,
		"UB cancelling the Gay fee leaves Study, hands, HP and the phase use unchanged")
	game._hand_discard_override = func(snapshot, count, _mandatory): return snapshot.defaults(count)
	await game._execute_gay(bill, target)
	check(steve.has_steve_borrowed_skill("Gay") and bill.hand_size() == 1 and bill.hp == 4 and target.hp == 3,
		"UB Bill confirms actual payment before Steve learns Gay")
	var seat = steve.seat_index
	game.turn_manager.current_player_idx = seat
	game.turn_manager.play_actor_idx = seat
	game._set_input_player(steve)
	game._open_player_detail(steve)
	var bridge = LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	var actions: Array = bridge.snapshot(seat).controls.filter(func(control): return control.text.begins_with("· 【Gay】"))
	var skill: String = actions[0].id if actions.size() == 1 else ""
	check(not skill.is_empty() and not bridge.submit(bill.seat_index, skill) and bridge.submit(seat, skill)
		and game._is_gay_targeting, "UB Steve has an actor-owned menu command for borrowed Gay")
	check(bridge.submit(seat, bridge.snapshot(seat).targets.get(str(target.seat_index), ""))
		and steve.hand_size() == 1 and steve.hp == 4 and target.hp == 4 and game._gay_used,
		"UB borrowed Gay selects a legal target and heals both once for one paid card")
	await game._execute_gay(steve, target)
	check(steve.hand_size() == 1 and steve.hp == 4 and target.hp == 4,
		"UB borrowing Gay still respects the once-per-play-phase quota")
	bridge.queue_free()
	await dispose_game(game)

func check_steve_borrowed_homophobia():
	var game: GameManager = tim_fixture(self)
	var heinrich: Player = game.players[0]
	var bill: Player = game.players[1]
	var steve: Player = game.players[3]
	var target: Player = game.players[4]
	heinrich.general_name = "海因里希·迷因"
	heinrich.heinrich_homophobia_enabled = true
	bill.general_name = "比尔·盖伊"
	bill.tim_breath_enabled = false
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	steve.steve_learned_skill = "预习"
	heinrich.hp = 4
	steve.hp = 4
	check(not game._gay_target_valid(bill, heinrich) and game._gay_target_valid(bill, steve)
		and steve.has_steve_borrowed_skill("预习"),
		"UB the persistent Gay targeting immunity alone does not trigger Study")
	var bridge = LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	var controls = load("res://Test/i05_sally_jiegui_bridge_cases.gd").new()
	var attack = load("res://Test/i05_heinrich_strike_cases.gd").new()
	for actor in [heinrich, steve]:
		var seat: int = actor.seat_index
		game.turn_manager.current_player_idx = seat
		game.turn_manager.play_actor_idx = seat
		game._set_input_player(actor)
		actor.hand.append(null)
		var finished: Array = []
		attack.attack(game, target, finished)
		await process_frame
		var token: String = controls.token(bridge, seat, "发动恐同")
		check(not token.is_empty() and not bridge.submit(bill.seat_index, token) and bridge.submit(seat, token),
			"UB native and borrowed Homophobia use the same actor-owned confirmation")
		for i in 3: await process_frame
		check(finished == [true] and actor.hand_size() == 1 and steve.has_steve_borrowed_skill("恐同")
			and not game._gay_target_valid(bill, steve),
			"UB accepting Homophobia draws one against an empty hand and Study gains the whole skill")
	check(target.hp == 3, "UB both Strikes continue normally after Homophobia settles")
	await game._replace_steve_learned_skill(steve, "预习")
	check(game._gay_target_valid(bill, steve), "UB changing skills removes the borrowed targeting immunity")
	bridge.queue_free()
	await dispose_game(game)

func check_steve_borrowed_meme():
	var game: GameManager = tim_fixture(self)
	var steve: Player = game.players[0]
	var heinrich: Player = game.players[1]
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	heinrich.general_name = "海因里希·迷因"
	heinrich.tim_breath_enabled = false
	heinrich.heinrich_meme_enabled = true
	heinrich.max_hp = 8
	heinrich.hp = 8
	steve.equip_card_to_slot("weapon", CardBase.create(CardData.CardSubType.ZHUGE_LIANNU))
	for i in 3: heinrich.determined_cards.append(CardBase.create(CardData.CardSubType.DODGE))
	game._dodge_override = func(): return true
	game._aoe_override = func(): return true
	for i in 2:
		steve.hand.append(null)
		await game.execute_card_on_target(heinrich, CardData.CardSubType.STRIKE)
	check(heinrich.hp == 8 and heinrich.hand_size() == 1 and steve.heinrich_meme_counter.count(CardData.CardSubType.STRIKE) == 0,
		"UB-Q78 two genuine Strikes before learning are never recorded for borrowed Meme")
	var bridge = LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	var controls = load("res://Test/i05_sally_jiegui_bridge_cases.gd").new()
	var finished: Array = []
	var volley = func():
		await game.play_card(CardData.CardSubType.VOLLEY_OF_ARROWS)
		finished.append(true)
	steve.hand.append(null)
	volley.call()
	await process_frame
	check(bridge.submit(heinrich.seat_index, controls.token(bridge, heinrich.seat_index, "发动玩烂梗")),
		"UB-Q78 Heinrich activates through the host on the third Dodge this turn")
	for i in 3: await process_frame
	check(finished == [true] and heinrich.heinrich_meme_uses == 1 and steve.has_steve_borrowed_skill("玩烂梗"),
		"UB-Q78 Steve learns from the actual confirmed native Meme reaction")

	game._dodge_override = func(): return false
	steve.hand.append(null)
	await game.execute_card_on_target(heinrich, CardData.CardSubType.STRIKE)
	check(steve.heinrich_meme_counter.count(CardData.CardSubType.STRIKE) == 1 and steve.heinrich_meme_uses == 0,
		"UB-Q78 the third Strike of the turn is only the first after acquiring Meme")
	game.turn_manager.use_card("aoe")
	check(game._can_use_attack_aoe(steve), "UB borrowed Meme grants the existing extra AOE use")
	await game._replace_steve_learned_skill(steve, "预习")
	check(not game._can_use_attack_aoe(steve), "UB the extra AOE use is inactive after changing skills")
	steve.hand.append(null)
	await game.execute_card_on_target(heinrich, CardData.CardSubType.STRIKE)
	await game._learn_steve_skill(heinrich, "玩烂梗")
	check(steve.heinrich_meme_counter.count(CardData.CardSubType.STRIKE) == 1,
		"UB learning back preserves prior eligible counts but ignores uses during inactivity")
	steve.hand.append(null)
	await game.execute_card_on_target(heinrich, CardData.CardSubType.FIRE_STRIKE)
	var strike = load("res://Test/i05_heinrich_strike_cases.gd").new()
	finished.clear()
	steve.hand.append(null)
	strike.attack(game, heinrich, finished)
	await process_frame
	check(bridge.submit(steve.seat_index, controls.token(bridge, steve.seat_index, "发动玩烂梗")),
		"UB-Q78 the third eligible Strike has an owner-only Meme confirmation")
	for i in 3: await process_frame
	check(finished == [true] and steve.heinrich_meme_uses == 1
		and steve.heinrich_meme_counter.count(CardData.CardSubType.STRIKE) == 3 and heinrich.hp == 3,
		"UB borrowed Meme settles before the paid Strike and uses the original grouped Strike counter")
	bridge.queue_free()
	await dispose_game(game)

func check_steve_borrowed_lieqi():
	var game: GameManager = tim_fixture(self)
	var steve: Player = game.players[0]
	var b: Player = game.players[1]
	var c: Player = game.players[2]
	var sally: Player = game.players[3]
	var d: Player = game.players[4]
	for p in game.players:
		p.max_hp = 9
		p.hp = 9
	b.tim_breath_enabled = false
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	sally.general_name = "萨利·赛克斯"
	sally.sally_lieqi_enabled = true
	await game._deal_damage(steve, b, 1, PHYSICAL)
	await game._deal_damage(c, steve, 1, PHYSICAL)
	check(b.hp == 8 and steve.hp == 8 and steve.sally_first_dealt.is_empty() and not steve.sally_first_taken,
		"UB-Q79 damage before learning does not consume either first-damage condition")
	await game._deal_damage(sally, d, 1, PHYSICAL)
	check(d.hp == 7 and steve.has_steve_borrowed_skill("猎奇"),
		"UB-Q79 the native source bonus teaches Study when damage commits")
	await game._deal_damage(steve, b, 1, PHYSICAL)
	await game._deal_damage(c, steve, 1, PHYSICAL)
	check(b.hp == 6 and steve.hp == 6 and steve.sally_first_taken,
		"UB-Q79 Steve gets both first-damage bonuses after acquisition")
	await game._replace_steve_learned_skill(steve, "预习")
	await game._deal_damage(c, sally, 1, PHYSICAL)
	check(sally.hp == 7 and steve.has_steve_borrowed_skill("猎奇"),
		"UB-Q79 the native recipient bonus also teaches Study")
	await game._deal_damage(steve, b, 1, PHYSICAL)
	await game._deal_damage(c, steve, 1, PHYSICAL)
	await game._deal_damage(steve, d, 1, PHYSICAL)
	check(b.hp == 5 and steve.hp == 5 and d.hp == 5,
		"UB-Q79 reacquisition preserves consumed conditions and keeps a separate first hit for another target")
	await dispose_game(game)

func check_steve_learned_awakening():
	for starts_empty in [false, true]:
		var game: GameManager = tim_fixture(self)
		game.lan_enabled = false
		game.players[1].tim_breath_enabled = false
		var stephen: Player = game.players[3]
		var steve: Player = game.players[4]
		stephen.general_name = "史蒂芬·彼特先斯"
		stephen.max_hp = 3
		stephen.hp = 3
		steve.general_name = "史蒂夫·UB"
		steve.steve_learning_enabled = true
		steve.max_hp = 4
		steve.hp = 4
		steve.capture_game_start_state()
		if not starts_empty: steve.determined_cards.append(CardBase.create(CardData.CardSubType.STRIKE))
		var immunity_choices: Array[int] = [2, 1]
		game._awaken_pick_override = func(): return immunity_choices.pop_front()
		var source = await game._await_hand_awakening(stephen)
		check(source == 0 and stephen.awake_choice == 2 and steve.steve_learned_skill == "觉醒"
			and (steve.awake_choice == 1 if starts_empty else steve.awake_choice == 0),
			"UB-Q2a Steve learns Awakening and never copies Stephen's immunity")
		if not starts_empty:
			steve.determined_cards.clear()
			await game._await_hand_awakening(steve)
		check(steve.awoken and steve.max_hp == 3 and steve.hp == 3 and steve.hand_size() == 2
			and game._awake_blocks(steve, 1) and not game._awake_blocks(steve, 2),
			"UB-Q2a Steve awakens on his own hand condition and chooses his own immunity")
		var sally: Player = game.players[2]
		sally.general_name = "萨利·赛克斯"
		sally.sally_woman_enabled = true
		sally.determined_cards.append(CardBase.create(CardData.CardSubType.STRIKE))
		game.turn_manager.current_player_idx = sally.seat_index
		game.turn_manager.play_actor_idx = sally.seat_index
		await game._perform_sally_woman(sally, game.players[1])
		check(steve.steve_learned_skill == "女人" and game._awake_blocks(steve, 1)
			and game._benny_supported_skill_losses(steve) == ["学习", "复习"],
			"UB-Q6 and UB-Q34 preserve the chosen immunity while limiting Slander options")
		steve.restore_game_start_state()
		check(steve.max_hp == 4 and not game._awake_blocks(steve, 1) and not steve.awoken,
			"UB-Q6 Sage removes Steve's personal Awakening effects with the original snapshot")
		await dispose_game(game)

func check_steve_dual_overlord_duel():
	for scenario in ["jackie_attacks", "steve_attacks", "first_duel"]:
		var steve_attacks = scenario == "steve_attacks"
		var first_duel = scenario == "first_duel"
		var game: GameManager = tim_fixture(self, 5 if first_duel else 6)
		game.lan_enabled = false
		var jackie: Player = game.players[1]
		var steve: Player = game.players[4]
		jackie.general_name = "杰基·斯特朗"
		jackie.tim_breath_enabled = false
		steve.general_name = "史蒂夫·UB"
		steve.steve_learning_enabled = true
		steve.steve_learned_skill = "女人" if first_duel else "霸王"
		var attacker = steve if steve_attacks else jackie
		var defender = jackie if steve_attacks else steve
		game.turn_manager.current_player_idx = attacker.seat_index
		game.turn_manager.play_actor_idx = attacker.seat_index
		for body in [steve, jackie]:
			for i in 2: body.determined_cards.append(CardBase.create(CardData.CardSubType.STRIKE))
		game._ai_response_override = func(_view, _kind, options): return options[0]
		game._steve_review_override = func(_p, _card, _allowed): return -1
		var strikes: Array[Player] = []
		game.card_action_committed.connect(func(event: CardActionEvent):
			if event.kind == CardActionEvent.Kind.RESPONSE and event.sub_type == CardData.CardSubType.STRIKE:
				strikes.append(event.actor_body))
		check(attacker.attack_distance_to(defender) == (2 if first_duel else 3) and game._get_duel_targets(attacker).has(defender),
			"UB-Q16 a held Overlord gives either attacker its normal unlimited Duel distance")
		var attacker_hp = attacker.hp
		var defender_hp = defender.hp
		await game._play_duel(attacker, defender)
		if first_duel:
			check(steve.has_steve_borrowed_skill("霸王"), "UB-Q17 Steve learns Overlord in the initial Duel")
		check(strikes == [defender, defender, attacker, attacker],
			"UB-Q16 the Duel target answers first and each side responds with two Strikes")
		check(defender.hp == defender_hp - 1 and attacker.hp == attacker_hp
			and steve.hand_size() == 0 and jackie.hand_size() == 0,
			"UB-Q16 after two complete responses the next failure damages only the defender")
		for i in 2: game.turn_manager.use_card("duel")
		check(game._trick_quota_available(attacker, CardData.CardSubType.DUEL),
			"UB-Q16 a held Overlord permits the third Duel")
		game.turn_manager.use_card("duel")
		check(not game._trick_quota_available(attacker, CardData.CardSubType.DUEL),
			"UB-Q16 a held Overlord caps Duel at three")
		await dispose_game(game)

func check_steve_suspended_overlord():
	var game: GameManager = tim_fixture(self)
	game.lan_enabled = false
	var attacker: Player = game.players[2]
	var steve: Player = game.players[4]
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	steve.steve_learned_skill = "霸王"
	game.turn_manager.current_player_idx = attacker.seat_index
	game.turn_manager.play_actor_idx = attacker.seat_index
	game._ai_response_override = func(_view, _kind, options): return options[0]
	game._steve_review_override = func(_p, _card, _allowed): return -1
	var strikes: Array[Player] = []
	game.card_action_committed.connect(func(event: CardActionEvent):
		if event.kind == CardActionEvent.Kind.RESPONSE and event.sub_type == CardData.CardSubType.STRIKE:
			strikes.append(event.actor_body))
	check(game._apply_benny_skill_loss(steve, "学习") and steve.steve_learned_skill == "霸王"
		and not game._has_duel_overlord(steve),
		"UB-Q37 suppressing Study disables borrowed Overlord while retaining the recorded skill")
	for body in [steve, attacker]:
		for i in 2: body.determined_cards.append(CardBase.create(CardData.CardSubType.STRIKE))
	await game._play_duel(attacker, steve)
	check(strikes == [steve, attacker, steve, attacker],
		"UB-Q37 a Duel under suspended Study starts at the target and asks one Strike at a time")
	game.turn_manager.turn_id += 1
	game._expire_benny_skill_losses(attacker)
	check(game._has_duel_overlord(steve), "UB-Q37 Overlord automatically returns after normal START expiry")
	strikes.clear()
	for i in 2: attacker.determined_cards.append(CardBase.create(CardData.CardSubType.STRIKE))
	steve.determined_cards.append(CardBase.create(CardData.CardSubType.STRIKE))
	await game._play_duel(attacker, steve)
	check(strikes == [attacker, attacker, steve],
		"UB-Q37 a Duel after restoration asks the attacker to answer with two Strikes first")
	await dispose_game(game)

func check_steve_opening_dragon_egg():
	for chris_present in [false, true]:
		var game: GameManager = tim_fixture(self)
		var chris: Player = game.players[3]
		var steve: Player = game.players[4]
		if chris_present: chris.general_name = "克里斯·西弗"
		steve.general_name = "史蒂夫·UB"
		steve.steve_learning_enabled = true
		steve.capture_game_start_state()
		game._grant_initial_dragon_eggs()
		check(chris.fire_dragon_eggs == (1 if chris_present else 0)
			and steve.fire_dragon_eggs == (1 if chris_present else 0)
			and steve.has_steve_borrowed_skill("火龙") == chris_present,
			"UB-Q8 Steve receives a separate opening egg and Dragon skill only alongside Chris")
		steve.steve_learned_skill = "女人"
		steve.fire_dragon_eggs = 0
		game._grant_initial_dragon_eggs()
		check(steve.steve_learned_skill == "女人" and steve.fire_dragon_eggs == 0,
			"UB-Q8 a duplicate setup call cannot re-grant the opening skill or egg")
		steve.restore_game_start_state()
		check(steve.fire_dragon_eggs == (1 if chris_present else 0)
			and steve.has_steve_borrowed_skill("火龙") == chris_present,
			"UB-Q8 the snapshot reflects the opening skill and egg")
		await dispose_game(game)

func check_steve_dragon_actions():
	for breath in [false, true]:
		var game: GameManager = tim_fixture(self)
		var steve: Player = game.players[0]
		var chris: Player = game.players[3]
		steve.general_name = "史蒂夫·UB"
		steve.steve_learning_enabled = true
		chris.general_name = "克里斯·西弗"
		game._grant_initial_dragon_eggs()
		for i in 3: steve.determined_cards.append(CardBase.create(CardData.CardSubType.STRIKE))
		var costs: Array = []
		game._tim_breath_ask_override = func(_tim, actor, skill, _valid):
			if actor == steve and skill == "火龙":
				costs.append([steve.fire_dragon_eggs, steve.hand_size(), game.unit_registry.turn_units().size()])
				return breath
			return false
		game._rps_override = func(p):
			return GameManager.RPS_SCISSORS if p == steve else GameManager.RPS_ROCK
		game._tim_breath_win_override = func(_t, _a, _o, _v): return {"mode":"damage"}
		check(game._can_summon_dragon(steve) and await game._perform_summon_dragon(steve) == 1,
			"UB-Q9/Q18 Steve hatches with his opening skill, including after a paid Breath")
		var dragons = game.unit_registry.turn_units()
		check(costs == [[0, 0, 0]] and dragons.size() == 1
			and game.unit_registry.entry(game.unit_registry.id_for(dragons[0])).summoner == steve
			and steve.steve_learned_skill == ("呼吸" if breath else "火龙"),
			"UB-Q18 Breath observes paid costs and the original summon still creates Steve's dragon")
		if breath and dragons.size() == 1:
			var dragon: Player = dragons[0]
			var id = game.unit_registry.id_for(dragon)
			var turns = game.turn_manager
			var phases: Array = []
			turns.phase_changed.disconnect(game._on_phase_changed)
			turns.phase_changed.connect(func(_old, phase, _seat):
				if turns.current_unit_id == id: phases.append(phase))
			turns.phase_changed.connect(game._on_phase_changed)
			game._medicine_choice_override = func(_p, _choices): return "cancel"
			game.end_play_phase()
			check(game._play_actor() == game.players[1] and game.fire_dragon_state.turn_count(id) == 1
				and phases.has(TurnManager.Phase.JUDGE) and phases.has(TurnManager.Phase.DRAW)
				and phases.has(TurnManager.Phase.DISCARD) and not phases.has(TurnManager.Phase.PLAY),
				"UB-Q10 the existing dragon judges, draws and discards without a play stage")
			for i in range(1, 5):
				game._play_actor().hand.clear()
				game.end_play_phase()
			steve.hand.clear()
			game.end_play_phase()
			check(game.fire_dragon_state.turn_count(id) == 2 and steve.fire_dragon_eggs == 0,
				"UB-Q10 a suppressed dragon does not grant its second-turn egg")
			steve.steve_learned_skill = "火龙"
			for i in range(1, 5):
				game._play_actor().hand.clear()
				game.end_play_phase()
			steve.hand.clear()
			game.end_play_phase()
			check(game._play_actor() == dragon and game.fire_dragon_state.turn_count(id) == 3
				and steve.fire_dragon_eggs == 0, "UB-Q10 a restored dragon plays without a catch-up egg")
		steve.hp = 0
		steve.fire_dragon_eggs = 1
		steve.steve_learned_skill = "女人"
		game._egg_rescue_turns[steve] = steve
		check(not game._rescue_options(steve, steve).has(GameManager.RESCUE_EGG)
			and steve.fire_dragon_eggs == 1, "UB-Q11 a retained egg is unavailable after changing skills")
		steve.steve_learned_skill = "火龙"
		game._tim_breath_ask_override = func(_t, _a, _s, _v): return false
		check(await game._use_rescue_card(steve, steve, GameManager.RESCUE_EGG)
			and steve.hp == 2 and steve.fire_dragon_eggs == 0,
			"UB-Q11 holding Fire Dragon permits egg payment in Steve's own rescue window")
		await dispose_game(game)

func check_steve_sao_preemption():
	for scenario in ["steve_first", "amputee_first", "decline_first", "learns_now"]:
		var game: GameManager = tim_fixture(self)
		game.lan_enabled = false
		game.players[1].tim_breath_enabled = false
		var steve: Player = game.players[3] if scenario == "amputee_first" else game.players[1]
		var amputee: Player = game.players[1] if scenario == "amputee_first" else game.players[3]
		var equipper: Player = game.players[2]
		steve.general_name = "史蒂夫·UB"
		steve.steve_learning_enabled = true
		amputee.general_name = "安普提·斯丢皮得"
		game.turn_manager.current_player_idx = amputee.seat_index
		game.turn_manager.play_actor_idx = amputee.seat_index
		amputee.hand.append(null)
		game._sao_type_override = func(): return "weapon"
		await game._do_sao_hide(amputee, false)
		var original = amputee.get_hidden_equipment_card("weapon")
		check(original != null and steve.has_steve_borrowed_skill("苕"),
			"UB-Q19 native Sao activates on a real paid hide and is learned")
		var received = CardBase.create(CardData.CardSubType.HIDDEN_EQUIPMENT)
		received.hidden_category = "weapon"
		if scenario == "learns_now":
			steve.steve_learned_skill = "女人"
		else:
			steve.equip_hidden_card_to_slot("weapon", received)
		game.turn_manager.current_player_idx = equipper.seat_index
		game.turn_manager.play_actor_idx = equipper.seat_index
		equipper.hand.append(null)
		var calls: Array[bool] = []
		game._sao_reveal_override = func():
			calls.append(true)
			return scenario != "decline_first" or calls.size() == 2
		var sub = CardData.CardSubType.QILING_BOW
		var winner = steve if scenario == "steve_first" else amputee
		var blocked = await game._try_sao_preempt(equipper, sub, "weapon")
		check(blocked and winner.get_equipment_card("weapon") == (received if winner == steve else original)
			and winner.get_equipment_card("weapon").sub_type == sub and equipper.hand_size() == 1
			and calls.size() == (2 if scenario == "decline_first" else 1),
			"UB-Q19 seat priority, declining, or learning on native activation: " + scenario)
		check(steve.has_steve_borrowed_skill("苕"), "UB-Q19 a successful native preemption is learned")
		await dispose_game(game)

func check_steve_paid_sao_declaration():
	for breath in [false, true]:
		var game: GameManager = tim_fixture(self)
		game.lan_enabled = false
		var steve: Player = game.players[4]
		steve.general_name = "史蒂夫·UB"
		steve.steve_learning_enabled = true
		steve.steve_learned_skill = "苕"
		game.turn_manager.current_player_idx = steve.seat_index
		game.turn_manager.play_actor_idx = steve.seat_index
		var original = CardBase.create(CardData.CardSubType.QILING_BOW)
		steve.determined_cards.append(original)
		game._sao_type_override = func(): return "weapon"
		var windows: Array = []
		game._tim_breath_ask_override = func(_tim, actor, skill, _valid):
			if actor == steve and skill == "苕":
				windows.append([steve.hand_size(), steve.has_hidden_equip()])
				return breath
			return false
		game._rps_override = func(p):
			return GameManager.RPS_SCISSORS if p == steve else GameManager.RPS_ROCK
		game._tim_breath_win_override = func(_t, _a, _o, _v): return {"mode":"damage"}
		var completed: Array = []
		game.card_action_completed.connect(func(event: CardActionEvent):
			if event.actor_body == steve:
				completed.append([event.card, event.sub_type, steve.get_hidden_equipment_card("weapon")]))
		await game._do_sao_hide(steve, false)
		check(windows == [[0, false]] and steve.hand_size() == 0,
			"UB-Q20 Breath opens after the original fee but before the weapon enters its slot")
		check(steve.steve_learned_skill == ("呼吸" if breath else "苕")
			and (steve.get_equipment_card("weapon") if breath else steve.get_hidden_equipment_card("weapon")) == original,
			"UB-Q20 the same physical weapon enters its slot and losing Sao forces declaration")
		check(completed == [[original, CardData.CardSubType.HIDDEN_EQUIPMENT, original]]
			and not game.deck._discard.has(original),
			"UB-Q20 the original hidden action completes before forced declaration of the same card")
		await dispose_game(game)

func check_steve_review_second_duel_strike():
	var game: GameManager = tim_fixture(self)
	game.lan_enabled = false
	var jackie: Player = game.players[1]
	var steve: Player = game.players[4]
	jackie.general_name = "杰基·斯特朗"
	jackie.tim_breath_enabled = false
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	game.turn_manager.current_player_idx = jackie.seat_index
	game.turn_manager.play_actor_idx = jackie.seat_index
	game._ai_response_override = func(_view, _kind, options): return options[0]
	var events: Array[CardActionEvent] = []
	game.card_action_completed.connect(func(event: CardActionEvent):
		if event.actor_body == steve and event.kind == CardActionEvent.Kind.RESPONSE:
			events.append(event))
	var offered: Array[CardBase] = []
	game._steve_review_override = func(_p, card, allowed):
		if not allowed.call(): return -1
		offered.append(card)
		return -1 if offered.size() == 1 else 0
	var rounds = game.turn_manager.rounds
	for attempt in range(3):
		events.clear()
		var strike = CardBase.create(CardData.CardSubType.FIRE_STRIKE if attempt == 1 else CardData.CardSubType.STRIKE)
		steve.determined_cards.append(strike)
		var steve_hp = steve.hp
		var jackie_hp = jackie.hp
		await game._play_duel(jackie, steve)
		check(events.size() == (2 if attempt == 1 else 1) and offered.size() == mini(attempt + 1, 2)
			and steve.hp == steve_hp - (0 if attempt == 1 else 1)
			and jackie.hp == jackie_hp - (1 if attempt == 1 else 0),
			"UB-Q4/Q14 Review decline, acceptance and spent round lead to the normal Duel outcome")
		if attempt == 1:
			check(events.size() == 2 and events[0].card == strike and events[1].card == strike
				and events[0].from_hand and not events[1].from_hand and not events[1].is_virtual
				and game.deck._discard.count(strike) == 1 and steve.steve_review_round == rounds.round_id,
				"UB-Q4 the second response spends the exact discard object once")
		if attempt == 0:
			check(steve.steve_review_round == -1 and game.deck.discard_top() == strike,
				"UB-Q14 declining the first legal window does not spend the round or move its top card")
	await dispose_game(game)

func check_steve_review_breath_rewards():
	for reward in [CardData.CardSubType.PEACH, CardData.CardSubType.WINE]:
		for second_strike_available in [false, true]:
			var game: GameManager = tim_fixture(self)
			game.lan_enabled = false
			var jackie: Player = game.players[2]
			var steve: Player = game.players[4]
			var tim: Player = game.players[1]
			jackie.general_name = "杰基·斯特朗"
			steve.general_name = "史蒂夫·UB"
			steve.steve_learning_enabled = true
			steve.hp = steve.max_hp - (2 if second_strike_available else 0)
			game.turn_manager.current_player_idx = jackie.seat_index
			game.turn_manager.play_actor_idx = jackie.seat_index
			var first = CardBase.create(CardData.CardSubType.STRIKE)
			var second = CardBase.create(CardData.CardSubType.STRIKE)
			var reward_card = CardBase.create(reward)
			if second_strike_available: steve.determined_cards.append(second)
			steve.determined_cards.append(first)
			tim.determined_cards.append(reward_card)
			game._ai_response_override = func(_view, _kind, options): return options[0]
			game._steve_review_override = func(_p, card, _valid): return 0 if card == first else -1
			game._tim_breath_ask_override = func(_tim, actor, skill, _valid): return actor == steve and skill == "复习"
			game._rps_override = func(p):
				return GameManager.RPS_ROCK if p == tim else GameManager.RPS_SCISSORS
			game._tim_breath_win_override = func(_t, _a, _opts, _v):
				return {"mode": "card", "sub": reward}
			var events: Array[CardActionEvent] = []
			game.card_action_completed.connect(func(event: CardActionEvent):
				if event.actor_body in [steve, tim]: events.append(event))
			var jackie_hp = jackie.hp
			await game._play_duel(jackie, steve)
			var expected_cards: Array = [first, reward_card, reward_card]
			if second_strike_available: expected_cards.append(second)
			check(events.map(func(event): return event.card) == expected_cards,
				"UB-Q21/Q22 Tim and Steve use the same reward object before the pending second Strike")
			check(events.size() >= 3 and events[1].actor_body == tim and events[2].actor_body == steve
				and events[2].kind == CardActionEvent.Kind.USE and not events[2].from_hand
				and not events[2].is_virtual and game.deck._discard.count(reward_card) == 1
				and steve.steve_review_round == game.turn_manager.rounds.round_id,
				"UB-Q21/Q22 the physical reward is consumed once by Steve even at full health")
			var hp_lost = (2 if reward == CardData.CardSubType.WINE else 0) if second_strike_available else 1
			check(steve.hp == steve.max_hp - hp_lost
				and jackie.hp == jackie_hp - (1 if second_strike_available else 0),
				"UB-Q21/Q22 after the reward the Duel still depends on the actual second Strike")
			if reward == CardData.CardSubType.WINE:
				check(steve.wine_attack_bonus() == 1, "UB-Q22 reviewing Wine consumes the card without stacking the normal bonus")
			await dispose_game(game)

func check_steve_review_dismantled_mount():
	for has_second in [false, true]:
		var game: GameManager = tim_fixture(self)
		game.lan_enabled = false
		var tim: Player = game.players[1]
		var jackie: Player = game.players[2]
		var steve: Player = game.players[4]
		jackie.general_name = "杰基·斯特朗"
		steve.general_name = "史蒂夫·UB"
		steve.steve_learning_enabled = true
		game.turn_manager.current_player_idx = jackie.seat_index
		game.turn_manager.play_actor_idx = jackie.seat_index
		var opened = CardBase.create(CardData.CardSubType.STRIKE)
		var second = CardBase.create(CardData.CardSubType.STRIKE)
		var dismantle = CardBase.create(CardData.CardSubType.DISMANTLE)
		var mount = CardBase.create(CardData.CardSubType.MOUNT_PLUS)
		steve.equip_card_to_slot("mount_1", mount)
		if has_second: steve.determined_cards.append(second)
		steve.determined_cards.append(opened)
		tim.determined_cards.append(dismantle)
		game._ai_response_override = func(_view, _kind, options): return options[0]
		game._steve_review_override = func(_p, card, _valid): return 0 if card == opened else -1
		game._tim_breath_ask_override = func(_tim, actor, skill, _valid): return actor == steve and skill == "复习"
		game._rps_override = func(p):
			return GameManager.RPS_ROCK if p == tim else GameManager.RPS_SCISSORS
		game._tim_breath_win_override = func(_t, _a, _opts, _v):
			return {"mode": "card", "sub": CardData.CardSubType.DISMANTLE}
		game._prep_steal_pick_override = func(choices):
			return choices.find({"zone": "equip", "slot": "mount_1"})
		var events: Array[CardActionEvent] = []
		var removed_before_review: Array[bool] = []
		game.card_action_completed.connect(func(event: CardActionEvent):
			events.append(event)
			if event.card == dismantle:
				removed_before_review.append(not steve.equipment.has("mount_1") and game.deck.discard_top() == mount))
		var steve_hp = steve.hp
		var jackie_hp = jackie.hp
		await game._play_duel(jackie, steve)
		var expected: Array = [opened, dismantle, mount]
		if has_second: expected.append(second)
		check(removed_before_review == [true] and events.map(func(event): return event.card) == expected,
			"UB-Q23 Dismantle first discards the physical mount, then Review uses that top card")
		check(steve.get_equipment_card("mount_1") == mount and steve.mount_count() == 1
			and not game.deck._discard.has(mount) and game.deck._discard.count(dismantle) == 1
			and steve.steve_review_round == game.turn_manager.rounds.round_id,
			"UB-Q23 Review installs that same mount, keeps Dismantle discarded and spends the round")
		check(steve.hp == steve_hp - (0 if has_second else 1) and jackie.hp == jackie_hp - (1 if has_second else 0)
			and (not has_second or (events.back().card == second and events.back().kind == CardActionEvent.Kind.RESPONSE)),
			"UB-Q23 equipping the mount leaves the Duel's actual second Strike requirement intact")
		await dispose_game(game)

func check_steve_review_granted_play():
	for repeat_strike_legal in [false, true]:
		var game: GameManager = tim_fixture(self)
		var donor: Player = game.players[0]
		var steve: Player = game.players[1]
		var original_target: Player = game.players[2]
		donor.general_name = "麦克斯·欧尼斯特"
		steve.general_name = "史蒂夫·UB"
		steve.steve_learning_enabled = true
		steve.tim_breath_enabled = false
		game.turn_manager.current_phase = TurnManager.Phase.START
		game._meiyong_override = func(): return true
		game._meiyong_option_override = func(): return 2
		game._meiyong_target_override = func(): return steve
		if repeat_strike_legal:
			steve.equip_card_to_slot("weapon", CardBase.create(CardData.CardSubType.ZHUGE_LIANNU))
		var picked_cards: Array[CardBase] = []
		game._steve_review_play_target_override = func(picked_by, card, candidates, allowed):
			if picked_by != steve or not allowed.call(): return -1
			picked_cards.append(card)
			return -1 if picked_cards.size() == 1 else candidates.find(donor)
		var actions: Array[CardActionEvent] = []
		game.card_action_completed.connect(func(event: CardActionEvent):
			if event.actor_body == steve: actions.append(event))
		var run_play = func():
			var first = CardBase.create(CardData.CardSubType.STRIKE)
			steve.determined_cards.append(first)
			await game.execute_card_on_target(original_target, first.sub_type)
			check(picked_cards.size() == (1 if repeat_strike_legal else 0)
				and steve.steve_review_round == -1 and game.deck.discard_top() == first,
				"UB-Q5/Q14 a declined or quota-blocked Review leaves the round intact")
			if repeat_strike_legal:
				var second = CardBase.create(CardData.CardSubType.FIRE_STRIKE)
				steve.determined_cards.append(second)
				await game.execute_card_on_target(original_target, second.sub_type)
				check(game.turn_manager.get_turn_actor_key() == donor.seat_index and game._play_actor() == steve
					and game.turn_manager.strikes_used() == 3 and picked_cards == [first, second],
					"UB-Q5 a replay is a normal third Strike use by the gifted play actor")
				check(actions.size() == 3 and actions[2].card == second and not actions[2].from_hand
					and actions[2].turn_owner_key == donor.seat_index and donor.hp == donor.max_hp - 1
					and game.deck._discard.count(second) == 1,
					"UB-Q5 Review strikes a new legal target with the original discard object")
				var third = CardBase.create(CardData.CardSubType.STRIKE)
				steve.determined_cards.append(third)
				await game.execute_card_on_target(original_target, third.sub_type)
				check(picked_cards.size() == 2 and actions.size() == 4
					and steve.steve_review_round == game.turn_manager.rounds.round_id,
					"UB-Q14 accepting a later Review spends the shared round limit")
			game.end_play_phase()
		run_play.call_deferred()
		check(await game._maybe_meiyong(donor) == 1 and game.turn_manager.current_phase == TurnManager.Phase.START,
			"UB-Q5 real Max-granted PLAY resumes the donor's normal START")
		await dispose_game(game)

func check_steve_reviews_discarded_mount_after_equipping():
	for accept in [false, true]:
		var game: GameManager = tim_fixture(self)
		var donor: Player = game.players[0]
		var steve: Player = game.players[1]
		donor.general_name = "麦克斯·欧尼斯特"
		steve.general_name = "史蒂夫·UB"
		steve.steve_learning_enabled = true
		steve.tim_breath_enabled = false
		game.turn_manager.current_phase = TurnManager.Phase.START
		game._meiyong_override = func(): return true
		game._meiyong_option_override = func(): return 2
		game._meiyong_target_override = func(): return steve
		for slot in Player.MOUNT_SLOTS:
			steve.equip_card_to_slot(slot, CardBase.create(CardData.CardSubType.MOUNT_MINUS))
		var old_mount = steve.get_equipment_card("mount_1")
		var other_mount = steve.get_equipment_card("mount_2")
		var new_mount = CardBase.create(CardData.CardSubType.MOUNT_PLUS)
		var actions: Array[CardActionEvent] = []
		game.card_action_completed.connect(func(event: CardActionEvent):
			if event.actor_body == steve: actions.append(event))
		game._mount_replace_override = func(): return "mount_1" if actions.is_empty() else "mount_2"
		game._steve_review_override = func(p, card, valid):
			check(p == steve and card == old_mount and valid.call() and actions.size() == 1
				and steve.get_equipment_card("mount_1") == new_mount,
				"UB-Q69 the original mount stays equipped and Review sees the discarded old mount")
			return 0 if accept else -1
		var run_play = func():
			steve.determined_cards.append(new_mount)
			await game.play_card(new_mount.sub_type)
			check(actions.size() == (2 if accept else 1)
				and steve.get_equipment_card("mount_1") == new_mount
				and steve.get_equipment_card("mount_2") == (old_mount if accept else other_mount)
				and steve.steve_review_round == (game.turn_manager.rounds.round_id if accept else -1)
				and game.deck.discard_top() == (other_mount if accept else old_mount),
				"UB-Q69 Review equips the exact old card or preserves the round allowance when passed")
			game.end_play_phase()
		run_play.call_deferred()
		check(await game._maybe_meiyong(donor) == 1, "UB-Q69 the original gifted stage resumes its donor")
		await dispose_game(game)

func check_steve_review_granted_target_retained():
	for scenario in ["duel", "exhausted", "garden", "target_died", "target_survived", "rescue_pending", "plain_duel"]:
		var exhausted = scenario == "exhausted"
		var garden = scenario == "garden"
		var target_died = scenario == "target_died"
		var fire = target_died or scenario == "target_survived"
		var rescue_pending = scenario == "rescue_pending"
		var plain_duel = scenario == "plain_duel"
		var game: GameManager = tim_fixture(self)
		var donor: Player = game.players[0]
		var tim: Player = game.players[1]
		var alternative: Player = game.players[2]
		var original_target: Player = game.players[3]
		var reward_sub = CardData.CardSubType.FIRE_STRIKE if fire or rescue_pending else (CardData.CardSubType.PEACH_GARDEN if garden else CardData.CardSubType.DUEL)
		var steve: Player = game.players[4]
		donor.general_name = "麦克斯·欧尼斯特"
		steve.general_name = "史蒂夫·UB"
		steve.steve_learning_enabled = true
		steve.equip_card_to_slot("weapon", CardBase.create(CardData.CardSubType.ZHUGE_LIANNU))
		game.turn_manager.current_phase = TurnManager.Phase.START
		game._meiyong_override = func(): return true
		game._meiyong_option_override = func(): return 2
		game._meiyong_target_override = func(): return steve
		game._duel_respond_override = func(): return false
		game._tim_breath_ask_override = func(_t, actor, skill, _valid): return not plain_duel and actor == steve and skill == "复习"
		game._rps_override = func(p):
			return GameManager.RPS_ROCK if p == tim else GameManager.RPS_SCISSORS
		game._tim_breath_win_override = func(_t, _a, _opts, _v): return {"mode":"card", "sub":reward_sub}
		var first = CardBase.create(CardData.CardSubType.DUEL if plain_duel else CardData.CardSubType.STRIKE)
		var duel = CardBase.create(reward_sub)
		var rescue_progress: Array = []
		if rescue_pending:
			steve.hp = 1
			tim.equip_card_to_slot("weapon", CardBase.create(CardData.CardSubType.ZHANGBA_SPEAR))
			game._zhangba_override = func(): return 1
			for i in 2: steve.determined_cards.append(CardBase.create(CardData.CardSubType.PEACH))
			game._rescue_choice_override = func(rescuer, dying, options):
				return CardData.CardSubType.PEACH if rescuer == steve and dying == steve and options.has(CardData.CardSubType.PEACH) else -1
			game.card_action_completed.connect(func(event: CardActionEvent):
				if event.actor_body == steve and event.sub_type == CardData.CardSubType.PEACH:
					rescue_progress.append([steve.hp, game._steve_review_in_progress, steve.steve_review_round]))
		if fire:
			original_target.hp = 1 if target_died else 3
			original_target.chained = true
			steve.chained = true
			steve.equip_card_to_slot("mount_1", CardBase.create(CardData.CardSubType.MOUNT_MINUS))
		if garden:
			for body in [donor, alternative, steve]: body.hp -= 2
		tim.determined_cards.append(duel)
		steve.determined_cards.append(first)
		var picks: Array[CardBase] = []
		game._steve_review_play_target_override = func(_p, card, candidates, allowed):
			if not allowed.call(): return -1
			picks.append(card)
			return candidates.find(original_target if fire else donor)
		var receipts: Array[CardActionEvent] = []
		game.card_action_completed.connect(func(event: CardActionEvent):
			if event.card == (first if plain_duel else duel): receipts.append(event))
		var run_play = func():
			if exhausted:
				for i in 2: game.turn_manager.use_card("duel")
			var donor_hp = donor.hp
			var alternate_hp = alternative.hp
			var steve_hp = steve.hp
			check(game.get_trick_targets(steve, CardData.CardSubType.DUEL).has(alternative),
				"UB-Q24 a second legal Duel target exists in the normal granted phase")
			await game.execute_card_on_target(donor if fire else original_target, first.sub_type)
			if plain_duel:
				check(picks == [first] and receipts.size() == 2 and receipts[0].from_hand and not receipts[1].from_hand
					and original_target.hp == original_target.max_hp - 1 and donor.hp == donor_hp - 1 and alternative.hp == alternate_hp
					and game.turn_manager._get_turn_count("duel") == 2 and game.deck._discard.count(first) == 1,
					"Review of an ordinary settled Duel uses the same card and the second Duel quota")
				game.end_play_phase()
				return
			if rescue_pending:
				check(rescue_progress == [[0, true, -1], [1, true, -1]] and steve.hp == 1
					and picks == [first] and not game._steve_review_in_progress and steve.steve_review_round == -1,
					"UB-Q27 both rescue peaches settle inside the first confirmed Review without reopening it")
				game.end_play_phase()
				return
			if target_died:
				check(original_target.is_dead() and steve.hp == steve_hp - 1 and game._get_strike_targets(steve).has(tim),
					"UB-Q26 Breath's chain kills the selected target while another legal target remains")
				check(picks == [first] and receipts.size() == 1 and receipts[0].actor_body == tim
					and game.deck.discard_top() == duel and steve.steve_review_round == -1
					and game.turn_manager.strikes_used() == 1,
					"UB-Q26 stopping leaves the replacement card, strike count and Review limit intact")
				game.end_play_phase()
				return
			if fire:
				check(original_target.hp == 1 and steve.hp == steve_hp - 1 and picks == [first]
					and receipts.size() == 2 and receipts[0].actor_body == tim and receipts[1].actor_body == steve
					and steve.steve_review_round == game.turn_manager.rounds.round_id
					and game.turn_manager.strikes_used() == 2 and game.deck._discard.count(duel) == 1,
					"UB-Q26 a surviving fixed target receives the physical replacement Fire Strike")
				game.end_play_phase()
				return
			check(picks == [first] and steve.hp == steve_hp + (1 if garden else -1) and alternative.hp == alternate_hp
				and donor.hp == donor_hp + (1 if garden else (0 if exhausted else -1)),
				"UB-Q24/Q25 only the originally selected target receives the reviewed card effect")
			check(receipts.size() == (1 if exhausted else 2) and receipts[0].actor_body == tim
				and (exhausted or (receipts[1].actor_body == steve and not receipts[1].from_hand))
				and game.deck._discard.count(duel) == 1 and game.turn_manager._get_turn_count("peach_garden" if garden else "duel") == (2 if exhausted else 1)
				and (steve.steve_review_round == -1 if exhausted else steve.steve_review_round == game.turn_manager.rounds.round_id),
				"UB-Q24 Review uses the exact top Duel with Steve's normal quota or preserves the round if blocked")
			game.end_play_phase()
		run_play.call_deferred()
		check(await game._maybe_meiyong(donor) == 1 and game.turn_manager.current_phase == TurnManager.Phase.START,
			"UB-Q24 reviewed Duel returns to donor START after the gifted phase")
		await dispose_game(game)

func check_steve_review_attack_aoe():
	for swapped in [false, true]:
		var game: GameManager = tim_fixture(self)
		var donor: Player = game.players[0]
		var tim: Player = game.players[1]
		var steve: Player = game.players[4]
		donor.general_name = "麦克斯·欧尼斯特"
		steve.general_name = "史蒂夫·UB"
		steve.steve_learning_enabled = true
		game.turn_manager.current_phase = TurnManager.Phase.START
		game._meiyong_override = func(): return true
		game._meiyong_option_override = func(): return 2
		game._meiyong_target_override = func(): return steve
		game._aoe_override = func(): return false
		game._duel_respond_override = func(): return false
		var invasion = CardBase.create(CardData.CardSubType.BARBARIAN_INVASION)
		var duel = CardBase.create(CardData.CardSubType.DUEL)
		steve.determined_cards.append(invasion)
		tim.determined_cards.append(duel)
		game._tim_breath_ask_override = func(_t, actor, skill, _valid):
			return swapped and actor == steve and skill == "复习"
		game._rps_override = func(p):
			return GameManager.RPS_ROCK if p == tim else GameManager.RPS_SCISSORS
		game._tim_breath_win_override = func(_t, _a, _opts, _v):
			return {"mode": "card", "sub": CardData.CardSubType.DUEL}
		var offered: Array[CardBase] = []
		var target_picks: Array[bool] = []
		game._steve_review_override = func(_p, card, allowed):
			if not allowed.call(): return -1
			offered.append(card)
			return 0
		game._steve_review_play_target_override = func(_p, _card, _candidates, _allowed):
			target_picks.append(true)
			return -1
		var uses: Array[CardActionEvent] = []
		game.card_action_completed.connect(func(event: CardActionEvent):
			if event.actor_body == steve: uses.append(event))
		var run_play = func():
			var hp_before = donor.hp
			check(game.get_trick_targets(steve, CardData.CardSubType.DUEL).size() >= 2,
				"UB-Q28 two alternative Duel targets are available")
			await game.play_card(invasion.sub_type)
			check(offered == [invasion] and target_picks.is_empty()
				and game.turn_manager._get_turn_count("aoe") == (1 if swapped else 2)
				and game.turn_manager._get_turn_count("duel") == 0
				and donor.hp == hp_before - (1 if swapped else 2),
				"UB-Q28 unchanged invasion uses ordinary group targets, replacement Duel never asks for one")
			check(game.deck.discard_top() == (duel if swapped else invasion)
				and uses.size() == (1 if swapped else 2)
				and (steve.steve_review_round == -1 if swapped else
					steve.steve_review_round == game.turn_manager.rounds.round_id and uses[1].card == invasion and not uses[1].from_hand),
				"UB-Q28 a changed top card remains in discard and preserves Review allowance")
			game.end_play_phase()
		run_play.call_deferred()
		check(await game._maybe_meiyong(donor) == 1, "UB-Q28 returns to the gifting player's turn")
		await dispose_game(game)

func check_steve_review_rescue_peach():
	for inserted in [false, true]:
		var game: GameManager = tim_fixture(self)
		var tim: Player = game.players[1]
		var steve: Player = game.players[4]
		steve.general_name = "史蒂夫·UB"
		steve.steve_learning_enabled = true
		steve.hp = -1
		var original = CardBase.create(CardData.CardSubType.PEACH)
		var reward = CardBase.create(CardData.CardSubType.PEACH)
		steve.determined_cards.append(original)
		tim.determined_cards.append(reward)
		game._rescue_choice_override = func(rescuer, dying, options):
			return CardData.CardSubType.PEACH if rescuer == steve and dying == steve and options.has(CardData.CardSubType.PEACH) else -1
		game._tim_breath_ask_override = func(_t, actor, skill, _valid):
			return inserted and actor == steve and skill == "复习"
		game._rps_override = func(p):
			return GameManager.RPS_ROCK if p == tim else GameManager.RPS_SCISSORS
		game._tim_breath_win_override = func(_t, _a, _opts, _v):
			return {"mode": "card", "sub": CardData.CardSubType.PEACH}
		var offers: Array[CardBase] = []
		game._steve_review_override = func(p, card, allowed):
			if p != steve or not allowed.call(): return -1
			check(steve.hp == 0 and steve.is_dying(), "UB-Q29 Review opens after Peach heals Steve to zero")
			offers.append(card)
			return 0
		var actors: Array[Player] = []
		var cards: Array[CardBase] = []
		var health: Array[int] = []
		var from_hand: Array[bool] = []
		game.card_action_completed.connect(func(action: CardActionEvent):
			if action.sub_type == CardData.CardSubType.PEACH:
				actors.append(action.actor_body)
				cards.append(action.card)
				health.append(steve.hp)
				from_hand.append(action.from_hand))
		await game._resolve_dying(steve, game.players[0], "UB-Q29")
		check(offers == [original] and steve.is_alive() and steve.hp == (2 if inserted else 1),
			"UB-Q29 confirmed Review heals even when Breath's Peach has already rescued Steve")
		check(actors == ([steve, tim, steve] if inserted else [steve, steve])
			and cards == ([original, reward, reward] if inserted else [original, original])
			and health == ([0, 1, 2] if inserted else [0, 1])
			and from_hand == ([true, true, false] if inserted else [true, false]),
			"UB-Q29 records the original and Breath Peach before the non-hand Review use")
		check(steve.steve_review_round == game.turn_manager.rounds.round_id
			and game.deck.discard_top() == (reward if inserted else original)
			and not game._steve_review_in_progress,
			"UB-Q29 spends the round once and returns the actual reviewed Peach to discard")
		await dispose_game(game)

func check_steve_review_nullification(other_responder: bool = false):
	for accept in [true, false]:
		var game: GameManager = tim_fixture(self)
		var source: Player = game.players[0]
		var target: Player = game.players[2]
		var steve: Player = game.players[4]
		var first_responder: Player = game.players[3] if other_responder else steve
		steve.general_name = "史蒂夫·UB"
		steve.steve_learning_enabled = true
		first_responder.hand.append(null)
		game._nullify_override = func(): return true
		game._duel_respond_override = func(): return false
		game._tim_breath_ask_override = func(_tim, _actor, _skill, _valid): return false
		var paid: Array[CardActionEvent] = []
		var completed: Array[CardActionEvent] = []
		game.card_action_committed.connect(func(event: CardActionEvent):
			if event.sub_type == CardData.CardSubType.NULLIFICATION: paid.append(event))
		game.card_action_completed.connect(func(event: CardActionEvent):
			if event.sub_type == CardData.CardSubType.NULLIFICATION: completed.append(event))
		var asked: Array[CardBase] = []
		game._steve_review_override = func(actor, card, valid):
			check(actor == steve and valid.call() and paid.size() == 1 and completed.is_empty()
				and paid[0].card == card and paid[0].actor_body == first_responder and steve.hand.is_empty(),
				"UB-Q30/Q68 Steve may review the exact established counter from either legal source")
			asked.append(card)
			return 0 if accept else -1
		var hp_before = target.hp
		await game._play_duel(source, target)
		check(asked.size() == 1 and paid.size() == (2 if accept else 1)
			and completed == paid and paid[0].from_hand
			and (not accept or (paid[1].actor_body == steve and paid[1].card == asked[0]
				and not paid[1].from_hand and not paid[1].is_virtual)),
			"UB-Q30 records both counter uses when the chain ends")
		check(target.hp == hp_before - (1 if accept else 0) and asked.size() == 1
			and game.deck._discard.count(asked[0]) == 1
			and steve.steve_review_round == (game.turn_manager.rounds.round_id if accept else -1),
			"UB-Q30 accepting restores Duel; declining keeps it canceled and preserves Review")
		await dispose_game(game)

func check_steve_review_after_double_counter():
	var game: GameManager = tim_fixture(self)
	game.lan_enabled = false
	var source: Player = game.players[0]
	var last_responder: Player = game.players[1]
	var first_responder: Player = game.players[2]
	var second_responder: Player = game.players[3]
	var steve: Player = game.players[4]
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	var sub = CardData.CardSubType.NULLIFICATION
	var previous_top = CardBase.create(sub)
	first_responder.determined_cards.append(CardBase.create(sub))
	second_responder.determined_cards.append(previous_top)
	last_responder.determined_cards.append(CardBase.create(sub))
	var actions: Array[CardActionEvent] = []
	game.card_action_committed.connect(func(event: CardActionEvent):
		if event.sub_type == sub: actions.append(event))
	game._ai_response_override = func(view, _kind, options):
		if options.is_empty(): return -1
		if view.actor == last_responder.seat_index and actions.size() < 3: return -1
		return sub
	game._tim_breath_ask_override = func(_tim, _actor, _skill, _valid): return false
	var offered: Array[CardBase] = []
	game._steve_review_override = func(p, card, valid):
		check(p == steve and actions.size() == 2 and valid.call() and card == previous_top,
			"Review sees the other player's exact card only after the first two-card group closes")
		offered.append(card)
		return 0
	var result = await game._ask_nullification_chain_result("强化延时牌判定", Callable(), source, source, {}, 2)
	var authors = actions.map(func(event): return event.actor_body)
	check(result == GameManager.NullificationOutcome.PASSED and offered == [previous_top]
		and authors == [first_responder, second_responder, steve, last_responder],
		"The reviewed counter contributes only one card to the required two-card response")
	check(steve.steve_review_round == game.turn_manager.rounds.round_id and game.deck._discard.count(previous_top) == 1,
		"The completed chain consumes one Review round and preserves a single copy of the card")
	await dispose_game(game)

func check_steve_review_double_basic_response():
	for attack in [CardData.CardSubType.STRIKE, CardData.CardSubType.BARBARIAN_INVASION, CardData.CardSubType.VOLLEY_OF_ARROWS]:
		for accept in [true, false]:
			var game: GameManager = tim_fixture(self)
			var sally: Player = game.players[0]
			var steve: Player = game.players[4]
			sally.general_name = "萨利·赛克斯"
			sally.sally_smoking_enabled = true
			sally.sally_boost_turn = game.turn_manager.turn_id
			steve.general_name = "史蒂夫·UB"
			steve.steve_learning_enabled = true
			var response_type = CardData.CardSubType.STRIKE if attack == CardData.CardSubType.BARBARIAN_INVASION else CardData.CardSubType.DODGE
			var first = CardBase.create(response_type)
			steve.determined_cards.append(first)
			sally.determined_cards.append(CardBase.create(attack))
			game._dodge_override = func(): return true
			game._aoe_override = func(): return true
			game._tim_breath_ask_override = func(_tim, _actor, _skill, _valid): return false
			var responses: Array[CardActionEvent] = []
			game.card_action_completed.connect(func(action: CardActionEvent):
				if action.actor_body == steve and action.kind == CardActionEvent.Kind.RESPONSE: responses.append(action))
			var offers: Array[CardBase] = []
			game._steve_review_override = func(actor, card, valid):
				check(actor == steve and card == first and valid.call() and responses.size() == 1,
					"I05o-3m Review opens after the first response settles")
				offers.append(card)
				return 0 if accept else -1
			var initial_hp = steve.hp
			if attack == CardData.CardSubType.STRIKE:
				await game.execute_card_on_target(steve, attack)
			else:
				await game.play_card(attack)
			check(offers == [first] and steve.hp == initial_hp - int(not accept)
				and steve.steve_review_round == (game.turn_manager.rounds.round_id if accept else -1),
				"I05o-3m the second response avoids damage and spends Review only when used")
			check(responses.size() == (2 if accept else 1) and responses[0].from_hand
				and (not accept or (responses[1].card == first and not responses[1].from_hand))
				and game.deck._discard.count(first) == 1,
				"I05o-3m both response events share one physical card")
			await dispose_game(game)

func check_steve_review_dodge_breath_peach():
	var game: GameManager = tim_fixture(self)
	var sally: Player = game.players[0]
	var tim: Player = game.players[1]
	var steve: Player = game.players[4]
	sally.general_name = "萨利·赛克斯"
	sally.sally_smoking_enabled = true
	sally.sally_boost_turn = game.turn_manager.turn_id
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	steve.hp = 2
	var first = CardBase.create(CardData.CardSubType.DODGE)
	var second = CardBase.create(CardData.CardSubType.DODGE)
	var peach = CardBase.create(CardData.CardSubType.PEACH)
	steve.determined_cards.append_array([second, first])
	tim.determined_cards.append(peach)
	sally.determined_cards.append(CardBase.create(CardData.CardSubType.STRIKE))
	var responses: Array = []
	game._dodge_override = func():
		responses.append([steve.hp, steve.steve_review_round])
		return true
	game._steve_review_override = func(_actor, card, valid): return 0 if card == first and valid.call() else -1
	game._tim_breath_ask_override = func(_tim, actor, skill, _valid): return actor == steve and skill == "复习"
	game._rps_override = func(p): return GameManager.RPS_ROCK if p == tim else GameManager.RPS_SCISSORS
	game._tim_breath_win_override = func(_tim, _actor, _options, _valid):
		return {"mode": "card", "sub": CardData.CardSubType.PEACH}
	var completed: Array[CardActionEvent] = []
	game.card_action_completed.connect(func(action: CardActionEvent):
		if action.actor_body == steve: completed.append(action))
	await game.execute_card_on_target(steve, CardData.CardSubType.STRIKE)
	check(responses == [[2, -1], [4, game.turn_manager.rounds.round_id]] and steve.hp == 4,
		"UB-Q31 the two Peach uses heal before the second Dodge is requested")
	check(completed.size() == 3 and completed[0].card == first and completed[1].card == peach
		and not completed[1].from_hand and completed[2].card == second and completed[2].from_hand
		and game.deck._discard.count(peach) == 1 and steve.hand_size() == 0,
		"UB-Q31 Review consumes the single Peach and leaves the original second Dodge mandatory")
	await dispose_game(game)

func check_steve_borrowed_follower():
	var game: GameManager = tim_fixture(self)
	game.lan_enabled = false
	var steve: Player = game.players[2]
	var benny: Player = game.players[3]
	var native_follower: Player = game.players[4]
	var borrowed_follower: Player = game.players[1]
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	benny.general_name = "本尼·康绸尔"
	benny.benny_follower_enabled = true
	benny.hand.append(null)
	steve.hand.append_array([null, null])
	borrowed_follower.hand.append(null)
	native_follower.hand.append(null)
	game.turn_manager.current_player_idx = benny.seat_index
	game.turn_manager.play_actor_idx = benny.seat_index
	game._tim_breath_ask_override = func(_tim, _actor, _skill, _valid): return false
	check(await game._perform_benny_follower(benny, native_follower) == 1
		and game._benny_followers.get(native_follower) == benny
		and steve.has_steve_borrowed_skill("信徒") and steve.has_benny_follower_skill(),
		"BN-Q10 actual native application teaches Steve the Follower skill")
	game.turn_manager.current_player_idx = steve.seat_index
	game.turn_manager.play_actor_idx = steve.seat_index
	check(await game._perform_benny_follower(steve, borrowed_follower) == 1
		and game._benny_followers.get(borrowed_follower) == steve and steve.hand_size() == 1,
		"BN-Q10 Steve can pay for a separately owned follower")
	check(await game._perform_benny_follower(steve, native_follower) == 1
		and game._benny_followers.get(native_follower) == benny and steve.hand_size() == 0,
		"BN-Q10 applying to an existing follower spends a card without changing ownership")
	var steve_orders = game._benny_strike_orders(steve)
	var benny_orders = game._benny_strike_orders(benny)
	check(not steve_orders.is_empty() and not benny_orders.is_empty()
		and steve_orders.all(func(order): return order.body == borrowed_follower)
		and benny_orders.all(func(order): return order.body == native_follower),
		"BN-Q10 neither skill owner can command the other owner's followers")
	check(await game._learn_steve_skill(benny, "恶意中伤他人") == 0
		and not steve.has_benny_follower_skill() and game._benny_strike_orders(steve).is_empty()
		and game._benny_followers.get(borrowed_follower) == steve,
		"BN-Q10 changing skills disables commands and retains the mark")
	await dispose_game(game)

func check_steve_follower_interception():
	var game: GameManager = tim_fixture(self)
	game.lan_enabled = false
	var benny: Player = game.players[3]
	var steve: Player = game.players[4]
	var christine: Player = game.players[2]
	var target: Player = game.players[1]
	benny.general_name = "本尼·康绸尔"
	benny.benny_follower_enabled = true
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	steve.steve_learned_skill = "苕"
	christine.general_name = "克莉丝汀·艾"
	christine.christine_ei_enabled = true
	var hidden = CardBase.create(CardData.CardSubType.HIDDEN_EQUIPMENT)
	hidden.hidden_category = "weapon"
	steve.equip_hidden_card_to_slot("weapon", hidden)
	var fee = CardBase.create(CardData.CardSubType.STRIKE)
	var interception_fee = CardBase.create(CardData.CardSubType.DODGE)
	benny.determined_cards.append(fee)
	christine.determined_cards.append(interception_fee)
	game.turn_manager.current_player_idx = benny.seat_index
	game.turn_manager.play_actor_idx = benny.seat_index
	game._tim_breath_ask_override = func(_tim, _actor, _skill, _valid): return false
	var offered: Array = []
	game._christine_ei_override = func(c, actor, skill, _valid):
		offered.append([c, actor, skill, steve.steve_learned_skill, steve.get_equipment_card("weapon"), hidden.sub_type,
			benny.determined_cards.has(fee)])
		return "discard"
	game._hand_discard_override = func(_snapshot, _count, _mandatory): return []
	var declined = await game._perform_benny_follower(benny, target)
	check(declined == 0 and offered.is_empty() and steve.has_steve_borrowed_skill("苕")
		and steve.get_hidden_equipment_card("weapon") == hidden and benny.determined_cards.has(fee),
		"UB-Q43 cancelling fee selection does not teach Follower or offer Ei")
	game._hand_discard_override = func(snapshot, count, _mandatory): return snapshot.defaults(count)
	var intercepted = await game._perform_benny_follower(benny, target)
	check(offered == [[christine, benny, "信徒", "信徒", hidden, CardData.CardSubType.CALAMITY_SWORD, true]],
		"UB-Q43 Steve has learned Follower and declared the original weapon when Ei is offered")
	check(intercepted == 0 and benny.determined_cards.has(fee) and not game._benny_followers.has(target)
		and benny.is_skill_disabled_by_ei("信徒", game.turn_manager.turn_id)
		and not christine.determined_cards.has(interception_fee) and steve.has_steve_borrowed_skill("èi"),
		"UB-Q43 successful Ei teaches Ei, keeps Benny's fee and prevents the mark")
	await dispose_game(game)

func check_steve_follower_speech_scope():
	var game: GameManager = tim_fixture(self, 6)
	game.lan_enabled = false
	var benny: Player = game.players[3]
	var steve: Player = game.players[2]
	var foreign: Player = game.players[1]
	var first: Player = game.players[0]
	var second: Player = game.players[4]
	var third: Player = game.players[5]
	benny.general_name = "本尼·康绸尔"
	benny.benny_follower_enabled = true
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	steve.steve_learned_skill = "信徒"
	game.turn_manager.current_player_idx = benny.seat_index
	game.turn_manager.play_actor_idx = benny.seat_index
	game._benny_followers = {first: benny, second: benny, foreign: steve}
	check(game._benny_speech_candidates(benny).is_empty(),
		"UB-Q32 a foreign mark cannot bring Benny to the majority")
	game._benny_followers[third] = benny
	var candidates = game._benny_speech_candidates(benny)
	check(candidates.size() == 3 and candidates.has(first) and candidates.has(second)
		and candidates.has(third) and not candidates.has(foreign),
		"UB-Q32 once qualified Benny can target only his own followers")
	game._tim_breath_ask_override = func(_tim, _actor, _skill, _valid): return false
	game._rps_override = func(body): return GameManager.RPS_SCISSORS if body == benny else GameManager.RPS_ROCK
	var initial_hp = first.hp
	check(await game._perform_benny_speech(benny, first) == 1 and first.hp == initial_hp
		and game._benny_followers == {foreign: steve}
		and game.turn_manager.phase_skill_used("benny_speech", benny.seat_index),
		"UB-Q32 losing a speech clears Benny's own marks and retains Steve's mark")
	await dispose_game(game)

func check_steve_borrowed_speech():
	await _check_steve_speech_case(false)
	await _check_steve_speech_case(true)

func _check_steve_speech_case(interrupted: bool):
	var game: GameManager = tim_fixture(self, 7)
	game.lan_enabled = false
	var steve: Player = game.players[2]
	var benny: Player = game.players[3]
	var first: Player = game.players[0]
	var second: Player = game.players[1]
	var speech_victim: Player = game.players[4]
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	steve.steve_learned_skill = "信徒"
	benny.general_name = "本尼·康绸尔"
	benny.benny_follower_enabled = true
	game.turn_manager.current_player_idx = benny.seat_index
	game.turn_manager.play_actor_idx = benny.seat_index
	game._benny_followers = {first: steve, second: steve, steve: benny}
	for body in game.players.slice(4): game._benny_followers[body] = benny
	game._tim_breath_ask_override = func(_tim, _actor, _skill, _valid): return false
	game._rescue_choice_override = func(_rescuer, _dying, _options): return -1
	game._rps_override = func(body): return GameManager.RPS_ROCK if body in [benny, first] else GameManager.RPS_SCISSORS
	check(await game._perform_benny_speech(benny, speech_victim) == 1 and speech_victim.is_dead()
		and steve.has_steve_borrowed_skill("科学演讲") and not steve.has_benny_follower_skill(),
		"I05o-2m a committed Speech replaces Steve's borrowed Follower skill with Speech")
	for body in game.players.slice(5):
		body.hp = 1
		await game._deal_damage(benny, body, 1, EffectChain.DamageType.PHYSICAL)
	game.turn_manager.current_player_idx = steve.seat_index
	game.turn_manager.play_actor_idx = steve.seat_index
	check(game._benny_speech_candidates(steve) == [first, second],
		"I05o-2m after the deaths, Steve qualifies using his own retained markers")
	var participants: Array[Player] = []
	var peach = CardBase.create(CardData.CardSubType.PEACH)
	if interrupted:
		steve.hp -= 1
		second.determined_cards.append(peach)
		game._tim_breath_ask_override = func(tim, actor, skill, _valid):
			return tim == second and actor == steve and skill == "科学演讲"
		game._rps_override = func(body):
			participants.append(body)
			return GameManager.RPS_ROCK if body in [first, second] else GameManager.RPS_SCISSORS
		game._tim_breath_win_override = func(_tim, _actor, _opts, _valid):
			return {"mode": "card", "sub": CardData.CardSubType.PEACH}
	game.lan_enabled = true
	game._set_input_player(steve)
	var bridge = LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
	var action = controls.token(bridge, steve.seat_index, "科学演讲")
	check(not action.is_empty() and not bridge.submit(benny.seat_index, action) and bridge.submit(steve.seat_index, action),
		"I05o-2m only Steve's remote seat can submit the borrowed Speech action")
	var selection = controls.token(bridge, steve.seat_index, "对%s发动【科学演讲】" % first.player_name)
	check(not selection.is_empty() and bridge.submit(steve.seat_index, selection)
		and game.turn_manager.phase_skill_used("benny_speech", steve.seat_index)
		and first.is_alive() and not game._benny_followers.has(first),
		"I05o-2m confirmation consumes the follower and phase allowance")
	if interrupted:
		check(participants == [second, steve, steve, first]
			and game._benny_followers == {steve: benny}
			and steve.has_steve_borrowed_skill("呼吸") and steve.hp == steve.max_hp
			and game.deck.discard_top() == peach,
			"Speech completes its original contest after Breath and before Study changes the skill")
	else:
		check(game._benny_followers == {steve: benny},
			"I05o-2m Steve loses the borrowed Speech and clears only his own markers")
	bridge.game = null
	bridge.queue_free()
	await dispose_game(game)

func check_remote_breath_reward_owner():
	var game: GameManager = tim_fixture(self)
	var tim: Player = game.players[1]
	var actor: Player = game.players[0]
	actor.hp = 3
	var peach = CardBase.create(CardData.CardSubType.PEACH)
	tim.determined_cards.append(peach)
	var bridge = LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
	var done: Array = []
	var win = func(): done.append(await game._resolve_tim_breath_win(tim, actor))
	win.call()
	var reward = controls.token(bridge, 1, "对其使用一张牌")
	check(not reward.is_empty() and not bridge.submit(0, reward) and bridge.submit(1, reward),
		"I05n remote Tim owns the reward selection")
	var card = controls.token(bridge, 1, "桃")
	check(bridge.input_owner() == 1 and not card.is_empty() and not bridge.submit(0, card) and bridge.submit(1, card),
		"I05n remote Tim also owns the subsequent card selection")
	check(done == [0] and actor.hp == 4 and tim.hand_size() == 0 and game.deck._discard.has(peach)
		and bridge.input_owner() == 0,
		"I05n Breath pays the actual card and returns input to the original actor")
	bridge.game = null
	bridge.queue_free()
	await dispose_game(game)

func check_breath_paixiong_interaction():
	for tim_wins in [true, false]:
		var game: GameManager = tim_fixture(self)
		var tim: Player = game.players[1]
		var stephen: Player = game.players[0]
		stephen.general_name = "史蒂芬·彼特先斯"
		tim.hand.assign([null, null, null])
		var chest_windows: Array = []
		var breath_windows: Array = []
		game._paixiong_override = func():
			chest_windows.append(true)
			return true
		game._tim_breath_ask_override = func(_tim, _actor, skill, _valid):
			breath_windows.append(skill)
			return true
		game._rps_override = func(actor): return 0 if (actor == tim) == tim_wins else 2
		game._tim_breath_win_override = func(_tim, _actor, _options, _valid): return {"mode": "damage"}
		var result = await game._resolve_borrowed_strike(tim, [stephen], CardData.CardSubType.STRIKE, func(): return true)
		check(result == 1 and breath_windows == ["拍胸脯"] and game._tim_paixiong_reward_pairs.is_empty(),
			"I05n-Q6 only the original Pat Chest offers Breath and the reward scope clears")
		if tim_wins:
			check(chest_windows.size() == 2 and tim.hp == 4 and stephen.hp == 3 and tim.hand_size() == 0,
				"I05n-Q6 both Pat Chest costs and damage resolve without a recursive Breath window")
		else:
			check(chest_windows.size() == 1 and tim.hp == 3 and stephen.hp == 4 and tim.hand_size() == 1,
				"I05n-Q6 losing the original Breath costs 1 HP and its Strike continues")
		await dispose_game(game)

func check_paid_follower_and_woman_breath():
	for skill in ["信徒", "女人"]:
		for scenario in ["intercepted", "loss", "already_target"]:
			var game: GameManager = tim_fixture(self)
			game.lan_enabled = false
			var tim: Player = game.players[1]
			var actor: Player = game.players[2]
			var target: Player = tim if scenario == "already_target" else game.players[3]
			var christine: Player = game.players[4]
			christine.general_name = "克莉丝汀·艾"
			christine.christine_ei_enabled = true
			actor.general_name = "本尼·康绸尔" if skill == "信徒" else "萨利·赛克斯"
			actor.benny_follower_enabled = skill == "信徒"
			actor.sally_woman_enabled = skill == "女人"
			var fee = CardBase.create(CardData.CardSubType.PEACH)
			actor.determined_cards.append(fee)
			game.turn_manager.current_player_idx = actor.seat_index
			game.turn_manager.play_actor_idx = actor.seat_index
			var order: Array = []
			game._christine_ei_override = func(_c, _actor, skill_id, _valid):
				if skill_id == skill:
					order.append(["èi", actor.determined_cards.has(fee)])
					return "hp" if scenario == "intercepted" else ""
				order.append([skill_id, game.deck._discard.has(fee)])
				return ""
			game._tim_breath_ask_override = func(_tim, _actor, skill_id, _valid):
				if skill_id != skill: return false
				var already_affected = game._benny_followers.has(target) if skill == "信徒" else target.gender == "female"
				order.append(["ask", game.deck._discard.has(fee), already_affected])
				return true
			game._rps_override = func(p): return GameManager.RPS_ROCK if p == tim else GameManager.RPS_PAPER
			var result: int
			if skill == "信徒":
				result = await game._perform_benny_follower(actor, target)
			else:
				result = await game._perform_sally_woman(actor, target)
			var target_affected = game._benny_followers.get(target) == actor if skill == "信徒" else target.gender == "female"
			var tim_affected = game._benny_followers.get(tim) == actor if skill == "信徒" else tim.gender == "female"
			var label = "%s %s" % [skill, scenario]
			if scenario == "intercepted":
				check(result == 0 and order == [["èi", true]] and actor.determined_cards.has(fee)
					and not target_affected and not tim_affected and christine.hp == 4,
					"I05n-Q1 %s èi cancels original skill before payment or Breath" % label)
			else:
				var expected = [["èi", true]]
				if scenario == "loss": expected.append_array([["ask", true, false], ["呼吸", true]])
				check(result == 1 and order == expected and game.deck._discard.count(fee) == 1,
					"I05n-Q1/Q3 %s fee precedes Breath, the effect waits and an original target cannot start Breath" % label)
				check(target_affected and tim_affected and tim.hp == 4 and tim.hand_size() == 0,
					"I05n-Q3 %s legal Tim receives the effect without loss of HP or another fee" % label)
			await dispose_game(game)

func check_paid_skill_after_breath_dying():
	for skill in ["信徒", "女人"]:
		for rescued in [false, true]:
			var game: GameManager = tim_fixture(self)
			game.lan_enabled = false
			var tim: Player = game.players[1]
			var actor: Player = game.players[2]
			var target: Player = game.players[3]
			var helper: Player = game.players[4]
			var follower_skill = skill == "信徒"
			actor.general_name = "本尼·康绸尔" if follower_skill else "萨利·赛克斯"
			actor.benny_follower_enabled = follower_skill
			actor.sally_woman_enabled = not follower_skill
			actor.sally_lieqi_enabled = not follower_skill
			actor.sally_first_taken = not follower_skill
			actor.gender = "male" if follower_skill else "female"
			actor.hp = 1
			var fee = CardBase.create(CardData.CardSubType.PEACH)
			var rescue = CardBase.create(CardData.CardSubType.PEACH)
			actor.determined_cards.append(fee)
			helper.determined_cards.append(rescue)
			if follower_skill:
				game._benny_followers[helper] = actor
			game.turn_manager.current_player_idx = actor.seat_index
			game.turn_manager.play_actor_idx = actor.seat_index
			var breathing: Array[bool] = []
			game._tim_breath_ask_override = func(_tim, _actor, skill_id, _valid):
				if skill_id != skill: return false
				breathing.append(game.deck._discard.count(fee) == 1)
				return true
			game._rps_override = func(p): return GameManager.RPS_ROCK if p == tim else GameManager.RPS_SCISSORS
			var rescue_choices: Array[bool] = []
			game._rescue_choice_override = func(rescuer, dying, options):
				if rescuer != helper: return -1
				rescue_choices.append(dying == actor and options.has(CardData.CardSubType.PEACH))
				return CardData.CardSubType.PEACH if rescued else -1
			var result: int
			if follower_skill:
				result = await game._perform_benny_follower(actor, target)
			else:
				result = await game._perform_sally_woman(actor, target)
			var label = "%s, Peach %s" % [skill, "played" if rescued else "declined"]
			check(breathing == [true] and rescue_choices == [true] and game.deck._discard.count(fee) == 1
				and game.deck._discard.count(rescue) == int(rescued),
				"I05n-Q8 %s pays once and enters an actual rescue window" % label)
			check(actor.is_dead() == (not rescued) and not game._game_over and game._dying_contexts.is_empty()
				and (not rescued or (result == 1 and actor.hp == 1)),
				"I05n-Q8 %s resolves survival or final death while the game continues" % label)
			if follower_skill:
				check(game._benny_followers.has(target) == rescued and game._benny_followers.has(helper) == rescued
					and (not rescued or (game._benny_followers[target] == actor and game._benny_followers[helper] == actor)),
					"I05n-Q8 %s only a surviving Benny leaves his follower markers" % label)
			else:
				check(target.gender == ("female" if rescued else "male") and game._sally_woman_pending.is_empty(),
					"I05n-Q8 %s only a surviving Sally changes the target's gender" % label)
			await dispose_game(game)

func check_good_deed_breath_window():
	for scenario in ["declined", "lost", "damage", "transferred", "fatal"]:
		var game: GameManager = tim_fixture(self)
		game.lan_enabled = false
		var tim: Player = game.players[1]
		var simba: Player = game.players[2]
		var recipient: Player = game.players[3]
		var rescuer: Player = game.players[4]
		simba.general_name = "辛巴·古德曼"
		simba.simba_good_deeds_enabled = true
		simba.hp = 1
		var peach = CardBase.create(CardData.CardSubType.PEACH)
		rescuer.determined_cards.append(peach)
		if scenario == "damage":
			rescuer.determined_cards.append(CardBase.create(CardData.CardSubType.PEACH))
		if scenario == "transferred":
			recipient.determined_cards.append(CardBase.create(CardData.CardSubType.SACRIFICE))
			game._sacrifice_actor_override = func(actor, subject, _amount):
				return actor == recipient and subject == simba
		game.turn_manager.current_player_idx = simba.seat_index
		game.turn_manager.play_actor_idx = simba.seat_index
		game._simba_deed_choice_override = func(_owner, candidates, reclaim, _valid):
			return -1 if reclaim else candidates.find(recipient)
		var offered: Array = []
		game._tim_breath_ask_override = func(_tim, actor, skill, _valid):
			if skill != "做好事" or actor != simba: return false
			offered.append([simba.hp, simba.is_dying(), recipient.hp, recipient.good_deed_marks])
			return scenario != "declined"
		game._rps_override = func(p):
			if p == tim: return GameManager.RPS_ROCK
			return GameManager.RPS_SCISSORS if scenario in ["damage", "transferred", "fatal"] else GameManager.RPS_PAPER
		var rescue_windows: Array = []
		game._rescue_choice_override = func(actor, dying, _options):
			if actor != rescuer: return -1
			rescue_windows.append([dying.hp, recipient.good_deed_marks, tim.good_deed_marks])
			return -1 if scenario == "fatal" else CardData.CardSubType.PEACH
		var result = await game._perform_good_deed(simba)
		check(offered == [[0, true, 5, 0]],
			"I05n-Q9 Good Deed %s offers Breath after paying to DYING and before the grant" % scenario)
		if scenario == "fatal":
			check(rescue_windows == [[-1, 0, 0]] and simba.is_dead()
				and not game._game_over and game._dying_contexts.is_empty(),
				"I05n-Q10 the nested Breath damage causes final death in a continuing game")
			check(recipient.hp == 5 and recipient.good_deed_marks == 0 and tim.good_deed_marks == 0
				and game._simba_deed_pending.is_empty(),
				"I05n-Q10 Good Deed grants neither HP nor a marker after Simba dies during Breath")
			await dispose_game(game)
			continue
		var expected = [[-1, 0, 0], [0, 0, 0]] if scenario == "damage" else [[0, 1, int(scenario == "lost")]]
		check(rescue_windows == expected and simba.hp == 1 and game._dying_contexts.is_empty(),
			"I05n-Q9 Good Deed %s separates nested damage rescue from ordinary fee rescue" % scenario)
		check(result == 1 and recipient.hp == (5 if scenario == "transferred" else 6) and recipient.good_deed_marks == 1
			and tim.good_deed_marks == int(scenario == "lost") and tim.hp == (5 if scenario == "lost" else 4)
			and recipient.hand_size() == 0,
			"I05n-Q9 Good Deed %s grants the original effect once and includes a losing Tim" % scenario)
		await dispose_game(game)

func check_emergency_breath_window():
	for scenario in ["fatal", "rescued", "declined"]:
		var game: GameManager = tim_fixture(self)
		var attacker: Player = game.players[0]
		var tim: Player = game.players[1]
		var simba: Player = game.players[2]
		var recipient: Player = game.players[3]
		var rescuer: Player = game.players[4]
		simba.general_name = "辛巴·古德曼"
		simba.simba_emergency_enabled = true
		simba.hp = 1
		recipient.hp = 1
		var peach_count = 2 if scenario == "rescued" else 1
		for i in range(peach_count):
			rescuer.determined_cards.append(CardBase.create(CardData.CardSubType.PEACH))
		var emergency_targets: Array[Player] = []
		game._simba_emergency_choice_override = func(owner, target, _valid):
			if owner != simba: return -1
			emergency_targets.append(target)
			return 0 if target == recipient else -1
		var offers: Array = []
		game._tim_breath_ask_override = func(_tim, actor, skill, _valid):
			if skill != "急救" or actor != simba: return false
			offers.append([simba.hp, recipient.hp, recipient.good_deed_marks])
			return scenario != "declined"
		game._rps_override = func(p):
			return GameManager.RPS_ROCK if p == tim else GameManager.RPS_SCISSORS
		var rescues: Array = []
		game._rescue_choice_override = func(actor, dying, _options):
			if actor != rescuer: return -1
			rescues.append([dying, dying.hp, recipient.good_deed_marks])
			return -1 if scenario == "fatal" and dying == simba else CardData.CardSubType.PEACH
		var damage = await game._deal_damage_result(attacker, recipient, 1, PHYSICAL)
		check(damage.target == recipient and not damage.invalidated and offers == [[0, 0, 0]],
			"I05n-Q17 Emergency %s offers Breath after paying and before granting" % scenario)
		check(emergency_targets == [recipient], "I05n-Q18 Breath damage opens no self-target Emergency")
		var expected: Array
		match scenario:
			"fatal": expected = [[simba, -1, 0], [recipient, 0, 0]]
			"rescued": expected = [[simba, -1, 0], [simba, 0, 0]]
			_: expected = [[simba, 0, 1]]
		check(rescues == expected and recipient.hp == 1 and recipient.good_deed_marks == int(scenario != "fatal")
			and simba.is_dead() == (scenario == "fatal") and (simba.is_dead() or simba.hp == 1)
			and not game._game_over and game._dying_contexts.is_empty() and rescuer.determined_cards.is_empty(),
			"I05n-Q17 Emergency %s retains the proper grant and rescue continuation" % scenario)
		await dispose_game(game)

func check_surgery_breath_window():
	var game: GameManager = tim_fixture(self)
	game.lan_enabled = false
	var tim: Player = game.players[1]
	var sally: Player = game.players[2]
	sally.general_name = "萨利·赛克斯"
	sally.sally_smoking_enabled = true
	sally.sally_surgery_enabled = true
	sally.sally_smoke_uses = 3
	game.turn_manager.current_player_idx = sally.seat_index
	game.turn_manager.play_actor_idx = sally.seat_index
	var fee = CardBase.create(CardData.CardSubType.PEACH)
	sally.determined_cards.append(fee)
	var paid_round = game.turn_manager.rounds.round_id
	var observed: Array = []
	game._tim_breath_ask_override = func(_tim, _actor, skill, _valid):
		if skill != "肺部手术": return false
		observed.append([game.deck._discard.count(fee), sally.sally_surgery_pending, sally.sally_surgery_due_round])
		return true
	game._rps_override = func(p): return GameManager.RPS_ROCK if p == tim else GameManager.RPS_PAPER
	var result = await game._perform_sally_smoking(sally, true)
	check(observed == [[1, false, -1]] and tim.hp == 3,
		"I05n-Q7 the surgery fee is paid before Breath and losing Tim cannot receive the effect")
	check(result == GameManager.SallySkillOutcome.APPLIED and sally.sally_surgery_pending
		and not sally.sally_surgery_active and sally.sally_surgery_due_round == paid_round + 1,
		"I05n-Q7 surgery is scheduled for the next round after Breath settles")
	await dispose_game(game)

func check_smoking_breath_rescue_order():
	for tim_rescues in [false, true]:
		var game: GameManager = tim_fixture(self)
		game.lan_enabled = false
		var tim: Player = game.players[1]
		var sally: Player = game.players[2]
		var helper: Player = game.players[3]
		sally.general_name = "萨利·赛克斯"
		sally.sally_smoking_enabled = true
		sally.gender = "female"
		sally.hp = 1
		var peach = CardBase.create(CardData.CardSubType.PEACH)
		helper.determined_cards.append(peach)
		if tim_rescues: tim.hand.append(null)
		game.turn_manager.current_player_idx = sally.seat_index
		game.turn_manager.play_actor_idx = sally.seat_index
		var order: Array = []
		game._tim_breath_ask_override = func(_tim, actor, skill, _valid):
			if skill != "抽烟" or actor != sally: return false
			order.append([actor.hp, actor.is_dying(), actor.gender, actor.sally_smoke_active])
			return tim_rescues
		game._rps_override = func(p): return GameManager.RPS_ROCK if p == tim else GameManager.RPS_SCISSORS
		game._tim_breath_win_override = func(_tim, _actor, _options, _valid):
			return {"mode": "card", "sub": CardData.CardSubType.PEACH}
		game._rescue_choice_override = func(rescuer, dying, _options):
			if rescuer != helper: return -1
			order.append([dying.hp, helper.determined_cards.has(peach)])
			return CardData.CardSubType.PEACH
		var result = await game._perform_sally_smoking(sally)
		var expected = [[0, true, "female", false]]
		if not tim_rescues: expected.append([0, true])
		check(order == expected and helper.determined_cards.has(peach) == tim_rescues and tim.hand_size() == 0,
			"I05n-Q11 Breath is before ordinary rescue and Tim's Peach suppresses the ordinary request")
		check(result == GameManager.SallySkillOutcome.APPLIED and sally.hp == 1 and sally.gender == "male"
			and sally.sally_smoke_active and sally.sally_smoke_uses == 1 and game._dying_contexts.is_empty(),
			"I05n-Q11 Smoking establishes exactly once after either legitimate way to survive the fee")
		await dispose_game(game)

func check_smoking_breath_source_death():
	var game: GameManager = tim_fixture(self)
	game.lan_enabled = false
	var tim: Player = game.players[1]
	var sally: Player = game.players[2]
	var helper: Player = game.players[3]
	tim.gender = "female"
	sally.general_name = "萨利·赛克斯"
	sally.sally_smoking_enabled = true
	sally.gender = "female"
	sally.hp = 1
	helper.determined_cards.append(CardBase.create(CardData.CardSubType.PEACH))
	game.turn_manager.current_player_idx = sally.seat_index
	game.turn_manager.play_actor_idx = sally.seat_index
	game._tim_breath_ask_override = func(_tim, actor, skill, _valid):
		return skill == "抽烟" and actor == sally
	var gestures: Array[Player] = []
	game._rps_override = func(actor):
		gestures.append(actor)
		return GameManager.RPS_ROCK if actor == tim else GameManager.RPS_PAPER
	var offered_rescue: Array[Player] = []
	game._rescue_choice_override = func(rescuer, dying, _options):
		if rescuer == helper: offered_rescue.append(dying)
		return -1
	var result = await game._perform_sally_smoking(sally)
	check(result == GameManager.SallySkillOutcome.COST_FATAL and offered_rescue == [sally]
		and gestures == [tim, sally] and sally.is_dead() and not game._game_over,
		"I05n-Q12 Tim loses Breath, then Sally dies from the unpaid rescue in a continuing game")
	check(tim.hp == 4 and tim.gender == "female" and not tim.sally_smoke_active
		and not tim.sally_smoke_pending_boost and game._sally_skill_pending.is_empty(),
		"I05n-Q12 Sally's death cancels borrowed Smoking before Tim pays or changes state")
	await dispose_game(game)

func check_field_peach_breath_rescue():
	for fatal in [false, true]:
		var game: GameManager = tim_fixture(self)
		game.lan_enabled = false
		var david: Player = game.players[0]
		var tim: Player = game.players[1]
		var victim: Player = game.players[2]
		var helper: Player = game.players[3]
		game._david_rules_enabled = true
		david.general_name = "大卫·法米尔"
		david.hp = 1
		david.farm_good_fields = 1
		victim.hp = 0
		var helper_peach = CardBase.create(CardData.CardSubType.PEACH)
		helper.determined_cards.append(helper_peach)
		var actions: Array[CardActionEvent] = []
		game.card_action_committed.connect(func(event): actions.append(event))
		var order: Array = []
		game._tim_breath_ask_override = func(_tim, actor, skill, _valid):
			if actor != david or skill != "种田": return false
			order.append([david.farm_good_fields, david.farm_empty_fields, victim.hp, actions.size()])
			return fatal
		game._rps_override = func(p): return GameManager.RPS_ROCK if p == tim else GameManager.RPS_SCISSORS
		game._rescue_choice_override = func(rescuer, dying, _options):
			if dying != victim: return -1
			if rescuer == david: return GameManager.RESCUE_FIELD_PEACH
			if rescuer != helper: return -1
			order.append([david.is_dead(), victim.hp])
			return CardData.CardSubType.PEACH
		await game._resolve_dying(victim, null, "field_peach_breath")
		var expected = [[0, 0, 0, 0]]
		if fatal: expected.append([true, 0])
		check(order == expected and david.farm_good_fields == 0 and victim.hp == 1
			and game._dying_contexts.is_empty() and not game._game_over,
			"I05n-Q13 the field is paid before Breath and an unsuccessful virtual Peach leaves rescue running")
		check(david.is_dead() == fatal and david.farm_empty_fields == int(not fatal)
			and actions.size() == 1 and actions[0].is_virtual == (not fatal)
			and actions[0].actor_body == (helper if fatal else david)
			and game.deck._discard.has(helper_peach) == fatal,
			"I05n-Q13 David's Peach and empty field only occur after Breath if David survives")
		await dispose_game(game)

func check_field_nullification_breath():
	for good in [false, true]:
		for fatal in [false, true]:
			var game: GameManager = tim_fixture(self)
			var david: Player = game.players[0]
			var tim: Player = game.players[1]
			var helper: Player = game.players[2]
			var source: Player = game.players[4]
			game._david_rules_enabled = true
			david.general_name = "大卫·法米尔"
			david.hp = 1
			david.farm_good_fields = int(good)
			david.farm_empty_fields = int(not good)
			if fatal:
				helper.determined_cards.append(CardBase.create(CardData.CardSubType.NULLIFICATION))
			var actions: Array[CardActionEvent] = []
			game.card_action_committed.connect(func(event): actions.append(event))
			var observed: Array = []
			game._nullify_override = func(): return true
			game._tim_breath_ask_override = func(_tim, actor, skill, _valid):
				if actor != david or skill != "种田": return false
				observed.append([david.hp, david.farm_empty_fields, david.farm_good_fields, actions.size()])
				return fatal
			game._rps_override = func(p): return GameManager.RPS_ROCK if p == tim else GameManager.RPS_SCISSORS
			game._rescue_choice_override = func(_p, _dying, _options): return -1
			var result = await game._ask_nullification_chain_result("【决斗】", func(): return true, source, source)
			check(observed == [[1, 0, 0, 0]] and game._dying_contexts.is_empty() and not game._game_over,
				"I05n-Q14 the field is spent before Breath and good-field healing waits")
			check(result == GameManager.NullificationOutcome.NULLIFIED and actions.size() == 1
				and actions[0].actor_body == (helper if fatal else david) and actions[0].is_virtual == (not fatal)
				and david.is_dead() == fatal and david.hp == (0 if fatal else (2 if good else 1)),
				"I05n-Q14 final death omits the field counter and the next player can counter")
			await dispose_game(game)

func check_lantern_breath_rescue_order(borrowed: bool = false):
	var game: GameManager = tim_fixture(self)
	var philipp: Player = game.players[0]
	var tim: Player = game.players[1]
	var helper: Player = game.players[2]
	var target: Player = game.players[3]
	var steve: Player = philipp if borrowed else game.players[4]
	if not borrowed:
		philipp.general_name = "菲利普·霓虹"
		philipp.philipp_lantern_enabled = true
	philipp.hp = 4
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	steve.steve_learned_skill = "九莲宝灯" if borrowed else "èi"
	if not borrowed: steve.hand.append(null)
	if borrowed:
		var detail = PlayerDetailPopup.create(game._detail_popup_root, steve, 0, steve)
		var actions = detail._skills_container.get_children().filter(
			func(child): return child is Button and "【九莲宝灯】" in child.text)
		check(actions.size() == 1, "UB-Q66 Steve's own detail shows one borrowed Lantern action")
	tim.hand.append(null)
	for i in 5:
		helper.determined_cards.append(CardBase.create(CardData.CardSubType.PEACH))
	var observed: Array = []
	var rescues: Array = []
	var at_learning: Array[bool] = []
	var capture_learning = func():
		var event = game.action_history.entries.back()
		if event.actor == steve.seat_index and "【学习】取得【呼吸】" in event.text:
			at_learning.append(target.philipp_sealed)
	game.action_history.changed.connect(capture_learning)
	game._tim_breath_ask_override = func(responder, actor, skill, _valid):
		if responder != tim or actor != philipp or skill != "九莲宝灯": return false
		observed.append([philipp.hp, philipp.is_dying(), target.philipp_sealed, steve.steve_learned_skill])
		return true
	game._rps_override = func(p): return GameManager.RPS_ROCK if p == tim else GameManager.RPS_SCISSORS
	game._tim_breath_win_override = func(_tim, _actor, _options, _valid):
		return {"mode": "card", "sub": CardData.CardSubType.PEACH}
	game._rescue_choice_override = func(body, dying, _options):
		if body != helper: return -1
		rescues.append([dying.hp, target.philipp_sealed])
		return CardData.CardSubType.PEACH
	var bridge = LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	var results: Array = []
	var launch = func(): results.append(await game._perform_philipp_lantern(philipp))
	launch.call()
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
	var token = controls.token(bridge, philipp.seat_index, target.player_name)
	check(not token.is_empty() and bridge.submit(philipp.seat_index, token),
		"I05n-Q15 the actual Lantern selection confirms the target")
	check(observed == [[-5, true, false, "九莲宝灯"]] and rescues == [[-4, false], [-3, false], [-2, false], [-1, false], [0, false]]
		and tim.hand_size() == 0 and helper.hand_size() == 0 and steve.hand_size() == (0 if borrowed else 1),
		"I05n-Q15 Tim's peach leaves five ordinary peaches to pay while seal remains pending")
	check(results == [1] and philipp.hp == 1 and target.philipp_sealed and game._dying_contexts.is_empty(),
		"I05n-Q15 Lantern seals only after Philipp survives")
	if borrowed:
		check(at_learning == [true] and steve.has_steve_borrowed_skill("呼吸"),
			"UB-Q66 Study changes only after the rescued Steve completes the Lantern seal")
	game.action_history.changed.disconnect(capture_learning)
	bridge.game = null
	bridge.queue_free()
	await dispose_game(game)

func check_han_paid_heal_breath():
	for rescue in [false, true]:
		var game: GameManager = tim_fixture(self)
		game.lan_enabled = false
		var tim: Player = game.players[1]
		var philipp: Player = game.players[2]
		var recipient: Player = game.players[3] if rescue else philipp
		philipp.general_name = "菲利普·霓虹"
		philipp.philipp_han_enabled = true
		philipp.philipp_han_marks = 3 if rescue else 1
		philipp.hp = 1
		tim.philipp_han_marks = 1
		tim.hp = 3
		var offered: Array = []
		game._tim_breath_ask_override = func(_tim, actor, skill, _valid):
			if actor != philipp or skill != "下番": return false
			offered.append([philipp.philipp_han_marks, recipient.hp, tim.philipp_han_marks])
			return not rescue
		game._rps_override = func(p): return GameManager.RPS_ROCK if p == tim else GameManager.RPS_PAPER
		game._rescue_choice_override = func(actor, dying, _options):
			return GameManager.RESCUE_HAN if actor == philipp and dying == recipient else -1
		if rescue:
			recipient.hp = 0
			await game._resolve_dying(recipient, null, "han_breath_rescue")
		else:
			game.turn_manager.current_player_idx = philipp.seat_index
			game.turn_manager.play_actor_idx = philipp.seat_index
			await game._spend_philipp_han_for_self(philipp, 1)
		check(offered == [[0, 0 if rescue else 1, 1]],
			"I05n-Q7 Han spends the marks before Breath, with healing still pending")
		check(philipp.philipp_han_marks == 0 and recipient.hp == (1 if rescue else 2)
			and tim.hp == (3 if rescue else 4) and tim.philipp_han_marks == int(rescue),
			"I05n-Q7 Han applies the original healing and eligible borrowed healing once")
		await dispose_game(game)

func check_yes_ah_breath_rescue_order():
	for tim_rescues in [false, true]:
		var game: GameManager = tim_fixture(self)
		var amputee: Player = game.players[0]
		var tim: Player = game.players[1]
		var helper: Player = game.players[2]
		var source: Player = game.players[4]
		amputee.general_name = "安普提·斯丢皮得"
		amputee.hp = 1
		if tim_rescues: tim.determined_cards.append(CardBase.create(CardData.CardSubType.PEACH))
		var helper_peach = CardBase.create(CardData.CardSubType.PEACH)
		helper.determined_cards.append(helper_peach)
		var effects: Array = []
		game.card_action_committed.connect(func(action):
			effects.append([action.actor_body, action.sub_type, action.is_virtual, amputee.hp, amputee.is_dead()]))
		var order: Array = []
		game._tim_breath_ask_override = func(_tim, actor, skill, _valid):
			if actor != amputee or skill != "是~啊~": return false
			order.append([actor.hp, actor.is_dying(), effects.size()])
			return tim_rescues
		game._rps_override = func(p): return GameManager.RPS_ROCK if p == tim else GameManager.RPS_SCISSORS
		game._tim_breath_win_override = func(_tim, _actor, _options, _valid):
			return {"mode": "card", "sub": CardData.CardSubType.PEACH}
		game._rescue_choice_override = func(rescuer, dying, _options):
			if rescuer == helper: order.append([dying.hp, effects.size()])
			return -1
		var attempted = [false]
		game._nullify_override = func():
			if attempted[0] or game._input_seat != amputee.seat_index: return false
			attempted[0] = true
			return true
		var result = await game._ask_nullification_chain_result("【决斗】", func(): return true, source, source)
		var expected = [[0, true, 0]]
		if not tim_rescues: expected.append([0, 0])
		check(order == expected and helper.determined_cards.has(helper_peach) and game._dying_contexts.is_empty(),
			"I05n-Q16 Breath sees the fee at zero HP and an effective Peach bypasses ordinary rescue")
		var counters = effects.filter(func(card): return card[1] == CardData.CardSubType.NULLIFICATION)
		check(result == GameManager.NullificationOutcome.NULLIFIED and counters == [
			[amputee, CardData.CardSubType.NULLIFICATION, true, 1 if tim_rescues else 0, not tim_rescues]],
			"I05n-Q16 the virtual counter commits after rescue or final death under Q20")
		await dispose_game(game)

func check_egg_heal_breath_window():
	for self_rescue in [false, true]:
		var game: GameManager = tim_fixture(self)
		var chris: Player = game.players[0]
		var tim: Player = game.players[1]
		chris.general_name = "克里斯·西弗"
		chris.hp = 0 if self_rescue else 2
		chris.fire_dragon_eggs = 1
		var offers: Array = []
		game._tim_breath_ask_override = func(_tim, actor, skill, _valid):
			if actor != chris or skill != "火龙": return false
			offers.append([chris.fire_dragon_eggs, chris.hp])
			return true
		game._rps_override = func(p):
			return GameManager.RPS_ROCK if p == tim else GameManager.RPS_SCISSORS
		var card_serial = game._card_action_serial
		if self_rescue:
			game._rescue_choice_override = func(rescuer, dying, options):
				return GameManager.RESCUE_EGG if rescuer == chris and dying == chris and options.has(GameManager.RESCUE_EGG) else -1
			await game._resolve_dying(chris, null, "test_egg_rescue")
		else:
			game._egg_heal_override = func(): return 0
			await game._on_egg_heal_clicked(chris)
		check(offers == [[0, 0 if self_rescue else 2]] and chris.fire_dragon_eggs == 0,
			"I05n-Q7 %s spends the egg before Breath and heals afterward" % ("rescue" if self_rescue else "play"))
		check(chris.hp == (1 if self_rescue else 3) and game._card_action_serial == card_serial
			and game._dying_contexts.is_empty() and game._egg_rescue_turns.is_empty(),
			"I05n-Q7 Breath damage settles before the 2 HP egg heal without making a card action")
		await dispose_game(game)

func check_summon_breath_window():
	for fatal in [false, true]:
		var game: GameManager = tim_fixture(self)
		var chris: Player = game.players[0]
		var tim: Player = game.players[1]
		chris.general_name = "克里斯·西弗"
		chris.hp = 1
		chris.hand.assign([null, null, null])
		chris.fire_dragon_eggs = 1
		var offers: Array = []
		game._tim_breath_ask_override = func(_tim, actor, skill, _valid):
			if actor != chris or skill != "火龙": return false
			offers.append([chris.hand_size(), chris.fire_dragon_eggs, game.unit_registry.active_units().size()])
			return fatal
		game._rps_override = func(p):
			return GameManager.RPS_ROCK if p == tim else GameManager.RPS_SCISSORS
		var result = await game._perform_summon_dragon(chris)
		check(result == 1 and offers == [[0, 0, 0]] and chris.hand_size() == 0 and chris.fire_dragon_eggs == 0,
			"I05n-Q7 both summon costs are paid before Breath and no unit has been placed")
		check(chris.is_dead() == fatal and game.unit_registry.active_units().size() == int(not fatal)
			and not game._game_over and game._summon_dragon_pending.is_empty(),
			"I05n-Q7 paid dragon summon attaches only after the Breath window with a living owner")
		await dispose_game(game)

func check_roar_after_breath_death():
	var game: GameManager = tim_fixture(self)
	var chris: Player = game.players[0]
	var tim: Player = game.players[1]
	var target: Player = game.players[2]
	var helper: Player = game.players[4]
	chris.general_name = "克里斯·西弗"
	chris.hp = 1
	chris.hand.assign([null, null, null])
	chris.fire_dragon_eggs = 1
	game._tim_breath_ask_override = func(_tim, _actor, _skill, _valid): return false
	check(await game._perform_summon_dragon(chris) == 1, "I05n-Q19 setup uses the real paid summon")
	var dragon = game.unit_registry.active_units()[0]
	var id = game.unit_registry.id_for(dragon)
	game.fire_dragon_state.begin_turn(id, 1)
	game.fire_dragon_state.begin_turn(id, 2)
	helper.general_name = "史蒂夫·UB"
	helper.steve_learning_enabled = true
	helper.steve_learned_skill = "èi"
	game._roar_choice_override = func(_actor, options):
		return options.find(options.filter(func(option): return option.target == target)[0])
	helper.determined_cards.append(CardBase.create(CardData.CardSubType.PEACH))
	var offers: Array = []
	game._tim_breath_ask_override = func(responder, actor, skill, _valid):
		if responder != tim or actor != chris or skill != "恶龙咆哮": return false
		offers.append([chris.fire_dragon_eggs, dragon.is_dead(), target.hp, helper.steve_learned_skill])
		return true
	game._rps_override = func(p):
		return GameManager.RPS_ROCK if p == tim else GameManager.RPS_SCISSORS
	var rescues: Array = []
	game._rescue_choice_override = func(rescuer, dying, _options):
		if rescuer == helper:
			var context = game._dying_contexts[dying]
			rescues.append([dying, context.killer, context.effect_chain.damage.element, context.effect_chain.damage.applied_amount])
		return -1
	var result = await game._perform_roar(chris)
	check(result == 1 and offers == [[0, true, 5, "恶龙咆哮"]] and chris.is_dead() and target.is_dead() and target.hp == -1,
		"I05n-Q19 Roar pays once and deals six to its original target despite Chris's death")
	check(rescues == [[chris, tim, PHYSICAL, 1], [target, null, EffectChain.DamageType.FIRE, 6]]
		and not game._game_over and game._dying_contexts.is_empty(),
		"I05n-Q19 Roar remains fire damage and has no source after Chris dies")
	await dispose_game(game)

func check_steve_borrowed_medicine():
	var game: GameManager = tim_fixture(self)
	game.lan_enabled = false
	var chris: Player = game.players[0]
	var tim: Player = game.players[1]
	var first: Player = game.players[2]
	var second: Player = game.players[3]
	var steve: Player = game.players[4]
	chris.general_name = "克里斯·西弗"
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	var first_card = CardBase.create(CardData.CardSubType.PEACH)
	var second_card = CardBase.create(CardData.CardSubType.STRIKE)
	first.determined_cards = [first_card]
	second.determined_cards = [second_card]
	game.turn_manager.current_phase = TurnManager.Phase.DRAW
	game._medicine_choice_override = func(p, _selections):
		return [first] if p == chris else [second]
	game._tim_breath_ask_override = func(responder, actor, skill, _valid):
		return responder == tim and actor == steve and skill == "偷药品"
	game._rps_override = func(p): return GameManager.RPS_ROCK if p == tim else GameManager.RPS_SCISSORS
	check(await game._draw_phase_cards(chris) and steve.has_steve_borrowed_skill("偷药品")
		and chris.hand == [first_card] and first.hand_size() == 0,
		"Study learns Medicine from the original resolved transfer")
	game.turn_manager.current_player_idx = steve.seat_index
	game.turn_manager.play_actor_idx = steve.seat_index
	game.turn_manager.turn_id += 1
	var hp = steve.hp
	check(await game._draw_phase_cards(steve) and steve.hand == [second_card]
		and second.hand_size() == 0 and steve.hp == hp - 1 and steve.has_steve_borrowed_skill("呼吸"),
		"Borrowed Medicine replaces the draw, transfers the same card, then changes to Breath")
	await dispose_game(game)

func check_steve_borrowed_dragon_roar():
	var game: GameManager = tim_fixture(self)
	game.lan_enabled = false
	var chris: Player = game.players[0]
	var tim: Player = game.players[1]
	var chris_target: Player = game.players[2]
	var steve_target: Player = game.players[3]
	var steve: Player = game.players[4]
	chris.general_name = "克里斯·西弗"
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	game._grant_initial_dragon_eggs()
	game._tim_breath_ask_override = func(responder, actor, skill, _valid):
		return responder == tim and actor == steve and skill == "恶龙咆哮"
	game._rps_override = func(p): return GameManager.RPS_ROCK if p == tim else GameManager.RPS_SCISSORS
	for owner in [chris, steve]:
		owner.hand.assign([null, null, null])
		game.turn_manager.current_player_idx = owner.seat_index
		game.turn_manager.play_actor_idx = owner.seat_index
		check(await game._perform_summon_dragon(owner) == 1, "Both owners hatch from their own opening egg")
		var body = game.unit_registry.turn_units().filter(
			func(unit): return game.unit_registry.entry(game.unit_registry.id_for(unit)).summoner == owner)[0]
		var unit_id = game.unit_registry.id_for(body)
		game.fire_dragon_state.begin_turn(unit_id, 1)
		game.fire_dragon_state.begin_turn(unit_id, 2)
	for target in [chris_target, steve_target]:
		target.max_hp = 8
		target.hp = 8
	game._roar_choice_override = func(owner, options):
		return options.find(options.filter(func(option):
			return game.unit_registry.entry(option.id).summoner == owner \
				and option.target == (chris_target if owner == chris else steve_target))[0])
	game.turn_manager.current_player_idx = chris.seat_index
	game.turn_manager.play_actor_idx = chris.seat_index
	check(await game._perform_roar(chris) == 1 and chris_target.hp == 2
		and steve.has_steve_borrowed_skill("恶龙咆哮") and game.fire_dragon_state.has_dragon(steve),
		"An actual Chris Roar teaches Steve while leaving his own resources")
	game.turn_manager.current_player_idx = steve.seat_index
	game.turn_manager.play_actor_idx = steve.seat_index
	var hp = steve.hp
	check(await game._perform_roar(steve) == 1 and steve_target.hp == 2 and steve.hp == hp - 1
		and steve.fire_dragon_eggs == 0 and game.unit_registry.turn_units().is_empty()
		and steve.has_steve_borrowed_skill("呼吸"),
		"Borrowed Roar pays an egg and a dragon, resolves six fire damage and then changes to Breath")
	await dispose_game(game)

func check_steve_borrowed_campus():
	var game: GameManager = tim_fixture(self)
	var jackie: Player = game.players[0]
	var tim: Player = game.players[1]
	var first: Player = game.players[2]
	var second: Player = game.players[3]
	var steve: Player = game.players[4]
	jackie.general_name = "杰基·斯特朗"
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	steve.steve_learned_skill = "èi"
	for actor in [jackie, first, second, steve]:
		actor.hand.append(null)
	game._tim_breath_ask_override = func(responder, actor, skill, _valid):
		return responder == tim and actor == steve and skill == "校园霸主"
	game._rps_override = func(p):
		if p == jackie or p == tim: return GameManager.RPS_ROCK
		return GameManager.RPS_PAPER if p == second else GameManager.RPS_SCISSORS
	await game._execute_campus_dominator(jackie, first)
	check(steve.has_steve_borrowed_skill("校园霸主") and steve.hand_size() == 1
		and jackie.hand_size() == 0 and first.hand_size() == 0 and first.hp == first.max_hp - 1,
		"Study learns Campus Dominator before interception, then the original costs and contest resolve")
	game.turn_manager.current_player_idx = steve.seat_index
	game.turn_manager.play_actor_idx = steve.seat_index
	game._set_input_player(steve)
	var bridge = LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	var movements = load("res://Test/i04_movement_cases.gd").new()
	var seat = steve.seat_index
	check(bridge.submit(seat, bridge.snapshot(seat).targets.get(str(seat), "")), "Steve opens his detail on the host")
	await process_frame
	var token = movements.find(bridge.snapshot(seat), "【校园霸主】")
	check(not token.is_empty() and not bridge.submit(first.seat_index, token) and bridge.submit(seat, token),
		"The borrowed Campus Dominator is available only to the acting seat")
	await process_frame
	check(bridge.submit(seat, bridge.snapshot(seat).targets.get(str(second.seat_index), "")),
		"The original target selection authorizes the borrowed skill")
	check(steve.hand_size() == 0 and second.hand_size() == 0
		and steve.hp == steve.max_hp - 1 and second.hp == second.max_hp - 1
		and steve.has_steve_borrowed_skill("呼吸"),
		"Borrowed Campus Dominator pays, finishes the original contest, then learns Breath")
	bridge.game = null
	bridge.queue_free()
	await dispose_game(game)

func check_sao_hide_breath_replacement():
	var game: GameManager = tim_fixture(self)
	var amputee: Player = game.players[0]
	var tim: Player = game.players[1]
	amputee.general_name = "安普提·斯丢皮得"
	amputee.hand.append(null)
	tim.hand.append(null)
	game._sao_type_override = func(): return "weapon"
	var offers: Array = []
	game._tim_breath_ask_override = func(_tim, actor, skill, _valid):
		if actor != amputee or skill != "苕": return false
		offers.append([amputee.hand_size(), amputee.equipment.has("weapon")])
		return true
	game._rps_override = func(p): return GameManager.RPS_ROCK if p == tim else GameManager.RPS_SCISSORS
	game._tim_breath_win_override = func(_tim, _actor, _options, _valid):
		return {"mode": "card", "sub": CardData.CardSubType.QILING_BOW}
	var bow_cards: Array[CardBase] = []
	game.card_action_committed.connect(func(action):
		if action.actor_body == tim and action.sub_type == CardData.CardSubType.QILING_BOW:
			bow_cards.append(action.card))
	await game._do_sao_hide(amputee, false)
	var hidden = amputee.get_hidden_equipment_card("weapon")
	check(offers == [[0, false]] and bow_cards.size() == 1 and tim.hand_size() == 0,
		"I05n-Q20 Breath sees one paid hand card and an empty slot, then commits the actual bow")
	check(hidden != null and hidden.hidden_category == "weapon" and bow_cards.size() == 1 and game.deck._discard.count(bow_cards[0]) == 1
		and not game.deck._discard.has(hidden) and game._pending_card_actions.is_empty(),
		"I05n-Q20 the paid hidden weapon replaces and discards the exact equipped bow")
	var reveal_offers: Array[CardBase] = []
	game._sao_reveal_sub_override = func(): return CardData.CardSubType.QINGLONG_BLADE
	game._tim_breath_ask_override = func(_tim, actor, skill, _valid):
		if actor == amputee and skill == "苕":
			reveal_offers.append(amputee.get_hidden_equipment_card("weapon"))
		return false
	check(await game._do_sao_reveal(amputee) == 1 and hidden != null and reveal_offers == [hidden]
		and amputee.get_equipment_card("weapon") == hidden and hidden.sub_type == CardData.CardSubType.QINGLONG_BLADE,
		"I05n-Q1 voluntary reveal offers Breath before declaring the hidden weapon")
	await dispose_game(game)

func check_sao_mount_after_breath():
	for last_slot in [false, true]:
		var game: GameManager = tim_fixture(self)
		var amputee: Player = game.players[0]
		var tim: Player = game.players[1]
		amputee.general_name = "安普提·斯丢皮得"
		amputee.hand.append(null)
		tim.hand.append(null)
		var previously_equipped: Array[CardBase] = []
		var initial_count = 3 if last_slot else 2
		for index in range(initial_count):
			var mount = CardBase.create(CardData.CardSubType.MOUNT_MINUS)
			amputee.equip_card_to_slot(Player.MOUNT_SLOTS[index], mount)
			previously_equipped.append(mount)
		var first_empty = amputee.get_free_mount_slot()
		game._sao_type_override = func(): return "mount"
		var offers: Array = []
		game._tim_breath_ask_override = func(_tim, actor, skill, _valid):
			if actor != amputee or skill != "苕": return false
			offers.append([amputee.hand_size(), amputee.has_hidden_equip(), amputee.get_free_mount_slot()])
			return true
		game._rps_override = func(p):
			return GameManager.RPS_ROCK if p == tim else GameManager.RPS_SCISSORS
		game._tim_breath_win_override = func(_tim, _actor, _options, _valid):
			return {"mode": "card", "sub": CardData.CardSubType.MOUNT_PLUS}
		var gained: Array[CardBase] = []
		game.card_action_committed.connect(func(action):
			if action.actor_body == tim and action.sub_type == CardData.CardSubType.MOUNT_PLUS:
				gained.append(action.card))
		await game._do_sao_hide(amputee, false)
		var destination = first_empty if last_slot else Player.MOUNT_SLOTS[initial_count + 1]
		var hidden = amputee.get_hidden_equipment_card(destination)
		check(offers == [[0, false, first_empty]] and hidden != null and hidden.hidden_category == "mount",
			"I05n-Q21 the paid hidden mount settles after Breath in the correct slot")
		check(gained.size() == 1 and game.deck._discard.count(gained[0]) == int(last_slot)
			and (last_slot or amputee.get_equipment_card(first_empty) == gained[0])
			and previously_equipped.all(func(card): return amputee.equipment_cards.values().has(card)),
			"I05n-Q21 only a full board replaces Tim's exact mount; original mounts stay equipped")
		await dispose_game(game)

func check_nathaniel_awakens_before_breath():
	var game: GameManager = tim_fixture(self)
	var attacker: Player = game.players[0]
	var tim: Player = game.players[1]
	var nate: Player = game.players[2]
	nate.general_name = "纳撒尼尔·艾尔可霍"
	nate.nathaniel_enabled = true
	nate.hp = 3
	var peach = CardBase.create(CardData.CardSubType.PEACH)
	tim.determined_cards.append(peach)
	var offers: Array = []
	game._tim_breath_ask_override = func(_tim, actor, skill, _valid):
		if actor != nate or skill != "减肥成功": return false
		offers.append([nate.hp, nate.max_hp, nate.hand_size(), nate.nathaniel_slim])
		return true
	game._rps_override = func(p):
		return GameManager.RPS_ROCK if p == tim else GameManager.RPS_SCISSORS
	game._tim_breath_win_override = func(_tim, _actor, _options, _valid):
		return {"mode": "card", "sub": CardData.CardSubType.PEACH}
	var actions: Array[CardActionEvent] = []
	game.card_action_committed.connect(func(action):
		if action.sub_type == CardData.CardSubType.PEACH:
			actions.append(action))
	var damage = await game._deal_damage_result(attacker, nate, 1, PHYSICAL)
	check(not damage.invalidated and offers == [[2, 2, 2, true]],
		"I05n-Q22 Meat Forest triggers the complete awakening before Breath")
	check(nate.hp == 2 and nate.max_hp == 2 and nate.hand_size() == 2
		and tim.hand_size() == 0 and game.deck._discard.count(peach) == 1,
		"I05n-Q22 Tim spends the Peach without healing the now-full recipient")
	check(actions.size() == 1 and actions[0].actor_body == tim and actions[0].card == peach
		and actions[0].settlement_completed and game._pending_card_actions.is_empty(),
		"I05n-Q22 the full-HP Peach is a real, completed card use")
	await dispose_game(game)

func check_jiuchi_breath_before_awakening():
	for loss in [1, 2]:
		var game: GameManager = tim_fixture(self)
		var attacker: Player = game.players[0]
		var tim: Player = game.players[1]
		var nate: Player = game.players[2]
		nate.general_name = "纳撒尼尔·艾尔可霍"
		nate.nathaniel_enabled = true
		nate.hp = 3
		var peach = CardBase.create(CardData.CardSubType.PEACH)
		tim.determined_cards.append(peach)
		var offered: Array = []
		game._tim_breath_ask_override = func(_tim, actor, skill, _valid):
			if actor != nate: return false
			offered.append([skill, nate.hp, nate.max_hp, nate.nathaniel_slim, nate.hand_size()])
			return skill == "酒池"
		game._rps_override = func(p):
			return GameManager.RPS_ROCK if p == tim else GameManager.RPS_SCISSORS
		game._tim_breath_win_override = func(_tim, _actor, _options, _valid):
			return {"mode": "card", "sub": CardData.CardSubType.PEACH}
		var damage = await game._deal_damage_result(attacker, nate, loss, PHYSICAL)
		check(not damage.invalidated and offered.has(["酒池", 3 - loss, 5, false, 0])
			and game.deck._discard.count(peach) == 1 and tim.hand_size() == 0,
			"I05n-Q24 the actual Wine Pool Breath Peach is spent before awakening")
		if loss == 1:
			check(offered == [["酒池", 2, 5, false, 0]] and nate.hp == 3 and nate.max_hp == 5
				and not nate.nathaniel_slim and nate.hand_size() == 0,
				"I05n-Q24 healing above two leaves no awakening or draw")
			var second = await game._deal_damage_result(attacker, nate, 1, PHYSICAL)
			check(not second.invalidated and offered == [["酒池", 2, 5, false, 0], ["减肥成功", 2, 2, true, 2]]
				and nate.hp == 2 and nate.max_hp == 2 and nate.nathaniel_slim and nate.hand_size() == 2,
				"I05n-Q24 a later loss to two still triggers awakening in the same turn")
		else:
			check(offered == [["酒池", 1, 5, false, 0], ["减肥成功", 2, 2, true, 2]]
				and nate.hp == 2 and nate.max_hp == 2 and nate.nathaniel_slim and nate.hand_size() == 2,
				"I05n-Q24 healing up to two still lets the original loss trigger awakening")
		await dispose_game(game)

func check_diet_threshold_before_breath():
	var game: GameManager = tim_fixture(self)
	var nate: Player = game.players[0]
	var tim: Player = game.players[1]
	nate.general_name = "纳撒尼尔·艾尔可霍"
	nate.nathaniel_enabled = true
	nate.hp = 3
	var peach = CardBase.create(CardData.CardSubType.PEACH)
	tim.determined_cards.append(peach)
	var offered: Array = []
	game._tim_breath_ask_override = func(_tim, actor, skill, _valid):
		if actor != nate: return false
		offered.append([skill, nate.hp, nate.max_hp, nate.hand_size()])
		return skill == "减肥"
	game._rps_override = func(p):
		return GameManager.RPS_ROCK if p == tim else GameManager.RPS_SCISSORS
	game._tim_breath_win_override = func(_tim, _actor, _options, _valid):
		return {"mode": "card", "sub": CardData.CardSubType.PEACH}
	game.turn_manager.current_phase = TurnManager.Phase.START
	await game._do_start(nate.seat_index)
	check(offered.any(func(row): return row == ["减肥成功", 2, 2, 2])
		and offered.back() == ["减肥", 2, 2, 2] and game.deck._discard.count(peach) == 1,
		"I05n Diet reaches awakening before its Breath Peach can heal")
	check(nate.hp == 2 and nate.max_hp == 2 and nate.nathaniel_slim
		and not nate.nathaniel_extra_draw and nate.hand_size() == 4,
		"I05n Diet awakening preserves NA-Q8: two awakening cards, ordinary draw, no Yingzi")
	await dispose_game(game)

func check_awakening_releases_state_after_invalid_breath():
	var game: GameManager = tim_fixture(self)
	var stephen: Player = game.players[0]
	stephen.general_name = "史蒂芬·彼特先斯"
	stephen.max_hp = 3
	stephen.hp = 3
	var offers: Array = []
	game._awaken_pick_override = func(): return 1
	game._tim_breath_ask_override = func(_tim, actor, skill, _valid):
		if actor != stephen or skill != "觉醒": return false
		offers.append([stephen.hp, stephen.hand_size(), stephen.awake_choice])
		return GameManager.CHOICE_INVALID
	var awakened = await game._await_hand_awakening(stephen)
	check(awakened == GameManager.CHOICE_INVALID and offers == [[2, 2, 1]]
		and not game._awaken_in_progress.has(stephen),
		"I05n awakening releases its own resolution state even when Breath is invalidated")
	check(await game._await_hand_awakening(stephen) == 0 and stephen.max_hp == 2
		and stephen.hand_size() == 2 and stephen.awake_choice == 1 and offers.size() == 1,
		"I05n retry preserves the completed awakening without a second draw or Breath")
	await dispose_game(game)

func check_paid_marker_breath_windows():
	for scenario in ["han", "gain", "give", "give_to_tim", "invalidated"]:
		var game: GameManager = tim_fixture(self)
		game.lan_enabled = false
		var tim: Player = game.players[1]
		var actor: Player = game.players[2]
		var target: Player = tim if scenario == "give_to_tim" else game.players[3]
		var is_han = scenario == "han"
		var is_give = scenario in ["give", "give_to_tim"]
		actor.general_name = "菲利普·霓虹" if is_han else "托尼·巴斯基得博"
		actor.philipp_han_enabled = is_han
		actor.tony_basketball_enabled = not is_han
		var fee = CardBase.create(CardData.CardSubType.PEACH)
		if is_give:
			actor.gain_basketball_marks(3, true)
		else:
			actor.determined_cards.append(fee)
		game.turn_manager.current_player_idx = actor.seat_index
		game.turn_manager.play_actor_idx = actor.seat_index
		var paid_turn = game.turn_manager.turn_id
		var offers: Array = []
		game._tim_breath_ask_override = func(_tim, _actor, skill, _valid):
			if skill != ("下番" if is_han else "篮球"): return false
			offers.append([game.deck._discard.count(fee), actor.philipp_han_pending_marks,
				actor.basketball_marks, target.basketball_marks, target.playing_basketball])
			return GameManager.CHOICE_INVALID if scenario == "invalidated" else true
		game._rps_override = func(p): return GameManager.RPS_ROCK if p == tim else GameManager.RPS_PAPER
		var result: int
		if is_han:
			result = await game._activate_philipp_han(actor)
		elif is_give:
			result = await game._activate_tony_give_basketball(actor, target, 2)
		else:
			result = await game._activate_tony_gain_basketball(actor)
		var expected = [] if scenario == "give_to_tim" else [[0, 0, 1, 0, false]] if is_give else [[1, 0, 0, 0, false]]
		check(offers == expected and game.deck._discard.count(fee) == int(not is_give),
			"I05n-Q7 %s confirms the exact payment before Breath, with no grant yet" % scenario)
		match scenario:
			"han":
				check(result == 1 and actor.philipp_han_pending_marks == 1 and tim.philipp_han_pending_marks == 1
					and actor.philipp_han_paid_turn == paid_turn and tim.philipp_han_paid_turn == paid_turn
					and actor.philipp_han_marks == 0 and tim.philipp_han_marks == 0,
					"I05n-Q7 original and borrowed Han are registered together for later collection")
			"gain":
				check(result == 1 and actor.basketball_marks == 1 and actor.playing_basketball
					and tim.basketball_marks == 1 and tim.playing_basketball,
					"I05n-Q7 original and borrowed Basketball each grant one mark and playing status")
			"give", "give_to_tim":
				check(result == 1 and actor.basketball_marks == 1 and target.basketball_marks == 2
					and target.playing_basketball and tim.basketball_marks == (2 if target == tim else 1)
					and tim.playing_basketball and tim.hp == 4,
					"I05n-Q3 original recipient receives two marks, Tim only gets a separate mark if he joined")
			"invalidated":
				check(result == GameManager.CHOICE_INVALID and actor.basketball_marks == 0
					and not actor.playing_basketball and tim.basketball_marks == 0 and game._tony_skill_pending.is_empty(),
					"I05n-Q7 a stale Breath callback does not grant a Basketball mark or return the fee")
		await dispose_game(game)

func check_mountain_breath_window():
	for move in [false, true]:
		var game: GameManager = tim_fixture(self)
		var jim: Player = game.players[0]
		var tim: Player = game.players[1]
		jim.general_name = "吉姆·芒顿"
		game._mountain_rules_enabled = true
		var mountain = game._spawn_mountain_at(jim, 1, 2)
		game._spawn_mountain_at(jim, 3, 4)
		mountain.hp = 3
		var prior_space = game.mountain_space.markers()
		var fee = CardBase.create(CardData.CardSubType.PEACH)
		jim.determined_cards.append(fee)
		game._jim_mountain_target_override = func(_owner, candidates, _valid):
			return candidates.find(mountain)
		game._jim_mountain_destination_override = func(_owner, _mountain, gaps, _valid):
			return gaps.find([0, 1])
		var skill = "移山" if move else "护山"
		var phase_key = "yishan" if move else "hushan"
		var asked: Array = []
		game._tim_breath_ask_override = func(_tim, actor, skill_id, _valid):
			if actor == jim and skill_id == skill:
				asked.append([game.deck._discard.count(fee), mountain.hp,
					game.mountain_space.markers() == prior_space, game._mountain_effect_reaches(jim, tim),
					game.turn_manager.phase_skill_used(phase_key, jim.seat_index)])
			return false
		var result = await game._activate_yishan(jim) if move else await game._activate_hushan(jim)
		check(asked == [[1, 3, true, true, true]],
			"I05n-Q7 %s spends the card and quota, while Breath uses the original mountain state" % skill)
		if move:
			check(result == 1 and game.mountain_space.markers() != prior_space and not game._mountain_effect_reaches(jim, tim),
				"I05n-Q1/Q7 moving the mountain closes Tim's region only after the window has settled")
		else:
			check(result == 1 and mountain.hp == mountain.max_hp and game.mountain_space.markers() == prior_space,
				"I05n-Q7 healing the mountain occurs after Breath")
		await dispose_game(game)

func check_woman_borrowed_sword_order():
	var game: GameManager = tim_fixture(self)
	game.lan_enabled = false
	var tim: Player = game.players[1]
	var sally: Player = game.players[2]
	var target: Player = game.players[3]
	sally.general_name = "萨利·赛克斯"
	sally.sally_woman_enabled = true
	sally.gender = "female"
	sally.hand.assign([null, null])
	sally.equip_card_to_slot("weapon", CardBase.create(CardData.CardSubType.CHIXIONG_SHUANGGU))
	tim.hand.append(null)
	game.turn_manager.current_player_idx = sally.seat_index
	game.turn_manager.play_actor_idx = sally.seat_index
	game._tim_breath_ask_override = func(_tim, _actor, skill, _valid): return skill == "女人"
	game._rps_override = func(p): return GameManager.RPS_ROCK if p == tim else GameManager.RPS_SCISSORS
	game._tim_breath_win_override = func(_tim, _actor, _options, _valid):
		return {"mode": "card", "sub": CardData.CardSubType.BORROWED_SWORD}
	game._borrowed_second_target_override = func(options): return options.find(target)
	game._borrowed_strike_override = func(_actor, _target, _options): return CardData.CardSubType.STRIKE
	var result = await game._perform_sally_woman(sally, target)
	check(result == 1 and target.gender == "female" and target.hp == 4 and tim.hand_size() == 0,
		"I05n-Q7 Tim's actual Borrowed Sword resolves its Strike before Woman finishes")
	check(sally.hand_size() == 1 and sally.effective_weapon() == CardData.CardSubType.CHIXIONG_SHUANGGU,
		"I05n-Q7 the hostile gender persists during the nested Strike and the actual sword draws one")
	await dispose_game(game)

func check_breath_scope_and_ei_order():
	# 1) Same-region vs Cross-mountain, self exclusion, static passives exclusion, locked/awakening/limited skills
	var game = tim_fixture(self, 5)
	var tim: Player = game.players[1]
	var same_actor: Player = game.players[2]
	var cross_actor: Player = game.players[4]
	var wall_owner: Player = game.players[0]
	wall_owner.general_name = "吉姆·芒顿"
	game._spawn_mountain_at(wall_owner, 0, 1)
	game._spawn_mountain_at(wall_owner, 3, 4)

	var asked: Array = []
	game._tim_breath_ask_override = func(t_p, actor, skill_id, _valid):
		asked.append([t_p, actor, skill_id])
		return false

	# Static passives never ask Tim
	same_actor.general_name = "凯文·罗本"
	var _dist = same_actor.attack_distance_to(tim)
	var _rb = game._rage_bonus(same_actor)
	check(asked.is_empty(), "I05n-Q1A static passives never trigger Breath")

	# Same-region Bill locked Yingzi DRAW triggers Breath
	same_actor.general_name = "比尔·盖伊"
	await game._draw_phase_cards(same_actor, false)
	check(asked.size() == 1 and asked[0] == [tim, same_actor, "英姿"],
		"I05n-Q1A same-region locked skill 英姿 triggers Breath")

	# Cross-mountain Bill DRAW never triggers Breath
	asked.clear()
	cross_actor.general_name = "比尔·盖伊"
	await game._draw_phase_cards(cross_actor, false)
	check(asked.is_empty(), "I05n-Q1A cross-mountain skill never triggers Breath")

	# Same-region Awakening (Stephen) and Limited (Philipp Nine Gates) trigger Breath
	asked.clear()
	same_actor.general_name = "史蒂芬·彼特先斯"
	same_actor.hand.clear()
	same_actor.determined_cards.clear()
	game._awaken_pick_override = func(): return 1
	await game._await_hand_awakening(same_actor)
	game._awaken_pick_override = Callable()
	check(asked.size() == 1 and asked[0][2] == "觉醒",
		"I05n-Q1A same-region awakening skill 觉醒 triggers Breath")

	asked.clear()
	same_actor.general_name = "菲利普·霓虹"
	same_actor.awoken = false
	same_actor.max_hp = 10; same_actor.hp = 10
	same_actor.philipp_han_enabled = true
	same_actor.philipp_han_marks = 9
	same_actor.philipp_lantern_enabled = true
	game.turn_manager.current_player_idx = same_actor.seat_index
	game.turn_manager.play_actor_idx = same_actor.seat_index
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
	var bridge = LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	game._perform_philipp_lantern(same_actor)
	await process_frame
	var target_p: Player = game.players[3]
	var tok = controls.token(bridge, same_actor.seat_index, target_p.player_name)
	if not tok.is_empty():
		bridge.submit(same_actor.seat_index, tok)
	await process_frame
	bridge.game = null
	bridge.queue_free()
	check(asked.any(func(item): return item[1] == same_actor and item[2] == "九莲宝灯"),
		"I05n-Q1A same-region limited skill 九莲宝灯 triggers Breath")

	# Tim's own skills never trigger his own Breath
	asked.clear()
	game.turn_manager.current_player_idx = tim.seat_index
	game.turn_manager.play_actor_idx = tim.seat_index
	game._rps_override = func(p): return GameManager.RPS_ROCK if p == tim else GameManager.RPS_PAPER
	await game._perform_tim_penalty(tim, [game.players[3]])
	check(not asked.any(func(item): return item[1] == tim),
		"I05n-Q1A Tim's own skills never trigger Tim's own Breath")
	await dispose_game(game)

	# 2) Christine 【èi】 vs 【呼吸】 exact ordering
	var g2 = tim_fixture(self, 5)
	var christine: Player = g2.players[0]
	var tim2: Player = g2.players[1]
	var tony: Player = g2.players[2]
	christine.general_name = "克莉丝汀·艾"
	christine.max_hp = 3; christine.hp = 3
	christine.christine_ei_enabled = true
	christine.christine_yourong_enabled = true
	tony.general_name = "托尼·巴斯基得博"
	tony.tony_basketball_enabled = true
	tony.hand.assign([CardBase.create(CardData.CardSubType.STRIKE)])
	g2.turn_manager.current_player_idx = tony.seat_index
	g2.turn_manager.play_actor_idx = tony.seat_index

	var timeline: Array = []
	g2._rps_override = func(p): return GameManager.RPS_ROCK if p == tim2 else GameManager.RPS_SCISSORS
	g2._christine_ei_override = func(_c, _target, skill_id, _valid):
		timeline.append("ei_ask:" + skill_id)
		return "hp"
	g2._tim_breath_ask_override = func(_t, _actor, skill_id, _valid):
		timeline.append("breath_ask:" + skill_id)
		return false
	await g2._activate_tony_gain_basketball(tony)
	check(timeline == ["ei_ask:篮球", "breath_ask:èi"] and tony.hand_size() == 1 and tony.basketball_marks == 0,
		"I05n-Q1B èi cancels Tony skill before cost payment and never offers Breath on 篮球")

	# Advance turn cleanly without firing AI turn loop, so Christine resets èi quota and can èi Tim's Breath!
	g2.turn_manager.turn_id += 1
	g2._reset_turn_flags()
	g2.turn_manager.current_player_idx = tony.seat_index
	g2.turn_manager.play_actor_idx = tony.seat_index
	g2.turn_manager.current_phase = TurnManager.Phase.PLAY
	timeline.clear()
	g2._christine_ei_override = func(_c, _target, skill_id, _valid):
		timeline.append("ei_ask:" + skill_id)
		return "hp" if skill_id == "呼吸" else "decline"
	g2._tim_breath_ask_override = func(_t, _actor, skill_id, _valid):
		timeline.append("breath_ask:" + skill_id)
		return true
	await g2._activate_tony_gain_basketball(tony)
	check(timeline == ["ei_ask:篮球", "breath_ask:篮球", "ei_ask:呼吸"]
		and tony.hand_size() == 0 and tony.basketball_marks == 1
		and tim2.is_skill_disabled_by_ei("呼吸", g2.turn_manager.turn_id),
		"I05n-Q1B declining èi lets actor pay cost, asks Breath, and lets Christine èi Breath itself")
	await dispose_game(g2)

func check_breath_win_cards():
	var game = tim_fixture(self, 5)
	var tim: Player = game.players[1]
	var actor: Player = game.players[3]
	var bystander: Player = game.players[2]
	actor.general_name = "史蒂芬·彼特先斯"
	game._rps_override = func(p): return GameManager.RPS_ROCK if p == tim else GameManager.RPS_SCISSORS
	game._tim_breath_ask_override = func(_t, _a, _s, _v): return true

	# A1: explicit damage mode
	game._tim_breath_win_override = func(_t, _a, _opts, _v): return {"mode": "damage"}
	var hp_before = actor.hp
	await game._check_tim_breath(actor, "觉醒")
	check(actor.hp == hp_before - 1, "I05n-Q2A win damage mode deals 1 physical damage")

	# A2: empty hand falls back to 1 physical damage
	tim.hand.clear(); tim.determined_cards.clear()
	hp_before = actor.hp
	await game._check_tim_breath(actor, "觉醒")
	check(actor.hp == hp_before - 1, "I05n-Q2A win with no cards defaults to 1 damage")

	# A3: cancel / timeout reply falls back to 1 physical damage
	tim.determined_cards.assign([CardBase.create(CardData.CardSubType.STRIKE)])
	game._tim_breath_win_override = func(_t, _a, _opts, _v): return -1
	hp_before = actor.hp
	await game._check_tim_breath(actor, "觉醒")
	check(actor.hp == hp_before - 1 and tim.hand_size() == 1,
		"I05n-Q2A cancel/timeout defaults to 1 damage without consuming hand card")

	# B1: forbidden card types excluded from options; exhausted quotas do not block Strike/Duel
	actor.hp = 5
	tim.determined_cards.assign([
		CardBase.create(CardData.CardSubType.DODGE),
		CardBase.create(CardData.CardSubType.NULLIFICATION),
		CardBase.create(CardData.CardSubType.SACRIFICE),
		CardBase.create(CardData.CardSubType.HIDDEN_EQUIPMENT),
		CardBase.create(CardData.CardSubType.FIRE_STRIKE),
	])
	var seen_subs: Array = []
	game.turn_manager._set_turn_count("strike", 5, tim.seat_index)
	game.turn_manager._set_turn_count("duel", 5, tim.seat_index)
	game.turn_manager._set_turn_count("steal", 5, tim.seat_index)
	actor.equip_card_to_slot("armor", CardBase.create(CardData.CardSubType.TENGJIA))
	actor.equip_card_to_slot("mount_1", CardBase.create(CardData.CardSubType.MOUNT_PLUS))
	actor.equip_card_to_slot("mount_2", CardBase.create(CardData.CardSubType.MOUNT_PLUS))
	game._tim_breath_win_override = func(_t, _a, opts, _v):
		seen_subs.assign(opts.map(func(o): return int(o.sub)))
		return {"mode": "card", "sub": CardData.CardSubType.FIRE_STRIKE}
	await game._check_tim_breath(actor, "觉醒")
	check(seen_subs.has(CardData.CardSubType.FIRE_STRIKE)
		and not seen_subs.has(CardData.CardSubType.DODGE)
		and not seen_subs.has(CardData.CardSubType.NULLIFICATION)
		and not seen_subs.has(CardData.CardSubType.SACRIFICE)
		and not seen_subs.has(CardData.CardSubType.HIDDEN_EQUIPMENT)
		and actor.hp == 4 and game.turn_manager._get_turn_count("strike", tim.seat_index) == 5,
		"I05n-Q2B excludes Dodge/Nullification/Sacrifice/Hidden and bypasses distance, Tengjia, and quota")

	# B2: Strike at moment of Bruce kneeling hits BEFORE kneeling activates
	var bruce: Player = game.players[4]
	bruce.general_name = "布鲁斯·萨维奇"
	bruce.max_hp = 4; bruce.hp = 3; bruce.hand.clear(); bruce.determined_cards.clear()
	tim.determined_cards.assign([CardBase.create(CardData.CardSubType.STRIKE)])
	game._kneel_override = func(): return true
	game._tim_breath_win_override = func(_t, _a, _opts, _v): return {"mode": "card", "sub": CardData.CardSubType.STRIKE}
	game._kneel_execution_generation += 1
	var ko: int = game._kneel_execution_generation
	game._kneel_execution_owner = ko
	await game._execute_kneel_pending(bruce, ko)
	if game._kneel_execution_owner == ko:
		game._kneel_execution_owner = -1
	check(bruce.hp == 2 and bruce.kneeling, "I05n-Q2B Strike on Bruce kneeling moment hits before kneeling state")

	# B3: Duel bypassing Zhanqi & Awakening option 2; Peach/Wine valid & empty-cast
	actor.remove_equipment("armor", false)
	actor.equip_card_to_slot("armor", CardBase.create(CardData.CardSubType.ZHANQI))
	actor.awoken = true
	actor.awake_choice = 2
	actor.hp = 4
	tim.determined_cards.assign([
		CardBase.create(CardData.CardSubType.DUEL),
		CardBase.create(CardData.CardSubType.PEACH),
		CardBase.create(CardData.CardSubType.WINE),
	])
	game._duel_respond_override = func(): return false
	game._tim_breath_win_override = func(_t, _a, _opts, _v): return {"mode": "card", "sub": CardData.CardSubType.DUEL}
	await game._check_tim_breath(actor, "觉醒")
	check(actor.hp == 3 and game.turn_manager._get_turn_count("duel", tim.seat_index) == 5,
		"I05n-Q2B Duel bypasses Zhanqi, awakening opt 2, and ordinary Duel quota")

	game._tim_breath_win_override = func(_t, _a, _opts, _v): return {"mode": "card", "sub": CardData.CardSubType.PEACH}
	await game._check_tim_breath(actor, "觉醒")
	check(actor.hp == 4, "I05n-Q2B Peach heals wounded actor")
	var full_hp_peach = CardBase.create(CardData.CardSubType.PEACH)
	tim.determined_cards.append(full_hp_peach)
	actor.hp = actor.max_hp
	var completed_full_hp_peach: Array[CardActionEvent] = []
	game.card_action_completed.connect(func(event: CardActionEvent):
		if event.card == full_hp_peach: completed_full_hp_peach.append(event))
	await game._check_tim_breath(actor, "觉醒")
	check(actor.hp == actor.max_hp and not tim.determined_cards.has(full_hp_peach)
		and game.deck._discard.back() == full_hp_peach and game.deck._discard.count(full_hp_peach) == 1,
		"I05n-Q2B Peach on a full-health actor becomes the exact top discard without healing")
	check(completed_full_hp_peach.size() == 1 and completed_full_hp_peach[0].actor_body == tim
		and completed_full_hp_peach[0].kind == CardActionEvent.Kind.USE,
		"I05n-Q2B the full-health Peach still completes a single use by Tim")

	game._tim_breath_win_override = func(_t, _a, _opts, _v): return {"mode": "card", "sub": CardData.CardSubType.WINE}
	await game._check_tim_breath(actor, "觉醒")
	check(actor.wine_attack_bonus() > 0, "I05n-Q2B Wine applies attack bonus to actor")

	# B4: Snatch/Dismantle & Borrowed Sword empty-cast vs normal; Delayed Trick placement & duplicate empty-cast
	actor.hand.clear(); actor.determined_cards.clear()
	for s in actor.get_equip_slots(): actor.remove_equipment(s, false)
	actor.judgment_cards.clear()
	tim.determined_cards.assign([
		CardBase.create(CardData.CardSubType.SNATCH),
		CardBase.create(CardData.CardSubType.BORROWED_SWORD),
		CardBase.create(CardData.CardSubType.INDULGENCE),
		CardBase.create(CardData.CardSubType.INDULGENCE),
	])
	game._tim_breath_win_override = func(_t, _a, _opts, _v): return {"mode": "card", "sub": CardData.CardSubType.SNATCH}
	await game._check_tim_breath(actor, "觉醒")
	check(actor.hand_size() == 0 and tim.hand_size() == 3, "I05n-Q2B Snatch on cardless actor empty-casts cleanly")

	game._tim_breath_win_override = func(_t, _a, _opts, _v): return {"mode": "card", "sub": CardData.CardSubType.BORROWED_SWORD}
	await game._check_tim_breath(actor, "觉醒")
	check(tim.hand_size() == 2, "I05n-Q2B Borrowed Sword without weapon empty-casts cleanly")

	game._tim_breath_win_override = func(_t, _a, _opts, _v): return {"mode": "card", "sub": CardData.CardSubType.INDULGENCE}
	await game._check_tim_breath(actor, "觉醒")
	check(actor.judgment_cards.size() == 1 and actor.judgment_cards[0].sub_type == CardData.CardSubType.INDULGENCE,
		"I05n-Q2B Delayed Trick places directly into actor judgment zone")
	var discard_before = game.deck._discard.size()
	await game._check_tim_breath(actor, "觉醒")
	check(actor.judgment_cards.size() == 1 and game.deck._discard.size() == discard_before + 1,
		"I05n-Q2B Duplicate Delayed Trick empty-casts into discard")

	# Borrowed Sword with weapon + valid second target -> actor refuses -> Tim gets weapon!
	actor.judgment_cards.clear()
	var zhangba = CardBase.create(CardData.CardSubType.ZHANGBA_SPEAR)
	actor.equip_card_to_slot("weapon", zhangba)
	tim.determined_cards.assign([CardBase.create(CardData.CardSubType.BORROWED_SWORD)])
	game._borrowed_second_target_override = func(cands): return cands.find(bystander) if cands.has(bystander) else 0
	game._borrowed_strike_override = func(): return false
	game._tim_breath_win_override = func(_t, _a, _opts, _v): return {"mode": "card", "sub": CardData.CardSubType.BORROWED_SWORD}
	await game._check_tim_breath(actor, "觉醒")
	check(actor.get_weapon() == -1 and tim.determined_cards.has(zhangba),
		"I05n-Q2B Borrowed Sword transfers refused weapon to Tim")
	tim.determined_cards.erase(zhangba)

	# B5: Single-target AOE & Global tricks (Barbarian, Peach Garden, Harvest, Disarm) only affect actor
	bystander.hp = 3
	bystander.equip_card_to_slot("armor", CardBase.create(CardData.CardSubType.BAGUA_ZHEN))
	actor.hp = 4
	actor.equip_card_to_slot("weapon", CardBase.create(CardData.CardSubType.LIANNU))
	tim.determined_cards.assign([
		CardBase.create(CardData.CardSubType.BARBARIAN_INVASION),
		CardBase.create(CardData.CardSubType.PEACH_GARDEN),
		CardBase.create(CardData.CardSubType.DISARM),
	])
	game._tim_breath_win_override = func(_t, _a, _opts, _v): return {"mode": "card", "sub": CardData.CardSubType.BARBARIAN_INVASION}
	await game._check_tim_breath(actor, "觉醒")
	check(actor.hp == 3 and bystander.hp == 3, "I05n-Q2B single-target Barbarian Invasion leaves bystander untouched")

	game._tim_breath_win_override = func(_t, _a, _opts, _v): return {"mode": "card", "sub": CardData.CardSubType.PEACH_GARDEN}
	await game._check_tim_breath(actor, "觉醒")
	check(actor.hp == 4 and bystander.hp == 3, "I05n-Q2B single-target Peach Garden heals only actor")

	var actor_hand_before = actor.hand_size()
	game._tim_breath_win_override = func(_t, _a, _opts, _v): return {"mode": "card", "sub": CardData.CardSubType.DISARM}
	await game._check_tim_breath(actor, "觉醒")
	check(actor.get_weapon() == -1 and actor.hand_size() == actor_hand_before + 1
		and bystander.get_armor() == CardData.CardSubType.BAGUA_ZHEN,
		"I05n-Q2B single-target Disarm discards actor equips & draws equal count without touching bystander")

	# B6: Forced equipment: Silver Lion heals on replace, Hidden weapon forces non-dup declare, 4 full mounts quiet hidden discard
	var lion = CardBase.create(CardData.CardSubType.SILVER_LION)
	actor.hp = 3
	actor.equip_card_to_slot("armor", lion)
	tim.determined_cards.assign([CardBase.create(CardData.CardSubType.RENWANG_DUN)])
	game._tim_breath_win_override = func(_t, _a, _opts, _v): return {"mode": "card", "sub": CardData.CardSubType.RENWANG_DUN}
	await game._check_tim_breath(actor, "觉醒")
	check(actor.hp == 4 and actor.get_armor() == CardData.CardSubType.RENWANG_DUN,
		"I05n-Q2b replacing Silver Lion heals 1 HP")

	var hidden_wp = CardBase.create(CardData.CardSubType.HIDDEN_EQUIPMENT)
	hidden_wp.hidden_category = "weapon"
	actor.equip_hidden_card_to_slot("weapon", hidden_wp)
	var declared_wp = CardData.CardSubType.GUANSHI_AXE
	game._sao_transfer_declare_override = func(): return declared_wp
	tim.determined_cards.assign([CardBase.create(CardData.CardSubType.FANGTIAN_HALBERD)])
	game._tim_breath_win_override = func(_t, _a, _opts, _v): return {"mode": "card", "sub": CardData.CardSubType.FANGTIAN_HALBERD}
	await game._check_tim_breath(actor, "觉醒")
	check(actor.get_weapon() == CardData.CardSubType.FANGTIAN_HALBERD
		and hidden_wp.sub_type == declared_wp and game.equipment_pool.is_claimed(declared_wp),
		"I05n-Q2b replacing hidden 【苕】 weapon declares non-duplicate name and claims it")

	var hidden_mt = CardBase.create(CardData.CardSubType.HIDDEN_EQUIPMENT)
	hidden_mt.hidden_category = "mount"
	actor.equip_hidden_card_to_slot("mount_1", hidden_mt)
	actor.equip_card_to_slot("mount_2", CardBase.create(CardData.CardSubType.MOUNT_PLUS))
	actor.equip_card_to_slot("mount_3", CardBase.create(CardData.CardSubType.MOUNT_MINUS))
	actor.equip_card_to_slot("mount_4", CardBase.create(CardData.CardSubType.MULE_PLUS))
	var decl_calls := [0]
	game._sao_transfer_declare_override = func():
		decl_calls[0] += 1
		return CardData.CardSubType.MULE_MINUS
	tim.determined_cards.assign([CardBase.create(CardData.CardSubType.MOUNT_PLUS)])
	game._tim_breath_win_override = func(_t, _a, _opts, _v):
		return {"mode": "card", "sub": CardData.CardSubType.MOUNT_PLUS, "mount_slot": "mount_1"}
	await game._check_tim_breath(actor, "觉醒")
	check(actor.equipment["mount_1"] == CardData.CardSubType.MOUNT_PLUS and decl_calls[0] == 0
		and hidden_mt.sub_type == CardData.CardSubType.HIDDEN_EQUIPMENT and game.deck._discard.has(hidden_mt),
		"I05n-Q2b replacing hidden 【苕】 mount when 4 slots full discards quietly without declaring")
	await dispose_game(game)

func check_breath_lose_targets():
	# 1) Excluded when Tim already in targets (玩烂梗, 预大习, 篮球比赛, 装傻, 聚山)
	var game = tim_fixture(self, 5)
	var tim: Player = game.players[1]
	var asked: Array = []
	game._tim_breath_ask_override = func(_t, _a, skill_id, _v):
		asked.append(skill_id)
		return true
	game._rps_override = func(p): return GameManager.RPS_PAPER if p == tim else GameManager.RPS_ROCK

	var actor: Player = game.players[0]
	actor.general_name = "海因里希·迷因"
	actor.heinrich_meme_enabled = true
	await game._check_tim_breath(actor, "玩烂梗", [tim, game.players[2]])
	actor.general_name = "里奥·普利威尔"
	await game._check_tim_breath(actor, "预大习", [tim])
	actor.general_name = "安普提·斯丢皮得"
	await game._check_tim_breath(actor, "装傻", [tim])
	actor.general_name = "托尼·巴斯基得博"
	await game._check_tim_breath(actor, "篮球比赛", [tim])
	actor.general_name = "吉姆·芒顿"
	await game._check_tim_breath(actor, "聚山", [tim])
	check(asked.is_empty(), "I05n-Q3B skills where Tim is already a target never trigger Breath")

	# 2) 有容: Tim draws 1 card immediately and loses 1 HP at current turn's END without discard option
	var christine: Player = game.players[0]
	christine.general_name = "克莉丝汀·艾"
	christine.christine_yourong_enabled = true
	christine.christine_ei_enabled = true
	game._christine_yourong_override = func(_p, _g, _v): return true
	game._christine_ei_override = func(_c, _t, _s, _v): return "decline"
	game._tim_breath_ask_override = func(_t, _a, _s, _v): return true
	game._rps_override = func(p): return GameManager.RPS_PAPER if p == tim else GameManager.RPS_SCISSORS
	var tim_hand_before = tim.hand_size()
	var tim_hp_before = tim.hp
	await game._draw_phase_cards(christine, true)
	check(tim.hand_size() == tim_hand_before + 1 and tim.tim_borrowed_yourong_turn == game.turn_manager.turn_id,
		"I05n-Q3b1 losing Breath on Yourong draws 1 card immediately")
	game.turn_manager.current_player_idx = christine.seat_index
	game.turn_manager.current_phase = TurnManager.Phase.END
	await game._do_end(christine.seat_index)
	check(tim.hp == tim_hp_before - 1 and tim.tim_borrowed_yourong_turn == -1,
		"I05n-Q3b1 borrowed Yourong without using ei loses 1 HP at END without discard option")
	await dispose_game(game)

	# 3) 种田: David immediate field gain + upgrade without paying 2 cards + good field Nullification / Peach / DRAW
	var g_david = tim_fixture(self, 5)
	var td: Player = g_david.players[1]
	var david: Player = g_david.players[0]
	david.general_name = "大卫·法米尔"
	g_david._david_rules_enabled = true
	g_david._rps_override = func(p): return GameManager.RPS_PAPER if p == td else GameManager.RPS_SCISSORS
	g_david._tim_breath_ask_override = func(_t, _a, _s, _v): return true
	david.determined_cards.assign([CardBase.create(CardData.CardSubType.WINE), CardBase.create(CardData.CardSubType.DUEL)])
	await g_david.play_card(CardData.CardSubType.WINE)
	await g_david.execute_card_on_target(g_david.players[2], CardData.CardSubType.DUEL)
	await g_david._flush_tim_farming_gains()
	check(td.farm_empty_fields == 1, "I05n-Q3b1 losing Breath on David farming gives Tim 1 borrowed empty field")
	david.hand.assign([CardBase.create(CardData.CardSubType.STRIKE), CardBase.create(CardData.CardSubType.STRIKE)])
	td.hand.assign([CardBase.create(CardData.CardSubType.PEACH)])
	var td_hand_before = td.hand_size()
	var fee_cards = david.hand.duplicate()
	var upgrade_offers: Array = []
	g_david._tim_breath_ask_override = func(_t, _a, skill, _v):
		if skill != "种田": return false
		upgrade_offers.append([david.hand_size(), david.farm_empty_fields, david.farm_good_fields,
			fee_cards.all(func(card): return g_david.deck._discard.count(card) == 1)])
		return true
	var upgrade = await g_david._activate_farming_upgrade(david)
	check(upgrade == 1 and upgrade_offers == [[0, 1, 0, true]]
		and david.farm_empty_fields == 0 and david.farm_good_fields == 1,
		"I05n-Q7 David pays both cards before Breath and converts the field after it")
	check(td.farm_empty_fields == 0 and td.farm_good_fields == 1 and td.hand_size() == td_hand_before,
		"I05n-Q3b1 David upgrade upgrades Tim empty field to good field without discarding 2 cards")
	check(g_david._can_pay_farming_peach(td) and not g_david._farming_nullification_choices(td).is_empty(),
		"I05n-Q3b1 Tim can use borrowed good field as Peach and Nullification")
	td.hp = 3
	await g_david._pay_farming_peach(td, td, func(): return true)
	check(td.hp == 4 and td.farm_empty_fields == 1 and td.farm_good_fields == 0,
		"I05n-Q3b1 using borrowed good field as Peach heals Tim and leaves 1 empty field")
	# Tim DRAW adds +good_fields
	td.farm_good_fields = 1
	td.hand.clear()
	await g_david._draw_phase_cards(td, false)
	check(td.hand_size() == 3, "I05n-Q3b1 borrowed good field adds +1 card in Tim DRAW")
	# Upgrade with 0 empty fields loses 1 HP
	td.farm_empty_fields = 0; td.farm_good_fields = 0
	david.farm_empty_fields = 1
	david.hand.assign([CardBase.create(CardData.CardSubType.STRIKE), CardBase.create(CardData.CardSubType.STRIKE)])
	var td_hp_before = td.hp
	await g_david._activate_farming_upgrade(david)
	check(td.hp == td_hp_before - 1, "I05n-Q3b1 upgrading without empty field loses 1 HP")
	await dispose_game(g_david)

	# 4) 相位俯冲 no-op, 时光交错 & 下跪 invalid lose 1 HP, 杠 >=4 vs <4 prestige, 装逼/校园霸主 extra discard
	var g_misc = tim_fixture(self, 5)
	var tm: Player = g_misc.players[1]
	var a0: Player = g_misc.players[0]
	g_misc._tim_breath_ask_override = func(_t, _a, _s, _v): return true
	g_misc._rps_override = func(p): return GameManager.RPS_ROCK if p == tm else GameManager.RPS_PAPER

	# 相位俯冲 lose -> no-op
	a0.general_name = "桑尼·泰姆"
	a0.sunny_time_phase_dive_enabled = true
	g_misc._sunny_time_phase_dive_override = func(_p, _v): return 1
	var tm_hp = tm.hp
	await g_misc._run_sunny_time_phase_dive(a0, func(): return true)
	check(tm.hp == tm_hp, "I05n-Q3b2 Phase Dive lose is a legal no-op (0 HP loss)")

	# 时光交错 lose -> 1 HP loss
	await g_misc._check_tim_breath(a0, "时光交错")
	check(tm.hp == tm_hp - 1, "I05n-Q3b2 Timeweave invalid target loses 1 HP")

	# 杠: <4 prestige loses 1 HP, >=4 pays 4 prestige & draws 1
	tm.hp = 4
	await g_misc._check_tim_breath(a0, "杠", [], func(t_p): return 0 if t_p.jack_prestige < 4 else 1)
	check(tm.hp == 3, "I05n-Q3b3 Gang with <4 prestige loses 1 HP")
	tm.jack_prestige = 4
	var tm_h0 = tm.hand_size()
	await g_misc._draw_for_jack_gang(tm, false)
	check(tm.jack_prestige == 0 and tm.hand_size() == tm_h0 + 1, "I05n-Q3b3 Gang with >=4 prestige pays 4 prestige & draws 1")

	# 没用: 3-way clockwise rotation (a0 -> g2 -> tm -> a0)
	var g2_p: Player = g_misc.players[2]
	var eq_a = CardBase.create(CardData.CardSubType.LIANNU)
	var eq_b = CardBase.create(CardData.CardSubType.QINGGANG_SWORD)
	var eq_t = CardBase.create(CardData.CardSubType.GUANSHI_AXE)
	a0.general_name = "麦克斯·欧尼斯特"
	a0.hand.assign([CardBase.create(CardData.CardSubType.STRIKE)])
	a0.equip_card_to_slot("weapon", eq_a)
	g2_p.equip_card_to_slot("weapon", eq_b)
	tm.equip_card_to_slot("weapon", eq_t)
	g_misc.turn_manager.current_player_idx = a0.seat_index
	g_misc.turn_manager.play_actor_idx = a0.seat_index
	g_misc._set_input_player(a0)
	g_misc._lanzhonghou_used = false
	var lz_step := [0]
	g_misc._lanzhonghou_zone_override = func():
		lz_step[0] += 1
		return "weapon" if lz_step[0] == 1 else "done"
	await g_misc._run_lanzhonghou(a0, g2_p)
	check(a0.equipment_cards.get("weapon") == eq_b
		and tm.equipment_cards.get("weapon") == eq_a
		and g2_p.equipment_cards.get("weapon") == eq_t,
		"I05n-Q3b4 Meiyong losing Breath performs 3-way clockwise equipment rotation")

	# 间谍: 3-way clockwise non-lord identity rotation
	g_misc._spy_rules_enabled = true
	g_misc.game_mode = GameManager.MODE_CLASSIC_IDENTITY
	var sp0: Player = g_misc.players[0]
	g_misc.turn_manager.current_player_idx = sp0.seat_index
	g_misc.turn_manager.play_actor_idx = sp0.seat_index
	sp0.general_name = "桑尼·斯派"
	sp0.spy_used = false
	var t_a: Player = g_misc.players[2]
	var t_b: Player = g_misc.players[3]
	a0.identity = "主公"; t_a.identity = "忠臣"; t_b.identity = "反贼"; tm.identity = "内奸"
	var spy_targets: Array[Player] = [t_a, t_b]
	await g_misc._perform_spy_with_breath(sp0, spy_targets)
	check(tm.identity == "反贼" and t_a.identity == "内奸" and t_b.identity == "忠臣",
		"I05n-Q3b4 Spy losing Breath rotates non-lord identities 3-way clockwise")

	# 校园霸主 (before Sally smoking so Tim HP is unprotected): Tim joins RPS and discards 1 extra card
	var jackie: Player = g_misc.players[0]
	g_misc.turn_manager.current_player_idx = jackie.seat_index
	g_misc.turn_manager.play_actor_idx = jackie.seat_index
	jackie.general_name = "杰基·斯特朗"
	jackie.hand.assign([CardBase.create(CardData.CardSubType.STRIKE)])
	var orig_t: Player = g_misc.players[3]
	orig_t.hand.assign([CardBase.create(CardData.CardSubType.STRIKE)])
	tm.hand.assign([CardBase.create(CardData.CardSubType.STRIKE)])
	tm.hp = 3
	var rps_idx := [0]
	g_misc._rps_override = func(p):
		rps_idx[0] += 1
		if rps_idx[0] <= 2:
			return GameManager.RPS_ROCK if p == tm else GameManager.RPS_PAPER
		return GameManager.RPS_ROCK if p == jackie else GameManager.RPS_SCISSORS
	g_misc._target_confirm_override = Callable()
	await g_misc._execute_campus_dominator(jackie, orig_t)
	check(tm.hand_size() == 0 and tm.hp == 2 and orig_t.hp == 4,
		"I05n-Q3b1 Campus Bully losing Breath discards 1 card and joins RPS combat")

	# 女人 + 抽烟: SallySmokingState establishes borrowed smoke for Tim (use AI seat so prompt resolves directly)
	g_misc._rps_override = func(p): return GameManager.RPS_ROCK if p == tm else GameManager.RPS_PAPER
	var sally: Player = g_misc.players[2]
	sally.general_name = "萨利·赛克斯"
	sally.gender = "female"
	sally.sally_woman_enabled = true
	sally.sally_smoking_enabled = true
	sally.hp = 3
	sally.hand.assign([CardBase.create(CardData.CardSubType.PEACH)])
	tm.gender = "male"; tm.hp = 4
	g_misc.turn_manager.current_player_idx = sally.seat_index
	g_misc.turn_manager.play_actor_idx = sally.seat_index
	g_misc.lan_enabled = false
	await g_misc._perform_sally_woman(sally, g_misc.players[4])
	check(tm.gender == "female", "I05n-Q3b4 losing Breath on Woman converts Tim to female")
	g_misc._dying_peach_override = func(): return false
	await g_misc._perform_sally_smoking(sally, false)
	g_misc.lan_enabled = true
	check(tm.gender == "male" and tm.sally_smoke_active and not SallySmokingState.enabled(tm),
		"I05n-Q3b4 losing Breath on Smoking establishes borrowed smoking state while keeping enabled(Tim) false")
	await dispose_game(g_misc)

func check_steve_overlapping_penalties():
	var game: GameManager = tim_fixture(self)
	var tim: Player = game.players[1]
	var steve: Player = game.players[2]
	var target: Player = game.players[3]
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	var weapon = CardBase.create(CardData.CardSubType.QILING_BOW)
	target.equip_card_to_slot("weapon", weapon)
	game.turn_manager.current_player_idx = tim.seat_index
	game.turn_manager.play_actor_idx = tim.seat_index
	game._rps_override = func(body): return GameManager.RPS_SCISSORS if body == target else GameManager.RPS_ROCK
	game._tim_breath_ask_override = func(_tim, _actor, _skill, _valid): return false
	check(await game._perform_tim_penalty(tim, [target]) == 1 and target.effective_weapon() == -1
		and steve.has_tim_penalty(), "UB-Q40 Tim disables the weapon and Steve learns Penalty Game")
	game.turn_manager.turn_id += 1
	game.turn_manager.current_player_idx = steve.seat_index
	game.turn_manager.play_actor_idx = steve.seat_index
	game._set_input_player(steve)
	var bridge = LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
	var start = controls.token(bridge, steve.seat_index, "惩罚游戏")
	check(not start.is_empty() and not bridge.submit(tim.seat_index, start)
		and bridge.submit(steve.seat_index, start), "UB-Q40 the borrowed Penalty Game uses an actor-owned command")
	check(bridge.submit(steve.seat_index, controls.token(bridge, steve.seat_index, target.player_name))
		and bridge.submit(steve.seat_index, controls.token(bridge, steve.seat_index, "确认（已选1名）"))
		and game._tim_penalties.get(target, {}).size() == 2 and target.effective_weapon() == -1,
		"UB-Q40 the second RPS adds a separate penalty for Steve")
	bridge.game = null
	bridge.queue_free()
	game.lan_enabled = false
	steve.hp = 1
	target.determined_cards.append(CardBase.create(CardData.CardSubType.STRIKE))
	game._ai_response_override = func(_view, _kind, options): return options[0]
	game._rescue_choice_override = func(_rescuer, _dying, _options): return -1
	await game._play_duel(steve, target)
	check(steve.is_dead(), "UB-Q40 Steve dies in a real Duel during his turn")
	game.turn_manager.turn_id += 1
	game._expire_tim_penalties(target)
	check(target.effective_weapon() == -1 and game._tim_penalties.get(target, {}).keys() == [tim],
		"UB-Q40 Steve's next living successor removes only Steve's penalty")
	game.turn_manager.turn_id += 1
	game._expire_tim_penalties(tim)
	check(target.get_equipment_card("weapon") == weapon and target.effective_weapon() == weapon.sub_type
		and not game._tim_penalties.has(target), "UB-Q40 Tim's next START restores the same weapon after the final expiry")
	await dispose_game(game)

func check_steve_penalty_replaced_by_breath():
	var game: GameManager = tim_fixture(self)
	var tim: Player = game.players[1]
	var steve: Player = game.players[2]
	var target: Player = game.players[3]
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	steve.steve_learned_skill = "惩罚游戏"
	steve.hp = steve.max_hp - 1
	var peach = CardBase.create(CardData.CardSubType.PEACH)
	tim.determined_cards.append(peach)
	game.turn_manager.current_player_idx = steve.seat_index
	game.turn_manager.play_actor_idx = steve.seat_index
	game._set_input_player(steve)
	game._tim_breath_ask_override = func(owner, actor, skill, _valid):
		return owner == tim and actor == steve and skill == "惩罚游戏" \
			and game.turn_manager.phase_skill_used("tim_penalty", steve.seat_index)
	var rps_players: Array[Player] = []
	game._rps_override = func(body):
		rps_players.append(body)
		return GameManager.RPS_ROCK if body in [tim, target] else GameManager.RPS_SCISSORS
	game._tim_breath_win_override = func(_tim, _actor, _options, _valid):
		return {"mode": "card", "sub": CardData.CardSubType.PEACH}
	check(await game._perform_tim_penalty(steve, [target]) == 1
		and steve.hp == steve.max_hp and game.deck.discard_top() == peach
		and steve.has_steve_borrowed_skill("呼吸"),
		"UB-Q41 Breath finishes and replaces the borrowed Penalty Game")
	check(rps_players.has(tim) and rps_players.has(steve) and rps_players.has(target)
		and game._tim_penalties.has(steve) and steve.tim_equip_nullified and not target.tim_equip_nullified,
		"Penalty Game completes its original contest and equipment penalty before Study changes")
	await game._learn_steve_skill(tim, "惩罚游戏")
	check(game.turn_manager.phase_skill_used("tim_penalty", steve.seat_index)
		and not game._can_use_tim_penalty(steve) and game._tim_penalty_pending.is_empty()
		and game._input_seat == steve.seat_index,
		"UB-Q41 the used allowance survives relearning and the original input owner is restored")
	await dispose_game(game)

func check_penalty_game_and_expiry():
	var game = tim_fixture(self, 5)
	var tim: Player = game.players[1]
	var d_owner: Player = game.players[2]
	var sealed_p: Player = game.players[3]
	var cross_p: Player = game.players[4]
	var jim: Player = game.players[0]

	# Mountains, cross-mountain, kneeling/sealed exclusion vs visible Fire Dragon inclusion
	jim.general_name = "吉姆·芒顿"
	var m_body = game._spawn_mountain_at(jim, 0, 1)
	game._spawn_mountain_at(jim, 3, 4)
	sealed_p.philipp_sealed = true

	d_owner.general_name = "克里斯·西弗"
	d_owner.fire_dragon_eggs = 1
	d_owner.hand.assign([
		CardBase.create(CardData.CardSubType.STRIKE),
		CardBase.create(CardData.CardSubType.STRIKE),
		CardBase.create(CardData.CardSubType.STRIKE),
	])
	game.turn_manager.current_player_idx = d_owner.seat_index
	game.turn_manager.play_actor_idx = d_owner.seat_index
	game._tim_breath_ask_override = func(_t, _a, _s, _v): return false
	await game._perform_summon_dragon(d_owner)
	var dragon: Player = game.unit_registry.turn_units()[0]
	var d_id = game.unit_registry.id_for(dragon)

	# Stealth dragon is excluded; once revealed (record_use), visible dragon IS included!
	var cands_stealth = game._tim_penalty_candidates(tim)
	check(not cands_stealth.has(m_body) and not cands_stealth.has(sealed_p)
		and not cands_stealth.has(cross_p) and not cands_stealth.has(dragon) and cands_stealth.has(d_owner),
		"I05n-Q4A excludes mountains, sealed, cross-mountain, and stealth Fire Dragon")

	var rev_to: Array[Player] = [tim]
	game.fire_dragon_state.record_use(d_id, game.turn_manager.turn_id, rev_to)
	var cands_visible = game._tim_penalty_candidates(tim)
	check(cands_visible.has(dragon), "I05n-Q4A includes revealed same-region Fire Dragon")
	await dispose_game(game)

	# Fresh open-region fixture for multi-round RPS-03 + physical card preservation + expiry checks
	var gp = tim_fixture(self, 5)
	var tp: Player = gp.players[1]
	var loser: Player = gp.players[2]
	var winner_a: Player = gp.players[0]
	var winner_b: Player = gp.players[4]
	var steve: Player = gp.players[3]
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	steve.steve_learned_skill = "信徒"
	loser.hp = 3; loser.max_hp = 4
	var wp = CardBase.create(CardData.CardSubType.QILING_BOW)
	var ar = CardBase.create(CardData.CardSubType.SILVER_LION)
	var mt = CardBase.create(CardData.CardSubType.MOUNT_MINUS)
	loser.equip_card_to_slot("weapon", wp)
	loser.equip_card_to_slot("armor", ar)
	loser.equip_card_to_slot("mount_1", mt)

	# 4-way RPS (seat_index keys):
	# R1: 3 distinct -> tie! R2: all same -> tie! R3: ROCK beats SCISSORS -> winners exit! R4: SCISSORS beats PAPER -> sole loser!
	var round_seq = [
		{tp.seat_index: GameManager.RPS_ROCK, winner_a.seat_index: GameManager.RPS_SCISSORS, loser.seat_index: GameManager.RPS_PAPER, winner_b.seat_index: GameManager.RPS_ROCK},
		{tp.seat_index: GameManager.RPS_ROCK, winner_a.seat_index: GameManager.RPS_ROCK, loser.seat_index: GameManager.RPS_ROCK, winner_b.seat_index: GameManager.RPS_ROCK},
		{tp.seat_index: GameManager.RPS_ROCK, winner_a.seat_index: GameManager.RPS_ROCK, loser.seat_index: GameManager.RPS_SCISSORS, winner_b.seat_index: GameManager.RPS_SCISSORS},
		{loser.seat_index: GameManager.RPS_PAPER, winner_b.seat_index: GameManager.RPS_SCISSORS},
	]
	var r_idx := [0]
	var seen_in_round := [0]
	var first_round_learning: Array[bool] = []
	gp._rps_override = func(p):
		if r_idx[0] == 0 and seen_in_round[0] == 0:
			first_round_learning.append(steve.has_steve_borrowed_skill("惩罚游戏"))
		var cur: Dictionary = round_seq[r_idx[0]]
		var g: int = cur[p.seat_index]
		seen_in_round[0] += 1
		if seen_in_round[0] >= cur.size():
			r_idx[0] += 1
			seen_in_round[0] = 0
		return g

	gp.turn_manager.current_player_idx = tp.seat_index
	gp.turn_manager.play_actor_idx = tp.seat_index
	var dist_before = loser.attack_distance_to(winner_b)
	var res = await gp._perform_tim_penalty(tp, [winner_a, loser, winner_b])
	check(res == 1 and r_idx[0] == 4 and loser.tim_equip_nullified
		and not tp.tim_equip_nullified and not winner_a.tim_equip_nullified and not winner_b.tim_equip_nullified,
		"I05n-Q4A RPS-03 3-distinct tie, all-same tie, winner exit, and sole loser selection work")
	check(first_round_learning == [true], "I05o-2u Steve learns the committed Penalty Game before RPS")
	check(not gp._can_use_tim_penalty(tp), "I05n-Q4A once per PLAY phase enforced")
	check(loser.equipment_cards.get("weapon") == wp and loser.equipment_cards.get("armor") == ar
		and loser.equipment_cards.get("mount_1") == mt and loser.effective_weapon() == -1
		and loser.effective_armor() == -1 and loser.attack_distance_to(winner_b) == dist_before + 1,
		"I05n-Q4B nullified loser keeps physical cards in slots while weapon/armor/mount effects are disabled")

	# Sage restoration preserves external tim_equip_nullified; live Silver Lion loses without healing while nullified
	loser.restore_game_start_state()
	check(loser.tim_equip_nullified, "I05n-Q4B Sage restoration does not prematurely clear Penalty Game")
	loser.hp = 3
	loser.remove_equipment("armor", true)
	check(loser.hp == 3, "I05n-Q4B Silver Lion does not heal while equipment is nullified")

	# Expiry at Tim's next START phase
	gp.turn_manager.turn_id += 1
	gp._expire_tim_penalties(tp)
	check(not loser.tim_equip_nullified, "I05n-Q4B Penalty Game clears at Tim's next START phase")

	# If Tim dies, expiry precedes the next living spatial successor's START effects.
	loser.tim_equip_nullified = true
	gp._tim_penalties[loser] = {tp: gp.turn_manager.turn_id}
	gp.turn_manager.turn_id += 1
	tp.hp = 0
	tp.mark_dead()
	gp._expire_tim_penalties(winner_a) # seat 0 (upstream, NOT Tim's successor seat 2!)
	check(loser.tim_equip_nullified, "I05n-Q4B dead Tim penalty does NOT clear on wrong player START")
	gp._expire_tim_penalties(loser) # seat 2 IS Tim's next alive spatial successor!
	check(not loser.tim_equip_nullified, "I05n-Q4B dead Tim penalty clears before the next living spatial successor's START effects")
	await dispose_game(gp)
