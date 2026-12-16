extends CharacterBody3D

signal spoke(phrase: String, duration: float)
signal injured(source: Vector3)

const ImpactEffects = preload("res://impact_effects.gd")
const Recovery = preload("res://character_recovery.gd")
const RoadVehicle = preload("res://sedan.gd")
const Ragdoll = preload("res://character_ragdoll.gd")
const Character = preload("res://teen_character.gd")
const HeldItem = preload("res://knife_model.gd")
const SHOT_AUDIO := preload("res://audio/shot.res")
const PUNCH_AUDIO := preload("res://audio/punch.res")
static var neural_voices:Dictionary = {}

enum Response { RUN, SURRENDER, FIGHT }
enum Reaction { NONE, TURN, HANDS_UP, DEFEND }
enum Arms { FISTS, KNIFE, PISTOL }
const PHRASES := [
	"Так, ещё в магазин зайти надо.", "Ключи взял, телефон на месте.",
	"Успею, если пойду через двор.", "Надо вечером позвонить.",
	"Где же я припарковался?", "Опять за хлебом забыл зайти.",
	"Ветер сегодня с реки тянет.",
	"На остановке опять расписание поменяли.",
	"Хорошо, что дождь закончился.",
	"Через сквер будет быстрее.",
	"Вечером надо вынести мусор.",
	"Сколько же сегодня народу на рынке.",
	"Надо было взять зонт.",
	"Автобус только что ушёл.",
	"Схожу вдоль набережной, пока светло.",
	"Где тут ближайшая аптека?",
	"Трамвай вроде скоро будет.",
	"Пойду за кофе, пока есть время.",
	"Сегодня во дворе наконец тихо.",
	"В следующий раз возьму сумку побольше.",
	"Надо полить цветы, как домой приду.",
	"Сосед опять велосипед в подъезде оставил.",
	"Ещё пять минут, и буду дома.",
	"Кажется, я чек на кассе оставил."
]
const VOICES := [
	preload("res://audio/crowd/line0.res"), preload("res://audio/crowd/line1.res"),
	preload("res://audio/crowd/line2.res"), preload("res://audio/crowd/line3.res"),
	preload("res://audio/crowd/line4.res"), preload("res://audio/crowd/line5.res"),
	preload("res://audio/crowd/line6.res"), preload("res://audio/crowd/line7.res"),
	preload("res://audio/crowd/line8.res"), preload("res://audio/crowd/line9.res"),
	preload("res://audio/crowd/line10.res"), preload("res://audio/crowd/line11.res"),
	preload("res://audio/crowd/line12.res"), preload("res://audio/crowd/line13.res"),
	preload("res://audio/crowd/line14.res"), preload("res://audio/crowd/line15.res"),
	preload("res://audio/crowd/line16.res"), preload("res://audio/crowd/line17.res"),
	preload("res://audio/crowd/line18.res"), preload("res://audio/crowd/line19.res"),
	preload("res://audio/crowd/line20.res"), preload("res://audio/crowd/line21.res"),
	preload("res://audio/crowd/line22.res"), preload("res://audio/crowd/line23.res")
]

const PAIN_NAMES := ["Ай!", "Ох!", "Ах!", "Ух!", "Ай-ай!", "Ох!"]
const PAIN_VOICES := [
	preload("res://audio/pain/line0.res"), preload("res://audio/pain/line1.res"),
	preload("res://audio/pain/line2.res"), preload("res://audio/pain/line3.res"),
	preload("res://audio/pain/line4.res"), preload("res://audio/pain/line5.res")
]

const PANIC_NAMES := ["А-а!", "Помогите!", "Ой, нет!", "Кто-нибудь, помогите!"]
const PANIC_VOICES := [
	preload("res://audio/panic/line0.res"), preload("res://audio/panic/line1.res"),
	preload("res://audio/panic/line2.res"), preload("res://audio/panic/line3.res")
]
const PLEAS := [
	"Не стреляй, пожалуйста!", "Я сдаюсь! Руки поднял!",
	"Пожалуйста, не надо!", "Спокойно... я ничего не делаю."
]
const PLEA_VOICES := [
	preload("res://audio/surrender/line0.res"), preload("res://audio/surrender/line1.res"),
	preload("res://audio/surrender/line2.res"), preload("res://audio/surrender/line3.res")
]

