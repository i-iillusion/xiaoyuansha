# ============================================================
# Player.gd — 玩家数据模型
# 管理体力、手牌、装备、攻击距离等状态
# ============================================================
class_name Player
extends Node

signal hp_changed(new_hp: int)
signal hp_lost()
signal hand_updated()
signal math_cards_released(cards: Array)

@export var player_name: String = "玩家"
@export var max_hp: int = 4
# 身份层由模式/身份转换入口维护；不属于武将牌开局快照。
# 只调整上限，不隐含回复体力。身份转换对当前体力的处理在H03单独结算。
var identity_max_hp_bonus: int = 0:
	set(value):
		max_hp += value - identity_max_hp_bonus
		identity_max_hp_bonus = value
@export var identity: String = "主公"   # 主公 / 忠臣 / 反贼 / 内奸
# 身份是否已公开：主公开局公开；其余角色阵亡（翻开身份）后公开
var identity_revealed: bool = false

# 武将（以同学为原型）：默认稻草人（5 血无技能）
var general_name: String = "稻草人"

# I05f-1: testable server capability until Heinrich opens in the roster.
var heinrich_homophobia_enabled := false
var philipp_lantern_enabled := false
# External status survives a general-card reset. The room owns its expiry.
var philipp_sealed := false

# I05i capability and general-card form.
var nathaniel_enabled := false
var nathaniel_slim := false
var nathaniel_extra_draw := false
var nathaniel_gain_weight_after_draw := -1
var nathaniel_wine_loss_turn := -1
var nathaniel_wine_rescue_pending := false
var nathaniel_auto_wine_bonus := 0

# I05j capability and general-card state. Enables only in the private fixture until opening.
var jack_angle_enabled := false
var jack_prestige := 0
var jack_revenge_source_id := 0
var jack_gang_serial := 0
var benny_slander_enabled := false
var benny_follower_enabled := false
var benny_dodge_order_serial := 0
var _benny_damage_counts: Dictionary = {}

func has_benny_follower_skill() -> bool:
	return not is_dead() and not unit_disappeared \
		and ((benny_follower_enabled and has_general_skill("本尼·康绸尔")) or has_steve_borrowed_skill("信徒"))

func has_benny_speech_skill() -> bool:
	return not is_dead() and not unit_disappeared \
		and ((benny_follower_enabled and has_general_skill("本尼·康绸尔")) or has_steve_borrowed_skill("科学演讲"))

func has_benny_slander() -> bool:
	return not is_dead() and not unit_disappeared \
		and ((benny_slander_enabled and has_general_skill("本尼·康绸尔")) or has_steve_borrowed_skill("恶意中伤他人"))

func benny_damage_count(target: Player) -> int:
	return int(_benny_damage_counts.get(target.get_instance_id(), 0))

func note_benny_damage_to(target: Player) -> void:
	var records_for_study = steve_learning_enabled and general_name == "史蒂夫·UB" and not is_dead() and not unit_disappeared
	if not has_benny_slander() and not records_for_study: return
	var count = benny_damage_count(target)
	if count >= 2: return
	# Keep the opening snapshot intact for Sage restoration.
	_benny_damage_counts = _benny_damage_counts.duplicate()
	_benny_damage_counts[target.get_instance_id()] = count + 1

func consume_benny_slander(target: Player) -> bool:
	if not has_benny_slander() or benny_damage_count(target) < 2: return false
	_benny_damage_counts = _benny_damage_counts.duplicate()
	_benny_damage_counts.erase(target.get_instance_id())
	return true

func has_jack_speak_up() -> bool:
	return not is_dead() and not unit_disappeared \
		and ((jack_angle_enabled and has_general_skill("杰克·安格")) or has_steve_borrowed_skill("出头"))

func has_jack_revenge() -> bool:
	return not is_dead() and not unit_disappeared \
		and ((jack_angle_enabled and has_general_skill("杰克·安格")) or has_steve_borrowed_skill("复仇"))

func has_jack_gang() -> bool:
	return not is_dead() and not unit_disappeared \
		and ((jack_angle_enabled and has_general_skill("杰克·安格")) or has_steve_borrowed_skill("杠"))

func has_jack_angle_skills() -> bool:
	return jack_angle_enabled and has_general_skill("杰克·安格") and not is_dead() and not unit_disappeared

var steve_native_nathaniel_form: int = 0

func has_nathaniel_skills() -> bool:
	return nathaniel_enabled and has_general_skill("纳撒尼尔·艾尔可霍") and not is_dead() and not unit_disappeared

func has_nathaniel_diet() -> bool:
	return not is_dead() and not unit_disappeared \
		and ((has_nathaniel_skills() and not nathaniel_slim) \
			or (has_steve_learning() and steve_native_nathaniel_form == 2) \
			or has_steve_borrowed_skill("减肥"))

func has_nathaniel_diet_success() -> bool:
	return not is_dead() and not unit_disappeared \
		and ((has_nathaniel_skills() and not nathaniel_slim) \
			or (has_steve_learning() and steve_native_nathaniel_form == 2) \
			or has_steve_borrowed_skill("减肥成功"))

func has_nathaniel_roulin() -> bool:
	return not is_dead() and not unit_disappeared \
		and (has_nathaniel_skills() or has_steve_borrowed_skill("肉林"))

func has_nathaniel_jiuchi() -> bool:
	return not is_dead() and not unit_disappeared \
		and (has_nathaniel_skills() or has_steve_borrowed_skill("酒池"))

func has_nathaniel_yingzi() -> bool:
	return not is_dead() and not unit_disappeared \
		and ((has_nathaniel_skills() and nathaniel_slim) \
			or (has_steve_learning() and steve_native_nathaniel_form == 1) \
			or has_steve_yingzi(YingziVersion.NATHANIEL))

func has_nathaniel_gain_weight() -> bool:
	return not is_dead() and not unit_disappeared \
		and ((has_nathaniel_skills() and nathaniel_slim) \
			or (has_steve_learning() and steve_native_nathaniel_form == 1) \
			or has_steve_borrowed_skill("增肥"))

func has_nathaniel_form_or_loss_watch() -> bool:
	return has_nathaniel_roulin() or has_nathaniel_jiuchi() or has_nathaniel_diet_success() or has_nathaniel_gain_weight()

var steve_learning_enabled := false
var steve_learned_skill := ""
enum YingziVersion { NONE, BILL, NATHANIEL }
var steve_yingzi_version: YingziVersion = YingziVersion.NONE
var steve_review_round := -1
var steve_study_suspension: Callable

func has_steve_learning() -> bool:
	return steve_learning_enabled and has_general_skill("史蒂夫·UB") and not is_dead()

func is_steve_study_suspended() -> bool:
	return steve_study_suspension.is_valid() and steve_study_suspension.call()

func has_steve_borrowed_skill(skill_id: String) -> bool:
	return has_steve_learning() and steve_learned_skill == skill_id and not is_steve_study_suspended()

const TOM_GENERAL := "汤姆·伊茨弥"
const TOM_DUAL_CITIZEN := "双籍人"
const TOM_FANPENG := "我是朱凡芃"
const TOM_PENGYU := "我是朱芃宇"

func has_tom_dual_citizen() -> bool:
	return is_alive() and (has_general_skill(TOM_GENERAL) or has_steve_borrowed_skill(TOM_DUAL_CITIZEN))

func has_tom_fanpeng() -> bool:
	return is_alive() and ((has_general_skill(TOM_GENERAL) and not facedown) or has_steve_borrowed_skill(TOM_FANPENG))

func has_tom_pengyu() -> bool:
	return is_alive() and ((has_general_skill(TOM_GENERAL) and facedown) or has_steve_borrowed_skill(TOM_PENGYU))

func has_steve_yingzi(version: YingziVersion) -> bool:
	return has_steve_borrowed_skill("英姿") and steve_yingzi_version == version

# I05q private server capabilities for 6.20 杰克·伯德; NOT in GENERAL_STATE_FIELDS.
var jack_bird_fear_enabled := false
var jack_bird_math_rep_enabled := false
var jack_bird_calc_enabled := false
var jack_bird_blood_enabled := false
# General-card state for 【数学课代表】受伤+√2（随【贤者的加护】复原清除）.
var jack_bird_sqrt2_active := false

func has_jack_bird_fear() -> bool:
	return (jack_bird_fear_enabled and has_general_skill("杰克·伯德")) or has_steve_borrowed_skill("大家都怕我")

func has_jack_bird_math_rep() -> bool:
	return jack_bird_math_rep_enabled and has_general_skill("杰克·伯德") and not is_dead() and not unit_disappeared

func has_jack_bird_calc() -> bool:
	return ((jack_bird_calc_enabled and has_general_skill("杰克·伯德")) or has_steve_borrowed_skill("数学计算")) and not is_dead() and not unit_disappeared

func has_jack_bird_blood() -> bool:
	return ((jack_bird_blood_enabled and has_general_skill("杰克·伯德")) or has_steve_borrowed_skill("血之计算")) and not is_dead() and not unit_disappeared

func has_active_jack_bird_sqrt2() -> bool:
	return jack_bird_sqrt2_active and has_jack_bird_math_rep()

