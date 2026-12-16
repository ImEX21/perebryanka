extends CharacterBody3D

signal offense(victim: Node3D, fatal: bool)
signal hit_by_driver(vehicle: Node3D)
signal vehicle_stolen(vehicle: Node3D)
signal shot_hit(source: Vector3)
signal shot_fired(origin: Vector3, end: Vector3, target: Node3D)
signal hit_confirmed(fatal: bool)

const ImpactEffects = preload("res://impact_effects.gd")
const Recovery = preload("res://character_recovery.gd")
const Ragdoll = preload("res://character_ragdoll.gd")
const KnifeModel = preload("res://knife_model.gd")
const TeenCharacter = preload("res://teen_character.gd")
const Sedan = preload("res://sedan.gd")
const VehicleTraffic = preload("res://vehicle_traffic.gd")
const Food = preload("res://food_catalog.gd")

enum CarPhase { FOOT, WAITING, APPROACHING, ENTERING, DRIVER, EXITING }
const STANDING := 1.72
const CROUCHED := 1.34
const RADIUS := 0.255
const CAMERA_DISTANCE := [3.45, 1.75, 0.08]

const RECOVERY_DURATION := Recovery.DURATION
const KNIFE_REST := Vector3(0.247, -0.237, -0.491)
const FIST_REST := Vector3(0.195, -0.275, -0.425)
const PISTOL_REST := Vector3(0.205, -0.237, -0.455)
const PISTOL_AIM := Vector3(0.011, -0.079, -0.358)
const SHOT_SOUND := preload("res://audio/shot.res")
const PUNCH_SOUND := preload("res://audio/punch.res")
const RELOAD_SOUND := preload("res://audio/reload.res")
const EMPTY_SOUND := preload("res://audio/empty.res")
const MAGAZINE_SIZE := 8
const RELOAD_TIME := 1.21
const HIP_FOV := 75.0
const THREAT_DISTANCE := 30.0
const THREAT_POLL := 0.075

var impact_effects: ImpactEffects
var ragdoll: Ragdoll
var recovery := Recovery.new()
var recovery_age := -1.0
var recovery_low := false
var recovery_retry := 0.0
var last_safe_position := Vector3.ZERO
var low_clearance := CapsuleShape3D.new()
var fall_peak := 0.0
var weapon_selecting := false
enum Weapon { FISTS, KNIFE, PISTOL, RIFLE, GRENADE, RPG, MACHINE_GUN }
var weapon := Weapon.FISTS
var piloted_heli: Node3D
var riding_tram: Node3D
var tram_board_phase := 0
var tram_board_time := 0.0
var tram_door_z := 0.0
var tram_path := PackedVector3Array()
var tram_board_from := Vector3.ZERO
var tram_seat_position := Vector3.ZERO
var tram_local_position := Vector3.ZERO
var tram_seated := 0 # 0 standing, 1 passenger, 2 driver
var tram_driver_hands := false
var tram_door_cooldown := 0.0
var ladder_tram: Node3D
var ladder_age := -1.0
var ladder_from := Vector3.ZERO
var contact_tram: Node3D
var contact_age := -1.0
var contact_local := Vector3.ZERO
var burning_time := 0.0
var burn_start_health := 0
var burn_effect: CPUParticles3D
var health := 100
var medicine := 0
var master_keys := 0
var police_master_keys := 0
var station_basement_keys := 0
var vault_drills := 0
var lockpicks := 0
var gold_key := false
var gold_bars := 0
var seized_drugs := 0
var spare_weapons: Dictionary = {}
const CHAMPAGNE_SCALE := 0.62
const CHAMPAGNE_PLAYER_SPEED := 1.12
const CHAMPAGNE_CAR_SPEED := 1.15
const DRINK_DURATION := 60.0
var drink_left: Dictionary = {}
var helicopter_key_owned := false
var parachute_owned := false
var parachute_open := false
var parachute_model:Node3D
var parachute_pack:Node3D
var helicopter_freefall := false
var water_system:Node3D
var weapon_blocked := false
var food_inventory: Dictionary = {}
var body_weight := 0.0
var healthy_streak := 0
var gym_speed := 0.0
var gym_strength := 0.0
var gym_defense := 0.0
var armor := 0
var armor_plates := 0
var armor_visual:Node3D
var training_locked := false
var gym_outfit := false
var gym_hand_colors:Array[Color]=[]
var belly:MeshInstance3D
var consumable := ""
var consumable_age := -1.0
var consumable_world: Node3D
var consumable_view: Node3D
var last_injury_ms := 0
var money := 10
var bank_account := false
var bank_balance := 0
var interact_shop: Callable
var unlock_time := 0.0
var weapon_inventory := 0b111
var bat_owned:=false
var ak_owned:=false
var deagle_owned:=false
var melee_variant:=0
var rifle_variant:=0
var handgun_variant:=0
var ak_rounds:=0
var deagle_rounds:=0
var grenade_count:=0
var custody_lock := false
@export var hero_name := "Илья"
var armed_world: KnifeModel
var holstered_pistol:KnifeModel
var slung_rifle:Node3D
var rifle_sling:MeshInstance3D
var draw_age := -1.0
var right_weapon_mount:BoneAttachment3D
var left_weapon_mount:BoneAttachment3D
var rude_finger:MeshInstance3D
var armed_view: KnifeModel
var left_fist: KnifeModel
var weapon_sound: AudioStreamPlayer
var handling_sound: AudioStreamPlayer
var hit_sound: AudioStreamPlayer3D
var rounds := MAGAZINE_SIZE
const RIFLE_MAGAZINE_SIZE := 30
const MACHINE_GUN_INTERVAL := 0.075
var pistol_rounds := MAGAZINE_SIZE
var rifle_rounds := 0
var rpg_rounds := 0
var machine_gun_rounds := 0
var rocketgun_owned := false
var rocketgun_selected := false
var rocketgun_rounds := 0
var reload_age := -1.0
var aim_amount := 0.0
var shoulder_side := 1.0
var view_kick := Vector2.ZERO
var kick_hold := 0.0
var threat_probe_left := 0.0
var threat_target: Node3D
var threat_hold := 0.0
var npc_stagger := 0.0
var npc_combo_time := 0.0
enum Attack { SWING, THRUST }
var attack_style := Attack.SWING
var attack_age := -1.0
var attack_contact := false
var next_primary := Attack.SWING
var queued_attack := -1
var camera_mode := 0
var flying := false
var active := false
var crouched := false
var jump_requested := false
var home := Vector3.ZERO
var yaw := 0.0
var pitch := -0.22
var rig: Node3D
var camera_arm: SpringArm3D
var avatar: TeenCharacter
var collider: CollisionShape3D
var capsule := CapsuleShape3D.new()
var overhead_check := CapsuleShape3D.new()
var push_probe := SphereShape3D.new()
var vehicle_traffic: VehicleTraffic
var car: Sedan
var nearby_vehicle: Sedan
var car_phase := CarPhase.FOOT
var car_time := 0.0
var scan_car_in := 0.0
var vehicle_requested := false
var car_door_side := -1.0
var car_from := Vector3.ZERO
var car_walk_points := PackedVector3Array()
var car_stuck_seconds := 0.0
var car_has_driver := false
var car_driver_released := false
var car_exit_velocity := Vector3.ZERO
var camera_manual := 0.0
var mouse_sensitivity := 0.003

func _ready() -> void:
	collider = CollisionShape3D.new()
	capsule.radius = RADIUS
	overhead_check.radius = RADIUS
	overhead_check.height = STANDING
	low_clearance.radius = RADIUS
	low_clearance.height = CROUCHED
	push_probe.radius = 0.34
	collider.shape = capsule
	add_child(collider)
	set_crouched(false)
	floor_snap_length = 0.27
	avatar = TeenCharacter.new()
	add_child(avatar)
	rig = Node3D.new()
	rig.position.y = 1.47
	add_child(rig)
	camera_arm = SpringArm3D.new()
	camera_arm.spring_length = 3.45
	camera_arm.margin = 0.055
	var camera_probe := SphereShape3D.new()
	camera_probe.radius = 0.22
	camera_arm.shape = camera_probe
	camera_arm.collision_mask = 1
	camera_arm.add_excluded_object(get_rid())
	rig.add_child(camera_arm)
	var camera := Camera3D.new()
	camera.near = 0.07
	camera.fov = HIP_FOV
	camera_arm.add_child(camera)
	camera.make_current()
	build_weapon_view(camera)
	build_belly()
	build_armor_visual()
	build_parachute()
	reset_to_home()

func bank_transfer(amount: int, deposit: bool) -> bool:
	if not bank_account or amount <= 0 or health <= 0 or custody_lock:
		return false
	if amount > (money if deposit else bank_balance):
		return false
	var change := amount if deposit else -amount
	money -= change
	bank_balance += change
	return true

func reset_to_home() -> void:
	if is_instance_valid(water_system):water_system.exit_swim(self,false)
	close_parachute()
	helicopter_freefall=false
	clear_electric_state()
	if is_instance_valid(riding_tram):
		riding_tram.exit_player(false)
	if is_instance_valid(piloted_heli):
		piloted_heli.piloted = false
		camera_arm.remove_excluded_object(piloted_heli.get_rid())
		piloted_heli = null
		collider.set_deferred("disabled",false)
		avatar.show()
	if is_instance_valid(car):
		leave_car()
	vehicle_requested = false
	if is_instance_valid(ragdoll):
		clear_ragdoll()
	attack_age = -1.0
	cancel_consumable()
	queued_attack = -1
	cancel_reload()
	clear_pistol_threat()
	npc_stagger = 0.0
	npc_combo_time = 0.0
	reset_weapon_view()
	if recovery_age >= 0.0:
		finish_recovery(false)
	position = home
	last_safe_position = global_position
	fall_peak = home.y
	velocity = Vector3.ZERO
	flying = false
	jump_requested = false
	set_crouched(false)
	view_kick = Vector2.ZERO
	kick_hold = 0.0
	yaw = 0.0
	pitch = -0.22
	avatar.rotation.y = 0.0
	rig.position = Vector3.UP * 1.47
	orient_camera()

func orient_camera() -> void:
	rig.rotation.y = yaw + view_kick.x
	camera_arm.rotation.x = clampf(pitch + view_kick.y, -1.47, 1.20)

func kick_camera() -> void:
	if weapon != Weapon.RIFLE and weapon != Weapon.MACHINE_GUN:
		return
	var heavy := weapon == Weapon.MACHINE_GUN
	var lift := 0.021 if heavy else (0.009 if rifle_variant == 1 else 0.007)
	var kick := lift * (0.78 if crouched else 1.0)
	view_kick.y = minf(view_kick.y + kick, 0.12 if heavy else 0.043)
	view_kick.x = clampf(view_kick.x + randf_range(-kick, kick) * 0.36, -0.024, 0.024)
	kick_hold = 0.06
	orient_camera()

func recover_camera(delta: float) -> void:
	if view_kick == Vector2.ZERO:
		return
	kick_hold = maxf(0.0, kick_hold - delta)
	if kick_hold > 0.0: return
	view_kick *= exp(-delta * 7.5)
	if view_kick.length_squared() < 0.00000001:
		view_kick = Vector2.ZERO
	orient_camera()

func set_crouched(value: bool) -> void:
	crouched = value
	capsule.height = CROUCHED if crouched else STANDING
	collider.position.y = capsule.height * 0.5

func can_stand() -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = overhead_check
	query.transform = Transform3D(Basis.IDENTITY, global_position + Vector3.UP * (STANDING * 0.5 + 0.025))
	query.exclude = [get_rid()]
	query.collision_mask = collision_mask & (3 | 8 | 16)
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()

func _input(event: InputEvent) -> void:
	if event is InputEventMouse and Input.is_action_pressed("inspect_map"): return
	if not active or custody_lock or weapon_selecting or training_locked or ladder_age>=0.0 or contact_age>=0.0:
		return
	if consumable_age>=0.0 and not event is InputEventMouseMotion:
		return
	if event.is_pressed() and not event.is_echo():
		if car_phase==CarPhase.DRIVER and event.is_action_pressed("secondary"):
			if is_instance_valid(car):
				yaw=car.rotation.y+PI*0.5
				camera_manual=1.2
				orient_camera()
			return
		if event.is_action_pressed("attack"):
			if car_phase==CarPhase.DRIVER and (weapon!=Weapon.PISTOL or not Input.is_action_pressed("secondary")):return
			if weapon == Weapon.FISTS:
				begin_attack(Attack.SWING)
			elif begin_attack(next_primary) and weapon not in [Weapon.PISTOL, Weapon.RIFLE, Weapon.RPG, Weapon.MACHINE_GUN]:
				next_primary = Attack.THRUST if next_primary == Attack.SWING else Attack.SWING
		elif event.is_action_pressed("secondary") and weapon not in [Weapon.PISTOL, Weapon.RIFLE, Weapon.RPG, Weapon.MACHINE_GUN]:
			begin_attack(Attack.THRUST)
	if event is InputEventMouseMotion:
		camera_manual = 1.2
		yaw -= event.relative.x * mouse_sensitivity
		if car_phase==CarPhase.DRIVER and is_instance_valid(car) and Input.is_action_pressed("secondary"):
			var window_yaw:float=car.rotation.y+PI*0.5
			yaw=window_yaw+clampf(angle_difference(window_yaw,yaw),-1.10,1.10)
		pitch = clampf(pitch - event.relative.y * mouse_sensitivity, -1.47, 1.15)
		orient_camera()
	if event.is_pressed() and not event.is_echo():
		if event.is_action_pressed("tram_doors"):
				if is_instance_valid(riding_tram) and tram_seated==2 and riding_tram.speed<0.7:
					riding_tram.manual_doors_open=not riding_tram.manual_doors_open
		elif event.is_action_pressed("interact"):
				if not flying and car_phase == CarPhase.FOOT and interact_shop.is_valid() and interact_shop.call():
					return
				vehicle_requested = true
		elif event.is_action_pressed("fly"):
				if is_instance_valid(riding_tram) or car_phase >= CarPhase.APPROACHING or is_instance_valid(ragdoll) or recovery_age >= 0.0:
					return
				flying = not flying
				velocity = Vector3.ZERO
				jump_requested = false
				attack_age = -1.0
				queued_attack = -1
				cancel_reload()
				reset_weapon_view()
		elif event.is_action_pressed("shoulder"):
			if car_phase == CarPhase.FOOT and camera_mode != 2 and not flying and not is_instance_valid(piloted_heli):
				shoulder_side = -shoulder_side
		elif event.is_action_pressed("camera"):
				camera_mode = (camera_mode + 1) % CAMERA_DISTANCE.size()
		elif event.is_action_pressed("reload"):
				begin_reload()
		elif event.is_action_pressed("home"):
				reset_to_home()
		elif event.is_action_pressed("jump"):
			if try_open_parachute():return
			jump_requested = car_phase < CarPhase.APPROACHING and not flying and not is_instance_valid(ragdoll) and recovery_age < 0.0

