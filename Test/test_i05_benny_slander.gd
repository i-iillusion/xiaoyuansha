extends SceneTree

const PHYSICAL = EffectChain.DamageType.PHYSICAL
var checks := 0
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok: failures += 1
	print(("PASS: " if ok else "FAIL: ") + description)

func run():
	var fixture = load("res://Test/i05_sally_jiegui_cases.gd").new()
	var game = fixture.fixture(self, 1)
	var benny: Player = game.players[0]
	var target: Player = game.players[1]
	var protector: Player = game.players[2]
	var linked: Player = game.players[3]
	var nathaniel: Player = game.players[4]
	benny.general_name = "本尼·康绸尔"
	benny.capture_game_start_state()
	target.hp = 9
	await game._deal_damage_result(benny, target, 1, PHYSICAL)
	check(benny.benny_damage_count(target) == 0, "I05m private capability is off in normal openings")
	benny.benny_slander_enabled = true
	target.hp = 9
	benny.wine_stacks = 1
	benny.hand.assign([null])
	await game._resolve_borrowed_strike(benny, [target], CardData.CardSubType.STRIKE, func(): return true)
	check(target.hp == 7 and benny.benny_damage_count(target) == 1 and not benny.consume_benny_slander(target),
		"BN-Q1 one paid Wine Strike causes two damage but records only one event")
	await game._deal_damage_result(benny, target, 1, PHYSICAL)
	check(benny.benny_damage_count(target) == 2, "BN-Q1 second committed damage reaches the threshold")
	for repeat in 2:
		await game._deal_damage_result(benny, target, 1, PHYSICAL)
		check(benny.benny_damage_count(target) == 2, "BN-Q4 further damage preserves unspent eligibility")
	check(benny.consume_benny_slander(target) and not benny.consume_benny_slander(target),
		"BN-Q4 a confirmed use consumes the threshold exactly once")
	await game._deal_damage_result(benny, target, 1, PHYSICAL)
	check(benny.benny_damage_count(target) == 1, "BN-Q4 next damage starts a fresh pair")
	protector.hand.assign([null])
	game._sacrifice_actor_override = func(p, _t, _n): return p == protector
	await game._deal_damage_result(benny, target, 1, PHYSICAL)
	check(benny.benny_damage_count(target) == 1 and benny.benny_damage_count(protector) == 1,
		"I05m transferred damage counts only for the body that actually received it")
	game._sacrifice_actor_override = func(_p, _t, _n): return false
	target.chained = true
	linked.chained = true
	await game._deal_damage_result(benny, target, 1, EffectChain.DamageType.FIRE)
	check(benny.benny_damage_count(target) == 2 and benny.benny_damage_count(linked) == 1,
		"I05m elemental propagation records separate real damage to the two bodies")
	await game._deal_damage_result(null, linked, 1, PHYSICAL)
	check(benny.benny_damage_count(linked) == 1, "I05m source-less damage cannot advance Benny's count")
	nathaniel.general_name = "纳撒尼尔·艾尔可霍"
	nathaniel.nathaniel_enabled = true
	await game._deal_damage_result(benny, nathaniel, 1, PHYSICAL)
	check(nathaniel.hp == 4 and benny.benny_damage_count(nathaniel) == 0,
		"I05m Meat Forest HP loss does not count as damage")
	benny.restore_game_start_state()
	check(benny.benny_damage_count(target) == 0 and benny.benny_damage_count(linked) == 0 and benny.has_benny_slander(),
		"I05m Sage resets Benny's ledger without changing his configured capability")
	await fixture.dispose(self, game)
	await check_skill_loss(fixture)
	await check_max_hp_choice(fixture)
	print("RESULT: %d asserts, %d failures" % [checks, failures])
	quit(int(failures > 0))

func check_skill_loss(fixture):
	var game = fixture.fixture(self, 2)
	var stephen: Player = game.players[1]
	var anchor: Player = game.players[2]
	stephen.general_name = "史蒂芬·彼特先斯"
	stephen.awoken = true
	stephen.awake_choice = 1
	stephen.awaken_effects_applied = true
	var immunity = GameManager.STEPHEN_AWAKENED_IMMUNITIES[1]
	check(game._benny_supported_skill_losses(stephen) == ["装逼", immunity] and not game._apply_benny_skill_loss(stephen, "觉醒"),
		"BN-Q5 targets may select learned immunity or Showing Off but never Awakening itself")
	check(game._awake_blocks(stephen, 1) and game._apply_benny_skill_loss(stephen, immunity)
		and not game._awake_blocks(stephen, 1) and game._skill_active_for_turn(stephen, "装逼")
		and stephen.awoken and stephen.awake_choice == 1,
		"BN-Q5 loss disables only the learned immunity")
	game._expire_benny_skill_losses(anchor)
	check(not game._awake_blocks(stephen, 1), "BN-Q6 the original turn start cannot release a new loss")
	game.turn_manager.turn_id += 1
	game._expire_benny_skill_losses(game.players[3])
	check(not game._awake_blocks(stephen, 1), "BN-Q6 another actor's turn does not release the loss")
	game.turn_manager.turn_id += 1
	game._expire_benny_skill_losses(anchor)
	check(game._awake_blocks(stephen, 1), "BN-Q6 the original actor's next normal start restores the same immunity")

	anchor.general_name = "桑尼·泰姆"
	check(game._apply_benny_skill_loss(stephen, "装逼") and not game._skill_active_for_turn(stephen, "装逼")
		and game._awake_blocks(stephen, 1), "BN-Q5 temporarily losing Showing Off leaves the learned immunity intact")
	var ledger = game.turn_manager.rounds
	check(ledger.relocate_before(anchor.seat_index, game.players[0].seat_index),
		"BN-Q6 Sunny changes spatial position after the loss was applied")
	game.turn_manager.turn_id += 1
	game._expire_benny_skill_losses(anchor)
	check(not game._skill_active_for_turn(stephen, "装逼"), "BN-Q6 Sunny's own start in the new position does not restore the skill")
	game.turn_manager.turn_id += 1
	game._expire_benny_skill_losses(stephen)
	check(game._skill_active_for_turn(stephen, "装逼"), "BN-Q6 the actor at Sunny's original position restores the skill")
	await fixture.dispose(self, game)

func check_max_hp_choice(fixture):
	var game = fixture.fixture(self)
	var benny: Player = game.players[0]
	var target: Player = game.players[1]
	benny.general_name = "本尼·康绸尔"
	benny.benny_slander_enabled = true
	target.max_hp = 4
	target.hp = 6
	await game._deal_damage_result(benny, target, 1, PHYSICAL)
	check(not game._commit_benny_slander_choice(benny, target, "") and target.max_hp == 4,
		"BN-Q1 an early penalty cannot spend an unearned use")
	await game._deal_damage_result(benny, target, 1, PHYSICAL)
	check(target.hp == 4 and game._commit_benny_slander_choice(benny, target, "") \
		and target.hp == 3 and target.max_hp == 3 and benny.benny_damage_count(target) == 0,
		"BN-Q7 confirmed max HP loss reduces 4/4 to 3/3 and consumes the earned use")
	await fixture.dispose(self, game)