# I05s: 6.27 亨利·瑟提（「腕豪」）能力开关（非武将牌快照字段）与武将牌自身状态（均登记于 GENERAL_STATE_FIELDS）。
var henry_haoqing_enabled := false
var henry_youbei_enabled := false
var henry_universal_slots_active := false
var henry_equip_slot_count: int = 6
var henry_skills: Array[String] = []
var henry_tanwei_active := false
var henry_disabled_standard_slots: Array[String] = []

func has_henry_haoqing() -> bool:
	return not is_dead() and not unit_disappeared \
		and ((henry_haoqing_enabled and has_general_skill("亨利·瑟提")) or has_steve_borrowed_skill("沙场豪情"))

func has_henry_youbei() -> bool:
	return not is_dead() and not unit_disappeared \
		and ((henry_youbei_enabled and has_general_skill("亨利·瑟提")) or has_steve_borrowed_skill("有备而来"))

func has_henry_quren_up() -> bool:
	return not philipp_sealed and not is_dead() and not unit_disappeared \
		and (henry_skills.has("屈人之威·升") or has_steve_borrowed_skill("屈人之威·升"))

func has_henry_quren_base() -> bool:
	return not philipp_sealed and not is_dead() and not unit_disappeared and not has_henry_quren_up() \
		and (henry_skills.has("屈人之威") or has_steve_borrowed_skill("屈人之威"))

func has_henry_quren() -> bool:
	return has_henry_quren_up() or has_henry_quren_base()

func has_henry_xuyi_up() -> bool:
	return not philipp_sealed and not is_dead() and not unit_disappeared \
		and (henry_skills.has("蓄意轰拳·升") or has_steve_borrowed_skill("蓄意轰拳·升"))

func has_henry_xuyi_base() -> bool:
	return not philipp_sealed and not is_dead() and not unit_disappeared and not has_henry_xuyi_up() \
		and (henry_skills.has("蓄意轰拳") or has_steve_borrowed_skill("蓄意轰拳"))

func has_henry_xuyi() -> bool:
	return has_henry_xuyi_up() or has_henry_xuyi_base()

func has_henry_qiangshou() -> bool:
	return not philipp_sealed and not is_dead() and not unit_disappeared \
		and (henry_skills.has("强首裂颅") or has_steve_borrowed_skill("强首裂颅"))

func has_henry_tanwei_skill() -> bool:
	return not philipp_sealed and not is_dead() and not unit_disappeared \
		and (henry_skills.has("叹为观止") or has_steve_borrowed_skill("叹为观止"))

static func is_universal_slot(slot: String) -> bool:
	return slot.begins_with("equip_")

static func _slot_sort_key(slot: String) -> int:
	if is_universal_slot(slot):
		return 100 + int(slot.substr(6))
	var idx := ALL_EQUIP_SLOTS.find(slot)
	return idx if idx >= 0 else 99

static func slot_display_name(slot: String) -> String:
	if EQUIP_SLOT_NAMES.has(slot):
		return EQUIP_SLOT_NAMES[slot]
	if is_universal_slot(slot):
		return "装备位" + slot.substr(6)
	return slot

static func is_mount_sub(sub: int) -> bool:
	return sub in [CardData.CardSubType.MOUNT_PLUS, CardData.CardSubType.MOUNT_MINUS,
		CardData.CardSubType.MULE_PLUS, CardData.CardSubType.MULE_MINUS]

func available_mount_slots() -> Array[String]:
	if henry_universal_slots_active:
		return available_equip_slots()
	var base: Array[String]
	if (jack_bird_math_rep_enabled and general_name == "杰克·伯德" and not is_dead() and not unit_disappeared) \
			or equipment.has("mount_5"):
		base = ALL_MOUNT_SLOTS
	else:
		base = MOUNT_SLOTS
	if henry_disabled_standard_slots.is_empty():
		return base
	var filtered: Array[String] = []
	for s in base:
		if not henry_disabled_standard_slots.has(s):
			filtered.append(s)
	return filtered

func available_equip_slots() -> Array[String]:
	if henry_universal_slots_active:
		var u_slots: Array[String] = []
		for i in range(1, maxi(henry_equip_slot_count, 0) + 1):
			u_slots.append("equip_%d" % i)
		return u_slots
	var slots: Array[String] = []
	for base_s in ["weapon", "armor"]:
		if not henry_disabled_standard_slots.has(base_s):
			slots.append(base_s)
	slots.append_array(available_mount_slots())
	return slots

func available_equip_slot_count() -> int:
	return maxi(henry_equip_slot_count, 0) if henry_universal_slots_active else available_equip_slots().size()

static func is_mount_slot(slot: String) -> bool:
	return ALL_MOUNT_SLOTS.has(slot)

func has_free_equip_slot() -> bool:
	for s in available_equip_slots():
		if not equipment.has(s):
			return true
	return false

func get_free_equip_slot() -> String:
	for s in available_equip_slots():
		if not equipment.has(s):
			return s
	return ""

func can_accept_equip_card_in_slot(slot: String, card: CardBase) -> bool:
	if card == null or not available_equip_slots().has(slot):
		return false
	if is_universal_slot(slot):
		return card.sub_type != CardData.CardSubType.HIDDEN_EQUIPMENT \
			and CardData.get_equipment_slot_type(card.sub_type) in ["weapon", "armor", "mount"]
	var slot_type := "mount" if is_mount_slot(slot) else slot
	return CardData.get_equipment_slot_type(card.sub_type) == slot_type

func get_weapon_slots() -> Array[String]:
	if not henry_universal_slots_active:
		var std_w: Array[String] = []
		if equipment.has("weapon"):
			std_w.append("weapon")
		return std_w
	var result: Array[String] = []
	for s in available_equip_slots():
		if equipment.has(s) and CardData.get_equipment_slot_type(int(equipment[s])) == "weapon":
			result.append(s)
	return result

func get_armor_slots() -> Array[String]:
	if not henry_universal_slots_active:
		var std_a: Array[String] = []
		if equipment.has("armor"):
			std_a.append("armor")
		return std_a
	var result: Array[String] = []
	for s in available_equip_slots():
		if equipment.has(s) and CardData.get_equipment_slot_type(int(equipment[s])) == "armor":
			result.append(s)
	return result

func has_any_weapon() -> bool:
	return not get_weapon_slots().is_empty()

func has_any_armor() -> bool:
	return not get_armor_slots().is_empty()

func effective_weapons() -> Array[int]:
	if equipment_nullified():
		return []
	var result: Array[int] = []
	for s in get_weapon_slots():
		result.append(int(equipment[s]))
	return result

func effective_armors() -> Array[int]:
	if equipment_nullified():
		return []
	var result: Array[int] = []
	for s in get_armor_slots():
		result.append(int(equipment[s]))
	return result

func has_effective_weapon(sub: CardData.CardSubType) -> bool:
	return effective_weapons().has(int(sub))

func has_effective_armor(sub: CardData.CardSubType) -> bool:
	return effective_armors().has(int(sub))

func find_equip_slot_for_sub(sub: int) -> String:
	for s in available_equip_slots():
		if int(equipment.get(s, -1)) == sub:
			return s
	return ""

func migrate_to_universal_slots() -> void:
	if henry_universal_slots_active:
		return
	var prev_count := available_equip_slots().size()
	var entries: Array[Dictionary] = []
	for s in ALL_EQUIP_SLOTS:
		if equipment.has(s):
			var sub: int = int(equipment[s])
			var card: CardBase = get_hidden_equipment_card(s) if sub == CardData.CardSubType.HIDDEN_EQUIPMENT else get_equipment_card(s)
			entries.append({"sub": sub, "card": card})
	equipment.clear()
	equipment_cards.clear()
	hidden_equip_slot = ""
	hidden_equip_card = null
	henry_disabled_standard_slots.clear()
	henry_universal_slots_active = true
	henry_equip_slot_count = maxi(prev_count, entries.size())
	for i in entries.size():
		var uslot := "equip_%d" % (i + 1)
		equipment[uslot] = entries[i].sub
		if entries[i].card != null:
			equipment_cards[uslot] = entries[i].card

func compact_universal_slots() -> void:
	if not henry_universal_slots_active:
		return
	var kept: Array[Dictionary] = []
	var keys: Array = equipment.keys()
	keys.sort_custom(func(a, b): return _slot_sort_key(str(a)) < _slot_sort_key(str(b)))
	for s in keys:
		var slot_name := str(s)
		kept.append({"sub": equipment[s], "card": equipment_cards.get(slot_name, null)})
	equipment.clear()
	equipment_cards.clear()
	for i in kept.size():
		var uslot := "equip_%d" % (i + 1)
		equipment[uslot] = kept[i].sub
		if kept[i].card != null:
			equipment_cards[uslot] = kept[i].card

func active_mount_math_count(kind: String) -> int:
	if equipment_nullified():
		return 0
	var count := 0
	for s in get_mount_slots():
		var card = get_equipment_card(s, false)
		if card != null and card.has_math_enchant(kind):
			count += 1
	return count

func mount_enchant_summary() -> Dictionary:
	var summary := {}
	for s in get_mount_slots():
		var card = get_equipment_card(s, false)
		if card != null and card.math_enchant_count() > 0:
			summary[s] = card.math_enchant_types()
	return summary

