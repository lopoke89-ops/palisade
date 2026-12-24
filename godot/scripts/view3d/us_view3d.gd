class_name UsView3D
extends Node3D
## Native tunnel geometry. Only exposed walls on screen are instanced; walls between the camera and a soldier lower
## visually without changing collision. The walls and their paint are redone only when what they depend on changes
## (the tiles on screen, which walls are lowered, a door opening or closing): see walls().
## The props are the browser's (15b-understrip-look.js: usDrawShrine, usDrawMerchant, usDrawKeeper, usDrawChest,
## usDrawLift, usDrawDrop, usDrawFlare; 10j: usDrawLoot) built as low-poly pieces. What never changes (the shrines'
## cabinets, the traders, the lift's plate) is built once; what moves or lights up is rebuilt every frame.
const V3 = preload("res://scripts/view3d/view3d.gd")
const PX := V3.PXV   # one base pixel of the 2D's height
const RAR_COL := {"c": "#9a958a", "r": "#4f95e0", "e": "#b168e0", "l": "#e2b436", "g": "#ffe27a", "u": "#ff9260"}
var world
var weapon_loot := {}
var wall_instances: MultiMesh
var wall_node: MultiMeshInstance3D
var warning: MeshInstance3D
var live: MeshInstance3D   # the shaded props that change (chests, the Keeper, drops, flares, loot)
const CH := 8   # the wall paint's chunk, in tiles
var paint := {}   # chunk -> {mi, sig}: what's painted on the standing walls on screen, a mesh per chunk
var paint_mat: StandardMaterial3D
var conc: PackedByteArray   # 1 where a tunnel wall stands with a face to show (it never changes while this node lives)
var doors := PackedInt32Array()   # the tiles that open and close (the arena gate, blast doors)
var gate := {}   # the arena gate's tiles
var wall_key: Array = []   # what the walls were last built for
var wall_c := Color.WHITE
const C_BLAST := Color("#5a5c50")
const C_GATE := Color("#5a1c16")
const C_SHUT := Color("#665b3d")
var chest_mi: MeshInstance3D   # the strongboxes still shut (rebuilt when one is opened)
var chest_key := -1
var lift_geo: V3Mesh   # the lift ring's dashes and each shrine's neon: the shapes never change, only their colours
var shrine_geo := {}
var haze: MeshInstance3D   # see-through: gas, water, acid, rings, wells, flashes
const WALL_COL := {1: "#55595b", 2: "#4e5140", 3: "#8a9298"}
var water: MeshInstance3D
var reg := 1   # the region: 1 the Flood Tunnels, 2 Shelter 7, 3 Area 67
var tags: Dictionary = {}   # wall tile -> its graffiti (built once, shown while the wall stands full height)
var dress: UsDress   # the set dressing: pieces on the walls (in their paint), on the cover tiles and flat on the floor
const FINISH := preload("res://shaders/v3/understrip_finish.gdshader")
static var atlas: Texture2D
var upgraded := false
var pools: Array[OmniLight3D] = []
var sources: Array[int] = []
var lamp_cell := Vector2i(-1,-1)
var roof: MeshInstance3D
var flashes: Array[OmniLight3D] = []
var flash_slot := 0

func combat_flash(e: Dictionary) -> void:
	if flashes.is_empty() or PalSettings.reduce_motion or not near(e.x,e.y,1.5):
		return
	var lamp:=flashes[flash_slot]
	flash_slot=(flash_slot+1)%flashes.size()
	var muzzle: bool=e.get("muzzle",false)
	lamp.position=Vector3(e.x,.58 if muzzle else .42,e.y)
	lamp.omni_range=clampf(e.r*1.45,1.55,4.2)
	lamp.light_color=Color("#ffd08c") if muzzle else Color("#ff8538")
	lamp.set_meta("start",world.sim.game.time)
	lamp.set_meta("life",clampf(e.life,.07,.35))
	lamp.set_meta("power",1.6 if muzzle else 3.0)
	lamp.visible=true

func ceiling(s) -> void:
	var g:=V3Mesh.new()
	for j in s.N:
		for i in s.N:
			if s.terr[j*s.N+i]==PalMaps.T_CONC: continue
			var panel:=Color("#353f40") if (i+j)%2==0 else Color("#303637")
			g.quad(Vector3(i,2.05,j),Vector3(i+1,2.05,j),Vector3(i+1,2.05,j+1),Vector3(i,2.05,j+1),panel)
			if j%3==0:
				casing(g,i+.5,j+.06,1,.12,1.92,.12,STEEL)
			if i%4==0:
				g.bar(Vector3(i+.18,1.88,j),Vector3(i+.18,1.88,j+1),.044,Color("#78523b"))
			if j%3==0 and i%5==0:
				casing(g,i+.5,j+.06,.55,.115,1.904,.017,Color("#99a8a4"))
	roof=mesh(g,material())
	roof.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Wisps share the existing transparent effects surface. No new particle nodes or random draws.
func atmosphere(hz: V3Mesh, s: Sim, t: float) -> void:
	if PalSettings.reduce_motion or Quality3D.life < 2: return
	var cam: Camera3D=world.V.cam
	var right:=cam.basis.x
	var up:=cam.basis.y
	var tint:=Color(["#99bbbb","#c4a77d","#80b5cd"][reg-1])
	for j in sources.size():
		var lamp:=pools[j]
		if not lamp.visible or lamp.light_energy<.2: continue
		for i in 9:
			var phase:=t*.39+i*5.13+sources[j]
			var h:=fposmod(phase,1.25)
			var center:=lamp.position+Vector3(sin(phase*1.7)*.54,h-.86,cos(phase)*.54)
			var c:=tint
			c.a=.52*sin(h*PI/1.25)
			hz.tri(center-right*.005,center+right*.005,center+up*.012,c)
		# Vapour dissipates before it reaches the lamp head.
		for i in 3:
			var a:=fposmod(t*.28+i*.33+float(j)*.73,1.0)
			var p:=lamp.position+Vector3(.24*sin(t*.8+i),-.84+a*.85,.25)
			var c:=tint
			c.a=.115*sin(a*PI)
			for k in 8:
				var angle:=TAU*k/8.0
				var u:=right*(.15+a*.32)
				var v:=up*(.055+a*.12)
				hz.tri(p,p+u*cos(angle)+v*sin(angle),p+u*cos(angle+PI/4)+v*sin(angle+PI/4),c)
				hz.cols[hz.cols.size()-1]=Color(c,0)
				hz.cols[hz.cols.size()-2]=Color(c,0)

func arena_trim(g: V3Mesh, s: Sim, x: int, y: int) -> void:
	var room: Dictionary=s.lay.arena
	if room.is_empty(): return
	var i: int=x-room.x
	var j: int=y-room.y
	if i<1 or j<1 or i>=room.w-1 or j>=room.h-1: return
	var boss:=UsDeep.boss_of(s)
	var col: Color={"pitboss":Color("#997744"),"custodian":Color("#bb6530"),"gatekeeper":Color("#548695"),"visitor":Color("#78688d")}[boss]
	for axis in 2:
		var k: int=i if axis==0 else j
		var span: int=room.w if axis==0 else room.h
		if k!=1 and k!=span-2: continue
		var normal:=Vector3.RIGHT if axis==0 else Vector3.BACK
		var along:=Vector3.BACK if axis==0 else Vector3.RIGHT
		var p:=Vector3(x+.5,.006,y+.5)+normal*(.32 if k>1 else -.32)
		flat_line(g,p-along*.50,p+along*.50,.038,col)
		for q in 4:
			var a:=p+along*(q*.24-.4)
			flat_line(g,a,a+normal*(.25 if k==1 else -.25)+along*.1,.019,col)

func finish(wall: bool) -> Material:
	if not upgraded:
		return material()
	var mat := ShaderMaterial.new()
	mat.shader = FINISH
	mat.set_shader_parameter("finishes",atlas)
	mat.set_shader_parameter("region",float(reg-1))
	mat.set_shader_parameter("wall",wall)
	return mat

func fixture(g: V3Mesh, x: float, z: float) -> void:
	var iron := Color("#303c3f")
	var rim := Color(["#996039","#bf823d","#95adb4"][reg-1])
	g.prism(x,z,.17,0,.12,iron,rim,8)
	g.prism(x,z,.068,.12,.94,iron,iron,8)
	g.prism(x,z,.16,.93,1.0,iron,rim,8)
	g.prism(x,z,.18,1.24,1.32,rim,iron,8,.105)
	for a in 4:
		var v := Vector3(x+.115*cos(a*PI/2),1,z+.115*sin(a*PI/2))
		g.bar(v,v+Vector3.UP*.25,.014,iron)

