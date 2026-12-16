extends Node3D

signal driver_crime(victim: Node3D, fatal: bool)

const Car = preload("res://sedan.gd")
const Breakables = preload("res://breakable_props.gd")
const Lights = preload("res://traffic_lights.gd")
const MAX_MOVING := 19
const NEAR_TARGET := 13
const POPULATION_CELL := 48.0
const ROAD_OBSTACLES := 1 | 2 | 4 | Car.VEHICLE_LAYER | Breakables.DEBRIS_LAYER
const ASSIGN_RANGE := 2.9
const POLICE_CROWD_RADIUS := 55.0
const PALETTES := ["#456663", "#753e32", "#b6a788", "#3a5065", "#74734a", "#777c78"]

class Lane:
	var start: Vector3
	var finish: Vector3
	var direction: Vector3
	var offset: Vector3
	var length: float
	var cap: float
	var major: bool
	var half_width: float
	var connected := true
	var passable := true
	var check_after := -1.0
	var next: Array[int] = []
	var controls: Array[Array] = []

	func at(progress: float) -> Vector3:
		return start + direction * progress + offset

var lanes: Array[Lane] = []
var pursuit_graph := AStar3D.new()
var pursuit_routes: Dictionary = {}
var cars: Array[Car] = []
var lights: Lights
var breakables: Breakables
var player: CharacterBody3D
var pedestrians: Node3D
var rng := RandomNumberGenerator.new()
var think_in := 0.0
var initialized := false
var populated_from := Vector3.INF
var spawn_grid: Dictionary = {}
var corridor_box := BoxShape3D.new()
var static_probe := BoxShape3D.new()
var background: Node
var simulation_age := 0.0

func narrow_lane_offset(width:float, one_way:bool) -> float:
	if one_way:
		return 0.0 if width<3.35 else maxf(0.0,(width-3.0)*0.32)
	# Narrow two-way drives previously put both directions on the same
	# centreline. Let each side use a little shoulder when necessary.
	return maxf(1.12,width*0.24)

func build(roads: Array, signals: Array, signs: Array, spacing: float, width_scale: float) -> void:
	rng.randomize()
	var outgoing: Dictionary = {}
	for item in roads:
		var major: bool = item[1] == 2
		var width: float = item[0] * width_scale
		var line: Array = item[2]
		if item[1] == 0 or width < 2.6:
			continue
		for index in range(line.size() - 1):
			var a := point(line[index], spacing)
			var b := point(line[index + 1], spacing)
			if a.distance_squared_to(b) < 0.09:
				continue
			var offset := narrow_lane_offset(width,bool(item[4]))
			var cap := 13.89 if major else (8.33 if width > 3.4 else 5.55)
			add_lane(a, b, offset, cap, major, outgoing, width)
			if not item[4]:
				add_lane(b, a, offset, cap, major, outgoing, width)
	var rules: Array[Array] = []
	for item in signals:
		rules.append([point(item[1], spacing), int(absf(sin(item[2])) >= absf(cos(item[2]))), "signal", Vector3.ZERO])
	for item in signs:
		if item[0] in ["stop", "give_way", "maxspeed"]:
			rules.append([point(item[1], spacing), -1, item[0], Vector3(sin(item[2]), 0.0, cos(item[2]))])
	for lane in lanes:
		for index: int in outgoing.get(key(lane.finish), []):
			if lanes[index].finish.distance_squared_to(lane.start) > 0.09:
				lane.next.append(index)
		for rule in rules:
			var offset: Vector3 = rule[0] - lane.start
			var along := offset.dot(lane.direction)
			if along < 2.0 or along > lane.length + 0.40 or (offset - lane.direction * along).length_squared() > 5.4:
				continue
			var axis := int(absf(lane.direction.x) >= absf(lane.direction.z))
			if rule[2] == "signal" and rule[1] != axis:
				continue
			if rule[2] != "signal" and lane.direction.dot(rule[3]) < 0.6:
				continue
			if rule[2] == "maxspeed":
				lane.cap = minf(lane.cap, 40.0 / 3.6)
			else:
				lane.controls.append([maxf(0.15, along - 3.85), axis, rule[2]])
		lane.controls.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	remove_dead_end_routes()
	register_spawn_lanes()
	for i in lanes.size():
		pursuit_graph.add_point(i,lanes[i].at(lanes[i].length*0.5))
	for i in lanes.size():
		for next in lanes[i].next:
			if lanes[next].connected:
				pursuit_graph.connect_points(i,next,false)

func remove_dead_end_routes() -> void:
	var predecessors: Array[Array] = []
	var exits := PackedInt32Array()
	var dead: Array[int] = []
	for lane in lanes:
		predecessors.append([])
		exits.append(lane.next.size())
	for index in lanes.size():
		if exits[index] == 0:
			dead.append(index)
		for branch in lanes[index].next:
			predecessors[branch].append(index)
	var cursor := 0
	while cursor < dead.size():
		var closing := dead[cursor]
		lanes[closing].connected = false
		for start: int in predecessors[closing]:
			exits[start] -= 1
			if exits[start] == 0:
				dead.append(start)
		cursor += 1

func population_cell(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / POPULATION_CELL), floori(at.z / POPULATION_CELL))

func register_spawn_lanes() -> void:
	corridor_box.size = Vector3(1.80, 1.04, Car.LENGTH - 0.12)
	static_probe.size = Vector3(1.61, 0.88, 1.65)
	for index in lanes.size():
		var lane := lanes[index]
		if not lane.connected or lane.length < 10.0 or lane.half_width < 1.3 or lane.next.is_empty():
			continue
		var a := population_cell(lane.start)
		var b := population_cell(lane.finish)
		for x in range(mini(a.x, b.x), maxi(a.x, b.x) + 1):
			for z in range(mini(a.y, b.y), maxi(a.y, b.y) + 1):
				var sector := Vector2i(x, z)
				if not spawn_grid.has(sector):
					spawn_grid[sector] = PackedInt32Array()
				spawn_grid[sector].append(index)

func key(at: Vector3) -> Vector2i:
	return Vector2i(roundi(at.x * 10.0), roundi(at.z * 10.0))

func point(raw: Array, spacing: float) -> Vector3:
	return Vector3(raw[0] * spacing, 0.0, raw[1] * spacing)

