# ============================================================
# MainMenu.gd — 开始界面 / 主菜单
# 流程：主菜单 → 开始游戏（单人/多人/设置/测试模式）→ 测试模式（选模式）
# 当前开放 2/3 人无身份乱斗与 5 人标准身份局测试入口。
# ============================================================
class_name MainMenu
extends Control

const GAME_SCENE = preload("res://Scenes/Game.tscn")

# 测试模式选将：true = 随机武将；false = 自选武将（身份仍由所选玩法决定）
static var random_mode: bool = true

var _tip_remaining: float = 0.0
var _launch_pending: bool = false
# 待进入的对局人数与模式
var _pending_players: int = 5
var _pending_mode: String = GameManager.MODE_CLASSIC_IDENTITY

@onready var _box: VBoxContainer = $Center/Box
@onready var _page_title: Label = $Center/Box/PageTitle
@onready var _page: GridContainer = $Center/Box/Page
@onready var _tip: Label = $Tip

var _search_bar: HBoxContainer
var _search_input: LineEdit
var _search_clear_btn: Button
var _search_count: Label
var _preview_card: PanelContainer
var _preview_title: Label
var _preview_skills: Label
var _general_buttons: Array[Button] = []

func _ready():
	_ensure_general_chrome()
	_show_main()
	# Optional shortcut also lets the packaged release exercise the LAN scene.
	if "--lan" in OS.get_cmdline_user_args(): _start_lan.call_deferred()

func _process(delta: float):
	if _tip_remaining > 0.0:
		_tip_remaining -= delta
		if _tip_remaining <= 0.0:
			_tip.visible = false

# ---- 页面渲染 ----

func _ensure_general_chrome():
	if _search_bar:
		return
	var page_idx := _page.get_index()
	_search_bar = HBoxContainer.new()
	_search_bar.name = "GeneralSearchBar"
	_search_bar.visible = false
	_search_bar.add_theme_constant_override("separation", 10)
	_box.add_child(_search_bar)
	_box.move_child(_search_bar, page_idx)

	_search_input = LineEdit.new()
	_search_input.name = "GeneralSearchInput"
	_search_input.placeholder_text = "搜索武将名称或技能关键词..."
	_search_input.custom_minimum_size = Vector2(460, 42)
	_search_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_line_edit(_search_input)
	_search_input.text_changed.connect(_on_search_changed)
	_search_bar.add_child(_search_input)

	_search_clear_btn = Button.new()
	_search_clear_btn.text = "清空"
	_search_clear_btn.custom_minimum_size = Vector2(84, 42)
	UiTheme.style_button(_search_clear_btn, UiTheme.SURFACE_SOFT, UiTheme.BORDER_SUBTLE, 8, 16)
	_search_clear_btn.pressed.connect(func():
		_search_input.text = ""
		_on_search_changed("")
	)
	_search_bar.add_child(_search_clear_btn)

	_search_count = Label.new()
	_search_count.add_theme_font_size_override("font_size", 16)
	_search_count.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	_search_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_search_bar.add_child(_search_count)

	_preview_card = PanelContainer.new()
	_preview_card.name = "GeneralPreviewCard"
	_preview_card.visible = false
	_preview_card.custom_minimum_size = Vector2(912, 88)
	UiTheme.style_panel(_preview_card, UiTheme.SURFACE, UiTheme.BORDER_GOLD, 10, 1, 14, 10)
	_box.add_child(_preview_card)
	_box.move_child(_preview_card, page_idx + 1)

	var preview_vbox := VBoxContainer.new()
	preview_vbox.add_theme_constant_override("separation", 4)
	_preview_card.add_child(preview_vbox)

	_preview_title = Label.new()
	_preview_title.add_theme_font_size_override("font_size", 18)
	_preview_title.add_theme_color_override("font_color", UiTheme.ACCENT_GOLD)
	preview_vbox.add_child(_preview_title)

	_preview_skills = Label.new()
	_preview_skills.add_theme_font_size_override("font_size", 15)
	_preview_skills.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY)
	_preview_skills.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	preview_vbox.add_child(_preview_skills)

