extends Node3D

const Helicopter = preload("res://police_helicopter.gd")
const MAX_FLIGHTS := 5
var city: Node3D
var parked: Helicopter
var personal: Array[Helicopter] = []
var pursuit: Helicopter
var pursuers: Array[Helicopter] = []
var retry := 0.0
const BANK_POSTS := [Vector3(-9.8,28.0,7.2),Vector3(9.8,35.0,7.2),Vector3(0,42.0,-7.3)]
var bank_flights := 0
var deployment_delay := 0.0
var reinforcement_in := 30.0
var pad_node: MeshInstance3D
var pad_label: Label3D

func configure(world:Node3D) -> void:
	city=world
	spawn_parked()

func spawn_parked() -> void:
	if is_instance_valid(parked):
		return
	var station:Node3D = city.police.station
	var site := station.to_global(Vector3(-15,0.12,-8))
	var shape:=BoxShape3D.new()
	shape.size=Vector3(7,3.5,8)
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=shape
	query.collision_mask=1|8|16|32
	for offset in [Vector3(-15,0.12,-8),Vector3(15,0.12,-8),Vector3(-17,0.12,0),Vector3(17,0.12,0),Vector3(0,3.7,-1)]:
		var point:Vector3=station.to_global(offset)
		query.transform.origin=point+Vector3.UP*2.0
		if get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
			site=point
			break
	clear_pad(site)
	if is_instance_valid(pad_node):
		pad_node.queue_free()
	if is_instance_valid(pad_label):
		pad_label.queue_free()
	var pad := MeshInstance3D.new()
	pad_node = pad
	var pad_mesh := CylinderMesh.new()
	pad_mesh.top_radius=5.4
	pad_mesh.bottom_radius=5.4
	pad_mesh.height=0.035
	pad.mesh=pad_mesh
	var pad_mat := StandardMaterial3D.new()
	pad_mat.albedo_color=Color("#6a7473")
	pad.material_override=pad_mat
	add_child(pad)
	pad.global_position=Vector3(site.x,site.y-0.10,site.z)
	var sign := Label3D.new()
	pad_label = sign
	sign.text="H"
	sign.font_size=100
	sign.pixel_size=0.035
	sign.outline_size=0
	sign.rotation.x=-PI*0.5
	add_child(sign)
	sign.global_position=Vector3(site.x,site.y-0.07,site.z)
	parked=Helicopter.new()
	parked.city=city
	parked.position=site
	parked.rotation.y=station.rotation.y
	add_child(parked)

func clear_pad(site: Vector3) -> void:
	for piece in city.breakables.pieces:
		if piece.detached or piece.kind != "tree":
			continue
		var point: Vector3 = piece.anchor.origin
		if Vector2(point.x-site.x,point.z-site.z).length_squared()>7.5*7.5:
			continue
		piece.detached=true
		piece.permanently_removed=true
		piece.body.shape_owner_set_disabled(piece.owner,true)
		for item in piece.parts:
			item[0].set_instance_transform(item[1],Transform3D(Basis.from_scale(Vector3.ZERO),item[2].origin))

func _physics_process(delta:float) -> void:
	if not is_instance_valid(city) or not city.player.active:
		return
	var flown:Helicopter = city.player.piloted_heli
	if is_instance_valid(flown):
		flown.global_position.y = maxf(flown.global_position.y,0.05)
	for unit in personal:
		if not unit.piloted and not unit.unmanned_falling and unit.global_position.distance_squared_to(city.player.global_position)>350*350:
			unit.queue_free()
	if city.police.stars<5:
		clear_pursuers()
		reinforcement_in = 30.0
		retry = 0.0
		return
	for i in range(pursuers.size()-1,-1,-1):
		var unit = pursuers[i]
		if not is_instance_valid(unit) or unit.dead:
			pursuers.remove_at(i)
	pursuit = pursuers[0] if not pursuers.is_empty() else null
	if city.police.bank_waiting:
		hold_above_bank(city.police.bank_cordon.bank,delta)
		return
	if bank_flights > 0:
		for unit in pursuers:
			unit.hold_point = Vector3.INF
		bank_flights = 0
		deployment_delay = 0.0
		retry = 8.0
	if city.police.helicopters_sent >= MAX_FLIGHTS or city.police.reinforcements_left<3:
		retry = 0.0
		return
	if pursuers.is_empty():
		retry -= delta
		if retry <= 0:
			spawn_pursuer()
			retry = 8.0
			reinforcement_in = 30.0
	elif is_instance_valid(city.player.piloted_heli):
		reinforcement_in -= delta
		if reinforcement_in <= 0:
			spawn_pursuer()
			reinforcement_in = 30.0
	else:
		reinforcement_in = 30.0

