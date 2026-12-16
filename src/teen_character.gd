extends Node3D

const SIZE := 1.73
const PELVIS := 0.88
const Fabric = preload("res://character_fabric.gdshader")
const Ragdoll = preload("res://character_ragdoll.gd")
const ImpactEffects = preload("res://impact_effects.gd")
const MAX_WOUNDS := 8

static var crowd_meshes: Dictionary = {}
static var shared_surfaces: Dictionary = {}
var reused_surfaces: Dictionary = {}
var appearance: Dictionary = {}
var geometry: Dictionary = {}
var skeleton := Skeleton3D.new()
var skin: Skin
var bones: Dictionary = {}
var rest: Dictionary = {}
var materials: Dictionary = {}
var phase := 0.0
var blend := 1.0
var open_right_hand: Array[MeshInstance3D] = []
var wounds: Array[Dictionary] = []
var wound_effects: ImpactEffects
var hair_meshes:Array[MeshInstance3D]=[]
var haircut_prop:Node3D

func set_gym_outfit(enabled:bool) -> void:
	var skin_color:Color=materials.skin.albedo_color
	for pair in [["shell",1],["trim",1],["denim",2],["denim_seam",2],["shirt",3]]:
		var mat:ShaderMaterial=materials.get(pair[0]) as ShaderMaterial
		if mat==null:continue
		mat.set_shader_parameter("gym_outfit",enabled)
		mat.set_shader_parameter("gym_piece",pair[1])
		mat.set_shader_parameter("gym_skin",skin_color)

func _ready() -> void:
	set_physics_process(false)
	add_child(skeleton)
	bone("hips", "", Vector3(0, PELVIS, 0))
	bone("spine", "hips", Vector3(0, 0.21, 0))
	bone("neck", "spine", Vector3(0, 0.36, 0))
	for side: int in [-1, 1]:
		var key := side_key(side)
		bone("thigh" + key, "hips", Vector3(side * 0.090, -0.01, 0))
		bone("shin" + key, "thigh" + key, Vector3(0, -0.405, 0.006))
		bone("foot" + key, "shin" + key, Vector3(0, -0.375, 0))
		bone("upper_arm" + key, "spine", Vector3(side * 0.193, 0.291, 0.003))
		bone("forearm" + key, "upper_arm" + key, Vector3(side * 0.026, -0.265, 0))
		bone("hand" + key, "forearm" + key, Vector3(side * 0.009, -0.226, -0.004))
	skeleton.reset_bone_poses()
	skin = skeleton.create_skin_from_rest_transforms()
	if appearance.is_empty():
		materials["skin"] = paint("#d6a890", 0.87)
		materials["skin_shade"] = paint("#b98070", 0.87)
		materials["hair"] = fabric("#382d26", 3)
		materials["denim"] = fabric("#202c40", 1)
		materials["denim_seam"] = fabric("#344055", 1)
		materials["shell"] = fabric("#727981", 2)
		materials["trim"] = fabric("#494f57", 2)
		materials["shirt"] = fabric("#eeeae2", 1)
	materials["sole"] = paint("#b4b4ae", 0.95)
	materials["shoe"] = fabric("#414750", 2)
	materials["eyes"] = paint("#dfdcd0", 0.66)
	materials["iris"] = paint("#384d4b", 0.65)
	if appearance.is_empty():
		build_model()
	else:
		apply_appearance()
		var key := Vector3i(appearance.haircut, appearance.accessory, appearance.outfit)
		if not crowd_meshes.has(key):
			build_model()
			var meshes := reused_surfaces
			for name in geometry:
				var surface: SurfaceTool = geometry[name]
				surface.index()
				surface.generate_normals()
				meshes[name] = surface.commit()
				shared_surfaces[surface_key(name)] = meshes[name]
			crowd_meshes[key] = meshes
			geometry.clear()
		for name in crowd_meshes[key]:
			add_skinned(crowd_meshes[key][name], name)
	animate(0.0, false, false, false, false, 0.0, 1.0)

func build_model() -> void:
	build_body()
	build_head()
	for side: int in [-1, 1]:
		build_limbs(side)
	if not appearance.is_empty():
		build_accessory(appearance.accessory)

func apply_appearance() -> void:
	materials["skin"] = paint(appearance.skin, 0.87)
	materials["skin_shade"] = paint(appearance.skin_shade, 0.88)
	materials["hair"] = fabric(appearance.hair, 3)
	materials["shell"] = fabric(appearance.jacket, 2)
	materials["trim"] = fabric(appearance.trim, 2)
	materials["shirt"] = fabric(appearance.shirt, 1)
	materials["denim"] = fabric(appearance.trousers, 1)
	materials["denim_seam"] = fabric(appearance.trousers, 1)
	materials["accessory"] = fabric(appearance.trim, 2)

