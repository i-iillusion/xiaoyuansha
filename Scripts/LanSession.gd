class_name LanSession
extends Node

signal lobby_changed(state: Dictionary)
signal state_received(state: Dictionary)
signal notice(message: String)

const PROTOCOL := "campus-lan-33"
const DEFAULT_PORT := 24567
const GENERALS: Array[String] = ["凯文·罗本", "布鲁斯·萨维奇", "安普提·斯丢皮得", "史蒂芬·彼特先斯",
	"杰基·斯特朗", "麦克斯·欧尼斯特", "里奥·普利威尔", "比尔·盖伊", "克里斯·西弗", "吉姆·芒顿", "彼得·伊茨·朗·欧弗·约尔·欧耳·麦·彼茨尼兹", "大卫·法米尔", "桑尼·斯派", "辛巴·古德曼", "萨利·赛克斯", "海因里希·迷因", "菲利普·霓虹", "纳撒尼尔·艾尔可霍", "托尼·巴斯基得博", "克莉丝汀·艾", "杰克·安格", "桑尼·泰姆", "本尼·康绸尔", "蒂姆·斯哈", "卢卡斯·托克", "史蒂夫·UB", "杰克·伯德", "泰瑞·谢尔", "亨利·瑟提", "汤姆·伊茨弥"]
# Private integration gate; never a lobby setting or an RPC argument.
var _enable_mountain_rules_for_tests := false
var members: Dictionary = {}
var count := 2
var mode := GameModes.FREE_FOR_ALL
var pace: int = AiActionPacer.preferred_speed
var bridge: LanGameBridge
var lobby: Dictionary = {}
var latest: Dictionary = {}
var match_id := ""
var connected := false
var nickname := "玩家"
var port_number := DEFAULT_PORT
var _tick := 0.0
var _connecting := 0.0
var _last_sent: Dictionary = {}
var history := ActionHistory.new()
var _log_sent: Dictionary = {}
var _view_match := ""
var _next_bot_id := -1
var _peer_prefs: Dictionary = {}

func _ready() -> void:
	# Clients only communicate with authority; do not relay peer-to-peer traffic.
	multiplayer.server_relay = false
	multiplayer.connected_to_server.connect(_connected)
	multiplayer.connection_failed.connect(func(): _lost("连接失败：检查IP、端口和私有网络防火墙。"))
	multiplayer.server_disconnected.connect(func(): _lost("房主已断开，本局中断；请重新加入房间。"))
	multiplayer.peer_disconnected.connect(_peer_left)

func host(player_name: String, size: int = 2, port: int = DEFAULT_PORT, selected_mode: String = "") -> Error:
	# Legacy local callers retain their old default; wire/UI always carry explicit mode.
	var chosen = selected_mode if selected_mode != "" else (GameModes.CLASSIC if size == 5 else GameModes.FREE_FOR_ALL)
	if not GameModes.playable(chosen, size) or port < 1024 or port > 65535: return ERR_INVALID_PARAMETER
	close()
	var peer = ENetMultiplayerPeer.new()
	var error = peer.create_server(port, size - 1)
	if error != OK: return error
	multiplayer.multiplayer_peer = peer
	connected = true
	count = size
	mode = chosen
	pace = AiActionPacer.preferred_speed
	port_number = port
	nickname = _clean_name(player_name)
	_next_bot_id = -1
	_peer_prefs.clear()
	members[1] = {"peer": 1, "name": nickname, "general": "随机", "ready": false, "bot": false}
	_publish_lobby()
	return OK

func join_room(address: String, player_name: String, port: int = DEFAULT_PORT) -> Error:
	if not address.is_valid_ip_address() or port < 1024 or port > 65535: return ERR_INVALID_PARAMETER
	close()
	nickname = _clean_name(player_name)
	var peer = ENetMultiplayerPeer.new()
	port_number = port
	var error = peer.create_client(address, port)
	if error != OK: return error
	multiplayer.multiplayer_peer = peer
	_connecting = 10.0
	return OK

func _clean_name(value: String) -> String:
	return value.strip_edges().replace("\n", " ").replace("\r", " ").left(24) if not value.strip_edges().is_empty() else "玩家"

