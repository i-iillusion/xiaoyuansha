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

@onready var _page_title: Label = $Center/Box/PageTitle
@onready var _page: VBoxContainer = $Center/Box/Page
@onready var _tip: Label = $Tip

func _ready():
	_show_main()
	# Optional shortcut also lets the packaged release exercise the LAN scene.
	if "--lan" in OS.get_cmdline_user_args(): _start_lan.call_deferred()

func _process(delta: float):
	if _tip_remaining > 0.0:
		_tip_remaining -= delta
		if _tip_remaining <= 0.0:
			_tip.visible = false

# ---- 页面渲染 ----

func _clear():
	for c in _page.get_children():
		c.queue_free()

func _add_btn(text: String, cb: Callable, hint: String = "") -> Button:
	var btn = Button.new()
	btn.text = text + (("（%s）" % hint) if hint != "" else "")
	btn.custom_minimum_size = Vector2(300, 48)
	btn.add_theme_font_size_override("font_size", 18)
	btn.pressed.connect(cb)
	_page.add_child(btn)
	return btn

func _show_main():
	_clear()
	_page_title.text = ""
	_add_btn("开始游戏", _show_start)
	_add_btn("退出游戏", _quit)

func _show_start():
	_clear()
	_page_title.text = "选择模式"
	_add_btn("单人游戏", func(): _not_implemented("单人游戏"))
	_add_btn("多人游戏 · 局域网", _start_lan)
	_add_btn("设置", _show_settings)
	_add_btn("测试模式", _show_test)
	_add_btn("← 返回", _show_main, "")

func _show_settings():
	_clear()
	_page_title.text = "设置 · AI速度（下一局生效）"
	for speed in range(AiActionPacer.LABELS.size()):
		var button = _add_btn("AI速度：" + AiActionPacer.LABELS[speed], _select_pace.bind(speed))
		button.toggle_mode = true
		button.button_pressed = speed == AiActionPacer.preferred_speed
	var explanation = Label.new()
	explanation.text = "仅延后下一次AI主动行动，不改变真人读条或伤害结算。\n本次程序运行内保留；联机房间以房主设置为准。"
	_page.add_child(explanation)
	_add_btn("← 返回", _show_start)

func _select_pace(speed: int):
	if _launch_pending or not is_inside_tree(): return
	if AiActionPacer.set_preference(speed): _show_settings()

func _show_test():
	_clear()
	_page_title.text = "测试模式 · 选择人数"
	# 选将切换；身份始终由经典身份/无身份乱斗玩法决定。
	if random_mode:
		_add_btn("选将：随机武将（身份按玩法配置）", _toggle_mode)
	else:
		_add_btn("选将：自选武将（身份按玩法配置）", _toggle_mode)
	for count in range(2, 11):
		_add_btn("%d人乱斗" % count, _start_test_game.bind(count, GameModes.FREE_FOR_ALL))
	_add_btn("2V2", func(): _not_implemented("2V2"))
	for count in [5, 7, 9]:
		_add_btn("%d人标准" % count, _start_test_game.bind(count, GameModes.CLASSIC))
	for count in [6, 8, 10]:
		_add_btn("%d人奸雄" % count, _start_test_game.bind(count, GameModes.AMBITIOUS))
	_add_btn("← 返回", _show_start, "")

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
	_page_title.text = "选择你的武将"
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
	_add_btn("← 返回", _show_test, "")

func _add_general_btn(general_name: String):
	var data = GeneralData.GENERALS[general_name]
	var skills_text = "无技能"
	if not data["skills"].is_empty():
		skills_text = "\n".join(data["skills"])
	var btn = Button.new()
	btn.text = "%s %s — 体力 %d\n%s" % [data["avatar"], general_name, GeneralData.get_max_hp(general_name, _pending_players), skills_text]
	btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	btn.clip_text = true
	btn.tooltip_text = skills_text
	btn.custom_minimum_size = Vector2(420, 96)
	btn.add_theme_font_size_override("font_size", 16)
	btn.pressed.connect(_select_general.bind(general_name))
	_page.add_child(btn)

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
	var error = get_tree().change_scene_to_packed(GAME_SCENE)
	if error != OK:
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