func lamp_frame(s, glow: V3Mesh) -> void:
	var cell := Vector2i(int(s.player.x),int(s.player.y))
	if lamp_cell != cell:
		lamp_cell = cell
		sources.clear()
		var distances: Array[float] = []
		for i in s.lay.lamps.size():
			var at = s.lay.lamps[i]
			var dist := Vector2(at[0],at[1]).distance_squared_to(Vector2(cell)+Vector2(.5,.5))
			if dist > 64: continue
			var slot := distances.bsearch(dist)
			if slot >= pools.size(): continue
			distances.insert(slot,dist)
			sources.insert(slot,i)
			if sources.size()>pools.size():
				distances.pop_back()
				sources.pop_back()
	var u: Dictionary = s.game.us
	var dark: bool = UsDeep.boss_of(s)=="visitor" and u.bossStage>0 and not u.bossDown
	var tint := Color(["#ffc47a","#ffac59","#8ceaff"][reg-1])
	for i in s.lay.lamps.size():
		var at = s.lay.lamps[i]
		if not near(at[0],at[1],1.0): continue
		var intensity := 0.0 if dark else UsDeep.lamp_on(s,i)
		var col := Color("#273332").lerp(tint,intensity)
		glow.prism(at[0],at[1],.115,1.0,1.24,col,col,8)
	for j in pools.size():
		var lamp := pools[j]
		lamp.visible = j<sources.size() and not dark
		if not lamp.visible: continue
		var at = s.lay.lamps[sources[j]]
		lamp.position = Vector3(at[0],1.07,at[1])
		lamp.light_color = tint
		lamp.light_energy = 1.65*UsDeep.lamp_on(s,sources[j])

func _init(w):
	world=w
	name="Understrip"

func material(unshaded: bool=false, see_through: bool=false) -> StandardMaterial3D:
	var mat=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.roughness=1.0
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	if unshaded: mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	if see_through:   # clouds and floor effects: the vertex colour's alpha, drawn after the solid world, no depth written
		mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED
	return mat

func mesh(g: V3Mesh, mat: Material) -> MeshInstance3D:
	var node=MeshInstance3D.new()
	node.mesh=g.commit()
	node.material_override=mat
	add_child(node)
	return node

func build():
	var s=world.sim
	var floor_mesh=V3Mesh.new()
	var props=V3Mesh.new()
	var glow=V3Mesh.new()
	var flooded=V3Mesh.new()
	reg=PalUnderstrip.PLAN[clampi(int(s.game.us.level),0,9)][0]
	if world.m.net.mode=="solo":
		if atlas==null:
			atlas=load("res://art/astra/understrip.png") as Texture2D
		upgraded=atlas!=null
	if upgraded:
		for i in mini(2,Quality3D.life):
			var flash:=OmniLight3D.new()
			flash.shadow_enabled=false
			flash.visible=false
			add_child(flash)
			flashes.append(flash)
		for i in mini(3,Quality3D.life):
			var lamp := OmniLight3D.new()
			lamp.omni_range=2.65
			lamp.shadow_enabled=false
			lamp.visible=false
			add_child(lamp)
			pools.append(lamp)
	dress=UsDress.new(s)
	for y in s.N:
		for x in s.N:
			var tile=s.terr[y*s.N+x]
			if tile==PalMaps.T_CONC: continue
			var shade=.9+Pal.hash2(x,y)*.16
			var col=Color("#34383b")*Color(shade,shade,shade)
			if tile in [PalMaps.T_WATER,PalMaps.T_LOW]: col=Color("#173a3b")
			if tile==PalMaps.T_BRIDGE: col=Color("#665646")
			var hz: int=s.lay.haz[y*s.N+x] if s.lay.has("haz") else 0
			if reg==1 and hz==0: col=ground_col(tile,Pal.hash2(x,y))
			else: col=reg_ground(tile,hz,x,y,Pal.hash2(x,y))
			if upgraded and tile==PalMaps.T_GROUND and hz==0:
				floor_mesh.anchor=Vector2(x&~1,y&~1)
			floor_mesh.quad(Vector3(x,0,y),Vector3(x,0,y+1),Vector3(x+1,0,y+1),Vector3(x+1,0,y),col)
			floor_mesh.anchor=Vector2(-1,-1)
			if upgraded and tile==PalMaps.T_GROUND and hz==0 and not s.lay.arena.is_empty():
				arena_trim(floor_mesh,s,x,y)
			# Keep the painted floor underneath a blast door even when it starts shut.
			if tile in [PalMaps.T_GROUND,PalMaps.T_LOW] or hz==UsDeep.HZ_BLAST:
				if reg==1 and hz==0: ground_detail(floor_mesh,x,y,Pal.hash2(x,y))
				else: reg_detail(floor_mesh,hz,x,y,Pal.hash2(x,y))
			if tile==PalMaps.T_LOW: flooded.quad(Vector3(x,.06,y),Vector3(x,.06,y+1),Vector3(x+1,.06,y+1),Vector3(x+1,.06,y),Color("#276f7b"))
			if tile==PalMaps.T_JUNK and not dress.junk_geo(props,x,y): props.box(x+.1,y+.1,x+.9,y+.9,0,.5,Color("#584e42"),Color("#3b3932"),Color("#43423a"))
			if tile==PalMaps.T_TANK:
				props.prism(x+.5,y+.5,.42,0,.12,Color("#3a444c"),Color("#3a444c"),12)
				glow.prism(x+.5,y+.5,.36,.12,1.3,Color("#3f9c7c"),Color("#3f9c7c"),12)
				props.prism(x+.5,y+.5,.12,.5,.95,Color("#142828"),Color("#142828"),8,.08)
				props.prism(x+.5,y+.5,.42,1.3,1.42,Color("#3a444c"),Color("#4a545c"),12)
	for p in s.lay.lamps:
		if upgraded:
			fixture(props,p[0],p[1])
			continue
		props.box(p[0]-.08,p[1]-.08,p[0]+.08,p[1]+.08,0,1.0,Color("#55574c"),Color("#343831"),Color("#343831"))
		glow.box(p[0]-.12,p[1]-.12,p[0]+.12,p[1]+.12,1.0,1.15,Color("#ffca72"),Color("#ffca72"),Color("#ffca72"))
	for p in s.lay.shrines: shrine_cabinet(props,p)
	lift_plate(props,s.lay.exit)
	for merchant in s.lay.merchants:
		if merchant.kind!="keeper": trader(props,merchant)
	mesh(floor_mesh,finish(false))
	var wear=V3Mesh.new()
	dress.floor_geo(wear)
	if wear.size()>0: mesh(wear,material())
	mesh(props,material())
	mesh(glow,material(true))
	if flooded.size()>0: water=mesh(flooded,material(true))
	wall_instances=MultiMesh.new()
	wall_instances.transform_format=MultiMesh.TRANSFORM_3D
	wall_instances.use_colors=true
	wall_instances.use_custom_data=upgraded
	wall_instances.mesh=BoxMesh.new()
	wall_instances.instance_count=s.N*s.N
	wall_node=MultiMeshInstance3D.new()
	wall_node.multimesh=wall_instances
	wall_node.material_override=finish(true)
	add_child(wall_node)
	warning=MeshInstance3D.new()
	warning.material_override=material(true)
	add_child(warning)
	live=MeshInstance3D.new()
	live.material_override=material()
	add_child(live)
	chest_mi=MeshInstance3D.new()
	chest_mi.material_override=live.material_override
	add_child(chest_mi)
	paint_mat=material()
	wall_c=Color(WALL_COL[reg])
	conc=PackedByteArray()
	conc.resize(s.N*s.N)
	for k in s.N*s.N:
		if s.terr[k]==PalMaps.T_CONC and s.lay.edges[k]: conc[k]=1
	for xy in s.lay.get("gate",[]):
		gate[int(xy[1])*s.N+int(xy[0])]=true
		doors.append(int(xy[1])*s.N+int(xy[0]))
	for b in s.lay.get("blast",[]):
		for xy in b.tiles: doors.append(int(xy[1])*s.N+int(xy[0]))
	haze=MeshInstance3D.new()
	haze.material_override=material(true,true)
	haze.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(haze)

