extends SceneTree

const NATHANIEL = "纳撒尼尔·艾尔可霍"
var session: LanSession
var barrier
var child := false
var host_controller := false
var choose_nathaniel := false
var mode := ""
var port := 0
var size := 3
var checks := 0
var failures := 0
var done := false
var used_token := ""
var skill_token := ""
var hand_before_yingzi := -1
var saw_wine := false
var attack_revision := -1
var declared_duels := 0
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
	# Keep the tested draw visible until the host has checked it.
	if state.phase == TurnManager.Phase.PLAY and state.turn == hero.seat and hero.max_hp == 3:
		return ""
	var choose_hp = token(state, "增加一点体力上限")
	if not choose_hp.is_empty(): return choose_hp
	for label in ["放弃（受伤害）", "放弃", "不响应"]:
		var decline = token(state, label)
		if not decline.is_empty(): return decline
	if state.labels.any(func(label): return "是否对" in label and "决斗" in label):
		return token(state, "是")
	var discard = token(state, "自动选牌")
	if not discard.is_empty(): return discard
	if state.phase != TurnManager.Phase.PLAY: return ""
	var distance = absi(state.space.find(state.actor) - state.space.find(hero.seat))
	var in_range = mini(distance, state.space.size() - distance) <= 2
	if state.actor == hero.seat or hero.hp <= 2 or not in_range:
		return token(state, "结束出牌")
	if state.targeting:
		return state.targets.get(str(hero.seat), "")
	var selector_is_open = not token(state, "取消").is_empty()
	if not selector_is_open and attack_revision == int(state.revision) and declared_duels >= 2:
		return token(state, "结束出牌")
	for label in ["决斗", "普通锦囊", "锦囊牌"]:
		var selected = token(state, label)
		if selected.is_empty(): continue
		if label == "决斗":
			if attack_revision != int(state.revision):
				attack_revision = int(state.revision)
				declared_duels = 0
			declared_duels += 1
		return selected
	return token(state, "取消" if selector_is_open else "出牌")

func on_state(state: Dictionary):
	if done or state.owner != state.actor: return
	var found = state.players.filter(func(row): return row.general == NATHANIEL)
	if found.size() != 1: return
	var selected = response(state, found[0])
	if selected.is_empty() or selected == used_token: return
	used_token = selected
	if selected == token(state, "增加一点体力上限"):
		confirm_after_probe(selected)
	else:
		session.act.call_deferred(selected)

func confirm_after_probe(selected: String):
	await create_timer(0.15).timeout
	if not done: session.act(selected)

func digest(state: Dictionary) -> String:
	return var_to_str(state.players.map(func(row):
		return [row.general, row.hp, row.max_hp, row.hand_count, row.get("nathaniel", {})])).sha256_text()

