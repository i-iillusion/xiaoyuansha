extends RefCounted

func run(host, fixture):
	await check_eligibility_round_limit_and_exclusions(host, fixture)
	await check_passing_distance_timeout_and_two_player(host, fixture)
	await check_partial_pass_two_player_and_invalid_interrupt(host, fixture)
	await check_peter_opt_out_and_snapshot_source_death(host, fixture)
	await check_kneel_mid_pass_and_sole_peter_opt_out(host, fixture)
	await check_ai_policy_and_hidden_identity_privacy(host, fixture)

func _set_tony(owner: Player):
	owner.general_name = "托尼·巴斯基得博"
	owner.tony_basketball_enabled = true
	owner.tony_match_enabled = true
	owner.max_hp = 4
	owner.hp = 4
	owner.capture_game_start_state()

func check_eligibility_round_limit_and_exclusions(host, fixture):
	var game = fixture.fixture(host, 0)
	var tony: Player = game.players[0]
	var b: Player = game.players[1]
	var c: Player = game.players[2]
	var d: Player = game.players[3]
	var e: Player = game.players[4]
	_set_tony(tony)
	# Bruce kneeling & Philipp sealed are excluded from match participants (Q4).
	c.general_name = "布鲁斯·萨维奇"
	c.kneeling = true
	d.philipp_sealed = true
	e.playing_basketball = true
	# Only B needs playing_basketball now!
	host.check(not game._can_use_basketball_match(tony), "I05h4 cannot start match before all participants have playing_basketball")
	b.playing_basketball = true
	host.check(game._can_use_basketball_match(tony),
		"I05h4 kneeling C and sealed D are excluded from participant eligibility (Q4)")

	# Revealed Fire Dragon IS counted as a participant; unrevealed Fire Dragon is NOT (Q4).
	var dragon = FireDragonState.create_body()
	game.add_child(dragon)
	var d_id = game.unit_registry.register(UnitRegistry.Kind.FIRE_DRAGON, dragon, b)
	game.fire_dragon_state.attach(d_id)
	host.check(game._can_use_basketball_match(tony),
		"I05h4 unrevealed Fire Dragon is not counted in match eligibility (Q4)")
	var reveal_tony: Array[Player] = [tony]
	game.fire_dragon_state.record_use(d_id, 1, reveal_tony) # Revealed to Tony.
	host.check(not game._can_use_basketball_match(tony),
		"I05h4 Fire Dragon revealed to Tony must have playing_basketball to start match (Q4)")
	dragon.playing_basketball = true
	host.check(game._can_use_basketball_match(tony),
		"I05h4 match becomes eligible once revealed Fire Dragon also has playing_basketball")

	# Mountain is NOT counted, and two-mountain split scopes match to Tony's region only (Q4).
	game._ensure_mountain_space()
	var m1 = Player.new()
	m1.player_name = "山甲"; m1.identity = ""; m1.seat_index = -1; m1.max_hp = 5; m1.hp = 5; m1.gender = "none"
	game.add_child(m1)
	var m1_id = game.unit_registry.register(UnitRegistry.Kind.MOUNTAIN, m1, tony)
	game.mountain_space.place(m1_id, 0, 1, game._mountain_live_seats())
	var m2 = Player.new()
	m2.player_name = "山乙"; m2.identity = ""; m2.seat_index = -1; m2.max_hp = 5; m2.hp = 5; m2.gender = "none"
	game.add_child(m2)
	var m2_id = game.unit_registry.register(UnitRegistry.Kind.MOUNTAIN, m2, tony)
	game.mountain_space.place(m2_id, 3, 4, game._mountain_live_seats())
	# Now {0, 4} in Tony's region, {1, 2, 3} across mountains!
	e.philipp_sealed = true
	host.check(game._basketball_match_participants(tony).is_empty() and not game._can_use_basketball_match(tony),
		"I05h4 empty same-region participant set cannot start match (Q4)")
	e.philipp_sealed = false
	e.playing_basketball = true
	b.playing_basketball = false # Across mountain, so does not block Tony's same-region match!
	b.general_name = "史蒂夫·UB"
	b.steve_learning_enabled = true
	b.steve_learned_skill = "篮球"
	e.gain_steve_basketball_marks(1)
	e.basketball_marks = 1
	e.max_hp = 8
	e.hp = 8
	host.check(game._basketball_match_participants(tony) == [e] and game._can_use_basketball_match(tony),
		"I05h4 match scopes to Tony's mountain region and ignores Mountain bodies (Q4)")

	# Run match (AI Tony -> passes all 3 to enemy E; E has no other same-region non-Tony target -> stays on E).
	game.lan_enabled = false
	game.turn_manager.current_player_idx = 0
	var e_hp = e.hp
	tony.basketball_marks = 1
	# Switch seat 0 to non-human? Seat 0 is always human in non-LAN! Use seat 4 as Tony or set tony.seat_index?
	# Even simpler: run human Tony passing via AI by using seat 4 or let's make seat 0 pass via bridge — wait:
	# let's keep it clean: in non-LAN mode seat 0 is human, so let's make seat 4 Tony OR click confirm!
	# Actually let's test seat 0 human pass-all via LanGameBridge!
	var bridge = LanGameBridge.new()
	host.root.add_child(bridge)
	bridge.game = game
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
	var res_out: Array = []
	_launch_match(game, tony, res_out)
	await host.process_frame
	var pick_e = controls.token(bridge, 0, e.player_name)
	host.check(not pick_e.is_empty() and bridge.submit(0, pick_e), "I05h4 Tony picks same-region E for initial pass")
	await host.process_frame
	var confirm = controls.token(bridge, 0, "确认交球")
	host.check(not confirm.is_empty() and bridge.submit(0, confirm), "I05h4 Tony confirms passing all 3 marks to E")
	for _f in 6: await host.process_frame
	host.check(res_out == [1], "I05h4 same-region match completes")
	host.check(e.hp == e_hp - 5 and e.basketball_marks == 0 and not e.playing_basketball,
		"I05h4 opening +1 for participant + Tony initial pass + unified clear + snapshot damage works")
	host.check(b.steve_learned_skill == "篮球" and e.steve_basketball_marks == 1
		and e.playing_steve_basketball and e.has_playing_basketball_status(),
		"UB-Q60 a match ignores a mixed participant's Steve mark for damage and preserves that source")
	# Once per round (Q4).
	e.hp = 4
	e.life_state = Player.LifeState.ACTIVE
	e.playing_basketball = true
	host.check(not game._can_use_basketball_match(tony), "I05h4 match is once per round (Q4)")
	game.turn_manager.rounds.round_id += 1
	host.check(game._can_use_basketball_match(tony), "I05h4 match becomes available again next round")
	bridge.queue_free()
	await fixture.dispose(host, game)

