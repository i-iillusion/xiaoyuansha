extends RefCounted

const TOM = Player.TOM_GENERAL

func run(t: SceneTree) -> void:
	var pool = GeneralData.get_available_random_generals()
	t.check(pool.size() == 30 and pool.count(TOM) == 1 and LanSession.GENERALS.count(TOM) == 1
		and not GeneralData.METADATA_ONLY_GENERALS.has(TOM)
		and GeneralData.METADATA_ONLY_GENERALS.size() == 1
		and GeneralData.get_implementation_status("安迪·沃费尔") == "deferred"
		and LanSession.PROTOCOL == "campus-lan-33", "I05t public random and lobby rosters agree on thirty playable generals")
	t.check(GeneralData.get_max_hp(TOM) == 4 and GeneralData.get_handbook_section(TOM) == "6.22"
		and GeneralData.get_skills(TOM).size() == 3, "I05t public entry carries HP, handbook section, and all three skills")
	var saved = [GameManager.selected_players, GameManager.selected_mode, GameManager.selected_general,
		GameManager.random_general, GameManager.random_identity, MainMenu.random_mode]
	MainMenu.random_mode = false
	var menu = load("res://Scenes/MainMenu.tscn").instantiate()
	menu.set_script(load("res://Test/leo_menu_observer.gd"))
	t.root.add_child(menu)
	await t.process_frame
	for spec in [[2, GameModes.FREE_FOR_ALL], [5, GameModes.CLASSIC], [10, GameModes.AMBITIOUS]]:
		menu._start_test_game(spec[0], spec[1])
		for frame in 3: await t.process_frame
		var buttons = menu.get_node("Center/Box/Page").get_children().filter(func(node):
			return node is Button and not node.is_queued_for_deletion() and TOM in node.text)
		t.check(buttons.size() == 1 and "体力 4" in buttons[0].text, "I05t selectable Tom has 4 base HP in " + spec[1])
		if buttons.size() == 1:
			buttons[0].pressed.emit()
			t.check(menu.launches.back() == [spec[0], spec[1], TOM, false, false], "I05t native selection passes Tom into " + spec[1])
	menu.queue_free()
	await t.process_frame
	for spec in [[2, GameModes.FREE_FOR_ALL], [5, GameModes.CLASSIC], [6, GameModes.AMBITIOUS]]:
		GameManager.selected_players = spec[0]
		GameManager.selected_mode = spec[1]
		GameManager.selected_general = TOM
		GameManager.random_general = false
		GameManager.random_identity = false
		var game = load("res://Scenes/Game.tscn").instantiate()
		game.auto_start = false
		t.root.add_child(game)
		game.start_game()
		game._halt_countdown()
		var hero: Player = game.players[0]
		t.check(hero.general_name == TOM and hero.hp == 4 + hero.identity_max_hp_bonus
			and hero.has_tom_dual_citizen() and hero.has_tom_fanpeng() and not hero.has_tom_pengyu(),
			"I05t native opening uses Tom's natural front-face capabilities and correct HP in " + spec[1])
		t.check(game._ai_observation(hero).players[0].get("tom_form") == "front", "I05t front face is publicly observable")
		hero.facedown = true
		t.check(hero.has_tom_pengyu() and not hero.has_tom_fanpeng()
			and game._ai_observation(hero).players[0].get("tom_form") == "back",
			"I05t public back face exposes the other action and no front-face skill")
		var popup = PlayerDetailPopup.create(t.root, hero, 0, hero)
		t.check(popup._skills_container.get_children().any(func(node):
			return node is Button and "【我是朱芃宇】" in node.text), "I05t native details offer the current face's action")
		popup.free()
		game.queue_free()
		await t.process_frame
	GameManager.selected_players = saved[0]
	GameManager.selected_mode = saved[1]
	GameManager.selected_general = saved[2]
	GameManager.random_general = saved[3]
	GameManager.random_identity = saved[4]
	MainMenu.random_mode = saved[5]