func run():
	for arg in OS.get_cmdline_user_args():
		if arg == "--lan-child": child = true
		if arg == "--host-controller": host_controller = true
		if arg == "--choose-nathaniel": choose_nathaniel = true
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
			if message != "NATHANIEL_DONE": return
			done = true
			barrier.report.rpc_id(1, digest(session.latest)))
		session.lobby_changed.connect(func(state):
			if state.is_empty() or state.playing: return
			for member in state.members:
				if member.peer == session.multiplayer.get_unique_id() and not member.ready:
					session.choose(NATHANIEL if choose_nathaniel else "稻草人", true))
		check(session.join_room("127.0.0.1", "Remote", port) == OK, "I05i isolated client joins the real room")
	else:
		port = 26000 + randi_range(0, 10000)
		check(session.host("Host", size, port, mode) == OK, "I05i real ENet host starts")
		session.choose(NATHANIEL if host_controller else "稻草人", true)
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.git/lan-tests"))
		for i in range(1, size):
			var path = ProjectSettings.globalize_path("res://.git/lan-tests/nathaniel-%d-%d.log" % [port, i])
			child_logs.append(path)
			var args = PackedStringArray(["--headless", "--disable-render-loop", "--log-file", path, "--path",
				ProjectSettings.globalize_path("res://"), "--script", "res://Test/test_i05_nathaniel_network.gd",
				"--", "--lan-child", "--port="+str(port), "--players="+str(size), "--mode="+mode])
			if i == 1 and not host_controller: args.append("--choose-nathaniel")
			var pid = OS.create_process(OS.get_executable_path(), args)
			check(pid > 0, "I05i independent client process starts")
			if pid > 0: children.append(pid)

	var deadline = Time.get_ticks_msec() + 45000
	var game: GameManager
	var hero: Player

	while Time.get_ticks_msec() < deadline and not done:
		if not child and game == null and session.members.size() == size and session.members.values().all(func(member): return member.ready):
			if session.begin_match():
				game = session.bridge.game
				var heroes = game.players.filter(func(player): return player.general_name == NATHANIEL)
				check(heroes.size() == 1, "I05i real room assigns exactly one chosen Nathaniel")
				if heroes.size() != 1: break
				hero = heroes[0]
				check((hero.seat_index == 0) == host_controller and hero.has_nathaniel_skills()
					and not hero.nathaniel_slim and hero.hp == 8 + hero.identity_max_hp_bonus,
					"I05i real room enables the initial form and correct HP on the chosen seat")
				game.card_action_committed.connect(func(event):
					if event.actor_body == hero and event.sub_type == CardData.CardSubType.WINE and event.is_virtual:
						saw_wine = true)
				session._publish_states()
		if game != null:
			var own = session.bridge.snapshot(hero.seat_index)
			var current_token = token(own, "增加一点体力上限")
			if skill_token.is_empty() and not current_token.is_empty():
				skill_token = current_token
				hand_before_yingzi = hero.hand_size()
				var wrong = session.members.keys().filter(func(peer): return session.members[peer].seat != hero.seat_index)[0]
				check(not session._apply_action(wrong, session.match_id, skill_token), "I05i wrong ENet member cannot choose Yingzi")
				check(token(own, "取消").is_empty() and not token(own, "多摸一张牌").is_empty(), "I05i the real prompt has two choices and no cancel")
				check(hero.hp == 2 and hero.max_hp == 2 and hero.nathaniel_slim and saw_wine,
					"I05i legal duels cause HP loss, automatic Wine and awakening")
			if not skill_token.is_empty() and hero.max_hp == 3 and own.phase == TurnManager.Phase.PLAY and own.turn == hero.seat_index:
				check(hero.hp == 2 and hero.hand_size() == hand_before_yingzi + 2 and not hero.nathaniel_extra_draw,
					"I05i actual choice raises max HP and keeps the normal draw")
				check(not session.bridge.submit(hero.seat_index, skill_token), "I05i settled Yingzi token cannot be replayed")
				done = true
				session._publish_states()
				session.set_process(false)
				for peer in session.members:
					if peer != 1: session._remote_notice.rpc_id(peer, "NATHANIEL_DONE")
		await create_timer(0.02).timeout
	if not done:
		var state = session.latest
		if game != null and session.bridge.input_owner() >= 0:
			state = session.bridge.snapshot(session.bridge.input_owner())
		print("I05i last controls: ", state.get("controls"), " labels: ", state.get("labels"))
	check(done, "I05i real transport completes before the deadline")
	if done and child:
		while not barrier.released and Time.get_ticks_msec() < deadline: await create_timer(0.02).timeout
		check(barrier.released, "I05i client receives completion")
	if done and not child:
		var expected = digest(session.latest)
		while acknowledgments.size() < children.size() and Time.get_ticks_msec() < deadline: await create_timer(0.02).timeout
		check(acknowledgments.size() == children.size() and acknowledgments.values().all(func(value): return value == expected),
			"I05i all clients agree with the authoritative public state")
		barrier.release_clients.rpc()
	if not child:
		await create_timer(0.5).timeout
		for pid in children:
			if OS.is_process_running(pid): OS.kill(pid)
		for path in child_logs:
			var log = FileAccess.get_file_as_string(path)
			check("0 failures" in log and "FAIL " not in log and "SCRIPT ERROR" not in log, "I05i child log is clean")
			if failures > 0: print(log.right(2000))
	session.close()
	await process_frame
	print("RESULT: %d asserts, %d failures" % [checks, failures])
	quit(1 if failures else 0)