# ---------------------------------------------------------------- the pieces that never change
const STEEL := Color("#555f60")
const GASKET := Color("#20272a")
const BRASS := Color("#c08b46")

func casing(g: V3Mesh, x: float, z: float, w: float, d: float, y: float, h: float, col: Color) -> void:
	g.box(x-w*.5,z-d*.5,x+w*.5,z+d*.5,y,y+h,col.lightened(.1),col,col.darkened(.23))

## a neon shrine: a dark cabinet on a plinth (the browser's 22x20 px box); its neon frame and "7" light up in frame()
func shrine_cabinet(g: V3Mesh, p):
	g.box(p.x-.4,p.y-.2,p.x+.4,p.y+.2,0,.08,Color("#2a2926"),Color("#1f1e1c"),Color("#1a1918"))
	g.box(p.x-.33,p.y-.14,p.x+.33,p.y+.14,.08,.62,Color("#24231f"),Color("#1d1c1a"),Color("#171614"))
	g.box(p.x-.36,p.y-.17,p.x+.36,p.y+.17,.62,.68,Color("#34322d"),Color("#26241f"),Color("#201e1a"))
	if upgraded:
		# Leave the centre clear for the live neon seven and its rest indicator.
		for side in [-1,1]:
			casing(g,p.x+side*.318,p.y,.046,.325,.086,.535,BRASS)
			casing(g,p.x+side*.29,p.y,.085,.305,.68,.074,Color("#723048"))
		casing(g,p.x,p.y,.51,.29,.68,.064,Color("#74314e"))
		casing(g,p.x,p.y,.41,.18,.744,.01,BRASS)
		casing(g,p.x,p.y+.183,.55,.065,.08,.045,STEEL)
		for q in 3:
			casing(g,p.x-.12+q*.12,p.y+.19,.061,.042,.126,.016,Color("#d7906c"))
		for q in 4:
			casing(g,p.x+.334,p.y,.012,.14,.21+q*.069,.028,STEEL)

## the lift: a steel deck the size of its hold ring's middle, hazard stripes on the edge, a post at each corner
func lift_plate(g: V3Mesh, e):
	var x=e[0]
	var y=e[1]
	if upgraded:
		# Corner pistons and the two rear guide rails stay inside the old ring.
		for side in [-1,1]:
			for edge in [-1,1]:
				var a: float = x+side*.8
				var b: float = y+edge*.8
				casing(g,a,b,.19,.19,.02,.10,GASKET)
				g.prism(a,b,.083,.12,.43,STEEL,BRASS,8)
				g.prism(a,b,.09,.39,.45,BRASS,BRASS,8)
			casing(g,x+side*.8,y-.8,.125,.125,.96,.43,STEEL)
			casing(g,x+side*.8,y-.8,.18,.18,1.39,.065,BRASS)
			g.bar(Vector3(x+side*.8,.7,y-.8),Vector3(x,.16,y-.8),.024,STEEL)
		casing(g,x,y-.8,1.65,.12,1.29,.11,STEEL)
		casing(g,x,y-.73,.53,.035,1.305,.078,BRASS)
		casing(g,x-.79,y+.8,.24,.16,.96,.17,GASKET)
		casing(g,x-.79,y+.8,.17,.11,1.13,.016,Color("#76bcb0"))
		for q in 7:
			casing(g,x-.66+.22*q,y,.023,1.48,.035,.009,STEEL)
	g.box(x-.85,y-.85,x+.85,y+.85,0,.03,Color("#3d4240"),Color("#2c302e"),Color("#262a28"))
	for i in 6:   # the deck's grating
		var k=-.65+i*.26
		g.box(x-.75,y+k-.02,x+.75,y+k+.02,.03,.035,Color("#2a2e2c"),Color("#2a2e2c"),Color("#2a2e2c"))
	for i in 8:   # black-and-yellow edge, south and east (the sides the camera sees)
		var a=-.85+i*.2125
		var c=Color("#c8a03a") if i%2==0 else Color("#1a1a16")
		g.box(x+a,y+.78,x+a+.2125,y+.85,.03,.04,c,c,c)
		g.box(x+.78,y+a,x+.85,y+a+.2125,.03,.04,c,c,c)
	for q in [[-1,-1],[1,-1],[-1,1],[1,1]]:
		g.prism(x+q[0]*.8,y+q[1]*.8,.05,0,.9,Color("#4a4f4c"),Color("#c8a03a"),6)
		g.box(x+q[0]*.8-.06,y+q[1]*.8-.06,x+q[0]*.8+.06,y+q[1]*.8+.06,.9,.96,Color("#c8a03a"),Color("#9a7a2a"),Color("#8a6a22"))

## a trader, the lift man or the Collector, standing facing the camera; a mat of wares in front (no mat for the Collector)
func trader(g: V3Mesh, m):
	var look={"body":"#5a4a6a","vest":"#2a2233","pants":"#2c2a30","head":"#b08a6a","hat":"#1a1620"}
	if m.kind=="collector": look={"body":"#141418","vest":"#e8e2d0","pants":"#141418","head":"#c8b8a8","hat":"#0e0e12"}
	elif m.kind=="lift": look={"body":"#4a5a3a","vest":"#2e3a24","pants":"#2a3024","head":"#a98262","cap":"#c8a03a"}
	var x=m.x
	var y=m.y
	var c=func(k): return Color(look[k])
	g.box(x-.13,y-.06,x-.02,y+.06,0,.36,c.call("pants"),c.call("pants"),c.call("pants").darkened(.15))   # legs
	g.box(x+.02,y-.06,x+.13,y+.06,0,.36,c.call("pants"),c.call("pants"),c.call("pants").darkened(.15))
	g.box(x-.15,y-.08,x+.15,y+.08,.36,.7,c.call("body"),c.call("body"),c.call("body").darkened(.15))   # coat
	g.box(x-.09,y+.08,x+.09,y+.09,.4,.68,c.call("vest"),c.call("vest"),c.call("vest"))   # vest or shirt front
	g.box(x-.21,y-.05,x-.15,y+.05,.42,.68,c.call("body"),c.call("body"),c.call("body").darkened(.15))   # arms
	g.box(x+.15,y-.05,x+.21,y+.05,.42,.68,c.call("body"),c.call("body"),c.call("body").darkened(.15))
	g.box(x-.08,y-.08,x+.08,y+.08,.7,.88,c.call("head"),c.call("head"),c.call("head").darkened(.12))   # head
	g.box(x-.05,y+.08,x-.02,y+.085,.8,.83,Color("#1a1410"),Color("#1a1410"),Color("#1a1410"))   # eyes
	g.box(x+.02,y+.08,x+.05,y+.085,.8,.83,Color("#1a1410"),Color("#1a1410"),Color("#1a1410"))
	if look.has("cap"):
		g.box(x-.09,y-.09,x+.09,y+.09,.86,.94,c.call("cap"),c.call("cap"),c.call("cap").darkened(.15))
		g.box(x-.08,y+.09,x+.08,y+.17,.86,.88,c.call("cap"),c.call("cap"),c.call("cap").darkened(.15))   # the peak
	else:
		g.box(x-.14,y-.14,x+.14,y+.14,.86,.88,c.call("hat"),c.call("hat"),c.call("hat"))   # brim
		g.box(x-.08,y-.08,x+.08,y+.08,.88,1.02,c.call("hat"),c.call("hat"),c.call("hat").lightened(.06))
	if m.kind=="collector":
		if upgraded:
			casing(g,x+.24,y,.24,.18,.015,.29,Color("#522c25"))
			casing(g,x+.24,y,.255,.19,.28,.035,BRASS)
			casing(g,x+.24,y,.095,.04,.315,.047,GASKET)
		g.box(x-.04,y+.085,x+.04,y+.095,.66,.7,Color("#c42a3a"),Color("#c42a3a"),Color("#c42a3a"))   # the red bow tie
		return
	if upgraded:
		# Fold-out trade case in the original mat footprint.
		var body := Color("#676747") if m.kind=="lift" else Color("#724739")
		casing(g,x,y+.32,.64,.2,.015,.235,body)
		casing(g,x,y+.32,.66,.21,.25,.042,GASKET)
		for side in [-1,1]:
			casing(g,x+.23*side,y+.32,.037,.215,.01,.255,STEEL)
		casing(g,x,y+.43,.087,.02,.17,.08,BRASS)
		for q in 3:
			var u: float=x-.21+.126*q
			g.prism(u,y+.32,.047,.292,.43,Color(["#995f43","#70855e","#516f7a"][q]),BRASS,8)
			g.prism(u,y+.32,.031,.43,.454,STEEL,STEEL,8)
		casing(g,x+.176,y+.32,.16,.135,.293,.117,STEEL)
		casing(g,x+.176,y+.32,.112,.09,.41,.01,Color("#88b8ad"))
		return
	g.box(x-.32,y+.22,x+.32,y+.42,0,.03,Color("#3a2a20"),Color("#2c2018"),Color("#241a12"))   # the mat, and what's on it
	for i in 4:
		var wx=x-.24+i*.16
		var col=Color(["#8a8f96","#e2b436","#6a4a30","#4f95e0"][i])
		g.box(wx-.05,y+.27,wx+.05,y+.37,.03,.08+.03*(i%2),col,col.darkened(.2),col.darkened(.3))

