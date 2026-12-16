extends RefCounted

# Shared cosmetic meshes. Only parts with independent animations get separate nodes.
static var _cache := {}
static var _paint: StandardMaterial3D
var _surface := SurfaceTool.new()
var _frame := Transform3D.IDENTITY

const INK := "171e24"
const DARK := "293239"
const STEEL := "44515b"
const EDGE := "72818b"
const LIGHT := "b8c5c6"
const GOLD := "dca452"
const TAN := "a86538"
const WOOD := "70412e"
const MOSS := "556049"

static func attach(parent: Node3D, id: String) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = model(id)
	parent.add_child(part)
	return part

static func model(id: String) -> ArrayMesh:
	if not _cache.has(id):
		var builder := new()
		_cache[id] = builder._build(id)
	return _cache[id]

func _build(id: String) -> ArrayMesh:
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	match id:
		"knife": _knife()
		"bat": _bat()
		"grenade": _grenade()
		"pistol","deagle": _sidearm(id == "deagle")
		"pistol_base","deagle_base": _base(id == "deagle_base")
		"ak","rifle","machine_gun","rocketgun": _long(id)
		"ak_pack","rifle_pack","machine_gun_pack": _pack(id)
		"rpg": _launcher()
		"round": _round()
		"vest","swat": _vest(id == "swat")
		_: push_error("Unknown prop: " + id)
	if not _paint:
		_paint = StandardMaterial3D.new()
		_paint.vertex_color_use_as_albedo = true
		_paint.vertex_color_is_srgb = true
		_paint.roughness = 0.66
		_paint.metallic = 0.12
	_surface.set_material(_paint)
	_surface.index()
	var result := _surface.commit()
	result.resource_name = id
	return result

func _tri(a: Vector3, b: Vector3, c: Vector3, outside: Vector3) -> void:
	var n := (c-a).cross(b-a)
	if n.is_zero_approx(): return
	var flip := n.dot(outside) < 0
	_surface.set_normal(_frame.basis * (-n if flip else n).normalized())
	_surface.add_vertex((_frame*a)*0.001)
	_surface.add_vertex((_frame*(c if flip else b))*0.001)
	_surface.add_vertex((_frame*(b if flip else c))*0.001)

func _quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,n: Vector3) -> void:
	_tri(a,b,c,n)
	_tri(a,c,d,n)

# Extrude an outline drawn in the side view. The optional rim catches the light.
func _profile(coords: Array, width: float, tint: String, x := 0.0, rim := 0.0) -> void:
	var path := PackedVector2Array()
	for i in range(0,coords.size(),2):
		path.append(Vector2(coords[i],coords[i+1]))
	var faces := Geometry2D.triangulate_polygon(path)
	var clockwise := Geometry2D.is_polygon_clockwise(path)
	var center := Rect2(path[0],Vector2.ZERO)
	for v in path: center = center.expand(v)
	var mid := center.get_center()
	var half := width*0.5
	var color := Color(tint)
	_surface.set_color(color)
	for sign_x in [-1,1]:
		var points := PackedVector3Array()
		for p in path:
			var v := p.lerp(mid,rim)
			points.append(Vector3(x+sign_x*half,v.y,v.x))
		for i in range(0,faces.size(),3):
			_tri(points[faces[i]],points[faces[i+1]],points[faces[i+2]],Vector3.RIGHT*sign_x)
		for j in path.size():
			var a := path[j-1]
			var b := path[j]
			var normal := Vector3(0,a.x-b.x,b.y-a.y)*(-1 if clockwise else 1)
			var dx: float = half*(1.0-rim)
			var u := Vector3(x+sign_x*dx,a.y,a.x)
			var v := Vector3(x+sign_x*dx,b.y,b.x)
			if rim > 0:
				_quad(u,v,points[j],points[j-1],Vector3.RIGHT*sign_x)
			if sign_x == 1:
				_quad(u,v,v-Vector3.RIGHT*dx*2,u-Vector3.RIGHT*dx*2,normal)

