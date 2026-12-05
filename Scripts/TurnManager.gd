# ============================================================
# TurnManager.gd — 回合状态机
# START → DRAW → PLAY → DISCARD → END → 下一位玩家
# ============================================================
class_name TurnManager
extends Node

enum Phase {
	START,       # 回合开始
	JUDGE,       # 判定阶段（延时锦囊）
	DRAW,        # 摸牌阶段
	PLAY,        # 出牌阶段
	DISCARD,     # 弃牌阶段
	END,         # 回合结束
	WAITING      # 等待响应链（杀→闪等）
}

signal phase_changed(old_phase: Phase, new_phase: Phase, player_idx: int)
signal turn_ended(player_idx: int)
signal standalone_play_finished(frame: Dictionary)
signal extra_turn_restored(old_revision: int, new_revision: int)

const INDEPENDENT_CARD_USE := &"independent_card_use"

@export var player_count: int = 4
@export var debug_log: bool = true

# 交互上下文代次：字段离开又回到同值也不能重新授权旧答复。
# 不是规则中的轮数/回合次数，不参与技能次数刷新。
var _context_revision: int = 0
var rounds: RoundLedger
var live_seats: Callable = Callable()
var before_ordinary: Callable = Callable()
# The caller returns a registered unit key, never a player-array index. This
# tail belongs to the current ordinary quota; it is not an extra turn.
var attached_actor: Callable = Callable()
var actor_exists: Callable = Callable()
var current_unit_id: String = "":
	set(value):
		if value != current_unit_id: _context_revision += 1
		current_unit_id = value
var _ordinary_selecting := false
# Last completed whole-turn body. Terrain passage uses this spatial origin;
# it is not an actor, quota, extra turn, or per-round terrain visited set.
var ordinary_origin: Variant = null
var _extra_frames: Array[Dictionary] = []
var _turn_sequence := 0
# Maps an interrupted parent revision to its cleanly restored revision after an
# extra turn finishes, allowing outer effects to resume while keeping
# _context_revision strictly monotonic so stale prompt tokens stay invalid.
var _resumed_revisions: Dictionary = {}
# Explicit state ownership for suspended turns, not Player/general-card state.
const TURN_FRAME_FIELDS = ["current_player_idx", "current_unit_id", "current_phase", "play_actor_idx", "play_actor_unit_id", "turn_id", "phase_id",
	"_turn_card_counts", "_strike_actors_this_turn", "_phase_skill_uses",
	"skip_play_phase", "skip_judge_phase", "skip_play_discard_phase", "supply_shortage_active", "skip_full_turn",
	"granted_judge_target_idx", "granted_draw_target_idx", "granted_judge_completed", "granted_draw_completed",
	"granted_play_target_idx", "granted_play_completed", "_standalone_play_frame",
	"waiting_responder_idx", "waiting_response_type"]
# 规则回合/阶段标识与交互代次分开；WAITING暂停不创建新规则阶段。
var turn_id: int = 0
var phase_id: int = 0
var _turn_card_counts: Dictionary = {}
# 技能名 -> 座位 -> 最近使用/禁用的阶段ID；固定键不随回合数增长。
var _phase_skill_uses: Dictionary = {}
var current_player_idx: int = 0:
	set(value):
		if value != current_player_idx:
			_context_revision += 1
		current_player_idx = value
var current_phase: Phase = Phase.START:
	set(value):
		if value != current_phase:
			_context_revision += 1
		current_phase = value
		if value not in [Phase.PLAY, Phase.WAITING]:
			play_actor_idx = -1
			play_actor_unit_id = ""
# 单独出牌阶段的操作者，不改变当前回合角色或发放额外回合。
var play_actor_idx: int = -1:
	set(value):
		if value != play_actor_idx:
			_context_revision += 1
		play_actor_idx = value
var play_actor_unit_id: String = "":
	set(value):
		if value != play_actor_unit_id: _context_revision += 1
		play_actor_unit_id = value
# 本回合已使用的【杀】次数（回合开始重置；上限由武器决定，-1 = 无限制）
var strike_count_this_turn: int:
	get: return _get_turn_count("strike")
	set(value): _set_turn_count("strike", value)
# 主动使用酒的历史，不是下一张杀的加伤层数；濒死自救不占此额度。
var wine_count_this_turn: int:
	get: return _get_turn_count("wine")
	set(value): _set_turn_count("wine", value)
