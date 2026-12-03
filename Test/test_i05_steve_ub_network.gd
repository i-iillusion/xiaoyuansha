extends SceneTree

const STEVE = "史蒂夫·UB"
const MAX = "麦克斯·欧尼斯特"

var session: LanSession
var barrier
var child := false
var host_controller := false
var review_case := false
var probed_review_token := ""
var choose_general := "稻草人"
var mode := ""
var port := 0
var size := 3
var checks := 0
var failures := 0
var done := false
var used_token := ""
var probed_steve_token := ""
var wine_play_started := false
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

func response(state: Dictionary, hero: Dictionary, target: Dictionary) -> String:
	var actor_row: Dictionary = state.players[state.actor]
	if state.actor == hero.seat and not review_case:
		if state.labels.any(func(line): return "是否发动【烂忠厚】" in line):
			return token(state, "确认")
		if state.labels.any(func(line): return "先点击其他角色头像" in line):
			var draw = token(state, "摸牌")
			return draw if not draw.is_empty() else str(state.targets.get(str(target.seat), ""))
	elif str(actor_row.get("general", "")) == MAX:
		if state.labels.any(func(line): return "是否发动【烂忠厚】" in line):
			return token(state, "确认")
		if state.labels.any(func(line): return "先点击其他角色头像" in line):
			var draw = token(state, "摸牌")
			return draw if not draw.is_empty() else str(state.targets.get(str(target.seat), ""))
	for label in ["声明成为主公", "不响应", "放弃", "自动选牌", "确认弃牌", "结束出牌"]:
		var selected = token(state, label)
		if not selected.is_empty():
			return selected
	var cancel_tok = token(state, "取消")
	if not cancel_tok.is_empty() and state.labels.any(func(line): return "是否" in line):
		return cancel_tok
	return ""

func peer_for_seat(seat: int) -> int:
	for peer in session.members:
		if session.members[peer].seat == seat:
			return peer
	return 0

func on_state(state: Dictionary):
	if done:
		return
	var found = state.get("players", []).filter(func(row): return row.general == STEVE)
	if found.size() != 1:
		return
	var hero: Dictionary = found[0]
	if review_case:
		if state.owner != state.actor:
			return
		if state.actor == hero.seat:
			var rev_tok = token(state, "复习并使用")
			if not rev_tok.is_empty():
				if rev_tok == probed_review_token and rev_tok != used_token:
					used_token = rev_tok
					session.act.call_deferred(rev_tok)
				return
			for label in ["桃", "基本牌", "出牌"]:
				var action_tok = token(state, label)
				if not action_tok.is_empty() and action_tok != used_token:
					used_token = action_tok
					session.act.call_deferred(action_tok)
					return
			return
		elif not child and state.actor == 0:
			if state.labels.any(func(line): return "是否发动【烂忠厚】" in line):
				var conf = token(state, "确认")
				if not conf.is_empty() and conf != used_token:
					used_token = conf
					session.act.call_deferred(conf)
				return
			if state.labels.any(func(line): return "先点击其他角色头像" in line):
				var play_tok = token(state, "出牌")
				var grant_tok = play_tok if not play_tok.is_empty() else str(state.targets.get(str(hero.seat), ""))
				if not grant_tok.is_empty() and grant_tok != used_token:
					used_token = grant_tok
					session.act.call_deferred(grant_tok)
				return
		return
	if state.owner != state.actor:
		return
	var other_targets = state.players.filter(func(row): return row.seat != hero.seat and row.general == "稻草人")
	var victim: Dictionary = other_targets[0] if not other_targets.is_empty() else state.players[0]
	if host_controller and not child and state.actor == hero.seat \
			and probed_steve_token.is_empty() \
			and state.labels.any(func(line): return "是否发动【烂忠厚】" in line):
		return
	var selected = response(state, hero, victim)
	if not selected.is_empty() and selected != used_token:
		used_token = selected
		session.act.call_deferred(selected)

