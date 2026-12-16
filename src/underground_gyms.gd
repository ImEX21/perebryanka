extends Node3D

const UI = preload("res://city_ui.gd")

const Controls=preload("res://control_bindings.gd")
const SITES:=[Vector3(-49.125,0,-162.522),Vector3(-576.386,0,181.602)]
const HEADINGS:=[2.37534,1.96382]
const NAMES:={"treadmill":"Беговая дорожка","bench":"Жим лёжа","abs":"Пресс","locker":"Шкафчик"}
var city:Node3D
var gyms:Array[Node3D]=[]
var stations:Array[Dictionary]=[]
var patrons:Dictionary={}
var panel:PanelContainer
var title:Label
var status:Label
var choices:HBoxContainer
var meter:GymMeter
var active_station:Dictionary={}
var phase:=""
var difficulty:=1
var elapsed:=0.0
var hits:=0
var misses:=0
var last_cycle:=-1
var goal:=0
var original_camera:=0
var original_yaw:=0.0
var original_pitch:=0.0
var setup_from:=Vector3.ZERO
var setup_time:=0.0

class GymMeter extends Control:
	var marker:=0.0
	var window:=0.10
	var progress:=0.0
	var timing:=true
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO,size),Color("#1b2b30"))
		if timing:
			draw_rect(Rect2(size.x*(0.5-window),0,size.x*window*2,size.y),Color("#c89a59"))
			draw_rect(Rect2(size.x*marker-3,0,6,size.y),Color("#f5f2df"))
		else:
			draw_rect(Rect2(0,0,size.x*progress,size.y),Color("#d2a86b"))

func configure(world:Node3D) -> void:
	city=world
	for i in SITES.size():
		var gym:=Node3D.new()
		gym.name="Подпольный зал %d" % (i+1)
		gym.position=SITES[i]
		gym.rotation.y=HEADINGS[i]
		add_child(gym)
		gyms.append(gym)
		build_gym(gym)
	build_interface()

func material(color:String,emission:=false) -> StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_color=Color(color)
	m.roughness=0.88
	if emission:
		m.emission_enabled=true
		m.emission=m.albedo_color
		m.emission_energy_multiplier=1.5
	return m

func box(parent:Node3D, at:Vector3, dimensions:Vector3, mat:Material, solid:=false) -> MeshInstance3D:
	var item:=MeshInstance3D.new()
	var mesh:=BoxMesh.new()
	mesh.size=dimensions
	item.mesh=mesh
	item.material_override=mat
	item.position=at
	item.visibility_range_end=150.0
	if dimensions.x*dimensions.y*dimensions.z<0.12:
		item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(item)
	if solid:
		var body:=StaticBody3D.new()
		var collision:=CollisionShape3D.new()
		var shape:=BoxShape3D.new()
		shape.size=dimensions
		collision.shape=shape
		body.position=at
		body.add_child(collision)
		parent.add_child(body)
	return item

func cylinder(parent:Node3D, at:Vector3, radius:float, height:float, mat:Material, rotation:=Vector3.ZERO) -> MeshInstance3D:
	var item:=MeshInstance3D.new()
	var mesh:=CylinderMesh.new()
	mesh.top_radius=radius
	mesh.bottom_radius=radius
	mesh.height=height
	mesh.radial_segments=12
	item.mesh=mesh
	item.material_override=mat
	item.position=at
	item.rotation=rotation
	item.visibility_range_end=150.0
	item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(item)
	return item

func wall_label(parent:Node3D, text:String, at:Vector3, yaw:float, font_size:=32, tint:=Color.WHITE) -> void:
	var label:=Label3D.new()
	label.text=text
	label.font_size=font_size
	label.pixel_size=0.004
	label.modulate=tint
	label.outline_size=3
	label.visibility_range_end=100.0
	label.position=at
	label.rotation.y=yaw
	parent.add_child(label)

