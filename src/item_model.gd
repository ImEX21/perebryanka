extends Node3D
# Small hand-scale props shared by first/third person and thrown grenades.
func mat(hex:String, metal:=0.0) -> StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_color=Color(hex)
	m.metallic=metal
	m.roughness=0.55 if metal>0 else 0.84
	return m

func piece(mesh:Mesh, color:String, at:Vector3, scale_value:=Vector3.ONE, metal:=0.0) -> MeshInstance3D:
	var n:=MeshInstance3D.new()
	n.mesh=mesh
	n.material_override=mat(color,metal)
	n.position=at
	n.scale=scale_value
	add_child(n)
	return n

func box(size:Vector3, at:Vector3, color:String) -> MeshInstance3D:
	var mesh:=BoxMesh.new()
	mesh.size=size
	return piece(mesh,color,at)

func round_part(radius:float,height:float,at:Vector3,color:String,scale_value:=Vector3.ONE) -> MeshInstance3D:
	var mesh:=SphereMesh.new()
	mesh.radius=radius
	mesh.height=height
	mesh.radial_segments=16
	mesh.rings=8
	return piece(mesh,color,at,scale_value)

func cylinder(radius:float,height:float,at:Vector3,color:String,metal:=0.0) -> MeshInstance3D:
	var mesh:=CylinderMesh.new()
	mesh.top_radius=radius
	mesh.bottom_radius=radius
	mesh.height=height
	mesh.radial_segments=16
	return piece(mesh,color,at,Vector3.ONE,metal)

func build(id:String) -> void:
	match id:
		"beer", "champagne", "cognac":
			var tint: String = {"beer":"#795126", "champagne":"#435138", "cognac":"#a15e2d"}[id]
			var label: String = {"beer":"#e4c891", "champagne":"#f5e1b5", "cognac":"#693638"}[id]
			var radius := 0.042 if id == "champagne" else (0.036 if id == "cognac" else 0.030)
			var body_height := 0.167 if id == "champagne" else 0.136
			cylinder(radius, body_height, Vector3(0,-0.047,0),tint)
			cylinder(radius+0.001, body_height*0.34, Vector3(0,-0.050,0),label)
			var shoulder := CylinderMesh.new()
			shoulder.top_radius = radius * 0.48
			shoulder.bottom_radius = radius
			shoulder.height = 0.037
			shoulder.radial_segments = 12
			var shoulder_y := -0.047 + (body_height + shoulder.height) * 0.5
			piece(shoulder, tint, Vector3(0, shoulder_y, 0))
			var neck := 0.051 if id == "champagne" else 0.039
			var neck_y := shoulder_y + (shoulder.height + neck) * 0.5
			cylinder(radius * 0.48, neck, Vector3(0,neck_y,0),tint)
			cylinder(radius * 0.55, 0.014 if id != "champagne" else 0.037, Vector3(0, neck_y + neck * 0.41, 0), "#dbb16c" if id != "beer" else "#e2d1af", 0.24)
		"burger", "cheeseburger":
			cylinder(0.055,0.023,Vector3(0,-0.032,0),"#c78c42")
			cylinder(0.056,0.017,Vector3(0,-0.012,0),"#553325")
			cylinder(0.058,0.006,Vector3(0,-0.001,0),"#77a849")
			if id=="cheeseburger":
				var cheese:=box(Vector3(0.10,0.005,0.10),Vector3(0,0.005,0),"#e5ad27")
				cheese.rotation.y=0.35
			round_part(0.055,0.05,Vector3(0,0.022,0),"#dea95b",Vector3(1,0.85,1))
			for i in 9:
				var a:=TAU*i/9.0
				var seed:=round_part(0.0024,0.004,Vector3(cos(a)*0.031,0.041,sin(a)*0.031),"#f4dea0",Vector3(1,0.5,1.8))
				seed.rotation.y=a
		"sandwich":
			# Diagonal, layered slices read as a filled sandwich from either side.
			for layer in [[-0.022,"#d6a86d"],[-0.012,"#f1dbaf"],[-0.004,"#658a45"],[0.002,"#b6503d"],[0.011,"#f1dbaf"],[0.020,"#d6a86d"]]:
				var slice:=box(Vector3(0.086,0.008,0.075),Vector3(0,float(layer[0]),0),layer[1])
				slice.rotation.y=0.15
		"apple":
			round_part(0.041,0.079,Vector3.ZERO,"#bf3228",Vector3(1,1,0.94))
			var stem:=cylinder(0.0025,0.018,Vector3(0,0.042,0),"#634327")
			stem.rotation.z=-0.2
			var leaf:=round_part(0.012,0.005,Vector3(0.012,0.047,0),"#58833a",Vector3(1.5,1,0.65))
			leaf.rotation.z=0.4
		"banana":
			for i in 5:
				var x:float=(i-2)*0.018
				var n:=round_part(0.013,0.036,Vector3(x,0.020-absf(x)*0.48,0),"#e7c94d",Vector3(1,1,0.9))
				n.rotation.z=-x*8.0
			for i in 4:
				var a:=Vector3((i-2)*0.018,0.020-absf((i-2)*0.018)*0.48,0)
				var b:=Vector3((i-1)*0.018,0.020-absf((i-1)*0.018)*0.48,0)
				var mesh:=CapsuleMesh.new()
				mesh.radius=0.012
				mesh.height=a.distance_to(b)+0.024
				var segment:=piece(mesh,"#e7c94d",(a+b)*0.5)
				segment.quaternion=Quaternion(Vector3.UP,(b-a).normalized())
			cylinder(0.004,0.011,Vector3(-0.044,-0.002,0),"#67502e")
		"cola", "water":
			var is_water:=id=="water"
			cylinder(0.030,0.105,Vector3.ZERO,"#a6cbd0" if is_water else "#ab2b26")
			cylinder(0.031,0.028,Vector3(0,0.003,0),"#e6f1e8" if is_water else "#e8ddd0")
			cylinder(0.024,0.006,Vector3(0,0.055,0),"#6da4b6" if is_water else "#a5a9a7",0.3)
			if is_water:cylinder(0.013,0.012,Vector3(0,0.063,0),"#5485aa")
		"fries":
			box(Vector3(0.075,0.070,0.045),Vector3(0,-0.015,0),"#b52724")
			box(Vector3(0.044,0.020,0.047),Vector3(0,-0.010,0),"#e8bc38")
			for i in 8:
				var stick:=box(Vector3(0.008,0.055+0.006*(i%3),0.009),Vector3(-0.027+(i%4)*0.018,0.032,-0.012+(i/4)*0.023),"#e8bc62")
				stick.rotation.z=(i%3-1)*0.12
		"salad":
			cylinder(0.050,0.035,Vector3(0,-0.012,0),"#e6e2d5")
			for i in 7:
				var a:=i*TAU/7.0
				round_part(0.016,0.018,Vector3(cos(a)*0.025,0.012,sin(a)*0.025),"#79a94b")
			round_part(0.009,0.012,Vector3(0,0.017,0),"#c54735")
		"yogurt", "medicine":
			cylinder(0.032,0.085,Vector3.ZERO,"#eee9df")
			cylinder(0.033,0.025,Vector3(0,0.004,0),"#b55d6e" if id=="yogurt" else "#739fa7")
			cylinder(0.033,0.006,Vector3(0,0.046,0),"#c8d2cf")
		"grenade":
			preload("res://gear_mesh.gd").attach(self,"grenade")
