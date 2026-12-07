# 白名单值快照。绝不把Player/CardBase引用或他人手牌/暗置牌名交给策略。
class_name PlayerObservation
extends RefCounted

# Knowing one's own role is independent of revealing it to other players.
static func visible_identity(player: Player, viewer: Player = null) -> String:
	return player.identity if player == viewer or player.identity_revealed else ""

static func sally_status(player: Player) -> Dictionary:
	if not SallySmokingState._active_or_borrowed(player) \
			and not (player.steve_learning_enabled and player.general_name == "史蒂夫·UB" \
				and (player.sally_surgery_pending or player.sally_surgery_active)):
		return {}
	return {
		"smoking": player.sally_smoke_active,
		"boosted": player.sally_boost_turn >= 0,
		"surgery_pending": player.sally_surgery_pending,
		"surgery_active": player.sally_surgery_active,
	}

static func gender_label(gender: String) -> String:
	match gender:
		"female": return "女性"
		"male": return "男性"
		_: return "无性别"

static func sally_labels(status: Dictionary) -> Array[String]:
	var labels: Array[String] = []
	if status.get("smoking", false): labels.append("抽烟状态")
	if status.get("boosted", false): labels.append("双倍响应")
	if status.get("surgery_pending", false): labels.append("肺部手术待生效")
	if status.get("surgery_active", false): labels.append("肺部手术已生效")
	return labels

static func nathaniel_status(player: Player) -> Dictionary:
	if not player.nathaniel_enabled or player.general_name != "纳撒尼尔·艾尔可霍":
		return {}
	return {"slim": player.nathaniel_slim, "extra_draw": player.nathaniel_extra_draw}

static func nathaniel_labels(status: Dictionary) -> Array[String]:
	if status.is_empty(): return []
	var labels: Array[String] = ["已减肥" if status.slim else "减肥前"]
	if status.extra_draw: labels.append("英姿：摸牌阶段多摸一张")
	return labels

static func steve_status(player: Player) -> Dictionary:
	if not player.steve_learning_enabled and player.general_name != "史蒂夫·UB":
		return {}
	return {
		"learned": player.steve_learned_skill,
		"yingzi_version": int(player.steve_yingzi_version),
		"native_nathaniel_form": player.steve_native_nathaniel_form,
		"kneel_relearn_window": player.steve_kneel_relearn_window,
		"review_round": player.steve_review_round,
		"extra_draw": player.nathaniel_extra_draw,
	}

static func steve_labels(status: Dictionary) -> Array[String]:
	if status.is_empty():
		return []
	var labels: Array[String] = []
	var learned: String = str(status.get("learned", ""))
	if learned.is_empty():
		labels.append("已学习：无")
	elif learned == "英姿":
		var ver := int(status.get("yingzi_version", 0))
		var suffix := "（比尔版）" if ver == int(Player.YingziVersion.BILL) else ("（纳撒尼尔版）" if ver == int(Player.YingziVersion.NATHANIEL) else "")
		labels.append("已学习：英姿" + suffix)
	else:
		labels.append("已学习：" + learned)
	var form := int(status.get("native_nathaniel_form", 0))
	if form == 1:
		labels.append("永久形态：英姿+增肥")
	elif form == 2:
		labels.append("永久形态：减肥+减肥成功")
	if status.get("extra_draw", false):
		labels.append("英姿：摸牌阶段多摸一张")
	if status.get("kneel_relearn_window", false):
		labels.append("已学回【下跪】，可主动解除")
	return labels

static func henry_status(player: Player) -> Dictionary:
	if not player.henry_universal_slots_active and player.henry_skills.is_empty() and not player.henry_tanwei_active and player.henry_disabled_standard_slots.is_empty():
		return {}
	return {
		"universal": player.henry_universal_slots_active,
		"slots": player.available_equip_slot_count(),
		"disabled_slots": player.henry_disabled_standard_slots.duplicate(),
		"skills": player.henry_skills.duplicate(),
		"tanwei": player.henry_tanwei_active,
	}

