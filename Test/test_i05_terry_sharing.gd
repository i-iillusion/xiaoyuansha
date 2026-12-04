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