# I05n private server capabilities for 6.29 蒂姆·斯哈; NOT in GENERAL_STATE_FIELDS.
var tim_breath_enabled := false
var tim_penalty_enabled := false
# External 1-round equipment nullification from 【惩罚游戏】 (cleared on expiry or restart).
var tim_equip_nullified := false
var tim_borrowed_yourong_turn := -1

func has_tim_breath() -> bool:
	return not is_dead() and not unit_disappeared \
		and ((tim_breath_enabled and has_general_skill("蒂姆·斯哈")) or has_steve_borrowed_skill("呼吸"))

func has_tim_penalty() -> bool:
	return not is_dead() and not unit_disappeared \
		and ((tim_penalty_enabled and has_general_skill("蒂姆·斯哈")) or has_steve_borrowed_skill("惩罚游戏"))

# I05p private server capabilities for 6.11 卢卡斯·托克; NOT in GENERAL_STATE_FIELDS.
var lucas_interject_enabled := false
var lucas_buqu_enabled := false
# Per-turn 【不屈】 buffer: turn_id -> {"amount": int, "source": Player, "element": int}.
# Cleared on settlement, Sage restoration, and death reset (not a passive cached copy).
var buqu_records: Dictionary = {}

func has_lucas_interject() -> bool:
	return lucas_interject_enabled and has_general_skill("卢卡斯·托克") and not is_dead() and not unit_disappeared

func has_lucas_buqu() -> bool:
	return lucas_buqu_enabled and has_general_skill("卢卡斯·托克") and not is_dead() and not unit_disappeared

func pending_buqu_amount(current_turn_id: int = -1) -> int:
	if current_turn_id >= 0:
		return int(buqu_records.get(current_turn_id, {}).get("amount", 0))
	var total := 0
	for rec in buqu_records.values():
		total += int(rec.get("amount", 0))
	return total

func equipment_nullified() -> bool:
	return philipp_sealed or tim_equip_nullified

func has_general_skill(expected_general: String) -> bool:
	return not philipp_sealed and general_name == expected_general

func has_philipp_lantern() -> bool:
	return (philipp_lantern_enabled and has_general_skill("菲利普·霓虹")) or has_steve_borrowed_skill("九莲宝灯")

var philipp_english_enabled := false
var philipp_english_round := -1

func has_philipp_english() -> bool:
	return (philipp_english_enabled and has_general_skill("菲利普·霓虹")) or has_steve_borrowed_skill("日式英语")

var philipp_han_enabled := false
var philipp_han_marks := 0
var philipp_han_pending_marks := 0
var philipp_han_paid_turn := -1

func has_philipp_han() -> bool:
	return (philipp_han_enabled and has_general_skill("菲利普·霓虹")) or has_steve_borrowed_skill("下番")

# I05h: Tony server capabilities (not general-card state) and basketball marks/status.
var tony_basketball_enabled := false
var tony_match_enabled := false
var basketball_marks := 0
var playing_basketball := false
var steve_basketball_marks := 0
var playing_steve_basketball := false
var reflected_basketball_marks: Dictionary[int, int] = {}
var tony_match_round := -1

func has_tony_basketball() -> bool:
	return tony_basketball_enabled and has_general_skill("托尼·巴斯基得博") and not is_dead() and not unit_disappeared

func has_tony_match() -> bool:
	return tony_match_enabled and has_general_skill("托尼·巴斯基得博") and not is_dead() and not unit_disappeared

func gain_basketball_marks(amount: int, enter_playing: bool = false) -> void:
	if amount <= 0 or is_dead() or unit_disappeared:
		return
	basketball_marks += amount
	if enter_playing or general_name == "托尼·巴斯基得博":
		playing_basketball = true

func gain_steve_basketball_marks(amount: int) -> void:
	if amount <= 0 or is_dead() or unit_disappeared:
		return
	steve_basketball_marks += amount
	playing_steve_basketball = true

func total_basketball_marks() -> int:
	var amount = basketball_marks + steve_basketball_marks
	for count in reflected_basketball_marks.values(): amount += count
	return amount

func has_playing_basketball_status() -> bool:
	return playing_basketball or playing_steve_basketball or not reflected_basketball_marks.is_empty()

func reflected_basketballs_from(source: Player) -> int:
	return reflected_basketball_marks.get(source.get_instance_id(), 0)

func change_reflected_basketballs(source: Player, amount: int) -> void:
	# Copy on write keeps the opening snapshot independent of later grants.
	reflected_basketball_marks = reflected_basketball_marks.duplicate()
	reflected_basketball_marks[source.get_instance_id()] = reflected_basketballs_from(source) + amount

# I05k: Christine server capabilities (not general-card state) and per-turn skill disable registry.
var christine_yourong_enabled := false
var christine_ei_enabled := false
var christine_yourong_turn := -1
var christine_ei_used_turn := -1
var ei_disabled_skills: Dictionary = {}

func has_christine_yourong() -> bool:
	return not is_dead() and not unit_disappeared \
		and ((christine_yourong_enabled and has_general_skill("克莉丝汀·艾")) or has_steve_borrowed_skill("有容"))

func has_christine_ei() -> bool:
	return not is_dead() and not unit_disappeared \
		and ((christine_ei_enabled and has_general_skill("克莉丝汀·艾")) or has_steve_borrowed_skill("èi"))

func is_skill_disabled_by_ei(skill_id: String, current_turn_id: int) -> bool:
	return current_turn_id >= 0 and int(ei_disabled_skills.get(skill_id, -1)) == current_turn_id

func disable_skill_for_turn(skill_id: String, current_turn_id: int) -> void:
	if skill_id.is_empty() or current_turn_id < 0:
		return
	ei_disabled_skills = ei_disabled_skills.duplicate()
	ei_disabled_skills[skill_id] = current_turn_id

func active_ei_disabled_skills(current_turn_id: int = -1) -> Array[String]:
	if ei_disabled_skills.is_empty():
		return []
	var active: Array[String] = []
	for key in ei_disabled_skills:
		if current_turn_id < 0 or int(ei_disabled_skills[key]) == current_turn_id:
			active.append(str(key))
	active.sort()
	return active

func clear_expired_ei_disables(current_turn_id: int) -> void:
	if ei_disabled_skills.is_empty():
		return
	var kept: Dictionary = {}
	for key in ei_disabled_skills:
		if int(ei_disabled_skills[key]) == current_turn_id:
			kept[key] = current_turn_id
	if kept.size() != ei_disabled_skills.size():
		ei_disabled_skills = kept

func philipp_han_healing(marks: int, in_play: bool) -> int:
	@warning_ignore("integer_division")
	return marks * (4 if in_play else 1) / 3

var heinrich_meme_enabled := false
var heinrich_meme_counter := HeinrichMemeCounter.new()
var heinrich_meme_uses := 0
var heinrich_meme_bonus_uses: Array[int] = []

func has_heinrich_meme() -> bool:
	return (heinrich_meme_enabled and has_general_skill("海因里希·迷因")) or has_steve_borrowed_skill("玩烂梗")

func has_heinrich_homophobia() -> bool:
	return (heinrich_homophobia_enabled and has_general_skill("海因里希·迷因")) or has_steve_borrowed_skill("恐同")

# I05e-2a: private server capability, not a restored general-card field.
# Public opening and the actual Jiegui action/trigger are later gates.
var sally_jiegui_enabled := false
var sally_lieqi_enabled := false
var sally_woman_enabled := false
var sally_smoking_enabled := false
var sally_surgery_enabled := false
# I05e-4a private state only; actual payment/rescue/turn hooks remain gated.
var sally_smoke_uses := 0
var sally_smoke_active := false
var sally_smoke_pending_boost := false
var sally_boost_turn := -1
var sally_female_end_turn := -1
var sally_smoke_last_start := -1
var sally_smoke_last_end := -1
var sally_surgery_pending := false
var sally_surgery_active := false
var sally_surgery_due_round := -1
# General-card history is per actual body, never per general name/controller.
var sally_first_dealt: Dictionary = {}
var sally_first_taken := false

func has_sally_lieqi() -> bool:
	return has_steve_borrowed_skill("猎奇") or (sally_lieqi_enabled and has_general_skill("萨利·赛克斯") and not is_dead() and not unit_disappeared)

func has_sally_woman() -> bool:
	if has_steve_borrowed_skill("女人"): return true
	return sally_woman_enabled and has_general_skill("萨利·赛克斯") and not is_dead() and not unit_disappeared

func sally_lieqi_bonus(target: Player) -> int:
	return int(has_sally_lieqi() and not sally_first_dealt.has(target.get_instance_id()))

func sally_woman_bonus(target: Player) -> int:
	return int(has_sally_woman() and gender in ["male", "female"] and gender == target.gender)

func sally_source_bonus(target: Player) -> int:
	return sally_woman_bonus(target) + sally_lieqi_bonus(target)

func note_sally_damage_to(target: Player):
	if not has_sally_lieqi(): return
	# Copy-on-write preserves the opening snapshot's empty history on restoration.
	sally_first_dealt = sally_first_dealt.duplicate()
	sally_first_dealt[target.get_instance_id()] = true

func note_sally_damage_taken():
	if has_sally_lieqi(): sally_first_taken = true