static func henry_labels(status: Dictionary) -> Array[String]:
	if status.is_empty():
		return []
	var labels: Array[String] = []
	if status.get("universal", false):
		labels.append("通用装备栏：%d" % int(status.get("slots", 0)))
	elif not status.get("disabled_slots", []).is_empty():
		labels.append("已弃装备位：%d" % (status.get("disabled_slots", []) as Array).size())
	var hskills: Array = status.get("skills", [])
	if not hskills.is_empty():
		labels.append("已获☆技能：" + "、".join(hskills.map(func(s): return "【%s】" % str(s))))
	if status.get("tanwei", false):
		labels.append("状态：【叹为观止】")
	return labels


static func shared_hand_label(row: Dictionary) -> String:
	var names: Array[String] = []
	for sub in row.concrete:
		names.append(CardData.get_type_name(sub))
	if row.blank_count > 0:
		names.append("%d 张任意牌" % row.blank_count)
	return "%s 的共享手牌 · %s" % [row.name, "、".join(names) if not names.is_empty() else "空手"]

static func capture(players: Array, actor: Player, phase: int, revision: int) -> Dictionary:
	var visible: Array = []
	for p in players:
		var equipment: Dictionary = {}
		for slot in p.equipment:
			equipment[slot] = p.equipment[slot]
		var judgments: Array = []
		for card in p.judgment_cards:
			judgments.append(card.sub_type)
		visible.append({"seat": p.seat_index, "hp": p.hp, "max_hp": p.max_hp,
			"dead": p.is_dead(), "dying": p.is_dying(), "general": p.general_name,
			"identity": visible_identity(p, actor), "gender": p.gender,
			"hand_count": p.hand_size(), "equipment": equipment,
			"judgments": judgments, "chained": p.chained, "facedown": p.facedown})
		if p.general_name == Player.TOM_GENERAL: visible.back()["tom_form"] = "back" if p.facedown else "front"
		if p.philipp_sealed: visible.back()["philipp_sealed"] = true
		if p.tim_equip_nullified: visible.back()["tim_equip_nullified"] = true
		var buqu_pending: int = p.pending_buqu_amount()
		if buqu_pending > 0: visible.back()["buqu_pending"] = buqu_pending
		if p.has_philipp_han() or p.philipp_han_marks > 0 or p.philipp_han_pending_marks > 0:
			visible.back()["han"] = p.philipp_han_marks
			visible.back()["han_pending"] = p.philipp_han_pending_marks
		if p.total_good_deed_marks() > 0: visible.back()["good_deed_marks"] = p.total_good_deed_marks()
		if p.tuanfei_extra_draws > 0: visible.back()["tuanfei_extra_draws"] = p.tuanfei_extra_draws
		if p.total_basketball_marks() > 0: visible.back()["basketball_marks"] = p.total_basketball_marks()
		if p.has_playing_basketball_status(): visible.back()["playing_basketball"] = true
		var disabled_skills = p.active_ei_disabled_skills()
		if not disabled_skills.is_empty(): visible.back()["ei_disabled_skills"] = disabled_skills
		if p.sunny_time_phase_dive_mode > 0 and p.has_sunny_time_phase_dive():
			visible.back()["phase_dive_mode"] = p.sunny_time_phase_dive_mode
		if (p.jack_angle_enabled and p.general_name == "杰克·安格") or p.has_jack_revenge() or p.has_jack_gang() or p.jack_prestige > 0:
			visible.back()["jack_prestige"] = p.jack_prestige
		var status = sally_status(p)
		if not status.is_empty(): visible.back()["sally"] = status
		var form = nathaniel_status(p)
		if not form.is_empty(): visible.back()["nathaniel"] = form
		var steve = steve_status(p)
		if not steve.is_empty(): visible.back()["steve"] = steve
		if p.has_active_jack_bird_sqrt2(): visible.back()["jack_bird_sqrt2"] = true
		var henry = henry_status(p)
		if not henry.is_empty(): visible.back()["henry"] = henry
		var ench: Dictionary = p.mount_enchant_summary()
		if not ench.is_empty(): visible.back()["mount_enchants"] = ench
	var own_cards: Array = []
	for zone in ["hand", "determined_cards"]:
		var cards: Array = actor.get(zone)
		for index in cards.size():
			var card = cards[index]
			own_cards.append({"zone": zone, "index": index,
				"sub": -1 if card == null else card.sub_type})
	return {"actor": actor.seat_index, "phase": phase, "revision": revision,
		"players": visible, "own_cards": own_cards}
