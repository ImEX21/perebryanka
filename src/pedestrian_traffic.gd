extends Node3D

signal actor_left(agent: Walker)

const POLICE_BODY_LIFETIME := 10.0
signal dialogue(phrase: String, duration: float)

const Walker = preload("res://pedestrian.gd")
const Traffic = preload("res://traffic_lights.gd")
const Batches = preload("res://street_details.gd")
const Colliders = preload("res://detail_colliders.gd")
const LIMIT := 18
const AREA := 70.0
const SECTOR_SIZE := 32.0
const HEARING_RANGE := 17.0
const CONVERSATION_RANGE := 13.0
const REPEAT_RADIUS := 36.0
const SKINS := ["#dcab94", "#c19378", "#a4755f", "#845844", "#5b3d31", "#e8bca7"]
const HAIRS := ["#2f2724", "#664734", "#96744f", "#3b3030", "#282625"]
const COATS := ["#435c60", "#82565a", "#736d58", "#526342", "#8a674c", "#3e4d6a", "#453943"]
const SHIRTS := ["#d3cbd5", "#be9c82", "#c7c8b4", "#566167", "#926d67"]
const TROUSERS := ["#253549", "#3b3d47", "#514b3f", "#3a4b55", "#2e312c"]
const TRIMS := ["#3c403c", "#59484a", "#354b55", "#785a40"]

var lights: Traffic
var nodes := PackedVector3Array()
var links: Dictionary = {}
var sectors: Dictionary = {}
var doors: Dictionary = {}
var crossing_nodes: Dictionary = {}
var agents: Array[Walker] = []
var rng := RandomNumberGenerator.new()
var background: Node
var think_timer := 0.0
var talk_gap := 0.0
var heard_lines: Dictionary = {}
var scene_player: CharacterBody3D
var nearby_walkers := {}
var crossing_walkers: Array[Walker] = []
var next_grid := 0.0
var voices_paused := false
const CROWD_CELL := 3.2

func cell_of(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x/CROWD_CELL),floori(point.z/CROWD_CELL))

func rebuild_grid() -> void:
	nearby_walkers.clear()
	crossing_walkers.clear()
	for person in agents:
		if not is_instance_valid(person) or person.dead or person.on_shift or person.detained or is_instance_valid(person.ragdoll): continue
		var cell := cell_of(person.position)
		if not nearby_walkers.has(cell): nearby_walkers[cell] = []
		nearby_walkers[cell].append(person)
		if person.crossing: crossing_walkers.append(person)

# Predict closest approach on the next stride. Opposing walkers both keep right.
func share_path(agent: Walker, target: Vector3, delta: float) -> Vector3:
	var gap := target-agent.position
	gap.y=0
	if gap.length_squared()<0.45: return target
	agent.avoid_in-=delta
	if agent.avoid_in<=0:
		agent.avoid_in=0.135+float(agent.get_instance_id()%5)*0.013
		var cell := cell_of(agent.position)
		var heading := gap.normalized()
		var lateral := heading.cross(Vector3.UP)
		var desired := heading*agent.speed
		var steer := 0.0
		for x in range(cell.x-1,cell.x+2):
			for z in range(cell.y-1,cell.y+2):
				var list = nearby_walkers.get(Vector2i(x,z))
				if list == null: continue
				# This spatial cache can outlive a pedestrian until the next rebuild.
				for candidate in list:
					if candidate == agent or not is_instance_valid(candidate): continue
					var other: Walker = candidate
					var diff := other.position-agent.position
					if absf(diff.y)>1.1 or diff.length_squared()>8.0 or diff.dot(heading)<0.0: continue
					diff.y=0
					var relative := desired-other.velocity
					relative.y=0
					var t := clampf(diff.dot(relative)/maxf(0.01,relative.length_squared()),0.0,0.87)
					var clash := diff-relative*t
					if clash.length_squared()>0.68:continue
					var offset := clash.dot(lateral)
					var amount := (0.86-absf(offset))*(1.0-0.44*t)
					if absf(steer)<amount: steer=-amount if offset>0.17 else amount
		agent.avoidance=lateral*steer
		if absf(steer)>0.02 and not walk_segment_clear(agent,agent.position,agent.position+heading*0.52+agent.avoidance):
			agent.avoidance=Vector3.ZERO
	if agent.avoidance.is_zero_approx(): return target
	return agent.position+gap.limit_length(1.05)+agent.avoidance

