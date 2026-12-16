extends Node3D

const Ground = preload("res://ground.gdshader")
const Batches = preload("res://street_details.gd")
const Colliders = preload("res://detail_colliders.gd")
const GroundLevels = preload("res://ground_levels.gd")
const AWNINGS := ["#866348", "#3b665b", "#78504d", "#506c7e", "#7c7751"]
const GOODS := ["#bd533d", "#b8a14b", "#6d874c", "#cb813d", "#836a75"]
const ROW_NAMES := ["ОВОЩИ", "ФРУКТЫ", "МЁД", "ЗЕЛЕНЬ", "СУХОФРУКТЫ"]
var seller_points:Array[Dictionary]=[]
var entrance := Vector3.ZERO

func build(data: Dictionary, spacing: float, details: Batches, colliders: Colliders, levels: GroundLevels) -> void:
	var rows: Array = data.get("market_stalls", [])
	for index in rows.size():
		build_row(rows[index], index, spacing, details, colliders, levels)
	var store: Array = data.get("store", [])
	if store.size() >= 3:
		build_store(store, spacing, details, colliders, levels)
	if not rows.is_empty():
		build_gateway(spacing, details, colliders, levels)

func build_gateway(spacing: float, details: Batches, colliders: Colliders, levels: GroundLevels) -> void:
	var origin := Vector3(99.0 * spacing, 0.0, -11.7 * spacing)
	origin.y = levels.sample(origin)
	entrance = origin
	add_paving(Vector3(origin.x, GroundLevels.MARKET_ENTRANCE, origin.z + 3.2), Vector2(4.43, 13.8), 0.0)
	var panel := Vector3(4.70, 0.82, 0.18)
	details.part(origin, Vector3.UP * 2.85, panel, 0.0, "#29483e", 2)
	for side in [-1, 1]:
		var x: float = side * 2.19
		details.part(origin, Vector3(x, 1.46, 0), Vector3(0.15, 2.98, 0.15), 0.0, "#424c45")
		details.part(origin, Vector3(x, 0.115, 0), Vector3(0.34, 0.25, 0.34), 0.0, "#8f8c7c")
		colliders.add_box(origin + Vector3(x, 1.45, 0), Vector3(0.17, 2.96, 0.17))
		details.part(origin, Vector3(0, 3.23, side * 0.095), Vector3(4.62, 0.035, 0.025), 0.0, "#ac9665")
		details.part(origin, Vector3(0, 2.47, side * 0.095), Vector3(4.62, 0.035, 0.025), 0.0, "#ac9665")
		var facing := 0.0 if side == 1 else PI
		sign_text(origin, Vector3(0, 2.99, 0.103), facing, "РЫНОК", 0.0065)
		sign_text(origin, Vector3(0, 2.66, 0.103), facing, "П Е Р Е Б Р Я Н К А", 0.0055)