func build_accessory(style: int) -> void:
	match style:
		1:
			feature(Vector3(0, 1.166, 0.136), Vector3(0.26, 0.36, 0.17), "accessory", "spine", 12)
			feature(Vector3(0, 1.08, 0.212), Vector3(0.16, 0.13, 0.045), "shell", "spine")
			for side: int in [-1, 1]:
				feature(Vector3(side * 0.124, 1.26, -0.076), Vector3(0.035, 0.241, 0.028), "accessory", "spine")
		2:
			feature(Vector3(0, 1.650, 0.010), Vector3(0.196, 0.155, 0.211), "accessory", "neck", 14)
			feature(Vector3(0, 1.632, -0.085), Vector3(0.156, 0.016, 0.151), "accessory", "neck")
		3:
			for side: int in [-1, 1]:
				feature(Vector3(side * 0.039, 1.579, -0.088), Vector3(0.056, 0.030, 0.015), "accessory", "neck")
			feature(Vector3(0, 1.58, -0.094), Vector3(0.036, 0.007, 0.009), "accessory", "neck")

func side_key(side: int) -> String:
	return "_l" if side < 0 else "_r"

func bone(label: String, parent: String, origin: Vector3) -> void:
	var index := skeleton.add_bone(label)
	bones[label] = index
	rest[label] = origin
	if not parent.is_empty():
		skeleton.set_bone_parent(index, bones[parent])
	skeleton.set_bone_rest(index, Transform3D(Basis.IDENTITY, origin))

func paint(color: String, rough: float) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = Color(color)
	result.roughness = rough
	result.metallic_specular = 0.22
	return result

func fabric(color: String, kind: int) -> ShaderMaterial:
	var result := ShaderMaterial.new()
	result.shader = Fabric
	result.set_shader_parameter("color", Color(color))
	result.set_shader_parameter("weave", kind)
	return result

# Each profile row describes an elliptical ring in the bind pose and the two bones influencing it.
func ring(y: float, x: float, z: float, width: float, depth: float, main: String, next := "", mix := 0.0) -> Array:
	return [y, x, z, width, depth, bones[main], bones[main] if next.is_empty() else bones[next], mix]

# Skinned geometry is independent of each person's material colors.
# Only rebuild the surfaces actually changed by this combination of styles.
func surface_key(part: String) -> String:
	match part:
		"hair": return "hair/%d" % appearance.haircut
		"accessory": return "accessory/%d" % appearance.accessory
		"shell": return "shell/%d/%d" % [appearance.outfit,int(appearance.accessory == 1)]
		"trim", "skin", "shirt": return "%s/%d" % [part,appearance.outfit]
	return part

func loft(profile: Array, material_name: String, segments := 16, begin := 0.0, arc := TAU) -> MeshInstance3D:
	if reused_surfaces.has(material_name):
		return null
	var surface: SurfaceTool = geometry.get(material_name)
	if surface == null and not appearance.is_empty():
		var key := surface_key(material_name)
		if shared_surfaces.has(key):
			reused_surfaces[material_name] = shared_surfaces[key]
			return null
	if surface == null:
		surface = SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		if not appearance.is_empty():
			geometry[material_name] = surface
	if not appearance.is_empty():
		segments = maxi(3, roundi(segments * 0.62))
	for row in range(profile.size() - 1):
		for column in segments:
			loft_point(surface, profile[row], column, segments, begin, arc)
			loft_point(surface, profile[row], column + 1, segments, begin, arc)
			loft_point(surface, profile[row + 1], column + 1, segments, begin, arc)
			loft_point(surface, profile[row], column, segments, begin, arc)
			loft_point(surface, profile[row + 1], column + 1, segments, begin, arc)
			loft_point(surface, profile[row + 1], column, segments, begin, arc)
	if appearance.is_empty():
		surface.index()
		surface.generate_normals()
		return add_skinned(surface.commit(), material_name)
	return null

func loft_point(surface: SurfaceTool, data: Array, column: int, segments: int, begin: float, arc: float) -> void:
	var fraction := float(column) / segments
	var angle := begin + arc * fmod(fraction, 1.0) if is_equal_approx(arc, TAU) else begin + arc * fraction
	surface.set_bones(PackedInt32Array([data[5], data[6], 0, 0]))
	surface.set_weights(PackedFloat32Array([1.0 - data[7], data[7], 0.0, 0.0]))
	surface.set_uv(Vector2(fraction, data[0]))
	surface.add_vertex(Vector3(data[1] + cos(angle) * data[3], data[0], data[2] + sin(angle) * data[4]))

func add_skinned(mesh: Mesh, material_name: String, position_offset := Vector3.ZERO) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = materials[material_name]
	add_child(instance)
	instance.position = position_offset
	instance.skeleton = instance.get_path_to(skeleton)
	instance.skin = skin
	# Tiny facial features and seams are subpixel on distant pedestrians.
	if not appearance.is_empty() and material_name in ["eyes","iris","skin_shade","denim_seam"]:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		instance.visibility_range_end = 26.0
		instance.visibility_range_end_margin = 2.0
	if material_name=="hair":hair_meshes.append(instance)
	instance.custom_aabb = AABB(Vector3(-0.85, -0.36, -0.85) - position_offset, Vector3(1.7, 2.5, 1.7))
	return instance

