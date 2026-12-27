extends RefCounted
## Solo Yard and Understrip perspectives. The simulation retains horizontal aim and cover checks.
const Arms := preload("res://scripts/view3d/yard_arms.gd")
var arms: Arms
var torch: SpotLight3D
var underground := false
enum { TACTICAL, SHOULDER, EYES }
var mode := TACTICAL
var yaw := 0.0
var pitch := 0.0
var distance := 1.65
var hide_self := false
var old_mouse := Input.MOUSE_MODE_VISIBLE
var cursor := Vector2.ZERO
var saved := {}
var ignore_motion := false

## a match these views are for
func suits(m) -> bool:
	return not m.demo and m.net.mode == "solo" \
		and (m.sim.map_id == "yard" or m.sim.understrip()) and not m.sim.is_frost() and m.sim.pvp() == ""

func allowed(m) -> bool:
	return m.v3.on and m.v3.visible and suits(m) \
		and (mode == TACTICAL or underground == m.sim.understrip()) \
		and not (is_instance_valid(m.us_shop) and m.us_shop.merchant>=0) \
		and not m.menus.active() and not m.armory_open and not m.skills_open and not m.sim.game.paused \
		and m.sim.game.phase != "over" and m.sim.player.alive and not m.sim.player.downed

func handle(m, e: InputEvent) -> bool:
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_F6 and allowed(m):
			if mode == EYES:
				leave(m)
			else:
				if mode == TACTICAL:
					enter(m)
				else:
					mode = EYES
					pitch = clampf(pitch, -0.24, 0.24)
				m.ui_layer.queue_redraw()
			return true
		if mode != TACTICAL and e.keycode in [KEY_F7, KEY_ESCAPE]:
			leave(m)
			return true
	if mode == TACTICAL:
		return false
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_LEFT:
			m.mouse_pulls = (m.mouse_pulls+1)&255
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			m.do_action("roll")
	if e is InputEventKey and e.pressed and not e.echo:
		if underground:
			for action in ["armory","kit","drink","mat1","mat2","piece","build"]:
				if e.is_action_pressed("pal_"+action):
					m.do_action(action)
					if not allowed(m):
						leave(m)
					return true
		for action in ["reload","roll","start","nade","special","delgado"]:
			if e.is_action_pressed("pal_"+action):
				m.do_action(action)
				return true
		for action in ["armory","kit","build","pause","skills"]:
			if e.is_action_pressed("pal_"+action):
				leave(m)
				if action != "build":
					m.do_action(action)
				return true
	if e is InputEventMouseMotion:
		if not ignore_motion:
			yaw = wrapf(yaw - e.relative.x * 0.003, -PI, PI)
			pitch = clampf(pitch - e.relative.y * 0.003, -1.25, 1.1)
			if arms != null:
				arms.sway = (arms.sway+Vector2(-e.relative.x,e.relative.y)*.00035).limit_length(.022)
		ignore_motion = false
	if mode == SHOULDER and e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			distance = maxf(0.65,distance-0.15)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance = minf(2.8,distance+0.15)
	return true

func enter(m) -> void:
	var layers := {"fx":m.fx_layer.visible,"glow":m.glow_layer.visible,"panel":m.panel_layer.visible}
	look(m)
	saved.merge(layers)
	cursor = m.get_viewport().get_mouse_position()
	old_mouse = Input.mouse_mode
	m.fire_blocked = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	ignore_motion = true
	m.fx_layer.hide()
	m.glow_layer.hide()
	m.panel_layer.hide()
	m.queue_redraw()

## the picture's side of it: the camera, the haze and the torch. V3Warm also goes through here and back (unlook)
## while a match loads.
func look(m) -> void:
	var v = m.v3
	var cam: Camera3D = v.cam
	var env: Environment = v.env
	underground = m.sim.understrip()
	saved = {"transform":cam.transform,"near":cam.near,"far":cam.far,"fov":cam.fov,
		"size":cam.size,"shade":m.light_rect.visible,"bg":env.background_color,"fog":env.fog_enabled,"density":env.fog_density,
		"color":env.fog_light_color}
	var aim: Vector2 = m.sim.player.aim
	yaw = atan2(-aim.x,-aim.y)
	pitch = -0.23
	mode = SHOULDER
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.near = 0.012
	cam.far = 65.0
	var sky := Color("#879da4").lerp(Color("#16202f"),clampf(float(m.light.L),0,1))
	env.background_color = sky
	env.fog_enabled = true
	env.fog_density = 0.022
	env.fog_light_color = sky
	if underground:
		m.light_rect.hide()
		env.background_color = Color("#090e11")
		env.fog_light_color = Color("#142027")
		env.fog_density = .125
		cam.far = 16.0
		if torch == null:
			torch=SpotLight3D.new()
			v.add_child(torch)
			torch.spot_angle=36.0
			torch.spot_attenuation=1.25
			torch.light_color=Color("#fff1d2")
			torch.light_cull_mask=1
		torch.visible=true

