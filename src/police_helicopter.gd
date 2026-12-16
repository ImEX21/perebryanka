extends CharacterBody3D

const Crew = preload("res://teen_character.gd")
const WreckFX = preload("res://car_wreck_fx.gd")
var city: Node3D
var piloted := false
var summoned := false
var unmanned_falling := false
var pursuing := false
var dead := false
var rotor_health := 120.0
var pilot_health := 75.0
var rotor: Node3D
var tail_rotor: Node3D
var crew: Array[Node3D] = []
var rifles: Array[Node3D] = []
var fire_in := 2.0
var burst_left := 0
var gunner_health := [45.0,45.0]
var sound: AudioStreamPlayer3D
var rotor_sound: AudioStreamPlayer3D
var height_timer := 0.0
var safe_height := 48.0
var chase_offset := Vector3(18,0,18)
var hold_point := Vector3.INF
var motion := Vector3.ZERO
var rotor_power := 0.0
var engine_start_time := 0.0
var wreck_fx: Node3D

func _ready() -> void:
	collision_layer = 8
	collision_mask = 1 | 8 | 16 | 32
	var hull := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.7,2.2,6.3)
	hull.shape = box
	hull.position = Vector3(0,1.4,0)
	add_child(hull)
	var tail_collision := CollisionShape3D.new()
	var tail_box := BoxShape3D.new()
	tail_box.size = Vector3(0.6, 0.65, 3.7)
	tail_collision.shape = tail_box
	tail_collision.position = Vector3(0, 1.08, 3.5)
	add_child(tail_collision)
	var fin_collision := CollisionShape3D.new()
	var fin_box := BoxShape3D.new()
	fin_box.size = Vector3(0.25, 1.55, 0.65)
	fin_collision.shape = fin_box
	fin_collision.position = Vector3(0, 1.72, 5.15)
	add_child(fin_collision)
	var blades := CollisionShape3D.new()
	var disk := CylinderShape3D.new()
	disk.radius = 4.1
	disk.height = 0.26
	blades.shape = disk
	blades.position = Vector3(0,2.95,0)
	add_child(blades)
	if not hull_mesh: build_shared_meshes()
	attach_mesh(self,hull_mesh,Vector3.ZERO)
	for side in [-1,1]:
		var label:=Label3D.new()
		label.text = "БОРТ 01" if summoned else "МИЛИЦИЯ"
		label.font_size = 50
		label.pixel_size = 0.003
		label.outline_size = 2
		add_child(label)
		label.position = Vector3(side*1.04,1.55,1.65)
		label.rotation.y = side*PI*0.5
	rotor = attach_mesh(self, rotor_mesh, Vector3(0,2.93,0))
	tail_rotor = attach_mesh(self, tail_mesh, Vector3(0.17,1.68,5.1))
	for index in (3 if pursuing else 0):
		var person := Crew.new()
		var uniform: Dictionary = city.vehicles.officer_style()
		if index>0:
			uniform.merge({"jacket":"#202d32","shirt":"#303b40","trousers":"#202a31","trim":"#1b2428"},true)
		person.appearance = uniform
		person.position = [Vector3(-0.49,0.73,-0.85),Vector3(-0.72,0.80,0.55),Vector3(0.72,0.80,0.55)][index]
		add_child(person)
		person.scale = Vector3.ONE*0.76
		person.vehicle_pose(1.0,0.0,0.0)
		crew.append(person)
		if index>0:
			person.rotation.y = PI*0.5 if index==1 else -PI*0.5
			var rifle := Node3D.new()
			rifle.position=Vector3(-1.07 if index==1 else 1.07,1.35,0.55)
			rifle.rotation.y = person.rotation.y
			add_child(rifle)
			var model = preload("res://rifle_model.gd").new()
			# The seated crew and their props share the same scale and local pose.
			person.add_child(model)
			model.position = Vector3(0,0.93,-0.27)
			var palm := Basis(Vector3.RIGHT,PI*0.5)
			person.place_arm(1,Vector3(0.046,0.85,-0.18),palm)
			person.place_arm(-1,Vector3(-0.04,0.878,-0.407),Basis(Vector3.UP,-0.55)*palm)
			rifles.append(rifle)
	sound = AudioStreamPlayer3D.new()
	sound.stream = preload("res://audio/shot.res")
	sound.max_distance = 110
	sound.volume_db = -5
	add_child(sound)
	rotor_sound = AudioStreamPlayer3D.new()
	var rotor_stream := preload("res://audio/helicopter_rotor.wav").duplicate() as AudioStreamWAV
	rotor_stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	rotor_stream.loop_begin = 0
	rotor_stream.loop_end = rotor_stream.data.size() / 2
	rotor_sound.stream = rotor_stream
	rotor_sound.max_distance = 240.0
	rotor_sound.unit_size = 28.0
	rotor_sound.volume_db = -6.0
	add_child(rotor_sound)

