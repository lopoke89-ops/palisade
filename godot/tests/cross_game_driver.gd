extends SceneTree
## The Godot half of tests/cross_game.js: the real game (main.tscn) in a room with the browser game.
##   godot --headless --path godot --script res://tests/cross_game_driver.gd -- --role host|guest --dir DIR
## Host: opens a room, writes its code to DIR/code.txt, waits for the browser guest, starts, checks what comes back.
## Guest: reads the browser host's code from DIR/code.txt, joins, readies, plays. Prints "OK ..." / "FAIL ...";
## exits when DIR/done.txt appears (or after 120 s).

var role := "host"
var dir := ""
var fails := 0
var main


func check(cond: bool, what: String) -> void:
	print(("OK " if cond else "FAIL ") + what)
	if not cond:
		fails += 1


func _wait(cond: Callable, sec: float) -> bool:
	var end := Time.get_ticks_msec() + sec * 1000
	while Time.get_ticks_msec() < end:
		if cond.call():
			return true
		await process_frame
	return cond.call()


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	for i in a.size():
		if a[i] == "--role":
			role = a[i + 1]
		if a[i] == "--dir":
			dir = a[i + 1]
	_run.call_deferred()


func _run() -> void:
	PalAccount.offline = true
	PalNet.keep_session = false
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	for n in 5:
		await process_frame
	main.locker.cloud = {}
	main.locker.persist = false
	main.profile.cloud = false
	main.profile.persist = false
	main.settings.data.name = "Godot"
	main.settings.data.build = true   # whatever this PC last played with
	main.settings.data.setup.cls = "soldier" if role in ["host", "ushost"] else "sniper"
	main.net.opts = {"host": "127.0.0.1", "port": 9000, "path": "/", "secure": false, "ice": []}
	if role == "host":
		await _as_host()
	elif role == "pvphost":
		await _pvp_host()
	elif role == "pvpguest":
		await _pvp_guest()
	elif role == "ushost":
		await _us_host()
	elif role == "usguest":
		await _us_guest()
	else:
		await _as_guest()
	print("DRIVER %s" % ("PASS" if fails == 0 else "FAIL %d" % fails))
	await _wait(func(): return FileAccess.file_exists(dir + "/done.txt"), 60)
	main.net.leave()
	await process_frame
	quit(1 if fails else 0)


