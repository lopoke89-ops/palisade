extends RefCounted
## Bundled Yard soil and layout masks, shared by the terrain and perimeter.
## The optional wetness and grid overrides are only for art review.
const DIR := "res://art/astra/"
const SH := preload("res://shaders/v3/ground_soil.gdshader")
const MAPS := {"soil_bc": "T_Soil_A_1K_BC.png", "soil_n": "T_Soil_A_1K_N.png", "soil_h": "T_Soil_A_1K_H.png", "yard_mask": "T_Yard_A_1K_MASK.png"}

static var _in: ShaderMaterial = null
static var _out: ShaderMaterial = null
static var _tried := false
static var detail: Texture2D

static func _detail_for(n: int) -> Texture2D:
	if detail == null or detail.get_width() != 96*n:
		detail = load(DIR.path_join("yard_detail_%d.png" % n)) as Texture2D
	return detail

## Riverbend shares the relief maps, never the Yard's wheel tracks or baked props.
static func for_sim(sim: Sim, outside: bool, sun_k: float, grid: float, river: bool = false) -> ShaderMaterial:
	if (sim.map_id != "yard" and not river) or sim.is_frost() or not (sim.N == 16 or sim.N == 24):
		return null
	_load()
	var mt: ShaderMaterial = _out if outside else _in
	if mt == null:
		return null
	if river:
		mt = mt.duplicate()
		mt.set_shader_parameter("river", true)
		mt.set_shader_parameter("soil_gain", 0.87)
		mt.set_shader_parameter("wetness", 0.24)
		mt.set_shader_parameter("sky_col", Vector3(0.36, 0.50, 0.56))
	var o: Dictionary = sim.lay.get("o", {})
	var pvp := o.has("pvp")
	if not outside:
		var layer := _detail_for(sim.N) if not river and not pvp and sim.pvp() == "" else null
		mt.set_shader_parameter("detail_map", layer)
		mt.set_shader_parameter("has_detail", layer != null)
		mt.set_shader_parameter("grid_visibility", 1.0)
	mt.set_shader_parameter("sun_k", sun_k)
	mt.set_shader_parameter("grid", grid)
	mt.set_shader_parameter("yard_n", float(sim.N))
	mt.set_shader_parameter("mask_on", 0.0 if river or pvp else 1.0)
	mt.set_shader_parameter("mask_origin", Vector2(o.get("ox", 0), o.get("oy", 0)))
	return mt


static func _load() -> void:
	if _tried:
		return
	_tried = true
	var tex := {}
	for k in MAPS:
		var path := DIR.path_join(MAPS[k])
		tex[k] = load(path) as Texture2D
		if tex[k] == null:
			push_warning("Astra: missing ground map " + path)
			return
	var wet := OS.get_environment("PALISADE_ASTRA_WET")
	var gs := OS.get_environment("PALISADE_ASTRA_GRID")
	for outside in [false, true]:
		var mt := ShaderMaterial.new()
		mt.shader = SH
		for k in tex:
			mt.set_shader_parameter(k, tex[k])
		mt.set_shader_parameter("outside", outside)
		mt.set_shader_parameter("wetness", clampf(wet.to_float(), 0.0, 1.0) if wet != "" else 0.0)
		if gs != "":
			mt.set_shader_parameter("soil_grid", clampf(gs.to_float(), 0.0, 1.0))
		if outside:
			_out = mt
		else:
			_in = mt
	print("astra ground: on, maps from ", DIR)


static func release() -> void:
	_in = null
	_out = null
	detail = null
	_tried = false
