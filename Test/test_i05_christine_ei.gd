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
	await check_yourong_draw_end_and_granted(fixture)
	await check_ei_precost_block_and_duration(fixture)
	await check_ei_1hp_rescue_death_and_sage(fixture)
	await check_ei_scope_heinrich_tony_and_mountains(fixture)
	await check_ei_remote_lan_multiple_and_ai_privacy(fixture)
	await check_ei_vs_jack_angle(fixture)
	await load("res://Test/i05_christine_public_opening_cases.gd").new().run(self)
	print("RESULT: %d asserts, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func set_christine(p: Player):
	p.general_name = "克莉丝汀·艾"
	p.gender = "female"
	p.christine_yourong_enabled = true
	p.christine_ei_enabled = true
	p.max_hp = 3
	p.hp = 3
	p.capture_game_start_state()

func check_yourong_draw_end_and_granted(fixture):
	var game = fixture.fixture(self, 0)
	game.lan_enabled = false
	var chr: Player = game.players[0]
	var sunny: Player = game.players[1]
	var simba: Player = game.players[2]
	check(not chr.christine_yourong_enabled and not chr.christine_ei_enabled,
		"I05k2 Christine server capabilities default false")
	set_christine(chr)
	sunny.general_name = "桑尼·斯派"
	simba.general_name = "辛巴·古德曼"
	simba.simba_tuanfei_enabled = true
	simba.capture_game_start_state()

	# 1. Decline Yourong -> normal 2 draw, NO HP loss at END (I05j-Q1A).
	chr.hand.clear(); chr.determined_cards.clear()
	game.turn_manager.current_player_idx = 0
	game.turn_manager.current_phase = TurnManager.Phase.DRAW
	var turn1 = game.turn_manager.turn_id
	game._christine_yourong_override = func(_p, _g, _v): return false
	check(await game._draw_phase_cards(chr, true) and chr.hand_size() == 2 and chr.christine_yourong_turn == -1,
		"I05k2 declining Yourong draws normal 2 cards and sets no END penalty (Q1A)")
	game.turn_manager.current_phase = TurnManager.Phase.END
	await game._do_end(0)
	check(chr.hp == 3, "I05k2 declining Yourong loses 0 HP at END phase (Q1A)")

	# 2. Accept Yourong -> draws 3 (normal DRAW, no Tuanfei/Corruption per Q1B), unused èi -> loses 1 HP at END!
	chr.hand.clear(); chr.determined_cards.clear()
	simba.tuanfei_extra_draws = 0
	game.turn_manager.turn_id = turn1 + 1
	game.turn_manager.current_player_idx = 0
	game.turn_manager.current_phase = TurnManager.Phase.DRAW
	game._christine_yourong_override = func(_p, _g, _v): return true
	check(await game._draw_phase_cards(chr, true) and chr.hand_size() == 3 and simba.tuanfei_extra_draws == 0
		and chr.christine_yourong_turn == game.turn_manager.turn_id,
		"I05k2 accepting Yourong draws 3 normal DRAW cards (no Tuanfei/Corruption) and marks turn (Q1B)")
	game.turn_manager.current_phase = TurnManager.Phase.END
	await game._do_end(0)
	check(chr.hp == 2, "I05k2 accepting Yourong without using èi loses 1 HP at END phase (Q1A)")

	# 3. Accept Yourong AND used èi this turn -> 0 HP lost at END!
	chr.hand.clear(); chr.determined_cards.clear()
	game.turn_manager.turn_id += 1
	game.turn_manager.current_player_idx = 0
	game.turn_manager.current_phase = TurnManager.Phase.DRAW
	check(await game._draw_phase_cards(chr, true) and chr.hand_size() == 3, "I05k2 second Yourong draw succeeds")
	chr.christine_ei_used_turn = game.turn_manager.turn_id
	game.turn_manager.current_phase = TurnManager.Phase.END
	await game._do_end(0)
	check(chr.hp == 2, "I05k2 using èi this turn prevents Yourong END HP loss")

	# 4. Max-granted DRAW phase (apply_supply=false) -> can draw +1 without setting END penalty (Q1B).
	chr.hand.clear(); chr.determined_cards.clear()
	chr.christine_yourong_turn = -1
	game.turn_manager.turn_id += 1
	check(await game._draw_phase_cards(chr, false) and chr.hand_size() == 3 and chr.christine_yourong_turn == -1,
		"I05k2 Max-granted DRAW lets Christine draw +1 with no END penalty (Q1B)")

	# 5. Sage restoration clears Christine fields and ei_disabled_skills (RESET-01).
	chr.christine_yourong_turn = 99
	chr.christine_ei_used_turn = 99
	chr.disable_skill_for_turn("拍片", 99)
	chr.restore_game_start_state()
	check(chr.christine_yourong_turn == -1 and chr.christine_ei_used_turn == -1 and chr.ei_disabled_skills.is_empty(),
		"I05k2 Sage restoration clears Yourong, èi usage, and ei_disabled_skills (RESET-01)")
	await fixture.dispose(self, game)

func check_ei_precost_block_and_duration(fixture):
	var game = fixture.fixture(self, 1)
	game.lan_enabled = false
	var chr: Player = game.players[0]
	var sunny: Player = game.players[1]
	var philipp: Player = game.players[2]
	var t1: Player = game.players[3]
	var t2: Player = game.players[4]
	set_christine(chr)
	chr.hand.append(null)
	chr.hand.append(null)
	sunny.general_name = "桑尼·斯派"
	sunny.sally_jiegui_enabled = false
	sunny.hand.clear(); sunny.determined_cards.clear()
	sunny.hand.append(null)
	t1.hp = 2; t2.hp = 2
	game._christine_ei_override = func(_c, _a, _sk, _v): return "discard"
	game._hand_discard_override = func(_p, _cnt, _m): return [0]

	# 1. Sunny 【拍片】 blocked BEFORE paying 1 hand card (I05j-Q2A Option 2)!
	var chr_hand_before = chr.hand_size()
	var pp_targets: Array[Player] = [t1, t2]
	var res_pp = await game._execute_paipian(sunny, pp_targets)
	check(res_pp == 0 and sunny.hand_size() == 1 and t1.hp == 2 and t2.hp == 2
		and chr.hand_size() == chr_hand_before - 1
		and sunny.is_skill_disabled_by_ei("拍片", game.turn_manager.turn_id),
		"I05k3 èi blocks Sunny Paipian BEFORE cost payment: Sunny keeps hand card, 0 heal, skill disabled this turn (Q2A)")
	# Observation exposes ei_disabled_skills!
	var obs = PlayerObservation.capture(game.players, chr, game.turn_manager.current_phase, game.turn_manager.get_context_revision())
	check(obs.players[1].get("ei_disabled_skills", []) == ["拍片"],
		"I05k3 PlayerObservation exposes active ei_disabled_skills")
	# Attempting Paipian again this same turn is immediately blocked without prompting Christine again!
	var ei_calls := [0]
	game._christine_ei_override = func(_c, _a, _sk, _v): ei_calls[0] += 1; return ""
	check(await game._execute_paipian(sunny, pp_targets) == 0 and ei_calls[0] == 0 and sunny.hand_size() == 1,
		"I05k3 disabled skill stays disabled for remainder of same turn without re-prompting")
	# Next turn -> automatically re-enabled (Q4)!
	game.turn_manager.turn_id += 1
	game._reset_turn_flags()
	check(not sunny.is_skill_disabled_by_ei("拍片", game.turn_manager.turn_id) and sunny.ei_disabled_skills.is_empty(),
		"I05k3 disabled skill automatically recovers on next full turn (Q4)")

	# 2. Philipp 【九莲宝灯】 blocked BEFORE paying 9 HP (I05j-Q2A Option 2)!
	philipp.general_name = "菲利普·霓虹"
	philipp.philipp_lantern_enabled = true
	philipp.max_hp = 4; philipp.hp = 4
	philipp.capture_game_start_state()
	game.turn_manager.current_player_idx = 2
	game.turn_manager.play_actor_idx = 2
	game.turn_manager.current_phase = TurnManager.Phase.PLAY
	game.lan_enabled = true
	chr.hand.append(null)
	game._christine_ei_override = func(_c, _a, _sk, _v): return "discard"
	var bridge = LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
	var l_out: Array = []
	_launch_lantern(game, philipp, l_out)
	await process_frame
	bridge.submit(2, controls.token(bridge, 2, t1.player_name))
	for _f in 6: await process_frame
	check(l_out == [0] and philipp.hp == 4 and not t1.philipp_sealed
		and philipp.is_skill_disabled_by_ei("九莲宝灯", game.turn_manager.turn_id),
		"I05k3 èi blocks Philipp Nine Gates Lantern BEFORE 9 HP payment (Q2A)")
	bridge.queue_free()
	await fixture.dispose(self, game)

func _launch_lantern(game, owner: Player, out: Array):
	out.append(await game._perform_philipp_lantern(owner))

func check_ei_1hp_rescue_death_and_sage(fixture):
	# Case A: 1 HP Christine pays HP -> rescued by Peach -> èi SUCCEEDS (Q2B)!
	for mode in ["peach_rescue", "death", "sage_reset"]:
		var game = fixture.fixture(self, 1)
		game.lan_enabled = false
		var chr: Player = game.players[0]
		var sunny: Player = game.players[1]
		var t1: Player = game.players[2]
		var t2: Player = game.players[3]
		set_christine(chr)
		chr.hp = 1
		chr.hand.clear(); chr.determined_cards.clear()
		sunny.general_name = "桑尼·斯派"; sunny.sally_jiegui_enabled = false
		sunny.hand.clear(); sunny.determined_cards.clear(); sunny.hand.append(null)
		t1.hp = 2; t2.hp = 2
		game._christine_ei_override = func(_c, _a, _sk, _v): return "hp"
		game._hand_discard_override = func(_p, _cnt, _m): return [0]
		if mode == "peach_rescue":
			chr.hand.append(null) # Self-peach available
			game._dying_peach_override = func(): return true
			game._rescue_choice_override = func(_r, _d, _o): return -1
		elif mode == "sage_reset":
			chr.equip_card_to_slot("armor", CardBase.create(CardData.CardSubType.SAGE_PROTECTION))
			chr.sage_activated = true
			game._sage_save_override = func(): return true
			game._dying_peach_override = func(): return false
			game._rescue_choice_override = func(_r, _d, _o): return -1
			game._ai_response_override = func(_v, _k, _o): return -1
		else:
			game._dying_peach_override = func(): return false
			game._rescue_choice_override = func(_r, _d, _o): return -1
		var pp_targets: Array[Player] = [t1, t2]
		var res = await game._execute_paipian(sunny, pp_targets)
		if mode == "peach_rescue":
			check(res == 0 and chr.hp == 1 and sunny.hand_size() == 1 and t1.hp == 2
				and sunny.is_skill_disabled_by_ei("拍片", game.turn_manager.turn_id),
				"I05k3 1 HP Christine rescued by Peach makes èi succeed (Q2B)")
		elif mode == "death":
			check(chr.is_dead() and res == 1 and sunny.hand_size() == 0 and t1.hp == 3 and t2.hp == 3
				and not sunny.is_skill_disabled_by_ei("拍片", game.turn_manager.turn_id),
				"I05k3 1 HP Christine dying without rescue does NOT activate èi; Sunny Paipian proceeds (Q2B)")
		else:
			check(chr.hp == 3 and res == 1 and sunny.hand_size() == 0 and t1.hp == 3 and t2.hp == 3
				and not sunny.is_skill_disabled_by_ei("拍片", game.turn_manager.turn_id),
				"I05k3 1 HP Christine Sage restoration terminates èi; Sunny Paipian proceeds (Q2B)")
		await fixture.dispose(self, game)

func check_ei_scope_heinrich_tony_and_mountains(fixture):
	var game = fixture.fixture(self, 1)
	game.lan_enabled = false
	var chr: Player = game.players[0]
	var heinrich: Player = game.players[1]
	var tony: Player = game.players[2]
	var b: Player = game.players[3]
	var bruce: Player = game.players[4]
	set_christine(chr)
	chr.hand.append(null); chr.hand.append(null); chr.hand.append(null)
	var ei_seen: Array[String] = []
	game._christine_ei_override = func(_c, _a, sk, _v):
		ei_seen.append(sk)
		return "discard"
	game._hand_discard_override = func(_p, _cnt, _m): return [0]

	# 1. Heinrich 【玩烂梗】 is NO LONGER locked (I05j-Q3): èi blocks trigger AND removes 3rd AOE quota!
	heinrich.general_name = "海因里希·迷因"; heinrich.sally_jiegui_enabled = false
	heinrich.heinrich_meme_enabled = true
	heinrich.capture_game_start_state()
	heinrich.hand.append(null); heinrich.hand.append(null); heinrich.hand.append(null)
	var h_key = ActorIdentity.key_for(game.players, game.unit_registry, heinrich)
	game.turn_manager.use_card("aoe", h_key)
	game.turn_manager.use_card("aoe", h_key)
	check(game.can_declare_trick(heinrich, CardData.CardSubType.BARBARIAN_INVASION),
		"I05k3 Heinrich initially has 3rd AOE quota from WanLanGeng")
	heinrich.heinrich_meme_counter.record(game.turn_manager.turn_id, CardData.CardSubType.STRIKE)
	heinrich.heinrich_meme_counter.record(game.turn_manager.turn_id, CardData.CardSubType.STRIKE)
	game._ai_response_override = func(_v, kind, _opts): return 0 if kind == "heinrich_meme" else -1
	var act = game._record_card_action(heinrich, CardBase.create(CardData.CardSubType.STRIKE), CardActionEvent.Kind.USE)
	var chr_hp_before = chr.hp
	check(await game._before_heinrich_card_effect(act, CardData.CardSubType.STRIKE) == 0, "I05k3 Heinrich trigger settles")
	check(ei_seen.has("玩烂梗") and heinrich.heinrich_meme_uses == 0 and chr.hp == chr_hp_before
		and heinrich.is_skill_disabled_by_ei("玩烂梗", game.turn_manager.turn_id)
		and not game.can_declare_trick(heinrich, CardData.CardSubType.BARBARIAN_INVASION),
		"I05k3 èi blocks Heinrich WanLanGeng (no longer locked) AND disables 3rd AOE quota this turn (Q3)")
	game._complete_card_actions([act])

	# 2. Other player B using Tony's basketball strike -> èi blocks it AND locks Tony's 【篮球】 this turn (Q3)!
	tony.general_name = "托尼·巴斯基得博"
	tony.tony_basketball_enabled = true; tony.tony_match_enabled = true
	tony.capture_game_start_state()
	b.gain_basketball_marks(2, true)
	tony.gain_basketball_marks(1, true)
	game.turn_manager.current_player_idx = 3
	game.turn_manager.play_actor_idx = 3
	game.turn_manager.current_phase = TurnManager.Phase.PLAY
	var tony_hp_before = tony.hp
	var bs_res = await game._perform_basketball_strike(b, [tony])
	check(bs_res == 0 and b.basketball_marks == 2 and tony.hp == tony_hp_before
		and tony.is_skill_disabled_by_ei("篮球", game.turn_manager.turn_id)
		and not game._can_use_basketball_strike(b)
		and b.playing_basketball and tony.basketball_marks == 1,
		"I05k3 èi on B's basketball strike keeps B's mark, locks Tony's 【篮球】 this turn, and retains existing marks/status (Q3/Q4)")

	# 3. Limited skill (Bruce 【下跪】) & Locked skills NEVER trigger èi (Q3 / TIME-06)!
	ei_seen.clear()
	bruce.general_name = "布鲁斯·萨维奇"; bruce.max_hp = 5; bruce.hp = 4
	bruce.hand.clear(); bruce.determined_cards.clear()
	game._kneel_override = func(): return true
	game.turn_manager.current_player_idx = 1
	await game._execute_kneel_pending(bruce, 0)
	check(ei_seen.is_empty(), "I05k3 limited skill Kneel never triggers èi (Q3)")

	# 4. Two-mountain partition blocks cross-region èi (Q4)!
	game.turn_manager.turn_id += 1
	game._reset_turn_flags()
	game._ensure_mountain_space()
	var m1 = Player.new(); m1.player_name = "山甲"; m1.identity = ""; m1.seat_index = -1; m1.max_hp = 5; m1.hp = 5; m1.gender = "none"
	var m2 = Player.new(); m2.player_name = "山乙"; m2.identity = ""; m2.seat_index = -1; m2.max_hp = 5; m2.hp = 5; m2.gender = "none"
	game.add_child(m1); game.add_child(m2)
	var m1_id = game.unit_registry.register(UnitRegistry.Kind.MOUNTAIN, m1, tony)
	var m2_id = game.unit_registry.register(UnitRegistry.Kind.MOUNTAIN, m2, tony)
	game.mountain_space.place(m1_id, 0, 1, game._mountain_live_seats())
	game.mountain_space.place(m2_id, 4, 0, game._mountain_live_seats())
	# Seat 0 (Christine) is isolated from seats {1, 2, 3, 4}!
	ei_seen.clear()
	game.turn_manager.current_player_idx = 2
	game.turn_manager.play_actor_idx = 2
	game.turn_manager.current_phase = TurnManager.Phase.PLAY
	tony.hand.append(null)
	check(await game._activate_tony_gain_basketball(tony) == 1 and ei_seen.is_empty(),
		"I05k3 two-mountain partition blocks cross-region èi (Q4)")
	# 5. Empty 【是~啊~】 & Peter 【关你屁事】 pre-cost block, plus Philipp seal suppressing Christine!
	game.turn_manager.turn_id += 1
	game._reset_turn_flags()
	game.mountain_space.remove(m1_id)
	game.mountain_space.remove(m2_id)
	chr.hand.append(null); chr.hand.append(null)
	var empty_p: Player = game.players[3]
	empty_p.general_name = "安普提·斯丢皮得"; empty_p.hp = 4; empty_p.max_hp = 4
	ei_seen.clear()
	var yes_res = await game._pay_yes_ah_cost_result(empty_p)
	check(yes_res == 0 and empty_p.hp == 4 and ei_seen.has("是~啊~")
		and empty_p.is_skill_disabled_by_ei("是~啊~", game.turn_manager.turn_id),
		"I05k3 èi blocks Empty Yes-Ah BEFORE paying 1 HP and disables it this turn")
	var peter: Player = game.players[4]
	peter.general_name = "彼得·伊茨·朗·欧弗·约尔·欧耳·麦·彼茨尼兹"
	game._peter_rules_enabled = true
	game._peter_exclusion_override = func(_o, cands, _k, _v): return [cands[0]]
	ei_seen.clear()
	var gn_cands: Array[Player] = [chr, tony]
	var gn_res = await game._choose_peter_exclusions(peter, gn_cands, "禁选", "test", func(): return true)
	check(not gn_res.invalidated and gn_res.selected.is_empty() and ei_seen.has("关你屁事")
		and peter.is_skill_disabled_by_ei("关你屁事", game.turn_manager.turn_id),
		"I05k3 èi blocks Peter GuanNiPiShi and disables it this turn")
	# Philipp seal suppresses Christine's 【有容】 and 【èi】!
	chr.philipp_sealed = true
	ei_seen.clear()
	check(not chr.has_christine_yourong() and not chr.has_christine_ei(),
		"I05k3 Philipp seal suppresses Christine Yourong and èi")
	await fixture.dispose(self, game)

func _launch_tony_gain(game, p: Player, out: Array):
	out.append(await game._activate_tony_gain_basketball(p))

func check_ei_remote_lan_multiple_and_ai_privacy(fixture):
	# 1. Remote LAN èi prompt: wrong seat rejected, discard confirms, multiple èi in same turn, timeout declines (Q5)!
	var game = fixture.fixture(self, 1)
	var chr: Player = game.players[0]
	var tony: Player = game.players[1]
	var sunny: Player = game.players[2]
	set_christine(chr)
	chr.hand.clear(); chr.determined_cards.clear()
	var card = CardBase.create(CardData.CardSubType.DODGE)
	chr.determined_cards.append(card)
	tony.general_name = "托尼·巴斯基得博"; tony.sally_jiegui_enabled = false
	tony.tony_basketball_enabled = true; tony.tony_match_enabled = true
	tony.capture_game_start_state()
	tony.hand.append(null)
	game._hand_discard_override = Callable()
	var bridge = LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
	var out: Array = []
	_launch_tony_gain(game, tony, out)
	await process_frame
	check(bridge.submit(1, controls.token(bridge, 1, "1 · 任意牌（未具体化）")),
		"I05k4 Tony selects a fee before the confirmed skill reaches Ei")
	await process_frame
	check(bridge.submit(1, controls.token(bridge, 1, "确认弃牌")) and tony.hand_size() == 1,
		"I05k4 confirming Tony's fee opens Ei before actually discarding")
	await process_frame
	var disc_tok = controls.token(bridge, 0, "弃置一张手牌")
	check(not disc_tok.is_empty() and not bridge.submit(1, disc_tok) and bridge.submit(0, disc_tok),
		"I05k4 remote LAN èi prompt rejects wrong seat and accepts Christine discard choice")
	await process_frame
	var pick_c = controls.token(bridge, 0, "1 · 闪")
	check(not pick_c.is_empty() and bridge.submit(0, pick_c), "I05k4 Christine selects concrete card for èi discard")
	await process_frame
	check(bridge.submit(0, controls.token(bridge, 0, "确认弃牌")), "I05k4 Christine confirms èi discard")
	for _f in 5: await process_frame
	check(out == [0] and tony.basketball_marks == 0 and tony.hand_size() == 1
		and chr.hand_size() == 0 and tony.is_skill_disabled_by_ei("篮球", game.turn_manager.turn_id),
		"I05k4 remote LAN èi discard succeeds and blocks Tony 【篮球】 before cost")
	# LanGameBridge hides Tony's disabled 【篮球】 button for remainder of this turn!
	var snap_tony_disabled = bridge.snapshot(1)
	check(not snap_tony_disabled.controls.any(func(c): return c.text == "篮球"),
		"I05k4 LanGameBridge hides skill button disabled by èi for remainder of turn")

	# Second èi in SAME turn using HP (0 hand cards -> only "失去一点体力" offered) (Q5)!
	sunny.general_name = "桑尼·斯派"
	sunny.hand.append(null)
	game.turn_manager.current_player_idx = 2
	game.turn_manager.play_actor_idx = 2
	var out2: Array = []
	_launch_paipian(game, sunny, [game.players[3], game.players[4]], out2)
	await process_frame
	check(bridge.submit(2, controls.token(bridge, 2, "1 · 任意牌（未具体化）")),
		"I05k4 Sunny selects a fee before confirmed 【拍片】 reaches Ei")
	await process_frame
	check(bridge.submit(2, controls.token(bridge, 2, "确认弃牌")) and sunny.hand_size() == 1,
		"I05k4 confirming Sunny's fee opens Ei before actually discarding")
	await process_frame
	var snap0 = bridge.snapshot(0)
	check(not snap0.controls.any(func(c): return c.text == "弃置一张手牌")
		and snap0.controls.any(func(c): return c.text == "失去一点体力"),
		"I05k4 0-hand Christine only sees HP loss option for second èi in same turn (Q5)")
	check(bridge.submit(0, controls.token(bridge, 0, "失去一点体力")), "I05k4 Christine pays 1 HP for second èi in same turn")
	for _f in 5: await process_frame
	check(out2 == [0] and chr.hp == 2 and sunny.is_skill_disabled_by_ei("拍片", game.turn_manager.turn_id),
		"I05k4 multiple èi uses in same turn work cleanly (Q5)")

	# Timeout declines èi cleanly (Q5)!
	game.turn_manager.turn_id += 1
	game._reset_turn_flags()
	game.turn_manager.current_player_idx = 1
	game.turn_manager.play_actor_idx = 1
	game._hand_discard_override = func(_p, _cnt, _m): return [0]
	var out3: Array = []
	_launch_tony_gain(game, tony, out3)
	await process_frame
	check(game._countdown_on_timeout.is_valid(), "I05k4 èi prompt runs real base countdown (Q5)")
	game._countdown_on_timeout.call()
	for _f in 6: await process_frame
	check(out3 == [1] and tony.basketball_marks == 1, "I05k4 èi prompt timeout declines cleanly and Tony skill proceeds (Q5)")
	bridge.queue_free()

	# 2. ChristinePolicy pure value-only AI & hidden-identity privacy!
	game.game_mode = GameModes.CLASSIC
	game.players[0].identity = "忠臣"; game.players[0].identity_revealed = false
	game.players[1].identity = "主公"; game.players[1].identity_revealed = true
	game.players[2].identity = "反贼"; game.players[2].identity_revealed = false
	game.players[3].identity = "忠臣"; game.players[3].identity_revealed = false
	chr.hand.append(null); chr.hand.append(null)
	var obs_a = game._ai_observation(chr)
	var d_lord = ChristinePolicy.choose_ei(obs_a, 1, "九莲宝灯", true, false)
	var d_hidden_a = ChristinePolicy.choose_ei(obs_a, 2, "九莲宝灯", true, false)
	# Swap hidden identities of seat 2 and seat 3 -> MUST produce identical AI decision!
	game.players[2].identity = "忠臣"
	game.players[3].identity = "反贼"
	var obs_b = game._ai_observation(chr)
	var d_hidden_b = ChristinePolicy.choose_ei(obs_b, 2, "九莲宝灯", true, false)
	check(d_lord == "" and d_hidden_a == "discard" and d_hidden_a == d_hidden_b,
		"I05k4 ChristinePolicy skips public ally (Lord) and is hidden-identity permutation invariant")
	await fixture.dispose(self, game)

func _launch_paipian(game, p: Player, targets: Array[Player], out: Array):
	out.append(await game._execute_paipian(p, targets))

func check_ei_vs_jack_angle(fixture):
	var game = fixture.fixture(self, 0)
	game.lan_enabled = false
	var chr: Player = game.players[0]
	var jack: Player = game.players[1]
	var attacker: Player = game.players[2]
	var victim: Player = game.players[3]
	set_christine(chr)
	chr.hand.append(CardBase.create(CardData.CardSubType.DODGE))
	chr.hand.append(CardBase.create(CardData.CardSubType.DODGE))
	jack.general_name = "杰克·安格"; jack.jack_angle_enabled = true
	jack.max_hp = 4; jack.hp = 4; jack.jack_prestige = 0
	jack.capture_game_start_state()
	jack.hand.clear(); jack.determined_cards.clear()
	jack.hand.append(CardBase.create(CardData.CardSubType.STRIKE))
	attacker.max_hp = 4; attacker.hp = 4
	victim.max_hp = 4; victim.hp = 4
	var ei_seen: Array[String] = []
	game._christine_ei_override = func(_c, _a, sk, _v):
		ei_seen.append(sk)
		return "discard"
	game._hand_discard_override = func(_s, cnt, _m):
		var idx: Array[int] = []
		for i in cnt: idx.append(i)
		return idx
	game._ai_response_override = func(_v, kind, opts):
		if kind == "jack_speak_up" and not opts.is_empty():
			return opts[0]
		return -1
	game._rescue_choice_override = func(_r, _d, _o): return -1

	# 1. 【出头】: Christine èi intercepts BEFORE Strike payment and prestige gain, and disables 【出头】 for this turn!
	var jack_hand_before = jack.hand_size()
	var attacker_hp_before = attacker.hp
	await game._deal_damage_result(attacker, victim, 1, EffectChain.DamageType.PHYSICAL)
	var dummy_rec = DamageRecord.new(attacker, victim, null, 1)
	dummy_rec.committed = true
	check(ei_seen == ["出头"] and jack.hand_size() == jack_hand_before
		and jack.jack_prestige == 0 and attacker.hp == attacker_hp_before
		and jack.is_skill_disabled_by_ei("出头", game.turn_manager.turn_id)
		and game._jack_speak_up_choices(jack, dummy_rec).is_empty(),
		"I05k-Jack èi blocks Jack 【出头】 before Strike payment/prestige and disables it this turn")

	# 2. 【杠】: Christine èi intercepts BEFORE 4-prestige payment/draw, disables 【杠】 & hides LAN button, and restores paused play!
	ei_seen.clear()
	jack.jack_prestige = 4
	var bridge = LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	game.turn_manager.current_player_idx = 0
	game.turn_manager.play_actor_idx = 0
	game.turn_manager.current_phase = TurnManager.Phase.PLAY
	game._end_play_btn.visible = true
	game._play_btn.visible = true
	game._start_play_countdown(10.0)
	var snap_before = bridge.snapshot(1)
	var jack_hand_before_gang = jack.hand_size()
	var serial_before = jack.jack_gang_serial
	await game._perform_jack_gang(jack)
	var snap_after = bridge.snapshot(1)
	check(not snap_before.gang.is_empty() and ei_seen == ["杠"]
		and jack.jack_prestige == 4 and jack.hand_size() == jack_hand_before_gang
		and jack.jack_gang_serial == serial_before
		and jack.is_skill_disabled_by_ei("杠", game.turn_manager.turn_id)
		and not game._can_start_jack_gang(jack) and snap_after.gang.is_empty()
		and game._end_play_btn.visible and game._countdown_active,
		"I05k-Jack èi blocks Jack 【杠】 before 4-prestige payment/draw, hides LAN button, and restores paused play")
	bridge.queue_free()

	# 3. 【复仇】 (锁定技): NEVER triggers èi!
	ei_seen.clear()
	jack.jack_revenge_source_id = attacker.get_instance_id()
	jack.jack_prestige = 0
	chr.hand.append(CardBase.create(CardData.CardSubType.DODGE))
	await game._deal_damage_result(jack, attacker, 1, EffectChain.DamageType.PHYSICAL)
	check(ei_seen.is_empty() and attacker.hp == attacker_hp_before - 2 and jack.jack_prestige == 1,
		"I05k-Jack locked skill 【复仇】 never triggers èi (doubles damage and grants prestige)")
	await fixture.dispose(self, game)
