extends Node3D

const SURFACE:=0.008
var city:Node3D
var regions:Array[Dictionary]=[]
var scan_timer:=0.0
var player_swimming:=false
var debris_bodies:Array[RigidBody3D]=[]

func configure(world:Node3D,raw:Array,spacing:float) -> void:
	city=world
	city.breakables.debris_created.connect(track_debris)
	for area in raw:
		var polygon:=PackedVector2Array()
		var low:=Vector2(INF,INF)
		var high:=Vector2(-INF,-INF)
		for p in area:
			var point:=Vector2(p[0],p[1])*spacing
			polygon.append(point)
			low=low.min(point)
			high=high.max(point)
		if polygon.size()>=3:regions.append({"ring":polygon,"rect":Rect2(low,high-low)})

func track_debris(_at:Vector3,body:RigidBody3D) -> void:
	debris_bodies.append(body)

func contains(at:Vector3) -> bool:
	var p:=Vector2(at.x,at.z)
	for area in regions:
		if area.rect.has_point(p) and Geometry2D.is_point_in_polygon(p,area.ring):return true
	return false

func exposed_water(at:Vector3) -> bool:
	# Mapped roads, paths and sidewalks drawn over a river are bridges, not water.
	if not contains(at):
		return false
	return at.y < -0.15 or not is_instance_valid(city.ground_levels) or city.ground_levels.sample(at) < preload("res://ground_levels.gd").PATH

func ground_exceptions(body:PhysicsBody3D,enabled:bool) -> void:
	for ground in city.ground_colliders:
		if not is_instance_valid(ground):continue
		if enabled:body.add_collision_exception_with(ground)
		else:body.remove_collision_exception_with(ground)

func exit_swim(hero:CharacterBody3D, lift_to_shore:=true) -> void:
	if not player_swimming:return
	player_swimming=false
	ground_exceptions(hero,false)
	if lift_to_shore and hero.global_position.y<SURFACE:
		hero.global_position.y=SURFACE+0.07
	hero.velocity.y=maxf(hero.velocity.y,0.0)
	hero.fall_peak=hero.global_position.y

func update_player(hero:CharacterBody3D,delta:float) -> bool:
	if not hero.active or hero.custody_lock or hero.flying or is_instance_valid(hero.ragdoll) or hero.recovery_age>=0.0 or hero.car_phase!=hero.CarPhase.FOOT or is_instance_valid(hero.piloted_heli) or is_instance_valid(hero.riding_tram):
		exit_swim(hero,false)
		return false
	var position:Vector3=hero.global_position
	if position.y>0.65 or position.y< -5.0 or not exposed_water(position):
		exit_swim(hero)
		return false
	if not player_swimming:
		player_swimming=true
		ground_exceptions(hero,true)
		hero.close_parachute()
		hero.helicopter_freefall=false
		hero.jump_requested=false
	var horizontal:=float(Input.is_action_pressed("move_right"))-float(Input.is_action_pressed("move_left"))
	var forward:=float(Input.is_action_pressed("move_back"))-float(Input.is_action_pressed("move_forward"))
	var direction:Vector3=(hero.rig.global_basis.x*horizontal+hero.rig.global_basis.z*forward).limit_length()
	var speed:=3.6 if Input.is_action_pressed("run") else 2.45
	hero.velocity.x=move_toward(hero.velocity.x,direction.x*speed,delta*5.0)
	hero.velocity.z=move_toward(hero.velocity.z,direction.z*speed,delta*5.0)
	var target:=SURFACE-1.08+sin(Time.get_ticks_msec()*0.002)*0.035
	hero.velocity.y=clampf(hero.velocity.y+((target-position.y)*13.0-hero.velocity.y*5.2)*delta,-7.0,4.0)
	if direction.length_squared()>0.01:
		hero.avatar.rotation.y=lerp_angle(hero.avatar.rotation.y,atan2(-direction.x,-direction.z),minf(delta*8.0,1.0))
	hero.move_and_slide()
	hero.constrain_to_map()
	hero.fall_peak=hero.global_position.y
	hero.avatar.animate(direction.length()*2.2,false,false,false,false,0,delta)
	var stroke:=sin(Time.get_ticks_msec()*0.006)
	hero.avatar.action_joint("spine",Vector3(-0.25,0,0),0.8)
	for side in [-1,1]:
		var key: String="_l" if side<0 else "_r"
		hero.avatar.action_joint("upper_arm"+key,Vector3(1.0+stroke*side*0.55,0,side*0.5),0.8)
		hero.avatar.action_joint("thigh"+key,Vector3(stroke*side*0.35,0,side*0.08),0.7)
	hero.update_weapon_draw(delta)
	if hero.weapon!=hero.Weapon.FISTS:hero.pose_held_item(direction.length()*2.2)
	hero.update_reload(delta)
	hero.update_attack(delta)
	hero.update_camera(delta)
	hero.update_consumable(delta)
	return true

