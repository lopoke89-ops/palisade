extends RefCounted
## Quarry's terrain kit. Loaded during map construction and merged into the two
## existing terrain batches. No model loads when a crack becomes a pit.
const FILE := "res://art/astra/quarry_kit.res"
const PIECES := ["banded_drum", "basalt_columns", "fractured_boulder", "talus_scatter"]
var pieces := []
var low := false
var props: ArrayMesh
var prop_tiles := PackedInt32Array()


func reuse_props(sim: Sim) -> bool:
	var tiles := PackedInt32Array()
	for k in sim.terr.size():
		var tile: int = sim.terr[k]
		if tile == PalMaps.T_ROCK or tile == PalMaps.T_DRUM:
			tiles.append(k * 2 + int(tile == PalMaps.T_DRUM))
	if props != null and tiles == prop_tiles:
		return true
	prop_tiles = tiles
	props = null
	return false

func setup(sim: Sim, file: String = FILE, winter_chapter := false) -> bool:
	pieces.clear()
	if sim.map_id != "quarry" or (sim.campaign() and not winter_chapter) or sim.pvp() != "" or sim.N not in [16, 24]:
		return false
	if not ResourceLoader.exists(file):
		return false
	var kit := load(file) as ArrayMesh
	if kit == null or kit.get_surface_count() != PIECES.size() * 2:
		return false
	low = Quality3D.life <= 1
	for i in PIECES.size():
		var idx := i * 2 + int(low)
		if kit.surface_get_name(idx) != "%s_%d" % [PIECES[i], int(low)]:
			return false
		pieces.append(kit.surface_get_arrays(idx))
	enrich(sim)
	return true


func stamp(batch: V3Mesh, id: int, origin: Vector3, span: Vector3) -> void:
	var src: Array = pieces[id]
	var points: PackedVector3Array = src[Mesh.ARRAY_VERTEX].duplicate()
	var normals: PackedVector3Array = src[Mesh.ARRAY_NORMAL].duplicate()
	var anchors := PackedVector2Array()
	anchors.resize(points.size())
	anchors.fill(batch.anchor)
	for k in points.size():
		points[k] = origin + points[k] * span
		normals[k] = (normals[k] / span).normalized()
	batch.verts.append_array(points)
	batch.norms.append_array(normals)
	batch.cols.append_array(src[Mesh.ARRAY_COLOR])
	batch.uv2.append_array(anchors)


func slab(g: V3Mesh, i: int, j: int, h: float, cracked: bool) -> void:
	var base := Color("504e4e").lerp(Color("605a53"), h)
	if cracked:
		base = base.lerp(Color("9b7357"), 0.42)
	var p := Vector3(i, 0, j)
	var a := p + Vector3(0.015, 0.001, 0.015)
	var b := p + Vector3(0.015, 0.001, 0.985)
	var c := p + Vector3(0.985, 0.001, 0.985)
	var d := p + Vector3(0.985, 0.001, 0.015)
	var cut := 0.05 + 0.22 * Pal.hash2(i+4, j+12)
	g.quad(a, b, c, d, base)
	g.tri(b+Vector3(0,0.001,-cut), b+Vector3(0,0.001,0), b+Vector3(cut*1.6,0.001,0), base.lightened(0.09))
	if h > 0.55:
		g.tri(d+Vector3(-cut,0.001,0), d+Vector3(0,0.001,cut*0.65), d+Vector3(0,0.001,0), base.darkened(0.17))


func ramp(g: V3Mesh, i: int, j: int) -> void:
	# Cut steel ribs and paired amber shoes stay inside the existing entry.
	var east := j != 0
	for n in 5:
		var t := 0.09 + 0.19*n
		var a := Vector3(i+0.13, 0.004, j+t)
		var b := Vector3(i+0.87, 0.004, j+t+0.085)
		if east:
			a = Vector3(i+t, 0.004, j+0.13)
			b = Vector3(i+t+0.085, 0.004, j+0.87)
		g.box(a.x,a.z,b.x,b.z,a.y,0.021,Color("9b9c94"),Color("464547"),Color("3d3836"))
	for side in [0.02,0.88]:
		for n in 4:
			var u := 0.02 + n*0.24
			var x: float = i + (u if east else side)
			var z: float = j + (side if east else u)
			var paint := Color("f5af46") if n%2==0 else Color("302e30")
			g.box(x,z,x+(0.23 if east else 0.1),z+(0.1 if east else 0.23),0,0.044,paint,Color("764c30"),Color("514337"))


func lip(g: V3Mesh, i: int, j: int) -> void:
	var center := Vector3(i+0.5, 0.002, j+0.5)
	for dir in [Vector3.RIGHT,Vector3.BACK,Vector3.LEFT,Vector3.FORWARD]:
		var tangent: Vector3 = dir.cross(Vector3.UP)
		var outer: Vector3 = center + dir*0.498
		var inner: Vector3 = center + dir*0.452
		var a := inner - tangent*0.46
		var b := inner + tangent*0.46
		g.quad(a, b, outer+tangent*0.498, outer-tangent*0.498, Color("c38b58"))
		g.quad(a,b,b+Vector3.DOWN*0.085,a+Vector3.DOWN*0.085,Color("75442d"))

