extends SceneTree

const LUCAS := "卢卡斯·托克"
const TIM := "蒂姆·斯哈"
const CHRISTINE := "克莉丝汀·艾"
const SIMBA := "辛巴·古德曼"
const SUNNY_TIME := "桑尼·泰姆"
const PHILIPP := "菲利普·霓虹"
const SALLY := "萨利·赛克斯"
const JACK := "杰克·安格"
const BENNY := "本尼·康绸尔"

const PHYSICAL := EffectChain.DamageType.PHYSICAL
const FIRE := EffectChain.DamageType.FIRE
const THUNDER := EffectChain.DamageType.THUNDER

const STRIKE := CardData.CardSubType.STRIKE
const FIRE_STRIKE := CardData.CardSubType.FIRE_STRIKE
const THUNDER_STRIKE := CardData.CardSubType.THUNDER_STRIKE
const DODGE := CardData.CardSubType.DODGE
const PEACH := CardData.CardSubType.PEACH
const WINE := CardData.CardSubType.WINE
const NULLIFICATION := CardData.CardSubType.NULLIFICATION
const SACRIFICE := CardData.CardSubType.SACRIFICE
const SNATCH := CardData.CardSubType.SNATCH
const DISMANTLE := CardData.CardSubType.DISMANTLE
const DUEL := CardData.CardSubType.DUEL
const IRON_CHAIN := CardData.CardSubType.IRON_CHAIN
const MOUNT_PLUS := CardData.CardSubType.MOUNT_PLUS
const SILVER_LION := CardData.CardSubType.SILVER_LION
const QINGGANG_SWORD := CardData.CardSubType.QINGGANG_SWORD
const ICE_SWORD := CardData.CardSubType.ICE_SWORD
const GUDING_BLADE := CardData.CardSubType.GUDING_BLADE
const POFENG_SPEAR := CardData.CardSubType.POFENG_SPEAR
const FATE_BLADE := CardData.CardSubType.FATE_BLADE
const THORN_ARMOR := CardData.CardSubType.THORN_ARMOR

var checks := 0
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print(("PASS: " if ok else "FAIL: ") + description)

func lucas_fixture(count: int = 5, lucas_seat: int = 1) -> GameManager:
	var game: GameManager = load("res://Test/h02_integration_cases.gd").new().fixture(self, count, GameModes.FREE_FOR_ALL)
	game.lan_enabled = true
	game._nullify_override = func(): return false
	game._dodge_override = func(): return false
	game._sacrifice_actor_override = func(_p, _t, _a): return false
	game._paixiong_override = func(): return false
	game._fate_blade_override = func(): return false
	game._ice_sword_override = func(): return true
	game._hand_discard_override = func(snapshot, cnt, _mandatory): return snapshot.defaults(cnt)
	game._christine_ei_override = func(_c, _a, _sk, _v): return ""
	game._christine_yourong_override = func(_p, _g, _v): return false
	game._tim_breath_ask_override = Callable()
	game._tim_breath_win_override = Callable()
	game._lucas_interject_override = func(_p, _g, _c, _v): return -1
	game._rps_override = Callable()
	for p in game.players:
		p.hand.clear()
		p.determined_cards.clear()
		p.judgment_cards.clear()
		p.general_name = "稻草人"
		p.gender = "male"
		p.max_hp = 5
		p.hp = 5
		p.lucas_interject_enabled = false
		p.lucas_buqu_enabled = false
		p.buqu_records.clear()
		p.tim_breath_enabled = false
		p.tim_penalty_enabled = false
		p.christine_ei_enabled = false
		p.christine_yourong_enabled = false
		p.sunny_time_timeweave_enabled = false
		p.sunny_time_phase_dive_enabled = false
		p.sunny_time_fracture_enabled = false
	var lucas: Player = game.players[lucas_seat]
	lucas.general_name = LUCAS
	lucas.gender = "male"
	lucas.max_hp = 5
	lucas.hp = 5
	lucas.lucas_interject_enabled = true
	lucas.lucas_buqu_enabled = true
	for p in game.players:
		p.capture_game_start_state()
	game.turn_manager.current_player_idx = 0
	game.turn_manager.play_actor_idx = 0
	game.turn_manager.current_phase = TurnManager.Phase.PLAY
	game._set_input_player(game.players[0])
	game.action_history.reset("test-lucas")
	return game

func dispose_game(game) -> void:
	await load("res://Test/i05_sally_jiegui_cases.gd").new().dispose(self, game)

