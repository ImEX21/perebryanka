extends RefCounted

const Character = preload("res://teen_character.gd")
const Ragdoll = preload("res://character_ragdoll.gd")
const DURATION := 1.45

var start_pose: Array[Transform3D] = []

func capture(avatar: Character, ragdoll: Ragdoll) -> void:
	start_pose.clear()
	var inverse := avatar.skeleton.global_transform.affine_inverse()
	for index in ragdoll.bodies.size():
		var pose := inverse * ragdoll.bone_world_pose(index)
		pose.basis = pose.basis.orthonormalized()
		start_pose.append(pose)

func apply(avatar: Character, age: float, stay_low := false) -> void:
	var skeleton := avatar.skeleton
	skeleton.clear_bones_global_pose_override()
	if stay_low:
		avatar.animate(0.0, false, true, false, false, 0.0, 1.0)
	else:
		avatar.pose_get_up(age / DURATION)
	skeleton.force_update_all_bone_transforms()
	var blend := smoothstep(0.0, 0.94 if stay_low else 0.57, age)
	if blend >= 1.0:
		return
	var goals: Array[Transform3D] = []
	for index in start_pose.size():
		goals.append(skeleton.get_bone_global_pose(index))
	for index in goals.size():
		var pose := start_pose[index].interpolate_with(goals[index], blend)
		skeleton.set_bone_global_pose_override(index, pose, 1.0, true)

func finish(avatar: Character) -> void:
	start_pose.clear()
	avatar.skeleton.clear_bones_global_pose_override()

static func find_spot(space: PhysicsDirectSpaceState3D, hip: Vector3, shape: CapsuleShape3D,
		ignore: RID, reach: float) -> Dictionary:
	var excluded: Array[RID] = [ignore]
	var clearance := PhysicsShapeQueryParameters3D.new()
	clearance.shape = shape
	clearance.exclude = excluded
	clearance.collision_mask = 3 | 8 | 16
	for radius: float in [0.0, 0.32, 0.61, 0.93, 1.28, 1.70, 2.15, 2.65]:
		if radius > reach:
			break
		var count := 1 if radius == 0.0 else 12
		for index in count:
			var offset := Vector2.from_angle(TAU * index / count) * radius
			var horizontal := Vector3(offset.x, 0.0, offset.y)
			var query := PhysicsRayQueryParameters3D.create(hip + horizontal + Vector3.UP * 0.57,
				hip + horizontal - Vector3.UP * 1.45, 1, excluded)
			var floor := space.intersect_ray(query)
			if floor.is_empty() or floor.normal.y < 0.62 or absf(floor.position.y - hip.y) > 0.92:
				continue
			var point: Vector3 = floor.position + Vector3.UP * 0.027
			clearance.transform = Transform3D(Basis.IDENTITY, point + Vector3.UP * (shape.height * 0.5 + 0.022))
			if not space.intersect_shape(clearance, 1).is_empty():
				continue
			if radius > 0.0:
				var height := maxf(hip.y + 0.22, point.y + 0.26)
				var first := Vector3(hip.x, height, hip.z)
				var last := Vector3(point.x, height, point.z)
				var corridor := PhysicsRayQueryParameters3D.create(first, last, 1, excluded)
				corridor.hit_from_inside = true
				if not space.intersect_ray(corridor).is_empty():
					continue
			return {"position": point}
	return {}