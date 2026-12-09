class_name UiTheme
extends RefCounted

const BG_DEEP := Color(0.06, 0.08, 0.11, 1.0)
const BG_FELT := Color(0.08, 0.12, 0.16, 1.0)
const SURFACE := Color(0.11, 0.14, 0.19, 0.96)
const SURFACE_ELEVATED := Color(0.15, 0.19, 0.26, 0.98)
const SURFACE_SOFT := Color(0.19, 0.24, 0.32, 0.95)
const BORDER_SUBTLE := Color(0.28, 0.35, 0.45, 0.92)
const BORDER_GOLD := Color(0.95, 0.78, 0.32, 0.96)
const BORDER_RED := Color(0.92, 0.36, 0.34, 0.96)
const BORDER_GREEN := Color(0.32, 0.78, 0.56, 0.96)
const BORDER_BLUE := Color(0.38, 0.68, 0.98, 0.96)
const ACCENT_GOLD := Color(0.98, 0.84, 0.42, 1.0)
const ACCENT_BLUE := Color(0.48, 0.76, 1.0, 1.0)
const ACCENT_GREEN := Color(0.46, 0.86, 0.58, 1.0)
const ACCENT_RED := Color(0.96, 0.44, 0.42, 1.0)
const TEXT_PRIMARY := Color(0.95, 0.96, 0.98, 1.0)
const TEXT_MUTED := Color(0.70, 0.76, 0.84, 1.0)

static var _box_cache: Dictionary = {}

static func _cached_box(
	bg: Color,
	border: Color,
	radius: int,
	border_width: int,
	pad_h: int,
	pad_v: int
) -> StyleBoxFlat:
	var key := "%s|%s|%d|%d|%d|%d" % [bg.to_html(true), border.to_html(true), radius, border_width, pad_h, pad_v]
	if _box_cache.has(key):
		return _box_cache[key]
	var box := panel_box(bg, border, radius, border_width, pad_h, pad_v)
	_box_cache[key] = box
	return box

static func panel_box(
	bg: Color = SURFACE,
	border: Color = BORDER_SUBTLE,
	radius: int = 10,
	border_width: int = 1,
	pad_h: int = 12,
	pad_v: int = 10
) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.border_width_left = border_width
	box.border_width_top = border_width
	box.border_width_right = border_width
	box.border_width_bottom = border_width
	box.corner_radius_top_left = radius
	box.corner_radius_top_right = radius
	box.corner_radius_bottom_right = radius
	box.corner_radius_bottom_left = radius
	box.content_margin_left = pad_h
	box.content_margin_top = pad_v
	box.content_margin_right = pad_h
	box.content_margin_bottom = pad_v
	box.shadow_color = Color(0, 0, 0, 0.22)
	box.shadow_size = 4
	return box

static func button_box(
	bg: Color = SURFACE_ELEVATED,
	border: Color = BORDER_SUBTLE,
	radius: int = 8,
	border_width: int = 1,
	pad_h: int = 12,
	pad_v: int = 8
) -> StyleBoxFlat:
	return panel_box(bg, border, radius, border_width, pad_h, pad_v)

static func style_panel(
	ctrl: Control,
	bg: Color = SURFACE,
	border: Color = BORDER_SUBTLE,
	radius: int = 10,
	border_width: int = 1,
	pad_h: int = 12,
	pad_v: int = 10
) -> void:
	if not ctrl:
		return
	ctrl.add_theme_stylebox_override("panel", _cached_box(bg, border, radius, border_width, pad_h, pad_v))

static func style_button(
	btn: Button,
	bg: Color = SURFACE_ELEVATED,
	border: Color = BORDER_SUBTLE,
	radius: int = 8,
	font_size: int = -1,
	pad_h: int = 12,
	pad_v: int = 8
) -> void:
	if not btn:
		return
	var normal := _cached_box(bg, border, radius, 1, pad_h, pad_v)
	var hover := _cached_box(bg.lightened(0.09), border.lightened(0.22), radius, 1, pad_h, pad_v)
	var pressed := _cached_box(bg.darkened(0.12), BORDER_GOLD, radius, 1, pad_h, pad_v)
	var disabled := _cached_box(Color(bg.r, bg.g, bg.b, 0.45), Color(border.r, border.g, border.b, 0.45), radius, 1, pad_h, pad_v)
	var focus := _cached_box(bg.lightened(0.06), BORDER_GOLD, radius, 2, pad_h, pad_v)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_stylebox_override("focus", focus)
	if font_size > 0:
		btn.add_theme_font_size_override("font_size", font_size)

static func style_line_edit(edit: LineEdit, radius: int = 8) -> void:
	if not edit:
		return
	edit.add_theme_stylebox_override("normal", _cached_box(Color(0.08, 0.11, 0.16, 0.98), BORDER_SUBTLE, radius, 1, 12, 8))
	edit.add_theme_stylebox_override("focus", _cached_box(Color(0.09, 0.13, 0.19, 1.0), BORDER_GOLD, radius, 2, 12, 8))
	edit.add_theme_color_override("font_color", TEXT_PRIMARY)
	edit.add_theme_color_override("font_placeholder_color", TEXT_MUTED)

static func style_pill(
	label: Label,
	bg: Color = SURFACE_SOFT,
	border: Color = BORDER_SUBTLE,
	font_color: Color = TEXT_PRIMARY
) -> void:
	if not label:
		return
	label.add_theme_stylebox_override("normal", _cached_box(bg, border, 6, 1, 8, 4))
	label.add_theme_color_override("font_color", font_color)

static func identity_color(identity: String) -> Color:
	if identity.contains("班长") or identity.contains("组长"):
		return ACCENT_GOLD
	if identity.contains("同伴") or identity.contains("队友"):
		return ACCENT_GREEN
	if identity.contains("坏蛋") or identity.contains("反贼"):
		return ACCENT_RED
	if identity.contains("刺客") or identity.contains("奸雄"):
		return Color(0.80, 0.62, 0.98, 1.0)
	return TEXT_MUTED
