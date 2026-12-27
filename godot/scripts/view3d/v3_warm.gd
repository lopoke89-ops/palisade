class_name V3Warm
extends RefCounted
## What a raid brings on, built and drawn once while the match loads, so the first of each doesn't stall the frame it
## turns up in. Three things used to land mid-raid, in the one frame that first needed them:
## - a raider's or boss's model: loaded, its pieces merged, its texture arrays built (V3Actors._take);
## - the shaders of a material's first draw. The Compatibility renderer builds a shader when something is first drawn
##   with it, then once more for each way it's lit: beside a lamp and away from one are two programs;
## - the see-through copies a body, a kill effect or a stealthed soldier fades out with (V3Actors.fade).
## The first and third person views (F6) are a fourth: their haze, torch and perspective make every one of those shaders
## again, and the hands and the gun load with them. Where F6 works, all of it is drawn in those views too (_views).
## So each is drawn far under size beside a lamp and away from every lamp, solid and faded, with
## RenderingServer.force_draw(false): nothing of it reaches the screen. It all happens in the frame that builds the map,
## which is a load anyway. Only reads the sim, and never its random numbers.
## Online, a teammate's loadout comes after the map, or in the middle of a raid when they drop in. What they wear, shoot
## and kill with is then drawn just after they arrive, one thing at a time (_late), not in the frame of their first kill.

const V3 = preload("res://scripts/view3d/view3d.gd")
const RAID_FX := ["rocket", "shell", "slab", "charge", "sack", "weapon:frag", "weapon:molotov"]
const TINY := 0.01
const ENDLESS_WAVES := 15   # an endless run's bosses come round again after this many raids

var V   # View3D
var sim: Sim
var done := {}   # everything drawn so far, by look; a second match only draws what's new
var lit := []   # the quality settings `done` was drawn at: they change the shaders
var ran := []   # the match and settings of the last run
var dressed := {}   # player -> [skin and hat, tracer, kill effect] when last seen to
var next_late := 0   # the frame the next of a latecomer's things may be drawn in
const LATE_GAP := 6   # frames between them, and after the arrival itself, which loads their model
var last_us := 0   # how long the last run took
var last_new: Array = []   # and what it drew


func _init(view) -> void:
	V = view
	sim = view.sim


## the raiders and bosses this run can bring on, as V3Actors names them
func cast() -> Array:
	var out: Array = []
	if sim.pvp() != "":
		return out
	for t in V3Actors.RAIDERS:
		out.append("enemy:" + t)
	var bosses := {}
	if sim.understrip():   # raiders on every level, and this one's boss
		var here := UsDeep.boss_of(sim)
		if here != "":
			out.append("enemy:" + here)
		return out.filter(func(cid): return V.lib.has(cid))
	var waves := ENDLESS_WAVES if is_inf(sim.game.waves) else int(sim.game.waves)
	for w in range(1, waves + 1):
		bosses[sim.boss_of(w)] = true
		if sim.boss_of(w) != "" and sim.N > 16:
			bosses[sim.boss_partner(w)] = true
	if sim.has_mod("bossrush") or sim.has_mod("nightmare"):
		for b in sim.map_def.bosses:
			bosses[b] = true
	if sim.game.mode == "blitz":
		for b in Sim.BLITZ.order:
			bosses[b] = true
	bosses.erase("")
	for b in bosses:
		out.append("enemy:" + str(b))
	return out.filter(func(cid): return V.lib.has(cid))


func _now() -> Array:
	return [Quality3D.shadows, Quality3D.msaa]


func _match() -> Array:
	return [V.m.game_n, sim.map_id, sim.N, int(sim.game.us.level) if sim.understrip() else -1, _now()]


## a raid whose things aren't drawn yet: a new match, map or Understrip level, other quality settings, or a teammate's
## loadout that came later
func due() -> bool:
	return not (V.m.demo or sim.casino()) and (ran != _match() or _late())