func set_haircut(index:int) -> void:
	if is_instance_valid(haircut_prop):haircut_prop.queue_free()
	for mesh in hair_meshes:
		if is_instance_valid(mesh):mesh.visible=index==0
	if index==0:return
	var mount:=BoneAttachment3D.new()
	mount.bone_name="neck"
	skeleton.add_child(mount)
	haircut_prop=mount
	var cap:=MeshInstance3D.new()
	var sphere:=SphereMesh.new()
	sphere.radius=0.5
	sphere.height=1.0
	sphere.radial_segments=16
	sphere.rings=8
	cap.mesh=sphere
	cap.material_override=materials.hair
	cap.position=Vector3(0,0.228,0.012)
	cap.scale=Vector3(0.18,0.10 if index==1 else 0.16,0.18)
	mount.add_child(cap)
	if index==2:
		var fringe:=MeshInstance3D.new()
		fringe.mesh=sphere
		fringe.material_override=materials.hair
		fringe.position=Vector3(-0.027,0.245,-0.062)
		fringe.scale=Vector3(0.12,0.06,0.08)
		mount.add_child(fringe)
	elif index==3:
		cap.scale=Vector3(0.18,0.045,0.18)

func feature(center: Vector3, size: Vector3, material_name: String, joint: String, segments := 10) -> MeshInstance3D:
	var profile: Array = []
	for row in range(7):
		var angle := lerpf(-PI * 0.499, PI * 0.499, row / 6.0)
		var breadth := cos(angle)
		profile.append(ring(center.y + size.y * 0.5 * sin(angle), center.x, center.z,
			size.x * 0.5 * breadth, size.z * 0.5 * breadth, joint))
	return loft(profile, material_name, segments)

func build_body() -> void:
	loft([
		ring(0.805, 0, 0.006, 0.122, 0.080, "hips"),
		ring(0.846, 0, 0.002, 0.169, 0.105, "hips"),
		ring(0.927, 0, 0.002, 0.164, 0.100, "hips"),
		ring(0.982, 0, 0.004, 0.146, 0.092, "hips", "spine", 0.16)
	], "denim")
	var shirt := [
		ring(0.931, 0, 0.004, 0.127, 0.081, "hips"),
		ring(1.035, 0, 0.002, 0.149, 0.101, "hips", "spine", 0.39),
		ring(1.154, 0, 0.0, 0.156, 0.104, "spine"),
		ring(1.273, 0, 0.004, 0.176, 0.101, "spine"),
		ring(1.378, 0, 0.008, 0.162, 0.084, "spine"),
		ring(1.443, 0, 0.005, 0.064, 0.054, "spine")
	]
	loft(shirt, "shirt", 22)
	var jacket := [
		ring(0.936, 0, 0.005, 0.158, 0.108, "hips"),
		ring(0.983, 0, 0.009, 0.174, 0.116, "hips", "spine", 0.20),
		ring(1.076, 0, 0.008, 0.166, 0.111, "hips", "spine", 0.64),
		ring(1.190, 0, 0.008, 0.181, 0.116, "spine"),
		ring(1.325, 0, 0.009, 0.204, 0.113, "spine"),
		ring(1.384, 0, 0.008, 0.191, 0.095, "spine"),
		ring(1.428, 0, 0.009, 0.094, 0.064, "spine"),
		ring(1.474, 0, 0.010, 0.066, 0.060, "spine")
	]
	var opening := 0.22 if appearance.get("outfit", 0) == 1 else 0.63
	var start := -PI * 0.5 + opening
	var end := start + TAU - opening * 2.0
	if appearance.get("outfit", 0) != 2:
		loft(jacket, "shell", 24, start, end - start)
	if appearance.get("outfit", 0) != 2:
		var zipper: Array = jacket.duplicate(true)
		for row in zipper:
			row[3] += 0.0015
			row[4] += 0.0025
		loft(zipper, "trim", 2, start, 0.043)
		loft(zipper, "trim", 2, end - 0.043, 0.043)
		loft(zipper.slice(0, 2), "trim", 24, start, end - start)
		var pocket := [
			ring(1.078, 0, 0.008, 0.170, 0.115, "hips", "spine", 0.66),
			ring(1.092, 0, 0.008, 0.172, 0.116, "hips", "spine", 0.70)
		]
		loft(pocket, "trim", 6, start + 0.24, 0.39)
		loft(pocket, "trim", 6, end - 0.63, 0.39)
	loft([
		ring(1.397, 0, 0.003, 0.054, 0.048, "spine"),
		ring(1.450, 0, -0.001, 0.049, 0.047, "neck"),
		ring(1.500, 0, -0.005, 0.052, 0.052, "neck")
	], "skin")
	if appearance.get("outfit", 0) != 2:
		feature(Vector3(0, 1.379, 0.077), Vector3(0.172, 0.105, 0.092), "shell", "spine", 16)