func add_lane(a: Vector3, b: Vector3, width_offset: float, cap: float, major: bool, outgoing: Dictionary, width := 6.5) -> void:
	var lane := Lane.new()
	lane.start = a
	lane.finish = b
	lane.length = a.distance_to(b)
	lane.direction = (b - a) / lane.length
	lane.offset = lane.direction.cross(Vector3.UP) * width_offset
	lane.cap = cap
	lane.major = major
	lane.half_width = width * 0.5
	var origin := key(a)
	if not outgoing.has(origin):
		outgoing[origin] = []
	outgoing[origin].append(lanes.size())
	lanes.append(lane)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		return
	for car in cars:
		car.motion_enabled = player.active
	if not player.active:
		return
	simulation_age += delta
	if not initialized:
		initialized = true
		place_parked()
		place_motorcycle()
		for index in 10:
			spawn_near(true, index == 5)
	var view:=get_viewport().get_camera_3d()
	var frame:=Engine.get_physics_frames()
	for car in cars:
		if car.has_meta("hospital_departure"):
			continue
		if is_instance_valid(car.driver) or car.process_mode == Node.PROCESS_MODE_DISABLED or car.bike_tumbling or car.bike_fallen:
			continue
		if car.route>=0 and is_instance_valid(car.ai_driver) and not car.driver_dead and not car.wrecked and not is_instance_valid(car.reserved_by):
			if not car.pursuit and not car.patrol_hold and not car.has_meta("medical_route"):
				check_circling(car,delta)
			if car.gridlock_anchor==Vector3.INF or car.gridlock_anchor.distance_squared_to(car.position)>5.0*5.0:
				car.gridlock_anchor=car.position
				car.gridlock_time=0.0
			else:
				car.gridlock_time+=delta
			car.jam_retry=maxf(0.0,car.jam_retry-delta)
			if car.yielding_until>simulation_age:car.gridlock_time=0.0
			car.jam_age = car.jam_age+delta if car.yielding_until<=simulation_age and absf(car.speed)<0.35 and not car.sliding() else maxf(0.0,car.jam_age-delta*2.0)
			if car.jam_age>4.5 and car.jam_retry<=0.0 and not car.patrol_hold:
				car.jam_retry=3.0
				var obstruction:=road_scan(car)
				if car.stranded or (obstruction.gap<7.0 and is_instance_valid(obstruction.body)):
					unstick_traffic(car,obstruction)
		if car.escape_time > 0 and not car.police and is_instance_valid(car.ai_driver) and not car.driver_dead and not is_instance_valid(car.reserved_by):
			car.escape_stuck = car.escape_stuck + delta if absf(car.speed) < 1.3 else maxf(0,car.escape_stuck-delta)
			if car.escape_stuck > 2.65:
				var side := -1.0 if open_escape_door(car,-1.0) else 1.0
				if open_escape_door(car,side):
					abandon_car(car,side)
					continue
		else:
			car.escape_stuck = 0.0
		if car.pursuit and car.patrol_occupied() and not car.patrol_hold and not car.sliding() and car.position.distance_squared_to(car.patrol_destination)>12*12:
			if absf(car.speed)<0.65:
				car.blocked_chase_time += delta
			else:
				car.blocked_chase_time = maxf(0.0,car.blocked_chase_time-delta*1.5)
		else:
			car.blocked_chase_time = maxf(0.0,car.blocked_chase_time-delta)
		if car.sliding():
			car.drive(delta, 0.0, 0.0)
			continue
		if car.patrol_hold:
			car.drive(delta, 0.0, 0.0, true)
			continue
		if car.route < 0 or car.stranded or car.destroyed_for_traffic() or is_instance_valid(car.reserved_by):
			if absf(car.speed) > 0.01:
				car.drive(delta, 0.0, 0.0, is_instance_valid(car.reserved_by))
			elif car.parked_settle>0 and not car.water_sinking and not car.blast_airborne:
				car.parked_settle-=delta
				car.load_transfer=0.0
				car.support(delta)
			continue
		if car.traffic_hold > 0.0:
			car.traffic_hold = maxf(0.0, car.traffic_hold - delta)
			car.drive(delta, 0.0, 0.0, true)
			if car.traffic_hold == 0.0 and not car.sliding():
				recover_crashed_driver(car)
			continue
		# Stagger remote traffic, with swept collision over the elapsed interval.
		# Nearby cars, chases, impacts and crossings stay at full rate.
		var step:=delta
		var distance_sq:=car.position.distance_squared_to(player.position)
		if distance_sq>48*48 and not car.police and not car.pursuit and car.escape_time<=0 and car.speed>=0 and car.speed<18.0 and car.detour.is_empty() and car.yielding_until<=simulation_age:
			var period:=1
			if view and not view.is_position_in_frustum(car.position+Vector3.UP):
				period=3
			elif distance_sq>92*92:
				period=2
			if period>1 and (frame+car.get_instance_id())%period!=0 and car.traffic_elapsed+delta<0.05:
				car.traffic_elapsed+=delta
				continue
		step+=car.traffic_elapsed
		car.traffic_elapsed=0.0
		drive_ai(car,step)
	think_in -= delta
	if think_in > 0.0 and populated_from.distance_squared_to(player.position) < 36.0 * 36.0:
		return
	populated_from = player.position
	think_in = 0.45
	cleanup_empty_police_cars()
	var dynamic_count := 0
	for unit in cars:
		if unit.route >= 0 and not unit.police:
			dynamic_count += 1
	var moving := 0
	var nearby := 0
	for index in range(cars.size() - 1, -1, -1):
		var car := cars[index]
		if car.has_meta("ambulance") and not car.destroyed_for_traffic():
			continue
		if car.bike_tumbling:
			continue
		if car.route < 0 and not is_instance_valid(car.driver) and not is_instance_valid(car.reserved_by):
			var ds := car.position.distance_squared_to(player.position)
			# Event vehicles have no lane and would otherwise outlive the heist.
			var expired := (car.has_meta("bank_cordon") and not car.stolen_by_player and ds > 120*120) or (car.has_meta("summoned") and ds > 210*210)
			if expired and car.explosion_in < 0 and offscreen(car.position):
				cars.remove_at(index)
				car.queue_free()
				continue
			if car.process_mode == Node.PROCESS_MODE_DISABLED and ds<175*175:
				car.process_mode = Node.PROCESS_MODE_INHERIT
				car.show()
			elif car.process_mode != Node.PROCESS_MODE_DISABLED and ds>210*210 and absf(car.speed)<0.05 and car.explosion_in<0 and offscreen(car.position):
				car.hide()
				car.process_mode = Node.PROCESS_MODE_DISABLED
			continue
		if is_instance_valid(car.reserved_by):
			continue
		var distance := car.position.distance_to(dispatch_origin() if car.pursuit else player.position)
		var finished := car.stranded or car.destroyed_for_traffic()
		if car.explosion_in >= 0.0 or (car.exploded and car.after_blast < 6.0):
			if distance < 310.0:
				continue
		var full_range: float = background.city.graphics.traffic_range() if is_instance_valid(background) else 150.0
		var over_budget: bool = is_instance_valid(background) and dynamic_count>background.city.graphics.car_budget() and not car.police and distance>35
		var simplify: bool = (distance > full_range+55.0 or over_budget) and car.has_meta("traveler") and not car.pursuit and not finished
		var unresolved:bool=car.gridlock_time>60.0 and distance>30.0 and not car.pursuit and not is_instance_valid(car.driver) and not is_instance_valid(car.reserved_by) and is_instance_valid(car.ai_driver)
		if car.pursuit and distance<420:
			simplify = false
		if (unresolved or simplify or distance > (420.0 if car.pursuit else full_range+18.0) or (finished and distance > 29.0)) and offscreen(car.position):
			if is_instance_valid(background):
				background.sleep_actor(car)
			cars.remove_at(index)
			dynamic_count -= 1
			car.queue_free()
		elif not finished:
			moving += 1
			if distance < 122.0:
				nearby += 1
	if not is_instance_valid(background) and player.position.y < 15.0:
		for attempt in mini(4, mini(MAX_MOVING - moving, NEAR_TARGET - nearby)):
			if not spawn_near(false):
				break

func place_motorcycle() -> void:
	var center:Vector3=player.home
	center.y=0.035
	for offset in [Vector3(-4.6,0,4.8),Vector3(6.4,0,8),Vector3(-5,0,-1),Vector3(4,0,-7)]:
		var at:Vector3=center+offset
		if open_space(at,0.0) and not cars.any(func(c):return c.position.distance_squared_to(at)<10.0):
			spawn(at,0.0,false,Car.Style.ROADSTER)
			return

func place_parked() -> void:
	var center: Vector3 = player.home
	center.y = 0.035
	for offset in [Vector3(2.8, 0, -1.7), Vector3(-4.6, 0, 4.8), Vector3(6.4, 0, 8)]:
		if open_space(center + offset, 0.0):
			spawn(center + offset, 0.0)
			return
	spawn(center + Vector3(4.2, 0, 0.4), 0.0)

