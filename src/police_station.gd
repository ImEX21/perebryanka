extends "res://civic_building.gd"

var site := Vector3.ZERO
var vault:Node3D
const LOBBY := Vector3(1.9, 0.04, -1.9)
const CELL := Vector3(-5.1, 0.04, -4.2)
const STAIR_TOP := -13.10
const STAIR_BOTTOM := -18.50
const BASEMENT_Y := -3.55
const STAIR_OPENING := Rect2(-1.42, STAIR_BOTTOM, 2.84, STAIR_TOP - STAIR_BOTTOM)
const BASEMENT_DOOR := Vector3(0, BASEMENT_Y, -20.55)
func _ready() -> void:
	position = Vector3(site.x, 0.03, site.y)
	rotation.y = site.z
	walls = StaticBody3D.new()
	add_child(walls)
	part(Vector3(0, -0.025, 0), Vector3(16.2, 0.10, 13.0), "#b3aaa0", true)
	part(Vector3(0, 3.33, 0), Vector3(16.35, 0.31, 13.26), "#485461", true)
	for side in [-1.0,1.0]:
		part(Vector3(side*4.68,1.62,-6.55),Vector3(6.94,3.34,0.31),"#bab7aa",true)
	part(Vector3(0,2.85,-6.55),Vector3(2.42,0.88,0.31),"#bab7aa",true)
	for side in [-1.0, 1.0]:
		part(Vector3(side * 8.0, 1.62, 0), Vector3(0.32, 3.34, 13), "#bab7aa", true)
		part(Vector3(side * 4.75, 0.47, 6.43), Vector3(6.50, 0.94, 0.31), "#969b99", true)
		part(Vector3(side * 4.75, 2.83, 6.43), Vector3(6.50, 0.88, 0.31), "#bab7aa", true)
		for offset in [-2.55, 0.0, 2.55]:
			part(Vector3(side * 4.75 + offset, 1.70, 6.42), Vector3(0.16, 1.68, 0.33), "#48606b", true)
		var glazing := part(Vector3(side * 4.75, 1.66, 6.42), Vector3(6.50, 1.62, 0.075), "#728d99", true)
		glass(glazing,0.27)
		part(Vector3(side * 1.46, 1.18, 6.47), Vector3(0.15, 2.36, 0.25), "#36516a", true)
	part(Vector3(0, 2.80, 6.43), Vector3(3.14, 0.94, 0.31), "#48606b", true)
	part(Vector3(0, 3.03, 6.73), Vector3(8.15, 0.46, 0.18), "#293a50")
	title(Vector3(0, 3.04, 6.84), "МИЛИЦИЯ  ·  ПЕРЕБРЯНКА", 0.010)
	title(Vector3(0, 2.53, 6.24), "ВЫХОД  ↑", 0.006, PI)
	part(Vector3(0, 2.55, 7.16), Vector3(4.2, 0.16, 1.63), "#465c69", true)
	part(Vector3(0, 0.037, 7.96), Vector3(3.3, 0.08, 3.10), "#858e88", true)
	part(Vector3(0, 0.056, 5.54), Vector3(2.55, 0.008, 0.95), "#475553")
	for n in range(-7, 8):
		part(Vector3(n, 0.026, 0), Vector3(0.011, 0.003, 12.7), "#8e8580")
	for n in range(-6, 7):
		part(Vector3(0, 0.027, n), Vector3(15.7, 0.003, 0.012), "#8e8580")

	# The public entrance and the vehicle bays have separate approaches.
	part(Vector3(0, 0.005, 11.53), Vector3(17.1, 0.022, 9.65), "#565d60")
	for slot in [-7.7,-4.6,-1.5,2.25,5.3,8.35]:
		part(Vector3(slot, 0.020, 10.25), Vector3(0.095, 0.009, 5.45), "#dddac7")
	for x in [-6.13,-3.08,3.77,6.82]:
		part(Vector3(x,0.085,8.12),Vector3(1.65,0.15,0.22),"#bcb6a2",true)
	for z in [9.8,10.6,11.4,12.2,13.0,13.8,14.6]:
		part(Vector3(0.3,0.023,z),Vector3(1.8,0.009,0.36),"#c5bda8")
	part(Vector3(7.75,1.14,14),Vector3(0.09,2.22,0.09),"#5e6664",true)
	part(Vector3(7.75,2.02,14),Vector3(0.85,0.65,0.07),"#244c69")
	title(Vector3(7.75,2.03,14.05),"P",0.009)
	for x in [-7.45,7.45]:
		part(Vector3(x,2.68,6.65),Vector3(0.36,0.14,0.19),"#e9e2ce")
	# Matching facade courses continue around the front windows.
	for side in [-1,1]:
		for height in [0.23,0.42,0.61,0.8,2.57,2.77]:
			part(Vector3(side*4.8,height,6.60),Vector3(6.34,0.026,0.025),"#92938d")
		part(Vector3(side*4.75,0.97,6.61),Vector3(6.53,0.082,0.28),"#c4c1af")
		part(Vector3(side*4.75,2.42,6.59),Vector3(6.59,0.07,0.17),"#d1cfbe")
	part(Vector3(-7.18,1.58,6.67),Vector3(0.65,0.55,0.06),"#2f526f")
	title(Vector3(-7.18,1.60,6.71),"02",0.0057)
	# Reception and a secured side room share the same ground-level exit.
	part(Vector3(3.94, 0.54, -1.06), Vector3(5.66, 1.08, 0.73), "#5b6267", true)
	part(Vector3(3.94, 1.10, -1.06), Vector3(5.82, 0.12, 0.89), "#87715a")
	part(Vector3(4.1, 0.53, -0.675), Vector3(3.1, 0.39, 0.023), "#2d4b64")
	title(Vector3(4.1, 0.54, -0.656), "ДЕЖУРНАЯ ЧАСТЬ", 0.0063)
	part(Vector3(5.5, 1.40, -1.31), Vector3(0.55, 0.42, 0.10), "#252f36")
	part(Vector3(5.5, 1.42, -1.25), Vector3(0.47, 0.32, 0.018), "#527164")
	part(Vector3(5.5, 1.16, -1.31), Vector3(0.24, 0.05, 0.22), "#302e33")
	# Dispatch map, trim and a wall clock above the duty desk.
	part(Vector3(4.05,2.65,-6.34),Vector3(2.46,0.87,0.09),"#574f45")
	var map_quad := QuadMesh.new()
	map_quad.size = Vector2(2.34,0.77)
	var map_view := MeshInstance3D.new()
	map_view.mesh = map_quad
	var map_mat := StandardMaterial3D.new()
	map_mat.albedo_texture = preload("res://district_radar.png")
	map_view.material_override = map_mat
	add_child(map_view)
	map_view.position = Vector3(4.05,2.65,-6.28)
	title(Vector3(4.05,3.16,-6.27),"СХЕМА РАЙОНА",0.0055)
	var clock_face := CylinderMesh.new()
	clock_face.top_radius = 0.29
	clock_face.bottom_radius = 0.29
	clock_face.height = 0.055
	var clock_mesh := MeshInstance3D.new()
	clock_mesh.mesh = clock_face
	add_child(clock_mesh)
	clock_mesh.position = Vector3(5.88,2.60,-6.32)
	clock_mesh.rotation.x = PI/2
	part(Vector3(5.83,2.65,-6.27),Vector3(0.027,0.15,0.016),"#343d3c").rotation.z = 0.9
	part(Vector3(5.91,2.66,-6.27),Vector3(0.021,0.19,0.016),"#343d3c").rotation.z = -0.45
	for n in 5:
		part(Vector3(3.38+n*0.16,1.31,-1.13),Vector3(0.145,0.36,0.24),["#7e5645","#566c59","#415467"][n%3])
	part(Vector3(4.74,1.20,-0.92),Vector3(0.29,0.10,0.20),"#384548")
	part(Vector3(4.74,1.27,-0.92),Vector3(0.36,0.065,0.09),"#29363a")
	for n in 4:
		part(Vector3(2.05 + n * 0.24, 1.169, -1.03), Vector3(0.19, 0.015 + n * 0.013, 0.28), "#c3b9a5")
	for n in 3:
		var at := Vector3(3.0 + n * 1.04, 1.08, -5.8)
		part(at, Vector3(0.94, 2.13, 0.54), "#5b6869", true)
		part(at + Vector3(0.25, 0, 0.28), Vector3(0.08, 0.26, 0.027), "#b6b7ab")
		title(at + Vector3(0, 0.73, 0.29), "%02d" % (n + 1), 0.0034)
	for n in 3:
		var x := -6.32 + n * 1.26
		part(Vector3(x, 0.43, 4.75), Vector3(1.12, 0.14, 0.52), "#685144", true)
		part(Vector3(x, 0.70, 5.00), Vector3(1.12, 0.37, 0.09), "#735d4c")
		for side in [-1.0, 1.0]:
			part(Vector3(x + side * 0.41, 0.22, 4.75), Vector3(0.085, 0.40, 0.35), "#3f4b4e")
	part(Vector3(-4.98, 1.89, 6.20), Vector3(3.97, 1.13, 0.10), "#576557")
	title(Vector3(-4.98, 2.24, 6.09), "ИНФОРМАЦИЯ ДЛЯ ПОСЕТИТЕЛЕЙ", 0.0045, PI)
	for n in 5:
		part(Vector3(-6.3 + n * 0.65, 1.78, 6.10), Vector3(0.38, 0.49, 0.014), "#e3d7bb")
	part(Vector3(-2.69, 1.62, -4.05), Vector3(0.20, 3.23, 4.8), "#9ca39b", true)
	part(Vector3(-5.30, 1.45, -2.03), Vector3(5.22, 2.90, 0.10), "#25383f", true).visible = false
	for n in 16:
		part(Vector3(-7.79 + n * 0.324, 1.44, -1.94), Vector3(0.055, 2.89, 0.068), "#3b4b52")
	for y in [0.18, 1.15, 2.61]:
		part(Vector3(-5.30, y, -1.90), Vector3(5.27, 0.072, 0.11), "#3b4b52")
	title(Vector3(-5.32, 2.96, -1.85), "КАМЕРА 01", 0.0057)
	part(Vector3(-5.55, 0.42, -5.65), Vector3(2.05, 0.19, 0.76), "#626a65", true)
	part(Vector3(-5.45, 0.54, -5.65), Vector3(1.85, 0.09, 0.72), "#818a87")
	for x in [-5.0, 1.0, 6.0]:
		for z in [-4.25, 3.2]:
			part(Vector3(x, 3.16, z), Vector3(1.8, 0.095, 0.31), "#f0edd5")
			var lamp := OmniLight3D.new()
			lamp.light_color = Color("#e5ecf1")
			lamp.light_energy = 0.63
			lamp.omni_range = 6.2
			add_child(lamp)
			lamp.position = Vector3(x, 2.96, z)
	build_extension()
	batch_fixed_parts()

