class_name LanGameBridge
extends Node

# Server-only adapter. Actual rule windows remain the source of available input.
# Wire messages contain values and opaque action IDs, never Nodes or Callables.
var game: GameManager
var viewport: SubViewport
var winner := ""
var _epoch := 0
var _last_shape: Array = []
var _commands: Dictionary = {}
var _controls: Array = []
var _labels: Array = []
# Server rule capability. Historical name retained for explicit integration fixtures.
# Public Jim/Peter capabilities follow their complete opening acceptance gates.
var _enable_mountain_rules_for_tests := true
var _enable_peter_rules_for_tests := true

func start(roster: Array[Dictionary], mode: String, pace: int = -1) -> bool:
	if game != null or not GameModes.initializable(mode, roster.size()): return false
	viewport = SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(viewport)
	game = preload("res://Scenes/Game.tscn").instantiate()
	game.auto_start = false
	game._mountain_rules_enabled = _enable_mountain_rules_for_tests
	game._peter_rules_enabled = _enable_peter_rules_for_tests
	var configured = AiActionPacer.preferred_speed if pace == -1 else pace
	game.ai_pacer.speed = configured if AiActionPacer.valid_speed(configured) else AiActionPacer.Speed.STANDARD
	game.lan_enabled = true
	game.lan_roster = roster.duplicate(true)
	var old_count = GameManager.selected_players
	var old_mode = GameManager.selected_mode
	GameManager.selected_players = roster.size()
	GameManager.selected_mode = mode
	viewport.add_child(game)
	GameManager.selected_players = old_count
	GameManager.selected_mode = old_mode
	game.game_over.connect(func(result): winner = result)
	game.start_game()
	return game.players.size() == roster.size()

func _is_lan_bot_seat(seat: int) -> bool:
	return game != null and game.lan_enabled and bool(game._lan_bot_seats.get(seat, false))

func _is_lan_bot_player(p: Player) -> bool:
	if game == null or not game.lan_enabled or p == null:
		return false
	var ctrl := ActorIdentity.controller(game.players, game.unit_registry, p)
	return ctrl != null and _is_lan_bot_seat(ctrl.seat_index)

func input_owner() -> int:
	if game == null or game._game_over: return -1
	if not game._choice_prompt_stack.is_empty():
		var s := int(game._choice_prompt_stack.back().seat)
		return s if s >= 0 and s < game.players.size() and not _is_lan_bot_seat(s) else -1
	if game._input_seat < 0 or game._input_seat >= game.players.size():
		return -1
	return game._input_seat if not _is_lan_bot_seat(game._input_seat) else -1

func _root() -> Node:
	if not game._choice_prompt_stack.is_empty():
		return game._choice_prompt_stack.back().overlay
	for child in game.get_node("UI").get_children():
		if child is CardSelector and child.visible and not child.is_queued_for_deletion(): return child
	if game._detail_popup_root.visible:
		for child in game._detail_popup_root.get_children():
			if not child.is_queued_for_deletion(): return child
	return null

func _walk(node: Node, buttons: Array, labels: Array) -> void:
	if node.is_queued_for_deletion(): return
	if node is Control and not node.is_visible_in_tree(): return
	if node is BaseButton:
		buttons.append(node)
	elif node is Label and not node.text.is_empty():
		labels.append(node.text)
	for child in node.get_children(): _walk(child, buttons, labels)

func _targeting() -> bool:
	return game._is_spy_targeting or game._is_paipian_targeting or game._is_targeting or game._is_multi_targeting or game._is_iron_chain_targeting \
		or game._is_zhuangbi_targeting or game._is_campus_targeting or game._is_gay_targeting \
		or game._is_shensu_targeting or game._is_lanzhonghou_targeting or game._is_meiyong_targeting \
		or game._is_sage_targeting

func acting_unit() -> String:
	var frame = game.turn_manager._standalone_play_frame
	var key = frame.actor if not frame.is_empty() else game.turn_manager.get_play_actor_key()
	return key if typeof(key) == TYPE_STRING and ActorIdentity.resolve_live(game.players, game.unit_registry, key) != null else ""

