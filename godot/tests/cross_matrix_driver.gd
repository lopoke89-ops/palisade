extends SceneTree
## The Godot half of tests/cross_matrix.js: the real game (main.tscn), told what to do through files in --dir.
## Reads DIR/cmd-N.json ({"do": ...}), answers DIR/rep-N.json. Nothing here touches the live project.

var dir := ""
var main
var n: PalNet


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	dir = a[a.find("--dir") + 1]
	_run.call_deferred()


func _run() -> void:
	PalAccount.offline = true
	PalNet.keep_session = false
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	for f in 5:
		await process_frame
	main.locker.cloud = {}
	main.locker.persist = false
	main.profile.cloud = false
	main.profile.persist = false
	main.settings.data.name = "Godot"
	main.settings.data.setup.cls = "sniper"
	n = main.net
	n.opts = {"host": "127.0.0.1", "port": 9000, "path": "/", "secure": false, "ice": []}
	var i := 0
	var end := Time.get_ticks_msec() + 170000
	while Time.get_ticks_msec() < end:
		var f := "%s/cmd-%d.json" % [dir, i]
		if FileAccess.file_exists(f):
			var c = JSON.parse_string(FileAccess.get_file_as_string(f))
			if c is Dictionary:
				if c.do == "quit":
					break
				var out = await _do(c)
				var w := FileAccess.open("%s/rep-%d.tmp" % [dir, i], FileAccess.WRITE)
				w.store_string(JSON.stringify(out))
				w.close()
				DirAccess.rename_absolute("%s/rep-%d.tmp" % [dir, i], "%s/rep-%d.json" % [dir, i])
				i += 1
		await process_frame
	n.leave()
	await process_frame
	quit()


func _wait(cond: Callable, sec: float) -> bool:
	var end := Time.get_ticks_msec() + sec * 1000
	while Time.get_ticks_msec() < end and not cond.call():
		await process_frame
	return cond.call()


func _do(c: Dictionary):
	var s: Sim = main.sim
	match c.do:
		"host":
			main.net_host()
			await _wait(func(): return n.mode == "host", 15)
			return n.code
		"join":
			main.net_join(c.code)
			return await _wait(func(): return n.mode == "guest" and n.roster.size() == 2, 15)
		"ready":
			n.set_ready(true)
			return true
		"start":
			n.pick.merge(c.pick, true)
			n.broadcast_lobby()
			for r in n.roster:
				r.ready = true
				if r.id == "g1":
					r.team = "b"
			var why := n.start_block()
			if why == "":
				main.net_start()
				_tough()
			return why
		"raid":
			s.start_raid()
			return true
		"spawn":   # one of every raider the wire knows, held still
			for code in c.list:
				if code.begins_with("boss:"):
					s.spawn_boss(code.substr(5))
				else:
					s.spawn_enemy_at(code, c.x, c.y)
			return s.enemies.size()
		"pits":
			for k in 3:
				var t := s.terr.find(PalMaps.T_CRACK)
				if t >= 0:
					s.make_pit(t)
			return s.terr_log.size()
		"wall":
			var p: Dictionary = s.players.host
			for d in [[0, 1], [1, 0], [0, -1], [-1, 0], [1, 1], [-1, -1], [2, 0], [0, 2], [-2, 0], [0, -2]]:
				var t: Dictionary = s.build_eval(p, floori(p.x) + d[0], floori(p.y) + d[1], 0, false)
				if t.ok:
					p.bcd = 0.0
					s.do_build(p, t.i, t.j, 0, false)
					return true
			return false
		"chapter":
			s.change_chapter(1)
			return true
		"kill":   # the guest's shot drops one raider
			for e in s.enemies:
				if not e.dead and e.type != "boss" and e.type != "drone":
					s.hurt_enemy(e, 99999.0, "g1")
					return true
			return false
		"foe":   # one raider near the guest, for its own gun to drop
			s.enemies.clear()
			for a in 16:
				var at := Vector2(c.x, c.y) + Vector2.from_angle(a * TAU / 16) * 2.0
				if s.inb(floori(at.x), floori(at.y)) and s.walls[s.idx(floori(at.x), floori(at.y))] == null and s.height_ray_clear(c.x, c.y, at.x, at.y):
					s.spawn_enemy_at("rifle", at.x, at.y)
					return true
			return false
		"shoot":   # the real aiming stick, pushed at the raider until he drops
			await _wait(func(): return not s.enemies.is_empty(), 4)
			await _wait(func():
				if s.enemies.is_empty():
					return true
				var e: Dictionary = s.enemies[0]
				main.inp.mode = "touch"
				main.inp.stick_aim.merge({"id": 0, "mag": 1.0, "v": (main.v.iso(e.x, e.y) - main.v.iso(s.player.x, s.player.y)).normalized()}, true)
				return false, 7)
			main.inp.stick_aim.id = -1
			main.inp.mode = "mouse"
			return true
		"end":
			if s.pvp() != "":
				s.end_pvp("a" if s.pvp() == "base" else "host")
			else:
				s.end_game(c.win)
			return true
		"lists":
			return {"ecode": PalNet.ECODE, "trails": PalLocker.catalog().TRAILS.keys(), "ammo": Sim.AMMO.map(func(x): return x.id), "classes": Pal.CLASS_IDS, "maps": PalMaps.MAP_IDS,
				"cos": PalLocker.catalog().COS.map(func(x): return "%s:%s" % [x.get("c", x.get("cat", "")), x.id]) if PalLocker.catalog().get("COS") is Array else []}
		"state":
			return _state()
	return null


func _tough() -> void:
	for p in main.sim.players.values():
		p.max = 99999.0
		p.hp = 99999.0


static func _hash(a) -> int:
	var h := 0
	for k in a.size():
		h = (h * 31 + roundi(a[k] * 4) + 7) % 1000000007
	return h


func _state() -> Dictionary:
	var s: Sim = main.sim
	var walls := []
	for k in s.walls.size():
		var w = s.walls[k]
		if w != null:
			walls.append("%d:%d%s" % [k, w.mat, "d" if w.door else ""])
	var foes := {}
	for e in s.enemies:
		if not e.get("dead", false):
			var t: String = "boss:" + str(e.boss) if e.type == "boss" else e.type
			foes[t] = foes.get(t, 0) + 1
	var ps := {}
	for p in s.players.values():
		ps[p.id] = {"name": p.name, "cls": p.cls, "team": p.team, "x": snappedf(p.x, 0.01), "y": snappedf(p.y, 0.01), "alive": p.alive, "kills": p.kills, "sal": int(p.sal)}
	return {"in": n.in_game and not main.demo, "mode": s.game.mode, "pvp": s.game.pvp, "map": s.map_id, "size": s.game.size, "N": s.N, "terr": _hash(s.terr), "heights": _hash(s.heights),
		"nodes": s.nodes.size(), "cores": s.cores.size(), "walls": walls, "phase": s.game.phase, "won": s.game.won, "wave": int(s.game.wave), "chapter": int(s.game.get("chapter", 0)),
		"foes": foes, "players": ps, "pits": s.terr.count(PalMaps.T_PIT), "plat": n.roster.map(func(r): return "%s:%s" % [r.id, r.get("plat", "")]),
		"us": [int(s.game.us.level), int(s.game.us.lives)] if s.understrip() else [], "code": n.code}