func build_row(raw: Array, index: int, spacing: float, details: Batches, colliders: Colliders,
		levels: GroundLevels) -> void:
	var ring := PackedVector2Array()
	for point in raw:
		ring.append(Vector2(point[0], point[1]) * spacing)
	var run := Vector2.RIGHT
	var longest := 0.0
	for i in ring.size():
		var edge := ring[(i + 1) % ring.size()] - ring[i]
		if edge.length_squared() > longest:
			longest = edge.length_squared()
			run = edge.normalized()
	var across := Vector2(-run.y, run.x)
	var low := Vector2(INF, INF)
	var high := -low
	for point in ring:
		var local := Vector2(point.dot(run), point.dot(across))
		low = low.min(local)
		high = high.max(local)
	var extent := high - low
	var middle := run * (low.x + high.x) * 0.5 + across * (low.y + high.y) * 0.5
	var angle := atan2(across.x, across.y)
	var basis := Basis(Vector3.UP, angle)
	var origin := Vector3(middle.x, 0, middle.y)
	origin.y = levels.sample(origin)
	var roof_size := Vector3(extent.x, 0.12, extent.y)
	details.part(origin, Vector3.UP * 2.63, roof_size, angle, "#6b777a", 2)
	colliders.add_box(origin + Vector3.UP * 2.63, roof_size, basis)
	var color: String = AWNINGS[index % AWNINGS.size()]
	for side in [-1, 1]:
		var front: float = side * extent.y * 0.5
		details.part(origin, Vector3(0, 2.48, front), Vector3(extent.x, 0.29, 0.095), angle, color, 3)
		for rib in range(maxi(1, floori(extent.x / 0.42))):
			var x := rib * 0.42 - extent.x * 0.5 + 0.22
			details.part(origin, Vector3(x, 2.49, front + side * 0.055), Vector3(0.13, 0.24, 0.016), angle, "#c4b89e", 3)
	var stalls := maxi(1, roundi(extent.x / 2.55))
	var bay := extent.x / stalls
	for post in stalls + 1:
		var x := clampf(post * bay - extent.x * 0.5, -extent.x * 0.5 + 0.12, extent.x * 0.5 - 0.12)
		for side in [-1, 1]:
			var offset := Vector3(x, 1.28, side * maxf(0.20, extent.y * 0.5 - 0.14))
			var size := Vector3(0.08, 2.66, 0.08)
			details.part(origin, offset, size, angle, "#4b5555")
			colliders.add_box(origin + basis * offset, size, basis)
	for stall in stalls:
		var x := (stall + 0.5) * bay - extent.x * 0.5
		if stall%3==0:
			seller_points.append({"position":origin+basis*Vector3(x,0,maxf(0.83,extent.y*0.5-0.3)),"yaw":angle})
		var width := bay - 0.29
		var offset := Vector3(x, 0.47, 0)
		var size := Vector3(width, 0.94, minf(0.87, extent.y * 0.61))
		details.part(origin, offset, size, angle, "#77634d", 1)
		colliders.add_box(origin + basis * Vector3(x, 0.495, 0), Vector3(width + 0.06, 0.99, size.z + 0.06), basis)
		for side in [-1,1]:
			var front: float = side*(size.z*0.5+0.013)
			details.part(origin, Vector3(x, 0.68, front), Vector3(width,0.28,0.024), angle, color)
			for j in 3:
				details.part(origin,Vector3(x+(j-1)*width*0.27,0.69,front+side*0.015),Vector3(width*0.15,0.105,0.014),angle,"#f1deb3")
			details.part(origin, Vector3(x, 0.12, front), Vector3(width,0.08,0.025), angle, "#493d32")
		details.part(origin, Vector3(x, 0.94, 0), Vector3(width + 0.06, 0.105, size.z + 0.06), angle, "#a29373", 1)
		for crate in 3:
			var crate_x := x + (crate - 1) * width * 0.27
			details.part(origin, Vector3(crate_x, 1.07, 0.0), Vector3(width * 0.23, 0.16, size.z * 0.56), angle, "#a58156", 1)
			for piece in 9:
				var fruit_x := crate_x + (piece % 3 - 1) * width * 0.062
				var fruit_z := (floorf(piece / 3.0) - 1.0) * 0.104
				var fruit_color: String = GOODS[(index + crate) % GOODS.size()]
				details.part(origin, Vector3(fruit_x, 1.185 + (piece % 2) * 0.006, fruit_z), Vector3(0.085, 0.080, 0.085), angle, fruit_color, 0, true)
	var plate := Vector3(0, 2.50, extent.y * 0.5 + 0.075)
	details.part(origin, plate, Vector3(1.68, 0.26, 0.026), angle, "#354340", 2)
	sign_text(origin, plate + Vector3(0, 0, 0.019), angle, ROW_NAMES[index % ROW_NAMES.size()], 0.0042)