var style: Dictionary = {}
var voice_variant := 0
var avatar: Character
var speaker: AudioStreamPlayer3D
var collider: CollisionShape3D
var impact_effects: ImpactEffects
var ragdoll: Ragdoll
var recovery := Recovery.new()
var recovery_age := -1.0
var gets_up_after_hit := false
var health := 100
var dead := false
var blood_pool_placed := false
var pool_check_in := 0.0
var fear := 0.0
var threat := Vector3.ZERO
var normal_speed := 1.38
var node := -1
var from_node := -1
var next_node := -1
var next_axis := -1
var crossing := false
var route := PackedVector3Array()
var entrance_steps := PackedVector3Array()
var leaving_entrance := false
var arrived_inside := false
var done := false
var speed := 1.38
var talk_in := 12.0
var allow_line: Callable
var stuck := 0.0
var walking_detour := PackedVector3Array()
var walk_probe_cooldown := 0.0
var avoidance := Vector3.ZERO
var avoid_in := 0.0
var detour_goal := Vector3.INF
var walk_query: PhysicsShapeQueryParameters3D
var blocked_from := -1
var blocked_to := -1
var blocked_for := 0.0
var entrance_retry := 0.0
var punches := 0
var stride_time := 0.0
var panic_delay := -1.0
var panic_cooldown := 0.0
var bleeding_left := 0.0
var bleed_travel := 0.0
var bleed_gap := 0.0
var threat_response := Response.RUN
var reaction := Reaction.NONE
var arms := Arms.FISTS
var threat_actor: CharacterBody3D
var reaction_age := 0.0
var threatened_for := 0.0
var counter_age := -1.0
var counter_item: HeldItem
var counter_sound: AudioStreamPlayer3D
var counter_left := false
var is_police := false
var workplace: Node3D
var on_shift := false
var idle_pose_elapsed := 0.0
var distant_elapsed := 0.0
var step_scale := 1.0
var walk_pose_elapsed := 0.0
var detained := false
var calling := false
var telephone: MeshInstance3D

func _ready() -> void:
	voice_variant=randi_range(0,1)
	is_police = style.get("officer", false)
	collision_layer = 2
	collision_mask = 1 | 2 | 4 | 8 | 16 | 32
	floor_snap_length = 0.20
	collider = CollisionShape3D.new()
	var profile := CapsuleShape3D.new()
	profile.radius = 0.20
	profile.height = 1.73 * style.height
	collider.position.y = profile.height * 0.5
	collider.shape = profile
	add_child(collider)
	normal_speed = speed
	avatar = Character.new()
	avatar.appearance = style
	avatar.scale = Vector3(style.width, style.height, style.width)
	add_child(avatar)
	if is_police:
		add_badge()
	speaker = AudioStreamPlayer3D.new()
	if AudioServer.get_bus_index("Voices") >= 0: speaker.bus = "Voices"
	speaker.unit_size = 2.1
	speaker.max_distance = 17.0
	speaker.volume_db = -9.0
	speaker.position.y = 1.59 * style.height
	add_child(speaker)

func say(index: int) -> bool:
	return not speaker.playing and say_allowed(PHRASES[index], voice_recording("crowd",index,VOICES[index]), -9.0, style.voice_pitch)

func equip_swat_armor() -> void:
	if has_meta("swat"):return
	set_meta("swat",true)
	var mount:=BoneAttachment3D.new()
	mount.bone_name="spine"
	avatar.skeleton.add_child(mount)
	preload("res://gear_mesh.gd").attach(mount,"swat")

func voice_recording(group:String,index:int,fallback:AudioStream) -> AudioStream:
	var key:="%s/%s/%d" % ["a" if voice_variant==0 else "b",group,index]
	if not neural_voices.has(key):
		var path:="res://audio/neural/%s/%s/line%d.mp3" % ["a" if voice_variant==0 else "b",group,index]
		neural_voices[key]=load(path) if ResourceLoader.exists(path) else fallback
	return neural_voices[key]

