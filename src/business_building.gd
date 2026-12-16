extends "res://civic_building.gd"

var kind:="barber"
var store_name := ""
var worker:Node3D
var customer:Node3D

func _ready() -> void:
	walls=StaticBody3D.new()
	add_child(walls)
	part(Vector3(0,-0.04,0),Vector3(8,0.12,7),"#a39c90",true)
	part(Vector3(0,3.05,0),Vector3(8.2,0.18,7.2),"#777d79",true)
	part(Vector3(0,1.5,-3.45),Vector3(8,3,0.16),"#d0c8b7",true)
	for side in [-1,1]:
		part(Vector3(side*3.94,1.5,0),Vector3(0.16,3,7),"#c8c0af",true)
		part(Vector3(side*2.7,0.35,3.45),Vector3(2.6,0.7,0.16),"#bcb8ae",true)
		part(Vector3(side*2.7,2.85,3.45),Vector3(2.6,0.30,0.16),"#bcb8ae",true)
		for edge in [-1,1]:
			part(Vector3(side*2.7+edge*1.17,1.75,3.45),Vector3(0.26,2.1,0.16),"#bcb8ae",true)
		var pane:=part(Vector3(side*2.7,1.70,3.45),Vector3(2.08,2.0,0.06),"#8aa5a4")
		glass(pane,0.36)
	part(Vector3(0,2.77,3.45),Vector3(2.8,0.46,0.16),"#bcb8ae",true)
	# A proper shopfront sign, frame and small canopy identify each business.
	var sign_color: String = {"barber":"#425b61","gun":"#384943","liquor":"#493b2c"}[kind]
	var sign_text: String = {"barber":"ПАРИКМАХЕРСКАЯ","gun":"ОРУЖЕЙНЫЙ МАГАЗИН","liquor":"АЛКОМАРКЕТ"}[kind]
	part(Vector3(0,3.15,3.55),Vector3(7.7,0.64,0.16),sign_color)
	title(Vector3(0,3.16,3.65),sign_text,0.0062)
	part(Vector3(0,2.82,3.84),Vector3(2.7,0.10,0.90),"#737e79")
	for side in [-1,1]:
		part(Vector3(side*1.25,1.28,3.45),Vector3(0.30,2.56,0.18),sign_color,true)
		part(Vector3(side*3.75,2.88,3.56),Vector3(0.35,0.08,0.12),"#f0e2bc")
	part(Vector3(0,0.035,4.0),Vector3(2.8,0.07,1.0),"#b9b5a7",true)
	# Floor seams and a contrasting counter give the interior depth.
	for x in [-3.0,-2.0,-1.0,0.0,1.0,2.0,3.0]:
		part(Vector3(x,0.028,0),Vector3(0.018,0.008,6.6),"#8e918a")
	for z in [-2.5,-1.5,-0.5,0.5,1.5,2.5]:
		part(Vector3(0,0.029,z),Vector3(7.7,0.009,0.018),"#8e918a")
	part(Vector3(0,0.12,-3.30),Vector3(7.7,0.22,0.08),"#737d78")
	for side in [-1,1]:
		part(Vector3(side*3.82,0.12,0),Vector3(0.08,0.22,6.7),"#737d78")
	# Counters and furnishings are built inside the walk-in room.
	part(Vector3(0,0.5,-1.72),Vector3(3.2,1.0,0.75),"#75685c",true)
	part(Vector3(0,1.04,-1.72),Vector3(3.3,0.10,0.85),"#d3c8b2",true)
	part(Vector3(0,0.75,-1.33),Vector3(3.05,0.05,0.04),"#a69b84")
	part(Vector3(0.80,1.15,-1.57),Vector3(0.34,0.20,0.25),"#35423f")
	if kind=="barber":
		for x in [-2.7,2.7]:
			part(Vector3(x,1.81,-3.33),Vector3(1.42,1.35,0.08),"#68584a")
			part(Vector3(x,1.81,-3.27),Vector3(1.26,1.19,0.035),"#9eb5b4")
			part(Vector3(x,1.09,-3.13),Vector3(1.48,0.09,0.38),"#8d7968")
			part(Vector3(x,0.54,-3.15),Vector3(1.35,0.96,0.47),"#a9927d",true)
			for y in [0.27,0.56,0.85]:
				part(Vector3(x,y,-2.90),Vector3(1.18,0.023,0.025),"#746355")
				part(Vector3(x,y+0.07,-2.88),Vector3(0.20,0.025,0.035),"#d7c6a9")
			for offset in [-0.45,0.0,0.45]:
				part(Vector3(x+offset,1.23,-3.11),Vector3(0.12,0.24,0.12),["#d2baba","#c0d0c3","#c9b68e"][int((offset+0.45)/0.45)])
			# Chair faces the mirror; the back is behind the seated customer.
			part(Vector3(x,0.105,-1.45),Vector3(0.58,0.15,0.58),"#596461")
			part(Vector3(x,0.325,-1.45),Vector3(0.16,0.29,0.16),"#737c78")
			part(Vector3(x,0.55,-1.45),Vector3(0.75,0.16,0.70),"#513e38",true)
			part(Vector3(x,0.98,-1.06),Vector3(0.75,0.72,0.14),"#513e38",true)
			for side in [-1,1]:
				part(Vector3(x+side*0.39,0.82,-1.45),Vector3(0.09,0.08,0.68),"#745b4e")
		# Waiting bench and framed price board, clear of the doorway.
		part(Vector3(-2.75,0.49,2.25),Vector3(1.55,0.16,0.58),"#80664f",true)
		part(Vector3(-2.75,0.91,2.57),Vector3(1.55,0.70,0.10),"#80664f",true)
		for x in [-3.35,-2.15]:part(Vector3(x,0.25,2.25),Vector3(0.09,0.50,0.09),"#555f5b")
		part(Vector3(3.83,1.95,1.40),Vector3(0.07,0.92,1.1),"#6e746d")
		part(Vector3(3.78,1.95,1.40),Vector3(0.025,0.78,0.96),"#e0dbca")
	elif kind == "liquor":
		build_liquor()
	else:
		# Real weapon-shaped models replace the placeholder blocks.
		part(Vector3(0,1.96,-3.33),Vector3(6.7,1.8,0.10),"#91a095")
		for y in [1.30,1.90,2.50]:
			part(Vector3(0,y,-3.16),Vector3(6.5,0.08,0.42),"#686a5e")
		for x in [-2.2,0.0,2.2]:
			var rifle:=preload("res://rifle_model.gd").new()
			add_child(rifle)
			rifle.position=Vector3(x,2.17,-3.06)
			rifle.rotation.y=PI*0.5
			rifle.set_variant(true)
		for x in [-2.3,-1.15,0.0,1.15,2.3]:
			display_pistol(Vector3(x,1.43,-2.96))
		for x in [-2.2,0.0,2.2]:
			part(Vector3(x,1.98,-2.94),Vector3(0.46,0.08,0.025),"#e0dbbd")
			part(Vector3(x,1.32,-2.94),Vector3(0.46,0.07,0.025),"#e0dbbd")
		for x in [-2.5,-1.5,1.5,2.5]:
			part(Vector3(x,2.66,-3.0),Vector3(0.32,0.23,0.22),"#737963")
		part(Vector3(-3.78,1.45,0),Vector3(0.12,1.9,3.0),"#7d8a7c")
		for z in [-1.0,0.0,1.0]:
			var vest := preload("res://gear_mesh.gd").attach(self,"vest")
			vest.position = Vector3(-3.55,1.48,z)
			vest.rotation.y = -PI*0.5
			vest.scale = Vector3.ONE*1.22
		part(Vector3(3.82,1.86,0.5),Vector3(0.06,1.2,1.35),"#535d50")
		part(Vector3(3.78,1.86,0.5),Vector3(0.025,1.04,1.20),"#d1c8b0")
		part(Vector3(3.75,1.86,0.5),Vector3(0.02,0.76,0.84),"#737d6c")
		for x in [-0.9,-0.45,0.0]:
			part(Vector3(x,1.13,-1.63),Vector3(0.31,0.15,0.20),"#6f7862")
	# Ceiling fixtures remain inexpensive and light the counter.
	for x in [-2.2,2.2]:
		part(Vector3(x,2.91,0),Vector3(1.35,0.06,0.25),"#eee5ca")
	var light:=OmniLight3D.new()
	light.position=Vector3(0,2.65,0)
	light.omni_range=7.5
	light.light_energy=0.75 if kind == "liquor" else 0.55
	if kind == "liquor": light.light_color = Color("#ffe4bd")
	light.shadow_enabled=false
	add_child(light)
	dress_business(sign_color)

