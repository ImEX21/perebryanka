extends Node3D

const CAPACITY := 200
var batches: Dictionary = {}
var styles: Dictionary = {}
var ready_models := false
var gait:=ShaderMaterial.new()

func configure(city: Node3D) -> void:
	# Reuse the city models, with shared meshes and no remote physics bodies.
	# Only walkers use silhouettes. Cars are promoted directly into traffic.
	gait.shader=preload("res://distant_walker.gdshader")
	for index in city.crowd.COATS.size():
		var person := preload("res://teen_character.gd").new()
		person.appearance = city.crowd.random_style()
		person.appearance.jacket = city.crowd.COATS[index]
		styles["person%d" % index] = person.appearance.duplicate(true)
		person.scale = Vector3(person.appearance.width,person.appearance.height,person.appearance.width)
		person.process_mode = Node.PROCESS_MODE_DISABLED
		add_child(person)
		person.hide()
		person.skeleton.force_update_all_bone_transforms()
		install("person%d" % index, combine(person))
		install("far_person%d" % index,preload("res://walker_lod.gd").new().mesh_for(person.appearance,gait))
		person.queue_free()
	ready_models = true

func combine(model: Node3D) -> ArrayMesh:
	var surfaces: Dictionary = {}
	collect(model, model, surfaces)
	var result := ArrayMesh.new()
	for entry in surfaces.values():
		entry.tool.commit(result)
	return result

func collect(node: Node, model: Node3D, surfaces: Dictionary) -> void:
	if node is MeshInstance3D and node.mesh and node.visible:
		var source: Mesh = node.mesh
		if node.skin:
			var rest := ArrayMesh.new()
			for index in source.get_surface_count():
				var arrays := source.surface_get_arrays(index)
				arrays[Mesh.ARRAY_BONES] = null
				arrays[Mesh.ARRAY_WEIGHTS] = null
				rest.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			source = rest
		if source:
			for index in source.get_surface_count():
				var material: Material = node.get_active_material(index)
				if not is_instance_valid(material):
					continue
				var id := material.get_instance_id()
				if not surfaces.has(id):
					var tool := SurfaceTool.new()
					tool.begin(Mesh.PRIMITIVE_TRIANGLES)
					tool.set_material(material)
					surfaces[id] = {"tool": tool}
				var transform: Transform3D = Transform3D(Basis.from_scale(model.scale),Vector3.ZERO) * model.global_transform.affine_inverse() * node.global_transform
				surfaces[id].tool.append_from(source, index, transform)
	for child in node.get_children():
		collect(child, model, surfaces)

func install(key: String, mesh: Mesh) -> void:
	var data := MultiMesh.new()
	data.transform_format = MultiMesh.TRANSFORM_3D
	data.use_custom_data=key.begins_with("far_")
	data.mesh = mesh
	data.instance_count = CAPACITY
	data.visible_instance_count = 0
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = data
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	batches[key] = data

func update_travelers(items: Dictionary, now: float, camera: Camera3D) -> void:
	if not ready_models or not is_instance_valid(camera):
		return
	gait.set_shader_parameter("simulation_time",now)
	var counts: Dictionary = {}
	for key in batches:
		counts[key] = 0
	for person in items:
		if person.vehicle or is_instance_valid(person.actor) or person.retired or person.start_point == Vector3.INF:
			continue
		var at: Vector3 = person.start_point.lerp(person.end_point, clampf(now-person.sample_time, 0.0, 1.0))
		if not camera.is_position_in_frustum(at + Vector3.UP):
			continue
		var distant:=camera.global_position.distance_squared_to(at)>36.0*36.0
		var key: String = "far_"+person.model_key if distant else person.model_key
		if not batches.has(key) or counts[key] >= CAPACITY:
			continue
		var data: MultiMesh = batches[key]
		var pose:=Basis(Vector3.UP,person.yaw)
		if distant:
			var style:Dictionary=styles[person.model_key]
			pose=pose.scaled(Vector3(style.width,style.height,style.width))
			data.set_instance_custom_data(counts[key],Color(person.density_rank*TAU,clampf(person.start_point.distance_to(person.end_point)*0.82,0.0,1.0),0,1))
		data.set_instance_transform(counts[key],Transform3D(pose,at))
		counts[key] += 1
	for key in batches:
		batches[key].visible_instance_count = counts[key]
