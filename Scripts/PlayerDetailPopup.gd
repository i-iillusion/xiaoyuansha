# ============================================================
# PlayerDetailPopup.gd — 玩家详情弹窗
# 显示：武将头像（大）、技能、装备、标记
# ============================================================
class_name PlayerDetailPopup
extends Control

# 装备区点击（目前只有贤者的加护可点击发动；sub = 被点击的装备子类型）
signal equip_clicked(sub: CardData.CardSubType)
# 技能区点击（目前只有【下跪】可点击；skill_key = 技能名，如 "下跪"）
signal skill_clicked(skill_key: String)

var _player: Player
var _viewer: Player
var _wine_stacks: int = 0
var _mountain_skills_enabled: bool = false
var _farming_skills_enabled: bool = false
var _filming_skills_enabled: bool = false
var _spy_skills_enabled: bool = false
var _sally_turn_actions_allowed := true
# 悬停效果描述浮层
var _tooltip: PanelContainer
var _tooltip_label: Label
var _scroll_bar: VScrollBar
var _scroll_offset: float = 0.0
const _CONTENT_TOP_PAD: float = 16.0
const _CONTENT_BOTTOM_PAD: float = 16.0

@onready var _avatar_label: Label = $Panel/Content/AvatarSection/AvatarLabel
@onready var _name_label: Label = $Panel/Content/AvatarSection/AvatarInfo/NameLabel
@onready var _general_label: Label = $Panel/Content/AvatarSection/AvatarInfo/GeneralLabel
@onready var _hp_label: Label = $Panel/Content/AvatarSection/AvatarInfo/HPLabel
@onready var _identity_label: Label = $Panel/Content/AvatarSection/AvatarInfo/IdentityLabel
@onready var _skills_container: VBoxContainer = $Panel/Content/SkillsSection/SkillsList
@onready var _status_container: VBoxContainer = $Panel/Content/StatusSection/StatusList
@onready var _equip_container: VBoxContainer = $Panel/Content/EquipmentSection/EquipmentList
@onready var _marks_container: VBoxContainer = $Panel/Content/MarksSection/MarksList
@onready var _close_btn: Button = $Panel/CloseBtn
@onready var _panel: Panel = $Panel
@onready var _content: VBoxContainer = $Panel/Content

# 静态方法：创建一个新的详情弹窗
static func create(parent: Node, player: Player, wine_stacks: int = 0, viewer: Player = null, mountain_skills_enabled: bool = false, farming_skills_enabled: bool = false, filming_skills_enabled: bool = false, spy_skills_enabled: bool = false, sally_turn_actions_allowed: bool = true) -> PlayerDetailPopup:
	var scene = load("res://Scenes/PlayerDetailPopup.tscn")
	if scene == null:
		# 代码兜底：直接实例化
		var popup = PlayerDetailPopup.new()
		popup._player = player
		popup._viewer = viewer
		popup._wine_stacks = wine_stacks
		popup._mountain_skills_enabled = mountain_skills_enabled
		popup._farming_skills_enabled = farming_skills_enabled
		popup._filming_skills_enabled = filming_skills_enabled
		popup._spy_skills_enabled = spy_skills_enabled
		popup._sally_turn_actions_allowed = sally_turn_actions_allowed
		parent.add_child(popup)
		return popup

	var popup = scene.instantiate()
	popup._player = player
	popup._viewer = viewer
	popup._wine_stacks = wine_stacks
	popup._mountain_skills_enabled = mountain_skills_enabled
	popup._farming_skills_enabled = farming_skills_enabled
	popup._filming_skills_enabled = filming_skills_enabled
	popup._spy_skills_enabled = spy_skills_enabled
	popup._sally_turn_actions_allowed = sally_turn_actions_allowed
	parent.add_child(popup)
	return popup

func _ready():
	z_index = 95
	z_as_relative = false
	_tooltip = $Tooltip
	_tooltip_label = $Tooltip/Label
	UiTheme.style_panel(_panel, UiTheme.SURFACE, UiTheme.BORDER_GOLD, 12, 2, 0, 0)
	UiTheme.style_panel(_tooltip, UiTheme.SURFACE_ELEVATED, UiTheme.BORDER_BLUE, 8, 1, 10, 8)
	UiTheme.style_button(_close_btn, UiTheme.SURFACE_SOFT, UiTheme.BORDER_SUBTLE, 8, 14, 4, 2)
	_setup_scroll()
	_close_btn.pressed.connect(_on_close)
	gui_input.connect(_on_bg_click)
	# _player 在 create 时已注入，_ready 时 @onready 就绪后再填充内容
	_populate()

func _setup_scroll():
	if not _panel or not _content:
		return
	_scroll_bar = VScrollBar.new()
	_scroll_bar.name = "ScrollBar"
	_scroll_bar.anchor_left = 1.0
	_scroll_bar.anchor_top = 0.0
	_scroll_bar.anchor_right = 1.0
	_scroll_bar.anchor_bottom = 1.0
	_scroll_bar.offset_left = -18.0
	_scroll_bar.offset_top = 44.0
	_scroll_bar.offset_right = -6.0
	_scroll_bar.offset_bottom = -12.0
	_scroll_bar.step = 24.0
	_scroll_bar.visible = false
	_scroll_bar.value_changed.connect(func(v: float):
		_scroll_offset = v
		_apply_scroll_position()
	)
	_panel.add_child(_scroll_bar)
	_panel.gui_input.connect(_on_panel_input)
	_content.minimum_size_changed.connect(_sync_scroll)

