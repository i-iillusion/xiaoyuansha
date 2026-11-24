extends SceneTree

const JACK = "杰克·安格"
var session: LanSession
var barrier
var child := false
var host_controller := false
var choose_jack := false
var client_index := 0
var mode := ""
var port := 0
var size := 3
var checks := 0
var failures := 0
var done := false
var used_token := ""
var gang_token := ""
var uses_this_turn := -1
var children: Array[int] = []
var child_logs: Array[String] = []
var acknowledgments: Dictionary = {}

func _initialize():
	run.call_deferred()

func check(ok: bool, label: String):
	checks += 1
	if not ok: failures += 1
	print(("PASS " if ok else "FAIL ") + label)

func token(state: Dictionary, label: String) -> String:
	for action in state.controls:
		if not action.disabled and action.text == label: return action.id
	return ""

func choose_action(state: Dictionary, jack: Dictionary) -> String:
	if jack.wine > 0: return ""
	if state.actor == jack.seat and not state.gang.is_empty(): return state.gang
	if jack.jack_prestige >= 4: return ""
	if state.owner != state.actor: return ""
	var speak_up = token(state, "使用【杀】")
	if not speak_up.is_empty() and state.labels.any(func(label): return "【出头】" in label):
		return speak_up
	var wine = token(state, "对%s使用【酒】" % jack.name)
	if not wine.is_empty(): return wine
	if state.labels.any(func(label): return "%s 对你使用了" % jack.name in label):
		var dodge = token(state, "出【闪】")
		if not dodge.is_empty(): return dodge
	for label in ["不响应", "放弃", "自动选牌"]:
		var action = token(state, label)
		if not action.is_empty(): return action
	var confirm = token(state, "是")
	if not confirm.is_empty(): return confirm
	if state.phase != TurnManager.Phase.PLAY: return ""
	if state.turn == jack.seat or uses_this_turn == state.revision or state.players[state.actor].hand_count < 2:
		return token(state, "结束出牌")
	if state.targeting:
		for seat in state.space:
			if seat == jack.seat or state.players[seat].hp < 2: continue
			var target: String = state.targets.get(str(seat), "")
			if not target.is_empty():
				uses_this_turn = state.revision
				return target
		uses_this_turn = state.revision
		return token(state, "取消选择")
	for label in ["火杀", "杀", "基本牌", "出牌"]:
		var action = token(state, label)
		if not action.is_empty(): return action
	return ""

func on_state(state: Dictionary) -> void:
	if done: return
	var found = state.players.filter(func(row): return row.general == JACK)
	if found.size() != 1: return
	var selected = choose_action(state, found[0])
	if selected.is_empty() or selected == used_token: return
	used_token = selected
	if selected == state.gang:
		submit_gang_after_probe(selected)
	else:
		session.act.call_deferred(selected)

func submit_gang_after_probe(selected: String) -> void:
	await create_timer(0.2).timeout
	if not done and session.latest.gang == selected: session.act(selected)

