extends RefCounted

func run(host, fixture):
	await check_unlimited_extra_virtual_strike(host, fixture)
	await check_sacrifice_actual_victim_and_prevented(host, fixture)
	await check_fangtian_mountain_and_fire_dragon(host, fixture)
	await check_interactions_with_sally_heinrich_philipp(host, fixture)
	await check_fangtian_lan_and_bruce_qinglong_philipp(host, fixture)

func _set_tony(owner: Player):
	owner.general_name = "托尼·巴斯基得博"
	owner.tony_basketball_enabled = true
	owner.tony_match_enabled = true
	owner.max_hp = 4
	owner.hp = 4
	owner.capture_game_start_state()

func check_unlimited_extra_virtual_strike(host, fixture):
	var game = fixture.fixture(host, 1)
	var tony: Player = game.players[0]
	var b: Player = game.players[1]
	var far: Player = game.players[3]
	_set_tony(tony)
	# Put +1 mounts on far so ordinary distance is > 1, and exhaust B's ordinary strike limit.
	far.equip_mount(CardData.CardSubType.MOUNT_PLUS)
	far.equip_mount(CardData.CardSubType.MOUNT_PLUS)
	b.gain_basketball_marks(2, true)
	b.hand.clear() # 0 hand cards!
	b.wine_stacks = 1
	game.turn_manager.use_strike()
	host.check(not game.turn_manager.can_play_strike(b.strike_limit()),
		"I05h3 ordinary strike quota already exhausted")
	host.check(game._can_use_basketball_strike(b) and game._get_basketball_strike_targets(b).has(far),
		"I05h3 basketball strike ignores distance and works at 0 hand after ordinary strike used")
	var actions: Array[CardActionEvent] = []
	game.card_action_committed.connect(func(ev): actions.append(ev))
	var hp_before = far.hp
	var res = await game._perform_basketball_strike(b, [far])
	host.check(res == 1 and b.basketball_marks == 1 and b.wine_stacks == 0
		and far.hp == hp_before - 2 and far.basketball_marks == 1 and far.playing_basketball,
		"I05h3 basketball strike consumes 1 mark, eats wine (+1), deals damage, and grants victim 1 mark + playing_basketball")
	host.check(actions.size() == 1 and actions[0].is_virtual and not actions[0].from_hand and actions[0].settlement_completed,
		"I05h3 basketball strike records and completes one virtual non-hand STRIKE event")
	# Hitting Tony himself also grants Tony a mark and playing_basketball.
	tony.playing_basketball = false
	tony.basketball_marks = 0
	var tony_hp = tony.hp
	host.check(await game._perform_basketball_strike(b, [tony]) == 1
		and tony.hp == tony_hp - 1 and tony.basketball_marks == 1 and tony.playing_basketball,
		"I05h3 hitting Tony himself grants Tony 1 mark and playing_basketball")
	await fixture.dispose(host, game)

func check_sacrifice_actual_victim_and_prevented(host, fixture):
	var game = fixture.fixture(host, 1)
	var tony: Player = game.players[0]
	var b: Player = game.players[1]
	var c: Player = game.players[2]
	var d: Player = game.players[3]
	b.general_name = "稻草人"; b.sally_jiegui_enabled = false
	_set_tony(tony)
	b.gain_basketball_marks(2, true)
	# D has a hand card and uses Sacrifice to protect C!
	d.hand.append(null)
	game._sacrifice_actor_override = func(p, _t, _a): return p == d
	var c_hp = c.hp
	var d_hp = d.hp
	host.check(await game._perform_basketball_strike(b, [c]) == 1, "I05h3 basketball strike with Sacrifice resolves")
	host.check(c.hp == c_hp and c.basketball_marks == 0 and not c.playing_basketball
		and d.hp == d_hp - 1 and d.basketball_marks == 1 and d.playing_basketball,
		"I05h3 Sacrifice transfers damage: actual victim D gains mark and playing_basketball, C does not (Q3)")

	# Prevented damage (Baihua Skirt at 1 HP) grants NO mark and NO playing_basketball.
	game._sacrifice_actor_override = func(_p, _t, _a): return false
	c.hp = 1
	c.equip_card_to_slot("armor", CardBase.create(CardData.CardSubType.BAIHUA_SKIRT))
	host.check(await game._perform_basketball_strike(b, [c]) == 1
		and c.hp == 1 and c.basketball_marks == 0 and not c.playing_basketball,
		"I05h3 prevented basketball strike damage grants no mark or playing_basketball")
	await fixture.dispose(host, game)