# 每个座位本回合是否已经使用/打出过杀；与主动杀使用次数分开。
# 属于回合历史，不是武将牌状态，阶段切换/装备变动不清空。
var _strike_actors_this_turn: Dictionary = {}
# 每回合卡牌使用次数限制（按实际操作者登记，回合开始统一重置）
var duel_count_this_turn: int:
	get: return _get_turn_count("duel")
	set(value): _set_turn_count("duel", value)
var aoe_count_this_turn: int:
	get: return _get_turn_count("aoe")
	set(value): _set_turn_count("aoe", value)
var steal_count_this_turn: int:
	get: return _get_turn_count("steal")
	set(value): _set_turn_count("steal", value)
var peach_garden_count_this_turn: int:
	get: return _get_turn_count("peach_garden")
	set(value): _set_turn_count("peach_garden", value)
var harvest_count_this_turn: int:
	get: return _get_turn_count("harvest")
	set(value): _set_turn_count("harvest", value)
var disarm_count_this_turn: int:
	get: return _get_turn_count("disarm")
	set(value): _set_turn_count("disarm", value)
# CARD-04最新Q16：限制的是借刀牌本身，按实际使用者每回合两次。
var borrowed_sword_count_this_turn: int:
	get: return _get_turn_count("borrowed_sword")
	set(value): _set_turn_count("borrowed_sword", value)
# 酒状态已改为按玩家存（Player.wine_stacks）：狂暴战斧可叠加且跨回合保留，普通玩家每回合最多 1 层

# 判定效果标志
# 乐不思蜀生效：本回合跳过出牌阶段
var skip_play_phase: bool = false
# 【神速】（比尔·盖伊）选项1：跳过判定阶段（判定牌保留不结算）
var skip_judge_phase: bool = false
# 【神速】（比尔·盖伊）选项2：跳过出牌和弃牌阶段（出牌阶段后直接进回合结束）
var skip_play_discard_phase: bool = false
# 兵粮寸断生效：本回合摸牌阶段少摸一张
var supply_shortage_active: bool = false
# 武将牌反面：本回合被整回合跳过（摄魂刀翻面）
var skip_full_turn: bool = false

# 【烂忠厚】麦克斯·欧尼斯特：回合开始阶段跳过自己的阶段，并指定其他角色立刻获得对应阶段（-1 = 无）
var granted_judge_target_idx: int = -1   # 跳过自己的判定阶段 → 目标立刻进行判定阶段（乐不思蜀/兵粮寸断失效）
var granted_draw_target_idx: int = -1    # 跳过自己的摸牌阶段 → 目标立刻获得一个摸牌阶段
var granted_judge_completed: bool = false
var granted_draw_completed: bool = false
var granted_play_target_idx: int = -1    # 跳过自己的出牌阶段 → 目标立刻获得一个出牌阶段
var granted_play_completed: bool = false
var _standalone_play_frame: Dictionary = {}

# 烂忠厚在START插入单独出牌阶段；不发回合开始/弃牌/结束事件。
func begin_standalone_play(actor: Variant, allow_current_actor := false) -> Dictionary:
	return begin_standalone_phase(actor, Phase.PLAY, allow_current_actor)

func begin_standalone_phase(actor: Variant, phase: Phase, allow_current_actor := false) -> Dictionary:
	if current_phase != Phase.START or not _standalone_play_frame.is_empty(): return {}
	if typeof(actor) == TYPE_INT:
		if actor < 0 or actor >= player_count: return {}
	elif typeof(actor) == TYPE_STRING:
		if actor.is_empty() or not actor_exists.is_valid() or not actor_exists.call(actor): return {}
	else: return {}
	var source = get_turn_actor_key()
	if typeof(actor) == typeof(source) and actor == source and not allow_current_actor:
		return {}
	if phase not in [Phase.JUDGE, Phase.DRAW, Phase.PLAY]: return {}
	var frame = {"source": current_player_idx, "turn": turn_id, "actor": actor, "phase": phase, "completed": false}
	_standalone_play_frame = frame
	current_phase = phase
	phase_id += 1
	if phase == Phase.PLAY:
		if typeof(actor) == TYPE_INT: play_actor_idx = actor
		else: play_actor_unit_id = actor
	frame.revision = _context_revision
	return frame