func _block(x:float,y:float,z:float,w:float,h:float,d:float,tint:String, bevel:=0.0) -> void:
	var a := z-d*0.5
	var b := z+d*0.5
	var l := y-h*0.5
	var u := y+h*0.5
	if bevel > 0 and minf(w,minf(h,d)) >= 8:
		var k := minf(bevel,minf(h,d)*0.4)
		_profile([a+k,l,b-k,l,b,l+k,b,u-k,b-k,u,a+k,u,a,u-k,a,l+k],w,tint,x,0.07 if w >= 18 and h >= 22 else 0.0)
	else:
		_profile([a,l,b,l,b,u,a,u],w,tint,x)

# Continuous rings with no seams between the bands.
func _lathe(rings:Array,colors:Array,steps:=12) -> void:
	var previous := PackedVector3Array()
	for i in rings.size():
		var ring := PackedVector3Array()
		var y: float = rings[i][0]
		var radius: float = rings[i][1]
		for j in steps:
			var angle := TAU*j/steps
			ring.append(Vector3(cos(angle)*radius,y,sin(angle)*radius))
		if i > 0:
			_surface.set_color(Color(colors[(i-1)%colors.size()]))
			for j in steps:
				var n := ring[j-1]+ring[j]
				n.y = 0
				_quad(previous[j-1],previous[j],ring[j],ring[j-1],n)
		if i == 0 or i == rings.size()-1:
			_surface.set_color(Color(colors[0 if i==0 else (i-1)%colors.size()]))
			for j in steps: _tri(Vector3(0,y,0),ring[j-1],ring[j],Vector3.DOWN if i==0 else Vector3.UP)
		previous = ring

func _axial(rings:Array,colors:Array,at:=Vector3.ZERO,steps:=12) -> void:
	_frame = Transform3D(Basis(Vector3.RIGHT,PI*0.5),at)
	_lathe(rings,colors,steps)
	_frame = Transform3D.IDENTITY

func _knife() -> void:
	_profile([-29,17,20,17,20,134,13,216,-7,188,-25,141,-33,90],7,"96a7b0",0,0.08)
	for s in [-1,1]:
		_profile([-29,18,-20,18,-24,87,-18,137,13,216,-8,188,-25,141,-33,90],1,"e5eeec",s*3.6)
		_profile([-5,35,7,35,9,166,0,147],1,"566771",s*3.6)
		_block(s*4,25,1,1,4,13,GOLD)
	_lathe([[-80,16],[-76,21],[-69,21],[-65,18],[0,17],[8,19],[15,17]],[STEEL,EDGE,GOLD,DARK,WOOD,STEEL])
	for j in 6: _block(0,-59+j*10,0,37,4,34,INK,1)
	_block(0,11,-4,35,10,78,STEEL,4)
	_block(0,17,-4,31,3,65,LIGHT)

func _bat() -> void:
	_lathe([[-43,16],[-39,24],[-32,24],[-28,16],[116,16],[175,17],[314,26],[395,34],[550,35],[562,33],[570,25]],
		[WOOD,TAN,GOLD,INK,"c68447","cc9055","e1a966","d49754","be7947",WOOD],16)
	for i in 12:
		var y := -27+i*12
		_lathe([[y,16.3],[y+2,17],[y+10,17]],["534339",DARK])
	_lathe([[390,34],[398,35],[405,35],[432,35],[439,35],[447,34.6]],[WOOD,"f4d296","953930","f4d296",WOOD],16)
	_lathe([[521,35],[529,35.6],[536,35.6],[541,35.1]],[WOOD,"873732",WOOD],16)

func _grenade() -> void:
	_lathe([[-64,12],[-59,24],[-45,36],[-28,44],[-8,47],[12,44],[29,36],[42,22],[46,14],[59,14]],
		["404939",MOSS,"68714d",MOSS,"657250","596746","737d56",GOLD,DARK],20)
	for data in [[-45,36],[-28,44],[-8,47],[12,44],[29,36]]:
		var y:float=data[0]
		var r:float=data[1]
		_lathe([[y-2,r-0.1],[y,r+0.65],[y+2,r-0.1]],["303c31","424e3b"],20)
	_profile([-22,56,-17,66,13,66,42,37,53,-16,47,-19,35,32,10,56],17,EDGE,0,0.08)
	_block(0,52,-14,21,8,12,STEEL,3)
	for j in 16:
		var a := TAU*j/16
		_frame = Transform3D(Basis(Vector3.RIGHT,a),Vector3(0,52,-29))
		_block(0,13,0,3,3,5.6,LIGHT)
	_frame = Transform3D.IDENTITY