func build(network: Dictionary, spacing: float, signal_controller: Traffic, details: Batches, colliders: Colliders) -> void:
	lights = signal_controller
	rng.randomize()
	for raw in network.get("nodes", []):
		nodes.append(Vector3(raw[0] * spacing, 0, raw[1] * spacing))
	for edge in network.get("edges", []):
		var a := int(edge[0])
		var b := int(edge[1])
		var axis := int(edge[2])
		if not links.has(a):
			links[a] = []
		if not links.has(b):
			links[b] = []
		links[a].append(Vector2i(b, axis))
		links[b].append(Vector2i(a, axis))
		if axis >= 0:
			crossing_nodes[a] = true
			crossing_nodes[b] = true
	for entry in network.get("doors", []):
		build_vestibule(entry, spacing, details, colliders)
	for key in links:
		if doors.has(key) or crossing_nodes.has(key):
			continue
		var sector := sector_of(nodes[key])
		if not sectors.has(sector):
			sectors[sector] = []
		sectors[sector].append(key)
	lights.add_crossing_signals(network.get("crossings", []), nodes, details, colliders)

func sector_of(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / SECTOR_SIZE), floori(point.z / SECTOR_SIZE))

func build_vestibule(entry: Array, spacing: float, details: Batches, colliders: Colliders) -> void:
	var point := Vector3(entry[0][0] * spacing, 0, entry[0][1] * spacing)
	var angle: float = entry[1]
	var basis := Basis(Vector3.UP, angle)
	var roof := Vector3(0, 2.44, 1.37)
	var roof_size := Vector3(2.64, 0.17, 2.62)
	details.part(point, roof, roof_size, angle, "#69675e")
	colliders.add_box(point + basis * roof, roof_size, basis)
	for side in [-1, 1]:
		var wall := Vector3(side * 1.17, 1.14, 1.41)
		var size := Vector3(0.14, 2.28, 2.27)
		details.part(point, wall, size, angle, "#77756d")
		colliders.add_box(point + basis * wall, size, basis)
	var front := Vector3(0.61, 1.19, 2.47)
	var front_size := Vector3(1.19, 2.38, 0.15)
	details.part(point, front, front_size, angle, "#737b70")
	colliders.add_box(point + basis * front, front_size, basis)
	var lintel := Vector3(-0.50, 2.18, 2.50)
	var lintel_size := Vector3(1.12, 0.29, 0.17)
	details.part(point, lintel, lintel_size, angle, "#4a5a53")
	colliders.add_box(point + basis * lintel, lintel_size, basis)
	details.world_label(point + basis * Vector3(-0.50, 2.18, 2.60), angle, "ПОДЪЕЗД", 0.0038, 29)
	details.part(point, Vector3(0, 0.000, 1.40), Vector3(2.22, 0.028, 2.34), angle, "#8d8574")
	doors[int(entry[2])] = PackedVector3Array([
		point + basis * Vector3(-0.49, 0, 3.25),
		point + basis * Vector3(-0.49, 0, 2.67),
		point + basis * Vector3(-0.49, 0, 2.17),
		point + basis * Vector3(-0.49, 0, 1.34),
		point + basis * Vector3(0.54, 0, 1.28),
		point + basis * Vector3(0.54, 0, 0.70)
	])