# Secondary art is optional. Keep the Phase 2 terrain if a package is stripped.
const WORKS := "res://art/astra/mine_works.res"
const BASALT := "res://art/astra/basalt.res"
const SHADER := "res://shaders/v3/quarry.gdshader"
const NAMES := ["copper_seam","glacial_seam","timber_shoring","pipe_stock","hoist_tower","ore_hopper","pipe_trestle","cable_lamps","shift_cabin","weathered_shed","traffic_beacon","sleeper_stack","compressor","cable_winch","freight_crate","gate_valve"]
var decor := {}
var soil: ShaderMaterial
var works: ArrayMesh

func enrich(sim: Sim, path: String = WORKS) -> void:
	for res in [path, BASALT, SHADER]:
		if not ResourceLoader.exists(res):
			return
	works = load(path) as ArrayMesh
	if works == null or works.get_surface_count() != NAMES.size()*2:
		return
	for i in NAMES.size():
		for level in 2:
			if works.surface_get_name(i*2+level) != "%s_%d" % [NAMES[i],level]:
				return
	var texture := load(BASALT) as Texture2D
	var shader := load(SHADER) as Shader
	if texture == null or shader == null or sim.lay.ramps.size() != 6:
		return
	soil = ShaderMaterial.new()
	soil.shader = shader
	soil.set_shader_parameter("basalt", texture)
	soil.set_shader_parameter("map_size", float(sim.N))
	var r: Array = sim.lay.ramps
	soil.set_shader_parameter("gates", Vector3(r[0][0]+1, r[2][1]+1, r[4][1]+1))


# Combine into the existing back or front mesh. F is OutDress's perimeter frame.
func place(g: V3Mesh, frame: Array, id: String, x: float, depth: float, w: float, d: float, h: float, distant := false, y := 0.0) -> void:
	var index := NAMES.find(id)*2 + int(low or distant)
	if not decor.has(index):
		decor[index] = works.surface_get_arrays(index)
	var arrays: Array = decor[index]
	var right: Vector3 = frame[1]
	var away: Vector3 = frame[2]
	var xf := Transform3D(Basis(right*w, Vector3.UP*h, -away*d), frame[0]+right*x+away*(depth+d)+Vector3.UP*y)
	var points: PackedVector3Array = xf * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	var normals: PackedVector3Array = Transform3D(xf.basis.inverse().transposed(), Vector3.ZERO) * (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array)
	var anchors := PackedVector2Array()
	anchors.resize(points.size())
	anchors.fill(g.anchor)
	g.verts.append_array(points)
	g.norms.append_array(normals)
	g.cols.append_array(arrays[Mesh.ARRAY_COLOR])
	g.uv2.append_array(anchors)


func frame_for(side: String, n: int) -> Array:
	match side:
		"n": return [Vector3.ZERO, Vector3.RIGHT, Vector3.FORWARD]
		"s": return [Vector3(0,0,n), Vector3.RIGHT, Vector3.BACK]
		"w": return [Vector3.ZERO, Vector3.BACK, Vector3.LEFT]
	return [Vector3(n,0,0), Vector3.BACK, Vector3.RIGHT]


func rim(g: V3Mesh, side: String, n: int, s: int, height: float) -> void:
	var f := frame_for(side,n)
	var p: Vector3 = f[0] + f[1]*s
	var v: Vector3 = f[1]
	var out: Vector3 = f[2]
	var color := Color("57535c").lerp(Color("6a564a"),Pal.hash2(s+16,3))
	# Broken strata stay behind the original tile boundary and below its crest.
	for q in 2:
		var top := height * (1.0 if q == 0 else 0.78 + Pal.hash2(s,19)*0.21)
		var a := p + v*(q*0.5+0.002)
		var b := a + v*0.496
		var seam := top * (0.36 + Pal.hash2(s+q,9)*0.16)
		var up := Vector3.UP
		var lip := out*0.045 + up*top
		var rear := out*0.19 + up*(top-0.018)
		g.quad(a,b,b+up*seam,a+up*seam,color.darkened(0.36))
		g.quad(a+up*seam,b+up*seam,b+up*(seam+0.035),a+up*(seam+0.035),Color("a15e37"))
		g.quad(a+up*(seam+0.035),b+up*(seam+0.035),b+lip,a+lip,color)
		g.quad(a+lip,b+lip,b+rear,a+rear,color.lightened(0.22))
		g.quad(a+rear,b+rear,b+out*0.19,a+out*0.19,color.darkened(0.24))
		for end in [a,b]:
			g.quad(end,end+lip,end+rear,end+out*0.19,Color("36323a"))
	if side in ["w","n"] and s%6 == 1:
		var pole := p + v*0.5 + out*0.107
		var lamp := pole + Vector3.UP*(height+0.36)
		var light := Color("ff952b")
		light.a = 0.16
		g.bar(pole,lamp,0.055,Color("423b35"))
		g.bar(lamp-v*0.18,lamp+v*0.18,0.104,Color("312f32"))
		g.bar(lamp-v*0.133-out*0.051,lamp+v*0.133-out*0.051,0.072,light)
		g.bar(lamp-v*0.13+Vector3.UP*0.055,lamp+v*0.13+Vector3.UP*0.055,0.039,light)
	if s%3 == 0:
		g.bar(p+out*0.09+v*0.08,p+out*0.09+v*0.08+Vector3.UP*height,0.12,Color("49392e"))
		g.bar(p+out*0.09+v*0.08+Vector3.UP*(height-0.065),p+out*0.09+v*0.08+Vector3.UP*height,0.13,Color("bd8647"))