func _sidearm(silver:bool) -> void:
	var finish := "b6bdc2" if silver else "53636e"
	var trim := "788992" if silver else DARK
	var inlay := WOOD if silver else "303a42"
	_profile([-15,6,26,6,19,-9,36,-80,-4,-80,-23,-10],32,INK,0,0.10)
	_profile([-138,11,26,11,21,-4,-65,-5,-80,-11,-128,-9,-138,-3],35,trim,0,0.12)
	_profile([-74,0,-66,0,-57,-25,-14,-26,-13,-31,-63,-31],15,DARK)
	_profile([-39,-2,-32,-2,-32,-16,-38,-21,-36,-13],8,STEEL)
	if silver:
		_profile([-151,14,-146,33,-86,34,-74,40,18,40,26,33,26,11,-145,11],40,finish,0,0.14)
		_block(0,37,-116,18,6,59,trim,2)
	else:
		_block(0,25,-59,37,29,172,finish,4)
	_axial([[-151,11],[-144,12]],[INK],Vector3(0,22,0))
	_axial([[-152,6],[-150,6]],[DARK],Vector3(0,22,0))
	_block(0,42,-134,7,9,10,INK,1)
	for s in [-1,1]:
		var edge_x: float = s*(20 if silver else 18.5)
		_profile([-14,-10,13,-10,29,-72,0,-72],3,inlay,s*16,0.15)
		for j in 7:
			_block(s*17.6,-21-j*6,2+j*1.5,1,2,20,INK)
		for j in 6:
			var z:=17-j*5
			_profile([z,34,z+2,34,z-1,15,z-3,15],1.6,trim,edge_x)
		_block(edge_x,31,-87,1.3,1.7,100,"eff3f2" if silver else EDGE)
		_block(edge_x,21,-57,1.5,5,21,trim)
		_block(edge_x,21,-73,1.5,5,4,GOLD)
		_block(s*18,5,-11,3,5,21,STEEL,1)
		_block(s*11,42,16,7,10,10,INK,2)
		_block(s*11,43,21,3,3,1,"cfddc6")

func _base(silver:bool) -> void:
	_block(0,6,0,29,14,33,DARK,2)
	_block(0,-2,0,36,9,45,STEEL if silver else DARK,3)
	_block(0,-7,0,33,3,40,INK)

