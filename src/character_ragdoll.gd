extends Node3D

signal impact(point: Vector3, normal: Vector3, speed: float)

class ImpactPart extends RigidBody3D:
	var previous_velocity := Vector3.ZERO
	var previous_spin := Vector3.ZERO
	var struck_recently := 0.0
	var static_contacts: Dictionary = {}

	func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
		struck_recently = maxf(0.0, struck_recently - state.step)
		var this_frame: Dictionary = {}
		var best_speed := 0.0
		var best_point := Vector3.ZERO
		var best_normal := Vector3.ZERO
		for index in state.get_contact_count():
			if not state.get_contact_collider_object(index) is StaticBody3D:
				continue
			var point := state.get_contact_collider_position(index)
			var toward_body := state.transform.origin - point
			var normal := state.get_contact_local_normal(index).normalized()
			if normal.dot(toward_body) < 0.0:
				normal = -normal
			if normal.is_zero_approx():
				continue
			var rid := state.get_contact_collider(index)
			# One solver manifold is not a sequence of impacts.
			var surface := Vector3i(roundi(normal.x * 2.0), roundi(normal.y * 2.0), roundi(normal.z * 2.0))
			var last: Array = this_frame.get(rid, [])
			if surface not in last:
				last.append(surface)
			this_frame[rid] = last
			if struck_recently > 0.0 or surface in static_contacts.get(rid, []):
				continue
			var incident := previous_velocity + previous_spin.cross(point - state.transform.origin)
			var velocity_at_contact := state.get_contact_collider_velocity_at_position(index)
			var closing := -(incident - velocity_at_contact).dot(normal)
			var impulse_speed := state.get_contact_impulse(index).length() / maxf(mass, 0.01)
			var speed := maxf(closing, impulse_speed)
			if speed > best_speed:
				best_speed = speed
				best_normal = normal
				best_point = point
		static_contacts = this_frame
		previous_velocity = state.linear_velocity
		previous_spin = state.angular_velocity
		if best_speed >= 2.05:
			struck_recently = 0.11
			get_parent().call_deferred("report_impact", best_point, best_normal, best_speed)

# Each proxy is centered relative to its matching joint in the skinned character.
const PROXIES := {
	"hips": [Vector3(0, 0.055, 0), Vector3(0.31, 0.22, 0.19), 3.0],
	"spine": [Vector3(0, 0.14, 0), Vector3(0.34, 0.34, 0.20), 4.0],
	"neck": [Vector3(0, 0.145, 0), Vector3(0.17, 0.25, 0.18), 1.4],
	"thigh": [Vector3(0, -0.195, 0), Vector3(0.139, 0.39, 0.145), 1.25],
	"shin": [Vector3(0, -0.175, 0), Vector3(0.12, 0.35, 0.12), 0.83],
	"foot": [Vector3(0, -0.035, -0.046), Vector3(0.11, 0.12, 0.20), 0.45],
	"upper_arm": [Vector3(0, -0.117, 0), Vector3(0.11, 0.24, 0.11), 0.69],
	"forearm": [Vector3(0, -0.106, 0), Vector3(0.096, 0.21, 0.096), 0.52],
	"hand": [Vector3(0, -0.040, 0), Vector3(0.075, 0.11, 0.069), 0.26]
}

var skeleton: Skeleton3D
var bodies: Array[RigidBody3D] = []
var offsets := PackedVector3Array()
var elapsed := 0.0
var last_sleep_pose := Transform3D.IDENTITY
var pose_sleeping := false
var contact_material := PhysicsMaterial.new()
var recent_impacts: Array[Array] = []