func check_passing_distance_timeout_and_two_player(host, fixture):
	var game = fixture.fixture(host, 0)
	var tony: Player = game.players[0]
	var b: Player = game.players[1]
	var c: Player = game.players[2]
	var d: Player = game.players[3]
	var e: Player = game.players[4]
	_set_tony(tony)
	# Exclude E via seal so active ring of participants is {B(1), C(2), D(3)}.
	e.philipp_sealed = true
	for p in [b, c, d]:
		p.playing_basketball = true
	b.gain_steve_basketball_marks(1)
	b.equip_card_to_slot("weapon", CardBase.create(CardData.CardSubType.QILING_BOW))
	c.equip_mount(CardData.CardSubType.MOUNT_PLUS) # B -> C becomes distance 2!
	var b_legal = game._basketball_pass_targets(b, tony, [b, c, d])
	host.check(b_legal.is_empty(),
		"I05h5 Qiling Bow does NOT extend passing range beyond pure distance 1 (Q5)")
	# Remove C's +1 mount: now B -> C is distance 1, C -> B and C -> D are distance 1, D -> C is distance 1.
	c.remove_equipment("mount_1")
	host.check(game._basketball_pass_targets(b, tony, [b, c, d]) == [c],
		"I05h5 pure distance <=1 excluding Tony admits only C for B")

	var b_hp = b.hp
	var c_hp = c.hp
	var d_hp = d.hp
	# Test human Tony choosing to pass 0 (cancel) -> Tony keeps all 2 marks!
	# And test human B timing out on forced pass -> randomly passes all marks to legal target C!
	game.lan_enabled = true
	var bridge = LanGameBridge.new()
	host.root.add_child(bridge)
	bridge.game = game
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
	var match_out: Array = []
	_launch_match(game, tony, match_out)
	await host.process_frame
	# Tony initial pass: click Cancel -> pass 0, keep 2 marks!
	var cancel = controls.token(bridge, 0, "取消")
	host.check(not cancel.is_empty() and bridge.submit(0, cancel), "I05h5 Tony can decline initial pass (0 marks) (Q5)")
	await host.process_frame
	host.check(tony.basketball_marks == 2 and b.basketball_marks == 1 and c.basketball_marks == 1 and d.basketball_marks == 1 and e.basketball_marks == 0,
		"I05h5 Tony retains 2 marks, active participants gained 1 opening mark, sealed E got 0 (Q5b)")
	# Now it's B's forced pass (no cancel button!). Trigger real countdown timeout -> B passes all 1 to C!
	var b_snap = bridge.snapshot(1)
	host.check(not b_snap.controls.any(func(ctrl): return ctrl.text == "取消"),
		"I05h5 forced pass prompt has no cancel button (Q5)")
	host.check(game._countdown_on_timeout.is_valid(), "I05h5 forced pass starts real base countdown")
	game._countdown_on_timeout.call()
	await host.process_frame
	host.check(b.basketball_marks == 0 and c.basketball_marks == 2
		and b.steve_basketball_marks == 1 and c.steve_basketball_marks == 0,
		"I05h5 timeout on forced pass passes ALL marks to a random legal target (C) (Q5)")
	# C passes all 2 to D, then D passes all 3 back to C!
	var c_pick_d = controls.token(bridge, 2, d.player_name)
	host.check(not c_pick_d.is_empty() and bridge.submit(2, c_pick_d), "I05h5 C passes all 2 marks to D")
	await host.process_frame
	var d_pick_c = controls.token(bridge, 3, c.player_name)
	host.check(not d_pick_c.is_empty() and bridge.submit(3, d_pick_c), "I05h5 D passes all 3 marks to C")
	for _f in 6: await host.process_frame
	host.check(match_out == [1], "I05h5 full passing match completes cleanly")
	host.check(tony.basketball_marks == 2 and tony.playing_basketball,
		"I05h6 Tony retains remaining marks and playing state after match (Q6)")
	host.check(b.basketball_marks == 0 and c.basketball_marks == 0 and d.basketball_marks == 0
		and not b.playing_basketball and not c.playing_basketball and not d.playing_basketball,
		"I05h6 all participants cleared of playing_basketball and marks")
	host.check(b.hp == b_hp and d.hp == d_hp and c.hp == c_hp - 3,
		"I05h6 0-mark B/D take 0 damage while 3-mark C takes 3 damage from Tony")
	host.check(b.steve_basketball_marks == 1 and b.has_playing_basketball_status(),
		"UB-Q60 mandatory passing and final cleanup retain Steve's mark and playing state")
	bridge.queue_free()
	await fixture.dispose(host, game)