func _physics_process(delta: float) -> void:
	if custody_lock and health<=0 and is_instance_valid(ragdoll):
		global_position=ragdoll.center()-Vector3.UP*0.29
		ragdoll.follow_skeleton(delta)
		update_camera(delta)
		return
	if not active or custody_lock:
		clear_pistol_threat()
		return
	update_drinks(delta / Engine.time_scale)
	var tempo := champagne_tempo()
	recover_camera(delta * tempo)
	if burning_time > 0.0:
		burning_time=maxf(0.0,burning_time-delta)
		health=mini(health,maxi(0,ceili(float(burn_start_health)*burning_time/3.0)))
	if ladder_age >= 0.0:
		update_ladder(delta)
		return
	if contact_age >= 0.0:
		update_electric_contact(delta)
		return
	if training_locked:
		velocity=Vector3.ZERO
		update_camera(delta)
		return
	tram_door_cooldown = maxf(0.0, tram_door_cooldown - delta)
	if is_instance_valid(riding_tram):
		update_tram_boarding(delta)
		return
	if is_instance_valid(piloted_heli):
		global_position = piloted_heli.global_position+Vector3.UP*1.5
		velocity = Vector3.ZERO
		update_camera(delta)
		camera_arm.spring_length = move_toward(camera_arm.spring_length,11.0,delta*15.0)
		avatar.visible = false
		armed_view.visible = false
		armed_world.visible = false
		return
	if is_instance_valid(water_system) and water_system.update_player(self,delta):
		clear_pistol_threat()
		return
	if update_vehicle(delta):
		clear_pistol_threat()
		return
	if is_instance_valid(ragdoll):
		clear_pistol_threat()
		update_fall(delta)
		return
	if recovery_age >= 0.0:
		clear_pistol_threat()
		update_recovery(delta)
		return
	npc_stagger = maxf(0.0, npc_stagger - delta)
	npc_combo_time = maxf(0.0, npc_combo_time - delta)
	aim_amount = move_toward(aim_amount, float(aiming_pistol()), delta * 6.5)
	var horizontal := float(Input.is_action_pressed("move_right")) - float(Input.is_action_pressed("move_left"))
	var forward := float(Input.is_action_pressed("move_back")) - float(Input.is_action_pressed("move_forward"))
	var right := rig.global_basis.x
	var heading := camera_arm.global_basis.z if flying else rig.global_basis.z
	var direction := (right * horizontal + heading * forward).limit_length()
	var fast := Input.is_action_pressed("run")
	var lower := Input.is_action_pressed("crouch")
	if not flying and lower and not crouched and is_on_floor():
		set_crouched(true)
	elif crouched and (flying or not lower) and can_stand():
		set_crouched(false)
	var running := fast and not crouched and not flying and not aiming_pistol()
	update_body_shape(delta)
	if flying or is_on_floor():
		fall_peak = position.y
		if not flying and not crouched:
			last_safe_position = global_position
	else:
		fall_peak = maxf(fall_peak, position.y)
		if fall_peak - position.y > 3.6 and velocity.y < -10.8 and not parachute_open and not (parachute_owned and parachute_clearance()):
			begin_fall()
			return
	if flying:
		var lift := float(Input.is_action_pressed("jump")) - float(lower)
		direction.y += lift
		velocity = direction.limit_length() * (85.0 if fast else 26.0)
	else:
		var speed := movement_speed(running,crouched) * tempo * lerpf(1.0, 0.56, aim_amount)
		if npc_stagger > 0.0:
			speed *= 0.43
		var acceleration := (27.0 if is_on_floor() else 10.0) * delta * tempo * tempo
		velocity.x = move_toward(velocity.x, direction.x * speed, acceleration)
		velocity.z = move_toward(velocity.z, direction.z * speed, acceleration)
		if not is_on_floor():
			velocity.y -= 21.0 * delta
			if parachute_open:
				velocity.y=maxf(velocity.y,-3.3)
				fall_peak=position.y
		elif jump_requested and not crouched:
			velocity.y = jump_speed()
		elif parachute_open and not parachute_clearance():
			close_parachute()
			helicopter_freefall=false
	jump_requested = false
	if attack_age >= 0.0 or aiming_pistol():
		avatar.rotation.y = lerp_angle(avatar.rotation.y, yaw, minf(19.0 * delta, 1.0))
	elif Vector2(direction.x, direction.z).length_squared() > 0.01:
		avatar.rotation.y = lerp_angle(avatar.rotation.y, atan2(-direction.x, -direction.z), minf(12.0 * delta, 1.0))
	if not flying and direction.length_squared() > 0.01:
		push_bodies(direction, 1.0 if running else (0.24 if crouched else 0.58), delta)
		var tram_system := get_parent().get_node_or_null("TramSystem")
		if tram_door_cooldown <= 0.0 and is_instance_valid(tram_system) and tram_system.try_walk_in(self, direction):
			return
	if not flying and is_on_floor() and velocity.y<=0.0:
		step_up_small_obstacle(Vector3(velocity.x,0,velocity.z)*delta)
	move_and_slide()
	constrain_to_map()
	var movement := get_real_velocity()
	var ground_speed := Vector2(movement.x, movement.z).length()
	# World displacement includes the moving platform underneath the player.
	# The walking pose must reflect the player's own input and motion.
	if is_on_floor() and not flying:
		ground_speed = minf(ground_speed, Vector2(velocity.x,velocity.z).length())
		if direction.length_squared() < 0.01:
			ground_speed = 0.0
	if running and healthy_streak>0 and ground_speed>3.5 and is_on_floor():
		body_weight=maxf(0.0,body_weight-delta*0.035*minf(healthy_streak,3))
	avatar.animate(ground_speed / tempo, running, crouched, not is_on_floor(), flying, velocity.y, delta * tempo)
	if helicopter_freefall and not is_on_floor() and not parachute_open:
		avatar.action_joint("spine",Vector3(-0.45,0,0),0.8)
		for side in [-1,1]:
			var key: String = "_l" if side<0 else "_r"
			avatar.action_joint("upper_arm"+key,Vector3(0.35,0,side*1.18),0.9)
			avatar.action_joint("thigh"+key,Vector3(0.3,0,side*0.13),0.8)
	elif parachute_open:
		avatar.action_joint("spine",Vector3(-0.12,0,0),0.8)
		for side in [-1,1]:
			var key: String = "_l" if side<0 else "_r"
			avatar.action_joint("upper_arm"+key,Vector3(2.45,0,side*0.25),1.0)
			avatar.action_joint("forearm"+key,Vector3(0.35,0,0),1.0)
			avatar.action_joint("thigh"+key,Vector3(0.34,0,side*0.10),0.85)
	if helicopter_freefall and is_on_floor():helicopter_freefall=false
	update_weapon_draw(delta * tempo)
	if weapon != Weapon.FISTS and not flying and not hands_busy():
		pose_held_item(ground_speed)
	if npc_stagger > 0.0:
		avatar.action_joint("spine", Vector3(0.26, -0.23, 0.16), minf(npc_stagger * 5.0, 1.0))
	if not hands_busy():
		update_reload(delta * tempo)
		update_attack(delta * tempo)
	if weapon in [Weapon.RIFLE,Weapon.MACHINE_GUN] and not weapon_selecting and attack_age < 0.0 and Input.is_action_pressed("attack") and rounds > 0:
		begin_attack()
	update_camera(delta)
	update_consumable(delta)
	update_pistol_threat(delta)
	if position.y < -8.0 or absf(position.x) > 2400.0 or absf(position.z) > 2400.0:
		reset_to_home()
	if position.y > 850.0:
		position.y = 850.0

func start_tram_ladder(tram:Node3D) -> void:
	ladder_tram=tram
	ladder_from=tram.to_local(global_position)
	ladder_age=0.0
	velocity=Vector3.ZERO
	jump_requested=false
	collider.set_deferred("disabled",true)

func update_ladder(delta:float) -> void:
	if not is_instance_valid(ladder_tram) or ladder_tram.derailed or custody_lock:
		ladder_age=-1.0
		ladder_tram=null
		collider.set_deferred("disabled",false)
		return
	ladder_age+=delta
	var t:=clampf(ladder_age/3.5,0.0,1.0)
	# Stay behind the end wall until both feet have cleared the roof.
	var bottom:=Vector3(0.73,0.15,5.67)
	var crest:=Vector3(0.73,3.56,5.67)
	var top:=Vector3(0.73,3.40,4.70)
	var local:Vector3
	if t<0.14:
		local=ladder_from.lerp(bottom,smoothstep(0.0,0.14,t))
	elif t<0.82:
		local=bottom.lerp(crest,smoothstep(0.14,0.82,t))
	else:
		local=crest.lerp(top,smoothstep(0.82,1.0,t))
	global_position=ladder_tram.to_global(local)
	avatar.rotation.y=ladder_tram.rotation.y
	avatar.animate(0,false,false,false,false,0.0,delta)
	var climb:=smoothstep(0.04,0.17,t)*(1.0-smoothstep(0.83,1.0,t))
	var cycle:=sin(clampf((t-0.14)/0.68,0.0,1.0)*TAU*3.0)
	for side in [-1,1]:
		var key: String = "_l" if side<0 else "_r"
		var step:float=cycle*float(side)
		# Positive shoulder pitch reaches towards the ladder in front of the player.
		avatar.action_joint("upper_arm"+key,Vector3(2.10+step*0.25,0,float(side)*0.10),climb)
		avatar.action_joint("forearm"+key,Vector3(0.36-step*0.13,0,0),climb)
		avatar.action_joint("thigh"+key,Vector3(0.45+step*0.30,0,float(side)*0.04),climb)
		avatar.action_joint("shin"+key,Vector3(-0.75-maxf(0.0,step)*0.40,0,0),climb)
		avatar.action_joint("foot"+key,Vector3(0.22,0,0),climb)
	var mount:=smoothstep(0.80,0.90,t)*(1.0-smoothstep(0.94,1.0,t))
	avatar.action_joint("spine",Vector3(-0.30,0,0),mount)
	avatar.action_joint("thigh_l",Vector3(0.85,0,0),mount)
	avatar.action_joint("shin_l",Vector3(-1.25,0,0),mount)
	update_camera(delta)
	if t>=1.0:
		ladder_age=-1.0
		ladder_tram=null
		collider.set_deferred("disabled",false)
		fall_peak=position.y

func start_electric_contact(tram:Node3D) -> void:
	contact_tram=tram
	contact_local=tram.to_local(global_position)
	contact_age=0.0
	velocity=Vector3.ZERO

func update_electric_contact(delta:float) -> void:
	if not is_instance_valid(contact_tram) or contact_tram.derailed or custody_lock:
		if is_instance_valid(contact_tram) and is_instance_valid(contact_tram.pantograph):
			contact_tram.pantograph.rotation.x=0.0
		contact_age=-1.0
		contact_tram=null
		return
	contact_age+=delta
	var t:=clampf(contact_age/2.0,0.0,1.0)
	var flat:=Vector2(contact_local.x,contact_local.z)
	var destination:=flat.normalized()*minf(flat.length(),0.68)
	var local:=contact_local
	var approach:=smoothstep(0.0,0.30,t)
	local.x=lerpf(contact_local.x,destination.x,approach)
	local.z=lerpf(contact_local.z,destination.y,approach)
	global_position=contact_tram.to_global(local)
	var towards:=contact_tram.to_global(Vector3(0,local.y,0))-global_position
	if towards.length_squared()>0.01:
		avatar.rotation.y=lerp_angle(avatar.rotation.y,atan2(-towards.x,-towards.z),minf(delta*8.0,1.0))
	velocity=Vector3.ZERO
	avatar.animate(1.0*(1.0-smoothstep(0.20,0.32,t)),false,false,false,false,0,delta)
	var reach:=smoothstep(0.24,0.43,t)*(1.0-smoothstep(0.82,1.0,t))
	var pull:=smoothstep(0.44,0.63,t)*(1.0-smoothstep(0.70,0.86,t))
	avatar.action_joint("spine",Vector3(-0.18+0.20*pull,0,0),reach)
	avatar.action_joint("upper_arm_r",Vector3(1.85-0.55*pull,0,0.10),reach)
	avatar.action_joint("forearm_r",Vector3(0.25+0.50*pull,0,0),reach)
	if is_instance_valid(contact_tram.pantograph):
		contact_tram.pantograph.rotation.x=-0.26*pull
	update_camera(delta)
	if t<1.0:return
	var tram:=contact_tram
	if is_instance_valid(tram.pantograph):tram.pantograph.rotation.x=0.0
	contact_age=-1.0
	contact_tram=null
	make_electric_sparks(tram)
	if randi_range(0,1)==0:
		burning_time=3.0
		burn_start_health=health
		burn_effect=make_fire_effect()
		velocity=tram.global_basis.z*3.0+Vector3.UP*2.0
		begin_fall()

func make_electric_sparks(tram:Node3D) -> void:
	var sparks:=CPUParticles3D.new()
	sparks.amount=90
	sparks.lifetime=0.8
	sparks.one_shot=true
	sparks.explosiveness=1.0
	sparks.local_coords=false
	sparks.position=Vector3(0,4.15,0)
	sparks.direction=Vector3.UP
	sparks.spread=100.0
	sparks.gravity=Vector3(0,-9,0)
	sparks.initial_velocity_min=3.0
	sparks.initial_velocity_max=8.0
	var mesh:=SphereMesh.new()
	mesh.radius=0.035
	mesh.height=0.07
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color=Color("#ffe79a")
	mat.emission_enabled=true
	mat.emission=Color("#ffaf33")
	mat.emission_energy_multiplier=3.0
	mesh.material=mat
	sparks.mesh=mesh
	tram.add_child(sparks)
	sparks.emitting=true
	get_tree().create_timer(1.5).timeout.connect(func():
		if is_instance_valid(sparks): sparks.queue_free())

func make_fire_effect() -> CPUParticles3D:
	var flame:=CPUParticles3D.new()
	flame.amount=45
	flame.lifetime=0.7
	flame.local_coords=false
	flame.position=Vector3(0,0.75,0)
	flame.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
	flame.emission_box_extents=Vector3(0.28,0.65,0.20)
	flame.direction=Vector3.UP
	flame.spread=22.0
	flame.gravity=Vector3(0,1.5,0)
	flame.initial_velocity_min=0.6
	flame.initial_velocity_max=2.3
	flame.scale_amount_min=0.5
	flame.scale_amount_max=1.3
	var mesh:=SphereMesh.new()
	mesh.radius=0.13
	mesh.height=0.26
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo=true
	mat.emission_enabled=true
	mat.emission=Color("#e84a0a")
	mesh.material=mat
	flame.mesh=mesh
	var colors:=Gradient.new()
	colors.colors=PackedColorArray([Color("#fff18e"),Color("#ed4d10"),Color(0.2,0.12,0.08,0)])
	colors.offsets=PackedFloat32Array([0.0,0.55,1.0])
	flame.color_ramp=colors
	add_child(flame)
	flame.emitting=true
	return flame

func clear_electric_state() -> void:
	if is_instance_valid(contact_tram) and is_instance_valid(contact_tram.pantograph):
		contact_tram.pantograph.rotation.x=0.0
	ladder_age=-1.0
	ladder_tram=null
	contact_age=-1.0
	contact_tram=null
	burning_time=0.0
	if is_instance_valid(burn_effect):burn_effect.queue_free()
	burn_effect=null
	if is_instance_valid(collider):collider.set_deferred("disabled",false)

func build_parachute() -> void:
	var attachment:=BoneAttachment3D.new()
	attachment.bone_name="spine"
	avatar.skeleton.add_child(attachment)
	parachute_pack=Node3D.new()
	attachment.add_child(parachute_pack)
	var pack:=MeshInstance3D.new()
	var pack_shape:=BoxMesh.new()
	pack_shape.size=Vector3(0.36,0.46,0.18)
	pack.mesh=pack_shape
	pack.position=Vector3(0,0.13,0.16)
	var pack_material:=StandardMaterial3D.new()
	pack_material.albedo_color=Color("#52624f")
	pack.material_override=pack_material
	parachute_pack.add_child(pack)
	for side in [-1,1]:
		var strap:=MeshInstance3D.new()
		var strip:=BoxMesh.new()
		strip.size=Vector3(0.045,0.42,0.02)
		strap.mesh=strip
		strap.position=Vector3(side*0.12,0.13,0.26)
		var strap_material:=StandardMaterial3D.new()
		strap_material.albedo_color=Color("#252f29")
		strap.material_override=strap_material
		parachute_pack.add_child(strap)
	parachute_pack.visible=parachute_owned
	parachute_model=Node3D.new()
	parachute_model.name="Parachute"
	add_child(parachute_model)
	var canopy:=MeshInstance3D.new()
	var sphere:=SphereMesh.new()
	sphere.radius=1.35
	sphere.height=2.7
	sphere.radial_segments=24
	sphere.rings=12
	canopy.mesh=sphere
	canopy.scale=Vector3(1,0.22,1)
	canopy.position=Vector3(0,3.35,0)
	var fabric:=StandardMaterial3D.new()
	fabric.albedo_color=Color("#d9b866")
	fabric.roughness=0.95
	canopy.material_override=fabric
	parachute_model.add_child(canopy)
	var cords:=ImmediateMesh.new()
	cords.surface_begin(Mesh.PRIMITIVE_LINES)
	for x in [-1.0,1.0]:
		for z in [-1.0,1.0]:
			cords.surface_add_vertex(Vector3(x*0.18,1.28,z*0.12))
			cords.surface_add_vertex(Vector3(x*0.85,3.28,z*0.65))
	cords.surface_end()
	var ropes:=MeshInstance3D.new()
	ropes.mesh=cords
	var rope_material:=StandardMaterial3D.new()
	rope_material.albedo_color=Color("#e9dfc9")
	ropes.material_override=rope_material
	parachute_model.add_child(ropes)
	parachute_model.hide()

