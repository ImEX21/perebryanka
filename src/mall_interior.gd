extends "res://interior.gd"

const FINISH := preload("res://atrium.gdshader")
var decor: RefCounted
var sliding_doors:Array[Node3D]=[]
var door_opening:=0.0
var front_doors:Array[Node3D]=[]
var front_frame:Node3D
var front_opening:=0.0
var city:Node3D
var escalators:Array[Dictionary]=[]
const ESCALATOR_SPEED:=1.15

func _ready() -> void:
	decor = preload("res://room_decor.gd").new(self)
	walls = StaticBody3D.new()
	add_child(walls)
	exit_point = Vector3(0,0,20.7)
	# The ground-floor hall has a central atrium and two galleries.
	part(Vector3(0,-0.09,0),Vector3(36,0.18,44),"#aaa8a2",true)
	finished(Vector3(0,0.012,0),Vector3(35.8,0.012,43.8),"#c6c5bd")
	part(Vector3(0,9.15,0),Vector3(36,0.3,44),"#d5d9d3",true)
	for side in [-1,1]:
		part(Vector3(side*17.9,4.5,0),Vector3(0.20,9,44),"#dddcd3",true)
		part(Vector3(side*10.2,4.5,21.9),Vector3(15.6,9,0.20),"#d1d6cf",true)
		part(Vector3(side*2.12,1.55,21.86),Vector3(0.58,3.10,0.20),"#d1d6cf",true)
		part(Vector3(side*1.80,1.45,21.84),Vector3(0.11,2.9,0.22),"#5c7878",true)
		var window:=part(Vector3(side*7.6,2.08,21.78),Vector3(10.5,3.5,0.10),"#8dadae")
		glass(window,0.38)
	part(Vector3(0,6.20,21.9),Vector3(4.8,5.6,0.20),"#d1d6cf",true)
	part(Vector3(0,4.5,-21.9),Vector3(36,9,0.20),"#d5d6ce",true)
	part(Vector3(0,3.25,21.86),Vector3(4.0,0.45,0.20),"#78908e",true)
	for side in [-1,1]:
		var panel:=StaticBody3D.new()
		panel.position=Vector3(side*0.88,1.52,21.85)
		add_child(panel)
		var door:=part(Vector3.ZERO,Vector3(1.72,2.72,0.07),"#536d72")
		door.reparent(panel,false)
		var collider:=CollisionShape3D.new()
		var shape:=BoxShape3D.new()
		shape.size=Vector3(1.72,2.72,0.12)
		collider.shape=shape
		panel.add_child(collider)
		sliding_doors.append(panel)
	title(Vector3(0,3.43,21.68),"ВЫХОД",0.005,PI)
	# Upper gallery surrounds a central opening.
	for side in [-1,1]:
		part(Vector3(side*13,3.98,0),Vector3(10,0.25,43.8),"#c5c3b9",true)
		finished(Vector3(side*13,4.12,0),Vector3(9.9,0.018,43.6),"#d4d1c6")
		part(Vector3(side*8.05,4.67,0),Vector3(0.09,1.10,20),"#73918e",true)
		var screen:=part(Vector3(side*8.05,4.65,0),Vector3(0.045,0.85,19.9),"#9ec0bb")
		glass(screen,0.25)
	for z in [-16.0,16.0]:
		part(Vector3(0,3.98,z),Vector3(16,0.25,12),"#c5c3b9",true)
		finished(Vector3(0,4.12,z),Vector3(15.9,0.018,11.9),"#d4d1c6")
		var edge := -10.0 if z<0 else 10.0
		part(Vector3(0,4.65,edge),Vector3(7.7,1.05,0.10),"#7e9893",true)
		for side in [-1,1]:
			part(Vector3(side*7.15,4.65,edge),Vector3(1.7,1.05,0.10),"#7e9893",true)
	# Two gently inclined passages connect the floors.
	for side in [-1,1]:
		ramp(side*5.1)
	# Storefronts line both sides on each floor.
	var names0:=["ПРОДУКТЫ","АПТЕКА","КАФЕ","ОБУВЬ","КОФЕ"]
	var names1:=["ОДЕЖДА","КАФЕ","ДЕТЯМ","ДОМ","АПТЕКА"]
	var colors:=["#63867c","#96776b","#5c7d95","#a98b69","#986d65"]
	for floor_index in 2:
		var base := floor_index*4.1
		for side in [-1,1]:
			for index in 5:
				storefront(side, -17.2+index*8.1,base, names0[index] if floor_index==0 else names1[index],colors[(index+floor_index)%colors.size()])
	# Information desk, displays and resting places.
	part(Vector3(0,0.53,-16.7),Vector3(5.1,1.06,1.1),"#536f6c",true)
	part(Vector3(0,1.09,-16.7),Vector3(5.3,0.12,1.2),"#d7d1bd")
	title(Vector3(0,0.73,-16.12),"ИНФОРМАЦИЯ",0.005)
	for z in [-15.0,14.8]:
		for side in [-1,1]:
			bench(Vector3(side*2.6,0,z))
			plant(Vector3(side*7.1,0,z))
	for x in [-12.8,12.8]:
		for z in [-16.0,0.0,16.0]:
			plant(Vector3(x,4.13,z))
	# Suspended shop banners and lit wall displays break up the galleries.
	for side in [-1,1]:
		for floor_index in 2:
			var y := 2.75+floor_index*4.1
			for z in [-12.8,3.4,11.5]:
				part(Vector3(side*9.4,y,z),Vector3(0.10,1.55,1.20),"#e6ddca")
				part(Vector3(side*9.32,y+0.10,z),Vector3(0.025,1.18,0.97),["#91afa6","#b89680","#9da6b5"][floor_index+int(z>0)])
				part(Vector3(side*9.28,y-0.30,z),Vector3(0.025,0.10,0.80),"#f1e8d8")
				var support_top:=3.98 if floor_index==0 else 9.0
				var support_bottom:=y+0.775
				part(Vector3(side*9.4,(support_top+support_bottom)*0.5,z),Vector3(0.04,support_top-support_bottom,0.04),"#85918c")
	# A small island of display cabinets and illuminated directory panels.
	part(Vector3(0,0.48,1.6),Vector3(2.4,0.96,2.7),"#70857d",true)
	part(Vector3(0,0.99,1.6),Vector3(2.5,0.10,2.8),"#ded9c9")
	for i in 4:
		part(Vector3(-0.9+i*0.6,1.18,1.55),Vector3(0.42,0.28,0.62),["#be9a7e","#799a9a","#b6a3ac","#cdbb88"][i])
	part(Vector3(0,2.28,1.6),Vector3(2.7,0.42,0.13),"#50706d")
	for x in [-1.15,1.15]:
		part(Vector3(x,1.56,1.6),Vector3(0.06,1.04,0.08),"#6b8179")
	mall_sign(Vector3(0,2.28,1.52),"ПОДАРКИ",0.0045,PI)
	for x in [-7.0,7.0]:
		part(Vector3(x,1.32,17.2),Vector3(0.14,2.65,1.6),"#667f7d",true)
		part(Vector3(x*0.985,1.42,17.2),Vector3(0.04,1.75,1.35),"#d3ddd2")
		mall_sign(Vector3(x*0.978,1.54,17.2),"1  ЭТАЖ",0.004,-signf(x)*PI*0.5)
	# Ceiling lights and pendant signs identify each level.
	for x in [-12.0,0.0,12.0]:
		for z in [-16.0,-6.0,6.0,16.0]:
			part(Vector3(x,9.00,z),Vector3(2.5,0.10,0.35),"#f3f0df")
			if x!=0.0 or absf(z)!=6.0:continue
			var light:=OmniLight3D.new()
			light.position=Vector3(x,8.5,z)
			light.omni_range=14
			light.light_energy=0.62
			add_child(light)
	for x in [-12.0,12.0]:
		for z in [-15.0,0.0,15.0]:
			part(Vector3(x,3.82,z),Vector3(2.4,0.08,0.28),"#f2efdc")
			if z!=0.0:continue
			var lower:=OmniLight3D.new()
			lower.position=Vector3(x,3.55,z)
			lower.omni_range=9
			lower.light_energy=0.55
			add_child(lower)
	part(Vector3(0,5.40,10.15),Vector3(6.4,0.60,0.14),"#526d6b")
	mall_sign(Vector3(0,5.40,10.06),"МАГАЗИНЫ  ·  2 ЭТАЖ",0.006,PI)
	part(Vector3(0,2.95,-15.0),Vector3(6.4,0.60,0.14),"#526d6b")
	for x in [-2.8,2.8]:
		part(Vector3(x,3.40,-15.0),Vector3(0.06,0.90,0.06),"#758987")
	mall_sign(Vector3(0,2.95,-14.91),"МАГАЗИНЫ  ·  1 ЭТАЖ",0.006,0.0)
	for z in [-15.0,15.0]:
		var soft:=OmniLight3D.new()
		soft.light_color=Color("#ffe3c3")
		soft.position=Vector3(0,3.54,z)
		soft.omni_range=8.5
		soft.light_energy=1.42
		soft.shadow_enabled=false
		add_child(soft)
		for s in [-1,1]:
			for x in [2.6,5.2]:
				decor.box(Vector3(s*x,3.82,z),Vector3(1.94,0.09,0.41),"#343e42")
				decor.glow(Vector3(s*x,3.766,z),Vector3(1.8,0.04,0.32),"#fff0ce")
			for i in 12:
				decor.box(Vector3(s*5.2,3.819,z+(i-5.5)*0.82),Vector3(5.65,0.054,0.052),"#9c7854")
	decor.finish()
	decor = null

