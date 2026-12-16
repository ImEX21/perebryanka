extends Node3D

const GroundLevels = preload("res://ground_levels.gd")
const HALF_GAUGE := 0.63
const HEIGHT := 0.09
const WALK_LAYER := preload("res://detail_colliders.gd").WALK_ONLY_LAYER
const SECTOR_SIZE := 160.0

# Flange, web and bevelled head, wound counterclockwise in the cross-section.
const PROFILE := [
	Vector2(-0.065, 0.0), Vector2(0.065, 0.0), Vector2(0.065, 0.012),
	Vector2(0.019, 0.022), Vector2(0.015, 0.056), Vector2(0.036, 0.067),
	Vector2(0.039, 0.082), Vector2(0.031, HEIGHT), Vector2(-0.031, HEIGHT),
	Vector2(-0.039, 0.082), Vector2(-0.036, 0.067), Vector2(-0.015, 0.056),
	Vector2(-0.019, 0.022), Vector2(-0.065, 0.012)
]
# The wider shoulders are walkable and meet the same height as the steel crown.
const WALK_PROFILE := [
	Vector2(0.174, -GroundLevels.TRAM_BED), Vector2(0.037, HEIGHT),
	Vector2(-0.037, HEIGHT), Vector2(-0.174, -GroundLevels.TRAM_BED)
]

func build(raw_tracks: Array, spacing: float) -> void:
	var sectors: Dictionary = {}
	for raw in raw_tracks:
		var track := PackedVector2Array()
		for point in raw:
			var next := Vector2(point[0], point[1]) * spacing
			if not track.is_empty():
				var last := track[-1]
				var length := last.distance_to(next)
				if length < 0.01:
					continue
				var count := ceili(length / 36.0)
				for index in range(1, count):
					track.append(last.lerp(next, float(index) / count))
			track.append(next)
		if track.size() < 2:
			continue
		var normals := track_normals(track)
		for index in range(track.size() - 1):
			var a := track[index]
			var b := track[index + 1]
			var center := (a + b) * 0.5
			var sector := Vector2i(floori(center.x / SECTOR_SIZE), floori(center.y / SECTOR_SIZE))
			if not sectors.has(sector):
				sectors[sector] = [begin(), begin(), PackedVector3Array()]
			var section: Array = sectors[sector]
			for side in [-HALF_GAUGE, HALF_GAUGE]:
				add_segment(section, a, b, normals[index], normals[index + 1], side)
				if index == 0:
					cap(section[0], a, normals[index], side, false)
				if index == track.size() - 2:
					cap(section[0], b, normals[index + 1], side, true)
	var body_metal := metal("#585753", 0.54, 0.63)
	var head_metal := metal("#a1a8aa", 0.53, 0.34)
	for section in sectors.values():
		attach(section[0], body_metal)
		attach(section[1], head_metal)
		if not section[2].is_empty():
			var shape := ConcavePolygonShape3D.new()
			shape.set_faces(section[2])
			var collider := CollisionShape3D.new()
			collider.shape = shape
			var body := StaticBody3D.new()
			body.collision_layer = WALK_LAYER
			body.add_child(collider)
			add_child(body)

func track_normals(track: PackedVector2Array) -> PackedVector2Array:
	var result := PackedVector2Array()
	for index in track.size():
		var point := track[index]
		var incoming := (point - track[index-1]).normalized() if index > 0 else Vector2.ZERO
		var outgoing := (track[index+1] - point).normalized() if index + 1 < track.size() else Vector2.ZERO
		var normal := (incoming + outgoing).normalized().orthogonal()
		if outgoing != Vector2.ZERO:
			var cosine := normal.dot(outgoing.orthogonal())
			normal = normal / cosine if cosine > 0.5 else outgoing.orthogonal()
		result.append(normal)
	return result

func section_point(center: Vector2, across: Vector2, offset: float, point: Vector2) -> Vector3:
	var position := center + across * (offset + point.x)
	return Vector3(position.x, GroundLevels.TRAM_BED + point.y, position.y)

func add_segment(section: Array, a: Vector2, b: Vector2, n_a: Vector2, n_b: Vector2, offset: float) -> void:
	for index in range(1, PROFILE.size()):
		var left: Vector2 = PROFILE[index]
		var right: Vector2 = PROFILE[(index + 1) % PROFILE.size()]
		var surface: SurfaceTool = section[1] if index >= 6 and index <= 8 else section[0]
		draw_quad(surface, section_point(a, n_a, offset, left), section_point(b, n_b, offset, left),
				section_point(b, n_b, offset, right), section_point(a, n_a, offset, right))
	var faces: PackedVector3Array = section[2]
	for index in range(WALK_PROFILE.size() - 1):
		var left: Vector2 = WALK_PROFILE[index]
		var right: Vector2 = WALK_PROFILE[index + 1]
		var a0 := section_point(a, n_a, offset, left)
		var b0 := section_point(b, n_b, offset, left)
		var b1 := section_point(b, n_b, offset, right)
		var a1 := section_point(a, n_a, offset, right)
		faces.append_array(PackedVector3Array([a0, b0, b1, a0, b1, a1]))
	section[2] = faces

func cap(surface: SurfaceTool, position: Vector2, across: Vector2, offset: float, reverse: bool) -> void:
	var indices := Geometry2D.triangulate_polygon(PackedVector2Array(PROFILE))
	for index in range(0, indices.size(), 3):
		var a := section_point(position, across, offset, PROFILE[indices[index]])
		var b := section_point(position, across, offset, PROFILE[indices[index + 1]])
		var c := section_point(position, across, offset, PROFILE[indices[index + 2]])
		draw_triangle(surface, a, c if reverse else b, b if reverse else c)

func draw_quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	draw_triangle(surface, a, b, c)
	draw_triangle(surface, a, c, d)

func draw_triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var normal := (c - a).cross(b - a).normalized()
	for point in [a, b, c]:
		surface.set_normal(normal)
		surface.add_vertex(point)

func begin() -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	return surface

func attach(surface: SurfaceTool, finish: Material) -> void:
	surface.index()
	var mesh := surface.commit()
	if mesh.get_surface_count() > 0:
		var instance := MeshInstance3D.new()
		instance.mesh = mesh
		instance.material_override = finish
		add_child(instance)

func metal(color: String, metallic: float, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(color)
	material.metallic = metallic
	material.roughness = roughness
	return material