func _long(id:String) -> void:
	var ak := id == "ak"
	var heavy := id in ["machine_gun","rocketgun"]
	var base := MOSS if heavy else DARK
	if id == "rocketgun": base = "983931"
	var accent := TAN if ak else (GOLD if heavy else "76a8af")
	if id == "rocketgun": accent = "78e0ed"
	_profile([-145,22,-129,41,98,41,127,23,126,-27,80,-30,45,-45,-113,-45,-145,-21],66 if heavy else 55,base,0,0.10)
	_block(0,39,-12,49,17,235,STEEL,6)
	_profile([-13,-26,38,-27,75,-152,27,-164,4,-94],40,WOOD if ak else INK,0,0.12)
	_profile([-60,-35,-52,-35,-45,-68,12,-68,12,-76,-53,-76],18,INK)
	_profile([-24,-36,-12,-36,-15,-59,-24,-64,-20,-53],13,STEEL)
	_block(0,-33,-83,59,40,98,DARK,6)
	if ak:
		_profile([110,18,180,18,216,32,325,17,390,8,394,-98,357,-97,177,-30,110,-21],60,TAN,0,0.10)
		_profile([378,10,397,9,403,-99,383,-100],64,DARK,0,0.07)
		_profile([-378,10,-350,24,-136,20,-133,-34,-168,-50,-357,-30],73,TAN,0,0.12)
		_block(0,28,-245,53,26,176,"98512c",10)
	else:
		_axial([[100,23],[310,23]],[STEEL])
		_profile([177,29,342,29,360,13,360,-84,322,-83,290,-53,181,-18],58,base,0,0.09)
		_block(0,-23,357,64,126,22,INK,7)
		_block(0,32,255,61,15,160,STEEL,6)
		_block(0,0,-265,81 if heavy else 65,81 if heavy else 70,286,base,11)
		for j in 13: _block(0,43,-125-j*20,42,9,13,STEEL,2)
		if heavy:
			_block(0,-43,-274,78,23,229,INK,6)
			_block(0,45,0,72,16,199,base,4)
			_axial([[-539,15],[-382,15]],[DARK],Vector3(0,-31,0))
	_axial([[-582,14],[-529,14],[-524,10],[-431,10],[-425,17],[-398,17],[-387,24],[-351,24]],[DARK,EDGE,STEEL,EDGE,DARK,INK,STEEL])
	_axial([[-584,8],[-581,8]],[INK])
	_axial([[-562,15],[-556,15],[-549,15]],[EDGE,INK])
	_block(0,5,-376,71,74,19,INK,6)
	_profile([-405,9,-385,10,-376,53,-399,53],20,DARK)
	_block(0,74,-390,6,47,15,INK)
	_block(0,54,80,45,9,23,INK,2)
	for s in [-1,1]:
		_block(s*18,70,80,6,30,15,DARK,2)
		_block(s*18,74,88,4,4,1,LIGHT)
		var x: float = s*(34 if heavy else 28)
		_block(x,18,-34,5,19,112,INK,5)
		_block(x+s*2,19,-30,3,7,91,STEEL,2)
		_block(x,15,61,5,20,43,STEEL,4)
		_block(x+s*3,15,61,2,5,23,accent)
		for z in [-110,-34,72,103]: _block(x,-12,z,5,8,8,EDGE,3)
		for j in 4: _block(s*20,-95-j*14,32+j*4,3,5,33,DARK if not ak else TAN)
		if ak:
			_profile([176,3,222,21,354,5,296,3,221,11],2,"c8884b",s*30)
			_profile([213,-23,356,-52,364,-67,294,-45],2,WOOD,s*30)
			_profile([-351,-8,-224,-16,-151,-13,-219,-24],2,WOOD,s*36.5)
			for j in 5: _block(s*27,23,-185-j*31,3,10,19,INK,4)
		else:
			_profile([207,2,324,2,325,-60,285,-36],3,INK,s*29,0.1)
			_profile([224,-4,310,-4,310,-38,278,-22],4,STEEL,s*29)
			var dx:float=s*(41 if heavy else 33)
			for j in 7:
				_block(dx,15,-165-j*30,3,11,20,INK,4)
				_block(dx,-14,-165-j*30,3,10,20,INK,4)
			_block(dx,0,-257,4,5,230,STEEL)
			_block(dx,0,-351,5,6,27,accent)
		for j in 5: _block(s*31,-41+j*16,363,4,6,12,STEEL)

func _pack(id:String) -> void:
	if id == "machine_gun_pack":
		_block(33,-17,0,138,150,158,"414c41",12)
		_block(33,38,0,145,27,164,"272f2f",5)
		_block(33,-85,0,143,18,161,DARK,4)
		for x in [-37,103]:
			for z in [-49,49]: _block(x,-21,z,8,118,15,MOSS,4)
			_block(x,-12,0,6,23,62,GOLD,4)
			_block(x,-12,0,8,10,48,INK)
		return
	var curved := id=="ak_pack"
	if curved:
		_profile([-43,65,41,65,38,-12,10,-76,-26,-119,-92,-77,-61,-39,-44,7],43,DARK,0,0.06)
		_profile([-92,-76,-24,-118,-29,-126,-99,-83],48,STEEL)
	else:
		_profile([-41,66,40,66,40,-24,24,-85,-53,-69,-41,-21],44,STEEL,0,0.08)
		_profile([-56,-65,28,-82,26,-92,-59,-74],47,INK)
	for s in [-1,1]:
		for j in 3:
			var z:=j*18-20
			if curved:
				_profile([z,39,z+6,39,z+4,-13,z-19,-60,z-40,-85,z-45,-81,z-25,-56,z-3,-12],3,STEEL,s*22)
			else:
				_profile([z,32,z+9,32,z+9,-21,z-1,-62,z-10,-60,z,-20],3,DARK,s*22)