func has_jiegui() -> bool:
	return not is_dead() and not unit_disappeared \
		and ((sally_jiegui_enabled and has_general_skill("萨利·赛克斯")) or has_steve_borrowed_skill("姐贵"))

# Effect qualification only: never synthesize an equipment instance, name claim,
# attack-range bonus or Borrowed Sword target. A hidden weapon occupies the slot.
func has_virtual_chixiong_effect() -> bool:
	return has_jiegui() and not has_any_weapon()

func has_chixiong_effect() -> bool:
	if is_dead() or unit_disappeared: return false
	return has_effective_weapon(CardData.CardSubType.CHIXIONG_SHUANGGU) or has_virtual_chixiong_effect()

# I05d-2 private capability; enabled by the server only when Simba opens.
# Configuration, not general-card state: Sage must not cache lord authority.
var simba_lord_skill_enabled := false
var simba_wanci_enabled := false
var simba_good_deeds_enabled := false
var simba_tuanfei_enabled := false
var simba_emergency_enabled := false
var tuanfei_extra_draws: int = 0
var good_deed_marks: int = 0
var steve_good_deed_marks: int = 0
var reflected_good_deed_marks: Dictionary[int, int] = {}

func total_good_deed_marks() -> int:
	var amount = good_deed_marks + steve_good_deed_marks
	for count in reflected_good_deed_marks.values(): amount += count
	return amount

func _good_deed_giver_is_steve(giver: Player) -> bool:
	return is_instance_valid(giver) and giver.steve_learning_enabled and giver.general_name == "史蒂夫·UB"

func good_deed_marks_from(giver: Player, include_regular := true) -> int:
	var amount = reflected_good_deed_marks.get(giver.get_instance_id(), 0)
	if include_regular:
		amount += steve_good_deed_marks if _good_deed_giver_is_steve(giver) else good_deed_marks
	return amount

func receive_good_deed_from(giver: Player, reflected := false) -> bool:
	if is_dead() or unit_disappeared: return false
	if reflected:
		var giver_id = giver.get_instance_id()
		reflected_good_deed_marks = reflected_good_deed_marks.duplicate()
		reflected_good_deed_marks[giver_id] = reflected_good_deed_marks.get(giver_id, 0) + 1
	elif _good_deed_giver_is_steve(giver):
		steve_good_deed_marks += 1
	else:
		good_deed_marks += 1
	hp += 1
	return true

func reclaim_good_deeds_from_source(giver: Player, target: Player, protect_target_hp: bool = false, include_regular := true) -> int:
	if is_dead() or unit_disappeared or not is_instance_valid(target) \
			or target.is_dead() or target.unit_disappeared:
		return 0
	var amount := target.good_deed_marks_from(giver, include_regular)
	if amount <= 0: return 0
	if include_regular:
		if _good_deed_giver_is_steve(giver): target.steve_good_deed_marks = 0
		else: target.good_deed_marks = 0
	target.reflected_good_deed_marks = target.reflected_good_deed_marks.duplicate()
	target.reflected_good_deed_marks.erase(giver.get_instance_id())
	if not protect_target_hp: target.lose_hp(amount)
	heal(amount)
	return amount

# Numerical commits only. Callers authorize the skill, target and continuation;
# no dying resolution or ordinary healing cap is hidden in the extra-HP grant.
func receive_good_deed() -> bool:
	if is_dead() or unit_disappeared: return false
	good_deed_marks += 1
	hp += 1
	return true

func reclaim_good_deeds_from(target: Player, protect_target_hp: bool = false) -> int:
	if is_dead() or unit_disappeared or not is_instance_valid(target) \
			or target.is_dead() or target.unit_disappeared or target.good_deed_marks <= 0: return 0
	var amount = target.good_deed_marks
	target.good_deed_marks = 0
	if not protect_target_hp: target.lose_hp(amount)
	# SI-Q5b: recover the owner before the caller resolves the target's dying.
	heal(amount)
	return amount

func has_wanci() -> bool:
	return ((simba_wanci_enabled and has_general_skill("辛巴·古德曼")) or has_steve_borrowed_skill("万磁")) and not is_dead()

func has_simba_deeds() -> bool:
	return not is_dead() and not unit_disappeared \
		and ((simba_good_deeds_enabled and has_general_skill("辛巴·古德曼")) or has_steve_borrowed_skill("做好事"))

func has_simba_emergency() -> bool:
	return not is_dead() and not unit_disappeared \
		and ((simba_emergency_enabled and has_general_skill("辛巴·古德曼")) or has_steve_borrowed_skill("急救"))

func has_simba_tuanfei() -> bool:
	return not is_dead() \
		and ((simba_tuanfei_enabled and has_general_skill("辛巴·古德曼")) or has_steve_borrowed_skill("团费"))

func blocks_delayed_trick(sub: int) -> bool:
	return has_wanci() and sub in [CardData.CardSubType.LIGHTNING, CardData.CardSubType.INDULGENCE,
		CardData.CardSubType.SUPPLY_SHORTAGE, CardData.CardSubType.BURNING_CAMP]

# 性别（雌雄双股剑判定用）："male" / "female" / "none"（火龙）
var gender: String = "male"

func is_opposite_gender_to(other: Player) -> bool:
	return other != null and gender in ["male", "female"] \
		and other.gender in ["male", "female"] and gender != other.gender

var hp: int : set = _set_hp
enum LifeState { ACTIVE, DYING, DEAD }
var life_state: LifeState = LifeState.ACTIVE
# Runtime unit membership, not a general-card field or a death. Q9 invalidates
# only future damage-source attribution when a summoner's final death removes us.
var unit_disappeared: bool = false
var _game_start_state: Dictionary = {}
# I05l private server capabilities for 6.26 桑尼·泰姆; NOT in GENERAL_STATE_FIELDS.
var sunny_time_timeweave_enabled := false
var sunny_time_phase_dive_enabled := false
var sunny_time_fracture_enabled := false
# General-card state for 【相位俯冲】 (cleared on Sage restoration).
var sunny_time_phase_dive_mode: int = 0
var sunny_time_phase_dive_turn: int = -1

func has_sunny_time_timeweave() -> bool:
	return not is_dead() and not unit_disappeared \
		and ((sunny_time_timeweave_enabled and has_general_skill("桑尼·泰姆")) or has_steve_borrowed_skill("时光交错"))

func has_sunny_time_phase_dive() -> bool:
	if has_steve_borrowed_skill("相位俯冲"):
		return true
	return sunny_time_phase_dive_enabled and has_general_skill("桑尼·泰姆") and not is_dead() and not unit_disappeared

func has_sunny_time_fracture() -> bool:
	return not is_dead() and not unit_disappeared \
		and ((sunny_time_fracture_enabled and has_general_skill("桑尼·泰姆")) or has_steve_borrowed_skill("时空断裂"))

func active_phase_dive_mode(current_turn: int) -> int:
	if not has_sunny_time_phase_dive() or sunny_time_phase_dive_turn != current_turn:
		return 0
	return sunny_time_phase_dive_mode

# 武将牌自身状态；身份、手牌和装备不属于此快照。
# 将来新增技能状态须在此登记，才能随【贤者的加护】一并复原。
const GENERAL_STATE_FIELDS = ["general_name", "gender", "awoken", "sally_first_dealt", "sally_first_taken",
	"sally_smoke_uses", "sally_smoke_active", "sally_smoke_pending_boost", "sally_boost_turn",
	"sally_female_end_turn", "sally_smoke_last_start", "sally_smoke_last_end", "sally_surgery_pending", "sally_surgery_active",
	"sally_surgery_due_round",
	"awake_choice", "awaken_effects_applied", "kneeling", "kneel_used", "terry_reflection_used", "facedown", "shensu_penalty",
	"shensu_used_this_turn", "shensu_postponed_penalty", "prep_tokens", "fire_dragon_eggs", "jim_mountains_started", "jim_rebuild_pending",
	"farm_empty_fields", "farm_good_fields", "farm_action_turn", "farm_hand_actions", "wrestle_round", "spy_used", "good_deed_marks", "steve_good_deed_marks", "tuanfei_extra_draws", "heinrich_meme_uses",
	"reflected_good_deed_marks",
	"philipp_han_marks", "philipp_han_pending_marks", "philipp_han_paid_turn", "philipp_english_round", "nathaniel_slim", "nathaniel_extra_draw",
	"nathaniel_gain_weight_after_draw",
	"nathaniel_wine_loss_turn", "nathaniel_wine_rescue_pending", "nathaniel_auto_wine_bonus", "steve_native_nathaniel_form",
	"jack_prestige", "jack_revenge_source_id", "_benny_damage_counts",
	"basketball_marks", "playing_basketball", "steve_basketball_marks", "playing_steve_basketball", "tony_match_round",
	"reflected_basketball_marks",
	"christine_yourong_turn", "christine_ei_used_turn", "ei_disabled_skills",
	"sunny_time_phase_dive_mode", "sunny_time_phase_dive_turn", "tim_borrowed_yourong_turn", "steve_learned_skill",
	"steve_yingzi_version", "steve_review_round", "steve_kneel_relearn_window", "jack_bird_sqrt2_active",
	"henry_universal_slots_active", "henry_equip_slot_count", "henry_skills", "henry_tanwei_active", "henry_disabled_standard_slots"]
