extends Node3D

const CHUNK_SIZE := 64.0
const WALK_ONLY_LAYER := 32
var chunks: Dictionary = {}

func add_box(center: Vector3, size: Vector3, basis := Basis.IDENTITY, layer := 1) -> Array:
	var shape := BoxShape3D.new()
	shape.size = size
	return add_shape(center, shape, basis, layer)

func add_trunk(center: Vector3, radius: float, height: float, layer := 1) -> Array:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	return add_shape(center, shape, Basis.IDENTITY, layer)

func add_shape(center: Vector3, shape: Shape3D, basis: Basis, layer: int) -> Array:
	var key := Vector3i(floori(center.x / CHUNK_SIZE), floori(center.z / CHUNK_SIZE), layer)
	var body: StaticBody3D = chunks.get(key)
	if body == null:
		body = StaticBody3D.new()
		body.collision_layer = layer
		body.position = Vector3(key.x * CHUNK_SIZE, 0, key.y * CHUNK_SIZE)
		add_child(body)
		chunks[key] = body
	var owner := body.create_shape_owner(self)
	body.shape_owner_set_transform(owner, Transform3D(basis, center - body.position))
	body.shape_owner_add_shape(owner, shape)
	return [body, owner]
