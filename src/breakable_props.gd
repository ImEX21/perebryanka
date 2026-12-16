extends Node3D

signal prop_detached(anchor: Vector3, body: RigidBody3D)
signal debris_created(anchor: Vector3, body: RigidBody3D)

const DEBRIS_LAYER := 16

class Piece:
	var kind: String
	var body: StaticBody3D
	var owner: int
	var anchor: Transform3D
	var shape_local: Transform3D
	var parts: Array[Array] = []
	var bent := false
	var detached := false
	var permanently_removed := false
	var debris: RigidBody3D

var pieces: Array[Piece] = []

func register(kind: String, handle: Array, anchor: Transform3D) -> int:
	var piece := Piece.new()
	piece.kind = kind
	piece.body = handle[0]
	piece.owner = handle[1]
	piece.anchor = anchor
	piece.shape_local = piece.body.shape_owner_get_transform(piece.owner)
	var owners: Dictionary = piece.body.get_meta("breakable_owners", {})
	owners[piece.owner] = pieces.size()
	piece.body.set_meta("breakable_owners", owners)
	pieces.append(piece)
	return pieces.size() - 1

func paint(id: int, batch: MultiMesh, index: int, original: Transform3D, finish: Material = null) -> void:
	pieces[id].parts.append([batch, index, original, finish])

func strike(collision: KinematicCollision3D, motion: Vector3) -> Piece:
	var body := collision.get_collider() as StaticBody3D
	if body == null or not body.has_meta("breakable_owners"):
		return null
	var owner := body.shape_find_owner(collision.get_collider_shape_index())
	var owners: Dictionary = body.get_meta("breakable_owners")
	if not owners.has(owner):
		return null
	var id: int = owners[owner]
	hit_piece(id, motion, maxf(0.0, -motion.dot(collision.get_normal())))
	return pieces[id]

func hit_piece(id: int, motion: Vector3, speed: float) -> bool:
	var piece := pieces[id]
	if piece.detached:
		return false
	var detach_speed := 6.0
	match piece.kind:
		"tree": detach_speed = 12.8
		"fence": detach_speed = 10.8
		"lamp": detach_speed = 8.2
		"signal": detach_speed = 7.2
	if speed >= detach_speed:
		detach(piece, motion, speed)
		return true
	if piece.kind == "fence" and not piece.bent and speed >= 5.8:
		bend(piece, motion)
	return false

func bend(piece: Piece, motion: Vector3) -> void:
	piece.bent = true
	var sign_of_turn := signf(piece.anchor.basis.z.dot(motion))
	var turn := Basis(piece.anchor.basis.x, 0.48 * sign_of_turn)
	var warp := Transform3D(turn, piece.anchor.origin - turn * piece.anchor.origin)
	for part in piece.parts:
		part[0].set_instance_transform(part[1], warp * part[2])
	var world_shape := piece.body.global_transform * piece.shape_local
	piece.body.shape_owner_set_transform(piece.owner, piece.body.global_transform.affine_inverse() * warp * world_shape)

func detach(piece: Piece, motion: Vector3, speed: float) -> void:
	piece.detached = true
	var debris := RigidBody3D.new()
	piece.debris = debris
	var tree := piece.kind == "tree"
	debris.set_meta("water_floats",tree)
	debris.mass = 82.0 if tree else (32.0 if piece.kind == "fence" or piece.kind == "lamp" else 13.0)
	debris.collision_layer = DEBRIS_LAYER
	debris.collision_mask = 1 | 8 | DEBRIS_LAYER
	debris.linear_damp = 0.56
	debris.angular_damp = 0.82
	var shape := CollisionShape3D.new()
	shape.shape = piece.body.shape_owner_get_shape(piece.owner, 0)
	var center := piece.body.global_transform * piece.body.shape_owner_get_transform(piece.owner)
	debris.add_child(shape)
	add_child(debris)
	debris.global_transform = center
	debris_created.emit(piece.anchor.origin,debris)
	if piece.kind == "lamp":
		prop_detached.emit(piece.anchor.origin,debris)
	for part in piece.parts:
		var batch: MultiMesh = part[0]
		var visual := MeshInstance3D.new()
		visual.mesh = batch.mesh
		visual.material_override = part[3]
		var finish := batch.mesh.surface_get_material(0) as StandardMaterial3D
		if piece.kind == "signal" and finish != null and part[3] == null:
			var dark := finish.duplicate() as StandardMaterial3D
			dark.emission_enabled = false
			dark.albedo_color = dark.albedo_color.darkened(0.55)
			visual.material_override = dark
		debris.add_child(visual)
		visual.transform = center.affine_inverse() * batch.get_instance_transform(part[1])
		batch.set_instance_transform(part[1], Transform3D(Basis.from_scale(Vector3.ZERO), part[2].origin))
	piece.body.shape_owner_set_disabled(piece.owner, true)
	var direction := motion.normalized()
	debris.linear_velocity = direction * minf(speed * (0.34 if tree else 0.50), 11.5) + Vector3.UP * (0.80 if tree else 1.15)
	var axis := Vector3.UP.cross(direction)
	debris.angular_velocity = axis * (2.9 if tree else 4.2)
	# Debris comes to rest through the regular rigid-body solver.
func restore_all() -> void:
	for piece in pieces:
		if piece.permanently_removed or not (piece.detached or piece.bent):
			continue
		if is_instance_valid(piece.debris):
			piece.debris.queue_free()
		piece.debris = null
		if is_instance_valid(piece.body):
			piece.body.shape_owner_set_transform(piece.owner,piece.shape_local)
			piece.body.shape_owner_set_disabled(piece.owner,false)
		for part in piece.parts:
			part[0].set_instance_transform(part[1],part[2])
		piece.bent = false
		piece.detached = false