func material(color:String) -> StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_color=Color(color)
	m.roughness=0.68
	return m

# Build once for the whole fleet. Each moving rotor has its own transform.
static var hull_mesh: ArrayMesh
static var rotor_mesh: ArrayMesh
static var tail_mesh: ArrayMesh
static var rotor_stream: AudioStreamWAV

func attach_mesh(parent:Node3D, model:Mesh, at:Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = model
	node.position = at
	parent.add_child(node)
	return node

class Panels:
	var surfaces := {}

	func append(mesh: Mesh, transform: Transform3D, paint: Material) -> void:
		if not surfaces.has(paint):
			var surface := SurfaceTool.new()
			surface.begin(Mesh.PRIMITIVE_TRIANGLES)
			surface.set_material(paint)
			surfaces[paint] = surface
		surfaces[paint].append_from(mesh,0,transform)

	func part(at:Vector3,size:Vector3,paint:Material,roll:=0.0) -> void:
		var box := BoxMesh.new()
		box.size = size
		append(box,Transform3D(Basis(Vector3.BACK,roll),at),paint)

	func finish() -> ArrayMesh:
		var mesh := ArrayMesh.new()
		for surface:SurfaceTool in surfaces.values():
			surface.commit(mesh)
		surfaces.clear()
		return mesh

func build_shared_meshes() -> void:
	var batch := Panels.new()
	var white := material("#d9ddd8")
	var blue := material("#285578")
	var dark := material("#263943")
	var metal := material("#252e31")
	# Separate cabin panels leave real openings on both sides for the gunners.
	batch.part(Vector3(0,0.69,0.20),Vector3(2.12,0.24,3.35),white)
	batch.part(Vector3(0,2.18,0.20),Vector3(2.12,0.22,3.35),white)
	batch.part(Vector3(0,1.42,-1.05),Vector3(2.02,1.40,0.75),white)
	batch.part(Vector3(0,1.42,1.65),Vector3(2.02,1.40,0.55),white)
	batch.part(Vector3(0,0.86,0.37),Vector3(1.88,0.12,2.05),dark)
	for side in [-1,1]:
		batch.part(Vector3(side*1.0,1.45,-0.52),Vector3(0.12,1.35,0.14),white)
		batch.part(Vector3(side*1.0,1.45,1.35),Vector3(0.12,1.35,0.14),white)
		batch.part(Vector3(side*0.74,1.045,0.55),Vector3(0.45,0.39,0.48),dark)
	batch.part(Vector3(0,1.08,3.45),Vector3(0.48,0.53,4.0),white)
	batch.part(Vector3(0,1.72,5.15),Vector3(0.17,1.55,0.62),blue)
	for side in [-1,1]:
		batch.part(Vector3(side*1.04,0.88,0.20),Vector3(0.06,0.15,3.3),blue)
		batch.part(Vector3(side*1.0,0.25,0),Vector3(0.10,0.10,4.65),metal)
		batch.part(Vector3(side*0.77,0.56,0.9),Vector3(0.09,0.62,0.10),metal,side*0.55)
	var dome := SphereMesh.new()
	dome.radius=0.92
	dome.height=1.84
	dome.radial_segments=18
	dome.rings=8
	batch.append(dome,Transform3D(Basis.from_scale(Vector3(1.05,0.73,1.13)),Vector3(0,1.52,-1.60)),dark)
	var mast_mesh := CylinderMesh.new()
	mast_mesh.top_radius = 0.13
	mast_mesh.bottom_radius = 0.18
	mast_mesh.height = 0.68
	batch.append(mast_mesh,Transform3D(Basis.IDENTITY,Vector3(0,2.60,0)),metal)
	hull_mesh = batch.finish()
	batch.part(Vector3.ZERO, Vector3(0.48,0.22,0.48), metal)
	batch.part(Vector3.ZERO,Vector3(8.0,0.08,0.23),metal)
	batch.part(Vector3.ZERO,Vector3(0.23,0.08,8.0),metal)
	rotor_mesh = batch.finish()
	batch.part(Vector3.ZERO,Vector3(0.10,1.35,0.12),metal)
	batch.part(Vector3.ZERO,Vector3(0.10,0.12,1.35),metal)
	tail_mesh = batch.finish()
	rotor_stream = preload("res://audio/helicopter_rotor.wav").duplicate() as AudioStreamWAV
	rotor_stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	rotor_stream.loop_begin = 0
	rotor_stream.loop_end = rotor_stream.data.size() / 2

func _physics_process(delta:float) -> void:
	if not city.player.active or dead:
		return
	var engine_running:bool = (summoned or bool(city.player.helicopter_key_owned)) if piloted else (pursuing or pilot_health<=0)
	if pursuing and not piloted:
		rotor_power=1.0
		engine_start_time=1.0
	else:
		engine_start_time=engine_start_time+delta if engine_running else 0.0
		if not engine_running or engine_start_time>=0.8:
			rotor_power=move_toward(rotor_power,1.0 if engine_running else 0.0,delta*(0.25 if engine_running else 0.12))
	if engine_running and not rotor_sound.playing:
		rotor_sound.play()
	elif not engine_running and rotor_sound.playing:
		rotor_sound.stop()
	rotor_sound.pitch_scale = 0.62 if pilot_health<=0 else lerpf(0.55,1.0,rotor_power)
	if engine_running:
		rotor.rotate_y(delta*(27.0*rotor_power if pilot_health>0 else 5.0))
		tail_rotor.rotate_x(delta*30.0*rotor_power)
	if piloted:
		unmanned_falling=false
		var ready:=engine_running and rotor_power>=0.98
		var turn := (float(Input.is_action_pressed("move_left"))-float(Input.is_action_pressed("move_right"))) if ready else 0.0
		rotation.y += turn*delta*1.1
		var throttle := (float(Input.is_action_pressed("move_forward"))-float(Input.is_action_pressed("move_back"))) if ready else 0.0
		var lift := (float(Input.is_action_pressed("jump"))-float(Input.is_action_pressed("crouch"))) if ready else 0.0
		var target := -global_basis.z*throttle*27.0 + Vector3.UP*lift*12.0
		motion = motion.move_toward(target,delta*14.0)
	elif pursuing and pilot_health>0 and hold_point != Vector3.INF and city.police.bank_waiting:
		var to_post := hold_point-global_position
		var horizontal := Vector3(to_post.x,0,to_post.z)
		var desired := horizontal.limit_length(28.0)
		# Stay above the rooftops en route, descend over the bank.
		desired.y = 0.0 if horizontal.length_squared()>45.0*45.0 else clampf(to_post.y,-8.0,8.0)
		motion = motion.move_toward(desired,delta*8.0)
		var center: Vector3 = city.police.bank_cordon.bank.global_position
		rotation.y = rotate_toward(rotation.y,atan2(global_position.x-center.x,global_position.z-center.z),delta*0.9)
	elif pursuing and pilot_health>0 and city.police.stars>=5:
		height_timer -= delta
		if height_timer <= 0:
			height_timer=0.65
			var from: Vector3 = city.player.global_position+Vector3.UP*180
			var to: Vector3 = city.player.global_position+Vector3.UP*2
			var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from,to,1,[get_rid()]))
			safe_height = maxf(city.player.global_position.y+22.0,(hit.position.y+13.0) if not hit.is_empty() else 45.0)
		var target:Vector3 = city.player.global_position+chase_offset
		target.y = safe_height+chase_offset.y
		if global_position.distance_squared_to(target)>115.0*115.0:
			target.y = maxf(target.y,65.0+chase_offset.y)
		var delta_to := target-global_position
		var horizontal := Vector3(delta_to.x,0,delta_to.z)
		var desired := horizontal.limit_length(27.0 + 3.0 / 3.6)+Vector3.UP*clampf(delta_to.y,-8.0,8.0)
		motion = motion.move_toward(desired,delta*7.0)
		if horizontal.length()>4.0:
			rotation.y = rotate_toward(rotation.y,atan2(-horizontal.x,-horizontal.z),delta*0.55)
		fire_in -= delta
		if fire_in<=0 and global_position.distance_to(city.player.global_position)<100 and (is_instance_valid(crew[1]) or is_instance_valid(crew[2])):
			if burst_left<=0:
				burst_left = 3
			shoot()
			burst_left -= 1
			fire_in = 0.13 if burst_left>0 else randf_range(1.7,2.7)
	elif pilot_health<=0 or unmanned_falling:
		motion.y -= 17.0*delta
		rotation.z = move_toward(rotation.z,0.55,delta*0.4)
	else:
		motion = motion.move_toward(Vector3.ZERO,delta*8.0)
	if motion.length_squared() < 0.01:
		return
	var hit := move_and_collide(motion*delta)
	var at:=global_position
	var bounds=preload("res://map_bounds.gd")
	var x:=clampf(at.x,bounds.MIN_X+5.0,bounds.MAX_X-5.0)
	var z:=clampf(at.z,bounds.MIN_Z+5.0,bounds.MAX_Z-5.0)
	if x!=at.x:motion.x=0.0
	if z!=at.z:motion.z=0.0
	if x!=at.x or z!=at.z:global_position=Vector3(x,at.y,z)
	if hit != null:
		var normal := hit.get_normal()
		# A level touchdown at the normal descent speed is safe. Compare only
		# the velocity into the surface, so sliding over a roof is not a crash.
		var impact_speed := maxf(0.0, -motion.dot(normal))
		var other:=hit.get_collider()
		if is_instance_valid(other) and other.name=="MapBoundaries":
			motion=motion.slide(normal)
			return
		if is_instance_valid(other) and other.has_method("explode") and other.get_script()==get_script() and impact_speed>4.0:
			other.explode()
			explode()
			return
		var landing := normal.dot(Vector3.UP) > 0.7
		var impact_limit := 13.5 if landing else 7.0
		if pilot_health<=0 or impact_speed>impact_limit:
			explode()
		else:
			motion = motion.slide(normal)*0.65
			if landing and unmanned_falling:
				unmanned_falling=false
				motion=Vector3.ZERO

