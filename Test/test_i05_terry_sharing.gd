extends SceneTree

const Fixture = preload("res://Test/i05_sunny_corruption_card_draw_cases.gd")
var checks := 0
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: " + message)


func run() -> void:
	var game = Fixture.new().fixture(self)
	game.lan_enabled = false
	var terry: Player = game.players[0]
	var steve: Player = game.players[1]
	var tim: Player = game.players[2]
	var sharing = game._terry_shared_hands
	terry.general_name = "泰瑞·谢尔"
	steve.general_name = "史蒂夫·UB"
	steve.steve_learned_skill = "共享"
	for body in [terry, steve, tim]:
		body.clear_hand_silent()
		body.determined_cards.clear()
	check(sharing.connect_players(terry, steve), "泰瑞发起")
	check(game._terry_share_target_legal(steve, terry), "史蒂夫可反向选择泰瑞")
	check(sharing.connect_players(steve, terry), "史蒂夫发起")
	check(sharing.protects_last_card(terry, steve), "泰瑞最后一张受保护")
	check(sharing.protects_last_card(steve, terry), "史蒂夫最后一张受保护")
	check(sharing.connect_players(steve, tim), "呼吸增加独立搭档")
	check(not sharing.has_connection(terry, tim), "连接权限不会传递")
	steve.append_hand_card_silent(null)
	check(not game._can_borrow_terry_hand(terry, steve), "最后一张不能向史蒂夫借")
	steve.steve_learned_skill = "呼吸"
	check(game._can_borrow_terry_hand(terry, steve), "换学保留连接但解除最后一张保护")
	terry.append_hand_card_silent(null)
	terry.append_hand_card_silent(null)
	steve.clear_hand_silent()
	steve.philipp_sealed = true
	check(not game._can_borrow_terry_hand(steve, terry), "封锁一方不能借牌")
	steve.philipp_sealed = false
	var sub = CardData.CardSubType.DODGE
	var receipts = game._terry_borrow_options(steve, sub, true)
	check(receipts.size() == 2, "两张任意牌都可选")
	var accept = func(): return true
	var unused_prompt = func(_progress): return false
	var result = await game._ask_basic_card_responses(steve, sub, unused_prompt, 2, accept)
	check(result == GameManager.BasicResponseOutcome.DECLINED, "需要双闪时第二张被保护")
	check(terry.hand_size() == 1 and steve.hand_size() == 0, "第一张支付且扣原牌主")
	terry.append_hand_card_silent(null)
	check(await game._pay_terry_borrow(steve, receipts[0], sub, accept) == null, "已支付凭据不可重放")
	terry.clear_hand_silent()
	terry.append_hand_card_silent(CardBase.create(CardData.CardSubType.DODGE))
	var counter = CardBase.create(CardData.CardSubType.NULLIFICATION)
	terry.determined_cards.append(counter)
	game._nullify_override = func(): return false
	game._ai_response_override = func(_view, kind, _options):
		return CardData.CardSubType.NULLIFICATION if kind == "nullification" else -1
	var answered = await game._ask_nullification_round_result("共享无懈验收")
	check(answered.get("actor") == steve, "共享无懈记实际响应者")
	check(not terry.determined_cards.has(counter) and game.deck.discard_top() == counter,
		"具体无懈从实际牌主移入弃牌堆")
	var dying: Player = game.players[3]
	dying.lose_hp(dying.hp)
	var peach = CardBase.create(CardData.CardSubType.PEACH)
	terry.determined_cards.append(peach)
	check(await game._use_rescue_card(steve, dying, CardData.CardSubType.PEACH), "可借到具体桃求救")
	check(dying.hp == 1 and not terry.determined_cards.has(peach) and game.deck.discard_top() == peach,
		"救援生效并扣实际牌主")
	sharing.disconnect_player(terry)
	check(not sharing.has_connection(terry, steve), "移除一人清除其双向连接")
	check(sharing.has_initiated_connections(steve), "仍有蒂姆连接时禁止补选")
	check(sharing.initiated_connection(steve, tim), "其他关系保留")
	await verify_awakening_and_visibility(game, steve, terry)
	await verify_reflected_strike(game, steve, tim)
	await verify_reflected_trick(game, steve, terry)
	await verify_shared_uses(game, steve, terry)
	game.queue_free()
	await process_frame
	await verify_whole_strike_and_zhuangbi()
	await verify_reflected_paid_skills()
	await verify_reflected_transfers_and_follower()
	await verify_reflected_gift_and_good_deed()
	await verify_reflected_lantern()
	await verify_reflected_judge_play_and_contests()
	await verify_reflected_speech()
	await verify_reflected_spy_and_slander()
	await verify_reflected_filming_and_emergency()
	await verify_reflected_basketball_and_meme()
	await verify_reflected_share_and_corruption()
	await verify_reflected_basketball_match()
	await verify_reflected_homophobia()
	await verify_reflected_kaiwen_and_han()
	await verify_gather_stays_across_mountains()
	await verify_reflected_gather_same_region()
	await verify_bridge_start()
	await verify_opening_health_matrix()
	await verify_kill_reward(false)
	await verify_kill_reward(true)
	print("RESULT: %d asserts, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func verify_awakening_and_visibility(game: GameManager, actor: Player, target: Player) -> void:
	game._terry_shared_hands.clear()
	actor.general_name = "泰瑞·谢尔"
	target.general_name = "史蒂芬·彼特先斯"
	actor.clear_hand_silent()
	target.clear_hand_silent()
	target.determined_cards.clear()
	var strike = CardBase.create(CardData.CardSubType.STRIKE)
	target.determined_cards.append(strike)
	actor.determined_cards.append(CardBase.create(CardData.CardSubType.DODGE))
	game._terry_shared_hands.connect_players(actor, target)
	var bridge = LanGameBridge.new()
	bridge.game = game
	actor.philipp_sealed = true
	check(bridge.snapshot(actor.seat_index).shared_hands.is_empty(), "封锁者看不到搭档的具体牌")
	var reverse_view = bridge.snapshot(target.seat_index).shared_hands
	check(reverse_view.size() == 1 and reverse_view[0].concrete == [CardData.CardSubType.DODGE],
		"未封锁方仍看得到封锁方的具体手牌")
	check(bridge.snapshot(2).shared_hands.is_empty(), "第三方看不到共享牌")
	actor.philipp_sealed = false
	var visible = bridge.snapshot(actor.seat_index).shared_hands
	check(visible.size() == 1 and visible[0].concrete == [CardData.CardSubType.STRIKE], "解封后恢复具体牌可见")
	bridge.free()
	actor.determined_cards.clear()
	actor.equip_card_to_slot("weapon", CardBase.create(CardData.CardSubType.QINGLONG_BLADE))
	game.turn_manager.current_player_idx = actor.seat_index
	game.turn_manager.current_phase = TurnManager.Phase.PLAY
	game._awaken_pick_override = func(): return 1
	game._corruption_choice_override = func(_p, _batch, _stage, _valid): return -1
	await game.execute_card_on_target(target, CardData.CardSubType.STRIKE)
	check(target.awake_choice == 1, "实际牌主先完成觉醒")
	check(game.deck.discard_top() == strike, "借出的原杀进入弃牌堆")
	check(game.turn_manager.strikes_used() == 0, "无法指定时不计普通杀次数")
	check(actor.hand_size() == 0 and not game.turn_manager._strike_actors_this_turn.has(actor.seat_index),
		"无法指定时青龙未摸牌也未消耗首次资格")


func verify_reflected_strike(game: GameManager, terry: Player, attacker: Player) -> void:
	game._terry_reflection_override = func(_actor, _source, _effect, _allowed): return 0
	game._dodge_override = func(): return false
	var before_attacker = attacker.hp
	var before_terry = terry.hp
	var strike = CardBase.create(CardData.CardSubType.STRIKE)
	await game._execute_single_strike(attacker, terry, strike, strike.sub_type, EffectChain.DamageType.PHYSICAL, 2)
	check(terry.terry_reflection_used and terry.hp == before_terry, "反弹阻止原酒杀并消耗限定技")
	check(attacker.hp == before_attacker - 2, "未出闪的原来源承受原酒杀伤害")
	check(terry.hand_size() == 1 and game.turn_manager.strikes_used() == 0, "青龙奖励照常，反杀不占次数")

	terry.terry_reflection_used = false
	attacker.append_hand_card_silent(null)
	game._dodge_override = func(): return true
	await game._execute_single_strike(attacker, terry, strike, strike.sub_type, EffectChain.DamageType.PHYSICAL, 1)
	check(attacker.hand_size() == 0 and attacker.hp == before_attacker - 2, "原来源可用闪抵消反弹")
	terry.terry_reflection_used = false
	await game._execute_single_strike(attacker, terry, strike, strike.sub_type, EffectChain.DamageType.PHYSICAL,
		1, false, [], true, true)
	check(not terry.terry_reflection_used and terry.hp == before_terry - 1, "日式英语强化的杀不能反弹")


func verify_reflected_trick(game: GameManager, terry: Player, source: Player) -> void:
	var turns = game.turn_manager
	turns.current_player_idx = source.seat_index
	game._ai_response_override = func(_view, _kind, _options): return -1
	game._prep_steal_pick_override = func(_choices): return 0
	game._paixiong_override = func(): return false
	for spent in [0, 2]:
		terry.terry_reflection_used = false
		turns._set_turn_count("steal", 0, source.seat_index)
		turns._set_turn_count("steal", spent, terry.seat_index)
		source.clear_hand_silent()
		source.determined_cards.clear()
		source.append_hand_card_silent(null)
		source.append_hand_card_silent(null)
		var terry_cards = terry.hand_size()
		await game._play_steal_card(source, terry, false)
		check(terry.terry_reflection_used and source.hand_size() == 0 and terry.hand_size() == terry_cards,
			"反拆作用于原使用者，含已满额度")
		check(turns._get_turn_count("steal", source.seat_index) == 0, "反拆免除原使用者普通次数")
		check(turns._get_turn_count("steal", terry.seat_index) == mini(spent + 1, 2),
			"反拆仅在泰瑞未满额度时计一次")
	terry.terry_reflection_used = false
	source.append_hand_card_silent(null)
	source.append_hand_card_silent(null)
	var leo = game.players[4]
	leo.general_name = "里奥·普利威尔"
	leo.prep_tokens = 1
	var seen: Array = []
	game._prep_replace_override = func(_preparer, user, _target, _original, candidates):
		if user == terry: seen.append_array(candidates)
		return -1
	await game.execute_card_on_target(terry, CardData.CardSubType.DUEL)
	check(terry.terry_reflection_used and not seen.is_empty(), "反弹决斗开放再次预习")
	check(not seen.has(CardData.CardSubType.DISMANTLE) and not seen.has(CardData.CardSubType.SNATCH),
		"再次预习按泰瑞额度排除已满的拆顺")
	terry.terry_reflection_used = false
	source.append_hand_card_silent(null)
	source.hp = 1
	terry.hp = 1
	var third: Player = game.players[3]
	third.hp = 1
	await game._play_peach_garden()
	check(terry.terry_reflection_used and source.hp == 2 and terry.hp == 2 and third.hp == 2,
		"反弹桃园改发后各角色只回复一次")
	check(turns._get_turn_count("peach_garden", source.seat_index) == 0
		and turns._get_turn_count("peach_garden", terry.seat_index) == 1, "整张桃园仅计泰瑞的额度")
	terry.terry_reflection_used = false
	var delayed = CardBase.create(CardData.CardSubType.INDULGENCE)
	source.determined_cards.append(delayed)
	source.hand.clear()
	await game.execute_card_on_target(terry, CardData.CardSubType.INDULGENCE)
	check(source.judgment_cards.has(delayed) and not terry.judgment_cards.has(delayed),
		"反弹乐不思蜀将原牌置入原来源判定区")
	check(delayed.source_seat == terry.seat_index and turns._get_turn_count("indulgence", terry.seat_index) == 1
		and turns._get_turn_count("indulgence", source.seat_index) == 0, "延时反弹来源和次数归泰瑞")


func verify_shared_uses(game: GameManager, terry: Player, owner: Player) -> void:
	game.turn_manager.current_player_idx = terry.seat_index
	terry.clear_hand_silent()
	terry.determined_cards.clear()
	owner.clear_hand_silent()
	owner.determined_cards.clear()
	var wine = CardBase.create(CardData.CardSubType.WINE)
	owner.determined_cards.append(wine)
	await game.play_card(CardData.CardSubType.WINE)
	check(terry.wine_attack_bonus() == 1 and owner.wine_attack_bonus() == 0 and game.deck.discard_top() == wine,
		"借酒从牌主扣除，增伤状态归用牌者")
	var garden = CardBase.create(CardData.CardSubType.PEACH_GARDEN)
	owner.determined_cards.append(garden)
	game.turn_manager._set_turn_count("peach_garden", 0, terry.seat_index)
	terry.hp = 1
	await game.play_card(CardData.CardSubType.PEACH_GARDEN)
	check(terry.hp == 2 and owner.determined_cards.is_empty() and game.deck.discard_top() == garden,
		"空手时可借唯一具体锦囊完成主动使用")
	var sacrifice = CardBase.create(CardData.CardSubType.SACRIFICE)
	owner.determined_cards.append(sacrifice)
	game._sacrifice_actor_override = func(responder, _target, _amount): return responder == terry
	var answer = await game._maybe_sacrifice_result(game.players[2], game.players[3], 1, EffectChain.DamageType.PHYSICAL)
	check(answer.get("player") == terry and game.deck.discard_top() == sacrifice and owner.determined_cards.is_empty(),
		"借舍己记共享借牌者承担伤害，扣实际牌主")
	var provided_strike = CardBase.create(CardData.CardSubType.STRIKE)
	owner.determined_cards.append(provided_strike)
	game._dodge_override = func(): return false
	terry.consume_wine_bonus()
	var second: Player = game.players[2]
	var hp = second.hp
	var strikes_used = game.turn_manager.strikes_used()
	await game._resolve_borrowed_strike(terry, [second], CardData.CardSubType.STRIKE, func(): return true)
	check(second.hp == hp - 1 and owner.determined_cards.is_empty() and game.deck.discard_top() == provided_strike,
		"借刀要求的杀可从共享牌主取用")
	check(game.turn_manager.strikes_used() == strikes_used, "借刀要求的杀仍不占普通次数")
	var victim: Player = game.players[3]
	victim.general_name = "史蒂芬·彼特先斯"
	var arbitrary_cost = CardBase.create(CardData.CardSubType.DODGE)
	owner.determined_cards.append(arbitrary_cost)
	terry.clear_hand_silent()
	terry.determined_cards.clear()
	game._paixiong_override = func(): return true
	var payment = await game._try_paixiong_block(victim, terry)
	check(payment == GameManager.PaixiongOutcome.PAID and game.deck.discard_top() == arbitrary_cost,
		"拍胸脯的弃牌可由共享具体牌支付")
	var crossbow = CardBase.create(CardData.CardSubType.LIANNU)
	game._claim_equipment_name(crossbow.sub_type, crossbow)
	owner.determined_cards.append(crossbow)
	await game.play_card(crossbow.sub_type)
	check(terry.get_equipment_card("weapon") == crossbow and owner.determined_cards.is_empty(),
		"可借走已占名的真实武器，替换借牌者自己的武器")
	var mount = CardBase.create(CardData.CardSubType.MOUNT_PLUS)
	owner.determined_cards.append(mount)
	await game.play_card(mount.sub_type)
	check(terry.get_mount_slots().any(func(slot): return terry.get_equipment_card(slot) == mount)
		and owner.determined_cards.is_empty(), "共享坐骑真实牌落在借牌者空槽")


func verify_whole_strike_and_zhuangbi() -> void:
	var game = Fixture.new().fixture(self)
	game.lan_enabled = false
	var source: Player = game.players[0]
	var terry: Player = game.players[1]
	var other: Player = game.players[2]
	terry.general_name = "泰瑞·谢尔"
	source.append_hand_card_silent(null)
	game._corruption_choice_override = func(_p, _batch, _stage, _valid): return -1
	source.equip_card_to_slot("weapon", CardBase.create(CardData.CardSubType.FANGTIAN_HALBERD))
	terry.equip_card_to_slot("weapon", CardBase.create(CardData.CardSubType.QINGLONG_BLADE))
	game._dodge_override = func(): return false
	game._terry_reflection_override = func(_actor, _source, _effect, _allowed): return 0
	var before_other = other.hp
	var strike_targets: Array[Player] = [other, terry]
	await game.execute_multi_strike(strike_targets, CardData.CardSubType.STRIKE)
	check(terry.terry_reflection_used and source.hp == 3 and terry.hp == 4 and other.hp == before_other,
		"整张方天杀反打原出杀者，排在泰瑞前的目标也不受伤")
	check(game.turn_manager._strike_actors_this_turn.has(terry.seat_index), "反杀以泰瑞作为青龙的用杀者")
	terry.terry_reflection_used = false
	source.general_name = "史蒂芬·彼特先斯"
	for player in [source, terry, other]:
		player.clear_hand_silent()
		player.determined_cards.clear()
		for count in 3:
			player.append_hand_card_silent(null)
	game._hand_discard_override = func(snapshot, count, _mandatory): return snapshot.defaults(count)
	var challengers: Array[Player] = []
	game._rps_override = func(player):
		challengers.append(player)
		return 0 if player == terry else 1
	var rps_targets: Array[Player] = [terry, other]
	await game._execute_zhuangbi(rps_targets)
	check(terry.terry_reflection_used and source.hand_size() == 2 and terry.hand_size() == 3 and other.hand_size() == 2,
		"Q46 史蒂芬有余牌也只付原费用，其他目标照付")
	check(challengers == [terry, source, terry, other], "泰瑞作为改发者与原来源和剩余目标猜拳")
	check(game.turn_manager.current_phase == TurnManager.Phase.PLAY and game._play_actor() == source,
		"反弹装逼失败后当前史蒂芬继续出牌")
	game.turn_manager.current_player_idx = terry.seat_index
	check(game.turn_manager.can_play_card(), "失败没有在泰瑞的回合登记结束阶段")
	game.turn_manager.current_player_idx = source.seat_index
	source.clear_hand_silent()
	source.append_hand_card_silent(null)
	source.awoken = true
	source.awaken_effects_applied = true
	source.awake_choice = 1
	terry.terry_reflection_used = false
	challengers.clear()
	await game._execute_zhuangbi(rps_targets)
	check(terry.terry_reflection_used and source.hand_size() == 0 and terry.hand_size() == 3 and other.hand_size() == 1,
		"Q42 史蒂芬用末张牌发动时，已付的原费用抵作他的目标费用")
	check(challengers == [terry, source, terry, other], "Q42 空手的原发动者仍与泰瑞猜拳")
	check(game.turn_manager.current_phase == TurnManager.Phase.PLAY and game._play_actor() == source,
		"Q42 反弹失败仍归还史蒂芬的出牌阶段")
	source.append_hand_card_silent(null)
	terry.terry_reflection_used = false
	var chain_targets: Array[Player] = [terry]
	await game._execute_iron_chain(chain_targets)
	check(source.chained and not terry.chained and terry.terry_reflection_used,
		"单目标铁索只反弹到原使用者")
	source.chained = false
	source.append_hand_card_silent(null)
	terry.terry_reflection_used = false
	var double_chain_targets: Array[Player] = [other, terry]
	await game._execute_iron_chain(double_chain_targets)
	check(source.chained and other.chained and not terry.chained and terry.terry_reflection_used,
		"Q41 双目标铁索的另一名原目标仍横置，泰瑞的效果反给原使用者")
	verify_policy(game, terry, source)
	game.queue_free()
	await process_frame


func verify_reflected_paid_skills() -> void:
	var game = Fixture.new().fixture(self)
	game.lan_enabled = false
	var jackie: Player = game.players[0]
	var sally: Player = game.players[1]
	var terry: Player = game.players[2]
	terry.general_name = "泰瑞·谢尔"
	sally.general_name = "萨利·赛克斯"
	sally.gender = "male"
	sally.sally_woman_enabled = true
	var woman_fee = CardBase.create(CardData.CardSubType.DODGE)
	sally.determined_cards.append(woman_fee)
	game.turn_manager.current_player_idx = sally.seat_index
	game.turn_manager.play_actor_idx = sally.seat_index
	game._terry_reflection_override = func(_actor, _source, _effect, _allowed): return 0
	check(await game._perform_sally_woman(sally, terry) == 1 and terry.terry_reflection_used,
		"Q43 空手泰瑞可反弹女人")
	check(sally.gender == "female" and terry.gender == "male" and game.deck._discard.count(woman_fee) == 1,
		"Q43 萨利变为女性，弃牌仅一次")
	jackie.general_name = "杰基·斯特朗"
	var campus_fee = CardBase.create(CardData.CardSubType.DODGE)
	jackie.determined_cards.append(campus_fee)
	terry.append_hand_card_silent(null)
	terry.terry_reflection_used = false
	game.turn_manager.current_player_idx = jackie.seat_index
	game.turn_manager.play_actor_idx = jackie.seat_index
	game._hand_discard_override = func(snapshot, count, _mandatory): return snapshot.defaults(count)
	var challengers: Array[Player] = []
	game._rps_override = func(player):
		challengers.append(player)
		return GameManager.RPS_ROCK if player == terry else GameManager.RPS_SCISSORS
	await game._execute_campus_dominator(jackie, terry)
	check(challengers == [terry, jackie] and jackie.hp == 3 and terry.hp == 4,
		"Q44 反弹后泰瑞与杰基拼点，胜者对败者造成伤害")
	check(jackie.hand_size() == 0 and terry.hand_size() == 1 and game.deck._discard.count(campus_fee) == 1,
		"Q44 杰基的原牌抵两方费用，泰瑞保留手牌")
	game.queue_free()
	await process_frame

	var roar_cases = preload("res://Test/i03_roar_cases.gd").new()
	game = await roar_cases.fixture(self)
	var chris: Player = game.players[0]
	terry = game.players[1]
	terry.general_name = "泰瑞·谢尔"
	var dragon: Player = game.unit_registry.active_units()[0]
	chris.max_hp = 8
	chris.hp = 8
	terry.hp = 5
	game._terry_reflection_override = func(_actor, _source, _effect, _allowed): return 0
	game._roar_choice_override = func(_actor, options):
		return options.find(options.filter(func(option): return option.target == terry)[0])
	check(await game._on_roar_clicked(chris) == 1 and terry.terry_reflection_used,
		"Q45 泰瑞没有龙蛋或火龙也能反弹")
	check(chris.hp == 2 and terry.hp == 5 and chris.fire_dragon_eggs == 0 and dragon.is_dead(),
		"Q45 六点火伤回到克里斯，原费用照常支付")
	await roar_cases.dispose(self, game)


func verify_reflected_transfers_and_follower() -> void:
	var game = Fixture.new().fixture(self)
	game.lan_enabled = false
	var max_player: Player = game.players[0]
	var terry: Player = game.players[1]
	var other: Player = game.players[2]
	var chris: Player = game.players[3]
	terry.general_name = "泰瑞·谢尔"
	max_player.general_name = "麦克斯·欧尼斯特"
	max_player.append_hand_card_silent(null)
	var bow = CardBase.create(CardData.CardSubType.QILING_BOW)
	var crossbow = CardBase.create(CardData.CardSubType.LIANNU)
	var sword = CardBase.create(CardData.CardSubType.QINGGANG_SWORD)
	max_player.equip_card_to_slot("weapon", bow)
	terry.equip_card_to_slot("weapon", crossbow)
	other.equip_card_to_slot("weapon", sword)
	game._hand_discard_override = func(snapshot, count, _mandatory): return snapshot.defaults(count)
	game._terry_reflection_override = func(_actor, _source, _effect, _allowed): return 0
	var pairs = [{"a": terry, "b": other, "slot_a": "weapon", "slot_b": "weapon",
		"zone": "weapon", "ok": true, "card_a": crossbow, "card_b": sword}]
	await game._commit_lanzhonghou_swap(max_player, terry, other, pairs, func(): return true)
	check(terry.get_equipment_card("weapon") == crossbow and max_player.get_equipment_card("weapon") == sword
		and other.get_equipment_card("weapon") == bow and max_player.hand_size() == 0 and game._lanzhonghou_used,
		"Q47 麦克斯与另一人交换，泰瑞保留原装备，发动费用与次数照记")
	terry.terry_reflection_used = false
	chris.general_name = "克里斯·西弗"
	var medicine_a = CardBase.create(CardData.CardSubType.STRIKE)
	var medicine_b = CardBase.create(CardData.CardSubType.WINE)
	chris.determined_cards.append(medicine_a)
	other.determined_cards.append(medicine_b)
	terry.append_hand_card_silent(null)
	game.turn_manager.current_player_idx = chris.seat_index
	game.turn_manager.current_phase = TurnManager.Phase.DRAW
	game._medicine_choice_override = func(_actor, _options): return [other, terry]
	check(await game._maybe_steal_medicine(chris) == 1 and terry.terry_reflection_used,
		"Q48 确认反弹后仍替换克里斯的摸牌")
	check(terry.hand.has(medicine_a) and terry.hand.has(medicine_b)
		and terry.hand_size() == 3 and chris.hand_size() == 0 and other.hand_size() == 0,
		"Q48 泰瑞从克里斯和另一个原目标各取得一张原牌")
	terry.terry_reflection_used = false
	var benny: Player = chris
	benny.general_name = "本尼·康绸尔"
	benny.benny_follower_enabled = true
	benny.hand.assign([null, null])
	game.turn_manager.current_phase = TurnManager.Phase.PLAY
	game.turn_manager.play_actor_idx = benny.seat_index
	check(await game._perform_benny_follower(benny, terry) == 1 and terry.terry_reflection_used,
		"Q49 本尼付费后由泰瑞反弹信徒")
	check(game.benny_follower_owner_seat(benny) == terry.seat_index and game.benny_follower_owner_seat(terry) == -1
		and not terry.has_benny_follower_skill() and not game._benny_strike_orders(terry).is_empty(),
		"Q49 信徒按泰瑞归属，并给没有信徒技能的泰瑞命令资格")
	game.lan_enabled = true
	game._restore_play_skill_buttons()
	game._start_play_countdown(17.0)
	var bridge = LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	var token = bridge.snapshot(terry.seat_index).benny_strike
	check(not token.is_empty() and not bridge.submit(benny.seat_index, token) and bridge.submit(terry.seat_index, token),
		"Q49 只有泰瑞能提交信徒命令")
	var controls = preload("res://Test/i05_sally_smoking_action_cases.gd").new()
	var order = controls.token(bridge, terry.seat_index, "令%s对%s使用【杀】" % [benny.player_name, other.player_name])
	game._dodge_override = func(): return false
	check(not order.is_empty() and bridge.submit(terry.seat_index, order)
		and benny.hand_size() == 0 and other.hp == 3 and game.benny_follower_owner_seat(benny) == -1,
		"Q49 本尼按令付牌，反弹标记在命令中消耗")
	bridge.game = null
	bridge.queue_free()
	game.queue_free()
	await process_frame


func verify_reflected_gift_and_good_deed() -> void:
	var game = Fixture.new().fixture(self)
	game.lan_enabled = false
	var max_player: Player = game.players[0]
	var terry: Player = game.players[1]
	var simba: Player = game.players[2]
	max_player.general_name = "麦克斯·欧尼斯特"
	terry.general_name = "泰瑞·谢尔"
	terry.max_hp = 4
	game._corruption_choice_override = func(_actor, _batch, _stage, _allowed): return -1
	game._terry_reflection_override = func(_actor, _source, _effect, _allowed): return 0
	game._meiyong_override = func(): return true
	game._meiyong_option_override = func(): return 1
	game._meiyong_target_override = func(): return terry
	var turn: TurnManager = game.turn_manager
	turn.phase_changed.disconnect(game._on_phase_changed)
	turn.current_phase = TurnManager.Phase.START
	var granted = await game._maybe_meiyong(max_player)
	check(granted == 1 and terry.terry_reflection_used
		and max_player.hand_size() == 3 and terry.hand_size() == 0,
		"Q50 麦克斯保留技能奖励并实际执行获赠摸牌 %s" % [str([granted, terry.terry_reflection_used, max_player.hand_size(), terry.hand_size()])])
	check(turn.current_phase == TurnManager.Phase.START and turn.granted_draw_completed,
		"Q50 获赠摸牌返回 START 并记录已结算")
	turn.current_phase = TurnManager.Phase.DRAW
	await game._do_draw(max_player.seat_index)
	check(max_player.hand_size() == 3 and terry.hand_size() == 0 and turn.current_phase == TurnManager.Phase.PLAY,
		"Q50 麦克斯跳过随后正常摸牌 %s" % [str([max_player.hand_size(), terry.hand_size(), turn.current_phase])])

	simba.general_name = "辛巴·古德曼"
	simba.simba_good_deeds_enabled = true
	simba.max_hp = 5
	simba.hp = 3
	simba.good_deed_marks = 1
	turn.current_player_idx = simba.seat_index
	turn.play_actor_idx = simba.seat_index
	terry.terry_reflection_used = false
	game._simba_deed_choice_override = func(_actor, candidates, reclaim, _allowed):
		return candidates.find(simba if reclaim else terry)
	check(await game._perform_good_deed(simba) == 1 and simba.hp == 3 and simba.good_deed_marks_from(terry, false) == 1
		and terry.total_good_deed_marks() == 0, "Q51 辛巴付费后被反弹，回复一体力并获得泰瑞标记")
	terry.hp = 0
	await game._resolve_dying(terry, null, "terry_q51")
	check(terry.hp == 1 and simba.hp == 2 and simba.total_good_deed_marks() == 1 and simba.good_deed_marks_from(terry, false) == 0,
		"Q51 泰瑞实际用回收获救，仅消耗自己反弹的标记")
	terry.terry_reflection_used = false
	simba.hp = 6
	check(await game._perform_good_deed(simba) == 1 and simba.hp == 5 and simba.total_good_deed_marks() == 1
		and terry.terry_reflection_used and terry.hp == 1 and terry.total_good_deed_marks() == 0,
		"Q51 辛巴支付后仍满血，反弹无回复、无标记")
	game.queue_free()
	await process_frame


func verify_reflected_lantern() -> void:
	var game = Fixture.new().fixture(self)
	var philipp: Player = game.players[0]
	var terry: Player = game.players[1]
	var rescuer: Player = game.players[2]
	philipp.general_name = "菲利普·霓虹"
	philipp.philipp_lantern_enabled = true
	terry.general_name = "泰瑞·谢尔"
	for _card in 6: rescuer.append_hand_card_silent(null)
	game._rescue_choice_override = func(actor, dying, _options):
		return CardData.CardSubType.PEACH if actor == rescuer and dying == philipp else -1
	game._terry_reflection_override = func(_actor, _source, _effect, _allowed): return 0
	var bridge = LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	var completed: Array = []
	var lantern_cases = preload("res://Test/i05_philipp_lantern_cases.gd").new()
	lantern_cases.launch(game, philipp, completed)
	await process_frame
	var controls = preload("res://Test/i05_sally_smoking_action_cases.gd").new()
	var token = controls.token(bridge, philipp.seat_index, terry.player_name)
	check(not token.is_empty() and bridge.submit(philipp.seat_index, token), "Q52 菲利普在真实选人窗口确认")
	await process_frame
	check(completed == [1] and philipp.hp == 1 and philipp.philipp_sealed and not terry.philipp_sealed
		and terry.terry_reflection_used and rescuer.hand_size() == 0,
		"Q52 菲利普支付九体力并获救后，反弹令菲利普被封锁 %s" % [str([completed, philipp.hp, philipp.philipp_sealed, terry.philipp_sealed, terry.terry_reflection_used, rescuer.hand_size()])])
	game.turn_manager.turn_id += 1
	game._expire_philipp_seals(terry, false)
	check(philipp.philipp_sealed, "Q52 轮到泰瑞时仍封锁")
	game.turn_manager.turn_id += 1
	game._expire_philipp_seals(philipp, false)
	check(not philipp.philipp_sealed, "Q52 再次轮到菲利普时解除")
	bridge.game = null
	bridge.queue_free()
	game.queue_free()
	await process_frame


func verify_reflected_judge_play_and_contests() -> void:
	var game = Fixture.new().fixture(self)
	game.lan_enabled = false
	var actor: Player = game.players[0]
	var terry: Player = game.players[1]
	var other: Player = game.players[2]
	actor.general_name = "麦克斯·欧尼斯特"
	terry.general_name = "泰瑞·谢尔"
	game._corruption_choice_override = func(_actor, _batch, _stage, _allowed): return -1
	game._terry_reflection_override = func(_actor, _source, _effect, _allowed): return 0
	game._meiyong_override = func(): return true
	game._meiyong_option_override = func(): return 0
	game._meiyong_target_override = func(): return terry
	var turn: TurnManager = game.turn_manager
	turn.phase_changed.disconnect(game._on_phase_changed)
	turn.current_phase = TurnManager.Phase.START
	var max_indulgence = CardBase.create(CardData.CardSubType.INDULGENCE)
	var terry_indulgence = CardBase.create(CardData.CardSubType.INDULGENCE)
	actor.judgment_cards.append(max_indulgence)
	terry.judgment_cards.append(terry_indulgence)
	check(await game._maybe_meiyong(actor) == 1 and terry.terry_reflection_used and turn.granted_judge_completed
		and actor.judgment_cards.is_empty() and terry.judgment_cards == [terry_indulgence] and not turn.skip_play_phase,
		"Q53 反弹的独立判定仅处理麦克斯自己的乐，乐不影响本回合出牌")
	actor.judgment_cards.append(CardBase.create(CardData.CardSubType.SUPPLY_SHORTAGE))
	turn.current_phase = TurnManager.Phase.JUDGE
	await game._do_judge(actor.seat_index)
	check(actor.judgment_cards.size() == 1 and turn.current_phase == TurnManager.Phase.DRAW,
		"Q53 后续正常阶段跳过判定")
	actor.judgment_cards.clear()
	terry.terry_reflection_used = false
	game._meiyong_option_override = func(): return 2
	turn.turn_id += 1
	turn.current_phase = TurnManager.Phase.START
	var finished: Array = []
	var run_gift = func(): finished.append(await game._maybe_meiyong(actor))
	run_gift.call()
	await process_frame
	check(terry.terry_reflection_used and game._play_actor() == actor and turn.current_phase == TurnManager.Phase.PLAY
		and not turn._standalone_play_frame.is_empty(), "Q53 反弹的独立出牌由麦克斯进入")
	game.end_play_phase()
	await process_frame
	check(finished == [1] and turn.current_phase == TurnManager.Phase.START and turn.granted_play_completed,
		"Q53 麦克斯结束独立出牌后回到 START")
	turn.current_phase = TurnManager.Phase.PLAY
	await game._do_play(actor.seat_index)
	check(turn.current_phase == TurnManager.Phase.DISCARD and not turn.granted_play_completed,
		"Q53 麦克斯跳过正常出牌")

	actor.general_name = "比尔·盖伊"
	actor.hp = 2
	terry.hp = 2
	terry.terry_reflection_used = false
	var before = actor.hand_size()
	turn.current_phase = TurnManager.Phase.PLAY
	turn.play_actor_idx = actor.seat_index
	game._hand_discard_override = func(snapshot, count, _mandatory): return snapshot.defaults(count)
	await game._resolve_gay_payment(actor, terry, 1, func(_require_unused := true): return true)
	check(actor.hp == 3 and terry.hp == 3 and actor.hand_size() == before - 1
		and terry.terry_reflection_used and game._gay_used,
		"Q54 两人各回一点，仅比尔支付原费用")
	actor.general_name = "蒂姆·斯哈"
	actor.tim_penalty_enabled = true
	terry.terry_reflection_used = false
	var players_in_order: Array[Player] = []
	game._rps_override = func(body):
		players_in_order.append(body)
		return GameManager.RPS_SCISSORS if body == other else GameManager.RPS_ROCK
	check(await game._perform_tim_penalty(actor, [terry, other]) == 1 and terry.terry_reflection_used
		and players_in_order == [actor, terry, other] and other.tim_equip_nullified,
		"Q55 反弹保留蒂姆、泰瑞和 C，C 输后装备失效")
	turn.turn_id += 1
	game._expire_tim_penalties(terry)
	check(other.tim_equip_nullified, "Q55 轮到泰瑞时惩罚仍在")
	game._expire_tim_penalties(actor)
	check(not other.tim_equip_nullified, "Q55 轮到蒂姆时解除惩罚")
	game.queue_free()
	await process_frame


func verify_reflected_speech() -> void:
	for wins in [true, false]:
		var game = Fixture.new().fixture(self)
		game.lan_enabled = false
		var benny: Player = game.players[1]
		var terry: Player = game.players[2]
		var rescuer: Player = game.players[3]
		var other: Player = game.players[4]
		benny.general_name = "本尼·康绸尔"
		benny.benny_follower_enabled = true
		terry.general_name = "泰瑞·谢尔"
		for follower in [terry, rescuer, other]: game._benny_followers[follower] = benny
		rescuer.append_hand_card_silent(null)
		game._rescue_choice_override = func(actor, dying, _options):
			return CardData.CardSubType.PEACH if dying == benny and actor == rescuer else -1
		game.turn_manager.current_player_idx = benny.seat_index
		game.turn_manager.play_actor_idx = benny.seat_index
		game._terry_reflection_override = func(_actor, _source, _effect, _allowed): return 0
		var contests: Array[Player] = []
		game._rps_override = func(body):
			contests.append(body)
			return GameManager.RPS_ROCK if body == (terry if wins else benny) else GameManager.RPS_SCISSORS
		check(await game._perform_benny_speech(benny, terry) == 1 and contests == [terry, benny]
			and terry.terry_reflection_used and game.turn_manager.phase_skill_used("benny_speech", benny.seat_index),
			"Q56 反弹后泰瑞和本尼实际猜拳，原技能次数消耗")
		check(not game._benny_followers.has(terry) and game._benny_followers.get(rescuer) == benny
			and game._benny_followers.get(other) == benny, "Q56 只移除原目标的标记，反弹输了也保留本尼其余信徒")
		check(benny.hp == (1 if wins else 4) and rescuer.hand_size() == (0 if wins else 1) and terry.hp == 4,
			"Q56 反弹胜利时本尼降至零并可被一张桃救回")
		game.queue_free()
		await process_frame


func verify_reflected_spy_and_slander() -> void:
	var spy_cases = preload("res://Test/i05_sunny_spy_cases.gd").new()
	for lord in [true, false]:
		var game: GameManager = spy_cases.fixture(self)
		var sunny: Player = game.players[0]
		var terry: Player = game.players[1]
		var other: Player = game.players[2]
		sunny.identity = "主公" if lord else "忠臣"
		game.players[3].identity = "忠臣" if lord else "主公"
		terry.identity = "反贼"
		other.identity = "内奸"
		terry.general_name = "泰瑞·谢尔"
		game._terry_reflection_override = func(_actor, _source, _effect, _allowed): return 0
		var recipients: Array[Player] = [terry, other]
		check(await game._perform_spy_with_breath(sunny, recipients) == 1 and sunny.spy_used and terry.terry_reflection_used,
			"Q57 间谍与反弹的限定次数均消耗")
		check(terry.identity == "反贼" and sunny.identity == ("主公" if lord else "内奸")
			and other.identity == ("内奸" if lord else "忠臣"),
			"Q57 主公参与则阻止交换，合法时桑尼与另一目标交换")
		game.queue_free()
		await process_frame

	var game = Fixture.new().fixture(self)
	var benny: Player = game.players[0]
	var terry: Player = game.players[1]
	benny.general_name = "本尼·康绸尔"
	benny.benny_slander_enabled = true
	terry.general_name = "泰瑞·谢尔"
	benny.note_benny_damage_to(terry)
	benny.note_benny_damage_to(terry)
	game._terry_reflection_override = func(_actor, _source, _effect, _allowed): return 0
	var record = DamageRecord.new(benny, terry, null, 1)
	record.committed = true
	var bridge = LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	var completed: Array = []
	var run_slander = func(): completed.append(await game._try_benny_slander(record))
	run_slander.call()
	await process_frame
	var controls = preload("res://Test/i05_sally_smoking_action_cases.gd").new()
	var choose = controls.token(bridge, benny.seat_index, "发动")
	check(not choose.is_empty() and bridge.submit(benny.seat_index, choose), "Q58 本尼在第二次有效伤害后确认中伤")
	var cost = controls.token(bridge, benny.seat_index, "失去1点体力上限")
	check(not cost.is_empty() and not bridge.submit(terry.seat_index, cost) and bridge.submit(benny.seat_index, cost),
		"Q58 反弹后选项只属于本尼")
	await process_frame
	check(completed == [1] and benny.hp == 3 and benny.max_hp == 3 and terry.max_hp == 4
		and benny.benny_damage_count(terry) == 0 and terry.terry_reflection_used,
		"Q58 本尼扣上限，原两次伤害资格消耗，泰瑞无需伤害计数")
	bridge.game = null
	bridge.queue_free()
	game.queue_free()
	await process_frame


func verify_reflected_filming_and_emergency() -> void:
	var game = Fixture.new().fixture(self)
	var sunny: Player = game.players[0]
	var terry: Player = game.players[1]
	var other: Player = game.players[2]
	var simba: Player = game.players[3]
	sunny.general_name = "桑尼·斯派"
	terry.general_name = "泰瑞·谢尔"
	sunny.hp = 2
	terry.hp = 2
	other.hp = 2
	var fee = CardBase.create(CardData.CardSubType.DODGE)
	sunny.determined_cards.append(fee)
	game._hand_discard_override = func(snapshot, count, _mandatory): return snapshot.defaults(count)
	game._terry_reflection_override = func(_actor, _source, _effect, _allowed): return 0
	var targets: Array[Player] = [terry, other]
	check(await game._execute_paipian(sunny, targets) == 1 and terry.terry_reflection_used
		and sunny.hp == 3 and other.hp == 3 and terry.hp == 2 and game.deck._discard.count(fee) == 1,
		"Q59 拍片只收原费用，桑尼和另一目标各回复一点")

	simba.general_name = "辛巴·古德曼"
	simba.simba_emergency_enabled = true
	simba.hp = 3
	terry.hp = 1
	terry.terry_reflection_used = false
	game._terry_reflection_override = Callable()
	game._simba_emergency_choice_override = func(_owner, _victim, _allowed): return 0
	game._simba_deed_choice_override = func(_owner, _candidates, _reclaim, _allowed): return -1
	other.append_hand_card_silent(null)
	var rescue_hp: Array[int] = []
	game._rescue_choice_override = func(rescuer, dying, _options):
		if dying != terry or rescuer != other: return -1
		rescue_hp.append(dying.hp)
		return CardData.CardSubType.PEACH
	var bridge = LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	var completed: Array = []
	var resolve_hit = func():
		completed.append(await game._deal_damage(sunny, terry, 1, EffectChain.DamageType.PHYSICAL))
	resolve_hit.call()
	await process_frame
	var controls = preload("res://Test/i05_sally_smoking_action_cases.gd").new()
	var token = controls.token(bridge, terry.seat_index, "反弹")
	check(terry.is_dying() and simba.hp == 2 and rescue_hp.is_empty() and not token.is_empty(),
		"Q60 泰瑞处于零体力，普通求救前出现反弹按钮")
	check(not token.is_empty() and not bridge.submit(simba.seat_index, token) and bridge.submit(terry.seat_index, token),
		"Q60 濒死泰瑞能提交真实反弹命令")
	await process_frame
	check(completed.size() == 1 and terry.terry_reflection_used and terry.hp == 1
		and rescue_hp == [0] and other.hand_size() == 0 and terry.total_good_deed_marks() == 0
		and simba.hp == 3 and simba.good_deed_marks_from(terry, false) == 1,
		"Q60 急救令辛巴回复并拿到泰瑞标记，泰瑞仍需普通桃救回")
	terry.terry_reflection_used = false
	simba.reflected_good_deed_marks = {}
	rescue_hp.clear()
	game._terry_reflection_override = func(_actor, _source, _effect, _allowed): return 0
	game._simba_deed_choice_override = func(_owner, candidates, reclaim, _allowed):
		return candidates.find(simba) if reclaim else -1
	await game._deal_damage(sunny, terry, 1, EffectChain.DamageType.PHYSICAL)
	check(terry.hp == 1 and terry.terry_reflection_used and rescue_hp.is_empty()
		and simba.hp == 2 and simba.good_deed_marks_from(terry, false) == 0,
		"Q61 没有桃时，泰瑞立刻回收此次反弹的新标记脱离濒死")
	bridge.game = null
	bridge.queue_free()
	game.queue_free()
	await process_frame


func verify_reflected_basketball_and_meme() -> void:
	var game = Fixture.new().fixture(self)
	game.lan_enabled = false
	var actor: Player = game.players[0]
	var terry: Player = game.players[1]
	var other: Player = game.players[2]
	actor.general_name = "托尼·巴斯基得博"
	actor.tony_basketball_enabled = true
	actor.gain_basketball_marks(2, true)
	terry.general_name = "泰瑞·谢尔"
	game._terry_reflection_override = func(_actor, _source, _effect, _allowed): return 0
	check(await game._activate_tony_give_basketball(actor, terry, 2) == 1
		and actor.basketball_marks == 0 and actor.reflected_basketballs_from(terry) == 2
		and terry.total_basketball_marks() == 0 and terry.terry_reflection_used,
		"Q62 反弹的两枚标记归泰瑞来源，回到托尼")
	var roster: Array = game._basketball_strike_sources(actor)
	check(roster == [terry] and game._can_use_basketball_strike(actor),
		"Q62 泰瑞没有篮球技能仍提供篮球杀来源")
	game._dodge_override = func(): return false
	check(await game._perform_basketball_strike(actor, [other]) == 1 and other.hp == 3
		and actor.reflected_basketballs_from(terry) == 1 and other.reflected_basketballs_from(terry) == 1,
		"Q62 篮球杀消耗反弹所得的标记，命中奖励保留同一来源")

	actor.general_name = "海因里希·迷因"
	actor.heinrich_meme_enabled = true
	actor.heinrich_meme_uses = 2
	terry.terry_reflection_used = false
	var current = func(): return not game._game_over
	var after = game.action_history.sequence
	check(await game._resolve_heinrich_meme(actor, current, current, false, 0) == 0
		and terry.terry_reflection_used and terry.hp == 4 and actor.hp == 2 and other.hp == 1,
		"Q63 两轮玩烂梗都由泰瑞反弹，海因里希代替泰瑞承伤")
	var hits = game.action_history.entries.filter(func(entry): return entry.seq > after and entry.kind == "damage")
	check(hits.size() == 8 and hits.all(func(entry): return entry.actor == terry.seat_index)
		and actor.heinrich_meme_uses == 3 and actor.heinrich_meme_bonus_uses == [1]
		and terry.heinrich_meme_uses == 0, "Q63 八次伤害均归泰瑞，原发动计数和追加计数仍归海因里希")
	game.queue_free()
	await process_frame


func verify_reflected_share_and_corruption() -> void:
	var game = Fixture.new().fixture(self)
	var steve: Player = game.players[0]
	var terry: Player = game.players[1]
	var sunny: Player = game.players[4]
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	steve.steve_learned_skill = "共享"
	terry.general_name = "泰瑞·谢尔"
	steve.append_hand_card_silent(null)
	terry.append_hand_card_silent(null)
	sunny.append_hand_card_silent(null)
	game._terry_reflection_override = func(actor, _source, _effect, _allowed): return 0 if actor == terry else -1
	var bridge = LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	var result: Array = []
	var offer = func(): result.append(await game._offer_terry_share(steve, func(): return true))
	offer.call()
	await process_frame
	var controls = preload("res://Test/i05_sally_smoking_action_cases.gd").new()
	var token = controls.token(bridge, steve.seat_index, terry.player_name)
	check(not token.is_empty() and bridge.submit(steve.seat_index, token), "Q64 史蒂夫正常选择共享搭档")
	await process_frame
	check(result == [0] and game._terry_shared_hands.initiated_connection(terry, steve)
		and not game._terry_shared_hands.initiated_connection(steve, terry)
		and game._can_borrow_terry_hand(terry, steve) and not game._can_borrow_terry_hand(steve, terry),
		"Q64 泰瑞成为共享发起人，只有泰瑞的末张牌受这条连接保护")

	terry.terry_reflection_used = false
	game._corruption_choice_override = func(_actor, _batch, _stage, _valid): return 0
	var contestants: Array[Player] = []
	game._rps_override = func(body):
		contestants.append(body)
		return GameManager.RPS_ROCK if body == sunny else GameManager.RPS_SCISSORS
	var batch = game._draw_blank_cards(terry, 2)
	check(await game._resolve_corruption_batch(batch) == 1 and terry.terry_reflection_used
		and contestants.is_empty() and terry.hand_size() == 3 and sunny.hand_size() == 1,
		"Q65 反弹阻止贪污，双方不猜拳，批次原牌保留")
	bridge.game = null
	bridge.queue_free()
	game.queue_free()
	await process_frame


func verify_reflected_basketball_match() -> void:
	for has_reflected_marks in [false, true]:
		var game = Fixture.new().fixture(self)
		game.lan_enabled = false
		var tony: Player = game.players[1]
		var terry: Player = game.players[2]
		tony.general_name = "托尼·巴斯基得博"
		tony.tony_basketball_enabled = true
		tony.tony_match_enabled = true
		terry.general_name = "泰瑞·谢尔"
		game.players[0].mark_dead()
		for body in game.players.slice(1):
			body.hp = 12
			body.max_hp = 12
			if body != tony: body.gain_basketball_marks(1, true)
		if has_reflected_marks: tony.change_reflected_basketballs(terry, 1)
		game.turn_manager.current_player_idx = tony.seat_index
		game.turn_manager.play_actor_idx = tony.seat_index
		var asked: Array[Player] = []
		game._terry_reflection_override = func(body, _source, _effect, _allowed):
			asked.append(body)
			return 0
		var after = game.action_history.sequence
		check(await game._perform_basketball_match(tony) == 1
			and tony.tony_match_round == game.turn_manager.rounds.round_id,
			"Q66 正常比赛包括完整传球和伤害，原托尼次数照记")
		var hits = game.action_history.entries.filter(func(entry): return entry.seq > after and entry.kind == "damage")
		if has_reflected_marks:
			check(asked.is_empty() and not terry.terry_reflection_used and tony.reflected_basketballs_from(terry) == 1
				and not hits.is_empty() and hits.all(func(entry): return entry.actor == tony.seat_index),
				"Q66 泰瑞来源标记存在时没有反弹窗口，托尼照常主持")
		else:
			check(asked == [terry] and terry.terry_reflection_used and terry.hp == 12
				and not tony.playing_basketball and tony.basketball_marks == 0 and terry.playing_basketball,
				"Q66 泰瑞主持，托尼按普通参赛者清除比赛标记和状态")
			check(not hits.is_empty() and hits.all(func(entry): return entry.actor == terry.seat_index),
				"Q66 所有比赛伤害归泰瑞")
		game.queue_free()
		await process_frame


func verify_reflected_homophobia() -> void:
	var game = Fixture.new().fixture(self)
	game.lan_enabled = false
	var heinrich: Player = game.players[0]
	var terry: Player = game.players[1]
	heinrich.general_name = "海因里希·迷因"
	heinrich.heinrich_homophobia_enabled = true
	terry.general_name = "泰瑞·谢尔"
	game._corruption_choice_override = func(_actor, _batch, _stage, _allowed): return -1
	game._terry_reflection_override = func(_actor, _source, effect, _allowed): return 0 if effect == "恐同" else -1
	var invalid: Array = []
	check(await game._resolve_homophobia(heinrich, terry, func(): return true, invalid) == true
		and invalid.is_empty() and terry.terry_reflection_used and terry.hand_size() == 1 and heinrich.hand_size() == 0,
		"恐同独立效果反弹给空手海因里希，泰瑞摸牌")
	game.queue_free()
	await process_frame


func verify_reflected_kaiwen_and_han() -> void:
	var game = Fixture.new().fixture(self)
	game.lan_enabled = false
	var kaiwen: Player = game.players[0]
	var terry: Player = game.players[1]
	kaiwen.general_name = "凯文·罗本"
	terry.general_name = "泰瑞·谢尔"
	game._kaiwen_override = func(): return true
	game._corruption_choice_override = func(_actor, _batch, _stage, _allowed): return -1
	game._terry_reflection_override = func(_actor, _source, effect, _allowed): return 0 if effect == "你个壊货" else -1
	var contests: Array[Player] = []
	game._rps_override = func(body):
		contests.append(body)
		return GameManager.RPS_ROCK if body == terry else GameManager.RPS_SCISSORS
	await game._deal_damage(kaiwen, terry, 1, EffectChain.DamageType.PHYSICAL)
	check(contests == [terry, kaiwen] and kaiwen.hp == 4 and terry.hp == 3
		and terry.hand_size() == 2 and kaiwen.hand_size() == 0 and terry.terry_reflection_used,
		"Q67 伤害照旧，反弹猜拳由泰瑞发起并摸两张")
	game.queue_free()
	await process_frame

	for hp in [3, 4]:
		game = Fixture.new().fixture(self)
		game.lan_enabled = false
		var philipp: Player = game.players[1]
		terry = game.players[2]
		var helper: Player = game.players[3]
		philipp.general_name = "菲利普·霓虹"
		philipp.philipp_han_enabled = true
		philipp.hp = hp
		philipp.philipp_han_marks = 3
		terry.general_name = "泰瑞·谢尔"
		terry.hp = 0
		helper.append_hand_card_silent(null)
		var rescue_hp: Array[int] = []
		game._rescue_choice_override = func(actor, dying, _options):
			if dying == terry and actor == philipp: return GameManager.RESCUE_HAN
			if dying == terry and actor == helper:
				rescue_hp.append(dying.hp)
				return CardData.CardSubType.PEACH
			return -1
		game._terry_reflection_override = func(_actor, _source, effect, _allowed): return 0 if effect == "下番" else -1
		await game._resolve_dying(terry, null, "terry_q68")
		var history = game.action_history.entries.filter(func(entry): return "反弹【下番】" in entry.text)
		check(terry.terry_reflection_used and philipp.hp == 4 and philipp.philipp_han_marks == 0
			and terry.hp == 1 and rescue_hp == [0] and helper.hand_size() == 0,
			"Q68 菲利普初始%d体力可被反弹，泰瑞等待下一位出桃" % hp)
		check(not history.is_empty() and history.back().text.ends_with("回复%d点体力" % (4 - hp)),
			"Q68 按菲利普缺血实际记录回复量")
		game.queue_free()
		await process_frame


func verify_gather_stays_across_mountains() -> void:
	var gather_cases = preload("res://Test/i04_gather_cases.gd").new()
	var game: GameManager = gather_cases.fixture(self)
	var jim: Player = game.players[0]
	var terry: Player = game.players[2]
	terry.general_name = "泰瑞·谢尔"
	var jim_hp = jim.hp
	var target_hp = terry.hp
	var offered: Array[Player] = []
	game._jim_gather_choice_override = func(_player, options, _valid): return options.find("lose")
	game._terry_reflection_override = func(target, _source, _effect, _allowed):
		offered.append(target)
		return 0
	check(not game._mountain_effect_reaches(jim, terry) and await game._activate_jushan(jim) == 1
		and terry.hp == target_hp - 1 and jim.hp == jim_hp and offered.is_empty() and not terry.terry_reflection_used,
		"Q69 聚山原效果作用另一侧，泰瑞隔山收不到反弹窗口")
	await gather_cases.dispose(self, game)


func verify_reflected_gather_same_region() -> void:
	var initial_cases = preload("res://Test/i04_initial_cases.gd").new()
	var game: GameManager = initial_cases.fixture(self, 5, true,
		func(_player, options, _allowed): return options.find([[0, 1], [2, 3]]))
	var jim: Player = game.players[0]
	var terry: Player = game.players[3]
	var other: Player = game.players[4]
	terry.general_name = "泰瑞·谢尔"
	var initial_hp = [jim.hp, terry.hp, other.hp]
	game._jim_gather_choice_override = func(_player, options, _allowed): return options.find("lose")
	game._hand_discard_override = func(snapshot, count, _mandatory): return snapshot.defaults(count)
	game._terry_reflection_override = func(_actor, _source, _effect, _allowed): return 0
	check(game._mountain_effect_reaches(jim, terry) and await game._activate_jushan(jim) == 1
		and terry.terry_reflection_used and jim.hp == initial_hp[0] - 1 and terry.hp == initial_hp[1] - 1
		and other.hp == initial_hp[2] - 1, "Q70 反弹保留同区三人，每人只失去一点体力")
	var facts = game.action_history.entries.filter(func(entry): return "反弹【聚山】，继续按原名单" in entry.text)
	check(facts.size() == 1 and facts[0].actor == terry.seat_index
		and facts[0].targets == [terry.seat_index, other.seat_index, jim.seat_index],
		"Q70 泰瑞是效果来源，保留聚山原顺序")
	game.queue_free()
	await process_frame


func verify_policy(game: GameManager, terry: Player, source: Player) -> void:
	var view = game._ai_observation(terry)
	view.mode = GameModes.FREE_FOR_ALL
	view.response = {"effect": "杀", "targets": [source.seat_index]}
	check(ResponsePolicy.choose(view, "terry_reflect", [0]) == 0, "乱斗 AI 可反弹伤害牌")
	view.response.effect = "桃园结义"
	check(ResponsePolicy.choose(view, "terry_reflect", [0]) == -1, "AI 保留有利的桃园")
	view.mode = GameModes.CLASSIC
	view.response.effect = "杀"
	check(ResponsePolicy.choose(view, "terry_reflect", [0]) == -1, "身份局 AI 不反打身份未明的玩家")


func verify_bridge_start() -> void:
	var bridge = LanGameBridge.new()
	root.add_child(bridge)
	var roster: Array[Dictionary] = [
		{"name": "泰瑞座位", "general": "泰瑞·谢尔"},
		{"name": "搭档座位", "general": "稻草人"},
	]
	check(bridge.start(roster, GameModes.FREE_FOR_ALL, AiActionPacer.Speed.FAST), "两人房主开局成功")
	var game = bridge.game
	var terry: Player = game.players[0]
	var partner: Player = game.players[1]
	check(terry.max_hp == 1, "两人乱斗泰瑞开局体力上限为一")
	var token := ""
	for attempt in 30:
		await process_frame
		for control in bridge.snapshot(0).controls:
			if control.text == "搭档座位" and not control.disabled: token = control.id
		if not token.is_empty(): break
	check(not token.is_empty(), "实际回合开始提供共享命令")
	if not token.is_empty():
		check(not bridge.submit(1, token), "搭档座位不能使用泰瑞选人令牌")
		check(bridge.submit(0, token), "泰瑞以正确座位完成选择")
		check(not bridge.submit(0, token), "已消耗选人令牌不能重放")
		await process_frame
		check(game._terry_shared_hands.has_connection(terry, partner), "正常 START 创建两座关系")
		check(bridge.snapshot(1).shared_hands.size() == 1, "客户端座位收到自己的搭档牌面")
	game._halt_countdown()
	bridge.queue_free()
	await process_frame


func verify_opening_health_matrix() -> void:
	for count in range(3, 11): # The two-player room already has an opening/command test.
		var bridge = LanGameBridge.new()
		root.add_child(bridge)
		var roster: Array[Dictionary] = []
		for index in count:
			roster.append({"name": "座位%d" % index, "general": "泰瑞·谢尔" if index == count - 1 else "稻草人"})
		var started = bridge.start(roster, GameModes.FREE_FOR_ALL, AiActionPacer.Speed.FAST)
		check(started, "%d 人房主开局" % count)
		if started:
			var terry: Player = bridge.game.players.back()
			check(terry.hp == count - 1 and terry.max_hp == count - 1,
				"%d 人乱斗房主按固定开局人数设置泰瑞体力" % count)
			bridge.game._halt_countdown()
		bridge.queue_free()
		await process_frame
	var starting = [GameManager.selected_players, GameManager.selected_mode, GameManager.selected_general,
		GameManager.random_general, GameManager.random_identity]
	GameManager.selected_players = 5
	GameManager.selected_mode = GameModes.CLASSIC
	GameManager.selected_general = "泰瑞·谢尔"
	GameManager.random_general = false
	GameManager.random_identity = false
	var game = preload("res://Scenes/Game.tscn").instantiate()
	game.auto_start = false
	root.add_child(game)
	game.start_game()
	var lord: Player = game.players[0]
	check(lord.identity == "主公" and lord.general_name == "泰瑞·谢尔"
		and lord.hp == 5 and lord.max_hp == 5 and lord.identity_max_hp_bonus == 1,
		"五人原生身份局泰瑞主公在四点基础上获得身份加成")
	GameManager.selected_players = starting[0]
	GameManager.selected_mode = starting[1]
	GameManager.selected_general = starting[2]
	GameManager.random_general = starting[3]
	GameManager.random_identity = starting[4]
	game._halt_countdown()
	game.queue_free()
	await process_frame


func verify_kill_reward(terminal: bool) -> void:
	var game = Fixture.new().fixture(self)
	game.lan_enabled = false
	game.game_mode = GameModes.CLASSIC
	var ally: Player = game.players[0]
	var terry: Player = game.players[1]
	var partner: Player = game.players[2]
	ally.identity = "忠臣"
	ally.identity_revealed = true
	terry.general_name = "泰瑞·谢尔"
	terry.identity = "主公"
	terry.identity_revealed = true
	partner.identity = "反贼"
	game.players[3].identity = "反贼"
	game.players[4].identity = "内奸"
	terry.clear_hand_silent()
	terry.determined_cards.clear()
	game._terry_shared_hands.connect_players(terry, partner)
	if terminal:
		game.players[3].mark_dead()
		game.players[4].mark_dead()
	var counts_at_choice: Array[int] = []
	game._ai_response_override = func(_view, kind, options):
		if kind == "terry_share":
			counts_at_choice.append(terry.hand_size())
			return ally.seat_index if options.has(ally.seat_index) else -1
		return -1
	partner.hp = 0
	await game._resolve_dying(partner, terry, "terry_test")
	check(partner.is_dead() and terry.hand_size() == 3, "击杀共享反贼照常摸三张")
	if terminal:
		check(game._game_over and counts_at_choice.is_empty(), "终局领完奖励直接判胜")
	else:
		check(counts_at_choice == [3] and game._terry_shared_hands.has_connection(terry, ally),
			"对局继续时先领奖，再立即创建新共享")
	game.queue_free()
	await process_frame
