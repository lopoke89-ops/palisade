class_name V3Kit
extends RefCounted
## A kit of baked set pieces from the environment library (tools/bake_kit.gd makes the file): one load for the whole
## kit, no scenes to build, both detail levels. Two ways to draw a piece, both with the world's own material:
## - put() then commit(): dressing that stays where it is. One draw per kind of piece, however many stand about.
## - stamp(): into a batch that is rebuilt with the ground (a rock on a tile that can fall in, a drum that can blow).
## Pieces stand on their own origin, in tiles, so a Transform3D places them. A missing or damaged file gives null from
## open() and a missing piece is skipped: the caller keeps its old drawing. Never reads or changes the sim.
##   var kit := V3Kit.open("res://art/astra/frost_kit.res")
##   if kit != null:
##       kit.put("snowdrift", V3Kit.at(3.5, -0.5, 0.7))
##       kit.commit(map_root, mat_props)

static var kits := {}   # file -> V3Kit, kept for the next match

var pieces := {}   # id -> [arrays at full detail, arrays reduced]
var meshes := {}   # [id, level] -> ArrayMesh, made when first put
var lots := {}   # [id, level, casts a shadow] -> transforms waiting for commit


static func open(file: String) -> V3Kit:
	if kits.has(file):
		kits[file].lots.clear()
		return kits[file]
	if not ResourceLoader.exists(file):
		return null
	var am := load(file) as ArrayMesh
	if am == null:
		return null
	var kit := V3Kit.new()
	for si in am.get_surface_count():
		var nm := am.surface_get_name(si)
		var id := nm.substr(0, nm.rfind("_"))
		if not kit.pieces.has(id):
			kit.pieces[id] = [null, null]
		kit.pieces[id][int(nm.substr(nm.rfind("_") + 1))] = am.surface_get_arrays(si)
	for id in kit.pieces:
		if kit.pieces[id].has(null):
			push_warning("kit %s: %s lacks a detail level" % [file, id])
			return null
	kits[file] = kit
	return kit


static func at(x: float, z: float, turn: float = 0.0, size: float = 1.0, y: float = 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * size), Vector3(x, y, z))


func has(id: String) -> bool:
	return pieces.has(id)


## the detail level the quality setting asks for
static func level() -> int:
	return 1 if Quality3D.life <= 1 else 0


func stamp(batch: V3Mesh, id: String, xf: Transform3D) -> void:
	if not pieces.has(id):
		return
	var a: Array = pieces[id][level()]
	var v: PackedVector3Array = xf * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	batch.verts.append_array(v)
	# a stretched piece's normals turn by the inverse transpose; the mesh format stores directions, so length is no matter
	batch.norms.append_array(Transform3D(xf.basis.inverse().transposed(), Vector3.ZERO) * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array))
	batch.cols.append_array(a[Mesh.ARRAY_COLOR])
	var an := PackedVector2Array()
	an.resize(v.size())
	an.fill(batch.anchor)
	batch.uv2.append_array(an)


func put(id: String, xf: Transform3D, shadow: bool = true) -> void:
	if not pieces.has(id):
		return
	var key := [id, level(), shadow]
	if not lots.has(key):
		lots[key] = []
	lots[key].append(xf)


## everything put since the last commit, under root; returns how many draws it added
func commit(root: Node3D, mat: Material) -> int:
	for key in lots:
		var mk := [key[0], key[1]]
		if not meshes.has(mk):
			var arr: Array = pieces[key[0]][key[1]].duplicate()
			var an := PackedVector2Array()
			an.resize(arr[Mesh.ARRAY_VERTEX].size())
			an.fill(Vector2(-9999, -9999))   # never see-through (V3Mesh's anchor)
			arr[Mesh.ARRAY_TEX_UV2] = an
			meshes[mk] = ArrayMesh.new()
			meshes[mk].add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var L: Array = lots[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true   # without per-instance colours the Compatibility renderer zeroes the vertex colour
		mm.mesh = meshes[mk]
		mm.instance_count = L.size()
		for k in L.size():
			mm.set_instance_transform(k, L[k])
			mm.set_instance_color(k, Color.WHITE)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mat
		if not key[2]:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	var n := lots.size()
	lots.clear()
	return n


## as the game closes (main._exit_tree): static variables outlive the renderer
static func release() -> void:
	kits.clear()