func _connected() -> void:
	connected = true
	_connecting = 0.0
	_register.rpc_id(1, PROTOCOL, nickname)

@rpc("any_peer", "call_remote", "reliable")
func _register(protocol: String, player_name: String) -> void:
	if not multiplayer.is_server(): return
	var peer = multiplayer.get_remote_sender_id()
	if peer <= 1 or not _peer_ready(peer): return
	if members.has(peer): return
	if protocol != PROTOCOL or bridge != null or members.size() >= count:
		_remote_notice.rpc_id(peer, "版本不一致、房间已满或对局已开始；请退出并使用同一个试玩包重新加入。")
		return
	members[peer] = {"peer": peer, "name": _clean_name(player_name), "general": "随机", "ready": false, "bot": false}
	_publish_lobby()

func choose(general: String, ready: bool) -> void:
	if not connected: return
	if multiplayer.is_server(): _apply_choice(1, general, ready)
	else: _choose.rpc_id(1, general, ready)

@rpc("any_peer", "call_remote", "reliable")
func _choose(general: String, ready: bool) -> void:
	if multiplayer.is_server(): _apply_choice(multiplayer.get_remote_sender_id(), general, ready)

func _apply_choice(peer: int, general: String, ready: bool) -> void:
	if bridge != null or not members.has(peer): return
	if general not in GENERALS and general not in ["随机", "稻草人"] and not (_enable_mountain_rules_for_tests and general=="吉姆·芒顿"): return
	members[peer].general = general
	members[peer].ready = ready
	_publish_lobby()

func set_pace(value: Variant) -> bool:
	if not connected or not multiplayer.is_server() or bridge != null or not AiActionPacer.valid_speed(value): return false
	pace = value
	_publish_lobby()
	return true

func _valid_lobby_general(general: String) -> bool:
	return general in GENERALS or general in ["随机", "稻草人"] or (_enable_mountain_rules_for_tests and general == "吉姆·芒顿")

func add_bot(general: String = "随机") -> bool:
	if not connected or not multiplayer.is_server() or bridge != null or members.size() >= count:
		return false
	var chosen := general if _valid_lobby_general(general) else "随机"
	var bot_id := _next_bot_id
	_next_bot_id -= 1
	var used_nums: Dictionary = {}
	for entry in members.values():
		if bool(entry.get("bot", false)) and str(entry.name).begins_with("机器人 "):
			used_nums[int(str(entry.name).trim_prefix("机器人 "))] = true
	var idx := 1
	while used_nums.has(idx):
		idx += 1
	members[bot_id] = {"peer": bot_id, "name": "机器人 %d" % idx, "general": chosen, "ready": true, "bot": true}
	_publish_lobby()
	return true

func remove_bot(bot_id: int) -> bool:
	if not connected or not multiplayer.is_server() or bridge != null or bot_id >= 0:
		return false
	if not members.has(bot_id) or not bool(members[bot_id].get("bot", false)):
		return false
	members.erase(bot_id)
	_publish_lobby()
	return true

func set_bot_general(bot_id: int, general: String) -> bool:
	if not connected or not multiplayer.is_server() or bridge != null or bot_id >= 0:
		return false
	if not members.has(bot_id) or not bool(members[bot_id].get("bot", false)) or not _valid_lobby_general(general):
		return false
	members[bot_id].general = general
	members[bot_id].ready = true
	_publish_lobby()
	return true

func has_bots() -> bool:
	for entry in members.values():
		if bool(entry.get("bot", false)):
			return true
	return false

func sync_response_prefs(prefs: Dictionary) -> void:
	var clean := ResponsePreferences.sanitize(prefs)
	if not connected:
		return
	if multiplayer.is_server():
		_apply_prefs(1, clean)
	else:
		_sync_prefs.rpc_id(1, clean)

@rpc("any_peer", "call_remote", "reliable")
func _sync_prefs(prefs: Dictionary) -> void:
	if multiplayer.is_server():
		_apply_prefs(multiplayer.get_remote_sender_id(), prefs)

