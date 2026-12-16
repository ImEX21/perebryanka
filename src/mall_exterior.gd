extends Node3D

var walls: StaticBody3D
var unit := BoxMesh.new()
var finishes: Dictionary = {}
var batches:Dictionary={}
const ENTRANCE := Vector3(-374.323,0,-1031.441)
const ENTRANCE_YAW := -2.119289

func make_material(tint: String, roughness := 0.8, metal := 0.0) -> Material:
	var key := tint+str(roughness)+str(metal)
	if not finishes.has(key):
		var mat:=StandardMaterial3D.new()
		mat.albedo_color=Color(tint)
		mat.roughness=roughness
		mat.metallic=metal
		finishes[key]=mat
	return finishes[key]

func block(at: Vector3, dimensions: Vector3, yaw: float, tint: String, solid := false, roughness := 0.8, metal := 0.0) -> void:
	var key:=tint+str(roughness)+str(metal)
	if not batches.has(key):batches[key]={"mat":make_material(tint,roughness,metal),"transforms":[]}
	batches[key].transforms.append(Transform3D(Basis(Vector3.UP,yaw).scaled_local(dimensions),at))
	if solid:
		var collider:=CollisionShape3D.new()
		var shape:=BoxShape3D.new()
		shape.size=dimensions
		collider.shape=shape
		walls.add_child(collider)
		collider.position=at
		collider.rotation.y=yaw

func build(raw: Array, spacing: float) -> void:
	walls=StaticBody3D.new()
	add_child(walls)
	var ring:=PackedVector2Array()
	for point in raw:
		ring.append(Vector2(point[0],point[1])*spacing)
	if ring.size()<3: return
	for i in ring.size():
		var a:=ring[i]
		var b:=ring[(i+1)%ring.size()]
		var edge:=b-a
		var length:=edge.length()
		if length<0.15: continue
		var midpoint:Vector2=(a+b)*0.5
		var direction:=edge/length
		var normal:=direction.orthogonal()
		if Geometry2D.is_point_in_polygon(midpoint+normal*0.4,ring):
			normal=-normal
		var yaw:=atan2(-direction.y,direction.x)
		var base:=Vector3(midpoint.x,0,midpoint.y)
		var outside:=Vector3(normal.x,0,normal.y)
		block(base+Vector3.UP*4.35,Vector3(length+0.05,8.7,0.24),yaw,"#b9bbb1",true)
		for h in [0.22,4.32,8.4]:
			block(base+outside*0.15+Vector3.UP*h,Vector3(length,0.35,0.09),yaw,"#526967")
		if length<2.2: continue
		var count:=maxi(1,floori(length/3.3))
		var bay:=length/count
		for floor_index in 2:
			var height:=1.84+floor_index*4.08
			for n in count:
				var position:=base+Vector3(direction.x,0,direction.y)*((n+0.5)*bay-length*0.5)
				block(position+outside*0.16+Vector3.UP*height,Vector3(bay-0.17,2.65,0.055),yaw,"#526f76",false,0.28,0.15)
				block(position+outside*0.20+Vector3.UP*(height+0.18),Vector3(0.055,2.43,0.04),yaw,"#b9c6bd",false,0.5,0.2)
				block(position+outside*0.20+Vector3.UP*(height-0.65),Vector3(bay-0.20,0.055,0.04),yaw,"#b9c6bd",false,0.5,0.2)
	var indices:=Geometry2D.triangulate_polygon(ring)
	var surface:=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in indices:
		surface.set_normal(Vector3.UP)
		surface.add_vertex(Vector3(ring[index].x,8.73,ring[index].y))
	surface.set_material(make_material("#6b7471"))
	var roof:=MeshInstance3D.new()
	roof.mesh=surface.commit()
	add_child(roof)
	roof.create_trimesh_collision()
	for batch in batches.values():
		var multi:=MultiMesh.new()
		multi.transform_format=MultiMesh.TRANSFORM_3D
		multi.mesh=unit
		multi.instance_count=batch.transforms.size()
		for i in multi.instance_count:multi.set_instance_transform(i,batch.transforms[i])
		var instance:=MultiMeshInstance3D.new()
		instance.multimesh=multi
		instance.material_override=batch.mat
		add_child(instance)
	batches.clear()
