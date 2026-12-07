extends SceneTree

const TOM = Player.TOM_GENERAL
const DONE = "I05T_DONE"
const PROBED = "I05T_PROBED:"

var checks := 0
var failures := 0
var session: LanSession
var child := false
var host_tom := false
var select_tom := false
var player_count := 3
var mode := GameModes.FREE_FOR_ALL
var port := 0
var done := false
var children: Array[int] = []
var child_logs: Array[String] = []
var last_token := ""
var allowed_token := ""
var acknowledged := {}
var barrier: Node

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: " + label)

func token(state: Dictionary, label: String) -> String:
	for control in state.get("controls", []):
		if control.text == label and not control.get("disabled", false):
			return control.id
	return ""

func digest(state: Dictionary) -> String:
	var rows: Array = state.get("players", []).map(func(row):
		return [row.general, row.hp, row.max_hp, row.hand_count, row.get("tom_form", "")])
	return var_to_str([rows, state.get("turn"), state.get("phase"), state.get("owner")]).sha256_text()

func tom_response(state: Dictionary) -> String:
	var tom_rows: Array = state.get("players", []).filter(func(row): return row.general == TOM)
	if tom_rows.size() != 1 or int(state.get("actor", -1)) != int(tom_rows[0].seat):
		return ""
	if tom_rows[0].tom_form == "front":
		return token(state, "发动")
	var activate := token(state, Player.TOM_PENGYU)
	if not activate.is_empty(): return activate
	return token(state, "Host" if not host_tom else "Remote1")

func observe(state: Dictionary) -> void:
	if done or not child: return
	var response := tom_response(state)
	if response == token(state, "发动") or response == token(state, Player.TOM_PENGYU):
		if response != allowed_token: return
	if not response.is_empty() and response != last_token:
		last_token = response
		session.act.call_deferred(response)

func member_for(seat: int) -> int:
	for peer in session.members:
		if int(session.members[peer].seat) == seat: return peer
	return 0

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--lan-child": child = true
		if arg == "--host-controller": host_tom = true
		if arg == "--select-tom": select_tom = true
		if arg.begins_with("--players="): player_count = int(arg.trim_prefix("--players="))
		if arg.begins_with("--mode="): mode = arg.trim_prefix("--mode=")
		if arg.begins_with("--port="): port = int(arg.trim_prefix("--port="))
	var tom_seat := 0 if host_tom else 1
	var source_seat := 1 if host_tom else 0
	session = LanSession.new()
	session.name = "Session"
	root.add_child(session)
	barrier = preload("res://Test/lan_simba_barrier.gd").new()
	barrier.name = "CompletionBarrier"
	session.add_child(barrier)
	barrier.reported.connect(func(peer, value): acknowledged[peer] = value)
	session.state_received.connect(observe)
	var deadline := Time.get_ticks_msec() + 45000
	if child:
		session.notice.connect(func(message):
			if message.begins_with(PROBED):
				allowed_token = message.trim_prefix(PROBED)
				observe(session.latest)
				return
			if message != DONE: return
			barrier.report.rpc_id(1, digest(session.latest))
			done = true)
		session.lobby_changed.connect(func(state):
			if state.is_empty() or state.playing: return
			for member in state.members:
				if member.peer == session.multiplayer.get_unique_id() and not member.ready:
					session.choose(TOM if select_tom else "稻草人", true))
		var local_name := "Remote"
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--client="): local_name = "Remote" + arg.trim_prefix("--client=")
		check(session.join_room("127.0.0.1", local_name, port) == OK, "Independent client connects")
		while not done and Time.get_ticks_msec() < deadline: await process_frame
		check(done, "Client received final state")
		while done and not barrier.released and Time.get_ticks_msec() < deadline: await process_frame
		check(barrier.released, "Client confirmation reaches the host")
	else:
		port = 26000 + randi_range(0, 10000)
		check(session.host("Host", player_count, port, mode) == OK, "ENet room starts with public prototype roster")
		session.choose(TOM if host_tom else "稻草人", true)
		var log_dir := OS.get_temp_dir().path_join("xiaoyuansha-lan-tests")
		DirAccess.make_dir_recursive_absolute(log_dir)
		for index in range(1, player_count):
			var log_path := log_dir.path_join("tom-%d-%d.log" % [port, index])
			child_logs.append(log_path)
			var args := PackedStringArray(["--headless", "--disable-render-loop", "--log-file", log_path,
				"--path", ProjectSettings.globalize_path("res://"), "--script", "res://Test/test_i05_tom_network.gd",
				"--", "--lan-child", "--players=%d" % player_count, "--port=%d" % port,
				"--mode=" + mode, "--client=%d" % index])
			if index == 1 and not host_tom: args.append("--select-tom")
			if host_tom: args.append("--host-controller")
			var pid := OS.create_process(OS.get_executable_path(), args)
			check(pid > 0, "Independent ENet client starts")
			if pid > 0: children.append(pid)
		while Time.get_ticks_msec() < deadline and (session.members.size() != player_count
				or not session.members.values().all(func(member): return member.ready)):
			await process_frame
		if not session.begin_match():
			check(false, "Fully ready lobby starts a match")
		else:
			var game := session.bridge.game
			var heroes = game.players.filter(func(p): return p.general_name == TOM)
			if heroes.size() != 1:
				check(false, "The ready lobby assigns exactly one Tom")
				session.close()
				quit(1)
				return
			var hero: Player = heroes[0]
			tom_seat = hero.seat_index
			if host_tom:
				source_seat = session.members.values().filter(func(member): return member.name == "Remote1")[0].seat
			var source: Player = game.players[source_seat]
			var original: Player = game.players.filter(func(p): return p != hero and p != source)[0]
			check((tom_seat == 0) == host_tom and hero.has_tom_fanpeng() and not hero.facedown
				and hero.hp == 4 + hero.identity_max_hp_bonus, "Chosen Tom spawns naturally on his front")
			await play_case(game, hero, source, original, deadline - 5000)
			session._publish_states()
			done = true
			session.set_process(false)
			for peer in session.members:
				if peer != 1: session._remote_notice.rpc_id(peer, DONE)
			var expected := digest(session.bridge.snapshot(tom_seat))
			while acknowledged.size() < player_count - 1 and Time.get_ticks_msec() < deadline: await process_frame
			check(acknowledged.size() == player_count - 1 and acknowledged.values().all(func(value): return value == expected),
				"All independent peers agree on public Tom face, HP and turn")
			barrier.release_clients.rpc()
			await create_timer(0.5).timeout
	for pid in children:
		if OS.is_process_running(pid): OS.kill(pid)
	for path in child_logs:
		var log := FileAccess.get_file_as_string(path)
		check("0 failures" in log and "SCRIPT ERROR" not in log and "FAIL:" not in log, "Independent client exits cleanly")
	session.close()
	await process_frame
	print("%sRESULT: %d asserts, %d failures" % ["CLIENT " if child else "", checks, failures])
	quit(1 if failures > 0 else 0)