func _physics_process(delta: float) -> void:
	if scene_player == null:
		return
	var playing: bool = scene_player.active
	if voices_paused == playing:
		voices_paused=not playing
		for agent in agents:
			agent.speaker.stream_paused = voices_paused
	if not playing: return
	next_grid-=delta
	if next_grid<=0:
		rebuild_grid()
		next_grid=0.12
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	talk_gap = maxf(0.0, talk_gap - delta)
	for index in range(agents.size()-1,-1,-1):
		var agent := agents[index]
		if agent.dead and agent.is_police:
			var age: float = agent.get_meta("police_body_age",0.0)+delta
			agent.set_meta("police_body_age",age)
			if age>=POLICE_BODY_LIFETIME:
				if agent.has_meta("patrol_record"):
					var record: Dictionary = agent.get_meta("patrol_record")
					record.died = true
				if is_instance_valid(background):background.sleep_actor(agent)
				actor_left.emit(agent)
				agents.remove_at(index)
				agent.queue_free()
				continue
		# Clerks only need occasional idle poses. Never throttle movement,
		# injury, recovery, calls or NPCs whose pose is driven by another system.
		if agent.on_shift and not agent.calling and agent.recovery_age < 0.0 and not is_instance_valid(agent.ragdoll):
			if agent.has_meta("mall_phase") or agent.has_meta("gym_role") or agent.has_meta("bank_visitor"):
				continue
			var distance_sq := agent.global_position.distance_squared_to(camera.global_position)
			var period := 12 if distance_sq > 45.0*45.0 else (4 if distance_sq > 9.0*9.0 else 1)
			agent.idle_pose_elapsed += delta
			if (Engine.get_physics_frames()+index)%period != 0:
				continue
			tick_agent(agent, agent.idle_pose_elapsed)
		elif agent.has_meta("traveler") and not agent.is_police and not agent.dead and not agent.calling \
				and agent.reaction == Walker.Reaction.NONE and agent.fear <= 0.0 and not agent.crossing \
				and agent.route.is_empty() and not agent.done and agent.is_on_floor() and not agent.is_on_wall() \
				and not is_instance_valid(agent.ragdoll) and agent.recovery_age < 0.0 and not agent.get_meta("water_swimming",false):
			var dist_sq := agent.global_position.distance_squared_to(scene_player.global_position)
			var period := 3 if dist_sq > 62*62 else (2 if dist_sq > 34*34 else 1)
			agent.distant_elapsed += delta
			if (Engine.get_physics_frames()+agent.get_instance_id())%period != 0 and agent.distant_elapsed < delta*period:
				continue
			var elapsed := minf(agent.distant_elapsed, delta*3.0)
			agent.distant_elapsed = 0.0
			agent.step_scale = elapsed / delta
			tick_agent(agent,elapsed)
			agent.step_scale = 1.0
		else:
			agent.distant_elapsed = 0.0
			tick_agent(agent,delta)
		agent.idle_pose_elapsed = 0.0
	think_timer -= delta
	if think_timer > 0.0:
		return
	think_timer = 0.30
	var space := get_world_3d().direct_space_state
	for index in range(agents.size() - 1, -1, -1):
		var agent := agents[index]
		if agent.dead and agent.is_police:continue
		var distance := agent.position.distance_to(scene_player.position)
		if agent.is_police and get_parent().police.stars > 0:
			# Preserve officers walking to the street entrance and those returning through it.
			if agent.has_meta("pursuit_room"): continue
			var room: Node3D = get_parent().services.current_room
			if is_instance_valid(room): distance = agent.position.distance_to(room.exterior)
		var safe_to_remove := agent.recovery_age < 0.0 and (not is_instance_valid(agent.ragdoll) or agent.ragdoll.elapsed >= 30.0)
		var full_range: float = background.city.graphics.traffic_range()*0.68 if is_instance_valid(background) else AREA
		# Only actors already eligible for removal need a visibility query.
		var simplify:bool=distance>full_range+35.0 and agent.has_meta("traveler") and not agent.dead and agent.fear<=0 and agent.reaction==Walker.Reaction.NONE
		var evacuating:=agent.has_meta("tram_evac_until") and Time.get_ticks_msec()<int(agent.get_meta("tram_evac_until"))
		if not evacuating and not agent.has_meta("medical_reserved") and not agent.on_shift and not agent.detained and not agent.calling and (not agent.is_police or distance > 175.0) and safe_to_remove and (agent.done or distance > full_range+18.0) and (simplify or hidden(camera, agent.position, space, agent)):
			if is_instance_valid(background):
				background.sleep_actor(agent)
			actor_left.emit(agent)
			agents.remove_at(index)
			agent.queue_free()
	if not is_instance_valid(background) and agents.size() < LIMIT and scene_player.position.y < 13.0:
		try_spawn(camera, space)

