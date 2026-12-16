extends Node3D

const Civic = preload("res://civic_building.gd")
var city: Node3D
var hospital: Node3D
var launch_lane := -1
var launch_at := Vector3.ZERO
var response: Node3D
var standby: Node3D
var departing := false
var merging := false
var merge_point := Vector3.INF
var merge_route := -1
var departure_stuck := 0.0
var departure_reverse := 0.0
var departure_side := 1.0
var departure_avoid := Vector3.INF
var calls: Array[Dictionary] = []
var goal := Vector3.INF
var road_goal := Vector3.INF
var trip_options: Array[Dictionary] = []
var retry_time := 0.0
var slow_time := 0.0
var arriving := false
var medics: Array = []
var medic_target := Vector3.INF
var medic_lifetime := 0.0
var mission_vehicle: Node3D
var body_target: Node3D
var medic_phase := ""
var phase_time := 0.0
var stretcher: Node3D
var body_offsets: Array[Vector3] = []
var loading_start := Vector3.ZERO
var return_car: Node3D
var return_age := 0.0

func configure(district: Node3D) -> void:
	city = district
	var traffic = city.vehicles
	var shape := BoxShape3D.new()
	shape.size = Vector3(19,5,16)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = 1
	var best := INF
	var heading := 0.0
	var site := Vector3.ZERO
	for i in traffic.lanes.size():
		var lane = traffic.lanes[i]
		if not lane.connected or lane.length < 28 or not lane.major:
			continue
		var at: Vector3 = lane.at(lane.length*0.5)
		var dist: float = at.distance_to(city.player.home)
		if dist < 170 or dist > 650:
			continue
		var right: Vector3 = Vector3(-lane.direction.z,0,lane.direction.x)
		for side in [-1.0,1.0]:
			var candidate: Vector3 = at + right*side*(lane.half_width+lane.offset.length()+18.0)
			var toward_road: Vector3 = -right*side
			var yaw := atan2(toward_road.x,toward_road.z)
			query.transform = Transform3D(Basis(Vector3.UP,yaw),candidate+Vector3.UP*2.7)
			if dist >= best or not get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
				continue
			if not road_clear(candidate, traffic.lanes):
				continue
			if dist < best:
				best = dist
				site = candidate
				heading = yaw
				launch_lane = i
				launch_at = at+Vector3.UP*0.035
	if launch_lane < 0:
		return
	hospital = Civic.new()
	hospital.position = site
	hospital.rotation.y = heading
	add_child(hospital)
	hospital.walls = StaticBody3D.new()
	hospital.add_child(hospital.walls)
	hospital.part(Vector3(0,3,0),Vector3(18,6,12),"#d3d5cf",true)
	hospital.part(Vector3(0,6.15,0),Vector3(18.3,0.3,12.3),"#617c7f",true)
	for side in [-1,1]:
		for x in [-6.0,-3.0,3.0,6.0]:
			for y in [1.55,4.1]:
				hospital.part(Vector3(x,y,side*6.06),Vector3(2.3,1.35,0.1),"#78989e")
	hospital.part(Vector3(0,1.45,6.1),Vector3(2.5,2.8,0.12),"#557d86")
	hospital.part(Vector3(0,5.5,6.15),Vector3(0.32,1.05,0.15),"#ca393b")
	hospital.part(Vector3(0,5.5,6.16),Vector3(1.05,0.32,0.16),"#ca393b")
	hospital.title(Vector3(0,3.2,6.20),"БОЛЬНИЦА",0.009)
	hospital.part(Vector3(0,0.018,10.0),Vector3(8.0,0.035,7.0),"#737d7b")
	clear_driveway()
	create_standby()

func clear_driveway() -> void:
	# Remove obstructing breakable foliage and fence sections from the actual
	# access to the road, together with both their batched visuals and shapes.
	var start: Vector3 = hospital.to_global(Vector3(0,0,8.5))
	var end: Vector3 = launch_at
	end.y = 0.0
	for piece in city.breakables.pieces:
		if piece.detached or piece.kind not in ["tree","fence"]:
			continue
		var point: Vector3 = piece.anchor.origin
		point.y = 0.0
		var nearest := Geometry3D.get_closest_point_to_segment(point,start,end)
		if point.distance_squared_to(nearest)>4.8*4.8:
			continue
		piece.detached = true
		piece.permanently_removed = true
		piece.body.shape_owner_set_disabled(piece.owner,true)
		for part in piece.parts:
			part[0].set_instance_transform(part[1],Transform3D(Basis.from_scale(Vector3.ZERO),part[2].origin))

