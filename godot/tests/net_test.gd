extends SceneTree
## Online play between two Godot screens in one process, through the local PeerJS server
## (cd dev/test && node peer-server.js). A host and a guest: lobby, ready, start, movement, building, a raid's
## state, chat, the armory, leaving.

var fails := 0
var opts := {"host": "127.0.0.1", "port": 9000, "path": "/", "secure": false, "ice": []}


func check(cond: bool, what: String) -> void:
	print(("  ok   " if cond else "  FAIL ") + what)
	if not cond:
		fails += 1


func _mk(nm: String, cls: String) -> PalNet:
	var n := PalNet.new()
	n.sim = Sim.new()
	n.opts = opts
	n.me = {"name": nm, "cls": cls, "cos": "std|class|std|none", "sk": "", "uid": ""}
	root.add_child(n)
	return n


func _wait(cond: Callable, sec: float, nets: Array = []) -> bool:
	var end := Time.get_ticks_msec() + sec * 1000
	while Time.get_ticks_msec() < end:
		if cond.call():
			return true
		for n in nets:
			_tick(n, 1.0 / 60.0)
		await process_frame
	return cond.call()


func _tick(n: PalNet, dt: float) -> void:
	if n.mode == "host":
		if n.in_game:
			n.sim.update(dt, {})
		n.host_frame(dt)
		n.sim.events.clear()
	elif n.mode == "guest":
		n.guest_frame(dt, {})
		n.sim.events.clear()


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	PalNet.keep_session = false
	print("online: a Godot host and a Godot guest")
	var H := _mk("Hana", "soldier")
	var G := _mk("Gus", "quartermaster")
	H.host_room()
	check(await _wait(func(): return H.mode == "host", 10), "the room opens (%s)" % H.code)
	G.join_room(H.code)
	check(await _wait(func(): return G.mode == "guest" and H.roster.size() == 2, 15, [H, G]), "the guest joins: roster of two")
	check(await _wait(func(): return G.roster.size() == 2, 5, [H, G]), "the guest sees the lobby")
	check(G.my_id == "g1" and H.roster[1].name == "Gus" and H.roster[1].cls == "quartermaster", "named g1, Gus the quartermaster")
	check(PalNet.plat_text(H.roster[0]) == " · DESKTOP HOST" and PalNet.plat_text(G.roster[1]) == " · DESKTOP", "the crew list says who plays on what")
	check(PalNet.plat_text({"id": "host"}) == " · HOST" and PalNet.plat_text({"id": "g1", "plat": "<b>"}) == "", "an old copy, or a made-up build, gets no label")
	check(H.start_block().begins_with("Everyone has to ready up"), "the host waits for ready (%s)" % H.start_block())
	G.set_ready(true)
	check(await _wait(func(): return H.start_block() == "", 5, [H, G]), "ready: the host can start")
	G.send_chat("hello​  there")
	check(await _wait(func(): return not G.chat.is_empty() and not H.chat.is_empty(), 5, [H, G]), "chat reaches both")
	check(H.chat[-1].text == "hello there" and H.chat[-1].name == "Gus", "cleaned and named (%s)" % H.chat[-1].text)

	H.sim.new_game(-1, "normal", {}, H.start_opt(""))
	H.host_started()
	check(await _wait(func(): return G.in_game, 5, [H, G]), "the match starts on the guest")
	check(G.sim.players.size() == 2 and G.sim.player.id == "g1" and G.sim.player.cls == "quartermaster", "the guest's sim has the crew, and is Gus")
	check(await _wait(func(): return G._last_n > 3, 5, [H, G]), "state packets arrive (%d)" % G._last_n)
	var gp: Dictionary = G.sim.player
	var hp: Dictionary = H.sim.players.g1
	var x0: float = hp.x
	for n in 30:
		G.sim.control_local(1.0 / 60.0, {"move": Vector2(1, 0)})
		_tick(H, 1.0 / 60.0)
		_tick(G, 1.0 / 60.0)
		await process_frame
	check(await _wait(func(): return hp.x > x0 + 0.3, 3, [H, G]), "the guest walks; the host sees it (%.2f -> %.2f)" % [x0, hp.x])
	var hgp: Dictionary = G.sim.players.host
	H.sim.player.x += 1.0
	check(await _wait(func(): return absf(hgp.x - H.sim.player.x) < 0.05, 3, [H, G]), "the host moves; the guest sees it")
	# the back roll (yard-30): the guest rolls; the host lets it travel and keeps the cooldown; the guest sees the host roll
	var lane := Vector2(-1, -1)
	for j in range(4, H.sim.N - 4):
		for i in range(6, H.sim.N - 4):
			var ok := true
			for kk in range(-4, 2):
				for dj in [-1, 0, 1]:
					if H.sim.solid_tile(i + kk, j + dj) or H.sim.walls[H.sim.idx(i + kk, j + dj)] != null:
						ok = false
			if ok and lane.x < 0:
				lane = Vector2(i + 0.5, j + 0.5)
	gp.x = lane.x
	gp.y = lane.y
	await _wait(func(): return Vector2(hp.x, hp.y).distance_to(lane) < 0.05, 3, [H, G])
	var r0 := Vector2(hp.x, hp.y)
	var tp0: int = hp.tp
	gp.aim = Vector2(1, 0)
	check(G.sim.local_roll(), "the guest rolls")
	G.send_roll(gp.dgX, gp.dgY)
	var sent2 := false
	for n in 50:
		G.sim.control_local(1.0 / 60.0, {"aim": Vector2(1, 0)})
		_tick(H, 1.0 / 60.0)
		_tick(G, 1.0 / 60.0)
		if not sent2 and hp.dgE > 0.1:
			sent2 = true
			G.send_roll(-1, 0)   # a second one inside the cooldown: refused
		await process_frame
	await _wait(func(): return Vector2(hp.x, hp.y).distance_to(r0) > 1.9, 3, [H, G])
	check(absf(Vector2(hp.x, hp.y).distance_to(r0) - 2.0) < 0.12 and hp.tp == tp0, "its 2 tiles land on the host, nothing refused (%.2f, tp %d -> %d)" % [Vector2(hp.x, hp.y).distance_to(r0), tp0, hp.tp])
	check(hp.dgCd > 1.5 and hp.dgCd < 3.0, "the host runs its cooldown (%.2f); the second roll did not restart it" % hp.dgCd)
	H.sim.player.aim = Vector2(0, 1)
	H.sim.local_roll()
	check(await _wait(func(): return G.sim.rolling(hgp), 3, [H, G]), "the host rolls; the guest sees it")
	# a wall, built by the guest through the host's rules
	var t := {}
	for d in [Vector2(0, 1), Vector2(0, -1), Vector2(1, 0), Vector2(-1, 0)]:
		gp.face = d
		t = G.sim.build_target(gp, 0, false)
		if t.ok:
			break
	var k := G.sim.idx(t.i, t.j)
	G.send_build(t.i, t.j, 0, false)
	check(await _wait(func(): return H.sim.walls[k] != null, 3, [H, G]), "the guest's wall stands on the host (%d,%d)" % [t.i, t.j])
	check(await _wait(func(): return G.sim.walls[k] != null, 3, [H, G]), "and comes back to the guest")
	check(await _wait(func(): return gp.mats[0] == hp.mats[0] and hp.mats[0] < 24, 3, [H, G]), "wood paid on both (%d)" % gp.mats[0])
	# the raid: raiders on the guest's screen
	H.sim.start_raid()
	check(await _wait(func(): return G.sim.game.phase == "raid" and not G.sim.enemies.is_empty(), 8, [H, G]), "raiders show up on the guest (%d)" % G.sim.enemies.size())
	var he: Dictionary = H.sim.enemies[0]
	var ge
	for e in G.sim.enemies:
		if e.id == he.id:
			ge = e
	check(ge != null and ge.type == he.type, "same raider, same type (%s)" % he.type)
	he.hp = he.max * 0.5
	check(await _wait(func(): return ge != null and absf(ge.hp - 0.5) < 0.02, 3, [H, G]), "its health as a share (%.2f)" % (ge.hp if ge != null else -1.0))
	# the host's shot reaches the guest's screen as a bullet
	H.sim.fire(H.sim.player, 0.0, 0, H.sim.player.gun)
	check(await _wait(func(): return G.sim.bullets.size() > 0, 3, [H, G]), "a shot appears on the guest")
	# toasts and personal sounds
	H.sim.toast("TEST", "a toast for everyone")
	var seen_t := [false]
	var keep: Callable = func():
		for e in G.sim.events:
			if e.k == "toast" and e.title == "TEST":
				seen_t[0] = true
		return seen_t[0]
	var end := Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < end and not seen_t[0]:
		_tick(H, 1.0 / 60.0)
		G.guest_frame(1.0 / 60.0, {})
		keep.call()
		G.sim.events.clear()
		await process_frame
	check(seen_t[0], "a toast reaches the guest")
	# the armory: the guest's purchase goes through the host
	H.sim.game.phase = "build"
	gp_to_stake(H.sim, hp)
	hp.sal = 100
	G.send_upgrade("d")
	check(await _wait(func(): return hp.up.d == 1 and hp.sal == 80, 3, [H, G]), "the guest buys DAMAGE on the host (sal %d)" % hp.sal)
	check(await _wait(func(): return gp.up.d == 1 and gp.sal == 80, 3, [H, G]), "and sees it (upS %d, sal %d)" % [gp.up.d, gp.sal])
	# the next match straight after: a Quarry whose ground gives way, and a packet from the last match turning up late
	var o: Dictionary = H.start_opt("")
	o.map = "quarry"
	var was: int = H._snap_n
	H.sim.new_game(103, "normal", {}, o)
	H.host_started()
	check(await _wait(func(): return G.in_game and G.sim.map_id == "quarry", 5, [H, G]), "the next match starts on the guest")
	G._guest_data({"t": "s", "n": was, "ph": "over"})
	check(G.sim.game.phase != "over", "a late packet from the last match doesn't end it")
	for n in 3:
		H.sim.make_pit(H.sim.terr.find(PalMaps.T_CRACK))
	check(await _wait(func(): return G.sim.terr == H.sim.terr and G.sim.terr_log == H.sim.terr_log, 5, [H, G]), "the ground falls in at the same places (%d pits)" % G.sim.terr.count(PalMaps.T_PIT))
	# leaving
	G.leave()
	check(await _wait(func(): return not H.sim.players.has("g1"), 5, [H, G]), "the host sees the guest leave")
	H.leave()
	print("")
	print("FAILED %d" % fails if fails else "ALL PASSED")
	H.sim.dispose()
	G.sim.dispose()
	quit(1 if fails else 0)


func gp_to_stake(s: Sim, p: Dictionary) -> void:
	var at := s.spawn_near_core()
	p.x = at.x
	p.y = at.y
	p.tp += 1