func tick_agent(agent: Walker, delta: float) -> void:
	if agent.has_meta("medical_loading"):
		return
	if is_instance_valid(agent.ragdoll):
		agent.update_ragdoll(delta)
		return
	if agent.recovery_age >= 0.0:
		agent.update_recovery(delta)
		return
	if agent.calling:
		agent.pose_phone(delta)
		return
	if agent.on_shift:
		if agent.has_meta("salon_customer") or agent.has_meta("bank_seated"):
			agent.avatar.seated_pose()
			return
		agent.avatar.animate(0.0, false, false, false, false, 0.0, delta)
		if agent.has_meta("cell_idle"):
			var glance := sin(Time.get_ticks_msec()*0.0014+float(agent.get_instance_id()%17))
			agent.avatar.action_joint("neck",Vector3(0.09,glance*0.32,0.04),0.9)
			agent.avatar.action_joint("spine",Vector3(-0.09,glance*0.08,0.03),0.75)
			agent.avatar.action_joint("forearm_l",Vector3(0.36,0.12,-0.08),0.7)
			return
		if agent.has_meta("bank_clerk"):
			var time := Time.get_ticks_msec()*0.001+float(agent.get_meta("bank_clerk"))*2.7
			var posing = agent.avatar
			posing.action_joint("neck",Vector3(-0.13+0.12*sin(time),0.24*cos(time),0),1.0)
			for side in [-1,1]:
				var tap := sin(time*9.1+side)
				posing.place_arm(side,Vector3(side*0.136,1.115+0.01*tap,-0.414),Basis(Vector3.RIGHT,1.52))
			return
		if agent.has_meta("desk_work"):
			var beat := sin(Time.get_ticks_msec()*0.006)
			agent.avatar.action_joint("spine",Vector3(0.12,0.12*beat,0.0),0.9)
			agent.avatar.action_joint("upper_arm_r",Vector3(0.83,0.12,0.04),0.86)
			agent.avatar.action_joint("forearm_r",Vector3(0.67+beat*0.10,0.0,0.02),0.93)
		if agent.has_meta("alarm_until") and Time.get_ticks_msec() < int(agent.get_meta("alarm_until")):
			agent.avatar.action_joint("upper_arm_r", Vector3(0.90, 0.0, -0.35), 1.0)
			agent.avatar.action_joint("forearm_r", Vector3(1.05, 0.0, 0.10), 1.0)
		elif agent.has_meta("hands_up"):
			for side in ["l", "r"]:
				agent.avatar.action_joint("upper_arm_" + side, Vector3(1.98, 0.0, 0.42 if side == "l" else -0.42), 1.0)
				agent.avatar.action_joint("forearm_" + side, Vector3(0.9, 0, 0), 1.0)
		return
	if (agent.is_police and not agent.has_meta("foot_patrol")) or agent.detained:
		return
	agent.update_panic_sound(delta)
	agent.blocked_for = maxf(0.0, agent.blocked_for - delta)
	agent.entrance_retry = maxf(0.0, agent.entrance_retry - delta)
	if agent.fear > 0.0:
		agent.fear = maxf(0.0, agent.fear - delta)
		if agent.fear <= 0.0:
			agent.speed = agent.normal_speed
	if agent.update_confrontation(delta, self):
		return
	var target := agent.position
	var moving := false
	if not agent.done:
		if not agent.route.is_empty():
			target = agent.route[0]
			if flat_distance(agent.position, target) < 0.095:
				if not agent.leaving_entrance:
					agent.entrance_steps.append(target)
				agent.route.remove_at(0)
				if agent.route.is_empty():
					if agent.leaving_entrance:
						agent.leaving_entrance = false
						agent.next_node = agent.node
					else:
						agent.arrived_inside = true
						agent.done = true
				else:
					target = agent.route[0]
			moving = not agent.done
		else:
			if agent.next_node < 0:
				pick_next(agent)
			if agent.next_node >= 0:
				target = nodes[agent.next_node]
				if flat_distance(agent.position, target) < 0.095:
					agent.from_node = agent.node
					agent.node = agent.next_node
					agent.next_node = -1
					agent.crossing = false
					agent.walking_detour.clear()
				elif agent.crossing or agent.next_axis < 0:
					moving = true
				elif lights.pedestrian_green(agent.next_axis, flat_distance(agent.position, target) / agent.speed):
					agent.crossing = true
					moving = true
	if not moving and agent.fear > 0.0 and agent.route.is_empty() and links.get(agent.node, []).is_empty():
		var away := agent.position - agent.threat
		away.y = 0.0
		if away.length_squared() > 0.05:
			target = agent.position + away.normalized() * 4.3
			moving = true
	if moving and not agent.crossing and agent.route.is_empty():
		target = walking_target(agent, target, delta)
	# Threatened pedestrians and police always update their pose at full rate.
	var pose_period := 1
	if not agent.is_police and agent.fear <= 0.0 and agent.reaction == Walker.Reaction.NONE:
		var distance_sq := agent.global_position.distance_squared_to(scene_player.global_position)
		pose_period = 6 if distance_sq>68*68 else (3 if distance_sq>36*36 else (2 if distance_sq>20*20 else 1))
		if distance_sq>15*15 and get_viewport().get_camera_3d().is_position_behind(agent.position):
			pose_period=8
	if moving and agent.route.is_empty() and agent.walking_detour.is_empty():
		target=share_path(agent,target,delta)
	agent.move_body(target, delta, moving, pose_period)
	if agent.stuck > 2.2:
		recover_blocked_walk(agent)
	if not agent.done and agent.fear <= 0.0:
		agent.talk_in -= delta
		if agent.talk_in <= 0.0 and talk_gap <= 0.0 and can_hear(agent, CONVERSATION_RANGE):
			talk_nearby(agent)