func check_fangtian_mountain_and_fire_dragon(host, fixture):
	var game = fixture.fixture(host, 1)
	var tony: Player = game.players[0]
	var b: Player = game.players[1]
	var c: Player = game.players[2]
	var d: Player = game.players[3]
	b.general_name = "稻草人"; b.sally_jiegui_enabled = false
	_set_tony(tony)
	b.gain_basketball_marks(3, true)
	b.equip_card_to_slot("weapon", CardBase.create(CardData.CardSubType.FANGTIAN_HALBERD))
	# Initialize mountain_space before placing mountains!
	game._ensure_mountain_space()
	var mountain = Player.new()
	mountain.player_name = "山甲"
	mountain.identity = ""
	mountain.seat_index = -1
	mountain.max_hp = 5
	mountain.hp = 5
	mountain.gender = "none"
	game.add_child(mountain)
	var m_id = game.unit_registry.register(UnitRegistry.Kind.MOUNTAIN, mountain, tony)
	game.mountain_space.place(m_id, 0, 1, game._mountain_live_seats())

	var dragon = FireDragonState.create_body()
	game.add_child(dragon)
	var d_id = game.unit_registry.register(UnitRegistry.Kind.FIRE_DRAGON, dragon, c)
	game.fire_dragon_state.attach(d_id)
	var reveal_b: Array[Player] = [b]
	game.fire_dragon_state.record_use(d_id, 1, reveal_b) # Revealed to B.

	# Multi-target with Fangtian: hit C, Mountain, and Fire Dragon at once!
	var c_hp = c.hp
	var m_hp = mountain.hp
	var dr_hp = dragon.hp
	host.check(await game._perform_basketball_strike(b, [c, mountain, dragon]) == 1,
		"I05h3 Fangtian multi-target basketball strike hits player, mountain, and revealed Fire Dragon (Q3)")
	host.check(c.hp == c_hp - 1 and c.basketball_marks == 1 and c.playing_basketball,
		"I05h3 Fangtian basketball strike grants mark and playing_basketball to damaged player C")
	host.check(mountain.hp == m_hp - 1 and mountain.basketball_marks == 0 and not mountain.playing_basketball,
		"I05h3 Mountain can be struck but gains NO basketball mark or playing_basketball (Q3)")
	host.check(dragon.hp == dr_hp - 1 and dragon.basketball_marks == 1 and dragon.playing_basketball,
		"I05h3 Fire Dragon gains 1 basketball mark and playing_basketball when damaged (Q3)")

	# Fire Dragon can discard its own basketball mark during its own PLAY phase via LanGameBridge button!
	game.turn_manager.current_player_idx = c.seat_index
	game.turn_manager.current_unit_id = d_id
	game.turn_manager.play_actor_idx = c.seat_index
	game.turn_manager.play_actor_unit_id = d_id
	game.turn_manager.current_phase = TurnManager.Phase.PLAY
	game._set_input_player(dragon)
	game._play_btn.visible = true
	game._sync_all_ui()
	host.check(game._can_use_basketball_strike(dragon), "I05h3 Fire Dragon can use basketball strike during its PLAY phase (Q3)")
	var bridge = LanGameBridge.new()
	host.root.add_child(bridge)
	bridge.game = game
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
	var strike_btn = controls.token(bridge, c.seat_index, "篮球杀")
	host.check(not strike_btn.is_empty() and bridge.submit(c.seat_index, strike_btn),
		"I05h3 Fire Dragon's human controller sees and clicks opaque 篮球杀 button")
	await host.process_frame
	var pick_d = controls.token(bridge, c.seat_index, d.player_name)
	var d_hp = d.hp
	host.check(not pick_d.is_empty() and bridge.submit(c.seat_index, pick_d),
		"I05h3 Fire Dragon's controller picks target D for basketball strike")
	for _f in 6: await host.process_frame
	host.check(dragon.basketball_marks == 0 and d.hp == d_hp - 1 and d.basketball_marks == 1 and d.playing_basketball,
		"I05h3 Fire Dragon basketball strike via LAN bridge deals damage and grants victim mark + playing_basketball")
	bridge.queue_free()

	# Two-mountain partition STILL blocks unlimited-range basketball strike!
	var mountain2 = Player.new()
	mountain2.player_name = "山乙"
	mountain2.identity = ""
	mountain2.seat_index = -1
	mountain2.max_hp = 5
	mountain2.hp = 5
	mountain2.gender = "none"
	game.add_child(mountain2)
	var m2_id = game.unit_registry.register(UnitRegistry.Kind.MOUNTAIN, mountain2, tony)
	game.mountain_space.place(m2_id, 2, 3, game._mountain_live_seats())
	# Now {1, 2} are separated from {3, 0}.
	game.turn_manager.current_player_idx = 1
	game.turn_manager.current_unit_id = ""
	game.turn_manager.play_actor_idx = 1
	game.turn_manager.play_actor_unit_id = ""
	host.check(not game._get_basketball_strike_targets(b).has(d) and game._get_basketball_strike_targets(b).has(c),
		"I05h3 two-mountain partition still blocks unlimited-range basketball strike across regions")
	await fixture.dispose(host, game)

