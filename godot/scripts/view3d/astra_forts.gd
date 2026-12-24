extends RefCounted
## Shared Blender meshes, batched by material and damage band. Simulation cells stay unchanged.
static var meshes := {}
var batches := {}
var buffers := {}
var occupancy := PackedByteArray()
var previous := PackedByteArray()
var contact: ImageTexture

func setup(parent: Node3D, material: ShaderMaterial) -> bool:
	if meshes.is_empty():
		var packed := load("res://art/astra/forts.glb") as PackedScene
		if packed == null:
			return false
		var scene := packed.instantiate()
		if scene == null:
			return false
		var loaded := {}
		for m in 4:
			for st in 3:
				var part := scene.find_child("Fort_%d_%d" % [m, st], true, false) as MeshInstance3D
				if part == null or part.mesh == null:
					scene.free()
					return false
				loaded[m*3+st] = part.mesh
		scene.free()
		meshes = loaded
		print("Astra: loaded 12 Blender fort modules")
	for key in meshes:
		var mi := MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = meshes[key]
		mi.multimesh = mm
		mi.material_override = material
		parent.add_child(mi)
		batches[key] = mi
		buffers[key] = PackedFloat32Array()
	return true

func begin(sim: Sim) -> void:
	for key in buffers:
		buffers[key].clear()
	occupancy.resize(sim.N*sim.N)
	occupancy.fill(0)
	for n in sim.nodes:
		occupancy[sim.idx(n.i,n.j)] = 128 if n.type != 0 or n.amt > 0 else 48
	occupancy[sim.idx(sim.core.i,sim.core.j)] = 220

func finish(n: int, soil: ShaderMaterial) -> void:
	for key in batches:
		var mi: MultiMeshInstance3D = batches[key]
		var count := int(buffers[key].size()/16)
		mi.visible = count > 0
		if count > 0:
			if mi.multimesh.instance_count != count:
				mi.multimesh.instance_count = count
			mi.multimesh.buffer = buffers[key]
	if soil == null:
		return
	if occupancy != previous:
		var img := Image.create_from_data(n,n,false,Image.FORMAT_R8,occupancy)
		if contact == null or contact.get_width() != n:
			contact = ImageTexture.create_from_image(img)
		else:
			contact.update(img)
		previous = occupancy.duplicate()
		soil.set_shader_parameter("contacts",contact)
		soil.set_shader_parameter("contact_on",true)


static func release() -> void:
	meshes = {}