func build_extension() -> void:
	var midpoint := (STAIR_TOP + STAIR_BOTTOM) * 0.5
	var length := STAIR_TOP - STAIR_BOTTOM
	part(Vector3(0,0,-9.8),Vector3(16.2,0.12,6.6),"#a9a69a",true)
	part(Vector3(0,3.3,-12.5),Vector3(16.2,0.22,12.0),"#3d4d52",true)
	# The rear wall overlaps the passage ceiling at the end of the stairs.
	part(Vector3(0,1.53,STAIR_BOTTOM),Vector3(16.2,3.58,0.25),"#b9b7a5",true)
	for side in [-1.0,1.0]:
		part(Vector3(side*4.76,0,midpoint),Vector3(6.68,0.12,length),"#a9a69a",true)
		part(Vector3(side*8.0,1.62,-12.5),Vector3(0.26,3.3,12.0),"#b9b7a5",true)
		part(Vector3(side*7.85,0.53,-12.5),Vector3(0.035,1.0,11.8),"#657e76")
		for index in 3:
			build_cell(side, index)
		for index in 12:
			part(Vector3(side*1.52,0.12,-6.9-index*0.98),Vector3(0.10,0.075,0.45),"#c9b57a")
	for index in 12:
		var z := -6.73 - index*0.52
		part(Vector3(0,0.063,z),Vector3(3.0,0.008,0.013),"#77786e")
	for z in [-8.0,-11.2,-14.5,-17.2]:
		part(Vector3(0,3.11,z),Vector3(1.48,0.09,0.28),"#353d3c")
		part(Vector3(0,3.05,z),Vector3(1.32,0.05,0.22),"#fff0c8")
		station_light(Vector3(0,2.88,z),0.66,"#ffe9c3")
	part(Vector3(0,2.57,-6.36),Vector3(2.16,0.19,0.035),"#354c48")
	title(Vector3(0,2.57,-6.33),"КАМЕРЫ  02–07",0.0040)
	part(Vector3(0,2.48,-18.34),Vector3(2.48,0.43,0.06),"#334a49")
	title(Vector3(0,2.49,-18.29),"ПОДВАЛ  ↓",0.0062)
	build_stairs()
	vault=preload("res://police_vault.gd").new()
	add_child(vault)
	vault.position=Vector3(0,BASEMENT_Y,-29.1)
	vault.configure(self)