func digest(state: Dictionary) -> String:
	var public_rows = state.players.map(func(row): return [
		row.general, row.hp, row.hand_count, row.get("wine", 0),
		row.get("steve", {}).get("learned", ""), row.get("steve", {}).get("review_round", -1)
	])
	return var_to_str([public_rows, state.turn, state.phase, state.owner]).sha256_text()

func finish_match() -> void:
	done = true
	session._publish_states()
	session.set_process(false)
	for peer in session.members:
		if peer != 1:
			session._remote_notice.rpc_id(peer, "STEVE_DONE")

func run():
	for arg in OS.get_cmdline_user_args():
		if arg == "--lan-child": child = true
		if arg == "--host-controller": host_controller = true
		if arg == "--review-case": review_case = true
		if arg.begins_with("--choose-general="): choose_general = arg.trim_prefix("--choose-general=")
		if arg.begins_with("--mode="): mode = arg.trim_prefix("--mode=")
		if arg.begins_with("--port="): port = int(arg.trim_prefix("--port="))
		if arg.begins_with("--players="): size = int(arg.trim_prefix("--players="))
	if review_case and (size != 3 or host_controller):
		push_error("--review-case requires a three-player room with a remote Steve UB")
		quit(1)
		return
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
			if review_case and message.begins_with("STEVE_PROBED:"):
				probed_review_token = message.trim_prefix("STEVE_PROBED:")
				on_state(session.latest)
				return
			if message != "STEVE_DONE":
				return
			done = true
			barrier.report.rpc_id(1, digest(session.latest)))
		session.lobby_changed.connect(func(state):
			if state.is_empty() or state.playing:
				return
			for member in state.members:
				if member.peer == session.multiplayer.get_unique_id() and not member.ready:
					session.choose(choose_general, true))
		check(session.join_room("127.0.0.1", "Remote", port) == OK, "I05o isolated client joins the real room")
	else:
		port = 27000 + randi_range(0, 10000)
		check(session.host("Host", size, port, mode) == OK, "I05o real ENet host starts")
		var host_pick = STEVE if host_controller else MAX
		session.choose(host_pick, true)
		var git_dir = ProjectSettings.globalize_path("res://.git")
		var log_dir = git_dir.path_join("lan-tests") if DirAccess.dir_exists_absolute(git_dir) else OS.get_temp_dir().path_join("xiaoyuansha-lan-tests")
		DirAccess.make_dir_recursive_absolute(log_dir)
		for i in range(1, size):
			var path = log_dir.path_join("steve-%d-%d.log" % [port, i])
			child_logs.append(path)
			var pick := "稻草人"
			if review_case:
				pick = STEVE if i == 1 else "稻草人"
			elif host_controller:
				pick = MAX if i == 1 else "稻草人"
			else:
				pick = STEVE if i == 1 else "稻草人"
			var args = PackedStringArray(["--headless", "--disable-render-loop", "--log-file", path, "--path",
				ProjectSettings.globalize_path("res://"), "--script", "res://Test/test_i05_steve_ub_network.gd",
				"--", "--lan-child", "--port=" + str(port), "--players=" + str(size), "--mode=" + mode,
				"--choose-general=" + pick])
			if review_case: args.append("--review-case")
			var pid = OS.create_process(OS.get_executable_path(), args)
			check(pid > 0, "I05o independent client process starts")
			if pid > 0:
				children.append(pid)

	var deadline = Time.get_ticks_msec() + 45000
	var game: GameManager
	var hero: Player
	var max_owner: Player
	var granted_draw_target: Player
	var learned_seen := false
	while Time.get_ticks_msec() < deadline and not done:
		if not child and game == null and session.members.size() == size and session.members.values().all(func(member): return member.ready):
			if session.begin_match():
				game = session.bridge.game
				var heroes = game.players.filter(func(player): return player.general_name == STEVE)
				check(heroes.size() == 1, "I05o real room assigns exactly one chosen Steve UB")
				if heroes.size() != 1:
					break
				hero = heroes[0]
				check((hero.seat_index == 0) == host_controller and hero.steve_learning_enabled and hero.has_steve_learning()
					and hero.gender == "male" and hero.hp == 4 + hero.identity_max_hp_bonus,
					"I05o real room enables Steve learning, male gender and correct HP on the chosen seat")
				if review_case:
					hero.hp = 2
					hero.hand.clear()
					hero.hand.append(CardBase.create(CardData.CardSubType.PEACH))
				else:
					max_owner = game.players.filter(func(player): return player.general_name == MAX)[0]
					granted_draw_target = game.players.filter(func(player): return player.general_name == "稻草人")[0]
				session._publish_states()
		if game != null and review_case:
			var view = session.bridge.snapshot(hero.seat_index)
			var rev_tok = token(view, "复习并使用")
			if probed_steve_token.is_empty() and not rev_tok.is_empty():
				probed_steve_token = rev_tok
				var wrong_peer = peer_for_seat(0)
				check(view.owner == hero.seat_index and session.bridge.snapshot(0).controls.is_empty()
					and not session._apply_action(wrong_peer, session.match_id, rev_tok),
					"I05o only remote Steve receives and can submit Review prompt token")
				session._remote_notice.rpc_id(peer_for_seat(hero.seat_index), "STEVE_PROBED:" + rev_tok)
			if not probed_steve_token.is_empty() and hero.hp == 4 and hero.steve_review_round > 0:
				var hero_peer = peer_for_seat(hero.seat_index)
				check(not session._apply_action(hero_peer, session.match_id, probed_steve_token),
					"I05o settled Review token cannot be replayed")
				finish_match()
		elif game != null:
			if hero.steve_learned_skill == "烂忠厚":
				learned_seen = true
				var confirm_tok = token(session.bridge.snapshot(hero.seat_index), "确认")
				if not confirm_tok.is_empty() and probed_steve_token.is_empty():
					probed_steve_token = confirm_tok
					var wrong = session.members.keys().filter(func(peer): return session.members[peer].seat != hero.seat_index)[0]
					check(not session._apply_action(wrong, session.match_id, confirm_tok),
						"I05o wrong ENet member cannot submit Steve borrowed skill token")
					if host_controller:
						on_state(session.bridge.snapshot(hero.seat_index))
			if learned_seen and not probed_steve_token.is_empty() \
					and game.turn_manager.current_player_idx == hero.seat_index \
					and game.turn_manager.current_phase == TurnManager.Phase.PLAY:
				var hero_peer = peer_for_seat(hero.seat_index)
				check(not session._apply_action(hero_peer, session.match_id, probed_steve_token),
					"I05o settled Steve borrowed skill token cannot be replayed")
				finish_match()
		await create_timer(0.02).timeout
	if not done:
		print("I05o last controls: ", session.latest.get("controls"), " labels: ", session.latest.get("labels"))
	check(done, "I05o real transport completes before the deadline")
	if done and child:
		while not barrier.released and Time.get_ticks_msec() < deadline:
			await create_timer(0.02).timeout
		check(barrier.released, "I05o client receives completion")
	if done and not child:
		var expected = digest(session.latest)
		while acknowledgments.size() < children.size() and Time.get_ticks_msec() < deadline:
			await create_timer(0.02).timeout
		check(acknowledgments.size() == children.size() and acknowledgments.values().all(func(value): return value == expected),
			"I05o all clients agree with the authoritative public state")
		barrier.release_clients.rpc()
	if not child:
		await create_timer(0.5).timeout
		for pid in children:
			if OS.is_process_running(pid):
				OS.kill(pid)
		for path in child_logs:
			var log = FileAccess.get_file_as_string(path)
			check("0 failures" in log and "FAIL " not in log and "SCRIPT ERROR" not in log, "I05o child log is clean")
			if failures > 0:
				print(log.right(2000))
	session.close()
	await process_frame
	print("%sRESULT: %d asserts, %d failures" % ["CLIENT " if child else "", checks, failures])
	quit(1 if failures else 0)
