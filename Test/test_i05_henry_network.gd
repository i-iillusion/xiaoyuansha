extends SceneTree

const HENRY = "亨利·瑟提"

var session: LanSession
var barrier
var child := false
var host_controller := false
var skill_case := false
var secret_case := false
var choose_henry := false
var mode := ""
var port := 0
var size := 3
var checks := 0
var failures := 0
var done := false
var used_token := ""
var probed_skill_token := ""
var probed_henry_token := ""
var secret_window_probed := false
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
	var labels_text := " | ".join(state.labels)
	if skill_case:
		if state.actor == hero.seat:
			if "有备而来" in labels_text and "选择要获得的技能" in labels_text:
				for prefix in ["1. 弃1个装备位", "4. 弃1个装备位", "5. 弃1个装备位"]:
					var opt_tok = partial_token(state, prefix)
					if not opt_tok.is_empty(): return opt_tok
			if "有备而来" in labels_text and "选择弃置第" in labels_text:
				var slot_tok = partial_token(state, "装备位")
				if not slot_tok.is_empty(): return slot_tok
			if "沙场豪情" in labels_text and "选择交换方向" in labels_text:
				var dir_tok = partial_token(state, "体力上限 → 装备栏")
				if not dir_tok.is_empty(): return dir_tok
			if "沙场豪情" in labels_text and "选择交换数量" in labels_text:
				var k_tok = partial_token(state, "1 点体力上限")
				if not k_tok.is_empty(): return k_tok
			if state.phase == TurnManager.Phase.PLAY and state.turn == hero.seat:
				var henry_info: Dictionary = hero.get("henry", {})
				var slots: int = int(henry_info.get("slots", 0))
				var hskills: Array = henry_info.get("skills", [])
				var tanwei: bool = bool(henry_info.get("tanwei", false))
				if tanwei and slots == 0 and hskills.has("屈人之威") and not hskills.has("屈人之威·升"):
					var hq_tok = token(state, "沙场豪情")
					if not hq_tok.is_empty(): return hq_tok
				var yb_tok = token(state, "有备而来")
				if not yb_tok.is_empty() and (hskills.size() < 2 or (tanwei and slots >= 1 and not hskills.has("屈人之威·升"))):
					if not hskills.is_empty() or yb_tok == probed_henry_token:
						return yb_tok
	elif not secret_case:
		if state.actor == hero.seat:
			if "沙场豪情" in labels_text and "选择交换方向" in labels_text:
				var dir_tok = partial_token(state, "装备栏 → 体力上限")
				if not dir_tok.is_empty(): return dir_tok
			if "沙场豪情" in labels_text and "选择交换数量" in labels_text:
				var k_tok = partial_token(state, "1 装备栏")
				if not k_tok.is_empty(): return k_tok
			if state.phase == TurnManager.Phase.PLAY and state.turn == hero.seat:
				var hq_tok = token(state, "沙场豪情")
				if not hq_tok.is_empty() and (host_controller or hq_tok == probed_henry_token):
					return hq_tok
	for label in ["声明成为主公", "不响应", "放弃", "放弃（受伤害）", "自动选牌"]:
		var selected = token(state, label)
		if not selected.is_empty():
			return selected
	var cancel_tok = token(state, "取消")
	if not cancel_tok.is_empty() and state.labels.any(func(line): return "是否" in line):
		return cancel_tok
	if state.phase == TurnManager.Phase.PLAY and state.turn == state.actor and state.turn != hero.seat:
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
		"I05s only Henry's peer receives and can submit %s" % label)
	var hero_peer = peer_for_seat(hero.seat_index)
	if hero_peer != 1:
		session._remote_notice.rpc_id(hero_peer, "HENRY_PROBED:" + tok)

func on_state(state: Dictionary):
	if done:
		return
	var found = state.get("players", []).filter(func(row): return row.general == HENRY)
	if found.size() != 1:
		return
	var hero: Dictionary = found[0]
	if secret_case and state.status == "【强首裂颅】请选择是否出杀":
		if child and secret_window_probed and int(state.actor) != int(hero.seat):
			for control in state.controls:
				if "打出【杀】" in control.text and control.id != used_token:
					used_token = control.id
					session.act.call_deferred(control.id)
					break
		return
	if state.owner != state.actor:
		return
	if not child and host_controller and not skill_case and state.actor == hero.seat:
		var htok = token(state, "沙场豪情")
		if not htok.is_empty() and probed_skill_token.is_empty():
			probed_skill_token = htok
			var wrong_seat = (hero.seat + 1) % state.players.size()
			var wrong_peer = peer_for_seat(wrong_seat)
			check(not session._apply_action(wrong_peer, session.match_id, htok),
				"I05s remote member cannot submit host Henry haoqing token")
	var selected = response(state, hero)
	if not selected.is_empty() and selected != used_token:
		used_token = selected
		session.act.call_deferred(selected)