# I05c-3a: limited-skill state belongs to the general, identities do not.
var spy_used := false
# I05b-2a: general-card resources, restored by Sage; not physical cards.
# Only successful hand-card USE/RESPONSE facts in the owner's turn count.
var farm_empty_fields: int = 0
var farm_good_fields: int = 0
var farm_action_turn: int = -1
var farm_hand_actions: int = 0
var wrestle_round: int = -1
# I04-Q9: Sage restores first-trigger eligibility. This is general-card state,
# not a rewind of the round ledger or any already-existing mountain body.
var jim_mountains_started := false
# Deferred general-card resource for mandatory rebuilding at START (Q19/20).
var jim_rebuild_pending := 0
# 【预习】属于武将牌状态；不随回合/阶段清零，贤者复原恢复开局值。
var prep_tokens: int = 0
# I03: general-card resource, not a card, role or controller's shared hand.
# The complete Chris start-game caller must initialize it before capturing state.
var fire_dragon_eggs: int = 0
var hand: Array[CardBase] = []
var equipment: Dictionary = {}
# 装备区的真实卡牌实例。equipment 继续作为“槽位 -> 类型”的兼容查询层，
# 供现有技能/UI/旧测试读取；所有正式装卸流程必须同步维护本表。
var equipment_cards: Dictionary = {}

# 铁索连环状态：受到属性伤害后传导
var chained: bool = false

# 已确定的牌（顺手牵羊获得的装备/判定牌存放区）
var determined_cards: Array[CardBase] = []
# 判定牌区（判定系统开发中，暂为空）
var judgment_cards: Array[CardBase] = []

# 装备槽位（顺序即显示顺序）：武器/护甲占位 + 4 个常规坐骑槽位（杰克·伯德拥有第 5 坐骑槽）
const EQUIP_SLOTS: Array[String] = ["weapon", "armor", "mount_1", "mount_2", "mount_3", "mount_4"]
const MOUNT_SLOTS: Array[String] = ["mount_1", "mount_2", "mount_3", "mount_4"]
const ALL_EQUIP_SLOTS: Array[String] = ["weapon", "armor", "mount_1", "mount_2", "mount_3", "mount_4", "mount_5"]
const ALL_MOUNT_SLOTS: Array[String] = ["mount_1", "mount_2", "mount_3", "mount_4", "mount_5"]
const MATH_CALC_TYPES: Array[String] = ["加法", "减法", "乘法", "除法", "乘方", "开方"]
const MATH_CALC_COSTS: Array[int] = [1, 1, 2, 2, 3, 4]
const EQUIP_SLOT_NAMES = {
	"weapon": "武器",
	"armor": "护甲",
	"mount_1": "坐骑1",
	"mount_2": "坐骑2",
	"mount_3": "坐骑3",
	"mount_4": "坐骑4",
	"mount_5": "坐骑5",
}
const EQUIP_SLOT_SUB_TYPES = {
	"weapon": CardData.CardSubType.WEAPON,
	"armor": CardData.CardSubType.ARMOR,
}

# 座位索引（圆形排列）
var seat_index: int = 0

# 【破风枪】手牌上限加成：每造成一点伤害 +1，失去该武器后清零
# 手牌上限 = 体力值 + 该加成
var hand_limit_bonus: int = 0

# 【治疗权杖】本回合是否已使用过桃（每回合第一张桃额外+1；回合开始时重置）
var heal_staff_peach_used: bool = false

# 【酒】层数（狂暴战斧可叠加且跨回合保留；普通玩家每回合最多 1 层，回合开始清零）
var wine_stacks: int = 0
# wine_stacks 中由佩戴狂暴战斧期间产生的部分；离区只撤销这部分，不转移给新持有者。
var raging_wine_stacks: int = 0

# 武将牌状态：反面 = 下个自己的回合开始前翻回正面并跳过该回合（摄魂刀）
var facedown: bool = false

# 【摄魂刀】激活状态：对同一名玩家连续且累计造成 3 点伤害后激活（装备时重置跟踪）
var soul_blade_activated: bool = false
var soul_blade_track_target: Player = null
var soul_blade_track_count: int = 0

# 【下跪】状态（布鲁斯·萨维奇限定技）：kneeling = 当前是否下跪；kneel_used = 限定技是否已使用（永久）
var kneeling: bool = false
var kneel_used: bool = false
var terry_reflection_used: bool = false

var steve_kneel_relearn_window: bool = false

func has_kneel_skill() -> bool:
	return has_general_skill("布鲁斯·萨维奇") or has_steve_borrowed_skill("下跪")

func has_zhuangbi() -> bool:
	return not is_dead() and not unit_disappeared \
		and (has_general_skill("史蒂芬·彼特先斯") or has_steve_borrowed_skill("装逼"))

func has_paipian() -> bool:
	return not is_dead() and not unit_disappeared \
		and (has_general_skill("桑尼·斯派") or has_steve_borrowed_skill("拍片"))

func has_corruption() -> bool:
	return not is_dead() and not unit_disappeared \
		and (has_general_skill("桑尼·斯派") or has_steve_borrowed_skill("贪污"))

func has_peter_ignore() -> bool:
	return not is_dead() and not unit_disappeared \
		and (has_general_skill("彼得·伊茨·朗·欧弗·约尔·欧耳·麦·彼茨尼兹") or has_steve_borrowed_skill("关我屁事"))

func has_peter_exclude() -> bool:
	return not is_dead() and not unit_disappeared \
		and (has_general_skill("彼得·伊茨·朗·欧弗·约尔·欧耳·麦·彼茨尼兹") or has_steve_borrowed_skill("关你屁事"))

func is_kneeling() -> bool:
	return kneeling and (general_name == "史蒂夫·UB" or has_general_skill("布鲁斯·萨维奇"))

# 【贤者的加护】：贤者标记计数（3 个标记激活装备）；sage_activated = 激活后的保命能力
var sage_tokens: int = 0
var sage_activated: bool = false

# 【神速】（比尔·盖伊）：选项2 的摸牌减益欠账层数（每选一次 +1，非发动回合的摸牌阶段一次扣清归零）
var shensu_penalty: int = 0
var shensu_postponed_penalty: int = 0
# 【神速】本回合是否已选择选项2（选2 的当回合摸牌阶段不扣减益，顺延到下个未发动的回合）
var shensu_used_this_turn: bool = false

# 【苕】安普提·斯丢皮得：暗置装备
# 暗置后装备区对应槽位 = HIDDEN_EQUIPMENT；各槽原牌保存在equipment_cards。
# 以下两个字段兼容旧单暗置入口，指向当前第一张暗置牌；不是持有上限。
var hidden_equip_slot: String = ""
# 暗置牌的原资源；任意牌在明置前保持未定名，不公开具体装备名。
var hidden_equip_card: CardBase = null

# 【觉醒】（史蒂芬·彼特先斯）：觉醒技已发动 / 觉醒三选一（1=不能成为【杀】的目标，2=不能成为【决斗】的目标，3=不能成为【南蛮入侵】和【万箭齐发】的目标）
# 代次只用于拒绝旧异步答复，不属于可复原的游戏效果。
var awakening_revision: int = 0
# A real general-card reset differs from an ordinary awakening caused by a
# committed response/payment. It must invalidate old optional selections.
var general_reset_revision: int = 0
var awaken_effects_applied: bool = false
var awoken: bool = false:
	set(value):
		if awoken != value:
			awakening_revision += 1
		awoken = value
		if not value:
			awaken_effects_applied = false
var awake_choice: int = 0

# 是否有暗置装备
func has_hidden_equip() -> bool:
	return hidden_equip_slot != ""

# 暗置装备的类型："weapon" / "armor" / "mount"（无暗置返回 ""）
func get_hidden_equip_type() -> String:
	if hidden_equip_slot == "weapon":
		return "weapon"
	if hidden_equip_slot == "armor":
		return "armor"
	if is_mount_slot(hidden_equip_slot):
		return "mount"
	return ""

# 第一个空坐骑槽位（无空槽返回 ""）
func get_free_mount_slot() -> String:
	for slot in available_mount_slots():
		if not equipment.has(slot):
			return slot
	return ""

# 武器无攻击距离加成：攻击范围恒为 1，距离只由坐骑决定
var attack_range: int = 1
# -1 马（进攻马）数量：攻击别人时距离 -N
var mount_minus: int = 0
# +1 马（防御马）数量：被别人攻击时距离 +N
var mount_plus: int = 0

# 总玩家数（用于距离计算）
var _total_players: int = 5

func paid_wine_strength() -> int:
	return 2 if has_nathaniel_jiuchi() else 1

func wine_attack_bonus() -> int:
	if has_effective_weapon(CardData.CardSubType.RAGING_AXE):
		return wine_stacks + nathaniel_auto_wine_bonus
	return maxi(wine_stacks, nathaniel_auto_wine_bonus)

func consume_wine_bonus() -> int:
	var bonus = wine_attack_bonus()
	nathaniel_auto_wine_bonus = 0
	wine_stacks = 0
	raging_wine_stacks = 0
	return bonus

func _ready():
	hp = max_hp
	capture_game_start_state()

