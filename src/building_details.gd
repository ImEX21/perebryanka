extends RefCounted

const Batches = preload("res://street_details.gd")
const Colliders = preload("res://detail_colliders.gd")
const DETAIL_RADIUS := 255.0

static func build(ring: PackedVector2Array, height: float, seed: int, spawn: Vector3,
		details: Batches, colliders: Colliders, mapped: Array, address: String, spacing: float) -> void:
	var closest := INF
	var longest := 0.0
	var entrance_edge := 0
	for index in ring.size():
		var a := ring[index]
		var b := ring[(index + 1) % ring.size()]
		var length := a.distance_to(b)
		if length > longest:
			longest = length
			entrance_edge = index
		var point := Geometry2D.get_closest_point_to_segment(Vector2(spawn.x, spawn.z), a, b)
		closest = minf(closest, point.distance_to(Vector2(spawn.x, spawn.z)))
	if not mapped.is_empty():
		mapped_entrances(ring, mapped, address, spacing, details, colliders)
	elif height >= 8.0 and longest >= 9.0:
		var a := ring[entrance_edge]
		var b := ring[(entrance_edge + 1) % ring.size()]
		var middle := (a + b) * 0.5
		var outward := (b - a).orthogonal().normalized()
		var origin := Vector3(middle.x, 0, middle.y)
		var angle := atan2(outward.x, outward.y)
		var count := maxi(1, floori(longest / 23.0))
		for slot in count:
			var x := longest * (float(slot + 1) / (count + 1) - 0.5)
			entrance(origin, x, angle, details, colliders, address if slot == 0 else "")
	if closest > DETAIL_RADIUS or height < 8.0:
		return
	for index in ring.size():
		var a := ring[index]
		var b := ring[(index + 1) % ring.size()]
		var edge := b - a
		var length := edge.length()
		if length < 1.0:
			continue
		var outward := edge.orthogonal() / length
		var angle := atan2(outward.x, outward.y)
		var origin := Vector3((a.x + b.x) * 0.5, 0, (a.y + b.y) * 0.5)
		details.part(origin, Vector3(0, 0.39, 0.05), Vector3(length, 0.78, 0.13), angle, "#66625b")
		var parapet_center := Vector3(0, height + 0.20, 0)
		var parapet_size := Vector3(length + 0.09, 0.42, 0.22)
		var basis := Basis(Vector3.UP, angle)
		details.part(origin, parapet_center, parapet_size, angle, "#7b7770")
		colliders.add_box(origin + basis * parapet_center, parapet_size, basis)
		if length >= 5.0:
			var columns := floori(length / 2.45)
			for column in range(1 + seed % 2, columns, 3):
				var x := length * 0.5 - (column + 0.5) * 2.45
				if absf(x) > length * 0.5 - 1.0:
					continue
				# Keep the first-floor windows clear above the entrances.
				for floor_number in range(1, floori(height / 3.0)):
					balcony(origin, x, floor_number * 3.0 + 0.63, angle, (seed + column / 3 + int(floor_number / 3.0)) % 3, details, colliders)
	var roof := Geometry2D.triangulate_polygon(ring)
	var biggest := 0.0
	var center := Vector2.ZERO
	for index in range(0, roof.size(), 3):
		var a := ring[roof[index]]
		var b := ring[roof[index + 1]]
		var c := ring[roof[index + 2]]
		var area := absf((b - a).cross(c - a))
		if area > biggest:
			biggest = area
			center = (a + b + c) / 3.0
	if biggest > 20.0:
		for index in ring.size():
			var edge_point := Geometry2D.get_closest_point_to_segment(center, ring[index], ring[(index + 1) % ring.size()])
			if center.distance_to(edge_point) < 2.0:
				return
		var shed_center := Vector3(center.x, height + 0.68, center.y)
		var shed_size := Vector3(2.6, 1.36, 2.2)
		details.part(shed_center, Vector3.ZERO, shed_size, 0.0, "#817d74")
		details.part(shed_center, Vector3(0, 0.69, 0), Vector3(2.78, 0.12, 2.36), 0.0, "#55534f")
		colliders.add_box(shed_center, shed_size)

