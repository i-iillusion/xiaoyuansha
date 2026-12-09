extends Control

var session: LanSession
var body: VBoxContainer
var message: Label
var clock_label: Label
var pace_label: Label
var _screen := ""
var _game_shape := ""
var _submitted := ""
var _name := "玩家"
var _history_panel: ActionHistoryPanel
var _board: GridContainer
var _action_animation: ActionAnimation
var _animation_caption_slot: Control
var _animation_units: Array = []
var _animation_nodes: Dictionary = {}
var _action_dock: PanelContainer
var _dock_box: VBoxContainer

func _ready() -> void:
	session = LanSession.new()
	session.name = "Session" # RPC path is identical on host and clients.
	add_child(session)
	session.lobby_changed.connect(_lobby_changed)
	session.state_received.connect(_state_changed)
	session.notice.connect(func(text): message.text = text)
	var bg = ColorRect.new()
	bg.color = UiTheme.BG_DEEP
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]: margin.add_theme_constant_override("margin_" + side, 18)
	add_child(margin)
	var box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	margin.add_child(box)
	var top = HBoxContainer.new()
	box.add_child(top)
	var title = _label(top, "校园杀 · 局域网试玩")
	title.add_theme_font_size_override("font_size", 25)
	title.add_theme_color_override("font_color", UiTheme.ACCENT_GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clock_label = _label(top, "")
	clock_label.add_theme_color_override("font_color", UiTheme.ACCENT_BLUE)
	_button(top, "离开房间 / 返回主菜单", _leave)
	message = _label(box, "仅用于信任的局域网；请所有成员使用同一个试玩包。")
	message.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	pace_label = _label(box, "")
	pace_label.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	_animation_caption_slot = Control.new()
	_animation_caption_slot.custom_minimum_size.y = 52
	_animation_caption_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_animation_caption_slot.hide()
	box.add_child(_animation_caption_slot)
	_history_panel = ActionHistoryPanel.new()
	box.add_child(_history_panel)
	_history_panel.bind(session.history)
	_action_animation = ActionAnimation.new()
	_action_animation.anchor = _animation_anchor
	_action_animation.caption_area = _animation_caption_slot.get_global_rect
	_action_animation.unit_visible = func(id): return _animation_units.has(id)
	add_child(_action_animation)
	_history_panel.bind_animation(_action_animation)
	_history_panel.visible = false
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(scroll)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	scroll.add_child(body)
	_action_dock = PanelContainer.new()
	_action_dock.name = "LanActionDock"
	_action_dock.visible = false
	UiTheme.style_panel(_action_dock, UiTheme.SURFACE, UiTheme.BORDER_GOLD, 10, 1, 12, 8)
	box.add_child(_action_dock)
	_dock_box = VBoxContainer.new()
	_dock_box.add_theme_constant_override("separation", 6)
	_action_dock.add_child(_dock_box)
	_show_connection()
	get_viewport().size_changed.connect(_resize_board)
	print("[LAN] room ready · ", LanSession.PROTOCOL)

func _clear() -> void:
	_board = null
	_animation_nodes.clear()
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	if is_instance_valid(_dock_box):
		for child in _dock_box.get_children():
			_dock_box.remove_child(child)
			child.queue_free()

func _label(parent: Node, text: String) -> Label:
	var label = Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label

func _button(parent: Node, text: String, callback: Callable) -> Button:
	var button = Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(180, 42)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_button(button)
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

func _edit(parent: Node, hint: String, value: String) -> LineEdit:
	var input = LineEdit.new()
	input.placeholder_text = hint
	input.text = value
	input.custom_minimum_size = Vector2(320, 42)
	UiTheme.style_line_edit(input)
	parent.add_child(input)
	return input

func _show_connection() -> void:
	_action_animation.set_match("")
	_animation_caption_slot.hide()
	if is_instance_valid(_action_dock):
		_action_dock.visible = false
	pace_label.text = ""
	_history_panel.visible = false
	_screen = "connect"
	_clear()
	_label(body, "连接方式：一人创建房间，其余人在同一局域网输入房主IP加入。无需安装Godot。")
	var name_input = _edit(body, "你的昵称", _name)
	name_input.max_length = 24
	var address = _edit(body, "房主的局域网IPv4地址，例如192.168.1.20", "127.0.0.1")
	var port = _edit(body, "UDP端口", str(LanSession.DEFAULT_PORT))
	port.max_length = 5
	var mode = OptionButton.new()
	mode.name = "RoomModePicker"
	var modes = GameModes.catalog().filter(func(row): return row.playable)
	for entry in modes: mode.add_item("%d人%s" % [entry.count, GameModes.title(entry.mode)])
	for index in modes.size():
		if modes[index].mode == GameModes.FREE_FOR_ALL and modes[index].count == 2: mode.select(index)
	body.add_child(mode)
	_button(body, "创建房间（我是房主）", func():
		_name = name_input.text
		var entry = modes[mode.selected]
		var error = session.host(_name, entry.count, int(port.text), entry.mode)
		if error != OK: message.text = "创建失败：%s。检查端口是否被占用。" % error_string(error))
	_button(body, "加入房间", func():
		_name = name_input.text
		var error = session.join_room(address.text.strip_edges(), _name, int(port.text))
		message.text = "正在连接……" if error == OK else "连接参数错误：%s" % error_string(error))
	var addresses: Array[String] = []
	for ip in IP.get_local_addresses():
		if ":" not in ip and not ip.begins_with("127.") and not ip.begins_with("169.254."): addresses.append(ip)
	_label(body, "本机候选局域网地址：" + " / ".join(addresses))
	_label(body, "127.0.0.1仅供同一台电脑多开测试。其他电脑必须填写房主的局域网地址。\n若Windows询问网络权限，仅允许你信任的私有网络；不需要关闭防火墙或设置公网端口转发。")

func _lobby_changed(state: Dictionary) -> void:
	if state.is_empty():
		_show_connection()
		return
	if state.playing: return
	_action_animation.set_match("")
	_animation_caption_slot.hide()
	if is_instance_valid(_action_dock):
		_action_dock.visible = false
	pace_label.text = "房主AI速度：" + AiActionPacer.LABELS[session.pace] + " · 真人读条不变"
	_history_panel.visible = false
	_screen = "lobby"
	_game_shape = ""
	clock_label.text = ""
	_clear()
	_label(body, "房间：%d / %d 人 · %s" % [state.members.size(), state.count, GameModes.title(state.mode)])
	if multiplayer.is_server():
		var addresses: Array[String] = []
		for ip in IP.get_local_addresses():
			if ":" not in ip and not ip.begins_with("127.") and not ip.begins_with("169.254."): addresses.append(ip)
		_label(body, "让同伴加入：" + " / ".join(addresses) + " · UDP端口 %d" % session.port_number)
		var picker = OptionButton.new()
		picker.name = "HostPacePicker"
		for label in AiActionPacer.LABELS: picker.add_item(label)
		picker.select(session.pace)
		picker.item_selected.connect(func(index): session.set_pace(index))
		body.add_child(picker)
	var mine: Dictionary = {}
	for member in state.members:
		_label(body, "%s%s · %s · %s" % [member.name, "（房主）" if member.peer == 1 else "", member.general, "已准备" if member.ready else "未准备"])
		if member.peer == multiplayer.get_unique_id(): mine = member
	if mine.is_empty(): return
	var options = OptionButton.new()
	var names: Array[String] = ["随机", "稻草人"]
	names.append_array(LanSession.GENERALS)
	for general in names: options.add_item(general)
	options.select(names.find(mine.general))
	body.add_child(options)
	var skill_preview := PanelContainer.new()
	skill_preview.name = "LobbySkillPreview"
	UiTheme.style_panel(skill_preview, UiTheme.SURFACE, UiTheme.BORDER_SUBTLE, 8, 1, 12, 8)
	var skill_label := Label.new()
	skill_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	skill_label.add_theme_font_size_override("font_size", 15)
	skill_label.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	skill_preview.add_child(skill_label)
	var update_lobby_preview := func(gname: String):
		if gname == "随机":
			skill_label.text = "随机武将：开局从已实装武将池随机分配，不足时由资料武将补齐。"
		elif GeneralData.GENERALS.has(gname):
			var sks: Array = GeneralData.get_skills(gname)
			skill_label.text = "%s %s（体力 %d）：%s" % [GeneralData.get_avatar(gname), gname, GeneralData.get_max_hp(gname, state.count), "无技能" if sks.is_empty() else " ".join(sks)]
		else:
			skill_label.text = gname
	update_lobby_preview.call(mine.general)
	body.add_child(skill_preview)
	options.item_selected.connect(func(index):
		update_lobby_preview.call(names[index])
		session.choose(names[index], false))
	_button(body, "取消准备" if mine.ready else "准备", func(): session.choose(names[options.selected], not mine.ready))
	if multiplayer.is_server():
		var start = _button(body, "全部准备后开始", func():
			if not session.begin_match(): message.text = "请等人数齐全、每人准备，并确保非稻草人武将不重复。")
		start.disabled = state.members.size() != state.count
	_label(body, "%d名武将已有技能；随机池不足时补手册资料将，其技能尚未实装。稻草人可重复测试。\n中途断线中断本局，不自动托管、不判胜负；支持重新准备。" % LanSession.GENERALS.size())

func _send(token: String) -> void:
	if token.is_empty() or token == _submitted: return
	_submitted = token
	session.act(token)

func _state_changed(state: Dictionary) -> void:
	_animation_caption_slot.show()
	_action_animation.speed = state.get("pace", AiActionPacer.Speed.STANDARD)
	_action_animation.set_match(str(state.get("match", "")))
	_animation_units = state.get("animation_units", [])
	for entry in state.get("history", {}).get("entries", []): _action_animation.offer(entry)
	pace_label.text = "房主AI速度：" + AiActionPacer.LABELS[state.get("pace", AiActionPacer.Speed.STANDARD)] + " · 当前联机全是真人，不影响真人行动"
	_history_panel.visible = true
	_submitted = ""
	clock_label.text = str(state.clock)
	var shape = state.duplicate(true)
	shape.erase("clock")
	shape.erase("history") # Log refresh does not rebuild rule choices or scrolling.
	var fingerprint = var_to_str(shape)
	if _screen == "game" and fingerprint == _game_shape: return
	_screen = "game"
	_game_shape = fingerprint
	_clear()
	var me: Dictionary = state.players[int(state.actor)]
	_label(body, "你是 %d号 %s · %s · 身份：%s" % [int(state.actor) + 1, me.name, me.general, me.identity if me.identity != "" else "无"])
	if not state.ended:
		var acting = state.get("units", []).filter(func(unit): return unit.id == state.get("acting_unit", ""))
		var acting_name = "%d号" % [int(state.turn) + 1] if acting.is_empty() else "%s（%d号控制）" % [acting[0].name, acting[0].controller + 1]
		_label(body, "当前行动：%s" % acting_name if int(state.owner) < 0
			else "当前行动：%s · 当前窗口：%d号" % [acting_name, int(state.owner) + 1])
	var board = GridContainer.new()
	board.name = "PlayerBoard"
	_board = board
	board.columns = SeatLayout.columns(state.players.size(), get_viewport_rect().size.x - 36)
	body.add_child(board)
	for seat in state.get("space", range(state.players.size())):
		var player: Dictionary = state.players[seat]
		var text = "%d号 %s\n%s\n体力 %d/%d · 手牌 %d\n%s%s%s" % [int(player.seat) + 1, player.name, player.general,
			player.hp, player.max_hp, player.hand_count, "已阵亡 " if player.dead else "", "横置 " if player.chained else "", "翻面 " if player.facedown else ""]
		text += "\n身份：" + (player.identity if player.identity != "" else ("暗置" if state.mode != GameModes.FREE_FOR_ALL else "无"))
		if player.has("gender"):
			text += "\n性别：" + PlayerObservation.gender_label(player.gender)
		if player.general == Player.TOM_GENERAL:
			text += "\n反面形态 · 我是朱芃宇" if player.facedown else "\n正面形态 · 我是朱凡芃"
		for status in PlayerObservation.sally_labels(player.get("sally", {})):
			text += "\n" + status
		for status in PlayerObservation.nathaniel_labels(player.get("nathaniel", {})):
			text += "\n" + status
		for status in PlayerObservation.steve_labels(player.get("steve", {})):
			text += "\n" + status
		for status in PlayerObservation.henry_labels(player.get("henry", {})):
			text += "\n" + status
		var judgments: Array[String] = []
		for sub in player.judgments: judgments.append(CardData.get_type_name(int(sub)))
		text += "\n判定：" + ("、".join(judgments) if not judgments.is_empty() else "无")
		if player.kneeling: text += "\n下跪中"
		if player.dying: text += "\n濒死求救中"
		if int(player.prep) > 0: text += "\n预习标记：%d" % player.prep
		if int(player.wine) > 0: text += "\n酒：%d" % player.wine
		if player.get("philipp_sealed", false): text += "\n九莲宝灯封锁"
		if player.get("tim_equip_nullified", false): text += "\n🚫 装备失效（惩罚游戏）"
		if player.has("han"): text += "\n番：%d（待到账%d）" % [player.han, player.han_pending]
		if int(player.get("good_deed_marks", 0)) > 0: text += "\n好事：%d" % player.good_deed_marks
		if player.has("benny_follower_owner"): text += "\n信徒（%d号施加）" % (int(player.benny_follower_owner) + 1)
		if int(player.get("basketball_marks", 0)) > 0: text += "\n篮球：%d" % player.basketball_marks
		if player.has("jack_prestige"): text += "\n威望：%d" % player.jack_prestige
		if player.get("playing_basketball", false): text += "\n打球中"
		var ei_disabled: Array = player.get("ei_disabled_skills", [])
		if not ei_disabled.is_empty(): text += "\n本回合失效：" + "、".join(ei_disabled)
		var pd_mode: int = int(player.get("phase_dive_mode", 0))
		if pd_mode == 1: text += "\n相位俯冲：决斗不可响应/距≤3"
		elif pd_mode == 2: text += "\n相位俯冲：决斗伤害+1"
		if player.general == "辛巴·古德曼" or int(player.get("tuanfei_extra_draws", 0)) > 0: text += "\n团费累计：%d" % int(player.get("tuanfei_extra_draws", 0))
		if player.general == "克里斯·西弗" or int(player.get("eggs", 0)) > 0: text += "\n火龙蛋：%d" % int(player.get("eggs", 0))
		if player.general == "大卫·法米尔" or int(player.get("empty_fields", 0)) > 0 or int(player.get("good_fields", 0)) > 0: text += "\n空田：%d  好田：%d" % [int(player.get("empty_fields", 0)), int(player.get("good_fields", 0))]
		if int(player.get("buqu_pending", 0)) > 0: text += "\n不屈累计：%d" % int(player.buqu_pending)
		if player.get("jack_bird_sqrt2", false): text += "\n数学课代表：+√2"
		var mount_enchants: Dictionary = player.get("mount_enchants", {})
		for mslot in mount_enchants:
			var mtypes: Array = mount_enchants[mslot]
			text += "\n%s：%s" % [Player.slot_display_name(str(mslot)), "、".join(mtypes)]
		var token: String = state.targets.get(str(player.seat), "")
		var button = _button(board, text, func(): _send(token))
		button.set_meta("seat", int(player.seat))
		_animation_nodes[int(player.seat)] = button
		button.custom_minimum_size = Vector2(210, 140)
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.disabled = token.is_empty()
		var seat_border := UiTheme.BORDER_SUBTLE
		var seat_bg := UiTheme.SURFACE_ELEVATED
		if player.dead:
			seat_bg = Color(0.08, 0.09, 0.12, 0.72)
		elif not token.is_empty():
			seat_border = UiTheme.BORDER_GREEN
		elif int(player.seat) == int(state.turn):
			seat_border = UiTheme.BORDER_GOLD
		elif int(player.seat) == int(state.actor):
			seat_border = UiTheme.BORDER_BLUE
		UiTheme.style_button(button, seat_bg, seat_border, 10, 14, 10, 8)
		var hp_strip := ColorRect.new()
		hp_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hp_strip.anchor_left = 0.02
		hp_strip.anchor_top = 0.0
		hp_strip.anchor_bottom = 0.0
		hp_strip.offset_top = 2
		hp_strip.offset_bottom = 6
		var hp_ratio := clampf(float(player.hp) / float(maxi(1, int(player.max_hp))), 0.0, 1.0)
		hp_strip.anchor_right = 0.02 + 0.96 * hp_ratio
		hp_strip.color = UiTheme.ACCENT_GREEN if hp_ratio > 0.5 else (UiTheme.ACCENT_GOLD if hp_ratio > 0.25 else UiTheme.ACCENT_RED)
		button.add_child(hp_strip)
		var equipment: Array[String] = []
		for slot in player.equipment:
			var sub = player.equipment[slot]
			if sub != null:
				var line := Player.slot_display_name(str(slot)) + ": " + CardData.get_type_name(sub)
				if mount_enchants.has(slot):
					line += " [%s]" % "、".join(mount_enchants[slot])
				equipment.append(line)
		var skill_text = "技能尚未实装（资料武将）" if GeneralData.get_implementation_status(player.general) in ["metadata_only", "deferred"] else "\n".join(GeneralData.get_skills(player.general))
		button.tooltip_text = "\n".join(equipment) + "\n" + skill_text
	var units: Array = state.get("units", [])
	if not units.is_empty():
		_label(body,"圆桌位置："+TerrainObservation.describe(state.terrain_space,units))
		var unit_board = GridContainer.new()
		unit_board.name = "UnitBoard"
		unit_board.columns = SeatLayout.columns(units.size(), get_viewport_rect().size.x - 36)
		body.add_child(unit_board)
		for unit in units:
			var text = "%s · 召唤者%d号\n体力%d/%d · 手牌%d" % [unit.name, unit.summoner + 1, unit.hp, unit.max_hp, unit.hand_count]
			if unit.controller >= 0: text += "\n操作控制者%d号" % [unit.controller + 1]
			if unit.kind==UnitRegistry.Kind.MOUNTAIN: text += "\n位置："+TerrainObservation.location(unit.id,state.terrain_space,state.units)
			if unit.dying: text += "\n濒死中"
			if unit.facedown: text += "\n翻面"
			if unit.chained: text += "\n横置"
			if unit.wine > 0: text += "\n酒：%d" % unit.wine
			if int(unit.get("good_deed_marks", 0)) > 0: text += "\n好事：%d" % unit.good_deed_marks
			if unit.has("benny_follower_owner"): text += "\n信徒（%d号施加）" % (int(unit.benny_follower_owner) + 1)
			if int(unit.get("basketball_marks", 0)) > 0: text += "\n篮球：%d" % unit.basketball_marks
			if unit.get("playing_basketball", false): text += "\n打球中"
			if unit.get("tim_equip_nullified", false): text += "\n🚫 装备失效（惩罚游戏）"
			if unit.gender == "none": text += "\n无性别"
			var judgments: Array[String] = []
			for sub in unit.judgments: judgments.append(CardData.get_type_name(int(sub)))
			text += "\n判定：" + ("、".join(judgments) if not judgments.is_empty() else "无")
			var own: Array[String] = []
			for card in unit.own_cards: own.append("任意牌" if int(card.sub) < 0 else CardData.get_type_name(int(card.sub)))
			if not own.is_empty(): text += "\n你控制的单位手牌：" + "、".join(own)
			if unit.kind == UnitRegistry.Kind.FIRE_DRAGON or not str(state.targets.get(unit.id, "")).is_empty():
				var token: String = state.targets.get(unit.id, "")
				var button = _button(unit_board, text, func(): _send(token))
				button.set_meta("unit", unit.id)
				_animation_nodes[unit.id] = button
				button.custom_minimum_size = Vector2(240, 150)
				button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				button.disabled = token.is_empty()
				var equipment: Array[String] = []
				for slot in unit.equipment:
					if unit.equipment[slot] != null: equipment.append(str(slot) + ": " + CardData.get_type_name(int(unit.equipment[slot])))
				button.tooltip_text = "\n".join(equipment)
			else:
				var label := _label(unit_board, text)
				label.set_meta("unit", unit.id)
				_animation_nodes[unit.id] = label
	var cards: Array[String] = []
	for card in state.own_cards:
		cards.append("任意牌" if int(card.sub) < 0 else CardData.get_type_name(int(card.sub)))
	_label(body, "你的手牌：" + "、".join(cards))
	for row in state.get("shared_hands", []):
		_label(body, PlayerObservation.shared_hand_label(row))
	_label(body, str(state.status))
	if not str(state.notice).is_empty(): _label(body, str(state.notice))
	if state.ended:
		_label(body, "本局结束：" + str(state.winner))
		if multiplayer.is_server(): _button(body, "返回房间，再开一局", session.return_to_lobby)
		else: _label(body, "等待房主返回房间；也可离开返回主菜单。")
		return
	if not str(state.kneel).is_empty(): _button(body, "下跪 / 解除下跪", func(): _send(state.kneel))
	if not str(state.get("gang", "")).is_empty(): _button(body, "杠", func(): _send(state.gang))
	if not str(state.get("benny_tom", "")).is_empty():
		_button(body, "命令信徒发动【我是朱凡芃】", func(): _send(state.benny_tom))
	if not str(state.get("benny_dodge", "")).is_empty(): _button(body, "命令信徒出闪", func(): _send(state.benny_dodge))
	if not str(state.get("benny_strike", "")).is_empty(): _button(body, "命令信徒行动", func(): _send(state.benny_strike))
	if not str(state.get("lucas_interject", "")).is_empty(): _button(body, "等一下听我说", func(): _send(state.lucas_interject))
	for text in state.labels: _label(body, str(text))
	var actions = GridContainer.new()
	actions.columns = 3
	body.add_child(actions)
	for action in state.controls:
		var text: String = ("☑ " if action.pressed else "□ ") + action.text if action.toggle else action.text
		var button = _button(actions, text, func(): _send(action.id))
		button.disabled = action.disabled
		button.tooltip_text = action.hint
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_populate_action_dock(state, cards)

func _populate_action_dock(state: Dictionary, cards: Array[String]) -> void:
	if not is_instance_valid(_action_dock) or not is_instance_valid(_dock_box):
		return
	_action_dock.visible = true
	var hand_summary := Label.new()
	var card_text := "、".join(cards) if not cards.is_empty() else "空"
	hand_summary.text = "手牌(%d)：%s   |   %s" % [cards.size(), card_text, str(state.status)]
	hand_summary.add_theme_font_size_override("font_size", 14)
	hand_summary.add_theme_color_override("font_color", UiTheme.ACCENT_GOLD)
	hand_summary.clip_text = true
	_dock_box.add_child(hand_summary)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_dock_box.add_child(row)
	for action in state.controls:
		if action.disabled:
			continue
		var t: String = ("☑ " if action.pressed else "□ ") + action.text if action.toggle else action.text
		var qbtn := _button(row, t, func(): _send(action.id))
		qbtn.custom_minimum_size = Vector2(120, 38)
		qbtn.tooltip_text = action.hint
		UiTheme.style_button(qbtn, Color(0.17, 0.25, 0.36, 0.98), UiTheme.BORDER_GOLD, 8, 15, 10, 6)
	var skill_shortcuts := [
		["kneel", "下跪 / 解除下跪"],
		["gang", "杠"],
		["benny_tom", "命令信徒发动【我是朱凡芃】"],
		["benny_dodge", "命令信徒出闪"],
		["benny_strike", "命令信徒行动"],
		["lucas_interject", "等一下听我说"],
	]
	for spec in skill_shortcuts:
		var tok := str(state.get(spec[0], ""))
		if tok.is_empty():
			continue
		var sbtn := _button(row, spec[1], func(): _send(tok))
		sbtn.custom_minimum_size = Vector2(130, 38)
		UiTheme.style_button(sbtn, Color(0.24, 0.19, 0.13, 0.98), UiTheme.BORDER_GOLD, 8, 14, 10, 6)
	if row.get_child_count() == 0:
		var idle := Label.new()
		idle.text = "当前暂无可执行操作，等待窗口响应…"
		idle.add_theme_font_size_override("font_size", 14)
		idle.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
		row.add_child(idle)

func _resize_board() -> void:
	if is_instance_valid(_board) and not _board.is_queued_for_deletion():
		_board.columns = SeatLayout.columns(_board.get_child_count(), get_viewport_rect().size.x - 36)

func _animation_anchor(key: Variant) -> Rect2:
	var node: Control = _animation_nodes.get(key)
	if not is_instance_valid(node) or not node.is_visible_in_tree(): return Rect2()
	return node.get_global_rect().intersection(body.get_parent().get_global_rect())

func _leave() -> void:
	_action_animation.set_match("")
	session.close()
	get_tree().change_scene_to_file("res://Scenes/MainMenu.tscn")