func build_gym(gym:Node3D) -> void:
	var concrete:=material("#777d79")
	var wall:=material("#a49d88")
	var dark:=material("#293236")
	var red:=material("#8b3933" if gyms.size()==1 else "#245b65")
	var steel:=material("#808784")
	var lamp:=material("#eee7ce",true)
	var rubber:=material("#272e30")
	var matting:=material("#414a49")
	var wood:=material("#8b7357")
	var paper:=material("#d0c3a5")
	var glass:=material("#718a8c")
	var blue:=material("#526a70")
	box(gym,Vector3(0,-0.01,0),Vector3(12,0.10,10),concrete,true)
	box(gym,Vector3(0,3.55,0),Vector3(12.2,0.18,10.2),dark,true)
	box(gym,Vector3(0,1.75,-5),Vector3(12,3.5,0.18),wall,true)
	for side in [-1,1]:
		box(gym,Vector3(side*6,1.75,0),Vector3(0.18,3.5,10),wall,true)
		box(gym,Vector3(side*3.65,1.75,5),Vector3(4.7,3.5,0.18),wall,true)
	box(gym,Vector3(0,3.15,5),Vector3(2.6,0.70,0.18),wall,true)
	# Rubber workout zones sit just above the concrete floor, leaving a clear aisle.
	box(gym,Vector3(-3.4,0.047,-2.55),Vector3(3.9,0.012,2.65),matting)
	box(gym,Vector3(2.3,0.047,-2.55),Vector3(5.1,0.012,2.65),matting)
	box(gym,Vector3(0,0.048,4.35),Vector3(2.15,0.014,0.85),rubber)
	for x in [-5.0,-4.0,-3.0,-2.0,0.0,1.0,2.0,3.0,4.0,5.0]:
		box(gym,Vector3(x,0.056,-2.55),Vector3(0.012,0.004,2.55),dark)
	for x in [-3.5,0.0,3.5]:box(gym,Vector3(x,3.43,0),Vector3(1.7,0.06,0.18),lamp)
	var local_lights:Array[OmniLight3D]=[]
	for x in [-3.2,3.2]:
		var light:=OmniLight3D.new()
		light.position=Vector3(x,3.2,0)
		light.omni_range=7.5
		light.light_energy=0.65
		light.shadow_enabled=false
		light.visible=false
		light.set_meta("gym_light",true)
		gym.add_child(light)
		local_lights.append(light)
	gym.set_meta("gym_lights",local_lights)
	# Exposed pipes, notices and a small free-weights rack give the room
	# the feel of a converted workshop.
	box(gym,Vector3(0,3.15,-4.82),Vector3(11.6,0.11,0.11),steel)
	for x in [-5.4,5.4]:box(gym,Vector3(x,1.9,-4.80),Vector3(0.10,2.4,0.10),steel)
	for side in [-1,1]:
		box(gym,Vector3(side*5.87,0.58,0),Vector3(0.04,0.82,9.7),blue)
		box(gym,Vector3(side*5.84,1.00,0),Vector3(0.05,0.045,9.7),steel)
	# An old mirror and a training board above the equipment.
	box(gym,Vector3(-2.95,2.23,-4.86),Vector3(3.05,1.30,0.055),dark)
	box(gym,Vector3(-2.95,2.23,-4.82),Vector3(2.90,1.16,0.025),glass)
	for x in [-4.4,-2.95,-1.5]:box(gym,Vector3(x,2.23,-4.79),Vector3(0.035,1.16,0.03),steel)
	box(gym,Vector3(3.0,2.32,-4.85),Vector3(2.5,0.94,0.07),dark)
	box(gym,Vector3(3.0,2.32,-4.80),Vector3(2.32,0.76,0.03),paper)
	wall_label(gym,"РАБОТАЙ НАД СОБОЙ",Vector3(3.0,2.47,-4.76),0.0,27,Color("#343b37"))
	wall_label(gym,"СИЛА  •  ВЫНОСЛИВОСТЬ",Vector3(3.0,2.18,-4.76),0.0,22,Color("#525a50"))
	# Ventilation grille and a rack of spare weight plates on the back wall.
	box(gym,Vector3(5.18,2.55,-4.82),Vector3(0.82,0.46,0.06),dark)
	for x in range(7):box(gym,Vector3(4.87+x*0.10,2.55,-4.77),Vector3(0.035,0.38,0.035),steel)
	box(gym,Vector3(5.27,0.65,-4.53),Vector3(0.07,1.20,0.07),steel)
	for y in [0.35,0.72,1.09]:
		cylinder(gym,Vector3(5.25,y,-4.51),0.23,0.11,rubber,Vector3(PI*0.5,0,0))
		cylinder(gym,Vector3(5.25,y,-4.43),0.055,0.04,steel,Vector3(PI*0.5,0,0))
	box(gym,Vector3(5.78,1.15,0),Vector3(0.10,0.62,2.0),dark)
	for z in [-0.75,-0.25,0.25,0.75]:
		for y in [1.20,1.50]:
			cylinder(gym,Vector3(5.58,y,z),0.035,0.37,steel,Vector3(0,0,PI*0.5))
			for side in [-1,1]:cylinder(gym,Vector3(5.58+side*0.15,y,z),0.105,0.09,rubber,Vector3(0,0,PI*0.5))
	box(gym,Vector3(-5.88,1.95,-0.2),Vector3(0.08,1.05,1.45),red)
	var poster:=Label3D.new()
	poster.text="СИЛА\nИ ХАРАКТЕР" if gyms.size()==1 else "КАЖДЫЙ\nДЕНЬ СИЛЬНЕЕ"
	poster.font_size=42
	poster.pixel_size=0.004
	poster.position=Vector3(-5.82,1.95,-0.2)
	poster.rotation.y=PI*0.5
	gym.add_child(poster)
	box(gym,Vector3(4.5,0.42,3.0),Vector3(1.8,0.12,0.55),red,true)
	for x in [3.8,5.2]:box(gym,Vector3(x,0.22,3.0),Vector3(0.09,0.42,0.42),steel)
	# Bag and bottles are on the bench, outside the exercise and doorway paths.
	box(gym,Vector3(4.15,0.57,3.0),Vector3(0.50,0.18,0.29),dark)
	box(gym,Vector3(4.15,0.65,3.0),Vector3(0.26,0.045,0.21),blue)
	for x in [4.75,5.05]:
		cylinder(gym,Vector3(x,0.60,2.98),0.075,0.24,glass)
		cylinder(gym,Vector3(x,0.745,2.98),0.035,0.05,dark)
	box(gym,Vector3(4.48,0.50,3.0),Vector3(0.28,0.035,0.24),paper)
	box(gym,Vector3(4.48,0.54,3.0),Vector3(0.22,0.035,0.18),paper)
	# Hanging punching bag and wall-mounted safety equipment.
	cylinder(gym,Vector3(-5.42,2.05,1.55),0.26,1.18,red)
	cylinder(gym,Vector3(-5.42,3.05,1.55),0.018,0.82,steel)
	cylinder(gym,Vector3(-5.42,1.47,1.55),0.26,0.07,dark)
	box(gym,Vector3(5.84,1.65,3.98),Vector3(0.08,0.76,0.54),paper)
	wall_label(gym,"ПРАВИЛА ЗАЛА\nУБИРАЙ ЗА СОБОЙ",Vector3(5.77,1.65,3.98),-PI*0.5,21,Color("#333b37"))
	cylinder(gym,Vector3(5.65,0.35,4.48),0.11,0.62,red)
	box(gym,Vector3(5.65,0.71,4.48),Vector3(0.16,0.10,0.15),dark)
	# Two of each machine; one of each stays free for the player.
	for x in [-4.3,-2.5]:
		box(gym,Vector3(x,0.166,-2.5),Vector3(1.05,0.228,2.0),dark,true)
		box(gym,Vector3(x,0.80,-3.35),Vector3(1.10,1.25,0.12),steel,true)
		box(gym,Vector3(x,1.30,-3.27),Vector3(0.75,0.17,0.15),dark)
		box(gym,Vector3(x,1.32,-3.18),Vector3(0.35,0.085,0.025),blue)
		for side in [-1,1]:
			box(gym,Vector3(x+side*0.53,0.81,-2.92),Vector3(0.055,0.80,0.055),steel,true)
			box(gym,Vector3(x+side*0.53,1.19,-2.69),Vector3(0.055,0.055,0.54),steel)
		stations.append({"gym":gym,"kind":"treadmill","point":Vector3(x,0.30,-1.7),"use":Vector3(x,0.30,-2.3),"occupied":x< -4.0})
	for x in [1.0,3.5]:
		box(gym,Vector3(x,0.48,-2.5),Vector3(0.65,0.14,1.7),red,true)
		for side in [-1,1]:box(gym,Vector3(x+side*0.52,0.85,-3.08),Vector3(0.08,1.7,0.08),steel,true)
		var bar:=Node3D.new()
		bar.position=Vector3(x,1.48,-3.08)
		gym.add_child(bar)
		box(bar,Vector3.ZERO,Vector3(1.55,0.07,0.07),dark)
		for side in [-1,1]:cylinder(bar,Vector3(side*0.73,0,0),0.23,0.14,rubber,Vector3(0,0,PI*0.5))
		stations.append({"gym":gym,"kind":"bench","point":Vector3(x,0.05,-1.30),"use":Vector3(x,0.65,-1.65),"occupied":x<2.0,"bar":bar})
	for x in [-1.6,1.3]:
		box(gym,Vector3(x,0.055,1.75),Vector3(0.9,0.03,1.8),red,true)
		stations.append({"gym":gym,"kind":"abs","point":Vector3(x,0.05,2.65),"use":Vector3(x,0.12,2.65),"occupied":x<0.0})
	box(gym,Vector3(-5.22,1.0,3.0),Vector3(1.15,2.0,0.65),steel,true)
	box(gym,Vector3(-5.22,1.08,3.34),Vector3(0.95,1.65,0.04),dark)
	for x in [-5.48,-4.96]:
		box(gym,Vector3(x,1.65,3.37),Vector3(0.25,0.08,0.025),steel)
		box(gym,Vector3(x+0.12,1.05,3.38),Vector3(0.025,0.21,0.03),paper)
	box(gym,Vector3(-4.65,0.14,4.25),Vector3(0.62,0.24,0.37),wood,true)
	box(gym,Vector3(-4.65,0.28,4.25),Vector3(0.65,0.045,0.40),dark)
	# Wall shelf, an old radio and hand-written notices beside the entrance.
	box(gym,Vector3(3.35,1.50,4.78),Vector3(1.70,0.08,0.32),wood)
	box(gym,Vector3(3.05,1.69,4.73),Vector3(0.50,0.30,0.23),dark)
	box(gym,Vector3(3.05,1.70,4.60),Vector3(0.35,0.16,0.025),steel)
	for x in [2.91,3.19]:cylinder(gym,Vector3(x,1.70,4.58),0.055,0.025,rubber,Vector3(PI*0.5,0,0))
	box(gym,Vector3(4.13,2.15,4.86),Vector3(0.90,0.75,0.045),paper)
	wall_label(gym,"РАСПИСАНИЕ\nТРЕНИРОВОК",Vector3(4.13,2.15,4.82),PI,22,Color("#39403b"))
	stations.append({"gym":gym,"kind":"locker","point":Vector3(-4.2,0.05,3),"use":Vector3(-4.2,0.05,3),"occupied":false})
	# Discreet garage entrance, with the training room in the world itself.
	box(gym,Vector3(0,2.73,5.12),Vector3(2.4,0.22,0.18),dark)
	var label:=Label3D.new()
	label.text="МАСТЕРСКАЯ"
	label.font_size=42
	label.pixel_size=0.004
	label.position=Vector3(0,2.73,5.23)
	gym.add_child(label)
	dress_gym(gym)