func _launch_match(game, owner: Player, out: Array):
	out.append(await game._perform_basketball_match(owner))

func check_partial_pass_two_player_and_invalid_interrupt(host, fixture):
	# 1. Partial initial pass (1 of 3) in a 2-player game: sole opponent has no legal pass target -> stays on opponent!
	var saved = [GameManager.selected_players, GameManager.selected_mode, GameManager.selected_general, GameManager.random_general, GameManager.random_identity]
	GameManager.selected_players = 2
	GameManager.selected_mode = GameModes.FREE_FOR_ALL
	GameManager.selected_general = "稻草人"
	GameManager.random_general = false
	GameManager.random_identity = false
	var game = load("res://Scenes/Game.tscn").instantiate()
	game.auto_start = false
	host.root.add_child(game)
	game.start_game()
	game._halt_countdown()
	game.lan_enabled = true
	game._sacrifice_actor_override = func(_p, _t, _a): return false
	var tony: Player = game.players[0]
	var opp: Player = game.players[1]
	_set_tony(tony)
	tony.gain_basketball_marks(1, true)
	opp.playing_basketball = true
	game.turn_manager.current_player_idx = 0
	game.turn_manager.play_actor_idx = 0
	game.turn_manager.current_phase = TurnManager.Phase.PLAY
	var bridge = LanGameBridge.new()
	host.root.add_child(bridge)
	bridge.game = game
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
	var opp_hp = opp.hp
	var out: Array = []
	_launch_match(game, tony, out)
	await host.process_frame
	var pick_opp = controls.token(bridge, 0, opp.player_name)
	host.check(not pick_opp.is_empty() and bridge.submit(0, pick_opp), "I05h5 2-player match lets Tony pick sole opponent")
	await host.process_frame
	# Default is max (3); decrement twice to pass only 1 mark (keeps 2 on Tony).
	host.check(bridge.submit(0, controls.token(bridge, 0, "减少")), "I05h5 Tony decrements initial pass from 3 to 2")
	await host.process_frame
	host.check(bridge.submit(0, controls.token(bridge, 0, "减少")), "I05h5 Tony decrements initial pass from 2 to 1")
	await host.process_frame
	host.check(bridge.submit(0, controls.token(bridge, 0, "确认交球")), "I05h5 Tony confirms partial pass of 1 mark (Q5)")
	for _f in 6: await host.process_frame
	# Tony had 1 + 2 = 3, passed 1 -> retains 2. Opp got +1 opening + 1 from Tony = 2, no target -> stays -> takes 2 damage!
	host.check(out == [1] and tony.basketball_marks == 2 and tony.playing_basketball
		and opp.hp == opp_hp - 2 and opp.basketball_marks == 0 and not opp.playing_basketball,
		"I05h5 2-player partial pass retains Tony's 2 marks and deals 2 damage to stuck opponent (Q5/Q6)")
	bridge.queue_free()
	game._game_over = true
	game.queue_free()
	for _f in 3: await host.process_frame
	GameManager.selected_players = saved[0]; GameManager.selected_mode = saved[1]
	GameManager.selected_general = saved[2]; GameManager.random_general = saved[3]; GameManager.random_identity = saved[4]

	# 2. Technical invalidation during forced pass prompt -> CHOICE_INVALID without dealing damage.
	var g2 = fixture.fixture(host, 0)
	var t2: Player = g2.players[0]
	var b2: Player = g2.players[1]
	var c2: Player = g2.players[2]
	_set_tony(t2)
	b2.playing_basketball = true
	c2.playing_basketball = true
	g2.players[3].philipp_sealed = true
	g2.players[4].philipp_sealed = true
	var b2_hp = b2.hp
	var c2_hp = c2.hp
	var b2_bridge = LanGameBridge.new()
	host.root.add_child(b2_bridge)
	b2_bridge.game = g2
	var out2: Array = []
	_launch_match(g2, t2, out2)
	await host.process_frame
	b2_bridge.submit(0, controls.token(b2_bridge, 0, "取消"))
	await host.process_frame
	# Now B2 is at forced pass prompt -> invalidate by changing phase!
	g2.turn_manager.current_phase = TurnManager.Phase.END
	for _f in 5: await host.process_frame
	host.check(out2 == [GameManager.CHOICE_INVALID] and b2.hp == b2_hp and c2.hp == c2_hp and g2._tony_skill_pending.is_empty(),
		"I05h5 forced pass returns CHOICE_INVALID cleanly on phase invalidation without dealing damage")
	b2_bridge.queue_free()
	await fixture.dispose(host, g2)

