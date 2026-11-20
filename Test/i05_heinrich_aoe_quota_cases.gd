extends RefCounted

const SOUTH = CardData.CardSubType.BARBARIAN_INVASION
const ARROWS = CardData.CardSubType.VOLLEY_OF_ARROWS
const DUEL = CardData.CardSubType.DUEL

func run(t):
	var saved = [GameManager.selected_players, GameManager.selected_mode, GameManager.selected_general, GameManager.random_general, GameManager.random_identity]
	var fixture = load("res://Test/i05_sally_jiegui_cases.gd").new()
	for mode in ["normal", "south", "arrows", "replaced", "gift"]:
		var game = fixture.fixture(t)
		var actor: Player = game.players[1] if mode == "gift" else game.players[0]
		var target: Player = game.players[2] if mode == "gift" else game.players[4]
		if mode != "normal":
			actor.general_name = "海因里希·迷因"
			actor.heinrich_meme_enabled = true
		if mode == "gift":
			game.turn_manager.current_phase = TurnManager.Phase.START
			t.check(not game.turn_manager.begin_standalone_play(1).is_empty(), "I05f-4 actual granted PLAY frame begins")
		var third = SOUTH if mode == "south" else ARROWS
		var cards: Array[CardBase] = [CardBase.create(SOUTH), CardBase.create(ARROWS),
			CardBase.create(DUEL if mode == "replaced" else third), CardBase.create(SOUTH)]
		actor.hand.append(cards[0])
		await game.play_card(SOUTH)
		actor.hand.append(cards[1])
		await game.play_card(ARROWS)
		actor.hand.append(cards[2])
		t.check(game.turn_manager.aoe_count_this_turn == 2 and target.hp == 3, "I05f-4 original shared capacity: " + mode)
		t.check(game._can_use_attack_aoe(actor) == (mode != "normal"), "I05f-4 shared availability before a third card: " + mode)
		if mode in ["normal", "arrows"]:
			game._on_play_btn_pressed()
			var selector = game.get_node("UI").get_children().filter(func(node): return node is CardSelector).back()
			t.check(selector._card_disabled(SOUTH) == (mode == "normal") and selector._card_disabled(ARROWS) == (mode == "normal"),
				"I05f-4 play menu shares the two cards' allowance")
			selector.queue_free()
			await t.process_frame
		if mode == "replaced":
			var leo: Player = game.players[2]
			leo.general_name = "里奥·普利威尔"
			leo.prep_tokens = 1
			game._prep_replace_override = func(_owner, _actor, _target, _current, options):
				t.check(options.has(SOUTH) and options.has(ARROWS), "I05f-4 Prep sees both choices under the actual actor's quota")
				return ARROWS
			await game.execute_card_on_target(target, DUEL)
		else:
			await game.play_card(third)
		var cap = 2 if mode == "normal" else 3
		t.check(game.turn_manager.aoe_count_this_turn == cap and target.hp == 5 - cap, "I05f-4 the third use accepts either card: " + mode)
		var paid = game.deck._discard.count(cards[2])
		actor.hand.append(cards[3])
		t.check(paid == int(mode != "normal") and not game.can_declare_trick(actor, SOUTH), "I05f-4 paid at most a single extra attack trick: " + mode)
		await game.play_card(SOUTH)
		t.check(actor.hand.has(cards[3]) and game.turn_manager.aoe_count_this_turn == cap, "I05f-4 excess declaration keeps the card: " + mode)
		if mode == "gift":
			t.check(game.turn_manager.current_player_idx == 0 and game.turn_manager.can_use("aoe", -1, 0),
				"I05f-4 gifted play charges the recipient, not the current turn owner")
		if mode == "replaced":
			t.check(game.turn_manager.duel_count_this_turn == 0, "I05f-4 replacement charges the final category only")
		await fixture.dispose(t, game)
	GameManager.selected_players = saved[0]
	GameManager.selected_mode = saved[1]
	GameManager.selected_general = saved[2]
	GameManager.random_general = saved[3]
	GameManager.random_identity = saved[4]