func build_interface() -> void:
	var layer:=CanvasLayer.new()
	layer.layer=18
	add_child(layer)
	panel=PanelContainer.new()
	layer.add_child(panel)
	panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	panel.offset_left=-220
	panel.offset_right=220
	panel.offset_top=28
	panel.offset_bottom=165
	panel.theme = UI.create_theme()
	panel.add_theme_stylebox_override("panel",UI.surface(UI.PANEL,UI.LINE,18))
	var layout:=VBoxContainer.new()
	layout.add_theme_constant_override("separation",10)
	panel.add_child(layout)
	title=Label.new()
	UI.soft_text(title,23,UI.ACCENT)
	layout.add_child(title)
	status=Label.new()
	status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(status)
	choices=HBoxContainer.new()
	layout.add_child(choices)
	for i in 3:
		var button:=Button.new()
		button.text=["Легко","Средне","Сложно"][i]
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		button.pressed.connect(begin_training.bind(i+1))
		choices.add_child(button)
	var cancel:=Button.new()
	cancel.text="Отмена · Esc"
	cancel.pressed.connect(end_training.bind(false))
	choices.add_child(cancel)
	meter=GymMeter.new()
	meter.custom_minimum_size=Vector2(350,28)
	layout.add_child(meter)
	panel.hide()