func respawn_point() -> Vector3:
	if not is_instance_valid(hospital):
		return city.player.home
	var origin: Vector3 = hospital.to_global(Vector3(4.0,0.4,8.2))
	var spot: Dictionary = preload("res://character_recovery.gd").find_spot(get_world_3d().direct_space_state,origin,city.player.overhead_check,city.player.get_rid(),3.0)
	return spot.position if not spot.is_empty() else hospital.to_global(Vector3(5.5,0.1,10.5))

func create_standby() -> void:
	if is_instance_valid(standby) or not is_instance_valid(hospital):
		return
	var yaw: float = hospital.rotation.y + PI
	for offset in [Vector3(0,0.035,9.8),Vector3(-3.0,0.035,9.8),Vector3(3.0,0.035,9.8),Vector3(0,0.035,12.0)]:
		var at: Vector3 = hospital.to_global(offset)
		if city.vehicles.open_space(at,yaw):
			standby = city.vehicles.spawn(at,yaw,false,preload("res://sedan.gd").Style.AMBULANCE,Color("#ebece6"))
			standby.set_meta("hospital_standby",true)
			standby.start_driver(medic_style())
			return

func clear_callouts() -> void:
	for call in calls:
		var victim = call.victim.get_ref() if call.victim != null else null
		if is_instance_valid(victim):
			victim.remove_meta("medical_reserved")
	if is_instance_valid(body_target):
		body_target.remove_meta("medical_reserved")
		body_target.remove_meta("medical_loading")
	if is_instance_valid(stretcher):
		stretcher.queue_free()
	stretcher = null
	body_target = null
	mission_vehicle = null
	return_car = null
	medic_phase = ""
	calls.clear()
	trip_options.clear()
	for medic in medics:
		if is_instance_valid(medic):
			city.crowd.agents.erase(medic)
			medic.queue_free()
	medics.clear()
	for car in city.vehicles.cars.duplicate():
		if is_instance_valid(car) and car.has_meta("medical_service"):
			city.vehicles.cars.erase(car)
			car.queue_free()
	response = null
	departing = false
	arriving = false
	medic_target = Vector3.INF
	goal = Vector3.INF

func road_clear(site: Vector3, lanes: Array) -> bool:
	# Ground roads have no wall collider, so test the actual road widths too.
	for lane in lanes:
		var margin: float = lane.half_width + 11.5
		var closest := Geometry3D.get_closest_point_to_segment(site,lane.start,lane.finish)
		if site.distance_squared_to(closest) < margin*margin:
			return false
	return true

func request(at: Vector3) -> void:
	if launch_lane < 0:
		return
	var room = city.services.current_room
	if is_instance_valid(room) and at.distance_squared_to(room.global_position) < 40.0*40.0:
		at = room.exterior
	if calls.size() >= 4:
		return
	var nearby: Array[Dictionary] = []
	for agent in city.crowd.agents:
		if not agent.dead or agent.has_meta("medical_reserved"):
			continue
		var gap: float = agent.global_position.distance_squared_to(at)
		if gap < 25.0*25.0:
			nearby.append({"victim":agent,"gap":gap})
	nearby.sort_custom(func(a: Dictionary,b: Dictionary): return a.gap < b.gap)
	if nearby.is_empty():
		calls.append({"position":at,"victim":null})
		return
	for entry in nearby:
		if calls.size() >= 4:
			break
		var victim: Node3D = entry.victim
		victim.set_meta("medical_reserved",true)
		calls.append({"position":victim.global_position,"victim":weakref(victim)})

