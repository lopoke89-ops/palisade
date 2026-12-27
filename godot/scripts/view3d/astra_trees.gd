extends RefCounted
## Yard pine, snag and fern meshes use the same placement and variation data
## as the original forest (Scenery.gen_forest: position, height, variation, front/back); boulders and
## stumps stay. Near trees (band depth < 5) use LOD1; deeper ones the far card plus LOD2 as a shadow-only caster.
## Front trees keep the see-through rule (who list from V3World._who). Meshes are cached once per
## process. Any missing or unreadable file keeps the old trees.

const SH := preload("res://shaders/v3/tree_astra.gdshader")
const FILES := ["yard_pine_A.glb", "yard_snag_A.glb", "yard_fern_clump_A.glb"]
const T := 1.0 / 0.52                     # Blender metres per game tile
const H_REF := 70.0
const V_REF := 0.5

static var _meshes := {}                  # node name -> Mesh (materials set to tree shader materials)
static var _mats: Array[ShaderMaterial] = []
static var _tried := false

var sim: Sim
var lists := {}                           # mesh name -> [transforms, customs, shadow mode]


static func for_sim(s: Sim, river: bool = false) -> RefCounted:
	if (s.map_id != "yard" and not river) or s.is_frost():
		return null
	_load()
	if _meshes.is_empty():
		return null
	var b = load("res://scripts/view3d/astra_trees.gd").new()
	b.sim = s
	return b


static func on() -> bool:
	return not _mats.is_empty()


## the front trees' see-through rule: the same who list as the world's front material
static func set_who(arr: Array, n: int) -> void:
	for m in _mats:
		m.set_shader_parameter("who", arr)
		m.set_shader_parameter("who_n", n)


static func _load() -> void:
	if _tried:
		return
	_tried = true
	var dir := "res://art/astra/"
	var found := {}
	var conv := {}
	for f in FILES:
		var path: String = dir.path_join(f)
		var packed := load(path) as PackedScene
		if packed == null:
			push_warning("Astra: missing tree model " + path)
			return
		var root := packed.instantiate()
		for n in root.find_children("*", "MeshInstance3D", true, false):
			var mesh: Mesh = (n as MeshInstance3D).mesh
			if mesh == null:
				continue
			var am: Mesh = mesh.duplicate()
			for si in am.get_surface_count():
				var src: Material = mesh.surface_get_material(si)
				var key := src.resource_name if src != null else "none"
				if not conv.has(key):
					var mt := ShaderMaterial.new()
					mt.shader = SH
					if src is BaseMaterial3D:
						mt.set_shader_parameter("albedo_tex", _plain(src.albedo_texture))
						mt.set_shader_parameter("cutout", src.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR or src.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA)
					conv[key] = mt
					_mats.append(mt)
				am.surface_set_material(si, conv[key])
			found[String(n.name)] = am
		root.queue_free()
	for need in ["YD_Pine_A_LOD1", "YD_Pine_A_LOD2", "YD_Pine_A_FAR", "YD_Snag_A_LOD0", "YD_FernClump_A_LOD0"]:
		if not found.has(need):
			push_warning("astra trees: %s not found, keeping the old trees" % need)
			_mats.clear()
			return
	_meshes = found
	print("astra trees: on, models from ", dir)


## the glTF loader's texture, rebuilt from its raw pixels with mipmaps, as the ground loads its maps: the game
## lights in sRGB, so the colours must reach the shader as stored, and mipmaps keep the needle cards from shimmering
static func _plain(tex: Texture2D) -> Texture2D:
	if tex == null:
		return null
	var img := tex.get_image()
	if img == null:
		return tex
	img = img.duplicate()
	if img.is_compressed():
		img.decompress()
	if not img.has_mipmaps():
		img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## does this builder draw this tree record (else the caller draws the old one)?
func takes(t: Dictionary) -> bool:
	return int(t.kind) <= 2


func add(t: Dictionary, front: bool) -> void:
	var x: float = t.x
	var z: float = t.y
	var i := floori(x)
	var j := floori(z)
	var N: int = sim.N
	var d := maxi(-i if i < 0 else (i - N + 1 if i >= N else 0), -j if j < 0 else (j - N + 1 if j >= N else 0))
	var rot := float(int(Pal.hash2(i + 900, j + 31) * 4) % 4) * PI / 2
	var fade_on := 1.0 if front and int(t.kind) < 2 else 0.0
	var cust := Color(x, z, fade_on, 0)
	match int(t.kind):
		0:
			var sy := (9 + 0.84 * float(t.h)) / (9 + 0.84 * H_REF)
			var sxy := (0.9 + 0.3 * float(t.v)) / (0.9 + 0.3 * V_REF)
			if d >= 5:
				_put("YD_Pine_A_FAR", x, z, sxy, sy, 0.0, cust, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
				_put("YD_Pine_A_LOD2", x, z, sxy, sy, rot, cust, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
			else:
				_put("YD_Pine_A_LOD1", x, z, sxy, sy, rot, cust, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
		1:
			_put("YD_Snag_A_LOD0", x, z, 1.0, float(t.h) / (56 + 0.965 * 30), rot, cust, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
		2:
			_put("YD_FernClump_A_LOD0", x, z, 1.0, 1.0, rot, cust, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)


func _put(name: String, x: float, z: float, sxy: float, sy: float, rot: float, cust: Color, shadow: int) -> void:
	var key := "%s|%d" % [name, shadow]
	if not lists.has(key):
		lists[key] = [name, [], [], shadow]
	var b := Basis(Vector3.UP, rot).scaled(Vector3(sxy, sy, sxy) / T)
	lists[key][1].append(Transform3D(b, Vector3(x, 0, z)))
	lists[key][2].append(cust)


## one MultiMesh per mesh and shadow mode
func commit(root: Node3D, grade: bool) -> void:
	for key in lists:
		var L: Array = lists[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.use_colors = true   # without per-instance colours the Compatibility renderer zeroes the vertex colour
		mm.mesh = _meshes[L[0]]
		mm.instance_count = L[1].size()
		for k in L[1].size():
			mm.set_instance_transform(k, L[1][k])
			var data: Color = L[2][k]
			if grade:
				data.a = 0.5 if L[0] == "YD_Snag_A_LOD0" else 1.0
				if sim.map_id == "river":
					data.a += 1.0
			mm.set_instance_custom_data(k, data)
			mm.set_instance_color(k, Color.WHITE)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.cast_shadow = L[3]
		root.add_child(mi)


static func release() -> void:
	_meshes.clear()
	_mats.clear()
	_tried = false