func talk_nearby(agent: Walker) -> void:
	var here := scene_player.global_position
	var start := rng.randi_range(0, Walker.PHRASES.size() - 1)
	for offset in Walker.PHRASES.size():
		var index := (start + offset) % Walker.PHRASES.size()
		if not heard_near(Walker.PHRASES[index], here) and agent.say(index):
			agent.talk_in = rng.randf_range(14.0, 29.0)
			talk_gap = rng.randf_range(4.8, 7.8)
			return
	agent.talk_in = 3.5

func in_hearing_range(agent: Walker, distance: float = HEARING_RANGE) -> bool:
	return is_instance_valid(scene_player) and scene_player.global_position.distance_squared_to(agent.global_position) < distance * distance

func can_hear(agent: Walker, distance: float = HEARING_RANGE) -> bool:
	if not in_hearing_range(agent, distance):
		return false
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(scene_player.global_position + Vector3.UP * 1.42,
		agent.speaker.global_position, 1, [scene_player.get_rid(), agent.get_rid()])
	return space.intersect_ray(query).is_empty()

func remember_line(phrase: String, agent: Walker) -> bool:
	if not in_hearing_range(agent):
		return true
	var here: Vector3 = scene_player.global_position
	if heard_near(phrase, here):
		return false
	var places: PackedVector3Array = heard_lines.get(phrase, PackedVector3Array())
	places.append(here)
	heard_lines[phrase] = places
	return true

