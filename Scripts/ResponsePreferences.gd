class_name ResponsePreferences
extends RefCounted

const CONFIG_PATH := "user://response_prefs.cfg"
const SECTION := "response"

const PERSISTENT_KEYS: Array[String] = [
	"skip_self_damage_sacrifice",
	"skip_self_kill_rescue",
	"skip_self_single_trick_nullification",
	"skip_self_group_trick_nullification",
	"skip_auto_sao_reveal_prompt",
]

const SESSION_KEYS: Array[String] = [
	"mute_all_sacrifice",
	"mute_all_nullification",
	"mute_other_rescue",
]

const ALL_KEYS: Array[String] = [
	"skip_self_damage_sacrifice",
	"skip_self_kill_rescue",
	"skip_self_single_trick_nullification",
	"skip_self_group_trick_nullification",
	"skip_auto_sao_reveal_prompt",
	"mute_all_sacrifice",
	"mute_all_nullification",
	"mute_other_rescue",
]

const LABELS := {
	"skip_self_damage_sacrifice": "自己造成伤害时不询问【舍己为人】",
	"skip_self_kill_rescue": "自己将他人打至濒死时不询问出【桃】救他",
	"skip_self_single_trick_nullification": "自己使用单目标锦囊时不询问第 1 层【无懈可击】",
	"skip_self_group_trick_nullification": "自己使用群体锦囊时不询问第 1 层【无懈可击】",
	"skip_auto_sao_reveal_prompt": "暗置【苕】不在每次行动后自动弹窗询问明置",
	"mute_all_sacrifice": "本局暂不响应任何【舍己为人】",
	"mute_all_nullification": "本局暂不响应任何【无懈可击】",
	"mute_other_rescue": "本局暂不救治其他角色（仅保留自救）",
}

const HINTS := {
	"skip_self_damage_sacrifice": "包含自己出【杀】/锦囊/技能及自己控制的火龙造成的伤害；他人造成伤害时仍正常询问。",
	"skip_self_kill_rescue": "仅当伤害来源控制者是你且濒死者不是你时跳过；自己濒死自救永远正常询问。",
	"skip_self_single_trick_nullification": "顺手/拆桥/决斗/借刀/铁索第1层不问自己；若对手打出无懈，第2层反无懈仍正常询问。",
	"skip_self_group_trick_nullification": "南蛮/万箭/桃园/五谷/卸甲归田第1层不问自己（若需要配合反悔可保持关闭）。",
	"skip_auto_sao_reveal_prompt": "关闭后行动结束不再自动弹窗；仍可随时从自身详情弹窗或技能栏主动明置。",
	"mute_all_sacrifice": "本局临时免打扰，新开一局自动重置为关闭。",
	"mute_all_nullification": "本局临时免打扰（包括反无懈），新开一局自动重置为关闭。",
	"mute_other_rescue": "本局不对其他濒死角色弹出救治窗口；自己濒死自救仍正常询问，新局自动重置。",
}

static var _loaded := false
static var _persistent: Dictionary = {}
static var _session: Dictionary = {}

static func defaults() -> Dictionary:
	return {
		"skip_self_damage_sacrifice": true,
		"skip_self_kill_rescue": true,
		"skip_self_single_trick_nullification": true,
		"skip_self_group_trick_nullification": false,
		"skip_auto_sao_reveal_prompt": false,
		"mute_all_sacrifice": false,
		"mute_all_nullification": false,
		"mute_other_rescue": false,
	}

static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var defs := defaults()
	for key in PERSISTENT_KEYS:
		_persistent[key] = bool(defs[key])
	for key in SESSION_KEYS:
		_session[key] = false
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) == OK:
		for key in PERSISTENT_KEYS:
			if cfg.has_section_key(SECTION, key):
				_persistent[key] = bool(cfg.get_value(SECTION, key, defs[key]))

static func _save_persistent() -> void:
	var cfg := ConfigFile.new()
	for key in PERSISTENT_KEYS:
		cfg.set_value(SECTION, key, bool(_persistent.get(key, defaults()[key])))
	cfg.save(CONFIG_PATH)

static func sanitize(raw: Variant) -> Dictionary:
	var out: Dictionary = {}
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	var d: Dictionary = raw
	for key in ALL_KEYS:
		if d.has(key):
			out[key] = bool(d[key])
	return out

