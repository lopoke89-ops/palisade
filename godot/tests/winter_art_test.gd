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
			load_map({"map":"frost","size":size})
			var w := world.winter
			check(w != null and w.soil == world.ground_mi.material_override,"snow kit active")
			if w==null:
				quit(1)
				return
			check(not V3World.WinterKit.new().setup(s,"res://missing-kit.res"),"missing file returns old look")
			var connectors := 0
			for j in s.N:
				for i in s.N:
					var k := s.idx(i,j)
					var g := V3Mesh.new()
					world._frost_tile(g,V3Mesh.new(),i,j)
					var rise := 1 if s.connectors[k] else 0
					connectors += rise
					check(g.verts[0].is_equal_approx(Vector3(i,(s.heights[k]+rise)*View3D.TER,j)), "north edge")
					check(g.verts[2].is_equal_approx(Vector3(i+1,s.heights[k]*View3D.TER,j+1)), "south edge")
			check(connectors==12,"all connectors intact")
			print(size," life ",life," terrain verified")
	load_map({"mode":"campaign"})
	for ch in 4:
		if ch:
			s.change_chapter(ch)
			main.v3.frame(0.0)
		check(world.winter!=null,"chapter "+str(ch))
		if ch==1:
			check(world.river_art and world.flood_mi!=null,"winter river")
		if ch==2:
			check(world.quarry!=null,"winter quarry")
			var k:=s.terr.find(PalMaps.T_CRACK)
			var ground:=world.ground_mi
			s.make_pit(k)
			world.frame(0.0)
			check(world.ground_mi==ground and s.terr[k]==PalMaps.T_PIT,"incremental pit")
		if ch==3:
			s.game.wave=12
			s.start_raid()
			world.frame(0.0)
			check(world.winter.soil.get_shader_parameter("storm"),"whiteout")
	load_map({"map":"frost","pvp":"base","my_id":"a","roster":[
		{"id":"a","team":"a","name":"A","cls":"soldier"},{"id":"b","team":"b","name":"B","cls":"soldier"}]})
	check(world.winter==null,"PvP untouched")
	load_map({"map":"yard"})
	check(world.winter==null and world.yard_soil!=null,"Yard restored")
	print("FAIL" if failed else "PASS")
	quit(int(failed))
