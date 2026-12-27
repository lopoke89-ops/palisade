extends SceneTree
## the quarry's ground after collapses, tile by tile, is exactly what a full rebuild makes; and what each costs
func _init(): _run.call_deferred()
func _run():
	PalAccount.offline = true; PalNet.keep_session = false
	var m = load("res://main.tscn").instantiate(); root.add_child(m)
	await process_frame
	m.locker.persist = false; m.profile.persist = false
	m.settings.data = PalSettings.new().data
	m.setup_3d(); m.start_game(); m.set_process(false)
	var bad = 0
	for size in ["std", "xl"]:
		for seed in [103, 7, 55]:
			m.game_n += 1
			m.sim.new_game(seed, "normal", {}, {"map": "quarry", "size": size, "mode": "5"})
			var s: Sim = m.sim
			m.v3.frame(0.016); await process_frame
			var W = m.v3.world
			var cost = []; var pits = 0
			while s.terr.has(PalMaps.T_CRACK) and pits < 12:
				var k = s.terr.find(PalMaps.T_CRACK)
				s.set_terr(k, PalMaps.T_PIT)
				if pits % 4 == 3 and s.terr.has(PalMaps.T_CRACK): s.set_terr(s.terr.rfind(PalMaps.T_CRACK), PalMaps.T_PIT)   # two in one frame
				pits += 1
				var kids = W.terr_root.get_child_count()
				var t0 = Time.get_ticks_usec()
				W.frame(0.016)
				cost.append(Time.get_ticks_usec() - t0)
				if W.terr_root.get_child_count() != kids: bad += 1; print("BAD: rebuilt everything")
				var got: Array = W.ground_mi.mesh.surface_get_arrays(0)
				var cuts = W.ground_cuts.duplicate()
				for ch in W.terr_root.get_children(): ch.free()
				W._build_terrain()
				var want: Array = W.ground_mi.mesh.surface_get_arrays(0)
				if got != want or cuts != W.ground_cuts: bad += 1; print("BAD: ", size, " ", seed, " pit ", pits)
				await process_frame
			# a drum gone: everything is built again
			var d = s.terr.find(PalMaps.T_DRUM)
			if d >= 0:
				var was = W.drums.size()
				s.set_terr(d, PalMaps.T_GROUND); W.frame(0.016)
				if W.drums.size() != was - 1: bad += 1; print("BAD: drum still burning")
			cost.sort()
			print("PATCH ", size, " seed ", seed, ": ", pits, " collapses, world frame median %.2f ms, worst %.2f ms" % [cost[cost.size() / 2] / 1e3, cost[-1] / 1e3])
	print("PATCH ", "ok" if bad == 0 else "FAILED %d" % bad)
	quit(1 if bad else 0)