func station_light(at: Vector3, energy: float, color: String) -> void:
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(color)
	lamp.light_energy = energy
	lamp.omni_range = 5.2
	add_child(lamp)
	lamp.position = at

func build_cell(side: float, index: int) -> void:
	var z := -8.55-index*3.82
	var face := side*1.66
	# Keep the front see-through. Individual bars are visual and the grille
	# collider covers just the opening, including its locked gate.
	part(Vector3(side*4.80,1.63,z+1.91),Vector3(6.32,3.24,0.15),"#aaa99a",true)
	part(Vector3(face,2.91,z),Vector3(0.18,0.68,3.8),"#a3a698",true)
	part(Vector3(face,1.27,z),Vector3(0.10,2.54,3.65),"#3a4745",true).hide()
	for bar in 20:
		part(Vector3(face,1.32,z-1.78+bar*0.188),Vector3(0.05,2.53,0.055),"#414d4c")
	for height in [0.17,1.04,2.52]:
		part(Vector3(face, height,z),Vector3(0.13,0.075,3.65),"#2d3939")
	for edge in [-0.56,0.58]:
		part(Vector3(face,1.32,z+edge),Vector3(0.15,2.43,0.095),"#2d3939")
	part(Vector3(face-side*0.085,1.07,z+0.48),Vector3(0.08,0.23,0.21),"#8a8064")
	part(Vector3(face-side*0.13,2.78,z),Vector3(0.045,0.24,0.83),"#334c49")
	title(Vector3(face-side*0.16,2.79,z),"%02d" % (2+index*2+int(side>0)),0.0048,-side*PI*0.5)
	part(Vector3(side*6.92,0.42,z-0.60),Vector3(1.35,0.15,2.30),"#4c5753",true)
	part(Vector3(side*6.92,0.55,z-0.60),Vector3(1.27,0.17,2.21),"#837b65")
	part(Vector3(side*6.92,0.67,z-1.36),Vector3(0.90,0.13,0.43),"#aaa28a")
	part(Vector3(side*6.93,0.66,z-0.36),Vector3(1.24,0.06,1.10),"#6f7764")
	for dz in [-1.5,0.29]:
		part(Vector3(side*6.90,0.23,z+dz),Vector3(1.08,0.34,0.15),"#4c5753")
	part(Vector3(side*5.45,0.39,z+1.25),Vector3(0.56,0.59,0.50),"#818b85",true)
	part(Vector3(side*5.45,0.71,z+1.25),Vector3(0.61,0.13,0.56),"#c0c6b7")
	part(Vector3(side*5.45,0.783,z+1.25),Vector3(0.42,0.020,0.35),"#697975")
	part(Vector3(side*5.45,0.84,z+1.45),Vector3(0.095,0.17,0.09),"#aab0a6")
	part(Vector3(side*5.45,0.91,z+1.40),Vector3(0.095,0.055,0.18),"#aab0a6")
	part(Vector3(side*4.2,3.04,z),Vector3(1.0,0.12,0.27),"#d8cda2")
	if index != 1:
		station_light(Vector3(side*4.8,2.65,z),0.46,"#ead8a8")