func run():
	await load("res://Test/i05_lucas_public_opening_cases.gd").new().run(self)
	await check_buqu_accumulation_and_source_target_modifiers()
	await check_buqu_source_overwrite_death_and_dragon()
	await check_buqu_chain_retention_and_once_triggers()
	await check_buqu_end_order_breath_merge_and_no_end_interject()
	await check_buqu_extra_turn_early_death_seal_and_sage()
	await check_interject_gaps_legality_quotas_ei_breath_and_slander()
	await check_lucas_steve_ub_q54()
	print("RESULT: %d asserts, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func check_buqu_accumulation_and_source_target_modifiers():
	var game = lucas_fixture(5, 1)
	var a: Player = game.players[0]
	var lucas: Player = game.players[1]
	var sally: Player = game.players[2]
	var jack: Player = game.players[3]

	# 1. Ice Sword prevents entry cleanly before 不屈 recording.
	a.equip_card_to_slot("weapon", CardBase.create(ICE_SWORD))
	lucas.hand.append(CardBase.create(STRIKE))
	lucas.hand.append(CardBase.create(DODGE))
	var turn: int = game.turn_manager.turn_id
	await game._execute_single_strike(a, lucas, CardBase.create(STRIKE), STRIKE, PHYSICAL, 1, false, [lucas], false)
	check(lucas.pending_buqu_amount(turn) == 0 and lucas.hand_size() == 0 and lucas.hp == 5,
		"I05p-Q2b Ice Sword prevention skips 不屈 recording")

	# 2. Source modifiers (Guding +1 empty hand, Wine +1, Sally Lieqi +1 consumed once, Jack Revenge x2 consumed once)
	a.remove_equipment("weapon")
	a.equip_card_to_slot("weapon", CardBase.create(GUDING_BLADE))
	a.wine_stacks = 1
	await game._execute_single_strike(a, lucas, CardBase.create(STRIKE), STRIKE, PHYSICAL, 1 + a.consume_wine_bonus(), false, [lucas], false)
	check(lucas.pending_buqu_amount(turn) == 3 and lucas.hp == 5,
		"I05p-Q2A Wine (+1) and Guding (+1 on empty hand) apply at hit entry before 不屈")

	sally.general_name = SALLY
	sally.gender = "female"
	sally.sally_lieqi_enabled = true
	await game._deal_damage_result(sally, lucas, 1, PHYSICAL)
	await game._deal_damage_result(sally, lucas, 1, PHYSICAL)
	check(lucas.pending_buqu_amount(turn) == 6 and sally.sally_first_dealt.has(lucas.get_instance_id()),
		"I05p-Q2b Sally Lieqi (+1) applies and is consumed on first hit into 不屈, second hit adds base 1")

	jack.general_name = JACK
	jack.jack_angle_enabled = true
	jack.jack_revenge_source_id = lucas.get_instance_id()
	jack.jack_prestige = 0
	await game._deal_damage_result(jack, lucas, 1, PHYSICAL)
	check(lucas.pending_buqu_amount(turn) == 8 and jack.jack_revenge_source_id == 0 and jack.jack_prestige == 1,
		"I05p-Q2b Jack Revenge doubles entry segment once and consumes Revenge + grants prestige")

	# 3. Qinggang Sword as LAST attacker does NOT bypass Silver Lion at END settlement (I05p-Q2b-2).
	lucas.equip_card_to_slot("armor", CardBase.create(SILVER_LION))
	a.remove_equipment("weapon")
	a.equip_card_to_slot("weapon", CardBase.create(QINGGANG_SWORD))
	await game._execute_single_strike(a, lucas, CardBase.create(STRIKE), STRIKE, PHYSICAL, 1, false, [lucas], false)
	check(lucas.pending_buqu_amount(turn) == 9 and lucas.buqu_records[turn].source == a and lucas.hp == 5,
		"I05p-Q2b Strike with Qinggang Sword records 1 and updates source")

	# Enter END -> Silver Lion reduces 9 -> 1 (even though last source held Qinggang!), no Jack double!
	game.turn_manager._change_phase(TurnManager.Phase.END)
	await create_timer(0.05).timeout
	check(lucas.pending_buqu_amount() == 0 and lucas.hp == 4 and jack.jack_revenge_source_id == 0,
		"I05p-Q2b-2 不屈 settlement ignores Qinggang Strike flag; Silver Lion reduces 9 to 1 once")

	# 4. Fate Blade prevents fatal END settlement cleanly once.
	lucas.remove_equipment("armor")
	lucas.hp = 2
	lucas.equip_card_to_slot("weapon", CardBase.create(FATE_BLADE))
	game.turn_manager.next_turn()
	await create_timer(0.05).timeout
	var t2: int = game.turn_manager.turn_id
	await game._deal_damage_result(a, lucas, 2, PHYSICAL)
	check(lucas.pending_buqu_amount(t2) == 2 and lucas.hp == 2,
		"I05p-Q2A fatal 2 dmg deferred to 不屈")
	game._fate_blade_override = func(): return true
	game.turn_manager._change_phase(TurnManager.Phase.END)
	await create_timer(0.05).timeout
	check(lucas.hp == 2 and lucas.get_weapon() == -1 and lucas.pending_buqu_amount(t2) == 0,
		"I05p-Q2A Fate Blade discards once at END to prevent settled 不屈 damage")
	await dispose_game(game)

func check_buqu_source_overwrite_death_and_dragon():
	var game = lucas_fixture(5, 1)
	var a: Player = game.players[0]
	var lucas: Player = game.players[1]
	var b: Player = game.players[2]
	var c: Player = game.players[3]
	lucas.max_hp = 10
	lucas.hp = 10
	c.general_name = JACK
	c.jack_angle_enabled = true

	var t1: int = game.turn_manager.turn_id
	await game._deal_damage_result(b, lucas, 1, PHYSICAL)
	await game._deal_damage_result(c, lucas, 1, FIRE)
	check(lucas.buqu_records[t1].source == c and lucas.buqu_records[t1].element == FIRE,
		"I05p-Q2B last hit updates source and element")
	# Source-free overwrites source and updates element (Q3A)
	await game._deal_damage_result(null, lucas, 1, THUNDER)
	check(lucas.buqu_records[t1].source == null and lucas.buqu_records[t1].element == THUNDER,
		"I05p-Q3A source-free damage overwrites prior source when it is last")
	game.turn_manager._change_phase(TurnManager.Phase.END)
	await create_timer(0.05).timeout
	check(lucas.hp == 7 and lucas.jack_revenge_source_id == 0,
		"I05p-Q3A source-free settlement grants no source attribution")

	# Non-turn-owner source B dies before END -> still settles at END as source-free (Q3B)
	game.turn_manager.next_turn()
	await create_timer(0.05).timeout
	var t2: int = game.turn_manager.turn_id
	b.jack_angle_enabled = true
	await game._deal_damage_result(b, lucas, 2, PHYSICAL)
	b.hp = 0
	b.mark_dead()
	game._check_win_condition(null, null)
	check(lucas.pending_buqu_amount(t2) == 2 and lucas.hp == 7,
		"I05p-Q3B death of non-turn-owner source waits for END settlement")
	game.turn_manager._change_phase(TurnManager.Phase.END)
	await create_timer(0.05).timeout
	check(lucas.hp == 5 and lucas.pending_buqu_amount(t2) == 0,
		"I05p-Q3B dead source turns source-free at END settlement")

	# Fire Dragon living vs disappeared source (Q3B)
	var summoner := c
	var dragon := Player.new()
	dragon.player_name = "火龙"
	dragon.general_name = "火龙"
	dragon.gender = "none"
	dragon.max_hp = 5
	dragon.hp = 5
	game.add_child(dragon)
	game.unit_registry.register(UnitRegistry.Kind.FIRE_DRAGON, dragon, summoner)
	game.turn_manager.next_turn()
	await create_timer(0.05).timeout
	var t3: int = game.turn_manager.turn_id
	await game._deal_damage_result(dragon, lucas, 1, FIRE)
	var seen_sources: Array = []
	lucas.equip_card_to_slot("armor", CardBase.create(THORN_ARMOR))
	game._rps_override = func(p): return GameManager.RPS_ROCK if p == lucas else GameManager.RPS_SCISSORS
	check(lucas.buqu_records[t3].source == dragon, "I05p-Q3B living Fire Dragon recorded as source")
	dragon.unit_disappeared = true
	game.turn_manager._change_phase(TurnManager.Phase.END)
	await create_timer(0.05).timeout
	check(lucas.hp == 4 and summoner.hp == 5,
		"I05p-Q3B disappeared Fire Dragon becomes source-free at END settlement")
	dragon.queue_free()
	await dispose_game(game)

func check_buqu_chain_retention_and_once_triggers():
	var game = lucas_fixture(5, 1)
	var a: Player = game.players[0]
	var lucas: Player = game.players[1]
	var alice: Player = game.players[2]
	var bob: Player = game.players[3]

	# Chained propagation keeps chained=true on deferred Lucas, propagates 1 once at END after Silver Lion!
	alice.chained = true
	lucas.chained = true
	a.equip_card_to_slot("weapon", CardBase.create(POFENG_SPEAR))
	a.general_name = BENNY
	a.benny_slander_enabled = true
	lucas.equip_card_to_slot("armor", CardBase.create(SILVER_LION))
	lucas.max_hp = 6
	lucas.hp = 6

	await game._deal_damage_result(a, alice, 1, FIRE)
	check(alice.hp == 4 and not alice.chained and lucas.chained and lucas.pending_buqu_amount() == 1 and lucas.hp == 6,
		"I05p-Q2b-3 propagated FIRE damage defers to 不屈 and keeps Lucas chained=true")
	check(a.hand_limit_bonus == 1 and a.benny_damage_count(lucas) == 0,
		"I05p-Q2C Pofeng and Benny Slander did NOT trigger on deferred Lucas hit")

	await game._deal_damage_result(a, lucas, 2, FIRE)
	bob.chained = true
	check(lucas.pending_buqu_amount() == 3 and lucas.hp == 6 and a.hand_limit_bonus == 1,
		"I05p-Q2C second hit accumulated cleanly without triggering Pofeng yet")

	game.turn_manager._change_phase(TurnManager.Phase.END)
	await create_timer(0.05).timeout
	check(lucas.hp == 5 and not lucas.chained and bob.hp == 4 and not bob.chained,
		"I05p-Q2B/Q2b-3 END reduces 3->1 via Silver Lion and propagates 1 FIRE once to Bob")
	check(a.hand_limit_bonus == 3 and a.benny_damage_count(lucas) == 1,
		"I05p-Q2C Pofeng (+1 Lucas, +1 Bob propagation) and Benny Slander (1 hit) fire once at END")
	await dispose_game(game)

func check_buqu_end_order_breath_merge_and_no_end_interject():
	# Q4A-1: Christine own 有容 -> clockwise Simba 团费 -> Lucas 不屈 -> pre-settlement Breath merges into 不屈 -> no END interject!
	var game = lucas_fixture(5, 3)
	var chr: Player = game.players[0]
	var simba: Player = game.players[1]
	var tim: Player = game.players[2]
	var lucas: Player = game.players[3]

	chr.general_name = CHRISTINE
	chr.gender = "female"
	chr.christine_ei_enabled = true
	chr.christine_yourong_enabled = true
	chr.christine_yourong_turn = game.turn_manager.turn_id
	chr.christine_ei_used_turn = -1
	chr.hp = 3
	chr.max_hp = 3

	simba.general_name = SIMBA
	simba.simba_tuanfei_enabled = true
	simba.tuanfei_extra_draws = 3

	tim.general_name = TIM
	tim.tim_breath_enabled = true
	tim.max_hp = 4
	tim.hp = 4
	tim.hand.append(CardBase.create(FIRE_STRIKE))

	var t1: int = game.turn_manager.turn_id
	await game._deal_damage_result(chr, lucas, 2, PHYSICAL)
	lucas.hand.append(CardBase.create(PEACH))
	lucas.hp = 4 # injured, has Peach, but END 【不屈】 must NOT trigger 【等一下听我说】!

	var breath_skills: Array[String] = []
	var interject_during_end := [0]
	var simba_hand_at_buqu := [-1]
	game._tim_breath_ask_override = func(_t, actor, sk, _v):
		breath_skills.append(sk)
		return actor == lucas and sk == "不屈"
	game._tim_breath_win_override = func(t, actor, _opts, _v):
		simba_hand_at_buqu[0] = simba.hand_size()
		check(actor == lucas and lucas.pending_buqu_amount(t1) == 2 and lucas.hp == 4,
			"I05p-Q4A-2 Breath fires right before 不屈 pops pending total")
		return {"mode": "card", "sub": FIRE_STRIKE, "card": t.hand[0]}
	game._rps_override = func(p): return GameManager.RPS_ROCK if p == tim else GameManager.RPS_SCISSORS # Tim wins (rock vs scissors)
	game._lucas_interject_override = func(_p, g, _c, _v):
		if game.turn_manager.current_phase == TurnManager.Phase.END:
			interject_during_end[0] += 1
		return -1

	game.turn_manager._change_phase(TurnManager.Phase.END)
	await create_timer(0.05).timeout

	var hist_texts: Array[String] = []
	for e in game.action_history.entries:
		hist_texts.append(str(e.text))
	var yr_idx := -1
	var tf_idx := -1
	var bq_idx := -1
	for hi in hist_texts.size():
		var txt := hist_texts[hi]
		if "【有容】结算" in txt: yr_idx = hi
		if "【团费】" in txt: tf_idx = hi
		if "结算【不屈】" in txt: bq_idx = hi
	check(chr.hp == 2 and yr_idx >= 0 and tf_idx > yr_idx and bq_idx > tf_idx,
		"I05p-Q4A-1 turn-owner Christine 有容 settles before clockwise Simba 团费 and Lucas 不屈")
	check(simba_hand_at_buqu[0] == 1 and lucas.hp == 1 and lucas.pending_buqu_amount(t1) == 0,
		"I05p-Q4A-2 / Q5 Tim Breath damage (1 FIRE) merged with 2 PHYSICAL into one 3 dmg hit")
	check(breath_skills.count("不屈") == 1 and interject_during_end[0] == 0,
		"I05p-Q5 at most one Breath per 不屈 settlement and NO interject opened during END 不屈")
	await dispose_game(game)

func check_buqu_extra_turn_early_death_seal_and_sage():
	# 1. Extra turn isolation (Q4B) & TIME-08 / I-Q2 early death settlement before Sunny Time fracture
	var game = lucas_fixture(5, 1)
	var a: Player = game.players[0]
	var lucas: Player = game.players[1]
	var st: Player = game.players[2]
	var philipp: Player = game.players[3]

	st.general_name = SUNNY_TIME
	st.sunny_time_fracture_enabled = true
	st.sunny_time_phase_dive_enabled = true
	st.sunny_time_timeweave_enabled = true
	st.max_hp = 3
	st.hp = 3
	game._sunny_time_phase_dive_override = func(_p, _v): return 0
	game._timeweave_choice_override = func(_actor, _nom): return 1

	var outer_turn: int = game.turn_manager.turn_id
	lucas.max_hp = 8
	lucas.hp = 8
	await game._deal_damage_result(philipp, lucas, 2, PHYSICAL)
	check(lucas.pending_buqu_amount(outer_turn) == 2 and lucas.hp == 8,
		"I05p-Q4B outer turn records 2")

	# Kill turn owner A before END -> I-Q2 settles outer_turn as source-free BEFORE Sunny Time extra turn!
	game.lan_enabled = false
	game._ai_response_override = func(_v, _k, _o): return -1
	philipp.general_name = JACK
	philipp.jack_angle_enabled = true
	var saw_settled_before_extra := [false]
	game._sunny_time_phase_dive_override = func(_p, _v):
		saw_settled_before_extra[0] = (lucas.hp == 6 and lucas.pending_buqu_amount(outer_turn) == 0)
		return 0
	await game._deal_damage_result(st, a, 5, PHYSICAL)
	check(a.is_dead() and saw_settled_before_extra[0] and lucas.hp == 6 and lucas.pending_buqu_amount(outer_turn) == 0,
		"TIME-08 / I-Q2 dying turn owner before END settles 不屈 immediately as source-free before Fracture extra turn")

	# 2. Pure Q4B isolation: extra turn END settles only extra turn's damage, keeping outer turn's pending entry!
	game.lan_enabled = true
	game.turn_manager.next_turn()
	await create_timer(0.05).timeout
	var t_outer: int = game.turn_manager.turn_id
	await game._deal_damage_result(philipp, lucas, 2, PHYSICAL)
	var b: Player = game.players[4]
	game.turn_manager.begin_extra_turn(st.seat_index)
	var t_extra: int = game.turn_manager.turn_id
	await create_timer(0.02).timeout
	await game._deal_damage_result(st, lucas, 1, FIRE)
	check(lucas.pending_buqu_amount(t_outer) == 2 and lucas.pending_buqu_amount(t_extra) == 1,
		"I05p-Q4B outer turn and Fracture extra turn maintain separate buqu_records")
	game.turn_manager._change_phase(TurnManager.Phase.END)
	await create_timer(0.05).timeout
	check(lucas.hp == 5 and lucas.pending_buqu_amount(t_extra) == 0 and lucas.pending_buqu_amount(t_outer) == 2,
		"I05p-Q4B extra turn END settles only extra turn dmg (1), outer turn (2) untouched")
	await dispose_game(game)

	# 3. Philipp 【九莲宝灯】 seal settles immediately with current source/element and NO Breath (Q4C)
	var game2 = lucas_fixture(5, 1)
	var l2: Player = game2.players[1]
	var p2: Player = game2.players[2]
	var tim2: Player = game2.players[3]
	var src2: Player = game2.players[0]
	p2.general_name = PHILIPP
	p2.philipp_lantern_enabled = true
	p2.max_hp = 12
	p2.hp = 12
	tim2.general_name = TIM
	tim2.tim_breath_enabled = true
	var seal_breath_asked := [false]
	game2._tim_breath_ask_override = func(_t, actor, sk, _v):
		if sk == "不屈": seal_breath_asked[0] = true
		return false
	await game2._deal_damage_result(src2, l2, 2, FIRE)
	game2.turn_manager.current_player_idx = p2.seat_index
	game2.turn_manager.play_actor_idx = p2.seat_index
	p2.philipp_sealed = false
	game2._philipp_seals[l2] = {"source": p2, "turn": game2.turn_manager.turn_id}
	l2.philipp_sealed = true
	await game2._on_lucas_sealed(l2)
	check(l2.hp == 3 and l2.pending_buqu_amount() == 0 and not seal_breath_asked[0],
		"I05p-Q4C Philipp seal settles pending 不屈 immediately with NO Tim Breath")

	# 4. Sage restoration clears pending buqu_records (Q4C)
	l2.philipp_sealed = false
	game2._philipp_seals.erase(l2)
	await game2._deal_damage_result(src2, l2, 2, PHYSICAL)
	check(l2.pending_buqu_amount() == 2, "Pre-condition: pending 不屈 recorded before Sage restoration")
	l2.restore_game_start_state()
	check(l2.pending_buqu_amount() == 0 and l2.buqu_records.is_empty() and l2.hp == l2.max_hp,
		"I05p-Q4C Sage restoration clears all pending 不屈 records")
	await dispose_game(game2)

func check_interject_gaps_legality_quotas_ei_breath_and_slander():
	# 1. Legality filtering + independent per-turn_id quotas + 5 phase gaps + PLAY idle + ei & Breath!
	var game = lucas_fixture(5, 1)
	var a: Player = game.players[0]
	var lucas: Player = game.players[1]
	var chr: Player = game.players[2]
	var tim: Player = game.players[3]
	var benny: Player = game.players[4]

	chr.general_name = CHRISTINE
	chr.gender = "female"
	chr.christine_ei_enabled = true
	chr.hand.append(CardBase.create(STRIKE))

	tim.general_name = TIM
	tim.tim_breath_enabled = true
	tim.max_hp = 4
	tim.hp = 4
	tim.hand.append(CardBase.create(STRIKE))

	# Illegal cards only -> zero candidates
	lucas.hand.append(CardBase.create(DODGE))
	lucas.hand.append(CardBase.create(NULLIFICATION))
	lucas.hand.append(CardBase.create(SACRIFICE))
	lucas.hand.append(CardBase.create(PEACH)) # full HP -> illegal
	check(game._lucas_interject_candidates(lucas).is_empty(),
		"I05p-Q1B Dodge/Nullification/Sacrifice/full-HP Peach are illegal for 等一下听我说")

	# Injured + Wine + Strike -> test quotas, multi-play in one gap, and Tim Breath 1 HP loss!
	lucas.hp = 4
	lucas.hand.clear()
	lucas.hand.append(CardBase.create(WINE))
	lucas.hand.append(CardBase.create(STRIKE))
	lucas.hand.append(CardBase.create(WINE))
	lucas.hand.append(CardBase.create(STRIKE))
	lucas.hand.append(CardBase.create(PEACH))

	a.max_hp = 6
	a.hp = 6
	var turn1: int = game.turn_manager.turn_id
	var phase_gap_seq := [WINE, STRIKE, -1]
	game._christine_ei_override = func(_c, _a, _sk, _v): return "" # decline first
	game._tim_breath_ask_override = func(_t, _a, sk, _v): return sk == "等一下听我说"
	game._rps_override = func(p): return GameManager.RPS_SCISSORS if p == tim else GameManager.RPS_ROCK # Tim loses (scissors vs rock) -> 1 HP loss!
	game._lucas_interject_override = func(_p, _g, _c, _v):
		if phase_gap_seq.is_empty(): return -1
		var sub: int = phase_gap_seq.pop_front()
		if sub == STRIKE:
			return {"sub": STRIKE, "targets": [a.seat_index]}
		return sub

	var gap_valid := func(): return not game._game_over
	await game._offer_lucas_phase_gap("出牌→弃牌", gap_valid)
	check(a.hp == 4 and lucas.wine_stacks == 0 and lucas.hand_size() == 3,
		"I05p-Q1B multi-play Wine+Strike in one gap deals 2 dmg and consumes independent quotas")
	check(tim.hp == 2, "I05p-Q1C Tim lost 1 HP twice after failing Breath RPS on Lucas interject (no legal target)")
	check(not game._lucas_can_declare_sub(lucas, WINE) and not game._lucas_can_declare_sub(lucas, STRIKE),
		"I05p-Q1B exhausted Wine & Strike quotas block further uses in same turn_id")
	check(game._lucas_can_declare_sub(lucas, PEACH),
		"I05p-Q1B Peach remains legal when injured after Strike/Wine exhausted")

	# Christine 【èi】 pre-cost block preserves Peach, skips Breath, disables for rest of turn1, resets on turn2!
	var breath_on_interject := [false]
	game._christine_ei_override = func(_c, _a, _sk, _v): return "discard"
	game._tim_breath_ask_override = func(_t, _a, sk, _v):
		if sk == "等一下听我说":
			breath_on_interject[0] = true
		return sk == "等一下听我说"
	var peach_try := [PEACH, -1]
	game._lucas_interject_override = func(_p, _g, _c, _v):
		return -1 if peach_try.is_empty() else peach_try.pop_front()
	await game._offer_lucas_phase_gap("弃牌→结束", gap_valid)
	check(lucas.hand_size() == 3 and lucas.hp == 4 and not breath_on_interject[0]
		and lucas.is_skill_disabled_by_ei("等一下听我说", turn1) and not game._lucas_can_interject_now(lucas),
		"I05p-Q1C Christine èi blocks BEFORE Peach payment, skips Tim Breath, and disables skill for rest of turn_id")

	# Next turn -> quotas, Wine, and èi disable all refresh!
	game.turn_manager.next_turn()
	await create_timer(0.05).timeout
	var turn2: int = game.turn_manager.turn_id
	check(turn2 != turn1 and not lucas.is_skill_disabled_by_ei("等一下听我说", turn2)
		and game._lucas_can_declare_sub(lucas, WINE) and game._lucas_can_declare_sub(lucas, STRIKE)
		and game._lucas_can_declare_sub(lucas, PEACH),
		"I05p-Q1B/C new independent turn_id refreshes Lucas quotas and clears Christine èi disable")

	# Verify natural progression hits all 5 gap labels when Lucas is active (START->JUDGE, JUDGE->DRAW, DRAW->PLAY, PLAY->DISCARD, DISCARD->END)
	# Also verify Lucas's own PLAY phase is normal play (not _lucas_interject_btn / _can_open_lucas_play_interject == false)!
	game.turn_manager.current_player_idx = lucas.seat_index
	game.turn_manager.play_actor_idx = lucas.seat_index
	game.turn_manager.current_phase = TurnManager.Phase.PLAY
	check(not game._can_open_lucas_play_interject(lucas, true),
		"I05p-Q1A Lucas's own PLAY phase does not trigger 等一下听我说")

	game.turn_manager.current_player_idx = a.seat_index
	game.turn_manager.play_actor_idx = a.seat_index
	game.turn_manager.current_phase = TurnManager.Phase.PLAY
	var recorded_gaps: Array[String] = []
	game._christine_ei_override = func(_c, _a, _sk, _v): return ""
	game._tim_breath_ask_override = func(_t, _a, _sk, _v): return false
	game._lucas_interject_override = func(_p, gap_label, _c, _v):
		recorded_gaps.append(gap_label)
		return -1
	game.lan_enabled = false
	check(game._can_open_lucas_play_interject(lucas, true),
		"I05p-Q1A other player's idle PLAY opens 等一下听我说")
	await game._perform_lucas_play_interject(lucas, true)
	game.lan_enabled = true
	check(recorded_gaps.has("出牌阶段空闲"), "I05p-Q1A PLAY idle interject gap invoked")

	for label in ["回合开始→判定", "判定→摸牌", "摸牌→出牌", "出牌→弃牌", "弃牌→结束"]:
		await game._offer_lucas_phase_gap(label, gap_valid)
	check(recorded_gaps.has("回合开始→判定") and recorded_gaps.has("判定→摸牌")
		and recorded_gaps.has("摸牌→出牌") and recorded_gaps.has("出牌→弃牌") and recorded_gaps.has("弃牌→结束"),
		"I05p-Q1A all five phase-transition gaps invoke 等一下听我说")

	# Verify Benny Slander target list includes ONLY 等一下听我说, NOT locked 不屈
	check(GameManager.BENNY_SKILL_LOSS_TARGETS.get(LUCAS, []) == ["等一下听我说"],
		"I05p-Q1C Benny Slander can remove 等一下听我说 while 不屈 stays locked")
	await dispose_game(game)

func check_lucas_steve_ub_q54():
	# Case 1 (UB-Q54): Steve holding borrowed 【èi】 learns 【等一下听我说】 BEFORE 【èi】 check, losing interception eligibility.
	var game = lucas_fixture(4, 1)
	var a: Player = game.players[0]
	var lucas: Player = game.players[1]
	var steve: Player = game.players[2]
	var christine: Player = game.players[3]
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	steve.steve_learned_skill = "èi"
	steve.hand.append(CardBase.create(STRIKE))
	lucas.hp = 3
	lucas.hand.append(CardBase.create(PEACH))
	var ei_askers: Array[Player] = []
	game._christine_ei_override = func(c, _a, _sk, _v):
		ei_askers.append(c)
		return "discard"
	var first_try := [PEACH, -1]
	game._lucas_interject_override = func(_p, _g, _c, _v):
		return -1 if first_try.is_empty() else first_try.pop_front()
	var turn1: int = game.turn_manager.turn_id
	var gap_valid := func(): return not game._game_over and game.turn_manager.turn_id == turn1
	await game._offer_lucas_phase_gap("出牌→弃牌", gap_valid)
	check(steve.steve_learned_skill == "等一下听我说" and not ei_askers.has(steve)
		and lucas.hp == 4 and lucas.hand_size() == 0,
		"UB-Q54/I05p Lucas 等一下听我说 teaches Steve before èi, removing borrowed èi eligibility")

	# Case 2 (UB-Q54): Native Christine blocks Lucas with 【èi】; Steve still learned 【等一下听我说】 first.
	steve.steve_learned_skill = "女人"
	christine.general_name = CHRISTINE
	christine.christine_ei_enabled = true
	christine.hand.append(CardBase.create(STRIKE))
	game.turn_manager.turn_id += 1
	var turn2: int = game.turn_manager.turn_id
	var gap_valid2 := func(): return not game._game_over and game.turn_manager.turn_id == turn2
	lucas.hp = 3
	lucas.hand.clear()
	lucas.hand.append(CardBase.create(PEACH))
	ei_askers.clear()
	var steve_skill_at_ei: Array[String] = []
	game._christine_ei_override = func(c, _a, _sk, _v):
		ei_askers.append(c)
		steve_skill_at_ei.append(steve.steve_learned_skill)
		return "discard" if c == christine else ""
	var second_try := [PEACH, -1]
	game._lucas_interject_override = func(_p, _g, _c, _v):
		return -1 if second_try.is_empty() else second_try.pop_front()
	await game._offer_lucas_phase_gap("出牌→弃牌", gap_valid2)
	check(steve_skill_at_ei.size() == 1 and steve_skill_at_ei[0] == "等一下听我说"
		and steve.steve_learned_skill == "èi" and ei_askers.size() == 1 and ei_askers[0] == christine
		and lucas.hp == 3 and lucas.hand_size() == 1 and lucas.is_skill_disabled_by_ei("等一下听我说", turn2),
		"UB-Q54/I05p native Christine èi sees Steve already learned 等一下听我说, blocks Lucas, then teaches Steve èi")

	# Case 3: 【不屈】 settlement teaches same-region Steve 【不屈】 before Tim Breath check.
	steve.steve_learned_skill = "女人"
	lucas.buqu_records[turn2] = {"amount": 1, "source": a, "element": PHYSICAL}
	await game._settle_lucas_buqu(lucas, turn2, true, false)
	check(steve.steve_learned_skill == "不屈" and lucas.hp == 2 and lucas.pending_buqu_amount(turn2) == 0,
		"I05o/I05p Lucas 不屈 settlement teaches same-region Steve 不屈")
	await dispose_game(game)