# ---------------------------------------------------------------- every frame

## the walls on screen and their paint. Everything here depends only on the tiles on screen, which walls are lowered
## (those just in front of a soldier) and which doors are shut, so it is redone only when one of those changes.
func walls(s):
	var N: int=s.N
	var vis: Array=world.vis
	var low := {}
	var perspective: bool=world.V.inspector.underground
	for p in s.players.values():
		if perspective: break
		if not (p.alive or p.downed): continue
		for y in range(maxi(0,floori(p.y-1.5)),mini(N-1,ceili(p.y+2.25))+1):
			for x in range(maxi(0,floori(p.x-1.5)),mini(N-1,ceili(p.x+2.25))+1):
				var dd=x+y+1-(p.x+p.y)
				var lat=(x-y)-(p.x-p.y)
				if dd>0 and dd<3.5 and absf(lat)<1.8 and (conc[y*N+x] or s.terr[y*N+x]==PalMaps.T_SHUT): low[y*N+x]=true
	var lows: Array=low.keys()
	lows.sort()
	var shut := PackedByteArray()
	for k in doors: shut.append(s.terr[k])
	var key := [vis[0],vis[1],vis[2],vis[3],lows,shut,perspective]
	if key==wall_key: return
	wall_key=key
	var count=0
	var has_haz: bool=s.lay.has("haz")
	for y in range(vis[2],vis[3]+1):
		for x in range(vis[0],vis[1]+1):
			var k=y*N+x
			var is_shut: bool=s.terr[k]==PalMaps.T_SHUT
			if not is_shut and conc[k]==0: continue
			var height=2.06 if perspective else (.28 if low.has(k) else 1.25)
			wall_instances.set_instance_transform(count,Transform3D(Basis.from_scale(Vector3(1,height,1)),Vector3(x+.5,height*.5,y+.5)))
			var wc=wall_c
			if is_shut:
				var hz2: int=s.lay.haz[k] if has_haz else 0
				wc=C_BLAST if hz2==UsDeep.HZ_BLAST else (C_GATE if gate.has(k) else C_SHUT)
			wall_instances.set_instance_color(count,wc)
			if upgraded:
				wall_instances.set_instance_custom_data(count,Color(0 if is_shut else 1,0,0))
			count+=1
	wall_instances.visible_instance_count=count
	# the paint, a mesh per chunk: a chunk is rebuilt when its part on screen or its lowered walls change
	var low_in := {}
	for k in lows:
		var c: int=(int(k/N)/CH)*1024+(k%N)/CH
		if not low_in.has(c): low_in[c]=[]
		low_in[c].append(k)
	var on := {}
	for cj in range(vis[2]/CH,vis[3]/CH+1):
		for ci in range(vis[0]/CH,vis[1]/CH+1):
			var c: int=cj*1024+ci
			var x0: int=maxi(ci*CH,vis[0])
			var x1: int=mini(ci*CH+CH-1,vis[1])
			var y0: int=maxi(cj*CH,vis[2])
			var y1: int=mini(cj*CH+CH-1,vis[3])
			var sig := [x0,x1,y0,y1,low_in.get(c,[])]
			on[c]=true
			var P: Dictionary=paint.get(c,{})
			if P.is_empty():
				P={"mi":MeshInstance3D.new(),"sig":[]}
				P.mi.material_override=paint_mat
				add_child(P.mi)
				paint[c]=P
			P.mi.visible=true
			if P.sig==sig: continue
			P.sig=sig
			var g=V3Mesh.new()
			for y in range(y0,y1+1):
				for x in range(x0,x1+1):
					var k=y*N+x
					if conc[k]==0 or s.terr[k]!=PalMaps.T_CONC or low.has(k): continue
					var tag: V3Mesh=tags.get(k)   # its paint, built the first time the wall is on screen
					if tag==null:
						tag=V3Mesh.new()
						wall_face(tag,x,y,k)
						tags[k]=tag
					g.verts.append_array(tag.verts)
					g.norms.append_array(tag.norms)
					g.cols.append_array(tag.cols)
					g.uv2.append_array(tag.uv2)
			P.mi.mesh=g.commit() if g.size()>0 else null
	for c in paint:
		if not on.has(c): paint[c].mi.visible=false

## is something of radius r at (x, y) among the tiles on screen? What changes every frame is only built when it is.
func near(x: float, y: float, r: float) -> bool:
	var vis: Array=world.vis
	return x>=vis[0]-r and x<=vis[1]+1+r and y>=vis[2]-r and y<=vis[3]+1+r

## a cached white shape into g, in one colour (shaded: the shape carries its faces' shading, as bar() gives it)
static func tinted(g: V3Mesh, shape: V3Mesh, from: int, n: int, col: Color, shaded: bool = false):
	var cc := PackedColorArray()
	cc.resize(n)
	if shaded:
		for i in n: cc[i]=col*shape.cols[from+i]
	else:
		cc.fill(col)
	g.verts.append_array(shape.verts.slice(from,from+n))
	g.norms.append_array(shape.norms.slice(from,from+n))
	g.uv2.append_array(shape.uv2.slice(from,from+n))
	g.cols.append_array(cc)

func frame():
	var s=world.sim
	var perspective: bool=world.V.inspector.underground
	if perspective and roof==null: ceiling(s)
	if roof!=null: roof.visible=perspective
	walls(s)
	if water!=null: water.visible=s.flood_on
	var U=s.game.us
	var t: float=s.game.time
	for lamp in flashes:
		if not lamp.visible: continue
		var strength:=1.0-clampf((t-float(lamp.get_meta("start")))/float(lamp.get_meta("life")),0,1)
		lamp.light_energy=strength*strength*float(lamp.get_meta("power"))
		lamp.visible=strength>0 and not PalSettings.reduce_motion
	var g=V3Mesh.new()   # unshaded: neon, rings, flames, telegraphs
	if upgraded: lamp_frame(s,g)
	var lv=V3Mesh.new()   # shaded props
	for n in s.lay.shrines.size():
		if near(s.lay.shrines[n].x,s.lay.shrines[n].y,1.0): shrine_neon(g,s.lay.shrines[n],n,U,t)
	if near(s.lay.exit[0],s.lay.exit[1],1.8): lift_ring(g,s.lay.exit,U,t)
	if chest_key!=int(U.chests):
		chest_key=int(U.chests)
		var cg=V3Mesh.new()
		for n in s.lay.chests.size():
			if not (chest_key&(1<<n)): chest(cg,s.lay.chests[n])
		chest_mi.mesh=cg.commit() if cg.size()>0 else null
	for m in s.lay.merchants:
		if m.kind=="keeper" and near(m.x,m.y,0.8): keeper(lv,g,m,t)
	var loot_alive={}
	for item in U.loot:
		if near(item.x,item.y,0.6): loot(lv,g,item,t)
		if item.kind=="weapon": loot_alive[item.n]=true
	for id in weapon_loot.keys():
		if not loot_alive.has(id):
			weapon_loot[id].queue_free()
			weapon_loot.erase(id)
	for drop in U.drops:
		if near(drop.x,drop.y,0.5): salvage(lv,drop,t)
	for f in U.flares:
		if near(f.x,f.y,0.7): flare(lv,g,f,t)
	for e in s.enemies:
		if not e.dead and e.get("elite",false):
			if e.elite=="charger" and e.est==1:
				var side=Vector2(e.lx-e.x,e.ly-e.y).normalized().orthogonal()*.5
				g.quad(Vector3(e.x+side.x,.04,e.y+side.y),Vector3(e.lx+side.x,.04,e.ly+side.y),Vector3(e.lx-side.x,.04,e.ly-side.y),Vector3(e.x-side.x,.04,e.y-side.y),Color("#f29942"))
			elif e.elite=="caller" and e.est in [1,2]:
				g.disc(e.lx,e.ly,1.5,1.5,.045,Color("#e45434") if e.est==2 else Color("#b49434"),32)
		if e.dead or e.get("boss","")!="pitboss": continue
		var col=Color("#ea5639")
		if e.st in [1,61]:
			var radius=1.8 if e.st==1 else 5.0
			var half=.9 if e.st==1 else .45
			var a=e.aim.angle() if e.st==1 else atan2(e.ly-e.y,e.lx-e.x)
			for i in 16:
				var aa=a+(i/16.0*2-1)*half
				var bb=a+((i+1)/16.0*2-1)*half
				g.tri(Vector3(e.x,.04,e.y),Vector3(e.x+cos(aa)*radius,.04,e.y+sin(aa)*radius),Vector3(e.x+cos(bb)*radius,.04,e.y+sin(bb)*radius),col,Vector3.UP)
		elif e.st==2:
			var side=Vector2(e.lx-e.x,e.ly-e.y).normalized().orthogonal()*.6
			g.quad(Vector3(e.x+side.x,.04,e.y+side.y),Vector3(e.lx+side.x,.04,e.ly+side.y),Vector3(e.lx-side.x,.04,e.ly-side.y),Vector3(e.x-side.x,.04,e.y-side.y),col)
	var hz=V3Mesh.new()
	if upgraded: atmosphere(hz,s,t)
	deep(g,hz,lv,s,U,t)
	dress.frame(g,t,self)
	if int(world.m.settings.data.get("usBright",0))>=3: bright_marks(g,s)
	warning.mesh=g.commit() if g.size()>0 else null
	live.mesh=lv.commit() if lv.size()>0 else null
	haze.mesh=hz.commit() if hz.size()>0 else null