func _clear():
	_general_buttons.clear()
	for c in _page.get_children():
		c.queue_free()
	if _search_bar:
		_search_bar.visible = false
	if _preview_card:
		_preview_card.visible = false

func _add_btn(text: String, cb: Callable, hint: String = "", min_size: Vector2 = Vector2(300, 48), bg: Color = UiTheme.SURFACE_ELEVATED, border: Color = UiTheme.BORDER_SUBTLE) -> Button:
	var btn = Button.new()
	btn.text = text + (("（%s）" % hint) if hint != "" else "")
	btn.custom_minimum_size = min_size
	UiTheme.style_button(btn, bg, border, 8, 18)
	btn.pressed.connect(cb)
	_page.add_child(btn)
	return btn

func _show_main():
	_clear()
	_page.columns = 1
	_page_title.text = ""
	_add_btn("开始游戏", _show_start, "", Vector2(320, 54), Color(0.18, 0.25, 0.36, 0.98), UiTheme.BORDER_GOLD)
	_add_btn("退出游戏", _quit, "", Vector2(320, 50))

func _show_start():
	_clear()
	_page.columns = 2
	_page_title.text = "选择模式"
	_add_btn("单人游戏", func(): _not_implemented("单人游戏"), "", Vector2(280, 54))
	_add_btn("多人游戏 · 局域网", _start_lan, "", Vector2(280, 54), Color(0.15, 0.24, 0.33, 0.98), UiTheme.BORDER_BLUE)
	_add_btn("设置", _show_settings, "", Vector2(280, 54))
	_add_btn("测试模式", _show_test, "", Vector2(280, 54), Color(0.20, 0.24, 0.34, 0.98), UiTheme.BORDER_GOLD)
	_add_btn("← 返回", _show_main, "", Vector2(280, 48))

func _show_settings():
	_clear()
	_page.columns = 1
	_page_title.text = "设置 · AI速度与询问定制"
	for speed in range(AiActionPacer.LABELS.size()):
		var active := speed == AiActionPacer.preferred_speed
		var button = _add_btn(
			"AI速度：" + AiActionPacer.LABELS[speed],
			_select_pace.bind(speed),
			"",
			Vector2(340, 48),
			Color(0.20, 0.28, 0.38, 0.98) if active else UiTheme.SURFACE_ELEVATED,
			UiTheme.BORDER_GOLD if active else UiTheme.BORDER_SUBTLE
		)
		button.toggle_mode = true
		button.button_pressed = active
	var explanation = Label.new()
	explanation.text = "仅延后下一次AI主动行动，不改变真人读条或伤害结算。\n本次程序运行内保留；联机房间以房主设置为准。"
	explanation.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	explanation.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_page.add_child(explanation)
	var prefs_panel := PanelContainer.new()
	prefs_panel.name = "ResponsePrefsPanel"
	prefs_panel.custom_minimum_size = Vector2(740, 0)
	UiTheme.style_panel(prefs_panel, UiTheme.SURFACE, UiTheme.BORDER_SUBTLE, 10, 1, 16, 12)
	_page.add_child(prefs_panel)
	var prefs_box := VBoxContainer.new()
	prefs_box.add_theme_constant_override("separation", 8)
	prefs_panel.add_child(prefs_box)
	ResponsePreferences.build_settings_controls(prefs_box, func(_k, _v): pass, false)
	var reset_btn := Button.new()
	reset_btn.text = "恢复默认询问"
	reset_btn.custom_minimum_size = Vector2(180, 36)
	reset_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	UiTheme.style_button(reset_btn, UiTheme.SURFACE_SOFT, UiTheme.BORDER_SUBTLE, 8, 14)
	reset_btn.pressed.connect(func():
		ResponsePreferences.reset_defaults()
		_show_settings())
	prefs_box.add_child(reset_btn)
	_add_btn("← 返回", _show_start, "", Vector2(340, 48))

func _select_pace(speed: int):
	if _launch_pending or not is_inside_tree(): return
	if AiActionPacer.set_preference(speed): _show_settings()

