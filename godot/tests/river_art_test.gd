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
	load_map({"map":"yard"})
	var yard := world.yard_soil
	for size in ["std","xl"]:
		load_map({"map":"river","size":size})
		check(world.river_art and world.forts != null and world.timber_active, "river modules " + size)
		check(world.yard_soil != yard and not world.yard_soil.get_shader_parameter("has_detail"), "independent soil")
		check(world.yard_soil.get_shader_parameter("mask_on") == 0.0, "no Yard wheel tracks")
		var bridges := 0
		for j in s.N:
			for i in s.N:
				if s.t_at(i,j) == PalMaps.T_BRIDGE:
					bridges += 1
				if s.t_at(i,j) != PalMaps.T_WATER:
					continue
				var flags := world.shore_edges(i,j) - Vector2(i,j) * 16
				var bit := 1
				for d in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
					if s.inb(i+d.x,j+d.y):
						var tile := s.t_at(i+d.x,j+d.y)
						var dry := tile not in [PalMaps.T_WATER, PalMaps.T_BRIDGE]
						check(bool(int(flags.x) & bit) == dry, "ordinary shoreline")
						check(bool(int(flags.y) & bit) == (dry and tile != PalMaps.T_LOW), "flood shoreline")
					bit *= 2
		check(bridges == (4 if size=="std" else 6), "bridge tiles " + size)
		var overlay := world.flood_mi
		s.game.phase = "raid"
		s.game.wave = 3
		for dt in [13.9,0.2,24.0]:
			s.update_flood(dt)
			world.frame(1.0)
			check(overlay == world.flood_mi and overlay.visible == s.flood_on, "flood toggles in place")
		main.settings.data.build = false
		world.frame(1.0)
		check(world.yard_soil.get_shader_parameter("grid_visibility") == 0.0, "grid off")
		main.settings.data.build = true
		world.frame(1.0)
		check(world.yard_soil.get_shader_parameter("grid_visibility") > 0.8, "grid on")
		print("checked ", size, " bridges, water, grid and terrain")
	var atlas := world.block_atlas
	world.block_atlas = null
	load_map({"map":"river"})
	check(not world.river_art and world.yard_soil == null and not world.timber_active, "fallback")
	world.block_atlas = atlas
	for mode in ["base","ffa"]:
		load_map({"map":"river","pvp":mode,"my_id":"a","roster":[
			{"id":"a","team":"a","name":"A","cls":"soldier"},{"id":"b","team":"b","name":"B","cls":"soldier"}]})
		check(not world.river_art and world.forts == null and not main.v3.use_yard_light(), "PvP " + mode)
	load_map({"map":"river"})
	s.game.mode = "campaign"
	check(not world._river_ready(), "campaign excluded")
	load_map({"mode":"understrip"})
	check(world.tunnels != null and not world.river_art and world.yard_soil == null, "tunnel transition")
	load_map({"map":"yard"})
	check(world.yard_soil == yard and yard.get_shader_parameter("has_detail"), "Yard soil restored")
	print("FAIL" if failed else "PASS")
	quit(int(failed))