func _declaration_target_allowed(target: Player) -> bool:
	if game._selecting_strike_targets(): return game._get_strike_targets(game._play_actor()).has(target)
	if game._is_mountain_body(target): return false
	if game._is_spy_targeting:
		return game._spy_target_valid(game._play_actor(),target)
	if game._is_paipian_targeting:
		return game._paipian_target_valid(game._play_actor(), target)
	if game._is_gay_targeting:
		return game._gay_target_valid(game._play_actor(), target)
	if game._is_meiyong_targeting:
		return game._meiyong_target_valid(game.players[game.turn_manager.current_player_idx], target, 1)
	if game._is_lanzhonghou_targeting:
		return game._equipment_swap_target_valid(game._play_actor(), target)
	if game._is_zhuangbi_targeting or game._is_campus_targeting:
		return game._paid_skill_target_allowed(game._play_actor(), target) and target.hand_size() > 0
	if game._is_iron_chain_targeting:
		return game.get_trick_targets(game._play_actor(),CardData.CardSubType.IRON_CHAIN).has(target)
	if game._is_targeting and game._targeting_card_sub in GameManager.TARGET_TRICKS:
		return game.get_trick_targets(game._play_actor(),game._targeting_card_sub).has(target)
	return true # Inspection and other skill/response modes keep their own rules.

func _unit_targets() -> Array[Player]:
	var result: Array[Player] = []
	for unit in game.unit_registry.active_units():
		if game._is_mountain_body(unit):
			if game._selecting_strike_targets() and _declaration_target_allowed(unit): result.append(unit)
		elif not _targeting() or game._can_target_body(game._play_actor(), unit): result.append(unit)
	return result