func complete_standalone_phase(frame: Dictionary) -> bool:
	if not is_same(_standalone_play_frame, frame) or current_phase != frame.phase \
		or current_player_idx != frame.source or turn_id != frame.turn or _context_revision != frame.revision:
		return false
	if frame.phase == Phase.PLAY:
		var actor = get_play_actor_key()
		if typeof(actor) != typeof(frame.actor) or actor != frame.actor: return false
	if typeof(frame.actor) == TYPE_STRING and (not actor_exists.is_valid() or not actor_exists.call(frame.actor)): return false
	var allowed: Callable = frame.get("allowed", Callable())
	if allowed.is_valid() and not allowed.call(): return false
	frame["allowed"] = Callable()
	_standalone_play_frame = {}
	current_phase = Phase.START
	frame.completed = true
	standalone_play_finished.emit(frame)
	return true

func cancel_standalone_play(frame: Dictionary):
	if is_same(_standalone_play_frame, frame):
		frame["allowed"] = Callable()
		_standalone_play_frame = {}
		_context_revision += 1

# ---- WAITING 状态上下文 ----
var waiting_responder_idx: int = -1
var waiting_response_type: String = ""  # 如 "dodge_for_strike", "strike_for_barbarian"

func get_context_revision() -> int:
	return _context_revision

func same_effect_context(saved_revision: int) -> bool:
	if saved_revision == _context_revision:
		return true
	var cur := saved_revision
	for _hop in 32:
		if not _resumed_revisions.has(cur):
			return false
		cur = int(_resumed_revisions[cur])
		if cur == _context_revision:
			return true
	return false

func get_play_actor_idx() -> int:
	return play_actor_idx if play_actor_idx >= 0 and current_phase in [Phase.PLAY, Phase.WAITING] else current_player_idx

# Keep the integer accessor for the fixed-seat wire contract. New rule/card
# callers use these keys so the controller cannot spend cards for its unit.
func get_turn_actor_key() -> Variant:
	return current_unit_id if not current_unit_id.is_empty() else current_player_idx

func get_play_actor_key() -> Variant:
	if not play_actor_unit_id.is_empty() and current_phase in [Phase.PLAY, Phase.WAITING]: return play_actor_unit_id
	if play_actor_idx >= 0 and current_phase in [Phase.PLAY, Phase.WAITING]: return play_actor_idx
	return get_turn_actor_key()

func start_game():
	_context_revision += 1
	ordinary_origin = null
	current_unit_id = ""
	current_player_idx = 0
	_extra_frames.clear()
	_resumed_revisions.clear()
	if live_seats.is_valid():
		rounds = RoundLedger.new()
		var ids: Array[int] = []
		for seat in player_count: ids.append(seat)
		var rounds_ready = rounds.initialize(ids)
		assert(rounds_ready)
		if not rounds_ready: return
		current_player_idx = rounds.begin_next(live_seats.call())
		if current_player_idx < 0: return
	await _enter_ordinary()

func _enter_ordinary():
	if _ordinary_selecting: return
	_ordinary_selecting = true
	var selected = current_player_idx
	if rounds != null and before_ordinary.is_valid():
		selected = await before_ordinary.call(rounds.current().seat)
	_ordinary_selecting = false
	if selected < 0 or (rounds != null and not rounds.select_pending(selected)): return
	current_player_idx = selected
	# A terrain judgment may kill the already-queued nominee. Its spatial
	# position is passed, but no START, fresh turn counters or attached actor
	# belongs to that dead player. Continue from this passed position.
	if rounds != null and live_seats.is_valid() and not live_seats.call().has(selected):
		await next_turn()
		return
	_begin_turn()
	_change_phase(Phase.START)

func _change_phase(new_phase: Phase):
	var old = current_phase
	if old == new_phase:
		_context_revision += 1 # 显式进入同名阶段仍是新上下文。
	if new_phase != Phase.WAITING and not (old == Phase.WAITING and new_phase == Phase.PLAY):
		phase_id += 1
	current_phase = new_phase
	phase_changed.emit(old, new_phase, current_player_idx)
	if debug_log:
		print("[回合] P%d: %s → %s" % [current_player_idx, Phase.keys()[old], Phase.keys()[new_phase]])

