extends SceneTree

const TONY = "托尼·巴斯基得博"
const STRIKE = CardData.CardSubType.STRIKE
var session: LanSession
var barrier
var child := false
var host_controller := false
var choose_tony := false
var mode := ""
var port := 0
var size := 3
var checks := 0
var failures := 0
var done := false
var used_token := ""
var skill_token := ""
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

func response(state: Dictionary, hero: Dictionary) -> String:
	for label in ["不响应", "放弃", "放弃（受伤害）", "取消", "自动选牌"]:
		var selected = token(state, label)
		if not selected.is_empty() and (label != "取消" or state.labels.any(func(line): return "是否" in line)):
			return selected
	if state.labels.any(func(line): return "【篮球杀】" in line):
		for action in state.controls:
			if not action.disabled and action.text != "取消":
				return action.id
		return ""
	if state.phase == TurnManager.Phase.PLAY:
		if state.turn != hero.seat: return token(state, "结束出牌")
		if not bool(hero.get("playing_basketball", false)):
			var confirm = token(state, "确认弃牌")
			if not confirm.is_empty(): return confirm
			for action in state.controls:
				if not action.disabled and action.toggle and action.text.begins_with("1 · "):
					return action.id
			for label in ["弃一张手牌，获得1个篮球", "篮球"]:
				var selected = token(state, label)
				if not selected.is_empty(): return selected
			return ""
		if int(hero.get("basketball_marks", 0)) > 0:
			var strike_btn = token(state, "篮球杀")
			if not strike_btn.is_empty(): return strike_btn
	return ""

func on_state(state: Dictionary):
	if done: return
	var found = state.players.filter(func(row): return row.general == TONY)
	if found.size() != 1: return
	var hero: Dictionary = found[0]
	var strike_prompt = token(state, "篮球杀")
	if state.owner != state.actor: return
	var selected = response(state, hero)
	if not selected.is_empty() and selected != used_token:
		used_token = selected
		if selected == strike_prompt: confirm_after_probe(selected)
		else: session.act.call_deferred(selected)

func confirm_after_probe(selected: String):
	await create_timer(0.15).timeout
	if not done: session.act(selected)

func digest(state: Dictionary) -> String:
	return var_to_str(state.players.map(func(row): return [
		row.general, row.hp, row.hand_count,
		row.get("basketball_marks", 0), row.get("playing_basketball", false)
	])).sha256_text()