func leave(m) -> void:
	if mode == TACTICAL:
		return
	unlook(m)
	m.fire_blocked = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	m.fx_layer.visible = saved.fx
	m.glow_layer.visible = saved.glow
	m.panel_layer.visible = saved.panel
	Input.mouse_mode = old_mouse
	Input.warp_mouse(cursor)
	m.queue_redraw()
	m.ui_layer.queue_redraw()

func unlook(m) -> void:
	mode = TACTICAL
	underground = false
	m.light_rect.visible = saved.shade
	if torch != null:
		torch.hide()
	if arms != null:
		arms.hide()
	hide_self = false
	var cam: Camera3D = m.v3.cam
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.transform = saved.transform
	cam.near = saved.near
	cam.far = saved.far
	cam.size = saved.size
	cam.fov = saved.fov
	var env: Environment = m.v3.env
	env.background_color = saved.bg
	env.fog_enabled = saved.fog
	env.fog_density = saved.density
	env.fog_light_color = saved.color

func aim(m) -> Vector2:
	var forward := Vector2(-sin(yaw),-cos(yaw))
	if mode == EYES or hide_self:
		return forward
	# Resolve the shoulder offset at chest height, then fire from the player, never the camera.
	var pos: Vector3 = m.v3.cam.position
	var p: Dictionary = m.sim.player
	var origin := Vector2(p.x,p.y)
	var offset := Vector2(pos.x,pos.z)-origin
	var depth := clampf((pos.y-.48)/maxf(.01,-tan(pitch)),1.0-offset.dot(forward),float(p.gun.range)-offset.dot(forward))
	return (offset+forward*depth).normalized()

func update_model(v,dt: float) -> void:
	if underground:
		var pl: Dictionary = v.sim.player
		torch.position = v.at(pl.x,pl.y,.82)
		torch.basis = v.cam.basis
		torch.spot_range = 5.4*UsLoot.cone(pl)
		torch.light_energy = 3.0
	if not hide_self:
		if arms != null:
			arms.hide()
		return
	if arms == null:
		arms = Arms.new()
		v.cam.add_child(arms)
		if not arms.load_arms():
			arms.queue_free()
			arms = null
			leave(v.m)
			return
	var p: Dictionary = v.sim.player
	var secondary: String = p.w2.id if underground and p.get("wSel",0)==1 and p.get("w2")!=null else ""
	arms.equip(v.lib,p.cls,secondary)
	arms.pose(p,dt,v.sim.rolling(p))
	arms.show()

func hud(m, layer: CanvasItem) -> void:
	var p: Dictionary = m.sim.player
	var center := layer.get_viewport_rect().size*.5
	var text := "FIRST PERSON" if mode == EYES else "THIRD PERSON"
	var ammo := "RELOADING" if p.rl>0 else ("%d / %d" % [p.ammo,p.gun.mag] if p.gun.get("mag",0)>0 else "READY")
	var gold := Color("#efd795")
	layer.draw_rect(Rect2(18,18,426,40),Color(.04,.045,.035,.84))
	layer.draw_string(ThemeDB.fallback_font,Vector2(32,44),text+"    F6  Cycle     Esc  Tactical     "+str(m.sim.game.phase).to_upper(),HORIZONTAL_ALIGNMENT_LEFT,-1,15,gold)
	var corner := Vector2(22,center.y*2-66)
	layer.draw_rect(Rect2(corner,Vector2(340,44)),Color(.04,.045,.035,.84))
	var weapon := str(p.cls).to_upper()
	if underground:
		if p.get("wSel",0)==1 and p.get("w2")!=null:
			weapon=str(p.w2.id).trim_prefix("w_").to_upper()
		var u: Dictionary=m.sim.game.us
		var msg := "L%d   %s    Juice %d    %s ×%d" % [u.level+1,m.sim.lay.map.name,p.uj,p.uSel,p.ui.get(p.uSel,0)]
		layer.draw_rect(Rect2(corner-Vector2(0,34),Vector2(430,34)),Color(.04,.045,.035,.84))
		layer.draw_string(ThemeDB.fallback_font,corner+Vector2(12,-11),msg,HORIZONTAL_ALIGNMENT_LEFT,-1,15,gold)
		var prompt := underground_prompt(m,p)
		if prompt!="":
			layer.draw_string(ThemeDB.fallback_font,center+Vector2(-240,68),prompt,HORIZONTAL_ALIGNMENT_CENTER,480,18,gold)
	layer.draw_string(ThemeDB.fallback_font,corner+Vector2(12,28),"HP  %d     %s     %s" % [ceili(p.hp),weapon,ammo],HORIZONTAL_ALIGNMENT_LEFT,-1,17,gold)
	if p.get("markT",0.0)>0:   # a spotter has you: the mark that floats over you in the usual view
		var red := Color("#ff4a3a")
		var at := Vector2(center.x-46,center.y*.42)   # over the heads, clear of the aim
		layer.draw_rect(Rect2(at-Vector2(18,18),Vector2(128,36)),Color(.04,.045,.035,.84))
		layer.draw_colored_polygon(PackedVector2Array([at-Vector2(0,11),at+Vector2(8,0),at+Vector2(0,11),at-Vector2(8,0)]),red)
		layer.draw_string(ThemeDB.fallback_font,at+Vector2(16,6),"SPOTTED",HORIZONTAL_ALIGNMENT_LEFT,-1,16,red)
	for dir in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
		layer.draw_line(center+dir*4,center+dir*11,Color.BLACK,4)
		layer.draw_line(center+dir*4,center+dir*11,Color.WHITE,2)