func digest(state: Dictionary) -> String:
	return var_to_str(state.players.map(func(row):
		return [row.general, row.hp, row.max_hp, row.hand_count, row.get("jack_prestige", -1), row.wine])).sha256_text()

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--lan-child": child = true
		if arg == "--host-controller": host_controller = true
		if arg == "--choose-jack": choose_jack = true
		if arg.begins_with("--mode="): mode = arg.trim_prefix("--mode=")
		if arg.begins_with("--client-index="): client_index = int(arg.trim_prefix("--client-index="))
		if arg.begins_with("--port="): port = int(arg.trim_prefix("--port="))
		if arg.begins_with("--players="): size = int(arg.trim_prefix("--players="))
	if mode.is_empty(): mode = GameModes.CLASSIC if size == 5 else GameModes.FREE_FOR_ALL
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
			if message != "JACK_DONE": return
			done = true
			barrier.report.rpc_id(1, digest(session.latest)))
		session.lobby_changed.connect(func(state):
			if state.is_empty() or state.playing: return
			for member in state.members:
				if member.peer == session.multiplayer.get_unique_id() and not member.ready:
					session.choose(JACK if choose_jack else "稻草人", true))
		check(session.join_room("127.0.0.1", "Remote %d" % client_index, port) == OK, "I05j client joins real ENet room")
	else:
		port = 26000 + randi_range(0, 10000)
		check(session.host("Host", size, port, mode) == OK, "I05j host opens actual lobby")
		session.choose(JACK if host_controller else "稻草人", true)
		var git_dir = ProjectSettings.globalize_path("res://.git")
		var log_dir = git_dir.path_join("lan-tests") if DirAccess.dir_exists_absolute(git_dir) else OS.get_temp_dir().path_join("xiaoyuansha-lan-tests")
		DirAccess.make_dir_recursive_absolute(log_dir)
		for i in range(1, size):
			var path = log_dir.path_join("jack-%d-%d.log" % [port, i])
			child_logs.append(path)
			var args = PackedStringArray(["--headless", "--disable-render-loop", "--log-file", path, "--path",
				ProjectSettings.globalize_path("res://"), "--script", "res://Test/test_i05_jack_network.gd",
				"--", "--lan-child", "--port="+str(port), "--players="+str(size), "--mode="+mode, "--client-index="+str(i)])
			if i == 1 and not host_controller: args.append("--choose-jack")
			var pid = OS.create_process(OS.get_executable_path(), args)
			check(pid > 0, "I05j starts independent client process")
			if pid > 0: children.append(pid)

	var deadline = Time.get_ticks_msec() + 50000
	var game: GameManager
	var jack: Player
	while Time.get_ticks_msec() < deadline and not done:
		if not child and game == null and session.members.size() == size and session.members.values().all(func(member): return member.ready):
			if session.begin_match():
				game = session.bridge.game
				var assigned = game.players.filter(func(player): return player.general_name == JACK)
				check(assigned.size() == 1, "I05j begins match with one picked Jack")
				if assigned.size() != 1: break
				jack = assigned[0]
				check((jack.seat_index == 0) == host_controller and jack.has_jack_angle_skills() and jack.jack_prestige == 0
					and jack.hp == 4 + jack.identity_max_hp_bonus, "I05j public lobby grants the correct skill and base state")
		if game != null:
			var current: String = session.bridge.snapshot(jack.seat_index).gang
			if gang_token.is_empty() and not current.is_empty():
				gang_token = current
				var wrong = session.members.keys().filter(func(peer): return session.members[peer].seat != jack.seat_index)[0]
				check(jack.jack_prestige == 4 and not session._apply_action(wrong, session.match_id, gang_token),
					"I05j four natural Speak Up actions enable only the correct controller")
			if not gang_token.is_empty() and jack.jack_prestige == 0 and jack.wine_attack_bonus() > 0:
				check(not session.bridge.submit(jack.seat_index, gang_token), "I05j spent Gang token cannot be replayed")
				done = true
				session._publish_states()
				session.set_process(false)
				for peer in session.members:
					if peer != 1: session._remote_notice.rpc_id(peer, "JACK_DONE")
		await create_timer(0.01).timeout
	if not done: print("I05j last state: ", session.latest.get("labels"), " ", session.latest.get("controls"))
	check(done, "I05j actual Strike, Speak Up and Gang run through the transport")
	if done and child:
		while not barrier.released and Time.get_ticks_msec() < deadline: await create_timer(0.02).timeout
		check(barrier.released, "I05j client receives completion")
	if done and not child:
		var expected = digest(session.latest)
		while acknowledgments.size() < children.size() and Time.get_ticks_msec() < deadline: await create_timer(0.02).timeout
		check(acknowledgments.size() == children.size() and acknowledgments.values().all(func(value): return value == expected),
			"I05j clients agree on authoritative public prestige and combat state")
		barrier.release_clients.rpc()
	if not child:
		await create_timer(0.5).timeout
		for pid in children:
			if OS.is_process_running(pid): OS.kill(pid)
		for path in child_logs:
			var log = FileAccess.get_file_as_string(path)
			check("0 failures" in log and "FAIL " not in log and "SCRIPT ERROR" not in log, "I05j child log is clean")
			if failures > 0: print(log.right(1800))
	session.close()
	await process_frame
	print("RESULT: %d asserts, %d failures" % [checks, failures])
	quit(1 if failures else 0)
