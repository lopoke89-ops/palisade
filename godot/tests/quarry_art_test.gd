extends SceneTree
## Offline renderer contract. Run with --headless --fixed-fps 60.
var main
var s: Sim
var world: V3World
var failed := false


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)


func load_map(options: Dictionary) -> void:
	main.game_n += 1
	s.new_game(103, "normal", {}, options)
	var terrain = s.terr.duplicate()
	var nodes := s.nodes.duplicate(true)
	main.v.cam_snap(s.player.x, s.player.y, 0)
	main.v3.frame(0.0)
	check(s.terr == terrain and s.nodes == nodes, "render preserves terrain and resources")


func run() -> void:
	PalAccount.offline = true
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.settings.data.models3d = true
	main.settings.data.setup = PalSettings.new().data.setup
	main.setup_3d()
	main.start_game()
	main.set_process(false)
	s = main.sim
	world = main.v3.world
	for size in ["std","xl"]:
		for life in [1,3]:
			Quality3D.life = life
			load_map({"map":"quarry","size":size})
			var kit := world.quarry
			check(kit != null and kit.low == (life == 1), "detail level")
			if kit == null:
				quit(1)
				return
			check(kit.soil != null and kit.works != null, "Phase 3 texture and mine kit")
			check(world.ground_mi.material_override == kit.soil, "Quarry floor uses its own shader")
			check(kit.decor.size() >= 3, "perimeter placed")
			var fallback := V3World.QuarryKit.new()
			fallback.enrich(s,"res://missing_mine_works.res")
			check(fallback.soil == null, "missing secondary kit keeps Phase 2")
			for ramp in s.lay.ramps:
				var edge := V3Mesh.new()
				world.scenery._edge(edge,"n" if ramp[1]==0 else "e",ramp[0] if ramp[1]==0 else ramp[1])
				check(edge.size() == 0, "clear entry")
			print(world.scenery.out_dress.placed, " skipped ",world.scenery.out_dress.skipped)
			var anchors := world.drums.duplicate(true)
			check(anchors.size() == s.terr.count(PalMaps.T_DRUM), "every drum has a flame")
			for d in anchors:
				check(s.terr[s.idx(int(d[0]), int(d[1]))] == PalMaps.T_DRUM, "flame coordinates")
			var batch := V3Mesh.new()
			for id in 4:
				kit.stamp(batch, id, Vector3.ZERO, Vector3.ONE)
			check(batch.cols.size() == batch.size() and batch.uv2.size() == batch.size(), "complete batch")
			check(batch.commit().get_aabb().is_equal_approx(AABB(Vector3.ZERO, Vector3.ONE)), "unit bounds")
			var k := s.terr.find(PalMaps.T_CRACK)
			var props := kit.props
			s.make_pit(k)
			world.frame(0.0)
			check(s.terr[k] == PalMaps.T_PIT and world.terrain_changes == s.terr_log.size(), "collapse rebuilt")
			check(world.quarry == kit and world.drums == anchors, "kit reused and flames stable")
			check(props != null and kit.props == props, "collapse reuses unchanged props")
			s.set_terr(s.terr.find(PalMaps.T_DRUM), PalMaps.T_GROUND)
			world.frame(0.0)
			check(kit.props != props and world.drums.size() == anchors.size()-1, "changed prop invalidates cache")
			check(not V3World.QuarryKit.new().setup(s, "res://missing_kit.res"), "absent resource")
			print(size, " life ", life, " vertices ", batch.size())
	s.game.mode = "campaign"
	check(not V3World.QuarryKit.new().setup(s), "campaign excluded")
	load_map({"map":"quarry","pvp":"base","my_id":"a","roster":[
		{"id":"a","team":"a","name":"A","cls":"soldier"},{"id":"b","team":"b","name":"B","cls":"soldier"}]})
	check(world.quarry == null, "PvP excluded")
	load_map({"map":"river"})
	check(world.quarry == null and world.river_art, "river restored")
	print("FAIL" if failed else "PASS")
	quit(int(failed))
