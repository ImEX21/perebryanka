extends Node3D

const Held = preload("res://knife_model.gd")
var city: Node3D
var items: Array[Node3D] = []
var scan := 0.0

func _physics_process(delta: float) -> void:
	if not is_instance_valid(city) or not city.player.active:
		return
	scan -= delta
	if scan<=0:
		scan=0.15
		for cop in city.crowd.agents:
			if cop.is_police and cop.dead and not cop.has_meta("pistol_dropped"):
				var at: Vector3=cop.ragdoll.center() if is_instance_valid(cop.ragdoll) else cop.global_position
				if drop_at(at, bool(cop.get_meta("swat_rifle",false))):
					cop.set_meta("pistol_dropped",true)
		for car in city.vehicles.cars:
			if not car.police:
				continue
			if car.driver_dead and not car.has_meta("driver_pistol_dropped"):
				car.set_meta("driver_pistol_dropped",true)
				drop_at(car.access_point(-1.0))
			if car.partner_health<=0 and not car.has_meta("partner_pistol_dropped"):
				car.set_meta("partner_pistol_dropped",true)
				drop_at(car.access_point(1.0))
	for item in items:
		if is_instance_valid(item):
			item.rotate_y(delta*0.7)

func drop_at(at: Vector3, rifle := false) -> bool:
	var floor := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*1.5,at-Vector3.UP*5,1))
	if floor.is_empty():
		return false
	var pickup:=Node3D.new()
	add_child(pickup)
	pickup.global_position=floor.position+Vector3.UP*0.18
	pickup.set_meta("rifle",rifle)
	if rifle:
		pickup.position.y += 0.045
		var model = preload("res://rifle_model.gd").new()
		pickup.add_child(model)
		items.append(pickup)
		return true
	var sidearm := preload("res://gear_mesh.gd").sidearm(false)
	pickup.add_child(sidearm)
	sidearm.scale = Vector3.ONE*1.65
	sidearm.position.z = 0.095
	items.append(pickup)
	return true

func near_item() -> Node3D:
	if not is_instance_valid(city.player) or city.player.flying or is_instance_valid(city.player.car):
		return null
	for item in items:
		if is_instance_valid(item) and item.global_position.distance_squared_to(city.player.global_position)<2.2*2.2:
			return item
	return null

func collect() -> bool:
	var item:=near_item()
	if not is_instance_valid(item):
		return false
	items.erase(item)
	item.queue_free()
	var hero=city.player
	var rifle: bool = item.get_meta("rifle", false)
	var duplicate: bool = hero.receive_weapon_item("rifle" if rifle else "pistol", hero.RIFLE_MAGAZINE_SIZE if rifle else hero.MAGAZINE_SIZE)
	var label := "М4" if rifle else "Пистолет"
	city.police.show_found(label + (" (лишний экземпляр)" if duplicate else ""))
	return true

func clear_drops() -> void:
	for item in items:
		if is_instance_valid(item):
			item.queue_free()
	items.clear()
