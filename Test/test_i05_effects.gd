extends SceneTree
var checks:=0
var failures:=0
func _initialize(): run.call_deferred()
func check(ok:bool,message:String):
	checks+=1
	if not ok: failures+=1
	print(("PASS: " if ok else "FAIL: ")+message)
func run():
	await load("res://Test/i05_simba_lord_cases.gd").new().run(self)
	await load("res://Test/i05_peter_card_cases.gd").new().run(self)
	await load("res://Test/i05_peter_skill_cases.gd").new().run(self)
	await load("res://Test/i05_peter_counter_cases.gd").new().run(self)
	await load("res://Test/i05_public_opening_cases.gd").new().run(self)
	await load("res://Test/i05_david_farming_cases.gd").new().run(self)
	await load("res://Test/i05_david_upgrade_cases.gd").new().run(self)
	await load("res://Test/i05_david_nullification_cases.gd").new().run(self)
	await load("res://Test/i05_david_peach_cases.gd").new().run(self)
	await load("res://Test/i05_heinrich_gay_cases.gd").new().run(self)
	await load("res://Test/i05_heinrich_strike_cases.gd").new().run(self)
	load("res://Test/i05_heinrich_meme_counter_cases.gd").new().run(self)
	await load("res://Test/i05_heinrich_meme_effect_cases.gd").new().run(self)
	await load("res://Test/i05_heinrich_aoe_quota_cases.gd").new().run(self)
	await load("res://Test/i05_heinrich_public_opening_cases.gd").new().run(self)
	print("RESULT: %d asserts, %d failures"%[checks,failures])
	quit(1 if failures else 0)
