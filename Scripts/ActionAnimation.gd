class_name ActionAnimation
extends Control

const CAPACITY := 12
const DURATIONS := [0.70, 0.44, 0.24]
const KINDS := ["use", "response", "target", "targets", "damage"]
const GOLD := Color("ffca74")
const BLUE := Color("85d7ff")
const RED := Color("ff8c89")

var enabled := true
var speed := AiActionPacer.Speed.STANDARD
var anchor: Callable
var caption_area: Callable
var unit_visible: Callable
var _match := ""
var _sequence := 0
var _pending: Array[Dictionary] = []
var _active: Dictionary = {}
var _elapsed := 0.0
var _caption: Label

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 45
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_caption = Label.new()
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_caption.add_theme_font_size_override("font_size", 21)
	_caption.add_theme_constant_override("outline_size", 4)
	add_child(_caption)
	_caption.hide()
	set_process(false)

func set_match(key: String) -> void:
	if key == _match: return
	_match = key
	_sequence = 0
	skip()

func set_enabled(value: bool) -> void:
	enabled = value
	if not enabled: skip()

func skip() -> void:
	_pending.clear()
	_active.clear()
	if is_instance_valid(_caption): _caption.hide()
	set_process(false)
	queue_redraw()

func offer(entry: Dictionary) -> void:
	var sequence := int(entry.get("seq", 0))
	if _match.is_empty() or sequence <= _sequence: return
	_sequence = sequence
	if not enabled or entry.get("kind", "") not in KINDS or not _visible(entry): return
	if _pending.size() >= CAPACITY: _pending.pop_front()
	_pending.append(entry.duplicate(true))
	set_process(true)

func _visible(entry: Dictionary) -> bool:
	var details: Dictionary = entry.get("details", {})
	var actor_unit := str(details.get("actor_unit", ""))
	if not actor_unit.is_empty() and (not unit_visible.is_valid() or not unit_visible.call(actor_unit)):
		return false
	for unit in details.get("unit_targets", []):
		if not unit_visible.is_valid() or not unit_visible.call(unit): return false
	return true

func _process(delta: float) -> void:
	_elapsed += delta
	if _active.is_empty() or _elapsed >= DURATIONS[speed] or not _visible(_active):
		_active = {}
		while not _pending.is_empty() and _active.is_empty():
			var next: Dictionary = _pending.pop_front()
			if _visible(next): _active = next
		if _active.is_empty():
			skip()
			return
		_elapsed = 0.0
		_caption.text = str(_active.text)
		_caption.show()
	_caption.modulate.a = minf(1.0, (1.0 - _elapsed / DURATIONS[speed]) * 5.0)
	var area: Rect2 = caption_area.call() if caption_area.is_valid() else Rect2(0, size.y * 0.34, size.x, 46)
	_caption.size = Vector2(minf(area.size.x * 0.86, 720.0), 46)
	_caption.position = area.get_center() - _caption.size * 0.5
	_caption.position.y -= _elapsed * (4.0 if caption_area.is_valid() else 15.0)
	queue_redraw()

func _draw() -> void:
	if _active.is_empty() or not is_instance_valid(_caption): return
	var alpha := _caption.modulate.a
	var details: Dictionary = _active.get("details", {})
	var kind := str(_active.kind)
	var theme_color := RED if kind == "damage" else (BLUE if kind == "response" else GOLD)
	draw_rect(Rect2(_caption.position, _caption.size), Color(0.06, 0.10, 0.15, 0.88 * alpha))
	draw_rect(Rect2(_caption.position, _caption.size), Color(theme_color, alpha), false, 2)
	if not anchor.is_valid(): return
	_draw_anchor(details.get("actor_unit", _active.get("actor", -1)), GOLD, alpha, 0)
	var amount := int(details.get("amount", 0)) if kind == "damage" else 0
	for key in _active.get("targets", []) + details.get("unit_targets", []):
		_draw_anchor(key, theme_color if kind == "damage" else BLUE, alpha, amount)

func _draw_anchor(key: Variant, color: Color, alpha: float, amount: int) -> void:
	var rectangle: Rect2 = anchor.call(key)
	if not rectangle.has_area() or not Rect2(Vector2.ZERO, size).intersects(rectangle): return
	draw_rect(rectangle, Color(color, alpha), false, 3)
	if amount > 0:
		var label := "-%d" % amount
		var font := get_theme_default_font()
		var label_width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		var baseline := rectangle.position.y - 8.0 - _elapsed * 28.0
		if baseline < 34.0: baseline = minf(size.y - 6.0, rectangle.end.y + 34.0 + _elapsed * 16.0)
		var origin := Vector2(clampf(rectangle.get_center().x - label_width / 2.0, 4.0,
			maxf(4.0, size.x - label_width - 4.0)), baseline)
		if key is String:
			# Units are stacked. A number above one row could cover the unit above it.
			var right := rectangle.end.x + 8.0
			var left := rectangle.position.x - label_width - 8.0
			if right + label_width <= size.x - 4.0:
				origin = Vector2(right, rectangle.get_center().y + 8.0 - _elapsed * 20.0)
			elif left >= 4.0:
				origin = Vector2(left, rectangle.get_center().y + 8.0 - _elapsed * 20.0)
			else:
				return # The caption still contains the damage amount.
		draw_string_outline(font, origin, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, 5, Color(0, 0, 0, alpha))
		draw_string(font, origin, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(color, alpha))