func check_interactions_with_sally_heinrich_philipp(host, fixture):
	var game = fixture.fixture(host, 1)
	game.lan_enabled = false
	var tony: Player = game.players[0]
	var heinrich: Player = game.players[1]
	var sally: Player = game.players[2]
	_set_tony(tony)
	# Heinrich counts virtual basketball strike toward Meme counter (I05f-3-Q7).
	heinrich.general_name = "海因里希·迷因"
	heinrich.sally_jiegui_enabled = false
	heinrich.heinrich_meme_enabled = true
	heinrich.capture_game_start_state()
	heinrich.heinrich_meme_counter.record(game.turn_manager.turn_id, CardData.CardSubType.STRIKE)
	heinrich.heinrich_meme_counter.record(game.turn_manager.turn_id, CardData.CardSubType.STRIKE)
	heinrich.gain_basketball_marks(1, true)
	# Sally under off-turn smoking HP protection: damage commits (HP unchanged) -> still gains basketball mark (SA-Q7 + I05h-Q3)!
	sally.general_name = "萨利·赛克斯"
	sally.sally_smoking_enabled = true
	sally.capture_game_start_state()
	sally.sally_smoke_active = true
	game._ai_response_override = func(_view, kind, _options):
		if kind == "heinrich_meme": return -1
		return -1
	var sally_hp = sally.hp
	host.check(await game._perform_basketball_strike(heinrich, [sally]) == 1,
		"I05h3 Heinrich basketball strike against smoking-protected Sally resolves")
	host.check(sally.hp == sally_hp and sally.basketball_marks == 1 and sally.playing_basketball,
		"I05h3 smoking-protected Sally keeps HP but committed damage still grants basketball mark + playing_basketball")
	host.check(heinrich.heinrich_meme_counter.count(CardData.CardSubType.STRIKE) == 3,
		"I05h3 Heinrich meme counter recorded the virtual basketball strike")
	await fixture.dispose(host, game)

func _launch_strike(game, actor: Player, out: Array):
	out.append(await game._perform_basketball_strike(actor))

