extends SceneTree

const TIM = "蒂姆·斯哈"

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
var penalty_token := ""
var rps_round := 0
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

func partial_token(state: Dictionary, prefix: String) -> String:
	for action in state.controls:
		if not action.disabled and action.text.begins_with(prefix):
			return action.id
	return ""

func response(state: Dictionary, hero: Dictionary, victim: Dictionary) -> String:
	if state.labels.any(func(line): return "惩罚游戏" in line and "猜拳" in line):
		var confirm = partial_token(state, "确认（已选")
		if not confirm.is_empty():
			return confirm
		var victim_name := str(victim.get("name", ""))
		if not victim_name.is_empty():
			var vt = token(state, victim_name)
			if not vt.is_empty():
				return vt
		for action in state.controls:
			if not action.disabled and action.text != "取消" and not action.text.begins_with("确认"):
				return action.id
	if state.labels.any(func(line): return "请出拳" in line) and not token(state, "石头").is_empty():
		var pick := "石头"
		if rps_round >= 1:
			pick = "剪刀" if state.owner == hero.seat else "布"
		return token(state, pick)
	for label in ["不响应", "放弃", "放弃（受伤害）", "自动选牌", "确认弃牌"]:
		var selected = token(state, label)
		if not selected.is_empty():
			return selected
	var cancel_tok = token(state, "取消")
	if not cancel_tok.is_empty() and state.labels.any(func(line): return "是否" in line):
		return cancel_tok
	if state.phase == TurnManager.Phase.PLAY:
		if state.turn == hero.seat and not hero.get("tim_penalty_sent", false):
			var pen = token(state, "惩罚游戏")
			if not pen.is_empty():
				return pen
		return token(state, "结束出牌")
	return ""

func on_state(state: Dictionary):
	if done:
		return
	var found = state.players.filter(func(row): return row.general == TIM)
	if found.size() != 1:
		return
	var hero: Dictionary = found[0]
	var victim_seat: int = (int(hero.seat) + 1) % state.players.size()
	var victim: Dictionary = state.players[victim_seat]
	if state.owner != state.actor:
		return
	var pen_id = token(state, "惩罚游戏")
	var is_rps_prompt = state.labels.any(func(line): return "请出拳" in line) and not token(state, "石头").is_empty()
	var selected = response(state, hero, victim)
	if not selected.is_empty() and selected != used_token:
		used_token = selected
		if is_rps_prompt:
			rps_round += 1
		if selected == pen_id:
			confirm_after_probe(selected)
		else:
			session.act.call_deferred(selected)

func confirm_after_probe(selected: String):
	await create_timer(0.15).timeout
	if not done:
		session.act(selected)

func digest(state: Dictionary) -> String:
	return var_to_str(state.players.map(func(row): return [
		row.general, row.hp, row.hand_count,
		row.get("equipment", {}), row.get("tim_equip_nullified", false)
	])).sha256_text()

