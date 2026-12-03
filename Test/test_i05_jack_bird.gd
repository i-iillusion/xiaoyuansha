extends SceneTree

const JACK_BIRD = "杰克·伯德"
const PHYSICAL = EffectChain.DamageType.PHYSICAL
const FIRE = EffectChain.DamageType.FIRE
const THUNDER = EffectChain.DamageType.THUNDER

var checks := 0
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print(("PASS: " if ok else "FAIL: ") + description)

func jb_fixture(t, count: int = 5, mode: String = GameModes.FREE_FOR_ALL) -> GameManager:
	var game = load("res://Test/h02_integration_cases.gd").new().fixture(t, count, mode)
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
	game._jack_bird_fear_override = Callable()
	game._jack_bird_immunity_override = Callable()
	game._jack_bird_calc_override = Callable()
	game._jack_bird_blood_override = Callable()
	game._jack_bird_dismantle_override = Callable()
	game._tim_math_mount_override = Callable()
	for p in game.players:
		p.hand.clear()
		p.determined_cards.clear()
		p.judgment_cards.clear()
		p.general_name = "稻草人"
		p.gender = "male"
		p.max_hp = 5
		p.hp = 5
		p.jack_bird_fear_enabled = false
		p.jack_bird_math_rep_enabled = false
		p.jack_bird_calc_enabled = false
		p.jack_bird_blood_enabled = false
		p.jack_bird_sqrt2_active = false
		p.tim_breath_enabled = false
		p.tim_penalty_enabled = false
		p.tim_equip_nullified = false
		p.christine_ei_enabled = false
		p.christine_yourong_enabled = false
	var jb: Player = game.players[0]
	jb.general_name = JACK_BIRD
	jb.gender = "male"
	jb.max_hp = 4
	jb.hp = 4
	jb.jack_bird_fear_enabled = true
	jb.jack_bird_math_rep_enabled = true
	jb.jack_bird_calc_enabled = true
	jb.jack_bird_blood_enabled = true
	for p in game.players:
		p.capture_game_start_state()
	game.turn_manager.current_player_idx = 0
	game.turn_manager.play_actor_idx = 0
	game.turn_manager.current_phase = TurnManager.Phase.PLAY
	game._set_input_player(jb)
	return game

func dispose_game(game) -> void:
	await load("res://Test/i05_sally_jiegui_cases.gd").new().dispose(self, game)

