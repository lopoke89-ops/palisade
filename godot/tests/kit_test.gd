extends SceneTree
## The set-piece kit (scripts/view3d/v3_kit.gd): one file, both detail levels, stamped or drawn as batches; a missing or
## damaged file and an unknown piece do no harm. Run it: godot --headless --path godot --script res://tests/kit_test.gd

const FILE := "user://kit_test.res"
const BAD := "user://kit_test_bad.res"
var fails := 0


func check(ok: bool, what: String) -> void:
	print("  ok   " if ok else "  FAIL ", what)
	if not ok:
		fails += 1


func piece(am: ArrayMesh, nm: String, box: Vector3, col: Color) -> void:
	var g := V3Mesh.new()
	g.box(-box.x, -box.z, box.x, box.z, 0, box.y, col, col, col)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = g.verts
	arr[Mesh.ARRAY_NORMAL] = g.norms
	arr[Mesh.ARRAY_COLOR] = g.cols
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	am.surface_set_name(am.get_surface_count() - 1, nm)


func _initialize() -> void:
	var am := ArrayMesh.new()
	for id in ["tall_rock", "crate"]:
		piece(am, id + "_0", Vector3(0.5, 2, 0.5), Color.RED)
		piece(am, id + "_1", Vector3(0.4, 1, 0.4), Color.RED)
	ResourceSaver.save(am, FILE)
	var half := ArrayMesh.new()
	piece(half, "crate_0", Vector3.ONE, Color.RED)
	ResourceSaver.save(half, BAD)

	check(V3Kit.open("res://no_such_kit.res") == null, "a missing kit is null, so the map keeps its old drawing")
	check(V3Kit.open(BAD) == null, "so is one without both detail levels")
	var kit := V3Kit.open(FILE)
	check(kit != null and kit.pieces.size() == 2 and kit.has("tall_rock"), "a kit opens, names with an underscore too")
	check(V3Kit.open(FILE) == kit, "and is loaded once")

	var was: int = Quality3D.life
	Quality3D.life = 2
	var g := V3Mesh.new()
	g.anchor = Vector2(3, 4)
	kit.stamp(g, "crate", V3Kit.at(5, 6, PI / 2, 2.0, 0.5))
	kit.stamp(g, "nothing", V3Kit.at(0, 0))
	var n: int = kit.pieces.crate[0][Mesh.ARRAY_VERTEX].size()
	check(g.verts.size() == n and g.norms.size() == n and g.cols.size() == n and g.uv2.size() == n, "a stamped piece fills all four lists, an unknown one none")
	var bb := AABB(g.verts[0], Vector3.ZERO)
	for v in g.verts:
		bb = bb.expand(v)
	check(bb.position.is_equal_approx(Vector3(4, 0.5, 5)) and bb.size.is_equal_approx(Vector3(2, 4, 2)), "it stands where it was put, at its size")
	check(g.uv2[0] == Vector2(3, 4) and g.uv2[n - 1] == Vector2(3, 4), "with the batch's see-through anchor")
	var s := V3Mesh.new()
	kit.stamp(s, "crate", Transform3D(Basis.from_scale(Vector3(4, 1, 0.5)), Vector3.ZERO))
	var square := true
	for k in range(0, s.verts.size(), 3):
		var face := (s.verts[k + 1] - s.verts[k]).cross(s.verts[k + 2] - s.verts[k]).normalized()
		square = square and absf(face.dot(s.norms[k].normalized())) > 0.999
	check(square, "a stretched piece is still lit square to its faces")
	Quality3D.life = 1
	var lo := V3Mesh.new()
	kit.stamp(lo, "crate", V3Kit.at(0, 0))
	check(is_equal_approx(lo.verts[0].abs().x, 0.4), "Low takes the reduced piece")
	Quality3D.life = 2

	var hold := Node3D.new()
	root.add_child(hold)
	var mat := StandardMaterial3D.new()
	for q in 50:
		kit.put("crate" if q % 2 else "tall_rock", V3Kit.at(q, 0))
	kit.put("crate", V3Kit.at(1, 1), false)
	kit.put("nothing", V3Kit.at(1, 1))
	check(kit.commit(hold, mat) == 3 and hold.get_child_count() == 3, "51 pieces are 3 draws: two kinds, and one without a shadow")
	var mi: MultiMeshInstance3D = hold.get_child(0)
	check(mi.multimesh.instance_count == 25 and mi.multimesh.use_colors and mi.material_override == mat, "all there, in the world's material")
	check(kit.commit(hold, mat) == 0, "and put down once")
	kit.put("crate", V3Kit.at(1, 1))
	check(V3Kit.open(FILE).lots.is_empty(), "a match that never finished building leaves nothing for the next")
	Quality3D.life = was
	V3Kit.release()
	hold.free()
	for f in [FILE, BAD]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	print("PASS" if fails == 0 else "FAIL (%d)" % fails)
	quit(1 if fails else 0)