func near_station() -> Dictionary:
	var hero=city.player
	if not hero.active or hero.flying or hero.car_phase!=hero.CarPhase.FOOT or is_instance_valid(hero.ragdoll) or hero.training_locked:return {}
	var closest:=1.35*1.35
	var result:Dictionary={}
	for station in stations:
		if station.occupied:continue
		var point:Vector3=station.gym.to_global(station.point)
		var d:float=hero.global_position.distance_squared_to(point)
		if d<closest:
			closest=d
			result=station
	return result

func prompt() -> String:
	var near:=near_station()
	if near.is_empty():return ""
	return "F — переодеться" if near.kind=="locker" else "F — "+NAMES[near.kind]

func interact() -> bool:
	var station:=near_station()
	if station.is_empty():return false
	if station.kind=="locker":
		city.player.change_gym_outfit()
		city.police.show_notice("Спортивная одежда" if city.player.gym_outfit else "Обычная одежда")
		return true
	active_station=station
	phase="choose"
	city.player.training_locked=true
	title.text=NAMES[station.kind]
	status.text=("Выберите скорость" if station.kind=="treadmill" else ("Выберите вес" if station.kind=="bench" else "Выберите сложность"))+"  ·  подготовка: %.1f / 20" % skill()
	for i in 3:
		choices.get_child(i).text=(["4 км/ч","7 км/ч","10 км/ч"][i] if station.kind=="treadmill" else (["10 кг","30 кг","50 кг"][i] if station.kind=="bench" else ["Легко","Средне","Сложно"][i]))
	choices.show()
	meter.hide()
	panel.show()
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	return true