func shoot() -> void:
	if not city.police.can_open_fire(): return
	var hero = city.player
	var living: Array[Node3D] = []
	for i in 2:
		if is_instance_valid(crew[i+1]) and can_gunner_fire(rifles[i],hero.global_position+Vector3.UP):
			living.append(rifles[i])
	if living.is_empty():
		return
	var from: Vector3 = living.pick_random().global_position
	var hit_player := randf() < 0.08
	var to:Vector3 = hero.global_position+Vector3.UP
	var query := PhysicsRayQueryParameters3D.create(from,to,1,[get_rid(),hero.get_rid()])
	if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		return
	if not hit_player:
		to += Vector3(randf_range(-4.0,4.0),randf_range(-2.0,3.0),randf_range(-4.0,4.0))
	sound.pitch_scale=randf_range(0.93,1.05)
	sound.play()
	var tracer := MeshInstance3D.new()
	var line := ImmediateMesh.new()
	var line_mat := StandardMaterial3D.new()
	line_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line_mat.albedo_color = Color("#ffe1a8")
	line.surface_begin(Mesh.PRIMITIVE_LINES,line_mat)
	line.surface_add_vertex(to_local(from))
	line.surface_add_vertex(to_local(to))
	line.surface_end()
	tracer.mesh=line
	add_child(tracer)
	get_tree().create_timer(0.08).timeout.connect(tracer.queue_free)
	if hit_player and hero.health>0:
		if is_instance_valid(hero.car):
			hero.receive_car_shot(from,get_rid())
		elif is_instance_valid(hero.piloted_heli):
			hero.shot_hit.emit(global_position)
			hero.health=maxi(0,hero.health-hero.mitigated_damage(10,true))
		else:
			hero.receive_npc_attack(global_position,true,true,true)

