extends RefCounted

const Walker = preload("res://pedestrian.gd")
const Car = preload("res://sedan.gd")

# Two open arcs centred on the bank doorway. Keep the centre lane clear.
const ENTRY_Z := 8.5
const ANGLES := [19.0, 51.0, 76.0, 15.0, 41.0, 74.0]
const CAR_COUNT := 12
const RADII := [13.0, 18.0]
const SHIFTS := [0.0, -0.5, 0.5, 6.0, 11.5, 17.0]
const WARNING_SECONDS := 5.0
const AIM_GROUPS := 6
var bank: Node3D
var engaged := false
var warning_left := -1.0
var deployment_age := 0.0
var cars: Array[Car] = []
var unloading: Array[Car] = []
var guards: Array[Walker] = []
var crew_points: Array[Vector3] = []
var dispatch_in := 0.0
var pose_index := 0
var aim_elapsed := PackedFloat32Array()
var regroup_time := 0.0

func _init(site: Node3D) -> void:
	bank = site
	aim_elapsed.resize(AIM_GROUPS)

func contains(at: Vector3) -> bool:
	var local := bank.to_local(at)
	return absf(local.x)<11.65 and absf(local.z)<8.7 and local.y>-1.0 and local.y<5.4

func near_perimeter(at: Vector3) -> bool:
	var local := bank.to_local(at)
	# Patrols on the street behind the bank should also get out and walk around.
	return Vector2(local.x,local.z).length_squared() < 19.0*19.0 or Vector2(local.x,local.z-17.0).length_squared() < 21.0*21.0

func approach(local: Vector3, id: int, suspect: Vector3) -> Vector3:
	var side := 1.0 if local.x>0 else -1.0
	var lane := float(id%3-1)*0.43
	if local.z < -8.4 and absf(local.x)<12.4:
		return bank.to_global(Vector3(side*13.4,0,-10.0))
	if absf(local.x)>11.4 and local.z<9.5:
		return bank.to_global(Vector3(side*13.4,0,10.8))
	# Follow the open aisle between arcs before turning into the central lane.
	if local.z>11.8 and absf(local.x)>1.65:
		var offset := Vector2(local.x,local.z-ENTRY_Z)
		var radius := offset.length()
		if radius>RADII[0]:
			var aisle := 22.0 if radius>RADII[1] else 15.5
			var angle := move_toward(atan2(offset.x,offset.y),0.0,0.32)
			return bank.to_global(Vector3(sin(angle)*aisle,0,ENTRY_Z+cos(angle)*aisle))
		return bank.to_global(Vector3(lane,0,11.0))
	if local.z>7.05:
		if absf(local.x)>1.55: return bank.to_global(Vector3(lane,0,10.8))
		return bank.to_global(Vector3(lane,0,6.0))
	# Turn past the benches and line up with the open vault door.
	if suspect.x>2.95 and suspect.z< -3.72 and local.z> -3.72:
		if local.z>0.6 and absf(local.x)<3.5: return bank.to_global(Vector3(2.2,0,-0.35))
		if absf(local.x-7.04)>1.1: return bank.to_global(Vector3(7.04+lane,0,-1.7))
		return bank.to_global(Vector3(7.04+lane,0,-4.4))
	return Vector3.INF

func update(law: Node3D, delta: float) -> void:
	deployment_age += delta
	# Stage the arrivals and the dismounts on different frames.
	dispatch_in -= delta
	if dispatch_in <= 0.0:
		dispatch_in = 0.075
		var arriving := cars.size() < CAR_COUNT
		if not unloading.is_empty():
			unload_crew(law)
			# A blocked exit must not stall the rest of the convoy.
			arriving = arriving and not unloading.is_empty()
		if arriving and law.bank_crew_available(2):
			if not dispatch_car(law):
				dispatch_in = 0.55
			else:
				dispatch_in = 0.24
	if guards.is_empty(): return
	regroup_time = maxf(0.0,regroup_time-delta)
	# Stagger visibility checks and idle poses. Use elapsed time for shot cooldowns.
	for group in AIM_GROUPS:
		aim_elapsed[group] += delta
	pose_index = (pose_index+1)%AIM_GROUPS
	var elapsed := aim_elapsed[pose_index]
	aim_elapsed[pose_index] = 0.0
	var player = law.player
	for i in guards.size():
		var unit := guards[i]
		if not is_instance_valid(unit) or not law.can_act(unit): continue
		if regroup_time>0.0 and unit.position.distance_squared_to(crew_points[i])>0.28:
			law.follow_suspect(unit, crew_points[i], delta)
			continue
		if not unit.is_on_floor(): unit.move_body(unit.position,delta,false)
		if i % AIM_GROUPS != pose_index: continue
		if engaged and player.health > 0 and not is_instance_valid(player.ragdoll) and player.recovery_age < 0 and law.command_fire(unit,player.global_position,elapsed,true):
			continue
		if is_instance_valid(unit.counter_item): unit.counter_item.muzzle.hide()
		unit.avatar.animate(0.0,false,false,false,false,0.0,elapsed)
		var heading: Vector3 = unit.global_position - player.global_position
		unit.rotation.y = rotate_toward(unit.rotation.y,atan2(heading.x,heading.z),elapsed*8.0)
		if unit.has_meta("swat"):
			if not is_instance_valid(unit.counter_item) or not unit.counter_item.visible: draw_rifle(unit)
			pose_rifle(unit)

