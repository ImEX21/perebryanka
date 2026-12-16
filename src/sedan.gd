extends CharacterBody3D

signal windshield_crash(launch: Vector3, contact: Vector3)
signal driver_jolt(launch: Vector3)
signal npc_ejected(character: Node3D, start: Vector3, heading: float, launch: Vector3)
signal partner_ejected(character: Node3D, start: Vector3, heading: float, launch: Vector3)
signal driver_crime(victim: Node3D, fatal: bool)

const BikeCrash = preload("res://bike_crash.gd")
const Breakables = preload("res://breakable_props.gd")
const Person = preload("res://teen_character.gd")
const CarAudio = preload("res://car_audio.gd")
const CrumplePanel = preload("res://crumple_panel.gd")
const WreckFX = preload("res://car_wreck_fx.gd")
const ImpactEffects = preload("res://impact_effects.gd")
enum Style { SEDAN, ESTATE, TAXI, SPORT, ROADSTER, SCRAMBLER, SWAT, AMBULANCE }
var style := Style.SEDAN
var bike: bool:
	get: return style in [Style.ROADSTER,Style.SCRAMBLER]
var estate: bool:
	get: return style==Style.ESTATE
const Truck = preload("res://service_truck.gd")
const TRUCK_SEAT := Vector3(-0.43,0.40,-0.65)
var truck: bool:
	get: return style == Style.SWAT or style == Style.AMBULANCE

func seat_point() -> Vector3:
	if truck: return TRUCK_SEAT
	return Vector3(0,0.27,0.11) if bike else SEAT

const LENGTH := 4.26
const SEAT := Vector3(-0.39, 0.09, 0.17)
const MAX_SPEED := 33.5
const SPORT_SPEED := 160.0 / 3.6
const BOOST_SPEED := 200.0 / 3.6
const BOOST_DURATION := 5.0
const BOOST_COOLDOWN := 15.0
const WHEELIE_RISK_SPEED := 65.0 / 3.6
var turbo_left := 0.0
var cooldown_left := 0.0
var wheelie := 0.0
var wheelie_time := 0.0
var wobble := 0.0
var balance_limit := 0.0
const VEHICLE_LAYER := 8
var door_z: float:
	get: return TRUCK_SEAT.z if truck else SEAT.z
const DRIVER_FALL_TIME := 0.69
const CAR_DETAIL_DISTANCE := 32.0

class DriverPose:
	var position: Vector3
	var heading: float
	var hips: Vector3
	var joints: Array[Quaternion] = []

static var unit_box := BoxMesh.new()

var paint_color := Color("#395857")
var breakables: Breakables
var impact_effects: ImpactEffects
var speed := 0.0
var steering := 0.0
var door: Node3D
var other_door: Node3D
var wheel_knuckles: Array[Node3D] = []
var wheel_hubs: Array[Node3D] = []
var tires: Array[Dictionary] = []
var flat_count := 0
var tire_pull := 0.0
var steering_wheel: Node3D
var rear_lights: StandardMaterial3D
var indicators: Array[StandardMaterial3D] = []
var ai_driver: Person
var ai_partner: Person
var partner_health := 100
var police := false
var pursuit := false
var patrol_hold := false
var patrol_destination := Vector3.INF
var patrol_lights: Array[StandardMaterial3D] = []
var patrol_sound: AudioStreamPlayer3D
static var siren_clip: AudioStreamWAV
var reserved_by: Node3D
var driver: Node3D
var road_probe: PhysicsRayQueryParameters3D
var route := -1
var next_route := -1
var stopped_for := -1.0
var passed_stop := -1
var stranded := false
var vertical_speed := 0.0
var blast_airborne := false
var bike_body: BikeCrash
var bike_tumbling: bool:
	get: return is_instance_valid(bike_body)
var bike_fallen := false
var fallen_pose := Transform3D.IDENTITY
var hull: CollisionShape3D
var riding_shape: BoxShape3D
var blast_motion := Vector3.ZERO
var suspension_poll := 0.0
var ride_y:=0.0
var ride_velocity:=0.0
var ride_target:=0.0
var load_transfer:=0.0
var ground_probe:=PhysicsRayQueryParameters3D.new()
var suspension_body:Node3D
var suspension_target := Vector2.ZERO
var suspension_tilt := Vector2.ZERO
var suspension_rate := Vector2.ZERO
var damage := 0.0
var front_damage := 0.0
var rear_damage := 0.0
var side_damage: Dictionary = {}
var side_panels: Dictionary = {}
var door_handles: Dictionary = {}
var windows: Dictionary = {}
var driver_window_open := false
var armored_driver_pane: MeshInstance3D
var broken_windows: Dictionary = {}
var trunk: CrumplePanel
var trunk_hinge: Node3D
var wreck_fx: WreckFX
var smoke_stage := 0
var explosion_in := -1.0
var exploded := false
var after_blast := 0.0
var driver_dead := false
var police_driver_body_age := 0.0
var police_partner_body_age := 0.0
const POLICE_BODY_LIFETIME := 10.0
var driver_health := 100
var driver_fall_age := -1.0
var driver_fall_from: DriverPose
var driver_fall_to: DriverPose
var stolen_by_player := false
var pursuit_stuck := 0.0
var clear_road_until := 0.0
var clear_heading := Vector3.ZERO
var blocked_chase_time := 0.0
var pursuit_recent: Array[int] = []
var locked := false
var escape_stuck := 0.0
var escape_time := 0.0
var escape_from := Vector3.INF
var escape_backed := false
var crash_velocity := Vector3.ZERO
var crash_spin := 0.0
var crash_left := 0.0
var traffic_hold := 0.0
var wrecked := false
var windshield_broken := false
var windshield: MeshInstance3D
var windshield_remnants: MeshInstance3D
var nose: Node3D
var hood: Node3D
var tail: Node3D
var front_bumper: Node3D
var head_lights: StandardMaterial3D
var paint: StandardMaterial3D
var ignore_contacts: Dictionary = {}
var sounds := CarAudio.new()
var throttle_sound := 0.0
var audio_mix_timer := 0.0
var last_light_pulse := -1
var motion_enabled := true
var static_decor: Array[MeshInstance3D] = []
var detour := PackedVector3Array()
var detour_wait := 0.0
var detour_cooldown := 0.0
var blocked_for := 0.0
var jam_age := 0.0
var yielding_until:=0.0
var jam_retry := 0.0
var traffic_elapsed:=0.0
var gridlock_time := 0.0
var gridlock_anchor := Vector3.INF
var circle_anchor := Vector3.INF
var circle_age := 0.0
var circle_rotation := 0.0
var circle_heading := 0.0
var water_sinking := false
var water_sink_speed := 0.0
var support_sample_in := 0.0
var cached_ground_y := -INF

func _ready() -> void:
	collision_layer = VEHICLE_LAYER
	collision_mask = 1 | 2 | VEHICLE_LAYER | Breakables.DEBRIS_LAYER
	# The bonnet and boot are lower than the cabin; a full-height box made
	# characters stand half a metre above both panels.
	hull = CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.55,0.74,2.1) if bike else Vector3(1.69, 0.78, LENGTH - 0.07)
	hull.shape = shape
	hull.position.y = 0.46
	add_child(hull)
	var cabin := CollisionShape3D.new()
	var cabin_shape := ConvexPolygonShape3D.new()
	cabin_shape.points = PackedVector3Array([
		Vector3(-0.76,0.84,-0.83), Vector3(0.76,0.84,-0.83),
		Vector3(-0.76,0.84,1.37), Vector3(0.76,0.84,1.37),
		Vector3(-0.66,1.43,-0.43), Vector3(0.66,1.43,-0.43),
		Vector3(-0.66,1.43,0.87), Vector3(0.66,1.43,0.87)
	])
	if bike:
		cabin.free()
		riding_shape = shape
		preload("res://motorcycle.gd").build(self)
	elif truck:
		cabin.free()
		shape.size = Vector3(1.82,1.10,4.24)
		hull.position.y = 0.62
		Truck.collision(self)
		build_body()
	else:
		if estate:
			var hull_points:=cabin_shape.points
			for i in [2,3,6,7]:hull_points[i].z=1.89
			cabin_shape.points=hull_points
		cabin.shape = cabin_shape
		add_child(cabin)
		build_body()
	add_child(sounds)
	if police and not truck:
		build_patrol_trim()
	batch_static_decor()
	optimize_car_shadows()
	if not bike: build_distance_model()
	# Keep the collision chassis stable while the sprung body and its occupants
	# follow four independently sampled wheel contacts.
	ground_probe.collision_mask=1
	ground_probe.exclude=[get_rid()]
	suspension_body=Node3D.new()
	suspension_body.name="SuspensionBody"
	add_child(suspension_body)
	for child in get_children():
		if child is Node3D and child != suspension_body and not child is CollisionShape3D and not child is AudioStreamPlayer3D:
			child.reparent(suspension_body,false)

	build_contact_shadow()

static var shade_material:ShaderMaterial
var contact_shadow:MeshInstance3D
var parked_settle:=0.85

func build_contact_shadow() -> void:
	if not shade_material:
		shade_material=ShaderMaterial.new()
		shade_material.shader=preload("res://contact_shade.gdshader")
	contact_shadow=MeshInstance3D.new()
	var plane:=PlaneMesh.new()
	plane.size=Vector2(1.03,2.7) if bike else Vector2(2.66,5.3)
	contact_shadow.mesh=plane
	contact_shadow.material_override=shade_material
	contact_shadow.position.y=0.026
	contact_shadow.visibility_range_end=38.0
	contact_shadow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(contact_shadow)

func _physics_process(delta: float) -> void:
	if not motion_enabled:
		return
	if style == Style.SPORT:
		tick_turbo(delta)
	if bike and not is_instance_valid(driver) and wheelie > 0.0:
		end_stunt()
	if bike_tumbling:
		update_tumbling_bike(delta)
	var grounded:=not bike_tumbling and not bike_fallen and not water_sinking and not blast_airborne and absf(vertical_speed)<=0.8
	if contact_shadow.visible!=grounded:contact_shadow.visible=grounded
	if water_sinking:
		speed=move_toward(speed,0.0,delta*3.0)
		water_sink_speed=maxf(-3.2,water_sink_speed-delta*3.8)
		if global_position.y> -4.1:
			move_and_collide((-global_basis.z*speed+Vector3.UP*water_sink_speed)*delta)
		else:
			water_sink_speed=0.0
	escape_time = maxf(0.0, escape_time - delta)
	if driver_fall_age >= 0.0:
		update_driver_fall(delta)
	if police:
		update_police_bodies(delta)
	if explosion_in >= 0.0 and not exploded:
		explosion_in -= delta
		if explosion_in <= 0.0:
			explode()
	if blast_airborne and bike:
		var launch_speed := vertical_speed
		if not bike_tumbling:
			tumble_bike(blast_motion, global_basis.x, global_position, 2.0, 0.0, 25.0)
		if bike_tumbling:
			bike_body.linear_velocity = blast_motion + Vector3.UP * launch_speed
			bike_body.angular_velocity += global_basis.z * 3.5
		blast_airborne = false
		vertical_speed = 0.0
	if blast_airborne:
		vertical_speed-=17.0*delta
		var collision:=move_and_collide((blast_motion+Vector3.UP*vertical_speed)*delta,false,0.002)
		if collision != null:
			if collision.get_normal().y>0.55 and vertical_speed<0.0:
				blast_airborne=false
				vertical_speed=0.0
				blast_motion=Vector3.ZERO
			else:
				blast_motion=blast_motion.slide(collision.get_normal())*0.7
		blast_motion=blast_motion.move_toward(Vector3.ZERO,delta*1.5)
	if exploded:
		after_blast += delta
		if after_blast >= 13.0:
			show_smoke(1)
		elif after_blast >= 6.0:
			show_smoke(2)

func update_police_bodies(delta: float) -> void:
	if driver_dead and is_instance_valid(ai_driver):
		police_driver_body_age += delta
		if police_driver_body_age>=POLICE_BODY_LIFETIME:
			ai_driver.queue_free()
			ai_driver = null
			driver_fall_age = -1.0
	else:
		police_driver_body_age = 0.0
	if partner_health<=0 and is_instance_valid(ai_partner):
		police_partner_body_age += delta
		if police_partner_body_age>=POLICE_BODY_LIFETIME:
			ai_partner.queue_free()
			ai_partner = null
	else:
		police_partner_body_age = 0.0