func offscreen(at: Vector3, yaw := 0.0) -> bool:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return true
	var heading := Basis(Vector3.UP, yaw).z
	var space := get_world_3d().direct_space_state
	for corner in [at + Vector3.UP, at + heading * 2.0 + Vector3.UP * 1.36, at - heading * 2.0 + Vector3.UP * 1.36]:
		if not camera.is_position_in_frustum(corner):
			continue
		var ray := PhysicsRayQueryParameters3D.create(camera.global_position, corner, 1, [player.get_rid()])
		if space.intersect_ray(ray).is_empty():
			return false
	return true

func remember_patrol_officer(car:Car, officer:Node3D) -> void:
	if not car.police:return
	var records:Array=car.get_meta("patrol_officers",[])
	var record := {"actor":weakref(officer),"died":false}
	records.append(record)
	officer.set_meta("patrol_record",record)
	car.set_meta("patrol_officers",records)

func patrol_crew_dead(car:Car) -> bool:
	var records:Array=car.get_meta("patrol_officers",[])
	var has_death:=car.driver_dead or car.partner_health<=0
	var all_dead:=not car.patrol_occupied()
	for record in records:
		var officer:Node=record.actor.get_ref()
		if is_instance_valid(officer):
			if officer.dead:record.died=true
		if not record.died:all_dead=false
		else:has_death=true
	return all_dead and has_death

func police_car_out_of_view(car:Car, camera:Camera3D) -> bool:
	if not is_instance_valid(camera) or player.global_position.distance_squared_to(car.global_position)<7.0*7.0:return false
	var basis:=car.global_basis
	for x in [-1.4,1.4]:
		for y in [0.0,2.4]:
			for z in [-2.7,2.7]:
				if camera.is_position_in_frustum(car.global_position+basis*Vector3(x,y,z)):return false
	return not camera.is_position_in_frustum(car.global_position+Vector3.UP)

func cleanup_empty_police_cars() -> void:
	var camera:=get_viewport().get_camera_3d()
	for index in range(cars.size()-1,-1,-1):
		var car:=cars[index]
		if not is_instance_valid(car) or not car.police or is_instance_valid(car.driver) or is_instance_valid(car.reserved_by):continue
		if car.explosion_in>=0.0 or (car.exploded and car.after_blast<6.0):continue
		if not patrol_crew_dead(car) or not police_car_out_of_view(car,camera):continue
		var nearby:=0
		for other in cars:
			if is_instance_valid(other) and other.police and other.global_position.distance_squared_to(car.global_position)<POLICE_CROWD_RADIUS*POLICE_CROWD_RADIUS:nearby+=1
		if nearby<=4:continue
		cars.remove_at(index)
		car.queue_free()

func open_space(at: Vector3, yaw: float) -> bool:
	var box := BoxShape3D.new()
	box.size = Vector3(1.86, 1.16, Car.LENGTH + 0.45)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.transform = Transform3D(Basis(Vector3.UP, yaw), at + Vector3.UP * 0.70)
	query.collision_mask = 1 | 2 | Car.VEHICLE_LAYER
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()

func dispatch_origin() -> Vector3:
	var room: Node3D = get_parent().services.current_room
	return room.exterior if is_instance_valid(room) else player.position

func spawn_near(starting: bool, dispatch := false) -> bool:
	var law: Node = get_parent().police
	if dispatch and law.reinforcements_left==0:return false
	var origin := dispatch_origin() if dispatch else player.position
	var focus := origin
	var heading := player.velocity if origin == player.position else Vector3.ZERO
	if is_instance_valid(player.car):
		heading = player.car.world_velocity()
	focus += heading.limit_length(31.0) * 1.65
	var sector := population_cell(focus)
	var unique: Dictionary = {}
	for x in range(-3, 4):
		for z in range(-3, 4):
			for index in spawn_grid.get(sector + Vector2i(x, z), []):
				unique[index] = true
	var candidates: Array[int] = []
	for index: int in unique:
		var lane := lanes[index]
		var nearest := Geometry3D.get_closest_point_to_segment(origin, lane.at(2.8), lane.at(lane.length - 3.0))
		if nearest.distance_squared_to(origin) < 137.0 * 137.0 and (lane.passable or simulation_age >= lane.check_after):
			candidates.append(index)
	if candidates.is_empty():
		return dispatch_backup(focus) if dispatch and not starting else false
	var first := rng.randi_range(0, candidates.size() - 1)
	for attempt in mini(145, candidates.size() * 4):
		var index := candidates[(first + attempt) % candidates.size()]
		var lane := lanes[index]
		if not lane.major and attempt < candidates.size() / 3.0 and rng.randf() < 0.64:
			continue
		var nearest := (focus - lane.start).dot(lane.direction)
		var start := maxf(2.8, nearest - 90.0)
		var finish := minf(lane.length - 3.0, nearest + 90.0)
		if finish - start < 0.08:
			continue
		var progress := rng.randf_range(start, finish)
		if lane.controls.any(func(rule: Array) -> bool: return absf(rule[0] - progress) < 7.4):
			continue
		var at := lane.at(progress) + Vector3.UP * 0.025
		var distance := at.distance_to(origin)
		if distance < (16.0 if starting else 32.0) or distance > 139.0:
			continue
		var yaw := atan2(-lane.direction.x, -lane.direction.z)
		# Prefer a responding unit ahead of the moving suspect and facing back
		# toward them; still require an off-screen, physically clear spawn.
		if dispatch and heading.length() > 3.0 and attempt < candidates.size()*2:
			var travel := heading.normalized()
			if (at-player.position).dot(travel) < 18.0 or lane.direction.dot(travel) > -0.20:
				continue
		if (not starting and not offscreen(at, yaw)) or not open_space(at, yaw):
			continue
		var concentration := 0
		var blocked := false
		for existing in cars:
			var gap := existing.position.distance_squared_to(at)
			blocked = blocked or gap < 64.0
			if existing.route == index or (existing.route >= 0 and gap < 32.0 * 32.0):
				concentration += 1
		if blocked or (not dispatch and concentration >= 3) or not static_lane_open(lane):
			continue
		var makes_patrol: bool = dispatch or (law.reinforcement_pause<=0.0 and rng.randf() < 0.12 and local_patrols() < 2)
		var car := spawn(at, yaw, makes_patrol, Car.Style.SWAT if dispatch and wants_armored_response() else model_for(at))
		car.route = index
		if dispatch and not starting:
			car.set_meta("callout",true)
			car.pursuit = true
			car.patrol_destination = focus
		car.speed = minf(lane.cap * 0.43, 5.2) if not starting else 0.0
		if makes_patrol:
			var crew_size: int = law.reserve_reinforcements(2) if dispatch or law.stars>0 else 2
			seat_patrol_crew(car,crew_size)
		else:
			car.start_driver(pedestrians.random_style())
		return true
	return dispatch_backup(focus) if dispatch and not starting else false

func dispatch_backup(focus: Vector3) -> bool:
	var law: Node = get_parent().police
	if law.reinforcements_left==0:return false
	var sector := population_cell(focus)
	var visited: Dictionary = {}
	for radius in range(1,7):
		for x in range(-radius,radius+1):
			for z in range(-radius,radius+1):
				if maxi(absi(x),absi(z))!=radius:
					continue
				for index: int in spawn_grid.get(sector+Vector2i(x,z),[]):
					if visited.has(index):
						continue
					visited[index] = true
					var lane := lanes[index]
					if not lane.connected or lane.length<6:
						continue
					for fraction in [0.3,0.7]:
						var at := lane.at(lane.length*fraction)+Vector3.UP*0.035
						var gap := at.distance_to(focus)
						if gap<35 or gap>275:
							continue
						var yaw := atan2(-lane.direction.x,-lane.direction.z)
						if not offscreen(at,yaw) or not open_space(at,yaw) or not static_lane_open(lane):
							continue
						var unit := spawn(at,yaw,true,Car.Style.SWAT if wants_armored_response() else Car.Style.SEDAN)
						unit.route = index
						unit.speed = 4.0
						seat_patrol_crew(unit,law.reserve_reinforcements(2))
						unit.pursuit = true
						unit.set_meta("callout",true)
						unit.patrol_destination = focus
						return true
	return false