func _set_hp(value: int):
	# 保留真实体力（包括负数与超上限）；普通回复的上限由 heal 管理。
	hp = value
	if life_state != LifeState.DEAD:
		life_state = LifeState.DYING if hp <= 0 else LifeState.ACTIVE
	hp_changed.emit(hp)

func lose_hp(amount: int) -> void:
	if not is_dead() and amount > 0:
		hp -= amount
		hp_lost.emit()

func take_damage(amount: int = 1):
	if not is_dead() and amount > 0:
		hp -= amount

func heal(amount: int = 1):
	if not is_dead() and amount > 0 and hp < max_hp:
		hp = mini(hp + amount, max_hp)

# 兼容旧界面的“可行动”判断；死亡判定必须使用 is_dead/is_dying。
func is_alive() -> bool:
	return life_state == LifeState.ACTIVE

func is_dying() -> bool:
	return life_state == LifeState.DYING

func is_dead() -> bool:
	return life_state == LifeState.DEAD

# Identity-level qualification, not a cached general-card skill or snapshot.
# Future lord skills must combine this with their own general/skill conditions.
func has_lord_skill_authority() -> bool:
	return identity == "主公" and not is_dead()

# Atomic role-value primitive only. The skill caller supplies mode, target,
# immunity and limited-use authorization; no signal exposes a half swap.
# Public identity observations and limited-use commitment remain caller-owned.
func exchange_non_lord_identity(other: Player) -> bool:
	var roles = ["忠臣", "反贼", "内奸", "奸雄"]
	if not is_instance_valid(other) or other == self or not is_alive() or not other.is_alive() \
			or identity not in roles or other.identity not in roles: return false
	var previous = identity
	identity = other.identity
	other.identity = previous
	return true

func mark_dead():
	life_state = LifeState.DEAD

func reset_death_state():
	buqu_records.clear()
	life_state = LifeState.DYING if hp <= 0 else LifeState.ACTIVE

func capture_game_start_state():
	_game_start_state.clear()
	_game_start_state["general_max_hp"] = max_hp - identity_max_hp_bonus
	for field in GENERAL_STATE_FIELDS:
		var val = get(field)
		_game_start_state[field] = val.duplicate(true) if (val is Array or val is Dictionary) else val

func restore_game_start_state():
	buqu_records.clear()
	heinrich_meme_counter.reset()
	heinrich_meme_bonus_uses.clear()
	general_reset_revision += 1
	awakening_revision += 1 # 即便复原前后标记同值，也使旧窗口失效。
	assert(not _game_start_state.is_empty(), "缺少开局武将快照，不能猜测复活状态")
	var mount_check_slots := available_equip_slots()
	for s in equipment.keys():
		if not mount_check_slots.has(s):
			mount_check_slots.append(str(s))
	for slot in mount_check_slots:
		var mc := get_equipment_card(slot, false)
		if mc != null and mc.math_enchant_count() > 0:
			var released := mc.clear_math_enchants()
			if not released.is_empty():
				math_cards_released.emit(released)
	for field in GENERAL_STATE_FIELDS:
		var saved_val = _game_start_state[field]
		var existing = get(field)
		if existing is Array and saved_val is Array:
			existing.assign(saved_val.duplicate(true))
		elif saved_val is Dictionary:
			set(field, saved_val.duplicate(true))
		else:
			set(field, saved_val)
	max_hp = _game_start_state["general_max_hp"] + identity_max_hp_bonus
	life_state = LifeState.ACTIVE
	hp = max_hp

# 当前手牌上限（弃牌阶段用）：体力及现行技能/装备/【乘法】叠加加成。
func hand_limit(ignore_wumou: bool = false) -> int:
	var bonus = 0 if equipment_nullified() else hand_limit_bonus
	if simba_lord_skill_enabled and has_general_skill("辛巴·古德曼") and has_lord_skill_authority():
		bonus += 2
	# 【圣光白衣】：你的手牌上限+2（锁定被动，装备即生效，失去/替换自动恢复）
	if has_effective_armor(CardData.CardSubType.SHENGGUANG_BAIYI):
		bonus += 2
	var base_limit: int
	# 【下跪】状态（布鲁斯·萨维奇）：固定手牌上限 5（【无谋】失效）
	if is_kneeling():
		base_limit = 5
	# 【无谋】锁定技（布鲁斯·萨维奇）：体力值小于体力上限时，手牌上限为 0
	elif not ignore_wumou and has_wumou_limit():
		base_limit = 0
	else:
		base_limit = hp + bonus
	var mult_count := active_mount_math_count("乘法")
	if mult_count > 0:
		var x := mount_count()
		if x > 0:
			for _i in mult_count:
				base_limit = mini(base_limit * x, 999999)
	return base_limit

func has_wumou_limit() -> bool:
	return not is_kneeling() and hp < max_hp \
		and (has_general_skill("布鲁斯·萨维奇") or has_steve_borrowed_skill("无谋"))

# Server-only identity for physical arbitrary hand positions. Not general-card
# state, public information, or an additional card/rule. Enabled lazily by a
# draw receipt; ordinary games pay only the cheap disabled guard below.
var _draw_hand_tracking_enabled := false
var _draw_hand_tracking_epoch := 0
var _draw_hand_next_id := 0
var _draw_hand_ids: Array[int] = []
var _draw_hand_snapshot: Array[CardBase] = []

func _ensure_draw_hand_tracking():
	if _draw_hand_tracking_enabled and hand==_draw_hand_snapshot: return
	_draw_hand_tracking_enabled=true
	_draw_hand_tracking_epoch+=1
	_draw_hand_ids.clear()
	for card in hand:
		_draw_hand_next_id+=1
		_draw_hand_ids.append(_draw_hand_next_id)
	_draw_hand_snapshot=hand.duplicate()

func draw_hand_epoch() -> int:
	_ensure_draw_hand_tracking()
	return _draw_hand_tracking_epoch

func draw_hand_ids(first: int, amount: int) -> Array[int]:
	_ensure_draw_hand_tracking()
	var result: Array[int]=[]
	if first<0 or amount<=0 or first+amount>hand.size(): return result
	result.assign(_draw_hand_ids.slice(first,first+amount))
	return result

func draw_hand_index(id: int, epoch: int) -> int:
	_ensure_draw_hand_tracking()
	return _draw_hand_ids.find(id) if epoch==_draw_hand_tracking_epoch else -1

func append_hand_card_silent(card: CardBase):
	if _draw_hand_tracking_enabled: _ensure_draw_hand_tracking()
	hand.append(card)
	if _draw_hand_tracking_enabled:
		_draw_hand_next_id+=1
		_draw_hand_ids.append(_draw_hand_next_id)
		_draw_hand_snapshot=hand.duplicate()

func take_hand_card_at(index: int) -> CardBase:
	if index<0 or index>=hand.size(): return null
	if _draw_hand_tracking_enabled: _ensure_draw_hand_tracking()
	var card=hand[index]
	hand.remove_at(index)
	if _draw_hand_tracking_enabled:
		_draw_hand_ids.remove_at(index)
		_draw_hand_snapshot=hand.duplicate()
	return card

func clear_hand_silent():
	if _draw_hand_tracking_enabled: _ensure_draw_hand_tracking()
	hand.clear()
	if _draw_hand_tracking_enabled:
		_draw_hand_ids.clear()
		_draw_hand_snapshot.clear()

func add_to_hand(card: CardBase):
	append_hand_card_silent(card)
	hand_updated.emit()

func remove_from_hand(card: CardBase) -> bool:
	var idx = hand.find(card)
	if idx >= 0:
		take_hand_card_at(idx)
		hand_updated.emit()
		return true
	if card != null and determined_cards.has(card):
		determined_cards.erase(card)
		hand_updated.emit()
		return true
	return false

func hand_size() -> int:
	return hand.size() + determined_cards.size()

# 只做原子取牌，不决定用途/弃牌去向；null 是真实任意牌占位，不等于取牌失败。
# 空结果表示数量不足或无效请求。沿用自动从 hand 尾部取牌，再取 determined 尾部。
# 不逐张发 hand_updated，调用者完成整段效果后统一同步，避免中途错误触发觉醒。
func take_hand_cards(count: int) -> Array[CardBase]:
	var taken: Array[CardBase] = []
	if count <= 0 or count > hand_size():
		return taken
	for i in count:
		taken.append(take_hand_card_at(hand.size()-1) if not hand.is_empty() else determined_cards.pop_back())
	return taken

# ---- 牌区域查询（过河拆桥/顺手牵羊用）----

# 是否任何区域有牌（手牌/装备/判定）
func has_any_card() -> bool:
	return hand_size() > 0 or equipment.size() > 0 or judgment_cards.size() > 0

# 已装备的槽位列表
func get_equip_slots() -> Array[String]:
	var slots: Array[String] = []
	for s in available_equip_slots():
		if equipment.has(s):
			slots.append(s)
	return slots

# 获取装备区中的真实卡牌。旧测试仍可能直接向 equipment 写入类型；这种旧入口
# 没有原实例可保留，只能在首次取出时补建一次兼容实例，之后仍保持同一对象。
func get_equipment_card(slot: String, materialize_legacy: bool = true) -> CardBase:
	if not equipment.has(slot):
		equipment_cards.erase(slot)
		return null
	var sub = equipment.get(slot, -1)
	if sub == CardData.CardSubType.HIDDEN_EQUIPMENT:
		return null
	var stored = equipment_cards.get(slot, null)
	if stored is CardBase and stored.sub_type == sub:
		return stored
	# 类型兼容表被旧入口直接改写时，旧实例已不再对应当前装备。
	equipment_cards.erase(slot)
	if not materialize_legacy:
		return null
	var card = CardBase.create(sub)
	equipment_cards[slot] = card
	return card

