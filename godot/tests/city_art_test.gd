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
	for life in [0,1,3]:
		Quality3D.life=life
		load_map({"mode":"blackout","map":"yard","size":"std"})
		var street := world.street
		check(street!=null and street.soil==world.ground_mi.material_override,"street material")
		if street==null:
			quit(1)
			return
		check(not V3World.StreetKit.new().setup(s,"res://missing-city.res"),"missing kit falls back")
		check(street.centers.size()==9,"district count")
		for id in street.centers:
			var q:Vector2=street.centers[id]
			check(street.district(int(q.x),int(q.y))==id,"district at "+id)
		var batch:=V3Mesh.new()
		batch.anchor=Vector2(3.5,4.5)
		for id in street.IDS:
			street.piece(batch,id,Vector3.ZERO,Vector3.ONE)
		check(batch.size()>0 and batch.uv2.size()==batch.verts.size(),"geometry")
		for anchor in batch.uv2:
			if anchor!=batch.anchor: check(false,"fade anchor");break
		var d=world.scenery.dress
		if d!=null:
			for dark in [true,false]:
				s.game.dark=dark
				for step in 20:
					s.game.time+=.1
					d.frame(.1)
				for key in d.dist:
					check(d.dist[key].lit!=dark,"power "+key)
		load_map({"map":"yard"})
		check(world.street==null and world.yard_soil!=null,"Yard restored")
	print("FAIL" if failed else "PASS")
	quit(int(failed))