func model_for(at:Vector3) -> int:
	const MIX=[0,1,2,0,3,0,4,0,5,1,0,3]
	return MIX[hash(at)%MIX.size()]

func spawn(at: Vector3, yaw: float, patrol := false, model:=0, color:=Color.TRANSPARENT) -> Car:
	var car := Car.new()
	car.breakables = breakables
	if is_instance_valid(player):
		car.impact_effects = player.impact_effects
	car.police = patrol
	car.paint_color = Color("#d8dada") if patrol else Color(PALETTES[cars.size() % PALETTES.size()])
	if patrol and model == Car.Style.SWAT:
		car.style = Car.Style.SWAT
		car.paint_color = Color("#334753")
		car.set_meta("swat_vehicle",true)
	elif not patrol:
		if color.a>0:car.paint_color=color
		car.style=model
		if model==Car.Style.TAXI: car.paint_color=Color("#efb82a")
	car.position = at
	car.rotation.y = yaw
	car.npc_ejected.connect(eject_driver.bind(car))
	car.partner_ejected.connect(eject_partner.bind(car))
	car.driver_crime.connect(func(victim: Node3D, fatal: bool): driver_crime.emit(victim, fatal))
	add_child(car)
	cars.append(car)
	return car

func local_patrols(radius := 165.0) -> int:
	var count := 0
	for car in cars:
		if car.patrol_occupied() and car.position.distance_squared_to(player.position) < radius * radius:
			count += 1
	return count

func officer_style() -> Dictionary:
	var style: Dictionary = pedestrians.random_style()
	style.merge({"jacket": "#263b54", "shirt": "#aebbd0", "trousers": "#232f42", "trim": "#293547",
		"outfit": 1, "accessory": 2, "height": clampf(style.height, 0.98, 1.09), "officer": true}, true)
	return style

func patrol_style(armored: bool) -> Dictionary:
	var outfit := officer_style()
	if armored:
		outfit.merge({"swat":true,"jacket":"#253033","trousers":"#252e30"},true)
	return outfit

func seat_patrol_crew(car: Car, count: int) -> void:
	var armored := car.style == Car.Style.SWAT
	car.start_driver(patrol_style(armored))
	if armored: car.driver_health = 180
	if count>=2:
		car.seat_partner(patrol_style(armored))
		if armored: car.partner_health = 180

func wants_armored_response() -> bool:
	if get_parent().police.bank_waiting: return true
	if get_parent().police.stars < 5: return false
	var count := 0
	for unit in cars:
		if unit.has_meta("swat_vehicle") and not unit.exploded: count += 1
	return count < 2

func deploy_patrol(car: Car) -> Array[Node3D]:
	var issued: Array[Node3D] = []
	for side: float in [-1.0, 1.0]:
		var occupant := car.ai_driver if side < 0.0 else car.ai_partner
		if not is_instance_valid(occupant) or (car.driver_dead if side < 0.0 else car.partner_health <= 0):
			continue
		var at := car.access_point(side) + Vector3.UP * 0.05
		if not pedestrians.can_spawn_at(at, get_world_3d().direct_space_state):
			continue
		var officer: Node3D = pedestrians.spawn_agent(-1, at, occupant.appearance)
		if car.has_meta("swat_vehicle"):
			officer.equip_swat_armor()
			officer.set_meta("swat_rifle",true)
			preload("res://bank_cordon.gd").draw_rifle(officer)
		occupant.copy_wounds_to(officer.avatar)
		officer.rotation.y = car.rotation.y
		officer.health = car.driver_health if side < 0.0 else car.partner_health
		issued.append(officer)
		remember_patrol_officer(car,officer)
		car.open_door(0.83, side)
		car.create_tween().tween_method(car.open_door.bind(side), 0.83, 0.0, 0.55)
		occupant.queue_free()
		if side < 0.0:
			car.ai_driver = null
		else:
			car.ai_partner = null
	if not issued.is_empty():
		car.patrol_hold = true
	return issued

func eject_driver(character: Node3D, start: Vector3, heading: float, launch: Vector3, car: Car) -> void:
	if car.police:
		car.set_meta("driver_pistol_dropped",true)
	var occupant: CharacterBody3D = pedestrians.spawn_agent(-1, start, character.appearance)
	remember_patrol_officer(car,occupant)
	character.copy_wounds_to(occupant.avatar)
	occupant.rotation.y = heading
	occupant.ejected_in_crash(car, launch)

func eject_partner(character: Node3D, start: Vector3, heading: float, launch: Vector3, car: Car) -> void:
	if car.police:
		car.set_meta("partner_pistol_dropped",true)
	var occupant: CharacterBody3D = pedestrians.spawn_agent(-1,start,character.appearance)
	remember_patrol_officer(car,occupant)
	character.copy_wounds_to(occupant.avatar)
	occupant.rotation.y = heading
	occupant.ejected_in_crash(car,launch)

func trace_weapon(from: Vector3, to: Vector3, physical: Dictionary, bullets: bool, through_glass := false, excluded: Array[RID] = []) -> Dictionary:
	var best: Dictionary = {}
	var closest := from.distance_squared_to(to)
	for car in cars:
		if car.get_rid() in excluded:
			continue
		var near := Geometry3D.get_closest_point_to_segment(car.global_position, from, to)
		if car.global_position.distance_squared_to(near) > 7.0 or from.distance_squared_to(near) > closest + 11.0:
			continue
		var hit := car.trace_weapon(from, to, bullets, through_glass)
		if hit.is_empty():
			continue
		var distance := from.distance_squared_to(hit.position)
		if not physical.is_empty() and distance > from.distance_squared_to(physical.position) + 0.0004:
			if physical.collider != car or car.hull_covers_hit(physical.position, hit):
				continue
		if distance < closest:
			closest = distance
			best = hit
	return best

func nearby_car(at: Vector3) -> Car:
	var nearest: Car
	var distance := ASSIGN_RANGE
	var space := get_world_3d().direct_space_state
	for car in cars:
		if car.position.distance_squared_to(at)>25.0 or car.exploded or car.bike_tumbling or car.water_sinking or car.patrol_occupied() or is_instance_valid(car.driver) or is_instance_valid(car.reserved_by):
			continue
		for side in [-1.0, 1.0]:
			var door := car.access_point(side)
			var gap := door.distance_to(at)
			if gap >= distance:
				continue
			var reach := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.92, door + Vector3.UP * 0.92,
				1 | Car.VEHICLE_LAYER, [car.get_rid(), player.get_rid()])
			if space.intersect_ray(reach).is_empty():
				distance = gap
				nearest = car
	return nearest

func static_lane_open(lane: Lane) -> bool:
	if simulation_age < lane.check_after:
		return lane.passable
	lane.check_after = simulation_age + 12.0
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = static_probe
	query.transform = Transform3D(Basis(Vector3.UP, atan2(-lane.direction.x, -lane.direction.z)), lane.at(0.14) + Vector3.UP * 0.62)
	query.motion = lane.direction * maxf(0.0, lane.length - 0.28)
	query.collision_mask = 1
	var space := get_world_3d().direct_space_state
	lane.passable = space.intersect_shape(query, 1).is_empty() and space.cast_motion(query)[0] > 0.995
	return lane.passable