## dark to full: how a light at strength f shows on the unshaded layer (no blending there, so it dims toward the dark)
static func dim(col: Color, f: float) -> Color:
	return Color("#141312").lerp(col,clampf(f,0,1))

## the shrine's pink neon frame and yellow "7": flickering until you rest there, steady (with a hum) once lit,
## barely on in a boss arena until the boss is down; a pink ring on the floor round the one you last rested at
func shrine_neon(g: V3Mesh, p, n: int, U, t: float):
	var on=bool(int(U.lit)&(1<<n))
	var sleep=p.arena and not U.bossDown
	var fl=.15 if sleep else (.85+.15*sin(t*9+n) if on else .35+.3*maxf(0,sin(t*3.1+n*2)*sin(t*7.3)))
	var pink=dim(Color("#ff5ad8"),fl)
	var yel=dim(Color("#ffe278"),fl)
	var G: Dictionary=shrine_geo.get(n,{})
	if G.is_empty():   # the shapes, once: the frame, the 7, the side strip (white, coloured below), and the rest ring
		var w=V3Mesh.new()
		var z=p.y+.145
		var x0=p.x-.28
		var x1=p.x+.28
		w.bar(Vector3(x0,.14,z),Vector3(x1,.14,z),.022,Color.WHITE)
		w.bar(Vector3(x0,.56,z),Vector3(x1,.56,z),.022,Color.WHITE)
		w.bar(Vector3(x0,.14,z),Vector3(x0,.56,z),.022,Color.WHITE)
		w.bar(Vector3(x1,.14,z),Vector3(x1,.56,z),.022,Color.WHITE)
		var a=w.size()
		w.bar(Vector3(p.x-.1,.47,z+.01),Vector3(p.x+.1,.47,z+.01),.025,Color.WHITE)   # the 7
		w.bar(Vector3(p.x+.1,.47,z+.01),Vector3(p.x-.03,.22,z+.01),.025,Color.WHITE)
		var b=w.size()
		var xe=p.x+.335   # the side panel's strip
		w.bar(Vector3(xe,.14,p.y-.1),Vector3(xe,.56,p.y-.1),.016,Color.WHITE)
		w.bar(Vector3(xe,.14,p.y+.1),Vector3(xe,.56,p.y+.1),.016,Color.WHITE)
		var r=V3Mesh.new()
		ring(r,p.x,p.y,.9,.035,.012,Color("#ff5ad8").darkened(.35),40)
		G={"w":w,"a":a,"b":b,"ring":r}
		shrine_geo[n]=G
	tinted(g,G.w,0,G.a,pink,true)
	tinted(g,G.w,G.a,G.b-G.a,yel,true)
	tinted(g,G.w,G.b,G.w.size()-G.b,pink,true)
	if int(U.rest.ix)==n:
		g.verts.append_array(G.ring.verts)
		g.norms.append_array(G.ring.norms)
		g.cols.append_array(G.ring.cols)
		g.uv2.append_array(G.ring.uv2)

## the lift's hold ring (1.6 tiles: everyone inside for three seconds): dashed, green and breathing when it's open,
## grey while a boss stands; a solid green arc fills round it as the hold counts up
func lift_ring(g: V3Mesh, e, U, t: float):
	var open=PalUnderstrip.PLAN[int(U.level)][1]!="boss" or U.bossDown
	var col=dim(Color("#7cff6b"),.45+.25*sin(t*3)) if open else Color("#3a3a36")
	var R=1.6
	if lift_geo==null:
		lift_geo=V3Mesh.new()
		var segs=24
		for i in segs:
			var a0=TAU*i/segs
			var a1=a0+TAU/segs*.55
			arc(lift_geo,e[0],e[1],R,.05,a0,a1,.015,Color.WHITE,3)
	tinted(g,lift_geo,0,lift_geo.size(),col)
	var f=float(U.exitT)/3.0
	if f>0: arc(g,e[0],e[1],R,.09,-PI/2,-PI/2+f*TAU,.02,Color("#7cff6b"),maxi(3,int(f*48)))

static func ring(g: V3Mesh, cx: float, cy: float, R: float, w: float, y: float, col: Color, n: int):
	arc(g,cx,cy,R,w,0,TAU,y,col,n)

static func arc(g: V3Mesh, cx: float, cy: float, R: float, w: float, a0: float, a1: float, y: float, col: Color, n: int):
	for i in n:
		var p=a0+(a1-a0)*i/n
		var q=a0+(a1-a0)*(i+1)/n
		g.quad(Vector3(cx+cos(p)*(R-w),y,cy+sin(p)*(R-w)),Vector3(cx+cos(p)*(R+w),y,cy+sin(p)*(R+w)),Vector3(cx+cos(q)*(R+w),y,cy+sin(q)*(R+w)),Vector3(cx+cos(q)*(R-w),y,cy+sin(q)*(R-w)),col)

## a strongbox: a wooden chest with iron bands and a brass latch (the browser's box, WH*.38 tall), gone once opened
func chest(g: V3Mesh, k):
	var h=V3.WALL_H*.38
	if upgraded:
		var coat := Color(["#985d39","#73784d","#658596"][reg-1])
		casing(g,k.x,k.y,.60,.40,0,h*.62,coat)
		casing(g,k.x,k.y,.63,.435,h*.62,.024,GASKET)
		casing(g,k.x,k.y,.615,.42,h*.62+.024,h*.38-.024,coat)
		for side in [-1,1]:
			casing(g,k.x+.225*side,k.y,.05,.445,.005,h,STEEL)
			casing(g,k.x+.225*side,k.y+.224,.056,.019,.105,.096,BRASS)
			casing(g,k.x+.307*side,k.y,.021,.175,.082,.048,GASKET)
		casing(g,k.x,k.y,.25,.16,h,.008,GASKET)
		casing(g,k.x,k.y,.145,.036,h+.009,.023,BRASS)
		casing(g,k.x,k.y+.226,.073,.015,.122,.057,Color("#ebbd48"))
		return
	g.box(k.x-.3,k.y-.2,k.x+.3,k.y+.2,0,h*.62,Color("#7a5a30"),Color("#5a4224"),Color("#4a361c"))
	g.box(k.x-.32,k.y-.22,k.x+.32,k.y+.22,h*.62,h,Color("#86643a"),Color("#634a28"),Color("#523d20"))   # the lid
	for bx in [-.2,.2]:
		g.box(k.x+bx-.03,k.y-.225,k.x+bx+.03,k.y+.225,0,h+.005,Color("#3a3a36"),Color("#2e2e2a"),Color("#262622"))
	g.box(k.x-.05,k.y+.22,k.x+.05,k.y+.235,h*.45,h*.8,Color("#e2b436"),Color("#e2b436"),Color("#b88c22"))

