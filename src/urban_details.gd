extends Node3D

const SignPaint = preload("res://road_sign.gdshader")
const Batches = preload("res://street_details.gd")
const Colliders = preload("res://detail_colliders.gd")
const Ground = preload("res://ground_levels.gd")
const SHOP_COLORS := ["#4d6657", "#715447", "#52657c", "#746748"]

var signs: Dictionary = {}

func build(data: Dictionary, spacing: float, road_scale: float, details: Batches,
		colliders: Colliders, levels: Ground) -> void:
	for item in data.get("fences", []):
		var line: Array = item[2]
		for index in range(line.size() - 1):
			var a := Vector2(line[index][0], line[index][1]) * spacing
			var b := Vector2(line[index + 1][0], line[index + 1][1]) * spacing
			build_fence(a, b, item[0], item[1], details, colliders, levels)
	for item in data.get("storefronts", []):
		var center := Vector3(item[1][0] * spacing, 0, item[1][1] * spacing)
		var angle: float = item[2]
		var basis := Basis(Vector3.UP, angle)
		var width := clampf(item[3] * spacing, 1.25, 2.95)
		var caption: String = item[0]
		var sign_height := 2.34
		var sign_offset := 0.11
		var canopy_offset := 0.38
		if caption == "КИОСК":
			var facade := kiosk_facade(center,basis,data.get("buildings", []),spacing)
			if not facade.is_empty():
				center = facade.center
				width = minf(width,facade.width-0.18)
				sign_height = 2.71
				sign_offset = 0.095
				canopy_offset = 0.34
		center.y = levels.sample(center + basis.z * 0.3)
		var color: String = SHOP_COLORS[caption.hash() % SHOP_COLORS.size()]
		details.part(center, Vector3(0, sign_height, sign_offset), Vector3(width, 0.36, 0.19), angle, color, 2)
		details.part(center, Vector3(0, sign_height+0.23, canopy_offset), Vector3(width + 0.07, 0.10, 0.72), angle, color, 3)
		var scale := minf(0.0058, width / (maxi(1, caption.length()) * 29.0))
		details.world_label(center + basis * Vector3(0, sign_height, sign_offset+0.105), angle, caption, scale, 64.0)
	for item in data.crossings:
		for side in [0.0, PI]:
			add_sign(item[1], item[2] + side, item[0], "crossing", spacing, road_scale, details, colliders, levels)
	for item in data.get("road_signs", []):
		add_sign(item[1], item[2], item[3], item[0], spacing, road_scale, details, colliders, levels)
	for kind in signs:
		render_faces(signs[kind], kind, details.breakables)

func kiosk_facade(center: Vector3, basis: Basis, buildings: Array, spacing: float) -> Dictionary:
	var origin := Vector2(center.x,center.z)
	var along := Vector2(basis.x.x,basis.x.z)
	var front := Vector2(basis.z.x,basis.z.z)
	var best := {}
	var nearest := 1.1
	for entry in buildings:
		if entry[3] not in ["kiosk","retail"]: continue
		var polygon := PackedVector2Array()
		for vertex in entry[2]:
			polygon.append(Vector2(vertex[0],vertex[1])*spacing)
		for index in polygon.size():
			var a := polygon[index]
			var b := polygon[(index+1)%polygon.size()]
			var edge := b-a
			if edge.length()<2.0 or absf(edge.normalized().dot(along))<0.98: continue
			var distance := origin.distance_to(Geometry2D.get_closest_point_to_segment(origin,a,b))
			var at := (a+b)*0.5
			if distance>=nearest or Geometry2D.is_point_in_polygon(at+front*0.12,polygon): continue
			best = {"center":Vector3(at.x,0,at.y),"width":edge.length()}
			nearest = distance
	return best

func build_fence(a: Vector2, b: Vector2, kind: String, height: float, details: Batches,
		colliders: Colliders, levels: Ground) -> void:
	var delta := b - a
	var length := delta.length()
	if length < 0.08:
		return
	var run := delta / length
	var middle := (a + b) * 0.5
	var angle := atan2(-run.y, run.x)
	var basis := Basis(Vector3.UP, angle)
	var origin := Vector3(middle.x, 0, middle.y)
	origin.y = levels.sample(origin)
	if kind != "fence":
		var thick := 0.47 if kind == "hedge" else 0.24
		var color := "#526341" if kind == "hedge" else "#8b857a"
		var size := Vector3(length, height, thick)
		details.part(origin, Vector3(0, height * 0.48, 0), size, angle, color)
		if kind != "hedge":
			details.part(origin, Vector3(0, height, 0), Vector3(length, 0.09, thick + 0.07), angle, "#726e62")
		colliders.add_box(origin + Vector3(0, height * 0.48, 0), size, basis, Colliders.WALK_ONLY_LAYER if kind == "hedge" else 1)
		return
	var color := "#4b6352" if a.x + a.y > 0.0 else "#566567"
	var spans := maxi(1, ceili(length / 2.8))
	var span := length / spans
	for index in spans:
		var center := origin + basis.x * (span * (index + 0.5) - length * 0.5)
		var handle := colliders.add_box(center + Vector3.UP * height * 0.5, Vector3(span, height, 0.092), basis)
		var piece: int = details.breakables.register("fence", handle, Transform3D(basis, center))
		for y in [height * 0.30, height * 0.88]:
			details.part(center, Vector3(0, y, 0), Vector3(span, 0.055, 0.055), angle, color, 2, false, piece)
		var pickets := maxi(1, ceili(span / 0.34))
		for picket in pickets:
			var x := span * ((picket + 0.5) / pickets - 0.5)
			details.part(center, Vector3(x, height * 0.53, 0), Vector3(0.033, height * 0.92, 0.033), angle, color, 0, false, piece)
		details.part(center, Vector3(-span * 0.5, height * 0.50, 0), Vector3(0.072, height * 1.08, 0.072), angle, color, 2, false, piece)
		if index == spans - 1:
			details.part(center, Vector3(span * 0.5, height * 0.50, 0), Vector3(0.072, height * 1.08, 0.072), angle, color, 2, false, piece)

