extends SceneTree
## Run headless with -- <environment library directory> <game art/astra directory>.
## Each pair of surfaces contains the same piece at full and reduced detail.
var failed := false

func _initialize() -> void:
	if OS.get_cmdline_user_args().size() != 2:
		push_error("Pass library and output directories after --")
		quit(1)
		return
	bake(["banded_drum", "basalt_columns", "fractured_boulder", "talus_scatter"], "quarry_kit.res")
	bake(["copper_seam","glacial_seam","timber_shoring","pipe_stock","hoist_tower","ore_hopper","pipe_trestle","cable_lamps","shift_cabin","weathered_shed","traffic_beacon","sleeper_stack","compressor","cable_winch","freight_crate","gate_valve"], "mine_works.res")
	texture(OS.get_cmdline_user_args()[1].path_join("basalt.res"))
	quit(int(failed))

func bake(ids: Array, target: String) -> void:
	var args := OS.get_cmdline_user_args()
	var result := ArrayMesh.new()
	for id in ids:
		for level in 2:
			var path := args[0].path_join("models/%s_LOD%d.glb" % [id, level])
			var doc := GLTFDocument.new()
			var state := GLTFState.new()
			if doc.append_from_file(path, state) != OK:
				push_error("Missing mesh " + path)
				failed = true
				return
			var model := doc.generate_scene(state)
			var part: MeshInstance3D = model if model is MeshInstance3D else model.find_children("*","MeshInstance3D",true,false)[0]
			var mesh := part.mesh
			var box := mesh.get_aabb()
			var src := mesh.surface_get_arrays(0)
			var points := PackedVector3Array()
			var colors := PackedColorArray()
			var normals := PackedVector3Array()
			for k in src[Mesh.ARRAY_INDEX]:
				var pos: Vector3 = src[Mesh.ARRAY_VERTEX][k]
				var normal: Vector3 = src[Mesh.ARRAY_NORMAL][k]
				var color: Color = src[Mesh.ARRAY_COLOR][k].linear_to_srgb()
				if id in ["basalt_columns","fractured_boulder","talus_scatter"] and normal.y > 0.5:
					color = color.lerp(Color("a2adba"), 0.38)
				if target == "mine_works.res" and color.r > 0.97 and color.g > 0.75 and color.b < 0.49:
					color.a = 0.5
				points.append((pos-box.position)/box.size)
				colors.append(color if normal.y > 0.5 else color.darkened(0.13 if normal.z > 0.4 else 0.26))
				normals.append((normal*box.size).normalized())
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = points
			arrays[Mesh.ARRAY_NORMAL] = normals
			arrays[Mesh.ARRAY_COLOR] = colors
			result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			result.surface_set_name(result.get_surface_count()-1,"%s_%d" % [id,level])
			model.free()
	var err := ResourceSaver.save(result,args[1].path_join(target),ResourceSaver.FLAG_COMPRESS)
	failed = failed or err != OK
	print(target, " ", result.get_surface_count(), " surfaces ", error_string(err))

## Generate a seamless packed terrain texture. R is powder, G is chips, B is grit.
func texture(path: String) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 36119
	noise.frequency = 0.018
	noise.fractal_octaves = 6
	noise.fractal_gain = 0.59
	var dust := noise.get_seamless_image(512,512,false,false,0.2)
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.frequency = 0.132
	noise.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
	noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	var stone := noise.get_seamless_image(512,512,false,false,0.2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 159
	var tex := Image.create(512,512,false,Image.FORMAT_RGB8)
	for y in 512:
		for x in 512:
			tex.set_pixel(x,y,Color(dust.get_pixel(x,y).r,stone.get_pixel(x,y).r,rng.randf()))
	tex.generate_mipmaps()
	var err := ResourceSaver.save(ImageTexture.create_from_image(tex),path)
	failed = failed or err != OK
	print("Basalt ", error_string(err))
