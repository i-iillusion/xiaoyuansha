extends SceneTree

const CHRISTINE = "克莉丝汀·艾"
const TONY = "托尼·巴斯基得博"
var session: LanSession
var barrier
var child := false
var host_controller := false
var choose_general := "稻草人"
var mode := ""
var port := 0
var size := 3
var checks := 0
var failures := 0
var done := false
var used_token := ""
var ei_token := ""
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
		if not action.disabled and action.text == label:
			return action.id
	return ""

func response(state: Dictionary, hero: Dictionary, tony: Dictionary) -> String:
	# Christine responds to 【有容】 or 【èi】 naturally through live ENet prompts.
	if state.owner == hero.seat:
		var ei_hp = token(state, "失去一点体力")
		if not ei_hp.is_empty(): return ei_hp
		var yr_yes = token(state, "发动【有容】（多摸1张）")
		if not yr_yes.is_empty(): return yr_yes
	for label in ["不响应", "放弃", "放弃（受伤害）", "取消", "自动选牌"]:
		var selected = token(state, label)
		if not selected.is_empty() and (label != "取消" or state.labels.any(func(line): return "是否" in line)):
			return selected
	if state.phase == TurnManager.Phase.PLAY:
		if state.turn != tony.seat: return token(state, "结束出牌")
		# Confirm the hand-card choice before the pre-payment 【èi】 window.
		var confirm = token(state, "确认弃牌")
		if not confirm.is_empty(): return confirm
		for action in state.controls:
			if not action.disabled and not action.pressed and action.toggle and action.text.begins_with("1 · "):
				return action.id
		for label in ["弃一张手牌，获得1个篮球", "篮球"]:
			var selected = token(state, label)
			if not selected.is_empty(): return selected
		return token(state, "结束出牌")
	return ""

func on_state(state: Dictionary):
	if done: return
	var found_c = state.players.filter(func(row): return row.general == CHRISTINE)
	var found_t = state.players.filter(func(row): return row.general == TONY)
	if found_c.size() != 1 or found_t.size() != 1: return
	var hero: Dictionary = found_c[0]
	var tony: Dictionary = found_t[0]
	if state.owner != state.actor: return
	var ei_prompt = token(state, "失去一点体力")
	var selected = response(state, hero, tony)
	if not selected.is_empty() and selected != used_token:
		used_token = selected
		if selected == ei_prompt: confirm_after_probe(selected)
		else: session.act.call_deferred(selected)

func confirm_after_probe(selected: String):
	await create_timer(0.15).timeout
	if not done: session.act(selected)

func digest(state: Dictionary) -> String:
	return var_to_str(state.players.map(func(row): return [
		row.general, row.hp, row.hand_count,
		row.get("basketball_marks", 0), row.get("ei_disabled_skills", [])
	])).sha256_text()