func add_sign(raw: Array, heading: float, width: float, kind: String, spacing: float, road_scale: float,
		details: Batches, colliders: Colliders, levels: Ground) -> void:
	if kind not in ["crossing", "stop", "give_way", "maxspeed", "BY5.38", "BY4.1.4"]:
		return
	var center := Vector3(raw[0] * spacing, 0, raw[1] * spacing)
	var approach := Basis(Vector3.UP, heading)
	var origin := center + approach * Vector3(width * road_scale * 0.5 + 0.70, 0, 1.85)
	origin.y = levels.sample(origin)
	var handle := colliders.add_trunk(origin + Vector3.UP * 1.33, 0.045, 2.66)
	var piece: int = details.breakables.register("sign", handle, Transform3D(approach, origin))
	details.part(origin, Vector3(0, 1.31, 0), Vector3(0.075, 2.66, 0.075), heading, "#777973", 2, false, piece)
	var face := Transform3D(Basis(Vector3.UP, heading + PI), origin + Vector3.UP * 2.48 - approach.z * 0.052)
	if not signs.has(kind):
		signs[kind] = []
	signs[kind].append([face, piece])

func render_faces(faces: Array, kind: String, breakables: Node3D) -> void:
	var drawing := ""
	match kind:
		"crossing":
			drawing = '<rect x="3" y="3" width="122" height="122" rx="5" fill="#2863a1" stroke="#e4e5df" stroke-width="5"/><path d="M64 19 L112 106 H16Z" fill="#f0eee6"/><path d="M37 97h10m7 0h10m7 0h10m7 0h10" stroke="#293332" stroke-width="4"/><circle cx="69" cy="49" r="6" fill="#293332"/><path d="m65 58-8 13-12 6m18-15 12 8 9-1M61 71l9 11 8 12m-18-22-8 10-8 10" fill="none" stroke="#293332" stroke-width="6" stroke-linecap="round"/>'
		"stop":
			drawing = '<path d="M42 4h44l38 38v44l-38 38H42L4 86V42Z" fill="#ab3138" stroke="#eae8df" stroke-width="5"/><path d="M43 51H25v13h18v13H25m23-26h18m-9 0v26m14-26h14v26H71Zm20 26V51h16v13H91" fill="none" stroke="#eee" stroke-width="4"/>'
		"give_way":
			drawing = '<path d="M8 22h112L64 119Z" fill="#efeadf" stroke="#ae363c" stroke-width="12" stroke-linejoin="round"/>'
		"maxspeed":
			drawing = '<circle cx="64" cy="64" r="55" fill="#ece8e0" stroke="#b03937" stroke-width="12"/><path d="M53 42 38 66h23m-8 17V42m16 3h20v38H69Z" fill="none" stroke="#343737" stroke-width="6"/>'
		"BY5.38":
			drawing = '<rect x="5" y="5" width="118" height="118" rx="4" fill="#2a62a2" stroke="#e9e6da" stroke-width="5"/><path d="M19 63V42l19-16 19 16v21Zm46 18 5-13h25l9 13v17H65Z" fill="#ece9e0"/><circle cx="78" cy="43" r="5" fill="#ece9e0"/><path d="M78 50v13m-7 12 7-12 6 10m-13-20 7 3 7-4" stroke="#ece9e0" stroke-width="4" fill="none"/>'
		_:
			drawing = '<circle cx="64" cy="64" r="57" fill="#2a62a2" stroke="#e9e6da" stroke-width="5"/><path d="M56 91V37m0 0-16 16m16-16 16 16M56 92c0-22 10-27 39-27m0 0-13-13m13 13-13 13" fill="none" stroke="#eeeae2" stroke-width="10"/>'
	var image := Image.new()
	image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128">' + drawing + '</svg>')
	image.generate_mipmaps()
	var paint := ShaderMaterial.new()
	paint.shader = SignPaint
	paint.set_shader_parameter("sign_art", ImageTexture.create_from_image(image))
	var quad := QuadMesh.new()
	quad.size = Vector2(0.63, 0.63)
	quad.material = paint
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = quad
	batch.instance_count = faces.size()
	for index in faces.size():
		batch.set_instance_transform(index, faces[index][0])
		breakables.paint(faces[index][1], batch, index, faces[index][0])
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = batch
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