func _show_test():
	_clear()
	_page.columns = 3
	_page_title.text = "测试模式 · 选择人数"
	# 选将切换；身份始终由经典身份/无身份乱斗玩法决定。
	if random_mode:
		_add_btn("选将：随机武将（身份按玩法配置）", _toggle_mode, "", Vector2(280, 52), Color(0.16, 0.22, 0.32, 0.98), UiTheme.BORDER_BLUE)
	else:
		_add_btn("选将：自选武将（身份按玩法配置）", _toggle_mode, "", Vector2(280, 52), Color(0.22, 0.24, 0.18, 0.98), UiTheme.BORDER_GOLD)
	for count in range(2, 11):
		_add_btn("%d人乱斗" % count, _start_test_game.bind(count, GameModes.FREE_FOR_ALL), "", Vector2(280, 48))
	_add_btn("2V2", func(): _not_implemented("2V2"), "", Vector2(280, 48))
	for count in [5, 7, 9]:
		_add_btn("%d人标准" % count, _start_test_game.bind(count, GameModes.CLASSIC), "", Vector2(280, 48), Color(0.16, 0.22, 0.31, 0.98), UiTheme.BORDER_SUBTLE)
	for count in [6, 8, 10]:
		_add_btn("%d人奸雄" % count, _start_test_game.bind(count, GameModes.AMBITIOUS), "", Vector2(280, 48), Color(0.20, 0.19, 0.29, 0.98), UiTheme.BORDER_SUBTLE)
	_add_btn("← 返回", _show_start, "", Vector2(280, 48))

# 切换随机武将 / 自选武将（重新渲染测试模式页）
func _toggle_mode():
	random_mode = not random_mode
	_show_test()

# 测试模式开始对局：随机模式直接进游戏；自选武将先进入武将选择页
func _start_test_game(players: int, mode: String):
	if _launch_pending or not is_inside_tree() or not GameModes.playable(mode, players): return
	_pending_players = players
	_pending_mode = mode
	GameManager.selected_players = players
	GameManager.selected_mode = mode
	if random_mode:
		GameManager.random_identity = mode != GameModes.FREE_FOR_ALL
		GameManager.random_general = true
		_start_game_5p()
	else:
		GameManager.random_identity = false
		GameManager.random_general = false
		_show_general_select()

# 武将选择页（自选武将模式）：已实现武将全部可选
func _show_general_select():
	_clear()
	_ensure_general_chrome()
	_page.columns = 3
	_page_title.text = "选择你的武将"
	_search_bar.visible = true
	_preview_card.visible = true
	_search_input.text = ""
	_add_general_btn("稻草人")
	_add_general_btn("凯文·罗本")
	_add_general_btn("布鲁斯·萨维奇")
	_add_general_btn("安普提·斯丢皮得")
	_add_general_btn("史蒂芬·彼特先斯")
	_add_general_btn("杰基·斯特朗")
	_add_general_btn("麦克斯·欧尼斯特")
	_add_general_btn("里奥·普利威尔")
	_add_general_btn("比尔·盖伊")
	_add_general_btn("克里斯·西弗")
	_add_general_btn("吉姆·芒顿")
	_add_general_btn("彼得·伊茨·朗·欧弗·约尔·欧耳·麦·彼茨尼兹")
	_add_general_btn("大卫·法米尔")
	_add_general_btn("桑尼·斯派")
	_add_general_btn("辛巴·古德曼")
	_add_general_btn("萨利·赛克斯")
	_add_general_btn("海因里希·迷因")
	_add_general_btn("菲利普·霓虹")
	_add_general_btn("纳撒尼尔·艾尔可霍")
	_add_general_btn("托尼·巴斯基得博")
	_add_general_btn("克莉丝汀·艾")
	_add_general_btn("杰克·安格")
	_add_general_btn("桑尼·泰姆")
	_add_general_btn("本尼·康绸尔")
	_add_general_btn("蒂姆·斯哈")
	_add_general_btn("卢卡斯·托克")
	_add_general_btn("史蒂夫·UB")
	_add_general_btn("杰克·伯德")
	_add_general_btn("泰瑞·谢尔")
	_add_general_btn("亨利·瑟提")
	_add_general_btn("汤姆·伊茨弥")
	_add_btn("← 返回", _show_test, "", Vector2(296, 92))
	_on_search_changed("")
	_update_general_preview("稻草人")

