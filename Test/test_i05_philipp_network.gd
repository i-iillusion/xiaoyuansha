extends SceneTree

const PHILIPP = "菲利普·霓虹"
const SOUTH = CardData.CardSubType.BARBARIAN_INVASION
var session: LanSession
var barrier
var child := false
var host_controller := false
var choose_philipp := false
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
	for label in ["发动日式英语", "放弃", "放弃（受伤害）", "取消", "自动选牌"]:
		var selected = token(state, label)
		if not selected.is_empty() and (label != "取消" or state.labels.any(func(line): return "是否" in line)): return selected
	if state.phase == TurnManager.Phase.PLAY:
		if state.turn != hero.seat: return token(state, "结束出牌")
		if int(hero.get("han_pending", 0)) == 0:
			var confirm = token(state, "确认弃牌")
			if not confirm.is_empty(): return confirm
			for action in state.controls:
				if not action.disabled and action.toggle and action.text.begins_with("1 · "):
					return action.id
			for label in ["弃一张手牌，登记1番", "下番"]:
				var selected = token(state, label)
				if not selected.is_empty(): return selected
			return ""
		for label in ["南蛮入侵", "普通锦囊", "锦囊牌", "出牌"]:
			var selected = token(state, label)
			if not selected.is_empty(): return selected
	return ""

func on_state(state: Dictionary):
	if done: return
	var found = state.players.filter(func(row): return row.general == PHILIPP)
	if found.size() != 1: return
	var hero: Dictionary = found[0]
	var prompt = token(state, "发动日式英语")
	if state.owner != state.actor: return
	var selected = response(state, hero)
	if not selected.is_empty() and selected != used_token:
		used_token = selected
		if selected == prompt: confirm_after_probe(selected)
		else: session.act.call_deferred(selected)

func confirm_after_probe(selected: String):
	await create_timer(0.15).timeout
	if not done: session.act(selected)

func digest(state: Dictionary) -> String:
	return var_to_str(state.players.map(func(row): return [row.general, row.hp, row.hand_count, row.get("han_pending", 0)])).sha256_text()

func run():
	for arg in OS.get_cmdline_user_args():
		if arg == "--lan-child": child = true
		if arg == "--host-controller": host_controller = true
		if arg == "--choose-philipp": choose_philipp = true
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
			if message != "PHILIPP_DONE": return
			done = true
			barrier.report.rpc_id(1, digest(session.latest)))
		session.lobby_changed.connect(func(state):
			if state.is_empty() or state.playing: return
			for member in state.members:
				if member.peer == session.multiplayer.get_unique_id() and not member.ready:
					session.choose(PHILIPP if choose_philipp else "稻草人", true))
		check(session.join_room("127.0.0.1", "Remote", port) == OK, "I05g isolated client joins the real room")
	else:
		port = 26000 + randi_range(0, 10000)
		check(session.host("Host", size, port, mode) == OK, "I05g real ENet host starts")
		session.choose(PHILIPP if host_controller else "稻草人", true)
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.git/lan-tests"))
		for i in range(1, size):
			var path = ProjectSettings.globalize_path("res://.git/lan-tests/philipp-%d-%d.log" % [port, i])
			child_logs.append(path)
			var args = PackedStringArray(["--headless", "--disable-render-loop", "--log-file", path, "--path",
				ProjectSettings.globalize_path("res://"), "--script", "res://Test/test_i05_philipp_network.gd",
				"--", "--lan-child", "--port="+str(port), "--players="+str(size), "--mode="+mode])
			if i == 1 and not host_controller: args.append("--choose-philipp")
			var pid = OS.create_process(OS.get_executable_path(), args)
			check(pid > 0, "I05g independent client process starts")
			if pid > 0: children.append(pid)

	var deadline = Time.get_ticks_msec() + 45000
	var game: GameManager
	var hero: Player
	var facts: Array[CardActionEvent] = []
	while Time.get_ticks_msec() < deadline and not done:
		if not child and game == null and session.members.size() == size and session.members.values().all(func(member): return member.ready):
			if session.begin_match():
				game = session.bridge.game
				var heroes = game.players.filter(func(player): return player.general_name == PHILIPP)
				check(heroes.size() == 1, "I05g real room assigns exactly one chosen Philipp")
				if heroes.size() != 1: break
				hero = heroes[0]
				check((hero.seat_index == 0) == host_controller and hero.has_philipp_han() and hero.has_philipp_english() and hero.has_philipp_lantern()
					and hero.hp == 4 + hero.identity_max_hp_bonus, "I05g real room enables all three skills and correct HP on the chosen seat")
				game.card_action_committed.connect(func(event): facts.append(event))
				session._publish_states()
		if game != null:
			var current_token = token(session.bridge.snapshot(hero.seat_index), "发动日式英语")
			if skill_token.is_empty() and not current_token.is_empty():
				skill_token = current_token
				var wrong = session.members.keys().filter(func(peer): return session.members[peer].seat != hero.seat_index)[0]
				check(not session._apply_action(wrong, session.match_id, skill_token), "I05g wrong ENet member cannot take the skill prompt")
			if facts.size() == 1 and facts.all(func(event): return event.settlement_completed):
				check(facts.all(func(event): return event.actor_body == hero and event.sub_type == SOUTH),
					"I05g actual South declaration is paid and completed")
				check(facts[0].philipp_unrespondable and hero.philipp_english_round == game.turn_manager.rounds.round_id and game.players.all(func(p): return p == hero or p.hp == p.max_hp - 1),
					"I05g English marks the real attack and everyone else takes one damage")
				check(not skill_token.is_empty() and not session.bridge.submit(hero.seat_index, skill_token),
					"I05g settled skill token cannot be replayed")
				check(hero.philipp_han_pending_marks == 1 and hero.philipp_han_marks == 0,
					"I05g actual remote Han payment registers exactly one pending mark")
				done = true
				session._publish_states()
				session.set_process(false)
				for peer in session.members:
					if peer != 1: session._remote_notice.rpc_id(peer, "PHILIPP_DONE")
		await create_timer(0.02).timeout
	if not done: print("I05g last controls: ", session.latest.get("controls"), " labels: ", session.latest.get("labels"))
	check(done, "I05g real transport completes before the deadline")
	if done and child:
		while not barrier.released and Time.get_ticks_msec() < deadline: await create_timer(0.02).timeout
		check(barrier.released, "I05g client receives completion")
	if done and not child:
		var expected = digest(session.latest)
		while acknowledgments.size() < children.size() and Time.get_ticks_msec() < deadline: await create_timer(0.02).timeout
		check(acknowledgments.size() == children.size() and acknowledgments.values().all(func(value): return value == expected),
			"I05g all clients agree with the authoritative public state")
		barrier.release_clients.rpc()
	if not child:
		await create_timer(0.5).timeout
		for pid in children:
			if OS.is_process_running(pid): OS.kill(pid)
		for path in child_logs:
			var log = FileAccess.get_file_as_string(path)
			check("0 failures" in log and "FAIL " not in log and "SCRIPT ERROR" not in log, "I05g child log is clean")
			if failures > 0: print(log.right(2000))
	session.close()
	await process_frame
	print("RESULT: %d asserts, %d failures" % [checks, failures])
	quit(1 if failures else 0)