# 暗置只公开类别；此方法供内部牌流转按槽定位原对象，不用于对手UI展示。
func get_hidden_equipment_card(slot: String) -> CardBase:
	if equipment.get(slot, -1) != CardData.CardSubType.HIDDEN_EQUIPMENT:
		return null
	var stored = equipment_cards.get(slot, null)
	if stored is CardBase and stored.sub_type == CardData.CardSubType.HIDDEN_EQUIPMENT:
		return stored
	# 兼容旧测试及旧入口直接设置的单暗置字段。
	return hidden_equip_card if hidden_equip_slot == slot else null

# 将一张真实装备牌装入空槽；属性变化集中在这里，避免转移时丢失对象。
func equip_card_to_slot(slot: String, card: CardBase) -> bool:
	if not available_equip_slots().has(slot) or card == null or equipment.has(slot):
		return false
	if is_universal_slot(slot):
		if not can_accept_equip_card_in_slot(slot, card):
			return false
	else:
		var slot_type = "mount" if is_mount_slot(slot) else slot
		if CardData.get_equipment_slot_type(card.sub_type) != slot_type:
			return false
	equipment[slot] = card.sub_type
	equipment_cards[slot] = card
	_apply_equipment_state(card.sub_type)
	_restore_equipment_persistent_state(card)
	return true

# 暗置原牌落入空装备槽；允许同一角色在不同槽保留多张原牌（亨利通用栏位现阶段不接纳暗置装备）。
func equip_hidden_card_to_slot(slot: String, card: CardBase) -> bool:
	if is_universal_slot(slot) or henry_universal_slots_active:
		return false
	if not available_equip_slots().has(slot) or equipment.has(slot) \
			or card == null or card.sub_type != CardData.CardSubType.HIDDEN_EQUIPMENT:
		return false
	var slot_type = "mount" if is_mount_slot(slot) else slot
	if card.hidden_category != slot_type:
		return false
	for occupied_slot in available_equip_slots():
		if get_hidden_equipment_card(occupied_slot) == card:
			return false
	equipment[slot] = CardData.CardSubType.HIDDEN_EQUIPMENT
	equipment_cards[slot] = card
	if not has_hidden_equip():
		hidden_equip_slot = slot
		hidden_equip_card = card
	return true

func replace_equipment_card_result(slot: String, card: CardBase) -> Dictionary:
	var failed = {"success": false, "replaced_card": null}
	if card == null or not available_equip_slots().has(slot) or not equipment.has(slot):
		return failed
	if not can_accept_equip_card_in_slot(slot, card):
		return failed
	var old_card = remove_equipment(slot)
	if not equip_card_to_slot(slot, card):
		if old_card != null:
			equip_card_to_slot(slot, old_card)
		return failed
	return {"success": true, "replaced_card": old_card}

# 卸下指定槽位装备（同时重置对应属性），返回原始卡牌实例。
func remove_equipment(slot: String, loss_effects: bool = true, preserve_math_enchants: bool = false) -> CardBase:
	var sub = equipment.get(slot, -1)
	var card = get_hidden_equipment_card(slot) if sub == CardData.CardSubType.HIDDEN_EQUIPMENT else get_equipment_card(slot)
	_save_equipment_persistent_state(card)
	if not preserve_math_enchants and card != null and card.math_enchant_count() > 0:
		var released := card.clear_math_enchants()
		if not released.is_empty():
			math_cards_released.emit(released)
	equipment.erase(slot)
	equipment_cards.erase(slot)
	# 【白银狮子】：当你失去装备区里的白银狮子时，回复 1 点体力（上限内，死亡角色不回复）
	# I02-Q1: attached disappearance removes resources/state, not loss effects.
	# Any future equipment-loss trigger must honor this flag as well.
	if loss_effects and sub == CardData.CardSubType.SILVER_LION and is_alive() and not equipment_nullified():
		heal(1)
	match sub:
		CardData.CardSubType.MOUNT_PLUS:
			mount_plus = maxi(mount_plus - 1, 0)
		CardData.CardSubType.MOUNT_MINUS:
			mount_minus = maxi(mount_minus - 1, 0)
		CardData.CardSubType.MULE_MINUS, CardData.CardSubType.MULE_PLUS:
			pass  # 劣马不计入普通马，由双方身体的定向劣马修正计算。
		CardData.CardSubType.LIANNU, CardData.CardSubType.ZHUGE_LIANNU, CardData.CardSubType.QINGLONG_BLADE, CardData.CardSubType.ZHANGBA_SPEAR, CardData.CardSubType.CHIXIONG_SHUANGGU, CardData.CardSubType.ICE_SWORD, CardData.CardSubType.QINGGANG_SWORD, CardData.CardSubType.GUDING_BLADE, CardData.CardSubType.GUANSHI_AXE, CardData.CardSubType.QILING_BOW, CardData.CardSubType.FANGTIAN_HALBERD, CardData.CardSubType.FATE_BLADE, CardData.CardSubType.GOU_LIAN_CLAW, CardData.CardSubType.BLOODTHIRSTY_BLADE, CardData.CardSubType.CALAMITY_SWORD, CardData.CardSubType.HEAL_STAFF, CardData.CardSubType.RAGING_AXE, CardData.CardSubType.SOUL_BLADE:
			pass  # 武器无攻击距离加成，属性无需重置（唯一性由 EquipmentPool 管理）
		CardData.CardSubType.POFENG_SPEAR:
			hand_limit_bonus = 0  # 失去破风枪：手牌上限加成清零
		CardData.CardSubType.RENWANG_DUN, CardData.CardSubType.BAIHUA_SKIRT, CardData.CardSubType.QIXING_PAO, CardData.CardSubType.SILVER_LION, CardData.CardSubType.SHENGGUANG_BAIYI, CardData.CardSubType.BAGUA_ZHEN, CardData.CardSubType.TENGJIA, CardData.CardSubType.ZHANQI, CardData.CardSubType.LIEHUO_SHIELD, CardData.CardSubType.QINGGANG_SHIELD, CardData.CardSubType.THORN_ARMOR, CardData.CardSubType.CALAMITY_ROBE:
			pass  # 防具无属性重置
		CardData.CardSubType.SAGE_PROTECTION:
			# 贤者标记跟随装备移动：失去贤者的加护时标记/激活状态一起清空
			sage_tokens = 0
			sage_activated = false
		CardData.CardSubType.HIDDEN_EQUIPMENT:
			if hidden_equip_slot == slot:
				hidden_equip_slot = ""
				hidden_equip_card = null
				for remaining_slot in available_equip_slots():
					if equipment.get(remaining_slot, -1) == CardData.CardSubType.HIDDEN_EQUIPMENT:
						var remaining_card = get_hidden_equipment_card(remaining_slot)
						if remaining_card != null:
							hidden_equip_slot = remaining_slot
							hidden_equip_card = remaining_card
							break
	if sub == CardData.CardSubType.SOUL_BLADE or sub == CardData.CardSubType.RAGING_AXE:
		_clear_equipment_state(sub)
	return card

# 双方明置交换时保留原牌实例；依E-01，离开原持有者仍算失去白银狮子。
func detach_equipment_quiet(slot: String) -> CardBase:
	if not equipment.has(slot):
		return null
	var sub = equipment.get(slot, -1)
	var card = get_equipment_card(slot)
	_save_equipment_persistent_state(card)
	equipment.erase(slot)
	equipment_cards.erase(slot)
	_clear_equipment_state(sub)
	if sub == CardData.CardSubType.SILVER_LION and is_alive() and not equipment_nullified():
		heal(1)
	return card

# 仅保存E-06已裁定字段；摄魂刀未激活的伤害跟踪仍为佩戴者暂态。
func _save_equipment_persistent_state(card: CardBase) -> void:
	if card == null:
		return
	match card.sub_type:
		CardData.CardSubType.SOUL_BLADE:
			card.soul_blade_activated = soul_blade_activated
		CardData.CardSubType.SAGE_PROTECTION:
			card.sage_tokens = sage_tokens
			card.sage_activated = sage_activated

func _restore_equipment_persistent_state(card: CardBase) -> void:
	match card.sub_type:
		CardData.CardSubType.SOUL_BLADE:
			soul_blade_activated = card.soul_blade_activated
		CardData.CardSubType.SAGE_PROTECTION:
			sage_tokens = card.sage_tokens
			sage_activated = card.sage_activated

func _apply_equipment_state(sub: CardData.CardSubType):
	match sub:
		CardData.CardSubType.MOUNT_PLUS:
			mount_plus += 1
		CardData.CardSubType.MOUNT_MINUS:
			mount_minus += 1
		CardData.CardSubType.POFENG_SPEAR:
			hand_limit_bonus = 0
		CardData.CardSubType.SOUL_BLADE:
			soul_blade_track_target = null
			soul_blade_track_count = 0