func skill() -> float:
	match active_station.get("kind",""):
		"treadmill":return city.player.gym_speed
		"bench":return city.player.gym_strength
		"abs":return city.player.gym_defense
	return 0.0

func begin_training(level:int) -> void:
	if phase!="choose":return
	difficulty=clampi(level,1,3)
	phase="setup"
	elapsed=0.0
	setup_time=0.0
	hits=0
	misses=0
	last_cycle=-1
	goal=maxi(8,[0,12,22,34][difficulty]-roundi(skill()*0.55)) if active_station.kind=="bench" else 6
	choices.hide()
	meter.timing=active_station.kind!="bench"
	meter.hide()
	original_camera=city.player.camera_mode
	original_yaw=city.player.yaw
	original_pitch=city.player.pitch
	city.player.camera_mode=0
	city.player.yaw=active_station.gym.rotation.y
	city.player.pitch=-0.25
	city.player.orient_camera()
	setup_from=city.player.global_position
	city.player.avatar.rotation.y=active_station.gym.rotation.y+(0.0 if active_station.kind=="treadmill" else PI)
	city.player.avatar.rotation.x=0.0
	status.text="Занимаем место на тренажёре…"
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func _input(event:InputEvent) -> void:
	if phase.is_empty():return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
		end_training(false)
		get_viewport().set_input_as_handled()
	elif phase=="exercise" and event.is_action_pressed("interact"):
		training_press()
		get_viewport().set_input_as_handled()