func play_case(game: GameManager, hero: Player, source: Player, original: Player, deadline: int) -> void:
	var played := []
	var started := false
	var probed := ""
	var spent := false
	var hp_before := hero.hp
	var max_before := hero.max_hp
	var original_before := original.hp
	var source_seat := source.seat_index
	var tom_seat := hero.seat_index
	var control_target: Player = game.players[0] if not host_tom else source
	var old_skill := ""
	while Time.get_ticks_msec() < deadline and not spent:
		if not started and game._play_actor() == source and game.turn_manager.can_play_card():
			started = true
			for player in game.players: player.clear_hand_silent()
			source.determined_cards.append(CardBase.create(CardData.CardSubType.STRIKE))
			var perform = func():
				await game.execute_card_on_target(original, CardData.CardSubType.STRIKE)
				played.append(true)
			perform.call()
		if started and played.is_empty():
			var yes := token(session.bridge.snapshot(tom_seat), "发动")
			if not yes.is_empty() and probed.is_empty():
				probed = yes
				check(not session._apply_action(member_for(source_seat), session.match_id, yes),
					"Source seat cannot submit Tom's private interception")
				if host_tom: session.act(yes)
				else: session._remote_notice.rpc_id(member_for(tom_seat), PROBED + yes)
		elif not played.is_empty() and game._play_actor() == hero and game.turn_manager.can_play_card():
			var snapshot := session.bridge.snapshot(tom_seat)
			var action := token(snapshot, Player.TOM_PENGYU)
			if not action.is_empty() and old_skill.is_empty():
				old_skill = action
				check(not session._apply_action(member_for(source_seat), session.match_id, action),
					"Wrong seat cannot activate Pengyu")
				if host_tom: session.act(action)
				else: session._remote_notice.rpc_id(member_for(tom_seat), PROBED + action)
			elif host_tom:
				var target := token(snapshot, control_target.player_name)
				if not target.is_empty(): session.act(target)
		else:
			var seat := session.bridge.input_owner()
			if seat >= 0:
				var end_play := token(session.bridge.snapshot(seat), "结束出牌")
				if not end_play.is_empty():
					game.players[seat].clear_hand_silent()
					session._apply_action(member_for(seat), session.match_id, end_play)
		spent = game._tom_pengyu_controls.size() == 1
		await process_frame
	check(played == [true] and not probed.is_empty() and source.hand_size() == 0
		and hero.hp == hp_before - 1 and original.hp == original_before,
		"Paid Strike redirects to Tom and leaves the original target unharmed")
	check(spent and not hero.facedown and hero.max_hp == max_before - 1
		and game._tom_pengyu_controls[0].targets == [control_target], "Tom takes his back-face turn and activates Pengyu through ENet")
	check(not old_skill.is_empty() and not session._apply_action(member_for(tom_seat), session.match_id, old_skill),
		"Confirmed Pengyu command cannot be replayed")