func underground_prompt(m,p: Dictionary) -> String:
	var s: Sim=m.sim
	var pos:=Vector2(p.x,p.y)
	var key: String=m.settings.keys_label("armory")+"   "
	for item in s.game.us.loot:
		if pos.distance_to(Vector2(item.x,item.y))<.85:
			return key+"TAKE "+m._us_loot_name(item)
	if s.us.merchant_at(p)>=0:
		return key+"TRADE"
	for sh in s.lay.shrines:
		if pos.distance_to(Vector2(sh.x,sh.y))<1.8 and (not sh.arena or s.game.us.bossDown):
			return key+"REST AT SHRINE"
	for i in s.lay.doors.size():
		var cells: Array=s.lay.doors[i].tiles
		if cells.is_empty() or int(s.game.us.opened)&(1<<i): continue
		if pos.distance_to(Vector2(cells[0][0]+.5,cells[0][1]+.5))<2:
			return key+"SERVICE DOOR"
	var e: Array=s.lay.exit
	if pos.distance_to(Vector2(e[0],e[1]))<2.5:
		if UsDeep.boss_of(s)!="" and not s.game.us.bossDown:
			return "LIFT LOCKED"
		return "LIFT   %d%%" % int(s.game.us.exitT*100/3)
	return ""

func place(v) -> void:
	var s: Sim = v.sim
	var p: Dictionary = s.player
	var cam: Camera3D = v.cam
	cam.basis = Basis.from_euler(Vector3(pitch,yaw,0))
	cam.fov = 72.0 if mode == EYES else 63.0
	var pivot: Vector3 = v.at(p.x,p.y,0.84)
	cam.position = pivot
	hide_self = mode == EYES
	if mode == EYES:
		return
	# The Yard uses grid cells, not physics bodies. Sweep the shoulder offset and boom together.
	var offset := cam.basis.z*distance + cam.basis.x*0.34 + Vector3.UP*0.24
	var steps := ceili(offset.length()/0.045)
	for step in range(1,steps+1):
		var q := pivot + offset*(float(step)/steps)
		if blocked(s,q):
			break
		cam.position = q
	if cam.position.distance_to(pivot)<0.45:
		hide_self = true
		cam.position = pivot

func blocked(s: Sim, q: Vector3) -> bool:
	const R := 0.105
	if underground and q.y>1.9:
		return true
	if q.y<R or q.x<R or q.z<R or q.x>s.N-R or q.z>s.N-R:
		return true
	for j in range(floori(q.z-R),floori(q.z+R)+1):
		for i in range(floori(q.x-R),floori(q.x+R)+1):
			if not s.inb(i,j):
				return true
			if underground and PalMaps.terr_solid(s.terr[s.idx(i,j)]):
				return true
			if not underground and i==s.core.i and j==s.core.j:
				if q.y<1.045 or (q.y<1.42 and Vector2(q.x-i,q.z-j).distance_to(Vector2(.22,.26))<.24):
					return true
			if q.y<0.82 and s.walls[s.idx(i,j)] != null:
				return true
	if q.y<0.95:
		for n in s.nodes:
			if absf(q.x-n.i-0.5)<0.49 and absf(q.z-n.j-0.5)<0.49:
				return true
	return false