func _add_general_btn(general_name: String):
	var data = GeneralData.GENERALS[general_name]
	var skills_text = "无技能"
	if not data["skills"].is_empty():
		skills_text = "\n".join(data["skills"])
	var btn = Button.new()
	btn.text = "%s %s — 体力 %d\n%s" % [data["avatar"], general_name, GeneralData.get_max_hp(general_name, _pending_players), skills_text]
	btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	btn.clip_text = true
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.tooltip_text = skills_text
	btn.custom_minimum_size = Vector2(296, 92)
	UiTheme.style_button(btn, UiTheme.SURFACE_ELEVATED, UiTheme.BORDER_SUBTLE, 8, 15, 10, 8)
	btn.set_meta("general_name", general_name)
	btn.set_meta("search_blob", (general_name + "\n" + skills_text).to_lower())
	btn.mouse_entered.connect(_update_general_preview.bind(general_name))
	btn.focus_entered.connect(_update_general_preview.bind(general_name))
	btn.pressed.connect(_select_general.bind(general_name))
	_page.add_child(btn)
	_general_buttons.append(btn)

func _on_search_changed(query: String):
	var needle := query.strip_edges().to_lower()
	var matched := 0
	var first_match := ""
	for btn in _general_buttons:
		if not is_instance_valid(btn):
			continue
		var blob := String(btn.get_meta("search_blob", ""))
		var ok := needle == "" or blob.contains(needle)
		btn.visible = ok
		if ok:
			matched += 1
			if first_match == "":
				first_match = String(btn.get_meta("general_name", ""))
	if _search_count:
		_search_count.text = "共 %d / %d 名武将" % [matched, _general_buttons.size()]
	if first_match != "":
		_update_general_preview(first_match)

func _update_general_preview(general_name: String):
	if not _preview_card or not GeneralData.GENERALS.has(general_name):
		return
	var data = GeneralData.GENERALS[general_name]
	var max_hp := GeneralData.get_max_hp(general_name, _pending_players)
	var skills_text = "无技能"
	if not data["skills"].is_empty():
		skills_text = "\n".join(data["skills"])
	_preview_title.text = "%s %s · 体力 %d" % [data["avatar"], general_name, max_hp]
	_preview_skills.text = skills_text

func _select_general(general_name: String):
	if _launch_pending or not is_inside_tree(): return
	GameManager.selected_general = general_name
	GameManager.selected_players = _pending_players
	GameManager.selected_mode = _pending_mode
	GameManager.random_identity = false  # 自选时经典身份固定；乱斗仍无身份。
	GameManager.random_general = false
	_show_tip("已选择 %s，进入对局…" % general_name)
	_start_game_5p()

# ---- 动作 ----

func _start_game_5p():
	# 当前开放人数共用场景；防止同一帧重复点击再次切场景/改开局设置。
	if _launch_pending or not is_inside_tree(): return
	_launch_pending = true
	GameManager.apply_local_response_prefs_on_start = true
	var error = get_tree().change_scene_to_packed(GAME_SCENE)
	if error != OK:
		GameManager.apply_local_response_prefs_on_start = false
		_launch_pending = false
		_show_tip("进入对局失败：%s" % error_string(error))

func _not_implemented(name: String):
	_show_tip("「%s」尚未实现" % name)

func _start_lan():
	if _launch_pending or not is_inside_tree(): return
	_launch_pending = true
	var error = get_tree().change_scene_to_file("res://Scenes/LanRoom.tscn")
	if error != OK:
		_launch_pending = false
		_show_tip("进入联机房间失败：%s" % error_string(error))

func _show_tip(msg: String):
	_tip.text = msg
	_tip.visible = true
	_tip_remaining = 2.5

func _quit():
	get_tree().quit()
