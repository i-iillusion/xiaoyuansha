extends SceneTree

const JACK_BIRD = "杰克·伯德"

var session: LanSession
var barrier
var child := false
var host_controller := false
var math_case := false
var choose_jack_bird := false
var mode := ""
var port := 0
var size := 3
var checks := 0
var failures := 0
var done := false
var used_token := ""
var probed_skill_token := ""
var probed_jb_token := ""
var dismantle_done := false
var dropped_cards: Array = []
var kept_card: CardBase = null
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

func response(state: Dictionary, hero: Dictionary) -> String:
	if math_case:
		if not child and state.actor == 0:
			if state.labels.any(func(line): return "防拆" in line):
				for label in ["乘方", "加法"]:
					var pick = token(state, label)
					if not pick.is_empty(): return pick
			var equip_slot = partial_token(state, "坐骑5：")
			if not equip_slot.is_empty(): return equip_slot
			var equip_zone = partial_token(state, "装备牌（")
			if not equip_zone.is_empty(): return equip_zone
			if bool(state.get("targeting", false)):
				for label in ["确定", "确认", "确认目标", "是"]:
					var ok_tok = token(state, label)
					if not ok_tok.is_empty(): return ok_tok
				var t_tok = str(state.targets.get(str(hero.seat), ""))
				if not t_tok.is_empty(): return t_tok
			if not dismantle_done and state.phase == TurnManager.Phase.PLAY and state.turn == 0:
				for label in ["过河拆桥", "普通锦囊", "锦囊牌", "出牌"]:
					var play_tok = token(state, label)
					if not play_tok.is_empty(): return play_tok
		elif state.actor == hero.seat:
			if state.labels.any(func(line): return "血之计算" in line):
				for label in ["加法", "除法", "开方"]:
					var b_pick = token(state, label)
					if not b_pick.is_empty(): return b_pick
			if state.phase == TurnManager.Phase.PLAY and state.turn == hero.seat:
				var blood_tok = token(state, "血之计算")
				if not blood_tok.is_empty() and blood_tok == probed_jb_token:
					return blood_tok
	else:
		if state.actor == hero.seat:
			if state.labels.any(func(line): return "选择计算种类" in line):
				var kind_tok = token(state, "加法")
				if not kind_tok.is_empty(): return kind_tok
			var confirm_discard = token(state, "确认弃牌")
			if not confirm_discard.is_empty():
				return confirm_discard
			for action in state.controls:
				if action.toggle and not action.pressed and not action.disabled:
					return action.id
			if state.phase == TurnManager.Phase.PLAY and state.turn == hero.seat:
				var calc_tok = token(state, "数学计算")
				if not calc_tok.is_empty() and (host_controller or calc_tok == probed_jb_token):
					return calc_tok
	for label in ["声明成为主公", "不响应", "放弃", "放弃（受伤害）", "自动选牌"]:
		var selected = token(state, label)
		if not selected.is_empty():
			return selected
	var cancel_tok = token(state, "取消")
	if not cancel_tok.is_empty() and state.labels.any(func(line): return "是否" in line):
		return cancel_tok
	if state.phase == TurnManager.Phase.PLAY and state.turn == state.actor and state.turn != hero.seat:
		if not math_case or state.turn != 0 or dismantle_done:
			var end_tok = token(state, "结束出牌")
			if not end_tok.is_empty():
				return end_tok
	return ""

func peer_for_seat(seat: int) -> int:
	for peer in session.members:
		if session.members[peer].seat == seat:
			return peer
	return 0

func probe_skill_token(hero: Player, label: String) -> void:
	if not probed_skill_token.is_empty():
		return
	var view = session.bridge.snapshot(hero.seat_index)
	var tok = token(view, label)
	if tok.is_empty():
		return
	probed_skill_token = tok
	var wrong_seat = (hero.seat_index + 1) % session.bridge.game.players.size()
	var wrong_view = session.bridge.snapshot(wrong_seat)
	var wrong_peer = peer_for_seat(wrong_seat)
	check(view.owner == hero.seat_index and wrong_view.controls.is_empty()
		and not session._apply_action(wrong_peer, session.match_id, tok),
		"I05q only Jack Bird's peer receives and can submit %s" % label)
	var hero_peer = peer_for_seat(hero.seat_index)
	if hero_peer != 1:
		session._remote_notice.rpc_id(hero_peer, "JB_PROBED:" + tok)