func _process(delta: float) -> void:
	audio_mix_timer-=delta
	if audio_mix_timer>0.0:return
	audio_mix_timer=0.12
	var camera := get_viewport().get_camera_3d()
	var powered := not destroyed_for_traffic() and (is_instance_valid(driver) or is_instance_valid(ai_driver))
	var audible := motion_enabled and is_instance_valid(camera) and camera.global_position.distance_squared_to(global_position) < 53.0 * 53.0
	sounds.mix_running(0.12, powered, world_velocity().length(), throttle_sound, audible)
	if police or has_meta("ambulance"):
		var pulse := int(Time.get_ticks_msec() / 150.0) % 2
		var light_state:=pulse if pursuit else 2
		if light_state!=last_light_pulse:
			last_light_pulse=light_state
			for i in patrol_lights.size():
				patrol_lights[i].emission_energy_multiplier = 2.7 if pursuit and pulse == i else 0.12
		sounds.set_running(patrol_sound, pursuit and audible and powered)

func start_driver(style: Dictionary) -> void:
	driver_health = 100
	driver_dead = false
	driver_fall_age = -1.0
	escape_time = 0.0
	ai_driver = Person.new()
	ai_driver.appearance = style
	ai_driver.position = seat_point()
	suspension_body.add_child(ai_driver)
	if bike: ai_driver.riding_pose()
	else: ai_driver.vehicle_pose(1.0, 0.0, 0.0)
	limit_occupant_detail(ai_driver)

func begin_escape(source: Vector3) -> bool:
	if not is_instance_valid(ai_driver) or destroyed_for_traffic() or route < 0 or is_instance_valid(reserved_by):
		return false
	if escape_time <= 0.0:
		next_route = -1
		detour_cooldown = 0.0
		escape_backed = false
	escape_from = source
	escape_time = 9.0
	return true

func seat_partner(style: Dictionary) -> void:
	ai_partner = Person.new()
	ai_partner.appearance = style
	ai_partner.position = seat_point() * Vector3(-1,1,1)
	suspension_body.add_child(ai_partner)
	ai_partner.vehicle_pose(0.98, 0.0, 0.0)
	limit_occupant_detail(ai_partner)
	for side in ["_l", "_r"]:
		ai_partner.action_joint("upper_arm" + side, Vector3(0.65, 0, 0), 1.0)
		ai_partner.action_joint("forearm" + side, Vector3(0.57, 0, 0), 1.0)

func patrol_occupied() -> bool:
	return police and ((is_instance_valid(ai_driver) and not driver_dead) or (is_instance_valid(ai_partner) and partner_health > 0))

func build_patrol_trim() -> void:
	var blue := finish(Color("#24456b"), 0.10, 0.67)
	var plate := finish(Color("#29333b"))
	box(self, Vector3(0, 1.462, 0.15), Vector3(0.91, 0.069, 0.18), plate)
	for side in [-1, 1]:
		var light := finish(Color("#239ad3") if side < 0 else Color("#d4544f"), 0.15, 0.31)
		light.emission_enabled = true
		light.emission = light.albedo_color
		patrol_lights.append(light)
		box(self, Vector3(side * 0.27, 1.535, 0.15), Vector3(0.21, 0.12, 0.17), light)
		box(self, Vector3(side * 0.849, 0.698, 0.21), Vector3(0.025, 0.115, 1.78), blue)
		var label := Label3D.new()
		label.text = "МИЛИЦИЯ"
		label.font_size = 64
		label.pixel_size = 0.0015
		label.outline_size = 2
		label.modulate = Color("#edf4fc")
		add_child(label)
		label.position = Vector3(side * 0.864, 0.706, 0.21)
		label.rotation.y = side * PI * 0.5
	setup_siren()

func setup_siren() -> void:
	if siren_clip == null:
		siren_clip = AudioStreamWAV.new()
		siren_clip.mix_rate = 12000
		siren_clip.format = AudioStreamWAV.FORMAT_16_BITS
		siren_clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
		siren_clip.loop_end = 14400
		var audio := PackedByteArray()
		audio.resize(28800)
		var phase := 0.0
		for index in 14400:
			var sweep := 1.0 - absf(float(index) / 7200.0 - 1.0)
			phase += TAU * (415.0 + 315.0 * sweep) / 12000.0
			audio.encode_s16(index * 2, roundi((sin(phase) + sin(phase * 3.0) * 0.13) * 6500.0))
		siren_clip.data = audio
	patrol_sound = sounds.voice(siren_clip, 88.0, 6.0)
	patrol_sound.position.y = 1.53
	patrol_sound.volume_db = -14.0

func open_door(amount: float, side := -1.0) -> void:
	if bike: return
	var panel := door if side < 0 else other_door
	var dent: float = side_damage.get(side_key(side) + "_front", 0.0)
	panel.rotation.y = side * maxf(amount * 1.10, dent * 0.17)
	panel.rotation.z = side * dent * 0.071

func access_point(side := -1.0) -> Vector3:
	return to_global(Vector3(side * (0.91 if bike else 1.34), 0, door_z))

func world_velocity() -> Vector3:
	if bike_tumbling: return bike_body.linear_velocity
	return crash_velocity if crash_left > 0.0 else -global_basis.z * speed

func sliding() -> bool:
	return crash_left > 0.0

func start_slide(motion: Vector3, spin: float, duration: float) -> void:
	crash_velocity = Vector3(motion.x, 0.0, motion.z)
	crash_spin = clampf(spin, -3.5, 3.5)
	crash_left = duration
	speed = crash_velocity.dot(-global_basis.z)

func tick_turbo(delta:float) -> void:
	if turbo_left > 0:
		turbo_left = maxf(0.0,turbo_left-delta)
		if turbo_left <= 0.0001 or not is_instance_valid(driver) or wrecked:
			turbo_left = 0.0
			cooldown_left = BOOST_COOLDOWN
	elif cooldown_left > 0:
		cooldown_left = maxf(0.0,cooldown_left-delta)
		if cooldown_left < 0.0001: cooldown_left = 0.0

func driver_limit(boost_pressed:bool) -> float:
	if style != Style.SPORT: return MAX_SPEED
	if boost_pressed and turbo_left <= 0 and cooldown_left <= 0 and not wrecked and not water_sinking:
		turbo_left = BOOST_DURATION
	return BOOST_SPEED if turbo_left > 0 else SPORT_SPEED

func end_stunt() -> void:
	wheelie = 0.0
	wheelie_time = 0.0
	balance_limit = 0.0
	wobble = 0.0

func update_stunt(delta:float,hold:bool) -> void:
	var lift := hold and speed > 3.0 and not (wrecked or water_sinking or bike_tumbling or bike_fallen or sliding() or blast_airborne)
	wheelie = move_toward(wheelie,1.0 if lift else 0.0,delta*(1.55 if lift else 2.4))
	if not lift or speed < WHEELIE_RISK_SPEED:
		wheelie_time = 0
		wobble = move_toward(wobble,0.0,delta*8.0)
		balance_limit = 0
		return
	wheelie_time += delta
	if wheelie_time < 13.0:return
	if balance_limit == 0.0:balance_limit = randf_range(14.1,16.0)
	wobble = sin((wheelie_time-13.0)*10.0)*smoothstep(13.0,balance_limit,wheelie_time)
	if wheelie_time >= balance_limit:
		var side := global_basis.x*(1 if wobble >= 0 else -1)
		tumble_bike(world_velocity(),side,global_position+Vector3.UP*0.7,5.0,3.8,speed)

func drive(delta: float, target: float, steer: float, handbrake := false, indicator := 0, coast := false) -> void:
	if water_sinking or bike_tumbling or bike_fallen:return
	update_contact_exceptions(delta)
	throttle_sound = clampf((absf(target) - absf(speed)) * 0.16, 0.0, 1.0)
	if handbrake and absf(speed) > 6.0:
		sounds.play_event("skid", to_global(Vector3(0, 0.13, 1.12)), absf(speed) * 0.8)
	if wrecked:
		target = 0.0
	elif not coast:
		target *= 1.0 - minf(damage * 0.28, 0.42)
		target *= maxf(0.38, 1.0 - flat_count * 0.18)
	if absf(speed)>0.01:parked_settle=0.85
	var old_speed := speed
	if sliding():
		update_slide(delta)
		return
	var accelerating := target * speed >= 0.0 and absf(target) > absf(speed)
	var acceleration := 8.8 if pursuit else 7.0 if escape_time > 0.0 and is_instance_valid(ai_driver) and not driver_dead else 5.1
	if bike: acceleration*=1.33 if style==Style.ROADSTER else 1.19
	elif style==Style.SPORT: acceleration *= (2.65 if turbo_left > 0 else 1.62) if is_instance_valid(driver) else 1.14
	var rate := 1.65 + 0.70 * flat_count if coast else (acceleration if accelerating else (12.5 if handbrake else (8.4 if target != 0.0 else 6.4)))
	speed = move_toward(speed, target, rate * delta)
	steering = move_toward(steering, steer, delta * ((3.8 if style==Style.SPORT else 2.8) if is_instance_valid(driver) else 4.5))
	if absf(speed) > 0.13:
		var grip := 1.0 + (0.21 if handbrake else 0.0)
		var turn_rate := smoothstep(0.1, 6.5, absf(speed)) * lerpf(1.5, 0.55, absf(speed) / MAX_SPEED)
		if is_instance_valid(driver):
			var angle:=lerpf(0.52,0.13,clampf(absf(speed)/MAX_SPEED,0.0,1.0))
			turn_rate=minf(absf(speed)*tan(angle)/(1.78 if bike else 2.45),1.4 if bike else 1.15)
		if style == Style.SPORT and is_instance_valid(driver):
			turn_rate *= 1.10
		rotation.y += (steering * turn_rate * signf(speed) * grip + wobble * 1.65) * delta
		rotation.y -= tire_pull * clampf(speed / 19.0, -1.0, 1.0) * delta
		move_car(delta)
		if bike_tumbling: return
	load_transfer=clampf((speed-old_speed)/maxf(0.001,delta)*0.004,-0.05,0.04)
	support(delta)
	# The distance model has no animated wheels, steering wheel or indicators.
	var camera := get_viewport().get_camera_3d()
	if not is_instance_valid(driver) and is_instance_valid(camera) and camera.global_position.distance_squared_to(global_position) > (CAR_DETAIL_DISTANCE+4.0)**2:
		return
	var braking := absf(speed) < absf(old_speed) - 0.05 or handbrake
	rear_lights.emission_energy_multiplier = 0.0 if exploded else (1.4 if braking else 0.36)
	var flash := fmod(Time.get_ticks_msec() * 0.001, 0.8) < 0.42
	for index in indicators.size():
		indicators[index].emission_energy_multiplier = 1.8 if flash and indicator == index * 2 - 1 else 0.0
	if bike: steering_wheel.rotation.y=steering*0.33
	else: steering_wheel.basis = Basis(Vector3.RIGHT, 1.14) * Basis(Vector3.UP, -steering * 0.8)
	for hub in wheel_hubs:
		hub.rotate_x(-speed * delta / 0.29)
	for joint in wheel_knuckles:
		joint.rotation.y = steering * 0.32

func update_slide(delta: float) -> void:
	rotation.y += crash_spin * delta
	var grip := 3.4 if not destroyed_for_traffic() else 4.7
	crash_spin = move_toward(crash_spin, 0.0, delta * 2.2)
	if crash_velocity.length_squared() > 0.025:
		move_car(delta)
		if bike_tumbling: return
	crash_velocity = crash_velocity.move_toward(Vector3.ZERO, delta * grip)
	crash_left = maxf(0.0, crash_left - delta)
	speed = crash_velocity.dot(-global_basis.z)
	if crash_left <= 0.0 and (destroyed_for_traffic() or absf(speed) < 0.2):
		speed = 0.0
	support(delta)
	rear_lights.emission_energy_multiplier = 0.36 if not exploded else 0.0
	for hub in wheel_hubs:
		hub.rotate_x(-speed * delta / 0.29)

func destroyed_for_traffic() -> bool:
	return wrecked or driver_dead or bike_fallen or bike_tumbling

