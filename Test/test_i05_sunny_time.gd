extends SceneTree

const STRIKE = CardData.CardSubType.STRIKE
const DUEL = CardData.CardSubType.DUEL
const COUNTER = CardData.CardSubType.NULLIFICATION
const BARBARIAN = CardData.CardSubType.BARBARIAN_INVASION

var checks := 0
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok: bool, label: String):
	checks += 1
	if not ok: failures += 1
	print(("PASS: " if ok else "FAIL: ") + label)

func set_sunny_time(p: Player):
	p.general_name = "桑尼·泰姆"
	p.gender = "male"
	p.sunny_time_timeweave_enabled = true
	p.sunny_time_phase_dive_enabled = true
	p.sunny_time_fracture_enabled = true
	p.max_hp = 3
	p.hp = 3
	p.capture_game_start_state()

func run():
	var fixture = load("res://Test/i05_sally_jiegui_cases.gd").new()
	await check_phase_dive_duel_and_philipp_jackie(fixture)
	await check_fracture_scope_interrupt_and_nesting(fixture)
	await check_timeweave_facedown_after_extra_and_locked_ei(fixture)
	await check_policy_and_sage_reset(fixture)
	await check_review_regressions(fixture)
	await load("res://Test/i05_sunny_time_public_opening_cases.gd").new().run(self)
	print("RESULT: %d asserts, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func check_phase_dive_duel_and_philipp_jackie(fixture):
	var game = fixture.fixture(self, 1)
	game.lan_enabled = false
	var st: Player = game.players[0]
	var p1: Player = game.players[1]
	var jackie: Player = game.players[2]
	var p3: Player = game.players[3]
	check(not st.sunny_time_timeweave_enabled and not st.sunny_time_phase_dive_enabled and not st.sunny_time_fracture_enabled,
		"I05l2 Sunny Time server capabilities default false")
	set_sunny_time(st)

	# 1. Phase Dive decline (I05l-Q1 A Option 1): neither effect applies!
	game._sunny_time_phase_dive_override = func(_p, _v): return 0
	var cur_ok = func(): return true
	check(await game._run_sunny_time_phase_dive(st, cur_ok) == 0 and st.active_phase_dive_mode(game.turn_manager.turn_id) == 0,
		"I05l3 Phase Dive allows declining cleanly (Q1A)")

	# 2. Phase Dive Option 1: distance relaxed from <=2 to <=3 (I05l-Q1 B)!
	# Seat 0 to Seat 2 in 5p is base distance 2; give Seat 2 a +1 mount -> distance 3!
	jackie.general_name = "杰基·斯特朗"
	jackie.equip_card_to_slot("mount_1", CardBase.create(CardData.CardSubType.MOUNT_PLUS))
	check(st.attack_distance_to(jackie) == 3 and not game._get_duel_targets(st).has(jackie),
		"I05l3 without Phase Dive 1, distance 3 target is outside normal Duel range")
	game._sunny_time_phase_dive_override = func(_p, _v): return 1
	check(await game._run_sunny_time_phase_dive(st, cur_ok) == 0 and st.active_phase_dive_mode(game.turn_manager.turn_id) == 1,
		"I05l3 Phase Dive Option 1 activates on START")
	check(game._get_duel_targets(st).has(jackie),
		"I05l3 Phase Dive Option 1 relaxes Duel distance to <=3 (Q1B)")

	# 3. Phase Dive Option 1 vs non-Jackie: unrespondable (no Nullification, no Strike)!
	p1.hand.clear(); p1.determined_cards.clear()
	p1.hand.append(CardBase.create(STRIKE))
	p1.hand.append(CardBase.create(COUNTER))
	p1.hp = 4
	game._nullify_override = func(): return true
	game._duel_respond_override = func(): return true
	await game._play_duel(st, p1)
	check(p1.hp == 3 and p1.hand_size() == 2,
		"I05l3 Phase Dive Option 1 vs non-Jackie skips Nullification and Strike (Q1B)")

	# 4. Phase Dive Option 1 vs Jackie 【霸王】: Sunny Time STILL must play 2 Strikes first!
	# 4a: Sunny Time has only 1 Strike -> fails Bawang -> Sunny Time takes 1 damage!
	st.hand.clear(); st.determined_cards.clear(); st.hand.append(CardBase.create(STRIKE))
	jackie.hand.clear(); jackie.determined_cards.clear()
	jackie.hand.append(CardBase.create(STRIKE)); jackie.hand.append(CardBase.create(COUNTER))
	st.hp = 3; jackie.hp = 4
	game._duel_respond_override = func(): return true
	await game._play_duel(st, jackie)
	check(st.hp == 2 and jackie.hp == 4 and jackie.hand_size() == 2,
		"I05l3 Phase Dive Option 1 vs Jackie still requires 2 Strikes first; failing Bawang damages attacker (Q1B)")
	# 4b: Sunny Time has 2 Strikes -> pays 2 Strikes -> Jackie CANNOT respond or Nullify -> Jackie takes 1 damage!
	st.hand.clear(); st.determined_cards.clear()
	st.hand.append(CardBase.create(STRIKE)); st.hand.append(CardBase.create(STRIKE))
	st.hp = 3; jackie.hp = 4
	game._duel_second_override = func(): return true
	await game._play_duel(st, jackie)
	check(st.hp == 3 and st.hand_size() == 0 and jackie.hp == 3 and jackie.hand_size() == 2,
		"I05l3 Phase Dive Option 1 vs Jackie: after attacker pays 2 Strikes, Jackie cannot respond or Nullify (Q1B)")

	# 5. Philipp 【日式英语】 Duel vs Jackie 【霸王】 unified fix (I05l-Q1 B)!
	var philipp: Player = p3
	philipp.general_name = "菲利普·霓虹"; philipp.philipp_english_enabled = true; philipp.hp = 4; philipp.max_hp = 4
	philipp.hand.clear(); philipp.determined_cards.clear()
	philipp.hand.append(CardBase.create(STRIKE)); philipp.hand.append(CardBase.create(STRIKE))
	jackie.hp = 4
	game._ai_response_override = func(_v, kind, _o): return STRIKE if kind == "basic" else -1
	await game._play_duel(philipp, jackie, true, true)
	check(philipp.hp == 4 and philipp.hand_size() == 0 and jackie.hp == 3 and jackie.hand_size() == 2,
		"I05l3 Philipp unrespondable Duel vs Jackie also requires 2 Strikes first then blocks Jackie (Q1B)")
	# Philipp with only 1 Strike fails Bawang and takes 1 damage!
	philipp.hand.clear(); philipp.hand.append(CardBase.create(STRIKE))
	philipp.hp = 4; jackie.hp = 4
	await game._play_duel(philipp, jackie, true, true)
	check(philipp.hp == 3 and jackie.hp == 4,
		"I05l3 Philipp unrespondable Duel vs Jackie failing 2 Strikes damages Philipp (Q1B)")

	# 6. Phase Dive Option 2 (+1 Duel damage) applies BOTH when winning AND when losing (I05l-Q1 C Option 2)!
	game._sunny_time_phase_dive_override = func(_p, _v): return 2
	game._nullify_override = func(): return false
	check(await game._run_sunny_time_phase_dive(st, cur_ok) == 0 and st.active_phase_dive_mode(game.turn_manager.turn_id) == 2,
		"I05l3 Phase Dive Option 2 activates")
	# 6a: Sunny Time wins -> target takes 2 damage!
	p1.hand.clear(); p1.hp = 4; st.hp = 3
	game._ai_response_override = func(_v, _k, _o): return -1
	await game._play_duel(st, p1)
	check(p1.hp == 2 and st.hp == 3, "I05l3 Phase Dive Option 2 deals +1 (2) damage when Sunny Time wins (Q1C)")
	# 6b: Sunny Time loses his own Duel -> Sunny Time takes 2 damage too!
	p1.hand.clear(); p1.hand.append(CardBase.create(STRIKE))
	st.hand.clear(); st.hp = 3; p1.hp = 4
	game._ai_response_override = func(_v, kind, _o): return STRIKE if kind == "basic" else -1
	game._duel_respond_override = func(): return false
	await game._play_duel(st, p1)
	check(st.hp == 1 and p1.hp == 4, "I05l3 Phase Dive Option 2 also deals +1 (2) damage when Sunny Time loses own Duel (Q1C)")

	# 7. Christine 【èi】 intercepts Phase Dive (non-locked, I05l-Q5)!
	var chr: Player = game.players[4]
	chr.general_name = "克莉丝汀·艾"; chr.gender = "female"
	chr.christine_ei_enabled = true; chr.hand.append(null)
	game._christine_ei_override = func(_c, _a, _sk, _v): return "discard"
	game._hand_discard_override = func(_p, _cnt, _m): return [0]
	game._sunny_time_phase_dive_override = func(_p, _v): return 1
	check(await game._run_sunny_time_phase_dive(st, cur_ok) == 0
		and st.active_phase_dive_mode(game.turn_manager.turn_id) == 0
		and st.is_skill_disabled_by_ei("相位俯冲", game.turn_manager.turn_id),
		"I05l3 Christine èi blocks Phase Dive and disables it for this turn (Q5)")
	await fixture.dispose(self, game)

func check_fracture_scope_interrupt_and_nesting(fixture):
	# 1. AOE 【南蛮入侵】 kills formal player B -> completes B's final death & reward ->
	#    immediately interrupts AOE for Sunny Time's extra turn (which can also run Phase Dive!) ->
	#    resumes AOE for remaining targets C & D, without consuming Sunny Time's ordinary quota (Q2/Q3)!
	var game = fixture.fixture(self, 0)
	game.lan_enabled = false
	game.game_mode = GameModes.FREE_FOR_ALL
	for p in game.players: p.identity = ""
	var a: Player = game.players[0]
	var b: Player = game.players[1]
	var c: Player = game.players[2]
	var st: Player = game.players[3]
	var d: Player = game.players[4]
	a.general_name = "稻草人"; a.sally_jiegui_enabled = false
	set_sunny_time(st)
	# All AI decline responses; Sunny Time AI activates Phase Dive 1 during extra turn!
	b.hp = 1; b.hand.clear(); b.determined_cards.clear()
	c.max_hp = 5; c.hp = 5; c.hand.clear(); c.determined_cards.clear()
	st.hp = 3; st.hand.clear(); st.determined_cards.clear()
	d.max_hp = 5; d.hp = 5; d.hand.clear(); d.determined_cards.clear()
	var st_extra_turns := [0]
	var st_saw_c_unhurt := [false]
	var c_hit_after_resume := [false]
	var d_hit_after_resume := [false]
	game._sunny_time_phase_dive_override = func(p, _v):
		if p == st:
			st_extra_turns[0] += 1
			st_saw_c_unhurt[0] = (c.hp == 5 and d.hp == 5 and b.is_dead())
		return 1
	c.hp_changed.connect(func(_hp):
		if st_extra_turns[0] == 1 and game.turn_manager.current_player_idx == a.seat_index:
			c_hit_after_resume[0] = true)
	d.hp_changed.connect(func(_hp):
		if st_extra_turns[0] == 1 and game.turn_manager.current_player_idx == a.seat_index:
			d_hit_after_resume[0] = true)
	# Decline after-extra timeweave so we test pure extra turn + resume first.
	game._timeweave_choice_override = func(_actor, _nom): return 1
	game._ai_response_override = func(_v, _k, _o): return -1
	game._rescue_choice_override = func(_r, _d, _o): return -1
	var pending_before = game.turn_manager.rounds.pending_seats().duplicate()
	a.hand.append(null)
	await game._play_aoe(STRIKE, "南蛮入侵", "杀")
	check(b.is_dead() and st_extra_turns[0] == 1 and st_saw_c_unhurt[0],
		"I05l3 Fracture interrupts AOE right after B's final death before C/D resolve, and runs Phase Dive in extra turn (Q1A/Q3)")
	check(c_hit_after_resume[0] and d_hit_after_resume[0] and c.hp <= 4 and d.hp <= 4 and game._pending_card_actions.is_empty(),
		"I05l3 AOE seamlessly resumes and damages remaining targets C and D after Fracture extra turn (Q3)")
	check(game.turn_manager.rounds.pending_seats().has(st.seat_index) and pending_before.has(st.seat_index),
		"I05l3 Fracture extra turn does NOT consume Sunny Time ordinary round quota (Q3)")

	# 2. Nesting: during Sunny Time's extra turn, killing another formal player triggers nested extra turn!
	var nested_count := [0]
	d.hp = 1; d.hand.clear()
	st.hp = 3; c.hp = 1; c.hand.clear()
	a.max_hp = 8; a.hp = 8
	game._sunny_time_phase_dive_override = func(p, _v):
		if p == st:
			nested_count[0] += 1
			if nested_count[0] == 1:
				# Trigger a nested death inside the first extra turn!
				await game._deal_damage_result(st, d, 1, EffectChain.DamageType.PHYSICAL)
		return 0
	await game._deal_damage_result(a, c, 1, EffectChain.DamageType.PHYSICAL)
	check(c.is_dead() and d.is_dead() and nested_count[0] == 2,
		"I05l3 nested Fracture extra turn fires when another player dies inside an extra turn (Q3)")
	await fixture.dispose(self, game)

	# 3. Scope exclusions (I05l-Q2): Mountain death, Fire Dragon death, and cross-mountain player death NEVER trigger Fracture!
	var game2 = fixture.fixture(self, 1)
	game2.lan_enabled = false
	game2.game_mode = GameModes.FREE_FOR_ALL
	for p in game2.players: p.identity = ""
	var st2: Player = game2.players[0]
	var other1: Player = game2.players[1]
	var other2: Player = game2.players[2]
	set_sunny_time(st2)
	var fired := [0]
	game2._sunny_time_phase_dive_override = func(_p, _v): fired[0] += 1; return 0
	game2._rescue_choice_override = func(_r, _d, _o): return -1
	game2._ai_response_override = func(_v, _k, _o): return -1
	# 3a. Mountain direct death -> NO Fracture!
	game2._mountain_rules_enabled = true
	game2._ensure_mountain_space()
	var m1 = Player.new(); m1.player_name = "山甲"; m1.identity = ""; m1.seat_index = -1; m1.max_hp = 5; m1.gender = "none"
	game2.add_child(m1)
	m1.hp = 1
	var m1_id = game2.unit_registry.register(UnitRegistry.Kind.MOUNTAIN, m1, other1)
	game2.mountain_space.place(m1_id, 0, 1, game2._mountain_live_seats())
	await game2._deal_damage_result(other2, m1, 1, EffectChain.DamageType.PHYSICAL)
	check(m1.is_dead() and fired[0] == 0, "I05l3 Mountain direct death does NOT trigger Fracture (Q2.1)")
	# 3b. Fire Dragon direct death -> NO Fracture!
	var fd = Player.new(); fd.player_name = "火龙"; fd.identity = ""; fd.seat_index = -1; fd.max_hp = 3; fd.gender = "none"
	game2.add_child(fd)
	fd.hp = 1
	game2.unit_registry.register(UnitRegistry.Kind.FIRE_DRAGON, fd, other1)
	await game2._deal_damage_result(other2, fd, 1, EffectChain.DamageType.PHYSICAL)
	check(fd.is_dead() and fired[0] == 0, "I05l3 Fire Dragon direct death does NOT trigger Fracture (Q2.1)")
	# 3c. Cross-mountain formal player death -> NO Fracture!
	var m_a = Player.new(); m_a.player_name = "山A"; m_a.identity = ""; m_a.seat_index = -1; m_a.max_hp = 5; m_a.gender = "none"
	var m_b = Player.new(); m_b.player_name = "山B"; m_b.identity = ""; m_b.seat_index = -1; m_b.max_hp = 5; m_b.gender = "none"
	game2.add_child(m_a); game2.add_child(m_b)
	var ma_id = game2.unit_registry.register(UnitRegistry.Kind.MOUNTAIN, m_a, other1)
	var mb_id = game2.unit_registry.register(UnitRegistry.Kind.MOUNTAIN, m_b, other1)
	var p_a = game2.mountain_space.place(ma_id, 0, 1, game2._mountain_live_seats())
	var p_b = game2.mountain_space.place(mb_id, 4, 0, game2._mountain_live_seats())
	# Seat 0 (Sunny Time) is isolated from seats {1,2,3,4}!
	other2.hp = 1; other2.hand.clear()
	await game2._deal_damage_result(other1, other2, 1, EffectChain.DamageType.PHYSICAL)
	check(p_a and p_b and other2.is_dead() and fired[0] == 0, "I05l3 cross-mountain formal player death does NOT trigger Fracture (Q2.2)")
	await fixture.dispose(self, game2)

func check_timeweave_facedown_after_extra_and_locked_ei(fixture):
	var game = fixture.fixture(self, 1)
	game.lan_enabled = false
	game.game_mode = GameModes.FREE_FOR_ALL
	for p in game.players: p.identity = ""
	var p0: Player = game.players[0]
	var p1: Player = game.players[1]
	var st: Player = game.players[2]
	var chr: Player = game.players[3]
	set_sunny_time(st)
	chr.general_name = "克莉丝汀·艾"; chr.gender = "female"; chr.christine_ei_enabled = true
	chr.hand.append(null); chr.hand.append(null)
	var ei_seen: Array[String] = []
	game._christine_ei_override = func(_c, _a, sk, _v): ei_seen.append(sk); return "discard"
	game._hand_discard_override = func(_p, _cnt, _m): return [0]

	# 1. Facedown Sunny Time CANNOT proactively insert at another player's boundary (I05l-Q4 A Option 2)!
	st.facedown = true
	var offers: Array[int] = []
	game._timeweave_choice_override = func(_actor, nom): offers.append(nom); return 0
	var chosen_other = await game._choose_ordinary_actor_without_terrain(p1.seat_index)
	check(chosen_other == p1.seat_index and offers.is_empty(),
		"I05l3 facedown Sunny Time cannot proactively insert before another player (Q4A)")
	# At own position while facedown -> auto-accepts without prompt so he flips face-up & skips!
	var chosen_own = await game._choose_ordinary_actor_without_terrain(st.seat_index)
	check(chosen_own == st.seat_index and offers.is_empty(),
		"I05l3 facedown Sunny Time at own position enters directly without Timeweave prompt (Q4A)")

	# 2. Unflipped Sunny Time CAN insert AND locked Timeweave is IMMUNE to Christine èi (I05l-Q4 C)!
	st.facedown = false
	game.turn_manager.rounds.select_pending(p1.seat_index)
	var chosen_insert = await game._choose_ordinary_actor_without_terrain(p1.seat_index)
	check(chosen_insert == st.seat_index and not offers.is_empty() and ei_seen.is_empty(),
		"I05l3 Timeweave is a locked skill and never triggers Christine èi (Q4C)")

	# 3. After Fracture extra turn ends, Sunny Time can insert unspent ordinary turn via Timeweave (I05l-Q4 B Option 2)!
	var game3 = fixture.fixture(self, 1)
	game3.lan_enabled = false
	game3.game_mode = GameModes.FREE_FOR_ALL
	for p in game3.players: p.identity = ""
	var st3: Player = game3.players[2]
	var victim3: Player = game3.players[1]
	set_sunny_time(st3)
	var chr3: Player = game3.players[3]
	chr3.general_name = "克莉丝汀·艾"; chr3.gender = "female"; chr3.christine_ei_enabled = true; chr3.hand.append(null)
	var ei3: Array[String] = []
	game3._christine_ei_override = func(_c, _a, sk, _v): ei3.append(sk); return "discard"
	var st3_turns := [0]
	game3._sunny_time_phase_dive_override = func(p, _v):
		if p == st3: st3_turns[0] += 1
		return 0
	# Accept Timeweave when offered at the end of extra turn (nominee == -1)!
	var after_extra_offered := [false]
	game3._timeweave_choice_override = func(_actor, nom):
		if nom == -1:
			after_extra_offered[0] = true
			return 0
		return 1
	game3._rescue_choice_override = func(_r, _d, _o): return -1
	game3._ai_response_override = func(_v, _k, _o): return -1
	victim3.hp = 1; victim3.hand.clear()
	check(game3.turn_manager.rounds.pending_seats().has(st3.seat_index), "I05l3 Sunny Time initially has ordinary quota")
	await game3._deal_damage_result(game3.players[0], victim3, 1, EffectChain.DamageType.PHYSICAL)
	check(after_extra_offered[0] and st3_turns[0] == 2
		and not game3.turn_manager.rounds.pending_seats().has(st3.seat_index)
		and ei3.is_empty(),
		"I05l3 Timeweave inserts ordinary turn after Fracture extra turn, consumes round quota, and neither locked skill triggers èi (Q4B/Q4C)")
	await fixture.dispose(self, game3)
	await fixture.dispose(self, game)

func check_policy_and_sage_reset(fixture):
	var game = fixture.fixture(self, 1)
	var st: Player = game.players[0]
	set_sunny_time(st)
	st.sunny_time_phase_dive_mode = 1
	st.sunny_time_phase_dive_turn = game.turn_manager.turn_id
	var obs = PlayerObservation.capture(game.players, st, game.turn_manager.current_phase, game.turn_manager.get_context_revision())
	check(int(obs.players[0].get("phase_dive_mode", 0)) == 1, "I05l4 PlayerObservation exposes active phase_dive_mode")
	# Philipp seal suppresses all 3 Sunny Time skills (I05l-Q5)!
	st.philipp_sealed = true
	check(not st.has_sunny_time_timeweave() and not st.has_sunny_time_phase_dive() and not st.has_sunny_time_fracture()
		and st.active_phase_dive_mode(game.turn_manager.turn_id) == 0,
		"I05l4 Philipp seal suppresses all three Sunny Time skills (Q5)")
	st.philipp_sealed = false
	# Sage restoration clears Phase Dive general-card state (RESET-01 / Q5)!
	st.restore_game_start_state()
	check(st.sunny_time_phase_dive_mode == 0 and st.sunny_time_phase_dive_turn == -1,
		"I05l4 Sage restoration clears Phase Dive state (RESET-01)")
	# SunnyTimePolicy pure value-only privacy check!
	st.hand.append(null)
	game.game_mode = GameModes.CLASSIC
	game.players[1].identity = "反贼"; game.players[2].identity = "忠臣"
	var obs_a = game._ai_observation(st)
	var d_a = SunnyTimePolicy.choose_phase_dive(obs_a)
	game.players[1].identity = "忠臣"; game.players[2].identity = "反贼"
	var obs_b = game._ai_observation(st)
	var d_b = SunnyTimePolicy.choose_phase_dive(obs_b)
	check(d_a == d_b and d_a in [1, 2], "I05l4 SunnyTimePolicy is hidden-identity permutation invariant")
	# Remote LAN Phase Dive prompt: wrong seat rejected, Option 1 accepted, timeout declines!
	game.lan_enabled = true
	game._sunny_time_phase_dive_override = Callable()
	var bridge = LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
	var pd_out: Array = []
	_launch_phase_dive(game, st, pd_out)
	await process_frame
	var tok1 = controls.token(bridge, 0, "1. 不可响应且距≤3")
	check(not tok1.is_empty() and not bridge.submit(1, tok1) and bridge.submit(0, tok1),
		"I05l4 remote LAN Phase Dive prompt rejects wrong seat and accepts owner choice")
	for _f in 4: await process_frame
	check(pd_out == [0] and st.active_phase_dive_mode(game.turn_manager.turn_id) == 1,
		"I05l4 remote LAN Phase Dive commits Option 1 cleanly")
	# Timeout declines Phase Dive cleanly (Q1A)!
	st.sunny_time_phase_dive_mode = 0; st.sunny_time_phase_dive_turn = -1
	var pd_out2: Array = []
	_launch_phase_dive(game, st, pd_out2)
	await process_frame
	check(game._countdown_on_timeout.is_valid(), "I05l4 Phase Dive prompt runs real base countdown")
	game._countdown_on_timeout.call()
	for _f in 4: await process_frame
	check(pd_out2 == [0] and st.active_phase_dive_mode(game.turn_manager.turn_id) == 0,
		"I05l4 Phase Dive timeout declines cleanly with neither option active (Q1A)")
	bridge.queue_free()
	await fixture.dispose(self, game)

func _launch_phase_dive(game, p: Player, out: Array):
	out.append(await game._run_sunny_time_phase_dive(p, func(): return true))

func check_review_regressions(fixture):
	# Review Finding #1: Jackie announces 【校园霸主】 -> 1-HP Christine pays HP for 【èi】 -> dies ->
	# triggers Sunny Time's 【时空断裂】 extra turn -> extra turn finishes cleanly ->
	# 【èi】 does NOT take effect (returns 0, NOT CHOICE_INVALID) AND 【校园霸主】 CONTINUES and settles!
	var game1 = fixture.fixture(self, 0)
	game1.lan_enabled = false
	game1.game_mode = GameModes.FREE_FOR_ALL
	for p in game1.players: p.identity = ""
	var jackie: Player = game1.players[0]
	var chr: Player = game1.players[1]
	var target: Player = game1.players[2]
	var st: Player = game1.players[3]
	jackie.general_name = "杰基·斯特朗"; jackie.sally_jiegui_enabled = false
	jackie.max_hp = 4; jackie.hp = 4
	jackie.hand.append(CardBase.create(STRIKE))
	jackie.hand.append(CardBase.create(CardData.CardSubType.DODGE))
	chr.general_name = "克莉丝汀·艾"; chr.gender = "female"
	chr.christine_ei_enabled = true; chr.max_hp = 3; chr.hp = 1
	target.max_hp = 5; target.hp = 5
	target.hand.append(CardBase.create(STRIKE))
	target.hand.append(CardBase.create(CardData.CardSubType.DODGE))
	set_sunny_time(st)
	var extra_runs := [0]
	game1._sunny_time_phase_dive_override = func(p, _v):
		if p == st: extra_runs[0] += 1
		return 0
	game1._timeweave_choice_override = func(_a, _n): return 1
	game1._christine_ei_override = func(_c, _a, _sk, _v): return "hp"
	game1._rescue_choice_override = func(_r, _d, _o): return -1
	game1._ai_response_override = func(_v, _k, _o): return -1
	game1._hand_discard_override = func(_s, cnt, _m):
		var idx: Array[int] = []
		for i in cnt: idx.append(i)
		return idx
	# Jackie wins RPS (0 = rock vs 2 = scissors) -> both pay 1 card and target takes 1 damage!
	game1._rps_override = func(who): return 0 if who == jackie else 2
	var jackie_hand_before = jackie.hand_size()
	var target_hand_before = target.hand_size()
	await game1._execute_campus_dominator(jackie, target)
	check(chr.is_dead() and extra_runs[0] == 1
		and not jackie.is_skill_disabled_by_ei("校园霸主", game1.turn_manager.turn_id)
		and jackie.hand_size() == jackie_hand_before - 1
		and target.hand_size() == target_hand_before - 1
		and target.hp == 4,
		"I05l-Review#1 1-HP Christine dying for èi triggers Sunny Time Fracture, then original Campus Bully continues and settles cleanly")
	await fixture.dispose(self, game1)

	# Review Finding #2: Sunny Time activates Phase Dive Option 2 in his own turn ->
	# enters Fracture extra turn -> triggers Sage restoration (clears Phase Dive) ->
	# returns to original turn -> Phase Dive MUST stay cleared (0), NOT restored to stale 2!
	var game2 = fixture.fixture(self, 1)
	game2.lan_enabled = false
	game2.game_mode = GameModes.FREE_FOR_ALL
	for p in game2.players: p.identity = ""
	var st2: Player = game2.players[1]
	set_sunny_time(st2)
	st2.sunny_time_phase_dive_mode = 2
	st2.sunny_time_phase_dive_turn = game2.turn_manager.turn_id
	var reset_done := [false]
	game2._sunny_time_phase_dive_override = func(p, _v):
		if p == st2 and not reset_done[0]:
			reset_done[0] = true
			st2.restore_game_start_state()
		return 0
	game2._timeweave_choice_override = func(_a, _n): return 1
	game2._ai_response_override = func(_v, _k, _o): return -1
	game2._rescue_choice_override = func(_r, _d, _o): return -1
	await game2._run_sunny_time_extra_turn(st2)
	check(reset_done[0] and st2.sunny_time_phase_dive_mode == 0 and st2.active_phase_dive_mode(game2.turn_manager.turn_id) == 0,
		"I05l-Review#2 Sage restoration during extra turn permanently clears Phase Dive and is NOT overwritten on return")
	await fixture.dispose(self, game2)
