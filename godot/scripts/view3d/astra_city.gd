extends RefCounted
## One optional V3Kit. Keep all props in existing batches for actor fading and stable node counts.
const Kit = preload("res://scripts/view3d/v3_kit.gd")
const FILE := "res://art/astra/city_kit.res"
const GRAIN := "res://art/astra/basalt.res"
const SHADER := "res://shaders/v3/boulevard.gdshader"
const IDS := ["service_shutter","diner_canopy","corner_parapet","roof_extractor","stone_arcade","enamel_marquee","kiln_vents","relay_bank"]
const FACING := [Vector2i.DOWN,Vector2i.RIGHT,Vector2i.UP,Vector2i.LEFT]
const PIGMENT := {"command":"6997a8","radio":"9b5772","power":"b68540","hospital":"698e83","armory":"904b41","gas":"a45137","hardware":"918045","brick":"924d39","garage":"73527f"}
var art: Kit
var soil: ShaderMaterial
var bounds := {}
var shops := {}
var rooftops := {}
var centers := {}

func setup(sim: Sim, file := FILE) -> bool:
	if sim.map_id!="city" or sim.pvp()!="":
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
	soil = ShaderMaterial.new()
	soil.shader = load(SHADER)
	soil.set_shader_parameter("grain",load(GRAIN))
	centers["command"]=Vector2(sim.core.i,sim.core.j)
	for co in sim.cores:
		if co.has("poi"):
			centers[co.poi.id]=Vector2(co.i,co.j)
	return true

func reserve(dress: CityDress) -> void:
	# Leave original powered signs, storefront glass and roof supports unobstructed.
	for sign in dress.signs:
		for tile in sign.tiles:
			if sign.kind=="shop":
				shops[Vector3i(tile[0],tile[1],sign.face)]=true
			if sign.kind!="shop" or sign.roof:
				rooftops[Vector2i(tile[0],tile[1])]=true
	for r in dress.roofs:
		rooftops[Vector2i(r[1],r[2])]=true

func district(i:int,j:int) -> String:
	var best := INF
	var id := "command"
	for key in centers:
		var d := Vector2(i,j).distance_squared_to(centers[key])
		if d<best:
			best=d
			id=key
	return id

func piece(g: V3Mesh, id: String, center: Vector3, size: Vector3, turn := 0.0) -> void:
	var box: AABB = bounds[id]
	var basis := Basis(Vector3.UP,turn) * Basis.from_scale(size/box.size)
	var origin := center - basis * (box.position + box.size*Vector3(0.5,0,0.5))
	art.stamp(g,id,Transform3D(basis,origin))


func facade(g:V3Mesh,sim:Sim,i:int,j:int,h:float) -> void:
	var south := sim.t_at(i,j+1)!=PalMaps.T_BLDG
	var east := sim.t_at(i+1,j)!=PalMaps.T_BLDG
	if not south and not east:
		return
	var id := district(i,j)
	var tint := Color.html(PIGMENT[id])
	var k := CityDress.vh(i,j,97)
	var center := Vector3(i+0.5,h,j+0.5)
	var top_free := not rooftops.has(Vector2i(i,j))
	var side := 1 if east and (not south or k<0.52) else 0
	var normal := Vector3.RIGHT if side else Vector3.BACK
	var turn := PI/2 if side else 0.0
	# Recessed roof deck and coping. UV2 stays on the existing building's anchor.
	var cap := Color.html("505963").lerp(tint,0.34)
	g.box(i+0.01,j+0.01,i+0.99,j+0.99,h-0.058,h+0.003,cap,cap.darkened(0.22),cap.darkened(0.36))
	var tar := Color.html("343c45").lerp(tint,0.13)
	g.quad(Vector3(i+.065,h+.009,j+.065),Vector3(i+.065,h+.009,j+.935),Vector3(i+.935,h+.009,j+.935),Vector3(i+.935,h+.009,j+.065),tar)
	if top_free and k<0.25:
		piece(g,"corner_parapet",center+normal*.405,Vector3(.96,.085,.16),turn)
	if top_free and k>0.82:
		var plant := "roof_extractor"
		match id:
			"power","radio","hardware": plant="relay_bank"
			"brick","armory": plant="kiln_vents"
			"gas","garage": plant="enamel_marquee"
		piece(g,plant,center,Vector3(.54,.25 if plant=="enamel_marquee" else .24,.31),turn)
	for f in 2:
		if not (south if f==0 else east): continue
		var n := Vector3.BACK if f==0 else Vector3.RIGHT
		var mid := Vector3(i+.5,0,j+.5)+n*.507
		var across := Vector3.RIGHT if f==0 else Vector3.BACK
		var a := mid-across*.49
		var b := mid+across*.49
		g.quad(a+Vector3.UP*h*.82,b+Vector3.UP*h*.82,b+Vector3.UP*h*.91,a+Vector3.UP*h*.91,tint.darkened(.20 if f else .08))
		if shops.has(Vector3i(i,j,f)): continue
		var yaw := PI/2 if f else 0.0
		if f==side and k<.62:
			var shutter := id in ["brick","power","hardware","garage","armory"]
			piece(g,"service_shutter" if shutter else "stone_arcade",mid,Vector3(.84,minf(h*.67,.54),.084),yaw)
			if id in ["gas","hardware","radio"] and h>.68:
				piece(g,"diner_canopy",mid+n*.078+Vector3.UP*.51,Vector3(.91,.094,.19),yaw)
		elif f==1:
			for q in 3:
				var p := a+across*(.12+q*.29)+Vector3.UP*h*.4
				var u := across*.18
				var v := Vector3.UP*h*.23
				g.quad(p,p+u,p+u+v,p+v,Color.html("17242d"))

func paving(g:V3Mesh,sim:Sim,i:int,j:int,tt:int) -> void:
	g.anchor=Vector2.ZERO
	var road := tt==PalMaps.T_ROAD
	var walk := tt==PalMaps.T_WALK
	var plaza := not (road or walk or tt==PalMaps.T_BLDG or tt==PalMaps.T_RUBBLE) and PalMaps.city_plaza(i,j,sim.lay.city,sim.lay.pois)
	if not (road or walk or plaza): return
	g.anchor.x=1 if road else (2 if walk else 3)
	var mid := Vector3(i+.5,.008,j+.5)
	for d in FACING:
		var other := sim.t_at(i+d.x,j+d.y)
		if other!=PalMaps.T_ROAD and not (plaza and other==PalMaps.T_WALK): continue
		var n := Vector3(d.x,0,d.y)
		var t := Vector3(-d.y,0,d.x)
		if plaza or walk:
			g.anchor.y=1
			var p := mid+n*.44
			var edge := Color.html("788589") if walk else Color.html("668797")
			g.quad(p-t*.49,p+t*.49,p+t*.49+n*.042,p-t*.49+n*.042,edge)
			if plaza:
				var c := mid+n*.33
				g.quad(c-t*.46,c+t*.46,c+t*.46+n*.026,c-t*.46+n*.026,Color.html("ab9360"))
		elif road and sim.t_at(i-d.x,j-d.y)==PalMaps.T_WALK and sim.t_at(i+2*d.x,j+2*d.y)==PalMaps.T_ROAD:
			# One striped crossing at the mouth of an intersection.
			if d.x<0 or d.y<0: continue
			for k in 4:
				var c := mid+n*(-.38+.25*k)
				g.quad(c-t*.32,c+t*.32,c+t*.32+n*.11,c-t*.32+n*.11,Color.html("88897b"))