func _refresh_commands() -> void:
	var buttons: Array = []
	var labels: Array = []
	var root = _root()
	if root != null:
		_walk(root, buttons, labels)
	else:
		for button in [game._play_btn, game._end_play_btn, game._egg_heal_btn, game._summon_dragon_btn, game._roar_btn, game._basketball_strike_btn, game._cancel_target_btn, game._confirm_target_btn]:
			if is_instance_valid(button) and button.is_visible_in_tree(): buttons.append(button)
	# Timing text deliberately excluded: a ticking clock must not expire a click.
	var shape: Array = [input_owner(), game.turn_manager.get_context_revision(),
		root.get_instance_id() if root != null else 0, _targeting(), game._game_over]
	if not game._choice_prompt_stack.is_empty():
		shape.append(game._choice_prompt_stack.back().answer.input_revision)
	var selector_busy = root is CardSelector and root._confirm_pending
	shape.append(selector_busy)
	shape.append(acting_unit())
	shape.append(game.terrain_markers())
	shape.append(_unit_targets().map(func(unit): return game.unit_registry.id_for(unit)))
	for button in buttons:
		shape.append([button.get_instance_id(), button.text, button.disabled, button.button_pressed])
	shape.append(labels)
	shape.append(UnitObservation.capture(game.unit_registry, game.players[input_owner()] if input_owner() >= 0 else null))
	for p in game.players:
		shape.append([p.hp, p.hand_size(), p.kneeling, p.kneel_used, p.is_dead(), p.farm_empty_fields, p.farm_good_fields, p.wrestle_round, p.spy_used, p.identity, p.identity_revealed, p.total_good_deed_marks(), p.tuanfei_extra_draws, game._can_release_kneel(p), game._kneel_conditions_met(p)])
		shape.append([p.gender, PlayerObservation.sally_status(p), p.philipp_han_marks, p.philipp_han_pending_marks, p.philipp_sealed, p.basketball_marks, p.steve_basketball_marks, p.reflected_basketball_marks, p.has_playing_basketball_status(), p.tony_match_round])
		shape.append([p.max_hp, PlayerObservation.nathaniel_status(p), p.wine_attack_bonus(), p.christine_yourong_turn, p.christine_ei_used_turn, p.active_ei_disabled_skills(), p.sunny_time_phase_dive_mode, p.sunny_time_phase_dive_turn, p.tim_equip_nullified, p.tim_borrowed_yourong_turn, p.pending_buqu_amount(), p.steve_learned_skill, int(p.steve_yingzi_version), p.steve_native_nathaniel_form, p.steve_kneel_relearn_window, p.steve_review_round, p.jack_prestige, p.prep_tokens, p.fire_dragon_eggs, p.has_active_jack_bird_sqrt2(), p.mount_enchant_summary(), PlayerObservation.henry_status(p)])
	var owner = input_owner()
	var philipp_actions: Array[String] = []
	var tony_actions: Array[String] = []
	var jack_bird_actions: Array[String] = []
	var henry_actions: Array[String] = []
	var tom_can_pengyu := false
	var tim_can_penalty := false
	var benny_can_place := false
	var benny_can_speak := false
	if owner >= 0 and root == null and not _targeting():
		var actor: Player = game.players[owner]
		if game._can_use_play_skill(actor) and not game._play_skill_execution_busy():
			tom_can_pengyu = game._can_use_tom_pengyu(actor)
			benny_can_place = not game._benny_follower_candidates(actor).is_empty()
			benny_can_speak = not game._benny_speech_candidates(actor).is_empty()
			if actor.has_tim_penalty():
				tim_can_penalty = game._can_use_tim_penalty(actor)
			if actor.has_philipp_han() and game._skill_active_for_turn(actor, "下番") and (actor.hand_size() > 0 or actor.philipp_han_marks > 0):
				philipp_actions.append("下番")
			if actor.has_philipp_lantern() and game._skill_active_for_turn(actor, "九莲宝灯") and not game._philipp_lantern_targets(actor).is_empty():
				philipp_actions.append("九莲宝灯")
			if game._has_basketball_gift_skill(actor) and game._skill_active_for_turn(actor, "篮球") and (actor.hand_size() > 0 or (game._basketball_marks_from(actor, actor) > 0 and not game._tony_give_targets(actor).is_empty())):
				tony_actions.append("篮球")
			if actor.has_tony_match() and game._can_use_basketball_match(actor):
				tony_actions.append("篮球比赛")
			if actor.has_jack_bird_calc() and game._can_use_jack_bird_calc(actor):
				jack_bird_actions.append("数学计算")
			if actor.has_jack_bird_blood() and game._can_use_jack_bird_blood(actor):
				jack_bird_actions.append("血之计算")
			if game._can_use_henry_haoqing(actor):
				henry_actions.append("沙场豪情")
			if game._can_use_henry_youbei(actor):
				henry_actions.append("有备而来")
			if game._can_use_henry_qiangshou(actor):
				henry_actions.append("强首裂颅")
	shape.append(philipp_actions)
	shape.append(tony_actions)
	shape.append(jack_bird_actions)
	shape.append(henry_actions)
	shape.append(tom_can_pengyu)
	shape.append(tim_can_penalty)
	shape.append(benny_can_place)
	shape.append(benny_can_speak)
	var gang_seats: Array[int] = []
	var benny_tom_orders: Array[int] = []
	var benny_dodge_orders: Array[int] = []
	var benny_strike_orders: Array[int] = []
	var lucas_interjects: Array[int] = []
	var has_followers = not game._benny_followers.is_empty()
	for p in game.players:
		if _is_lan_bot_player(p): continue
		if p.has_jack_gang() and game._can_start_jack_gang(p): gang_seats.append(p.seat_index)
		if game._can_open_lucas_play_interject(p): lucas_interjects.append(p.seat_index)
		if has_followers:
			if game._benny_tom_response_target(p) != null: benny_tom_orders.append(p.seat_index)
			if game._benny_dodge_order_target(p) != null: benny_dodge_orders.append(p.seat_index)
			if game._can_open_benny_strike_order(p): benny_strike_orders.append(p.seat_index)
	shape.append(gang_seats)
	shape.append(benny_tom_orders)
	shape.append(benny_dodge_orders)
	shape.append(benny_strike_orders)
	shape.append(lucas_interjects)
	if shape == _last_shape: return
	_last_shape = shape
	_epoch += 1
	_commands.clear()
	_controls.clear()
	_labels = labels
	if game._game_over: return
	if owner >= 0:
		for button in buttons:
			var token = _add_command(owner, "button", weakref(button))
			_controls.append({"id": token, "text": button.text, "disabled": button.disabled or selector_busy,
				"toggle": button.toggle_mode, "pressed": button.button_pressed, "hint": button.tooltip_text})
		for skill in philipp_actions:
			var token = _add_command(owner, "philipp_skill", skill)
			_controls.append({"id": token, "text": skill, "disabled": false, "toggle": false, "pressed": false, "hint": ""})
		for skill in tony_actions:
			var token = _add_command(owner, "tony_skill", skill)
			_controls.append({"id": token, "text": skill, "disabled": false, "toggle": false, "pressed": false, "hint": ""})
		for skill in jack_bird_actions:
			var token = _add_command(owner, "jack_bird_skill", skill)
			_controls.append({"id": token, "text": skill, "disabled": false, "toggle": false, "pressed": false, "hint": ""})
		for skill in henry_actions:
			var token = _add_command(owner, "henry_skill", skill)
			_controls.append({"id": token, "text": skill, "disabled": false, "toggle": false, "pressed": false, "hint": ""})
		if tom_can_pengyu:
			var token = _add_command(owner, "tom_pengyu", Player.TOM_PENGYU)
			_controls.append({"id": token, "text": Player.TOM_PENGYU, "disabled": false, "toggle": false, "pressed": false, "hint": ""})
		if tim_can_penalty:
			var token = _add_command(owner, "tim_penalty", "惩罚游戏")
			_controls.append({"id": token, "text": "惩罚游戏", "disabled": false, "toggle": false, "pressed": false, "hint": ""})
		if benny_can_speak:
			var token = _add_command(owner, "benny_speech", "科学演讲")
			_controls.append({"id": token, "text": "科学演讲", "disabled": false, "toggle": false, "pressed": false, "hint": ""})
		if benny_can_place:
			var token = _add_command(owner, "benny_follower", "信徒")
			_controls.append({"id": token, "text": "施加信徒", "disabled": false, "toggle": false, "pressed": false, "hint": ""})
		if root == null or game._is_meiyong_targeting:
			for p in game.players:
				if _declaration_target_allowed(p): _add_command(owner, "target", p.seat_index)
			for unit in _unit_targets():
				if _declaration_target_allowed(unit): _add_command(owner, "target", game.unit_registry.id_for(unit))
	# Out-of-turn 下跪 is not an AI decision. It gets a separate, owner-only input.
	for p in game.players:
		if _is_lan_bot_player(p): continue
		if p.is_alive() and (game._can_release_kneel(p) or game._kneel_conditions_met(p)):
			_add_command(p.seat_index, "kneel", p.seat_index)
	for seat in gang_seats:
		_add_command(seat, "jack_gang", seat)
	for seat in benny_tom_orders:
		_add_command(seat, "benny_tom", seat)
	for seat in benny_dodge_orders:
		_add_command(seat, "benny_dodge", seat)
	for seat in benny_strike_orders:
		_add_command(seat, "benny_strike", seat)
	for seat in lucas_interjects:
		_add_command(seat, "lucas_interject", seat)

