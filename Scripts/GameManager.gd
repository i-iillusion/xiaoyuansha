# ============================================================
# GameManager.gd — 游戏主控
# 五人局 + 攻击距离 + 点击头像选目标出牌
# ============================================================
class_name GameManager
extends Node

# 每次救援弹窗使用独立答复对象，避免与外层响应信号串线或重复点击。
class RescueAnswer extends RefCounted:
	signal answered(sub: int)
	var settled := false

	func submit(sub: int):
		if settled:
			return
		settled = true
		answered.emit(sub)

# 通用选择窗口的答复仅属于该窗口；失效不能冒充主动取消。
const CHOICE_INVALID: int = -2
var _choice_prompt_stack: Array[Dictionary] = []
var _jack_gang_frames: Array[Dictionary] = []
var _active_character_judgments: Array[Dictionary] = []
const BENNY_SKILL_LOSS_TARGETS = {
	"稻草人": [],
	"史蒂芬·彼特先斯": ["装逼", "拍胸脯"],
	"史蒂夫·UB": ["学习", "复习"],
	"大卫·法米尔": ["种田", "我要跟你摔角"],
	"克莉丝汀·艾": ["有容", "èi"],
	"里奥·普利威尔": ["预习"],
	"凯文·罗本": ["你个壊货"],
	"彼得·伊茨·朗·欧弗·约尔·欧耳·麦·彼茨尼兹": ["关我屁事", "关你屁事"],
	"布鲁斯·萨维奇": ["下跪"],
	"杰基·斯特朗": ["校园霸主"],
	"吉姆·芒顿": ["护山", "移山", "聚山"],
	"比尔·盖伊": ["神速", "Gay"],
	"桑尼·斯派": ["拍片", "间谍", "贪污"],
	"麦克斯·欧尼斯特": ["没用", "烂忠厚"],
	"杰克·安格": ["出头", "杠"],
	"海因里希·迷因": ["玩烂梗"],
	"克里斯·西弗": ["偷药品", "火龙", "恶龙咆哮"],
	"辛巴·古德曼": ["做好事", "急救"],
	"托尼·巴斯基得博": ["篮球", "篮球比赛"],
	"菲利普·霓虹": ["日式英语", "下番", "九莲宝灯"],
	"安普提·斯丢皮得": ["苕", "是~啊~"],
	"桑尼·泰姆": ["相位俯冲"],
	"萨利·赛克斯": ["抽烟", "肺部手术"],
	"蒂姆·斯哈": ["呼吸", "惩罚游戏"],
	# 肉林生效时不累计中伤，封锁时由系统直接扣上限。
	"纳撒尼尔·艾尔可霍": [],
}
var _benny_skill_losses: Dictionary = {}
var _benny_followers: Dictionary[Player, Player] = {}
var _countdown_generation: int = 0
var _countdown_display_state: String = ""

signal game_started()
signal game_over(winner_identity: String)
signal card_action_committed(event: CardActionEvent)
signal card_action_completed(event: CardActionEvent)
signal unit_registered(id: String)
signal unit_removed(id: String, reason: int)
signal unit_death_committed(id: String)
var _card_action_serial: int = 0
var _pending_card_actions: Dictionary = {}
# Receipt capture stays synchronous; explicitly migrated parents await reactions.
var _extra_draw_receipts_enabled := false
var _corruption_rules_enabled := true # Public Sunny capability; clients cannot configure it.
var _corruption_choice_override: Callable = Callable()
var _draw_batch_serial := 0
var _draw_batches: Array[ExtraDrawBatch] = []
# Server-owned capabilities; callers cannot enable them through a client option.
# Public Sunny skills share the same authoritative rule paths as private regression fixtures.
var _spy_rules_enabled := true
var _is_spy_targeting := false
var _spy_targets: Array[Player] = []
var _spy_selection_actor: Player
var _spy_selection_general := -1
var _paipian_rules_enabled := true
var _is_paipian_targeting := false
var _paipian_targets: Array[Player] = []
var _paipian_selection_actor: Player
var _paipian_selection_general := -1
var _paipian_pending: Dictionary = {}
var _simba_deed_pending: Dictionary = {}
var _jiegui_discard_pending: Dictionary = {}
var _sally_woman_pending: Dictionary = {}
var _sally_skill_pending: Dictionary = {}
enum SallySkillOutcome { DECLINED, APPLIED, RESET_TERMINATED, COST_FATAL }
var _simba_deed_choice_override: Callable = Callable()
var _simba_emergency_choice_override: Callable = Callable()
var _tuanfei_end_frames: Dictionary = {}
var _tuanfei_round_ledger: RoundLedger
var _tuanfei_round_generation := -1
var _tuanfei_round_callback: Callable = Callable()
var _david_rules_enabled := true
var _farming_upgrade_pending: Dictionary = {}
var _philipp_han_payment: Dictionary = {}
var _philipp_lantern_payment: Dictionary = {}
var _philipp_seals: Dictionary = {}
var _tony_skill_pending: Dictionary = {}
var _christine_yourong_override: Callable = Callable()
var _christine_ei_override: Callable = Callable()
var _christine_ei_depth := 0
var _sunny_time_phase_dive_override: Callable = Callable()
var _extra_turn_waiters: Array[Dictionary] = []
var _farming_peach_pending: Dictionary = {}
var _farming_peach_override: Callable = Callable()
# I05b-4a: pre-loss boundary; no skill is authorized by the diagnostic hook.
# I05b-4b supplies the actual once-per-round reaction and full virtual card.
var _card_loss_reaction_override: Callable = Callable()
var _card_loss_pending: Dictionary = {}
var _wrestling_rules_enabled := true # Server capability; clients cannot configure it.
var _wrestling_choice_override: Callable = Callable()
var _wrestling_resolving: Dictionary = {}
var _tim_penalties: Dictionary = {}
var _tim_penalty_pending: Dictionary = {}
var _tim_paixiong_reward_pairs: Array[Array] = []
var _tim_breath_ask_override: Callable = Callable()
var _tim_breath_win_override: Callable = Callable()
var _tim_penalty_targets_override: Callable = Callable()
var _pending_tim_farming_gains: Array = []
var _pending_tim_jiuchi_actors: Array = []
var _pending_steve_prep_learners: Array[Player] = []
var _last_completed_sacrifice: CardActionEvent = null
var _tim_peter_ignored_audiences: Array = []
var _sally_damage_order_override: Callable = Callable()
var action_history := ActionHistory.new()
var _history_hp: Dictionary = {}
var _history_panel: ActionHistoryPanel

func _history_event(kind: String, text: String, actor: Player = null, targets: Array = [], details: Dictionary = {}) -> void:
	if action_history.match_key.is_empty() or turn_manager == null: return
	var seats: Array = []
	details = {} if details.is_empty() else details.duplicate(true)
	var unit_targets: Array[String] = []
	if actor != null and not players.has(actor):
		var unit_id = unit_registry.id_for(actor)
		if not unit_id.is_empty(): details["actor_unit"] = unit_id
	for target in targets:
		if target is Player:
			if players.has(target): seats.append(target.seat_index)
			else:
				var unit_id = unit_registry.id_for(target)
				if not unit_id.is_empty(): unit_targets.append(unit_id)
		elif target is int: seats.append(target)
	if not unit_targets.is_empty(): details["unit_targets"] = unit_targets
	action_history.append(kind, text, turn_manager.turn_id, turn_manager.current_phase,
		actor.seat_index if actor != null else -1, seats, details)

# Only explicitly audited, already-public result messages call this helper.
func _public_result(msg: String, color: Color = Color(1, 1, 1, 0.55)) -> void:
	_history_event("result", msg)
	_update_debug(msg, color)

func _history_hp_changed(value: int, p: Player) -> void:
	var previous: int = _history_hp.get(p, value)
	_history_hp[p] = value
	if value == previous: return
	_history_event("hp", "%s 体力 %d→%d" % [p.player_name, previous, value], p, [], {"before": previous, "after": value})

@export var player_count: int = 5
@export var auto_start: bool = true

# LAN keeps the existing authoritative rules; only input ownership changes.
# Never rotate players/seat indices to make a remote player look like seat zero.
var lan_enabled := false
# Released attached-turn scheduling. Tests may disable it explicitly; generic
# registry fixtures still require FireDragonState attachment to become actors.
var _unit_turns_enabled := true
var lan_roster: Array[Dictionary] = []
var _input_seat := 0
var _native_unit_board: NativeUnitBoard
var _seat_banks: Dictionary = {}
var _bank_owner := 0

func _is_human(p: Player) -> bool:
	p = ActorIdentity.controller(players, unit_registry, p)
	return p != null and p.seat_index >= 0 and (lan_enabled or p.seat_index == 0)

func _local_player() -> Player:
	return players[_input_seat if lan_enabled else 0]

func _phase_actor(pid: int) -> Player:
	if not turn_manager.current_unit_id.is_empty():
		var entry = unit_registry.entry(turn_manager.current_unit_id)
		return entry.get("body")
	return players[pid] if pid >= 0 and pid < players.size() else null

func _play_actor() -> Player:
	if turn_manager.current_unit_id.is_empty() and turn_manager.play_actor_unit_id.is_empty():
		var seat = turn_manager.get_play_actor_idx()
		return players[seat] if seat >= 0 and seat < players.size() else null
	var key = turn_manager.get_play_actor_key()
	if typeof(key) == TYPE_STRING: return unit_registry.entry(key).get("body")
	return players[key] if typeof(key) == TYPE_INT and key >= 0 and key < players.size() else null

# Same retained-body membership semantics as players.has for a fixed player.
# Active authorization still checks life/phase/revision separately. A removed
# source can complete an established action, but cannot start a new one.
func _has_character_body(body: Player) -> bool:
	if players.has(body): return true
	if not is_instance_valid(body): return false
	var entry = unit_registry.entry(unit_registry.id_for(body))
	return not entry.is_empty() and entry.kind == UnitRegistry.Kind.FIRE_DRAGON and not body.unit_disappeared

# Ordinary terrain may receive Strike damage, but never owns a gesture or input.
# Check retained registry identity, rather than a display name or copied seat.
func _is_mountain_body(body: Player) -> bool:
	if not is_instance_valid(body): return false
	var entry = unit_registry.entry(unit_registry.id_for(body))
	return not entry.is_empty() and entry.kind == UnitRegistry.Kind.MOUNTAIN

# Target membership is separate from acting-body/input identity.
func _has_damage_target_body(body: Player) -> bool:
	if _has_character_body(body): return true
	return _is_mountain_body(body) and not body.unit_disappeared \
		and unit_registry.contains_active(body) and mountain_space.ids().has(unit_registry.id_for(body))

func _attached_turn_actor(seat: int) -> String:
	if not _unit_turns_enabled or _game_over or seat < 0 or seat >= players.size(): return ""
	for body in unit_registry.turn_units():
		var id = unit_registry.id_for(body)
		if unit_registry.controller(id) == players[seat] and body.is_alive() and fire_dragon_state.draw_count(id) == 1: return id
	return ""

func _character_order_from(actor: Player) -> Array[Player]:
	var units = unit_registry.turn_units()
	if units.is_empty(): return _spatial_from(actor)
	var circle: Array[Player] = []
	for fixed in spatial_players():
		circle.append(fixed)
		for unit in units:
			if unit_registry.controller(unit_registry.id_for(unit)) == fixed: circle.append(unit)
	var start = circle.find(actor)
	var result: Array[Player] = []
	if start < 0: return result
	for offset in circle.size(): result.append(circle[(start + offset) % circle.size()])
	return result

func _character_targets(source: Player) -> Array[Player]:
	var units = unit_registry.turn_units()
	if units.is_empty(): return players
	var result: Array[Player] = players.duplicate()
	for unit in units:
		if fire_dragon_state.stealth_allows_target(unit_registry.id_for(unit), source): result.append(unit)
	return result

func _can_target_body(source: Player, target: Player) -> bool:
	if players.has(target): return true
	if not is_instance_valid(target) or not unit_registry.contains_active(target): return false
	return fire_dragon_state.stealth_allows_target(unit_registry.id_for(target), source)

func _rescue_order_for_turn() -> Array[Player]:
	# Q41: a terrain judgment has a spatial rescue origin, not a playable
	# actor. Nested damage/dying retains that origin until the judgment ends.
	if not _mountain_judgment_contexts.is_empty():
		var frame = _mountain_judgment_contexts.back()
		if frame.generation == _dying_lifecycle_generation and frame.revision == turn_manager.get_context_revision():
			var circle: Array[Player] = frame.circle
			if _has_damage_target_body(frame.center): circle = _burning_camp_circle(frame.center)
			var origin = circle.find(frame.center)
			var terrain_order: Array[Player] = []
			if origin >= 0:
				for offset in range(1,circle.size()):
					var body = circle[(origin + offset) % circle.size()]
					if _has_character_body(body) and not body.is_dead(): terrain_order.append(body)
				return terrain_order
	var order = _character_order_from(_phase_actor(turn_manager.current_player_idx))
	if not order.is_empty(): return order
	# Q9: an established card can outlive its unit source. Rescue still starts
	# at the next remaining actor after that unit's retained controller anchor.
	if turn_manager.current_unit_id.is_empty(): return order
	order = _character_order_from(players[turn_manager.current_player_idx])
	if not order.is_empty(): order.append(order.pop_front())
	return order

func _set_input_player(p: Player) -> void:
	p = ActorIdentity.controller(players, unit_registry, p)
	if lan_enabled and p != null and _has_character_body(p):
		_input_seat = p.seat_index

func _exit_tree() -> void:
	mountain_space.reset()
	fire_dragon_state.reset()
	unit_registry.reset() # Invalidate retained unit handles before Nodes disappear.

func _select_time_bank(seat: int) -> void:
	if not lan_enabled or seat == _bank_owner: return
	_seat_banks[_bank_owner] = _bank_remaining
	_bank_owner = seat
	_bank_remaining = float(_seat_banks.get(seat, BANK_SECONDS))

const MODE_CLASSIC_IDENTITY := "classic_identity"
const MODE_AMBITIOUS_IDENTITY := "ambitious_identity"
const MODE_FREE_FOR_ALL := "free_for_all"
var _ambitious_state: AmbitiousIdentityState
var _ambitious_declaration_override: Callable = Callable()
var _timeweave_candidates_override: Callable = Callable()
var _timeweave_choice_override: Callable = Callable()

# 主菜单选中的武将（玩家0 使用），静态变量跨场景保留；直接加载游戏（测试）时默认凯文·罗本
static var selected_general: String = "凯文·罗本"
# 主菜单选中的对局人数（2/3 人乱斗、5 人标准），静态跨场景保留；直接加载默认 5 人
static var selected_players: int = 5
static var selected_mode: String = MODE_CLASSIC_IDENTITY
var game_mode: String = MODE_CLASSIC_IDENTITY
# 随机身份：true = 身份牌洗牌随机分配（主公仍开局公开）；false = 固定按座位（主公/忠臣/反贼/反贼/内奸）
static var random_identity: bool = true
# 随机武将：true = 所有玩家（含玩家0）从已实现武将里随机选；false = 玩家0用主菜单选择、其余稻草人
static var random_general: bool = true

var players: Array[Player] = []
var unit_registry := UnitRegistry.new()
var fire_dragon_state := FireDragonState.new()
var mountain_space := MountainSpace.new()
var _mountain_ledger: RoundLedger
# Development gate: no metadata-only Jim silently gains partial skills.
var _mountain_rules_enabled := true
# Public capability after I05a acceptance; explicit test overrides remain available.
var _peter_rules_enabled := true
var _peter_peach_override: Callable = Callable()
var _peter_exclusion_override: Callable = Callable()
var _peter_ignore_override: Callable = Callable()
var _jim_opening_pending: Dictionary = {}
var _jim_rebuild_pending: Dictionary = {}
var _jim_rebuild_choice_override: Callable = Callable()
var _jim_mountain_skill_pending: Dictionary = {}
var _jim_mountain_target_override: Callable = Callable()
var _jim_mountain_destination_override: Callable = Callable()
var _jim_gather_choice_override: Callable = Callable()
var _mountain_placement_override: Callable = Callable()
var deck: Deck
var turn_manager: TurnManager
# 武器/防具唯一性管理（每种装备全场仅一张，装备过即永久占用）
var equipment_pool: EquipmentPool

# --- UI 引用（场景提供）---
@onready var _debug_label: Label = $UI/DebugLabel
@onready var _log_label: Label = $UI/LogLabel
@onready var _countdown_label: Label = $UI/CountdownLabel

# ---- 倒计时（出牌阶段/响应弹窗）----
# 每步倒计时：出牌/响应时重置为 30 秒
var _step_remaining: float = 0.0
# 整局通用储备：30 秒，只扣不加（每步 30 秒耗尽后开始扣）
var _bank_remaining: float = 30.0
var _countdown_active: bool = false
var _countdown_on_timeout: Callable = Callable()
# 实时日志显示剩余时间（5 秒后消失）
var _log_remaining: float = 0.0
const STEP_SECONDS: float = 30.0
const BANK_SECONDS: float = 30.0
@onready var _bottom_bar: ColorRect = $UI/BottomBar
@onready var _self_info_container: VBoxContainer = $UI/BottomBar/SelfInfo
@onready var _play_area_container: VBoxContainer = $UI/BottomBar/PlayArea
@onready var _quick_play_container: VBoxContainer = $UI/BottomBar/QuickPlay
@onready var _detail_popup_root: ColorRect = $UI/DetailPopup

# Dynamic presentation slots; fixed player IDs remain independent of layout.
@onready var _seat_board: Control = $UI/SeatBoard
var _player_positions: Array[Control] = []

# --- 自建 UI 元素 ---
var _play_btn: Button
var _end_play_btn: Button
var _egg_heal_btn: Button
var _summon_dragon_btn: Button
var _roar_btn: Button
var _basketball_strike_btn: Button
var _jack_gang_btn: Button
var _benny_order_btn: Button
var _cancel_target_btn: Button
var _confirm_target_btn: Button

# 其他玩家的面板
var _other_player_panels: Array[Control] = []
var _self_info_panel: Control

var _selector_scene = preload("res://Scenes/CardSelector.tscn")
const _ROAR_PROMPT_SCRIPT = preload("res://Scripts/RoarChoicePrompt.gd")
const _MOUNTAIN_PROMPT_SCRIPT = preload("res://Scripts/MountainPlacementPrompt.gd")
const _DETAIL_POPUP_SCENE = preload("res://Scenes/PlayerDetailPopup.tscn")

# 目标选择模式状态
var _is_targeting: bool = false
var _targeting_card_sub: CardData.CardSubType = -1
var _card_target_generation: int = 0
var _card_target_confirm_owner: int = -1
var _sao_opportunity_generation: int = 0
# 从「已确定的牌」点击进入出牌流程时，保留待支付的原资源；只在使用真正成立时移除。
var _pending_determined_card: CardBase = null

# 铁索连环选择模式（1-2 名目标）
var _is_iron_chain_targeting: bool = false
var _iron_chain_targets: Array[Player] = []

# 方天画戟多目标选择模式（攻击范围内任意数量目标）
var _is_multi_targeting: bool = false
var _multi_targets: Array[Player] = []

# 【贤者的加护】拼点目标选择模式
var _is_sage_targeting: bool = false

# 无懈可击响应测试钩子（正常游戏不设置）：返回 true = 玩家0打出无懈
var _nullify_override: Callable = Callable()
var _farming_nullification_override: Callable = Callable()

# 舍己为人响应测试钩子（正常游戏不设置）：返回 true = 玩家0打出舍己为人
var rule_scheduler = RuleScheduler.new()
var yudaxi = YudaxiResolver.new()
var _sacrifice_override: Callable = Callable()
# 座位无关的舍己决策入口；默认AI策略仍在D03接入。
var _sacrifice_actor_override: Callable = Callable()
var ai_driver = DecisionDriver.new()
var ai_pacer = AiActionPacer.new()
var _ai_running_revisions: Dictionary = {}
var _ai_hand_snapshot: HandSelection
var _ai_terrain_snapshot: Array = []
var _ai_simba_context: Dictionary = {}
var _ai_sunny_context: Dictionary = {} # Server-only body epochs; never sent to chooser.
var _ai_offered_actions: Array = []
var _ai_response_override: Callable = Callable()
var _prep_replace_override: Callable = Callable()
var _prep_steal_pick_override: Callable = Callable()
var _borrowed_second_target_override: Callable = Callable()
var _borrowed_strike_override: Callable = Callable()
var _borrowed_extra_targets_override: Callable = Callable()

# AOE 响应测试钩子（正常游戏不设置，南蛮/万箭）：返回 true = 玩家0打出响应牌
var _aoe_override: Callable = Callable()

# 烈火盾测试钩子（正常游戏不设置）：返回 true = 拆/顺目标失去1体力使该牌对自己无效
var _liehuo_override: Callable = Callable()

# 灾厄袍转移目标测试钩子（正常游戏不设置）：返回目标 Player 或 "cancel"
var _calamity_robe_target_override: Callable = Callable()

# 贤者的加护濒死保命测试钩子（正常游戏不设置）：返回 true = 使用保命（弃所有牌复原摸四张）
var _sage_save_override: Callable = Callable()

# Test-only decision boundary; production uses the controller-owned timed UI.
var _medicine_choice_override: Callable = Callable()
var _medicine_pending: Dictionary = {}
var _medicine_serial := 0
const RESCUE_EGG := 1000001 # Skill response, deliberately outside CardSubType.
const RESCUE_FIELD_PEACH := 1000002 # Explicit field cost, still a Peach for rules.
const RESCUE_HAN := 1000003
var _egg_heal_override: Callable = Callable()
var _egg_heal_pending := false
var _egg_rescue_turns: Dictionary = {}
var _summon_dragon_pending: Dictionary = {}
var _summon_dragon_serial := 0
var _roar_pending := false
var _roar_choice_override: Callable = Callable()

# 凯文·罗本【你个壊货】发动测试钩子（正常游戏不设置）：返回 true = 发动拼点
var _kaiwen_override: Callable = Callable()

# 选牌区域测试钩子（正常游戏不设置，顺/拆）：返回 "hand" / "equip" / "judgment" / "cancel"
var _zone_pick_override: Callable = Callable()

# 装备选择测试钩子（正常游戏不设置，顺/拆选装备槽）：返回槽位名如 "armor" / "cancel"
var _equip_pick_override: Callable = Callable()

# 【下跪】确认弹窗结果信号（独立 signal，避免与响应流程 _response_ready 串线）
signal _kneel_cfm_result(result: bool)

# 短提示（居中浮层，自动淡出）
var _toast_label: Label
var _toast_remaining: float = 0.0

# 劣马转移目标测试钩子（正常游戏不设置）：返回目标 Player 或 "cancel"
var _minus_mule_target_override: Callable = Callable()
var _plus_mule_target_override: Callable = Callable()

# 武器替换确认测试钩子（正常游戏不设置）：返回 true = 玩家0同意替换武器
var _weapon_replace_override: Callable = Callable()

# 满坐骑槽替换选择测试钩子（正常游戏不设置）：返回槽位名或 "cancel"
var _mount_replace_override: Callable = Callable()

# 丈八蛇矛流失测试钩子（正常游戏不设置）：返回 0-3（流失的体力数）
var _zhangba_override: Callable = Callable()

# 雌雄双股剑测试钩子（正常游戏不设置）：
# _chixiong_activate_override：返回 true = 使用者（玩家0）发动雌雄双股剑
# _chixiong_target_override：返回 true = 目标（玩家0）选择弃一张手牌，false = 令使用者摸牌
var _chixiong_activate_override: Callable = Callable()
var _chixiong_target_override: Callable = Callable()

# 寒冰剑测试钩子（正常游戏不设置）：返回 true = 玩家0 发动寒冰剑（防止伤害弃两张）
var _ice_sword_override: Callable = Callable()

# 贯石斧测试钩子（正常游戏不设置）：返回 true = 玩家0 发动贯石斧（弃坐骑强制命中）
var _guanshi_override: Callable = Callable()

# 贯石斧弃马测试钩子（正常游戏不设置）：返回要弃置的坐骑槽位（如 "mount_1"）
var _guanshi_mount_override: Callable = Callable()

# 出闪测试钩子（正常游戏不设置）：返回 true = 响应者打出【闪】（对任意响应者生效，含 AI）
var _dodge_override: Callable = Callable()

# 目标确认弹窗测试钩子（正常游戏不设置）：返回 true = 玩家0确认出牌
var _target_confirm_override: Callable = Callable()

# 命运之刃测试钩子（正常游戏不设置）：返回 true = 玩家0弃置命运之刃防止致命伤害
var _fate_blade_override: Callable = Callable()

# 勾镰爪测试钩子（正常游戏不设置）：返回要获得的坐骑槽位（如 "mount_1"），"cancel" = 放弃发动
var _gou_lian_slot_override: Callable = Callable()

# 【下跪】确认弹窗测试钩子（正常游戏不设置）：返回 true = 发动/解除，false = 取消
var _kneel_override: Callable = Callable()
var _kneel_execution_generation: int = 0
var _kneel_execution_owner: int = -1

# 猜拳拼点测试钩子（正常游戏不设置）：返回指定玩家出的拳（0=石头 1=剪刀 2=布）
var _rps_override: Callable = Callable()

# 噬血之刃测试钩子（正常游戏不设置）：返回 true = 玩家0发动噬血之刃（拼点）
var _bloodthirsty_override: Callable = Callable()

# 灾厄剑转移测试钩子（正常游戏不设置）：返回目标 Player 或 "cancel" = 放弃转移
var _calamity_target_override: Callable = Callable()

# 濒死自救测试钩子（正常游戏不设置）：返回 true = 玩家0使用【桃】自救（没桃照样用不了）
var _dying_peach_override: Callable = Callable()
# 救援决策测试钩子：(出牌者, 濒死者, 合法牌型数组) -> 牌型或 -1（放弃）。
# 只替代决策，不绕过确认时的合法性和实际支付。
var _rescue_choice_override: Callable = Callable()

# 比尔·盖伊测试钩子（正常游戏不设置）：
# _shensu_override：返回 true = 发动【神速】；_shensu_option_override：返回 1/2 = 选哪项；
# _shensu_target_override：神速杀目标玩家（Player 对象，null=取消）
# _gay_x_override：返回 X = 【Gay】弃牌数（0=取消）
var _shensu_override: Callable = Callable()
var _shensu_option_override: Callable = Callable()
var _shensu_target_override: Callable = Callable()
var _gay_x_override: Callable = Callable()

# 【是~啊~】测试钩子（正常游戏不设置）：返回 "skill"（发动，流失体力不消耗手牌）/ "card"（不发动，照常消耗）/ "cancel"（取消，视为没有打出）
var _yes_ah_override: Callable = Callable()
# 【苕】测试钩子（正常游戏不设置）：
# _sao_type_override：返回 "weapon" / "armor" / "mount" / "cancel"（暗置类型选择）
# _sao_reveal_override：返回 true = 玩家0同意明置（明置时机询问 / 抢先明置）
# _sao_reveal_sub_override：返回要明置的具体装备 CardSubType（如 CardData.CardSubType.ICE_SWORD），-1 = 取消
# _sao_menu_override：已暗置时菜单选择，0 = 明置 / 1 = 替换 / -1 = 取消
var _sao_type_override: Callable = Callable()
var _sao_reveal_override: Callable = Callable()
var _sao_reveal_sub_override: Callable = Callable()
var _sao_reveal_slot_override: Callable = Callable()  # 测试：多张暗置时选择具体槽位
var _sao_transfer_declare_override: Callable = Callable()  # 测试钩子：暗置装备离区后由原持有者声明
var _sao_menu_override: Callable = Callable()

# 【是~啊~】本张锦囊是否已激活技能（激活后消耗手牌改为流失体力）
var _yes_ah_active: bool = false
# 【苕】明置询问：同一个行动窗口内只问一次
var _reveal_ask_pending: bool = true

# ============================
#  阵亡 / 胜负状态
# ============================
# 游戏是否已结束（胜负已分）：结束弹窗显示后不再推进回合
var _game_over: bool = false
var _game_over_overlay: Control = null
# 已走完阵亡管线的角色（防重复处理：一名角色一局只阵亡一次）
var _dead_processed: Array[Player] = []
# 尚未完成的濒死窗口：同一角色不重开，嵌套窗口全部结束后才检查终局。
var _dying_contexts: Dictionary = {}
var _dying_lifecycle_generation: int = 0
# Judgment-scoped spatial origins only; terrain never gets ActorIdentity/input.
var _mountain_judgment_contexts: Array[Dictionary] = []
var _timeweave_spatial_relocation: Dictionary = {}
var _sage_save_serial: int = 0
var _sage_save_pending: Dictionary = {}
var _rescue_choice_serial: int = 0
var _rescue_choice_pending: Dictionary = {}
# 跳过阵亡角色回合时的重入保护（next_turn 会同步触发 START 阶段回调）
var _skipping_dead: bool = false

# 【装逼】（史蒂芬·彼特先斯）：点击头像 → 详情弹窗 → 技能发动 + 目标选择模式
var _is_zhuangbi_targeting: bool = false
var _zhuangbi_blocked_this_phase: bool:
	get: return turn_manager.phase_skill_used("zhuangbi_blocked")
	set(value): turn_manager.set_phase_skill_used("zhuangbi_blocked", value)
var _zhuangbi_targets: Array[Player] = []

# 【拍胸脯】测试钩子（正常游戏不设置）：返回 true = 玩家0发动【拍胸脯】（要求伤害来源弃一张手牌）
var _paixiong_override: Callable = Callable()
# 【装逼】再发动测试钩子（正常游戏不设置）：返回 true = 玩家0在赢局后再次使用【装逼】
var _zhuangbi_again_override: Callable = Callable()
var _zhuangbi_execution_generation: int = 0
var _zhuangbi_execution_owner: int = -1
# 【霸王】决斗响应测试钩子（正常游戏不设置）：返回 true = 玩家0响应决斗时出【杀】（第一次出牌询问）
var _duel_respond_override: Callable = Callable()
# 【霸王】决斗第二张杀测试钩子（正常游戏不设置）：返回 true = 玩家0响应决斗打出第一张杀后继续出第二张
var _duel_second_override: Callable = Callable()
# 【校园霸主】（杰基·斯特朗）：目标选择模式
var _is_campus_targeting: bool = false                          
var _campus_execution_generation: int = 0
var _campus_execution_owner: int = -1
# 【神速】（比尔·盖伊）：回合开始选项1 的杀目标选择中
var _is_shensu_targeting: bool = false
var _shensu_execution_generation: int = 0
var _shensu_execution_owner: int = -1
var _shensu_target_generation: int = 0
var _shensu_target_bodies: Array[Player] = []
var _shensu_target_answer: ChoicePromptAnswer
var _start_phase_generation: int = 0
var _start_phase_owner: int = -1
# 【Gay】（比尔·盖伊）：回复目标选择中
var _is_gay_targeting: bool = false
var _gay_execution_generation: int = 0
var _gay_execution_owner: int = -1
# 【Gay】按实际操作者与规则阶段登记，响应返回不刷新。
var _gay_used: bool:
	get: return turn_manager.phase_skill_used("gay")
	set(value): turn_manager.set_phase_skill_used("gay", value)
# 【觉醒】三选一测试钩子（正常游戏不设置）：返回 1 / 2 / 3（觉醒效果选择）
var _awaken_pick_override: Callable = Callable()

# 内部历史ID保持不变：lanzhonghou = 交换【没用】，meiyong = 赠送【烂忠厚】。
# ---- 【没用】（麦克斯·欧尼斯特）：出牌阶段限一次，弃 X 张牌交换两名角色的 X 个装备区域 ----
var _lanzhonghou_used: bool:
	get: return turn_manager.phase_skill_used("max_exchange")
	set(value): turn_manager.set_phase_skill_used("max_exchange", value)
var _is_lanzhonghou_targeting: bool = false         # 选择两名角色中
var _lanzhonghou_selected: Array[Player] = []       # 已选角色（0/1 个，选满 2 个进入区域选择）
var _lanzhonghou_pending: Array = []                # 待执行交换（确认后统一结算）：{a, slot_a, b, slot_b, ok}
var _lanzhonghou_execution_generation: int = 0
var _lanzhonghou_execution_owner: int = -1
# 测试钩子（正常游戏不设置）：
var _lanzhonghou_char_override: Callable = Callable()    # 返回 Array[Player] = [A, B]（两名角色）
var _lanzhonghou_zone_override: Callable = Callable()    # 返回 "weapon"/"armor"/"mount"/"done"/"cancel"（区域选择循环）
var _lanzhonghou_mount_override: Callable = Callable()   # 返回 {"a": 槽位, "b": 槽位} 或 "cancel"（坐骑槽选择）
var _lanzhonghou_hidden_first_override: Callable = Callable()  # 测试钩子：双暗置时返回 true 表示 A 先声明

# ---- 【烂忠厚】（麦克斯·欧尼斯特）：回合开始阶段摸一张牌并跳过自己的一个阶段 ----
var _is_meiyong_targeting: bool = false             # 选择目标中
var _meiyong_execution_generation: int = 0
var _meiyong_execution_owner: int = -1
var _meiyong_target_generation: int = 0
var _meiyong_target_bodies: Array[Player] = []
var _meiyong_target_answer: ChoicePromptAnswer
var _meiyong_combined_state: Dictionary = {}
var _meiyong_option: int = -1                       # 0=判定 / 1=摸牌 / 2=出牌
# 测试钩子（正常游戏不设置）：
var _meiyong_override: Callable = Callable()             # 返回 true = 发动【烂忠厚】
var _meiyong_option_override: Callable = Callable()      # 返回 0/1/2（三选一）
var _meiyong_target_override: Callable = Callable()      # 返回 Player（目标角色）

# 【烂忠厚】目标选择结果（返回 Player，null = 取消）
signal _meiyong_pick_result(target: Player)                       
signal _shensu_pick_result(target: Player)                       
# 【没用】区域选择结果（"weapon"/"armor"/"mount"/"done"/"cancel"）
signal _lanzhonghou_zone_result(zone: String)
# 【没用】坐骑槽选择结果（返回槽位，"cancel" = 取消）
signal _lanzhonghou_mount_result(slot: String)

# 【苕】可明置的装备列表（武器/防具/马）
const SAO_WEAPON_SUBS: Array[int] = [
	CardData.CardSubType.LIANNU, CardData.CardSubType.ZHUGE_LIANNU, CardData.CardSubType.QINGLONG_BLADE,
	CardData.CardSubType.ZHANGBA_SPEAR, CardData.CardSubType.CHIXIONG_SHUANGGU, CardData.CardSubType.ICE_SWORD,
	CardData.CardSubType.QINGGANG_SWORD, CardData.CardSubType.GUDING_BLADE, CardData.CardSubType.GUANSHI_AXE,
	CardData.CardSubType.QILING_BOW, CardData.CardSubType.POFENG_SPEAR, CardData.CardSubType.FANGTIAN_HALBERD,
	CardData.CardSubType.FATE_BLADE, CardData.CardSubType.GOU_LIAN_CLAW, CardData.CardSubType.BLOODTHIRSTY_BLADE,
	CardData.CardSubType.CALAMITY_SWORD, CardData.CardSubType.HEAL_STAFF, CardData.CardSubType.RAGING_AXE,
	CardData.CardSubType.SOUL_BLADE,
]
const SAO_ARMOR_SUBS: Array[int] = [
	CardData.CardSubType.RENWANG_DUN, CardData.CardSubType.BAIHUA_SKIRT, CardData.CardSubType.QIXING_PAO,
	CardData.CardSubType.SILVER_LION, CardData.CardSubType.SHENGGUANG_BAIYI, CardData.CardSubType.BAGUA_ZHEN,
	CardData.CardSubType.TENGJIA, CardData.CardSubType.ZHANQI, CardData.CardSubType.LIEHUO_SHIELD,
	CardData.CardSubType.QINGGANG_SHIELD, CardData.CardSubType.THORN_ARMOR, CardData.CardSubType.CALAMITY_ROBE,
	CardData.CardSubType.SAGE_PROTECTION,
]
const SAO_MOUNT_SUBS: Array[int] = [
	CardData.CardSubType.MOUNT_PLUS, CardData.CardSubType.MOUNT_MINUS,
	CardData.CardSubType.MULE_PLUS, CardData.CardSubType.MULE_MINUS,
]

# 摄魂刀测试钩子（正常游戏不设置）：
# _soul_blade_activate_override：返回 true = 玩家0发动摄魂刀拼点
# _soul_blade_discard_override：返回 true = 玩家0弃手牌令目标翻面
var _soul_blade_activate_override: Callable = Callable()
var _soul_blade_discard_override: Callable = Callable()
var _hand_discard_override: Callable = Callable()

# 猜拳拼点（石头/剪刀/布）
const RPS_ROCK = 0
const RPS_PAPER = 1
const RPS_SCISSORS = 2
# 拼点结果（发起者视角）
const RPS_WIN = 1
const RPS_DRAW = 0
const RPS_LOSE = -1
const RPS_INVALID = -2 # 与石头0/布1/剪刀2及胜负1/0/-1均不同；只表示动作失效。

func _ready():
	# Model/layout accepts 2～10; public modes remain gated by the menu/H02.
	player_count = GameManager.selected_players
	game_mode = GameManager.selected_mode
	deck = Deck.new()
	equipment_pool = EquipmentPool.new()

	turn_manager = TurnManager.new()
	turn_manager.player_count = player_count
	add_child(turn_manager)
	turn_manager.phase_changed.connect(_on_phase_changed)
	turn_manager.turn_ended.connect(_on_turn_ended)
	turn_manager.extra_turn_restored.connect(_on_extra_turn_restored)
	game_over.connect(_on_game_over)

	_seat_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_seat_board.resized.connect(_layout_player_panels)

	_create_ui()

	if auto_start:
		start_game()

# ============================
#  UI 构建
# ============================

func _create_ui():
	# Independent of rule buttons/target selection; no callbacks submit game actions.
	if not lan_enabled:
		_history_panel = ActionHistoryPanel.new()
		_history_panel.z_index = 50 # Above board, below mandatory rule overlays.
		_history_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		_history_panel.offset_left = -210
		_history_panel.offset_right = 210
		_history_panel.offset_top = 130
		$UI.add_child(_history_panel)
		_history_panel.bind(action_history)
		_jack_gang_btn = Button.new()
		_jack_gang_btn.text = "杠"
		_jack_gang_btn.z_index = 101
		_jack_gang_btn.visible = false
		_jack_gang_btn.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		_jack_gang_btn.offset_left = -128
		_jack_gang_btn.offset_right = -16
		_jack_gang_btn.offset_top = -64
		_jack_gang_btn.offset_bottom = -16
		_jack_gang_btn.pressed.connect(func(): _perform_jack_gang(_local_player()))
		$UI.add_child(_jack_gang_btn)
		_benny_order_btn = Button.new()
		_benny_order_btn.text = "命令信徒行动"
		_benny_order_btn.z_index = 101
		_benny_order_btn.hide()
		$UI.add_child(_benny_order_btn)
		_benny_order_btn.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		_benny_order_btn.offset_left = -184
		_benny_order_btn.offset_right = -16
		_benny_order_btn.offset_top = -64
		_benny_order_btn.offset_bottom = -16
		_benny_order_btn.pressed.connect(func(): _perform_benny_strike_order(_local_player()))
	_debug_label.text = "初始化中..."
	_countdown_label.text = ""
	_log_label.text = ""

	# 底栏 - 左侧：己方状态
	_self_info_panel = _create_player_info_panel(_self_info_container, null)
	_self_info_container.mouse_filter = 0

	# 底栏 - 中间：出牌区
	var play_row = HBoxContainer.new()
	_play_btn = Button.new()
	_play_btn.text = "出牌"
	_play_btn.custom_minimum_size = Vector2(120, 40)
	_play_btn.pressed.connect(_on_play_btn_pressed)
	_play_btn.visible = false
	_play_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	play_row.add_child(_play_btn)
	_summon_dragon_btn = Button.new()
	_summon_dragon_btn.text = "召唤火龙"
	_summon_dragon_btn.custom_minimum_size = Vector2(180, 40)
	_summon_dragon_btn.visible = false
	_summon_dragon_btn.pressed.connect(func(): _on_summon_dragon_clicked(_local_player()))
	play_row.add_child(_summon_dragon_btn)
	_roar_btn = Button.new()
	_roar_btn.text = "恶龙咆哮"
	_roar_btn.custom_minimum_size = Vector2(180, 40)
	_roar_btn.visible = false
	_roar_btn.pressed.connect(func(): _on_roar_clicked(_local_player()))
	play_row.add_child(_roar_btn)
	_play_area_container.add_child(play_row)

	_end_play_btn = Button.new()
	_end_play_btn.text = "结束出牌"
	_end_play_btn.custom_minimum_size = Vector2(120, 40)
	_end_play_btn.pressed.connect(_on_end_play_pressed)
	_end_play_btn.visible = false
	_play_area_container.add_child(_end_play_btn)
	_egg_heal_btn = Button.new()
	_egg_heal_btn.text = "弃蛋回复2体力"
	_egg_heal_btn.custom_minimum_size = Vector2(180, 40)
	_egg_heal_btn.visible = false
	_egg_heal_btn.pressed.connect(func(): _on_egg_heal_clicked(_local_player()))
	# Separate quick-action column: three 40px buttons overflow the 110px
	# central play area. Keep the existing play/end/target layout unchanged.
	_quick_play_container.add_child(_egg_heal_btn)
	_basketball_strike_btn = Button.new()
	_basketball_strike_btn.text = "篮球杀"
	_basketball_strike_btn.custom_minimum_size = Vector2(180, 40)
	_basketball_strike_btn.visible = false
	_basketball_strike_btn.pressed.connect(func(): _perform_basketball_strike(_play_actor()))
	_quick_play_container.add_child(_basketball_strike_btn)

	# 取消目标选择按钮（平时隐藏）
	_cancel_target_btn = Button.new()
	_cancel_target_btn.text = "取消选择"
	_cancel_target_btn.custom_minimum_size = Vector2(120, 40)
	_cancel_target_btn.pressed.connect(_on_cancel_target_pressed)
	_cancel_target_btn.visible = false
	_play_area_container.add_child(_cancel_target_btn)

	# 多目标确认按钮（方天画戟，平时隐藏）
	_confirm_target_btn = Button.new()
	_confirm_target_btn.text = "确认出牌（0 名目标）"
	_confirm_target_btn.custom_minimum_size = Vector2(160, 40)
	_confirm_target_btn.pressed.connect(_on_confirm_multi_target)
	_confirm_target_btn.visible = false
	_confirm_target_btn.disabled = true
	_play_area_container.add_child(_confirm_target_btn)

	# 底栏 - 右侧：快捷出牌（占位）
	var quick_title = Label.new()
	quick_title.text = "快捷出牌"
	quick_title.add_theme_color_override("font_color", Color(0.5, 0.5, 0.6))
	quick_title.add_theme_font_size_override("font_size", 12)
	_quick_play_container.add_child(quick_title)

	var quick_placeholder = Label.new()
	quick_placeholder.text = "（待实现）"
	quick_placeholder.add_theme_color_override("font_color", Color(0.35, 0.35, 0.45))
	quick_placeholder.add_theme_font_size_override("font_size", 11)
	_quick_play_container.add_child(quick_placeholder)

# ============================
#  玩家信息面板
# ============================

func _create_player_info_panel(parent: Node, player: Player) -> Control:
	var panel = Control.new()
	panel.custom_minimum_size = Vector2(200, 100)
	panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	parent.add_child(panel)
	# 四周位置容器（非 Container）：面板居中于容器（底栏 SelfInfo 是 VBox 由容器管理）
	if not parent is Container:
		panel.anchor_left = 0.5
		panel.anchor_right = 0.5
		panel.anchor_top = 0.5
		panel.anchor_bottom = 0.5
		panel.offset_left = -100
		panel.offset_right = 100
		panel.offset_top = -50
		panel.offset_bottom = 50

	var avatar_bg = ColorRect.new()
	avatar_bg.size = Vector2(56, 56)
	avatar_bg.position = Vector2(4, 4)
	avatar_bg.color = Color(0.15, 0.15, 0.22)
	avatar_bg.mouse_filter = 2
	panel.add_child(avatar_bg)

	var avatar_label = Label.new()
	avatar_label.text = "🦊"
	avatar_label.position = Vector2(8, 4)
	avatar_label.size = Vector2(48, 56)
	avatar_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	avatar_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	avatar_label.add_theme_font_size_override("font_size", 32)
	avatar_label.mouse_filter = 2
	panel.add_child(avatar_label)

	var name_label = Label.new()
	name_label.position = Vector2(64, 2)
	name_label.size = Vector2(136, 22)
	name_label.clip_text = true
	name_label.add_theme_font_size_override("font_size", 13)
	name_label.add_theme_color_override("font_color", Color(0.95, 0.95, 0.85))
	name_label.mouse_filter = 2
	panel.add_child(name_label)

	var hp_label = Label.new()
	hp_label.position = Vector2(64, 26)
	hp_label.size = Vector2(136, 20)
	hp_label.add_theme_font_size_override("font_size", 14)
	hp_label.add_theme_color_override("font_color", Color(0.8, 0.9, 1.0))
	hp_label.mouse_filter = 2
	panel.add_child(hp_label)

	var hand_label = Label.new()
	hand_label.position = Vector2(64, 48)
	hand_label.size = Vector2(136, 20)
	hand_label.add_theme_font_size_override("font_size", 13)
	hand_label.add_theme_color_override("font_color", Color(0.9, 0.8, 0.6))
	hand_label.mouse_filter = 2
	panel.add_child(hand_label)

	var identity_label = Label.new()
	identity_label.position = Vector2(64, 68)
	identity_label.size = Vector2(136, 20)
	identity_label.add_theme_font_size_override("font_size", 11)
	identity_label.add_theme_color_override("font_color", Color(0.8, 0.6, 0.4))
	identity_label.mouse_filter = 2
	panel.add_child(identity_label)

	var hp_bar_bg = ColorRect.new()
	hp_bar_bg.position = Vector2(64, 90)
	hp_bar_bg.size = Vector2(120, 8)
	hp_bar_bg.color = Color(0.15, 0.15, 0.15)
	hp_bar_bg.mouse_filter = 2
	panel.add_child(hp_bar_bg)

	var hp_bar = ColorRect.new()
	hp_bar.position = Vector2(64, 90)
	hp_bar.size = Vector2(120, 8)
	hp_bar.color = Color(0.25, 0.55, 0.25)
	hp_bar.mouse_filter = 2
	panel.add_child(hp_bar)

	# 酒标记（默认隐藏）
	var wine_indicator = Label.new()
	wine_indicator.text = "🍺"
	wine_indicator.position = Vector2(4, 40)
	wine_indicator.size = Vector2(20, 20)
	wine_indicator.add_theme_font_size_override("font_size", 14)
	wine_indicator.mouse_filter = 2
	wine_indicator.visible = false
	panel.add_child(wine_indicator)

	# 连环标记（默认隐藏）
	var chain_indicator = Label.new()
	chain_indicator.text = "🔗"
	chain_indicator.position = Vector2(28, 40)
	chain_indicator.size = Vector2(20, 20)
	chain_indicator.add_theme_font_size_override("font_size", 14)
	chain_indicator.mouse_filter = 2
	chain_indicator.visible = false
	panel.add_child(chain_indicator)

	# 武将牌反面标记（摄魂刀翻面，默认隐藏）
	var facedown_indicator = Label.new()
	facedown_indicator.text = "🃏"
	facedown_indicator.position = Vector2(52, 40)
	facedown_indicator.size = Vector2(20, 20)
	facedown_indicator.add_theme_font_size_override("font_size", 14)
	facedown_indicator.mouse_filter = 2
	facedown_indicator.visible = false
	panel.add_child(facedown_indicator)

	# 【下跪】状态标记（布鲁斯·萨维奇，默认隐藏）
	var kneeling_indicator = Label.new()
	kneeling_indicator.text = "🙇"
	kneeling_indicator.position = Vector2(76, 40)
	kneeling_indicator.size = Vector2(20, 20)
	kneeling_indicator.add_theme_font_size_override("font_size", 14)
	kneeling_indicator.mouse_filter = 2
	kneeling_indicator.visible = false
	panel.add_child(kneeling_indicator)

	# 判定牌数量标记（延时锦囊，默认隐藏）
	var judgment_indicator = Label.new()
	judgment_indicator.text = ""
	judgment_indicator.position = Vector2(4, 62)
	judgment_indicator.size = Vector2(56, 18)
	judgment_indicator.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	judgment_indicator.add_theme_font_size_override("font_size", 11)
	judgment_indicator.add_theme_color_override("font_color", Color(1.0, 0.55, 0.35))
	judgment_indicator.mouse_filter = 2
	panel.add_child(judgment_indicator)

	var prep_indicator = Label.new()
	prep_indicator.position = Vector2(4, 80)
	prep_indicator.size = Vector2(56, 18)
	prep_indicator.add_theme_font_size_override("font_size", 11)
	prep_indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prep_indicator.visible = false
	panel.add_child(prep_indicator)

	panel.set_meta("avatar_label", avatar_label)
	panel.set_meta("name_label", name_label)
	panel.set_meta("hp_label", hp_label)
	panel.set_meta("hand_label", hand_label)
	panel.set_meta("identity_label", identity_label)
	panel.set_meta("hp_bar", hp_bar)
	panel.set_meta("wine_indicator", wine_indicator)
	panel.set_meta("chain_indicator", chain_indicator)
	panel.set_meta("facedown_indicator", facedown_indicator)
	panel.set_meta("kneeling_indicator", kneeling_indicator)
	panel.set_meta("judgment_indicator", judgment_indicator)
	panel.set_meta("prep_indicator", prep_indicator)
	panel.set_meta("player", player)

	panel.gui_input.connect(_on_player_panel_click.bind(panel))

	return panel

func _update_player_panel(panel: Control, player: Player):
	if not panel or not player:
		return

	var name_label: Label = panel.get_meta("name_label")
	var hp_label: Label = panel.get_meta("hp_label")
	var hand_label: Label = panel.get_meta("hand_label")
	var identity_label: Label = panel.get_meta("identity_label")
	var hp_bar: ColorRect = panel.get_meta("hp_bar")

	name_label.text = "%s · %s" % [player.player_name, player.general_name]
	panel.tooltip_text = name_label.text
	hp_label.text = "❤ %d/%d" % [player.hp, player.max_hp]
	hand_label.text = "手牌：%d 张" % player.hand_size()
	var follower_owner = benny_follower_owner_seat(player)
	if follower_owner >= 0:
		hand_label.text += " · 信徒"
		panel.tooltip_text += "\n%d号施加的信徒" % (follower_owner + 1)
	# 本人始终知道自己的身份；他人只显示已公开身份。
	var viewer: Player = _local_player() if not players.is_empty() else null
	var visible_identity := PlayerObservation.visible_identity(player, viewer)
	if player.identity == "":
		identity_label.text = ""
	elif visible_identity != "":
		identity_label.text = "【%s】" % visible_identity
	else:
		identity_label.text = "【?】"
	# 身份颜色：主公金 / 忠臣绿 / 反贼红 / 内奸紫（未公开灰色）
	match visible_identity:
		"主公":
			_set_label_font_color(identity_label, Color(1, 0.85, 0.3))
		"忠臣":
			_set_label_font_color(identity_label, Color(0.45, 0.9, 0.45))
		"反贼":
			_set_label_font_color(identity_label, Color(0.95, 0.4, 0.35))
		"内奸":
			_set_label_font_color(identity_label, Color(0.75, 0.5, 0.95))
		_:
			_set_label_font_color(identity_label, Color(0.6, 0.6, 0.65))
	# 阵亡：面板置灰
	panel.modulate = Color(0.45, 0.45, 0.45, 1) if not player.is_alive() else Color.WHITE

	var ratio = clampf(float(player.hp) / float(maxi(1, player.max_hp)), 0, 1)
	hp_bar.size.x = 120 * ratio
	if ratio > 0.5:
		hp_bar.color = Color(0.25, 0.55, 0.25)
	elif ratio > 0.25:
		hp_bar.color = Color(0.6, 0.5, 0.15)
	else:
		hp_bar.color = Color(0.55, 0.2, 0.15)

	# 更新酒标记
	var wine_indicator: Label = panel.get_meta("wine_indicator")
	var is_current = (turn_manager.get_play_actor_idx() == player.seat_index)
	wine_indicator.visible = is_current and player.wine_attack_bonus() > 0

	# 更新连环标记
	var chain_indicator: Label = panel.get_meta("chain_indicator")
	chain_indicator.visible = player.chained

	# 更新武将牌反面标记
	var facedown_indicator: Label = panel.get_meta("facedown_indicator")
	facedown_indicator.visible = player.facedown

	# 更新【下跪】状态标记
	var kneeling_indicator: Label = panel.get_meta("kneeling_indicator")
	kneeling_indicator.visible = _is_kneeling(player)

	# 更新判定牌数量标记
	var judgment_indicator: Label = panel.get_meta("judgment_indicator")
	if player.judgment_cards.is_empty():
		judgment_indicator.text = ""
	else:
		judgment_indicator.text = "⚖×%d" % player.judgment_cards.size()

	var prep_indicator: Label = panel.get_meta("prep_indicator")
	var farming_visible = _david_rules_enabled and (player.general_name == "大卫·法米尔" \
		or player.has_steve_borrowed_skill("种田") \
		or (player.steve_learning_enabled and (player.farm_empty_fields > 0 or player.farm_good_fields > 0)))
	var eggs_visible = player.general_name == "克里斯·西弗" or player.has_steve_borrowed_skill("火龙") \
		or (player.steve_learning_enabled and player.fire_dragon_eggs > 0)
	prep_indicator.visible = player.general_name == "里奥·普利威尔" or player.has_steve_borrowed_skill("预习") \
		or (player.steve_learning_enabled and player.prep_tokens > 0) or eggs_visible or farming_visible
	prep_indicator.size.x = 116 if farming_visible else 56
	prep_indicator.text = "空田:%d 好田:%d" % [player.farm_empty_fields, player.farm_good_fields] if farming_visible else ("火龙蛋:%d" % player.fire_dragon_eggs if eggs_visible else "预习:%d" % player.prep_tokens)

	panel.set_meta("player", player)

# ============================
#  游戏流程
# ============================

func start_game():
	if not GameModes.initializable(game_mode, player_count) or not players.is_empty():
		_update_debug("人数/模式尚未支持，或对局已经启动")
		return
	var assigned_generals: Array[String] = []
	if lan_enabled:
		if lan_roster.size() != player_count: return
		for entry in lan_roster:
			if typeof(entry.get("name")) != TYPE_STRING or typeof(entry.get("general")) != TYPE_STRING: return
			assigned_generals.append(entry.general)
	elif random_general:
		assigned_generals = GeneralData.draw_unique_random_generals(player_count)
		if assigned_generals.size() != player_count:
			_update_debug("可用武将不足，无法在不重复武将的条件下开始 %d 人局" % player_count)
			return
	if not assigned_generals.is_empty():
		for general in assigned_generals:
			if not GeneralData.is_valid(general) or GeneralData.get_implementation_status(general) == "deferred" or (general != "稻草人" and assigned_generals.count(general) != 1): return
	elif not GeneralData.is_valid(GameManager.selected_general) or GeneralData.get_implementation_status(GameManager.selected_general) == "deferred":
		return
	_clear_pending_determined_card()
	# Explicit configured classic deck; FFA 2～10 always has empty identities.
	action_history.reset("local:%d:%d" % [get_instance_id(), Time.get_ticks_usec()])
	_history_hp.clear()
	_history_event("start", "—— 校园杀 %d 人局开始 ——" % player_count)
	# random_identity = true 时身份牌洗牌随机分配（主公仍开局公开）
	var identities = GameModes.roles(game_mode, player_count)
	if random_identity or lan_enabled: identities.shuffle()

	for i in player_count:
		var p = Player.new()
		p.player_name = str(lan_roster[i].name) if lan_enabled else "玩家 %d" % (i + 1)
		p.seat_index = i
		p.set_total_players(player_count)
		p.identity = identities[i] if i < identities.size() else ""
		# 身份公开：主公开局公开，其余身份阵亡（翻开）后才显示
		p.identity_revealed = (p.identity == "主公")
		# 武将分配：random_general = true 时所有玩家（含玩家0）随机；否则玩家0用主菜单选择、其余稻草人
		if lan_enabled or random_general:
			p.general_name = assigned_generals[i]
		else:
			p.general_name = GameManager.selected_general if i == 0 else "稻草人"
		# Server-owned public capabilities; no client flag or partial opening.
		p.simba_lord_skill_enabled = p.general_name == "辛巴·古德曼"
		p.simba_wanci_enabled = p.general_name == "辛巴·古德曼"
		p.simba_good_deeds_enabled = p.general_name == "辛巴·古德曼"
		p.simba_tuanfei_enabled = p.general_name == "辛巴·古德曼"
		p.simba_emergency_enabled = p.general_name == "辛巴·古德曼"
		p.sally_jiegui_enabled = p.general_name == "萨利·赛克斯"
		p.sally_lieqi_enabled = p.general_name == "萨利·赛克斯"
		p.sally_woman_enabled = p.general_name == "萨利·赛克斯"
		p.sally_smoking_enabled = p.general_name == "萨利·赛克斯"
		p.sally_surgery_enabled = p.general_name == "萨利·赛克斯"
		p.heinrich_homophobia_enabled = p.general_name == "海因里希·迷因"
		p.heinrich_meme_enabled = p.general_name == "海因里希·迷因"
		var is_philipp = p.general_name == "菲利普·霓虹"
		p.philipp_han_enabled = is_philipp
		p.philipp_english_enabled = is_philipp
		p.philipp_lantern_enabled = is_philipp
		p.nathaniel_enabled = p.general_name == "纳撒尼尔·艾尔可霍"
		p.jack_angle_enabled = p.general_name == "杰克·安格"
		var is_tony = p.general_name == "托尼·巴斯基得博"
		p.tony_basketball_enabled = is_tony
		p.tony_match_enabled = is_tony
		var is_christine = p.general_name == "克莉丝汀·艾"
		p.christine_yourong_enabled = is_christine
		p.christine_ei_enabled = is_christine
		var is_sunny_time = p.general_name == "桑尼·泰姆"
		p.sunny_time_timeweave_enabled = is_sunny_time
		p.sunny_time_phase_dive_enabled = is_sunny_time
		p.sunny_time_fracture_enabled = is_sunny_time
		p.benny_slander_enabled = p.general_name == "本尼·康绸尔"
		p.benny_follower_enabled = p.benny_slander_enabled
		var is_tim = p.general_name == "蒂姆·斯哈"
		p.tim_breath_enabled = is_tim
		p.tim_penalty_enabled = is_tim
		p.steve_learning_enabled = p.general_name == "史蒂夫·UB"
		p.max_hp = GeneralData.get_max_hp(p.general_name, player_count)
		# Classic >=5 baseline: identity bonus is separate from
		# the general snapshot, and must be set before Player._ready initializes HP.
		if game_mode in [MODE_CLASSIC_IDENTITY, MODE_AMBITIOUS_IDENTITY] and p.identity == "主公":
			p.identity_max_hp_bonus = 1
		p.gender = GeneralData.get_gender(p.general_name)
		p.steve_study_suspension = _benny_has_skill_loss.bind(p, "学习")
		add_child(p)
		players.append(p)
		_history_hp[p] = p.hp
		p.hp_changed.connect(_history_hp_changed.bind(p))
		p.hp_lost.connect(_on_nathaniel_hp_lost.bind(p))
		# 【觉醒】监听手牌变化（史蒂芬·彼特先斯：手牌为 0 时立即觉醒）
		p.hand_updated.connect(_on_hand_updated.bind(p))

	# Initialize outside assert: gameplay must not depend on assertion evaluation.
	var units_ready = unit_registry.initialize(players)
	var dragon_state_ready = units_ready and fire_dragon_state.initialize(unit_registry)
	assert(dragon_state_ready, "Invalid unit/fire dragon state")
	if not dragon_state_ready: return
	_grant_initial_dragon_eggs()
	if game_mode == MODE_AMBITIOUS_IDENTITY:
		_ambitious_state = AmbitiousIdentityState.new()
		var ambitious_ready = _ambitious_state.initialize(players)
		assert(ambitious_ready, "Invalid ambitious opening")
		if not ambitious_ready: return
	for p in players:
		_draw_blank_cards(p, 4, ExtraDrawBatch.Context.INITIAL_DEAL)

	_update_player_panel(_self_info_panel, _local_player())

	for i in range(player_count - 1):
		var seat = i + 1
		if seat < players.size():
			var pos_node = Control.new()
			pos_node.name = "Seat%d" % seat
			pos_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pos_node.set_meta("seat", seat)
			_seat_board.add_child(pos_node)
			_player_positions.append(pos_node)
			var panel = _create_player_info_panel(pos_node, players[seat])
			_update_player_panel(panel, players[seat])
			_other_player_panels.append(panel)
	_layout_player_panels()

	_sync_all_ui()
	_update_debug("—— 校园杀 %d 人局开始 ——" % player_count)
	for p in players:
		if GeneralData.get_implementation_status(p.general_name) == "metadata_only":
			_update_debug("%s 的武将【%s】技能尚未实装，仅按当前已实现的通用规则行动" % [p.player_name, p.general_name])
	if game_mode == MODE_CLASSIC_IDENTITY:
		var seat_desc = "座位："
		for i in player_count:
			seat_desc += "%d→%s | " % [i, identities[i]]
		_update_debug(seat_desc)
	_update_debug("距离规则：武器无攻击距离，4 个坐骑槽位自由搭配 +1/-1 马")
	_update_debug("武器规则：每种武器/防具全场仅一张，装备过即永久占用")
	turn_manager.live_seats = func():
		var seats: Array[int] = []
		for p in players:
			if not p.is_dead(): seats.append(p.seat_index)
		return seats
	turn_manager.before_ordinary = _choose_ordinary_actor
	turn_manager.attached_actor = _attached_turn_actor
	turn_manager.actor_exists = func(key): return ActorIdentity.resolve_live(players, unit_registry, key) != null
	turn_manager.start_game()
	game_started.emit()

# I02 internal registration primitive. I03/I04 callers must validate/pay their
# skill, configure the body and place its spatial/turn node before opening play.
# This does not authorize summoning or give the unit a turn/target button.
func _register_unit_body(kind: int, body: Player, summoner: Player) -> String:
	if _game_over or body == null or (body.get_parent() != null and body.get_parent() != self): return ""
	if unit_registry.players().is_empty() and not unit_registry.initialize(players): return ""
	var id = unit_registry.register(kind, body, summoner)
	if id.is_empty(): return ""
	body.seat_index = -1 # Never use a unit as a permanent player/index/input owner.
	if body.get_parent() == null: add_child(body)
	_history_hp[body] = body.hp
	body.hp_changed.connect(_history_hp_changed.bind(body))
	unit_registered.emit(id)
	return id

func _remove_summoner_units(summoner: Player) -> void:
	for entry in unit_registry.detach_final_summoner(summoner):
		mountain_space.remove(entry.id)
		var body: Player = entry.body
		if is_instance_valid(body):
			_benny_followers.erase(body)
			_tim_penalties.erase(body)
			body.tim_equip_nullified = false
			body.unit_disappeared = true
			_discard_all_cards(body, true, false)
		_history_event("unit_removed", "附属单位随召唤者消失", null, [], {"unit": entry.id, "reason": "summoner_lost"})
		unit_removed.emit(entry.id, UnitRegistry.Removal.SUMMONER_LOST)

# Final-death notification, NOT a replacement for rescue/damage resolution.
# I03/I04 commit the body's final death only after their legal dying pipeline.
func _retire_final_unit(body: Player) -> bool:
	var id = unit_registry.id_for(body)
	var entry = unit_registry.retire_dead(id)
	if entry.is_empty(): return false
	_benny_followers.erase(body)
	_tim_penalties.erase(body)
	body.tim_equip_nullified = false
	mountain_space.remove(id)
	_discard_all_cards(body, true)
	_history_event("unit_death", "单位最终死亡", null, [], {"unit": id, "reason": "normal_death"})
	unit_removed.emit(id, UnitRegistry.Removal.NORMAL_DEATH)
	unit_death_committed.emit(id)
	return true

func _reset_unit_registry() -> void:
	_timeweave_spatial_relocation = {}
	_jim_opening_pending = {}
	_jim_rebuild_pending = {}
	_jim_mountain_skill_pending = {}
	mountain_space.reset()
	_mountain_ledger = null
	fire_dragon_state.reset()
	for body in unit_registry.all_bodies():
		if body.get_parent() == self and not body.is_queued_for_deletion(): body.queue_free()
	unit_registry.reset()
	if not players.is_empty(): unit_registry.initialize(players)
	if not players.is_empty(): fire_dragon_state.initialize(unit_registry)

# ---- 阶段响应 ----

func _on_phase_changed(old_phase: TurnManager.Phase, new_phase: TurnManager.Phase, pid: int):
	var body = _phase_actor(pid)
	if body == null: return
	if not _game_over and new_phase != TurnManager.Phase.WAITING and not (old_phase == TurnManager.Phase.WAITING and new_phase == TurnManager.Phase.PLAY):
		_history_event("phase", "%s · %s" % [body.player_name, ["回合开始", "判定", "摸牌", "出牌", "弃牌", "回合结束", "响应"][new_phase]], body)
	if lan_enabled and not players.is_empty() and _choice_prompt_stack.is_empty():
		_set_input_player(body)
	# 胜负已分：不再推进任何阶段逻辑（当前结算链由各调用方的 _game_over 检查自行收尾）
	if _game_over:
		return
	if new_phase == TurnManager.Phase.START:
		_advance_sally_round_effects()
	# 当前效果已返回并请求推进时，最终死亡者不再获得摸牌/出牌/弃牌。
	# 不在伤害窗口中跳回合，以免吞掉当前判定/群体效果的后续结算。
	if new_phase in [TurnManager.Phase.DRAW, TurnManager.Phase.PLAY, TurnManager.Phase.DISCARD] \
			and (body.is_dead() or body.unit_disappeared):
		turn_manager._change_phase(TurnManager.Phase.END)
		return
	match new_phase:
		TurnManager.Phase.START:
			# 阵亡角色跳过自己的回合：推进到下一位存活角色
			# （next_turn 会同步触发 START 回调 → 用 _skipping_dead 挡重入；
			#   胜负判定保证至少还有一名对手存活，guard 仅兜底防死循环）
			if body.is_dead() or body.unit_disappeared:
				if _skipping_dead: return
				_skipping_dead = true
				turn_manager.next_turn()
				_skipping_dead = false
				return
			_do_start(turn_manager.current_player_idx)
		TurnManager.Phase.JUDGE:   _do_judge(pid)
		TurnManager.Phase.DRAW:    _do_draw(pid)
		TurnManager.Phase.PLAY:
			_do_play(pid)
		TurnManager.Phase.DISCARD: _do_discard(pid)
		TurnManager.Phase.END:     _do_end(pid)

func _do_start(pid: int):
	if _start_phase_owner != -1: return
	_start_phase_generation += 1
	var generation = _start_phase_generation
	_start_phase_owner = generation
	await _do_start_pending(pid, generation)
	if _start_phase_owner == generation: _start_phase_owner = -1

func _do_start_pending(pid: int, generation: int):
	var p = _phase_actor(pid)
	var revision: Array = [turn_manager.get_context_revision()]
	var current = func():
		return not _game_over and generation == _start_phase_owner and _has_character_body(p) and _phase_actor(pid) == p \
			and turn_manager.current_player_idx == pid and turn_manager.current_phase == TurnManager.Phase.START \
			and turn_manager.same_effect_context(revision[0])
	if not current.call(): return
	_expire_philipp_seals(p, false)
	_expire_tim_penalties(p)
	# 武将牌反面：翻回正面并跳过本回合（不摸牌/不出牌/不弃牌）
	if p.facedown:
		p.facedown = false
		_public_result("%s 武将牌翻回正面，本回合被跳过！" % p.player_name)
		turn_manager.skip_full_turn = true
	if not turn_manager.skip_full_turn:
		_expire_benny_skill_losses(p)
	if not turn_manager.current_unit_id.is_empty():
		var accepted = fire_dragon_state.note_skipped_turn(turn_manager.current_unit_id, turn_manager.turn_id) if turn_manager.skip_full_turn \
			else fire_dragon_state.begin_turn(turn_manager.current_unit_id, turn_manager.turn_id,
				not _fire_dragon_skill_suppressed(turn_manager.current_unit_id))
		if not accepted: return
	if SallySmokingState._active_or_borrowed(p):
		SallySmokingState.start_turn(p,turn_manager.turn_id,turn_manager.skip_full_turn)
	_update_debug("%s 回合开始（手牌 %d 张）" % [p.player_name, p.hand_size()])
	# 每回合重置回合级标志（治疗权杖桃计数 / 酒层数——狂暴战斧装备者的酒跨回合保留）
	_reset_turn_flags()
	if not turn_manager.skip_full_turn:
		_collect_philipp_han(p)
		if await _run_nathaniel_start(p, current) == CHOICE_INVALID: return
		if not current.call(): return
		if await _run_sunny_time_phase_dive(p, current) == CHOICE_INVALID: return
		if not current.call(): return
		if await _maybe_initial_mountains(p, current) == CHOICE_INVALID: return
		if await _maybe_rebuild_mountains(p, current) == CHOICE_INVALID: return
	if not current.call(): return
	# 【神速】（比尔·盖伊）：回合开始阶段二选一（跳过判定+视为出杀 / 跳出牌弃牌+摸牌减益）
	# （武将牌反面跳过整回合时不询问）
	if _has_shensu(p) and p.is_alive() and not turn_manager.skip_full_turn:
		if await _maybe_shensu(p) == CHOICE_INVALID: return
	if not current.call(): return
	# 【烂忠厚】（麦克斯·欧尼斯特）：回合开始阶段可摸一张牌并选择跳过自己的一个阶段
	# （武将牌反面跳过整回合时不询问）
	if _has_meiyong_gift(p) and p.is_alive() and not turn_manager.skip_full_turn:
		var granted = await _maybe_meiyong(p)
		if granted == CHOICE_INVALID: return
		# 仅正常完成的赠送允许接受暂停START后的新上下文；失效不刷新授权。
		if granted == 1: revision[0] = turn_manager.get_context_revision()
	if not current.call(): return
	_expire_philipp_seals(p, true)
	_sync_all_ui()
	# advance_phase可同步走到下一角色START；先释放本轮入口，不能锁住合法轮转。
	if _start_phase_owner == generation: _start_phase_owner = -1
	turn_manager.advance_phase()

# 回合开始统一重置（测试可直接调用）：治疗权杖桃计数全清；酒层数——未装备狂暴战斧的玩家清零
func _reset_turn_flags():
	var characters: Array[Player] = players.duplicate()
	characters.append_array(unit_registry.turn_units())
	for pl in characters:
		pl.heal_staff_peach_used = false
		pl.nathaniel_auto_wine_bonus = 0
		pl.shensu_used_this_turn = false  # 【神速】选2 标记每回合重置
		pl.clear_expired_ei_disables(turn_manager.turn_id)
		if pl.effective_weapon() != CardData.CardSubType.RAGING_AXE:
			pl.consume_wine_bonus()

# 判定阶段：结算判定区的延时锦囊（后放置的先判定）
# 无花色点数 → 判定必定生效
func _do_judge(pid: int):
	# 已终局的迟到阶段入口不能消费跳过标记或继续推进阶段。
	if _game_over: return
	var p = _phase_actor(pid)
	# 【神速】（比尔·盖伊）选项1：跳过判定阶段（判定区延时锦囊保留，下回合再判）
	if turn_manager.skip_judge_phase:
		turn_manager.skip_judge_phase = false
		_public_result("%s 发动【神速】：跳过判定阶段（判定区 %d 张牌保留）" % [p.player_name, p.judgment_cards.size()])
		_sync_all_ui()
		turn_manager.advance_phase()
		return
	# 【烂忠厚】（麦克斯·欧尼斯特）授予的判定阶段：跳过自己的判定，目标角色立刻进行判定阶段
	# （其乐不思蜀/兵粮寸断失效，闪电/火烧连营正常生效）
	if turn_manager.granted_judge_target_idx >= 0 or turn_manager.granted_judge_completed:
		var target = players[turn_manager.granted_judge_target_idx] if turn_manager.granted_judge_target_idx >= 0 else null
		turn_manager.granted_judge_target_idx = -1
		var completed = turn_manager.granted_judge_completed
		turn_manager.granted_judge_completed = false
		if not completed and target != null and target.is_alive():
			if not await _run_judgment(target, true):
				return
		_sync_all_ui()
		turn_manager.advance_phase()
		return
	# 【下跪】：下跪状态不会成为任何效果的目标 → 判定牌不结算（保留，解除后下回合再判定）
	if _is_kneeling(p):
		_update_debug("%s 处于【下跪】状态，跳过判定（判定区 %d 张牌保留）" % [p.player_name, p.judgment_cards.size()])
		_sync_all_ui()
		turn_manager.advance_phase()
		return
	if p.judgment_cards.is_empty():
		_sync_all_ui()
		turn_manager.advance_phase()
		return

	if not await _run_judgment(p, false):
		return
	_sync_all_ui()
	turn_manager.advance_phase()

# 判定结算循环（抽取公用）：结算角色 p 判定区的全部延时锦囊（后放置的先判定）
# granted=true = 【烂忠厚】授予的判定阶段：乐不思蜀/兵粮寸断失效（不触发效果）；闪电/火烧连营正常生效
func _last_pending_judgment(p: Player, deferred: Array[CardBase]) -> CardBase:
	for i in range(p.judgment_cards.size() - 1, -1, -1):
		if not deferred.has(p.judgment_cards[i]): return p.judgment_cards[i]
	return null

func _move_lightning(p: Player, card: CardBase) -> Player:
	# Q38: terrain participates in spatial transfer. Skipping an occupied
	# mountain may cross its partition; this is movement, never a new USE.
	# UNIT-20 still skips a dragon hidden from the current judgment holder.
	var circle = _burning_camp_circle(p)
	var origin = circle.find(p)
	for offset in range(1, circle.size()):
		var target = circle[(origin + offset) % circle.size()]
		if not _has_damage_target_body(target) or not target.is_alive() or _is_kneeling(target) \
			or (not _is_mountain_body(target) and not _can_target_body(p, target)) \
			or _has_delayed_card(target, card.sub_type): continue
		target.judgment_cards.append(card)
		_public_result("【闪电】原牌移至 %s 的判定区，等待其判定" % target.player_name)
		return target
	# G02c-Q1：绕回当前判定者，只留到下次判定，不立即重新判。
	p.judgment_cards.append(card)
	_public_result("【闪电】绕回 %s，留待下次判定" % p.player_name)
	return p

func _run_judgment(p: Player, granted: bool) -> bool:
	if not _is_mountain_body(p):
		var deferred: Array[CardBase] = []
		var frame = {"holder": p, "granted": granted, "deferred": deferred}
		_active_character_judgments.append(frame)
		var completed = await _run_judgment_cards(p, granted, deferred)
		for i in _active_character_judgments.size():
			if is_same(_active_character_judgments[i], frame):
				_active_character_judgments.remove_at(i)
				break
		return completed
	if not _has_damage_target_body(p): return false
	for pending in _mountain_judgment_contexts:
		if pending.center == p and pending.generation == _dying_lifecycle_generation \
			and pending.revision == turn_manager.get_context_revision(): return false
	var frame = {"center": p, "circle": _burning_camp_circle(p),
		"generation": _dying_lifecycle_generation, "revision": turn_manager.get_context_revision()}
	_mountain_judgment_contexts.append(frame)
	var completed = await _run_judgment_cards(p,granted)
	# A reset/new judgment may have replaced the stack while awaiting input.
	# Retire only this frame, never another continuation's spatial origin.
	for index in _mountain_judgment_contexts.size():
		if is_same(_mountain_judgment_contexts[index],frame):
			_mountain_judgment_contexts.remove_at(index)
			break
	return completed

func _run_judgment_cards(p: Player, granted: bool, deferred: Array[CardBase] = [], only_card: CardBase = null) -> bool:
	var revision = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	var single_pending = only_card != null
	if granted and only_card == null:
		_update_debug("%s 进行（授予的）判定阶段：判定区 %d 张牌（乐不思蜀/兵粮寸断失效）" % [p.player_name, p.judgment_cards.size()])
	elif only_card == null:
		_update_debug("%s 判定阶段：判定区 %d 张牌（后放置的先判定）" % [p.player_name, p.judgment_cards.size()])

	while not p.judgment_cards.is_empty() and p.is_alive():
		if _game_over or revision != turn_manager.get_context_revision() or generation != _dying_lifecycle_generation or not _has_damage_target_body(p):
			return false
		# 等待无懈期间原牌仍归判定区；失效不丢牌，也不恢复已被独立效果移走的牌。
		if only_card != null and not single_pending: break
		var card = only_card if single_pending else _last_pending_judgment(p, deferred)
		single_pending = false
		if card == null: break
		if not p.judgment_cards.has(card): return false
		# Q34: terrain only has these two delayed-card judgments.
		if _is_mountain_body(p) and card.sub_type not in [CardData.CardSubType.BURNING_CAMP, CardData.CardSubType.LIGHTNING]: return false
		var nullified = NullificationOutcome.PASSED
		var needs_nullification = card.sub_type in [CardData.CardSubType.LIGHTNING, CardData.CardSubType.BURNING_CAMP] \
			or (not granted and card.sub_type in [CardData.CardSubType.INDULGENCE, CardData.CardSubType.SUPPLY_SHORTAGE])
		if needs_nullification:
			# JA-Q18: the current card remains committed while a new one is judged separately.
			var valid = func(): return generation == _dying_lifecycle_generation and _has_damage_target_body(p) and p.is_alive() and p.judgment_cards.has(card)
			# Q45/Q47: start downstream of the current judgment holder,
			# not the delayed card's original source. A mountain's initial
			# response admits both sides; character judgments use its region.
			var region: Player = null if _is_mountain_body(p) else p
			nullified = await _ask_nullification_chain_result("%s的【%s】即将生效，是否打出一张【无懈可击】？" % [p.player_name, card.card_name], valid, p, region, _new_peter_trick_scope(null,[p]), card.judgment_nullification_count, card.judgment_unrespondable)
			if nullified == NullificationOutcome.INVALIDATED or not valid.call():
				return false
		p.judgment_cards.erase(card)
		# SI-Q1: judgment fails, not a skipped phase or a new card use.
		# Recheck the current capability after the existing counter-chain wait.
		if p.has_wanci():
			_public_result("%s 的【万磁】使【%s】判定失效" % [p.player_name, card.card_name])
			if await _learn_steve_skill(p, "万磁") == CHOICE_INVALID:
				return false
			if card.sub_type == CardData.CardSubType.LIGHTNING:
				if _move_lightning(p, card) == p: deferred.append(card)
			else:
				deck.discard(card)
			continue
		match card.sub_type:
			CardData.CardSubType.LIGHTNING:
				if nullified == NullificationOutcome.NULLIFIED:
					_public_result("【闪电】的效果被【无懈可击】抵消")
					if _move_lightning(p, card) == p: deferred.append(card)
					continue
				else:
					_public_result("【闪电】判定：必定命中！即将对 %s 造成 3 点雷电伤害" % p.player_name)
					# 授权经典基础：闪电及其连环传导均为无来源雷电伤害。
					var damage = await _deal_damage_result(null, p, 3, EffectChain.DamageType.THUNDER)
					if damage.invalidated:
						deck.discard(card)
						return false
			CardData.CardSubType.INDULGENCE:
				if granted:
					# 【烂忠厚】授予的判定阶段：乐不思蜀失效（不触发效果）
					_public_result("【乐不思蜀】在授予的判定阶段失效，不触发效果")
				else:
					if nullified == NullificationOutcome.NULLIFIED:
						_public_result("【乐不思蜀】的效果被【无懈可击】抵消")
					else:
						_public_result("【乐不思蜀】判定：必定生效！%s 本回合跳过出牌阶段" % p.player_name)
						turn_manager.skip_play_phase = true
			CardData.CardSubType.SUPPLY_SHORTAGE:
				if granted:
					# 【烂忠厚】授予的判定阶段：兵粮寸断失效（不触发效果）
					_public_result("【兵粮寸断】在授予的判定阶段失效，不触发效果")
				else:
					if nullified == NullificationOutcome.NULLIFIED:
						_public_result("【兵粮寸断】的效果被【无懈可击】抵消")
					else:
						_public_result("【兵粮寸断】判定：必定生效！%s 本回合摸牌阶段少摸一张" % p.player_name)
						turn_manager.supply_shortage_active = true
			CardData.CardSubType.BURNING_CAMP:
				if nullified == NullificationOutcome.NULLIFIED:
					_public_result("【火烧连营】的效果被【无懈可击】抵消")
				else:
					_public_result("【火烧连营】判定生效！%s 及其左右角色受到 1 点火焰伤害" % p.player_name)
					# G02d-Q3：火烧连营始终为无来源火焰伤害。
					var burning = await _resolve_burning_camp_result(p, 1)
					if burning.outcome == CHOICE_INVALID or _game_over:
						deck.discard(card)
						return false
					# 蔓延：判定者左右判定区各生成一张火烧连营（已有则不重复）
					# Q4：沿本次选定的邻居，仅向其中仍存活者放牌，不再补位。
					for neighbor in burning.neighbors:
						_spawn_burning_camp(neighbor, card.source_seat)
			_:
				_update_debug("%s 的判定牌【%s】无效果" % [p.player_name, card.card_name])
		deck.discard(card)

	# 判定中阵亡 → 剩余判定牌直接进弃牌堆
	if not p.is_alive():
		for c in p.judgment_cards:
			deck.discard(c)
		p.judgment_cards.clear()
	return not _game_over and revision == turn_manager.get_context_revision() and generation == _dying_lifecycle_generation

func _do_draw(pid: int):
	var p = _phase_actor(pid)
	var revision = turn_manager.get_context_revision()
	# 【烂忠厚】（麦克斯·欧尼斯特）授予的摸牌阶段：跳过自己的摸牌，目标角色立刻获得一个摸牌阶段
	if turn_manager.granted_draw_target_idx >= 0 or turn_manager.granted_draw_completed:
		var target = players[turn_manager.granted_draw_target_idx] if turn_manager.granted_draw_target_idx >= 0 else null
		turn_manager.granted_draw_target_idx = -1
		var completed = turn_manager.granted_draw_completed
		turn_manager.granted_draw_completed = false
		if not completed and target != null and target.is_alive():
			if not await _draw_phase_cards(target, false): return
		if revision != turn_manager.get_context_revision() or _game_over: return
		_sync_all_ui()
		turn_manager.advance_phase()
		return
	if not await _draw_phase_cards(p): return
	if revision != turn_manager.get_context_revision() or _game_over: return
	if _fire_dragon_skill_suppressed(turn_manager.current_unit_id):
		turn_manager.skip_play_phase = true
	_sync_all_ui()
	turn_manager.advance_phase()

# 获赠摸牌同样执行目标自己的锁定技/已有减益，但不消费源角色的兵粮状态。
func _draw_phase_cards(p: Player, apply_supply: bool = true) -> bool:
	var skill = "英姿" if p.has_steve_yingzi(Player.YingziVersion.BILL) else "有容"
	return await _run_steve_borrowed_effect(p, skill, _draw_phase_cards_effect.bind(p, apply_supply))

func _draw_phase_cards_effect(p: Player, apply_supply: bool = true) -> bool:
	if _game_over: return false
	if _has_steal_medicine(p):
		var medicine = await _maybe_steal_medicine(p)
		if medicine == CHOICE_INVALID: return false
		if medicine == 1:
			if apply_supply: turn_manager.supply_shortage_active = false
			return true
	var dragon_id = unit_registry.id_for(p)
	var draw_count = fire_dragon_state.draw_count(dragon_id) if not dragon_id.is_empty() else 2
	# 【丑态】仅改变摸牌阶段基数；兵粮等修改项继续在其后结算。
	# 额外摸牌走_draw_blank_cards，不受这个阶段锁定技限制。
	if (p.has_general_skill("里奥·普利威尔") or (p.has_steve_borrowed_skill("丑态") and _skill_active_for_turn(p, "丑态"))) and p.is_alive():
		if await _learn_steve_skill(p, "丑态") == CHOICE_INVALID: return false
		draw_count = 1
		_public_result("%s 发动【丑态】：摸牌阶段基础摸一张" % p.player_name)
	# 【英姿】（比尔·盖伊）锁定技：摸牌阶段多摸一张
	if (p.has_general_skill("比尔·盖伊") or p.has_steve_yingzi(Player.YingziVersion.BILL)) and p.is_alive() \
			and _skill_active_for_turn(p, "英姿"):
		if await _learn_steve_skill(p, "英姿", null, Player.YingziVersion.BILL) == CHOICE_INVALID: return false
		draw_count += 1
		_public_result("%s 发动【英姿】：摸牌阶段多摸一张" % p.player_name)
		var lose_bill_yingzi = func(t: Player) -> int:
			var b = _draw_blank_cards(t, 1)
			_public_result("%s 因【呼吸】失败触发【英姿】，摸1张牌" % t.player_name)
			if await _resolve_corruption_batch(b) == CHOICE_INVALID: return CHOICE_INVALID
			return 1
		if await _check_tim_breath(p, "英姿", [], lose_bill_yingzi) == CHOICE_INVALID: return false
	if p.nathaniel_extra_draw and (p.has_nathaniel_yingzi() or p.has_steve_learning()):
		draw_count += 1
		_public_result("%s 的【英姿】：摸牌阶段多摸一张" % p.player_name)
	if p.has_christine_yourong() and p.is_alive() and _skill_active_for_turn(p, "有容"):
		var yourong = await _ask_christine_yourong(p, not apply_supply)
		if yourong == CHOICE_INVALID: return false
		if yourong == 1:
			var ei_yr = await _check_confirmed_skill_ei(p, "有容")
			if ei_yr == CHOICE_INVALID: return false
			if ei_yr == 0:
				draw_count += 1
				if apply_supply and turn_manager._standalone_play_frame.is_empty():
					p.christine_yourong_turn = turn_manager.turn_id
				_public_result("%s 发动【有容】：摸牌阶段多摸一张" % p.player_name)
				var lose_yr = func(t: Player) -> int:
					var b = _draw_blank_cards(t, 1)
					if apply_supply and turn_manager._standalone_play_frame.is_empty():
						t.tim_borrowed_yourong_turn = turn_manager.turn_id
					_public_result("%s 因【呼吸】失败触发【有容】，摸1张牌" % t.player_name)
					if await _resolve_corruption_batch(b) == CHOICE_INVALID: return CHOICE_INVALID
					return 1
				if await _check_tim_breath(p, "有容", [], lose_yr) == CHOICE_INVALID: return false
	if _david_rules_enabled and (_has_farming_skill(p) or (p.has_tim_breath() and p.farm_good_fields > 0)) and p.is_alive() and _skill_active_for_turn(p, "种田"):
		if _has_farming_skill(p) and p.farm_good_fields > 0 and await _learn_steve_skill(p, "种田") == CHOICE_INVALID: return false
		draw_count += p.farm_good_fields
		if p.farm_good_fields > 0:
			_public_result("%s 的【种田】：好田使摸牌阶段多摸%d张" % [p.player_name, p.farm_good_fields])
	if apply_supply and turn_manager.supply_shortage_active:
		turn_manager.supply_shortage_active = false
		draw_count -= 1
		_update_debug("【兵粮寸断】生效，摸牌阶段少摸一张")
	# 【神速】（比尔·盖伊）选项2 的减益结算：非发动回合的摸牌阶段按累计欠账扣减后清零
	# （选2 的当回合摸牌不受影响，减益顺延到之后第一个未发动的回合，一次扣清；下限 0 张）
	if p.shensu_penalty > 0:
		if _benny_has_skill_loss(p, "神速"):
			p.shensu_postponed_penalty = p.shensu_penalty
		else:
			var owed = p.shensu_postponed_penalty if p.shensu_used_this_turn else p.shensu_penalty
			if owed > 0:
				p.shensu_penalty -= owed
				p.shensu_postponed_penalty = 0
				draw_count = maxi(draw_count - owed, 0)
				_update_debug("%s 的【神速】摸牌减益结算：少摸 %d 张（实际摸 %d 张）" % [p.player_name, owed, draw_count])
	_draw_blank_cards(p, draw_count, ExtraDrawBatch.Context.DRAW_PHASE)
	_update_debug("%s 摸了 %d 张牌（手牌 %d 张）" % [p.player_name, draw_count, p.hand_size()])
	return true

func _medicine_candidates(p: Player) -> Array[Player]:
	var result: Array[Player] = []
	var characters: Array[Player] = players.duplicate()
	characters.append_array(unit_registry.character_unit_candidates())
	for target in characters:
		if target == p or not target.is_alive() or _is_kneeling(target) or target.hand_size() == 0: continue
		if not _mountain_effect_reaches(_retained_effect_anchor(p), target): continue
		var id = unit_registry.id_for(target)
		if not id.is_empty() and not fire_dragon_state.stealth_allows_target(id, p): continue
		result.append(target)
	return result

func _has_steal_medicine(p: Player) -> bool:
	return p.has_general_skill("克里斯·西弗") or p.has_steve_borrowed_skill("偷药品")

func _maybe_steal_medicine(p: Player) -> int:
	return await _run_steve_borrowed_effect(p, "偷药品", _run_steal_medicine.bind(p))

func _run_steal_medicine(p: Player) -> int:
	if _benny_has_skill_loss(p, "偷药品"): return 0
	if _medicine_pending.has(p): return CHOICE_INVALID
	_medicine_serial += 1
	var lease = _medicine_serial
	_medicine_pending[p] = lease
	var result = await _steal_medicine_pending(p, lease)
	if _medicine_pending.get(p) == lease: _medicine_pending.erase(p)
	return result

func _steal_medicine_pending(p: Player, lease: int) -> int:
	var revision = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	var valid = func():
		return not _game_over and generation == _dying_lifecycle_generation and _has_character_body(p) and p.is_alive() \
			and _has_steal_medicine(p) and not _is_kneeling(p) \
			and turn_manager.current_phase == TurnManager.Phase.DRAW \
			and revision == turn_manager.get_context_revision() and _medicine_pending.get(p) == lease
	if not valid.call(): return CHOICE_INVALID
	var candidates = _medicine_candidates(p)
	var selections: Array = [[]] # Up to two includes deliberately selecting zero.
	for i in candidates.size():
		selections.append([candidates[i]])
		for j in range(i + 1, candidates.size()): selections.append([candidates[i], candidates[j]])
	var snapshots: Dictionary = {}
	for target in candidates: snapshots[target] = HandSelection.new(target)
	var unchanged = func():
		if not valid.call(): return false
		for target in candidates:
			if not _medicine_candidates(p).has(target) or target.hand != snapshots[target].hand or target.determined_cards != snapshots[target].determined: return false
		return true
	var selected: Variant
	if _medicine_choice_override.is_valid():
		selected = await _medicine_choice_override.call(p, selections)
	elif not _is_human(p):
		# Strategy only: first two public legal candidates, without hidden roles.
		selected = "cancel" if candidates.is_empty() else candidates.slice(0, mini(2, candidates.size()))
	else:
		_set_input_player(p)
		var choice = await _show_medicine_picker(selections, unchanged)
		selected = CHOICE_INVALID if choice == CHOICE_INVALID else ("cancel" if choice < 0 else selections[choice])
	if not unchanged.call() or (typeof(selected) == TYPE_INT and selected == CHOICE_INVALID): return CHOICE_INVALID
	if _benny_has_skill_loss(p, "偷药品"): return 0
	if typeof(selected) == TYPE_STRING and selected == "cancel": return 0
	if not selected is Array or selected.size() > 2: return CHOICE_INVALID
	var checked: Array[Player] = []
	for target in selected:
		if not target is Player or not candidates.has(target) or checked.has(target): return CHOICE_INVALID
		checked.append(target)
	var ei_med = await _check_confirmed_skill_ei(p, "偷药品", unchanged)
	if ei_med == CHOICE_INVALID: return CHOICE_INVALID
	if ei_med == 1 or _benny_has_skill_loss(p, "偷药品"): return 0
	var lose_med = func(t: Player) -> int:
		if _medicine_candidates(p).has(t) and not checked.has(t):
			checked.append(t)
			return 1
		return 0
	if await _check_tim_breath(p, "偷药品", checked, lose_med) == CHOICE_INVALID: return CHOICE_INVALID
	_history_event("skill", "%s 发动【偷药品】，放弃本阶段摸牌" % p.player_name, p, checked)
	for target in checked:
		if not valid.call(): return CHOICE_INVALID
		if not _medicine_candidates(p).has(target): continue
		# Prior completed reactions can legitimately change a later recipient's hand.
		var current_hand = HandSelection.new(target)
		var recipient_valid = func():
			return valid.call() and _medicine_candidates(p).has(target) \
				and target.hand == current_hand.hand and target.determined_cards == current_hand.determined
		var immune = await _peter_ignore_effect(target,checked,"medicine",recipient_valid)
		if immune == CHOICE_INVALID: return CHOICE_INVALID
		if immune == 1: continue
		var boundary = await _before_external_card_loss(p, "medicine", _hand_loss_atoms(target, 1), recipient_valid)
		if boundary == CardLossTransaction.Outcome.INVALIDATED: return CHOICE_INVALID
		if boundary == CardLossTransaction.Outcome.PREVENTED:
			_sync_all_ui()
			# I05-D-Q22: a finalized source death ends theft normally. Later
			# recipients keep their cards; this is not a stale choice or a new draw.
			if p.is_dead(): return 1
			continue # I05-D-Q19: the other recipient still resolves; draw stays replaced.
		# Existing hand-transfer policy; arbitrary stays null, concrete keeps ID.
		var card: CardBase = target.take_hand_cards(1)[0]
		p.append_hand_card_silent(card)
		_history_event("transfer", "%s 获得 %s 的1张手牌" % [p.player_name, target.player_name], p, [target], {"count": 1})
		# Finish forced awakening before processing the next target/phase.
		if (target.has_general_skill("史蒂芬·彼特先斯") or target.has_steve_borrowed_skill("觉醒")) and target.hand_size() == 0 and not target.awoken:
			target.awoken = true
			if await _do_awaken(target) == CHOICE_INVALID: return CHOICE_INVALID
		if not valid.call(): return CHOICE_INVALID
	return 1

func _show_medicine_picker(selections: Array, allowed: Callable) -> int:
	var answer = ChoicePromptAnswer.new()
	var overlay = ColorRect.new()
	overlay.name = "MedicinePrompt"
	overlay.color = Color(0, 0, 0, 0.6)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 100
	var box = VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	box.offset_left = -360
	box.offset_top = -255
	box.offset_right = 360
	box.offset_bottom = 255
	box.add_theme_constant_override("separation", 12)
	overlay.add_child(box)
	var title = Label.new()
	title.text = "【偷药品】放弃摸牌，获得至多两名其他角色的各一张手牌"
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.custom_minimum_size = Vector2(700, 48)
	box.add_child(title)
	var scroll = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(720, 390)
	box.add_child(scroll)
	var grid = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(grid)
	for i in selections.size():
		var names: Array[String] = []
		for target in selections[i]:
			names.append(("%d号 " % (target.seat_index + 1) if target.seat_index >= 0 else "单位 ") + target.player_name)
		var button = Button.new()
		button.text = "发动：不选角色" if names.is_empty() else "获得：" + " / ".join(names)
		button.custom_minimum_size = Vector2(340, 44)
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.pressed.connect(answer.submit.bind(i), CONNECT_ONE_SHOT)
		grid.add_child(button)
	var cancel = Button.new()
	cancel.text = "不发动（正常摸牌）"
	cancel.custom_minimum_size = Vector2(340, 44)
	cancel.pressed.connect(answer.submit.bind(-1), CONNECT_ONE_SHOT)
	box.add_child(cancel)
	return await _wait_choice_prompt(overlay, answer, allowed)

func _grant_initial_dragon_eggs() -> void:
	var chris_granted = false
	for p in players:
		if p.general_name == "克里斯·西弗" and fire_dragon_state.grant_start_egg(p):
			chris_granted = true
			# The registry was initialized after Player._ready took its snapshot.
			p.capture_game_start_state()
	if not chris_granted: return
	for p in players:
		if not p.has_steve_learning(): continue
		p.steve_learned_skill = "火龙"
		if fire_dragon_state.grant_start_egg(p):
			p.capture_game_start_state()

func _has_fire_dragon_skill(p: Player) -> bool:
	return p.has_general_skill("克里斯·西弗") or p.has_steve_borrowed_skill("火龙")

func _fire_dragon_skill_suppressed(id: String) -> bool:
	if id.is_empty(): return false
	var owner: Player = unit_registry.entry(id).get("summoner")
	if not is_instance_valid(owner): return false
	# Seals pause skill use but do not remove the skill behind an existing dragon.
	return _benny_has_skill_loss(owner, "火龙") or (owner.steve_learning_enabled \
		and (owner.steve_learned_skill != "火龙" or owner.is_steve_study_suspended()))

func _can_play_egg(p: Player) -> bool:
	return _can_use_play_skill(p) and _has_fire_dragon_skill(p) \
		and not _benny_has_skill_loss(p, "火龙") and fire_dragon_state.can_heal(p, p, TurnManager.Phase.PLAY)

# Egg is a skill resource, not a Peach, card payment or staff-assisted heal.
func _spend_egg_to_heal(p: Player, allowed: Callable) -> bool:
	return await _run_steve_borrowed_effect(p, "火龙", _spend_egg_to_heal_effect.bind(p, allowed))

func _spend_egg_to_heal_effect(p: Player, allowed: Callable) -> bool:
	var generation = _dying_lifecycle_generation
	var revision = turn_manager.get_context_revision()
	var reset = p.general_reset_revision
	if await _check_confirmed_skill_ei(p, "火龙", allowed) != 0 or not allowed.call() or p.general_reset_revision != reset \
			or not fire_dragon_state.spend_egg(p):
		return false
	if await _check_tim_breath(p, "火龙", [p]) == CHOICE_INVALID or _game_over \
			or generation != _dying_lifecycle_generation or not turn_manager.same_effect_context(revision) \
			or not _has_character_body(p) or p.is_dead() or p.general_reset_revision != reset:
		return false
	p.heal(2)
	_history_event("skill", "%s 弃置1颗【火龙蛋】，回复2点体力（%d/%d）" % [p.player_name, p.hp, p.max_hp], p, [p])
	_sync_all_ui()
	return true

func _on_egg_heal_clicked(p: Player) -> void:
	if not _can_play_egg(p) or p != _local_player() or not _is_human(p) or _egg_heal_pending or _play_skill_execution_busy(): return
	_egg_heal_pending = true
	var revision = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	var eggs = p.fire_dragon_eggs
	var hp = p.hp
	var valid = func(): return _can_play_egg(p) and turn_manager.same_effect_context(revision) \
		and generation == _dying_lifecycle_generation and p.fire_dragon_eggs == eggs and p.hp == hp
	_set_input_player(p)
	var choice: int
	if _egg_heal_override.is_valid(): choice = await _egg_heal_override.call()
	else: choice = await _show_choice_popup("弃置1颗【火龙蛋】，回复2点体力？", ["弃蛋回复2体力", "取消"], valid, false)
	if choice == 0 and valid.call():
		await _spend_egg_to_heal(p, valid)
	_egg_heal_pending = false
	_sync_all_ui()

func _can_summon_dragon(p: Player) -> bool:
	return _can_use_play_skill(p) and _has_fire_dragon_skill(p) \
		and not _benny_has_skill_loss(p, "火龙") and fire_dragon_state.can_summon(p)

func _on_summon_dragon_clicked(p: Player) -> int:
	if not _can_summon_dragon(p) or _play_skill_execution_busy() or not _play_btn.visible \
		or p != _local_player() or not _is_human(p): return CHOICE_INVALID
	return await _perform_summon_dragon(p)

# Shared transaction, not a bypass of skill eligibility or original-card costs.
func _perform_summon_dragon(p: Player) -> int:
	return await _run_steve_borrowed_effect(p, "火龙", _perform_summon_dragon_effect.bind(p))

func _perform_summon_dragon_effect(p: Player) -> int:
	if not _can_summon_dragon(p) or not _skill_active_for_turn(p, "火龙") or _play_skill_execution_busy(): return CHOICE_INVALID
	_summon_dragon_serial += 1
	var lease = _summon_dragon_serial
	_summon_dragon_pending[p] = lease
	var result = await _summon_dragon_pending_choice(p, lease)
	if _summon_dragon_pending.get(p) == lease: _summon_dragon_pending.erase(p)
	_sync_all_ui()
	return result

func _summon_dragon_pending_choice(p: Player, lease: int) -> int:
	var revision = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	var registry_generation = unit_registry.generation()
	var eggs = p.fire_dragon_eggs
	# Deliberately independent of remaining hand count: after PAID the three
	# selected originals have left the hand, but all other conditions must hold.
	var valid = func():
		return _summon_dragon_pending.get(p) == lease and generation == _dying_lifecycle_generation \
			and _can_use_play_skill(p) and _has_fire_dragon_skill(p) \
			and not _benny_has_skill_loss(p, "火龙") and turn_manager.same_effect_context(revision) and registry_generation == unit_registry.generation() \
			and p.fire_dragon_eggs == eggs and fire_dragon_state.can_heal(p, p, TurnManager.Phase.PLAY) \
			and not fire_dragon_state.has_dragon(p)
	var intercepted := [false]
	var before_payment = func() -> bool:
		var result = await _check_confirmed_skill_ei(p, "火龙", valid)
		intercepted[0] = result == 1
		return result == 0
	var payment = await _select_hand_discard_result(p, 3, false, valid, null, "chixiong", STEP_SECONDS, before_payment)
	if payment != HandDiscardOutcome.PAID:
		return 0 if intercepted[0] or payment == HandDiscardOutcome.DECLINED else CHOICE_INVALID
	if not valid.call():
		push_error("Summon context changed during synchronous fee commit")
		return CHOICE_INVALID
	# Both fees commit before Breath. The unit is created only afterward.
	var reset = p.general_reset_revision
	var paid_egg = fire_dragon_state.spend_egg(p)
	assert(paid_egg, "Validated summon must pay its egg")
	if not paid_egg: return CHOICE_INVALID
	# UB-Q18: replacing the skill after this payment does not cancel the summon.
	if await _check_tim_breath(p, "火龙") == CHOICE_INVALID or _game_over \
			or generation != _dying_lifecycle_generation or not turn_manager.same_effect_context(revision) \
			or registry_generation != unit_registry.generation() or _summon_dragon_pending.get(p) != lease:
		return CHOICE_INVALID
	if p.is_dead() or p.general_reset_revision != reset: return 1
	if not _can_use_play_skill(p) or fire_dragon_state.has_dragon(p): return CHOICE_INVALID
	var body = FireDragonState.create_body()
	var id = _register_unit_body(UnitRegistry.Kind.FIRE_DRAGON, body, p)
	if id.is_empty():
		body.free()
		push_error("Validated summon failed unit registration")
		return CHOICE_INVALID
	var attached = fire_dragon_state.attach(id)
	assert(attached, "Newly registered dragon must attach initial state")
	if not attached: return CHOICE_INVALID
	_history_event("unit_summoned", "%s 弃置3张手牌及1颗【火龙蛋】，召唤【火龙】" % p.player_name, p, [], {"unit": id, "count": 3})
	return 1

func _has_dragon_roar(p: Player) -> bool:
	return p.has_general_skill("克里斯·西弗") or p.has_steve_borrowed_skill("恶龙咆哮")

func _roar_options(p: Player) -> Array:
	var options: Array = []
	if not _can_use_play_skill(p) or not _has_dragon_roar(p) or p.fire_dragon_eggs <= 0 \
			or _benny_has_skill_loss(p, "恶龙咆哮"): return options
	for body in unit_registry.turn_units():
		var id = unit_registry.id_for(body)
		if unit_registry.entry(id).kind != UnitRegistry.Kind.FIRE_DRAGON or not body.is_alive(): continue
		# Q5: the sacrificed body is a cost, not an effect target. No stealth check.
		for target in _character_targets(p):
			if target.is_alive() and not _is_kneeling(target): options.append({"id": id, "body": body, "target": target})
	return options

func _on_roar_clicked(p: Player) -> int:
	if _roar_options(p).is_empty() or _play_skill_execution_busy() or p != _local_player() or not _is_human(p) or not _play_btn.visible: return CHOICE_INVALID
	return await _perform_roar(p)

func _perform_roar(p: Player) -> int:
	return await _run_steve_borrowed_effect(p, "恶龙咆哮", _run_dragon_roar.bind(p))

func _run_dragon_roar(p: Player) -> int:
	if _roar_options(p).is_empty() or _play_skill_execution_busy(): return CHOICE_INVALID
	_roar_pending = true
	var result = await _roar_pending_choice(p)
	_roar_pending = false
	_sync_all_ui()
	return result

func _roar_pending_choice(p: Player) -> int:
	var revision = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	var registry_generation = unit_registry.generation()
	var eggs = p.fire_dragon_eggs
	var valid = func(): return not _game_over and generation == _dying_lifecycle_generation \
		and turn_manager.same_effect_context(revision) and registry_generation == unit_registry.generation()
	var eligible = func(): return valid.call() and _can_use_play_skill(p) and _has_dragon_roar(p) \
		and not _benny_has_skill_loss(p, "恶龙咆哮") and p.fire_dragon_eggs == eggs and eggs > 0
	var options = _roar_options(p)
	var choice: int
	if _roar_choice_override.is_valid(): choice = await _roar_choice_override.call(p, options)
	elif not _is_human(p): choice = _ai_roar_index(p, options)
	else:
		_set_input_player(p)
		var prompt = _ROAR_PROMPT_SCRIPT.new()
		prompt.setup(options)
		var answer = ChoicePromptAnswer.new()
		prompt.chosen.connect(answer.submit)
		choice = await _wait_choice_prompt(prompt, answer, eligible)
	if not eligible.call() or choice == CHOICE_INVALID: return CHOICE_INVALID
	if choice == -1: return 0
	if choice < 0 or choice >= options.size() or not _roar_options(p).has(options[choice]): return CHOICE_INVALID
	var option: Dictionary = options[choice]
	var confirmed = func(): return eligible.call() and _roar_options(p).has(option)
	var ei_roar = await _check_confirmed_skill_ei(p, "恶龙咆哮", confirmed)
	if ei_roar != 0: return CHOICE_INVALID if ei_roar == CHOICE_INVALID else 0
	if not confirmed.call(): return CHOICE_INVALID
	var paid = fire_dragon_state.spend_egg(p)
	assert(paid, "Validated roar must pay one egg")
	if not paid: return CHOICE_INVALID
	# Q4: direct final mechanism death, no damage, rescue or Sage window.
	option.body.mark_dead()
	var retired = _retire_final_unit(option.body)
	assert(retired, "Validated roar body must retire once")
	if not retired: return CHOICE_INVALID
	_history_event("roar", "%s 发动【恶龙咆哮】，牺牲火龙、弃置1颗蛋" % p.player_name, p, [option.target], {"unit": option.id})
	var context = DyingContext.new(option.body, p, "roar_cost", null)
	context.stage = DyingContext.Stage.FINAL_DEATH
	if not await rule_scheduler.checkpoint(context, "unit_after_death") or not valid.call(): return CHOICE_INVALID
	context.stage = DyingContext.Stage.FINISHED
	var roar_targets: Array[Player] = []
	if not option.target.is_dead(): roar_targets.append(option.target)
	var lose_roar = func(t: Player) -> int:
		if is_instance_valid(t) and t.is_alive() and not _is_kneeling(t) and _mountain_effect_reaches(_retained_effect_anchor(p), t):
			if not roar_targets.has(t): roar_targets.append(t)
			return 1
		return 0
	if await _check_tim_breath(p, "恶龙咆哮", roar_targets, lose_roar) == CHOICE_INVALID: return CHOICE_INVALID
	for rt in roar_targets:
		if _game_over or not valid.call(): return CHOICE_INVALID
		if not is_instance_valid(rt) or not rt.is_alive(): continue
		var damage = await _deal_damage_result(p if is_instance_valid(p) and not p.is_dead() else null, rt, 6, EffectChain.DamageType.FIRE)
		if damage.invalidated and not _game_over: return CHOICE_INVALID
	return 1

func _do_play(pid: int):
	var p = _phase_actor(pid)
	if turn_manager.granted_play_completed and turn_manager._standalone_play_frame.is_empty():
		turn_manager.granted_play_completed = false
		turn_manager.granted_play_target_idx = -1
		turn_manager.skip_play_phase = false
		turn_manager.advance_phase()
		return
	# 【烂忠厚】（麦克斯·欧尼斯特）授予的出牌阶段：跳过自己的出牌，目标角色立刻获得一个出牌阶段
	if not turn_manager._standalone_play_frame.is_empty() and turn_manager._standalone_play_frame.phase == TurnManager.Phase.PLAY:
		p = _play_actor()
		if p == null: return
	elif turn_manager.granted_play_target_idx >= 0:
		var target = players[turn_manager.granted_play_target_idx]
		turn_manager.granted_play_target_idx = -1
		turn_manager.skip_play_phase = false  # 自己已不出牌，乐不思蜀的跳过效果无意义（已判定消耗）
		if not target.is_alive():
			turn_manager.advance_phase()
			return
		turn_manager.play_actor_idx = target.seat_index
		p = target
		pid = target.seat_index
		_update_debug("【烂忠厚】：%s 立刻获得一个出牌阶段" % target.player_name)
	elif turn_manager.play_actor_idx >= 0:
		# 获赠阶段从响应返回时，授予索引已消费，仍恢复实际操作者。
		pid = turn_manager.get_play_actor_idx()
		p = players[pid]
	_set_input_player(p)
	_play_btn.visible = _is_human(p)
	_end_play_btn.visible = _is_human(p)
	_sync_all_ui()
	_refresh_status_line()
	_update_debug("%s 出牌阶段 — 点击「出牌」选择牌型，或「结束出牌」" % p.player_name)
	if not _is_human(p):
		await _run_ai_play(p)

func terrain_markers() -> Array:
	var markers=mountain_space.markers()
	return spatial_players().map(func(player): return player.seat_index) if markers.is_empty() else markers

func _ai_observation(actor: Player) -> Dictionary:
	var view = PlayerObservation.capture(players, actor, turn_manager.current_phase,
		turn_manager.get_context_revision())
	view["mode"] = game_mode
	view["actor"] = ActorIdentity.key_for(players, unit_registry, actor)
	view["units"] = UnitObservation.capture(unit_registry,actor)
	view["terrain_space"] = terrain_markers()
	return view

# 决策只接收白名单值快照；合法选项是牌型，-1表示自愿放弃。
func _choose_ai_response(p: Player, kind: String, options: Array, context: Dictionary = {}) -> int:
	if options.is_empty():
		return -1
	var view = _ai_observation(p)
	view["response"] = context.duplicate(true)
	var selected = await _ai_response_override.call(view, kind, options.duplicate()) if _ai_response_override.is_valid() else ResponsePolicy.choose(view, kind, options)
	# Preserve technical failure for the new nested draw reaction; -1 alone
	# means a voluntary decline. Existing response kinds keep their contract.
	if selected==CHOICE_INVALID and kind in ["corruption_activate","corruption_tie", "simba_give", "simba_reclaim", "simba_emergency", "nathaniel_yingzi"]: return CHOICE_INVALID
	return selected if options.has(selected) else -1

# 规则查询同时供普通出牌和AI使用；策略不会另造次数、距离或支付规则。
func can_declare_basic(p: Player, sub: int) -> bool:
	if p.philipp_sealed: return false
	if _game_over or not p.is_alive() or _is_kneeling(p) or not turn_manager.can_play_card() \
			or not (_has_play_card(p, sub) or (sub == CardData.CardSubType.PEACH \
			and _pending_determined_card == null and _can_pay_farming_peach(p))):
		return false
	match sub:
		CardData.CardSubType.PEACH:
			return p.hp < p.max_hp
		CardData.CardSubType.WINE:
			return turn_manager.can_play_wine(p.effective_weapon() == CardData.CardSubType.RAGING_AXE, ActorIdentity.key_for(players, unit_registry, p))
		CardData.CardSubType.STRIKE, CardData.CardSubType.FIRE_STRIKE, CardData.CardSubType.THUNDER_STRIKE:
			return turn_manager.can_play_strike(p.strike_limit()) and not _get_strike_targets(p).is_empty()
	return false

const TARGET_TRICKS = [CardData.CardSubType.DUEL, CardData.CardSubType.SNATCH, CardData.CardSubType.DISMANTLE,
	CardData.CardSubType.INDULGENCE, CardData.CardSubType.SUPPLY_SHORTAGE, CardData.CardSubType.BURNING_CAMP,
	CardData.CardSubType.IRON_CHAIN, CardData.CardSubType.BORROWED_SWORD]
const GLOBAL_TRICKS = [CardData.CardSubType.BARBARIAN_INVASION, CardData.CardSubType.VOLLEY_OF_ARROWS,
	CardData.CardSubType.PEACH_GARDEN, CardData.CardSubType.HARVEST, CardData.CardSubType.DISARM]

func _has_delayed_card(p: Player, sub: int) -> bool:
	for card in p.judgment_cards:
		if card.sub_type == sub: return true
	return false

# Declaration only: do not use this query to shrink a paid AOE's declared scope
# or to re-authorize a committed effect after its original source has died.
func _mountain_allows_single_declaration(source: Player, target: Player) -> bool:
	return mountain_space.ids().is_empty() or ordinary_seat_distance(source,target) != LivingTable.UNREACHABLE

func get_trick_targets(p: Player, sub: int) -> Array[Player]:
	var result: Array[Player] = []
	if p.blocks_delayed_trick(sub): return result
	var duel_targets: Array[Player] = []
	if sub == CardData.CardSubType.DUEL:
		duel_targets = _get_duel_targets(p)
	for target in _character_targets(p):
		if not target.is_alive() or _is_kneeling(target) or (target == p and sub != CardData.CardSubType.IRON_CHAIN):
			continue
		if not _mountain_allows_single_declaration(p,target): continue
		if sub in [CardData.CardSubType.SNATCH, CardData.CardSubType.DISMANTLE] and not target.has_any_card():
			continue
		if sub in [CardData.CardSubType.INDULGENCE, CardData.CardSubType.SUPPLY_SHORTAGE, CardData.CardSubType.BURNING_CAMP] and _has_delayed_card(target, sub):
			continue
		if sub in [CardData.CardSubType.SNATCH, CardData.CardSubType.SUPPLY_SHORTAGE, CardData.CardSubType.BURNING_CAMP] and p.attack_distance_to(target) > 1:
			continue
		if sub == CardData.CardSubType.DUEL and (not duel_targets.has(target)
				or target.effective_armor() == CardData.CardSubType.ZHANQI or _awake_blocks(target, 2)):
			continue
		if sub == CardData.CardSubType.BORROWED_SWORD and (_equipment_resource_for_pick(target, "weapon") == null or _get_strike_targets(target).is_empty()):
			continue
		result.append(target)
	return result

func _can_use_attack_aoe(p: Player, quota_actor: Variant = -1) -> bool:
	if p == null: return false
	if quota_actor is int and quota_actor == -1: quota_actor = ActorIdentity.key_for(players, unit_registry, p)
	return quota_actor != null and turn_manager.can_use("aoe", 3 if (p.has_heinrich_meme() and _skill_active_for_turn(p, "玩烂梗")) else 2, quota_actor)

func _trick_quota_available(p: Player, sub: int) -> bool:
	match sub:
		CardData.CardSubType.DUEL:
			return turn_manager.can_use("duel", 3 if _has_duel_overlord(p) else 2)
		CardData.CardSubType.SNATCH, CardData.CardSubType.DISMANTLE:
			return turn_manager.can_use("steal")
		CardData.CardSubType.BARBARIAN_INVASION, CardData.CardSubType.VOLLEY_OF_ARROWS:
			return _can_use_attack_aoe(p)
		CardData.CardSubType.PEACH_GARDEN:
			return turn_manager.can_use("peach_garden")
		CardData.CardSubType.HARVEST:
			return turn_manager.can_use("harvest")
		CardData.CardSubType.DISARM:
			return turn_manager.can_use("disarm")
		CardData.CardSubType.BORROWED_SWORD:
			return turn_manager.can_use("borrowed_sword")
		CardData.CardSubType.INDULGENCE:
			return turn_manager.can_use("indulgence")
		CardData.CardSubType.SUPPLY_SHORTAGE:
			return turn_manager.can_use("supply_shortage")
		CardData.CardSubType.LIGHTNING:
			return not _has_delayed_card(p, sub)
	return sub in TARGET_TRICKS

func can_declare_trick(p: Player, sub: int, virtual_payment: bool = false) -> bool:
	if p.philipp_sealed or p.blocks_delayed_trick(sub): return false
	if _game_over or not p.is_alive() or _is_kneeling(p) or not turn_manager.can_play_card() or (not virtual_payment and not _has_play_card(p, sub)):
		return false
	if not _trick_quota_available(p, sub):
		return false
	if sub in TARGET_TRICKS and get_trick_targets(p, sub).is_empty():
		return false
	return true

func _ai_farming_upgrade_eligible(p: Player) -> bool:
	# Conservative strategy: keep one good field, rather than converting every
	# remaining hand. The shared skill entry still owns payment and legality.
	return _has_farming_skill(p) and _can_use_play_skill(p) and players.has(p) \
		and _skill_active_for_turn(p, "种田") and p.farm_empty_fields > 0 \
		and p.farm_good_fields == 0 and p.hand_size() >= 2 and not _play_skill_execution_busy()

func _has_sunny_spy_play_skill(p: Player) -> bool:
	return is_instance_valid(p) and (p.has_paipian() or p.has_general_skill("桑尼·斯派") or p.has_steve_borrowed_skill("间谍"))

func _ai_sunny_targets(p: Player, skill: String) -> Array[Player]:
	var options: Array[Player] = []
	if _play_skill_execution_busy(): return options
	if skill == "spy":
		if not _spy_eligible(p): return options
		for target in players:
			if _spy_target_valid(p,target): options.append(target)
		if options.size()<2: return []
		# Strategy sees no hidden identity categories: sample legal non-lords,
		# including equal identities. Legality remains in the shared entry.
		var first=options.pop_at(ai_driver.rng.randi_range(0,options.size()-1))
		return [first,options[ai_driver.rng.randi_range(0,options.size()-1)]]
	if skill != "paipian" or not _paipian_rules_enabled or not _can_use_play_skill(p) \
			or not p.has_paipian() or not _skill_active_for_turn(p, "拍片") or p.hand_size()<1: return options
	for target in _character_targets(p):
		if _paipian_target_valid(p,target): options.append(target)
	options.sort_custom(func(a,b): return a.max_hp-a.hp > b.max_hp-b.hp)
	if options.size()<2 or options[0].hp>=options[0].max_hp: return []
	return [options[0],options[1]] # A full-health second recipient is legal.

func _capture_ai_sunny_context(p: Player):
	_ai_sunny_context={}
	if not _has_sunny_spy_play_skill(p): return
	var bodies: Dictionary = {}
	for target in _character_targets(p):
		bodies[TargetIdentity.key_for(players,unit_registry,target)]={"body":target,"revision":target.awakening_revision,"general":target.general_name}
	# Spy may include its own non-lord actor.
	bodies[TargetIdentity.key_for(players,unit_registry,p)]={"body":p,"revision":p.awakening_revision,"general":p.general_name}
	_ai_sunny_context={"actor":p,"revision":p.awakening_revision,"lifecycle":_dying_lifecycle_generation,
		"registry":unit_registry.generation(),"bodies":bodies}

func _ai_sunny_action_current(p: Player, action: Dictionary) -> bool:
	if not _ai_offered_actions.has(action) or _ai_sunny_context.is_empty() \
			or _ai_sunny_context.actor!=p or not _has_sunny_spy_play_skill(p) \
			or p.awakening_revision!=_ai_sunny_context.revision or _dying_lifecycle_generation!=_ai_sunny_context.lifecycle \
			or unit_registry.generation()!=_ai_sunny_context.registry or _ai_terrain_snapshot!=terrain_markers() \
			or not _can_use_play_skill(p) or _play_skill_execution_busy(): return false
	var keys=action.get("targets",[])
	if keys.size()!=2: return false
	if typeof(keys[0])==typeof(keys[1]) and keys[0]==keys[1]: return false
	for key in keys:
		var target=TargetIdentity.resolve_live(players,unit_registry,key)
		var saved=_ai_sunny_context.bodies.get(key,{})
		if target==null or saved.is_empty() or saved.body!=target \
				or saved.revision!=target.awakening_revision or saved.general!=target.general_name: return false
		if action.skill=="spy":
			if not _spy_eligible(p) or not _spy_target_valid(p,target): return false
		elif action.skill=="paipian":
			if not _paipian_rules_enabled or not p.has_paipian() or not _skill_active_for_turn(p, "拍片") or p.hand_size()<1 or not _paipian_target_valid(p,target): return false
		else: return false
	return action.skill=="spy" or keys.any(func(key):
		var target=TargetIdentity.resolve_live(players,unit_registry,key)
		return target.hp<target.max_hp)

func _simba_ai_targets(owner: Player, reclaim: bool = false) -> Array[Player]:
	var targets: Array[Player] = []
	for target in _character_targets(owner):
		if _good_deed_target_allowed(owner, target, reclaim): targets.append(target)
	return targets

func _simba_ai_choice(owner: Player, targets: Array[Player], reclaim: bool = false) -> int:
	var view = _ai_observation(owner)
	view["response"] = {"targets": targets.map(func(p): return TargetIdentity.key_for(players, unit_registry, p))}
	return SimbaPolicy.choose(view, "simba_reclaim" if reclaim else "simba_give", range(targets.size()))

func _simba_ai_target_states(owner: Player, targets: Array[Player]) -> Array:
	return targets.map(func(p): return [p.awakening_revision, p.hp, p.max_hp, p.total_good_deed_marks(), PlayerObservation.visible_identity(p, owner)])

func _capture_ai_simba_context(owner: Player):
	_ai_simba_context = {}
	if not _simba_deeds_enabled(owner) or not _can_use_play_skill(owner) or _play_skill_execution_busy(): return
	var targets = _simba_ai_targets(owner)
	if _simba_ai_choice(owner, targets) < 0: return
	_ai_simba_context = {"owner": owner, "general": owner.awakening_revision, "hp": owner.hp,
		"max_hp": owner.max_hp, "identity": owner.identity, "registry": unit_registry.generation(),
		"lifecycle": _dying_lifecycle_generation, "targets": targets,
		"states": _simba_ai_target_states(owner, targets)}

func _ai_simba_action_current(owner: Player, action: Dictionary) -> bool:
	if not _ai_offered_actions.has(action) or _ai_simba_context.is_empty(): return false
	var context = _ai_simba_context
	return context.owner == owner and _simba_deeds_enabled(owner) and _can_use_play_skill(owner) \
		and not _play_skill_execution_busy() and owner.awakening_revision == context.general \
		and owner.hp == context.hp and owner.max_hp == context.max_hp and owner.identity == context.identity \
		and context.lifecycle == _dying_lifecycle_generation and context.registry == unit_registry.generation() \
		and _ai_terrain_snapshot == terrain_markers() and context.targets == _simba_ai_targets(owner) \
		and context.states == _simba_ai_target_states(owner, context.targets)

func _ai_sally_actions(owner: Player, view: Dictionary) -> Array:
	if owner.general_name != "萨利·赛克斯" or _is_human(owner) \
			or not _can_use_play_skill(owner) or _play_skill_execution_busy():
		return []
	var own = SimbaPolicy.body(view, view.actor)
	if own.get("general", "") != "萨利·赛克斯":
		return []
	var choices: Array = []
	var status = own.get("sally", {})
	if _can_use_sally_turn_skill(owner):
		if _skill_active_for_turn(owner, "肺部手术") and SallySmokingState.can_operate(owner) and own.hand_count > 0 \
				and not status.get("surgery_pending", false) and not status.get("surgery_active", false):
			choices.append({"skill":"sally_surgery", "priority":102})
		if _skill_active_for_turn(owner, "抽烟") and SallySmokingState.can_smoke(owner) and own.hp > SallySmokingState.cost(owner):
			choices.append({"skill":"sally_smoke", "priority":91, "fee":SallySmokingState.cost(owner)})
	var armor = owner.get_equipment_card("armor")
	if owner.has_jiegui() and own.hp < own.max_hp and armor != null and armor.sub_type == CardData.CardSubType.SILVER_LION:
		choices.append({"skill":"sally_lion", "priority":105, "resource":armor.get_instance_id()})
	var strike_types = [CardData.CardSubType.STRIKE, CardData.CardSubType.FIRE_STRIKE, CardData.CardSubType.THUNDER_STRIKE]
	if owner.has_sally_woman() and own.gender == "female" and own.hand_count >= 2 \
			and strike_types.any(func(sub): return can_declare_basic(owner,sub)):
		var strike_targets = _get_strike_targets(owner)
		for row in view.players:
			if row.gender != "male" or SimbaPolicy.allied(view, row.seat):
				continue
			var target = players[row.seat]
			if _sally_woman_target_allowed(owner,target) and strike_targets.has(target):
				choices.append({"skill":"sally_woman", "priority":88, "recipient":row.seat, "recipient_epoch":target.general_reset_revision})
	for action in choices:
		action["sub"] = -1
		action["target"] = -1
		action["owner_epoch"] = owner.general_reset_revision
	return choices

func _ai_sally_action_current(owner: Player, action: Dictionary) -> bool:
	var expected = action.duplicate()
	expected.erase("actor")
	expected.erase("revision")
	expected.erase("phase")
	return _ai_sally_actions(owner, _ai_observation(owner)).has(expected)

func _ai_philipp_han_action(p: Player) -> Dictionary:
	if _is_human(p) or not p.has_philipp_han() or not _can_use_play_skill(p) or _play_skill_execution_busy():
		return {}
	var missing_hp = p.max_hp - p.hp
	if missing_hp > 0 and p.philipp_han_marks > 0:
		var amount = mini(p.philipp_han_marks, ceili(missing_hp * 0.75))
		return {"skill": "philipp_han_heal", "amount": amount, "priority": 104, "sub": -1,
			"target": -1, "owner_epoch": p.general_reset_revision}
	# Convert excess hand resources after higher-priority plays have finished.
	if p.hand_size() > p.hand_limit():
		return {"skill": "philipp_han_buy", "priority": -1, "sub": -1, "target": -1,
			"owner_epoch": p.general_reset_revision}
	return {}

func _ai_philipp_han_action_current(p: Player, action: Dictionary) -> bool:
	var expected = action.duplicate()
	expected.erase("actor")
	expected.erase("revision")
	expected.erase("phase")
	return _ai_philipp_han_action(p) == expected

func _ai_benny_action(p: Player, view: Dictionary) -> Dictionary:
	if _is_human(p) or _play_skill_execution_busy() \
			or not (p.has_benny_follower_skill() or p.has_benny_speech_skill()):
		return {}
	var request = view.duplicate()
	for target in _benny_speech_candidates(p):
		request["response"] = {"targets": [target.seat_index]}
		if ResponsePolicy.choose(request, "benny_speech", [0]) == 0:
			return {"skill": "benny_speech", "recipient": target.seat_index, "owner_epoch": p.general_reset_revision,
				"priority": 103, "sub": -1, "target": -1}
	if p.hand_size() <= 1: return {}
	for target in _benny_follower_candidates(p):
		if players.has(target) and not _benny_followers.has(target):
			return {"skill": "benny_follower", "recipient": target.seat_index, "owner_epoch": p.general_reset_revision,
				"priority": -1, "sub": -1, "target": -1}
	return {}

func _ai_benny_action_current(p: Player, action: Dictionary) -> bool:
	var expected = action.duplicate()
	expected.erase("actor")
	expected.erase("revision")
	expected.erase("phase")
	return _ai_benny_action(p, _ai_observation(p)) == expected

func _ai_play_candidates(observation: Dictionary) -> Array:
	_ai_offered_actions.clear()
	var seat: Variant = observation.actor
	if typeof(seat) != typeof(turn_manager.get_play_actor_key()) or seat != turn_manager.get_play_actor_key() \
			or observation.revision != turn_manager.get_context_revision():
		return []
	var p = ActorIdentity.resolve_live(players, unit_registry, seat)
	if p == null: return []
	_ai_hand_snapshot = HandSelection.new(p)
	_ai_terrain_snapshot = terrain_markers()
	_capture_ai_sunny_context(p)
	_capture_ai_simba_context(p)
	if _game_over or not p.is_alive() or _is_kneeling(p) or not turn_manager.can_play_card():
		return []
	var choices = _ai_sally_actions(p,observation)
	var han = _ai_philipp_han_action(p)
	if not han.is_empty(): choices.append(han)
	var benny = _ai_benny_action(p, observation)
	if not benny.is_empty(): choices.append(benny)
	choices.append_array(_ai_tony_actions(p, observation))
	var tim_penalty = _ai_tim_penalty_action(p, observation)
	if not tim_penalty.is_empty(): choices.append(tim_penalty)
	if not _ai_simba_context.is_empty():
		choices.append({"skill": "good_deed", "sub": -1, "target": -1, "priority": 96})
	if _has_sunny_spy_play_skill(p):
		for skill in ["paipian","spy"]:
			var targets=_ai_sunny_targets(p,skill)
			if targets.size()==2:
				choices.append({"skill":skill,"sub":-1,"target":-1,"priority":95 if skill=="paipian" else 90,
					"targets":targets.map(func(target): return TargetIdentity.key_for(players,unit_registry,target))})
	if _ai_farming_upgrade_eligible(p):
		choices.append({"skill": "farming_upgrade", "sub": -1, "target": -1, "priority": 90})
	if not p.philipp_sealed:
		var cached_strike_targets: Array[Player] = []
		var strike_targets_ready := false
		for sub in [CardData.CardSubType.PEACH, CardData.CardSubType.WINE,
				CardData.CardSubType.STRIKE, CardData.CardSubType.FIRE_STRIKE, CardData.CardSubType.THUNDER_STRIKE]:
			if not (_has_play_card(p, sub) or (sub == CardData.CardSubType.PEACH and _pending_determined_card == null and _can_pay_farming_peach(p))):
				continue
			if sub == CardData.CardSubType.PEACH:
				if p.hp < p.max_hp:
					choices.append({"sub": sub, "target": -1, "priority": 100})
			elif sub == CardData.CardSubType.WINE:
				# 保守意愿：有余牌且本阶段还能出杀时才喝一层，规则仍允许战斧继续叠酒。
				if p.hand_size() >= 2 and p.wine_attack_bonus() == 0 \
						and turn_manager.can_play_wine(p.effective_weapon() == CardData.CardSubType.RAGING_AXE, seat) \
						and turn_manager.can_play_strike(p.strike_limit()):
					if not strike_targets_ready:
						cached_strike_targets = _get_strike_targets(p)
						strike_targets_ready = true
					if not cached_strike_targets.is_empty():
						choices.append({"sub": sub, "target": -1, "priority": 110})
			else:
				if turn_manager.can_play_strike(p.strike_limit()):
					if not strike_targets_ready:
						cached_strike_targets = _get_strike_targets(p)
						strike_targets_ready = true
					if not cached_strike_targets.is_empty():
						var strike_priority = 120 if p.wine_attack_bonus() > 0 else 80
						for target in cached_strike_targets:
							if _ai_same_controller(p, target): continue
							choices.append({"sub": sub, "target": TargetIdentity.key_for(players, unit_registry, target), "priority": strike_priority})
		for sub in TARGET_TRICKS:
			if p.blocks_delayed_trick(sub) or not _trick_quota_available(p, sub) or not _has_play_card(p, sub):
				continue
			var targets = get_trick_targets(p, sub)
			if targets.is_empty():
				continue
			for target in targets:
				if _ai_same_controller(p, target): continue
				# 延时同名已有时策略不重复放置；铁索保守只连未连环的其他角色。
				if sub == CardData.CardSubType.IRON_CHAIN and (target == p or target.chained):
					continue
				if _has_delayed_card(target, sub):
					continue
				choices.append({"sub": sub, "target": TargetIdentity.key_for(players, unit_registry, target), "priority": 60})
		for sub in GLOBAL_TRICKS:
			if p.blocks_delayed_trick(sub) or not _trick_quota_available(p, sub) or not _has_play_card(p, sub):
				continue
			# Strategy only: do not harm our own attached body/controller with AOE.
			if sub in [CardData.CardSubType.BARBARIAN_INVASION, CardData.CardSubType.VOLLEY_OF_ARROWS, CardData.CardSubType.DISARM] \
					and _character_targets(p).any(func(target): return target != p and target.is_alive() and _ai_same_controller(p, target)):
				continue
			if sub == CardData.CardSubType.LIGHTNING and not players.has(p): continue
			var useful = false
			for target in players:
				if not target.is_alive() or _is_kneeling(target):
					continue
				if sub in [CardData.CardSubType.PEACH_GARDEN, CardData.CardSubType.HARVEST]:
					useful = useful or target.hp < target.max_hp
				elif sub == CardData.CardSubType.DISARM:
					useful = useful or not target.equipment.is_empty()
				else:
					useful = useful or target != p
			if useful:
				choices.append({"sub": sub, "target": -1, "priority": 60})
	# 本批普通装备策略只填空槽；不反复替换装备/满槽坐骑消耗任意牌。
	if not p.equipment.has("weapon"):
		for sub in CardSelector.EQUIP_WEAPON:
			if _has_play_card(p, sub) and _can_play_equipment_instance(p, sub):
				choices.append({"sub": sub, "target": -1, "priority": 40})
	if not p.equipment.has("armor"):
		for sub in CardSelector.EQUIP_ARMOR:
			if _has_play_card(p, sub) and _can_play_equipment_instance(p, sub):
				choices.append({"sub": sub, "target": -1, "priority": 40})
	if p.has_free_mount_slot():
		for sub in CardSelector.EQUIP_MOUNT:
			if _has_play_card(p, sub):
				choices.append({"sub": sub, "target": -1, "priority": 40})
	for action in choices:
		action["actor"] = seat
		action["revision"] = observation.revision
		action["phase"] = TurnManager.Phase.PLAY
		_ai_offered_actions.append(action)
	return _ai_offered_actions.duplicate(true)

func _execute_ai_action(action: Dictionary):
	if not _ai_offered_actions.has(action) or _ai_hand_snapshot == null:
		return
	var p = _ai_hand_snapshot.owner
	if _ai_terrain_snapshot != terrain_markers(): return
	if _game_over or not p.is_alive() or not turn_manager.can_play_card() \
			or typeof(action.actor) != typeof(turn_manager.get_play_actor_key()) \
			or action.actor != turn_manager.get_play_actor_key() or action.revision != turn_manager.get_context_revision() \
			or p.hand != _ai_hand_snapshot.hand or p.determined_cards != _ai_hand_snapshot.determined:
		return
	if action.get("skill", "") in ["philipp_han_buy", "philipp_han_heal"]:
		if not _ai_philipp_han_action_current(p, action): return
		if action.skill == "philipp_han_buy": await _activate_philipp_han(p)
		else: await _spend_philipp_han_for_self(p, action.amount)
		return
	if action.get("skill", "") in ["benny_follower", "benny_speech"]:
		if not _ai_benny_action_current(p, action): return
		var target = players[action.recipient]
		if action.skill == "benny_follower": await _perform_benny_follower(p, target)
		else: await _perform_benny_speech(p, target)
		return
	if action.get("skill", "") in ["tony_gain", "tony_give", "tony_match", "basketball_strike"]:
		if not _ai_tony_action_current(p, action): return
		match action.skill:
			"tony_gain": await _activate_tony_gain_basketball(p)
			"tony_give":
				var target = TargetIdentity.resolve_live(players, unit_registry, action.recipient)
				if target != null: await _activate_tony_give_basketball(p, target, int(action.amount))
			"tony_match": await _perform_basketball_match(p)
			"basketball_strike":
				var targets: Array[Player] = []
				for key in action.targets:
					var t = TargetIdentity.resolve_live(players, unit_registry, key)
					if t != null: targets.append(t)
				if not targets.is_empty(): await _perform_basketball_strike(p, targets)
		return
	if action.get("skill", "") == "good_deed":
		if _ai_simba_action_current(p, action): await _perform_good_deed(p)
		return
	if action.get("skill", "").begins_with("sally_"):
		if not _ai_sally_action_current(p,action): return
		match action.skill:
			"sally_smoke": await _perform_sally_smoking(p)
			"sally_surgery": await _perform_sally_smoking(p,true)
			"sally_lion": await _perform_jiegui_discard(p,"armor")
			"sally_woman": await _perform_sally_woman(p,players[action.recipient])
		return
	if action.get("skill", "") == "tim_penalty":
		if not _ai_tim_penalty_action_current(p, action): return
		var targets: Array[Player] = []
		for key in action.targets:
			var t = TargetIdentity.resolve_live(players, unit_registry, key)
			if t != null: targets.append(t)
		if not targets.is_empty(): await _perform_tim_penalty(p, targets)
		return
	if action.get("skill", "") == "farming_upgrade":
		if _ai_farming_upgrade_eligible(p): await _activate_farming_upgrade(p)
		return
	if action.get("skill", "") in ["paipian","spy"]:
		if not _ai_sunny_action_current(p,action): return
		var recipients: Array[Player] = []
		for key in action.targets: recipients.append(TargetIdentity.resolve_live(players,unit_registry,key))
		if action.skill=="paipian": await _execute_paipian(p,recipients)
		else: await _perform_spy_with_breath(p,recipients)
		return
	var sub = int(action.sub)
	if typeof(action.target) == TYPE_STRING or action.target >= 0:
		var target = TargetIdentity.resolve_live(players, unit_registry, action.target)
		if target == null: return
		if sub in TARGET_TRICKS:
			if not can_declare_trick(p, sub) or not get_trick_targets(p, sub).has(target):
				return
			if sub == CardData.CardSubType.IRON_CHAIN:
				await _execute_iron_chain([target])
			else:
				await execute_card_on_target(target, sub)
		elif can_declare_basic(p, sub) and _get_strike_targets(p).has(target):
			await execute_card_on_target(target, sub)
	else:
		await play_card(sub)

func _run_ai_play(actor: Player):
	var revision = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	var sunny_revision = actor.awakening_revision if _has_sunny_spy_play_skill(actor) else -1
	if _ai_running_revisions.get(revision, -1) == generation:
		return
	_ai_running_revisions[revision] = generation
	var valid = func():
		return is_inside_tree() and not is_queued_for_deletion() and not _game_over \
			and generation == _dying_lifecycle_generation and is_instance_valid(actor) and _has_character_body(actor) \
			and actor.is_alive() and turn_manager.current_phase == TurnManager.Phase.PLAY \
			and _play_actor() == actor \
			and (sunny_revision<0 or actor.awakening_revision==sunny_revision) \
			and turn_manager.same_effect_context(revision)
	# 让阶段调用栈返回；连续AI回合不会同步递归推进。
	await get_tree().process_frame
	var offered_benny_orders: Array = []
	if not lan_enabled:
		await _offer_solo_benny_play_orders(offered_benny_orders, valid)
	# Strategy only: heal self before cards when injured; normal skill eligibility
	# and the same presentation delay are rechecked after every wait.
	while valid.call() and _can_play_egg(actor) and actor.hp < actor.max_hp:
		if not await ai_pacer.before_action(self, valid, func(): return _can_play_egg(actor) and actor.hp < actor.max_hp): break
		if not valid.call() or not _can_play_egg(actor): break
		var egg_allowed = func(): return valid.call() and _can_play_egg(actor) and actor.hp < actor.max_hp
		if not await _spend_egg_to_heal(actor, egg_allowed): break
	await _run_ai_dragon_skills(actor, valid)
	var before_execute = func(action: Dictionary):
		var snapshot = _ai_hand_snapshot
		var target = TargetIdentity.resolve_live(players, unit_registry, action.target)
		var eligible = func():
			if snapshot == null or snapshot != _ai_hand_snapshot or not _ai_offered_actions.has(action): return false
			if _ai_terrain_snapshot != terrain_markers(): return false
			if actor.hand != snapshot.hand or actor.determined_cards != snapshot.determined: return false
			if action.get("skill","") in ["paipian","spy"]: return _ai_sunny_action_current(actor,action)
			if action.get("skill", "") in ["philipp_han_buy", "philipp_han_heal"]:
				return _ai_philipp_han_action_current(actor, action)
			if action.get("skill", "") in ["benny_follower", "benny_speech"]:
				return _ai_benny_action_current(actor, action)
			if action.get("skill", "") == "good_deed": return _ai_simba_action_current(actor, action)
			if action.get("skill", "").begins_with("sally_"): return _ai_sally_action_current(actor, action)
			if action.get("skill", "") == "tim_penalty": return _ai_tim_penalty_action_current(actor, action)
			if target == null: return true
			if not is_instance_valid(target) or not _has_damage_target_body(target) or not target.is_alive(): return false
			if TargetIdentity.resolve_live(players, unit_registry, action.target) != target: return false
			return get_trick_targets(actor, int(action.sub)).has(target) if int(action.sub) in TARGET_TRICKS \
				else _get_strike_targets(actor).has(target)
		if not lan_enabled:
			await _offer_solo_benny_play_orders(offered_benny_orders, valid)
		return await ai_pacer.before_action(self, valid, eligible)
	var result = await ai_driver.run(func(): return _ai_observation(actor),
		_ai_play_candidates, _execute_ai_action, valid, before_execute)
	if _ai_running_revisions.get(revision, -1) == generation: _ai_running_revisions.erase(revision)
	# Sage restores the general card, not the turn. Retire this Sunny frame
	# and schedule a fresh observation instead of leaving an AI PLAY stalled.
	if sunny_revision>=0 and not _game_over and generation==_dying_lifecycle_generation \
			and is_instance_valid(actor) and _has_character_body(actor) and actor.is_alive() \
			and sunny_revision >= 0 and actor.awakening_revision != sunny_revision \
			and turn_manager.same_effect_context(revision) and turn_manager.current_phase==TurnManager.Phase.PLAY and _play_actor()==actor:
		call_deferred("_run_ai_play",actor)
		return
	if not _game_over and generation == _dying_lifecycle_generation and is_instance_valid(actor) \
			and (actor.is_dead() or actor.unit_disappeared) and turn_manager.same_effect_context(revision) \
			and turn_manager.current_phase == TurnManager.Phase.PLAY and _play_actor() == actor:
		turn_manager.advance_phase()
		return
	if result.reason != "stale" and valid.call():
		_update_debug("%s 结束出牌阶段" % actor.player_name)
		turn_manager.advance_phase()

func _ai_same_controller(source: Player, target: Player) -> bool:
	var controller = ActorIdentity.controller(players, unit_registry, source)
	return controller != null and controller == ActorIdentity.controller(players, unit_registry, target)

func _ai_roar_index(actor: Player, options: Array) -> int:
	var chosen := -1
	for index in options.size():
		var option = options[index]
		if unit_registry.controller(option.id) != actor or _ai_same_controller(actor, option.target): continue
		if chosen < 0 or option.target.hp < options[chosen].target.hp: chosen = index
	return chosen

func _run_ai_dragon_skills(actor: Player, valid: Callable):
	if not valid.call() or not _has_fire_dragon_skill(actor): return
	var can_roar = func(): return _ai_roar_index(actor, _roar_options(actor)) >= 0 and not _play_skill_execution_busy()
	if can_roar.call() and await ai_pacer.before_action(self, valid, can_roar):
		if valid.call() and can_roar.call(): await _perform_roar(actor)
	var can_summon = func(): return _can_summon_dragon(actor) and not _play_skill_execution_busy()
	if valid.call() and can_summon.call() and await ai_pacer.before_action(self, valid, can_summon):
		if valid.call() and can_summon.call(): await _perform_summon_dragon(actor)

func _do_discard(pid: int):
	var p = _phase_actor(pid)
	var revision = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	var current = func():
		return not _game_over and revision == turn_manager.get_context_revision() \
			and generation == _dying_lifecycle_generation and _has_character_body(p) and p.is_alive() and _phase_actor(pid) == p
	# 跳过出牌阶段时按钮可能仍可见，统一隐藏
	_play_btn.visible = false
	_end_play_btn.visible = false
	_cancel_target_btn.visible = false
	_confirm_target_btn.visible = false
	_is_multi_targeting = false
	_multi_targets.clear()
	_is_sage_targeting = false
	_clear_spy_selection(); _clear_paipian_selection()
	_is_zhuangbi_targeting = false
	_zhuangbi_targets.clear()
	_is_campus_targeting = false
	_is_lanzhonghou_targeting = false
	_lanzhonghou_selected.clear()
	_lanzhonghou_pending.clear()
	_is_meiyong_targeting = false
	var limit = p.hand_limit()
	var excess = p.hand_size() - limit
	if excess > 0:
		if p.hand_limit_bonus > 0:
			_update_debug("%s 弃牌阶段 — 手牌 %d > 上限 %d（体力 %d + 破风枪 %d），弃 %d 张" % [p.player_name, p.hand_size(), limit, p.hp, p.hand_limit_bonus, excess])
		else:
			_update_debug("%s 弃牌阶段 — 手牌 %d > 体力 %d，弃 %d 张" % [p.player_name, p.hand_size(), limit, excess])
		var observed_wumou = false
		for i in excess:
			if not current.call(): return
			if p.hand_size() <= 0: break
			# 快照过期在公共强制选择中重选；技术失效不能在这里重开同一旧动作。
			var wumou_discard = p.has_wumou_limit() and p.hand_size() <= p.hand_limit(true)
			var outcome = await _select_hand_discard_result(p, 1, true, current)
			if outcome != HandDiscardOutcome.PAID or not current.call(): return
			if wumou_discard and not observed_wumou:
				observed_wumou = true
				if await _learn_steve_skill(p, "无谋") == CHOICE_INVALID or not current.call(): return
		_sync_all_ui()
	if not current.call():
		return
	_refresh_status_line()
	turn_manager.advance_phase()

func _do_end(pid: int):
	if _game_over or turn_manager.current_phase != TurnManager.Phase.END \
		or pid != turn_manager.current_player_idx or not turn_manager._standalone_play_frame.is_empty(): return
	var generation = _dying_lifecycle_generation
	var revision = turn_manager.get_context_revision()
	var turn = turn_manager.turn_id
	var ending_body = _phase_actor(pid)
	SallySmokingState.enter_end(ending_body,turn,turn_manager.skip_full_turn,not _benny_has_skill_loss(ending_body, "抽烟"))
	var key = "%d:%d" % [generation, turn]
	if _tuanfei_end_frames.has(key): return
	var frame = {"state": "waiting"}
	_tuanfei_end_frames[key] = frame
	var valid = func(): return not _game_over and generation == _dying_lifecycle_generation \
		and revision == turn_manager.get_context_revision() and turn == turn_manager.turn_id \
		and turn_manager.current_phase == TurnManager.Phase.END and pid == turn_manager.current_player_idx \
		and is_same(_tuanfei_end_frames.get(key), frame)
	_play_btn.visible = false
	_end_play_btn.visible = false
	_cancel_target_btn.visible = false
	_confirm_target_btn.visible = false
	_is_targeting = false
	_is_iron_chain_targeting = false
	_iron_chain_targets.clear()
	_is_multi_targeting = false
	_multi_targets.clear()
	_is_sage_targeting = false
	_clear_spy_selection(); _clear_paipian_selection()
	_is_zhuangbi_targeting = false
	_zhuangbi_targets.clear()
	_is_campus_targeting = false
	_is_lanzhonghou_targeting = false
	_lanzhonghou_selected.clear()
	_lanzhonghou_pending.clear()
	_is_meiyong_targeting = false
	_refresh_status_line()
	_update_debug("%s 回合结束" % _phase_actor(pid).player_name)
	# Q7/Q11: dead turn holders and flipped whole-turn skips still settle.
	# The real counter-response continuation must finish before next_turn.
	if not turn_manager.skip_full_turn and is_instance_valid(ending_body) and ending_body.is_alive() \
			and ending_body.christine_yourong_turn == turn and ending_body.christine_ei_used_turn != turn \
			and (ending_body.has_steve_learning() \
				or (ending_body.has_christine_yourong() and _skill_active_for_turn(ending_body, "有容"))):
		ending_body.christine_yourong_turn = -1
		ending_body.lose_hp(1)
		_public_result("%s 的【有容】结算：本回合未使用【èi】，失去1点体力" % ending_body.player_name)
		_sync_all_ui()
		if ending_body.hp <= 0:
			if await _resolve_dying(ending_body, null, "christine_yourong_penalty") == CHOICE_INVALID or not valid.call():
				frame.state = "invalid"
				return
	var has_borrowed_yourong := false
	if not turn_manager.skip_full_turn:
		for bp in players:
			if is_instance_valid(bp) and bp.tim_borrowed_yourong_turn == turn:
				has_borrowed_yourong = true
				break
	if has_borrowed_yourong:
		for borrowed_body in _character_order_from(ending_body):
			if not is_instance_valid(borrowed_body) or not borrowed_body.is_alive(): continue
			if borrowed_body.tim_borrowed_yourong_turn == turn:
				borrowed_body.tim_borrowed_yourong_turn = -1
				if borrowed_body.christine_ei_used_turn != turn:
					borrowed_body.lose_hp(1)
					_public_result("%s 借来的【有容】结算：本回合未使用【èi】，失去1点体力" % borrowed_body.player_name)
					_sync_all_ui()
					if borrowed_body.hp <= 0:
						if await _resolve_dying(borrowed_body, null, "tim_borrowed_yourong_penalty") == CHOICE_INVALID or not valid.call():
							frame.state = "invalid"
							return
	if await _settle_tuanfei_end(valid) == CHOICE_INVALID or not valid.call():
		frame.state = "invalid"
		return
	frame.state = "finished"
	SallySmokingState.end_turn(ending_body,turn,turn_manager.skip_full_turn)
	turn_manager.advance_phase()

func _ensure_tuanfei_round_connection():
	var ledger = turn_manager.rounds
	if ledger == null: return
	if ledger == _tuanfei_round_ledger and _tuanfei_round_generation == _dying_lifecycle_generation: return
	if is_instance_valid(_tuanfei_round_ledger) and _tuanfei_round_callback.is_valid() \
		and _tuanfei_round_ledger.round_finished.is_connected(_tuanfei_round_callback):
		_tuanfei_round_ledger.round_finished.disconnect(_tuanfei_round_callback)
	_tuanfei_round_ledger = ledger
	_tuanfei_round_generation = _dying_lifecycle_generation
	_tuanfei_round_callback = _clear_tuanfei_round.bind(ledger, _dying_lifecycle_generation)
	ledger.round_finished.connect(_tuanfei_round_callback)

func _clear_tuanfei_round(_number: int, ledger: RoundLedger, generation: int):
	if _game_over or generation != _dying_lifecycle_generation or ledger != turn_manager.rounds: return
	# Q12: ordinary END retains remainder; only the ledger's real round
	# transition clears it, after attached/extra actors have completed.
	for p in players: p.tuanfei_extra_draws = 0

func _tuanfei_enabled(p: Player) -> bool:
	return is_instance_valid(p) and players.has(p) \
		and p.has_simba_tuanfei() and not _is_kneeling(p) and _skill_active_for_turn(p, "团费")

func _record_tuanfei_draw(drawer: Player, count: int, context: ExtraDrawBatch.Context):
	if _game_over or count <= 0 or context != ExtraDrawBatch.Context.EXTRA or not _has_character_body(drawer) \
		or drawer.is_dead() or drawer.unit_disappeared: return
	for observer in players:
		if observer == drawer or not _tuanfei_enabled(observer): continue
		# Q6/Q9: snapshot region eligibility at the actual physical draw.
		# This observes facts, not a target declaration or a transferable receipt.
		if not _mountain_effect_reaches(_retained_effect_anchor(observer), drawer): continue
		_ensure_tuanfei_round_connection()
		observer.tuanfei_extra_draws += count

# The END parent owns serialization/phase authorization; this primitive never
# advances phases. Q11/Q12 now define skips and the round remainder boundary.
func _settle_tuanfei_end(allowed: Callable) -> int:
	for observer in players:
		if not allowed.call(): return CHOICE_INVALID
		if _tuanfei_enabled(observer): _ensure_tuanfei_round_connection()
		if not _tuanfei_enabled(observer) or not observer.is_alive() or observer.tuanfei_extra_draws < 3: continue
		var reward = floori(observer.tuanfei_extra_draws / 3.0)
		observer.tuanfei_extra_draws %= 3
		# Q2/Q10: retain remainder, commit one reward batch before awaiting
		# its real Corruption reaction. Reentry must never award it twice.
		var batch = _draw_blank_cards(observer, reward)
		_history_event("skill", "%s 的【团费】：摸%d张牌，累计余数%d" % [observer.player_name, reward, observer.tuanfei_extra_draws], observer)
		var tf_res = await _run_steve_borrowed_effect(observer, "团费", func():
			if await _learn_steve_skill(observer, "团费") == CHOICE_INVALID or not allowed.call():
				return CHOICE_INVALID
			var lose_tf = func(t: Player) -> int:
				var tb = _draw_blank_cards(t, reward)
				_public_result("%s 因【呼吸】失败触发【团费】，摸%d张牌" % [t.player_name, reward])
				if await _resolve_corruption_batch(tb) == CHOICE_INVALID: return CHOICE_INVALID
				return 1
			if await _check_tim_breath(observer, "团费", [], lose_tf) == CHOICE_INVALID or not allowed.call():
				return CHOICE_INVALID
			return 0
		)
		if tf_res == CHOICE_INVALID or not allowed.call(): return CHOICE_INVALID
		if await _resolve_corruption_batch(batch) == CHOICE_INVALID or not allowed.call(): return CHOICE_INVALID
		_sync_all_ui()
	return 0

func _on_turn_ended(pid: int):
	# 胜负已分：不再进入下一回合
	if _game_over:
		return
	for p in players:
		p.nathaniel_auto_wine_bonus = 0
	if not turn_manager._extra_frames.is_empty():
		if await _maybe_timeweave_after_extra(pid):
			return
		if _game_over:
			return
	turn_manager.next_turn()

# ============================
#  手牌管理
# ============================

func _draw_blank_cards(p: Player, count: int, context: ExtraDrawBatch.Context = ExtraDrawBatch.Context.EXTRA, corruption_exempt: bool = false, allow_dying_owner: bool = false) -> ExtraDrawBatch:
	var first=p.hand.size()
	for i in count:
		p.append_hand_card_silent(null)
	_record_tuanfei_draw(p, count, context)
	var receipt: ExtraDrawBatch
	if (_extra_draw_receipts_enabled or _corruption_rules_enabled) and count>0:
		_draw_batch_serial+=1
		var lifecycle=_dying_lifecycle_generation
		var game_ref=weakref(self)
		var current=func():
			var game=game_ref.get_ref()
			return is_instance_valid(game) and not game._game_over and game._dying_lifecycle_generation==lifecycle
		receipt=ExtraDrawBatch.new(p,first,count,context,_draw_batch_serial,yudaxi.is_active(),lifecycle,current)
		receipt.corruption_exempt=corruption_exempt
		receipt.allow_dying_owner=allow_dying_owner
		_draw_batches.append(receipt)
	if count > 0: _history_event("draw", "%s 摸%d张牌" % [p.player_name, count], p, [], {"count": count})
	return receipt

# Q11 excludes this success reward from Corruption, not from extra-draw facts.
# No asynchronous reaction is inserted, so the rule's draw callback stays sync.
func _draw_yudaxi_reward(p: Player, count: int) -> ExtraDrawBatch:
	return _draw_blank_cards(p,count,ExtraDrawBatch.Context.EXTRA,true)

# Q10 supersedes the deferred Sage plan: complete this reaction before the
# dying/rule parent continues. Other draw parents are migrated separately.
# Q16 permits this awakening receipt while its owner is still DYING.
# This is a response permission, not broader active-skill target eligibility.
func _corruption_target_allowed(actor: Player, batch: ExtraDrawBatch) -> bool:
	var target=batch.owner
	return is_instance_valid(target) and target!=actor and _has_character_body(target) \
		and (target.is_alive() or (batch.allow_dying_owner and target.is_dying())) \
		and not _is_kneeling(target) and _can_target_body(actor,target) \
		and _mountain_effect_reaches(_retained_effect_anchor(actor),target)

func _resolve_corruption_batch(batch: ExtraDrawBatch) -> int:
	if not _corruption_rules_enabled or batch==null or not batch.is_extra() or batch.corruption_exempt or batch.reaction_started or not batch.valid(): return 0
	batch.reaction_started=true
	var generation=_dying_lifecycle_generation
	var revision=turn_manager.get_context_revision()
	var registry=unit_registry.generation()
	var space=terrain_markers()
	var order: Array[Player] = []
	if is_instance_valid(batch.owner) and _has_character_body(batch.owner):
		order = _character_order_from(_retained_effect_anchor(batch.owner))
	if order.is_empty(): order = players
	var holders: Array[Player] = []
	for p in order:
		if p.has_corruption() and p.is_alive() and not _is_kneeling(p) and _skill_active_for_turn(p, "贪污") and _corruption_target_allowed(p,batch):
			holders.append(p)
	if holders.is_empty(): return 0
	var last_result := 0
	var input_before=_input_seat
	for actor in holders:
		if _game_over or generation!=_dying_lifecycle_generation or not turn_manager.same_effect_context(revision) \
				or registry!=unit_registry.generation() or space!=terrain_markers():
			return CHOICE_INVALID
		if not batch.valid() or batch.remaining_count() <= 0:
			break
		if not is_instance_valid(actor) or not actor.has_corruption() or not actor.is_alive() \
				or _is_kneeling(actor) or not _skill_active_for_turn(actor, "贪污") or not _corruption_target_allowed(actor, batch):
			continue
		var general_revision=actor.awakening_revision
		var valid=func(): return _corruption_rules_enabled and not _game_over and generation==_dying_lifecycle_generation \
			and turn_manager.same_effect_context(revision) and registry==unit_registry.generation() and space==terrain_markers() \
			and actor.has_corruption() and actor.awakening_revision==general_revision and actor.is_alive() \
			and not _is_kneeling(actor) and _skill_active_for_turn(actor, "贪污") \
			and _corruption_target_allowed(actor,batch) and batch.valid()
		var result: int = await _run_steve_borrowed_effect(actor, "贪污", _run_corruption_batch.bind(actor, batch, valid))
		if result == CHOICE_INVALID:
			return CHOICE_INVALID
		if result == 1:
			last_result = 1
			break
	if generation==_dying_lifecycle_generation and revision==turn_manager.get_context_revision(): _input_seat=input_before
	return last_result

func _corruption_choice(actor: Player, batch: ExtraDrawBatch, stage: String, valid: Callable) -> int:
	if _corruption_choice_override.is_valid(): return await _corruption_choice_override.call(actor,batch,stage,valid)
	if not _is_human(actor):
		return await _choose_ai_response(actor,"corruption_activate" if stage=="activate" else "corruption_tie",[0],
			{"target":ActorIdentity.key_for(players,unit_registry,batch.owner),"count":batch.remaining_count()})
	_set_input_player(actor)
	if stage=="activate":
		return await _show_choice_popup("是否对%s本次额外摸的牌发动【贪污】？"%batch.owner.player_name,["发动"],valid)
	return await _show_choice_popup("【贪污】拼点平局",["获得其中1张牌","继续拼点"],valid,false)

func _run_corruption_batch(actor: Player, batch: ExtraDrawBatch, valid: Callable) -> int:
	var choice=await _corruption_choice(actor,batch,"activate",valid)
	if not valid.call() or choice not in [-1,0]: return CHOICE_INVALID
	if choice==-1: return 0 # Q8: no activation on ordinary cancel/timeout.
	var ei_cor = await _check_confirmed_skill_ei(actor, "贪污", valid)
	if ei_cor == CHOICE_INVALID: return CHOICE_INVALID
	if ei_cor == 1: return 0
	_history_event("skill","%s 发动【贪污】"%actor.player_name,actor,[batch.owner])
	if await _check_tim_breath(actor, "贪污", [batch.owner]) == CHOICE_INVALID or not valid.call(): return CHOICE_INVALID
	while valid.call():
		var result=await _do_ping_dian_once(actor,batch.owner,valid)
		if result==RPS_INVALID or not valid.call(): return CHOICE_INVALID
		if result==RPS_LOSE:
			_flip_character(actor)
			return 1
		if result==RPS_WIN: return await _take_corruption_cards(actor,batch,batch.remaining_count(),valid)
		choice=await _corruption_choice(actor,batch,"tie",valid)
		if not valid.call() or choice not in [-1,0,1]: return CHOICE_INVALID
		if choice!=1: return await _take_corruption_cards(actor,batch,1,valid) # Q6 timeout: take one.
	return CHOICE_INVALID

func _take_corruption_cards(actor: Player, batch: ExtraDrawBatch, amount: int, valid: Callable) -> int:
	var target=batch.owner
	var generation=_dying_lifecycle_generation
	var revision=turn_manager.get_context_revision()
	var boundary=await _before_external_card_loss(actor,"corruption",batch.loss_atoms(amount),valid)
	if boundary==CardLossTransaction.Outcome.PREVENTED:
		batch.close() # Prevention committed before its Duel; do not re-test the old hand.
		return 1
	if boundary==CardLossTransaction.Outcome.INVALIDATED or not valid.call(): return CHOICE_INVALID
	var cards=batch.take(amount)
	if cards.size()!=amount: return CHOICE_INVALID
	for card in cards: actor.append_hand_card_silent(card)
	_history_event("transfer","%s 通过【贪污】获得 %s 的%d张牌"%[actor.player_name,target.player_name,amount],actor,[target],{"count":amount})
	# Finish any forced awakening after the atomic move, before notifying parents.
	if (target.has_general_skill("史蒂芬·彼特先斯") or target.has_steve_borrowed_skill("觉醒")) and target.hand_size()==0 and not target.awoken:
		target.awoken=true
		if await _do_awaken(target)==CHOICE_INVALID: return CHOICE_INVALID
	if _game_over or generation!=_dying_lifecycle_generation or revision!=turn_manager.get_context_revision(): return CHOICE_INVALID
	target.hand_updated.emit()
	actor.hand_updated.emit()
	_sync_all_ui()
	return 1

# ============================
#  可攻击目标查询
# ============================

func _get_attackable_targets(attacker: Player) -> Array[Player]:
	var targets: Array[Player] = []
	for p in _character_targets(attacker):
		# 【下跪】：下跪状态不会成为任何效果的目标
		if p != attacker and p.is_alive() and attacker.can_attack(p) and not _is_kneeling(p):
			targets.append(p)
	return targets

# 杀的目标查询：【麒麟弓】无距离限制（任意存活角色）；否则攻击范围内
# 【藤甲】锁定技：不能成为【杀】的目标（杀专属过滤；顺手牵羊/兵粮/火烧等不受影响）
# 【裸奔】锁定技（凯文·罗本）：装备区没有装备时，不能成为【杀】的目标
func _selecting_strike_targets() -> bool:
	return _is_multi_targeting or (_is_targeting and _targeting_card_sub in [CardData.CardSubType.STRIKE, CardData.CardSubType.FIRE_STRIKE, CardData.CardSubType.THUNDER_STRIKE])

func _get_strike_targets(attacker: Player, ignore_distance: bool = false) -> Array[Player]:
	var unlimited = ignore_distance or attacker.effective_weapon() == CardData.CardSubType.QILING_BOW
	var targets: Array[Player]
	if unlimited:
		targets = _get_all_alive_targets(attacker)
	else:
		targets = _get_attackable_targets(attacker)
	# Ordinary terrain is admitted only here, never into character/trick/skill
	# candidate lists or ActorIdentity. Unlimited range still respects partitions.
	for body in unit_registry.active_units():
		if _is_mountain_body(body) and body.is_alive() and _has_damage_target_body(body) \
				and (unlimited or attacker.can_attack(body)):
			targets.append(body)
	var filtered: Array[Player] = []
	for t in targets:
		if not mountain_space.ids().is_empty() and ordinary_seat_distance(attacker,t) == LivingTable.UNREACHABLE:
			continue
		if t.effective_armor() != CardData.CardSubType.TENGJIA and not _is_bare_running(t) and not _awake_blocks(t, 1):
			filtered.append(t)
	return filtered

func _jack_speak_up_choices(jack: Player, record: DamageRecord) -> Array[int]:
	var choices: Array[int] = []
	if _game_over or not jack.is_alive() or not jack.has_jack_speak_up() or not _skill_active_for_turn(jack, "出头") or _is_kneeling(jack):
		return choices
	if not record.dealt_damage() or record.target == jack:
		return choices
	record.refresh_source()
	if record.source == null or record.source == jack or not _get_strike_targets(jack, true).has(record.source):
		return choices
	for sub in [CardData.CardSubType.STRIKE, CardData.CardSubType.FIRE_STRIKE, CardData.CardSubType.THUNDER_STRIKE]:
		if HandPayment.has_card(jack, sub): choices.append(sub)
	return choices

# 【裸奔】锁定技（凯文·罗本）：装备区没有任何装备时，不能成为【杀】的目标
func _is_bare_running(p: Player) -> bool:
	return p.has_general_skill("凯文·罗本") and p.equipment.is_empty()

# 【下跪】状态判定（布鲁斯·萨维奇限定技）
func _is_kneeling(p: Player) -> bool:
	return p.is_kneeling()

# 【暴怒】锁定技（布鲁斯·萨维奇）：已损失体力值 = 体力上限 - 当前体力
func _rage_bonus(p: Player) -> int:
	if not p.has_general_skill("布鲁斯·萨维奇") and not p.has_steve_borrowed_skill("暴怒"):
		return 0
	return maxi(p.max_hp - p.hp, 0)

# 【下跪】发动条件：回合外 + 没有手牌 + 已经受伤（且未下跪、限定技未使用）
func _kneel_conditions_met(p: Player) -> bool:
	if not p.has_kneel_skill() or not _skill_active_for_turn(p, "下跪"):
		return false
	if p.kneeling or p.kneel_used:
		return false
	if turn_manager.current_player_idx == p.seat_index:
		return false
	if p.hand_size() > 0:
		return false
	if p.hp >= p.max_hp:
		return false
	return true

func _can_release_kneel(p: Player) -> bool:
	return p.is_kneeling() and p.has_kneel_skill() and _skill_active_for_turn(p, "下跪")

# 固定座号的存活圆桌；濒死待救者仍占座位。
func _mountain_live_seats() -> Array[int]:
	var result: Array[int] = []
	for player in players:
		if not player.is_dead(): result.append(player.seat_index)
	return result

func _rebuild_mountain_options(count: int) -> Array:
	return mountain_space.placement_sequences(count,_mountain_live_seats())

func _rebuild_mountain_default(owner: Player, options: Array, count: int) -> int:
	# Q26: immediately after Jim, before any existing mountain on that side.
	for index in options.size():
		var sequence = options[index]
		if sequence.size() != count or not is_same(sequence[0][0],owner.seat_index): continue
		if count == 1 or sequence[1] == [owner.seat_index,MountainSpace.PLANNED_FIRST]: return index
	return CHOICE_INVALID

func _mountain_endpoint_label(endpoint: Variant) -> String:
	if typeof(endpoint) == TYPE_INT: return "玩家%d" % (endpoint+1)
	if endpoint == MountainSpace.PLANNED_FIRST: return "本次山甲"
	var ids = mountain_space.ids()
	var index = ids.find(endpoint)
	return "山%d" % (index+1) if index >= 0 else "已失效位置"

func _mountain_sequence_label(sequence: Array) -> String:
	var names: Array[String] = []
	for index in sequence.size():
		var gap = sequence[index]
		names.append("山%s %s→%s" % ["甲" if index == 0 else "乙",_mountain_endpoint_label(gap[0]),_mountain_endpoint_label(gap[1])])
	return "；".join(names)

func _spawn_mountain_sequence(owner: Player, sequence: Array, authorized: Callable) -> Array[Player]:
	var created: Array[Player] = []
	for planned_gap in sequence:
		if not authorized.call(): break
		var gap = planned_gap.duplicate()
		for index in 2:
			if is_same(gap[index],MountainSpace.PLANNED_FIRST):
				if created.is_empty(): return created
				gap[index] = unit_registry.id_for(created[0])
		var mountain = _spawn_mountain_at(owner,gap[0],gap[1])
		if mountain == null or not authorized.call(): break
		created.append(mountain)
	return created

func _has_mountain_skill(p: Player, skill: String) -> bool:
	return _mountain_rules_enabled and is_instance_valid(p) and players.has(p) and p.is_alive() \
		and (p.has_general_skill("吉姆·芒顿") or p.has_steve_borrowed_skill(skill)) \
		and _skill_active_for_turn(p, skill)

func _mountain_body_summoned_by(owner: Player) -> bool:
	return unit_registry.active_units().any(func(body):
		var entry = unit_registry.entry(unit_registry.id_for(body))
		return entry.get("kind") == UnitRegistry.Kind.MOUNTAIN and entry.get("summoner") == owner)

func _maybe_rebuild_mountains(owner: Player, allowed: Callable) -> int:
	if not _has_mountain_skill(owner, "造山"): return 0
	var is_native_jim := owner.has_general_skill("吉姆·芒顿")
	if is_native_jim and owner.jim_rebuild_pending <= 0: return 0
	if not _jim_rebuild_pending.is_empty(): return CHOICE_INVALID
	# Q22: flipped/skipped turns retain the resource until a normal START.
	# Standalone PLAY/JUDGE/DRAW never become a turn-start trigger.
	if turn_manager.current_phase != TurnManager.Phase.START or turn_manager.skip_full_turn \
			or not turn_manager._standalone_play_frame.is_empty() or _phase_actor(turn_manager.current_player_idx) != owner: return CHOICE_INVALID
	if not owner.is_alive() or not allowed.call() or not _ensure_mountain_space(): return CHOICE_INVALID
	var active: Array = unit_registry.active_units().filter(func(body): return _is_mountain_body(body))
	var missing: int = 2 - active.size()
	if missing <= 0: return 0
	var amount: int = mini(owner.jim_rebuild_pending, missing) if is_native_jim else missing
	if amount <= 0: return 0
	return await _run_steve_borrowed_effect(owner, "造山",
		_resolve_rebuild_mountains_effect.bind(owner, amount, is_native_jim, allowed))

func _resolve_rebuild_mountains_effect(owner: Player, amount: int, is_native_jim: bool, allowed: Callable) -> int:
	var options = _rebuild_mountain_options(amount)
	if options.is_empty(): return CHOICE_INVALID
	var generation = _dying_lifecycle_generation
	var registry_generation = unit_registry.generation()
	var revision = turn_manager.get_context_revision()
	var general = owner.awakening_revision
	var stock = owner.jim_rebuild_pending
	var space = mountain_space.markers()
	var live = _mountain_live_seats()
	var lease = {"owner":owner}
	_jim_rebuild_pending = lease
	var authorized = func():
		return not _game_over and generation == _dying_lifecycle_generation and registry_generation == unit_registry.generation() \
			and revision == turn_manager.get_context_revision() and is_same(_jim_rebuild_pending,lease) and allowed.call() \
			and players.has(owner) and owner.is_alive() and _has_mountain_skill(owner, "造山") \
			and owner.awakening_revision == general and owner.jim_rebuild_pending == stock
	var valid = func(): return authorized.call() and space == mountain_space.markers() and live == _mountain_live_seats()
	var selected: int
	if _jim_rebuild_choice_override.is_valid(): selected = await _jim_rebuild_choice_override.call(owner,options.duplicate(true),valid)
	elif not _is_human(owner): selected = _rebuild_mountain_default(owner,options,amount)
	else:
		_set_input_player(owner)
		var texts: Array[String] = []
		for placements in options: texts.append(_mountain_sequence_label(placements))
		var prompt = _MOUNTAIN_PROMPT_SCRIPT.new()
		prompt.setup(texts,"【造山】必须补回%d座山；选位不可取消，超时紧贴自己下侧放置" % amount)
		var answer = ChoicePromptAnswer.new()
		prompt.chosen.connect(answer.submit)
		selected = await _wait_choice_prompt(prompt,answer,valid)
	var result = CHOICE_INVALID
	if valid.call() and selected != CHOICE_INVALID:
		if selected == -1: selected = _rebuild_mountain_default(owner,options,amount)
		if selected >= 0 and selected < options.size():
			var created = _spawn_mountain_sequence(owner,options[selected],authorized)
			if created.size() == amount and authorized.call():
				if owner.jim_rebuild_pending > 0:
					owner.jim_rebuild_pending = maxi(0, owner.jim_rebuild_pending - amount)
				_history_event("skill","%s 发动【造山】，补回%d座山" % [owner.player_name,amount],owner,created)
				if await _learn_steve_skill(owner, "造山") == CHOICE_INVALID \
						or await _check_tim_breath(owner, "造山") == CHOICE_INVALID:
					result = CHOICE_INVALID
				else:
					_sync_all_ui()
					result = 1
	if is_same(_jim_rebuild_pending,lease): _jim_rebuild_pending = {}
	return result

func _initial_mountain_options(count: int = 2) -> Array:
	return mountain_space.placement_sequences(count,_mountain_live_seats())

func _initial_mountain_default(owner: Player, options: Array, count: int = 2) -> int:
	if count != 2:
		return _rebuild_mountain_default(owner, options, count)
	var circle = LivingTable.ordered(spatial_players(), true)
	var index = circle.find(owner)
	if index < 0 or circle.size() < 2: return CHOICE_INVALID
	return options.find([
		[circle[posmod(index-1,circle.size())].seat_index,owner.seat_index],
		[owner.seat_index,circle[(index+1)%circle.size()].seat_index]])

func _maybe_initial_mountains(owner: Player, allowed: Callable) -> int:
	if not _has_mountain_skill(owner, "王屋太行") or owner.jim_mountains_started: return 0
	if not _jim_opening_pending.is_empty(): return CHOICE_INVALID
	if turn_manager.current_phase != TurnManager.Phase.START or turn_manager.skip_full_turn or _phase_actor(turn_manager.current_player_idx) != owner: return CHOICE_INVALID
	if not allowed.call() or not players.has(owner) or not owner.is_alive() or not _ensure_mountain_space(): return CHOICE_INVALID
	# Q13 clears own old terrain on confirmed Sage restoration. Existing own
	# terrain here would violate that lifecycle; do not duplicate it.
	if _mountain_body_summoned_by(owner): return CHOICE_INVALID
	var active_count: int = unit_registry.active_units().filter(func(body): return _is_mountain_body(body)).size()
	var amount: int = 2 - active_count
	if amount <= 0: return 0
	return await _run_steve_borrowed_effect(owner, "王屋太行",
		_resolve_initial_mountains_effect.bind(owner, amount, allowed))

func _resolve_initial_mountains_effect(owner: Player, amount: int, allowed: Callable) -> int:
	var options = _initial_mountain_options(amount)
	if options.is_empty(): return CHOICE_INVALID
	var generation = _dying_lifecycle_generation
	var registry_generation = unit_registry.generation()
	var revision = turn_manager.get_context_revision()
	var space = mountain_space.markers()
	var general_revision = owner.awakening_revision
	var live = _mountain_live_seats()
	var lease = {"owner":owner}
	_jim_opening_pending = lease
	var authorized = func():
		return not _game_over and generation == _dying_lifecycle_generation and registry_generation == unit_registry.generation() \
			and revision == turn_manager.get_context_revision() and is_same(_jim_opening_pending,lease) \
			and allowed.call() and players.has(owner) and owner.is_alive() and _has_mountain_skill(owner, "王屋太行") \
			and owner.awakening_revision == general_revision \
			and not owner.jim_mountains_started
	var valid = func(): return authorized.call() and space == mountain_space.markers() and live == _mountain_live_seats()
	var selected: int
	if _mountain_placement_override.is_valid(): selected = await _mountain_placement_override.call(owner,options.duplicate(true),valid)
	elif not _is_human(owner): selected = _initial_mountain_default(owner,options,amount)
	else:
		_set_input_player(owner)
		var texts: Array[String] = []
		for pair in options: texts.append(_mountain_sequence_label(pair))
		var prompt = _MOUNTAIN_PROMPT_SCRIPT.new()
		prompt.setup(texts)
		var answer = ChoicePromptAnswer.new()
		prompt.chosen.connect(answer.submit)
		selected = await _wait_choice_prompt(prompt,answer,valid)
	var result := CHOICE_INVALID
	if valid.call() and selected != CHOICE_INVALID:
		if selected == -1: selected = _initial_mountain_default(owner,options,amount)
		if selected >= 0 and selected < options.size():
			var created = _spawn_mountain_sequence(owner,options[selected],authorized)
			if created.size() == amount and authorized.call():
				owner.jim_mountains_started = true
				_history_event("skill","%s 发动【王屋太行】，召唤%s座山" % [owner.player_name, "两" if amount == 2 else str(amount)],owner,created)
				if await _learn_steve_skill(owner, "王屋太行") == CHOICE_INVALID \
						or await _check_tim_breath(owner, "王屋太行") == CHOICE_INVALID:
					result = CHOICE_INVALID
				else:
					_sync_all_ui()
					result = 1
	if is_same(_jim_opening_pending,lease): _jim_opening_pending = {}
	return result

func _ensure_mountain_space() -> bool:
	var order: Array[int] = []
	for player in spatial_players(): order.append(player.seat_index)
	if mountain_space.player_order().is_empty() and not mountain_space.initialize(order): return false
	if mountain_space.player_order() != order: return false
	var ledger = turn_manager.rounds
	if ledger != null and _mountain_ledger != ledger:
		_mountain_ledger = ledger
		# Bind a non-owning integer, not the RefCounted emitter itself. Technical
		# resets may reuse a ledger; never accumulate duplicate mirror callbacks.
		var callback = _on_mountain_spatial_relocated.bind(ledger.get_instance_id())
		if not ledger.space_relocated.is_connected(callback): ledger.space_relocated.connect(callback)
	return true

func _on_mountain_spatial_relocated(seat: int, before: int, ledger_id: int) -> void:
	if _mountain_ledger == null or _mountain_ledger.get_instance_id() != ledger_id or _mountain_ledger != turn_manager.rounds: return
	var destination: Variant = before
	if _timeweave_spatial_relocation.get("seat",-1) == seat and _timeweave_spatial_relocation.get("before",-1) == before:
		destination = _timeweave_spatial_relocation.marker
	mountain_space.relocate_before(seat, destination)

# Internal body/position transaction, not an authorization to use a Jim skill.
# I04c supplies the skill window, payment, limits and post-death permit.
func _spawn_mountain_at(owner: Player, left: Variant, right: Variant) -> Player:
	if _game_over or not players.has(owner) or owner.is_dead() or not _ensure_mountain_space(): return null
	var live = _mountain_live_seats()
	if mountain_space.ids().size() >= 2 or not mountain_space.legal_gap(left, right, live): return null
	var body = Player.new()
	body.player_name = "山"
	body.general_name = "山"
	body.identity = ""
	body.gender = "none" # I04-Q7: mountains have no gender; no opposite-sex effect.
	body.max_hp = 5
	body.hp = 5
	var id = _register_unit_body(UnitRegistry.Kind.MOUNTAIN, body, owner)
	if id.is_empty():
		body.free()
		return null
	# Registry and position both enforce the global cap; no await between them.
	var placed = mountain_space.place(id, left, right, live)
	assert(placed, "Validated mountain registration must have a legal position")
	return body

func _mountain_snapshot() -> MountainTopology:
	if not _ensure_mountain_space(): return null
	return mountain_space.snapshot(_mountain_live_seats())

# Spatial provenance is separate from damage attribution and live actor authority.
func _retained_effect_anchor(body: Player) -> Player:
	if not is_instance_valid(body): return null
	if players.has(body): return body
	var entry = unit_registry.entry(unit_registry.id_for(body))
	if not entry.is_empty() and entry.kind == UnitRegistry.Kind.FIRE_DRAGON:
		return entry.summoner if players.has(entry.summoner) else null
	return null

func _mountain_effect_reaches(anchor: Player, target: Player) -> bool:
	if not mountain_space.has_mountains(): return true
	var destination = _retained_effect_anchor(target)
	if anchor == null or destination == null or not players.has(anchor) or not _ensure_mountain_space(): return false
	return mountain_space.same_region_from_anchor(anchor.seat_index,destination.seat_index,_mountain_live_seats())

func ordinary_seat_distance(source: Player, target: Player) -> int:
	if mountain_space.has_mountains():
		var topology = _mountain_snapshot()
		if topology == null: return LivingTable.UNREACHABLE
		var origin = ActorIdentity.position_body(players, unit_registry, source)
		if origin == null or origin.is_dead(): return LivingTable.UNREACHABLE
		var mountain_id = unit_registry.id_for(target)
		if mountain_space._mountains.has(mountain_id):
			if not unit_registry.contains_active(target): return LivingTable.UNREACHABLE
			return topology.mountain_distance(origin.seat_index, mountain_id)
		var destination = ActorIdentity.position_body(players, unit_registry, target)
		if destination == null or destination.is_dead(): return LivingTable.UNREACHABLE
		return topology.player_distance(origin.seat_index, destination.seat_index)
	# Fixed-player queries keep the existing hot path. LivingTable verifies the
	# object references, so a copied seat field still cannot impersonate a seat.
	if source != null and target != null and source.seat_index >= 0 and target.seat_index >= 0:
		return LivingTable.distance(_spatial_players_readonly(), source, target, true)
	var origin = ActorIdentity.position_body(players, unit_registry, source)
	var destination = ActorIdentity.position_body(players, unit_registry, target)
	if origin == null or destination == null: return LivingTable.UNREACHABLE
	return LivingTable.distance(_spatial_players_readonly(), origin, destination, true)

func _spatial_players_readonly() -> Array[Player]:
	if turn_manager.rounds == null or (turn_manager.rounds.is_default_space() and turn_manager.rounds._fixed.size() == players.size()):
		return players
	return spatial_players()

func spatial_players() -> Array[Player]:
	if turn_manager.rounds == null: return players.duplicate()
	var result: Array[Player] = []
	for seat in turn_manager.rounds.space_order(): result.append(players[seat])
	return result

func _spatial_from(owner: Player) -> Array[Player]:
	var circle: Array[Player] = _spatial_players_readonly()
	var start = circle.find(owner)
	var result: Array[Player] = []
	if start < 0: return result
	for offset in circle.size(): result.append(circle[(start + offset) % circle.size()])
	return result

func _choose_ordinary_actor(nominee: int) -> int:
	if _mountain_rules_enabled and mountain_space.has_mountains():
		return await _choose_spatial_ordinary_actor(nominee)
	return await _choose_ordinary_actor_without_terrain(nominee)

# Complete the spatial interval before entering another ordinary START. A
# circle is local to this passage, not a round-wide visited list (Q36).
func _choose_spatial_ordinary_actor(nominee: int) -> int:
	var ledger = turn_manager.rounds
	var generation = _dying_lifecycle_generation
	var revision = turn_manager.get_context_revision()
	var valid = func(): return not _game_over and generation == _dying_lifecycle_generation \
		and revision == turn_manager.get_context_revision() and ledger == turn_manager.rounds
	var origin: Player
	var key = turn_manager.ordinary_origin
	if typeof(key) == TYPE_INT and key >= 0 and key < players.size(): origin = players[key]
	elif typeof(key) == TYPE_STRING: origin = unit_registry.entry(key).get("body")
	if origin == null:
		var opening = await _offer_spatial_timeweave(nominee,nominee,valid)
		return opening.seat
	var circle = _burning_camp_circle(origin)
	var start = circle.find(origin)
	if start < 0: return -1
	var seeking_nominee = true
	for offset in range(1,circle.size()+1):
		if not valid.call(): return -1
		var body = circle[(start+offset)%circle.size()]
		if _is_mountain_body(body):
			if not _has_damage_target_body(body) or not body.is_alive(): continue
			var decision = await _offer_spatial_timeweave(ledger.current().seat,unit_registry.id_for(body),valid)
			if decision.seat < 0 or decision.accept: return decision.seat
			if not valid.call(): return -1
			# A phase record, without assigning terrain to the suspended turn's
			# acting/input fields or resetting any player's turn counters.
			action_history.append("phase","%s · 判定" % body.player_name,turn_manager.turn_id,
				TurnManager.Phase.JUDGE,-1,[],{"actor_unit":unit_registry.id_for(body)})
			if not await _run_judgment(body,false) or not valid.call(): return -1
		elif players.has(body) and ledger.pending_seats().has(body.seat_index):
			# A new round still starts at its fixed live head, even when Sunny's
			# permanent placement leaves other fresh quotas before that head.
			if body.seat_index == nominee: seeking_nominee = false
			if seeking_nominee: continue
			# Pass a nominee killed during terrain effects without a live turn
			# or replaying the interval that was already judged.
			if body.is_dead(): return body.seat_index
			if not ledger.select_pending(body.seat_index): return -1
			var decision = await _offer_spatial_timeweave(body.seat_index,body.seat_index,valid)
			if decision.seat < 0 or not decision.defer: return decision.seat
	return -1

# A mountain boundary is approached from its preceding region. Adjacent
# mountains may enclose an empty region; no player can insert into that cell.
func _timeweave_boundary_reaches(actor: Player, boundary: Variant) -> bool:
	var view = _mountain_snapshot()
	if view == null: return false
	if typeof(boundary) == TYPE_INT: return view.same_region(actor.seat_index,boundary)
	var ring = mountain_space.markers()
	var index = ring.find(boundary)
	if index < 0: return false
	for step in range(1,ring.size()):
		var previous = ring[posmod(index-step,ring.size())]
		if typeof(previous) == TYPE_STRING: return false
		if players[previous].is_alive(): return view.same_region(actor.seat_index,previous)
	return false

func _timeweave_fixed_successor(boundary: Variant) -> int:
	if typeof(boundary) == TYPE_INT: return boundary
	var ring = mountain_space.markers()
	var index = ring.find(boundary)
	if index < 0: return -1
	for offset in range(1,ring.size()):
		var marker = ring[(index+offset)%ring.size()]
		if typeof(marker) == TYPE_INT: return marker
	return -1

func _timeweave_candidate_enabled(p: Player) -> bool:
	return _timeweave_candidates_override.is_valid() or p.has_sunny_time_timeweave()

func _timeweave_candidates(anchor: Player) -> Array:
	if _timeweave_candidates_override.is_valid():
		return _timeweave_candidates_override.call()
	var order: Array[Player] = []
	if is_instance_valid(anchor) and _has_character_body(anchor):
		order = _character_order_from(_retained_effect_anchor(anchor))
	if order.is_empty(): order = players
	return order.filter(func(p): return p.has_sunny_time_timeweave() and _skill_active_for_turn(p, "时光交错"))

func _offer_spatial_timeweave(nominee: int, boundary: Variant, passage_valid: Callable) -> Dictionary:
	var result = {"seat":nominee,"accept":false,"defer":false}
	var ledger = turn_manager.rounds
	var anchor: Player = players[nominee] if nominee >= 0 and nominee < players.size() else null
	var candidates: Array = _timeweave_candidates(anchor)
	for actor in candidates:
		if not _has_character_body(actor) or not actor.is_alive() or not _timeweave_candidate_enabled(actor) \
				or not _skill_active_for_turn(actor, "时光交错") or not ledger.pending_seats().has(actor.seat_index): continue
		if not _timeweave_boundary_reaches(actor,boundary): continue
		var own_position = typeof(boundary) == TYPE_INT and boundary == actor.seat_index and actor.seat_index == nominee
		# I05l-Q4 A: facedown Sunny Time cannot proactively insert; flips at own position.
		if actor.facedown:
			if own_position:
				result.accept = true
				return result
			continue
		var live_pending = ledger.pending_seats().filter(func(seat): return players[seat].is_alive())
		if live_pending.size() == 1:
			if own_position:
				result.accept = true
				return result
			# The last quota must start at its own position. Do not open an
			# optional, indefinitely deferrable insertion before intervening hills.
			continue
		var allowed = func(): return passage_valid.call() and actor.is_alive() and not actor.facedown \
			and _timeweave_candidate_enabled(actor) and _skill_active_for_turn(actor, "时光交错") \
			and ledger.pending_seats().has(actor.seat_index) \
			and ledger.current().get("seat",-1) == nominee and _timeweave_boundary_reaches(actor,boundary)
		var choice: int
		if _timeweave_choice_override.is_valid(): choice = await _timeweave_choice_override.call(actor,nominee)
		elif not _is_human(actor): choice = 0 if SunnyTimePolicy.should_insert_timeweave(_ai_observation(actor), false) else 1
		else:
			_set_input_player(actor)
			choice = await _show_choice_popup("【时光交错】本轮是否现在行动？",["现在行动","不插入，继续等待"],allowed,false)
		if choice == CHOICE_INVALID or not allowed.call(): result.seat = -1; return result
		if choice != 0:
			if own_position: result.defer = true; return result
			continue
		var inserted: int = await _run_steve_borrowed_effect(actor, "时光交错", func() -> int:
			var moved = true
			var before = _timeweave_fixed_successor(boundary)
			if before < 0: return CHOICE_INVALID
			if actor.seat_index != before:
				var relocation = {"seat":actor.seat_index,"before":before,"marker":boundary}
				_timeweave_spatial_relocation = relocation
				moved = ledger.relocate_before(actor.seat_index,before)
				if is_same(_timeweave_spatial_relocation,relocation): _timeweave_spatial_relocation = {}
			elif typeof(boundary) == TYPE_STRING:
				moved = mountain_space.relocate_before(actor.seat_index,boundary)
			if not moved or not passage_valid.call(): return CHOICE_INVALID
			_layout_player_panels()
			_public_result("%s 发动时光交错，插入本轮普通回合。" % actor.player_name)
			if await _learn_steve_skill(actor, "时光交错") == CHOICE_INVALID: return CHOICE_INVALID
			if await _check_tim_breath(actor, "时光交错") == CHOICE_INVALID: return CHOICE_INVALID
			return 0
		)
		if inserted != 0: result.seat = -1; return result
		result.seat = actor.seat_index
		result.accept = true
		return result
	return result

# Existing I01 path remains unchanged when terrain is absent/disabled.
func _choose_ordinary_actor_without_terrain(nominee: int) -> int:
	if _game_over: return -1
	var ledger = turn_manager.rounds
	var anchor: Player = players[nominee] if nominee >= 0 and nominee < players.size() else null
	var candidates: Array = _timeweave_candidates(anchor)
	for actor in candidates:
		if not _has_character_body(actor) or not actor.is_alive() or not _timeweave_candidate_enabled(actor) \
				or not _skill_active_for_turn(actor, "时光交错") or not ledger.pending_seats().has(actor.seat_index): continue
		# I05l-Q4 A: facedown Sunny Time cannot proactively insert; flips at own position.
		if actor.facedown:
			if actor.seat_index == nominee: return actor.seat_index
			continue
		if ledger.pending_seats().size() == 1: return actor.seat_index
		var generation = _dying_lifecycle_generation
		var revision = turn_manager.get_context_revision()
		var allowed = func():
			return not _game_over and generation == _dying_lifecycle_generation and actor.is_alive() and not actor.facedown \
				and _timeweave_candidate_enabled(actor) and _skill_active_for_turn(actor, "时光交错") \
				and revision == turn_manager.get_context_revision() and ledger == turn_manager.rounds \
				and ledger.current().get("seat", -1) == nominee
		var choice: int
		if _timeweave_choice_override.is_valid(): choice = await _timeweave_choice_override.call(actor, nominee)
		elif not _is_human(actor): choice = 0 if SunnyTimePolicy.should_insert_timeweave(_ai_observation(actor), false) else 1
		else:
			_set_input_player(actor)
			choice = await _show_choice_popup("【时光交错】本轮是否现在行动？", ["现在行动", "不插入，继续等待"], allowed, false)
		if choice == CHOICE_INVALID or not allowed.call(): return -1
		if choice == 0:
			if actor.seat_index != nominee:
				var tw_res: int = await _run_steve_borrowed_effect(actor, "时光交错", func() -> int:
					ledger.relocate_before(actor.seat_index, nominee)
					_layout_player_panels()
					_public_result("%s 发动时光交错，插入本轮普通回合。" % actor.player_name)
					if await _learn_steve_skill(actor, "时光交错") == CHOICE_INVALID: return CHOICE_INVALID
					if await _check_tim_breath(actor, "时光交错") == CHOICE_INVALID: return CHOICE_INVALID
					return 0
				)
				if tw_res != 0: return -1
			return actor.seat_index
		# Q2: even at its own position, no reply means continue postponing.
		if actor.seat_index == nominee: return ledger.next_pending_except(nominee)
	return nominee

# 【劣马】虚拟坐骑仅针对持有者，不修正两名非持有者之间的距离。
# 目标持-1劣马时来源视为有-1马；来源持+1劣马时目标视为有+1马。
# 返回 Vector2i(minus, plus)；由 Player.attack_distance_to 调用（玩家是 GameManager 子节点）
func _mule_distance_mod(attacker: Player, target: Player) -> Vector2i:
	if not is_instance_valid(attacker) or not is_instance_valid(target) or attacker == target: return Vector2i.ZERO
	return Vector2i(1 if not target.equipment_nullified() and target.has_mule_minus() else 0,
		1 if not attacker.equipment_nullified() and attacker.has_mule_plus() else 0)

func _get_all_alive_targets(attacker: Player) -> Array[Player]:
	var targets: Array[Player] = []
	for p in _character_targets(attacker):
		# 【下跪】：下跪状态不会成为任何效果的目标
		if p != attacker and p.is_alive() and not _is_kneeling(p):
			targets.append(p)
	return targets

# 【决斗】目标查询：距离 2 内（含马修正；无距离限制规则已作废，2026-08-24 朋友规则修订）
# 【霸王】（杰基·斯特朗）：你的【决斗】无距离限制 → 返回全部存活目标
func _duel_max_distance(attacker: Player) -> int:
	if is_instance_valid(attacker) and attacker.active_phase_dive_mode(turn_manager.turn_id) == 1 and _skill_active_for_turn(attacker, "相位俯冲"):
		return 3
	return 2

func _has_duel_overlord(p: Player) -> bool:
	return p.has_general_skill("杰基·斯特朗") or p.has_steve_borrowed_skill("霸王")

func _get_duel_targets(attacker: Player) -> Array[Player]:
	if _has_duel_overlord(attacker):
		return _get_all_alive_targets(attacker)
	var max_dist = _duel_max_distance(attacker)
	var targets: Array[Player] = []
	for p in _character_targets(attacker):
		# 【下跪】：下跪状态不会成为任何效果的目标
		if p != attacker and p.is_alive() and not _is_kneeling(p) and attacker.attack_distance_to(p) <= max_dist:
			targets.append(p)
	return targets

# ============================
#  目标选择模式
# ============================

func _enter_targeting_mode(sub: CardData.CardSubType):
	_card_target_generation += 1
	_is_targeting = true
	_targeting_card_sub = sub

	# 隐藏常规按钮，显示取消按钮
	_play_btn.visible = false
	_end_play_btn.visible = false
	_cancel_target_btn.visible = true

	_update_debug("请点击一名玩家头像，选择【%s】的目标（或点击「取消选择」）" % CardData.get_type_name(sub))

func _exit_targeting_mode():
	_card_target_generation += 1
	_is_targeting = false
	_targeting_card_sub = -1
	_cancel_target_btn.visible = false
	_play_btn.visible = true
	_end_play_btn.visible = true
	_update_debug("取消目标选择")

# 取消按钮统一处理（普通目标模式 / 铁索连环模式 / 方天画戟多目标模式）
func _on_cancel_target_pressed():
	if _game_over: return
	_card_target_generation += 1
	_play_skill_selection_generation += 1
	# 【是~啊~】：取消目标选择则本张锦囊视为未发动（未流失体力、不消耗手牌）
	_yes_ah_active = false
	_clear_pending_determined_card()
	if _is_spy_targeting:
		_exit_spy_mode()
		return
	if _is_paipian_targeting:
		_exit_paipian_mode()
		return
	if _is_zhuangbi_targeting:
		_exit_zhuangbi_mode()
		_update_debug("取消【装逼】")
		return
	if _is_campus_targeting:
		_is_campus_targeting = false
		_cancel_target_btn.visible = false
		_play_btn.visible = true
		_end_play_btn.visible = true
		_update_debug("取消【校园霸主】")
		return
	if _is_shensu_targeting:
		_is_shensu_targeting = false
		_cancel_target_btn.visible = false
		if _shensu_target_answer != null: _shensu_target_answer.submit(-1)
		_update_debug("取消【神速】杀目标")
		return
	if _is_gay_targeting:
		_is_gay_targeting = false
		_cancel_target_btn.visible = false
		_play_btn.visible = true
		_end_play_btn.visible = true
		_update_debug("取消【Gay】")
		return
	if _is_lanzhonghou_targeting:
		_is_lanzhonghou_targeting = false
		_lanzhonghou_selected.clear()
		_cancel_target_btn.visible = false
		_play_btn.visible = true
		_end_play_btn.visible = true
		_update_debug("取消【没用】")
		return
	if _is_meiyong_targeting:
		_is_meiyong_targeting = false
		_cancel_target_btn.visible = false
		if _meiyong_target_answer != null: _meiyong_target_answer.submit(-1)
		_update_debug("取消【烂忠厚】")
		return
	if _is_sage_targeting:
		_is_sage_targeting = false
		_cancel_target_btn.visible = false
		_play_btn.visible = true
		_end_play_btn.visible = true
		_update_debug("取消【贤者的加护】拼点")
		return
	if _is_iron_chain_targeting:
		_is_iron_chain_targeting = false
		_iron_chain_targets.clear()
		_cancel_target_btn.visible = false
		_play_btn.visible = true
		_end_play_btn.visible = true
		_update_debug("取消【铁索连环】")
		return
	if _is_multi_targeting:
		_exit_multi_target_mode()
		_update_debug("取消【方天画戟】多目标出杀")
		return
	_exit_targeting_mode()

# ============================
#  方天画戟：多目标选择模式
# ============================

func _enter_multi_target_mode(sub: CardData.CardSubType):
	_is_multi_targeting = true
	_targeting_card_sub = sub
	_multi_targets.clear()

	_play_btn.visible = false
	_end_play_btn.visible = false
	_cancel_target_btn.visible = true
	_confirm_target_btn.visible = true
	_confirm_target_btn.disabled = true
	_confirm_target_btn.text = "确认出牌（0 名目标）"

	_update_debug("【方天画戟】：请点击攻击范围内的角色作为目标（可多选，点已选角色取消），选好后点击「确认出牌」")

func _exit_multi_target_mode():
	_is_multi_targeting = false
	_multi_targets.clear()
	_targeting_card_sub = -1
	_cancel_target_btn.visible = false
	_confirm_target_btn.visible = false
	_play_btn.visible = true
	_end_play_btn.visible = true

# 方天画戟：点击角色头像 toggle 加入/移除目标
func _on_multi_target_click(target: Player):
	var attacker = _play_actor()
	if not _get_strike_targets(attacker).has(target): return

	if target == attacker:
		_update_debug("不能选择自己作为目标")
		return
	if not target.is_alive():
		_update_debug("目标已阵亡")
		return
	# 【下跪】：下跪状态不会成为任何效果的目标（方天画戟多目标同样生效）
	if _is_kneeling(target):
		_update_debug("%s 处于【下跪】状态，不能成为目标！" % target.player_name)
		return
	# 【藤甲】：你不能成为【杀】的目标（方天画戟多目标同样生效）
	if target.effective_armor() == CardData.CardSubType.TENGJIA:
		_update_debug("%s 的【藤甲】：不能成为【杀】的目标！" % target.player_name)
		return
	# 【觉醒】选择1：不能成为【杀】的目标（方天画戟多目标同样生效）
	if _awake_blocks(target, 1):
		_update_debug("%s 的【觉醒】：不能成为【杀】的目标！" % target.player_name)
		return
	# 【裸奔】：凯文·罗本装备区无装备时不能成为【杀】的目标（方天画戟多目标同样生效）
	if _is_bare_running(target):
		_update_debug("%s 的【裸奔】：装备区没有装备，不能成为【杀】的目标！" % target.player_name)
		return
	# 方天画戟限攻击范围内（与麒麟弓互斥，不受其加成）
	if not attacker.can_attack(target):
		var dist = attacker.attack_distance_to(target)
		_update_debug("%s 距离 %s 为 %d，超出攻击距离 1！" % [attacker.player_name, target.player_name, dist])
		return

	if _multi_targets.has(target):
		_multi_targets.erase(target)
		_update_debug("已取消选择 %s（当前 %d 名目标）" % [target.player_name, _multi_targets.size()])
	else:
		_multi_targets.append(target)
		_update_debug("已选择 %s（当前 %d 名目标）" % [target.player_name, _multi_targets.size()])

	_confirm_target_btn.text = "确认出牌（%d 名目标）" % _multi_targets.size()
	_confirm_target_btn.disabled = _multi_targets.is_empty()

# 方天画戟：确认出牌
func _on_confirm_multi_target():
	if _game_over: return
	if _is_spy_targeting:
		await _on_confirm_spy()
		return
	if _is_paipian_targeting:
		await _on_confirm_paipian()
		return
	if _is_zhuangbi_targeting:
		await _on_confirm_zhuangbi()
		return
	if _multi_targets.is_empty():
		return
	var targets = _multi_targets.duplicate()
	var sub = _targeting_card_sub
	_exit_multi_target_mode()
	var generation = _card_target_generation
	var lifecycle = _dying_lifecycle_generation
	var revision = turn_manager.get_context_revision()
	await execute_multi_strike(targets, sub)
	if generation != _card_target_generation or lifecycle != _dying_lifecycle_generation or revision != turn_manager.get_context_revision(): return
	_clear_pending_determined_card()

# ============================
#  【贤者的加护】激活拼点（入口：详情弹窗装备区点击）
# ============================

# 从详情弹窗发动：检查条件后进入拼点目标选择模式
func _on_detail_equip_clicked(sub: CardData.CardSubType, owner_player: Player):
	if sub != CardData.CardSubType.SAGE_PROTECTION:
		return
	var p = _play_actor()
	if owner_player != p or not _is_human(p):
		_update_debug("只有装备者本人（你）能发动【贤者的加护】")
		return
	if turn_manager.current_phase != TurnManager.Phase.PLAY:
		_update_debug("只能在出牌阶段发动【贤者的加护】")
		return
	# 关闭详情弹窗
	for child in _detail_popup_root.get_children():
		child.queue_free()
	_detail_popup_root.visible = false
	_start_sage_ping_mode(p)

func _start_sage_ping_mode(p: Player):
	if p.effective_armor() != CardData.CardSubType.SAGE_PROTECTION or p.sage_activated:
		_update_debug("【贤者的加护】未装备或已激活")
		return
	if p.hand_size() <= 0:
		_update_debug("没有手牌可弃置")
		return
	_card_target_generation += 1
	_is_sage_targeting = true
	_play_btn.visible = false
	_end_play_btn.visible = false
	_cancel_target_btn.visible = true
	_update_debug("【贤者的加护】：请点击一名角色进行拼点（需弃置一张手牌，赢则获得贤者标记）")

# 拼点目标点击（任意其他存活角色，无距离限制）
func _on_sage_target_click(target: Player):
	var p = _play_actor()
	if not _is_sage_targeting or not _can_use_play_skill(p) or not _has_character_body(target) or target == p or not target.is_alive() \
		or _is_kneeling(target) or not _can_target_body(p, target):
		_update_debug("目标无效")
		return
	_is_sage_targeting = false
	_cancel_target_btn.visible = false
	var generation = _card_target_generation
	var lifecycle = _dying_lifecycle_generation
	var revision = turn_manager.get_context_revision()
	await _sage_ping(p, target)
	if generation != _card_target_generation or lifecycle != _dying_lifecycle_generation or revision != turn_manager.get_context_revision(): return
	_restore_play_skill_buttons()
	_sync_all_ui()

# 核心拼点：弃一张手牌 → 与目标拼点（平局继续直到分出胜负）→ 赢则 +1 贤者标记；3 标记激活
func _sage_ping(wearer: Player, target: Player) -> bool:
	if wearer.effective_armor() != CardData.CardSubType.SAGE_PROTECTION or wearer.sage_activated:
		return false
	if wearer.hand_size() <= 0:
		return false
	if target == wearer or not target.is_alive() or _is_kneeling(target) or not _can_target_body(wearer, target):
		return false
	var original = wearer.get_equipment_card("armor")
	var revision = turn_manager.get_context_revision()
	var lifecycle = _dying_lifecycle_generation
	var valid = func():
		return not _game_over and revision == turn_manager.get_context_revision() \
			and lifecycle == _dying_lifecycle_generation and _has_character_body(wearer) and _has_character_body(target) \
			and wearer.is_alive() and target != wearer and target.is_alive() \
			and not _is_kneeling(target) and _can_target_body(wearer, target) \
			and wearer.get_equipment_card("armor") == original \
			and wearer.effective_armor() == CardData.CardSubType.SAGE_PROTECTION and not wearer.sage_activated
	if not await _select_hand_discard(wearer, 1, false, valid):
		return false
	_update_debug("%s 弃置一张手牌，与 %s 进行拼点（【贤者的加护】）" % [wearer.player_name, target.player_name])
	var r = await _do_ping_dian(wearer, target, valid)
	if r == RPS_INVALID or not valid.call():
		return false
	if r == RPS_WIN:
		wearer.sage_tokens += 1
		_public_result("%s 赢得拼点，获得 1 个贤者标记（%d/3）" % [wearer.player_name, wearer.sage_tokens])
		if wearer.sage_tokens >= 3:
			wearer.sage_tokens = 0
			wearer.sage_activated = true
			_update_debug("【贤者的加护】激活！%s 获得保命能力：即将死亡时可弃置所有牌，复原武将牌并摸四张牌" % wearer.player_name)
	else:
		_public_result("%s 拼点失败，未获得贤者标记" % wearer.player_name)
	_sync_all_ui()
	return r == RPS_WIN

# ============================
#  出牌逻辑
# ============================

func _has_play_card(p: Player, sub: CardData.CardSubType) -> bool:
	if _pending_determined_card != null:
		return _pending_determined_card.sub_type == sub and p.determined_cards.has(_pending_determined_card)
	return HandPayment.has_card(p, sub)

# 统一主动出牌支付：普通声明仍从 hand 取同类型/任意牌；点击已确定牌时只接受并移除该原对象。
func _take_play_card(p: Player, sub: CardData.CardSubType) -> CardBase:
	if p.philipp_sealed: return null
	if _pending_determined_card == null:
		return HandPayment.take_card(p, sub)
	var selected := _pending_determined_card
	if selected.sub_type != sub or not p.determined_cards.has(selected):
		return null
	p.determined_cards.erase(selected)
	_pending_determined_card = null
	return selected

# 武器/防具替换的防御性回装凭据；任意牌失败后必须仍是任意牌。
func _equipment_payment_receipt(p: Player, sub: CardData.CardSubType, use_pending: bool = true) -> Dictionary:
	if use_pending and _pending_determined_card != null:
		var index = p.determined_cards.find(_pending_determined_card)
		if index < 0 or _pending_determined_card.sub_type != sub:
			return {}
		return {"zone": p.determined_cards, "index": index, "blank": false, "pending": _pending_determined_card}
	var selected = HandPayment._find_player_card(p, sub, false)
	if selected.is_empty():
		return {}
	var zone: Array[CardBase] = selected.cards
	return {"zone": zone, "index": selected.index, "blank": zone[selected.index] == null, "pending": null}

# EQ-04：名称占用不妨碍未弃置的同一原牌再装备；任意牌或另一具体牌不能新造同名。
func _can_play_equipment_instance(p: Player, sub: CardData.CardSubType, use_pending: bool = true) -> bool:
	if not equipment_pool.is_claimed(sub):
		return true
	var receipt = _equipment_payment_receipt(p, sub, use_pending)
	if receipt.is_empty() or receipt.blank:
		return false
	var zone: Array[CardBase] = receipt.zone
	var card: CardBase = zone[receipt.index]
	return equipment_pool.is_claimed_original(sub, card) and not deck._discard.has(card)

func _restore_equipment_payment(receipt: Dictionary, card: CardBase):
	var zone: Array[CardBase] = receipt.zone
	zone.insert(mini(receipt.index, zone.size()), null if receipt.blank else card)
	if receipt.pending != null:
		_pending_determined_card = receipt.pending

# The paid equipment can trigger a nested effect before its slot changes.
# Keep the old equipment active during that window and never overwrite a new
# occupant that arrived during the nested effect.
func _prepare_heinrich_equipment(p: Player, card: CardBase, slot: String, previous_sub: int = -1,
		previous_card: CardBase = null) -> Dictionary:
	if not p.has_heinrich_meme():
		return {"proceed": true, "action": null}
	var action = _record_card_action(p, card)
	var result = await _before_heinrich_card_effect(action, card.sub_type)
	if result == CHOICE_INVALID:
		deck.discard(card)
		_abandon_card_actions([action])
		return {"proceed": false}
	var name_conflict = not Player.MOUNT_SLOTS.has(slot) and equipment_pool.is_claimed(card.sub_type) \
		and not equipment_pool.is_claimed_original(card.sub_type, card)
	if not p.is_alive() or name_conflict or p.equipment.get(slot, -1) != previous_sub \
			or p.get_equipment_card(slot) != previous_card:
		deck.discard(card)
		_complete_card_actions([action])
		return {"proceed": false}
	return {"proceed": true, "action": action}

# 确认窗口返回后才检查原装备与行动，再取手牌；落位成功后才弃旧牌并登记新名。
func _replace_play_equipment_if_current(p: Player, slot: String, sub: CardData.CardSubType,
		old_sub: CardData.CardSubType, old_card: CardBase, context_revision: int) -> bool:
	if _game_over or not p.is_alive() or not turn_manager.can_play_card() \
			or _play_actor() != p \
			or turn_manager.get_context_revision() != context_revision \
			or p.equipment.get(slot, -1) != old_sub or p.get_equipment_card(slot) != old_card \
			or not _can_play_equipment_instance(p, sub):
		return false
	return await _pay_and_place_equipment(p, slot, sub, old_sub, old_card)

func _pay_and_place_equipment(p: Player, slot: String, sub: CardData.CardSubType,
		old_sub: int, old_card: CardBase, use_pending: bool = true) -> bool:
	var receipt = _equipment_payment_receipt(p, sub, use_pending)
	if receipt.is_empty():
		return false
	var incoming = _take_play_card(p, sub) if use_pending else HandPayment.take_card(p, sub)
	if incoming == null:
		return false
	var prepared = await _prepare_heinrich_equipment(p, incoming, slot, old_sub, old_card)
	if not prepared.proceed: return false
	var removed = p.remove_equipment(slot)
	if not p.equip_card_to_slot(slot, incoming):
		if old_sub == CardData.CardSubType.HIDDEN_EQUIPMENT:
			if removed != null:
				p.equip_hidden_card_to_slot(slot, removed)
			else:
				p.equipment[slot] = old_sub
		elif removed != null:
			p.equip_card_to_slot(slot, removed)
		_restore_equipment_payment(receipt, incoming)
		_abandon_card_actions([prepared.action])
		return false
	if removed != null:
		deck.discard(removed)
	var action: CardActionEvent = prepared.action
	if action == null: action = _record_card_action(p, incoming)
	if not Player.MOUNT_SLOTS.has(slot): _claim_equipment_name(sub, incoming)
	if await _await_hand_awakening(p) == CHOICE_INVALID:
		_abandon_card_actions([action])
		return false
	_complete_card_actions([action])
	return true

func _clear_pending_determined_card():
	_pending_determined_card = null

# 仅在具体规则入口确认使用/打出后调用，不能放进通用取牌/弃牌函数。
func _record_card_action(p: Player, card: CardBase, kind: CardActionEvent.Kind = CardActionEvent.Kind.USE,
		from_hand: bool = true, is_virtual: bool = false, declared_targets: Array = []) -> CardActionEvent:
	_card_action_serial += 1
	var event = CardActionEvent.new(_card_action_serial, turn_manager, p, card, kind, from_hand, is_virtual)
	event.actor_key = ActorIdentity.key_for(players, unit_registry, p)
	if kind == CardActionEvent.Kind.USE and typeof(event.actor_key) == TYPE_STRING:
		var unit_targets: Array[Player] = []
		# Q51: counters/redirects never reveal R, even if a caller supplies
		# the protected/countered role. Keep the USE serial, not those targets.
		if card.sub_type not in [CardData.CardSubType.NULLIFICATION, CardData.CardSubType.SACRIFICE]:
			unit_targets.assign(declared_targets)
		fire_dragon_state.record_use(event.actor_key, event.id, unit_targets)
	_pending_card_actions[event.id] = {"event": event, "actor": p, "generation": _dying_lifecycle_generation}
	if p.has_steve_borrowed_skill("玩烂梗") and _skill_active_for_turn(p, "玩烂梗"):
		_pending_card_actions[event.id]["borrowed_meme_at_use"] = true
	var name = "暗置" + card.hidden_category if card.sub_type == CardData.CardSubType.HIDDEN_EQUIPMENT else card.card_name
	_history_event("response" if kind == CardActionEvent.Kind.RESPONSE else "use", "%s %s【%s】%s" % [p.player_name,
		"打出" if kind == CardActionEvent.Kind.RESPONSE else "使用", name, "（虚拟）" if is_virtual else ""], p, [], {"action": event.id, "card": name, "virtual": is_virtual})
	_apply_farming_card_action(p, event)
	card_action_committed.emit(event)
	return event

# Phillip's confirmation and the remaining response rules belong to this
# committed card, including every target of the same card.
func _before_philipp_english(action: CardActionEvent, effective: int, targets: Array = [], damage: int = 1) -> int:
	return await _run_steve_borrowed_effect(action.actor_body, "日式英语", _before_philipp_english_effect.bind(action, effective, targets, damage))

func _before_philipp_english_effect(action: CardActionEvent, effective: int, targets: Array = [], damage: int = 1) -> int:
	if effective in CardSelector.EQUIP_WEAPON or effective in CardSelector.EQUIP_ARMOR:
		return 0
	var p = action.actor_body
	if not p.has_philipp_english() or not p.is_alive() or action.kind != CardActionEvent.Kind.USE:
		return 0
	var ledger = turn_manager.rounds
	if ledger == null or ledger.round_id <= 0 or p.philipp_english_round == ledger.round_id:
		return 0
	var played_round = ledger.round_id
	var revision = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	var reset = p.general_reset_revision
	var current = func():
		return not _game_over and turn_manager.same_effect_context(revision) and generation == _dying_lifecycle_generation \
			and ledger == turn_manager.rounds and played_round == ledger.round_id
	var allowed = func():
		return current.call() and p.is_alive() and p.has_philipp_english() and reset == p.general_reset_revision \
			and _skill_active_for_turn(p, "日式英语") \
			and p.philipp_english_round != played_round and _pending_card_actions.get(action.id, {}).get("event") == action
	if not allowed.call(): return 0
	var previous = _input_seat
	var answer: int
	if _is_human(p):
		_set_input_player(p)
		answer = await _show_choice_popup("【日式英语】是否禁止响应本张【%s】？" % CardData.get_type_name(effective), ["发动日式英语"], allowed)
	else:
		if targets.size() != 1 or effective not in [CardData.CardSubType.STRIKE, CardData.CardSubType.FIRE_STRIKE,
				CardData.CardSubType.THUNDER_STRIKE, CardData.CardSubType.DUEL]:
			return 0
		var key = ActorIdentity.key_for(players, unit_registry, targets[0])
		answer = await _choose_ai_response(p, "philipp_english", [0], {"targets": [key], "damage": damage})
	if not current.call(): return CHOICE_INVALID
	_input_seat = previous
	if answer == 0 and allowed.call():
		var ei_eng = await _check_confirmed_skill_ei(p, "日式英语", allowed)
		if ei_eng == CHOICE_INVALID: return CHOICE_INVALID
		if ei_eng == 0 and allowed.call():
			p.philipp_english_round = played_round
			action.philipp_unrespondable = true
			_history_event("skill", "%s 发动【日式英语】" % p.player_name, p, [], {"action": action.id})
			if await _check_tim_breath(p, "日式英语", targets) == CHOICE_INVALID: return CHOICE_INVALID
	return 0

func _is_philipp_unrespondable(actions: Array[CardActionEvent]) -> bool:
	return not actions.is_empty() and actions[0].philipp_unrespondable

func _heinrich_meme_targets(actor: Player) -> Array[Player]:
	var anchor = _retained_effect_anchor(actor)
	var targets: Array[Player] = []
	for target in _character_order_from(actor):
		if target != actor and target.is_alive() and not _is_kneeling(target) \
				and _can_target_body(actor, target) and _mountain_effect_reaches(anchor, target):
			targets.append(target)
	return targets

# Count only at the accepted effect boundary. Immediate tricks reach here
# after all Prep replacements, while responses and Strikes already know their name.
func _before_heinrich_card_effect(action: CardActionEvent, effective: CardData.CardSubType, self_rescue_peach: bool = false) -> int:
	if not _pending_steve_prep_learners.is_empty():
		if await _flush_steve_prep_learners() == CHOICE_INVALID:
			return CHOICE_INVALID
	if not _pending_tim_farming_gains.is_empty():
		if await _flush_tim_farming_gains() == CHOICE_INVALID:
			return CHOICE_INVALID
	var actor = action.actor_body
	if not is_instance_valid(actor) or not actor.has_heinrich_meme():
		return 0
	var can_offer = func():
		return _has_character_body(actor) and actor.has_heinrich_meme() and _skill_active_for_turn(actor, "玩烂梗") \
			and (actor.is_alive() or (self_rescue_peach and actor.is_dying()))
	if not can_offer.call(): return 0
	var pending = _pending_card_actions.get(action.id, {})
	if pending.is_empty() or pending.get("meme_counted", false):
		return 0
	if actor.has_steve_borrowed_skill("玩烂梗") and not pending.get("borrowed_meme_at_use", false):
		return 0
	var generation = _dying_lifecycle_generation
	var revision = turn_manager.get_context_revision()
	if pending.generation != generation or action.turn_id != turn_manager.turn_id:
		return CHOICE_INVALID
	pending["meme_counted"] = true
	if not actor.heinrich_meme_counter.record(action.turn_id, effective):
		return 0
	var reset_revision = actor.general_reset_revision
	var context_valid = func():
		return not _game_over and generation == _dying_lifecycle_generation and turn_manager.same_effect_context(revision)
	var offer_valid = func():
		return context_valid.call() and can_offer.call() and reset_revision == actor.general_reset_revision
	var previous_input = _input_seat
	var human = _is_human(actor)
	var answer: int
	if human:
		_set_input_player(actor)
		answer = await _show_choice_popup("是否发动【玩烂梗】？", ["发动玩烂梗"], offer_valid)
	else:
		var targets = _heinrich_meme_targets(actor).map(func(body): return ActorIdentity.key_for(players, unit_registry, body))
		answer = await _choose_ai_response(actor, "heinrich_meme", [0], {"targets": targets})
	if answer != 0 or not offer_valid.call():
		if context_valid.call(): _input_seat = previous_input
		return 0 if context_valid.call() else CHOICE_INVALID
	return await _run_steve_borrowed_effect(actor, "玩烂梗",
		_resolve_heinrich_meme.bind(actor, offer_valid, context_valid, human, previous_input))

func _resolve_heinrich_meme(actor: Player, offer_valid: Callable, context_valid: Callable,
		human: bool, previous_input: int) -> int:
	var ei_meme = await _check_confirmed_skill_ei(actor, "玩烂梗", offer_valid)
	if ei_meme == CHOICE_INVALID or not context_valid.call():
		if context_valid.call(): _input_seat = previous_input
		return CHOICE_INVALID
	if ei_meme == 1 or not offer_valid.call():
		_input_seat = previous_input
		return 0
	actor.heinrich_meme_uses += 1
	var rounds = 1
	var level_uses = actor.heinrich_meme_uses
	while level_uses % 3 == 0:
		var answer := 0
		if human:
			answer = await _show_choice_popup("【玩烂梗】：是否追加第%d轮伤害？" % (rounds + 1), ["追加一轮"], offer_valid)
		if answer == CHOICE_INVALID:
			if context_valid.call(): _input_seat = previous_input
			return 0 if context_valid.call() else CHOICE_INVALID
		if answer != 0: break
		# Each bonus belongs to the next tier; it never increments its parent.
		var bonus_index = rounds - 1
		if bonus_index == actor.heinrich_meme_bonus_uses.size():
			actor.heinrich_meme_bonus_uses.append(0)
		actor.heinrich_meme_bonus_uses[bonus_index] += 1
		level_uses = actor.heinrich_meme_bonus_uses[bonus_index]
		rounds += 1
	_input_seat = previous_input
	_public_result("%s 发动【玩烂梗】：共结算%d轮" % [actor.player_name, rounds])
	var targets = _heinrich_meme_targets(actor)
	if await _check_tim_breath(actor, "玩烂梗", targets) == CHOICE_INVALID or not context_valid.call(): return CHOICE_INVALID
	for _round_index in rounds:
		for target in targets:
			if not context_valid.call(): return CHOICE_INVALID
			if not _has_character_body(target) or not target.is_alive(): continue
			var source = null if actor.is_dead() else actor
			var damage = await _deal_damage_result(source, target, 1, EffectChain.DamageType.PHYSICAL)
			if damage.invalidated or not context_valid.call():
				if context_valid.call(): _input_seat = previous_input
				return CHOICE_INVALID
	_input_seat = previous_input
	return 0

func _has_farming_skill(p: Player) -> bool:
	return _david_rules_enabled and is_instance_valid(p) and (p.has_general_skill("大卫·法米尔") or p.has_steve_borrowed_skill("种田"))

func _has_wrestling_owner(p: Player) -> bool:
	return _david_rules_enabled and is_instance_valid(p) and (p.has_general_skill("大卫·法米尔") or p.has_steve_borrowed_skill("我要跟你摔角"))

func _has_wrestling_skill(p: Player) -> bool:
	return _wrestling_rules_enabled and _has_wrestling_owner(p)

func _apply_farming_card_action(p: Player, event: CardActionEvent) -> void:
	# Q1: committed, before responses, rather than Leo's completion boundary.
	# This hook is invoked once by _record_card_action, never by completion/replay.
	if not _has_farming_skill(p) or p.is_dead() or not _has_character_body(p): return
	if not _skill_active_for_turn(p, "种田"): return
	if event.actor_body != p or typeof(event.actor_key) != TYPE_INT or typeof(event.turn_owner_key) != TYPE_INT: return
	if event.actor_key != p.seat_index or event.actor_key != event.turn_owner_key: return
	if not event.from_hand or event.is_virtual: return
	if event.kind not in [CardActionEvent.Kind.USE, CardActionEvent.Kind.RESPONSE]: return
	if p.farm_action_turn != event.turn_id:
		p.farm_action_turn = event.turn_id
		p.farm_hand_actions = 0
	p.farm_hand_actions += 1
	if p.farm_hand_actions % 2 == 0:
		p.farm_empty_fields += 1
		_pending_tim_farming_gains.append(p)
		_public_result("%s 发动【种田】：获得1块空田（空田%d，好田%d）" % [p.player_name, p.farm_empty_fields, p.farm_good_fields])

func _complete_card_actions(events: Array):
	var completed: Array[CardActionEvent] = []
	for event in events:
		if not event is CardActionEvent or not _pending_card_actions.has(event.id): continue
		var receipt: Dictionary = _pending_card_actions[event.id]
		if receipt.event != event: continue
		_pending_card_actions.erase(event.id)
		if receipt.generation != _dying_lifecycle_generation or not is_instance_valid(receipt.actor): continue
		if ActorIdentity.key_for(players, unit_registry, receipt.actor) == null: continue
		if event.settlement_completed: continue
		event.settlement_completed = true
		if event.sub_type == CardData.CardSubType.SACRIFICE and not event.is_virtual:
			_last_completed_sacrifice = event
		else:
			_last_completed_sacrifice = null
		_apply_prep_card_action(receipt.actor, event)
		completed.append(event)
	# 全批计数先完成，再通知观察者；无懈链迁移可共用该批量边界。
	for event in completed:
		_history_event("completed", "%s 的【%s】结算完成" % [event.actor_body.player_name,
			"暗置" + event.card.hidden_category if event.sub_type == CardData.CardSubType.HIDDEN_EQUIPMENT else CardData.get_type_name(event.sub_type)], event.actor_body, [], {"action": event.id})
		card_action_completed.emit(event)
	_advance_completed_card_play.call_deferred(turn_manager.get_context_revision(), _dying_lifecycle_generation)

func _advance_completed_card_play(revision: int, generation: int):
	if not turn_manager.current_unit_id.is_empty():
		_advance_retired_unit_play(revision,generation)
		return
	if _game_over or generation != _dying_lifecycle_generation or not turn_manager.same_effect_context(revision): return
	if turn_manager.current_phase != TurnManager.Phase.PLAY or not _pending_card_actions.is_empty() \
			or not _dying_contexts.is_empty() or _play_skill_execution_busy(): return
	var body = _play_actor()
	if body != null and players.has(body) and body.is_dead(): turn_manager.advance_phase()

func _advance_retired_unit_play(revision: int, generation: int):
	if _game_over or generation != _dying_lifecycle_generation or not turn_manager.same_effect_context(revision): return
	if turn_manager.current_unit_id.is_empty() or turn_manager.current_phase != TurnManager.Phase.PLAY or not _pending_card_actions.is_empty(): return
	var body = _play_actor()
	if body != null and (body.is_dead() or body.unit_disappeared): turn_manager.advance_phase()

func _abandon_card_actions(events: Array):
	# 技术失效只释放完成凭据；已成立的USE及已支付原牌不撤销。
	for event in events:
		if not event is CardActionEvent or not _pending_card_actions.has(event.id): continue
		if _pending_card_actions[event.id].event == event:
			_pending_card_actions.erase(event.id)
			_history_event("invalidated", "已支付的用牌结算中断（上下文失效）", null, [], {"action": event.id})

func _has_prep_skill(p: Player) -> bool:
	return p.has_general_skill("里奥·普利威尔") or p.has_steve_borrowed_skill("预习")

func _apply_prep_card_action(p: Player, event: CardActionEvent):
	if not _has_prep_skill(p) or p.is_dead() or not _has_character_body(p) or not _skill_active_for_turn(p, "预习"): return
	if typeof(event.actor_key) != TYPE_INT or typeof(event.turn_owner_key) != TYPE_INT: return
	if event.actor_key != p.seat_index or event.actor_key != event.turn_owner_key: return
	if not event.from_hand or event.is_virtual: return
	if event.kind not in [CardActionEvent.Kind.USE, CardActionEvent.Kind.RESPONSE]: return
	p.prep_tokens += 1
	_public_result("%s 获得1个【预习】标记（共%d个）" % [p.player_name, p.prep_tokens])
	var anchor = _retained_effect_anchor(p)
	var needs_async := false
	for learner in players:
		if learner == p or not learner.has_steve_learning() or _benny_has_skill_loss(learner, "学习") \
				or not _mountain_effect_reaches(anchor, learner):
			continue
		if _needs_async_steve_replace(learner, "预习"):
			needs_async = true
		else:
			_apply_sync_steve_skill_swap(learner, "预习")
	if needs_async and not _pending_steve_prep_learners.has(p):
		_pending_steve_prep_learners.append(p)

func execute_card_on_target(target: Player, sub: CardData.CardSubType):
	if _game_over: return
	var p = _play_actor()
	var action_revision = turn_manager.get_context_revision()
	var action_generation = _dying_lifecycle_generation
	if sub in TARGET_TRICKS and (not can_declare_trick(p, sub, _yes_ah_active) or not get_trick_targets(p, sub).has(target)):
		return
	# 选完目标开始执行：玩家0出牌阶段重置每步倒计时
	_reset_play_countdown_if_p0()
	var card = CardBase.create(sub)

	match sub:
		CardData.CardSubType.STRIKE, CardData.CardSubType.FIRE_STRIKE, CardData.CardSubType.THUNDER_STRIKE:
			if target == null or _awake_blocks(target, 1): return
			card = _take_play_card(p, sub)
			if card == null:
				_update_debug("没有可用的【%s】或任意牌，未使用杀" % CardData.get_type_name(sub))
				return
			if not await _resolve_single_play_strike(p, target, card, true, action_revision, action_generation): return

		CardData.CardSubType.DUEL:
			var actions: Array[CardActionEvent] = []
			if not await _consume_trick(p, CardData.CardSubType.DUEL, actions, [target]):
				return
			var generation = _dying_lifecycle_generation
			var valid = func():
				return not _game_over and generation == _dying_lifecycle_generation \
					and action_revision == turn_manager.get_context_revision() \
					and _has_character_body(p) and _has_character_body(target) and p.is_alive() \
					and target.is_alive() and not _is_kneeling(p) and not _is_kneeling(target)
			var replacements: Array = []
			var roster: Array[Player] = []
			var effect_sub = await _maybe_prep_fixed_effect(p, target, sub, valid, replacements, false, roster)
			await _resolve_prep_effect(p, [target], effect_sub, actions, replacements, valid, action_revision, "", roster)

		CardData.CardSubType.BORROWED_SWORD:
			var generation = _dying_lifecycle_generation
			var weapon = _equipment_resource_for_pick(target, "weapon")
			var actions: Array[CardActionEvent] = []
			if not await _consume_trick(p, sub, actions, [target]): return
			# 第一目标确认时先提供预习；最终借刀才选择第二目标和计数。
			var valid = func():
				return not _game_over and generation == _dying_lifecycle_generation \
					and action_revision == turn_manager.get_context_revision() \
					and _has_character_body(p) and _has_character_body(target) and p.is_alive() and target.is_alive() \
					and not _is_kneeling(p) and not _is_kneeling(target)
			var prep_valid = func():
				return valid.call() and weapon != null and _equipment_resource_for_pick(target, "weapon") == weapon
			var replacements: Array = []
			var roster: Array[Player] = []
			var effect_sub = await _maybe_prep_fixed_effect(p, target, sub, prep_valid, replacements, false, roster)
			await _resolve_prep_effect(p, [target], effect_sub, actions, replacements, valid, action_revision, "", roster)

		CardData.CardSubType.DISMANTLE:
			await _play_steal_card(p, target, false)

		CardData.CardSubType.SNATCH:
			await _play_steal_card(p, target, true)

		CardData.CardSubType.INDULGENCE, CardData.CardSubType.SUPPLY_SHORTAGE, CardData.CardSubType.BURNING_CAMP:
			# 延时锦囊（对目标使用）：进入目标判定区，待其下回合判定阶段结算
			# （闪电不走此路径：只能对自己，由 play_card 直接处理）
			var nullification_count = _sally_response_count(p)
			var virtual_use = _yes_ah_active
			card = await _take_trick_card(p, sub)
			if card == null:
				return
			card.source_seat = p.seat_index
			card.judgment_nullification_count = nullification_count
			if sub == CardData.CardSubType.INDULGENCE: turn_manager.use_card("indulgence")
			elif sub == CardData.CardSubType.SUPPLY_SHORTAGE: turn_manager.use_card("supply_shortage")
			var action = _record_card_action(p, card, CardActionEvent.Kind.USE, not virtual_use, virtual_use, [target])
			if await _before_philipp_english(action, sub) == CHOICE_INVALID \
					or await _before_heinrich_card_effect(action, sub) == CHOICE_INVALID:
				deck.discard(card)
				_abandon_card_actions([action])
				return
			card.judgment_unrespondable = action.philipp_unrespondable
			if not _has_character_body(target) or target.is_dead() or _has_delayed_card(target, sub):
				deck.discard(card)
				_complete_card_actions([action])
				return
			target.judgment_cards.append(card)
			if await _await_hand_awakening(p) == CHOICE_INVALID:
				_abandon_card_actions([action])
				return
			_complete_card_actions([action])
			if not _pending_steve_prep_learners.is_empty():
				await _flush_steve_prep_learners()
			_public_result("%s 对 %s 使用了【%s】，已置入其判定区（下回合判定）" % [p.player_name, target.player_name, CardData.get_type_name(sub)])
			_sync_all_ui()
			if not _steve_review_in_progress and not action.is_virtual and p.has_steve_learning() and _can_use_play_skill(p):
				await _maybe_steve_review_play_card(p, action)


	if not _pending_steve_prep_learners.is_empty():
		await _flush_steve_prep_learners()
	_sync_all_ui()

func _resolve_single_play_strike(p: Player, target: Player, card: CardBase, from_hand: bool,
		revision: int, generation: int) -> bool:
	var sub = card.sub_type
	var declared: Array[Player] = [target]
	turn_manager.use_strike()
	var rage = _rage_bonus(p)
	var base_damage = 1 + p.consume_wine_bonus() + rage
	deck.discard(card)
	var action = _record_card_action(p, card, CardActionEvent.Kind.USE, from_hand, false, declared)
	if await _before_philipp_english(action, sub, declared, base_damage) == CHOICE_INVALID \
			or await _before_heinrich_card_effect(action, sub) == CHOICE_INVALID \
			or await _record_strike_played(p) == CHOICE_INVALID or _game_over \
			or revision != turn_manager.get_context_revision() or generation != _dying_lifecycle_generation:
		_abandon_card_actions([action])
		return false
	_sync_all_ui()
	var element = EffectChain.DamageType.PHYSICAL
	match sub:
		CardData.CardSubType.FIRE_STRIKE:
			element = EffectChain.DamageType.FIRE
		CardData.CardSubType.THUNDER_STRIKE:
			element = EffectChain.DamageType.THUNDER
	var dealt = await _execute_single_strike(p, target, card, sub, element, base_damage, false, declared, true, action.philipp_unrespondable, [], rage)
	if (dealt is int and dealt == CHOICE_INVALID) or revision != turn_manager.get_context_revision():
		_abandon_card_actions([action])
		return false
	if dealt and (_game_over or revision != turn_manager.get_context_revision()
			or await _try_calamity_transfer(p) == CHOICE_INVALID):
		_abandon_card_actions([action])
		return false
	_complete_card_actions([action])
	if not _pending_steve_prep_learners.is_empty():
		await _flush_steve_prep_learners()
	if not _steve_review_in_progress and not action.is_virtual and p.has_steve_learning() and _can_use_play_skill(p):
		await _maybe_steve_review_play_card(p, action)
	return true

var _steve_review_play_target_override: Callable
var _steve_review_in_progress := false

func _steve_review_is_outside_turn(p: Player) -> bool:
	return not turn_manager.current_unit_id.is_empty() or turn_manager.current_player_idx != p.seat_index

# UB-Q27: even before taking the card, a confirmed Review owns its resolution.
func _run_confirmed_steve_review(continuation: Callable) -> Variant:
	if _steve_review_in_progress: return BasicResponseOutcome.DECLINED
	_steve_review_in_progress = true
	var result = await continuation.call()
	_steve_review_in_progress = false
	return result

func _steve_review_targets(p: Player, sub: CardData.CardSubType) -> Array[Player]:
	if sub in [CardData.CardSubType.STRIKE, CardData.CardSubType.FIRE_STRIKE, CardData.CardSubType.THUNDER_STRIKE]:
		return _get_strike_targets(p) if turn_manager.can_play_strike(p.strike_limit()) else []
	if sub in TARGET_TRICKS:
		if p.blocks_delayed_trick(sub): return []
		return get_trick_targets(p, sub) if _trick_quota_available(p, sub) else []
	return []

func _steve_review_play_is_self_legal(p: Player, sub: CardData.CardSubType) -> bool:
	match sub:
		CardData.CardSubType.PEACH:
			return p.hp < p.max_hp
		CardData.CardSubType.WINE:
			return turn_manager.can_play_wine(p.effective_weapon() == CardData.CardSubType.RAGING_AXE, ActorIdentity.key_for(players, unit_registry, p))
		CardData.CardSubType.LIGHTNING:
			return _trick_quota_available(p, sub) and not p.blocks_delayed_trick(sub) and not _has_delayed_card(p, sub)
	return false

func _steve_review_play_is_global_legal(p: Player, sub: CardData.CardSubType) -> bool:
	if sub not in GLOBAL_TRICKS: return false
	if p.blocks_delayed_trick(sub) or not _trick_quota_available(p, sub): return false
	return not _prep_group_scope(p, sub).is_empty()

func _steve_review_play_card_legal(p: Player, card: CardBase) -> bool:
	if card == null or card.sub_type == CardData.CardSubType.HIDDEN_EQUIPMENT: return false
	var slot = CardData.get_equipment_slot_type(card.sub_type)
	if slot in ["weapon", "armor"]: return false
	if slot == "mount": return true
	if _steve_review_play_is_self_legal(p, card.sub_type): return true
	if _steve_review_play_is_global_legal(p, card.sub_type): return true
	return not _steve_review_targets(p, card.sub_type).is_empty()

# UB-Q5/Q69 + I05o-D2: unified out-of-turn active PLAY Review for legal non-weapon/non-armor cards.
func _maybe_steve_review_play_card(p: Player, prior: CardActionEvent = null) -> void:
	var ledger = turn_manager.rounds
	if _steve_review_in_progress or ledger == null or ledger.round_id <= 0:
		return
	if prior != null and not prior.settlement_completed:
		return
	var round_id = ledger.round_id
	var revision = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	var reset = p.general_reset_revision
	var card = deck.discard_top()
	if card == null: return
	var current = func():
		return not _game_over and generation == _dying_lifecycle_generation \
			and turn_manager.same_effect_context(revision) and ledger == turn_manager.rounds \
			and round_id == ledger.round_id and p.general_reset_revision == reset \
			and p.has_steve_learning() and _skill_active_for_turn(p, "复习") \
			and _steve_review_is_outside_turn(p) and _can_use_play_skill(p)
	var available = func(): return current.call() and p.steve_review_round != round_id
	var valid = func():
		return available.call() and deck.discard_top() == card and _steve_review_play_card_legal(p, card)
	if not valid.call(): return
	if CardData.get_equipment_slot_type(card.sub_type) == "mount":
		await _offer_steve_review_mount(p, card, round_id, valid)
		return
	if _steve_review_play_is_self_legal(p, card.sub_type) or _steve_review_play_is_global_legal(p, card.sub_type):
		var previous_input = _input_seat
		var answer := -1
		if _steve_review_override.is_valid():
			answer = await _steve_review_override.call(p, card, valid)
		elif _is_human(p):
			_set_input_player(p)
			answer = await _show_choice_popup("【复习】是否使用弃牌堆顶的【%s】？" % card.card_name, ["复习并使用"], valid)
		else:
			answer = 0 if SteveUbPolicy.should_review_card(_ai_observation(p), card.sub_type, p.seat_index, -1, false) else -1
		if not _game_over and generation == _dying_lifecycle_generation:
			_input_seat = previous_input
		if answer != 0 or not valid.call(): return
		await _run_confirmed_steve_review(_resolve_steve_self_or_global_review.bind(p, card, round_id, revision, valid))
		return
	var candidates = _steve_review_targets(p, card.sub_type)
	if candidates.is_empty(): return
	var previous_input = _input_seat
	var picked := -1
	if _steve_review_play_target_override.is_valid():
		picked = await _steve_review_play_target_override.call(p, card, candidates.duplicate(), valid)
	elif _is_human(p):
		_set_input_player(p)
		var labels = candidates.map(func(target): return target.player_name)
		picked = await _show_choice_popup("【复习】选择使用弃牌堆顶【%s】的目标" % card.card_name, labels, valid)
	else:
		var c_seats: Array[int] = []
		for candidate in candidates:
			var c_key = ActorIdentity.key_for(players, unit_registry, candidate)
			c_seats.append(int(c_key) if typeof(c_key) == TYPE_INT else -1)
		picked = SteveUbPolicy.choose_review_target(_ai_observation(p), card.sub_type, c_seats)
	if not _game_over and generation == _dying_lifecycle_generation:
		_input_seat = previous_input
	if picked < 0 or picked >= candidates.size() or not valid.call(): return
	var target = candidates[picked]
	if not _steve_review_targets(p, card.sub_type).has(target): return
	var steal_zone := ""
	if card.sub_type in [CardData.CardSubType.SNATCH, CardData.CardSubType.DISMANTLE]:
		if _is_human(p):
			var prev_z_input = _input_seat
			_set_input_player(p)
			steal_zone = await _show_zone_picker("获取" if card.sub_type == CardData.CardSubType.SNATCH else "弃置", target, valid)
			if not _game_over and generation == _dying_lifecycle_generation:
				_input_seat = prev_z_input
		else:
			steal_zone = _pick_random_zone(target)
		if steal_zone not in ["hand", "equip", "judgment"] or not valid.call(): return
		if (steal_zone == "hand" and target.hand_size() == 0) \
				or (steal_zone == "equip" and target.get_equip_slots().is_empty()) \
				or (steal_zone == "judgment" and target.judgment_cards.is_empty()):
			return
	await _run_confirmed_steve_review(_resolve_steve_play_review.bind(
		p, target, card, steal_zone, round_id, revision, generation, current, available, valid))

func _offer_steve_review_mount(p: Player, card: CardBase, round_id: int, valid: Callable) -> void:
	var input = _input_seat
	var generation = _dying_lifecycle_generation
	var idx := -1
	if _steve_review_override.is_valid():
		_set_input_player(p)
		idx = await _steve_review_override.call(p, card, valid)
	elif _is_human(p):
		_set_input_player(p)
		idx = await _show_choice_popup("【复习】是否装备弃牌堆顶的【%s】？" % card.card_name, ["复习并装备"], valid)
	else:
		idx = 0 if SteveUbPolicy.should_review_card(_ai_observation(p), card.sub_type, p.seat_index, -1, true) else -1
	if not _game_over and generation == _dying_lifecycle_generation:
		_input_seat = input
	if idx == 0 and valid.call():
		await _run_confirmed_steve_review(_resolve_steve_review_mount.bind(p, card, round_id, valid))

func _resolve_steve_review_mount(p: Player, card: CardBase, round_id: int, valid: Callable) -> void:
	var slot = p.get_free_mount_slot()
	var occupied = {}
	if slot.is_empty():
		for key in p.get_mount_slots():
			occupied[key] = [p.equipment[key], p.get_equipment_card(key)]
		if _is_human(p) or _mount_replace_override.is_valid():
			var prev_slot_input = _input_seat
			_set_input_player(p)
			slot = await _show_mount_replace_picker(p, valid)
			if not _game_over:
				_input_seat = prev_slot_input
		else:
			slot = SteveUbPolicy.choose_review_mount_slot(_ai_observation(p), p.get_mount_slots())
		if not occupied.has(slot): return
	var slot_valid = func(): return valid.call() and [p.equipment.get(slot, -1), p.get_equipment_card(slot)] \
		== occupied.get(slot, [-1, null])
	if not slot_valid.call(): return
	if await _check_christine_ei(p, "复习") != 0 or not slot_valid.call(): return
	if await _check_tim_breath(p, "复习") == CHOICE_INVALID or not slot_valid.call(): return
	if deck.take_discard_top(card) == null: return
	p.steve_review_round = round_id
	_history_event("skill", "%s 发动【复习】" % p.player_name, p)
	var action = _record_card_action(p, card, CardActionEvent.Kind.USE, false, false, [p])
	var revision = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	if await _before_heinrich_card_effect(action, card.sub_type) == CHOICE_INVALID \
			or not turn_manager.same_effect_context(revision) or generation != _dying_lifecycle_generation \
			or not _can_use_play_skill(p) or [p.equipment.get(slot, -1), p.get_equipment_card(slot)] != occupied.get(slot, [-1, null]):
		deck.discard(card)
		_abandon_card_actions([action])
		return
	if occupied.has(slot):
		var replaced = p.replace_mount_card_result(slot, card)
		if replaced.success and replaced.replaced_card != null: deck.discard(replaced.replaced_card)
		elif not replaced.success: deck.discard(card)
	elif not p.equip_card_to_slot(slot, card):
		deck.discard(card)
	_complete_card_actions([action])
	if not _pending_steve_prep_learners.is_empty():
		await _flush_steve_prep_learners()
	_sync_all_ui()

func _resolve_steve_review_delayed_trick(p: Player, target: Player, card: CardBase, revision: int, generation: int) -> void:
	card.source_seat = p.seat_index
	card.judgment_nullification_count = _sally_response_count(p)
	if card.sub_type == CardData.CardSubType.INDULGENCE: turn_manager.use_card("indulgence")
	elif card.sub_type == CardData.CardSubType.SUPPLY_SHORTAGE: turn_manager.use_card("supply_shortage")
	var action = _record_card_action(p, card, CardActionEvent.Kind.USE, false, false, [target])
	if await _before_philipp_english(action, card.sub_type) == CHOICE_INVALID \
			or await _before_heinrich_card_effect(action, card.sub_type) == CHOICE_INVALID \
			or _game_over or not turn_manager.same_effect_context(revision) or generation != _dying_lifecycle_generation:
		deck.discard(card)
		_abandon_card_actions([action])
		return
	card.judgment_unrespondable = action.philipp_unrespondable
	if not _has_character_body(target) or target.is_dead() or _has_delayed_card(target, card.sub_type):
		deck.discard(card)
		_complete_card_actions([action])
		return
	target.judgment_cards.append(card)
	if await _await_hand_awakening(p) == CHOICE_INVALID:
		_abandon_card_actions([action])
		return
	_complete_card_actions([action])
	if not _pending_steve_prep_learners.is_empty():
		await _flush_steve_prep_learners()
	_public_result("%s 发动【复习】对 %s 使用【%s】，已置入其判定区" % [p.player_name, target.player_name, CardData.get_type_name(card.sub_type)])
	_sync_all_ui()

func _resolve_steve_play_review(p: Player, target: Player, card: CardBase, zone: String, round_id: int,
		revision: int, generation: int, current: Callable, available: Callable, valid: Callable) -> void:
	if await _check_christine_ei(p, "复习") != 0 or not valid.call(): return
	var reviewable: Array[CardBase] = []
	if await _check_tim_breath(p, "复习", [], Callable(), reviewable) == CHOICE_INVALID or not available.call():
		return
	# UB-Q26: a dead original target ends Review before taking the card or spending the round.
	if not _has_character_body(target) or not target.is_alive(): return
	var top = deck.discard_top()
	var effective_zone := zone
	if top == card:
		if not valid.call() or not _steve_review_targets(p, card.sub_type).has(target): return
	else:
		if top == null or not reviewable.has(top): return
		match top.sub_type:
			CardData.CardSubType.STRIKE, CardData.CardSubType.FIRE_STRIKE, CardData.CardSubType.THUNDER_STRIKE:
				if not _steve_review_targets(p, top.sub_type).has(target): return
			CardData.CardSubType.DUEL, CardData.CardSubType.SNATCH, CardData.CardSubType.DISMANTLE, \
			CardData.CardSubType.BORROWED_SWORD, CardData.CardSubType.IRON_CHAIN, \
			CardData.CardSubType.INDULGENCE, CardData.CardSubType.SUPPLY_SHORTAGE, CardData.CardSubType.BURNING_CAMP:
				if not _steve_review_targets(p, top.sub_type).has(target): return
				if top.sub_type in [CardData.CardSubType.SNATCH, CardData.CardSubType.DISMANTLE] and effective_zone.is_empty():
					effective_zone = _pick_random_zone(target)
					if effective_zone.is_empty(): return
			CardData.CardSubType.PEACH_GARDEN:
				if not turn_manager.can_use("peach_garden") or not _has_character_body(target) \
						or not target.is_alive() or _is_kneeling(target) \
						or not _can_target_body(p, target) or not _mountain_effect_reaches(_retained_effect_anchor(p), target): return
			_: return
	if deck.take_discard_top(top) == null: return
	p.steve_review_round = round_id
	_history_event("skill", "%s 发动【复习】" % p.player_name, p, [target])
	if top.sub_type in [CardData.CardSubType.STRIKE, CardData.CardSubType.FIRE_STRIKE, CardData.CardSubType.THUNDER_STRIKE]:
		await _resolve_single_play_strike(p, target, top, false, revision, generation)
		return
	if top.sub_type in [CardData.CardSubType.INDULGENCE, CardData.CardSubType.SUPPLY_SHORTAGE, CardData.CardSubType.BURNING_CAMP]:
		await _resolve_steve_review_delayed_trick(p, target, top, revision, generation)
		return
	# UB-Q24/Q25: the new card uses the already selected legal target.
	deck.discard(top)
	var action = _record_card_action(p, top, CardActionEvent.Kind.USE, false, false, [target])
	var actions: Array[CardActionEvent] = [action]
	var replacements: Array = []
	var roster: Array[Player] = []
	var allowed = func():
		return current.call() and _has_character_body(target) and target.is_alive() and not _is_kneeling(target)
	if top.sub_type == CardData.CardSubType.PEACH_GARDEN:
		roster.append(target)
		await _resolve_prep_effect(p, [target], top.sub_type, actions, replacements, allowed, revision, "", roster)
		return
	var effective = await _maybe_prep_fixed_effect(p, target, top.sub_type, allowed, replacements, false, roster)
	await _resolve_prep_effect(p, [target], effective, actions, replacements, allowed, revision, effective_zone, roster)

func _resolve_steve_self_or_global_review(p: Player, card: CardBase, round_id: int, revision: int, valid: Callable) -> void:
	if await _check_christine_ei(p, "复习") != 0 or not valid.call(): return
	# UB-Q28: without an original single target, a replacement ends Review.
	if await _check_tim_breath(p, "复习") == CHOICE_INVALID or not valid.call(): return
	if deck.take_discard_top(card) == null: return
	p.steve_review_round = round_id
	_history_event("skill", "%s 发动【复习】" % p.player_name, p)
	var generation = _dying_lifecycle_generation
	if card.sub_type in GLOBAL_TRICKS:
		deck.discard(card)
		var action = _record_card_action(p, card, CardActionEvent.Kind.USE, false, false, _prep_group_scope(p, card.sub_type))
		await _replace_paid_global(p, card.sub_type, [action], revision)
		return
	if card.sub_type == CardData.CardSubType.LIGHTNING:
		await _resolve_steve_review_delayed_trick(p, p, card, revision, generation)
		return
	if card.sub_type == CardData.CardSubType.WINE:
		turn_manager.use_card("wine")
	deck.discard(card)
	var self_action = _record_card_action(p, card, CardActionEvent.Kind.USE, false, false, [p])
	if await _before_heinrich_card_effect(self_action, card.sub_type) == CHOICE_INVALID \
			or await _await_hand_awakening(p) == CHOICE_INVALID \
			or _game_over or not turn_manager.same_effect_context(revision) or generation != _dying_lifecycle_generation or p.is_dead():
		_abandon_card_actions([self_action])
		return
	if card.sub_type == CardData.CardSubType.WINE:
		_apply_wine_attack_bonus(p)
	else:
		_heal_with_staff(p)
	_complete_card_actions([self_action])
	if not _pending_steve_prep_learners.is_empty():
		await _flush_steve_prep_learners()
	_sync_all_ui()

# 单个目标的杀结算（防具 → 雌雄 → 响应 → 伤害）：单目标杀与【方天画戟】多目标杀共用
# 杀次数/手牌/酒 buff 已在调用方消耗
# 返回 true = 本次结算对目标造成了伤害（供【灾厄剑】转移判定：全部处理完成后再转移）
# 已提交伤害后的选择失效须通知多目标调用者；普通命中/闪仍为bool。
func _execute_single_strike(p: Player, target: Player, card: CardBase, sub: CardData.CardSubType, element: EffectChain.DamageType, base_damage: int, ignore_target_restrictions: bool = false, declared_targets: Array[Player] = [], awakening_target_bound: bool = false, disable_response: bool = false, damage_out: Array = [], rage: int = 0) -> Variant:
	if _game_over or target == null or not target.is_alive():
		return false
	if _is_mountain_body(target) and not _has_damage_target_body(target):
		return false
	# “无论是否合法”只越过选目标限制，不跳过响应和伤害防止。
	if not ignore_target_restrictions and (target.effective_armor() == CardData.CardSubType.TENGJIA \
			or (not awakening_target_bound and _awake_blocks(target, 1)) or _is_bare_running(target) or _is_kneeling(target)):
		return false
	var chain = _new_damage_chain(p, target, card, base_damage, element)
	chain.damage.rage_bonus = rage
	chain.ignore_target_restrictions = ignore_target_restrictions
	chain.declared_targets = declared_targets.duplicate()
	chain.awakening_target_bound = awakening_target_bound
	chain.skip_response = disable_response
	chain.response_callback = _on_chain_response_check.bind(_sally_response_count(p))
	var strike_revision = turn_manager.get_context_revision()
	var strike_generation = _dying_lifecycle_generation
	var result = await chain.start()
	if result == EffectChain.ResponseResult.DODGED:
		var actual = chain.target_player
		_update_debug("%s → %s 被【闪】避" % [p.player_name, actual.player_name])
		if p.is_alive() and actual.is_alive() and p.effective_weapon() == CardData.CardSubType.GUANSHI_AXE \
				and p.mount_count() > 0 and actual.effective_armor() != CardData.CardSubType.QINGGANG_SHIELD:
			var original_weapon = p.get_equipment_card("weapon")
			var choice_valid = func():
				return not _game_over and turn_manager.same_effect_context(strike_revision) \
					and strike_generation == _dying_lifecycle_generation \
					and _has_character_body(p) and p.is_alive() and _has_character_body(actual) and actual.is_alive() \
					and chain.target_player == actual and p.effective_weapon() == CardData.CardSubType.GUANSHI_AXE \
					and p.get_equipment_card("weapon") == original_weapon and p.mount_count() > 0 \
					and actual.effective_armor() != CardData.CardSubType.QINGGANG_SHIELD
			if not choice_valid.call():
				return CHOICE_INVALID
			_set_input_player(p)
			var activate = 1 if not _is_human(p) else await _ask_guanshi(actual.player_name, choice_valid)
			# 原杀已被闪抵消；贯石未有效发动时没有可继续的余伤。
			if activate == CHOICE_INVALID or not choice_valid.call():
				return CHOICE_INVALID
			if activate == 1:
				var slots = p.get_mount_slots()
				var originals: Dictionary = {}
				for candidate in slots:
					originals[candidate] = _guanshi_mount_card(p, candidate)
				_set_input_player(p)
				var slot: String = await _show_mount_discard_picker(p, choice_valid) if _is_human(p) else slots.pick_random()
				if not choice_valid.call() or not originals.has(slot) or originals[slot] == null \
						or _guanshi_mount_card(p, slot) != originals[slot]:
					return CHOICE_INVALID
				var discarded_mount = p.remove_equipment(slot)
				if discarded_mount != null:
					deck.discard(discarded_mount)
				_public_result("%s 发动【贯石斧】：此【杀】依然造成伤害" % p.player_name)
				var hit = _new_damage_chain(p, actual, card, base_damage, element)
				hit.damage.rage_bonus = rage
				hit.damage.original_target = chain.damage.original_target
				hit.skip_response = true
				hit.skip_targeting = true # 同一张杀不重复目标/出闪，伤害窗口仍允许舍己。
				await hit.start()
				await _finish_damage_chain(hit)
				if hit.continuation_invalid:
					return CHOICE_INVALID
				var hit_final = hit.damage.final_damage()
				damage_out.append(hit_final)
				return hit_final.dealt_damage()
		return false
	await _finish_damage_chain(chain)
	if chain.continuation_invalid:
		return CHOICE_INVALID
	var final_rec = chain.damage.final_damage()
	damage_out.append(final_rec)
	return final_rec.dealt_damage()

func _prepare_strike_target(p: Player, target: Player, ignore_restrictions: bool, invalid_out: Array = [], awakening_target_bound: bool = false) -> bool:
	# 【藤甲】：你不能成为【杀】的目标（目标选择已过滤，这里兜底防直调）
	if not ignore_restrictions and target.effective_armor() == CardData.CardSubType.TENGJIA:
		_update_debug("%s 的【藤甲】：不能成为【杀】的目标！" % target.player_name)
		return false
	# 【觉醒】选择1：不能成为【杀】的目标（兜底防直调）
	if not ignore_restrictions and not awakening_target_bound and _awake_blocks(target, 1):
		_update_debug("%s 的【觉醒】：不能成为【杀】的目标！" % target.player_name)
		return false
	# 【裸奔】：凯文·罗本装备区无装备时不能成为【杀】的目标（兜底防直调）
	if not ignore_restrictions and _is_bare_running(target):
		_update_debug("%s 的【裸奔】：装备区没有装备，不能成为【杀】的目标！" % target.player_name)
		return false

	if p == null:
		return true

	# 【烈火盾】vs【寒冰剑】：装备寒冰剑者杀装备烈火盾者 → 双方分别弃置这两张装备，再进行之后的结算
	# 时机在雌雄/响应/伤害之前；装备弃置后寒冰剑的「防止伤害弃两张」不再触发
	if p.effective_weapon() == CardData.CardSubType.ICE_SWORD and target.effective_armor() == CardData.CardSubType.LIEHUO_SHIELD:
		var ice_sword = p.remove_equipment("weapon")
		var fire_shield = target.remove_equipment("armor")
		if ice_sword != null:
			deck.discard(ice_sword)
		if fire_shield != null:
			deck.discard(fire_shield)
		_update_debug("%s 的【寒冰剑】与 %s 的【烈火盾】相撞，双双进入弃牌堆！" % [p.player_name, target.player_name])
		_sync_all_ui()

	# 【青釭盾】vs【青釭剑】：装备青釭剑者杀装备青釭盾者 → 双方分别弃置这两张装备，再进行之后的结算
	if p.effective_weapon() == CardData.CardSubType.QINGGANG_SWORD and target.effective_armor() == CardData.CardSubType.QINGGANG_SHIELD:
		var qinggang_sword = p.remove_equipment("weapon")
		var qinggang_shield = target.remove_equipment("armor")
		if qinggang_sword != null:
			deck.discard(qinggang_sword)
		if qinggang_shield != null:
			deck.discard(qinggang_shield)
		_update_debug("%s 的【青釭剑】与 %s 的【青釭盾】相撞，双双进入弃牌堆！" % [p.player_name, target.player_name])
		_sync_all_ui()

	# 雌雄双股剑：使用【杀】指定异性目标后，可令其选择：弃一张手牌 / 令你摸一张牌
	# 时机在目标响应（出闪）之前，先于伤害结算（与方天画戟互斥武器，正常不会同时触发）
	var homophobia = _heinrich_strike_choice_available(p, target)
	if homophobia or (target.is_alive() and p.has_chixiong_effect() and p.is_opposite_gender_to(target) \
			and target.effective_armor() != CardData.CardSubType.QINGGANG_SHIELD):
		var original_weapon = p.get_equipment_card("weapon")
		var virtual_source = p.has_virtual_chixiong_effect()
		var source_general = p.general_name
		var source_reset = p.general_reset_revision
		var target_reset = target.general_reset_revision
		var genders = [p.gender, target.gender]
		var lifecycle = _dying_lifecycle_generation
		var revision = turn_manager.get_context_revision()
		var hit_valid = func():
			return not _game_over and revision == turn_manager.get_context_revision() \
				and lifecycle == _dying_lifecycle_generation \
				and _has_character_body(target) and target.is_alive()
		var choice_valid = func():
			if not hit_valid.call() or not _has_character_body(p) or not p.is_alive() \
					or p.general_name != source_general or p.general_reset_revision != source_reset \
					or target.general_reset_revision != target_reset or [p.gender, target.gender] != genders:
				return false
			if homophobia: return _heinrich_strike_choice_available(p, target)
			return p.has_chixiong_effect() and p.has_virtual_chixiong_effect() == virtual_source \
				and p.get_equipment_card("weapon") == original_weapon and p.is_opposite_gender_to(target) \
				and target.effective_armor() != CardData.CardSubType.QINGGANG_SHIELD
		var activate = 1
		if _is_human(p):
			_set_input_player(p)
			if homophobia:
				var selection = await _show_choice_popup("对 %s 发动【恐同】？" % target.player_name, ["发动恐同"], choice_valid)
				activate = CHOICE_INVALID if selection == CHOICE_INVALID else int(selection == 0)
			else:
				activate = await _ask_chixiong_activate(target.player_name, choice_valid)
		if not hit_valid.call():
			return false
		if p.is_dead():
			return true # TIME-04：已用杀余伤继续无源，不继续雌雄选择。
		if activate == CHOICE_INVALID or not choice_valid.call():
			invalid_out.append(true)
			return false
		if activate == 1:
			var resolved: Variant
			if homophobia:
				resolved = await _run_steve_borrowed_effect(p, "恐同", _resolve_homophobia.bind(p, target, choice_valid, invalid_out))
				if resolved is int and resolved == CHOICE_INVALID:
					invalid_out.append(true)
					return false
			elif virtual_source:
				resolved = await _run_steve_borrowed_effect(p, "姐贵", _resolve_virtual_jiegui_chixiong.bind(p, target, choice_valid, invalid_out))
				if resolved is int and resolved == CHOICE_INVALID:
					invalid_out.append(true)
					return false
			else:
				resolved = await _resolve_chixiong(p, target, choice_valid, invalid_out)
			if not hit_valid.call():
				return false
			if p.is_dead():
				return true # TIME-04：目标选择期间来源死亡，不吞掉剩余无源伤害。
			if not resolved:
				if invalid_out.is_empty(): invalid_out.append(true)
				return false # Resolver owns pre-confirmation checks; committed reaction may remove the weapon.

	return true

func _resolve_homophobia(p: Player, target: Player, valid: Callable, invalid_out: Array) -> Variant:
	if await _learn_steve_skill(p, "恐同") == CHOICE_INVALID or not valid.call(): return CHOICE_INVALID
	if await _check_tim_breath(p, "恐同", [target]) == CHOICE_INVALID: return CHOICE_INVALID
	return await _resolve_chixiong(p, target, valid, invalid_out, true)

func _resolve_virtual_jiegui_chixiong(p: Player, target: Player, valid: Callable, invalid_out: Array) -> Variant:
	if await _learn_steve_skill(p, "姐贵") == CHOICE_INVALID or not valid.call(): return CHOICE_INVALID
	return await _resolve_chixiong(p, target, valid, invalid_out)

func _heinrich_strike_choice_available(source: Player, target: Player) -> bool:
	# I05f-2-Q3: called after equipment clashes, including during revalidation.
	return source.has_heinrich_homophobia() and source.is_alive() and not source.equipment.has("weapon") \
		and players.has(target) and target.is_alive() and source.gender in ["male", "female"] and source.gender == target.gender

# 【方天画戟】多目标杀：一次打出、逐目标结算。

func execute_multi_strike(targets: Array[Player], sub: CardData.CardSubType):
	if _game_over: return
	targets = targets.duplicate()
	# Freeze qualification for every original recipient before any reward or
	# earlier recipient can cause a nested awakening. New declarations recheck.
	if targets.any(func(target): return target == null or _awake_blocks(target, 1)): return
	var action_revision = turn_manager.get_context_revision()
	var action_generation = _dying_lifecycle_generation
	if targets.is_empty():
		return
	# 方天画戟多目标：选完目标确认出牌后重置每步倒计时
	_reset_play_countdown_if_p0()
	var p = _play_actor()
	var card = _take_play_card(p, sub)
	if card == null:
		_update_debug("没有可用的【%s】或任意牌，未使用多目标杀" % CardData.get_type_name(sub))
		return

	turn_manager.use_strike()
	var base_damage = 1
	var wine_stacks = p.consume_wine_bonus()
	base_damage += wine_stacks
	# 【暴怒】锁定技（布鲁斯·萨维奇）：杀额外造成已损失体力值的伤害
	var rage = _rage_bonus(p)
	base_damage += rage
	deck.discard(card)
	var action = _record_card_action(p, card, CardActionEvent.Kind.USE, true, false, targets)
	if await _before_philipp_english(action, action.sub_type, targets, base_damage) == CHOICE_INVALID \
			or await _before_heinrich_card_effect(action, action.sub_type) == CHOICE_INVALID \
			or await _record_strike_played(p) == CHOICE_INVALID or _game_over \
			or action_revision != turn_manager.get_context_revision() or action_generation != _dying_lifecycle_generation:
		_abandon_card_actions([action])
		return
	_sync_all_ui()

	var element = EffectChain.DamageType.PHYSICAL
	match sub:
		CardData.CardSubType.FIRE_STRIKE:
			element = EffectChain.DamageType.FIRE
		CardData.CardSubType.THUNDER_STRIKE:
			element = EffectChain.DamageType.THUNDER

	var names: Array[String] = []
	for t in targets:
		names.append(t.player_name)
	_update_debug("%s 使用【方天画戟】对 %s 打出【%s】（基础伤害 %d）" % [p.player_name, "、".join(names), CardData.get_type_name(sub), base_damage])

	var dealt_any = false
	for target in targets:
		# 目标可能在前一个目标的结算中阵亡（如铁索传导波及）→ 跳过
		if not target.is_alive():
			_update_debug("%s 已阵亡，跳过" % target.player_name)
			continue
		# 胜负已分：不再结算后续目标
		if _game_over:
			break
		var dealt = await _execute_single_strike(p, target, card, sub, element, base_damage, false, targets, true, action.philipp_unrespondable, [], rage)
		if (dealt is int and dealt == CHOICE_INVALID) or action_revision != turn_manager.get_context_revision():
			_abandon_card_actions([action])
			return
		if dealt:
			dealt_any = true

	# 【灾厄剑】转移：全部目标的伤害都处理完成后，再选择是否转移（双武器假想下语义正确）
	if dealt_any:
		if _game_over or action_revision != turn_manager.get_context_revision():
			_abandon_card_actions([action])
			return
		if await _try_calamity_transfer(p) == CHOICE_INVALID:
			_abandon_card_actions([action])
			return

	_complete_card_actions([action])
	_sync_all_ui()

# 杀、普通伤害与传导共用同一条伤害链。
func _new_damage_chain(source: Player, target: Player, card: CardBase, amount: int, element: EffectChain.DamageType) -> EffectChain:
	var chain = EffectChain.new(source, target, card, EffectChain.EffectType.DAMAGE, amount)
	var generation = _dying_lifecycle_generation
	chain.continuation_allowed = func(): return generation == _dying_lifecycle_generation
	chain.damage_element = element
	chain.scheduler = rule_scheduler
	chain.trigger_callback = _on_chain_trigger
	chain.completion_callback = _resolve_transferred_damage
	return chain

# TIME-02/C04-Q1：原记录先结束，继承来源/渠道/属性和数值，来源修正不重放。
func _resolve_transferred_damage(original: EffectChain) -> void:
	var record = original.damage
	if record.transfer_target == null:
		return
	if _game_over or original.continuation_invalid:
		_abandon_card_actions([record.transfer_action])
		return
	if record.transfer_target.is_dead():
		_complete_card_actions([record.transfer_action])
		return
	record.refresh_source()
	var next = _new_damage_chain(record.source, record.transfer_target, record.card,
		record.transfer_amount, record.element)
	next.skip_targeting = true
	next.skip_response = true
	next.damage.from_strike = record.from_strike
	next.damage.rage_bonus = record.rage_bonus
	next.damage.lieqi_source_bonus_applied = record.lieqi_source_bonus_applied
	next.damage.woman_source_bonus_applied = record.woman_source_bonus_applied
	next.damage.is_chain = record.is_chain
	next.damage.is_transferred = true
	next.damage.source_modifiers_applied = true
	next.damage.prior_sacrifice = record.transfer_action
	record.transferred_damage = next.damage
	record.events.append("damage_transferred")
	await next.start()
	await _finish_damage_chain(next)
	if next.continuation_invalid:
		original.continuation_invalid = true
		_abandon_card_actions([record.transfer_action])
	elif _game_over:
		_abandon_card_actions([record.transfer_action])
	else:
		_complete_card_actions([record.transfer_action])
		_sync_all_ui()

# 伤害提交及濒死/死亡已经完成；此处不再补扣体力或重新套用武器修正。
func _finish_damage_chain(chain: EffectChain):
	if chain.continuation_invalid:
		_abandon_card_actions([chain.damage.transfer_action])
	if _game_over or chain.continuation_invalid or not chain.damage.committed:
		return
	var revision = turn_manager.get_context_revision()
	var actual = chain.target_player
	var source = chain.source_player
	if not chain.damage.is_chain and actual.chained and chain.damage_element != EffectChain.DamageType.PHYSICAL:
		if await _resolve_chain_propagation(source, actual, chain.effect_value, chain.damage_element, chain.damage.from_strike) == CHOICE_INVALID:
			chain.continuation_invalid = true
	# A normally committed terminal result stops subsequent effects; it is not
	# a stale choice or a restart invalidation of already committed damage.
	if _game_over:
		return
	if chain.continuation_invalid or not turn_manager.same_effect_context(revision):
		chain.continuation_invalid = true
		return
	if chain.damage.converted_to_hp_loss: return
	if await _try_calamity_robe_transfer(actual) == CHOICE_INVALID:
		chain.continuation_invalid = true
		return
	if await _try_minus_mule_transfer(actual) == CHOICE_INVALID:
		chain.continuation_invalid = true
		return
	if await _try_plus_mule_transfer(actual) == CHOICE_INVALID:
		chain.continuation_invalid = true
		return
	_sync_all_ui()

func play_card(sub: CardData.CardSubType):
	if _game_over: return
	var p = _play_actor()
	if p.philipp_sealed: return
	var active_trick = sub in TARGET_TRICKS or sub in GLOBAL_TRICKS or sub == CardData.CardSubType.LIGHTNING
	var can_pay_trick_with_hp = active_trick and _pending_determined_card == null and _can_use_yes_ah(p)

	# 【下跪】：无法使用或打出任何牌
	if _is_kneeling(p):
		_update_debug("%s 处于【下跪】状态，无法使用或打出任何牌（可点击头像→技能解除）" % p.player_name)
		return

	if not turn_manager.can_play_card():
		_update_debug("当前不能出牌")
		return
	if p.hand_size() <= 0 and p.determined_cards.is_empty() and _pending_determined_card == null \
			and not can_pay_trick_with_hp and not (sub == CardData.CardSubType.PEACH and can_declare_basic(p, sub)):
		_update_debug("没有手牌了")
		return
	if _pending_determined_card != null and not _has_play_card(p, sub):
		_update_debug("所选的【%s】已不在已确定牌区，未使用其他手牌代替" % CardData.get_type_name(sub))
		return
	if sub in [CardData.CardSubType.PEACH, CardData.CardSubType.WINE, CardData.CardSubType.STRIKE,
			CardData.CardSubType.FIRE_STRIKE, CardData.CardSubType.THUNDER_STRIKE] and not can_declare_basic(p, sub):
		_update_debug("当前不能使用【%s】：检查牌源、次数、体力及合法目标" % CardData.get_type_name(sub))
		return
	if active_trick and not can_declare_trick(p, sub, can_pay_trick_with_hp):
		_update_debug("当前不能使用【%s】：检查牌源、次数与合法目标" % CardData.get_type_name(sub))
		return
	# 每张牌从干净状态开始（【是~啊~】激活标记：选锦囊时设置，消耗锦囊时消费；取消/中止路径由下次出牌重置）
	_yes_ah_active = false

	match sub:
		CardData.CardSubType.STRIKE, CardData.CardSubType.FIRE_STRIKE, CardData.CardSubType.THUNDER_STRIKE:
			if not _has_play_card(p, sub):
				_update_debug("没有可用的【%s】或任意牌" % CardData.get_type_name(sub))
				return
			var strike_limit = p.strike_limit()
			if not turn_manager.can_play_strike(strike_limit):
				if strike_limit == -1:
					_update_debug("一回合内使用【杀】无次数限制")  # 防御：不会走到
				elif strike_limit == 2:
					_update_debug("本回合已使用 2 张【杀】（连弩上限）")
				else:
					_update_debug("一回合只能出一张杀")
				return

			# 检查是否至少有一个可选目标（麒麟弓：杀无距离限制）
			var targets = _get_strike_targets(p)
			if targets.is_empty():
				_update_debug("没有可攻击的目标！")
				return

			# 方天画戟：进入多目标选择模式（攻击范围内任意数量角色）
			if p.effective_weapon() == CardData.CardSubType.FANGTIAN_HALBERD:
				_enter_multi_target_mode(sub)
			else:
				_enter_targeting_mode(sub)

		CardData.CardSubType.IRON_CHAIN:
			if not await _choose_yes_ah_for_play(p, sub): return
			_enter_iron_chain_mode()

		CardData.CardSubType.WINE:
			# 手牌增伤酒每回合限一次，狂暴战斧解除次数限制并允许叠加。
			if not can_declare_basic(p, CardData.CardSubType.WINE):
				_update_debug("本回合已使用过【酒】")
				return
			var used_wine = _take_play_card(p, sub)
			if used_wine == null:
				_update_debug("没有可用的【酒】或任意牌")
				return
			turn_manager.use_card("wine")
			deck.discard(used_wine)
			var action = _record_card_action(p, used_wine, CardActionEvent.Kind.USE, true, false, [p])
			if await _before_heinrich_card_effect(action, sub) == CHOICE_INVALID \
					or await _await_hand_awakening(p) == CHOICE_INVALID:
				_abandon_card_actions([action])
				return
			if p.is_dead():
				_complete_card_actions([action])
				return
			_apply_wine_attack_bonus(p)
			_complete_card_actions([action])
			if not _pending_steve_prep_learners.is_empty():
				await _flush_steve_prep_learners()
			_sync_all_ui()
			_reset_play_countdown_if_p0()
			if not _steve_review_in_progress and not action.is_virtual and p.has_steve_learning() and _can_use_play_skill(p):
				await _maybe_steve_review_play_card(p, action)

		CardData.CardSubType.PEACH:
			if p.hp >= p.max_hp:
				_update_debug("体力已满")
				return
			if _pending_determined_card == null and _can_pay_farming_peach(p):
				var cost = await _choose_farming_peach_payment(p)
				if cost == "field":
					await _pay_farming_peach(p, p, func(): return _can_use_play_skill(p) and can_declare_basic(p, sub))
					_reset_play_countdown_if_p0()
					return
				if cost != "hand": return
			var used_peach = _take_play_card(p, sub)
			if used_peach == null:
				_update_debug("没有可用的【桃】或任意牌")
				return
			deck.discard(used_peach)
			var action = _record_card_action(p, used_peach, CardActionEvent.Kind.USE, true, false, [p])
			if await _before_heinrich_card_effect(action, sub) == CHOICE_INVALID \
					or await _await_hand_awakening(p) == CHOICE_INVALID:
				_abandon_card_actions([action])
				return
			if p.is_dead():
				_complete_card_actions([action])
				return
			var healed = _heal_with_staff(p)
			_update_debug("%s 使用了【桃】，回复 %d 点体力（%d/%d）" % [p.player_name, healed, p.hp, p.max_hp])
			_complete_card_actions([action])
			if not _pending_steve_prep_learners.is_empty():
				await _flush_steve_prep_learners()
			_sync_all_ui()
			_reset_play_countdown_if_p0()
			if not _steve_review_in_progress and not action.is_virtual and p.has_steve_learning() and _can_use_play_skill(p):
				await _maybe_steve_review_play_card(p, action)

		CardData.CardSubType.DODGE:
			_update_debug("【闪】只能在响应阶段使用")
			return

		CardData.CardSubType.NULLIFICATION, CardData.CardSubType.SACRIFICE:
			_update_debug("【%s】只能在响应阶段使用" % CardData.get_type_name(sub))
			return

		CardData.CardSubType.DUEL:
			# 【霸王】（杰基·斯特朗）：每回合可以额外使用一张决斗（上限 2 → 3）
			var duel_limit = 3 if _has_duel_overlord(p) else 2
			if not turn_manager.can_use("duel", duel_limit):
				_update_debug("本回合已使用 %d 次【决斗】" % duel_limit)
				return
			var targets = _get_duel_targets(p)
			if targets.is_empty():
				_update_debug("没有可用的目标！")
				return
			if not await _choose_yes_ah_for_play(p, sub): return
			_enter_targeting_mode(sub)

		CardData.CardSubType.BORROWED_SWORD:
			if not await _choose_yes_ah_for_play(p, sub): return
			_enter_targeting_mode(sub)

		CardData.CardSubType.BARBARIAN_INVASION:
			if not _can_use_attack_aoe(p):
				_update_debug("本回合【南蛮入侵】/【万箭齐发】已达使用上限")
				return
			if not await _choose_yes_ah_for_play(p, sub): return
			await _play_aoe(CardData.CardSubType.STRIKE, "南蛮入侵", "杀")

		CardData.CardSubType.VOLLEY_OF_ARROWS:
			if not _can_use_attack_aoe(p):
				_update_debug("本回合【南蛮入侵】/【万箭齐发】已达使用上限")
				return
			if not await _choose_yes_ah_for_play(p, sub): return
			await _play_aoe(CardData.CardSubType.DODGE, "万箭齐发", "闪")

		CardData.CardSubType.PEACH_GARDEN:
			if not turn_manager.can_use("peach_garden"):
				_update_debug("本回合已使用【桃园结义】")
				return
			if not await _choose_yes_ah_for_play(p, sub): return
			await _play_peach_garden()

		CardData.CardSubType.HARVEST:
			if not turn_manager.can_use("harvest"):
				_update_debug("本回合已使用【五谷丰登】")
				return
			if not await _choose_yes_ah_for_play(p, sub): return
			await _play_harvest()

		CardData.CardSubType.DISARM:
			if not turn_manager.can_use("disarm"):
				_update_debug("本回合已使用【卸甲归田】")
				return
			if not await _choose_yes_ah_for_play(p, sub): return
			await _play_disarm()

		CardData.CardSubType.DISMANTLE:
			# 过河拆桥：无距离限制（每回合与顺手牵羊合计 ≤2）
			if not turn_manager.can_use("steal"):
				_update_debug("本回合【顺手牵羊】/【过河拆桥】已使用 2 次")
				return
			var dis_targets = _get_all_alive_targets(p)
			if dis_targets.is_empty():
				_update_debug("没有可用的目标！")
				return
			if not await _choose_yes_ah_for_play(p, sub): return
			_enter_targeting_mode(sub)

		CardData.CardSubType.SNATCH:
			# 顺手牵羊：距离 1 内（每回合与过河拆桥合计 ≤2）
			if not turn_manager.can_use("steal"):
				_update_debug("本回合【顺手牵羊】/【过河拆桥】已使用 2 次")
				return
			var snatch_targets = _get_attackable_targets(p)
			if snatch_targets.is_empty():
				_update_debug("距离 1 内没有可牵的目标！")
				return
			if not await _choose_yes_ah_for_play(p, sub): return
			_enter_targeting_mode(sub)

		CardData.CardSubType.LIGHTNING:
			# 闪电：只能对自己使用（无目标选择）
			if not p.is_alive():
				_update_debug("你已阵亡，无法使用【闪电】")
				return
			var nullification_count = _sally_response_count(p)
			if not await _choose_yes_ah_for_play(p, sub): return
			var virtual_use = _yes_ah_active
			var card = await _take_trick_card(p, sub)
			if card == null:
				return
			card.source_seat = p.seat_index
			card.judgment_nullification_count = nullification_count
			var action = _record_card_action(p, card, CardActionEvent.Kind.USE, not virtual_use, virtual_use)
			if await _before_philipp_english(action, sub) == CHOICE_INVALID \
					or await _before_heinrich_card_effect(action, sub) == CHOICE_INVALID:
				deck.discard(card)
				_abandon_card_actions([action])
				return
			card.judgment_unrespondable = action.philipp_unrespondable
			if p.is_dead():
				deck.discard(card)
				_complete_card_actions([action])
				return
			p.judgment_cards.append(card)
			if await _await_hand_awakening(p) == CHOICE_INVALID:
				_abandon_card_actions([action])
				return
			_complete_card_actions([action])
			_public_result("%s 对自己使用了【闪电】，已置入判定区（下回合判定）" % p.player_name)
			if not _pending_steve_prep_learners.is_empty():
				await _flush_steve_prep_learners()
			_sync_all_ui()
			_reset_play_countdown_if_p0()
			if not _steve_review_in_progress and not action.is_virtual and p.has_steve_learning() and _can_use_play_skill(p):
				await _maybe_steve_review_play_card(p, action)

		CardData.CardSubType.INDULGENCE:
			# 乐不思蜀：对其他存活角色使用，无距离限制
			var delay_targets = get_trick_targets(p, sub)
			if delay_targets.is_empty():
				_update_debug("没有可用的目标！")
				return
			if not await _choose_yes_ah_for_play(p, sub): return
			_enter_targeting_mode(sub)

		CardData.CardSubType.SUPPLY_SHORTAGE:
			# 兵粮只检自己的距离/延时牌合法性，不借用杀的免疫目标过滤。
			var ss_targets = get_trick_targets(p, sub)
			if ss_targets.is_empty():
				_update_debug("攻击距离 1 内没有可用的目标！")
				return
			if not await _choose_yes_ah_for_play(p, sub): return
			_enter_targeting_mode(sub)

		CardData.CardSubType.BURNING_CAMP:
			# 火烧连营：只能对攻击距离 1 内的角色使用
			var bc_targets = get_trick_targets(p, sub)
			if bc_targets.is_empty():
				_update_debug("攻击距离 1 内没有可用的目标！")
				return
			if not await _choose_yes_ah_for_play(p, sub): return
			_enter_targeting_mode(sub)

		CardData.CardSubType.LIANNU, CardData.CardSubType.ZHUGE_LIANNU, CardData.CardSubType.QINGLONG_BLADE, CardData.CardSubType.ZHANGBA_SPEAR, CardData.CardSubType.CHIXIONG_SHUANGGU, CardData.CardSubType.ICE_SWORD, CardData.CardSubType.QINGGANG_SWORD, CardData.CardSubType.GUDING_BLADE, CardData.CardSubType.GUANSHI_AXE, CardData.CardSubType.QILING_BOW, CardData.CardSubType.POFENG_SPEAR, CardData.CardSubType.FANGTIAN_HALBERD, CardData.CardSubType.FATE_BLADE, CardData.CardSubType.GOU_LIAN_CLAW, CardData.CardSubType.BLOODTHIRSTY_BLADE, CardData.CardSubType.CALAMITY_SWORD, CardData.CardSubType.HEAL_STAFF, CardData.CardSubType.RAGING_AXE, CardData.CardSubType.SOUL_BLADE:
			# 装备武器（全场唯一：每种武器只有一张，装备过即永久占用）
			if not _can_play_equipment_instance(p, sub):
				_update_debug("【%s】名称已占用；只能再装备未弃置的同一原牌" % CardData.get_type_name(sub))
				return
			# 【苕】抢先明置（安普提·斯丢皮得）：暗置同类型装备时，可明置为该装备阻止本次装备
			if not equipment_pool.is_claimed(sub):
				if await _try_sao_preempt(p, sub, "weapon"):
					return
			if not _can_play_equipment_instance(p, sub):
				return
			if p.equipment.has("weapon"):
				var old_weapon = p.equipment["weapon"]
				if old_weapon == sub:
					_update_debug("你已经装备了【%s】" % CardData.get_type_name(sub))
					return
				var old_weapon_card = p.get_equipment_card("weapon")
				var weapon_context = turn_manager.get_context_revision()
				var old_is_hidden = old_weapon == CardData.CardSubType.HIDDEN_EQUIPMENT
				# 已有武器：替换确认（玩家0交互 / AI 直接替换；暗置占位直接替换无需确认）
				if _is_human(p) and not old_is_hidden:
					var valid = func():
						return _can_use_play_skill(p) and weapon_context == turn_manager.get_context_revision() \
							and p.get_equipment_card("weapon") == old_weapon_card and p.get_weapon() == old_weapon
					_set_input_player(p)
					var ok = await _show_weapon_replace_confirm(old_weapon, sub, valid)
					if ok != 1:
						_update_debug("替换武器确认已失效，手牌未消耗" if ok == CHOICE_INVALID else "取消替换武器，手牌未消耗")
						return
				if not await _replace_play_equipment_if_current(p, "weapon", sub, old_weapon, old_weapon_card, weapon_context):
					_update_debug("武器替换或后续处理已失效")
					return
				_update_debug("%s 弃置了原武器【%s】，装备了【%s】" % [p.player_name, CardData.get_type_name(old_weapon), CardData.get_type_name(sub)])
				_sync_all_ui()
				_reset_play_countdown_if_p0()
				return
			var receipt = _equipment_payment_receipt(p, sub)
			if receipt.is_empty():
				return
			var equipped_card = _take_play_card(p, sub)
			if equipped_card == null:
				_update_debug("所选装备已不在牌区，取消装备")
				return
			var prepared = await _prepare_heinrich_equipment(p, equipped_card, "weapon")
			if not prepared.proceed: return
			if not p.equip_card_to_slot("weapon", equipped_card):
				_restore_equipment_payment(receipt, equipped_card)
				_abandon_card_actions([prepared.action])
				return
			var action: CardActionEvent = prepared.action
			if action == null: action = _record_card_action(p, equipped_card)
			_claim_equipment_name(sub, equipped_card)
			if await _await_hand_awakening(p) == CHOICE_INVALID:
				_abandon_card_actions([action])
				return
			_complete_card_actions([action])
			_public_result("%s 装备了【%s】" % [p.player_name, CardData.get_type_name(sub)])
			_sync_all_ui()
			_reset_play_countdown_if_p0()

		CardData.CardSubType.RENWANG_DUN, CardData.CardSubType.BAIHUA_SKIRT, CardData.CardSubType.QIXING_PAO, CardData.CardSubType.SILVER_LION, CardData.CardSubType.SHENGGUANG_BAIYI, CardData.CardSubType.BAGUA_ZHEN, CardData.CardSubType.TENGJIA, CardData.CardSubType.ZHANQI, CardData.CardSubType.LIEHUO_SHIELD, CardData.CardSubType.QINGGANG_SHIELD, CardData.CardSubType.THORN_ARMOR, CardData.CardSubType.CALAMITY_ROBE, CardData.CardSubType.SAGE_PROTECTION:
			# 装备防具（全场唯一：每种防具一局只有一张，装备过即永久占用）
			if not _can_play_equipment_instance(p, sub):
				_update_debug("【%s】名称已占用；只能再装备未弃置的同一原牌" % CardData.get_type_name(sub))
				return
			# 【苕】抢先明置（安普提·斯丢皮得）：暗置同类型装备时，可明置为该装备阻止本次装备
			if not equipment_pool.is_claimed(sub):
				if await _try_sao_preempt(p, sub, "armor"):
					return
			if not _can_play_equipment_instance(p, sub):
				return
			if p.equipment.has("armor"):
				var old_armor = p.equipment["armor"]
				if old_armor == sub:
					_update_debug("你已经装备了【%s】" % CardData.get_type_name(sub))
					return
				var old_armor_card = p.get_equipment_card("armor")
				var armor_context = turn_manager.get_context_revision()
				var old_is_hidden = old_armor == CardData.CardSubType.HIDDEN_EQUIPMENT
				# 已有防具：替换确认（玩家0交互 / AI 直接替换；暗置占位直接替换无需确认）
				if _is_human(p) and not old_is_hidden:
					var valid = func():
						return _can_use_play_skill(p) and armor_context == turn_manager.get_context_revision() \
							and p.get_equipment_card("armor") == old_armor_card and p.get_armor() == old_armor
					_set_input_player(p)
					var ok = await _show_weapon_replace_confirm(old_armor, sub, valid)
					if ok != 1:
						_update_debug("替换防具确认已失效，手牌未消耗" if ok == CHOICE_INVALID else "取消替换防具，手牌未消耗")
						return
				if not await _replace_play_equipment_if_current(p, "armor", sub, old_armor, old_armor_card, armor_context):
					_update_debug("防具替换或后续处理已失效")
					return
				_update_debug("%s 弃置了原防具【%s】，装备了【%s】" % [p.player_name, CardData.get_type_name(old_armor), CardData.get_type_name(sub)])
				_sync_all_ui()
				_reset_play_countdown_if_p0()
				return
			var receipt = _equipment_payment_receipt(p, sub)
			if receipt.is_empty():
				return
			var equipped_card = _take_play_card(p, sub)
			if equipped_card == null:
				_update_debug("所选装备已不在牌区，取消装备")
				return
			var prepared = await _prepare_heinrich_equipment(p, equipped_card, "armor")
			if not prepared.proceed: return
			if not p.equip_card_to_slot("armor", equipped_card):
				_restore_equipment_payment(receipt, equipped_card)
				_abandon_card_actions([prepared.action])
				return
			var action: CardActionEvent = prepared.action
			if action == null: action = _record_card_action(p, equipped_card)
			_claim_equipment_name(sub, equipped_card)
			if await _await_hand_awakening(p) == CHOICE_INVALID:
				_abandon_card_actions([action])
				return
			_complete_card_actions([action])
			_public_result("%s 装备了【%s】" % [p.player_name, CardData.get_type_name(sub)])
			_sync_all_ui()
			_reset_play_countdown_if_p0()

		CardData.CardSubType.MOUNT_PLUS, CardData.CardSubType.MOUNT_MINUS, CardData.CardSubType.MULE_PLUS, CardData.CardSubType.MULE_MINUS:
			# 装备坐骑：有空槽自动装入；槽满（4/4）可选择顶掉任意一匹
			# C-S3/E-04：普通坐骑及两种劣马均不打开抢先阻止窗口。
			var target_slot: String = ""
			if p.has_free_mount_slot():
				var receipt = _equipment_payment_receipt(p, sub)
				if receipt.is_empty():
					return
				var equipped_card = _take_play_card(p, sub)
				if equipped_card == null:
					_update_debug("所选装备已不在牌区，取消装备")
					return
				var prepared = await _prepare_heinrich_equipment(p, equipped_card, p.get_free_mount_slot())
				if not prepared.proceed: return
				if not p.equip_mount_card(equipped_card):
					_restore_equipment_payment(receipt, equipped_card)
					_abandon_card_actions([prepared.action])
					return
				var action: CardActionEvent = prepared.action
				if action == null: action = _record_card_action(p, equipped_card)
				if await _await_hand_awakening(p) == CHOICE_INVALID:
					_abandon_card_actions([action])
					return
				_complete_card_actions([action])
				if not _pending_steve_prep_learners.is_empty():
					await _flush_steve_prep_learners()
				_public_result("%s 装备了【%s】（坐骑 +%d 匹 -%d 匹，共 %d/4）" % [
					p.player_name, CardData.get_type_name(sub), p.mount_plus, p.mount_minus, p.mount_count()
				])
				_sync_all_ui()
				_reset_play_countdown_if_p0()
				if not _steve_review_in_progress and not action.is_virtual and p.has_steve_learning() and _can_use_play_skill(p):
					await _maybe_steve_review_play_card(p, action)
				return

			# 槽满：选择顶掉任意一匹
			var mount_snapshot := {}
			for slot in p.get_mount_slots():
				mount_snapshot[slot] = {"sub": p.equipment[slot], "card": p.get_equipment_card(slot)}
			var play_context = turn_manager.get_context_revision()
			if _is_human(p):
				var valid = func(): return _can_use_play_skill(p) and play_context == turn_manager.get_context_revision()
				_set_input_player(p)
				target_slot = await _show_mount_replace_picker(p, valid)
				if target_slot == "cancel":
					_update_debug("取消替换坐骑，手牌未消耗")
					return
			else:
				# AI 随机顶掉一匹
				var slots = p.get_mount_slots()
				target_slot = slots[ai_driver.rng.randi_range(0, slots.size() - 1)]

			# 选槽期间若行动或所选原牌过期，不先扣手牌，也不顶掉后来换上的马。
			if _game_over or not p.is_alive() or not turn_manager.can_play_card() \
					or _play_actor() != p \
					or turn_manager.get_context_revision() != play_context \
					or not Player.MOUNT_SLOTS.has(target_slot) or not mount_snapshot.has(target_slot) \
					or not p.equipment.has(target_slot):
				return
			var selected_mount: Dictionary = mount_snapshot[target_slot]
			if p.equipment[target_slot] != selected_mount.sub \
					or p.get_equipment_card(target_slot) != selected_mount.card:
				return
			# 支付失败的兜底需还到原手牌区，并保持任意牌未具体化。
			var pending_card = _pending_determined_card
			var payment_zone: Array[CardBase] = p.determined_cards
			var payment_index := -1
			if pending_card != null:
				payment_index = payment_zone.find(pending_card)
			else:
				var payment = HandPayment._find_player_card(p, sub, false)
				if not payment.is_empty():
					payment_zone = payment.cards
					payment_index = payment.index
			if payment_index < 0:
				return
			var was_blank = payment_zone[payment_index] == null
			var equipped_card = _take_play_card(p, sub)
			if equipped_card == null:
				_update_debug("所选装备已不在牌区，取消装备")
				return
			var old_sub = p.equipment[target_slot]
			var prepared = await _prepare_heinrich_equipment(p, equipped_card, target_slot, old_sub, selected_mount.card)
			if not prepared.proceed: return
			var result = p.replace_mount_card_result(target_slot, equipped_card)
			if not result.success:
				payment_zone.insert(mini(payment_index, payment_zone.size()), null if was_blank else equipped_card)
				if pending_card != null:
					_pending_determined_card = pending_card
				_abandon_card_actions([prepared.action])
				_update_debug("坐骑替换失败，原牌已退回手牌区")
				_sync_all_ui()
				return
			if result.replaced_card != null:
				deck.discard(result.replaced_card)
			var action: CardActionEvent = prepared.action
			if action == null: action = _record_card_action(p, equipped_card)
			if await _await_hand_awakening(p) == CHOICE_INVALID:
				_abandon_card_actions([action])
				return
			_complete_card_actions([action])
			if not _pending_steve_prep_learners.is_empty():
				await _flush_steve_prep_learners()
			_update_debug("%s 用【%s】顶掉了%s的【%s】（坐骑 +%d 匹 -%d 匹，共 %d/4）" % [
				p.player_name, CardData.get_type_name(sub), Player.EQUIP_SLOT_NAMES[target_slot],
				CardData.get_type_name(old_sub), p.mount_plus, p.mount_minus, p.mount_count()
			])
			_sync_all_ui()
			_reset_play_countdown_if_p0()
			if not _steve_review_in_progress and not action.is_virtual and p.has_steve_learning() and _can_use_play_skill(p):
				await _maybe_steve_review_play_card(p, action)

		_:
			_update_debug("%s 使用了【%s】（效果待实现）" % [p.player_name, CardData.get_type_name(sub)])
			var used_card = _take_play_card(p, sub)
			if used_card == null:
				_update_debug("所选牌已不在牌区，取消使用")
				return
			deck.discard(used_card)
			_sync_all_ui()
			_reset_play_countdown_if_p0()

# ============================
#  AOE 锦囊（南蛮入侵 / 万箭齐发）
# ============================

func _play_aoe(required_sub: CardData.CardSubType, card_name: String, required_name: String):
	var response_revision = turn_manager.get_context_revision()
	var p = _play_actor()
	if not _can_use_attack_aoe(p): return

	# 消耗手牌
	var card_sub: CardData.CardSubType
	if required_sub == CardData.CardSubType.STRIKE:
		card_sub = CardData.CardSubType.BARBARIAN_INVASION
	else:
		card_sub = CardData.CardSubType.VOLLEY_OF_ARROWS
	var actions: Array[CardActionEvent] = []
	if not await _consume_trick(p, card_sub, actions):
		return
	await _replace_paid_global(p, card_sub, actions, response_revision)

func _resolve_paid_aoe(p: Player, required_sub: CardData.CardSubType, card_name: String, required_name: String, actions: Array[CardActionEvent], response_revision: int, roster: Array[Player] = [], quota_actor: Variant = -1, ignore_target_restrictions: bool = false):
	var generation = _dying_lifecycle_generation
	var response_count = _sally_response_count(p)
	var origin = _retained_effect_anchor(p)
	var audience = _prep_group_scope(p,CardData.CardSubType.BARBARIAN_INVASION,roster,ignore_target_restrictions)
	var peter_scope = _new_peter_trick_scope(p,audience)
	_history_event("targets", "%s 的【%s】指定群体目标" % [p.player_name, card_name], p,
		audience)
	_sync_all_ui()
	turn_manager.use_card("aoe", quota_actor)
	_reset_play_countdown_if_p0()

	_update_debug("%s 使用了【%s】，所有人需出【%s】或受到 1 点伤害" % [p.player_name, card_name, required_name])

	var last_aoe_response: CardActionEvent = null
	# 从当前玩家座位顺时针依次结算
	for target in audience:
		if not _has_character_body(target) or not target.is_alive():
			continue
		# 胜负已分（如目标为主公/最后一名反贼阵亡）：不再结算后续目标
		if _game_over or generation != _dying_lifecycle_generation or not turn_manager.same_effect_context(response_revision):
			_abandon_card_actions(actions)
			return
		response_revision = turn_manager.get_context_revision()
		if not _mountain_effect_reaches(origin,target): continue
		var current = func(): return not _game_over and generation == _dying_lifecycle_generation \
			and response_revision == turn_manager.get_context_revision() and _has_character_body(target) and target.is_alive()
		var immune = await _peter_ignore_effect(target,audience,"aoe",current,true)
		if immune == CHOICE_INVALID: _abandon_card_actions(actions); return
		if immune == 1: continue

		# 【仁王盾】：南蛮入侵和万箭齐发对你无效（锁定技；判定在无懈询问之前，青釭剑只对杀生效不例外）
		if target.effective_armor() == CardData.CardSubType.RENWANG_DUN:
			_update_debug("%s 的【仁王盾】使【%s】对你无效！" % [target.player_name, card_name])
			continue
		# Q13: awakening was checked when the whole audience was declared.
		# A later immunity choice cannot remove an already-declared target.

		# 【下跪】：下跪状态不会成为任何效果的目标 → 跳过响应与伤害
		if _is_kneeling(target):
			_update_debug("%s 处于【下跪】状态，【%s】对其无效" % [target.player_name, card_name])
			continue

		# 无懈可击：效果即将对目标生效前，询问所有角色
		var nullified = await _ask_nullification_chain_result("%s的【%s】即将对 %s 生效，是否打出一张【无懈可击】？" % [p.player_name, card_name, target.player_name], Callable(), p, target, peter_scope, 0, _is_philipp_unrespondable(actions))
		if nullified == NullificationOutcome.INVALIDATED:
			_abandon_card_actions(actions)
			return
		if nullified == NullificationOutcome.NULLIFIED:
			_public_result("【%s】对 %s 的效果被【无懈可击】抵消" % [card_name, target.player_name])
			continue
		if generation != _dying_lifecycle_generation or response_revision != turn_manager.get_context_revision():
			_abandon_card_actions(actions)
			return
		if not _mountain_effect_reaches(origin,target): continue

		var target_responses: Array = []
		var responded = BasicResponseOutcome.DECLINED
		if not _is_philipp_unrespondable(actions):
			var prompt = func(progress): return await _show_aoe_prompt(card_name, required_name, progress, target)
			responded = await _ask_basic_card_responses(target, required_sub, prompt, response_count, Callable(), last_aoe_response, target_responses)
		if not target_responses.is_empty():
			last_aoe_response = target_responses.back()
		if _game_over or generation != _dying_lifecycle_generation or response_revision != turn_manager.get_context_revision():
			_abandon_card_actions(actions)
			return
		if not target.is_alive() or _is_kneeling(target):
			continue

		if responded == BasicResponseOutcome.INVALIDATED:
			_abandon_card_actions(actions)
			return
		if responded == BasicResponseOutcome.PAID:
			_update_debug("%s 出【%s】响应【%s】" % [target.player_name, required_name, card_name])
		else:
			if not _mountain_effect_reaches(origin,target): continue
			_update_debug("%s 未能出【%s】响应【%s】" % [target.player_name, required_name, card_name])
			var damage = await _deal_damage_result(p, target, 1, EffectChain.DamageType.PHYSICAL)
			if damage.invalidated:
				_abandon_card_actions(actions)
				return

	_complete_card_actions(actions)
	if not _pending_steve_prep_learners.is_empty():
		if await _flush_steve_prep_learners() == CHOICE_INVALID:
			return
	_sync_all_ui()
	if p.has_steve_learning() and not (typeof(quota_actor) == TYPE_STRING_NAME and quota_actor == TurnManager.INDEPENDENT_CARD_USE) \
			and not actions.is_empty() and actions[0].actor_body == p and actions[0].from_hand \
			and actions[0].sub_type in [CardData.CardSubType.BARBARIAN_INVASION, CardData.CardSubType.VOLLEY_OF_ARROWS]:
		await _maybe_steve_review_play_card(p, actions[0])

# 杀/决斗/AOE共用物理响应，不消耗主动杀次数和酒，也不创建新出牌阶段。
enum BasicResponseOutcome { DECLINED, PAID, INVALIDATED }

func _sally_response_count(user: Player) -> int:
	return 2 if SallySmokingState.doubles_response(user, turn_manager.turn_id) and not _benny_has_skill_loss(user, "抽烟") else 1

func _ask_basic_card_responses(p: Player, expected: CardData.CardSubType, prompt: Callable, count: int,
		decision: Callable = Callable(), initial_prior: CardActionEvent = null, last_completed_out: Array = []) -> BasicResponseOutcome:
	var completed: Array = []
	if initial_prior != null and not initial_prior.is_virtual and count >= 1:
		completed.append(initial_prior)
	for index in range(1, count + 1):
		if not completed.is_empty():
			var reviewed_out: Array = []
			var reviewed = await _try_steve_basic_review(p, expected, completed.back(), false, reviewed_out)
			completed.clear()
			if reviewed == BasicResponseOutcome.INVALIDATED: return reviewed
			if reviewed == BasicResponseOutcome.PAID:
				if index == count and not reviewed_out.is_empty():
					last_completed_out.append(reviewed_out.back())
				continue
		var progress = "\n【抽烟】需依次打出%d张（第%d张）" % [count, index] if count > 1 else ""
		var result = await _ask_basic_card_response_result(p, expected, prompt.bind(progress), decision, completed)
		if result != BasicResponseOutcome.PAID:
			return result
		if index == count and not completed.is_empty():
			last_completed_out.append(completed.back())
	return BasicResponseOutcome.PAID

# 保留bool兼容入口；实际伤害链须解释失效，不能把失效当主动放弃。
func _ask_basic_card_response(p: Player, expected: CardData.CardSubType, prompt: Callable, decision: Callable = Callable()) -> bool:
	return await _ask_basic_card_response_result(p, expected, prompt, decision) == BasicResponseOutcome.PAID

var _steve_review_override: Callable

# The response loop supplies the exact preceding settlement and a legal open
# response. Merely finding a matching card in the discard pile is insufficient.
func _try_steve_basic_review(p: Player, expected: CardData.CardSubType, prior: CardActionEvent, allow_breath_reward: bool = true, completed_out: Array = []) -> BasicResponseOutcome:
	if _steve_review_in_progress: return BasicResponseOutcome.DECLINED
	var ledger = turn_manager.rounds
	var revision = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	var reset = p.general_reset_revision
	var round_id = ledger.round_id if ledger != null else -1
	var card = prior.card
	var response_material: Array[CardBase] = [card]
	var current = func():
		return not _game_over and generation == _dying_lifecycle_generation \
			and turn_manager.same_effect_context(revision) and ledger == turn_manager.rounds \
			and ledger != null and round_id == ledger.round_id and _has_character_body(p) \
			and p.is_alive() and not _is_kneeling(p) and p.general_reset_revision == reset
	var allowed = func():
		return current.call() and not p.philipp_sealed and p.has_steve_learning() and _skill_active_for_turn(p, "复习") \
			and _steve_review_is_outside_turn(p) and round_id > 0 and p.steve_review_round != round_id \
			and prior.settlement_completed and prior.turn_id == turn_manager.turn_id \
			and prior.kind == CardActionEvent.Kind.RESPONSE and deck.discard_top() == card \
			and HandPayment.find_response_index(response_material, expected) == 0
	if not allowed.call(): return BasicResponseOutcome.DECLINED
	var previous_input = _input_seat
	var answer := -1
	if _steve_review_override.is_valid():
		answer = await _steve_review_override.call(p, card, allowed)
	elif _is_human(p):
		_set_input_player(p)
		answer = await _show_choice_popup("【复习】是否打出弃牌堆顶的【%s】？" % card.card_name, ["复习并打出"], allowed)
	else:
		answer = 0 if SteveUbPolicy.should_review_card(_ai_observation(p), card.sub_type, p.seat_index, -1, false) else -1
	if not current.call(): return BasicResponseOutcome.INVALIDATED
	_input_seat = previous_input
	if answer != 0 or not allowed.call(): return BasicResponseOutcome.DECLINED
	return await _run_confirmed_steve_review(_resolve_steve_basic_review.bind(
		p, card, expected, round_id, revision, generation, current, allowed, allow_breath_reward, completed_out))

func _resolve_steve_basic_review(p: Player, card: CardBase, expected: CardData.CardSubType,
		round_id: int, revision: int, generation: int, current: Callable, allowed: Callable, allow_breath_reward: bool, completed_out: Array = []) -> BasicResponseOutcome:
	var ei = await _check_christine_ei(p, "复习")
	if ei == CHOICE_INVALID or not current.call(): return BasicResponseOutcome.INVALIDATED
	if ei != 0 or not allowed.call(): return BasicResponseOutcome.DECLINED
	var reviewable_breath_discards: Array[CardBase] = []
	if await _check_tim_breath(p, "复习", [], Callable(), reviewable_breath_discards) == CHOICE_INVALID or not current.call():
		return BasicResponseOutcome.INVALIDATED
	var top = deck.discard_top()
	var reward_types := [CardData.CardSubType.PEACH] if expected == CardData.CardSubType.DODGE else []
	if allow_breath_reward:
		reward_types = [CardData.CardSubType.PEACH, CardData.CardSubType.WINE, CardData.CardSubType.MOUNT_PLUS, CardData.CardSubType.MOUNT_MINUS]
	var replay_reward = top != null and reviewable_breath_discards.has(top) and top.sub_type in reward_types
	var replay_mount = replay_reward and top.sub_type in [CardData.CardSubType.MOUNT_PLUS, CardData.CardSubType.MOUNT_MINUS]
	if p.philipp_sealed or not p.has_steve_learning() or not _skill_active_for_turn(p, "复习") or p.steve_review_round == round_id \
			or (top != card and not replay_reward) or (replay_mount and not p.has_free_mount_slot()):
		return BasicResponseOutcome.DECLINED
	if deck.take_discard_top(top) == null: return BasicResponseOutcome.DECLINED
	p.steve_review_round = round_id
	_history_event("skill", "%s 发动【复习】" % p.player_name, p)
	if replay_reward:
		# UB-Q21–Q23 and UB-Q31: separately using the reward leaves the response pending.
		if not replay_mount: deck.discard(top)
		var action = _record_card_action(p, top, CardActionEvent.Kind.USE, false, false, [p])
		if await _before_heinrich_card_effect(action, action.sub_type) == CHOICE_INVALID or not current.call():
			if replay_mount: deck.discard(top)
			_abandon_card_actions([action])
			return BasicResponseOutcome.INVALIDATED
		if replay_mount:
			if not p.equip_mount_card(top):
				deck.discard(top)
				_abandon_card_actions([action])
				return BasicResponseOutcome.DECLINED
		elif action.sub_type == CardData.CardSubType.WINE:
			_apply_wine_attack_bonus(p)
		elif p.hp < p.max_hp:
			_heal_with_staff(p)
		_complete_card_actions([action])
		_sync_all_ui()
		return BasicResponseOutcome.DECLINED
	return await _settle_basic_response(p, card, expected, revision, generation, false, completed_out)

func _ask_basic_card_response_result(p: Player, expected: CardData.CardSubType, prompt: Callable,
		decision: Callable = Callable(), completed: Array = []) -> BasicResponseOutcome:
	if _game_over or not _has_character_body(p) or not p.is_alive() or _is_kneeling(p):
		return BasicResponseOutcome.INVALIDATED
	var offer_gang_dodge = expected == CardData.CardSubType.DODGE and _is_human(p) and not decision.is_valid() \
		and p.has_jack_gang() and _skill_active_for_turn(p, "杠") and p.jack_prestige >= 4 and not yudaxi.is_active()
	if p.philipp_sealed or (not HandPayment.has_response(p, expected) and not offer_gang_dodge):
		return BasicResponseOutcome.DECLINED
	var revision = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	var snapshot = HandSelection.new(p)
	var gang_serial = p.jack_gang_serial
	var benny_order = p.benny_dodge_order_serial
	var accepted: bool
	if decision.is_valid():
		var answer = await decision.call()
		if typeof(answer) == TYPE_INT and answer == CHOICE_INVALID:
			return BasicResponseOutcome.INVALIDATED
		accepted = bool(answer)
	elif _is_human(p):
		_set_input_player(p)
		var answer = await prompt.call()
		if typeof(answer) == TYPE_INT and answer == CHOICE_INVALID:
			return BasicResponseOutcome.INVALIDATED
		accepted = bool(answer)
	else:
		var ordered := 0
		if expected == CardData.CardSubType.DODGE and not lan_enabled:
			var current = func():
				return not _game_over and generation == _dying_lifecycle_generation \
					and revision == turn_manager.get_context_revision() and _has_character_body(p) \
					and p.is_alive() and not _is_kneeling(p)
			ordered = await _offer_solo_benny_dodge_order(p, current)
			if ordered == CHOICE_INVALID: return BasicResponseOutcome.INVALIDATED
		accepted = ordered == 1 or await _choose_ai_response(p, "basic", [expected]) == expected
	if _game_over or generation != _dying_lifecycle_generation or not _has_character_body(p) or not p.is_alive() or _is_kneeling(p) or revision != turn_manager.get_context_revision():
		return BasicResponseOutcome.INVALIDATED
	if not accepted or p.philipp_sealed:
		return BasicResponseOutcome.DECLINED
	# JA-Q20: a new Gang draw can fund the restored Dodge prompt.
	var reopened_dodge = expected == CardData.CardSubType.DODGE \
		and (p.jack_gang_serial != gang_serial or p.benny_dodge_order_serial != benny_order)
	if not reopened_dodge and (p.hand != snapshot.hand or p.determined_cards != snapshot.determined):
		return BasicResponseOutcome.DECLINED
	var used_card = HandPayment.take_player_response(p, expected)
	if used_card == null:
		return BasicResponseOutcome.DECLINED
	return await _settle_basic_response(p, used_card, expected, revision, generation, true, completed)

func _settle_basic_response(p: Player, used_card: CardBase, expected: CardData.CardSubType,
		revision: int, generation: int, from_hand: bool, completed: Array = []) -> BasicResponseOutcome:
	deck.discard(used_card)
	var action = _record_card_action(p, used_card, CardActionEvent.Kind.RESPONSE, from_hand, false)
	if await _before_heinrich_card_effect(action, action.sub_type) == CHOICE_INVALID:
		_abandon_card_actions([action])
		return BasicResponseOutcome.INVALIDATED
	# Q12: a committed last-card response must finish awakening before Bagua.
	if await _await_hand_awakening(p) == CHOICE_INVALID or _game_over \
			or generation != _dying_lifecycle_generation or revision != turn_manager.get_context_revision():
		_abandon_card_actions([action])
		return BasicResponseOutcome.INVALIDATED
	if expected == CardData.CardSubType.STRIKE:
		if await _record_strike_played(p) == CHOICE_INVALID or _game_over \
				or generation != _dying_lifecycle_generation or revision != turn_manager.get_context_revision():
			_abandon_card_actions([action])
			return BasicResponseOutcome.INVALIDATED
	if expected == CardData.CardSubType.DODGE:
		if await _try_bagua_draw(p) == CHOICE_INVALID or _game_over \
				or generation != _dying_lifecycle_generation or revision != turn_manager.get_context_revision():
			_abandon_card_actions([action])
			return BasicResponseOutcome.INVALIDATED
	_complete_card_actions([action])
	if not _pending_steve_prep_learners.is_empty():
		if await _flush_steve_prep_learners() == CHOICE_INVALID:
			return BasicResponseOutcome.INVALIDATED
	if action.settlement_completed: completed.append(action)
	_sync_all_ui()
	return BasicResponseOutcome.PAID

func _show_aoe_prompt(card_name: String, required_name: String, progress: String = "", responder: Player = null) -> int:
	# 测试钩子：跳过 UI 直接返回
	if _aoe_override.is_valid():
		return 1 if _aoe_override.call() else 0

	if _game_over:
		return CHOICE_INVALID
	var answer = ChoicePromptAnswer.new()
	var overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.55)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 100

	var vbox = VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	overlay.add_child(vbox)

	var label = Label.new()
	label.text = "【%s】！请出【%s】响应，\n否则将受到 1 点伤害" % [card_name, required_name]
	label.text += progress
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(1, 0.9, 0.7))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(500, 60)
	vbox.add_child(label)

	var hbox = HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 20)
	vbox.add_child(hbox)

	var respond_btn = Button.new()
	respond_btn.text = "出【%s】" % required_name
	respond_btn.custom_minimum_size = Vector2(160, 44)
	hbox.add_child(respond_btn)

	var skip_btn = Button.new()
	skip_btn.text = "放弃（受伤害）"
	skip_btn.custom_minimum_size = Vector2(160, 44)
	hbox.add_child(skip_btn)

	respond_btn.pressed.connect(answer.submit.bind(1), CONNECT_ONE_SHOT)
	skip_btn.pressed.connect(answer.submit.bind(0), CONNECT_ONE_SHOT)
	if required_name == "闪": _track_dodge_payment(overlay, respond_btn, responder)
	var result = await _wait_choice_prompt(overlay, answer)
	return 0 if result == -1 else result

# ============================
#  桃园结义
# ============================

func _play_peach_garden():
	var revision = turn_manager.get_context_revision()
	var p = _play_actor()

	var actions: Array[CardActionEvent] = []
	if not await _consume_trick(p, CardData.CardSubType.PEACH_GARDEN, actions):
		return
	await _replace_paid_global(p, CardData.CardSubType.PEACH_GARDEN, actions, revision)

func _resolve_paid_peach_garden(p: Player, actions: Array[CardActionEvent], revision: int, roster: Array[Player] = [], quota_actor: Variant = -1, ignore_target_restrictions: bool = false):
	var generation = _dying_lifecycle_generation
	var origin = _retained_effect_anchor(p)
	var audience = _prep_group_scope(p,CardData.CardSubType.PEACH_GARDEN,roster,ignore_target_restrictions)
	var peter_scope = _new_peter_trick_scope(p,audience)
	_history_event("targets", "%s 的【桃园结义】指定群体目标" % p.player_name, p, audience)
	_sync_all_ui()
	turn_manager.use_card("peach_garden", quota_actor)
	_reset_play_countdown_if_p0()

	_update_debug("%s 使用了【桃园结义】，所有角色回复 1 点体力" % p.player_name)

	# 从使用者开始顺时针依次结算（与南蛮/万箭方向一致）
	var excluded: Array = []
	if _peter_exclude_owner_allowed(p):
		var candidates: Array[Player] = []
		for body in audience:
			if body != p and _peter_selection_allowed(p,body): candidates.append(body)
		var current = func(): return not _game_over and generation == _dying_lifecycle_generation and revision == turn_manager.get_context_revision()
		var choice = await _choose_peter_exclusions(p,candidates,"【关你屁事】本牌对所选其他角色不生效","peach_garden",current)
		if choice.invalidated: _abandon_card_actions(actions); return
		excluded = choice.selected
		if not excluded.is_empty(): _history_event("skill","%s 发动【关你屁事】：本牌对所选角色不生效" % p.player_name,p,excluded)
	for target in audience:
		if _game_over or generation != _dying_lifecycle_generation or revision != turn_manager.get_context_revision():
			_abandon_card_actions(actions)
			return
		if not _has_character_body(target) or not target.is_alive():
			continue
		if not _mountain_effect_reaches(origin,target): continue
		if excluded.has(target): continue
		var current = func(): return not _game_over and generation == _dying_lifecycle_generation \
			and revision == turn_manager.get_context_revision() and _has_character_body(target) and target.is_alive()
		var immune = await _peter_ignore_effect(target,audience,"peach_garden",current,false)
		if immune == CHOICE_INVALID: _abandon_card_actions(actions); return
		if immune == 1: continue

		# 【下跪】：下跪状态不会成为任何效果的目标
		if _is_kneeling(target):
			_update_debug("%s 处于【下跪】状态，【桃园结义】对其无效" % target.player_name)
			continue
		# 无懈可击：效果即将对目标生效前
		var nullified = await _ask_nullification_chain_result("%s的【桃园结义】即将对 %s 生效，是否打出一张【无懈可击】？" % [p.player_name, target.player_name], Callable(), p, target, peter_scope, 0, _is_philipp_unrespondable(actions))
		if nullified == NullificationOutcome.INVALIDATED or _game_over or generation != _dying_lifecycle_generation or revision != turn_manager.get_context_revision():
			_abandon_card_actions(actions)
			return
		if not _has_character_body(target) or not target.is_alive() or _is_kneeling(target):
			continue
		if not _mountain_effect_reaches(origin,target): continue
		if nullified == NullificationOutcome.NULLIFIED:
			_public_result("【桃园结义】对 %s 的效果被【无懈可击】抵消" % target.player_name)
			continue
		if target.hp >= target.max_hp:
			_update_debug("%s 体力已满，【桃园结义】对其无效" % target.player_name)
			continue
		target.heal(1)
		_update_debug("%s 回复 1 点体力（%d/%d）" % [target.player_name, target.hp, target.max_hp])

	_complete_card_actions(actions)
	if not _pending_steve_prep_learners.is_empty():
		if await _flush_steve_prep_learners() == CHOICE_INVALID:
			return
	_sync_all_ui()

# ============================
#  五谷丰登
# ============================

func _play_harvest():
	var revision = turn_manager.get_context_revision()
	var p = _play_actor()

	var actions: Array[CardActionEvent] = []
	if not await _consume_trick(p, CardData.CardSubType.HARVEST, actions):
		return
	await _replace_paid_global(p, CardData.CardSubType.HARVEST, actions, revision)

func _resolve_paid_harvest(p: Player, actions: Array[CardActionEvent], revision: int, roster: Array[Player] = [], quota_actor: Variant = -1, ignore_target_restrictions: bool = false):
	var generation = _dying_lifecycle_generation
	var origin = _retained_effect_anchor(p)
	var audience = _prep_group_scope(p,CardData.CardSubType.HARVEST,roster,ignore_target_restrictions)
	var peter_scope = _new_peter_trick_scope(p,audience)
	_history_event("targets", "%s 的【五谷丰登】指定群体目标" % p.player_name, p, audience)
	_sync_all_ui()
	turn_manager.use_card("harvest", quota_actor)
	_reset_play_countdown_if_p0()

	_update_debug("%s 使用了【五谷丰登】！" % p.player_name)
	_update_debug("每名角色摸「已损失体力值」数量的牌（体力上限 - 当前体力），最多 3 张")

	# 从使用者开始顺时针依次结算（与桃园结义方向一致）
	var excluded: Array = []
	if _peter_exclude_owner_allowed(p):
		var candidates: Array[Player] = []
		for body in audience:
			if body != p and _peter_selection_allowed(p,body): candidates.append(body)
		var current = func(): return not _game_over and generation == _dying_lifecycle_generation and revision == turn_manager.get_context_revision()
		var choice = await _choose_peter_exclusions(p,candidates,"【关你屁事】本牌对所选其他角色不生效","harvest",current)
		if choice.invalidated: _abandon_card_actions(actions); return
		excluded = choice.selected
		if not excluded.is_empty(): _history_event("skill","%s 发动【关你屁事】：本牌对所选角色不生效" % p.player_name,p,excluded)
	for target in audience:
		if _game_over or generation != _dying_lifecycle_generation or revision != turn_manager.get_context_revision():
			_abandon_card_actions(actions)
			return
		if not _has_character_body(target) or not target.is_alive():
			_update_debug("%s 已阵亡，跳过" % target.player_name)
			continue
		if not _mountain_effect_reaches(origin,target): continue
		if excluded.has(target): continue
		var current = func(): return not _game_over and generation == _dying_lifecycle_generation \
			and revision == turn_manager.get_context_revision() and _has_character_body(target) and target.is_alive()
		var immune = await _peter_ignore_effect(target,audience,"harvest",current,false)
		if immune == CHOICE_INVALID: _abandon_card_actions(actions); return
		if immune == 1: continue

		# 【下跪】：下跪状态不会成为任何效果的目标
		if _is_kneeling(target):
			_update_debug("%s 处于【下跪】状态，【五谷丰登】对其无效" % target.player_name)
			continue

		# 无懈可击：效果即将对目标生效前
		var nullified = await _ask_nullification_chain_result("%s的【五谷丰登】即将对 %s 生效，是否打出一张【无懈可击】？" % [p.player_name, target.player_name], Callable(), p, target, peter_scope, 0, _is_philipp_unrespondable(actions))
		if nullified == NullificationOutcome.INVALIDATED or _game_over or generation != _dying_lifecycle_generation or revision != turn_manager.get_context_revision():
			_abandon_card_actions(actions)
			return
		if not _has_character_body(target) or not target.is_alive() or _is_kneeling(target):
			continue
		if not _mountain_effect_reaches(origin,target): continue
		if nullified == NullificationOutcome.NULLIFIED:
			_public_result("【五谷丰登】对 %s 的效果被【无懈可击】抵消" % target.player_name)
			continue

		var lost = target.max_hp - target.hp
		if lost <= 0:
			_update_debug("%s 体力已满，摸 0 张" % target.player_name)
			continue

		var draw_count = mini(lost, 3)
		var batch = _draw_blank_cards(target, draw_count)
		_update_debug("%s 已损失 %d 点体力，摸 %d 张牌（手牌 %d 张）" % [target.player_name, lost, draw_count, target.hand_size()])
		if await _resolve_corruption_batch(batch) == CHOICE_INVALID or _game_over \
				or generation != _dying_lifecycle_generation or revision != turn_manager.get_context_revision():
			_abandon_card_actions(actions)
			return

	_complete_card_actions(actions)
	if not _pending_steve_prep_learners.is_empty():
		if await _flush_steve_prep_learners() == CHOICE_INVALID:
			return
	_sync_all_ui()

# ============================
#  卸甲归田
# ============================

func _play_disarm():
	var revision = turn_manager.get_context_revision()
	var p = _play_actor()
	if not turn_manager.can_use("disarm"):
		_update_debug("本回合已使用【卸甲归田】")
		return

	var actions: Array[CardActionEvent] = []
	if not await _consume_trick(p, CardData.CardSubType.DISARM, actions):
		return
	await _replace_paid_global(p, CardData.CardSubType.DISARM, actions, revision)

func _resolve_paid_disarm(p: Player, actions: Array[CardActionEvent], revision: int, roster: Array[Player] = [], quota_actor: Variant = -1, ignore_target_restrictions: bool = false):
	var generation = _dying_lifecycle_generation
	var origin = _retained_effect_anchor(p)
	var audience = _prep_group_scope(p,CardData.CardSubType.DISARM,roster,ignore_target_restrictions)
	var peter_scope = _new_peter_trick_scope(p,audience)
	_history_event("targets", "%s 的【卸甲归田】指定群体目标" % p.player_name, p, audience)
	turn_manager.use_card("disarm", quota_actor)
	_sync_all_ui()
	_reset_play_countdown_if_p0()

	_update_debug("%s 使用了【卸甲归田】！" % p.player_name)
	_update_debug("所有有装备的角色弃置所有装备牌，之后摸相同数量的牌")

	# 从使用者开始顺时针依次结算（与桃园结义/五谷丰登方向一致）
	for target in audience:
		if _game_over or generation != _dying_lifecycle_generation or revision != turn_manager.get_context_revision():
			_abandon_card_actions(actions)
			return
		if not _has_character_body(target) or not target.is_alive():
			_update_debug("%s 已阵亡，跳过" % target.player_name)
			continue
		if not _mountain_effect_reaches(origin,target): continue
		var current = func(): return not _game_over and generation == _dying_lifecycle_generation \
			and revision == turn_manager.get_context_revision() and _has_character_body(target) and target.is_alive()
		var immune = await _peter_ignore_effect(target,audience,"disarm",current,true)
		if immune == CHOICE_INVALID: _abandon_card_actions(actions); return
		if immune == 1: continue

		# 【下跪】：下跪状态不会成为任何效果的目标
		if _is_kneeling(target):
			_update_debug("%s 处于【下跪】状态，【卸甲归田】对其无效" % target.player_name)
			continue

		# 无懈可击：效果即将对目标生效前
		var nullified = await _ask_nullification_chain_result("%s的【卸甲归田】即将对 %s 生效，是否打出一张【无懈可击】？" % [p.player_name, target.player_name], Callable(), p, target, peter_scope, 0, _is_philipp_unrespondable(actions))
		if nullified == NullificationOutcome.INVALIDATED or _game_over or generation != _dying_lifecycle_generation or revision != turn_manager.get_context_revision():
			_abandon_card_actions(actions)
			return
		if not _has_character_body(target) or not target.is_alive() or _is_kneeling(target):
			continue
		if not _mountain_effect_reaches(origin,target): continue
		if nullified == NullificationOutcome.NULLIFIED:
			_public_result("【卸甲归田】对 %s 的效果被【无懈可击】抵消" % target.player_name)
			continue

		var slots = target.get_equip_slots()
		if slots.is_empty():
			_update_debug("%s 没有装备，跳过" % target.player_name)
			continue

		var boundary = await _before_external_card_loss(p, "disarm", _equipment_loss_atoms(target, slots), current)
		if boundary == CardLossTransaction.Outcome.INVALIDATED: _abandon_card_actions(actions); return
		if boundary == CardLossTransaction.Outcome.PREVENTED: continue # Q9: no compensation, other recipients continue.
		var removed_count = 0
		for slot in slots:
			var offered_card = _equipment_resource_for_pick(target, slot)
			if offered_card == null:
				continue
			if _game_over or target.is_dead() or _equipment_resource_for_pick(target, slot) != offered_card:
				continue
			var removed_card = target.remove_equipment(slot)
			if removed_card == offered_card:
				deck.discard(removed_card)
				removed_count += 1
		if removed_count > 0:
			var batch = _draw_blank_cards(target, removed_count)
			if await _resolve_corruption_batch(batch) == CHOICE_INVALID or _game_over \
					or generation != _dying_lifecycle_generation or revision != turn_manager.get_context_revision():
				_abandon_card_actions(actions)
				return
		_update_debug("%s 弃置 %d 件装备，摸 %d 张牌（手牌 %d 张）" % [target.player_name, removed_count, removed_count, target.hand_size()])

	_complete_card_actions(actions)
	if not _pending_steve_prep_learners.is_empty():
		if await _flush_steve_prep_learners() == CHOICE_INVALID:
			return
	_sync_all_ui()

# ============================
#  过河拆桥 / 顺手牵羊
# ============================

# is_snatch = true → 顺手牵羊（获取），false → 过河拆桥（弃置）
# 固定单体接决斗/铁索/拆顺/借刀；群体分类另由声明范围判断。
# 原实体/成立事件由调用者持有；此处只选择本次效果，不再付手牌。
func _prep_single_duel_legal(attacker: Player, target: Player, quota_actor: Variant = -1) -> bool:
	return turn_manager.can_use("duel", 3 if _has_duel_overlord(attacker) else 2, quota_actor) \
		and get_trick_targets(attacker, CardData.CardSubType.DUEL).has(target)

func _prep_fixed_candidates(attacker: Player, target: Player, current_sub: int, quota_actor: Variant = -1) -> Array:
	var candidates: Array = []
	if current_sub != CardData.CardSubType.DUEL and _prep_single_duel_legal(attacker, target, quota_actor):
		candidates.append(CardData.CardSubType.DUEL)
	if current_sub != CardData.CardSubType.IRON_CHAIN and get_trick_targets(attacker, CardData.CardSubType.IRON_CHAIN).has(target):
		candidates.append(CardData.CardSubType.IRON_CHAIN)
	if turn_manager.can_use("steal", -1, quota_actor):
		for sub in [CardData.CardSubType.SNATCH, CardData.CardSubType.DISMANTLE]:
			if sub != current_sub and get_trick_targets(attacker, sub).has(target):
				candidates.append(sub)
	if current_sub != CardData.CardSubType.BORROWED_SWORD and turn_manager.can_use("borrowed_sword", -1, quota_actor) \
			and get_trick_targets(attacker, CardData.CardSubType.BORROWED_SWORD).has(target):
		candidates.append(CardData.CardSubType.BORROWED_SWORD)
	return candidates

# Q14：群体互换后按新牌条件生效，合条件目标为空也可更换。
func _prep_group_roster(p: Player) -> Array[Player]:
	var roster: Array[Player] = []
	for target in _character_order_from(p):
		if target.is_alive(): roster.append(target)
	return roster

# 保存声明范围，不用满血/无装备/免疫后的实际起效人数改写AOE分类。
# 新牌最终包含/排除使用者，但不在逐目标结算时补入后来出现的人物。
func _prep_group_scope(p: Player, sub: int, roster: Array[Player] = [], ignore_target_restrictions: bool = false) -> Array[Player]:
	var scope: Array[Player] = []
	var declared = _prep_group_roster(p) if roster.is_empty() else roster
	for target in declared:
		if target == p and sub in [CardData.CardSubType.BARBARIAN_INVASION, CardData.CardSubType.VOLLEY_OF_ARROWS]: continue
		# Q13: pre-existing immunity forbids designation; later immunity does
		# not mutate the retained audience while earlier targets resolve.
		if not ignore_target_restrictions and sub in [CardData.CardSubType.BARBARIAN_INVASION, CardData.CardSubType.VOLLEY_OF_ARROWS] and _awake_blocks(target, 3): continue
		var id = unit_registry.id_for(target)
		if not ignore_target_restrictions and not id.is_empty() and not fire_dragon_state.stealth_allows_target(id, p): continue
		scope.append(target)
	return scope

func _prep_effect_candidates(attacker: Player, target: Player, current_sub: int, initial_multi: bool = false, roster: Array[Player] = [], quota_actor: Variant = -1) -> Array:
	var candidates: Array = []
	if current_sub in GLOBAL_TRICKS:
		if current_sub in [CardData.CardSubType.BARBARIAN_INVASION, CardData.CardSubType.VOLLEY_OF_ARROWS] \
				and _prep_other_single(attacker, roster) != null:
			candidates = _prep_fixed_candidates(attacker, _prep_other_single(attacker, roster), current_sub, quota_actor)
	elif not initial_multi and target != null:
		candidates = _prep_fixed_candidates(attacker, target, current_sub, quota_actor)
	for sub in GLOBAL_TRICKS:
		var category = "aoe"
		if sub == CardData.CardSubType.PEACH_GARDEN: category = "peach_garden"
		elif sub == CardData.CardSubType.HARVEST: category = "harvest"
		elif sub == CardData.CardSubType.DISARM: category = "disarm"
		var permitted = _can_use_attack_aoe(attacker, quota_actor) if category == "aoe" else turn_manager.can_use(category, -1, quota_actor)
		if sub != current_sub and permitted: candidates.append(sub)
	return candidates

# UNIT-18: a dragon's AOE designating both players cannot shrink to a single
# target. Keep the declared actor roster, not just the fixed-player headcount.
# Nor may later immunity/effectiveness turn an AOE into a single-target card.
func _prep_other_single(attacker: Player, roster: Array[Player] = []) -> Player:
	var alive: Array[Player] = roster.duplicate()
	if roster.is_empty():
		for p in players:
			if p.is_alive(): alive.append(p)
	if alive.size() != 2 or not alive.has(attacker): return null
	return alive[1] if alive[0] == attacker else alive[0]

# PREP-13：原版和替换后的借刀，均由原使用者不可取消地选择第二目标。
# 仅选择，不支付借刀/杀或移动武器；真实结算入口下一子任务接入。
func _choose_borrowed_second_target(user: Player, first: Player, allowed: Callable = Callable()) -> Variant:
	var revision = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	if first == null or user == null or not _has_character_body(first) or not _has_character_body(user): return CHOICE_INVALID
	var weapon = _equipment_resource_for_pick(first, "weapon")
	var candidates = _get_strike_targets(first)
	var valid = func():
		return not _game_over and generation == _dying_lifecycle_generation \
			and revision == turn_manager.get_context_revision() and _has_character_body(user) and _has_character_body(first) \
			and user != first and user.is_alive() and first.is_alive() and not _is_kneeling(user) and not _is_kneeling(first) \
			and weapon != null and _equipment_resource_for_pick(first, "weapon") == weapon \
			and candidates == _get_strike_targets(first) and (not allowed.is_valid() or allowed.call())
	if not valid.call() or candidates.is_empty(): return CHOICE_INVALID
	var selected: int
	if _borrowed_second_target_override.is_valid():
		selected = await _borrowed_second_target_override.call(candidates.duplicate())
	elif _is_human(user):
		var labels: Array = []
		for target in candidates: labels.append(target.player_name)
		_set_input_player(user)
		selected = await _show_sao_reveal_picker(labels, valid, "【借刀杀人】选择 %s 使用杀的目标（不能取消，超时随机）：" % first.player_name, false)
	else:
		var seats: Array = []
		for target in candidates: seats.append(target.seat_index)
		var seat = await _choose_ai_response(user, "borrowed_second_target", seats, {"first": first.seat_index})
		selected = CHOICE_INVALID if seat == CHOICE_INVALID else seats.find(seat)
	if selected == CHOICE_INVALID or not valid.call(): return CHOICE_INVALID
	if selected == -1: selected = ai_driver.rng.randi_range(0, candidates.size() - 1)
	if selected < 0 or selected >= candidates.size(): return CHOICE_INVALID
	return candidates[selected]

# CARD-04/Q18：借刀要求的杀可选择普通/火/雷杀；不查或占普通主动杀次数。
func _choose_borrowed_strike(first: Player, second: Player, allowed: Callable, mandatory: bool = false) -> int:
	var snapshot = HandSelection.new(first)
	var valid = func():
		return allowed.call() and first.hand == snapshot.hand and first.determined_cards == snapshot.determined \
			and _get_strike_targets(first).has(second)
	if not valid.call(): return CHOICE_INVALID
	if first.philipp_sealed: return -1
	var options: Array = []
	for sub in [CardData.CardSubType.STRIKE, CardData.CardSubType.FIRE_STRIKE, CardData.CardSubType.THUNDER_STRIKE]:
		if HandPayment.has_card(first, sub): options.append(sub)
	if options.is_empty(): return -1
	var selected: int
	if _borrowed_strike_override.is_valid(): selected = await _borrowed_strike_override.call(first, second, options.duplicate())
	elif _is_human(first):
		var labels: Array = []
		for sub in options: labels.append("使用【%s】" % CardData.get_type_name(sub))
		if not mandatory: labels.append("不出杀，交出武器")
		_set_input_player(first)
		var title = "【借刀杀人】必须对 %s 使用杀：" if mandatory else "【借刀杀人】对 %s 使用杀，否则交出武器："
		var index = await _show_choice_popup(title % second.player_name, labels, valid, false)
		selected = options[index] if index >= 0 and index < options.size() else (CHOICE_INVALID if index == CHOICE_INVALID else -1)
	else: selected = await _choose_ai_response(first, "borrowed_strike", options, {"target": second.seat_index})
	if selected == CHOICE_INVALID or not valid.call(): return CHOICE_INVALID
	if selected == -1: return options[0] if mandatory else -1
	return selected if options.has(selected) and HandPayment.has_card(first, selected) else CHOICE_INVALID

# Q19/Q21：只选择本次杀的目标，不支付；固定目标不可取消。
func _choose_borrowed_strike_targets(first: Player, second: Player, sub: int, allowed: Callable,
		ignore_distance: bool = false, skill_name: String = "借刀", keep_extras_on_timeout: bool = true) -> Variant:
	if first == null or second == null or not _has_character_body(first): return CHOICE_INVALID
	var revision = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	var weapon = _equipment_resource_for_pick(first, "weapon")
	var snapshot = HandSelection.new(first)
	var candidates = _get_strike_targets(first, ignore_distance)
	var valid = func():
		return not _game_over and generation == _dying_lifecycle_generation and turn_manager.same_effect_context(revision) \
			and _has_character_body(first) and first.is_alive() and candidates == _get_strike_targets(first, ignore_distance) \
			and _equipment_resource_for_pick(first, "weapon") == weapon \
			and first.hand == snapshot.hand and first.determined_cards == snapshot.determined \
			and HandPayment.has_card(first, sub) and (not allowed.is_valid() or allowed.call())
	if not valid.call() or not candidates.has(second): return CHOICE_INVALID
	if first.effective_weapon() != CardData.CardSubType.FANGTIAN_HALBERD: return [second]
	var selected: Variant = [second]
	if _borrowed_extra_targets_override.is_valid():
		selected = await _borrowed_extra_targets_override.call(first, second, candidates.duplicate())
	elif _is_human(first):
		_set_input_player(first)
		selected = await _show_borrowed_extra_targets(second, candidates, valid, skill_name, keep_extras_on_timeout)
	# AI暂沿保守策略只杀指定目标，不限制真人合法追加能力。
	if not valid.call() or not selected is Array or not selected.has(second): return CHOICE_INVALID
	var seen: Array = []
	for target in selected:
		if not candidates.has(target) or seen.has(target): return CHOICE_INVALID
		seen.append(target)
	# 固定目标保留；追加目标沿既有多目标杀的选择顺序。
	var result: Array = [second]
	for target in seen:
		if target != second: result.append(target)
	return result

func _show_borrowed_extra_targets(second: Player, candidates: Array, allowed: Callable,
		skill_name: String = "借刀", keep_extras_on_timeout: bool = true,
		can_cancel: bool = false, initial_step: float = STEP_SECONDS) -> Variant:
	var answer = ChoicePromptAnswer.new()
	var selected: Array = [second]
	var overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.55)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 100
	var box = VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	overlay.add_child(box)
	var label = Label.new()
	var timeout_hint = "超时按当前选择出杀" if keep_extras_on_timeout else "超时只对固定目标出杀"
	if can_cancel: timeout_hint = "超时放弃用牌"
	label.text = "【%s·方天】固定目标：%s；可勾选追加目标，%s" % [skill_name, second.player_name, timeout_hint]
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(label)
	for target in candidates:
		var button = CheckButton.new()
		button.text = target.player_name
		button.button_pressed = target == second
		button.disabled = target == second
		button.toggled.connect(func(on):
			if answer.settled or not allowed.call(): return
			if on and not selected.has(target): selected.append(target)
			elif not on and target != second: selected.erase(target))
		box.add_child(button)
	var confirm = Button.new()
	confirm.text = "确认出杀"
	confirm.pressed.connect(answer.submit.bind(0), CONNECT_ONE_SHOT)
	box.add_child(confirm)
	if can_cancel:
		var cancel_button = Button.new()
		cancel_button.text = "取消"
		cancel_button.pressed.connect(answer.submit.bind(-1), CONNECT_ONE_SHOT)
		box.add_child(cancel_button)
	var choice = await _wait_choice_prompt(overlay, answer, allowed, true, initial_step)
	if choice == -1 and can_cancel: return []
	if choice == -1 and not keep_extras_on_timeout: return [second]
	return selected.duplicate() if choice in [0, -1] else CHOICE_INVALID

# 已支付借刀效果；Q20第二目标确认后，原使用者最终死亡不截断结算。
# Q19/Q21：方天保留固定目标，追加选择超时按当前勾选集合出杀。
# 原版及预习替换共用；原牌实体和事件不改写。
func _resolve_paid_borrowed_sword(user: Player, first: Player, actions: Array[CardActionEvent], allowed: Callable = Callable(), quota_actor: Variant = -1):
	_history_event("target", "%s 对 %s 使用【借刀杀人】" % [user.player_name, first.player_name], user, [first])
	var revision = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	if user == null or first == null or not _has_character_body(user) or not _has_character_body(first):
		_abandon_card_actions(actions)
		return
	var weapon = _equipment_resource_for_pick(first, "weapon")
	var second_confirmed: Array[bool] = [false]
	var valid = func():
		return not _game_over and generation == _dying_lifecycle_generation and turn_manager.same_effect_context(revision) \
			and _has_character_body(user) and _has_character_body(first) and user != first \
			and (user.is_alive() or (second_confirmed[0] and user.is_dead())) and first.is_alive() \
			and not _is_kneeling(user) and not _is_kneeling(first) and weapon != null \
			and _equipment_resource_for_pick(first, "weapon") == weapon and (not allowed.is_valid() or allowed.call())
	if not valid.call() or not turn_manager.can_use("borrowed_sword", -1, quota_actor):
		_abandon_card_actions(actions)
		return
	turn_manager.use_card("borrowed_sword", quota_actor)
	var second = await _choose_borrowed_second_target(user, first, valid)
	if not second is Player or not valid.call():
		_abandon_card_actions(actions)
		return
	second_confirmed[0] = true
	_history_event("target", "%s 指定 %s 对 %s 出杀" % [user.player_name, first.player_name, second.player_name], user, [first, second])
	var mandatory_strike = _is_philipp_unrespondable(actions)
	var nullified = await _ask_nullification_chain_result("%s的【借刀杀人】即将对 %s 生效，是否无懈？" % [user.player_name, first.player_name], valid, user, first, _new_peter_trick_scope(user,[first,second]), 0, mandatory_strike)
	if nullified == NullificationOutcome.INVALIDATED or not valid.call():
		_abandon_card_actions(actions)
		return
	if nullified == NullificationOutcome.NULLIFIED:
		_complete_card_actions(actions)
		_history_event("nullified", "借刀杀人被无懈抵消", user, [first])
		_sync_all_ui()
		return
	var strike_sub = await _choose_borrowed_strike(first, second, valid, mandatory_strike)
	if strike_sub == CHOICE_INVALID or not valid.call():
		_abandon_card_actions(actions)
		return
	if strike_sub == -1:
		_history_event("declined", "%s 未按借刀要求出杀" % first.player_name, first, [second])
		if user.is_dead():
			# Q20：已死亡原使用者不能接收武器，第一目标仍装备原牌。
			_complete_card_actions(actions)
			_sync_all_ui()
			return
		var loss_slots: Array[String] = ["weapon"]
		var boundary = await _before_external_card_loss(user, "borrowed_weapon", _equipment_loss_atoms(first, loss_slots), valid)
		if boundary == CardLossTransaction.Outcome.INVALIDATED:
			_abandon_card_actions(actions)
			return
		if boundary == CardLossTransaction.Outcome.PREVENTED:
			_complete_card_actions(actions)
			_sync_all_ui()
			return
		var taken = first.remove_equipment("weapon")
		if taken != weapon:
			_abandon_card_actions(actions)
			return
		user.determined_cards.append(taken)
		if taken.sub_type == CardData.CardSubType.HIDDEN_EQUIPMENT:
			var transfer_valid = func():
				return not _game_over and generation == _dying_lifecycle_generation and turn_manager.same_effect_context(revision) \
					and _has_character_body(first) and _has_character_body(user) and first.is_alive() and user.is_alive() \
					and user.determined_cards.has(taken) and (not allowed.is_valid() or allowed.call())
			if await _declare_stolen_hidden_equipment(first, user, taken, transfer_valid) == CHOICE_INVALID:
				_abandon_card_actions(actions)
				return
		_complete_card_actions(actions)
		_sync_all_ui()
		return
	var targets = await _choose_borrowed_strike_targets(first, second, strike_sub, valid)
	if not targets is Array or not valid.call():
		_abandon_card_actions(actions)
		return
	var result = await _resolve_borrowed_strike(first, targets, strike_sub, valid)
	if result == CHOICE_INVALID:
		_abandon_card_actions(actions)
		return
	_complete_card_actions(actions)
	if not _pending_steve_prep_learners.is_empty():
		if await _flush_steve_prep_learners() == CHOICE_INVALID:
			return
	_sync_all_ui()

# 借刀要求的杀：固定目标及方天附加目标共用一次支付和完整结算。
# targets是已确认的合法目标集合，本层不决定追加选择、超时或重新选人。
func _resolve_borrowed_strike(first: Player, targets: Array, strike_sub: int, allowed: Callable,
		ignore_distance: bool = false, consume_ordinary_quota: bool = false, tim_breath_skill: String = "", action_out: Array = []) -> int:
	var revision = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	if first == null or not _has_character_body(first) or not first.is_alive() or _game_over: return CHOICE_INVALID
	if not allowed.call() or targets.is_empty() or not strike_sub in [CardData.CardSubType.STRIKE, CardData.CardSubType.FIRE_STRIKE, CardData.CardSubType.THUNDER_STRIKE]: return CHOICE_INVALID
	if targets.size() > 1 and first.effective_weapon() != CardData.CardSubType.FANGTIAN_HALBERD: return CHOICE_INVALID
	var seen: Array[Player] = []
	var legal = _get_strike_targets(first, ignore_distance)
	for target in targets:
		if not target is Player or not legal.has(target) or seen.has(target): return CHOICE_INVALID
		seen.append(target)
	var actor_key: Variant = null
	if consume_ordinary_quota:
		actor_key = ActorIdentity.key_for(players, unit_registry, first)
		if actor_key == null or not turn_manager.has_ordinary_strike_available(first.strike_limit(), actor_key):
			return CHOICE_INVALID
	var card = HandPayment.take_card(first, strike_sub)
	if card == null:
		return CHOICE_INVALID
	if consume_ordinary_quota: turn_manager.use_strike(actor_key)
	deck.discard(card)
	var strike_action = _record_card_action(first, card, CardActionEvent.Kind.USE, true, false, seen)
	var rage = _rage_bonus(first)
	var damage = 1 + first.consume_wine_bonus() + rage
	if await _before_philipp_english(strike_action, strike_action.sub_type, seen, damage) == CHOICE_INVALID \
			or await _before_heinrich_card_effect(strike_action, strike_action.sub_type) == CHOICE_INVALID \
			or await _record_strike_played(first) == CHOICE_INVALID or _game_over \
			or generation != _dying_lifecycle_generation or revision != turn_manager.get_context_revision():
		_abandon_card_actions([strike_action])
		return CHOICE_INVALID
	if not tim_breath_skill.is_empty():
		var lose_bs = func(t: Player) -> int:
			if _get_strike_targets(first, ignore_distance).has(t) and not seen.has(t):
				seen.append(t)
				return 1
			return 0
		if await _check_tim_breath(first, tim_breath_skill, seen, lose_bs) == CHOICE_INVALID or _game_over \
				or generation != _dying_lifecycle_generation or revision != turn_manager.get_context_revision():
			_abandon_card_actions([strike_action])
			return CHOICE_INVALID
	var element = EffectChain.DamageType.PHYSICAL
	if strike_sub == CardData.CardSubType.FIRE_STRIKE: element = EffectChain.DamageType.FIRE
	elif strike_sub == CardData.CardSubType.THUNDER_STRIKE: element = EffectChain.DamageType.THUNDER
	var dealt_any = false
	for target in seen:
		if _game_over or generation != _dying_lifecycle_generation or revision != turn_manager.get_context_revision():
			_abandon_card_actions([strike_action])
			return CHOICE_INVALID
		if not target.is_alive(): continue
		var dealt = await _execute_single_strike(first, target, card, strike_sub, element, damage, false, seen, true, strike_action.philipp_unrespondable, [], rage)
		if (typeof(dealt) == TYPE_INT and dealt == CHOICE_INVALID) or _game_over \
				or generation != _dying_lifecycle_generation or revision != turn_manager.get_context_revision():
			_abandon_card_actions([strike_action])
			return CHOICE_INVALID
		if dealt: dealt_any = true
	if dealt_any and await _try_calamity_transfer(first) == CHOICE_INVALID:
		_abandon_card_actions([strike_action])
		return CHOICE_INVALID
	_complete_card_actions([strike_action])
	if strike_action.settlement_completed:
		action_out.append(strike_action)
	if not _pending_steve_prep_learners.is_empty():
		if await _flush_steve_prep_learners() == CHOICE_INVALID:
			return CHOICE_INVALID
	_sync_all_ui()
	return 1 if dealt_any else 0

func _replace_paid_global(p: Player, sub: int, actions: Array[CardActionEvent], revision: int):
	var generation = _dying_lifecycle_generation
	var valid = func():
		return not _game_over and revision == turn_manager.get_context_revision() \
			and generation == _dying_lifecycle_generation and _has_character_body(p) and p.is_alive() and not _is_kneeling(p)
	var replacements: Array = []
	var roster: Array[Player] = []
	var target = _prep_other_single(p)
	var effect_sub = await _maybe_prep_fixed_effect(p, target, sub, valid, replacements, true, roster)
	await _resolve_prep_effect(p, [] if target == null else [target], effect_sub, actions, replacements, valid, revision, "", roster)

# 共用已付费派发；中间类型不执行效果，也不计次数。
func _resolve_prep_effect(p: Player, original_targets: Array, sub: int, actions: Array[CardActionEvent], replacements: Array, allowed: Callable, revision: int, zone: String = "", roster: Array[Player] = [], extra_duel: bool = false, quota_actor: Variant = -1, commanded_snatch := false):
	var generation = _dying_lifecycle_generation
	if sub == CHOICE_INVALID or not allowed.call():
		_abandon_card_actions(actions)
		return
	if not actions.is_empty():
		if await _before_philipp_english(actions[0], sub, original_targets if replacements.is_empty() else []) == CHOICE_INVALID \
				or await _before_heinrich_card_effect(actions[0], sub) == CHOICE_INVALID:
			_abandon_card_actions(actions)
			return
	_history_event("effect", "%s 的本次效果为【%s】" % [p.player_name, CardData.get_type_name(sub)], p, original_targets, {"effective": sub})
	var maybe_offer_trick_review = func():
		if not _steve_review_in_progress and not actions.is_empty() and actions[0].settlement_completed \
				and not actions[0].is_virtual \
				and not (typeof(quota_actor) == TYPE_STRING_NAME and quota_actor == TurnManager.INDEPENDENT_CARD_USE) \
				and _can_use_play_skill(p) and p.has_steve_learning():
			await _maybe_steve_review_play_card(p, actions[0])
	match sub:
		CardData.CardSubType.BARBARIAN_INVASION:
			await _resolve_paid_aoe(p, CardData.CardSubType.STRIKE, "南蛮入侵", "杀", actions, revision, roster, quota_actor)
			return
		CardData.CardSubType.VOLLEY_OF_ARROWS:
			await _resolve_paid_aoe(p, CardData.CardSubType.DODGE, "万箭齐发", "闪", actions, revision, roster, quota_actor)
			return
		CardData.CardSubType.PEACH_GARDEN:
			await _resolve_paid_peach_garden(p, actions, revision, roster, quota_actor)
			await maybe_offer_trick_review.call()
			return
		CardData.CardSubType.HARVEST:
			await _resolve_paid_harvest(p, actions, revision, roster, quota_actor)
			await maybe_offer_trick_review.call()
			return
		CardData.CardSubType.DISARM:
			await _resolve_paid_disarm(p, actions, revision, roster, quota_actor)
			await maybe_offer_trick_review.call()
			return
	var target: Player = original_targets[0] if not original_targets.is_empty() else _prep_other_single(p, roster)
	for replacement in replacements:
		if replacement in [CardData.CardSubType.BARBARIAN_INVASION, CardData.CardSubType.VOLLEY_OF_ARROWS] and _prep_other_single(p, roster) != null:
			target = _prep_other_single(p, roster)
	if sub == CardData.CardSubType.IRON_CHAIN:
		var targets: Array[Player] = []
		if replacements.is_empty(): targets.assign(original_targets)
		elif target != null: targets.append(target)
		await _resolve_paid_iron_chain(p, targets, actions, not replacements.is_empty())
		await maybe_offer_trick_review.call()
		return
	var fixed_valid = func():
		return allowed.call() and target != null and _has_character_body(target) and target.is_alive() and not _is_kneeling(target)
	if not fixed_valid.call():
		_abandon_card_actions(actions)
		return
	if sub == CardData.CardSubType.BORROWED_SWORD:
		# 替换阶段已检查allowed。之后由借刀自身分阶段复核人物/武器：
		# Q20确认第二目标后允许原使用者最终死亡；交武器后不能再要求其留原槽。
		var borrowed_valid = func():
			return not _game_over and generation == _dying_lifecycle_generation \
				and revision == turn_manager.get_context_revision() and _has_character_body(p) and _has_character_body(target)
		await _resolve_paid_borrowed_sword(p, target, actions, borrowed_valid, quota_actor)
		await maybe_offer_trick_review.call()
		return
	if sub in [CardData.CardSubType.SNATCH, CardData.CardSubType.DISMANTLE]:
		var manual_pick = commanded_snatch and sub == CardData.CardSubType.SNATCH
		await _resolve_paid_steal(p, target, sub == CardData.CardSubType.SNATCH, zone, actions,
			fixed_valid, not replacements.is_empty() or manual_pick, quota_actor, manual_pick)
		await maybe_offer_trick_review.call()
		return
	if sub == CardData.CardSubType.DUEL:
		_sync_all_ui()
		var original_extra = extra_duel and replacements.is_empty()
		if not original_extra: turn_manager.use_card("duel", quota_actor)
		_reset_play_countdown_if_p0()
		var result = await _play_duel(p, target, original_extra, _is_philipp_unrespondable(actions))
		if (result is int and result == CHOICE_INVALID) or _game_over \
				or generation != _dying_lifecycle_generation or not turn_manager.same_effect_context(revision):
			_abandon_card_actions(actions)
		else:
			_complete_card_actions(actions)
			if not _pending_steve_prep_learners.is_empty():
				await _flush_steve_prep_learners()
			await maybe_offer_trick_review.call()
		_sync_all_ui()
		return
	_abandon_card_actions(actions)

func _can_replace_with_prep(p: Player) -> bool:
	return is_instance_valid(p) and players.has(p) and p.is_alive() and not _is_kneeling(p) \
		and _has_prep_skill(p) and p.prep_tokens > 0 and _skill_active_for_turn(p, "预习")

func _maybe_prep_fixed_effect(attacker: Player, target: Player, original_sub: int, allowed: Callable, replacements: Array, group_origin: bool = false, roster: Array[Player] = [], quota_actor: Variant = -1) -> int:
	var generation = _dying_lifecycle_generation
	roster.assign(_prep_group_roster(attacker))
	if not allowed.call():
		return CHOICE_INVALID
	var response_order = _character_order_from(attacker)
	if not response_order.is_empty():
		response_order.push_back(response_order.pop_front())
	var context_valid = func():
		return generation == _dying_lifecycle_generation and allowed.call() \
			and attacker.is_alive() and not _is_kneeling(attacker)
	var current_sub = original_sub
	for preparer in response_order:
		var valid = func(): return context_valid.call() and _can_replace_with_prep(preparer)
		while _can_replace_with_prep(preparer):
			if not context_valid.call(): return CHOICE_INVALID
			var current_target = _prep_other_single(attacker, roster) if current_sub in GLOBAL_TRICKS else target
			var candidates = _prep_effect_candidates(attacker, current_target, current_sub, group_origin and replacements.is_empty(), roster, quota_actor)
			if candidates.is_empty(): return current_sub
			var selected: int = -1
			if _prep_replace_override.is_valid():
				selected = await _prep_replace_override.call(preparer, attacker, target, current_sub, candidates.duplicate())
			elif _is_human(preparer):
				var buttons: Array = []
				for candidate in candidates: buttons.append("更换为" + CardData.get_type_name(candidate))
				_set_input_player(preparer)
				var choice = await _show_choice_popup("【预习】消耗1个已有标记，更换 %s 的【%s】？当前范围：%s。" \
					% [attacker.player_name, CardData.get_type_name(current_sub), current_target.player_name if current_target != null else "群体范围"], buttons, valid)
				selected = candidates[choice] if choice >= 0 and choice < candidates.size() else choice
			else:
				selected = await _choose_ai_response(preparer, "prep_replace", candidates,
					{"user": attacker.seat_index, "target": current_target.seat_index if current_target != null else -1, "original_sub": original_sub, "current_sub": current_sub})
			if selected == CHOICE_INVALID or not context_valid.call():
				return CHOICE_INVALID
			if not _can_replace_with_prep(preparer): break
			# 拒绝或超时后按当前牌询问下一个持有者。
			if not candidates.has(selected) or not _prep_effect_candidates(attacker, current_target, current_sub, group_origin and replacements.is_empty(), roster, quota_actor).has(selected):
				break
			var confirmed = func(): return valid.call() and _prep_effect_candidates(attacker, current_target, current_sub,
				group_origin and replacements.is_empty(), roster, quota_actor).has(selected)
			var applied = await _run_steve_borrowed_effect(preparer, "预习", _commit_prep_replacement.bind(
				preparer, attacker, current_target, original_sub, current_sub, selected, confirmed, allowed, generation, replacements))
			if applied == CHOICE_INVALID: return CHOICE_INVALID
			if applied == 0: break
			if selected not in GLOBAL_TRICKS and current_target != null: target = current_target
			current_sub = selected
			_sync_all_ui()
	return current_sub

func _commit_prep_replacement(preparer: Player, attacker: Player, target: Player, original_sub: int,
		current_sub: int, selected: int, confirmed: Callable, allowed: Callable, generation: int, replacements: Array) -> int:
	var intercepted = await _check_confirmed_skill_ei(preparer, "预习", confirmed)
	if intercepted == 1: return 0
	if intercepted == CHOICE_INVALID or not confirmed.call(): return CHOICE_INVALID
	preparer.prep_tokens -= 1
	if await _check_tim_breath(preparer, "预习") == CHOICE_INVALID or _game_over \
			or generation != _dying_lifecycle_generation or not allowed.call() \
			or not attacker.is_alive() or _is_kneeling(attacker):
		return CHOICE_INVALID
	_history_event("replacement", "%s 发动【预习】：%s 的【%s】视为【%s】使用" % [preparer.player_name, attacker.player_name,
		CardData.get_type_name(current_sub), CardData.get_type_name(selected)], attacker, [target] if target != null else [],
		{"original": original_sub, "from": current_sub, "effective": selected})
	replacements.append(selected)
	return 1

func _play_steal_card(attacker: Player, target: Player, is_snatch: bool):
	var card_name = "顺手牵羊" if is_snatch else "过河拆桥"
	var action = "获取" if is_snatch else "弃置"
	var revision = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	var valid = func():
		return not _game_over and revision == turn_manager.get_context_revision() \
			and generation == _dying_lifecycle_generation \
			and _has_character_body(attacker) and _has_character_body(target) \
			and target.is_alive() and not _is_kneeling(target)
	if not valid.call():
		return

	# 目标任何区域都没有牌 → 不能使用
	if not target.has_any_card():
		_update_debug("目标没有任何可%s的牌，无法使用【%s】" % [action, card_name])
		return

	# 选择牌的区域：使用者是玩家 0 时交互，否则 AI 随机
	var zone: String
	if _is_human(attacker):
		_set_input_player(attacker)
		zone = await _show_zone_picker(action, target, valid)
	else:
		zone = _pick_random_zone(target)

	if zone == "cancel":
		_update_debug("取消使用【%s】" % card_name)
		return

	if not valid.call() or zone not in ["hand", "equip", "judgment"]:
		return
	if (zone == "hand" and target.hand_size() == 0) \
			or (zone == "equip" and target.get_equip_slots().is_empty()) \
			or (zone == "judgment" and target.judgment_cards.is_empty()):
		return

	# 确认后消耗手牌
	var sub = CardData.CardSubType.SNATCH if is_snatch else CardData.CardSubType.DISMANTLE
	var actions: Array[CardActionEvent] = []
	if not await _consume_trick(attacker, sub, actions, [target]):
		return
	var replacements: Array = []
	var roster: Array[Player] = []
	var effect_sub = await _maybe_prep_fixed_effect(attacker, target, sub, valid, replacements, false, roster)
	await _resolve_prep_effect(attacker, [target], effect_sub, actions, replacements, valid, revision, zone, roster)

# One local effect, before any actual card leaves its zone. Costs/death/Sage
# never enter here. The caller supplies the real effect source, not a swap peer.
func _before_external_card_loss(source: Player, reason: String, losses: Array[Dictionary], allowed: Callable = Callable()) -> int:
	# Incomplete/private reaction must not alter existing legacy cleanup paths,
	# including a hidden placeholder that has no physical card to protect.
	if not _david_rules_enabled or (not _card_loss_reaction_override.is_valid() and not _wrestling_rules_enabled) or losses.is_empty() \
			or reason not in ["dismantle", "snatch", "ice_sword", "equipment_swap", "disarm", "borrowed_weapon", "chixiong", "homophobia", "gou_lian", "zhuangbi", "campus", "medicine", "corruption"]:
		return CardLossTransaction.Outcome.ALLOW
	var tx = CardLossTransaction.new(source, reason, losses)
	var revision = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	var registry = unit_registry.generation()
	var space = terrain_markers()
	var source_revision = source.awakening_revision if source != null else -1
	var source_life = source.life_state if source != null else -1
	var source_general = source.general_name if source != null else ""
	var valid = func(): return not _game_over and revision == turn_manager.get_context_revision() \
		and generation == _dying_lifecycle_generation and registry == unit_registry.generation() and space == terrain_markers() \
		and tx.valid() and (not allowed.is_valid() or allowed.call()) \
		and (source == null or (_has_character_body(source) and source.awakening_revision == source_revision and source.life_state == source_life and source.general_name == source_general))
	if not valid.call(): return CardLossTransaction.Outcome.INVALIDATED
	var owners: Array[Player] = []
	var order: Array[Player] = []
	if is_instance_valid(source) and _has_character_body(source):
		order = _character_order_from(_retained_effect_anchor(source))
	if order.is_empty(): order = players
	for owner in order:
		if owner != source and owner.is_alive() and _has_wrestling_owner(owner) \
				and losses.any(func(atom): return atom.owner == owner):
			owners.append(owner)
	for owner in owners:
		if _card_loss_pending.has(owner.get_instance_id()):
			tx.close()
			return CardLossTransaction.Outcome.INVALIDATED
	for owner in owners:
		_card_loss_pending[owner.get_instance_id()] = tx
	var result = CardLossTransaction.Outcome.ALLOW
	var responder: Player = null
	var input_before = _input_seat
	var diagnostic = _card_loss_reaction_override.is_valid()
	for owner in owners:
		var reply = await _card_loss_reaction_override.call(owner, tx, valid) if diagnostic else await _choose_wrestling(owner, tx, valid)
		if not valid.call() or reply not in [CardLossTransaction.Outcome.ALLOW, CardLossTransaction.Outcome.PREVENTED]:
			result = CardLossTransaction.Outcome.INVALIDATED
			break
		if reply == CardLossTransaction.Outcome.PREVENTED:
			responder = owner
			result = reply
			break
	for owner in owners:
		if _card_loss_pending.get(owner.get_instance_id()) == tx: _card_loss_pending.erase(owner.get_instance_id())
	tx.close()
	# Confirmation commits prevention before the counter can change cards/life.
	# Never rerun the old-card snapshot after an authorized Duel response.
	if result == CardLossTransaction.Outcome.PREVENTED and not diagnostic:
		var wr_outcome: int = await _run_steve_borrowed_effect(responder, "我要跟你摔角", func() -> int:
			var wr_valid = func(): return not _game_over and generation == _dying_lifecycle_generation \
				and revision == turn_manager.get_context_revision() and _has_character_body(responder) \
				and responder.is_alive() and _has_wrestling_owner(responder)
			var ei_wr = await _check_confirmed_skill_ei(responder, "我要跟你摔角", wr_valid)
			if ei_wr == CHOICE_INVALID or generation != _dying_lifecycle_generation or revision != turn_manager.get_context_revision():
				return CardLossTransaction.Outcome.INVALIDATED
			if ei_wr == 1:
				return CardLossTransaction.Outcome.ALLOW
			responder.wrestle_round = turn_manager.rounds.round_id
			_history_event("skill", "%s 发动【我要跟你摔角】：防止本次失牌效果" % responder.player_name, responder)
			var lose_wr = func(t: Player) -> int:
				if _wrestling_duel_legal(responder, t):
					var wr_extra = await _resolve_wrestling_counter(responder, t)
					return CHOICE_INVALID if wr_extra == CHOICE_INVALID else 1
				return 0
			var wr_scope: Array = [source] if source != null else []
			if await _check_tim_breath(responder, "我要跟你摔角", wr_scope, lose_wr) == CHOICE_INVALID:
				return CardLossTransaction.Outcome.INVALIDATED
			var lease = RefCounted.new()
			_wrestling_resolving[lease.get_instance_id()] = lease
			var counter_result = await _resolve_wrestling_counter(responder, source)
			_wrestling_resolving.erase(lease.get_instance_id())
			if counter_result == CHOICE_INVALID or generation != _dying_lifecycle_generation or revision != turn_manager.get_context_revision():
				return CardLossTransaction.Outcome.INVALIDATED
			return CardLossTransaction.Outcome.PREVENTED
		)
		if wr_outcome != CardLossTransaction.Outcome.PREVENTED:
			if generation == _dying_lifecycle_generation and revision == turn_manager.get_context_revision():
				_input_seat = input_before
			return wr_outcome
	if generation == _dying_lifecycle_generation and revision == turn_manager.get_context_revision(): _input_seat = input_before
	return result

func _wrestling_ready(owner: Player) -> bool:
	return _has_wrestling_skill(owner) and _has_character_body(owner) \
		and owner.is_alive() and _skill_active_for_turn(owner, "我要跟你摔角") and not _is_kneeling(owner) \
		and turn_manager.rounds != null and turn_manager.rounds.round_id > 0 \
		and owner.wrestle_round != turn_manager.rounds.round_id

func _choose_wrestling(owner: Player, tx: CardLossTransaction, allowed: Callable) -> int:
	if not _wrestling_ready(owner): return CardLossTransaction.Outcome.ALLOW
	var round_id = turn_manager.rounds.round_id
	var valid = func(): return allowed.call() and _wrestling_ready(owner) and turn_manager.rounds.round_id == round_id
	var reply: int
	if _wrestling_choice_override.is_valid(): reply = await _wrestling_choice_override.call(owner, valid)
	elif not _is_human(owner): reply = 1
	else:
		_set_input_player(owner)
		var detail = "并对效果来源使用额外决斗。" if _wrestling_duel_legal(owner, tx.source) else "此次没有合法的反击决斗目标。"
		var chosen = await _show_choice_popup("【我要跟你摔角】本轮是否防止此次失牌？" + detail, ["发动摔角"], valid)
		reply = CHOICE_INVALID if chosen == CHOICE_INVALID else (1 if chosen == 0 else 0)
	if not valid.call() or reply not in [-1, 0, 1]: return CardLossTransaction.Outcome.INVALIDATED
	return CardLossTransaction.Outcome.PREVENTED if reply == 1 else CardLossTransaction.Outcome.ALLOW

func _wrestling_duel_legal(owner: Player, source: Player) -> bool:
	return is_instance_valid(source) and source != owner and _has_character_body(source) and source.is_alive() \
		and owner.is_alive() and not _is_kneeling(source) and not _is_kneeling(owner) \
		and _can_target_body(owner, source) and _mountain_allows_single_declaration(owner, source) \
		and source.effective_armor() != CardData.CardSubType.ZHANQI and not _awake_blocks(source, 2)

func _resolve_wrestling_counter(owner: Player, source: Player) -> int:
	# Q6/Q10/Q11: prevention remains committed even without a legal Duel target.
	if not _wrestling_duel_legal(owner, source): return 0
	var revision = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	var general_revision = owner.awakening_revision
	var valid = func(): return not _game_over and generation == _dying_lifecycle_generation \
		and revision == turn_manager.get_context_revision() and owner.awakening_revision == general_revision \
		and _has_character_body(owner) and _has_character_body(source) and owner.is_alive() and source.is_alive()
	var card = CardBase.create(CardData.CardSubType.DUEL)
	var actions: Array[CardActionEvent] = [_record_card_action(owner, card, CardActionEvent.Kind.USE, false, true, [source])]
	var replacements: Array = []
	var roster: Array[Player] = []
	var quota_actor = ActorIdentity.key_for(players, unit_registry, owner)
	var sub = await _maybe_prep_fixed_effect(owner, source, card.sub_type, valid, replacements, false, roster, quota_actor)
	await _resolve_prep_effect(owner, [source], sub, actions, replacements, valid, revision, "", roster, true, quota_actor)
	# The shared dispatcher owns completion, including replacements/counters.
	# A technically abandoned counter cannot silently complete its paid parent.
	# Normal victory remains a terminal result, not a technical prompt failure.
	return 0 if _game_over or actions[0].settlement_completed else CHOICE_INVALID

func _hand_loss_atoms(target: Player, count: int) -> Array[Dictionary]:
	var selection = HandSelection.new(target)
	var atoms: Array[Dictionary] = []
	for i in selection.defaults(count):
		atoms.append({"owner": target, "zone": "hand" if i < selection.hand.size() else "determined",
			"index": i if i < selection.hand.size() else i - selection.hand.size(), "card": selection.cards[i]})
	return atoms

func _equipment_loss_atoms(target: Player, slots: Array[String]) -> Array[Dictionary]:
	var atoms: Array[Dictionary] = []
	for slot in slots:
		var card = _equipment_resource_for_pick(target, slot)
		if card != null: atoms.append({"owner": target, "zone": "equip", "slot": slot, "card": card})
	return atoms

# 已支付的拆/顺效果入口：不再取手牌、不重发使用事实。
# 原入口仍在支付前选区域；替换后按PREP-12强制选原目标的一张牌。
func _resolve_paid_steal(attacker: Player, target: Player, is_snatch: bool, zone: String, actions: Array[CardActionEvent], valid: Callable, forced_pick: bool = false, quota_actor: Variant = -1, must_choose := false):
	var sub = CardData.CardSubType.SNATCH if is_snatch else CardData.CardSubType.DISMANTLE
	var card_name = "顺手牵羊" if is_snatch else "过河拆桥"
	if not valid.call():
		_abandon_card_actions(actions)
		return
	turn_manager.use_card("steal", quota_actor)
	_reset_play_countdown_if_p0()
	_update_debug("%s 对 %s 使用【%s】" % [attacker.player_name, target.player_name, card_name])
	_history_event("target", "%s 对 %s 使用【%s】" % [attacker.player_name, target.player_name, card_name], attacker, [target])

	# 成为目标时先处理烈火盾；无效后不选装备、不移动任何目标牌。
	var shield_result = await _try_liehuo_nullify_result(target, sub, valid)
	if shield_result != LiehuoOutcome.NOT_USED:
		if shield_result == LiehuoOutcome.PREVENTED:
			_complete_card_actions(actions)
		else:
			_abandon_card_actions(actions)
		_sync_all_ui()
		return
	if not valid.call():
		_abandon_card_actions(actions)
		return

	# 无懈可击：效果即将对目标生效前
	var nullified = await _ask_nullification_chain_result("%s的【%s】即将对 %s 生效，是否打出一张【无懈可击】？" % [attacker.player_name, card_name, target.player_name], valid, attacker, target, {}, 0, _is_philipp_unrespondable(actions))
	if nullified == NullificationOutcome.INVALIDATED:
		_abandon_card_actions(actions)
		return
	if nullified == NullificationOutcome.NULLIFIED:
		_public_result("【%s】对 %s 的效果被【无懈可击】抵消" % [card_name, target.player_name])
		_complete_card_actions(actions)
		_sync_all_ui()
		return

	if not valid.call():
		_abandon_card_actions(actions)
		return
	if forced_pick:
		if await _resolve_forced_steal_pick(attacker, target, is_snatch, valid, must_choose) == CHOICE_INVALID:
			_abandon_card_actions(actions)
		else:
			_complete_card_actions(actions)
		_sync_all_ui()
		return
	var outcome
	match zone:
		"hand": outcome = await _steal_hand(attacker, target, is_snatch, card_name, valid)
		"equip": outcome = await _steal_equip(attacker, target, is_snatch, card_name, valid)
		"judgment": outcome = await _steal_judgment(attacker, target, is_snatch, card_name, valid)
	if outcome is int and outcome == CHOICE_INVALID:
		_abandon_card_actions(actions)
		return
	if outcome is int and outcome == CardLossTransaction.Outcome.PREVENTED:
		_complete_card_actions(actions)
		_sync_all_ui()
		return

	if not valid.call():
		_abandon_card_actions(actions)
		return
	_complete_card_actions(actions)
	if not _pending_steve_prep_learners.is_empty():
		if await _flush_steve_prep_learners() == CHOICE_INVALID:
			return
	_sync_all_ui()

# PREP-12：已付费换牌后，全部合法牌在同一个基础读条窗口选择。
# 手牌只显示背面/序号，不向使用者暴露目标具体手牌；超时在全体牌中随机。
func _resolve_forced_steal_pick(attacker: Player, target: Player, is_snatch: bool, allowed: Callable, must_choose := false) -> int:
	var hand_snapshot = HandSelection.new(target)
	var judgments = target.judgment_cards.duplicate()
	var equips: Dictionary = {}
	var choices: Array = []
	var labels: Array = []
	for i in hand_snapshot.cards.size():
		choices.append({"zone": "hand", "index": i})
		labels.append("手牌 %d（背面）" % (i + 1))
	for slot in target.get_equip_slots():
		var card = _equipment_resource_for_pick(target, slot)
		equips[slot] = card
		choices.append({"zone": "equip", "slot": slot})
		labels.append("%s：%s" % [Player.EQUIP_SLOT_NAMES[slot], CardData.get_type_name(target.equipment[slot])])
	for i in judgments.size():
		choices.append({"zone": "judgment", "index": i})
		labels.append("判定：" + judgments[i].card_name)
	var valid = func():
		if not allowed.call() or target.hand != hand_snapshot.hand or target.determined_cards != hand_snapshot.determined \
				or target.judgment_cards != judgments or target.get_equip_slots().size() != equips.size():
			return false
		for slot in equips:
			if not target.equipment.has(slot) or _equipment_resource_for_pick(target, slot) != equips[slot]: return false
		return true
	if not valid.call(): return CHOICE_INVALID
	if choices.is_empty(): return 0
	var selected: int
	if must_choose:
		if _is_human(attacker):
			_set_input_player(attacker)
			selected = await _show_choice_popup("【顺手牵羊】请选择 %s 的一张牌" % target.player_name,
				labels, valid, false, STEP_SECONDS, [], true)
		else:
			selected = 0
	elif _prep_steal_pick_override.is_valid():
		selected = await _prep_steal_pick_override.call(choices.duplicate(true))
	elif _is_human(attacker):
		_set_input_player(attacker)
		selected = await _show_sao_reveal_picker(labels, valid, "选择%s %s 的一张牌（不能取消，超时随机）：" \
			% ["获得" if is_snatch else "弃置", target.player_name], false)
	else:
		selected = ai_driver.rng.randi_range(0, choices.size() - 1)
	if selected == CHOICE_INVALID or not valid.call(): return CHOICE_INVALID
	if selected == -1:
		selected = 0 if must_choose else ai_driver.rng.randi_range(0, choices.size() - 1)
	if selected < 0 or selected >= choices.size(): return CHOICE_INVALID
	var choice: Dictionary = choices[selected]
	var atoms: Array[Dictionary] = []
	match choice.zone:
		"hand":
			var i = int(choice.index)
			atoms.append({"owner": target, "zone": "hand" if i < hand_snapshot.hand.size() else "determined",
				"index": i if i < hand_snapshot.hand.size() else i - hand_snapshot.hand.size(), "card": hand_snapshot.cards[i]})
		"equip":
			var loss_slots: Array[String] = [str(choice.slot)]
			atoms = _equipment_loss_atoms(target, loss_slots)
		"judgment": atoms.append({"owner": target, "zone": "judgment", "index": int(choice.index), "card": judgments[choice.index]})
	var boundary = await _before_external_card_loss(attacker, "snatch" if is_snatch else "dismantle", atoms, valid)
	if boundary == CardLossTransaction.Outcome.INVALIDATED: return CHOICE_INVALID
	if boundary == CardLossTransaction.Outcome.PREVENTED: return 0
	var taken: CardBase
	match choice.zone:
		"hand":
			var cards = hand_snapshot.take([int(choice.index)], 1)
			if cards.size() != 1: return CHOICE_INVALID
			taken = cards[0]
			if is_snatch: attacker.append_hand_card_silent(taken)
		"equip":
			taken = target.remove_equipment(choice.slot)
			if taken == null: return CHOICE_INVALID
			if is_snatch:
				attacker.determined_cards.append(taken)
				if taken.sub_type == CardData.CardSubType.HIDDEN_EQUIPMENT:
					if await _declare_stolen_hidden_equipment(target, attacker, taken, allowed) == CHOICE_INVALID: return CHOICE_INVALID
		"judgment":
			taken = judgments[choice.index]
			target.judgment_cards.remove_at(choice.index)
			if is_snatch: attacker.determined_cards.append(taken)
	if not is_snatch and taken != null: deck.discard(taken)
	_update_debug("%s %s %s 的一张%s牌" % [attacker.player_name, "获得" if is_snatch else "弃置", target.player_name,
		"手" if choice.zone == "hand" else ("装备" if choice.zone == "equip" else "判定")])
	# The selected old card has moved. Do not reuse the pre-move hand snapshot
	# after awakening has drawn new cards into this same hand.
	if choice.zone == "hand" and await _await_hand_awakening(target) == CHOICE_INVALID: return CHOICE_INVALID
	if not allowed.call(): return CHOICE_INVALID
	return 0

# 手牌：目标 -1；顺手牵羊时自己 +1
func _steal_hand(attacker: Player, target: Player, is_snatch: bool, card_name: String, allowed: Callable = Callable()):
	if target.hand_size() <= 0:
		_update_debug("目标没有手牌")
		return
	# 不从空牌区生成任意牌；盾仅在拆/顺成为目标的公共入口询问。
	if target.is_dead() or target.hand_size() == 0:
		return
	var boundary = await _before_external_card_loss(attacker, "snatch" if is_snatch else "dismantle", _hand_loss_atoms(target, 1), allowed)
	if boundary == CardLossTransaction.Outcome.INVALIDATED: return CHOICE_INVALID
	if boundary == CardLossTransaction.Outcome.PREVENTED: return CardLossTransaction.Outcome.PREVENTED
	var taken: CardBase = target.take_hand_cards(1)[0]
	if is_snatch:
		# 任意牌仍为 null；具体牌保持同一资源、类型和来源元数据。
		attacker.append_hand_card_silent(taken)
		_update_debug("%s 获得 %s 的 1 张手牌（自己手牌 %d 张）" % [attacker.player_name, target.player_name, attacker.hand_size()])
	else:
		if taken != null:
			deck.discard(taken)
		_update_debug("%s 弃置了 %s 的 1 张手牌（目标剩 %d 张）" % [attacker.player_name, target.player_name, target.hand_size()])
	if await _await_hand_awakening(target) == CHOICE_INVALID: return CHOICE_INVALID
	if allowed.is_valid() and not allowed.call(): return CHOICE_INVALID

# 装备：目标失去该装备；顺手牵羊时放入自己「已确定的牌」
func _equipment_resource_for_pick(p: Player, slot: String) -> CardBase:
	if p.equipment.get(slot, -1) == CardData.CardSubType.HIDDEN_EQUIPMENT:
		return p.get_hidden_equipment_card(slot)
	return p.get_equipment_card(slot)

func _steal_equip(attacker: Player, target: Player, is_snatch: bool, card_name: String, allowed: Callable = Callable()):
	var slots = target.get_equip_slots()
	if slots.is_empty():
		_update_debug("目标没有装备牌")
		return
	# 选槽弹窗可能等待其他动作；记录当时各槽实体，而不是仅记类型。
	var offered_cards := {}
	for offered_slot in slots:
		offered_cards[offered_slot] = _equipment_resource_for_pick(target, offered_slot)
	var revision = turn_manager.get_context_revision()
	var valid = func():
		return not _game_over and revision == turn_manager.get_context_revision() \
			and _has_character_body(attacker) and _has_character_body(target) and target.is_alive() \
			and (not allowed.is_valid() or allowed.call())

	var slot: String
	if _is_human(attacker):
		_set_input_player(attacker)
		slot = await _show_equip_picker(target, slots, "选择要处理的装备：", valid)
		if slot == "cancel":
			_update_debug("取消选择装备，【%s】未生效（牌已消耗）" % card_name)
			return
	else:
		slot = slots[ai_driver.rng.randi_range(0, slots.size() - 1)]

	if not valid.call() or not slots.has(slot) or not target.equipment.has(slot):
		return CHOICE_INVALID
	var selected_card: CardBase = offered_cards.get(slot, null)
	if selected_card != null and _equipment_resource_for_pick(target, slot) != selected_card:
		return CHOICE_INVALID
	var sub = target.equipment[slot]
	if _game_over or target.is_dead() or target.equipment.get(slot, -1) != sub \
			or (selected_card != null and _equipment_resource_for_pick(target, slot) != selected_card):
		return CHOICE_INVALID
	var loss_slots: Array[String] = [slot]
	var boundary = await _before_external_card_loss(attacker, "snatch" if is_snatch else "dismantle", _equipment_loss_atoms(target, loss_slots), valid)
	if boundary == CardLossTransaction.Outcome.INVALIDATED: return CHOICE_INVALID
	if boundary == CardLossTransaction.Outcome.PREVENTED: return CardLossTransaction.Outcome.PREVENTED
	# 持久状态由原牌在卸下/装备时保存恢复；入手不授予佩戴效果。
	var equipment_card = target.remove_equipment(slot)
	if equipment_card == null:
		return
	if is_snatch:
		attacker.determined_cards.append(equipment_card)
		if sub == CardData.CardSubType.HIDDEN_EQUIPMENT:
			if await _declare_stolen_hidden_equipment(target, attacker, equipment_card, valid) == CHOICE_INVALID:
				return CHOICE_INVALID
		_update_debug("%s 获得 %s 的【%s】，已加入你的「已确定的牌」" % [attacker.player_name, target.player_name, CardData.get_type_name(sub)])
	else:
		deck.discard(equipment_card)
		_update_debug("%s 弃置了 %s 的【%s】" % [attacker.player_name, target.player_name, CardData.get_type_name(sub)])

# C-S4c：同类最后一个武器／防具名称被声明后，任何牌区该类暗置牌立即暗置入弃牌堆。
func _claim_equipment_name(sub: CardData.CardSubType, card: CardBase = null) -> void:
	if not equipment_pool.claim(sub, card):
		return
	var category = CardData.get_equipment_slot_type(sub)
	if category == "weapon" or category == "armor":
		_discard_exhausted_hidden_category(category)

func _discard_exhausted_hidden_category(category: String) -> void:
	if category != "weapon" and category != "armor":
		return
	var names = SAO_WEAPON_SUBS if category == "weapon" else SAO_ARMOR_SUBS
	for sub in names:
		if not equipment_pool.is_claimed(sub):
			return
	var removed := 0
	for p in players:
		for slot in p.get_equip_slots():
			var equipped_hidden = p.get_hidden_equipment_card(slot)
			if equipped_hidden != null and equipped_hidden.hidden_category == category:
				p.remove_equipment(slot)
				deck.discard(equipped_hidden)
				removed += 1
		for cards in [p.hand, p.determined_cards, p.judgment_cards]:
			for i in range(cards.size() - 1, -1, -1):
				var zone_card: CardBase = cards[i]
				if zone_card != null and zone_card.sub_type == CardData.CardSubType.HIDDEN_EQUIPMENT \
						and zone_card.hidden_category == category:
					if is_same(cards,p.hand): p.take_hand_card_at(i)
					else: cards.remove_at(i)
					if _pending_determined_card == zone_card:
						_pending_determined_card = null
					deck.discard(zone_card)
					removed += 1
	if removed > 0:
		_public_result("同类装备名称已全部声明，%d 张暗置%s进入弃牌堆" % [removed, "武器" if category == "weapon" else "防具"])
		_sync_all_ui()
		_refresh_detail_popup()

# EQ-04：已占用名称只允许由同一张未弃置的具体原牌再次声明；任意暗置牌不能造第二张。
func _can_declare_hidden_name(card: CardBase, sub: CardData.CardSubType) -> bool:
	if not equipment_pool.is_claimed(sub):
		return true
	return card.hidden_original_sub_type == sub \
		and equipment_pool.is_claimed_original(sub, card) and not deck._discard.has(card)

# E-03：暗置装备被顺走后，原持有者声明；同类名称耗尽改按C-S4c立即弃置。
func _hidden_declaration_options(card: CardBase) -> Array[int]:
	var options: Array[int] = []
	match card.hidden_category:
		"weapon":
			for sub in SAO_WEAPON_SUBS:
				if _can_declare_hidden_name(card, sub):
					options.append(sub)
		"armor":
			for sub in SAO_ARMOR_SUBS:
				if _can_declare_hidden_name(card, sub):
					options.append(sub)
		"mount":
			options.append_array(SAO_MOUNT_SUBS)
	if card.hidden_original_sub_type >= 0:
		for i in range(options.size() - 1, -1, -1):
			if options[i] != card.hidden_original_sub_type:
				options.remove_at(i)
	return options

func _default_stolen_hidden_sub(card: CardBase, options: Array[int]) -> int:
	if options.is_empty():
		return -1
	# 已具体化的原牌不能因取消/超时重新命名。
	if card.hidden_original_sub_type >= 0:
		return options[0]
	match card.hidden_category:
		"weapon":
			if options.has(CardData.CardSubType.CALAMITY_SWORD):
				return CardData.CardSubType.CALAMITY_SWORD
		"armor":
			if options.has(CardData.CardSubType.CALAMITY_ROBE):
				return CardData.CardSubType.CALAMITY_ROBE
		"mount":
			var mules: Array[int] = []
			for sub in [CardData.CardSubType.MULE_MINUS, CardData.CardSubType.MULE_PLUS]:
				if options.has(sub):
					mules.append(sub)
			if not mules.is_empty():
				return mules[randi() % mules.size()]
	return options[randi() % options.size()]

func _declare_stolen_hidden_equipment(original_holder: Player, recipient: Player, card: CardBase,
		allowed: Callable = Callable()):
	if card == null or card.sub_type != CardData.CardSubType.HIDDEN_EQUIPMENT \
			or not recipient.determined_cards.has(card) or (allowed.is_valid() and not allowed.call()):
		return
	var options = _hidden_declaration_options(card)
	if options.is_empty():
		_update_debug("暗置装备无可声明名称，仍保持暗置")
		return
	var chosen: int = -1
	if _sao_transfer_declare_override.is_valid():
		chosen = _sao_transfer_declare_override.call()
	elif _is_human(original_holder):
		var names: Array = []
		for sub in options:
			names.append(CardData.get_type_name(sub))
		_set_input_player(original_holder)
		var idx = await _show_sao_reveal_picker(names, allowed)
		if allowed.is_valid() and idx == CHOICE_INVALID:
			return CHOICE_INVALID
		if idx >= 0 and idx < options.size():
			chosen = options[idx]
	else:
		# AI 的确定性声明策略；不改变人类玩家的名称选择。
		chosen = options[0]
	if allowed.is_valid() and (chosen == CHOICE_INVALID or not allowed.call()):
		return CHOICE_INVALID
	if chosen < 0:
		chosen = _default_stolen_hidden_sub(card, options)
	if _game_over or card.sub_type != CardData.CardSubType.HIDDEN_EQUIPMENT \
			or not recipient.determined_cards.has(card) \
			or not options.has(chosen) or not _hidden_declaration_options(card).has(chosen):
		return
	card.sub_type = chosen
	card.card_name = CardData.get_type_name(chosen)
	card.description = CardData.CARD_DESCRIPTIONS.get(chosen, "")
	card.hidden_category = ""
	card.hidden_original_sub_type = -1
	if chosen != CardData.CardSubType.MOUNT_PLUS and chosen != CardData.CardSubType.MOUNT_MINUS \
			and chosen != CardData.CardSubType.MULE_PLUS and chosen != CardData.CardSubType.MULE_MINUS:
		_claim_equipment_name(chosen, card)
	_public_result("%s 声明被顺走的暗置装备为【%s】" % [original_holder.player_name, card.card_name])

# 【没用】交换时先完成原牌移动，再由原持有者声明；与顺走共用合法名称和取消默认。
func _declare_exchanged_hidden_equipment(original_holder: Player, recipient: Player,
		slot: String, card: CardBase) -> void:
	if card == null or card.sub_type != CardData.CardSubType.HIDDEN_EQUIPMENT \
			or recipient.get_hidden_equipment_card(slot) != card:
		return
	var options = _hidden_declaration_options(card)
	if options.is_empty():
		_update_debug("交换后的暗置装备无可声明名称，仍保持暗置")
		return
	var chosen: int = -1
	if _sao_transfer_declare_override.is_valid():
		chosen = _sao_transfer_declare_override.call()
	elif _is_human(original_holder):
		var names: Array = []
		for sub in options:
			names.append(CardData.get_type_name(sub))
		_set_input_player(original_holder)
		var idx = await _show_sao_reveal_picker(names)
		if idx >= 0 and idx < options.size():
			chosen = options[idx]
	else:
		chosen = options[0]
	if chosen < 0:
		chosen = _default_stolen_hidden_sub(card, options)
	if _game_over or recipient.get_hidden_equipment_card(slot) != card \
			or not options.has(chosen) or not _hidden_declaration_options(card).has(chosen):
		return
	if _reveal_hidden_slot_as(recipient, slot, card, chosen):
		_public_result("%s 声明交换离区的暗置装备为【%s】" % [original_holder.player_name, card.card_name])

# 判定牌：目标失去；顺手牵羊时放入自己「已确定的牌」
func _steal_judgment(attacker: Player, target: Player, is_snatch: bool, card_name: String, allowed: Callable = Callable()):
	if target.judgment_cards.is_empty():
		_update_debug("目标没有判定牌")
		return
	if target.is_dead() or target.judgment_cards.is_empty():
		return
	var atoms: Array[Dictionary] = [{"owner": target, "zone": "judgment", "index": target.judgment_cards.size() - 1, "card": target.judgment_cards.back()}]
	var boundary = await _before_external_card_loss(attacker, "snatch" if is_snatch else "dismantle", atoms, allowed)
	if boundary == CardLossTransaction.Outcome.INVALIDATED: return CHOICE_INVALID
	if boundary == CardLossTransaction.Outcome.PREVENTED: return CardLossTransaction.Outcome.PREVENTED
	var card = target.judgment_cards.pop_back()
	if is_snatch:
		attacker.determined_cards.append(card)
		_update_debug("%s 获得 %s 的判定牌【%s】，已加入你的「已确定的牌」" % [attacker.player_name, target.player_name, card.card_name])
	else:
		deck.discard(card)
		_update_debug("%s 弃置了 %s 的判定牌【%s】" % [attacker.player_name, target.player_name, card.card_name])

# AI 随机选一个目标有牌的区域
func _pick_random_zone(target: Player) -> String:
	var zones: Array[String] = []
	if target.hand_size() > 0:
		zones.append("hand")
	if not target.get_equip_slots().is_empty():
		zones.append("equip")
	if not target.judgment_cards.is_empty():
		zones.append("judgment")
	if zones.is_empty():
		return "cancel"
	return zones[ai_driver.rng.randi_range(0, zones.size() - 1)]

# 选择牌区域弹窗（手牌/装备牌/判定牌）——锚点布局，窗口缩放自动居中
func _show_zone_picker(action: String, target: Player, allowed: Callable = Callable(), timed_budget: float = -1.0) -> String:
	# 测试钩子：跳过 UI 直接返回区域名
	if _zone_pick_override.is_valid():
		return _zone_pick_override.call()
	var revision = turn_manager.get_context_revision()
	var valid = func():
		return not _game_over and revision == turn_manager.get_context_revision() \
			and _has_character_body(target) and target.is_alive() \
			and (not allowed.is_valid() or allowed.call())
	if not valid.call(): return ""
	var answer = ChoicePromptAnswer.new()

	var overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.55)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 100

	var vbox = VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	overlay.add_child(vbox)

	var label = Label.new()
	label.text = "选择%s %s 的牌：" % [action, target.player_name]
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(1, 0.9, 0.7))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(500, 60)
	vbox.add_child(label)

	var hbox = HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 20)
	vbox.add_child(hbox)

	var hand_btn = Button.new()
	hand_btn.text = "手牌（%d 张）" % target.hand_size()
	hand_btn.custom_minimum_size = Vector2(160, 44)
	hand_btn.disabled = target.hand_size() <= 0
	hand_btn.pressed.connect(func(): answer.submit(0), CONNECT_ONE_SHOT)
	hbox.add_child(hand_btn)

	var equip_btn = Button.new()
	equip_btn.text = "装备牌（%d 件）" % target.get_equip_slots().size()
	equip_btn.custom_minimum_size = Vector2(160, 44)
	equip_btn.disabled = target.get_equip_slots().is_empty()
	equip_btn.pressed.connect(func(): answer.submit(1), CONNECT_ONE_SHOT)
	hbox.add_child(equip_btn)

	var judgment_btn = Button.new()
	judgment_btn.text = "判定牌（%d 张）" % target.judgment_cards.size()
	judgment_btn.custom_minimum_size = Vector2(160, 44)
	judgment_btn.disabled = target.judgment_cards.is_empty()
	judgment_btn.pressed.connect(func(): answer.submit(2), CONNECT_ONE_SHOT)
	hbox.add_child(judgment_btn)

	var cancel_btn = Button.new()
	cancel_btn.text = "取消"
	cancel_btn.custom_minimum_size = Vector2(160, 44)
	cancel_btn.modulate = Color(0.7, 0.7, 0.7)
	cancel_btn.pressed.connect(func(): answer.submit(-1), CONNECT_ONE_SHOT)
	vbox.add_child(cancel_btn)

	var result = await _wait_choice_prompt(overlay, answer, valid, timed_budget >= 0.0, timed_budget)
	if result == CHOICE_INVALID: return ""
	return ["hand", "equip", "judgment"][result] if result >= 0 and result < 3 else "cancel"

# 选择具体装备弹窗——锚点布局，窗口缩放自动居中
func _show_equip_picker(target: Player, slots: Array[String], title: String = "选择要处理的装备：", allowed: Callable = Callable()) -> String:
	# 测试钩子：跳过 UI 直接返回槽位
	if _equip_pick_override.is_valid():
		return _equip_pick_override.call()
	var revision = turn_manager.get_context_revision()
	var candidates = slots.duplicate()
	var originals: Dictionary = {}
	for slot in candidates: originals[slot] = _equipment_resource_for_pick(target, slot)
	var valid = func():
		return not _game_over and revision == turn_manager.get_context_revision() \
			and _has_character_body(target) and target.is_alive() \
			and (not allowed.is_valid() or allowed.call())
	if not valid.call(): return ""
	var answer = ChoicePromptAnswer.new()
	var overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.55)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 100

	var vbox = VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	overlay.add_child(vbox)

	var label = Label.new()
	label.text = title
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(1, 0.9, 0.7))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(500, 60)
	vbox.add_child(label)

	var hbox = HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 20)
	vbox.add_child(hbox)

	for i in candidates.size():
		var slot = candidates[i]
		var btn = Button.new()
		var sub = target.equipment[slot]
		btn.text = "%s：%s" % [Player.EQUIP_SLOT_NAMES[slot], CardData.get_type_name(sub)]
		btn.custom_minimum_size = Vector2(160, 44)
		btn.pressed.connect(func(): answer.submit(i), CONNECT_ONE_SHOT)
		hbox.add_child(btn)

	var cancel_btn = Button.new()
	cancel_btn.text = "取消"
	cancel_btn.custom_minimum_size = Vector2(160, 44)
	cancel_btn.modulate = Color(0.7, 0.7, 0.7)
	cancel_btn.pressed.connect(func(): answer.submit(-1), CONNECT_ONE_SHOT)
	vbox.add_child(cancel_btn)

	var result = await _wait_choice_prompt(overlay, answer, valid, false)
	if result == CHOICE_INVALID: return ""
	if result < 0: return "cancel"
	if result >= candidates.size(): return ""
	var chosen: String = candidates[result]
	if originals[chosen] == null or _equipment_resource_for_pick(target, chosen) != originals[chosen]: return ""
	return chosen

# 坐骑槽满时：选择要顶掉的马（锚点居中弹窗）
func _show_mount_replace_picker(p: Player, allowed: Callable = Callable()) -> String:
	if _mount_replace_override.is_valid():
		return _mount_replace_override.call()
	var revision = turn_manager.get_context_revision()
	var candidates = p.get_mount_slots()
	var originals: Dictionary = {}
	for slot in candidates: originals[slot] = _equipment_resource_for_pick(p, slot)
	var valid = func():
		return not _game_over and _has_character_body(p) and p.is_alive() \
			and revision == turn_manager.get_context_revision() \
			and (not allowed.is_valid() or allowed.call())
	if not valid.call(): return ""
	var answer = ChoicePromptAnswer.new()
	var overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.55)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 100

	var vbox = VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	overlay.add_child(vbox)

	var label = Label.new()
	label.text = "坐骑槽位已满（4/4）\n选择要顶掉的马："
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(1, 0.9, 0.7))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(500, 60)
	vbox.add_child(label)

	var hbox = HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 20)
	vbox.add_child(hbox)

	for i in candidates.size():
		var slot = candidates[i]
		var btn = Button.new()
		btn.text = "%s：%s" % [Player.EQUIP_SLOT_NAMES[slot], CardData.get_type_name(p.equipment[slot])]
		btn.custom_minimum_size = Vector2(160, 44)
		btn.pressed.connect(func(): answer.submit(i), CONNECT_ONE_SHOT)
		hbox.add_child(btn)

	var cancel_btn = Button.new()
	cancel_btn.text = "取消"
	cancel_btn.custom_minimum_size = Vector2(160, 44)
	cancel_btn.modulate = Color(0.7, 0.7, 0.7)
	cancel_btn.pressed.connect(func(): answer.submit(-1), CONNECT_ONE_SHOT)
	vbox.add_child(cancel_btn)

	var result = await _wait_choice_prompt(overlay, answer, valid, false)
	if result == CHOICE_INVALID: return ""
	if result < 0: return "cancel"
	if result >= candidates.size(): return ""
	var chosen: String = candidates[result]
	if originals[chosen] == null or _equipment_resource_for_pick(p, chosen) != originals[chosen]: return ""
	return chosen

# 已有武器时替换确认弹窗（锚点居中）
func _show_weapon_replace_confirm(old_weapon: CardData.CardSubType, new_weapon: CardData.CardSubType, allowed: Callable = Callable()) -> int:
	# 测试钩子：跳过 UI 直接返回
	if _weapon_replace_override.is_valid():
		var reply = await _weapon_replace_override.call()
		if typeof(reply) == TYPE_INT and reply == CHOICE_INVALID: return CHOICE_INVALID
		return 1 if reply else 0
	if _game_over or (allowed.is_valid() and not allowed.call()): return CHOICE_INVALID
	var answer = ChoicePromptAnswer.new()

	var overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.55)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 100

	var vbox = VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	overlay.add_child(vbox)

	var label = Label.new()
	label.text = "你已装备【%s】\n是否替换为【%s】？（原装备将进入弃牌堆）" % [
		CardData.get_type_name(old_weapon), CardData.get_type_name(new_weapon)
	]
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(1, 0.9, 0.7))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(500, 60)
	vbox.add_child(label)

	var hbox = HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 20)
	vbox.add_child(hbox)

	var yes_btn = Button.new()
	yes_btn.text = "替换"
	yes_btn.custom_minimum_size = Vector2(160, 44)
	yes_btn.pressed.connect(func(): answer.submit(1), CONNECT_ONE_SHOT)
	hbox.add_child(yes_btn)

	var no_btn = Button.new()
	no_btn.text = "取消"
	no_btn.custom_minimum_size = Vector2(160, 44)
	no_btn.modulate = Color(0.7, 0.7, 0.7)
	no_btn.pressed.connect(func(): answer.submit(0), CONNECT_ONE_SHOT)
	hbox.add_child(no_btn)

	return await _wait_choice_prompt(overlay, answer, allowed, false)

# 丈八蛇矛：杀命中后、扣血前询问流失体力数（X≤3），合并伤害。
# 返回流失的体力数（0 = 放弃，CHOICE_INVALID = 等待失效）；AI 不主动流失。
func _ask_zhangba_extra(p: Player, allowed: Callable = Callable()) -> int:
	_set_input_player(p)
	# 测试钩子
	if _zhangba_override.is_valid():
		return await _zhangba_override.call()

	# AI 不主动流失
	if not _is_human(p):
		return 0

	var answer = ChoicePromptAnswer.new()
	var overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.55)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 100

	var vbox = VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	overlay.add_child(vbox)

	var label = Label.new()
	label.text = "你的【杀】已命中，尚未结算伤害。\n【丈八蛇矛】：可流失 X 点体力（X至多为3），\n使本次伤害增加 X 点"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_color", Color(1, 0.9, 0.7))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(600, 80)
	vbox.add_child(label)

	var hbox = HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 16)
	vbox.add_child(hbox)

	for x in [0, 1, 2, 3]:
		var btn = Button.new()
		if x == 0:
			btn.text = "放弃"
		else:
			btn.text = "流失 %d 点" % x
		btn.custom_minimum_size = Vector2(120, 44)
		btn.pressed.connect(func(): answer.submit(x))
		hbox.add_child(btn)

	# 原丈八窗口没有计时；生命周期迁移不添加默认选项。
	return await _wait_choice_prompt(overlay, answer, allowed, false)

# ============================
#  雌雄双股剑
# ============================

signal _chixiong_activate_result(result: bool)
signal _chixiong_target_result(discard: bool)

# 使用者（玩家0）：1发动、0不发动、CHOICE_INVALID窗口失效；保留无倒计时。
func _ask_chixiong_activate(target_name: String, allowed: Callable = Callable()) -> int:
	# 测试钩子
	if _chixiong_activate_override.is_valid():
		var result = await _chixiong_activate_override.call()
		return CHOICE_INVALID if typeof(result) == TYPE_INT and result == CHOICE_INVALID else (1 if result else 0)
	var answer = ChoicePromptAnswer.new()

	var overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.55)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 100

	var vbox = VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	overlay.add_child(vbox)

	var label = Label.new()
	label.text = "【雌雄双股剑】：%s 为异性角色\n是否发动？令其选择弃置一张手牌，或令你摸一张牌" % target_name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_color", Color(1, 0.9, 0.7))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(600, 80)
	vbox.add_child(label)

	var hbox = HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 20)
	vbox.add_child(hbox)

	var yes_btn = Button.new()
	yes_btn.text = "发动"
	yes_btn.custom_minimum_size = Vector2(160, 44)
	yes_btn.pressed.connect(func(): answer.submit(1))
	hbox.add_child(yes_btn)

	var no_btn = Button.new()
	no_btn.text = "不发动"
	no_btn.custom_minimum_size = Vector2(160, 44)
	no_btn.modulate = Color(0.7, 0.7, 0.7)
	no_btn.pressed.connect(func(): answer.submit(0))
	hbox.add_child(no_btn)

	return await _wait_choice_prompt(overlay, answer, allowed, false)

# 结算雌雄双股剑：目标选择「弃置一张手牌」或「令使用者摸一张牌」
# 目标没有手牌时只能选择令使用者摸一张牌（原版规则）
func _resolve_chixiong(p: Player, target: Player, allowed: Callable = Callable(), invalid_out: Array = [], homophobia: bool = false) -> bool:
	if _game_over or p == null or target == null or not p.is_alive() or not target.is_alive():
		return false
	var generation = _dying_lifecycle_generation
	var revision = turn_manager.get_context_revision()
	var valid = func():
		return not _game_over and generation == _dying_lifecycle_generation and _has_character_body(p) and _has_character_body(target) and p.is_alive() and target.is_alive() \
			and turn_manager.get_context_revision() == revision and (not allowed.is_valid() or allowed.call())
	if not valid.call():
		return false
	var skill_name = "恐同" if homophobia else "雌雄双股剑"
	_public_result("%s 发动【%s】，令 %s 选择：弃置一张手牌 / 令 %s 摸一张牌" % [p.player_name, skill_name, target.player_name, p.player_name])

	if target.hand_size() <= 0:
		var batch = _draw_blank_cards(p, 1)
		_update_debug("%s 没有手牌，只能选择令 %s 摸一张牌（手牌 %d 张）" % [target.player_name, p.player_name, p.hand_size()])
		if await _resolve_corruption_batch(batch) == CHOICE_INVALID or _game_over \
				or generation != _dying_lifecycle_generation or revision != turn_manager.get_context_revision():
			invalid_out.append(true)
			return false
		_sync_all_ui()
		return true # Draw committed; a nested reaction may remove the original sword.

	var choice = 0
	if not homophobia and _chixiong_target_override.is_valid():
		var result = await _chixiong_target_override.call()
		choice = CHOICE_INVALID if typeof(result) == TYPE_INT and result == CHOICE_INVALID else (1 if result else 0)
	elif _is_human(target):
		_set_input_player(target)
		if homophobia:
			choice = await _show_choice_popup("你被【恐同】指定，请选择一项", ["令 %s 摸一张牌" % p.player_name, "弃置一张手牌"], valid, false)
		else:
			choice = await _show_chixiong_target_prompt(p.player_name, valid)
	else:
		# AI 目标：50% 概率弃一张手牌
		choice = 1 if randi() % 2 == 0 else 0

	if choice == CHOICE_INVALID or not valid.call():
		return false
	if choice == 1:
		# 已选择弃牌分支；烈火盾不替代雌雄失牌，快照失效重新选择。
		while valid.call() and target.hand_size() > 0:
			var outcome = await _select_hand_discard_result(target, 1, true, valid, p, "homophobia" if homophobia else "chixiong")
			if outcome == HandDiscardOutcome.EFFECT_PREVENTED:
				_sync_all_ui()
				return true # No fallback draw; the chosen weapon effect was prevented.
			if outcome == HandDiscardOutcome.REACTION_INVALIDATED:
				invalid_out.append(true)
				return false
			if not valid.call():
				return false
			if outcome == HandDiscardOutcome.PAID:
				_update_debug("%s 选择弃置一张手牌（剩余 %d 张）" % [target.player_name, target.hand_size()])
				break
			if outcome in [HandDiscardOutcome.ACTION_INVALIDATED, HandDiscardOutcome.GAME_ENDED]:
				return false
			if outcome == HandDiscardOutcome.INSUFFICIENT_CARDS:
				break # 沿用已选弃牌期间手牌耗尽的处理，不改成摸牌分支。
	else:
		var batch = _draw_blank_cards(p, 1)
		_update_debug("%s 选择令 %s 摸一张牌（手牌 %d 张）" % [target.player_name, p.player_name, p.hand_size()])
		if await _resolve_corruption_batch(batch) == CHOICE_INVALID or _game_over \
				or generation != _dying_lifecycle_generation or revision != turn_manager.get_context_revision():
			invalid_out.append(true)
			return false
		_sync_all_ui()
		return true # Do not undo an already resolved draw using the pre-trigger weapon check.
	_sync_all_ui()
	return valid.call()

# 目标（玩家0）：1弃牌、0令使用者摸牌、CHOICE_INVALID失效；无倒计时。
func _show_chixiong_target_prompt(attacker_name: String, allowed: Callable = Callable()) -> int:
	# 测试钩子
	if _chixiong_target_override.is_valid():
		var result = await _chixiong_target_override.call()
		return CHOICE_INVALID if typeof(result) == TYPE_INT and result == CHOICE_INVALID else (1 if result else 0)
	var answer = ChoicePromptAnswer.new()

	var overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.55)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 100

	var vbox = VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	overlay.add_child(vbox)

	var label = Label.new()
	label.text = "你被【雌雄双股剑】指定！\n请选择一项："
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_color", Color(1, 0.9, 0.7))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(600, 60)
	vbox.add_child(label)

	var hbox = HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 20)
	vbox.add_child(hbox)

	var discard_btn = Button.new()
	discard_btn.text = "弃置一张手牌"
	discard_btn.custom_minimum_size = Vector2(220, 44)
	discard_btn.pressed.connect(func(): answer.submit(1))
	hbox.add_child(discard_btn)

	var draw_btn = Button.new()
	draw_btn.text = "令 %s 摸一张牌" % attacker_name
	draw_btn.custom_minimum_size = Vector2(220, 44)
	draw_btn.pressed.connect(func(): answer.submit(0))
	hbox.add_child(draw_btn)

	return await _wait_choice_prompt(overlay, answer, allowed, false)

# ============================
#  寒冰剑
# ============================

signal _ice_sword_result(result: bool)

# 寒冰剑：杀将要造成伤害时询问，发动则防止伤害、弃两张手牌。
func _ask_ice_sword(target_name: String, allowed: Callable = Callable()) -> int:
	# 测试钩子
	if _ice_sword_override.is_valid():
		var result = await _ice_sword_override.call()
		return CHOICE_INVALID if typeof(result) == TYPE_INT and result == CHOICE_INVALID else (1 if result else 0)
	var answer = ChoicePromptAnswer.new()

	var overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.55)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 100

	var vbox = VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	overlay.add_child(vbox)

	var label = Label.new()
	label.text = "【寒冰剑】：你的【杀】将对 %s 造成伤害！\n是否防止此伤害，改为依次弃置其两张手牌？" % target_name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_color", Color(1, 0.9, 0.7))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(600, 80)
	vbox.add_child(label)

	var hbox = HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 20)
	vbox.add_child(hbox)

	var yes_btn = Button.new()
	yes_btn.text = "发动"
	yes_btn.custom_minimum_size = Vector2(160, 44)
	yes_btn.pressed.connect(func(): answer.submit(1))
	hbox.add_child(yes_btn)

	var no_btn = Button.new()
	no_btn.text = "不发动"
	no_btn.custom_minimum_size = Vector2(160, 44)
	no_btn.modulate = Color(0.7, 0.7, 0.7)
	no_btn.pressed.connect(func(): answer.submit(0))
	hbox.add_child(no_btn)

	return await _wait_choice_prompt(overlay, answer, allowed, false)

# ============================
#  贯石斧
# ============================

signal _guanshi_result(result: bool)

# 贯石斧：1发动、0不发动、CHOICE_INVALID失效；保留原无倒计时。
func _ask_guanshi(target_name: String, allowed: Callable = Callable()) -> int:
	# 测试钩子
	if _guanshi_override.is_valid():
		var result = await _guanshi_override.call()
		return CHOICE_INVALID if typeof(result) == TYPE_INT and result == CHOICE_INVALID else (1 if result else 0)
	var answer = ChoicePromptAnswer.new()

	var overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.55)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 100

	var vbox = VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	overlay.add_child(vbox)

	var label = Label.new()
	label.text = "【贯石斧】：你对 %s 的【杀】被【闪】抵消！\n是否弃置一张坐骑牌，令此【杀】依然对其造成伤害？" % target_name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_color", Color(1, 0.9, 0.7))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(600, 80)
	vbox.add_child(label)

	var hbox = HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 20)
	vbox.add_child(hbox)

	var yes_btn = Button.new()
	yes_btn.text = "发动（弃一张坐骑）"
	yes_btn.custom_minimum_size = Vector2(200, 44)
	yes_btn.pressed.connect(func(): answer.submit(1))
	hbox.add_child(yes_btn)

	var no_btn = Button.new()
	no_btn.text = "不发动"
	no_btn.custom_minimum_size = Vector2(200, 44)
	no_btn.modulate = Color(0.7, 0.7, 0.7)
	no_btn.pressed.connect(func(): answer.submit(0))
	hbox.add_child(no_btn)

	return await _wait_choice_prompt(overlay, answer, allowed, false)

# 贯石斧：选择弃置哪张坐骑牌（锚点居中弹窗；已确认发动，必须弃一匹，无取消）
func _guanshi_mount_card(p: Player, slot: String) -> CardBase:
	if not Player.MOUNT_SLOTS.has(slot):
		return null
	return p.get_hidden_equipment_card(slot) if p.equipment.get(slot, -1) == CardData.CardSubType.HIDDEN_EQUIPMENT else p.get_equipment_card(slot)

func _show_mount_discard_picker(p: Player, allowed: Callable = Callable()) -> String:
	var slots = p.get_mount_slots()
	var originals: Dictionary = {}
	for slot in slots:
		originals[slot] = _guanshi_mount_card(p, slot)
	var revision = turn_manager.get_context_revision()
	var valid = func():
		return not _game_over and _has_character_body(p) and p.is_alive() \
			and revision == turn_manager.get_context_revision() \
			and (not allowed.is_valid() or allowed.call()) \
			and slots.any(func(slot): return originals[slot] != null and _guanshi_mount_card(p, slot) == originals[slot])
	if not valid.call():
		return ""
	# 测试钩子：返回要弃置的坐骑槽位
	if _guanshi_mount_override.is_valid():
		var selected = await _guanshi_mount_override.call()
		return selected if selected is String and valid.call() and originals.has(selected) \
			and originals[selected] != null and _guanshi_mount_card(p, selected) == originals[selected] else ""
	var answer = ChoicePromptAnswer.new()

	var overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.55)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 100

	var vbox = VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	overlay.add_child(vbox)

	var label = Label.new()
	label.text = "【贯石斧】发动：\n请选择弃置一张坐骑牌"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(1, 0.9, 0.7))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(500, 60)
	vbox.add_child(label)

	var hbox = HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 20)
	vbox.add_child(hbox)

	for index in slots.size():
		var slot = slots[index]
		var btn = Button.new()
		btn.text = "%s：%s" % [Player.EQUIP_SLOT_NAMES[slot], CardData.get_type_name(p.equipment[slot])]
		btn.custom_minimum_size = Vector2(160, 44)
		btn.pressed.connect(func(): answer.submit(index))
		hbox.add_child(btn)

	var result = await _wait_choice_prompt(overlay, answer, valid, false)
	if result < 0 or result >= slots.size() or not valid.call():
		return ""
	var selected = slots[result]
	return selected if originals[selected] != null and _guanshi_mount_card(p, selected) == originals[selected] else ""

# ============================
#  铁索连环
# ============================

func _enter_iron_chain_mode():
	_card_target_generation += 1
	_is_iron_chain_targeting = true
	_iron_chain_targets.clear()

	_play_btn.visible = false
	_end_play_btn.visible = false
	_cancel_target_btn.visible = true

	_update_debug("请点击 1-2 名角色（可含自己）作为【铁索连环】目标")

# 点击角色头像（铁索连环模式）
func _on_iron_chain_target_click(target: Player):
	if not _is_iron_chain_targeting or _card_target_confirm_owner == _card_target_generation:
		return
	var actor = _play_actor()
	if not _can_use_play_skill(actor) or not _has_character_body(target): return
	var generation = _card_target_generation
	var revision = turn_manager.get_context_revision()
	var pending_card = _pending_determined_card
	if not target.is_alive():
		_update_debug("目标已阵亡")
		return
	# 【下跪】：下跪状态不会成为任何效果的目标（铁索连环同样生效）
	if _is_kneeling(target):
		_update_debug("%s 处于【下跪】状态，不能成为目标！" % target.player_name)
		return
	if not get_trick_targets(actor,CardData.CardSubType.IRON_CHAIN).has(target):
		_show_toast("当前无法指定该目标")
		return
	if _iron_chain_targets.has(target):
		_update_debug("该角色已在目标中")
		return

	_iron_chain_targets.append(target)
	var chosen = _iron_chain_targets.duplicate()
	var valid = func():
		return _can_use_play_skill(actor) and revision == turn_manager.get_context_revision() \
			and generation == _card_target_generation and _is_iron_chain_targeting \
			and _pending_determined_card == pending_card and _iron_chain_targets == chosen \
			and chosen.all(func(p): return _has_character_body(p) and p.is_alive() and not _is_kneeling(p))

	if _iron_chain_targets.size() == 1:
		# 问是否继续选第二名
		_card_target_confirm_owner = generation
		_set_input_player(actor)
		var more = await _show_more_target_confirm(target.player_name, valid)
		if _card_target_confirm_owner == generation: _card_target_confirm_owner = -1
		if more == CHOICE_INVALID or not valid.call():
			_clear_invalid_card_targeting(generation)
			return
		if more == 1:
			_update_debug("已选择 %s，请再点击第二名角色" % target.player_name)
			return

	# 单目标（否）或已选满两名 → 执行
	if not valid.call():
		_clear_invalid_card_targeting(generation)
		return
	_is_iron_chain_targeting = false
	await _execute_iron_chain(chosen)
	if generation != _card_target_generation: return
	_clear_pending_determined_card()
	_is_iron_chain_targeting = false
	_iron_chain_targets.clear()
	_cancel_target_btn.visible = false
	_restore_play_skill_buttons()

# 是否继续选第二名目标的确认
func _show_more_target_confirm(target_name: String, allowed: Callable = Callable()) -> int:
	if _game_over or (allowed.is_valid() and not allowed.call()): return CHOICE_INVALID
	var answer = ChoicePromptAnswer.new()
	var overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.55)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 100

	var vbox = VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	overlay.add_child(vbox)

	var label = Label.new()
	label.text = "已选择 %s\n是否继续选择第二名目标？" % target_name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(1, 0.9, 0.7))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(500, 60)
	vbox.add_child(label)

	var hbox = HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 20)
	vbox.add_child(hbox)

	var yes_btn = Button.new()
	yes_btn.text = "继续选择"
	yes_btn.custom_minimum_size = Vector2(160, 44)
	yes_btn.pressed.connect(func(): answer.submit(1), CONNECT_ONE_SHOT)
	hbox.add_child(yes_btn)

	var no_btn = Button.new()
	no_btn.text = "只选 1 名"
	no_btn.custom_minimum_size = Vector2(160, 44)
	no_btn.pressed.connect(func(): answer.submit(0), CONNECT_ONE_SHOT)
	hbox.add_child(no_btn)

	return await _wait_choice_prompt(overlay, answer, allowed, false)

# 执行铁索连环：对每个目标切换连环状态
func _execute_iron_chain(targets: Array[Player]):
	var p = _play_actor()
	# Reject the entire declaration before payment, rather than silently reducing
	# a two-target Iron Chain to one (which would also change Prep classification).
	var legal = get_trick_targets(p,CardData.CardSubType.IRON_CHAIN)
	if targets.any(func(target): return not legal.has(target)): return
	# 铁索连环：选完目标执行时重置每步倒计时
	_reset_play_countdown_if_p0()

	var actions: Array[CardActionEvent] = []
	if not await _consume_trick(p, CardData.CardSubType.IRON_CHAIN, actions, targets):
		return
	var replacements: Array = []
	var revision = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	var valid = func():
		if _game_over or generation != _dying_lifecycle_generation or revision != turn_manager.get_context_revision() \
				or not _has_character_body(p) or not p.is_alive() or _is_kneeling(p): return false
		for target in targets:
			if not _has_character_body(target) or not target.is_alive() or _is_kneeling(target): return false
		return true
	var target: Player = targets[0] if targets.size() == 1 else null
	var roster: Array[Player] = []
	var effect_sub = await _maybe_prep_fixed_effect(p, target, CardData.CardSubType.IRON_CHAIN, valid, replacements, targets.size() != 1, roster)
	await _resolve_prep_effect(p, targets, effect_sub, actions, replacements, valid, revision, "", roster)

func _resolve_paid_iron_chain(p: Player, targets: Array[Player], actions: Array[CardActionEvent], force_chained: bool = false):
	var revision = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	var origin = _retained_effect_anchor(p)
	var peter_scope = _new_peter_trick_scope(p,targets)
	_history_event("targets", "%s 的【铁索连环】指定%d名目标" % [p.player_name, targets.size()], p, targets)
	_sync_all_ui()

	var names = []
	for t in targets:
		names.append(t.player_name)
	_update_debug("%s 使用了【铁索连环】，目标：%s" % [p.player_name, "、".join(names)])

	for t in targets:
		if _game_over or generation != _dying_lifecycle_generation or revision != turn_manager.get_context_revision():
			_abandon_card_actions(actions)
			return
		if not _has_character_body(t) or not t.is_alive() or _is_kneeling(t) or not _mountain_effect_reaches(origin,t): continue
		var current = func(): return not _game_over and generation == _dying_lifecycle_generation \
			and revision == turn_manager.get_context_revision() and _has_character_body(t) and t.is_alive()
		var immune = await _peter_ignore_effect(t,targets,"iron_chain",current)
		if immune == CHOICE_INVALID: _abandon_card_actions(actions); return
		if immune == 1: continue
		# 无懈可击：效果即将对目标生效前
		var nullified = await _ask_nullification_chain_result("%s的【铁索连环】即将对 %s 生效，是否打出一张【无懈可击】？" % [p.player_name, t.player_name], Callable(), p, t, peter_scope, 0, _is_philipp_unrespondable(actions))
		if nullified == NullificationOutcome.INVALIDATED or _game_over or generation != _dying_lifecycle_generation or revision != turn_manager.get_context_revision():
			_abandon_card_actions(actions)
			return
		if not _has_character_body(t) or not t.is_alive() or _is_kneeling(t):
			continue
		if not _mountain_effect_reaches(origin,t): continue
		if nullified == NullificationOutcome.NULLIFIED:
			_public_result("【铁索连环】对 %s 的效果被【无懈可击】抵消" % t.player_name)
			continue
		t.chained = true if force_chained else not t.chained
		var state = "进入连环状态" if t.chained else "退出连环状态"
		_update_debug("%s %s" % [t.player_name, state])

	_complete_card_actions(actions)
	if not _pending_steve_prep_learners.is_empty():
		if await _flush_steve_prep_learners() == CHOICE_INVALID:
			return
	_sync_all_ui()

# 铁索连环传导：属性伤害传导给其它连环角色，之后所有人退出连环
func _resolve_chain_propagation(source: Player, damaged: Player, amount: int, element: EffectChain.DamageType, from_strike: bool = false):
	if element == EffectChain.DamageType.PHYSICAL or not damaged.chained:
		return
	var linked: Array[Player] = []
	# Q44: propagation originates at the body that actually took damage,
	# independently of its damage source (which may be absent or retired).
	var spatial_origin = _retained_effect_anchor(damaged)
	for other in _character_order_from(damaged):
		if other != damaged and other.is_alive() and other.chained and _mountain_effect_reaches(spatial_origin,other):
			linked.append(other)
	_update_debug("%s 受到属性伤害，触发【铁索连环】！" % damaged.player_name)
	# 先解除本次连环，反伤等嵌套伤害不会重入同一传导。
	damaged.chained = false
	for other in linked:
		other.chained = false
	for other in linked:
		if _game_over:
			break
		if not _has_character_body(other) or not other.is_alive() or _is_kneeling(other) or not _mountain_effect_reaches(spatial_origin,other):
			continue
		var chain = _new_damage_chain(source, other, null, amount, element)
		chain.skip_targeting = true
		chain.skip_response = true
		chain.damage.is_chain = true
		chain.damage.from_strike = from_strike
		await chain.start()
		await _finish_damage_chain(chain)
		if chain.continuation_invalid:
			return CHOICE_INVALID
	_sync_all_ui()

func _play_duel(attacker: Player, target: Player, ignore_distance: bool = false, disable_response: bool = false, ignore_target_restrictions: bool = false):
	var response_revision = turn_manager.get_context_revision()
	var boosted_duel = _sally_response_count(attacker) == 2
	# UB-Q64: this Duel keeps its committed bonus if responding to it changes Steve's learned skill.
	var phase_dive = attacker.active_phase_dive_mode(turn_manager.turn_id) if _skill_active_for_turn(attacker, "相位俯冲") else 0
	var unrespondable = disable_response or phase_dive == 1
	var duel_bonus = 1 if phase_dive == 2 else 0
	var max_dist = _duel_max_distance(attacker)
	# 【决斗】距离限制（普通 2 / 相位俯冲选项1 为 3 / 霸王无距离限制）
	if not ignore_distance and not _has_duel_overlord(attacker) and attacker.attack_distance_to(target) > max_dist:
		_update_debug("%s 距离 %s 为 %d，超出决斗距离 %d，无法发起【决斗】！" % [attacker.player_name, target.player_name, attacker.attack_distance_to(target), max_dist])
		return
	# 【战旗】：你不能成为【决斗】的目标（目标选择已拒绝，这里兜底防直调）
	if not ignore_target_restrictions and target.effective_armor() == CardData.CardSubType.ZHANQI:
		_update_debug("%s 的【战旗】：不能成为【决斗】的目标！" % target.player_name)
		return
	# 【觉醒】选择2：不能成为【决斗】的目标（兜底防直调）
	if not ignore_target_restrictions and _awake_blocks(target, 2):
		_update_debug("%s 的【觉醒】：不能成为【决斗】的目标！" % target.player_name)
		return
	_update_debug("%s 对 %s 发起【决斗】！" % [attacker.player_name, target.player_name])

	# I05l-Q1 B: 不可响应决斗（相位俯冲选项1 / 日式英语）不可被无懈可击抵消，
	# 但目标为杰基·斯特朗时发起者仍须先按【霸王】打出两张杀，打出后杰基不可反杀或无懈。
	if not unrespondable:
		# 无懈可击：决斗即将对目标生效前
		var nullified = await _ask_nullification_chain_result("%s的【决斗】即将对 %s 生效，是否打出一张【无懈可击】？" % [attacker.player_name, target.player_name], Callable(), attacker, target)
		if nullified == NullificationOutcome.INVALIDATED:
			return CHOICE_INVALID
		if nullified == NullificationOutcome.NULLIFIED:
			_public_result("【决斗】的效果被【无懈可击】抵消")
			return

	# UB-Q17: the first response already uses skills learned from this Duel.
	for participant in [attacker, target]:
		if _has_duel_overlord(participant) and await _learn_steve_skill(participant, "霸王") == CHOICE_INVALID:
			return CHOICE_INVALID
		if _game_over or not turn_manager.same_effect_context(response_revision) \
				or not attacker.is_alive() or not target.is_alive():
			return CHOICE_INVALID
	var attacker_overlord = _has_duel_overlord(attacker)
	var target_overlord = _has_duel_overlord(target)
	# UB-Q16: when both have Overlord, the card target answers first.
	var current = attacker if target_overlord and not attacker_overlord else target
	var other = target if current == attacker else attacker
	if attacker_overlord or target_overlord:
		_update_debug("【霸王】生效：%s 先响应此【决斗】，其对手要求依次打出两张【杀】" % current.player_name)

	var last_duel_response: CardActionEvent = null
	while true:
		# 【霸王】 raises the non-Jackie quota. Boosted Sally raises her target's
		# quota independently, while leaving the first responder order intact.
		if _game_over or not turn_manager.same_effect_context(response_revision) or not current.is_alive() or not other.is_alive() or _is_kneeling(current) or _is_kneeling(other):
			return CHOICE_INVALID
		if unrespondable and current == target:
			_update_debug("%s 无法响应此【决斗】！" % current.player_name)
			var direct_dmg = await _deal_duel_damage(other, current, duel_bonus)
			if direct_dmg.invalidated: return CHOICE_INVALID
			break
		var double_for_bawang = attacker_overlord if current == target else target_overlord
		var reason = "抽烟" if boosted_duel and current == target else ("霸王" if double_for_bawang else "")
		var first_response: Array = []
		var can_respond := BasicResponseOutcome.DECLINED
		if last_duel_response != null and not last_duel_response.is_virtual and current.has_steve_learning():
			can_respond = await _try_steve_basic_review(current, CardData.CardSubType.STRIKE, last_duel_response, true, first_response)
			if _game_over or not turn_manager.same_effect_context(response_revision) or not current.is_alive() or not other.is_alive() or _is_kneeling(current) or _is_kneeling(other):
				return CHOICE_INVALID
			if can_respond == BasicResponseOutcome.INVALIDATED:
				return CHOICE_INVALID
		last_duel_response = null
		if can_respond != BasicResponseOutcome.PAID:
			can_respond = await _ask_basic_card_response_result(current, CardData.CardSubType.STRIKE,
				_show_duel_prompt.bind(not reason.is_empty(), reason), Callable(), first_response)
			if _game_over or not turn_manager.same_effect_context(response_revision) or not current.is_alive() or not other.is_alive() or _is_kneeling(current) or _is_kneeling(other):
				return CHOICE_INVALID

		if can_respond == BasicResponseOutcome.INVALIDATED:
			return CHOICE_INVALID
		if can_respond == BasicResponseOutcome.PAID:
			_update_debug("%s 出【杀】响应【决斗】" % current.player_name)
			var second_response: Array = []
			if not reason.is_empty():
				var cont := BasicResponseOutcome.DECLINED
				if not first_response.is_empty():
					cont = await _try_steve_basic_review(current, CardData.CardSubType.STRIKE, first_response[0], true, second_response)
				if cont == BasicResponseOutcome.DECLINED:
					if not HandPayment.has_response(current, CardData.CardSubType.STRIKE):
						_update_debug("%s 无法再出【杀】，在【决斗】中失败" % current.player_name)
						var damage = await _deal_duel_damage(other, current, duel_bonus)
						if damage.invalidated: return CHOICE_INVALID
						break
					cont = await _ask_basic_card_response_result(current, CardData.CardSubType.STRIKE, _show_duel_second_strike_prompt.bind(reason), Callable(), second_response)
				if _game_over or not turn_manager.same_effect_context(response_revision) or not current.is_alive() or not other.is_alive() or _is_kneeling(current) or _is_kneeling(other):
					return CHOICE_INVALID
				if cont == BasicResponseOutcome.INVALIDATED:
					return CHOICE_INVALID
				if cont == BasicResponseOutcome.PAID:
					_update_debug("%s 再出【杀】响应【决斗】（【%s】需两张）" % [current.player_name, reason])
				else:
					_update_debug("%s 放弃继续响应，在【决斗】中失败" % current.player_name)
					var damage = await _deal_duel_damage(other, current, duel_bonus)
					if damage.invalidated: return CHOICE_INVALID
					break
			if not second_response.is_empty():
				last_duel_response = second_response.back()
			elif not first_response.is_empty():
				last_duel_response = first_response.back()
			# 交换攻守
			var tmp = current
			current = other
			other = tmp
		else:
			# 无法出杀 → 受伤害（伤害来源 = 决斗对手；【暴怒】布鲁斯·萨维奇作为伤害来源时附加已损失体力值伤害）
			_update_debug("%s 在【决斗】中无法出【杀】" % current.player_name)
			var damage = await _deal_duel_damage(other, current, duel_bonus)
			if damage.invalidated: return CHOICE_INVALID
			break

	_sync_all_ui()

# 决斗响应弹窗（玩家0）：needs_two = 【霸王】下对方需依次打出两张杀
func _show_duel_prompt(needs_two: bool = false, reason: String = "霸王") -> int:
	if _duel_respond_override.is_valid():
		return 1 if _duel_respond_override.call() else 0
	if _game_over:
		return CHOICE_INVALID
	var answer = ChoicePromptAnswer.new()
	var overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.55)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 100

	var vbox = VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	overlay.add_child(vbox)

	var label = Label.new()
	if needs_two:
		label.text = "【决斗】！请出【杀】响应（【%s】：需依次打出两张【杀】），\n否则受到 1 点伤害" % reason
	else:
		label.text = "【决斗】！请出【杀】响应，\n否则受到 1 点伤害"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(1, 0.9, 0.7))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(500, 60)
	vbox.add_child(label)

	var hbox = HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 20)
	vbox.add_child(hbox)

	var respond_btn = Button.new()
	respond_btn.text = "出【杀】"
	respond_btn.custom_minimum_size = Vector2(160, 44)
	hbox.add_child(respond_btn)

	var skip_btn = Button.new()
	skip_btn.text = "放弃（受伤害）"
	skip_btn.custom_minimum_size = Vector2(160, 44)
	hbox.add_child(skip_btn)

	respond_btn.pressed.connect(answer.submit.bind(1), CONNECT_ONE_SHOT)
	skip_btn.pressed.connect(answer.submit.bind(0), CONNECT_ONE_SHOT)
	var result = await _wait_choice_prompt(overlay, answer)
	return 0 if result == -1 else result

# 【霸王】第二张杀询问（玩家0）：打出第一张杀后，询问是否继续响应
func _show_duel_second_strike_prompt(reason: String = "霸王") -> int:
	if _duel_second_override.is_valid():
		return 1 if _duel_second_override.call() else 0
	if _game_over:
		return CHOICE_INVALID
	var answer = ChoicePromptAnswer.new()
	var overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.55)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 100

	var vbox = VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	overlay.add_child(vbox)

	var label = Label.new()
	label.text = "由于【%s】技能你需要再打出 1 张【杀】，是否继续响应？\n（放弃则受到 1 点伤害）" % reason
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(1, 0.9, 0.7))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(500, 60)
	vbox.add_child(label)

	var hbox = HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 20)
	vbox.add_child(hbox)

	var cont_btn = Button.new()
	cont_btn.text = "继续响应"
	cont_btn.custom_minimum_size = Vector2(160, 44)
	hbox.add_child(cont_btn)

	var give_btn = Button.new()
	give_btn.text = "放弃（受伤害）"
	give_btn.custom_minimum_size = Vector2(160, 44)
	hbox.add_child(give_btn)

	cont_btn.pressed.connect(answer.submit.bind(1), CONNECT_ONE_SHOT)
	give_btn.pressed.connect(answer.submit.bind(0), CONNECT_ONE_SHOT)
	var result = await _wait_choice_prompt(overlay, answer)
	return 0 if result == -1 else result

# ============================
#  火烧连营
# ============================

# Q2：中心伤害及其传导/濒死结束后，按存活圆桌选下家、上家。
# 即使中心最终死亡，也以其原空间位置为锚；不修改固定座号。
func _burning_camp_circle(center: Player) -> Array[Player]:
	# UNIT-17: effect adjacency follows A->F->B, not F's base-distance
	# anchor A. Keep a finally-dead center only as its original position anchor.
	var circle: Array[Player] = []
	var units = unit_registry.all_bodies()
	# Q32/Q33: mountains occupy real gaps and intercept adjacent fire.
	# Dragons retain their established position immediately behind the summoner.
	var markers: Array = spatial_players().map(func(fixed): return fixed.seat_index)
	if not mountain_space.ids().is_empty():
		if not _ensure_mountain_space(): return []
		markers = mountain_space.markers()
	for marker in markers:
		if typeof(marker) == TYPE_STRING:
			var terrain = unit_registry.entry(marker)
			if not terrain.is_empty() and terrain.kind == UnitRegistry.Kind.MOUNTAIN \
					and _has_damage_target_body(terrain.body): circle.append(terrain.body)
			continue
		var fixed = players[marker]
		circle.append(fixed)
		for body in units:
			var entry = unit_registry.entry(unit_registry.id_for(body))
			if entry.kind == UnitRegistry.Kind.FIRE_DRAGON and entry.summoner == fixed \
				and (body == center or unit_registry.contains_active(body)):
				circle.append(body)
	return circle

func _burning_camp_neighbors(center: Player, retained_circle: Array[Player] = []) -> Array[Player]:
	var circle = _burning_camp_circle(center) if retained_circle.is_empty() else retained_circle
	var result: Array[Player] = []
	var origin = circle.find(center)
	if origin < 0: return result
	for direction in [1, -1]:
		for offset in range(1, circle.size()):
			var body = circle[posmod(origin + direction * offset, circle.size())]
			if body.is_dead() or body.unit_disappeared: continue
			if not result.has(body): result.append(body)
			break
	return result

# 兼容入口也始终无来源；生产调用使用局部结果携带邻居快照，避免异步共享状态。
func _resolve_burning_camp_damage(_source: Player, center: Player, amount: int) -> int:
	var result = await _resolve_burning_camp_result(center, amount)
	return result.outcome

func _resolve_burning_camp_result(center: Player, amount: int) -> Dictionary:
	var revision = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	var result = {"outcome": 0, "neighbors": []}
	var terrain = _is_mountain_body(center)
	if terrain and not _has_damage_target_body(center):
		result.outcome = CHOICE_INVALID
		return result
	# A normal mountain death removes its marker. Retain only this effect's
	# circle/anchor, while checking each body's current life/disappearance.
	var retained_circle: Array[Player] = []
	if terrain: retained_circle = _burning_camp_circle(center)
	var valid = func():
		if revision != turn_manager.get_context_revision() or generation != _dying_lifecycle_generation: return false
		if _has_damage_target_body(center): return true
		# Q39: an established fire survives the carrier's disappearance when
		# its summoner finally dies. Retain only the effect's original position.
		var entry = unit_registry.entry(unit_registry.id_for(center)) if terrain else {}
		if entry.is_empty() or not entry.removed: return false
		return (center.is_dead() and not center.unit_disappeared and entry.reason == UnitRegistry.Removal.NORMAL_DEATH) \
			or (center.unit_disappeared and entry.reason == UnitRegistry.Removal.SUMMONER_LOST)
	if not valid.call():
		result.outcome = CHOICE_INVALID
		return result
	if _game_over or _is_kneeling(center): return result
	var center_damage = await _deal_damage_result(null, center, amount, EffectChain.DamageType.FIRE)
	if center_damage.invalidated or not valid.call():
		result.outcome = CHOICE_INVALID
		return result
	if _game_over: return result
	result.neighbors = _burning_camp_neighbors(center,retained_circle)
	for victim in result.neighbors:
		if not valid.call():
			result.outcome = CHOICE_INVALID
			return result
		if not _has_damage_target_body(victim) or not victim.is_alive() or _is_kneeling(victim):
			continue
		# 胜负已分：不再结算后续伤害
		if _game_over:
			break
		var damage = await _deal_damage_result(null, victim, amount, EffectChain.DamageType.FIRE)
		if damage.invalidated or not valid.call():
			result.outcome = CHOICE_INVALID
			return result

	_sync_all_ui()
	return result

# 在目标判定区生成一张火烧连营（判定区已有火烧连营则不重复，防止无限蔓延）
func _spawn_burning_camp(target: Player, source_seat: int):
	if not _has_damage_target_body(target) or not target.is_alive() or _is_kneeling(target):
		return
	for c in target.judgment_cards:
		if c.sub_type == CardData.CardSubType.BURNING_CAMP:
			return
	var card = CardBase.create(CardData.CardSubType.BURNING_CAMP)
	card.source_seat = source_seat
	target.judgment_cards.append(card)
	_public_result("%s 的判定区生成了一张【火烧连营】" % target.player_name)

# ============================
#  无懈可击
# ============================

# 无懈可击链式询问：任何锦囊/判定生效前调用
# desc = 第一轮提示文本。兼容入口只报告是否抵消；生产链使用显式结果。
# 规则：有人打出无懈 → 再问所有人是否反无懈 → 交替直到无人响应
enum NullificationOutcome { PASSED, NULLIFIED, INVALIDATED }

func _ask_nullification_chain(desc: String) -> bool:
	return await _ask_nullification_chain_result(desc) == NullificationOutcome.NULLIFIED

# Q12/Q19: one value scope per original card, shared by all target segments.
# Q20: judgments pass source=null and protect only the current holder.
func _new_peter_trick_scope(source: Player, targets: Array[Player]) -> Dictionary:
	var protected: Array[Player] = targets.duplicate()
	if source != null and not protected.has(source): protected.append(source)
	return {"protected":protected,"asked":false,"excluded":[]}

func _prepare_peter_nullification(trick: Dictionary, response_scope: Dictionary, allowed: Callable) -> int:
	if trick.get("asked",false): return 0
	trick.asked = true # Declining or timing out also consumes this one inquiry.
	var anchor: Player = response_scope.get("region") if response_scope.has("region") else response_scope.get("origin")
	var order: Array[Player] = []
	if is_instance_valid(anchor):
		order = _character_order_from(_retained_effect_anchor(anchor))
	if order.is_empty(): order = players
	var owners: Array[Player] = []
	for body in order:
		if _peter_exclude_owner_allowed(body): owners.append(body)
	for owner in owners:
		if not _peter_exclude_owner_allowed(owner) or not _nullification_scope_allows(owner,response_scope): continue
		var candidates: Array[Player] = []
		for body in _nullification_response_order(response_scope):
			if not trick.protected.has(body) and not trick.excluded.has(body) and _peter_selection_allowed(owner,body): candidates.append(body)
		if candidates.is_empty(): continue
		var choice = await _choose_peter_exclusions(owner,candidates,"【关你屁事】选择不能对本张牌使用无懈的角色","nullification",allowed)
		if choice.invalidated: return CHOICE_INVALID
		if not choice.selected.is_empty():
			for picked in choice.selected:
				if not trick.excluded.has(picked): trick.excluded.append(picked)
			_history_event("skill","%s 发动【关你屁事】：所选角色不能对本张牌使用无懈" % owner.player_name,owner,choice.selected)
	return 0

func _ask_nullification_chain_result(desc: String, allowed: Callable = Callable(), first_origin: Player = null, first_region: Player = null, peter_scope: Dictionary = {}, judgment_count: int = 0, disable_response: bool = false) -> NullificationOutcome:
	if disable_response: return NullificationOutcome.PASSED
	# Immediate tricks use the original user's boost. A judgment supplies
	# the original card's stored count because its origin is the holder.
	var required = judgment_count if judgment_count > 0 else _sally_response_count(first_origin)
	var pending := false
	var paid_in_group := 0
	var prior_counter: CardActionEvent
	var actions: Array[CardActionEvent] = []
	var round_desc: String = desc
	var revision = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	# Q42/Q45/Q46: each effect supplies its actual use/judgment origin and
	# target region. Terrain judgment initially admits both sides.
	# Scope is local to this chain, never an input owner or display-name lookup.
	var scope: Dictionary = {}
	if first_origin != null:
		if peter_scope.is_empty():
			var targets: Array[Player] = []
			if first_region != null: targets.append(first_region)
			peter_scope = _new_peter_trick_scope(first_origin,targets)
		scope = {"origin":first_origin,"region":_retained_effect_anchor(first_region),"peter":peter_scope}
		var valid = func(): return not _game_over and revision == turn_manager.get_context_revision() \
			and generation == _dying_lifecycle_generation and (not allowed.is_valid() or allowed.call())
		if await _prepare_peter_nullification(peter_scope,scope,valid) == CHOICE_INVALID:
			return NullificationOutcome.INVALIDATED
	while true:
		var prompt = round_desc
		if required > 1:
			prompt += "\n【抽烟】本组需%d张无懈，已打出%d张" % [required, paid_in_group]
		var reply = await _ask_nullification_round_result(prompt, allowed, scope, prior_counter)
		if reply.get("card_action") is CardActionEvent:
			actions.append(reply.card_action)
		if reply.outcome == NullificationOutcome.INVALIDATED or _game_over or revision != turn_manager.get_context_revision() or generation != _dying_lifecycle_generation:
			_abandon_card_actions(actions)
			return NullificationOutcome.INVALIDATED
		if reply.outcome == NullificationOutcome.PASSED:
			var passed_outcome = _finish_nullification_chain(actions, pending)
			if not _pending_steve_prep_learners.is_empty():
				if await _flush_steve_prep_learners() == CHOICE_INVALID:
					return NullificationOutcome.INVALIDATED
			return passed_outcome
		var counter: CardActionEvent = reply.get("card_action")
		if counter != null:
			if await _before_philipp_english(counter, CardData.CardSubType.NULLIFICATION) == CHOICE_INVALID:
				_abandon_card_actions(actions)
				return NullificationOutcome.INVALIDATED
			if paid_in_group + 1 == required and counter.philipp_unrespondable:
				var sealed_outcome = _finish_nullification_chain(actions, not pending)
				if not _pending_steve_prep_learners.is_empty():
					if await _flush_steve_prep_learners() == CHOICE_INVALID:
						return NullificationOutcome.INVALIDATED
				return sealed_outcome
		paid_in_group += 1
		prior_counter = counter if paid_in_group == required else null
		if not scope.is_empty():
			scope.origin = reply.actor
		if paid_in_group == required:
			pending = not pending
			paid_in_group = 0
			if not scope.is_empty():
				scope.region = _retained_effect_anchor(reply.actor)
			round_desc = "%s完成了本组【无懈可击】，是否反无懈？" % reply.actor_name if required > 1 else "%s打出了1张【无懈可击】，是否打出一张【无懈可击】？" % reply.actor_name
		else:
			# Contributors are still responding to the same effect until the
			# group closes, so its regional eligibility remains in force.
			round_desc = "%s已为本组打出【无懈可击】，是否补足？" % reply.actor_name
	return NullificationOutcome.INVALIDATED

func _finish_nullification_chain(actions: Array[CardActionEvent], pending: bool) -> NullificationOutcome:
	_complete_card_actions(actions)
	_sync_all_ui()
	_restore_input_owner()
	return NullificationOutcome.NULLIFIED if pending else NullificationOutcome.PASSED

# 询问一轮：按座位顺序询问所有存活角色，返回打出无懈的玩家名（无人打出返回 ""）
func _ask_nullification_round(desc: String) -> String:
	var reply = await _ask_nullification_round_result(desc)
	# 单轮兼容入口仅报告支付；它不是完整反制链，不伪造结算完成。
	if reply.get("card_action") is CardActionEvent:
		_abandon_card_actions([reply.card_action])
	return reply.actor_name if reply.outcome == NullificationOutcome.NULLIFIED else ""

func _nullification_scope_allows(p: Player, scope: Dictionary) -> bool:
	if scope.is_empty(): return true
	if not _has_character_body(p): return false
	if scope.get("peter",{}).get("excluded",[]).has(p): return false
	var anchor: Player = scope.region
	if anchor == null or mountain_space.ids().is_empty(): return true
	var destination = _retained_effect_anchor(p)
	if destination == null or not _ensure_mountain_space(): return false
	# Q20: an already-paid virtual counter survives its actor's final death.
	# Query retained fixed positions only; do not restore dead actors to input,
	# turn, target or live-distance membership while checking this paid scope.
	var live = _mountain_live_seats()
	for retained in [anchor,destination]:
		if not live.has(retained.seat_index): live.append(retained.seat_index)
	var view = mountain_space.snapshot(live)
	return view != null and view.same_region(anchor.seat_index,destination.seat_index)

func _nullification_response_order(scope: Dictionary) -> Array[Player]:
	if scope.is_empty(): return _character_order_from(players[0])
	var circle = _burning_camp_circle(scope.origin)
	var start = circle.find(scope.origin)
	var order: Array[Player] = []
	if start < 0: return order
	for offset in range(1,circle.size()+1):
		var body = circle[(start+offset)%circle.size()]
		if _has_character_body(body) and not body.is_dead() and _nullification_scope_allows(body,scope): order.append(body)
	return order

func _farming_nullification_choices(p: Player) -> Array[String]:
	var choices: Array[String] = []
	if not _david_rules_enabled or not is_instance_valid(p) or not _has_character_body(p) \
			or not p.is_alive() or _is_kneeling(p) or not (_has_farming_skill(p) or p.has_tim_breath()) or not _skill_active_for_turn(p, "种田"): return choices
	if p.farm_empty_fields > 0: choices.append("field_empty")
	if p.farm_good_fields > 0: choices.append("field_good")
	return choices

# UB-Q30/Q68: an established counter can be reviewed regardless of who paid it.
# Complete the action events together at chain end so 【预习】 stays batched.
func _maybe_steve_review_counter(p: Player, prior: CardActionEvent, responder_valid: Callable) -> Dictionary:
	if _steve_review_in_progress or prior.is_virtual: return {}
	var ledger = turn_manager.rounds
	if ledger == null or ledger.round_id <= 0: return {}
	var round_id = ledger.round_id
	var generation = _dying_lifecycle_generation
	var reset = p.general_reset_revision
	var card = prior.card
	var valid = func():
		return responder_valid.call() and ledger == turn_manager.rounds and round_id == ledger.round_id \
			and p.is_alive() and p.general_reset_revision == reset and not _is_kneeling(p) and not p.philipp_sealed \
			and _steve_review_is_outside_turn(p) and p.has_steve_learning() and _skill_active_for_turn(p, "复习") \
			and p.steve_review_round != round_id and deck.discard_top() == card
	if not valid.call(): return {}
	var previous_input = _input_seat
	var answer := -1
	if _steve_review_override.is_valid():
		answer = await _steve_review_override.call(p, card, valid)
	elif _is_human(p):
		_set_input_player(p)
		answer = await _show_choice_popup("【复习】是否使用弃牌堆顶的【无懈可击】？", ["复习并使用"], valid)
	else:
		answer = 0 if SteveUbPolicy.should_review_card(_ai_observation(p), card.sub_type, p.seat_index, -1, false) else -1
	if not _game_over and generation == _dying_lifecycle_generation:
		_input_seat = previous_input
	if answer != 0 or not valid.call(): return {}
	return await _run_confirmed_steve_review(_pay_steve_review_counter.bind(p, card, round_id, valid, responder_valid))

func _pay_steve_review_counter(p: Player, card: CardBase, round_id: int, valid: Callable, valid_after_payment: Callable) -> Dictionary:
	if await _check_christine_ei(p, "复习") != 0 or not valid.call(): return {}
	if await _check_tim_breath(p, "复习") == CHOICE_INVALID or not valid.call(): return {}
	if deck.take_discard_top(card) == null: return {}
	p.steve_review_round = round_id
	deck.discard(card)
	_history_event("skill", "%s 发动【复习】" % p.player_name, p)
	return await _settle_paid_nullification(p, card, false, false, valid_after_payment)

func _ask_nullification_round_result(desc: String, allowed: Callable = Callable(), scope: Dictionary = {}, prior: CardActionEvent = null) -> Dictionary:
	var revision = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	var valid = func():
		return not _game_over and turn_manager.same_effect_context(revision) \
			and generation == _dying_lifecycle_generation \
			and (not allowed.is_valid() or allowed.call())
	for p in _nullification_response_order(scope):
		if not valid.call():
			return {"outcome": NullificationOutcome.INVALIDATED, "actor_name": ""}
		if not p.is_alive() or p.philipp_sealed:
			continue
		# 【下跪】：无法使用或打出任何牌 → 不询问
		if _is_kneeling(p):
			continue
		var paid_response: Array[bool] = [false]
		var responder_valid = func(): return valid.call() and _nullification_scope_allows(p,scope) \
			and (scope.is_empty() or p.is_alive() or (paid_response[0] and p.is_dead()))
		if not responder_valid.call(): continue
		if prior != null and p.has_steve_learning():
			var reviewed = await _maybe_steve_review_counter(p, prior, responder_valid)
			if not reviewed.is_empty(): return reviewed
			if not valid.call():
				return {"outcome": NullificationOutcome.INVALIDATED, "actor_name": ""}
			if not responder_valid.call(): continue
		var snapshot = HandSelection.new(p)
		var gang_serial = p.jack_gang_serial
		var field_snapshot = [p.farm_empty_fields, p.farm_good_fields, p.awakening_revision]
		var played = "skip"
		if _is_human(p):
			_set_input_player(p)
			played = await _show_nullification_prompt(desc, p, responder_valid)
		else:
			var options: Array = [CardData.CardSubType.NULLIFICATION] if HandPayment.has_card(p, CardData.CardSubType.NULLIFICATION) or not _farming_nullification_choices(p).is_empty() else []
			if await _choose_ai_response(p, "nullification", options, {"description": desc}) == CardData.CardSubType.NULLIFICATION:
				var fields = _farming_nullification_choices(p)
				played = "card" if HandPayment.has_card(p, CardData.CardSubType.NULLIFICATION) else (fields[0] if not fields.is_empty() else "skip")
		if played == "invalidated" or not responder_valid.call():
			return {"outcome": NullificationOutcome.INVALIDATED, "actor_name": ""}
		if played != "skip":
			# JA-Q17: this same responder may have drawn in Gang and returned to
			# the original window with a fresh authorization.
			if played == "card" and p.jack_gang_serial != gang_serial:
				snapshot = HandSelection.new(p)
			if not p.is_alive() or _is_kneeling(p) or p.hand != snapshot.hand or p.determined_cards != snapshot.determined:
				continue
			# 【是~啊~】（安普提·斯丢皮得）：确认使用无懈可击后询问是否发动（发动流失体力不消耗手牌；无手牌时取消 = 视为没有打出）
			var yes_ah = played
			if yes_ah == "card":
				yes_ah = await _ask_yes_ah(p, "无懈可击", HandPayment.has_card(p, CardData.CardSubType.NULLIFICATION), true, responder_valid)
			if yes_ah == "invalidated" or not responder_valid.call():
				return {"outcome": NullificationOutcome.INVALIDATED, "actor_name": ""}
			if not p.is_alive() or _is_kneeling(p) or p.hand != snapshot.hand or p.determined_cards != snapshot.determined:
				continue
			if yes_ah == "cancel":
				_update_debug("%s 取消了打出【无懈可击】" % p.player_name)
				_sync_all_ui()
				return {"outcome": NullificationOutcome.PASSED, "actor_name": ""}
			var action_card: CardBase
			var virtual_use = yes_ah in ["skill", "field_empty", "field_good"]
			if yes_ah in ["field_empty", "field_good"]:
				var is_field_skill_owner := _has_farming_skill(p)
				var settle_field_nullification = func() -> Dictionary:
					if not responder_valid.call() or not _farming_nullification_choices(p).has(yes_ah) \
							or field_snapshot != [p.farm_empty_fields, p.farm_good_fields, p.awakening_revision]:
						return {"outcome": NullificationOutcome.INVALIDATED, "actor_name": ""}
					var ei_fn = await _check_confirmed_skill_ei(p, "种田", responder_valid) if is_field_skill_owner else await _check_christine_ei(p, "种田")
					if ei_fn == CHOICE_INVALID or not responder_valid.call():
						return {"outcome": NullificationOutcome.INVALIDATED, "actor_name": ""}
					if ei_fn == 1:
						return {"outcome": -999, "actor_name": ""}
					var reset = p.general_reset_revision
					if yes_ah == "field_empty": p.farm_empty_fields -= 1
					else: p.farm_good_fields -= 1
					var breath = await _check_tim_breath(p, "种田", [p])
					if breath == CHOICE_INVALID or not valid.call():
						return {"outcome": NullificationOutcome.INVALIDATED, "actor_name": ""}
					# Q14: payment alone does not commit the counter.
					if not p.is_alive() or p.general_reset_revision != reset or p.philipp_sealed or _is_kneeling(p):
						return {"outcome": -999, "actor_name": ""}
					if not responder_valid.call():
						return {"outcome": -999, "actor_name": ""}
					paid_response[0] = true
					var field_card = CardBase.create(CardData.CardSubType.NULLIFICATION)
					var healed = 0
					if yes_ah == "field_good":
						var before = p.hp
						p.heal(1) # D-Q4: resolve before the next counter.
						healed = p.hp - before
					_history_event("skill", "%s 发动【种田】：%s当无懈%s" % [p.player_name,
						"空田" if yes_ah == "field_empty" else "好田", "，回复%d体力" % healed if yes_ah == "field_good" else ""], p)
					return await _settle_paid_nullification(p, field_card, false, true, responder_valid)
				var field_reply: Dictionary = await _run_steve_borrowed_effect(p, "种田", settle_field_nullification) if is_field_skill_owner else await settle_field_nullification.call()
				if int(field_reply.get("outcome", -1)) == -999:
					continue
				return field_reply
			elif yes_ah == "skill":
				var paid = await _pay_yes_ah_cost_result(p, true)
				if paid == 1: paid_response[0] = true
				if paid == CHOICE_INVALID or not responder_valid.call():
					return {"outcome": NullificationOutcome.INVALIDATED, "actor_name": ""}
				if paid == 0:
					_sync_all_ui()
					return {"outcome": NullificationOutcome.PASSED, "actor_name": ""}
				action_card = CardBase.create(CardData.CardSubType.NULLIFICATION)
			else:
				var used_card = HandPayment.take_card(p, CardData.CardSubType.NULLIFICATION)
				if used_card == null:
					continue
				deck.discard(used_card)
				action_card = used_card
				paid_response[0] = true
			return await _settle_paid_nullification(p, action_card, not virtual_use, virtual_use, responder_valid)
	return {"outcome": NullificationOutcome.PASSED, "actor_name": ""}

func _settle_paid_nullification(p: Player, action_card: CardBase, from_hand: bool, virtual_use: bool, responder_valid: Callable) -> Dictionary:
	var action = _record_card_action(p, action_card, CardActionEvent.Kind.USE, from_hand, virtual_use)
	if await _before_heinrich_card_effect(action, action.sub_type) == CHOICE_INVALID \
			or await _await_hand_awakening(p) == CHOICE_INVALID or not responder_valid.call():
		return {"outcome": NullificationOutcome.INVALIDATED, "actor_name": "", "card_action": action}
	_update_debug("%s 打出了【无懈可击】" % p.player_name)
	_sync_all_ui()
	# 【苕】任意玩家行动后询问是否明置
	var revealed = await _maybe_ask_reveal()
	if revealed == CHOICE_INVALID or not responder_valid.call():
		return {"outcome": NullificationOutcome.INVALIDATED, "actor_name": "", "card_action": action}
	return {"outcome": NullificationOutcome.NULLIFIED, "actor_name": p.player_name, "actor": p, "card_action": action}

# 无懈资源窗口：card/skill兼容原路径，field_empty/field_good为种田资源；skip/invalidated分开。
func _show_nullification_prompt(desc: String, p: Player, allowed: Callable = Callable()) -> String:
	var has_hand = HandPayment.has_card(p, CardData.CardSubType.NULLIFICATION)
	var is_yes_ah = _can_use_yes_ah(p)
	var field_choices = _farming_nullification_choices(p)
	var field_snapshot = [p.farm_empty_fields, p.farm_good_fields, p.awakening_revision]
	var valid = func(): return (not allowed.is_valid() or allowed.call()) \
		and (field_choices.is_empty() or (_farming_nullification_choices(p) == field_choices \
			and [p.farm_empty_fields, p.farm_good_fields, p.awakening_revision] == field_snapshot))
	if not field_choices.is_empty() and _farming_nullification_override.is_valid():
		var choices: Array[String] = field_choices.duplicate()
		if has_hand: choices.append("card")
		choices.append("skip")
		var selected = await _farming_nullification_override.call(p, choices.duplicate(), valid)
		return str(selected) if valid.call() and choices.has(selected) else "invalidated"
	# 旧意愿钩子优先手牌，再已有田，最后是啊；真人可在同一窗口明确选资源。
	if _nullify_override.is_valid():
		if not _nullify_override.call():
			return "skip"
		return "card" if has_hand else (field_choices[0] if not field_choices.is_empty() else ("skill" if is_yes_ah else "skip"))

	if not has_hand and not is_yes_ah and field_choices.is_empty():
		return "skip"

	var overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.55)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 100

	var vbox = VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	overlay.add_child(vbox)

	var label = Label.new()
	label.text = desc
	if not has_hand and is_yes_ah:
		label.text += "\n（无可用的无懈或任意牌，可发动【是~啊~】流失 1 点体力视为打出）"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(1, 0.9, 0.7))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(600, 80)
	vbox.add_child(label)

	var hbox = HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 20)
	vbox.add_child(hbox)

	var answer = ChoicePromptAnswer.new()
	if has_hand or is_yes_ah:
		var nullify_btn = Button.new()
		nullify_btn.text = "打出【无懈可击】" if has_hand else "发动【是~啊~】打出"
		nullify_btn.custom_minimum_size = Vector2(180, 44)
		hbox.add_child(nullify_btn)
		nullify_btn.pressed.connect(answer.submit.bind(1))
	for field in field_choices:
		var field_btn = Button.new()
		field_btn.text = "空田当无懈（%d）" % p.farm_empty_fields if field == "field_empty" else "好田当无懈并回复1（%d）" % p.farm_good_fields
		field_btn.custom_minimum_size = Vector2(220, 44)
		hbox.add_child(field_btn)
		field_btn.pressed.connect(answer.submit.bind(2 if field == "field_empty" else 3))

	var skip_btn = Button.new()
	skip_btn.text = "放弃" if has_hand else "取消"
	skip_btn.custom_minimum_size = Vector2(180, 44)
	skip_btn.modulate = Color(0.7, 0.7, 0.7)
	hbox.add_child(skip_btn)

	skip_btn.pressed.connect(answer.submit.bind(0))
	var result = await _wait_choice_prompt(overlay, answer, valid)
	if result == CHOICE_INVALID:
		return "invalidated"
	if result == 2: return "field_empty"
	if result == 3: return "field_good"
	return ("card" if has_hand else "skill") if result == 1 else "skip"

# ---- 效果链回调 ----

signal _response_ready
signal _zone_pick_result(zone: String)
signal _equip_pick_result(slot: String)
signal _iron_chain_cfm_result(result: bool)
signal _mount_replace_result(slot: String)
signal _weapon_replace_result(result: bool)
signal _zhangba_result(value: int)
signal _calamity_target_result(target: Player)
# 灾厄袍转移目标选择结果（独立 signal，避免与灾厄剑并发干扰）
signal _calamity_robe_target_result(target: Player)
# 劣马转移目标选择结果（-1/+1 各自独立，避免并发干扰）
signal _minus_mule_target_result(target: Player)
signal _plus_mule_target_result(target: Player)

# 在一次杀使用/打出已经成立后登记；多目标只调用一次，效果链不重复登记。
func _record_strike_played(p: Player) -> int:
	var generation = _dying_lifecycle_generation
	var revision = turn_manager.get_context_revision()
	var first := turn_manager.record_strike_played(ActorIdentity.key_for(players, unit_registry, p))
	if await _await_hand_awakening(p) == CHOICE_INVALID or _game_over \
			or generation != _dying_lifecycle_generation or revision != turn_manager.get_context_revision(): return CHOICE_INVALID
	if first and p.is_alive() and p.effective_weapon() == CardData.CardSubType.QINGLONG_BLADE:
		var batch = _draw_blank_cards(p, 1)
		_public_result("%s 发动【青龙偃月刀】：本回合首次使用或打出【杀】，摸一张牌（手牌 %d 张）" % [p.player_name, p.hand_size()])
		if await _resolve_corruption_batch(batch) == CHOICE_INVALID or _game_over \
				or generation != _dying_lifecycle_generation or revision != turn_manager.get_context_revision(): return CHOICE_INVALID
	return 0

# 【八卦阵】：你每使用或打出一张【闪】时，摸一张牌（锁定技；装备者判定）
func _try_bagua_draw(p: Player) -> int:
	if p == null or not p.is_alive():
		return 0
	if p.effective_armor() != CardData.CardSubType.BAGUA_ZHEN:
		return 0
	var generation = _dying_lifecycle_generation
	var revision = turn_manager.get_context_revision()
	var batch = _draw_blank_cards(p, 1)
	_public_result("%s 发动【八卦阵】：使用【闪】，摸一张牌（手牌 %d 张）" % [p.player_name, p.hand_size()])
	if await _resolve_corruption_batch(batch) == CHOICE_INVALID or _game_over \
			or generation != _dying_lifecycle_generation or revision != turn_manager.get_context_revision(): return CHOICE_INVALID
	_sync_all_ui()
	return 0

# C-L1：只在成为拆/顺目标时失去1体力，令该次牌对自己无效。
# 返回true即本次牌已被防止；求救结果不恢复已被防止的牌效果。
enum LiehuoOutcome { NOT_USED, PREVENTED, INVALIDATED }

func _try_liehuo_nullify(p: Player, sub: CardData.CardSubType, allowed: Callable = Callable()) -> bool:
	return await _try_liehuo_nullify_result(p, sub, allowed) == LiehuoOutcome.PREVENTED

func _try_liehuo_nullify_result(p: Player, sub: CardData.CardSubType, allowed: Callable = Callable()) -> LiehuoOutcome:
	if sub not in [CardData.CardSubType.SNATCH, CardData.CardSubType.DISMANTLE] \
			or p == null or not p.is_alive() or p.effective_armor() != CardData.CardSubType.LIEHUO_SHIELD:
		return LiehuoOutcome.NOT_USED
	var shield = p.get_equipment_card("armor")
	var revision = turn_manager.get_context_revision()
	var valid = func():
		return not _game_over and p.is_alive() and _has_character_body(p) \
			and revision == turn_manager.get_context_revision() \
			and (not allowed.is_valid() or allowed.call())
	if not valid.call():
		return LiehuoOutcome.INVALIDATED
	var use = await _ask_liehuo(p, valid)
	if use == CHOICE_INVALID or not valid.call():
		return LiehuoOutcome.INVALIDATED
	# 原盾离区属于未能发动，不是取消整个拆/顺；保留C02既有行为。
	if use != 1 or p.get_equipment_card("armor") != shield:
		return LiehuoOutcome.NOT_USED
	p.lose_hp(1)
	_public_result("%s 发动【烈火盾】：失去1点体力，【%s】对其无效（%d/%d）" % [p.player_name, CardData.get_type_name(sub), p.hp, p.max_hp])
	_sync_all_ui()
	if p.is_dying() or p.has_nathaniel_form_or_loss_watch():
		if await _resolve_dying(p, null, "liehuo") == CHOICE_INVALID: return LiehuoOutcome.INVALIDATED
	return LiehuoOutcome.PREVENTED

# 询问是否发动烈火盾：玩家0弹窗，AI 默认不发动
func _ask_liehuo(p: Player, allowed: Callable = Callable()) -> int:
	if _liehuo_override.is_valid():
		return 1 if await _liehuo_override.call() else 0
	if _is_human(p):
		_set_input_player(p)
		return await _show_liehuo_prompt(allowed)
	return 0  # AI 暂不主动发动

# 玩家0的【烈火盾】响应弹窗（锚点居中）
func _show_liehuo_prompt(allowed: Callable = Callable()) -> int:
	# 测试钩子：跳过 UI 直接返回
	if _liehuo_override.is_valid():
		return 1 if await _liehuo_override.call() else 0

	var answer = ChoicePromptAnswer.new()
	var overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.55)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 100

	var vbox = VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	overlay.add_child(vbox)

	var label = Label.new()
	label.text = "【烈火盾】！你成为拆/顺的目标\n是否失去1点体力，使此牌对你无效？"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(1, 0.9, 0.7))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(600, 80)
	vbox.add_child(label)

	var hbox = HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 20)
	vbox.add_child(hbox)

	var pay_btn = Button.new()
	pay_btn.text = "失去1点体力，令此牌无效"
	pay_btn.custom_minimum_size = Vector2(180, 44)
	hbox.add_child(pay_btn)

	var lose_btn = Button.new()
	lose_btn.text = "不发动，继续结算"
	lose_btn.custom_minimum_size = Vector2(180, 44)
	lose_btn.modulate = Color(0.7, 0.7, 0.7)
	hbox.add_child(lose_btn)

	pay_btn.pressed.connect(func(): answer.submit(1))
	lose_btn.pressed.connect(func(): answer.submit(0))
	# E03-Q2：响应超时不发动；关闭/过期仍明确失效。
	var result = await _wait_choice_prompt(overlay, answer, allowed)
	return 0 if result == -1 else result

func _on_chain_response_check(chain: EffectChain, responder: Player, expected_sub: CardData.CardSubType, attacker: Player, response_count: int = 1) -> bool:
	if expected_sub != CardData.CardSubType.DODGE:
		return false
	if _is_mountain_body(responder):
		if not _has_damage_target_body(responder):
			chain.is_cancelled = true
		return false # Ordinary mountain has no controller/gesture/card response.
	var revision = turn_manager.get_context_revision()
	var name_on_card = attacker.player_name if attacker != null else "已失去来源的效果"
	var prompt = func(progress): return await _show_dodge_prompt(name_on_card, "杀", progress, responder)
	var dodged = await _ask_basic_card_responses(responder, expected_sub, prompt, response_count, _dodge_override)
	if dodged == BasicResponseOutcome.INVALIDATED or _game_over or revision != turn_manager.get_context_revision() or not responder.is_alive():
		chain.is_cancelled = true
		chain.continuation_invalid = true
		return false
	_history_event("dodged" if dodged == BasicResponseOutcome.PAID else "declined",
		"%s 的【闪】抵消了【杀】" % responder.player_name if dodged == BasicResponseOutcome.PAID else (
			"%s 未完成【闪】响应" % responder.player_name if response_count > 1 else "%s 未打出【闪】" % responder.player_name), responder)
	return dodged == BasicResponseOutcome.PAID

func _show_dodge_prompt(attacker_name: String, card_name: String, progress: String = "", responder: Player = null) -> int:
	if _game_over:
		return CHOICE_INVALID
	var answer = ChoicePromptAnswer.new()
	var overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.55)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 100

	var vbox = VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	overlay.add_child(vbox)

	var label = Label.new()
	label.text = "%s 对你使用了【%s】\n是否出【闪】响应？" % [attacker_name, card_name]
	label.text += progress
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(1, 0.9, 0.7))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(500, 60)
	vbox.add_child(label)

	var hbox = HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 20)
	vbox.add_child(hbox)

	var dodge_btn = Button.new()
	dodge_btn.text = "出【闪】"
	dodge_btn.custom_minimum_size = Vector2(160, 44)
	hbox.add_child(dodge_btn)

	var skip_btn = Button.new()
	skip_btn.text = "不响应"
	skip_btn.custom_minimum_size = Vector2(160, 44)
	hbox.add_child(skip_btn)

	dodge_btn.pressed.connect(answer.submit.bind(1), CONNECT_ONE_SHOT)
	skip_btn.pressed.connect(answer.submit.bind(0), CONNECT_ONE_SHOT)
	_track_dodge_payment(overlay, dodge_btn, responder)
	var result = await _wait_choice_prompt(overlay, answer)
	return 0 if result == -1 else result

func _track_dodge_payment(overlay: Control, button: Button, responder: Player) -> void:
	if responder == null: return
	overlay.set_meta("dodge_responder", responder)
	if not responder.has_jack_gang(): return
	var refresh = func():
		button.disabled = not _has_character_body(responder) or responder.philipp_sealed \
			or not HandPayment.has_response(responder, CardData.CardSubType.DODGE)
	refresh.call()
	overlay.set_meta("refresh_dodge", refresh)

signal _target_cfm_result(result: bool)

# 选择目标后的确认弹窗
func _show_target_confirm(attacker_name: String, target_name: String, sub: CardData.CardSubType, allowed: Callable = Callable()) -> int:
	# 测试钩子：跳过 UI 直接返回
	if _target_confirm_override.is_valid():
		var reply = await _target_confirm_override.call()
		if typeof(reply) == TYPE_INT and reply == CHOICE_INVALID: return CHOICE_INVALID
		return 1 if reply else 0
	if _game_over or (allowed.is_valid() and not allowed.call()): return CHOICE_INVALID
	var answer = ChoicePromptAnswer.new()

	var overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.55)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 100

	var vbox = VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	overlay.add_child(vbox)

	var label = Label.new()
	label.text = "是否对 %s 打出一张【%s】？" % [target_name, CardData.get_type_name(sub)]
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(1, 0.9, 0.7))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(500, 60)
	vbox.add_child(label)

	var hbox = HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 20)
	vbox.add_child(hbox)

	var yes_btn = Button.new()
	yes_btn.text = "是"
	yes_btn.custom_minimum_size = Vector2(160, 44)
	hbox.add_child(yes_btn)

	var no_btn = Button.new()
	no_btn.text = "否"
	no_btn.custom_minimum_size = Vector2(160, 44)
	hbox.add_child(no_btn)

	yes_btn.pressed.connect(func(): answer.submit(1), CONNECT_ONE_SHOT)
	no_btn.pressed.connect(func(): answer.submit(0), CONNECT_ONE_SHOT)
	return await _wait_choice_prompt(overlay, answer, allowed, false)

func _offer_damage_sacrifice(chain: EffectChain, subject: Player, source: Player, amount: int) -> bool:
	var record = chain.damage
	if amount > 0 and not record.sacrifice_offered:
		amount = record.amount_with_jack_revenge(amount)
		record.sacrifice_offered = true
		var revision = turn_manager.get_context_revision()
		# Q9: an already established damage effect can hit a character who began this chain dying.
		var allow_dying_target = chain.skip_targeting and subject.is_dying()
		var valid = func():
			return not _game_over and revision == turn_manager.get_context_revision() \
				and (subject.is_alive() or (allow_dying_target and subject.is_dying())) and chain.target_player == subject
		var reply = await _maybe_sacrifice_result(source, subject, amount, chain.damage_element, valid, allow_dying_target, record.prior_sacrifice)
		if reply.invalidated or not valid.call():
			_abandon_card_actions([reply.get("card_action")])
			chain.continuation_invalid = true
			chain.is_cancelled = true
			return true
		var substitute: Player = reply.player
		if substitute != null:
			record.transfer_target = substitute
			record.transfer_amount = amount
			record.transfer_action = reply.get("card_action")
			if substitute.is_dead():
				_public_result("%s 使用【舍己为人】：防止 %s 的此次伤害；已死亡，不再承受转移伤害" % [substitute.player_name, subject.player_name])
			else:
				_public_result("%s 使用【舍己为人】：防止 %s 的此次伤害，随后承受独立新伤害" % [substitute.player_name, subject.player_name])
			return true
	return false

func _on_chain_trigger(chain: EffectChain, event_name: String, subject: Player, source: Player, data: Dictionary) -> bool:
	if event_name == "on_being_targeted":
		_history_event("target", "%s 对 %s 使用【%s】" % [source.player_name if source != null else "无来源", subject.player_name,
			chain.source_card.card_name if chain.source_card != null else "伤害"], source, [subject])
	if event_name == "damage_applied":
		_history_event("damage", "%s 对 %s 造成%d点%s伤害" % [source.player_name if source != null else "无来源", subject.player_name,
			chain.damage.applied_amount, ["普通", "火焰", "雷电"][chain.damage.element]], source, [subject], {"amount": chain.damage.applied_amount, "element": chain.damage.element})
	if event_name in ["damage_applied", "health_loss_applied"] and source != null and "jack_revenge" in chain.damage.events:
		_public_result("%s 发动【复仇】，获得 1 个威望" % source.player_name)
		if await _learn_steve_skill(source, "复仇") == CHOICE_INVALID:
			chain.continuation_invalid = true
			return true
	if _game_over:
		chain.terminal_complete = true
		return true
	var record = chain.damage
	if event_name == "on_being_targeted":
		var target_revision = turn_manager.get_context_revision()
		var target_generation = _dying_lifecycle_generation
		var target_valid = func(): return not _game_over and target_revision == turn_manager.get_context_revision() \
			and target_generation == _dying_lifecycle_generation and _has_damage_target_body(subject) \
			and subject.is_alive() and chain.target_player == subject
		var immune = await _peter_ignore_effect(subject,chain.declared_targets,"strike",target_valid)
		if immune == CHOICE_INVALID:
			chain.continuation_invalid = true
			return true
		if immune == 1: return true
		var invalid: Array = []
		var prepared = await _prepare_strike_target(source, subject, chain.ignore_target_restrictions, invalid, chain.awakening_target_bound)
		if not invalid.is_empty(): chain.continuation_invalid = true
		return not prepared

	if event_name == "before_deal_damage":
		if record.source_modifiers_applied:
			return false
		record.source_modifiers_applied = true
		var actual = chain.target_player
		if subject == null or record.is_chain:
			return false
		record.lieqi_source_bonus_applied = subject.sally_lieqi_bonus(actual) > 0
		record.woman_source_bonus_applied = subject.sally_woman_bonus(actual) > 0
		data["value"] += subject.sally_source_bonus(actual)
		var weapon = subject.effective_weapon()
		var weapon_enabled = actual.effective_armor() != CardData.CardSubType.QINGGANG_SHIELD
		if record.from_strike and weapon_enabled:
			if weapon == CardData.CardSubType.ICE_SWORD and actual.hand_size() > 0:
				# E03e-6-Q1：不足两张时弃置全部现有手牌。
				var original_weapon = subject.get_equipment_card("weapon")
				var revision = turn_manager.get_context_revision()
				var hit_valid = func():
					return not _game_over and not chain.is_cancelled \
						and revision == turn_manager.get_context_revision() \
						and _has_damage_target_body(actual) and actual.is_alive() and chain.target_player == actual
				var choice_valid = func():
					return hit_valid.call() and _has_character_body(subject) and subject.is_alive() \
						and record.source == subject and subject.effective_weapon() == CardData.CardSubType.ICE_SWORD \
						and subject.get_equipment_card("weapon") == original_weapon \
						and actual.effective_armor() != CardData.CardSubType.QINGGANG_SHIELD
				_set_input_player(subject)
				var chosen = 1 if not _is_human(subject) else await _ask_ice_sword(actual.player_name, choice_valid)
				if not hit_valid.call():
					chain.is_cancelled = true
					return true
				if subject.is_dead():
					record.refresh_source() # TIME-04：不发动寒冰，原伤害无源继续。
					return false
				if chosen == CHOICE_INVALID or not choice_valid.call():
					chain.is_cancelled = true
					return true
				var discard_count = mini(2, actual.hand_size())
				if chosen == 1 and discard_count > 0:
					var boundary = await _before_external_card_loss(subject, "ice_sword", _hand_loss_atoms(actual, discard_count), choice_valid)
					if boundary == CardLossTransaction.Outcome.INVALIDATED:
						chain.continuation_invalid = true
						return true
					if boundary == CardLossTransaction.Outcome.PREVENTED: return true
				if chosen == 1 and discard_count > 0 and _discard_hand_cards(actual, discard_count):
					_public_result("%s 发动【寒冰剑】：防止本次伤害，弃置 %s %d张手牌" % [subject.player_name, actual.player_name, discard_count])
					if await _await_hand_awakening(actual) == CHOICE_INVALID or not hit_valid.call():
						chain.continuation_invalid = true
					_sync_all_ui()
					return true
			if weapon == CardData.CardSubType.ZHANGBA_SPEAR:
				var original_weapon = subject.get_equipment_card("weapon")
				var revision = turn_manager.get_context_revision()
				var hit_valid = func():
					return not _game_over and not chain.is_cancelled \
						and revision == turn_manager.get_context_revision() \
						and _has_damage_target_body(actual) and actual.is_alive() and chain.target_player == actual
				var choice_valid = func():
					return hit_valid.call() and _has_character_body(subject) and subject.is_alive() \
						and record.source == subject and subject.effective_weapon() == CardData.CardSubType.ZHANGBA_SPEAR \
						and subject.get_equipment_card("weapon") == original_weapon \
						and actual.effective_armor() != CardData.CardSubType.QINGGANG_SHIELD
				var chosen = await _ask_zhangba_extra(subject, choice_valid)
				if not hit_valid.call():
					chain.is_cancelled = true
					return true
				# TIME-04：等待中来源最终死亡，不能发动/支付丈八，原杀余伤无源继续。
				if subject.is_dead():
					record.refresh_source()
					return false
				if chosen < 0 or not choice_valid.call():
					chain.is_cancelled = true
					return true
				var extra = clampi(chosen, 0, 3)
				if extra > 0:
					var rage_before = _rage_bonus(subject)
					subject.lose_hp(extra)
					_update_debug("%s 流失 %d 点体力（发动【丈八蛇矛】，尚未造成伤害）" % [subject.player_name, extra])
					if subject.is_dying() or subject.has_nathaniel_form_or_loss_watch():
						if await _resolve_dying(subject, null, "zhangba", chain) == CHOICE_INVALID:
							chain.continuation_invalid = true
							return true
					# 已付费用不回滚；救援后来源死亡/武器离区不撤销已付加伤。
					if not hit_valid.call():
						chain.is_cancelled = true
						return true
					# 原始基础值已经含暴怒；只更新差额，不能重复加整个已损失体力。
					var rage_delta = _rage_bonus(subject) - rage_before if not subject.is_dead() else 0
					record.rage_bonus = maxi(0, record.rage_bonus + rage_delta)
					data["value"] += extra + rage_delta
			if weapon == CardData.CardSubType.GUDING_BLADE and actual.hand_size() == 0:
				data["value"] += 1
		if weapon_enabled and weapon == CardData.CardSubType.CALAMITY_SWORD:
			data["value"] = maxi(data["value"] - 1, 0)

	if event_name == "before_take_damage":
		if record.target_modifiers_applied:
			return false
		record.target_modifiers_applied = true
		if subject == null or subject.is_dead():
			return true
		if subject.has_sally_lieqi() and not subject.sally_first_taken:
			data["value"] += 1
			record.lieqi_target_bonus_applied = true
		if _is_mountain_body(subject):
			if not _has_damage_target_body(subject): return true
			if chain.damage_element != EffectChain.DamageType.PHYSICAL:
				data["value"] += 1 # Target modifier, once; not a source bonus.
		var paixiong = await _try_paixiong_block(subject, source)
		if paixiong == PaixiongOutcome.PREVENTED:
			data["value"] = 0
			return true
		if paixiong == PaixiongOutcome.INVALIDATED:
			chain.is_cancelled = true
			return true
		# 选择期间来源可能最终死亡；后续目标侧效果只能读取当前来源。
		record.refresh_source()
		source = record.source
		# NA-Q3: Sacrifice can take the full pending damage before Nathaniel's armor.
		if subject.has_nathaniel_roulin() and _skill_active_for_turn(subject, "肉林") and await _offer_damage_sacrifice(chain, subject, source, data["value"]):
			return true
		record.refresh_source()
		source = record.source
		var ignore_armor = record.from_strike and not record.is_chain and source != null \
			and source.effective_weapon() == CardData.CardSubType.QINGGANG_SWORD
		var armor = subject.effective_armor()
		if not ignore_armor:
			if (armor == CardData.CardSubType.QIXING_PAO and chain.damage_element != EffectChain.DamageType.PHYSICAL) \
					or (armor == CardData.CardSubType.BAIHUA_SKIRT and subject.hp == 1):
				data["value"] = 0
				return true
			if armor == CardData.CardSubType.SILVER_LION or (record.from_strike and armor == CardData.CardSubType.ZHANQI):
				data["value"] = mini(data["value"], 1)
			if armor == CardData.CardSubType.CALAMITY_ROBE and chain.damage_element == EffectChain.DamageType.FIRE:
				data["value"] += 1
		var fate_revision = turn_manager.get_context_revision()
		var fate_valid = func():
			return not _game_over and fate_revision == turn_manager.get_context_revision() \
				and _has_character_body(subject) and subject.is_alive() and chain.target_player == subject
		var fate_reply = await _try_fate_blade_save(subject, record.amount_with_jack_revenge(data["value"]), fate_valid)
		if fate_reply == CHOICE_INVALID:
			chain.is_cancelled = true
			return true
		if fate_reply == 1:
			data["value"] = 0
			return true
		record.refresh_source()
		source = record.source
		if await _offer_damage_sacrifice(chain, subject, source, data["value"]):
			return true
		record.converted_to_hp_loss = subject.has_nathaniel_roulin() and _skill_active_for_turn(subject, "肉林")
		record.smoking_hp_protected = _sally_hp_is_protected(subject)

	if event_name == "health_loss_applied":
		_public_result("%s 的【肉林】将伤害改为流失 %d 点体力" % [subject.player_name, record.applied_amount])
		if subject.has_nathaniel_roulin():
			if await _learn_steve_skill(subject, "肉林") == CHOICE_INVALID:
				chain.continuation_invalid = true
				return true
		_sync_all_ui()
		if subject.is_dying():
			if await _resolve_dying(subject, null, "nathaniel_health_loss", chain) == CHOICE_INVALID:
				chain.continuation_invalid = true
		elif await _resolve_nathaniel_form(subject) == CHOICE_INVALID:
			chain.continuation_invalid = true
		if _game_over: chain.terminal_complete = true
		return chain.continuation_invalid

	if event_name == "damage_applied":
		_update_debug("%s 受到 %d 点伤害" % [subject.player_name, data["damage"]])
		if record.rage_bonus > 0 and source != null and not record.smoking_hp_protected:
			var revision = turn_manager.get_context_revision()
			var generation = _dying_lifecycle_generation
			if await _learn_steve_skill(source, "暴怒") == CHOICE_INVALID or _game_over \
					or generation != _dying_lifecycle_generation or not turn_manager.same_effect_context(revision):
				chain.continuation_invalid = true
				return true
		if record.lieqi_source_bonus_applied or record.woman_source_bonus_applied or record.lieqi_target_bonus_applied:
			var revision = turn_manager.get_context_revision()
			var generation = _dying_lifecycle_generation
			var context_valid = func():
				return not _game_over and generation == _dying_lifecycle_generation \
					and turn_manager.same_effect_context(revision)
			if not await _learn_sally_damage_skills(source, subject, record, context_valid):
				chain.continuation_invalid = true
				return true
		if record.smoking_hp_protected:
			_public_result("%s 的【抽烟】保护体力：伤害仍成立，体力不降低" % subject.player_name)
		_sync_all_ui()
		if subject.is_alive() and subject.has_nathaniel_form_or_loss_watch():
			if await _resolve_nathaniel_form(subject) == CHOICE_INVALID:
				chain.continuation_invalid = true
				return true
		# SI-Q4: offer Emergency before ordinary rescue of the damage victim.
		if await _try_simba_emergency(subject, chain) == CHOICE_INVALID:
			chain.continuation_invalid = true
			return true
		if _game_over:
			chain.terminal_complete = true
			return true
		if subject.is_dying():
			await _resolve_dying(subject, source, "damage", chain)
		# before_death checkpoint 也可能救回目标；重查被普通救援延后的终局。
		_check_win_condition(null, null)
		if _game_over:
			chain.terminal_complete = true # G-01: committed damage is not cancelled.
			return true
		return false

	if event_name == "after_deal_damage" and subject != null and subject.is_alive():
		_trigger_pofeng(subject, data["damage"])
		var post_revision = turn_manager.get_context_revision()
		var post_generation = _dying_lifecycle_generation
		var claw_result = await _try_gou_lian_claw(subject, chain.target_player)
		if claw_result == CHOICE_INVALID or post_revision != turn_manager.get_context_revision() \
				or post_generation != _dying_lifecycle_generation:
			chain.continuation_invalid = true
			return true
		if _game_over: return true
		record.refresh_source()
		if subject.is_dead() or not chain.target_player.is_alive():
			return false
		var blood_result = await _try_bloodthirsty(subject, chain.target_player, data["damage"])
		if blood_result == CHOICE_INVALID or post_revision != turn_manager.get_context_revision() \
				or post_generation != _dying_lifecycle_generation:
			chain.continuation_invalid = true
			return true
		if _game_over: return true
		record.refresh_source()
		if subject.is_dead() or not chain.target_player.is_alive():
			return false
		# EQ-06：首次达到阈值的整次伤害只激活，从下一次伤害才按点发动。
		var soul_original = subject.get_equipment_card("weapon")
		var soul_was_active = subject.effective_weapon() == CardData.CardSubType.SOUL_BLADE and subject.soul_blade_activated
		_update_soul_blade_count(subject, chain.target_player, data["damage"])
		if soul_was_active and record.from_strike and not record.is_chain and not _is_mountain_body(chain.target_player):
			for point in data["damage"]:
				if _game_over or post_revision != turn_manager.get_context_revision() \
						or not _has_character_body(subject) or not _has_character_body(chain.target_player) \
						or not subject.is_alive() or not chain.target_player.is_alive() \
						or subject.get_equipment_card("weapon") != soul_original:
					chain.continuation_invalid = true
					return true
				if await _try_soul_blade(subject, chain.target_player) == CHOICE_INVALID:
					chain.continuation_invalid = true
					return true
		if not record.smoking_hp_protected and await _try_kaiwen_deal(subject, chain.target_player, data["damage"]) == CHOICE_INVALID:
			chain.continuation_invalid = true
			return true
		if await _try_benny_slander(record) == CHOICE_INVALID:
			chain.continuation_invalid = true
			return true

	if event_name == "after_take_damage":
		if subject != null and subject.is_alive():
			if await _try_thorn_counter(subject, source, data["damage"]) == CHOICE_INVALID:
				chain.continuation_invalid = true
				return true
			if _game_over: return true
			if await _try_kaiwen_receive(subject, source, data["damage"]) == CHOICE_INVALID:
				chain.continuation_invalid = true
				return true
		if await _try_jack_speak_up(record) == CHOICE_INVALID:
			chain.continuation_invalid = true
			return true
	return false

func _try_jack_speak_up(record: DamageRecord) -> int:
	var anchor = _retained_effect_anchor(record.target) if _is_mountain_body(record.target) else record.target
	var order = _character_order_from(anchor)
	if order.is_empty(): order = players.duplicate()
	for jack in order:
		if not players.has(jack): continue
		var options = _jack_speak_up_choices(jack, record)
		if options.is_empty(): continue
		var source = record.source
		var origin = turn_manager.get_context_revision()
		var generation = _dying_lifecycle_generation
		var reset = jack.general_reset_revision
		var hand = HandSelection.new(jack)
		var current = func():
			return not _game_over and turn_manager.same_effect_context(origin) \
				and generation == _dying_lifecycle_generation and _has_character_body(jack) \
				and reset == jack.general_reset_revision and jack.has_jack_speak_up()
		var valid = func():
			return current.call() and hand.hand == jack.hand and hand.determined == jack.determined_cards \
				and _jack_speak_up_choices(jack, record) == options and record.source == source
		var selected: int
		if _is_human(jack):
			_set_input_player(jack)
			var labels = options.map(func(sub): return "使用【%s】" % CardData.get_type_name(sub))
			var choice = await _show_choice_popup("【出头】是否对 %s 使用杀？" % source.player_name, labels, valid)
			if choice == CHOICE_INVALID or not valid.call(): return CHOICE_INVALID
			if choice == -1: continue
			selected = options[choice]
		else:
			selected = await _choose_ai_response(jack, "jack_speak_up", options, {
				"targets": [ActorIdentity.key_for(players, unit_registry, source)]})
			if not valid.call(): return CHOICE_INVALID
			if selected == -1: continue
		var speak_actions: Array = []
		var outcome = await _run_steve_borrowed_effect(jack, "出头",
			_resolve_jack_speak_up_effect.bind(jack, source, selected, current, valid, speak_actions))
		if outcome == CHOICE_INVALID: return CHOICE_INVALID
		if outcome == 2: continue
		if not speak_actions.is_empty() and not _steve_review_in_progress:
			var play_actor = _play_actor()
			if is_instance_valid(play_actor) and play_actor.has_steve_learning() and _can_use_play_skill(play_actor):
				await _maybe_steve_review_play_card(play_actor, speak_actions.back())
		return outcome
	return 0

func _resolve_jack_speak_up_effect(jack: Player, source: Player, selected: int, current: Callable, valid: Callable, action_out: Array = []) -> int:
	var ei_su = await _check_confirmed_skill_ei(jack, "出头", valid)
	if ei_su == CHOICE_INVALID: return CHOICE_INVALID
	if ei_su != 0: return 2
	if not valid.call(): return CHOICE_INVALID
	var targets = await _choose_borrowed_strike_targets(jack, source, selected, valid, true, "出头", false)
	if not targets is Array or not valid.call(): return CHOICE_INVALID
	var outcome = await _resolve_borrowed_strike(jack, targets, selected, valid, true, false, "出头", action_out)
	if outcome == CHOICE_INVALID: return CHOICE_INVALID
	# JA-Q8: even a dodged Strike counts after its card actions have finished.
	if current.call() and jack.is_alive():
		jack.jack_prestige += 1
		_public_result("%s 发动【出头】，获得 1 个威望" % jack.player_name)
	return outcome

func _try_thorn_counter(victim: Player, source: Player, amount: int) -> int:
	if source == null or victim == null or source == victim:
		return 0
	if not victim.is_alive() or not source.is_alive():
		return 0
	if victim.effective_armor() != CardData.CardSubType.THORN_ARMOR:
		return 0
	var original = victim.get_equipment_card("armor")
	var revision = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	var valid = func():
		return not _game_over and revision == turn_manager.get_context_revision() \
			and generation == _dying_lifecycle_generation \
			and _has_character_body(victim) and _has_character_body(source) and victim.is_alive() and source.is_alive() \
			and original != null and victim.get_equipment_card("armor") == original
	for i in amount:
		if not valid.call(): return CHOICE_INVALID
		# 手册3.2默认平局续猜；装傻单次平局例外不适用于荆棘。
		var r = await _do_ping_dian(victim, source, valid)
		if r == RPS_INVALID or not valid.call(): return CHOICE_INVALID
		if r == RPS_WIN:
			_update_debug("%s 的【荆棘战甲】拼点获胜，对 %s 造成 1 点伤害！" % [victim.player_name, source.player_name])
			var counter = await _deal_damage_result(victim, source, 1, EffectChain.DamageType.PHYSICAL)
			if counter.invalidated: return CHOICE_INVALID
			# 正常反伤终局或来源最终死亡不属于技术失效，也不再向死人拼点。
			if _game_over or not source.is_alive() or not victim.is_alive(): return 0
	_sync_all_ui()
	return 0

# ============================
#  【你个壊货】（凯文·罗本）
# ============================

# 受到伤害时：victim 是凯文，与伤害来源 source 拼点，赢摸两张
func _try_kaiwen_receive(victim: Player, source: Player, amount: int) -> int:
	return await _try_kaiwen_ping(victim, source, amount, true)

# 造成伤害时：source 是凯文，与受伤目标 victim 拼点，赢摸两张
func _try_kaiwen_deal(source: Player, victim: Player, amount: int) -> int:
	return await _try_kaiwen_ping(victim, source, amount, false)

# 核心：可选发动（玩家0弹窗 / AI 默认发动），按伤害点数逐点触发，赢摸两张
# is_receive = true 表示凯文是受伤方（victim），false 表示凯文是伤害来源（source）
func _has_kaiwen_ping_skill(p: Player) -> bool:
	return (p.has_general_skill("凯文·罗本") or p.has_steve_borrowed_skill("你个壊货")) \
		and _skill_active_for_turn(p, "你个壊货")

func _try_kaiwen_ping(victim: Player, source: Player, amount: int, is_receive: bool) -> int:
	var kaiwen: Player = victim if is_receive else source
	var opponent: Player = source if is_receive else victim
	if kaiwen == null or opponent == null or kaiwen == opponent:
		return 0
	if _is_mountain_body(kaiwen) or _is_mountain_body(opponent):
		return 0 # I04-Q14: not eligible, not an invalidated paid action.
	if not _has_kaiwen_ping_skill(kaiwen):
		return 0
	if not kaiwen.is_alive() or not opponent.is_alive():
		return 0
	var generation = _dying_lifecycle_generation
	var revision = turn_manager.get_context_revision()
	var context_valid = func():
		return not _game_over and generation == _dying_lifecycle_generation and turn_manager.same_effect_context(revision) \
			and players.has(kaiwen) and _has_character_body(opponent) \
			and kaiwen.is_alive() and opponent.is_alive()
	var valid = func(): return context_valid.call() and _has_kaiwen_ping_skill(kaiwen)
	for i in amount:
		if not context_valid.call(): return CHOICE_INVALID
		if not _has_kaiwen_ping_skill(kaiwen): break
		# 伤害效果先展示（日志 + 体力变化），稍作停顿再询问是否发动
		if not _kaiwen_override.is_valid():
			await get_tree().create_timer(0.8).timeout
		if not valid.call():
			return CHOICE_INVALID
		var use = await _ask_kaiwen(kaiwen, opponent, is_receive, valid)
		if use == CHOICE_INVALID or not valid.call():
			return CHOICE_INVALID
		if use == 0:
			continue
		if await _run_steve_borrowed_effect(kaiwen, "你个壊货", _resolve_kaiwen_point.bind(kaiwen, opponent, valid)) == CHOICE_INVALID:
			return CHOICE_INVALID
	_sync_all_ui()
	return 0

func _resolve_kaiwen_point(kaiwen: Player, opponent: Player, valid: Callable) -> int:
	var intercepted = await _check_confirmed_skill_ei(kaiwen, "你个壊货", valid)
	if intercepted == CHOICE_INVALID or (intercepted == 0 and not valid.call()): return CHOICE_INVALID
	if intercepted == 1: return 0
	# RPS-06：每点伤害只猜一次，平局不重猜、不摸牌。
	var contest = func(target: Player) -> int:
		var result = await _do_ping_dian_once(kaiwen, target, valid)
		if result == RPS_INVALID or not valid.call(): return CHOICE_INVALID
		if result == RPS_WIN:
			var batch = _draw_blank_cards(kaiwen, 2)
			if await _resolve_corruption_batch(batch) == CHOICE_INVALID or not valid.call(): return CHOICE_INVALID
		return 1
	var lose_kw = func(target: Player) -> int:
		if not _has_character_body(target) or not target.is_alive() or not _mountain_effect_reaches(_retained_effect_anchor(kaiwen), target): return 0
		return await contest.call(target)
	if await _check_tim_breath(kaiwen, "你个壊货", [opponent], lose_kw) == CHOICE_INVALID or not valid.call():
		return CHOICE_INVALID
	return await contest.call(opponent)

# 询问是否发动【你个壊货】：玩家0弹窗，AI 默认发动（摸牌收益）
func _ask_kaiwen(kaiwen: Player, opponent: Player, is_receive: bool, allowed: Callable = Callable()) -> int:
	if _kaiwen_override.is_valid():
		var reply = await _kaiwen_override.call()
		return CHOICE_INVALID if typeof(reply) == TYPE_INT and reply == CHOICE_INVALID else (1 if reply else 0)
	var reply := 1
	if _is_human(kaiwen):
		_set_input_player(kaiwen)
		reply = await _show_kaiwen_prompt(opponent.player_name, is_receive, allowed)
	return reply

func _show_kaiwen_prompt(opponent_name: String, is_receive: bool, allowed: Callable = Callable()) -> int:
	var overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.55)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 100

	var vbox = VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	overlay.add_child(vbox)

	var label = Label.new()
	if is_receive:
		label.text = "%s 对你造成了伤害\n是否发动【你个壊货】与其拼点？\n（赢则摸两张牌）" % opponent_name
	else:
		label.text = "你对 %s 造成了伤害\n是否发动【你个壊货】与其拼点？\n（赢则摸两张牌）" % opponent_name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(1, 0.9, 0.7))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(500, 80)
	vbox.add_child(label)

	var hbox = HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 20)
	vbox.add_child(hbox)

	var use_btn = Button.new()
	use_btn.text = "发动拼点"
	use_btn.custom_minimum_size = Vector2(160, 44)
	hbox.add_child(use_btn)

	var skip_btn = Button.new()
	skip_btn.text = "不发动"
	skip_btn.custom_minimum_size = Vector2(160, 44)
	skip_btn.modulate = Color(0.7, 0.7, 0.7)
	hbox.add_child(skip_btn)

	var answer = ChoicePromptAnswer.new()
	use_btn.pressed.connect(func():
		answer.submit(1)
	, CONNECT_ONE_SHOT)
	skip_btn.pressed.connect(func():
		answer.submit(0)
	, CONNECT_ONE_SHOT)

	var result = await _wait_choice_prompt(overlay, answer, allowed)
	return CHOICE_INVALID if result == CHOICE_INVALID else (1 if result == 1 else 0)

# 所有伤害统一走这里：
#   ① 询问【舍己为人】（其他玩家可代替受伤者承受等量同属性伤害）
#   ② 施加伤害
#   ③ 濒死检查
#   ④ 属性伤害且实际受伤者处于连环状态 → 铁索传导（传导伤害本身不再拦截/二次传导）
# source 可为 null（边界情况），此时不触发铁索传导
# 返回实际受伤者
func _deal_damage(source: Player, target: Player, amount: int, element: EffectChain.DamageType) -> Player:
	var result = await _deal_damage_result(source, target, amount, element)
	return result.target

# 需要继续判定/多目标结算的调用者必须使用显式结果，不能把失效当普通受伤。
func _deal_duel_damage(source: Player, target: Player, duel_bonus: int) -> Dictionary:
	var rage = _rage_bonus(source)
	return await _deal_damage_result(source, target, 1 + rage + duel_bonus, EffectChain.DamageType.PHYSICAL, rage)

func _deal_damage_result(source: Player, target: Player, amount: int, element: EffectChain.DamageType, rage: int = 0) -> Dictionary:
	if _game_over or target == null or target.is_dead() or amount <= 0:
		return {"target": target, "invalidated": false}
	var chain = _new_damage_chain(source, target, null, amount, element)
	chain.damage.rage_bonus = rage
	var revision = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	chain.skip_targeting = true
	chain.skip_response = true
	await chain.start()
	await _finish_damage_chain(chain)
	var result = {"target": chain.damage.final_damage().target, "invalidated": chain.continuation_invalid}
	if chain.continuation_invalid or not turn_manager.same_effect_context(revision) or generation != _dying_lifecycle_generation:
		result.invalidated = true
		return result
	if chain.damage.final_damage().dealt_damage():
		if _game_over: return result # 正常终局不是技术失效，但外层不再继续目标。
		if await _try_calamity_transfer(chain.source_player) == CHOICE_INVALID:
			result.invalidated = true
			return result
	var revealed = await _maybe_ask_reveal()
	result.invalidated = revealed == CHOICE_INVALID or _game_over or not turn_manager.same_effect_context(revision) or generation != _dying_lifecycle_generation
	return result

func _trigger_pofeng(source: Player, amount: int):
	if source == null or amount <= 0:
		return
	if source.effective_weapon() != CardData.CardSubType.POFENG_SPEAR:
		return
	source.hand_limit_bonus += amount
	_public_result("%s 发动【破风枪】：造成 %d 点伤害，手牌上限 +%d（当前上限 %d）" % [source.player_name, amount, amount, source.hand_limit()])
	_sync_all_ui()

# ============================
#  【命运之刃】保命判定
# ============================

# 目标将要受到致命伤害（伤害 ≥ 当前体力）且装备【命运之刃】时，可弃置此武器防止本次伤害
# 1=已付费用防止，0=未触发/自愿拒绝，CHOICE_INVALID=等待失效。
func _try_fate_blade_save(victim: Player, amount: int, allowed: Callable = Callable()) -> int:
	if victim == null or not victim.is_alive():
		return 0
	if victim.effective_weapon() != CardData.CardSubType.FATE_BLADE:
		return 0
	if amount <= 0 or amount < victim.hp:
		return 0  # 非致命伤害，不触发
	var original_weapon = victim.get_equipment_card("weapon")
	var revision = turn_manager.get_context_revision()
	var valid = func():
		return not _game_over and revision == turn_manager.get_context_revision() \
			and _has_character_body(victim) and victim.is_alive() and amount >= victim.hp \
			and victim.effective_weapon() == CardData.CardSubType.FATE_BLADE \
			and original_weapon != null and victim.get_equipment_card("weapon") == original_weapon \
			and (not allowed.is_valid() or allowed.call())
	if not valid.call():
		return CHOICE_INVALID

	var use = await _ask_fate_blade(victim, valid)
	if use == CHOICE_INVALID or not valid.call():
		return CHOICE_INVALID
	if use != 1:
		return 0

	# 弃置命运之刃（进入弃牌堆）；装备占用永久保留（唯一性规则）
	var fate_blade = victim.remove_equipment("weapon")
	deck.discard(fate_blade)
	_update_debug("%s 弃置【命运之刃】，防止了 %d 点致命伤害！" % [victim.player_name, amount])
	_sync_all_ui()
	return 1

# 询问是否发动命运之刃：玩家0弹窗，AI 默认发动（保命）
func _ask_fate_blade(victim: Player, allowed: Callable = Callable()) -> int:
	if _is_human(victim):
		_set_input_player(victim)
		return await _show_fate_blade_prompt(victim, allowed)
	return 1  # AI 默认发动

# 玩家0的【命运之刃】响应弹窗（锚点居中）
func _show_fate_blade_prompt(victim: Player, allowed: Callable = Callable()) -> int:
	# 测试钩子：只决定「是否弃置」，没装备照样弃不了
	if _fate_blade_override.is_valid():
		var reply = await _fate_blade_override.call()
		return CHOICE_INVALID if typeof(reply) == TYPE_INT and reply == CHOICE_INVALID else (1 if reply else 0)
	var answer = ChoicePromptAnswer.new()

	var overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.55)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 100

	var vbox = VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	overlay.add_child(vbox)

	var label = Label.new()
	label.text = "你将受到致命伤害！\n是否弃置【命运之刃】防止本次伤害？"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(1, 0.9, 0.7))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(600, 80)
	vbox.add_child(label)

	var hbox = HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 20)
	vbox.add_child(hbox)

	var use_btn = Button.new()
	use_btn.text = "弃置【命运之刃】"
	use_btn.custom_minimum_size = Vector2(180, 44)
	hbox.add_child(use_btn)

	var skip_btn = Button.new()
	skip_btn.text = "放弃"
	skip_btn.custom_minimum_size = Vector2(180, 44)
	skip_btn.modulate = Color(0.7, 0.7, 0.7)
	hbox.add_child(skip_btn)

	use_btn.pressed.connect(func(): answer.submit(1))
	skip_btn.pressed.connect(func(): answer.submit(0))
	return await _wait_choice_prompt(overlay, answer, allowed, false)

# ============================
#  【勾镰爪】获得坐骑
# ============================

# 对一名角色造成伤害后，可获得其装备区里的一张坐骑牌（进入自己「已确定的牌」区）
# 在普通伤害后触发；目标仍不能行动或与自己相同（舍己为人自转移）不触发。
func _try_gou_lian_claw(source: Player, victim: Player) -> int:
	if source == null or victim == null or source == victim:
		return 0
	if not source.is_alive() or not victim.is_alive():
		return 0
	if source.effective_weapon() != CardData.CardSubType.GOU_LIAN_CLAW:
		return 0
	# 【青釭盾】：目标无视使用效果者的武器
	if victim.effective_armor() == CardData.CardSubType.QINGGANG_SHIELD:
		_update_debug("%s 的【青釭盾】无视了 %s 的【勾镰爪】！" % [victim.player_name, source.player_name])
		return 0
	var slots = victim.get_mount_slots()
	if slots.is_empty():
		return 0
	var original_weapon = source.get_equipment_card("weapon")
	var originals: Dictionary = {}
	for candidate in slots:
		originals[candidate] = _equipment_resource_for_pick(victim, candidate)
	var revision = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	var valid = func():
		return not _game_over and revision == turn_manager.get_context_revision() \
			and generation == _dying_lifecycle_generation \
			and _has_character_body(source) and source.is_alive() and _has_character_body(victim) and victim.is_alive() \
			and source.effective_weapon() == CardData.CardSubType.GOU_LIAN_CLAW \
			and source.get_equipment_card("weapon") == original_weapon \
			and victim.effective_armor() != CardData.CardSubType.QINGGANG_SHIELD

	var slot: String
	if _is_human(source):
		_set_input_player(source)
		slot = await _ask_gou_lian_slot(victim, slots, valid)
		if slot == "":
			return CHOICE_INVALID
		if slot == "cancel":
			_update_debug("%s 放弃发动【勾镰爪】" % source.player_name)
			return 0
	else:
		# AI 默认发动，随机选一匹
		slot = slots[ai_driver.rng.randi_range(0, slots.size() - 1)]

	if not valid.call() or not originals.has(slot) or originals[slot] == null \
			or _equipment_resource_for_pick(victim, slot) != originals[slot]:
		return CHOICE_INVALID
	var loss_slots: Array[String] = [slot]
	var boundary = await _before_external_card_loss(source, "gou_lian", _equipment_loss_atoms(victim, loss_slots), valid)
	if boundary == CardLossTransaction.Outcome.INVALIDATED: return CHOICE_INVALID
	if boundary == CardLossTransaction.Outcome.PREVENTED:
		_sync_all_ui()
		return 0 # Original damage already committed; no mount gain.
	var sub = victim.equipment[slot]
	var card = victim.remove_equipment(slot)
	if card == null:
		return CHOICE_INVALID
	source.determined_cards.append(card)
	if sub == CardData.CardSubType.HIDDEN_EQUIPMENT:
		# 已完成获得，再由原持有者声明；失效不撤销已经发生的移动。
		var declaration_valid = func():
			return not _game_over and revision == turn_manager.get_context_revision() \
				and generation == _dying_lifecycle_generation \
				and _has_character_body(source) and source.is_alive() and _has_character_body(victim) and victim.is_alive() \
				and source.determined_cards.has(card) and card.sub_type == CardData.CardSubType.HIDDEN_EQUIPMENT
		await _declare_stolen_hidden_equipment(victim, source, card, declaration_valid)
		if not valid.call() or card.sub_type == CardData.CardSubType.HIDDEN_EQUIPMENT:
			return CHOICE_INVALID
		sub = card.sub_type
	_public_result("%s 发动【勾镰爪】：获得 %s 的坐骑【%s】（已确定的牌 %d 张）" % [
		source.player_name, victim.player_name, CardData.get_type_name(sub), source.determined_cards.size()
	])
	_sync_all_ui()
	return 0

# 玩家0选择坐骑：独立答复；cancel是主动放弃，空串是失效，沿用无计时。
func _ask_gou_lian_slot(victim: Player, slots: Array[String], allowed: Callable = Callable()) -> String:
	var candidates: Array[String] = []
	var originals: Dictionary = {}
	for slot in slots:
		if Player.MOUNT_SLOTS.has(slot):
			var card = _equipment_resource_for_pick(victim, slot)
			if card != null:
				candidates.append(slot)
				originals[slot] = card
	var revision = turn_manager.get_context_revision()
	var valid = func():
		return not _game_over and revision == turn_manager.get_context_revision() \
			and _has_character_body(victim) and victim.is_alive() \
			and (not allowed.is_valid() or allowed.call()) \
			and candidates.any(func(slot): return _equipment_resource_for_pick(victim, slot) == originals[slot])
	if not valid.call():
		return ""
	# 测试钩子：直接返回槽位或 "cancel"
	if _gou_lian_slot_override.is_valid():
		var reply = await _gou_lian_slot_override.call()
		if not valid.call() or not reply is String:
			return ""
		return reply if reply == "cancel" or (originals.has(reply) and _equipment_resource_for_pick(victim, reply) == originals[reply]) else ""
	var answer = ChoicePromptAnswer.new()
	var overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.55)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 100
	var vbox = VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	overlay.add_child(vbox)
	var label = Label.new()
	label.text = "你造成了伤害\n选择要获得的坐骑（可取消）："
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(1, 0.9, 0.7))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(500, 60)
	vbox.add_child(label)
	var hbox = HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 20)
	vbox.add_child(hbox)
	for index in candidates.size():
		var slot = candidates[index]
		var btn = Button.new()
		btn.text = "%s：%s" % [Player.EQUIP_SLOT_NAMES[slot], CardData.get_type_name(victim.equipment[slot])]
		btn.custom_minimum_size = Vector2(160, 44)
		btn.pressed.connect(func(): answer.submit(index))
		hbox.add_child(btn)
	var cancel_btn = Button.new()
	cancel_btn.text = "取消"
	cancel_btn.custom_minimum_size = Vector2(160, 44)
	cancel_btn.modulate = Color(0.7, 0.7, 0.7)
	cancel_btn.pressed.connect(func(): answer.submit(-1))
	vbox.add_child(cancel_btn)
	var result = await _wait_choice_prompt(overlay, answer, valid, false)
	if result == CHOICE_INVALID or not valid.call():
		return ""
	if result == -1:
		return "cancel"
	if result < 0 or result >= candidates.size():
		return ""
	var selected = candidates[result]
	return selected if _equipment_resource_for_pick(victim, selected) == originals[selected] else ""

# ============================
#  猜拳拼点（石头/剪刀/布）
# ============================

# 猜拳判定：a 对 b，返回 a 视角结果（RPS_WIN / RPS_DRAW / RPS_LOSE）
func _rps_result(a: int, b: int) -> int:
	if a == b:
		return RPS_DRAW
	if (a == RPS_ROCK and b == RPS_SCISSORS) \
			or (a == RPS_SCISSORS and b == RPS_PAPER) \
			or (a == RPS_PAPER and b == RPS_ROCK):
		return RPS_WIN
	return RPS_LOSE

# 出拳：玩家0弹窗，AI 随机；测试钩子可指定任意玩家
func _rps_choice(p: Player, other_name: String, allowed: Callable = Callable()) -> int:
	if _rps_override.is_valid():
		return _rps_override.call(p)
	if _is_human(p):
		_set_input_player(p)
		return await _show_rps_prompt(p, other_name, allowed)
	return randi() % 3

# 玩家0的猜拳弹窗（石头/剪刀/布，锚点居中）
func _show_rps_prompt(p: Player, other_name: String, allowed: Callable = Callable()) -> int:
	if _game_over or (allowed.is_valid() and not allowed.call()):
		return RPS_INVALID
	var answer = ChoicePromptAnswer.new()
	var overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.55)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 100

	var vbox = VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	overlay.add_child(vbox)

	var label = Label.new()
	label.text = "【拼点】你 VS %s\n请出拳：" % other_name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(1, 0.9, 0.7))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(500, 60)
	vbox.add_child(label)

	var hbox = HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 20)
	vbox.add_child(hbox)

	var choices = [
		["石头", RPS_ROCK],
		["剪刀", RPS_SCISSORS],
		["布", RPS_PAPER],
	]
	for c in choices:
		var btn = Button.new()
		btn.text = c[0]
		btn.custom_minimum_size = Vector2(140, 44)
		var gesture: int = c[1]
		btn.pressed.connect(func(): answer.submit(gesture), CONNECT_ONE_SHOT)
		hbox.add_child(btn)

	var result = await _wait_choice_prompt(overlay, answer, allowed)
	# 正常超时沿用布；关闭或上下文失效不能落到该默认。
	return RPS_PAPER if result == -1 else result

# 进行一次拼点（猜拳一轮）：返回发起者视角结果（RPS_WIN / RPS_DRAW / RPS_LOSE）
# 结果只在实时日志显示（上一行），不覆盖中间提示句（当前进行）——所有拼点统一行为
func _do_ping_dian_once(challenger: Player, opponent: Player, allowed: Callable = Callable()) -> int:
	if allowed.is_valid() and not allowed.call():
		return RPS_INVALID
	var a = await _rps_choice(challenger, opponent.player_name, allowed)
	if a == RPS_INVALID or (allowed.is_valid() and not allowed.call()):
		return RPS_INVALID
	var b = await _rps_choice(opponent, challenger.player_name, allowed)
	if b == RPS_INVALID or (allowed.is_valid() and not allowed.call()):
		return RPS_INVALID
	var r = _rps_result(a, b)
	# 猜拳常量：石头=0 / 布=1 / 剪刀=2（与按钮映射一致，勿把 names 写成 剪刀/布 顺序）
	var names = ["石头", "布", "剪刀"]
	var r_name = "平局"
	var result_color = Color(0.85, 0.85, 0.85)
	if r == RPS_WIN:
		r_name = "%s 胜" % challenger.player_name
		result_color = Color(0.4, 1, 0.4)
	elif r == RPS_LOSE:
		r_name = "%s 胜" % opponent.player_name
		result_color = Color(1, 0.4, 0.4)
	var result_msg = "【拼点】%s 出【%s】，%s 出【%s】——%s" % [challenger.player_name, names[a], opponent.player_name, names[b], r_name]
	# 实时日志（带色，5 秒）：拼点结果只显示在上一行，不覆盖中间提示句
	_history_event("rps", result_msg, challenger, [opponent], {"challenger": a, "opponent": b, "result": r})
	_update_debug(result_msg, result_color)
	return r

# 进行拼点（平局后继续，直到分出胜负）：返回发起者视角结果（RPS_WIN / RPS_LOSE）
func _do_ping_dian(challenger: Player, opponent: Player, allowed: Callable = Callable()) -> int:
	var r = await _do_ping_dian_once(challenger, opponent, allowed)
	while r == RPS_DRAW:
		_update_debug("平局，继续拼点！")
		r = await _do_ping_dian_once(challenger, opponent, allowed)
	return r

# 已支付费用不回滚；旧阶段/行动者或死去的目标不能继续拼点及其技能伤害。
func _paid_skill_target_allowed(actor: Player, target: Player) -> bool:
	return target != null and target != actor and _has_character_body(target) and target.is_alive() \
		and not _is_kneeling(target) and _can_target_body(actor, target) \
		and _mountain_effect_reaches(_retained_effect_anchor(actor), target)

func _paid_skill_rps_valid(actor: Player, target: Player, revision: int) -> bool:
	return not _game_over and turn_manager.same_effect_context(revision) \
		and turn_manager.current_phase == TurnManager.Phase.PLAY \
		and turn_manager.get_play_actor_idx() >= 0 and turn_manager.get_play_actor_idx() < players.size() \
		and _play_actor() == actor \
		and actor.is_alive() and (target == null or _paid_skill_target_allowed(actor, target))

# ============================
#  【是~啊~】锦囊白嫖（安普提·斯丢皮得）
# ============================

# 使用锦囊牌时询问是否发动【是~啊~】：
# has_hand = 当前是否有手牌可消耗；返回 "skill"（发动，流失体力不消耗手牌）/ "card"（不发动，照常消耗）/ "cancel"（取消，视为没有打出）
func _can_use_yes_ah(p: Player) -> bool:
	return is_instance_valid(p) and p.is_alive() and not _is_kneeling(p) \
		and (p.has_general_skill("安普提·斯丢皮得") or p.has_steve_borrowed_skill("是~啊~")) \
		and _skill_active_for_turn(p, "是~啊~")

func _ask_yes_ah(p: Player, card_name: String, has_hand: bool, preserve_invalid: bool = false, allowed: Callable = Callable()) -> String:
	if allowed.is_valid() and not allowed.call(): return "invalidated"
	# 明确点击了已确定牌时必须使用该原牌，不能改以技能虚拟使用并把原牌留在手中。
	if _pending_determined_card != null:
		return "card"
	if not _can_use_yes_ah(p):
		return "card" if has_hand else "cancel"
	if _yes_ah_override.is_valid():
		return _yes_ah_override.call()
	if not _is_human(p):
		return "card" if has_hand else "cancel"  # AI 暂不发动
	_set_input_player(p)
	return await _show_yes_ah_prompt(card_name, has_hand, preserve_invalid, allowed)

# 主动出牌入口：取消/失效终止本次选择，不能当作“照常付牌”。
func _choose_yes_ah_for_play(p: Player, sub: CardData.CardSubType) -> bool:
	var revision = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	var snapshot = HandSelection.new(p)
	var original_pending = _pending_determined_card
	var valid = func():
		return not _game_over and turn_manager.same_effect_context(revision) and generation == _dying_lifecycle_generation \
			and _has_character_body(p) and p.is_alive() and turn_manager.can_play_card() \
			and _play_actor() == p \
			and original_pending == _pending_determined_card \
			and p.hand == snapshot.hand and p.determined_cards == snapshot.determined
	var has_card = _has_play_card(p, sub)
	var reply = await _ask_yes_ah(p, CardData.get_type_name(sub), has_card, true, valid)
	if not valid.call(): return false
	if reply != "skill" and (reply != "card" or not has_card): return false
	_yes_ah_active = reply == "skill"
	return true

# 玩家0 的【是~啊~】询问弹窗（复用通用选择弹窗）
func _show_yes_ah_prompt(card_name: String, has_hand: bool, preserve_invalid: bool = false, allowed: Callable = Callable()) -> String:
	var idx = await _show_choice_popup("是否发动【是~啊~】？\n（流失 1 点体力，视为使用了一张【%s】，不消耗手牌）" % card_name, ["发动【是~啊~】", "不发动（消耗手牌）" if has_hand else "取消（视为没有打出）"], allowed)
	if preserve_invalid and idx == CHOICE_INVALID:
		return "invalidated"
	if idx == 0:
		return "skill"
	if idx == 1 and has_hand:
		return "card"
	return "cancel"

# 支付【是~啊~】代价：流失 1 点体力（直接减，不算受到伤害）；流失致死先走濒死检查
# 返回 false = 流失后未救回（本次锦囊/响应视为没有打出，调用方应中止）
func _pay_yes_ah_cost(p: Player) -> bool:
	# 兼容旧布尔检查；生产调用者使用显式结果，不能隐藏技术失效。
	return await _resolve_yes_ah_cost(p, false) == 1

func _pay_yes_ah_cost_result(p: Player, allow_final_death: bool = false) -> int:
	if not _can_use_yes_ah(p): return 0
	return await _run_steve_borrowed_effect(p, "是~啊~", _resolve_yes_ah_cost.bind(p, allow_final_death))

func _resolve_yes_ah_cost(p: Player, allow_final_death: bool) -> int:
	if p == null or not p.is_alive() or not _skill_active_for_turn(p, "是~啊~"):
		return 0
	var revision = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	var valid = func(): return p.is_alive() and turn_manager.same_effect_context(revision) \
		and generation == _dying_lifecycle_generation and not _game_over
	var ei_yes = await _check_confirmed_skill_ei(p, "是~啊~", valid)
	if ei_yes == CHOICE_INVALID or not turn_manager.same_effect_context(revision) or generation != _dying_lifecycle_generation:
		return CHOICE_INVALID
	if ei_yes == 1:
		return 0
	p.lose_hp(1)
	_public_result("%s 发动【是~啊~】：流失 1 点体力（%d/%d）" % [p.player_name, p.hp, p.max_hp])
	var breath = await _check_tim_breath(p, "是~啊~")
	var rescue = 0
	if not _game_over and generation == _dying_lifecycle_generation \
			and turn_manager.same_effect_context(revision) and p.is_dying():
		rescue = await _resolve_dying(p, null, "yes_ah")
	if breath == CHOICE_INVALID or rescue == CHOICE_INVALID or generation != _dying_lifecycle_generation \
			or not turn_manager.same_effect_context(revision) or not _has_character_body(p): return CHOICE_INVALID
	# Q20/Q49: explicitly opted-in Nullification/Sacrifice survive final
	# death after payment. Other virtual uses keep their own payment contract.
	return 1 if p.is_alive() or (allow_final_death and p.is_dead()) else 0

# 取得本次使用的锦囊资源，不决定其去向。延时锦囊直接入判定区，不能同时进弃牌堆。
func _take_trick_card(p: Player, sub: CardData.CardSubType) -> CardBase:
	if p.blocks_delayed_trick(sub): return null
	if _yes_ah_active:
		_yes_ah_active = false
		var revision = turn_manager.get_context_revision()
		var generation = _dying_lifecycle_generation
		if await _pay_yes_ah_cost_result(p) != 1:
			return null
		if _game_over or revision != turn_manager.get_context_revision() or generation != _dying_lifecycle_generation:
			return null
		return CardBase.create(sub)
	var card = _take_play_card(p, sub)
	if card == null:
		_update_debug("没有可用的【%s】或任意牌，未支付费用" % CardData.get_type_name(sub))
	return card

# 即时锦囊消耗入口：支付成功才记入弃牌；技能视为使用沿用原有不生成实体弃牌的约定。
func _consume_trick(p: Player, sub: CardData.CardSubType, completion_actions: Array, targets: Array[Player] = []) -> bool:
	var virtual_use := _yes_ah_active
	var card = await _take_trick_card(p, sub)
	if card == null:
		return false
	if not virtual_use:
		deck.discard(card)
	# 支付只成立；调用者须持有本张原事件直到全部结算完成。
	var scope: Array[Player] = _prep_group_scope(p, sub) if sub in GLOBAL_TRICKS else targets
	var action = _record_card_action(p, card, CardActionEvent.Kind.USE, not virtual_use, virtual_use, scope)
	completion_actions.append(action)
	if await _await_hand_awakening(p) == CHOICE_INVALID:
		_abandon_card_actions(completion_actions)
		completion_actions.clear()
		return false
	return true

# ============================
#  【苕】暗置装备（安普提·斯丢皮得）
# ============================

# 点击技能【苕】：未暗置 → 选类型暗置；已暗置 → 明置 / 取消。
func _on_sao_skill_clicked(p: Player) -> void:
	if not _has_sao_skill(p):
		return
	if p != _local_player() or not _is_human(p):
		_update_debug("只能对自己使用【苕】")
		return
	if p.has_hidden_equip():
		var idx: int
		if _sao_menu_override.is_valid():
			idx = _sao_menu_override.call()
		else:
			_set_input_player(p)
			idx = await _show_choice_popup("你已暗置了一件装备\n要做什么？", ["明置装备", "暂不明置"])
		if idx == 0:
			await _do_sao_reveal(p)
		return
	await _do_sao_hide(p, false)

# 暗置：选类型 → 检查槽位与手牌来源 → 支付一张 → 放置暗置资源。
func _do_sao_hide(p: Player, replace: bool) -> void:
	await _run_steve_borrowed_effect(p, "苕", _do_sao_hide_effect.bind(p, replace))

func _do_sao_hide_effect(p: Player, replace: bool) -> void:
	if not _can_use_play_skill(p) or not _has_sao_skill(p):
		return
	# 已裁定放入哪类装备位便不能改为另一类；兼容旧调用参数但不允许替换。
	if replace or p.has_hidden_equip():
		_update_debug("已暗置的装备不能更换类别")
		return
	if p.hand_size() == 0:
		_update_debug("没有手牌，无法暗置装备")
		return
	var hide_context = turn_manager.get_context_revision()
	var hide_generation = _dying_lifecycle_generation
	var hide_reset = p.general_reset_revision
	var paid_deck = deck
	var etype: String
	if _sao_type_override.is_valid():
		var ov = _sao_type_override.call()
		if ov == "cancel":
			return
		etype = ov
	else:
		_set_input_player(p)
		var idx = await _show_choice_popup("选择暗置的装备类型：", ["武器", "防具", "马"])
		if idx < 0:
			return
		etype = ["weapon", "armor", "mount"][idx]
	match etype:
		"weapon":
			if p.equipment.has("weapon") and p.hidden_equip_slot != "weapon":
				_update_debug("武器槽已有装备，无法暗置武器")
				return
		"armor":
			if p.equipment.has("armor") and p.hidden_equip_slot != "armor":
				_update_debug("防具槽已有装备，无法暗置防具")
				return
		"mount":
			if not p.has_free_mount_slot() and p.get_hidden_equip_type() != "mount":
				_update_debug("坐骑槽位已满，无法暗置坐骑")
				return
		_:
			return
	if _game_over or not p.is_alive() or not turn_manager.can_play_card() \
			or _play_actor() != p \
			or turn_manager.get_context_revision() != hide_context or p.has_hidden_equip():
		return
	var ei_sao_hide = await _check_christine_ei(p, "苕")
	if ei_sao_hide != 0 or _game_over or not _has_sao_skill(p) or not turn_manager.can_play_card() \
			or _play_actor() != p \
			or not turn_manager.same_effect_context(hide_context) or p.has_hidden_equip() \
			or hide_generation != _dying_lifecycle_generation or hide_reset != p.general_reset_revision \
			or (etype in ["weapon", "armor"] and p.equipment.has(etype)) \
			or (etype == "mount" and not p.has_free_mount_slot()):
		return
	var source: CardBase = null
	var blank_index = p.hand.find(null)
	if blank_index >= 0:
		p.take_hand_card_at(blank_index)
		source = CardBase.create(CardData.CardSubType.HIDDEN_EQUIPMENT)
	else:
		var matching: Array[CardBase] = []
		for card in p.hand + p.determined_cards:
			if card != null and CardData.get_equipment_slot_type(card.sub_type) == etype:
				matching.append(card)
		# 多张不同具体牌需要选原牌；当前入口没有选择窗口，不代玩家决定。
		if matching.size() != 1:
			_update_debug("没有唯一可选择的该类具体装备牌，未暗置")
			return
		source = matching[0]
		p.remove_from_hand(source)
		source.hidden_original_sub_type = source.sub_type
		source.sub_type = CardData.CardSubType.HIDDEN_EQUIPMENT
		source.card_name = CardData.get_type_name(CardData.CardSubType.HIDDEN_EQUIPMENT)
		source.description = ""
	source.hidden_category = etype
	var slot: String
	var type_name: String
	match etype:
		"weapon":
			slot = "weapon"
			type_name = "武器"
		"armor":
			slot = "armor"
			type_name = "防具"
		_:
			slot = p.get_free_mount_slot()
			type_name = "坐骑"
	var learned = await _learn_steve_skill(p, "苕")
	if learned == CHOICE_INVALID:
		paid_deck.discard(source)
		_sync_all_ui()
		return
	var breath = await _check_tim_breath(p, "苕")
	if breath == CHOICE_INVALID or hide_generation != _dying_lifecycle_generation \
			or not turn_manager.same_effect_context(hide_context) or not _can_use_play_skill(p) \
			or hide_reset != p.general_reset_revision or p.has_hidden_equip():
		paid_deck.discard(source)
		_sync_all_ui()
		return
	# Q20/Q21: fixed slots replace the intervening equipment. A mount uses
	# a free slot if possible, otherwise it replaces the mount just fitted.
	if etype == "mount" and p.has_free_mount_slot():
		slot = p.get_free_mount_slot()
	if p.equipment.has(slot):
		var displaced = p.remove_equipment(slot)
		if displaced != null: deck.discard(displaced)
	if not p.equip_hidden_card_to_slot(slot, source):
		paid_deck.discard(source)
		_sync_all_ui()
		return
	var action = _record_card_action(p, source, CardActionEvent.Kind.USE, true, false)
	_discard_exhausted_hidden_category(etype)
	if p.get_hidden_equipment_card(slot) == source:
		_public_result("%s 发动【苕】：暗置了一件%s——你装备了一件装备" % [p.player_name, type_name])
		# UB-Q20: the paid original enters its slot before the mandatory declaration.
		if p.steve_learning_enabled and (p.steve_learned_skill != "苕" or p.is_steve_study_suspended()):
			var valid_declaration = func():
				return not _game_over and hide_generation == _dying_lifecycle_generation \
					and turn_manager.same_effect_context(hide_context) and _has_character_body(p) \
					and p.is_alive() and p.general_reset_revision == hide_reset
			await _declare_hidden_slots_after_sao_loss(p, valid_declaration)
	_complete_card_actions([action])
	_sync_all_ui()
	_refresh_detail_popup()

# 明置：选择具体装备（未被装备过的武器/防具；马全部可选）
func _do_sao_reveal(p: Player) -> int:
	return await _run_steve_borrowed_effect(p, "苕", _do_sao_reveal_effect.bind(p))

func _do_sao_reveal_effect(p: Player) -> int:
	if not _has_sao_skill(p) or not p.has_hidden_equip():
		return 0
	var reveal_context = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	var hidden_slots: Array[String] = []
	for slot in Player.EQUIP_SLOTS:
		if p.get_hidden_equipment_card(slot) != null:
			hidden_slots.append(slot)
	if hidden_slots.is_empty():
		return 0
	var hidden_sources: Array[CardBase] = []
	for slot in hidden_slots:
		hidden_sources.append(p.get_hidden_equipment_card(slot))
	var valid = func():
		return not _game_over and generation == _dying_lifecycle_generation \
			and turn_manager.same_effect_context(reveal_context) and _has_character_body(p) and _has_sao_skill(p) \
			and hidden_slots.all(func(slot): return p.get_hidden_equipment_card(slot) == hidden_sources[hidden_slots.find(slot)])
	var reveal_slot = hidden_slots[0]
	var selected_index: int = 0
	if hidden_slots.size() > 1:
		var selected: int = -1
		if _sao_reveal_slot_override.is_valid():
			selected = _sao_reveal_slot_override.call(hidden_slots.duplicate())
		elif _is_human(p):
			var labels: Array = []
			for slot in hidden_slots:
				labels.append("武器位" if slot == "weapon" else ("防具位" if slot == "armor" else "坐骑位%s" % slot.trim_prefix("mount_")))
			_set_input_player(p)
			selected = await _show_choice_popup("选择要明置的暗置装备槽位：", labels, valid)
		if selected == CHOICE_INVALID or not valid.call(): return CHOICE_INVALID
		if selected < 0 or selected >= hidden_slots.size():
			return 0
		selected_index = selected
		reveal_slot = hidden_slots[selected]
	var source = p.get_hidden_equipment_card(reveal_slot)
	if source == null or source != hidden_sources[selected_index]:
		return CHOICE_INVALID
	if not valid.call(): return CHOICE_INVALID
	var options = _hidden_declaration_options(source)
	if options.is_empty():
		_show_toast("该类型的所有装备都已被打出过，无法明置")
		return 0
	var chosen: int = -1
	if _sao_reveal_sub_override.is_valid():
		chosen = _sao_reveal_sub_override.call()
		if chosen == CHOICE_INVALID or not valid.call(): return CHOICE_INVALID
		if chosen < 0:
			return 0
		if not options.has(chosen):
			return CHOICE_INVALID
	else:
		if not _is_human(p):
			return 0
		var texts: Array = []
		for sub in options:
			texts.append(CardData.get_type_name(sub))
		_set_input_player(p)
		var idx = await _show_sao_reveal_picker(texts, valid)
		if idx == CHOICE_INVALID or not valid.call(): return CHOICE_INVALID
		if idx < 0:
			return 0
		if idx >= options.size(): return CHOICE_INVALID
		chosen = options[idx]
	if not valid.call(): return CHOICE_INVALID
	var ei_sao_rev = await _check_christine_ei(p, "苕")
	if ei_sao_rev == CHOICE_INVALID or not valid.call(): return CHOICE_INVALID
	if ei_sao_rev == 1: return 0
	if await _learn_steve_skill(p, "苕") == CHOICE_INVALID or not valid.call(): return CHOICE_INVALID
	if await _check_tim_breath(p, "苕") == CHOICE_INVALID or not valid.call(): return CHOICE_INVALID
	var revealed = _reveal_hidden_slot_as(p, reveal_slot, source, chosen)
	if not revealed: return CHOICE_INVALID
	return 1

func _declare_hidden_slots_after_sao_loss(p: Player, allowed: Callable) -> int:
	while allowed.call() and p.has_hidden_equip():
		var slots: Array[String] = []
		for slot in Player.EQUIP_SLOTS:
			if p.get_hidden_equipment_card(slot) != null:
				slots.append(slot)
		if slots.is_empty(): break
		var slot = slots[0]
		if _is_human(p):
			_set_input_player(p)
			if slots.size() > 1:
				var labels = slots.map(func(key): return "武器位" if key == "weapon" else ("防具位" if key == "armor" else "坐骑位%s" % key.trim_prefix("mount_")))
				var pick = await _show_sao_reveal_picker(labels, allowed, "失去【苕】：请选择要声明的装备槽位")
				if pick == CHOICE_INVALID or not allowed.call(): return CHOICE_INVALID
				if pick >= 0: slot = slots[pick]
		var source = p.get_hidden_equipment_card(slot)
		if source == null: return CHOICE_INVALID
		var options = _hidden_declaration_options(source)
		if options.is_empty():
			_discard_exhausted_hidden_category(source.hidden_category)
			if p.get_hidden_equipment_card(slot) == source: return CHOICE_INVALID
			continue
		var current = func(): return allowed.call() and p.get_hidden_equipment_card(slot) == source \
			and _hidden_declaration_options(source) == options
		var chosen := -1
		if _is_human(p):
			var names = options.map(func(sub): return CardData.get_type_name(sub))
			_set_input_player(p)
			var pick = await _show_sao_reveal_picker(names, current, "失去【苕】：请选择装备的具体名称")
			if pick == CHOICE_INVALID or not current.call(): return CHOICE_INVALID
			if pick >= 0: chosen = options[pick]
		if chosen < 0: chosen = _default_stolen_hidden_sub(source, options)
		if not current.call() or not _reveal_hidden_slot_as(p, slot, source, chosen): return CHOICE_INVALID
	return 0 if allowed.call() else CHOICE_INVALID

# 执行明置：占位变为具体装备（武器/防具进唯一性占用；坐骑按类型计数）
func _reveal_hidden_as(p: Player, sub: CardData.CardSubType) -> bool:
	var slot = p.hidden_equip_slot
	var source = p.hidden_equip_card
	return _reveal_hidden_slot_as(p, slot, source, sub)

func _reveal_hidden_slot_as(p: Player, slot: String, source: CardBase,
		sub: CardData.CardSubType) -> bool:
	if slot == "" or source == null:
		return false
	if p.get_hidden_equipment_card(slot) != source:
		return false
	var slot_type = "mount" if Player.MOUNT_SLOTS.has(slot) else slot
	if CardData.get_equipment_slot_type(sub) != slot_type \
			or source.hidden_category != slot_type \
			or source.sub_type != CardData.CardSubType.HIDDEN_EQUIPMENT \
			or (source.hidden_original_sub_type >= 0 and source.hidden_original_sub_type != sub):
		return false
	if slot_type != "mount" and not _can_declare_hidden_name(source, sub):
		return false
	p.remove_equipment(slot)
	source.sub_type = sub
	source.card_name = CardData.get_type_name(sub)
	source.description = CardData.CARD_DESCRIPTIONS.get(sub, "")
	if not p.equip_card_to_slot(slot, source):
		source.sub_type = CardData.CardSubType.HIDDEN_EQUIPMENT
		source.card_name = CardData.get_type_name(source.sub_type)
		source.description = ""
		p.equip_hidden_card_to_slot(slot, source)
		return false
	source.hidden_category = ""
	source.hidden_original_sub_type = -1
	if sub != CardData.CardSubType.MOUNT_PLUS and sub != CardData.CardSubType.MOUNT_MINUS \
			and sub != CardData.CardSubType.MULE_PLUS and sub != CardData.CardSubType.MULE_MINUS:
		_claim_equipment_name(sub, source)
	_public_result("%s 明置了暗置装备：装备了【%s】" % [p.player_name, CardData.get_type_name(sub)])
	_sync_all_ui()
	_refresh_detail_popup()
	return true

# C-S1～3：抢先只适用于其他角色尚未成功声明的唯一武器/防具。
# true 表示原装备动作应停止（已被抢先，或等待后动作失效）；从未先收取手牌。
func _has_sao_skill(p: Player) -> bool:
	return p.is_alive() and (p.has_general_skill("安普提·斯丢皮得") or p.has_steve_borrowed_skill("苕")) \
		and _skill_active_for_turn(p, "苕")

func _try_sao_preempt(equipper: Player, sub: CardData.CardSubType, type_key: String, independent: Callable = Callable()) -> bool:
	if not ["weapon", "armor"].has(type_key) or equipment_pool.is_claimed(sub):
		return false
	var revision = turn_manager.get_context_revision()
	var snapshot = HandSelection.new(equipper)
	var pending = _pending_determined_card
	var old_equipment = _equipment_resource_for_pick(equipper, type_key)
	var equip_allowed = func():
		if independent.is_valid(): return independent.call() and HandPayment.has_card(equipper, sub)
		return turn_manager.can_play_card() and _play_actor() == equipper \
			and _pending_determined_card == pending and _has_play_card(equipper, sub)
	var action_valid = func():
		return not _game_over and _has_character_body(equipper) and equipper.is_alive() and not _is_kneeling(equipper) \
			and equip_allowed.call() \
			and turn_manager.get_context_revision() == revision \
			and equipper.hand == snapshot.hand and equipper.determined_cards == snapshot.determined \
			and _equipment_resource_for_pick(equipper, type_key) == old_equipment
	if not action_valid.call():
		return true
	# UB-Q19: players are kept in fixed seat order. Learning needs an actual
	# activation, so a Steve who lacks Sao cannot cut ahead of the native user.
	for owner in players:
		if owner == equipper or not _has_sao_skill(owner):
			continue
		var original = owner.get_hidden_equipment_card(type_key)
		if original == null or not _hidden_declaration_options(original).has(sub):
			continue
		var owner_valid = func():
			return players.has(owner) and _has_sao_skill(owner) \
				and owner.get_hidden_equipment_card(type_key) == original \
				and not equipment_pool.is_claimed(sub) and _hidden_declaration_options(original).has(sub)
		var choice_valid = func(): return action_valid.call() and owner_valid.call()
		var accepted = 0
		if _sao_reveal_override.is_valid():
			var reply = await _sao_reveal_override.call()
			accepted = CHOICE_INVALID if typeof(reply) == TYPE_INT and reply == CHOICE_INVALID else (1 if reply else 0)
		elif _is_human(owner):
			_set_input_player(owner)
			accepted = await _show_sao_preempt_prompt(equipper, sub, "武器" if type_key == "weapon" else "防具", choice_valid)
		# AI 暂保守不发动；D决策可接此入口，不能把角色是否可抢先硬编码为座位0。
		if not action_valid.call():
			return true
		# 原暗置/技能已不存在时不能抢先，原装备动作仍合法则继续；技术关闭不是主动拒绝。
		if not owner_valid.call():
			continue
		if accepted == CHOICE_INVALID: return true
		if accepted == 0:
			continue
		if _reveal_hidden_slot_as(owner, type_key, original, sub):
			_public_result("%s 抢先明置【%s】，%s 本次未装备，手牌未消耗" % [owner.player_name, CardData.get_type_name(sub), equipper.player_name])
			await _learn_steve_skill(owner, "苕")
			return true
	return false

# 抢先明置确认弹窗（玩家0）
func _show_sao_preempt_prompt(equipper: Player, sub: CardData.CardSubType, type_name: String, allowed: Callable = Callable()) -> int:
	var idx = await _show_choice_popup("%s 声明将装备【%s】\n你是否将暗置%s明置为【%s】并阻止本次装备？" % [equipper.player_name, CardData.get_type_name(sub), type_name, CardData.get_type_name(sub)], ["明置并阻止", "不阻止"], allowed)
	if idx == CHOICE_INVALID: return CHOICE_INVALID
	return 1 if idx == 0 else 0

# 【苕】明置时机：任意玩家行动后询问是否明置（同一个行动窗口内最多一次）
func _maybe_ask_reveal() -> int:
	if _game_over:
		return 0
	if not _pending_steve_prep_learners.is_empty():
		if await _flush_steve_prep_learners() == CHOICE_INVALID:
			return CHOICE_INVALID
	if not _pending_tim_farming_gains.is_empty():
		if await _flush_tim_farming_gains() == CHOICE_INVALID:
			return CHOICE_INVALID
	if not _reveal_ask_pending:
		return 0
	_reveal_ask_pending = false
	var result := 0
	for owner in players:
		if not _is_human(owner) or not _has_sao_skill(owner) or not owner.has_hidden_equip():
			continue
		var revealed = await _offer_sao_reveal_after_action(owner)
		if revealed == CHOICE_INVALID: return CHOICE_INVALID
		if revealed == 1: result = 1
	return result

func _offer_sao_reveal_after_action(owner: Player) -> int:
	_sao_opportunity_generation += 1
	var generation = _sao_opportunity_generation
	var lifecycle_generation = _dying_lifecycle_generation
	var revision = turn_manager.get_context_revision()
	var originals: Dictionary = {}
	for slot in Player.EQUIP_SLOTS:
		var original = owner.get_hidden_equipment_card(slot)
		if original != null: originals[slot] = original
	var valid = func():
		return not _game_over and players.has(owner) and owner.is_alive() \
			and lifecycle_generation == _dying_lifecycle_generation \
			and _has_sao_skill(owner) and generation == _sao_opportunity_generation \
			and revision == turn_manager.get_context_revision() \
			and originals.keys().all(func(slot): return owner.get_hidden_equipment_card(slot) == originals[slot])
	var accepted = 0
	if _sao_reveal_override.is_valid():
		var reply = await _sao_reveal_override.call()
		accepted = CHOICE_INVALID if typeof(reply) == TYPE_INT and reply == CHOICE_INVALID else (1 if reply else 0)
	else:
		_set_input_player(owner)
		accepted = await _show_reveal_opportunity_prompt(owner, valid)
	if accepted == CHOICE_INVALID or not valid.call(): return CHOICE_INVALID
	if accepted == 1: return await _do_sao_reveal(owner)
	return 0

# 明置时机确认弹窗（玩家0）
func _show_reveal_opportunity_prompt(owner: Player, allowed: Callable = Callable()) -> int:
	var idx = await _show_choice_popup("你暗置了一件装备\n是否现在明置？", ["明置", "暂不明置"], allowed)
	if idx == CHOICE_INVALID: return CHOICE_INVALID
	return 1 if idx == 0 else 0

# ============================
#  通用弹窗（按钮选择）
# ============================

# 维护局部等待与计时归属；结束旧窗口不会停止后来窗口的倒计时。
func _wait_choice_prompt(overlay: Control, answer: ChoicePromptAnswer, allowed: Callable = Callable(), timed: bool = true, initial_step: float = STEP_SECONDS, remaining_out: Array = []) -> int:
	if overlay.get_parent() == null:
		$UI.add_child(overlay)
	var lifecycle_generation = _dying_lifecycle_generation
	var actor: Player = _local_player()
	var actor_ref = weakref(actor)
	var window_ref = weakref(overlay)
	var revision = turn_manager.get_context_revision()
	answer.allowed = func():
		var current_actor = actor_ref.get_ref()
		var current_window = window_ref.get_ref()
		return not _game_over and current_actor != null and players.has(current_actor) \
			and lifecycle_generation == _dying_lifecycle_generation \
			and players[current_actor.seat_index] == current_actor and not current_actor.is_dead() \
			and revision == turn_manager.get_context_revision() \
			and current_window != null and not current_window.is_queued_for_deletion() \
			and (not allowed.is_valid() or allowed.call())
	var stop = func(_winner): answer.submit(CHOICE_INVALID)
	# tree_exiting内不能立即恢复调用者，否则其下一窗口会在父节点忙时add_child。
	var close = func(): answer.submit.call_deferred(CHOICE_INVALID)
	var watch = func():
		if not answer.paused and answer.allowed.is_valid() and not answer.allowed.call():
			answer.submit(CHOICE_INVALID)
	var tree = get_tree()
	game_over.connect(stop)
	tree.process_frame.connect(watch)
	overlay.tree_exiting.connect(close)
	if not _choice_prompt_stack.is_empty():
		var previous = _choice_prompt_stack.back()
		if previous.generation == _countdown_generation:
			previous.step = _step_remaining
	var pending = {"overlay": overlay, "answer": answer, "who": actor.player_name, "seat": actor.seat_index,
		"step": maxf(0.0, initial_step), "generation": -1, "timed": timed}
	_choice_prompt_stack.append(pending)
	if is_instance_valid(_jack_gang_btn) and actor != null and actor.has_jack_gang() and _can_start_jack_gang(actor): _jack_gang_btn.move_to_front()
	_start_choice_countdown(pending)
	var result: int = await answer.answered
	# 在清理/恢复嵌套窗口前保存本窗口剩余预算；不重置全局备用时间。
	if not remaining_out.is_empty():
		remaining_out[0] = maxf(0.0, _step_remaining if pending.generation == _countdown_generation else float(pending.step))
	game_over.disconnect(stop)
	tree.process_frame.disconnect(watch)
	if is_instance_valid(overlay):
		overlay.tree_exiting.disconnect(close)
		if not overlay.is_queued_for_deletion():
			overlay.queue_free()
	_choice_prompt_stack.erase(pending)
	if lan_enabled:
		_restore_input_owner()
	if pending.generation == _countdown_generation:
		if not _game_over and not _choice_prompt_stack.is_empty():
			_start_choice_countdown(_choice_prompt_stack.back())
		else:
			_stop_countdown()
	return result

func _start_choice_countdown(pending: Dictionary):
	if pending.answer.paused:
		_halt_countdown()
		return
	_select_time_bank(int(pending.get("seat", 0)))
	# 超时是有效取消；先答复后由等待者销毁窗口，避免误判为外部关闭。
	_halt_countdown()
	_set_status_line("等待 %s 响应" % pending.who)
	pending.generation = _countdown_generation
	if not pending.timed:
		return
	_step_remaining = pending.step
	_countdown_active = true
	var generation = _countdown_generation
	pending.generation = generation
	_countdown_on_timeout = func():
		if generation == _countdown_generation:
			pending.answer.submit(-1)
	_update_countdown_label()

func _pause_choice_for_jack_gang() -> Dictionary:
	if _game_over or _choice_prompt_stack.is_empty(): return {}
	var pending = _choice_prompt_stack.back()
	var answer: ChoicePromptAnswer = pending.answer
	if answer.settled or answer.paused or not answer.allowed.call(): return {}
	if pending.generation == _countdown_generation:
		pending.step = _step_remaining
	answer.paused = true
	pending.overlay.hide()
	_halt_countdown()
	return pending

func _resume_choice_after_jack_gang(pending: Dictionary) -> void:
	if pending.is_empty() or _choice_prompt_stack.is_empty() \
			or not is_same(_choice_prompt_stack.back(), pending):
		return
	var answer: ChoicePromptAnswer = pending.answer
	if not answer.paused or answer.settled: return
	answer.paused = false
	if not answer.allowed.call():
		answer.submit(CHOICE_INVALID)
		return
	if pending.overlay.has_meta("refresh_dodge"): pending.overlay.get_meta("refresh_dodge").call()
	pending.overlay.show()
	_restore_input_owner()
	_start_choice_countdown(pending)

func _can_jack_gang_rescue(jack: Player) -> bool:
	if not _can_offer_jack_gang_rescue(jack) or _choice_prompt_stack.is_empty(): return false
	var context = _dying_contexts.get(jack)
	var pending = _choice_prompt_stack.back()
	if pending.answer.settled or pending.answer.paused or not pending.answer.allowed.call(): return false
	return (pending.overlay.has_meta("rescue_target") and pending.overlay.get_meta("rescue_target") == jack) \
		or (pending.seat == jack.seat_index and not _jack_gang_frames.is_empty() \
			and _jack_gang_frames.back().get("rescue_context") == context)

func _can_offer_jack_gang_rescue(jack: Player) -> bool:
	if _game_over or yudaxi.is_active() or not _has_character_body(jack) \
			or not jack.has_jack_gang() or not _skill_active_for_turn(jack, "杠") \
			or _is_kneeling(jack) or jack.jack_prestige < 4 or not jack.is_dying() \
			or _jack_gang_frames.any(func(f): return f.get("checking_ei", false) and f.get("actor") == jack):
		return false
	var context = _dying_contexts.get(jack)
	return context != null and context.stage == DyingContext.Stage.RESCUE

func _can_start_jack_gang(jack: Player) -> bool:
	if _game_over or yudaxi.is_active() or not _has_character_body(jack) \
			or not jack.has_jack_gang() or not _skill_active_for_turn(jack, "杠") \
			or _is_kneeling(jack) or jack.jack_prestige < 4 \
			or _jack_gang_frames.any(func(f): return f.get("checking_ei", false) and f.get("actor") == jack):
		return false
	if jack.is_dying(): return _can_jack_gang_rescue(jack)
	if _choice_prompt_stack.is_empty(): return jack.is_alive() and _can_pause_idle_play_for_gang()
	var pending = _choice_prompt_stack.back()
	return jack.is_alive() and not pending.answer.settled and not pending.answer.paused and pending.answer.allowed.call()

func _can_pause_idle_play_for_gang() -> bool:
	var choosing_target = _is_targeting or _is_multi_targeting or _is_iron_chain_targeting
	if not _jack_gang_frames.is_empty() or not _countdown_active or (not _end_play_btn.visible and not choosing_target) \
			or not _can_use_play_skill(_play_actor()) or not _is_human(_play_actor()) \
			or _play_skill_execution_busy() or (_cancel_target_btn.visible and not choosing_target) or _detail_popup_root.visible:
		return false
	var selector = _active_play_selector()
	return selector == null or not selector._confirm_pending

func _active_play_selector() -> CardSelector:
	for child in $UI.get_children():
		if child is CardSelector and child.visible and not child.is_queued_for_deletion(): return child
	return null

func _begin_jack_gang(jack: Player) -> Dictionary:
	if not _can_start_jack_gang(jack): return {}
	var rescue = _can_jack_gang_rescue(jack)
	var pending = {}
	var idle_actor: Player = null
	var idle_step := 0.0
	var idle_buttons: Dictionary = {}
	var idle_selector: CardSelector = null
	var idle_hand: HandSelection = null
	if _choice_prompt_stack.is_empty():
		idle_actor = _play_actor()
		idle_step = _step_remaining
		idle_selector = _active_play_selector()
		if idle_selector != null:
			idle_hand = HandSelection.new(idle_actor)
			idle_selector.hide()
		_halt_countdown()
		for button in [_play_btn, _end_play_btn, _cancel_target_btn, _confirm_target_btn]:
			idle_buttons[button] = button.visible
			button.hide()
	else:
		pending = _pause_choice_for_jack_gang()
		if pending.is_empty(): return {}
	var frame = {"pending": pending, "revision": turn_manager.get_context_revision(),
		"generation": _dying_lifecycle_generation, "general_reset": jack.general_reset_revision,
		"idle_actor": idle_actor, "idle_step": idle_step, "idle_buttons": idle_buttons,
		"idle_selector": idle_selector, "idle_hand": idle_hand, "target_generation": _card_target_generation,
		"actor": jack, "checking_ei": true}
	if rescue:
		frame.rescue_context = _dying_contexts[jack]
	_jack_gang_frames.append(frame)
	var ei_valid = func():
		return not _game_over and not _jack_gang_frames.is_empty() \
			and is_same(_jack_gang_frames.back(), frame) \
			and turn_manager.same_effect_context(frame.revision) \
			and _dying_lifecycle_generation == frame.generation and _has_character_body(jack) \
			and jack.has_jack_gang() and _skill_active_for_turn(jack, "杠") \
			and not _is_kneeling(jack) and jack.jack_prestige >= 4 \
			and (jack.is_alive() or (rescue and jack.is_dying())) \
			and jack.general_reset_revision == frame.general_reset
	var ei_gang = await _check_confirmed_skill_ei(jack, "杠", ei_valid)
	frame.checking_ei = false
	if ei_gang != 0 or _game_over or _jack_gang_frames.is_empty() \
			or not is_same(_jack_gang_frames.back(), frame) \
			or not turn_manager.same_effect_context(frame.revision) \
			or _dying_lifecycle_generation != frame.generation or not _has_character_body(jack) \
			or not jack.has_jack_gang() or not _skill_active_for_turn(jack, "杠") \
			or _is_kneeling(jack) or jack.jack_prestige < 4 \
			or (not jack.is_alive() and (not rescue or not jack.is_dying())) \
			or jack.general_reset_revision != frame.general_reset:
		_finish_jack_gang(frame)
		return {}
	if rescue:
		frame.rescue_context.jack_gang_rescue_serial += 1
	var reaction = await _draw_for_jack_gang(jack, rescue)
	if reaction == CHOICE_INVALID or _game_over or _jack_gang_frames.is_empty() \
			or not is_same(_jack_gang_frames.back(), frame) \
			or not turn_manager.same_effect_context(frame.revision) \
			or _dying_lifecycle_generation != frame.generation or not _has_character_body(jack) \
			or (not jack.is_alive() and (not rescue or not jack.is_dying())) \
			or jack.general_reset_revision != frame.general_reset:
		_finish_jack_gang(frame)
		return {}
	var lose_gang = func(t: Player) -> int:
		if t.jack_prestige < 4 or not t.is_alive() or _is_kneeling(t): return 0
		return 0 if await _draw_for_jack_gang(t, false) == CHOICE_INVALID else 1
	if await _check_tim_breath(jack, "杠", [], lose_gang) == CHOICE_INVALID or _game_over or _jack_gang_frames.is_empty() or not is_same(_jack_gang_frames.back(), frame):
		_finish_jack_gang(frame)
		return {}
	return frame

func _draw_for_jack_gang(jack: Player, rescue: bool) -> int:
	jack.jack_prestige -= 4
	jack.jack_gang_serial += 1
	_public_result("%s 发动【杠】，支付 4 个威望" % jack.player_name)
	var batch = _draw_blank_cards(jack, 1, ExtraDrawBatch.Context.EXTRA, false, rescue)
	_sync_all_ui()
	return await _resolve_corruption_batch(batch)

func _finish_jack_gang(frame: Dictionary) -> void:
	if _jack_gang_frames.is_empty() or not is_same(_jack_gang_frames.back(), frame): return
	_jack_gang_frames.pop_back()
	if frame.idle_actor != null:
		var selector: CardSelector = frame.idle_selector if is_instance_valid(frame.idle_selector) else null
		if _game_over or frame.generation != _dying_lifecycle_generation \
				or not turn_manager.same_effect_context(frame.revision) or frame.idle_actor != _play_actor():
			if selector != null: selector.queue_free()
			return
		if not frame.idle_actor.is_alive():
			if selector != null: selector.queue_free()
			end_play_phase()
			return
		_restore_play_skill_buttons()
		if frame.target_generation == _card_target_generation:
			for button in frame.idle_buttons: button.visible = frame.idle_buttons[button]
		if selector != null and not selector.is_queued_for_deletion():
			var selection: HandSelection = frame.idle_hand
			if not frame.idle_actor.philipp_sealed and frame.idle_actor.hand == selection.hand \
					and frame.idle_actor.determined_cards == selection.determined:
				selector.show()
			else:
				selector.queue_free()
		_start_play_countdown(frame.idle_step)
		_sync_all_ui()
		return
	_resume_choice_after_jack_gang(frame.pending)

func _jack_gang_frame_current(jack: Player, frame: Dictionary) -> bool:
	return not _game_over and not _jack_gang_frames.is_empty() \
		and is_same(_jack_gang_frames.back(), frame) and turn_manager.same_effect_context(frame.revision) \
		and frame.generation == _dying_lifecycle_generation and _has_character_body(jack) \
		and jack.has_jack_gang() and not _is_kneeling(jack) and jack.general_reset_revision == frame.general_reset

const JACK_GANG_DELAYED_TRICKS = [CardData.CardSubType.INDULGENCE, CardData.CardSubType.SUPPLY_SHORTAGE,
	CardData.CardSubType.BURNING_CAMP, CardData.CardSubType.LIGHTNING]

func _jack_gang_choices(jack: Player) -> Array[Dictionary]:
	var choices: Array[Dictionary] = []
	if jack.hp < jack.max_hp and HandPayment.has_card(jack, CardData.CardSubType.PEACH):
		choices.append({"sub": CardData.CardSubType.PEACH, "target": jack})
	if HandPayment.has_card(jack, CardData.CardSubType.WINE):
		choices.append({"sub": CardData.CardSubType.WINE, "target": jack})
	var targets = _get_strike_targets(jack)
	for sub in [CardData.CardSubType.STRIKE, CardData.CardSubType.FIRE_STRIKE, CardData.CardSubType.THUNDER_STRIKE]:
		if HandPayment.has_card(jack, sub):
			for target in targets:
				choices.append({"sub": sub, "target": target})
	for sub in JACK_GANG_DELAYED_TRICKS:
		if not HandPayment.has_card(jack, sub) or jack.blocks_delayed_trick(sub): continue
		if sub == CardData.CardSubType.LIGHTNING:
			if not _has_delayed_card(jack, sub): choices.append({"sub": sub, "target": jack})
		else:
			for target in get_trick_targets(jack, sub):
				choices.append({"sub": sub, "target": target})
	for sub in TARGET_TRICKS:
		if sub in JACK_GANG_DELAYED_TRICKS or not HandPayment.has_card(jack, sub): continue
		for target in get_trick_targets(jack, sub):
			choices.append({"sub": sub, "target": target})
	for sub in GLOBAL_TRICKS:
		if HandPayment.has_card(jack, sub): choices.append({"sub": sub, "target": null})
	for sub in CardData.get_playable_sub_types():
		var slot = CardData.get_equipment_slot_type(sub)
		if slot.is_empty() or not HandPayment.has_card(jack, sub): continue
		if slot != "mount" and (jack.equipment.get(slot, -1) == sub or not _can_play_equipment_instance(jack, sub, false)):
			continue
		choices.append({"sub": sub, "target": null})
	return choices

func _perform_jack_gang(jack: Player) -> void:
	var gang_actions: Array = []
	var was_dying := is_instance_valid(jack) and jack.is_dying()
	var on_completed := func(ev: CardActionEvent):
		if ev != null and ev.settlement_completed and not ev.is_virtual:
			gang_actions.append(ev)
	card_action_completed.connect(on_completed)
	await _run_steve_borrowed_effect(jack, "杠", _perform_jack_gang_effect.bind(jack))
	if card_action_completed.is_connected(on_completed):
		card_action_completed.disconnect(on_completed)
	if not was_dying and not gang_actions.is_empty() and not _steve_review_in_progress:
		var play_actor = _play_actor()
		if is_instance_valid(play_actor) and play_actor.has_steve_learning() and _can_use_play_skill(play_actor):
			await _maybe_steve_review_play_card(play_actor, gang_actions.back())

func _perform_jack_gang_effect(jack: Player) -> void:
	if not _can_start_jack_gang(jack): return
	if jack.is_dying():
		await _perform_jack_gang_rescue_effect(jack)
		return
	var frame = await _begin_jack_gang(jack)
	if frame.is_empty(): return
	var current = func(): return _jack_gang_frame_current(jack, frame) and jack.is_alive()
	var choices = _jack_gang_choices(jack)
	if current.call() and not choices.is_empty():
		_set_input_player(jack)
		var labels = choices.map(func(option):
			var label = "使用【%s】" % CardData.get_type_name(option.sub)
			return label if option.target == null else "对%s%s" % [option.target.player_name, label])
		var remaining = [STEP_SECONDS]
		var index = await _show_choice_popup("【杠】使用一张主动牌，或保留摸到的牌", labels, current, true, STEP_SECONDS, remaining, true)
		if index >= 0 and current.call() and _jack_gang_choices(jack).has(choices[index]):
			var option = choices[index]
			if option.sub in [CardData.CardSubType.PEACH, CardData.CardSubType.WINE]:
				await _pay_jack_gang_self_card(jack, option.sub, current)
			elif option.sub in JACK_GANG_DELAYED_TRICKS:
				await _pay_jack_gang_delayed_trick(jack, option.target, option.sub, current)
			elif option.sub in TARGET_TRICKS or option.sub in GLOBAL_TRICKS:
				await _pay_jack_gang_trick(jack, option.target, option.sub, current, remaining[0])
			elif not CardData.get_equipment_slot_type(option.sub).is_empty():
				await _pay_jack_gang_equipment(jack, option.sub, current, remaining[0])
			else:
				await _pay_jack_gang_strike(jack, option.target, option.sub, current, remaining[0])
	_finish_jack_gang(frame)

func _pay_jack_gang_equipment(jack: Player, sub: int, current: Callable, remaining: float) -> void:
	var kind = CardData.get_equipment_slot_type(sub)
	var slot: String = kind
	var equipped: Dictionary = jack.equipment.duplicate()
	var original: Dictionary = {}
	for occupied in equipped: original[occupied] = _equipment_resource_for_pick(jack, occupied)
	if kind != "mount":
		if await _try_sao_preempt(jack, sub, slot, current): return
		if not _can_play_equipment_instance(jack, sub, false): return
		if equipped.has(slot) and equipped[slot] != CardData.CardSubType.HIDDEN_EQUIPMENT:
			_set_input_player(jack)
			var label = "用【%s】替换【%s】" % [CardData.get_type_name(sub), CardData.get_type_name(equipped[slot])]
			if await _show_choice_popup("【杠】确认替换装备", [label], current, true, remaining) != 0: return
	else:
		slot = jack.get_free_mount_slot()
		if slot.is_empty():
			var slots = jack.get_mount_slots()
			var labels = slots.map(func(occupied): return "%s：【%s】" % [
				Player.EQUIP_SLOT_NAMES[occupied], CardData.get_type_name(equipped[occupied])])
			_set_input_player(jack)
			var pick = await _show_choice_popup("【杠】选择替换的坐骑", labels, current, true, remaining)
			if pick < 0: return
			slot = slots[pick]
	var old_sub: int = equipped.get(slot, -1)
	var old_card: CardBase = original.get(slot)
	if not current.call() or jack.equipment.get(slot, -1) != old_sub \
			or _equipment_resource_for_pick(jack, slot) != old_card \
			or (kind != "mount" and not _can_play_equipment_instance(jack, sub, false)):
		return
	if await _pay_and_place_equipment(jack, slot, sub, old_sub, old_card, false):
		_public_result("%s 装备了【%s】" % [jack.player_name, CardData.get_type_name(sub)])
		_sync_all_ui()

func _pay_jack_gang_trick(jack: Player, target: Player, sub: int, current: Callable, remaining: float) -> void:
	var targets: Array[Player] = []
	if target != null: targets.append(target)
	var zone = ""
	if sub in [CardData.CardSubType.SNATCH, CardData.CardSubType.DISMANTLE]:
		_set_input_player(jack)
		var operation = "获取" if sub == CardData.CardSubType.SNATCH else "弃置"
		zone = await _show_zone_picker(operation, target, current, remaining)
		if zone not in ["hand", "equip", "judgment"]: return
		if (zone == "hand" and target.hand_size() == 0) \
				or (zone == "equip" and target.get_equip_slots().is_empty()) \
				or (zone == "judgment" and target.judgment_cards.is_empty()): return
	elif sub == CardData.CardSubType.IRON_CHAIN:
		var extra = get_trick_targets(jack, sub)
		extra.erase(target)
		if not extra.is_empty():
			_set_input_player(jack)
			var labels = ["仅指定 %s" % target.player_name]
			for other in extra: labels.append("追加 %s" % other.player_name)
			var selected = await _show_choice_popup("【杠·铁索连环】可追加一个目标", labels, current, true, remaining)
			if selected < 0: return
			if selected > 0: targets.append(extra[selected - 1])
	var legal = get_trick_targets(jack, sub)
	if not current.call() or targets.any(func(other): return not legal.has(other)): return
	var card = HandPayment.take_card(jack, sub)
	if card == null: return
	deck.discard(card)
	var scope = _prep_group_scope(jack, sub) if sub in GLOBAL_TRICKS else targets
	var actions: Array[CardActionEvent] = [_record_card_action(jack, card, CardActionEvent.Kind.USE, true, false, scope)]
	if await _await_hand_awakening(jack) == CHOICE_INVALID or not current.call():
		_abandon_card_actions(actions)
		return
	var replacements: Array = []
	var roster: Array[Player] = []
	var quota = TurnManager.INDEPENDENT_CARD_USE
	var group = targets.size() != 1
	var effective = await _maybe_prep_fixed_effect(jack, target if not group else null, sub, current, replacements, group, roster, quota)
	await _resolve_prep_effect(jack, targets, effective, actions, replacements, current, turn_manager.get_context_revision(),
		zone, roster, false, quota)

func _pay_jack_gang_delayed_trick(jack: Player, target: Player, sub: int, current: Callable) -> void:
	var card = HandPayment.take_card(jack, sub)
	if card == null: return
	card.source_seat = jack.seat_index
	card.judgment_nullification_count = _sally_response_count(jack)
	var action = _record_card_action(jack, card, CardActionEvent.Kind.USE, true, false, [target])
	if await _before_philipp_english(action, sub) == CHOICE_INVALID \
			or await _before_heinrich_card_effect(action, sub) == CHOICE_INVALID or not current.call():
		deck.discard(card)
		_abandon_card_actions([action])
		return
	card.judgment_unrespondable = action.philipp_unrespondable
	if _has_damage_target_body(target) and target.is_alive() and not _has_delayed_card(target, sub):
		target.judgment_cards.append(card)
		_public_result("%s 对 %s 使用【%s】，置入其判定区" % [jack.player_name, target.player_name, card.card_name])
	else:
		deck.discard(card)
	if await _await_hand_awakening(jack) == CHOICE_INVALID:
		_abandon_card_actions([action])
		return
	_complete_card_actions([action])
	_sync_all_ui()
	if not _active_character_judgments.is_empty() and target.judgment_cards.has(card):
		var judgment = _active_character_judgments.back()
		if judgment.holder == target:
			await _run_judgment_cards(target, judgment.granted, judgment.deferred, card)

func _pay_jack_gang_strike(jack: Player, target: Player, sub: int, current: Callable, remaining: float) -> void:
	var targets: Variant = [target]
	if jack.effective_weapon() == CardData.CardSubType.FANGTIAN_HALBERD:
		var candidates = _get_strike_targets(jack)
		var valid = func():
			return current.call() and jack.effective_weapon() == CardData.CardSubType.FANGTIAN_HALBERD \
				and HandPayment.has_card(jack, sub) and candidates == _get_strike_targets(jack)
		_set_input_player(jack)
		targets = await _show_borrowed_extra_targets(target, candidates, valid, "杠", false, true, remaining)
	if targets is Array and not targets.is_empty() and current.call():
		await _resolve_borrowed_strike(jack, targets, sub, current)

func _pay_jack_gang_self_card(jack: Player, sub: int, current: Callable) -> void:
	var card = HandPayment.take_card(jack, sub)
	if card == null: return
	deck.discard(card)
	var action = _record_card_action(jack, card, CardActionEvent.Kind.USE, true, false, [jack])
	if await _before_heinrich_card_effect(action, action.sub_type) == CHOICE_INVALID \
			or await _await_hand_awakening(jack) == CHOICE_INVALID or not current.call():
		_abandon_card_actions([action])
		return
	if sub == CardData.CardSubType.WINE: _apply_wine_attack_bonus(jack)
	else: _heal_with_staff(jack)
	_complete_card_actions([action])
	_sync_all_ui()

func _apply_wine_attack_bonus(p: Player) -> void:
	var bonus = p.paid_wine_strength()
	if p.effective_weapon() == CardData.CardSubType.RAGING_AXE:
		p.wine_stacks += bonus
		p.raging_wine_stacks += bonus
	else:
		p.wine_stacks = bonus
	_update_debug("%s 使用了【酒】（下一张【杀】伤害+%d）" % [p.player_name, p.wine_attack_bonus()])

func _perform_jack_gang_rescue(jack: Player) -> void:
	await _run_steve_borrowed_effect(jack, "杠", _perform_jack_gang_rescue_effect.bind(jack))

func _perform_jack_gang_rescue_effect(jack: Player) -> void:
	if not _can_jack_gang_rescue(jack): return
	var frame = await _begin_jack_gang(jack)
	if frame.is_empty(): return
	var cards = _rescue_options(jack, jack).filter(func(sub): return sub in [
		CardData.CardSubType.PEACH, CardData.CardSubType.WINE])
	var valid = func():
		return _jack_gang_frame_current(jack, frame) \
			and _dying_contexts.get(jack) == frame.rescue_context and jack.is_dying()
	if not cards.is_empty() and valid.call():
		_set_input_player(jack)
		var labels = cards.map(func(sub): return "使用【%s】" % CardData.get_type_name(sub))
		var choice = await _show_choice_popup("【杠】选择自救牌", labels, valid)
		if choice >= 0 and valid.call():
			await _use_dying_card(jack, cards[choice])
	_finish_jack_gang(frame)

# 通用按钮选择弹窗（锚点居中）：返回选中索引，取消返回 -1
func _show_choice_popup(title: String, buttons: Array, allowed: Callable = Callable(), include_cancel: bool = true, initial_step: float = STEP_SECONDS, remaining_out: Array = [], scroll_options: bool = false) -> int:
	if _game_over:
		return CHOICE_INVALID
	if buttons.is_empty():
		return -1
	var answer = ChoicePromptAnswer.new()
	var overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.55)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 100

	var vbox = VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	overlay.add_child(vbox)

	var label = Label.new()
	label.text = title
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_color", Color(1, 0.9, 0.7))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(540, 60)
	vbox.add_child(label)

	var button_parent: Container
	if scroll_options:
		var scroll = ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.custom_minimum_size = Vector2(540, 264)
		scroll.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		vbox.add_child(scroll)
		var rows = VBoxContainer.new()
		rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(rows)
		button_parent = rows
	else:
		var hbox = HBoxContainer.new()
		hbox.alignment = BoxContainer.ALIGNMENT_CENTER
		hbox.add_theme_constant_override("separation", 14)
		vbox.add_child(hbox)
		button_parent = hbox

	for i in buttons.size():
		var btn = Button.new()
		btn.text = buttons[i]
		btn.custom_minimum_size = Vector2(190, 44)
		btn.pressed.connect(answer.submit.bind(i), CONNECT_ONE_SHOT)
		button_parent.add_child(btn)

	if include_cancel:
		var cancel_btn = Button.new()
		cancel_btn.text = "取消"
		cancel_btn.custom_minimum_size = Vector2(190, 44)
		cancel_btn.modulate = Color(0.7, 0.7, 0.7)
		cancel_btn.pressed.connect(answer.submit.bind(-1), CONNECT_ONE_SHOT)
		vbox.add_child(cancel_btn)

	return await _wait_choice_prompt(overlay, answer, allowed, true, initial_step, remaining_out)

# 明置具体装备选择弹窗（网格布局，装备多）：返回选中索引，取消返回 -1
func _show_sao_reveal_picker(texts: Array, allowed: Callable = Callable(), title: String = "选择明置为哪件装备：", include_cancel: bool = true, initial_step: float = STEP_SECONDS, remaining_out: Array = []) -> int:
	if _game_over:
		return CHOICE_INVALID
	if texts.is_empty():
		return -1
	var answer = ChoicePromptAnswer.new()
	var overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.55)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 100

	var vbox = VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 14)
	overlay.add_child(vbox)

	var label = Label.new()
	label.text = title
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_color", Color(1, 0.9, 0.7))
	label.custom_minimum_size = Vector2(540, 40)
	vbox.add_child(label)

	var grid = GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vbox.add_child(grid)

	for i in texts.size():
		var btn = Button.new()
		btn.text = texts[i]
		btn.custom_minimum_size = Vector2(150, 40)
		btn.pressed.connect(answer.submit.bind(i), CONNECT_ONE_SHOT)
		grid.add_child(btn)

	var cancel_btn = Button.new()
	cancel_btn.text = "取消"
	cancel_btn.custom_minimum_size = Vector2(190, 40)
	cancel_btn.modulate = Color(0.7, 0.7, 0.7)
	cancel_btn.pressed.connect(answer.submit.bind(-1), CONNECT_ONE_SHOT)
	if include_cancel: vbox.add_child(cancel_btn)
	else: cancel_btn.free()

	return await _wait_choice_prompt(overlay, answer, allowed, true, initial_step, remaining_out)

# ============================
#  【装傻】濒死拼点（安普提·斯丢皮得，锁定技）
# ============================

# Q53/Q54: only other living players in the same region; no opponents means no recovery.
# Each opponent plays once; ties do not replay.
func _try_zhuangsha(dying: Player) -> int:
	return await _run_steve_borrowed_effect(dying, "装傻", _resolve_zhuangsha.bind(dying))

func _resolve_zhuangsha(dying: Player) -> int:
	var opponents: Array[Player] = []
	for pl in players:
		if pl != dying and pl.is_alive() and _mountain_effect_reaches(_retained_effect_anchor(dying), pl):
			opponents.append(pl)
	if opponents.is_empty():
		return 0
	var revision = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	var context = _dying_contexts.get(dying)
	var valid = func(): return not _game_over and revision == turn_manager.get_context_revision() \
		and generation == _dying_lifecycle_generation and _dying_contexts.get(dying) == context \
		and _has_character_body(dying) and dying.is_dying()
	if await _learn_steve_skill(dying, "装傻") == CHOICE_INVALID or not valid.call():
		return CHOICE_INVALID
	_public_result("%s 发动【装傻】：与同区其他存活玩家拼点！" % dying.player_name)
	if await _check_tim_breath(dying, "装傻", opponents) == CHOICE_INVALID: return CHOICE_INVALID
	var wins := 0
	var excluded := 0
	for opp in opponents:
		var opponent_valid = func():
			return valid.call() and players.has(opp) and opp.is_alive() \
				and _mountain_effect_reaches(_retained_effect_anchor(dying), opp)
		var immune = await _peter_ignore_effect(opp,opponents,"zhuangsha",opponent_valid)
		if immune == CHOICE_INVALID: return CHOICE_INVALID
		if immune == 1:
			excluded += 1
			continue
		var r = await _do_ping_dian_once(dying, opp, opponent_valid)
		if r == RPS_INVALID or not opponent_valid.call():
			return CHOICE_INVALID
		if r == RPS_WIN:
			wins += 1
	var count = opponents.size() - excluded
	if count == 0: return 0
	if wins >= ceili(count / 2.0):
		dying.hp = 1
		_public_result("%s 【装傻】拼点胜 %d/%d，回复至 1 点体力！（%d/%d）" % [dying.player_name, wins, count, dying.hp, dying.max_hp])
	else:
		_update_debug("%s 【装傻】拼点胜 %d/%d，未能回复…" % [dying.player_name, wins, count])
	_sync_all_ui()
	return 0

# ============================
#  【觉醒】史蒂芬·彼特先斯（觉醒技：满足条件立即自动发动）
# ============================

# The awakening and the resulting immunity have separate skill identities.
const STEPHEN_AWAKENED_IMMUNITIES = {1: "觉醒·免疫杀", 2: "觉醒·免疫决斗", 3: "觉醒·免疫南蛮万箭"}

# 觉醒技判定：是否禁用了对应效果（kind: 1=杀目标 2=决斗目标 3=南蛮万箭目标）
func _awake_blocks(p: Player, kind: int) -> bool:
	return (p.has_general_skill("史蒂芬·彼特先斯") or (p.awoken and not p.philipp_sealed)) and p.awoken and p.awake_choice == kind \
		and not _benny_has_skill_loss(p, STEPHEN_AWAKENED_IMMUNITIES.get(kind, ""))

# 觉醒触发检查：手牌为 0 且未觉醒 → 立即觉醒（觉醒技；由 _sync_all_ui 与 hand_updated 驱动）
func _check_awaken_trigger():
	if _game_over:
		return
	for p in players:
		_check_player_awaken(p)

var _awaken_in_progress: Dictionary = {}

# Resolve mandatory awakening caused by a committed hand payment before its
# response/equipment parent advances. UI/deferred checks are only a fallback.
func _can_trigger_hand_awakening(p: Player) -> bool:
	return p.has_general_skill("史蒂芬·彼特先斯") or p.has_steve_borrowed_skill("觉醒")

func _await_hand_awakening(p: Player) -> int:
	if not is_instance_valid(p) or not _can_trigger_hand_awakening(p): return 0
	if _game_over or not _has_character_body(p) or p.is_dead(): return CHOICE_INVALID
	if not p.awoken:
		if p.hand_size() > 0: return 0
		p.awoken = true
	elif p.awake_choice != 0:
		return 0
	var generation = p.awakening_revision
	var lifecycle = _dying_lifecycle_generation
	var context = turn_manager.get_context_revision()
	var valid = func(): return not _game_over and lifecycle == _dying_lifecycle_generation \
		and context == turn_manager.get_context_revision() and is_instance_valid(p) \
		and _has_character_body(p) and not p.is_dead() and (p.has_general_skill("史蒂芬·彼特先斯") or (p.has_steve_learning() and p.awoken)) \
		and generation == p.awakening_revision
	if await _do_awaken(p, generation, lifecycle) == CHOICE_INVALID: return CHOICE_INVALID
	# Public legacy callers of _do_awaken may return immediately for an active
	# lease. A paid response must still join that lease, with either gate value.
	var lease = {"revision": generation, "lifecycle": lifecycle}
	while _awaken_in_progress.get(p, {}) == lease:
		if not valid.call(): return CHOICE_INVALID
		await get_tree().process_frame
	return 0 if valid.call() and p.awake_choice in [1, 2, 3] else CHOICE_INVALID


func _check_player_awaken(p: Player):
	if _game_over or not _has_character_body(p) or p.is_dead() or not _can_trigger_hand_awakening(p):
		return
	if p.awoken:
		if p.awake_choice != 0 or not p.awaken_effects_applied:
			return
	elif p.hand_size() == 0:
		p.awoken = true
	else:
		return
	if _awaken_in_progress.get(p, {}) == {"revision": p.awakening_revision, "lifecycle": _dying_lifecycle_generation}:
		return
	if _is_human(p):
		call_deferred("_do_awaken", p, p.awakening_revision, _dying_lifecycle_generation)
	else:
		_do_awaken(p, p.awakening_revision, _dying_lifecycle_generation)

# 手牌变化监听（add_to_hand / remove_from_hand 路径的补充触发）
func _on_hand_updated(p: Player):
	_check_player_awaken(p)

# 觉醒：失去一点体力上限 → 摸两张牌 → 三选一
func _awaken_choice_pending(p: Player, revision: int) -> bool:
	return not _game_over and is_instance_valid(p) and _has_character_body(p) and not p.is_dead() \
		and (p.general_name == "史蒂芬·彼特先斯" or p.awoken) and p.awoken and p.awake_choice == 0 \
		and p.awakening_revision == revision

func _do_awaken(p: Player, expected_revision: int = -1, expected_lifecycle: int = -1) -> int:
	return await _run_steve_borrowed_effect(p, "觉醒", _do_awaken_effect.bind(p, expected_revision, expected_lifecycle))

func _do_awaken_effect(p: Player, expected_revision: int = -1, expected_lifecycle: int = -1) -> int:
	if not is_instance_valid(p):
		return CHOICE_INVALID
	var lifecycle = _dying_lifecycle_generation
	if expected_lifecycle >= 0 and expected_lifecycle != lifecycle: return CHOICE_INVALID
	var generation = p.awakening_revision
	if expected_revision >= 0 and expected_revision != generation:
		return CHOICE_INVALID
	var lease = {"revision": generation, "lifecycle": lifecycle}
	if not _awaken_choice_pending(p, generation): return 0
	if _awaken_in_progress.get(p, {}) == lease:
		# Explicit reaction parents join the same running awakening, never
		# bypass its draw/RPS/mandatory choice or apply its effects twice.
		if _corruption_rules_enabled:
			while _awaken_in_progress.get(p, {}) == lease:
				if _game_over or lifecycle != _dying_lifecycle_generation or not is_instance_valid(p) or p.awakening_revision != generation: return CHOICE_INVALID
				await get_tree().process_frame
			return 0 if not _game_over and lifecycle==_dying_lifecycle_generation and is_instance_valid(p) and p.awakening_revision==generation and p.awake_choice in [1,2,3] else CHOICE_INVALID
		return 0
	_awaken_in_progress[p] = lease
	var reaction = 0
	if not p.awaken_effects_applied:
		# 先记已结算，摸牌及UI信号不能重入扣上限/摸牌。
		p.awaken_effects_applied = true
		p.max_hp -= 1
		p.hp = mini(p.hp, p.max_hp)
		_update_debug("%s 觉醒！失去 1 点体力上限（上限 %d，体力 %d/%d），摸两张牌" % [p.player_name, p.max_hp, p.hp, p.max_hp])
		var batch = _draw_blank_cards(p, 2, ExtraDrawBatch.Context.EXTRA, false, true)
		reaction = await _resolve_corruption_batch(batch)
	if reaction != CHOICE_INVALID and lifecycle == _dying_lifecycle_generation and _awaken_choice_pending(p,generation):
		await _resolve_awaken_choice(p, generation)
		if not _game_over and lifecycle == _dying_lifecycle_generation and p.awake_choice in [1,2,3]:
			var lose_aw = func(t: Player) -> int:
				if t.hand_size() != 0 or t.awoken or t.is_dead(): return 0
				t.awoken = true
				t.awaken_effects_applied = true
				t.max_hp -= 1
				t.hp = mini(t.hp, t.max_hp)
				var ab = _draw_blank_cards(t, 2, ExtraDrawBatch.Context.EXTRA, false, t.is_dying())
				if await _resolve_corruption_batch(ab) == CHOICE_INVALID: return CHOICE_INVALID
				await _resolve_awaken_choice(t, t.awakening_revision)
				return 1
			reaction = await _learn_steve_skill(p, "觉醒")
			if reaction != CHOICE_INVALID and not _game_over and lifecycle == _dying_lifecycle_generation:
				reaction = await _check_tim_breath(p, "觉醒", [], lose_aw)
	if _awaken_in_progress.get(p, {}) == lease:
		_awaken_in_progress.erase(p)
	# 人类必选窗口被销毁或阶段过期时，重新显示待选择项；不重做已结算效果。
	if lifecycle == _dying_lifecycle_generation and _awaken_choice_pending(p, generation) and _is_human(p):
		call_deferred("_do_awaken", p, generation, lifecycle)
	return 0 if reaction != CHOICE_INVALID and lifecycle == _dying_lifecycle_generation and is_instance_valid(p) \
		and p.awakening_revision==generation and p.awake_choice in [1,2,3] else CHOICE_INVALID

func _resolve_awaken_choice(p: Player, generation: int):
	var revision = turn_manager.get_context_revision()
	var lifecycle = _dying_lifecycle_generation
	var choice: int
	if _awaken_pick_override.is_valid():
		choice = await _awaken_pick_override.call()
	elif not _is_human(p):
		choice = await _choose_ai_response(p, "awaken", [1, 2, 3])
	else:
		var actor_ref = weakref(p)
		_set_input_player(p)
		choice = await _show_awaken_pick(func(): return lifecycle == _dying_lifecycle_generation and _awaken_choice_pending(actor_ref.get_ref(), generation))
	if lifecycle != _dying_lifecycle_generation or not _awaken_choice_pending(p, generation) or revision != turn_manager.get_context_revision():
		return
	if choice == CHOICE_INVALID:
		return
	if choice not in [1, 2, 3]:
		choice = 1 # E03-Q1：默认不能成为杀目标。
	p.awake_choice = choice
	var desc = "1.不能成为【杀】的目标" if choice == 1 else ("2.不能成为【决斗】的目标" if choice == 2 else "3.不能成为【南蛮入侵】和【万箭齐发】的目标")
	_update_debug("%s 选择觉醒效果：%s" % [p.player_name, desc])
	_sync_all_ui()

# 觉醒三选一弹窗（玩家0）：返回 1 / 2 / 3
func _show_awaken_pick(allowed: Callable = Callable()) -> int:
	var idx = await _show_choice_popup("【觉醒】选择一项永久效果：", ["不能成为【杀】的目标", "不能成为【决斗】的目标", "不能成为【南蛮入侵】和【万箭齐发】的目标"], allowed)
	if idx == CHOICE_INVALID:
		return CHOICE_INVALID
	if idx < 0:
		idx = 0  # 取消/超时默认第1项：不能成为杀目标。
	return idx + 1

# ============================
#  【拍胸脯】史蒂芬·彼特先斯：将要受到伤害时，可发动；发动则伤害来源需弃一张手牌才能造成伤害
# ============================

# 失去来源但目标仍有效时伤害继续；动作过期与主动不弃必须分别处理。
enum PaixiongOutcome { NOT_USED, PAID, PREVENTED, INVALIDATED }

func _has_paixiong_skill(p: Player) -> bool:
	return (p.has_general_skill("史蒂芬·彼特先斯") or p.has_steve_borrowed_skill("拍胸脯")) \
		and _skill_active_for_turn(p, "拍胸脯")

func _try_paixiong_block(victim: Player, source: Player) -> PaixiongOutcome:
	if not victim.is_alive() or not _has_paixiong_skill(victim):
		return PaixiongOutcome.NOT_USED
	if source == null:
		# 无伤害来源（闪电/火烧连营）：没有来源可弃牌 → 不能发动
		return PaixiongOutcome.NOT_USED
	if source == victim:
		# 来源是自己（舍己为人自转移等）：无需弃牌，伤害照常
		return PaixiongOutcome.NOT_USED
	var action_revision = turn_manager.get_context_revision()
	var valid = func():
		return not _game_over and turn_manager.same_effect_context(action_revision) \
			and _has_character_body(victim) and victim.is_alive() and _has_paixiong_skill(victim) \
			and _has_character_body(source) and source.is_alive()
	var use = 0
	if _paixiong_override.is_valid():
		var reply = await _paixiong_override.call()
		use = CHOICE_INVALID if typeof(reply) == TYPE_INT and reply == CHOICE_INVALID else (1 if reply else 0)
	else:
		if not _is_human(victim):
			return PaixiongOutcome.NOT_USED  # AI 暂不发动
		_set_input_player(victim)
		use = await _show_paixiong_prompt(source.player_name, valid)
	if _game_over or not _has_character_body(victim) or not victim.is_alive():
		return PaixiongOutcome.INVALIDATED
	if source.is_dead():
		return PaixiongOutcome.NOT_USED # 来源最终死亡，已使用杀余伤无源继续。
	if use == CHOICE_INVALID or not valid.call():
		return PaixiongOutcome.INVALIDATED
	if use == 0:
		return PaixiongOutcome.NOT_USED
	return await _run_steve_borrowed_effect(victim, "拍胸脯",
		_resolve_paixiong_block.bind(victim, source, valid, action_revision))

func _resolve_paixiong_block(victim: Player, source: Player, valid: Callable, action_revision: int) -> PaixiongOutcome:
	var ei_px = await _check_confirmed_skill_ei(victim, "拍胸脯", valid)
	if ei_px == CHOICE_INVALID:
		return PaixiongOutcome.INVALIDATED
	if ei_px == 1:
		return PaixiongOutcome.NOT_USED
	if await _check_tim_breath(victim, "拍胸脯") == CHOICE_INVALID or not valid.call(): return PaixiongOutcome.INVALIDATED
	# 发动：来源可选择弃一张手牌使整次伤害照常结算，也可拒绝并防止整次伤害。
	while source.hand_size() > 0:
		if _game_over or not victim.is_alive():
			return PaixiongOutcome.INVALIDATED
		if source.is_dead():
			return PaixiongOutcome.NOT_USED
		if action_revision != turn_manager.get_context_revision():
			return PaixiongOutcome.INVALIDATED
		var result = await _select_hand_discard_result(source, 1, false, valid)
		if _game_over or not victim.is_alive():
			return PaixiongOutcome.INVALIDATED
		if result == HandDiscardOutcome.PAID:
			_public_result("%s 发动【拍胸脯】！%s 弃置一张手牌（剩余 %d 张），整次伤害照常结算" % [victim.player_name, source.player_name, source.hand_size()])
			_sync_all_ui()
			return PaixiongOutcome.PAID
		if source.is_dead():
			return PaixiongOutcome.NOT_USED # TIME-04：剩余伤害由链条改为无来源。
		if action_revision != turn_manager.get_context_revision():
			return PaixiongOutcome.INVALIDATED
		if result in [HandDiscardOutcome.ACTION_INVALIDATED, HandDiscardOutcome.GAME_ENDED, HandDiscardOutcome.REACTION_INVALIDATED]:
			return PaixiongOutcome.INVALIDATED
		if result == HandDiscardOutcome.STALE_SELECTION:
			await get_tree().process_frame # 非空旧答复不是拒绝；重建当前选择。
			continue
		if result == HandDiscardOutcome.DECLINED:
			_public_result("%s 发动【拍胸脯】！%s 选择不弃牌，本次伤害被防止！" % [victim.player_name, source.player_name])
			_sync_all_ui()
			return PaixiongOutcome.PREVENTED
		break # 牌在等待中耗尽，已无法支付。
	if _game_over or not victim.is_alive():
		return PaixiongOutcome.INVALIDATED
	if source.is_dead():
		return PaixiongOutcome.NOT_USED
	if action_revision != turn_manager.get_context_revision():
		return PaixiongOutcome.INVALIDATED
	_public_result("%s 发动【拍胸脯】！%s 没有手牌，本次伤害被防止！" % [victim.player_name, source.player_name])
	_sync_all_ui()
	return PaixiongOutcome.PREVENTED

# 玩家0 的【拍胸脯】发动确认弹窗
func _show_paixiong_prompt(source_name: String, allowed: Callable = Callable()) -> int:
	var idx = await _show_choice_popup("你将受到伤害！\n是否发动【拍胸脯】？（发动后 %s 需弃置一张手牌才能造成伤害）" % source_name, ["发动【拍胸脯】", "不发动"], allowed)
	if idx == CHOICE_INVALID: return CHOICE_INVALID
	return 1 if idx == 0 else 0

# ============================
#  【装逼】史蒂芬·彼特先斯：出牌阶段选任意数量其他角色，各弃一张手牌后依次拼点
# ============================

# 详情弹窗技能点击：进入目标选择模式（与【下跪】/【苕】一致的发动方式）
# 出牌阶段技能归实际操作者，获赠阶段不要求其同时是回合主人。
var _play_skill_target_revision: int = -1
var _play_skill_selection_generation: int = 0

# 序列化主动出牌技能入口；响应、觉醒与保命仍可在原执行中正常发生。
func _play_skill_execution_busy(continuing_zhuangbi: int = -1) -> bool:
	if not _sally_skill_pending.is_empty(): return true
	if not _sally_woman_pending.is_empty(): return true
	if not _jiegui_discard_pending.is_empty(): return true
	if not _simba_deed_pending.is_empty(): return true
	if not _paipian_pending.is_empty(): return true
	if not _farming_peach_pending.is_empty(): return true
	if not _card_loss_pending.is_empty() or not _wrestling_resolving.is_empty(): return true
	if not _farming_upgrade_pending.is_empty() or not _philipp_han_payment.is_empty() \
			or not _philipp_lantern_payment.is_empty() or not _tony_skill_pending.is_empty(): return true
	if not _jim_mountain_skill_pending.is_empty() or not _tim_penalty_pending.is_empty(): return true
	if _egg_heal_pending or _roar_pending or not _summon_dragon_pending.is_empty(): return true
	if _gay_execution_owner != -1 or _campus_execution_owner != -1 or _lanzhonghou_execution_owner != -1:
		return true
	if _zhuangbi_execution_owner != -1 and _zhuangbi_execution_owner != continuing_zhuangbi:
		return true
	for pending in _choice_prompt_stack:
		var answer: ChoicePromptAnswer = pending.answer
		if not answer.settled and answer.allowed.is_valid() and answer.allowed.call():
			return true
	return false

func _begin_play_skill_selection():
	_play_skill_selection_generation += 1
	_play_skill_target_revision = turn_manager.get_context_revision()
	_clear_spy_selection(); _clear_paipian_selection()
	_is_zhuangbi_targeting = false
	_zhuangbi_targets.clear()
	_is_campus_targeting = false
	_is_gay_targeting = false
	_is_lanzhonghou_targeting = false
	_lanzhonghou_selected.clear()
	_lanzhonghou_pending.clear()
	_confirm_target_btn.visible = false

func _can_use_play_skill(p: Player) -> bool:
	return not _game_over and is_instance_valid(p) and _has_character_body(p) and p.is_alive() \
		and turn_manager.can_play_card() and _play_actor() == p \
		and not _is_kneeling(p) and not p.philipp_sealed

# Q8/Q14: optional skill payment and its rescue continuation share one lease.
func _can_use_sally_turn_skill(owner: Player) -> bool:
	# Q15: a granted stage is not an eligible full personal turn.
	return _can_use_play_skill(owner) and turn_manager._standalone_play_frame.is_empty() \
		and _phase_actor(turn_manager.current_player_idx) == owner

func _advance_sally_round_effects():
	if _game_over or turn_manager.rounds == null: return
	for p in players:
		if SallySmokingState.advance_round(p,turn_manager.rounds.round_id):
			_history_event("skill","%s 的【肺部手术】在新一轮生效" % p.player_name,p)

func _sally_hp_is_protected(p: Player) -> bool:
	var outside = not _mountain_judgment_contexts.is_empty() or turn_manager.skip_full_turn \
		or _phase_actor(turn_manager.current_player_idx) != p
	return SallySmokingState.protects_hp(p,outside) and not _benny_has_skill_loss(p, "抽烟")

func _lose_non_cost_hp(p: Player, amount: int):
	if amount <= 0: return
	if _sally_hp_is_protected(p):
		_public_result("%s 的【抽烟】保护体力，未失去体力" % p.player_name)
	else: p.lose_hp(amount)

func _perform_sally_smoking(owner: Player, operation: bool = false) -> int:
	var skill_id = "肺部手术" if operation else "抽烟"
	return await _run_steve_borrowed_effect(owner, skill_id, _perform_sally_smoking_effect.bind(owner, operation))

func _perform_sally_smoking_effect(owner: Player, operation: bool = false) -> int:
	if not is_instance_valid(owner) or not _can_use_sally_turn_skill(owner) \
		or _play_skill_execution_busy(): return SallySkillOutcome.DECLINED
	_advance_sally_round_effects()
	var skill_id = "肺部手术" if operation else "抽烟"
	if not _skill_active_for_turn(owner, skill_id): return SallySkillOutcome.DECLINED
	if operation:
		if not SallySmokingState.can_operate(owner) or owner.hand_size() < 1: return SallySkillOutcome.DECLINED
	elif not SallySmokingState.can_smoke(owner): return SallySkillOutcome.DECLINED
	var revision = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	var epoch = owner.general_reset_revision
	var state = [owner.hp,owner.gender,owner.sally_smoke_uses,owner.sally_surgery_pending,owner.sally_surgery_active]
	var fee = SallySmokingState.cost(owner)
	var snapshot = HandSelection.new(owner)
	var lease = {"owner": owner, "operation": operation}
	_sally_skill_pending = lease
	for child in _detail_popup_root.get_children(): child.queue_free()
	_detail_popup_root.visible = false
	var continuation = func(): return is_same(_sally_skill_pending,lease) and not _game_over \
		and generation == _dying_lifecycle_generation and turn_manager.same_effect_context(revision) \
		and _has_character_body(owner) and _can_use_sally_turn_skill(owner) and epoch == owner.general_reset_revision
	var valid = func(): return continuation.call() \
		and (SallySmokingState.has_surgery_skill(owner) if operation else SallySmokingState.has_smoking_skill(owner)) \
		and _skill_active_for_turn(owner, skill_id) \
		and state == [owner.hp,owner.gender,owner.sally_smoke_uses,owner.sally_surgery_pending,owner.sally_surgery_active] \
		and (SallySmokingState.can_operate(owner) and snapshot.hand == owner.hand and snapshot.determined == owner.determined_cards if operation else SallySmokingState.can_smoke(owner) and fee == SallySmokingState.cost(owner))
	_set_input_player(owner)
	var choice: int
	var selected: Array[int] = []
	if not _is_human(owner):
		choice = 0
		if operation:
			selected = snapshot.defaults(1)
	elif operation:
		var prompt = HandDiscardPrompt.new()
		prompt.heading = "【肺部手术】选择弃置1张手牌，确认后从下一轮开始免除抽烟体力费用"
		prompt.setup(snapshot,1,false)
		var answer = ChoicePromptAnswer.new()
		prompt.answered.connect(func(indices): selected.assign(indices); answer.submit(0 if indices.size() == 1 else -1))
		choice = await _wait_choice_prompt(prompt,answer,valid)
	else:
		choice = await _show_choice_popup("【抽烟】第%d次：确认后失去%d体力；获救后变为男性并建立抽烟状态" % [owner.sally_smoke_uses+1,fee], ["确认抽烟"], valid)
	var result = SallySkillOutcome.DECLINED
	if choice == CHOICE_INVALID or not valid.call(): result = CHOICE_INVALID
	elif choice == 0:
		var ei_sally = await _check_confirmed_skill_ei(owner, skill_id, valid)
		var sally_ok = continuation.call() and not _benny_has_skill_loss(owner, skill_id)
		if ei_sally != 0 or not sally_ok:
			if is_same(_sally_skill_pending, lease): _sally_skill_pending = {}
			_restore_input_owner()
			return CHOICE_INVALID if (ei_sally == CHOICE_INVALID or not sally_ok) else SallySkillOutcome.DECLINED
		if operation:
			var paid = snapshot.take(selected,1)
			if paid.size() != 1: result = CHOICE_INVALID
			else:
				if paid[0] != null: deck.discard(paid[0])
				var paid_round = turn_manager.rounds.round_id if turn_manager.rounds != null else -1
				var breath = await _check_tim_breath(owner, skill_id)
				if breath == CHOICE_INVALID or not continuation.call() or not _skill_active_for_turn(owner, skill_id):
					result = CHOICE_INVALID
				elif SallySmokingState.note_operation_paid(owner, paid_round):
					_history_event("skill", "%s 发动【肺部手术】：弃置1手牌，等待下一轮生效" % owner.player_name, owner)
					result = SallySkillOutcome.APPLIED
				else:
					result = CHOICE_INVALID
		else:
			SallySmokingState.note_payment(owner)
			owner.lose_hp(fee)
			_history_event("skill","%s 发动【抽烟】：第%d次，支付%d体力" % [owner.player_name,owner.sally_smoke_uses,fee],owner)
			_sync_all_ui()
			var borrowed: Array[Player] = []
			var lose_smoke = func(t: Player) -> int:
				if t.gender != "female": return 0
				borrowed.append(t)
				return 1
			var breath = await _check_tim_breath(owner, skill_id, [], lose_smoke)
			var rescue = 0
			if not _game_over and generation == _dying_lifecycle_generation \
					and turn_manager.same_effect_context(revision) and owner.is_dying():
				rescue = await _resolve_dying(owner, null, "sally_smoking_cost")
			if breath == CHOICE_INVALID or generation != _dying_lifecycle_generation or rescue == CHOICE_INVALID: result = CHOICE_INVALID
			elif epoch != owner.general_reset_revision:
				result = SallySkillOutcome.RESET_TERMINATED # Q14: never rebuild smoke after Sage.
			elif owner.is_dead(): result = SallySkillOutcome.COST_FATAL
			elif not continuation.call(): result = CHOICE_INVALID
			elif SallySmokingState.establish_after_rescue(owner):
				_public_result("%s 变为男性并进入【抽烟】状态" % owner.player_name)
				result = SallySkillOutcome.APPLIED
				for recipient in borrowed:
					var reset = recipient.general_reset_revision
					recipient.lose_hp(fee)
					_sync_all_ui()
					if await _resolve_dying(recipient, null, "tim_borrowed_smoking_cost") == CHOICE_INVALID:
						result = CHOICE_INVALID
						break
					if recipient.general_reset_revision == reset and SallySmokingState.establish_after_rescue(recipient, true):
						_public_result("%s 借来的【抽烟】：变为男性并进入【抽烟】状态" % recipient.player_name)
			else: result = CHOICE_INVALID
	elif choice != -1: result = CHOICE_INVALID
	if is_same(_sally_skill_pending,lease): _sally_skill_pending = {}
	_sync_all_ui()
	_restore_input_owner()
	return result

# Q8/Q12: the target and original hand fee share one optional Woman prompt.
func _sally_woman_target_allowed(owner: Player, target: Player) -> bool:
	# I05e-6-Q1: this skill changes characters, never summoned units.
	return is_instance_valid(target) and target != owner and players.has(target) and target.is_alive() \
		and not _is_kneeling(target) \
		and _mountain_effect_reaches(_retained_effect_anchor(owner), target)

func _perform_sally_woman(owner: Player, ai_target: Player = null) -> int:
	return await _run_steve_borrowed_effect(owner, "女人", _perform_sally_woman_effect.bind(owner, ai_target))

func _perform_sally_woman_effect(owner: Player, ai_target: Player = null) -> int:
	if not is_instance_valid(owner) or not owner.has_sally_woman() or not _can_use_play_skill(owner) \
		or owner.hand_size() == 0 or _play_skill_execution_busy(): return 0
	if not _skill_active_for_turn(owner, "女人"): return 0
	var candidates: Array[Player] = []
	for target in players:
		if _sally_woman_target_allowed(owner, target): candidates.append(target)
	if candidates.is_empty(): return 0
	var snapshot = HandSelection.new(owner)
	var revision = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	var registry = unit_registry.generation()
	var space = terrain_markers()
	var epoch = owner.general_reset_revision
	var target_states = candidates.map(func(p): return [p.general_reset_revision, p.gender])
	var lease = {"owner": owner}
	_sally_woman_pending = lease
	for child in _detail_popup_root.get_children(): child.queue_free()
	_detail_popup_root.visible = false
	var current = func(): return is_same(_sally_woman_pending, lease) and not _game_over \
		and revision == turn_manager.get_context_revision() and generation == _dying_lifecycle_generation \
		and _has_character_body(owner) and owner.has_sally_woman() and _can_use_play_skill(owner) \
		and epoch == owner.general_reset_revision
	var valid = func(): return current.call() and registry == unit_registry.generation() and space == terrain_markers() \
		and snapshot.hand == owner.hand and snapshot.determined == owner.determined_cards \
		and candidates.all(func(p): return _sally_woman_target_allowed(owner,p)) \
		and target_states == candidates.map(func(p): return [p.general_reset_revision,p.gender])
	var choice := -1
	if _is_human(owner):
		var prompt = SallyWomanPrompt.new()
		var names: Array[String] = []
		for target in candidates: names.append(target.player_name)
		prompt.setup(names, snapshot)
		var answer = ChoicePromptAnswer.new()
		prompt.answered.connect(answer.submit)
		_set_input_player(owner)
		choice = await _wait_choice_prompt(prompt, answer, valid)
	elif candidates.has(ai_target):
		choice = candidates.find(ai_target) * snapshot.cards.size() + snapshot.defaults(1)[0]
	if choice >= 0 and valid.call():
		var intercepted = await _check_confirmed_skill_ei(owner, "女人", valid)
		if intercepted == CHOICE_INVALID:
			choice = CHOICE_INVALID
		elif intercepted == 1:
			choice = -1
	var result = 0
	if choice == CHOICE_INVALID or not valid.call(): result = CHOICE_INVALID
	elif choice >= 0:
		var target_index = choice / snapshot.cards.size()
		var card_index = choice % snapshot.cards.size()
		if target_index >= candidates.size(): result = CHOICE_INVALID
		else:
			var target = candidates[target_index]
			var targets: Array[Player] = [target]
			var target_reset = target.general_reset_revision
			var lose_woman = func(t: Player) -> int:
				if not owner.has_sally_woman() or t.gender == "female" or not _sally_woman_target_allowed(owner, t): return 0
				targets.append(t)
				return 1
			var borrowed = owner.has_steve_learning()
			if borrowed:
				var breath = await _check_tim_breath(owner, "女人", targets, lose_woman)
				if breath == CHOICE_INVALID:
					result = CHOICE_INVALID
				elif owner.steve_learned_skill != "女人":
					choice = -1 # UB-Q12: the replacement ends this unpaid skill.
				elif not valid.call():
					result = CHOICE_INVALID
			if result == 0 and choice >= 0:
				var indices: Array[int] = [card_index]
				var paid = snapshot.take(indices, 1)
				if paid.size() != 1: result = CHOICE_INVALID
				else:
					if paid[0] != null: deck.discard(paid[0])
					if not current.call():
						result = CHOICE_INVALID
					elif not borrowed and await _check_tim_breath(owner, "女人", targets, lose_woman) == CHOICE_INVALID:
						result = CHOICE_INVALID
					elif not current.call():
						result = CHOICE_INVALID
					else:
						for body in targets:
							if not _sally_woman_target_allowed(owner, body): continue
							if body == target and body.general_reset_revision != target_reset: continue
							body.gender = "female"
							_history_event("skill", "%s 发动【女人】，使%s变为女性" % [owner.player_name,body.player_name], owner, [body])
						_sync_all_ui()
						result = 1
	if is_same(_sally_woman_pending, lease): _sally_woman_pending = {}
	_restore_input_owner()
	return result

# SA-Q6/Q8: own PLAY, including a genuinely granted PLAY; one countdown.
func _perform_jiegui_discard(p: Player, ai_slot: String = "") -> int:
	return await _run_steve_borrowed_effect(p, "姐贵", _perform_jiegui_discard_effect.bind(p, ai_slot))

func _perform_jiegui_discard_effect(p: Player, ai_slot: String = "") -> int:
	if not is_instance_valid(p) or not p.has_jiegui() or not _can_use_play_skill(p) \
			or _play_skill_execution_busy(): return 0
	var slots: Array[String] = []
	for slot in p.get_equip_slots():
		if _equipment_resource_for_pick(p, slot) != null: slots.append(slot)
	if slots.is_empty(): return 0
	var originals = slots.map(func(slot): return _equipment_resource_for_pick(p, slot))
	for child in _detail_popup_root.get_children(): child.queue_free()
	_detail_popup_root.visible = false
	var lease = {"owner": p}
	_jiegui_discard_pending = lease
	var revision = turn_manager.get_context_revision()
	var lifecycle = _dying_lifecycle_generation
	var epoch = p.awakening_revision
	var valid = func(): return is_same(_jiegui_discard_pending, lease) and not _game_over \
		and lifecycle == _dying_lifecycle_generation and revision == turn_manager.get_context_revision() \
		and _has_character_body(p) and p.has_jiegui() and p.awakening_revision == epoch \
		and _can_use_play_skill(p) and slots.map(func(slot): return _equipment_resource_for_pick(p, slot)) == originals
	var choice = slots.find(ai_slot)
	if _is_human(p):
		var prompt = JieguiDiscardPrompt.new()
		var names: Array[String] = []
		for slot in slots:
			names.append("%s：%s" % [Player.EQUIP_SLOT_NAMES[slot], CardData.get_type_name(p.equipment[slot])])
		prompt.setup(names)
		var answer = ChoicePromptAnswer.new()
		prompt.answered.connect(answer.submit)
		_set_input_player(p)
		choice = await _wait_choice_prompt(prompt, answer, valid)
	var result = 0
	if choice == CHOICE_INVALID or not valid.call(): result = CHOICE_INVALID
	elif choice >= 0:
		if choice >= slots.size(): result = CHOICE_INVALID
		elif await _learn_steve_skill(p, "姐贵") == CHOICE_INVALID or not valid.call():
			result = CHOICE_INVALID
		else:
			var card = p.remove_equipment(slots[choice])
			deck.discard(card)
			_history_event("skill", "%s 发动【姐贵】：弃置【%s】" % [p.player_name, CardData.get_type_name(card.sub_type)], p)
			if await _check_tim_breath(p, "姐贵") == CHOICE_INVALID: result = CHOICE_INVALID
			else:
				_sync_all_ui()
				result = 1
	if is_same(_jiegui_discard_pending, lease): _jiegui_discard_pending = {}
	_restore_input_owner()
	return result

func _expire_philipp_seals(p: Player, at_end_of_start: bool) -> void:
	for target in _philipp_seals.keys():
		var record: Dictionary = _philipp_seals[target]
		var source: Player = record.source
		if turn_manager.turn_id <= record.turn: continue
		var expire = not at_end_of_start and p == source and source.is_alive()
		if at_end_of_start and source.is_dead():
			for candidate in _spatial_from(source).slice(1):
				if candidate.is_alive():
					expire = candidate == p
					break
		if expire:
			_philipp_seals.erase(target)
			target.philipp_sealed = false
			_public_result("%s 的【九莲宝灯】封锁解除" % target.player_name)

func _philipp_lantern_targets(owner: Player) -> Array[Player]:
	var targets: Array[Player] = []
	for target in _spatial_from(owner):
		if target.is_alive() and not _is_kneeling(target) \
				and _mountain_effect_reaches(_retained_effect_anchor(owner), target):
			targets.append(target)
	return targets

func _perform_philipp_lantern(owner: Player) -> int:
	return await _run_steve_borrowed_effect(owner, "九莲宝灯", _perform_philipp_lantern_effect.bind(owner))

func _perform_philipp_lantern_effect(owner: Player) -> int:
	if not _can_use_play_skill(owner) or not owner.has_philipp_lantern() or not _skill_active_for_turn(owner, "九莲宝灯") or _play_skill_execution_busy():
		return 0
	var targets = _philipp_lantern_targets(owner)
	if targets.is_empty(): return 0
	var labels = targets.map(func(target): return target.player_name)
	var generation = _dying_lifecycle_generation
	var revision = turn_manager.get_context_revision()
	var reset = owner.general_reset_revision
	var turn = turn_manager.turn_id
	var lease = {"owner": owner}
	_philipp_lantern_payment = lease
	var current = func():
		return not _game_over and generation == _dying_lifecycle_generation and turn_manager.same_effect_context(revision) \
			and is_same(_philipp_lantern_payment, lease) and reset == owner.general_reset_revision
	var valid = func():
		return current.call() and owner.has_philipp_lantern() and _can_use_play_skill(owner) \
			and targets == _philipp_lantern_targets(owner)
	for child in _detail_popup_root.get_children(): child.queue_free()
	_detail_popup_root.visible = false
	_set_input_player(owner)
	var choice = await _show_sao_reveal_picker(labels, valid, "【九莲宝灯】选择目标，确认后失去9点体力")
	var result = 0
	if not valid.call() or choice == CHOICE_INVALID:
		result = CHOICE_INVALID
	elif choice >= 0 and choice < targets.size():
		var target = targets[choice]
		var ei_lantern = await _check_confirmed_skill_ei(owner, "九莲宝灯", valid)
		if ei_lantern != 0 or not valid.call():
			if is_same(_philipp_lantern_payment, lease): _philipp_lantern_payment = {}
			_restore_input_owner()
			return 0 if ei_lantern == 1 else CHOICE_INVALID
		owner.lose_hp(9)
		_history_event("skill", "%s 发动【九莲宝灯】：支付9点体力" % owner.player_name, owner, [target])
		_sync_all_ui()
		var seal_targets: Array[Player] = [target]
		var lose_lan = func(t: Player) -> int:
			if not _philipp_lantern_targets(owner).has(t): return 0
			seal_targets.append(t)
			return 1
		var breath = await _check_tim_breath(owner, "九莲宝灯", seal_targets, lose_lan)
		var rescued = 0
		if not _game_over and generation == _dying_lifecycle_generation \
				and turn_manager.same_effect_context(revision) and owner.is_dying():
			rescued = await _resolve_dying(owner, null, "philipp_lantern_cost")
		if breath == CHOICE_INVALID or rescued == CHOICE_INVALID or not current.call():
			result = CHOICE_INVALID
		elif owner.is_alive():
			var legal = _philipp_lantern_targets(owner)
			for st in seal_targets:
				if not legal.has(st): continue
				_philipp_seals[st] = {"source": owner, "turn": turn}
				st.philipp_sealed = true
				_on_tony_sealed(st)
				_public_result("%s 对 %s 的【九莲宝灯】生效" % [owner.player_name, st.player_name])
				result = 1
	if is_same(_philipp_lantern_payment, lease): _philipp_lantern_payment = {}
	_sync_all_ui()
	_restore_input_owner()
	if owner.is_dead(): _advance_completed_card_play.call_deferred(revision, generation)
	return result

func _collect_philipp_han(p: Player) -> void:
	if not is_instance_valid(p) or not p.is_alive() or p.philipp_han_pending_marks == 0 or p.philipp_sealed:
		return
	if turn_manager.current_phase != TurnManager.Phase.START or turn_manager.skip_full_turn \
			or _phase_actor(turn_manager.current_player_idx) != p or p.philipp_han_paid_turn >= turn_manager.turn_id:
		return
	var gained = p.philipp_han_pending_marks
	p.philipp_han_pending_marks = 0
	if not p.has_philipp_han() or _benny_has_skill_loss(p, "下番"):
		_public_result("%s 暂无可用【下番】，取消%d个待到账的番" % [p.player_name, gained])
		return
	p.philipp_han_marks += gained
	_public_result("%s 的【下番】：获得%d个番（现有%d个）" % [p.player_name, gained, p.philipp_han_marks])

func _activate_philipp_han(p: Player) -> int:
	return await _run_steve_borrowed_effect(p, "下番", _activate_philipp_han_effect.bind(p))

func _activate_philipp_han_effect(p: Player) -> int:
	if not _can_use_play_skill(p) or not p.has_philipp_han() or not _skill_active_for_turn(p, "下番") or p.hand_size() == 0 or _play_skill_execution_busy():
		return 0
	var lease = {"owner": p}
	_philipp_han_payment = lease
	var generation = _dying_lifecycle_generation
	var revision = turn_manager.get_context_revision()
	var general = p.general_reset_revision
	var current = func():
		return generation == _dying_lifecycle_generation and revision == turn_manager.get_context_revision() \
			and is_same(_philipp_han_payment, lease) and _can_use_play_skill(p) \
			and p.has_philipp_han() and p.general_reset_revision == general and _skill_active_for_turn(p, "下番")
	var intercepted := [false]
	var before_payment = func() -> bool:
		var status = await _check_confirmed_skill_ei(p, "下番", current)
		intercepted[0] = status == 1
		return status == 0
	var paid = await _select_hand_discard_result(p, 1, false, current, null, "chixiong", STEP_SECONDS, before_payment)
	var result = 0
	if paid == HandDiscardOutcome.PAID and current.call():
		var recipients: Array[Player] = [p]
		var paid_turn = turn_manager.turn_id
		var lose_han_buy = func(t: Player) -> int:
			recipients.append(t)
			return 1
		if await _check_tim_breath(p, "下番", [], lose_han_buy) == CHOICE_INVALID or not current.call():
			result = CHOICE_INVALID
		else:
			for recipient in recipients:
				recipient.philipp_han_pending_marks += 1
				recipient.philipp_han_paid_turn = paid_turn
				_public_result("%s 的【下番】：下个回合开始时获得1个番" % recipient.player_name)
			_sync_all_ui()
			result = 1
	elif paid != HandDiscardOutcome.DECLINED and not intercepted[0]:
		result = CHOICE_INVALID
	if is_same(_philipp_han_payment, lease): _philipp_han_payment = {}
	return result

func _choose_philipp_han_amount(p: Player, in_play: bool, minimum: int, allowed: Callable) -> int:
	var maximum = p.philipp_han_marks
	var selected = [minimum]
	var answer = ChoicePromptAnswer.new()
	var overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.55)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.z_index = 150
	var column = VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	overlay.add_child(column)
	var label = Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(label)
	var row = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(row)
	var buttons: Array[Button] = []
	for title in ["减少", "增加", "确认弃番", "取消"]:
		var button = Button.new()
		button.text = title
		button.custom_minimum_size = Vector2(120, 44)
		row.add_child(button)
		buttons.append(button)
	var refresh = func():
		label.text = "【下番】弃%d/%d个番，回复%d点体力" % [
			selected[0], maximum, p.philipp_han_healing(selected[0], in_play)]
		buttons[0].disabled = selected[0] <= minimum
		buttons[1].disabled = selected[0] >= maximum
	buttons[0].pressed.connect(func(): selected[0] = maxi(minimum, selected[0] - 1); refresh.call())
	buttons[1].pressed.connect(func(): selected[0] = mini(maximum, selected[0] + 1); refresh.call())
	buttons[2].pressed.connect(func(): answer.submit(selected[0]))
	buttons[3].pressed.connect(answer.submit.bind(-1))
	refresh.call()
	_set_input_player(p)
	return await _wait_choice_prompt(overlay, answer, allowed)

func _open_philipp_han_play_choice(p: Player) -> void:
	if not _can_use_play_skill(p) or not p.has_philipp_han() or not _skill_active_for_turn(p, "下番") or _play_skill_execution_busy():
		return
	var labels: Array[String] = []
	if p.hand_size() > 0: labels.append("弃一张手牌，登记1番")
	if p.philipp_han_marks > 0: labels.append("弃番回复体力")
	if labels.is_empty(): return
	_detail_popup_root.visible = false
	for child in _detail_popup_root.get_children(): child.queue_free()
	var revision = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	var reset = p.general_reset_revision
	var current = func():
		return revision == turn_manager.get_context_revision() and generation == _dying_lifecycle_generation \
			and _can_use_play_skill(p) and p.has_philipp_han() and _skill_active_for_turn(p, "下番") and reset == p.general_reset_revision
	_set_input_player(p)
	var choice = await _show_choice_popup("【下番】选择操作", labels, current)
	if choice < 0 or not current.call(): return
	if labels[choice] == "弃一张手牌，登记1番":
		await _activate_philipp_han(p)
	else:
		var marks = p.philipp_han_marks
		if marks < 1: return
		var valid = func(): return current.call() and marks == p.philipp_han_marks
		var amount = await _choose_philipp_han_amount(p, true, 1, valid)
		if amount > 0 and valid.call(): await _spend_philipp_han_for_self(p, amount)

func _spend_philipp_han_for_self(p: Player, amount: int) -> bool:
	return await _run_steve_borrowed_effect(p, "下番", _spend_philipp_han_for_self_effect.bind(p, amount))

func _spend_philipp_han_for_self_effect(p: Player, amount: int) -> bool:
	if not _can_use_play_skill(p) or not p.has_philipp_han() or not _skill_active_for_turn(p, "下番") or _play_skill_execution_busy() \
			or amount <= 0 or amount > p.philipp_han_marks:
		return false
	var revision = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	var reset = p.general_reset_revision
	var valid = func():
		return not _game_over and generation == _dying_lifecycle_generation and turn_manager.same_effect_context(revision) \
			and _can_use_play_skill(p) and p.has_philipp_han() and _skill_active_for_turn(p, "下番") \
			and p.general_reset_revision == reset and amount <= p.philipp_han_marks
	var ei_han = await _check_confirmed_skill_ei(p, "下番", valid)
	if ei_han != 0 or not valid.call():
		return false
	p.philipp_han_marks -= amount
	var recipients: Array[Player] = [p]
	var lose_han_heal = func(t: Player) -> int:
		if t.philipp_han_marks < amount: return 0
		t.philipp_han_marks -= amount
		recipients.append(t)
		return 1
	if await _check_tim_breath(p, "下番", [], lose_han_heal) == CHOICE_INVALID \
			or generation != _dying_lifecycle_generation or not turn_manager.same_effect_context(revision) \
			or not _can_use_play_skill(p) or p.general_reset_revision != reset:
		return false
	for body in recipients:
		var before = body.hp
		body.heal(body.philipp_han_healing(amount, true))
		_public_result("%s 的【下番】：弃置%d个番，回复%d点体力" % [body.player_name, amount, body.hp - before])
	_sync_all_ui()
	return true

# ============================
#  I05h：托尼·巴斯基得博【篮球】与【篮球比赛】
# ============================

func _active_tony_owner() -> Player:
	for player in players:
		if is_instance_valid(player) and player.has_tony_basketball():
			return player
	return null

func _active_steve_basketball_owner() -> Player:
	for player in players:
		if is_instance_valid(player) and player.has_steve_borrowed_skill("篮球"):
			return player
	return null

func _has_basketball_gift_skill(player: Player) -> bool:
	return player.has_tony_basketball() or player.has_steve_borrowed_skill("篮球")

func _basketball_marks_from(holder: Player, source: Player) -> int:
	return holder.steve_basketball_marks if source.steve_learning_enabled else holder.basketball_marks

func _spend_basketball_marks(holder: Player, source: Player, amount: int) -> void:
	if source.steve_learning_enabled:
		holder.steve_basketball_marks -= amount
	else:
		holder.basketball_marks -= amount

func _award_basketball_marks(holder: Player, source: Player, amount: int) -> void:
	if source.steve_learning_enabled:
		holder.gain_steve_basketball_marks(amount)
	else:
		holder.gain_basketball_marks(amount, true)

func _clear_steve_basketball_marks() -> void:
	for body in players + unit_registry.active_units():
		body.steve_basketball_marks = 0
		body.playing_steve_basketball = false

func _on_tony_sealed(target: Player) -> void:
	if not is_instance_valid(target) or not target.tony_basketball_enabled or target.general_name != "托尼·巴斯基得博":
		return
	# I05h-Q2b: sealing Tony clears playing_basketball on all other bodies while retaining their marks.
	for p in players:
		if p != target: p.playing_basketball = false
	for u in unit_registry.active_units():
		if u != target: u.playing_basketball = false

func _on_tony_final_death(victim: Player) -> void:
	if not is_instance_valid(victim) or not victim.tony_basketball_enabled or victim.general_name != "托尼·巴斯基得博":
		return
	# I05h-Q2b: Tony's final death clears both playing_basketball and basketball_marks on all other bodies.
	for p in players:
		if p != victim:
			p.playing_basketball = false
			p.basketball_marks = 0
	for u in unit_registry.active_units():
		if u != victim:
			u.playing_basketball = false
			u.basketball_marks = 0

func _tony_give_targets(owner: Player) -> Array[Player]:
	var targets: Array[Player] = []
	if not is_instance_valid(owner) or not _has_basketball_gift_skill(owner):
		return targets
	var anchor = _retained_effect_anchor(owner)
	for body in _character_order_from(owner):
		if body != owner and body.is_alive() and not _is_mountain_body(body) \
				and not _is_kneeling(body) and _can_target_body(owner, body) \
				and _mountain_effect_reaches(anchor, body):
			targets.append(body)
	return targets

func _get_basketball_strike_targets(attacker: Player) -> Array[Player]:
	var targets: Array[Player] = _get_all_alive_targets(attacker)
	for body in unit_registry.active_units():
		if _is_mountain_body(body) and body.is_alive() and _has_damage_target_body(body):
			targets.append(body)
	var filtered: Array[Player] = []
	for t in targets:
		if not mountain_space.ids().is_empty() and ordinary_seat_distance(attacker, t) == LivingTable.UNREACHABLE:
			continue
		if t.effective_armor() != CardData.CardSubType.TENGJIA and not _is_bare_running(t) and not _awake_blocks(t, 1):
			filtered.append(t)
	return filtered

func _can_use_basketball_strike(actor: Player) -> bool:
	return _can_use_play_skill(actor) and not _basketball_strike_sources(actor).is_empty() \
		and not _get_basketball_strike_targets(actor).is_empty()

func _basketball_strike_sources(actor: Player) -> Array[Player]:
	var sources: Array[Player] = []
	for source in [_active_tony_owner(), _active_steve_basketball_owner()]:
		if source != null and _basketball_marks_from(actor, source) > 0 and _skill_active_for_turn(source, "篮球"):
			sources.append(source)
	return sources

func _basketball_match_participants(owner: Player) -> Array[Player]:
	var result: Array[Player] = []
	if not is_instance_valid(owner) or not owner.has_tony_match():
		return result
	var anchor = _retained_effect_anchor(owner)
	for body in _character_order_from(owner):
		if body != owner and body.is_alive() and not _is_mountain_body(body) \
				and not _is_kneeling(body) and not body.philipp_sealed \
				and _can_target_body(owner, body) and _mountain_effect_reaches(anchor, body):
			result.append(body)
	return result

func _can_use_basketball_match(owner: Player) -> bool:
	if not _can_use_play_skill(owner) or not owner.has_tony_match() or not _skill_active_for_turn(owner, "篮球比赛") \
			or _benny_has_skill_loss(owner, "篮球"):
		return false
	if turn_manager.rounds == null or owner.tony_match_round == turn_manager.rounds.round_id:
		return false
	var parts = _basketball_match_participants(owner)
	if parts.is_empty():
		return false
	return parts.all(func(body): return body.playing_basketball)

func _basketball_match_body_eligible(body: Player) -> bool:
	return is_instance_valid(body) and body.is_alive() and not _is_kneeling(body) and not body.philipp_sealed

func _basketball_pass_targets(passer: Player, owner: Player, active_participants: Array) -> Array[Player]:
	var result: Array[Player] = []
	for candidate in active_participants:
		if candidate != passer and candidate != owner and _basketball_match_body_eligible(candidate) \
				and passer.can_attack(candidate) and _can_target_body(passer, candidate):
			result.append(candidate)
	return result

func _choose_basketball_amount(p: Player, target: Player, minimum: int, maximum: int, confirm_label: String, allowed: Callable) -> int:
	var selected = [maximum if minimum == 0 else minimum]
	var answer = ChoicePromptAnswer.new()
	var overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.55)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.z_index = 150
	var column = VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	overlay.add_child(column)
	var label = Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(label)
	var row = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(row)
	var buttons: Array[Button] = []
	for title in ["减少", "增加", confirm_label, "取消"]:
		var button = Button.new()
		button.text = title
		button.custom_minimum_size = Vector2(120, 44)
		row.add_child(button)
		buttons.append(button)
	var refresh = func():
		label.text = "【篮球】将 %d/%d 个篮球标记交给 %s" % [selected[0], maximum, target.player_name]
		buttons[0].disabled = selected[0] <= minimum
		buttons[1].disabled = selected[0] >= maximum
	buttons[0].pressed.connect(func(): selected[0] = maxi(minimum, selected[0] - 1); refresh.call())
	buttons[1].pressed.connect(func(): selected[0] = mini(maximum, selected[0] + 1); refresh.call())
	buttons[2].pressed.connect(func(): answer.submit(selected[0]))
	buttons[3].pressed.connect(answer.submit.bind(-1))
	refresh.call()
	_set_input_player(p)
	return await _wait_choice_prompt(overlay, answer, allowed)

func _choose_basketball_fangtian_targets(actor: Player, candidates: Array[Player], allowed: Callable) -> Array[Player]:
	var chosen: Array[bool] = []
	chosen.resize(candidates.size())
	chosen.fill(false)
	var answer = ChoicePromptAnswer.new()
	var overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.55)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.z_index = 150
	var column = VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	overlay.add_child(column)
	var label = Label.new()
	label.text = "【篮球杀·方天画戟】选择任意数量目标"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(label)
	var grid = GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(grid)
	var confirm_btn = Button.new()
	confirm_btn.text = "确认篮球杀"
	confirm_btn.custom_minimum_size = Vector2(160, 44)
	confirm_btn.disabled = true
	var refresh = func():
		confirm_btn.disabled = not chosen.has(true)
	for i in candidates.size():
		var btn = Button.new()
		btn.text = candidates[i].player_name
		btn.toggle_mode = true
		btn.custom_minimum_size = Vector2(150, 40)
		btn.pressed.connect(func():
			chosen[i] = btn.button_pressed
			refresh.call())
		grid.add_child(btn)
	var actions = HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(actions)
	confirm_btn.pressed.connect(answer.submit.bind(1))
	actions.add_child(confirm_btn)
	var cancel_btn = Button.new()
	cancel_btn.text = "取消"
	cancel_btn.custom_minimum_size = Vector2(120, 44)
	cancel_btn.pressed.connect(answer.submit.bind(-1))
	actions.add_child(cancel_btn)
	_set_input_player(actor)
	var reply = await _wait_choice_prompt(overlay, answer, allowed)
	if reply == CHOICE_INVALID:
		return [null]
	if reply != 1:
		return []
	var result: Array[Player] = []
	for i in candidates.size():
		if chosen[i]: result.append(candidates[i])
	return result

func _open_tony_basketball_play_choice(p: Player) -> void:
	if not _can_use_play_skill(p) or not _has_basketball_gift_skill(p) or _play_skill_execution_busy() \
			or _benny_has_skill_loss(p, "篮球"):
		return
	var labels: Array[String] = []
	if p.hand_size() > 0: labels.append("弃一张手牌，获得1个篮球")
	if _basketball_marks_from(p, p) > 0 and not _tony_give_targets(p).is_empty(): labels.append("交出篮球标记")
	if labels.is_empty(): return
	_detail_popup_root.visible = false
	for child in _detail_popup_root.get_children(): child.queue_free()
	var revision = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	var reset = p.general_reset_revision
	var current = func():
		return revision == turn_manager.get_context_revision() and generation == _dying_lifecycle_generation \
			and _can_use_play_skill(p) and _has_basketball_gift_skill(p) and reset == p.general_reset_revision \
			and not _benny_has_skill_loss(p, "篮球")
	_set_input_player(p)
	var choice = await _show_choice_popup("【篮球】选择操作", labels, current)
	if choice < 0 or not current.call():
		_restore_input_owner()
		return
	if labels[choice] == "弃一张手牌，获得1个篮球":
		await _activate_tony_gain_basketball(p)
	else:
		await _activate_tony_give_basketball(p)

func _activate_tony_gain_basketball(p: Player) -> int:
	return await _run_steve_borrowed_effect(p, "篮球", _activate_tony_gain_basketball_effect.bind(p))

func _activate_tony_gain_basketball_effect(p: Player) -> int:
	if not _can_use_play_skill(p) or not _has_basketball_gift_skill(p) or not _skill_active_for_turn(p, "篮球") or p.hand_size() == 0 or _play_skill_execution_busy():
		return 0
	var lease = {"owner": p, "skill": "tony_gain"}
	_tony_skill_pending = lease
	var generation = _dying_lifecycle_generation
	var revision = turn_manager.get_context_revision()
	var general = p.general_reset_revision
	var current = func():
		return not _game_over and generation == _dying_lifecycle_generation and turn_manager.same_effect_context(revision) \
			and is_same(_tony_skill_pending, lease) and _can_use_play_skill(p) \
			and _has_basketball_gift_skill(p) and p.general_reset_revision == general and _skill_active_for_turn(p, "篮球")
	var intercepted := [false]
	var before_payment = func() -> bool:
		var status = await _check_confirmed_skill_ei(p, "篮球", current)
		intercepted[0] = status == 1
		return status == 0
	var paid = await _select_hand_discard_result(p, 1, false, current, null, "chixiong", STEP_SECONDS, before_payment)
	var result = 0
	if paid == HandDiscardOutcome.PAID and current.call():
		var recipients: Array[Player] = [p]
		var lose_tgain = func(t: Player) -> int:
			recipients.append(t)
			return 1
		if await _check_tim_breath(p, "篮球", [], lose_tgain) == CHOICE_INVALID or not current.call():
			result = CHOICE_INVALID
		else:
			for recipient in recipients:
				_award_basketball_marks(recipient, p, 1)
			_history_event("skill", "%s 发动【篮球】：弃置一张手牌，获得1个【篮球】标记（共%d个）" % [p.player_name, _basketball_marks_from(p, p)], p)
			_sync_all_ui()
			result = 1
	elif paid != HandDiscardOutcome.DECLINED and not intercepted[0]:
		result = CHOICE_INVALID
	if is_same(_tony_skill_pending, lease): _tony_skill_pending = {}
	_restore_input_owner()
	return result

func _activate_tony_give_basketball(p: Player, preset_target: Player = null, preset_amount: int = 0) -> int:
	return await _run_steve_borrowed_effect(p, "篮球", _activate_tony_give_basketball_effect.bind(p, preset_target, preset_amount))

func _activate_tony_give_basketball_effect(p: Player, preset_target: Player = null, preset_amount: int = 0) -> int:
	if not _can_use_play_skill(p) or not _has_basketball_gift_skill(p) or not _skill_active_for_turn(p, "篮球") or _basketball_marks_from(p, p) < 1 or _play_skill_execution_busy():
		return 0
	var targets = _tony_give_targets(p)
	if targets.is_empty(): return 0
	var lease = {"owner": p, "skill": "tony_give"}
	_tony_skill_pending = lease
	var generation = _dying_lifecycle_generation
	var registry_generation = unit_registry.generation()
	var revision = turn_manager.get_context_revision()
	var general = p.general_reset_revision
	var marks_before = _basketball_marks_from(p, p)
	var continuation = func():
		return not _game_over and generation == _dying_lifecycle_generation \
			and registry_generation == unit_registry.generation() \
			and revision == turn_manager.get_context_revision() \
			and is_same(_tony_skill_pending, lease) and _can_use_play_skill(p) \
			and _has_basketball_gift_skill(p) and p.general_reset_revision == general
	var current = func(): return continuation.call() and _basketball_marks_from(p, p) == marks_before
	var result = 0
	var target: Player = preset_target
	var amount: int = preset_amount
	if target == null:
		var labels = targets.map(func(body): return body.player_name)
		var pick_valid = func(): return current.call() and targets == _tony_give_targets(p)
		_set_input_player(p)
		var choice = await _show_sao_reveal_picker(labels, pick_valid, "【篮球】选择交出篮球标记的目标（至少1个）")
		if choice == CHOICE_INVALID or not pick_valid.call():
			result = CHOICE_INVALID
		elif choice >= 0 and choice < targets.size():
			target = targets[choice]
			var amt_valid = func(): return current.call() and _tony_give_targets(p).has(target)
			amount = await _choose_basketball_amount(p, target, 1, marks_before, "确认交球", amt_valid)
			if amount == CHOICE_INVALID or not amt_valid.call():
				result = CHOICE_INVALID
				target = null
	if result != CHOICE_INVALID and target != null and amount >= 1 and amount <= _basketball_marks_from(p, p) \
			and current.call() and _tony_give_targets(p).has(target):
		var ei_give = await _check_confirmed_skill_ei(p, "篮球", current)
		var give_ok = current.call()
		if ei_give != 0 or not give_ok:
			if is_same(_tony_skill_pending, lease): _tony_skill_pending = {}
			_restore_input_owner()
			return 0 if ei_give == 1 else CHOICE_INVALID
		_spend_basketball_marks(p, p, amount)
		var added: Array[Player] = []
		var lose_tgive = func(t: Player) -> int:
			if not _tony_give_targets(p).has(t): return 0
			added.append(t)
			return 1
		if await _check_tim_breath(p, "篮球", [target], lose_tgive) == CHOICE_INVALID \
				or not continuation.call() or not _skill_active_for_turn(p, "篮球"):
			result = CHOICE_INVALID
		else:
			var legal = _tony_give_targets(p)
			if legal.has(target):
				_award_basketball_marks(target, p, amount)
				_history_event("skill", "%s 发动【篮球】：将%d个【篮球】标记交给 %s，使其进入【打球】状态" % [p.player_name, amount, target.player_name], p, [target])
			for recipient in added:
				if legal.has(recipient):
					_award_basketball_marks(recipient, p, 1)
					_public_result("%s 因【呼吸】失败触发【篮球】，获得1个标记并进入打球" % recipient.player_name)
			_sync_all_ui()
			result = 1
	if is_same(_tony_skill_pending, lease): _tony_skill_pending = {}
	_restore_input_owner()
	return result

func _perform_basketball_strike(actor: Player, preset_targets: Array = []) -> int:
	return await _run_steve_borrowed_effect(actor, "篮球", _perform_basketball_strike_effect.bind(actor, preset_targets))

func _perform_basketball_strike_effect(actor: Player, preset_targets: Array = []) -> int:
	if not _can_use_basketball_strike(actor) or _play_skill_execution_busy():
		return 0
	var candidates = _get_basketball_strike_targets(actor)
	if candidates.is_empty(): return 0
	var lease = {"owner": actor, "skill": "basketball_strike"}
	_tony_skill_pending = lease
	var generation = _dying_lifecycle_generation
	var registry_generation = unit_registry.generation()
	var revision = turn_manager.get_context_revision()
	var general = actor.general_reset_revision
	var sources = _basketball_strike_sources(actor)
	var mark_source: Player = sources[0]
	if sources.size() > 1 and _is_human(actor):
		var source_valid = func(): return not _game_over and generation == _dying_lifecycle_generation \
			and registry_generation == unit_registry.generation() and revision == turn_manager.get_context_revision() \
			and is_same(_tony_skill_pending, lease) and actor.general_reset_revision == general \
			and _can_use_play_skill(actor) and sources == _basketball_strike_sources(actor)
		var labels = sources.map(func(source): return "使用 %s 来源的篮球标记" % source.player_name)
		_set_input_player(actor)
		var choice = await _show_choice_popup("【篮球杀】选择标记来源", labels, source_valid)
		var valid_choice = source_valid.call()
		if choice < 0 or not valid_choice:
			if is_same(_tony_skill_pending, lease): _tony_skill_pending = {}
			_restore_input_owner()
			return CHOICE_INVALID if choice == CHOICE_INVALID or not valid_choice else 0
		mark_source = sources[choice]
	var marks_before = _basketball_marks_from(actor, mark_source)
	var play_valid = func():
		return not _game_over and generation == _dying_lifecycle_generation \
			and registry_generation == unit_registry.generation() \
			and turn_manager.same_effect_context(revision) and _can_use_basketball_strike(actor) \
			and actor.general_reset_revision == general and _basketball_strike_sources(actor).has(mark_source) \
			and _basketball_marks_from(actor, mark_source) == marks_before
	var current = func():
		return is_same(_tony_skill_pending, lease) and revision == turn_manager.get_context_revision() and play_valid.call()
	var chosen_targets: Array[Player] = []
	var result = 0
	if not preset_targets.is_empty():
		var multi = actor.effective_weapon() == CardData.CardSubType.FANGTIAN_HALBERD
		if not multi and preset_targets.size() > 1:
			if is_same(_tony_skill_pending, lease): _tony_skill_pending = {}
			return 0
		for t in preset_targets:
			if candidates.has(t) and not chosen_targets.has(t):
				chosen_targets.append(t)
		if chosen_targets.size() != preset_targets.size():
			if is_same(_tony_skill_pending, lease): _tony_skill_pending = {}
			return 0
	elif _is_human(actor):
		var pick_valid = func(): return current.call() and candidates == _get_basketball_strike_targets(actor)
		if actor.effective_weapon() == CardData.CardSubType.FANGTIAN_HALBERD:
			var picked = await _choose_basketball_fangtian_targets(actor, candidates, pick_valid)
			if picked.size() == 1 and picked[0] == null:
				result = CHOICE_INVALID
			elif not pick_valid.call():
				result = CHOICE_INVALID
			else:
				chosen_targets = picked
		else:
			var labels = candidates.map(func(body): return body.player_name)
			_set_input_player(actor)
			var choice = await _show_sao_reveal_picker(labels, pick_valid, "【篮球杀】弃1个篮球标记，选择无距离限制的杀目标")
			if choice == CHOICE_INVALID or not pick_valid.call():
				result = CHOICE_INVALID
			elif choice >= 0 and choice < candidates.size():
				chosen_targets.append(candidates[choice])
	if result == CHOICE_INVALID or chosen_targets.is_empty():
		if is_same(_tony_skill_pending, lease): _tony_skill_pending = {}
		_restore_input_owner()
		return result
	if not current.call():
		if is_same(_tony_skill_pending, lease): _tony_skill_pending = {}
		_restore_input_owner()
		return CHOICE_INVALID
	# Release play-skill lease before strike resolution so nested rescue/response skills run normally.
	if is_same(_tony_skill_pending, lease): _tony_skill_pending = {}
	var confirmed = func():
		if not play_valid.call():
			return false
		var legal_targets = _get_basketball_strike_targets(actor)
		return chosen_targets.all(func(target): return legal_targets.has(target))
	var ei_bs = await _check_confirmed_skill_ei(actor, "篮球", confirmed, mark_source)
	if ei_bs != 0 or not confirmed.call():
		_restore_input_owner()
		return 0 if ei_bs == 1 else CHOICE_INVALID
	_spend_basketball_marks(actor, mark_source, 1)
	var lose_bstrike = func(t: Player) -> int:
		if _get_basketball_strike_targets(actor).has(t) and not chosen_targets.has(t):
			chosen_targets.append(t)
			return 1
		return 0
	if await _check_tim_breath(actor, "篮球", chosen_targets, lose_bstrike) == CHOICE_INVALID:
		_restore_input_owner()
		return CHOICE_INVALID
	var card = CardBase.create(CardData.CardSubType.STRIKE)
	var rage = _rage_bonus(actor)
	var base_damage = 1 + actor.consume_wine_bonus() + rage
	var action = _record_card_action(actor, card, CardActionEvent.Kind.USE, false, true, chosen_targets)
	_history_event("skill", "%s 弃置1个【篮球】标记，视为使用额外无距离【杀】" % actor.player_name, actor, chosen_targets)
	if await _before_philipp_english(action, action.sub_type, chosen_targets, base_damage) == CHOICE_INVALID \
			or await _before_heinrich_card_effect(action, action.sub_type) == CHOICE_INVALID \
			or await _record_strike_played(actor) == CHOICE_INVALID or _game_over \
			or generation != _dying_lifecycle_generation or revision != turn_manager.get_context_revision():
		_abandon_card_actions([action])
		_restore_input_owner()
		return CHOICE_INVALID
	_sync_all_ui()
	var dealt_any := false
	for target in chosen_targets:
		if _game_over: break
		if not is_instance_valid(target) or not target.is_alive(): continue
		var records: Array = []
		var dealt = await _execute_single_strike(actor, target, card, CardData.CardSubType.STRIKE, EffectChain.DamageType.PHYSICAL, base_damage, false, chosen_targets, true, action.philipp_unrespondable, records, rage)
		if (dealt is int and dealt == CHOICE_INVALID) or generation != _dying_lifecycle_generation or revision != turn_manager.get_context_revision():
			_abandon_card_actions([action])
			_restore_input_owner()
			return CHOICE_INVALID
		if dealt:
			dealt_any = true
			if not records.is_empty():
				var final_rec: DamageRecord = records[0]
				var victim: Player = final_rec.target
				# I05h-Q3: actual injured non-mountain character gains 1 basketball mark and enters playing_basketball.
				if final_rec.dealt_damage() and _has_basketball_gift_skill(mark_source) and is_instance_valid(victim) \
						and not victim.is_dead() and not victim.unit_disappeared and not _is_mountain_body(victim):
					_award_basketball_marks(victim, mark_source, 1)
					_public_result("%s 因【篮球】杀受伤，获得1个【篮球】标记并进入【打球】状态" % victim.player_name)
	if dealt_any and not _game_over:
		if generation != _dying_lifecycle_generation or revision != turn_manager.get_context_revision() \
				or await _try_calamity_transfer(actor) == CHOICE_INVALID:
			_abandon_card_actions([action])
			_restore_input_owner()
			return CHOICE_INVALID
	_complete_card_actions([action])
	_sync_all_ui()
	_restore_input_owner()
	return 1

func _perform_basketball_match(owner: Player) -> int:
	if not _can_use_basketball_match(owner) or _play_skill_execution_busy():
		return 0
	for child in _detail_popup_root.get_children(): child.queue_free()
	_detail_popup_root.visible = false
	var ei_tm = await _check_confirmed_skill_ei(owner, "篮球比赛", func(): return _can_use_basketball_match(owner))
	if ei_tm != 0: return CHOICE_INVALID if ei_tm == CHOICE_INVALID else 0
	if not _can_use_basketball_match(owner): return 0
	var participants = _basketball_match_participants(owner)
	var lease = {"owner": owner, "skill": "tony_match"}
	_tony_skill_pending = lease
	var generation = _dying_lifecycle_generation
	var revision = turn_manager.get_context_revision()
	var round_id = turn_manager.rounds.round_id
	owner.tony_match_round = round_id
	if await _check_tim_breath(owner, "篮球比赛", participants) == CHOICE_INVALID:
		if is_same(_tony_skill_pending, lease): _tony_skill_pending = {}
		_restore_input_owner()
		return CHOICE_INVALID
	var frame_valid = func():
		return not _game_over and generation == _dying_lifecycle_generation \
			and revision == turn_manager.get_context_revision() \
			and is_same(_tony_skill_pending, lease) and players.has(owner)
	_history_event("skill", "%s 发动【篮球比赛】" % owner.player_name, owner, participants)
	var result = 1
	# Step 1 (I05h-Q6b): Peter may opt out at the start of the match (retains original marks & playing state).
	# The match always affects Tony (+2 marks) plus all eligible participants, so audience includes Tony (size >= 2).
	var match_audience: Array[Player] = [owner]
	match_audience.append_array(participants)
	var active_participants: Array[Player] = []
	for body in participants:
		if not frame_valid.call():
			result = CHOICE_INVALID
			break
		var immune = await _peter_ignore_effect(body, match_audience, "basketball_match", frame_valid, true)
		if immune == CHOICE_INVALID:
			result = CHOICE_INVALID
			break
		if immune == 1:
			continue
		active_participants.append(body)
	if result == CHOICE_INVALID or not frame_valid.call():
		if is_same(_tony_skill_pending, lease): _tony_skill_pending = {}
		_restore_input_owner()
		return CHOICE_INVALID
	# Step 2 (Revised skill + Q5b): Tony gains 2 marks; each active participant gains 1 mark.
	owner.gain_basketball_marks(2, true)
	for body in active_participants:
		if _basketball_match_body_eligible(body):
			body.gain_basketball_marks(1, true)
	_sync_all_ui()
	# Step 3 (Q5/Q5b): Tony may pass 0..all marks to one active participant.
	if not active_participants.is_empty() and owner.is_alive() and owner.basketball_marks > 0:
		var pass_target: Player = null
		var pass_amount := 0
		var owner_eligible_targets = func():
			return active_participants.filter(func(body): return _basketball_match_body_eligible(body) and _can_target_body(owner, body))
		if _is_human(owner):
			var owner_remaining: Array = [STEP_SECONDS]
			while true:
				if not frame_valid.call() or not owner.is_alive():
					result = CHOICE_INVALID
					break
				var live_targets = owner_eligible_targets.call()
				if live_targets.is_empty():
					break
				var labels = live_targets.map(func(body): return body.player_name)
				var pick_valid = func(): return frame_valid.call() and owner.is_alive() and live_targets == owner_eligible_targets.call()
				_set_input_player(owner)
				var idx = await _show_sao_reveal_picker(labels, pick_valid, "【篮球比赛】选择交球目标（取消则不传，保留全部标记）", true, owner_remaining[0], owner_remaining)
				if not frame_valid.call() or not owner.is_alive():
					result = CHOICE_INVALID
					break
				var refreshed_targets = owner_eligible_targets.call()
				if idx == CHOICE_INVALID:
					if refreshed_targets != live_targets:
						if owner_remaining[0] <= 0.0:
							break
						continue
					result = CHOICE_INVALID
					break
				if idx < 0 or idx >= live_targets.size():
					break
				var chosen_target: Player = live_targets[idx]
				if not refreshed_targets.has(chosen_target):
					continue
				var max_marks = owner.basketball_marks
				var amt_valid = func(): return frame_valid.call() and owner.is_alive() and _basketball_match_body_eligible(chosen_target) and _can_target_body(owner, chosen_target) and owner.basketball_marks == max_marks
				var chosen_amt = await _choose_basketball_amount(owner, chosen_target, 0, max_marks, "确认交球", amt_valid)
				if not frame_valid.call() or not owner.is_alive() or owner.basketball_marks != max_marks:
					result = CHOICE_INVALID
					break
				if chosen_amt == CHOICE_INVALID:
					if not (_basketball_match_body_eligible(chosen_target) and _can_target_body(owner, chosen_target)):
						continue
					result = CHOICE_INVALID
					break
				if chosen_amt > 0 and _basketball_match_body_eligible(chosen_target) and _can_target_body(owner, chosen_target):
					pass_target = chosen_target
					pass_amount = chosen_amt
				break
		else:
			var live_targets = owner_eligible_targets.call()
			var keys = live_targets.map(func(body): return TargetIdentity.key_for(players, unit_registry, body))
			var decision = TonyPolicy.choose_match_initial_pass(_ai_observation(owner), keys, owner.basketball_marks)
			if decision.index >= 0 and decision.index < live_targets.size() and decision.amount > 0:
				pass_target = live_targets[decision.index]
				pass_amount = mini(int(decision.amount), owner.basketball_marks)
		if result == CHOICE_INVALID:
			if is_same(_tony_skill_pending, lease): _tony_skill_pending = {}
			_restore_input_owner()
			return CHOICE_INVALID
		if pass_target != null and pass_amount > 0 and owner.basketball_marks >= pass_amount and _basketball_match_body_eligible(pass_target) and _can_target_body(owner, pass_target):
			owner.basketball_marks -= pass_amount
			pass_target.basketball_marks += pass_amount
			_public_result("%s 在【篮球比赛】中将 %d 个【篮球】交给 %s" % [owner.player_name, pass_amount, pass_target.player_name])
			_sync_all_ui()
	# Step 4 (Q5/Q5b): Starting from Tony's next seat, each active participant MUST pass ALL marks
	# to a pure-distance<=1 active participant (excluding Tony); if none, stays on self; timeout passes randomly.
	for passer in active_participants:
		var pass_remaining: Array = [STEP_SECONDS]
		while true:
			if not frame_valid.call():
				result = CHOICE_INVALID
				break
			if not _basketball_match_body_eligible(passer) or passer.basketball_marks <= 0:
				break
			var legal = _basketball_pass_targets(passer, owner, active_participants)
			if legal.is_empty():
				_public_result("%s 攻击范围内没有可传球目标，%d 个【篮球】停留在自己头上" % [passer.player_name, passer.basketball_marks])
				break
			var recipient: Player = null
			if _is_human(passer):
				var labels = legal.map(func(body): return body.player_name)
				var marks_snap = passer.basketball_marks
				var pass_valid = func():
					return frame_valid.call() and _basketball_match_body_eligible(passer) \
						and passer.basketball_marks == marks_snap \
						and legal == _basketball_pass_targets(passer, owner, active_participants)
				_set_input_player(passer)
				var reply = await _show_sao_reveal_picker(labels, pass_valid,
					"【篮球比赛】%s 必须将全部 %d 个【篮球】传给攻击范围内的参赛角色" % [passer.player_name, marks_snap],
					false, pass_remaining[0], pass_remaining)
				if not frame_valid.call():
					result = CHOICE_INVALID
					break
				if not _basketball_match_body_eligible(passer) or passer.basketball_marks != marks_snap:
					break
				# Re-validate current legal pass targets for BOTH confirm and timeout (e.g. Bruce knelt mid-prompt).
				var current_legal = _basketball_pass_targets(passer, owner, active_participants)
				if reply == CHOICE_INVALID:
					if current_legal != legal:
						if pass_remaining[0] <= 0.0:
							if current_legal.is_empty():
								_public_result("%s 攻击范围内没有可传球目标，%d 个【篮球】停留在自己头上" % [passer.player_name, passer.basketball_marks])
								break
							recipient = current_legal[randi() % current_legal.size()]
						else:
							continue
					else:
						result = CHOICE_INVALID
						break
				elif reply == -1:
					# Q5 timeout default: random target from RE-VALIDATED current_legal.
					if current_legal.is_empty():
						_public_result("%s 攻击范围内没有可传球目标，%d 个【篮球】停留在自己头上" % [passer.player_name, passer.basketball_marks])
						break
					recipient = current_legal[randi() % current_legal.size()]
				elif reply >= 0 and reply < legal.size():
					var picked: Player = legal[reply]
					if not current_legal.has(picked):
						continue
					recipient = picked
				else:
					break
			else:
				var keys = legal.map(func(body): return TargetIdentity.key_for(players, unit_registry, body))
				var chosen_idx = TonyPolicy.choose_match_forced_pass(_ai_observation(passer), keys)
				var current_legal = _basketball_pass_targets(passer, owner, active_participants)
				if chosen_idx >= 0 and chosen_idx < legal.size() and current_legal.has(legal[chosen_idx]):
					recipient = legal[chosen_idx]
			if recipient != null and _basketball_pass_targets(passer, owner, active_participants).has(recipient) and passer.basketball_marks > 0:
				var moved = passer.basketball_marks
				passer.basketball_marks = 0
				recipient.basketball_marks += moved
				_public_result("%s 将全部 %d 个【篮球】传给了 %s" % [passer.player_name, moved, recipient.player_name])
				_sync_all_ui()
			break
		if result == CHOICE_INVALID:
			break
	if result == CHOICE_INVALID or not frame_valid.call():
		if is_same(_tony_skill_pending, lease): _tony_skill_pending = {}
		_restore_input_owner()
		return CHOICE_INVALID
	# Step 5 (Q6): Simultaneously clear playing_basketball and discard all basketball marks on
	# all active participants (Tony keeps his remaining marks), snapshotting X before damage.
	var snapshots: Array[Dictionary] = []
	for body in active_participants:
		if not is_instance_valid(body): continue
		var x = body.basketball_marks
		body.playing_basketball = false
		body.basketball_marks = 0
		snapshots.append({"body": body, "damage": x})
	_sync_all_ui()
	# Step 6: Deal X damage sequentially from Tony's next seat (TIME-04 dead source becomes sourceless).
	for entry in snapshots:
		if not frame_valid.call():
			result = CHOICE_INVALID
			break
		if _game_over:
			break
		var victim: Player = entry.body
		var dmg: int = int(entry.damage)
		if dmg <= 0 or not is_instance_valid(victim) or not victim.is_alive():
			continue
		var source: Player = owner if is_instance_valid(owner) and not owner.is_dead() else null
		var dmg_res = await _deal_damage_result(source, victim, dmg, EffectChain.DamageType.PHYSICAL)
		if dmg_res.invalidated:
			result = CHOICE_INVALID
			break
	if is_same(_tony_skill_pending, lease): _tony_skill_pending = {}
	_sync_all_ui()
	_restore_input_owner()
	if result == 1 and owner.is_dead() and not _game_over and generation == _dying_lifecycle_generation \
			and revision == turn_manager.get_context_revision() and turn_manager.current_phase == TurnManager.Phase.PLAY and _play_actor() == owner:
		turn_manager.advance_phase()
	return result

func _ai_tony_actions(p: Player, observation: Dictionary) -> Array:
	var choices: Array = []
	if _is_human(p) or not _can_use_play_skill(p) or _play_skill_execution_busy():
		return choices
	if _can_use_basketball_match(p):
		var parts = _basketball_match_participants(p)
		var keys = parts.map(func(body): return TargetIdentity.key_for(players, unit_registry, body))
		if TonyPolicy.should_start_match(observation, keys):
			choices.append({"skill": "tony_match", "sub": -1, "target": -1, "priority": 105,
				"owner_epoch": p.general_reset_revision})
	if _has_basketball_gift_skill(p):
		var give_targets = _tony_give_targets(p)
		if not give_targets.is_empty():
			var keys = give_targets.map(func(body): return TargetIdentity.key_for(players, unit_registry, body))
			var pick = TonyPolicy.choose_give_target(observation, keys)
			if pick >= 0:
				if _basketball_marks_from(p, p) > 0:
					choices.append({"skill": "tony_give", "recipient": keys[pick], "amount": 1, "sub": -1,
						"target": -1, "priority": 92, "owner_epoch": p.general_reset_revision})
				elif p.hand_size() > 1:
					choices.append({"skill": "tony_gain", "sub": -1, "target": -1, "priority": 88,
						"owner_epoch": p.general_reset_revision})
	if _can_use_basketball_strike(p):
		var strike_targets = _get_basketball_strike_targets(p)
		var keys = strike_targets.map(func(body): return TargetIdentity.key_for(players, unit_registry, body))
		var multi = p.effective_weapon() == CardData.CardSubType.FANGTIAN_HALBERD
		var chosen = TonyPolicy.choose_strike_targets(observation, keys, multi)
		if not chosen.is_empty():
			choices.append({"skill": "basketball_strike", "targets": chosen, "sub": -1, "target": -1,
				"priority": 115 if p.wine_stacks > 0 else 85, "owner_epoch": p.general_reset_revision})
	return choices

func _ai_tony_action_current(p: Player, action: Dictionary) -> bool:
	var expected = action.duplicate()
	expected.erase("actor")
	expected.erase("revision")
	expected.erase("phase")
	return _ai_tony_actions(p, _ai_observation(p)).has(expected)

# ============================
#  I05k: 克莉丝汀·艾（【有容】/【èi】）
# ============================

func _skill_active_for_turn(p: Player, skill_id: String) -> bool:
	if not is_instance_valid(p) or turn_manager == null:
		return false
	return not p.is_skill_disabled_by_ei(skill_id, turn_manager.turn_id) and not _benny_has_skill_loss(p, skill_id)

func _try_benny_slander(record: DamageRecord) -> int:
	return await _run_steve_borrowed_effect(record.source, "恶意中伤他人", _try_benny_slander_effect.bind(record))

func _try_benny_slander_effect(record: DamageRecord) -> int:
	if not record.dealt_damage() or record.smoking_hp_protected: return 0
	var source = record.source
	var target = record.target
	if not _has_character_body(source) or not source.has_benny_slander():
		return 0
	# The private window currently supports the complete choices for these
	# targets. Do not offer a narrowed mandatory menu for the rest of the roster.
	if not _has_character_body(target) or not BENNY_SKILL_LOSS_TARGETS.has(target.general_name):
		return 0
	var revision = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	var source_reset = source.general_reset_revision
	var target_reset = target.general_reset_revision
	var valid = func():
		return not _game_over and generation == _dying_lifecycle_generation and turn_manager.same_effect_context(revision) \
			and _has_character_body(source) and source.is_alive() and source.general_reset_revision == source_reset \
			and source.has_benny_slander() and _skill_active_for_turn(source, "恶意中伤他人") \
			and _has_character_body(target) and target.is_alive() and target.general_reset_revision == target_reset \
			and target.max_hp > 0 and source.benny_damage_count(target) >= 2
	if not valid.call(): return 0
	var confirm: int
	if _is_human(source):
		_set_input_player(source)
		confirm = await _show_choice_popup("【恶意中伤他人】是否对 %s 发动？" % target.player_name, ["发动"], valid)
	else:
		confirm = await _choose_ai_response(source, "benny_slander", [0], {"targets": [target.seat_index]})
	if confirm == CHOICE_INVALID or not valid.call(): return CHOICE_INVALID
	if confirm < 0: return 0
	var intercepted = await _check_confirmed_skill_ei(source, "恶意中伤他人", valid)
	if intercepted == 1: return 0
	if intercepted == CHOICE_INVALID or not valid.call(): return CHOICE_INVALID
	var skills = _benny_supported_skill_losses(target)
	var selected := 0
	if _is_human(target) and not target.philipp_sealed:
		var options = ["失去1点体力上限"]
		options.append_array(skills.map(func(skill_id): return "暂失【%s】" % skill_id))
		var choice_valid = func(): return valid.call() and _benny_supported_skill_losses(target) == skills
		_set_input_player(target)
		selected = await _show_choice_popup("【恶意中伤他人】请选择一项", options, choice_valid, false)
		if selected == CHOICE_INVALID or not choice_valid.call(): return CHOICE_INVALID
	elif not skills.is_empty():
		selected = 1
	# BN-Q11: the target cannot cancel; expiry chooses max HP loss.
	var lost = "" if selected <= 0 else skills[selected - 1]
	var lost_borrowed_sao = lost == "学习" and target.has_steve_borrowed_skill("苕")
	if not _commit_benny_slander_choice(source, target, lost): return CHOICE_INVALID
	var outcome = "失去1点体力上限" if lost.is_empty() else "暂失【%s】" % lost
	_public_result("%s 发动【恶意中伤他人】，%s %s" % [source.player_name, target.player_name, outcome])
	if lost == "苕" or lost_borrowed_sao:
		var declaration_valid = func():
			return not _game_over and generation == _dying_lifecycle_generation and turn_manager.same_effect_context(revision) \
				and _has_character_body(target) and target.is_alive() and target.general_reset_revision == target_reset \
				and _benny_has_skill_loss(target, lost)
		if await _declare_hidden_slots_after_sao_loss(target, declaration_valid) == CHOICE_INVALID:
			return CHOICE_INVALID
	if target.max_hp == 0 and await _resolve_dying(target, source, "benny_zero_max_hp") == CHOICE_INVALID:
		return CHOICE_INVALID
	if await _check_tim_breath(source, "恶意中伤他人", [target], _tim_breath_slander_lose) == CHOICE_INVALID:
		return CHOICE_INVALID
	return 1

func _benny_has_skill_loss(target: Player, skill_id: String) -> bool:
	return _benny_skill_losses.get(target, {}).has(skill_id)

func _benny_supported_skill_losses(target: Player) -> Array[String]:
	var candidates: Array[String] = []
	if target.philipp_sealed:
		return candidates
	candidates.assign(BENNY_SKILL_LOSS_TARGETS.get(target.general_name, []))
	if target.general_name == "史蒂芬·彼特先斯" and target.awoken and STEPHEN_AWAKENED_IMMUNITIES.has(target.awake_choice):
		candidates.append(STEPHEN_AWAKENED_IMMUNITIES[target.awake_choice])
	return candidates.filter(func(skill_id): return not _benny_has_skill_loss(target, skill_id))

func _commit_benny_slander_choice(source: Player, target: Player, lost_skill: String) -> bool:
	if _game_over or not _has_character_body(source) or not source.is_alive() \
			or not _has_character_body(target) or not target.is_alive() \
			or not _skill_active_for_turn(source, "恶意中伤他人") \
			or not source.has_benny_slander() or source.benny_damage_count(target) < 2:
		return false
	if lost_skill.is_empty():
		if target.max_hp <= 0: return false
	elif not _apply_benny_skill_loss(target, lost_skill):
		return false
	source.consume_benny_slander(target)
	if lost_skill.is_empty():
		target.max_hp -= 1
		target.hp = mini(target.hp, target.max_hp)
	_sync_all_ui()
	return true

# Only call after the Slander use committed.
func _apply_benny_skill_loss(target: Player, skill_id: String) -> bool:
	var anchor = _phase_actor(turn_manager.current_player_idx)
	if not _has_character_body(anchor) or not _has_character_body(target) or not _benny_supported_skill_losses(target).has(skill_id):
		return false
	var position := -1
	if players.has(anchor) and turn_manager.rounds != null:
		position = turn_manager.rounds.space_order().find(anchor.seat_index)
	var skills: Dictionary = _benny_skill_losses.get(target, {})
	skills[skill_id] = {"actor": anchor, "position": position, "start_turn": turn_manager.turn_id,
		"follow_slot": anchor.general_name == "桑尼·泰姆"}
	_benny_skill_losses[target] = skills
	return true

func _expire_benny_skill_losses(actor: Player) -> void:
	if _benny_skill_losses.is_empty(): return
	var ledger = turn_manager.rounds
	# The confirmed path uses a normal START. Extra turns and skipped turns
	# need a separate ruling before this private capability is opened.
	if ledger == null or ledger.current().get("kind", -1) != RoundLedger.Kind.ORDINARY: return
	var position = -1 if not turn_manager.current_unit_id.is_empty() else ledger.space_order().find(actor.seat_index)
	for target in _benny_skill_losses.keys():
		var skills: Dictionary = _benny_skill_losses[target]
		for skill_id in skills.keys():
			var expiry: Dictionary = skills[skill_id]
			if expiry.start_turn == turn_manager.turn_id: continue
			var by_slot = expiry.position >= 0 and (expiry.follow_slot or expiry.actor.is_dead())
			var reached = position == expiry.position if by_slot else expiry.actor == actor
			if by_slot and not reached and position >= 0:
				var seats = ledger.space_order()
				# Dead seats are traversed without their own START. Expire immediately
				# before the next actual START when its traversal passed the slot.
				var origin = turn_manager.ordinary_origin
				if origin is int and players[seats[expiry.position]].is_dead():
					var previous = seats.find(origin)
					if previous >= 0:
						var slot_step = posmod(expiry.position - previous, seats.size())
						var actor_step = posmod(position - previous, seats.size())
						reached = slot_step > 0 and slot_step < actor_step
			if reached: skills.erase(skill_id)
		if skills.is_empty(): _benny_skill_losses.erase(target)

func _benny_follower_candidates(source: Player) -> Array[Player]:
	if not _can_use_play_skill(source) or not source.has_benny_follower_skill() \
			or not _skill_active_for_turn(source, "信徒") or source.hand_size() < 1:
		return []
	return _character_targets(source).filter(func(target): return _paid_skill_target_allowed(source, target))

func _perform_benny_follower(source: Player, ai_target: Player = null) -> int:
	return await _run_steve_borrowed_effect(source, "信徒", _perform_benny_follower_effect.bind(source, ai_target))

func _perform_benny_follower_effect(source: Player, ai_target: Player = null) -> int:
	if _play_skill_execution_busy(): return 0
	var candidates = _benny_follower_candidates(source)
	if candidates.is_empty(): return 0
	var lifecycle = _dying_lifecycle_generation
	var revision = turn_manager.get_context_revision()
	var source_reset = source.general_reset_revision
	var active_play = func():
		return _can_use_play_skill(source) and lifecycle == _dying_lifecycle_generation \
			and turn_manager.same_effect_context(revision) and source.general_reset_revision == source_reset
	var valid = func():
		return active_play.call() and source.has_benny_follower_skill() and _skill_active_for_turn(source, "信徒")
	for child in _detail_popup_root.get_children(): child.queue_free()
	_detail_popup_root.hide()
	var target = ai_target
	if _is_human(source):
		_set_input_player(source)
		var labels = candidates.map(func(body): return "对%s施加【信徒】" % body.player_name)
		var selected = await _show_choice_popup("【信徒】选择一名角色", labels, valid, true, STEP_SECONDS, [], true)
		if selected == CHOICE_INVALID or not valid.call(): return CHOICE_INVALID
		if selected < 0: return 0
		target = candidates[selected]
	elif not candidates.has(target):
		return 0
	if not _paid_skill_target_allowed(source, target): return CHOICE_INVALID
	var target_reset = target.general_reset_revision
	var current = func():
		return valid.call() and _paid_skill_target_allowed(source, target) and target.general_reset_revision == target_reset
	var intercepted := [false]
	var before_payment = func() -> bool:
		var result = await _check_confirmed_skill_ei(source, "信徒", current)
		intercepted[0] = result == 1
		return result == 0
	var paid = await _select_hand_discard_result(source, 1, false, current, null, "chixiong", STEP_SECONDS, before_payment)
	if paid != HandDiscardOutcome.PAID:
		return 0 if intercepted[0] or paid == HandDiscardOutcome.DECLINED else CHOICE_INVALID
	var targets: Array[Player] = [target]
	var lose_bf = func(t: Player) -> int:
		if not _paid_skill_target_allowed(source, t): return 0
		targets.append(t)
		return 1
	if await _check_tim_breath(source, "信徒", targets, lose_bf) == CHOICE_INVALID or not active_play.call(): return CHOICE_INVALID
	for body in targets:
		if not _paid_skill_target_allowed(source, body): continue
		if body == target and body.general_reset_revision != target_reset: continue
		if not _benny_followers.has(body):
			_benny_followers[body] = source
			_public_result("%s 使 %s 进入【信徒】状态" % [source.player_name, body.player_name])
		else:
			_public_result("%s 已是【信徒】，本次施加无效果" % body.player_name)
	_sync_all_ui()
	return 1


func _benny_speech_candidates(source: Player) -> Array[Player]:
	if not _can_use_play_skill(source) or not source.has_benny_speech_skill() or not _skill_active_for_turn(source, "科学演讲") \
			or turn_manager.phase_skill_used("benny_speech", source.seat_index):
		return []
	var others = players.filter(func(body): return body != source and body.is_alive())
	var followers = others.filter(func(body): return _benny_followers.get(body) == source)
	if 2 * followers.size() <= others.size(): return []
	# BN-Q13: only living player followers can be selected for Speech.
	return followers.filter(func(body): return _paid_skill_target_allowed(source, body))

func _perform_benny_speech(source: Player, ai_target: Player = null) -> int:
	return await _run_steve_borrowed_effect(source, "科学演讲", _perform_benny_speech_effect.bind(source, ai_target))

func _perform_benny_speech_effect(source: Player, ai_target: Player = null) -> int:
	if _play_skill_execution_busy(): return 0
	var candidates = _benny_speech_candidates(source)
	if candidates.is_empty(): return 0
	var revision = turn_manager.get_context_revision()
	var reset = source.general_reset_revision
	var current = func(): return _paid_skill_rps_valid(source, null, revision) and source.general_reset_revision == reset
	var valid = func(): return current.call() and source.has_benny_speech_skill() and _skill_active_for_turn(source, "科学演讲")
	var target = ai_target
	if _is_human(source):
		_set_input_player(source)
		var labels = candidates.map(func(body): return "对%s发动【科学演讲】" % body.player_name)
		var chosen = await _show_choice_popup("【科学演讲】选择一名信徒", labels, valid, true, STEP_SECONDS, [], true)
		if chosen == CHOICE_INVALID or not valid.call(): return CHOICE_INVALID
		if chosen < 0: return 0
		target = candidates[chosen]
	elif not candidates.has(target):
		return 0
	var intercepted = await _check_confirmed_skill_ei(source, "科学演讲", valid)
	if intercepted == 1: return 0
	if intercepted == CHOICE_INVALID or not valid.call(): return CHOICE_INVALID
	if not _benny_speech_candidates(source).has(target): return CHOICE_INVALID
	var target_reset = target.general_reset_revision
	var round_valid = func():
		return valid.call() and _paid_skill_target_allowed(source, target) and target.general_reset_revision == target_reset
	var borrowed = source.has_steve_borrowed_skill("科学演讲")
	turn_manager.set_phase_skill_used("benny_speech", true, source.seat_index)
	var speech_targets: Array[Player] = [target]
	_benny_followers.erase(target)
	_public_result("%s 对 %s 发动【科学演讲】" % [source.player_name, target.player_name])
	var lose_sp = func(t: Player) -> int:
		if _benny_followers.get(t) != source or not _paid_skill_target_allowed(source, t): return 0
		_benny_followers.erase(t)
		if not speech_targets.has(t): speech_targets.append(t)
		return 1
	if await _check_tim_breath(source, "科学演讲", speech_targets, lose_sp) == CHOICE_INVALID or not current.call():
		return CHOICE_INVALID
	if borrowed and source.steve_learned_skill != "科学演讲":
		# UB-Q33: the paid activation ends without a Speech contest.
		_sync_all_ui()
		return 1
	if not valid.call(): return CHOICE_INVALID
	for sp_t in speech_targets:
		if not is_instance_valid(sp_t) or not sp_t.is_alive() or not _paid_skill_target_allowed(source, sp_t): continue
		var sp_reset = sp_t.general_reset_revision
		var sp_valid = func(): return valid.call() and _paid_skill_target_allowed(source, sp_t) and sp_t.general_reset_revision == sp_reset
		var result = await _do_ping_dian(source, sp_t, sp_valid)
		if result == RPS_INVALID or not sp_valid.call(): return CHOICE_INVALID
		if result == RPS_LOSE:
			_clear_benny_followers_owned_by(source)
			break
		else:
			sp_t.hp = 0
			_sync_all_ui()
			if await _resolve_dying(sp_t, source, "benny_speech") == CHOICE_INVALID: return CHOICE_INVALID
	_sync_all_ui()
	return 1

func _clear_benny_followers_for_death(body: Player) -> void:
	_benny_followers.erase(body)
	_clear_benny_followers_owned_by(body)

func _clear_benny_followers_owned_by(owner: Player) -> void:
	for follower in _benny_followers.keys():
		if _benny_followers[follower] == owner: _benny_followers.erase(follower)

func benny_follower_owner_seat(body: Player) -> int:
	var owner = _benny_followers.get(body)
	return owner.seat_index if is_instance_valid(owner) and players.has(owner) else -1

func observed_units(viewer: Player) -> Array:
	var rows = UnitObservation.capture(unit_registry, viewer)
	if _benny_followers.is_empty(): return rows
	for row in rows:
		if row.kind != UnitRegistry.Kind.FIRE_DRAGON: continue
		var unit: Player = unit_registry.entry(row.id).get("body")
		var owner = benny_follower_owner_seat(unit)
		if owner >= 0 and (row.controller == viewer.seat_index or _can_target_body(viewer, unit)):
			row["benny_follower_owner"] = owner
	return rows

func _benny_dodge_order_target(source: Player) -> Player:
	if _benny_followers.is_empty() or _choice_prompt_stack.is_empty() or not _can_command_benny_strike(source):
		return null
	var pending = _choice_prompt_stack.back()
	if pending.answer.settled or pending.answer.paused or not pending.answer.allowed.call(): return null
	var target: Player = pending.overlay.get_meta("dodge_responder", null) if pending.overlay.has_meta("dodge_responder") else null
	return target if _benny_can_order_dodge(source, target) else null

func _benny_can_order_dodge(source: Player, target: Player) -> bool:
	return _benny_followers.get(target) == source and _paid_skill_target_allowed(source, target) \
		and not target.philipp_sealed and HandPayment.has_response(target, CardData.CardSubType.DODGE)

func _consume_benny_dodge_order(source: Player, target: Player) -> void:
	_benny_followers.erase(target)
	target.benny_dodge_order_serial += 1
	_public_result("%s 命令 %s 打出【闪】" % [source.player_name, target.player_name])

func _offer_solo_benny_dodge_order(target: Player, allowed: Callable) -> int:
	var source = _local_player()
	return await _run_steve_borrowed_effect(source, "信徒", _offer_solo_benny_dodge_order_effect.bind(source, target, allowed))

func _offer_solo_benny_dodge_order_effect(source: Player, target: Player, allowed: Callable) -> int:
	if not _can_command_benny_strike(source) or not _benny_can_order_dodge(source, target):
		return 0
	var reset = source.general_reset_revision
	var current = func():
		return allowed.call() and _can_command_benny_strike(source) and source.general_reset_revision == reset \
			and _benny_followers.get(target) == source
	var offered = func(): return current.call() and _benny_can_order_dodge(source, target)
	var pick = await _show_choice_popup("【信徒】%s 可以出闪" % target.player_name, ["命令信徒出闪"], offered)
	if not allowed.call(): return CHOICE_INVALID
	if pick < 0 or not offered.call(): return 0
	var intercepted = await _check_christine_ei(source, "信徒")
	if intercepted == CHOICE_INVALID or not allowed.call(): return CHOICE_INVALID
	if intercepted != 0 or not current.call(): return 0
	_consume_benny_dodge_order(source, target)
	if await _run_benny_order_reactions(source, target, allowed) == CHOICE_INVALID or not allowed.call():
		return CHOICE_INVALID
	return 1

func _perform_benny_dodge_order(source: Player) -> void:
	await _run_steve_borrowed_effect(source, "信徒", _perform_benny_dodge_order_effect.bind(source))

func _perform_benny_dodge_order_effect(source: Player) -> void:
	var target = _benny_dodge_order_target(source)
	if target == null: return
	var pending = _pause_choice_for_jack_gang()
	if pending.is_empty(): return
	var generation = _dying_lifecycle_generation
	var revision = turn_manager.get_context_revision()
	var reset = source.general_reset_revision
	var intercepted = await _check_christine_ei(source, "信徒")
	if intercepted != 0 or _game_over or generation != _dying_lifecycle_generation \
			or not turn_manager.same_effect_context(revision) or not _can_command_benny_strike(source) \
			or source.general_reset_revision != reset or _benny_followers.get(target) != source:
		_resume_choice_after_jack_gang(pending)
		return
	_consume_benny_dodge_order(source, target)
	var continuation = func():
		return not _game_over and generation == _dying_lifecycle_generation \
			and turn_manager.same_effect_context(revision) and _has_character_body(source) \
			and source.is_alive() and source.general_reset_revision == reset and not pending.answer.settled
	var breath = await _run_benny_order_reactions(source, target, continuation)
	_resume_choice_after_jack_gang(pending)
	if breath == CHOICE_INVALID or pending.answer.settled: return
	# The resumed response owns payment and completion. If the required card
	# was lost during interruption, it declines naturally after consuming the mark.
	pending.answer.submit(1)

func _can_command_benny_strike(source: Player) -> bool:
	return not _game_over and _has_character_body(source) and source.is_alive() and not _is_kneeling(source) \
		and source.has_benny_follower_skill() and _skill_active_for_turn(source, "信徒")

func _benny_strike_orders(source: Player) -> Array[Dictionary]:
	var options: Array[Dictionary] = []
	if not _can_command_benny_strike(source): return options
	for body in _character_targets(source):
		if _benny_followers.get(body) != source or not _paid_skill_target_allowed(source, body) or body.philipp_sealed:
			continue
		var actor_key = ActorIdentity.key_for(players, unit_registry, body)
		if actor_key == null: continue
		if _benny_spy_order_available(body) and players.filter(func(target): return _spy_target_valid(body,target)).size() >= 2:
			options.append({"body": body, "skill": "间谍"})
		if _benny_swap_order_available(body) and not _benny_swap_targets(body).is_empty():
			options.append({"body": body, "skill": "没用"})
		var snatch = CardData.CardSubType.SNATCH
		if turn_manager.can_use("steal", -1, actor_key) and HandPayment.has_card(body, snatch):
			for target in get_trick_targets(body, snatch):
				options.append({"body": body, "target": target, "sub": snatch})
		var duel = CardData.CardSubType.DUEL
		if _can_use_play_skill(body) and turn_manager.can_use("duel", -1, actor_key) and HandPayment.has_card(body, duel):
			for target in get_trick_targets(body, duel):
				options.append({"body": body, "target": target, "sub": duel})
		if not turn_manager.has_ordinary_strike_available(body.strike_limit(), actor_key): continue
		var targets = _get_strike_targets(body)
		for sub in [CardData.CardSubType.STRIKE, CardData.CardSubType.FIRE_STRIKE, CardData.CardSubType.THUNDER_STRIKE]:
			if not HandPayment.has_card(body, sub): continue
			for target in targets: options.append({"body": body, "target": target, "sub": sub})
	return options

func _can_open_benny_strike_order(source: Player, solo_ai_turn: bool = false) -> bool:
	if _benny_followers.is_empty() or not _can_command_benny_strike(source) or not _choice_prompt_stack.is_empty() \
			or _cancel_target_btn.visible or _active_play_selector() != null:
		return false
	if solo_ai_turn:
		var actor = _play_actor()
		if lan_enabled or source != _local_player() or _is_human(actor) or not _can_use_play_skill(actor) \
				or _play_skill_execution_busy() or _detail_popup_root.visible:
			return false
	elif not _end_play_btn.visible or not _can_pause_idle_play_for_gang():
		return false
	return not _benny_strike_orders(source).is_empty()

func _offer_solo_benny_play_orders(previous: Array, valid: Callable) -> void:
	var source = _local_player()
	while valid.call() and _can_open_benny_strike_order(source, true):
		var options = _benny_strike_orders(source)
		if options == previous: return
		previous.assign(options)
		if not await _perform_benny_strike_order(source, true): return

func _perform_benny_strike_order(source: Player, solo_ai_turn: bool = false) -> bool:
	return await _run_steve_borrowed_effect(source, "信徒", _perform_benny_strike_order_effect.bind(source, solo_ai_turn))

func _perform_benny_strike_order_effect(source: Player, solo_ai_turn: bool = false) -> bool:
	if not _can_open_benny_strike_order(source, solo_ai_turn): return false
	var options = _benny_strike_orders(source)
	var original_actor = _play_actor()
	var remaining = _step_remaining
	var revision = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	var same_play = func():
		return not _game_over and generation == _dying_lifecycle_generation \
			and turn_manager.same_effect_context(revision) and turn_manager.current_phase == TurnManager.Phase.PLAY \
			and original_actor == _play_actor()
	var can_choose = func(): return same_play.call() and _can_command_benny_strike(source)
	_play_btn.hide()
	_end_play_btn.hide()
	_halt_countdown()
	_set_input_player(source)
	var labels = options.map(func(option):
		if option.has("skill"):
			return "令%s发动【%s】" % [option.body.player_name, option.skill]
		return "令%s对%s使用【%s】" % [option.body.player_name, option.target.player_name, CardData.get_type_name(option.sub)])
	var pick = await _show_choice_popup("【信徒】选择命令", labels, can_choose, true, STEP_SECONDS, [], true)
	var issued := false
	if pick >= 0 and can_choose.call() and _benny_strike_orders(source).has(options[pick]):
		var chosen = options[pick]
		var intercepted = await _check_christine_ei(source, "信徒")
		if intercepted == 0 and can_choose.call() and _benny_followers.get(chosen.body) == source:
			_benny_followers.erase(chosen.body)
			issued = true
			_public_result("%s：%s" % [source.player_name, labels[pick]])
			var breath = await _run_benny_order_reactions(source, chosen.body, same_play)
			if breath != CHOICE_INVALID and same_play.call() and not chosen.body.philipp_sealed and _paid_skill_target_allowed(source, chosen.body):
				if chosen.get("skill", "") == "间谍":
					await _resolve_benny_spy(chosen.body, same_play)
				elif chosen.get("skill", "") == "没用":
					await _resolve_benny_swap(chosen.body, same_play)
				elif chosen.sub in [CardData.CardSubType.SNATCH, CardData.CardSubType.DUEL]:
					await _resolve_benny_trick_order(chosen.body, chosen.target, chosen.sub, same_play, revision)
				else:
					await _resolve_borrowed_strike(chosen.body, [chosen.target], chosen.sub, same_play, false, true)
	if not same_play.call(): return issued
	if not original_actor.is_alive():
		end_play_phase()
		return issued
	if not solo_ai_turn:
		_restore_play_skill_buttons()
		_start_play_countdown(remaining)
	_sync_all_ui()
	return issued

func _run_benny_order_reactions(source: Player, target: Player, allowed: Callable) -> int:
	if await _learn_steve_skill(source, "信徒") == CHOICE_INVALID or not allowed.call():
		return CHOICE_INVALID
	return await _check_tim_breath(source, "信徒", [target])

func _benny_spy_order_available(body: Player) -> bool:
	return _spy_eligible(body) and _phase_actor(turn_manager.current_player_idx) == body

func _benny_swap_order_available(body: Player) -> bool:
	return _can_use_play_skill(body) and _phase_actor(turn_manager.current_player_idx) == body \
		and body.general_name == "麦克斯·欧尼斯特" and body.hand_size() > 0 \
		and not _lanzhonghou_used and _skill_active_for_turn(body, "没用")

func _benny_swap_targets(body: Player, first: Player = null) -> Array[Player]:
	var candidates: Array[Player] = []
	for target in _character_targets(body):
		if target != first and _equipment_swap_target_valid(body, target):
			candidates.append(target)
	var available: Array[Player] = []
	for target in candidates:
		if first != null:
			if not _benny_swap_pairs(first, target, []).is_empty(): available.append(target)
		else:
			for other in candidates:
				if target == other or _benny_swap_pairs(target, other, []).is_empty(): continue
				available.append(target)
				break
	return available

func _benny_swap_pairs(a: Player, b: Player, picked: Array) -> Array[Dictionary]:
	var pairs: Array[Dictionary] = []
	for slot_a in Player.EQUIP_SLOTS:
		for slot_b in Player.EQUIP_SLOTS:
			var zone = "mount" if Player.MOUNT_SLOTS.has(slot_a) else slot_a
			if slot_a != slot_b and (zone != "mount" or not Player.MOUNT_SLOTS.has(slot_b)): continue
			if picked.any(func(entry): return entry.slot_a == slot_a or entry.slot_b == slot_b): continue
			if not a.equipment.has(slot_a) and not b.equipment.has(slot_b): continue
			if zone == "mount" and a.equipment.get(slot_a) == CardData.CardSubType.HIDDEN_EQUIPMENT \
					and b.equipment.get(slot_b) == CardData.CardSubType.HIDDEN_EQUIPMENT: continue
			pairs.append({"zone": zone, "a": a, "slot_a": slot_a, "b": b, "slot_b": slot_b,
				"card_a": _equipment_resource_for_pick(a, slot_a), "card_b": _equipment_resource_for_pick(b, slot_b), "ok": true})
	return pairs

func _resolve_benny_swap(body: Player, same_play: Callable) -> void:
	var reset = body.general_reset_revision
	var remaining = [STEP_SECONDS if _is_human(body) else 0.0]
	var generation = _dying_lifecycle_generation
	var current = func():
		return same_play.call() and generation == _dying_lifecycle_generation and body.general_reset_revision == reset \
			and _benny_swap_order_available(body)
	var targets: Array[Player] = []
	for i in 2:
		var first: Player = targets[0] if i == 1 else null
		var candidates = _benny_swap_targets(body, first)
		var valid = func(): return current.call() and _benny_swap_targets(body, first) == candidates
		if not valid.call() or candidates.is_empty(): return
		var pick := 0
		if remaining[0] > 0:
			_set_input_player(body)
			var labels = candidates.map(func(target): return target.player_name)
			pick = await _show_choice_popup("【没用】选择第 %d 名交换对象" % (i + 1),
				labels, valid, false, remaining[0], remaining, true)
			if pick == CHOICE_INVALID or not valid.call(): return
			if pick < 0: remaining[0] = 0.0
		targets.append(candidates[maxi(pick, 0)])
	var a = targets[0]
	var b = targets[1]
	# After payment this exchange owns its continuation, even if no cards remain.
	var action_valid = func():
		return same_play.call() and generation == _dying_lifecycle_generation and body.general_reset_revision == reset \
			and _can_use_play_skill(body) and (_lanzhonghou_used or _skill_active_for_turn(body, "没用")) \
			and _equipment_swap_target_valid(body, a) and _equipment_swap_target_valid(body, b)
	var picked: Array = []
	while action_valid.call():
		var budget = body.hand_size()
		var options = _benny_swap_pairs(a, b, picked) if picked.size() < budget else []
		var valid = func():
			return current.call() and action_valid.call() and body.hand_size() == budget \
				and (picked.size() >= budget or _benny_swap_pairs(a, b, picked) == options)
		if not valid.call(): return
		if remaining[0] <= 0:
			if picked.is_empty() and not options.is_empty(): picked.append(options[0])
			break
		if options.is_empty() and picked.is_empty(): return
		var labels = options.map(func(entry):
			if entry.zone == "weapon": return "武器"
			if entry.zone == "armor": return "防具"
			return "%s 坐骑%s ↔ %s 坐骑%s" % [a.player_name, entry.slot_a.trim_prefix("mount_"),
				b.player_name, entry.slot_b.trim_prefix("mount_")])
		if not picked.is_empty(): labels.append("完成交换（弃 %d 张牌）" % picked.size())
		_set_input_player(body)
		var pick = await _show_choice_popup("【没用】选择交换区域（已选 %d 对）" % picked.size(),
			labels, valid, false, remaining[0], remaining, true)
		if pick == CHOICE_INVALID or not valid.call(): return
		if pick < 0:
			remaining[0] = 0.0
			if picked.is_empty(): picked.append(options[0])
			break
		if pick == options.size(): break
		picked.append(options[pick])
	if action_valid.call() and not picked.is_empty():
		await _commit_lanzhonghou_swap(body, a, b, picked, action_valid, remaining[0])

func _resolve_benny_spy(body: Player, same_play: Callable) -> void:
	var reset = body.general_reset_revision
	var current = func():
		return same_play.call() and _benny_spy_order_available(body) and body.general_reset_revision == reset
	var candidates = players.filter(func(target): return _spy_target_valid(body, target))
	if not current.call() or candidates.size() < 2: return
	var recipients: Array[Player] = []
	var remaining = [STEP_SECONDS]
	var choose_manually = _is_human(body)
	for i in 2:
		var valid = func():
			return current.call() and candidates.all(func(target): return _spy_target_valid(body, target)) \
				and recipients.all(func(target): return _spy_target_valid(body, target))
		if not valid.call(): return
		var selected := 0
		if choose_manually:
			_set_input_player(body)
			var names = candidates.map(func(target): return target.player_name)
			selected = await _show_choice_popup("【间谍】选择第 %d 名角色" % (i + 1),
				names, valid, false, remaining[0], remaining, true)
			if selected == CHOICE_INVALID or not valid.call(): return
			if selected == -1:
				# Both picks share this prompt budget. Fill only the missing targets.
				choose_manually = false
				selected = 0
		recipients.append(candidates.pop_at(selected))
	if current.call() and _commit_spy(body, recipients) == 1:
		await _learn_steve_skill(body, "间谍")

func _resolve_benny_trick_order(body: Player, target: Player, sub: int, same_play: Callable, revision: int) -> void:
	var is_snatch = sub == CardData.CardSubType.SNATCH
	if not is_snatch and not _can_use_play_skill(body): return
	var actor_key = ActorIdentity.key_for(players, unit_registry, body)
	var quota = "steal" if is_snatch else "duel"
	if actor_key == null or not turn_manager.can_use(quota, -1, actor_key) or not get_trick_targets(body, sub).has(target):
		return
	var card = HandPayment.take_card(body, sub)
	if card == null: return
	deck.discard(card)
	var targets: Array[Player] = [target]
	var actions: Array[CardActionEvent] = [_record_card_action(body, card, CardActionEvent.Kind.USE, true, false, targets)]
	if await _await_hand_awakening(body) == CHOICE_INVALID or not same_play.call():
		_abandon_card_actions(actions)
		return
	var replacements: Array = []
	var roster: Array[Player] = []
	var effective = await _maybe_prep_fixed_effect(body, target, sub, same_play, replacements, false, roster, actor_key)
	await _resolve_prep_effect(body, targets, effective, actions, replacements, same_play, revision,
		"", roster, false, actor_key, is_snatch)

func _ask_christine_yourong(p: Player, is_granted_draw: bool) -> int:
	if not is_instance_valid(p) or not p.has_christine_yourong() or not p.is_alive() or not _skill_active_for_turn(p, "有容"):
		return 0
	var generation = _dying_lifecycle_generation
	var revision = turn_manager.get_context_revision()
	var reset = p.general_reset_revision
	var valid = func():
		return not _game_over and generation == _dying_lifecycle_generation \
			and revision == turn_manager.get_context_revision() \
			and p.is_alive() and p.has_christine_yourong() and p.general_reset_revision == reset \
			and _skill_active_for_turn(p, "有容")
	if _christine_yourong_override.is_valid():
		var reply = await _christine_yourong_override.call(p, is_granted_draw, valid)
		if not valid.call() or (typeof(reply) == TYPE_INT and reply == CHOICE_INVALID):
			return CHOICE_INVALID
		return 1 if bool(reply) else 0
	if not _is_human(p):
		var obs = _ai_observation(p)
		var used_ei = p.christine_ei_used_turn == turn_manager.turn_id
		return 1 if ChristinePolicy.should_use_yourong(obs, is_granted_draw, used_ei) else 0
	var prev_input = _input_seat
	_set_input_player(p)
	var title = "【有容】摸牌阶段是否多摸一张牌？" if is_granted_draw else "【有容】摸牌阶段是否多摸一张牌？（若本回合未使用【èi】，结束阶段失去1点体力）"
	var choice = await _show_choice_popup(title, ["发动【有容】（多摸1张）"], valid, true)
	if not valid.call() or choice == CHOICE_INVALID:
		return CHOICE_INVALID
	_input_seat = prev_input
	return 1 if choice == 0 else 0

# UB-Q54: only call after an eligible actor has confirmed the skill and any required selections.
func _check_confirmed_skill_ei(actor: Player, skill_id: String, allowed: Callable = Callable(), skill_owner: Player = null, deferred_learner: Player = null) -> int:
	if _game_over or not _has_character_body(actor) or actor.is_dead():
		return CHOICE_INVALID
	var owner = skill_owner if skill_owner != null else actor
	if not is_instance_valid(owner):
		return CHOICE_INVALID
	if owner.is_skill_disabled_by_ei(skill_id, turn_manager.turn_id):
		return 1
	if allowed.is_valid() and not allowed.call():
		return CHOICE_INVALID
	var revision = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	var reset = actor.general_reset_revision
	if await _learn_steve_skill(actor, skill_id, deferred_learner) == CHOICE_INVALID or _game_over \
			or generation != _dying_lifecycle_generation or not turn_manager.same_effect_context(revision) \
			or not _has_character_body(actor) or actor.is_dead() or actor.general_reset_revision != reset \
			or (allowed.is_valid() and not allowed.call()):
		return CHOICE_INVALID
	return await _check_christine_ei(actor, skill_id, skill_owner)

# I05k / I05j-Q2..Q5: Unified non-locked, non-awakening, non-limited skill interception BEFORE cost payment.
# Returns: 0 = not blocked (proceed to pay original skill cost), 1 = blocked & disabled for current turn, CHOICE_INVALID = invalidated.
func _check_christine_ei(actor: Player, skill_id: String, skill_owner: Player = null) -> int:
	if _game_over or not is_instance_valid(actor) or skill_id.is_empty() or skill_id == "èi":
		return 0
	var target_owner: Player = skill_owner if skill_owner != null else actor
	if not is_instance_valid(target_owner):
		return 0
	var turn = turn_manager.turn_id
	if target_owner.is_skill_disabled_by_ei(skill_id, turn):
		return 1
	if _christine_ei_depth > 0:
		return 0
	var has_christine := false
	for cp in players:
		if is_instance_valid(cp) and cp.has_christine_ei():
			has_christine = true
			break
	if not has_christine:
		return 0
	# Collect eligible Christines in seat order from actor: cannot self-ei (Q3), cannot cross mountains (Q4).
	var eligible: Array[Player] = []
	for body in _character_order_from(actor):
		if body == actor or not players.has(body):
			continue
		if not body.has_christine_ei() or not _skill_active_for_turn(body, "èi") or _is_kneeling(body):
			continue
		if not _mountain_effect_reaches(_retained_effect_anchor(body), actor):
			continue
		eligible.append(body)
	if eligible.is_empty():
		return 0
	_christine_ei_depth += 1
	var generation = _dying_lifecycle_generation
	var revision = turn_manager.get_context_revision()
	var prev_input = _input_seat
	var blocked := 0
	var committed_ei_owner: Player = null
	for c in eligible:
		if _game_over or generation != _dying_lifecycle_generation or not turn_manager.same_effect_context(revision):
			blocked = CHOICE_INVALID
			break
		if not is_instance_valid(c) or not c.has_christine_ei() or not _skill_active_for_turn(c, "èi") or _is_kneeling(c):
			continue
		if not _mountain_effect_reaches(_retained_effect_anchor(c), actor):
			continue
		var reset_before = c.general_reset_revision
		var ei_valid = func():
			return not _game_over and generation == _dying_lifecycle_generation \
				and turn_manager.same_effect_context(revision) \
				and is_instance_valid(c) and c.has_christine_ei() and _skill_active_for_turn(c, "èi") and not _is_kneeling(c) \
				and c.general_reset_revision == reset_before
		var can_discard := c.hand_size() > 0
		var mode := ""
		if _christine_ei_override.is_valid():
			var reply = await _christine_ei_override.call(c, actor, skill_id, ei_valid)
			if not ei_valid.call() or (typeof(reply) == TYPE_INT and reply == CHOICE_INVALID):
				blocked = CHOICE_INVALID
				break
			mode = str(reply) if typeof(reply) == TYPE_STRING else ""
		elif not _is_human(c):
			var obs = _ai_observation(c)
			var penalty_pending = c.christine_yourong_turn == turn and c.christine_ei_used_turn != turn
			mode = ChristinePolicy.choose_ei(obs, actor.seat_index, skill_id, can_discard, penalty_pending)
		else:
			var options: Array[String] = []
			if can_discard: options.append("弃置一张手牌")
			options.append("失去一点体力")
			_set_input_player(c)
			var choice = await _show_choice_popup("【èi】%s 发动【%s】，是否发动【èi】使其本回合失效？" % [actor.player_name, skill_id], options, ei_valid, true)
			if choice == CHOICE_INVALID or not ei_valid.call():
				blocked = CHOICE_INVALID
				break
			if choice >= 0 and choice < options.size():
				mode = "discard" if options[choice] == "弃置一张手牌" else "hp"
		if mode == "discard" and c.hand_size() > 0:
			var paid = await _select_hand_discard_result(c, 1, false, ei_valid)
			if paid == HandDiscardOutcome.PAID:
				if not ei_valid.call():
					blocked = CHOICE_INVALID
					break
				c.christine_ei_used_turn = turn
				target_owner.disable_skill_for_turn(skill_id, turn)
				_history_event("skill", "%s 发动【èi】（弃置1手牌），令 %s 的【%s】本回合失效" % [c.player_name, target_owner.player_name, skill_id], c, [target_owner])
				_sync_all_ui()
				blocked = 1
				committed_ei_owner = c
				break
			elif paid != HandDiscardOutcome.DECLINED:
				blocked = CHOICE_INVALID
				break
		elif mode == "hp":
			c.lose_hp(1)
			_history_event("skill", "%s 失去1点体力发动【èi】干扰 %s 的【%s】" % [c.player_name, target_owner.player_name, skill_id], c, [target_owner])
			_sync_all_ui()
			if c.hp <= 0:
				var dr = await _resolve_dying(c, null, "christine_ei_cost")
				if dr == CHOICE_INVALID or _game_over or generation != _dying_lifecycle_generation or not turn_manager.same_effect_context(revision):
					blocked = CHOICE_INVALID
					break
				# I05j-Q2B: must survive without Sage general restoration for 【èi】 to take effect!
				if c.is_dead() or c.general_reset_revision != reset_before:
					_public_result("%s 未能保持原状态获救，【èi】未生效" % c.player_name)
					continue
			if not c.is_dead() and c.general_reset_revision == reset_before:
				c.christine_ei_used_turn = turn
				target_owner.disable_skill_for_turn(skill_id, turn)
				_public_result("%s 发动【èi】成功！%s 的【%s】本回合失效" % [c.player_name, target_owner.player_name, skill_id])
				_sync_all_ui()
				blocked = 1
				committed_ei_owner = c
				break
	_christine_ei_depth = maxi(0, _christine_ei_depth - 1)
	if blocked == 1 and committed_ei_owner != null and is_instance_valid(committed_ei_owner) and not committed_ei_owner.is_dead():
		var lose_ei = func(t: Player) -> int:
			t.disable_skill_for_turn("呼吸", turn)
			_public_result("%s 拼点失败，本回合【呼吸】失效" % t.player_name)
			return 1
		if await _learn_steve_skill(committed_ei_owner, "èi") == CHOICE_INVALID \
				or await _run_steve_borrowed_effect(committed_ei_owner, "èi",
					_check_tim_breath.bind(committed_ei_owner, "èi", [target_owner], lose_ei)) == CHOICE_INVALID:
			blocked = CHOICE_INVALID
	if not _game_over:
		_input_seat = prev_input
	return blocked



# ============================
#  I05n：蒂姆·斯哈【呼吸】【惩罚游戏】
# ============================

func _expire_tim_penalties(p: Player) -> void:
	if _tim_penalties.is_empty():
		return
	for target in _tim_penalties.keys():
		var sources: Dictionary = _tim_penalties[target]
		for source: Player in sources.keys():
			if turn_manager.turn_id <= sources[source]:
				continue
			var expire = p == source and source.is_alive()
			if source.is_dead():
				for candidate in _spatial_from(source).slice(1):
					if candidate.is_alive():
						expire = candidate == p
						break
			if expire: sources.erase(source)
		if sources.is_empty():
			_tim_penalties.erase(target)
			if is_instance_valid(target):
				target.tim_equip_nullified = false
				_public_result("%s 的【惩罚游戏】装备失效解除" % target.player_name)

func _tim_penalty_candidate_allowed(actor: Player, body: Player) -> bool:
	return is_instance_valid(body) and body != actor and body.is_alive() \
		and not _is_mountain_body(body) and not _is_kneeling(body) and not body.philipp_sealed \
		and _can_target_body(actor, body) and _mountain_effect_reaches(_retained_effect_anchor(actor), body)

func _tim_penalty_candidates(actor: Player) -> Array[Player]:
	var result: Array[Player] = []
	if not is_instance_valid(actor) or not actor.has_tim_penalty() or not actor.is_alive():
		return result
	for body in _character_order_from(actor):
		if _tim_penalty_candidate_allowed(actor, body):
			result.append(body)
	return result

func _can_use_tim_penalty(actor: Player) -> bool:
	return _can_use_play_skill(actor) and actor.has_tim_penalty() and _skill_active_for_turn(actor, "惩罚游戏") \
		and not turn_manager.phase_skill_used("tim_penalty", actor.seat_index) \
		and not _tim_penalty_candidates(actor).is_empty()

func _ai_tim_penalty_action(p: Player, observation: Dictionary) -> Dictionary:
	if _is_human(p) or not _can_use_tim_penalty(p) or _play_skill_execution_busy():
		return {}
	var candidates = _tim_penalty_candidates(p)
	var seat_candidates: Array[int] = []
	for body in candidates:
		var key = TargetIdentity.key_for(players, unit_registry, body)
		if typeof(key) == TYPE_INT:
			seat_candidates.append(key)
	var picked_seats: Array[int] = TimPolicy.choose_penalty_targets(observation, seat_candidates)
	var target_keys: Array = []
	for seat in picked_seats:
		target_keys.append(seat)
	for body in candidates:
		var key = TargetIdentity.key_for(players, unit_registry, body)
		if typeof(key) == TYPE_STRING and not _ai_same_controller(p, body):
			target_keys.append(key)
	if target_keys.is_empty():
		return {}
	return {"skill": "tim_penalty", "targets": target_keys, "sub": -1, "target": -1,
		"priority": 86, "owner_epoch": p.general_reset_revision}

func _ai_tim_penalty_action_current(p: Player, action: Dictionary) -> bool:
	var expected = action.duplicate()
	expected.erase("actor")
	expected.erase("revision")
	expected.erase("phase")
	return _ai_tim_penalty_action(p, _ai_observation(p)) == expected

func _show_tim_penalty_target_picker(candidates: Array[Player], allowed: Callable) -> Variant:
	var answer = ChoicePromptAnswer.new()
	var overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.6)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 140
	var vbox = VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	vbox.offset_left = -300
	vbox.offset_top = -220
	vbox.offset_right = 300
	vbox.offset_bottom = 220
	vbox.add_theme_constant_override("separation", 10)
	overlay.add_child(vbox)
	var title = Label.new()
	title.text = "【惩罚游戏】至少选择1名同区角色（含你自己）猜拳，唯一输家装备失效一轮"
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(title)
	var picked_holder: Array = [[]]
	var chosen_indices: Dictionary = {}
	var confirm_btn = Button.new()
	confirm_btn.custom_minimum_size = Vector2(200, 40)
	confirm_btn.disabled = true
	confirm_btn.text = "确认（已选0名）"
	var grid = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	vbox.add_child(grid)
	for i in candidates.size():
		var btn = Button.new()
		btn.toggle_mode = true
		btn.text = candidates[i].player_name
		btn.custom_minimum_size = Vector2(260, 40)
		var idx := i
		btn.toggled.connect(func(pressed: bool):
			if pressed:
				chosen_indices[idx] = true
			else:
				chosen_indices.erase(idx)
			confirm_btn.disabled = chosen_indices.is_empty()
			confirm_btn.text = "确认（已选%d名）" % chosen_indices.size())
		grid.add_child(btn)
	var row = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	vbox.add_child(row)
	confirm_btn.pressed.connect(func():
		var picked: Array[int] = []
		for idx in chosen_indices.keys():
			picked.append(int(idx))
		picked.sort()
		picked_holder[0] = picked
		answer.submit(0), CONNECT_ONE_SHOT)
	row.add_child(confirm_btn)
	var cancel_btn = Button.new()
	cancel_btn.text = "取消"
	cancel_btn.custom_minimum_size = Vector2(140, 40)
	cancel_btn.pressed.connect(answer.submit.bind(-1), CONNECT_ONE_SHOT)
	row.add_child(cancel_btn)
	var raw = await _wait_choice_prompt(overlay, answer, allowed)
	if raw == CHOICE_INVALID:
		return CHOICE_INVALID
	if raw != 0:
		return []
	var selected: Array[Player] = []
	for idx in picked_holder[0]:
		if idx >= 0 and idx < candidates.size():
			selected.append(candidates[idx])
	return selected

func _perform_tim_penalty(actor: Player, preset_targets: Array = []) -> int:
	return await _run_steve_borrowed_effect(actor, "惩罚游戏", _perform_tim_penalty_effect.bind(actor, preset_targets))

func _perform_tim_penalty_effect(actor: Player, preset_targets: Array = []) -> int:
	if not _can_use_tim_penalty(actor) or _play_skill_execution_busy():
		return 0
	for child in _detail_popup_root.get_children(): child.queue_free()
	_detail_popup_root.visible = false
	var candidates = _tim_penalty_candidates(actor)
	if candidates.is_empty():
		return 0
	var lease = {"owner": actor}
	_tim_penalty_pending = lease
	var generation = _dying_lifecycle_generation
	var revision = turn_manager.get_context_revision()
	var reset = actor.general_reset_revision
	var context_valid = func():
		return not _game_over and generation == _dying_lifecycle_generation and turn_manager.same_effect_context(revision) \
			and is_same(_tim_penalty_pending, lease) and _has_character_body(actor) and actor.is_alive() \
			and actor.general_reset_revision == reset and not _is_kneeling(actor) and not actor.philipp_sealed
	var current = func(): return context_valid.call() and actor.has_tim_penalty() and _skill_active_for_turn(actor, "惩罚游戏")
	var chosen: Array[Player] = []
	if not preset_targets.is_empty():
		for t in preset_targets:
			if candidates.has(t) and not chosen.has(t):
				chosen.append(t)
	elif _tim_penalty_targets_override.is_valid():
		var reply = await _tim_penalty_targets_override.call(actor, candidates.duplicate(), current)
		if not current.call() or (typeof(reply) == TYPE_INT and reply == CHOICE_INVALID):
			if is_same(_tim_penalty_pending, lease): _tim_penalty_pending = {}
			_restore_input_owner()
			return CHOICE_INVALID
		if reply is Array:
			for t in reply:
				if candidates.has(t) and not chosen.has(t):
					chosen.append(t)
	elif _is_human(actor):
		_set_input_player(actor)
		var picked = await _show_tim_penalty_target_picker(candidates, current)
		if not current.call() or (typeof(picked) == TYPE_INT and picked == CHOICE_INVALID):
			if is_same(_tim_penalty_pending, lease): _tim_penalty_pending = {}
			_restore_input_owner()
			return CHOICE_INVALID
		if picked is Array:
			chosen.assign(picked)
	if chosen.is_empty() or not current.call():
		var ret = CHOICE_INVALID if not current.call() else 0
		if is_same(_tim_penalty_pending, lease): _tim_penalty_pending = {}
		_restore_input_owner()
		return ret
	var ei_pen = await _check_confirmed_skill_ei(actor, "惩罚游戏", current)
	if ei_pen != 0 or not current.call():
		if is_same(_tim_penalty_pending, lease): _tim_penalty_pending = {}
		_restore_input_owner()
		return 0 if ei_pen == 1 else CHOICE_INVALID
	var borrowed = actor.has_steve_borrowed_skill("惩罚游戏")
	turn_manager.set_phase_skill_used("tim_penalty", true, actor.seat_index)
	var participants: Array[Player] = [actor]
	participants.append_array(chosen)
	_history_event("skill", "%s 发动【惩罚游戏】，参与人数 %d 人" % [actor.player_name, participants.size()], actor, participants)
	var lose_append = func(losing_tim: Player) -> int:
		if not _tim_penalty_candidate_allowed(actor, losing_tim):
			return 0
		if not participants.has(losing_tim):
			participants.append(losing_tim)
		return 1
	var reaction = await _check_tim_breath(actor, "惩罚游戏", participants, lose_append)
	if reaction == CHOICE_INVALID or not current.call():
		# UB-Q41: a learned replacement ends the paid activation without starting RPS.
		var replaced = reaction != CHOICE_INVALID and context_valid.call() \
			and borrowed and actor.steve_learned_skill != "惩罚游戏"
		if is_same(_tim_penalty_pending, lease): _tim_penalty_pending = {}
		_restore_input_owner()
		if replaced:
			_sync_all_ui()
			return 1
		return CHOICE_INVALID
	var active_pool: Array[Player] = []
	for body in participants:
		if is_instance_valid(body) and body.is_alive() and not _is_kneeling(body) and not body.philipp_sealed:
			active_pool.append(body)
	while active_pool.size() > 1:
		if not current.call():
			if is_same(_tim_penalty_pending, lease): _tim_penalty_pending = {}
			_restore_input_owner()
			return CHOICE_INVALID
		var gestures: Dictionary = {}
		var distinct: Array[int] = []
		for body in active_pool:
			var g = await _rps_choice(body, "惩罚游戏（剩余%d人）" % active_pool.size(), current)
			if g == RPS_INVALID or not current.call():
				if is_same(_tim_penalty_pending, lease): _tim_penalty_pending = {}
				_restore_input_owner()
				return CHOICE_INVALID
			gestures[body] = g
			if not distinct.has(g):
				distinct.append(g)
		if distinct.size() != 2:
			_public_result("【惩罚游戏】本轮猜拳平局，%d 名参与者继续猜拳" % active_pool.size())
			continue
		var win_gesture = distinct[0] if _rps_result(distinct[0], distinct[1]) == RPS_WIN else distinct[1]
		var next_pool: Array[Player] = []
		var exited_names: Array[String] = []
		for body in active_pool:
			if int(gestures[body]) == win_gesture:
				exited_names.append(body.player_name)
			else:
				next_pool.append(body)
		_public_result("【惩罚游戏】胜者退出（%s），剩余 %d 人继续" % ["、".join(exited_names), next_pool.size()])
		active_pool = next_pool
	if active_pool.size() == 1 and current.call():
		var loser: Player = active_pool[0]
		var sources: Dictionary = _tim_penalties.get(loser, {})
		sources[actor] = turn_manager.turn_id
		_tim_penalties[loser] = sources
		loser.tim_equip_nullified = true
		_public_result("%s 在【惩罚游戏】中落败，接下来一轮装备失效！" % loser.player_name)
		_history_event("skill", "%s 在【惩罚游戏】中落败，装备失效一轮" % loser.player_name, actor, [loser])
	if is_same(_tim_penalty_pending, lease): _tim_penalty_pending = {}
	_sync_all_ui()
	_restore_input_owner()
	return 1

const TIM_BREATH_FORBIDDEN_SUBS = [
	CardData.CardSubType.DODGE,
	CardData.CardSubType.NULLIFICATION,
	CardData.CardSubType.SACRIFICE,
	CardData.CardSubType.HIDDEN_EQUIPMENT,
]

# While a borrowed skill resolves, only the original actor's learning of Breath waits.
var _steve_borrowed_frames: Dictionary = {}

func _run_steve_borrowed_effect(actor: Player, skill: String, effect: Callable) -> Variant:
	if not is_instance_valid(actor) or not actor.has_steve_borrowed_skill(skill):
		return await effect.call()
	var frames: Array = _steve_borrowed_frames.get(actor, [])
	_steve_borrowed_frames[actor] = frames
	var frame = {"skill": skill, "pending_breath": false, "generation": _dying_lifecycle_generation,
		"reset": actor.general_reset_revision}
	frames.append(frame)
	var result = await effect.call()
	var frame_index = frames.find_custom(func(item): return is_same(item, frame))
	frames.remove_at(frame_index)
	if frames.is_empty() and is_same(_steve_borrowed_frames.get(actor), frames):
		_steve_borrowed_frames.erase(actor)
	if not frame.pending_breath or _game_over or frame.generation != _dying_lifecycle_generation \
			or not is_instance_valid(actor) or not actor.has_steve_learning() \
			or actor.general_reset_revision != frame.reset or _benny_has_skill_loss(actor, "学习"):
		return result
	if not frames.is_empty():
		frames.back().pending_breath = true
	else:
		await _replace_steve_learned_skill(actor, "呼吸")
		_sync_all_ui()
	return result

func _steve_breath_deferral(actor: Player, skill: String, responder: Player) -> Dictionary:
	var frames: Array = _steve_borrowed_frames.get(actor, [])
	if frames.is_empty() or not actor.has_steve_borrowed_skill(skill) \
			or not _mountain_effect_reaches(_retained_effect_anchor(responder), actor):
		return {}
	var frame: Dictionary = frames.back()
	return frame if frame.skill == skill and frame.generation == _dying_lifecycle_generation \
		and frame.reset == actor.general_reset_revision else {}

func _has_eligible_steve_learner(actor: Player, deferred_learner: Player = null) -> bool:
	if _game_over or not is_instance_valid(actor): return false
	var anchor = _retained_effect_anchor(actor)
	for learner in players:
		if learner != actor and learner != deferred_learner and learner.has_steve_learning() \
				and not _benny_has_skill_loss(learner, "学习") and _mountain_effect_reaches(anchor, learner):
			return true
	return false

func _learn_sally_damage_skills(source: Player, subject: Player, record: DamageRecord, valid: Callable) -> bool:
	var has_source_pair = is_instance_valid(source) and record.lieqi_source_bonus_applied and record.woman_source_bonus_applied
	if has_source_pair:
		var order: Array[String] = ["猎奇", "女人"]
		if _has_eligible_steve_learner(source):
			var pick := 0
			var order_valid = func():
				return valid.call() and is_instance_valid(source) and not _game_over
			if _sally_damage_order_override.is_valid():
				pick = await _sally_damage_order_override.call(source, subject, order_valid)
			elif _is_human(source) and source.is_alive():
				var prev_input = _input_seat
				_set_input_player(source)
				pick = await _show_choice_popup("【猎奇】与【女人】同击生效，选择发动顺序（影响史蒂夫【学习】）", ["先【猎奇】后【女人】", "先【女人】后【猎奇】"], order_valid, false)
				if not _game_over:
					_input_seat = prev_input
			elif is_instance_valid(source) and source.is_alive():
				var subj_key = ActorIdentity.key_for(players, unit_registry, subject)
				pick = SteveUbPolicy.choose_sally_damage_order(_ai_observation(source), int(subj_key) if typeof(subj_key) == TYPE_INT else -1)
			if pick == CHOICE_INVALID or not order_valid.call():
				return false
			if pick == 1:
				order = ["女人", "猎奇"]
		for skill_id in order:
			if await _learn_steve_skill(source, skill_id) == CHOICE_INVALID or not valid.call():
				return false
	elif record.lieqi_source_bonus_applied and is_instance_valid(source):
		if await _learn_steve_skill(source, "猎奇") == CHOICE_INVALID or not valid.call():
			return false
	elif record.woman_source_bonus_applied and is_instance_valid(source):
		if await _learn_steve_skill(source, "女人") == CHOICE_INVALID or not valid.call():
			return false
	if record.lieqi_target_bonus_applied and is_instance_valid(subject) \
			and (not is_instance_valid(source) or subject != source or not record.lieqi_source_bonus_applied):
		if await _learn_steve_skill(subject, "猎奇") == CHOICE_INVALID or not valid.call():
			return false
	return true

func _learn_steve_skill(actor: Player, skill_id: String, deferred_learner: Player = null, yingzi_version_override: int = -1) -> int:
	if _game_over or not is_instance_valid(actor) or skill_id.is_empty(): return 0
	var anchor = _retained_effect_anchor(actor)
	var yingzi_version = Player.YingziVersion.NONE
	if skill_id == "英姿":
		if yingzi_version_override >= 0:
			yingzi_version = yingzi_version_override as Player.YingziVersion
		elif actor.general_name == "比尔·盖伊":
			yingzi_version = Player.YingziVersion.BILL
		elif actor.general_name == "纳撒尼尔·艾尔可霍":
			yingzi_version = Player.YingziVersion.NATHANIEL
		elif actor.has_steve_learning() and actor.steve_native_nathaniel_form == 1 and not actor.has_steve_yingzi(Player.YingziVersion.BILL):
			yingzi_version = Player.YingziVersion.NATHANIEL
		else:
			yingzi_version = actor.steve_yingzi_version
	for learner in players:
		if learner == actor or learner == deferred_learner or not learner.has_steve_learning() \
				or _benny_has_skill_loss(learner, "学习") or not _mountain_effect_reaches(anchor, learner):
			continue
		if await _replace_steve_learned_skill(learner, skill_id, yingzi_version) == CHOICE_INVALID:
			return CHOICE_INVALID
	return 0

func _needs_async_steve_replace(learner: Player, skill_id: String) -> bool:
	return (learner.steve_learned_skill == "苕" and learner.has_hidden_equip()) \
		or (learner.steve_learned_skill == "下跪" and skill_id != "下跪" and learner.is_kneeling() and learner.steve_kneel_relearn_window) \
		or skill_id in ["觉醒", "减肥成功", "增肥"]

func _apply_sync_steve_skill_swap(learner: Player, skill_id: String,
		yingzi_version: Player.YingziVersion = Player.YingziVersion.NONE) -> String:
	var previous = learner.steve_learned_skill
	if previous == skill_id and learner.steve_yingzi_version == yingzi_version:
		return previous
	learner.steve_learned_skill = skill_id
	learner.steve_yingzi_version = yingzi_version
	if previous == "篮球":
		_clear_steve_basketball_marks()
	elif previous == "相位俯冲":
		learner.sunny_time_phase_dive_mode = 0
		learner.sunny_time_phase_dive_turn = -1
	var version_label = ""
	if yingzi_version == Player.YingziVersion.BILL: version_label = "（比尔版）"
	elif yingzi_version == Player.YingziVersion.NATHANIEL: version_label = "（纳撒尼尔版）"
	_history_event("skill", "%s 的【学习】取得【%s】%s" % [learner.player_name, skill_id, version_label], learner)
	return previous

func _replace_steve_learned_skill(learner: Player, skill_id: String,
		yingzi_version: Player.YingziVersion = Player.YingziVersion.NONE) -> int:
	if learner.steve_learned_skill == skill_id and learner.steve_yingzi_version == yingzi_version:
		if skill_id == "下跪" and learner.is_kneeling():
			learner.steve_kneel_relearn_window = true
		return 0
	var previous = _apply_sync_steve_skill_swap(learner, skill_id, yingzi_version)
	if skill_id == "下跪" and learner.is_kneeling():
		learner.steve_kneel_relearn_window = true
	if previous == "下跪" and skill_id != "下跪" and learner.is_kneeling() and learner.steve_kneel_relearn_window:
		await _force_defeat_kneeling_steve(learner)
		return 0
	if previous == "苕" and learner.has_hidden_equip():
		var revision = turn_manager.get_context_revision()
		var generation = _dying_lifecycle_generation
		var reset = learner.general_reset_revision
		var valid = func(): return not _game_over and generation == _dying_lifecycle_generation \
			and turn_manager.same_effect_context(revision) and _has_character_body(learner) \
			and learner.has_steve_learning() and not _benny_has_skill_loss(learner, "学习") \
			and learner.general_reset_revision == reset and learner.steve_learned_skill == skill_id
		var input = _input_seat
		var declaration = await _declare_hidden_slots_after_sao_loss(learner, valid)
		if not _game_over and generation == _dying_lifecycle_generation:
			_input_seat = input
		if declaration == CHOICE_INVALID or not valid.call(): return CHOICE_INVALID
	if skill_id == "觉醒" and await _await_hand_awakening(learner) == CHOICE_INVALID:
		return CHOICE_INVALID
	if skill_id in ["减肥成功", "增肥"] and await _resolve_nathaniel_form(learner) == CHOICE_INVALID:
		return CHOICE_INVALID
	return 0

func _force_defeat_kneeling_steve(learner: Player) -> void:
	if _game_over or not is_instance_valid(learner) or learner.is_dead():
		return
	learner.kneeling = false
	learner.steve_kneel_relearn_window = false
	learner.hp = 0
	learner.life_state = Player.LifeState.DYING
	_history_event("skill", "%s 在【下跪】唯一站起窗口期间更换技能且未解除下跪，直接判负" % learner.player_name, learner)
	_public_result("%s 错过【下跪】唯一站起窗口，直接判负！" % learner.player_name)
	await _handle_death(learner, null)
	_check_win_condition(learner, null)
	_sync_all_ui()
	_refresh_detail_popup()

func _check_tim_breath(actor: Player, skill_id: String, current_targets: Array = [], lose_handler: Callable = Callable(),
		reviewable_breath_discards: Array[CardBase] = [], on_intercepted: Callable = Callable()) -> int:
	if _game_over or not is_instance_valid(actor) or not _has_character_body(actor) or actor.is_dead() or skill_id.is_empty():
		return 0
	if skill_id == "呼吸": return 0 # UB-Q48: only the original trigger may receive another response.
	if not players.any(func(body): return is_instance_valid(body) and body.has_tim_breath()):
		return 0
	var eligible: Array[Player] = []
	var seat_order = _character_order_from(actor)
	for body in seat_order:
		if body == actor or not players.has(body):
			continue
		if not body.is_alive() or not body.has_tim_breath() or not _skill_active_for_turn(body, "呼吸"):
			continue
		if _is_kneeling(body) or body.philipp_sealed or current_targets.has(body):
			continue
		if not _mountain_effect_reaches(_retained_effect_anchor(body), actor):
			continue
		eligible.append(body)
	if eligible.is_empty():
		return 0
	var generation = _dying_lifecycle_generation
	var revision = turn_manager.get_context_revision()
	var prev_input = _input_seat
	var next_responder := 0
	while next_responder < eligible.size():
		var tim = eligible[next_responder]
		next_responder += 1
		if _game_over or generation != _dying_lifecycle_generation or not turn_manager.same_effect_context(revision):
			return CHOICE_INVALID
		if not is_instance_valid(actor) or actor.is_dead():
			break
		if not is_instance_valid(tim) or not tim.is_alive() or not tim.has_tim_breath() or not _skill_active_for_turn(tim, "呼吸"):
			continue
		if _is_kneeling(tim) or tim.philipp_sealed or current_targets.has(tim):
			continue
		var paixiong_pair = [tim, actor]
		if skill_id == "拍胸脯" and _tim_paixiong_reward_pairs.has(paixiong_pair):
			continue
		if not _mountain_effect_reaches(_retained_effect_anchor(tim), actor):
			continue
		var reset_before = tim.general_reset_revision
		var breath_valid = func():
			return not _game_over and generation == _dying_lifecycle_generation \
				and turn_manager.same_effect_context(revision) \
				and is_instance_valid(actor) and not actor.is_dead() \
				and is_instance_valid(tim) and tim.is_alive() and tim.has_tim_breath() \
				and _skill_active_for_turn(tim, "呼吸") and not _is_kneeling(tim) and not tim.philipp_sealed \
				and tim.general_reset_revision == reset_before
		var want := 0
		if _tim_breath_ask_override.is_valid():
			var reply = await _tim_breath_ask_override.call(tim, actor, skill_id, breath_valid)
			if not breath_valid.call() or (typeof(reply) == TYPE_INT and reply == CHOICE_INVALID):
				return CHOICE_INVALID
			want = 1 if bool(reply) else 0
		elif not _is_human(tim):
			var actor_key = ActorIdentity.key_for(players, unit_registry, actor)
			var actor_seat = int(actor_key) if typeof(actor_key) == TYPE_INT else -1
			want = 1 if (actor_seat >= 0 and TimPolicy.should_use_breath(_ai_observation(tim), actor_seat, skill_id)) else 0
		else:
			_set_input_player(tim)
			var idx = await _show_choice_popup("【呼吸】%s 发动【%s】，是否与其拼点？" % [actor.player_name, skill_id], ["发动【呼吸】"], breath_valid, true)
			if idx == CHOICE_INVALID or not breath_valid.call():
				return CHOICE_INVALID
			want = 1 if idx == 0 else 0
		if want != 1:
			continue
		var deferred = _steve_breath_deferral(actor, skill_id, tim)
		var deferred_learner = actor if not deferred.is_empty() else null
		var ei_b = await _check_confirmed_skill_ei(tim, "呼吸", breath_valid, null, deferred_learner)
		if ei_b == 1:
			if on_intercepted.is_valid(): on_intercepted.call()
			continue
		if ei_b == CHOICE_INVALID or not breath_valid.call():
			return CHOICE_INVALID
		if not deferred.is_empty():
			deferred.pending_breath = true
		var rps_res = await _do_ping_dian(tim, actor, breath_valid)
		if rps_res == RPS_INVALID or not breath_valid.call():
			return CHOICE_INVALID
		if rps_res == RPS_WIN:
			_history_event("skill", "%s 发动【呼吸】拼点获胜（对 %s 的【%s】）" % [tim.player_name, actor.player_name, skill_id], tim, [actor])
			# The reward may trigger another Pat Chest by the same actor.
			if skill_id == "拍胸脯":
				_tim_paixiong_reward_pairs.append(paixiong_pair)
			var wr = await _resolve_tim_breath_win(tim, actor, reviewable_breath_discards)
			if skill_id == "拍胸脯":
				_tim_paixiong_reward_pairs.erase(paixiong_pair)
			if wr == CHOICE_INVALID:
				return CHOICE_INVALID
		else:
			_history_event("skill", "%s 发动【呼吸】拼点失败（对 %s 的【%s】）" % [tim.player_name, actor.player_name, skill_id], tim, [actor])
			var lr: Variant = 0
			if lose_handler.is_valid():
				lr = await lose_handler.call(tim)
			if typeof(lr) == TYPE_INT and lr == CHOICE_INVALID:
				return CHOICE_INVALID
			if int(lr) == 0 and not _game_over and is_instance_valid(tim) and not tim.is_dead():
				var hp_res = await _tim_breath_lose_hp(tim)
				if typeof(hp_res) == TYPE_INT and hp_res == CHOICE_INVALID:
					return CHOICE_INVALID
		# UB-Q46/Q47: a newly learned Breath may respond once within the still-open original trigger.
		if tim.tim_breath_enabled:
			for learner in seat_order:
				if is_instance_valid(learner) and learner != actor and not eligible.has(learner) \
						and learner.has_steve_borrowed_skill("呼吸"):
					eligible.append(learner)
	if not _game_over:
		_input_seat = prev_input
	return 0

func _tim_breath_lose_hp(tim: Player) -> int:
	if _game_over or not is_instance_valid(tim) or tim.is_dead():
		return 0
	tim.lose_hp(1)
	_public_result("%s 【呼吸】拼点失败且无法成为合法目标，失去1点体力（%d/%d）" % [tim.player_name, tim.hp, tim.max_hp])
	_sync_all_ui()
	if tim.is_dying() or tim.has_nathaniel_form_or_loss_watch():
		var dr = await _resolve_dying(tim, null, "tim_breath_lose")
		if typeof(dr) == TYPE_INT and dr == CHOICE_INVALID:
			return CHOICE_INVALID
	return 0

func _tim_breath_card_options(tim: Player) -> Array[Dictionary]:
	var options: Array[Dictionary] = []
	var subs: Array = []
	subs.append_array(CardData.get_playable_sub_types())
	if not subs.has(CardData.CardSubType.DISARM):
		subs.append(CardData.CardSubType.DISARM)
	for sub in subs:
		if sub in TIM_BREATH_FORBIDDEN_SUBS:
			continue
		if not HandPayment.has_card(tim, sub):
			continue
		if (CardSelector.EQUIP_WEAPON.has(sub) or CardSelector.EQUIP_ARMOR.has(sub)) and not _can_play_equipment_instance(tim, sub, false):
			continue
		options.append({"sub": sub})
	return options

func _actor_has_unreplaceable_equipment(_actor: Player, _slot: String) -> bool:
	# Reserved hook for future 界限突破 unreplaceable equipment rules.
	return false

func _declare_replaced_hidden_equipment(actor: Player, card: CardBase, forbidden_sub: int) -> void:
	if card == null or card.sub_type != CardData.CardSubType.HIDDEN_EQUIPMENT:
		if card != null:
			deck.discard(card)
		return
	var options = _hidden_declaration_options(card)
	options.erase(forbidden_sub)
	if options.is_empty():
		deck.discard(card)
		_public_result("被顶替的暗置装备无可声明名称，直接进入弃牌堆")
		return
	var chosen := -1
	if _sao_transfer_declare_override.is_valid():
		chosen = int(_sao_transfer_declare_override.call())
	elif _is_human(actor):
		var names: Array = []
		for opt in options:
			names.append(CardData.get_type_name(opt))
		var prev = _input_seat
		_set_input_player(actor)
		var idx = await _show_sao_reveal_picker(names, func(): return not _game_over and is_instance_valid(actor), "被顶替的暗置装备请声明其名称：")
		if not _game_over:
			_input_seat = prev
		if idx >= 0 and idx < options.size():
			chosen = options[idx]
	else:
		chosen = options[0]
	if chosen < 0 or not options.has(chosen):
		chosen = _default_stolen_hidden_sub(card, options)
	if chosen >= 0 and options.has(chosen):
		card.sub_type = chosen
		card.card_name = CardData.get_type_name(chosen)
		card.description = CardData.CARD_DESCRIPTIONS.get(chosen, "")
		card.hidden_category = ""
		card.hidden_original_sub_type = -1
		_claim_equipment_name(chosen, card)
		_public_result("%s 声明被顶替的暗置装备为【%s】" % [actor.player_name, card.card_name])
	deck.discard(card)

func _resolve_tim_breath_win(tim: Player, actor: Player, reviewable_breath_discards: Array[CardBase] = []) -> int:
	var generation = _dying_lifecycle_generation
	var revision = turn_manager.get_context_revision()
	var reset = tim.general_reset_revision
	var snapshot = HandSelection.new(tim)
	var card_options = _tim_breath_card_options(tim)
	var win_valid = func():
		return not _game_over and generation == _dying_lifecycle_generation and turn_manager.same_effect_context(revision) \
			and is_instance_valid(tim) and tim.is_alive() and is_instance_valid(actor) and not actor.is_dead() \
			and tim.general_reset_revision == reset
	var mode := "damage"
	var chosen_sub := -1
	var preset_mount_slot := ""
	if not card_options.is_empty():
		if _tim_breath_win_override.is_valid():
			var reply = await _tim_breath_win_override.call(tim, actor, card_options.duplicate(true), win_valid)
			if not win_valid.call() or (typeof(reply) == TYPE_INT and reply == CHOICE_INVALID):
				return CHOICE_INVALID
			if reply is Dictionary and str(reply.get("mode", "damage")) == "card":
				var candidate_sub = int(reply.get("sub", -1))
				if card_options.any(func(opt): return int(opt.sub) == candidate_sub):
					mode = "card"
					chosen_sub = candidate_sub
					preset_mount_slot = str(reply.get("mount_slot", ""))
		elif not _is_human(tim):
			var actor_key = ActorIdentity.key_for(players, unit_registry, actor)
			var target_seat = int(actor_key) if typeof(actor_key) == TYPE_INT else -1
			if target_seat >= 0:
				var ai_pick = TimPolicy.choose_breath_reward(_ai_observation(tim), target_seat, card_options)
				if str(ai_pick.get("mode", "damage")) == "card":
					var idx = int(ai_pick.get("index", -1))
					if idx >= 0 and idx < card_options.size():
						mode = "card"
						chosen_sub = int(card_options[idx].sub)
		else:
			_set_input_player(tim)
			var reward_pick = await _show_choice_popup("【呼吸】拼点获胜！选择对 %s 的奖励（超时默认造成1点伤害）：" % actor.player_name, ["造成1点伤害", "对其使用一张牌"], win_valid, false)
			if reward_pick == CHOICE_INVALID or not win_valid.call():
				return CHOICE_INVALID
			if reward_pick == 1:
				var labels = card_options.map(func(opt): return CardData.get_type_name(int(opt.sub)))
				_set_input_player(tim)
				var card_pick = await _show_sao_reveal_picker(labels, win_valid, "【呼吸】选择对 %s 使用的一张牌（取消/超时改为造成1点伤害）：" % actor.player_name, true)
				if card_pick == CHOICE_INVALID or not win_valid.call():
					return CHOICE_INVALID
				if card_pick >= 0 and card_pick < card_options.size():
					mode = "card"
					chosen_sub = int(card_options[card_pick].sub)
	if mode != "card" or chosen_sub < 0 or tim.hand != snapshot.hand or tim.determined_cards != snapshot.determined:
		var dmg_fallback = await _deal_damage_result(tim, actor, 1, EffectChain.DamageType.PHYSICAL)
		return CHOICE_INVALID if dmg_fallback.invalidated else 0
	var used_card = HandPayment.take_card(tim, chosen_sub)
	if used_card == null:
		var dmg_nil = await _deal_damage_result(tim, actor, 1, EffectChain.DamageType.PHYSICAL)
		return CHOICE_INVALID if dmg_nil.invalidated else 0
	var slot_kind = CardData.get_equipment_slot_type(chosen_sub)
	var settled_breath_action: CardActionEvent = null
	if not slot_kind.is_empty():
		var target_slot: String = slot_kind
		if slot_kind == "mount":
			var free_slot = actor.get_free_mount_slot()
			if not free_slot.is_empty():
				target_slot = free_slot
			else:
				var m_slots = actor.get_mount_slots()
				if preset_mount_slot != "" and m_slots.has(preset_mount_slot):
					target_slot = preset_mount_slot
				elif _is_human(tim):
					var m_labels = m_slots.map(func(s): return "%s：%s" % [Player.EQUIP_SLOT_NAMES[s], "暗置装备" if actor.equipment.get(s, -1) == CardData.CardSubType.HIDDEN_EQUIPMENT else CardData.get_type_name(actor.equipment[s])])
					_set_input_player(tim)
					var mp = await _show_sao_reveal_picker(m_labels, win_valid, "【呼吸】%s 坐骑槽已满，选择要顶替的一匹坐骑：" % actor.player_name, false)
					if mp == CHOICE_INVALID or not win_valid.call():
						deck.discard(used_card)
						return CHOICE_INVALID
					target_slot = m_slots[0] if mp < 0 or mp >= m_slots.size() else m_slots[mp]
				else:
					target_slot = m_slots[0]
		var eq_action = _record_card_action(tim, used_card, CardActionEvent.Kind.USE, true, false, [actor])
		if await _before_heinrich_card_effect(eq_action, chosen_sub) == CHOICE_INVALID or not win_valid.call():
			deck.discard(used_card)
			_abandon_card_actions([eq_action])
			return CHOICE_INVALID
		if slot_kind != "mount" and _actor_has_unreplaceable_equipment(actor, target_slot):
			deck.discard(used_card)
			_public_result("%s 装备栏位不可顶替，【%s】空发入弃" % [actor.player_name, used_card.card_name])
			_complete_card_actions([eq_action])
			_sync_all_ui()
			return 0
		var old_sub: int = actor.equipment.get(target_slot, -1)
		var old_card = actor.remove_equipment(target_slot)
		actor.equip_card_to_slot(target_slot, used_card)
		if slot_kind in ["weapon", "armor"]:
			_claim_equipment_name(chosen_sub, used_card)
		if old_card != null:
			if old_sub == CardData.CardSubType.HIDDEN_EQUIPMENT and slot_kind != "mount":
				await _declare_replaced_hidden_equipment(actor, old_card, chosen_sub)
			else:
				deck.discard(old_card)
		_public_result("%s 通过【呼吸】强制为 %s 装备【%s】" % [tim.player_name, actor.player_name, used_card.card_name])
		if await _await_hand_awakening(tim) == CHOICE_INVALID:
			_abandon_card_actions([eq_action])
			return CHOICE_INVALID
		_complete_card_actions([eq_action])
		if eq_action.settlement_completed:
			settled_breath_action = eq_action
		if not _pending_steve_prep_learners.is_empty():
			await _flush_steve_prep_learners()
		_sync_all_ui()
		await _after_tim_breath_card_win(settled_breath_action)
		return 0
	if chosen_sub in JACK_GANG_DELAYED_TRICKS:
		used_card.source_seat = tim.seat_index
		used_card.judgment_nullification_count = _sally_response_count(tim)
		var d_action = _record_card_action(tim, used_card, CardActionEvent.Kind.USE, true, false, [actor])
		if await _before_philipp_english(d_action, chosen_sub) == CHOICE_INVALID \
				or await _before_heinrich_card_effect(d_action, chosen_sub) == CHOICE_INVALID \
				or await _await_hand_awakening(tim) == CHOICE_INVALID or _game_over \
				or revision != turn_manager.get_context_revision() or generation != _dying_lifecycle_generation:
			deck.discard(used_card)
			_abandon_card_actions([d_action])
			return CHOICE_INVALID
		used_card.judgment_unrespondable = d_action.philipp_unrespondable
		if _has_character_body(actor) and not actor.is_dead() and not actor.blocks_delayed_trick(chosen_sub) and not _has_delayed_card(actor, chosen_sub):
			actor.judgment_cards.append(used_card)
			_public_result("%s 对 %s 使用【%s】，置入其判定区" % [tim.player_name, actor.player_name, used_card.card_name])
		else:
			deck.discard(used_card)
			_public_result("%s 对 %s 使用【%s】无效，空发入弃" % [tim.player_name, actor.player_name, used_card.card_name])
		_complete_card_actions([d_action])
		if d_action.settlement_completed:
			settled_breath_action = d_action
		if not _pending_steve_prep_learners.is_empty():
			await _flush_steve_prep_learners()
		_sync_all_ui()
		await _after_tim_breath_card_win(settled_breath_action)
		return 0
	deck.discard(used_card)
	if chosen_sub in [CardData.CardSubType.STRIKE, CardData.CardSubType.FIRE_STRIKE, CardData.CardSubType.THUNDER_STRIKE]:
		var rage = _rage_bonus(tim)
		var base_damage = 1 + tim.consume_wine_bonus() + rage
		var s_action = _record_card_action(tim, used_card, CardActionEvent.Kind.USE, true, false, [actor])
		if await _before_philipp_english(s_action, chosen_sub, [actor], base_damage) == CHOICE_INVALID \
				or await _before_heinrich_card_effect(s_action, chosen_sub) == CHOICE_INVALID \
				or await _record_strike_played(tim) == CHOICE_INVALID or _game_over \
				or revision != turn_manager.get_context_revision() or generation != _dying_lifecycle_generation:
			_abandon_card_actions([s_action])
			return CHOICE_INVALID
		_sync_all_ui()
		var element = EffectChain.DamageType.FIRE if chosen_sub == CardData.CardSubType.FIRE_STRIKE else (EffectChain.DamageType.THUNDER if chosen_sub == CardData.CardSubType.THUNDER_STRIKE else EffectChain.DamageType.PHYSICAL)
		var dealt = await _execute_single_strike(tim, actor, used_card, chosen_sub, element, base_damage, true, [actor], true, s_action.philipp_unrespondable, [], rage)
		if (dealt is int and dealt == CHOICE_INVALID) or revision != turn_manager.get_context_revision() or generation != _dying_lifecycle_generation:
			_abandon_card_actions([s_action])
			return CHOICE_INVALID
		if dealt and not _game_over and revision == turn_manager.get_context_revision():
			if await _try_calamity_transfer(tim) == CHOICE_INVALID:
				_abandon_card_actions([s_action])
				return CHOICE_INVALID
		_complete_card_actions([s_action])
		if s_action.settlement_completed:
			settled_breath_action = s_action
			if deck.discard_top() == used_card:
				reviewable_breath_discards.append(used_card)
		if not _pending_steve_prep_learners.is_empty():
			await _flush_steve_prep_learners()
		_sync_all_ui()
		await _after_tim_breath_card_win(settled_breath_action)
		return 0
	if chosen_sub in [CardData.CardSubType.PEACH, CardData.CardSubType.WINE]:
		var b_action = _record_card_action(tim, used_card, CardActionEvent.Kind.USE, true, false, [actor])
		if await _before_heinrich_card_effect(b_action, chosen_sub) == CHOICE_INVALID \
				or await _await_hand_awakening(tim) == CHOICE_INVALID or _game_over \
				or revision != turn_manager.get_context_revision() or generation != _dying_lifecycle_generation:
			_abandon_card_actions([b_action])
			return CHOICE_INVALID
		if chosen_sub == CardData.CardSubType.PEACH:
			if actor.hp < actor.max_hp:
				_heal_with_staff(tim, actor)
			else:
				_public_result("%s 对满血 %s 使用【桃】，空发入弃" % [tim.player_name, actor.player_name])
		else:
			_apply_wine_attack_bonus(actor)
		_complete_card_actions([b_action])
		if b_action.settlement_completed:
			settled_breath_action = b_action
			reviewable_breath_discards.append(used_card)
		if not _pending_steve_prep_learners.is_empty():
			await _flush_steve_prep_learners()
		_sync_all_ui()
		await _after_tim_breath_card_win(settled_breath_action)
		return 0
	var t_scope: Array[Player] = [actor]
	var t_action = _record_card_action(tim, used_card, CardActionEvent.Kind.USE, true, false, t_scope)
	if await _before_philipp_english(t_action, chosen_sub, t_scope, 1) == CHOICE_INVALID \
			or await _before_heinrich_card_effect(t_action, chosen_sub) == CHOICE_INVALID \
			or await _await_hand_awakening(tim) == CHOICE_INVALID or _game_over \
			or revision != turn_manager.get_context_revision() or generation != _dying_lifecycle_generation:
		_abandon_card_actions([t_action])
		return CHOICE_INVALID
	var t_actions: Array[CardActionEvent] = [t_action]
	var action_valid = func():
		return not _game_over and generation == _dying_lifecycle_generation and turn_manager.same_effect_context(revision) \
			and _has_character_body(tim) and _has_character_body(actor) and actor.is_alive() and not _is_kneeling(actor)
	match chosen_sub:
		CardData.CardSubType.DUEL:
			turn_manager.use_card("duel", TurnManager.INDEPENDENT_CARD_USE)
			if action_valid.call():
				var dr = await _play_duel(tim, actor, true, _is_philipp_unrespondable(t_actions), true)
				if (dr is int and dr == CHOICE_INVALID) or not turn_manager.same_effect_context(revision) or generation != _dying_lifecycle_generation:
					_abandon_card_actions(t_actions)
					return CHOICE_INVALID
			_complete_card_actions(t_actions)
			if t_action.settlement_completed and deck.discard_top() == used_card:
				reviewable_breath_discards.append(used_card)
		CardData.CardSubType.SNATCH, CardData.CardSubType.DISMANTLE:
			if not action_valid.call() or (actor.hand_size() == 0 and actor.get_equip_slots().is_empty() and actor.judgment_cards.is_empty()):
				turn_manager.use_card("steal", TurnManager.INDEPENDENT_CARD_USE)
				_public_result("%s 对无牌可动 %s 使用【%s】，空发入弃" % [tim.player_name, actor.player_name, used_card.card_name])
				_complete_card_actions(t_actions)
			else:
				var original_mounts: Array[CardBase] = []
				if chosen_sub == CardData.CardSubType.DISMANTLE:
					for slot in actor.get_mount_slots():
						var mount = actor.get_equipment_card(slot)
						if mount != null and mount.sub_type in [CardData.CardSubType.MOUNT_PLUS, CardData.CardSubType.MOUNT_MINUS]:
							original_mounts.append(mount)
				await _resolve_paid_steal(tim, actor, chosen_sub == CardData.CardSubType.SNATCH, "", t_actions, action_valid, true, TurnManager.INDEPENDENT_CARD_USE, false)
				# UB-Q23 follows the discarded mount at the top, not Dismantle itself.
				var top = deck.discard_top()
				if t_action.settlement_completed and original_mounts.has(top):
					reviewable_breath_discards.append(top)
		CardData.CardSubType.IRON_CHAIN:
			await _resolve_paid_iron_chain(tim, [actor], t_actions)
		CardData.CardSubType.BORROWED_SWORD:
			if not action_valid.call() or _equipment_resource_for_pick(actor, "weapon") == null or _get_strike_targets(actor).is_empty():
				turn_manager.use_card("borrowed_sword", TurnManager.INDEPENDENT_CARD_USE)
				_public_result("%s 对 %s 使用【借刀杀人】无合法武器或杀目标，空发入弃" % [tim.player_name, actor.player_name])
				_complete_card_actions(t_actions)
			else:
				var b_valid = func(): return not _game_over and generation == _dying_lifecycle_generation and turn_manager.same_effect_context(revision) and _has_character_body(tim) and _has_character_body(actor)
				await _resolve_paid_borrowed_sword(tim, actor, t_actions, b_valid, TurnManager.INDEPENDENT_CARD_USE)
		CardData.CardSubType.BARBARIAN_INVASION:
			await _resolve_paid_aoe(tim, CardData.CardSubType.STRIKE, "南蛮入侵", "杀", t_actions, revision, [actor], TurnManager.INDEPENDENT_CARD_USE, true)
		CardData.CardSubType.VOLLEY_OF_ARROWS:
			await _resolve_paid_aoe(tim, CardData.CardSubType.DODGE, "万箭齐发", "闪", t_actions, revision, [actor], TurnManager.INDEPENDENT_CARD_USE, true)
		CardData.CardSubType.PEACH_GARDEN:
			await _resolve_paid_peach_garden(tim, t_actions, revision, [actor], TurnManager.INDEPENDENT_CARD_USE, true)
			if t_action.settlement_completed and deck.discard_top() == used_card:
				reviewable_breath_discards.append(used_card)
		CardData.CardSubType.HARVEST:
			await _resolve_paid_harvest(tim, t_actions, revision, [actor], TurnManager.INDEPENDENT_CARD_USE, true)
		CardData.CardSubType.DISARM:
			await _resolve_paid_disarm(tim, t_actions, revision, [actor], TurnManager.INDEPENDENT_CARD_USE, true)
		_:
			_complete_card_actions(t_actions)
	if not _pending_steve_prep_learners.is_empty():
		if await _flush_steve_prep_learners() == CHOICE_INVALID:
			return CHOICE_INVALID
	_sync_all_ui()
	if t_action.settlement_completed:
		await _after_tim_breath_card_win(t_action)
	return 0

func _after_tim_breath_card_win(settled_action: CardActionEvent) -> void:
	if _game_over or _steve_review_in_progress or settled_action == null or not settled_action.settlement_completed:
		return
	if settled_action.sub_type == CardData.CardSubType.PEACH and not _dying_contexts.is_empty():
		for dying_target in _dying_contexts.keys():
			if _steve_review_in_progress: break
			var rescuer = _egg_rescue_turns.get(dying_target)
			if is_instance_valid(rescuer) and rescuer.has_steve_learning():
				await _maybe_steve_review_rescue_peach(rescuer, dying_target, settled_action)
	if not _steve_review_in_progress:
		var play_actor = _play_actor()
		if is_instance_valid(play_actor) and play_actor.has_steve_learning() and _can_use_play_skill(play_actor):
			await _maybe_steve_review_play_card(play_actor, settled_action)

func _flush_steve_prep_learners() -> int:
	if _pending_steve_prep_learners.is_empty() or _game_over:
		_pending_steve_prep_learners.clear()
		return 0
	var queue = _pending_steve_prep_learners.duplicate()
	_pending_steve_prep_learners.clear()
	for actor in queue:
		if _game_over or not is_instance_valid(actor) or actor.is_dead():
			continue
		if await _learn_steve_skill(actor, "预习") == CHOICE_INVALID:
			return CHOICE_INVALID
	return 0

func _flush_tim_farming_gains() -> int:
	if _pending_tim_farming_gains.is_empty() or _game_over:
		_pending_tim_farming_gains.clear()
		return 0
	var queue = _pending_tim_farming_gains.duplicate()
	_pending_tim_farming_gains.clear()
	for farmer in queue:
		if _game_over or not is_instance_valid(farmer) or farmer.is_dead():
			continue
		var res = await _run_steve_borrowed_effect(farmer, "种田", func():
			if await _learn_steve_skill(farmer, "种田") == CHOICE_INVALID:
				return CHOICE_INVALID
			var lose_farm = func(t: Player) -> int:
				t.farm_empty_fields += 1
				_public_result("%s 借来的【种田】：获得1块空田（空田%d，好田%d）" % [t.player_name, t.farm_empty_fields, t.farm_good_fields])
				return 1
			return await _check_tim_breath(farmer, "种田", [], lose_farm)
		)
		if res == CHOICE_INVALID:
			return CHOICE_INVALID
	return 0

func _flush_tim_jiuchi_actors() -> int:
	if _pending_tim_jiuchi_actors.is_empty() or _game_over:
		_pending_tim_jiuchi_actors.clear()
		return 0
	var queue = _pending_tim_jiuchi_actors.duplicate()
	_pending_tim_jiuchi_actors.clear()
	for nat in queue:
		if _game_over or not is_instance_valid(nat) or nat.is_dead():
			continue
		var res = await _run_steve_borrowed_effect(nat, "酒池", func():
			if await _learn_steve_skill(nat, "酒池") == CHOICE_INVALID:
				return CHOICE_INVALID
			var lose_wine = func(t: Player) -> int:
				_apply_wine_attack_bonus(t)
				_public_result("%s 借来的【酒池】：获得普通【酒】状态" % t.player_name)
				return 1
			return await _check_tim_breath(nat, "酒池", [], lose_wine)
		)
		if res == CHOICE_INVALID:
			return CHOICE_INVALID
	return 0

func _tim_breath_slander_lose(tim: Player) -> int:
	if _game_over or not is_instance_valid(tim) or tim.is_dead() or tim.max_hp <= 0:
		return 0
	var skills = _benny_supported_skill_losses(tim)
	var selected := 0
	if _is_human(tim):
		var options = ["失去1点体力上限"]
		options.append_array(skills.map(func(skill_id): return "暂失【%s】" % skill_id))
		var valid = func(): return not _game_over and is_instance_valid(tim) and tim.is_alive() and tim.max_hp > 0
		_set_input_player(tim)
		selected = await _show_choice_popup("【恶意中伤他人】请选择一项", options, valid, false)
		if selected == CHOICE_INVALID or not valid.call():
			return CHOICE_INVALID
	elif not skills.is_empty():
		selected = 1
	var lost = "" if selected <= 0 else skills[selected - 1]
	if lost.is_empty():
		tim.max_hp -= 1
		tim.hp = mini(tim.hp, tim.max_hp)
		_public_result("%s 因【呼吸】失败触发【恶意中伤他人】，失去1点体力上限" % tim.player_name)
		_sync_all_ui()
		if tim.max_hp == 0:
			var dr = await _resolve_dying(tim, null, "benny_zero_max_hp")
			if typeof(dr) == TYPE_INT and dr == CHOICE_INVALID:
				return CHOICE_INVALID
	else:
		_apply_benny_skill_loss(tim, lost)
		_public_result("%s 因【呼吸】失败触发【恶意中伤他人】，暂失【%s】" % [tim.player_name, lost])
		_sync_all_ui()
	return 1

func _tim_rotate_non_lord_identities(p: Player, first: Player, second: Player, tim: Player) -> bool:
	if tim.identity == "主公" or first.identity == "主公" or second.identity == "主公":
		return false
	var order: Array[Player] = []
	for body in _spatial_from(p):
		if body in [first, second, tim] and not order.has(body):
			order.append(body)
	if order.size() != 3:
		return false
	if game_mode == MODE_AMBITIOUS_IDENTITY:
		if _ambitious_state == null or not _ambitious_state.valid():
			return false
		return _ambitious_state.exchange_non_lord_identities(order[0], order[2]) and _ambitious_state.exchange_non_lord_identities(order[1], order[2])
	return order[0].exchange_non_lord_identity(order[2]) and order[1].exchange_non_lord_identity(order[2])

func _perform_spy_with_breath(p: Player, recipients: Array[Player]) -> int:
	return await _run_steve_borrowed_effect(p, "间谍", _perform_spy_with_breath_effect.bind(p, recipients))

func _perform_spy_with_breath_effect(p: Player, recipients: Array[Player]) -> int:
	if not _spy_eligible(p) or _play_skill_execution_busy() or recipients.size() != 2 or recipients[0] == recipients[1] \
			or not recipients.all(func(target): return _spy_target_valid(p, target)):
		return 0
	var first = recipients[0]
	var second = recipients[1]
	var rotated_tim: Array[Player] = []
	p.spy_used = true
	if await _learn_steve_skill(p, "间谍") == CHOICE_INVALID:
		return CHOICE_INVALID
	var lose_spy = func(tim: Player) -> int:
		if tim.identity == "主公" or not _spy_target_valid(p, tim):
			return 0
		if not rotated_tim.is_empty():
			return 0
		rotated_tim.append(tim)
		return 1
	if await _check_tim_breath(p, "间谍", recipients, lose_spy) == CHOICE_INVALID:
		return CHOICE_INVALID
	if not _has_character_body(first) or not _has_character_body(second) or first.is_dead() or second.is_dead():
		return CHOICE_INVALID
	var ok := false
	if rotated_tim.size() == 1 and is_instance_valid(rotated_tim[0]) and not rotated_tim[0].is_dead():
		ok = _tim_rotate_non_lord_identities(p, first, second, rotated_tim[0])
		if ok:
			_history_event("skill", "%s 发动【间谍】并因【呼吸】三方轮换身份（%s、%s、%s）" % [p.player_name, first.player_name, second.player_name, rotated_tim[0].player_name], p, [first, second, rotated_tim[0]])
	else:
		if game_mode == MODE_AMBITIOUS_IDENTITY:
			ok = _ambitious_state != null and _ambitious_state.valid() and _ambitious_state.exchange_non_lord_identities(first, second)
		else:
			ok = first.exchange_non_lord_identity(second)
		if ok:
			_history_event("skill", "%s 发动【间谍】：交换 %s 与 %s 的身份" % [p.player_name, first.player_name, second.player_name], p, recipients)
	_sync_all_ui()
	return 1 if ok else CHOICE_INVALID

func _tim_rotate_meiyong_entries(p: Player, a: Player, b: Player, pending: Array, tim: Player, action_valid: Callable) -> int:
	if not _equipment_swap_target_valid(p, tim) or not action_valid.call():
		return 0
	var order: Array[Player] = []
	for body in _spatial_from(p):
		if body in [a, b, tim] and not order.has(body):
			order.append(body)
	if order.size() != 3:
		return 0
	var rotated_any := false
	for entry in pending:
		if not entry.ok:
			continue
		var slot_map: Dictionary = {a: entry.slot_a, b: entry.slot_b, tim: entry.slot_a if entry.zone == "mount" else entry.zone}
		var slots: Array[String] = [slot_map[order[0]], slot_map[order[1]], slot_map[order[2]]]
		var cards: Array = []
		var hidden_flags: Array[bool] = []
		var any_present := false
		for i in 3:
			var holder: Player = order[i]
			var sl: String = slots[i]
			var c = _equipment_resource_for_pick(holder, sl)
			cards.append(c)
			hidden_flags.append(holder.equipment.get(sl, -1) == CardData.CardSubType.HIDDEN_EQUIPMENT)
			if c != null:
				any_present = true
		if not any_present:
			continue
		var boundary = await _before_external_card_loss(p, "equipment_swap", _equipment_loss_atoms(tim, [slot_map[tim]]), action_valid)
		if boundary == CardLossTransaction.Outcome.INVALIDATED:
			return CHOICE_INVALID
		if boundary == CardLossTransaction.Outcome.PREVENTED:
			rotated_any = true
			continue
		for i in 3:
			order[i].remove_equipment(slots[i])
		for i in 3:
			var src_card: CardBase = cards[i]
			if src_card == null:
				continue
			var dest_idx = (i + 1) % 3
			var dest: Player = order[dest_idx]
			var dest_slot: String = slots[dest_idx]
			if hidden_flags[i]:
				dest.equip_hidden_card_to_slot(dest_slot, src_card)
			else:
				dest.equip_card_to_slot(dest_slot, src_card)
		for i in 3:
			if cards[i] != null and hidden_flags[i]:
				var dest_idx = (i + 1) % 3
				await _declare_exchanged_hidden_equipment(order[i], order[dest_idx], slots[dest_idx], cards[i])
				if not action_valid.call():
					return CHOICE_INVALID
		rotated_any = true
	return 1 if rotated_any else 0

# ============================
#  I05l：桑尼·泰姆【时光交错】【相位俯冲】【时空断裂】
# ============================

func _run_sunny_time_phase_dive(p: Player, current: Callable) -> int:
	return await _run_steve_borrowed_effect(p, "相位俯冲", _run_sunny_time_phase_dive_effect.bind(p, current))

func _run_sunny_time_phase_dive_effect(p: Player, current: Callable) -> int:
	if not is_instance_valid(p) or not p.is_alive() or not p.has_sunny_time_phase_dive():
		return 0
	if not _skill_active_for_turn(p, "相位俯冲"):
		return 0
	p.sunny_time_phase_dive_mode = 0
	p.sunny_time_phase_dive_turn = -1
	var chosen := 0
	if _sunny_time_phase_dive_override.is_valid():
		var reply = await _sunny_time_phase_dive_override.call(p, current)
		if not current.call() or (typeof(reply) == TYPE_INT and reply == CHOICE_INVALID):
			return CHOICE_INVALID
		chosen = int(reply)
	elif not _is_human(p):
		chosen = SunnyTimePolicy.choose_phase_dive(_ai_observation(p))
	else:
		_set_input_player(p)
		var idx = await _show_choice_popup("是否发动【相位俯冲】？\n1. 本回合决斗不可响应且距离≤3（对杰基仍须先出2杀）\n2. 本回合决斗造成的伤害+1", ["1. 不可响应且距≤3", "2. 决斗伤害+1"], current, true)
		if idx == CHOICE_INVALID or not current.call():
			return CHOICE_INVALID
		chosen = idx + 1 if idx in [0, 1] else 0
	if chosen not in [1, 2]:
		return 0
	var ei_pd = await _check_confirmed_skill_ei(p, "相位俯冲", current)
	if ei_pd == CHOICE_INVALID or not current.call():
		return CHOICE_INVALID
	if ei_pd == 1:
		return 0
	p.sunny_time_phase_dive_mode = chosen
	p.sunny_time_phase_dive_turn = turn_manager.turn_id
	var desc = "决斗不可响应且距≤3" if chosen == 1 else "决斗伤害+1"
	_history_event("skill", "%s 发动【相位俯冲】选项%d：%s" % [p.player_name, chosen, desc], p)
	_public_result("%s 发动【相位俯冲】选项%d（%s）" % [p.player_name, chosen, desc])
	if await _check_tim_breath(p, "相位俯冲", [], func(_t): return 1) == CHOICE_INVALID: return CHOICE_INVALID
	_sync_all_ui()
	return 0

func _sunny_time_fracture_actors(victim: Player) -> Array[Player]:
	var result: Array[Player] = []
	# I05l-Q2.1 Option 1: formal player final death only (Mountains & Fire Dragons excluded).
	if not is_instance_valid(victim) or not players.has(victim):
		return result
	for body in _character_order_from(victim):
		if body == victim or not players.has(body):
			continue
		if not body.is_alive() or not body.has_sunny_time_fracture() or not _skill_active_for_turn(body, "时空断裂"):
			continue
		# I05l-Q2.2 Option 2: same mountain region only.
		if not _mountain_effect_reaches(_retained_effect_anchor(body), victim):
			continue
		result.append(body)
	return result

func _on_extra_turn_restored(old_rev: int, _new_rev: int) -> void:
	for i in range(_extra_turn_waiters.size() - 1, -1, -1):
		var waiter = _extra_turn_waiters[i]
		if int(waiter.get("saved_rev", -1)) == old_rev:
			_extra_turn_waiters.remove_at(i)
			waiter.answer.submit(1)
			return

func _release_all_extra_turn_waiters() -> void:
	var pending = _extra_turn_waiters.duplicate()
	_extra_turn_waiters.clear()
	for waiter in pending:
		if waiter.has("answer") and not waiter.answer.settled:
			waiter.answer.submit(CHOICE_INVALID)

func _maybe_timeweave_after_extra(finished_pid: int) -> bool:
	if _game_over or turn_manager._extra_frames.is_empty() or turn_manager.rounds == null:
		return false
	# Only offer after an EXTRA turn frame ends, never after an already-inserted ORDINARY frame.
	if turn_manager.rounds.current().get("kind", -1) != RoundLedger.Kind.EXTRA:
		return false
	var ledger = turn_manager.rounds
	var finished_player: Player = players[finished_pid] if finished_pid >= 0 and finished_pid < players.size() else null
	var candidates: Array = _timeweave_candidates(finished_player)
	for actor in candidates:
		if not _has_character_body(actor) or not actor.is_alive() or actor.facedown \
				or not _timeweave_candidate_enabled(actor) or not _skill_active_for_turn(actor, "时光交错"):
			continue
		if not ledger.pending_seats().has(actor.seat_index):
			continue
		if finished_player != null and _mountain_rules_enabled and not mountain_space.ids().is_empty():
			if not _mountain_effect_reaches(_retained_effect_anchor(actor), finished_player):
				continue
		var generation = _dying_lifecycle_generation
		var revision = turn_manager.get_context_revision()
		var allowed = func():
			return not _game_over and generation == _dying_lifecycle_generation and turn_manager.same_effect_context(revision) \
				and actor.is_alive() and not actor.facedown and _timeweave_candidate_enabled(actor) \
				and _skill_active_for_turn(actor, "时光交错") and ledger == turn_manager.rounds \
				and ledger.pending_seats().has(actor.seat_index) and not turn_manager._extra_frames.is_empty()
		var choice: int
		if _timeweave_choice_override.is_valid():
			choice = await _timeweave_choice_override.call(actor, -1)
		elif not _is_human(actor):
			choice = 0 if SunnyTimePolicy.should_insert_timeweave(_ai_observation(actor), true) else 1
		else:
			_set_input_player(actor)
			choice = await _show_choice_popup("【时光交错】额外回合已结束，本轮是否现在行动？", ["现在行动", "不插入，继续等待"], allowed, false)
		if choice == CHOICE_INVALID or not allowed.call():
			return false
		if choice == 0:
			var tw_extra: int = await _run_steve_borrowed_effect(actor, "时光交错", func() -> int:
				if finished_player != null and actor.seat_index != finished_pid:
					ledger.relocate_after(actor.seat_index, finished_pid)
					_layout_player_panels()
				_public_result("%s 发动【时光交错】，在额外回合结束后插入本轮普通回合！" % actor.player_name)
				if await _learn_steve_skill(actor, "时光交错") == CHOICE_INVALID: return CHOICE_INVALID
				if await _check_tim_breath(actor, "时光交错") == CHOICE_INVALID: return CHOICE_INVALID
				return 0
			)
			if tw_extra != 0: return false
			if turn_manager.replace_extra_with_ordinary(actor.seat_index):
				return true
	return false

func _run_sunny_time_extra_turn(actor: Player) -> void:
	if _game_over or not is_instance_valid(actor) or not actor.is_alive() or turn_manager.rounds == null:
		return
	var prev_input = _input_seat
	var prev_start_owner = _start_phase_owner
	var prev_play_visible = _play_btn.visible
	var prev_end_visible = _end_play_btn.visible
	var prev_pd_mode = actor.sunny_time_phase_dive_mode
	var prev_pd_turn = actor.sunny_time_phase_dive_turn
	var prev_reset_rev = actor.general_reset_revision
	var saved_rev = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	var answer = ChoicePromptAnswer.new()
	var waiter = {"saved_rev": saved_rev, "answer": answer}
	_extra_turn_waiters.append(waiter)
	_start_phase_owner = -1
	var begin_res: int = await _run_steve_borrowed_effect(actor, "时空断裂", func() -> int:
		_history_event("skill", "%s 发动【时空断裂】：立即获得一个额外回合" % actor.player_name, actor)
		_public_result("%s 发动【时空断裂】，立即获得一个额外回合！" % actor.player_name)
		if await _learn_steve_skill(actor, "时空断裂") == CHOICE_INVALID or _game_over or generation != _dying_lifecycle_generation or not actor.is_alive():
			return CHOICE_INVALID
		if await _check_tim_breath(actor, "时空断裂") == CHOICE_INVALID or _game_over or generation != _dying_lifecycle_generation or not actor.is_alive():
			return CHOICE_INVALID
		if not turn_manager.begin_extra_turn(actor.seat_index):
			return CHOICE_INVALID
		return 0
	)
	if begin_res != 0:
		_extra_turn_waiters.erase(waiter)
		_start_phase_owner = prev_start_owner
		return
	if not answer.settled:
		await answer.answered
	_start_phase_owner = prev_start_owner
	if actor.general_reset_revision == prev_reset_rev and prev_pd_turn == turn_manager.turn_id and actor.has_sunny_time_phase_dive():
		actor.sunny_time_phase_dive_mode = prev_pd_mode
		actor.sunny_time_phase_dive_turn = prev_pd_turn
	else:
		actor.sunny_time_phase_dive_mode = 0
		actor.sunny_time_phase_dive_turn = -1
	if not _game_over and generation == _dying_lifecycle_generation:
		_input_seat = prev_input
		_play_btn.visible = prev_play_visible
		_end_play_btn.visible = prev_end_visible
		_refresh_status_line()
		_sync_all_ui()

func _activate_farming_upgrade(p: Player) -> int:
	if not _has_farming_skill(p) or not _can_use_play_skill(p) or not players.has(p) \
			or not _skill_active_for_turn(p, "种田") or p.farm_empty_fields < 1 \
			or p.hand_size() < 2 or _play_skill_execution_busy(): return 0
	return await _run_steve_borrowed_effect(p, "种田", _activate_farming_upgrade_effect.bind(p))

func _activate_farming_upgrade_effect(p: Player) -> int:
	if not _has_farming_skill(p) or not _can_use_play_skill(p) or not players.has(p) \
			or not _skill_active_for_turn(p, "种田") or p.farm_empty_fields < 1 \
			or p.hand_size() < 2 or _play_skill_execution_busy(): return 0
	for child in _detail_popup_root.get_children(): child.queue_free()
	_detail_popup_root.visible = false
	var lease = {"owner": p}
	_farming_upgrade_pending = lease
	var generation = _dying_lifecycle_generation
	var revision = turn_manager.get_context_revision()
	var general = p.awakening_revision
	var empty = p.farm_empty_fields
	var good = p.farm_good_fields
	var current = func():
		return _has_farming_skill(p) and generation == _dying_lifecycle_generation \
			and turn_manager.same_effect_context(revision) and is_same(_farming_upgrade_pending, lease) \
			and _can_use_play_skill(p) and _skill_active_for_turn(p, "种田") \
			and p.awakening_revision == general
	var valid = func(): return current.call() and p.farm_empty_fields == empty and p.farm_good_fields == good
	var intercepted := [false]
	var before_payment = func() -> bool:
		var status = await _check_confirmed_skill_ei(p, "种田", valid)
		intercepted[0] = status == 1
		return status == 0
	var paid = await _select_hand_discard_result(p, 2, false, valid, null, "chixiong", STEP_SECONDS, before_payment)
	var result = 0
	if paid == HandDiscardOutcome.PAID:
		if valid.call():
			var participants: Array[Player] = []
			var lose_up = func(t: Player) -> int:
				if t.farm_empty_fields < 1: return 0
				participants.append(t)
				return 1
			if await _check_tim_breath(p, "种田", [], lose_up) == CHOICE_INVALID or not current.call() or p.farm_empty_fields < 1:
				result = CHOICE_INVALID
			else:
				p.farm_empty_fields -= 1
				p.farm_good_fields += 1
				_history_event("skill", "%s 发动【种田】：两张手牌将1块空田升级为好田（空田%d，好田%d）" \
					% [p.player_name, p.farm_empty_fields, p.farm_good_fields], p)
				for participant in participants:
					participant.farm_empty_fields -= 1
					participant.farm_good_fields += 1
					_public_result("%s 借来的【种田】：1块空田升级为好田（空田%d，好田%d）" % [
						participant.player_name, participant.farm_empty_fields, participant.farm_good_fields])
				_sync_all_ui()
				result = 1
		else: result = CHOICE_INVALID
	elif not intercepted[0] and paid != HandDiscardOutcome.DECLINED:
		result = CHOICE_INVALID
	if is_same(_farming_upgrade_pending, lease): _farming_upgrade_pending = {}
	return result

func _activate_hushan(p: Player) -> int:
	return await _run_steve_borrowed_effect(p, "护山", _activate_hushan_effect.bind(p))

func _activate_hushan_effect(p: Player) -> int:
	if not _has_mountain_skill(p, "护山") \
			or not _can_use_play_skill(p) or p.hand_size() < 1 \
			or turn_manager.phase_skill_used("hushan",p.seat_index) or _play_skill_execution_busy(): return 0
	var targets = unit_registry.active_units().filter(func(body): return _is_mountain_body(body) and body.is_alive() and _has_damage_target_body(body))
	if targets.is_empty(): return 0
	for child in _detail_popup_root.get_children(): child.queue_free()
	_detail_popup_root.visible = false
	var generation = _dying_lifecycle_generation
	var registry_generation = unit_registry.generation()
	var revision = turn_manager.get_context_revision()
	var general = p.awakening_revision
	var original_hand = HandSelection.new(p)
	var lease = {"owner":p,"skill":"hushan"}
	_jim_mountain_skill_pending = lease
	var continuation = func():
		return not _game_over and generation == _dying_lifecycle_generation \
			and revision == turn_manager.get_context_revision() and is_same(_jim_mountain_skill_pending,lease) \
			and _can_use_play_skill(p) and _has_mountain_skill(p, "护山") and p.awakening_revision == general
	var authorized = func():
		return continuation.call() and registry_generation == unit_registry.generation() \
			and not turn_manager.phase_skill_used("hushan",p.seat_index)
	var choice_valid = func(): return authorized.call() and original_hand.hand == p.hand and original_hand.determined == p.determined_cards \
		and targets.all(func(body): return is_instance_valid(body) and body.is_alive() and _has_damage_target_body(body))
	var selected: int
	if _jim_mountain_target_override.is_valid(): selected = await _jim_mountain_target_override.call(p,targets.duplicate(),choice_valid)
	elif not _is_human(p):
		selected = -1
		for index in targets.size():
			if targets[index].hp < targets[index].max_hp:
				selected = index
				break
	else:
		_set_input_player(p)
		var texts: Array[String] = []
		var topology = _mountain_snapshot()
		if topology == null: selected = CHOICE_INVALID
		else:
			for index in targets.size():
				var body = targets[index]
				var position = topology.placements().filter(func(place): return place.id == unit_registry.id_for(body))[0]
				texts.append("山%d · %d→%d · %d/%d" % [index+1,position.left+1,position.right+1,body.hp,body.max_hp])
			selected = await _show_choice_popup("【护山】选择一座山，然后弃置1张手牌",texts,choice_valid)
	var result = 0
	if not choice_valid.call() or selected == CHOICE_INVALID:
		result = CHOICE_INVALID
	elif selected >= 0 and selected < targets.size():
		var target: Player = targets[selected]
		var id = unit_registry.id_for(target)
		# Q23: a full mountain still accepts the fee and consumes this PLAY's quota.
		var target_current = func(): return is_instance_valid(target) and _has_damage_target_body(target) \
			and unit_registry.id_for(target) == id and target.is_alive()
		var target_valid = func(): return authorized.call() and target_current.call()
		var intercepted := [false]
		var before_payment = func() -> bool:
			var status = await _check_confirmed_skill_ei(p, "护山", target_valid)
			intercepted[0] = status == 1
			return status == 0
		var paid = await _select_hand_discard_result(p, 1, false, target_valid, null, "chixiong", STEP_SECONDS, before_payment)
		if paid == HandDiscardOutcome.PAID:
			if target_valid.call():
				turn_manager.set_phase_skill_used("hushan",true,p.seat_index)
				if await _check_tim_breath(p, "护山", [target]) == CHOICE_INVALID or not continuation.call() or not target_current.call():
					result = CHOICE_INVALID
				else:
					target.heal(target.max_hp-target.hp)
					_history_event("skill","%s 发动【护山】，山恢复至体力上限" % p.player_name,p,[target])
					_sync_all_ui()
					result = 1
			else: result = CHOICE_INVALID # Paid cards are not refunded on invalidation.
		elif paid != HandDiscardOutcome.DECLINED and not intercepted[0]: result = CHOICE_INVALID
	elif selected != -1:
		result = CHOICE_INVALID # Invalid indices are not voluntary cancellation.
	if is_same(_jim_mountain_skill_pending,lease): _jim_mountain_skill_pending = {}
	return result

func _activate_yishan(p: Player) -> int:
	return await _run_steve_borrowed_effect(p, "移山", _activate_yishan_effect.bind(p))

func _activate_yishan_effect(p: Player) -> int:
	if not _has_mountain_skill(p, "移山") \
			or not _can_use_play_skill(p) or p.hand_size() < 1 \
			or turn_manager.phase_skill_used("yishan",p.seat_index) or _play_skill_execution_busy(): return 0
	var targets = unit_registry.active_units().filter(func(body): return _is_mountain_body(body) and body.is_alive() and _has_damage_target_body(body))
	if targets.is_empty() or not _ensure_mountain_space(): return 0
	for child in _detail_popup_root.get_children(): child.queue_free()
	_detail_popup_root.visible = false
	var generation = _dying_lifecycle_generation
	var registry_generation = unit_registry.generation()
	var revision = turn_manager.get_context_revision()
	var general = p.awakening_revision
	var original_hand = HandSelection.new(p)
	var space = mountain_space.markers()
	var live = _mountain_live_seats()
	var lease = {"owner":p,"skill":"yishan"}
	_jim_mountain_skill_pending = lease
	var continuation = func():
		return not _game_over and generation == _dying_lifecycle_generation \
			and revision == turn_manager.get_context_revision() and is_same(_jim_mountain_skill_pending,lease) \
			and _can_use_play_skill(p) and _has_mountain_skill(p, "移山") and p.awakening_revision == general
	var authorized = func():
		return continuation.call() and registry_generation == unit_registry.generation() \
			and not turn_manager.phase_skill_used("yishan",p.seat_index) \
			and space == mountain_space.markers() and live == _mountain_live_seats()
	var choice_valid = func(): return authorized.call() and original_hand.hand == p.hand and original_hand.determined == p.determined_cards \
		and targets.all(func(body): return is_instance_valid(body) and body.is_alive() and _has_damage_target_body(body))
	var selected: int
	if _jim_mountain_target_override.is_valid(): selected = await _jim_mountain_target_override.call(p,targets.duplicate(),choice_valid)
	elif not _is_human(p): selected = 0
	else:
		_set_input_player(p)
		var texts: Array[String] = []
		for target in targets: texts.append(_mountain_endpoint_label(unit_registry.id_for(target)))
		selected = await _show_choice_popup("【移山】选择要移动的山",texts,choice_valid)
	var result = 0
	if not choice_valid.call() or selected == CHOICE_INVALID: result = CHOICE_INVALID
	elif selected >= 0 and selected < targets.size():
		var target: Player = targets[selected]
		var id = unit_registry.id_for(target)
		var options = mountain_space.gaps(live,id)
		var target_current = func(): return is_instance_valid(target) and _has_damage_target_body(target) \
			and unit_registry.id_for(target) == id and target.is_alive()
		var target_valid = func(): return authorized.call() and target_current.call()
		var destination: int
		if _jim_mountain_destination_override.is_valid(): destination = await _jim_mountain_destination_override.call(p,target,options.duplicate(true),choice_valid)
		elif not _is_human(p): destination = 0 if not options.is_empty() else -1
		else:
			var texts: Array[String] = []
			for gap in options: texts.append("%s→%s" % [_mountain_endpoint_label(gap[0]),_mountain_endpoint_label(gap[1])])
			destination = await _show_choice_popup("【移山】选择新间隔，然后弃置1张手牌",texts,choice_valid)
		if not choice_valid.call() or destination == CHOICE_INVALID: result = CHOICE_INVALID
		elif destination >= 0 and destination < options.size():
			var gap = options[destination]
			var intercepted := [false]
			var before_payment = func() -> bool:
				var status = await _check_confirmed_skill_ei(p, "移山", target_valid)
				intercepted[0] = status == 1
				return status == 0
			var paid = await _select_hand_discard_result(p, 1, false, target_valid, null, "chixiong", STEP_SECONDS, before_payment)
			if paid == HandDiscardOutcome.PAID:
				if target_valid.call():
					turn_manager.set_phase_skill_used("yishan",true,p.seat_index)
					if await _check_tim_breath(p, "移山", [target]) == CHOICE_INVALID \
							or not continuation.call() or not target_current.call():
						result = CHOICE_INVALID
					elif mountain_space.move(id, gap[0], gap[1], _mountain_live_seats()):
						_history_event("skill","%s 发动【移山】，移至%s→%s" % [p.player_name,_mountain_endpoint_label(gap[0]),_mountain_endpoint_label(gap[1])],p,[target])
						_sync_all_ui()
						result = 1
					else:
						result = CHOICE_INVALID
				else: result = CHOICE_INVALID
			elif paid != HandDiscardOutcome.DECLINED and not intercepted[0]: result = CHOICE_INVALID
		elif destination != -1: result = CHOICE_INVALID
	elif selected != -1: result = CHOICE_INVALID
	if is_same(_jim_mountain_skill_pending,lease): _jim_mountain_skill_pending = {}
	return result

func _activate_jushan(p: Player) -> int:
	return await _run_steve_borrowed_effect(p, "聚山", _activate_jushan_effect.bind(p))

func _activate_jushan_effect(p: Player) -> int:
	if not _has_mountain_skill(p, "聚山") \
			or not _can_use_play_skill(p) or p.hand_size() < 1 \
			or turn_manager.phase_skill_used("jushan",p.seat_index) or _play_skill_execution_busy(): return 0
	var topology = _mountain_snapshot()
	if topology == null: return 0
	var sides = topology.gather_for_players()
	var options: Array[String] = []
	for key in ["heal","lose"]:
		if not sides[key].is_empty(): options.append(key)
	if options.is_empty(): return 0 # Q5/M4: no equal-side, one-mountain or empty-side choice.
	for child in _detail_popup_root.get_children(): child.queue_free()
	_detail_popup_root.visible = false
	var generation = _dying_lifecycle_generation
	var registry_generation = unit_registry.generation()
	var revision = turn_manager.get_context_revision()
	var general = p.awakening_revision
	var original_hand = HandSelection.new(p)
	var space = mountain_space.markers()
	var live = _mountain_live_seats()
	var order = _spatial_from(p)
	order.append(order.pop_front()) # Q27: downstream first, owner last.
	var lease = {"owner":p,"skill":"jushan"}
	_jim_mountain_skill_pending = lease
	var frame_valid = func(): return not _game_over and generation == _dying_lifecycle_generation \
		and registry_generation == unit_registry.generation() and revision == turn_manager.get_context_revision() \
		and is_same(_jim_mountain_skill_pending,lease) and players.has(p)
	var authorized = func(): return frame_valid.call() and _can_use_play_skill(p) \
		and _has_mountain_skill(p, "聚山") and p.awakening_revision == general \
		and not turn_manager.phase_skill_used("jushan",p.seat_index) \
		and space == mountain_space.markers() and live == _mountain_live_seats()
	var choice_valid = func(): return authorized.call() and original_hand.hand == p.hand and original_hand.determined == p.determined_cards
	var selected: int
	if _jim_gather_choice_override.is_valid(): selected = await _jim_gather_choice_override.call(p,options.duplicate(),choice_valid)
	elif not _is_human(p): selected = 0
	else:
		_set_input_player(p)
		var texts: Array[String] = []
		for key in options: texts.append("较少侧所有玩家回复1体力" if key == "heal" else "较多侧所有玩家失去1体力")
		selected = await _show_choice_popup("【聚山】选择效果，然后弃置1张手牌",texts,choice_valid)
	var result = 0
	if not choice_valid.call() or selected == CHOICE_INVALID: result = CHOICE_INVALID
	elif selected >= 0 and selected < options.size():
		var key = options[selected]
		var targets = order.filter(func(target): return sides[key].has(target.seat_index) and not _is_kneeling(target))
		var intercepted := [false]
		var before_payment = func() -> bool:
			var status = await _check_confirmed_skill_ei(p, "聚山", authorized)
			intercepted[0] = status == 1
			return status == 0
		var paid = await _select_hand_discard_result(p, 1, false, authorized, null, "chixiong", STEP_SECONDS, before_payment)
		if paid == HandDiscardOutcome.PAID:
			if authorized.call():
				turn_manager.set_phase_skill_used("jushan",true,p.seat_index)
				_history_event("skill","%s 发动【聚山】：%s" % [p.player_name,"较少侧回复体力" if key == "heal" else "较多侧失去体力"],p,targets)
				var lose_js = func(t: Player) -> int:
					if not t.is_alive() or _is_kneeling(t) or _is_mountain_body(t): return 0
					if not targets.has(t): targets.append(t)
					return 1
				if await _check_tim_breath(p, "聚山", targets, lose_js) == CHOICE_INVALID:
					if is_same(_jim_mountain_skill_pending,lease): _jim_mountain_skill_pending = {}
					return CHOICE_INVALID
				result = 1
				for index in targets.size():
					if not frame_valid.call(): result = CHOICE_INVALID; break
					var target: Player = targets[index]
					if not target.is_alive() or _is_kneeling(target): continue
					var immune = await _peter_ignore_effect(target,targets,"jushan",frame_valid,key != "heal")
					if immune == CHOICE_INVALID: result = CHOICE_INVALID; break
					if immune == 1: continue
					if key == "heal": target.heal(1)
					else:
						_lose_non_cost_hp(target,1) # No damage fact; active fees use their own direct HP payment.
						_sync_all_ui()
						if (target.is_dying() or target.has_nathaniel_form_or_loss_watch()) and await _resolve_dying(target,null,"jushan") == CHOICE_INVALID:
							result = CHOICE_INVALID; break
					if not frame_valid.call(): result = CHOICE_INVALID; break
					# Q28: committed Gather retains its original recipients even if
					# nested rescue kills Jim and removes his mountains. Dead recipients
					# are skipped above; technical lifecycle invalidation still stops it.
				_sync_all_ui()
			else: result = CHOICE_INVALID
		elif paid != HandDiscardOutcome.DECLINED and not intercepted[0]: result = CHOICE_INVALID
	elif selected != -1: result = CHOICE_INVALID
	if is_same(_jim_mountain_skill_pending,lease): _jim_mountain_skill_pending = {}
	# The deceased PLAY actor cannot click End Play. Advance only after every
	# original Gather recipient and nested rescue finished, in this same frame.
	if result == 1 and p.is_dead() and not _game_over and generation == _dying_lifecycle_generation \
			and revision == turn_manager.get_context_revision() and turn_manager.current_phase == TurnManager.Phase.PLAY and _play_actor() == p:
		turn_manager.advance_phase()
	return result

func _play_skill_target_is_current() -> bool:
	if _can_use_play_skill(_local_player()) and _play_skill_target_revision == turn_manager.get_context_revision():
		return true
	_play_skill_selection_generation += 1
	_clear_spy_selection(); _clear_paipian_selection()
	_is_zhuangbi_targeting = false
	_zhuangbi_targets.clear()
	_is_campus_targeting = false
	_is_gay_targeting = false
	_is_lanzhonghou_targeting = false
	_lanzhonghou_selected.clear()
	_cancel_target_btn.visible = false
	_confirm_target_btn.visible = false
	_restore_play_skill_buttons()
	return false

func _restore_play_skill_buttons():
	_restore_input_owner()
	var allowed = _is_human(_play_actor()) and _can_use_play_skill(_play_actor())
	_play_btn.visible = allowed
	_end_play_btn.visible = allowed

# A pending response owns input until it ends. Otherwise restore the actual
# acting body's controller, not the permanent source of a gifted phase.
func _restore_input_owner() -> void:
	if not lan_enabled: return
	if not _choice_prompt_stack.is_empty():
		_input_seat = int(_choice_prompt_stack.back().seat)
	else:
		_set_input_player(_play_actor())

func _on_zhuangbi_skill_clicked(p: Player) -> void:
	if not _can_use_play_skill(p) or _benny_has_skill_loss(p, "装逼"):
		return
	if _zhuangbi_blocked_this_phase:
		_show_toast("【装逼】胜负各半，本出牌阶段不能再次发动")
		return
	if p != _local_player() or not _is_human(p):
		_update_debug("只能对自己使用【装逼】")
		return
	if not p.has_zhuangbi():
		return
	if turn_manager.current_phase != TurnManager.Phase.PLAY:
		_show_toast("【装逼】只能在你的出牌阶段发动")
		return
	if p.hand_size() <= 0:
		_show_toast("【装逼】发动条件：你至少有一张手牌")
		return
	# 至少有一个可选目标（存活且有手牌的其他角色）
	var any = false
	for pl in _character_targets(p):
		if _paid_skill_target_allowed(p, pl) and pl.hand_size() > 0:
			any = true
			break
	if not any:
		_show_toast("没有可选择的角色（需要对方也有手牌）")
		return
	_start_zhuangbi_mode()

func _start_zhuangbi_mode(continuing_owner: int = -1):
	if _play_skill_execution_busy(continuing_owner) or not _can_use_play_skill(_local_player()) \
			or _benny_has_skill_loss(_local_player(), "装逼"):
		return
	_begin_play_skill_selection()
	_is_zhuangbi_targeting = true
	_zhuangbi_targets.clear()
	_play_btn.visible = false
	_end_play_btn.visible = false
	_cancel_target_btn.visible = true
	_confirm_target_btn.visible = true
	_confirm_target_btn.disabled = true
	_confirm_target_btn.text = "确认装逼（0 名目标）"
	# 关闭详情弹窗，避免挡住头像选择
	for child in _detail_popup_root.get_children():
		child.queue_free()
	_detail_popup_root.visible = false
	_update_debug("【装逼】：请点击角色头像选择目标（可多选，点已选角色取消），选好后点击「确认装逼」")

func _exit_zhuangbi_mode():
	_is_zhuangbi_targeting = false
	_zhuangbi_targets.clear()
	_cancel_target_btn.visible = false
	_confirm_target_btn.visible = false
	_restore_play_skill_buttons()

# 装逼目标点击：toggle 加入/移除（不能选自己；目标须存活且有手牌）
func _on_zhuangbi_target_click(target: Player):
	if not _is_zhuangbi_targeting or not _play_skill_target_is_current():
		return
	var p = _local_player()
	if not _paid_skill_target_allowed(p, target): return
	if target == p:
		_update_debug("不能选择自己作为目标")
		return
	if not target.is_alive():
		_update_debug("目标已阵亡")
		return
	# 【下跪】：下跪状态不会成为任何效果的目标
	if _is_kneeling(target):
		_update_debug("%s 处于【下跪】状态，不能成为目标！" % target.player_name)
		return
	if target.hand_size() <= 0:
		_update_debug("%s 没有手牌，不能选择" % target.player_name)
		return
	if _zhuangbi_targets.has(target):
		_zhuangbi_targets.erase(target)
		_update_debug("已取消选择 %s（当前 %d 名目标）" % [target.player_name, _zhuangbi_targets.size()])
	else:
		_zhuangbi_targets.append(target)
		_update_debug("已选择 %s（当前 %d 名目标）" % [target.player_name, _zhuangbi_targets.size()])
	_confirm_target_btn.text = "确认装逼（%d 名目标）" % _zhuangbi_targets.size()
	_confirm_target_btn.disabled = _zhuangbi_targets.is_empty()

# 确认装逼：执行
func _on_confirm_zhuangbi():
	if not _is_zhuangbi_targeting or not _play_skill_target_is_current():
		return
	if _zhuangbi_targets.is_empty():
		return
	var targets = _zhuangbi_targets.duplicate()
	_exit_zhuangbi_mode()
	await _execute_zhuangbi(targets)

# 执行装逼：双方各弃一张手牌 → 依次拼点 → 判定结果
func _execute_zhuangbi(targets: Array[Player]) -> void:
	if _play_skill_execution_busy():
		return
	_zhuangbi_execution_generation += 1
	var owner = _zhuangbi_execution_generation
	_zhuangbi_execution_owner = owner
	await _execute_zhuangbi_pending(targets, owner)
	if _zhuangbi_execution_owner == owner:
		_zhuangbi_execution_owner = -1

func _execute_zhuangbi_pending(targets: Array[Player], owner: int) -> void:
	if not _can_use_play_skill(_local_player()):
		return
	if _zhuangbi_blocked_this_phase:
		_update_debug("【装逼】本出牌阶段不能再次发动")
		return
	var p = _local_player()
	if not p.has_zhuangbi() or not p.is_alive():
		return
	await _run_steve_borrowed_effect(p, "装逼", _execute_zhuangbi_effect.bind(targets, owner, p))

func _execute_zhuangbi_effect(targets: Array[Player], owner: int, p: Player) -> void:
	var revision = turn_manager.get_context_revision()
	var selection = _play_skill_selection_generation
	var action_valid = func():
		return _zhuangbi_execution_owner == owner and _zhuangbi_execution_generation == owner \
			and selection == _play_skill_selection_generation \
			and _has_character_body(p) and p.has_zhuangbi() \
			and not _benny_has_skill_loss(p, "装逼") \
			and _paid_skill_rps_valid(p, null, revision)
	var target_valid = func(t):
		return action_valid.call() and _has_character_body(t) and t != p and _paid_skill_rps_valid(p, t, revision)
	if not action_valid.call():
		return
	# 过滤：当前无手牌的目标剔除（选择时已保证，执行时防变化）
	var valid: Array[Player] = []
	for t in targets:
		if target_valid.call(t) and t.hand_size() > 0 and not valid.has(t):
			valid.append(t)
	if valid.is_empty():
		_update_debug("没有有效目标，【装逼】未发动")
		return
	var ei_zb = await _check_confirmed_skill_ei(p, "装逼", action_valid)
	if ei_zb != 0 or not action_valid.call():
		return
	# 自己弃一张手牌（没手牌则技能无法发动）
	if p.hand_size() <= 0:
		_update_debug("你没有手牌，【装逼】未发动")
		return
	# 发动者确认目标后，自己与全部目标都必须支付；只能选择牌，不能拒绝。
	if not await _select_hand_discard(p, 1, true, func():
		return action_valid.call() and valid.all(func(t): return target_valid.call(t))):
		return
	# 选牌快照直接移除手牌，不经 hand_updated；本人的最后一张牌一旦支付，
	# 必须先完成强制觉醒的三选一，再继续其他目标支付或拼点。
	if (p.has_general_skill("史蒂芬·彼特先斯") or p.has_steve_borrowed_skill("觉醒")) and p.hand_size() == 0 and not p.awoken:
		p.awoken = true
		if await _do_awaken(p) == CHOICE_INVALID: return
	if not target_valid.call(valid[0]):
		return
	_public_result("%s 发动【装逼】！弃置一张手牌（剩余 %d 张）" % [p.player_name, p.hand_size()])
	# I05-P-Q13: immunity removes this recipient before its mandatory fee,
	# RPS and denominator; retain the original declaration for every offer.
	var declared: Array[Player] = valid.duplicate()
	var participants: Array[Player] = []
	for t in declared:
		var immune = await _peter_ignore_effect(t,declared,"zhuangbi",func(): return target_valid.call(t))
		if immune == CHOICE_INVALID: return
		if immune != 1: participants.append(t)
	# I05-D-Q17: only the protected recipient exits; retain the source fee.
	valid = []
	for t in participants:
		var payment = await _select_hand_discard_result(t, 1, true, func():
			return target_valid.call(t), p, "zhuangbi")
		if payment == HandDiscardOutcome.EFFECT_PREVENTED:
			_sync_all_ui()
			continue
		if payment != HandDiscardOutcome.PAID or not target_valid.call(t):
			return
		valid.append(t)
	var lose_zb = func(t: Player) -> int:
		if not target_valid.call(t) or t.hand_size() <= 0: return 0
		var tp = await _select_hand_discard_result(t, 1, true, func(): return target_valid.call(t))
		if tp != HandDiscardOutcome.PAID: return 0
		if not valid.has(t): valid.append(t)
		return 1
	if await _check_tim_breath(p, "装逼", declared, lose_zb) == CHOICE_INVALID or not action_valid.call(): return
	_update_debug("各目标弃置一张手牌，依次与 %s 拼点！" % p.player_name)
	_sync_all_ui()

	# 依次拼点（进行拼点：平局后继续，直到分出胜负）
	var wins := 0
	var losses := 0
	var losers: Array[Player] = []  # 输给 p 的目标
	for t in valid:
		if not action_valid.call():
			return
		# 已付费但在轮到出拳前最终死亡的目标不参与此次拼点；
		# 保留此前胜负，继续后续目标，费用不返还。
		if t.is_dead():
			continue
		if not target_valid.call(t):
			return
		var r = await _do_ping_dian(p, t, func(): return target_valid.call(t))
		if r == RPS_INVALID or not target_valid.call(t):
			return
		if r == RPS_WIN:
			wins += 1
			losers.append(t)
		else:
			losses += 1

	var n = wins + losses  # 已实际参与拼点的人数，不含跳过的死者
	if n == 0:
		return
	# 负责人2026-10-05：赢数>=ceil(n/2)成功，偶数各半亦成功。
	var success = wins >= ceili(n / 2.0)
	# 失败只结束当前出牌阶段，不额外授予弃牌阶段。
	if losses * 2 > n:
		_update_debug("%s 拼点输 %d/%d（一半以上），立刻结束出牌阶段！" % [p.player_name, losses, n])
		_enter_discard_from_zhuangbi()
		return
	if not success: return
	_update_debug("%s 拼点赢 %d/%d！输给你的角色受到 1 点伤害！" % [p.player_name, wins, n])
	# TIME-04/手册3.4：成功已确定，来源最终死亡不取消剩余输家的无源伤害。
	var sequence_valid = func():
		return not _game_over and _zhuangbi_execution_owner == owner and _zhuangbi_execution_generation == owner \
			and selection == _play_skill_selection_generation and turn_manager.same_effect_context(revision) \
			and _has_character_body(p) and not p.is_dying() and turn_manager.can_play_card() \
			and _play_actor() == p
	for t in losers:
		if not sequence_valid.call():
			return
		if not t.is_alive():
			continue
		if _game_over:
			break
		var damage = await _deal_damage_result(p, t, 1, EffectChain.DamageType.PHYSICAL)
		if damage.invalidated: return
		if not sequence_valid.call(): break
	# E03-R02-Q1已答：包括各半成功，均保留成功后再次发动的既有窗口。
	var can_repeat = func():
		return action_valid.call() and _has_character_body(p) \
			and p.has_zhuangbi() and not _zhuangbi_blocked_this_phase
	if can_repeat.call():
		var again = 0
		if _zhuangbi_again_override.is_valid():
			var reply = await _zhuangbi_again_override.call()
			again = CHOICE_INVALID if typeof(reply) == TYPE_INT and reply == CHOICE_INVALID else (1 if reply else 0)
		else:
			_set_input_player(p)
			again = await _show_zhuangbi_again_prompt(can_repeat)
		if again == 1 and can_repeat.call():
			_start_zhuangbi_mode(owner)  # 同一有效执行成功后重新选择，不被自己的执行锁阻止。

# 失败结束当前PLAY；普通回合自然往后，获赠PLAY恢复源START。
func _enter_discard_from_zhuangbi():
	end_play_phase()

# 赢局后询问是否再次使用装逼（玩家0弹窗）
func _show_zhuangbi_again_prompt(allowed: Callable = Callable()) -> int:
	var idx = await _show_choice_popup("装逼成功！\n是否再次使用【装逼】？", ["再次装逼", "就此收手"], allowed)
	if idx == CHOICE_INVALID: return CHOICE_INVALID
	return 1 if idx == 0 else 0

# ============================
#  【校园霸主】杰基·斯特朗：出牌阶段选一名有手牌的角色，各弃一张手牌后拼点，赢者对输者造成 1 点伤害
# ============================

func _has_campus_dominator(p: Player) -> bool:
	return p.has_general_skill("杰基·斯特朗") or p.has_steve_borrowed_skill("校园霸主")

# 详情弹窗技能点击：进入目标选择模式（与【装逼】等主动技能一致）
func _on_campus_skill_clicked(p: Player) -> void:
	if not _can_use_play_skill(p):
		return
	if p != _local_player() or not _is_human(p):
		_update_debug("只能对自己使用【校园霸主】")
		return
	if not _has_campus_dominator(p) or _benny_has_skill_loss(p, "校园霸主"):
		return
	if turn_manager.current_phase != TurnManager.Phase.PLAY:
		_show_toast("【校园霸主】只能在你的出牌阶段发动")
		return
	if p.hand_size() <= 0:
		_show_toast("【校园霸主】发动条件：你至少有一张手牌")
		return
	# 至少有一个可选目标（存活且有手牌的其他角色）
	var any = false
	for pl in _character_targets(p):
		if _paid_skill_target_allowed(p, pl) and pl.hand_size() > 0:
			any = true
			break
	if not any:
		_show_toast("没有可选择的角色（需要对方也有手牌）")
		return
	_start_campus_mode()

func _start_campus_mode():
	if _play_skill_execution_busy() or not _can_use_play_skill(_local_player()):
		return
	_begin_play_skill_selection()
	_is_campus_targeting = true
	_play_btn.visible = false
	_end_play_btn.visible = false
	_cancel_target_btn.visible = true
	# 关闭详情弹窗，避免挡住头像选择
	for child in _detail_popup_root.get_children():
		child.queue_free()
	_detail_popup_root.visible = false
	_update_debug("【校园霸主】：请点击一名有手牌的角色（双方各弃一张手牌后拼点，赢者对输者造成 1 点伤害）")

# 校园霸主目标点击：单选，点击即执行（不能选自己；目标须存活且有手牌）
func _on_campus_target_click(target: Player):
	if not _is_campus_targeting or not _play_skill_target_is_current():
		return
	var p = _local_player()
	if not _paid_skill_target_allowed(p, target): return
	if target == p:
		_update_debug("不能选择自己作为目标")
		return
	if not target.is_alive():
		_update_debug("目标已阵亡")
		return
	# 【下跪】：下跪状态不会成为任何效果的目标
	if _is_kneeling(target):
		_update_debug("%s 处于【下跪】状态，不能成为目标！" % target.player_name)
		return
	if target.hand_size() <= 0:
		_update_debug("%s 没有手牌，不能选择" % target.player_name)
		return
	_is_campus_targeting = false
	_cancel_target_btn.visible = false
	var selection = _play_skill_selection_generation
	await _execute_campus_dominator(p, target)
	if selection != _play_skill_selection_generation:
		return
	_restore_play_skill_buttons()
	_sync_all_ui()

# 执行校园霸主：双方各弃一张手牌 → 进行拼点（平局继续直到分出胜负）→ 赢者对输者造成 1 点伤害
func _execute_campus_dominator(p: Player, target: Player) -> void:
	if _play_skill_execution_busy():
		return
	_campus_execution_generation += 1
	var owner = _campus_execution_generation
	_campus_execution_owner = owner
	await _run_steve_borrowed_effect(p, "校园霸主", _execute_campus_pending.bind(p, target, owner))
	if _campus_execution_owner == owner:
		_campus_execution_owner = -1

func _execute_campus_pending(p: Player, target: Player, owner: int) -> void:
	if not _can_use_play_skill(p):
		return
	if not _has_campus_dominator(p) or not p.is_alive() or _benny_has_skill_loss(p, "校园霸主"):
		return
	var revision = turn_manager.get_context_revision()
	var selection = _play_skill_selection_generation
	var valid = func():
		return _campus_execution_owner == owner and _campus_execution_generation == owner \
			and selection == _play_skill_selection_generation \
			and _has_character_body(p) and _has_character_body(target) and target != p \
			and _has_campus_dominator(p) and not _benny_has_skill_loss(p, "校园霸主") \
			and _paid_skill_rps_valid(p, target, revision)
	if not valid.call():
		return
	if not target.is_alive() or target.hand_size() <= 0:
		_update_debug("目标没有手牌，【校园霸主】未发动")
		return
	if p.hand_size() <= 0:
		_update_debug("你没有手牌，【校园霸主】未发动")
		return
	# 指定目标并确认发动后，双方都必须支付；只能选择牌，不能拒绝。
	var before_payment = func() -> bool:
		return await _check_confirmed_skill_ei(p, "校园霸主", valid) == 0
	if await _select_hand_discard_result(p, 1, true, valid, null, "campus", STEP_SECONDS, before_payment) != HandDiscardOutcome.PAID:
		return
	if not valid.call():
		return
	# I05-D-Q18: prevention ends this original RPS, not its paid cost.
	var payment = await _select_hand_discard_result(target, 1, true, valid, p, "campus")
	if payment == HandDiscardOutcome.EFFECT_PREVENTED:
		_sync_all_ui()
		return
	if payment != HandDiscardOutcome.PAID or not valid.call():
		return
	var campus_targets: Array[Player] = [target]
	var lose_camp = func(t: Player) -> int:
		if not _paid_skill_rps_valid(p, t, revision) or t.hand_size() <= 0: return 0
		var tp = await _select_hand_discard_result(t, 1, true, func(): return _paid_skill_rps_valid(p, t, revision))
		if tp != HandDiscardOutcome.PAID: return 0
		if not campus_targets.has(t): campus_targets.append(t)
		return 1
	if await _check_tim_breath(p, "校园霸主", campus_targets, lose_camp) == CHOICE_INVALID or not valid.call(): return
	_public_result("%s 发动【校园霸主】！你与 %s 各弃置一张手牌，进行拼点！" % [p.player_name, target.player_name])
	_sync_all_ui()

	for ct in campus_targets:
		if _game_over or not _paid_skill_rps_valid(p, ct, revision): return
		var r = await _do_ping_dian(p, ct, func(): return _paid_skill_rps_valid(p, ct, revision))
		if r == RPS_INVALID or not _paid_skill_rps_valid(p, ct, revision): return
		if r == RPS_WIN:
			_public_result("%s 赢得拼点！对 %s 造成 1 点伤害！" % [p.player_name, ct.player_name])
			await _deal_damage(p, ct, 1, EffectChain.DamageType.PHYSICAL)
		else:
			_public_result("%s 拼点失败，%s 赢得拼点！对你造成 1 点伤害！" % [p.player_name, ct.player_name])
			await _deal_damage(ct, p, 1, EffectChain.DamageType.PHYSICAL)
	_sync_all_ui()



# ============================
#  【神速】（比尔·盖伊）：回合开始阶段二选一
# ============================

# 回合开始询问：是否发动（玩家0弹窗 / 测试钩子；AI 暂不主动发动）
func _has_shensu(p: Player) -> bool:
	return p.has_general_skill("比尔·盖伊") or p.has_steve_borrowed_skill("神速")

func _maybe_shensu(p: Player) -> int:
	return await _run_steve_borrowed_effect(p, "神速", _maybe_shensu_effect.bind(p))

func _maybe_shensu_effect(p: Player) -> int:
	if _benny_has_skill_loss(p, "神速"): return 0
	if _shensu_execution_owner != -1: return CHOICE_INVALID
	_shensu_execution_generation += 1
	var owner = _shensu_execution_generation
	_shensu_execution_owner = owner
	var result = await _maybe_shensu_pending(p, owner)
	if _shensu_execution_owner == owner: _shensu_execution_owner = -1
	return result

func _maybe_shensu_pending(p: Player, owner: int) -> int:
	var revision = turn_manager.get_context_revision()
	var valid = func():
		return not _game_over and _has_character_body(p) and p.is_alive() and _has_shensu(p) \
			and not _benny_has_skill_loss(p, "神速") \
			and _shensu_execution_owner == owner and _shensu_execution_generation == owner \
			and turn_manager.same_effect_context(revision) and turn_manager.current_player_idx == p.seat_index \
			and turn_manager.current_phase == TurnManager.Phase.START and not turn_manager.skip_full_turn
	if not valid.call(): return CHOICE_INVALID
	var activate := 0
	if _shensu_override.is_valid():
		var reply = await _shensu_override.call()
		activate = CHOICE_INVALID if typeof(reply) == TYPE_INT and reply == CHOICE_INVALID else (1 if reply else 0)
	elif _is_human(p):
		_set_input_player(p)
		activate = await _show_shensu_activate_prompt(valid)
	if activate == CHOICE_INVALID or not valid.call(): return CHOICE_INVALID
	if activate != 1: return 0
	# 二选一：选项1（判定区有牌才能选）/ 选项2
	var option := 0
	if _shensu_option_override.is_valid():
		option = await _shensu_option_override.call()
	elif _is_human(p):
		_set_input_player(p)
		option = await _show_shensu_option_prompt(p, valid)
	if option == CHOICE_INVALID or not valid.call(): return CHOICE_INVALID
	if option == 1:
		# 选项1 兜底：判定区必须有牌才能发动（无牌时相当于未选）
		if p.judgment_cards.is_empty():
			_update_debug("判定区无牌，【神速】选项1 无法发动")
			_sync_all_ui()
			return 0
		# 选项1：跳过判定阶段 + 视为对一名其他角色打出一张无距离限制的【杀】
		var target = null
		if _shensu_target_override.is_valid():
			target = await _shensu_target_override.call()
		else:
			target = await _pick_shensu_strike_target(p, valid)
		if (typeof(target) == TYPE_INT and target == CHOICE_INVALID) or not valid.call(): return CHOICE_INVALID
		if target == null:
			_update_debug("未选择【神速】杀目标，取消发动（判定阶段照常）")
			_sync_all_ui()
			return 0
		if not _shensu_strike_target_valid(p, target) or p.judgment_cards.is_empty(): return CHOICE_INVALID
		var confirmed = func(): return valid.call() and not p.judgment_cards.is_empty() \
			and _shensu_strike_target_valid(p, target)
		var ei_ss1 = await _check_confirmed_skill_ei(p, "神速", confirmed)
		if ei_ss1 != 0: return CHOICE_INVALID if ei_ss1 == CHOICE_INVALID else 0
		if not confirmed.call(): return CHOICE_INVALID
		turn_manager.skip_judge_phase = true
		var shensu_targets: Array[Player] = [target]
		var lose_ss1 = func(t: Player) -> int:
			if not _shensu_strike_target_valid(p, t): return 0
			if not shensu_targets.has(t): shensu_targets.append(t)
			return 1
		if await _check_tim_breath(p, "神速", shensu_targets, lose_ss1) == CHOICE_INVALID: return CHOICE_INVALID
		for st in shensu_targets:
			if _game_over or not is_instance_valid(p) or not p.is_alive(): break
			if not _shensu_strike_target_valid(p, st): continue
			_public_result("%s 发动【神速】选项1：跳过判定阶段，对 %s 视为打出一张无距离限制的【杀】！" % [p.player_name, st.player_name])
			await _execute_shensu_strike(p, st)
	elif option == 2:
		var ei_ss2 = await _check_confirmed_skill_ei(p, "神速", valid)
		if ei_ss2 != 0: return CHOICE_INVALID if ei_ss2 == CHOICE_INVALID else 0
		if not valid.call(): return CHOICE_INVALID
		p.shensu_penalty += 1
		p.shensu_used_this_turn = true
		turn_manager.skip_play_discard_phase = true
		_public_result("%s 发动【神速】选项2：跳过出牌和弃牌阶段，摸牌减益叠加（累计欠 %d 张）" % [p.player_name, p.shensu_penalty])
		if await _check_tim_breath(p, "神速") == CHOICE_INVALID: return CHOICE_INVALID
	_sync_all_ui()
	return 1 if option in [1, 2] else 0

# 神速发动确认弹窗（玩家0）
func _show_shensu_activate_prompt(allowed: Callable = Callable()) -> int:
	var idx = await _show_choice_popup("现在是回合开始阶段\n是否发动【神速】技能？", ["发动【神速】", "不发动"], allowed)
	if idx == CHOICE_INVALID: return CHOICE_INVALID
	return 1 if idx == 0 else 0

# 神速选项弹窗：返回 1/2（0=取消）；判定区无牌时选项1 不可选
func _show_shensu_option_prompt(p: Player, allowed: Callable = Callable()) -> int:
	var options: Array[int] = [2]
	var buttons: Array = ["2.跳过出牌和弃牌阶段（下回合摸牌减益）"]
	if not p.judgment_cards.is_empty():
		options.insert(0, 1)
		buttons.insert(0, "1.跳过判定阶段，视为打出一张无距离限制的【杀】")
	else:
		_update_debug("判定区无牌，【神速】选项1 不可用")
	var idx = await _show_choice_popup("请选择【神速】的一项", buttons, allowed)
	if idx == CHOICE_INVALID: return CHOICE_INVALID
	if idx < 0:
		return 0
	if idx >= options.size(): return CHOICE_INVALID
	if options[idx] == 1 and p.judgment_cards.is_empty(): return CHOICE_INVALID
	return options[idx]

# 神速杀目标选择（单选，点击即执行）：返回目标（null=取消）
func _pick_shensu_strike_target(p: Player, allowed: Callable = Callable()):
	var bodies: Array[Player] = players.duplicate()
	bodies.append_array(unit_registry.turn_units())
	_shensu_target_bodies = bodies
	_shensu_target_generation += 1
	var generation = _shensu_target_generation
	var revision = turn_manager.get_context_revision()
	var answer = ChoicePromptAnswer.new()
	_shensu_target_answer = answer
	answer.allowed = func():
		return not _game_over and _has_character_body(p) and p.is_alive() and generation == _shensu_target_generation \
			and _shensu_target_answer == answer and revision == turn_manager.get_context_revision() \
			and (not allowed.is_valid() or allowed.call())
	if not answer.allowed.call():
		_shensu_target_answer = null
		return CHOICE_INVALID
	_is_shensu_targeting = true
	_cancel_target_btn.visible = true
	_update_debug("【神速】：请点击一名其他角色（视为无距离限制的【杀】）")
	_refresh_status_line()
	var tree = get_tree()
	var watch = func():
		if answer.allowed.is_valid() and not answer.allowed.call(): answer.submit(CHOICE_INVALID)
	var stop = func(_winner): answer.submit(CHOICE_INVALID)
	tree.process_frame.connect(watch)
	game_over.connect(stop)
	var selected: int = await answer.answered
	tree.process_frame.disconnect(watch)
	game_over.disconnect(stop)
	if _shensu_target_answer == answer:
		_shensu_target_answer = null
		_is_shensu_targeting = false
		_cancel_target_btn.visible = false
	if selected == CHOICE_INVALID: return CHOICE_INVALID
	if selected < 0: return null
	if selected >= bodies.size() or not _shensu_strike_target_valid(p, bodies[selected]): return CHOICE_INVALID
	return bodies[selected]

func _shensu_strike_target_valid(p: Player, target: Player) -> bool:
	return target != null and _has_character_body(target) and target != p and target.is_alive() and not _is_kneeling(target) \
		and _can_target_body(p, target) \
		and target.effective_armor() != CardData.CardSubType.TENGJIA and not _is_bare_running(target) and not _awake_blocks(target, 1)

# 神速杀目标点击（分发器在 _on_player_panel_click）
func _on_shensu_target_click(target: Player):
	if not _is_shensu_targeting: return
	var p = players[turn_manager.current_player_idx]  # 使用者 = 当前回合玩家
	if target == p:
		_update_debug("不能选择自己作为目标")
		return
	if not target.is_alive():
		_update_debug("目标已阵亡")
		return
	if _is_kneeling(target):
		_update_debug("%s 处于【下跪】状态，不能成为目标！" % target.player_name)
		return
	# 杀的目标免疫与正常杀一致（藤甲/裸奔/觉醒1）
	if target.effective_armor() == CardData.CardSubType.TENGJIA or _is_bare_running(target) or _awake_blocks(target, 1):
		_update_debug("%s 不能成为【杀】的目标！" % target.player_name)
		return
	if _shensu_target_answer != null and _shensu_strike_target_valid(p, target) and _shensu_target_bodies.has(target):
		_shensu_target_answer.submit(_shensu_target_bodies.find(target))

# 神速杀：视为使用普通【杀】（无距离限制）；不耗手牌、不占杀次数；酒/武器/防具正常结算
func _execute_shensu_strike(p: Player, target: Player) -> void:
	if not _has_shensu(p) or not p.is_alive() or not target.is_alive() or _benny_has_skill_loss(p, "神速"):
		return
	if _awake_blocks(target, 1): return
	var declared: Array[Player] = [target]
	var card = CardBase.create(CardData.CardSubType.STRIKE)
	var revision = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	var action = _record_card_action(p, card, CardActionEvent.Kind.USE, false, true)
	var base_damage = 1
	# 【酒】：视为杀吃酒加成并消耗酒层数
	if p.wine_attack_bonus() > 0:
		base_damage += p.consume_wine_bonus()
		_update_debug("%s 的【酒】加成：神速杀伤害 +%d" % [p.player_name, base_damage - 1])
	if await _before_philipp_english(action, action.sub_type, declared, base_damage) == CHOICE_INVALID \
			or await _before_heinrich_card_effect(action, action.sub_type) == CHOICE_INVALID \
			or await _record_strike_played(p) == CHOICE_INVALID or _game_over \
			or generation != _dying_lifecycle_generation or revision != turn_manager.get_context_revision():
		_abandon_card_actions([action])
		return
	var result = await _execute_single_strike(p, target, card, CardData.CardSubType.STRIKE, EffectChain.DamageType.PHYSICAL, base_damage, false, declared, true, action.philipp_unrespondable)
	if (result is int and result == CHOICE_INVALID) or _game_over or revision != turn_manager.get_context_revision() \
			or generation != _dying_lifecycle_generation:
		_abandon_card_actions([action])
		return
	_complete_card_actions([action])
	_sync_all_ui()

# ============================
#  【Gay】（比尔·盖伊）：出牌阶段限一次，弃 X 张手牌令双方各回复 X 点
# ============================

# 详情弹窗技能按钮 → 【Gay】发动入口
# I05c-2: one voluntary hand-card fee, exactly two other legal characters.
# Shares existing avatar selection and HandDiscardPrompt cancellation semantics.
# I05c-3b / Q1 and Q7: public lord excluded, Peter has no immunity here.
func _spy_target_valid(actor: Player, target: Player) -> bool:
	return is_instance_valid(target) and players.has(target) and target.is_alive() \
		and target.identity in ["忠臣","反贼","内奸","奸雄"] and not _is_kneeling(target) \
		and _can_target_body(actor,target) and _mountain_effect_reaches(_retained_effect_anchor(actor),target)

func _spy_available(p: Player) -> bool:
	return _spy_rules_enabled and not _game_over and game_mode in [MODE_CLASSIC_IDENTITY,MODE_AMBITIOUS_IDENTITY] \
		and players.has(p) and p.is_alive() and not _is_kneeling(p) and not p.philipp_sealed \
		and (p.general_name == "桑尼·斯派" or p.has_steve_borrowed_skill("间谍")) \
		and not p.spy_used and not _benny_has_skill_loss(p, "间谍")

func _spy_eligible(p: Player) -> bool:
	return _spy_available(p) and _can_use_play_skill(p)

func _clear_spy_selection():
	_is_spy_targeting=false
	_spy_targets.clear()
	_spy_selection_actor=null
	_spy_selection_general=-1

func _exit_spy_mode():
	_clear_spy_selection()
	_cancel_target_btn.visible=false
	_confirm_target_btn.visible=false
	_restore_play_skill_buttons()

func _spy_selection_current() -> bool:
	if _play_skill_target_is_current() and _spy_eligible(_local_player()) \
			and _spy_selection_actor == _local_player() and _local_player().awakening_revision == _spy_selection_general:
		return true
	_exit_spy_mode()
	return false

func _on_spy_skill_clicked(p: Player):
	if not _spy_eligible(p) or p != _local_player() or not _is_human(p) or _play_skill_execution_busy(): return
	if players.filter(func(target): return _spy_target_valid(p,target)).size()<2: return
	for child in _detail_popup_root.get_children(): child.queue_free()
	_detail_popup_root.visible=false
	_begin_play_skill_selection()
	_is_spy_targeting=true
	_spy_selection_actor=p
	_spy_selection_general=p.awakening_revision
	_play_btn.visible=false
	_end_play_btn.visible=false
	_cancel_target_btn.visible=true
	_confirm_target_btn.visible=true
	_refresh_spy_confirm()
	_update_debug("【间谍】：选择两名非主公，确认后消耗限定次数并交换身份（可包含非主公的自己）")

func _refresh_spy_confirm():
	_confirm_target_btn.text="确认间谍（%d/2 名目标）" % _spy_targets.size()
	_confirm_target_btn.disabled=_spy_targets.size()!=2

func _on_spy_target_click(target: Player):
	if not _is_spy_targeting or not _spy_selection_current() or not _spy_target_valid(_local_player(),target): return
	if _spy_targets.has(target): _spy_targets.erase(target)
	elif _spy_targets.size()<2: _spy_targets.append(target)
	_refresh_spy_confirm()
	_update_debug("【间谍】已选择：%s（%d/2 名目标）" % ["、".join(_spy_targets.map(func(body): return body.player_name)),_spy_targets.size()])

func _on_confirm_spy():
	if not _is_spy_targeting or not _spy_selection_current() or _spy_targets.size()!=2: return
	var actor=_local_player()
	var recipients: Array[Player]=_spy_targets.duplicate()
	_exit_spy_mode()
	await _perform_spy_with_breath(actor,recipients)

func _execute_spy(p: Player, recipients: Array[Player]) -> int:
	if not _spy_eligible(p) or _play_skill_execution_busy(): return 0
	return _commit_spy(p, recipients)

func _commit_spy(p: Player, recipients: Array[Player]) -> int:
	if not _spy_available(p) or recipients.size()!=2 or recipients[0]==recipients[1] \
			or not recipients.all(func(target): return _spy_target_valid(p,target)): return 0
	var first=recipients[0]
	var second=recipients[1]
	# No await, hp signal or UI update between two identities, cached ownership,
	# and limited-use commitment. Q7 intentionally bypasses Peter's normal hook.
	var exchanged: bool
	if game_mode==MODE_AMBITIOUS_IDENTITY:
		if _ambitious_state==null or not _ambitious_state.valid(): return CHOICE_INVALID
		exchanged=_ambitious_state.exchange_non_lord_identities(first,second)
	else: exchanged=first.exchange_non_lord_identity(second)
	if not exchanged: return CHOICE_INVALID
	p.spy_used=true
	_history_event("skill","%s 发动【间谍】：交换 %s 与 %s 的身份" % [p.player_name,first.player_name,second.player_name],p,recipients)
	_sync_all_ui()
	return 1

func _paipian_target_valid(actor: Player, target: Player) -> bool:
	return _paid_skill_target_allowed(actor, target)

func _clear_paipian_selection():
	_is_paipian_targeting = false
	_paipian_targets.clear()
	_paipian_selection_actor = null
	_paipian_selection_general = -1

func _exit_paipian_mode():
	_clear_paipian_selection()
	_cancel_target_btn.visible = false
	_confirm_target_btn.visible = false
	_restore_play_skill_buttons()

func _paipian_selection_current() -> bool:
	if _play_skill_target_is_current() and _paipian_rules_enabled and _paipian_selection_actor == _local_player() \
			and _local_player().has_paipian() and not _benny_has_skill_loss(_local_player(), "拍片") \
			and _local_player().awakening_revision == _paipian_selection_general:
		return true
	_exit_paipian_mode()
	return false

func _on_paipian_skill_clicked(p: Player):
	if not _paipian_rules_enabled or not _can_use_play_skill(p) or not p.has_paipian() \
			or p != _local_player() or not _is_human(p) or p.hand_size() < 1 or _play_skill_execution_busy() \
			or _benny_has_skill_loss(p, "拍片"): return
	if _character_targets(p).filter(func(target): return _paipian_target_valid(p, target)).size() < 2: return
	for child in _detail_popup_root.get_children(): child.queue_free()
	_detail_popup_root.visible = false
	_begin_play_skill_selection()
	_is_paipian_targeting = true
	_paipian_selection_actor = p
	_paipian_selection_general = p.awakening_revision
	_play_btn.visible = false
	_end_play_btn.visible = false
	_cancel_target_btn.visible = true
	_confirm_target_btn.visible = true
	_refresh_paipian_confirm()
	_update_debug("【拍片】：选择两名其他角色，然后弃置1张手牌，令他们各回复1体力")

func _refresh_paipian_confirm():
	_confirm_target_btn.text = "确认拍片（%d/2 名目标）" % _paipian_targets.size()
	_confirm_target_btn.disabled = _paipian_targets.size() != 2

func _on_paipian_target_click(target: Player):
	if not _is_paipian_targeting or not _paipian_selection_current(): return
	if not _paipian_target_valid(_local_player(), target): return
	if _paipian_targets.has(target): _paipian_targets.erase(target)
	elif _paipian_targets.size() < 2: _paipian_targets.append(target)
	_refresh_paipian_confirm()
	_update_debug("【拍片】已选择：%s（%d/2 名目标）" % ["、".join(_paipian_targets.map(func(body): return body.player_name)),_paipian_targets.size()])

func _on_confirm_paipian():
	if not _is_paipian_targeting or not _paipian_selection_current() or _paipian_targets.size() != 2: return
	var actor = _local_player()
	var targets: Array[Player] = _paipian_targets.duplicate()
	var selection = _play_skill_selection_generation
	_exit_paipian_mode()
	await _execute_paipian(actor, targets)
	if selection == _play_skill_selection_generation:
		_restore_play_skill_buttons()
		_sync_all_ui()

func _execute_paipian(p: Player, targets: Array[Player]) -> int:
	if not _paipian_rules_enabled or not _can_use_play_skill(p) or not p.has_paipian() or not _skill_active_for_turn(p, "拍片") \
			or p.hand_size() < 1 or _play_skill_execution_busy() or targets.size() != 2 \
			or targets[0] == targets[1] or not targets.all(func(target): return _paipian_target_valid(p,target)): return 0
	return await _run_steve_borrowed_effect(p, "拍片", _execute_paipian_effect.bind(p, targets))

func _execute_paipian_effect(p: Player, targets: Array[Player]) -> int:
	# Freeze the original recipients; caller-owned arrays cannot replace them while paying.
	var audience: Array[Player] = targets.duplicate()
	var lease = {"owner":p}
	_paipian_pending = lease
	var revision = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	var general = p.awakening_revision
	var registry_generation = unit_registry.generation()
	var space = terrain_markers()
	var valid = func(): return _paipian_rules_enabled and is_same(_paipian_pending,lease) \
		and not _game_over and generation == _dying_lifecycle_generation and turn_manager.same_effect_context(revision) \
		and _can_use_play_skill(p) and p.has_paipian() and general == p.awakening_revision \
		and not _benny_has_skill_loss(p, "拍片") \
		and registry_generation == unit_registry.generation() and space == terrain_markers() \
		and audience.all(func(target): return _paipian_target_valid(p,target))
	var intercepted := [false]
	var before_payment = func() -> bool:
		var ei_pp = await _check_confirmed_skill_ei(p, "拍片", valid)
		intercepted[0] = ei_pp == 1
		return ei_pp == 0
	var paid = await _select_hand_discard_result(p, 1, false, valid, null, "chixiong", STEP_SECONDS, before_payment)
	var result = 0
	if paid == HandDiscardOutcome.PAID:
		if not valid.call(): result = CHOICE_INVALID
		else:
			result = 1
			var lose_pp = func(t: Player) -> int:
				if not _paipian_target_valid(p, t): return 0
				if not audience.has(t): audience.append(t)
				return 1
			if await _check_tim_breath(p, "拍片", audience, lose_pp) == CHOICE_INVALID or not valid.call():
				if is_same(_paipian_pending,lease): _paipian_pending = {}
				_restore_input_owner()
				return CHOICE_INVALID
			_history_event("skill","%s 发动【拍片】：弃置1张手牌，令两名角色各回复1体力" % p.player_name,p,audience)
			for target in audience:
				var immune = await _peter_ignore_effect(target,audience,"paipian",valid,false)
				if immune == CHOICE_INVALID or not valid.call(): result = CHOICE_INVALID; break
				if immune != 1:
					var before = target.hp
					target.heal(1)
					_history_event("heal","%s 因【拍片】回复%d体力" % [target.player_name,target.hp-before],p,[target])
			_sync_all_ui()
	elif not intercepted[0] and paid != HandDiscardOutcome.DECLINED: result = CHOICE_INVALID
	if is_same(_paipian_pending,lease): _paipian_pending = {}
	_restore_input_owner()
	return result

# I05d-6: optional reaction to one committed damage instance, before rescue.
func _simba_emergency_enabled(owner: Player) -> bool:
	return is_instance_valid(owner) and _has_character_body(owner) and not owner.is_dead() \
		and owner.has_simba_emergency() and not _is_kneeling(owner) and _skill_active_for_turn(owner, "急救")

func _emergency_target_allowed(owner: Player, target: Player) -> bool:
	return target != owner and is_instance_valid(target) and _has_character_body(target) and not target.is_dead() \
		and not _is_kneeling(target) and _can_target_body(owner, target) \
		and _mountain_effect_reaches(_retained_effect_anchor(owner), target)

func _try_simba_emergency(target: Player, chain: EffectChain) -> int:
	var record = chain.damage
	if record == null or not record.committed or record.applied_amount <= 0 or record.emergency_offered: return 0
	record.emergency_offered = true
	var anchor = _retained_effect_anchor(target) if _is_mountain_body(target) else target
	var order = _character_order_from(anchor)
	if order.is_empty(): order = players.duplicate()
	for owner in order:
		if not players.has(owner): continue
		if not _simba_emergency_enabled(owner) or not _emergency_target_allowed(owner, target): continue
		var generation = _dying_lifecycle_generation
		var revision = turn_manager.get_context_revision()
		var owner_general = owner.awakening_revision
		var target_general = target.awakening_revision
		var registry = unit_registry.generation()
		var space = terrain_markers()
		var states = [owner.hp, target.hp, target.total_good_deed_marks()]
		var valid = func(): return not _game_over and generation == _dying_lifecycle_generation \
			and revision == turn_manager.get_context_revision() and _simba_emergency_enabled(owner) \
			and owner_general == owner.awakening_revision and target_general == target.awakening_revision \
			and registry == unit_registry.generation() and space == terrain_markers() \
			and states == [owner.hp, target.hp, target.total_good_deed_marks()] \
			and record == chain.damage and record.target == target and _emergency_target_allowed(owner, target)
		var choice: int
		if _simba_emergency_choice_override.is_valid():
			choice = await _simba_emergency_choice_override.call(owner, target, valid)
		elif not _is_human(owner):
			choice = await _choose_ai_response(owner, "simba_emergency", [0], {"target": TargetIdentity.key_for(players, unit_registry, target)})
		else:
			_set_input_player(owner)
			choice = await _show_choice_popup("是否发动【急救】：失去1体力，令%s获得1额外体力和1好事？" % target.player_name, ["发动急救"], valid)
		if not valid.call() or choice not in [-1, 0]: return CHOICE_INVALID
		if choice == -1: continue
		var outcome = await _run_steve_borrowed_effect(owner, "急救",
			_resolve_simba_emergency_owner.bind(owner, target, generation, revision, valid))
		if outcome == CHOICE_INVALID:
			_restore_input_owner()
			return CHOICE_INVALID
		if outcome == 1 or outcome == 2:
			_restore_input_owner()
			return 0 if outcome == 2 else 1
	_restore_input_owner()
	return 0

func _resolve_simba_emergency_owner(owner: Player, target: Player, generation: int, revision: int, valid: Callable) -> int:
	var ei_em = await _check_confirmed_skill_ei(owner, "急救", valid)
	if ei_em == CHOICE_INVALID or _game_over or generation != _dying_lifecycle_generation or not turn_manager.same_effect_context(revision):
		return CHOICE_INVALID
	if ei_em == 1 or _benny_has_skill_loss(owner, "急救"):
		return 0
	owner.lose_hp(1)
	var breath = await _check_tim_breath(owner, "急救", [target])
	if breath == CHOICE_INVALID or generation != _dying_lifecycle_generation \
			or not turn_manager.same_effect_context(revision):
		return CHOICE_INVALID
	if _game_over or owner.is_dead():
		# Q17: resume the original victim's rescue without a grant.
		return 2
	if _has_character_body(target) and not target.is_dead():
		target.receive_good_deed_from(owner)
		_history_event("skill", "%s 发动【急救】：失去1体力，%s获得1额外体力和1好事" % [owner.player_name, target.player_name], owner, [target])
	_sync_all_ui()
	# SI-Q3b: ordinary fee rescue starts after the grant.
	var rescue = await _resolve_dying(owner, null, "emergency_cost")
	if rescue == CHOICE_INVALID or generation != _dying_lifecycle_generation \
			or not turn_manager.same_effect_context(revision):
		return CHOICE_INVALID
	return 1

# I05d-4: private active skill and pre-rescue mark recovery. Optional prompts
# use one original countdown throughout target selection and confirmation.
func _simba_deeds_enabled(p: Player) -> bool:
	return is_instance_valid(p) and _has_character_body(p) and not p.is_dead() \
		and p.has_simba_deeds() and not _is_kneeling(p) and _skill_active_for_turn(p, "做好事")

func _good_deed_target_allowed(owner: Player, target: Player, reclaim: bool) -> bool:
	if target == null or not _has_character_body(target) or target.is_dead() or _is_kneeling(target): return false
	if not _can_target_body(owner, target) or not _mountain_effect_reaches(_retained_effect_anchor(owner), target): return false
	if reclaim: return target.good_deed_marks_from(owner) > 0
	return target != owner and target.is_alive()

func _choose_good_deed_target(owner: Player, candidates: Array[Player], reclaim: bool, allowed: Callable) -> int:
	var choice: int
	if _simba_deed_choice_override.is_valid():
		choice = await _simba_deed_choice_override.call(owner, candidates.duplicate(), reclaim, allowed)
	elif not _is_human(owner):
		choice = await _choose_ai_response(owner, "simba_reclaim" if reclaim else "simba_give", range(candidates.size()),
			{"targets": candidates.map(func(p): return TargetIdentity.key_for(players, unit_registry, p))})
	else:
		var prompt = GoodDeedPrompt.new()
		var names: Array[String] = []
		for target in candidates:
			var marks = target.good_deed_marks_from(owner) if reclaim else target.total_good_deed_marks()
			names.append("%s · 体力%d/%d · 好事%d" % [target.player_name, target.hp, target.max_hp, marks])
		prompt.setup("回收好事：选择一名角色，确认后回收其全部标记" if reclaim else "做好事：失去1体力，令另一名角色获得1额外体力和1好事", names)
		var answer = ChoicePromptAnswer.new()
		prompt.answered.connect(answer.submit)
		_set_input_player(owner)
		choice = await _wait_choice_prompt(prompt, answer, allowed)
	if not allowed.call() or choice < -1 or choice >= candidates.size(): return CHOICE_INVALID
	return choice

func _perform_good_deed(owner: Player) -> int:
	return await _run_steve_borrowed_effect(owner, "做好事", _perform_good_deed_effect.bind(owner))

func _perform_good_deed_effect(owner: Player) -> int:
	if not _simba_deeds_enabled(owner) or not _can_use_play_skill(owner) or _play_skill_execution_busy(): return 0
	var candidates: Array[Player] = []
	for target in _character_targets(owner):
		if _good_deed_target_allowed(owner, target, false): candidates.append(target)
	if candidates.is_empty(): return 0
	for child in _detail_popup_root.get_children(): child.queue_free()
	_detail_popup_root.visible = false
	var lease = {"owner": owner}
	_simba_deed_pending = lease
	var revision = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	var general = owner.awakening_revision
	var registry = unit_registry.generation()
	var space = terrain_markers()
	var target_states = candidates.map(func(p): return [p.awakening_revision, p.hp, p.total_good_deed_marks()])
	var valid = func(): return is_same(_simba_deed_pending, lease) and not _game_over \
		and revision == turn_manager.get_context_revision() and generation == _dying_lifecycle_generation \
		and _simba_deeds_enabled(owner) and _can_use_play_skill(owner) and general == owner.awakening_revision \
		and registry == unit_registry.generation() and space == terrain_markers() \
		and candidates.map(func(p): return [p.awakening_revision, p.hp, p.total_good_deed_marks()]) == target_states
	var selected = await _choose_good_deed_target(owner, candidates, false, valid)
	var result = selected if selected == CHOICE_INVALID else 0
	if selected >= 0:
		var target = candidates[selected]
		if not valid.call() or not _good_deed_target_allowed(owner, target, false): result = CHOICE_INVALID
		else:
			var ei_gd = await _check_confirmed_skill_ei(owner, "做好事", valid)
			if ei_gd != 0 or _game_over or generation != _dying_lifecycle_generation \
					or not turn_manager.same_effect_context(revision) or _benny_has_skill_loss(owner, "做好事"):
				if is_same(_simba_deed_pending, lease): _simba_deed_pending = {}
				_restore_input_owner()
				return CHOICE_INVALID if (ei_gd == CHOICE_INVALID or _game_over or generation != _dying_lifecycle_generation or not turn_manager.same_effect_context(revision)) else 0

			owner.lose_hp(1)
			var recipients: Array[Player] = [target]
			var lose_gd = func(t: Player) -> int:
				if not _good_deed_target_allowed(owner, t, false): return 0
				recipients.append(t)
				return 1
			var breath = await _check_tim_breath(owner, "做好事", recipients, lose_gd)
			if breath == CHOICE_INVALID or _game_over or generation != _dying_lifecycle_generation \
					or not turn_manager.same_effect_context(revision) or not is_same(_simba_deed_pending, lease):
				result = CHOICE_INVALID
			elif owner.is_dead():
				# Q10: the fee was paid, but Breath ended the skill before the grant.
				result = 1
			else:
				for recipient in recipients:
					if not _good_deed_target_allowed(owner, recipient, false): continue
					recipient.receive_good_deed_from(owner)
					if recipient == target:
						_history_event("skill", "%s 发动【做好事】：失去1体力，%s获得1额外体力和1好事" % [owner.player_name, recipient.player_name], owner, [recipient])
					else:
						_public_result("%s 因【呼吸】失败触发【做好事】，获得1额外体力和1好事" % recipient.player_name)
				_sync_all_ui()
				# SI-Q3: ordinary rescue for the fee starts after granting the effect.
				var dying = await _resolve_dying(owner, null, "good_deed_cost")
				if dying == CHOICE_INVALID or generation != _dying_lifecycle_generation or revision != turn_manager.get_context_revision():
					result = CHOICE_INVALID
				else:
					result = 1
	if is_same(_simba_deed_pending, lease): _simba_deed_pending = {}
	_restore_input_owner()
	return result

func _try_reclaim_good_deeds(owner: Player, allowed: Callable) -> int:
	while owner.is_dying() and _simba_deeds_enabled(owner) and _skill_active_for_turn(owner, "做好事"):
		var candidates: Array[Player] = []
		for target in _character_targets(owner):
			if _good_deed_target_allowed(owner, target, true): candidates.append(target)
		if candidates.is_empty(): break
		var revision = owner.awakening_revision
		var registry = unit_registry.generation()
		var space = terrain_markers()
		var states = candidates.map(func(p): return [p.awakening_revision, p.hp, p.total_good_deed_marks()])
		var valid = func(): return allowed.call() and _simba_deeds_enabled(owner) and owner.is_dying() \
			and revision == owner.awakening_revision and registry == unit_registry.generation() and space == terrain_markers() \
			and candidates.map(func(p): return [p.awakening_revision, p.hp, p.total_good_deed_marks()]) == states
		var selected = await _choose_good_deed_target(owner, candidates, true, valid)
		if selected == CHOICE_INVALID: return CHOICE_INVALID
		if selected == -1: break
		var target = candidates[selected]
		if not valid.call() or not _good_deed_target_allowed(owner, target, true): return CHOICE_INVALID
		var step_res = await _run_steve_borrowed_effect(owner, "做好事",
			_resolve_reclaim_good_deed_step.bind(owner, target, allowed, valid))
		if step_res == CHOICE_INVALID: return CHOICE_INVALID
		if step_res == 2: break
		if step_res == 3: return 0
	return 0

func _resolve_reclaim_good_deed_step(owner: Player, target: Player, allowed: Callable, valid: Callable) -> int:
	var ei_gd = await _check_confirmed_skill_ei(owner, "做好事", valid)
	if ei_gd == CHOICE_INVALID or not valid.call(): return CHOICE_INVALID
	if ei_gd == 1: return 2
	var hp_protected = _sally_hp_is_protected(target)
	var amount = owner.reclaim_good_deeds_from_source(owner, target, hp_protected)
	var target_result = "其体力受【抽烟】保护" if hp_protected else "扣除其%d体力" % amount
	_history_event("skill", "%s 回收%s的%d个【好事】：%s，自己回复%d体力" % [owner.player_name, target.player_name, amount, target_result, amount], owner, [target])
	var extra_gd_reclaim: Array[Player] = []
	var lose_gdr = func(t: Player) -> int:
		if not _good_deed_target_allowed(owner, t, true): return 0
		var t_prot = _sally_hp_is_protected(t)
		owner.reclaim_good_deeds_from_source(owner, t, t_prot)
		if t.is_dying(): extra_gd_reclaim.append(t)
		return 1
	if await _check_tim_breath(owner, "做好事", [target], lose_gdr) == CHOICE_INVALID or not allowed.call(): return CHOICE_INVALID
	for et in extra_gd_reclaim:
		if await _resolve_dying(et, null, "good_deed_reclaim") == CHOICE_INVALID or not allowed.call(): return CHOICE_INVALID
	_sync_all_ui()
	# SI-Q5b: the owner is already healed before nested target rescue.
	if owner.is_alive() and target.is_dying():
		var context: DyingContext = _dying_contexts.get(owner)
		if context != null:
			context.pending_good_deed_rescue = target
			return 3
	if await _resolve_dying(target, null, "good_deed_reclaim") == CHOICE_INVALID or not allowed.call(): return CHOICE_INVALID
	return 0

func _gay_target_valid(actor: Player, target: Player) -> bool:
	return target != null and _has_character_body(target) and target != actor and target.is_alive() \
		and not target.has_heinrich_homophobia() and target.gender == actor.gender and target.hp < target.max_hp and not _is_kneeling(target) \
		and _can_target_body(actor, target) and _mountain_effect_reaches(_retained_effect_anchor(actor), target)

func _has_gay_skill(p: Player) -> bool:
	return (p.has_general_skill("比尔·盖伊") or p.has_steve_borrowed_skill("Gay")) and _skill_active_for_turn(p, "Gay")

func _on_gay_skill_clicked(p: Player) -> void:
	if _play_skill_execution_busy() or not _can_use_play_skill(p):
		return
	if p != _local_player() or not _is_human(p):
		_update_debug("只能对自己使用【Gay】")
		return
	if not _has_gay_skill(p):
		return
	if turn_manager.current_phase != TurnManager.Phase.PLAY:
		_update_debug("【Gay】只能在出牌阶段发动")
		return
	if _gay_used:
		_update_debug("【Gay】每出牌阶段限一次，本阶段已使用")
		return
	if p.hand_size() <= 0:
		_update_debug("你没有手牌，无法发动【Gay】")
		return
	var has_target := false
	for pl in _character_targets(p):
		if _gay_target_valid(p, pl):
			has_target = true
			break
	if not has_target:
		_update_debug("没有已受伤的同性角色可以作为【Gay】目标")
		return
	# 关闭详情弹窗，避免挡住头像选择
	for child in _detail_popup_root.get_children():
		child.queue_free()
	_detail_popup_root.visible = false
	_begin_play_skill_selection()
	_is_gay_targeting = true
	_play_btn.visible = false
	_end_play_btn.visible = false
	_cancel_target_btn.visible = true
	_update_debug("【Gay】：请点击一名已受伤的同性角色（弃 X 张手牌，双方各回复 X 点体力）")

# Gay 目标点击（分发器在 _on_player_panel_click）：校验后弹 X 选择
func _on_gay_target_click(target: Player):
	if not _is_gay_targeting or not _play_skill_target_is_current():
		return
	var p = _local_player()
	if not _gay_target_valid(p, target): return
	if target == p:
		_update_debug("不能选择自己作为目标")
		return
	if not target.is_alive():
		_update_debug("目标已阵亡")
		return
	if target.gender != p.gender:
		_update_debug("%s 与你不是同性，不能选择" % target.player_name)
		return
	if target.hp >= target.max_hp:
		_update_debug("%s 未受伤（体力满），不能选择" % target.player_name)
		return
	if _is_kneeling(target):
		_update_debug("%s 处于【下跪】状态，不能成为目标！" % target.player_name)
		return
	_is_gay_targeting = false
	_cancel_target_btn.visible = false
	var selection = _play_skill_selection_generation
	await _execute_gay(p, target)
	if selection != _play_skill_selection_generation:
		return
	_restore_play_skill_buttons()
	_sync_all_ui()

# 执行【Gay】：弃 X 张手牌，双方各回复 X 点体力（X ≤ 双方体力上限最小值，且 ≤ 手牌数）
func _execute_gay(p: Player, target: Player) -> void:
	if _play_skill_execution_busy():
		return
	_gay_execution_generation += 1
	var owner = _gay_execution_generation
	_gay_execution_owner = owner
	await _execute_gay_pending(p, target, owner)
	if _gay_execution_owner == owner:
		_gay_execution_owner = -1

func _execute_gay_pending(p: Player, target: Player, owner: int) -> void:
	if not _can_use_play_skill(p):
		return
	if not _has_gay_skill(p) or not _gay_target_valid(p, target):
		return
	if _gay_used:
		return
	var revision = turn_manager.get_context_revision()
	var selection = _play_skill_selection_generation
	var valid = func(check_unused: bool = true):
		return _gay_execution_owner == owner and _gay_execution_generation == owner \
			and selection == _play_skill_selection_generation \
			and _can_use_play_skill(p) and turn_manager.same_effect_context(revision) \
			and _has_gay_skill(p) \
			and _gay_target_valid(p, target) and (not check_unused or not _gay_used)
	if not valid.call():
		return
	var max_x = mini(p.max_hp, target.max_hp)
	max_x = mini(max_x, p.hand_size())
	if max_x <= 0:
		_update_debug("没有可弃的手牌，【Gay】未发动")
		return
	var x := 0
	if _gay_x_override.is_valid():
		x = await _gay_x_override.call()
	elif _is_human(p):
		_set_input_player(p)
		x = await _show_gay_x_picker(max_x, valid)
	if x == CHOICE_INVALID or not valid.call():
		return
	if x <= 0 or x > max_x:
		_update_debug("取消【Gay】")
		_sync_all_ui()
		return
	# 弹窗返回后重新验证，数量不足不得部分支付或获得效果。
	if x > mini(p.max_hp, target.max_hp) or p.hand_size() < x:
		return
	await _run_steve_borrowed_effect(p, "Gay", _resolve_gay_payment.bind(p, target, x, valid))

func _resolve_gay_payment(p: Player, target: Player, x: int, valid: Callable) -> void:
	var fee_valid = func(): return valid.call() and x <= mini(p.max_hp, target.max_hp)
	var before_payment = func(): return await _check_confirmed_skill_ei(p, "Gay", fee_valid) == 0
	var paid = await _select_hand_discard_result(p, x, false, fee_valid, null, "", STEP_SECONDS, before_payment)
	if paid != HandDiscardOutcome.PAID: return
	if not valid.call() or x > mini(p.max_hp, target.max_hp):
		return
	_gay_used = true
	var extra_gay: Array[Player] = []
	var lose_gay = func(t: Player) -> int:
		if not _gay_target_valid(p, t): return 0
		if not extra_gay.has(t): extra_gay.append(t)
		return 1
	if await _check_tim_breath(p, "Gay", [target], lose_gay) == CHOICE_INVALID or not valid.call(false): return
	var audience: Array[Player] = [p, target]
	audience.append_array(extra_gay)
	var immune = await _peter_ignore_effect(target,audience,"gay",func(): return valid.call(false),false)
	if immune == CHOICE_INVALID: return
	var p_before = p.hp
	var t_before = target.hp
	p.heal(x)
	if immune != 1: target.heal(x)
	for gt in extra_gay:
		if is_instance_valid(gt) and gt.is_alive(): gt.heal(x)
	if immune == 1:
		_public_result("%s 发动【Gay】：弃置 %d 张手牌，自身回复 %d 点体力；%s 免除此效果，体力不变" % [p.player_name,x,p.hp-p_before,target.player_name])
	else:
		_public_result("%s 发动【Gay】：弃置 %d 张手牌，与 %s 各回复 %d 点体力（%d/%d → %d/%d；%d/%d → %d/%d）" % [p.player_name, x, target.player_name, x, p_before, p.max_hp, p.hp, p.max_hp, t_before, target.max_hp, target.hp, target.max_hp])
	_sync_all_ui()

# X 选择弹窗（玩家0）：返回 1..max_x（取消返回 0）
func _show_gay_x_picker(max_x: int, allowed: Callable = Callable()) -> int:
	var buttons: Array = []
	for i in range(1, max_x + 1):
		buttons.append("弃置 %d 张，各回复 %d 点" % [i, i])
	var idx = await _show_choice_popup("【Gay】：弃置 X 张手牌（X ≤ %d），双方各回复 X 点体力" % max_x, buttons, allowed)
	if idx == CHOICE_INVALID:
		return CHOICE_INVALID
	if idx < 0:
		return 0
	return idx + 1

# ============================
#  【没用】麦克斯·欧尼斯特：出牌阶段限一次，弃 X 张牌交换两名角色的 X 个装备区域
#  X = 选择的区域对数（武器/防具各最多一对、坐骑最多四对）；坐骑可跨槽位交换。
#  E05：空槽与暗置均可交换；暗置声明由原持有者完成。
# ============================

func _has_meiyong_swap(p: Player) -> bool:
	return p.has_general_skill("麦克斯·欧尼斯特") or p.has_steve_borrowed_skill("没用")

# 详情弹窗技能点击：进入两名角色选择模式（与【装逼】等主动技能一致）
func _on_lanzhonghou_skill_clicked(p: Player) -> void:
	if not _can_use_play_skill(p):
		return
	if p != _local_player() or not _is_human(p):
		_update_debug("只能对自己使用【没用】")
		return
	if not _has_meiyong_swap(p) or not _skill_active_for_turn(p, "没用"):
		return
	if turn_manager.current_phase != TurnManager.Phase.PLAY:
		_show_toast("【没用】只能在你的出牌阶段发动")
		return
	if _lanzhonghou_used:
		_show_toast("本出牌阶段已使用过【没用】")
		return
	if p.hand_size() <= 0:
		_show_toast("【没用】发动条件：至少有一张手牌（弃 X 张牌）")
		return
	_start_lanzhonghou_mode()

func _start_lanzhonghou_mode():
	if _play_skill_execution_busy() or not _can_use_play_skill(_local_player()):
		return
	_begin_play_skill_selection()
	_is_lanzhonghou_targeting = true
	_lanzhonghou_selected.clear()
	_lanzhonghou_pending.clear()
	_play_btn.visible = false
	_end_play_btn.visible = false
	_cancel_target_btn.visible = true
	# 关闭详情弹窗，避免挡住头像选择
	for child in _detail_popup_root.get_children():
		child.queue_free()
	_detail_popup_root.visible = false
	_update_debug("【没用】：请点击两名角色（可含自己）的头像，选择交换装备的角色（当前 0/2）")

# 没用角色选择：点击头像 toggle（选满 2 名进入区域选择）
func _on_lanzhonghou_target_click(target: Player):
	if not _is_lanzhonghou_targeting or not _play_skill_target_is_current():
		return
	if not _equipment_swap_target_valid(_local_player(), target): return
	if not target.is_alive():
		_update_debug("目标已阵亡")
		return
	# 【下跪】：下跪状态不会成为任何效果的目标
	if _is_kneeling(target):
		_update_debug("%s 处于【下跪】状态，不能选择！" % target.player_name)
		return
	if _lanzhonghou_selected.has(target):
		_lanzhonghou_selected.erase(target)
		_update_debug("已取消选择 %s（当前 %d/2）" % [target.player_name, _lanzhonghou_selected.size()])
		return
	if _lanzhonghou_selected.size() >= 2:
		_update_debug("已选满 2 名角色，请点击「取消选择」重新选择")
		return
	_lanzhonghou_selected.append(target)
	_update_debug("已选择 %s（当前 %d/2）" % [target.player_name, _lanzhonghou_selected.size()])
	if _lanzhonghou_selected.size() == 2:
		var a = _lanzhonghou_selected[0]
		var b = _lanzhonghou_selected[1]
		_is_lanzhonghou_targeting = false
		_cancel_target_btn.visible = false
		var selection = _play_skill_selection_generation
		await _run_lanzhonghou(a, b)
		if selection != _play_skill_selection_generation:
			return
		_restore_play_skill_buttons()
		_sync_all_ui()

# 区域选择循环：武器/防具/坐骑 各最多一次；「完成交换」后弃 X 张牌并统一执行交换
func _equipment_swap_target_valid(actor: Player, target: Player) -> bool:
	return target != null and _has_character_body(target) and target.is_alive() and not _is_kneeling(target) \
		and _can_target_body(actor, target) and _mountain_effect_reaches(_retained_effect_anchor(actor), target)

func _run_lanzhonghou(a: Player, b: Player) -> void:
	if _play_skill_execution_busy():
		return
	_lanzhonghou_execution_generation += 1
	var owner = _lanzhonghou_execution_generation
	_lanzhonghou_execution_owner = owner
	await _run_lanzhonghou_pending(a, b, owner)
	if _lanzhonghou_execution_owner == owner:
		_lanzhonghou_execution_owner = -1

func _run_lanzhonghou_pending(a: Player, b: Player, owner: int) -> void:
	if not _can_use_play_skill(_local_player()):
		return
	var p = _local_player()
	if not _has_meiyong_swap(p) or not p.is_alive():
		return
	var revision = turn_manager.get_context_revision()
	var selection = _play_skill_selection_generation
	var reset = p.general_reset_revision
	var action_valid = func():
		return _lanzhonghou_execution_owner == owner and _lanzhonghou_execution_generation == owner \
			and selection == _play_skill_selection_generation and turn_manager.same_effect_context(revision) \
			and _can_use_play_skill(p) and p.general_reset_revision == reset \
			and (_lanzhonghou_used or (_has_meiyong_swap(p) and _skill_active_for_turn(p, "没用"))) \
			and _has_character_body(a) and _has_character_body(b) and a != b and a.is_alive() and b.is_alive() \
			and _equipment_swap_target_valid(p, a) and _equipment_swap_target_valid(p, b) \
			and not _is_kneeling(a) and not _is_kneeling(b)
	if not action_valid.call():
		return
	if _lanzhonghou_used or not _skill_active_for_turn(p, "没用"):
		return
	# X = 交换区域对数：武器/防具各最多 1 对，坐骑最多 4 对（每名角色 4 个坐骑槽）→ 上限 6 对，弃 X 张牌
	var max_pick = mini(6, p.hand_size())
	var pending: Array = []
	_lanzhonghou_pending = pending
	while true:
		var zone = await _ask_lanzhonghou_zone(a, b, pending, max_pick, action_valid)
		if zone == "invalid" or not action_valid.call():
			pending.clear()
			return
		if zone == "cancel":
			pending.clear()
			_update_debug("取消【没用】，未消耗手牌")
			return
		if zone == "done":
			break
		match zone:
			"weapon", "armor":
				if _lanzhonghou_zone_picked(pending, zone) or (not a.equipment.has(zone) and not b.equipment.has(zone)):
					continue
				pending.append({"zone": zone, "a": a, "slot_a": zone, "b": b, "slot_b": zone,
					"card_a": _equipment_resource_for_pick(a, zone), "card_b": _equipment_resource_for_pick(b, zone), "ok": true})
			"mount":
				# 坐骑最多 4 对（防御：UI 已禁用，直调时也拦）
				if _lanzhonghou_count(pending, "mount") >= 4:
					_update_debug("坐骑区域最多选择 4 对")
					continue
				# 坐骑可移入空槽；双方选中的槽位不能同时为空。
				var used_a := {}
				var used_b := {}
				for entry in pending:
					if entry.zone == "mount":
						used_a[entry.slot_a] = true
						used_b[entry.slot_b] = true
				var slots_a: Array[String] = []
				for s in Player.MOUNT_SLOTS:
					if not used_a.has(s):
						slots_a.append(s)
				var slots_b: Array[String] = []
				for s in Player.MOUNT_SLOTS:
					if not used_b.has(s):
						slots_b.append(s)
				if slots_a.is_empty() or slots_b.is_empty() or not _lanzhonghou_has_swappable_mount(a, pending, true) and not _lanzhonghou_has_swappable_mount(b, pending, false):
					continue
				var pair_no = _lanzhonghou_count(pending, "mount") + 1
				var slot_a = await _ask_lanzhonghou_mount_slot(a, slots_a, "选择 %s 要交换的坐骑（第 %d 对坐骑）：" % [a.player_name, pair_no], action_valid)
				if slot_a == "invalid" or not action_valid.call():
					pending.clear()
					return
				if slot_a == "cancel" or not slots_a.has(slot_a):
					continue
				if not a.equipment.has(slot_a):
					for s in slots_b.duplicate():
						if not b.equipment.has(s):
							slots_b.erase(s)
				if slots_b.is_empty():
					continue
				var original_a = _equipment_resource_for_pick(a, slot_a)
				var type_a = a.equipment.get(slot_a, -1)
				var pair_valid = func():
					return action_valid.call() and _equipment_resource_for_pick(a, slot_a) == original_a and a.equipment.get(slot_a, -1) == type_a
				var slot_b = await _ask_lanzhonghou_mount_slot(b, slots_b, "选择 %s 要交换的坐骑（第 %d 对坐骑）：" % [b.player_name, pair_no], pair_valid)
				if slot_b == "invalid" or not pair_valid.call():
					pending.clear()
					return
				if slot_b == "cancel" or not slots_b.has(slot_b):
					continue
				pending.append({"zone": "mount", "a": a, "slot_a": slot_a, "b": b, "slot_b": slot_b,
					"card_a": _equipment_resource_for_pick(a, slot_a), "card_b": _equipment_resource_for_pick(b, slot_b), "ok": true})
	await _commit_lanzhonghou_swap(p, a, b, pending, action_valid)

func _commit_lanzhonghou_swap(p: Player, a: Player, b: Player, pending: Array, action_valid: Callable,
		command_payment_step: float = -1.0) -> void:
	await _run_steve_borrowed_effect(p, "没用", _commit_lanzhonghou_swap_effect.bind(p, a, b, pending, action_valid, command_payment_step))

func _commit_lanzhonghou_swap_effect(p: Player, a: Player, b: Player, pending: Array, action_valid: Callable,
		command_payment_step: float = -1.0) -> void:
	var borrowed = p.has_steve_borrowed_skill("没用")
	var x = pending.size()
	if x <= 0:
		_update_debug("没有选择任何区域，取消【没用】")
		return
	for entry in pending:
		if entry.has("card_a") and (_equipment_resource_for_pick(entry.a, entry.slot_a) != entry.card_a \
				or _equipment_resource_for_pick(entry.b, entry.slot_b) != entry.card_b):
			pending.clear()
			return
		var hidden_a = entry.a.equipment.get(entry.slot_a, -1) == CardData.CardSubType.HIDDEN_EQUIPMENT
		var hidden_b = entry.b.equipment.get(entry.slot_b, -1) == CardData.CardSubType.HIDDEN_EQUIPMENT
		if (hidden_a or hidden_b) and (entry.zone == "mount" and hidden_a and hidden_b \
				or (hidden_a and entry.card_a == null) \
				or (hidden_b and entry.card_b == null)):
			_update_debug("所选暗置交换组合尚未支持，未支付费用")
			pending.clear()
			return
	# 多次选择期间牌可能离手，必须一次完整支付才开始交换。
	var valid = func():
		if not action_valid.call() or _lanzhonghou_used or not _skill_active_for_turn(p, "没用"): return false
		for entry in pending:
			if _equipment_resource_for_pick(entry.a, entry.slot_a) != entry.card_a or _equipment_resource_for_pick(entry.b, entry.slot_b) != entry.card_b: return false
		return true
	var before_payment = func() -> bool:
		return await _check_confirmed_skill_ei(p, "没用", valid) == 0
	if await _select_hand_discard_result(p, x, command_payment_step >= 0, valid, null, "chixiong",
			command_payment_step if command_payment_step >= 0 else STEP_SECONDS, before_payment) != HandDiscardOutcome.PAID:
		pending.clear()
		return
	if not valid.call():
		pending.clear()
		return
	_lanzhonghou_used = true # 支付后立即记入当前阶段；后续暗置声明等待不能写进另一个阶段。
	# I05-P-Q14: exchanging equipment is atomic for the two recipients.
	# Immunity cancels the exchange, never the already-paid skill cost.
	var audience: Array[Player] = [a,b]
	var swap_valid = func():
		return action_valid.call() and pending.all(func(entry):
			return _equipment_resource_for_pick(entry.a,entry.slot_a)==entry.card_a \
				and _equipment_resource_for_pick(entry.b,entry.slot_b)==entry.card_b)
	for recipient in audience:
		var immune = await _peter_ignore_effect(recipient,audience,"equipment_swap",swap_valid)
		if immune == CHOICE_INVALID or immune == 1:
			pending.clear()
			_sync_all_ui()
			return
	# Q12: one skill, all original pairs. Ask before the first real move.
	var losses: Array[Dictionary] = []
	for entry in pending:
		var loss_slots_a: Array[String] = [entry.slot_a]
		var loss_slots_b: Array[String] = [entry.slot_b]
		losses.append_array(_equipment_loss_atoms(entry.a, loss_slots_a))
		losses.append_array(_equipment_loss_atoms(entry.b, loss_slots_b))
	var tim_rotated := [false]
	var breath_intercepted := [false]
	var lose_lzh = func(t: Player) -> int:
		var rr = await _tim_rotate_meiyong_entries(p, a, b, pending, t, action_valid)
		if rr == 1: tim_rotated[0] = true
		return rr
	var on_breath_intercepted = func(): breath_intercepted[0] = true
	if await _check_tim_breath(p, "没用", [a, b], lose_lzh, [], on_breath_intercepted) == CHOICE_INVALID:
		pending.clear()
		return
	if tim_rotated[0]:
		_public_result("%s 发动【没用】并因【呼吸】三方轮换装备" % p.player_name)
		pending.clear()
		_sync_all_ui()
		return
	if borrowed and not p.has_steve_borrowed_skill("没用") and not breath_intercepted[0]:
		pending.clear()
		_sync_all_ui()
		return
	var boundary = await _before_external_card_loss(p, "equipment_swap", losses, swap_valid)
	if boundary != CardLossTransaction.Outcome.ALLOW:
		pending.clear()
		_sync_all_ui()
		return
	# 统一执行交换
	var swapped = 0
	for entry in pending:
		if not action_valid.call():
			pending.clear()
			return
		if not entry.ok:
			var zone_name = "武器" if entry.zone == "weapon" else ("护甲" if entry.zone == "armor" else "坐骑")
			_update_debug("%s 区域：一方没有装备（或为暗置装备），装备直接归还，不交换" % zone_name)
			continue
		if entry.has("card_a") and (_equipment_resource_for_pick(entry.a, entry.slot_a) != entry.card_a \
				or _equipment_resource_for_pick(entry.b, entry.slot_b) != entry.card_b):
			continue
		if _swap_equip_slot(entry.a, entry.slot_a, entry.b, entry.slot_b):
			swapped += 1
			var declarations: Array = []
			if entry.card_a != null and entry.card_a.sub_type == CardData.CardSubType.HIDDEN_EQUIPMENT:
				declarations.append([entry.a, entry.b, entry.slot_b, entry.card_a])
			if entry.card_b != null and entry.card_b.sub_type == CardData.CardSubType.HIDDEN_EQUIPMENT:
				declarations.append([entry.b, entry.a, entry.slot_a, entry.card_b])
			if declarations.size() == 2:
				var a_first = _lanzhonghou_hidden_first_override.call() if _lanzhonghou_hidden_first_override.is_valid() else randi() % 2 == 0
				if not a_first:
					declarations.reverse()
			for declaration in declarations:
				await _declare_exchanged_hidden_equipment(declaration[0], declaration[1], declaration[2], declaration[3])
				if not action_valid.call():
					pending.clear()
					return
	_public_result("%s 发动【没用】：弃置 %d 张手牌，交换了 %s 与 %s 的 %d 个装备区域" % [p.player_name, x, a.player_name, b.player_name, swapped])
	pending.clear()
	_sync_all_ui()

# 已选择的某区域类别数量（weapon/armor 最多 1，mount 最多 4）
func _lanzhonghou_count(picked: Array, zone: String) -> int:
	var n := 0
	for entry in picked:
		if entry.zone == zone:
			n += 1
	return n

# 是否已选择过该区域类别
func _lanzhonghou_zone_picked(picked: Array, zone: String) -> bool:
	return _lanzhonghou_count(picked, zone) > 0

# 该角色是否还有未使用的坐骑（含暗置）；另一侧可选择空槽接牌。
func _lanzhonghou_has_swappable_mount(p: Player, picked: Array = [], is_a: bool = true) -> bool:
	var used := {}
	for entry in picked:
		if entry.zone == "mount":
			used[entry.slot_a if is_a else entry.slot_b] = true
	for s in p.get_mount_slots():
		if not used.has(s):
			return true
	return false

# 区域选择弹窗：武器/防具/坐骑（各最多一次）+ 完成交换 + 取消（锚点居中）
func _ask_lanzhonghou_zone(a: Player, b: Player, picked: Array, max_pick: int, allowed: Callable = Callable()) -> String:
	var originals: Array = []
	for owner in [a, b]:
		var slots: Dictionary = {}
		for slot in Player.EQUIP_SLOTS:
			slots[slot] = [owner.equipment.get(slot, -1), _equipment_resource_for_pick(owner, slot)]
		originals.append({"owner": owner, "slots": slots})
	var valid = func():
		if allowed.is_valid() and not allowed.call(): return false
		for entry in originals:
			if not _has_character_body(entry.owner) or not entry.owner.is_alive() or _is_kneeling(entry.owner) \
				or not _can_target_body(_play_actor(), entry.owner): return false
			for slot in entry.slots:
				if entry.owner.equipment.get(slot, -1) != entry.slots[slot][0] or _equipment_resource_for_pick(entry.owner, slot) != entry.slots[slot][1]: return false
		return true
	if not valid.call(): return "invalid"
	if _lanzhonghou_zone_override.is_valid():
		var reply = await _lanzhonghou_zone_override.call()
		return reply if valid.call() else "invalid"
	var answer = ChoicePromptAnswer.new()

	var overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.55)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 100

	var vbox = VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	overlay.add_child(vbox)

	var label = Label.new()
	label.text = "交换 %s 与 %s 的装备区域（已选 %d 对，共弃 %d 张牌）\n武器/防具各 1 对，坐骑最多 4 对（可跨槽位）：" % [a.player_name, b.player_name, picked.size(), picked.size()]
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_color", Color(1, 0.9, 0.7))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(560, 60)
	vbox.add_child(label)

	var hbox = HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 14)
	vbox.add_child(hbox)

	var weapon_btn = Button.new()
	weapon_btn.text = "武器"
	weapon_btn.custom_minimum_size = Vector2(120, 44)
	weapon_btn.disabled = _lanzhonghou_zone_picked(picked, "weapon") or picked.size() >= max_pick \
			or (not a.equipment.has("weapon") and not b.equipment.has("weapon"))
	weapon_btn.pressed.connect(func():
		if not weapon_btn.disabled: answer.submit(0)
	, CONNECT_ONE_SHOT)
	hbox.add_child(weapon_btn)

	var armor_btn = Button.new()
	armor_btn.text = "防具"
	armor_btn.custom_minimum_size = Vector2(120, 44)
	armor_btn.disabled = _lanzhonghou_zone_picked(picked, "armor") or picked.size() >= max_pick \
			or (not a.equipment.has("armor") and not b.equipment.has("armor"))
	armor_btn.pressed.connect(func():
		if not armor_btn.disabled: answer.submit(1)
	, CONNECT_ONE_SHOT)
	hbox.add_child(armor_btn)

	var mount_btn = Button.new()
	mount_btn.text = "坐骑"
	mount_btn.custom_minimum_size = Vector2(120, 44)
	mount_btn.disabled = _lanzhonghou_count(picked, "mount") >= 4 or picked.size() >= max_pick \
			or (not _lanzhonghou_has_swappable_mount(a, picked, true) and not _lanzhonghou_has_swappable_mount(b, picked, false))
	mount_btn.pressed.connect(func():
		if not mount_btn.disabled: answer.submit(2)
	, CONNECT_ONE_SHOT)
	hbox.add_child(mount_btn)

	var done_btn = Button.new()
	done_btn.text = "完成交换（弃 %d 张牌）" % picked.size()
	done_btn.custom_minimum_size = Vector2(180, 44)
	done_btn.disabled = picked.is_empty()
	done_btn.pressed.connect(func():
		if not done_btn.disabled: answer.submit(3)
	, CONNECT_ONE_SHOT)
	hbox.add_child(done_btn)

	var cancel_btn = Button.new()
	cancel_btn.text = "取消"
	cancel_btn.custom_minimum_size = Vector2(120, 44)
	cancel_btn.modulate = Color(0.7, 0.7, 0.7)
	cancel_btn.pressed.connect(func():
		answer.submit(-1)
	, CONNECT_ONE_SHOT)
	vbox.add_child(cancel_btn)

	var result = await _wait_choice_prompt(overlay, answer, valid, false)
	if result == CHOICE_INVALID or not valid.call(): return "invalid"
	return ["weapon", "armor", "mount", "done"][result] if result >= 0 and result < 4 else "cancel"

# 坐骑槽选择弹窗：返回槽位或 "cancel"（锚点居中；可选空槽）
func _ask_lanzhonghou_mount_slot(target: Player, slots: Array[String], title: String, allowed: Callable = Callable()) -> String:
	var options: Array[String] = []
	var originals: Dictionary = {}
	for slot in slots:
		if Player.MOUNT_SLOTS.has(slot) and not options.has(slot):
			options.append(slot)
			originals[slot] = [target.equipment.get(slot, -1), _equipment_resource_for_pick(target, slot)]
	var valid = func():
		if not _has_character_body(target) or not target.is_alive() or _is_kneeling(target) or (allowed.is_valid() and not allowed.call()): return false
		for slot in originals:
			if target.equipment.get(slot, -1) != originals[slot][0] or _equipment_resource_for_pick(target, slot) != originals[slot][1]: return false
		return true
	if options.is_empty() or not valid.call(): return "invalid"
	if _lanzhonghou_mount_override.is_valid():
		var reply = await _lanzhonghou_mount_override.call(target, options)
		return reply if valid.call() and (reply == "cancel" or options.has(reply)) else "invalid"
	var answer = ChoicePromptAnswer.new()

	var overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.55)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 100

	var vbox = VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	overlay.add_child(vbox)

	var label = Label.new()
	label.text = title
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_color", Color(1, 0.9, 0.7))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(540, 40)
	vbox.add_child(label)

	var hbox = HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 14)
	vbox.add_child(hbox)

	for index in options.size():
		var slot = options[index]
		var btn = Button.new()
		btn.text = "%s：%s" % [Player.EQUIP_SLOT_NAMES[slot], CardData.get_type_name(target.equipment[slot]) if target.equipment.has(slot) else "空槽"]
		btn.custom_minimum_size = Vector2(140, 44)
		btn.pressed.connect(func(): answer.submit(index), CONNECT_ONE_SHOT)
		hbox.add_child(btn)

	var cancel_btn = Button.new()
	cancel_btn.text = "取消"
	cancel_btn.custom_minimum_size = Vector2(140, 44)
	cancel_btn.modulate = Color(0.7, 0.7, 0.7)
	cancel_btn.pressed.connect(func():
		answer.submit(-1)
	, CONNECT_ONE_SHOT)
	vbox.add_child(cancel_btn)

	var result = await _wait_choice_prompt(overlay, answer, valid, false)
	if result == CHOICE_INVALID or not valid.call(): return "invalid"
	return options[result] if result >= 0 and result < options.size() else "cancel"

# 交换两名角色指定槽位的装备（武器/防具同槽位；坐骑可跨槽位）
# 一侧空槽时移动原牌；暗置与明置武器／防具可先互换原牌，再由原持有者声明暗置牌。
# 双方明置时的旧轻量装卸仍待B04核对失去效果；暗置/明置和单边空槽按失去装备处理。
func _swap_equip_slot(pA: Player, slot_a: String, pB: Player, slot_b: String) -> bool:
	var has_a = pA.equipment.has(slot_a)
	var has_b = pB.equipment.has(slot_b)
	if not has_a and not has_b:
		return false
	var subA = pA.equipment.get(slot_a, -1)
	var subB = pB.equipment.get(slot_b, -1)
	if subA == CardData.CardSubType.HIDDEN_EQUIPMENT or subB == CardData.CardSubType.HIDDEN_EQUIPMENT:
		if has_a and has_b and subA == CardData.CardSubType.HIDDEN_EQUIPMENT and subB == subA:
			var hidden_a = pA.get_hidden_equipment_card(slot_a)
			var hidden_b = pB.get_hidden_equipment_card(slot_b)
			if hidden_a == null or hidden_b == null or hidden_a == hidden_b \
					or slot_a != slot_b or not ["weapon", "armor"].has(slot_a):
				return false
			pA.remove_equipment(slot_a)
			pB.remove_equipment(slot_b)
			if not pA.equip_hidden_card_to_slot(slot_a, hidden_b):
				pA.equip_hidden_card_to_slot(slot_a, hidden_a)
				pB.equip_hidden_card_to_slot(slot_b, hidden_b)
				return false
			if not pB.equip_hidden_card_to_slot(slot_b, hidden_a):
				pA.remove_equipment(slot_a)
				pA.equip_hidden_card_to_slot(slot_a, hidden_a)
				pB.equip_hidden_card_to_slot(slot_b, hidden_b)
				return false
			_public_result("交换了 %s 与 %s 的两张暗置装备" % [pA.player_name, pB.player_name])
			return true
		if has_a and has_b and subA != subB:
			var exchange_hidden_owner = pA if subA == CardData.CardSubType.HIDDEN_EQUIPMENT else pB
			var exchange_hidden_slot = slot_a if subA == CardData.CardSubType.HIDDEN_EQUIPMENT else slot_b
			var exchange_visible_owner = pB if exchange_hidden_owner == pA else pA
			var exchange_visible_slot = slot_b if exchange_hidden_owner == pA else slot_a
			var exchange_hidden_card = exchange_hidden_owner.get_hidden_equipment_card(exchange_hidden_slot)
			var exchange_visible_card = exchange_visible_owner.get_equipment_card(exchange_visible_slot)
			if exchange_hidden_card == null or exchange_visible_card == null:
				return false
			exchange_hidden_owner.remove_equipment(exchange_hidden_slot)
			exchange_visible_owner.remove_equipment(exchange_visible_slot)
			if not exchange_hidden_owner.equip_card_to_slot(exchange_hidden_slot, exchange_visible_card):
				exchange_hidden_owner.equip_hidden_card_to_slot(exchange_hidden_slot, exchange_hidden_card)
				exchange_visible_owner.equip_card_to_slot(exchange_visible_slot, exchange_visible_card)
				return false
			if not exchange_visible_owner.equip_hidden_card_to_slot(exchange_visible_slot, exchange_hidden_card):
				exchange_hidden_owner.remove_equipment(exchange_hidden_slot)
				exchange_hidden_owner.equip_hidden_card_to_slot(exchange_hidden_slot, exchange_hidden_card)
				exchange_visible_owner.equip_card_to_slot(exchange_visible_slot, exchange_visible_card)
				return false
			_public_result("交换了 %s 的暗置装备与 %s 的【%s】" % [exchange_hidden_owner.player_name, exchange_visible_owner.player_name, exchange_visible_card.card_name])
			return true
		if has_a == has_b:
			return false
		var hidden_source = pA if has_a else pB
		var hidden_slot = slot_a if has_a else slot_b
		var empty_dest = pB if has_a else pA
		var empty_slot = slot_b if has_a else slot_a
		if hidden_source.get_hidden_equipment_card(hidden_slot) == null:
			return false
		var hidden_card = hidden_source.remove_equipment(hidden_slot)
		if not empty_dest.equip_hidden_card_to_slot(empty_slot, hidden_card):
			hidden_source.equip_hidden_card_to_slot(hidden_slot, hidden_card)
			return false
		_public_result("%s 的暗置装备交换至 %s 的空装备槽" % [hidden_source.player_name, empty_dest.player_name])
		return true
	if not has_a or not has_b:
		var source = pA if has_a else pB
		var source_slot = slot_a if has_a else slot_b
		var dest = pB if has_a else pA
		var dest_slot = slot_b if has_a else slot_a
		var moved = source.remove_equipment(source_slot)
		if moved == null:
			return false
		if not dest.equip_card_to_slot(dest_slot, moved):
			source.equip_card_to_slot(source_slot, moved)
			return false
		_public_result("%s 的【%s】交换至 %s 的空装备槽" % [source.player_name, moved.card_name, dest.player_name])
		return true
	var card_a = pA.detach_equipment_quiet(slot_a)
	var card_b = pB.detach_equipment_quiet(slot_b)
	if card_a == null or card_b == null:
		# 前置检查后不应失败；若旧入口状态异常，尽量原位恢复，绝不凭类型造第二张牌。
		if card_a != null:
			pA.equip_card_to_slot(slot_a, card_a)
		if card_b != null:
			pB.equip_card_to_slot(slot_b, card_b)
		return false
	pA.equip_card_to_slot(slot_a, card_b)
	pB.equip_card_to_slot(slot_b, card_a)
	_public_result("交换了 %s 的【%s】与 %s 的【%s】" % [pA.player_name, CardData.get_type_name(subA), pB.player_name, CardData.get_type_name(subB)])
	return true

# ============================
#  【烂忠厚】麦克斯·欧尼斯特：回合开始阶段摸一张牌，跳过自己的一个阶段，令其他角色立刻获得对应阶段
#  选项1（判定）：目标立刻判定，其乐不思蜀/兵粮寸断失效（闪电/火烧连营正常生效）
#  选项2（摸牌）：目标立刻摸 2 张；选项3（出牌）：目标立刻获得出牌阶段，AI使用共同决策入口。
# ============================

# 回合开始阶段询问：是否发动 + 三选一 + 选择目标（由 _do_start 调用）
func _has_meiyong_gift(p: Player) -> bool:
	return p.has_general_skill("麦克斯·欧尼斯特") or p.has_steve_borrowed_skill("烂忠厚")

func _maybe_meiyong(p: Player) -> int:
	return await _run_steve_borrowed_effect(p, "烂忠厚", _maybe_meiyong_effect.bind(p))

func _maybe_meiyong_effect(p: Player) -> int:
	if not _has_meiyong_gift(p) or _benny_has_skill_loss(p, "烂忠厚"): return 0
	if _meiyong_execution_owner != -1: return CHOICE_INVALID
	_meiyong_execution_generation += 1
	var owner = _meiyong_execution_generation
	_meiyong_execution_owner = owner
	var result = await _maybe_meiyong_pending(p, owner)
	if _meiyong_execution_owner == owner: _meiyong_execution_owner = -1
	return result

func _maybe_meiyong_pending(p: Player, owner: int) -> int:
	var revision = turn_manager.get_context_revision()
	var source_general = p.general_name
	var borrowed = p.has_steve_borrowed_skill("烂忠厚")
	var valid = func():
		return not _game_over and _has_character_body(p) and p.is_alive() and not p.philipp_sealed \
			and p.general_name == source_general \
			and _meiyong_execution_owner == owner and _meiyong_execution_generation == owner \
			and turn_manager.same_effect_context(revision) and turn_manager.current_player_idx == p.seat_index \
			and turn_manager.current_phase == TurnManager.Phase.START and not turn_manager.skip_full_turn
	var available = func(): return valid.call() and _has_meiyong_gift(p) and not _benny_has_skill_loss(p, "烂忠厚")
	if not available.call(): return CHOICE_INVALID
	# AI策略暂不主动发动此技能；获得的出牌阶段仍正常决策。
	if not _is_human(p) and not _meiyong_override.is_valid():
		return 0
	# 是否发动（玩家0弹窗 / 测试钩子）
	var activate := 0
	var remaining: Array = [STEP_SECONDS]
	if _meiyong_override.is_valid():
		var reply = await _meiyong_override.call()
		activate = CHOICE_INVALID if typeof(reply) == TYPE_INT and reply == CHOICE_INVALID else (1 if reply else 0)
	else:
		_set_input_player(p)
		activate = await _show_meiyong_activate_prompt(available, remaining)
	if activate == CHOICE_INVALID or not available.call(): return CHOICE_INVALID
	if activate != 1: return 0
	# 最终选定合法目标及阶段之前不摸牌、不跳过阶段。
	var chosen = await _choose_meiyong_phase_target(p, available, float(remaining[0]))
	if typeof(chosen) == TYPE_INT:
		return CHOICE_INVALID if chosen == CHOICE_INVALID else 0
	if not available.call(): return CHOICE_INVALID
	var chosen_target: Player = chosen.target
	var chosen_option: int = chosen.option
	if not _meiyong_target_valid(p, chosen_target, chosen_option): return CHOICE_INVALID
	var ei_lzh = await _check_confirmed_skill_ei(p, "烂忠厚", available)
	if ei_lzh != 0: return CHOICE_INVALID if ei_lzh == CHOICE_INVALID else 0
	if not available.call(): return CHOICE_INVALID
	if not _meiyong_target_valid(p, chosen_target, chosen_option):
		return CHOICE_INVALID
	var batch = _draw_blank_cards(p, 1)
	if await _resolve_corruption_batch(batch) == CHOICE_INVALID or not valid.call(): return CHOICE_INVALID
	var granted_targets: Array[Player] = [chosen_target]
	var lose_lzh = func(t: Player) -> int:
		if borrowed: return 0 # UB-Q50/Q51: the borrowed gift only grants the selected phase.
		if chosen_option == 0 and t.judgment_cards.is_empty(): return 0
		if not _meiyong_target_valid(p, t, chosen_option): return 0
		if not granted_targets.has(t): granted_targets.append(t)
		return 1
	if await _check_tim_breath(p, "烂忠厚", granted_targets, lose_lzh) == CHOICE_INVALID or not valid.call(): return CHOICE_INVALID
	for gt in granted_targets.slice(1):
		if not valid.call() or not _meiyong_target_valid(p, gt, chosen_option): continue
		if chosen_option == 0:
			if await _run_meiyong_granted_nonplay(p, gt, owner, TurnManager.Phase.JUDGE) == CHOICE_INVALID: return CHOICE_INVALID
		elif chosen_option == 1:
			if await _run_meiyong_granted_nonplay(p, gt, owner, TurnManager.Phase.DRAW) == CHOICE_INVALID: return CHOICE_INVALID
		else:
			if await _run_meiyong_granted_play(p, gt, owner) == CHOICE_INVALID: return CHOICE_INVALID
	match chosen_option:
		0:
			turn_manager.granted_judge_target_idx = chosen_target.seat_index
			turn_manager.granted_judge_completed = true
			if await _run_meiyong_granted_nonplay(p, chosen_target, owner, TurnManager.Phase.JUDGE) == CHOICE_INVALID: return CHOICE_INVALID
		1:
			turn_manager.granted_draw_target_idx = chosen_target.seat_index
			turn_manager.granted_draw_completed = true
			if await _run_meiyong_granted_nonplay(p, chosen_target, owner, TurnManager.Phase.DRAW) == CHOICE_INVALID: return CHOICE_INVALID
		2:
			turn_manager.granted_play_target_idx = chosen_target.seat_index
			turn_manager.granted_play_completed = true
			if await _run_meiyong_granted_play(p, chosen_target, owner) == CHOICE_INVALID: return CHOICE_INVALID
	_public_result("%s 发动【烂忠厚】，摸1张并选定赠送%s阶段给%s" % [p.player_name, ["判定", "摸牌", "出牌"][chosen_option], chosen_target.player_name])
	_sync_all_ui()
	return 1

func _run_meiyong_granted_nonplay(source: Player, target: Player, owner: int, phase: TurnManager.Phase) -> int:
	var frame = turn_manager.begin_standalone_phase(TargetIdentity.key_for(players, unit_registry, target), phase)
	if frame.is_empty(): return CHOICE_INVALID
	var revision: int = frame.revision
	var source_general = source.general_name
	frame.allowed = func():
		return not _game_over and _meiyong_execution_owner == owner and _meiyong_execution_generation == owner \
			and _has_character_body(source) and _has_character_body(target) \
			and source.general_name == source_general \
			and turn_manager.get_context_revision() == revision
	var completed := true
	if phase == TurnManager.Phase.JUDGE:
		completed = await _run_judgment(target, true)
	else:
		completed = await _draw_phase_cards(target, false)
	if not completed or not turn_manager.complete_standalone_phase(frame):
		turn_manager.cancel_standalone_play(frame)
		return CHOICE_INVALID
	_sync_all_ui()
	return 1

func _run_meiyong_granted_play(source: Player, target: Player, owner: int) -> int:
	var frame = turn_manager.begin_standalone_play(TargetIdentity.key_for(players, unit_registry, target))
	if frame.is_empty(): return CHOICE_INVALID
	var play_revision: int = frame.revision
	var source_general = source.general_name
	frame.allowed = func():
		return not _game_over and _meiyong_execution_owner == owner and _meiyong_execution_generation == owner \
			and _has_character_body(source) and _has_character_body(target) \
			and source.general_name == source_general \
			and turn_manager.get_context_revision() == play_revision
	var answer = ChoicePromptAnswer.new()
	var result: Array = [CHOICE_INVALID]
	var finished = func(done):
		if is_same(done, frame):
			result[0] = 1
			answer.submit(1)
	var watch = func():
		if frame.completed: return
		if _game_over or _meiyong_execution_owner != owner or _meiyong_execution_generation != owner \
			or not _has_character_body(source) or not _has_character_body(target) \
			or source.general_name != source_general \
			or not is_same(turn_manager._standalone_play_frame, frame) \
			or turn_manager.get_context_revision() != frame.revision:
			answer.submit(CHOICE_INVALID)
	var tree = get_tree()
	turn_manager.standalone_play_finished.connect(finished)
	tree.process_frame.connect(watch)
	# AI与玩家0都沿真实出牌入口；先连接完成监听，空阶段也不丢答复。
	_do_play(source.seat_index)
	if not answer.settled: result[0] = await answer.answered
	turn_manager.standalone_play_finished.disconnect(finished)
	tree.process_frame.disconnect(watch)
	if result[0] != 1:
		turn_manager.cancel_standalone_play(frame)
		if _meiyong_execution_owner == owner and _meiyong_execution_generation == owner:
			_play_btn.visible = false
			_end_play_btn.visible = false
			_halt_countdown()
			_set_status_line("获赠出牌阶段已失效")
		return CHOICE_INVALID
	if _game_over or _meiyong_execution_owner != owner or _meiyong_execution_generation != owner \
		or not _has_character_body(source) or turn_manager.current_player_idx != source.seat_index \
		or turn_manager.current_phase != TurnManager.Phase.START:
		return CHOICE_INVALID
	turn_manager.granted_play_target_idx = target.seat_index
	_sync_all_ui()
	_refresh_status_line()
	return 1

func _choose_meiyong_phase_target(p: Player, allowed: Callable, remaining: float):
	_set_input_player(p)
	# 仅双钩子路径用于既有确定性测试；真实交互必须同屏选人再点阶段。
	if _meiyong_option_override.is_valid() and _meiyong_target_override.is_valid():
		var option = await _meiyong_option_override.call()
		if not allowed.call() or option == CHOICE_INVALID: return CHOICE_INVALID
		if option < 0 or option > 2: return -1
		var target = await _meiyong_target_override.call()
		if not allowed.call() or (typeof(target) == TYPE_INT and target == CHOICE_INVALID): return CHOICE_INVALID
		if target == null: return -1
		return {"option": option, "target": target}
	_meiyong_target_generation += 1
	var generation = _meiyong_target_generation
	var answer = ChoicePromptAnswer.new()
	_meiyong_target_answer = answer
	var state = {"answer": answer, "target": null, "buttons": []}
	_meiyong_combined_state = state
	_is_meiyong_targeting = true
	_cancel_target_btn.visible = true
	var overlay = Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel = PanelContainer.new()
	overlay.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	panel.offset_left = -310
	panel.offset_top = -130
	panel.offset_right = 310
	panel.offset_bottom = -30
	panel.custom_minimum_size = Vector2(620, 100)
	var box = VBoxContainer.new()
	panel.add_child(box)
	var label = Label.new()
	label.text = "【烂忠厚】先点击其他角色头像，再选择赠送阶段"
	box.add_child(label)
	var row = HBoxContainer.new()
	box.add_child(row)
	for i in 4:
		var button = Button.new()
		button.text = ["判定", "摸牌", "出牌", "取消"][i]
		button.custom_minimum_size = Vector2(140, 44)
		button.disabled = i < 3
		state.buttons.append(button)
		row.add_child(button)
		var select = func():
			if button.disabled: return
			if i == 3: answer.submit(-1)
			elif _meiyong_target_valid(p, state.target, i): answer.submit(i)
		button.pressed.connect(select)
	var valid = func():
		for i in 3:
			if is_instance_valid(state.buttons[i]):
				state.buttons[i].disabled = not _meiyong_target_valid(p, state.target, i)
		return generation == _meiyong_target_generation and _meiyong_target_answer == answer and allowed.call() \
			and (state.target == null or _meiyong_target_valid(p, state.target, 1))
	var result = await _wait_choice_prompt(overlay, answer, valid, true, remaining)
	if _meiyong_target_answer == answer:
		_meiyong_target_answer = null
		_meiyong_combined_state = {}
		_is_meiyong_targeting = false
		_cancel_target_btn.visible = false
	if result < 0: return result
	return {"option": result, "target": state.target}

# 选择目标：option 0 = 除自己外判定区有牌的角色；1/2 = 除自己外任意存活角色（下跪除外）
func _pick_meiyong_target(option: int, p: Player, allowed: Callable = Callable()):
	if _meiyong_target_override.is_valid():
		var reply = await _meiyong_target_override.call()
		return reply if not allowed.is_valid() or allowed.call() else CHOICE_INVALID
	var candidates: Array[Player] = []
	var bodies: Array[Player] = players.duplicate()
	bodies.append_array(unit_registry.turn_units())
	_meiyong_target_bodies = bodies
	for pl in _character_targets(p):
		if pl == p or not pl.is_alive() or _is_kneeling(pl):
			continue
		if option == 0 and pl.judgment_cards.is_empty():
			continue
		candidates.append(pl)
	if candidates.is_empty():
		return null
	_meiyong_target_generation += 1
	var generation = _meiyong_target_generation
	var revision = turn_manager.get_context_revision()
	var answer = ChoicePromptAnswer.new()
	_meiyong_target_answer = answer
	answer.allowed = func():
		return not _game_over and _has_character_body(p) and p.is_alive() and generation == _meiyong_target_generation \
			and _meiyong_target_answer == answer and revision == turn_manager.get_context_revision() \
			and (not allowed.is_valid() or allowed.call())
	if not answer.allowed.call():
		_meiyong_target_answer = null
		return CHOICE_INVALID
	_is_meiyong_targeting = true
	_meiyong_option = option
	_cancel_target_btn.visible = true
	_update_debug("【烂忠厚】：请点击一名角色的头像（%s）" % ("判定区有牌的角色" if option == 0 else "任意其他角色"))
	var tree = get_tree()
	var watch = func():
		if answer.allowed.is_valid() and not answer.allowed.call(): answer.submit(CHOICE_INVALID)
	var stop = func(_winner): answer.submit(CHOICE_INVALID)
	tree.process_frame.connect(watch)
	game_over.connect(stop)
	var selected: int = await answer.answered
	tree.process_frame.disconnect(watch)
	game_over.disconnect(stop)
	if _meiyong_target_answer == answer:
		_meiyong_target_answer = null
		_is_meiyong_targeting = false
		_cancel_target_btn.visible = false
	if selected == CHOICE_INVALID: return CHOICE_INVALID
	if selected < 0: return null
	if selected >= bodies.size() or not candidates.has(bodies[selected]) or not _meiyong_target_valid(p, bodies[selected], option): return CHOICE_INVALID
	return bodies[selected]

func _meiyong_target_valid(p: Player, target: Player, option: int) -> bool:
	return target != null and _has_character_body(target) and target != p and target.is_alive() and not _is_kneeling(target) \
		and _can_target_body(p, target) and _mountain_effect_reaches(_retained_effect_anchor(p), target) \
		and (option != 0 or not target.judgment_cards.is_empty())

# 烂忠厚联合界面：头像仅选人，最终阶段按钮才提交。
func _on_meiyong_target_click(target: Player):
	if not _is_meiyong_targeting: return
	if _meiyong_target_answer != null and _meiyong_target_answer.allowed.is_valid() and not _meiyong_target_answer.allowed.call():
		_meiyong_target_answer.submit(CHOICE_INVALID)
		return
	var p = players[turn_manager.current_player_idx]
	if not _meiyong_combined_state.is_empty() and _meiyong_combined_state.answer == _meiyong_target_answer:
		if not _meiyong_target_valid(p, target, 1): return
		_meiyong_combined_state.target = target
		for i in 3:
			_meiyong_combined_state.buttons[i].disabled = not _meiyong_target_valid(p, target, i)
		return
	if target == p:
		_update_debug("不能选择自己作为目标")
		return
	if not target.is_alive():
		_update_debug("目标已阵亡")
		return
	# 【下跪】：下跪状态不会成为任何效果的目标
	if _is_kneeling(target):
		_update_debug("%s 处于【下跪】状态，不能成为目标！" % target.player_name)
		return
	if _meiyong_option == 0 and target.judgment_cards.is_empty():
		_update_debug("%s 判定区没有牌，不能选择" % target.player_name)
		return
	if _meiyong_target_answer != null and _meiyong_target_valid(p, target, _meiyong_option) and _meiyong_target_bodies.has(target):
		_meiyong_target_answer.submit(_meiyong_target_bodies.find(target))

# 是否发动【烂忠厚】（玩家0弹窗）
func _show_meiyong_activate_prompt(allowed: Callable = Callable(), remaining: Array = [STEP_SECONDS]) -> int:
	var idx = await _show_choice_popup("是否发动【烂忠厚】？\n确认后选择目标和阶段，最终确认阶段时摸一张牌。", ["确认", "取消"], allowed, false, float(remaining[0]), remaining)
	if idx == CHOICE_INVALID: return CHOICE_INVALID
	return 1 if idx == 0 else 0

# 三选一（玩家0弹窗）：返回 0/1/2，-1 = 取消
func _show_meiyong_option_prompt(allowed: Callable = Callable()) -> int:
	var idx = await _show_choice_popup("选择【烂忠厚】的效果：", [
		"1.跳过判定阶段，令一名判定区有牌的角色立刻判定",
		"2.跳过摸牌阶段，令一名角色立刻摸牌",
		"3.跳过出牌阶段，令一名角色立刻出牌",
	], allowed)
	return idx



# ============================
#  【噬血之刃】拼点回血
# ============================

# 每当你造成一点伤害后，你可以与受到伤害的角色进行一次拼点，若你赢则回复 1 点体力
# 按伤害点数逐点触发（酒杀 2 点 = 拼点 2 次）；每一伤害点独立询问是否发动
# 实际受伤者可能被舍己为人改写；目标已濒死（体力≤0）不拼点；舍己为人自转移（source==victim）不拼点；铁索传导不触发
func _try_bloodthirsty(source: Player, victim: Player, amount: int) -> int:
	if source == null or victim == null or source == victim:
		return 0
	if _is_mountain_body(source) or _is_mountain_body(victim):
		return 0 # I04-Q14: do not open a choice or convert no gesture to a loss.
	if not source.is_alive() or not victim.is_alive():
		return 0
	if source.effective_weapon() != CardData.CardSubType.BLOODTHIRSTY_BLADE:
		return 0
	# 【青釭盾】：目标无视使用效果者的武器
	if victim.effective_armor() == CardData.CardSubType.QINGGANG_SHIELD:
		_update_debug("%s 的【青釭盾】无视了 %s 的【噬血之刃】！" % [victim.player_name, source.player_name])
		return 0
	var original = source.get_equipment_card("weapon")
	var revision = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	var valid = func():
		return not _game_over and revision == turn_manager.get_context_revision() \
			and generation == _dying_lifecycle_generation \
			and _has_character_body(source) and _has_character_body(victim) \
			and source.is_alive() and victim.is_alive() and original != null \
			and source.get_equipment_card("weapon") == original \
			and victim.effective_armor() != CardData.CardSubType.QINGGANG_SHIELD
	for i in amount:
		if not valid.call():
			return CHOICE_INVALID
		# 可选择是否发动（每一点伤害独立询问）
		var use = await _ask_bloodthirsty(source, victim, valid)
		if use == CHOICE_INVALID or not valid.call():
			return CHOICE_INVALID
		if use == 0:
			continue
		var r = await _do_ping_dian(source, victim, valid)
		if r == RPS_INVALID or not valid.call():
			return CHOICE_INVALID
		if r == RPS_WIN:
			source.heal(1)
			_public_result("%s 赢得拼点，回复 1 点体力（%d/%d）" % [source.player_name, source.hp, source.max_hp])
	_sync_all_ui()
	return 0

# 是否发动噬血之刃：玩家0弹窗，AI 不满血才发动
func _ask_bloodthirsty(source: Player, victim: Player, allowed: Callable = Callable()) -> int:
	if _bloodthirsty_override.is_valid():
		var reply = await _bloodthirsty_override.call()
		if typeof(reply) == TYPE_INT and reply == CHOICE_INVALID:
			return CHOICE_INVALID
		return 1 if reply else 0
	if _is_human(source):
		_set_input_player(source)
		return await _show_bloodthirsty_prompt(source, victim, allowed)
	return 1 if source.hp < source.max_hp else 0

# 玩家0的噬血之刃发动确认弹窗（锚点居中）
func _show_bloodthirsty_prompt(source: Player, victim: Player, allowed: Callable = Callable()) -> int:
	if _game_over or (allowed.is_valid() and not allowed.call()):
		return CHOICE_INVALID
	var answer = ChoicePromptAnswer.new()
	var overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.55)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 100

	var vbox = VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	overlay.add_child(vbox)

	var label = Label.new()
	label.text = "你对 %s 造成了伤害\n是否发动【噬血之刃】与之拼点？\n（若你赢则回复 1 点体力）" % victim.player_name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(1, 0.9, 0.7))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(600, 90)
	vbox.add_child(label)

	var hbox = HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 20)
	vbox.add_child(hbox)

	var use_btn = Button.new()
	use_btn.text = "拼点"
	use_btn.custom_minimum_size = Vector2(160, 44)
	hbox.add_child(use_btn)

	var skip_btn = Button.new()
	skip_btn.text = "放弃"
	skip_btn.custom_minimum_size = Vector2(160, 44)
	skip_btn.modulate = Color(0.7, 0.7, 0.7)
	hbox.add_child(skip_btn)

	use_btn.pressed.connect(func(): answer.submit(1), CONNECT_ONE_SHOT)
	skip_btn.pressed.connect(func(): answer.submit(0), CONNECT_ONE_SHOT)
	return await _wait_choice_prompt(overlay, answer, allowed, false)

# ============================
#  【灾厄剑】伤害-1 + 转移
# ============================

# 【灾厄剑】锁定被动：你造成的所有伤害-1（最低 0；减至 0 = 未造成伤害，不触发任何效果）
func _calamity_adjust(source: Player, target: Player, amount: int) -> int:
	# 【青釭盾】：成为效果目标时无视使用效果者的武器（灾厄剑的减伤不生效，全额伤害）
	if target != null and target.effective_armor() == CardData.CardSubType.QINGGANG_SHIELD:
		return amount
	if source != null and source.effective_weapon() == CardData.CardSubType.CALAMITY_SWORD and amount > 0:
		return maxi(amount - 1, 0)
	return amount

# 【灾厄剑】转移：造成一次伤害后，可将本装备移至一名其他角色的装备区
# 目标已有武器则替换（旧武器进弃牌堆）；EquipmentPool 占用永久保留（不解除）
func _try_calamity_transfer(source: Player) -> int:
	if _game_over or source == null or not source.is_alive():
		return 0
	if source.effective_weapon() != CardData.CardSubType.CALAMITY_SWORD:
		return 0
	var original_card = source.get_equipment_card("weapon")
	if original_card == null:
		return 0
	var revision = turn_manager.get_context_revision()
	var valid = func():
		return not _game_over and revision == turn_manager.get_context_revision() \
			and _has_character_body(source) and source.is_alive() \
			and source.get_equipment_card("weapon") == original_card
	var target = await _ask_calamity_target(source, valid)
	if (target is int and target == CHOICE_INVALID) or not valid.call():
		return CHOICE_INVALID
	if target == null:
		_update_debug("%s 放弃转移【灾厄剑】" % source.player_name)
		return 0
	if not target is Player or not _has_character_body(target) or target == source or not target.is_alive():
		return CHOICE_INVALID
	# 等待目标选择期间若原剑离区或同槽换牌，不得先弃掉目标原装备。
	if source.equipment.get("weapon", -1) != CardData.CardSubType.CALAMITY_SWORD \
			or source.equipment_cards.get("weapon", null) != original_card:
		return CHOICE_INVALID
	# 目标武器槽：已有武器则替换（旧武器进弃牌堆）
	if target.equipment.has("weapon"):
		var old_card = target.remove_equipment("weapon")
		if old_card != null:
			deck.discard(old_card)
	var calamity_sword = source.remove_equipment("weapon")
	if calamity_sword == null:
		return CHOICE_INVALID
	target.equip_card_to_slot("weapon", calamity_sword)
	_public_result("%s 将【灾厄剑】移至 %s 的装备区（%s 造成的伤害-1）" % [source.player_name, target.player_name, target.player_name])
	_sync_all_ui()
	return 0

# 选择灾厄剑转移目标：玩家0弹窗，AI 默认发动随机选一名其他存活角色
func _ask_calamity_target(source: Player, allowed: Callable = Callable()) -> Variant:
	if _calamity_target_override.is_valid():
		var r = await _calamity_target_override.call()
		if r is String and r == "cancel":
			return null
		return r
	if _is_human(source):
		_set_input_player(source)
		return await _show_calamity_target_picker(source, allowed)
	var alive_others: Array[Player] = []
	for p in players:
		if p != source and p.is_alive():
			alive_others.append(p)
	if alive_others.is_empty():
		return null
	return alive_others[randi() % alive_others.size()]

# 玩家0的灾厄剑转移目标弹窗（其他存活角色按钮 + 取消，锚点居中）
func _show_calamity_target_picker(source: Player, allowed: Callable = Callable()) -> Variant:
	if _game_over or (allowed.is_valid() and not allowed.call()):
		return CHOICE_INVALID
	var answer = ChoicePromptAnswer.new()
	var candidates: Array[Player] = []
	var overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.55)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 100

	var vbox = VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	overlay.add_child(vbox)

	var label = Label.new()
	label.text = "你造成了伤害！\n是否将【灾厄剑】移至一名其他角色的装备区？"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(1, 0.9, 0.7))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(600, 80)
	vbox.add_child(label)

	var hbox = HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 20)
	vbox.add_child(hbox)

	for p in players:
		if p == source or not p.is_alive():
			continue
		var btn = Button.new()
		btn.text = p.player_name
		btn.custom_minimum_size = Vector2(140, 44)
		var index = candidates.size()
		candidates.append(p)
		btn.pressed.connect(func(): answer.submit(index), CONNECT_ONE_SHOT)
		hbox.add_child(btn)

	var cancel_btn = Button.new()
	cancel_btn.text = "取消"
	cancel_btn.custom_minimum_size = Vector2(140, 44)
	cancel_btn.modulate = Color(0.7, 0.7, 0.7)
	cancel_btn.pressed.connect(func():
		answer.submit(-1)
	, CONNECT_ONE_SHOT)
	vbox.add_child(cancel_btn)

	var result = await _wait_choice_prompt(overlay, answer, allowed, false)
	if result == CHOICE_INVALID:
		return CHOICE_INVALID
	return candidates[result] if result >= 0 and result < candidates.size() else null

func _emit_calamity_target(overlay: ColorRect, target: Player):
	overlay.queue_free()
	_calamity_target_result.emit(target)

# ============================
#  【灾厄袍】受伤后转移
# ============================

# 灾厄袍：当你受到一次伤害后，可将本装备移至一名其他角色的装备区
# 目标已有防具则替换（旧防具进弃牌堆）；EquipmentPool 占用永久保留（不解除）
func _try_calamity_robe_transfer(victim: Player) -> int:
	if victim == null or not victim.is_alive():
		return 0
	if victim.effective_armor() != CardData.CardSubType.CALAMITY_ROBE:
		return 0
	var original_card = victim.get_equipment_card("armor")
	if original_card == null:
		return 0
	var revision = turn_manager.get_context_revision()
	var allowed = func():
		return not _game_over and revision == turn_manager.get_context_revision() \
			and _has_character_body(victim) and victim.is_alive() \
			and victim.effective_armor() == CardData.CardSubType.CALAMITY_ROBE \
			and victim.get_equipment_card("armor") == original_card
	var target = await _ask_calamity_robe_target(victim, allowed)
	if target is int or not allowed.call():
		return CHOICE_INVALID
	if target == null:
		_update_debug("%s 放弃转移【灾厄袍】" % victim.player_name)
		return 0
	if not target is Player or not _has_character_body(target) or target == victim or not target.is_alive():
		return CHOICE_INVALID
	# 目标防具槽：已有防具则替换（旧防具进弃牌堆）
	if target.equipment.has("armor"):
		var old_card = target.remove_equipment("armor")
		if old_card != null:
			deck.discard(old_card)
	var calamity_robe = victim.remove_equipment("armor")
	if calamity_robe == null:
		return CHOICE_INVALID
	target.equip_card_to_slot("armor", calamity_robe)
	_public_result("%s 将【灾厄袍】移至 %s 的装备区（%s 受到的火焰伤害+1）" % [victim.player_name, target.player_name, target.player_name])
	_sync_all_ui()
	return 0

# 选择灾厄袍转移目标：玩家0弹窗，AI 默认发动随机选一名其他存活角色
func _ask_calamity_robe_target(victim: Player, allowed: Callable = Callable()) -> Variant:
	if _calamity_robe_target_override.is_valid():
		var r = _calamity_robe_target_override.call()
		if r is String and r == "cancel":
			return null
		return r
	if _is_human(victim):
		_set_input_player(victim)
		return await _show_calamity_robe_target_picker(victim, allowed)
	var alive_others: Array[Player] = []
	for p in players:
		if p != victim and p.is_alive():
			alive_others.append(p)
	if alive_others.is_empty():
		return null
	return alive_others[randi() % alive_others.size()]

# 玩家0的灾厄袍转移目标弹窗（其他存活角色按钮 + 取消，锚点居中）
func _show_calamity_robe_target_picker(victim: Player, allowed: Callable = Callable()) -> Variant:
	var answer = ChoicePromptAnswer.new()
	var candidates: Array[Player] = []
	var overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.55)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 100

	var vbox = VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	overlay.add_child(vbox)

	var label = Label.new()
	label.text = "你受到了伤害！\n是否将【灾厄袍】移至一名其他角色的装备区？"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(1, 0.9, 0.7))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(600, 80)
	vbox.add_child(label)

	var hbox = HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 20)
	vbox.add_child(hbox)

	for p in players:
		if p == victim or not p.is_alive():
			continue
		var btn = Button.new()
		var index = candidates.size()
		candidates.append(p)
		btn.text = p.player_name
		btn.custom_minimum_size = Vector2(140, 44)
		btn.pressed.connect(func(): answer.submit(index), CONNECT_ONE_SHOT)
		hbox.add_child(btn)

	var cancel_btn = Button.new()
	cancel_btn.text = "取消"
	cancel_btn.custom_minimum_size = Vector2(140, 44)
	cancel_btn.modulate = Color(0.7, 0.7, 0.7)
	cancel_btn.pressed.connect(func(): answer.submit(-1), CONNECT_ONE_SHOT)
	vbox.add_child(cancel_btn)

	var result = await _wait_choice_prompt(overlay, answer, allowed, false)
	if result == CHOICE_INVALID:
		return CHOICE_INVALID
	if result < 0:
		return null
	return candidates[result] if result < candidates.size() else CHOICE_INVALID

func _emit_calamity_robe_target(overlay: ColorRect, target: Player):
	overlay.queue_free()
	_calamity_robe_target_result.emit(target)

# ============================
#  【劣马】转移（灾厄剑/灾厄袍式）
# ============================

# -1劣马：你受到伤害后，可移动一匹 -1劣马至一名其他角色的装备区（灾厄袍式时机；甩掉让自己更容易被打的劣马）
func _try_minus_mule_transfer(source: Player) -> int:
	return await _try_mule_transfer(source, CardData.CardSubType.MULE_MINUS, true)

# +1劣马：与 -1 劣马一致，受到伤害后可转移。
func _try_plus_mule_transfer(source: Player) -> int:
	return await _try_mule_transfer(source, CardData.CardSubType.MULE_PLUS, false)

# 劣马转移核心：空槽直接装；满槽由转移者必须选择被顶掉的马。
func _try_mule_transfer(p: Player, mule_sub: CardData.CardSubType, is_minus: bool) -> int:
	if _game_over or p == null or not p.is_alive() or p.philipp_sealed:
		return 0
	var source_slot := ""
	var original_card: CardBase = null
	for s in Player.MOUNT_SLOTS:
		if p.equipment.get(s, -1) == mule_sub:
			source_slot = s
			original_card = p.get_equipment_card(s)
			break
	if original_card == null:
		return 0
	var revision = turn_manager.get_context_revision()
	var allowed = func():
		return not _game_over and revision == turn_manager.get_context_revision() \
			and _has_character_body(p) and p.is_alive() and p.equipment.get(source_slot, -1) == mule_sub \
			and p.get_equipment_card(source_slot) == original_card
	var target = await _ask_mule_target(p, is_minus, allowed)
	if target is int or not allowed.call():
		return CHOICE_INVALID
	if target == null:
		return 0
	if not target is Player or not _has_character_body(target) or target == p or not target.is_alive():
		return CHOICE_INVALID
	var replace_slot := ""
	if target.mount_count() == Player.MOUNT_SLOTS.size():
		# I05-D-Q13: forced minus-mule reception/replacement cannot be prevented
		# by Wrestle. Keep the transferor's mandatory selection; no loss reaction.
		var originals: Dictionary = {}
		for slot in Player.MOUNT_SLOTS:
			originals[slot] = _equipment_resource_for_pick(target, slot)
		var replacement_valid = func():
			return allowed.call() and _has_character_body(target) and target.is_alive() \
				and target.mount_count() == Player.MOUNT_SLOTS.size() \
				and Player.MOUNT_SLOTS.all(func(slot): return originals[slot] != null and _equipment_resource_for_pick(target, slot) == originals[slot])
		# 最新Q1：选择权属于转移者；AI沿用第一槽策略，非固定规则。
		_set_input_player(p)
		replace_slot = await _show_mule_replace_picker(target, replacement_valid) if _is_human(p) else target.get_mount_slots()[0]
		if not replacement_valid.call() or not originals.has(replace_slot):
			return CHOICE_INVALID
	var mule_card = p.remove_equipment(source_slot)
	if mule_card == null:
		return CHOICE_INVALID
	# 目标放入坐骑槽
	if not _place_mount_for(target, mule_card, replace_slot):
		# 落位失败时原槽仍为空；恢复同一对象而非另造一匹劣马。
		p.equip_card_to_slot(source_slot, mule_card)
		return CHOICE_INVALID
	var mule_name = "-1劣马" if is_minus else "+1劣马"
	_public_result("%s 将一匹【%s】移至 %s 的装备区" % [p.player_name, mule_name, target.player_name])
	_sync_all_ui()
	return 0

# 选择劣马转移目标：玩家0弹窗，AI 默认发动随机选一名其他存活角色
func _ask_mule_target(p: Player, is_minus: bool, allowed: Callable = Callable()) -> Variant:
	var override_var = _minus_mule_target_override if is_minus else _plus_mule_target_override
	if override_var.is_valid():
		var r = override_var.call()
		if r is String and r == "cancel":
			return null
		return r
	if _is_human(p):
		_set_input_player(p)
		return await _show_mule_target_picker(p, is_minus, allowed)
	var alive_others: Array[Player] = []
	for pl in players:
		if pl != p and pl.is_alive():
			alive_others.append(pl)
	if alive_others.is_empty():
		return null
	return alive_others[randi() % alive_others.size()]

# 玩家0的劣马转移目标弹窗（其他存活角色按钮 + 取消，锚点居中）
func _show_mule_target_picker(p: Player, is_minus: bool, allowed: Callable = Callable()) -> Variant:
	var answer = ChoicePromptAnswer.new()
	var candidates: Array[Player] = []
	var mule_name = "-1劣马" if is_minus else "+1劣马"
	var overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.55)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 100

	var vbox = VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	overlay.add_child(vbox)

	var label = Label.new()
	label.text = "是否将一匹【%s】移至一名其他角色的装备区？" % mule_name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(1, 0.9, 0.7))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(600, 80)
	vbox.add_child(label)

	var hbox = HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 20)
	vbox.add_child(hbox)

	for pl in players:
		if pl == p or not pl.is_alive():
			continue
		var btn = Button.new()
		var index = candidates.size()
		candidates.append(pl)
		btn.text = pl.player_name
		btn.custom_minimum_size = Vector2(140, 44)
		btn.pressed.connect(func(): answer.submit(index), CONNECT_ONE_SHOT)
		hbox.add_child(btn)

	var cancel_btn = Button.new()
	cancel_btn.text = "取消"
	cancel_btn.custom_minimum_size = Vector2(140, 44)
	cancel_btn.modulate = Color(0.7, 0.7, 0.7)
	cancel_btn.pressed.connect(func(): answer.submit(-1), CONNECT_ONE_SHOT)
	vbox.add_child(cancel_btn)

	var result = await _wait_choice_prompt(overlay, answer, allowed, false)
	if result == CHOICE_INVALID:
		return CHOICE_INVALID
	if result < 0:
		return null
	return candidates[result] if result < candidates.size() else CHOICE_INVALID

func _emit_minus_mule_target(overlay: ColorRect, target: Player):
	overlay.queue_free()
	_minus_mule_target_result.emit(target)

func _emit_plus_mule_target(overlay: ColorRect, target: Player):
	overlay.queue_free()
	_plus_mule_target_result.emit(target)

# 满四槽时由转移者强制选择：无倒计时、无取消，不发明超时默认。
func _show_mule_replace_picker(target: Player, allowed: Callable) -> String:
	if not allowed.call():
		return ""
	var answer = ChoicePromptAnswer.new()
	var slots = target.get_mount_slots()
	var overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.55)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 100
	var vbox = VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	overlay.add_child(vbox)
	var label = Label.new()
	label.text = "转移劣马：%s 的坐骑槽已满，请选择顶掉其哪匹坐骑（必须选择）" % target.player_name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 22)
	vbox.add_child(label)
	for index in slots.size():
		var slot = slots[index]
		var button = Button.new()
		button.text = "%s：%s" % [Player.EQUIP_SLOT_NAMES[slot], CardData.get_type_name(target.equipment[slot])]
		button.custom_minimum_size = Vector2(220, 44)
		button.pressed.connect(func(): answer.submit(index), CONNECT_ONE_SHOT)
		vbox.add_child(button)
	var selected = await _wait_choice_prompt(overlay, answer, allowed, false)
	return slots[selected] if selected >= 0 and selected < slots.size() and allowed.call() else ""

# 放入空槽或已由转移者选定的原槽；不在资源层自行决定顶掉哪匹。
func _place_mount_for(target: Player, card: CardBase, replace_slot: String = "") -> bool:
	if target.equip_mount_card(card):
		return true
	if not Player.MOUNT_SLOTS.has(replace_slot) or not target.equipment.has(replace_slot):
		return false
	var result = target.replace_mount_card_result(replace_slot, card)
	if result.success and result.replaced_card != null:
		deck.discard(result.replaced_card)
	return result.success

# ============================
#  【摄魂刀】激活 + 拼点翻面
# ============================

# 激活计数：对同一名玩家连续且累计造成伤害（换目标则重新计数；已激活不再计）
func _update_soul_blade_count(source: Player, victim: Player, amount: int):
	if source == null or victim == null or amount <= 0:
		return
	if _is_mountain_body(victim):
		return # I04-Q15: neither accumulate nor interrupt the previous player.
	if source.effective_weapon() != CardData.CardSubType.SOUL_BLADE:
		return
	if source.soul_blade_activated:
		return
	if source.soul_blade_track_target != victim:
		# 换了目标：连续计数中断，重新累计
		source.soul_blade_track_target = victim
		source.soul_blade_track_count = 0
	source.soul_blade_track_count += amount
	if source.soul_blade_track_count >= 3:
		source.soul_blade_activated = true
		_update_debug("【摄魂刀】激活！%s 对 %s 连续累计造成 3 点伤害" % [source.player_name, victim.player_name])

# 使用杀对目标造成伤害后：与目标进行两次拼点（平局继续模式）
# 全赢 → 直接翻面；赢一输一 → 可弃 2 张手牌翻面；全输 → 可弃 4 张手牌翻面
func _try_soul_blade(source: Player, victim: Player) -> int:
	if source == null or victim == null or source == victim:
		return 0
	if _is_mountain_body(source) or _is_mountain_body(victim):
		return 0 # I04-Q14: ordinary mountains never participate in RPS.
	if not source.is_alive() or not victim.is_alive():
		return 0
	if source.effective_weapon() != CardData.CardSubType.SOUL_BLADE:
		return 0
	# 【青釭盾】：目标无视使用效果者的武器
	if victim.effective_armor() == CardData.CardSubType.QINGGANG_SHIELD:
		_update_debug("%s 的【青釭盾】无视了 %s 的【摄魂刀】！" % [victim.player_name, source.player_name])
		return 0
	if not source.soul_blade_activated:
		return 0
	var original = source.get_equipment_card("weapon")
	var revision = turn_manager.get_context_revision()
	var valid = func():
		return not _game_over and revision == turn_manager.get_context_revision() \
			and _has_character_body(source) and _has_character_body(victim) and original != null \
			and source.is_alive() and victim.is_alive() \
			and source.get_equipment_card("weapon") == original \
			and source.effective_weapon() == CardData.CardSubType.SOUL_BLADE \
			and source.soul_blade_activated and victim.effective_armor() != CardData.CardSubType.QINGGANG_SHIELD

	# 是否发动拼点（玩家0弹窗 / AI 默认发动）
	if _is_human(source):
		_set_input_player(source)
		var activate = await _ask_soul_blade_activate(victim.player_name, valid)
		if activate == CHOICE_INVALID or not valid.call():
			return CHOICE_INVALID
		if activate == 0:
			return 0

	# 进行两次拼点（每次平局继续直到分出胜负）
	var r1 = await _do_ping_dian(source, victim, valid)
	if r1 == RPS_INVALID or not valid.call():
		return CHOICE_INVALID
	var r2 = await _do_ping_dian(source, victim, valid)
	if r2 == RPS_INVALID or not valid.call():
		return CHOICE_INVALID
	var wins = 0
	if r1 == RPS_WIN:
		wins += 1
	if r2 == RPS_WIN:
		wins += 1

	if wins == 2:
		_public_result("%s 拼点全赢！" % source.player_name)
		_flip_character(victim)
		return 0

	# 赢一输一弃 2 张；全输弃 4 张（可选；手牌不足无法发动）
	var need = 2 if wins == 1 else 4
	if source.hand_size() < need:
		_update_debug("%s 手牌不足 %d 张，无法弃牌令 %s 翻面" % [source.player_name, need, victim.player_name])
		return 0
	if _is_human(source):
		_set_input_player(source)
		var discard_reply = await _ask_soul_blade_discard(victim.player_name, need, valid)
		if discard_reply == CHOICE_INVALID or not valid.call():
			return CHOICE_INVALID
		if discard_reply == 0:
			return 0
	var payment = await _select_hand_discard_result(source, need, false, valid)
	if payment != HandDiscardOutcome.PAID:
		if payment in [HandDiscardOutcome.ACTION_INVALIDATED, HandDiscardOutcome.GAME_ENDED, HandDiscardOutcome.STALE_SELECTION, HandDiscardOutcome.REACTION_INVALIDATED] or not valid.call():
			return CHOICE_INVALID
		return 0
	_public_result("%s 弃置 %d 张手牌，令 %s 武将牌翻面" % [source.player_name, need, victim.player_name])
	_sync_all_ui()
	_flip_character(victim)
	return 0

# 翻面 = 状态切换：正面↔反面；反面角色下个回合开始前自动翻回并跳过回合
func _flip_character(p: Player):
	p.facedown = not p.facedown
	if p.facedown:
		_public_result("%s 武将牌翻面（反面）：其下个回合将被跳过" % p.player_name)
	else:
		_public_result("%s 武将牌翻回正面" % p.player_name)
	_sync_all_ui()

# 玩家0是否发动摄魂刀拼点
func _ask_soul_blade_activate(victim_name: String, allowed: Callable = Callable()) -> int:
	if _soul_blade_activate_override.is_valid():
		var reply = await _soul_blade_activate_override.call()
		if typeof(reply) == TYPE_INT and reply == CHOICE_INVALID:
			return CHOICE_INVALID
		return 1 if reply else 0
	return await _show_soul_blade_activate_prompt(victim_name, allowed)

func _show_soul_blade_activate_prompt(victim_name: String, allowed: Callable = Callable()) -> int:
	if _game_over or (allowed.is_valid() and not allowed.call()):
		return CHOICE_INVALID
	var answer = ChoicePromptAnswer.new()
	var overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.55)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 100

	var vbox = VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	overlay.add_child(vbox)

	var label = Label.new()
	label.text = "【摄魂刀】已激活！\n是否与 %s 进行两次拼点？（全赢直接令其翻面，否则可弃手牌令其翻面）" % victim_name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(1, 0.9, 0.7))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(640, 90)
	vbox.add_child(label)

	var hbox = HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 20)
	vbox.add_child(hbox)

	var use_btn = Button.new()
	use_btn.text = "拼点"
	use_btn.custom_minimum_size = Vector2(160, 44)
	hbox.add_child(use_btn)

	var skip_btn = Button.new()
	skip_btn.text = "放弃"
	skip_btn.custom_minimum_size = Vector2(160, 44)
	skip_btn.modulate = Color(0.7, 0.7, 0.7)
	hbox.add_child(skip_btn)

	use_btn.pressed.connect(func(): answer.submit(1), CONNECT_ONE_SHOT)
	skip_btn.pressed.connect(func(): answer.submit(0), CONNECT_ONE_SHOT)
	return await _wait_choice_prompt(overlay, answer, allowed, false)

# 玩家0是否弃 need 张手牌令目标翻面
func _ask_soul_blade_discard(victim_name: String, need: int, allowed: Callable = Callable()) -> int:
	if _soul_blade_discard_override.is_valid():
		var reply = await _soul_blade_discard_override.call()
		if typeof(reply) == TYPE_INT and reply == CHOICE_INVALID:
			return CHOICE_INVALID
		return 1 if reply else 0
	return await _show_soul_blade_discard_prompt(victim_name, need, allowed)

func _show_soul_blade_discard_prompt(victim_name: String, need: int, allowed: Callable = Callable()) -> int:
	if _game_over or (allowed.is_valid() and not allowed.call()):
		return CHOICE_INVALID
	var answer = ChoicePromptAnswer.new()
	var overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.55)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 100

	var vbox = VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	overlay.add_child(vbox)

	var label = Label.new()
	label.text = "拼点未全赢\n是否弃置 %d 张手牌，令 %s 武将牌翻面？" % [need, victim_name]
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(1, 0.9, 0.7))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(600, 80)
	vbox.add_child(label)

	var hbox = HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 20)
	vbox.add_child(hbox)

	var use_btn = Button.new()
	use_btn.text = "弃 %d 张" % need
	use_btn.custom_minimum_size = Vector2(160, 44)
	hbox.add_child(use_btn)

	var skip_btn = Button.new()
	skip_btn.text = "放弃"
	skip_btn.custom_minimum_size = Vector2(160, 44)
	skip_btn.modulate = Color(0.7, 0.7, 0.7)
	hbox.add_child(skip_btn)

	use_btn.pressed.connect(func(): answer.submit(1), CONNECT_ONE_SHOT)
	skip_btn.pressed.connect(func(): answer.submit(0), CONNECT_ONE_SHOT)
	return await _wait_choice_prompt(overlay, answer, allowed, false)

# 询问所有存活角色是否打出【舍己为人】代替 target 承受即将到来的伤害
# 返回打出者（null = 无人打出）
# 规则：受伤者本人不能使用；AI 暂不主动打出（与无懈一致）；玩家0有手牌时弹窗询问
func _maybe_sacrifice(_source: Player, target: Player, amount: int, _element: EffectChain.DamageType, allowed: Callable = Callable()) -> Player:
	var reply = await _maybe_sacrifice_result(_source, target, amount, _element, allowed)
	# 兼容支付报告没有实际转移伤害，不发布虚假完成。
	_abandon_card_actions([reply.get("card_action")])
	return null if reply.invalidated else reply.player

# 生产伤害链必须区分无人舍己与旧窗口失效，不能仅用null猜测。
func _maybe_sacrifice_result(_source: Player, target: Player, amount: int, _element: EffectChain.DamageType,
		allowed: Callable = Callable(), allow_dying_target: bool = false, prior_sacrifice: CardActionEvent = null) -> Dictionary:
	# Q43 supersedes Q16: terrain cannot be protected by Sacrifice, regardless
	# of region, card/virtual-card payment, damage channel or willing responder.
	if _is_mountain_body(target): return {"invalidated": false, "player": null}
	var revision = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	var valid = func():
		return not _game_over and revision == turn_manager.get_context_revision() \
			and generation == _dying_lifecycle_generation \
			and _has_character_body(target) and (target.is_alive() or (allow_dying_target and target.is_dying())) \
			and (not allowed.is_valid() or allowed.call())
	var excluded: Array = []
	if _peter_exclude_owner_allowed(_source):
		var candidates: Array[Player] = []
		for body in _character_order_from(target):
			if body != _source and body != target and _peter_selection_allowed(_source,body): candidates.append(body)
		var choice = await _choose_peter_exclusions(_source,candidates,"【关你屁事】禁止第三方舍己","sacrifice",valid)
		if choice.invalidated or not valid.call(): return {"invalidated":true,"player":null}
		excluded = choice.selected
		if not excluded.is_empty():
			_history_event("skill","%s 发动【关你屁事】：禁止所选角色参与此次舍己响应" % _source.player_name,_source,excluded)
	var review_prior: CardActionEvent = prior_sacrifice if prior_sacrifice != null else _last_completed_sacrifice
	# Q48: target is skipped below, so this starts at its actual downstream
	# character (including attached turn units), never fixed seat A or source.
	for p in _character_order_from(target):
		if not valid.call():
			return {"invalidated": true, "player": null}
		if p == target or not p.is_alive() or p.philipp_sealed or excluded.has(p):
			continue
		# 【下跪】：无法使用或打出任何牌 → 不能打出舍己为人
		if _is_kneeling(p):
			continue
		# Eligibility and spatial reach must survive every asynchronous choice.
		# Keep survival/payment checks separate: Q49 permits a fully paid
		# virtual Sacrifice to survive final death, not a dead actor to respond.
		var paid_response: Array[bool] = [false]
		var responder_valid = func(): return valid.call() and not excluded.has(p) and _has_character_body(p) \
			and _mountain_effect_reaches(_retained_effect_anchor(p),target) \
			and (_can_target_body(p,target) or (paid_response[0] and p.is_dead() \
				and fire_dragon_state.is_revealed_to(unit_registry.id_for(target),p)))
		if not responder_valid.call(): continue
		if review_prior != null and not review_prior.is_virtual and p.has_steve_learning():
			var reviewed = await _maybe_steve_review_sacrifice(p, target, review_prior, responder_valid)
			if not reviewed.is_empty():
				if bool(reviewed.get("invalidated", false)): return reviewed
				if valid.call(): _restore_input_owner()
				return reviewed
			if not valid.call():
				return {"invalidated": true, "player": null}
			if not responder_valid.call(): continue

		var snapshot = HandSelection.new(p)
		var play = "skip"
		if _sacrifice_actor_override.is_valid():
			play = "card" if await _sacrifice_actor_override.call(p, target, amount) else "skip"
		elif _is_human(p):
			_set_input_player(p)
			play = await _show_sacrifice_prompt(target, amount, responder_valid, p)
		else:
			var options: Array = [CardData.CardSubType.SACRIFICE] if HandPayment.has_card(p, CardData.CardSubType.SACRIFICE) else []
			if await _choose_ai_response(p, "sacrifice", options, {"target": target.seat_index, "amount": amount}) == CardData.CardSubType.SACRIFICE:
				play = "card"

		if play == "invalidated" or not responder_valid.call():
			return {"invalidated": true, "player": null}
		if play != "skip":
			if not p.is_alive() or _is_kneeling(p) or p.hand != snapshot.hand or p.determined_cards != snapshot.determined:
				continue
			# 【是~啊~】（安普提·斯丢皮得）：确认使用舍己为人后询问是否发动（发动流失体力不消耗手牌；无手牌时取消 = 视为没有打出）
			var yes_ah = play
			if yes_ah == "card":
				yes_ah = await _ask_yes_ah(p, "舍己为人", HandPayment.has_card(p, CardData.CardSubType.SACRIFICE), true, responder_valid)
			if yes_ah == "invalidated" or not responder_valid.call():
				return {"invalidated": true, "player": null}
			if not p.is_alive() or _is_kneeling(p) or p.hand != snapshot.hand or p.determined_cards != snapshot.determined:
				continue
			if yes_ah == "cancel":
				_update_debug("%s 取消了打出【舍己为人】" % p.player_name)
				_sync_all_ui()
				continue
			var action_card: CardBase
			var virtual_paid := false
			if yes_ah == "skill":
				var paid = await _pay_yes_ah_cost_result(p, true)
				if paid == 1: paid_response[0] = true
				if paid == CHOICE_INVALID or not responder_valid.call():
					return {"invalidated": true, "player": null}
				if paid == 0:
					_sync_all_ui()
					continue
				virtual_paid = true
				action_card = CardBase.create(CardData.CardSubType.SACRIFICE)
			else:
				var used_card = HandPayment.take_card(p, CardData.CardSubType.SACRIFICE)
				if used_card == null:
					continue
				deck.discard(used_card)
				action_card = used_card
				paid_response[0] = true
			if not responder_valid.call() or (not p.is_alive() and not (virtual_paid and p.is_dead())):
				return {"invalidated": true, "player": null} # 已支付的费用不回滚。
			var action = _record_card_action(p, action_card, CardActionEvent.Kind.USE, yes_ah != "skill", yes_ah == "skill")
			# Commit the paid event before any UI fallback can start awakening.
			if await _before_heinrich_card_effect(action, action.sub_type) == CHOICE_INVALID \
					or await _await_hand_awakening(p) == CHOICE_INVALID:
				return {"invalidated": true, "player": null, "card_action": action}
			_sync_all_ui()
			if not responder_valid.call():
				return {"invalidated": true, "player": null, "card_action": action}
			_restore_input_owner()
			return {"invalidated": false, "player": p, "card_action": action}
	# Empty-hand humans skip without a prompt cleanup to restore input.
	if valid.call(): _restore_input_owner()
	return {"invalidated": false, "player": null}

func _maybe_steve_review_sacrifice(p: Player, target: Player, prior: CardActionEvent, responder_valid: Callable) -> Dictionary:
	if _steve_review_in_progress or prior.is_virtual: return {}
	var ledger = turn_manager.rounds
	if ledger == null or ledger.round_id <= 0: return {}
	var round_id = ledger.round_id
	var generation = _dying_lifecycle_generation
	var reset = p.general_reset_revision
	var card = prior.card
	var valid = func():
		return responder_valid.call() and ledger == turn_manager.rounds and round_id == ledger.round_id \
			and p.is_alive() and p.general_reset_revision == reset and not _is_kneeling(p) and not p.philipp_sealed \
			and _steve_review_is_outside_turn(p) and p.has_steve_learning() and _skill_active_for_turn(p, "复习") \
			and p.steve_review_round != round_id and deck.discard_top() == card
	if not valid.call(): return {}
	var previous_input = _input_seat
	var answer := -1
	if _steve_review_override.is_valid():
		answer = await _steve_review_override.call(p, card, valid)
	elif _is_human(p):
		_set_input_player(p)
		answer = await _show_choice_popup("【复习】是否对 %s 使用弃牌堆顶的【舍己为人】？" % target.player_name, ["复习并使用"], valid)
	else:
		var t_key = ActorIdentity.key_for(players, unit_registry, target)
		answer = 0 if SteveUbPolicy.should_review_card(_ai_observation(p), card.sub_type, int(t_key) if typeof(t_key) == TYPE_INT else -1, -1, false) else -1
	if not _game_over and generation == _dying_lifecycle_generation:
		_input_seat = previous_input
	if answer != 0 or not valid.call(): return {}
	return await _run_confirmed_steve_review(_pay_steve_review_sacrifice.bind(p, target, card, round_id, valid, responder_valid))

func _pay_steve_review_sacrifice(p: Player, _target: Player, card: CardBase, round_id: int, valid: Callable, responder_valid: Callable) -> Dictionary:
	if await _check_christine_ei(p, "复习") != 0 or not valid.call(): return {}
	if await _check_tim_breath(p, "复习") == CHOICE_INVALID or not valid.call(): return {}
	if deck.take_discard_top(card) == null: return {}
	p.steve_review_round = round_id
	deck.discard(card)
	_history_event("skill", "%s 发动【复习】" % p.player_name, p)
	var action = _record_card_action(p, card, CardActionEvent.Kind.USE, false, false)
	if await _before_heinrich_card_effect(action, action.sub_type) == CHOICE_INVALID \
			or await _await_hand_awakening(p) == CHOICE_INVALID:
		return {"invalidated": true, "player": null, "card_action": action}
	_sync_all_ui()
	if not responder_valid.call() or not p.is_alive():
		return {"invalidated": true, "player": null, "card_action": action}
	return {"invalidated": false, "player": p, "card_action": action}

# 玩家0的【舍己为人】响应弹窗（锚点居中）：返回 "card"（打出，消耗手牌）/ "skill"（发动【是~啊~】打出，无手牌时）/ "skip"（放弃）
func _show_sacrifice_prompt(target: Player, amount: int, allowed: Callable = Callable(), responder: Player = null) -> String:
	# The controller owns the input, but the response uses the actual body's
	# hand/skill. An empty dragon must not offer its controller's cards.
	var p = responder if responder != null else _local_player()
	var has_hand = HandPayment.has_card(p, CardData.CardSubType.SACRIFICE)
	var is_yes_ah = _can_use_yes_ah(p)
	# 测试钩子只决定意愿；无匹配牌时仅安普提可通过【是~啊~】打出。
	if _sacrifice_override.is_valid():
		if not _sacrifice_override.call():
			return "skip"
		return "card" if has_hand else ("skill" if is_yes_ah else "skip")

	if not has_hand and not is_yes_ah:
		return "skip"

	var overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.55)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 100

	var vbox = VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	overlay.add_child(vbox)

	var label = Label.new()
	label.text = "%s 将要受到 %d 点伤害\n是否打出【舍己为人】代替其承受？" % [target.player_name, amount]
	if not has_hand:
		label.text += "\n（无可用的舍己或任意牌，可发动【是~啊~】流失 1 点体力视为打出）"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(1, 0.9, 0.7))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(600, 80)
	vbox.add_child(label)

	var hbox = HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 20)
	vbox.add_child(hbox)

	var sacrifice_btn = Button.new()
	sacrifice_btn.text = "打出【舍己为人】" if has_hand else "发动【是~啊~】打出"
	sacrifice_btn.custom_minimum_size = Vector2(180, 44)
	hbox.add_child(sacrifice_btn)

	var skip_btn = Button.new()
	skip_btn.text = "放弃" if has_hand else "取消"
	skip_btn.custom_minimum_size = Vector2(180, 44)
	skip_btn.modulate = Color(0.7, 0.7, 0.7)
	hbox.add_child(skip_btn)

	var answer = ChoicePromptAnswer.new()
	sacrifice_btn.pressed.connect(answer.submit.bind(1))
	skip_btn.pressed.connect(answer.submit.bind(0))
	var result = await _wait_choice_prompt(overlay, answer, allowed)
	if result == CHOICE_INVALID:
		return "invalidated"
	return ("card" if has_hand else "skill") if result == 1 else "skip"

# ============================
#  濒死结算
# ============================

# 【治疗权杖】：每个回合内（含其他玩家的回合），装备者使用的第一张桃额外回复 1 点体力
# 计数按玩家存（heal_staff_peach_used），回合开始时统一重置；出牌阶段用桃与濒死自救共用
func _heal_with_staff(p: Player, recipient: Player = null) -> int:
	if recipient == null:
		recipient = p
	var amount = 1
	if p.effective_weapon() == CardData.CardSubType.HEAL_STAFF and not p.heal_staff_peach_used \
			and recipient.effective_armor() != CardData.CardSubType.QINGGANG_SHIELD:
		amount = 2
		_public_result("%s 发动【治疗权杖】：本回合第一张【桃】额外回复 1 点体力" % p.player_name)
	# 记录出桃者的首次使用；中途装备或解除目标青釭盾不能补触发。
	p.heal_staff_peach_used = true
	recipient.heal(amount)
	return amount

# 统一濒死入口：所有伤害/流失来源都先完成救援，再开放死亡前规则。
# 同一窗口的重入直接返回，不能等待自身；这不是重复请求的完成等待接口。
# before_death 的上下文为 DyingContext，原效果链在 context.effect_chain。
func _nathaniel_unique_lowest(p: Player) -> bool:
	for other in _character_targets(p):
		if other != p and not other.is_dead() and not other.unit_disappeared and other.hp <= p.hp:
			return false
	return true

func _run_nathaniel_start(p: Player, allowed: Callable) -> int:
	p.nathaniel_extra_draw = false
	if not p.is_alive():
		return 0
	var had_yingzi_before := p.has_nathaniel_yingzi() and _skill_active_for_turn(p, "英姿")
	var reached_awakening := false
	if p.has_nathaniel_diet() and _skill_active_for_turn(p, "减肥"):
		var diet_res = await _run_steve_borrowed_effect(p, "减肥", func():
			if _nathaniel_unique_lowest(p):
				_lose_non_cost_hp(p, 1)
				_public_result("%s 发动【减肥】" % p.player_name)
				if await _learn_steve_skill(p, "减肥") == CHOICE_INVALID or not allowed.call():
					return CHOICE_INVALID
				if p.is_dying():
					var rescue = await _resolve_dying(p, null, "nathaniel_diet")
					return CHOICE_INVALID if rescue == CHOICE_INVALID or not allowed.call() else 1
				if p.hp == 2 and p.has_nathaniel_diet_success():
					reached_awakening = true
					# The threshold is reached before Diet's Breath can heal its owner.
					if await _resolve_nathaniel_form(p) == CHOICE_INVALID or not allowed.call(): return CHOICE_INVALID
					if p.is_dead(): return 1
				if await _check_tim_breath(p, "减肥") == CHOICE_INVALID or not allowed.call(): return CHOICE_INVALID
				if reached_awakening: return 1
			# NA-Q8: a form gained at this START cannot choose Yingzi until the next normal START.
			return await _resolve_nathaniel_form(p)
		)
		if diet_res == CHOICE_INVALID or not allowed.call():
			return CHOICE_INVALID
		if diet_res == 1 or p.is_dead():
			return 0
	if had_yingzi_before and p.has_nathaniel_yingzi() and _skill_active_for_turn(p, "英姿") and not reached_awakening:
		if p.has_steve_yingzi(Player.YingziVersion.NATHANIEL):
			return await _run_steve_borrowed_effect(p, "英姿", _resolve_yingzi_start.bind(p, allowed))
		return await _resolve_yingzi_start(p, allowed)
	return 0

func _resolve_yingzi_start(p: Player, allowed: Callable) -> int:
	if not _skill_active_for_turn(p, "英姿"): return 0
	var revision = p.general_reset_revision
	var current = func():
		return allowed.call() and p.is_alive() and p.has_nathaniel_yingzi() \
			and _skill_active_for_turn(p, "英姿") and p.general_reset_revision == revision
	var selected := 0
	if _is_human(p):
		_set_input_player(p)
		selected = await _show_choice_popup("【英姿】选择一项，超时默认多摸一张", ["多摸一张牌", "增加一点体力上限"], current, false)
	else:
		selected = await _choose_ai_response(p, "nathaniel_yingzi", [0, 1])
	if selected == CHOICE_INVALID or not current.call():
		return CHOICE_INVALID
	var yingzi_learn_override := Player.YingziVersion.NATHANIEL
	var ei_ny := 0
	if not p.is_skill_disabled_by_ei("英姿", turn_manager.turn_id):
		if await _learn_steve_skill(p, "英姿", null, yingzi_learn_override) == CHOICE_INVALID or not current.call():
			return CHOICE_INVALID
		ei_ny = await _check_christine_ei(p, "英姿")
	else:
		ei_ny = 1
	if ei_ny == CHOICE_INVALID: return CHOICE_INVALID
	if ei_ny == 1: return 0
	var lose_ny = func(t: Player) -> int:
		if selected != 1:
			var b = _draw_blank_cards(t, 1)
			_public_result("%s 因【呼吸】失败触发【英姿】，摸1张牌" % t.player_name)
			if await _resolve_corruption_batch(b) == CHOICE_INVALID: return CHOICE_INVALID
		else:
			t.max_hp += 1
			_public_result("%s 因【呼吸】失败触发【英姿】，体力上限增加1点" % t.player_name)
			if t.has_nathaniel_gain_weight() and await _resolve_nathaniel_form(t) == CHOICE_INVALID:
				return CHOICE_INVALID
		return 1
	if await _check_tim_breath(p, "英姿", [], lose_ny) == CHOICE_INVALID or not allowed.call(): return CHOICE_INVALID
	if selected != 1:
		p.nathaniel_extra_draw = true
		return 0
	p.max_hp += 1
	_public_result("%s 的【英姿】：体力上限增加1点" % p.player_name)
	return await _resolve_nathaniel_form(p)

# Return from the recovered form first, then evaluate the new form at the same boundary.
func _resolve_nathaniel_form(p: Player) -> int:
	if _game_over or not is_instance_valid(p) or not p.has_nathaniel_form_or_loss_watch():
		return 0
	# I05n-Q24: Wine Pool's Breath can heal before the awakening threshold is checked.
	if not _pending_tim_jiuchi_actors.is_empty():
		if await _flush_tim_jiuchi_actors() == CHOICE_INVALID:
			return CHOICE_INVALID
	if _game_over or not is_instance_valid(p) or not p.has_nathaniel_form_or_loss_watch():
		return 0
	if p.has_nathaniel_skills():
		if p.nathaniel_slim and p.max_hp >= 5 and _skill_active_for_turn(p, "增肥"):
			p.nathaniel_slim = false
			p.nathaniel_extra_draw = false
			_public_result("%s 触发【增肥】，恢复【减肥】与【减肥成功】" % p.player_name)
			if await _learn_steve_skill(p, "增肥") == CHOICE_INVALID: return CHOICE_INVALID
			if await _check_tim_breath(p, "增肥") == CHOICE_INVALID: return CHOICE_INVALID
		if not p.nathaniel_slim and p.hp <= 2 and _skill_active_for_turn(p, "减肥成功"):
			p.nathaniel_slim = true
			p.max_hp = 2
			_public_result("%s 触发【减肥成功】，体力上限降至2并摸2张牌" % p.player_name)
			var draw = _draw_blank_cards(p, 2, ExtraDrawBatch.Context.EXTRA, false, p.is_dying())
			if await _resolve_corruption_batch(draw) == CHOICE_INVALID:
				return CHOICE_INVALID
			if await _learn_steve_skill(p, "减肥成功") == CHOICE_INVALID: return CHOICE_INVALID
			# I05n-Q22: the new form, max HP and awakening draw all settle before Breath.
			if await _check_tim_breath(p, "减肥成功") == CHOICE_INVALID: return CHOICE_INVALID
		return 0
	if p.has_steve_learning():
		if p.has_nathaniel_gain_weight() and p.steve_native_nathaniel_form != 2 and p.max_hp >= 5 and _skill_active_for_turn(p, "增肥"):
			var zengfei_res = await _run_steve_borrowed_effect(p, "增肥", func():
				p.steve_native_nathaniel_form = 2
				p.nathaniel_extra_draw = false
				_public_result("%s 触发【增肥】，永久获得原生【减肥】与【减肥成功】" % p.player_name)
				if await _learn_steve_skill(p, "增肥") == CHOICE_INVALID: return CHOICE_INVALID
				if await _check_tim_breath(p, "增肥") == CHOICE_INVALID: return CHOICE_INVALID
				return 0
			)
			if zengfei_res == CHOICE_INVALID: return CHOICE_INVALID
		if p.has_nathaniel_diet_success() and p.steve_native_nathaniel_form != 1 and p.hp <= 2 and _skill_active_for_turn(p, "减肥成功"):
			var jianfei_res = await _run_steve_borrowed_effect(p, "减肥成功", func():
				p.steve_native_nathaniel_form = 1
				p.max_hp = 2
				_public_result("%s 触发【减肥成功】，体力上限降至2并摸2张牌，永久获得原生【英姿】与【增肥】" % p.player_name)
				var draw = _draw_blank_cards(p, 2, ExtraDrawBatch.Context.EXTRA, false, p.is_dying())
				if await _resolve_corruption_batch(draw) == CHOICE_INVALID:
					return CHOICE_INVALID
				if await _learn_steve_skill(p, "减肥成功") == CHOICE_INVALID: return CHOICE_INVALID
				if await _check_tim_breath(p, "减肥成功") == CHOICE_INVALID: return CHOICE_INVALID
				return 0
			)
			if jianfei_res == CHOICE_INVALID: return CHOICE_INVALID
	return 0

func _on_nathaniel_hp_lost(p: Player) -> void:
	if _game_over or not p.has_nathaniel_jiuchi() or p.nathaniel_wine_loss_turn == turn_manager.turn_id:
		return
	p.nathaniel_wine_loss_turn = turn_manager.turn_id
	if p.is_dying():
		p.nathaniel_wine_rescue_pending = true
		return
	p.nathaniel_auto_wine_bonus = 2
	_pending_tim_jiuchi_actors.append(p)
	_complete_nathaniel_automatic_wine(p)
	_public_result("%s 发动【酒池】：下一张【杀】获得酒的加伤" % p.player_name)

func _complete_nathaniel_automatic_wine(p: Player) -> void:
	var action = _record_card_action(p, CardBase.create(CardData.CardSubType.WINE),
		CardActionEvent.Kind.USE, false, true, [p])
	_complete_card_actions([action])

func _resolve_dying(victim: Player, killer: Player, cause: String, chain: EffectChain = null):
	if not _game_over and _is_mountain_body(victim) and victim.is_dying() and _has_damage_target_body(victim):
		# Ordinary terrain has no Peach/RPS/general-card rescue window. Q16
		# Sacrifice occurs before damage, not after a mountain's final death.
		var result = await _handle_death(victim,killer)
		if result == CHOICE_INVALID and chain != null:
			chain.continuation_invalid = true
		return result
	if _game_over or victim == null or not _has_character_body(victim) or _dying_contexts.has(victim):
		return
	if victim.is_alive() and victim.has_nathaniel_form_or_loss_watch():
		return await _resolve_nathaniel_form(victim)
	if not victim.is_dying():
		return
	var context = DyingContext.new(victim, killer, cause, chain)
	_dying_contexts[victim] = context
	var generation = _dying_lifecycle_generation
	var revision = turn_manager.get_context_revision()
	var valid = func():
		return not _game_over and generation == _dying_lifecycle_generation and _has_character_body(victim) \
			and turn_manager.get_context_revision() == revision and _dying_contexts.get(victim) == context and not context.invalidated
	if await _resolve_nathaniel_form(victim) == CHOICE_INVALID or not valid.call():
		return _invalidate_dying_context(victim, context)
	if victim.nathaniel_wine_rescue_pending:
		victim.nathaniel_wine_rescue_pending = false
		if victim.is_dying() and victim.has_nathaniel_jiuchi():
			var jiuchi_res = await _run_steve_borrowed_effect(victim, "酒池", func():
				victim.heal(2)
				_complete_nathaniel_automatic_wine(victim)
				_public_result("%s 发动【酒池】：濒死自救，回复2点体力" % victim.player_name)
				if await _learn_steve_skill(victim, "酒池") == CHOICE_INVALID or not valid.call():
					return CHOICE_INVALID
				if await _check_tim_breath(victim, "酒池", [], func(t): _apply_wine_attack_bonus(t); return 1) == CHOICE_INVALID or not valid.call():
					return CHOICE_INVALID
				return 0
			)
			if jiuchi_res == CHOICE_INVALID or not valid.call():
				return _invalidate_dying_context(victim, context)
	var rescue = await _check_dying(victim, cause == "benny_zero_max_hp")
	if rescue == CHOICE_INVALID or not valid.call():
		return _invalidate_dying_context(victim, context)
	if not _game_over and victim.is_dying():
		context.stage = DyingContext.Stage.BEFORE_DEATH
		# 锁定规则先于普通检查点；成功后仍保留三个牌区及身份状态。
		if victim.general_name == "里奥·普利威尔" or (victim.has_steve_borrowed_skill("预大习") and _skill_active_for_turn(victim, "预大习")):
			var yudaxi_res = await _run_steve_borrowed_effect(victim, "预大习", func():
				if await _learn_steve_skill(victim, "预大习") == CHOICE_INVALID or not valid.call():
					return CHOICE_INVALID
				await _check_tim_breath(victim, "预大习", _yudaxi_targets(victim))
				if not valid.call(): return CHOICE_INVALID
				await yudaxi.resolve(victim, _yudaxi_targets, _settle_yudaxi_target,
					_draw_yudaxi_reward, func(): return not valid.call(), _on_yudaxi_limit, _settle_yudaxi_target)
				return 0 if valid.call() else CHOICE_INVALID
			)
			if yudaxi_res == CHOICE_INVALID or not valid.call(): return _invalidate_dying_context(victim, context)
		if not _game_over and victim.is_dying() and not yudaxi.is_active():
			if not await rule_scheduler.checkpoint(context, "before_death"):
				return _invalidate_dying_context(victim, context)
			if not valid.call(): return _invalidate_dying_context(victim, context)
	var fracture_actors: Array[Player] = []
	if not _game_over and victim.is_dying():
		fracture_actors = _sunny_time_fracture_actors(victim)
		context.stage = DyingContext.Stage.FINAL_DEATH
		var death_result = await _handle_death(victim, context.killer)
		if death_result == CHOICE_INVALID or not valid.call():
			return _invalidate_dying_context(victim, context)
	context.stage = DyingContext.Stage.FINISHED
	_dying_contexts.erase(victim)
	_sync_all_ui()
	if is_instance_valid(context.pending_good_deed_rescue):
		var nested = await _resolve_dying(context.pending_good_deed_rescue, null, "good_deed_reclaim")
		if nested == CHOICE_INVALID or generation != _dying_lifecycle_generation or not turn_manager.same_effect_context(revision):
			return _invalidate_dying_context(victim, context)
	_check_win_condition(null, null)
	if victim.is_dead() and not _game_over and not fracture_actors.is_empty():
		for st in fracture_actors:
			if _game_over or generation != _dying_lifecycle_generation:
				break
			if is_instance_valid(st) and st.is_alive() and st.has_sunny_time_fracture() and _skill_active_for_turn(st, "时空断裂"):
				await _run_sunny_time_extra_turn(st)
	return 0

func _invalidate_dying_context(victim: Player, context: DyingContext) -> int:
	context.invalidated = true
	if context.effect_chain != null:
		context.effect_chain.continuation_invalid = true
		context.effect_chain.is_cancelled = true
	if _dying_contexts.get(victim) == context: _dying_contexts.erase(victim)
	context.stage = DyingContext.Stage.FINISHED
	return CHOICE_INVALID

# 暂行 S3：当前 players 仅为玩家角色，不把未来单位混入此名单。
# 沿当前空间/行动数组从发动者下家起算；排除正在等待死亡前规则的角色。
func _yudaxi_targets(owner: Player) -> Array[Player]:
	var targets: Array[Player] = []
	for target in _spatial_from(owner):
		if target != owner and target.is_alive() and not _dying_contexts.has(target):
			targets.append(target)
	return targets

func _settle_yudaxi_target(target: Player):
	# 扣除体力没有伤害来源/击杀奖励，仍允许普通求救及既定保命技能。
	_sync_all_ui()
	var generation = _dying_lifecycle_generation
	var result: Variant
	if target.is_alive() and target.has_nathaniel_form_or_loss_watch():
		result = await _resolve_nathaniel_form(target)
	else:
		result = await _resolve_dying(target, null, "yudaxi")
	if result == CHOICE_INVALID and generation == _dying_lifecycle_generation:
		# 扣除已提交；子窗口失效停止同局父帧，不继续扣其他人或误回血。
		for context in _dying_contexts.values(): context.invalidated = true
	return result

func _on_yudaxi_limit():
	# 终止悬挂的外层伤害链，不在平局后继续普通伤害后技能。
	for context in _dying_contexts.values():
		if context.effect_chain != null:
			context.effect_chain.is_cancelled = true
			context.effect_chain.response_result = EffectChain.ResponseResult.CANCELED
	_finish_game("平局", "预大习超过安全结算步数（%d）" % yudaxi.step_limit)

# 濒死救援子流程：不确认死亡；生产调用统一经过 _resolve_dying。
# 阵亡管线（阶段划分，按朋友要求顺序）：
#   濒死结算（本函数）→ 自救【桃/酒】→ 阵亡效果·【装傻】（濒死拼点回血，阻止阵亡）→ 阵亡效果·【贤者的加护】（弃所有牌复原，阻止阵亡）
#   → 调用方完成死亡前规则后判 is_dying()：仍濒死才进入 _handle_death（确认死亡 → 翻开身份 → 清牌 → 击杀奖惩 → 胜负判定）
func _check_dying(dying: Player, sage_only := false) -> int:
	if not dying.is_dying():
		return 0

	_public_result("%s 进入濒死状态！" % dying.player_name)

	if not _has_character_body(dying):
		return CHOICE_INVALID
	var generation = _dying_lifecycle_generation
	var revision = turn_manager.get_context_revision()
	var context = _dying_contexts.get(dying)
	var valid = func():
		return not _game_over and generation == _dying_lifecycle_generation and _has_character_body(dying) \
			and turn_manager.get_context_revision() == revision and _dying_contexts.get(dying) == context

	if not sage_only:
		if await _try_reclaim_good_deeds(dying, valid) == CHOICE_INVALID: return CHOICE_INVALID
		if not valid.call(): return CHOICE_INVALID
		if dying.is_alive(): return 0

		if await _choose_peter_peach_restriction(context, valid) == CHOICE_INVALID: return CHOICE_INVALID
		if not valid.call(): return CHOICE_INVALID

		# 经典基线：从当前回合角色开始轮询，含濒死本人；放弃后本窗口不回头。
		# 普通求救全部结束后，才进入既有装傻/贤者及死亡前规则。
		if await _run_rescue_round(dying) == CHOICE_INVALID: return CHOICE_INVALID
		if not valid.call(): return CHOICE_INVALID

		# 桃/酒自救后仍处于濒死 → 阵亡效果·【装傻】（安普提·斯丢皮得，锁定技）：与所有存活玩家拼点，赢至少一半（向上取整）回复至 1 点体力
		if dying.is_dying() and (dying.has_general_skill("安普提·斯丢皮得") or dying.has_steve_borrowed_skill("装傻")):
			if await _try_zhuangsha(dying) == CHOICE_INVALID: return CHOICE_INVALID
			if not valid.call(): return CHOICE_INVALID
			if dying.is_alive():
				_sync_all_ui()

	# 桃/酒自救/装傻后仍处于濒死 → 阵亡效果·【贤者的加护】（激活后）：即将死亡时可弃置所有牌，复原武将牌至游戏开始时的状态，摸四张牌
	if dying.is_dying() and dying.effective_armor() == CardData.CardSubType.SAGE_PROTECTION and dying.sage_activated:
		var use_save = await _ask_sage_save(dying)
		if use_save == CHOICE_INVALID or not valid.call(): return CHOICE_INVALID
		if use_save == 1:
			if await _do_sage_save(dying)==CHOICE_INVALID or not valid.call(): return CHOICE_INVALID
	# 普通嵌套救援中，先前的死亡可能因仍有濒死者而未判胜。
	# 救回后同样需要重查；未救回则由调用者确认死亡后重查。
	if dying.is_alive():
		_check_win_condition(null, null)
	return 0

# ============================
#  阵亡处理管线（阶段1-5，按朋友要求顺序分开）
# ============================
# 调用时机：濒死结算（_check_dying）及死亡前规则全部结束，角色仍处于濒死状态
#   阶段1 阵亡判定 —— 确认阵亡（体力 ≤ 0），防重复处理
#   阶段2 翻开身份 —— identity_revealed = true，无身份则不公开
#   阶段3 清理牌区 —— 弃置所有手牌/装备/判定牌/已确定牌
#   阶段4 击杀奖惩 —— 杀死【反贼】：击杀者摸 3 张；主公杀死【忠臣】：主公弃置所有手牌和装备
#   阶段5 胜负判定 —— 五人标准身份局按已死亡/仍存活身份判定；不依赖凶手身份
func _handle_death(victim: Player, killer: Player):
	# ---- 阶段1 阵亡判定 ----
	# 活跃窗口由统一入口提交，规则回调不能绕过尚未结束的救援/死亡前规则。
	if _dying_contexts.has(victim) and _dying_contexts[victim].stage != DyingContext.Stage.FINAL_DEATH:
		return
	if _dead_processed.has(victim):
		return
	if not victim.is_dying():
		return
	var mountain_entry = unit_registry.entry(unit_registry.id_for(victim)) if _is_mountain_body(victim) else {}
	var mountain_owner: Player = mountain_entry.get("summoner")
	var death_generation = _dying_lifecycle_generation
	victim.mark_dead()
	_dead_processed.append(victim)
	_clear_benny_followers_for_death(victim)
	_on_tony_final_death(victim)
	_public_result("%s 阵亡！" % victim.player_name)
	_remove_summoner_units(victim)

	# ---- 阶段2 翻开身份：清牌及失去装备效果必须能观察到已公开状态 ----
	if victim.identity != "":
		victim.identity_revealed = true
		_public_result("身份翻开：%s 是【%s】！" % [victim.player_name, victim.identity])

	# ---- 阶段3 清理牌区：此时已最终死亡，白银狮子等不能将其救回 ----
	if players.has(victim): _discard_all_cards(victim, true)
	else: _retire_final_unit(victim)
	_update_debug("%s 弃置了所有牌（手牌/装备/判定牌）" % victim.player_name)
	_sync_all_ui()
	if mountain_owner != null:
		if death_generation != _dying_lifecycle_generation: return CHOICE_INVALID
		if await _settle_zaoshan_cost(mountain_owner) == CHOICE_INVALID: return CHOICE_INVALID
		if _game_over: return 0

	# ---- 阶段4 击杀奖惩（仅身份局；乱斗明确没有击杀奖励）----
	if game_mode in [MODE_CLASSIC_IDENTITY, MODE_AMBITIOUS_IDENTITY] and not _game_over and killer != null and killer.is_alive():
		if victim.identity == "反贼" or (game_mode == MODE_AMBITIOUS_IDENTITY and victim.identity == "奸雄"):
			var batch = _draw_blank_cards(killer, 3)
			_update_debug("奖惩：%s 击杀【%s】%s，摸 3 张牌！（%d 张）" % [killer.player_name, victim.identity, victim.player_name, killer.hand_size()])
			if await _resolve_corruption_batch(batch) == CHOICE_INVALID or death_generation != _dying_lifecycle_generation: return CHOICE_INVALID
			if _game_over: return 0
		elif victim.identity == "忠臣" and killer.identity == "主公":
			_discard_all_cards(killer, false)
			_update_debug("奖惩：主公 %s 误杀忠臣 %s，弃置所有手牌和装备！（%d 张手牌）" % [killer.player_name, victim.player_name, killer.hand_size()])
			if await _await_hand_awakening(killer) == CHOICE_INVALID or death_generation != _dying_lifecycle_generation: return CHOICE_INVALID
			if _game_over: return 0

	# Must finish succession before the parent Yudaxi continues or rebels win.
	if game_mode == MODE_AMBITIOUS_IDENTITY and _ambitious_state != null and _ambitious_state.candidate() != null:
		if await _resolve_ambitious_declaration() == CHOICE_INVALID: return CHOICE_INVALID
	# ---- 阶段5 胜负判定 ----
	_check_win_condition(victim, killer)
	return 0

func _settle_zaoshan_cost(owner: Player) -> int:
	if not players.has(owner) or owner.is_dead(): return 0
	var generation = _dying_lifecycle_generation
	# Q17/Q21: pay immediately on death, with independent decrements and no
	# intermediate clamp to the new maximum. Only rebuilding waits for START.
	# Record the deferred resource before rescue so a full Sage restoration
	# restores all general-card state, without rewinding the current phase.
	owner.jim_rebuild_pending += 1
	owner.max_hp -= 1
	owner.lose_hp(1)
	_history_event("skill", "%s 的【造山】：失去1点体力上限及1点体力" % owner.player_name, owner)
	_sync_all_ui()
	if owner.is_dying():
		if await _resolve_dying(owner,null,"zaoshan") == CHOICE_INVALID: return CHOICE_INVALID
	if generation != _dying_lifecycle_generation: return CHOICE_INVALID
	return 0

func _resolve_ambitious_declaration() -> int:
	var state = _ambitious_state
	var candidate = state.candidate()
	var generation = _dying_lifecycle_generation
	var revision = turn_manager.get_context_revision()
	var allowed = func():
		return not _game_over and _ambitious_state == state and state.candidate() == candidate \
			and generation == _dying_lifecycle_generation and revision == turn_manager.get_context_revision()
	var result: int
	if _ambitious_declaration_override.is_valid():
		result = await _ambitious_declaration_override.call(candidate)
	elif not _is_human(candidate):
		result = 0 # AI strategy: accept its own succession opportunity.
	else:
		_set_input_player(candidate)
		result = await _show_choice_popup("主公已阵亡，是否声明奸雄并成为新主公？", ["声明成为主公", "放弃声明"], allowed, false)
	if result == CHOICE_INVALID or not allowed.call(): return CHOICE_INVALID
	if result == 0:
		if not state.declare(): return CHOICE_INVALID
		_public_result("%s 声明奸雄，成为新主公！" % candidate.player_name)
	else:
		if not state.decline(): return CHOICE_INVALID
		_public_result("奸雄未声明，放弃其胜利。") # Never expose the hidden player's seat/name.
	_sync_all_ui()
	return 0

# 弃置一名角色的所有牌（死亡弃置 / 主公杀忠臣惩罚共用）
# include_judgment 只控制判定区；已确定牌属于手牌，死亡和主公惩罚均须弃置。
func _discard_all_cards(p: Player, include_judgment: bool, loss_effects: bool = true):
	var discarded_hand = p.hand_size()
	var discarded_equipment = p.get_equip_slots().size()
	var discarded_judgment = p.judgment_cards.size() if include_judgment else 0
	# 全清沿用区内原顺序；普通数量费用仍使用自动尾部选择策略。
	for cards in [p.hand, p.determined_cards]:
		for card in cards:
			if card != null:
				deck.discard(card)
		if is_same(cards,p.hand): p.clear_hand_silent()
		else: cards.clear()
	for slot in p.get_equip_slots():
		var equipment_card = p.remove_equipment(slot, loss_effects)
		# 暗置装备也有原牌资源；最终死亡/惩罚弃置时保持暗置，不凭空明置。
		if equipment_card != null:
			deck.discard(equipment_card)
	if include_judgment:
		for c in p.judgment_cards:
			if c != null:
				deck.discard(c)
		p.judgment_cards.clear()
		p.hidden_equip_slot = ""
	_history_event("discard", "%s 弃置%d张手牌、%d件装备、%d张判定牌" % [p.player_name, discarded_hand, discarded_equipment, discarded_judgment], p)

# 弃牌/技能费用的公共记账，不调用烈火盾；盾只在拆/顺成为目标时询问。
# 不把任意牌占位制造为某种具体牌；具体牌则以原实例入弃牌堆一次。
func _discard_hand_cards(p: Player, count: int) -> bool:
	if p == null or count < 0 or p.hand_size() < count:
		return false
	if count == 0:
		return true
	for card in p.take_hand_cards(count):
		if card != null:
			deck.discard(card)
	_history_event("discard", "%s 弃置%d张手牌" % [p.player_name, count], p, [], {"count": count})
	return true

enum HandDiscardOutcome {
	PAID,
	DECLINED,
	STALE_SELECTION,
	ACTION_INVALIDATED,
	INSUFFICIENT_CARDS,
	GAME_ENDED,
	EFFECT_PREVENTED,
	REACTION_INVALIDATED,
}

# 兼容尚未迁移的调用者；不能用false推断玩家主动拒绝。
func _select_hand_discard(p: Player, count: int, mandatory: bool, allowed: Callable = Callable()) -> bool:
	var outcome = await _select_hand_discard_result(p, count, mandatory, allowed)
	return outcome == HandDiscardOutcome.PAID

func _select_hand_discard_result(p: Player, count: int, mandatory: bool, allowed: Callable = Callable(), external_source: Player = null, external_reason: String = "chixiong",
		initial_step: float = STEP_SECONDS, before_payment: Callable = Callable()) -> HandDiscardOutcome:
	if p == null or count <= 0:
		return HandDiscardOutcome.ACTION_INVALIDATED
	var revision = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	while true:
		if _game_over:
			return HandDiscardOutcome.GAME_ENDED
		if not _has_character_body(p) or not p.is_alive() or not turn_manager.same_effect_context(revision) or generation != _dying_lifecycle_generation:
			return HandDiscardOutcome.ACTION_INVALIDATED
		if allowed.is_valid() and not allowed.call():
			return HandDiscardOutcome.ACTION_INVALIDATED
		if p.hand_size() < count:
			return HandDiscardOutcome.INSUFFICIENT_CARDS
		var snapshot = HandSelection.new(p)
		var indices: Array[int] = []
		if _hand_discard_override.is_valid():
			indices.assign(await _hand_discard_override.call(snapshot, count, mandatory))
		elif not _is_human(p) or (mandatory and initial_step <= 0):
			indices = snapshot.defaults(count)
		else:
			var prompt = HandDiscardPrompt.new()
			prompt.setup(snapshot, count, mandatory)
			var answer = ChoicePromptAnswer.new()
			var reply = {"indices": []}
			var valid = func():
				return not _game_over and _has_character_body(p) and p.is_alive() \
					and turn_manager.same_effect_context(revision) \
					and generation == _dying_lifecycle_generation \
					and (not allowed.is_valid() or allowed.call())
			prompt.answered.connect(func(chosen):
				reply.indices = chosen.duplicate()
				answer.submit(1), CONNECT_ONE_SHOT)
			_set_input_player(p)
			var result = await _wait_choice_prompt(prompt, answer, valid, true, initial_step)
			if result == CHOICE_INVALID:
				return HandDiscardOutcome.GAME_ENDED if _game_over else HandDiscardOutcome.ACTION_INVALIDATED
			if result == -1:
				indices.assign(snapshot.defaults(count) if mandatory else [])
			else:
				indices.assign(reply.indices)
		if _game_over:
			return HandDiscardOutcome.GAME_ENDED
		if not _has_character_body(p) or not p.is_alive() or not turn_manager.same_effect_context(revision) or generation != _dying_lifecycle_generation:
			return HandDiscardOutcome.ACTION_INVALIDATED
		if allowed.is_valid() and not allowed.call():
			return HandDiscardOutcome.ACTION_INVALIDATED
		_refresh_status_line()
		if p.hand_size() < count:
			return HandDiscardOutcome.INSUFFICIENT_CARDS
		if not mandatory and indices.is_empty():
			return HandDiscardOutcome.DECLINED
		if before_payment.is_valid():
			if not snapshot.can_take(indices, count):
				return HandDiscardOutcome.STALE_SELECTION
			if not await before_payment.call() or _game_over or not _has_character_body(p) or not p.is_alive() \
					or not turn_manager.same_effect_context(revision) or generation != _dying_lifecycle_generation \
					or (allowed.is_valid() and not allowed.call()):
				return HandDiscardOutcome.REACTION_INVALIDATED
			if not snapshot.can_take(indices, count):
				return HandDiscardOutcome.STALE_SELECTION
		# Only an explicit external-effect caller can offer a reaction. Costs,
		# discards and cleanup never provide this source parameter.
		if external_source != null and p.hand == snapshot.hand and p.determined_cards == snapshot.determined and indices.size() == count:
			var atoms: Array[Dictionary] = []
			var seen: Array[int] = []
			for index in indices:
				if index < 0 or index >= snapshot.cards.size() or seen.has(index): break
				seen.append(index)
				atoms.append({"owner": p, "zone": "hand" if index < snapshot.hand.size() else "determined",
					"index": index if index < snapshot.hand.size() else index - snapshot.hand.size(), "card": snapshot.cards[index]})
			if atoms.size() == count:
				var boundary = await _before_external_card_loss(external_source, external_reason, atoms, allowed)
				if boundary == CardLossTransaction.Outcome.INVALIDATED: return HandDiscardOutcome.REACTION_INVALIDATED
				if boundary == CardLossTransaction.Outcome.PREVENTED: return HandDiscardOutcome.EFFECT_PREVENTED
		var paid = snapshot.take(indices, count)
		if paid.size() == count:
			for card in paid:
				if card != null:
					deck.discard(card)
			_history_event("discard", "%s 弃置%d张手牌" % [p.player_name, count], p, [], {"count": count})
			# Payment is committed, so an invalid nested reaction cannot retry or
			# refund it. Join the mandatory awakening before the parent continues.
			if await _await_hand_awakening(p) == CHOICE_INVALID or _game_over \
					or generation != _dying_lifecycle_generation or not turn_manager.same_effect_context(revision) \
					or (allowed.is_valid() and not allowed.call()):
				return HandDiscardOutcome.REACTION_INVALIDATED
			return HandDiscardOutcome.PAID
		if not mandatory:
			return HandDiscardOutcome.STALE_SELECTION # 非空无效答复不是主动拒绝。
		# 强制答复无效/快照过期不是拒绝支付；动作仍有效时按当前牌区重选。
		# 让出一帧以释放旧UI并处理终局，避免失效回调导致同步忙循环。
		await get_tree().process_frame
	return HandDiscardOutcome.ACTION_INVALIDATED

# 按显式模式分派判胜；击杀者只影响身份局奖惩，不决定胜方。
# Classic 5/7/9 and FFA 2～10; ambitious declaration/conversion belongs to H03.
func _check_win_condition(_victim: Player, _killer: Player):
	# 任一统一濒死/死亡前上下文尚未提交时，身份局与乱斗都不得提前终局。
	if _game_over or not _dying_contexts.is_empty():
		return
	var outcome: Dictionary = {}
	if game_mode == MODE_CLASSIC_IDENTITY:
		outcome = IdentityVictory.evaluate(players)
	elif game_mode == MODE_AMBITIOUS_IDENTITY and _ambitious_state != null:
		outcome = _ambitious_state.evaluate()
	elif game_mode == MODE_FREE_FOR_ALL:
		outcome = FreeForAllVictory.evaluate(players)
	if not outcome.is_empty():
		_finish_game(outcome["winner"], outcome["reason"])

# 结束游戏：置 _game_over 标志 + 发信号（弹窗显示胜方，回合不再推进）
func _finish_game(winner_identity: String, reason: String):
	if _game_over:
		return
	_game_over = true
	_release_all_extra_turn_waiters()
	for batch in _draw_batches: batch.close()
	_draw_batches.clear()
	_halt_countdown()
	_card_target_generation += 1
	_play_skill_selection_generation += 1
	for button in [_play_btn, _end_play_btn, _cancel_target_btn, _confirm_target_btn]:
		if is_instance_valid(button): button.visible = false
	# Own terminal cleanup here: expired target coroutines must not restore UI.
	_is_targeting = false
	_is_iron_chain_targeting = false
	_iron_chain_targets.clear()
	_is_multi_targeting = false
	_multi_targets.clear()
	_is_sage_targeting = false
	_clear_spy_selection(); _clear_paipian_selection()
	_is_zhuangbi_targeting = false
	_zhuangbi_targets.clear()
	_is_campus_targeting = false
	_is_shensu_targeting = false
	_is_gay_targeting = false
	_is_lanzhonghou_targeting = false
	_lanzhonghou_selected.clear()
	_lanzhonghou_pending.clear()
	_is_meiyong_targeting = false
	_yes_ah_active = false
	_clear_pending_determined_card()
	if winner_identity == "平局":
		_public_result("游戏结束！平局（%s）" % reason)
	else:
		_public_result("游戏结束！【%s】获胜！（%s）" % [winner_identity, reason])
	game_over.emit(winner_identity)

# 游戏结束弹窗（锚点居中）：显示胜方 + 返回主菜单
func _on_game_over(winner_identity: String):
	if _game_over_overlay != null and is_instance_valid(_game_over_overlay):
		_game_over_overlay.queue_free()
	var overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.75)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 300
	_game_over_overlay = overlay

	var vbox = VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 24)
	overlay.add_child(vbox)

	var title = Label.new()
	var winner_text = {
		"主公": "主公阵营（主公与忠臣）",
		"反贼": "反贼阵营",
		"内奸": "内奸",
	}.get(winner_identity, winner_identity)
	title.text = "游戏结束！\n平局" if winner_identity == "平局" else "游戏结束！\n%s 获胜！" % winner_text
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color(1, 0.9, 0.5))
	vbox.add_child(title)

	var hbox = HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(hbox)

	var btn = Button.new()
	btn.text = "返回主菜单"
	btn.custom_minimum_size = Vector2(200, 52)
	btn.pressed.connect(_return_to_main_menu.bind(btn))
	hbox.add_child(btn)
	if _history_panel != null:
		var history_button = Button.new()
		history_button.text = "回看本局日志"
		history_button.custom_minimum_size = Vector2(200, 52)
		history_button.pressed.connect(func():
			_history_panel.z_index = 301
			_history_panel.content.visible = true
			_history_panel._changed())
		hbox.add_child(history_button)
	$UI.add_child(overlay)

# SceneTree移除旧场景后get_tree已为空；重复点击不能再导航或影响新菜单。
func _return_to_main_menu(button: Button):
	if not _game_over or not is_inside_tree() or button.disabled: return
	button.disabled = true
	var error = get_tree().change_scene_to_file("res://Scenes/MainMenu.tscn")
	if error != OK:
		button.disabled = false
		_update_debug("返回主菜单失败：%s" % error_string(error))

# 测试用：重置游戏结束状态（新一轮/新用例前调用），并解除阵亡管线重复处理记录
func reset_game_over_state():
	for batch in _draw_batches: batch.close()
	_draw_batches.clear()
	_draw_batch_serial=0
	_reset_unit_registry()
	if _history_panel != null: _history_panel.z_index = 50
	# Local restart identity needs uniqueness, not a new crypto provider per
	# fixture/restart. Network matches retain LanSession's cryptographic ID.
	action_history.reset("local:%d:%d" % [get_instance_id(), _dying_lifecycle_generation + 1])
	_history_hp.clear()
	for player in players: _history_hp[player] = player.hp
	_dying_lifecycle_generation += 1
	_steve_borrowed_frames.clear()
	_active_character_judgments.clear()
	_benny_skill_losses.clear()
	_benny_followers.clear()
	for frame in _jack_gang_frames:
		if not frame.pending.is_empty():
			frame.pending.answer.paused = false # The old match's watcher will invalidate its prompt.
		elif is_instance_valid(frame.idle_selector):
			frame.idle_selector.queue_free()
	_jack_gang_frames.clear()
	_mountain_judgment_contexts.clear()
	_pending_card_actions.clear()
	_awaken_in_progress.clear()
	_card_target_generation += 1
	_card_target_confirm_owner = -1
	if rule_scheduler != null: rule_scheduler.reset()
	if yudaxi != null: yudaxi.reset()
	_sage_save_pending.clear()
	_rescue_choice_pending.clear()
	_farming_upgrade_pending = {}
	_philipp_han_payment = {}
	_philipp_lantern_payment = {}
	_tony_skill_pending = {}
	_christine_ei_depth = 0
	_release_all_extra_turn_waiters()
	for target in _philipp_seals: target.philipp_sealed = false
	_philipp_seals.clear()
	for target in _tim_penalties: target.tim_equip_nullified = false
	_tim_penalties.clear()
	_tim_penalty_pending = {}
	_tim_paixiong_reward_pairs.clear()
	_pending_tim_farming_gains.clear()
	_pending_tim_jiuchi_actors.clear()
	_pending_steve_prep_learners.clear()
	_last_completed_sacrifice = null
	_tim_peter_ignored_audiences.clear()
	_farming_peach_pending = {}
	_card_loss_pending.clear()
	_wrestling_resolving.clear()
	if not turn_manager._standalone_play_frame.is_empty():
		turn_manager.cancel_standalone_play(turn_manager._standalone_play_frame)
		_halt_countdown()
		_play_btn.visible = false
		_end_play_btn.visible = false
	turn_manager.granted_judge_completed = false
	turn_manager.granted_draw_completed = false
	turn_manager.granted_play_completed = false
	_play_skill_selection_generation += 1
	_zhuangbi_execution_generation += 1
	_zhuangbi_execution_owner = -1
	_campus_execution_generation += 1
	_campus_execution_owner = -1
	_paipian_pending = {}
	_clear_spy_selection(); _clear_paipian_selection()
	_gay_execution_generation += 1
	_gay_execution_owner = -1
	_lanzhonghou_execution_generation += 1
	_lanzhonghou_execution_owner = -1
	_kneel_execution_generation += 1
	_kneel_execution_owner = -1
	_shensu_execution_generation += 1
	_shensu_execution_owner = -1
	_shensu_target_generation += 1
	_start_phase_generation += 1
	_start_phase_owner = -1
	_meiyong_execution_generation += 1
	_meiyong_execution_owner = -1
	_meiyong_target_generation += 1
	_game_over = false
	_clear_pending_determined_card()
	_dead_processed.clear()
	_dying_contexts.clear()
	for p in players:
		p.reset_death_state()
	if _game_over_overlay != null and is_instance_valid(_game_over_overlay):
		_game_over_overlay.queue_free()
		_game_over_overlay = null

# 询问是否使用贤者的加护保命：玩家0弹窗，AI 默认使用（保命）
func _ask_sage_save(dying: Player) -> int:
	if dying == null or _sage_save_pending.has(dying): return CHOICE_INVALID
	_sage_save_serial += 1
	var owner = _sage_save_serial
	_sage_save_pending[dying] = owner
	var generation = _dying_lifecycle_generation
	var revision = turn_manager.get_context_revision()
	var context = _dying_contexts.get(dying)
	var original = dying.get_equipment_card("armor")
	var valid = func():
		return not _game_over and generation == _dying_lifecycle_generation and _has_character_body(dying) \
			and dying.is_dying() and dying.sage_activated and original != null \
			and dying.effective_armor() == CardData.CardSubType.SAGE_PROTECTION and dying.get_equipment_card("armor") == original \
			and turn_manager.get_context_revision() == revision and _dying_contexts.get(dying) == context \
			and _sage_save_pending.get(dying) == owner
	var result = await _ask_sage_save_pending(dying, valid)
	if not valid.call(): result = CHOICE_INVALID
	if _sage_save_pending.get(dying) == owner: _sage_save_pending.erase(dying)
	return result

func _ask_sage_save_pending(dying: Player, valid: Callable) -> int:
	if not valid.call(): return CHOICE_INVALID
	if _sage_save_override.is_valid():
		var reply = await _sage_save_override.call()
		return CHOICE_INVALID if typeof(reply) == TYPE_INT and reply == CHOICE_INVALID else (1 if reply else 0)
	if _is_human(dying):
		_set_input_player(dying)
		return await _show_sage_save_prompt(valid)
	return 1  # AI 默认使用

# 玩家0的贤者的加护保命弹窗（锚点居中）
func _show_sage_save_prompt(allowed: Callable = Callable()) -> int:
	var answer = ChoicePromptAnswer.new()
	var overlay = ColorRect.new()
	overlay.name = "SageSavePrompt"
	overlay.color = Color(0.2, 0.0, 0.3, 0.6)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 100

	var vbox = VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	overlay.add_child(vbox)

	var label = Label.new()
	label.text = "你即将死亡！\n是否发动【贤者的加护】？\n（弃置所有牌，复原武将牌，摸四张牌）"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(1, 0.9, 0.7))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(600, 90)
	vbox.add_child(label)

	var hbox = HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 20)
	vbox.add_child(hbox)

	var use_btn = Button.new()
	use_btn.text = "发动【贤者的加护】"
	use_btn.custom_minimum_size = Vector2(200, 44)
	hbox.add_child(use_btn)

	var skip_btn = Button.new()
	skip_btn.text = "放弃"
	skip_btn.custom_minimum_size = Vector2(200, 44)
	skip_btn.modulate = Color(0.7, 0.7, 0.7)
	hbox.add_child(skip_btn)

	use_btn.pressed.connect(func(): answer.submit(1), CONNECT_ONE_SHOT)
	skip_btn.pressed.connect(func(): answer.submit(0), CONNECT_ONE_SHOT)
	var result = await _wait_choice_prompt(overlay, answer, allowed)
	return CHOICE_INVALID if result == CHOICE_INVALID else (1 if result == 1 else 0)

# 执行贤者的加护保命：弃置所有牌（手牌/装备/判定牌）→ 复原武将牌至游戏开始时的状态 → 摸四张牌
func _do_sage_save(p: Player):
	# Q13: confirmation has already committed. Do not clear on dying-entry,
	# ordinary Peach rescue, declined/expired Sage choices, or intelligent units.
	for entry in unit_registry.detach_mountains_for_sage(p):
		mountain_space.remove(entry.id)
		entry.body.unit_disappeared = true
		_discard_all_cards(entry.body,true,false)
		_history_event("unit_removed","旧山随【贤者的加护】消失",p,[],{"unit":entry.id,"reason":"sage_restore"})
		unit_removed.emit(entry.id,UnitRegistry.Removal.SAGE_RESTORE)
	# 清理全部区域；不是把旧手牌/装备重新发回。
	_discard_all_cards(p, true)
	_benny_followers.erase(p)
	_benny_skill_losses.erase(p)
	p.restore_game_start_state()
	p.chained = false
	p.consume_wine_bonus()
	p.sage_tokens = 0
	p.sage_activated = false
	p.hand_limit_bonus = 0
	p.heal_staff_peach_used = false
	p.soul_blade_activated = false
	p.soul_blade_track_target = null
	p.soul_blade_track_count = 0
	p.mount_plus = 0
	p.mount_minus = 0
	p.hidden_equip_slot = ""
	# 一次恢复完再发牌，避免中间的零手牌状态重触发觉醒。
	var batch=_draw_blank_cards(p, 4)
	_public_result("%s 发动【贤者的加护】：弃置所有牌，复原武将牌，摸四张牌！（%d/%d，手牌 %d 张）" % [p.player_name, p.hp, p.max_hp, p.hand_size()])
	_sync_all_ui()
	return await _resolve_corruption_batch(batch)

# The declaration size is not the number still affected/alive. Q4 excludes
# Borrowed Sword itself, but its later Fangtian Strike has its own audience.
func _peter_ignore_effect(target: Player, audience: Array[Player], effect: String, allowed: Callable, harmful: bool = true) -> int:
	for ignored_entry in _tim_peter_ignored_audiences:
		if is_same(ignored_entry.audience, audience) and ignored_entry.tim == target:
			return 1
	if not _peter_ignore_owner_allowed(target) or _benny_has_skill_loss(target, "关我屁事") \
			or _is_kneeling(target) or audience.size()<2 or not audience.has(target) or effect in ["borrowed_sword","spy"]: return 0
	var generation = _dying_lifecycle_generation
	var revision = turn_manager.get_context_revision()
	var general_revision = target.awakening_revision
	var registry_generation = unit_registry.generation()
	var space = terrain_markers()
	var valid = func(): return not _game_over and _peter_ignore_owner_allowed(target) and generation==_dying_lifecycle_generation \
		and not _benny_has_skill_loss(target, "关我屁事") \
		and turn_manager.same_effect_context(revision) and general_revision==target.awakening_revision \
		and registry_generation==unit_registry.generation() and space==terrain_markers() \
		and (not allowed.is_valid() or allowed.call())
	var choice: int = 0
	if _peter_ignore_override.is_valid(): choice = await _peter_ignore_override.call(target,audience.duplicate(),effect,valid)
	elif not _is_human(target): choice = 1 if harmful else 0
	else:
		_set_input_player(target)
		var reply = await _show_choice_popup("【关我屁事】是否使此多目标效果对自己无效？",["免除此效果"],valid)
		choice = CHOICE_INVALID if reply==CHOICE_INVALID else (1 if reply==0 else 0)
	if not valid.call() or choice not in [-1,0,1]: return CHOICE_INVALID
	if choice==1:
		return await _run_steve_borrowed_effect(target, "关我屁事", func():
			var ei_pi = await _check_confirmed_skill_ei(target, "关我屁事", valid)
			if ei_pi == CHOICE_INVALID: return CHOICE_INVALID
			if ei_pi == 1: return 0
			var lose_pi = func(t: Player) -> int:
				if not audience.has(t): return 0
				var target_idx = audience.find(target)
				var tim_idx = audience.find(t)
				if tim_idx > target_idx:
					_tim_peter_ignored_audiences.append({"audience": audience, "tim": t})
					return 1
				return 0
			if await _check_tim_breath(target, "关我屁事", [target], lose_pi) == CHOICE_INVALID: return CHOICE_INVALID
			_history_event("skill","%s 发动【关我屁事】：此多目标效果对自己无效" % target.player_name,target,[target])
			return 1
		)
	return 0

# Q9-Q12 use value snapshots for committed exclusions, not a global response
# flag. Callers supply the legal set for this one effect/response category.
func _peter_ignore_owner_allowed(owner: Player) -> bool:
	return _peter_rules_enabled and is_instance_valid(owner) and players.has(owner) and owner.is_alive() \
		and owner.has_peter_ignore()

func _peter_exclude_owner_allowed(owner: Player) -> bool:
	return _peter_rules_enabled and is_instance_valid(owner) and players.has(owner) and owner.is_alive() \
		and owner.has_peter_exclude()

func _peter_selection_allowed(owner: Player, target: Player) -> bool:
	return _has_character_body(target) and target.is_alive() and not _is_kneeling(target) \
		and _can_target_body(owner,target) and _mountain_effect_reaches(_retained_effect_anchor(owner),target)

func _choose_peter_exclusions(owner: Player, candidates: Array[Player], title: String, kind: String, allowed: Callable) -> Dictionary:
	var empty = {"invalidated":false,"selected":[]}
	if not _peter_exclude_owner_allowed(owner) or not _skill_active_for_turn(owner, "关你屁事") or candidates.is_empty(): return empty
	var generation = _dying_lifecycle_generation
	var revision = turn_manager.get_context_revision()
	var general_revision = owner.awakening_revision
	var registry_generation = unit_registry.generation()
	var space = terrain_markers()
	var offered: Array[Player] = candidates.duplicate()
	var valid = func():
		return not _game_over and _peter_exclude_owner_allowed(owner) and generation == _dying_lifecycle_generation \
			and not _benny_has_skill_loss(owner, "关你屁事") \
			and turn_manager.same_effect_context(revision) and owner.awakening_revision == general_revision \
			and registry_generation == unit_registry.generation() and space == terrain_markers() \
			and (not allowed.is_valid() or allowed.call()) \
			and offered.all(func(body): return _peter_selection_allowed(owner,body))
	var reply: Variant = []
	if _peter_exclusion_override.is_valid():
		reply = await _peter_exclusion_override.call(owner,offered.duplicate(),kind,valid)
	elif _is_human(owner):
		_set_input_player(owner)
		var remaining: Array = [STEP_SECONDS]
		var first = await _show_choice_popup(title,["发动【关你屁事】"],valid,true,remaining[0],remaining)
		if first == CHOICE_INVALID or not valid.call(): return {"invalidated":true,"selected":[]}
		if first != 0: return empty
		_set_input_player(owner)
		reply = await _show_peter_exclusion_picker(offered,title,valid,remaining[0])
	# Optional AI declines; the same validated path remains available to it.
	if not valid.call() or (typeof(reply)==TYPE_INT and reply==CHOICE_INVALID): return {"invalidated":true,"selected":[]}
	if typeof(reply)!=TYPE_ARRAY: return {"invalidated":true,"selected":[]}
	var selected: Array[Player] = []
	for body in reply:
		if not body is Player or not offered.has(body) or selected.has(body): return {"invalidated":true,"selected":[]}
		selected.append(body)
	if not selected.is_empty():
		var gn_res = await _run_steve_borrowed_effect(owner, "关你屁事", func() -> int:
			var ei_gn = await _check_confirmed_skill_ei(owner, "关你屁事", valid)
			if ei_gn == CHOICE_INVALID or not valid.call(): return CHOICE_INVALID
			if ei_gn == 1: return 1
			var lose_gn = func(t: Player) -> int:
				if not offered.has(t) or selected.has(t): return 0
				selected.append(t)
				return 1
			return await _check_tim_breath(owner, "关你屁事", selected, lose_gn)
		)
		if gn_res == CHOICE_INVALID or not valid.call():
			return {"invalidated":true,"selected":[]}
		if gn_res == 1:
			return empty
	return {"invalidated":false,"selected":selected}

func _show_peter_exclusion_picker(candidates: Array[Player], title: String, allowed: Callable, remaining: float) -> Variant:
	var answer = ChoicePromptAnswer.new()
	var selected: Array[Player] = []
	var overlay = ColorRect.new()
	overlay.name = "PeterExclusionPicker"
	overlay.color = Color(0,0,0,0.55)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 100
	var box = VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	box.position = Vector2(-340,-230)
	box.custom_minimum_size = Vector2(680,0)
	overlay.add_child(box)
	var label = Label.new()
	label.text = title+"：选择禁止角色，确认后才生效"
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size",20)
	box.add_child(label)
	var scroll = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(680,300)
	box.add_child(scroll)
	var grid = GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid)
	for body in candidates:
		var button = Button.new()
		var seat_text = "%d号" % (body.seat_index+1)
		if not players.has(body):
			var entry = unit_registry.entry(unit_registry.id_for(body))
			seat_text = "%d号的附属单位" % (entry.summoner.seat_index+1)
		button.text = "禁止：%s（%s）" % [body.player_name,seat_text]
		button.toggle_mode = true
		button.custom_minimum_size = Vector2(310,44)
		button.toggled.connect(func(on):
			if on and not selected.has(body): selected.append(body)
			elif not on: selected.erase(body))
		grid.add_child(button)
	var confirm = Button.new()
	confirm.text = "确认禁止名单"
	confirm.custom_minimum_size.y = 44
	confirm.pressed.connect(answer.submit.bind(0))
	box.add_child(confirm)
	var cancel = Button.new()
	cancel.text = "取消"
	cancel.custom_minimum_size.y = 44
	cancel.pressed.connect(answer.submit.bind(-1))
	box.add_child(cancel)
	var choice = await _wait_choice_prompt(overlay,answer,allowed,true,remaining)
	if choice == CHOICE_INVALID: return CHOICE_INVALID
	return selected.duplicate() if choice == 0 else []

# Q3/Q5: an optional choice before the first ordinary rescue offer. The
# context carries the committed result, so nested dying windows cannot inherit
# another victim's ban. Only real damage attribution activates this branch.
func _choose_peter_peach_restriction(context: DyingContext, allowed: Callable) -> int:
	if not _peter_rules_enabled or context == null or context.cause != "damage" or context.effect_chain == null: return 0
	var source = context.killer
	if not _peter_exclude_owner_allowed(source) \
		or not _skill_active_for_turn(source, "关你屁事") \
		or context.effect_chain.source_player != source: return 0
	var victim = context.victim
	var general_revision = source.awakening_revision
	var space = terrain_markers()
	var registry_generation = unit_registry.generation()
	var valid = func():
		return _peter_rules_enabled and allowed.call() and not context.invalidated and _dying_contexts.get(victim) == context \
			and context.stage == DyingContext.Stage.RESCUE and victim.is_dying() \
			and space == terrain_markers() and registry_generation == unit_registry.generation() \
			and _peter_exclude_owner_allowed(source) and source.awakening_revision == general_revision \
			and not _benny_has_skill_loss(source, "关你屁事")
	var choice: int = 0
	if _peter_peach_override.is_valid():
		choice = await _peter_peach_override.call(source,victim,valid)
	elif _is_human(source):
		_set_input_player(source)
		var selected = await _show_choice_popup("【关你屁事】是否禁止第三方用桃救援 %s？本人仍可自救" % victim.player_name,["发动禁桃"],valid)
		choice = CHOICE_INVALID if selected == CHOICE_INVALID else (1 if selected == 0 else 0)
	# Conservative optional AI choice: decline, without changing legal choices.
	if not valid.call() or choice == CHOICE_INVALID: return CHOICE_INVALID
	if choice not in [-1,0,1]: return CHOICE_INVALID
	if choice == 1:
		var pp_res = await _run_steve_borrowed_effect(source, "关你屁事", func() -> int:
			var ei_pp = await _check_confirmed_skill_ei(source, "关你屁事", valid)
			if ei_pp != 0: return ei_pp
			context.peter_peach_restricted = true
			_history_event("skill","%s 发动【关你屁事】：禁止第三方用桃救援 %s（本人可自救）" % [source.player_name,victim.player_name],source,[victim])
			return await _check_tim_breath(source, "关你屁事", [victim])
		)
		if pp_res == CHOICE_INVALID or not valid.call(): return CHOICE_INVALID
		if pp_res == 1: return 0
	return 0

func _can_pay_farming_peach(p: Player) -> bool:
	# Self-rescue is allowed while DYING; never reuse Nullification's ACTIVE gate.
	return _david_rules_enabled and is_instance_valid(p) and _has_character_body(p) \
		and not p.is_dead() and not _is_kneeling(p) and (_has_farming_skill(p) or p.has_tim_breath()) and _skill_active_for_turn(p, "种田") and p.farm_good_fields > 0

func _choose_farming_peach_payment(p: Player) -> String:
	if _play_skill_execution_busy(): return "invalidated"
	var lease = {"actor": p}
	_farming_peach_pending = lease
	var snapshot = HandSelection.new(p)
	var fields = [p.farm_empty_fields, p.farm_good_fields, p.awakening_revision]
	var generation = _dying_lifecycle_generation
	var revision = turn_manager.get_context_revision()
	var valid = func(): return _can_use_play_skill(p) and _can_pay_farming_peach(p) \
		and _pending_determined_card == null and is_same(_farming_peach_pending, lease) \
		and generation == _dying_lifecycle_generation and revision == turn_manager.get_context_revision() \
		and fields == [p.farm_empty_fields, p.farm_good_fields, p.awakening_revision] \
		and p.hand == snapshot.hand and p.determined_cards == snapshot.determined and p.hp < p.max_hp
	var choices: Array[String] = ["field"]
	if _has_play_card(p, CardData.CardSubType.PEACH): choices.push_front("hand")
	var choice = "field"
	if _farming_peach_override.is_valid():
		choice = str(await _farming_peach_override.call(p, choices.duplicate(), valid))
	elif choices.size() > 1:
		if not _is_human(p): choice = "hand" # Conservative strategy, not a mandatory cost.
		else:
			_set_input_player(p)
			var selected = await _show_choice_popup("选择【桃】的支付方式", ["使用手牌桃", "好田当桃"], valid)
			choice = "hand" if selected == 0 else ("field" if selected == 1 else ("invalidated" if selected == CHOICE_INVALID else "skip"))
	if not valid.call() or (choice != "skip" and not choices.has(choice)): choice = "invalidated"
	if is_same(_farming_peach_pending, lease): _farming_peach_pending = {}
	return choice

func _pay_farming_peach(p: Player, recipient: Player, allowed: Callable) -> bool:
	if _has_farming_skill(p):
		return await _run_steve_borrowed_effect(p, "种田", _pay_farming_peach_effect.bind(p, recipient, allowed, true))
	return await _pay_farming_peach_effect(p, recipient, allowed, false)

func _pay_farming_peach_effect(p: Player, recipient: Player, allowed: Callable, learn_from_owner: bool) -> bool:
	if not _can_pay_farming_peach(p) or not allowed.is_valid() or not allowed.call(): return false
	var ei_fp = await _check_confirmed_skill_ei(p, "种田", allowed) if learn_from_owner else await _check_christine_ei(p, "种田")
	if ei_fp != 0 or not _can_pay_farming_peach(p) or not allowed.call(): return false
	var revision = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	var reset = p.general_reset_revision
	p.farm_good_fields -= 1
	var borrowed: Array[Player] = []
	var lose_fp = func(t: Player) -> int:
		if t.is_dead() or _is_kneeling(t): return 0
		borrowed.append(t)
		return 1
	# Q13: the field is spent before Breath. The Peach has not been used yet.
	if await _check_tim_breath(p, "种田", [recipient], lose_fp) == CHOICE_INVALID \
			or _game_over or generation != _dying_lifecycle_generation or not turn_manager.same_effect_context(revision) \
			or not _has_character_body(p) or p.is_dead() or p.general_reset_revision != reset \
			or not _has_character_body(recipient) or recipient.is_dead():
		return false
	p.farm_empty_fields += 1
	var card = CardBase.create(CardData.CardSubType.PEACH)
	var action = _record_card_action(p, card, CardActionEvent.Kind.USE, false, true, [recipient])
	if await _before_heinrich_card_effect(action, action.sub_type) == CHOICE_INVALID:
		_abandon_card_actions([action])
		return false
	if not _has_character_body(recipient) or recipient.is_dead():
		_complete_card_actions([action])
		return false
	var before = recipient.hp
	_heal_with_staff(p, recipient)
	_history_event("skill", "%s 发动【种田】：好田当桃，获得1空田，%s回复%d体力" % [p.player_name, recipient.player_name, recipient.hp - before], p, [recipient])
	for body in borrowed:
		if _has_character_body(body) and not body.is_dead() and not _is_kneeling(body):
			body.heal(1)
	_complete_card_actions([action])
	_sync_all_ui()
	return true

# 合法性与持牌情况是所有人共用的规则；是否愿意救援是另一个决策层。
func _can_offer_philipp_han_rescue(rescuer: Player) -> bool:
	return rescuer.has_philipp_han() and _skill_active_for_turn(rescuer, "下番") and rescuer.philipp_han_marks > 0 \
		and rescuer != _phase_actor(turn_manager.current_player_idx)

func _pay_philipp_han_rescue(rescuer: Player, dying: Player) -> bool:
	return await _run_steve_borrowed_effect(rescuer, "下番", _pay_philipp_han_rescue_effect.bind(rescuer, dying))

func _pay_philipp_han_rescue_effect(rescuer: Player, dying: Player) -> bool:
	var marks = rescuer.philipp_han_marks
	var revision = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	var reset = rescuer.general_reset_revision
	var context = _dying_contexts.get(dying)
	var current = func():
		return turn_manager.same_effect_context(revision) and generation == _dying_lifecycle_generation \
			and _dying_contexts.get(dying) == context \
			and reset == rescuer.general_reset_revision and marks == rescuer.philipp_han_marks \
			and _rescue_options(rescuer, dying).has(RESCUE_HAN)
	var amount = mini(marks, 3 * (1 - dying.hp))
	if _is_human(rescuer):
		amount = await _choose_philipp_han_amount(rescuer, false, 1, current)
	elif marks < 3: return false # AI declines a zero-recovery payment.
	if amount <= 0 or amount > marks or not current.call(): return false
	var ei_hr = await _check_confirmed_skill_ei(rescuer, "下番", current)
	if ei_hr != 0 or not current.call(): return false
	rescuer.philipp_han_marks -= amount
	if await _check_tim_breath(rescuer, "下番", [dying]) == CHOICE_INVALID \
			or _game_over or not turn_manager.same_effect_context(revision) or generation != _dying_lifecycle_generation \
			or _dying_contexts.get(dying) != context or not _has_character_body(dying) or dying.is_dead() \
			or not _has_character_body(rescuer) or rescuer.is_dead() or rescuer.general_reset_revision != reset:
		return false
	var before = dying.hp
	dying.heal(rescuer.philipp_han_healing(amount, false))
	_history_event("skill", "%s 发动【下番】：弃置%d个番，%s回复%d点体力" % [
		rescuer.player_name, amount, dying.player_name, dying.hp - before], rescuer, [dying])
	_sync_all_ui()
	return true

func _rescue_options(rescuer: Player, dying: Player) -> Array[int]:
	var options: Array[int] = []
	if _game_over or rescuer == null or dying == null or not _has_character_body(rescuer) or not _has_character_body(dying):
		return options
	if not dying.is_dying() or rescuer.philipp_sealed or _is_kneeling(dying) or _is_kneeling(rescuer):
		return options
	# M2: rescue effects cannot cross mountain regions. This shared query
	# also gates post-choice validation and the actual payment entry point.
	if not _mountain_effect_reaches(_retained_effect_anchor(rescuer),dying): return options
	var target_unit = unit_registry.id_for(dying)
	if not target_unit.is_empty() and not fire_dragon_state.stealth_allows_target(target_unit, rescuer): return options
	if rescuer != dying and not rescuer.is_alive():
		return options
	if _dying_contexts.has(dying) and _dying_contexts[dying].stage != DyingContext.Stage.RESCUE:
		return options
	for sub in [CardData.CardSubType.PEACH, CardData.CardSubType.WINE]:
		var context = _dying_contexts.get(dying)
		if sub == CardData.CardSubType.PEACH and context != null and context.peter_peach_restricted \
			and rescuer != dying and rescuer != context.killer:
			continue
		if sub == CardData.CardSubType.WINE and rescuer != dying:
			continue
		if HandPayment.has_card(rescuer, sub):
			options.append(sub)
		if sub == CardData.CardSubType.PEACH and _can_pay_farming_peach(rescuer):
			options.append(RESCUE_FIELD_PEACH)
	if _can_offer_philipp_han_rescue(rescuer): options.append(RESCUE_HAN)
	if rescuer == dying and _egg_rescue_turns.get(dying) == rescuer and _has_fire_dragon_skill(rescuer) \
		and not _benny_has_skill_loss(rescuer, "火龙") and fire_dragon_state.can_heal(rescuer, rescuer, turn_manager.current_phase):
		options.append(RESCUE_EGG)
	return options

# 自救/救他人共用支付入口；确认时重验，不因过期选择丢牌或凭空治疗。
func _use_rescue_card(rescuer: Player, dying: Player, sub: int, action_out: Array = []) -> bool:
	if not _rescue_options(rescuer, dying).has(sub):
		return false
	if sub == RESCUE_EGG:
		var egg_allowed = func(): return _rescue_options(rescuer, dying).has(RESCUE_EGG)
		return await _spend_egg_to_heal(dying, egg_allowed)
	if sub == RESCUE_HAN: return await _pay_philipp_han_rescue(rescuer, dying)
	if sub == RESCUE_FIELD_PEACH:
		return await _pay_farming_peach(rescuer, dying, func(): return _rescue_options(rescuer, dying).has(RESCUE_FIELD_PEACH))
	var card = HandPayment.take_card(rescuer, sub)
	if card == null:
		return false
	deck.discard(card)
	var action = _record_card_action(rescuer, card, CardActionEvent.Kind.USE, true, false, [dying])
	var self_rescue_peach = rescuer == dying and sub == CardData.CardSubType.PEACH
	if await _before_heinrich_card_effect(action, action.sub_type, self_rescue_peach) == CHOICE_INVALID:
		_abandon_card_actions([action])
		return false
	if not _has_character_body(dying) or dying.is_dead():
		_complete_card_actions([action])
		return false
	var healed = 1
	if sub == CardData.CardSubType.PEACH:
		healed = _heal_with_staff(rescuer, dying)
	else:
		var before = dying.hp
		dying.heal(rescuer.paid_wine_strength())
		healed = dying.hp - before
	_update_debug("%s 对 %s 使用【%s】，回复 %d 点体力（%d/%d）" % [rescuer.player_name, dying.player_name, CardData.get_type_name(sub), healed, dying.hp, dying.max_hp])
	_complete_card_actions([action])
	if action.settlement_completed and sub == CardData.CardSubType.PEACH:
		action_out.append(action)
	if not _pending_steve_prep_learners.is_empty():
		await _flush_steve_prep_learners()
	_sync_all_ui()
	if sub == CardData.CardSubType.PEACH and rescuer.has_steve_learning() and dying.is_dying():
		await _maybe_steve_review_rescue_peach(rescuer, dying, action, action_out)
	return true

func _maybe_steve_review_rescue_peach(p: Player, dying: Player, prior: CardActionEvent, action_out: Array = []) -> bool:
	if _steve_review_in_progress or not prior.settlement_completed or prior.is_virtual \
			or not is_instance_valid(dying) or not dying.is_dying():
		return false
	var ledger = turn_manager.rounds
	var context: DyingContext = _dying_contexts.get(dying)
	if ledger == null or ledger.round_id <= 0 or context == null: return false
	var round_id = ledger.round_id
	var revision = turn_manager.get_context_revision()
	var generation = _dying_lifecycle_generation
	var reset = p.general_reset_revision
	var card = prior.card
	var current = func():
		var actor_ok = not p.is_dead() if p == dying else p.is_alive()
		var peter_ok = true if p == dying else (not context.peter_peach_restricted or p == context.killer)
		var target_unit = unit_registry.id_for(dying)
		var stealth_ok = true if target_unit.is_empty() else fire_dragon_state.stealth_allows_target(target_unit, p)
		return not _game_over and generation == _dying_lifecycle_generation \
			and turn_manager.same_effect_context(revision) and ledger == turn_manager.rounds \
			and round_id == ledger.round_id and p.general_reset_revision == reset \
			and _has_character_body(p) and _has_character_body(dying) and not dying.is_dead() \
			and actor_ok and peter_ok and stealth_ok and _mountain_effect_reaches(_retained_effect_anchor(p), dying) \
			and p.has_steve_learning() and not p.philipp_sealed and not _is_kneeling(p) \
			and _skill_active_for_turn(p, "复习") and _steve_review_is_outside_turn(p) \
			and p.steve_review_round != round_id and _dying_contexts.get(dying) == context
	var valid = func():
		return current.call() and dying.is_dying() and context.stage == DyingContext.Stage.RESCUE \
			and _egg_rescue_turns.get(dying) == p and deck.discard_top() == card
	if not valid.call(): return false
	var previous_input = _input_seat
	var answer := -1
	if _steve_review_override.is_valid():
		answer = await _steve_review_override.call(p, card, valid)
	elif _is_human(p):
		_set_input_player(p)
		var text = "【复习】是否使用弃牌堆顶的【桃】？" if p == dying else "【复习】是否对 %s 使用弃牌堆顶的【桃】？" % dying.player_name
		answer = await _show_choice_popup(text, ["复习并使用"], valid)
	else:
		var d_key = ActorIdentity.key_for(players, unit_registry, dying)
		answer = 0 if SteveUbPolicy.should_review_card(_ai_observation(p), card.sub_type, -1, int(d_key) if typeof(d_key) == TYPE_INT else -1, false) else -1
	if not _game_over and generation == _dying_lifecycle_generation:
		_input_seat = previous_input
	if answer != 0 or not valid.call(): return false
	return bool(await _run_confirmed_steve_review(_resolve_steve_rescue_peach_review.bind(p, dying, card, round_id, current, valid, action_out)))

func _resolve_steve_rescue_peach_review(p: Player, dying: Player, original: CardBase, round_id: int,
		current: Callable, valid: Callable, action_out: Array = []) -> bool:
	if await _check_christine_ei(p, "复习") != 0 or not valid.call(): return false
	var breath_discards: Array[CardBase] = []
	if await _check_tim_breath(p, "复习", [], Callable(), breath_discards) == CHOICE_INVALID or not current.call():
		return false
	var top = deck.discard_top()
	# UB-Q29: the Peach played by Breath may already have rescued Steve.
	if top == original:
		if not valid.call(): return false
	elif top == null or top.sub_type != CardData.CardSubType.PEACH or not breath_discards.has(top):
		return false
	if deck.take_discard_top(top) == null: return false
	p.steve_review_round = round_id
	_history_event("skill", "%s 发动【复习】" % p.player_name, p, [dying])
	deck.discard(top)
	var generation = _dying_lifecycle_generation
	var revision = turn_manager.get_context_revision()
	var action = _record_card_action(p, top, CardActionEvent.Kind.USE, false, false, [dying])
	if await _before_heinrich_card_effect(action, action.sub_type, p == dying and p.is_dying()) == CHOICE_INVALID or _game_over \
			or generation != _dying_lifecycle_generation or not turn_manager.same_effect_context(revision) \
			or not _has_character_body(p) or p.is_dead() or not _has_character_body(dying) or dying.is_dead():
		_abandon_card_actions([action])
		return false
	_heal_with_staff(p, dying)
	_complete_card_actions([action])
	if action.settlement_completed:
		action_out.append(action)
	if not _pending_steve_prep_learners.is_empty():
		await _flush_steve_prep_learners()
	_sync_all_ui()
	return true

# 兼容既有自救按钮/用例；不再有另一套支付逻辑。
func _use_dying_card(dying: Player, sub: CardData.CardSubType) -> bool:
	return await _use_rescue_card(dying, dying, sub)

func _run_rescue_round(dying: Player) -> int:
	if turn_manager == null or turn_manager.current_player_idx < 0 or turn_manager.current_player_idx >= players.size():
		return CHOICE_INVALID
	var generation = _dying_lifecycle_generation
	var revision = turn_manager.get_context_revision()
	var context = _dying_contexts.get(dying)
	var valid = func():
		return not _game_over and generation == _dying_lifecycle_generation and _has_character_body(dying) \
			and turn_manager.get_context_revision() == revision and _dying_contexts.get(dying) == context
	var order = _rescue_order_for_turn()
	var last_peach_action: CardActionEvent = null
	for rescuer in order:
		_egg_rescue_turns[dying] = rescuer
		if dying.is_dying() and not _game_over and last_peach_action != null and rescuer.has_steve_learning():
			var prior_peach = last_peach_action
			last_peach_action = null
			var reviewed_out: Array = []
			var reviewed_ok = await _maybe_steve_review_rescue_peach(rescuer, dying, prior_peach, reviewed_out)
			if not valid.call():
				_egg_rescue_turns.erase(dying)
				return CHOICE_INVALID
			if not reviewed_out.is_empty():
				last_peach_action = reviewed_out.back()
			if reviewed_ok:
				if await _await_hand_awakening(rescuer) == CHOICE_INVALID or not valid.call():
					_egg_rescue_turns.erase(dying)
					return CHOICE_INVALID
		while dying.is_dying() and not _game_over:
			var sub = await _ask_rescue_card(rescuer, dying)
			if sub == CHOICE_INVALID or not valid.call():
				_egg_rescue_turns.erase(dying)
				return CHOICE_INVALID
			var hp_before = dying.hp
			var rescue_actions: Array = []
			var used = await _use_rescue_card(rescuer, dying, sub, rescue_actions)
			if not valid.call():
				_egg_rescue_turns.erase(dying)
				return CHOICE_INVALID
			if not rescue_actions.is_empty():
				last_peach_action = rescue_actions.back()
			if not used or (dying.hp <= hp_before and sub != RESCUE_HAN):
				break # 本人可连续出牌；拒绝/无牌/过期选择则轮到下一人。
			# Q15/Q16: Peach has already healed; finish awakening/Corruption
			# before the next Peach, responder or original dying parent.
			if await _await_hand_awakening(rescuer) == CHOICE_INVALID or not valid.call():
				_egg_rescue_turns.erase(dying)
				return CHOICE_INVALID
		_egg_rescue_turns.erase(dying)
		if not dying.is_dying() or _game_over:
			break
	return 0 if valid.call() else CHOICE_INVALID

func _ask_rescue_card(rescuer: Player, dying: Player, initial_step: float = STEP_SECONDS) -> int:
	if _rescue_choice_pending.has(dying): return CHOICE_INVALID
	var options = _rescue_options(rescuer, dying)
	if options.is_empty() and rescuer == dying and not _is_human(rescuer) and _can_offer_jack_gang_rescue(dying):
		var generation = _dying_lifecycle_generation
		var revision = turn_manager.get_context_revision()
		var general = dying.general_reset_revision
		var reaction = await _draw_for_jack_gang(dying, true)
		if reaction == CHOICE_INVALID or generation != _dying_lifecycle_generation or _game_over \
				or revision != turn_manager.get_context_revision() or general != dying.general_reset_revision:
			return CHOICE_INVALID
		options = _rescue_options(rescuer, dying)
	var offer_empty_gang = options.is_empty() and rescuer == dying and _is_human(rescuer) and _can_offer_jack_gang_rescue(dying)
	if options.is_empty() and not offer_empty_gang:
		return -1
	_rescue_choice_serial += 1
	var owner = _rescue_choice_serial
	_rescue_choice_pending[dying] = owner
	var generation = _dying_lifecycle_generation
	var revision = turn_manager.get_context_revision()
	var context = _dying_contexts.get(dying)
	var gang_serial = context.jack_gang_rescue_serial if context != null else 0
	var dying_reset = dying.general_reset_revision
	var rescuer_reset = rescuer.general_reset_revision
	var snapshot = HandSelection.new(rescuer)
	var eggs = rescuer.fire_dragon_eggs
	var fields = [rescuer.farm_empty_fields, rescuer.farm_good_fields, rescuer.awakening_revision]
	var han = [rescuer.philipp_han_marks, rescuer.general_reset_revision]
	var current = func():
		return not _game_over and generation == _dying_lifecycle_generation \
			and _has_character_body(rescuer) and _has_character_body(dying) and not rescuer.is_dead() and not dying.is_dead() \
			and revision == turn_manager.get_context_revision() and _dying_contexts.get(dying) == context \
			and dying.general_reset_revision == dying_reset and rescuer.general_reset_revision == rescuer_reset \
			and _rescue_choice_pending.get(dying) == owner
	var valid = func():
		return current.call() and rescuer.hand == snapshot.hand and rescuer.determined_cards == snapshot.determined \
			and rescuer.fire_dragon_eggs == eggs \
			and (not options.has(RESCUE_HAN) or han == [rescuer.philipp_han_marks, rescuer.general_reset_revision]) \
			and (not options.has(RESCUE_FIELD_PEACH) or (fields == [rescuer.farm_empty_fields, rescuer.farm_good_fields, rescuer.awakening_revision] and _can_pay_farming_peach(rescuer)))
	var remaining = [initial_step]
	var selected = await _ask_rescue_card_pending(rescuer, dying, options, valid, initial_step, remaining)
	var retry = false
	var interrupted_by_gang = context != null and context.jack_gang_rescue_serial != gang_serial
	if not current.call(): selected = CHOICE_INVALID
	elif dying.is_alive(): selected = -1 # An ordinary external rescue completes without paying again.
	elif not valid.call():
		selected = CHOICE_INVALID
		retry = rescuer == dying and interrupted_by_gang
	if _rescue_choice_pending.get(dying) == owner: _rescue_choice_pending.erase(dying)
	if retry: return await _ask_rescue_card(rescuer, dying, remaining[0])
	if selected == CHOICE_INVALID: return CHOICE_INVALID
	return selected if _rescue_options(rescuer, dying).has(selected) else -1

func _ask_rescue_card_pending(rescuer: Player, dying: Player, options: Array[int], valid: Callable,
		initial_step: float = STEP_SECONDS, remaining: Array = []) -> int:
	var selected: int
	if rescuer == dying and rescuer == _local_player() and _dying_peach_override.is_valid():
		var reply = await _dying_peach_override.call()
		selected = CHOICE_INVALID if typeof(reply) == TYPE_INT and reply == CHOICE_INVALID else (CardData.CardSubType.PEACH if reply else -1)
	elif _rescue_choice_override.is_valid():
		selected = await _rescue_choice_override.call(rescuer, dying, options)
	elif not _is_human(rescuer):
		selected = await _choose_ai_response(rescuer, "rescue", options, {"target": ActorIdentity.key_for(players, unit_registry, dying)})
	else:
		var allowed = func():
			return valid.call() and dying.is_dying() and (not _rescue_options(rescuer, dying).is_empty() \
				or (rescuer == dying and _can_offer_jack_gang_rescue(dying)))
		_set_input_player(rescuer)
		selected = await _show_rescue_prompt(rescuer, dying, options, allowed, initial_step, remaining)
	return selected

# 保守 AI 策略，不是规则限制：自救；救公开同阵营者；不读取他人隐藏身份。
func _choose_ai_rescue(rescuer: Player, dying: Player, options: Array[int]) -> int:
	var view = _ai_observation(rescuer)
	view["response"] = {"target": ActorIdentity.key_for(players, unit_registry, dying)}
	return ResponsePolicy.choose(view, "rescue", options)

func _show_dying_prompt(dying: Player):
	var sub = await _ask_rescue_card(dying, dying)
	if sub != CHOICE_INVALID: await _use_rescue_card(dying, dying, sub)
	return sub

func _show_rescue_prompt(rescuer: Player, dying: Player, options: Array[int], allowed: Callable = Callable(),
		initial_step: float = STEP_SECONDS, remaining: Array = []) -> int:
	var answer = ChoicePromptAnswer.new()
	var overlay = ColorRect.new()
	overlay.name = "RescuePrompt"
	overlay.set_meta("rescue_target", dying)
	overlay.color = Color(0.3, 0.0, 0.0, 0.6)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 100

	var vbox = VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	overlay.add_child(vbox)

	var label = Label.new()
	label.text = "%s 处于濒死状态（体力 %d），是否救援？" % [dying.player_name, dying.hp]
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(1.0, 0.6, 0.4))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(500, 60)
	vbox.add_child(label)

	var hbox = HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 20)
	vbox.add_child(hbox)

	for sub in options:
		var button = Button.new()
		button.text = "弃蛋回复2体力" if sub == RESCUE_EGG else ("好田当桃（%d）" % rescuer.farm_good_fields if sub == RESCUE_FIELD_PEACH else "使用【%s】" % CardData.get_type_name(sub))
		if sub == RESCUE_HAN: button.text = "下番（%d番）" % rescuer.philipp_han_marks
		button.custom_minimum_size = Vector2(160, 44)
		button.pressed.connect(answer.submit.bind(sub))
		hbox.add_child(button)

	# 放弃按钮（独立一行，居中）
	var skip_btn = Button.new()
	skip_btn.text = "放弃"
	skip_btn.custom_minimum_size = Vector2(160, 44)
	skip_btn.modulate = Color(0.6, 0.6, 0.6)
	skip_btn.pressed.connect(answer.submit.bind(-1))
	vbox.add_child(skip_btn)

	return await _wait_choice_prompt(overlay, answer, allowed, true, initial_step, remaining)

func end_play_phase():
	if _game_over: return
	if turn_manager.current_phase == TurnManager.Phase.PLAY:
		_play_btn.visible = false
		_end_play_btn.visible = false
		_cancel_target_btn.visible = false
		_confirm_target_btn.visible = false
		_is_targeting = false
		_is_iron_chain_targeting = false
		_iron_chain_targets.clear()
		_is_multi_targeting = false
		_multi_targets.clear()
		_clear_spy_selection(); _clear_paipian_selection()
		_is_zhuangbi_targeting = false
		_zhuangbi_targets.clear()
		_is_campus_targeting = false
		_is_lanzhonghou_targeting = false
		_lanzhonghou_selected.clear()
		_lanzhonghou_pending.clear()
		_is_meiyong_targeting = false
		_yes_ah_active = false  # 【是~啊~】：结束出牌时清理未消费的激活标记
		_clear_pending_determined_card()
		turn_manager.advance_phase()

# ---- UI 回调 ----

func _has_play_menu_resource(p: Player) -> bool:
	return p.hand_size() > 0 or not p.determined_cards.is_empty() \
		or can_declare_basic(p, CardData.CardSubType.PEACH) or _can_use_yes_ah(p)

func _on_play_btn_pressed():
	if _game_over or turn_manager.current_phase != TurnManager.Phase.PLAY:
		return
	var p = _play_actor()
	if p.philipp_sealed: return
	if not _has_play_menu_resource(p):
		_update_debug("没有手牌了")
		return

	var selector = _selector_scene.instantiate()
	selector.player = p
	selector.attack_aoe_allowed = _can_use_attack_aoe(p)
	$UI.add_child(selector)
	if is_instance_valid(_jack_gang_btn) and _can_start_jack_gang(_local_player()): _jack_gang_btn.move_to_front()
	selector.confirmed.connect(_on_selector_confirmed)
	selector.cancelled.connect(_on_selector_cancelled)
	selector.determined_card_clicked.connect(_on_determined_card_clicked)
	game_over.connect(selector.queue_free.unbind(1), CONNECT_ONE_SHOT)

func _on_end_play_pressed():
	end_play_phase()

func _on_selector_confirmed(sub: CardData.CardSubType):
	if _game_over: return
	var generation = _dying_lifecycle_generation
	var revision = turn_manager.get_context_revision()
	_clear_pending_determined_card()
	_reveal_ask_pending = true
	await play_card(sub)
	if generation != _dying_lifecycle_generation or revision != turn_manager.get_context_revision(): return
	# 【苕】任意玩家行动后询问是否明置
	await _maybe_ask_reveal()

func _on_selector_cancelled():
	if _game_over: return
	_update_debug("取消出牌")

func _on_determined_card_clicked(card: CardBase):
	if _game_over or turn_manager.current_phase != TurnManager.Phase.PLAY:
		return
	var p = _play_actor()
	if not _is_human(p) or not p.determined_cards.has(card):
		_update_debug("所选的已确定牌已不在当前玩家牌区")
		return
	_pending_determined_card = card
	var generation = _dying_lifecycle_generation
	var revision = turn_manager.get_context_revision()
	_reveal_ask_pending = true
	await play_card(card.sub_type)
	if generation != _dying_lifecycle_generation or revision != turn_manager.get_context_revision(): return
	# 目标选择期间继续保留原对象；即时牌、非法牌和完成结算均在这里收口残留状态。
	if not _is_targeting and not _is_multi_targeting and not _is_iron_chain_targeting:
		_clear_pending_determined_card()
	await _maybe_ask_reveal()

# ============================
#  玩家面板点击 → 目标选择 or 详情
# ============================

func _on_player_panel_click(event: InputEvent, panel: Control):
	if _game_over: return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var player: Player = panel.get_meta("player")
		if not player:
			return

		# 方天画戟多目标模式：点击头像 toggle 目标
		if _is_multi_targeting:
			_on_multi_target_click(player)
			return

		if _is_spy_targeting:
			_on_spy_target_click(player)
			return
		if _is_paipian_targeting:
			_on_paipian_target_click(player)
			return

		# 【装逼】目标选择：点击头像 toggle
		if _is_zhuangbi_targeting:
			_on_zhuangbi_target_click(player)
			return

		# 【校园霸主】目标选择：点击头像选目标（单选，点击即执行）
		if _is_campus_targeting:
			_on_campus_target_click(player)
			return

		# 【神速】选项1 杀目标选择：点击头像选目标（单选，点击即执行）
		if _is_shensu_targeting:
			_on_shensu_target_click(player)
			return

		# 【Gay】回复目标选择：点击头像选目标（单选）
		if _is_gay_targeting:
			_on_gay_target_click(player)
			return

		# 【没用】角色选择：点击头像选择/取消（选满 2 名进入区域选择）
		if _is_lanzhonghou_targeting:
			_on_lanzhonghou_target_click(player)
			return

		# 【烂忠厚】目标选择：点击头像选目标（单选）
		if _is_meiyong_targeting:
			_on_meiyong_target_click(player)
			return

		# 【贤者的加护】拼点目标选择：点击头像选拼点对象
		if _is_sage_targeting:
			_on_sage_target_click(player)
			return

		# 铁索连环选择模式：点击角色头像选目标（可含自己）
		if _is_iron_chain_targeting:
			_on_iron_chain_target_click(player)
			return

		# 目标选择模式：点击头像选目标
		if _is_targeting:
			_on_target_click(player)
			return

		# 普通模式：打开详情
		_open_player_detail(player)

# 目标选择模式下的点击处理
func _on_target_click(target: Player):
	if not _is_targeting or _card_target_confirm_owner == _card_target_generation: return
	if turn_manager.get_play_actor_idx() < 0 or turn_manager.get_play_actor_idx() >= players.size(): return
	var attacker = _play_actor()
	if not _can_use_play_skill(attacker): return
	if _selecting_strike_targets():
		if not _get_strike_targets(attacker).has(target): return
	elif not _has_character_body(target) or not _can_target_body(attacker, target): return

	if target == attacker:
		_update_debug("不能选择自己作为目标")
		return

	if not target.is_alive():
		_update_debug("目标已阵亡")
		return

	# 【下跪】：下跪状态不会成为任何效果的目标
	if _is_kneeling(target):
		_update_debug("%s 处于【下跪】状态，不能成为目标！" % target.player_name)
		return

	# 【藤甲】：你不能成为【杀】的目标（判定在距离检查之前，青釭剑不例外）
	var is_strike_target = _targeting_card_sub == CardData.CardSubType.STRIKE \
			or _targeting_card_sub == CardData.CardSubType.FIRE_STRIKE \
			or _targeting_card_sub == CardData.CardSubType.THUNDER_STRIKE
	if is_strike_target and target.effective_armor() == CardData.CardSubType.TENGJIA:
		_update_debug("%s 的【藤甲】：不能成为【杀】的目标！" % target.player_name)
		return
	# 【觉醒】选择1：不能成为【杀】的目标（目标选择层面免疫，青釭剑不例外）
	if is_strike_target and _awake_blocks(target, 1):
		_update_debug("%s 的【觉醒】：不能成为【杀】的目标！" % target.player_name)
		return
	# 【裸奔】：凯文·罗本装备区无装备时不能成为【杀】的目标（判定在距离检查之前）
	if is_strike_target and _is_bare_running(target):
		_update_debug("%s 的【裸奔】：装备区没有装备，不能成为【杀】的目标！" % target.player_name)
		return

	# 【战旗】：你不能成为【决斗】的目标
	if _targeting_card_sub == CardData.CardSubType.DUEL and target.effective_armor() == CardData.CardSubType.ZHANQI:
		_update_debug("%s 的【战旗】：不能成为【决斗】的目标！" % target.player_name)
		return
	# 【觉醒】选择2：不能成为【决斗】的目标
	if _targeting_card_sub == CardData.CardSubType.DUEL and _awake_blocks(target, 2):
		_update_debug("%s 的【觉醒】：不能成为【决斗】的目标！" % target.player_name)
		return

	# 检查攻击距离（过河拆桥/乐不思蜀不受距离限制；麒麟弓杀无距离限制；兵粮限距离1由目标列表保证；决斗限距离2）
	var no_distance_sub_types = [
		CardData.CardSubType.DISMANTLE,
		CardData.CardSubType.INDULGENCE,
		CardData.CardSubType.BORROWED_SWORD,
	]
	var qiling_bow = is_strike_target and attacker.effective_weapon() == CardData.CardSubType.QILING_BOW
	# 【决斗】距离限制 2（含马修正）：与杀的距离规则一致，只是上限为 2
	var duel_in_range = _targeting_card_sub == CardData.CardSubType.DUEL and attacker.attack_distance_to(target) <= _duel_max_distance(attacker)
	# 【霸王】（杰基·斯特朗）：你的【决斗】无距离限制
	var jacqui_duel_free = _targeting_card_sub == CardData.CardSubType.DUEL and _has_duel_overlord(attacker)
	if not no_distance_sub_types.has(_targeting_card_sub) and not qiling_bow and not duel_in_range and not jacqui_duel_free and not attacker.can_attack(target):
		var dist = attacker.attack_distance_to(target)
		if _targeting_card_sub == CardData.CardSubType.DUEL:
			_update_debug("%s 距离 %s 为 %d，超出决斗距离 2！请选择其他目标" % [attacker.player_name, target.player_name, dist])
		else:
			_update_debug("%s 距离 %s 为 %d，超出攻击距离 1！请选择其他目标" % [attacker.player_name, target.player_name, dist])
		return

	if _targeting_card_sub in TARGET_TRICKS and not get_trick_targets(attacker, _targeting_card_sub).has(target):
		return
	# 目标有效 → 确认弹窗
	var generation = _card_target_generation
	var revision = turn_manager.get_context_revision()
	var selected_sub = _targeting_card_sub
	var pending_card = _pending_determined_card
	var borrowed_weapon = _equipment_resource_for_pick(target, "weapon") if selected_sub == CardData.CardSubType.BORROWED_SWORD else null
	var valid = func():
		return _can_use_play_skill(attacker) and generation == _card_target_generation \
			and revision == turn_manager.get_context_revision() and _is_targeting \
			and _targeting_card_sub == selected_sub and _pending_determined_card == pending_card \
			and (_has_damage_target_body(target) if is_strike_target else _has_character_body(target)) and target.is_alive() and not _is_kneeling(target) \
			and (not is_strike_target or _get_strike_targets(attacker).has(target)) \
			and (selected_sub not in TARGET_TRICKS or get_trick_targets(attacker, selected_sub).has(target)) \
			and (selected_sub != CardData.CardSubType.BORROWED_SWORD or _equipment_resource_for_pick(target, "weapon") == borrowed_weapon)
	_card_target_confirm_owner = generation
	_set_input_player(attacker)
	var confirmed = await _show_target_confirm(attacker.player_name, target.player_name, selected_sub, valid)
	if _card_target_confirm_owner == generation: _card_target_confirm_owner = -1
	if confirmed == CHOICE_INVALID or not valid.call():
		_clear_invalid_card_targeting(generation)
		return
	if confirmed == 0:
		_update_debug("取消对 %s 出牌" % target.player_name)
		return  # 继续目标选择模式

	# 确认 → 执行
	_is_targeting = false
	_cancel_target_btn.visible = false
	_reveal_ask_pending = true
	await execute_card_on_target(target, selected_sub)
	if generation != _card_target_generation: return
	_clear_pending_determined_card()
	_targeting_card_sub = -1
	# 【苕】任意玩家行动后询问是否明置
	if await _maybe_ask_reveal() == CHOICE_INVALID: return
	# 恢复出牌按钮
	_restore_play_skill_buttons()

# 只清理本次失效选择；取消后已重开的新选择不受旧协程影响。
func _clear_invalid_card_targeting(generation: int):
	if generation != _card_target_generation: return
	_card_target_generation += 1
	_is_targeting = false
	_is_iron_chain_targeting = false
	_targeting_card_sub = -1
	_iron_chain_targets.clear()
	_clear_pending_determined_card()
	_cancel_target_btn.visible = false
	_restore_play_skill_buttons()

# ============================
#  详情弹窗
# ============================

func _open_player_detail(player: Player):
	for child in _detail_popup_root.get_children():
		child.queue_free()

	_detail_popup_root.visible = true
	var popup = PlayerDetailPopup.create(_detail_popup_root, player, player.wine_attack_bonus(), _local_player(), _mountain_rules_enabled and player == _local_player(), _david_rules_enabled, _paipian_rules_enabled, _spy_rules_enabled, _can_use_sally_turn_skill(player))
	popup.equip_clicked.connect(_on_detail_equip_clicked.bind(player))
	popup.skill_clicked.connect(_on_detail_skill_clicked.bind(player))
	popup.tree_exited.connect(_on_detail_popup_closed)

func _on_detail_popup_closed():
	if _detail_popup_root.get_child_count() == 0:
		_detail_popup_root.visible = false

# ============================
#  【下跪】限定技（布鲁斯·萨维奇）
# ============================

# 详情弹窗技能点击：目前有【下跪】（布鲁斯·萨维奇）/【苕】（安普提·斯丢皮得）/【装逼】（史蒂芬·彼特先斯）/【校园霸主】（杰基·斯特朗）可交互
func _on_detail_skill_clicked(skill_key: String, owner_player: Player):
	if owner_player != _local_player(): return
	if skill_key == "科学演讲":
		for child in _detail_popup_root.get_children(): child.queue_free()
		_detail_popup_root.hide()
		await _perform_benny_speech(owner_player)
		return
	if skill_key == "惩罚游戏":
		await _perform_tim_penalty(owner_player)
		return
	if skill_key == "信徒":
		await _perform_benny_follower(owner_player)
		return
	if skill_key == "九莲宝灯":
		await _perform_philipp_lantern(owner_player)
		return
	if skill_key == "下番":
		await _open_philipp_han_play_choice(owner_player)
		return
	if skill_key == "篮球":
		await _open_tony_basketball_play_choice(owner_player)
		return
	if skill_key == "篮球比赛":
		await _perform_basketball_match(owner_player)
		return
	if skill_key in ["抽烟","肺部手术"]:
		await _perform_sally_smoking(owner_player,skill_key == "肺部手术")
		return
	if skill_key == "女人":
		await _perform_sally_woman(owner_player)
		return
	if skill_key == "姐贵":
		await _perform_jiegui_discard(owner_player)
		return
	if skill_key == "做好事":
		await _perform_good_deed(owner_player)
		return
	if skill_key == "间谍":
		_on_spy_skill_clicked(owner_player)
		return
	if skill_key == "拍片":
		_on_paipian_skill_clicked(owner_player)
		return
	if skill_key == "种田":
		await _activate_farming_upgrade(owner_player)
		return
	if skill_key == "护山":
		await _activate_hushan(owner_player)
		return
	if skill_key == "移山":
		await _activate_yishan(owner_player)
		return
	if skill_key == "聚山":
		await _activate_jushan(owner_player)
		return
	if skill_key == "苕":
		await _on_sao_skill_clicked(owner_player)
		return
	if skill_key == "装逼":
		await _on_zhuangbi_skill_clicked(owner_player)
		return
	if skill_key == "校园霸主":
		await _on_campus_skill_clicked(owner_player)
		return
	if skill_key == "Gay":
		await _on_gay_skill_clicked(owner_player)
		return
	if skill_key == "没用":
		await _on_lanzhonghou_skill_clicked(owner_player)
		return
	if skill_key != "下跪":
		return
	await _on_kneel_skill_clicked(owner_player)

func _on_kneel_skill_clicked(owner_player: Player) -> void:
	var p = _local_player()
	if owner_player != p or not _is_human(p):
		_update_debug("只能对自己使用【下跪】")
		return
	if not p.has_kneel_skill():
		return
	if _game_over or p.is_dead() or _kneel_execution_owner != -1:
		return
	_kneel_execution_generation += 1
	var owner = _kneel_execution_generation
	_kneel_execution_owner = owner
	var revision = turn_manager.get_context_revision()
	await _execute_kneel_pending(p, owner)
	if _kneel_execution_owner == owner:
		_kneel_execution_owner = -1
		if not _game_over and turn_manager.same_effect_context(revision):
			_restore_input_owner()

func _execute_kneel_pending(p: Player, owner: int) -> void:
	var revision = turn_manager.get_context_revision()
	var original_kneeling = p.kneeling
	var original_used = p.kneel_used
	var valid = func():
		return _kneel_execution_owner == owner and _kneel_execution_generation == owner \
			and not _game_over and _has_character_body(p) and players[p.seat_index] == p and not p.is_dead() \
			and revision == turn_manager.get_context_revision() \
			and p.kneeling == original_kneeling and p.kneel_used == original_used \
			and (_can_release_kneel(p) if original_kneeling else _kneel_conditions_met(p))

	# 限定技已使用（当前未下跪）→ 技能灰色，点击提示
	if p.kneel_used and not p.kneeling:
		_show_toast("限定技已使用")
		return

	# 下跪状态中 → 询问是否解除（任意时刻）
	if p.kneeling:
		_set_input_player(p)
		var cancel = await _show_kneel_confirm("是否解除【下跪】状态？", "解除", "保持", valid)
		if cancel == 1 and valid.call():
			p.kneeling = false
			p.steve_kneel_relearn_window = false
			_public_result("%s 解除了【下跪】状态" % p.player_name)
			_sync_all_ui()
			_refresh_detail_popup()
			await _learn_steve_skill(p, "下跪")
		return

	# 未使用：检查发动条件（回合外 + 没有手牌 + 已经受伤）
	if not _kneel_conditions_met(p):
		if turn_manager.current_player_idx == p.seat_index:
			_show_toast("【下跪】只能在你的回合外发动")
		elif p.hand_size() > 0:
			_show_toast("【下跪】发动条件：没有手牌")
		else:
			_show_toast("【下跪】发动条件：已经受伤（体力小于上限）")
		return
	_set_input_player(p)
	var ok = await _show_kneel_confirm("是否发动【下跪】？\n（下跪状态：不会成为任何效果的目标，无法使用或打出任何牌，手牌上限固定为 5）", "发动", "取消", valid)
	if ok == 1 and valid.call():
		await _run_steve_borrowed_effect(p, "下跪", _commit_kneel.bind(p, valid))

func _commit_kneel(p: Player, valid: Callable) -> void:
	if await _learn_steve_skill(p, "下跪") == CHOICE_INVALID or not valid.call(): return
	var generation = _dying_lifecycle_generation
	var reset = p.general_reset_revision
	p.kneel_used = true
	if await _check_tim_breath(p, "下跪", []) == CHOICE_INVALID: return
	if _game_over or generation != _dying_lifecycle_generation or not _has_character_body(p) \
			or p.is_dead() or p.general_reset_revision != reset or p.kneeling: return
	p.kneeling = true
	_public_result("%s 发动【下跪】！进入下跪状态（不会成为任何效果的目标，无法使用或打出任何牌，手牌上限固定为 5）" % p.player_name)
	_sync_all_ui()
	_refresh_detail_popup()

# 【下跪】确认弹窗（发动 / 解除）：1=确认，0=主动拒绝，-2=技术失效。
func _show_kneel_confirm(question: String, yes_text: String, no_text: String, allowed: Callable = Callable()) -> int:
	if _game_over or (allowed.is_valid() and not allowed.call()): return CHOICE_INVALID
	if _kneel_override.is_valid():
		var reply = await _kneel_override.call()
		if (allowed.is_valid() and not allowed.call()) or (typeof(reply) == TYPE_INT and reply == CHOICE_INVALID): return CHOICE_INVALID
		return 1 if reply else 0
	var answer = ChoicePromptAnswer.new()

	var overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.55)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 100

	var vbox = VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	overlay.add_child(vbox)

	var label = Label.new()
	label.text = question
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(1, 0.9, 0.7))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(600, 80)
	vbox.add_child(label)

	var hbox = HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 20)
	vbox.add_child(hbox)

	var yes_btn = Button.new()
	yes_btn.text = yes_text
	yes_btn.custom_minimum_size = Vector2(160, 44)
	hbox.add_child(yes_btn)

	var no_btn = Button.new()
	no_btn.text = no_text
	no_btn.custom_minimum_size = Vector2(160, 44)
	no_btn.modulate = Color(0.7, 0.7, 0.7)
	hbox.add_child(no_btn)

	yes_btn.pressed.connect(func():
		answer.submit(1)
	, CONNECT_ONE_SHOT)
	no_btn.pressed.connect(func():
		answer.submit(0)
	, CONNECT_ONE_SHOT)

	return await _wait_choice_prompt(overlay, answer, allowed, false)

# 刷新详情弹窗（下跪发动/解除后技能颜色、状态区更新）
func _refresh_detail_popup():
	if _detail_popup_root.get_child_count() > 0:
		var popup = _detail_popup_root.get_child(0)
		if popup is PlayerDetailPopup:
			popup.refresh()

# 短提示（居中浮层，2 秒后淡出）：限定技已使用 / 发动条件不满足等
func _show_toast(msg: String):
	if _toast_label == null:
		_toast_label = Label.new()
		_toast_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_toast_label.add_theme_font_size_override("font_size", 22)
		_toast_label.add_theme_color_override("font_color", Color(1, 0.85, 0.5))
		_toast_label.z_index = 200
		_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		$UI.add_child(_toast_label)
	_toast_label.text = msg
	_toast_label.modulate = Color(1, 1, 1, 1)
	_toast_remaining = 2.0

# ============================
#  UI 同步
# ============================

func _layout_player_panels():
	if _seat_board == null: return
	var geometry = SeatLayout.rectangles(player_count, _seat_board.size)
	var order: Array[int] = []
	if not players.is_empty():
		for p in _spatial_from(players[0]):
			if p.seat_index != 0: order.append(p.seat_index)
	for slot in _player_positions:
		var seat = int(slot.get_meta("seat"))
		var visual = order.find(seat) + 1 if order.has(seat) else seat
		var rectangle: Rect2 = geometry.get(visual, Rect2())
		slot.position = rectangle.position
		slot.size = rectangle.size

func _sync_all_ui():
	# 【觉醒】（史蒂芬·彼特先斯）：手牌为 0 时立即自动觉醒（觉醒技）
	_check_awaken_trigger()
	_sync_unit_board()
	_update_player_panel(_self_info_panel, _local_player())

	for i in _other_player_panels.size():
		var seat = i + 1
		if seat < players.size() and i < _other_player_panels.size():
			_update_player_panel(_other_player_panels[i], players[seat])

	var play_actor = _play_actor()
	var my_turn = _is_human(play_actor)
	if my_turn and turn_manager.current_phase == TurnManager.Phase.PLAY:
		_play_btn.disabled = not _has_play_menu_resource(play_actor) or _is_kneeling(play_actor) or play_actor.philipp_sealed
	else:
		_play_btn.disabled = true
	var human_play = _play_btn.visible and my_turn
	_egg_heal_btn.visible = human_play and _can_play_egg(play_actor)
	_egg_heal_btn.disabled = _egg_heal_pending
	_summon_dragon_btn.visible = human_play and _can_summon_dragon(play_actor)
	_summon_dragon_btn.disabled = not _summon_dragon_pending.is_empty()
	_roar_btn.visible = human_play and not _roar_options(play_actor).is_empty()
	_roar_btn.disabled = _roar_pending
	_basketball_strike_btn.visible = human_play and _can_use_basketball_strike(play_actor)
	_basketball_strike_btn.disabled = _play_skill_execution_busy()

func _process(delta: float):
	if is_instance_valid(_jack_gang_btn):
		var local_p = _local_player() if not players.is_empty() else null
		var show_gang = turn_manager != null and local_p != null and local_p.has_jack_gang() and _can_start_jack_gang(local_p)
		if show_gang and not _jack_gang_btn.visible: _jack_gang_btn.move_to_front()
		_jack_gang_btn.visible = show_gang
	if is_instance_valid(_benny_order_btn):
		_benny_order_btn.visible = turn_manager != null and not players.is_empty() and _can_open_benny_strike_order(_local_player())
	if turn_manager != null and not players.is_empty(): _sync_unit_board()
	if is_instance_valid(_egg_heal_btn) and turn_manager != null and not players.is_empty():
		var p_actor = _play_actor()
		var h_play = not _game_over and _play_btn.visible and _is_human(p_actor)
		_egg_heal_btn.visible = h_play and _can_play_egg(p_actor)
		_summon_dragon_btn.visible = h_play and _can_summon_dragon(p_actor)
		_roar_btn.visible = h_play and not _roar_options(p_actor).is_empty()
		_basketball_strike_btn.visible = h_play and _can_use_basketball_strike(p_actor)
		_basketball_strike_btn.disabled = _play_skill_execution_busy()
	# 倒计时：先扣每步 30 秒，耗尽后扣整局储备；储备也耗尽才超时
	if _countdown_active:
		_step_remaining -= delta
		if _step_remaining <= 0.0:
			_bank_remaining += _step_remaining
			_step_remaining = 0.0
			if _bank_remaining <= 0.0:
				_countdown_active = false
				if not _countdown_label.text.is_empty(): _countdown_label.text = ""
				var cb = _countdown_on_timeout
				_countdown_on_timeout = Callable()
				if cb.is_valid():
					cb.call()
				return
		_update_countdown_label()
	# 实时日志 5 秒后消失
	if _log_remaining > 0.0:
		_log_remaining -= delta
		if _log_remaining <= 0.0 and not _log_label.text.is_empty():
			_log_label.text = ""
	# 短提示淡出
	if _toast_remaining > 0.0:
		_toast_remaining -= delta
		if _toast_remaining <= 0.0 and _toast_label != null:
			_toast_label.modulate = Color(1, 1, 1, 0)

func _sync_unit_board():
	if unit_registry.active_units().is_empty():
		if is_instance_valid(_native_unit_board):
			_native_unit_board.visible = false
		return
	if not is_instance_valid(_native_unit_board):
		_native_unit_board = NativeUnitBoard.new()
		$UI.add_child(_native_unit_board)
	_native_unit_board.refresh(self)

# ============================
#  倒计时 / 提示句 / 实时日志
# ============================

# 中间提示句：只显示当前正在倒计时的内容（阶段 / 等待谁响应）
func _set_status_line(msg: String):
	if _debug_label.text != msg: _debug_label.text = msg
	_set_label_font_color(_debug_label, Color(1, 1, 1, 0.7))

# 根据当前回合状态刷新提示句（并启动/停止对应倒计时）
func _refresh_status_line():
	# A LAN response may belong to a different seat; do not replace its timer
	# with the current turn owner's play timer while an outer prompt is pending.
	if lan_enabled and not _choice_prompt_stack.is_empty(): return
	if _game_over:
		_halt_countdown()
		_set_status_line("游戏已结束")
		return
	var pid = turn_manager.get_play_actor_idx()
	if pid >= players.size():
		return
	var pname = players[pid].player_name
	if _play_actor() != null: pname = _play_actor().player_name
	_halt_countdown()
	match turn_manager.current_phase:
		TurnManager.Phase.PLAY:
			if _is_human(_play_actor()):
				_start_play_countdown()
			else:
				_set_status_line("%s 出牌阶段" % pname)
		TurnManager.Phase.DISCARD:
			_set_status_line("%s 弃牌阶段" % pname)
		TurnManager.Phase.END:
			_set_status_line("%s 回合结束" % pname)
		_:
			_set_status_line("%s 回合" % pname)

# 出牌阶段倒计时：每次成功出牌重置每步 30 秒（整局储备不重置），超时自动结束出牌
func _start_play_countdown(initial_step: float = STEP_SECONDS):
	var controller = ActorIdentity.controller(players, unit_registry, _play_actor())
	if controller != null: _select_time_bank(controller.seat_index)
	_halt_countdown()
	_set_status_line("%s 出牌阶段" % _play_actor().player_name)
	_step_remaining = initial_step
	_countdown_active = true
	var generation = _countdown_generation
	_countdown_on_timeout = func():
		if generation == _countdown_generation: end_play_phase()
	_update_countdown_label()

# 响应弹窗倒计时：超时自动放弃（关闭弹窗并发出对应信号）
func _start_response_countdown(overlay: Control, who: String, on_timeout: Callable):
	_halt_countdown()
	_set_status_line("等待 %s 响应" % who)
	_step_remaining = STEP_SECONDS
	_countdown_active = true
	_countdown_on_timeout = func():
		overlay.queue_free()
		on_timeout.call()
	_update_countdown_label()

# 出牌阶段成功打出一张牌后重置每步倒计时（仅玩家0出牌阶段且倒计时运行中）
func _reset_play_countdown_if_p0():
	if lan_enabled and not _choice_prompt_stack.is_empty(): return
	if _is_human(_play_actor()) and turn_manager.current_phase == TurnManager.Phase.PLAY and _countdown_active:
		_start_play_countdown()

# 停止倒计时并恢复阶段提示（响应结束后回到当前阶段状态）
func _stop_countdown():
	_halt_countdown()
	_refresh_status_line()

func _halt_countdown():
	_countdown_generation += 1
	_countdown_active = false
	_countdown_on_timeout = Callable()
	_step_remaining = 0.0
	if not _countdown_label.text.is_empty(): _countdown_label.text = ""
	_countdown_display_state = ""

func _update_countdown_label():
	# 显示总剩余 = 本步 + 整局储备
	var total = _step_remaining + _bank_remaining
	var secs = ceili(total)
	var low = secs <= 10 or _bank_remaining <= 5.0
	var display_state = "%d/%s" % [secs, str(low)]
	if _countdown_display_state == display_state: return
	_countdown_display_state = display_state
	_countdown_label.text = "⏳ %d 秒" % secs
	if low:
		_countdown_label.add_theme_color_override("font_color", Color(1, 0.4, 0.4))
	else:
		_countdown_label.add_theme_color_override("font_color", Color(0.95, 0.9, 0.5))

func _update_debug(msg: String, color: Color = Color(1, 1, 1, 0.55)):
	# 实时日志：显示在提示句上方，5 秒后消失或被新内容替换（可传颜色：拼点结果按胜负着色）
	if _log_label.text != msg: _log_label.text = msg
	_set_label_font_color(_log_label, color)
	_log_remaining = 5.0
	print("[Game] ", msg)

# 原文字/颜色不变时避免重复发主题通知；不跳过UI状态更新或计时。
func _set_label_font_color(label: Label, color: Color):
	if not label.has_theme_color_override("font_color") or label.get_theme_color("font_color") != color:
		label.add_theme_color_override("font_color", color)