func run():
	for arg in OS.get_cmdline_user_args():
		if arg == "--lan-child": child = true
		if arg == "--host-controller": host_controller = true
		if arg == "--choose-tony": choose_tony = true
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
			if message != "TONY_DONE": return
			done = true
			barrier.report.rpc_id(1, digest(session.latest)))
		session.lobby_changed.connect(func(state):
			if state.is_empty() or state.playing: return
			for member in state.members:
				if member.peer == session.multiplayer.get_unique_id() and not member.ready:
					session.choose(TONY if choose_tony else "稻草人", true))
		check(session.join_room("127.0.0.1", "Remote", port) == OK, "I05h isolated client joins the real room")
	else:
		port = 26000 + randi_range(0, 10000)
		check(session.host("Host", size, port, mode) == OK, "I05h real ENet host starts")
		session.choose(TONY if host_controller else "稻草人", true)
		var git_dir = ProjectSettings.globalize_path("res://.git")
		var log_dir = git_dir.path_join("lan-tests") if DirAccess.dir_exists_absolute(git_dir) else OS.get_temp_dir().path_join("xiaoyuansha-lan-tests")
		DirAccess.make_dir_recursive_absolute(log_dir)
		for i in range(1, size):
			var path = log_dir.path_join("tony-%d-%d.log" % [port, i])
			child_logs.append(path)
			var args = PackedStringArray(["--headless", "--disable-render-loop", "--log-file", path, "--path",
				ProjectSettings.globalize_path("res://"), "--script", "res://Test/test_i05_tony_network.gd",
				"--", "--lan-child", "--port=" + str(port), "--players=" + str(size), "--mode=" + mode])
			if i == 1 and not host_controller: args.append("--choose-tony")
			var pid = OS.create_process(OS.get_executable_path(), args)
			check(pid > 0, "I05h independent client process starts")
			if pid > 0: children.append(pid)

	var deadline = Time.get_ticks_msec() + 45000
	var game: GameManager
	var hero: Player
	var facts: Array[CardActionEvent] = []
	while Time.get_ticks_msec() < deadline and not done:
		if not child and game == null and session.members.size() == size and session.members.values().all(func(member): return member.ready):
			if session.begin_match():
				game = session.bridge.game
				var heroes = game.players.filter(func(player): return player.general_name == TONY)
				check(heroes.size() == 1, "I05h real room assigns exactly one chosen Tony")
				if heroes.size() != 1: break
				hero = heroes[0]
				check((hero.seat_index == 0) == host_controller and hero.has_tony_basketball() and hero.has_tony_match()
					and hero.hp == 4 + hero.identity_max_hp_bonus, "I05h real room enables both Tony skills and correct HP on the chosen seat")
				game.card_action_committed.connect(func(event): facts.append(event))
				session._publish_states()
		if game != null:
			var current_token = token(session.bridge.snapshot(hero.seat_index), "篮球杀")
			if skill_token.is_empty() and not current_token.is_empty():
				skill_token = current_token
				var wrong = session.members.keys().filter(func(peer): return session.members[peer].seat != hero.seat_index)[0]
				check(not session._apply_action(wrong, session.match_id, skill_token), "I05h wrong ENet member cannot take Tony's basketball strike token")
			if facts.size() == 1 and facts.all(func(event): return event.settlement_completed):
				var victims = game.players.filter(func(p): return p != hero and p.hp == p.max_hp - 1 and p.basketball_marks == 1 and p.playing_basketball)
				check(facts[0].actor_body == hero and facts[0].sub_type == STRIKE and facts[0].is_virtual and not facts[0].from_hand,
					"I05h actual remote basketball strike is virtual, non-hand, and completed")
				check(hero.basketball_marks == 0 and hero.playing_basketball and victims.size() == 1,
					"I05h basketball strike consumes Tony's mark, keeps Tony playing, and grants victim 1 mark + playing_basketball")
				check(not skill_token.is_empty() and not session.bridge.submit(hero.seat_index, skill_token),
					"I05h settled basketball strike token cannot be replayed")
				done = true
				session._publish_states()
				session.set_process(false)
				for peer in session.members:
					if peer != 1: session._remote_notice.rpc_id(peer, "TONY_DONE")
		await create_timer(0.02).timeout
	if not done: print("I05h last controls: ", session.latest.get("controls"), " labels: ", session.latest.get("labels"))
	check(done, "I05h real transport completes before the deadline")
	if done and child:
		while not barrier.released and Time.get_ticks_msec() < deadline: await create_timer(0.02).timeout
		check(barrier.released, "I05h client receives completion")
	if done and not child:
		var expected = digest(session.latest)
		while acknowledgments.size() < children.size() and Time.get_ticks_msec() < deadline: await create_timer(0.02).timeout
		check(acknowledgments.size() == children.size() and acknowledgments.values().all(func(value): return value == expected),
			"I05h all clients agree with the authoritative public state")
		barrier.release_clients.rpc()
	if not child:
		await create_timer(0.5).timeout
		for pid in children:
			if OS.is_process_running(pid): OS.kill(pid)
		for path in child_logs:
			var log = FileAccess.get_file_as_string(path)
			check("0 failures" in log and "FAIL " not in log and "SCRIPT ERROR" not in log, "I05h child log is clean")
			if failures > 0: print(log.right(2000))
	session.close()
	await process_frame
	print("RESULT: %d asserts, %d failures" % [checks, failures])
	quit(1 if failures else 0)