func _on_panel_input(event: InputEvent):
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_scroll_by(-42.0)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_scroll_by(42.0)
			get_viewport().set_input_as_handled()

func _scroll_by(delta: float):
	if not _scroll_bar or not _scroll_bar.visible:
		return
	_scroll_bar.value = clampf(_scroll_offset + delta, 0.0, maxf(0.0, _scroll_bar.max_value - _scroll_bar.page))

func _sync_scroll():
	if not is_instance_valid(_panel) or not is_instance_valid(_content) or not is_instance_valid(_scroll_bar):
		return
	var view_h := maxf(1.0, _panel.size.y - _CONTENT_TOP_PAD - _CONTENT_BOTTOM_PAD)
	var content_h := _content.get_combined_minimum_size().y
	var max_scroll := maxf(0.0, content_h - view_h)
	_scroll_bar.visible = max_scroll > 2.0
	_scroll_bar.min_value = 0.0
	_scroll_bar.max_value = maxf(view_h, content_h)
	_scroll_bar.page = view_h
	_scroll_offset = clampf(_scroll_offset, 0.0, max_scroll)
	_scroll_bar.set_value_no_signal(_scroll_offset)
	_apply_scroll_position()

func _apply_scroll_position():
	if not is_instance_valid(_content):
		return
	var top := _CONTENT_TOP_PAD - _scroll_offset
	_content.offset_top = top
	_content.offset_bottom = top + _content.get_combined_minimum_size().y