func _add_command(seat: int, kind: String, value: Variant) -> String:
	var token = "%d:%d" % [_epoch, _commands.size()]
	_commands[token] = {"seat": seat, "kind": kind, "value": value}
	return token

func snapshot(seat: int, after_log: int = 0) -> Dictionary:
	_refresh_commands()
	var p: Player = game.players[seat]
	var state = PlayerObservation.capture(game.players, p, game.turn_manager.current_phase,
		game.turn_manager.get_context_revision())
	state["shared_hands"] = game.observed_shared_hands(p)
	var cur_owner := input_owner()
	var turn_seat := game.turn_manager.get_play_actor_idx()
	var bot_acting := cur_owner < 0 and not game._lan_bot_seats.is_empty() and bool(game._lan_bot_seats.get(turn_seat, false))
	state["owner"] = cur_owner
	state["turn"] = turn_seat
	state["acting_unit"] = acting_unit()
	state["winner"] = winner
	state["ended"] = game._game_over
	state["targeting"] = _targeting()
	state["has_bots"] = not game._lan_bot_seats.is_empty()
	state["controls"] = _controls.duplicate(true) if seat == cur_owner else []
	state["labels"] = _labels.duplicate() if seat == cur_owner else []
	state["status"] = game._debug_label.text if seat == cur_owner else ("等待机器人操作" if bot_acting else "等待其他玩家操作")
	state["clock"] = game._countdown_label.text
	state["notice"] = game._log_label.text if seat == input_owner() else ""
	state["history"] = game.action_history.packet(after_log)
	state["pace"] = game.ai_pacer.speed
	state["mode"] = game.game_mode
	state["count"] = game.players.size()
	state["space"] = game.spatial_players().map(func(player): return player.seat_index)
	state["terrain_space"] = game.terrain_markers()
	state["round"] = game.turn_manager.rounds.round_id if game.turn_manager.rounds != null else 0
	state["units"] = game.observed_units(p)
	state["animation_units"] = state.units.filter(func(unit):
		return game._animation_unit_visible(unit.id, p)).map(func(unit): return unit.id)
	state["targets"] = {}
	state["kneel"] = ""
	state["gang"] = ""
	state["benny_tom"] = ""
	state["benny_dodge"] = ""
	state["benny_strike"] = ""
	state["lucas_interject"] = ""
	if not game._henry_secret_strikes.is_empty() and not game._game_over:
		state["controls"] = game.henry_secret_controls(seat)
		state["labels"] = []
		state["owner"] = -1
		state["targeting"] = false
		state["clock"] = ""
		state["notice"] = ""
		state["status"] = "【强首裂颅】请选择是否出杀" if not state.controls.is_empty() else "【强首裂颅】等待结算"
	else:
		for token in _commands:
			var command: Dictionary = _commands[token]
			if command.seat != seat: continue
			if command.kind == "target": state.targets[str(command.value)] = token
			if command.kind == "kneel": state.kneel = token
			if command.kind == "jack_gang": state.gang = token
			if command.kind == "benny_tom": state.benny_tom = token
			if command.kind == "benny_dodge": state.benny_dodge = token
			if command.kind == "benny_strike": state.benny_strike = token
			if command.kind == "lucas_interject": state.lucas_interject = token
	for row in state.players:
		var subject: Player = game.players[row.seat]
		row["name"] = subject.player_name
		row["bot"] = bool(game._lan_bot_seats.get(row.seat, false))
		row["kneeling"] = subject.kneeling
		row["prep"] = subject.prep_tokens
		row["wine"] = subject.wine_attack_bonus()
		row["eggs"] = subject.fire_dragon_eggs
		row["empty_fields"] = subject.farm_empty_fields
		row["good_fields"] = subject.farm_good_fields
		var follower_owner = game.benny_follower_owner_seat(subject)
		if follower_owner >= 0: row["benny_follower_owner"] = follower_owner
	return state