func _launcher() -> void:
	_axial([[-388,48],[-367,48],[-360,40],[-99,40],[-90,54],[-76,54],[259,57],[276,57],[290,42],[365,42],[500,79],[520,79],[528,73]],
		[STEEL,EDGE,"46524a",STEEL,INK,"926342",INK,STEEL,MOSS,DARK,EDGE,STEEL],Vector3.ZERO,16)
	_axial([[526,62],[529,62]],[INK],Vector3.ZERO,16)
	for z in [-327,-128,35,206,337,425]:
		var radius:=46 if z < 0 or z==337 else 62
		_axial([[z-8,radius-3],[z-5,radius],[z+5,radius],[z+8,radius-3]],[EDGE,DARK,EDGE],Vector3.ZERO,16)
	for z in [-60,130]:
		_profile([z-24,-36,z+20,-35,z+44,-143,z-2,-150],44,INK,0,0.09)
		for j in 5: _block(0,-77-j*14,z+6+j*3,46,6,42,"665444",2)
	for s in [-1,1]:
		_block(s*40,0,-231,7,22,141,DARK,3)
		for j in 6: _block(s*44,0,-180-j*19,3,10,8,EDGE)
		for y in [-22,0,22]:
			_block(s*(56 if y==0 else 51),y,119,4,5,147,WOOD)
	_block(-31,44,12,30,47,59,DARK,5)
	_axial([[-48,22],[-31,22],[-26,18],[42,18],[45,22],[68,22],[70,16]],[STEEL,EDGE,DARK,EDGE,STEEL,"477484"],Vector3(-49,75,0))
	_block(0,57,-307,13,40,22,STEEL,4)

func _round() -> void:
	_axial([[-765,5],[-742,15],[-730,15],[-632,55],[-618,57],[-605,58],[-563,58],[-553,57],[-472,25],[-462,26],[-380,26]],
		[STEEL,DARK,"808962","a4a880",GOLD,"596745",DARK,"6b774f",EDGE,STEEL],Vector3.ZERO,16)

func _vest(swat:bool) -> void:
	var cloth := "303f50" if swat else "49574d"
	var web := "506174" if swat else "687364"
	var trim := "222e39" if swat else "303b36"
	var patch := "c2d6dc" if swat else "d3af69"
	# Shoulder loops and side bands wrap the spine, leaving the arms free.
	for s in [-1,1]:
		_profile([-122,194,-97,309,-62,353,58,353,103,309,127,190,101,190,83,295,49,331,-49,331,-77,298,-99,194],54,trim,s*115,0.06)
		_block(s*115,343,0,45,24,107,cloth,8)
		for y in [37,93,149]:
			_block(s*166,y,1,25,48,192,trim,6)
			_block(s*178,y,1,9,27,178,cloth,3)
		_block(s*176,94,0,17,99,37,web,6)
		_block(s*185,98,0,9,39,43,INK,4)
	_frame = Transform3D(Basis(Vector3.UP,PI*0.5),Vector3.ZERO)
	for s in [-1,1]:
		_profile([-163,21,-139,-9,139,-9,163,21,163,170,130,259,84,301,-84,301,-130,259,-163,170],48,trim,s*108,0.09)
		_profile([-150,23,-134,4,134,4,150,23,150,168,113,254,79,284,-79,284,-113,254,-150,168],18,cloth,s*132,0.08)
		for side in [-1,1]:
			_block(s*126,259,side*103,29,100,47,web,8)
			_block(s*138,274,side*103,22,32,55,INK,5)
			_block(s*148,274,side*103,7,9,32,STEEL)
		for i in 4:
			_block(s*142,37+i*36,0,9,19,278,web,4)
		for j in 5:
			_block(s*147,89,-106+j*53,4,131,7,trim)
		_block(s*143,212,0,13,51,148,trim,5)
		_block(s*150,212,0,5,39,135,INK,4)
		for j in 3:
			_profile([-41+j*26,202,-28+j*26,222,-15+j*26,222,-28+j*26,202],3,patch,s*153)
	for z in [-91,0,91]:
		_block(159,86,z,45,133,81,trim,10)
		_block(175,84,z,25,121,73,cloth,9)
		_block(187,121,z,16,52,79,web,7)
		_block(191,88,z,13,47,24,trim,3)
		_block(198,84,z,5,17,29,INK,3)
		_block(201,85,z,3,5,17,EDGE)
	_frame = Transform3D.IDENTITY

static func sidearm(silver:bool) -> Node3D:
	var prop := Node3D.new()
	var id := "deagle" if silver else "pistol"
	attach(prop,id)
	attach(prop,id+"_base").position = Vector3(0,-0.081,0.016)
	if silver: prop.scale = Vector3.ONE*1.22
	return prop
