extends SceneTree
## One timed match for the map benchmark. Run it through dev/bench/bench3d.py, which gives it a throwaway profile, repeats
## it and compares versions (dev/bench/README.md). Needs a window and --fixed-fps 60, so every run plays the same frames:
##   godot --path godot --audio-driver Dummy --rendering-driver opengl3 --resolution 1600x900 --fixed-fps 60 \
##     --script res://tests/bench3d.gd -- out=<file.json> [map=quarry] [size=std|xl] [mode=5] [preset=high|low]
##     [phases=calm,raid,terrain,blast,fx,mate,reload] [fx=<equipped kill effect>] [warm=on|off] [seed=103] [view=0|1|2]
## Phases: calm (nobody about), raid (28 raiders and the map's boss, everyone shooting), terrain (that, while walls fall
## and the map changes: pits, floods), blast (that, with a big explosion every third of a second), fx (each Understrip
## kill effect twice, far apart: first use against repeat), reload (the same match started again and again: memory).
## only=<kill effect> keeps fx to that one. mate: a teammate drops in wearing the `only` effect, and it's first seen two
## seconds later. pvp=ffa|base plays that instead (calm, fx and mate only). net=host plays as an online host with nobody connected. warm=off skips the loading-time warm-up.

const RAIDERS := ["rifle", "gren", "fire", "breach", "shield", "medic", "spotter"]
const CROWD := 28
const FRAMES := {"calm": 200, "raid": 480, "terrain": 480, "blast": 360, "fx": 1500, "mate": 460}
const COLS := ["wall", "script", "view", "world", "people", "effects", "draw2d", "rcpu", "rgpu", "draws", "prims"]

var main
var s: Sim
var opt := {"map": "yard", "size": "std", "mode": "5", "preset": "high", "phases": "calm,raid,terrain,blast,reload", "fx": "none",
	"only": "", "net": "solo", "pvp": "", "warm": "on", "seed": "103", "view": "0", "out": ""}
var rows: Array = []   # a row of COLS for every frame, in microseconds (the last two are counts)
var phase_at: Array = []   # [phase, its first row]
var marks: Array = []   # [row, what was set off in it]
var spots: Array = []   # open squares round the fight
var boss = null
var clk_a: Clock
var clk_b: Clock
var last := 0


## one runs before every other node's _process and one after: the gap is the game's own script time
class Clock extends Node:
	var t := 0
	func _process(_dt: float) -> void:
		t = Time.get_ticks_usec()


func _init() -> void:
	_run.call_deferred()


func _start() -> void:
	var S: Dictionary = PalSettings.new().data.setup
	S.map = opt.map
	S.size = opt.size
	S.mode = opt.mode
	S.cls = "soldier"
	main.settings.data.setup = S
	main.start_game()
	main.game_n += 1
	s = main.sim
	var o: Dictionary = main._game_opt()
	o.pvp = opt.pvp
	s.new_game(int(opt.seed), "normal", {}, o)   # the same match every run
	seed(int(opt.seed))
	main.v.cam_snap(s.player.x, s.player.y)
	boss = null
	main.net.mode = opt.net
	if opt.warm == "off":
		main.v3.warmup.ran = main.v3.warmup._match()


func _keep() -> void:
	if main.menus.screen == "pause":   # the window lost focus
		main.menus.close()
	s.game.paused = false
	for p in s.players.values():
		p.hp = p.max
	for c in s.cores:
		c.hp = c.max
	s.core.hp = s.core.max
	if s.game.phase == "build":
		s.game.timer = maxf(s.game.timer, 30.0)
	if boss != null and not boss.dead:
		boss.hp = boss.max