func say_allowed(phrase: String, voice: AudioStream, volume: float, pitch: float) -> bool:
	if allow_line.is_valid() and not allow_line.call(phrase):
		return false
	speaker.stop()
	speaker.volume_db = volume
	speaker.stream = voice
	speaker.pitch_scale = pitch
	speaker.play()
	spoke.emit(phrase, voice.get_length() / pitch)
	return true

func move_body(target: Vector3, delta: float, moving: bool, pose_period := 1) -> void:
	var direction := target - position
	direction.y = 0
	var motion := direction.limit_length(speed * delta) / delta if moving else Vector3.ZERO
	velocity.x = motion.x
	velocity.z = motion.z
	if get_meta("water_swimming",false):
		velocity.x*=0.55
		velocity.z*=0.55
		velocity.y=clampf(velocity.y+((0.008-1.08-global_position.y)*13.0-velocity.y*5.2)*delta,-7.0,4.0)
	elif not is_on_floor():
		velocity.y -= 22.0 * delta
	if motion.length_squared() > 0.04:
		rotation.y = lerp_angle(rotation.y, atan2(-motion.x, -motion.z), 1.0 - exp(-delta * 10.0))
	# A blocked slide identifies a step. Avoid sweeping the capsule twice
	# on every unobstructed stride.
	if is_on_floor() and (is_on_wall() or stuck > 0.0) and velocity.y<=0.0 and not get_meta("water_swimming",false):
		step_up_small_obstacle(Vector3(velocity.x,0,velocity.z)*delta)
	# CharacterBody3D integrates one physics tick internally. For a batched
	# distant stride, sweep the full interval and expose speed in m/s.
	velocity *= step_scale
	move_and_slide()
	velocity /= step_scale
	var actual := get_real_velocity() / step_scale
	var ground_speed := Vector2(actual.x, actual.z).length()
	walk_pose_elapsed += delta
	if pose_period <= 1 or (Engine.get_physics_frames()+get_instance_id())%pose_period == 0 or not is_on_floor():
		avatar.animate(ground_speed, fear > 0.0, false, not is_on_floor(), false, actual.y, walk_pose_elapsed)
		walk_pose_elapsed = 0.0
	if get_meta("water_swimming",false):
		var stroke:=sin(Time.get_ticks_msec()*0.006)
		for side in [-1,1]:
			var key: String = "_l" if side<0 else "_r"
			avatar.action_joint("upper_arm"+key,Vector3(1.0+stroke*side*0.55,0,side*0.5),0.8)
	stuck = stuck + delta if moving and ground_speed < 0.12 else 0.0
	stride_time += delta
	update_bleeding(delta, ground_speed)

func step_up_small_obstacle(motion:Vector3) -> void:
	if motion.length_squared()<0.00001 or not test_move(global_transform,motion):return
	var height:=0.30
	var above:=global_transform.translated(Vector3.UP*height)
	if test_move(global_transform,Vector3.UP*height) or test_move(above,motion):return
	var radius:float=(collider.shape as CapsuleShape3D).radius
	var ahead:=global_position+motion.normalized()*(radius+0.12)+motion
	var query:=PhysicsRayQueryParameters3D.create(ahead+Vector3.UP*height,ahead-Vector3.UP*0.04,collision_mask,[get_rid()])
	var hit:=get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or hit.normal.y<0.7:return
	var rise:float=hit.position.y-global_position.y
	if rise>0.025 and rise<=0.27:
		move_and_collide(Vector3.UP*(rise+0.025))

func play_pain() -> void:
	play_reaction(PAIN_NAMES, PAIN_VOICES, -3.5,"pain")

func play_reaction(lines: Array, recordings: Array, volume: float, group:String) -> void:
	var start := randi_range(0, lines.size() - 1)
	for offset in lines.size():
		var index := (start + offset) % lines.size()
		if say_allowed(lines[index], voice_recording(group,index,recordings[index]), volume, style.voice_pitch * randf_range(0.98, 1.02)):
			return