func run():
	await load("res://Test/i05_jack_bird_public_opening_cases.gd").new().run(self)
	await check_fear_post_sacrifice_and_effects()
	await check_fear_exclusions_ei_benny_and_tim()
	await check_math_rep_slots_sqrt2_and_distance()
	await check_math_rep_aoe_and_64_immunity()
	await check_math_and_blood_calc_and_shield()
	await check_mount_departures_meiyong_seal_and_tim()
	await check_fear_revenge_preservation()
	await check_steve_ub_q54_learning()
	print("RESULT: %d asserts, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

func check_fear_post_sacrifice_and_effects():
	# 1. Sacrifice -> Fear -> preserved source bonus -> Pofeng Spear -> Thorn Armor -> Jack Angle Revenge & Chutou
	var game := jb_fixture(self, 5)
	game.lan_enabled = false
	var jb: Player = game.players[0]
	var sally: Player = game.players[1]
	var orig_target: Player = game.players[2]
	var protector: Player = game.players[3]
	var bystander: Player = game.players[4]
	sally.general_name = "萨利·赛克斯"
	sally.sally_lieqi_enabled = true
	protector.general_name = "杰克·安格"
	protector.jack_angle_enabled = true
	protector.equip_card_to_slot("armor", CardBase.create(CardData.CardSubType.THORN_ARMOR))
	protector.hand.append(CardBase.create(CardData.CardSubType.SACRIFICE))
	bystander.general_name = "杰克·安格"
	bystander.jack_angle_enabled = true
	bystander.hand.append(CardBase.create(CardData.CardSubType.STRIKE))
	jb.equip_card_to_slot("weapon", CardBase.create(CardData.CardSubType.POFENG_SPEAR))
	jb.max_hp = 6
	jb.hp = 6
	var strike_card = CardBase.create(CardData.CardSubType.STRIKE)
	game._sacrifice_actor_override = func(rescuer, _t, _amt): return rescuer == protector
	game._jack_bird_dismantle_override = Callable()
	game._rps_override = func(p): return GameManager.RPS_ROCK if p == protector else GameManager.RPS_SCISSORS
	var fear_offers: Array = []
	game._jack_bird_fear_override = func(_j, vic, src, amt, _v):
		if src != sally:
			return false
		fear_offers.append([vic, src, amt])
		return true
	game._chixiong_activate_override = func(): return false
	game._ai_response_override = func(v, ctx, opts): return opts[0] if ctx == "jack_speak_up" and not opts.is_empty() and v.get("response", {}).get("targets", []) == [jb.seat_index] else -1
	var chain := game._new_damage_chain(sally, orig_target, strike_card, 1, PHYSICAL)
	chain.skip_targeting = true
	chain.skip_response = true
	game._dodge_override = func(): return false
	await chain.start()
	await game._finish_damage_chain(chain)
	check(fear_offers.size() == 1 and fear_offers[0][0] == protector and fear_offers[0][1] == sally and fear_offers[0][2] == 2,
		"I05q-Q1A Fear triggers after Sacrifice on final victim with pre-computed damage preserved")
	check(protector.hp == 3 and orig_target.hp == 5 and sally.sally_first_dealt.is_empty(),
		"I05q-Q1A Sally does not record first_dealt when Jack Bird hijacks damage source")
	check(jb.hand_limit_bonus == 2 and protector.jack_revenge_source_id == 0
		and protector.jack_prestige == 1 and bystander.jack_prestige == 1 and jb.hp == 2,
		"I05q-Q1A Pofeng Spear (+2 hand limit), Jack Angle Revenge (consumed vs jb), Chutou Strike on jb, and Thorn Armor reflect to jb")
	# 2. Kill reward goes to Jack Bird (not original attacker)
	var gc := jb_fixture(self, 5, GameModes.CLASSIC)
	var jbc: Player = gc.players[0]
	var lord: Player = gc.players[1]
	var rebel: Player = gc.players[2]
	lord.identity = "主公"; lord.identity_revealed = true
	rebel.identity = "反贼"; rebel.hp = 1
	gc._jack_bird_fear_override = func(_j, _v, _s, _a, _val): return true
	var lhand := lord.hand_size()
	var jhand := jbc.hand_size()
	await gc._deal_damage_result(lord, rebel, 1, PHYSICAL)
	check(rebel.is_dead() and jbc.hand_size() == jhand + 3 and lord.hand_size() == lhand,
		"I05q-Q1A Hijacking a Rebel kill grants the 3-card bounty to Jack Bird, not original attacker")
	await dispose_game(gc)
	# 3. Sourceless damage + iron chain propagation inheritance
	var g3 := jb_fixture(self, 5)
	var jb3: Player = g3.players[0]
	var v3: Player = g3.players[2]
	var l3: Player = g3.players[3]
	v3.general_name = "杰克·安格"; v3.jack_angle_enabled = true
	l3.general_name = "杰克·安格"; l3.jack_angle_enabled = true
	v3.chained = true; l3.chained = true
	var sourceless_offers: Array = []
	g3._jack_bird_fear_override = func(_j, vic, src, amt, _v):
		sourceless_offers.append([vic, src, amt])
		return src == null
	await g3._deal_damage_result(null, v3, 2, THUNDER)
	check(sourceless_offers.size() == 1 and sourceless_offers[0] == [v3, null, 2]
		and v3.jack_revenge_source_id == jb3.get_instance_id()
		and l3.jack_revenge_source_id == jb3.get_instance_id()
		and v3.hp == 3 and l3.hp == 3,
		"I05q-Q1B Sourceless Thunder hijack sets jb as source and chained propagation inherits jb without re-asking")
	await dispose_game(g3)
	await dispose_game(game)

func check_fear_exclusions_ei_benny_and_tim():
	var game := jb_fixture(self, 5)
	var jb: Player = game.players[0]
	var atk: Player = game.players[1]
	var same_vic: Player = game.players[2]
	var chris: Player = game.players[3]
	var tim: Player = game.players[4]
	tim.general_name = "蒂姆·斯哈"; tim.tim_breath_enabled = true; tim.hand.assign([CardBase.create(CardData.CardSubType.STRIKE)])
	jb.hand.assign([CardBase.create(CardData.CardSubType.PEACH)])
	game._tim_breath_ask_override = func(_t, _a, _s, _v): return false
	game._christine_ei_override = func(_c, _a, _s, _v): return "decline"
	var asks: Array = []
	game._jack_bird_fear_override = func(_j, vic, src, _a, _v):
		asks.append([vic, src])
		return true
	# Self / already source / kneeling exclusions
	await game._deal_damage_result(atk, jb, 1, PHYSICAL)
	await game._deal_damage_result(jb, same_vic, 1, PHYSICAL)
	jb.philipp_sealed = true
	await game._deal_damage_result(atk, same_vic, 1, PHYSICAL)
	jb.philipp_sealed = false
	check(asks.is_empty(), "I05q-Q1B Excludes self damage, already-Jack-Bird source, and Nine-Gates sealed Jack Bird")
	# Mountain body + cross-mountain exclusions (box seat 0 between 4..0 and 0..1)
	var jim: Player = game.players[1]
	jim.general_name = "吉姆·芒顿"
	var m_body = game._spawn_mountain_at(jim, 0, 1)
	game._spawn_mountain_at(jim, 4, 0)
	await game._deal_damage_result(atk, m_body, 1, PHYSICAL)
	await game._deal_damage_result(atk, same_vic, 1, PHYSICAL) # same_vic is across mountains from jb!
	check(asks.is_empty(), "I05q-Q1B Excludes mountain bodies and cross-region victims")
	await dispose_game(game)
	# Visible Fire Dragon (same region) IS included; Christine ei cancels; Benny blocks; Tim Breath works
	var gf := jb_fixture(self, 5)
	var jbf: Player = gf.players[0]
	var dragon_owner: Player = gf.players[1]
	var target: Player = gf.players[2]
	var christine: Player = gf.players[3]
	var timf: Player = gf.players[4]
	christine.general_name = "克莉丝汀·艾"; christine.christine_ei_enabled = true; christine.hp = 3
	timf.general_name = "蒂姆·斯哈"; timf.tim_breath_enabled = true; timf.hp = 4
	dragon_owner.general_name = "克里斯·西弗"; dragon_owner.fire_dragon_eggs = 1
	dragon_owner.hand.assign([CardBase.create(CardData.CardSubType.STRIKE), CardBase.create(CardData.CardSubType.STRIKE), CardBase.create(CardData.CardSubType.STRIKE)])
	gf._christine_ei_override = func(_c, _actor, _sk, _v): return ""
	gf._tim_breath_ask_override = func(_t, _a, _sk, _v): return false
	gf.turn_manager.current_player_idx = dragon_owner.seat_index
	gf.turn_manager.play_actor_idx = dragon_owner.seat_index
	await gf._perform_summon_dragon(dragon_owner)
	var dragon: Player = gf.unit_registry.turn_units()[0]
	var d_id := gf.unit_registry.id_for(dragon)
	var rev_to: Array[Player] = [jbf]
	gf.fire_dragon_state.record_use(d_id, gf.turn_manager.turn_id, rev_to)
	var ei_calls := [0]
	gf._christine_ei_override = func(_c, _actor, sk, _v):
		if sk == "大家都怕我":
			ei_calls[0] += 1
			return "hp" if ei_calls[0] == 1 else ""
		return ""
	gf._jack_bird_fear_override = func(_j, _v, _s, _amt, _val): return true
	var dragon_res := []
	gf._tim_breath_ask_override = func(_t, _a, sk, _v):
		dragon_res.append(sk)
		return sk == "大家都怕我"
	gf._rps_override = func(p): return GameManager.RPS_ROCK if p == timf else GameManager.RPS_PAPER
	# First hit: Christine ei cancels Fear; dragon still loses 1 HP, Fear Breath NOT triggered
	await gf._deal_damage_result(target, dragon, 1, PHYSICAL)
	check(dragon.hp == 2 and ei_calls[0] == 1 and not dragon_res.has("大家都怕我") and not gf._skill_active_for_turn(jbf, "大家都怕我"),
		"I05q-Q1/Q4 Christine ei cancels Fear, disables it for turn, and suppresses Tim Breath")
	# Reset ei block for next turn
	dragon_res.clear()
	gf._christine_ei_override = func(_c, _actor, _sk, _v): return ""
	gf._benny_skill_losses.erase(jbf)
	jbf.ei_disabled_skills.clear()
	jbf.hand.assign([CardBase.create(CardData.CardSubType.PEACH)])
	timf.hand.assign([CardBase.create(CardData.CardSubType.STRIKE)])
	await gf._deal_damage_result(target, dragon, 1, PHYSICAL)
	check(dragon.hp == 1 and dragon_res == ["大家都怕我"] and timf.hp == 3,
		"I05q-Q1B Visible Fire Dragon is valid Fear target, and Tim losing Fear Breath loses 1 HP")
	# Benny skill loss blocks Fear
	gf._apply_benny_skill_loss(jbf, "大家都怕我")
	dragon_res.clear()
	gf._jack_bird_fear_override = func(_j, _v, _s, _a, _val):
		dragon_res.append("unexpected")
		return true
	await gf._deal_damage_result(target, dragon, 1, PHYSICAL)
	check(dragon_res.is_empty(), "I05q-Q4 Benny skill loss disables Fear")
	await dispose_game(gf)

func check_math_rep_slots_sqrt2_and_distance():
	var game := jb_fixture(self, 5)
	var jb: Player = game.players[0]
	var atk: Player = game.players[1]
	var mid: Player = game.players[2]
	var tim: Player = game.players[4]
	tim.general_name = "蒂姆·斯哈"; tim.tim_breath_enabled = true
	# 1. 5th mount slot + non-JB remains 4
	check(jb.available_mount_slots().size() == 5 and atk.available_mount_slots().size() == 4,
		"I05q-Q2 Jack Bird gets 5 mount slots while others have 4")
	for i in 5:
		check(jb.equip_mount(CardData.CardSubType.MOUNT_PLUS), "I05q-Q2 equips mount #%d into slot" % (i + 1))
	check(jb.mount_count() == 5 and not jb.equip_mount(CardData.CardSubType.MOUNT_PLUS),
		"I05q-Q2 caps Jack Bird mounts at 5")
	# Clear mounts to test distance formula cleanly
	for s in jb.get_mount_slots():
		jb.remove_equipment(s)
	# 2. +√2 lifecycle at START / facedown skip / Sage clear + Tim Breath
	var start_breath: Array = []
	game._tim_breath_ask_override = func(_t, _a, sk, _v):
		start_breath.append(sk)
		return false
	var noop := func(): return true
	await game._run_jack_bird_start(jb, noop)
	check(not jb.jack_bird_sqrt2_active and start_breath.is_empty(), "I05q-Q2D Full HP start does not activate +√2")
	jb.hp = 3
	await game._run_jack_bird_start(jb, noop)
	check(jb.has_active_jack_bird_sqrt2() and start_breath == ["数学课代表"],
		"I05q-Q2D Injured START activates +√2 and offers Tim Breath")
	# Simulate facedown turn skip in _do_start
	jb.facedown = true
	jb.hp = 4
	game.turn_manager.current_player_idx = jb.seat_index
	game.turn_manager.current_phase = TurnManager.Phase.START
	game.turn_manager.skip_full_turn = false
	await game._do_start(jb.seat_index)
	check(not jb.facedown and jb.jack_bird_sqrt2_active, "I05q-Q2D Facedown turn skip preserves +√2 until next normal START")
	jb.facedown = false
	game.turn_manager.skip_full_turn = false
	await game._run_jack_bird_start(jb, noop)
	check(not jb.jack_bird_sqrt2_active, "I05q-Q2D Next normal START at full HP clears +√2")
	jb.hp = 3
	await game._run_jack_bird_start(jb, noop)
	check(jb.jack_bird_sqrt2_active, "I05q-Q2D Injured again activates +√2")
	jb.restore_game_start_state()
	check(not jb.jack_bird_sqrt2_active, "I05q-Q2D Sage restoration clears +√2")
	# 3. Exact float distance formula: sqrt -> linear -> clamp(>=1.0) -> pow
	# Use seat distance 2 (mid seat 2 -> jb seat 0)
	var m_atk = CardBase.create(CardData.CardSubType.MOUNT_MINUS)
	m_atk.add_math_enchant("开方", [])
	atk.equip_card_to_slot("mount_1", m_atk)
	# dist(atk -> mid) = 1: linear clamp check: dist=1, mount_minus=1, 减法=1 -> d = max(1.0, 1 - 1 - 1) = 1.0, mid has 乘方 -> 1.0^2 = 1.0!
	m_atk.add_math_enchant("减法", [])
	var m_mid = CardBase.create(CardData.CardSubType.MOUNT_PLUS)
	m_mid.add_math_enchant("乘方", [])
	mid.equip_card_to_slot("mount_1", m_mid)
	atk.mount_minus = 1 # from m_atk (+ MOUNT_MINUS)
	check(is_equal_approx(atk.effective_distance_to(mid), 1.0) and atk.can_attack(mid),
		"I05q-Q2B Linear clamp >= 1.0 applies before target 乘方 squaring")
	# Chained 开方 -> +√2 -> linear -> 乘方: seat distance 2 (mid seat 2 -> jb seat 0)
	var m_jb = CardBase.create(CardData.CardSubType.MOUNT_PLUS)
	m_jb.add_math_enchant("乘方", [])
	jb.equip_card_to_slot("mount_1", m_jb) # +1马
	var m_jb2 = CardBase.create(CardData.CardSubType.MOUNT_MINUS)
	m_jb2.add_math_enchant("乘方", []) # 2x 乘方 -> ^4
	jb.equip_card_to_slot("mount_2", m_jb2)
	jb.jack_bird_sqrt2_active = true
	# mid has no 开方, jb has +1马 (mount_plus=1), +√2, 乘方 x2, mid has m_mid (+1)
	# d(mid -> jb): seat_dist=2 + mount_plus=1 + sqrt(2) = 3 + sqrt(2) = 4.41421356 -> squared twice = (3+sqrt(2))^4 = 379.776...
	var expected_d := pow(3.0 + sqrt(2.0), 4.0)
	check(is_equal_approx(mid.effective_distance_to(jb), expected_d) and mid.attack_distance_to(jb) == int(ceil(expected_d - 1e-9)),
		"I05q-Q2B Chained 乘方 + linear +√2 matches exact float formula and ceil attack_distance_to")
	# Check 开方 on mid (seat_dist 2 -> sqrt(2)), remove jb mount_plus -> d = sqrt(2) + sqrt(2) = 2*sqrt(2); 乘方 x1 -> 8.0
	jb.remove_equipment("mount_1")
	jb.remove_equipment("mount_2")
	var m_jb_pow = CardBase.create(CardData.CardSubType.MOUNT_MINUS)
	m_jb_pow.add_math_enchant("乘方", [])
	jb.equip_card_to_slot("mount_1", m_jb_pow)
	m_mid.add_math_enchant("开方", [])
	check(is_equal_approx(mid.effective_distance_to(jb), 8.0) and mid.attack_distance_to(jb) == 8,
		"I05q-Q2B Attacker 开方 followed by +√2 and defender 乘方 computes (2*sqrt(2))^2 == 8.0")
	# Cap at 1e18
	var jb_cap = CardBase.create(CardData.CardSubType.MOUNT_PLUS)
	jb_cap.add_math_enchant("加法", [])
	jb_cap.add_math_enchant("乘方", [])
	jb.equip_card_to_slot("mount_2", jb_cap)
	for sl in ["mount_3", "mount_4", "mount_5"]:
		var mc = CardBase.create(CardData.CardSubType.MOUNT_PLUS)
		mc.add_math_enchant("乘方", [])
		jb.equip_card_to_slot(sl, mc)
	check(is_equal_approx(mid.effective_distance_to(jb), 1e18),
		"I05q-Q2B Stacked 乘方 caps cleanly at 1e18 without Inf")
	await dispose_game(game)

func check_math_rep_aoe_and_64_immunity():
	var game := jb_fixture(self, 5)
	var jb: Player = game.players[0]
	var atk: Player = game.players[1]
	var christine: Player = game.players[3]
	var tim: Player = game.players[4]
	christine.general_name = "克莉丝汀·艾"; christine.christine_ei_enabled = true; christine.hp = 3
	game._jack_bird_fear_override = func(_j, _v, _s, _a, _val): return false
	tim.general_name = "蒂姆·斯哈"; tim.tim_breath_enabled = true; tim.hand.assign([CardBase.create(CardData.CardSubType.PEACH)])
	# Build distance >= 5 and < 64 first: seat_dist(atk->jb) = 1; give jb 4x MOUNT_PLUS -> dist = 5.0
	for i in 4:
		jb.equip_mount(CardData.CardSubType.MOUNT_PLUS)
	check(is_equal_approx(atk.effective_distance_to(jb), 5.0), "I05q-Q2C Distance == 5.0 reaches >=5 threshold")
	var imm_calls: Array = []
	game._jack_bird_immunity_override = func(_j, _src, sub, dist, _v):
		imm_calls.append([sub, dist])
		return sub != CardData.CardSubType.PEACH_GARDEN # accept Peach Garden, decline others
	var ei_calls: Array = []
	game._christine_ei_override = func(_c, _a, sk, _v):
		ei_calls.append(sk)
		return ""
	var breath_calls: Array = []
	game._tim_breath_ask_override = func(_t, _a, sk, _v):
		breath_calls.append(sk)
		return sk == "数学课代表"
	game._rps_override = func(p): return GameManager.RPS_ROCK if p == tim else GameManager.RPS_PAPER
	# Benny cannot disable locked Math Rep
	check(not game._benny_supported_skill_losses(jb).has("数学课代表"),
		"I05q-Q4 Math Rep is locked and cannot be targeted by Benny skill loss")
	# Barbarian Invasion at dist 5.0 -> decline (and Christine ei is NOT offered on Math Rep, Tim Breath IS offered!)
	var aoe_card = CardBase.create(CardData.CardSubType.BARBARIAN_INVASION)
	var aoe_action = game._record_card_action(atk, aoe_card, CardActionEvent.Kind.USE, false, false, [jb])
	await game._resolve_paid_aoe(atk, CardData.CardSubType.STRIKE, "南蛮入侵", "杀", [aoe_action], game.turn_manager.get_context_revision())
	check(jb.hp == 4 and imm_calls.size() == 1 and imm_calls[0][0] == CardData.CardSubType.BARBARIAN_INVASION
		and not ei_calls.has("数学课代表") and breath_calls == ["数学课代表"] and tim.hp == 3,
		"I05q-Q2C/Q4 Distance >= 5 declines AOE, skips locked-immune ei, and triggers Tim Breath (lose 1 HP)")
	# Now push distance >= 64: seat_dist=1 + 4*mount_plus = 5, add 乘方 x2 -> 5^4 = 625.0 >= 64
	jb.get_equipment_card("mount_1", false).add_math_enchant("乘方", [])
	jb.get_equipment_card("mount_2", false).add_math_enchant("乘方", [])
	check(is_equal_approx(atk.effective_distance_to(jb), 625.0), "I05q-Q2C Stacked 乘方 gives distance 625.0 >= 64")
	imm_calls.clear(); breath_calls.clear()
	# Non-Qiling Strike declines & deals 0; Qiling Bow Strike bypasses >= 64 immunity!
	var s_res = await game._execute_single_strike(atk, jb, CardBase.create(CardData.CardSubType.STRIKE), CardData.CardSubType.STRIKE, PHYSICAL, 1, true)
	check(s_res == false and jb.hp == 4 and imm_calls.size() == 1 and imm_calls[0][0] == CardData.CardSubType.STRIKE,
		"I05q-Q2C Non-Qiling Strike at distance >= 64 triggers Option 2 prompt and declines")
	imm_calls.clear()
	atk.equip_card_to_slot("weapon", CardBase.create(CardData.CardSubType.QILING_BOW))
	var q_res = await game._execute_single_strike(atk, jb, CardBase.create(CardData.CardSubType.STRIKE), CardData.CardSubType.STRIKE, PHYSICAL, 1, true)
	check(q_res == true and jb.hp == 3 and imm_calls.is_empty(),
		"I05q-Q2C Qiling Bow Strike is exempt from >= 64 immunity and deals damage")
	# Duel / Iron Chain / Indulgence at >= 64
	imm_calls.clear()
	await game._play_duel(atk, jb, true)
	var ic_action = game._record_card_action(atk, CardBase.create(CardData.CardSubType.IRON_CHAIN), CardActionEvent.Kind.USE, false, false, [jb])
	await game._resolve_paid_iron_chain(atk, [jb], [ic_action])
	game.turn_manager.current_player_idx = atk.seat_index
	game.turn_manager.play_actor_idx = atk.seat_index
	atk.determined_cards.append(CardBase.create(CardData.CardSubType.INDULGENCE))
	await game.execute_card_on_target(jb, CardData.CardSubType.INDULGENCE)
	check(imm_calls.size() == 3 and not jb.chained and jb.judgment_cards.is_empty(),
		"I05q-Q2C Duel, Iron Chain, and Indulgence trigger >= 64 prompt and decline skips all three")
	# Peach Garden (accepted) heals injured jb from 3 -> 4
	imm_calls.clear()
	var pg_action = game._record_card_action(atk, CardBase.create(CardData.CardSubType.PEACH_GARDEN), CardActionEvent.Kind.USE, false, false, [jb])
	await game._resolve_paid_peach_garden(atk, [pg_action], game.turn_manager.get_context_revision())
	check(jb.hp == 4 and imm_calls.size() == 1 and imm_calls[0][0] == CardData.CardSubType.PEACH_GARDEN,
		"I05q-Q2C Injured Jack Bird can choose to accept Peach Garden at distance >= 64")
	# Dismantle at >= 64 is EXEMPT and steals jb's hand card!
	imm_calls.clear()
	var stolen_card = CardBase.create(CardData.CardSubType.PEACH)
	jb.hand.assign([stolen_card])
	var dis_action = game._record_card_action(atk, CardBase.create(CardData.CardSubType.DISMANTLE), CardActionEvent.Kind.USE, false, false, [jb])
	await game._resolve_paid_steal(atk, jb, false, "hand", [dis_action], func(): return true)
	check(imm_calls.is_empty() and jb.hand.is_empty() and game.deck._discard.has(stolen_card),
		"I05q-Q2C Dismantle is completely exempt from >= 64 immunity")
	await dispose_game(game)

func check_math_and_blood_calc_and_shield():
	var game := jb_fixture(self, 5)
	var jb: Player = game.players[0]
	var atk: Player = game.players[1]
	var christine: Player = game.players[3]
	christine.general_name = "克莉丝汀·艾"; christine.christine_ei_enabled = true; christine.hp = 3
	game._christine_ei_override = func(_c, _a, _sk, _v): return ""
	var m1 = CardBase.create(CardData.CardSubType.MOUNT_PLUS)
	var m2 = CardBase.create(CardData.CardSubType.MOUNT_MINUS)
	jb.equip_card_to_slot("mount_1", m1)
	jb.equip_card_to_slot("mount_2", m2)
	var fee_cards: Array = []
	for i in 14:
		var c = CardBase.create(CardData.CardSubType.STRIKE)
		fee_cards.append(c)
		jb.hand.append(c)
	# Cost table without Division: 1, 1, 2, 2, 3, 4 on m2 (X = 2 mounts, m2 has no 除法)
	check(game._jack_bird_calc_cost(jb, m2) == 1, "I05q-Q3 0th enchant costs 1")
	await game._perform_jack_bird_calc(jb, {"slot": "mount_2", "type": "乘法"}) # 1 card
	check(m2.math_enchant_count() == 1 and jb.hand_size() == 13 and not game.deck._discard.has(fee_cards[0])
		and game._jack_bird_calc_cost(jb, m2) == 1,
		"I05q-Q3 1st enchant removes 1 hand card without discarding it; 2nd slot cost is 1")
	await game._perform_jack_bird_calc(jb, {"slot": "mount_2", "type": "加法"}) # 1 card
	check(m2.math_enchant_count() == 2 and jb.hand_size() == 12 and game._jack_bird_calc_cost(jb, m2) == 2,
		"I05q-Q3 3rd slot cost is 2")
	# Check Division on m1 ONLY (with X=2 mounts) and Penalty Game disabling Division discount!
	await game._perform_jack_bird_calc(jb, {"slot": "mount_1", "type": "除法"}) # 1 card (total 11 hand)
	m1.add_math_enchant("乘法", []); m1.add_math_enchant("加法", []) # 3 enchants on m1 -> base=2, X=2 -> ceil(2/2)=1!
	check(game._jack_bird_calc_cost(jb, m1) == 1 and game._jack_bird_calc_cost(jb, m2) == 2,
		"I05q-Q3A Division halves base=2 -> ceil(2/2)=1 ONLY on the mount carrying Division")
	m1.add_math_enchant("开方", []) # 4 enchants on m1 -> base=3, X=2 -> ceil(3/2)=2
	check(game._jack_bird_calc_cost(jb, m1) == 2, "I05q-Q3A Division ceil(3/2) == 2")
	jb.tim_equip_nullified = true
	check(game._jack_bird_calc_cost(jb, m1) == 3, "I05q-Q3-C4 Penalty Game temporarily disables Division cost discount")
	jb.tim_equip_nullified = false
	# Chained 乘法 hand_limit: hp=4, pofeng +2 -> (4 + 2) * 2 * 2 = 24!
	jb.hand_limit_bonus = 2
	check(jb.hand_limit() == 24, "I05q-Q3A Chained 乘法 gives (hp + bonus) * X^m == 24")
	# Blood calc unlimited uses + partial fill (<3) + ei pre-cost + Benny skill loss keeping active enchants
	game._christine_ei_override = func(_c, _a, sk, _v): return "hp" if sk == "数学计算" else ""
	var h_before := jb.hand_size()
	await game._perform_jack_bird_calc(jb, {"slot": "mount_2", "type": "开方"})
	check(jb.hand_size() == h_before and not m2.has_math_enchant("开方"),
		"I05q-Q4 Christine ei cancels Math Calc before hand card cost payment")
	await game._perform_jack_bird_blood(jb, {"slot": "mount_1", "types": ["减法", "乘方"]}) # only 2 missing on m1 -> fills to 6!
	check(jb.max_hp == 3 and jb.hp == 3 and m1.math_enchant_count() == 6,
		"I05q-Q3B Blood Calc allows partial fill (<3 missing) down to max 6 enchants")
	await game._perform_jack_bird_blood(jb, {"slot": "mount_2", "types": ["除法", "减法", "开方"]}) # 2nd use same turn!
	check(jb.max_hp == 2 and jb.hp == 2 and m2.math_enchant_count() == 5,
		"I05q-Q3B Blood Calc has unlimited uses in the same Play phase")
	# Benny skill loss blocks new Calc/Blood while existing enchants remain active!
	game._apply_benny_skill_loss(jb, "数学计算")
	check(not game._can_use_jack_bird_calc(jb) and jb.active_mount_math_count("乘法") == 2 and jb.hand_limit() == 16,
		"I05q-Q3-C4 Benny skill loss blocks new activations while existing enchants stay active ((2+2)*2*2=16)")
	# Dismantle shield on m2 (5 enchants -> dismantler picks 2 to drop -> 3 left, physical cards discarded)
	jb._benny_damage_counts.clear()
	var m2_types_before := m2.math_enchant_types()
	var d_calls: Array = []
	game._jack_bird_dismantle_override = func(_a, _t, sl, types, _v):
		d_calls.append([sl, types])
		return ["乘法", "加法"]
	var d1 = game._record_card_action(atk, CardBase.create(CardData.CardSubType.DISMANTLE), CardActionEvent.Kind.USE, false, false, [jb])
	game._equip_pick_override = func(): return "mount_2"
	await game._resolve_paid_steal(atk, jb, false, "equip", [d1], func(): return true)
	check(d_calls.size() == 1 and jb.get_equipment_card("mount_2", false) == m2
		and m2.math_enchant_count() == 3 and not m2.has_math_enchant("乘法") and not m2.has_math_enchant("加法")
		and game.deck._discard.size() >= 2,
		"I05q-Q3-C1 Dismantle on >=2 enchants keeps mount, dismantler discards 2 enchants and releases physical cards")
	# Re-enchant dropped type at current count (3 -> cost 2 with no 除法 on m1? Wait m2 has 除法 so cost ceil(2/2)=1!)
	check(game._jack_bird_calc_cost(jb, m2) == 1, "I05q-Q3-C1 Re-enchant uses current count (3 -> base 2) with 除法 tier")
	jb.ei_disabled_skills.clear()
	game._christine_ei_override = func(_c, _a, _sk, _v): return ""
	game._benny_skill_losses.erase(jb)
	await game._perform_jack_bird_calc(jb, {"slot": "mount_2", "type": "乘法"}) # count 3 -> 4 (now 4 enchants)
	check(m2.has_math_enchant("乘法") and m2.math_enchant_count() == 4, "I05q-Q3-C1 Dropped type can be re-enchanted")
	# Reduce m2 down to 1 enchant and verify Dismantle discards mount + last enchant together!
	m2.remove_math_enchant("乘法"); m2.remove_math_enchant("除法"); m2.remove_math_enchant("减法")
	check(m2.math_enchant_count() == 1, "Prepared mount_2 with exact 1 enchant")
	var d2 = game._record_card_action(atk, CardBase.create(CardData.CardSubType.DISMANTLE), CardActionEvent.Kind.USE, false, false, [jb])
	await game._resolve_paid_steal(atk, jb, false, "equip", [d2], func(): return true)
	check(jb.get_equipment_card("mount_2", false) == null and game.deck._discard.has(m2) and m2.math_enchant_count() == 0,
		"I05q-Q3-C1 Dismantle on mount with 1 enchant discards mount and remaining enchant together")
	# Fatal max_hp == 0 via Blood Calc
	var gf := jb_fixture(self, 3)
	var jbf: Player = gf.players[0]
	var timf: Player = gf.players[1]
	timf.general_name = "蒂姆·斯哈"; timf.tim_breath_enabled = true; timf.equip_mount(CardData.CardSubType.MOUNT_PLUS)
	jbf.equip_mount(CardData.CardSubType.MOUNT_PLUS)
	jbf.max_hp = 1; jbf.hp = 1
	var fatal_breath := []
	gf._tim_breath_ask_override = func(_t, _a, _s, _v):
		fatal_breath.append(true)
		return true
	await gf._perform_jack_bird_blood(jbf, {"slot": "mount_1", "types": ["加法", "乘法", "乘方"]})
	check(jbf.is_dead() and fatal_breath.is_empty() and timf.mount_enchant_summary().is_empty(),
		"I05q-Q3/Q4 Fatal max_hp==0 Blood Calc kills Jack Bird without granting Tim orphan enchants")
	await dispose_game(gf)
	await dispose_game(game)

func check_mount_departures_meiyong_seal_and_tim():
	# 1. Snatch & Disarm clear enchantments and discard physical cards
	var game := jb_fixture(self, 5)
	var jb: Player = game.players[0]
	var atk: Player = game.players[1]
	var other: Player = game.players[2]
	var tim: Player = game.players[4]
	tim.general_name = "蒂姆·斯哈"; tim.tim_breath_enabled = true
	var pcard1 = CardBase.create(CardData.CardSubType.PEACH)
	var m1 = CardBase.create(CardData.CardSubType.MOUNT_PLUS)
	m1.add_math_enchant("加法", [pcard1])
	jb.equip_card_to_slot("mount_1", m1)
	game._equip_pick_override = func(): return "mount_1"
	var sn_action = game._record_card_action(atk, CardBase.create(CardData.CardSubType.SNATCH), CardActionEvent.Kind.USE, false, false, [jb])
	await game._resolve_paid_steal(atk, jb, true, "equip", [sn_action], func(): return true)
	check(atk.determined_cards.has(m1) and m1.math_enchant_count() == 0 and game.deck._discard.has(pcard1),
		"I05q-Q3-C2 Snatch clears mount enchants and discards attached physical card")
	# Disarm & Replacement & Sage
	var pcard2 = CardBase.create(CardData.CardSubType.DODGE)
	var pcard3 = CardBase.create(CardData.CardSubType.WINE)
	var m2 = CardBase.create(CardData.CardSubType.MOUNT_MINUS)
	m2.add_math_enchant("减法", [pcard2])
	jb.equip_card_to_slot("mount_1", m2)
	var da_action = game._record_card_action(atk, CardBase.create(CardData.CardSubType.DISARM), CardActionEvent.Kind.USE, false, false, [atk, jb])
	await game._resolve_paid_disarm(atk, [da_action], game.turn_manager.get_context_revision())
	check(jb.mount_count() == 0 and m2.math_enchant_count() == 0 and game.deck._discard.has(pcard2),
		"I05q-Q3-C2 Disarm clears mount enchants and discards attached physical card")
	m2.add_math_enchant("乘法", [pcard3])
	jb.equip_card_to_slot("mount_1", m2)
	var rep_res := jb.replace_mount_card_result("mount_1", CardBase.create(CardData.CardSubType.MOUNT_PLUS))
	check(rep_res.success and rep_res.replaced_card == m2 and m2.math_enchant_count() == 0 and game.deck._discard.has(pcard3),
		"I05q-Q3-C2 Mount replacement clears enchants and emits attached physical card to discard")
	# 2. Max 【没用】 preserves enchants across 2-way, empty-slot, visible-vs-hidden, and Tim 3-way rotation
	var max_p: Player = game.players[3]
	max_p.general_name = "麦克斯·欧尼斯特"
	var pcard4 = CardBase.create(CardData.CardSubType.STRIKE)
	var jm5 = CardBase.create(CardData.CardSubType.MOUNT_PLUS)
	jm5.add_math_enchant("加法", [pcard4])
	jm5.add_math_enchant("乘法", [])
	jb.equip_card_to_slot("mount_5", jm5)
	other.equip_card_to_slot("mount_2", CardBase.create(CardData.CardSubType.MOUNT_MINUS))
	check(game._swap_equip_slot(jb, "mount_5", other, "mount_1") and other.get_equipment_card("mount_1", false) == jm5
		and jm5.math_enchant_types() == ["加法", "乘法"] and other.active_mount_math_count("加法") == 1
		and other.hand_limit() == 5 * 2 and not game.deck._discard.has(pcard4),
		"I05q-Q3-C3 Max Meiyong empty-slot move preserves enchants and grants active bonuses to recipient")
	other.remove_equipment("mount_2")
	var hid = CardBase.create(CardData.CardSubType.HIDDEN_EQUIPMENT); hid.hidden_category = "mount"
	jb.equip_hidden_card_to_slot("mount_2", hid)
	check(game._swap_equip_slot(other, "mount_1", jb, "mount_2") and jb.get_equipment_card("mount_2", false) == jm5
		and jm5.math_enchant_types() == ["加法", "乘法"],
		"I05q-Q3-C3 Max Meiyong visible-vs-hidden swap preserves math enchants")
	# Tim 3-way Meiyong rotation (move jm5 back onto jb mount_5 -> rotate jb/other/tim)
	other.remove_equipment("mount_1", false)
	other.equip_card_to_slot("mount_1", CardBase.create(CardData.CardSubType.MOUNT_MINUS))
	jb.remove_equipment("mount_2", true, true)
	jb.equip_card_to_slot("mount_5", jm5)
	max_p.hand.assign([CardBase.create(CardData.CardSubType.STRIKE)])
	var rot_pending := [{"zone": "mount", "a": jb, "slot_a": "mount_5", "b": other, "slot_b": "mount_1",
		"card_a": jm5, "card_b": other.get_equipment_card("mount_1", false), "ok": true}]
	game.turn_manager.current_player_idx = max_p.seat_index; game.turn_manager.play_actor_idx = max_p.seat_index
	await game._tim_rotate_meiyong_entries(max_p, jb, other, rot_pending, tim, func(): return true)
	var holder: Player = other if other.get_equipment_card("mount_1", false) == jm5 else tim
	check(holder.get_mount_slots().any(func(sl): return holder.get_equipment_card(sl, false) == jm5)
		and jm5.math_enchant_types() == ["加法", "乘法"] and holder.active_mount_math_count("加法") == 1,
		"I05q-Q3-C3 Tim 3-way Meiyong rotation preserves mount_5 and its math enchants")
	# 3. Penalty Game & Nine Gates keep mount_5 & stored enchants while disabling them; Sage clears all
	holder.remove_equipment(holder.get_mount_slots()[0], true, true)
	jb.equip_card_to_slot("mount_5", jm5)
	jb.tim_equip_nullified = true
	check(jb.available_mount_slots().has("mount_5") and jb.active_mount_math_count("加法") == 0
		and not jb.mount_enchant_summary().is_empty(),
		"I05q-Q3-C4 Penalty Game preserves mount_5 and stored enchants while temporarily disabling effects")
	jb.tim_equip_nullified = false
	jb.philipp_sealed = true
	check(jb.available_mount_slots().has("mount_5") and jb.active_mount_math_count("乘法") == 0
		and not jb.mount_enchant_summary().is_empty(),
		"I05q-Q3-C4 Nine Gates preserves mount_5 and stored enchants while sealing active effects")
	jb.philipp_sealed = false
	jb.restore_game_start_state()
	check(jm5.math_enchant_count() == 0 and game.deck._discard.has(pcard4),
		"I05q-Q3-C4 Sage restoration clears mount enchants and discards attached physical card")
	await dispose_game(game)
	# 4. Tim Breath failure on Math Calc & Blood Calc
	var gt := jb_fixture(self, 4)
	var jbt: Player = gt.players[0]
	var timt: Player = gt.players[1]
	timt.general_name = "蒂姆·斯哈"; timt.tim_breath_enabled = true
	var j_m1 = CardBase.create(CardData.CardSubType.MOUNT_PLUS)
	var t_m1 = CardBase.create(CardData.CardSubType.MOUNT_PLUS)
	var t_m2 = CardBase.create(CardData.CardSubType.MOUNT_MINUS)
	t_m2.add_math_enchant("乘法", [])
	jbt.equip_card_to_slot("mount_1", j_m1)
	timt.equip_card_to_slot("mount_1", t_m1)
	timt.equip_card_to_slot("mount_2", t_m2)
	jbt.hand.assign([CardBase.create(CardData.CardSubType.STRIKE)])
	gt._tim_breath_ask_override = func(_t, _a, _s, _v): return true
	gt._rps_override = func(p): return GameManager.RPS_ROCK if p == timt else GameManager.RPS_PAPER
	gt._tim_math_mount_override = func(_t, _slots, _types, _v): return "mount_2"
	await gt._perform_jack_bird_calc(jbt, {"slot": "mount_1", "type": "加法"})
	check(j_m1.has_math_enchant("加法") and t_m2.math_enchant_types() == ["乘法", "加法"],
		"I05q-Q4 Tim Breath loss on Math Calc grants exact same enchant type onto chosen Tim mount")
	await gt._perform_jack_bird_blood(jbt, {"slot": "mount_1", "types": ["乘法", "开方", "加法"]})
	check(t_m2.math_enchant_types() == ["乘法", "加法", "开方"] and t_m2.math_enchant_count() == 3,
		"I05q-Q4 Tim Breath loss on Blood Calc adds missing chosen types onto chosen mount without duplicates")
	# All Tim mounts already have 减法 -> no eligible mount -> Tim loses 1 HP!
	t_m1.add_math_enchant("减法", [])
	t_m2.add_math_enchant("减法", [])
	timt.hp = 4
	await gt._perform_jack_bird_blood(jbt, {"slot": "mount_1", "types": ["减法"]})
	check(timt.hp == 3, "I05q-Q4 Tim loses 1 HP if no non-hidden mount is eligible for Breath copy")
	await dispose_game(gt)

func check_fear_revenge_preservation():
	# Case A: Jack Angle Revenge (1 -> 2) hijacked by Jack Bird still deals 2 dmg,
	# spends Jack Angle's Revenge, and credits new Revenge attribution to Jack Bird.
	var game := jb_fixture(self, 5)
	var jb: Player = game.players[0]
	var ja: Player = game.players[1]
	var vic: Player = game.players[2]
	var atk: Player = game.players[3]
	var vic2: Player = game.players[4]
	ja.general_name = "杰克·安格"
	ja.jack_angle_enabled = true
	ja.jack_revenge_source_id = vic.get_instance_id()
	vic.general_name = "杰克·安格"
	vic.jack_angle_enabled = true
	var offered := []
	game._jack_bird_fear_override = func(_j, victim, src, amt, _v):
		offered.append([victim, src, amt])
		return true
	await game._deal_damage_result(ja, vic, 1, PHYSICAL)
	check(offered.size() == 1 and offered[0][0] == vic and offered[0][1] == ja and offered[0][2] == 2
		and vic.hp == 3 and ja.jack_revenge_source_id == 0 and ja.jack_prestige == 1
		and vic.jack_revenge_source_id == jb.get_instance_id(),
		"I05q-Q1 Fear preserves pre-hijack Jack Angle Revenge 2 dmg, consumes ja Revenge, and attributes vic Revenge to jb")

	# Case B: Non-Revenge attacker hijacked by a hijacker holding Revenge still deals 1 dmg
	# and does NOT consume or trigger the hijacker's own Revenge.
	jb.jack_angle_enabled = true
	jb.jack_revenge_source_id = vic2.get_instance_id()
	vic2.general_name = "杰克·安格"
	vic2.jack_angle_enabled = true
	offered.clear()
	await game._deal_damage_result(atk, vic2, 1, PHYSICAL)
	check(offered.size() == 1 and offered[0][2] == 1 and vic2.hp == 4
		and jb.jack_revenge_source_id == vic2.get_instance_id() and jb.jack_prestige == 0
		and vic2.jack_revenge_source_id == jb.get_instance_id(),
		"I05q-Q1 Fear hijack does not inject hijacker Revenge into non-Revenge base damage")
	await dispose_game(game)

func check_steve_ub_q54_learning():
	# Part 1: Steve holding borrowed 【èi】 learns Fear / Math Calc / Blood Calc BEFORE 【èi】 check, losing 【èi】 interception.
	var game := jb_fixture(self, 5)
	var jb: Player = game.players[0]
	var atk: Player = game.players[1]
	var vic: Player = game.players[2]
	var steve: Player = game.players[3]
	var chris: Player = game.players[4]
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	steve.steve_learned_skill = "èi"
	steve.hand.assign([CardBase.create(CardData.CardSubType.STRIKE), CardBase.create(CardData.CardSubType.DODGE)])
	var m1 = CardBase.create(CardData.CardSubType.MOUNT_PLUS)
	jb.equip_card_to_slot("mount_1", m1)
	jb.hand.assign([CardBase.create(CardData.CardSubType.STRIKE), CardBase.create(CardData.CardSubType.DODGE)])
	var ei_askers := []
	var learned_at_ei := []
	game._christine_ei_override = func(c, _a, sk, _v):
		ei_askers.append([c, sk])
		learned_at_ei.append(steve.steve_learned_skill)
		return "hp"
	game._jack_bird_fear_override = func(_j, _v, _s, _a, _val): return true

	await game._deal_damage_result(atk, vic, 1, PHYSICAL)
	check(ei_askers.is_empty() and steve.steve_learned_skill == "大家都怕我" and vic.hp == 4,
		"UB-Q54 Fear teaches Steve before èi check, removing borrowed èi interception")

	steve.steve_learned_skill = "èi"
	await game._perform_jack_bird_calc(jb, {"slot": "mount_1", "type": "加法"})
	check(ei_askers.is_empty() and steve.steve_learned_skill == "数学计算" and m1.has_math_enchant("加法"),
		"UB-Q54 Math Calc teaches Steve before èi check, removing borrowed èi interception")

	steve.steve_learned_skill = "èi"
	await game._perform_jack_bird_blood(jb, {"slot": "mount_1", "types": ["减法"]})
	check(ei_askers.is_empty() and steve.steve_learned_skill == "血之计算" and m1.has_math_enchant("减法"),
		"UB-Q54 Blood Calc teaches Steve before èi check, removing borrowed èi interception")

	# Part 2: Native Christine 【èi】 blocks each skill AFTER Steve already learned it; afterwards Steve learns 【èi】.
	chris.general_name = "克莉丝汀·艾"
	chris.christine_ei_enabled = true
	chris.hp = 4
	chris.hand.assign([CardBase.create(CardData.CardSubType.STRIKE), CardBase.create(CardData.CardSubType.STRIKE), CardBase.create(CardData.CardSubType.STRIKE)])
	steve.steve_learned_skill = ""
	ei_askers.clear()
	learned_at_ei.clear()
	vic.hp = 5
	await game._deal_damage_result(atk, vic, 1, PHYSICAL)
	check(ei_askers.size() == 1 and ei_askers[0] == [chris, "大家都怕我"]
		and learned_at_ei[0] == "大家都怕我" and steve.steve_learned_skill == "èi",
		"UB-Q54 native Christine èi on Fear sees Steve learned 大家都怕我 first, then teaches Steve èi")

	ei_askers.clear()
	learned_at_ei.clear()
	jb.hand.assign([CardBase.create(CardData.CardSubType.STRIKE), CardBase.create(CardData.CardSubType.DODGE), CardBase.create(CardData.CardSubType.PEACH), CardBase.create(CardData.CardSubType.WINE)])
	var calc_hand_before := jb.hand_size()
	await game._perform_jack_bird_calc(jb, {"slot": "mount_1", "type": "乘法"})
	check(ei_askers.size() == 1 and ei_askers[0] == [chris, "数学计算"]
		and learned_at_ei[0] == "数学计算" and steve.steve_learned_skill == "èi"
		and not m1.has_math_enchant("乘法") and jb.hand_size() == calc_hand_before,
		"UB-Q54 native Christine èi on Math Calc sees Steve learned 数学计算 first, blocks calc cleanly, then teaches èi")

	ei_askers.clear()
	learned_at_ei.clear()
	var max_before := jb.max_hp
	await game._perform_jack_bird_blood(jb, {"slot": "mount_1", "types": ["除法"]})
	check(ei_askers.size() == 1 and ei_askers[0] == [chris, "血之计算"]
		and learned_at_ei[0] == "血之计算" and steve.steve_learned_skill == "èi"
		and not m1.has_math_enchant("除法") and jb.max_hp == max_before,
		"UB-Q54 native Christine èi on Blood Calc sees Steve learned 血之计算 first, blocks blood cleanly, then teaches èi")

	# Part 3: 【数学课代表】 start trigger teaches same-region Steve.
	jb.hp = 1
	await game._run_jack_bird_start(jb, func(): return true)
	check(jb.jack_bird_sqrt2_active and steve.steve_learned_skill == "数学课代表",
		"UB-Q54 Math Rep turn-start activation teaches Steve 数学课代表")
	await dispose_game(game)