func hold_above_bank(bank: Node3D, delta: float) -> void:
	if bank_flights == 0:
		# Retask existing flights before requesting additional crews.
		for unit in pursuers:
			var slot := bank_flights
			var post: Vector3 = BANK_POSTS[slot % BANK_POSTS.size()]
			unit.hold_point = bank.to_global(post+Vector3.UP*(slot/3)*22.0)
			bank_flights += 1
	if bank_flights >= BANK_POSTS.size() or city.police.helicopters_sent >= MAX_FLIGHTS: return
	deployment_delay -= delta
	if deployment_delay > 0.0 or not city.police.bank_crew_available(3): return
	var destination := bank.to_global(BANK_POSTS[bank_flights])
	spawn_pursuer(destination)
	bank_flights += 1
	deployment_delay = 0.35

func spawn_pursuer(hold := Vector3.INF) -> void:
	if city.police.helicopters_sent >= MAX_FLIGHTS or city.police.reinforcements_left<3:return
	city.police.reserve_reinforcements(3)
	# Separate consecutive launches vertically even when several crews leave together.
	var at: Vector3 = city.police.station.global_position + Vector3.UP * (65.0 + 13.0 * city.police.helicopters_sent)
	city.police.helicopters_sent += 1
	var unit := Helicopter.new()
	unit.city=city
	unit.pursuing=true
	unit.hold_point = hold
	var slot := pursuers.size()
	var slot_angle := float(slot) * 2.4
	unit.chase_offset = Vector3(cos(slot_angle)*24.0, float(slot%3)*5.0, sin(slot_angle)*24.0)
	unit.position=at
	add_child(unit)
	pursuers.append(unit)
	if not is_instance_valid(pursuit):
		pursuit=unit

func has_nearby_pursuer(at:Vector3,radius:float) -> bool:
	for unit in pursuers:
		if is_instance_valid(unit) and not unit.dead and unit.pilot_health>0 and unit.global_position.distance_squared_to(at)<radius*radius:
			return true
	return false

func can_see_player() -> bool:
	var hero = city.player
	for unit in pursuers:
		if not is_instance_valid(unit) or unit.dead or unit.pilot_health<=0 or unit.global_position.distance_squared_to(hero.global_position)>160.0*160.0:
			continue
		var query := PhysicsRayQueryParameters3D.create(unit.global_position+Vector3.UP,hero.global_position+Vector3.UP,1,[unit.get_rid(),hero.get_rid()])
		if get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			return true
	return false

func clear_pursuers() -> void:
	for unit in pursuers:
		if is_instance_valid(unit):
			unit.queue_free()
	pursuers.clear()
	pursuit=null
	bank_flights = 0
	deployment_delay = 0.0

func summon(at:Vector3, heading:float) -> void:
	var unit := Helicopter.new()
	unit.city = city
	unit.summoned = true
	unit.position = at
	unit.rotation.y = heading
	add_child(unit)
	personal.append(unit)
	unit.tree_exiting.connect(func(): personal.erase(unit),CONNECT_ONE_SHOT)

func nearby_helicopter() -> Helicopter:
	if city.player.flying: return null
	var closest:Helicopter
	var distance := 5.5*5.5
	if is_instance_valid(parked) and not parked.dead:
		var gap := parked.global_position.distance_squared_to(city.player.global_position)
		if gap < distance:
			closest = parked
			distance = gap
	for unit in personal:
		if unit.dead or unit.is_queued_for_deletion():continue
		var gap := unit.global_position.distance_squared_to(city.player.global_position)
		if gap < distance:
			closest = unit
			distance = gap
	return closest