func training_press() -> void:
	if phase!="exercise":return
	if active_station.kind=="bench":
		hits+=1
	else:
		var cycle:=floori(elapsed*frequency())
		if absf(meter.marker-0.5)<=meter.window and cycle!=last_cycle:
			hits+=1
			last_cycle=cycle
		else:misses+=1
	if hits>=goal:end_training(true)
	elif misses>=3:end_training(false)

func frequency() -> float:
	return maxf(0.55,0.65+difficulty*0.23-skill()*0.018)

func end_training(success:bool) -> void:
	if phase.is_empty():return
	if success:
		var gain:=0.8+difficulty*0.4
		match active_station.kind:
			"treadmill":city.player.gym_speed=minf(20.0,city.player.gym_speed+gain)
			"bench":city.player.gym_strength=minf(20.0,city.player.gym_strength+gain)
			"abs":city.player.gym_defense=minf(20.0,city.player.gym_defense+gain)
		city.police.show_notice("Тренировка завершена")
	elif phase in ["setup","exercise"]:city.police.show_notice("Тренировка не завершена")
	if phase in ["setup","exercise"]:
		if not city.player.custody_lock and city.player.health>0 and not is_instance_valid(city.player.ragdoll):
			city.player.global_position=active_station.gym.to_global(active_station.point)
		city.player.camera_mode=original_camera
		city.player.yaw=original_yaw
		city.player.pitch=original_pitch
		city.player.orient_camera()
		if active_station.kind=="bench" and is_instance_valid(active_station.bar):active_station.bar.position.y=1.48
	city.player.training_locked=false
	city.player.avatar.rotation.x=0.0
	city.player.avatar.animate(0,false,false,false,false,0,1.0)
	phase=""
	active_station={}
	panel.hide()
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED if city.player.active else Input.MOUSE_MODE_VISIBLE

func _physics_process(delta:float) -> void:
	if not is_instance_valid(city):return
	update_patrons(delta)
	if phase not in ["setup","exercise"]:return
	if not city.player.active or city.player.custody_lock or city.player.health<=0 or is_instance_valid(city.player.ragdoll):
		end_training(false)
		return
	if phase=="setup":
		setup_time+=delta
		var t:=smoothstep(0.0,1.0,clampf(setup_time/1.0,0.0,1.0))
		city.player.global_position=setup_from.lerp(active_station.gym.to_global(active_station.use),t)
		city.player.avatar.rotation.x=(0.0 if active_station.kind=="treadmill" else PI*0.5*t)
		city.player.avatar.animate(1.0 if t<0.7 else 0.0,false,false,false,false,0,delta)
		if setup_time>=1.0:
			phase="exercise"
			meter.show()
		return
	elapsed+=delta
	var limit:=12.0 if active_station.kind=="bench" else 20.0
	if elapsed>=limit:
		end_training(false)
		return
	var avatar=city.player.avatar
	if active_station.kind=="treadmill":
		avatar.animate(3.0+difficulty,false,false,false,false,0,delta)
	elif active_station.kind=="bench":
		avatar.animate(0,false,false,false,false,0,delta)
		avatar.bench_pose(active_station.bar,elapsed*5.0)
	else:
		avatar.animate(0,false,false,false,false,0,delta)
		avatar.action_joint("spine",Vector3(-0.5+0.45*sin(elapsed*3),0,0),1.0)
	meter.marker=0.5+0.5*sin(elapsed*frequency()*TAU)
	meter.window=minf(0.18,maxf(0.045,0.13-difficulty*0.025+skill()*0.004))
	meter.progress=clampf(float(hits)/goal,0,1)
	meter.queue_redraw()
	status.text=("Нажимайте %s быстро: %d / %d" % [Controls.display("interact"),hits,goal] if active_station.kind=="bench" else "Нажмите %s в светлой зоне: %d / %d · ошибки %d / 3" % [Controls.display("interact"),hits,goal,misses])+"  ·  %.0f сек." % (limit-elapsed)