func _late() -> bool:
	var now := Engine.get_process_frames()
	if now < next_late:
		return false
	for id in sim.players:
		var p: Dictionary = sim.players[id]
		var was = dressed.get(id)
		if was == null or was[2] != p.get("kfx", "none") or was[1] != p.get("trail", "std") or was[0] != p.get("cosS", ""):
			if next_late > 0:
				return true
			next_late = now + LATE_GAP
			return false
	next_late = 0
	return false


## a loading card, up from here to the frame's own draw. Drawn at once and by hand, as the frame that loads never gets
## to draw it. Only for the first match (or new settings): later ones have next to nothing left to do.
func cover() -> void:
	if lit == _now() or DisplayServer.get_name() == "headless":
		return
	var vp: Viewport = V.m.get_viewport()
	var size := vp.get_visible_rect().size
	var u := size.y / 720.0
	var cv := RenderingServer.canvas_create()
	var item := RenderingServer.canvas_item_create()
	var glow := RenderingServer.canvas_item_create()   # the 2D glows' own shader, first drawn with a raid's first flash
	RenderingServer.viewport_attach_canvas(vp.get_viewport_rid(), cv)
	RenderingServer.viewport_set_canvas_stacking(vp.get_viewport_rid(), cv, 1000, 0)
	RenderingServer.canvas_item_set_parent(glow, cv)
	RenderingServer.canvas_item_set_material(glow, V.m.glow_layer.material.get_rid())
	RenderingServer.canvas_item_add_circle(glow, size * 0.5, 2.0, Color.WHITE)
	V.m.glow_tex.draw_rect(glow, Rect2(size * 0.5, Vector2.ONE), false)
	RenderingServer.canvas_item_set_parent(item, cv)
	RenderingServer.canvas_item_add_rect(item, Rect2(Vector2.ZERO, size), Color("#14120f"))
	V.m.font.draw_string(item, Vector2(0, size.y * 0.5), "GETTING THE TUNNELS READY" if sim.understrip() else ("GETTING THE MATCH READY" if sim.pvp() != "" else "GETTING THE RAID READY"), HORIZONTAL_ALIGNMENT_CENTER, size.x, int(22 * u), Color("#dcd2ba"))
	vp.disable_3d = true
	RenderingServer.force_draw(true)
	vp.disable_3d = false
	RenderingServer.free_rid(item)
	RenderingServer.free_rid(glow)
	RenderingServer.free_rid(cv)