## the Shrine Keeper: a squat cleaning robot with one lamp eye and a mop on an arm, bobbing as it idles
func keeper(g: V3Mesh, glow: V3Mesh, m, t: float):
	var b=sin(t*2)*.025
	var x=m.x
	var y=m.y
	g.disc(x,y,.26,.18,.01,Color("#151515"),12)
	g.prism(x,y,.2,.02+b,.12+b,Color("#5c6268"),Color("#5c6268"),8)
	g.box(x-.2,y-.16,x+.2,y+.16,.12+b,.46+b,Color("#9aa0a8"),Color("#8a9098"),Color("#727880"))
	g.box(x-.13,y+.16,x+.13,y+.17,.3+b,.42+b,Color("#2a2e32"),Color("#2a2e32"),Color("#2a2e32"))   # the visor
	var eye=dim(Color("#7cd8ff"),.7+.3*sin(t*5))
	glow.box(x-.04,y+.17,x+.04,y+.18,.33+b,.39+b,eye,eye,eye)
	g.prism(x,y,.03,.46+b,.56+b,Color("#5c6268"),Color("#e45434"),5)   # the antenna and its tip
	var sh=Vector3(x+.2,.32+b,y)
	var hand=Vector3(x+.42,.04,y+.22)
	g.bar(sh,hand,.022,Color("#6a5a40"))
	g.box(hand.x-.11,hand.z-.05,hand.x+.11,hand.z+.05,0,.05,Color("#c8c0a0"),Color("#a8a080"),Color("#989070"))

## salvage a raider dropped: a sack with a gold tag, bobbing over a gold glow
func salvage(g: V3Mesh, d, t: float):
	var b=sin(t*4)*.04
	g.disc(d.x,d.y,.28,.2,.012,Color("#5a4a1e"),14)
	g.prism(d.x,d.y,.13,.04+b,.2+b,Color("#cbbf9f"),Color("#b8ac8c"),8,.1)
	g.prism(d.x,d.y,.1,.2+b,.26+b,Color("#b8ac8c"),Color("#a89c7c"),8,.04)
	g.box(d.x-.04,d.y+.1,d.x+.04,d.y+.13,.2+b,.27+b,Color("#e2b436"),Color("#e2b436"),Color("#b88c22"))

## a road flare: a red stick standing in the floor, its tip spitting while it burns
func flare(g: V3Mesh, glow: V3Mesh, f, t: float):
	g.box(f.x-.03,f.y-.03,f.x+.03,f.y+.03,0,.2,Color("#c42a1a"),Color("#a82416"),Color("#8a1e12"))
	if f.t>0:
		var c=Color(1,(120+randf()*80)/255.0,80/255.0)
		var r=.06+.015*sin(t*40+f.x)
		glow.prism(f.x,f.y,r,.2,.28,c,c,6,.01)
		glow.disc(f.x,f.y,.5,.5,.01,dim(Color("#c42a1a"),.35+.1*sin(t*20+f.x)),16)

## loot on the floor: a ring in its rarity's colour round a shadow, the piece bobbing over it (a gun, a perk's orb,
## a relic's diamond, a crate for anything else)
func loot(g: V3Mesh, glow: V3Mesh, l, t: float):
	var col=Color(loot_col(l))
	var b=sin(t*3+float(l.get("n",0)))*.05
	g.disc(l.x,l.y,.24,.17,.012,Color("#111110"),12)
	ring(glow,l.x,l.y,.32+b*.4,.025,.02,col,28)
	var y=.18+b
	if l.kind=="weapon":
		var node: Node3D=weapon_loot.get(l.n)
		if node==null or node.get_meta("weapon_id","")!=l.w.id:
			if node!=null: node.queue_free()
			node=UsWeapons.build(l.w.id)
			node.scale=Vector3.ONE*.7
			add_child(node)
			weapon_loot[l.n]=node
		node.position=Vector3(l.x,y+.12,l.y-.12)
		node.rotation=Vector3(0,t*.25+float(l.n),-.25)
	elif l.kind=="perk":
		glow.prism(l.x,l.y,.1,y,y+.12,col,col,10,.1)
		glow.prism(l.x,l.y,.1,y+.12,y+.2,col,col,10,.02)
		glow.prism(l.x,l.y,.02,y-.06,y,col,col,10,.1)
	elif l.kind=="relic":
		glow.prism(l.x,l.y,.12,y+.12,y+.28,col,col,4,.0)
		glow.prism(l.x,l.y,.0,y-.02,y+.12,col,col,4,.12)
	else:
		g.box(l.x-.12,l.y-.09,l.x+.12,l.y+.09,y,y+.16,col,col.darkened(.2),col.darkened(.3))

# ---------------------------------------------------------------- Shelter 7 and Area 67 (10k)

## usRegGround: the hazard floors, the door tracks, then the region's three shades
func reg_ground(tile: int, hz: int, x: int, y: int, h: float) -> Color:
	if tile==PalMaps.T_WATER: return Color("#16303c") if h<.5 else Color("#142b36")
	if tile==PalMaps.T_BRIDGE: return Color("#4a463c")
	if hz==UsDeep.HZ_ACID: return Color("#2f5a1e") if h<.5 else Color("#2a5219")
	if hz==UsDeep.HZ_RAD: return Color("#3a3a1e") if h<.5 else Color("#36361c")
	if hz==UsDeep.HZ_GRAV: return Color("#2a3448") if h<.5 else Color("#283244")
	if hz==UsDeep.HZ_GAS: return Color("#26281f")
	if hz==UsDeep.HZ_BLAST: return Color("#3a2a14") if (x+y)&1 else Color("#1e1a14")
	var F=[["#30322d","#2c2e29","#292b26"],["#30312a","#2d2e27","#2a2b24"],["#363b40","#33383d","#30353a"]][reg-1]
	return Color(F[0 if h<.2 else (1 if h<.75 else 2)])

## usRegDetail: radiation trefoils, vent grates, low-gravity rings, alien growth, lab tiles, painted lines
func reg_detail(g: V3Mesh, hz: int, x: int, y: int, h: float):
	var cx=x+.5
	var cy=y+.5
	if hz==UsDeep.HZ_RAD and h>.82:
		for k in 3:
			var a=k*2.094+.5
			for i in 4:
				var p=a+i*.225
				var q=a+(i+1)*.225
				g.tri(Vector3(cx,.004,cy),Vector3(cx+cos(q)*.22,.004,cy+sin(q)*.22),Vector3(cx+cos(p)*.22,.004,cy+sin(p)*.22),Color("#6a6424"),Vector3.UP)
	elif hz==UsDeep.HZ_GAS:   # a grate
		for k in range(-2,3):
			flat_line(g,Vector3(x+.15,.004,cy+k*.12),Vector3(x+.85,.004,cy+k*.12),.018,Color("#141612"))
	elif hz==UsDeep.HZ_GRAV and h>.7:
		arc(g,cx,cy,.4,.012,0,TAU,.004,Color("#3a4a6a"),20)
	elif reg==3 and h>.93:   # alien growth through the floor
		g.disc(cx+.1,cy,.24,.16,.004,Color("#3a2a44"),10)
		g.disc(cx-.06,cy+.04,.13,.08,.006,Color("#2e5a2c"),8)
	elif reg==3 and h<.5 and (x+y)%4==0:   # lab floor tiles
		flat_line(g,Vector3(x,.003,y+1),Vector3(x+1,.003,y+1),.008,Color("#3a3f44"))
	elif reg==2 and h>.9:   # a painted line
		flat_line(g,Vector3(cx-.18,.004,cy),Vector3(cx+.18,.004,cy),.035,Color("#5a3a1e"))

