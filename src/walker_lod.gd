extends RefCounted

# A single vertex-coloured surface for the background crowd. UVs encode
# stride displacement; bodies in the active simulation keep their skeletons.
var vertex_count:=0

func mesh_for(style:Dictionary, material:ShaderMaterial) -> ArrayMesh:
	vertex_count=0
	var skin:=Color(style.skin)
	var coat:=Color(style.jacket)
	var pants:=Color(style.trousers)
	var tool:=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_material(material)
	loft(tool,0,0,coat,[[0.79,0.163,0.12],[1.04,0.15,0.122],[1.34,0.213,0.132],[1.43,0.135,0.093]])
	loft(tool,0,0,skin,[[1.39,0.073,0.066],[1.48,0.08,0.085],[1.54,0.119,0.124],[1.68,0.116,0.108]])
	loft(tool,0,0.017,Color(style.hair),[[1.61,0.123,0.129],[1.71,0.124,0.128],[1.777,0.065,0.071],[1.79,0,0]])
	for s in [-1,1]:
		loft(tool,s*0.087,0,pants,[[0.09,0.066,0.079],[0.46,0.077,0.088],[0.88,0.089,0.123]],s,0.89)
		loft(tool,s*0.087,-0.05,Color("#282a2d"),[[0.005,0.076,0.139],[0.09,0.078,0.142],[0.14,0.061,0.084]],s,0.89)
		loft(tool,s*0.217,0,coat,[[0.832,0.045,0.054],[1.08,0.060,0.076],[1.32,0.078,0.091],[1.391,0.03,0.06]],-s,1.35)
		loft(tool,s*0.217,0,skin,[[0.715,0.031,0.041],[0.78,0.042,0.052],[0.84,0.04,0.042]],-s,1.35)
	return tool.commit()

func loft(tool:SurfaceTool,x:float,z:float,tint:Color,profile:Array,side:=0,anchor:=0.0) -> void:
	const N:=6
	var start:=vertex_count
	vertex_count+=profile.size()*N
	for j in profile.size():
		var p:Array=profile[j]
		for i in N:
			var dir:=Vector3(cos(TAU*i/N),0,sin(TAU*i/N))
			tool.set_normal((dir+Vector3.UP*(0.6 if j==profile.size()-1 else 0.0)).normalized())
			tool.set_uv(Vector2(side*maxf(0.0,anchor-p[0])*0.32,0.02 if anchor>0.0 else 0.024))
			tool.set_color(tint)
			tool.add_vertex(Vector3(x+dir.x*p[1],p[0],z+dir.z*p[2]))
			if j:
				var a:=start+(j-1)*N+i
				var b:=start+(j-1)*N+(i+1)%N
				for v in [a,b,a+N,b,b+N,a+N]:tool.add_index(v)