func _apply_prefs(peer: int, prefs: Dictionary) -> void:
	if peer <= 0 or not members.has(peer):
		return
	var clean := ResponsePreferences.sanitize(prefs)
	_peer_prefs[peer] = clean
	if bridge != null and bridge.game != null and members[peer].has("seat"):
		bridge.game.set_seat_response_prefs(int(members[peer].seat), clean)

func begin_match() -> bool:
	if not connected or not multiplayer.is_server() or bridge != null or members.size() != count or not GameModes.playable(mode, count): return false
	var used: Array[String] = []
	for entry in members.values():
		if not entry.ready: return false
		if entry.general in ["随机", "稻草人"]: continue
		if used.has(entry.general):
			notice.emit("武将不能重复，请修改选将后重新准备。")
			return false
		used.append(entry.general)
	var pool: Array[String] = []
	for general in GENERALS:
		if not used.has(general): pool.append(general)
	var random_needed = members.values().filter(func(entry): return entry.general == "随机").size()
	if random_needed > pool.size():
		var supplements: Array[String] = []
		for general in GeneralData.METADATA_ONLY_GENERALS:
			if GeneralData.get_implementation_status(general) != "deferred" and not used.has(general): supplements.append(general)
		supplements.shuffle()
		pool.append_array(supplements.slice(0, random_needed - pool.size()))
	if random_needed > pool.size(): return false
	pool.shuffle()
	var roster: Array[Dictionary] = []
	for peer in members:
		var entry: Dictionary = members[peer]
		entry["seat"] = roster.size()
		roster.append({"name": entry.name, "general": pool.pop_back() if entry.general == "随机" else entry.general, "bot": bool(entry.get("bot", false))})
	match_id = Crypto.new().generate_random_bytes(16).hex_encode()
	bridge = LanGameBridge.new()
	if _enable_mountain_rules_for_tests: bridge._enable_mountain_rules_for_tests=true
	add_child(bridge)
	if not bridge.start(roster, mode, pace):
		bridge.abort()
		bridge = null
		match_id = ""
		return false
	for peer in members:
		if int(peer) > 0 and _peer_prefs.has(peer) and members[peer].has("seat"):
			bridge.game.set_seat_response_prefs(int(members[peer].seat), _peer_prefs[peer])
	_last_sent.clear()
	_log_sent.clear()
	bridge.game.action_history.match_key = match_id
	_publish_lobby()
	_publish_states()
	return true

func act(token: String) -> void:
	if not connected or token.length() > 80: return
	if multiplayer.is_server(): _apply_action(1, match_id, token)
	else: _action.rpc_id(1, str(latest.get("match", "")), token)

@rpc("any_peer", "call_remote", "reliable")
func _action(match_key: String, token: String) -> void:
	if multiplayer.is_server(): _apply_action(multiplayer.get_remote_sender_id(), match_key, token)

func _apply_action(peer: int, match_key: String, token: String) -> bool:
	if bridge == null or match_key != match_id or not members.has(peer) or token.length() > 80: return false
	var accepted = bridge.submit(int(members[peer].seat), token)
	_last_sent.erase(peer)
	_tick = 0.12 # Publish on next frame, after queued windows have been removed.
	return accepted

func return_to_lobby() -> void:
	if not connected or not multiplayer.is_server() or bridge == null or not bridge.game._game_over: return
	bridge.abort()
	bridge = null
	match_id = ""
	for entry in members.values(): entry.ready = bool(entry.get("bot", false))
	latest.clear()
	_publish_lobby()

func _publish_lobby() -> void:
	var state = {"count": count, "mode": mode, "members": members.values().duplicate(true), "playing": bridge != null, "protocol": PROTOCOL, "match": match_id, "pace": pace}
	_receive_lobby(state)
	for peer in members:
		if int(peer) > 1 and _peer_ready(peer): _receive_lobby.rpc_id(peer, state)

func _peer_ready(peer: int) -> bool:
	if not connected or not multiplayer.get_peers().has(peer): return false
	var transport = multiplayer.multiplayer_peer
	if not transport is ENetMultiplayerPeer: return false
	var packet_peer = transport.get_peer(peer)
	return packet_peer != null and packet_peer.get_state() == ENetPacketPeer.STATE_CONNECTED