## called once a map is built, between the people's update and the effects' (which refills the batches used here)
func run() -> void:
	last_us = 0
	last_new = []
	var late := ran == _match() and not done.is_empty()   # play is on: draw one new thing and come back for the next
	ran = _match()
	next_late = Engine.get_process_frames() + LATE_GAP if late else 0
	var t0 := Time.get_ticks_usec()
	if _now() != lit:
		done.clear()
		lit = _now()
	var A: V3Actors = V.actors
	var F: V3Fx = V.fx
	var bodies: Array = []   # [node, its transform, was it visible, does it ever fade]
	var give_back: Array = []   # Callables that put things back
	for cid in cast():
		if _new(cid):
			var n := A._take(cid, A._id_model(cid)[1])
			if n != null:
				bodies.append([n, n.transform, true, true])
				give_back.append(A._park.bind(n, cid))
				var gun := ArtLibrary.named(n, "BackupGun") as Node3D   # the shieldbearer's, for when his shield breaks
				if gun != null:
					gun.visible = true
					give_back.append(gun.set_visible.bind(false))
	for k in A.recs:   # those already standing there: everyone's soldier, with what they'll hold, and Delgado
		if late and not bodies.is_empty():
			break
		var r: Dictionary = A.recs[k]
		if done.has(str(r.mkey)) or not _new("rec|" + str(r.mkey)):   # (a raider already in the raid is in the cast)
			continue
		bodies.append([r.node, r.node.transform, r.node.visible, r.kind == "player"])
		for nm in ["frag", "molotov", "rocket"]:
			var held := A._prop(r, nm)
			if held != null:
				give_back.append(held.set_visible.bind(held.visible))
				held.visible = true
	for kind in RAID_FX:
		if _new("fx|" + kind):
			var n := F._prop("warm_" + kind, kind)   # freed by the effects' own update: nothing asks for it again
			bodies.append([n, n.transform, true, false])
	var trails := {"std": true}
	for p in sim.players.values():
		trails[str(p.get("trail", "std"))] = true
	for key in trails:
		if late and not bodies.is_empty():
			break
		if _new("trail|" + key):
			var id := -1 - bodies.size()
			var n := F._bullet_node(id, key)
			if n != null:
				bodies.append([n, n.transform, true, false])
				give_back.append(F._park_bullet.bind(id))
	for p in sim.players.values():
		if late and not bodies.is_empty():
			break
		var fx := str(p.get("kfx", "none"))
		if fx != "none" and _new("kill|" + fx):
			F.kill_effect(p.x, p.y, fx)
			if not F.kills.is_empty() and F.kills.back().key == fx:
				var kf: Dictionary = F.kills.pop_back()
				bodies.append([kf.node, kf.node.transform, true, true])
				give_back.append(F._park_kill.bind(kf))
	var loose: Array = []
	if _new("walls"):   # a wall on its own (the walls standing are one batch), and the build ghost
		var wall := MultiMeshInstance3D.new()
		wall.multimesh = MultiMesh.new()
		wall.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		wall.multimesh.use_custom_data = true
		wall.multimesh.mesh = V.world.wall_mm.mesh
		wall.multimesh.instance_count = 1
		wall.material_override = V.world.mat_wall
		var ghost := MeshInstance3D.new()
		ghost.mesh = F._mesh("slab")
		ghost.material_override = V.world.ghost_mat
		ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		loose = [wall, ghost]
	if V.world.flood_mi != null and _new("flood"):   # the river's flood, dry until it first rises
		var water := MeshInstance3D.new()
		water.mesh = F._mesh("slab")
		water.material_override = V.world.mat_flood
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		loose.append(water)
	for n in loose:
		V.add_child(n)
		bodies.append([n, n.transform, true, false])
	var views: bool = V.inspector.suits(V.m) and (_new("views|" + ("under" if sim.understrip() else "yard")) or not bodies.is_empty())
	if not late or bodies.is_empty():
		dressed.clear()
		for id in sim.players:
			var p: Dictionary = sim.players[id]
			dressed[id] = [p.get("cosS", ""), p.get("trail", "std"), p.get("kfx", "none")]
	if bodies.is_empty() and not views:
		return
	V.cam.force_update_transform()
	var spots := _spots()
	for alpha in [1.0, 0.5]:
		for b in bodies:
			b[0].visible = alpha == 1.0 or b[3]
			if b[3]:
				_fade(b[0], alpha)
		for at in spots:
			for b in bodies:
				_put(b[0], Transform3D(Basis.from_scale(Vector3.ONE * TINY), at))
			_effects(F, at)
			RenderingServer.force_draw(false)
	if views:
		_views(bodies, spots)
	for b in bodies:
		if b[3]:
			_fade(b[0], 1.0)
		b[0].visible = b[2]
		b[0].transform = b[1]
	for back in give_back:
		back.call()
	for n in loose:
		n.queue_free()
	last_us = Time.get_ticks_usec() - t0