func on_state(state: Dictionary):
	if done:
		return
	var found = state.get("players", []).filter(func(row): return row.general == JACK_BIRD)
	if found.size() != 1:
		return
	var hero: Dictionary = found[0]
	if not child and math_case:
		var enchants: Array = hero.get("mount_enchants", {}).get("mount_5", [])
		if enchants == ["乘法"]:
			dismantle_done = true
	if state.owner != state.actor:
		return
	if not child and host_controller and not math_case and state.actor == hero.seat:
		var htok = token(state, "数学计算")
		if not htok.is_empty() and probed_skill_token.is_empty():
			probed_skill_token = htok
			var wrong_seat = (hero.seat + 1) % state.players.size()
			var wrong_peer = peer_for_seat(wrong_seat)
			check(not session._apply_action(wrong_peer, session.match_id, htok),
				"I05q remote member cannot submit host Jack Bird calc token")
	var selected = response(state, hero)
	if not selected.is_empty() and selected != used_token:
		used_token = selected
		session.act.call_deferred(selected)

func digest(state: Dictionary) -> String:
	var public_rows = state.players.map(func(row): return [
		row.general, row.hp, row.max_hp, row.hand_count,
		row.get("equipment", {}), row.get("jack_bird_sqrt2", false), row.get("mount_enchants", {})
	])
	return var_to_str([public_rows, state.turn, state.phase, state.owner]).sha256_text()

func finish_match() -> void:
	done = true
	session._publish_states()
	session.set_process(false)
	for peer in session.members:
		if peer != 1:
			session._remote_notice.rpc_id(peer, "JB_DONE")