func build_head() -> void:
	loft([
		ring(1.463, 0, -0.021, 0.039, 0.037, "neck"),
		ring(1.478, 0, -0.011, 0.061, 0.062, "neck"),
		ring(1.514, 0, -0.008, 0.076, 0.077, "neck"),
		ring(1.560, 0, -0.004, 0.086, 0.083, "neck"),
		ring(1.609, 0, 0.003, 0.089, 0.087, "neck"),
		ring(1.654, 0, 0.008, 0.081, 0.080, "neck"),
		ring(1.690, 0, 0.009, 0.060, 0.061, "neck"),
		ring(1.713, 0, 0.009, 0.007, 0.010, "neck")
	], "skin", 24)
	loft([
		ring(1.612, 0, 0.006, 0.090, 0.092, "neck"),
		ring(1.644, 0, 0.008, 0.089, 0.091, "neck"),
		ring(1.686, 0, 0.011, 0.076, 0.079, "neck"),
		ring(1.716, 0, 0.015, 0.052, 0.052, "neck"),
		ring(SIZE, 0.009, 0.013, 0.004, 0.005, "neck")
	], "hair", 24)
	loft([
		ring(1.537, 0, 0.006, 0.082, 0.080, "neck"),
		ring(1.569, 0, 0.006, 0.088, 0.084, "neck"),
		ring(1.624, 0, 0.006, 0.091, 0.093, "neck")
	], "hair", 19, -0.51, PI + 1.02)
	var haircut: int = appearance.get("haircut", 0)
	if haircut == 1:
		feature(Vector3(-0.036, 1.624, -0.071), Vector3(0.113, 0.044, 0.060), "hair", "neck", 14)
	elif haircut == 2:
		feature(Vector3(0, 1.525, 0.055), Vector3(0.176, 0.174, 0.123), "hair", "neck", 14)
	for side: int in [-1, 1]:
		feature(Vector3(side * 0.086, 1.561, 0.001), Vector3(0.031, 0.053, 0.033), "skin", "neck")
		feature(Vector3(side * 0.035, 1.579, -0.079), Vector3(0.032, 0.013, 0.019), "eyes", "neck")
		feature(Vector3(side * 0.033, 1.58, -0.088), Vector3(0.012, 0.012, 0.005), "iris", "neck")
		feature(Vector3(side * 0.035, 1.597, -0.080), Vector3(0.029, 0.006, 0.009), "hair", "neck")
	feature(Vector3(0, 1.558, -0.087), Vector3(0.027, 0.045, 0.035), "skin", "neck")
	feature(Vector3(0, 1.536, -0.087), Vector3(0.034, 0.008, 0.016), "skin_shade", "neck")