func can_gunner_fire(rifle:Node3D, target:Vector3) -> bool:
	var muzzle:=to_local(rifle.global_position)
	var aim:=to_local(target)
	# Each gunner fires only outward through their own side opening.
	return signf(muzzle.x)*(aim.x-muzzle.x)>0.05

func receive_helicopter_hit(at:Vector3) -> void:
	if dead or not pursuing:
		return
	var local := to_local(at)
	if local.y>2.55:
		rotor_health-=10.0
		if rotor_health<=0:
			pilot_health=0
	elif absf(local.x)>0.6 and local.z> -0.5 and local.z<1.4 and local.y>0.8:
		var index := 0 if local.x<0 else 1
		if is_instance_valid(crew[index+1]):
			gunner_health[index] -= 25.0
			if gunner_health[index]<=0:
				kill_gunner(index)
	elif local.z < -0.55 and local.y>0.7:
		pilot_health-=25.0
	else:
		rotor_health-=2.0

func kill_gunner(index: int) -> void:
	var person = crew[index+1]
	if not is_instance_valid(person):
		return
	var officer = city.crowd.spawn_agent(-1,person.global_position,city.vehicles.officer_style())
	officer.set_meta("swat_rifle",true)
	officer.ejected_in_crash(self,motion+Vector3((index*2-1)*3.0,0,0))
	person.queue_free()
	crew[index+1] = null
	rifles[index].hide()