func _put(name: String, text: String) -> void:
	var f := FileAccess.open(dir + "/" + name, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _as_host() -> void:
	var n: PalNet = main.net
	main.net_host()
	check(await _wait(func(): return n.mode == "host", 15), "the Godot room opens (%s)" % n.code)
	_put("code.txt", n.code)
	check(await _wait(func(): return n.roster.size() == 2, 30), "the browser guest joins")
	if n.roster.size() < 2:
		return
	check(n.roster[1].name == "Rook" and n.roster[1].cls == "grenadier", "named Rook, a grenadier (%s, %s)" % [n.roster[1].name, n.roster[1].cls])
	check(await _wait(func(): return n.start_block() == "", 20), "the browser readies up")
	main.net_start()
	check(n.in_game and not main.demo and main.sim.players.size() == 2, "the match starts with both")
	var g: Dictionary = main.sim.players.get("g1", {})
	var x0: float = g.get("x", 0.0)
	var y0: float = g.get("y", 0.0)
	check(await _wait(func(): return Vector2(g.x - x0, g.y - y0).length() > 0.6, 20), "the browser guest walks; the Godot host sees it (%.2f,%.2f -> %.2f,%.2f)" % [x0, y0, g.x, g.y])
	_put("moved.txt", "1")
	# the roll (yard-30): the browser guest rolls on this host; then this host rolls for the browser to see, moving east
	# while it aims south (a moving roll goes the way it moves; a back roll would go north)
	check(await _wait(func(): return FileAccess.file_exists(dir + "/rollnow.txt"), 20), "the browser is ready to roll")
	var r0 := Vector2(g.x, g.y)
	var tp0: int = g.tp
	_put("rollgo.txt", "1")
	check(await _wait(func(): return main.sim.rolling(g), 10), "the browser's roll reaches the Godot host")
	await _wait(func(): return false, 1.5)
	var rd := Vector2(g.x, g.y).distance_to(r0)
	check(rd > 1.2 and rd < 2.3 and g.tp == tp0 and g.dgCd > 0, "it travels on the host without a refused step (%.2f tiles, tp %d -> %d)" % [rd, tp0, g.tp])
	main.sim.player.aim = Vector2(0, 1)
	main.sim.move_in = Vector2(1, 0)
	main.do_action("roll")
	check(main.sim.rolling(main.sim.player) and main.sim.player.dgX > 0.99, "the Godot host rolls the way it moves (%.2f, %.2f)" % [main.sim.player.dgX, main.sim.player.dgY])
	_put("hostrolled.txt", "1")
	var b0: int = main.sim.game.stats.built
	check(await _wait(func(): return main.sim.game.stats.built > b0, 20), "the browser guest builds a wall on the host")
	# a wall of the host's own, for the browser to see
	var p: Dictionary = main.sim.player
	var put := ""
	for d in [[0, 1], [1, 0], [0, -1], [-1, 0], [1, 1], [-1, -1]]:
		var t: Dictionary = main.sim.build_eval(p, floori(p.x) + d[0], floori(p.y) + d[1], 0, false)
		if t.ok:
			p.bcd = 0.0
			main.sim.do_build(p, t.i, t.j, 0, false)
			if main.sim.walls[main.sim.idx(t.i, t.j)] != null:
				put = "%d,%d" % [t.i, t.j]
				break
	check(put != "", "the Godot host builds a wall (%s)" % put)
	_put("hostwall.txt", put)
	main.sim.start_raid()
	check(await _wait(func(): return not main.sim.enemies.is_empty(), 10), "a raid starts on the host")
	_put("raid.txt", "1")
	n.send_chat("hello from godot")
	check(await _wait(func(): return n.chat.any(func(l): return l.text == "hello from browser" and l.name == "Rook"), 20), "the browser's chat line arrives")
	# the guest goes down on the host; the browser should show it
	main.sim.hurt_player(g, 9999.0)
	_put("hurt.txt", "1")
	check(await _wait(func(): return FileAccess.file_exists(dir + "/sawdown.txt"), 20), "the browser saw itself go down")


func _as_guest() -> void:
	var n: PalNet = main.net
	check(await _wait(func(): return FileAccess.file_exists(dir + "/code.txt"), 40), "the browser room's code arrives")
	var code := FileAccess.get_file_as_string(dir + "/code.txt").strip_edges()
	main.net_join(code)
	check(await _wait(func(): return n.mode == "guest" and n.roster.size() == 2, 20), "Godot joins the browser's room (%s)" % code)
	if n.mode != "guest":
		return
	check(n.my_id == "g1" and n.roster[0].name == "Big U", "named g1; the host is Big U (%s)" % (n.roster[0].name if n.roster.size() > 0 else "?"))
	n.set_ready(true)
	_put("ready.txt", "1")
	check(await _wait(func(): return n.in_game and not main.demo, 30), "the browser host starts the match")
	var s: Sim = main.sim
	check(s.players.size() == 2 and s.player.id == "g1" and s.player.cls == "sniper" and s.players.has("host"), "Godot's sim has both; it is the sniper (%s)" % s.player.get("cls", "?"))
	check(await _wait(func(): return s.players.host.get("tx") != null, 10), "state packets arrive from the browser")
	var cq: String = s.players.host.cls
	check(cq == "quartermaster", "the host's class came through (%s)" % cq)
	# walk east with the real controls
	Input.action_press("pal_right")
	await _wait(func(): return false, 1.4)
	Input.action_release("pal_right")
	_put("moved.txt", "%.2f,%.2f" % [s.player.x, s.player.y])
	check(await _wait(func(): return FileAccess.file_exists(dir + "/hostsaw.txt"), 20), "the browser host saw Godot walk")
	check(await _wait(func(): return FileAccess.file_exists(dir + "/rollgo.txt"), 20), "the browser host is watching for the roll")
	s.player.aim = Vector2(1, 0)
	s.move_in = Vector2(0, 1)   # moving south while aiming east: the roll goes south and the host is told so
	main.do_action("roll")   # the real action: rolls here and tells the host
	check(s.rolling(s.player) and s.player.dgY > 0.99, "Godot rolls the way it moves")
	_put("godotrolled.txt", "1")
	await _wait(func(): return not s.rolling(s.player), 2)
	check(await _wait(func(): return FileAccess.file_exists(dir + "/hostrolled.txt") and s.rolling(s.players.host), 15), "Godot sees the browser host roll")
	var h: Dictionary = s.players.host   # it rolled holding D (screen right) while aiming south: Godot reads that off its travel
	var want: Vector2 = main.v.sdir_to_world(1, 0)
	check(await _wait(func(): return h.get("rlKnown", false), 3) and Vector2(h.dgX, h.dgY).dot(want) > 0.9, "and draws it the way it went (%.2f, %.2f; %s)" % [h.dgX, h.dgY, want])
	# build next to us through the real action
	var built := false
	for d in [Vector2(0, 1), Vector2(1, 0), Vector2(0, -1), Vector2(-1, 0)]:
		s.player.face = d
		var t := s.build_target(s.player, 0, false)
		if t.ok:
			main.do_action("build")
			built = true
			_put("built.txt", "%d,%d" % [t.i, t.j])
			break
	check(built, "Godot asks the browser host to build")
	check(await _wait(func(): return FileAccess.file_exists(dir + "/wallok.txt"), 20), "the wall stands on the browser host")
	check(await _wait(func(): return s.walls[s.idx(int(FileAccess.get_file_as_string(dir + "/built.txt").split(",")[0]), int(FileAccess.get_file_as_string(dir + "/built.txt").split(",")[1]))] != null, 10), "and comes back to Godot")
	# a raid and a boss
	check(await _wait(func(): return not s.enemies.is_empty(), 30), "raiders from the browser show up in Godot (%d)" % s.enemies.size())
	var states := {}
	var boss_seen := [""]
	var end := Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < end:
		for e in s.enemies:
			if e.type == "boss":
				boss_seen[0] = e.boss
				states[e.st] = true
		if states.size() >= 2:
			break
		await process_frame
	check(boss_seen[0] == "butcher", "the browser's Butcher shows up as a Butcher (%s)" % boss_seen[0])
	check(states.size() >= 2, "his attack states come through (%s)" % str(states.keys()))
	n.send_chat("hello from browser")   # the host side expects this line from the guest in the other scenario only
	check(await _wait(func(): return n.chat.any(func(l): return l.text == "hello from godot"), 20), "the browser host's chat arrives")
	check(await _wait(func(): return s.player.downed or not s.player.alive, 20), "the browser host knocks Godot down; Godot sees it")
	_put("sawdown.txt", "1")


## the nearest centre (2+ tiles from x, y) where all three of drone_pack's spots are open floor
static func open_spot(s: Sim, x: float, y: float) -> Vector2:
	var best := Vector2(x + 2.5, y)
	var bd := 1e9
	for j in range(floori(y) - 8, floori(y) + 9):
		for i in range(floori(x) - 8, floori(x) + 9):
			var cx := i + 0.5
			var cy := j + 0.5
			var d := Vector2(cx - x, cy - y).length()
			if d < 2.0 or d >= bd:
				continue
			var ok := true
			for k in 3:
				var a := float(k) / 3 * TAU
				var ti := floori(cx + cos(a) * 0.8)
				var tj := floori(cy + sin(a) * 0.8)
				if not s.inb(ti, tj) or s.solid_tile(ti, tj):
					ok = false
					break
			if ok:
				best = Vector2(cx, cy)
				bd = d
	return best


## the tunnels' tiles as one number, to compare with the browser's (the same seed must build the same level)
static func terr_sum(s: Sim) -> int:
	var h := 0
	for k in s.terr.size():
		h = (h * 31 + int(s.terr[k]) + 1) % 1000000007
	return h


## THE UNDERSTRIP hosted here; the browser joins (yard-31)
func _us_host() -> void:
	var n: PalNet = main.net
	main.net_host()
	check(await _wait(func(): return n.mode == "host", 15), "the Godot room opens (%s)" % n.code)
	n.pick.mode = "understrip"
	n.broadcast_lobby()
	_put("code.txt", n.code)
	check(await _wait(func(): return n.roster.size() == 2 and n.start_block() == "", 30), "the browser joins and readies")
	main.net_start()
	var s: Sim = main.sim
	check(s.understrip() and s.players.size() == 2 and int(s.game.us.level) == 0, "THE UNDERSTRIP starts with both, on level 1")
	_put("terr.txt", "%d|%d|%d" % [terr_sum(s), int(s.game.us.seed), s.N])
	var g: Dictionary = s.players.get("g1", {})
	for e in s.enemies:
		e.dead = true   # an empty level: the checks below are about the wire, not a fight
	s.enemies.clear()
	s.hurt_player(g, 40.0)
	_put("hurt40.txt", "1")
	check(await _wait(func(): return int(g.uj) == 2, 20), "the browser's drink (ud) is taken on the host")
	# a gun at the browser player's feet: it asks to take it (ut)
	s.us.drop_loot(g.x, g.y, {"kind": "weapon", "w": {"id": "w_sawnoff", "r": "r", "mods": []}})
	_put("loot.txt", "1")
	check(await _wait(func(): return g.get("w2") != null and g.w2.id == "w_sawnoff", 20), "the browser takes the gun (ut); the host gives it")
	check(await _wait(func(): return FileAccess.file_exists(dir + "/sawkit.txt"), 20), "the browser sees the gun in its kit (usk)")
	# Area 67's drones and the Gatekeeper's shield, as raider rows. The pack goes on open floor near the browser
	# player: a fixed spot (g.x + 2.5) is inside concrete on some seeds, and drone_pack rightly skips walls
	var c := open_spot(s, g.x, g.y)
	UsDeep.drone_pack(s, c.x, c.y, 3)
	var e: Dictionary = s.spawn_enemy_at("shield", g.x + 4, g.y)
	e.us = {"home": [e.x, e.y], "st": "hunt", "sid": 77, "look": 0.0}
	e.elite = "charger"   # as spawn_raiders makes an elite
	e.eab = 2.0
	e.est = 0
	e.estT = 0.0
	e.lx = e.x
	e.ly = e.y
	_put("drones.txt", "1")
	check(await _wait(func(): return FileAccess.file_exists(dir + "/sawdrones.txt"), 20), "the browser sees the drones and the elite (el, est)")
	# down the lift: the browser follows
	s.enemies.clear()
	s.us.level_done()
	check(await _wait(func(): return int(s.game.us.level) == 1, 10), "the lift takes the host down to level 2")
	check(await _wait(func(): return FileAccess.file_exists(dir + "/sawlevel.txt"), 20), "the browser follows down")


## THE UNDERSTRIP hosted by the browser; Godot joins
func _us_guest() -> void:
	var n: PalNet = main.net
	check(await _wait(func(): return FileAccess.file_exists(dir + "/code.txt"), 40), "the browser room's code arrives")
	main.net_join(FileAccess.get_file_as_string(dir + "/code.txt").strip_edges())
	check(await _wait(func(): return n.mode == "guest" and n.roster.size() == 2 and n.pick.mode == "understrip", 20), "Godot joins an UNDERSTRIP room")
	n.set_ready(true)
	check(await _wait(func(): return n.in_game and not main.demo, 30), "the run starts")
	var s: Sim = main.sim
	check(s.understrip() and int(s.game.us.level) == 0 and int(s.game.us.lives) == 3, "Godot builds the run: level 1, 3 lives")
	_put("terr.txt", "%d|%d|%d" % [terr_sum(s), int(s.game.us.seed), s.N])
	check(await _wait(func(): return s.players.host.get("tx") != null, 10), "state packets arrive from the browser")
	check(await _wait(func(): return FileAccess.file_exists(dir + "/hurt40.txt") and s.player.hp < s.player.max, 20), "the browser host's hit lands")
	main.do_action("drink")
	check(await _wait(func(): return FileAccess.file_exists(dir + "/drank.txt"), 20), "Godot's drink (ud) is taken on the browser host")
	check(await _wait(func(): return int(s.player.uj) == 2, 10), "and its juice comes back as 2 (us bits)")
	check(await _wait(func(): return not s.game.us.loot.is_empty(), 20), "the host's gun shows up as loot on the floor (us snapshot)")
	main.do_action("armory")
	check(await _wait(func(): return s.player.get("w2") != null and s.player.w2.id == "w_sawnoff", 20), "Godot takes it (ut); the gun arrives in its kit (usk)")
	_put("tookgun.txt", "1")
	check(await _wait(func(): return s.enemies.any(func(e): return e.type == "drone"), 20), "the browser host's drones show up as drones")
	check(await _wait(func(): return s.enemies.any(func(e): return str(e.get("elite", "")) == "charger"), 10), "and its charger elite with its trick's state (el %s)" % str(s.enemies.map(func(e): return e.get("elite", 0))))
	_put("sawdrones.txt", "1")
	check(await _wait(func(): return int(s.game.us.level) == 1, 30), "the browser host's lift takes Godot down to level 2")
	check(s.N == int(FileAccess.get_file_as_string(dir + "/n2.txt").strip_edges()) if FileAccess.file_exists(dir + "/n2.txt") else true, "level 2's tunnels are the host's size")
	_put("sawlevel.txt", "1")


## Free-for-all on the Quarry, hosted here; the browser joins
func _pvp_host() -> void:
	var n: PalNet = main.net
	main.net_host()
	check(await _wait(func(): return n.mode == "host", 15), "the Godot room opens (%s)" % n.code)
	n.pick.pvp = "ffa"
	n.pick.map = "quarry"
	n.broadcast_lobby()
	_put("code.txt", n.code)
	check(await _wait(func(): return n.roster.size() == 2 and n.start_block() == "", 30), "the browser joins and readies")
	main.net_start()
	var s: Sim = main.sim
	check(s.pvp() == "ffa" and s.map_id == "quarry" and s.cores.is_empty() and s.players.size() == 2, "a Free-for-all on the Quarry starts")
	_put("started.txt", "1")
	var g: Dictionary = s.players.get("g1", {})
	check(await _wait(func(): return FileAccess.file_exists(dir + "/sawffa.txt"), 20), "the browser sees the arena")
	g.prot = 0.0
	s.hurt_player(g, 999.0, "host")
	check(s.players.host.kills == 1 and g.deaths == 1, "Godot drops the browser player: a kill")
	_put("dropped.txt", "1")
	check(await _wait(func(): return FileAccess.file_exists(dir + "/sawdrop.txt"), 20), "the browser counts it")


## Base Battle, hosted by the browser; Godot joins
func _pvp_guest() -> void:
	var n: PalNet = main.net
	check(await _wait(func(): return FileAccess.file_exists(dir + "/code.txt"), 40), "the browser room's code arrives")
	main.net_join(FileAccess.get_file_as_string(dir + "/code.txt").strip_edges())
	check(await _wait(func(): return n.mode == "guest" and n.roster.size() == 2 and n.pick.pvp == "base", 20), "Godot joins a Base Battle room")
	n.set_ready(true)
	check(await _wait(func(): return n.in_game and not main.demo, 30), "the battle starts")
	var s: Sim = main.sim
	check(s.pvp() == "base" and s.cores.size() == 2 and s.player.team == "b" and s.players.host.team == "a", "two stakes; Godot is EAST, the host WEST")
	check(s.game.phase == "build" and s.game.timer > 30, "the truce is on (%.0f s)" % s.game.timer)
	check(s.player.sal == 20, "20 salvage to start")
	check(await _wait(func(): return s.game.phase == "raid", 30), "the browser host starts the battle")
	check(await _wait(func(): return s.player.hp < s.player.max, 20), "the host's shot lands on Godot (%.0f of %.0f)" % [s.player.hp, s.player.max])
	_put("sawhit.txt", "1")