func constrain_to_map() -> void:
	var world:=get_parent()
	if is_instance_valid(world.services.current_room):return
	var at:=global_position
	var bounds=preload("res://map_bounds.gd")
	var x:=clampf(at.x,bounds.MIN_X+1.0,bounds.MAX_X-1.0)
	var z:=clampf(at.z,bounds.MIN_Z+1.0,bounds.MAX_Z-1.0)
	if x!=at.x:velocity.x=0.0
	if z!=at.z:velocity.z=0.0
	if x!=at.x or z!=at.z:global_position=Vector3(x,at.y,z)

func parachute_clearance() -> bool:
	var query:=PhysicsRayQueryParameters3D.create(global_position,global_position-Vector3.UP*8.0,1|8,[get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func try_open_parachute() -> bool:
	if not parachute_owned or parachute_open or flying or car_phase!=CarPhase.FOOT or is_instance_valid(piloted_heli) or is_instance_valid(riding_tram) or is_instance_valid(ragdoll) or not parachute_clearance():return false
	parachute_owned=false
	if is_instance_valid(parachute_pack):parachute_pack.hide()
	parachute_open=true
	parachute_model.show()
	velocity.y=maxf(velocity.y,-3.3)
	fall_peak=position.y
	return true

func close_parachute() -> void:
	parachute_open=false
	if is_instance_valid(parachute_model):parachute_model.hide()

func update_camera(delta: float) -> void:
	if weapon==Weapon.RPG:
		for held in [armed_world,armed_view]:
			if is_instance_valid(held.launcher):held.launcher.show_round(rounds>0)
	var falling := is_instance_valid(ragdoll) or recovery_age >= 0.0
	var close := camera_mode == 2 and not falling
	var eye_height := (1.18 if crouched else 1.56) if close else (1.12 if crouched else 1.47)
	var lower := lerpf(0.64, eye_height, smoothstep(0.52, RECOVERY_DURATION, recovery_age)) if recovery_age >= 0.0 else 0.64
	var zoom := aim_amount if not falling else 0.0
	var armed := weapon in [Weapon.PISTOL, Weapon.RIFLE, Weapon.RPG, Weapon.MACHINE_GUN]
	var shoulder := lerpf(0.27 if armed else 0.14, 0.46, zoom) if not close and not falling and not flying and not is_instance_valid(riding_tram) else 0.0
	var offset := rig.basis.x * (shoulder_side * shoulder)
	rig.position = rig.position.lerp(Vector3.UP * (lower if falling else eye_height) + offset, 1.0 - exp(-10.0 * delta))
	var distance: float = CAMERA_DISTANCE[camera_mode]
	camera_arm.spring_length = move_toward(camera_arm.spring_length, 2.85 if falling else lerpf(distance, distance * 0.65, zoom), delta * 9.0)
	var camera := camera_arm.get_child(0) as Camera3D
	camera.fov = lerpf(HIP_FOV, 61.0, zoom)
	avatar.visible = falling or camera_arm.get_hit_length() >= 0.56
	if is_instance_valid(riding_tram) and tram_board_phase>=2: avatar.visible=not close
	var can_hold := not flying and not falling and not hands_busy() and car_phase < CarPhase.APPROACHING
	armed_world.visible = can_hold and consumable_age < 0 and avatar.visible and (weapon != Weapon.FISTS or attack_age >= 0.0)
	avatar.show_open_right_hand(not armed_world.visible)
	armed_view.visible = can_hold and close and not avatar.visible
	left_fist.visible = armed_view.visible and consumable_age < 0 and (weapon == Weapon.FISTS or reload_age >= 0.0 or (is_long_gun() and (draw_age < 0 or draw_age > 0.29)))
	armed_view.update_view_arm()
	left_fist.update_view_arm()

func step_up_small_obstacle(motion:Vector3) -> void:
	if motion.length_squared()<0.00001 or not test_move(global_transform,motion):return
	var height:=0.30
	var above:=global_transform.translated(Vector3.UP*height)
	if test_move(global_transform,Vector3.UP*height) or test_move(above,motion):return
	var ahead:=global_position+motion.normalized()*(RADIUS+0.12)+motion
	var query:=PhysicsRayQueryParameters3D.create(ahead+Vector3.UP*height,ahead-Vector3.UP*0.04,collision_mask,[get_rid()])
	var hit:=get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or hit.normal.y<0.7:return
	var rise:float=hit.position.y-global_position.y
	if rise>0.025 and rise<=0.27:
		move_and_collide(Vector3.UP*(rise+0.025))

func update_tram_boarding(delta:float) -> void:
	var tram = riding_tram
	var cabin:Node3D = tram.cabin_body()
	tram_board_time += delta
	if tram_board_phase==4:
		if is_instance_valid(tram.player_cabin_ragdoll):
			global_position=tram.player_cabin_ragdoll.center()-Vector3.UP*0.8
		update_camera(delta)
		avatar.visible=camera_mode!=2
		armed_world.visible=false
		armed_view.visible=false
		left_fist.visible=false
		return
	if tram_board_phase == 1:
		if tram_path.is_empty():
			tram.exit_player(false)
			return
		var target:Vector3 = tram.to_global(tram_path[0])
		var offset := target-global_position
		offset.y = 0.0
		if offset.length()<0.20:
			tram_path.remove_at(0)
			if tram_path.is_empty():
				tram_board_phase=2
				tram_board_time=0.0
				tram_board_from=tram.to_local(global_position)
				tram_seat_position=Vector3(0,0.84,tram_door_z)
				collider.set_deferred("disabled",true)
				velocity=Vector3.ZERO
		else:
			var motion:=offset.limit_length(2.6*delta)/delta
			velocity.x=motion.x
			velocity.z=motion.z
			velocity.y-=22.0*delta
			avatar.rotation.y=lerp_angle(avatar.rotation.y,atan2(-motion.x,-motion.z),minf(delta*10.0,1.0))
			move_and_slide()
			avatar.animate(Vector2(get_real_velocity().x,get_real_velocity().z).length(),false,false,not is_on_floor(),false,velocity.y,delta)
		if tram_board_time>8.0:
			tram.exit_player(false)
	elif tram_board_phase == 2:
		var fraction:=clampf(tram_board_time/2.0,0.0,1.0)
		var entrance:=Vector3(0.38,0.80,tram_door_z)
		var local:Vector3
		if fraction<0.45:
			local=tram_board_from.lerp(entrance,smoothstep(0.0,0.45,fraction))
		else:
			local=entrance.lerp(tram_seat_position,smoothstep(0.45,0.95,fraction))
		global_position=tram.to_global(local)
		avatar.rotation.y=tram.rotation.y+lerpf(-PI*0.5,0.0,smoothstep(0.45,1.0,fraction))
		avatar.animate(1.0 if fraction<0.9 else 0.0,false,false,false,false,0.0,delta)
		if fraction>=1.0:
			tram_board_phase=3
			tram.boarding_hero=null
			tram_local_position=tram_seat_position
			tram_seated=0
	else:
		if tram_seated==0:
			var input:=Vector2(float(Input.is_action_pressed("move_right"))-float(Input.is_action_pressed("move_left")),float(Input.is_action_pressed("move_back"))-float(Input.is_action_pressed("move_forward"))).limit_length(1.0)
			var basis:=Basis(Vector3.UP,yaw)
			var world_direction:=basis.x*input.x+basis.z*input.y
			var local_direction:Vector3=cabin.global_basis.inverse()*world_direction
			if tram.doors_open and absf(tram.speed)<0.7 and tram_door_cooldown<=0.0 and tram.is_near_door(tram_local_position) and local_direction.x>0.35:
				tram.exit_player(false)
				return
			var pace:=7.4 if Input.is_action_pressed("run") else 4.1
			tram_local_position=tram.resolve_cabin_motion(tram_local_position,local_direction*delta*pace)
			if world_direction.length_squared()>0.01:
				avatar.rotation.y=lerp_angle(avatar.rotation.y,atan2(-world_direction.x,-world_direction.z),minf(delta*10.0,1.0))
			avatar.animate(input.length()*pace,pace>5.0,false,false,false,0.0,delta)
		else:
			tram_local_position=tram_seat_position
			avatar.rotation.y=cabin.rotation.y if tram_seated==2 else cabin.rotation.y+(-PI*0.5 if tram_seat_position.x<0 else PI*0.5)
			if tram_seated==2:tram.player_driving=true
			if tram_seated==2:avatar.vehicle_pose(1.0,0,0)
			else:tram.pose_passenger(avatar)
		global_position=cabin.to_global(tram_local_position)
		velocity=Vector3.ZERO
	if can_use_tram_weapon():
		update_weapon_draw(delta * champagne_tempo())
		if weapon!=Weapon.FISTS:pose_held_item(0.0)
		update_reload(delta * champagne_tempo())
		update_attack(delta * champagne_tempo())
		if weapon in [Weapon.RIFLE,Weapon.MACHINE_GUN] and not weapon_selecting and attack_age<0.0 and Input.is_action_pressed("attack") and rounds>0:
			begin_attack()
		update_pistol_threat(delta)
	update_camera(delta)
	if can_use_tram_weapon():update_consumable(delta)
	if tram_board_phase>=2:
		if tram_seated==2 and camera_mode!=2:
			camera_arm.spring_length=move_toward(camera_arm.spring_length,9.0,delta*15.0)
	var driving_first_person:=tram_board_phase==3 and tram_seated==2 and camera_mode==2
	if driving_first_person:
		tram_driver_hands=true
		armed_view.set_item(false,false,false)
		armed_view.grenade.hide()
		armed_view.position=Vector3(0.20,-0.27,-0.49)
		left_fist.position=Vector3(-0.20,-0.27,-0.49)
		armed_view.rotation=Vector3(0.25,0,0)
		left_fist.rotation=Vector3(0.25,0,0)
		armed_view.show()
		left_fist.show()
		armed_world.hide()
		armed_view.update_view_arm()
		left_fist.update_view_arm()
	elif tram_driver_hands:
		tram_driver_hands=false
		armed_view.set_item(weapon==Weapon.KNIFE,weapon==Weapon.PISTOL,is_long_gun())
		reset_weapon_view()
	if not can_use_tram_weapon() and not driving_first_person:
		armed_view.visible=false
		armed_world.visible=false
		left_fist.visible=false

func can_use_tram_weapon() -> bool:
	return is_instance_valid(riding_tram) and tram_board_phase==3 and tram_seated!=2

func build_weapon_view(camera: Camera3D) -> void:
	var hip:=BoneAttachment3D.new()
	hip.bone_name="hips"
	avatar.skeleton.add_child(hip)
	holstered_pistol=KnifeModel.new()
	holstered_pistol.skin=avatar.materials["skin"]
	hip.add_child(holstered_pistol)
	# Muzzle down along the hip, with the grip above the pocket.
	holstered_pistol.position=Vector3(0.145,0.01,0.035)
	holstered_pistol.rotation=Vector3(-PI*0.5,0.0,0.0)
	for child in holstered_pistol.get_children():
		if child is MeshInstance3D:child.hide()
	holstered_pistol.set_item(false,true,false)
	var back:=BoneAttachment3D.new()
	back.bone_name="spine"
	avatar.skeleton.add_child(back)
	slung_rifle=preload("res://rifle_model.gd").new()
	back.add_child(slung_rifle)
	slung_rifle.position=Vector3(0.03,0.10,0.16)
	slung_rifle.rotation=Vector3(-1.35,0,0.38)
	var sling:=MeshInstance3D.new()
	rifle_sling=sling
	var strap:=BoxMesh.new()
	strap.size=Vector3(0.028,0.48,0.012)
	sling.mesh=strap
	var strap_mat:=StandardMaterial3D.new()
	strap_mat.albedo_color=Color("#242b27")
	sling.material_override=strap_mat
	back.add_child(sling)
	sling.position=Vector3(0,0.10,0.125)
	sling.rotation.z=-0.42
	var hand_mount := BoneAttachment3D.new()
	hand_mount.bone_name = "hand_r"
	avatar.skeleton.add_child(hand_mount)
	right_weapon_mount=hand_mount
	left_weapon_mount=BoneAttachment3D.new()
	left_weapon_mount.bone_name="hand_l"
	avatar.skeleton.add_child(left_weapon_mount)
	rude_finger=MeshInstance3D.new()
	var finger:=BoxMesh.new()
	finger.size=Vector3(0.022,0.12,0.025)
	rude_finger.mesh=finger
	rude_finger.material_override=avatar.materials["skin"]
	rude_finger.position=Vector3(0,0.075,0)
	left_weapon_mount.add_child(rude_finger)
	rude_finger.hide()
	armed_world = KnifeModel.new()
	armed_world.skin = avatar.materials["skin"]
	hand_mount.add_child(armed_world)
	consumable_world=make_consumable_prop(hand_mount)
	armed_world.hide()
	armed_view = make_view_hand(camera, false)
	consumable_view=make_consumable_prop(armed_view)
	left_fist = make_view_hand(camera, true)
	weapon_sound = AudioStreamPlayer.new()
	weapon_sound.stream = SHOT_SOUND
	weapon_sound.volume_db = -5.0
	add_child(weapon_sound)
	handling_sound = AudioStreamPlayer.new()
	handling_sound.volume_db = -9.0
	add_child(handling_sound)
	hit_sound = AudioStreamPlayer3D.new()
	hit_sound.unit_size = 8.0
	hit_sound.max_distance = 24.0
	hit_sound.stream = PUNCH_SOUND
	hit_sound.volume_db = -9.0
	add_child(hit_sound)
	equip(Weapon.FISTS)

func make_view_hand(camera: Camera3D, left: bool) -> KnifeModel:
	var hand := KnifeModel.new()
	hand.skin = avatar.materials["skin"]
	hand.hand_only = left
	hand.view_side = -1.0 if left else 1.0
	hand.scale = Vector3.ONE * 0.88
	camera.add_child(hand)
	hand.hide()
	hand.build_view_arm(camera)
	return hand

func equip(choice: int) -> void:
	if weapon_blocked and choice != Weapon.FISTS:
		return
	if not owns_weapon(choice):
		return
	store_current_ammo()
	var previous:=weapon
	weapon = choice
	if choice==Weapon.KNIFE and (weapon_inventory & (1<<Weapon.KNIFE))==0:melee_variant=1
	if choice==Weapon.PISTOL and (weapon_inventory & (1<<Weapon.PISTOL))==0:handgun_variant=1
	if choice==Weapon.RIFLE and (weapon_inventory & (1<<Weapon.RIFLE))==0:rifle_variant=1
	if previous!=choice and choice in [Weapon.PISTOL,Weapon.RIFLE,Weapon.RPG,Weapon.MACHINE_GUN] and car_phase==CarPhase.FOOT:
		draw_age=0.0
	else:
		draw_age=-1.0
	if weapon == Weapon.PISTOL:
		rounds = deagle_rounds if handgun_variant==1 else pistol_rounds
	elif weapon == Weapon.RIFLE:
		rounds = ak_rounds if rifle_variant==1 else rifle_rounds
	elif weapon == Weapon.RPG:
		rounds = rpg_rounds
	elif weapon == Weapon.MACHINE_GUN:
		rounds = rocketgun_rounds if rocketgun_selected else machine_gun_rounds
	attack_age = -1.0
	queued_attack = -1
	cancel_reload()
	aim_amount = 0.0
	next_primary = Attack.SWING
	update_held_variants()
	armed_world.set_item(consumable_age<0.0 and weapon == Weapon.KNIFE, consumable_age<0.0 and weapon == Weapon.PISTOL, consumable_age<0.0 and is_long_gun())
	armed_view.set_item(consumable_age<0.0 and weapon == Weapon.KNIFE, consumable_age<0.0 and weapon == Weapon.PISTOL, consumable_age<0.0 and is_long_gun())
	armed_world.rotation.x = -PI * 0.5
	armed_world.position = -(armed_world.basis * KnifeModel.GRIP_WRIST)
	reset_weapon_view()
	update_weapon_draw(0.0)

func update_weapon_draw(delta:float) -> void:
	var drawing := draw_age>=0.0
	if drawing:
		draw_age+=delta
		if draw_age>=0.55:draw_age=-1.0
	var drawn := draw_age<0.0 or draw_age>=0.24
	holstered_pistol.visible=owns_weapon(Weapon.PISTOL) and (weapon!=Weapon.PISTOL or not drawn)
	slung_rifle.visible=owns_weapon(Weapon.RIFLE) and (weapon!=Weapon.RIFLE or not drawn)
	rifle_sling.visible=owns_weapon(Weapon.RIFLE)
	if drawing and consumable_age<0.0:
		armed_world.set_item(false,drawn and weapon==Weapon.PISTOL,drawn and is_long_gun())
		armed_view.set_item(false,drawn and weapon==Weapon.PISTOL,drawn and is_long_gun())

func give_rocketgun() -> void:
	store_current_ammo()
	rocketgun_owned = true
	rocketgun_selected = true
	rocketgun_rounds = 100
	if weapon == Weapon.MACHINE_GUN:
		rounds = rocketgun_rounds
		equip(Weapon.MACHINE_GUN)
	elif not weapon_blocked and car_phase == CarPhase.FOOT and not hands_busy() and consumable_age < 0 and not is_instance_valid(ragdoll):
		equip(Weapon.MACHINE_GUN)

func owns_weapon(choice: int) -> bool:
	if choice == Weapon.MACHINE_GUN and rocketgun_owned: return true
	return (weapon_inventory & (1 << choice)) != 0 or (choice==Weapon.KNIFE and bat_owned) or (choice==Weapon.PISTOL and deagle_owned) or (choice==Weapon.RIFLE and ak_owned) or (choice==Weapon.GRENADE and grenade_count>0)

func is_long_gun() -> bool:
	return weapon in [Weapon.RIFLE,Weapon.RPG,Weapon.MACHINE_GUN]

func owns_trade_weapon(id: String) -> bool:
	match id:
		"knife": return (weapon_inventory & (1 << Weapon.KNIFE)) != 0
		"bat": return bat_owned
		"pistol": return (weapon_inventory & (1 << Weapon.PISTOL)) != 0
		"deagle": return deagle_owned
		"rifle": return (weapon_inventory & (1 << Weapon.RIFLE)) != 0
		"ak": return ak_owned
		"rpg": return (weapon_inventory & (1 << Weapon.RPG)) != 0
		"machine_gun": return (weapon_inventory & (1 << Weapon.MACHINE_GUN)) != 0
	return false

func give_kit() -> void:
	armor = 100
	armor_visual.show()
	armor_plates += 25
	medicine += 30
	grenade_count += 10
	var kit := {"knife":0, "bat":0, "pistol":MAGAZINE_SIZE, "deagle":7,
		"rifle":RIFLE_MAGAZINE_SIZE, "ak":RIFLE_MAGAZINE_SIZE, "rpg":1, "machine_gun":100}
	for id in kit:
		receive_weapon_item(id,kit[id],false,false)
	update_weapon_draw(0.0)

func receive_weapon_item(id: String, ammo := 0, add_ammo := false, keep_duplicate := true) -> bool:
	if id == "grenade":
		grenade_count += 1
		return false
	var duplicate := owns_trade_weapon(id)
	if duplicate and keep_duplicate:
		spare_weapons[id] = int(spare_weapons.get(id, 0)) + 1
	store_current_ammo()
	match id:
		"knife": weapon_inventory |= 1 << Weapon.KNIFE
		"bat": bat_owned = true
		"pistol":
			weapon_inventory |= 1 << Weapon.PISTOL
			pistol_rounds = maxi(pistol_rounds, ammo)
		"deagle":
			deagle_owned = true
			deagle_rounds = maxi(deagle_rounds, ammo)
		"rifle":
			weapon_inventory |= 1 << Weapon.RIFLE
			rifle_rounds = rifle_rounds + ammo if add_ammo else maxi(rifle_rounds, ammo)
		"ak":
			ak_owned = true
			ak_rounds = maxi(ak_rounds, ammo)
		"rpg":
			weapon_inventory |= 1 << Weapon.RPG
			rpg_rounds = maxi(rpg_rounds, ammo)
		"machine_gun":
			weapon_inventory |= 1 << Weapon.MACHINE_GUN
			machine_gun_rounds = maxi(machine_gun_rounds, ammo)
	match weapon:
		Weapon.PISTOL: rounds = deagle_rounds if handgun_variant == 1 else pistol_rounds
		Weapon.RIFLE: rounds = ak_rounds if rifle_variant == 1 else rifle_rounds
		Weapon.RPG: rounds = rpg_rounds
		Weapon.MACHINE_GUN: rounds = rocketgun_rounds if rocketgun_selected else machine_gun_rounds
	return duplicate

func store_current_ammo() -> void:
	if weapon==Weapon.PISTOL:
		if handgun_variant==1:deagle_rounds=rounds
		else:pistol_rounds=rounds
	elif weapon==Weapon.RIFLE:
		if rifle_variant==1:ak_rounds=rounds
		else:rifle_rounds=rounds
	elif weapon==Weapon.RPG:rpg_rounds=rounds
	elif weapon==Weapon.MACHINE_GUN:
		if rocketgun_selected: rocketgun_rounds = rounds
		else: machine_gun_rounds = rounds

func update_held_variants() -> void:
	for held in [armed_world,armed_view]:
		if not is_instance_valid(held):continue
		held.bat_selected=melee_variant==1
		held.deagle_selected=handgun_variant==1
		held.ak_selected=rifle_variant==1
		held.rocket_skin=rocketgun_selected
		held.grenade_selected=weapon==Weapon.GRENADE
		held.heavy_selected=1 if weapon==Weapon.RPG else (2 if weapon==Weapon.MACHINE_GUN else 0)
	if is_instance_valid(slung_rifle):slung_rifle.set_variant(rifle_variant==1)
	if is_instance_valid(holstered_pistol):
		holstered_pistol.deagle_selected = handgun_variant==1 or (deagle_owned and (weapon_inventory & (1<<Weapon.PISTOL))==0)
		holstered_pistol.set_item(false,true,false)

func cycle_weapon_variant(choice:int) -> bool:
	if choice==Weapon.KNIFE and bat_owned and (weapon_inventory & (1<<Weapon.KNIFE))!=0:
		melee_variant=1-melee_variant
	elif choice==Weapon.PISTOL and deagle_owned and (weapon_inventory & (1<<Weapon.PISTOL))!=0:
		if weapon==choice:store_current_ammo()
		handgun_variant=1-handgun_variant
		if weapon==choice:rounds=deagle_rounds if handgun_variant==1 else pistol_rounds
	elif choice==Weapon.RIFLE and ak_owned and (weapon_inventory & (1<<Weapon.RIFLE))!=0:
		if weapon==choice:store_current_ammo()
		rifle_variant=1-rifle_variant
		if weapon==choice:rounds=ak_rounds if rifle_variant==1 else rifle_rounds
	elif choice == Weapon.MACHINE_GUN and rocketgun_owned and (weapon_inventory & (1<<choice))!=0:
		if weapon == choice:
			cancel_reload()
			attack_age = -1.0
			store_current_ammo()
		rocketgun_selected = not rocketgun_selected
		if weapon == choice: rounds = rocketgun_rounds if rocketgun_selected else machine_gun_rounds
	else:return false
	update_held_variants()
	if weapon==choice:
		armed_world.set_item(weapon==Weapon.KNIFE,weapon==Weapon.PISTOL,is_long_gun())
		armed_view.set_item(weapon==Weapon.KNIFE,weapon==Weapon.PISTOL,is_long_gun())
	return true

func confiscate_bank_inventory() -> void:
	cancel_consumable()
	equip(Weapon.FISTS)
	weapon_inventory = 1 << Weapon.FISTS
	bat_owned = false
	melee_variant = 0
	confiscate_weapons()
	spare_weapons.clear()
	rounds = 0
	pistol_rounds = 0
	deagle_rounds = 0
	rifle_rounds = 0
	ak_rounds = 0
	machine_gun_rounds = 0
	rpg_rounds = 0
	update_held_variants()
	update_weapon_draw(0.0)
	master_keys = 0
	police_master_keys = 0
	station_basement_keys = 0
	helicopter_key_owned = false
	gold_key = false
	vault_drills = 0
	lockpicks = 0
	gold_bars = 0
	seized_drugs = 0
	armor = 0
	armor_visual.hide()
	armor_plates = 0
	medicine = 0
	food_inventory.clear()
	parachute_owned = false
	if is_instance_valid(parachute_pack): parachute_pack.hide()

func confiscate_weapons() -> void:
	if weapon == Weapon.MACHINE_GUN: equip(Weapon.FISTS)
	rocketgun_owned = false
	rocketgun_selected = false
	rocketgun_rounds = 0
	weapon_inventory &= ~((1 << Weapon.PISTOL) | (1 << Weapon.RIFLE) | (1 << Weapon.RPG) | (1 << Weapon.MACHINE_GUN))
	ak_owned=false
	deagle_owned=false
	grenade_count=0
	for id in ["pistol", "deagle", "rifle", "ak", "rpg", "machine_gun"]:
		spare_weapons.erase(id)
	rifle_variant=0
	handgun_variant=0
	if weapon in [Weapon.PISTOL, Weapon.RIFLE, Weapon.GRENADE, Weapon.RPG, Weapon.MACHINE_GUN]:
		equip(Weapon.FISTS)

func transport_to(at: Vector3, heading: float) -> void:
	clear_electric_state()
	reset_to_home()
	global_position = at
	last_safe_position = at
	fall_peak = at.y
	yaw = heading
	avatar.rotation.y = heading
	orient_camera()

func view_support() -> Vector3:
	var item := armed_view.long_model()
	return armed_view.transform*(item.transform*armed_view.support_point())

func pose_right_hand(sway: float, recoil: float) -> void:
	var long_item := is_long_gun()
	var draw := 0.0 if draw_age<0 else smoothstep(0.0,0.22,draw_age)*(1.0-smoothstep(0.24,0.55,draw_age))
	var progress := clampf(reload_age/RELOAD_TIME,0.0,1.0)
	var dip := smoothstep(0.0,0.21,progress)*(1.0-smoothstep(0.72,1.0,progress))
	var lean := avatar.skeleton.get_bone_global_pose(avatar.bones.spine)
	var center := lean*Vector3(0,0.291,0.003)
	var angle := clampf((pitch+view_kick.y)*aim_amount,-1.05,1.05)
	var twist := Basis(Vector3.RIGHT,angle)
	var resting := Vector3(0.137,-0.165,-0.235) if long_item else Vector3(0.17,-0.18,-0.395)
	var raised := Vector3(0.116,-0.066,-0.248) if long_item else Vector3(0.112,-0.015,-0.468)
	var offset := twist*resting.lerp(raised,aim_amount)
	offset += Vector3(0,sway*0.17+recoil*0.055,recoil*0.14)
	var orient := Vector3(angle+recoil*0.42-0.15*(1.0-aim_amount),0.075 if long_item else 0.0,0.0)
	if dip>0:
		offset=offset.lerp(Vector3(0.134,-0.103,-0.225),dip)
		orient=orient.lerp(Vector3(0.17,0.34,0.27),dip)
	if draw>0:
		var take := Vector3(0.29,0.106,0.026) if long_item else Vector3(0.205,-0.44,0.03)
		offset=offset.lerp(take,draw)
		offset.x+=0.09*sin(PI*draw)
		orient=orient.lerp(Vector3(0.93,-0.18,-0.25) if long_item else Vector3(-1.33,0,0),draw)
	var basis := Basis.from_euler(orient)
	avatar.place_arm(1,center+offset,basis*Basis(Vector3.RIGHT,PI*0.5))
	var right: Transform3D = avatar.skeleton.get_bone_global_pose(avatar.bones.hand_r)*armed_world.transform
	if long_item:
		var model := armed_world.long_model()
		var anchor := Vector3(0,-0.075,0.02)
		if weapon==Weapon.RPG:anchor=Vector3(0,-0.087,0.13)
		model.position=Vector3(-0.006,-0.006,0)-model.basis*anchor
		var frame := right*model.transform
		var support := frame*armed_world.support_point()
		if dip>0 and weapon!=Weapon.RPG:
			support=support.lerp(frame*model.magazine.position,dip)
		var left_basis := basis*Basis(Vector3.UP,-0.69)*Basis(Vector3.RIGHT,1.90)
		var target := support-left_basis*Vector3(0,-0.053,0)
		var wait := center+Vector3(-0.15,-0.27,-0.214)
		var catch_time := 1.0 if draw_age<0 else smoothstep(0.29,0.55,draw_age)
		avatar.place_arm(-1,wait.lerp(target,catch_time),left_basis)
		if reload_age<0:
			left_fist.rotation=Vector3(0.09,-0.4,-1.15)
	elif dip>0:
		var other := right*armed_world.pistol.transform*armed_world.magazine.position
		avatar.place_arm(-1,other+Vector3(-0.056,-0.03,0.035),Basis(Vector3.RIGHT,1.75),dip)
	if reload_age<0:
		var raised_view := Vector3(0.012,-0.115,-0.58) if long_item else PISTOL_AIM
		if weapon == Weapon.RPG: raised_view = Vector3(0.14,-0.145,-0.63)
		if weapon == Weapon.MACHINE_GUN: raised_view.y = -0.13
		var rest := PISTOL_REST.lerp(raised_view,aim_amount)
		armed_view.position=rest+Vector3(0.055*draw,recoil*0.13-0.19*draw,recoil*0.39+0.07*draw)
		armed_view.rotation=Vector3(recoil-0.48*draw,0.15*aim_amount if weapon==Weapon.RPG else 0.0,0.15*draw)
		if long_item:
			left_fist.position=view_support()+Vector3(-0.012,-0.005,0.01)
			if draw_age >= 0: left_fist.position.y -= 0.42*(1.0-smoothstep(0.29,0.55,draw_age))

func pose_held_item(ground_speed: float) -> void:
	if consumable_age>=0.0:return
	var sway := sin(avatar.phase) * smoothstep(0.15, 4.0, ground_speed) * 0.12
	var shoulder_lift := 0.26 if crouched else 0.0
	if weapon in [Weapon.PISTOL, Weapon.RIFLE, Weapon.RPG, Weapon.MACHINE_GUN]:
		var recoil := 0.15 * maxf(0.0, 1.0 - attack_age * 11.0) if attack_age >= 0.0 else 0.0
		if reload_age<0.0:pose_right_hand(sway,recoil)
		return
	avatar.action_joint("upper_arm_r", Vector3(1.31 + shoulder_lift + sway, -0.02, 0.16), 1.0)
	avatar.action_joint("forearm_r", Vector3(0.14 - sway * 0.50, 0.0, 0.0), 1.0)
	avatar.action_joint("hand_r", Vector3(0.12, 0.02, -0.14), 1.0)

func aiming_pistol() -> bool:
	if Input.is_action_pressed("inspect_map"): return false
	return weapon in [Weapon.PISTOL, Weapon.RIFLE, Weapon.RPG, Weapon.MACHINE_GUN] and not flying and not weapon_selecting and reload_age < 0.0 \
		and car_phase < CarPhase.APPROACHING and Input.is_action_pressed("secondary")

func clear_pistol_threat() -> void:
	threat_probe_left = 0.0
	threat_target = null
	threat_hold = 0.0

func update_pistol_threat(delta: float) -> void:
	if not aiming_pistol() or aim_amount < 0.50:
		clear_pistol_threat()
		return
	threat_probe_left -= delta
	if threat_probe_left > 0.0:
		return
	threat_probe_left += THREAT_POLL
	var camera := camera_arm.get_child(0) as Camera3D
	var from := camera.global_position
	var hit := weapon_trace(from, from - camera.global_basis.z * (THREAT_DISTANCE + camera_arm.get_hit_length()), false)
	var candidate := threatened_npc(hit)
	if is_instance_valid(candidate):
		var point: Vector3 = hit.position
		var origin := pistol_origin()
		if origin.distance_squared_to(point) > THREAT_DISTANCE * THREAT_DISTANCE \
				or threatened_npc(weapon_trace(origin, point + origin.direction_to(point) * 0.11, false)) != candidate:
			candidate = null
	if candidate != threat_target:
		threat_target = candidate
		threat_hold = 0.0
	elif is_instance_valid(candidate):
		threat_hold += THREAT_POLL
		if threat_hold >= 0.14:
			if candidate is Sedan:
				if candidate.police:
					offense.emit(candidate, false)
				else:
					candidate.begin_escape(global_position)
			elif candidate.get("is_police") == true:
				offense.emit(candidate, false)
			else:
				candidate.notice_threat(self)
			threat_hold = -0.48

func threatened_npc(hit: Dictionary) -> Node3D:
	if hit.is_empty():
		return null
	var target: Node3D = hit.collider
	if target is Sedan:
		if not is_instance_valid(target.ai_driver) or target.driver_dead:
			return null
		if hit.has("occupant") or hit.has("pane"):
			return target
	elif hit.has("bone") and target.has_method("notice_threat") and not target.dead:
		return target
	return null

func hands_busy() -> bool:
	return training_locked or ladder_age >= 0 or contact_age >= 0 or parachute_open or helicopter_freefall or is_instance_valid(piloted_heli) or (is_instance_valid(riding_tram) and not can_use_tram_weapon())

func begin_reload() -> void:
	if hands_busy() or draw_age >= 0 or consumable_age >= 0: return
	if weapon not in [Weapon.PISTOL, Weapon.RIFLE, Weapon.RPG, Weapon.MACHINE_GUN] or rounds >= magazine_capacity() or reload_age >= 0.0 or flying \
			or (car_phase >= CarPhase.APPROACHING and car_phase!=CarPhase.DRIVER) or is_instance_valid(ragdoll) or recovery_age >= 0.0:
		return
	attack_age = -1.0
	reset_weapon_view()
	reload_age = 0.0
	play_handling(RELOAD_SOUND)

func update_reload(delta: float) -> void:
	if reload_age < 0.0:
		return
	if handling_sound.stream_paused:
		handling_sound.stream_paused = false
	reload_age += delta
	var phase := clampf(reload_age / RELOAD_TIME, 0.0, 1.0)
	var dip := smoothstep(0.0, 0.21, phase) * (1.0 - smoothstep(0.72, 1.0, phase))
	var mag := smoothstep(0.20, 0.35, phase) * (1.0 - smoothstep(0.50, 0.68, phase))
	armed_view.position = PISTOL_REST + Vector3(-0.082 * dip, 0.102 * dip, -0.036 * dip)
	armed_view.rotation = Vector3(-0.46 * dip, -0.12 * dip, 0.55 * dip)
	left_fist.position = Vector3(-0.11, -0.47, -0.34).lerp(armed_view.position + Vector3(-0.041, -0.088, 0.028), dip)
	left_fist.rotation = Vector3(0.30, -0.39, -0.42)
	armed_view.set_reload(mag)
	armed_world.set_reload(mag)
	pose_right_hand(0,0)
	if is_long_gun():
		left_fist.position=(view_support()+Vector3(-0.012,-0.005,0.01)).lerp(left_fist.position,dip)
		left_fist.rotation=Vector3(0.09,-0.4,-1.15).lerp(left_fist.rotation,dip)
	if phase >= 1.0:
		rounds = magazine_capacity()
		cancel_reload()

func cancel_reload() -> void:
	if reload_age >= 0.0:
		handling_sound.stop()
		handling_sound.stream_paused = false
	reload_age = -1.0
	armed_view.set_reload(0.0)
	armed_world.set_reload(0.0)

func magazine_capacity() -> int:
	return 100 if weapon==Weapon.MACHINE_GUN else (1 if weapon==Weapon.RPG else (RIFLE_MAGAZINE_SIZE if weapon==Weapon.RIFLE else (7 if handgun_variant==1 else MAGAZINE_SIZE)))

func play_handling(stream: AudioStream) -> void:
	handling_sound.stream = stream
	handling_sound.play()

func begin_attack(style := Attack.SWING) -> bool:
	if Input.is_action_pressed("inspect_map"): return false
	if hands_busy() or consumable_age>=0.0 or draw_age>=0.0:return false
	if (car_phase >= CarPhase.APPROACHING and car_phase!=CarPhase.DRIVER) or (car_phase==CarPhase.DRIVER and (weapon!=Weapon.PISTOL or not Input.is_action_pressed("secondary"))) or flying or (is_instance_valid(riding_tram) and not can_use_tram_weapon()) or is_instance_valid(ragdoll) or recovery_age >= 0.0:
		return false
	if reload_age >= 0.0:
		return false
	if attack_age >= 0.0:
		if weapon in [Weapon.PISTOL, Weapon.RIFLE, Weapon.RPG, Weapon.MACHINE_GUN] or not attack_contact or queued_attack >= 0:
			return false
		queued_attack = style
		return true
	if weapon in [Weapon.PISTOL, Weapon.RIFLE, Weapon.RPG, Weapon.MACHINE_GUN] and rounds <= 0:
		if not handling_sound.playing:
			play_handling(EMPTY_SOUND)
		return false
	attack_style = style
	attack_age = 0.0
	attack_contact = false
	return true

func update_attack(delta: float) -> void:
	if attack_age < 0.0:
		return
	attack_age += delta
	if weapon==Weapon.GRENADE:
		var throw_pose:=sin(PI*clampf(attack_age/0.55,0.0,1.0))
		avatar.action_joint("upper_arm_r",Vector3(-1.6*throw_pose,0.0,0.25),throw_pose)
		if attack_age>=0.25 and not attack_contact:
			attack_contact=true
			throw_grenade()
		if attack_age>=0.55:
			attack_age=-1.0
			if grenade_count<=0:equip(Weapon.FISTS)
		return
	if weapon in [Weapon.PISTOL, Weapon.RIFLE, Weapon.RPG, Weapon.MACHINE_GUN]:
		if not attack_contact:
			attack_contact = true
			if weapon==Weapon.RPG or (weapon==Weapon.MACHINE_GUN and rocketgun_selected):fire_rocket()
			else:fire_sidearm()
		var flash_time := 0.034 if weapon==Weapon.MACHINE_GUN else 0.055
		armed_world.muzzle.visible = attack_age < flash_time
		armed_view.muzzle.visible = attack_age < flash_time
		var shot_interval := (0.18 if rocketgun_selected else MACHINE_GUN_INTERVAL) if weapon==Weapon.MACHINE_GUN else (0.12 if weapon==Weapon.RIFLE else 0.29)
		if attack_age >= shot_interval:
			attack_age = -1.0
			armed_world.muzzle.hide()
			armed_view.muzzle.hide()
		return
	var thrust := attack_style == Attack.THRUST
	var punch := weapon == Weapon.FISTS
	var contact_time := 0.15 if punch else (0.17 if thrust else 0.29)
	var duration := 0.38 if punch else (0.49 if thrust else 0.72)
	var strike := smoothstep(contact_time * 0.46, contact_time + 0.035, attack_age) * (1.0 - smoothstep(contact_time + 0.10, duration - 0.04, attack_age))
	var windup := smoothstep(0.0, contact_time * 0.5, attack_age) * (1.0 - smoothstep(contact_time * 0.54, contact_time, attack_age))
	var action := clampf(maxf(strike, windup) * 1.6, 0.0, 1.0)
	if punch:
		if not thrust:
			avatar.action_joint("upper_arm_l", Vector3(1.53 * strike - 0.33 * windup, 0.29 * strike, -0.12), action)
			avatar.action_joint("forearm_l", Vector3(0.44 + 1.02 * windup - 0.37 * strike, 0, -0.10), action)
			avatar.action_joint("spine", Vector3(-0.15 * strike, 0.45 * strike, -0.02), action)
			left_fist.position = Vector3(-FIST_REST.x, FIST_REST.y + 0.02, FIST_REST.z) + Vector3(0.14 * strike, 0.13 * strike + 0.08 * windup, -0.21 * strike + 0.075 * windup)
			left_fist.rotation.x = 0.20 - strike * 0.83
		else:
			avatar.action_joint("upper_arm_r", Vector3(1.53 * strike - 0.33 * windup, -0.29 * strike, 0.12), action)
			avatar.action_joint("forearm_r", Vector3(0.44 + 1.02 * windup - 0.37 * strike, 0, 0.10), action)
			avatar.action_joint("spine", Vector3(-0.15 * strike, -0.45 * strike, 0.02), action)
			armed_view.position = FIST_REST + Vector3(-0.14 * strike, 0.13 * strike + 0.08 * windup, -0.21 * strike + 0.075 * windup)
			armed_view.rotation.x = 0.20 - strike * 0.83
	elif thrust:
		avatar.action_joint("upper_arm_r", Vector3(1.52 * strike - 0.47*windup, -0.07 * strike, 0.085), action)
		avatar.action_joint("forearm_r", Vector3(0.32 + 0.95*windup - 0.24*strike, 0, 0), action)
		avatar.action_joint("hand_r", Vector3(-1.32, 0.02, -0.14), strike)
		avatar.action_joint("spine", Vector3(-0.27 * strike, -0.13 * strike, 0), action)
		armed_view.position = KNIFE_REST + Vector3(-0.13*strike + 0.014*windup, 0.008*strike - 0.015*windup,
			-0.18*strike + 0.065*windup)
		armed_view.rotation = Vector3(-1.24*strike + 0.14*windup, -0.09*strike, 0.06*windup)
	else:
		avatar.action_joint("upper_arm_r", Vector3(0.95 * strike - 0.72*windup, -1.02*strike + 0.55*windup, 0.21 + 0.86*windup), action)
		avatar.action_joint("forearm_r", Vector3(0.59 + 1.02*windup, 0, -0.58*strike), action)
		avatar.action_joint("spine", Vector3(-0.12*strike, -0.66*strike + 0.63*windup, -0.12*windup), action)
		armed_view.position = KNIFE_REST + Vector3(-0.47*strike + 0.155*windup, 0.15*windup + 0.04*strike,
			-0.075*strike + 0.048*windup)
		armed_view.rotation = Vector3(-0.26*strike + 0.12*windup, 1.07*strike - 0.89*windup, 0.78*strike - 0.47*windup)
	if attack_age >= contact_time and not attack_contact:
		attack_contact = true
		resolve_attack(thrust)
	if attack_age >= duration:
		attack_age = -1.0
		reset_weapon_view()
		if queued_attack >= 0:
			var next := queued_attack
			queued_attack = -1
			begin_attack(next)

func throw_grenade() -> void:
	if grenade_count<=0:return
	grenade_count-=1
	var projectile:=preload("res://frag_grenade.gd").new()
	projectile.thrower=self
	get_parent().add_child(projectile)
	projectile.global_position=global_position+Vector3.UP*1.35-rig.global_basis.z*0.55
	projectile.add_collision_exception_with(self)
	var camera:Camera3D=camera_arm.get_child(0)
	projectile.linear_velocity=-camera.global_basis.z*13.0+Vector3.UP*3.0+velocity*0.35

func reset_weapon_view() -> void:
	armed_view.position = PISTOL_REST if weapon in [Weapon.PISTOL, Weapon.RIFLE, Weapon.RPG, Weapon.MACHINE_GUN] else (KNIFE_REST if weapon == Weapon.KNIFE else FIST_REST)
	armed_view.rotation = Vector3(0.20, 0.0, 0.0) if weapon == Weapon.FISTS else Vector3.ZERO
	left_fist.position = Vector3(-FIST_REST.x, FIST_REST.y + 0.02, FIST_REST.z)
	left_fist.rotation = Vector3(0.20, -0.32, 0.0)
	armed_world.muzzle.hide()
	armed_view.muzzle.hide()

func resolve_attack(thrust: bool) -> void:
	var camera := camera_arm.get_child(0) as Camera3D
	var forward := -camera.global_basis.z
	var origin := global_position + Vector3.UP * (1.28 if not crouched else 0.95)
	var reach := 1.34 if weapon == Weapon.FISTS else (1.95 if thrust else 1.72)
	var aim := weapon_trace(camera.global_position, camera.global_position + forward * (camera_arm.get_hit_length() + reach + 0.35))
	if deliver_melee(aim, origin, reach, thrust):
		return
	var direction := -rig.global_basis.z
	var height := clampf(forward.y * 1.53, -1.22, 0.66)
	var offsets := [0.0] if thrust else [0.0, -0.13, 0.13, -0.34, 0.34, -0.70, 0.70]
	for offset in offsets:
		var tip: Vector3 = origin + direction * reach + rig.global_basis.x * offset + Vector3.UP * height
		if deliver_melee(weapon_trace(origin, tip), origin, reach, thrust):
			return

func weapon_trace(from: Vector3, to: Vector3, check_tires := true, through_glass := false, passed_cars: Array[RID] = []) -> Dictionary:
	var excluded: Array[RID] = [get_rid()]
	var ignored_cars:Array[RID]=passed_cars.duplicate()
	if car_phase==CarPhase.DRIVER and is_instance_valid(car):ignored_cars.append(car.get_rid())
	excluded.append_array(ignored_cars)
	if can_use_tram_weapon():
		excluded.append(riding_tram.get_rid())
		if is_instance_valid(riding_tram.wreck):excluded.append(riding_tram.wreck.get_rid())
	var query := PhysicsRayQueryParameters3D.create(from, to, 1 | Sedan.VEHICLE_LAYER | 16 | 32, excluded)
	query.hit_from_inside = true
	var physical := get_world_3d().direct_space_state.intersect_ray(query)
	if not is_instance_valid(vehicle_traffic):
		return physical
	var semantic := vehicle_traffic.trace_weapon(from, to, physical, check_tires and weapon in [Weapon.PISTOL, Weapon.RIFLE, Weapon.RPG, Weapon.MACHINE_GUN], through_glass, ignored_cars)
	var nearest := physical if semantic.is_empty() else semantic
	if not nearest.is_empty() and is_instance_valid(nearest.collider) and nearest.collider.has_meta("tram_owner"):
		nearest["tram_wreck"]=nearest.collider.get_meta("tram_owner")
	if can_use_tram_weapon():
		var cabin_hit:Dictionary=riding_tram.trace_cabin(from,to)
		if not cabin_hit.is_empty() and (nearest.is_empty() or from.distance_squared_to(cabin_hit.position)<from.distance_squared_to(nearest.position)):
			nearest=cabin_hit
	var people: Dictionary = vehicle_traffic.pedestrians.trace_people(from, to)
	if not people.is_empty() and (nearest.is_empty() or from.distance_squared_to(people.position) < from.distance_squared_to(nearest.position)):
		return people
	return nearest

func deliver_melee(contact: Dictionary, origin: Vector3, reach: float, thrust: bool) -> bool:
	if contact.is_empty():
		return false
	var point: Vector3 = contact.position
	var gap := point - global_position
	gap.y = 0.0
	if gap.length() > reach + 0.15 or (gap.length_squared() > 0.24 * 0.24 and gap.normalized().dot(-rig.global_basis.z) < (0.81 if thrust else 0.42)):
		return false
	var direct := weapon_trace(origin, point + origin.direction_to(point) * 0.075)
	if direct.is_empty() or direct.collider != contact.collider or direct.get("pane") != contact.get("pane") \
		or direct.get("occupant") != contact.get("occupant"):
		return false
	return apply_weapon_contact(contact, origin.direction_to(point))

func apply_weapon_contact(contact: Dictionary, direction: Vector3) -> bool:
	if contact.is_empty():
		return false
	if contact.has("tram_wreck"):
		if weapon not in [Weapon.PISTOL,Weapon.RIFLE,Weapon.RPG,Weapon.MACHINE_GUN]:return false
		if is_instance_valid(contact.tram_wreck):contact.tram_wreck.receive_tram_hit(contact.position)
		return true
	if contact.has("tram_window"):
		if weapon==Weapon.FISTS:return false
		contact.collider.shatter_window(contact.tram_window,contact.position)
		return true
	var melee := weapon in [Weapon.FISTS, Weapon.KNIFE]
	var lethal := drink_active("beer") if melee else (weapon in [Weapon.PISTOL, Weapon.RIFLE, Weapon.RPG, Weapon.MACHINE_GUN] and drink_active("cognac"))
	if contact.has("tram_person"):
		return contact.collider.hit_cabin_person(contact.tram_person, contact, weapon==Weapon.KNIFE and melee_variant==0, weapon==Weapon.FISTS or (weapon==Weapon.KNIFE and melee_variant==1), direction, lethal)
	if contact.has("pane"):
		if weapon == Weapon.FISTS:
			return false
		contact.collider.shatter(contact.pane, direction * 6.0)
		if contact.collider.police:
			offense.emit(contact.collider, false)
		return true
	var point: Vector3 = contact.position
	var target: Node3D = contact.collider
	if target.has_method("break_glass"):
		if weapon==Weapon.FISTS:return false
		target.break_glass()
		return true
	if weapon in [Weapon.PISTOL, Weapon.RIFLE, Weapon.RPG, Weapon.MACHINE_GUN] and target.has_method("receive_tram_hit"):
		target.receive_tram_hit(point)
		return true
	if weapon in [Weapon.PISTOL, Weapon.RIFLE, Weapon.RPG, Weapon.MACHINE_GUN] and target.has_method("receive_helicopter_hit"):
		target.receive_helicopter_hit(point)
		return true
	if contact.has("tire"):
		var hit: bool = target.puncture_tire(contact.tire, point)
		if hit and target.police:
			offense.emit(target, false)
		return hit
	if not contact.has("bone"):
		if target is Sedan and not melee:
			var power := 1.45 if weapon == Weapon.MACHINE_GUN else (0.95 if weapon == Weapon.RIFLE else (0.86 if handgun_variant == 1 else 0.32))
			var landed := (target as Sedan).receive_body_hit(point, direction, power)
			if landed and target.police: offense.emit(target, false)
			return landed
		return false
	if weapon == Weapon.FISTS or (weapon==Weapon.KNIFE and melee_variant==1):
		var strength:float=(1.8 if weapon==Weapon.KNIFE else 1.0)+minf(gym_strength*0.06,1.2)
		if not target.has_method("receive_punch") or not target.receive_punch(contact, global_position, direction, strength, lethal):
			return false
		if not target is Sedan and is_instance_valid(target.get("workplace")) and target.workplace.has_method("attack_clerk") and target == target.workplace.clerk:
			target.workplace.attack_clerk(self)
		hit_sound.global_position = point
		hit_sound.pitch_scale = randf_range(0.95, 1.05)
		hit_sound.play()
		var killed: bool = lethal and target.get("dead") == true
		if killed or target.get("is_police") == true:
			offense.emit(target, killed)
		return true
	var blade := weapon == Weapon.KNIFE
	var gun_damage:=85 if weapon==Weapon.PISTOL and handgun_variant==1 else 58
	var was_dead := contact_is_fatal(target, contact)
	if contact.has("occupant"):
		if not target.receive_driver_hit(contact, blade, gun_damage, lethal):
			return false
	elif not target.receive_wound(contact, global_position, direction, blade, gun_damage, lethal):
		return false
	if is_instance_valid(impact_effects):
		impact_effects.hit(point, direction, [get_rid(), target.get_rid()], target.global_position)
	var fatal := not was_dead and contact_is_fatal(target, contact)
	if not fatal and not target is Sedan and is_instance_valid(target.get("workplace")) and target.workplace.has_method("attack_clerk") and target == target.workplace.clerk:
		target.workplace.attack_clerk(self)
	if fatal or target.get("is_police") == true or (target is Sedan and target.police):
		offense.emit(target, fatal)
	return true

func contact_is_fatal(target: Node3D, contact: Dictionary) -> bool:
	if target is Sedan:
		return target.partner_health <= 0 if contact.has("partner") else target.driver_dead
	return target.get("dead") == true

func contact_person_dead(contact: Dictionary) -> bool:
	if contact.has("tram_person"):
		var person:Node3D=contact.tram_person
		return not is_instance_valid(person) or person.get_meta("tram_dead",false)
	if not contact.has("bone") or not is_instance_valid(contact.get("collider")):
		return false
	return contact_is_fatal(contact.collider,contact)

func resolve_bullet_contact(contact:Dictionary,direction:Vector3) -> void:
	if contact.has("pane"):return
	var person_hit:=contact.has("bone") or contact.has("tram_person")
	var was_dead:=person_hit and contact_person_dead(contact)
	var landed:=apply_weapon_contact(contact,direction)
	if landed and not was_dead and (person_hit or contact.has("tire")):
		var fatal:=person_hit and contact_person_dead(contact)
		hit_confirmed.emit(fatal)

func fire_sidearm() -> void:
	var camera := camera_arm.get_child(0) as Camera3D
	var end := camera.global_position - camera.global_basis.z * 75.0
	var view_hit := trace_bullet(camera.global_position, end)
	var origin := pistol_origin()
	var point: Vector3 = view_hit.get("position", end)
	var direction := origin.direction_to(point)
	if car_phase==CarPhase.DRIVER and is_instance_valid(car):
		var outward:Vector3=-car.global_basis.x
		if direction.dot(outward)<0.20:
			direction=(direction+outward*(0.20-direction.dot(outward))).normalized()
	rounds -= 1
	weapon_sound.pitch_scale = randf_range(0.95, 1.05)
	weapon_sound.play()
	var contact := trace_bullet(origin, origin + direction * 75.0, true)
	shot_fired.emit(origin,contact.get("position",origin + direction * 75.0),contact.get("collider"))
	resolve_bullet_contact(contact,direction)
	kick_camera()

func fire_rocket() -> void:
	var camera:Camera3D=camera_arm.get_child(0)
	var origin:=pistol_origin()
	var end := camera.global_position-camera.global_basis.z*120.0
	var contact := trace_bullet(camera.global_position,end)
	var point:Vector3=contact.get("position",end)
	shot_fired.emit(origin,point,contact.get("collider"))
	var direction:=origin.direction_to(point)
	var rocket:=preload("res://rpg_projectile.gd").new()
	rocket.thrower=self
	get_parent().add_child(rocket)
	rocket.global_position=origin+direction*0.8
	rocket.look_at(rocket.global_position+direction,Vector3.FORWARD if absf(direction.dot(Vector3.UP))>0.98 else Vector3.UP)
	rocket.add_collision_exception_with(self)
	rocket.linear_velocity=direction*35.0*champagne_tempo()
	rounds-=1
	weapon_sound.play()

func trace_bullet(from: Vector3, to: Vector3, break_glass := false) -> Dictionary:
	var cursor := from
	var direction := from.direction_to(to)
	var passed_cars: Array[RID] = []
	for passage in 4:
		var entry := weapon_trace(cursor, to, true, true, passed_cars)
		if entry.has("tram_window"):
			if not break_glass:return entry
			entry.collider.shatter_window(entry.tram_window,entry.position)
			cursor=entry.position+direction*0.12
			continue
		if not entry.has("pane"):
			return entry
		var vehicle := entry.collider as Sedan
		if break_glass:
			vehicle.shatter(entry.pane, direction * 6.0)
			if vehicle.police:
				offense.emit(vehicle, false)
		var inside: Vector3 = entry.position + direction * 0.012
		var exit := vehicle.trace_glass(inside, to, true)
		var cabin_end: Vector3 = exit.get("position", to)
		var occupant := vehicle.trace_open_driver(cursor, cabin_end, entry)
		var cabin_target: Vector3 = occupant.get("position", cabin_end)
		var cover := PhysicsRayQueryParameters3D.create(inside, cabin_target, 1 | Sedan.VEHICLE_LAYER | 16 | 32,
			[get_rid(), vehicle.get_rid()])
		var obstruction := get_world_3d().direct_space_state.intersect_ray(cover)
		if not obstruction.is_empty():
			return obstruction
		if not occupant.is_empty():
			return occupant
		if exit.is_empty():
			return entry
		if break_glass:
			vehicle.shatter(exit.pane, direction * 6.0)
		passed_cars.append(vehicle.get_rid())
		cursor = cabin_end + direction * 0.014
	return {}

func pistol_origin() -> Vector3:
	if car_phase==CarPhase.DRIVER and is_instance_valid(car):
		var origin := Vector3(-0.96,1.22,0.02)
		if car.truck: origin += Sedan.TRUCK_SEAT - Sedan.SEAT
		return car.suspension_body.to_global(origin)
	return global_position + Vector3.UP * (1.40 if not crouched else 1.10) + rig.global_basis.x * 0.15

func receive_car_shot(start: Vector3, source_vehicle := RID()) -> bool:
	if not active or car_phase != CarPhase.DRIVER or not is_instance_valid(car): return false
	var end := car.global_position + Vector3.UP * 0.62
	var exclude: Array[RID] = [get_rid()]
	if source_vehicle.is_valid(): exclude.append(source_vehicle)
	var ray := PhysicsRayQueryParameters3D.create(start, end, 1 | Sedan.VEHICLE_LAYER, exclude)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.get("collider") == car:
		return car.receive_body_hit(hit.position, start.direction_to(end), 0.32)
	return false

func receive_npc_attack(source: Vector3, armed: bool, shot: bool, from_officer := false) -> bool:
	if shot and car_phase == CarPhase.DRIVER:
		return receive_car_shot(source + Vector3.UP * 1.32)
	if not active or flying or car_phase >= CarPhase.APPROACHING or is_instance_valid(ragdoll) or recovery_age >= 0.0 or npc_stagger > 0.10:
		return false
	if shot:
		shot_hit.emit(source)
	var away := global_position - source
	away.y = 0.0
	away = away.normalized()
	if armed and is_instance_valid(impact_effects):
		var hit := global_position + Vector3.UP * (0.98 if crouched else 1.21)
		impact_effects.hit(hit, away, [get_rid()], global_position)
	health = maxi(0, health - mitigated_damage(15 if shot else (21 if armed else 8), shot))
	if health == 0 or ((not shot or not from_officer) and (armed or npc_combo_time > 0.0)):
		velocity = away * (3.0 if shot else 1.95) + Vector3.UP * 0.55
		npc_combo_time = 0.0
		begin_fall()
	else:
		npc_stagger = 0.32
		npc_combo_time = 3.0
		velocity += away * 1.4
		attack_age = -1.0
		queued_attack = -1
		if reload_age < 0.0:
			reset_weapon_view()
	return true

func update_vehicle(delta: float) -> bool:
	var requested := vehicle_requested
	vehicle_requested = false
	if not is_instance_valid(vehicle_traffic):
		return false
	if car_phase == CarPhase.APPROACHING:
		if requested or not is_instance_valid(car) or car.exploded or car.bike_tumbling:
			leave_car()
			return false
		approach_vehicle(delta)
		return true
	if car_phase < CarPhase.ENTERING:
		if flying or is_instance_valid(ragdoll) or recovery_age >= 0.0:
			if is_instance_valid(car):
				leave_car()
			nearby_vehicle = null
			return false
		if car_phase == CarPhase.WAITING:
			car_time += delta
			if requested or not is_instance_valid(car) or car.exploded or car.bike_tumbling or car_time > 5.0 or position.distance_to(car.position) > 10.0:
				leave_car()
				return false
			if car.world_velocity().length_squared() < 0.65 * 0.65 and is_on_floor():
				try_boarding()
			return car_phase >= CarPhase.APPROACHING
		scan_car_in -= delta
		if scan_car_in <= 0.0 or requested:
			scan_car_in = 0.15
			nearby_vehicle = vehicle_traffic.nearby_car(global_position)
		if requested and is_instance_valid(nearby_vehicle) and is_on_floor():
			car = nearby_vehicle
			car.reserved_by = self
			car_phase = CarPhase.WAITING
			car_time = 0.0
			if car.world_velocity().length_squared() < 0.65 * 0.65:
				try_boarding()
			return car_phase >= CarPhase.APPROACHING
		return false
	if not is_instance_valid(car):
		leave_car()
		return false
	if car.water_sinking and car.global_position.y < -0.25:
		start_car_exit()
		return true
	car_time += delta
	match car_phase:
		CarPhase.ENTERING:
			if car.exploded:
				global_position = car.access_point(car_door_side)
				leave_car()
				return true
			if car.locked:
				unlock_time += delta
				avatar.action_joint("upper_arm_r", Vector3(1.1, 0.12, 0.05), 1.0)
				avatar.action_joint("forearm_r", Vector3(0.55 + 0.18 * sin(unlock_time * 15.0), 0, 0), 1.0)
				car_time = 0.0
				if unlock_time >= 1.35:
					car.locked = false
				return true
			var duration := 1.58 if car_has_driver else 0.96
			animate_boarding(clampf(car_time / duration, 0.0, 1.0), delta)
			if car_time >= duration:
				if car.bike:avatar.riding_pose()
				else:avatar.vehicle_pose(1.0, 0.0, 0.0)
				car_phase = CarPhase.DRIVER
				if weapon not in [Weapon.FISTS,Weapon.PISTOL]:equip(Weapon.FISTS)
				var first_theft: bool = not car.stolen_by_player
				car.stolen_by_player = true
				car.driver = self
				if first_theft and car.police:
					vehicle_stolen.emit(car)
				car.driver_dead = false
				car.reserved_by = null
				car.route = -1
		CarPhase.DRIVER:
			var forward := Input.is_action_pressed("move_forward")
			var back := Input.is_action_pressed("move_back")
			var handbrake := Input.is_action_pressed("jump")
			var steer := float(Input.is_action_pressed("move_left")) - float(Input.is_action_pressed("move_right"))
			if car.bike:
				car.update_stunt(delta,Input.is_action_pressed("crouch") and not (handbrake or back or requested))
				if not is_instance_valid(car) or car.bike_tumbling:return true
			var limit := car.driver_limit(Input.is_action_just_pressed("run") and not (handbrake or back or requested))
			var target := limit if forward or (car.turbo_left > 0 and not back) else (-8.0 if back else 0.0)
			var car_tempo := CHAMPAGNE_CAR_SPEED / CHAMPAGNE_SCALE if drink_active("champagne") else 1.0
			car.drive(delta * car_tempo, 0.0 if handbrake else target, steer, handbrake)
			if not is_instance_valid(car):
				return true
			global_position = car.suspension_body.to_global(car.seat_point())
			avatar.rotation.y = car.rotation.y
			avatar.rotation.x = car.suspension_body.rotation.x
			avatar.rotation.z = car.suspension_body.rotation.z
			if car.bike: avatar.riding_pose(car.steering)
			else: avatar.vehicle_pose(1.0, 0.0, car.steering)
			update_car_camera(delta)
			update_drive_by(delta * champagne_tempo())
			if requested:
				start_car_exit()
		CarPhase.EXITING:
			var jumping := car_exit_velocity != Vector3.ZERO
			var duration := 0.27 if jumping else 0.78
			car.drive(delta, 0.0, 0.0, false, 0, jumping)
			if not is_instance_valid(car):
				return true
			if jumping:
				animate_jump_from_door(car_time / duration, delta)
			else:
				animate_car_door(false, car_time / duration, delta)
			if car_time >= duration:
				finish_car_exit()
	return true

func try_boarding() -> void:
	var local := car.to_local(global_position)
	var occupied := is_instance_valid(car.ai_driver)
	var side := (-1.0 if local.x < 0.0 else 1.0) if not occupied else -1.0
	if not available_door(side):
		return
	var door := car.access_point(side)
	if door.distance_to(global_position) > (5.4 if occupied else VehicleTraffic.ASSIGN_RANGE):
		return
	var path := PackedVector3Array([door])
	if not walking_path_clear(global_position, door):
		path.clear()
		var from_side := -1.0 if local.x < 0.0 else 1.0
		var turn_orders := [-2.66, 2.66] if local.z < 0.0 else [2.66, -2.66]
		for edge in turn_orders:
			var near := car.to_global(Vector3(from_side * 1.41, 0, edge))
			var far := car.to_global(Vector3(side * 1.41, 0, edge))
			if walking_path_clear(global_position, near) and walking_path_clear(near, far) and walking_path_clear(far, door):
				path = PackedVector3Array([near, far, door])
				break
		if path.is_empty():
			return
	car_door_side = side
	car_has_driver = occupied
	car_driver_released = false
	car_walk_points = path
	car_stuck_seconds = 0.0
	car_phase = CarPhase.APPROACHING
	car_time = 0.0
	attack_age = -1.0
	queued_attack = -1
	reset_weapon_view()
	set_crouched(false)
	nearby_vehicle = null

func walking_path_clear(from: Vector3, to: Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = overhead_check
	query.exclude = [get_rid()]
	query.collision_mask = 1 | Sedan.VEHICLE_LAYER | 16
	query.transform.origin = from + Vector3.UP * (STANDING * 0.5 + 0.065)
	query.motion = Vector3(to.x - from.x, 0, to.z - from.z)
	var space := get_world_3d().direct_space_state
	return space.cast_motion(query)[0] > 0.985

func approach_vehicle(delta: float) -> void:
	var step := car_walk_points[0] - global_position
	step.y = 0.0
	if step.length_squared() < 0.011:
		car_walk_points.remove_at(0)
		if car_walk_points.is_empty():
			if available_door(car_door_side):
				start_boarding_pose()
			else:
				leave_car()
			return
		step = car_walk_points[0] - global_position
		step.y = 0.0
	var motion := step.limit_length(3.05 * delta) / delta
	velocity = Vector3(motion.x, velocity.y - 22.0 * delta, motion.z)
	var heading := atan2(-motion.x, -motion.z)
	avatar.rotation.y = lerp_angle(avatar.rotation.y, heading, 1.0 - exp(-10.0 * delta))
	move_and_slide()
	var actual := get_real_velocity()
	var pace := Vector2(actual.x, actual.z).length()
	avatar.animate(pace, false, false, not is_on_floor(), false, actual.y, delta)
	update_camera(delta)
	car_stuck_seconds = car_stuck_seconds + delta if pace < 0.15 else 0.0
	car_time += delta
	if car_stuck_seconds > 0.75 or car_time > 6.2:
		leave_car()

func start_boarding_pose() -> void:
	unlock_time = 0.0
	car_from = car.to_local(global_position)
	car_phase = CarPhase.ENTERING
	car_time = 0.0
	cancel_reload()
	velocity = Vector3.ZERO
	car.speed = 0.0
	collider.set_deferred("disabled", true)
	camera_arm.add_excluded_object(car.get_rid())
	car.windshield_crash.connect(launch_through_windshield)
	car.driver_jolt.connect(launch_from_car_collision)

func animate_boarding(fraction: float, delta: float) -> void:
	if car.bike_fallen: car.lift_bike(fraction)
	var open := smoothstep(0.06, 0.31 if car_has_driver else 0.36, fraction) * (1.0 - smoothstep(0.83, 1.0, fraction))
	car.open_door(open, car_door_side)
	var seated := smoothstep(0.63 if car_has_driver else 0.32, 0.96, fraction)
	var fit := car_from.lerp(car.seat_point(), seated)
	fit.y += sin(PI * seated) * 0.17
	global_position = car.to_global(fit)
	var turn := 1.38 * car_door_side
	avatar.rotation.y = car.rotation.y + turn * (1.0 - seated)
	if car.bike: avatar.riding_pose(0.0,seated)
	else: avatar.vehicle_pose(seated, car_door_side * sin(PI * seated), 0.0)
	var reach := smoothstep(0.03, 0.21, fraction) * (1.0 - smoothstep(0.55 if car_has_driver else 0.30, 0.68 if car_has_driver else 0.45, fraction))
	var pull := smoothstep(0.25, 0.43, fraction) * (1.0 - smoothstep(0.54, 0.64, fraction)) if car_has_driver else 0.0
	avatar.action_joint("upper_arm_r", Vector3(1.13 - pull * 0.23, -0.17, 0.18), reach)
	avatar.action_joint("forearm_r", Vector3(0.47 - pull * 0.20, 0, 0.16), reach)
	avatar.action_joint("upper_arm_l", Vector3(1.11, 0.23, -0.17), pull)
	avatar.action_joint("spine", Vector3(-0.62 * pull, 0.16, 0.0), pull)
	if car_has_driver and is_instance_valid(car.ai_driver):
		var pushed := smoothstep(0.32, 0.62, fraction)
		var landing := Vector3(car_door_side * 1.37, 0.04, car.door_z + 0.78)
		car.ai_driver.position = car.seat_point().lerp(landing, pushed)
		car.ai_driver.position.y += sin(PI * pushed) * 0.12
		car.ai_driver.rotation.y = -car_door_side * pushed * 1.09
		car.ai_driver.vehicle_pose(1.0 - pushed * 0.81, car_door_side * pushed * 0.62, 0.0)
		if fraction >= 0.63 and not car_driver_released:
			vehicle_traffic.release_ai_driver(car, car_door_side)
			car_driver_released = true
	update_car_camera(delta)

func available_door(side: float) -> bool:
	var point := car.access_point(side)
	var shape := PhysicsShapeQueryParameters3D.new()
	shape.shape = overhead_check
	shape.transform.origin = point + Vector3.UP * (STANDING * 0.5 + 0.045)
	shape.exclude = [get_rid(), car.get_rid()]
	shape.collision_mask = 1 | 2 | Sedan.VEHICLE_LAYER | 16
	var space := get_world_3d().direct_space_state
	if not space.intersect_shape(shape, 1).is_empty():
		return false
	var floor_probe := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.35, point - Vector3.UP * 0.65, 1, shape.exclude)
	if space.intersect_ray(floor_probe).is_empty():
		return false
	var path := PhysicsRayQueryParameters3D.create(car.position + car.global_basis.x * side * 0.69 + Vector3.UP * 0.68,
		point + Vector3.UP * 0.68, shape.collision_mask, shape.exclude)
	return space.intersect_ray(path).is_empty()

func animate_car_door(boarding: bool, fraction: float, delta: float) -> void:
	var progress := clampf(fraction, 0.0, 1.0)
	var step := smoothstep(0.18, 0.90, progress)
	var seated := step if boarding else 1.0 - step
	car.open_door(smoothstep(0.04, 0.28, progress) * (1.0 - smoothstep(0.74, 1.0, progress)), car_door_side)
	var outside := car_from if boarding else car.to_local(car.access_point(car_door_side))+Vector3.UP*0.025
	var fit := outside.lerp(car.seat_point(), seated)
	fit.y += sin(PI * seated) * 0.16
	global_position = car.to_global(fit)
	var turn := car_door_side * (1.23 if boarding else -1.37)
	avatar.rotation.y = car.rotation.y + turn * (1.0 - seated)
	if car.bike: avatar.riding_pose(0.0,seated)
	else: avatar.vehicle_pose(seated, car_door_side * sin(PI * seated), 0)
	update_car_camera(delta)

func animate_jump_from_door(fraction: float, delta: float) -> void:
	var step := smoothstep(0.10, 1.0, fraction)
	car.open_door(smoothstep(0.0, 0.65, fraction), car_door_side)
	var outer := Vector3(car_door_side * 1.11, 0.35, car.door_z + 0.09)
	global_position = car.to_global(car.seat_point().lerp(outer, step))
	avatar.rotation.y = car.rotation.y - car_door_side * step * 1.32
	avatar.vehicle_pose(1.0 - step * 0.69, car_door_side * step * 0.72, 0)
	avatar.action_joint("thigh_l", Vector3(0.72, 0.02, -0.18), step)
	avatar.action_joint("thigh_r", Vector3(0.36, 0.0, 0.10), step)
	avatar.action_joint("upper_arm_l", Vector3(0.55, 0.2, -0.9), step)
	avatar.action_joint("upper_arm_r", Vector3(0.82, -0.1, 0.55), step)
	update_car_camera(delta)

func receive_vehicle_hit(motion: Vector3, impact: float, vehicle: PhysicsBody3D) -> bool:
	if not active or flying or impact < 3.8 or car_phase >= CarPhase.ENTERING or recovery_age >= 0.0 or is_instance_valid(ragdoll):
		return false
	if is_instance_valid(car):
		leave_car()
	velocity = motion.limit_length(29.0) * 0.87 + Vector3.UP * clampf(impact * 0.33, 1.65, 5.2)
	fall_peak = position.y
	avatar.action_joint("spine", Vector3(0.43, 0.12, 0.18), 0.84)
	avatar.action_joint("upper_arm_l", Vector3(0.65, 0.0, -0.78), 0.92)
	avatar.action_joint("upper_arm_r", Vector3(0.72, 0.0, 0.91), 0.92)
	begin_fall()
	ragdoll.clear_vehicle_temporarily(vehicle)
	ragdoll.bodies[1].apply_torque_impulse(Vector3.UP.cross(motion.normalized()) * minf(impact * 0.48, 10.0))
	update_camera(0.016)
	health = maxi(0, health - mitigated_damage(clampi(roundi(impact * 1.1), 5, 70)))
	hit_by_driver.emit(vehicle)
	return true

func launch_from_car_collision(launch: Vector3) -> void:
	if is_instance_valid(car) and car.bike and car.bike_tumbling:
		if car_phase == CarPhase.ENTERING and car_time < 0.45:
			leave_car()
			return
		var bike := car
		var start := bike.suspension_body.to_global(bike.seat_point())
		var facing := bike.rotation.y
		last_safe_position = bike.access_point(car_door_side)
		leave_car()
		global_position = start
		fall_peak = position.y
		avatar.rotation.y = facing
		avatar.riding_pose()
		avatar.show()
		velocity = launch
		begin_fall()
		bike.separate_rider(ragdoll, launch)
		update_camera(0.016)
		return
	if not is_instance_valid(car) or car_phase < CarPhase.DRIVER:
		return
	var vehicle := car
	var side := signf(launch.dot(vehicle.global_basis.x))
	if is_zero_approx(side):
		side = -1.0
	if not available_door(side):
		side *= -1.0
	if not available_door(side):
		return
	var exit := vehicle.access_point(side)
	var outward := vehicle.global_basis.x * side
	var facing := vehicle.rotation.y
	leave_car()
	global_position = exit + Vector3.UP * 0.22
	last_safe_position = exit
	fall_peak = global_position.y
	avatar.rotation.y = facing - side * 0.72
	avatar.vehicle_pose(0.28, side * 0.55, 0.0)
	vehicle.open_door(0.62, side)
	vehicle.create_tween().tween_method(vehicle.open_door.bind(side), 0.62, 0.0, 0.55)
	velocity = launch.limit_length(23.0) * 0.79 + outward * 3.6 + Vector3.UP * 2.7
	begin_fall()
	ragdoll.clear_vehicle_temporarily(vehicle)
	update_camera(0.016)

func launch_through_windshield(launch: Vector3, _contact: Vector3) -> void:
	if not is_instance_valid(car) or car_phase < CarPhase.DRIVER:
		return
	health = maxi(0, health - mitigated_damage(clampi(roundi(launch.length() * 2.0), 20, 85)))
	var vehicle := car
	var start := vehicle.to_global(Vector3(-0.37, 0.26, -0.68))
	var facing := vehicle.rotation.y
	var safe := vehicle.access_point(-1.0 if available_door(-1.0) else 1.0)
	leave_car()
	global_position = start
	last_safe_position = safe
	fall_peak = position.y
	avatar.rotation.y = facing
	avatar.windshield_pose()
	velocity = launch.limit_length(32.0) * 0.82 + Vector3.UP * 2.0
	begin_fall()
	ragdoll.clear_vehicle_temporarily(vehicle)
	avatar.show()
	update_camera(0.016)

func start_car_exit() -> void:
	if is_instance_valid(car) and car.water_sinking:
		var exit:Vector3=car.to_global(Vector3(-1.6,0.4,0.0))
		var water = water_system
		if is_instance_valid(water):
			for offset in [Vector3(-1.6,0,0), Vector3(1.6,0,0), Vector3(0,0,1.8), Vector3(0,0,-1.8), Vector3.ZERO]:
				var candidate:Vector3=car.to_global(offset)
				candidate.y=0.1
				if water.exposed_water(candidate):
					exit=candidate
					break
		exit.y=0.10
		leave_car()
		global_position=exit
		velocity=Vector3.UP*1.5
		avatar.show()
		if is_instance_valid(water):water.update_player(self,0.0)
		return
	var side := -1.0 if available_door(-1.0) else 1.0
	if not available_door(side):
		return
	car_door_side = side
	car_phase = CarPhase.EXITING
	car_time = 0.0
	var motion := car.world_velocity()
	car_exit_velocity = motion if motion.length_squared() > 5.65 * 5.65 else Vector3.ZERO

func finish_car_exit() -> void:
	if not available_door(car_door_side):
		car.open_door(0.0, car_door_side)
		car_phase = CarPhase.DRIVER
		return
	var exit := car.access_point(car_door_side) + Vector3.UP * 0.04
	var outward := car.global_basis.x * car_door_side
	var vehicle := car
	var launch := vehicle.world_velocity() if car_exit_velocity != Vector3.ZERO else Vector3.ZERO
	var jumped := car_exit_velocity != Vector3.ZERO
	var side := car_door_side
	leave_car()
	global_position = exit
	last_safe_position = exit
	fall_peak = position.y
	if jumped:
		global_position += Vector3.UP * 0.24
		velocity = launch * 0.94 + outward * 4.7 + Vector3.UP * 2.1
		vehicle.open_door(0.9, side)
		vehicle.create_tween().tween_method(vehicle.open_door.bind(side), 0.9, 0.0, 0.54)
		begin_fall()
		ragdoll.clear_vehicle_temporarily(vehicle)
	else:
		velocity = Vector3.ZERO
		avatar.animate(0, false, false, false, false, 0, 1.0)
		collider.set_deferred("disabled", false)

func leave_car() -> void:
	if is_instance_valid(car):car.set_driver_window(false)
	if is_instance_valid(rude_finger):rude_finger.hide()
	cancel_reload()
	attack_age=-1.0
	avatar.rotation.x=0.0
	avatar.rotation.z=0.0
	if is_instance_valid(car):
		if car.windshield_crash.is_connected(launch_through_windshield):
			car.windshield_crash.disconnect(launch_through_windshield)
		if car.driver_jolt.is_connected(launch_from_car_collision):
			car.driver_jolt.disconnect(launch_from_car_collision)
		if car.driver == self:
			car.driver = null
		if car.reserved_by == self:
			car.reserved_by = null
		if is_instance_valid(car.ai_driver):
			car.reset_driver_pose()
		car.open_door(0.0, car_door_side)
		camera_arm.remove_excluded_object(car.get_rid())
	car = null
	car_phase = CarPhase.FOOT
	car_time = 0.0
	car_walk_points.clear()
	car_has_driver = false
	car_exit_velocity = Vector3.ZERO
	collider.set_deferred("disabled", false)

func update_car_camera(delta: float) -> void:
	aim_amount = 0.0
	(camera_arm.get_child(0) as Camera3D).fov = HIP_FOV
	camera_manual = maxf(0.0, camera_manual - delta)
	if camera_manual <= 0.0 and not Input.is_action_pressed("secondary"):
		yaw = lerp_angle(yaw, car.rotation.y, 1.0 - exp(-delta * 4.5))
		pitch = lerpf(pitch, -0.22 if camera_mode != 2 else -0.07, 1.0 - exp(-delta * 3.5))
	orient_camera()
	var close := camera_mode == 2 and car_phase == CarPhase.DRIVER
	var pivot := Vector3.UP * 1.105 - car.global_basis.z * 0.13 if close else car.global_position - global_position + Vector3.UP * 1.85
	if car.truck and not close: pivot.y += 0.78
	rig.position = rig.position.lerp(pivot, 1.0 - exp(-delta * 9.0))
	var reach := 0.08 if close else (3.8 if camera_mode == 1 else 5.4)
	camera_arm.spring_length = move_toward(camera_arm.spring_length, reach, delta * 13.0)
	avatar.visible = not close or camera_arm.get_hit_length() > 0.45
	avatar.show_open_right_hand(true)
	armed_world.hide()
	armed_view.hide()
	left_fist.hide()
	armed_view.update_view_arm()
	left_fist.update_view_arm()

func update_drive_by(delta:float) -> void:
	var raised:bool=Input.is_action_pressed("secondary") and not weapon_selecting and not custody_lock and not Input.is_action_pressed("inspect_map")
	var pistol:bool=weapon==Weapon.PISTOL and owns_weapon(Weapon.PISTOL)
	car.set_driver_window(raised)
	rude_finger.visible=raised and not pistol and weapon==Weapon.FISTS and avatar.visible
	if raised and (pistol or weapon==Weapon.FISTS):
		avatar.action_joint("spine",Vector3(0.02,0.12,-0.18),0.7)
		if not pistol:
			avatar.action_joint("upper_arm_l",Vector3(0.20,0.0,-1.45),1.0)
			avatar.action_joint("forearm_l",Vector3(0.15,0.0,-0.25),1.0)
			avatar.action_joint("hand_l",Vector3(0,0,-0.75),1.0)
	if pistol and raised:
		var center := avatar.skeleton.get_bone_global_pose(avatar.bones.spine)*Vector3(0,0.291,0.003)
		avatar.place_arm(1,center+Vector3(0.038,-0.035,-0.36),Basis(Vector3.UP,1.22)*Basis(Vector3.RIGHT,PI*0.5))
		avatar.show_open_right_hand(false)
		armed_world.visible=avatar.visible
		if not avatar.visible:
			armed_view.visible=true
			armed_view.position=Vector3(0.19,-0.235,-0.46)
			armed_view.rotation=Vector3(0.0,0.0,-0.18)
		update_reload(delta)
		update_attack(delta)
		armed_view.update_view_arm()
	elif reload_age>=0.0:
		update_reload(delta)
	elif attack_age>=0.0:
		update_attack(delta)

func begin_fall() -> void:
	if is_instance_valid(ragdoll):
		return
	close_parachute()
	cancel_consumable()
	attack_age = -1.0
	queued_attack = -1
	if health <= 0:
		cancel_reload()
	elif reload_age >= 0.0:
		# update_reload resumes with the same progress after recovery.
		handling_sound.stream_paused = true
	reset_weapon_view()
	collider.set_deferred("disabled", true)
	ragdoll = Ragdoll.new()
	add_child(ragdoll)
	ragdoll.impact.connect(on_body_impact)
	if is_instance_valid(impact_effects):
		ragdoll.impact.connect(impact_effects.body_impact)
	ragdoll.start(avatar.skeleton, velocity, is_instance_valid(impact_effects))
	recovery_retry = 0.0
	var right := rig.global_basis.x
	ragdoll.bodies[1].apply_torque_impulse(right * 2.45)

func on_body_impact(_point: Vector3, _normal: Vector3, speed: float) -> void:
	if speed < 7.5 or Time.get_ticks_msec() - last_injury_ms < 650:
		return
	last_injury_ms = Time.get_ticks_msec()
	health = maxi(0, health - mitigated_damage(clampi(roundi((speed-6.0)*4.0), 4, 100)))

func take_blast(impulse: Vector3, impact: float) -> void:
	if not active or custody_lock:
		return
	if impact >= 9.0:
		health = 0
	else:
		health = maxi(0,health-mitigated_damage(roundi(impact*5.0)))
	if is_instance_valid(riding_tram):
		riding_tram.exit_player(false)
	if is_instance_valid(car) and car_phase>=CarPhase.ENTERING:
		var vehicle:=car
		var exit:=vehicle.access_point(car_door_side)+Vector3.UP*0.35
		leave_car()
		global_position=exit
		avatar.show()
	if not is_instance_valid(ragdoll) and car_phase < CarPhase.ENTERING:
		velocity = impulse
		begin_fall()
	elif is_instance_valid(ragdoll):
		for limb in ragdoll.bodies:
			if is_instance_valid(limb):
				limb.apply_central_impulse(impulse * limb.mass)

func use_armor_plate() -> bool:
	if armor_plates <= 0 or armor <= 0 or armor >= 100 or health <= 0:
		return false
	if hands_busy() or consumable_age >= 0.0 or car_phase >= CarPhase.APPROACHING or is_instance_valid(ragdoll) or recovery_age >= 0.0:
		return false
	armor_plates -= 1
	armor = mini(100, armor + 50)
	return true

func use_medicine() -> bool:
	if medicine <= 0 or health <= 0 or health >= 100:
		return false
	return start_consumable("medicine")

func drink_active(id: String) -> bool:
	return drink_left.has(id)

func champagne_tempo() -> float:
	return CHAMPAGNE_PLAYER_SPEED / CHAMPAGNE_SCALE if drink_active("champagne") else 1.0

func update_drinks(elapsed: float) -> void:
	for id in drink_left.keys():
		var remaining := float(drink_left[id]) - elapsed
		if remaining > 0.0:
			drink_left[id] = remaining
		else:
			drink_left.erase(id)
			if id == "champagne":
				get_parent().refresh_time_scale()

func use_food(id:String) -> bool:
	if not Food.ITEMS.has(id) or int(food_inventory.get(id,0))<=0 or health<=0:return false
	return start_consumable(id)

func start_consumable(id:String) -> bool:
	if hands_busy(): return false
	if consumable_age>=0.0 or flying or car_phase>=CarPhase.APPROACHING or is_instance_valid(ragdoll) or recovery_age>=0.0 or (is_instance_valid(riding_tram) and not can_use_tram_weapon()):return false
	consumable=id
	consumable_age=0.0
	for prop in [consumable_world,consumable_view]:
		for child in prop.get_children():child.queue_free()
		var model:=preload("res://item_model.gd").new()
		prop.add_child(model)
		model.build(id)
	attack_age=-1.0
	queued_attack=-1
	cancel_reload()
	armed_view.set_item(false,false,false)
	armed_world.set_item(false,false,false)
	armed_view.grenade.hide()
	return true

func make_consumable_prop(parent:Node3D) -> Node3D:
	var prop:=Node3D.new()
	parent.add_child(prop)
	prop.position=Vector3(0.0,0.04,-0.035)
	prop.hide()
	return prop

func cancel_consumable() -> void:
	consumable_age=-1.0
	consumable=""
	if is_instance_valid(consumable_world):consumable_world.hide()
	if is_instance_valid(consumable_view):consumable_view.hide()
	if is_instance_valid(armed_view):
		armed_view.set_item(weapon==Weapon.KNIFE,weapon==Weapon.PISTOL,is_long_gun())
		armed_world.set_item(weapon==Weapon.KNIFE,weapon==Weapon.PISTOL,is_long_gun())
		reset_weapon_view()

func update_consumable(delta:float) -> void:
	if consumable_age<0.0:return
	consumable_age+=delta
	var lift:=smoothstep(0.10,0.48,consumable_age)*(1.0-smoothstep(1.05,1.50,consumable_age))
	if hands_busy():
		cancel_consumable()
		return
	var drink := consumable in Food.DRINKS or consumable in ["water","cola","juice"]
	var neck := avatar.skeleton.get_bone_global_pose(avatar.bones.neck)
	var low := neck.origin+Vector3(0.205,-0.435,-0.25)
	var mouth := neck*Vector3(0,0.075,-0.155)
	if drink: mouth += Vector3(0,-0.065,-0.065)
	if consumable=="medicine": mouth.z+=0.038
	var hand := Basis(Vector3.UP,0.58*lift)*Basis(Vector3.RIGHT,PI*0.5)
	consumable_world.position=Vector3(0,-0.055,-0.055)
	consumable_world.basis=hand.inverse()*Basis(Vector3.RIGHT,0.92*lift if drink else 0.0)
	avatar.place_arm(1,low.lerp(mouth,lift)-hand*consumable_world.position,hand)
	avatar.show_open_right_hand(true)
	armed_view.position=FIST_REST.lerp(Vector3(0.038,-0.158,-0.235),lift)
	armed_view.rotation=Vector3(0.52*lift if drink else 0.0,0,0)
	armed_world.hide()
	consumable_world.visible=avatar.visible
	consumable_view.visible=armed_view.visible
	armed_view.update_view_arm()
	if consumable_age<1.5:return
	if consumable=="medicine" and medicine>0:
		medicine-=1
		health=mini(100,health+40)
	elif Food.ITEMS.has(consumable) and int(food_inventory.get(consumable,0))>0:
		food_inventory[consumable]-=1
		if food_inventory[consumable]<=0:food_inventory.erase(consumable)
		if consumable in Food.DRINKS:
			drink_left[consumable] = DRINK_DURATION
			if consumable == "champagne":
				get_parent().refresh_time_scale()
		else:
			var food: Dictionary = Food.ITEMS[consumable]
			health=mini(100,health+int(food.heal))
			if food.healthy:
				healthy_streak=mini(healthy_streak+1,3)
			else:
				healthy_streak=0
				body_weight=minf(24.0,body_weight+1.5)
	cancel_consumable()

func update_body_shape(delta:float) -> void:
	var stage:=obesity_stage()
	var width:=1.0+stage*0.10+minf(gym_strength*0.009,0.18)
	var depth := 1.0+stage*0.13+minf(gym_strength*0.004,0.08)
	var scale_now := avatar.scale
	if not is_equal_approx(scale_now.x,width) or not is_equal_approx(scale_now.z,depth):
		avatar.scale = Vector3(move_toward(scale_now.x,width,delta*0.10),scale_now.y,move_toward(scale_now.z,depth,delta*0.10))
	if is_instance_valid(belly):
		var target := Vector3(0.31,0.30,0.17+stage*0.09) if stage>0 else Vector3.ZERO
		if not belly.scale.is_equal_approx(target):
			belly.scale = belly.scale.move_toward(target,delta*0.15)
			belly.visible = belly.scale.length_squared()>0.0001

func obesity_stage() -> int:
	var result:=0
	for threshold in [5.0,11.0,18.0]:
		if body_weight>=threshold:result+=1
	return result

func movement_speed(running:bool, is_crouched:bool) -> float:
	if is_crouched:return 1.85
	return (7.4 if running else 4.1)*(1.0+minf(gym_speed*0.012,0.24))*(1.0-obesity_stage()*0.08)

func jump_speed() -> float:
	return 8.1*(1.0-obesity_stage()*0.075)

func mitigated_damage(amount:int, shot:=false) -> int:
	var reduction:=minf(obesity_stage()*0.035+gym_defense*0.008,0.35)
	var remaining:=maxi(1,roundi(amount*(1.0-reduction)))
	if armor>0:
		var absorbed:=mini(armor,remaining if shot else roundi(remaining*0.70))
		armor-=absorbed
		remaining-=absorbed
		if armor<=0 and is_instance_valid(armor_visual):armor_visual.hide()
	return maxi(0 if shot else 1,remaining)

func build_armor_visual() -> void:
	var mount:=BoneAttachment3D.new()
	mount.bone_name="spine"
	avatar.skeleton.add_child(mount)
	armor_visual = preload("res://gear_mesh.gd").attach(mount,"vest")
	armor_visual.hide()

func build_belly() -> void:
	var attachment:=BoneAttachment3D.new()
	attachment.bone_name="spine"
	avatar.skeleton.add_child(attachment)
	belly=MeshInstance3D.new()
	var mesh:=SphereMesh.new()
	mesh.radius=0.5
	mesh.height=1.0
	mesh.radial_segments=16
	mesh.rings=8
	belly.mesh=mesh
	belly.material_override=avatar.materials.shirt
	attachment.add_child(belly)
	belly.position=Vector3(0,-0.035,-0.105)
	belly.scale=Vector3.ZERO
	belly.hide()

func change_gym_outfit() -> void:
	gym_outfit=not gym_outfit
	avatar.set_gym_outfit(gym_outfit)
	var pieces:Array=[]
	for hand in [armed_view,left_fist]:
		if is_instance_valid(hand.sleeve_view):pieces.append(hand.sleeve_view)
		if is_instance_valid(hand.cuff_view):pieces.append(hand.cuff_view)
	if gym_outfit:
		gym_hand_colors.clear()
		for part in pieces:
			var mat:=part.material_override as StandardMaterial3D
			gym_hand_colors.append(mat.albedo_color)
			mat.albedo_color=avatar.materials.skin.albedo_color
	else:
		for i in mini(pieces.size(),gym_hand_colors.size()):
			(pieces[i].material_override as StandardMaterial3D).albedo_color=gym_hand_colors[i]
		gym_hand_colors.clear()

func push_bodies(direction: Vector3, effort: float, delta: float) -> void:
	var space := get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = push_probe
	var center := global_position + Vector3.UP * 0.23
	query.transform = Transform3D(Basis.IDENTITY, center + direction * 0.28)
	query.collision_mask = 4
	var nudged: Dictionary = {}
	for result in space.intersect_shape(query, 14):
		var object := result.collider as RigidBody3D
		var fallen := object.get_parent() as Ragdoll
		if fallen == null or nudged.has(fallen):
			continue
		var path := PhysicsRayQueryParameters3D.create(center, object.global_position, 1, [get_rid()])
		if not space.intersect_ray(path).is_empty():
			continue
		nudged[fallen] = true
		fallen.nudge(direction, effort, delta)

func update_fall(delta: float) -> void:
	var hip := ragdoll.center()
	global_position = hip - Vector3.UP * 0.29
	ragdoll.follow_skeleton(delta)
	update_camera(delta)
	if hip.y < -8:
		reset_to_home()
		return
	# Let the fall finish even when a limb keeps jittering against a corner.
	var hip_motion := ragdoll.bodies[0].linear_velocity
	var supported := ragdoll.settled() or (ragdoll.elapsed >= 5.6 and hip_motion.length() < 2.0) or (ragdoll.elapsed >= 10.0 and absf(hip_motion.y) < 1.4)
	if not supported:
		return
	recovery_retry -= delta
	if recovery_retry > 0.0:
		return
	recovery_retry = 0.18
	var space := get_world_3d().direct_space_state
	var reach := 2.65 if ragdoll.elapsed >= 5.6 else 1.28
	if ragdoll.has_meta("bike_ejection"):
		hip = preload("res://bike_crash.gd").recovery_anchor(space, hip)
	var spot := Recovery.find_spot(space, hip, overhead_check, get_rid(), reach)
	recovery_low = false
	if spot.is_empty():
		spot = Recovery.find_spot(space, hip, low_clearance, get_rid(), reach)
		recovery_low = not spot.is_empty()
	if spot.is_empty():
		if ragdoll.elapsed < 10.0:
			return
		# A truly wedged body can still regain the last known place it stood.
		spot = Recovery.find_spot(space, last_safe_position + Vector3.UP * 0.25, overhead_check, get_rid(), 2.15)
		if spot.is_empty():
			reset_to_home()
			return
		clear_ragdoll()
		global_position = spot.position
		velocity = Vector3.ZERO
		fall_peak = position.y
		return
	global_position = spot.position
	var direction := -ragdoll.bodies[0].global_basis.z
	var flat := Vector2(direction.x, direction.z)
	if flat.length_squared() > 0.04:
		avatar.rotation.y = atan2(-direction.x, -direction.z)
	recovery.capture(avatar, ragdoll)
	ragdoll.release()
	ragdoll = null
	recovery_age = 0.0
	velocity = Vector3.ZERO
	update_recovery(0)

func update_recovery(delta: float) -> void:
	recovery_age += delta
	recovery.apply(avatar, recovery_age, recovery_low)
	update_camera(delta)
	if recovery_age >= RECOVERY_DURATION:
		finish_recovery()

func finish_recovery(check_space := true) -> void:
	recovery_age = -1.0
	recovery.finish(avatar)
	set_crouched(check_space and (recovery_low or not can_stand()))
	collider.set_deferred("disabled", false)
	fall_peak = position.y
	avatar.animate(0, false, crouched, false, false, 0, 1.0)

func clear_ragdoll() -> void:
	ragdoll.release()
	ragdoll = null
	set_crouched(false)
	collider.set_deferred("disabled", false)
	avatar.animate(0, false, false, false, false, 0, 1.0)