func _clear_equipment_state(sub: CardData.CardSubType):
	match sub:
		CardData.CardSubType.RAGING_AXE:
			wine_stacks = maxi(0, wine_stacks - raging_wine_stacks)
			raging_wine_stacks = 0
		CardData.CardSubType.MOUNT_PLUS:
			mount_plus = maxi(mount_plus - 1, 0)
		CardData.CardSubType.MOUNT_MINUS:
			mount_minus = maxi(mount_minus - 1, 0)
		CardData.CardSubType.POFENG_SPEAR:
			hand_limit_bonus = 0
		CardData.CardSubType.SOUL_BLADE:
			soul_blade_activated = false
			soul_blade_track_target = null
			soul_blade_track_count = 0
		CardData.CardSubType.SAGE_PROTECTION:
			sage_tokens = 0
			sage_activated = false

# ============================
#  攻击距离计算（标准三国杀）
# ============================

# 设置总玩家数
func set_total_players(count: int):
	_total_players = count

# 计算与另一玩家的座位距离（顺时针与逆时针取最小值）
func seat_distance_to(other: Player) -> int:
	var table = get_parent()
	if table != null and table.has_method("ordinary_seat_distance"):
		return table.ordinary_seat_distance(self, other)
	# 独立构造的Player没有对局圆桌，保留旧纯模型测试的开局距离。
	var diff = abs(seat_index - other.seat_index)
	return mini(diff, _total_players - diff)

# 是否装备了 -1劣马（仅其他角色到本人的距离减1）
func has_mule_minus() -> bool:
	if equipment.is_empty(): return false
	for s in get_mount_slots():
		if equipment.get(s, -1) == CardData.CardSubType.MULE_MINUS:
			return true
	return false

# 是否装备了 +1劣马（仅本人到其他角色的距离加1）
func has_mule_plus() -> bool:
	if equipment.is_empty(): return false
	for s in get_mount_slots():
		if equipment.get(s, -1) == CardData.CardSubType.MULE_PLUS:
			return true
	return false

# 精准浮点距离（含【开方】→ 线性项/+√2 → 夹紧 ≥ 1.0 → 目标【乘方】平方）
func effective_distance_to(target: Player) -> float:
	var dist = seat_distance_to(target)
	if dist == LivingTable.UNREACHABLE:
		return float(LivingTable.UNREACHABLE)
	var d := float(dist)
	var sqrt_count := active_mount_math_count("开方")
	for _i in sqrt_count:
		d = sqrt(d)
	if not equipment_nullified():
		d -= float(mount_minus)
		d -= float(active_mount_math_count("减法"))
	if not target.equipment_nullified():
		d += float(target.mount_plus)
		d += float(target.active_mount_math_count("加法"))
	if target.has_active_jack_bird_sqrt2():
		d += sqrt(2.0)
	# 读取实际双方的劣马，不遍历第三方；单位不借用控制者的装备。
	if not equipment.is_empty() or not target.equipment.is_empty():
		var parent_node = get_parent()
		if parent_node != null and parent_node.has_method("_mule_distance_mod"):
			var mod: Vector2i = parent_node._mule_distance_mod(self, target)
			d -= float(mod.x)
			d += float(mod.y)
	d = maxf(1.0, d)
	var pow_count := target.active_mount_math_count("乘方")
	for _i in pow_count:
		d = minf(d * d, 1e18)
	return d

# 攻击此目标需要的实际距离（向下/向上兼容整数比较接口；浮点值向上取整）
func attack_distance_to(target: Player) -> int:
	var d := effective_distance_to(target)
	if d >= float(LivingTable.UNREACHABLE) - 1.0:
		return LivingTable.UNREACHABLE
	return int(ceil(d - 1e-9))

# 此目标是否在攻击范围内（攻击范围恒为 1，浮点比较含 1e-9 容差）
func can_attack(target: Player) -> bool:
	if target == self:
		return false
	return effective_distance_to(target) <= float(attack_range) + 1e-9

# 装备坐骑：自动装入第一个空坐骑槽（常规 4 槽，杰克·伯德 5 槽）
# 成功返回 true；槽位已满返回 false
func equip_mount(sub_type: CardData.CardSubType) -> bool:
	if sub_type != CardData.CardSubType.MOUNT_PLUS and sub_type != CardData.CardSubType.MOUNT_MINUS \
			and sub_type != CardData.CardSubType.MULE_PLUS and sub_type != CardData.CardSubType.MULE_MINUS:
		return false
	for slot in available_mount_slots():
		if not equipment.has(slot):
			return equip_card_to_slot(slot, CardBase.create(sub_type))
	return false

func equip_mount_card(card: CardBase) -> bool:
	if card == null:
		return false
	var sub_type = card.sub_type
	if sub_type != CardData.CardSubType.MOUNT_PLUS and sub_type != CardData.CardSubType.MOUNT_MINUS \
			and sub_type != CardData.CardSubType.MULE_PLUS and sub_type != CardData.CardSubType.MULE_MINUS:
		return false
	for slot in available_mount_slots():
		if not equipment.has(slot):
			return equip_card_to_slot(slot, card)
	return false

# 是否还有空坐骑槽位
func has_free_mount_slot() -> bool:
	if henry_universal_slots_active:
		return has_free_equip_slot()
	for slot in available_mount_slots():
		if not equipment.has(slot):
			return true
	return false

# 已占用的坐骑槽位列表
func get_mount_slots() -> Array[String]:
	var slots: Array[String] = []
	for s in available_mount_slots():
		if equipment.has(s) and (not henry_universal_slots_active or is_mount_sub(int(equipment[s]))):
			slots.append(s)
	return slots

# 替换指定槽位的马（槽满时顶掉任意一匹）：旧马计数-1，新马计数+1（劣马无个人计数）
func replace_mount(slot: String, sub_type: CardData.CardSubType) -> bool:
	if not available_mount_slots().has(slot) or not equipment.has(slot):
		return false
	if sub_type != CardData.CardSubType.MOUNT_PLUS and sub_type != CardData.CardSubType.MOUNT_MINUS \
			and sub_type != CardData.CardSubType.MULE_PLUS and sub_type != CardData.CardSubType.MULE_MINUS:
		return false
	remove_equipment(slot)
	return equip_card_to_slot(slot, CardBase.create(sub_type))

func replace_mount_card(slot: String, card: CardBase) -> CardBase:
	# 兼容只需要旧牌的调用者；旧牌为 null 不能用来判断替换是否成功。
	return replace_mount_card_result(slot, card).replaced_card

# 旧测试的无来源暗置占位可能没有旧牌；正式流转应返回原对象。
# success 与 replaced_card 分开，避免转移方把同一张坐骑错误恢复到来源。
func replace_mount_card_result(slot: String, card: CardBase) -> Dictionary:
	var failed = {"success": false, "replaced_card": null}
	if card == null or not available_mount_slots().has(slot) or not equipment.has(slot):
		return failed
	var sub_type = card.sub_type
	if sub_type != CardData.CardSubType.MOUNT_PLUS and sub_type != CardData.CardSubType.MOUNT_MINUS \
			and sub_type != CardData.CardSubType.MULE_PLUS and sub_type != CardData.CardSubType.MULE_MINUS:
		return failed
	var old_was_hidden = equipment[slot] == CardData.CardSubType.HIDDEN_EQUIPMENT
	var old_hidden_slot = hidden_equip_slot
	var old_card = remove_equipment(slot)
	if not equip_card_to_slot(slot, card):
		# 理论上槽位刚被清空；若异常失败，恢复旧装备，避免吞牌。
		if old_was_hidden:
			if old_card != null:
				equip_hidden_card_to_slot(slot, old_card)
			else:
				equipment[slot] = CardData.CardSubType.HIDDEN_EQUIPMENT
				hidden_equip_slot = old_hidden_slot
		elif old_card != null:
			equip_card_to_slot(slot, old_card)
		return failed
	return {"success": true, "replaced_card": old_card}

# 当前已装备的马数量（含劣马，占用的坐骑槽数）
func mount_count() -> int:
	return get_mount_slots().size()

# ---- 武器 ----

# 当前武器（-1 = 无武器）
func get_weapon() -> CardData.CardSubType:
	var wslots := get_weapon_slots()
	if not wslots.is_empty():
		return equipment.get(wslots[0], -1)
	return equipment.get("weapon", -1)

# 当前防具（-1 = 无防具）
func get_armor() -> CardData.CardSubType:
	var aslots := get_armor_slots()
	if not aslots.is_empty():
		return equipment.get(aslots[0], -1)
	return equipment.get("armor", -1)

# Equipment remains installed while sealed and can still leave its slot.
func effective_weapon() -> CardData.CardSubType:
	return -1 if equipment_nullified() else get_weapon()

func effective_armor() -> CardData.CardSubType:
	return -1 if equipment_nullified() else get_armor()

# 本回合可使用的【杀】次数上限（-1 = 无次数限制）
# 无武器：1 次；连弩：2 次（每回合可额外打出一张杀）；诸葛连弩：无限制
func strike_limit() -> int:
	if has_effective_weapon(CardData.CardSubType.ZHUGE_LIANNU):
		return -1
	if has_effective_weapon(CardData.CardSubType.LIANNU):
		return 2
	return 1