func run():
	for arg in OS.get_cmdline_user_args():
		if arg == "--lan-child": child = true
		if arg == "--host-controller": host_controller = true
		if arg.begins_with("--choose-general="): choose_general = arg.trim_prefix("--choose-general=")
		if arg.begins_with("--mode="): mode = arg.trim_prefix("--mode=")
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
			if message != "CHRISTINE_DONE": return
			done = true
			barrier.report.rpc_id(1, digest(session.latest)))
		session.lobby_changed.connect(func(state):
			if state.is_empty() or state.playing: return
			for member in state.members:
				if member.peer == session.multiplayer.get_unique_id() and not member.ready:
					session.choose(choose_general, true))
		check(session.join_room("127.0.0.1", "Remote", port) == OK, "I05k isolated client joins the real room")
	else:
		port = 26000 + randi_range(0, 10000)
		check(session.host("Host", size, port, mode) == OK, "I05k real ENet host starts")
		session.choose(CHRISTINE if host_controller else "稻草人", true)
		var git_dir = ProjectSettings.globalize_path("res://.git")
		var log_dir = git_dir.path_join("lan-tests") if DirAccess.dir_exists_absolute(git_dir) else OS.get_temp_dir().path_join("xiaoyuansha-lan-tests")
		DirAccess.make_dir_recursive_absolute(log_dir)
		for i in range(1, size):
			var path = log_dir.path_join("christine-%d-%d.log" % [port, i])
			child_logs.append(path)
			var pick = "稻草人"
			if host_controller:
				if i == 1: pick = TONY
			else:
				if i == 1: pick = CHRISTINE
				elif i == 2: pick = TONY
			var args = PackedStringArray(["--headless", "--disable-render-loop", "--log-file", path, "--path",
				ProjectSettings.globalize_path("res://"), "--script", "res://Test/test_i05_christine_network.gd",
				"--", "--lan-child", "--port=" + str(port), "--players=" + str(size), "--mode=" + mode,
				"--choose-general=" + pick])
			var pid = OS.create_process(OS.get_executable_path(), args)
			check(pid > 0, "I05k independent client process starts")
			if pid > 0: children.append(pid)

	var deadline = Time.get_ticks_msec() + 45000
	var game: GameManager
	var hero: Player
	var tony: Player
	var tony_hand_at_prompt := -1
	while Time.get_ticks_msec() < deadline and not done:
		if not child and game == null and session.members.size() == size and session.members.values().all(func(member): return member.ready):
			if session.begin_match():
				game = session.bridge.game
				var heroes = game.players.filter(func(player): return player.general_name == CHRISTINE)
				var tonys = game.players.filter(func(player): return player.general_name == TONY)
				check(heroes.size() == 1 and tonys.size() == 1, "I05k real room assigns exactly one chosen Christine and one Tony")
				if heroes.size() != 1 or tonys.size() != 1: break
				hero = heroes[0]
				tony = tonys[0]
				check((hero.seat_index == 0) == host_controller and hero.has_christine_yourong() and hero.has_christine_ei()
					and hero.gender == "female" and hero.hp == 3 + hero.identity_max_hp_bonus,
					"I05k real room enables both Christine skills, female gender and correct HP on the chosen seat")
				session._publish_states()
		if game != null:
			var current_token = token(session.bridge.snapshot(hero.seat_index), "失去一点体力")
			if ei_token.is_empty() and not current_token.is_empty():
				ei_token = current_token
				tony_hand_at_prompt = tony.hand_size()
				var wrong = session.members.keys().filter(func(peer): return session.members[peer].seat != hero.seat_index)[0]
				check(not session._apply_action(wrong, session.match_id, ei_token), "I05k wrong ENet member cannot take Christine's èi token")
			if not ei_token.is_empty() and tony.is_skill_disabled_by_ei("篮球", game.turn_manager.turn_id):
				check(tony.basketball_marks == 0 and tony.hand_size() == tony_hand_at_prompt,
					"I05k real remote èi cancels Tony 【篮球】 BEFORE hand discard cost and disables it this turn")
				check(hero.christine_ei_used_turn == game.turn_manager.turn_id and hero.hp < hero.max_hp,
					"I05k Christine records èi usage and HP loss on authoritative server")
				check(not session.bridge.submit(hero.seat_index, ei_token),
					"I05k settled èi token cannot be replayed")
				done = true
				session._publish_states()
				session.set_process(false)
				for peer in session.members:
					if peer != 1: session._remote_notice.rpc_id(peer, "CHRISTINE_DONE")
		await create_timer(0.02).timeout
	if not done: print("I05k last controls: ", session.latest.get("controls"), " labels: ", session.latest.get("labels"))
	check(done, "I05k real transport completes before the deadline")
	if done and child:
		while not barrier.released and Time.get_ticks_msec() < deadline: await create_timer(0.02).timeout
		check(barrier.released, "I05k client receives completion")
	if done and not child:
		var expected = digest(session.latest)
		while acknowledgments.size() < children.size() and Time.get_ticks_msec() < deadline: await create_timer(0.02).timeout
		check(acknowledgments.size() == children.size() and acknowledgments.values().all(func(value): return value == expected),
			"I05k all clients agree with the authoritative public state")
		barrier.release_clients.rpc()
	if not child:
		await create_timer(0.5).timeout
		for pid in children:
			if OS.is_process_running(pid): OS.kill(pid)
		for path in child_logs:
			var log = FileAccess.get_file_as_string(path)
			check("0 failures" in log and "FAIL " not in log and "SCRIPT ERROR" not in log, "I05k child log is clean")
			if failures > 0: print(log.right(2000))
	session.close()
	await process_frame
	print("RESULT: %d asserts, %d failures" % [checks, failures])
	quit(1 if failures else 0)