func heard_near(phrase: String, here: Vector3) -> bool:
	for place: Vector3 in heard_lines.get(phrase, []):
		if here.distance_squared_to(place) < REPEAT_RADIUS * REPEAT_RADIUS:
			return true
	return false

func recover_blocked_walk(agent: Walker) -> void:
	agent.stuck = 0.0
	agent.walking_detour.clear()
	if agent.crossing:
		return
	if not agent.route.is_empty():
		if not agent.leaving_entrance:
			agent.entrance_steps.reverse()
			agent.route = agent.entrance_steps
			agent.entrance_steps = PackedVector3Array()
			agent.leaving_entrance = not agent.route.is_empty()
			agent.entrance_retry = 22.0
			agent.next_node = agent.node
		return
	if agent.next_node >= 0 and agent.next_node != agent.node:
		agent.blocked_from = agent.node
		agent.blocked_to = agent.next_node
		agent.blocked_for = 15.0
		agent.next_node = agent.node
		agent.next_axis = -1

func walking_target(agent: Walker, destination: Vector3, delta: float) -> Vector3:
	if not agent.walking_detour.is_empty() and agent.detour_goal.distance_squared_to(destination)>3.5*3.5:
		agent.walking_detour.clear()
		agent.walk_probe_cooldown=0
	agent.walk_probe_cooldown = maxf(0.0, agent.walk_probe_cooldown - delta)
	if not agent.walking_detour.is_empty():
		if flat_distance(agent.position, agent.walking_detour[0]) < 0.13:
			agent.walking_detour.remove_at(0)
		if not agent.walking_detour.is_empty() and agent.stuck < 0.80:
			return agent.walking_detour[0]
		agent.walking_detour.clear()
	if agent.walk_probe_cooldown > 0.0:
		return destination
	agent.walk_probe_cooldown = 0.24 if agent.is_police else (0.46 if agent.stuck<0.18 else 0.33)
	var run := destination - agent.position
	run.y = 0.0
	var distance := run.length()
	if distance < 0.14:
		return destination
	var direction := run.normalized()
	var start := agent.position
	if walk_segment_clear(agent, start, start + direction * minf(distance, 3.7)):
		return destination
	var right := direction.cross(Vector3.UP)
	for side: float in [-0.95, 0.95, -1.65, 1.65, -2.40, 2.40, -3.40, 3.40]:
		var around := start + right * side + direction * (0.40 if agent.stuck < 0.18 else -0.20)
		if not walk_segment_clear(agent, start, around):
			continue
		for advance: float in [3.3, 5.2, 7.4]:
			var joined := start + direction * minf(distance, advance)
			var past := joined + right * side
			if not walk_segment_clear(agent, around, past):
				break
			if walk_segment_clear(agent, past, joined):
				agent.detour_goal=destination
				agent.walking_detour = PackedVector3Array([around, past, joined])
				agent.stuck = 0.0
				return around
			if advance >= distance:
				break
	return destination

func walk_segment_clear(agent: Walker, from: Vector3, to: Vector3) -> bool:
	if agent.walk_query==null:
		agent.walk_query=PhysicsShapeQueryParameters3D.new()
		agent.walk_query.shape=agent.collider.shape
		agent.walk_query.exclude=[agent.get_rid()]
	var query := agent.walk_query
	query.transform.origin = from + agent.collider.position + Vector3.UP * 0.155
	query.motion = Vector3(to.x - from.x, 0, to.z - from.z)
	# Moving pedestrians are handled by local steering; detour only around solid obstacles.
	query.collision_mask = agent.collision_mask & (1 | 4 | 8 | 16 | Colliders.WALK_ONLY_LAYER)
	return get_world_3d().direct_space_state.cast_motion(query)[0] > 0.985

