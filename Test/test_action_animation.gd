extends SceneTree

var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: " + label)

func event(sequence: int, kind: String, details: Dictionary = {}) -> Dictionary:
	return {"seq": sequence, "kind": kind, "text": kind, "actor": 0, "targets": [1, 2], "details": details}

func run() -> void:
	var overlay := ActionAnimation.new()
	root.add_child(overlay)
	overlay.set_match("first")
	var shown: Array[String] = []
	overlay.unit_visible = func(id): return shown.has(id)
	overlay.offer(event(1, "use"))
	overlay.offer(event(1, "use"))
	overlay.offer(event(2, "draw"))
	overlay.offer(event(3, "targets", {"unit_targets": ["unit:1"]}))
	overlay.offer(event(4, "response"))
	overlay.offer(event(5, "damage", {"amount": 2}))
	check(overlay._pending.map(func(e): return e.seq) == [1, 4, 5],
		"Duplicate, non-animation, and observer-hidden events are excluded in order")
	for speed in [0, 1, 2]:
		overlay.skip()
		overlay.set_match("speed%d" % speed)
		overlay.speed = speed
		overlay.offer(event(1, "use"))
		overlay.offer(event(2, "targets"))
		overlay.offer(event(3, "damage", {"amount": 2}))
		var order: Array[int] = []
		for i in 3:
			overlay._process(1.0)
			order.append(overlay._active.seq)
		check(order == [1, 2, 3] and overlay.mouse_filter == Control.MOUSE_FILTER_IGNORE,
			"Playback speed preserves observable order and does not capture board input")
	shown.append("unit:1")
	overlay.offer(event(4, "damage", {"unit_targets": ["unit:1"], "amount": 1}))
	shown.clear()
	overlay._process(1.0)
	check(overlay._active.is_empty(), "Queued unit event is dropped if visibility is lost before playback")
	overlay.set_match("burst")
	for i in 30: overlay.offer(event(i + 1, "use"))
	check(overlay._pending.size() == ActionAnimation.CAPACITY and overlay._pending.back().seq == 30,
		"Long chains keep only the most recent bounded queue")
	overlay.set_enabled(false)
	overlay.offer(event(31, "damage"))
	overlay.set_enabled(true)
	overlay.offer(event(31, "damage"))
	check(overlay._pending.is_empty(), "Disabling clears playback and replayed packets stay ignored")
	overlay.set_match("second")
	overlay.offer(event(1, "use"))
	overlay._process(0.0)
	check(overlay._active.seq == 1 and overlay._caption.visible, "A new match restarts from its own sequence")
	overlay.set_match("")
	check(overlay._active.is_empty() and overlay._pending.is_empty() and not overlay._caption.visible,
		"Match exit clears the active animation and waiting queue")
	overlay.queue_free()
	await process_frame
	await native_game_actions()
	await lan_observer()
	print("RESULT: %d asserts, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func native_game_actions() -> void:
	var outcomes: Array = []
	for speed in [0, 1, 2, -1]:
		var game = load("res://Test/h02_integration_cases.gd").new().fixture(self, 3, GameModes.FREE_FOR_ALL)
		game._halt_countdown()
		game._dodge_override = func(): return false
		game._sacrifice_override = func(): return false
		var source: Player = game.players[0]
		var victim: Player = game.players[1]
		var other: Player = game.players[2]
		source.clear_hand_silent()
		victim.clear_hand_silent()
		other.clear_hand_silent()
		victim.hp = 1
		other.hp = 0
		other.mark_dead()
		source.hand.append(null)
		game.ai_pacer.speed = maxi(0, speed)
		game._action_animation.set_enabled(speed >= 0)
		var strike_count: int = game.turn_manager.strike_count_this_turn
		await game.execute_card_on_target(victim, CardData.CardSubType.STRIKE)
		var facts = game.action_history.entries.filter(func(row): return row.kind in ["use", "target", "damage", "completed"])
		outcomes.append([facts.map(func(row): return [row.kind, row.actor, row.targets]),
			source.hand_size(), victim.hp, game._game_over, game.turn_manager.strike_count_this_turn - strike_count])
		check(source.hand_size() == 0 and victim.is_dead() and game._game_over
			and facts.any(func(row): return row.kind == "damage") and game._pending_card_actions.is_empty(),
			"Native paid Strike settles and reaches victory without waiting for presentation")
		game.queue_free()
		await process_frame
	check(outcomes.all(func(outcome): return outcome == outcomes[0]),
		"All animation speeds and disabled playback preserve event order, payment, damage and victory")

func lan_observer() -> void:
	var game = load("res://Test/h02_integration_cases.gd").new().fixture(self, 3, GameModes.FREE_FOR_ALL)
	var bridge := LanGameBridge.new()
	root.add_child(bridge)
	bridge.game = game
	var dragon: Player = load("res://Test/i03_summon_cases.gd").new().seed_dragon(game, game.players[1])
	var dragon_id: String = game.unit_registry.id_for(dragon)
	var mountain: Player = game._spawn_mountain_at(game.players[2], 1, 2)
	var mountain_id: String = game.unit_registry.id_for(mountain)
	check(not bridge.snapshot(0).animation_units.has(dragon_id)
		and bridge.snapshot(1).animation_units.has(dragon_id)
		and bridge.snapshot(0).animation_units.has(mountain_id),
		"Authority preserves the fire dragon visibility and supplies public mountain anchors")
	var revealed: Array[Player] = [game.players[0]]
	game.fire_dragon_state.record_use(dragon_id, 1, revealed)
	check(bridge.snapshot(0).animation_units.has(dragon_id)
		and not bridge.snapshot(2).animation_units.has(dragon_id),
		"Only the viewer to whom the dragon is revealed gains its animation channel")
	var room = load("res://Scenes/LanRoom.tscn").instantiate()
	root.add_child(room)
	await process_frame
	var state := bridge.snapshot(0)
	state["match"] = "observer"
	state.history = {"entries": [event(100, "use"), event(101, "damage", {"amount": 2}),
		event(102, "response", {"actor_unit": "unit:hidden", "card": "闪"})]}
	room._state_changed(state)
	room._state_changed(state)
	check(room._action_animation._pending.map(func(row): return row.seq) == [100, 101],
		"LAN snapshot replay does not duplicate events or animate a unit hidden from this viewer")
	check(room._animation_nodes.has(0) and room._animation_nodes.has(1),
		"LAN presentation anchors resolve the rendered seat controls")
	check(room._animation_nodes.has(mountain_id) and room._animation_nodes.has(dragon_id),
		"LAN board registers separate mountain and visible dragon anchors")
	await process_frame
	await process_frame
	room._action_animation._process(0.0)
	check(room._animation_caption_slot.get_global_rect().encloses(room._action_animation._caption.get_global_rect()),
		"LAN cue stays in its reserved area instead of covering identities and commands")
	room._show_connection()
	check(room._action_animation._pending.is_empty() and room._action_animation._active.is_empty(),
		"Leaving a LAN match clears all playback before another lobby")
	room.queue_free()
	bridge.game = null
	bridge.queue_free()
	game.queue_free()
	await process_frame