func move_car(delta: float) -> void:
	if blast_airborne:return
	var travel := world_velocity() * delta
	for attempt in 5:
		var collision := move_and_collide(travel, false, 0.002)
		if collision == null:
			return
		var motion := world_velocity()
		var normal := collision.get_normal()
		var impact := maxf(0.0, -motion.dot(normal))
		var other := collision.get_collider()
		var remaining := collision.get_remainder()
		var contact := collision.get_position()
		if is_instance_valid(other) and other.name=="MapBoundaries":
			speed=0.0
			crash_velocity=Vector3.ZERO
			return
		var retention := 1.0
		if other is StaticBody3D and not other.has_meta("breakable_owners") and try_small_step(contact,remaining):
			travel=remaining
			continue
		if is_instance_valid(other) and other.has_method("receive_tram_collision"):
			other.receive_tram_collision(motion, impact, contact)
			resolve_static_contact(motion, impact, normal, contact, remaining, false)
			return
		if is_instance_valid(other) and other.has_method("receive_vehicle_hit") and other.receive_vehicle_hit(motion, impact, self):
			if is_instance_valid(driver) and other.get("dead") != null:
				driver_crime.emit(other, other.dead)
			sounds.play_event("body", contact, impact)
			ignore_body(other, 0.75)
			retention = 0.96
		elif other is RigidBody3D and other.collision_layer == Breakables.DEBRIS_LAYER:
			other.apply_central_impulse(motion * other.mass * 0.25)
			sounds.play_event("metal", contact, impact * 0.45)
			ignore_body(other, 0.72)
			retention = 0.98
		elif is_instance_valid(other) and other.has_method("take_car_hit"):
			resolve_car_contact(other, motion, normal, contact, remaining, delta)
			return
		else:
			var piece: Breakables.Piece = breakables.strike(collision, motion) if is_instance_valid(breakables) else null
			if piece != null and piece.detached:
				if is_instance_valid(piece.debris):
					ignore_body(piece.debris, 0.83)
				sounds.play_event("wood" if piece.kind == "tree" else "metal", contact, impact)
				retention = 0.91 if piece.kind == "tree" else (0.96 if piece.kind == "fence" else 0.985)
				apply_damage(minf(impact * (0.36 if piece.kind == "tree" else 0.14), 7.4), normal, motion, contact)
			else:
				resolve_static_contact(motion, impact, normal, contact, remaining, piece != null)
				return
		if sliding():
			crash_velocity *= retention
		speed *= retention
		if remaining.length_squared() < 0.000001:
			return
		travel = remaining * retention

func try_small_step(contact:Vector3, motion:Vector3) -> bool:
	var flat:=Vector3(motion.x,0,motion.z)
	if flat.length_squared()<0.000001:return false
	var probe:=contact+flat.normalized()*0.16
	var from:=Vector3(probe.x,global_position.y+0.38,probe.z)
	var to:=Vector3(probe.x,global_position.y-0.05,probe.z)
	var ray:=PhysicsRayQueryParameters3D.create(from,to,1,[get_rid()])
	var hit:=get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or hit.normal.y<0.7:return false
	var rise:float=hit.position.y-global_position.y
	if rise<0.025 or rise>0.27:return false
	var lift:=Vector3.UP*(rise+0.025)
	if test_move(global_transform,lift) or test_move(global_transform.translated(lift),flat):return false
	move_and_collide(lift)
	return true

func resolve_static_contact(motion: Vector3, impact: float, normal: Vector3,
		contact: Vector3, remaining: Vector3, breakable: bool) -> void:
	if impact >= 3.0 and absf(normal.y) < 0.60:
		sounds.play_event("metal" if breakable else "impact", contact, impact)
		if impact >= 4.8:
			apply_damage(impact, normal, motion, contact)
	var flat := Vector3(normal.x, 0.0, normal.z).normalized()
	if bike and absf(normal.y) < 0.60 and impact >= BikeCrash.EJECT_SPEED:
		tumble_bike(motion, flat, contact, impact * 1.14, 0.0, impact)
		return
	if not breakable:
		injure_occupants(impact, motion, normal, contact, false)
	if flat == Vector3.ZERO:
		return
	var tangent := motion.slide(flat)
	var angle_loss := impact / maxf(0.1, motion.length())
	if tangent.length_squared() > 0.48 and angle_loss < 0.96:
		var momentum := tangent * lerpf(0.985, 0.71, clampf(angle_loss, 0.0, 1.0))
		var turn := (contact - global_position).cross(flat * impact).y * 0.10
		start_slide(momentum, clampf(turn, -0.72, 0.72), 0.34 if not sliding() else maxf(crash_left, 0.24))
		var drift := remaining.slide(flat) * 0.84
		if drift.length_squared() > 0.00002:
			move_and_collide(drift)
	else:
		speed = 0.0
		crash_velocity = Vector3.ZERO

func resolve_car_contact(other: PhysicsBody3D, motion: Vector3, normal: Vector3, contact: Vector3,
		remaining: Vector3, delta: float) -> void:
	var flat := Vector3(normal.x, 0.0, normal.z).normalized()
	if flat == Vector3.ZERO:
		return
	var opposing: Vector3 = other.world_velocity()
	var impact := maxf(0.0, -(motion - opposing).dot(flat))
	if impact < 1.0:
		resolve_static_contact(motion, 0.2, normal, contact, remaining, true)
		return
	var separation := 0.24 if impact >= 4.0 else 0.12
	ignore_body(other, separation)
	other.ignore_body(self, separation)
	var skid_time := clampf(0.51 + impact * 0.052, 0.62, 1.93)
	var other_alive: bool = is_instance_valid(other.ai_driver) and not other.driver_dead
	other.take_car_hit(opposing, motion, impact, -flat, contact, skid_time, bike)
	if is_instance_valid(driver) and other_alive and (other.driver_dead or other.police and impact > 5.0):
		driver_crime.emit(other, other.driver_dead)
	if impact >= 3.2:
		sounds.play_event("metal", contact, impact)
	vehicle_response(motion, opposing, impact, flat, contact, skid_time, other.bike, true)
	if not bike_tumbling and (is_instance_valid(driver) or crash_velocity.length_squared() > 0.05):
		var leftover := remaining.length() / maxf(0.02, motion.length() * delta)
		move_and_collide(crash_velocity * delta * clampf(leftover, 0.0, 1.0), false, 0.002)

func take_car_hit(former: Vector3, arriving: Vector3, impact: float, normal: Vector3,
		contact: Vector3, skid_time: float, source_bike := false) -> void:
	vehicle_response(former, arriving, impact, normal, contact, skid_time, source_bike, false)

func vehicle_response(former: Vector3, arriving: Vector3, impact: float, normal: Vector3,
		contact: Vector3, skid_time: float, source_bike: bool, moving_side: bool) -> void:
	# A bike is about one seventh of a car. Equal masses keep the old response.
	var share := 0.60 if bike == source_bike else (1.05 if bike else 0.15)
	var severity := impact * (0.4 if source_bike and not bike else 1.0)
	if severity >= 3.2:
		apply_damage(severity * (0.83 if moving_side else 0.80), normal, former if moving_side else arriving, contact)
	if bike and (impact >= BikeCrash.EJECT_SPEED or bike_fallen or bike_tumbling):
		if impact > 1.0:
			tumble_bike(former, normal, contact, impact * share, clampf(arriving.dot(normal), 0.0, impact), impact)
		return
	var impulse := normal * impact * share
	start_slide(former + impulse, (contact - global_position).cross(impulse).y * 0.18, skid_time)
	var launch := former if moving_side else former * 0.48 + arriving * 0.67
	injure_occupants(severity, launch, normal, contact, true)

func tumble_bike(motion: Vector3, normal: Vector3, contact: Vector3, impulse: float, incoming: float, impact: float) -> void:
	if bike_tumbling:
		bike_body.apply_impulse(normal * impulse * bike_body.mass, contact - bike_body.global_position)
		return
	if water_sinking: return
	bike_body = BikeCrash.new()
	add_child(bike_body)
	bike_body.launch(suspension_body.global_transform, motion, normal, contact, impulse)
	end_stunt()
	for body in ignore_contacts:
		if is_instance_valid(body):
			bike_body.add_collision_exception_with(body)
	collision_layer = 0
	collision_mask = 0
	bike_fallen = false
	contact_shadow.hide()
	crash_left = 0.0
	crash_velocity = Vector3.ZERO
	speed = 0.0
	steering = 0.0
	vertical_speed = 0.0
	parked_settle = 0.0
	blast_airborne = false
	traffic_hold = 0.0
	# On a frontal stop the rider keeps moving. When struck from the side
	# or behind, the moving vehicle transfers part of its speed to the rider.
	var transfer := lerpf(0.79, 0.39, smoothstep(0.0, 9.0, -motion.dot(normal)))
	var launch := (motion * 0.85 + normal * incoming * transfer).limit_length(31.0)
	launch.y = clampf(2.4 + maxf(impulse, incoming) * 0.13, 2.8, 6.4)
	if is_instance_valid(ai_driver):
		driver_fall_age = -1.0
		driver_health = 0 if driver_dead else maxi(0, driver_health - roundi(impact * 4.65))
		eject_npc(launch)
	if is_instance_valid(driver) or is_instance_valid(reserved_by):
		driver_jolt.emit(launch)

func separate_rider(ragdoll: Node3D, launch: Vector3) -> void:
	ragdoll.set_meta("bike_ejection", true)
	ragdoll.clear_vehicle_temporarily(self)
	if bike_tumbling:
		ragdoll.clear_vehicle_temporarily(bike_body, 0.48)
	for body in ignore_contacts:
		if is_instance_valid(body):
			ragdoll.clear_vehicle_temporarily(body, 0.32)
	var spin := Vector3.UP.cross(launch).normalized()
	if spin.is_zero_approx(): spin = global_basis.x
	ragdoll.bodies[1].apply_torque_impulse(spin * clampf(launch.length() * 0.42, 3.5, 10.0))

func update_tumbling_bike(delta: float) -> void:
	update_contact_exceptions(delta)
	var frame := bike_body.global_transform
	global_position = frame.origin - BikeCrash.CENTER
	var pose := Transform3D(frame.basis, frame.origin - frame.basis * BikeCrash.CENTER)
	suspension_body.global_transform = pose
	if not water_sinking and not bike_body.resting(delta): return
	# Leave just the chassis collider in the final pose. No sleeping dynamic
	# bodies accumulate in traffic, and the same bike can be mounted again.
	var heading := Vector3(frame.basis.z.x, 0, frame.basis.z.z)
	if not heading.is_zero_approx():
		rotation.y = atan2(heading.x, heading.z)
	var lowest := INF
	for point in BikeCrash.envelope().points:
		lowest = minf(lowest, (frame * point).y)
	global_position.y = lowest + 0.012
	suspension_body.global_transform = pose
	fallen_pose = suspension_body.transform
	hull.transform = global_transform.affine_inverse() * frame
	hull.shape = BikeCrash.envelope()
	bike_body.queue_free()
	bike_body = null
	bike_fallen = true
	collision_layer = VEHICLE_LAYER
	collision_mask = 1 | 2 | VEHICLE_LAYER | Breakables.DEBRIS_LAYER

func lift_bike(fraction: float) -> void:
	if not bike_fallen: return
	var t := smoothstep(0.0, 0.46, fraction)
	var basis_now := fallen_pose.basis.slerp(Basis.IDENTITY, t)
	var center := (fallen_pose * BikeCrash.CENTER).lerp(BikeCrash.CENTER, t)
	center.y += sin(PI * t) * 0.14
	suspension_body.transform = Transform3D(basis_now, center - basis_now * BikeCrash.CENTER)
	hull.transform = Transform3D(basis_now, center)
	if t >= 1.0:
		bike_fallen = false
		hull.shape = riding_shape
		hull.transform = Transform3D(Basis.IDENTITY, Vector3.UP * 0.46)
		suspension_body.transform = Transform3D.IDENTITY
		suspension_tilt = Vector2.ZERO
		suspension_rate = Vector2.ZERO
		ride_y = 0.0
		ride_velocity = 0.0
		support_sample_in = 0.0
		parked_settle = 0.85

func injure_occupants(impact: float, launch: Vector3, normal: Vector3, contact: Vector3, car_hit: bool) -> void:
	var frontal := normal.dot(global_basis.z) > 0.65 and launch.dot(-global_basis.z) > 1.0
	if is_instance_valid(ai_partner) and partner_health > 0 and frontal and impact >= 25.5 and launch.dot(-global_basis.z) > 17.0:
		eject_partner(launch)
	if is_instance_valid(ai_driver) and impact >= (21.5 if car_hit else 24.0):
		if not driver_dead and frontal and impact >= 25.5 and launch.dot(-global_basis.z) > 17.0:
			eject_npc(launch)
		else:
			kill_driver()
	if is_instance_valid(ai_driver) and impact >= 5.0:
		traffic_hold = maxf(traffic_hold, clampf(0.82 + impact * 0.09, 1.15, 3.8))
		detour.clear()
		next_route = -1
	if impact < (13.5 if car_hit else 18.5):
		return
	if frontal:
		break_windshield(launch)
		windshield_crash.emit(launch, contact)
	elif car_hit:
		driver_jolt.emit(launch * 0.80 + normal * impact * 0.23)

func kill_driver() -> void:
	if driver_dead or not is_instance_valid(ai_driver):
		return
	driver_dead = true
	escape_time = 0.0
	if bike:
		# A rider cannot slump over a car dashboard. Keep the bike's momentum.
		# Explosions already launch the chassis in the physics update.
		if not blast_airborne and not water_sinking:
			tumble_bike(world_velocity(), global_basis.x, global_position, 0.0, 0.0, 0.0)
		return
	driver_fall_from = capture_driver_pose()
	pose_driver_on_wheel()
	driver_fall_to = capture_driver_pose()
	driver_fall_age = 0.0
	apply_driver_fall(0.0)

