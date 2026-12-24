extends RefCounted
## Both B01 modules use a bottom-centred pivot and metre dimensions.
## One shared MultiMesh per layer count, positioned by the existing resource cache.
const V3 := preload("res://scripts/view3d/view3d.gd")
const FILES := ["yard_timber_A.glb", "yard_timber_A_remnant.glb"]
static var modules: Array[Mesh] = []
static var stacks := {}
static var tried := false


static func available() -> bool:
	if tried:
		return not modules.is_empty()
	tried = true
	var dir := "res://art/astra/"
	var loaded: Array[Mesh] = []
	for file in FILES:
		var path := dir.path_join(file)
		var packed := load(path) as PackedScene
		if packed == null:
			return false
		var scene := packed.instantiate()
		if scene == null:
			return false
		var nodes := scene.find_children("*", "MeshInstance3D", true, false)
		var mesh: Mesh = nodes[0].mesh if nodes.size() == 1 else null
		scene.free()
		if mesh == null or mesh.get_surface_count() != 1 or not mesh.surface_get_material(0) is BaseMaterial3D:
			push_warning("Astra: unsupported timber module: " + path)
			return false
		loaded.append(mesh)
	# Both exports carry the same pine atlas. Keep just one material in memory.
	loaded[1].surface_set_material(0, loaded[0].surface_get_material(0))
	modules = loaded
	print("astra timber: B01 modules ready")
	return true


static func stack(layers: int) -> MultiMesh:
	if stacks.has(layers):
		return stacks[layers]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = modules[0 if layers > 0 else 1]
	mm.instance_count = maxi(layers, 1)
	for j in mm.instance_count:
		mm.set_instance_transform(j, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * V3.CHAR), Vector3.UP * (j * 5.0 * V3.PXV)))
	stacks[layers] = mm
	return mm


static func release() -> void:
	stacks.clear()
	modules.clear()
	tried = false
