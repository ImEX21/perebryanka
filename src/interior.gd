extends "res://civic_building.gd"

var shopping_center := false
var exterior := Vector3.ZERO
var label := ""
var occupants: Array = []
var exit_point := Vector3(0,0,4.8)

func _ready() -> void:
	walls = StaticBody3D.new()
	add_child(walls)
	var width := 19.0 if shopping_center else 10.0
	var depth := 16.0 if shopping_center else 12.0
	part(Vector3(0,-0.05,0),Vector3(width,0.15,depth),"#b9b4a8",true)
	part(Vector3(0,3.55,0),Vector3(width,0.20,depth),"#e3ded1",true)
	part(Vector3(0,1.75,-depth/2),Vector3(width,3.5,0.18),"#d0c9b9",true)
	for side in [-1,1]:
		part(Vector3(side*width/2,1.75,0),Vector3(0.18,3.5,depth),"#d2cbbb",true)
		part(Vector3(side*(width/4+0.8),1.75,depth/2),Vector3(width/2-1.6,3.5,0.18),"#c5c3b7",true)
	part(Vector3(0,3.15,depth/2),Vector3(3.2,0.7,0.18),"#c5c3b7",true)
	part(Vector3(0,0.04,depth/2-0.8),Vector3(2.6,0.03,1.0),"#6c7974")
	title(Vector3(0,2.68,depth/2-0.12),"ВЫХОД",0.005,PI)
	if shopping_center:
		for z in range(-7,8,2):
			if absf(z)>=depth/2:
				continue
			part(Vector3(0,0.03,z),Vector3(width-0.3,0.007,0.018),"#989488")
	if shopping_center:
		build_mall()
	else:
		build_apartment()
		dress_apartment()
	for x in [-3.0,3.0]:
		var lamp:=OmniLight3D.new()
		add_child(lamp)
		lamp.position=Vector3(x,3.1,-1)
		lamp.light_color = Color("#fff0da") if not shopping_center else Color.WHITE
		lamp.light_energy = 0.62 if not shopping_center else 0.9
		lamp.omni_range=9
		if shopping_center:
			part(Vector3(x,3.42,-1),Vector3(1.8,0.08,0.27),"#f4f0dc")
		else:
			part(Vector3(x,3.39,-1),Vector3(0.42,0.12,0.42),"#e8ddbd")

func build_mall() -> void:
	part(Vector3(0,0.65,-6.6),Vector3(5.5,1.3,0.9),"#687c76",true)
	title(Vector3(0,0.77,-6.12),"ИНФОРМАЦИЯ",0.005)
	for side in [-1,1]:
		for n in 3:
			var z := -4.6+n*4.0
			part(Vector3(side*8.0,1.25,z),Vector3(2.7,2.5,3.25),"#958b77",true)
			part(Vector3(side*6.61,1.30,z),Vector3(0.06,1.5,2.7),"#496068")
			part(Vector3(side*6.55,2.67,z),Vector3(0.12,0.48,3.1),"#364f52")
			title(Vector3(side*6.43,2.68,z),["КНИГИ","ОДЕЖДА","КОФЕ"][n],0.0045,-side*PI*0.5)
			for i in 4:
				part(Vector3(side*6.5,0.72,z-1.05+i*0.7),Vector3(0.28,0.63,0.48),["#ceba99","#87978c","#b07b68","#c4a36e"][i])
	part(Vector3(0,0.46,0),Vector3(2.8,0.16,0.65),"#80614c",true)
	part(Vector3(0,0.85,-0.28),Vector3(2.8,0.62,0.12),"#80614c")
	for side in [-1,1]:
		part(Vector3(side*3.3,0.6,4.1),Vector3(0.85,1.2,0.85),"#938476",true)
		part(Vector3(side*3.3,1.43,4.1),Vector3(1.1,0.8,1.1),"#637f5e")

const APARTMENT_MATERIAL := preload("res://apartment_material.gdshader")
var apartment_finishes: Dictionary = {}

func textured(at: Vector3, size: Vector3, tint: String, pattern: int, repeats: float = 1.0, solid := false) -> MeshInstance3D:
	var key := "%s/%d/%.2f" % [tint,pattern,repeats]
	if not apartment_finishes.has(key):
		var material := ShaderMaterial.new()
		material.shader = APARTMENT_MATERIAL
		material.set_shader_parameter("base_color",Color(tint))
		material.set_shader_parameter("pattern",pattern)
		material.set_shader_parameter("tile_scale",repeats)
		apartment_finishes[key] = material
	var mesh := part(at,size,tint,solid)
	mesh.material_override = apartment_finishes[key]
	return mesh