func _open_spots() -> void:
	spots.clear()
	var c := Vector2(s.player.x, s.player.y) if s.understrip() else Vector2(s.core.i + 0.5, s.core.j - 1.5)
	var list: Array = []
	for j in range(1, s.N - 1):
		for i in range(1, s.N - 1):
			var d := c.distance_to(Vector2(i + 0.5, j + 0.5))
			if d > 1.8 and d < 6.5 and not s.solid_tile(i, j, false) and s.walls[s.idx(i, j)] == null and s.terr[s.idx(i, j)] != PalMaps.T_CRACK:
				list.append([d + Pal.hash2(i, j) * 3.0, i + 0.5, j + 0.5])
	list.sort()
	spots = list


## keep the crowd at CROWD, the boss alive and the player shooting the nearest raider
func _fight(n: int) -> void:
	if s.game.phase != "raid" and not s.understrip():
		s.game.wave = 4
		s.start_raid()
	if s.game.has("queue"):
		s.game.queue.clear()
	if boss == null and not s.understrip():
		boss = s.spawn_boss(s.boss_of(5) if s.boss_of(5) != "" else "butcher")
	var alive := 0
	for e in s.enemies:
		if not e.dead:
			alive += 1
	var k := s.next_id
	while alive < CROWD and not spots.is_empty():
		var at: Array = spots[(k * 7) % spots.size()]
		s.spawn_enemy_at(RAIDERS[k % 7], at[1], at[2])
		k += 1
		alive += 1
	if n % 6 == 0:
		var best = null
		var bd := 1e9
		for e in s.enemies:
			var d := Vector2(e.x - s.player.x, e.y - s.player.y).length_squared()
			if not e.dead and d < bd:
				bd = d
				best = e
		if best != null:
			s.player.aim = Vector2(best.x - s.player.x, best.y - s.player.y).normalized()
			s.fire(s.player, s.player.aim.angle(), 1, s.player.gun)


func _terrain(n: int) -> void:
	if n == 0:
		for q in 24:
			if q * 2 < spots.size():
				var at: Array = spots[spots.size() - 1 - q * 2]
				s.walls[s.idx(floori(at[1]), floori(at[2]))] = Pal.make_wall(q % 3, false)
		s.mark_flow()
		_mark("24 walls up")
	if s.map_id == "river" and n in [40, 260]:
		s.game.flood.t = s.FLOOD.delay if n == 40 else s.FLOOD.delay + s.FLOOD.len
		_mark("flood" if n == 40 else "flood falls")
	if n % 40 == 20:
		var k: int = s.terr.find(PalMaps.T_CRACK)
		if k >= 0:
			s.make_pit(k)
			_mark("pit")
	if n % 16 == 8:
		for k in s.walls.size():
			if s.walls[k] != null and s.walls[k].mat != 3:
				s.damage_wall(k, 1e6)
				_mark("wall down")
				break


func _blast(n: int) -> void:
	if n % 20 == 0 and not spots.is_empty():
		var at: Array = spots[(n / 20 * 5) % spots.size()]
		s.explode(at[1], at[2], 2.2, 1.5, s.player.id)
		_mark("blast")


func _finishers(n: int) -> void:
	if n % 150 == 0 and (opt.only == "" or n <= 150):
		var id: String = opt.only if opt.only != "" else CosArt.US_FX[(n / 150) / 2 % CosArt.US_FX.size()]
		s.ev({"k": "killfx", "x": s.player.x - 1.5, "y": s.player.y - 1.5, "fx": id, "id": s.player.id})
		_mark(id + (" first" if (n / 150) % 2 == 0 else " again"))


func _mate(n: int) -> void:
	if n == 0:
		var p := s.make_player("mate", "sniper", 1)
		p.x = s.player.x + 1.0
		p.y = s.player.y
		p.cosS = "std|class|std|" + opt.only
		s.kit_up(p)
		if s.understrip():
			SimUnderstrip.kit_out(p)
		s.players["mate"] = p
		_mark("a teammate drops in")
	elif n in [120, 290]:
		s.ev({"k": "killfx", "x": s.player.x - 1.5, "y": s.player.y - 1.5, "fx": s.players["mate"].kfx, "id": "mate"})
		_mark(opt.only + (" first" if n == 120 else " again"))


func _mark(what: String) -> void:
	marks.append([rows.size(), what])


