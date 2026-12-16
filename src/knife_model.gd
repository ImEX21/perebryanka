extends Node3D

const Gear = preload("res://gear_mesh.gd")
var pistol_body: MeshInstance3D
var silver_finish := false

const GRIP_WRIST := Vector3(0.006, -0.010, 0.047)

var skin: Material
var weapon: Node3D
var pistol: Node3D
var rifle: Node3D
var bat: Node3D
var bat_selected:=false
var deagle_selected:=false
var ak_selected:=false
var grenade:Node3D
var grenade_selected:=false
var heavy_selected:=0
var rocket_skin := false
var launcher:Node3D
var machine_gun:Node3D
var muzzle: MeshInstance3D
var magazine: MeshInstance3D
var view_side := 1.0
var hand_only := false
var sleeve_view: MeshInstance3D
var cuff_view: MeshInstance3D

func _ready() -> void:
	build_hand()
	if hand_only:
		var reflect := Transform3D(Basis.from_scale(Vector3(-1,1,1)),Vector3.ZERO)
		for mesh in get_children():
			if mesh is MeshInstance3D: mesh.transform = reflect*mesh.transform
		return
	weapon = Gear.attach(self,"knife")
	weapon.position = Vector3(-0.009, 0.041, -0.012)
	build_pistol()
	rifle = preload("res://rifle_model.gd").new()
	add_child(rifle)
	rifle.position = Vector3(-0.012,0.038,-0.08)
	rifle.hide()
	bat = Gear.attach(self,"bat")
	bat.hide()
	grenade=preload("res://item_model.gd").new()
	add_child(grenade)
	grenade.position=Vector3(0,0.04,0)
	grenade.build("grenade")
	grenade.hide()

func build_heavy() -> void:
	if is_instance_valid(launcher):return
	machine_gun=preload("res://rifle_model.gd").new()
	add_child(machine_gun)
	machine_gun.position=rifle.position
	machine_gun.scale=Vector3(1.3,1.3,1.25)
	machine_gun.set_variant(false,true)
	machine_gun.hide()
	launcher=preload("res://rpg_model.gd").new()
	add_child(launcher)
	launcher.position=rifle.position
	launcher.hide()

func build_pistol() -> void:
	pistol = Node3D.new()
	add_child(pistol)
	pistol.position = Vector3(-0.012, 0.032, -0.004)
	pistol_body = Gear.attach(pistol,"pistol")
	magazine = Gear.attach(pistol,"pistol_base")
	magazine.position = Vector3(0,-0.081,0.016)
	var flash := StandardMaterial3D.new()
	flash.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash.albedo_color = Color(1.0, 0.74, 0.28)
	var flame := SphereMesh.new()
	flame.radial_segments = 8
	flame.rings = 4
	muzzle = part(flame, flash, Vector3(0, 0.024, -0.180), Vector3(0.074, 0.064, 0.117), pistol)
	muzzle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	muzzle.hide()

func set_item(blade_visible: bool, pistol_visible: bool, rifle_visible := false) -> void:
	if heavy_selected>0 and rifle_visible:build_heavy()
	weapon.visible = blade_visible and not bat_selected
	bat.visible = blade_visible and bat_selected
	pistol.visible = pistol_visible
	rifle.visible = rifle_visible and heavy_selected==0
	if is_instance_valid(machine_gun):
		machine_gun.visible = rifle_visible and heavy_selected==2
		if machine_gun.visible:
			var skin_mesh := Gear.model("rocketgun" if rocket_skin else "machine_gun")
			if machine_gun.body.mesh != skin_mesh: machine_gun.body.mesh = skin_mesh
	if is_instance_valid(launcher):launcher.visible = rifle_visible and heavy_selected==1
	grenade.visible=grenade_selected
	if silver_finish != deagle_selected:
		silver_finish = deagle_selected
		var id := "deagle" if silver_finish else "pistol"
		pistol_body.mesh = Gear.model(id)
		magazine.mesh = Gear.model(id+"_base")
		pistol.scale = Vector3.ONE*(1.22 if silver_finish else 1.0)
	if is_instance_valid(rifle):rifle.set_variant(ak_selected)

func long_model() -> Node3D:
	if heavy_selected==1:return launcher
	if heavy_selected==2:return machine_gun
	return rifle

func support_point() -> Vector3:
	if heavy_selected==1:return Vector3(-0.02,-0.085,0.001)
	if heavy_selected==2:return Vector3(-0.018,-0.041,-0.096)
	return Vector3(-0.02,-0.042,-0.116)