func check_peter_opt_out_and_snapshot_source_death(host, fixture):
	# Case A: Tony survives -> Peter's opt-out preserves Peter's original 2 marks, playing_basketball, and HP!
	var game_a = fixture.fixture(host, 1)
	game_a.lan_enabled = false
	var tony_a: Player = game_a.players[1]
	var peter_a: Player = game_a.players[2]
	var c_a: Player = game_a.players[3]
	var d_a: Player = game_a.players[4]
	var e_a: Player = game_a.players[0]
	_set_tony(tony_a)
	peter_a.general_name = "彼得·伊茨·朗·欧弗·约尔·欧耳·麦·彼茨尼兹"
	peter_a.capture_game_start_state()
	peter_a.gain_basketball_marks(2, true)
	c_a.playing_basketball = true
	d_a.playing_basketball = true
	e_a.philipp_sealed = true
	game_a._peter_ignore_override = func(_t, _aud, effect, _v):
		return 1 if effect == "basketball_match" else 0
	var peter_a_hp = peter_a.hp
	host.check(await game_a._perform_basketball_match(tony_a) == 1,
		"I05h6b match with Peter opt-out finishes cleanly while Tony survives")
	host.check(peter_a.hp == peter_a_hp and peter_a.basketball_marks == 2 and peter_a.playing_basketball,
		"I05h6b Peter opt-out skips opening +1, passing, clearing, and damage (keeps 2 marks + playing_basketball)")
	await fixture.dispose(host, game_a)

	# Case B: C kills Tony via Thorns mid-match -> D still takes snapshotted damage (TIME-04) and Tony death clears Peter's marks (Q2b)!
	var game = fixture.fixture(host, 1)
	var tony: Player = game.players[1]
	var peter: Player = game.players[2]
	var c: Player = game.players[3]
	var d: Player = game.players[4]
	var e: Player = game.players[0]
	game.lan_enabled = false
	_set_tony(tony)
	peter.general_name = "彼得·伊茨·朗·欧弗·约尔·欧耳·麦·彼茨尼兹"
	peter.capture_game_start_state()
	peter.gain_basketball_marks(2, true)
	c.playing_basketball = true
	d.playing_basketball = true
	e.philipp_sealed = true
	game._peter_ignore_override = func(_t, _aud, effect, _v):
		return 1 if effect == "basketball_match" else 0
	tony.hp = 1
	c.equip_card_to_slot("armor", CardBase.create(CardData.CardSubType.THORN_ARMOR))
	c.equip_mount(CardData.CardSubType.MOUNT_PLUS)
	d.equip_mount(CardData.CardSubType.MOUNT_PLUS)
	game._ai_response_override = func(_view, kind, _options):
		if kind == "thorn_armor": return 0
		return -1
	game._rps_override = func(p): return GameManager.RPS_PAPER if p == c else GameManager.RPS_ROCK
	var orig_hp_d = d.hp
	var peter_hp = peter.hp
	host.check(await game._perform_basketball_match(tony) == 1,
		"I05h6 match with mid-match Tony death finishes cleanly")
	host.check(tony.is_dead() and peter.hp == peter_hp and peter.basketball_marks == 0 and not peter.playing_basketball,
		"I05h6 Thorns kills Tony during C's damage and Tony final death clears Peter's retained marks (Q2b)")
	host.check(d.hp < orig_hp_d and d.basketball_marks == 0 and not d.playing_basketball,
		"I05h6 remaining participant D still takes snapshotted damage even after Tony died mid-match (TIME-04)")
	await fixture.dispose(host, game)