func run():
	for arg in OS.get_cmdline_user_args():
		if arg == "--lan-child": child = true
		if arg == "--host-controller": host_controller = true
		if arg == "--math-case": math_case = true
		if arg == "--choose-jack-bird": choose_jack_bird = true
		if arg.begins_with("--mode="): mode = arg.trim_prefix("--mode=")
		if arg.begins_with("--port="): port = int(arg.trim_prefix("--port="))
		if arg.begins_with("--players="): size = int(arg.trim_prefix("--players="))
	if math_case and (size != 3 or host_controller):
		push_error("--math-case requires a three-player room with a remote Jack Bird")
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
			if message.begins_with("JB_PROBED:"):
				probed_jb_token = message.trim_prefix("JB_PROBED:")
				on_state(session.latest)
				return
			if message != "JB_DONE":
				return
			done = true
			barrier.report.rpc_id(1, digest(session.latest)))
		session.lobby_changed.connect(func(state):
			if state.is_empty() or state.playing:
				return
			for member in state.members:
				if member.peer == session.multiplayer.get_unique_id() and not member.ready:
					session.choose(JACK_BIRD if choose_jack_bird else "稻草人", true))
		check(session.join_room("127.0.0.1", "Remote", port) == OK, "I05q isolated client joins real room")
	else:
		port = 26000 + randi_range(0, 10000)
		check(session.host("Host", size, port, mode) == OK, "I05q real ENet host starts")
		session.choose(JACK_BIRD if host_controller else "稻草人", true)
		var git_dir = ProjectSettings.globalize_path("res://.git")
		var log_dir = git_dir.path_join("lan-tests") if DirAccess.dir_exists_absolute(git_dir) else OS.get_temp_dir().path_join("xiaoyuansha-lan-tests")
		DirAccess.make_dir_recursive_absolute(log_dir)
		for i in range(1, size):
			var path = log_dir.path_join("jb-%d-%d.log" % [port, i])
			child_logs.append(path)
			var args = PackedStringArray(["--headless", "--disable-render-loop", "--log-file", path, "--path",
				ProjectSettings.globalize_path("res://"), "--script", "res://Test/test_i05_jack_bird_network.gd",
				"--", "--lan-child", "--port=" + str(port), "--players=" + str(size), "--mode=" + mode])
			if i == 1 and not host_controller: args.append("--choose-jack-bird")
			if math_case: args.append("--math-case")
			var pid = OS.create_process(OS.get_executable_path(), args)
			check(pid > 0, "I05q independent client process starts")
			if pid > 0:
				children.append(pid)

	var deadline = Time.get_ticks_msec() + 45000
	var game: GameManager
	var hero: Player
	while Time.get_ticks_msec() < deadline and not done:
		if not child and game == null and session.members.size() == size and session.members.values().all(func(member): return member.ready):
			if session.begin_match():
				game = session.bridge.game
				var heroes = game.players.filter(func(player): return player.general_name == JACK_BIRD)
				check(heroes.size() == 1, "I05q real room assigns exactly one chosen Jack Bird")
				if heroes.size() != 1:
					break
				hero = heroes[0]
				check((hero.seat_index == 0) == host_controller and hero.has_jack_bird_fear()
					and hero.has_jack_bird_math_rep() and hero.has_jack_bird_calc() and hero.has_jack_bird_blood()
					and hero.gender == "male" and hero.hp == 4 + hero.identity_max_hp_bonus,
					"I05q real room enables all four Jack Bird skills, male gender and correct HP on chosen seat")
				var mount = CardBase.create(CardData.CardSubType.MOUNT_PLUS)
				hero.equip_card_to_slot("mount_5", mount)
				if math_case:
					var c1 = CardBase.create(CardData.CardSubType.STRIKE)
					var c2 = CardBase.create(CardData.CardSubType.DODGE)
					var c3 = CardBase.create(CardData.CardSubType.PEACH)
					mount.add_math_enchant("加法", [c1])
					mount.add_math_enchant("乘法", [c2])
					mount.add_math_enchant("乘方", [c3])
					dropped_cards = [c1, c3]
					kept_card = c2
				session._publish_states()
		if game != null and math_case:
			var m5 := hero.get_equipment_card("mount_5", false)
			if m5 != null and m5.math_enchant_types() == ["乘法"]:
				dismantle_done = true
			probe_skill_token(hero, "血之计算")
			if dismantle_done and m5 != null and m5.math_enchant_types() == ["乘法", "加法", "除法", "开方"] and hero.max_hp == 3 and hero.hp == 3:
				check(game.deck._discard.has(dropped_cards[0]) and game.deck._discard.has(dropped_cards[1])
					and not game.deck._discard.has(kept_card),
					"I05q Dismantle shield keeps mount_5 and discards exact chosen physical cards")
				check(not probed_skill_token.is_empty() and not session.bridge.submit(hero.seat_index, probed_skill_token),
					"I05q settled Blood Calc token cannot be replayed")
				finish_match()
		elif game != null:
			if not host_controller:
				probe_skill_token(hero, "数学计算")
			var m5 := hero.get_equipment_card("mount_5", false)
			if m5 != null and m5.has_math_enchant("加法"):
				check(hero.hand_size() == 5 and not game.deck._discard.has(m5),
					"I05q Math Calc consumes 1 hand card onto mount_5 over real ENet")
				check(not probed_skill_token.is_empty() and not session.bridge.submit(hero.seat_index, probed_skill_token),
					"I05q settled Math Calc token cannot be replayed")
				finish_match()
		await create_timer(0.02).timeout
	if not done:
		print("I05q last controls: ", session.latest.get("controls"), " labels: ", session.latest.get("labels"))
	check(done, "I05q real transport completes before the deadline")
	if done and child:
		while not barrier.released and Time.get_ticks_msec() < deadline:
			await create_timer(0.02).timeout
		check(barrier.released, "I05q client receives completion")
	if done and not child:
		var expected = digest(session.latest)
		while acknowledgments.size() < children.size() and Time.get_ticks_msec() < deadline:
			await create_timer(0.02).timeout
		check(acknowledgments.size() == children.size() and acknowledgments.values().all(func(value): return value == expected),
			"I05q all clients agree with authoritative public state and mount_enchants")
		barrier.release_clients.rpc()
	if not child:
		await create_timer(0.5).timeout
		for pid in children:
			if OS.is_process_running(pid):
				OS.kill(pid)
		for path in child_logs:
			var log = FileAccess.get_file_as_string(path)
			check("0 failures" in log and "FAIL " not in log and "SCRIPT ERROR" not in log, "I05q child log is clean")
			if failures > 0:
				print(log.right(2000))
	session.close()
	await process_frame
	print("%sRESULT: %d asserts, %d failures" % ["CLIENT " if child else "", checks, failures])
	quit(1 if failures else 0)