func update_patrons(delta:float) -> void:
	for gym in gyms:
		var near:bool=gym.global_position.distance_squared_to(city.player.global_position)<65.0*65.0
		for light in gym.get_meta("gym_lights",[]):
			if is_instance_valid(light) and light.visible!=near:light.visible=near
		if near and not patrons.has(gym):
			var group:Array=[]
			for station in stations:
				if station.gym!=gym or not station.occupied:continue
				var style:Dictionary=city.crowd.random_style()
				style.accessory=0
				var npc=city.crowd.spawn_agent(-1,gym.to_global(station.use),style)
				npc.on_shift=true
				npc.set_meta("gym_role",station.kind)
				if station.kind=="bench":npc.set_meta("gym_bar",station.bar)
				npc.avatar.set_gym_outfit(true)
				if station.kind!="treadmill":
					npc.avatar.rotation.x=PI*0.5
					npc.avatar.rotation.y=PI
				npc.rotation.y=gym.rotation.y
				group.append(npc)
			var walker_style:Dictionary=city.crowd.random_style()
			walker_style.accessory=0
			var walker=city.crowd.spawn_agent(-1,gym.to_global(Vector3(2.84,0.05,2.5)),walker_style)
			walker.on_shift=true
			walker.set_meta("gym_role","walk")
			walker.avatar.set_gym_outfit(true)
			group.append(walker)
			patrons[gym]=group
		elif not near and patrons.has(gym):
			for person in patrons[gym]:
				if not is_instance_valid(person):continue
				if person.dead or is_instance_valid(person.ragdoll) or not person.on_shift:person.on_shift=false
				else:
					city.crowd.agents.erase(person)
					person.queue_free()
			patrons.erase(gym)
		if not patrons.has(gym):continue
		for person in patrons[gym]:
			if not is_instance_valid(person) or person.dead or is_instance_valid(person.ragdoll) or person.recovery_age>=0:continue
			if person.fear>0.0 or person.reaction!=person.Reaction.NONE:
				person.on_shift=false
				continue
			if not person.on_shift:continue
			var role:String=person.get_meta("gym_role","")
			var beat:=Time.get_ticks_msec()*0.003+float(person.get_instance_id()%5)
			if role=="walk":
				var target:Vector3=gym.to_global(Vector3(2.84,0.05,2.2+1.25*sin(beat*0.45)))
				person.move_body(target,delta,person.global_position.distance_squared_to(target)>0.1)
			elif role=="treadmill":person.avatar.animate(3.0,false,false,false,false,0,delta)
			else:
				person.avatar.animate(0,false,false,false,false,0,delta)
				if role=="bench":
					var bar:Node3D=person.get_meta("gym_bar")
					if is_instance_valid(bar):person.avatar.bench_pose(bar,beat*4.0)
				else:person.avatar.action_joint("spine",Vector3(-0.4+0.35*sin(beat*2),0,0),1.0)

