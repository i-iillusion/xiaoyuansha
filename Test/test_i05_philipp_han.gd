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
	await check_start_and_healing(fixture)
	await check_remote_payment(fixture)
	print("RESULT: %d asserts, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func set_philipp(owner: Player):
	owner.general_name = "菲利普·霓虹"
	owner.philipp_han_enabled = true
	owner.max_hp = 4
	owner.hp = 4
	owner.capture_game_start_state()

func check_start_and_healing(fixture):
	var game = fixture.fixture(self, 1)
	var p: Player = game.players[1]
	set_philipp(p)
	var tm: TurnManager = game.turn_manager
	# Payment within a real granted phase shares that turn id with the donor.
	tm.current_player_idx = 0
	tm.current_phase = TurnManager.Phase.START
	var granted = tm.begin_standalone_play(1)
	check(not granted.is_empty(), "I05g2 starts a granted play stage for Philipp")
	for _cost in 2:
		p.hand.append(null)
		check(await game._activate_philipp_han(p) == 1, "I05g2 each paid card registers one pending Han")
	check(p.hand.is_empty() and p.philipp_han_pending_marks == 2 and p.philipp_han_marks == 0,
		"I05g2 hand payments wait for owner's next start")
	tm.complete_standalone_phase(granted)
	game._collect_philipp_han(p)
	check(p.philipp_han_pending_marks == 2, "I05g2 donor's resumed start pays no Han")
	tm.current_player_idx = 1
	tm.play_actor_idx = 1
	game._collect_philipp_han(p)
	check(p.philipp_han_pending_marks == 2, "I05g2 pending Han cannot settle again in the payment turn")
	tm.turn_id += 1
	tm.skip_full_turn = true
	game._collect_philipp_han(p)
	check(p.philipp_han_pending_marks == 2, "I05g2 a skipped start keeps the pending Han")
	tm.turn_id += 1
	tm.skip_full_turn = false
	await game._do_start(1)
	check(p.philipp_han_marks == 2 and p.philipp_han_pending_marks == 0,
		"I05g2 normal START credits both once")
	tm.current_phase = TurnManager.Phase.START
	game._collect_philipp_han(p)
	check(p.philipp_han_marks == 2, "I05g2 repeated start cannot double credit")
	tm.current_phase = TurnManager.Phase.PLAY
	p.max_hp = 8
	p.hp = 1
	p.philipp_han_marks = 3
	check(not game._spend_philipp_han_for_self(p, 4) and p.hp == 1 and p.philipp_han_marks == 3,
		"I05g2 unaffordable count has no effect")
	check(game._spend_philipp_han_for_self(p, 3) and p.hp == 5 and p.philipp_han_marks == 0,
		"I05g2 three Han recover four after aggregation")
	for sample in [[1, 1, 0], [2, 2, 0], [3, 4, 1], [6, 8, 2]]:
		check(p.philipp_han_healing(sample[0], true) == sample[1] and p.philipp_han_healing(sample[0], false) == sample[2],
			"I05g2 both formulas apply one floor for %d Han" % sample[0])
	p.philipp_han_marks = 1
	p.philipp_han_pending_marks = 1
	p.restore_game_start_state()
	check(p.philipp_han_marks == 0 and p.philipp_han_pending_marks == 0 and p.philipp_han_paid_turn == -1,
		"I05g2 Sage restores settled and pending Han")
	await fixture.dispose(self, game)

func launch_payment(game, owner: Player, answer: Array):
	answer.append(await game._activate_philipp_han(owner))

func check_remote_payment(fixture):
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
	for mode in ["confirm", "decline", "stale"]:
		var game = fixture.fixture(self, 1)
		var owner: Player = game.players[1]
		set_philipp(owner)
		var card = CardBase.create(CardData.CardSubType.PEACH)
		owner.determined_cards.append(card)
		game._hand_discard_override = Callable()
		var bridge = LanGameBridge.new()
		root.add_child(bridge)
		bridge.game = game
		var answer: Array = []
		launch_payment(game, owner, answer)
		await process_frame
		var select = controls.token(bridge, 1, "1 · 桃")
		check(not select.is_empty() and not bridge.submit(0, select) and owner.determined_cards.has(card),
			"I05g2 off-host payment rejects another seat before moving the original")
		if mode == "confirm":
			bridge.submit(1, select)
			var confirm = controls.token(bridge, 1, "确认弃牌")
			check(not confirm.is_empty() and bridge.submit(1, confirm), "I05g2 remote confirms the selected original")
		elif mode == "decline":
			bridge.submit(1, controls.token(bridge, 1, "取消发动"))
		else:
			game.turn_manager.current_phase = TurnManager.Phase.END
			check(not bridge.submit(1, select), "I05g2 window token expires when the play context changes")
		for _frame in 4: await process_frame
		var paid = mode == "confirm"
		check(owner.philipp_han_pending_marks == int(paid) and game.deck._discard.count(card) == int(paid)
			and owner.determined_cards.has(card) == not paid and game._philipp_han_payment.is_empty()
			and answer == [1 if paid else (0 if mode == "decline" else GameManager.CHOICE_INVALID)],
			"I05g2 original and pending amount after remote choice: " + mode)
		bridge.game = null
		bridge.queue_free()
		await fixture.dispose(self, game)
