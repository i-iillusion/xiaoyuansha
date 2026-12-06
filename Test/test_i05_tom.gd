extends SceneTree

var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: " + message)

func control(bridge: LanGameBridge, seat: int, text: String) -> Dictionary:
	for button in bridge.snapshot(seat).controls:
		if button.text == text:
			return button
	return {}

func click(bridge: LanGameBridge, seat: int, text: String) -> bool:
	var button := control(bridge, seat, text)
	return not button.is_empty() and bridge.submit(seat, button.id)

func run() -> void:
	var game = load("res://Test/h02_integration_cases.gd").new().fixture(self, 5, GameModes.FREE_FOR_ALL)
	var tom: Player = game.players[0]
	var attacker: Player = game.players[1]
	var steve: Player = game.players[2]
	tom.general_name = Player.TOM_GENERAL
	tom.capture_game_start_state()
	check(tom.has_tom_fanpeng() and tom.has_tom_dual_citizen() and not tom.has_tom_pengyu(), "Tom starts with front skills")
	game._flip_character(tom)
	check(tom.has_tom_pengyu() and not tom.has_tom_fanpeng()
		and game._benny_supported_skill_losses(tom) == [Player.TOM_PENGYU], "External flip switches face and Slander menu")
	game.turn_manager.current_phase = TurnManager.Phase.START
	await game._do_start(tom.seat_index)
	check(tom.facedown and not game.turn_manager.skip_full_turn
		and game.turn_manager.current_phase == TurnManager.Phase.PLAY, "Tom completes his START normally on the back face")
	tom.restore_game_start_state()
	check(not tom.facedown and tom.has_tom_fanpeng(), "General reset restores the front face")

	game.lan_enabled = true
	var bridge := LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	steve.general_name = "史蒂夫·UB"
	steve.steve_learning_enabled = true
	game._hand_discard_override = func(snapshot, count, _mandatory): return snapshot.defaults(count)
	tom.hand.assign([CardBase.create(CardData.CardSubType.DODGE)])
	attacker.clear_hand_silent()
	var finished: Array[bool] = []
	var resolve_weapon = func():
		finished.append(await game._resolve_chixiong(attacker, tom))
	resolve_weapon.call()
	await process_frame
	var confirm := control(bridge, tom.seat_index, "确认所选项")
	check(not confirm.is_empty() and not bridge.submit(attacker.seat_index, confirm.get("id", "")),
		"Only Tom can submit the multi-choice window")
	check(click(bridge, tom.seat_index, "令 %s 摸一张牌" % attacker.player_name)
		and click(bridge, tom.seat_index, "弃置一张手牌")
		and click(bridge, tom.seat_index, "确认所选项"), "Both items can be selected in either order")
	await process_frame
	check(finished == [true] and tom.hand_size() == 0 and attacker.hand_size() == 1
		and steve.steve_learned_skill == Player.TOM_DUAL_CITIZEN, "Confirmed discard and draw resolve and Steve learns")
	finished.clear()
	resolve_weapon.call()
	await process_frame
	var discard := control(bridge, tom.seat_index, "弃置一张手牌")
	check(discard.get("disabled", false) and click(bridge, tom.seat_index, "确认所选项"),
		"Invalid discard is disabled and zero items can be confirmed")
	await process_frame
	check(finished == [true] and attacker.hand_size() == 1, "Empty-handed Tom can deny the draw")

	attacker.general_name = "本尼·康绸尔"
	attacker.benny_slander_enabled = true
	attacker.note_benny_damage_to(tom)
	attacker.note_benny_damage_to(tom)
	var old_max := tom.max_hp
	var slander: Array[int] = []
	var resolve_slander = func():
		slander.append(await game._settle_benny_slander_target(attacker, tom, func(): return true))
	resolve_slander.call()
	await process_frame
	check(click(bridge, tom.seat_index, "失去1点体力上限")
		and click(bridge, tom.seat_index, "暂失一个技能：我是朱凡芃")
		and click(bridge, tom.seat_index, "确认所选项"), "Both Slander choices can be selected")
	await process_frame
	check(slander == [1] and tom.max_hp == old_max - 1
		and game._benny_has_skill_loss(tom, Player.TOM_FANPENG)
		and attacker.benny_damage_count(tom) == 0, "Both Slander effects settle and consume a single trigger")
	attacker.note_benny_damage_to(tom)
	attacker.note_benny_damage_to(tom)
	slander.clear()
	resolve_slander.call()
	await process_frame
	game._countdown_on_timeout.call()
	await process_frame
	check(slander == [1] and tom.max_hp == old_max - 1 and attacker.benny_damage_count(tom) == 0,
		"Slander timeout selects zero and still consumes the trigger")

	steve.steve_native_nathaniel_form = 1
	steve.max_hp = 3
	steve.hp = 3
	steve.steve_learned_skill = Player.TOM_DUAL_CITIZEN
	var yingzi: Array[int] = []
	var resolve_yingzi = func():
		yingzi.append(await game._resolve_yingzi_start(steve, func(): return true))
	var steve_max := steve.max_hp
	resolve_yingzi.call()
	await process_frame
	check(click(bridge, steve.seat_index, "多摸一张牌")
		and click(bridge, steve.seat_index, "增加一点体力上限")
		and click(bridge, steve.seat_index, "确认所选项"), "Steve can choose both Yingzi rewards")
	await process_frame
	check(yingzi == [0] and steve.nathaniel_extra_draw and steve.max_hp == steve_max + 1,
		"Both Yingzi rewards are retained")
	game._flip_character(tom)
	var hp_before_control := tom.max_hp
	check(await game._perform_tom_pengyu(tom, attacker) == 1
		and tom.max_hp == hp_before_control - 1 and not tom.facedown
		and game._tom_pengyu_controls.size() == 1, "Pengyu pays the ceiling cost, flips and registers one control")
	if game._tom_pengyu_controls.size() == 1:
		var mark: Dictionary = game._tom_pengyu_controls[0]
		check(mark.targets == [attacker] and mark.anchor == tom and game._tom_pengyu_active(mark),
			"Pengyu remains active after moving to the front face")
		tom.philipp_sealed = true
		check(not game._tom_pengyu_active(mark), "Sealing pauses a committed control")
		tom.philipp_sealed = false
		game._expire_tom_pengyu_at_start(tom)
		check(game._tom_pengyu_controls.size() == 1, "A control does not expire on its creation turn")
		game.turn_manager.turn_id += 1
		game._expire_tom_pengyu_at_start(attacker)
		check(game._tom_pengyu_controls.size() == 1, "Another player's START does not expire Pengyu")
		game._expire_tom_pengyu_at_start(tom)
		check(game._tom_pengyu_controls.is_empty(), "The creator's next START expires Pengyu")

	bridge.game = null
	bridge.queue_free()
	game.queue_free()
	await process_frame
	print("RESULT: %d asserts, %d failures" % [checks, failures])
	quit(1 if failures else 0)