## the frame just finished, as a row; called as the next one starts
func _row() -> void:
	var now := Time.get_ticks_usec()
	var v3 = main.v3
	var rid := root.get_viewport_rid()
	rows.append([now - last, clk_b.t - clk_a.t, v3.frame_us, v3.parts_us[0], v3.parts_us[1], v3.parts_us[2], main.draw_us,
		roundi(RenderingServer.viewport_get_measured_render_time_cpu(rid) * 1000), roundi(RenderingServer.viewport_get_measured_render_time_gpu(rid) * 1000),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))])
	last = now


func _memory() -> Dictionary:
	return {"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)), "nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"resources": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)), "orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"ram_mb": Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, "video_mb": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		"buffers_mb": Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0}


## a fingerprint of the fight: two versions timed on the same frames must end each phase with the same one
func _state() -> String:
	var a := [s.rng.state, s.enemies.size(), s.bullets.size(), snappedf(s.game.time, 0.001), s.terr_log.size()]
	for e in s.enemies:
		a.append(Vector2(e.x, e.y).snappedf(0.001))
	return str(a).md5_text()


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
	PalAccount.offline = true
	PalNet.keep_session = false
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 5:
		await process_frame
	main.locker.persist = false
	main.profile.persist = false
	main.settings.data = PalSettings.new().data
	main.settings.data.models3d = true
	main.settings.data.gfx3d = Quality3D.preset(opt.preset)
	main.apply_settings()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	main.setup_3d()
	if main.v3 == null:
		printerr("BENCH no 3D view: is the art imported?")
		quit(2)
		return
	main.locker.eq.fx = opt.fx
	clk_a = Clock.new()
	clk_a.process_priority = -1000000
	clk_b = Clock.new()
	clk_b.process_priority = 1000000
	root.add_child(clk_a)
	root.add_child(clk_b)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	for i in 5:
		await process_frame

	var t0 := Time.get_ticks_usec()
	_start()
	await process_frame
	await process_frame
	var load_ms := (Time.get_ticks_usec() - t0) / 1000.0
	var warm_ms: float = main.v3.warmup.last_us / 1000.0
	if int(opt.view) > 0 and main.v3.inspector.allowed(main):
		main.v3.inspector.enter(main)
		main.v3.inspector.mode = int(opt.view)
	for i in 60:
		_keep()
		await process_frame
	_open_spots()
	var states := {}
	last = Time.get_ticks_usec()
	for phase in opt.phases.split(","):
		if not FRAMES.has(phase):
			continue
		phase_at.append([phase, rows.size()])
		for n in (320 if phase == "fx" and opt.only != "" else FRAMES[phase]):
			_keep()
			if phase in ["raid", "terrain", "blast"]:
				_fight(n)
			match phase:
				"terrain":
					_terrain(n)
				"blast":
					_blast(n)
				"fx":
					_finishers(n)
				"mate":
					_mate(n)
			await process_frame
			_row()
		states[phase] = _state()
	var mem_play := _memory()
	var reloads: Array = []
	if "reload" in opt.phases.split(","):
		for q in 8:
			t0 = Time.get_ticks_usec()
			_start()
			await process_frame
			await process_frame
			var ms := (Time.get_ticks_usec() - t0) / 1000.0
			for i in 20:
				_keep()
				await process_frame
			var M := _memory()
			M.load_ms = ms
			reloads.append(M)
	var out := {"opt": opt, "cols": COLS, "rows": rows, "phases": phase_at, "marks": marks, "states": states, "load_ms": load_ms, "warm_ms": warm_ms,
		"memory": mem_play, "reloads": reloads, "size": [root.size.x, root.size.y], "gpu": RenderingServer.get_video_adapter_name(),
		"engine": Engine.get_version_info().string, "video": RenderingServer.get_current_rendering_method()}
	var f := FileAccess.open(opt.out, FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	print("BENCH done ", opt.map, " ", opt.size, " ", opt.preset, " frames ", rows.size())
	quit(0)
