extends SceneTree
## Offline. Run with --headless --fixed-fps 60 after importing the art library.

var failures := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	PalAccount.offline = true
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.locker.persist = false
	main.profile.persist = false
	main.settings.data.models3d = true
	main.setup_3d()
	var expected := {"bust": 7, "plumes": 17, "jackpot": 14, "dissolved": 8, "abducted": 7}
	for id in expected:
		main.locker.eq.fx = id
		main.start_game()
		await process_frame
		await process_frame
		var f: V3Fx = main.v3.fx
		check(not f.has_kill_model("missing_finisher"), "missing GLB keeps the painted path")
		check(main.v3.warmup.done.has("kill|" + id), id + " prewarmed")
		var parts: Array = f.kpieces.get(id, [])
		print(id, " ", parts.map(func(p): return p.role + str(p.index)))
		check(parts.size() == expected[id], id + " moving parts")
		if parts.is_empty():
			continue
		f.kill_effect(7, 7, id)
		var node: Node3D = f.kills.back().node
		var highest := 0.0
		for tick in 147:
			f.kills.back().age = tick / 60.0
			f.frame(0)
			for i in parts.size():
				var child: MeshInstance3D = node.get_child(i)
				var box := child.global_transform * child.get_aabb()
				highest = maxf(highest, box.end.y)
				if tick == 128:
					match parts[i].role:
						"Card":
							check(child.basis.z.y < -0.99, "card face down")
						"Feather":
							check(box.end.y < 0.12, "feather settled")
						"Reel":
							check(child.rotation.is_zero_approx(), "seven locked")
						"Slime":
							check(box.end.y < 0.1, "slime melted")
						"Passenger":
							check(box.position.y > 0.9, "passenger lifted")
		print(id, " highest point ", highest)
		check(highest < 1.9, id + " clears ceiling")
		f.frame(0.1)
		check(f.kills.is_empty() and not node.visible, id + " parked")
		f.kill_effect(7, 7, id)
		f.frame(0.3)
		check(f.kills.back().node == node and node.visible, id + " reused")
		if id == "jackpot":
			var enemy = main.sim.spawn_enemy_at("rifle", 7, 7)
			f.frame(0.1)
			var cabinet: MeshInstance3D = node.get_child(0)
			check(cabinet.material_override.albedo_color.a <= 0.21, "raider remains visible")
			enemy.dead = true
			f.frame(0.1)
			check(cabinet.material_override.albedo_color.a > 0.99, "normal opacity restored")
		f.clear()
	print("PASS" if failures == 0 else "FAIL")
	quit(int(failures != 0))