static func balcony(origin: Vector3, x: float, y: float, angle: float, style: int, details: Batches, colliders: Colliders) -> void:
	var basis := Basis(Vector3.UP, angle)
	var slab := Vector3(x, y, 0.34)
	var slab_size := Vector3(1.82, 0.18, 0.78)
	details.part(origin, slab, slab_size, angle, "#807b73")
	colliders.add_box(origin + basis * slab, slab_size, basis)
	var rail_center := Vector3(x, y + 0.56, 0.70)
	var rail_size := Vector3(1.72, 0.89, 0.06)
	colliders.add_box(origin + basis * rail_center, rail_size, basis)
	if style == 2:
		for bar in range(-4, 5):
			details.part(origin, Vector3(x + bar * 0.19, y + 0.55, 0.70), Vector3(0.035, 0.89, 0.04), angle, "#66605a")
	else:
		var panel_color := "#a76346" if style == 0 else "#918a7b"
		for panel in [-1, 1]:
			details.part(origin, Vector3(x + panel * 0.42, y + 0.46, 0.70), Vector3(0.82, 0.70, 0.06), angle, panel_color)
		if style == 1:
			for pane in [-1, 0, 1]:
				details.part(origin, Vector3(x + pane * 0.54, y + 1.31, 0.68), Vector3(0.492, 0.95, 0.045), angle, "#576b71")
			for divider in [-1.5, -0.5, 0.5, 1.5]:
				details.part(origin, Vector3(x + divider * 0.54, y + 1.31, 0.72), Vector3(0.055, 0.98, 0.045), angle, "#b9b5a7")
			details.part(origin, Vector3(x, y + 1.80, 0.69), Vector3(1.73, 0.075, 0.10), angle, "#a7a497")
	details.part(origin, Vector3(x, y + 1.01, 0.70), Vector3(1.76, 0.055, 0.08), angle, "#696660")
	for side in [-1, 1]:
		details.part(origin, Vector3(x + side * 0.86, y + 0.57, 0.39), Vector3(0.065, 0.92, 0.69), angle, "#79756c")

static func mapped_entrances(ring: PackedVector2Array, entries: Array, address: String, spacing: float,
		details: Batches, colliders: Colliders) -> void:
	for index in entries.size():
		var entry: Array = entries[index]
		var point := Vector2(entry[0][0], entry[0][1]) * spacing
		var normal := Vector2.ZERO
		var nearest := INF
		for edge in ring.size():
			var a := ring[edge]
			var b := ring[(edge + 1) % ring.size()]
			var direction := b - a
			if direction.length() < 0.05:
				continue
			var distance := point.distance_squared_to(Geometry2D.get_closest_point_to_segment(point, a, b))
			if distance < nearest:
				nearest = distance
				normal = direction.orthogonal().normalized()
		if normal != Vector2.ZERO:
			var caption: String = address if index == 0 and not address.is_empty() else str(entry[1])
			entrance(Vector3(point.x, 0, point.y), 0.0, atan2(normal.x, normal.y), details, colliders, caption)

static func entrance(origin: Vector3, x: float, angle: float, details: Batches, colliders: Colliders,
		caption: String) -> void:
	var basis := Basis(Vector3.UP, angle)
	details.part(origin, Vector3(x, 1.17, 0.05), Vector3(1.39, 2.30, 0.14), angle, "#5d5750")
	var door_center := Vector3(x, 1.15, 0.14)
	var door_size := Vector3(1.14, 2.04, 0.10)
	details.part(origin, door_center, door_size, angle, "#384a49")
	colliders.add_box(origin + basis * door_center, Vector3(1.23, 2.10, 0.11), basis)
	details.part(origin, Vector3(x, 1.68, 0.205), Vector3(0.70, 0.43, 0.025), angle, "#617475")
	var canopy := Vector3(x, 2.42, 0.51)
	var canopy_size := Vector3(1.84, 0.16, 1.32)
	details.part(origin, canopy, canopy_size, angle, "#91887c")
	colliders.add_box(origin + basis * canopy, canopy_size, basis)
	details.part(origin, Vector3(x, 0.04, 0.53), Vector3(1.74, 0.08, 1.03), angle, "#86827b")
	details.part(origin, Vector3(x, 0.106, 0.31), Vector3(1.64, 0.064, 0.59), angle, "#979287")
	var slope := Basis(Vector3.RIGHT, atan2(0.156, 1.05))
	var ramp := Vector3(x, 0.139, 0) - slope.y * 0.055 + slope.z * 0.53
	colliders.add_box(origin + basis * ramp, Vector3(1.64, 0.11, 1.07), basis * slope)

	if not caption.is_empty():
		details.part(origin, Vector3(x + 0.74, 2.08, 0.14), Vector3(0.42, 0.24, 0.10), angle, "#3b5770")
		details.world_label(origin + basis * Vector3(x + 0.74, 2.08, 0.204), angle, caption, 0.0026, 24.0)
	details.part(origin, Vector3(x + 0.82, 0.6, 0.62), Vector3(0.048, 0.93, 0.052), angle, "#555b56", 2)
	details.part(origin, Vector3(x + 0.82, 1.05, 0.61), Vector3(0.048, 0.055, 0.75), angle, "#555b56", 2)
	colliders.add_box(origin + basis * Vector3(x + 0.82, 0.59, 0.61), Vector3(0.073, 0.98, 0.75), basis)