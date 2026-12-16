extends RefCounted

const Batches = preload("res://street_details.gd")
const Colliders = preload("res://detail_colliders.gd")
const Ground = preload("res://ground_levels.gd")
const CENTER := Vector3(111.52, 0.0, -110.84)
const HALF := Vector2(2.20, 4.50)

static func build(details: Batches, colliders: Colliders) -> void:
	var approach := CENTER + Vector3(-0.34, Ground.MARKET_ENTRANCE, 5.70)
	details.part(approach, Vector3(0, -0.018, 0), Vector3(3.65, 0.036, 2.45), 0.0, "#a69d8a")
	var side_path := CENTER + Vector3(3.16, Ground.MARKET_ENTRANCE, 6.15)
	details.part(side_path, Vector3(0, -0.018, 0), Vector3(6.45, 0.036, 1.64), 0.0, "#a69d8a")
	var landing := Vector3(0, -2.19, -2.95)
	solid(details, colliders, landing, Vector3(4.38, 0.26, 3.10), "#928b80")
	solid(details, colliders, Vector3(0, -1.08, -4.48), Vector3(4.42, 2.50, 0.25), "#817e75")
	for side in [-1, 1]:
		var side_x: float = side * HALF.x
		solid(details, colliders, Vector3(side_x, -1.00, -0.20), Vector3(0.28, 2.99, 8.65), "#aaa392")
		details.part(CENTER, Vector3(side_x, 0.52, -0.18), Vector3(0.35, 0.12, 8.82), 0.0, "#777970")
		for post in 3:
			var z: float = -3.1 + post * 3.5
			solid(details, colliders, Vector3(side_x, 1.67, z), Vector3(0.105, 2.28, 0.12), "#4c6261")
		details.part(CENTER, Vector3(side_x, 2.72, -0.24), Vector3(0.12, 0.18, 8.96), 0.0, "#506461", 2)
		for module in 5:
			var z := -3.52 + module * 1.62
			details.part(CENTER, Vector3(side_x, 1.32, z), Vector3(0.068, 1.45, 1.55), 0.0, "#739496", 4)
		details.part(CENTER, Vector3(side_x, -0.72, -2.79), Vector3(0.32, 0.11, 1.52), 0.0, "#e2d7bd")
	details.part(CENTER, Vector3(0, 2.84, -0.20), Vector3(4.83, 0.20, 9.1), 0.0, "#647a78", 2)
	colliders.add_box(CENTER + Vector3(0, 2.84, -0.20), Vector3(4.83, 0.20, 9.1))
	details.part(CENTER, Vector3(0, 2.35, 4.35), Vector3(4.38, 0.49, 0.20), 0.0, "#314f53")
	details.world_label(CENTER + Vector3(0.34, 2.35, 4.465), 0, "МЕТРО  ·  ПЕРЕБРЯНКА", 0.0061, 130.0)
	details.part(CENTER, Vector3(-1.69, 2.35, 4.48), Vector3(0.40, 0.36, 0.035), 0.0, "#a23f46")
	details.world_label(CENTER + Vector3(-1.69, 2.35, 4.503), 0, "М", 0.0060, 100.0)
	details.part(CENTER, Vector3(0, -1.14, -4.337), Vector3(2.90, 1.81, 0.13), 0.0, "#465654", 2)
	for side in [-1, 1]:
		var x: float = side * 0.69
		details.part(CENTER, Vector3(x, -1.14, -4.259), Vector3(1.26, 1.69, 0.04), 0.0, "#536c6e")
		details.part(CENTER, Vector3(x, -0.66, -4.226), Vector3(1.16, 0.55, 0.027), 0.0, "#788c89")
		details.part(CENTER, Vector3(x * 0.29, -1.15, -4.206), Vector3(0.055, 0.28, 0.05), 0.0, "#b3b7a7", 2)
	details.part(CENTER, Vector3(0, 0.075, -4.30), Vector3(3.56, 0.36, 0.095), 0.0, "#354d50")
	details.world_label(CENTER + Vector3(0, 0.075, -4.245), 0, "ПЕРЕБРЯНКА", 0.008, 35.0)
	details.world_label(CENTER + Vector3(0, -0.37, -4.220), 0, "ВЕСТИБЮЛЬ  ·  ВЫХОД НА ПЛЕХАНОВО", 0.0025, 25.0)
	for row in range(5):
		for side in [-1, 1]:
			var x: float = side * 2.052
			var z := -3.9 + row * 1.0
			details.part(CENTER, Vector3(x, -0.38 + maxf(0.0, z) * 0.16, z), Vector3(0.04, 0.23, 0.985), 0.0, "#667b74")
	for z in [-2.9, 0.0, 2.9]:
		details.part(CENTER, Vector3(0, 2.695, z), Vector3(1.10, 0.095, 0.19), 0.0, "#ddd8b9")
	var steps := 13
	var run := 6.0
	var drop := 2.06
	var start := 4.50
	for index in steps:
		var tread := run / steps
		var y := -drop * (index + 1) / steps
		var z := start - (index + 0.5) * tread
		details.part(CENTER, Vector3(0, y - 0.09, z), Vector3(4.12, 0.18, tread + 0.005), 0.0, "#a39a8c")
		details.part(CENTER, Vector3(0, y - 0.018, z + tread * 0.34), Vector3(4.11, 0.036, 0.065), 0.0, "#68655e")
	# Continuous collision plane over the treads so walking up needs no jumping.
	var ramp_basis := Basis(Vector3.RIGHT, -atan2(drop, run))
	var ramp_top := CENTER + Vector3(0, -drop * 0.5, start - run * 0.5)
	colliders.add_box(ramp_top - ramp_basis.y * 0.08, Vector3(4.16, 0.16, Vector2(run, drop).length()), ramp_basis)

static func solid(details: Batches, colliders: Colliders, offset: Vector3, size: Vector3, color: String) -> void:
	details.part(CENTER, offset, size, 0.0, color)
	colliders.add_box(CENTER + offset, size)
