extends Node3D

const Batches = preload("res://street_details.gd")
const Colliders = preload("res://detail_colliders.gd")
const GroundLevels = preload("res://ground_levels.gd")
const COLORS := [Color("#ff422a"), Color("#ffb640"), Color("#37e579")]

var lenses: Array[StandardMaterial3D] = []
var pedestrian_lenses: Array[StandardMaterial3D] = []
var clock := 0.0
var previous := -1

func build(items: Array, spacing: float, road_scale: float, details: Batches,
		colliders: Colliders, levels: GroundLevels) -> void:
	var groups: Array[Array] = [[], []]
	for item in items:
		var center := Vector3(item[1][0] * spacing, 0, item[1][1] * spacing)
		var width: float = item[0] * road_scale
		var heading: float = item[2]
		for approach in [0.0, PI]:
			var angle: float = heading + approach
			var basis := Basis(Vector3.UP, angle)
			var origin := center + basis * Vector3(width * 0.5 + 0.67, 0, 2.4)
			origin.y = levels.sample(origin)
			var anchor := Transform3D(basis, origin)
			var handle := colliders.add_trunk(origin + Vector3.UP * 1.65, 0.083, 3.3)
			var piece: int = details.breakables.register("signal", handle, anchor)
			details.part(origin, Vector3(0, 1.62, 0), Vector3(0.135, 3.3, 0.135), angle, "#666967", 0, false, piece)
			details.part(origin, Vector3(0, 2.89, -0.13), Vector3(0.35, 0.86, 0.24), angle, "#282c2a", 0, false, piece)
			for index in 3:
				details.part(origin, Vector3(0, 3.28 - index * 0.24, -0.29), Vector3(0.23, 0.04, 0.17), angle, "#282c2a", 0, false, piece)
			var axis := int(absf(sin(angle)) >= absf(cos(angle)))
			groups[axis].append([anchor, piece])
	for axis in 2:
		for index in 3:
			add_lenses(groups[axis], index, details.breakables)

func add_lenses(poles: Array, index: int, breakables: Node3D) -> void:
	var paint := StandardMaterial3D.new()
	paint.roughness = 0.34
	lenses.append(paint)
	if poles.is_empty():
		return
	var lens := CylinderMesh.new()
	lens.radial_segments = 7
	lens.cap_top = false
	lens.rings = 0
	lens.top_radius = 0.086
	lens.bottom_radius = 0.086
	lens.height = 0.035
	lens.material = paint
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = lens
	batch.instance_count = poles.size()
	var local := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 3.17 - index * 0.24, -0.265))
	for instance_index in poles.size():
		var lens_transform: Transform3D = poles[instance_index][0] * local
		batch.set_instance_transform(instance_index, lens_transform)
		breakables.paint(poles[instance_index][1], batch, instance_index, lens_transform)
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = batch
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)

func vehicle_green(axis: int) -> bool:
	var start := 0.0 if axis == 0 else 18.0
	return clock >= start and clock < start + 15.0

func pedestrian_green(road_axis: int, required_seconds := 0.0) -> bool:
	var start := 18.0 if road_axis == 0 else 0.0
	var remaining := start + 15.0 - clock
	return clock >= start and remaining > required_seconds + 0.12

func add_crossing_signals(crossings: Array, nodes: PackedVector3Array, details: Batches, colliders: Colliders) -> void:
	var groups: Array[Array] = [[], []]
	for item in crossings:
		var a: Vector3 = nodes[int(item[0])]
		var b: Vector3 = nodes[int(item[1])]
		var axis: int = item[2]
		for endpoints in [[a, b], [b, a]]:
			var forward: Vector3 = (endpoints[1] - endpoints[0]).normalized()
			var turn := atan2(forward.x, forward.z)
			var basis := Basis(Vector3.UP, turn)
			var post: Vector3 = endpoints[0] + basis.x * 0.57
			var anchor := Transform3D(basis, post)
			var handle := colliders.add_trunk(post + Vector3.UP * 1.09, 0.046, 2.18)
			var piece: int = details.breakables.register("signal", handle, anchor)
			details.part(post, Vector3(0, 1.06, 0), Vector3(0.085, 2.16, 0.085), turn, "#6e756f", 0, false, piece)
			details.part(post, Vector3(0, 2.01, 0.075), Vector3(0.23, 0.42, 0.16), turn, "#252d2b", 0, false, piece)
			groups[axis].append([anchor, piece])
	for axis in 2:
		for index in 2:
			var paint := StandardMaterial3D.new()
			paint.roughness = 0.34
			pedestrian_lenses.append(paint)
			if groups[axis].is_empty():
				continue
			var lens := QuadMesh.new()
			lens.size = Vector2(0.130, 0.115)
			lens.material = paint
			var batch := MultiMesh.new()
			batch.transform_format = MultiMesh.TRANSFORM_3D
			batch.mesh = lens
			batch.instance_count = groups[axis].size()
			var local := Transform3D(Basis.IDENTITY, Vector3(0, 2.105 - index * 0.182, 0.178))
			for instance_index in batch.instance_count:
				var lens_transform: Transform3D = groups[axis][instance_index][0] * local
				batch.set_instance_transform(instance_index, lens_transform)
				details.breakables.paint(groups[axis][instance_index][1], batch, instance_index, lens_transform)
			var instance := MultiMeshInstance3D.new()
			instance.multimesh = batch
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(instance)
	previous = -1

func _process(delta: float) -> void:
	clock = fposmod(clock + delta, 36.0)
	var phase := 0 if clock < 15.0 else 1 if clock < 17.0 else 2 if clock < 18.0 else 3 if clock < 33.0 else 4 if clock < 35.0 else 5
	if phase == previous:
		return
	previous = phase
	var active := [[2, 0], [1, 0], [0, 0], [0, 2], [0, 1], [0, 0]][phase] as Array
	for axis in 2:
		for index in 3:
			var lens := lenses[axis * 3 + index]
			var on: bool = active[axis] == index
			lens.albedo_color = COLORS[index] if on else COLORS[index].darkened(0.82)
			lens.emission_enabled = on
			lens.emission = COLORS[index]
			lens.emission_energy_multiplier = 1.1

	for axis in 2:
		if pedestrian_lenses.is_empty():
			continue
		var green := pedestrian_green(axis)
		for index in 2:
			var lens := pedestrian_lenses[axis * 2 + index]
			var on := green == (index == 1)
			var color: Color = COLORS[2] if index == 1 else COLORS[0]
			lens.albedo_color = color if on else color.darkened(0.84)
			lens.emission_enabled = on
			lens.emission = color