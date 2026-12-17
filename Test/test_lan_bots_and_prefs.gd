extends SceneTree

var checks := 0
var failures := 0

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
	print(("PASS " if value else "FAIL ") + message)

func _initialize() -> void:
	_run.call_deferred()

func _frames(count: int = 2) -> void:
	for _i in range(count):
		await process_frame

func _find_button(node: Node, text_part: String) -> Button:
	if node is Button and node.text.contains(text_part):
		return node
	for child in node.get_children():
		var found := _find_button(child, text_part)
		if found != null:
			return found
	return null

func _run() -> void:
	# 1. ResponsePreferences unit & isolation checks
	ResponsePreferences.reset_defaults()
	var sanitized := ResponsePreferences.sanitize({"skip_self_damage_sacrifice": 0, "mute_all_nullification": 1, "unknown_key": true})
	check(sanitized.size() == 2 and sanitized.get("skip_self_damage_sacrifice") == false and sanitized.get("mute_all_nullification") == true and not sanitized.has("unknown_key"),
		"ResponsePreferences.sanitize filters unknown keys and coerces booleans")
	ResponsePreferences.set_flag("mute_all_sacrifice", true)
	check(ResponsePreferences.get_flag("mute_all_sacrifice"), "Session mute flag toggles on")
	ResponsePreferences.reset_session_mutes()
	check(not ResponsePreferences.get_flag("mute_all_sacrifice") and ResponsePreferences.get_flag("skip_self_kill_rescue"),
		"reset_session_mutes clears session mutes without altering persistent habits")

	# 2. LAN Lobby bot lifecycle + mixed human/bot match + private pref sync
	var session := LanSession.new()
	root.add_child(session)
	await _frames()
	var host_err := ERR_CANT_CREATE
	var port := 24611
	for p_try in range(24611, 24625):
		host_err = session.host("房主", 4, p_try, GameModes.FREE_FOR_ALL)
		if host_err == OK:
			port = p_try
			break
	check(host_err == OK, "Host opens 4-player LAN room on port %d" % port)
	check(session.add_bot() and session.add_bot(), "Host adds two bots when human slots are open")
	check(session.members.size() == 3 and session.has_bots(), "Lobby tracks 1 human + 2 bots")
	var bot_ids: Array[int] = []
	for pid in session.members:
		if int(pid) < 0:
			bot_ids.append(int(pid))
	check(bot_ids.size() == 2 and bool(session.members[bot_ids[0]].get("ready", false)) and bool(session.members[bot_ids[0]].get("bot", false)),
		"Bots receive negative IDs and start ready")
	check(session.set_bot_general(bot_ids[0], "稻草人") and session.members[bot_ids[0]].general == "稻草人",
		"Host assigns general to a bot")
	check(not session.set_bot_general(bot_ids[0], "不存在的武将"), "Invalid bot general rejected")
	check(session.remove_bot(bot_ids[1]) and session.members.size() == 2, "Host kicks a bot cleanly")
	check(session.add_bot() and session.add_bot() and session.members.size() == 4, "Host refills remaining seats with bots")
	check(not session.add_bot(), "Cannot add bot past room capacity")
	session.choose("稻草人", true)
	session.sync_response_prefs(ResponsePreferences.defaults())
	check(session.begin_match(), "Mixed 1-human + 3-bot match starts successfully")
	await _frames(3)
	var bg := session.bridge.game
	check(bg != null and bg._is_human(bg.players[0]) and not bg._is_human(bg.players[1]),
		"Mixed match marks seat 0 human and bot seats AI")
	check(not bg.seat_response_prefs.get(0, {}).is_empty() and bg.seat_response_prefs.get(1, {}).is_empty(),
		"Host response prefs sync strictly to host seat only")
	# Simulate bot turn input ownership & out-of-turn human kneel still works
	bg._input_seat = 1
	bg._choice_prompt_stack.clear()
	check(session.bridge.input_owner() == -1, "Bridge input_owner returns -1 during bot turn")
	bg.turn_manager.current_player_idx = 1
	var snap0 := session.bridge.snapshot(0)
	check(str(snap0.status).contains("机器人") and snap0.controls.is_empty() and bool(snap0.get("has_bots", false)),
		"Human client observes waiting-for-bot status and empty turn controls")
	bg._game_over = true
	session.return_to_lobby()
	check(session.bridge == null and not session.members[1].ready, "return_to_lobby resets human ready state")
	var all_bots_ready := true
	for pid in session.members:
		if int(pid) < 0 and not bool(session.members[pid].ready):
			all_bots_ready = false
	check(all_bots_ready, "return_to_lobby keeps bots ready automatically")
	session.close()
	session.queue_free()
	await _frames(3)

	# 3. 2-player LAN Equipment Selection UI Adaptability (end-to-end Bridge -> LanRoom)
	var bridge2 := LanGameBridge.new()
	root.add_child(bridge2)
	var r2: Array[Dictionary] = [
		{"name": "玩家1", "general": "稻草人", "bot": false},
		{"name": "机器人 1", "general": "稻草人", "bot": true},
	]
	check(bridge2.start(r2, GameModes.FREE_FOR_ALL), "2-player mixed bridge starts cleanly")
	await _frames(3)
	bridge2.game.turn_manager.current_player_idx = 0
	bridge2.game.turn_manager.current_phase = TurnManager.Phase.PLAY
	bridge2.game._do_play(0)
	await _frames(2)
	var s2 := bridge2.snapshot(0)
	var play_tok := ""
	for c in s2.controls:
		if c.text == "出牌":
			play_tok = c.id
			break
	check(not play_tok.is_empty() and bridge2.submit(0, play_tok), "2p human clicks 出牌")
	await _frames(2)
	s2 = bridge2.snapshot(0)
	var eq_tok := ""
	for c in s2.controls:
		if c.text == "装备牌":
			eq_tok = c.id
			break
	check(not eq_tok.is_empty() and bridge2.submit(0, eq_tok), "2p human clicks 装备牌")
	await _frames(2)
	s2 = bridge2.snapshot(0)
	var wp_tok := ""
	for c in s2.controls:
		if c.text == "武器":
			wp_tok = c.id
			break
	check(not wp_tok.is_empty() and bridge2.submit(0, wp_tok), "2p human clicks 武器")
	await _frames(2)
	var real_weapon_state := bridge2.snapshot(0)
	real_weapon_state["match"] = "ui-adapt-2p"
	var ql_has_hint := false
	for c in real_weapon_state.controls:
		if c.text == "青龙偃月刀" and not str(c.get("hint", "")).is_empty():
			ql_has_hint = true
			break
	check(real_weapon_state.controls.size() >= 19 and ql_has_hint, "2p LAN bridge exports all weapons with non-empty hints")
	var room = load("res://Scenes/LanRoom.tscn").instantiate()
	root.add_child(room)
	await _frames(2)
	room._state_changed(real_weapon_state)
	await _frames(4)
	check(room._action_dock.visible, "LAN action dock visible during 2p equipment selection")
	check(room._action_dock.get_combined_minimum_size().x <= 1244.0,
		"LAN action dock does not overflow 1280px viewport on 20 weapons (got %.1f)" % room._action_dock.get_combined_minimum_size().x)
	check(room.body.get_combined_minimum_size().x <= 1244.0,
		"LAN body does not overflow 1280px viewport on 20 weapons (got %.1f)" % room.body.get_combined_minimum_size().x)
	var search_edit: LineEdit = room.find_child("LanCardSearch", true, false)
	var actions_grid: GridContainer = room.body.get_node_or_null("LanActionsGrid")
	check(search_edit != null and room.find_child("LanCardPreview", true, false) != null and actions_grid != null,
		"LAN multi-card picker renders search box, preview bar and LanActionsGrid")
	search_edit.text_changed.emit("青龙")
	await _frames()
	var back_vis := false
	var ql_vis := false
	var hidden_others := 0
	for child in actions_grid.get_children():
		if child is Button:
			if child.text == "← 返回" and child.visible: back_vis = true
			elif child.text == "青龙偃月刀" and child.visible: ql_vis = true
			elif not child.visible: hidden_others += 1
	check(back_vis and ql_vis and hidden_others >= 15, "LAN card search filters weapons while keeping Back button visible")
	room.queue_free()
	bridge2.abort()
	await _frames(3)

	# 4. CardSelector tooltip_text + GameManager bounded pickers & preference enforcement
	var game = load("res://Scenes/Game.tscn").instantiate()
	game.auto_start = false
	game.player_count = 3
	game.game_mode = GameModes.FREE_FOR_ALL
	root.add_child(game)
	game.start_game()
	await _frames(2)

	var sel = load("res://Scenes/CardSelector.tscn").instantiate()
	sel.player = game.players[0]
	game.get_node("UI").add_child(sel)
	await _frames()
	sel._show_categories()
	await _frames()
	var equip_btn := _find_button(sel, "装备牌")
	check(equip_btn != null, "CardSelector shows 装备牌 category")
	equip_btn.pressed.emit()
	await _frames()
	var w_btn := _find_button(sel, "武器")
	check(w_btn != null, "CardSelector opens equipment category")
	w_btn.pressed.emit()
	await _frames()
	var ql_btn := _find_button(sel, "青龙偃月刀")
	check(ql_btn != null and not ql_btn.tooltip_text.is_empty(), "CardSelector populates tooltip_text on weapon buttons for LAN hints")
	sel.queue_free()
	await _frames(2)

	# Response preferences live gating inside GameManager
	game.set_seat_response_prefs(0, ResponsePreferences.defaults())
	check(game._should_skip_nullification_prompt(game.players[0], {"origin": game.players[0], "region": game.players[1], "kind": "single", "depth": 0, "paid": 0}),
		"Self single-trick layer-0 nullification prompt skipped when enabled")
	check(not game._should_skip_nullification_prompt(game.players[0], {"origin": game.players[0], "region": game.players[1], "kind": "single", "depth": 1, "paid": 0}),
		"Counter-nullification (depth >= 1) is NOT skipped for own trick")
	check(not game._should_skip_nullification_prompt(game.players[0], {"origin": game.players[1], "region": game.players[0], "kind": "single", "depth": 0, "paid": 0}),
		"Opponent single trick against seat 0 is NOT skipped")
	check(not game._should_skip_nullification_prompt(game.players[0], {"origin": game.players[0], "region": game.players[1], "kind": "group", "depth": 0, "paid": 0}),
		"Own group trick nullification defaults to still prompting")

	# Self-damage Sacrifice skip vs enemy-damage prompt
	var sac_res: Dictionary = await game._maybe_sacrifice_result(game.players[0], game.players[1], 1, EffectChain.DamageType.PHYSICAL)
	check(not bool(sac_res.get("invalidated", true)) and sac_res.get("player") == null,
		"Self-damage skips Sacrifice prompt immediately for seat 0")

	# Self-kill Rescue skip (on other player) vs self-rescue preserved
	var ctx = DyingContext.new(game.players[1], game.players[0], "damage", null)
	game._dying_contexts[game.players[1]] = ctx
	var rescue_opts: Array[int] = [CardData.CardSubType.PEACH]
	var rescue_other: int = await game._ask_rescue_card_pending(game.players[0], game.players[1], rescue_opts, func(): return true)
	check(rescue_other == -1, "Own-kill dying skips Peach rescue prompt on victim")
	game._dying_contexts.erase(game.players[1])

	# Bounded modal container sanity check (_show_sao_reveal_picker with 32 items & _show_choice_popup with 8 items)
	var eight_opts: Array = ["1","2","3","4","5","6","7","8"]
	_auto_cancel_choice_overlay(game, "_show_choice_popup 8 options")
	var eight_pick: int = await game._show_choice_popup("8选项边界测试", eight_opts, func(): return true, true, 0.0, [], false, false)
	check(eight_pick == -1, "_show_choice_popup with 8 items wraps cleanly and cancels")

	var sao_texts: Array = []
	for idx in range(32):
		sao_texts.append("装备牌 #%d" % idx)
	_auto_cancel_choice_overlay(game, "_show_sao_reveal_picker")
	var sao_pick: int = await game._show_sao_reveal_picker(sao_texts, func(): return true)
	check(sao_pick == -1, "_show_sao_reveal_picker with 32 items renders cleanly in ScrollContainer and cancels")

	game.queue_free()
	await _frames(3)
	ResponsePreferences.reset_defaults()
	print("RESULT: %d asserts, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _auto_cancel_choice_overlay(game: Node, label: String = "_show_sao_reveal_picker") -> void:
	await _frames(2)
	var ui := game.get_node("UI")
	var found_grid_or_scroll := false
	for child in ui.get_children():
		if child.z_index >= 100:
			var sc := _find_scroll(child)
			var gr := _find_grid(child)
			if sc != null or (gr != null and gr.columns >= 3):
				found_grid_or_scroll = true
			var cancel_btn := _find_button(child, "取消")
			if cancel_btn != null:
				cancel_btn.pressed.emit()
				break
	check(found_grid_or_scroll, "%s uses ScrollContainer or bounded GridContainer" % label)

func _find_grid(node: Node) -> GridContainer:
	if node is GridContainer:
		return node
	for child in node.get_children():
		var g := _find_grid(child)
		if g != null:
			return g
	return null

func _find_scroll(node: Node) -> ScrollContainer:
	if node is ScrollContainer:
		return node
	for child in node.get_children():
		var s := _find_scroll(child)
		if s != null:
			return s
	return null
