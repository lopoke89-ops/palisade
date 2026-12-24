extends Node3D
## First-person rig in camera space. Compress depth to keep the hands within the player collision radius.
const SCALE := 0.15
var weapon_id := ""
var support: Node3D
var gun: Node3D
var weapons := {}
var sway := Vector2.ZERO
var lower := 0.0

func load_arms() -> bool:
	var packed := load("res://art/astra/arms.glb") as PackedScene
	if packed == null:
		return false
	var arms := packed.instantiate()
	if arms == null:
		return false
	add_child(arms)
	support = arms.find_child("Support",true,false) as Node3D
	_setup(arms)
	scale = Vector3.ONE*SCALE
	return support != null

func _setup(root: Node3D) -> void:
	for node in ArtLibrary._all(root):
		if node is MeshInstance3D:
			node.layers = 2
			# Keep material changes local to the viewmodel. Metallic world props have no sky reflections here.
			for index in node.mesh.get_surface_count():
				var source := node.get_active_material(index) as BaseMaterial3D
				if source == null:
					continue
				var mat := source.duplicate() as BaseMaterial3D
				mat.metallic = 0.05
				mat.roughness = 0.78
				if root == gun:
					mat.vertex_color_is_srgb = false
					mat.albedo_texture = null
					mat.normal_enabled = false
				if node.material_override != null:
					node.material_override = mat
				else:
					node.set_surface_override_material(index,mat)
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED

func equip(lib: ArtLibrary, cls: String, secondary: String="") -> void:
	var wanted: String = secondary if secondary!="" else ArtLibrary.CLASS_WEAPON.get(cls,"weapon:carbine")
	if weapon_id == wanted:
		return
	# Hold each equipped model under the rig. Avoid releasing materials mid-frame on a swap.
	if not weapons.has(wanted):
		var model := UsWeapons.build(wanted) if secondary!="" else lib.instantiate_id(wanted)
		if model == null:
			return
		weapons[wanted] = model
	if gun != null:
		gun.hide()
	gun = weapons[wanted]
	if gun.get_parent()==null:
		add_child(gun)
		gun.rotation.y = PI
		_setup(gun)
	gun.show()
	var socket := ArtLibrary.named(gun,"Support") as Node3D
	support.position.z = 0.3378 - socket.position.z if socket else 0.0
	if secondary!="":
		support.position.z=0.12 if secondary in ["w_sawnoff","w_taser"] else 0.02
	weapon_id = wanted

func pose(p: Dictionary, dt: float, rolling: bool) -> void:
	var kick := exp(-float(p.sinceShot)*22.0)
	var walk := float(p.walk)
	var reload_amount := 1.0 if p.rl>0 or rolling else 0.0
	lower = move_toward(lower,reload_amount,dt*5.0)
	sway = sway.lerp(Vector2.ZERO,1.0-exp(-12.0*dt))
	position = SCALE*Vector3(.21+.012*sin(walk)+sway.x,-.328+.009*cos(walk*2)+sway.y-.07*lower,-.567+.044*kick)
	rotation = Vector3(.058+.049*kick-.19*lower,.18+.09*lower,-.04+.38*lower)