func perimeter(back: V3Mesh, front: V3Mesh, sim: Sim) -> void:
	var n := sim.N
	for side in ["n","w","s","e"]:
		var f := frame_for(side,n)
		var near_side: bool = side in ["s","e"]
		var g := front if near_side else back
		for i in range(0,n,2):
			var p: Vector3 = f[0]+f[1]*i+f[2]*1.6
			var b: Vector3 = p+f[1]
			if Scenery.ramp_near(sim,floori(p.x),floori(p.z)) or Scenery.ramp_near(sim,floori(b.x),floori(b.z)):
				continue
			var h := Pal.hash2(i+13,side.unicode_at(0))
			g.anchor = Vector2(p.x,p.z) if near_side else Vector2(-9999,-9999)
			if near_side:
				place(g,f,"timber_shoring" if h<0.39 else "copper_seam",i,1.28,1.98,0.66,0.32+h*0.26,true)
			else:
				place(g,f,"copper_seam" if h<0.72 else "glacial_seam",i,2.74,2.04,1.44,1.45+h*1.44,true)
				if Quality3D.life > 0:
					var kind: String = ["pipe_trestle","weathered_shed","cable_lamps","timber_shoring","sleeper_stack","pipe_stock","compressor","cable_winch"][(i/2 + (3 if side=="w" else 0))%8]
					if side == "w" and i == 0:
						kind = "shift_cabin"
					var height := 1.68 if kind=="cable_lamps" else (1.47 if kind in ["weathered_shed","shift_cabin"] else 0.83)
					place(g,f,kind,i+0.03,1.22,1.94,1.08,height,true)
					if kind in ["shift_cabin","weathered_shed","cable_lamps"]:
						# Suspended feeder stays behind the playing surface, including the low point.
						var a: Vector3 = f[0]+f[1]*(i+0.07)+f[2]*2.44
						var last: Vector3 = a+f[1]*1.86
						for pole in [a,last]:
							g.bar(pole,pole+Vector3.UP*2.01,0.031,Color("634e3e"))
							g.bar(pole+Vector3.UP*1.88-f[2]*0.19,pole+Vector3.UP*1.88+f[2]*0.19,0.036,Color("4c5156"))
						for offset in [-0.14,0.14]:
							var prev: Vector3 = a+f[2]*offset+Vector3.UP*1.92
							for step in range(1,7):
								var u := step/6.0
								var next: Vector3 = a.lerp(last,u)+f[2]*offset+Vector3.UP*(1.92-0.85*u*(1.0-u))
								g.bar(prev,next,0.009,Color("211e23"))
								prev = next
		g.anchor = Vector2(-9999,-9999)
	# Include low work lights at every entry, entirely outside the playable tiles.
	for r in sim.lay.ramps:
		var north: bool = r[1] == 0
		var ix: int = r[0] if north else r[1]
		var f := frame_for("n" if north else "e",n)
		var sign_dir := -1 if Scenery.is_ramp(sim,r[0]+int(north),r[1]+int(not north)) else 1
		var u := ix + (-0.095 if sign_dir < 0 else 1.095)
		var p: Vector3 = f[0] + f[1]*u + f[2]*0.11
		var origin := p + Vector3.UP*0.99
		var bulb := Color("ff8822")
		bulb.a = 0.05
		var batch := back if north else front
		batch.anchor = Vector2(p.x,p.z)
		batch.bar(p,origin,0.065,Color("26282a"))
		batch.bar(origin,origin+Vector3.UP*0.115,0.094,bulb)
		batch.bar(origin+Vector3.UP*0.115,origin+Vector3.UP*0.152,0.113,Color("574232"))
		batch.anchor = Vector2(-9999,-9999)


func ash(g: V3Mesh, n: int) -> void:
	if low:
		return
	var saved := g.anchor
	for i in n*7:
		var phase := Pal.hash2(i,364)
		var p := Vector3(Pal.hash2(i,78)*(n+5)-2.5,0,Pal.hash2(i,439)*(n+5)-2.5)
		if p.x>=0 and p.z>=0 and p.x<n and p.z<n:
			continue
		g.anchor = Vector2(899,phase)
		var w := 0.007+phase*0.007
		g.tri(p, p+Vector3(w,0,-w), p+Vector3(-w,0.055,w),Color("a69b8a"))
	g.anchor = saved
