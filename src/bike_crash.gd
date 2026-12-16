extends RigidBody3D

# Only a crashed bike needs a dynamic body. The traffic chassis stays upright so
# picking it up, reseating the rider and steering can reuse the normal controls.
const CENTER := Vector3(0, 0.51, 0)
const EJECT_SPEED := 8.5
const DEBRIS := preload("res://breakable_props.gd").DEBRIS_LAYER
static var shape: ConvexPolygonShape3D
var age := 0.0
var quiet_time := 0.0

static func envelope() -> ConvexPolygonShape3D:
	if not shape:
		shape = ConvexPolygonShape3D.new()
		var points := PackedVector3Array()
		for s in [-1, 1]:
			for z in [-0.76, 0.76]:
				for i in 8:
					var a := i * TAU / 8.0
					var width := 0.012 if i == 4 else 0.092
					points.append(Vector3(width * s, 0.296 + cos(a) * 0.29, z + sin(a) * 0.29) - CENTER)
			points.append(Vector3(0.27 * s, 0.275, 0.06) - CENTER)
			points.append(Vector3(0.25 * s, 0.69, 0.64) - CENTER)
			points.append(Vector3(0.36 * s, 1.10, -0.46) - CENTER)
			points.append(Vector3(0.16 * s, 0.99, -0.69) - CENTER)
		shape.points = points
		shape.margin = 0.012
	return shape

func launch(frame: Transform3D, motion: Vector3, normal: Vector3, contact: Vector3, impulse: float) -> void:
	top_level = true
	continuous_cd = true
	mass = 182.0
	collision_layer = DEBRIS
	collision_mask = 1 | 8 | DEBRIS
	linear_damp = 0.13
	angular_damp = 0.42
	var material := PhysicsMaterial.new()
	material.bounce = 0.16
	material.friction = 0.68
	physics_material_override = material
	var collider := CollisionShape3D.new()
	collider.shape = envelope()
	add_child(collider)
	global_transform = Transform3D(frame.basis, frame * CENTER)
	var kick := normal * impulse
	var lift := clampf(impulse * 0.21, 1.65, 5.9)
	linear_velocity = (motion + kick).limit_length(31.0) + Vector3.UP * lift
	# Off-centre contacts spin the chassis. A shove at axle height also
	# knocks it over, even on a square hit through the middle.
	var lever := (contact - global_position).limit_length(1.05)
	var axis := lever.cross(kick) * 0.79
	var roll := normal.dot(frame.basis.x)
	var side := signf(roll if absf(roll) > 0.1 else lever.dot(frame.basis.x))
	if is_zero_approx(side): side = 1.0
	axis += frame.basis.z * side * clampf(impulse * 0.32, 2.4, 7.5)
	axis += frame.basis.x * normal.dot(frame.basis.z) * minf(impulse * 0.24, 5.8)
	angular_velocity = axis.limit_length(12.0)

func resting(delta: float) -> bool:
	age += delta
	if linear_velocity.length_squared() < 0.045 and angular_velocity.length_squared() < 0.09:
		quiet_time += delta
	else:
		quiet_time = 0.0
	return sleeping or quiet_time >= 0.38

# A rider may land on the car that hit them. Anchor the search to the
# street next to it instead of returning to the site of the collision.
static func recovery_anchor(space: PhysicsDirectSpaceState3D, hip: Vector3) -> Vector3:
	var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(hip, hip + Vector3.DOWN * 2.2, 1))
	if not floor_hit.is_empty() and hip.y - floor_hit.position.y > 0.92:
		hip.y = floor_hit.position.y + 0.35
	return hip