func build_limbs(side: int) -> void:
	var key := side_key(side)
	var thigh := "thigh" + key
	var shin := "shin" + key
	var foot := "foot" + key
	var x := side * 0.090
	var jeans := [
		ring(0.078, x, 0.006, 0.058, 0.053, shin, foot, 0.33),
		ring(0.121, x, 0.006, 0.061, 0.059, shin),
		ring(0.237, x, 0.008, 0.057, 0.058, shin),
		ring(0.342, x, 0.010, 0.069, 0.071, shin),
		ring(0.407, x, 0.006, 0.070, 0.075, shin, thigh, 0.14),
		ring(0.467, x, 0.005, 0.073, 0.077, shin, thigh, 0.51),
		ring(0.525, x, 0.0, 0.077, 0.081, thigh, shin, 0.17),
		ring(0.690, x, 0.003, 0.086, 0.099, thigh),
		ring(0.820, x, 0.004, 0.089, 0.102, thigh, "hips", 0.23),
		ring(0.912, x * 0.90, 0.002, 0.077, 0.092, "hips", thigh, 0.24)
	]
	loft(jeans, "denim")
	var seam: Array = jeans.slice(1, 9).duplicate(true)
	for row in seam:
		row[3] += 0.002
		row[4] += 0.002
	loft(seam, "denim_seam", 2, (0.0 if side > 0 else PI) - 0.024, 0.048)
	loft([
		ring(0.008, x, -0.046, 0.002, 0.003, foot),
		ring(0.009, x, -0.046, 0.049, 0.105, foot),
		ring(0.019, x, -0.051, 0.058, 0.115, foot),
		ring(0.039, x, -0.051, 0.056, 0.113, foot)
	], "sole")
	loft([
		ring(0.036, x, -0.050, 0.055, 0.110, foot),
		ring(0.059, x, -0.053, 0.053, 0.105, foot),
		ring(0.083, x, -0.026, 0.051, 0.076, foot),
		ring(0.117, x, 0.004, 0.052, 0.049, foot, shin, 0.15)
	], "shoe")
	for line in 3:
		feature(Vector3(x, 0.087 + line * 0.005, -0.061 + line * 0.014), Vector3(0.055, 0.007, 0.006), "sole", foot)
	var upper := "upper_arm" + key
	var forearm := "forearm" + key
	var hand := "hand" + key
	var arm := [
		ring(0.881, side * 0.228, -0.003, 0.042, 0.045, forearm, hand, 0.18),
		ring(0.926, side * 0.227, 0.000, 0.051, 0.049, forearm),
		ring(1.015, side * 0.222, 0.003, 0.055, 0.054, forearm),
		ring(1.082, side * 0.220, 0.005, 0.060, 0.058, forearm, upper, 0.31),
		ring(1.130, side * 0.216, 0.005, 0.061, 0.059, upper, forearm, 0.28),
		ring(1.233, side * 0.210, 0.006, 0.062, 0.064, upper),
		ring(1.334, side * 0.195, 0.007, 0.069, 0.074, upper, "spine", 0.21),
		ring(1.387, side * 0.183, 0.009, 0.040, 0.050, upper, "spine", 0.34)
	]
	if appearance.get("outfit", 0) == 2:
		loft(arm.slice(0, 6), "skin")
		loft(arm.slice(5), "shirt")
	else:
		loft(arm, "shell")
		var cuff: Array = arm.slice(0, 2).duplicate(true)
		for row in cuff:
			row[3] += 0.002
			row[4] += 0.002
		loft(cuff, "trim")
	var palm := feature(Vector3(side * 0.228, 0.837, -0.004), Vector3(0.075, 0.125, 0.065), "skin", hand)
	var thumb := feature(Vector3(side * 0.204, 0.842, -0.030), Vector3(0.030, 0.065, 0.030), "skin", hand)
	if side > 0:
		open_right_hand.assign([palm, thumb])

func show_open_right_hand(shown: bool) -> void:
	for mesh in open_right_hand:
		if is_instance_valid(mesh):mesh.visible = shown

func animate(speed: float, running: bool, crouched: bool, airborne: bool, flying: bool, vertical: float, delta: float) -> void:
	var moving := smoothstep(0.10, 1.2, speed)
	var cycle_rate := clampf(speed/1.76,0.65,1.88)
	if crouched: cycle_rate = clampf(speed/1.32,0.65,1.5)
	elif running: cycle_rate = clampf(speed/2.95,1.2,2.52)
	if not airborne and not flying:
		phase = fposmod(phase + delta * TAU * cycle_rate * lerpf(0.32, 1.0, moving), TAU)
	blend = 1.0 if delta >= 0.5 else 1.0 - exp(-delta * 15.0)
	var hip_height := 0.0
	var lean := -0.32 if crouched else (-0.19 * moving if running else -0.055 * moving)
	var pitch := 0.0
	if flying:
		hip_height = 0.02
		lean = -0.16
	elif airborne:
		hip_height = -0.065
		lean = -0.18 if vertical > 0.0 else -0.08
		pitch = -lean * 0.45
	else:
		hip_height += (0.012 if crouched else 0.032) * absf(cos(phase)) * moving
		hip_height += sin(phase) * 0.003
	var support_reach := 0.0
	rotate_joint("hips", Vector3(0, sin(phase) * 0.045 * moving if not airborne and not flying else 0.0, 0))
	rotate_joint("spine", Vector3(lean, -sin(phase) * 0.063 * moving if not airborne and not flying else 0.0, 0))
	rotate_joint("neck", Vector3(pitch - lean * 0.32, 0, 0))
	for side: int in [-1, 1]:
		var key := side_key(side)
		var step := phase + (PI if side < 0 else 0.0)
		var swing := sin(step)
		var thigh := (0.15 + swing * (0.78 if running else 0.56)) * moving
		var shin := -maxf(0.0, cos(step - 0.40)) * (1.23 if running else 0.73) * moving - 0.045
		var ankle := -(thigh + shin) * 0.72
		var shoulder := -swing * (0.63 if running else 0.35) * moving
		var elbow := lerpf(0.17, 0.89 if running else 0.32, moving)
		var spread := 0.085
		if crouched:
			thigh = 1.12 + swing * 0.16 * moving
			shin = -2.19 - maxf(0.0, cos(step)) * 0.16 * moving
			ankle = -(thigh + shin)
			shoulder = 0.31 - swing * 0.18 * moving
			elbow = 0.62
		elif flying:
			thigh = 0.20 + side * 0.08
			shin = -0.38
			ankle = 0.17
			shoulder = 0.19
			elbow = 0.29
			spread = 0.34
		elif airborne:
			var rising := smoothstep(-0.8, 2.0, vertical)
			thigh = lerpf(0.21, 0.64, rising) + side * 0.10
			shin = lerpf(-0.49, -1.03, rising)
			ankle = -(thigh + shin) * 0.65
			shoulder = lerpf(0.18, 0.74, rising) - side * 0.13
			elbow = lerpf(0.26, 0.72, rising)
			spread = lerpf(0.31, 0.16, rising)
		support_reach = maxf(support_reach, cos(thigh) * 0.405 + cos(thigh + shin) * 0.375 + 0.087)
		rotate_joint("thigh" + key, Vector3(thigh, 0, side * 0.025))
		rotate_joint("shin" + key, Vector3(shin, 0, 0))
		rotate_joint("foot" + key, Vector3(ankle, 0, 0))
		rotate_joint("upper_arm" + key, Vector3(shoulder, 0, side * spread))
		rotate_joint("forearm" + key, Vector3(elbow, 0, side * 0.025))
		rotate_joint("hand" + key, Vector3(-0.14, 0, 0))

	if not airborne and not flying:
		hip_height += support_reach - (PELVIS - 0.01)
	var pose: Vector3 = rest["hips"]
	pose.y += hip_height
	pose.z += 0.087 if crouched else 0.0
	var pelvis: int = bones["hips"]
	skeleton.set_bone_pose_position(pelvis, skeleton.get_bone_pose_position(pelvis).lerp(pose, blend))