func set_reload(amount: float) -> void:
	magazine.position = Vector3(-amount * 0.008, -0.081 - amount * 0.088, 0.016 + amount * 0.04)
	magazine.rotation.x = amount * 0.25
	if is_instance_valid(rifle):rifle.set_reload(amount)
	if is_instance_valid(machine_gun):machine_gun.set_reload(amount)

func build_hand() -> void:
	var oval := SphereMesh.new()
	oval.radius = 0.5
	oval.height = 1.0
	oval.radial_segments = 16
	oval.rings = 9
	var palm := part(oval, skin, Vector3(0.010, -0.009, 0.008), Vector3(0.059, 0.082, 0.079))
	palm.rotation.x = 0.13
	var folded_fingers := part(oval, skin, Vector3(-0.022, -0.010, -0.003), Vector3(0.056, 0.080, 0.062))
	folded_fingers.rotation.x = -0.32
	capsule_between(GRIP_WRIST, Vector3(0.010, -0.010, 0.019), 0.021, skin)
	for finger in 4:
		var y := 0.023 - finger * 0.019
		var depth := -0.034 + finger * 0.003
		var thickness := 0.0105 - finger * 0.00085
		var base := Vector3(0.024, y, depth + 0.013)
		var knuckle := Vector3(0.007, y + 0.001, depth)
		var fold := Vector3(-0.024, y - 0.001, depth + 0.005)
		var curl := Vector3(-0.035, y - 0.003, depth + 0.024)
		var tip := Vector3(-0.019, y - 0.001, depth + 0.035)
		capsule_between(base, knuckle, thickness, skin)
		capsule_between(knuckle, fold, thickness * 0.91, skin)
		capsule_between(fold, curl, thickness * 0.89, skin)
		capsule_between(curl, tip, thickness * 0.81, skin)
	capsule_between(Vector3(0.005, 0.020, 0.032), Vector3(-0.014, 0.038, 0.007), 0.012, skin)
	capsule_between(Vector3(-0.014, 0.038, 0.007), Vector3(-0.025, 0.027, -0.016), 0.0105, skin)

func build_view_arm(camera: Camera3D) -> void:
	var sleeve := CylinderMesh.new()
	sleeve.top_radius = 0.030
	sleeve.bottom_radius = 0.051
	sleeve.height = 1.0
	sleeve.radial_segments = 14
	sleeve_view = part(sleeve, material("#646b75", 0.0, 0.92), Vector3.ZERO, Vector3.ONE)
	sleeve_view.reparent(camera, false)
	var cuff := CylinderMesh.new()
	cuff.top_radius = 0.0305
	cuff.bottom_radius = 0.032
	cuff.height = 0.023
	cuff.radial_segments = 14
	cuff_view = part(cuff, material("#444c56", 0.0, 0.85), Vector3.ZERO, scale)
	cuff_view.reparent(camera, false)
	update_view_arm()

func update_view_arm() -> void:
	if sleeve_view == null:
		return
	sleeve_view.visible = visible
	cuff_view.visible = visible
	if not visible:
		return
	var wrist := transform * (GRIP_WRIST*Vector3(-1,1,1) if hand_only else GRIP_WRIST)
	var elbow := Vector3(lerpf(0.325 * view_side, wrist.x, 0.30), -0.375, -0.23 + (wrist.z + 0.45) * 0.39)
	var run := wrist - elbow
	if run.length_squared() <= 0.001:
		return
	var sleeve_rotation := Quaternion(Vector3.UP, run.normalized())
	sleeve_view.position = (elbow + wrist) * 0.5
	sleeve_view.quaternion = sleeve_rotation
	sleeve_view.scale = Vector3(scale.x, run.length(), scale.z)
	cuff_view.position = wrist - run.normalized() * 0.009
	cuff_view.quaternion = sleeve_rotation

func capsule_between(from: Vector3, to: Vector3, radius: float, finish: Material) -> void:
	var segment := CapsuleMesh.new()
	segment.radius = radius
	segment.height = from.distance_to(to) + 2.0 * radius
	segment.radial_segments = 10
	segment.rings = 4
	var instance := part(segment, finish, (from + to) * 0.5, Vector3.ONE)
	instance.quaternion = Quaternion(Vector3.UP, (to - from).normalized())

func material(color: String, metallic: float, roughness: float) -> StandardMaterial3D:
	var finish := StandardMaterial3D.new()
	finish.albedo_color = Color(color)
	finish.metallic = metallic
	finish.roughness = roughness
	finish.cull_mode = BaseMaterial3D.CULL_DISABLED
	return finish

func part(mesh: Mesh, finish: Material, at: Vector3, dimensions: Vector3, parent: Node3D = null) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = finish
	instance.position = at
	instance.scale = dimensions
	(parent if parent != null else self).add_child(instance)
	return instance
