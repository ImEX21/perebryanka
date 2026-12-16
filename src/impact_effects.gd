extends Node3D

const MAX_STAINS := 96
const MAX_POOLS := 20
const MAX_DRIP_EMITTERS := 20
var stains: Array[MeshInstance3D] = []
var pools: Array[MeshInstance3D] = []
var decal_material: StandardMaterial3D
var pool_material: StandardMaterial3D
var skin_material: StandardMaterial3D
var particle_mesh: SphereMesh
var rng := RandomNumberGenerator.new()
var active_drips := 0

func _ready() -> void:
	rng.randomize()
	decal_material = blood_material(false)
	pool_material = blood_material(true)
	skin_material = decal_material.duplicate() as StandardMaterial3D
	skin_material.albedo_color = Color(0.40, 0.035, 0.041, 0.97)
	skin_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	particle_mesh = SphereMesh.new()
	particle_mesh.radius = 0.016
	particle_mesh.height = 0.032
	particle_mesh.radial_segments = 5
	particle_mesh.rings = 3
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("#821f24")
	paint.roughness = 0.74
	particle_mesh.material = paint

func blood_material(is_pool: bool) -> StandardMaterial3D:
	var texture := Image.create_empty(96, 96, false, Image.FORMAT_RGBA8)
	var droplets := [Vector3(-0.73, 0.28, 0.085), Vector3(0.77, 0.23, 0.058),
		Vector3(-0.22, -0.77, 0.049), Vector3(0.36, 0.65, 0.067)]
	for y in texture.get_height():
		for x in texture.get_width():
			var p := (Vector2(x, y) + Vector2(0.5, 0.5)) / 48.0 - Vector2.ONE
			var angle := atan2(p.y, p.x)
			var contour := 0.65 + 0.062 * sin(angle * 5.0) + 0.036 * sin(angle * 13.0 + 0.7)
			if is_pool:
				contour = 0.72 + 0.089 * sin(angle * 3.0 + 0.8) + 0.042 * sin(angle * 7.0 - 1.3)
			var radius := Vector2(p.x, p.y * 1.17).length()
			var alpha := 1.0 - smoothstep(contour - 0.08, contour, radius)
			if not is_pool:
				for spot in droplets:
					var distance := p.distance_to(Vector2(spot.x, spot.y))
					alpha = maxf(alpha, 1.0 - smoothstep(spot.z * 0.55, spot.z, distance))
			var mottling := 0.83 + sin(p.x * 31.0 + p.y * 15.0) * 0.07 + sin(p.y * 51.0) * 0.05
			if is_pool:
				mottling = 0.67 + 0.21 * smoothstep(0.15, contour, radius) + 0.05 * sin(p.x * 16.0 - p.y * 12.0)
			texture.set_pixel(x, y, Color(mottling, mottling, mottling, alpha))
	texture.generate_mipmaps()
	var finish := StandardMaterial3D.new()
	finish.albedo_texture = ImageTexture.create_from_image(texture)
	finish.albedo_color = Color(0.30, 0.037, 0.032, 0.94) if is_pool else Color(0.33, 0.042, 0.038, 0.84)
	finish.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	finish.roughness = 0.43 if is_pool else 0.77
	return finish

func hit(at: Vector3, away: Vector3, exclude: Array[RID], feet: Vector3) -> void:
	spray(at, away, 17)
	var space := get_world_3d().direct_space_state
	var offset := Vector3(rng.randf_range(-0.105, 0.105), 0.0, rng.randf_range(-0.105, 0.105))
	var impact_point := at + offset
	var floor := PhysicsRayQueryParameters3D.create(impact_point + Vector3.UP * 0.10, impact_point - Vector3.UP * 5.0, 1, exclude)
	var surface := space.intersect_ray(floor)
	if surface.is_empty() or surface.normal.y < 0.56:
		floor.from = feet + Vector3.UP * 0.6
		floor.to = feet - Vector3.UP * 3.8
		surface = space.intersect_ray(floor)
	if not surface.is_empty() and surface.normal.y > 0.56:
		stain(surface.position, surface.normal, rng.randf_range(0.22, 0.44))

