extends RefCounted

const CHRISTINE = "克莉丝汀·艾"

func run(t):
	t.check(GeneralData.get_available_random_generals().size() == 29
		and GeneralData.get_available_random_generals().count(CHRISTINE) == 1
		and LanSession.GENERALS.count(CHRISTINE) == 1
		and not GeneralData.METADATA_ONLY_GENERALS.has(CHRISTINE)
		and GeneralData.get_implementation_status(CHRISTINE) == "prototype"
		and GeneralData.get_max_hp(CHRISTINE) == 3
		and GeneralData.get_gender(CHRISTINE) == "female"
		and GeneralData.get_handbook_section(CHRISTINE) == "6.14"
		and LanSession.PROTOCOL == "campus-lan-32",
		"I05k-5 random and lobby rosters expose one female 3-HP Christine on protocol 23")
	var saved = [GameManager.selected_players, GameManager.selected_mode, GameManager.selected_general, GameManager.random_general, GameManager.random_identity, MainMenu.random_mode]
	MainMenu.random_mode = false
	var menu = load("res://Scenes/MainMenu.tscn").instantiate()
	menu.set_script(load("res://Test/leo_menu_observer.gd"))
	t.root.add_child(menu)
	await t.process_frame
	for spec in [[2, GameModes.FREE_FOR_ALL], [5, GameModes.CLASSIC], [10, GameModes.AMBITIOUS]]:
		menu._start_test_game(spec[0], spec[1])
		for frame in 3: await t.process_frame
		var buttons = menu.get_node("Center/Box/Page").get_children().filter(func(node): return node is Button and not node.is_queued_for_deletion() and CHRISTINE in node.text)
		t.check(buttons.size() == 1 and GeneralData.get_skills(CHRISTINE).size() == 2,
			"I05k-5 main menu lists Christine and two implemented skills")
		if buttons.size() == 1:
			buttons[0].pressed.emit()
			t.check(menu.launches.back() == [spec[0], spec[1], CHRISTINE, false, false],
				"I05k-5 native menu selects Christine in each mode")
	menu.queue_free()
	await t.process_frame
	for spec in [[2, GameModes.FREE_FOR_ALL], [5, GameModes.CLASSIC], [6, GameModes.AMBITIOUS]]:
		GameManager.selected_players = spec[0]; GameManager.selected_mode = spec[1]
		GameManager.selected_general = CHRISTINE; GameManager.random_general = false; GameManager.random_identity = false
		var game = load("res://Scenes/Game.tscn").instantiate()
		game.auto_start = false
		t.root.add_child(game)
		game.start_game()
		game._halt_countdown()
		var hero = game.players[0]
		t.check(hero.general_name == CHRISTINE and hero.gender == "female" and hero.hp == (3 if spec[1] == GameModes.FREE_FOR_ALL else 4),
			"I05k-5 real native initialization uses base 3 HP, lord bonus and female gender")
		t.check(hero.has_christine_yourong() and hero.has_christine_ei(),
			"I05k-5 real native initialization enables both Christine skills")
		t.check(game.players.slice(1).all(func(p): return not p.christine_yourong_enabled and not p.christine_ei_enabled),
			"I05k-5 other generals never inherit Christine capabilities")
		game._game_over = true
		game.queue_free()
		for frame in 3: await t.process_frame
	GameManager.selected_players = saved[0]; GameManager.selected_mode = saved[1]; GameManager.selected_general = saved[2]
	GameManager.random_general = saved[3]; GameManager.random_identity = saved[4]; MainMenu.random_mode = saved[5]
