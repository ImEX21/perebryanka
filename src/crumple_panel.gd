extends MeshInstance3D

var corners := PackedVector3Array()
var dent_direction := Vector3.ZERO
var depth := 0.0
var inset := Vector3.ZERO

func build(points: PackedVector3Array, direction: Vector3, max_depth: float, finish: Material, thickness := 0.0) -> void:
	corners = points
	dent_direction = direction
	depth = max_depth
	inset = direction * thickness
	material_override = finish
	crumple(0.0)

var strikes:Array[Vector3]=[]
var last_amount:=0.0

func crumple(amount: float,hit:=Vector3.INF) -> void:
	if amount>last_amount:
		var u:=corners[1]-corners[0]
		var v:=corners[3]-corners[0]
		var p:=hit-corners[0] if hit.is_finite() else (u+v)*0.5
		strikes.append(Vector3(clampf(p.dot(u)/u.length_squared(),0.16,0.84),clampf(p.dot(v)/v.length_squared(),0.2,0.8),amount-last_amount))
		last_amount=amount
	elif mesh!=null:return
	if amount>0.0:
		if not material_override.vertex_color_use_as_albedo:
			material_override=material_override.duplicate()
			material_override.vertex_color_use_as_albedo=true
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var across := 8 if amount > 0.0 else 1
	var height := 5 if amount > 0.0 else 1
	for row in height:
		for col in across:
			var x := float(col) / across
			var y := float(row) / height
			var x1 := float(col + 1) / across
			var y1 := float(row + 1) / height
			var a := point(x, y, amount)
			var b := point(x1, y, amount)
			var c := point(x1, y1, amount)
			var d := point(x, y1, amount)
			for corner in [a, b, c, a, c, d]:
				if amount>0.0:
					var compression:=absf((corner-corners[0]).dot(dent_direction))
					var wear:=smoothstep(0.01,0.12,compression)
					surface.set_color(Color(1.0-wear*0.65,1.0-wear*0.68,1.0-wear*0.72))
				surface.add_vertex(corner)
			if inset != Vector3.ZERO:
				for corner in [a, c, b, a, d, c]:
					surface.add_vertex(corner + inset)
	if inset != Vector3.ZERO:
		for index in corners.size():
			var a := corners[index]
			var b := corners[(index + 1) % corners.size()]
			for corner in [b, a, a + inset, b, a + inset, b + inset]:
				if amount>0.0:
					var compression:=absf((corner-corners[0]).dot(dent_direction))
					var wear:=smoothstep(0.01,0.12,compression)
					surface.set_color(Color(1.0-wear*0.65,1.0-wear*0.68,1.0-wear*0.72))
				surface.add_vertex(corner)
	surface.generate_normals()
	mesh = surface.commit()

func point(x: float, y: float, amount: float) -> Vector3:
	var p := corners[0].lerp(corners[1], x).lerp(corners[3].lerp(corners[2], x), y)
	if amount==0:return p
	var profile:=0.0
	for strike in strikes:
		var d:=Vector2(x-strike.x,y-strike.y)
		profile+=strike.z*exp(-d.length_squared()*9.0)
	profile*=smoothstep(0.0,0.17,minf(minf(x,1.0-x),minf(y,1.0-y)))
	var crease := 0.67 + 0.22 * sin(x * 18.0 + y * 3.2) + 0.11 * cos(y * 20.0)
	return p + dent_direction * depth * profile * crease
