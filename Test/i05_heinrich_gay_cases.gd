extends RefCounted

func run(t):
	var saved = [GameManager.selected_players, GameManager.selected_mode, GameManager.selected_general, GameManager.random_general, GameManager.random_identity]
	var fixture = load("res://Test/i05_sally_jiegui_cases.gd").new()
	for seat in [0,1]:
		var game = fixture.fixture(t,seat)
		var bill = game.players[seat]
		var heinrich = game.players[2]
		var control = game.players[3]
		bill.general_name = "比尔·盖伊"
		bill.gender = "male"
		bill.hp = 2
		var fee = CardBase.create(CardData.CardSubType.PEACH)
		bill.hand.append(fee)
		heinrich.general_name = "海因里希·迷因"
		heinrich.hp = 2
		control.hp = 2
		var bridge = LanGameBridge.new()
		t.root.add_child(bridge)
		bridge.game = game
		t.check(game._gay_target_valid(bill, heinrich), "I05f-1 metadata alone does not enable immunity")
		heinrich.heinrich_homophobia_enabled = true
		game._on_gay_skill_clicked(bill)
		var view = bridge.snapshot(seat)
		t.check(game._is_gay_targeting and not view.targets.has("2") and view.targets.has("3"), "I05f-1 Bill's real target window hides Heinrich but offers the eligible control: %d" % seat)
		game._on_gay_target_click(heinrich)
		t.check(game._is_gay_targeting and game._choice_prompt_stack.is_empty(), "I05f-1 a direct immune target click cannot open payment")
		game._gay_x_override = func(): return 1
		game._hand_discard_override = func(snapshot, count, _mandatory): return snapshot.defaults(count)
		await game._execute_gay(bill,heinrich)
		t.check(not game._gay_used and bill.hp == 2 and heinrich.hp == 2 and bill.hand == [fee], "I05f-1 direct execution cannot spend or heal an immune target")
		heinrich.heinrich_homophobia_enabled = false
		game._gay_x_override = func():
			heinrich.heinrich_homophobia_enabled = true
			return 1
		await game._execute_gay(bill,heinrich)
		t.check(not game._gay_used and bill.hand == [fee] and heinrich.hp == 2, "I05f-1 target gaining immunity during selection invalidates payment")
		game._gay_x_override = func(): return 1
		t.check(bridge.submit(seat,bridge.snapshot(seat).targets.get("3","")), "I05f-1 legal control uses the real LAN target token")
		for i in 4: await t.process_frame
		t.check(game._gay_used and bill.hp == 3 and control.hp == 3 and bill.hand.is_empty() and game.deck._discard.count(fee) == 1, "I05f-1 legal control still pays once and heals both")
		bridge.game = null
		bridge.queue_free()
		await fixture.dispose(t,game)
	GameManager.selected_players = saved[0]; GameManager.selected_mode = saved[1]
	GameManager.selected_general = saved[2]; GameManager.random_general = saved[3]; GameManager.random_identity = saved[4]