func eject_npc(launch: Vector3) -> void:
	var occupant := ai_driver
	driver_dead = not bike or driver_health <= 0
	escape_time = 0.0
	ai_driver.hide()
	ai_driver.queue_free()
	ai_driver = null
	if bike:
		npc_ejected.emit(occupant, suspension_body.to_global(seat_point()), rotation.y, launch)
		return
	break_windshield(launch)
	npc_ejected.emit(occupant, to_global(Vector3(-0.37, 0.26, -0.68)), rotation.y, launch)

func eject_partner(launch: Vector3) -> void:
	if not is_instance_valid(ai_partner):
		return
	var occupant := ai_partner
	partner_health = 0
	ai_partner.hide()
	ai_partner.queue_free()
	ai_partner = null
	break_windshield(launch)
	partner_ejected.emit(occupant,to_global(Vector3(0.37,0.26,-0.68)),rotation.y,launch)

func reset_driver_pose() -> void:
	if driver_dead and driver_fall_to != null:
		apply_driver_fall(1.0 if driver_fall_age < 0.0 else driver_fall_age / DRIVER_FALL_TIME)
		return
	ai_driver.position = seat_point()
	ai_driver.rotation.y = 0.0
	ai_driver.vehicle_pose(1.0, 0.0, 0.0)

func pose_driver_on_wheel() -> void:
	ai_driver.position = seat_point()
	ai_driver.rotation.y = 0.0
	ai_driver.vehicle_pose(1.0, 0.0, 0.0)
	ai_driver.action_joint("spine", Vector3(-1.03, 0.02, -0.07), 1.0)
	ai_driver.action_joint("neck", Vector3(-0.22, 0.11, -0.16), 1.0)
	ai_driver.action_joint("upper_arm_l", Vector3(0.77, -0.08, -0.23), 1.0)
	ai_driver.action_joint("upper_arm_r", Vector3(0.87, 0.04, 0.16), 1.0)
	ai_driver.action_joint("forearm_l", Vector3(0.38, 0.0, 0.08), 1.0)
	ai_driver.action_joint("forearm_r", Vector3(0.47, 0.0, -0.07), 1.0)
	var head := ai_driver.skeleton.get_bone_global_pose(ai_driver.bones["neck"]) * Vector3(0, 0.117, -0.079)
	var rim := steering_wheel.to_global(Vector3(0, 0, 0.133)) + Vector3.UP * 0.042
	ai_driver.position += to_local(rim) - to_local(ai_driver.to_global(head))

func capture_driver_pose() -> DriverPose:
	var pose := DriverPose.new()
	pose.position = ai_driver.position
	pose.heading = ai_driver.rotation.y
	var skeleton := ai_driver.skeleton
	pose.hips = skeleton.get_bone_pose_position(ai_driver.bones["hips"])
	for index in skeleton.get_bone_count():
		pose.joints.append(skeleton.get_bone_pose_rotation(index))
	return pose

func update_driver_fall(delta: float) -> void:
	if not is_instance_valid(ai_driver):
		driver_fall_age = -1.0
		driver_fall_from = null
		driver_fall_to = null
		return
	driver_fall_age = minf(DRIVER_FALL_TIME, driver_fall_age + delta)
	apply_driver_fall(driver_fall_age / DRIVER_FALL_TIME)
	if driver_fall_age >= DRIVER_FALL_TIME:
		driver_fall_age = -1.0

func apply_driver_fall(phase: float) -> void:
	var fall := smoothstep(0.08, 0.93, phase)
	var release := smoothstep(0.0, 0.78, phase)
	var nod := smoothstep(0.22, 1.0, phase)
	ai_driver.position = driver_fall_from.position.lerp(driver_fall_to.position, fall)
	ai_driver.rotation.y = lerp_angle(driver_fall_from.heading, driver_fall_to.heading, fall)
	var skeleton := ai_driver.skeleton
	skeleton.set_bone_pose_position(ai_driver.bones["hips"], driver_fall_from.hips.lerp(driver_fall_to.hips, fall))
	for index in driver_fall_from.joints.size():
		var name := skeleton.get_bone_name(index)
		var weight := nod if name == "neck" else (release if name.begins_with("upper_arm") or name.begins_with("forearm") else fall)
		skeleton.set_bone_pose_rotation(index, driver_fall_from.joints[index].slerp(driver_fall_to.joints[index], weight))

func ignore_body(body: PhysicsBody3D, duration: float) -> void:
	add_collision_exception_with(body)
	ignore_contacts[body] = duration

func update_contact_exceptions(delta: float) -> void:
	for body in ignore_contacts.keys():
		if not is_instance_valid(body):
			ignore_contacts.erase(body)
			continue
		var time: float = ignore_contacts[body] - delta
		if time <= 0.0:
			remove_collision_exception_with(body)
			if bike_tumbling: bike_body.remove_collision_exception_with(body)
			ignore_contacts.erase(body)
		else:
			ignore_contacts[body] = time

# Use the same localized damage, smoke and wreck thresholds as a crash.
# No collision impulse or rider ejection is applied for bodywork hits.
func receive_body_hit(point: Vector3, direction: Vector3, power: float) -> bool:
	if exploded or not point.is_finite() or not direction.is_finite():
		return false
	var impact := 3.65 + power
	if has_meta("swat_vehicle"):
		impact = (3.40 + power * 0.30) / 0.65
	apply_damage(impact, -direction, world_velocity(), point)
	return true

func apply_damage(impact: float, normal: Vector3, motion: Vector3, contact := Vector3.INF) -> void:
	if has_meta("swat_vehicle"):impact*=0.65
	if impact < 3.2 or exploded:
		return
	var strength := clampf((impact - 2.6) / 21.0, 0.04, 1.0)
	damage = minf(1.5, damage + strength * 0.68)
	var local_hit:=to_local(contact) if contact.is_finite() else global_basis.inverse()*(-normal)
	var face:=normal.dot(global_basis.z)
	suspension_rate+=Vector2(signf(local_hit.z),-signf(local_hit.x))*strength*1.35
	if bike:
		steering_wheel.position.y=1.03-minf(0.15,damage*0.14)
		var fork:Node3D=tires[0 if local_hit.z<0 else 1].pivot
		fork.position.z*=1.0-strength*0.085
	elif absf(local_hit.z)>1.64 or (absf(face)>0.6 and absf(local_hit.x)<0.74):
		if local_hit.z<0:damage_front(strength,impact,motion,local_hit.x)
		else:damage_rear(strength,impact,motion,contact)
	else:
		var side:=signf(local_hit.x)
		var portion:="_rear" if local_hit.z>0.47 else "_front"
		damage_door(side_key(side)+portion,strength,impact,motion,contact)
		if impact>=19.5:
			damage_door(side_key(side)+("_front" if portion=="_rear" else "_rear"),strength*0.52,impact*0.72,motion,contact)
	if impact >= 26.0 or damage >= 1.05:
		wrecked = true
		paint.albedo_color = paint_color.darkened(0.24)
	if damage >= 1.12 or impact >= 27.0:
		if explosion_in < 0.0:
			explosion_in = 5.1
		elif impact >= 16.0:
			explosion_in = minf(explosion_in, 1.65)
	show_smoke(3 if explosion_in >= 0.0 else (2 if damage >= 0.48 or wrecked else (1 if damage >= 0.20 else 0)))

var front_twist:=0.0
func damage_front(strength: float, impact: float, motion: Vector3, offset:=0.0) -> void:
	front_twist=clampf(front_twist+offset*strength,-0.8,0.8)
	front_damage = minf(1.0, front_damage + strength)
	var front_scale := Vector3(1.0 - front_damage * 0.06, 1.0, 1.0 - front_damage * 0.17)
	nose.transform = Transform3D(Basis.from_scale(front_scale).rotated(Vector3.RIGHT, -front_damage * 0.075), Vector3.UP * front_damage * 0.031)
	nose.basis=Basis(Vector3.UP,-front_twist*0.089)*nose.basis
	hood.rotation = Vector3(smoothstep(0.22, 0.94, front_damage) * 0.63, -front_twist*0.08,front_twist*0.18)
	if front_damage > 0.32:
		head_lights.emission_energy_multiplier = maxf(0.0, 0.45 - front_damage * 0.58)
	if front_damage > 0.74 and is_instance_valid(front_bumper):
		detach_bumper(motion)
	if front_damage > 0.64 or impact >= 13.0:
		break_windshield(motion)

func damage_rear(strength: float, impact: float, motion: Vector3, contact:=Vector3.INF) -> void:
	rear_damage = minf(1.0, rear_damage + strength)
	tail.transform = Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 1.0 - rear_damage * 0.17)), Vector3.UP * rear_damage * 0.042)
	if truck: return
	trunk.crumple(rear_damage,trunk.to_local(contact) if contact.is_finite() else Vector3.INF)
	trunk_hinge.rotation = Vector3(-0.73 * smoothstep(0.24, 0.92, rear_damage), rear_damage * 0.09, rear_damage * 0.06)
	if rear_damage > 0.51 or impact >= 11.0:
		shatter("back", motion)
	if impact > 19.5:
		shatter("left_rear", motion)
		shatter("right_rear", motion)

func side_key(side: float) -> String:
	return "left" if side < 0.0 else "right"

func damage_door(key: String, strength: float, impact: float, motion: Vector3, contact:=Vector3.INF) -> void:
	var dent := minf(1.0, float(side_damage.get(key, 0.0)) + strength)
	side_damage[key] = dent
	if truck:
		if key.ends_with("_front"):
			open_door(0.0, -1.0 if key.begins_with("left") else 1.0)
			if impact >= 7.5 or dent >= 0.42: shatter(key,motion)
		return
	var panel: CrumplePanel = side_panels[key]
	panel.crumple(dent,panel.to_local(contact) if contact.is_finite() else Vector3.INF)
	var handle: MeshInstance3D = door_handles[key]
	handle.rotation.z = dent * (0.24 if key.begins_with("left") else -0.24)
	handle.position.x -= dent * 0.012 * (-1.0 if key.begins_with("left") else 1.0)
	if key.ends_with("_front"):
		open_door(0.0, -1.0 if key.begins_with("left") else 1.0)
	if impact >= 7.5 or dent >= 0.42:
		shatter(key, motion)

func show_smoke(stage: int) -> void:
	if smoke_stage == stage:
		return
	smoke_stage = stage
	if not is_instance_valid(wreck_fx):
		wreck_fx = WreckFX.new()
		add_child(wreck_fx)
		wreck_fx.position = Vector3(0,0.57,-0.15) if bike else Vector3(0.05, 0.77, -1.28)
	wreck_fx.set_damage(stage)

func explode() -> void:
	if exploded:
		return
	exploded = true
	wrecked = true
	explosion_in = -1.0
	blast_airborne=true
	vertical_speed=7.8
	blast_motion=world_velocity()*0.45+global_basis.x*randf_range(-2.0,2.0)
	kill_driver()
	paint.albedo_color = paint_color.darkened(0.70)
	head_lights.emission_energy_multiplier = 0.0
	rear_lights.emission_energy_multiplier = 0.0
	for light in indicators:
		light.emission_energy_multiplier = 0.0
	if is_instance_valid(front_bumper):
		detach_bumper(Vector3.UP * 7.0 - global_basis.z * 4.0)
	if not bike:
		hood.rotation.x = maxf(hood.rotation.x, 0.96)
		trunk_hinge.rotation.x = minf(trunk_hinge.rotation.x, -0.51)
	for key in windows:
		shatter(key, Vector3.UP * 13.0)
	show_smoke(3)
	wreck_fx.burst()
	var at := global_position + Vector3.UP * 0.81
	sounds.play_event("blast", at, 33.0)
	if is_instance_valid(driver) and driver.has_method("take_blast"):
		driver.take_blast(Vector3.UP * 8.0, 15.0)
	if is_instance_valid(driver):
		driver_jolt.emit(global_basis.x * -8.0 + Vector3.UP * 2.0)
	if is_instance_valid(driver):
		windshield_crash.emit(-global_basis.z * 10.0, at)
	blast_push(at)

func blast_push(at: Vector3) -> void:
	var sphere := SphereShape3D.new()
	sphere.radius = 6.5
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = sphere
	query.transform.origin = at
	query.exclude = [get_rid()]
	query.collision_mask = 1 | 2 | VEHICLE_LAYER | Breakables.DEBRIS_LAYER | 4
	var space := get_world_3d().direct_space_state
	var seen: Dictionary = {}
	for hit in space.intersect_shape(query, 64):
		var body := hit.collider as PhysicsBody3D
		if not is_instance_valid(body) or seen.has(body):
			continue
		seen[body] = true
		var offset := body.global_position - at
		var gap := offset.length()
		if gap < 0.06 or gap > 6.6:
			continue
		var power := 1.0 - gap / 6.6
		var impulse := offset.normalized() * (8.0 + 10.0 * power) + Vector3.UP * (3.0 + 2.1 * power)
		var trace := PhysicsRayQueryParameters3D.create(at, body.global_position + Vector3.UP * 0.36, 1, [get_rid(), body.get_rid()])
		if not space.intersect_ray(trace).is_empty():
			continue
		if body is RigidBody3D:
			body.apply_central_impulse(impulse * body.mass * power)
		elif body.has_method("take_blast"):
			body.take_blast(impulse, 6.0 + power * 9.0)
		elif power > 0.26 and body.has_method("receive_vehicle_hit"):
			body.receive_vehicle_hit(impulse, 5.0 + power * 7.0, self)