func _populate():
	if not _player:
		return

	_avatar_label.text = GeneralData.get_avatar(_player.general_name)
	_name_label.text = _player.player_name
	_general_label.text = "武将：%s · %s" % [_player.general_name, PlayerObservation.gender_label(_player.gender)]
	_hp_label.text = "体力：%d/%d" % [_player.hp, _player.max_hp]
	var visible_identity := PlayerObservation.visible_identity(_player, _viewer)
	if _player.identity == "":
		_identity_label.text = "身份：无"
	elif visible_identity != "":
		_identity_label.text = "身份：%s" % visible_identity
	else:
		_identity_label.text = "身份：？"
	_identity_label.add_theme_color_override("font_color", UiTheme.identity_color(visible_identity))
	_scroll_offset = 0.0
	call_deferred("_sync_scroll")

	# 技能区：显示武将技能（稻草人无技能）；布鲁斯·萨维奇的【下跪】/安普提的【苕】/史蒂芬的【装逼】可点击发动
	_clear_container(_skills_container)
	var sep = HSeparator.new()
	_skills_container.add_child(sep)
	var skills = GeneralData.get_skills(_player.general_name).duplicate()
	if skills.is_empty():
		if _player.has_philipp_han():
			skills.append("【下番】弃一张手牌，下次回合开始获得番。出牌阶段可弃番回复体力。")
		if _player.has_philipp_lantern():
			skills.append("【九莲宝灯】出牌阶段可支付9点体力封锁一名角色。")
		if _player.has_tony_basketball():
			skills.append("【篮球】出牌阶段，可弃一张手牌获得1个篮球标记，或将至少1个篮球标记交给一名其他角色并使其进入【打球】状态。")
		if _player.has_tony_match():
			skills.append("【篮球比赛】出牌阶段一轮限一次，除你外所有参赛角色均【打球】时，发动篮球比赛。")
		if _player.has_christine_yourong():
			skills.append("【有容】摸牌阶段可多摸一张牌；若发动且本回合未使用【èi】，回合结束阶段失去1点体力。")
		if _player.has_christine_ei():
			skills.append("【èi】同区其他角色使用非锁定/非觉醒/非限定技时，可弃1张手牌或失1体力使其本回合失效。")
	if skills.is_empty() and _player.general_name == "桑尼·泰姆":
		if _player.has_sunny_time_timeweave():
			skills.append("【时光交错】锁定技，可跳过本回合并在其他角色回合结束后插入成为其下家；每轮须且仅拥有1个普通回合。")
		if _player.has_sunny_time_phase_dive():
			skills.append("【相位俯冲】回合开始阶段可选：1.本回合决斗不可响应且距离≤3（对杰基仍须先出2杀）；2.本回合决斗伤害+1。")
		if _player.has_sunny_time_fracture():
			skills.append("【时空断裂】锁定技，同区正式玩家死亡时，你立即获得1个额外回合（打断外层结算）。")
	if skills.is_empty() and _player.general_name == "蒂姆·斯哈":
		if _player.has_tim_breath():
			skills.append("【呼吸】同区其他角色发动有明确结算的武将技能（含锁定/觉醒/限定技）后，可与之拼点：赢则对其用1张牌或造成1点伤害；输则成为目标之一或失去1点体力。")
		if _player.has_tim_penalty():
			skills.append("【惩罚游戏】出牌阶段限一次，选择含你在内的X名同区非下跪/未封锁存活角色（含显形火龙，X≥2）猜拳至唯一输家，其下一轮装备失效。")
	if skills.is_empty() and _player.general_name == "杰克·伯德":
		if _player.has_jack_bird_fear():
			skills.append("【大家都怕我】除你外同区角色受到伤害时（防伤判定后），你可成为该伤害来源并保留已算定数值。")
		if _player.has_jack_bird_math_rep():
			skills.append("【数学课代表】锁定技，坐骑区额外+1马位；受伤回合开始使他人至你距+√2；距你≥5可不中南蛮/万箭，≥64可只中过河拆桥或麒麟弓杀。")
		if _player.has_jack_bird_calc():
			skills.append("【数学计算】出牌阶段将X张手牌（1/1/2/2/3/4）置于非暗置坐骑并选择一项计算（加法/减法/乘法/除法/乘方/开方）。")
		if _player.has_jack_bird_blood():
			skills.append("【血之计算】出牌阶段失去1点体力上限，令一张非暗置坐骑获得最多3项未选【数学计算】。")
	if skills.is_empty() and _player.general_name == "卢卡斯·托克":
		if _player.has_lucas_interject():
			skills.append("【等一下听我说】任意时刻（他人出牌阶段空闲或任意角色各阶段切换间隙，不中断结算且不在回合结束不屈结算期间）可在当前回合独立额度内主动出牌。")
		if _player.has_lucas_buqu():
			skills.append("【不屈】锁定技，你在一个回合内受到的所有伤害延至该回合结束阶段，以最后一段的来源和属性合并为一次伤害结算；当前回合角色提前最终死亡则无源结算。")
	if not _player.henry_skills.is_empty():
		for hsk in _player.henry_skills:
			match hsk:
				"屈人之威":
					skills.append("☆【屈人之威】拼点失败时可要求重拼（不因自重拼失败再发）。")
				"屈人之威·升":
					skills.append("☆【屈人之威·升】拼点失败时可先摸 1 张牌再要求重拼（不因自重拼失败再发）。")
				"蓄意轰拳":
					skills.append("☆【蓄意轰拳】受到伤害后，可立刻对伤害来源使用 1 张无视距离的【杀】。")
				"蓄意轰拳·升":
					skills.append("☆【蓄意轰拳·升】受到伤害后，可立刻对伤害来源使用附加本次伤害值且无视距离的【杀】。")
				"强首裂颅":
					skills.append("☆【强首裂颅】出牌阶段限一次，指定两名有手牌的非己角色同时秘密选是否出【杀】（0出摸1；1出摸2伤2；2出拼点输者翻面）。")
				"叹为观止":
					skills.append("☆【叹为观止】%s装备位降至 0 时立即摸 2 张牌并永久进入【叹为观止】状态。" % ("（已觉醒）" if _player.henry_tanwei_active else ""))
	if _viewer == _player and _player.has_steve_borrowed_skill("没用"):
		for skill in GeneralData.get_skills("麦克斯·欧尼斯特"):
			if skill.begins_with("【没用】"):
				skills.append(skill)
				break
	if _viewer == _player and _player.has_steve_borrowed_skill("下跪"):
		for skill in GeneralData.get_skills("布鲁斯·萨维奇"):
			if skill.begins_with("【下跪】"):
				skills.append(skill)
				break
	if _viewer == _player and _player.has_steve_borrowed_skill("Gay"):
		for skill in GeneralData.get_skills("比尔·盖伊"):
			if skill.begins_with("【Gay】"):
				skills.append(skill)
				break
	if skills.is_empty():
		var skill_label = Label.new()
		var status = GeneralData.get_implementation_status(_player.general_name)
		if status == "metadata_only" or status == "deferred":
			skill_label.text = "技能尚未实装；规则见知识手册第%s节" % GeneralData.get_handbook_section(_player.general_name)
		else:
			skill_label.text = "%s 没有技能" % _player.general_name
		skill_label.add_theme_color_override("font_color", Color(0.6, 0.6, 0.7))
		_skills_container.add_child(skill_label)
	else:
		for sk in skills:
			# 【下跪】：可点击的按钮（发动/解除/已使用提示）
			if sk.begins_with("【下跪】"):
				_add_skill_btn("下跪", sk)
			# 【苕】：可点击的按钮（暗置 / 明置 / 替换）
			elif sk.begins_with("【苕】"):
				_add_skill_btn("苕", sk)
			# 【装逼】：可点击的按钮（出牌阶段发动，选目标后拼点）
			elif sk.begins_with("【装逼】"):
				_add_skill_btn("装逼", sk)
			# 【校园霸主】：可点击的按钮（出牌阶段发动，选一名角色拼点）
			elif sk.begins_with("【校园霸主】"):
				_add_skill_btn("校园霸主", sk)
			# 【没用】：可点击的按钮（出牌阶段发动，选两名角色交换装备区域）
			elif sk.begins_with("【没用】"):
				_add_skill_btn("没用", sk)
			# 【Gay】：可点击的按钮（出牌阶段限一次，弃 X 张手牌双方回血）
			elif sk.begins_with("【Gay】"):
				_add_skill_btn("Gay", sk)
			elif _mountain_skills_enabled and (sk.begins_with("【护山】") or sk.begins_with("【移山】") or sk.begins_with("【聚山】")):
				_add_skill_btn(sk.substr(1, 2), sk)
			elif _farming_skills_enabled and _viewer == _player and sk.begins_with("【种田】"):
				_add_skill_btn("种田", sk)
			elif _filming_skills_enabled and _viewer == _player and sk.begins_with("【拍片】"):
				_add_skill_btn("拍片", sk)
			elif _spy_skills_enabled and _viewer == _player and sk.begins_with("【间谍】"):
				_add_skill_btn("间谍", sk + ("（已使用）" if _player.spy_used else ""))
				_skills_container.get_child(_skills_container.get_child_count()-1).disabled = _player.spy_used
			elif _viewer == _player and _player.has_philipp_lantern() and sk.begins_with("【九莲宝灯】"):
				_add_skill_btn("九莲宝灯", sk)
			elif _viewer == _player and _player.has_philipp_han() and sk.begins_with("【下番】"):
				_add_skill_btn("下番", sk)
			elif _viewer == _player and _player.has_tony_basketball() and sk.begins_with("【篮球】"):
				_add_skill_btn("篮球", sk)
			elif _viewer == _player and _player.has_tony_match() and sk.begins_with("【篮球比赛】"):
				_add_skill_btn("篮球比赛", sk)
			elif _viewer == _player and _player.has_benny_follower_skill() and sk.begins_with("【信徒】"):
				_add_skill_btn("信徒", sk)
			elif _viewer == _player and _player.has_benny_speech_skill() and sk.begins_with("【科学演讲】"):
				_add_skill_btn("科学演讲", sk)
			elif _viewer == _player and _player.has_tim_penalty() and sk.begins_with("【惩罚游戏】"):
				_add_skill_btn("惩罚游戏", sk)
			elif _viewer == _player and _player.has_jack_bird_calc() and sk.begins_with("【数学计算】"):
				_add_skill_btn("数学计算", sk)
			elif _viewer == _player and _player.has_jack_bird_blood() and sk.begins_with("【血之计算】"):
				_add_skill_btn("血之计算", sk)
			elif _viewer == _player and _player.has_henry_haoqing() and sk.begins_with("【沙场豪情】"):
				_add_skill_btn("沙场豪情", sk)
			elif _viewer == _player and _player.has_henry_youbei() and sk.begins_with("【有备而来】"):
				_add_skill_btn("有备而来", sk)
			elif _viewer == _player and _player.has_henry_qiangshou() and sk.begins_with("☆【强首裂颅】"):
				_add_skill_btn("强首裂颅", sk)
			elif _viewer == _player and _player.has_simba_deeds() and sk.begins_with("【做好事】"):
				_add_skill_btn("做好事", sk)
			elif _viewer == _player and _player.has_jiegui() and sk.begins_with("【姐贵】"):
				_add_skill_btn("姐贵", sk)
			elif _viewer == _player and _player.has_tom_pengyu() and sk.begins_with("【我是朱芃宇】"):
				_add_skill_btn(Player.TOM_PENGYU, sk)
			elif _viewer == _player and _player.has_sally_woman() and sk.begins_with("【女人】"):
				_add_skill_btn("女人", sk)
			elif _viewer == _player and SallySmokingState.enabled(_player) and (sk.begins_with("【抽烟】") or (sk.begins_with("【肺部手术】") and _player.sally_surgery_enabled)):
				_add_sally_turn_skill("抽烟" if sk.begins_with("【抽烟】") else "肺部手术",sk)
			# 【无谋】：下跪状态下技能失效 → 灰色
			elif sk.begins_with("【无谋】") and _player.general_name == "布鲁斯·萨维奇" and _player.kneeling:
				_add_skill_label(sk, Color(0.55, 0.55, 0.6))
			else:
				_add_skill_label(sk, Color(0.9, 0.9, 0.7))

	# Private metadata fixtures retain the same three actions before publication.
	if skills.is_empty() and _mountain_skills_enabled and _player.general_name == "吉姆·芒顿":
		_add_skill_btn("护山", "【护山】出牌阶段限一次，弃置一张手牌，使一座山恢复至体力上限（满血也可发动）")
		_add_skill_btn("移山", "【移山】出牌阶段限一次，弃置一张手牌，将一座山移至另一个间隔")
		_add_skill_btn("聚山", "【聚山】出牌阶段限一次，弃置一张手牌，使较少侧玩家回复1体力，或使较多侧玩家失去1体力")

	# 装备区：只显示名字，悬停浮现效果描述；顺序 = 武器 → 防具 → 坐骑
	if _viewer == _player and _player.has_steve_borrowed_skill("惩罚游戏"):
		_add_skill_btn("惩罚游戏", "【惩罚游戏】出牌阶段限一次，选择含你在内的同区角色猜拳，唯一输家的装备效果暂停一轮")
	if _viewer == _player and _player.has_steve_borrowed_skill("科学演讲"):
		_add_skill_btn("科学演讲", "【科学演讲】出牌阶段限一次，只统计、选择和清除自己施加的信徒")
	if _viewer == _player and _player.has_steve_borrowed_skill("校园霸主"):
		_add_skill_btn("校园霸主", "【校园霸主】双方各弃一张手牌并拼点，赢家对输家造成1点伤害")
	if _viewer == _player and _player.has_steve_borrowed_skill("装逼") \
			and not skills.any(func(text): return String(text).begins_with("【装逼】")):
		_add_skill_btn("装逼", "【装逼】出牌阶段，弃一张手牌并与至少一名有手牌角色拼点，赢至少一半时令输家各受1点伤害")
	if _viewer == _player and _player.has_steve_borrowed_skill("信徒"):
		_add_skill_btn("信徒", "【信徒】出牌阶段弃置1张手牌，使另一名合法角色成为你的信徒")
	if _viewer == _player and _player.has_steve_borrowed_skill("苕"):
		_add_skill_btn("苕", "【苕】暗置同类装备，或声明已有暗置装备的具体名称")
	if _viewer == _player and _player.has_steve_borrowed_skill("篮球"):
		_add_skill_btn("篮球", "【篮球】出牌阶段，弃置一张手牌获得标记，或将自己的篮球标记交给其他角色")
	if _viewer == _player and _player.has_steve_borrowed_skill("下番") \
			and not skills.any(func(text): return String(text).begins_with("【下番】")):
		_add_skill_btn("下番", "【下番】弃一张手牌，下次回合开始获得番；或出牌阶段弃番回复体力")
	if _viewer == _player and _player.has_steve_borrowed_skill("九莲宝灯") \
			and not skills.any(func(text): return String(text).begins_with("【九莲宝灯】")):
		_add_skill_btn("九莲宝灯", "【九莲宝灯】出牌阶段可支付9点体力封锁一名角色。")
	if _spy_skills_enabled and _viewer == _player and _player.has_steve_borrowed_skill("间谍"):
		_add_skill_btn("间谍", "【间谍】限定技，出牌阶段交换两名非主公角色的身份" + ("（已使用）" if _player.spy_used else ""))
		_skills_container.get_child(_skills_container.get_child_count()-1).disabled = _player.spy_used
	if _filming_skills_enabled and _viewer == _player and _player.has_steve_borrowed_skill("拍片") \
			and not skills.any(func(text): return String(text).begins_with("【拍片】")):
		_add_skill_btn("拍片", "【拍片】出牌阶段限一次，弃一张手牌并猜拳")
	if _farming_skills_enabled and _viewer == _player and _player.has_steve_borrowed_skill("种田") \
			and not skills.any(func(text): return String(text).begins_with("【种田】")):
		_add_skill_btn("种田", "【种田】出牌阶段弃置两张手牌，将一块空田升级为好田")
	if _mountain_skills_enabled and _viewer == _player:
		if _player.has_steve_borrowed_skill("护山") and not skills.any(func(text): return String(text).begins_with("【护山】")):
			_add_skill_btn("护山", "【护山】出牌阶段限一次，弃置一张手牌，使一座山恢复至体力上限")
		if _player.has_steve_borrowed_skill("移山") and not skills.any(func(text): return String(text).begins_with("【移山】")):
			_add_skill_btn("移山", "【移山】出牌阶段限一次，弃置一张手牌，将一座山移至另一个间隔")
		if _player.has_steve_borrowed_skill("聚山") and not skills.any(func(text): return String(text).begins_with("【聚山】")):
			_add_skill_btn("聚山", "【聚山】出牌阶段限一次，弃置一张手牌，使较少侧回血或较多侧失血")
	if (skills.is_empty() or _player.has_steve_learning()) and _viewer == _player and _player.has_jiegui() \
			and not skills.any(func(text): return String(text).begins_with("【姐贵】")):
		_add_skill_btn("姐贵", "【姐贵】出牌阶段，主动弃置自己的一件装备；无武器牌时视为装备雌雄双股剑")
	if _viewer == _player and _player.has_steve_borrowed_skill(Player.TOM_PENGYU):
		_add_skill_btn(Player.TOM_PENGYU, "【我是朱芃宇】出牌阶段，失去1点体力上限并选择一名角色，随后翻面")
	if _viewer == _player and _player.has_sally_woman() and (skills.is_empty() or _player.has_steve_learning()) \
			and not skills.any(func(text): return String(text).begins_with("【女人】")):
		_add_skill_btn("女人", "【女人】出牌阶段，弃置1张手牌，使一名其他角色变为女性")
	if (skills.is_empty() or _player.has_steve_learning()) and _viewer == _player:
		if SallySmokingState.has_smoking_skill(_player) \
				and not skills.any(func(text): return String(text).begins_with("【抽烟】")):
			_add_sally_turn_skill("抽烟", "【抽烟】女性时，本人完整回合的出牌阶段发动；获赠阶段不能发动")
		if SallySmokingState.has_surgery_skill(_player) \
				and not skills.any(func(text): return String(text).begins_with("【肺部手术】")):
			_add_sally_turn_skill("肺部手术", "【肺部手术】累计抽烟三次后，本人完整回合出牌阶段弃置1手牌；获赠阶段不能发动")
	if ((skills.is_empty() and _player.general_name == "辛巴·古德曼") or _player.has_steve_borrowed_skill("做好事")) \
			and _viewer == _player and _player.has_simba_deeds() \
			and not skills.any(func(text): return String(text).begins_with("【做好事】")):
		_add_skill_btn("做好事", "【做好事】失去1体力，令另一名角色获得1额外体力及1好事标记")
	if skills.is_empty() and _viewer == _player and _player.has_jack_bird_calc():
		_add_skill_btn("数学计算", "【数学计算】出牌阶段将X张手牌置于非暗置坐骑上并选一项【数学计算】")
	if skills.is_empty() and _viewer == _player and _player.has_jack_bird_blood():
		_add_skill_btn("血之计算", "【血之计算】出牌阶段失去1点体力上限，令一张非暗置坐骑获得最多3项【数学计算】")
	if _viewer == _player and _player.has_steve_borrowed_skill("沙场豪情") \
			and not skills.any(func(text): return String(text).begins_with("【沙场豪情】")):
		_add_skill_btn("沙场豪情", "【沙场豪情】出牌阶段限一次，可将任意体力上限与装备栏数目互换")
	if _viewer == _player and _player.has_steve_borrowed_skill("有备而来") \
			and not skills.any(func(text): return String(text).begins_with("【有备而来】")):
		_add_skill_btn("有备而来", "【有备而来】出牌阶段弃置装备位以获得或升级☆技能")
	if _viewer == _player and _player.has_henry_qiangshou() \
			and not skills.any(func(text): return String(text).begins_with("☆【强首裂颅】")):
		_add_skill_btn("强首裂颅", "☆【强首裂颅】出牌阶段限一次，指定两名有手牌的非己角色秘密决定是否出【杀】")

	_clear_container(_equip_container)
	var equip_rows := 0
	if _player.henry_universal_slots_active:
		for s in _player.available_equip_slots():
			if _player.equipment.has(s):
				var esub: int = int(_player.equipment[s])
				var label_txt := "%s：%s" % [Player.slot_display_name(s), CardData.get_type_name(esub)]
				var mcard = _player.get_equipment_card(s, false)
				if mcard != null and mcard.math_enchant_count() > 0:
					label_txt += " [%s]" % "、".join(mcard.math_enchant_types())
				_add_equip_row(esub, label_txt, CardData.get_description(esub))
				equip_rows += 1
	else:
		if _player.equipment.has("weapon"):
			var wsub = _player.equipment["weapon"]
			if wsub == CardData.CardSubType.HIDDEN_EQUIPMENT:
				_add_equip_row(wsub, "武器：一件装备（暗置）", "暗置装备：点击技能【苕】可明置为具体装备")
			else:
				_add_equip_row(wsub, "武器：%s" % CardData.get_type_name(wsub), CardData.get_description(wsub))
			equip_rows += 1
		if _player.equipment.has("armor"):
			var asub = _player.equipment["armor"]
			if asub == CardData.CardSubType.HIDDEN_EQUIPMENT:
				_add_equip_row(asub, "护甲：一件装备（暗置）", "暗置装备：点击技能【苕】可明置为具体装备")
			else:
				_add_equip_row(asub, "护甲：%s" % CardData.get_type_name(asub), CardData.get_description(asub))
			equip_rows += 1
		# 坐骑统计（按类型计数，保持 +1/-1/劣马 顺序，支持第 5 坐骑槽与【数学计算】附魔明细）
		var mount_counts := {}
		var mount_enchant_rows: Array[String] = []
		for s in _player.available_mount_slots():
			if _player.equipment.has(s):
				var msub = _player.equipment[s]
				mount_counts[msub] = mount_counts.get(msub, 0) + 1
				var mcard = _player.get_equipment_card(s, false)
				if mcard != null and mcard.math_enchant_count() > 0:
					mount_enchant_rows.append("%s：%s [%s]" % [Player.slot_display_name(s), CardData.get_type_name(msub), "、".join(mcard.math_enchant_types())])
		if not mount_counts.is_empty():
			var parts: Array[String] = []
			var tip_parts: Array[String] = []
			if mount_counts.has(CardData.CardSubType.HIDDEN_EQUIPMENT):
				parts.append("一件装备（暗置） ×%d" % mount_counts[CardData.CardSubType.HIDDEN_EQUIPMENT])
				tip_parts.append("暗置装备：点击技能【苕】可明置为具体装备")
			for msub in [CardData.CardSubType.MOUNT_PLUS, CardData.CardSubType.MOUNT_MINUS, CardData.CardSubType.MULE_MINUS, CardData.CardSubType.MULE_PLUS]:
				if mount_counts.has(msub):
					parts.append("%s ×%d" % [CardData.get_type_name(msub), mount_counts[msub]])
					tip_parts.append("%s：%s" % [CardData.get_type_name(msub), CardData.get_description(msub)])
			_add_equip_row(-1, "坐骑：" + " / ".join(parts), "\n".join(tip_parts))
			for erow in mount_enchant_rows:
				_add_equip_row(-1, "  · " + erow, "附魔计算：%s" % erow)
			equip_rows += 1
	if equip_rows == 0:
		var empty = Label.new()
		empty.text = "（无装备）"
		empty.add_theme_color_override("font_color", Color(0.6, 0.6, 0.7))
		_equip_container.add_child(empty)

	# 状态（铁索连环、酒、技能buff等）
	_clear_container(_status_container)
	var has_status = false

	if _player.chained:
		var chain_status = Label.new()
		chain_status.text = "🔗 铁索连环（受属性伤害后传导）"
		chain_status.add_theme_color_override("font_color", Color(0.6, 0.9, 0.8))
		chain_status.add_theme_font_size_override("font_size", 14)
		_status_container.add_child(chain_status)
		has_status = true

	if _player.facedown or _player.general_name == Player.TOM_GENERAL:
		var facedown_status = Label.new()
		facedown_status.text = "🃏 武将牌反面（下个回合开始前翻回，回合被跳过）"
		if _player.general_name == Player.TOM_GENERAL:
			facedown_status.text = "反面形态 · 【双籍人】【我是朱芃宇】" if _player.facedown else "正面形态 · 【双籍人】【我是朱凡芃】"
		facedown_status.add_theme_color_override("font_color", Color(0.9, 0.7, 0.9))
		facedown_status.add_theme_font_size_override("font_size", 14)
		_status_container.add_child(facedown_status)
		has_status = true

	if _player.kneeling:
		var kneel_status = Label.new()
		kneel_status.text = "🙇 下跪状态（不会成为任何效果的目标，无法使用或打出任何牌，手牌上限固定为 5）"
		if _viewer == _player and _player.general_name == "史蒂夫·UB":
			if _player.steve_kneel_relearn_window:
				kneel_status.text += "\n已学回【下跪】，可主动解除。"
			elif not _player.has_kneel_skill():
				kneel_status.text += "\n重新学到【下跪】后可解除。"
		kneel_status.add_theme_color_override("font_color", Color(0.75, 0.85, 1.0))
		kneel_status.add_theme_font_size_override("font_size", 14)
		_status_container.add_child(kneel_status)
		has_status = true

	# 觉醒状态（史蒂芬·彼特先斯）
	if _player.awoken:
		var awake_status = Label.new()
		var desc = "不能成为【杀】的目标" if _player.awake_choice == 1 else ("不能成为【决斗】的目标" if _player.awake_choice == 2 else "不能成为【南蛮入侵】和【万箭齐发】的目标")
		awake_status.text = "🌟 已觉醒（%s）" % desc
		awake_status.add_theme_color_override("font_color", Color(1.0, 0.9, 0.5))
		awake_status.add_theme_font_size_override("font_size", 14)
		_status_container.add_child(awake_status)
		has_status = true

	if _wine_stacks > 0:
		var wine_status = Label.new()
		wine_status.text = "🍺 酒（下一张杀伤害+%d）" % _wine_stacks
		wine_status.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
		wine_status.add_theme_font_size_override("font_size", 14)
		_status_container.add_child(wine_status)
		has_status = true

	var status_labels = PlayerObservation.sally_labels(PlayerObservation.sally_status(_player))
	status_labels.append_array(PlayerObservation.nathaniel_labels(PlayerObservation.nathaniel_status(_player)))
	status_labels.append_array(PlayerObservation.steve_labels(PlayerObservation.steve_status(_player)))
	status_labels.append_array(PlayerObservation.henry_labels(PlayerObservation.henry_status(_player)))
	for text in status_labels:
		var state_label = Label.new()
		state_label.text = text
		_status_container.add_child(state_label)
		has_status = true

	if _player.has_playing_basketball_status():
		var ball_status = Label.new()
		ball_status.text = "🏀 打球状态"
		_status_container.add_child(ball_status)
		has_status = true

	if _player.tim_equip_nullified:
		var equip_null_status = Label.new()
		equip_null_status.text = "🚫 装备失效（惩罚游戏：一轮内所有装备效果失效，原牌保留）"
		equip_null_status.add_theme_color_override("font_color", Color(1.0, 0.55, 0.55))
		_status_container.add_child(equip_null_status)
		has_status = true

	if _player.has_active_jack_bird_sqrt2():
		var sqrt2_status = Label.new()
		sqrt2_status.text = "📐 数学课代表：本轮他人至你距离 +√2"
		sqrt2_status.add_theme_color_override("font_color", Color(0.6, 0.9, 1.0))
		_status_container.add_child(sqrt2_status)
		has_status = true
	var buqu_pending := _player.pending_buqu_amount()
	if buqu_pending > 0:
		var buqu_status = Label.new()
		buqu_status.text = "⚖ 不屈累计伤害：%d" % buqu_pending
		buqu_status.add_theme_color_override("font_color", Color(1.0, 0.7, 0.45))
		_status_container.add_child(buqu_status)
		has_status = true

	var ei_disabled = _player.active_ei_disabled_skills()
	if not ei_disabled.is_empty():
		var ei_status = Label.new()
		ei_status.text = "🚫 本回合失效技能：" + "、".join(ei_disabled)
		_status_container.add_child(ei_status)
		has_status = true

	if not has_status:
		var empty = Label.new()
		empty.text = "（无）"
		empty.add_theme_color_override("font_color", Color(0.6, 0.6, 0.7))
		_status_container.add_child(empty)

	# 标记：贤者标记 + 判定区延时锦囊
	_clear_container(_marks_container)
	var has_marks := false
	if _player.philipp_sealed:
		var sealed = Label.new()
		sealed.text = "九莲宝灯封锁"
		_marks_container.add_child(sealed)
		has_marks = true
	if _player.has_philipp_han() or _player.philipp_han_marks > 0 or _player.philipp_han_pending_marks > 0:
		var han = Label.new()
		han.text = "番：%d（待到账%d）" % [_player.philipp_han_marks, _player.philipp_han_pending_marks]
		_marks_container.add_child(han)
		has_marks = true
	if _player.has_simba_tuanfei() or _player.tuanfei_extra_draws > 0:
		var fee = Label.new()
		fee.text = "团费累计：%d（本轮保留，轮末清零）" % _player.tuanfei_extra_draws
		_marks_container.add_child(fee)
		has_marks = true
	if _player.total_good_deed_marks() > 0:
		var deeds = Label.new()
		deeds.text = "好事：%d" % _player.total_good_deed_marks()
		_marks_container.add_child(deeds)
		has_marks = true
	if _player.total_basketball_marks() > 0:
		var balls = Label.new()
		balls.text = "篮球：%d" % _player.total_basketball_marks()
		_marks_container.add_child(balls)
		has_marks = true
	if _player.prep_tokens > 0:
		var prep_label = Label.new()
		prep_label.text = "预习标记：%d" % _player.prep_tokens
		_marks_container.add_child(prep_label)
		has_marks = true
	if _player.sunny_time_phase_dive_mode > 0 and _player.has_sunny_time_phase_dive():
		var pd = Label.new()
		pd.text = "⚡ 相位俯冲：%s" % ("决斗不可响应且距≤3" if _player.sunny_time_phase_dive_mode == 1 else "决斗伤害+1")
		pd.add_theme_color_override("font_color", Color(0.6, 0.9, 1.0))
		_marks_container.add_child(pd)
		has_marks = true
	if (_player.jack_angle_enabled and _player.general_name == "杰克·安格") \
			or _player.has_jack_revenge() or _player.has_jack_gang() or _player.jack_prestige > 0:
		var prestige = Label.new()
		prestige.text = "威望：%d" % _player.jack_prestige
		_marks_container.add_child(prestige)
		has_marks = true
	if (_farming_skills_enabled and _player.general_name == "大卫·法米尔") \
			or _player.has_steve_borrowed_skill("种田") or _player.farm_empty_fields > 0 or _player.farm_good_fields > 0:
		var fields = Label.new()
		fields.text = "空田：%d  好田：%d" % [_player.farm_empty_fields, _player.farm_good_fields]
		_marks_container.add_child(fields)
		has_marks = true

	# 贤者标记（贤者的加护的拼点标记/激活状态）
	if _player.sage_tokens > 0 or _player.sage_activated:
		var sage_mark = Label.new()
		if _player.sage_activated:
			sage_mark.text = "🛡 贤者的加护（已激活：濒死时可弃所有牌复原武将牌并摸四张）"
		else:
			sage_mark.text = "🛡 贤者的加护（贤者标记 %d/3，出牌阶段弃一张手牌拼点赢可得）" % _player.sage_tokens
		sage_mark.add_theme_color_override("font_color", Color(0.9, 0.8, 0.5))
		sage_mark.add_theme_font_size_override("font_size", 14)
		_marks_container.add_child(sage_mark)
		has_marks = true

	if not _player.judgment_cards.is_empty():
		var j_title = Label.new()
		j_title.text = "⚖ 判定区（后放置的先判定）"
		j_title.add_theme_color_override("font_color", Color(1.0, 0.6, 0.4))
		j_title.add_theme_font_size_override("font_size", 14)
		_marks_container.add_child(j_title)
		for card in _player.judgment_cards:
			var j_label = Label.new()
			j_label.text = "  · %s" % card.card_name
			j_label.add_theme_color_override("font_color", Color(0.95, 0.8, 0.6))
			_marks_container.add_child(j_label)
		has_marks = true

	if not has_marks:
		var mark_label = Label.new()
		mark_label.text = "（暂无标记）"
		mark_label.add_theme_color_override("font_color", Color(0.6, 0.6, 0.7))
		_marks_container.add_child(mark_label)

	# 淡入
	modulate = Color(1, 1, 1, 0)
	var tween = create_tween()
	tween.tween_property(self, "modulate", Color.WHITE, 0.12)

