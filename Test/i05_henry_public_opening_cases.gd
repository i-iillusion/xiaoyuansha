extends RefCounted

const HENRY = "亨利·瑟提"

func run(t):
	t.check(GeneralData.get_available_random_generals().size() == 28
		and GeneralData.get_available_random_generals().count(HENRY) == 1
		and LanSession.GENERALS.count(HENRY) == 1
		and not GeneralData.METADATA_ONLY_GENERALS.has(HENRY)
		and GeneralData.METADATA_ONLY_GENERALS.size() == 3
		and GeneralData.get_implementation_status(HENRY) == "prototype"
		and GeneralData.get_max_hp(HENRY) == 4
		and GeneralData.get_gender(HENRY) == "male"
		and GeneralData.get_handbook_section(HENRY) == "6.27"
		and GeneralData.get_skills(HENRY).size() == 2
		and LanSession.PROTOCOL == "campus-lan-31",
		"I05s random and lobby rosters expose one 4-HP Henry on protocol 31")
	var saved = [GameManager.selected_players, GameManager.selected_mode, GameManager.selected_general, GameManager.random_general, GameManager.random_identity, MainMenu.random_mode]
	MainMenu.random_mode = false
	var menu = load("res://Scenes/MainMenu.tscn").instantiate()
	menu.set_script(load("res://Test/leo_menu_observer.gd"))
	t.root.add_child(menu)
	await t.process_frame
	for spec in [[2, GameModes.FREE_FOR_ALL], [5, GameModes.CLASSIC], [10, GameModes.AMBITIOUS]]:
		menu._start_test_game(spec[0], spec[1])
		for frame in 3: await t.process_frame
		var buttons = menu.get_node("Center/Box/Page").get_children().filter(func(node): return node is Button and not node.is_queued_for_deletion() and HENRY in node.text)
		t.check(buttons.size() == 1 and "体力 4" in buttons[0].text
			and ["【沙场豪情】", "【有备而来】"].all(func(sk): return sk in buttons[0].text),
			"I05s main menu lists Henry, 4 HP, and two base skills")
		if buttons.size() == 1:
			buttons[0].pressed.emit()
			t.check(menu.launches.back() == [spec[0], spec[1], HENRY, false, false],
				"I05s native menu selects Henry in each mode")
	menu.queue_free()
	await t.process_frame
	for spec in [[2, GameModes.FREE_FOR_ALL], [5, GameModes.CLASSIC], [6, GameModes.AMBITIOUS]]:
		GameManager.selected_players = spec[0]; GameManager.selected_mode = spec[1]
		GameManager.selected_general = HENRY; GameManager.random_general = false; GameManager.random_identity = false
		var game = load("res://Scenes/Game.tscn").instantiate()
		game.auto_start = false
		t.root.add_child(game)
		game.start_game()
		game._halt_countdown()
		var hero: Player = game.players[0]
		t.check(hero.general_name == HENRY and hero.gender == "male" and hero.hp == (4 if spec[1] == GameModes.FREE_FOR_ALL else 5),
			"I05s real native initialization uses base 4 HP, lord bonus and male gender")
		t.check(hero.henry_haoqing_enabled and hero.henry_youbei_enabled
			and hero.henry_universal_slots_active and hero.henry_equip_slot_count == 6
			and hero.available_equip_slots() == ["equip_1", "equip_2", "equip_3", "equip_4", "equip_5", "equip_6"]
			and hero.has_henry_haoqing() and hero.has_henry_youbei(),
			"I05s real native initialization enables Henry capabilities and 6 universal slots")
		t.check(game.players.slice(1).all(func(p): return not p.henry_haoqing_enabled and not p.henry_youbei_enabled and not p.henry_universal_slots_active and p.available_equip_slots().size() == 6 and not Player.is_universal_slot(p.available_equip_slots()[0])),
			"I05s other generals never inherit Henry universal slots or capabilities")
		hero.equip_card_to_slot("equip_1", CardBase.create(CardData.CardSubType.QINGGANG_SWORD))
		hero.equip_card_to_slot("equip_2", CardBase.create(CardData.CardSubType.BAIHUA_SKIRT))
		hero.henry_skills.assign(["强首裂颅"])
		hero.henry_tanwei_active = true
		var obs_a = game._ai_observation(hero)
		var row0: Dictionary = obs_a.get("players", [{}])[0]
		t.check(row0.get("henry", {}).get("universal", false) == true
			and int(row0.get("henry", {}).get("slots", -1)) == 6
			and row0.get("henry", {}).get("skills", []) == ["强首裂颅"]
			and row0.get("henry", {}).get("tanwei", false) == true,
			"I05s PlayerObservation exposes henry status cleanly")
		var obs_b = obs_a.duplicate(true)
		for row in obs_b.get("players", []):
			if int(row.get("seat", -1)) != hero.seat_index:
				row["hidden_hand"] = [CardData.CardSubType.PEACH]
				row["hidden_identity"] = "内奸"
		var youbei_opts = [{"opt": 1, "cost": 1, "skill": "屈人之威", "replaces": ""}]
		t.check(HenryPolicy.choose_haoqing(obs_a) == HenryPolicy.choose_haoqing(obs_b)
			and HenryPolicy.choose_youbei(obs_a, youbei_opts, ["equip_3", "equip_4", "equip_5", "equip_6"], ["equip_1", "equip_2"]) == HenryPolicy.choose_youbei(obs_b, youbei_opts, ["equip_3", "equip_4", "equip_5", "equip_6"], ["equip_1", "equip_2"])
			and HenryPolicy.choose_qiangshou_targets(obs_a, [1, 2]) == HenryPolicy.choose_qiangshou_targets(obs_b, [1, 2]),
			"I05s HenryPolicy depends strictly on public observations")
		var popup := PlayerDetailPopup.create(t.root, hero, 0, hero)
		var skill_btns := popup._skills_container.get_children().filter(func(n): return n is Button).map(func(b): return b.text)
		var status_texts := popup._status_container.get_children().filter(func(n): return n is Label).map(func(l): return l.text)
		var equip_texts := popup._equip_container.get_children().filter(func(n): return n is Button).map(func(b): return b.text)
		t.check(skill_btns.any(func(s): return "【沙场豪情】" in s)
			and skill_btns.any(func(s): return "【有备而来】" in s)
			and skill_btns.any(func(s): return "强首裂颅" in s)
			and status_texts.any(func(s): return "通用装备栏：6" in s)
			and status_texts.any(func(s): return "叹为观止" in s)
			and equip_texts.any(func(s): return "装备位1：青釭剑" in s)
			and equip_texts.any(func(s): return "装备位2：百花裙" in s),
			"I05s PlayerDetailPopup renders skill buttons, universal slots and Henry status")
		popup.free()
		if spec[0] == 2:
			game.lan_enabled = true
			game.turn_manager.current_player_idx = 0
			game.turn_manager.play_actor_idx = 0
			game.turn_manager.current_phase = TurnManager.Phase.PLAY
			game._set_input_player(hero)
			game.players[1].hand.assign([CardBase.create(CardData.CardSubType.STRIKE)])
			var bridge := LanGameBridge.new()
			t.root.add_child(bridge)
			bridge.game = game
			var snap := bridge.snapshot(0)
			t.check(snap.controls.any(func(c): return c.text == "沙场豪情")
				and snap.controls.any(func(c): return c.text == "有备而来"),
				"I05s LanGameBridge exposes haoqing and youbei during Play")
			var room = load("res://Scenes/LanRoom.tscn").instantiate()
			t.root.add_child(room)
			room._state_changed(snap)
			var board_text: String = room._board.get_child(0).text
			t.check("通用装备栏：6" in board_text and "【强首裂颅】" in board_text and "【叹为观止】" in board_text,
				"I05s LanRoom board renders Henry universal slots, skills and tanwei status")
			room.session.close()
			room.queue_free()
			bridge.game = null
			bridge.queue_free()
		game._game_over = true
		game.queue_free()
		for frame in 3: await t.process_frame
	GameManager.selected_players = saved[0]; GameManager.selected_mode = saved[1]; GameManager.selected_general = saved[2]
	GameManager.random_general = saved[3]; GameManager.random_identity = saved[4]; MainMenu.random_mode = saved[5]