func build_store(raw: Array, spacing: float, details: Batches, colliders: Colliders, levels: GroundLevels) -> void:
	var ring := PackedVector2Array()
	for point in raw:
		ring.append(Vector2(point[0], point[1]) * spacing)
	if Geometry2D.is_polygon_clockwise(ring):
		ring.reverse()
	var focus := Vector2(137, -11) * spacing
	var nearest := INF
	var a := Vector2.ZERO
	var b := Vector2.ZERO
	for i in ring.size():
		var start := ring[i]
		var end := ring[(i + 1) % ring.size()]
		if start.distance_to(end) < 9.0:
			continue
		var normal := (end - start).orthogonal().normalized()
		var middle := (start + end) * 0.5
		if normal.dot(focus - middle) <= 0:
			continue
		var distance := middle.distance_squared_to(focus)
		if distance < nearest:
			nearest = distance
			a = start
			b = end
	if nearest == INF:
		return
	var middle := (a + b) * 0.5
	var outward := (b - a).orthogonal().normalized()
	var origin := Vector3(middle.x, 0, middle.y)
	origin.y = levels.sample(origin + Vector3(outward.x, 0, outward.y) * 0.5)
	var angle := atan2(outward.x, outward.y)
	var width := minf(17.0, a.distance_to(b) - 0.3)
	var basis := Basis(Vector3.UP, angle)
	add_paving(Vector3(origin.x, GroundLevels.MARKET_ENTRANCE, origin.z) + basis * Vector3(0, 0, 1.97), Vector2(width + 0.65, 4.0), angle)
	for side in [-1, 1]:
		var x: float = side * (width * 0.5 - 0.62)
		var planter := Vector3(x, 0.27, 2.66)
		var planter_size := Vector3(0.78, 0.46, 0.67)
		details.part(origin, planter, planter_size, angle, "#817b6e")
		details.part(origin, planter + Vector3.UP * 0.25, Vector3(0.67, 0.10, 0.54), angle, "#52674c")
		colliders.add_box(origin + basis * planter, planter_size, basis)
	details.part(origin, Vector3(0, 1.56, 0.076), Vector3(width, 2.94, 0.19), angle, "#3e4d4e")
	details.part(origin, Vector3(0, 2.94, 0.58), Vector3(width + 0.2, 0.18, 1.35), angle, "#4c7264")
	details.part(origin, Vector3(0, 2.61, 0.2), Vector3(width, 0.49, 0.14), angle, "#446757")
	details.part(origin, Vector3(0, 0.08, 0.42), Vector3(width, 0.16, 1.02), angle, "#8b857a")
	colliders.add_box(origin + Basis(Vector3.UP, angle) * Vector3(0, 0.08, 0.42), Vector3(width, 0.16, 1.02), Basis(Vector3.UP, angle))
	var bays := maxi(4, floori(width / 1.55))
	var bay := width / bays
	for index in bays:
		var x := (index + 0.5) * bay - width * 0.5
		var glass := "#556e74" if index % 3 == 1 else "#637777"
		details.part(origin, Vector3(x, 1.28, 0.186), Vector3(bay - 0.11, 2.05, 0.055), angle, glass)
		details.part(origin, Vector3(x, 1.78, 0.22), Vector3(bay - 0.08, 0.044, 0.035), angle, "#b3bab1")
		details.part(origin, Vector3(x - bay * 0.48, 1.27, 0.234), Vector3(0.045, 2.08, 0.045), angle, "#a7aca2")
		if index % 3 == 0:
			details.part(origin, Vector3(x, 0.87, 0.23), Vector3(bay * 0.68, 0.45, 0.025), angle, "#9f7d55")
	sign_text(origin, Vector3(0, 2.60, 0.28), angle, "УНИВЕРСАМ  «ПЕРЕБРЯНКА»", 0.008)

func add_paving(at: Vector3, size: Vector2, angle: float) -> void:
	var apron := PlaneMesh.new()
	apron.size = size
	var stone := ShaderMaterial.new()
	stone.shader = Ground
	stone.set_shader_parameter("base_color", Color("#9c9285"))
	stone.set_shader_parameter("pattern", 3)
	stone.set_shader_parameter("depth_layer", GroundLevels.MARKET_ENTRANCE / GroundLevels.STEP)
	apron.material = stone
	var instance := MeshInstance3D.new()
	instance.mesh = apron
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	instance.position = at
	instance.rotation.y = angle

func sign_text(origin: Vector3, offset: Vector3, angle: float, caption: String, scale: float) -> void:
	var sign := Label3D.new()
	sign.text = caption
	sign.font_size = 48
	sign.outline_size = 4
	sign.pixel_size = scale
	sign.modulate = Color("#f5ecda")
	sign.outline_modulate = Color("#35443c")
	add_child(sign)
	sign.position = origin + Basis(Vector3.UP, angle) * offset
	sign.rotation.y = angle