func _physics_process(delta:float) -> void:
	if not is_instance_valid(city):return
	update_escalators(delta)
	if not is_instance_valid(front_frame):return
	var near_front:=false
	var candidates:Array=[city.player]
	candidates.append_array(city.crowd.agents)
	for actor in candidates:
		if not is_instance_valid(actor):continue
		var front:Vector3=front_frame.to_local(actor.global_position)
		if absf(front.x)<2.2 and absf(front.z)<2.8 and absf(front.y)<2.2:
			near_front=true
			break
	# This exit leads to the street via the portal; keep the screen closed so
	# the disconnected interior never reveals the empty terrain behind it.
	door_opening=move_toward(door_opening,0.0,delta*1.6)
	for i in sliding_doors.size():
		var side:float=-1.0 if i==0 else 1.0
		sliding_doors[i].position.x=side*(0.88+1.72*door_opening)
	front_opening=move_toward(front_opening,1.0 if near_front else 0.0,delta*1.6)
	for i in front_doors.size():
		var side:float=-1.0 if i==0 else 1.0
		front_doors[i].position.x=side*(0.88+1.72*front_opening)

func build_front_corridor() -> void:
	var start:Vector3=to_local(Vector3(-303.57,0.05,-1036.17))
	var finish:=Vector3(-7,0,-20.8)
	var direction:Vector3=finish-start
	direction.y=0
	var heading:=atan2(direction.x,direction.z)
	var center:Vector3=(start+finish)*0.5
	var length:float=direction.length()
	var floor:=part(center+Vector3.UP*0.015,Vector3(4.5,0.03,length),"#b1b8af")
	floor.rotation.y=heading
	var roof:=part(center+Vector3.UP*3.35,Vector3(4.5,0.14,length),"#c8d0ca")
	roof.rotation.y=heading
	var corridor_basis:=Basis(Vector3.UP,heading)
	for side in [-1,1]:
		var wall_at:Vector3=center+corridor_basis.x*float(side)*2.25+Vector3.UP*1.65
		var wall_size:=Vector3(0.13,3.3,maxf(0.1,length-5.0))
		var side_wall:=part(wall_at,wall_size,"#cbd1c9")
		side_wall.rotation.y=heading
		var wall_shape:=BoxShape3D.new()
		wall_shape.size=wall_size
		var wall_collider:=CollisionShape3D.new()
		wall_collider.shape=wall_shape
		wall_collider.position=wall_at
		wall_collider.rotation.y=heading
		walls.add_child(wall_collider)
	for offset in [-9.0,0.0,9.0]:
		var lamp:=part(center+corridor_basis.z*offset+Vector3.UP*3.22,Vector3(1.6,0.05,0.18),"#f0ede0")
		lamp.rotation.y=heading
	front_frame=Node3D.new()
	front_frame.position=start
	front_frame.rotation.y=deg_to_rad(145.8)-rotation.y
	add_child(front_frame)
	for side in [-1,1]:
		var door:=StaticBody3D.new()
		door.position=Vector3(side*0.88,1.52,0)
		front_frame.add_child(door)
		var mesh:=part(Vector3.ZERO,Vector3(1.72,2.72,0.07),"#a7c4c0")
		mesh.reparent(door,false)
		glass(mesh,0.29)
		var collision:=CollisionShape3D.new()
		var shape:=BoxShape3D.new()
		shape.size=Vector3(1.72,2.72,0.12)
		collision.shape=shape
		door.add_child(collision)
		front_doors.append(door)