func prepare_trip(destination: Vector3) -> void:
	trip_options.clear()
	var nav = city.navigation
	var starts: Array = nav.candidates(Vector2(launch_at.x,launch_at.z),Vector3.ZERO,false)
	var ends: Array = nav.candidates(Vector2(destination.x,destination.z),Vector3.ZERO,false)
	var nearest_goal: float = ends[0].gap if not ends.is_empty() else INF
	for start in starts:
		if start.gap > 35.0 or not city.vehicles.lanes[start.id].connected:
			continue
		for finish in ends:
			if finish.gap > nearest_goal + 8.0:
				continue
			var path: PackedInt64Array = nav.graph.get_id_path(start.id,finish.id)
			if path.is_empty():
				continue
			if start.id == finish.id and finish.along < start.along:
				continue
			var score: float = nav.path_length(path) + float(start.gap)*2.0 + float(finish.gap)*3.0
			if path.size()==1:
				score = absf(finish.along-start.along) + float(start.gap)*2.0 + float(finish.gap)*3.0
			else:
				score -= float(start.along)+(city.vehicles.lanes[finish.id].length-float(finish.along))
			trip_options.append({"path":path,"start":start.point,"end":finish.point,"score":score})
	trip_options.sort_custom(func(a: Dictionary,b: Dictionary): return a.score < b.score)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(city) or not city.player.active or launch_lane < 0:
		return
	update_medics(delta)
	update_return(delta)
	if is_instance_valid(response) and departing:
		update_departure(delta)
		return
	if is_instance_valid(response):
		var gap: float = response.global_position.distance_to(goal)
		slow_time = slow_time + delta if absf(response.speed) < 0.8 else 0.0
		if is_instance_valid(response.driver):
			response = null
		elif arriving or response.position.distance_squared_to(road_goal) < 22*22 or gap < 42.0 or (slow_time > 5.0 and gap < 75.0):
			arriving = true
			response.patrol_hold = true
			if absf(response.speed) < 1.2 and deploy_medics(response,goal):
				response.patrol_hold = true
				response.pursuit = false
				mission_vehicle = response
				medic_phase = "approach"
				phase_time = 0.0
				response.sounds.set_running(response.patrol_sound,false)
				response.remove_meta("ambulance")
				response.remove_meta("medical_route")
				response = null
				city.police.show_notice("Бригада скорой идёт к пострадавшему")
		elif slow_time > 9.0 and gap >= 75.0 and not response.destroyed_for_traffic() and city.vehicles.offscreen(response.global_position):
			recover_route(response)
		elif response.destroyed_for_traffic():
			# If the car is wrecked en route, retry from the hospital.
			calls.push_front({"position":goal,"victim":weakref(body_target) if is_instance_valid(body_target) else null})
			response.sounds.set_running(response.patrol_sound,false)
			response.remove_meta("ambulance")
			response = null
			trip_options.clear()
	if is_instance_valid(response) or is_instance_valid(mission_vehicle) or is_instance_valid(return_car) or calls.is_empty():
		return
	retry_time -= delta
	if retry_time > 0.0:
		return
	retry_time = 0.5
	if trip_options.is_empty():
		prepare_trip(calls[0].position)
	if trip_options.is_empty():
		# The incident may be outside the connected road network; leave the
		# call queued instead of sending a car in an unrelated direction.
		return
	if is_instance_valid(standby) and (is_instance_valid(standby.driver) or is_instance_valid(standby.reserved_by) or standby.destroyed_for_traffic()):
		standby.remove_meta("hospital_standby")
		standby = null
	if not is_instance_valid(standby):
		# A replacement is made out of sight; a stationary ambulance is kept
		# at the hospital during normal play.
		if city.vehicles.offscreen(hospital.global_position):
			create_standby()
		if not is_instance_valid(standby):
			return
	var option: Dictionary = {}
	for candidate in trip_options:
		var lane = city.vehicles.lanes[candidate.path[0]]
		var yaw := atan2(-lane.direction.x,-lane.direction.z)
		if city.vehicles.open_space(candidate.start+Vector3.UP*0.035,yaw):
			option = candidate
			break
	if option.is_empty():
		return
	var call: Dictionary = calls.pop_front()
	goal = call.position
	body_target = call.victim.get_ref() if call.victim != null else null
	slow_time = 0.0
	arriving = false
	trip_options.clear()
	road_goal = option.end
	response = standby
	standby = null
	response.process_mode = Node.PROCESS_MODE_INHERIT
	response.show()
	response.remove_meta("hospital_standby")
	response.set_meta("ambulance",true)
	response.set_meta("medical_service",true)
	response.set_meta("hospital_departure",true)
	response.set_meta("medical_route",option.path)
	response.patrol_hold = false
	response.pursuit = true
	response.patrol_destination = road_goal
	merge_route = int(option.path[0])
	merge_point = option.start
	departure_stuck = 0.0
	departure_reverse = 0.0
	departure_avoid = Vector3.INF
	merging = false
	departing = true