func _clear_container(c: Container):
	for child in c.get_children():
		child.queue_free()

# 普通技能行（不可点击）
func _add_sally_turn_skill(key: String, description: String):
	if _sally_turn_actions_allowed:
		_add_skill_btn(key, description)
	else:
		_add_skill_label(description + "（仅本人完整回合的出牌阶段）", Color(0.65, 0.65, 0.7))

func _add_skill_label(sk: String, color: Color):
	var skill_label = Label.new()
	skill_label.text = "· %s" % sk
	skill_label.add_theme_color_override("font_color", color)
	skill_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	skill_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_skills_container.add_child(skill_label)

# 【下跪】技能行：可点击按钮（发动 / 解除 / 已使用提示）
func _add_skill_btn(skill_key: String, sk: String):
	var btn = Button.new()
	btn.text = "· %s" % sk
	btn.flat = true
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	btn.add_theme_font_size_override("font_size", 14)
	if skill_key == "下跪" and _player.kneel_used and not _player.kneeling:
		# 限定技已使用 → 灰色
		btn.add_theme_color_override("font_color", Color(0.55, 0.55, 0.6))
	elif skill_key == "下跪" and _player.kneeling:
		# 下跪状态中 → 高亮（点击可解除）
		btn.add_theme_color_override("font_color", Color(0.75, 0.85, 1.0))
	elif _player.general_name == "安普提·斯丢皮得" and _player.has_hidden_equip():
		# 【苕】已有暗置装备 → 点击可明置/替换
		btn.add_theme_color_override("font_color", Color(0.75, 0.85, 1.0))
	else:
		# 可发动 → 金色可点击
		btn.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	btn.pressed.connect(_on_skill_btn_pressed.bind(skill_key))
	_skills_container.add_child(btn)