func finished(at:Vector3, dimensions:Vector3, color:String) -> void:
	var mat:=ShaderMaterial.new()
	mat.shader=FINISH
	mat.set_shader_parameter("limestone",Color(color))
	mat.set_shader_parameter("finish_map",preload("res://city_noise.res"))
	mat.set_shader_parameter("center",at)
	part(at,dimensions,color).material_override=mat

func mall_sign(at:Vector3, words:String, pixel:float, heading:float) -> void:
	var face:=Label3D.new()
	face.text=words
	face.font_size=58
	face.pixel_size=pixel
	face.outline_size=3
	face.modulate=Color("#f4ece0")
	add_child(face)
	face.position=at
	face.rotation.y=heading

# The side galleries connect only beyond the two ends of the escalators.
# Route through the centre of a shop opening before turning down the aisle.
func gallery_target(at:Vector3, goal:Vector3) -> Vector3:
	var here := to_local(at)
	var there := to_local(goal)
	var start_side := signf(here.x)
	var end_side := signf(there.x)
	var here_door := -17.2+clampf(roundf((here.z+17.2)/8.1),0,4)*8.1
	var goal_door := -17.2+clampf(roundf((there.z+17.2)/8.1),0,4)*8.1
	if absf(here.x)>14.1:
		if absf(there.x)>14.1 and start_side==end_side and here_door==goal_door: return goal
		return to_global(Vector3(start_side*13.4,here.y,here_door))
	var shop := absf(there.x)>14.1
	var target_z := goal_door if shop else there.z
	var side_aisle := absf(there.x)>7.8
	var near_side := absf(here.x)>8.95
	if side_aisle and near_side and start_side==end_side:
		if shop and absf(here.z-target_z)>0.68:
			return to_global(Vector3(end_side*10.4,here.y,target_z))
		if shop and absf(here.x)<13.35:
			return to_global(Vector3(end_side*14.0,here.y,target_z))
		return goal
	if absf(here.z)<10.85:
		var crossing := 12.35 if here.z+target_z>=0 else -12.35
		if not side_aisle and absf(target_z)>10: crossing = signf(target_z)*12.35
		if near_side or absf(here.x)>7.8:
			return to_global(Vector3(start_side*10.4,here.y,crossing))
		if here.y<2.0 and side_aisle:
			return to_global(Vector3(0,here.y,crossing))
	elif side_aisle:
		return to_global(Vector3(end_side*10.4,here.y,signf(here.z)*12.35))
	elif here.z*target_z<0 and absf(target_z)>10.0 and here.y>2.0:
		var aisle_side := 1.0 if here.x>=0 else -1.0
		var corner := Vector3(aisle_side*10.4,here.y,target_z if near_side else signf(here.z)*12.35)
		return to_global(corner)
	return goal