func rotate_joint(label: String, target: Vector3) -> void:
	var id: int = bones[label]
	var rotation := skeleton.get_bone_pose_rotation(id).slerp(Quaternion.from_euler(target), blend)
	skeleton.set_bone_pose_rotation(id, rotation)

func pose_get_up(progress: float) -> void:
	blend = 1.0
	var rise := smoothstep(0.34, 0.95, progress)
	var brace := smoothstep(0.18, 0.52, progress)
	var hips_pose: Vector3 = rest["hips"]
	hips_pose.y -= 0.43 * (1.0 - rise)
	hips_pose.z += 0.12 * (1.0 - rise)
	skeleton.set_bone_pose_position(bones["hips"], hips_pose)
	rotate_joint("hips", Vector3(0.09 * (1.0 - rise), -0.13 * (1.0 - rise), 0))
	rotate_joint("spine", Vector3(-0.62 * (1.0 - rise), 0.10 * (1.0 - rise), -0.18 * (1.0 - brace)))
	rotate_joint("neck", Vector3(0.30 * (1.0 - rise), 0, 0))
	rotate_joint("thigh_l", Vector3(1.15 * (1.0 - rise), 0.05, -0.08 * (1.0 - rise)))
	rotate_joint("shin_l", Vector3(lerpf(-1.92, -0.045, rise), 0, 0))
	rotate_joint("foot_l", Vector3(0.69 * (1.0 - rise), 0, 0))
	rotate_joint("thigh_r", Vector3(lerpf(0.35, 0.0, rise), 0, 0.10 * (1.0 - rise)))
	rotate_joint("shin_r", Vector3(lerpf(-1.94, -0.045, rise), 0, 0))
	rotate_joint("foot_r", Vector3(0.63 * (1.0 - rise), 0, 0))
	rotate_joint("upper_arm_l", Vector3(0.50 * (1.0 - rise), 0, -0.14))
	rotate_joint("forearm_l", Vector3(lerpf(0.41, 0.17, rise), 0, 0))
	rotate_joint("upper_arm_r", Vector3(0.91 * (1.0 - brace), 0, 0.28 * (1.0 - rise) + 0.085))
	rotate_joint("forearm_r", Vector3(lerpf(0.46, 0.17, rise), 0, 0))
	rotate_joint("hand_l", Vector3.ZERO)
	rotate_joint("hand_r", Vector3(-0.29 * (1.0 - rise), 0, 0))

func action_joint(label: String, target: Vector3, amount: float) -> void:
	var id: int = bones[label]
	var pose := skeleton.get_bone_pose_rotation(id)
	skeleton.set_bone_pose_rotation(id, pose.slerp(Quaternion.from_euler(target), amount))

