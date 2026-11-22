extends RefCounted

const TONY = "托尼·巴斯基得博"

func run(t):
	t.check(GeneralData.get_available_random_generals().size() == 19
		and GeneralData.get_available_random_generals().count(TONY) == 1
		and LanSession.GENERALS.count(TONY) == 1
		and not GeneralData.METADATA_ONLY_GENERALS.has(TONY)
		and GeneralData.get_implementation_status(TONY) == "prototype"
		and GeneralData.get_max_hp(TONY) == 4
		and GeneralData.get_handbook_section(TONY) == "6.24"
		and LanSession.PROTOCOL == "campus-lan-22",
		"I05h-6 random and lobby rosters expose one Tony on protocol 22")
	var saved = [GameManager.selected_players, GameManager.selected_mode, GameManager.selected_general, GameManager.random_general, GameManager.random_identity, MainMenu.random_mode]
	MainMenu.random_mode = false
	var menu = load("res://Scenes/MainMenu.tscn").instantiate()
	menu.set_script(load("res://Test/leo_menu_observer.gd"))
	t.root.add_child(menu)
	await t.process_frame
	for spec in [[2, GameModes.FREE_FOR_ALL], [5, GameModes.CLASSIC], [10, GameModes.AMBITIOUS]]:
		menu._start_test_game(spec[0], spec[1])
		for frame in 3: await t.process_frame
		var buttons = menu.get_node("Center/Box/Page").get_children().filter(func(node): return node is Button and not node.is_queued_for_deletion() and TONY in node.text)
		t.check(buttons.size() == 1 and GeneralData.get_skills(TONY).size() == 2,
			"I05h-6 main menu lists Tony and two implemented skills")
		if buttons.size() == 1:
			buttons[0].pressed.emit()
			t.check(menu.launches.back() == [spec[0], spec[1], TONY, false, false],
				"I05h-6 native menu selects Tony in each mode")
	menu.queue_free()
	await t.process_frame
	for spec in [[2, GameModes.FREE_FOR_ALL], [5, GameModes.CLASSIC], [6, GameModes.AMBITIOUS]]:
		GameManager.selected_players = spec[0]; GameManager.selected_mode = spec[1]
		GameManager.selected_general = TONY; GameManager.random_general = false; GameManager.random_identity = false
		var game = load("res://Scenes/Game.tscn").instantiate()
		game.auto_start = false
		t.root.add_child(game)
		game.start_game()
		game._halt_countdown()
		var hero = game.players[0]
		t.check(hero.general_name == TONY and hero.gender == "male" and hero.hp == (4 if spec[1] == GameModes.FREE_FOR_ALL else 5),
			"I05h-6 real native initialization uses base HP, lord bonus and male gender")
		t.check(hero.has_tony_basketball() and hero.has_tony_match(),
			"I05h-6 real native initialization enables both Tony skills")
		t.check(game.players.slice(1).all(func(p): return not p.tony_basketball_enabled and not p.tony_match_enabled),
			"I05h-6 other generals never inherit Tony capabilities")
		game._game_over = true
		game.queue_free()
		for frame in 3: await t.process_frame
	GameManager.selected_players = saved[0]; GameManager.selected_mode = saved[1]; GameManager.selected_general = saved[2]
	GameManager.random_general = saved[3]; GameManager.random_identity = saved[4]; MainMenu.random_mode = saved[5]