func notice_threat(source: CharacterBody3D) -> void:
	if is_police or detained or dead or is_instance_valid(ragdoll) or recovery_age >= 0.0 or arrived_inside or fear > 0.0:
		return
	threat_actor = source
	threatened_for = maxf(threatened_for, 7.5 if reaction == Reaction.DEFEND else 3.0)
	if reaction == Reaction.NONE:
		reaction = Reaction.TURN
		reaction_age = 0.0

func update_confrontation(delta: float, crowd: Node3D) -> bool:
	if reaction == Reaction.NONE or crossing:
		return false
	threatened_for -= delta
	if not is_instance_valid(threat_actor) or not threat_actor.active or threat_actor.flying \
			or is_instance_valid(threat_actor.car) or global_position.distance_squared_to(threat_actor.global_position) > (75.0 * 75.0 if has_meta("security") else 27.0 * 27.0):
		end_confrontation()
		return false
	threat = threat_actor.global_position
	var flat := threat - global_position
	flat.y = 0.0
	var heading := atan2(-flat.x, -flat.z)
	reaction_age += delta
	match reaction:
		Reaction.TURN:
			rotation.y = rotate_toward(rotation.y, heading, delta * 8.5)
			move_body(position, delta, false)
			if reaction_age < 0.22 or absf(angle_difference(rotation.y, heading)) > 0.18:
				return true
			reaction_age = 0.0
			match threat_response:
				Response.RUN:
					panic_from(threat, 0.08)
				Response.SURRENDER:
					reaction = Reaction.HANDS_UP
					play_reaction(PLEAS, PLEA_VOICES, -5.0,"surrender")
				Response.FIGHT:
					reaction = Reaction.DEFEND
					threatened_for = 11.0
					if has_meta("security") or has_meta("gang"):
						set_meta("persistent_enemy",threat_actor)
					if arms != Arms.FISTS:
						draw_counter_item()
			return true
		Reaction.HANDS_UP:
			rotation.y = rotate_toward(rotation.y, heading, delta * 5.3)
			move_body(position, delta, false)
			var raised := smoothstep(0.0, 0.43, reaction_age)
			avatar.action_joint("spine", Vector3(-0.08, 0.0, 0.02), raised)
			for side in [-1, 1]:
				var key := "_l" if side < 0 else "_r"
				avatar.action_joint("upper_arm" + key, Vector3(0.18, 0.0, side * 1.91), raised)
				avatar.action_joint("forearm" + key, Vector3(0.19, 0.0, side * 1.22), raised)
				avatar.action_joint("hand" + key, Vector3(-0.21, side * 0.31, side * -0.18), raised)
			if threatened_for <= 0.0:
				panic_from(threat)
			return true
		Reaction.DEFEND:
			if threatened_for <= 0.0 and not has_meta("persistent_enemy"):
				panic_from(threat)
				return false
			update_counter(delta, crowd, flat.length(), heading)
			return true
	return false

func end_confrontation() -> void:
	if reaction == Reaction.DEFEND:
		speed = normal_speed
	reaction = Reaction.NONE
	threat_actor = null
	counter_age = -1.0
	if is_instance_valid(counter_item):
		counter_item.hide()
		counter_item.muzzle.hide()
		avatar.show_open_right_hand(true)

func draw_counter_item() -> void:
	if not is_instance_valid(counter_item):
		var grip := BoneAttachment3D.new()
		grip.bone_name = "hand_r"
		avatar.skeleton.add_child(grip)
		counter_item = HeldItem.new()
		counter_item.skin = avatar.materials["skin"]
		grip.add_child(counter_item)
		counter_item.rotation.x = -PI * 0.5
		counter_item.position = -(counter_item.basis * HeldItem.GRIP_WRIST)
	counter_item.set_item(arms == Arms.KNIFE, arms == Arms.PISTOL)
	counter_item.show()
	avatar.show_open_right_hand(false)