func pick_next(agent: Walker) -> void:
	if agent.fear <= 0.0 and agent.entrance_retry <= 0.0 and doors.has(agent.node) and agent.stride_time >= 3.0:
		agent.entrance_steps.clear()
		agent.route = doors[agent.node].duplicate()
		return
	var choices: Array = links.get(agent.node, [])
	var valid: Array[Vector2i] = []
	var backtrack: Array[Vector2i] = []
	for edge: Vector2i in choices:
		if agent.blocked_for > 0.0 and agent.node == agent.blocked_from and edge.x == agent.blocked_to:
			continue
		if edge.x == agent.from_node:
			backtrack.append(edge)
		else:
			valid.append(edge)
	var pool := valid if not valid.is_empty() else backtrack
	if pool.is_empty():
		agent.done = choices.is_empty()
		return
	var chosen: Vector2i = pool[rng.randi_range(0, pool.size() - 1)]
	if agent.fear > 0.0:
		for edge: Vector2i in valid + backtrack:
			if flat_distance(nodes[edge.x], agent.threat) > flat_distance(nodes[chosen.x], agent.threat):
				chosen = edge
		agent.next_node = chosen.x
		agent.next_axis = chosen.y
		return
	for edge: Vector2i in pool:
		if edge.y >= 0 and rng.randf() < 0.53:
			chosen = edge
			break
		if doors.has(edge.x) and rng.randf() < 0.64:
			chosen = edge
			break
	agent.next_node = chosen.x
	agent.next_axis = chosen.y

func flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func try_spawn(camera: Camera3D, space: PhysicsDirectSpaceState3D) -> void:
	var location: Vector3 = scene_player.position
	var key := sector_of(location)
	var candidates: Array = []
	for x in range(-2, 3):
		for z in range(-2, 3):
			var group: Array = sectors.get(key + Vector2i(x, z), [])
			if not group.is_empty():
				candidates.append(group)
	if candidates.is_empty():
		return
	var nearest_crossing: int = -1
	if agents.size() < 5 and rng.randf() < 0.55:
		var nearest := AREA
		for crossing_node in crossing_nodes:
			var distance := nodes[crossing_node].distance_to(location)
			if distance > 14.0 and distance < nearest:
				nearest = distance
				nearest_crossing = crossing_node
	for attempt in 24:
		var group: Array = candidates[rng.randi_range(0, candidates.size() - 1)]
		var id: int = group[rng.randi_range(0, group.size() - 1)]
		if attempt == 0 and nearest_crossing >= 0:
			for link: Vector2i in links[nearest_crossing]:
				if link.y < 0:
					id = link.x
					break
		var point := nodes[id]
		var distance := point.distance_to(location)
		if distance < 12.0 or distance > AREA or not hidden(camera, point, space):
			continue
		var free := true
		for agent in agents:
			if flat_distance(agent.position, point) < 3.1:
				free = false
				break
		if free and can_spawn_at(point, space):
			spawn_agent(id, point)
			return

func can_spawn_at(point: Vector3, space: PhysicsDirectSpaceState3D) -> bool:
	var body := CapsuleShape3D.new()
	body.height = 1.68
	body.radius = 0.21
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.transform.origin = point + Vector3.UP * 0.90
	query.collision_mask = 3
	return space.intersect_shape(query, 1).is_empty()

func hidden(camera: Camera3D, point: Vector3, space: PhysicsDirectSpaceState3D, agent: Walker = null) -> bool:
	var eye := camera.global_position
	var right := camera.global_basis.x * 0.55
	var distance := eye.distance_to(point)
	# Very close pedestrians still count as visible near a side of the frame.
	if distance < 3.4:
		return false
	for height in [0.02, 0.90, 1.83, 2.14]:
		for side in [-1.0, 0.0, 1.0]:
			var test: Vector3 = point + Vector3.UP * height + right * side
			if not camera.is_position_in_frustum(test):
				continue
			# Visible walkers are retained unless a solid building hides the whole body.
			if agent == null or not agent.arrived_inside:
				return false
			var query := PhysicsRayQueryParameters3D.create(eye, test, 1, [scene_player.get_rid()])
			if space.intersect_ray(query).is_empty():
				return false
	return true

