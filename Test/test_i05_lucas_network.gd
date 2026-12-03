extends SceneTree

const LUCAS := "卢卡斯·托克"

var session: LanSession
var barrier
var child := false
var host_controller := false
var buqu_case := false
var choose_general := "稻草人"
var mode := ""
var port := 0
var size := 3
var checks := 0
var failures := 0
var done := false
var used_token := ""
var interject_token := ""
var children: Array[int] = []
var child_logs: Array[String] = []
var acknowledgments: Dictionary = {}

func _initialize():
	run.call_deferred()

func check(ok: bool, label: String):
	checks += 1
	if not ok:
		failures += 1
	print(("PASS " if ok else "FAIL ") + label)

func token(state: Dictionary, label: String) -> String:
	for action in state.controls:
		if not action.disabled and action.text == label:
			return action.id
	return ""

func response(state: Dictionary, hero: Dictionary) -> String:
	if state.owner == hero.seat:
		if state.labels.any(func(line): return "出牌阶段空闲" in line):
			for label in ["使用【+1马】", "使用【桃】"]:
				var pick := token(state, label)
				if not pick.is_empty():
					return pick
		elif state.labels.any(func(line): return "等一下听我说" in line):
			var cancel_early := token(state, "取消")
			if not cancel_early.is_empty():
				return cancel_early
		for label in ["自动选牌", "确认弃牌"]:
			var d_pick := token(state, label)
			if not d_pick.is_empty():
				return d_pick
	for label in ["不响应", "放弃", "放弃（受伤害）", "自动选牌", "确认弃牌"]:
		var selected := token(state, label)
		if not selected.is_empty():
			return selected
	var cancel_tok := token(state, "取消")
	if not cancel_tok.is_empty() and state.labels.any(func(line): return "是否" in line):
		return cancel_tok
	if buqu_case and state.owner == state.actor and state.phase == TurnManager.Phase.PLAY and state.turn != hero.seat:
		var end_tok := token(state, "结束出牌")
		if int(hero.get("buqu_pending", 0)) > 0 and not end_tok.is_empty():
			return end_tok
	return ""

func on_state(state: Dictionary):
	if done:
		return
	var found = state.get("players", []).filter(func(row): return row.general == LUCAS)
	if found.size() != 1:
		return
	var hero: Dictionary = found[0]
	var hero_seat: int = int(hero.seat)
	var self_is_lucas: bool = int(state.actor) == hero_seat
	if not buqu_case and self_is_lucas:
		var lj := str(state.get("lucas_interject", ""))
		if not lj.is_empty() and lj != used_token:
			used_token = lj
			session.act.call_deferred(lj)
			return
	if state.owner != state.actor:
		return
	var selected := response(state, hero)
	if not selected.is_empty() and selected != used_token:
		used_token = selected
		session.act.call_deferred(selected)

func digest(state: Dictionary) -> String:
	var public_rows = state.players.map(func(row): return [
		row.general, row.hp, row.hand_count, row.get("equipment", {}), int(row.get("buqu_pending", 0))
	])
	return var_to_str([public_rows, state.turn, state.phase, state.owner]).sha256_text()

func finish_match() -> void:
	done = true
	session._publish_states()
	session.set_process(false)
	for peer in session.members:
		if peer != 1:
			session._remote_notice.rpc_id(peer, "LUCAS_DONE")

func _peer_for_seat(seat: int) -> int:
	for peer in session.members:
		if session.members[peer].seat == seat:
			return peer
	return 0