func next_lane(lane: Lane, threat := Vector3.INF, destination := Vector3.INF, recent: Array = []) -> int:
	if destination != Vector3.INF and pursuit_graph.has_point(lanes.find(lane)):
		var from := lanes.find(lane)
		var sector := population_cell(destination)
		var cached: Dictionary = pursuit_routes.get(sector,{})
		if not cached.has(from):
			var nearest := -1
			var gap := INF
			for radius in range(0,4):
				for x in range(-radius,radius+1):
					for z in range(-radius,radius+1):
						for id: int in spawn_grid.get(sector+Vector2i(x,z),[]):
							var candidate := lanes[id]
							if not candidate.connected:
								continue
							var point := Geometry3D.get_closest_point_to_segment(destination,candidate.at(0),candidate.at(candidate.length))
							var distance := point.distance_squared_to(destination)
							if distance<gap:
								nearest = id
								gap = distance
				if nearest>=0:
					break
			if nearest>=0:
				var path := pursuit_graph.get_id_path(from,nearest)
				for i in range(path.size()-1):
					cached[path[i]] = path[i+1]
			pursuit_routes[sector] = cached
			if pursuit_routes.size()>64:
				pursuit_routes.erase(pursuit_routes.keys()[0])
		var next: int = cached.get(from,-1)
		if next>=0 and next not in recent and lane.next.has(next) and static_lane_open(lanes[next]):
			return next
	var chosen := -1
	var best := -INF
	for index in lane.next:
		var branch := lanes[index]
		if not branch.connected or not static_lane_open(branch):
			continue
		var congestion := 0.0
		for car in cars:
			if car.route == index:
				congestion += 1.45 if car.speed < 1.8 else 0.67
		var alignment := lane.direction.dot(branch.direction)
		var score := alignment * 1.42 + (0.82 if branch.major else 0.0) + rng.randf_range(0, 1.16) - congestion
		if destination != Vector3.INF:
			if index in recent:
				score -= 25.0
			if alignment < -0.72 and lane.next.size() > 1:
				score -= 18.0
		if threat != Vector3.INF:
			var away := threat.direction_to(branch.start)
			score += away.dot(branch.direction) * 2.8
		if destination != Vector3.INF:
			var ahead := branch.at(minf(28.0, branch.length))
			score += (branch.start.distance_to(destination) - ahead.distance_to(destination)) * 0.24
			score += branch.direction.dot(branch.start.direction_to(destination)) * 2.8
		if score > best:
			best = score
			chosen = index
	return chosen

func recover_crashed_driver(car: Car) -> void:
	var lane := lanes[car.route]
	var along := clampf((car.position - lane.at(0.0)).dot(lane.direction), 0.0, lane.length)
	var offset := car.position - lane.at(along)
	offset.y = 0.0
	car.stranded = not car.pursuit and (offset.length_squared() > 3.1 * 3.1 or (-car.global_basis.z).dot(lane.direction) < 0.59)
	car.detour_wait = 0.0
	car.blocked_for = 0.0

func unstick_traffic(car:Car,obstruction:Dictionary) -> void:
	if car.pursuit and car.patrol_hold:return
	var blocker:Node=obstruction.get("body")
	if blocker is Car and not is_instance_valid(blocker.driver) and not blocker.pursuit and not is_instance_valid(blocker.reserved_by):
		var opposing:bool=(-car.global_basis.z).dot(-blocker.global_basis.z)< -0.3
		if opposing and car.get_instance_id()>blocker.get_instance_id() and gap_behind(car):
			car.detour.clear()
			car.detour_wait=2.2
			car.jam_age=1.0
			car.blocked_for=0.0
			return
	var nearest:=-1
	var best:=INF
	var cell:=population_cell(car.position)
	for x in range(-1,2):
		for z in range(-1,2):
			for index in spawn_grid.get(cell+Vector2i(x,z),[]):
				var lane:Lane=lanes[index]
				if not lane.connected or lane.next.is_empty():continue
				var along:=clampf((car.position-lane.at(0.0)).dot(lane.direction),0.0,lane.length)
				var point:=lane.at(along)
				var distance:=car.position.distance_squared_to(point)
				var heading:=(-car.global_basis.z).dot(lane.direction)
				var score:=distance+(1.0-heading)*8.0
				if score<best and distance<14.0*14.0 and heading> -0.15:
					best=score
					nearest=index
	if nearest>=0 and car.stranded:
		car.route=nearest
		car.next_route=-1
		car.stranded=false
		car.detour.clear()
		car.passed_stop=-1
	if car.route>=0 and not car.stranded and obstruction.gap<INF:
		car.detour_cooldown=0.0
		if plan_detour(car,lanes[car.route],maxf(2.0,obstruction.gap),0.0):
			car.jam_age=0.0
			return
	if gap_behind(car):
		car.detour.clear()
		car.detour_wait=1.2
		car.detour_cooldown=0.0
		car.blocked_for=0.0
		car.jam_age=2.0

func check_circling(car: Car, delta: float) -> void:
	# A tight turn at normal traffic speed can have a diameter over 8 m.
	# Count net yaw, so steering corrections on an S bend cancel each other.
	if car.circle_anchor == Vector3.INF or car.circle_age > 12.0 or car.sliding() \
			or car.circle_anchor.distance_squared_to(car.position) > 16.0 * 16.0:
		car.circle_anchor = car.position
		car.circle_age = 0.0
		car.circle_rotation = 0.0
		car.circle_heading = car.rotation.y
		return
	car.circle_age += delta
	car.circle_rotation += angle_difference(car.circle_heading,car.rotation.y)
	car.circle_heading = car.rotation.y
	if absf(car.circle_rotation) < TAU * 0.75 or car.circle_age < 1.5: return
	car.circle_anchor = Vector3.INF
	car.stranded = true
	car.detour.clear()
	car.detour_wait = 0.0
	car.next_route = -1
	car.clear_road_until = 0.0
	unstick_traffic(car, road_scan(car))
	car.detour_cooldown = 1.0

func planned_medical_next(car: Car, lane: Lane, threat: Vector3, destination: Vector3) -> int:
	if car.has_meta("medical_route"):
		var path: PackedInt64Array = car.get_meta("medical_route")
		var position := path.find(car.route)
		if position >= 0 and position + 1 < path.size() and lane.next.has(path[position+1]):
			return int(path[position+1])
		if position == path.size()-1:
			return -1
	return next_lane(lane,threat,destination,car.pursuit_recent if car.pursuit else [])