func take_blast(impulse: Vector3, impact: float) -> void:
	if exploded:
		return
	if impact>=8.5:
		var delay:=randf_range(0.35,1.1)
		explosion_in=delay if explosion_in<0.0 else minf(explosion_in,delay)
	apply_damage(impact * 0.72, -impulse.normalized(), impulse)
	start_slide(world_velocity() + impulse * 0.48, 0.70, 1.05)
	if impulse.y>1.0:
		blast_airborne=true
		vertical_speed=minf(impulse.y*0.65,7.0)
		blast_motion=Vector3(impulse.x,0,impulse.z)*0.45
	traffic_hold = maxf(traffic_hold, 1.4)

func detach_bumper(motion: Vector3) -> void:
	var loose := RigidBody3D.new()
	loose.mass = 10.0
	loose.collision_layer = Breakables.DEBRIS_LAYER
	loose.collision_mask = 1 | Breakables.DEBRIS_LAYER
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(1.63, 0.14, 0.15)
	shape.shape = box_shape
	loose.add_child(shape)
	get_parent().add_child(loose)
	loose.global_position = front_bumper.global_position
	front_bumper.reparent(loose)
	front_bumper = null
	loose.linear_velocity = motion.limit_length(9.0) * 0.55 + global_basis.x * 2.7 + Vector3.UP * 1.75
	loose.angular_velocity = Vector3(1.3, 2.5, -1.5)
	ignore_body(loose, 0.85)
	get_tree().create_timer(25.0, false).timeout.connect(loose.queue_free)

func break_windshield(motion: Vector3) -> void:
	if not bike: shatter("front", motion)

func register_glass(key: String, parent: Node3D, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		glass: StandardMaterial3D) -> MeshInstance3D:
	var pane_mesh := pane(parent, a, b, c, d, glass)
	var remnants := glass_remnants(parent, a, b, c, d, glass)
	remnants.hide()
	windows[key] = [pane_mesh, remnants, PackedVector3Array([a, b, c, d])]
	return pane_mesh

func set_driver_window(open:bool) -> void:
	driver_window_open=open
	if is_instance_valid(armored_driver_pane):
		armored_driver_pane.visible = not open
	if windows.has("left_front") and not broken_windows.has("left_front"):
		var pane:MeshInstance3D=windows["left_front"][0]
		pane.visible=not open

func trace_glass(from: Vector3, to: Vector3, include_broken := false) -> Dictionary:
	var closest := from.distance_squared_to(to)
	var result: Dictionary = {}
	for key: String in windows:
		if key=="left_front" and driver_window_open:continue
		if not include_broken and broken_windows.has(key):
			continue
		var entry: Array = windows[key]
		var parent := (entry[0] as MeshInstance3D).get_parent() as Node3D
		var corners: PackedVector3Array = entry[2]
		var a := parent.to_global(corners[0])
		var b := parent.to_global(corners[1])
		var c := parent.to_global(corners[2])
		var hit: Variant = Geometry3D.segment_intersects_triangle(from, to, a, b, c)
		if hit == null:
			hit = Geometry3D.segment_intersects_triangle(from, to, a, c, parent.to_global(corners[3]))
		if hit == null:
			continue
		var distance := from.distance_squared_to(hit)
		if distance < closest:
			closest = distance
			result = {"collider": self, "position": hit, "pane": key}
	return result

func trace_weapon(from: Vector3, to: Vector3, bullets: bool, through_glass := false) -> Dictionary:
	var cabin: Dictionary = {}
	if bike:
		if not driver_dead and is_instance_valid(ai_driver):
			cabin = trace_occupants(from, to)
	else:
		var pane := trace_glass(from, to, true)
		if not pane.is_empty():
			cabin = trace_open_driver(from, to, pane) if broken_windows.has(pane.pane) and not through_glass else pane
	if not bullets:
		return cabin
	var tire := trace_tire(from, to)
	if not tire.is_empty() and (cabin.is_empty() or from.distance_squared_to(tire.position) < from.distance_squared_to(cabin.position)):
		return tire
	return cabin

func trace_open_driver(from: Vector3, to: Vector3, opening: Dictionary) -> Dictionary:
	if style == Style.SWAT: return {}
	var start: Vector3 = opening.position
	var hit := trace_occupants(start, to)
	if hit.is_empty() or from.distance_squared_to(hit.position) <= from.distance_squared_to(start):
		return {}
	hit.entry = start
	return hit

func trace_occupants(start: Vector3, to: Vector3) -> Dictionary:
	var hit := ai_driver.trace_body(start, to) if is_instance_valid(ai_driver) else {}
	if is_instance_valid(ai_partner):
		var partner := ai_partner.trace_body(start, to)
		if not partner.is_empty() and (hit.is_empty() or start.distance_squared_to(partner.position) < start.distance_squared_to(hit.position)):
			hit = partner
			hit.partner = true
	if not hit.is_empty():
		hit.collider = self
		hit.occupant = true
	return hit

func receive_driver_hit(contact: Dictionary, blade: bool, gun_damage:=58, lethal:=false) -> bool:
	if contact.has("partner"):
		if not is_instance_valid(ai_partner):
			return false
		ai_partner.add_wound(contact, blade, impact_effects)
		partner_health = 0 if lethal or ai_partner.critical_hit(contact) else maxi(0, partner_health - (38 if blade else gun_damage))
		if partner_health == 0:
			ai_partner.action_joint("spine", Vector3(-0.50, 0.08, 0.49), 1.0)
		return true
	if not is_instance_valid(ai_driver):
		return false
	ai_driver.add_wound(contact, blade, impact_effects)
	if driver_dead:
		return true
	driver_health = 0 if lethal or ai_driver.critical_hit(contact) else maxi(0, driver_health - (38 if blade else gun_damage))
	if driver_health <= 0:
		kill_driver()
	return true

func trace_tire(from: Vector3, to: Vector3) -> Dictionary:
	var hit: Dictionary = {}
	var closest := from.distance_squared_to(to)
	for index in tires.size():
		var data := tires[index]
		var pivot: Node3D = data.pivot
		var center := -0.063 if data.flat else 0.0
		var height := tire_radius() * (0.78 if data.flat else 1.0)
		var offset := Vector3.UP * center
		var start := pivot.to_local(from) - offset
		var motion := pivot.to_local(to) - offset - start
		var time := tire_entry(start, motion, height)
		if time < 0.0:
			continue
		var point := from.lerp(to, time)
		var distance := from.distance_squared_to(point)
		if distance < closest:
			closest = distance
			hit = {"collider": self, "position": point, "tire": index}
	return hit

func tire_radius() -> float:
	return 0.318 if truck else 0.289

func tire_entry(start: Vector3, motion: Vector3, height: float) -> float:
	var min_time := 0.0
	var max_time := 1.0
	if absf(motion.x) > 0.00001:
		var a := (-0.112 - start.x) / motion.x
		var b := (0.112 - start.x) / motion.x
		min_time = maxf(min_time, minf(a, b))
		max_time = minf(max_time, maxf(a, b))
	elif absf(start.x) > 0.112:
		return -1.0
	var radial := Vector2(start.y / height, start.z / tire_radius())
	var travel := Vector2(motion.y / height, motion.z / tire_radius())
	var length := travel.length_squared()
	if length > 0.00001:
		var center_time := -radial.dot(travel) / length
		var depth := 1.0 - (radial + travel * center_time).length_squared()
		if depth < 0.0:
			return -1.0
		var span := sqrt(depth / length)
		min_time = maxf(min_time, center_time - span)
		max_time = minf(max_time, center_time + span)
	elif radial.length_squared() > 1.0:
		return -1.0
	return min_time if min_time <= max_time else -1.0

func hull_covers_hit(hull_contact: Vector3, hit: Dictionary) -> bool:
	if bike and hit.has("occupant"):
		# The rectangular chassis overlaps the outer leg on each side.
		# Never pass through the middle of the bike to the far leg.
		var side := to_local(hull_contact).x
		var rider := to_local(hit.position)
		return side * rider.x <= 0.0 or absf(rider.x) < 0.13 or hull_contact.distance_squared_to(hit.position) > 0.16 * 0.16
	if not hit.has("tire"):
		return hull_covers_pane(hull_contact, hit.get("entry", hit.position))
	var first := to_local(hull_contact)
	var tire_location := to_local(hit.position as Vector3)
	return first.y > 0.59 or absf(first.z - tire_location.z) > 0.23 or absf(first.x - tire_location.x) > 0.37

func puncture_tire(index: int, point: Vector3) -> bool:
	var data := tires[index]
	if data.flat:
		return true
	data.flat = true
	flat_count += 1
	var pivot: Node3D = data.pivot
	var hub: Node3D = data.hub
	data.rubber.hide()
	var squashed := data.rubber.duplicate() as MeshInstance3D
	var carrier := Node3D.new()
	pivot.add_child(carrier)
	carrier.add_child(squashed)
	carrier.position.y = -0.063
	carrier.scale.y = 0.78
	squashed.show()
	hub.position.y = -0.063
	tire_pull += signf(pivot.position.x) * (0.36 if pivot.position.z < 0.0 else 0.18)
	sounds.play_event("tire", point, 19.0)
	return true

func hull_covers_pane(hull_contact: Vector3, pane_contact: Vector3) -> bool:
	var first := to_local(hull_contact)
	var pane := to_local(pane_contact)
	if truck: return style == Style.SWAT or first.z > -0.06 or minf(first.y,pane.y)<1.17 or first.y>1.91
	return minf(first.y, pane.y) < 0.855 or first.y > 1.385

func shatter(key: String, motion: Vector3) -> void:
	if not windows.has(key) or broken_windows.has(key):
		return
	broken_windows[key] = true
	var entry: Array = windows[key]
	var intact: MeshInstance3D = entry[0]
	intact.hide()
	entry[1].show()
	if key == "front":
		windshield_broken = true
	var corners: PackedVector3Array = entry[2]
	var at := (intact.get_parent() as Node3D).to_global((corners[0] + corners[1] + corners[2] + corners[3]) * 0.25)
	var fragments := CPUParticles3D.new()
	fragments.emitting = false
	fragments.one_shot = true
	fragments.amount = 34 if key == "front" else 17
	fragments.lifetime = 0.70
	fragments.explosiveness = 1.0
	fragments.local_coords = false
	fragments.direction = (motion.normalized() + Vector3.UP * 0.4).normalized()
	fragments.spread = 50
	fragments.gravity = Vector3.DOWN * 10.5
	fragments.initial_velocity_min = 2.3
	fragments.initial_velocity_max = 7.8
	fragments.angular_velocity_min = -370
	fragments.angular_velocity_max = 370
	fragments.scale_amount_min = 0.31
	fragments.scale_amount_max = 1.05
	var shard := PrismMesh.new()
	shard.size = Vector3(0.035, 0.056, 0.011)
	shard.material = finish(Color("#c6e2e2"), 0.27, 0.31)
	fragments.mesh = shard
	get_parent().add_child(fragments)
	fragments.global_position = at
	sounds.play_event("glass", at, maxf(9.0, motion.length()))
	fragments.finished.connect(fragments.queue_free)
	fragments.emitting = true