func rounded_item(at: Vector3, size: Vector3, tint: String) -> void:
	var mesh := MeshInstance3D.new()
	var shape := SphereMesh.new()
	shape.radius = 0.5
	shape.height = 1.0
	shape.radial_segments = 16
	shape.rings = 8
	mesh.mesh = shape
	if not palette.has(tint):
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(tint)
		material.roughness = 0.9
		palette[tint] = material
	mesh.material_override = palette[tint]
	add_child(mesh)
	mesh.position = at
	mesh.scale = size

func build_apartment() -> void:
	# Hall and living area use a warm wood floor and painted walls.
	textured(Vector3(0,0.029,0),Vector3(9.79,0.008,11.75),"#a88862",1,1.8)
	textured(Vector3(-4.89,1.68,0),Vector3(0.014,3.27,11.72),"#c8c1ac",3,1.0)
	textured(Vector3(4.89,1.68,0),Vector3(0.014,3.27,11.72),"#ddd0b9",0)
	textured(Vector3(0,1.68,-5.89),Vector3(9.76,3.27,0.014),"#d5c8ae",3,1.1)
	for side in [-1.0,1.0]:
		part(Vector3(side*4.85,0.13,0),Vector3(0.06,0.22,11.66),"#e6ddc8")
	part(Vector3(0,0.13,-5.84),Vector3(9.7,0.22,0.06),"#e6ddc8")

	# Entrance door keeps the exit point clear.
	textured(Vector3(0,1.40,5.91),Vector3(3.20,2.80,0.18),"#795c48",1,0.65,true)
	part(Vector3(0,2.52,5.83),Vector3(3.02,0.12,0.18),"#d3c4ac")
	for side in [-1.0,1.0]:
		part(Vector3(side*1.43,1.23,5.84),Vector3(0.13,2.48,0.18),"#d3c4ac")
	part(Vector3(0.98,1.02,5.82),Vector3(0.24,0.035,0.06),"#c9bd9f")
	part(Vector3(0,0.044,4.46),Vector3(1.4,0.016,0.65),"#746f62")

	# Kitchen, tiled backsplash, stove, sink and refrigerator.
	textured(Vector3(-2.55,0.035,-4.43),Vector3(4.45,0.012,2.75),"#c3b9a5",2,1.4)
	textured(Vector3(-2.72,0.48,-5.20),Vector3(4.15,0.90,1.05),"#8b9b88",3,1.3,true)
	part(Vector3(-2.72,0.97,-5.20),Vector3(4.22,0.10,1.10),"#d8cdb8")
	textured(Vector3(-2.72,1.51,-5.83),Vector3(4.05,0.95,0.025),"#d9d4bf",2,1.8)
	for x in [-4.08,-3.10,-2.13,-1.15]:
		part(Vector3(x,0.48,-4.66),Vector3(0.87,0.72,0.025),"#9eac98")
		part(Vector3(x+0.25,0.66,-4.64),Vector3(0.23,0.025,0.03),"#555e58")
	for x in [-3.45,-2.45,-1.45]:
		part(Vector3(x,2.27,-5.60),Vector3(0.94,0.88,0.44),"#99a894")
		part(Vector3(x+0.29,2.15,-5.36),Vector3(0.025,0.18,0.035),"#59635a")
	part(Vector3(-3.75,1.035,-5.15),Vector3(0.92,0.035,0.66),"#555b59")
	for x in [-3.99,-3.51]:
		for z in [-5.34,-4.96]:
			rounded_item(Vector3(x,1.057,z),Vector3(0.26,0.016,0.26),"#262d2d")
	part(Vector3(-1.85,1.035,-5.15),Vector3(0.72,0.025,0.51),"#838e89")
	part(Vector3(-1.85,1.045,-5.15),Vector3(0.55,0.02,0.38),"#505f5d")
	part(Vector3(-1.85,1.16,-5.51),Vector3(0.045,0.27,0.045),"#b7b8aa")
	part(Vector3(-1.85,1.27,-5.39),Vector3(0.045,0.045,0.27),"#b7b8aa")
	part(Vector3(-4.48,1.03,-3.84),Vector3(0.74,1.98,0.85),"#d7d7c8",true)
	part(Vector3(-4.08,1.45,-3.84),Vector3(0.04,0.52,0.055),"#929b92")
	part(Vector3(-4.10,0.75,-3.84),Vector3(0.04,0.35,0.055),"#929b92")
	rounded_item(Vector3(-2.95,1.10,-5.05),Vector3(0.25,0.25,0.25),"#66845f")
	part(Vector3(-2.95,1.14,-5.05),Vector3(0.09,0.06,0.09),"#364b3b")

	# Partition with an open doorway into the bedroom.
	textured(Vector3(0.50,1.75,-3.48),Vector3(0.13,3.45,4.82),"#c8c1ac",3,0.8,true)
	textured(Vector3(1.10,1.75,-1.02),Vector3(1.25,3.45,0.12),"#ddd0b9",0,1.0,true)
	textured(Vector3(4.27,1.75,-1.02),Vector3(1.36,3.45,0.12),"#ddd0b9",0,1.0,true)
	part(Vector3(2.68,3.15,-1.02),Vector3(1.93,0.60,0.15),"#ddd0b9",true)
	for x in [1.72,3.62]:
		part(Vector3(x,1.35,-0.93),Vector3(0.10,2.70,0.10),"#e6dcc8")

	# Bedroom with bed, bedding, side table and lamp.
	textured(Vector3(2.78,0.36,-4.05),Vector3(3.45,0.60,2.58),"#785744",1,0.6,true)
	part(Vector3(2.78,0.72,-4.05),Vector3(3.30,0.17,2.40),"#e3ded4",true)
	textured(Vector3(2.78,0.83,-3.65),Vector3(3.23,0.08,1.40),"#879a99",4,1.0)
	part(Vector3(2.78,1.03,-5.40),Vector3(3.52,0.95,0.13),"#795e4c",true)
	for x in [2.05,3.48]:
		textured(Vector3(x,0.87,-4.77),Vector3(1.28,0.17,0.52),"#e7e0d1",4,0.7)
	part(Vector3(4.45,0.35,-2.05),Vector3(0.70,0.68,0.65),"#886a50",true)
	part(Vector3(4.45,0.65,-2.05),Vector3(0.74,0.09,0.69),"#b79a76")
	part(Vector3(4.45,0.82,-2.05),Vector3(0.04,0.30,0.04),"#5d6259")
	rounded_item(Vector3(4.45,0.98,-2.05),Vector3(0.30,0.21,0.30),"#ede1c3")

	# Living room sofa, soft rug, coffee table and television.
	textured(Vector3(0.75,0.045,1.85),Vector3(3.7,0.018,2.25),"#8c7462",4,1.4)
	textured(Vector3(3.88,0.42,1.20),Vector3(1.55,0.76,2.80),"#778782",4,1.0,true)
	textured(Vector3(4.47,0.90,1.20),Vector3(0.35,0.92,2.85),"#6d7c78",4,1.0,true)
	for z in [0.17,2.23]:
		textured(Vector3(3.87,0.74,z),Vector3(1.50,0.34,0.35),"#81918a",4,1.0,true)
	textured(Vector3(1.43,0.40,1.72),Vector3(1.45,0.08,0.75),"#a88460",1,0.7,true)
	for x in [0.85,2.01]:
		for z in [1.46,1.98]:
			part(Vector3(x,0.20,z),Vector3(0.065,0.38,0.065),"#6a5040")
	part(Vector3(1.54,0.46,1.66),Vector3(0.46,0.035,0.30),"#dad0b7")
	part(Vector3(1.53,0.49,1.66),Vector3(0.39,0.018,0.26),"#647d79")
	part(Vector3(1.92,0.52,1.88),Vector3(0.16,0.16,0.16),"#ded8c6")
	textured(Vector3(-1.95,0.38,2.15),Vector3(1.20,0.72,1.90),"#765b49",1,0.6,true)
	part(Vector3(-1.39,1.38,2.15),Vector3(0.13,1.10,1.85),"#333c3d",true)
	part(Vector3(-1.31,1.39,2.15),Vector3(0.018,0.93,1.62),"#354c54")
	part(Vector3(-1.39,0.785,2.15),Vector3(0.14,0.11,0.34),"#333c3d")

	# Wardrobe remains at the existing interaction point.
	textured(Vector3(-4.22,1.37,1.80),Vector3(1.15,2.70,2.30),"#8e6b4c",1,0.8,true)
	for z in [1.24,2.35]:
		part(Vector3(-3.62,1.37,z),Vector3(0.025,2.46,1.06),"#a98865")
		part(Vector3(-3.59,1.38,z+0.35),Vector3(0.04,0.28,0.025),"#d0bc93")
	part(Vector3(-3.35,0.20,3.55),Vector3(1.0,0.35,0.45),"#7d6e60",true)
	for z in [3.40,3.68]:
		part(Vector3(-3.34,0.41,z),Vector3(0.75,0.12,0.16),"#48504d")

	# A framed window and city view, curtains and radiator.
	part(Vector3(2.80,2.22,-5.77),Vector3(3.20,1.75,0.06),"#eee7d7")
	part(Vector3(2.80,2.22,-5.72),Vector3(2.89,1.48,0.035),"#a7c2c7")
	part(Vector3(2.80,1.76,-5.69),Vector3(2.87,0.46,0.028),"#95a49c")
	for x in [1.78,2.32,2.96,3.65]:
		var height := 0.36 + absf(sin(x*4.0))*0.34
		part(Vector3(x,1.78+height*0.5,-5.67),Vector3(0.38,height,0.018),"#87928b")
	for x in [1.30,2.80,4.30]:
		part(Vector3(x,2.22,-5.65),Vector3(0.07,1.62,0.065),"#f0ece0")
	part(Vector3(2.80,2.23,-5.64),Vector3(3.00,0.07,0.07),"#f0ece0")
	for x in [1.17,4.43]:
		textured(Vector3(x,2.22,-5.55),Vector3(0.30,1.90,0.12),"#b7a58e",4,1.2)
	part(Vector3(2.80,1.33,-5.57),Vector3(3.25,0.09,0.34),"#eee7d7")
	for x in range(9):
		part(Vector3(1.95+x*0.21,0.73,-5.63),Vector3(0.15,0.76,0.16),"#d8d7cc")
	rounded_item(Vector3(3.86,1.48,-5.51),Vector3(0.35,0.42,0.32),"#748f6b")
	part(Vector3(3.86,1.35,-5.51),Vector3(0.26,0.22,0.25),"#a47b60")

	# Books, wall art, clock and useful domestic details.
	for i in 7:
		part(Vector3(-3.70+i*0.22,2.17,5.82),Vector3(0.19,0.37,0.22),["#758c81","#a77564","#ccb27f","#617785"][i%4])
	part(Vector3(-3.05,1.96,5.79),Vector3(2.20,0.07,0.33),"#97765a")
	part(Vector3(3.00,2.10,5.83),Vector3(1.70,1.08,0.09),"#765c48")
	part(Vector3(3.00,2.10,5.77),Vector3(1.47,0.85,0.025),"#a6b0a0")
	part(Vector3(3.00,1.87,5.75),Vector3(1.43,0.26,0.012),"#7d927b")
	rounded_item(Vector3(3.32,2.32,5.74),Vector3(0.20,0.20,0.025),"#e3d1a8")
	part(Vector3(4.70,1.05,4.90),Vector3(0.35,2.05,0.45),"#82735f",true)
	rounded_item(Vector3(4.70,2.20,4.90),Vector3(0.83,0.82,0.80),"#6c886b")