func drive_ai(car: Car, delta: float) -> void:
	if car.pursuit and not car.has_meta("medical_route") and offroad_pursuit(car,delta):
		return
	if car.police and car.pursuit and is_instance_valid(player.car) and player.car_phase == player.CarPhase.DRIVER and player.car.position.distance_squared_to(car.patrol_destination)<30*30:
		var target_car: Car = player.car
		var gap := car.position.distance_to(target_car.position)
		if gap < 42.0 and absf(car.position.y-target_car.position.y)<2.0:
			if pursuit_intercept(car,target_car,delta):
				return
	var lane := lanes[car.route]
	var escaping := car.escape_time > 0.0
	var threat := car.escape_from if escaping else Vector3.INF
	var destination := car.patrol_destination if car.pursuit else Vector3.INF
	car.detour_cooldown = maxf(0.0, car.detour_cooldown - delta)
	if car.detour_wait > 0.0:
		car.detour_wait -= delta
		car.drive(delta, -2.6, 0.0)
		return
	if not car.detour.is_empty():
		follow_detour(car, delta)
		return
	if car.next_route < 0:
		car.next_route = planned_medical_next(car, lane, threat, destination)
	var progress := (car.position - lane.start).dot(lane.direction)
	if car.next_route >= 0 and progress > lane.length - 0.65:
		if car.pursuit:
			car.pursuit_recent.append(car.route)
			if car.pursuit_recent.size() > 6:
				car.pursuit_recent.pop_front()
		else:
			car.pursuit_recent.clear()
		car.route = car.next_route
		car.next_route = planned_medical_next(car, lanes[car.route], threat, destination)
		car.stopped_for = -1.0
		car.passed_stop = -1
		lane = lanes[car.route]
		progress = (car.position - lane.start).dot(lane.direction)
	var target := lane.cap + (14.0 if car.pursuit else (7.8 if escaping else 0.0))
	if car.has_meta("medical_route"):
		target = minf(target, 12.0)
	var lookahead := clampf(car.speed * 0.53, 3.8, 7.3)
	var aim := lane.at(clampf(progress + lookahead, 0.1, lane.length))
	var indicator := 0
	var remaining := lane.length - progress
	if car.next_route >= 0 and remaining < 14.0:
		var branch := lanes[car.next_route]
		var turn := lane.direction.cross(branch.direction).y
		if absf(turn) > 0.38:
			target = minf(target, 5.2 + maxf(0.0, remaining - 5.0) * 0.38)
			indicator = -1 if turn > 0.0 else 1
		if remaining < lookahead:
			var end := lane.at(lane.length)
			var blend := clampf((lookahead - remaining) / lookahead + 0.18, 0.0, 1.0)
			if turn < -0.38:
				# On the inside of a corner, the first point on the offset exit
				# lane can be behind us. Aim ahead of our projection instead.
				var along := maxf(0.0, (car.position - branch.start).dot(branch.direction))
				aim = end.lerp(branch.at(along + lookahead), blend)
			else:
				var pivot := end.lerp(branch.at(0.0), 0.52)
				aim = pivot.lerp(branch.at(lookahead - remaining), blend)
	elif car.next_route < 0:
		target = minf(target, sqrt(maxf(0.0, remaining - 1.8) * 7.4))
		if remaining < 2.0 and car.speed < 0.15:
			car.stranded = true
	target = obey_controls(car, lane, progress, target, delta)
	if not car.pursuit:
		target = junction_limit(car, lane, remaining, target)
	var scan := traffic_scan(car)
	var crossing := player_risk(car, lane.direction)
	var yielding:=target<1.6
	if not car.pursuit and is_instance_valid(pedestrians) and not pedestrians.crossing_walkers.is_empty():
		var safe_speed:=crossing_speed(car,lane.direction)
		if safe_speed<INF:
			target=minf(target,safe_speed)
			yielding=true
	var ahead_car:=scan.body as Car
	if not car.pursuit and ahead_car and ahead_car.route>=0 and not ahead_car.wrecked and ahead_car.yielding_until>simulation_age and lane.direction.dot(-ahead_car.global_basis.z)>0.72:
		# Propagate a real queue down the lane. Do not treat it as a breakdown.
		car.yielding_until=maxf(car.yielding_until,ahead_car.yielding_until-0.01)
		yielding=true
	elif yielding:
		car.yielding_until=simulation_age+0.38
	var hazard_distance: float = minf(scan.gap, crossing.gap)
	if hazard_distance < INF:
		var obstacle: Car = ahead_car
		var can_pass := car.pursuit or (not yielding and (obstacle==null or obstacle.route<0 or obstacle.wrecked or (absf(obstacle.speed)<1.2 and obstacle.jam_age>3.5)))
		if can_pass and target > 1.4 and remaining > hazard_distance + (6.0 if car.pursuit else 11.0) and car.detour_cooldown <= 0.0:
			car.detour_cooldown = 0.34
			var away: float = crossing.away
			if plan_detour(car, lane, hazard_distance, away):
				follow_detour(car, delta)
				return
		var room := 1.12 if crossing.gap < INF else 1.80
		var lead_speed:=0.0
		if obstacle and crossing.gap>=scan.gap and lane.direction.dot(-obstacle.global_basis.z)>0.85:
			lead_speed=maxf(0,obstacle.speed)
			room+=maxf(0.0,car.speed)*0.43
		var clearance:float=hazard_distance-room
		var safe_speed:=sqrt(maxf(0.0,lead_speed*lead_speed+clearance*7.2))
		if clearance<0:safe_speed=minf(safe_speed,maxf(0.0,lead_speed+clearance))
		target=minf(target,safe_speed)
		if absf(car.speed) < 0.45 and hazard_distance < 4.0 and can_pass and crossing.gap == INF and remaining > 15.0:
			car.blocked_for += delta
			if car.blocked_for > 1.15 and car.detour_cooldown <= 0.03 and gap_behind(car):
				car.detour_wait = 1.02
				car.blocked_for = 0.0
		else:
			car.blocked_for = 0.0
	else:
		car.blocked_for = 0.0
	var needs_space: bool = target < 0.8 or (crossing.gap < 2.25 and target < 2.8)
	if escaping and not car.escape_backed and needs_space and absf(car.speed) < 0.45 and gap_behind(car):
		car.escape_backed = true
		car.detour_wait = 0.78
		car.drive(delta, -2.6, 0.0)
		return
	var direction := aim - car.position
	var angle := atan2(-direction.x, -direction.z)
	var steering := clampf(angle_difference(car.rotation.y, angle) * 1.85, -1.0, 1.0)
	if absf(steering) > 0.88:
		target = minf(target, 4.8)
	car.drive(delta, target, steering, false, indicator)

func offroad_pursuit(car: Car, delta: float) -> bool:
	if car.patrol_destination == Vector3.INF or car.patrol_hold or car.detour_wait>0:
		return false
	var target := car.patrol_destination
	var gap := car.position.distance_to(target)
	if gap>140.0 or gap<8.0 or absf(car.position.y-target.y)>2.5:
		return false
	var direction := target-car.position
	direction.y=0
	var forward := -car.global_basis.z
	if forward.dot(direction.normalized()) < -0.20:
		return false
	var start := car.position+Vector3.UP*0.75+forward*2.2
	var finish := target+Vector3.UP*0.75
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(start,finish,1|8|16,[car.get_rid()]))
	if not hit.is_empty():
		var object = hit.collider
		var suspect: bool = is_instance_valid(player.car) and object==player.car
		var destructible := false
		if object is StaticBody3D and object.has_meta("breakable_owners"):
			var owner: int = object.shape_find_owner(hit.shape)
			var owners: Dictionary = object.get_meta("breakable_owners")
			if owners.has(owner):
				var piece = breakables.pieces[owners[owner]]
				destructible = piece.kind in ["tree","fence","lamp","signal"]
		if not suspect and not destructible:
			return false
	var heading := atan2(-direction.x,-direction.z)
	var steer := clampf(angle_difference(car.rotation.y,heading)*1.8,-1,1)
	var speed_target := 26.0 if gap>18 else 16.0
	if absf(steer)>0.75:
		speed_target=12.0
	car.drive(delta,speed_target,steer)
	return true

