extends SceneTree

var checks := 0
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, message: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: " + message)
	return ok


func wait_until(predicate: Callable) -> bool:
	var deadline = Time.get_ticks_msec() + 4000
	while not predicate.call():
		if Time.get_ticks_msec() >= deadline: return false
		await process_frame
	return true


func create_session(context_name: String) -> LanSession:
	var context = Node.new()
	context.name = context_name
	root.add_child(context)
	set_multiplayer(SceneMultiplayer.new(), context.get_path())
	var session = LanSession.new()
	session.name = "Session"
	context.add_child(session)
	return session


func run() -> void:
	var host = create_session("TerryHost")
	var client = create_session("TerryClient")
	var port = 16000 + posmod(OS.get_process_id(), 15000)
	await verify_sharing(host, client, port)
	client.close()
	host.close()
	print("RESULT: %d asserts, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func verify_sharing(host: LanSession, client: LanSession, port: int) -> void:
	if not check(host.host("泰瑞座位", 2, port, GameModes.FREE_FOR_ALL) == OK, "房主开间"):
		return
	if not check(client.join_room("127.0.0.1", "远端搭档", port) == OK, "客户端发起 ENet 连接"):
		return
	if not check(await wait_until(func(): return host.members.size() == 2), "完成正常协议注册"):
		return
	host.choose("稻草人", true)
	client.choose("稻草人", true)
	if not check(await wait_until(func(): return host.members.values().all(func(member): return member.ready)),
		"房主收到客户端准备"):
		return
	# Terry is still private. Substitute the general on the authoritative test
	# roster, then exercise normal match startup and the real RPC handlers.
	host.members[1].general = "泰瑞·谢尔"
	if not check(host.begin_match(), "使用私有泰瑞名单开局"): return
	var game = host.bridge.game
	var terry: Player = game.players[0]
	var partner: Player = game.players[1]
	terry.determined_cards.append(CardBase.create(CardData.CardSubType.WINE))
	partner.determined_cards.append(CardBase.create(CardData.CardSubType.STRIKE))
	host._publish_states()
	var token := ""
	var deadline = Time.get_ticks_msec() + 4000
	while token.is_empty() and Time.get_ticks_msec() < deadline:
		for control in host.latest.get("controls", []):
			if control.text == partner.player_name and not control.disabled: token = control.id
		if token.is_empty(): await process_frame
	if not check(not token.is_empty(), "正常 START 向房主发送共享选择令牌"): return
	if not check(await wait_until(func(): return client.latest.get("actor", -1) == partner.seat_index),
		"客户端收到自己的对局观察"):
		return
	check(client.latest.get("controls", []).is_empty() and client.latest.get("shared_hands", []).is_empty(),
		"未建立关系时客户端没有房主命令或私牌")
	host.act(token)
	if not check(await wait_until(func():
			return client.latest.get("shared_hands", []).size() == 1), "关系建立后 ENet 发送私有共享牌面"):
		return
	check(client.latest.shared_hands[0].concrete == [CardData.CardSubType.WINE],
		"远端只能读取自己搭档的具体酒")
	check(host.latest.shared_hands[0].concrete == [CardData.CardSubType.STRIKE],
		"房主收到自己的搭档具体杀")
	partner.philipp_sealed = true
	if not check(await wait_until(func(): return client.latest.get("shared_hands", []).is_empty()),
		"封锁后远端牌面及时撤销"):
		return
	check(host.latest.shared_hands[0].concrete == [CardData.CardSubType.STRIKE],
		"未封锁端保留自己的查看权限")