func prompt() -> String:
	if is_instance_valid(city.player.piloted_heli):
		if not city.player.piloted_heli.summoned and not city.player.helicopter_key_owned:
			return "Нужен ключ от вертолёта · F — выйти"
		if city.player.piloted_heli.rotor_power<0.98:
			return "Вертолёт заводится · раскрутка винта %d%%" % roundi(city.player.piloted_heli.rotor_power*100.0)
		return "F   Покинуть вертолёт · W/S — полёт · A/D — поворот · Пробел/Ctrl — высота"
	var unit := nearby_helicopter()
	if unit:
		return "F   Сесть в вертолёт" if unit.summoned else "F   Угнать вертолёт"
	return ""

func interact() -> bool:
	if is_instance_valid(city.player.piloted_heli):
		leave_helicopter(false)
		return true
	var unit := nearby_helicopter()
	if not unit or city.player.car_phase != city.player.CarPhase.FOOT or is_instance_valid(city.player.ragdoll):
		return false
	unit.piloted = true
	city.player.piloted_heli = unit
	city.player.collider.set_deferred("disabled",true)
	city.player.camera_arm.add_excluded_object(unit.get_rid())
	city.player.avatar.hide()
	if not unit.summoned:
		unit.set_meta("stolen",true)
		city.police.report_helicopter_theft(unit)
		if not city.player.helicopter_key_owned:
			city.police.show_notice("Для запуска нужен ключ от вертолёта")
	return true

func leave_helicopter(crashed:bool) -> void:
	var hero = city.player
	var heli = hero.piloted_heli
	if not is_instance_valid(heli):
		hero.piloted_heli=null
		return
	var start:Vector3=heli.global_position+heli.global_basis.x*2.2+Vector3.UP*0.3
	var launch:Vector3=heli.motion
	heli.piloted=false
	var below:=PhysicsRayQueryParameters3D.create(heli.global_position+Vector3.UP*0.3,heli.global_position-Vector3.UP*3.0,1,[heli.get_rid()])
	if not crashed and get_world_3d().direct_space_state.intersect_ray(below).is_empty():
		heli.unmanned_falling=true
	hero.piloted_heli=null
	hero.camera_arm.remove_excluded_object(heli.get_rid())
	hero.global_position=start
	hero.avatar.show()
	hero.velocity=launch+Vector3.UP*1.0
	hero.fall_peak=start.y
	hero.helicopter_freefall=not crashed and start.y>3.0
	hero.collider.set_deferred("disabled",false)
	hero.add_collision_exception_with(heli)
	heli.add_collision_exception_with(hero)
	get_tree().create_timer(3.0).timeout.connect(restore_exit_collision.bind(hero.get_instance_id(),heli.get_instance_id()))
	if crashed or ((start.y>3.0 or launch.length()>7) and not hero.parachute_owned):
		hero.begin_fall()
		if is_instance_valid(hero.ragdoll):hero.ragdoll.clear_vehicle_temporarily(heli)

func restore_exit_collision(hero_id:int,heli_id:int) -> void:
	var hero:=instance_from_id(hero_id)
	var heli:=instance_from_id(heli_id)
	if is_instance_valid(hero) and is_instance_valid(heli):
		hero.remove_collision_exception_with(heli)
		heli.remove_collision_exception_with(hero)

func clear_scene() -> void:
	if is_instance_valid(city.player.piloted_heli):
		leave_helicopter(false)
	for unit in personal: unit.queue_free()
	clear_pursuers()
	reinforcement_in = 30.0
	retry = 0.0
	if is_instance_valid(parked) and (parked.piloted or parked.get_meta("stolen",false)):
		parked.queue_free()
		parked=null
	if not is_instance_valid(parked):
		get_tree().create_timer(0.7).timeout.connect(spawn_parked)