# Two-link arm in skeleton space. The elbow pole stays on its own side
# even when the wrist crosses the centre of the torso.
func place_arm(side: int, wrist: Vector3, hand_basis: Basis, weight := 1.0) -> void:
	if weight <= 0.0:return
	var suffix := side_key(side)
	var arm: int = bones["upper_arm"+suffix]
	var elbow: int = bones["forearm"+suffix]
	var hand: int = bones["hand"+suffix]
	var shoulder := skeleton.get_bone_global_pose(arm).origin
	var upper: Vector3 = rest["forearm"+suffix]
	var lower: Vector3 = rest["hand"+suffix]
	var toward := wrist-shoulder
	if toward.length_squared()<0.000001:return
	var axis := toward.normalized()
	var distance := clampf(toward.length(),absf(upper.length()-lower.length())+0.001,upper.length()+lower.length()-0.001)
	var projection := (upper.length_squared()-lower.length_squared()+distance*distance)/(2.0*distance)
	var pole := Vector3(side*0.68,-1.0,0.22).slide(axis)
	if pole.length_squared()<0.00001:pole=Vector3.BACK.slide(axis)
	var first := axis*projection+pole.normalized()*sqrt(maxf(0,upper.length_squared()-projection*projection))
	var second := axis*distance-first
	var parent := skeleton.get_bone_global_pose(bones.spine).basis.orthonormalized()
	var upper_rot := Quaternion(upper.normalized(),(parent.inverse()*first).normalized())
	var upper_basis := parent*Basis(upper_rot)
	var lower_rot := Quaternion(lower.normalized(),(upper_basis.inverse()*second).normalized())
	var palm_rot := ((upper_basis*Basis(lower_rot)).inverse()*hand_basis).orthonormalized().get_rotation_quaternion()
	blend_rotation(arm,upper_rot,weight)
	blend_rotation(elbow,lower_rot,weight)
	blend_rotation(hand,palm_rot,weight)

func blend_rotation(index: int, rotation: Quaternion, weight: float) -> void:
	if weight<1.0:rotation=skeleton.get_bone_pose_rotation(index).slerp(rotation,weight)
	skeleton.set_bone_pose_rotation(index,rotation.normalized())

func reach_left_hand(target:Vector3, amount:float) -> void:
	# Solve in skeleton space so the supporting hand follows the magazine
	# instead of drifting away as the weapon hand moves.
	if amount<=0.0:return
	var hand:int=bones["hand_l"]
	for iteration in 5:
		for label in ["forearm_l","upper_arm_l"]:
			var joint:int=bones[label]
			var parent:int=skeleton.get_bone_parent(joint)
			var origin:=skeleton.get_bone_global_pose(joint).origin
			var current:=skeleton.get_bone_global_pose(hand).origin-origin
			var desired:=target-origin
			if current.length_squared()<0.00001 or desired.length_squared()<0.00001:continue
			var parent_basis:=skeleton.get_bone_global_pose(parent).basis.orthonormalized()
			var from:Vector3=(parent_basis.inverse()*current).normalized()
			var to:Vector3=(parent_basis.inverse()*desired).normalized()
			var correction:=Quaternion(from,to)
			var old:=skeleton.get_bone_pose_rotation(joint)
			skeleton.set_bone_pose_rotation(joint,old.slerp(correction*old,amount))

func trace_body(from: Vector3, to: Vector3) -> Dictionary:
	var result: Dictionary = {}
	var closest := 1.0
	for index in skeleton.get_bone_count():
		var label := skeleton.get_bone_name(index)
		var key := label.left(-2) if label.ends_with("_l") or label.ends_with("_r") else label
		var profile: Array = Ragdoll.PROXIES[key]
		var center: Vector3 = profile[0]
		var radii: Vector3 = profile[1] * 0.5
		if key == "spine":
			radii = Vector3(0.187, 0.191, 0.113)
		elif key == "neck":
			center = Vector3(0, 0.13, 0.002)
			radii = Vector3(0.093, 0.133, 0.095)
		elif key == "thigh":
			radii *= Vector3(1.19, 1.06, 1.25)
		var pose := skeleton.global_transform * skeleton.get_bone_global_pose(index)
		var local := pose.affine_inverse()
		var start := (local * from - center) / radii
		var end := (local * to - center) / radii
		var travel := end - start
		var length := travel.length_squared()
		if length < 0.00001:
			continue
		var middle := -start.dot(travel) / length
		var depth := 1.0 - (start + travel * middle).length_squared()
		if depth < 0.0:
			continue
		var entry := maxf(0.0, middle - sqrt(depth / length))
		if middle + sqrt(depth / length) < 0.0 or entry >= closest:
			continue
		var offset := start + travel * entry
		var point := center + offset * radii
		closest = entry
		result = {
			"position": from.lerp(to, entry), "bone": label, "bone_point": point,
			"bone_normal": (offset / radii).normalized()
		}
	return result

func critical_hit(contact: Dictionary) -> bool:
	if contact.bone == "neck":
		return (contact.bone_point as Vector3).y > 0.065
	if contact.bone != "spine":
		return false
	var point: Vector3 = contact.bone_point
	return Vector2(point.x - 0.060, point.y - 0.188).length_squared() <= 0.066 * 0.066