func check_ai_policy_and_hidden_identity_privacy(host, fixture):
	var game = fixture.fixture(host, 1)
	game.lan_enabled = false
	var tony: Player = game.players[1]
	_set_tony(tony)
	game.game_mode = GameModes.CLASSIC
	game.players[0].identity = "主公"; game.players[0].identity_revealed = true
	game.players[1].identity = "反贼"; game.players[1].identity_revealed = false
	game.players[2].identity = "忠臣"; game.players[2].identity_revealed = false
	game.players[3].identity = "反贼"; game.players[3].identity_revealed = false
	game.players[4].identity = "内奸"; game.players[4].identity_revealed = false
	tony.hand.append(null)
	tony.hand.append(null)
	var obs1 = game._ai_observation(tony)
	var acts1 = game._ai_tony_actions(tony, obs1)
	host.check(acts1.any(func(a): return a.skill == "tony_gain"), "I05h5 Tony AI proposes tony_gain when hand > 1 and targets not playing")

	# Swap hidden identities of seat 2 and seat 3 -> public observation and AI choice MUST be identical!
	tony.gain_basketball_marks(1, true)
	var obs_before = game._ai_observation(tony)
	var give_before = game._ai_tony_actions(tony, obs_before)
	game.players[2].identity = "反贼"
	game.players[3].identity = "忠臣"
	var obs_after = game._ai_observation(tony)
	var give_after = game._ai_tony_actions(tony, obs_after)
	host.check(give_before == give_after and not give_before.is_empty(),
		"I05h5 Tony AI never peeks at hidden identities (permutation invariant)")

	# When Lord (public ally for Loyal Tony) is the ONLY participant, Tony AI chooses pass 0 in initial pass!
	game.players[1].identity = "忠臣"
	var ally_decision = TonyPolicy.choose_match_initial_pass(game._ai_observation(tony), [0], 2)
	host.check(ally_decision.amount == 0 and ally_decision.index == -1,
		"I05h5 Tony AI passes 0 marks when only public ally is present")

	# Real _ai_play_candidates -> _execute_ai_action execution for Tony (tony_gain -> tony_give) and Fire Dragon (basketball_strike).
	tony.basketball_marks = 0
	tony.playing_basketball = false
	var gain_cands = game._ai_play_candidates(game._ai_observation(tony)).filter(func(a): return a.get("skill", "") == "tony_gain")
	host.check(not gain_cands.is_empty(), "I05h5 _ai_play_candidates offers tony_gain")
	if not gain_cands.is_empty():
		await game._execute_ai_action(gain_cands[0])
	host.check(tony.basketball_marks == 1 and tony.playing_basketball,
		"I05h5 _execute_ai_action executes tony_gain cleanly")
	var give_cands = game._ai_play_candidates(game._ai_observation(tony)).filter(func(a): return a.get("skill", "") == "tony_give")
	host.check(not give_cands.is_empty(), "I05h5 _ai_play_candidates offers tony_give")
	if not give_cands.is_empty():
		await game._execute_ai_action(give_cands[0])
	host.check(tony.basketball_marks == 0 and game.players.any(func(p): return p != tony and p.basketball_marks == 1 and p.playing_basketball),
		"I05h5 _execute_ai_action executes tony_give cleanly")
	var dragon = FireDragonState.create_body()
	game.add_child(dragon)
	var d_id = game.unit_registry.register(UnitRegistry.Kind.FIRE_DRAGON, dragon, game.players[2])
	game.fire_dragon_state.attach(d_id)
	dragon.gain_basketball_marks(1, true)
	game.turn_manager.current_player_idx = 2
	game.turn_manager.current_unit_id = d_id
	game.turn_manager.play_actor_idx = 2
	game.turn_manager.play_actor_unit_id = d_id
	game.turn_manager.current_phase = TurnManager.Phase.PLAY
	var dragon_acts = game._ai_play_candidates(game._ai_observation(dragon)).filter(func(a): return a.get("skill", "") == "basketball_strike")
	host.check(not dragon_acts.is_empty(),
		"I05h5 Fire Dragon AI proposes basketball_strike during its own PLAY phase")
	if not dragon_acts.is_empty():
		await game._execute_ai_action(dragon_acts[0])
		host.check(dragon.basketball_marks == 0, "I05h5 Fire Dragon AI executes basketball_strike cleanly")
	await fixture.dispose(host, game)

