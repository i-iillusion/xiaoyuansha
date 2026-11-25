extends SceneTree

const BENNY = "本尼·康绸尔"
var session: LanSession
var barrier
var child := false
var host_controller := false
var choose_benny := false
var mode := GameModes.FREE_FOR_ALL
var count := 3
var port := 0
var remote_name := "Remote"
var checks := 0
var failures := 0
var done := false
var last_token := ""
var first_mark := ""
var peers: Array[int] = []
var logs: Array[String] = []
var reports: Dictionary = {}

func _initialize():
	run.call_deferred()

func check(ok: bool, description: String):
	checks += 1
	if not ok: failures += 1
	print(("PASS " if ok else "FAIL ") + description)

func token(state: Dictionary, label: String) -> String:
	for action in state.controls:
		if not action.disabled and action.text == label: return action.id
	return ""

func selection(state: Dictionary, benny: Dictionary) -> String:
	if state.actor == benny.seat:
		var speech = token(state, "科学演讲")
		if not speech.is_empty(): return speech
		for row in state.players:
			if row.seat == benny.seat: continue
			if row.identity != "主公":
				var target = token(state, "对%s发动【科学演讲】" % row.name)
				if not target.is_empty(): return target
		for row in state.players:
			if row.seat == benny.seat or row.has("benny_follower_owner"): continue
			var target = token(state, "对%s施加【信徒】" % row.name)
			if not target.is_empty(): return target
		var mark = token(state, "施加信徒")
		if not mark.is_empty(): return mark
		for label in ["确认弃牌", "石头"]:
			var action = token(state, label)
			if not action.is_empty(): return action
		for action in state.controls:
			if action.toggle and not action.pressed and not action.disabled: return action.id
	else:
		var rps = token(state, "剪刀")
		if not rps.is_empty(): return rps
	for label in ["放弃", "不响应", "自动选牌", "结束出牌"]:
		var action = token(state, label)
		if not action.is_empty(): return action
	return ""

func on_state(state: Dictionary):
	if done: return
	var heroes = state.players.filter(func(row): return row.general == BENNY)
	if heroes.size() != 1: return
	var hero = heroes[0]
	if not child and first_mark.is_empty() and session.bridge.game._benny_followers.is_empty():
		var mark = token(session.bridge.snapshot(hero.seat), "施加信徒")
		if not mark.is_empty():
			first_mark = mark
			var wrong = session.members.keys().filter(func(peer): return session.members[peer].seat != hero.seat)[0]
			check(not session._apply_action(wrong, session.match_id, mark), "I05m wrong player cannot use the Benny token")
	if state.owner != state.actor: return
	var action = selection(state, hero)
	if not action.is_empty() and action != last_token:
		last_token = action
		session.act.call_deferred(action)

func digest(state: Dictionary) -> String:
	return var_to_str(state.players.map(func(row): return [
		row.general, row.hp, row.dead, row.hand_count, row.get("benny_follower_owner", -1)
	])).sha256_text()