func storefront(side:int,z:float,y:float,words:String,color:String) -> void:
	# Each unit is a walk-in shop: walls divide neighbouring units, with a
	# clear doorway and a counter whose collider matches its visible geometry.
	for offset in [-3.45,3.45]:
		part(Vector3(side*16.3,y+1.55,z+offset),Vector3(3.1,3.1,0.14),"#d3d0c6",true)
	part(Vector3(side*14.75,y+2.90,z),Vector3(0.15,0.48,6.85),color,true)
	mall_sign(Vector3(side*14.61,y+2.90,z),words,0.006,-side*PI*0.5)
	for offset in [-3.38,-1.72,1.72,3.38]:
		part(Vector3(side*14.79,y+1.42,z+offset),Vector3(0.16,2.84,0.12),"#879b98",true)
	for offset in [-2.55,2.55]:
		part(Vector3(side*14.80,y+0.13,z+offset),Vector3(0.15,0.26,1.65),"#889b97",true)
		part(Vector3(side*14.80,y+2.65,z+offset),Vector3(0.15,0.15,1.65),"#879b98",true)
		var pane:=part(Vector3(side*14.80,y+1.38,z+offset),Vector3(0.08,2.25,1.6),"#86a8a7",true)
		glass(pane,0.34)
	part(Vector3(side*16.25,y+0.52,z+1.3),Vector3(0.5,1.04,2.0),"#827568",true)
	part(Vector3(side*16.25,y+1.08,z+1.3),Vector3(0.58,0.12,2.1),"#e1d7c4",true)
	part(Vector3(side*16.25,y+1.225,z+1.25),Vector3(0.32,0.17,0.40),"#394e50")
	dress_window(side,z,y,words,color)
	if words in ["АПТЕКА","КОФЕ","КАФЕ","ДОМ"]:
		return
	var display := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(5.5,1.75)
	display.mesh = quad
	var goods_mat := StandardMaterial3D.new()
	goods_mat.albedo_texture = preload("res://mall_clothing_display.png") if words in ["ОДЕЖДА","ОБУВЬ","ДЕТЯМ"] else preload("res://grocery_shelves.png")
	goods_mat.roughness = 0.9
	display.material_override = goods_mat
	add_child(display)
	display.position = Vector3(side*17.76,y+1.35,z)
	display.rotation.y = -side*PI*0.5

