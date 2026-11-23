extends RefCounted

const NATHANIEL = "纳撒尼尔·艾尔可霍"

func run(t):
	t.check(GeneralData.get_available_random_generals().count(NATHANIEL) == 1 and LanSession.GENERALS.count(NATHANIEL) == 1 and not GeneralData.METADATA_ONLY_GENERALS.has(NATHANIEL) and LanSession.PROTOCOL == "campus-lan-24", "I05i the random and lobby rosters expose one Nathaniel on protocol 22")
	var saved = [GameManager.selected_players,GameManager.selected_mode,GameManager.selected_general,GameManager.random_general,GameManager.random_identity,MainMenu.random_mode]
	MainMenu.random_mode = false
	var menu = load("res://Scenes/MainMenu.tscn").instantiate()
	menu.set_script(load("res://Test/leo_menu_observer.gd"))
	t.root.add_child(menu)
	await t.process_frame
	for spec in [[2,GameModes.FREE_FOR_ALL],[5,GameModes.CLASSIC],[10,GameModes.AMBITIOUS]]:
		menu._start_test_game(spec[0],spec[1])
		for frame in 3: await t.process_frame
		var buttons = menu.get_node("Center/Box/Page").get_children().filter(func(node): return node is Button and not node.is_queued_for_deletion() and NATHANIEL in node.text)
		t.check(buttons.size()==1 and GeneralData.get_skills(NATHANIEL).size()==6,"I05i main menu lists Nathaniel and six skills")
		if buttons.size() == 1:
			var scroll: ScrollContainer = menu.get_node("Center")
			scroll.ensure_control_visible(buttons[0])
			await t.process_frame
			t.check(buttons[0].get_global_rect().intersects(scroll.get_global_rect()),
				"I05i Nathaniel scrolls into the actual native clickable viewport")
			buttons[0].pressed.emit()
			t.check(menu.launches.back()==[spec[0],spec[1],NATHANIEL,false,false],"I05i native menu selects Nathaniel in each mode")
	menu.queue_free()
	await t.process_frame
	for spec in [[2,GameModes.FREE_FOR_ALL],[5,GameModes.CLASSIC],[6,GameModes.AMBITIOUS]]:
		GameManager.selected_players=spec[0]; GameManager.selected_mode=spec[1]
		GameManager.selected_general=NATHANIEL; GameManager.random_general=false; GameManager.random_identity=false
		var game = load("res://Scenes/Game.tscn").instantiate()
		game.auto_start=false
		t.root.add_child(game)
		game.start_game()
		game._halt_countdown()
		var hero = game.players[0]
		t.check(hero.general_name==NATHANIEL and hero.gender=="male" and hero.hp==(8 if spec[1]==GameModes.FREE_FOR_ALL else 9),"I05i real native initialization uses base HP, lord bonus and male gender")
		t.check(hero.has_nathaniel_skills() and not hero.nathaniel_slim,"I05i real native initialization enables the initial form")
		t.check(game.players.slice(1).all(func(p): return not p.nathaniel_enabled),"I05i other generals never inherit Nathaniel capabilities")
		game._game_over=true
		game.queue_free()
		for frame in 3: await t.process_frame
	GameManager.selected_players=saved[0]; GameManager.selected_mode=saved[1]; GameManager.selected_general=saved[2]
	GameManager.random_general=saved[3]; GameManager.random_identity=saved[4]; MainMenu.random_mode=saved[5]