func build_liquor() -> void:
	part(Vector3(0,0.008,5.25),Vector3(2.32,0.032,2.4),"#b9b1a1")
	part(Vector3(0,0.035,2.87),Vector3(1.85,0.025,0.68),"#4c443a")
	for side in [-1, 1]:
		part(Vector3(side * 3.84,0.55,-0.36), Vector3(0.06,1.04,5.94), "#736451")
		part(Vector3(side * 3.80,1.08,-0.36), Vector3(0.10,0.065,5.96), "#9c7951")
		part(Vector3(side * 3.86, 1.49, 3.57), Vector3(0.20, 2.85, 0.18), "#664c39")
		part(Vector3(side * 2.61, 0.48, 3.56), Vector3(2.40, 0.34, 0.08), "#634b37")
		part(Vector3(side * 2.63, 2.65, 3.54), Vector3(2.12, 0.22, 0.11), "#4a4231")
		part(Vector3(side * 2.65, 0.80, 3.18), Vector3(2.08, 0.13, 0.43), "#89694c")
	part(Vector3(0, 3.47, 3.59), Vector3(7.7, 0.045, 0.17), "#cc9e66")
	title(Vector3(-2.63, 2.65, 3.61), store_name, 0.0038)
	part(Vector3(0, 0.56, -1.33), Vector3(3.13, 0.86, 0.09), "#594230")
	for x in [-1.40, -0.70, 0.0, 0.70, 1.40]:
		part(Vector3(x, 0.55, -1.27), Vector3(0.035, 0.85, 0.045), "#9c7951")
	part(Vector3(-0.65, 1.09, -1.50), Vector3(0.47, 0.06, 0.33), "#554b38")
	part(Vector3(-2.68, 0.41, 1.63), Vector3(1.05, 0.78, 0.82), "#664b33", true)
	for y in [0.20, 0.46, 0.69]:
		part(Vector3(-2.68, y, 2.05), Vector3(1.04, 0.045, 0.045), "#a38059")
	part(Vector3(3.77,1.93,-0.43), Vector3(0.08,1.06,1.8), "#53412f")
	part(Vector3(3.71,1.93,-0.43), Vector3(0.045,0.94,1.65), "#766046")
	for i in 3:
		var drink: Dictionary = preload("res://food_catalog.gd").ITEMS[preload("res://food_catalog.gd").DRINKS[i]]
		title(Vector3(3.67,2.18-i*0.25,-0.43),"%s  ·  %d ₽" % [drink.label,drink.price],0.0022,-PI*0.5)
	part(Vector3(0, 1.53, -3.32), Vector3(6.6, 2.58, 0.12), "#544737")
	for x in [-3.23, -1.08, 1.08, 3.23]:
		part(Vector3(x, 1.53, -3.13), Vector3(0.085, 2.57, 0.48), "#8f6e4f")
	for y in [0.68, 1.28, 1.89, 2.57]:
		part(Vector3(0, y, -3.08), Vector3(6.55, 0.065, 0.53), "#a27f58")
	for i in 3:
		var id: String = preload("res://food_catalog.gd").DRINKS[i]
		var x := (i - 1) * 2.16
		var placements: Array[Vector3] = []
		var lift := 0.189225 if i == 1 else 0.16675
		for y in [0.7125, 1.3125, 1.9225]:
			for offset in [-0.70, -0.36, 0.0, 0.36, 0.70]:
				placements.append(Vector3(x + offset, y + lift, -3.06))
		for j in 3:
			placements.append(Vector3(x * 1.12 + (j-1)*0.20, 0.865+lift, 3.18) if i != 1 else Vector3(-1.3 + j*0.20, 1.28, -1.72))
		bottle_display(id, placements)
		part(Vector3(x, 2.60, -2.81), Vector3(1.75, 0.2, 0.06), "#493c2d")
		title(Vector3(x, 2.60, -2.77), preload("res://food_catalog.gd").ITEMS[id].label.to_upper(), 0.0026)

