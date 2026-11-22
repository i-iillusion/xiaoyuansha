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
	await check_gain_give_and_sage(fixture)
	await check_seal_and_death_cleanup(fixture)
	await check_remote_gain_and_give(fixture)
	await load("res://Test/i05_tony_strike_cases.gd").new().run(self, fixture)
	await load("res://Test/i05_tony_match_cases.gd").new().run(self, fixture)
	await load("res://Test/i05_tony_public_opening_cases.gd").new().run(self)
	print("RESULT: %d asserts, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func set_tony(owner: Player):
	owner.general_name = "托尼·巴斯基得博"
	owner.tony_basketball_enabled = true
	owner.tony_match_enabled = true
	owner.max_hp = 4
	owner.hp = 4
	owner.capture_game_start_state()

func check_gain_give_and_sage(fixture):
	var game = fixture.fixture(self, 1)
	var tony: Player = game.players[1]
	var b: Player = game.players[2]
	var c: Player = game.players[3]
	check(not tony.tony_basketball_enabled and not tony.tony_match_enabled,
		"I05h2 Tony server capabilities default false")
	set_tony(tony)
	var actions: Array[CardActionEvent] = []
	game.card_action_committed.connect(func(ev): actions.append(ev))
	var tm: TurnManager = game.turn_manager
	# Multiple independent gain & give in a real granted PLAY phase (I05h-Q1 & I04-Q1a).
	tm.current_player_idx = 0
	tm.current_phase = TurnManager.Phase.START
	var granted = tm.begin_standalone_play(1)
	check(not granted.is_empty(), "I05h2 starts a granted play stage for Tony")
	var concrete = CardBase.create(CardData.CardSubType.PEACH)
	tony.hand.append(null)
	tony.determined_cards.append(concrete)
	check(await game._activate_tony_gain_basketball(tony) == 1, "I05h2 first discard gains 1 basketball mark")
	check(tony.basketball_marks == 1 and tony.playing_basketball,
		"I05h2 Tony enters playing_basketball as soon as he gains a mark (Q3)")
	check(await game._activate_tony_gain_basketball(tony) == 1, "I05h2 second independent discard in same phase gains another mark (Q1)")
	check(tony.basketball_marks == 2 and tony.hand_size() == 0 and actions.is_empty(),
		"I05h2 discard fees create no CardActionEvent USE facts")
	# Give 0 is rejected (Q1: at least 1).
	check(await game._activate_tony_give_basketball(tony, b, 0) == 0 and b.basketball_marks == 0 and not b.playing_basketball,
		"I05h2 giving 0 marks is rejected (Q1)")
	check(await game._activate_tony_give_basketball(tony, b, 3) == 0 and b.basketball_marks == 0,
		"I05h2 giving more marks than owned is rejected")
	check(await game._activate_tony_give_basketball(tony, b, 1) == 1 and tony.basketball_marks == 1 and b.basketball_marks == 1 and b.playing_basketball,
		"I05h2 first give transfers 1 mark and sets recipient playing_basketball")
	check(await game._activate_tony_give_basketball(tony, c, 1) == 1 and tony.basketball_marks == 0 and c.basketball_marks == 1 and c.playing_basketball,
		"I05h2 second independent give in same phase works (Q1)")
	tm.complete_standalone_phase(granted)

	# Observation exposure.
	var view = PlayerObservation.capture(game.players, tony, tm.current_phase, tm.get_context_revision())
	check(view.players[2].get("basketball_marks", 0) == 1 and view.players[2].get("playing_basketball", false),
		"I05h2 PlayerObservation exposes basketball_marks and playing_basketball")
	check(view.players[1].get("playing_basketball", false) and not view.players[1].has("basketball_marks"),
		"I05h2 PlayerObservation omits zero basketball_marks while keeping playing_basketball")

	# Sage restoration clears marks & status on the restored general only (Q2 / RESET-01).
	b.restore_game_start_state()
	check(b.basketball_marks == 0 and not b.playing_basketball and c.basketball_marks == 1 and c.playing_basketball,
		"I05h2 non-Tony Sage restoration clears only that character's marks and playing_basketball (Q2)")
	tony.tony_match_round = 2
	tony.basketball_marks = 3
	tony.restore_game_start_state()
	check(tony.basketball_marks == 0 and not tony.playing_basketball and tony.tony_match_round == -1 and c.basketball_marks == 1,
		"I05h2 Tony Sage restoration clears own state without clearing others")
	await fixture.dispose(self, game)

func check_seal_and_death_cleanup(fixture):
	var game = fixture.fixture(self, 0)
	var philipp: Player = game.players[0]
	var tony: Player = game.players[1]
	var b: Player = game.players[2]
	philipp.general_name = "菲利普·霓虹"
	philipp.philipp_lantern_enabled = true
	philipp.max_hp = 12
	philipp.hp = 12
	philipp.capture_game_start_state()
	set_tony(tony)
	b.gain_basketball_marks(2, true)
	# Also register an active Fire Dragon holding marks.
	var dragon = FireDragonState.create_body()
	game.add_child(dragon)
	var unit_id = game.unit_registry.register(UnitRegistry.Kind.FIRE_DRAGON, dragon, b)
	game.fire_dragon_state.attach(unit_id)
	check(not unit_id.is_empty(), "I05h2 registers Fire Dragon for seal/death cleanup check")
	dragon.gain_basketball_marks(1, true)
	var urows = UnitObservation.capture(game.unit_registry, b)
	check(UnitObservation.valid(urows, game.players.size(), b.seat_index)
		and urows[0].get("basketball_marks", 0) == 1 and urows[0].get("playing_basketball", false),
		"I05h2 UnitObservation exposes and validates Fire Dragon basketball marks and status")

	# Seal Tony with Philipp's Lantern -> clears playing_basketball on others, keeps their marks, blocks basketball strike (Q2b).
	game.turn_manager.current_player_idx = 0
	game.turn_manager.play_actor_idx = 0
	game.turn_manager.current_phase = TurnManager.Phase.PLAY
	var bridge = LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
	var lantern_res: Array = []
	_launch_lantern(game, philipp, lantern_res)
	await process_frame
	var pick_tony = controls.token(bridge, 0, tony.player_name)
	check(not pick_tony.is_empty() and bridge.submit(0, pick_tony), "I05h2 Philipp selects Tony for Nine Gates Lantern")
	for _i in 4: await process_frame
	check(lantern_res == [1] and tony.philipp_sealed, "I05h2 Philipp seals Tony")
	check(not b.playing_basketball and b.basketball_marks == 2 and not dragon.playing_basketball and dragon.basketball_marks == 1,
		"I05h2 sealing Tony clears playing_basketball on others and Fire Dragon while retaining marks (Q2b)")
	game.turn_manager.current_player_idx = 2
	game.turn_manager.play_actor_idx = 2
	game.turn_manager.current_phase = TurnManager.Phase.PLAY
	check(not game._can_use_basketball_strike(b), "I05h2 others cannot use basketball strike while Tony is sealed (Q2b)")
	# Expire seal -> retained marks become usable again!
	game.turn_manager.turn_id += 1
	game._expire_philipp_seals(philipp, false)
	check(not tony.philipp_sealed and game._can_use_basketball_strike(b),
		"I05h2 retained marks become usable again after Tony's seal expires (Q2b)")

	# Final death of Tony clears BOTH playing_basketball and basketball_marks on all others (Q2b).
	b.playing_basketball = true
	dragon.playing_basketball = true
	tony.hp = 0
	await game._handle_death(tony, philipp)
	check(tony.is_dead() and b.basketball_marks == 0 and not b.playing_basketball
		and dragon.basketball_marks == 0 and not dragon.playing_basketball,
		"I05h2 Tony final death clears both marks and playing_basketball on all others and Fire Dragon (Q2b)")
	check(not game._can_use_basketball_strike(b), "I05h2 basketball strike remains unusable after Tony dies")
	bridge.queue_free()
	await fixture.dispose(self, game)

func _launch_lantern(game, owner: Player, out: Array):
	out.append(await game._perform_philipp_lantern(owner))

func _launch_gain(game, owner: Player, out: Array):
	out.append(await game._activate_tony_gain_basketball(owner))

func _launch_give(game, owner: Player, out: Array):
	out.append(await game._activate_tony_give_basketball(owner))

func check_remote_gain_and_give(fixture):
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
	for mode in ["confirm", "decline", "stale"]:
		var game = fixture.fixture(self, 1)
		var tony: Player = game.players[1]
		set_tony(tony)
		var card = CardBase.create(CardData.CardSubType.DODGE)
		tony.determined_cards.append(card)
		game._hand_discard_override = Callable()
		var bridge = LanGameBridge.new()
		root.add_child(bridge)
		bridge.game = game
		var out: Array = []
		_launch_gain(game, tony, out)
		await process_frame
		var sel = controls.token(bridge, 1, "1 · 闪")
		check(not sel.is_empty() and not bridge.submit(0, sel) and tony.determined_cards.has(card),
			"I05h2 off-host gain rejects wrong seat (%s)" % mode)
		if mode == "confirm":
			bridge.submit(1, sel)
			var confirm = controls.token(bridge, 1, "确认弃牌")
			check(not confirm.is_empty() and bridge.submit(1, confirm), "I05h2 remote confirms basketball discard")
		elif mode == "decline":
			bridge.submit(1, controls.token(bridge, 1, "取消发动"))
		else:
			game.turn_manager.current_phase = TurnManager.Phase.END
			check(not bridge.submit(1, sel), "I05h2 stale discard token rejected after phase change")
		for _f in 4: await process_frame
		var paid = mode == "confirm"
		check(tony.basketball_marks == int(paid) and tony.playing_basketball == paid
			and game.deck._discard.count(card) == int(paid) and game._tony_skill_pending.is_empty(),
			"I05h2 remote gain mode=%s settles cleanly" % mode)
		bridge.queue_free()
		await fixture.dispose(self, game)

	# Remote give via opaque tokens (target + stepper + confirm + wrong-seat reject).
	var game = fixture.fixture(self, 1)
	var tony: Player = game.players[1]
	var target: Player = game.players[2]
	set_tony(tony)
	tony.gain_basketball_marks(3, true)
	var bridge = LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	var snap = bridge.snapshot(1)
	var has_skill = snap.controls.any(func(c): return c.text == "篮球" and not c.disabled)
	check(has_skill, "I05h2 LanGameBridge exposes opaque 篮球 skill token to Tony")
	var out: Array = []
	_launch_give(game, tony, out)
	await process_frame
	var pick = controls.token(bridge, 1, target.player_name)
	check(not pick.is_empty() and not bridge.submit(0, pick) and bridge.submit(1, pick),
		"I05h2 remote give selects target and rejects wrong seat")
	await process_frame
	var inc = controls.token(bridge, 1, "增加")
	check(not inc.is_empty() and bridge.submit(1, inc), "I05h2 remote stepper increments count to 2")
	await process_frame
	var confirm = controls.token(bridge, 1, "确认交球")
	check(not confirm.is_empty() and bridge.submit(1, confirm), "I05h2 remote confirms giving 2 basketball marks")
	for _f in 4: await process_frame
	check(out == [1] and tony.basketball_marks == 1 and target.basketball_marks == 2 and target.playing_basketball,
		"I05h2 remote give transfers exact selected count and sets playing_basketball")
	bridge.queue_free()
	await fixture.dispose(self, game)