func support(delta: float) -> void:
	if blast_airborne or bike_tumbling or bike_fallen:return
	var space := get_world_3d().direct_space_state
	support_sample_in-=delta
	if support_sample_in<=0.0:
		support_sample_in=0.045 if is_instance_valid(driver) else (0.10 if absf(speed)>0.5 or sliding() else 0.24)
		cached_ground_y=-INF
		for offset in [-1.25,0.0,1.25]:
			var sample:Vector3=global_position+global_basis.z*float(offset)
			ground_probe.from=sample+Vector3.UP*0.32
			ground_probe.to=sample-Vector3.UP*0.75
			var ground := space.intersect_ray(ground_probe)
			if not ground.is_empty() and ground.normal.y>0.62 and ground.position.y<=global_position.y+0.27:
				cached_ground_y=maxf(cached_ground_y,ground.position.y)
	if cached_ground_y > -INF:
		vertical_speed = 0.0
		global_position.y = move_toward(global_position.y, cached_ground_y + 0.015, delta * 6.0)
	else:
		vertical_speed -= 17.0 * delta
		if move_and_collide(Vector3.UP * vertical_speed * delta, false, 0.002) != null:
			vertical_speed = 0.0
	var camera:=get_viewport().get_camera_3d()
	var active:=is_instance_valid(driver)
	var dist_sq:=camera.global_position.distance_squared_to(global_position) if camera else INF
	if not active and dist_sq>CAR_DETAIL_DISTANCE*CAR_DETAIL_DISTANCE:return
	suspension_poll-=delta
	if suspension_poll<=0.0:
		update_suspension(space)
		suspension_poll=0.0 if active else (0.055 if dist_sq<625.0 else 0.14)
	var load:=Vector2(load_transfer,steering*smoothstep(0.0,12.0,absf(speed))*(0.39 if bike else -0.075))
	# Damped springs for body roll, pitch and vertical travel.
	var dt:=minf(delta,0.04)
	suspension_rate+=((suspension_target+load-suspension_tilt)*118.0-suspension_rate*16.0)*dt
	suspension_tilt+=suspension_rate*dt
	ride_velocity+=((ride_target-ride_y)*165.0-ride_velocity*19.0)*dt
	ride_y+=ride_velocity*dt
	var tilt:=Vector3(suspension_tilt.x,0,suspension_tilt.y)
	var origin := Vector3.UP*ride_y
	var basis := Basis.from_euler(tilt)
	if wheelie > 0.0:
		# Rotate around the rear hub so the rear tire stays planted.
		var hub := Vector3(0,tire_radius(),0.76)
		var raised := Basis.from_euler(Vector3(smoothstep(0.0,1.0,wheelie)*0.63,0,wobble*0.34))
		origin += basis*(hub-raised*hub)
		basis *= raised
	if not suspension_body.basis.is_equal_approx(basis) or suspension_body.position.distance_squared_to(origin)>1e-8:
		suspension_body.transform=Transform3D(basis,origin)
	var basis_y:=suspension_body.basis
	for tire in tires:
		var rest:Vector3=tire.rest
		var pivot:Node3D=tire.pivot
		var height:float=(tire.ground-global_position.y+tire_radius()+0.003-ride_y-basis_y.x.y*rest.x-basis_y.z.y*rest.z)/basis_y.y.y
		var offset:=clampf(height,0.09,0.53)
		if wheelie>0: offset = lerpf(offset,rest.y,smoothstep(0.0,0.25,wheelie))
		if absf(pivot.position.y-offset)>0.0003:
			pivot.position.y=move_toward(pivot.position.y,offset,dt*6.8)

func update_suspension(space:PhysicsDirectSpaceState3D) -> void:
	var total:=0.0
	var roll:=0.0
	var pitch:=0.0
	for tire in tires:
		var rest:Vector3=tire.rest
		var at:=to_global(Vector3(rest.x,0,rest.z))
		ground_probe.from=at+Vector3.UP*0.36
		ground_probe.to=at-Vector3.UP*0.51
		var hit:=space.intersect_ray(ground_probe)
		var y:float=hit.position.y if not hit.is_empty() and hit.normal.y>0.62 else at.y-0.18
		tire.ground=y
		var diff:=clampf(y-at.y,-0.24,0.28)-(0.045 if tire.flat else 0.0)
		total+=diff
		roll+=signf(rest.x)*diff
		pitch-=signf(rest.z)*diff
	ride_target=clampf(total/tires.size()+0.012,-0.14,0.21)
	suspension_target=Vector2(atan2(pitch,1.52 if bike else 5.24),atan2(roll,3.108))

func build_body() -> void:
	paint = finish(paint_color, 0.32, 0.25)
	paint.clearcoat_enabled = true
	paint.clearcoat = 0.34
	paint.clearcoat_roughness=0.38
	var chrome := finish(Color("#a6a7a0"), 0.68, 0.33)
	var trim := finish(Color("#272a29"))
	var dash := finish(Color("#373735"), 0.04, 0.72)
	var headliner := finish(Color("#6d6759"))
	var glass := finish(Color(0.45, 0.58, 0.60, 0.19), 0.10, 0.25)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	head_lights = finish(Color("#f0e1b5"))
	head_lights.emission_enabled = true
	head_lights.emission = head_lights.albedo_color
	head_lights.emission_energy_multiplier = 0.45
	rear_lights = finish(Color("#751a19"))
	rear_lights.emission_enabled = true
	rear_lights.emission = Color("#d32f22")
	rear_lights.emission_energy_multiplier = 0.36
	var rubber := finish(Color("#212322"))
	if truck:
		Truck.build(self,trim,chrome,glass,rubber)
		build_steering_wheel(trim,dash)
		steering_wheel.position += TRUCK_SEAT - SEAT
		return
	var fabric := finish(Color("#625c50"))
	build_engine_bay(trim, chrome)
	nose = Node3D.new()
	tail = Node3D.new()
	add_child(nose)
	add_child(tail)
	panel_body([
		Vector4(0.735, 0.265, -2.03, 2.03),
		Vector4(0.845, 0.394, -2.13, 2.12),
		Vector4(0.862, 0.565, -2.10, 2.09),
		Vector4(0.817, 0.625, -2.04, 2.04)
	], paint, false)
	# The hood and trunk share their edges with the fenders below.
	panel_body([
		Vector4(0.817, 0.621, -2.04, -0.83),
		Vector4(0.809, 0.746, -2.04, -0.83),
		Vector4(0.762, 0.843, -1.97, -0.82)
	], paint, false, nose)
	build_hood()
	panel_body([
		Vector4(0.817, 0.619, 1.38, 2.04),
		Vector4(0.811, 0.748, 1.38, 2.06),
		Vector4(0.762, 0.853, 1.38, 2.00)
	], paint, false, tail)
	trunk_hinge = Node3D.new()
	tail.add_child(trunk_hinge)
	trunk_hinge.position = Vector3(0, 0.856, 1.371)
	trunk = crumple_panel(trunk_hinge, [
		Vector3(-0.75, 0, 0.0), Vector3(0.75, 0, 0.0), Vector3(0.66, 0, 0.627), Vector3(-0.66, 0, 0.627)
	], Vector3.DOWN, 0.12, paint, 0.041)
	box(self, Vector3(0, 0.48, 1.70), Vector3(1.52, 0.094, 0.60), dash)
	box(self, Vector3(0, 0.60, 1.396), Vector3(1.51, 0.27, 0.11), trim)
	box(self, Vector3(0, 0.526, 1.712), Vector3(0.58, 0.09, 0.36), trim)
	box(self, Vector3(0, 0.289, 0.17), Vector3(1.61, 0.12, 2.60), trim)
	box(self, Vector3(0, 0.604, -0.94), Vector3(1.56, 0.63, 0.11), dash)
	box(self, Vector3(0, 0.409, 1.379), Vector3(1.56, 0.34, 0.07), trim)
	box(self, Vector3(0, 0.831, -0.759), Vector3(1.55, 0.204, 0.46), dash)
	box(self, Vector3(0, 0.934, -0.73), Vector3(1.47, 0.043, 0.43), trim).rotation.x = -0.032
	box(self, Vector3(0.20, 0.759, -0.511), Vector3(0.40, 0.132, 0.039), dash)
	box(self, Vector3(0, 0.53, -0.218), Vector3(0.18, 0.31, 0.79), dash)
	box(self, Vector3(0, 0.774, -0.208), Vector3(0.025, 0.28, 0.025), chrome).rotation.x = -0.21
	box(self, Vector3(0.0, 0.909, -0.239), Vector3(0.075, 0.06, 0.072), trim)
	var roof_end := 1.856 if estate else 0.872
	panel_body([Vector4(0.676, 1.381, -0.431, roof_end), Vector4(0.647, 1.436, -0.399, roof_end-0.028)], paint)
	box(self, Vector3(0, 1.385, 0.22), Vector3(1.315, 0.024, 1.27), headliner)
	var hood_left := Vector3(-0.767, 0.851, -0.835)
	var hood_right := Vector3(0.767, 0.851, -0.835)
	var roof_left := Vector3(-0.669, 1.388, -0.426)
	var roof_right := Vector3(0.669, 1.388, -0.426)
	windshield = register_glass("front", self, hood_left, hood_right, roof_right, roof_left, glass)
	windshield_remnants = windows["front"][1]
	if estate:
		box(self,Vector3(0,1.38,1.36),Vector3(1.32,0.027,0.99),headliner)
		register_glass("back", self, Vector3(-0.75,0.85,1.98),Vector3(0.75,0.85,1.98),Vector3(0.66,1.39,1.85),Vector3(-0.66,1.39,1.85),glass)
		for s in [-1,1]:
			var bottom := Vector3(s*0.75,0.85,1.98)
			var top := Vector3(s*0.66,1.39,1.85)
			register_glass(side_key(s)+"_cargo",self,Vector3(s*0.77,0.85,1.37),bottom,top,Vector3(s*0.667,1.387,0.867),glass)
			beam(self,bottom,top,0.104,0.09,paint)
			box(self,Vector3(0.56*s,1.485,0.68),Vector3(0.048,0.055,1.88),trim)
			for z in [-0.16,1.45]:box(self,Vector3(0.56*s,1.448,z),Vector3(0.058,0.055,0.18),trim)
	else:
		register_glass("back", self, Vector3(-0.770, 0.851, 1.371), Vector3(0.770, 0.851, 1.371), Vector3(0.666, 1.387, 0.865), Vector3(-0.666, 1.387, 0.865), glass)
	if style==Style.TAXI:
		box(self,Vector3(0,1.528,0.2),Vector3(0.65,0.18,0.25),finish(Color("#efb225")))
		for i in 7:
			box(self,Vector3((i-3)*0.075,1.52+(i%2)*0.041,0.33),Vector3(0.066,0.053,0.012),trim)
	elif style==Style.SPORT:
		for s in [-1,1]:
			box(trunk_hinge,Vector3(s*0.58,0.081,0.49),Vector3(0.056,0.17,0.13),trim)
			box(self,Vector3(s*0.85,0.285,0.04),Vector3(0.095,0.12,2.12),paint)
			box(hood,Vector3(s*0.33,0.031,-0.47),Vector3(0.26,0.024,0.29),trim)
		box(trunk_hinge,Vector3(0,0.19,0.5),Vector3(1.63,0.065,0.185),trim)
	beam(self, hood_left, hood_right, 0.031, 0.029, trim)
	beam(self, roof_left, roof_right, 0.037, 0.027, paint)
	for side: float in [-1.0, 1.0]:
		var key := side_key(side)
		var sill := Vector3(side * 0.766, 0.851, -0.835)
		var crown := Vector3(side * 0.669, 1.386, -0.426)
		var pillar_low := Vector3(side * 0.766, 0.849, 0.474)
		var pillar_top := Vector3(side * 0.668, 1.386, 0.474)
		var deck := Vector3(side * 0.771, 0.851, 1.372)
		var rear_roof := Vector3(side * 0.667, 1.387, 0.867)
		beam(self, sill, crown, 0.076, 0.071, paint)
		beam(self, pillar_low, pillar_top, 0.075, 0.078, trim)
		beam(self, deck, rear_roof, 0.108, 0.091, paint)
		beam(self, crown, rear_roof, 0.039, 0.041, paint)
		register_glass(key + "_rear", self, pillar_low, deck, rear_roof, pillar_top, glass)
		beam(self, pillar_low, deck, 0.040, 0.034, chrome)
		var x: float = side * 0.849
		side_panels[key + "_rear"] = crumple_panel(self, [
			Vector3(x, 0.616, 0.477), Vector3(x, 0.62, 1.38),
			Vector3(side * 0.782, 0.851, 1.38), Vector3(side * 0.791, 0.851, 0.477)
		], Vector3.LEFT * side, 0.155, paint)
		box(self, Vector3(side * 0.684, 0.742, 0.92), Vector3(0.083, 0.22, 0.9), dash)
		door_handles[key + "_rear"] = box(self, Vector3(side * 0.815, 0.805, 1.27), Vector3(0.031, 0.026, 0.148), chrome)
		box(self, Vector3(side * 0.395, 0.46, 0.25), Vector3(0.49, 0.14, 0.50), fabric)
		box(self, Vector3(side * 0.395, 0.72, 0.49), Vector3(0.49, 0.48, 0.12), fabric).rotation.x = -0.12
		box(self, Vector3(side * 0.395, 0.54, 0.98), Vector3(0.51, 0.17, 0.56), fabric)
		box(self, Vector3(side * 0.395, 0.76, 1.23), Vector3(0.52, 0.38, 0.12), fabric)
		var front_door := Node3D.new()
		add_child(front_door)
		front_door.position = Vector3(side * 0.814, 0, -0.823)
		if side < 0:
			door = front_door
		else:
			other_door = front_door
		var local := front_door.position
		register_glass(key + "_front", front_door, sill - local, pillar_low - local, pillar_top - local, crown - local, glass)
		side_panels[key + "_front"] = crumple_panel(front_door, [
			Vector3(side * 0.045,0.616,0.01), Vector3(side * 0.045,0.616,1.285),
			Vector3(side * 0.041,0.855,1.285), Vector3(side * 0.041,0.855,0.01)
		], Vector3.LEFT * side, 0.157, paint)
		box(front_door, Vector3(-side * 0.106, 0.732, 0.656), Vector3(0.035, 0.235, 1.268), paint)
		box(front_door, Vector3(-side * 0.043, 0.738, 0.656), Vector3(0.032, 0.222, 1.247), dash)
		box(front_door, Vector3(-side * 0.078, 0.748, 0.722), Vector3(0.065, 0.054, 0.38), trim)
		beam(front_door, sill - local, pillar_low - local, 0.042, 0.043, chrome)
		door_handles[key + "_front"] = box(front_door, Vector3(side * 0.048, 0.79, 1.067), Vector3(0.033, 0.028, 0.146), chrome)
		box(front_door, Vector3(side * 0.139, 0.916, 0.189), Vector3(0.205, 0.092, 0.173), trim)
		box(front_door, Vector3(side * 0.14, 0.917, 0.280), Vector3(0.168, 0.068, 0.009), chrome)
		box(self, Vector3(side * 0.854, 0.557, 0.005), Vector3(0.027, 0.041, 3.91), trim)
		box(nose, Vector3(side * 0.620, 0.650, -2.071), Vector3(0.37, 0.183, 0.073), chrome)
		box(nose, Vector3(side * 0.619, 0.654, -2.112), Vector3(0.322, 0.133, 0.018), head_lights)
		for j in 4:
			box(nose,Vector3(side*(0.483+j*0.074),0.654,-2.124),Vector3(0.012,0.119,0.006),chrome)
		box(nose,Vector3(side*0.619,0.576,-2.121),Vector3(0.35,0.018,0.014),trim)
		box(tail, Vector3(side * 0.632, 0.704, 2.063), Vector3(0.389, 0.133, 0.069), rear_lights)
		var amber := finish(Color("#a25720"))
		amber.emission_enabled = true
		amber.emission = Color("#ff9e30")
		amber.emission_energy_multiplier = 0.0
		indicators.append(amber)
		box(nose, Vector3(side * 0.804, 0.645, -2.073), Vector3(0.116, 0.116, 0.065), amber)
		box(tail, Vector3(side * 0.804, 0.703, 2.061), Vector3(0.116, 0.120, 0.065), amber)
		for z in [-1.27, 1.35]:
			wheel(Vector3(side * 0.777, 0.296, z), z < 0, rubber, chrome, trim)
	box(nose, Vector3(0, 0.642, -2.088), Vector3(0.91, 0.172, 0.042), trim)
	for stripe in 6:
		decor_box(nose, Vector3(0, 0.574 + stripe * 0.026, -2.115), Vector3(0.875, 0.008, 0.015), chrome)
	front_bumper = Node3D.new()
	nose.add_child(front_bumper)
	front_bumper.position = Vector3(0, 0.347, -2.108)
	box(front_bumper, Vector3.ZERO, Vector3(1.68, 0.138, 0.18), chrome)
	box(front_bumper, Vector3(0, 0.012, -0.095), Vector3(1.59, 0.052, 0.025), trim)
	box(tail, Vector3(0, 0.352, 2.12), Vector3(1.69, 0.135, 0.17), chrome)
	box(tail, Vector3(0, 0.364, 2.21), Vector3(1.60, 0.048, 0.018), trim)
	for s in [-1,1]:
		box(tail,Vector3(s*0.616,0.664,2.082),Vector3(0.42,0.023,0.055),trim)
		box(tail,Vector3(s*0.512,0.646,2.096),Vector3(0.15,0.043,0.035),chrome)
		box(tail,Vector3(s*0.65,0.721,2.106),Vector3(0.32,0.009,0.021),trim)
		if style==Style.TAXI:
			for i in 12:
				box(self,Vector3(s*0.865,0.49+(i%2)*0.064,0.105*i-0.64),Vector3(0.014,0.063,0.105),trim)
	var plate := finish(Color("#e4ded0"))
	box(nose, Vector3(0, 0.451, -2.127), Vector3(0.29, 0.090, 0.019), plate)
	box(tail, Vector3(0, 0.597, 2.109), Vector3(0.29, 0.090, 0.019), plate)
	for sign_z in [-1,1]:
		for i in 6:
			var pos:=Vector3(0.043*i-0.11,0.597 if sign_z>0 else 0.451,2.121 if sign_z>0 else -2.139)
			box(tail if sign_z>0 else nose,pos,Vector3(0.019 if i%2 else 0.029,0.046,0.004),trim)
	build_dashboard(chrome, trim, dash)