func run():
	for arg in OS.get_cmdline_user_args():
		if arg == "--lan-child": child = true
		if arg == "--host-controller": host_controller = true
		if arg == "--choose-benny": choose_benny = true
		if arg.begins_with("--mode="): mode = arg.trim_prefix("--mode=")
		if arg.begins_with("--port="): port = int(arg.trim_prefix("--port="))
		if arg.begins_with("--remote-name="): remote_name = arg.trim_prefix("--remote-name=")
		if arg.begins_with("--players="): count = int(arg.trim_prefix("--players="))
	if count == 5: mode = GameModes.CLASSIC
	session = LanSession.new()
	session.name = "Session"
	root.add_child(session)
	barrier = preload("res://Test/lan_simba_barrier.gd").new()
	barrier.name = "CompletionBarrier"
	session.add_child(barrier)
	barrier.reported.connect(func(peer, value): reports[peer] = value)
	session.state_received.connect(on_state)
	if child:
		session.notice.connect(func(message):
			if message != "BENNY_DONE": return
			done = true
			barrier.report.rpc_id(1, digest(session.latest)))
		session.lobby_changed.connect(func(state):
			if state.is_empty() or state.playing: return
			for member in state.members:
				if member.peer == session.multiplayer.get_unique_id() and not member.ready:
					session.choose(BENNY if choose_benny else "稻草人", true))
		check(session.join_room("127.0.0.1", remote_name, port) == OK, "I05m independent client joins")
	else:
		port = 26000 + randi_range(0, 10000)
		check(session.host("Host", count, port, mode) == OK, "I05m real ENet host starts")
		session.choose(BENNY if host_controller else "稻草人", true)
		var log_dir = OS.get_temp_dir().path_join("xiaoyuansha-lan-tests")
		DirAccess.make_dir_recursive_absolute(log_dir)
		for seat in range(1, count):
			var path = log_dir.path_join("benny-%d-%d.log" % [port, seat])
			logs.append(path)
			var args = PackedStringArray(["--headless", "--disable-render-loop", "--log-file", path, "--path",
				ProjectSettings.globalize_path("res://"), "--script", "res://Test/test_i05_benny_network.gd",
				"--", "--lan-child", "--port=" + str(port), "--players=" + str(count), "--mode=" + mode,
				"--remote-name=Remote" + str(seat)])
			if seat == 1 and not host_controller: args.append("--choose-benny")
			var pid = OS.create_process(OS.get_executable_path(), args)
			check(pid > 0, "I05m independent ENet client starts")
			if pid > 0: peers.append(pid)
	var deadline = Time.get_ticks_msec() + 45000
	var game: GameManager
	var hero: Player
	var majority := ceili(count / 2.0)
	while Time.get_ticks_msec() < deadline and not done:
		if not child and game == null and session.members.size() == count and session.members.values().all(func(member): return member.ready):
			if session.begin_match():
				game = session.bridge.game
				var heroes = game.players.filter(func(player): return player.general_name == BENNY)
				check(heroes.size() == 1, "I05m lobby seats exactly one chosen Benny")
				if heroes.size() != 1: break
				hero = heroes[0]
				check((hero.seat_index == 0) == host_controller and hero.has_benny_slander()
					and hero.has_benny_follower_skill() and hero.hp == 3 + hero.identity_max_hp_bonus,
					"I05m opening enables Benny and the correct HP on the chosen seat")
				session._publish_states()
		if game != null:
			var fallen = game.players.filter(func(p): return p.is_dead())
			if fallen.size() == 1 and game.turn_manager.phase_skill_used("benny_speech", hero.seat_index):
				var expected_hand = 6 - majority
				if mode != GameModes.FREE_FOR_ALL and (fallen[0].identity == "反贼" \
						or (mode == GameModes.AMBITIOUS and fallen[0].identity == "奸雄")):
					expected_hand += 3
				elif mode != GameModes.FREE_FOR_ALL and hero.identity == "主公" and fallen[0].identity == "忠臣":
					expected_hand = 0
				check(hero.hand_size() == expected_hand and game._benny_followers.size() == majority - 1,
					"I05m paid follower placements reach the threshold and Speech consumes its target marker")
				check(not first_mark.is_empty() and not session.bridge.submit(hero.seat_index, first_mark),
					"I05m settled follower token cannot be replayed")
				done = true
				session._publish_states()
				session.set_process(false)
				for peer in session.members:
					if peer != 1: session._remote_notice.rpc_id(peer, "BENNY_DONE")
		await create_timer(0.02).timeout
	if not done: print("I05m last controls: ", session.latest.get("controls"), " labels: ", session.latest.get("labels"))
	check(done, "I05m real transport completes before the deadline")
	if done and child:
		while not barrier.released and Time.get_ticks_msec() < deadline: await create_timer(0.02).timeout
		check(barrier.released, "I05m client receives completion")
	if done and not child:
		var expected = digest(session.latest)
		while reports.size() < peers.size() and Time.get_ticks_msec() < deadline: await create_timer(0.02).timeout
		check(reports.size() == peers.size() and reports.values().all(func(value): return value == expected),
			"I05m clients agree on public identity-independent state and follower ownership")
		barrier.release_clients.rpc()
	if not child:
		await create_timer(0.5).timeout
		for pid in peers:
			if OS.is_process_running(pid): OS.kill(pid)
		for path in logs:
			var log = FileAccess.get_file_as_string(path)
			check("0 failures" in log and "FAIL " not in log and "SCRIPT ERROR" not in log, "I05m child log is clean")
			if failures > 0: print(log.right(2000))
	session.close()
	await process_frame
	print("%sRESULT: %d asserts, %d failures" % ["CLIENT " if child else "", checks, failures])
	quit(1 if failures else 0)
