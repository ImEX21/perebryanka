extends Node3D

var palette: Dictionary = {}
var walls: StaticBody3D
var unit := BoxMesh.new()

func part(at: Vector3, size: Vector3, tint: String, solid := false) -> MeshInstance3D:
	if not palette.has(tint):
		var finish := StandardMaterial3D.new()
		finish.albedo_color = Color(tint)
		finish.roughness = 0.79
		palette[tint] = finish
	var mesh := MeshInstance3D.new()
	mesh.mesh = unit
	mesh.material_override = palette[tint]
	add_child(mesh)
	mesh.position = at
	mesh.scale = size
	if solid:
		var shape := BoxShape3D.new()
		shape.size = size
		var collider := CollisionShape3D.new()
		collider.shape = shape
		walls.add_child(collider)
		collider.position = at
		mesh.set_meta("glass_collider",collider)
	return mesh

# Only fixed opaque boxes owned directly by the building. Doors, glass,
# collectibles and collision shapes keep their own nodes.
func batch_fixed_parts() -> void:
	var groups := {}
	for item in get_children():
		if not item is MeshInstance3D or item.mesh != unit or not item.visible or item.has_meta("dynamic_part"):
			continue
		var paint := item.material_override as StandardMaterial3D
		if not paint or paint.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue
		if not groups.has(paint):
			groups[paint] = []
		groups[paint].append(item)
	for paint in groups:
		var pieces: Array = groups[paint]
		if pieces.size() < 2:
			continue
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = unit
		batch.instance_count = pieces.size()
		for i in pieces.size():
			batch.set_instance_transform(i, pieces[i].transform)
			pieces[i].hide()
			pieces[i].queue_free()
		var display := MultiMeshInstance3D.new()
		display.multimesh = batch
		display.material_override = paint
		add_child(display)

func glass(mesh: MeshInstance3D, opacity: float) -> void:
	var mat := mesh.material_override.duplicate() as StandardMaterial3D
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color.a = opacity
	mesh.material_override = mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Give each pane its own body so breaking one does not remove a whole wall.
	var pane:=preload("res://building_glass.gd").new()
	var parent:=mesh.get_parent()
	parent.add_child(pane)
	pane.position=mesh.position
	pane.rotation=mesh.rotation
	var dimensions:=mesh.scale
	var collision:CollisionShape3D
	if mesh.has_meta("glass_collider"):
		collision=mesh.get_meta("glass_collider")
		collision.reparent(pane,false)
		collision.position=Vector3.ZERO
	else:
		collision=CollisionShape3D.new()
		var shape:=BoxShape3D.new()
		shape.size=dimensions
		collision.shape=shape
		pane.add_child(collision)
	mesh.reparent(pane,false)
	mesh.position=Vector3.ZERO
	mesh.rotation=Vector3.ZERO

func title(at: Vector3, words: String, pixels: float, heading := 0.0) -> void:
	var caption := Label3D.new()
	caption.text = words
	caption.font_size = 58
	caption.pixel_size = pixels
	caption.outline_size = 3
	caption.modulate = Color("#f6ead5")
	add_child(caption)
	caption.position = at
	caption.rotation.y = heading