func add_wound(contact: Dictionary, blade: bool, effects: ImpactEffects) -> void:
	if not is_instance_valid(effects):
		return
	var normal: Vector3 = contact.bone_normal
	if normal.is_zero_approx():
		normal = Vector3.FORWARD
	var bone_name: String = contact.bone
	var point: Vector3 = contact.bone_point
	var reference := Vector3.RIGHT if absf(normal.y) > 0.88 else Vector3.UP
	var tangent := reference.cross(normal).normalized()
	var basis := Basis(tangent, normal.cross(tangent), normal).rotated(normal, 0.38 if blade else 0.0)
	var anchor := BoneAttachment3D.new()
	anchor.bone_name = bone_name
	skeleton.add_child(anchor)
	var mark := effects.skin_mark(anchor, Transform3D(basis, point + normal * 0.005), blade)
	wounds.append({"contact": {"bone": bone_name, "bone_point": point, "bone_normal": normal}, "blade": blade, "anchor": anchor, "mark": mark,
		"time": 13.0, "until_drop": 0.23})
	if wounds.size() > MAX_WOUNDS:
		var old: Dictionary = wounds.pop_front()
		old.anchor.queue_free()
	wound_effects = effects
	set_physics_process(true)

func copy_wounds_to(other: Node3D) -> void:
	for wound in wounds:
		other.add_wound(wound.contact, wound.blade, wound_effects)
		other.wounds[-1].time = wound.time

func _physics_process(delta: float) -> void:
	if not is_instance_valid(wound_effects):
		set_physics_process(false)
		return
	var flowing := false
	for wound in wounds:
		if wound.time <= 0.0:
			continue
		flowing = true
		wound.time -= delta
		wound.until_drop -= delta
		if wound.until_drop <= 0.0:
			wound.until_drop = randf_range(0.35, 0.59)
			wound_effects.shed_blood(wound.mark.global_position)
	set_physics_process(flowing)

func windshield_pose() -> void:
	vehicle_pose(0.80, 0.0, 0.0)
	action_joint("spine", Vector3(-1.04, 0.0, -0.06), 1.0)
	action_joint("upper_arm_l", Vector3(0.80, 0.2, -0.6), 1.0)
	action_joint("upper_arm_r", Vector3(0.91, 0.2, 0.53), 1.0)


func bench_pose(bar: Node3D, beat: float) -> void:
	bar.position.y = 1.03 + 0.135*sin(beat)
	var center := skeleton.to_local(bar.global_position)
	var hand := Basis(Vector3.RIGHT,PI*0.5)
	for side in [-1,1]:
		place_arm(side,center+Vector3(side*0.275,0,0.053),hand)

func seated_pose() -> void:
	vehicle_pose(1.0,0.0,0.0)
	for side in ["_l","_r"]:
		action_joint("upper_arm"+side,Vector3(0.18,0,0),1.0)
		action_joint("forearm"+side,Vector3(0.94,0,0),1.0)
		action_joint("shin"+side,Vector3(-1.48,0,0),1.0)
		action_joint("foot"+side,Vector3(-0.08,0,0),1.0)

func riding_pose(steer:=0.0,amount:=1.0) -> void:
	vehicle_pose(amount,0,0)
	action_joint("spine",Vector3(-0.25,0,0),amount)
	action_joint("neck",Vector3(0.20,0,0),amount)
	for side in [-1,1]:
		var key:=side_key(side)
		action_joint("thigh"+key,Vector3(1.33,0,side*0.42),amount)
		action_joint("shin"+key,Vector3(-1.89,0,0),amount)
		action_joint("foot"+key,Vector3(0.48,0,0),amount)
		place_arm(side,Vector3(side*0.32,0.77,-0.56-side*steer*0.098),Basis(Vector3.RIGHT,PI*0.5),amount)

func vehicle_pose(seated: float, lean: float, steering: float) -> void:
	animate(0, false, false, false, false, 0, 1.0)
	var pelvis: int = bones["hips"]
	var hips: Vector3 = rest.hips
	hips.y -= seated * (0.47 + (scale.y - 1.0) * 1.08)
	hips.x += lean * 0.075
	skeleton.set_bone_pose_position(pelvis, hips)
	action_joint("spine", Vector3(0.04 - absf(lean) * 0.64, lean * 0.12, lean * 0.34), maxf(seated, absf(lean)))
	action_joint("neck", Vector3(0.06 + absf(lean) * 0.19, 0, -lean * 0.13), maxf(seated, absf(lean)))
	for side in [-1, 1]:
		var key := side_key(side)
		action_joint("thigh" + key, Vector3(1.56 + lean * side * 0.26, 0, side * 0.085), seated)
		action_joint("shin" + key, Vector3(-0.25 + lean * side * 0.14, 0, 0), seated)
		action_joint("foot" + key, Vector3(-1.10, 0, 0), seated)
		action_joint("upper_arm" + key, Vector3(1.16 + steering * side * 0.24, -side * 0.12, -side * 0.09), seated)
		action_joint("forearm" + key, Vector3(0.52 - steering * side * 0.19, 0, 0), seated)
		action_joint("hand" + key, Vector3(-0.23, 0.10 * steering, 0), seated)