func build_stairs() -> void:
	var length := STAIR_TOP - STAIR_BOTTOM
	var slant := atan2(-BASEMENT_Y,length)
	var midpoint := (STAIR_TOP+STAIR_BOTTOM)*0.5
	for index in 18:
		var y := (index+1)*BASEMENT_Y/18.0+0.06
		var z := STAIR_TOP-(index+0.5)*length/18.0
		part(Vector3(0,y-0.095,z),Vector3(2.84,0.19,0.302),"#858879")
		part(Vector3(0,y+0.006,z-0.13),Vector3(2.78,0.012,0.045),"#c2af74")
	var ramp := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.84,0.28,Vector2(length,BASEMENT_Y).length())
	ramp.shape = shape
	ramp.rotation.x = -slant
	ramp.position = Vector3(0,BASEMENT_Y*0.5+0.06,midpoint)-ramp.basis.y*0.14
	walls.add_child(ramp)
	for side in [-1.0,1.0]:
		part(Vector3(side*1.48,BASEMENT_Y*0.5,midpoint),Vector3(0.22,-BASEMENT_Y+0.12,length+0.10),"#777c70",true)
		var rail := part(Vector3(side*1.35,BASEMENT_Y*0.5+1.02,midpoint),Vector3(0.065,0.075,shape.size.z),"#9a8056")
		rail.rotation.x = -slant
		for index in 5:
			var t := index/4.0
			part(Vector3(side*1.40,lerpf(0.64,BASEMENT_Y+0.64,t),lerpf(STAIR_TOP,STAIR_BOTTOM,t)),Vector3(0.055,0.76,0.055),"#75634b")
		# Extend above the ceiling underside so the junction is closed from every angle.
		var wall_top := -0.10
		var wall_bottom := BASEMENT_Y-0.09
		part(Vector3(side*1.32,(wall_top+wall_bottom)*0.5,-19.85),Vector3(0.26,wall_top-wall_bottom,2.83),"#777f71",true)
	part(Vector3(0,BASEMENT_Y-0.095,-19.85),Vector3(2.84,0.19,2.73),"#777c70",true)
	part(Vector3(0,-0.16,-19.85),Vector3(2.84,0.20,2.73),"#616a60",true)
	part(Vector3(0,-0.31,-19.45),Vector3(0.91,0.10,0.26),"#eed8aa")
	station_light(Vector3(0,-0.48,-19.35),0.65,"#f2cd96")

func stair_zone(local: Vector3) -> bool:
	return absf(local.x)<1.55 and local.z<STAIR_TOP+0.6 and local.z>-21.24 and local.y>-3.8 and local.y<1.6
