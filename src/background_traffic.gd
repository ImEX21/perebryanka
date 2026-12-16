extends Node

const Car = preload("res://sedan.gd")
const Walker = preload("res://pedestrian.gd")

class Traveler:
	var segment: int
	var body_style: int = -1
	var model_key: String
	var visible_segment := -1
	var next := -1
	var previous := -1
	var distance := 0.0
	var speed := 0.0
	var appearance: Dictionary
	var color: Color
	var vehicle: bool
	var patrol := false
	var actor: Node3D
	var retired := false
	var density_rank := 0.0
	var enabled := true
	var start_point := Vector3.INF
	var end_point := Vector3.INF
	var yaw := 0.0
	var sample_time := 0.0
	var deferred_steps := 0

var city: Node3D
var records: Array[Traveler] = []
var rng := RandomNumberGenerator.new()
# Every background journey advances once per simulation second. Spread
# that work across physics ticks instead of advancing 500 actors at once.
const SLICES := 60
const DENSITY := [0.30,0.55,0.78,1.0]
var group := 0
var clock := 0.0
var age := 0.0
var replenish_in := 0.0
var lane_occupants: Dictionary = {}
var live_lanes: Dictionary = {}
var ghosts: Dictionary = {}
var silhouettes := preload("res://traffic_silhouettes.gd").new()

func configure(world: Node3D) -> void:
	city = world
	add_child(silhouettes)
	rng.seed = 71832
	var lanes = city.vehicles.lanes
	var starts: Array = city.crowd.links.keys()
	for i in 4200:
		var person := Traveler.new()
		person.density_rank = float((i*37)%100)/100.0
		person.vehicle = i < 1250
		person.model_key = "car%d" % (i%city.vehicles.PALETTES.size()) if person.vehicle else "person%d" % (i%city.crowd.COATS.size())
		person.patrol = person.vehicle and i%40==0
		if person.patrol:
			person.model_key = "police"
		if person.vehicle:
			person.segment = rng.randi_range(0,lanes.size()-1)
			var lane = lanes[person.segment]
			if not lane.connected:
				continue
			person.speed = lane.cap*rng.randf_range(0.54,0.90)
			person.distance = rng.randf()*lane.length
			person.color = Color(city.vehicles.PALETTES[i%city.vehicles.PALETTES.size()])
		else:
			person.segment = starts[rng.randi_range(0,starts.size()-1)]
			person.speed = rng.randf_range(1.25,1.7)
			person.color = Color(city.crowd.COATS[i%city.crowd.COATS.size()])
		if person.vehicle:
			var occupied := false
			for other: Traveler in lane_occupants.get(person.segment,[]):
				if absf(other.distance-person.distance)<8.0:
					occupied = true
					break
			if occupied:
				continue
		records.append(person)
		if person.vehicle:
			register_lane(person)
	silhouettes.configure(city)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(city) or not city.player.active:
		return
	age += delta
	clock += delta
	var camera := get_viewport().get_camera_3d()
	if not is_instance_valid(camera):
		return
	while clock >= 1.0 / SLICES:
		clock -= 1.0 / SLICES
		advance_slice(camera)
	if Engine.get_physics_frames() % 3 == 0:
		silhouettes.update_travelers(ghosts, age, camera)

