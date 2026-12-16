extends RefCounted

# One local batch per primitive. No per-prop nodes, shadows or frame updates.
const BOX := 0
const ROUND := 1
const BALL := 2
const LIT := 3
const SHELL := 4
var parts := {}
var room: Node3D
var solids: StaticBody3D

func _init(parent: Node3D) -> void:
	room = parent

func piece(kind: int, pos: Vector3, size: Vector3, color: Color, angles := Vector3.ZERO) -> void:
	if not parts.has(kind):
		parts[kind] = []
	parts[kind].append([Transform3D(Basis.from_euler(angles).scaled_local(size),pos),color])

func box(pos: Vector3, size: Vector3, tint: String, angles := Vector3.ZERO) -> void:
	piece(BOX,pos,size,Color(tint),angles)

func glow(pos: Vector3, size: Vector3, tint := "#ffe4ae") -> void:
	piece(LIT,pos,size,Color(tint))

func round_piece(pos: Vector3, size: Vector3, tint: String, angles := Vector3.ZERO) -> void:
	piece(ROUND,pos,size,Color(tint),angles)

func block(pos: Vector3, size: Vector3) -> void:
	if not solids:
		solids = StaticBody3D.new()
		room.add_child(solids)
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = pos
	solids.add_child(collider)

func caption(pos: Vector3, text: String, height: float, yaw := 0.0, tint := "#fff0ce") -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 48
	label.pixel_size = height / 48.0
	label.outline_size = 0
	label.modulate = Color(tint)
	label.position = pos
	label.rotation.y = yaw
	label.visibility_range_end = 36.0
	room.add_child(label)

func plant(base: Vector3, s: float) -> void:
	round_piece(base+Vector3.UP*s*0.16, Vector3(0.35,0.32,0.35)*s,"#b56b4a")
	round_piece(base+Vector3.UP*s*0.30, Vector3(0.39,0.065,0.39)*s,"#db9668")
	round_piece(base+Vector3.UP*s*0.335,Vector3(0.32,0.012,0.32)*s,"#493c32")
	for i in 9:
		var a := i*2.4
		var h := 0.54 + 0.12*(i%3)
		var rot := Vector3(0,a,0.32+0.27*(i%3))
		var pos := base + (Vector3.UP*0.32 + Basis.from_euler(rot).y*h*0.44)*s
		piece(BALL,pos,Vector3(0.115,h,0.16)*s,Color(["#597a4e","#85a45f","#3c684f"][i%3]),rot)

func lamp(x: float, z: float, ceiling: float, base: float, tint: String) -> void:
	round_piece(Vector3(x,(ceiling+base+0.17)*0.5,z),Vector3(0.016,ceiling-base-0.17,0.016),"#343336")
	round_piece(Vector3(x,base+0.17,z),Vector3(0.13,0.13,0.13),"#b48e54")
	round_piece(Vector3(x,base+0.085,z),Vector3(0.36,0.17,0.36),tint)
	glow(Vector3(x,base-0.012,z),Vector3(0.24,0.032,0.24))

func finish() -> void:
	# Only absorb fixed direct children. Glass, escalators, barbells and
	# moving doors have separate parents. Keep every physics node intact.
	for node in room.get_children():
		if not node is MeshInstance3D or not node.visible or node.has_meta("dynamic_part"):
			continue
		var mat := node.material_override as StandardMaterial3D
		if not mat or mat.albedo_texture or mat.transparency or mat.emission_enabled:
			continue
		var xf: Transform3D = node.transform
		var kind := BOX
		if node.mesh is BoxMesh:
			xf.basis = xf.basis.scaled_local(node.mesh.size)
			if xf.basis.get_scale().length() >= 2.0:
				kind = SHELL
		elif node.mesh is CylinderMesh and node.mesh.top_radius == node.mesh.bottom_radius:
			kind = ROUND
			xf.basis = xf.basis.scaled_local(Vector3(node.mesh.top_radius*2,node.mesh.height,node.mesh.top_radius*2))
		elif node.mesh is SphereMesh:
			kind = BALL
			xf.basis = xf.basis.scaled_local(Vector3(node.mesh.radius*2,node.mesh.height,node.mesh.radius*2))
		else:
			continue
		if not parts.has(kind):parts[kind] = []
		parts[kind].append([xf,mat.albedo_color])
		node.hide()
		node.queue_free()
	for kind in parts:
		var mesh: PrimitiveMesh
		if kind == ROUND:
			mesh = CylinderMesh.new()
			mesh.height = 1.0
			mesh.top_radius = 0.5
			mesh.bottom_radius = 0.5
			mesh.radial_segments = 12
			mesh.rings = 0
		elif kind == BALL:
			mesh = SphereMesh.new()
			mesh.radial_segments = 10
			mesh.rings = 5
		else:
			mesh = BoxMesh.new()
		var data := MultiMesh.new()
		data.transform_format = MultiMesh.TRANSFORM_3D
		data.use_colors = true
		data.mesh = mesh
		data.instance_count = parts[kind].size()
		for i in data.instance_count:
			data.set_instance_transform(i,parts[kind][i][0])
			data.set_instance_color(i,parts[kind][i][1])
		var display := MultiMeshInstance3D.new()
		display.multimesh = data
		var paint := StandardMaterial3D.new()
		paint.vertex_color_use_as_albedo = true
		paint.vertex_color_is_srgb = true
		paint.roughness = 0.83
		if kind == LIT:paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		display.material_override = paint
		if kind != SHELL:
			display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			display.visibility_range_end = 72.0
			display.visibility_range_end_margin = 5.0
		room.add_child(display)
	parts.clear()