func blood_drop(feet: Vector3, exclude: RID) -> void:
	var offset := Vector3(rng.randf_range(-0.09, 0.09), 0.0, rng.randf_range(-0.09, 0.09))
	var point := feet + offset
	var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.39, point - Vector3.UP * 0.58, 1, [exclude])
	var ground := get_world_3d().direct_space_state.intersect_ray(ray)
	if not ground.is_empty() and ground.normal.y > 0.59:
		stain(ground.position, ground.normal, rng.randf_range(0.11, 0.21))

func skin_mark(parent: Node3D, pose: Transform3D, blade: bool) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2(0.071, 0.146) if blade else Vector2(0.092, 0.098)
	var mark := MeshInstance3D.new()
	mark.mesh = quad
	mark.material_override = skin_material
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mark)
	mark.transform = pose
	return mark

func shed_blood(at: Vector3) -> void:
	if active_drips >= MAX_DRIP_EMITTERS:
		return
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.02, at - Vector3.UP * 2.0, 1)
	var floor := get_world_3d().direct_space_state.intersect_ray(ray)
	if not floor.is_empty() and floor.normal.y > 0.59 and rng.randf() < 0.44:
		stain(floor.position, floor.normal, rng.randf_range(0.085, 0.15))
	spray(at, Vector3.DOWN, 3, true)

func body_impact(at: Vector3, normal: Vector3, speed: float) -> void:
	var strength := clampf((speed - 1.9) / 11.0, 0.0, 1.0)
	var size := lerpf(0.18, 0.57, strength) * rng.randf_range(0.88, 1.13)
	spray(at + normal * 0.043, normal, 5 + roundi(strength * 8.0))
	stain(at, normal, size)

func stain(at: Vector3, normal: Vector3, size: float) -> void:
	var mark := ground_mark(at, normal, Vector2(size, size * rng.randf_range(0.68, 0.98)), decal_material)
	stains.append(mark)
	if stains.size() > MAX_STAINS:
		var oldest: MeshInstance3D = stains.pop_front()
		oldest.queue_free()

func begin_blood_pool(torso: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(torso + Vector3.UP * 0.12, torso - Vector3.UP * 0.80, 1)
	var ground := get_world_3d().direct_space_state.intersect_ray(ray)
	if ground.is_empty() or ground.normal.y < 0.67:
		return false
	var size := rng.randf_range(1.40, 1.72)
	var mark := ground_mark(ground.position, ground.normal, Vector2(size, size * 0.86), pool_material)
	mark.scale = Vector3(0.13, 0.13, 1.0)
	var growth := mark.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	growth.tween_property(mark, "scale", Vector3.ONE, 6.5)
	pools.append(mark)
	if pools.size() > MAX_POOLS:
		var oldest: MeshInstance3D = pools.pop_front()
		oldest.queue_free()
	return true

func ground_mark(at: Vector3, normal: Vector3, size: Vector2, finish: StandardMaterial3D) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = size
	var mark := MeshInstance3D.new()
	mark.mesh = quad
	mark.material_override = finish
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mark)
	var reference := Vector3.FORWARD if absf(normal.y) >= 0.65 else Vector3.UP
	var tangent := normal.cross(reference).normalized()
	var basis := Basis(tangent, normal.cross(tangent), normal).rotated(normal, rng.randf_range(0, TAU))
	var lift := 0.030 if normal.y > 0.65 and absf(at.y) < 0.05 else 0.008
	mark.global_transform = Transform3D(basis, at + normal * lift)
	return mark

func spray(at: Vector3, direction: Vector3, count: int, dripping := false) -> void:
	var spray_node := CPUParticles3D.new()
	spray_node.emitting = false
	spray_node.one_shot = true
	spray_node.explosiveness = 1.0
	spray_node.amount = count
	spray_node.lifetime = 0.58
	spray_node.mesh = particle_mesh
	spray_node.direction = Vector3.DOWN if dripping else (direction.normalized() + Vector3.UP * 0.44).normalized()
	spray_node.spread = 13.0 if dripping else 49.0
	spray_node.initial_velocity_min = 0.08 if dripping else 0.65
	spray_node.initial_velocity_max = 0.30 if dripping else 2.45
	spray_node.scale_amount_min = 0.23 if dripping else 0.38
	spray_node.scale_amount_max = 0.63 if dripping else 1.07
	spray_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(spray_node)
	spray_node.global_position = at
	spray_node.finished.connect(spray_node.queue_free)
	if dripping:
		active_drips += 1
		spray_node.finished.connect(func(): active_drips -= 1)
	spray_node.emitting = true