func digest(state: Dictionary) -> String:
	var public_rows = state.players.map(func(row): return [
		row.general, row.hp, row.max_hp, row.hand_count,
		row.get("equipment", {}), row.get("henry", {})
	])
	return var_to_str([public_rows, state.turn, state.phase, state.owner]).sha256_text()

func finish_match() -> void:
	done = true
	session._publish_states()
	session.set_process(false)
	for peer in session.members:
		if peer != 1:
			session._remote_notice.rpc_id(peer, "HENRY_DONE")

func run():
	for arg in OS.get_cmdline_user_args():
		if arg == "--lan-child": child = true
		if arg == "--host-controller": host_controller = true
		if arg == "--skill-case": skill_case = true
		if arg == "--secret-case": secret_case = true
		if arg == "--choose-henry": choose_henry = true
		if arg.begins_with("--mode="): mode = arg.trim_prefix("--mode=")
		if arg.begins_with("--port="): port = int(arg.trim_prefix("--port="))
		if arg.begins_with("--players="): size = int(arg.trim_prefix("--players="))
	if (skill_case or secret_case) and (size != 3 or host_controller):
		push_error("--skill-case requires a three-player room with a remote Henry")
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
			if message == "HENRY_SECRET_PROBED":
				secret_window_probed = true
				on_state(session.latest)
				return
			if message.begins_with("HENRY_PROBED:"):
				probed_henry_token = message.trim_prefix("HENRY_PROBED:")
				on_state(session.latest)
				return
			if message != "HENRY_DONE":
				return
			done = true
			barrier.report.rpc_id(1, digest(session.latest)))
		session.lobby_changed.connect(func(state):
			if state.is_empty() or state.playing:
				return
			for member in state.members:
				if member.peer == session.multiplayer.get_unique_id() and not member.ready:
					session.choose(HENRY if choose_henry else "稻草人", true))
		check(session.join_room("127.0.0.1", "Remote", port) == OK, "I05s isolated client joins real room")
	else:
		port = 26000 + randi_range(0, 10000)
		check(session.host("Host", size, port, mode) == OK, "I05s real ENet host starts")
		session.choose(HENRY if host_controller else "稻草人", true)
		var git_dir = ProjectSettings.globalize_path("res://.git")
		var log_dir = git_dir.path_join("lan-tests") if DirAccess.dir_exists_absolute(git_dir) else OS.get_temp_dir().path_join("xiaoyuansha-lan-tests")
		DirAccess.make_dir_recursive_absolute(log_dir)
		for i in range(1, size):
			var path = log_dir.path_join("henry-%d-%d.log" % [port, i])
			child_logs.append(path)
			var args = PackedStringArray(["--headless", "--disable-render-loop", "--log-file", path, "--path",
				ProjectSettings.globalize_path("res://"), "--script", "res://Test/test_i05_henry_network.gd",
				"--", "--lan-child", "--port=" + str(port), "--players=" + str(size), "--mode=" + mode])
			if i == 1 and not host_controller: args.append("--choose-henry")
			if skill_case: args.append("--skill-case")
			if secret_case: args.append("--secret-case")
			var pid = OS.create_process(OS.get_executable_path(), args)
			check(pid > 0, "I05s independent client process starts")
			if pid > 0:
				children.append(pid)

	var deadline = Time.get_ticks_msec() + 45000
	var game: GameManager
	var hero: Player
	var init_max_hp := 0
	var init_hand := 0
	var skill_case_configured := false
	var secret_started := false
	var secret_probed := false
	var host_declined := false
	var host_before := 0
	while Time.get_ticks_msec() < deadline and not done:
		if not child and game == null and session.members.size() == size and session.members.values().all(func(member): return member.ready):
			if session.begin_match():
				game = session.bridge.game
				var heroes = game.players.filter(func(player): return player.general_name == HENRY)
				check(heroes.size() == 1, "I05s real room assigns exactly one chosen Henry")
				if heroes.size() != 1:
					break
				hero = heroes[0]
				init_max_hp = 4 + hero.identity_max_hp_bonus
				init_hand = hero.hand_size()
				check((hero.seat_index == 0) == host_controller and hero.has_henry_haoqing()
					and hero.has_henry_youbei() and hero.henry_universal_slots_active
					and hero.henry_equip_slot_count == 6
					and hero.gender == "male" and hero.hp == init_max_hp,
					"I05s real room enables Henry skills, 6 universal slots, male gender and correct HP")
				if skill_case and not skill_case_configured:
					skill_case_configured = true
					hero.henry_equip_slot_count = 2
				session._publish_states()
		if game != null and secret_case:
			var host_player: Player = game.players[0]
			var remote_player: Player = game.players[2 if hero.seat_index == 1 else 1]
			if not secret_started and game._can_use_play_skill(hero):
				secret_started = true
				host_before = host_player.hp
				hero.clear_hand_silent()
				host_player.hand.assign([CardBase.create(CardData.CardSubType.STRIKE)])
				remote_player.hand.assign([CardBase.create(CardData.CardSubType.STRIKE)])
				hero.henry_skills.assign(["强首裂颅"])
				game._perform_henry_qiangshou.call_deferred(hero, [host_player, remote_player])
			if secret_started and not game._henry_secret_strikes.is_empty():
				var host_options: Array = session.bridge.snapshot(0).controls
				var remote_options: Array = session.bridge.snapshot(remote_player.seat_index).controls
				if not secret_probed and host_options.size() == 2 and remote_options.size() == 2:
					secret_probed = true
					check(session.bridge.snapshot(hero.seat_index).controls.is_empty()
						and not session._apply_action(1, session.match_id, remote_options[0].id),
						"Both seats can answer, with no controls for Henry and no cross-seat token reuse")
					session._publish_states()
				session._remote_notice.rpc_id(peer_for_seat(remote_player.seat_index), "HENRY_SECRET_PROBED")
				if secret_probed and not host_declined and remote_options.is_empty() and host_options.size() == 2:
					check(remote_player.hand_size() == 1 and host_player.hp == host_before,
						"Remote first reply remains private and unpaid until the host answers")
					host_declined = session._apply_action(1, session.match_id, host_options[1].id)
			if host_declined and game._henry_secret_strikes.is_empty() and host_player.hp == host_before - 2:
				check(remote_player.hand_size() == 2 and host_player.hand_size() == 1,
					"Independent clients settle the one-strike branch exactly once")
				finish_match()
		elif game != null and skill_case:
			probe_skill_token(hero, "有备而来")
			if hero.henry_tanwei_active and hero.henry_skills == ["叹为观止", "屈人之威·升"] \
					and hero.max_hp == init_max_hp - 1 and hero.hp == init_max_hp - 1 \
					and hero.henry_equip_slot_count == 0 and hero.hand_size() >= init_hand + 2:
				check(not probed_skill_token.is_empty() and not session.bridge.submit(hero.seat_index, probed_skill_token),
					"I05s settled Youbei token cannot be replayed")
				finish_match()
		elif game != null:
			if not host_controller:
				probe_skill_token(hero, "沙场豪情")
			if hero.henry_equip_slot_count == 5 and hero.max_hp == init_max_hp + 1 and hero.hp == init_max_hp:
				check(not probed_skill_token.is_empty() and not session.bridge.submit(hero.seat_index, probed_skill_token),
					"I05s settled Haoqing token cannot be replayed")
				finish_match()
		await create_timer(0.02).timeout
	if not done:
		print("I05s last controls: ", session.latest.get("controls"), " labels: ", session.latest.get("labels"))
	check(done, "I05s real transport completes before the deadline")
	if done and child:
		while not barrier.released and Time.get_ticks_msec() < deadline:
			await create_timer(0.02).timeout
		check(barrier.released, "I05s client receives completion")
	if done and not child:
		var expected = digest(session.latest)
		while acknowledgments.size() < children.size() and Time.get_ticks_msec() < deadline:
			await create_timer(0.02).timeout
		check(acknowledgments.size() == children.size() and acknowledgments.values().all(func(value): return value == expected),
			"I05s all clients agree with authoritative public state and henry state")
		barrier.release_clients.rpc()
	if not child:
		await create_timer(0.5).timeout
		for pid in children:
			if OS.is_process_running(pid):
				OS.kill(pid)
		for path in child_logs:
			var log = FileAccess.get_file_as_string(path)
			check("0 failures" in log and "FAIL " not in log and "SCRIPT ERROR" not in log, "I05s child log is clean")
			if failures > 0:
				print(log.right(2000))
	session.close()
	await process_frame
	print("%sRESULT: %d asserts, %d failures" % ["CLIENT " if child else "", checks, failures])
	quit(1 if failures else 0)