func explode() -> void:
	if dead:
		return
	dead = true
	var origin := global_position
	if piloted:
		city.player.health = 0
		city.get_node("PoliceAir").leave_helicopter(true)
	wreck_fx=WreckFX.new()
	get_parent().add_child(wreck_fx)
	wreck_fx.global_position=origin
	wreck_fx.scale=Vector3.ONE*1.65
	var explosion_sound := AudioStreamPlayer3D.new()
	explosion_sound.name = "HelicopterExplosionSound"
	explosion_sound.stream = preload("res://audio/car/blast.res")
	explosion_sound.max_distance = 220.0
	explosion_sound.unit_size = 24.0
	explosion_sound.volume_db = 1.0
	wreck_fx.add_child(explosion_sound)
	explosion_sound.play()
	wreck_fx.burst()
	get_tree().create_timer(5.0).timeout.connect(wreck_fx.queue_free)
	var hero = city.player
	var gap:float=hero.global_position.distance_to(origin)
	if gap<18.0:
		hero.take_blast((hero.global_position-origin).normalized()*20.0+Vector3.UP*6.0,15.0 if gap<11 else 8.0)
	for index in crew.size():
		if not is_instance_valid(crew[index]):
			continue
		var officer = city.crowd.spawn_agent(-1,origin+Vector3(index-1,1.5,index*0.4),city.vehicles.officer_style())
		if index>0:
			officer.set_meta("swat_rifle",true)
		officer.ejected_in_crash(self,motion+Vector3(randf_range(-12,12),randf_range(4,11),randf_range(-12,12)))
	queue_free()