func trace_people(from: Vector3, to: Vector3) -> Dictionary:
	var result: Dictionary = {}
	var distance := from.distance_squared_to(to)
	for agent in agents:
		var center := agent.global_position + Vector3.UP * 0.77
		if center.distance_squared_to(Geometry3D.get_closest_point_to_segment(center, from, to)) > 3.1:
			continue
		var hit := agent.avatar.trace_body(from, to)
		if hit.is_empty():
			continue
		var gap := from.distance_squared_to(hit.position)
		if gap < distance:
			distance = gap
			result = hit
			result.collider = agent
	return result

func spawn_agent(id: int, point: Vector3, appearance := {}) -> Walker:
	var agent := Walker.new()
	if id>=0:
		var law: Node = get_parent().police
		if appearance.get("officer",false) or rng.randf()<0.08:
			if law.reinforcement_pause>0.0 or (law.stars>0 and law.reserve_reinforcements(1)==0):
				appearance = random_style()
			else:
				if not appearance.get("officer",false):appearance = get_parent().vehicles.officer_style()
				agent.set_meta("foot_patrol",true)
	agent.node = id
	agent.style = random_style() if appearance.is_empty() else appearance
	if is_instance_valid(scene_player):
		agent.impact_effects = scene_player.impact_effects
	agent.gets_up_after_hit = rng.randf() < 0.38
	var response := rng.randf()
	agent.threat_response = Walker.Response.RUN if response < 0.60 else (Walker.Response.SURRENDER if response < 0.89 else Walker.Response.FIGHT)
	if agent.threat_response == Walker.Response.FIGHT:
		var item := rng.randf()
		agent.arms = Walker.Arms.PISTOL if item < 0.045 else (Walker.Arms.KNIFE if item < 0.26 else Walker.Arms.FISTS)
	agent.speed = rng.randf_range(1.25, 1.70)
	agent.talk_in = rng.randf_range(6.0, 24.0)
	agent.position = point + Vector3.UP * 0.03
	add_child(agent)
	agent.allow_line = remember_line.bind(agent)
	agent.spoke.connect(func(phrase: String, duration: float):
		if can_hear(agent):
			dialogue.emit(phrase, duration))
	agent.injured.connect(func(source: Vector3): panic_near(agent, source))
	agent.rotation.y = rng.randf_range(-PI, PI)
	agents.append(agent)
	return agent

func panic_near(victim: Walker, source: Vector3) -> void:
	var incident := victim.global_position
	var space := get_world_3d().direct_space_state
	var excluded: Array[RID] = []
	if is_instance_valid(scene_player):
		excluded.append(scene_player.get_rid())
	for neighbor in agents:
		if neighbor == victim or absf(neighbor.global_position.y - incident.y) > 2.3:
			continue
		var meters := neighbor.global_position.distance_to(incident)
		if meters > 20.0:
			continue
		if meters > 7.0:
			var sight := PhysicsRayQueryParameters3D.create(neighbor.global_position + Vector3.UP * 1.40,
				incident + Vector3.UP * 1.20, 1, excluded)
			if not space.intersect_ray(sight).is_empty():
				continue
		neighbor.panic_from(source, rng.randf_range(0.06, 0.43))

func random_style() -> Dictionary:
	var skin: String = sample(SKINS)
	return {
		"skin": skin, "skin_shade": "#" + Color(skin).darkened(0.24).to_html(false),
		"hair": sample(HAIRS), "haircut": rng.randi_range(0, 2),
		"outfit": rng.randi_range(0, 2), "accessory": rng.randi_range(0, 3),
		"jacket": sample(COATS), "shirt": sample(SHIRTS), "trousers": sample(TROUSERS),
		"trim": sample(TRIMS), "height": rng.randf_range(0.90, 1.095),
		"width": rng.randf_range(0.89, 1.15), "voice_pitch": rng.randf_range(0.985, 1.015)
	}

func sample(options: Array) -> String:
	return options[rng.randi_range(0, options.size() - 1)]