func start(rig: Skeleton3D, velocity: Vector3, track_impacts := false) -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	skeleton = rig
	contact_material.friction = 0.43
	contact_material.bounce = 0.025
	skeleton.force_update_all_bone_transforms()
	var world_scale := skeleton.global_basis.get_scale()
	var transforms: Array[Transform3D] = []
	for index in skeleton.get_bone_count():
		var joint := skeleton.global_transform * skeleton.get_bone_global_pose(index)
		transforms.append(joint)
		var label := skeleton.get_bone_name(index)
		var key := label.left(-2) if label.ends_with("_l") or label.ends_with("_r") else label
		var spec: Array = PROXIES[key]
		var body: RigidBody3D = ImpactPart.new() if track_impacts else RigidBody3D.new()
		if body is ImpactPart:
			body.previous_velocity = velocity
			body.max_contacts_reported = 6
		body.mass = spec[2] * 4.30 * clampf(world_scale.x * world_scale.y * world_scale.z, 0.80, 1.24)
		body.physics_material_override = contact_material
		body.collision_layer = 4
		body.collision_mask = 1 | 2 | 4 | 8 | 16 | 32
		body.continuous_cd = true
		body.angular_damp = 1.35
		body.linear_damp = 0.43
		var collider := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		var size: Vector3 = spec[1]
		shape.size = size * world_scale
		collider.shape = shape
		body.add_child(collider)
		add_child(body)
		var offset: Vector3 = spec[0] * world_scale
		var basis := joint.basis.orthonormalized()
		body.global_transform = Transform3D(basis, joint.origin + basis * offset)
		body.linear_velocity = velocity
		bodies.append(body)
		offsets.append(offset)
	for index in range(1, bodies.size()):
		var parent := skeleton.get_bone_parent(index)
		var link := ConeTwistJoint3D.new()
		link.exclude_nodes_from_collision = true
		var label := skeleton.get_bone_name(index)
		var swing := 34.0 if label in ["spine","neck"] else (62.0 if label.begins_with("thigh") or label.begins_with("upper_arm") else 43.0)
		link.set_param(ConeTwistJoint3D.PARAM_SWING_SPAN, deg_to_rad(swing))
		link.set_param(ConeTwistJoint3D.PARAM_TWIST_SPAN, deg_to_rad(24.0))
		add_child(link)
		link.global_transform = transforms[index].orthonormalized()
		link.node_a = link.get_path_to(bodies[parent])
		link.node_b = link.get_path_to(bodies[index])

func report_impact(point: Vector3, normal: Vector3, speed: float) -> void:
	if is_queued_for_deletion():
		return
	for index in range(recent_impacts.size() - 1, -1, -1):
		var entry := recent_impacts[index]
		if elapsed - entry[0] > 0.13:
			recent_impacts.remove_at(index)
		elif normal.dot(entry[2]) > 0.88 and point.distance_to(entry[1]) < 0.20:
			return
	recent_impacts.append([elapsed, point, normal])
	impact.emit(point, normal, speed)

func follow_skeleton(delta: float) -> void:
	if not is_instance_valid(skeleton):
		return
	elapsed += delta
	# Persistent pose overrides already hold the last frame while physics
	# sleeps. A moving parent or any waking limb requires a fresh pose.
	var still := true
	for body in bodies:
		if not body.sleeping:
			still = false
			break
	if still and pose_sleeping and skeleton.global_transform == last_sleep_pose:
		return
	pose_sleeping = still
	if still:
		last_sleep_pose = skeleton.global_transform
	var inverse := skeleton.global_transform.affine_inverse()
	for index in bodies.size():
		var local := inverse * bone_world_pose(index)
		local.basis = local.basis.orthonormalized()
		skeleton.set_bone_global_pose_override(index, local, 1.0, true)

func bone_world_pose(index: int) -> Transform3D:
	var body := bodies[index]
	return Transform3D(body.global_basis, body.global_position - body.global_basis * offsets[index])

func release() -> void:
	if is_instance_valid(skeleton):
		skeleton.clear_bones_global_pose_override()
	queue_free()

func clear_vehicle_temporarily(vehicle: PhysicsBody3D, seconds := 0.8) -> void:
	for limb in bodies:
		limb.add_collision_exception_with(vehicle)
	get_tree().create_timer(seconds, false, true).timeout.connect(restore_vehicle_collision.bind(vehicle.get_instance_id()))

func restore_vehicle_collision(vehicle_id: int) -> void:
	var vehicle := instance_from_id(vehicle_id) as PhysicsBody3D
	if not is_instance_valid(vehicle):
		return
	for limb in bodies:
		if is_instance_valid(limb):
			limb.remove_collision_exception_with(vehicle)

func center() -> Vector3:
	return bodies[0].global_position

func settled() -> bool:
	return elapsed >= 3.1 and bodies[0].linear_velocity.length() < 0.60 and bodies[1].angular_velocity.length() < 2.2

func nudge(direction: Vector3, effort: float, delta: float) -> void:
	# A bounded shove changes momentum; a heavier body accelerates more slowly.
	var hips := bodies[0]
	var speed_limit := lerpf(0.18, 0.87, effort)
	var forward_speed := hips.linear_velocity.dot(direction)
	var drive := clampf((speed_limit - forward_speed) / 0.31, 0.0, 1.0)
	if drive <= 0.0:
		return
	var impulse := direction * (485.0 * effort * drive * delta)
	hips.apply_central_impulse(impulse * 0.60)
	bodies[1].apply_central_impulse(impulse * 0.40)