func dispatch_car(law: Node3D) -> bool:
	var index := cars.size()
	var sign_x := -1.0 if index%2==0 else 1.0
	var angle := deg_to_rad(ANGLES[index >> 1])*sign_x
	var outward := Vector3(sin(angle),0,cos(angle))
	var radius: float = RADII[0 if index<6 else 1]
	var yaw := bank.rotation.y + angle + sign_x*PI*0.5
	var side := bank.global_basis*outward
	var frame := Basis(Vector3.UP,yaw)
	var space := bank.get_world_3d().direct_space_state
	for shift: float in SHIFTS:
		var at := bank.to_global(Vector3(0,0,ENTRY_Z)+outward*(radius+shift))
		if not law.traffic.open_space(at,yaw): continue
		var left := at + frame * Vector3(-1.34,0,Car.TRUCK_SEAT.z)
		var right := at + frame * Vector3(1.34,0,Car.TRUCK_SEAT.z)
		if not law.crowd.can_spawn_at(left,space) or not law.crowd.can_spawn_at(right,space):continue
		if not law.traffic.open_space(at+side*0.98,yaw) or not law.traffic.open_space(at-side*0.98,yaw):continue
		var car: Car = law.traffic.spawn(at,yaw,true,Car.Style.SWAT)
		car.set_meta("callout",true)
		car.set_meta("bank_cordon",true)
		car.pursuit = true
		car.patrol_hold = true
		law.traffic.seat_patrol_crew(car,law.reserve_reinforcements(2))
		var doors := car.create_tween().set_parallel()
		for door_side in [-1.0,1.0]:
			doors.tween_method(car.open_door.bind(door_side),0.0,0.83,0.22)
		cars.append(car)
		unloading.append(car)
		return true
	return false

func unload_crew(law: Node3D) -> void:
	var car: Car = unloading.pop_front()
	if not is_instance_valid(car) or car.exploded or car.stolen_by_player: return
	for guard: Walker in law.traffic.deploy_patrol(car):
		guards.append(guard)
		law.officers.append(guard)
		var side := signf(car.to_local(guard.global_position).x)
		crew_points.append(car.to_global(Vector3(side*1.60,0,side*1.10)))
		var away: Vector3 = guard.global_position-law.player.global_position
		guard.rotation.y = atan2(away.x,away.z)
	if car.patrol_occupied():
		unloading.append(car)
	else:
		car.patrol_hold = false

static func draw_rifle(unit: Walker) -> void:
	unit.arms = Walker.Arms.PISTOL
	unit.draw_counter_item()
	unit.counter_item.set_item(false,false,true)
	unit.counter_item.rifle.position = Vector3(-0.006,0.069,-0.02)
	var flash := unit.counter_item.muzzle
	if flash.get_parent() != unit.counter_item.rifle:
		flash.reparent(unit.counter_item.rifle,false)
		flash.position = Vector3(0,0,-0.61)

static func pose_rifle(unit: Walker) -> void:
	var figure := unit.avatar
	var item := unit.counter_item
	var shoulder: Vector3 = figure.skeleton.get_bone_global_pose(figure.bones.spine)*Vector3(0,0.291,0.003)
	var basis := Basis.from_euler(Vector3(-0.06,0.075,0))
	figure.place_arm(1,shoulder+Vector3(0.124,-0.096,-0.243),basis*Basis(Vector3.RIGHT,PI*0.5))
	var right: Transform3D = figure.skeleton.get_bone_global_pose(figure.bones.hand_r)*item.transform
	var support: Vector3 = right*item.rifle.transform*item.support_point()
	var hand := basis*Basis(Vector3.UP,-0.69)*Basis(Vector3.RIGHT,1.90)
	figure.place_arm(-1,support-hand*Vector3(0,-0.053,0),hand)
