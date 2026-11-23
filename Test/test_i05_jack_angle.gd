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
	var game = fixture.fixture(self)
	var jack: Player = game.players[0]
	var first: Player = game.players[1]
	var second: Player = game.players[2]
	jack.general_name = "杰克·安格"
	check(not jack.has_jack_angle_skills() and not LanSession.GENERALS.has(jack.general_name),
		"I05j capability remains private")
	jack.jack_angle_enabled = true
	jack.max_hp = 4
	jack.hp = 4
	jack.capture_game_start_state()

	await game._deal_damage_result(first, jack, 1, PHYSICAL)
	check(jack.hp == 3 and jack.jack_revenge_source_id == first.get_instance_id(),
		"I05j committed damage records its source")
	await game._deal_damage_result(null, jack, 1, EffectChain.DamageType.FIRE)
	check(jack.hp == 2 and jack.jack_revenge_source_id == first.get_instance_id(),
		"I05j-Q2 source-less fire damage preserves Revenge")
	var prevented = DamageRecord.new(second, jack, null, 0)
	check(not prevented.commit() and jack.jack_revenge_source_id == first.get_instance_id(),
		"I05j uncommitted damage cannot change the recorded source")

	var converted = DamageRecord.new(second, jack, null, 1)
	converted.converted_to_hp_loss = true
	check(converted.commit() and jack.hp == 1 and jack.jack_revenge_source_id == first.get_instance_id(),
		"I05j converted HP loss cannot change the recorded source")
	jack.heal(2)
	await game._deal_damage_result(second, jack, 1, PHYSICAL)
	check(jack.hp == 2 and jack.jack_revenge_source_id == second.get_instance_id(),
		"I05j a different valid attacker becomes the latest source")
	jack.jack_prestige = 4
	jack.restore_game_start_state()
	check(jack.hp == 4 and jack.jack_prestige == 0 and jack.jack_revenge_source_id == 0
		and jack.has_jack_angle_skills(), "I05j Sage clears the general's resources and source")
	await fixture.dispose(self, game)
	print("RESULT: %d asserts, %d failures" % [checks, failures])
	quit(1 if failures else 0)
