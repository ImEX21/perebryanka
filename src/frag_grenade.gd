extends RigidBody3D

var thrower:Node3D
var police_throw := false
var fuse:=2.8

func _ready() -> void:
	collision_layer=16
	collision_mask=1|2|8
	mass=0.45
	var collision:=CollisionShape3D.new()
	var ball:=SphereShape3D.new()
	ball.radius=0.075
	collision.shape=ball
	add_child(collision)
	var body:=preload("res://item_model.gd").new()
	add_child(body)
	body.build("grenade")
	var contact:=PhysicsMaterial.new()
	contact.bounce=0.25
	contact.friction=0.8
	physics_material_override=contact

func _physics_process(delta:float) -> void:
	fuse-=delta
	if fuse<=0.0:detonate()

func exposed(at:Vector3, target:Node3D) -> bool:
	if not police_throw: return true
	var ray := PhysicsRayQueryParameters3D.create(at,target.global_position+Vector3.UP,1|8)
	var cover := get_world_3d().direct_space_state.intersect_ray(ray)
	return cover.is_empty() or cover.collider == target

func detonate() -> void:
	set_physics_process(false)
	var world:=get_parent()
	if police_throw and (world.police.booking or world.player.health<=0 or not world.police.can_open_fire()):
		queue_free()
		return
	var at:=global_position
	var fx:=preload("res://car_wreck_fx.gd").new()
	world.add_child(fx)
	fx.global_position=at
	fx.burst()
	var sound:=AudioStreamPlayer3D.new()
	sound.stream=preload("res://audio/car/blast.res")
	sound.unit_size=12
	sound.max_distance=100
	fx.add_child(sound)
	sound.play()
	get_tree().create_timer(3.0).timeout.connect(fx.queue_free)
	var hero: Node3D = world.player if police_throw else thrower
	if is_instance_valid(hero):
		var gap:=at.distance_to(hero.global_position)
		if gap<7.0 and exposed(at,hero):
			var direction:Vector3=at.direction_to(hero.global_position)
			var power := maxf(0.0,15.0-gap)
			if police_throw: power = 8.0*(1.0-gap/7.0)
			hero.take_blast((direction+Vector3.UP*0.65)*maxf(0.0,12.0-gap),power)
		for npc in world.crowd.agents:
			if not is_instance_valid(npc) or npc.dead:continue
			var distance:float=at.distance_to(npc.global_position)
			if distance>=7.0 or not exposed(at,npc):continue
			var direction:Vector3=(at.direction_to(npc.global_position)+Vector3.UP*0.35).normalized()
			if npc.receive_vehicle_hit(direction*14.0,22.0-distance*2.0,self) and not police_throw:
				thrower.offense.emit(npc,npc.dead)
		for car in world.vehicles.cars:
			if not is_instance_valid(car):continue
			var distance:float=at.distance_to(car.global_position)
			if distance<7.0 and exposed(at,car):
				var impulse:Vector3=(at.direction_to(car.global_position)+Vector3.UP*0.5).normalized()*maxf(0.0,14.0-distance)
				car.take_blast(impulse,maxf(0.0,10.0-distance))
	queue_free()