func update_counter(delta: float, crowd: Node3D, distance: float, heading: float) -> void:
	var reach := 12.0 if arms == Arms.PISTOL else (1.47 if arms == Arms.KNIFE else 1.15)
	var moving := counter_age < 0.0 and (distance > reach * 0.85 or not counter_path_clear())
	speed = 2.85
	var goal: Vector3 = crowd.walking_target(self, threat, delta) if moving else position
	move_body(goal, delta, moving)
	if not moving:
		rotation.y = rotate_toward(rotation.y, heading, delta * 10.0)
	var windup := 0.43 if arms == Arms.PISTOL else 0.30
	if counter_age < 0.0 and not moving and absf(angle_difference(rotation.y, heading)) < 0.24:
		counter_age = 0.0
		counter_left = not counter_left
	var progress := counter_age
	if counter_age >= 0.0:
		counter_age += delta
		if progress < windup and counter_age >= windup and distance <= reach and counter_path_clear():
			execute_counter()
		if counter_age > (1.43 if arms == Arms.PISTOL else 0.90):
			counter_age = -1.0
	var effort := smoothstep(0.0, windup, progress) * (1.0 - smoothstep(windup + 0.07, windup + 0.37, progress))
	if arms == Arms.FISTS:
		pose_counter_punch(progress, effort, windup, moving)
	else:
		var arm := 1.54 if arms == Arms.PISTOL else 0.58 + effort * 0.98
		avatar.action_joint("upper_arm_r", Vector3(arm, -0.17, 0.12), 1.0)
		avatar.action_joint("forearm_r", Vector3(lerpf(0.76, 0.18, effort), 0, 0.0), 1.0)
		avatar.action_joint("upper_arm_l", Vector3(0.82, 0.14, -0.18), 0.85)
		avatar.action_joint("forearm_l", Vector3(1.38, 0, -0.13), 0.85)
	if is_instance_valid(counter_item):
		counter_item.muzzle.visible = arms == Arms.PISTOL and counter_age >= windup and counter_age < windup + 0.05 and counter_sound != null and counter_sound.playing

func pose_counter_punch(progress: float, effort: float, windup: float, moving: bool) -> void:
	var load := smoothstep(0.0, windup * 0.64, progress) * (1.0 - smoothstep(windup * 0.65, windup, progress))
	var side := -1.0 if counter_left else 1.0
	var lead := "_l" if counter_left else "_r"
	var guard := "_r" if counter_left else "_l"
	var sway := sin(stride_time * 7.0) * (0.055 if moving else 0.028)
	avatar.action_joint("hips", Vector3(-0.10 * effort, side * (0.18 * effort - 0.13 * load), sway), 0.78)
	avatar.action_joint("spine", Vector3(-0.28 * effort + 0.11 * load, side * (0.47 * effort - 0.27 * load), -side * 0.13 * effort), 0.92)
	avatar.action_joint("neck", Vector3(0.13 + 0.10 * effort, -side * 0.29 * effort, 0), 0.80)
	avatar.action_joint("upper_arm" + lead, Vector3(0.90 + effort * 0.77 - load * 0.48, -side * (0.17 + effort * 0.40), side * (0.17 + load * 0.40)), 0.98)
	avatar.action_joint("forearm" + lead, Vector3(1.34 + 0.25 * load - effort * (1.12 if counter_left else 0.64), 0, -side * 0.16 * effort), 0.96)
	avatar.action_joint("upper_arm" + guard, Vector3(0.96 + load * 0.16, side * 0.23, -side * 0.15), 0.87)
	avatar.action_joint("forearm" + guard, Vector3(1.56 + 0.12 * load, 0, side * 0.14), 0.90)
	if not moving:
		avatar.action_joint("thigh" + lead, Vector3(0.19 * effort + 0.14 * load, 0, side * 0.14), 0.72)
		avatar.action_joint("shin" + lead, Vector3(-0.31 * load - 0.11 * effort, 0.0, 0.0), 0.67)

func add_badge() -> void:
	var clip := BoneAttachment3D.new()
	clip.bone_name = "spine"
	avatar.skeleton.add_child(clip)
	var plate := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = Vector3(0.072, 0.046, 0.007)
	plate.mesh = shape
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color("#baac75")
	metal.metallic = 0.35
	plate.material_override = metal
	clip.add_child(plate)
	plate.position = Vector3(-0.085, 0.23, -0.114)