func dress_gym(gym: Node3D) -> void:
	var d := preload("res://room_decor.gd").new(gym)
	var stripe := "#ed9c39" if gyms.size()==1 else "#72cec2"
	var paint := "#8a372a" if gyms.size()==1 else "#215362"
	var metal := "#303c40"
	# Conversion of a warehouse bay, with trusses, cable trays and painted lanes.
	for z in [-3.9,-1.7,1.6,3.9]:
		d.box(Vector3(0,3.37,z),Vector3(11.86,0.17,0.14),metal)
		for side in [-1,1]:
			d.box(Vector3(side*5.56,3.04,z),Vector3(0.11,0.92,0.12),metal,Vector3(0,0,side*0.78))
	for side in [-1,1]:
		d.box(Vector3(side*5.87,2.77,0),Vector3(0.05,0.31,9.85),paint)
		d.box(Vector3(side*5.86,2.55,0),Vector3(0.06,0.055,9.85),stripe)
		d.box(Vector3(side*4.85,3.38,0),Vector3(0.09,0.12,9.85),"#71797b")
		d.box(Vector3(side*0.62,0.049,2.36),Vector3(0.035,0.006,2.93),stripe)
		for j in 6:
			d.box(Vector3(side*0.49,0.049,1.11+j*0.47),Vector3(0.19,0.006,0.04),stripe)
		d.box(Vector3(side*1.35,1.37,5.1),Vector3(0.12,2.74,0.06),metal)
		for j in 8:
			d.box(Vector3(side*1.35,0.22+0.29*j,5.14),Vector3(0.12,0.094,0.02),stripe)
	d.box(Vector3(0,0.76,-4.88),Vector3(11.8,1.43,0.05),metal)
	d.box(Vector3(0,1.48,-4.86),Vector3(11.8,0.055,0.05),stripe)
	d.box(Vector3(0.11,2.29,-4.86),Vector3(2.08,1.36,0.06),paint)
	d.caption(Vector3(0.11,2.42,-4.82),"01" if gyms.size()==1 else "02",0.92)
	d.caption(Vector3(0.11,1.86,-4.82),"СПОРТКЛУБ",0.18,0,stripe)
	for x in [-3.4,2.25]:
		d.glow(Vector3(x,3.24,-1.7),Vector3(2.48,0.068,0.1))
		d.box(Vector3(x,0.058,-1.25),Vector3(3.86 if x<0 else 5.08,0.006,0.055),stripe)
	for x in [-4.3,-2.5]:
		d.box(Vector3(x,0.29,-2.43),Vector3(0.81,0.022,1.83),"#101a20")
		for side in [-1,1]:
			d.box(Vector3(x+side*0.47,0.29,-2.43),Vector3(0.06,0.04,1.83),stripe)
			d.box(Vector3(x+side*0.53,0.34,-2.92),Vector3(0.055,0.20,0.055),metal)
		d.caption(Vector3(x,1.32,-3.16),"06:42" if x < -3 else "00:00",0.069,0,"#a4ffe2")
	for x in [1.0,3.5]:
		for z in [-3.1,-1.88]:
			d.box(Vector3(x,0.235,z),Vector3(0.13,0.37,0.13),metal)
			d.box(Vector3(x,0.092,z),Vector3(0.75,0.08,0.16),metal)
		for side in [-1,1]:
			d.box(Vector3(x+side*0.52,1.42,-3.08),Vector3(0.097,0.055,0.21),stripe)
			d.box(Vector3(x+side*0.52,0.10,-3.08),Vector3(0.13,0.1,0.62),metal)
	# Support the rack, make the hanging bag and plates solid.
	for y in [1.08,1.38]:
		d.box(Vector3(5.62,y,0),Vector3(0.51,0.035,2.1),metal)
	for z in [-0.95,0.95]:
		d.box(Vector3(5.67,0.74,z),Vector3(0.26,1.38,0.075),metal)
	d.block(Vector3(5.62,0.84,0),Vector3(0.51,1.57,2.10))
	d.block(Vector3(5.25,0.69,-4.51),Vector3(0.46,1.27,0.24))
	d.block(Vector3(-5.42,2.04,1.55),Vector3(0.47,1.20,0.47))
	d.block(Vector3(5.65,0.40,4.48),Vector3(0.22,0.78,0.22))
	d.block(Vector3(3.35,1.64,4.78),Vector3(1.70,0.38,0.32))
	for y in [1.6,2.47]:
		d.round_piece(Vector3(-5.42,y,1.55),Vector3(0.53,0.065,0.53),stripe)
	for i in 4:
		var x := -4.11+i*0.54
		d.box(Vector3(x,1.07,4.645),Vector3(0.52,2.05,0.50),metal)
		d.box(Vector3(x,1.07,4.38),Vector3(0.48,1.96,0.04),paint if i%2==0 else "#576564")
		d.caption(Vector3(x,1.64,4.35),"%02d" % (i+3),0.12,PI)
		for j in 4:
			d.box(Vector3(x,1.78+j*0.045,4.35),Vector3(0.26,0.02,0.018),metal)
		d.box(Vector3(x-0.15,1.0,4.33),Vector3(0.055,0.17,0.06),stripe)
	d.block(Vector3(-3.30,1.07,4.61),Vector3(2.14,2.05,0.56))
	d.finish()