# 推进到下一阶段（阶段内逻辑由 GameManager 处理）
func advance_phase():
	if not _standalone_play_frame.is_empty():
		# 判定/摸牌由效果入口明确完成；不能把一次旧advance当作完成。
		if current_phase == Phase.PLAY: complete_standalone_phase(_standalone_play_frame)
		return
	match current_phase:
		Phase.START:
			if skip_full_turn:
				# 武将牌翻回正面后跳过整个回合（不摸牌/不出牌/不弃牌）
				skip_full_turn = false
				_change_phase(Phase.END)
			else:
				_change_phase(Phase.JUDGE)
		Phase.JUDGE:   _change_phase(Phase.DRAW)
		Phase.DRAW:
			if skip_play_phase and granted_play_target_idx < 0:
				# 乐不思蜀：跳过出牌阶段（但【烂忠厚】已授予他人出牌阶段时，出牌阶段仍进行并交给目标）
				skip_play_phase = false
				_change_phase(Phase.DISCARD)
			else:
				_change_phase(Phase.PLAY)
		Phase.PLAY:
			if skip_play_discard_phase:
				# 【神速】选项2：跳过出牌与弃牌阶段，直接回合结束
				skip_play_discard_phase = false
				_change_phase(Phase.END)
			else:
				_change_phase(Phase.DISCARD)
		Phase.DISCARD: _change_phase(Phase.END)
		Phase.END:     turn_ended.emit(current_player_idx)

func next_turn():
	if _ordinary_selecting: return
	_context_revision += 1
	var finished_actor = get_turn_actor_key()
	# Q8: only a completed whole ordinary turn admits its attached actor.
	# Standalone phase completion never reaches this boundary. Hold the ordinary
	# ledger frame until the unit finishes, including a flipped/skipped unit.
	if current_unit_id.is_empty() and rounds != null and rounds.current().get("kind", -1) == RoundLedger.Kind.ORDINARY \
			and current_phase == Phase.END and attached_actor.is_valid():
		var key = attached_actor.call(current_player_idx)
		if typeof(key) == TYPE_STRING and not key.is_empty():
			current_unit_id = key
			_begin_turn()
			_change_phase(Phase.START)
			return
	current_unit_id = ""
	if not _extra_frames.is_empty():
		rounds.finish()
		var frame = _extra_frames.pop_back()
		var old_rev = int(frame.get("_saved_revision", -1))
		for field in TURN_FRAME_FIELDS: set(field, frame[field])
		_context_revision += 1
		if old_rev >= 0:
			_resumed_revisions[old_rev] = _context_revision
		if not _standalone_play_frame.is_empty(): _standalone_play_frame.revision = _context_revision
		extra_turn_restored.emit(old_rev, _context_revision)
		return
	ordinary_origin = finished_actor
	if rounds != null:
		rounds.finish()
		current_player_idx = rounds.begin_next(live_seats.call())
		if current_player_idx < 0: return
	else:
		current_player_idx = (current_player_idx + 1) % player_count
	await _enter_ordinary()

# Mechanical safe-checkpoint API. Skill/effect callers own authorization and
# continuation.
func begin_extra_turn(seat: int) -> bool:
	if rounds == null or not live_seats.call().has(seat): return false
	var frame: Dictionary = {"_saved_revision": _context_revision}
	for field in TURN_FRAME_FIELDS:
		var value = get(field)
		frame[field] = value if field == "_standalone_play_frame" else (value.duplicate(true) if value is Dictionary or value is Array else value)
	if not rounds.begin_extra(seat): return false
	_extra_frames.append(frame)
	current_unit_id = ""
	current_player_idx = seat
	_begin_turn()
	_change_phase(Phase.START)
	return true

# I05l-Q4 B: after an extra turn finishes, Sunny Time may insert his unspent
# ordinary turn before the interrupted parent frame is restored.
func replace_extra_with_ordinary(seat: int) -> bool:
	if _extra_frames.is_empty() or rounds == null or not live_seats.call().has(seat): return false
	if not rounds.pending_seats().has(seat): return false
	rounds.finish()
	if not rounds.begin_inserted_ordinary(seat): return false
	current_unit_id = ""
	current_player_idx = seat
	_begin_turn()
	_change_phase(Phase.START)
	return true

func _begin_turn():
	_turn_sequence = maxi(_turn_sequence, turn_id) + 1
	turn_id = _turn_sequence
	_reset_turn_counts()
	skip_play_phase = false
	skip_judge_phase = false
	skip_play_discard_phase = false
	supply_shortage_active = false
	skip_full_turn = false
	granted_judge_target_idx = -1
	granted_draw_target_idx = -1
	granted_judge_completed = false
	granted_draw_completed = false
	granted_play_target_idx = -1
	granted_play_completed = false
	_standalone_play_frame = {}
	waiting_responder_idx = -1
	waiting_response_type = ""