func bottle_display(id: String, placements: Array[Vector3]) -> void:
	var model := preload("res://item_model.gd").new()
	model.build(id)
	for piece: MeshInstance3D in model.get_children():
		var batches := MultiMesh.new()
		batches.transform_format = MultiMesh.TRANSFORM_3D
		batches.mesh = piece.mesh
		batches.instance_count = placements.size()
		for i in placements.size():
			var basis := Basis(Vector3.UP, 0.11 * sin(i * 3.7)).scaled(Vector3.ONE * 1.45)
			batches.set_instance_transform(i, Transform3D(basis, placements[i]) * piece.transform)
		var display := MultiMeshInstance3D.new()
		display.multimesh = batches
		display.material_override = piece.material_override
		add_child(display)
	model.free()

func display_pistol(at:Vector3) -> void:
	var silver := absf(at.x) < 1.5
	var prop := preload("res://gear_mesh.gd").sidearm(silver)
	add_child(prop)
	prop.rotation.y = PI*0.5
	prop.scale *= 1.45
	prop.position = at + Vector3(0.09,0.07 if silver else 0.04,-0.09)

func dress_business(tone: String) -> void:
	var d := preload("res://room_decor.gd").new(self)
	var trim: String = {"barber":"#dcac73","gun":"#d19344","liquor":"#dfa95f"}[kind]
	var brand: String = {"barber":"КОНТУР","gun":"РУБЕЖ","liquor":store_name.to_upper()}[kind]
	d.box(Vector3(0,0.041,2.4),Vector3(1.86,0.016,0.76),tone)
	for x in [-0.86,0.86]:
		d.box(Vector3(x,0.052,2.4),Vector3(0.026,0.004,0.63),trim)
	for side in [-1,1]:
		var x: float = side*3.84
		d.box(Vector3(x,2.72,0),Vector3(0.04,0.30,6.73),tone)
		d.box(Vector3(x-side*0.02,2.53,0),Vector3(0.04,0.045,6.73),trim)
		if kind != "liquor":
			d.box(Vector3(x,0.62,0),Vector3(0.045,0.99,6.73),tone)
			for i in 26:
				d.box(Vector3(x-side*0.03,0.62,-3.18+i*0.25),Vector3(0.03,0.97,0.03),"#364444")
			d.box(Vector3(x-side*0.03,1.12,0),Vector3(0.065,0.06,6.73),trim)
		d.lamp(side*1.14,-1.7,2.96,2.18,tone)
		d.glow(Vector3(side*2.7,2.61,3.54),Vector3(2.04,0.035,0.025))
		d.box(Vector3(side*2.7,0.40,3.61),Vector3(2.56,0.47,0.05),tone)
		d.box(Vector3(side*2.7,0.65,3.61),Vector3(2.56,0.035,0.05),trim)
	d.block(Vector3(0,0.55,-1.23),Vector3(3.19,0.92,0.15))
	d.box(Vector3(0,0.53,-1.235),Vector3(3.19,0.94,0.065),tone)
	for i in 29:
		d.box(Vector3(-1.54+i*0.11,0.52,-1.19),Vector3(0.052,0.90,0.045),"#8f6349" if kind!="gun" else "#546457")
	d.box(Vector3(0,0.55,-1.158),Vector3(1.78,0.43,0.04),tone)
	d.caption(Vector3(0,0.55,-1.13),brand,0.218,0.0,"#ffe9b7")
	d.glow(Vector3(0,0.984,-1.19),Vector3(3.12,0.024,0.08))
	d.box(Vector3(0.80,1.31,-1.57),Vector3(0.39,0.24,0.048),"#283338")
	d.box(Vector3(0.80,1.31,-1.54),Vector3(0.33,0.18,0.019),"#526968")
	d.caption(Vector3(0.80,1.31,-1.527),"0,00 ₽",0.068)
	if kind=="barber":
		d.box(Vector3(0,1.74,-3.32),Vector3(3.34,2.39,0.085),tone)
		for j in 17:
			d.box(Vector3(-1.52+j*0.19,1.68,-3.26),Vector3(0.035,2.29,0.032),"#637e7e")
		d.box(Vector3(0,2.14,-3.22),Vector3(2.47,0.71,0.06),"#253b40")
		d.caption(Vector3(0,2.21,-3.18),brand,0.32)
		d.caption(Vector3(0,1.93,-3.18),"С Т У Д И Я   В О Л О С",0.108,0.0,trim)
		for x in [-2.7,2.7]:
			for side in [-1,1]:
				d.glow(Vector3(x+side*0.66,1.86,-3.25),Vector3(0.049,1.12,0.033))
				d.box(Vector3(x+side*0.355,0.71,-1.4),Vector3(0.045,0.2,0.08),trim)
			d.box(Vector3(x,0.98,-0.98),Vector3(0.6,0.54,0.05),"#75483b")
			d.box(Vector3(x,1.29,-1.06),Vector3(0.57,0.16,0.20),"#91634a")
			for j in 3:
				d.round_piece(Vector3(x-0.45+0.45*j,1.38,-3.11),Vector3(0.059,0.061,0.059),"#3b4e4b")
		d.plant(Vector3(-1.15,1.09,-1.7),0.49)
		for j in 3:
			var z := -1.7+j*1.35
			d.box(Vector3(-3.80,1.86,z),Vector3(0.06,1.12,0.87),tone)
			d.box(Vector3(-3.76,1.86,z),Vector3(0.03,1.04,0.79),"#f2dfbc")
			d.round_piece(Vector3(-3.72,1.93,z),Vector3(0.53,0.038,0.53),[tone,"#b5614a","#ac7c42"][j],Vector3(0,0,PI/2))
			d.caption(Vector3(-3.715,1.51,z),["СТРИЖКА","УКЛАДКА","УХОД"][j],0.105,PI/2,tone)
		d.plant(Vector3(3.28,0.034,2.55),1.27)
		d.block(Vector3(3.28,0.55,2.55),Vector3(0.55,1.04,0.55))
		d.caption(Vector3(3.755,1.96,1.40),"СТРИЖКИ\n•  •  •\nУКЛАДКА",0.126,-PI/2,tone)
		for i in 12:
			d.round_piece(Vector3(-1.28,1.35+i*0.075,3.63),Vector3(0.16,0.075,0.16),["#b4433d","#fff0de","#456c8e","#fff0de"][i%4])
	elif kind=="liquor":
		d.block(Vector3(0,1.5,-3.125),Vector3(6.55,2.62,0.52))
		for y in [0.68,1.28,1.89]:
			d.glow(Vector3(0,y,-2.81),Vector3(6.46,0.019,0.014))
		for i in 3:
			d.round_piece(Vector3(-3.32,0.48,-1.95+i*0.88),Vector3(0.79,0.92,0.79),"#905732")
			for y in [0.14,0.74,0.91]:
				d.round_piece(Vector3(-3.32,y,-1.95+i*0.88),Vector3(0.81,0.054,0.81),"#352f2d")
		d.block(Vector3(-3.32,0.48,-1.07),Vector3(0.81,0.92,2.57))
		d.caption(Vector3(-3.76,1.89,-1.07),"ВЫДЕРЖКА",0.24,PI/2,tone)
		for side in [-1,1]:
			d.block(Vector3(side*2.65,0.80,3.18),Vector3(2.08,0.13,0.43))
	else:
		d.block(Vector3(0,1.97,-3.15),Vector3(6.52,1.62,0.42))
		d.box(Vector3(-3.61,0.49,0),Vector3(0.43,0.92,3.05),tone)
		d.block(Vector3(-3.61,1.1,0),Vector3(0.43,2.14,3.05))
		for y in [1.32,1.92,2.52]:
			d.glow(Vector3(0,y,-2.92),Vector3(6.47,0.016,0.03))
		d.caption(Vector3(3.728,1.86,0.5),"РУБЕЖ\n•  01  •",0.145,-PI/2)
		for j in 3:
			var z := -1.3+j*1.13
			d.box(Vector3(3.4,0.45,z),Vector3(0.79,0.86,1.04),"#637054")
			for offset in [-0.32,0.32]:
				d.box(Vector3(3.4,0.45,z+offset),Vector3(0.82,0.89,0.064),"#343e38")
			d.box(Vector3(2.996,0.46,z),Vector3(0.035,0.15,0.31),trim)
		d.block(Vector3(3.4,0.46,-0.17),Vector3(0.82,0.89,3.30))
	d.finish()
