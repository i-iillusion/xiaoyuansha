extends RefCounted

const TIM = "蒂姆·斯哈"

func run(t):
	t.check(GeneralData.get_available_random_generals().size() == 29
		and GeneralData.get_available_random_generals().count(TIM) == 1
		and LanSession.GENERALS.count(TIM) == 1
		and not GeneralData.METADATA_ONLY_GENERALS.has(TIM)
		and GeneralData.METADATA_ONLY_GENERALS.size() == 3
		and GeneralData.get_implementation_status(TIM) == "prototype"
		and GeneralData.get_max_hp(TIM) == 4
		and GeneralData.get_gender(TIM) == "male"
		and GeneralData.get_handbook_section(TIM) == "6.29"
		and GeneralData.get_skills(TIM).size() == 2
		and LanSession.PROTOCOL == "campus-lan-32",
		"I05n random and lobby rosters expose one 4-HP Tim Siha on protocol 26")
	var saved = [GameManager.selected_players, GameManager.selected_mode, GameManager.selected_general, GameManager.random_general, GameManager.random_identity, MainMenu.random_mode]
	MainMenu.random_mode = false
	var menu = load("res://Scenes/MainMenu.tscn").instantiate()
	menu.set_script(load("res://Test/leo_menu_observer.gd"))
	t.root.add_child(menu)
	await t.process_frame
	for spec in [[2, GameModes.FREE_FOR_ALL], [5, GameModes.CLASSIC], [10, GameModes.AMBITIOUS]]:
		menu._start_test_game(spec[0], spec[1])
		for frame in 3: await t.process_frame
		var buttons = menu.get_node("Center/Box/Page").get_children().filter(func(node): return node is Button and not node.is_queued_for_deletion() and TIM in node.text)
		t.check(buttons.size() == 1 and GeneralData.get_skills(TIM).size() == 2,
			"I05n main menu lists Tim Siha and two implemented skills")
		if buttons.size() == 1:
			buttons[0].pressed.emit()
			t.check(menu.launches.back() == [spec[0], spec[1], TIM, false, false],
				"I05n native menu selects Tim Siha in each mode")
	menu.queue_free()
	await t.process_frame
	for spec in [[2, GameModes.FREE_FOR_ALL], [5, GameModes.CLASSIC], [6, GameModes.AMBITIOUS]]:
		GameManager.selected_players = spec[0]; GameManager.selected_mode = spec[1]
		GameManager.selected_general = TIM; GameManager.random_general = false; GameManager.random_identity = false
		var game = load("res://Scenes/Game.tscn").instantiate()
		game.auto_start = false
		t.root.add_child(game)
		game.start_game()
		game._halt_countdown()
		var hero = game.players[0]
		t.check(hero.general_name == TIM and hero.gender == "male" and hero.hp == (4 if spec[1] == GameModes.FREE_FOR_ALL else 5),
			"I05n real native initialization uses base 4 HP, lord bonus and male gender")
		t.check(hero.tim_breath_enabled and hero.tim_penalty_enabled and hero.has_tim_breath() and hero.has_tim_penalty(),
			"I05n real native initialization enables both Tim Siha skills")
		t.check(game.players.slice(1).all(func(p): return not p.tim_breath_enabled and not p.tim_penalty_enabled),
			"I05n other generals never inherit Tim Siha capabilities")
		var obs_a = game._ai_observation(hero)
		var obs_b = obs_a.duplicate(true)
		for row in obs_b.get("players", []):
			if int(row.get("seat", -1)) != hero.seat_index:
				row["hidden_hand"] = [CardData.CardSubType.PEACH]
				row["hidden_identity"] = "内奸"
		var card_opts := [
			{"sub": CardData.CardSubType.STRIKE},
			{"sub": CardData.CardSubType.DUEL},
			{"sub": CardData.CardSubType.DISMANTLE},
		]
		var target_seat := 1
		var cands: Array[int] = [0, 1]
		t.check(TimPolicy.should_use_breath(obs_a, target_seat, "拍片") == TimPolicy.should_use_breath(obs_b, target_seat, "拍片")
			and TimPolicy.choose_breath_reward(obs_a, target_seat, card_opts) == TimPolicy.choose_breath_reward(obs_b, target_seat, card_opts)
			and TimPolicy.choose_penalty_targets(obs_a, cands) == TimPolicy.choose_penalty_targets(obs_b, cands),
			"I05n TimPolicy depends strictly on public observations")
		game._game_over = true
		game.queue_free()
		for frame in 3: await t.process_frame
	GameManager.selected_players = saved[0]; GameManager.selected_mode = saved[1]; GameManager.selected_general = saved[2]
	GameManager.random_general = saved[3]; GameManager.random_identity = saved[4]; MainMenu.random_mode = saved[5]
