extends RefCounted

# Both frames share the traffic chassis, tire contacts and rider anchor.
static func build(car: Node3D) -> void:
	var trail:bool=car.style==car.Style.SCRAMBLER
	var trim=car.finish(Color("#252b31"),0.25,0.42)
	var rubber=car.finish(Color("#17181b"))
	var steel=car.finish(Color("#b1bbc1"),0.74,0.3)
	car.paint=car.finish(car.paint_color,0.32,0.23)
	car.head_lights=car.finish(Color("#fcf4da"))
	car.rear_lights=car.finish(Color("#a31713"))
	for mat in [car.head_lights,car.rear_lights]:
		mat.emission_enabled=true
		mat.emission=mat.albedo_color
		mat.emission_energy_multiplier=0.46
	for z in [-0.76,0.76]:
		car.wheel(Vector3(0,0.296,z),z<0,rubber,steel,trim)
	var tank:=SphereMesh.new()
	tank.radial_segments=12
	tank.rings=6
	car.mesh_part(car,tank,Vector3(0,0.79,-0.23),car.paint).scale=Vector3(0.43,0.19,0.59)
	car.box(car,Vector3(0,0.67,0.26),Vector3(0.32,0.1,0.55),rubber)
	car.box(car,Vector3(0,0.68,0.61),Vector3(0.27,0.13,0.3),car.paint).rotation.x=-0.16
	car.box(car,Vector3(0,0.69,0.77),Vector3(0.21,0.056,0.05),car.rear_lights)
	car.box(car,Vector3(0,0.45,0),Vector3(0.34,0.33,0.41),trim)
	for i in 5:car.box(car,Vector3(0,0.44+i*0.04,-0.045),Vector3(0.36,0.016,0.27),steel)
	car.box(car,Vector3(0,0.275,0.06),Vector3(0.54,0.03,0.07),trim)
	for s in [-1,1]:
		car.beam(car,Vector3(0.135*s,0.296,0.76),Vector3(0.135*s,0.38,0.04),0.042,0.08,trim)
		car.beam(car,Vector3(0.137*s,0.33,0.63),Vector3(0.137*s,0.68,0.45),0.052,0.052,steel)
		car.beam(car,Vector3(0.126*s,0.31,0.02),Vector3(0.126*s,0.84,-0.45),0.052,0.052,car.paint)
		car.beam(car,Vector3(0.13*s,0.296,-0.76),Vector3(0.13*s,1.02,-0.47),0.049,0.054,steel)
		if not trail:
			car.box(car,Vector3(0.17*s,0.57,-0.21),Vector3(0.07,0.33,0.29),car.paint).rotation.x=-0.44
	car.beam(car,Vector3(0.2,0.27,-0.15),Vector3(0.2,0.43,0.71),0.084,0.095,steel)
	car.box(car,Vector3(0,0.71 if trail else 0.61,-0.8),Vector3(0.24,0.042,0.36),car.paint)
	var bars:=Node3D.new()
	car.steering_wheel=bars
	car.add_child(bars)
	bars.position=Vector3(0,1.03,-0.46)
	car.box(bars,Vector3.ZERO,Vector3(0.72,0.038,0.04),trim)
	for s in [-1,1]:
		car.beam(bars,Vector3(s*0.24,0,0),Vector3(s*0.35,0.15,-0.035),0.017,0.017,steel)
		car.box(bars,Vector3(s*0.35,0.15,-0.035),Vector3(0.125,0.076,0.035),trim)
	if trail:
		for i in 2:
			var lamp:=CylinderMesh.new()
			lamp.top_radius=0.107 if i else 0.129
			lamp.bottom_radius=lamp.top_radius
			lamp.radial_segments=14
			lamp.height=0.04 if i else 0.146
			car.mesh_part(bars,lamp,Vector3(0,-0.075,-0.127-0.078*i),car.head_lights if i else steel).rotation.x=PI*0.5
		for s in [-1,1]:
			car.box(car,Vector3(s*0.229,0.6,0.53),Vector3(0.16,0.27,0.37),trim)
			car.box(car,Vector3(s*0.229,0.735,0.53),Vector3(0.168,0.027,0.38),steel)
			car.box(car,Vector3(s*0.229,0.64,0.72),Vector3(0.124,0.026,0.014),car.rear_lights)
	else:
		car.box(bars,Vector3(0,-0.075,-0.124),Vector3(0.29,0.26,0.16),car.paint).rotation.x=0.28
		for s in [-1,1]:
			car.box(bars,Vector3(s*0.079,-0.08,-0.218),Vector3(0.128,0.064,0.06),car.head_lights).rotation.z=s*0.23
			car.beam(car,Vector3(s*0.193,0.70,-0.31),Vector3(s*0.193,0.57,-0.05),0.032,0.01,steel)
	if not trail:
		car.box(bars,Vector3(0,0.084,-0.09),Vector3(0.28,0.18,0.035),trim).rotation.x=0.48

# At rest a bike's shadow is mostly hidden by its frame, but an airborne
# bike needs the two wheels and stepped silhouette. Batch both models once.
static var silhouette: ArrayMesh
static func shadow_mesh() -> ArrayMesh:
	if not silhouette:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var tire := CylinderMesh.new()
		tire.top_radius = 0.29
		tire.bottom_radius = 0.29
		tire.height = 0.18
		tire.radial_segments = 10
		for z in [-0.76, 0.76]:
			surface.append_from(tire, 0, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0, 0.296, z)))
		var cube := BoxMesh.new()
		for part in [[Vector3(0, 0.54, 0), Vector3(0.35, 0.46, 0.94)],
				[Vector3(0, 0.68, 0.5), Vector3(0.32, 0.13, 0.54)],
				[Vector3(0, 0.68, -0.57), Vector3(0.29, 0.64, 0.23)],
				[Vector3(0, 1.03, -0.46), Vector3(0.72, 0.05, 0.06)]]:
			surface.append_from(cube, 0, Transform3D(Basis.from_scale(part[1]), part[0]))
		silhouette = surface.commit()
	return silhouette