## what a boss leaves on the floor and how his moves are telegraphed (see-through fills in hz, strokes in g), the
## vents' gas and the blast doors' warnings, Area 67's drones (in lv)
func deep(g: V3Mesh, hz: V3Mesh, lv: V3Mesh, s, U, t: float):
	var pulse=.5+.5*sin(t*14)
	if s.lay.has("vents") and U.has("vents"):
		for n in s.lay.vents.size():
			var st=int(U.vents[n].s)
			if st==0: continue
			var v=s.lay.vents[n]
			for k in v.cloud:
				if (k*7)%3: continue
				var x=k%s.N+.5
				var y=int(k/s.N)+.5
				if not near(x,y,1.0): continue
				var a=.22 if st==2 else .08+.06*sin(t*8)
				var col=Color(150/255.0,210/255.0,70/255.0,a)
				var bob=.03*sin(t*1.7+k)
				hz.prism(x+sin(t+k)*.08,y,.62,.04,.22+bob,col,col,10,.5)   # a low, flat cloud hugging the floor
				hz.prism(x+sin(t+k)*.08,y,.5,.22+bob,.34+bob,col,col,10,.22)
	if s.lay.has("blast") and U.has("blast"):
		for n in s.lay.blast.size():
			if int(U.blast[n])!=1: continue
			for tt in s.lay.blast[n].tiles:
				hz.disc(tt[0]+.5,tt[1]+.5,.45,.45,.03,Color(1,170/255.0,40/255.0,.25+.25*sin(t*14)),12)
	for f in U.get("bfx",[]):
		var w=minf(1.0,f.t/f.warn) if f.warn>0 else 1.0
		var live: bool=f.t>=f.warn
		match f.k:
			"water":
				wedge(hz,f.x,f.y,f.a,f.r,f.half,Color(90/255.0,170/255.0,1,.16+.08*sin(t*30)),.03)
				for i in 3:
					var a=f.a+(randf()-.5)*2*f.half
					var d=randf()*f.r
					g.box(f.x+cos(a)*d-.03,f.y+sin(a)*d-.03,f.x+cos(a)*d+.03,f.y+sin(a)*d+.03,.03,.06,Color("#c8ebff"),Color("#c8ebff"),Color("#c8ebff"))
			"gas":
				var col=Color(150/255.0,210/255.0,70/255.0,.26 if live else .06+.16*w)
				hz.quad(Vector3(f.x,.05,f.y),Vector3(f.x,.05,f.y1),Vector3(f.x1,.05,f.y1),Vector3(f.x1,.05,f.y),col)
				if live:
					for i in 10:
						var px=f.x+(f.x1-f.x)*fmod(i*.37+.1,1.0)
						var py=f.y+(f.y1-f.y)*fmod(i*.61+.3,1.0)
						hz.prism(px+sin(t+i)*.1,py,.6,.05,.3,Color(150/255.0,210/255.0,70/255.0,.14),Color(150/255.0,210/255.0,70/255.0,.14),10,.35)
				for e in [[f.x,f.y,f.x1,f.y],[f.x1,f.y,f.x1,f.y1],[f.x1,f.y1,f.x,f.y1],[f.x,f.y1,f.x,f.y]]:
					flat_line(g,Vector3(e[0],.06,e[1]),Vector3(e[2],.06,e[3]),.025,dim(Color("#b4e65a"),.5+.4*pulse if not live else .5))
			"ring":
				if not live:
					arc(g,f.x,f.y,.9,.05,0,TAU,.05,dim(Color("#b8a8ff"),.4+.5*pulse),32)
				else:
					var R=(f.t-f.warn)*UsDeep.VIS.pulse.speed
					arc(hz,f.x,f.y,R,UsDeep.VIS.pulse.w,0,TAU,.06,Color(184/255.0,168/255.0,1,.55),48)
					arc(g,f.x,f.y,R,.02,0,TAU,.07,Color("#e8e2ff"),48)
			"acid":
				if live:
					hz.disc(f.x,f.y,f.r,f.r,.04,Color(124/255.0,1,107/255.0,.3),24)
					for i in 3:
						var a=t*2+i*2.1
						g.prism(f.x+cos(a)*f.r*.5,f.y+sin(a*1.3)*f.r*.5,.05,.04,.08,Color("#c8ffa0"),Color("#c8ffa0"),6)
			"circle":
				if not live:
					arc(g,f.x,f.y,f.r,.035,0,TAU,.05,dim(Color("#ff3c28"),.55+.35*pulse),40)
					hz.disc(f.x,f.y,f.r*w,f.r*w,.045,Color(10/255.0,20/255.0,20/255.0,.2+.4*w) if f.get("tank",false) else Color(1,60/255.0,40/255.0,.12+.18*w),32)
			"well":
				var R2=UsDeep.VIS.well.r
				for i in 24:
					var a0=TAU*i/24-t*1.2
					arc(g,f.x,f.y,R2,.03,a0,a0+TAU/24*.55,.05,dim(Color("#b8a8ff"),.6 if live else .3+.4*pulse),2)
				if live:
					for i in 6:
						var r2=R2*(1-fmod(t*.6+i/6.0,1.0))
						var a=t*3+i*1.05
						arc(hz,f.x,f.y,r2,.04,a,a+1.2,.05,Color(184/255.0,168/255.0,1,.35),8)
					hz.disc(f.x,f.y,UsDeep.VIS.well.core,UsDeep.VIS.well.core,.05,Color(120/255.0,90/255.0,1,.35),24)
			"turret":
				if not live:
					g.bar(Vector3(f.x,.6,f.y),Vector3(f.x1,.6,f.y1),.02,dim(Color("#ff3c28"),.45+.4*pulse))
			"blink":
				var R3=UsDeep.VIS.blink.r
				hz.disc(f.x,f.y,R3*w,R3*w,.05,Color(1,1,1,.25+.55*w),32)
				arc(g,f.x,f.y,R3,.03,0,TAU,.06,Color("#ffffff"),40)
	for e in s.enemies:
		if e.dead: continue
		if e.type=="drone":
			if near(e.x,e.y,0.6): drone(lv,g,e,s)
			continue
		if e.type!="boss" or e.get("boss","")=="pitboss": continue
		var st=int(e.get("st",0))
		if st==63:   # the mop arc
			wedge(hz,e.x,e.y,atan2(e.ly-e.y,e.lx-e.x),UsDeep.CUS.mop.r,UsDeep.CUS.mop.half,Color(120/255.0,200/255.0,1,.16+.2*pulse),.04)
		elif st in [64,72,82]:   # a stage change
			var f2=1.0-e.stT/maxf(.01,e.stM)
			arc(g,e.x,e.y,1.2+f2*.6,.04,0,TAU,.05,dim(Color({64:"#ff3a2a",72:"#7cff6b",82:"#b8a8ff"}[st]),.4+.4*pulse),40)
		elif st==71:   # the stomp
			var f3=1.0-e.stT/maxf(.01,e.stM)
			arc(g,e.x,e.y,UsDeep.GK.stomp.r,.035,0,TAU,.05,dim(Color("#ff3c28"),.55+.3*pulse),40)
			arc(g,e.x,e.y,UsDeep.GK.stomp.r*(1-f3*.6),.025,0,TAU,.05,dim(Color("#ff3c28"),.3),40)
		elif st==74:   # the pilot's sidearm line
			g.bar(Vector3(e.x,.5,e.y),Vector3(e.lx,.5,e.ly),.012,dim(Color("#ff3c28"),.5+.3*pulse))
		if int(e.get("ub",0))&1:   # the Gatekeeper's raised shield: a pale arc in front of him
			var a=e.aim.angle()
			arc(hz,e.x,e.y,.85,.06,a-.8,a+.8,.4,Color(154/255.0,216/255.0,1,.35),12)

## a wedge on the floor: a fan from (x, y) along a0, radius r, half-angle half
static func wedge(g: V3Mesh, x: float, y: float, a0: float, r: float, half: float, col: Color, h: float):
	for i in 12:
		var a=a0+(i/12.0-.5)*2*half
		var b=a0+((i+1)/12.0-.5)*2*half
		g.tri(Vector3(x,h,y),Vector3(x+cos(b)*r,h,y+sin(b)*r),Vector3(x+cos(a)*r,h,y+sin(a)*r),col,Vector3.UP)