func bench(at:Vector3) -> void:
	part(at+Vector3(0,0.48,0),Vector3(2.6,0.18,0.75),"#8e6d59",true)
	part(at+Vector3(0,0.89,-0.30),Vector3(2.6,0.70,0.12),"#9f7861",true)
	for i in 6:
		decor.box(at+Vector3(0,0.578,-0.23+i*0.10),Vector3(2.62,0.034,0.083),"#b48258")
		decor.box(at+Vector3(0,0.626+i*0.108,-0.226),Vector3(2.62,0.087,0.034),"#a06b44")
	for x in [-1.0,1.0]:
		part(at+Vector3(x,0.22,0),Vector3(0.09,0.44,0.6),"#586560")

func plant(at:Vector3) -> void:
	part(at+Vector3(0,0.45,0),Vector3(0.75,0.90,0.75),"#a9a195",true)
	decor.box(at+Vector3.UP*0.91,Vector3(0.79,0.05,0.79),"#514537")
	for i in 3:
		decor.box(at+Vector3.UP*(0.12+0.33*i),Vector3(0.77,0.042,0.77),"#78644e")
	for i in 16:
		var a:=i*2.4
		var h:=0.92+0.15*(i%4)
		var rot:=Vector3(0,a,0.28+0.23*(i%3))
		var pos:=at+Vector3.UP*0.91+Basis.from_euler(rot)*Vector3.UP*h*0.42
		decor.piece(decor.BALL,pos,Vector3(0.16,h,0.12),Color(["#435e35","#577a42","#79a458"][i%3]),rot)