func build_hood() -> void:
	hood = Node3D.new()
	nose.add_child(hood)
	hood.position = Vector3(0, 0.847, -0.82)
	var rim := PackedVector3Array([
		Vector3(-0.653, 0, -1.147), Vector3(0.653, 0, -1.147),
		Vector3(0.759, 0, -0.97), Vector3(0.759, 0, -0.18),
		Vector3(0.653, 0, -0.004), Vector3(-0.653, 0, -0.004),
		Vector3(-0.759, 0, -0.18), Vector3(-0.759, 0, -0.97)
	])
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in rim.size():
		surface.add_vertex(Vector3(0, 0.026, -0.56))
		surface.add_vertex(rim[index])
		surface.add_vertex(rim[(index + 1) % rim.size()])
	surface.generate_normals()
	mesh_part(hood, surface.commit(), Vector3.ZERO, paint)

func build_engine_bay(trim: Material, alloy: Material) -> void:
	var enamel := finish(paint_color.darkened(0.34), 0.24, 0.65)
	var iron := finish(Color("#575752"), 0.35, 0.72)
	var plastic := finish(Color("#333431"), 0.0, 0.84)
	box(self, Vector3(0, 0.315, -1.42), Vector3(1.57, 0.12, 1.26), enamel)
	for side in [-1, 1]:
		box(self, Vector3(side * 0.715, 0.508, -1.40), Vector3(0.147, 0.382, 1.11), enamel)
		box(self, Vector3(side * 0.627, 0.44, -1.36), Vector3(0.20, 0.17, 0.87), iron)
	box(self, Vector3(0, 0.44, -1.45), Vector3(0.66, 0.214, 0.75), iron)
	box(self, Vector3(0.025, 0.554, -1.47), Vector3(0.57, 0.155, 0.69), alloy)
	box(self, Vector3(0.015, 0.651, -1.48), Vector3(0.40, 0.10, 0.63), iron)
	for index in 6:
		decor_box(self, Vector3(0.015, 0.711, -1.73 + index * 0.087), Vector3(0.37, 0.019, 0.020), alloy)
	box(self, Vector3(-0.49, 0.565, -1.73), Vector3(0.252, 0.239, 0.29), plastic)
	box(self, Vector3(-0.54, 0.694, -1.75), Vector3(0.067, 0.05, 0.064), finish(Color("#7d3830")))
	box(self, Vector3(-0.43, 0.694, -1.75), Vector3(0.049, 0.046, 0.056), alloy)
	box(self, Vector3(0, 0.548, -1.97), Vector3(1.13, 0.325, 0.086), trim)
	for index in 9:
		decor_box(self, Vector3(0, 0.422 + index * 0.030, -2.013), Vector3(1.01, 0.011, 0.015), iron)
	beam(self, Vector3(0.27, 0.63, -1.66), Vector3(0.49, 0.64, -1.84), 0.062, 0.051, trim)
	beam(self, Vector3(0.49, 0.64, -1.84), Vector3(0.44, 0.58, -1.94), 0.061, 0.050, trim)
	var filter := CylinderMesh.new()
	filter.top_radius = 0.138
	filter.bottom_radius = 0.139
	filter.height = 0.10
	filter.radial_segments = 16
	mesh_part(self, filter, Vector3(0.44, 0.657, -1.29), plastic)
	box(self, Vector3(-0.34, 0.62, -1.15), Vector3(0.12, 0.13, 0.095), iron)

func build_dashboard(chrome: Material, trim: Material, dash: Material) -> void:
	box(self, Vector3(-0.40, 0.963, -0.539), Vector3(0.45, 0.14, 0.103), trim)
	for offset in [-0.126, 0.012]:
		var dial := CylinderMesh.new()
		dial.top_radius = 0.060
		dial.bottom_radius = 0.060
		dial.height = 0.015
		dial.radial_segments = 20
		var center := Vector3(-0.39 + offset, 0.977, -0.479)
		mesh_part(self, dial, center, chrome).rotation.x = PI * 0.5
		var face := box(self, center + Vector3(0.0, 0.0, 0.008), Vector3(0.087, 0.061, 0.018), dash)
		face.rotation.z = 0.04
		for index in 5:
			var tick := TAU * (0.10 + float(index) * 0.10)
			decor_box(self, center + Vector3(cos(tick) * 0.036, sin(tick) * 0.035, 0.02), Vector3(0.008, 0.005, 0.005), chrome)
		box(self, center + Vector3(-0.011, 0.009, 0.025), Vector3(0.035, 0.006, 0.005), head_lights).rotation.z = -0.55
	build_steering_wheel(trim,dash)

func build_steering_wheel(trim: Material, dash: Material) -> void:
	var wheel_mesh := TorusMesh.new()
	wheel_mesh.inner_radius = 0.121
	wheel_mesh.outer_radius = 0.164
	wheel_mesh.rings = 20
	wheel_mesh.ring_segments = 12
	steering_wheel = Node3D.new()
	add_child(steering_wheel)
	steering_wheel.position = Vector3(-0.39, 0.989, -0.438)
	steering_wheel.rotation.x = 1.14
	mesh_part(steering_wheel, wheel_mesh, Vector3.ZERO, trim)
	box(steering_wheel, Vector3.ZERO, Vector3(0.258, 0.021, 0.041), dash)
	box(steering_wheel, Vector3(0, 0, 0.061), Vector3(0.039, 0.021, 0.112), dash)
	box(steering_wheel, Vector3.ZERO, Vector3(0.086, 0.043, 0.073), trim)

func glass_remnants(parent: Node3D, a: Vector3, b: Vector3, c: Vector3, d: Vector3, glass: StandardMaterial3D) -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for point: Vector2 in [
		Vector2(0,0), Vector2(0.22,0.0), Vector2(0.0,0.30),
		Vector2(0.06,0.0), Vector2(0.38,0.0), Vector2(0.24,0.11),
		Vector2(0.73,0.0), Vector2(1.0,0.0), Vector2(1.0,0.31),
		Vector2(1.0,0.27), Vector2(1.0,0.68), Vector2(0.93,0.55),
		Vector2(0.0,0.72), Vector2(0.14,1.0), Vector2(0.0,1.0),
		Vector2(0.78,1.0), Vector2(1.0,0.82), Vector2(1.0,1.0)
	]:
		surface.add_vertex(a.lerp(b, point.x).lerp(d.lerp(c, point.x), point.y))
	surface.generate_normals()
	var broken := glass.duplicate() as StandardMaterial3D
	broken.albedo_color = Color(0.63, 0.79, 0.80, 0.58)
	return mesh_part(parent, surface.commit(), Vector3.ZERO, broken)

func crumple_panel(parent: Node3D, points: Array, direction: Vector3, depth: float, finish_mat: Material, thickness := 0.0) -> CrumplePanel:
	var panel := CrumplePanel.new()
	parent.add_child(panel)
	panel.build(PackedVector3Array(points), direction, depth, finish_mat, thickness)
	return panel

func pane(parent: Node3D, a: Vector3, b: Vector3, c: Vector3, d: Vector3, finish_mat: Material) -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for point in [a, b, c, a, c, d]:
		surface.add_vertex(point)
	surface.generate_normals()
	return mesh_part(parent, surface.commit(), Vector3.ZERO, finish_mat)
func panel_body(rows: Array, finish_mat: Material, closed := true, parent: Node3D = null) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[PackedVector3Array] = []
	for row: Vector4 in rows:
		var side := row.x
		var front := row.z
		var back := row.w
		rings.append(PackedVector3Array([
			Vector3(-side + 0.11, row.y, front), Vector3(side - 0.11, row.y, front),
			Vector3(side, row.y, front + 0.18), Vector3(side, row.y, back - 0.18),
			Vector3(side - 0.11, row.y, back), Vector3(-side + 0.11, row.y, back),
			Vector3(-side, row.y, back - 0.18), Vector3(-side, row.y, front + 0.18)
		]))
	for index in range(rings.size() - 1):
		for corner in 8:
			var next := (corner + 1) % 8
			for vertex in [rings[index][corner], rings[index][next], rings[index + 1][next],
					rings[index][corner], rings[index + 1][next], rings[index + 1][corner]]:
				surface.add_vertex(vertex)
	if closed:
		var top := rings[-1]
		for index in range(1, 7):
			surface.add_vertex(top[0])
			surface.add_vertex(top[index])
			surface.add_vertex(top[index + 1])
	surface.generate_normals()
	mesh_part(self if parent == null else parent, surface.commit(), Vector3.ZERO, finish_mat)

