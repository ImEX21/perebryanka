extends CanvasLayer

const UI = preload("res://city_ui.gd")

const Controls = preload("res://control_bindings.gd")
const Car = preload("res://sedan.gd")
const Bounds = preload("res://map_bounds.gd")
var city:Node3D
var panel:PanelContainer
var input:LineEdit
var status:Label

func configure(world:Node3D) -> void:
	city=world
	layer=25
	panel=PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	panel.offset_left=-260
	panel.offset_right=260
	panel.offset_top=28
	panel.offset_bottom=118
	panel.theme = UI.create_theme()
	panel.add_theme_stylebox_override("panel",UI.surface(UI.PANEL,UI.LINE,12))
	add_child(panel)
	var content:=VBoxContainer.new()
	panel.add_child(content)
	input=LineEdit.new()
	input.placeholder_text="Введите чит-код и нажмите Enter"
	input.max_length=64
	input.custom_minimum_size=Vector2(470,36)
	input.text_submitted.connect(submit)
	content.add_child(input)
	status=Label.new()
	status.text="F1 или Esc — закрыть"
	content.add_child(status)
	panel.hide()

func is_open() -> bool:
	return panel.visible

func open() -> void:
	panel.show()
	input.clear()
	status.text="F1 или Esc — закрыть"
	city.player.active=false
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	input.grab_focus()

func close() -> void:
	panel.hide()
	input.release_focus()
	city.player.active=true
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func submit(value:String) -> void:
	var command:=value.strip_edges().to_lower()
	if command=="money":
		city.player.money+=1000
		status.text="Получено 1000 руб."
	elif command=="kit":
		city.player.give_kit()
		status.text="Всё оружие, броня, 25 пластин, 30 таблеток и 10 гранат"
	elif command=="key":
		if city.player.gold_key:
			status.text="Ключ от хранилища банка уже есть"
		else:
			city.player.gold_key=true
			status.text="Получен ключ от хранилища банка"
	elif command in ["car","scar","bike","heli"]:
		status.text = summon(command)
	elif command == "rocketgun":
		city.player.give_rocketgun()
		status.text = "Ракетный пулемёт · %s — колесо оружия" % Controls.display("wheel")
		if city.player.owns_trade_weapon("machine_gun"): status.text += " · 2 — смена"
	elif command == "ui":
		city.toggle_hud()
		close()
		return
	elif not command.is_empty():
		status.text="Неизвестный чит-код"
	input.clear()

func summon(command:String) -> String:
	var hero = city.player
	var heli := command == "heli"
	var bike := command == "bike"
	var size := Vector3(10.4,4.0,12.0) if heli else (Vector3(1.25,1.8,2.7) if bike else Vector3(2.5,2.0,5.1))
	var heading:float = hero.yaw
	var frame := Basis(Vector3.UP,heading)
	var at := open_site(hero.global_position,frame,size)
	if not at.is_finite():
		return "Мало места впереди. Повернись к открытой площадке"
	if heli:
		city.get_node("PoliceAir").summon(at,heading)
		return "Вертолёт готов · ключ не нужен"
	var style:int
	match command:
		"bike": style = [Car.Style.ROADSTER,Car.Style.SCRAMBLER].pick_random()
		"scar": style = Car.Style.SPORT
		_: style = [Car.Style.SEDAN,Car.Style.ESTATE,Car.Style.TAXI,Car.Style.SPORT].pick_random()
	var vehicle:Node3D = city.vehicles.spawn(at,heading,false,style)
	vehicle.set_meta("summoned",true)
	if bike: return "Мотоцикл · зажми %s на ходу" % Controls.display("crouch")
	return "Спорткар · %s для турбо" % Controls.display("run") if style==Car.Style.SPORT else "Машина готова"

func open_site(origin:Vector3, frame:Basis, size:Vector3) -> Vector3:
	var space := city.get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	query.shape = shape
	var margin := size.z*0.7
	var distance := size.z*0.5+1.6
	for step in 4:
		for side in [0,-1,1,-2,2]:
			var point := origin + frame*Vector3(side*size.x*0.66,0,-distance-step*size.z*0.8)
			if point.x<Bounds.MIN_X+margin or point.x>Bounds.MAX_X-margin or point.z<Bounds.MIN_Z+margin or point.z>Bounds.MAX_Z-margin:continue
			var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(point+Vector3.UP*1.35,point-Vector3.UP*5,1))
			if ground.is_empty() or ground.normal.y < 0.96: continue
			var site:Vector3 = ground.position
			if absf(site.y-origin.y)>2.0 or city.water_system.exposed_water(site):continue
			query.transform = Transform3D(frame,site+Vector3.UP*(size.y*0.5+0.12))
			if not space.intersect_shape(query,1).is_empty():continue
			if not space.intersect_ray(PhysicsRayQueryParameters3D.create(origin+Vector3.UP,site+Vector3.UP,1)).is_empty():continue
			return site+Vector3.UP*0.035
	return Vector3.INF