static func current() -> Dictionary:
	_ensure_loaded()
	var merged: Dictionary = {}
	for key in PERSISTENT_KEYS:
		merged[key] = bool(_persistent.get(key, defaults()[key]))
	for key in SESSION_KEYS:
		merged[key] = bool(_session.get(key, false))
	return merged

static func get_flag(key: String) -> bool:
	_ensure_loaded()
	if SESSION_KEYS.has(key):
		return bool(_session.get(key, false))
	if PERSISTENT_KEYS.has(key):
		return bool(_persistent.get(key, defaults()[key]))
	return false

static func set_flag(key: String, value: bool) -> void:
	_ensure_loaded()
	if SESSION_KEYS.has(key):
		_session[key] = value
		return
	if PERSISTENT_KEYS.has(key):
		_persistent[key] = value
		_save_persistent()

static func reset_session_mutes() -> void:
	_ensure_loaded()
	for key in SESSION_KEYS:
		_session[key] = false

static func reset_defaults() -> void:
	_ensure_loaded()
	var defs := defaults()
	for key in PERSISTENT_KEYS:
		_persistent[key] = bool(defs[key])
	for key in SESSION_KEYS:
		_session[key] = false
	_save_persistent()

static func build_settings_controls(parent: Control, on_changed: Callable = Callable(), include_session_mutes: bool = true) -> void:
	_ensure_loaded()
	_add_group_section(parent, "常规习惯定制（自动保存）", PERSISTENT_KEYS, on_changed)
	if include_session_mutes:
		_add_group_section(parent, "本局快捷免打扰（仅当局有效，新局自动重置）", SESSION_KEYS, on_changed)

static func toggle_overlay(parent: Node, existing: Control, overlay_name: String, on_changed: Callable) -> Control:
	if is_instance_valid(existing):
		existing.queue_free()
		return null
	var overlay := ColorRect.new()
	overlay.name = overlay_name
	overlay.color = Color(0, 0, 0, 0.62)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 120
	overlay.z_as_relative = false
	parent.add_child(overlay)
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left = -380
	panel.offset_top = -270
	panel.offset_right = 380
	panel.offset_bottom = 270
	UiTheme.style_panel(panel, UiTheme.SURFACE, UiTheme.BORDER_GOLD, 12, 2, 18, 16)
	overlay.add_child(panel)
	var root_box := VBoxContainer.new()
	root_box.add_theme_constant_override("separation", 10)
	panel.add_child(root_box)
	var header := Label.new()
	header.text = "个性化出牌与响应询问"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_theme_font_size_override("font_size", 20)
	header.add_theme_color_override("font_color", UiTheme.ACCENT_GOLD)
	root_box.add_child(header)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_box.add_child(scroll)
	var opts_box := VBoxContainer.new()
	opts_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opts_box.add_theme_constant_override("separation", 8)
	scroll.add_child(opts_box)
	build_settings_controls(opts_box, on_changed, true)
	var close_btn := Button.new()
	close_btn.text = "关闭（立即生效）"
	close_btn.custom_minimum_size = Vector2(200, 40)
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UiTheme.style_button(close_btn, UiTheme.SURFACE_ELEVATED, UiTheme.BORDER_GOLD, 8, 15)
	close_btn.pressed.connect(func():
		if is_instance_valid(overlay):
			overlay.queue_free())
	root_box.add_child(close_btn)
	return overlay

static func _add_group_section(parent: Control, heading: String, keys: Array[String], on_changed: Callable) -> void:
	var title := Label.new()
	title.text = heading
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", UiTheme.ACCENT_GOLD)
	parent.add_child(title)
	for key in keys:
		var row_box := VBoxContainer.new()
		row_box.add_theme_constant_override("separation", 2)
		row_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		parent.add_child(row_box)
		var toggle := CheckButton.new()
		toggle.text = str(LABELS.get(key, key))
		toggle.button_pressed = get_flag(key)
		toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		toggle.add_theme_font_size_override("font_size", 14)
		toggle.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY)
		toggle.toggled.connect(func(pressed: bool):
			set_flag(key, pressed)
			if on_changed.is_valid():
				on_changed.call(key, pressed))
		row_box.add_child(toggle)
		var hint := Label.new()
		hint.text = "    " + str(HINTS.get(key, ""))
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hint.add_theme_font_size_override("font_size", 12)
		hint.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
		row_box.add_child(hint)