func _on_skill_btn_pressed(skill_key: String):
	skill_clicked.emit(skill_key)

# 状态变化后刷新（下跪发动/解除后技能颜色、状态区需要更新）
func refresh():
	_populate()

# 装备行：只显示名字的按钮，悬停浮现效果描述；点击发出 equip_clicked（sub 为 -1 时不可点击）
func _add_equip_row(sub: int, label_text: String, tooltip_text: String):
	var btn = Button.new()
	btn.text = label_text
	btn.flat = true
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.add_theme_color_override("font_color", Color(0.9, 0.9, 0.6))
	btn.add_theme_font_size_override("font_size", 14)
	_equip_container.add_child(btn)
	if sub >= 0:
		btn.pressed.connect(_on_equip_btn_pressed.bind(sub))
	if tooltip_text != "":
		btn.mouse_entered.connect(_show_tooltip.bind(tooltip_text, btn))
		btn.mouse_exited.connect(_hide_tooltip)

func _on_equip_btn_pressed(sub: CardData.CardSubType):
	equip_clicked.emit(sub)

# ---- 悬停效果描述浮层 ----

func _show_tooltip(text: String, btn: Button):
	_tooltip_label.text = text
	_tooltip.visible = true
	# 位置：按钮右侧；右侧放不下则放左侧
	var btn_rect = btn.get_global_rect()
	var tsize = _tooltip.get_combined_minimum_size()
	var pos = btn_rect.position + Vector2(btn_rect.size.x + 8, -4)
	var vp_w = get_viewport_rect().size.x
	if pos.x + tsize.x > vp_w - 8:
		pos.x = btn_rect.position.x - tsize.x - 8
	_tooltip.position = pos

func _hide_tooltip():
	if _tooltip:
		_tooltip.visible = false

func _on_close():
	_dismiss()

func _on_bg_click(event: InputEvent):
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var panel_rect = $Panel.get_global_rect()
		if not panel_rect.has_point(get_global_mouse_position()):
			_dismiss()

func _dismiss():
	_hide_tooltip()
	var tween = create_tween()
	tween.tween_property(self, "modulate", Color(1, 1, 1, 0), 0.1)
	await tween.finished
	queue_free()
