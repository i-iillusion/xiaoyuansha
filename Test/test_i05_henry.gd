extends SceneTree

const HENRY = "亨利·瑟提"
const PHYSICAL = EffectChain.DamageType.PHYSICAL
const FIRE = EffectChain.DamageType.FIRE

var checks := 0
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print(("PASS: " if ok else "FAIL: ") + description)

func henry_fixture(count: int = 5, mode: String = GameModes.FREE_FOR_ALL) -> GameManager:
	var game = load("res://Test/h02_integration_cases.gd").new().fixture(self, count, mode)
	game.lan_enabled = true
	game._nullify_override = func(): return false
	game._dodge_override = func(): return false
	game._sacrifice_actor_override = func(_p, _t, _a): return false
	game._paixiong_override = func(): return false
	game._aoe_override = func(): return false
	game._equip_pick_override = Callable()
	game._hand_discard_override = func(snapshot, cnt, _mandatory): return snapshot.defaults(cnt)
	game._christine_ei_override = Callable()
	game._tim_breath_ask_override = Callable()
	game._tim_breath_win_override = Callable()
	game._tim_penalty_targets_override = Callable()
	game._rps_override = Callable()
	game._henry_haoqing_override = Callable()
	game._henry_youbei_override = Callable()
	game._henry_quren_override = Callable()
	game._henry_xuyi_override = Callable()
	game._henry_qiangshou_targets_override = Callable()
	game._henry_qiangshou_strike_override = Callable()
	game._henry_borrowed_weapon_override = Callable()
	game._borrowed_extra_targets_override = Callable()
	for p in game.players:
		p.hand.clear()
		p.determined_cards.clear()
		p.judgment_cards.clear()
		p.general_name = "稻草人"
		p.gender = "male"
		p.max_hp = 5
		p.hp = 5
		p.henry_haoqing_enabled = false
		p.henry_youbei_enabled = false
		p.henry_universal_slots_active = false
		p.henry_equip_slot_count = 6
		p.henry_skills.assign([])
		p.henry_tanwei_active = false
		p.henry_disabled_standard_slots.assign([])
		p.steve_learning_enabled = false
		p.tim_breath_enabled = false
		p.tim_penalty_enabled = false
		p.tim_equip_nullified = false
		p.christine_ei_enabled = false
		p.christine_yourong_enabled = false
		p.sunny_time_fracture_enabled = false
	var hero: Player = game.players[0]
	hero.general_name = HENRY
	hero.gender = "male"
	hero.max_hp = 4
	hero.hp = 4
	hero.henry_haoqing_enabled = true
	hero.henry_youbei_enabled = true
	hero.henry_universal_slots_active = true
	hero.henry_equip_slot_count = 6
	for p in game.players:
		p.capture_game_start_state()
	game.turn_manager.current_player_idx = 0
	game.turn_manager.play_actor_idx = 0
	game.turn_manager.current_phase = TurnManager.Phase.PLAY
	game._set_input_player(hero)
	return game

func dispose_game(game) -> void:
	await load("res://Test/i05_sally_jiegui_cases.gd").new().dispose(self, game)