func advance_slice(camera: Camera3D) -> void:
	var car_count := 0
	var people_count := 0
	live_lanes.clear()
	for car in city.vehicles.cars:
		if car.route >= 0:
			car_count += 1
			if not live_lanes.has(car.route):
				live_lanes[car.route] = []
			var lane = city.vehicles.lanes[car.route]
			live_lanes[car.route].append((car.position-lane.at(0)).dot(lane.direction))
	for person in city.crowd.agents:
		if not person.on_shift and not person.detained:
			people_count += 1
	replenish_in -= 1.0 / SLICES
	if replenish_in <= 0:
		replenish_in = 0.7
		var nearby := 0
		for car in city.vehicles.cars:
			if car.route >= 0 and car.position.distance_squared_to(city.player.position)<city.graphics.traffic_range()**2:
				nearby += 1
		var minimum := maxi(4,roundi(city.graphics.car_budget()*0.55))
		if nearby<minimum and car_count<city.graphics.car_budget():
			if city.vehicles.spawn_near(false):
				var car = city.vehicles.cars.back()
				adopt_car(car)
				car_count += 1
	var density: float = DENSITY[city.graphics.traffic_density]
	var travel_range: float = city.graphics.traffic_range()
	var car_range_sq := travel_range * travel_range
	var foot_range_sq := car_range_sq * 0.68 * 0.68
	var ghost_range_sq := minf(camera.far+16, travel_range*2.5)**2
	# Outside even the silhouette radius, amortize route stepping. Keep
	# enough lead for a fast approach and stagger the work across slices.
	var coarse_sq := (sqrt(ghost_range_sq) + 70.0) ** 2
	var player_at: Vector3 = city.player.global_position
	var camera_at := camera.global_position
	var car_limit: int = city.graphics.car_budget()
	var foot_limit: int = city.graphics.pedestrian_budget()
	var spawned:=false
	for i in range(group,records.size(),SLICES):
		var t := records[i]
		t.enabled = t.density_rank <= density
		if t.retired or is_instance_valid(t.actor):
			continue
		if not t.enabled:
			ghosts.erase(t)
			t.deferred_steps = 0
			continue
		if t.end_point != Vector3.INF and t.end_point.distance_squared_to(camera_at) > coarse_sq:
			if t.deferred_steps < 3 and (floori(age) + floori(float(i)/SLICES)) % 4 != 0:
				t.deferred_steps += 1
				continue
		var coarse := t.deferred_steps != 0
		var last_segment := t.segment
		var last_next := t.next
		t.visible_segment = last_segment
		var destination := advance(t, 1 + t.deferred_steps)
		t.deferred_steps = 0
		if t.vehicle and t.segment != last_segment:
			lane_occupants[last_segment].erase(t)
			register_lane(t)
		if coarse:
			# Resume from the current segment after a teleport or a change
			# of draw distance. Don't render a chord through several corners.
			last_segment = t.segment
			last_next = t.next
			t.visible_segment = t.segment
		var point := t.end_point if not coarse and t.end_point!=Vector3.INF else destination
		t.start_point = point
		t.end_point = destination
		t.sample_time = age
		if t.vehicle:
			var lane = city.vehicles.lanes[last_segment]
			var along: float = clampf((point-lane.at(0)).dot(lane.direction),0,lane.length)
			point = lane.at(along)
			t.start_point = point
			if t.segment != last_segment:
				t.end_point = lane.at(lane.length)
			t.yaw = atan2(-lane.direction.x,-lane.direction.z)
		var direction := t.end_point-point
		if not t.vehicle and direction.length_squared()>0.01:
			t.yaw = atan2(-direction.x,-direction.z)
		var was_visible := ghosts.has(t)
		if not t.vehicle and t.enabled and point.distance_squared_to(camera_at)<ghost_range_sq:
			ghosts[t] = true
		else:
			ghosts.erase(t)
		var gap: float = point.distance_squared_to(player_at)
		if spawned and gap>28*28:continue
		if t.vehicle and (car_count < car_limit or gap<23*23) and gap < car_range_sq and gap > 4*4:
			if promote_car(t,point,last_segment,false):
				spawned=true
				ghosts.erase(t)
				car_count += 1
		elif not t.vehicle and (people_count < foot_limit or gap<14*14) and gap < foot_range_sq and gap > 2*2:
			var space := city.get_world_3d().direct_space_state
			if ((was_visible) or city.crowd.hidden(camera,point,space)) and city.crowd.can_spawn_at(point,space):
				ghosts.erase(t)
				if t.appearance.is_empty():
					t.appearance = silhouettes.styles[t.model_key].duplicate(true)
				var ped: Walker = city.crowd.spawn_agent(last_segment,point,t.appearance)
				t.appearance = ped.style
				ped.speed = t.speed
				ped.normal_speed = t.speed
				ped.from_node = t.previous
				ped.next_node = last_next if last_next>=0 else (t.next if t.segment==last_segment else t.segment)
				ped.next_axis = axis_for(ped.node,ped.next_node)
				ped.set_meta("traveler",t)
				t.actor = ped
				people_count += 1
				spawned=true
	group = (group+1)%SLICES

func adopt_car(car: Car) -> void:
	if car.has_meta("traveler"):
		return
	var t := Traveler.new()
	t.vehicle = true
	t.segment = car.route
	t.speed = maxf(4.0,car.speed)
	t.body_style = car.style
	t.color = car.paint_color
	t.patrol = car.police
	t.model_key = "police" if car.police else "car0"
	for i in city.vehicles.PALETTES.size():
		if car.paint_color.is_equal_approx(Color(city.vehicles.PALETTES[i])) and not car.police:
			t.model_key = "car%d" % i
			break
	t.appearance = car.ai_driver.appearance.duplicate(true)
	var lane = city.vehicles.lanes[t.segment]
	t.distance = clampf((car.position-lane.at(0)).dot(lane.direction),0,lane.length)
	t.start_point = car.position
	t.end_point = car.position
	t.sample_time = age
	t.actor = car
	t.density_rank = 0.0
	car.set_meta("traveler",t)
	records.append(t)
	register_lane(t)

func register_lane(t: Traveler) -> void:
	if not lane_occupants.has(t.segment):
		lane_occupants[t.segment] = []
	lane_occupants[t.segment].append(t)

func axis_for(node: int, next_node: int) -> int:
	for edge: Vector2i in city.crowd.links.get(node,[]):
		if edge.x == next_node:
			return edge.y
	return -1