func update_departure(delta: float) -> void:
	if not is_instance_valid(response):
		departing = false
		return
	if response.destroyed_for_traffic() or is_instance_valid(response.driver):
		calls.push_front({"position":goal,"victim":weakref(body_target) if is_instance_valid(body_target) else null})
		response.remove_meta("hospital_departure")
		response.remove_meta("ambulance")
		response = null
		departing = false
		return
	var lane = city.vehicles.lanes[merge_route]
	var gap: float = response.global_position.distance_to(merge_point)
	if gap < 3.4:
		merging = true
	if merging:
		# Align with the lane before handing control to the traffic driver;
		# otherwise the car can circle immediately after leaving the driveway.
		var lane_yaw := atan2(-lane.direction.x,-lane.direction.z)
		response.speed = 0.0
		response.rotation.y = rotate_toward(response.rotation.y,lane_yaw,delta*1.25)
		response.support(delta)
		if absf(angle_difference(response.rotation.y,lane_yaw)) < 0.06:
			response.route = merge_route
			response.next_route = -1
			response.remove_meta("hospital_departure")
			departing = false
		return
	if departure_reverse > 0.0:
		departure_reverse -= delta
		response.drive(delta,-3.0,-departure_side*0.8)
		return
	var scan: Dictionary = city.vehicles.road_scan(response)
	if departure_avoid == Vector3.INF and (float(scan.gap)<3.5 or departure_stuck>0.9):
		var forward: Vector3 = -response.global_basis.z
		var right: Vector3 = response.global_basis.x
		for side in [-1.0,1.0]:
			var around: Vector3 = response.global_position + right*side*4.2 + forward*5.0
			if city.vehicles.corridor_free(response,response.global_position,response.global_position+right*side*3.5):
				departure_side=side
				departure_avoid=around
				departure_reverse=0.85
				break
	if departure_avoid != Vector3.INF and response.global_position.distance_to(departure_avoid)<2.0:
		departure_avoid=Vector3.INF
	var direction: Vector3 = (departure_avoid if departure_avoid != Vector3.INF else merge_point) - response.global_position
	direction.y = 0.0
	var facing := atan2(-direction.x,-direction.z)
	var steer: float = clampf(angle_difference(response.rotation.y,facing)*1.8,-1.0,1.0)
	var speed := 5.5 if absf(steer)>0.7 else 7.0
	response.drive(delta,speed,steer)
	departure_stuck = departure_stuck + delta if absf(response.speed)<0.7 else maxf(0.0,departure_stuck-delta)
	if departure_stuck > 8.0 and city.vehicles.offscreen(response.global_position):
		var yaw := atan2(-lane.direction.x,-lane.direction.z)
		if city.vehicles.open_space(merge_point+Vector3.UP*0.035,yaw):
			response.global_position = merge_point + Vector3.UP*0.035
			response.rotation.y = yaw
			response.velocity = Vector3.ZERO
			response.speed = 0.0
			response.route = merge_route
			response.remove_meta("hospital_departure")
			departing = false

func medic_style() -> Dictionary:
	var outfit: Dictionary = city.crowd.random_style()
	outfit.merge({"jacket":"#d9e1de","shirt":"#eaece6","trousers":"#435967","trim":"#ca4b4a","accessory":0,"outfit":1},true)
	return outfit

func recover_route(vehicle: Node3D) -> void:
	# If a remote traffic jam traps the ambulance, resume at a clear point on
	# its existing route only while the car is outside the camera's view.
	var path: PackedInt64Array = vehicle.get_meta("medical_route",PackedInt64Array())
	var cursor := path.find(vehicle.route)
	if cursor < 0:
		return
	for i in range(cursor,mini(path.size(),cursor+5)):
		var lane = city.vehicles.lanes[path[i]]
		var progress: float = clampf((vehicle.position-lane.at(0)).dot(lane.direction)+12.0,3.0,lane.length-3.0) if lane.length>6.0 else lane.length*0.5
		var at: Vector3 = lane.at(progress)+Vector3.UP*0.035
		var yaw := atan2(-lane.direction.x,-lane.direction.z)
		if not city.vehicles.offscreen(at,yaw) or not city.vehicles.open_space(at,yaw):
			continue
		vehicle.global_position = at
		vehicle.rotation.y = yaw
		vehicle.speed = 0.0
		vehicle.route = path[i]
		vehicle.next_route = -1
		vehicle.detour.clear()
		vehicle.traffic_hold = 0.0
		slow_time = 0.0
		return