func submit(seat: int, token: String) -> bool:
	if game == null or game._game_over: return false
	if not game._henry_secret_strikes.is_empty():
		return game.submit_henry_secret_strike(seat, token)
	var current_root = _root()
	if current_root is CardSelector and current_root._confirm_pending: return false
	_refresh_commands() # Revalidate against the live window, not the last sent view.
	if not _commands.has(token): return false
	var command: Dictionary = _commands[token]
	if int(command.seat) != seat: return false
	if command.kind not in ["kneel", "jack_gang", "benny_dodge", "benny_tom", "benny_strike", "lucas_interject"] and seat != input_owner(): return false
	# Consume the whole view before invoking callbacks (including synchronous ones).
	_commands.clear()
	_last_shape.clear()
	game._set_input_player(game.players[seat])
	match command.kind:
		"button":
			var button = command.value.get_ref()
			if button == null or button.is_queued_for_deletion() or button.disabled or not button.is_visible_in_tree(): return false
			if button.toggle_mode: button.button_pressed = not button.button_pressed
			button.pressed.emit()
		"target":
			var target: Player
			if typeof(command.value) == TYPE_INT:
				if command.value < 0 or command.value >= game.players.size(): return false
				target = game.players[command.value]
			elif typeof(command.value) == TYPE_STRING:
				target = TargetIdentity.resolve_live(game.players, game.unit_registry, command.value)
				if target == null: return false
			else: return false
			if not _declaration_target_allowed(target): return false
			var panel = Control.new()
			panel.set_meta("player", target)
			var event = InputEventMouseButton.new()
			event.pressed = true
			event.button_index = MOUSE_BUTTON_LEFT
			game._on_player_panel_click(event, panel)
			panel.free()
		"philipp_skill", "tony_skill", "jack_bird_skill", "henry_skill", "tim_penalty", "benny_follower", "benny_speech", "tom_pengyu":
			game._on_detail_skill_clicked(command.value, game.players[seat])
		"kneel":
			game._on_kneel_skill_clicked(game.players[seat])
		"jack_gang":
			game._perform_jack_gang(game.players[seat])
		"benny_tom":
			game._perform_benny_tom_response(game.players[seat])
		"benny_dodge":
			game._perform_benny_dodge_order(game.players[seat])
		"benny_strike":
			game._perform_benny_strike_order(game.players[seat])
		"lucas_interject":
			game._perform_lucas_play_interject(game.players[seat])
	return true

func abort() -> void:
	# Technical interruption is not a game result. Prevent further phase advancement.
	if game != null:
		game._game_over = true
		game._halt_countdown()
	_commands.clear()
	queue_free()