func check_fangtian_lan_and_bruce_qinglong_philipp(host, fixture):
	# 1. Fangtian Halberd multi-target selection through LanGameBridge toggle buttons + 确认篮球杀.
	var game = fixture.fixture(host, 1)
	var tony: Player = game.players[0]
	var b: Player = game.players[1]
	var c: Player = game.players[2]
	var d: Player = game.players[3]
	b.general_name = "稻草人"; b.sally_jiegui_enabled = false
	_set_tony(tony)
	b.gain_basketball_marks(1, true)
	b.equip_card_to_slot("weapon", CardBase.create(CardData.CardSubType.FANGTIAN_HALBERD))
	var bridge = LanGameBridge.new()
	host.root.add_child(bridge)
	bridge.game = game
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
	var out: Array = []
	_launch_strike(game, b, out)
	await host.process_frame
	var pick_c = controls.token(bridge, 1, c.player_name)
	host.check(not pick_c.is_empty() and bridge.submit(1, pick_c), "I05h3 Fangtian LAN toggles target C")
	await host.process_frame
	var pick_d = controls.token(bridge, 1, d.player_name)
	host.check(not pick_d.is_empty() and bridge.submit(1, pick_d), "I05h3 Fangtian LAN toggles target D")
	await host.process_frame
	var confirm = controls.token(bridge, 1, "确认篮球杀")
	var c_hp = c.hp
	var d_hp = d.hp
	host.check(not confirm.is_empty() and bridge.submit(1, confirm), "I05h3 Fangtian LAN confirms multi-target basketball strike")
	for _f in 6: await host.process_frame
	host.check(out == [1] and b.basketball_marks == 0
		and c.hp == c_hp - 1 and c.basketball_marks == 1 and c.playing_basketball
		and d.hp == d_hp - 1 and d.basketball_marks == 1 and d.playing_basketball,
		"I05h3 Fangtian LAN multi-target basketball strike damages and marks both C and D")
	bridge.queue_free()
	await fixture.dispose(host, game)

	# 2. Bruce Rage + Qinglong first-strike draw + Philipp Japanese English on basketball strike.
	var g2 = fixture.fixture(host, 1)
	g2.lan_enabled = false
	var tony2: Player = g2.players[0]
	var bruce: Player = g2.players[1]
	var philipp: Player = g2.players[2]
	var target: Player = g2.players[3]
	_set_tony(tony2)
	bruce.general_name = "布鲁斯·萨维奇"; bruce.sally_jiegui_enabled = false
	bruce.max_hp = 5; bruce.hp = 3 # Lost 2 HP -> Rage adds +2 damage (total 3).
	bruce.capture_game_start_state()
	bruce.hp = 3
	bruce.equip_card_to_slot("weapon", CardBase.create(CardData.CardSubType.QINGLONG_BLADE))
	bruce.gain_basketball_marks(1, true)
	var hand_before = bruce.hand_size()
	var t_hp = target.hp
	host.check(await g2._perform_basketball_strike(bruce, [target]) == 1, "I05h3 Bruce basketball strike resolves")
	host.check(target.hp == t_hp - 3 and bruce.hand_size() == hand_before + 1 and target.basketball_marks == 1,
		"I05h3 basketball strike triggers Bruce Rage (+2) and Qinglong first-strike draw (+1)")
	# Philipp Japanese English makes basketball strike unrespondable even when target holds Dodge.
	philipp.general_name = "菲利普·霓虹"; philipp.philipp_english_enabled = true
	philipp.capture_game_start_state()
	philipp.gain_basketball_marks(1, true)
	g2.turn_manager.current_player_idx = 2
	g2.turn_manager.play_actor_idx = 2
	g2.turn_manager.current_phase = TurnManager.Phase.PLAY
	target.hp = 4
	target.basketball_marks = 0
	target.playing_basketball = false
	target.hand.append(null)
	g2._dodge_override = func(_p): return true
	g2._ai_response_override = func(_view, kind, _options):
		if kind == "philipp_english": return 0
		return -1
	host.check(await g2._perform_basketball_strike(philipp, [target]) == 1, "I05h3 Philipp basketball strike with Japanese English resolves")
	host.check(target.hp == 3 and target.basketball_marks == 1 and target.playing_basketball
		and philipp.philipp_english_round == g2.turn_manager.rounds.round_id,
		"I05h3 Philipp Japanese English makes basketball strike unrespondable and marks target")
	await fixture.dispose(host, g2)