## the same again as F6 shows it: the map all round from the soldier's eyes, with the hands and the gun, then each body
func _views(bodies: Array, spots: Array) -> void:
	var I = V.inspector
	var F: V3Fx = V.fx
	var was := [I.mode, I.yaw, I.pitch]
	for b in bodies:
		b[0].visible = false
	if was[0] == 0:
		I.look(V.m)
	V.world.frame(0.0)
	for mode in [I.SHOULDER, I.EYES]:
		I.mode = mode
		for q in 4:
			I.yaw = was[1] + TAU * q / 4.0
			I.place(V)
			I.update_model(V, 0.0)
			V._light(0.0)
			V.cam.force_update_transform()
			for n in V.find_children("*", "VisualInstance3D", true, false):   # the torch, the lamps and the hands where they go now
				n.force_update_transform()
			RenderingServer.force_draw(false)
	var card := F._card(-1)   # freed for use by the effects' next update
	F.near = true
	for alpha in [1.0, 0.5]:
		for b in bodies:
			b[0].visible = alpha == 1.0 or b[3]
			if b[3]:
				_fade(b[0], alpha)
		for at in spots:
			V.cam.look_at_from_position(at + Vector3(0.0, 0.8, 1.5), at)
			V.cam.force_update_transform()
			F.eye = V.cam.global_position
			F._face()
			for b in bodies:
				_put(b[0], Transform3D(Basis.from_scale(Vector3.ONE * TINY), at))
			if not card.is_empty():
				card.mi.visible = true
				card.vp.render_target_update_mode = SubViewport.UPDATE_ONCE
				_put(card.mi, Transform3D(Basis.from_scale(Vector3.ONE * TINY), at))
			_effects(F, at)
			for torch in ([false, true] if I.underground else [false]):   # out of the torch's beam, and in it
				if I.torch != null:
					I.torch.visible = torch
					I.torch.global_transform = V.cam.global_transform
					I.torch.force_update_transform()
				RenderingServer.force_draw(false)
	F.near = false
	I.mode = was[0]
	I.yaw = was[1]
	I.pitch = was[2]
	if was[0] == 0:
		I.unlook(V.m)
	V.sync_camera()
	V._light(0.0)
	V.world.frame(0.0)


func _new(key: String) -> bool:
	if done.has(key):
		return false
	done[key] = true
	last_new.append(key)
	return true


## where to draw: beside a lamp on screen (when the map has one) and at the point on screen furthest from them all
func _spots() -> Array:
	var lamps: Array = V.world.map_root.find_children("*", "OmniLight3D", true, false).filter(func(l): return not l.is_queued_for_deletion())
	var vis: Array = V.world.vis
	var out: Array = []
	for l in lamps:
		l.force_update_transform()
		var at := Vector3(l.position.x, 0.0, l.position.z)
		if out.is_empty() and V.cam.is_position_in_frustum(at):
			out.append(at)
	var best := -1.0
	var far := Vector3.ZERO
	for j in range(vis[2], vis[3] + 1):
		for i in range(vis[0], vis[1] + 1):
			var at := Vector3(i + 0.5, 0.0, j + 0.5)
			if not V.cam.is_position_in_frustum(at):
				continue
			var d := 1e6
			for l in lamps:
				d = minf(d, at.distance_to(l.position) - l.omni_range)
			if d > best:
				best = d
				far = at
	if best > 0.0:
		out.append(far)
	if out.is_empty():   # a window too small to hold one square: the models are still worth loading
		out.append(Vector3(vis[0] + vis[1] + 1, 0.0, vis[2] + vis[3] + 1) * 0.5)
	return out


func _put(n: Node3D, xf: Transform3D) -> void:
	n.transform = xf
	for g in ArtLibrary._all(n):   # now, not at the end of the frame
		if g is VisualInstance3D:
			g.force_update_transform()


func _fade(n: Node3D, alpha: float) -> void:
	for g in ArtLibrary._all(n):
		if g is GeometryInstance3D:
			V3Actors.fade(g, alpha)


## one of each particle, ribbon and ground mark there
func _effects(F: V3Fx, at: Vector3) -> void:
	for q in [[F.mm_sq, F.buf_sq], [F.mm_smoke, F.buf_smoke], [F.mm_add, F.buf_add]]:
		q[1].clear()
		F._q(q[1], at, TINY, Color.WHITE)
		F._commit_mm(q[0], q[1])
		q[0].get_aabb()   # has the renderer move the batch now: left to the draw, it's lit as where it last was
	for im in [F.rib, F.rib_mix, F.decal, F.warn]:
		var v := [PackedVector3Array(), PackedColorArray()]
		F._tri(v, at, at + Vector3(TINY, 0, 0), at + Vector3(0, 0, TINY), Color.WHITE, Color.WHITE, Color.WHITE)
		F._commit_imm(im, v)