func ramp(x:float) -> void:
	var angle:=atan2(4.1,21.0)
	var basis:=Basis(Vector3.RIGHT,angle)
	var center:=Vector3(x,2.06,0.5)
	var length:=sqrt(21.0*21.0+4.1*4.1)
	var slope:=part(center,Vector3(2.2,0.18,length),"#777d79")
	slope.rotation.x=angle
	var shape:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=Vector3(2.2,0.18,length)
	shape.shape=box
	walls.add_child(shape)
	shape.position=center
	shape.rotation.x=angle
	for side in [-1,1]:
		var rail:=part(center+basis*Vector3(side*1.05,0.58,0),Vector3(0.12,1.0,length),"#647a79")
		rail.rotation.x=angle
		decor.box(center+basis*Vector3(side*1.05,1.096,0),Vector3(0.16,0.07,length),"#202529",Vector3(angle,0,0))
		decor.piece(decor.LIT,center+basis*Vector3(side*1.05,0.94,0),Vector3(0.132,0.037,length),Color("#ffda9a"),Vector3(angle,0,0))
		var guard:=CollisionShape3D.new()
		var rail_box:=BoxShape3D.new()
		rail_box.size=Vector3(0.12,1.0,length)
		guard.shape=rail_box
		walls.add_child(guard)
		guard.position=rail.position
		guard.rotation.x=angle
	# The entire set of treads moves by one pitch, then wraps.
	var marks := MultiMeshInstance3D.new()
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = unit
	batch.instance_count = 44
	for i in batch.instance_count:
		batch.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(1.96,0.02,0.025)),
			Vector3(0,0.105,-length*0.5+i*length/44.0)))
	marks.multimesh = batch
	var finish := StandardMaterial3D.new()
	finish.albedo_color = Color("#c5c9c1")
	marks.material_override = finish
	marks.transform = Transform3D(basis,center)
	add_child(marks)
	escalators.append({"x":x,"center":center,"basis":basis,"length":length,"marks":marks,"phase":0.0,"direction":-1.0 if x<0 else 1.0})

func update_escalators(delta:float) -> void:
	if escalators.is_empty() or not city.player.active:return
	if city.services.current_room!=self and city.player.global_position.distance_squared_to(global_position)>60.0*60.0:return
	var riders:Array=[city.player]
	riders.append_array(city.crowd.agents)
	for belt in escalators:
		var spacing:float=belt.length/44.0
		belt.phase=fposmod(float(belt.phase)+float(belt.direction)*ESCALATOR_SPEED*delta,spacing)
		belt.marks.position=belt.center+belt.basis*Vector3(0,0,belt.phase)
		var movement:Vector3=belt.basis*Vector3(0,0,float(belt.direction)*ESCALATOR_SPEED*delta)
		movement=global_basis*movement
		for actor in riders:
			if not is_instance_valid(actor) or not actor is CharacterBody3D or not actor.is_on_floor():continue
			if is_instance_valid(actor.get("ragdoll")) or actor.get("dead")==true:continue
			if actor==city.player and (actor.car_phase!=actor.CarPhase.FOOT or is_instance_valid(actor.riding_tram) or is_instance_valid(actor.piloted_heli)):continue
			var at:=to_local(actor.global_position)
			var expected:=0.10+(11.0-at.z)*4.1/21.0
			if absf(at.x-float(belt.x))<0.92 and at.z> -9.95 and at.z<10.95 and absf(at.y-expected)<0.35:
				actor.move_and_collide(movement)