func _physics_process(delta:float) -> void:
	if not is_instance_valid(city) or not city.player.active:return
	var ragdolls:Array=[]
	if is_instance_valid(city.player.ragdoll):ragdolls.append(city.player.ragdoll)
	for person in city.crowd.agents:
		if is_instance_valid(person) and is_instance_valid(person.ragdoll) and person.global_position.distance_squared_to(city.player.global_position)<100.0*100.0:
			ragdolls.append(person.ragdoll)
	for rag in ragdolls:
		var center:Vector3=rag.center()
		var wet:bool=center.y<0.8 and center.y> -5.0 and exposed_water(center)
		var active:bool=rag.get_meta("water_active",false)
		if wet and not active:
			rag.set_meta("water_active",true)
			for limb in rag.bodies:
				if is_instance_valid(limb):ground_exceptions(limb,true)
		elif active and not wet:
			rag.remove_meta("water_active")
			for limb in rag.bodies:
				if is_instance_valid(limb):ground_exceptions(limb,false)
		if wet:
			for limb in rag.bodies:
				if not is_instance_valid(limb):continue
				var depth:float=clampf((SURFACE+0.16-limb.global_position.y)*2.0,0.0,1.25)
				if depth>0.0:
					limb.apply_central_force(Vector3.UP*limb.mass*18.0*depth)
					limb.linear_velocity=limb.linear_velocity.lerp(Vector3.ZERO,minf(delta*1.7,1.0))
	for i in range(debris_bodies.size()-1,-1,-1):
		var body:=debris_bodies[i]
		if not is_instance_valid(body):
			debris_bodies.remove_at(i)
			continue
		if body.global_position.distance_squared_to(city.player.global_position)>120.0*120.0:continue
		var point:Vector3=body.global_position
		var wet:bool=point.y<2.0 and point.y> -5.0 and exposed_water(point)
		var was_wet:bool=body.get_meta("water_active",false)
		if wet and not was_wet:
			body.set_meta("water_active",true)
			ground_exceptions(body,true)
		elif was_wet and not wet and point.y> -4.0:
			body.remove_meta("water_active")
			ground_exceptions(body,false)
		if wet:
			body.linear_velocity=body.linear_velocity.lerp(Vector3.ZERO,minf(delta*1.4,1.0))
			if body.get_meta("water_floats",false):
				var depth:float=clampf((SURFACE+0.22-point.y)*2.0,0.0,1.2)
				body.apply_central_force(Vector3.UP*body.mass*18.0*depth)
			elif point.y< -4.0:
				body.freeze=true
	scan_timer-=delta
	if scan_timer>0.0:return
	scan_timer=0.15
	for car in city.vehicles.cars:
		if not is_instance_valid(car) or car.water_sinking or car.global_position.y>0.65 or car.global_position.y< -4.5:continue
		if car.global_position.distance_squared_to(city.player.global_position)>160.0*160.0:continue
		if exposed_water(car.global_position):
			car.water_sinking=true
			ground_exceptions(car,true)
	for person in city.crowd.agents:
		if not is_instance_valid(person) or person.global_position.distance_squared_to(city.player.global_position)>100.0*100.0:continue
		var swimming:bool=person.get_meta("water_swimming",false)
		var wet:bool=person.global_position.y<0.65 and person.global_position.y> -5.0 and exposed_water(person.global_position)
		if wet and not swimming and not is_instance_valid(person.ragdoll):
			person.set_meta("water_swimming",true)
			ground_exceptions(person,true)
		elif swimming and not wet:
			person.remove_meta("water_swimming")
			ground_exceptions(person,false)
			if person.global_position.y<SURFACE:person.global_position.y=SURFACE+0.07