func pursuit_intercept(car: Car, suspect: Car, delta: float) -> bool:
	if car.sliding() or car.traffic_hold > 0.0:
		return false
	var gap := car.position.distance_to(suspect.position)
	var forward := -car.global_basis.z
	var suspect_velocity := suspect.world_velocity()
	var target := suspect.position + suspect_velocity * clampf(gap / 27.0,0.08,1.0)
	var direction := target-car.position
	direction.y = 0
	if direction.length_squared()<0.1:
		return false
	var alignment := forward.dot(direction.normalized())
	if alignment < -0.45 and gap > 12:
		return false
	var scan := road_scan(car)
	var blocker = scan.body
	var suspect_ahead := alignment > 0.65 and gap < 18.0
	var target_obstructed: bool = is_instance_valid(blocker) and blocker is Node3D and blocker.global_position.distance_to(suspect.global_position) < 3.8
	if scan.gap < 8 and blocker != suspect and not (suspect_ahead and (blocker == player or target_obstructed)):
		if car.detour.is_empty() and car.detour_cooldown<=0:
			car.detour_cooldown=0.5
			if plan_detour(car,lanes[car.route],scan.gap,0):
				follow_detour(car,delta)
				return true
		if absf(car.speed)<0.7:
			car.pursuit_stuck += delta
			if car.pursuit_stuck>0.9 and gap_behind(car):
				car.detour_wait=0.8
				car.pursuit_stuck=0
				return false
		return false
	car.pursuit_stuck=0
	car.detour.clear()
	var angle := atan2(-direction.x,-direction.z)
	var steering := clampf(angle_difference(car.rotation.y,angle)*2.0,-1.0,1.0)
	var speed_target := 32.0 if gap>8 else maxf(15.0,suspect_velocity.length()+7.0)
	if absf(steering)>0.85:
		speed_target=minf(speed_target,14.0)
	car.drive(delta,speed_target,steering)
	return true

func obey_controls(car: Car, lane: Lane, progress: float, target: float, delta: float) -> float:
	if car.pursuit:
		for rule in lane.controls:
			var distance: float = rule[0]-progress
			if distance > -1.0 and distance < 10.0 and not escape_junction_clear(car,lane,rule[0]):
				return minf(target,6.5)
		return target
	for index in lane.controls.size():
		var rule: Array = lane.controls[index]
		var remaining: float = rule[0] - progress
		if index <= car.passed_stop or remaining < -0.50 or remaining > 29.0:
			continue
		if rule[2] == "signal":
			var green := lights.vehicle_green(rule[1])
			var fleeing_through := not green and (car.escape_time > 0.0 or car.pursuit) and remaining < 3.6 \
				and escape_junction_clear(car, lane, rule[0])
			if green or fleeing_through:
				if remaining < 0.65:
					car.passed_stop = index
				if fleeing_through:
					target = minf(target, 7.5)
				continue
		elif absf(car.speed) < 0.24 and remaining < 0.8:
			car.stopped_for = maxf(car.stopped_for, 0.0) + delta
			var pause_time := 1.35 if rule[2] == "stop" else 0.52
			if car.stopped_for >= pause_time:
				car.passed_stop = index
				car.stopped_for = -1.0
				continue
		return minf(target, sqrt(maxf(0.0, remaining - 0.23) * 7.5))
	return target

func escape_junction_clear(car: Car, lane: Lane, stop_at: float) -> bool:
	var center := lane.at(stop_at) + lane.direction * 3.6
	for other in cars:
		if other == car or other.speed < 1.0 or other.position.distance_squared_to(center) > 15.0 * 15.0:
			continue
		var toward := other.world_velocity()
		if absf(toward.normalized().dot(lane.direction)) < 0.80 and (center - other.position).dot(toward) > 0.0:
			return false
	var end := center + lane.direction * 3.6
	if car.next_route >= 0 and lane.length - stop_at < 7.2:
		var outgoing := lanes[car.next_route]
		return corridor_free(car, car.position, lane.at(lane.length)) \
			and corridor_free(car, lane.at(lane.length), outgoing.at(minf(4.2, outgoing.length)))
	return corridor_free(car, car.position, end)

func junction_limit(car: Car, lane: Lane, remaining: float, target: float) -> float:
	if lane.next.size() < 2 or remaining > 13.0 or remaining < 2.5:
		return target
	var branch := lanes[car.next_route] if car.next_route >= 0 else lane
	var turns_left := lane.direction.cross(branch.direction).y > 0.38
	var right := lane.direction.cross(Vector3.UP)
	for other in cars:
		if other == car or other.route < 0 or is_instance_valid(other.reserved_by) or other.speed < 0.8:
			continue
		var offset := other.position - lane.finish
		if offset.length_squared()>196.0: continue
		var other_lane := lanes[other.route]
		var distance := offset.length()
		if distance > 14.0 or other_lane.direction.dot(offset) > -0.5:
			continue
		var same_approach := lane.direction.dot(other_lane.direction) > 0.82
		if same_approach or distance / other.speed > 2.3:
			continue
		var has_priority := other_lane.major and not lane.major
		has_priority = has_priority or (other_lane.major == lane.major and right.dot(offset) > 2.3)
		has_priority = has_priority or (turns_left and lane.direction.dot(other_lane.direction) < -0.70)
		if has_priority:
			target = minf(target, sqrt(maxf(0.0, remaining - 3.9) * 6.8))
	return target

# Reuse only a clear result for a straight, distant, civilian car.
# Approaches to hazards, nearby traffic and pursuits always probe each tick.
func traffic_scan(car: Car) -> Dictionary:
	if car.pursuit or car.escape_time > 0.0 or car.position.distance_squared_to(player.position) < 19.0*19.0:
		car.clear_road_until = 0.0
		return road_scan(car)
	if simulation_age < car.clear_road_until and car.clear_heading.dot(car.global_basis.z) > 0.9998:
		return {"gap": INF, "body": null}
	var result := road_scan(car)
	if result.gap == INF:
		car.clear_heading = car.global_basis.z
		car.clear_road_until = simulation_age + (0.084 if car.speed < 9.0 else 0.05)
	else:
		car.clear_road_until = 0.0
	return result

func road_scan(car: Car) -> Dictionary:
	var forward := -car.global_basis.z
	var space := get_world_3d().direct_space_state
	var view := maxf(9.0, car.speed * 0.92 + 6.0)
	var nearest := INF
	var body: Object
	var bumper := car.position + Vector3.UP * 0.55 + forward * (1.07 if car.bike else 2.12)
	var axis := car.global_basis.x
	if car.road_probe==null:
		car.road_probe=PhysicsRayQueryParameters3D.create(bumper,bumper+forward*view,ROAD_OBSTACLES,[car.get_rid()])
	var probe := car.road_probe
	const SEDAN_WIDTHS=[-0.68,-0.30,0.0,0.30,0.68]
	const BIKE_WIDTHS=[-0.31,0.0,0.31]
	for side: float in (BIKE_WIDTHS if car.bike else SEDAN_WIDTHS):
		var start := bumper + axis * side
		probe.from = start
		probe.to = start + forward * view
		var hit := space.intersect_ray(probe)
		if not hit.is_empty() and start.distance_to(hit.position) < nearest:
			nearest = start.distance_to(hit.position)
			body = hit.collider
	return {"gap": nearest, "body": body}

func crossing_speed(car:Car,forward:Vector3) -> float:
	var across:=forward.cross(Vector3.UP)
	var limit:=INF
	for person in pedestrians.crossing_walkers:
		if not is_instance_valid(person) or person.dead:continue
		var offset:Vector3=person.position-car.position
		var ahead:=offset.dot(forward)-(1.1 if car.bike else 2.15)
		if ahead<0 or ahead>26 or absf(offset.y)>1.3:continue
		var side:=offset.dot(across)
		var predicted:float=side+person.velocity.dot(across)*clampf(ahead/maxf(3.0,car.speed),0.0,2.0)
		if absf(side)<1.5 or absf(predicted)<1.55 or signf(side)!=signf(predicted):
			limit=minf(limit,sqrt(maxf(0.0,ahead-2.0)*9.4))
	return limit

