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

	await check_extended_cards(t, fixture)
	await check_ai_english(t, fixture)
	await check_equipment_exclusion(t, fixture)

func judge(game, target, completed: Array):
	completed.append(await game._run_judgment(target, false))

func double_counter(game, completed: Array):
	completed.append(await game._ask_nullification_chain_result("双无懈测试", Callable(),
		game.players[0], game.players[3], {}, 2))

func check_extended_cards(t, fixture):
	for mode in ["borrowed", "delayed", "first_counter", "second_counter"]:
		var game = fixture.fixture(t)
		var seat = ["first_counter", "second_counter"].find(mode) + 1
		var owner: Player = game.players[seat]
		var first: Player = game.players[1]
		var second: Player = game.players[2]
		owner.general_name = "菲利普·霓虹"
		owner.philipp_english_enabled = true
		game._nullify_override = func(): return true
		var trick = CardData.CardSubType.BORROWED_SWORD if mode == "borrowed" else CardData.CardSubType.INDULGENCE
		var weapon = CardBase.create(CardData.CardSubType.LIANNU)
		var paid = CardBase.create(trick)
		var counter = CardBase.create(COUNTER)
		if seat == 0:
			owner.hand.append(paid)
			second.hand.append(counter)
		if mode == "borrowed":
			first.equip_card_to_slot("weapon", weapon)
			first.hand.append(CardBase.create(STRIKE))
			game._borrowed_second_target_override = func(options): return options.find(second)
			game._borrowed_strike_override = func(_first, _second, _options): return -1
		elif seat > 0:
			first.hand.append(CardBase.create(COUNTER))
			second.hand.append(CardBase.create(COUNTER))
			game.players[3].hand.append(counter)
		var bridge = LanGameBridge.new()
		t.root.add_child(bridge)
		bridge.game = game
		var completed: Array = []
		if seat > 0: double_counter(game, completed)
		else: action(game, first, trick, completed)
		await t.process_frame
		t.check(completed.is_empty() and activate(bridge, seat), "I05g3b confirms English: " + mode)
		for _frame in 5: await t.process_frame
		match mode:
			"borrowed":
				t.check(completed == [true] and first.hand.is_empty() and second.hp == 4
					and second.hand == [counter] and first.get_equipment_card("weapon") == weapon,
					"I05g-Q7 borrowed Strike is paid even when decline was submitted")
			"delayed":
				t.check(completed == [true] and first.judgment_cards == [paid] and paid.judgment_unrespondable,
					"I05g-Q8 paid delayed card carries its own flag")
				owner.philipp_english_enabled = false
				completed.clear()
				judge(game, first, completed)
				for _frame in 5: await t.process_frame
				t.check(completed == [true] and first.judgment_cards.is_empty() and second.hand == [counter],
					"I05g-Q8 delayed judgment stays unrespondable after the capability is gone")
			_:
				t.check(completed == [GameManager.NullificationOutcome.NULLIFIED]
					and first.hand.is_empty() and second.hand.is_empty()
					and game.players[3].hand.has(counter) == (mode == "second_counter"),
					"I05g-Q9 only English on the completing counter ends the chain: " + mode)
		bridge.game = null
		bridge.queue_free()
		await fixture.dispose(t, game)

func check_ai_english(t, fixture):
	for room_type in ["brawl", "hidden_enemy", "revealed_enemy"]:
		var game = fixture.fixture(t, 1)
		game.lan_enabled = false
		var owner: Player = game.players[1]
		var target: Player = game.players[0]
		owner.general_name = "菲利普·霓虹"
		owner.philipp_english_enabled = true
		owner.identity = "主公"
		target.identity = "反贼"
		target.identity_revealed = room_type == "revealed_enemy"
		if room_type != "brawl": game.game_mode = GameModes.CLASSIC
		target.hp = 1
		var dodge = CardBase.create(DODGE)
		target.hand.append(dodge)
		owner.hand.append(CardBase.create(STRIKE))
		game._dodge_override = func(): return true
		game._rescue_choice_override = func(_rescuer, _victim, _options): return -1
		# The fixture is acting as seat 1; the ordinary executor consumes the paid Strike.
		var choices = game._ai_play_candidates(game._ai_observation(owner))
		var attacks = choices.filter(func(candidate): return candidate.sub == STRIKE and candidate.target == target.seat_index)
		t.check(attacks.size() == 1, "I05g5 AI offers its legal attack: " + room_type)
		if attacks.size() == 1:
			await game._execute_ai_action(attacks[0])
		var used = room_type != "hidden_enemy"
		t.check((owner.philipp_english_round == game.turn_manager.rounds.round_id) == used
			and target.is_dead() == used
			and game._choice_prompt_stack.is_empty(), "I05g5 AI English uses only visible hostility: " + room_type)
		await fixture.dispose(t, game)

func check_equipment_exclusion(t, fixture):
	var game = fixture.fixture(t)
	var owner: Player = game.players[0]
	owner.general_name = "菲利普·霓虹"
	owner.philipp_english_enabled = true
	for sub in [CardData.CardSubType.LIANNU, CardData.CardSubType.SILVER_LION]:
		var action = game._record_card_action(owner, CardBase.create(sub))
		var result = await game._before_philipp_english(action, sub)
		t.check(result == 0 and not action.philipp_unrespondable and owner.philipp_english_round != game.turn_manager.rounds.round_id,
			"I05g-Q15 weapon and armor cannot offer or consume English")
		game._complete_card_actions([action])
	await fixture.dispose(t, game)
