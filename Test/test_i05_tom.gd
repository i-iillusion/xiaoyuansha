extends SceneTree

var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: " + message)

func control(bridge: LanGameBridge, seat: int, text: String) -> Dictionary:
	for button in bridge.snapshot(seat).controls:
		if button.text == text:
			return button
	return {}

func click(bridge: LanGameBridge, seat: int, text: String) -> bool:
	var button := control(bridge, seat, text)
	return not button.is_empty() and bridge.submit(seat, button.id)

func run() -> void:
	var game = load("res://Test/h02_integration_cases.gd").new().fixture(self, 5, GameModes.FREE_FOR_ALL)
	var tom: Player = game.players[0]
	var attacker: Player = game.players[1]
	var steve: Player = game.players[2]
	tom.general_name = Player.TOM_GENERAL
	tom.capture_game_start_state()
	check(tom.has_tom_fanpeng() and tom.has_tom_dual_citizen() and not tom.has_tom_pengyu(), "Tom starts with front skills")
	game._flip_character(tom)
	check(tom.has_tom_pengyu() and not tom.has_tom_fanpeng()
		and game._benny_supported_skill_losses(tom) == [Player.TOM_PENGYU], "External flip switches face and Slander menu")
	game.turn_manager.current_phase = TurnManager.Phase.START
	await game._do_start(tom.seat_index)
	check(tom.facedown and not game.turn_manager.skip_full_turn
		and game.turn_manager.current_phase == TurnManager.Phase.PLAY, "Tom completes his START normally on the back face")
	tom.restore_game_start_state()
	check(not tom.facedown and tom.has_tom_fanpeng(), "General reset restores the front face")

	game.lan_enabled = true
	var bridge := LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	game._hand_discard_override = func(snapshot, count, _mandatory): return snapshot.defaults(count)
	tom.hand.assign([CardBase.create(CardData.CardSubType.DODGE)])
	attacker.clear_hand_silent()
	var finished: Array[bool] = []
	var resolve_weapon = func():
		finished.append(await game._resolve_chixiong(attacker, tom))
	resolve_weapon.call()
	await process_frame
	var confirm := control(bridge, tom.seat_index, "确认所选项")
	check(not confirm.is_empty() and not bridge.submit(attacker.seat_index, confirm.get("id", "")),
		"Only Tom can submit the multi-choice window")
	check(click(bridge, tom.seat_index, "令 %s 摸一张牌" % attacker.player_name)
		and click(bridge, tom.seat_index, "弃置一张手牌")
		and click(bridge, tom.seat_index, "确认所选项"), "Both items can be selected in either order")
	await process_frame
	check(finished == [true] and tom.hand_size() == 0 and attacker.hand_size() == 1
		and steve.steve_learned_skill == Player.TOM_DUAL_CITIZEN, "Confirmed discard and draw resolve and Steve learns")
	finished.clear()
	resolve_weapon.call()
	await process_frame
	var discard := control(bridge, tom.seat_index, "弃置一张手牌")
	check(discard.get("disabled", false) and click(bridge, tom.seat_index, "确认所选项"),
		"Invalid discard is disabled and zero items can be confirmed")
	await process_frame
	check(finished == [true] and attacker.hand_size() == 1, "Empty-handed Tom can deny the draw")

	attacker.general_name = "本尼·康绸尔"
	attacker.benny_slander_enabled = true
	attacker.note_benny_damage_to(tom)
	attacker.note_benny_damage_to(tom)
	var old_max := tom.max_hp
	var slander: Array[int] = []
	var resolve_slander = func():
		slander.append(await game._settle_benny_slander_target(attacker, tom, func(): return true))
	resolve_slander.call()
	await process_frame
	check(click(bridge, tom.seat_index, "失去1点体力上限")
		and click(bridge, tom.seat_index, "暂失一个技能：我是朱凡芃")
		and click(bridge, tom.seat_index, "确认所选项"), "Both Slander choices can be selected")
	await process_frame
	check(slander == [1] and tom.max_hp == old_max - 1
		and game._benny_has_skill_loss(tom, Player.TOM_FANPENG)
		and attacker.benny_damage_count(tom) == 0, "Both Slander effects settle and consume a single trigger")
	attacker.note_benny_damage_to(tom)
	attacker.note_benny_damage_to(tom)
	slander.clear()
	resolve_slander.call()
	await process_frame
	game._countdown_on_timeout.call()
	await process_frame
	check(slander == [1] and tom.max_hp == old_max - 1 and attacker.benny_damage_count(tom) == 0,
		"Slander timeout selects zero and still consumes the trigger")

	steve.steve_native_nathaniel_form = 1
	steve.max_hp = 3
	steve.hp = 3
	steve.steve_learned_skill = Player.TOM_DUAL_CITIZEN
	var yingzi: Array[int] = []
	var resolve_yingzi = func():
		yingzi.append(await game._resolve_yingzi_start(steve, func(): return true))
	var steve_max := steve.max_hp
	resolve_yingzi.call()
	await process_frame
	check(click(bridge, steve.seat_index, "多摸一张牌")
		and click(bridge, steve.seat_index, "增加一点体力上限")
		and click(bridge, steve.seat_index, "确认所选项"), "Steve can choose both Yingzi rewards")
	await process_frame
	check(yingzi == [0] and steve.nathaniel_extra_draw and steve.max_hp == steve_max + 1,
		"Both Yingzi rewards are retained")
	steve.clear_hand_silent()
	yingzi.clear()
	resolve_yingzi.call()
	await process_frame
	check(click(bridge, steve.seat_index, "多摸一张牌")
		and click(bridge, steve.seat_index, "增加一点体力上限")
		and click(bridge, steve.seat_index, "确认所选项"), "Yingzi can select both at the threshold")
	await process_frame
	check(yingzi == [0] and steve.max_hp == 5 and steve.steve_native_nathaniel_form == 1
		and steve.hand_size() == 0, "Gain Weight waits for the draw")
	check(await game._draw_phase_cards(steve) and steve.hand_size() == 3
		and steve.steve_native_nathaniel_form == 2 and steve.nathaniel_gain_weight_after_draw == -1,
		"Three cards enter Steve's hand before Gain Weight changes the form")

	game._flip_character(tom)
	var hp_before_control := tom.max_hp
	var pengyu := control(bridge, tom.seat_index, Player.TOM_PENGYU)
	check(not pengyu.is_empty() and not bridge.submit(attacker.seat_index, pengyu.get("id", "")),
		"Only the play-phase owner can activate Pengyu")
	check(click(bridge, tom.seat_index, Player.TOM_PENGYU)
		and click(bridge, tom.seat_index, attacker.player_name), "The host exposes Pengyu and its target selection")
	await process_frame
	check(tom.max_hp == hp_before_control - 1 and not tom.facedown and game._tom_pengyu_controls.size() == 1,
		"Pengyu pays the ceiling cost, flips and registers one control")
	if game._tom_pengyu_controls.size() == 1:
		var mark: Dictionary = game._tom_pengyu_controls[0]
		check(mark.targets == [attacker] and mark.anchor == tom and game._tom_pengyu_active(mark),
			"Pengyu remains active after moving to the front face")
		tom.philipp_sealed = true
		check(not game._tom_pengyu_active(mark), "Sealing pauses a committed control")
		tom.philipp_sealed = false
		game._expire_tom_pengyu_at_start(tom)
		check(game._tom_pengyu_controls.size() == 1, "A control does not expire on its creation turn")
		game.turn_manager.turn_id += 1
		game._expire_tom_pengyu_at_start(attacker)
		check(game._tom_pengyu_controls.size() == 1, "Another player's START does not expire Pengyu")
		game._expire_tom_pengyu_at_start(tom)
		check(game._tom_pengyu_controls.is_empty(), "The creator's next START expires Pengyu")

	game._benny_skill_losses.erase(tom)
	steve.steve_learned_skill = Player.TOM_FANPENG
	var rival: Player = game.players[3]
	var original: Array[Player] = [rival]
	var redirected: Array[Dictionary] = []
	var resolve_targets = func():
		redirected.append(await game._resolve_tom_card_targets(attacker, "决斗", original, func(): return true))
	resolve_targets.call()
	await process_frame
	check(control(bridge, tom.seat_index, "发动").is_empty()
		and click(bridge, steve.seat_index, "发动"), "Seat after the card user is asked before native Tom")
	await process_frame
	check(redirected.is_empty() and game._tom_locked_target(attacker) == steve
		and click(bridge, tom.seat_index, "发动"), "The same card continues to the next eligible seat")
	await process_frame
	check(redirected.size() == 1 and redirected.back().targets == [tom]
		and game._tom_locked_target(attacker) == tom, "The last successful interceptor takes this card and later cards")
	steve.steve_learned_skill = Player.TOM_FANPENG
	resolve_targets.call()
	await process_frame
	check(click(bridge, steve.seat_index, "发动"), "An existing lock does not suppress another interceptor")
	await process_frame
	check(redirected.size() == 2 and redirected.back().targets == [steve]
		and game._tom_locked_target(attacker) == steve, "A later card can change the owner again")
	game._flip_character(tom)
	resolve_targets.call()
	await process_frame
	check(click(bridge, steve.seat_index, "放弃"), "Steve can decline after taking over")
	await process_frame
	check(click(bridge, tom.seat_index, "发动"), "The next holder is offered after a decline")
	await process_frame
	check(redirected.size() == 3 and redirected.back().targets == [tom], "The third card returns to Tom")
	steve.steve_learned_skill = Player.TOM_DUAL_CITIZEN
	var later = await game._resolve_tom_card_targets(attacker, "南蛮入侵", [rival, steve], func(): return true)
	check(later.targets == [tom] and later.forced, "Later multi-target cards are reduced to the current owner")
	game.lan_enabled = false
	var before_duel := tom.hp
	var original_hp := rival.hp
	var paid_duel := CardBase.create(CardData.CardSubType.DUEL)
	var paid_actions: Array[CardActionEvent] = [game._record_card_action(attacker, paid_duel)]
	await game._resolve_prep_effect(attacker, original, CardData.CardSubType.DUEL,
		paid_actions, [], func(): return true, game.turn_manager.get_context_revision())
	check(tom.hp == before_duel - 1 and rival.hp == original_hp and paid_actions[0].settlement_completed,
		"The paid Duel damages only its redirected target")
	game.lan_enabled = true
	game.turn_manager.turn_id += 1
	check(game._tom_locked_target(attacker) == null, "Locks expire when the turn changes")
	game._register_tom_pengyu(tom, original, tom, game.turn_manager.turn_id, false, false)
	resolve_targets.call()
	await process_frame
	check(click(bridge, tom.seat_index, "令 %s 不成为目标" % rival.player_name),
		"Pengyu can remove the only target with a private response")
	await process_frame
	check(redirected.size() == 4 and redirected.back().targets.is_empty(), "Removing the only target pays the card for no effect")

	await test_borrowed_sword()
	await test_pair_skills()
	await test_contest_skills()
	await test_equipment()
	await test_delayed_special_channels()
	await test_single_skills()
	await test_woman_and_lantern()
	await test_reflected_double_control()
	await test_benny_orders()
	await test_granted_draw()
	await test_redirected_medicine()
	await test_simba_dying_source()
	await test_other_skill_targets()
	await test_reclaim_uses_redirected_marks()
	await test_consecutive_reclaim()
	await test_redirected_slander()
	await test_empty_match_and_gay()
	await test_basketball_gift()
	await test_second_share_connection()
	await test_homophobia_and_gang()
	await test_rescue_rewrite()
	await test_breath_reward_rewrite()
	await test_breath_borrow_without_original_weapon()
	await load("res://Test/i05_tom_public_opening_cases.gd").new().run(self)

	bridge.game = null
	bridge.queue_free()
	game.queue_free()
	await process_frame
	print("RESULT: %d asserts, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func test_borrowed_sword() -> void:
	for mode in ["no_weapon", "refuse", "self_strike", "erase_second"]:
		var game = load("res://Test/h02_integration_cases.gd").new().fixture(self, 5, GameModes.FREE_FOR_ALL)
		var user: Player = game.players[0]
		var original_first: Player = game.players[1]
		var original_second: Player = game.players[2]
		var tom: Player = game.players[3]
		tom.general_name = Player.TOM_GENERAL
		if mode == "erase_second":
			tom.facedown = true
			var protected_targets: Array[Player] = [original_second]
			game._register_tom_pengyu(tom, protected_targets, tom, game.turn_manager.turn_id, false, false)
		for p in game.players: p.clear_hand_silent()
		var original_weapon := CardBase.create(CardData.CardSubType.LIANNU)
		original_first.equip_card_to_slot("weapon", original_weapon)
		var tom_weapon := CardBase.create(CardData.CardSubType.QINGGANG_SWORD)
		if mode in ["refuse", "self_strike"]:
			tom.equip_card_to_slot("weapon", tom_weapon)
			tom.hand.append(null)
		game._borrowed_second_target_override = func(candidates): return candidates.find(original_second)
		game._ai_response_override = func(_view, kind, _options):
			if kind == "tom_fanpeng": return 0
			if kind == "tom_pengyu": return 1
			return -1
		var forced_strike: Array[Player] = []
		game._borrowed_strike_override = func(first, second, _options):
			forced_strike.assign([first, second])
			return CardData.CardSubType.STRIKE if mode == "self_strike" else -1
		game._nullify_override = func(): return false
		game._dodge_override = func(): return false
		var tom_hp := tom.hp
		var second_hp := original_second.hp
		var card := CardBase.create(CardData.CardSubType.BORROWED_SWORD)
		var actions: Array[CardActionEvent] = [game._record_card_action(user, card)]
		game.deck.discard(card)
		await game._resolve_paid_borrowed_sword(user, original_first, actions)
		check(actions[0].settlement_completed and game.turn_manager.borrowed_sword_count_this_turn == 1,
			"Redirected Borrow pays once and settles: " + mode)
		check(original_first.get_equipment_card("weapon") == original_weapon and original_second.hp == second_hp,
			"Original Borrow targets keep their weapon and HP: " + mode)
		if mode == "self_strike":
			check(forced_strike == [tom, tom] and tom.hp == tom_hp - 1 and tom.hand_size() == 0
				and tom.get_equipment_card("weapon") == tom_weapon and game.turn_manager.strike_count_this_turn == 0,
				"Tom can use one Strike on himself and keep the real weapon")
		elif mode == "refuse":
			check(forced_strike == [tom, tom] and tom.get_equipment_card("weapon") == null
				and user.determined_cards.has(tom_weapon), "Refusing the redirected Strike transfers the real weapon to the user")
		else:
			check(forced_strike.is_empty() and tom.hp == tom_hp, "No weapon or a removed target leaves Borrow without effect")
		game.queue_free()
		await process_frame

func test_pair_skills() -> void:
	for skill in ["间谍", "没用", "惩罚游戏", "强首裂颅"]:
		var mode = GameModes.CLASSIC if skill == "间谍" else GameModes.FREE_FOR_ALL
		var game = load("res://Test/h02_integration_cases.gd").new().fixture(self, 5, mode)
		var actor: Player = game.players[0]
		var first: Player = game.players[1]
		var second: Player = game.players[2]
		var tom: Player = game.players[3]
		tom.general_name = Player.TOM_GENERAL
		for p in game.players: p.clear_hand_silent()
		first.hand.append(null)
		second.hand.append(null)
		game._ai_response_override = func(_view, kind, _options): return 0 if kind == "tom_fanpeng" else -1
		var pair: Array[Player] = [first, second]
		var unexpected_reactions: Array = []
		game._rps_override = func(body):
			unexpected_reactions.append(body)
			return GameManager.RPS_ROCK
		match skill:
			"间谍":
				actor.general_name = "桑尼·斯派"
				game._spy_rules_enabled = true
				first.identity = "反贼"
				second.identity = "内奸"
				check(await game._perform_spy_with_breath(actor, pair) == 1 and actor.spy_used
					and first.identity == "反贼" and second.identity == "内奸", "Redirecting Spy spends the charge without exchanging identities")
			"没用":
				actor.general_name = "麦克斯·欧尼斯特"
				actor.hand.append(null)
				game._hand_discard_override = func(snapshot, count, _mandatory): return snapshot.defaults(count)
				var bow = CardBase.create(CardData.CardSubType.QILING_BOW)
				var sword = CardBase.create(CardData.CardSubType.QINGGANG_SWORD)
				first.equip_card_to_slot("weapon", bow)
				second.equip_card_to_slot("weapon", sword)
				var swaps = [{"a": first, "b": second, "slot_a": "weapon", "slot_b": "weapon",
					"zone": "weapon", "ok": true, "card_a": bow, "card_b": sword}]
				await game._commit_lanzhonghou_swap(actor, first, second, swaps, func(): return true)
				check(first.get_equipment_card("weapon") == bow and second.get_equipment_card("weapon") == sword
					and actor.hand_size() == 0 and game._lanzhonghou_used, "Redirecting equipment swap leaves both cards in place and spends its fee")
			"惩罚游戏":
				actor.general_name = "蒂姆·斯哈"
				actor.tim_penalty_enabled = true
				check(await game._perform_tim_penalty(actor, pair) == 1
					and game.turn_manager.phase_skill_used("tim_penalty", actor.seat_index)
					and unexpected_reactions.is_empty(), "Redirecting Punishment Game consumes the phase use before any RPS")
			"强首裂颅":
				actor.general_name = "亨利·瑟提"
				actor.henry_skills.assign(["强首裂颅"])
				game._henry_qiangshou_strike_override = func(source, responder, other, current):
					unexpected_reactions.append([source, responder, other, current])
					return -1
				await game._perform_henry_qiangshou(actor, pair)
				check(game.turn_manager.phase_skill_used("henry_qiangshou", actor.seat_index)
					and unexpected_reactions.is_empty(), "Redirecting Qiangshou consumes the phase use before either strike prompt")
		check(tom.facedown and game._tom_locked_target(actor) == tom, "Redirecting a pair skill flips Tom and establishes a lock: " + skill)
		game.queue_free()
		await process_frame

func test_contest_skills() -> void:
	for skill in ["贪污", "装逼", "校园霸主", "科学演讲"]:
		var game = load("res://Test/h02_integration_cases.gd").new().fixture(self, 5, GameModes.FREE_FOR_ALL)
		var actor: Player = game.players[0]
		var target: Player = game.players[2]
		var tom: Player = game.players[3]
		tom.general_name = Player.TOM_GENERAL
		for p in game.players: p.clear_hand_silent()
		game._ai_response_override = func(_view, kind, _options): return 0 if kind == "tom_fanpeng" else -1
		game._hand_discard_override = func(snapshot, count, _mandatory): return snapshot.defaults(count)
		game._rps_override = func(body): return GameManager.RPS_SCISSORS if body == tom else GameManager.RPS_ROCK
		var hp := tom.hp
		var original_hp := target.hp
		match skill:
			"贪污":
				actor.general_name = "桑尼·斯派"
				game._corruption_choice_override = func(_actor, _batch, _stage, _valid): return 0
				var batch = game._draw_blank_cards(target, 2)
				check(await game._run_corruption_batch(actor, batch, func(): return true) == 1
					and target.hand_size() == 2 and actor.hand_size() == 0 and tom.facedown,
					"Redirected Greed goes through RPS without taking the original batch")
			"装逼", "校园霸主":
				actor.general_name = "史蒂芬·彼特先斯" if skill == "装逼" else "杰基·斯特朗"
				actor.hand.assign([null, null])
				target.hand.append(null)
				if skill == "装逼":
					game._zhuangbi_again_override = func(): return false
					var targets: Array[Player] = [target]
					await game._execute_zhuangbi(targets)
				else:
					await game._execute_campus_dominator(actor, target)
				check(tom.hp == hp - 1 and target.hp == original_hp and target.hand_size() == 1
					and actor.hand_size() == 1 and tom.facedown, "The empty-handed redirected target still contests " + skill)
			"科学演讲":
				actor = game.players[1]
				actor.general_name = "本尼·康绸尔"
				actor.benny_follower_enabled = true
				game.turn_manager.current_player_idx = actor.seat_index
				game.turn_manager.play_actor_idx = actor.seat_index
				for follower in [game.players[0], target, game.players[4]]:
					game._apply_benny_follower(actor, follower)
				check(await game._perform_benny_speech(actor, target) == 1 and tom.is_dead()
					and game.benny_follower_owner_seat(target) == actor.seat_index
					and game.turn_manager.phase_skill_used("benny_speech", actor.seat_index),
					"Redirected Speech keeps the original follower and contests with Tom")
		game.queue_free()
		await process_frame

func test_equipment() -> void:
	var game = load("res://Test/h02_integration_cases.gd").new().fixture(self, 5, GameModes.FREE_FOR_ALL)
	var source: Player = game.players[0]
	var tom: Player = game.players[1]
	var steve: Player = game.players[2]
	var first: Player = game.players[3]
	var second: Player = game.players[4]
	tom.general_name = Player.TOM_GENERAL
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	steve.steve_learned_skill = Player.TOM_FANPENG
	source.hand.assign([null, null])
	game.lan_enabled = true
	var bridge := LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	var done: Array = []
	var equip = func():
		done.append(await game._pay_and_place_equipment(source, "weapon", CardData.CardSubType.LIANNU, -1, null))
	equip.call()
	await process_frame
	check(click(bridge, tom.seat_index, "发动"), "Tom first intercepts the paid crossbow")
	await process_frame
	check(done.is_empty() and click(bridge, steve.seat_index, "发动"), "Steve also contests the same physical crossbow")
	await process_frame
	var saved_crossbow := steve.get_equipment_card("weapon")
	check(done.size() == 1 and source.hand_size() == 1
		and saved_crossbow != null and saved_crossbow.sub_type == CardData.CardSubType.LIANNU
		and not tom.equipment.has("weapon") and not source.equipment.has("weapon"),
		"The last interceptor alone takes the crossbow and original payment remains spent")

	game.turn_manager.turn_id += 1
	steve.steve_learned_skill = Player.TOM_PENGYU
	var first_targets: Array[Player] = [first, source]
	var second_targets: Array[Player] = [second]
	game._register_tom_pengyu(tom, first_targets, tom, game.turn_manager.turn_id, false, false)
	game._register_tom_pengyu(steve, second_targets, steve, game.turn_manager.turn_id, true, false)
	done.clear()
	var play_armor = func():
		done.append(await game._pay_and_place_equipment(source, "armor", CardData.CardSubType.SILVER_LION, -1, null))
	play_armor.call()
	await process_frame
	check(click(bridge, tom.seat_index, "令 %s 成为目标" % first.player_name),
		"The earlier control chooses the first new owner")
	await process_frame
	check(done.is_empty() and click(bridge, steve.seat_index, "令 %s 成为目标" % second.player_name),
		"The independent later control may still override the unique card")
	await process_frame
	check(done.size() == 1 and second.has_effective_armor(CardData.CardSubType.SILVER_LION)
		and not first.equipment.has("armor"), "The later established control receives the only armor")

	var hidden := CardBase.create(CardData.CardSubType.HIDDEN_EQUIPMENT)
	hidden.hidden_category = "weapon"
	game._sao_transfer_declare_override = func(): return CardData.CardSubType.QINGGANG_SWORD
	check(await game._place_tom_equipment(source, tom, tom, hidden, "weapon", func(): return true)
		and hidden.sub_type == CardData.CardSubType.QINGGANG_SWORD and tom.get_equipment_card("weapon") == hidden
		and game.equipment_pool.is_claimed_original(CardData.CardSubType.QINGGANG_SWORD, hidden),
		"The original owner declares the hidden resource before Tom equips the same card")
	var mounts = second.available_mount_slots()
	var previous: Array[CardBase] = []
	for slot in mounts:
		var mount := CardBase.create(CardData.CardSubType.MOUNT_PLUS)
		previous.append(mount)
		second.equip_card_to_slot(slot, mount)
	var incoming := CardBase.create(CardData.CardSubType.MOUNT_MINUS)
	var placed: Array[bool] = []
	var replace_mount = func():
		placed.append(await game._place_tom_equipment(source, second, tom, incoming, "mount", func(): return true))
	replace_mount.call()
	await process_frame
	var label := "%s：%s" % [Player.slot_display_name(mounts[1]), CardData.get_type_name(CardData.CardSubType.MOUNT_PLUS)]
	var option := control(bridge, tom.seat_index, label)
	check(not option.is_empty() and not bridge.submit(second.seat_index, option.get("id", "")),
		"Only the controller can submit a full-slot replacement")
	check(click(bridge, tom.seat_index, label), "The controller may replace a non-first slot")
	await process_frame
	check(placed == [true] and second.get_equipment_card(mounts[1]) == incoming
		and second.get_equipment_card(mounts[0]) == previous[0] and game.deck._discard.has(previous[1]),
		"The selected mount alone is replaced")

	incoming = CardBase.create(CardData.CardSubType.MOUNT_MINUS)
	var timeout_card := incoming
	var before_timeout: Array[CardBase] = []
	for slot in mounts: before_timeout.append(second.get_equipment_card(slot))
	placed.clear()
	var run_timeout = func():
		placed.append(await game._place_tom_equipment(source, second, tom, timeout_card, "mount", func(): return true))
	run_timeout.call()
	await process_frame
	var timeout_option := control(bridge, tom.seat_index, "%s：%s" % [
		Player.slot_display_name(mounts[0]), CardData.get_type_name(before_timeout[0].sub_type)])
	check(not timeout_option.is_empty() and game._countdown_active, "A full mount selection uses the basic timer")
	var on_timeout: Callable = game._countdown_on_timeout
	on_timeout.call()
	await process_frame
	var replaced_slots = mounts.filter(func(slot): return second.get_equipment_card(slot) == timeout_card)
	check(placed == [true] and replaced_slots.size() == 1 and game.deck._discard.has(before_timeout[mounts.find(replaced_slots[0])]),
		"Mount timeout chooses and replaces exactly one previously legal slot")
	check(not bridge.submit(tom.seat_index, timeout_option.get("id", "")),
		"The expired selection token cannot pay or replace again")

	first.henry_universal_slots_active = true
	first.henry_equip_slot_count = 0
	var deck_count: int = game.deck._discard.size()
	check(not await game._place_tom_equipment(source, first, tom, incoming, "mount", func(): return true)
		and first.equipment.is_empty() and game.deck._discard.size() == deck_count,
		"A recipient with zero universal slots cannot receive equipment")

	first.henry_equip_slot_count = 2
	var universal_slots := first.available_equip_slots()
	var original_gear: Array[CardBase] = [
		CardBase.create(CardData.CardSubType.MOUNT_MINUS), CardBase.create(CardData.CardSubType.TENGJIA)]
	for idx in universal_slots.size(): first.equip_card_to_slot(universal_slots[idx], original_gear[idx])
	var new_gear := CardBase.create(CardData.CardSubType.MOUNT_PLUS)
	placed.clear()
	var fit_universal = func():
		placed.append(await game._place_tom_equipment(source, first, tom, new_gear, "mount", func(): return true))
	fit_universal.call()
	await process_frame
	check(game._countdown_active, "Full universal slots use the same basic timer")
	game._countdown_on_timeout.call()
	await process_frame
	var final_gear := universal_slots.map(func(slot): return first.get_equipment_card(slot))
	check(placed == [true] and final_gear.count(new_gear) == 1 and first.equipment.size() == 2
		and original_gear.filter(func(card): return game.deck._discard.has(card)).size() == 1,
		"Henry's timeout replaces exactly one legal universal slot")

	bridge.game = null
	bridge.queue_free()
	game.queue_free()
	await process_frame

func test_delayed_special_channels() -> void:
	for route in ["review", "gang", "lightning"]:
		var game = load("res://Test/h02_integration_cases.gd").new().fixture(self, 5, GameModes.FREE_FOR_ALL)
		var source: Player = game.players[0]
		var original: Player = game.players[1]
		var tom: Player = game.players[3]
		tom.general_name = Player.TOM_GENERAL
		game._ai_response_override = func(_view, kind, _options): return 0 if kind == "tom_fanpeng" else -1
		var sub = CardData.CardSubType.LIGHTNING if route == "lightning" else CardData.CardSubType.SUPPLY_SHORTAGE
		var card := CardBase.create(sub)
		if route == "review":
			await game._resolve_steve_review_delayed_trick(source, original, card,
				game.turn_manager.get_context_revision(), game._dying_lifecycle_generation)
		else:
			source.clear_hand_silent()
			source.hand.assign([card])
			await game._pay_jack_gang_delayed_trick(source, source if route == "lightning" else original,
				sub, func(): return true)
		if route == "lightning":
			check(source.judgment_cards.has(card) and not tom.facedown, "Gang Lightning remains exempt from Tom")
		else:
			check(tom.judgment_cards.has(card) and not original.judgment_cards.has(card) and tom.facedown,
				route + " places the same delayed card in the final recipient's judgment area")
		game.queue_free()
		await process_frame

func test_single_skills() -> void:
	var game = load("res://Test/h02_integration_cases.gd").new().fixture(self, 5, GameModes.FREE_FOR_ALL)
	var benny: Player = game.players[1]
	var tom: Player = game.players[3]
	var original: Player = game.players[2]
	benny.general_name = "本尼·康绸尔"
	benny.benny_follower_enabled = true
	benny.clear_hand_silent()
	benny.hand.append(null)
	tom.general_name = Player.TOM_GENERAL
	game.turn_manager.current_player_idx = benny.seat_index
	game.turn_manager.play_actor_idx = benny.seat_index
	game._hand_discard_override = func(snapshot, count, _mandatory): return snapshot.defaults(count)
	game._ai_response_override = func(_view, kind, _options): return 0 if kind == "tom_fanpeng" else -1
	check(await game._perform_benny_follower(benny, original) == 1 and benny.hand_size() == 0
		and game.benny_follower_owner_seat(tom) == benny.seat_index
		and game.benny_follower_owner_seat(original) == -1, "Paid Follower marks Tom and preserves the normal payer")
	game.queue_free()
	await process_frame

	var roar_cases = load("res://Test/i03_roar_cases.gd").new()
	game = await roar_cases.fixture(self)
	var chris: Player = game.players[0]
	tom = game.players[3]
	original = game.players[1]
	tom.general_name = Player.TOM_GENERAL
	tom.max_hp = 8
	tom.hp = 8
	var original_hp := original.hp
	var dragon: Player = game.unit_registry.active_units()[0]
	game._ai_response_override = func(_view, kind, _options): return 0 if kind == "tom_fanpeng" else -1
	game._roar_choice_override = func(_actor, options):
		return options.find_custom(func(option): return option.target == original)
	check(await game._on_roar_clicked(chris) == 1 and tom.hp == 2 and original.hp == original_hp
		and dragon.is_dead() and chris.fire_dragon_eggs == 0, "Paid Roar damages Tom after retiring the dragon and egg")
	await roar_cases.dispose(self, game)

func test_woman_and_lantern() -> void:
	for skill in ["女人", "九莲宝灯"]:
		var game = load("res://Test/h02_integration_cases.gd").new().fixture(self, 5, GameModes.FREE_FOR_ALL)
		var owner: Player = game.players[1]
		var original: Player = game.players[2]
		var tom: Player = game.players[3]
		game.turn_manager.current_player_idx = owner.seat_index
		game.turn_manager.play_actor_idx = owner.seat_index
		tom.general_name = Player.TOM_GENERAL
		tom.gender = "male"
		original.gender = "male"
		game._ai_response_override = func(_view, kind, _options): return 0 if kind == "tom_fanpeng" else -1
		if skill == "女人":
			owner.general_name = "萨利·赛克斯"
			owner.sally_woman_enabled = true
			owner.clear_hand_silent()
			owner.hand.append(null)
			check(await game._perform_sally_woman(owner, original) == 1 and tom.gender == "female"
				and original.gender == "male" and owner.hand_size() == 0, "Woman changes only Tom after paying the original fee")
		else:
			owner.general_name = "菲利普·霓虹"
			owner.philipp_lantern_enabled = true
			owner.max_hp = 10
			owner.hp = 10
			var results: Array[int] = []
			var invoke = func():
				results.append(await game._perform_philipp_lantern(owner))
			var bridge := LanGameBridge.new()
			root.add_child(bridge)
			bridge.game = game
			game.lan_enabled = true
			invoke.call()
			await process_frame
			check(click(bridge, owner.seat_index, original.player_name), "Lantern starts with its normal target window")
			await process_frame
			check(click(bridge, tom.seat_index, "发动"), "Tom can intercept the paid Lantern")
			await process_frame
			check(results == [1] and owner.hp == 1 and tom.philipp_sealed and not original.philipp_sealed,
				"Lantern seals only Tom after paying nine HP")
			bridge.game = null
			bridge.queue_free()
		game.queue_free()
		await process_frame

func test_reflected_double_control() -> void:
	var game = load("res://Test/h02_integration_cases.gd").new().fixture(self, 5, GameModes.FREE_FOR_ALL)
	var tom: Player = game.players[0]
	var terry: Player = game.players[1]
	var tim: Player = game.players[2]
	tom.general_name = Player.TOM_GENERAL
	tom.facedown = true
	terry.general_name = "泰瑞·谢尔"
	tim.general_name = "蒂姆·斯哈"
	tim.tim_breath_enabled = true
	game._tim_breath_ask_override = func(_tim, _actor, skill, _valid): return skill == Player.TOM_PENGYU
	game._rps_override = func(body): return GameManager.RPS_SCISSORS if body == tim else GameManager.RPS_ROCK
	game._terry_reflection_override = func(_actor, _source, _effect, _valid): return 0
	check(await game._perform_tom_pengyu(tom, terry) == 1 and terry.terry_reflection_used
		and game._tom_pengyu_controls.size() == 1, "Reflecting Tom's activation commits exactly one control")
	if game._tom_pengyu_controls.size() == 1:
		var mark: Dictionary = game._tom_pengyu_controls[0]
		check(mark.controller == terry and mark.targets == [tom, tim] and mark.anchor == tom,
			"One reflected control transfers both targets and keeps Tom's expiry anchor")
		game.turn_manager.turn_id += 1
		game._expire_tom_pengyu_at_start(terry)
		check(game._tom_pengyu_controls.size() == 1, "Terry's own START does not expire the reflected control")
		game._expire_tom_pengyu_at_start(tom)
		check(game._tom_pengyu_controls.is_empty(), "Tom's next START expires control of both reflected targets")
	game.queue_free()
	await process_frame

func test_benny_orders() -> void:
	var game = load("res://Test/h02_integration_cases.gd").new().fixture(self, 5, GameModes.FREE_FOR_ALL)
	game.lan_enabled = true
	var benny: Player = game.players[0]
	var tom: Player = game.players[1]
	var attacker: Player = game.players[2]
	var target: Player = game.players[3]
	benny.general_name = "本尼·康绸尔"
	benny.benny_follower_enabled = true
	tom.general_name = Player.TOM_GENERAL
	for body in game.players: body.clear_hand_silent()
	game.turn_manager.current_player_idx = attacker.seat_index
	game.turn_manager.play_actor_idx = attacker.seat_index
	game._apply_benny_follower(benny, tom)
	var bridge := LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	var results: Array[Dictionary] = []
	var open_duel = func():
		results.append(await game._resolve_tom_card_targets(attacker, "决斗", [target], func(): return true))
	open_duel.call()
	await process_frame
	var order: String = bridge.snapshot(benny.seat_index).benny_tom
	check(not order.is_empty() and bridge.snapshot(attacker.seat_index).benny_tom.is_empty()
		and not bridge.submit(attacker.seat_index, order), "Only Benny's seat can order Tom during a third player's Duel")
	check(bridge.submit(benny.seat_index, order), "Benny can command the active response without owning the turn")
	await process_frame
	check(results.size() == 1 and results[0].targets == [tom] and tom.facedown
		and game.benny_follower_owner_seat(tom) == -1 and not bridge.submit(benny.seat_index, order),
		"The order reroutes this Duel, consumes the follower mark and cannot be replayed")

	game.turn_manager.current_player_idx = tom.seat_index
	game.turn_manager.play_actor_idx = tom.seat_index
	game._set_input_player(tom)
	game._apply_benny_follower(benny, tom)
	game._restore_play_skill_buttons()
	game._start_play_countdown(17.0)
	var hp_before := tom.max_hp
	var play_order: String = bridge.snapshot(benny.seat_index).benny_strike
	check(not play_order.is_empty() and bridge.submit(benny.seat_index, play_order), "Benny can command during Tom's own play phase")
	check(click(bridge, benny.seat_index, "令%s发动【我是朱芃宇】" % tom.player_name), "Tom's skill is an actual play command")
	await process_frame
	var target_button := control(bridge, tom.seat_index, target.player_name)
	check(bridge.input_owner() == tom.seat_index and not target_button.is_empty()
		and control(bridge, tom.seat_index, "取消").is_empty()
		and not bridge.submit(benny.seat_index, target_button.id), "The ordered target belongs to Tom, with no cancellation or commander selection")
	game._countdown_on_timeout.call()
	await process_frame
	check(tom.max_hp == hp_before - 1 and not tom.facedown and game.benny_follower_owner_seat(tom) == -1
		and game._tom_pengyu_controls.size() == 1 and game._tom_pengyu_controls[0].targets.size() == 1
		and game._tom_forced_target_allowed(tom, game._tom_pengyu_controls[0].targets[0]),
		"The timeout randomly chooses a legal target and settles the normal payment and flip")
	bridge.game = null
	bridge.queue_free()
	game.queue_free()
	await process_frame

func test_granted_draw() -> void:
	var game = load("res://Test/h02_integration_cases.gd").new().fixture(self, 5, GameModes.FREE_FOR_ALL)
	var max_player: Player = game.players[0]
	var original: Player = game.players[1]
	var tom: Player = game.players[2]
	max_player.general_name = "麦克斯·欧尼斯特"
	tom.general_name = Player.TOM_GENERAL
	for body in game.players: body.clear_hand_silent()
	game.turn_manager.current_phase = TurnManager.Phase.START
	game._meiyong_override = func(): return true
	game._meiyong_option_override = func(): return 1
	game._meiyong_target_override = func(): return original
	game._ai_response_override = func(_view, kind, _options): return 0 if kind == "tom_fanpeng" else -1
	check(await game._maybe_meiyong(max_player) == 1 and tom.facedown and tom.hand_size() == 2
		and max_player.hand_size() == 1 and original.hand_size() == 0
		and game.turn_manager.granted_draw_completed, "Tom receives the granted draw phase after the donor draws his one card")
	game.queue_free()
	await process_frame

func test_redirected_medicine() -> void:
	for hand_size in [3, 1, 0]:
		var game = load("res://Test/h02_integration_cases.gd").new().fixture(self, 5, GameModes.FREE_FOR_ALL)
		var chris: Player = game.players[0]
		var first: Player = game.players[1]
		var second: Player = game.players[2]
		var tom: Player = game.players[3]
		for body in game.players: body.clear_hand_silent()
		chris.general_name = "克里斯·西弗"
		tom.general_name = Player.TOM_GENERAL
		game.turn_manager.current_phase = TurnManager.Phase.DRAW
		first.hand.append(null)
		second.hand.append(null)
		for i in hand_size: tom.hand.append(null)
		game._medicine_choice_override = func(_actor, _choices): return [first, second]
		game._ai_response_override = func(_view, kind, _options): return 0 if kind == "tom_fanpeng" else -1
		var taken = mini(2, hand_size)
		check(await game._maybe_steal_medicine(chris) == 1 and tom.facedown
			and chris.hand_size() == taken and tom.hand_size() == hand_size - taken
			and first.hand_size() == 1 and second.hand_size() == 1,
			"Medicine takes up to two cards from Tom and leaves all original recipients untouched: %d" % hand_size)
		game.queue_free()
		await process_frame

func test_simba_dying_source() -> void:
	for emergency in [false, true]:
		var game = load("res://Test/h02_integration_cases.gd").new().fixture(self, 5, GameModes.FREE_FOR_ALL)
		var simba: Player = game.players[0]
		var original: Player = game.players[1]
		var attacker: Player = game.players[2]
		var tom: Player = game.players[3]
		var helper: Player = game.players[4]
		for body in game.players: body.clear_hand_silent()
		simba.general_name = "辛巴·古德曼"
		simba.simba_good_deeds_enabled = not emergency
		simba.simba_emergency_enabled = emergency
		simba.hp = 1
		tom.general_name = Player.TOM_GENERAL
		tom.hp = 3
		original.hp = 1
		helper.hand.assign([null, null])
		var rescues: Array[Player] = []
		var offered_after_payment: Array[bool] = []
		game._ai_response_override = func(_view, kind, _options):
			if kind != "tom_fanpeng": return -1
			offered_after_payment.append(simba.is_dying() and tom.total_good_deed_marks() == 0 and rescues.is_empty())
			return 0
		game._simba_deed_choice_override = func(_owner, candidates, reclaim, _allowed):
			return -1 if reclaim else candidates.find(original)
		game._simba_emergency_choice_override = func(_owner, _target, _valid): return 0
		game._rescue_choice_override = func(responder, victim, options):
			if responder == helper and options.has(CardData.CardSubType.PEACH):
				rescues.append(victim)
				return CardData.CardSubType.PEACH
			return -1
		game._sacrifice_override = func(): return false
		if emergency:
			await game._deal_damage(attacker, original, 1, EffectChain.DamageType.PHYSICAL)
		else:
			check(await game._perform_good_deed(simba) == 1, "Paid Good Deed completes through Simba's own rescue")
		check(offered_after_payment == [true] and tom.facedown and tom.hp == 4
			and tom.good_deed_marks_from(simba) == 1 and original.total_good_deed_marks() == 0,
			"Tom takes the effect after Simba pays down to zero: emergency=%s" % emergency)
		check(rescues == ([simba, original] if emergency else [simba]) and simba.hp == 1 and original.hp == 1,
			"Ordinary rescue starts after the redirect: emergency=%s" % emergency)
		game.queue_free()
		await process_frame

func test_other_skill_targets() -> void:
	for logic in ["paipian", "kaiwen"]:
		var game = load("res://Test/h02_integration_cases.gd").new().fixture(self, 5, GameModes.FREE_FOR_ALL)
		var owner: Player = game.players[0]
		var first: Player = game.players[1]
		var second: Player = game.players[2]
		var tom: Player = game.players[3]
		tom.general_name = Player.TOM_GENERAL
		for body in game.players:
			body.clear_hand_silent()
			body.hp = 2
		game._ai_response_override = func(_view, kind, _options): return 0 if kind == "tom_fanpeng" else -1
		if logic == "paipian":
			owner.general_name = "桑尼·斯派"
			game._paipian_rules_enabled = true
			owner.hand.append(null)
			game._hand_discard_override = func(snapshot, count, _mandatory): return snapshot.defaults(count)
			var audience: Array[Player] = [first, second]
			check(await game._execute_paipian(owner, audience) == 1 and owner.hand_size() == 0
				and first.hp == 2 and second.hp == 2 and tom.hp == 3 and tom.facedown,
				"Filming pays for one heal to Tom and does not heal its original two targets")
		else:
			owner.general_name = "凯文·罗本"
			game._kaiwen_override = func(): return true
			var orders: Array[Player] = []
			game._rps_override = func(body):
				orders.append(body)
				return GameManager.RPS_SCISSORS if body == tom else GameManager.RPS_ROCK
			await game._try_kaiwen_deal(owner, first, 1)
			check(orders == [owner, tom] and owner.hand_size() == 2 and tom.facedown,
				"Kevin contests Tom exactly once and keeps his regular win reward")
		game.queue_free()
		await process_frame

func test_reclaim_uses_redirected_marks() -> void:
	for count in [0, 1]:
		var game = load("res://Test/h02_integration_cases.gd").new().fixture(self, 5, GameModes.FREE_FOR_ALL)
		var simba: Player = game.players[0]
		var original: Player = game.players[1]
		var tom: Player = game.players[2]
		simba.general_name = "辛巴·古德曼"
		simba.simba_good_deeds_enabled = true
		simba.hp = 0
		original.good_deed_marks = 2
		tom.general_name = Player.TOM_GENERAL
		tom.good_deed_marks = count
		var hp := tom.hp
		var original_hp := original.hp
		var offered: Array[bool] = []
		game._simba_deed_choice_override = func(_owner, candidates, reclaim, _allowed):
			if not reclaim or not offered.is_empty(): return -1
			offered.append(true)
			return candidates.find(original)
		game._ai_response_override = func(_view, kind, _options): return 0 if kind == "tom_fanpeng" else -1
		check(await game._try_reclaim_good_deeds(simba, func(): return true) == 0 and tom.facedown
			and simba.hp == count and tom.hp == hp - count and tom.good_deed_marks == 0
			and original.hp == original_hp and original.good_deed_marks == 2,
			"Reclaim only uses the redirected target's own marks: %d" % count)
		game.queue_free()
		await process_frame

func test_consecutive_reclaim() -> void:
	var game = load("res://Test/h02_integration_cases.gd").new().fixture(self, 5, GameModes.FREE_FOR_ALL)
	var simba: Player = game.players[0]
	var first: Player = game.players[1]
	var second: Player = game.players[2]
	simba.general_name = "辛巴·古德曼"
	simba.simba_good_deeds_enabled = true
	simba.hp = -2
	first.good_deed_marks = 1
	second.good_deed_marks = 2
	var sequence: Array[int] = []
	var first_hp := first.hp
	var second_hp := second.hp
	game._simba_deed_choice_override = func(_owner, candidates, reclaim, _allowed):
		if not reclaim: return -1
		sequence.append(simba.hp)
		return candidates.find(first if sequence.size() == 1 else second)
	check(await game._try_reclaim_good_deeds(simba, func(): return true) == 0
		and sequence == [-2, -1] and simba.hp == 1
		and first.good_deed_marks == 0 and second.good_deed_marks == 0
		and first.hp == first_hp - 1 and second.hp == second_hp - 2,
		"Simba can reclaim from two different targets while the same rescue is pending")
	game.queue_free()
	await process_frame

func test_redirected_slander() -> void:
	var game = load("res://Test/h02_integration_cases.gd").new().fixture(self, 5, GameModes.FREE_FOR_ALL)
	var benny: Player = game.players[0]
	var original: Player = game.players[1]
	var tom: Player = game.players[2]
	benny.general_name = "本尼·康绸尔"
	benny.benny_slander_enabled = true
	original.general_name = "史蒂芬·彼特先斯"
	tom.general_name = Player.TOM_GENERAL
	benny.note_benny_damage_to(tom)
	benny.note_benny_damage_to(original)
	benny.note_benny_damage_to(original)
	var record := DamageRecord.new(benny, original, null, 1)
	record.committed = true
	game.lan_enabled = true
	var bridge := LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	var result: Array[int] = []
	var invoke = func(): result.append(await game._try_benny_slander(record))
	var max_before := tom.max_hp
	invoke.call()
	await process_frame
	check(click(bridge, benny.seat_index, "发动"), "Benny confirms the original character's accrued trigger")
	await process_frame
	check(click(bridge, tom.seat_index, "发动"), "Tom intercepts Slander despite having only one previous hit")
	await process_frame
	check(click(bridge, tom.seat_index, "失去1点体力上限")
		and click(bridge, tom.seat_index, "暂失一个技能：我是朱芃宇")
		and click(bridge, tom.seat_index, "确认所选项"), "The redirected effect uses Tom's Dual Citizen menu")
	await process_frame
	check(result == [1] and tom.max_hp == max_before - 1 and game._benny_has_skill_loss(tom, Player.TOM_PENGYU)
		and benny.benny_damage_count(tom) == 1 and benny.benny_damage_count(original) == 0,
		"Only the original target's trigger is consumed while Tom takes both effects")
	bridge.game = null
	bridge.queue_free()
	game.queue_free()
	await process_frame

func test_empty_match_and_gay() -> void:
	for skill in ["篮球比赛", "Gay"]:
		var game = load("res://Test/h02_integration_cases.gd").new().fixture(self, 5, GameModes.FREE_FOR_ALL)
		var owner: Player = game.players[0]
		var original: Player = game.players[1]
		var tom: Player = game.players[2]
		tom.general_name = Player.TOM_GENERAL
		game._ai_response_override = func(_view, kind, _options): return 0 if kind == "tom_fanpeng" else -1
		if skill == "篮球比赛":
			owner.general_name = "托尼·巴斯基得博"
			owner.tony_match_enabled = true
			for seat in range(1, game.players.size()):
				var body: Player = game.players[seat]
				body.playing_basketball = true
				body.basketball_marks = 0 if body == tom else 1
			var owner_marks := owner.basketball_marks
			check(await game._perform_basketball_match(owner) == 1 and tom.facedown
				and owner.tony_match_round == game.turn_manager.rounds.round_id and owner.basketball_marks == owner_marks
				and original.basketball_marks == 1 and tom.basketball_marks == 0,
				"The committed match ends without moving marks when Tom has none from Tony")
		else:
			owner.general_name = "比尔·盖伊"
			owner.gender = "male"
			original.gender = "male"
			tom.gender = "female"
			owner.hp = 2
			original.hp = 2
			tom.hp = 2
			owner.hand.assign([null])
			game._hand_discard_override = func(snapshot, count, _mandatory): return snapshot.defaults(count)
			await game._resolve_gay_payment(owner, original, 1, func(_unused := true): return true)
			check(tom.facedown and game._gay_used and owner.hand_size() == 0
				and owner.hp == 2 and original.hp == 2 and tom.hp == 2,
				"A target of different gender consumes the paid Gay without healing anyone")
		game.queue_free()
		await process_frame

func test_basketball_gift() -> void:
	var game = load("res://Test/h02_integration_cases.gd").new().fixture(self, 5, GameModes.FREE_FOR_ALL)
	var tony: Player = game.players[0]
	var original: Player = game.players[1]
	var tom: Player = game.players[2]
	tony.general_name = "托尼·巴斯基得博"
	tony.tony_basketball_enabled = true
	tony.basketball_marks = 3
	tom.general_name = Player.TOM_GENERAL
	game._ai_response_override = func(_view, kind, _options): return 0 if kind == "tom_fanpeng" else -1
	check(await game._activate_tony_give_basketball(tony, original, 2) == 1 and tom.facedown
		and tony.basketball_marks == 1 and tom.basketball_marks == 2 and tom.playing_basketball
		and original.basketball_marks == 0, "The redirected gift preserves the amount and original mark source")
	game.queue_free()
	await process_frame

func test_second_share_connection() -> void:
	var game = load("res://Test/h02_integration_cases.gd").new().fixture(self, 5, GameModes.FREE_FOR_ALL)
	var terry: Player = game.players[1]
	var original: Player = game.players[2]
	var tom: Player = game.players[3]
	var steve: Player = game.players[4]
	terry.general_name = "泰瑞·谢尔"
	tom.general_name = Player.TOM_GENERAL
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	game._terry_shared_hands.connect_players(steve, tom)
	game._ai_response_override = func(view, kind, _options):
		if kind == "terry_share": return original.seat_index
		return 0 if kind == "tom_fanpeng" and view.actor == tom.seat_index else -1
	await game._offer_terry_share(terry, func(): return true)
	check(tom.facedown and game._terry_shared_hands.initiated_connection(terry, tom)
		and game._terry_shared_hands.initiated_connection(steve, tom)
		and not game._terry_shared_hands.initiated_connection(terry, original),
		"Tom retains the existing Steve connection and becomes Terry's independent partner")
	game.queue_free()
	await process_frame

func test_homophobia_and_gang() -> void:
	var game = load("res://Test/h02_integration_cases.gd").new().fixture(self, 5, GameModes.FREE_FOR_ALL)
	var attacker: Player = game.players[1]
	var original: Player = game.players[2]
	var tom: Player = game.players[3]
	attacker.general_name = "海因里希·迷因"
	attacker.heinrich_homophobia_enabled = true
	attacker.gender = "male"
	original.gender = "male"
	tom.gender = "female"
	tom.general_name = Player.TOM_GENERAL
	for p in game.players: p.clear_hand_silent()
	game._ai_response_override = func(view, kind, _options):
		return 0 if kind == "tom_fanpeng" and view.response.effect == "恐同" else -1
	game._dodge_override = func(): return false
	game._sacrifice_override = func(): return false
	var strike := CardBase.create(CardData.CardSubType.STRIKE)
	var original_hp := original.hp
	var tom_hp := tom.hp
	var result = await game._execute_single_strike(attacker, original, strike, CardData.CardSubType.STRIKE,
		EffectChain.DamageType.PHYSICAL, 1)
	check(result == true and original.hp == original_hp - 1 and tom.hp == tom_hp and tom.facedown
		and attacker.hand_size() == 0,
		"Opposite-gender Tom stops only Homophobia; the original Strike still hits its original target")
	game.turn_manager.turn_id += 1
	tom.facedown = false
	attacker.general_name = "杰克·安格"
	attacker.hp = 2
	tom.hp = 2
	attacker.hand.assign([null])
	game._ai_response_override = func(_view, kind, _options): return 0 if kind == "tom_fanpeng" else -1
	await game._pay_jack_gang_self_card(attacker, CardData.CardSubType.PEACH, func(): return true)
	check(attacker.hp == 2 and tom.hp == 3 and tom.facedown and attacker.hand_size() == 0,
		"A Peach played through Gang heals the final target and still spends one card")
	game.queue_free()
	await process_frame

func test_breath_reward_rewrite() -> void:
	for sub in [CardData.CardSubType.PEACH, CardData.CardSubType.WINE, CardData.CardSubType.STRIKE,
			CardData.CardSubType.PEACH_GARDEN, CardData.CardSubType.DUEL,
			CardData.CardSubType.INDULGENCE, CardData.CardSubType.LIANNU]:
		var game = load("res://Test/h02_integration_cases.gd").new().fixture(self, 5, GameModes.FREE_FOR_ALL)
		var tim: Player = game.players[1]
		var original: Player = game.players[2]
		var tom: Player = game.players[3]
		var new_target: Player = game.players[4] if sub == CardData.CardSubType.LIANNU else tom
		for p in game.players: p.clear_hand_silent()
		tom.general_name = Player.TOM_GENERAL
		original.hp = 2
		new_target.hp = 2
		if sub == CardData.CardSubType.LIANNU:
			game._tom_pengyu_controls.append({"controller": tom, "targets": [new_target], "anchor": tom,
				"created_turn": game.turn_manager.turn_id, "borrowed": false, "reflected": false})
			tom.facedown = true
		var reward := CardBase.create(sub)
		tim.determined_cards.append(reward)
		game._tim_breath_win_override = func(_tim, _actor, _options, _valid): return {"mode": "card", "sub": sub}
		game._ai_response_override = func(_view, kind, _options):
			if kind == "tom_fanpeng": return 0
			if kind == "tom_pengyu": return 1
			return -1
		game._nullify_override = func(): return false
		game._duel_respond_override = func(): return false
		game._dodge_override = func(): return false
		game._sacrifice_override = func(): return false
		var result: int = await game._resolve_tim_breath_win(tim, original)
		var final_effect := false
		match sub:
			CardData.CardSubType.PEACH, CardData.CardSubType.PEACH_GARDEN: final_effect = new_target.hp == 3
			CardData.CardSubType.WINE: final_effect = new_target.wine_attack_bonus() == 1 and original.wine_attack_bonus() == 0
			CardData.CardSubType.STRIKE, CardData.CardSubType.DUEL: final_effect = new_target.hp == 1
			CardData.CardSubType.INDULGENCE:
				final_effect = new_target.judgment_cards.has(reward) and original.judgment_cards.is_empty()
			CardData.CardSubType.LIANNU:
				final_effect = new_target.get_equipment_card("weapon") == reward and original.get_equipment_card("weapon") == null
		check(result == 0 and final_effect and original.hp == 2 and tim.hand_size() == 0
			and game._pending_card_actions.is_empty(),
			"Paid Breath reward reaches only the rewritten target: " + reward.card_name)
		game.queue_free()
		await process_frame

func test_breath_borrow_without_original_weapon() -> void:
	for mode in ["strike", "refuse", "decline_interception"]:
		var game = load("res://Test/h02_integration_cases.gd").new().fixture(self, 5, GameModes.FREE_FOR_ALL)
		var tim: Player = game.players[1]
		var original: Player = game.players[2]
		var tom: Player = game.players[3]
		for p in game.players: p.clear_hand_silent()
		tom.general_name = Player.TOM_GENERAL
		tom.hand.append(null)
		var weapon := CardBase.create(CardData.CardSubType.LIANNU)
		tom.equip_card_to_slot("weapon", weapon)
		var card := CardBase.create(CardData.CardSubType.BORROWED_SWORD)
		tim.determined_cards.append(card)
		game._tim_breath_win_override = func(_tim, _actor, _options, _valid): return {"mode": "card", "sub": card.sub_type}
		var offers: Array = []
		game._ai_response_override = func(_view, kind, _options):
			if kind == "tom_fanpeng":
				offers.append(kind)
				return -1 if mode == "decline_interception" else 0
			return -1
		var chosen: Array[Player] = []
		game._borrowed_strike_override = func(first, second, _options):
			chosen.assign([first, second])
			return CardData.CardSubType.STRIKE if mode == "strike" else -1
		game._nullify_override = func(): return false
		game._dodge_override = func(): return false
		game._sacrifice_override = func(): return false
		var original_hp := original.hp
		var tom_hp := tom.hp
		var result: int = await game._resolve_tim_breath_win(tim, original)
		check(result == 0 and offers.size() == 1 and game.deck._discard.count(card) == 1
			and original.hp == original_hp and game._pending_card_actions.is_empty()
			and game.turn_manager.borrowed_sword_count_this_turn == 0,
			"Breath Borrow offers Tom before fizzling and spends the card once: " + mode)
		match mode:
			"strike":
				check(chosen == [tom, tom] and tom.hp == tom_hp - 1 and tom.get_equipment_card("weapon") == weapon,
					"Rewritten Breath Borrow can Strike self and retain the weapon")
			"refuse":
				check(chosen == [tom, tom] and tom.hp == tom_hp and tim.determined_cards == [weapon],
					"Rewritten Breath Borrow transfers the weapon to its payer on refusal")
			"decline_interception":
				check(chosen.is_empty() and tom.hp == tom_hp and tom.get_equipment_card("weapon") == weapon,
					"Declined interception leaves the weaponless original Breath Borrow without effect")
		game.queue_free()
		await process_frame

func test_rescue_rewrite() -> void:
	for mode in ["other_peach", "self_peach", "self_wine"]:
		var game = load("res://Test/h02_integration_cases.gd").new().fixture(self, 5, GameModes.FREE_FOR_ALL)
		var dying: Player = game.players[1]
		var rescuer: Player = game.players[2] if mode == "other_peach" else dying
		var tom: Player = game.players[3]
		var helper: Player = game.players[4]
		for p in game.players: p.clear_hand_silent()
		game.turn_manager.current_player_idx = rescuer.seat_index
		dying.hp = 0
		tom.general_name = Player.TOM_GENERAL
		tom.hp = 1
		var sub = CardData.CardSubType.WINE if mode == "self_wine" else CardData.CardSubType.PEACH
		rescuer.hand.append(CardBase.create(sub))
		if mode == "other_peach": rescuer.hand.append(null)
		helper.hand.append(null)
		var responses: Array[Player] = []
		game._ai_response_override = func(_view, kind, _options): return 0 if kind == "tom_fanpeng" else -1
		game._rescue_choice_override = func(body, victim, options):
			if victim != dying or (body != rescuer and body != helper): return -1
			var wanted = sub if body == rescuer else CardData.CardSubType.PEACH
			if not options.has(wanted): return -1
			responses.append(body)
			return wanted
		await game._resolve_dying(dying, null, "tom_fixture")
		var expected = [rescuer, rescuer, helper] if mode == "other_peach" else [rescuer, helper]
		check(responses == expected and dying.hp == 1 and tom.facedown
			and rescuer.hand_size() == 0 and helper.hand_size() == 0,
			"Redirected rescue leaves the patient in rescue and asks the same rescuer again: " + mode)
		check(tom.hp == (3 if mode == "other_peach" else (2 if mode == "self_peach" else 1))
			and tom.wine_attack_bonus() == (1 if mode == "self_wine" else 0),
			"Redirected Peach heals, and redirected self-rescue Wine grants attack bonus: " + mode)
		game.queue_free()
		await process_frame