func player_risk(car: Car, forward: Vector3) -> Dictionary:
	var clear := {"gap": INF, "away": 0.0}
	if not is_instance_valid(player) or player.flying or is_instance_valid(player.car) or absf(player.position.y - car.position.y) > 1.15:
		return clear
	var offset := player.position - car.position
	var travel := offset.dot(forward)
	if travel < 0.0 or travel > 19.0:
		return clear
	var lateral := forward.cross(Vector3.UP)
	var at_side := offset.dot(lateral)
	var foot_speed := player.get_real_velocity()
	var arrival := clampf((travel - 2.1) / maxf(absf(car.speed), 5.0), 0.0, 1.35)
	var predicted := at_side + foot_speed.dot(lateral) * arrival
	if absf(at_side) > 1.32 and absf(predicted) > 1.30 and signf(at_side) == signf(predicted):
		return clear
	if absf(at_side) > 5.3:
		return clear
	var away := -signf(predicted) if absf(predicted) > 0.16 else -signf(foot_speed.dot(lateral))
	return {"gap": maxf(0.0, travel - 2.12), "away": away}

func plan_detour(car: Car, lane: Lane, gap: float, preferred: float) -> bool:
	if gap < 1.8:
		return false
	var forward := lane.direction
	var right := forward.cross(Vector3.UP)
	var progress := (car.position - lane.start).dot(forward)
	for index in lane.controls.size():
		var rule: Array = lane.controls[index]
		if index <= car.passed_stop or rule[0] < progress or rule[0] > progress + gap + 17.2:
			continue
		if not car.pursuit and (rule[2] != "signal" or not lights.vehicle_green(rule[1])):
			return false
	var from := Vector3(car.position.x, lane.start.y, car.position.z)
	var current_side := (from - lane.at(progress)).dot(right) + lane.offset.dot(right)
	var available := lane.half_width - 0.89 + (2.9 if car.pursuit else (1.45 if lane.half_width < 1.8 else 0.0))
	var sides := [-1.0, 1.0] if preferred <= 0.0 else [1.0, -1.0]
	for side: float in sides:
		var shift := side * minf(4.1 if car.pursuit else 2.88, maxf(0.0, available - current_side * side))
		if absf(shift) < (1.27 if preferred != 0.0 else 1.84):
			continue
		var entry := from + forward * clampf(gap * 0.79, 2.7, 6.9) + right * shift
		var clear := from + forward * (gap + 8.3) + right * shift
		var finish := lane.at(minf(progress + gap + 16.5, lane.length - 0.14))
		if car.next_route>=0 and progress+gap+16.5>lane.length:
			var next:Lane=lanes[car.next_route]
			finish=next.at(clampf(progress+gap+16.5-lane.length,0.2,next.length-0.14))
		if corridor_free(car, from, entry) and corridor_free(car, entry, clear) and corridor_free(car, clear, finish):
			car.detour = PackedVector3Array([entry, clear, finish])
			car.blocked_for = 0.0
			return true
	return false

func corridor_free(car: Car, from: Vector3, to: Vector3) -> bool:
	var run := to - from
	run.y = 0.0
	if run.length_squared() < 0.03:
		return true
	var yaw := atan2(-run.x, -run.z)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = corridor_box
	query.collision_mask = ROAD_OBSTACLES
	query.exclude = [car.get_rid()]
	var space := get_world_3d().direct_space_state
	var steps := maxi(2, ceili(run.length() / 1.35))
	for index in range(1, steps + 1):
		query.transform = Transform3D(Basis(Vector3.UP, yaw), from.lerp(to, float(index) / steps) + Vector3.UP * 0.68)
		if not space.intersect_shape(query, 1).is_empty():
			return false
	return true

func gap_behind(car: Car) -> bool:
	var from := car.position
	return corridor_free(car, from, from + car.global_basis.z * 2.0)

func follow_detour(car: Car, delta: float) -> void:
	# A car may pass a corner outside its arrival radius, especially on a
	# short lane change. Never turn back to chase a point behind the axle.
	var forward := -car.global_basis.z
	var offset := Vector3.ZERO
	while not car.detour.is_empty():
		offset = car.detour[0] - car.position
		offset.y = 0.0
		if offset.length_squared() > 1.16 and offset.dot(forward) > 0.25:
			break
		car.detour.remove_at(0)
	if car.detour.is_empty():
		car.detour_cooldown = 0.28
		return
	var desired := atan2(-offset.x, -offset.z)
	var steering := clampf(angle_difference(car.rotation.y, desired) * 2.4, -1.0, 1.0)
	var scan := road_scan(car)
	var cap := 13.0 if car.pursuit else (7.0 if car.escape_time > 0.0 else 5.8)
	if scan.gap < 2.8:
		cap = minf(cap, sqrt(maxf(0.0, scan.gap - 0.38) * 7.8))
		if absf(car.speed) < 0.22:
			car.blocked_for += delta
			if car.blocked_for > 0.64:
				car.detour.clear()
				car.detour_cooldown = 0.19
				car.blocked_for = 0.0
	else:
		car.blocked_for = 0.0
	var turn_signal := -1 if steering > 0.22 else (1 if steering < -0.22 else 0)
	car.drive(delta, cap, steering, false, turn_signal)

func open_escape_door(car: Car, side: float) -> bool:
	var at := car.access_point(side)
	var ray := PhysicsRayQueryParameters3D.create(car.position+Vector3.UP,at+Vector3.UP,ROAD_OBSTACLES,[car.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func abandon_car(car: Car, side: float) -> void:
	var at := car.access_point(side)
	var previous := car.ai_driver
	var nearest := -1
	var shortest := INF
	for id in pedestrians.sectors.get(pedestrians.sector_of(at),[]):
		var d: float = pedestrians.nodes[id].distance_squared_to(at)
		if d < shortest:
			shortest = d
			nearest = id
	var walker = pedestrians.spawn_agent(nearest,at,previous.appearance)
	previous.copy_wounds_to(walker.avatar)
	walker.health = car.driver_health
	car.ai_driver = null
	previous.queue_free()
	car.route = -1
	car.speed = 0
	car.escape_time = 0
	car.open_door(0.95,side)
	walker.panic_from(car.escape_from,0.05)
	var closing := car.create_tween()
	closing.tween_interval(0.50)
	closing.tween_method(func(v: float): car.open_door(v,side),0.95,0.0,0.45)

func release_ai_driver(car: Car, side: float) -> void:
	if not is_instance_valid(car.ai_driver):
		return
	var previous := car.ai_driver
	var style := previous.appearance
	var at := previous.global_position
	var was_dead := car.driver_dead
	car.ai_driver.hide()
	car.ai_driver.queue_free()
	car.ai_driver = null
	car.driver_dead = false
	car.route = -1
	var best := INF
	var node := -1
	for index in pedestrians.nodes.size():
		if pedestrians.crossing_nodes.has(index) or pedestrians.doors.has(index):
			continue
		var gap: float = at.distance_squared_to(pedestrians.nodes[index])
		if gap < best:
			best = gap
			node = index
	var displaced: CharacterBody3D = pedestrians.spawn_agent(node, at, style)
	previous.copy_wounds_to(displaced.avatar)
	displaced.health = 0 if was_dead else car.driver_health
	displaced.dead = was_dead
	displaced.rotation.y = car.rotation.y - side * 1.09
	displaced.pushed_from_car(car, car.global_basis.x * side - car.global_basis.z * 0.18)
	if was_dead:
		displaced.gets_up_after_hit = false