func beam(parent: Node3D, from: Vector3, to: Vector3, width: float, thickness: float, paint: Material) -> void:
	var node := box(parent, (from + to) * 0.5, Vector3(width, from.distance_to(to), thickness), paint)
	node.quaternion = Quaternion(Vector3.UP, (to - from).normalized())

static var tire_mesh:ArrayMesh
static var hub_mesh:CylinderMesh
static var bike_hub:CylinderMesh

# Rounded shoulders and a recessed sidewall. Build this profile once.
static func make_tire() -> ArrayMesh:
	var surface:=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var profile:=[Vector2(0,-0.096),Vector2(0.167,-0.096),Vector2(0.198,-0.114),
		Vector2(0.251,-0.11),Vector2(0.284,-0.084),Vector2(0.29,0.0),
		Vector2(0.284,0.084),Vector2(0.251,0.11),Vector2(0.198,0.114),
		Vector2(0.167,0.096),Vector2(0,0.096)]
	const SIDES:=20
	for row in profile.size():
		var p:Vector2=profile[row]
		var normal:Vector2=(profile[mini(row+1,profile.size()-1)]-profile[maxi(0,row-1)]).orthogonal().normalized()
		for i in SIDES:
			var dir:=Vector3(cos(TAU*i/SIDES),0,sin(TAU*i/SIDES))
			surface.set_normal(dir*normal.x+Vector3.UP*normal.y)
			surface.add_vertex(dir*p.x+Vector3.UP*p.y)
			if row>0:
				var a:=(row-1)*SIDES+i
				var b:=(row-1)*SIDES+(i+1)%SIDES
				for point in [a,b,a+SIDES,b,b+SIDES,a+SIDES]:surface.add_index(point)
	return surface.commit()

func wheel(at: Vector3, front: bool, rubber: Material, steel: Material, trim: Material) -> void:
	var steering_pivot := Node3D.new()
	add_child(steering_pivot)
	steering_pivot.position = at
	if front:
		wheel_knuckles.append(steering_pivot)
	var hub := Node3D.new()
	steering_pivot.add_child(hub)
	wheel_hubs.append(hub)
	if tire_mesh==null:tire_mesh=make_tire()
	var tread:=mesh_part(hub,tire_mesh,Vector3.ZERO,rubber)
	tread.rotation.z = PI * 0.5
	tires.append({"ground":0.0,"rest":at,"pivot": steering_pivot, "hub": hub, "rubber": tread, "flat": false})
	if not hub_mesh:
		hub_mesh=CylinderMesh.new()
		hub_mesh.top_radius=0.171
		hub_mesh.bottom_radius=0.171
		hub_mesh.radial_segments=16
		hub_mesh.height=0.027
		bike_hub=hub_mesh.duplicate()
		bike_hub.height=0.235
	if bike:
		mesh_part(hub,bike_hub,Vector3.ZERO,steel).rotation.z=PI*0.5
		for lug in 5:
			var spoke:=decor_box(hub,Vector3.ZERO,Vector3(0.242,0.31,0.024),trim)
			spoke.rotation.x=PI*lug/5.0
		return
	var side := signf(at.x)
	mesh_part(hub, hub_mesh, Vector3(side * 0.113, 0, 0), steel).rotation.z = PI * 0.5
	for lug in 6:
		var radial := Vector2(0.11, 0.0).rotated(TAU * lug / 6.0)
		decor_box(hub, Vector3(side * 0.129, radial.x, radial.y), Vector3(0.021, 0.037, 0.031), trim)

func finish(tint: Color, metal := 0.0, roughness := 0.8) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.metallic = metal
	mat.roughness = roughness
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat

func box(parent: Node3D, at: Vector3, dimensions: Vector3, paint: Material) -> MeshInstance3D:
	var part := mesh_part(parent, unit_box, at, paint)
	part.scale = dimensions
	return part

# These parts never change independently. Combine identical boxes under the
# same moving parent, so wheel rotation and damage attachments still work.
func decor_box(parent: Node3D, at: Vector3, dimensions: Vector3, paint_mat: Material) -> MeshInstance3D:
	var item := box(parent,at,dimensions,paint_mat)
	static_decor.append(item)
	return item

func batch_static_decor() -> void:
	# Batch all fixed boxes that share a parent and material, including the
	# dashboard and engine bay. Handles must remain separate for damage.
	var pending:Array[Node]=[self]
	while not pending.is_empty():
		var node:Node=pending.pop_back()
		if node is MeshInstance3D and node.mesh==unit_box and not door_handles.values().has(node) and not static_decor.has(node):
			static_decor.append(node)
		for child in node.get_children():pending.append(child)
	var groups: Dictionary = {}
	for item in static_decor:
		var parent := item.get_parent()
		var key := "%d/%d" % [parent.get_instance_id(),item.material_override.get_instance_id()]
		if not groups.has(key):
			groups[key] = []
		groups[key].append(item)
	for group in groups.values():
		if group.size() < 2:
			continue
		var first: MeshInstance3D = group[0]
		var parent := first.get_parent()
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = unit_box
		batch.instance_count = group.size()
		for i in group.size():
			var item: MeshInstance3D = group[i]
			batch.set_instance_transform(i,item.transform)
		var visual := MultiMeshInstance3D.new()
		visual.multimesh = batch
		visual.material_override = first.material_override
		parent.add_child(visual)
		for item: MeshInstance3D in group:
			parent.remove_child(item)
			item.queue_free()
	static_decor.clear()

func optimize_car_shadows() -> void:
	# A single shadow-only body replaces hundreds of tiny shadow casters.
	var pending: Array[Node] = [self]
	while not pending.is_empty():
		var node: Node = pending.pop_back()
		if node is GeometryInstance3D:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.visibility_range_end = 145.0 if bike else CAR_DETAIL_DISTANCE
		for child in node.get_children():
			pending.append(child)
	var shadow := MeshInstance3D.new()
	if bike:
		shadow.mesh = preload("res://motorcycle.gd").shadow_mesh()
	else:
		var proxy := BoxMesh.new()
		proxy.size = Vector3(1.80,1.72,4.04) if truck else Vector3(1.65,1.02,3.85)
		shadow.mesh = proxy
		shadow.position = Vector3(0,1.08,0) if truck else Vector3(0,0.78,0)
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	shadow.visibility_range_end = 100.0
	add_child(shadow)

func limit_occupant_detail(person: Node3D) -> void:
	var pending: Array[Node] = [person]
	while not pending.is_empty():
		var node: Node = pending.pop_back()
		if node is GeometryInstance3D:
			var cap := 145.0 if bike else CAR_DETAIL_DISTANCE
			if node.visibility_range_end == 0.0 or node.visibility_range_end > cap:
				node.visibility_range_end = cap
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for child in node.get_children():
			pending.append(child)

static var distant_batches:Dictionary={}
static var distance_mat:StandardMaterial3D
static var distant_tires:MultiMesh
var distant_parts:Array=[]

func distance_boxes(material:StandardMaterial3D,pieces:Array) -> void:
	for piece in pieces:
		distant_parts.append([Transform3D(Basis.from_scale(piece[1]),piece[0]),material.albedo_color])

var distant_body: MultiMeshInstance3D

func change_livery(color: Color) -> void:
	paint_color = color
	paint.albedo_color = color
	if is_instance_valid(distant_body):
		distant_body.multimesh = distant_body_batch()

func distant_body_batch() -> MultiMesh:
	var key:=Vector3i(style,int(police),paint_color.to_rgba32())
	if not distant_batches.has(key):
		distant_batches[key]=make_distant_body()
	return distant_batches[key]

func build_distance_model() -> void:
	# Two draws per vehicle beyond the detailed mesh range. Reuse the
	# complete batches across spawns of the same model/colour.
	var body := distant_body_batch()
	if not distance_mat:
		distance_mat=finish(Color.WHITE,0.08,0.64)
		distance_mat.vertex_color_use_as_albedo=true
	for batch in [body,distant_tires]:
		var visual:=MultiMeshInstance3D.new()
		if batch == body: distant_body = visual
		visual.multimesh=batch
		visual.material_override=distance_mat
		visual.visibility_range_begin=CAR_DETAIL_DISTANCE
		visual.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(visual)

func make_distant_body() -> MultiMesh:
	var body := finish(paint_color,0.28,0.5)
	var dark := finish(Color("#253039"),0.05,0.8)
	var rubber := finish(Color("#1e2224"))
	var lights := finish(Color("#e8e7d1"))
	if not distant_tires:
		var wheel_mesh:=CylinderMesh.new()
		wheel_mesh.top_radius=0.28
		wheel_mesh.bottom_radius=0.28
		wheel_mesh.height=0.24
		wheel_mesh.radial_segments=10
		distant_tires=MultiMesh.new()
		distant_tires.transform_format=MultiMesh.TRANSFORM_3D
		distant_tires.use_colors=true
		distant_tires.mesh=wheel_mesh
		distant_tires.instance_count=4
		var idx:=0
		for side in [-1,1]:
			for z in [-1.27,1.35]:
				distant_tires.set_instance_transform(idx,Transform3D(Basis(Vector3.FORWARD,PI*0.5),Vector3(side*0.81,0.29,z)))
				distant_tires.set_instance_color(idx,rubber.albedo_color)
				idx+=1
	if truck:
		Truck.distant(self,body,dark,lights)
	else:
		distance_boxes(body, [
			[Vector3(0,0.54,0),Vector3(1.70,0.57,4.14)],
			[Vector3(0,1.35,0.64 if estate else 0.17),Vector3(1.32,0.16,2.64 if estate else 1.72)],
			[Vector3(-0.67,1.08,-0.43),Vector3(0.12,0.54,0.12)],
			[Vector3(0.67,1.08,-0.43),Vector3(0.12,0.54,0.12)],
			[Vector3(-0.67,1.08,0.91),Vector3(0.12,0.54,0.12)],
			[Vector3(0.67,1.08,0.91),Vector3(0.12,0.54,0.12)]])
		distance_boxes(dark, [[Vector3(0,1.08,0.62 if estate else 0.15),Vector3(1.30,0.45,2.62 if estate else 1.70)]])
		distance_boxes(rubber, [[Vector3(0,0.37,-2.11),Vector3(1.68,0.12,0.14)], [Vector3(0,0.37,2.11),Vector3(1.68,0.12,0.14)], [Vector3(0,0.62,-2.09),Vector3(0.9,0.12,0.04)], [Vector3(-0.86,0.56,0),Vector3(0.02,0.055,3.8)], [Vector3(0.86,0.56,0),Vector3(0.02,0.055,3.8)]])
		distance_boxes(lights, [[Vector3(0,0.64,-2.085),Vector3(1.2,0.12,0.04)]])
		var chrome:=finish(Color("#a4aaa8"),0.45,0.45)
		var rear:=finish(Color("#9b2c26"))
		distance_boxes(chrome, [[Vector3(0,0.70,-2.112),Vector3(0.75,0.09,0.02)], [Vector3(-0.86,0.82,0.6),Vector3(0.025,0.035,0.22)], [Vector3(0.86,0.82,0.6),Vector3(0.025,0.035,0.22)], [Vector3(0,0.55,2.13),Vector3(0.32,0.08,0.02)]])
		distance_boxes(rear, [[Vector3(-0.65,0.70,2.10),Vector3(0.32,0.11,0.04)], [Vector3(0.65,0.70,2.10),Vector3(0.32,0.11,0.04)]])
		if police:
			var blue := finish(Color("#285b8c"))
			var red := finish(Color("#cb3733"))
			distance_boxes(blue, [[Vector3(-0.86,0.65,0),Vector3(0.025,0.16,3.0)], [Vector3(0.86,0.65,0),Vector3(0.025,0.16,3.0)], [Vector3(0.20,1.49,0),Vector3(0.34,0.14,0.24)]])
			distance_boxes(red, [[Vector3(-0.20,1.49,0),Vector3(0.34,0.14,0.24)]])

		if style==Style.TAXI:distance_boxes(body,[[Vector3(0,1.528,0.2),Vector3(0.65,0.18,0.25)]])
		if style==Style.SPORT:distance_boxes(dark,[[Vector3(0,1.04,1.86),Vector3(1.63,0.08,0.185)]])
	var batch:=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_colors=true
	batch.mesh=unit_box
	batch.instance_count=distant_parts.size()
	for i in distant_parts.size():
		batch.set_instance_transform(i,distant_parts[i][0])
		batch.set_instance_color(i,distant_parts[i][1])
	distant_parts.clear()
	return batch

func mesh_part(parent: Node3D, mesh: Mesh, at: Vector3, paint: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = paint
	parent.add_child(part)
	part.position = at
	return part
