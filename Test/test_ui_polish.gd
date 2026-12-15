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

func _run() -> void:
	# 1. Theme & UiTheme sanity
	var theme: Theme = load("res://Scenes/ReadableTheme.tres")
	check(theme != null and theme.default_font_size >= 18, "ReadableTheme retains >= 18px default font size")
	check(UiTheme.panel_box() is StyleBoxFlat, "UiTheme.panel_box returns StyleBoxFlat")

	# 2. PlayerDetailPopup scroll support & path stability
	var dummy := Player.new()
	dummy.player_name = "测试玩家"
	dummy.general_name = "杰克·伯德"
	dummy.max_hp = 4
	dummy.hp = 4
	dummy.equipment["weapon"] = CardData.CardSubType.LIANNU
	dummy.equipment["armor"] = CardData.CardSubType.RENWANG_DUN
	dummy.equipment["mount_1"] = CardData.CardSubType.MOUNT_PLUS
	root.add_child(dummy)
	var popup := PlayerDetailPopup.create(root, dummy, 0, dummy, true, true, true, true)
	await process_frame
	for i in range(12):
		var extra := Label.new()
		extra.text = "扩展详情行 #%d — 超长内容触发滚动条测试" % i
		extra.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		popup._skills_container.add_child(extra)
	await process_frame
	popup._sync_scroll()
	await process_frame
	check(popup.get_node_or_null("Panel/Content/SkillsSection/SkillsList") != null, "PlayerDetailPopup keeps SkillsList path")
	check(popup.get_node_or_null("Panel/Content/EquipmentSection/EquipmentList") != null, "PlayerDetailPopup keeps EquipmentList path")
	check(popup.get_node_or_null("Panel/CloseBtn") != null, "PlayerDetailPopup keeps CloseBtn path")
	check(popup._panel.clip_contents, "PlayerDetailPopup clips overflow inside Panel")
	check(popup._scroll_bar.visible, "PlayerDetailPopup reveals scrollbar for dense skill lists")
	var initial_top := popup._content.offset_top
	popup._scroll_by(80.0)
	check(popup._content.offset_top < initial_top, "PlayerDetailPopup scroll shifts Content upward")
	check(popup.z_index == 95 and not popup.z_as_relative, "PlayerDetailPopup uses absolute z_index 95")
	popup.queue_free()
	dummy.queue_free()
	await process_frame

	# 3. MainMenu grid, search & skill preview
	MainMenu.random_mode = false
	var menu = load("res://Scenes/MainMenu.tscn").instantiate()
	root.add_child(menu)
	await process_frame
	await process_frame
	menu._show_test()
	check(menu._page is GridContainer and menu._page.columns == 3, "MainMenu test page uses 3-column GridContainer")
	menu._show_general_select()
	await process_frame
	check(menu._page.columns == 3, "MainMenu general select uses 3 columns")
	check(menu._search_bar.visible and menu._preview_card.visible, "MainMenu shows search bar and full skill preview")
	check(menu._general_buttons.size() >= 31, "MainMenu builds all 31 general cards")
	menu._search_input.text = "汤姆"
	menu._on_search_changed("汤姆")
	var visible_names: Array[String] = []
	for gb in menu._general_buttons:
		if gb.visible:
			visible_names.append(String(gb.get_meta("general_name", "")))
	check(visible_names.size() == 1 and visible_names[0] == "汤姆·伊茨弥", "MainMenu search filters strictly by query")
	check(menu._preview_title.text.contains("汤姆·伊茨弥") and menu._preview_skills.text != "", "MainMenu preview updates to matched general")
	menu._search_input.text = ""
	menu._on_search_changed("")
	menu.queue_free()
	await process_frame

	# 4. CardSelector search filter
	var selector = load("res://Scenes/CardSelector.tscn").instantiate()
	root.add_child(selector)
	await process_frame
	check(selector._search_edit != null, "CardSelector includes SearchEdit")
	check(selector.z_index == 90 and not selector.z_as_relative, "CardSelector uses absolute z_index 90")
	selector._on_search_changed("火杀")
	await process_frame
	check(selector.get_node("Panel/Title").text.contains("火杀"), "CardSelector updates title during search")
	selector._on_search_changed("")
	selector.queue_free()
	await process_frame

	# 5. Game tabletop HUD: floating skill HBox, quick play grid, countdown bar, distance badge
	GameManager.selected_players = 5
	GameManager.selected_mode = GameManager.MODE_CLASSIC_IDENTITY
	GameManager.random_identity = false
	GameManager.random_general = false
	GameManager.selected_general = "稻草人"
	var game = load("res://Scenes/Game.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	check(game._floating_skill_row != null and game._floating_skill_row is HBoxContainer, "Floating skill buttons live in HBoxContainer")
	check(game._quick_play_buttons.size() == 8, "QuickPlay panel exposes 8 common card shortcuts")
	check(game._hand_strip != null, "BottomBar includes visual hand strip")
	check(game._countdown_bar_bg != null and game._countdown_bar != null, "HUD includes countdown progress bar")
	check(game._phase_pill != null and game._phase_pill.visible, "Top phase pill renders active turn/phase")
	var seat1: Control = game._other_player_panels[0]
	check(seat1.has_meta("card_bg") and seat1.has_meta("equip_badge") and seat1.has_meta("distance_badge"), "Seat panels include styled card and badge metadata")
	game._enter_targeting_mode(CardData.CardSubType.STRIKE)
	var dist_badge: Label = seat1.get_meta("distance_badge")
	check(dist_badge.visible and dist_badge.text.begins_with("距:"), "Targeting mode reveals live distance badge on seat cards")
	game._exit_targeting_mode()
	check(not dist_badge.visible, "Exiting targeting mode hides distance badge")
	check(game._detail_popup_root.z_index == 95 and not game._detail_popup_root.z_as_relative, "DetailPopup root uses absolute z_index 95")
	check(90 > game._history_panel.z_index and 95 > game._history_panel.z_index, "Modals sit strictly above ActionHistoryPanel")
	game._open_player_detail(game.players[0])
	await process_frame
	check(game._detail_popup_root.get_index() > game._history_panel.get_index(), "DetailPopup moves above ActionHistoryPanel in tree input order")
	for dc in game._detail_popup_root.get_children():
		dc.queue_free()
	game._detail_popup_root.visible = false
	await process_frame

	# 5c. Game-over overlay & history toggle remain non-overlapping and clickable
	game._game_over = true
	game._on_game_over("内奸")
	await process_frame
	var overlay_btns: Array = game._game_over_overlay.find_children("*", "Button", true, false)
	var return_btn: Button = overlay_btns.filter(func(b): return b.text == "返回主菜单")[0]
	var log_btn: Button = overlay_btns.filter(func(b): return b.text == "回看本局日志")[0]
	check(not game._history_panel.content.visible, "Game-over starts with expanded history collapsed")
	log_btn.pressed.emit()
	await process_frame
	await process_frame
	check(game._history_panel.content.visible and game._history_panel.z_index > game._game_over_overlay.z_index, "History panel shows above game-over overlay when toggled")
	check(game._history_panel.get_index() > game._game_over_overlay.get_index(), "History panel moves after overlay in tree order for mouse input")
	var hist_rect: Rect2 = game._history_panel.get_global_rect()
	check(not hist_rect.intersects(return_btn.get_global_rect()) and not hist_rect.intersects(log_btn.get_global_rect()), "Expanded history never covers return or log buttons")
	log_btn.pressed.emit()
	await process_frame
	check(not game._history_panel.content.visible, "Second click on history button collapses history")
	game.queue_free()
	await process_frame

	# 5b. 6-player top-middle seat & history panel never overlap PhasePill
	GameManager.selected_players = 6
	GameManager.selected_mode = GameModes.FREE_FOR_ALL
	var game6 = load("res://Scenes/Game.tscn").instantiate()
	root.add_child(game6)
	await process_frame
	await process_frame
	var pill_rect: Rect2 = game6._phase_pill.get_global_rect()
	var pill_clear := true
	for sp in game6._other_player_panels:
		if pill_rect.intersects(sp.get_global_rect()):
			pill_clear = false
	check(pill_clear, "PhasePill never overlaps top-middle seat in 6-player layout")
	check(not pill_rect.intersects(game6._history_panel.get_global_rect()), "PhasePill never overlaps ActionHistoryPanel")
	game6.queue_free()
	await process_frame

	# 6. LanRoom action dock & lobby preview
	var room = load("res://Scenes/LanRoom.tscn").instantiate()
	root.add_child(room)
	await process_frame
	check(room._action_dock != null and not room._action_dock.visible, "LanRoom hides bottom action dock on connection screen")
	room.queue_free()
	await process_frame

	print("RESULT: %d asserts, %d failures" % [checks, failures])
	quit(1 if failures else 0)
