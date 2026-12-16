extends Node3D

const PropMaterial = preload("res://prop_material.gdshader")
const DetailColliders = preload("res://detail_colliders.gd")
const GroundLevels = preload("res://ground_levels.gd")
const SECTOR_SIZE := 240.0
# Thin railings dominate the triangle count in long street views.
# Keep the larger structures, frames and all colliders at full range.
const DETAIL_CELL := 96.0
const THIN_RANGE := 118.0
var colored_boxes: Dictionary = {}
var batches: Dictionary = {}
var breakables: Node3D

func build(data: Dictionary, spacing: float, colliders: DetailColliders, levels: GroundLevels) -> void:
	for item in data.get("props", []):
		var origin := Vector3(item[1] * spacing, 0, item[2] * spacing)
		origin.y = levels.sample(origin)
		var angle := fposmod(item[1] * 0.37 + item[2] * 0.13, TAU)
		match item[0]:
			"street_lamp":
				var handle := colliders.add_trunk(origin + Vector3.UP * 2.77, 0.075, 5.55)
				var piece: int = breakables.register("lamp", handle, Transform3D(Basis(Vector3.UP, angle), origin))
				part(origin, Vector3(0, 2.77, 0), Vector3(0.14, 5.66, 0.14), angle, "#4e5353", 0, false, piece)
				part(origin, Vector3(0, 5.53, 0.36), Vector3(0.13, 0.15, 0.84), angle, "#4e5353", 0, false, piece)
				part(origin, Vector3(0, 5.5, 0.82), Vector3(0.29, 0.13, 0.38), angle, "#e2ded0", 0, false, piece)
			"bench":
				var rotation_basis := Basis(Vector3.UP, angle)
				for slat in 4:
					part(origin, Vector3(0, 0.47, slat * 0.108 - 0.17), Vector3(1.75, 0.055, 0.092), angle, "#86513b", 1)
				for slat in 3:
					part(origin, Vector3(0, 0.67 + slat * 0.101, 0.20), Vector3(1.75, 0.081, 0.042), angle, "#86513b", 1)
				for side in [-1, 1]:
					var foot := origin + rotation_basis * Vector3(side * 0.67, 0, 0)
					var bottom := minf(levels.sample(foot), origin.y) - origin.y - 0.035
					var leg_height := 0.45 - bottom
					part(origin, Vector3(side * 0.67, bottom + leg_height * 0.5, 0), Vector3(0.065, leg_height, 0.36), angle, "#454849")
					part(origin, Vector3(side * 0.67, 0.66, 0.21), Vector3(0.06, 0.46, 0.056), angle, "#454849")
				colliders.add_box(origin + Vector3(0, 0.225, 0), Vector3(1.75, 0.55, 0.44), rotation_basis)
				colliders.add_box(origin + rotation_basis * Vector3(0, 0.68, 0.20), Vector3(1.75, 0.38, 0.08), rotation_basis)
			"waste_basket":
				part(origin, Vector3(0, 0.28, 0), Vector3(0.33, 0.62, 0.34), angle, "#465a49")
				part(origin, Vector3(0, 0.53, 0.18), Vector3(0.23, 0.08, 0.025), angle, "#232c27")
				part(origin, Vector3(0, 0.60, 0), Vector3(0.36, 0.055, 0.36), angle, "#536152")
				colliders.add_box(origin + Vector3(0, 0.32, 0), Vector3(0.33, 0.64, 0.34), Basis(Vector3.UP, angle))
			"bus_stop":
				var handle := colliders.add_trunk(origin + Vector3.UP * 1.42, 0.058, 2.85)
				var piece: int = breakables.register("sign", handle, Transform3D(Basis.IDENTITY, origin))
				part(origin, Vector3(0, 1.37, 0), Vector3(0.11, 2.86, 0.11), 0.0, "#4e5353", 0, false, piece)
				part(origin, Vector3(0, 2.58, 0.06), Vector3(0.43, 0.41, 0.10), 0.0, "#32638d", 0, false, piece)
				part(origin, Vector3(0, 2.58, 0.116), Vector3(0.27, 0.12, 0.01), 0.0, "#e8e3d9", 0, false, piece)
	commit_batches()

