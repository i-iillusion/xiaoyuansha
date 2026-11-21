extends RefCounted

const STRIKE = CardData.CardSubType.STRIKE
const DODGE = CardData.CardSubType.DODGE
const PEACH = CardData.CardSubType.PEACH
const DUEL = CardData.CardSubType.DUEL
const COUNTER = CardData.CardSubType.NULLIFICATION

func action(game, target, sub: int, completed: Array):
	await game.execute_card_on_target(target, sub)
	completed.append(true)

func live_counter(game, completed: Array):
	completed.append(await game._ask_nullification_chain_result("测试原锦囊", Callable(), game.players[0], game.players[2]))

func activate(bridge, seat: int) -> bool:
	var controls = load("res://Test/i05_sally_smoking_action_cases.gd").new()
	var token = controls.token(bridge, seat, "发动日式英语")
	return not token.is_empty() and not bridge.submit((seat + 1) % 5, token) and bridge.submit(seat, token)

func run(t):
	var fixture = load("res://Test/i05_sally_jiegui_cases.gd").new()
	for mode in ["sacrifice", "rescue", "duel", "counter", "replacement"]:
		var game = fixture.fixture(t)
		var owner: Player = game.players[1] if mode == "counter" else game.players[0]
		var target: Player = game.players[1]
		var third: Player = game.players[2]
		owner.general_name = "菲利普·霓虹"
		owner.philipp_english_enabled = true
		var strike: CardBase = CardBase.create(STRIKE)
		var dodge: CardBase = CardBase.create(DODGE)
		var peach: CardBase = CardBase.create(PEACH)
		var counter: CardBase = CardBase.create(COUNTER)
		if mode in ["sacrifice", "rescue"]:
			target.hp = 1
			target.hand.append(dodge)
			owner.hand.append(strike)
			third.hand.append(CardBase.create(CardData.CardSubType.SACRIFICE) if mode == "sacrifice" else peach)
			game._dodge_override = func(): return true
			game._rescue_choice_override = func(rescuer, victim, _options):
				return PEACH if mode == "rescue" and rescuer == third and victim == target else -1
			game._sacrifice_actor_override = func(responder, victim, _amount):
				return mode == "sacrifice" and responder == third and victim == target
		elif mode == "counter":
			owner.hand.append(counter)
			third.hand.append(CardBase.create(COUNTER))
			game._nullify_override = func(): return true
		else:
			owner.hand.append(CardBase.create(DUEL))
			target.hand.append(strike)
			target.hand.append(counter)
			game._nullify_override = func(): return true
			if mode == "replacement":
				var leo: Player = game.players[4]
				leo.general_name = "里奥·普利威尔"
				leo.prep_tokens = 1
				game._prep_replace_override = func(_leo, _actor, _target, _current, _options):
					return CardData.CardSubType.BARBARIAN_INVASION
		var bridge = LanGameBridge.new()
		t.root.add_child(bridge)
		bridge.game = game
		var completed: Array = []
		if mode == "counter": live_counter(game, completed)
		else: action(game, target, STRIKE if mode in ["sacrifice", "rescue"] else DUEL, completed)
		await t.process_frame
		t.check(completed.is_empty() and owner.hand.is_empty() and activate(bridge, owner.seat_index),
			"I05g3 accepted card offers English before defense: " + mode)
		for _frame in 4: await t.process_frame
		t.check(owner.philipp_english_round == game.turn_manager.rounds.round_id and game._pending_card_actions.is_empty(),
			"I05g3 only official confirming seat spends the round allowance: " + mode)
		match mode:
			"sacrifice":
				t.check(completed == [true] and target.hp == 1 and third.hp == 4 and target.hand == [dodge],
					"I05g-Q1 cannot Dodge, can Sacrifice")
				game.turn_manager.strike_count_this_turn = 0
				owner.hand.append(CardBase.create(STRIKE))
				await game.execute_card_on_target(target, STRIKE)
				t.check(target.hp == 1 and target.hand.is_empty(), "I05g3 next Strike in same round allows Dodge")
			"rescue":
				t.check(completed == [true] and target.hp == 1 and target.hand == [dodge] and game.deck._discard.count(peach) == 1,
					"I05g-Q1 cannot Dodge, can enter ordinary Peach rescue")
			"duel":
				t.check(completed == [true] and target.hp == 4 and target.hand == [strike, counter],
					"I05g-Q5 prohibited Duel does one damage without Nullification or either Strike")
			"counter":
				t.check(completed == [GameManager.NullificationOutcome.NULLIFIED] and third.hand_size() == 1
					and game.deck._discard.count(counter) == 1, "I05g-Q5 confirmed Nullification ends the chain")
			"replacement":
				t.check(completed == [true] and game.players.slice(1).all(func(p): return p.hp == 4)
					and target.hand == [strike, counter] and game.turn_manager.aoe_count_this_turn == 1,
					"I05g3 English follows final Prep AOE across the same declared card")
		bridge.game = null
		bridge.queue_free()
		await fixture.dispose(t, game)
