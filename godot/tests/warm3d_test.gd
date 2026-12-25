extends SceneTree
## A raid's models and see-through shaders are made ready while the match loads (scripts/view3d/v3_warm.gd): every
## raider, every boss of an endless Yard run and the player's own tracer and kill effect then come on, fight, die and
## fade without the 3D view loading anything new, which is what used to freeze a frame.
##   godot --headless --fixed-fps 60 --path godot --script res://tests/warm3d_test.gd           # exit 0 = pass
## Headless, nothing is really drawn. With a window (xvfb-run, --rendering-driver opengl3) the hidden draws run too.

var main
var bad := 0


func check(ok: bool, what: String) -> void:
	print("  ok   " if ok else "  FAIL ", what)
	if not ok:
		bad += 1


func loaded() -> Dictionary:
	var out := {}
	for f in main.v3.lib.scenes:
		out[f] = true
	for k in V3Actors.layer_shaders:
		out["shader " + str(k)] = true
	return out


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	PalAccount.offline = true
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.locker.persist = false
	main.profile.persist = false
	main.locker.eq.trail = "neontube"
	main.locker.eq.fx = "skull"
	main.settings.data.models3d = true
	main.settings.data.setup = {"map": "yard", "size": "std", "mode": "endless", "diff": "normal", "mods": [], "cls": "soldier"}
	main.setup_3d()
	main.start_game()
	var s: Sim = main.sim
	var V = main.v3
	check(V.warmup.due(), "a new match has things to make ready")
	await process_frame
	await process_frame
	var W: V3Warm = V.warmup
	check(not W.due(), "and it's done with the match's first frame")
	print("  took %.0f ms" % (W.last_us / 1000.0))
	for id in V3Actors.RAIDERS + ["butcher", "demolisher", "storm"]:
		check(W.done.has("enemy:" + id) and V.actors.pool.get("enemy:" + id, []).size() == 1, id + " is waiting off stage")
	check(W.done.has("trail|neontube") and W.done.has("trail|std"), "the player's tracer and the raiders'")
	check(W.done.has("kill|skull"), "the player's kill effect")
	check(V.fx.kills.is_empty() and V.fx.bullets.is_empty() and not V.fx.props.keys().any(func(k): return str(k).begins_with("warm_")), "nothing of it is left in the match")

	# it may not touch the match: the same random numbers and the same sim after another go
	W.done.clear()
	var before := [s.rng.state, s.enemies.size(), s.bullets.size(), s.fires.size(), s.game.time, var_to_str(s.player.hp)]
	seed(5)
	W.run()
	var r := randi()
	seed(5)
	check(r == randi() and before == [s.rng.state, s.enemies.size(), s.bullets.size(), s.fires.size(), s.game.time, var_to_str(s.player.hp)], "the match and its random numbers are untouched")

	# everyone comes on, dies and fades
	var had := loaded()
	s.game.wave = 0
	s.start_raid()
	s.game.queue = []
	s.game.spawnT = 99.0
	for id in V3Actors.RAIDERS:
		s.spawn_enemy_at(id, s.core.i + 3.0, s.core.j + 3.0)
	for id in ["butcher", "demolisher", "storm"]:
		var b: Dictionary = s.spawn_boss(id)
		b.x = s.core.i + 4.0
		b.y = s.core.j + 2.0
	for i in 40:
		s.player.hp = s.player.max
		await process_frame
	check(V.actors.recs.size() >= 10, "all ten are on stage")
	for e in s.enemies.duplicate():
		if not e.get("dead", false):
			s.hurt_enemy(e, 1e6, s.player.id)
	for i in 200:
		s.player.hp = s.player.max
		s.core.hp = s.core.max
		await process_frame
	var fresh := loaded().keys().filter(func(k): return not had.has(k))
	check(fresh.is_empty(), "nothing new was loaded in the fight " + str(fresh))

	# the next match has it all already
	main.start_game()
	await process_frame
	await process_frame
	check(W.last_new.is_empty(), "a second match has nothing left to do " + str(W.last_new))
	var was := Quality3D.shadows
	Quality3D.shadows = 0 if was != 0 else 2
	check(W.due(), "other quality settings draw it all again (they change the shaders)")
	Quality3D.shadows = was
	main.queue_free()
	for i in 5: await process_frame
	print("PASS" if bad == 0 else "FAIL (%d)" % bad)
	quit(0 if bad == 0 else 1)