func commit_fixed_boxes() -> void:
	var mesh := BoxMesh.new()
	var paint := StandardMaterial3D.new()
	paint.roughness = 0.83
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	mesh.material = paint
	for cell: Vector3i in colored_boxes:
		var pieces: Array = colored_boxes[cell]
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_colors = true
		batch.mesh = mesh
		batch.instance_count = pieces.size()
		for i in pieces.size():
			batch.set_instance_transform(i, pieces[i][0])
			batch.set_instance_color(i, pieces[i][1])
		var display := MultiMeshInstance3D.new()
		display.multimesh = batch
		display.visibility_range_end = 330.0
		display.visibility_range_end_margin = 18.0
		if cell.z == 1:
			display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			display.visibility_range_end = THIN_RANGE
			display.visibility_range_end_margin = 12.0
		add_child(display)
	colored_boxes.clear()

func commit_batches() -> void:
	commit_fixed_boxes()
	for key in batches:
		var parameters: PackedStringArray = key.split("/")
		var color := Color(parameters[0])
		var finish := int(parameters[1])
		var mesh: PrimitiveMesh
		if parameters[2] == "1":
			var sphere := SphereMesh.new()
			sphere.radius = 0.5
			sphere.height = 1.0
			sphere.radial_segments = 6
			sphere.rings = 3
			mesh = sphere
		else:
			mesh = BoxMesh.new()
		if finish == 0 or finish == 4:
			var paint := StandardMaterial3D.new()
			paint.albedo_color = color
			paint.roughness = 0.83
			if finish == 4:
				paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				paint.albedo_color = Color(color, 0.37)
				paint.roughness = 0.32
			mesh.material = paint
		else:
			var paint := ShaderMaterial.new()
			paint.shader = PropMaterial
			paint.set_shader_parameter("tint", color)
			paint.set_shader_parameter("finish", finish)
			mesh.material = paint
		for items in batches[key].values():
			var batch := MultiMesh.new()
			batch.transform_format = MultiMesh.TRANSFORM_3D
			batch.mesh = mesh
			batch.instance_count = items.size()
			for index in items.size():
				var item: Variant = items[index]
				if item is Array:
					batch.set_instance_transform(index, item[0])
					breakables.paint(item[1], batch, index, item[0])
				else:
					batch.set_instance_transform(index, item)
			var instance := MultiMeshInstance3D.new()
			instance.multimesh = batch
			instance.visibility_range_end=345.0
			instance.visibility_range_end_margin=20.0
			if parameters.size() > 3:
				instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				instance.visibility_range_end = THIN_RANGE
				instance.visibility_range_end_margin = 12.0
			if finish == 4:
				instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(instance)
	batches.clear()

func part(origin: Vector3, offset: Vector3, size: Vector3, angle: float, color: String, finish := 0, rounded := false, piece := -1) -> void:
	var rotation_basis := Basis(Vector3.UP, angle)
	var transform := Transform3D(rotation_basis.scaled_local(size), origin + rotation_basis * offset)
	var at := transform.origin
	if piece < 0 and finish == 0 and not rounded:
		var thin := (size.x <= 0.08 and size.z <= 0.08) or (size.y <= 0.08 and size.z <= 0.10)
		var cell := Vector3i(floori(at.x / DETAIL_CELL),floori(at.z / DETAIL_CELL),int(thin))
		if not colored_boxes.has(cell):
			colored_boxes[cell] = []
		colored_boxes[cell].append([transform, Color(color)])
		return
	var key := "%s/%d/%d" % [color, finish, int(rounded)]
	var cell_size := SECTOR_SIZE
	if piece >= 0 and size.x <= 0.04 and size.z <= 0.04:
		key += "/thin"
		cell_size = DETAIL_CELL
	if not batches.has(key):
		batches[key] = {}
	var sector := Vector2i(floori(at.x / cell_size), floori(at.z / cell_size))
	var sectors: Dictionary = batches[key]
	if not sectors.has(sector):
		sectors[sector] = []
	sectors[sector].append([transform, piece] if piece >= 0 else transform)

func world_label(at: Vector3, angle: float, caption: String, scale: float, reach: float) -> void:
	var sign := Label3D.new()
	sign.text = caption
	sign.font_size = 44
	sign.pixel_size = scale
	sign.outline_size = 3
	sign.outline_modulate = Color("#283631")
	sign.visibility_range_end = reach
	add_child(sign)
	sign.position = at
	sign.rotation.y = angle