func deploy_medics(vehicle: Node3D, destination: Vector3) -> bool:
	var found: Array[Vector3] = []
	var space := get_world_3d().direct_space_state
	for side in [-1.0,1.0]:
		for forward in [0.0,-1.0,1.0]:
			var at: Vector3 = vehicle.access_point(side) + vehicle.global_basis.z*forward + Vector3.UP*0.05
			if city.crowd.can_spawn_at(at,space):
				found.append(at)
				break
	if found.is_empty():
		return false
	for at in found:
		var style := medic_style()
		var medic = city.crowd.spawn_agent(-1,at,style)
		medic.on_shift = true
		medic.set_meta("medic",true)
		medic.speed = 2.4
		medics.append(medic)
	medic_target = destination
	medic_lifetime = 80.0
	return true

func trolley_part(parent: Node3D, at: Vector3, size: Vector3, color: String) -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color)
	mat.roughness = 0.72
	mesh.material_override = mat
	parent.add_child(mesh)
	mesh.position = at

func prepare_stretcher() -> bool:
	if not is_instance_valid(body_target) or not body_target.dead or not is_instance_valid(body_target.ragdoll):
		return false
	stretcher = Node3D.new()
	add_child(stretcher)
	stretcher.global_position = body_target.global_position
	trolley_part(stretcher,Vector3(0,0.53,0),Vector3(0.72,0.12,1.95),"#d7ded9")
	for x in [-0.29,0.29]:
		for z in [-0.72,0.72]:
			trolley_part(stretcher,Vector3(x,0.25,z),Vector3(0.07,0.48,0.07),"#677a7b")
			trolley_part(stretcher,Vector3(x,0.045,z),Vector3(0.13,0.10,0.16),"#303d40")
	body_target.set_meta("medical_loading",true)
	body_offsets.clear()
	for limb in body_target.ragdoll.bodies:
		body_offsets.append(limb.global_position-stretcher.global_position)
		limb.freeze = true
		limb.set_deferred("collision_layer",0)
		limb.set_deferred("collision_mask",0)
	return true

func move_stretcher_body(lift: float, delta: float) -> void:
	if not is_instance_valid(body_target) or not is_instance_valid(body_target.ragdoll) or not is_instance_valid(stretcher):
		return
	for i in body_target.ragdoll.bodies.size():
		body_target.ragdoll.bodies[i].global_position = stretcher.global_position+body_offsets[i]+Vector3.UP*lift
	body_target.global_position = body_target.ragdoll.center()-Vector3.UP*0.23
	body_target.ragdoll.follow_skeleton(delta)

func open_rear(vehicle: Node3D, amount: float) -> void:
	if not is_instance_valid(vehicle):
		return
	for side in [-1.0,1.0]:
		var hinge = vehicle.get_meta("rear_door_"+("left" if side<0 else "right"),null)
		if is_instance_valid(hinge):
			hinge.rotation.y = side*amount*1.2

