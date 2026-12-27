extends SceneTree
## Bakes environment library pieces (GLB, one surface, face colours) into one kit file that V3Kit reads
## (scripts/view3d/v3_kit.gd). In the game a kit is one load with no scenes to build, however many pieces it holds.
##   godot --headless --path godot --script res://tools/bake_kit.gd -- <environment library folder> <out.res> [use=Quarry | ids=a,b,c]
## Each piece keeps its own origin (centre of the base), in tiles, at both detail levels: surfaces "<id>_0" and "<id>_1".
## Colours are baked as the world shader wants them: stored sRGB, the sides a little darker as the blocky pieces have them.

const TILE := 0.52   # View3D.CHAR: the library's metres to tiles
const SIDE := [1.0, 0.87, 0.74]   # tops, faces toward the viewer's left (+Z), the rest


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var cat = JSON.parse_string(FileAccess.get_file_as_string(a[0].path_join("catalog.json")))
	var use := ""
	var ids: Array = []
	for q in a.slice(2):
		if q.begins_with("use="):
			use = q.substr(4)
		elif q.begins_with("ids="):
			ids = Array(q.substr(4).split(","))
	var out := ArrayMesh.new()
	var tris := 0
	for e in cat.assets:
		var id: String = e.id.trim_prefix("env:")
		if (use != "" and not use in e.uses) or (not ids.is_empty() and not id in ids):
			continue
		for level in 2:
			var spec: Dictionary = e.lod[level]
			var path: String = a[0].path_join(spec.file)
			if FileAccess.get_sha256(path) != spec.sha256:
				printerr("bake_kit: ", spec.file, " is not the file the catalog describes")
				quit(1)
				return
			var doc := GLTFDocument.new()
			var st := GLTFState.new()
			if doc.append_from_file(path, st) != OK:
				quit(1)
				return
			var root := doc.generate_scene(st)
			var mi: MeshInstance3D = root if root is MeshInstance3D else root.find_children("*", "MeshInstance3D", true, false)[0]
			var src := mi.mesh.surface_get_arrays(0)
			var idx: PackedInt32Array = src[Mesh.ARRAY_INDEX]
			var v := PackedVector3Array()
			var n := PackedVector3Array()
			var c := PackedColorArray()
			for k in idx:
				var nn: Vector3 = src[Mesh.ARRAY_NORMAL][k]
				var f: float = SIDE[0] if nn.y > 0.5 else (SIDE[1] if nn.z > 0.4 else SIDE[2])
				var col: Color = src[Mesh.ARRAY_COLOR][k].linear_to_srgb()
				v.append(src[Mesh.ARRAY_VERTEX][k] * TILE)
				n.append(nn)
				c.append(Color(col.r * f, col.g * f, col.b * f, 1.0))
			root.free()
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = v
			arr[Mesh.ARRAY_NORMAL] = n
			arr[Mesh.ARRAY_COLOR] = c
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			out.surface_set_name(out.get_surface_count() - 1, "%s_%d" % [id, level])
			tris += v.size() / 3
	print("bake_kit: %d pieces, %d triangles over both levels" % [out.get_surface_count() / 2, tris])
	quit(ResourceSaver.save(out, a[1], ResourceSaver.FLAG_COMPRESS))