func dress_apartment() -> void:
	var d := preload("res://room_decor.gd").new(self)
	# Dining nook, against the kitchen wall.
	var oak := "#865338"
	var teal := "#345958"
	d.box(Vector3(-4.2,0.82,-1.92),Vector3(1.16,0.085,1.32),"#c08754")
	d.block(Vector3(-4.2,0.45,-1.92),Vector3(1.16,0.82,1.32))
	for side in [-1,1]:
		for z in [-2.46,-1.38]:
			d.box(Vector3(-4.2+side*0.49,0.41,z),Vector3(0.066,0.76,0.066),oak)
		var x: float = -4.18+0.27*side
		d.round_piece(Vector3(x,0.88,-1.91),Vector3(0.37,0.031,0.37),"#eee1c5")
		d.round_piece(Vector3(x,0.94,-1.91),Vector3(0.21,0.091,0.21),"#ce9656")
	d.box(Vector3(-3.23,0.52,-1.92),Vector3(0.55,0.1,0.55),teal)
	d.box(Vector3(-2.98,0.84,-1.92),Vector3(0.06,0.71,0.56),oak)
	d.block(Vector3(-3.23,0.30,-1.92),Vector3(0.55,0.54,0.55))
	d.block(Vector3(-2.98,0.84,-1.92),Vector3(0.06,0.71,0.56))
	for x in [-3.45,-3.02]:
		for z in [-2.12,-1.72]:
			d.box(Vector3(x,0.25,z),Vector3(0.062,0.44,0.062),oak)
	d.lamp(-4.15,-1.92,3.45,2.13,"#af612b")
	d.plant(Vector3(-4.48,0.863,-2.36),0.66)
	d.plant(Vector3(-0.96,1.02,-5.24),0.54)
	d.glow(Vector3(-2.44,1.812,-5.46),Vector3(2.84,0.032,0.18))
	for i in 4:
		d.round_piece(Vector3(-3.05+i*0.196,1.15,-5.59),Vector3(0.145,0.26,0.145),["#d09b55","#e7cc88","#a46637","#ebdfbf"][i])
		d.round_piece(Vector3(-3.05+i*0.196,1.29,-5.59),Vector3(0.156,0.032,0.156),oak)
	# Print on the partition, with a matching pair above the sofa.
	d.box(Vector3(1.095,1.93,-0.942),Vector3(0.94,1.34,0.05),oak)
	d.box(Vector3(1.095,1.93,-0.91),Vector3(0.85,1.25,0.02),"#eed8b3")
	d.round_piece(Vector3(1.095,2.08,-0.89),Vector3(0.58,0.019,0.58),"#cd5a37",Vector3(PI/2,0,0))
	for i in 5:
		d.box(Vector3(1.095,1.67+i*0.06,-0.87),Vector3(0.72,0.038,0.018),teal)
	d.caption(Vector3(1.095,1.47,-0.885),"ПЕРЕБРЯНКА",0.087,0.0,teal)
	for i in 2:
		var z := 0.53+i*1.35
		d.box(Vector3(4.84,2.29,z),Vector3(0.06,1.18,1.03),oak)
		d.box(Vector3(4.8,2.29,z),Vector3(0.035,1.07,0.92),"#f3d9b8")
		d.round_piece(Vector3(4.77,2.29,z),Vector3(0.69,0.025,0.69),teal if i==0 else "#bf593c",Vector3(0,0,PI/2))
		d.box(Vector3(4.00,1.04,0.55+1.29*i),Vector3(0.27,0.53,0.56),["#df9f46","#b7593e"][i],Vector3(0.12*i,0,-0.3))
		d.box(Vector3(0.75,0.057,0.86+1.98*i),Vector3(3.49,0.004,0.065),"#d3a869")
	for j in 17:
		for side in [-1,1]:
			d.box(Vector3(-0.96+j*0.21,0.058,1.85+side*0.89),Vector3(0.085,0.004,0.085),"#e4bc81",Vector3(0,PI/4,0))
	# TV on its stand, remote, cup, books, bedside throw.
	d.box(Vector3(1.92,0.604,1.88),Vector3(0.128,0.009,0.128),"#553b29")
	d.box(Vector3(2.018,0.52,1.88),Vector3(0.064,0.078,0.034),"#ded8c6")
	d.box(Vector3(1.07,0.46,1.89),Vector3(0.28,0.038,0.082),"#29383a",Vector3(0,-0.27,0))
	d.box(Vector3(-1.29,1.15,2.15),Vector3(0.013,0.4,1.58),"#204347")
	d.round_piece(Vector3(-1.284,1.60,2.54),Vector3(0.32,0.024,0.32),"#ffb967",Vector3(0,0,PI/2))
	for j in 12:
		var h := 0.13+0.20*absf(sin(j*2.7))
		d.box(Vector3(-1.267,1.34+h*0.5,1.45+j*0.126),Vector3(0.015,h,0.124),"#1d333e")
	d.caption(Vector3(-1.26,1.13,2.15),"ПЕРЕБРЯНКА   •   24",0.089,PI/2)
	d.plant(Vector3(-2.08,0.74,2.53),0.80)
	for i in 4:
		d.box(Vector3(-2.04,0.78+0.075*i,1.62),Vector3(0.44,0.075,0.31),[teal,"#c8603b","#dda462","#edd3a6"][i])
	d.box(Vector3(2.78,0.894,-3.21),Vector3(3.23,0.046,0.48),"#b45b3a")
	for i in 4:
		d.box(Vector3(2.78,0.919,-3.4+0.126*i),Vector3(3.20,0.006,0.031),"#dea562")
	d.plant(Vector3(1.19,0.033,-1.88),0.92)
	d.block(Vector3(1.19,0.38,-1.88),Vector3(0.43,0.71,0.43))
	d.finish()