func dress_window(side: int, z: float, y: float, words: String, color: String) -> void:
	var d = decor
	var wall := Vector3(side*17.73,y,z)
	var coffee := words in ["КОФЕ","КАФЕ"]
	var fashion := words in ["ОДЕЖДА","ОБУВЬ","ДЕТЯМ"]
	var accent: String = {"АПТЕКА":"#29856d","КАФЕ":"#933e30","КОФЕ":"#694632","ДОМ":"#50635b"}.get(words,color)
	var sign_yaw := -side*PI/2
	d.box(Vector3(side*14.64,y+2.9,z),Vector3(0.048,0.46,6.83),accent)
	d.glow(Vector3(side*14.66,y+2.64,z),Vector3(0.08,0.03,6.8))
	d.box(Vector3(side*15.99,y+0.58,z+1.3),Vector3(0.026,0.87,1.98),accent)
	for i in 12:
		d.box(Vector3(side*15.96,y+0.58,z+0.42+i*0.16),Vector3(0.035,0.81,0.032),"#d5a974")
	d.box(wall+Vector3(0,0.26,0),Vector3(0.12,0.52,5.7),accent)
	d.box(wall+Vector3(0,2.38,0),Vector3(0.15,0.15,5.7),accent)
	d.glow(wall+Vector3(-side*0.085,2.32,0),Vector3(0.05,0.025,5.53))
	for offset in [-2.81,2.81]:
		d.box(wall+Vector3(0,1.34,offset),Vector3(0.15,2.08,0.08),accent)
	if coffee:
		d.box(wall+Vector3(0,1.42,0),Vector3(0.10,1.76,5.55),"#283f3a")
		d.caption(wall+Vector3(-side*0.06,1.97,0),"ЭСПРЕССО     /     КАПУЧИНО     /     ЛАТТЕ",0.185,sign_yaw)
		d.caption(wall+Vector3(-side*0.06,1.55,0),"СВЕЖАЯ ВЫПЕЧКА    •    КОФЕ С СОБОЙ",0.13,sign_yaw,"#efbb7f")
		d.box(wall+Vector3(-side*0.10,0.9,0),Vector3(0.25,0.75,5.54),"#78533e")
	else:
		if not fashion and words != "ПРОДУКТЫ":
			for i in 3:
				var pos := wall+Vector3(-side*0.08,0.62+i*0.55,0)
				d.box(pos,Vector3(0.25,0.045,5.46),"#b18960")
				for j in 13:
					var item := pos+Vector3(0,0.185,-2.46+0.41*j)
					d.box(item,Vector3(0.22,0.32,0.32),"#efe7cb")
					d.box(item+Vector3(-side*0.117,0,0),Vector3(0.022,0.13,0.31),[accent,"#cf8c68","#8eacc0"][(i+j)%3])
	# Set the display plinth inside the fixed window bays, behind the breakable panes.
	for offset in [-2.56,2.56]:
		var base := Vector3(side*15.14,y,z+offset)
		d.box(base+Vector3.UP*0.36,Vector3(0.49,0.68,1.44),accent)
		d.box(base+Vector3.UP*0.73,Vector3(0.52,0.06,1.48),"#d6b384")
		d.block(base+Vector3.UP*0.39,Vector3(0.52,0.76,1.48))
		if words=="АПТЕКА":
			d.box(base+Vector3.UP*1.14,Vector3(0.15,0.76,0.25),"#62c997")
			d.box(base+Vector3.UP*1.14,Vector3(0.14,0.25,0.74),"#62c997")
		elif coffee:
			for i in 3:
				var cup := base+Vector3(0,0.91,(i-1)*0.4)
				d.round_piece(cup,Vector3(0.20,0.30,0.20),"#fff0cc")
				d.round_piece(cup,Vector3(0.21,0.12,0.21),accent)
				d.round_piece(cup+Vector3.UP*0.16,Vector3(0.22,0.035,0.22),"#483930")
		elif fashion:
			for i in 4:
				d.box(base+Vector3(0,0.81+0.10*i,-0.28),Vector3(0.38,0.098,0.59),[accent,"#e3cfb6","#753f48","#515971"][i])
			d.box(base+Vector3(0,0.96,0.35),Vector3(0.26,0.40,0.50),"#c08752")
			d.round_piece(base+Vector3(0,1.17,0.35),Vector3(0.23,0.04,0.23),"#6e4733",Vector3(0,0,PI/2))
		else:
			d.plant(base+Vector3.UP*0.76,0.85)
