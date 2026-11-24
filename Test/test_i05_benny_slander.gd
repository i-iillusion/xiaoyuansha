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
	print("RESULT: %d asserts, %d failures" % [checks, failures])
	quit(int(failures > 0))