@rpc("authority", "call_remote", "reliable")
func _receive_lobby(state: Dictionary) -> void:
	if not GameModes.playable(state.get("mode"), state.get("count")): return
	if not AiActionPacer.valid_speed(state.get("pace", AiActionPacer.Speed.STANDARD)): return
	mode = state.mode
	count = state.count
	pace = state.get("pace", AiActionPacer.Speed.STANDARD)
	lobby = state
	_view_match = str(state.get("match", ""))
	if history.match_key != _view_match: history.reset(_view_match)
	if not state.playing: latest.clear()
	lobby_changed.emit(state)

func _publish_states() -> void:
	if bridge == null: return
	for peer in members:
		if int(peer) < 0: continue
		if int(peer) != 1 and not _peer_ready(peer): continue
		var state = bridge.snapshot(int(members[peer].seat), int(_log_sent.get(peer, 0)))
		state["match"] = match_id
		var fingerprint = var_to_str(state)
		if _last_sent.get(peer, "") == fingerprint: continue
		_last_sent[peer] = fingerprint
		if not state.history.entries.is_empty(): _log_sent[peer] = state.history.entries.back().seq
		if peer == 1: _receive_state(state)
		else: _receive_state.rpc_id(peer, state)

@rpc("authority", "call_remote", "reliable")
func _receive_state(state: Dictionary) -> void:
	if str(state.get("match", "")) != _view_match or _view_match.is_empty(): return
	if state.get("mode") != mode or state.get("count") != count: return
	var space = state.get("space")
	if typeof(space) != TYPE_ARRAY or space.size() != count: return
	var seen: Array[int] = []
	for seat in space:
		if typeof(seat) != TYPE_INT or seat < 0 or seat >= count or seen.has(seat): return
		seen.append(seat)
	if typeof(state.get("round")) != TYPE_INT or state.round < 1: return
	if typeof(state.get("actor")) != TYPE_INT or state.actor < 0 or state.actor >= count: return
	if not UnitObservation.valid(state.get("units"), count, state.actor): return
	var animation_units = state.get("animation_units", [])
	if not animation_units is Array or animation_units.size() > state.units.size(): return
	var unit_ids = state.units.map(func(unit): return unit.id)
	if not animation_units.all(func(id): return unit_ids.has(id)): return
	if not UnitObservation.valid_acting_unit(state.get("acting_unit"), state.units): return
	if not TerrainObservation.valid(state.get("terrain_space"), space, state.units): return
	if not AiActionPacer.valid_speed(state.get("pace", null)): return
	if not history.receive(state.get("history", {})): return
	pace = state.pace
	latest = state
	state_received.emit(state)

@rpc("authority", "call_remote", "reliable")
func _remote_notice(message: String) -> void:
	notice.emit(message)

func _peer_left(peer: int) -> void:
	if not multiplayer.is_server() or not members.has(peer): return
	members.erase(peer)
	_peer_prefs.erase(peer)
	if bridge != null:
		bridge.abort()
		bridge = null
		match_id = ""
		for entry in members.values(): entry.ready = bool(entry.get("bot", false))
		var message = "有玩家断开，本局中断（不判胜负）。请补齐人数后重新准备。"
		notice.emit(message)
		for id in members:
			if int(id) > 1 and _peer_ready(id): _remote_notice.rpc_id(id, message)
	_publish_lobby()

func _lost(message: String) -> void:
	close()
	notice.emit(message)
	lobby_changed.emit({})

func close() -> void:
	connected = false
	_connecting = 0.0
	if bridge != null:
		bridge.abort()
		bridge = null
	if multiplayer.multiplayer_peer != null: multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	members.clear()
	lobby.clear()
	latest.clear()
	_last_sent.clear()
	_log_sent.clear()
	_peer_prefs.clear()
	_next_bot_id = -1
	_view_match = ""
	history.reset("")
	match_id = ""

func _exit_tree() -> void:
	close()

func _process(delta: float) -> void:
	if _connecting > 0:
		_connecting -= delta
		if _connecting <= 0: _lost("连接超时。请确认同一局域网、房主IP及UDP端口。")
	if not connected or not multiplayer.is_server(): return
	_tick += delta
	if _tick >= 0.12:
		_tick = 0.0
		_publish_states()