func run():
	await load("res://Test/i05_henry_public_opening_cases.gd").new().run(self)
	await check_haoqing_closed_discard_and_secret_strikes()
	await check_haoqing_swaps_and_direct_defeat()
	await check_universal_slots_and_multi_equipment()
	await check_youbei_and_tanwei_awakening()
	await check_quren_base_and_upgraded()
	await check_xuyi_strike_fangtian_and_upgraded()
	await check_qiangshou_three_branches_and_targets()
	await check_cross_general_ub_q54_breath_benny_and_sage()
	print("RESULT: %d asserts, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

func check_haoqing_closed_discard_and_secret_strikes() -> void:
	var game := henry_fixture(3)
	var hero: Player = game.players[0]
	var first: Player = game.players[1]
	var second: Player = game.players[2]
	hero.equip_card_to_slot("equip_1", CardBase.create(CardData.CardSubType.LIANNU))
	hero.equip_card_to_slot("equip_2", CardBase.create(CardData.CardSubType.SILVER_LION))
	game._henry_haoqing_override = func(_p, _valid): return {"dir": "slot_to_hp", "amount": 5}
	var close := func(): game._choice_prompt_stack.back().overlay.queue_free()
	close.call_deferred()
	await game._perform_henry_haoqing(hero)
	check(hero.max_hp == 4 and hero.available_equip_slot_count() == 6 and hero.equipment.size() == 2
		and not game.turn_manager.phase_skill_used("henry_haoqing", hero.seat_index),
		"Closing equipment selection leaves the complete old Haoqing state")
	await dispose_game(game)
	game = henry_fixture(5)
	hero = game.players[0]
	first = game.players[1]
	second = game.players[2]
	var bridge := LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	hero.henry_skills.assign(["强首裂颅"])
	first.hand.assign([CardBase.create(CardData.CardSubType.STRIKE)])
	second.hand.assign([CardBase.create(CardData.CardSubType.FIRE_STRIKE)])
	game._rps_override = func(body): return GameManager.RPS_ROCK if body == first else GameManager.RPS_SCISSORS
	var completed := []
	var run_skill := func():
		await game._perform_henry_qiangshou(hero, [first, second])
		completed.append(true)
	run_skill.call()
	await process_frame
	var a: Array = bridge.snapshot(first.seat_index).controls
	var b: Array = bridge.snapshot(second.seat_index).controls
	check(a.size() == 2 and b.size() == 2 and bridge.snapshot(hero.seat_index).controls.is_empty(),
		"Both seats receive their own private controls before either submits")
	if a.size() == 2 and b.size() == 2:
		check(not bridge.submit(first.seat_index, b[0].id) and bridge.submit(second.seat_index, b[0].id),
			"The second seat can submit first; a different seat cannot use its token")
		check(first.hand_size() == 1 and second.hand_size() == 1
			and bridge.snapshot(first.seat_index).controls == a
			and not bridge.submit(second.seat_index, b[0].id),
			"One submission stays private, consumes no card, and cannot replay")
		check(bridge.submit(first.seat_index, a[0].id), "First seat can use its original token after second seat answers")
	await process_frame
	await process_frame
	check(completed == [true] and first.hand_size() == 0 and second.hand_size() == 0 and second.facedown,
		"Both answers settle exactly once and resume play")
	bridge.game = null
	bridge.queue_free()
	await dispose_game(game)


func check_haoqing_swaps_and_direct_defeat():
	# 1. Partial hp_to_slot, slot_to_hp, no heal, clamped hp, play-phase limit, excess discard w/ Silver Lion
	var game := henry_fixture(5)
	var hero: Player = game.players[0]
	var lion := CardBase.create(CardData.CardSubType.SILVER_LION)
	var sword := CardBase.create(CardData.CardSubType.QINGGANG_SWORD)
	var bow := CardBase.create(CardData.CardSubType.QILING_BOW)
	var skirt := CardBase.create(CardData.CardSubType.BAIHUA_SKIRT)
	hero.equip_card_to_slot("equip_1", lion)
	hero.equip_card_to_slot("equip_2", sword)
	hero.equip_card_to_slot("equip_3", bow)
	hero.equip_card_to_slot("equip_4", skirt)
	hero.hp = 2
	game._henry_haoqing_override = func(_p, _v): return {"dir": "slot_to_hp", "amount": 4, "discard_slots": ["equip_1", "equip_3"]}
	await game._perform_henry_haoqing(hero)
	check(hero.max_hp == 8 and hero.henry_equip_slot_count == 2 and hero.hp == 3
		and hero.equipment.size() == 2 and hero.equipment.get("equip_1", -1) == CardData.CardSubType.QINGGANG_SWORD
		and hero.equipment.get("equip_2", -1) == CardData.CardSubType.BAIHUA_SKIRT
		and game.deck._discard.has(lion) and game.deck._discard.has(bow)
		and not game._can_use_henry_haoqing(hero),
		"I05s-Q1A slot_to_hp trades partial count, discards chosen excess items firing Silver Lion (+1 HP, not full heal), compacts slots, and is once per phase")
	# Reset phase usage for hp_to_slot clamp test
	game.turn_manager.set_phase_skill_used("henry_haoqing", false, hero.seat_index)
	hero.hp = 7
	game._henry_haoqing_override = func(_p, _v): return {"dir": "hp_to_slot", "amount": 5}
	await game._perform_henry_haoqing(hero)
	check(hero.max_hp == 3 and hero.hp == 3 and hero.henry_equip_slot_count == 7,
		"I05s-Q1A hp_to_slot clamps current hp down to reduced max_hp")
	await dispose_game(game)

	# 2. max_hp == 0 -> Direct defeat: bypasses dying rescue, Sage Protection, Yudaxi; triggers Sunny Time Fracture
	var gd := henry_fixture(5, GameModes.CLASSIC)
	var h: Player = gd.players[0]
	var lord: Player = gd.players[1]
	var sunny: Player = gd.players[2]
	lord.identity = "主公"; lord.identity_revealed = true
	h.identity = "忠臣"
	sunny.identity = "忠臣"
	gd.players[3].identity = "内奸"
	gd.players[4].identity = "反贼"
	h.max_hp = 2; h.hp = 2
	h.hand.assign([CardBase.create(CardData.CardSubType.PEACH)])
	var sage := CardBase.create(CardData.CardSubType.SAGE_PROTECTION)
	h.equip_card_to_slot("equip_1", sage)
	h.sage_activated = true
	sunny.general_name = "桑尼·泰姆"
	sunny.sunny_time_fracture_enabled = true
	var rescue_offered := [false]
	gd._dying_peach_override = func():
		rescue_offered[0] = true
		return -1
	gd._rescue_choice_override = func(_d, _r):
		rescue_offered[0] = true
		return 0
	gd._henry_haoqing_override = func(_p, _v): return {"dir": "hp_to_slot", "amount": 2}
	gd.lan_enabled = false # Let the nonlocal Sunny complete the real extra turn.
	gd.ai_pacer.speed = AiActionPacer.Speed.FAST
	await gd._perform_henry_haoqing(h)
	var fracture_logged := false
	for ev in gd.action_history.packet(0).get("entries", []):
		if "时空断裂" in str(ev.get("text", "")):
			fracture_logged = true
			break
	check(h.is_dead() and h.max_hp == 0 and h.hp == 0
		and not rescue_offered[0] and fracture_logged
		and gd.deck._discard.has(sage) and h.hand.size() == 0,
		"I05s-Q1A max_hp -> 0 triggers direct defeat (bypasses Peach/Sage) and still triggers Sunny Time Fracture")
	await dispose_game(gd)

func check_universal_slots_and_multi_equipment():
	var game := henry_fixture(5)
	var hero: Player = game.players[0]
	var p1: Player = game.players[1]
	var p2: Player = game.players[2]
	# 1. Mixed multi-weapon, multi-armor, mount stacking & name uniqueness & hidden rejection
	hero.equip_card_to_slot("equip_1", CardBase.create(CardData.CardSubType.ZHUGE_LIANNU))
	hero.equip_card_to_slot("equip_2", CardBase.create(CardData.CardSubType.QILING_BOW))
	hero.equip_card_to_slot("equip_3", CardBase.create(CardData.CardSubType.RAGING_AXE))
	hero.equip_card_to_slot("equip_4", CardBase.create(CardData.CardSubType.SHENGGUANG_BAIYI))
	hero.equip_card_to_slot("equip_5", CardBase.create(CardData.CardSubType.TENGJIA))
	hero.equip_card_to_slot("equip_6", CardBase.create(CardData.CardSubType.MOUNT_PLUS))
	hero.wine_stacks = 2
	check(not hero.equip_hidden_card_to_slot("equip_1", CardBase.create(CardData.CardSubType.HIDDEN_EQUIPMENT))
		and hero.strike_limit() == -1 and hero.wine_attack_bonus() == 2
		and hero.hand_limit() == hero.hp + 2
		and not game._get_strike_targets(p1).has(hero)
		and game._get_strike_targets(hero).has(p2),
		"I05s-Q1B multi-weapons & multi-armors coexist (Zhuge + Qiling + Raging Axe + Shengguang + Tengjia), hidden equip rejected")
	# Name uniqueness prevents playing duplicate weapon even into free universal slot
	var extra_hero := henry_fixture(4)
	var eh: Player = extra_hero.players[0]
	var qg := CardBase.create(CardData.CardSubType.QINGGANG_SWORD)
	var dup_qg := CardBase.create(CardData.CardSubType.QINGGANG_SWORD)
	eh.hand.assign([qg, dup_qg])
	await extra_hero.play_card(CardData.CardSubType.QINGGANG_SWORD)
	await extra_hero.play_card(CardData.CardSubType.QINGGANG_SWORD)
	check(eh.equipment.size() == 1 and eh.hand.size() == 1,
		"I05s-Q1B name uniqueness blocks duplicate equipment play even with free universal slots")
	await dispose_game(extra_hero)

	# 2. Full-slot replace any slot
	var mule := CardBase.create(CardData.CardSubType.MULE_MINUS)
	hero.hand.assign([mule])
	game._mount_replace_override = func(): return "equip_5"
	await game.play_card(CardData.CardSubType.MULE_MINUS)
	game._mount_replace_override = Callable()
	check(hero.equipment.get("equip_5", -1) == CardData.CardSubType.MULE_MINUS and hero.equipment.size() == 6,
		"I05s-Q1B full 6 universal slots allow replacing any chosen slot with any category")
	await dispose_game(game)

	# 3. Sword-vs-Shield mutual discard drops ONLY matching pair (Ice Sword vs Liehuo Shield, keeps Qinggang & Renwang)
	var g3 := henry_fixture(3)
	var h3: Player = g3.players[0]
	var t3: Player = g3.players[1]
	t3.henry_universal_slots_active = true; t3.henry_equip_slot_count = 6
	h3.equip_card_to_slot("equip_1", CardBase.create(CardData.CardSubType.ICE_SWORD))
	h3.equip_card_to_slot("equip_2", CardBase.create(CardData.CardSubType.QINGGANG_SWORD))
	t3.equip_card_to_slot("equip_1", CardBase.create(CardData.CardSubType.LIEHUO_SHIELD))
	t3.equip_card_to_slot("equip_2", CardBase.create(CardData.CardSubType.RENWANG_DUN))
	var strike3 := CardBase.create(CardData.CardSubType.STRIKE)
	h3.hand.assign([strike3])
	g3._chixiong_activate_override = func(): return false
	await g3._execute_single_strike(h3, t3, strike3, CardData.CardSubType.STRIKE, PHYSICAL, 1)
	check(not h3.equipment.has("equip_1") and h3.equipment.get("equip_2", -1) == CardData.CardSubType.QINGGANG_SWORD
		and not t3.equipment.has("equip_1") and t3.equipment.get("equip_2", -1) == CardData.CardSubType.RENWANG_DUN,
		"I05s-Q1B sword-vs-shield mutual discard removes only the matching pair and preserves non-matching weapons/armors")
	await dispose_game(g3)

	# 4. Borrowed Sword multi-weapon decline -> caster picks 1 weapon (Option 1)
	var g4 := henry_fixture(3)
	var caster: Player = g4.players[0]
	var h4: Player = g4.players[1]
	caster.general_name = "稻草人"; caster.henry_haoqing_enabled = false; caster.henry_youbei_enabled = false; caster.henry_universal_slots_active = false
	h4.general_name = HENRY; h4.henry_haoqing_enabled = true; h4.henry_youbei_enabled = true; h4.henry_universal_slots_active = true; h4.henry_equip_slot_count = 6
	h4.equip_card_to_slot("equip_1", CardBase.create(CardData.CardSubType.QINGGANG_SWORD))
	var picked_bow := CardBase.create(CardData.CardSubType.QILING_BOW)
	h4.equip_card_to_slot("equip_2", picked_bow)
	caster.hand.assign([CardBase.create(CardData.CardSubType.BORROWED_SWORD)])
	g4._borrowed_second_target_override = func(cands): return cands.find(g4.players[2])
	g4._ai_response_override = func(_v, _ctx, _o): return -1
	g4._henry_borrowed_weapon_override = func(_u, _v, _wslots, _val): return "equip_2"
	var bs_actions: Array[CardActionEvent] = [g4._record_card_action(caster, caster.hand[0], CardActionEvent.Kind.USE, true, false, [h4])]
	await g4._resolve_paid_borrowed_sword(caster, h4, bs_actions)
	check(caster.determined_cards.has(picked_bow)
		and h4.equipment.get("equip_1", -1) == CardData.CardSubType.QINGGANG_SWORD and not h4.equipment.has("equip_2"),
		"I05s-Q1B Borrowed Sword decline against multi-weapon Henry lets caster pick 1 weapon")
	await dispose_game(g4)

	# 5. Max 【没用】 category rules between Henry universal and standard player + hidden rejection
	var g5 := henry_fixture(3)
	var max_p: Player = g5.players[0]
	var h5: Player = g5.players[1]
	max_p.general_name = "麦克斯·欧尼斯特"; max_p.henry_haoqing_enabled = false; max_p.henry_youbei_enabled = false; max_p.henry_universal_slots_active = false
	h5.general_name = HENRY; h5.henry_haoqing_enabled = true; h5.henry_youbei_enabled = true; h5.henry_universal_slots_active = true; h5.henry_equip_slot_count = 6
	var h_weapon := CardBase.create(CardData.CardSubType.GUDING_BLADE)
	var h_armor := CardBase.create(CardData.CardSubType.ZHANQI)
	h5.equip_card_to_slot("equip_1", h_weapon)
	h5.equip_card_to_slot("equip_2", h_armor)
	var m_hidden := CardBase.create(CardData.CardSubType.HIDDEN_EQUIPMENT)
	m_hidden.hidden_category = "mount"
	max_p.equip_hidden_card_to_slot("mount_1", m_hidden)
	var pairs_hidden := g5._benny_swap_pairs(h5, max_p, [])
	check(not pairs_hidden.any(func(e): return e.slot_b == "mount_1"),
		"I05s-Q1B Meiyong rejects transferring hidden equipment into Henry universal slot")
	max_p.remove_equipment("mount_1", false)
	var h_lion := CardBase.create(CardData.CardSubType.SILVER_LION)
	h5.equip_card_to_slot("equip_3", h_lion)
	h5.hp = 2
	# Reject putting armor into standard weapon slot WITHOUT triggering bogus Silver Lion heal
	check(not g5._swap_equip_slot(h5, "equip_3", max_p, "weapon") and h5.hp == 2 and h5.equipment.get("equip_3", -1) == CardData.CardSubType.SILVER_LION,
		"I05s-Q1B Meiyong rejects category-mismatched transfer into standard slot cleanly")
	# Allow weapon into standard weapon slot even from Henry equip_1, and mount/armor cross-checks work
	check(g5._swap_equip_slot(h5, "equip_1", max_p, "weapon")
		and max_p.equipment.get("weapon", -1) == CardData.CardSubType.GUDING_BLADE and not h5.equipment.has("equip_1"),
		"I05s-Q1B Meiyong swaps weapon from Henry equip_1 into standard weapon slot cleanly")
	await dispose_game(g5)

func check_youbei_and_tanwei_awakening():
	var game := henry_fixture(4)
	var hero: Player = game.players[0]
	var seal_owner: Player = game.players[1]
	# Pre-verify strict upgrade prerequisite (5/6 unavailable initially)
	check(game._henry_youbei_options(hero).size() == 4
		and not game._henry_youbei_options(hero).any(func(o): return "·升" in str(o.skill)),
		"I05s-Q2A upgrades unavailable before tanwei_active and base skill")
	# Unlimited uses & occupied/empty discard with Silver Lion heal
	var lion := CardBase.create(CardData.CardSubType.SILVER_LION)
	hero.equip_card_to_slot("equip_2", lion)
	hero.hp = 2
	game._henry_youbei_override = func(_p, _opts, _slots, _v): return {"skill": "屈人之威", "slots": ["equip_2"]}
	await game._perform_henry_youbei(hero)
	check(hero.henry_skills == ["屈人之威"] and hero.henry_equip_slot_count == 5 and hero.hp == 3
		and game.deck._discard.has(lion) and game._can_use_henry_youbei(hero),
		"I05s-Q2A discarding occupied equip_2 compacts slots, fires Silver Lion heal, and remains usable unlimited times in phase")
	# Non-duplicate guard & no trigger when sealed / equip nullified / slots > 0
	check(not game._henry_youbei_options(hero).any(func(o): return str(o.skill) == "屈人之威"),
		"I05s-Q2A cannot re-pick already owned skill")
	game._henry_youbei_override = func(_p, _opts, _slots, _v): return {"skill": "强首裂颅", "slots": ["equip_1", "equip_2", "equip_3"]}
	await game._perform_henry_youbei(hero)
	hero.tim_equip_nullified = true
	await game._check_henry_tanwei_trigger(hero)
	check(hero.henry_equip_slot_count == 2 and not hero.henry_tanwei_active,
		"I05s-Q2B Penalty Game (slots > 0) never triggers tanwei")
	hero.tim_equip_nullified = false
	# 1 slot remaining + picking 叹为观止 -> drops to 0 slots -> immediately awakens, draws 2, permanently tanwei_active!
	game._henry_youbei_override = func(_p, _opts, _slots, _v): return {"skill": "蓄意轰拳", "slots": ["equip_1"]}
	await game._perform_henry_youbei(hero)
	hero.philipp_sealed = true
	hero.henry_equip_slot_count = 0
	hero.henry_skills.append("叹为观止")
	await game._check_henry_tanwei_trigger(hero)
	check(not hero.henry_tanwei_active, "I05s-Q2B philipp_sealed blocks tanwei awakening while sealed")
	hero.philipp_sealed = false
	hero.henry_skills.erase("叹为观止")
	hero.henry_equip_slot_count = 1
	var hand_before := hero.hand_size()
	game._henry_youbei_override = func(_p, _opts, _slots, _v): return {"skill": "叹为观止", "slots": ["equip_1"]}
	await game._perform_henry_youbei(hero)
	check(hero.henry_equip_slot_count == 0 and hero.henry_tanwei_active and hero.hand_size() == hand_before + 2,
		"I05s-Q2B discarding last 1 slot to pick 叹为观止 immediately triggers awakening and draws 2")
	# Gain 2 slots back via Haoqing -> tanwei_active stays true! Check strict Option 5 & 6 upgrades
	game._henry_haoqing_override = func(_p, _v): return {"dir": "hp_to_slot", "amount": 2}
	await game._perform_henry_haoqing(hero)
	var opt_skills := game._henry_youbei_options(hero).map(func(o): return str(o.skill))
	check(hero.henry_tanwei_active and hero.henry_equip_slot_count == 2
		and opt_skills == ["屈人之威·升", "蓄意轰拳·升"],
		"I05s-Q2A/Q2B tanwei stays active after regaining slots and unlocks upgrades strictly for held base skills")
	game._henry_youbei_override = func(_p, _opts, _slots, _v): return {"skill": "屈人之威·升", "slots": ["equip_1"]}
	await game._perform_henry_youbei(hero)
	var after_up := game._henry_youbei_options(hero).map(func(o): return str(o.skill))
	check(hero.henry_skills.has("屈人之威·升") and not hero.henry_skills.has("屈人之威")
		and after_up == ["蓄意轰拳·升"],
		"I05s-Q2A upgraded skill replaces base skill and blocks re-picking base skill")
	await dispose_game(game)

func check_quren_base_and_upgraded():
	# 1. Mutual holders, ·升 draw 1 before replay, once per pindian per holder
	var game := henry_fixture(3)
	var hero: Player = game.players[0]
	var opp: Player = game.players[1]
	hero.henry_skills.assign(["屈人之威·升"])
	opp.general_name = HENRY; opp.henry_skills.assign(["屈人之威"])
	var rps_seq := [
		[GameManager.RPS_SCISSORS, GameManager.RPS_ROCK],  # Round 1: hero loses -> hero triggers 屈人之威·升 (+1 card)
		[GameManager.RPS_ROCK, GameManager.RPS_SCISSORS],  # Round 2: opp loses -> opp triggers 屈人之威
		[GameManager.RPS_SCISSORS, GameManager.RPS_ROCK],  # Round 3: hero loses again -> cannot re-trigger own 屈人之威
	]
	var rps_idx := [0]
	var seen_quren: Array = []
	game._rps_override = func(p):
		var pair: Array = rps_seq[mini(rps_idx[0] / 2, rps_seq.size() - 1)]
		var ans: int = pair[0] if p == hero else pair[1]
		rps_idx[0] += 1
		return ans
	game._henry_quren_override = func(loser, sk_name, _opp, _v):
		seen_quren.append([loser, sk_name])
		return true
	var res := await game._do_ping_dian(hero, opp)
	check(res == GameManager.RPS_LOSE and hero.hand_size() == 1
		and seen_quren.size() == 2 and seen_quren[0] == [hero, "屈人之威·升"] and seen_quren[1] == [opp, "屈人之威"],
		"I05s-Q3 Quren·Up draws 1 and replays once, mutual holder replays on flip, no second replay for same holder")
	await dispose_game(game)

	# 2. Zhuangsha single-guess rematch vs Empty + Tim Penalty Game sole final loser rematch
	var g2 := henry_fixture(4)
	var h2: Player = g2.players[0]
	var emp: Player = g2.players[1]
	var tim: Player = g2.players[2]
	h2.henry_skills.assign(["屈人之威"])
	emp.general_name = "安普提·斯丢皮得"
	var z_calls := [0]
	g2._rps_override = func(p):
		z_calls[0] += 1
		if z_calls[0] <= 2:
			return GameManager.RPS_SCISSORS if p == h2 else GameManager.RPS_ROCK
		return GameManager.RPS_ROCK if p == h2 else GameManager.RPS_SCISSORS
	g2._henry_quren_override = func(loser, _sk, opp_label, _v):
		return loser == h2 and opp_label == emp.player_name
	var zr := await g2._do_ping_dian_once_with_quren(h2, emp)
	check(zr == GameManager.RPS_WIN, "I05s-Q3 Quren applies to single-guess Zhuangsha rematch vs Empty")

	# Penalty game: round 1 p3 wins & exits leaving [h2, emp]; round 2 h2 is sole final loser -> replays [h2, emp], NOT p3!
	var p3: Player = g2.players[3]
	tim.general_name = "蒂姆·斯哈"; tim.tim_penalty_enabled = true
	var round_participants: Array = []
	var emp_seen_r1 := [false]
	var quren_replayed := [false]
	g2._tim_penalty_targets_override = func(_t, _cands, _v): return [p3, h2, emp]
	g2._rps_override = func(p):
		round_participants.append(p)
		if p == p3 or p == tim:
			return GameManager.RPS_ROCK
		if p == emp:
			if not emp_seen_r1[0]:
				emp_seen_r1[0] = true
				return GameManager.RPS_SCISSORS
			return GameManager.RPS_SCISSORS if quren_replayed[0] else GameManager.RPS_ROCK
		# p == h2
		return GameManager.RPS_ROCK if quren_replayed[0] else GameManager.RPS_SCISSORS
	g2.turn_manager.current_player_idx = tim.seat_index
	g2.turn_manager.play_actor_idx = tim.seat_index
	g2._set_input_player(tim)
	g2._henry_quren_override = func(loser, _sk, _lbl, _v):
		if loser == h2:
			quren_replayed[0] = true
			return true
		return false
	await g2._perform_tim_penalty(tim)
	check(quren_replayed[0] and emp.tim_equip_nullified and not h2.tim_equip_nullified and round_participants.size() == 8
		and round_participants.slice(6) == [h2, emp],
		"I05s-Q3 Penalty Game sole final loser replays only last round participants")
	await dispose_game(g2)

func check_xuyi_strike_fangtian_and_upgraded():
	var game := henry_fixture(5)
	var hero: Player = game.players[0]
	var attacker: Player = game.players[3]  # distance 2 without +1, put +1 on attacker -> distance 3!
	var side_in: Player = game.players[1]   # distance 1 from hero
	var side_out: Player = game.players[2]  # distance 2 from hero
	hero.henry_skills.assign(["蓄意轰拳·升"])
	hero.equip_card_to_slot("equip_1", CardBase.create(CardData.CardSubType.FANGTIAN_HALBERD))
	attacker.equip_card_to_slot("mount_1", CardBase.create(CardData.CardSubType.MOUNT_PLUS))
	hero.hand.assign([CardBase.create(CardData.CardSubType.STRIKE)])
	var extra_seen: Array = []
	game._henry_xuyi_override = func(_v, _src, subs, bonus, _val):
		extra_seen.append(bonus)
		return subs[0] if not subs.is_empty() else -1
	game._borrowed_extra_targets_override = func(_f, second, cands):
		extra_seen.append(cands.duplicate())
		return [second, side_in]
	# Pre-verify 0 damage prevented by BAIHUA_SKIRT at 1 HP does not trigger
	hero.hp = 1
	hero.equip_card_to_slot("equip_2", CardBase.create(CardData.CardSubType.BAIHUA_SKIRT))
	var chain0 := game._new_damage_chain(attacker, hero, null, 1, PHYSICAL)
	chain0.skip_targeting = true; chain0.skip_response = true
	await chain0.start(); await game._finish_damage_chain(chain0)
	check(extra_seen.is_empty() and hero.hand_size() == 1,
		"I05s-Q4 prevented 0 damage never triggers Xuyi")
	hero.remove_equipment("equip_2")
	hero.hp = 4
	# Consume 1 strike on play phase first to ensure Xuyi does NOT use play-phase quota
	var ak: Variant = ActorIdentity.key_for(game.players, game.unit_registry, hero)
	game.turn_manager.use_strike(ak)
	# Take 2 fire damage -> survive with 2 HP -> trigger Xuyi·Up (+2 dmg) on attacker + side_in (ignoring side_out)
	var chain2 := game._new_damage_chain(attacker, hero, null, 2, FIRE)
	chain2.skip_targeting = true; chain2.skip_response = true
	await chain2.start(); await game._finish_damage_chain(chain2)
	check(hero.hp == 2 and hero.hand_size() == 0
		and extra_seen.size() == 2 and extra_seen[0] == 2
		and extra_seen[1].has(attacker) and extra_seen[1].has(side_in) and not extra_seen[1].has(side_out)
		and attacker.hp == 2 and side_in.hp == 2,
		"I05s-Q4 Xuyi·Up triggers after real damage ignoring distance & strike quota, restricts Fangtian extras to attack range, and adds +applied_amount to ALL targets")
	await dispose_game(game)

func check_qiangshou_three_branches_and_targets():
	var game := henry_fixture(4)
	var hero: Player = game.players[0]
	var a: Player = game.players[1]
	var b: Player = game.players[2]
	var facedown_p: Player = game.players[3]
	hero.henry_skills.assign(["强首裂颅"])
	a.hand.assign([CardBase.create(CardData.CardSubType.DODGE)])
	b.hand.assign([CardBase.create(CardData.CardSubType.DODGE)])
	facedown_p.facedown = true
	facedown_p.hand.assign([CardBase.create(CardData.CardSubType.STRIKE)])
	var cands := game._henry_qiangshou_candidates(hero)
	check(not cands.has(hero) and cands.has(a) and cands.has(b) and cands.has(facedown_p),
		"I05s-Q5A Qiangshou excludes self and includes facedown players with hand cards")
	# Branch 0: neither plays Strike -> Henry draws 1
	game._henry_qiangshou_targets_override = func(_p, _c, _v): return [a, b]
	game._henry_qiangshou_strike_override = func(_r, _o, _subs, _v): return -1
	await game._perform_henry_qiangshou(hero)
	check(hero.hand_size() == 1 and not game._can_use_henry_qiangshou(hero),
		"I05s-Q5A 0 strikes -> actor draws 1 and skill is once per play phase")
	# Branch 1: only striker plays Strike -> draws 2 then deals 2 physical dmg to other
	game.turn_manager.set_phase_skill_used("henry_qiangshou", false, hero.seat_index)
	a.hand.assign([CardBase.create(CardData.CardSubType.STRIKE)])
	b.hand.assign([CardBase.create(CardData.CardSubType.DODGE)])
	game._henry_qiangshou_strike_override = func(resp, _o, subs, _v): return subs[0] if resp == a and not subs.is_empty() else -1
	await game._perform_henry_qiangshou(hero)
	check(a.hand_size() == 2 and b.hp == 3,
		"I05s-Q5A 1 strike -> striker discards Strike, draws 2, deals 2 physical dmg to non-striker")
	# Branch 2: both play Strike -> 1v1 pindian, loser flips facedown (with Quren!)
	game.turn_manager.set_phase_skill_used("henry_qiangshou", false, hero.seat_index)
	a.hand.assign([CardBase.create(CardData.CardSubType.STRIKE)])
	b.hand.assign([CardBase.create(CardData.CardSubType.STRIKE)])
	b.general_name = HENRY; b.henry_skills.assign(["屈人之威"])
	var rp_round := [0]
	game._rps_override = func(p):
		rp_round[0] += 1
		if rp_round[0] <= 2:
			return GameManager.RPS_ROCK if p == a else GameManager.RPS_SCISSORS
		return GameManager.RPS_ROCK if p == b else GameManager.RPS_SCISSORS
	game._henry_quren_override = func(loser, _s, _o, _v): return loser == b
	game._henry_qiangshou_strike_override = func(_resp, _o, subs, _v): return subs[0] if not subs.is_empty() else -1
	await game._perform_henry_qiangshou(hero)
	check(a.facedown and not b.facedown and a.hand_size() == 0 and b.hand_size() == 0,
		"I05s-Q5A 2 strikes -> both discard Strike and pindian (Quren integrates) with loser flipped facedown")
	await dispose_game(game)

func check_cross_general_ub_q54_breath_benny_and_sage():
	# 1. UB-Q54 (Steve learns before Christine ei), Tim Breath on Xuyi vs others, Benny slander
	var game := henry_fixture(5)
	var hero: Player = game.players[0]
	var steve: Player = game.players[1]
	var christine: Player = game.players[2]
	var tim: Player = game.players[3]
	var benny: Player = game.players[4]
	steve.general_name = "史蒂夫·UB"; steve.steve_learning_enabled = true
	christine.general_name = "克莉丝汀·艾"; christine.christine_ei_enabled = true
	christine.hand.assign([CardBase.create(CardData.CardSubType.DODGE)])
	tim.general_name = "蒂姆·斯哈"; tim.tim_breath_enabled = true
	benny.general_name = "本尼·康绸尔"; benny.benny_slander_enabled = true; benny.benny_follower_enabled = true
	var learned_before_ei := [""]
	game._tim_breath_ask_override = func(_t, _a, _sk, _v): return false
	game._christine_ei_override = func(_c, _actor, sk_id, _v):
		learned_before_ei[0] = "%s:%s" % [steve.steve_learned_skill, sk_id]
		return "discard"
	game._henry_haoqing_override = func(_p, _v): return {"dir": "hp_to_slot", "amount": 1}
	await game._perform_henry_haoqing(hero)
	check(learned_before_ei[0] == "沙场豪情:沙场豪情" and hero.is_skill_disabled_by_ei("沙场豪情", game.turn_manager.turn_id)
		and hero.max_hp == 4 and hero.henry_equip_slot_count == 6,
		"I05s-Q5B UB-Q54 Steve learns Haoqing before Christine ei blocks cost payment")

	# Tim Breath fails against Xuyi·Up (becomes extra target taking 1 + applied_amount) vs fails against Qiangshou (loses 1 HP)
	game._christine_ei_override = func(_c, _actor, _sk, _v): return ""
	hero.henry_skills.assign(["蓄意轰拳·升", "强首裂颅"])
	hero.hand.assign([CardBase.create(CardData.CardSubType.STRIKE)])
	var src: Player = game.players[2]
	game._henry_xuyi_override = func(_v, _s, subs, _b, _val): return subs[0]
	game._tim_breath_ask_override = func(t, _a, sk, _v): return t == tim and (sk == "蓄意轰拳·升" or sk == "强首裂颅")
	game._rps_override = func(p): return GameManager.RPS_SCISSORS if p == tim else GameManager.RPS_ROCK
	var dmg_chain := game._new_damage_chain(src, hero, null, 2, PHYSICAL)
	dmg_chain.skip_targeting = true; dmg_chain.skip_response = true
	await dmg_chain.start(); await game._finish_damage_chain(dmg_chain)
	check(src.hp == 2 and tim.hp == 2,
		"I05s-Q5B Tim Breath failure on Xuyi·Up joins as extra Strike target taking 1+2=3 damage regardless of distance")
	# Now Tim loses Breath against Qiangshou -> loses 1 HP
	tim.hp = 5
	game.players[1].hand.assign([CardBase.create(CardData.CardSubType.DODGE)])
	game.players[2].hand.assign([CardBase.create(CardData.CardSubType.DODGE)])
	game._henry_qiangshou_targets_override = func(_p, _c, _v): return [game.players[1], game.players[2]]
	game._henry_qiangshou_strike_override = func(_r, _o, _subs, _v): return -1
	await game._perform_henry_qiangshou(hero)
	check(tim.hp == 4, "I05s-Q5B Tim Breath failure against other Henry skills loses 1 HP")

	# 2. Benny slander covers Henry active & acquired skills except Tanwei
	var targets_for_benny: Array = game._benny_supported_skill_losses(hero)
	check(targets_for_benny.has("沙场豪情") and targets_for_benny.has("有备而来")
		and targets_for_benny.has("蓄意轰拳·升") and targets_for_benny.has("强首裂颅") and not targets_for_benny.has("叹为观止"),
		"I05s-Q5B Benny slander targets base & acquired Henry skills but not locked Tanwei")
	await dispose_game(game)

	# 3. Steve borrows Haoqing & Youbei (both with and without Haoqing) & retains states + Sage restoration on Henry
	var gs := henry_fixture(4)
	var henry_s: Player = gs.players[0]
	var stv: Player = gs.players[1]
	stv.general_name = "史蒂夫·UB"; stv.steve_learning_enabled = true
	# Steve first borrows 有备而来 directly without 沙场豪情 -> discards standard slot "armor" -> swaps to "觉醒" -> retains henry_skills!
	await gs._learn_steve_skill(henry_s, "有备而来")
	check(stv.steve_learned_skill == "有备而来" and stv.has_henry_youbei(),
		"I05s-Q5B Steve learns 有备而来")
	gs.turn_manager.current_player_idx = stv.seat_index
	gs.turn_manager.play_actor_idx = stv.seat_index
	gs._set_input_player(stv)
	gs._henry_youbei_override = func(_p, _opts, _slots, _v): return {"skill": "屈人之威", "slots": ["armor"]}
	await gs._perform_henry_youbei(stv)
	check(not stv.available_equip_slots().has("armor") and stv.henry_skills == ["屈人之威"],
		"I05s-Q5B Steve borrowing 有备而来 without 沙场豪情 discards a standard slot cleanly")
	gs._awaken_pick_override = func(): return 1
	await gs._learn_steve_skill(henry_s, "觉醒")
	check(stv.steve_learned_skill == "觉醒" and stv.henry_skills == ["屈人之威"] and not stv.has_henry_youbei(),
		"I05s-Q5B Steve retains earned henry_skills after losing 有备而来")
	# Steve learns 沙场豪情 -> converts remaining 5 standard slots -> swaps max_hp->slot -> swaps learned skill -> retains universal slots & max_hp!
	await gs._learn_steve_skill(henry_s, "沙场豪情")
	gs.turn_manager.current_player_idx = stv.seat_index
	gs.turn_manager.play_actor_idx = stv.seat_index
	gs._set_input_player(stv)
	gs._henry_haoqing_override = func(_p, _v): return {"dir": "hp_to_slot", "amount": 2}
	await gs._perform_henry_haoqing(stv)
	await gs._learn_steve_skill(henry_s, "无谋")
	check(stv.max_hp == 2 and stv.henry_universal_slots_active and stv.henry_equip_slot_count == 7,
		"I05s-Q5B Steve retains modified max_hp and universal slots after losing 沙场豪情")
	# Sage restoration on Henry restores initial 4 max_hp, 6 universal slots, clears henry_skills and tanwei_active
	henry_s.max_hp = 2; henry_s.hp = 1; henry_s.henry_equip_slot_count = 0; henry_s.henry_skills.assign(["叹为观止", "蓄意轰拳·升"]); henry_s.henry_tanwei_active = true
	await gs._do_sage_save(henry_s)
	check(henry_s.max_hp == 4 and henry_s.hp == 4 and henry_s.henry_universal_slots_active and henry_s.henry_equip_slot_count == 6
		and henry_s.henry_skills.is_empty() and not henry_s.henry_tanwei_active,
		"I05s-Q5B Sage restoration restores initial max_hp, 6 universal slots, and clears henry_skills & tanwei_active")
	await dispose_game(gs)