## a drone: a dark lens hovering over its own shadow, a green ring round it (pale in your light), its eye on you
func drone(g: V3Mesh, glow: V3Mesh, e, s):
	var h=V3.WALL_H*(.55+.08*sin(e.walk))*1.6
	var lit: bool=e.get("lit",false)
	g.disc(e.x,e.y,.2,.14,.01,Color("#111110"),10)
	var body=Color("#e8ffe0") if e.flash>0 else Color("#1c2620")
	g.prism(e.x,e.y,.17,h-.06,h+.06,body,body.lightened(.1),10,.12)
	arc(glow,e.x,e.y,.24,.025,0,TAU,h,Color("#d8ff9a") if lit else Color("#7cff6b"),16)
	glow.prism(e.x+e.aim.x*.12,e.y+e.aim.y*.12,.04,h-.02,h+.04,Color("#b8ff7a"),Color("#b8ff7a"),6)

# ---------------------------------------------------------------- the Flood Tunnels' look

## usGroundCol: the floor's three shades, the low ground's, water, bridges
static func ground_col(tile: int, h: float) -> Color:
	if tile==PalMaps.T_WATER: return Color("#16303c") if h<.5 else Color("#142b36")
	if tile==PalMaps.T_BRIDGE: return Color("#4a463c")
	if tile==PalMaps.T_LOW: return Color("#2c3532") if h<.33 else (Color("#2a322f") if h<.66 else Color("#28302d"))
	return Color("#30322d") if h<.2 else (Color("#2c2e29") if h<.75 else Color("#292b26"))

## usGroundDetail: a crack, a puddle (catching the grates' neon), or spilt paint, by the tile's hash
static func ground_detail(g: V3Mesh, x: int, y: int, h: float):
	if h>.9:
		var cx=x+.3+h*.4
		var cy=y+.5
		var a=Vector3(cx-.18,.004,cy+.06)
		var b=Vector3(cx+.04,.004,cy-.04)
		var c=Vector3(cx+.2,.004,cy+.05)
		flat_line(g,a,b,.012,Color("#1c1c1a"))
		flat_line(g,b,c,.012,Color("#1c1c1a"))
	elif h<.06:
		g.disc(x+.5,y+.5,.3,.22,.004,Color("#22343a"),14)
		if h<.03: g.disc(x+.53,y+.5,.18,.07,.006,Color("#5a3150") if h<.015 else Color("#244a58"),12)
	elif h>.8 and h<.83:
		g.disc(x+.5,y+.5,.26,.18,.004,[Color("#4a2a42"),Color("#4a4226"),Color("#2e4a2a")][(x+y)%3],12)

static func flat_line(g: V3Mesh, a: Vector3, b: Vector3, w: float, col: Color):
	var d=(b-a).normalized()
	var n=Vector3(-d.z,0,d.x)*w
	g.quad(a-n,a+n,b+n,b-n,col)

## usTagOf: which walls carry a tag, about 3 in 5, a style from the tile's own hash (0: none)
static func tag_of(k: int) -> int:
	var h:=mul32(k,2654435761)
	h^=h>>15
	h=mul32(h,2246822519)
	h^=h>>13
	var n:=h%5
	return 0 if n<2 else n-1

## a*b mod 2^32 without overflowing GDScript's 64-bit ints (Math.imul's low bits)
static func mul32(a: int, b: int) -> int:
	a&=0xffffffff
	var lo:=(a*(b&0xffff))&0xffffffff
	var hi:=((a*((b>>16)&0xffff))&0xffff)<<16
	return (lo+hi)&0xffffffff

## a standing tunnel wall's paint: concrete courses and a flood line on both faces the camera sees, and its tag
func wall_face(g: V3Mesh, x: int, y: int, k: int):
	var H=1.25
	var L=func(s: float,f: float) -> Vector3: return Vector3(x+s,f*H,y+1.003)   # the south face, west to east
	var R=func(s: float,f: float) -> Vector3: return Vector3(x+1.003,f*H,y+1-s)   # the east face, south to north
	var dark=Color(WALL_COL[reg]).darkened(.35)
	for F in [L,R]:
		for f in [.35,.7]: face_line(g,F,[[0,f],[1,f]],.008,dark)
		face_line(g,F,[[0,.1],[1,.1]],.008,Color(WALL_COL[reg]).lightened(.08))
		if reg==2: face_line(g,F,[[0,.5],[1,.5]],.025,Color("#a8642a"),.001)   # Shelter 7's orange band
	if reg==3:   # growth up the lab wall
		face_line(g,L,[[.2,.2],[.28,.42],[.38,.62],[.5,.8]],.018,Color("#5aa050"),.001)
	dress.wall_geo(g,x,y,k)
	if upgraded and dress.service_bay(g,x,y,k): return
	if reg!=1 or dress.mute.has(k): return
	var v=tag_of(k)
	if v==1:   # a bubble tag: a fat pink loop with a cyan outline and a highlight
		var P=[[.14,.32],[.24,.62],[.36,.34],[.46,.6],[.58,.3],[.7,.58],[.84,.36]]
		face_line(g,L,P,.07,Color("#3f8faa"),.001)
		face_line(g,L,P,.044,Color("#c2489f"),.002)
		face_line(g,L,P.slice(1,4).map(func(q): return [q[0],q[1]+.04]),.012,Color("#e8c8dc"),.003)
	elif v==2:   # a yellow zigzag with drips, and an orange underline
		var P=[[.12,.62],[.26,.42],[.4,.66],[.54,.4],[.68,.64],[.84,.44]]
		face_line(g,R,P,.034,Color("#c8a63a"),.002)
		for q in [P[1],P[3],P[5]]: face_line(g,R,[q,[q[0],q[1]-.2-q[0]*.12]],.016,Color("#c8a63a"),.002)
		face_line(g,R,[[.1,.3],[.88,.3]],.024,Color("#c2703a"),.002)
	elif v==3:   # a green star and a violet scrawl across both faces
		var c: Vector3=L.call(.3,.5)
		var r=H*.16
		for i in 10:
			var a0=-PI/2+i*PI/5
			var a1=-PI/2+(i+1)*PI/5
			var r0=r*(.45 if i%2 else 1.0)
			var r1=r*(.45 if (i+1)%2 else 1.0)
			g.tri(c+Vector3(cos(a0)*r0*1.3*.8,-sin(a0)*r0,.002),c+Vector3(cos(a1)*r1*1.3*.8,-sin(a1)*r1,.002),c+Vector3(0,0,.002),Color("#62b450"),Vector3(0,0,1))
		face_line(g,L,[[.55,.62],[.66,.38],[.78,.6],[.9,.4]],.03,Color("#8a6ac2"),.002)
		face_line(g,R,[[.06,.42],[.2,.62],[.34,.36],[.5,.56]],.03,Color("#8a6ac2"),.002)

## a painted stroke along a wall face: F maps (along, up) to the face; quads in the face's plane, lifted off it a hair
static func face_line(g: V3Mesh, F: Callable, pts: Array, w: float, col: Color, lift: float = 0.0):
	for i in pts.size()-1:
		var a: Vector3=F.call(pts[i][0],pts[i][1])
		var b: Vector3=F.call(pts[i+1][0],pts[i+1][1])
		var along=(F.call(1,0)-F.call(0,0)).normalized()
		var nrm=along.cross(Vector3.UP).normalized()
		if nrm.dot(Vector3(1,0,1))<0: nrm=-nrm   # out of the wall, toward the camera
		a+=nrm*lift
		b+=nrm*lift
		var d=(b-a).normalized()
		var side=nrm.cross(d).normalized()*w
		g.quad(a-side,a+side,b+side,b-side,col)

## DUNGEON BRIGHTNESS on BRIGHT: every raider marked over the dark, a ring at the feet and a point over the head
func bright_marks(g: V3Mesh, s):
	for e in s.enemies:
		if e.dead or not near(e.x,e.y,0.6): continue
		var col=Color("#ffd65a") if e.type=="boss" else Color("#ff785a")
		ring(g,e.x,e.y,.42,.02,.03,col,24)
		g.prism(e.x,e.y,0.0,1.05,1.17,col,col,3,.09)

static func loot_col(l) -> String:
	var T=UsLoot.tables()
	if l.kind=="weapon": return RAR_COL.get(str(l.w.r),"#9a958a")
	if l.kind=="perk":
		var P=T.perks.get(l.k,T.get("sig_perks",{}).get(l.k,{}))
		return RAR_COL.get(str(P.get("r","c")),"#9a958a")
	if l.kind=="relic": return RAR_COL.get(str(T.relics.get(l.k,{}).get("r","c")),"#9a958a")
	return "#c8c3b8"
