extends RefCounted

const LUCAS := "卢卡斯·托克"

func run(t):
	var saved = [GameManager.selected_players, GameManager.selected_mode, GameManager.selected_general, GameManager.random_general, GameManager.random_identity, MainMenu.random_mode]
	var pool := GeneralData.get_available_random_generals()
	t.check(pool.size() == 29
		and pool.count(LUCAS) == 1
		and LanSession.GENERALS.count(LUCAS) == 1
		and not GeneralData.METADATA_ONLY_GENERALS.has(LUCAS)
		and GeneralData.METADATA_ONLY_GENERALS.size() == 2
		and GeneralData.get_implementation_status(LUCAS) == "prototype"
		and GeneralData.get_max_hp(LUCAS) == 5
		and GeneralData.get_gender(LUCAS) == "male"
		and GeneralData.get_handbook_section(LUCAS) == "6.11"
		and GeneralData.get_skills(LUCAS).size() == 2
		and LanSession.PROTOCOL == "campus-lan-32",
		"I05p random and lobby rosters expose one 5-HP Lucas Talk on protocol 30")

	MainMenu.random_mode = false
	var menu = load("res://Scenes/MainMenu.tscn").instantiate()
	menu.set_script(load("res://Test/leo_menu_observer.gd"))
	t.root.add_child(menu)
	await t.process_frame
	for spec in [[2, GameModes.FREE_FOR_ALL], [5, GameModes.CLASSIC], [10, GameModes.AMBITIOUS]]:
		menu._start_test_game(spec[0], spec[1])
		for _frame in 3: await t.process_frame
		var buttons = menu.get_node("Center/Box/Page").get_children().filter(func(node):
			return node is Button and not node.is_queued_for_deletion() and LUCAS in node.text)
		t.check(buttons.size() == 1 and "体力 5" in buttons[0].text and "【等一下听我说】" in buttons[0].text and "【不屈】" in buttons[0].text,
			"I05p main menu lists Lucas Talk with 5 HP and two skills")
		if buttons.size() == 1:
			buttons[0].pressed.emit()
			t.check(menu.launches.back() == [spec[0], spec[1], LUCAS, false, false],
				"I05p native menu selects Lucas Talk in each mode")
	menu.queue_free()
	await t.process_frame

	for spec in [[2, GameModes.FREE_FOR_ALL], [5, GameModes.CLASSIC], [6, GameModes.AMBITIOUS]]:
		GameManager.selected_players = spec[0]
		GameManager.selected_mode = spec[1]
		GameManager.selected_general = LUCAS
		GameManager.random_general = false
		GameManager.random_identity = false
		var game: GameManager = load("res://Scenes/Game.tscn").instantiate()
		game.auto_start = false
		t.root.add_child(game)
		game.start_game()
		game._halt_countdown()
		var hero: Player = game.players[0]
		t.check(hero.general_name == LUCAS and hero.gender == "male"
			and hero.hp == (5 if spec[1] == GameModes.FREE_FOR_ALL else 6),
			"I05p real native initialization uses base 5 HP, lord bonus and male gender")
		t.check(hero.lucas_interject_enabled and hero.lucas_buqu_enabled
			and hero.has_lucas_interject() and hero.has_lucas_buqu(),
			"I05p real native initialization enables both Lucas skills")
		t.check(game.players.slice(1).all(func(p): return not p.lucas_interject_enabled and not p.lucas_buqu_enabled),
			"I05p other generals never inherit Lucas capabilities")

		hero.buqu_records[1] = {"amount": 3, "source": null, "element": EffectChain.DamageType.PHYSICAL}
		var obs_a = game._ai_observation(hero)
		var hero_row_a = obs_a.players.filter(func(r): return int(r.get("seat", -1)) == hero.seat_index)[0]
		t.check(int(hero_row_a.get("buqu_pending", 0)) == 3,
			"I05p PlayerObservation exposes buqu_pending only when nonzero")
		var obs_b = obs_a.duplicate(true)
		for row in obs_b.get("players", []):
			if int(row.get("seat", -1)) != hero.seat_index:
				row["hidden_hand"] = [CardData.CardSubType.PEACH]
				row["hidden_identity"] = "内奸"
		var cands := [
			{"sub": CardData.CardSubType.PEACH, "targets": []},
			{"sub": CardData.CardSubType.STRIKE, "targets": [1]},
		]
		t.check(LucasPolicy.choose_interject_action(obs_a, cands) == LucasPolicy.choose_interject_action(obs_b, cands)
			and LucasPolicy.should_interject(obs_a, cands, "摸牌→出牌") == LucasPolicy.should_interject(obs_b, cands, "摸牌→出牌"),
			"I05p LucasPolicy depends strictly on public observations")

		var popup = PlayerDetailPopup.create(t.root, hero)
		await t.process_frame
		var status_texts := popup.get_node("Panel/Content/StatusSection/StatusList").get_children().map(func(n): return n.text if n is Label else "")
		t.check(status_texts.any(func(txt): return "不屈累计伤害：3" in txt),
			"I05p PlayerDetailPopup renders pending buqu damage status")
		popup.queue_free()

		var bridge := LanGameBridge.new()
		t.root.add_child(bridge)
		var roster: Array[Dictionary] = [{"name": "Lucas", "general": LUCAS}, {"name": "Other", "general": "稻草人"}]
		t.check(bridge.start(roster, GameModes.FREE_FOR_ALL, AiActionPacer.Speed.FAST),
			"I05p public LanGameBridge starts Lucas without metadata fixture")
		bridge.game._halt_countdown()
		bridge.game.players[0].buqu_records[1] = {"amount": 2, "source": null, "element": EffectChain.DamageType.PHYSICAL}
		var snap := bridge.snapshot(1)
		t.check(int(snap.players[0].get("buqu_pending", 0)) == 2,
			"I05p LAN snapshot exposes buqu_pending publicly")
		var room = load("res://Scenes/LanRoom.tscn").instantiate()
		t.root.add_child(room)
		room._state_changed(snap)
		t.check(room._board.get_child_count() == 2 and "不屈累计：2" in room._board.get_child(0).text,
			"I05p LanRoom displays buqu_pending on board")
		room.queue_free()
		bridge.queue_free()

		game._game_over = true
		game.queue_free()
		for _frame in 3: await t.process_frame

	GameManager.selected_players = saved[0]
	GameManager.selected_mode = saved[1]
	GameManager.selected_general = saved[2]
	GameManager.random_general = saved[3]
	GameManager.random_identity = saved[4]
	MainMenu.random_mode = saved[5]