func run():
	for arg in OS.get_cmdline_user_args():
		if arg == "--lan-child": child = true
		if arg == "--host-controller": host_controller = true
		if arg == "--buqu-case": buqu_case = true
		if arg.begins_with("--choose-general="): choose_general = arg.trim_prefix("--choose-general=")
		if arg.begins_with("--mode="): mode = arg.trim_prefix("--mode=")
		if arg.begins_with("--port="): port = int(arg.trim_prefix("--port="))
		if arg.begins_with("--players="): size = int(arg.trim_prefix("--players="))
	if mode.is_empty():
		mode = GameModes.CLASSIC if size == 5 else GameModes.FREE_FOR_ALL
	session = LanSession.new()
	session.name = "Session"
	root.add_child(session)
	barrier = preload("res://Test/lan_simba_barrier.gd").new()
	barrier.name = "CompletionBarrier"
	session.add_child(barrier)
	barrier.reported.connect(func(peer, value): acknowledgments[peer] = value)
	session.state_received.connect(on_state)

	if child:
		session.notice.connect(func(message):
			if message != "LUCAS_DONE":
				return
			done = true
			barrier.report.rpc_id(1, digest(session.latest)))
		session.lobby_changed.connect(func(state):
			if state.is_empty() or state.playing:
				return
			for member in state.members:
				if member.peer == session.multiplayer.get_unique_id() and not member.ready:
					session.choose(choose_general, true))
		check(session.join_room("127.0.0.1", "Remote", port) == OK, "I05p isolated client joins room")
	else:
		port = 26000 + randi_range(0, 10000)
		check(session.host("Host", size, port, mode) == OK, "I05p real ENet host starts")
		session.choose(LUCAS if host_controller else "稻草人", true)
		var git_dir = ProjectSettings.globalize_path("res://.git")
		var log_dir = git_dir.path_join("lan-tests") if DirAccess.dir_exists_absolute(git_dir) else OS.get_temp_dir().path_join("xiaoyuansha-lan-tests")
		DirAccess.make_dir_recursive_absolute(log_dir)
		for i in range(1, size):
			var path = log_dir.path_join("lucas-%d-%d.log" % [port, i])
			child_logs.append(path)
			var pick = LUCAS if (not host_controller and i == 1) else "稻草人"
			var args = PackedStringArray(["--headless", "--disable-render-loop", "--log-file", path, "--path",
				ProjectSettings.globalize_path("res://"), "--script", "res://Test/test_i05_lucas_network.gd",
				"--", "--lan-child", "--port=" + str(port), "--players=" + str(size), "--mode=" + mode,
				"--choose-general=" + pick])
			if buqu_case: args.append("--buqu-case")
			var pid = OS.create_process(OS.get_executable_path(), args)
			check(pid > 0, "I05p independent client process starts")
			if pid > 0:
				children.append(pid)

	var deadline = Time.get_ticks_msec() + 45000
	var game: GameManager
	var hero: Player
	var buqu_seeded := false
	var advanced_to_other := false
	var interject_seeded := false
	while Time.get_ticks_msec() < deadline and not done:
		if not child and game == null and session.members.size() == size and session.members.values().all(func(m): return m.ready):
			if session.begin_match():
				game = session.bridge.game
				var heroes = game.players.filter(func(p): return p.general_name == LUCAS)
				check(heroes.size() == 1, "I05p real room assigns exactly one Lucas Talk")
				if heroes.size() != 1:
					break
				hero = heroes[0]
				check((hero.seat_index == 0) == host_controller and hero.has_lucas_interject() and hero.has_lucas_buqu()
					and hero.gender == "male" and hero.hp == 5 + hero.identity_max_hp_bonus,
					"I05p real room enables both Lucas skills, male gender and correct HP on chosen seat")
				hero.hand.clear()
				if buqu_case:
					hero.hand.append(CardBase.create(CardData.CardSubType.DODGE))
				session._publish_states()

		if game != null and buqu_case:
			if not buqu_seeded and game.turn_manager.current_phase == TurnManager.Phase.PLAY and game.turn_manager.current_player_idx == 0:
				buqu_seeded = true
				await game._deal_damage_result(game.players[0], hero, 1, EffectChain.DamageType.PHYSICAL)
				check(hero.pending_buqu_amount() == 1 and hero.hp == 5 and int(session.bridge.snapshot(0).players[hero.seat_index].get("buqu_pending", 0)) == 1,
					"I05p ENet defers hit into 不屈 and publishes buqu_pending publicly")
				session._publish_states()
			elif buqu_seeded and hero.hp == 4 and hero.pending_buqu_amount() == 0:
				check(game.turn_manager.current_player_idx != 0 or game.turn_manager.current_phase == TurnManager.Phase.END,
					"I05p ENet settles 不屈 once at END and syncs final HP")
				finish_match()
		elif game != null and not buqu_case:
			if not advanced_to_other and game.turn_manager.current_phase == TurnManager.Phase.PLAY and game.turn_manager.current_player_idx == hero.seat_index:
				advanced_to_other = true
				hero.hand.clear()
				game.turn_manager.skip_judge_phase = false
				game.turn_manager.next_turn()
				session._publish_states()
			if not interject_seeded and game.turn_manager.current_phase == TurnManager.Phase.PLAY and game.turn_manager.current_player_idx != hero.seat_index:
				interject_seeded = true
				hero.hand.clear()
				hero.hand.append(CardBase.create(CardData.CardSubType.MOUNT_PLUS))
				session._publish_states()
			var lj := str(session.bridge.snapshot(hero.seat_index).get("lucas_interject", ""))
			if interject_token.is_empty() and not lj.is_empty():
				interject_token = lj
				var wrong_peer = session.members.keys().filter(func(peer): return session.members[peer].seat != hero.seat_index)[0]
				check(session.bridge.snapshot(session.members[wrong_peer].seat).get("lucas_interject", "").is_empty()
					and not session._apply_action(wrong_peer, session.match_id, interject_token),
					"I05p wrong ENet member never receives or submits Lucas interject token")
			if not interject_token.is_empty() and hero.mount_plus >= 1:
				check(hero.hand_size() == 0 and not session.bridge.submit(hero.seat_index, interject_token),
					"I05p remote/host ENet interject equips +1 mount and rejects token replay")
				finish_match()
		await create_timer(0.02).timeout

	if not done:
		print("I05p last controls: ", session.latest.get("controls"), " labels: ", session.latest.get("labels"), " phase: ", game.turn_manager.current_phase if game != null else -1)
	check(done, "I05p real transport completes before deadline")
	if done and child:
		while not barrier.released and Time.get_ticks_msec() < deadline:
			await create_timer(0.02).timeout
		check(barrier.released, "I05p client receives completion")
	if done and not child:
		var expected := digest(session.latest)
		while acknowledgments.size() < children.size() and Time.get_ticks_msec() < deadline:
			await create_timer(0.02).timeout
		check(acknowledgments.size() == children.size() and acknowledgments.values().all(func(v): return v == expected),
			"I05p all clients agree with authoritative public state")
		barrier.release_clients.rpc()
	if not child:
		await create_timer(0.5).timeout
		for pid in children:
			if OS.is_process_running(pid):
				OS.kill(pid)
		for path in child_logs:
			var log = FileAccess.get_file_as_string(path)
			check("0 failures" in log and "FAIL " not in log and "SCRIPT ERROR" not in log, "I05p child log is clean")
			if failures > 0:
				print(log.right(2000))
	session.close()
	await process_frame
	print("%sRESULT: %d asserts, %d failures" % ["CLIENT " if child else "", checks, failures])
	quit(1 if failures else 0)