func run():
	for arg in OS.get_cmdline_user_args():
		if arg == "--lan-child": child = true
		if arg == "--host-controller": host_controller = true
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
			if message != "TIM_DONE":
				return
			done = true
			barrier.report.rpc_id(1, digest(session.latest)))
		session.lobby_changed.connect(func(state):
			if state.is_empty() or state.playing:
				return
			for member in state.members:
				if member.peer == session.multiplayer.get_unique_id() and not member.ready:
					session.choose(choose_general, true))
		check(session.join_room("127.0.0.1", "Remote", port) == OK, "I05n isolated client joins the real room")
	else:
		port = 26000 + randi_range(0, 10000)
		check(session.host("Host", size, port, mode) == OK, "I05n real ENet host starts")
		session.choose(TIM if host_controller else "稻草人", true)
		var git_dir = ProjectSettings.globalize_path("res://.git")
		var log_dir = git_dir.path_join("lan-tests") if DirAccess.dir_exists_absolute(git_dir) else OS.get_temp_dir().path_join("xiaoyuansha-lan-tests")
		DirAccess.make_dir_recursive_absolute(log_dir)
		for i in range(1, size):
			var path = log_dir.path_join("tim-%d-%d.log" % [port, i])
			child_logs.append(path)
			var pick = TIM if (not host_controller and i == 1) else "稻草人"
			var args = PackedStringArray(["--headless", "--disable-render-loop", "--log-file", path, "--path",
				ProjectSettings.globalize_path("res://"), "--script", "res://Test/test_i05_tim_network.gd",
				"--", "--lan-child", "--port=" + str(port), "--players=" + str(size), "--mode=" + mode,
				"--choose-general=" + pick])
			var pid = OS.create_process(OS.get_executable_path(), args)
			check(pid > 0, "I05n independent client process starts")
			if pid > 0:
				children.append(pid)

	var deadline = Time.get_ticks_msec() + 45000
	var game: GameManager
	var hero: Player
	var victim: Player
	while Time.get_ticks_msec() < deadline and not done:
		if not child and game == null and session.members.size() == size and session.members.values().all(func(member): return member.ready):
			if session.begin_match():
				game = session.bridge.game
				var heroes = game.players.filter(func(player): return player.general_name == TIM)
				check(heroes.size() == 1, "I05n real room assigns exactly one chosen Tim Siha")
				if heroes.size() != 1:
					break
				hero = heroes[0]
				victim = game.players[(hero.seat_index + 1) % game.players.size()]
				victim.equip_card_to_slot("armor", CardBase.create(CardData.CardSubType.SILVER_LION))
				check((hero.seat_index == 0) == host_controller and hero.has_tim_breath() and hero.has_tim_penalty()
					and hero.gender == "male" and hero.hp == 4 + hero.identity_max_hp_bonus,
					"I05n real room enables both Tim skills, male gender and correct HP on the chosen seat")
				session._publish_states()
		if game != null:
			var current_token = token(session.bridge.snapshot(hero.seat_index), "惩罚游戏")
			if penalty_token.is_empty() and not current_token.is_empty():
				penalty_token = current_token
				var wrong = session.members.keys().filter(func(peer): return session.members[peer].seat != hero.seat_index)[0]
				check(not session._apply_action(wrong, session.match_id, penalty_token),
					"I05n wrong ENet member cannot trigger Tim Penalty Game token")
			if not penalty_token.is_empty() and victim.tim_equip_nullified:
				check(victim.equipment.get("armor", -1) == CardData.CardSubType.SILVER_LION and victim.effective_armor() == -1,
					"I05n real remote Penalty Game keeps physical equipment while nullifying effective armor")
				check(not session.bridge.submit(hero.seat_index, penalty_token),
					"I05n settled Penalty Game token cannot be replayed")
				done = true
				session._publish_states()
				session.set_process(false)
				for peer in session.members:
					if peer != 1:
						session._remote_notice.rpc_id(peer, "TIM_DONE")
		await create_timer(0.02).timeout
	if not done:
		print("I05n last controls: ", session.latest.get("controls"), " labels: ", session.latest.get("labels"))
	check(done, "I05n real transport completes before the deadline")
	if done and child:
		while not barrier.released and Time.get_ticks_msec() < deadline:
			await create_timer(0.02).timeout
		check(barrier.released, "I05n client receives completion")
	if done and not child:
		var expected = digest(session.latest)
		while acknowledgments.size() < children.size() and Time.get_ticks_msec() < deadline:
			await create_timer(0.02).timeout
		check(acknowledgments.size() == children.size() and acknowledgments.values().all(func(value): return value == expected),
			"I05n all clients agree with the authoritative public state")
		barrier.release_clients.rpc()
	if not child:
		await create_timer(0.5).timeout
		for pid in children:
			if OS.is_process_running(pid):
				OS.kill(pid)
		for path in child_logs:
			var log = FileAccess.get_file_as_string(path)
			check("0 failures" in log and "FAIL " not in log and "SCRIPT ERROR" not in log, "I05n child log is clean")
			if failures > 0:
				print(log.right(2000))
	session.close()
	await process_frame
	print("RESULT: %d asserts, %d failures" % [checks, failures])
	quit(1 if failures else 0)