# 测试可清理回合历史；不刷新回合/阶段ID或调度状态。
func _reset_turn_counts():
	_turn_card_counts.clear()
	_strike_actors_this_turn.clear()

func _get_turn_count(key: String, seat: Variant = -1) -> int:
	if typeof(seat) == TYPE_INT and seat < 0:
		seat = get_play_actor_key()
	return int(_turn_card_counts.get(seat, {}).get(key, 0))

func _set_turn_count(key: String, value: int, seat: Variant = -1):
	if typeof(seat) == TYPE_INT and seat < 0: seat = get_play_actor_key()
	if not _turn_card_counts.has(seat):
		_turn_card_counts[seat] = {}
	_turn_card_counts[seat][key] = value

func phase_skill_used(key: String, seat: Variant = -1) -> bool:
	if typeof(seat) == TYPE_INT and seat < 0:
		seat = get_play_actor_key()
	return _phase_skill_uses.get(key, {}).get(seat, -1) == phase_id

func set_phase_skill_used(key: String, used: bool, seat: Variant = -1):
	if typeof(seat) == TYPE_INT and seat < 0:
		seat = get_play_actor_key()
	if not _phase_skill_uses.has(key):
		_phase_skill_uses[key] = {}
	if used:
		_phase_skill_uses[key][seat] = phase_id
	else:
		_phase_skill_uses[key].erase(seat)

# ---- 出牌约束 ----

# 是否还能出【杀】。limit = 每回合杀次数上限（由武器决定：无武器 1，连弩 2，诸葛连弩 -1 无限制）
func can_play_strike(limit: int = 1) -> bool:
	return current_phase == Phase.PLAY and has_ordinary_strike_available(limit)

func has_ordinary_strike_available(limit: int, seat: Variant = -1) -> bool:
	return limit < 0 or _get_turn_count("strike", seat) < limit

func use_strike(seat: Variant = -1):
	_set_turn_count("strike", _get_turn_count("strike", seat) + 1, seat)

func can_play_wine(unlimited: bool = false, seat: Variant = -1) -> bool:
	return current_phase == Phase.PLAY and (unlimited or _get_turn_count("wine", seat) < 1)

# 成功使用/打出后调用；返回是否为此角色在当前回合的第一次。
func record_strike_played(seat: Variant) -> bool:
	var first := not _strike_actors_this_turn.has(seat)
	_strike_actors_this_turn[seat] = true
	return first

func strikes_used() -> int:
	return strike_count_this_turn

# ---- 每回合卡牌使用次数（决斗/南蛮万箭/顺手拆桥/桃园/五谷）----

# 查询是否还能使用（key: duel / aoe / steal / peach_garden / harvest）
# limit 可选：为决斗或南蛮／万箭指定上限（默认 -1 = 用内置上限）
func can_use(card_key: String, limit: int = -1, seat: Variant = -1) -> bool:
	if typeof(seat) == TYPE_STRING_NAME and seat == INDEPENDENT_CARD_USE: return true
	var limits = {"duel": 2 if limit < 0 else limit, "aoe": 2 if limit < 0 else limit, "steal": 2,
		"peach_garden": 1, "harvest": 1, "disarm": 1, "borrowed_sword": 2}
	return not limits.has(card_key) or _get_turn_count(card_key, seat) < int(limits[card_key])

# Explicit actor is needed for an established reaction card outside that actor's
# play phase. It does not change the active turn/phase or its actual PLAY actor.
func use_card(card_key: String, seat: Variant = -1):
	if typeof(seat) == TYPE_STRING_NAME and seat == INDEPENDENT_CARD_USE: return
	if card_key in ["wine", "duel", "aoe", "steal", "peach_garden", "harvest", "disarm", "borrowed_sword", "indulgence", "supply_shortage"]:
		_set_turn_count(card_key, _get_turn_count(card_key, seat) + 1, seat)

# ---- 响应链 ----

func start_waiting(response_type: String, responder_idx: int):
	waiting_responder_idx = responder_idx
	waiting_response_type = response_type
	_change_phase(Phase.WAITING)

func end_waiting():
	waiting_responder_idx = -1
	waiting_response_type = ""
	_change_phase(Phase.PLAY)

func is_waiting() -> bool:
	return current_phase == Phase.WAITING

func can_play_card() -> bool:
	return current_phase == Phase.PLAY
