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
	game.queue_free()
	await process_frame
	print("RESULT: %d asserts, %d failures" % [checks, failures])
	quit(1 if failures else 0)