func _make_bruce_kneelable(bruce: Player):
	bruce.general_name = "布鲁斯·萨维奇"
	bruce.max_hp = 5
	bruce.hp = 4
	bruce.hand.clear()
	bruce.determined_cards.clear()
	bruce.kneeling = false
	bruce.kneel_used = false
	bruce.capture_game_start_state()
	bruce.hp = 4

func _trigger_bruce_kneel_via_bridge(host, bridge: LanGameBridge, controls, bruce_seat: int) -> bool:
	var kneel_tok = str(bridge.snapshot(bruce_seat).get("kneel", ""))
	if kneel_tok.is_empty() or not bridge.submit(bruce_seat, kneel_tok):
		return false
	await host.process_frame
	var cfm = controls.token(bridge, bruce_seat, "发动")
	if cfm.is_empty() or not bridge.submit(bruce_seat, cfm):
		return false
	for _f in 3: await host.process_frame
	return true

func check_kneel_mid_pass_and_sole_peter_opt_out(host, fixture):
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()

	# 1A. Forced pass prompt open for B with [Bruce, D]: Bruce activates Kneel via LanGameBridge ->
	# Bruce is removed from refreshed target list, cannot receive marks on confirm, and D receives B's marks.
	var game = fixture.fixture(host, 0)
	var tony: Player = game.players[0]
	var b: Player = game.players[1]
	var bruce: Player = game.players[2]
	var d: Player = game.players[3]
	var e: Player = game.players[4]
	_set_tony(tony)
	_make_bruce_kneelable(bruce)
	e.philipp_sealed = true
	# Give B a -1 mount so B can reach BOTH Bruce (dist 1) and D (dist 2 -> 1).
	b.equip_mount(CardData.CardSubType.MOUNT_MINUS)
	for p in [b, bruce, d]:
		p.playing_basketball = true
	var bridge = LanGameBridge.new()
	host.root.add_child(bridge)
	bridge.game = game
	var out: Array = []
	_launch_match(game, tony, out)
	await host.process_frame
	# Tony declines initial pass (keeps 2 marks).
	bridge.submit(0, controls.token(bridge, 0, "取消"))
	await host.process_frame
	# Now B's forced pass prompt is open with [Bruce, D].
	var before_names = bridge.snapshot(1).controls.map(func(c): return c.text)
	host.check(before_names.has(bruce.player_name) and before_names.has(d.player_name),
		"I05h-R1 forced pass prompt initially offers both Bruce and D")
	# Bruce activates Kneel via LanGameBridge while B's forced pass prompt is open!
	host.check(await _trigger_bruce_kneel_via_bridge(host, bridge, controls, 2) and bruce.kneeling,
		"I05h-R1 Bruce activates Kneel via LanGameBridge mid-prompt")
	# B's prompt must have refreshed without Bruce!
	var after_names = bridge.snapshot(1).controls.map(func(c): return c.text)
	host.check(not after_names.has(bruce.player_name) and after_names.has(d.player_name),
		"I05h-R1 kneeling Bruce is removed from refreshed forced pass target list")
	var pick_d = controls.token(bridge, 1, d.player_name)
	host.check(not pick_d.is_empty() and bridge.submit(1, pick_d), "I05h-R1 B confirms passing to remaining legal target D")
	await host.process_frame
	# Bruce is kneeling so Bruce does not pass; D has no non-kneeling pure-dist<=1 target -> stays on D!
	for _f in 6: await host.process_frame
	host.check(out == [1] and b.basketball_marks == 0 and bruce.hp == 3 and d.hp == 3,
		"I05h-R1 Bruce receives 0 passed marks (takes only opening 1), D receives B's 1 + opening 1 = 2 damage")
	bridge.queue_free()
	await fixture.dispose(host, game)

	# 1B. Forced pass prompt open for B where Bruce is the ONLY legal target:
	# Bruce kneels mid-prompt via LanGameBridge -> stale prompt closes, Bruce gets 0 passed marks, B keeps own mark!
	var g1b = fixture.fixture(host, 0)
	var tony1b: Player = g1b.players[0]
	var b1b: Player = g1b.players[1]
	var bruce1b: Player = g1b.players[2]
	var d1b: Player = g1b.players[3]
	var e1b: Player = g1b.players[4]
	_set_tony(tony1b)
	_make_bruce_kneelable(bruce1b)
	e1b.philipp_sealed = true
	for p in [b1b, bruce1b, d1b]:
		p.playing_basketball = true
	var br1b = LanGameBridge.new()
	host.root.add_child(br1b)
	br1b.game = g1b
	var out1b: Array = []
	_launch_match(g1b, tony1b, out1b)
	await host.process_frame
	br1b.submit(0, controls.token(br1b, 0, "取消"))
	await host.process_frame
	var b1b_hp = b1b.hp
	var d1b_hp = d1b.hp
	host.check(await _trigger_bruce_kneel_via_bridge(host, br1b, controls, 2) and bruce1b.kneeling,
		"I05h-R1 sole-target Bruce activates Kneel mid-prompt")
	for _f in 6: await host.process_frame
	host.check(out1b == [1] and b1b.hp == b1b_hp - 1 and bruce1b.hp == 3 and d1b.hp == d1b_hp - 1,
		"I05h-R1 when sole target Bruce kneels mid-prompt, B's mark stays on B and Bruce never receives it")
	br1b.queue_free()
	await fixture.dispose(host, g1b)

	# 1C. Forced pass timeout re-validation: Bruce becomes kneeling and countdown expires on the same frame!
	var g1c = fixture.fixture(host, 0)
	var tony1c: Player = g1c.players[0]
	var b1c: Player = g1c.players[1]
	var bruce1c: Player = g1c.players[2]
	var d1c: Player = g1c.players[3]
	var e1c: Player = g1c.players[4]
	_set_tony(tony1c)
	_make_bruce_kneelable(bruce1c)
	e1c.philipp_sealed = true
	b1c.equip_mount(CardData.CardSubType.MOUNT_MINUS)
	for p in [b1c, bruce1c, d1c]:
		p.playing_basketball = true
	var br1c = LanGameBridge.new()
	host.root.add_child(br1c)
	br1c.game = g1c
	var out1c: Array = []
	_launch_match(g1c, tony1c, out1c)
	await host.process_frame
	br1c.submit(0, controls.token(br1c, 0, "取消"))
	await host.process_frame
	var b1c_hp = b1c.hp
	var d1c_hp = d1c.hp
	# Bruce kneels AND timeout fires immediately on the same tick!
	bruce1c.kneeling = true
	g1c._step_remaining = 0.0
	if g1c._countdown_on_timeout.is_valid():
		g1c._countdown_on_timeout.call()
	for _f in 6: await host.process_frame
	host.check(out1c == [1] and b1c.hp == b1c_hp and bruce1c.hp == 3 and d1c.hp == d1c_hp - 2,
		"I05h-R1 timeout re-validates eligibility: kneeling Bruce never receives marks, timeout passes to D")
	br1c.queue_free()
	await fixture.dispose(host, g1c)

	# 1D. Tony initial pass prompt open with [Bruce, D]: Bruce activates Kneel via LanGameBridge ->
	# Tony's initial pass prompt refreshes without Bruce!
	var g1d = fixture.fixture(host, 0)
	var tony1d: Player = g1d.players[0]
	var bruce1d: Player = g1d.players[1]
	var d1d: Player = g1d.players[2]
	_set_tony(tony1d)
	_make_bruce_kneelable(bruce1d)
	bruce1d.playing_basketball = true
	d1d.playing_basketball = true
	g1d.players[3].philipp_sealed = true
	g1d.players[4].philipp_sealed = true
	var br1d = LanGameBridge.new()
	host.root.add_child(br1d)
	br1d.game = g1d
	var out1d: Array = []
	_launch_match(g1d, tony1d, out1d)
	await host.process_frame
	var d1d_hp = d1d.hp
	host.check(await _trigger_bruce_kneel_via_bridge(host, br1d, controls, 1) and bruce1d.kneeling,
		"I05h-R1 Bruce activates Kneel during Tony's initial pass prompt")
	var tony_after = br1d.snapshot(0).controls.map(func(c): return c.text)
	host.check(not tony_after.has(bruce1d.player_name) and tony_after.has(d1d.player_name),
		"I05h-R1 kneeling Bruce is removed from Tony's refreshed initial pass target list")
	br1d.submit(0, controls.token(br1d, 0, d1d.player_name))
	await host.process_frame
	br1d.submit(0, controls.token(br1d, 0, "确认交球"))
	for _f in 6: await host.process_frame
	host.check(out1d == [1] and bruce1d.hp == 3 and d1d.hp == d1d_hp - 3,
		"I05h-R1 Tony passes 2 marks to D only (3 dmg to D), kneeling Bruce receives 0 passed marks")
	br1d.queue_free()
	await fixture.dispose(host, g1d)

	# 2. Sole-participant Peter opt-out (2-player game, NO _peter_ignore_override, real LanGameBridge prompt!).
	var saved = [GameManager.selected_players, GameManager.selected_mode, GameManager.selected_general, GameManager.random_general, GameManager.random_identity]
	GameManager.selected_players = 2
	GameManager.selected_mode = GameModes.FREE_FOR_ALL
	GameManager.selected_general = "稻草人"
	GameManager.random_general = false
	GameManager.random_identity = false
	var g2 = load("res://Scenes/Game.tscn").instantiate()
	g2.auto_start = false
	host.root.add_child(g2)
	g2.start_game()
	g2._halt_countdown()
	g2.lan_enabled = true
	g2._sacrifice_actor_override = func(_p, _t, _a): return false
	var tony2: Player = g2.players[0]
	var peter2: Player = g2.players[1]
	_set_tony(tony2)
	peter2.general_name = "彼得·伊茨·朗·欧弗·约尔·欧耳·麦·彼茨尼兹"
	peter2.max_hp = 3
	peter2.hp = 3
	peter2.capture_game_start_state()
	peter2.gain_basketball_marks(2, true)
	g2.turn_manager.current_player_idx = 0
	g2.turn_manager.play_actor_idx = 0
	g2.turn_manager.current_phase = TurnManager.Phase.PLAY
	host.check(g2._basketball_match_participants(tony2) == [peter2] and g2._can_use_basketball_match(tony2),
		"I05h-R2 Tony can start Basketball Match when Peter is the sole other participant")
	var br2 = LanGameBridge.new()
	host.root.add_child(br2)
	br2.game = g2
	var out2: Array = []
	_launch_match(g2, tony2, out2)
	await host.process_frame
	var ignore_tok = controls.token(br2, 1, "免除此效果")
	host.check(not ignore_tok.is_empty() and br2.submit(1, ignore_tok),
		"I05h-R2 sole-participant Peter receives real GuanWoPiShi opt-out prompt and confirms exit (Q6b)")
	for _f in 6: await host.process_frame
	host.check(out2 == [1] and peter2.hp == 3 and peter2.basketball_marks == 2 and peter2.playing_basketball
		and tony2.basketball_marks == 2 and tony2.playing_basketball
		and tony2.tony_match_round == g2.turn_manager.rounds.round_id,
		"I05h-R2 sole-participant Peter opt-out skips opening +1/passing/clearing/damage while Tony keeps +2 marks")
	br2.queue_free()
	g2._game_over = true
	g2.queue_free()
	for _f in 3: await host.process_frame
	GameManager.selected_players = saved[0]; GameManager.selected_mode = saved[1]
	GameManager.selected_general = saved[2]; GameManager.random_general = saved[3]; GameManager.random_identity = saved[4]