func advance(t: Traveler, seconds := 1) -> Vector3:
	var old_distance := t.distance
	t.distance += t.speed * seconds
	for step in 12:
		if t.vehicle:
			var lane = city.vehicles.lanes[t.segment]
			for other: Traveler in lane_occupants.get(t.segment,[]):
				if other==t or not other.enabled or other.retired or is_instance_valid(other.actor) or other.distance<=old_distance:
					continue
				t.distance = minf(t.distance,maxf(old_distance,other.distance-5.8))
			for occupied: float in live_lanes.get(t.segment,[]):
				if occupied>old_distance:
					t.distance = minf(t.distance,maxf(old_distance,occupied-7.2))
			for rule in lane.controls:
				if rule[2]=="signal" and old_distance<=rule[0] and t.distance>=rule[0] and not city.vehicles.lights.vehicle_green(rule[1]):
					t.distance = rule[0]
					return lane.at(t.distance)
			old_distance = 0
			if t.distance < lane.length:
				return lane.at(t.distance)
			t.distance -= lane.length
			var following: Array = lane.next
			if following.is_empty():
				t.distance = lane.length
				return lane.at(lane.length)
			var first := rng.randi_range(0,following.size()-1)
			for offset in following.size():
				var link: int = following[(first+offset)%following.size()]
				if city.vehicles.lanes[link].connected:
					t.segment = link
					break
		else:
			var at: Vector3 = city.crowd.nodes[t.segment]
			if t.next < 0:
				var choices: Array = city.crowd.links[t.segment]
				var index := rng.randi_range(0,choices.size()-1)
				var edge: Vector2i = choices[index]
				if choices.size()>1 and edge.x==t.previous:
					edge = choices[(index+1)%choices.size()]
				t.next = edge.x
				if edge.y>=0 and not city.crowd.lights.pedestrian_green(edge.y,1.0):
					t.next = -1
					t.distance = 0
					return at
			var dest: Vector3 = city.crowd.nodes[t.next]
			var length := at.distance_to(dest)
			if t.distance < length:
				return at.move_toward(dest,t.distance)
			t.distance -= length
			t.previous = t.segment
			t.segment = t.next
			t.next = -1
	return city.vehicles.lanes[t.segment].at(0.0) if t.vehicle else city.crowd.nodes[t.segment]

func promote_car(t: Traveler, at: Vector3, segment: int, had_silhouette: bool) -> bool:
	var cars = city.vehicles
	var lane = cars.lanes[segment]
	var yaw := atan2(-lane.direction.x,-lane.direction.z)
	if (not had_silhouette and not cars.offscreen(at,yaw)) or not cars.open_space(at,yaw) or not cars.static_lane_open(lane):
		return false
	for nearby in cars.cars:
		if nearby.position.distance_squared_to(at)<7*7:
			return false
	var patrol: bool = t.patrol
	var law: Node = city.police
	if patrol and law.reinforcements_left==0:return false
	if t.body_style<0:t.body_style=cars.model_for(at)
	var car: Car = cars.spawn(at+Vector3.UP*0.03,yaw,patrol,t.body_style,t.color)
	car.route = segment
	car.speed = t.speed
	if t.appearance.is_empty():
		t.appearance = cars.officer_style() if patrol else city.crowd.random_style()
	car.start_driver(t.appearance)
	if patrol:
		var crew_size: int = law.reserve_reinforcements(2) if law.stars>0 else 2
		if crew_size>=2:car.seat_partner(cars.officer_style())
	elif is_instance_valid(car.paint):
		if car.style==Car.Style.TAXI:t.color=car.paint_color
		car.paint_color=t.color
		car.paint.albedo_color = t.color
	car.set_meta("traveler",t)
	t.actor = car
	return true

func sleep_actor(actor: Node3D) -> void:
	if not actor.has_meta("traveler"):
		return
	var t: Traveler = actor.get_meta("traveler")
	t.actor = null
	t.deferred_steps = 0
	if not t.vehicle:
		ghosts[t] = true
	t.start_point = actor.position
	t.end_point = actor.position
	t.sample_time = age
	if actor is Car:
		lane_occupants[t.segment].erase(t)
		t.retired = actor.destroyed_for_traffic() or actor.driver_dead or actor.route < 0 or not is_instance_valid(actor.ai_driver)
		if not t.retired:
			t.segment = actor.route
			register_lane(t)
			var lane = city.vehicles.lanes[t.segment]
			t.distance = clampf((actor.position-lane.at(0)).dot(lane.direction),0,lane.length)
	else:
		t.retired = actor.dead or actor.node < 0
		if not t.retired:
			t.segment = actor.node
			t.next = actor.next_node
			t.previous = actor.from_node
			t.distance = actor.position.distance_to(city.crowd.nodes[t.segment]) if t.next >= 0 else 0.0
	if t.retired:
		ghosts.erase(t)