func update_medics(delta: float) -> void:
	if not is_instance_valid(mission_vehicle):
		if not medics.is_empty() or is_instance_valid(stretcher):
			abandon_pickup()
		return
	if medics.is_empty():
		abandon_pickup()
		return
	medic_lifetime -= delta
	for medic in medics.duplicate():
		if not is_instance_valid(medic) or medic.dead or is_instance_valid(medic.ragdoll):
			medics.erase(medic)
	if medics.is_empty() or medic_lifetime <= 0:
		abandon_pickup()
		return
	var leader = medics[0]
	if medic_phase == "approach":
		if is_instance_valid(body_target) and body_target.dead:
			medic_target = body_target.global_position
		var gap: float = Vector2(leader.position.x-medic_target.x,leader.position.z-medic_target.z).length()
		for medic in medics:
			var target: Vector3 = city.crowd.walking_target(medic,medic_target,delta) if gap>1.6 else medic.position
			medic.move_body(target,delta,gap>1.6)
		if gap<=1.6:
			phase_time += delta
			if phase_time>0.8:
				phase_time = 0.0
				medic_phase = "lift" if prepare_stretcher() else "return_to_van"
	elif medic_phase == "lift":
		phase_time += delta
		move_stretcher_body(smoothstep(0.0,1.0,phase_time)*0.55,delta)
		if phase_time >= 1.0:
			phase_time = 0.0
			medic_phase = "carry"
	elif medic_phase == "carry":
		if not is_instance_valid(body_target) or not is_instance_valid(stretcher):
			medic_phase = "return_to_van"
			return
		var rear: Vector3 = mission_vehicle.to_global(Vector3(0,0,3.4))
		var gap: float = Vector2(leader.position.x-rear.x,leader.position.z-rear.z).length()
		for medic in medics:
			var target: Vector3 = city.crowd.walking_target(medic,rear,delta) if gap>1.8 else medic.position
			medic.move_body(target,delta,gap>1.8)
		stretcher.global_position.x = leader.global_position.x
		stretcher.global_position.z = leader.global_position.z
		move_stretcher_body(0.55,delta)
		if gap<=1.8:
			loading_start = stretcher.global_position
			phase_time = 0.0
			medic_phase = "load"
	elif medic_phase == "load":
		if not is_instance_valid(stretcher) or not is_instance_valid(body_target):
			medic_phase = "return_to_van"
			return
		phase_time += delta
		open_rear(mission_vehicle,clampf(phase_time/0.7,0.0,1.0))
		if phase_time>0.7:
			var destination: Vector3 = mission_vehicle.to_global(Vector3(0,0.20,1.30))
			stretcher.global_position = loading_start.lerp(destination,smoothstep(0.7,2.5,phase_time))
			move_stretcher_body(0.55,delta)
		if phase_time >= 2.5:
			city.crowd.agents.erase(body_target)
			body_target.queue_free()
			body_target = null
			stretcher.queue_free()
			stretcher = null
			phase_time = 0.0
			medic_phase = "return_to_van"
	elif medic_phase == "return_to_van":
		open_rear(mission_vehicle,move_toward(absf(mission_vehicle.get_meta("rear_door_left").rotation.y)/1.2,0.0,delta))
		for medic in medics.duplicate():
			var exit: Vector3 = mission_vehicle.to_global(Vector3(0,0,3.4))
			var gap: float = Vector2(medic.position.x-exit.x,medic.position.z-exit.z).length()
			if gap < 2.5:
				city.crowd.agents.erase(medic)
				medic.queue_free()
				medics.erase(medic)
			else:
				medic.move_body(city.crowd.walking_target(medic,exit,delta),delta,true)
		if medics.is_empty():
			start_return()

func abandon_pickup() -> void:
	if is_instance_valid(body_target):
		body_target.remove_meta("medical_reserved")
		body_target.remove_meta("medical_loading")
		if is_instance_valid(body_target.ragdoll):
			for limb in body_target.ragdoll.bodies:
				limb.freeze = false
				limb.set_deferred("collision_layer",4)
				limb.set_deferred("collision_mask",1|2|4|8|16|32)
	if is_instance_valid(stretcher):
		stretcher.queue_free()
	stretcher = null
	body_target = null
	for medic in medics:
		if is_instance_valid(medic):
			medic.on_shift = false
	medics.clear()
	if is_instance_valid(mission_vehicle):
		start_return()

func start_return() -> void:
	if not is_instance_valid(mission_vehicle):
		return
	var car = mission_vehicle
	open_rear(car,0.0)
	var candidates: Array = city.navigation.candidates(Vector2(launch_at.x,launch_at.z),Vector3.ZERO,false)
	var path := PackedInt64Array()
	var length := INF
	for goal_candidate in candidates:
		var proposal: PackedInt64Array = city.navigation.graph.get_id_path(car.route,goal_candidate.id)
		if proposal.is_empty():
			continue
		var score: float = city.navigation.path_length(proposal) + float(goal_candidate.gap)*3.0
		if score < length:
			length = score
			path = proposal
	car.patrol_hold = false
	car.next_route = -1
	if not path.is_empty():
		car.set_meta("medical_route",path)
		car.set_meta("ambulance",true)
		car.pursuit = true
		car.patrol_destination = launch_at
	else:
		car.pursuit = false
	return_car = car
	return_age = 0.0
	mission_vehicle = null
	medic_phase = ""

func update_return(delta: float) -> void:
	if not is_instance_valid(return_car):
		return_car = null
		return
	return_age += delta
	var close := return_car.global_position.distance_squared_to(launch_at)<22.0*22.0
	if (close or return_age>100.0 or return_car.destroyed_for_traffic()) and city.vehicles.offscreen(return_car.global_position):
		city.vehicles.cars.erase(return_car)
		return_car.queue_free()
		return_car = null
