extends RefCounted

const STEVE = "史蒂夫·UB"

func run(t):
	t.check(GeneralData.get_available_random_generals().size() == 29
		and GeneralData.get_available_random_generals().count(STEVE) == 1
		and LanSession.GENERALS.count(STEVE) == 1
		and not GeneralData.METADATA_ONLY_GENERALS.has(STEVE)
		and GeneralData.METADATA_ONLY_GENERALS.size() == 3
		and GeneralData.get_implementation_status(STEVE) == "prototype"
		and GeneralData.get_max_hp(STEVE) == 4
		and GeneralData.get_gender(STEVE) == "male"
		and GeneralData.get_handbook_section(STEVE) == "6.15"
		and GeneralData.get_skills(STEVE).size() == 2
		and LanSession.PROTOCOL == "campus-lan-32",
		"I05o random and lobby rosters expose one 4-HP Steve UB on protocol 30")
	var saved = [GameManager.selected_players, GameManager.selected_mode, GameManager.selected_general, GameManager.random_general, GameManager.random_identity, MainMenu.random_mode]
	MainMenu.random_mode = false
	var menu = load("res://Scenes/MainMenu.tscn").instantiate()
	menu.set_script(load("res://Test/leo_menu_observer.gd"))
	t.root.add_child(menu)
	await t.process_frame
	for spec in [[2, GameModes.FREE_FOR_ALL], [5, GameModes.CLASSIC], [10, GameModes.AMBITIOUS]]:
		menu._start_test_game(spec[0], spec[1])
		for frame in 3: await t.process_frame
		var buttons = menu.get_node("Center/Box/Page").get_children().filter(func(node): return node is Button and not node.is_queued_for_deletion() and STEVE in node.text)
		t.check(buttons.size() == 1 and GeneralData.get_skills(STEVE).size() == 2,
			"I05o main menu lists Steve UB and two implemented skills")
		if buttons.size() == 1:
			buttons[0].pressed.emit()
			t.check(menu.launches.back() == [spec[0], spec[1], STEVE, false, false],
				"I05o native menu selects Steve UB in each mode")
	menu.queue_free()
	await t.process_frame
	for spec in [[2, GameModes.FREE_FOR_ALL], [5, GameModes.CLASSIC], [6, GameModes.AMBITIOUS]]:
		GameManager.selected_players = spec[0]; GameManager.selected_mode = spec[1]
		GameManager.selected_general = STEVE; GameManager.random_general = false; GameManager.random_identity = false
		var game = load("res://Scenes/Game.tscn").instantiate()
		game.auto_start = false
		t.root.add_child(game)
		game.start_game()
		game._halt_countdown()
		var hero = game.players[0]
		t.check(hero.general_name == STEVE and hero.gender == "male" and hero.hp == (4 if spec[1] == GameModes.FREE_FOR_ALL else 5),
			"I05o real native initialization uses base 4 HP, lord bonus and male gender")
		t.check(hero.steve_learning_enabled and hero.has_steve_learning(),
			"I05o real native initialization enables Steve learning")
		t.check(game.players.slice(1).all(func(p): return not p.steve_learning_enabled and not p.has_steve_learning()),
			"I05o other generals never inherit Steve learning capability")
		var obs_a = game._ai_observation(hero)
		var obs_b = obs_a.duplicate(true)
		for row in obs_b.get("players", []):
			if int(row.get("seat", -1)) != hero.seat_index:
				row["hidden_hand"] = [CardData.CardSubType.PEACH]
				row["hidden_identity"] = "内奸"
		var cands: Array[int] = [1]
		var slots: Array[String] = ["mount_1", "mount_2", "mount_3", "mount_4"]
		t.check(SteveUbPolicy.should_review_card(obs_a, CardData.CardSubType.WINE, hero.seat_index, -1, false)
				== SteveUbPolicy.should_review_card(obs_b, CardData.CardSubType.WINE, hero.seat_index, -1, false)
			and SteveUbPolicy.should_review_card(obs_a, CardData.CardSubType.MOUNT_MINUS, hero.seat_index, -1, true)
				== SteveUbPolicy.should_review_card(obs_b, CardData.CardSubType.MOUNT_MINUS, hero.seat_index, -1, true)
			and SteveUbPolicy.choose_review_target(obs_a, CardData.CardSubType.STRIKE, cands)
				== SteveUbPolicy.choose_review_target(obs_b, CardData.CardSubType.STRIKE, cands)
			and SteveUbPolicy.choose_review_mount_slot(obs_a, slots)
				== SteveUbPolicy.choose_review_mount_slot(obs_b, slots)
			and SteveUbPolicy.choose_sally_damage_order(obs_a, 1)
				== SteveUbPolicy.choose_sally_damage_order(obs_b, 1),
			"I05o SteveUbPolicy depends strictly on public observations")
		game._game_over = true
		game.queue_free()
		for frame in 3: await t.process_frame
	GameManager.selected_players = saved[0]; GameManager.selected_mode = saved[1]; GameManager.selected_general = saved[2]
	GameManager.random_general = saved[3]; GameManager.random_identity = saved[4]; MainMenu.random_mode = saved[5]
