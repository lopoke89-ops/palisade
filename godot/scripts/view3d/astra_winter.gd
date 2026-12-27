extends RefCounted
## One optional V3Kit. Keep all props in existing batches for actor fading and stable node counts.
const Kit = preload("res://scripts/view3d/v3_kit.gd")
const FILE := "res://art/astra/frost_kit.res"
const GRAIN := "res://art/astra/basalt.res"
const SHADER := "res://shaders/v3/terrace.gdshader"
const IDS := ["snow_fir","ridge_shelter","summit_lantern","rope_locker","snow_shelf","snowdrift","ice_fringe","blue_ice_cluster","glacial_seam","sleeper_stack","pipe_stock"]
var art: Kit
var soil: ShaderMaterial
var outside: ShaderMaterial
var bounds := {}
var campaign := false

func setup(sim: Sim, file := FILE) -> bool:
	if sim.pvp()!="" or sim.N not in [16,24] or not (sim.is_frost() or (sim.campaign() and sim.map_id in ["yard","river","quarry"])):
		return false
	if not ResourceLoader.exists(GRAIN) or not ResourceLoader.exists(SHADER):
		return false
	art = Kit.open(file)
	if art == null:
		return false
	for id in IDS:
		if not art.has(id):
			return false
		var vertices: PackedVector3Array = art.pieces[id][Kit.level()][Mesh.ARRAY_VERTEX]
		var box := AABB(vertices[0], Vector3.ZERO)
		for v in vertices:
			box = box.expand(v)
		if not box.has_volume():
			return false
		bounds[id] = box
	campaign = sim.campaign()
	soil = ShaderMaterial.new()
	soil.shader = load(SHADER)
	soil.set_shader_parameter("grain",load(GRAIN))
	soil.set_shader_parameter("summit_map",sim.is_frost())
	soil.set_shader_parameter("summit",Vector2(sim.core.i+2.1,0.8))
	soil.set_shader_parameter("winter",0.36 if sim.map_id=="quarry" else 0.56)
	outside = soil.duplicate()
	outside.set_shader_parameter("grid",0.0)
	return true


func piece(g: V3Mesh, id: String, center: Vector3, size: Vector3, turn := 0.0) -> void:
	var box: AABB = bounds[id]
	var basis := Basis(Vector3.UP,turn) * Basis.from_scale(size/box.size)
	var origin := center - basis * (box.position + box.size*Vector3(0.5,0,0.5))
	art.stamp(g,id,Transform3D(basis,origin))


func snowline(g: V3Mesh, i: int, j: int, y: float, base: float) -> void:
	var h := Pal.hash2(i+102,j+511)
	var d := minf(y-base,0.48)
	# Keep the existing vertical cliff face, with a thin broken lip over it.
	var a := Vector3(i,y,j+1.006)
	var b := a+Vector3.RIGHT
	var m := a.lerp(b,0.29+0.42*h)
	var da := a-Vector3.UP*d*0.14
	var db := b-Vector3.UP*d*0.14
	var dm := m-Vector3.UP*d*(0.19+0.26*h)
	g.quad(a,m,dm,da,Color("d0e1e9"))
	g.quad(m,b,db,dm,Color("adcbd9"))
	g.tri(da,dm,a+Vector3(0.23,-d*0.85,0),Color("6997ae"))
	g.tri(dm,db,b+Vector3(-0.15,-d*0.64,0),Color("51788d"))
	if h>0.45:
		piece(g,"ice_fringe",Vector3(i+0.5,y-0.39,j+1.021),Vector3(0.91,0.37,0.047))


func landscape(g: V3Mesh, sim: Sim, terrace: float) -> void:
	var n := sim.N
	var rng := RandomNumberGenerator.new()
	rng.seed = n*341
	if sim.is_frost():
		for i in range(-3,n+2,3):
			piece(g,"glacial_seam",Vector3(i,2*terrace,-4.8),Vector3(3.15,rng.randf_range(1.9,3.25),1.86))
			piece(g,"snow_shelf",Vector3(i,2*terrace,-3.86),Vector3(2.9,1.64,1.32))
			if i>=0 and i<n:
				var y: float = sim.heights[i*n]*terrace
				piece(g,"blue_ice_cluster",Vector3(-2.7,y,i+0.33),Vector3(1.21,1.1,0.92),i*0.36)
	if Quality3D.life>1:
		var save := g.anchor
		for i in n*6:
			var a := Vector3(rng.randf_range(-5,n),rng.randf_range(0.16,2.2),rng.randf_range(-4.3,-0.3))
			if i%2==1:
				a = Vector3(a.z,a.y,a.x)
				a.x -= 1.8
			if sim.is_frost():
				a.y += sim.heights[clampi(floori(a.z),0,n-1)*n]*terrace
			g.anchor = Vector2(941,rng.randf())
			g.tri(a,a+Vector3(0,0.018,0),a+Vector3(0.093,-0.012,-0.06),Color.WHITE)
		g.anchor = save
