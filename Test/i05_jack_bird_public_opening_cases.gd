extends RefCounted

const JACK_BIRD = "杰克·伯德"

func run(t):
	t.check(GeneralData.get_available_random_generals().size() == 29
		and GeneralData.get_available_random_generals().count(JACK_BIRD) == 1
		and LanSession.GENERALS.count(JACK_BIRD) == 1
		and not GeneralData.METADATA_ONLY_GENERALS.has(JACK_BIRD)
		and GeneralData.METADATA_ONLY_GENERALS.size() == 2
		and GeneralData.get_implementation_status(JACK_BIRD) == "prototype"
		and GeneralData.get_max_hp(JACK_BIRD) == 4
		and GeneralData.get_gender(JACK_BIRD) == "male"
		and GeneralData.get_handbook_section(JACK_BIRD) == "6.20"
		and GeneralData.get_skills(JACK_BIRD).size() == 4
		and LanSession.PROTOCOL == "campus-lan-32",
		"I05q random and lobby rosters expose one 4-HP Jack Bird on protocol 30")
	var saved = [GameManager.selected_players, GameManager.selected_mode, GameManager.selected_general, GameManager.random_general, GameManager.random_identity, MainMenu.random_mode]
	MainMenu.random_mode = false
	var menu = load("res://Scenes/MainMenu.tscn").instantiate()
	menu.set_script(load("res://Test/leo_menu_observer.gd"))
	t.root.add_child(menu)
	await t.process_frame
	for spec in [[2, GameModes.FREE_FOR_ALL], [5, GameModes.CLASSIC], [10, GameModes.AMBITIOUS]]:
		menu._start_test_game(spec[0], spec[1])
		for frame in 3: await t.process_frame
		var buttons = menu.get_node("Center/Box/Page").get_children().filter(func(node): return node is Button and not node.is_queued_for_deletion() and JACK_BIRD in node.text)
		t.check(buttons.size() == 1 and "体力 4" in buttons[0].text
			and ["【大家都怕我】", "【数学课代表】", "【数学计算】", "【血之计算】"].all(func(sk): return sk in buttons[0].text),
			"I05q main menu lists Jack Bird, 4 HP, and four implemented skills")
		if buttons.size() == 1:
			buttons[0].pressed.emit()
			t.check(menu.launches.back() == [spec[0], spec[1], JACK_BIRD, false, false],
				"I05q native menu selects Jack Bird in each mode")
	menu.queue_free()
	await t.process_frame
	for spec in [[2, GameModes.FREE_FOR_ALL], [5, GameModes.CLASSIC], [6, GameModes.AMBITIOUS]]:
		GameManager.selected_players = spec[0]; GameManager.selected_mode = spec[1]
		GameManager.selected_general = JACK_BIRD; GameManager.random_general = false; GameManager.random_identity = false
		var game = load("res://Scenes/Game.tscn").instantiate()
		game.auto_start = false
		t.root.add_child(game)
		game.start_game()
		game._halt_countdown()
		var hero: Player = game.players[0]
		t.check(hero.general_name == JACK_BIRD and hero.gender == "male" and hero.hp == (4 if spec[1] == GameModes.FREE_FOR_ALL else 5),
			"I05q real native initialization uses base 4 HP, lord bonus and male gender")
		t.check(hero.jack_bird_fear_enabled and hero.jack_bird_math_rep_enabled
			and hero.jack_bird_calc_enabled and hero.jack_bird_blood_enabled
			and hero.has_jack_bird_fear() and hero.has_jack_bird_math_rep()
			and hero.has_jack_bird_calc() and hero.has_jack_bird_blood()
			and hero.available_mount_slots().size() == 5,
			"I05q real native initialization enables all four Jack Bird skills and 5th mount slot")
		t.check(game.players.slice(1).all(func(p): return not p.jack_bird_fear_enabled and not p.jack_bird_math_rep_enabled and not p.jack_bird_calc_enabled and not p.jack_bird_blood_enabled and p.available_mount_slots().size() == 4),
			"I05q other generals never inherit Jack Bird capabilities or 5th mount slot")
		var mcard = CardBase.create(CardData.CardSubType.MOUNT_PLUS)
		hero.equip_card_to_slot("mount_5", mcard)
		var attach = CardBase.create(CardData.CardSubType.STRIKE)
		mcard.add_math_enchant("加法", [attach])
		hero.jack_bird_sqrt2_active = true
		var obs_a = game._ai_observation(hero)
		var row0: Dictionary = obs_a.get("players", [{}])[0]
		t.check(row0.get("jack_bird_sqrt2", false) == true
			and row0.get("mount_enchants", {}).get("mount_5", []) == ["加法"],
			"I05q PlayerObservation exposes jack_bird_sqrt2 and mount_enchants")
		var obs_b = obs_a.duplicate(true)
		for row in obs_b.get("players", []):
			if int(row.get("seat", -1)) != hero.seat_index:
				row["hidden_hand"] = [CardData.CardSubType.PEACH]
				row["hidden_identity"] = "内奸"
		var calc_opts = [{"slot": "mount_5", "type": "除法", "cost": 1, "mount_count": 1}, {"slot": "mount_5", "type": "乘方", "cost": 1, "mount_count": 1}]
		var blood_opts = [{"slot": "mount_5", "missing": ["减法", "乘法", "除法", "乘方", "开方"]}]
		t.check(JackBirdPolicy.should_hijack_damage(obs_a, 1, 1, 1) == JackBirdPolicy.should_hijack_damage(obs_b, 1, 1, 1)
			and JackBirdPolicy.should_decline_card_target(obs_a, CardData.CardSubType.STRIKE, true) == JackBirdPolicy.should_decline_card_target(obs_b, CardData.CardSubType.STRIKE, true)
			and JackBirdPolicy.choose_math_calc(obs_a, calc_opts) == JackBirdPolicy.choose_math_calc(obs_b, calc_opts)
			and JackBirdPolicy.choose_blood_calc(obs_a, blood_opts) == JackBirdPolicy.choose_blood_calc(obs_b, blood_opts)
			and JackBirdPolicy.choose_dismantle_enchants(obs_a, ["加法", "乘法", "乘方"]) == JackBirdPolicy.choose_dismantle_enchants(obs_b, ["加法", "乘法", "乘方"]),
			"I05q JackBirdPolicy depends strictly on public observations")
		var popup := PlayerDetailPopup.create(t.root, hero, 0, hero)
		var skill_btns := popup._skills_container.get_children().filter(func(n): return n is Button).map(func(b): return b.text)
		var status_texts := popup._status_container.get_children().filter(func(n): return n is Label).map(func(l): return l.text)
		var equip_texts := popup._equip_container.get_children().filter(func(n): return n is Button).map(func(b): return b.text)
		t.check(skill_btns.any(func(s): return "【数学计算】" in s)
			and skill_btns.any(func(s): return "【血之计算】" in s)
			and status_texts.any(func(s): return "+√2" in s)
			and equip_texts.any(func(s): return "坐骑5" in s and "加法" in s),
			"I05q PlayerDetailPopup renders skill buttons, +√2 status, mount_5 and enchantments")
		popup.free()
		if spec[0] == 2:
			game.lan_enabled = true
			hero.determined_cards.assign([CardBase.create(CardData.CardSubType.STRIKE), CardBase.create(CardData.CardSubType.DODGE)])
			game.turn_manager.current_player_idx = 0
			game.turn_manager.play_actor_idx = 0
			game.turn_manager.current_phase = TurnManager.Phase.PLAY
			game._set_input_player(hero)
			var bridge := LanGameBridge.new()
			t.root.add_child(bridge)
			bridge.game = game
			var snap := bridge.snapshot(0)
			t.check(snap.controls.any(func(c): return c.text == "数学计算")
				and snap.controls.any(func(c): return c.text == "血之计算"),
				"I05q LanGameBridge exposes both math calculation actions during Play")
			var room = load("res://Scenes/LanRoom.tscn").instantiate()
			t.root.add_child(room)
			room._state_changed(snap)
			var board_text: String = room._board.get_child(0).text
			t.check("数学课代表：+√2" in board_text and "坐骑5：加法" in board_text,
				"I05q LanRoom board renders +√2 status and mount_5 enchantments")
			room.session.close()
			room.queue_free()
			bridge.game = null
			bridge.queue_free()
		game._game_over = true
		game.queue_free()
		for frame in 3: await t.process_frame
	GameManager.selected_players = saved[0]; GameManager.selected_mode = saved[1]; GameManager.selected_general = saved[2]
	GameManager.random_general = saved[3]; GameManager.random_identity = saved[4]; MainMenu.random_mode = saved[5]