func call_police(active: bool) -> void:
	calling = active
	if active and not is_instance_valid(telephone):
		var grip := BoneAttachment3D.new()
		grip.bone_name = "hand_r"
		avatar.skeleton.add_child(grip)
		telephone = MeshInstance3D.new()
		var phone := BoxMesh.new()
		phone.size = Vector3(0.048, 0.102, 0.012)
		telephone.mesh = phone
		var case_mat := StandardMaterial3D.new()
		case_mat.albedo_color = Color("#30343a")
		telephone.material_override = case_mat
		grip.add_child(telephone)
		telephone.position = Vector3(0.014, -0.04, -0.035)
	if is_instance_valid(telephone):
		telephone.visible = active

func pose_phone(delta: float) -> void:
	move_body(position, delta, false)
	avatar.action_joint("upper_arm_r", Vector3(1.02, -0.28, 0.55), 0.94)
	avatar.action_joint("forearm_r", Vector3(2.09, 0.04, -0.31), 0.96)
	avatar.action_joint("neck", Vector3(0.13, 0.07, -0.15), 0.81)

func counter_path_clear() -> bool:
	var start := global_position + Vector3.UP * 1.30
	var target := threat + Vector3.UP * (0.98 if threat_actor.crouched else 1.21)
	var query := PhysicsRayQueryParameters3D.create(start, target, 1 | 2 | 8 | 16 | 32, [get_rid(), threat_actor.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func execute_counter(land_hit := true) -> void:
	var hit: bool = land_hit and threat_actor.receive_npc_attack(global_position, arms != Arms.FISTS, arms == Arms.PISTOL, is_police)
	if not hit and arms != Arms.PISTOL:
		return
	if not is_instance_valid(counter_sound):
		counter_sound = AudioStreamPlayer3D.new()
		counter_sound.unit_size = 4.2
		counter_sound.max_distance = 49.0
		counter_sound.position.y = 1.25
		add_child(counter_sound)
	counter_sound.stream = SHOT_AUDIO if arms == Arms.PISTOL else PUNCH_AUDIO
	counter_sound.volume_db = -6.0 if arms == Arms.PISTOL else -11.0
	counter_sound.play()

func panic_from(source: Vector3, yell_delay := -1.0) -> void:
	if is_police or detained or is_instance_valid(ragdoll) or recovery_age >= 0.0 or arrived_inside:
		return
	end_confrontation()
	threat = source
	if not crossing and (fear <= 0.0 or done):
		done = false
		walking_detour.clear()
		entrance_steps.reverse()
		route = entrance_steps
		leaving_entrance = not route.is_empty()
		entrance_steps = PackedVector3Array()
		from_node = -1
		next_node = -1
		next_axis = -1
	fear = 12.0
	speed = 3.65
	if yell_delay >= 0.0 and panic_delay < 0.0 and panic_cooldown <= 0.0:
		panic_delay = yell_delay
		panic_cooldown = 5.5

func update_panic_sound(delta: float) -> void:
	panic_cooldown = maxf(0.0, panic_cooldown - delta)
	if panic_delay < 0.0:
		return
	panic_delay -= delta
	if panic_delay > 0.0:
		return
	panic_delay = -1.0
	play_reaction(PANIC_NAMES, PANIC_VOICES, -6.0,"panic")

func update_bleeding(delta: float, ground_speed: float) -> void:
	if bleeding_left <= 0.0:
		return
	bleeding_left = maxf(0.0, bleeding_left - delta)
	bleed_gap = maxf(0.0, bleed_gap - delta)
	if fear <= 0.0 or not is_on_floor() or ground_speed < 0.40 or not is_instance_valid(impact_effects):
		return
	bleed_travel += ground_speed * delta
	if bleed_travel >= 0.56 and bleed_gap <= 0.0:
		impact_effects.blood_drop(global_position, get_rid())
		bleed_travel = 0.0
		bleed_gap = 0.16

func receive_wound(contact: Dictionary, source: Vector3, direction: Vector3, blade: bool, gun_damage:=58, lethal:=false) -> bool:
	if get_meta("invulnerable",false):
		injured.emit(source)
		return false
	avatar.add_wound(contact, blade, impact_effects)
	bleeding_left = 15.0
	var already_dead := dead
	health = 0 if lethal or avatar.critical_hit(contact) else maxi(0, health - (38 if blade else gun_damage))
	dead = health <= 0
	if not already_dead:
		threat = source
		injured.emit(source)
		play_pain()
		panic_delay = -1.0
	if is_instance_valid(ragdoll):
		if dead:
			gets_up_after_hit = false
		push_hit_limb(contact, direction, 1.8 if blade else 3.8)
	elif dead or not blade or recovery_age >= 0.0:
		gets_up_after_hit = not dead
		start_ragdoll(direction * (1.5 if blade else 2.9) + Vector3.UP * 0.45)
	else:
		arrived_inside = false
		panic_from(source)
	return true

func receive_vehicle_hit(motion: Vector3, impact: float, vehicle: PhysicsBody3D) -> bool:
	if get_meta("invulnerable",false):return false
	if impact < 3.6 or recovery_age >= 0.0 or is_instance_valid(ragdoll):
		return false
	threat = vehicle.global_position
	injured.emit(threat)
	play_pain()
	panic_delay = -1.0
	gets_up_after_hit = impact < 9.0 or gets_up_after_hit
	if impact >= 17.0:
		dead = true
		health = 0
		gets_up_after_hit = false
	avatar.action_joint("spine", Vector3(0.5, 0.08, 0.10), 0.86)
	avatar.action_joint("upper_arm_l", Vector3(0.57, 0.0, -0.82), 0.91)
	avatar.action_joint("upper_arm_r", Vector3(0.61, 0.0, 0.87), 0.91)
	var direction := motion.normalized()
	var off_center := clampf((global_position - vehicle.global_position).dot(vehicle.global_basis.x), -0.8, 0.8)
	var lateral := vehicle.global_basis.x * off_center * minf(impact * 0.21, 4.4)
	var forward := direction * clampf(0.60 * motion.length() + 0.40 * impact, 4.0, 27.5)
	start_ragdoll(forward + lateral + Vector3.UP * clampf(impact * 0.37, 1.7, 6.7))
	ragdoll.clear_vehicle_temporarily(vehicle)
	var spin := Vector3.UP.cross(direction) * minf(impact * 0.55, 12.0) + direction * off_center * 4.0
	ragdoll.bodies[0].apply_torque_impulse(spin * 0.53)
	ragdoll.bodies[1].apply_torque_impulse(spin)
	return true

func receive_punch(contact: Dictionary, source: Vector3, direction: Vector3, strength:=1.0, lethal:=false) -> bool:
	if get_meta("invulnerable",false):
		injured.emit(source)
		return false
	if lethal and not dead:
		health = 0
		dead = true
		gets_up_after_hit = false
		injured.emit(source)
		play_pain()
		if not is_instance_valid(ragdoll):
			start_ragdoll(direction * 2.8 + Vector3.UP * 0.52)
			return true
	if is_instance_valid(ragdoll):
		push_hit_limb(contact, direction, 4.6*strength)
		return true
	punches += 2 if strength>=1.6 else 1
	play_pain()
	injured.emit(source)
	if (has_meta("security") or has_meta("gang")) and threat_response==Response.FIGHT and is_instance_valid(threat_actor):
		set_meta("persistent_enemy",threat_actor)
		if punches==1:return true
	if punches == 1 and recovery_age < 0.0:
		panic_from(source)
	else:
		threat = source
		gets_up_after_hit = true
		start_ragdoll((global_position - source).normalized() * 1.8*strength + Vector3.UP * 0.52)
	return true

func push_hit_limb(contact: Dictionary, direction: Vector3, strength: float) -> void:
	var index: int = avatar.bones[contact.bone]
	var limb := ragdoll.bodies[index]
	limb.apply_impulse(direction * strength, (contact.position as Vector3) - limb.global_position)

func ejected_in_crash(vehicle: PhysicsBody3D, motion: Vector3) -> void:
	if get_meta("invulnerable",false):return
	var road_vehicle := vehicle as RoadVehicle
	var is_rider := road_vehicle != null and road_vehicle.bike
	health = road_vehicle.driver_health if is_rider else 0
	dead = health <= 0
	gets_up_after_hit = not dead
	if is_rider:
		threat = road_vehicle.global_position
		avatar.riding_pose()
		start_ragdoll(motion)
		road_vehicle.separate_rider(ragdoll, motion)
		return
	avatar.windshield_pose()
	start_ragdoll(motion.limit_length(32.0) * 0.82 + Vector3.UP * 2.0)
	ragdoll.clear_vehicle_temporarily(vehicle)
	ragdoll.bodies[1].apply_torque_impulse(vehicle.global_basis.x * 2.45)

func pushed_from_car(vehicle: PhysicsBody3D, direction: Vector3) -> void:
	threat = vehicle.global_position
	gets_up_after_hit = true
	avatar.vehicle_pose(0.19, direction.dot(vehicle.global_basis.x) * 0.62, 0.0)
	start_ragdoll(direction * 3.1 + Vector3.UP * 1.0)
	ragdoll.clear_vehicle_temporarily(vehicle)
	ragdoll.bodies[1].apply_torque_impulse(Vector3.UP.cross(direction) * 3.0)

func start_ragdoll(launch: Vector3) -> void:
	end_confrontation()
	call_police(false)
	done = true
	recovery_age = -1.0
	collider.set_deferred("disabled", true)
	ragdoll = Ragdoll.new()
	add_child(ragdoll)
	if is_instance_valid(impact_effects):
		ragdoll.impact.connect(impact_effects.body_impact)
	ragdoll.start(avatar.skeleton, launch, is_instance_valid(impact_effects))

func update_ragdoll(delta: float) -> void:
	global_position = ragdoll.center() - Vector3.UP * 0.23
	ragdoll.follow_skeleton(delta)
	if dead:
		if not avatar.wounds.is_empty():
			update_blood_pool(delta)
		return
	if not gets_up_after_hit or not ragdoll.settled():
		return
	var hip := ragdoll.center()
	var space := get_world_3d().direct_space_state
	var reach := 1.28
	if ragdoll.has_meta("bike_ejection"):
		hip = preload("res://bike_crash.gd").recovery_anchor(space, hip)
		reach = 2.65 if ragdoll.elapsed > 5.6 else 1.28
	var spot := Recovery.find_spot(space, hip, collider.shape as CapsuleShape3D, get_rid(), reach)
	if spot.is_empty():
		return
	var direction := global_position - threat
	var yaw := atan2(-direction.x, -direction.z)
	global_position = spot.position
	rotation.y = yaw
	recovery.capture(avatar, ragdoll)
	ragdoll.release()
	ragdoll = null
	recovery_age = 0.0
	gets_up_after_hit = false
	velocity = Vector3.ZERO
	recovery.apply(avatar, 0.0)

func update_blood_pool(delta: float) -> void:
	if blood_pool_placed or not is_instance_valid(impact_effects):
		return
	pool_check_in -= delta
	if pool_check_in > 0.0:
		return
	pool_check_in = 0.23
	if ragdoll.settled():
		blood_pool_placed = impact_effects.begin_blood_pool(ragdoll.bodies[1].global_position)

func update_recovery(delta: float) -> void:
	recovery_age += delta
	recovery.apply(avatar, recovery_age)
	if recovery_age < Recovery.DURATION:
		return
	recovery.finish(avatar)
	recovery_age = -1.0
	collider.set_deferred("disabled", false)
	fear = 12.0
	speed = 3.65
	stuck = 0.0
	walking_detour.clear()
	done = false
	arrived_inside = false
	route.clear()
	if has_meta("persistent_enemy") and is_instance_valid(get_meta("persistent_enemy")):
		threat_actor=get_meta("persistent_enemy")
		threat_response=Response.FIGHT
		reaction=Reaction.TURN
		reaction_age=0.0
		fear=0.0
	entrance_steps.clear()
	leaving_entrance = false
	if not crossing:
		from_node = -1
		if next_node < 0 or next_axis >= 0:
			next_node = node
		next_axis = -1
