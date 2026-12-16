extends "res://civic_building.gd"

const GOLD_KEY_CHANCE := 0.30
const CASH_PER_BUNDLE := 125
const PICKUP_TIME := 0.62
const RESET_DISTANCE := 100.0
const DRILL_TIME := 15.0
const DRILL_POINT := Vector3(0,0,-2.0)
const DRILL_REACH := 1.7
const TABLE_ROWS := [0.20,3.0]
var station:Node3D
var city:Node3D
var unlocked:=false
var opened:=false
var drilling:=-1.0
var awaiting_return := false
var trespassing := false
var basement_door: AnimatableBody3D
var door_tween: Tween
var picking_item: Node3D
var pickup_age := 0.0
var pickup_origin := Vector3.ZERO
var crates_taken:=[false,false,false]
var cash_visuals:Array=[]
var crate_visuals:Array=[]
var rack_visuals:Array[Node3D]=[]
var vault_door:StaticBody3D
var drill_visual:Node3D
var bank_key: Node3D

func configure(parent_station:Node3D) -> void:
	station=parent_station
	city=station.get_parent().get_parent()
	walls=StaticBody3D.new()
	add_child(walls)
	part(Vector3(0,-0.10,0),Vector3(14,0.20,16),"#6e7471",true)
	part(Vector3(0,3.2,0),Vector3(14,0.20,16),"#505c5d",true)
	for side in [-1.0,1.0]:
		part(Vector3(side*6.9,1.6,0),Vector3(0.20,3.2,16),"#87918d",true)
	for side in [-1.0,1.0]:
		part(Vector3(side*4.13,1.6,7.9),Vector3(5.74,3.2,0.20),"#87918d",true)
	part(Vector3(0,2.88,7.9),Vector3(2.52,0.64,0.20),"#87918d",true)
	build_basement_door()
	part(Vector3(0,1.6,-7.9),Vector3(14,3.2,0.20),"#87918d",true)
	for side in [-1.0,1.0]:
		part(Vector3(side*4.05,1.6,-3.0),Vector3(5.7,3.2,0.22),"#71817c",true)
	part(Vector3(0,2.85,-3),Vector3(2.4,0.70,0.22),"#71817c",true)
	vault_door=StaticBody3D.new()
	add_child(vault_door)
	vault_door.position=Vector3(0,1.2,-3)
	var collider:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=Vector3(2.25,2.4,0.20)
	collider.shape=box
	vault_door.add_child(collider)
	var mesh:=MeshInstance3D.new()
	var model:=BoxMesh.new()
	model.size=box.size
	mesh.mesh=model
	mesh.material_override=material("#364748")
	vault_door.add_child(mesh)
	drill_visual=preload("res://vault_drill.gd").new()
	add_child(drill_visual)
	drill_visual.position=Vector3(0.44,1.11,-2.40)
	drill_visual.hide()
	title(Vector3(0,2.6,-2.86),"АРСЕНАЛ",0.0055)
	title(Vector3(0,2.68,7.75),"ЛЕСТНИЦА  ↑",0.0048,PI)
	for z: float in TABLE_ROWS:
		for x in [-3.8,3.8]:
			build_table(Vector3(x,0,z))
	for n in 3:
		var pieces:Array=[]
		pieces.append(part(Vector3(-3.2+n*1.35,0.40,5),Vector3(1.05,0.8,0.85),"#796249",true))
		pieces.append(part(Vector3(-3.2+n*1.35,0.82,5),Vector3(1.07,0.04,0.88),"#a08861"))
		for s in [-1,1]:pieces.append(part(Vector3(-3.2+n*1.35+s*0.35,0.43,5.44),Vector3(0.06,0.7,0.03),"#443c35"))
		for piece in pieces:
			piece.set_meta("dynamic_part",true)
		crate_visuals.append(pieces)
	build_weapon_rack()
	build_bank_key()
	for z in [-5.4,1.8,5.8]:
		part(Vector3(0,3.05,z),Vector3(1.4,0.08,0.3),"#f0ecd8")
		var lamp:=OmniLight3D.new()
		lamp.light_energy=1.1
		lamp.omni_range=10
		lamp.position=Vector3(0,2.8,z)
		add_child(lamp)
		part(Vector3(0,3.10,z),Vector3(1.58,0.07,0.43),"#373f3d")
	for side in [-1.0,1.0]:
		part(Vector3(side*6.76,0.47,2.45),Vector3(0.055,0.83,10.6),"#59695e")
		part(Vector3(side*6.74,2.48,2.45),Vector3(0.055,0.13,10.6),"#c1ac72")
		part(Vector3(side*5.45,0.74,-1.62),Vector3(1.34,1.47,0.64),"#53625b",true)
		for i in 3:
			part(Vector3(side*5.45,0.27+i*0.43,-1.28),Vector3(1.23,0.38,0.035),"#68786e")
			part(Vector3(side*5.45,0.33+i*0.43,-1.24),Vector3(0.24,0.043,0.04),"#a7ac9a")
	for z in [-6.6,-4.4,-2.1,0.3,2.8,5.3]:
		part(Vector3(-6.60,2.94,z),Vector3(0.38,0.12,0.075),"#3e4c46")
	part(Vector3(-6.55,2.97,0),Vector3(0.095,0.095,15.2),"#777e67")
	part(Vector3(-6.35,2.91,0),Vector3(0.060,0.060,15.2),"#a68757")
	part(Vector3(4.0,2.1,-2.86),Vector3(2.42,0.45,0.04),"#4c6057")
	title(Vector3(4.0,2.1,-2.83),"ВЕЩЕСТВЕННЫЕ ДОКАЗАТЕЛЬСТВА",0.0030)
	for i in 7:
		part(Vector3(-0.88+i*0.29,0.012,-2.40),Vector3(0.16,0.012,0.065),"#b5a16c").rotation.y=0.56
	decorate_storage()
	batch_fixed_parts()

func material(color:String) -> StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_color=Color(color)
	m.roughness=0.8
	return m

func build_basement_door() -> void:
	var doorway := to_local(station.to_global(station.BASEMENT_DOOR))
	basement_door = AnimatableBody3D.new()
	basement_door.position = doorway + Vector3.UP*1.23
	add_child(basement_door)
	var blocker := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.5,2.46,0.17)
	blocker.shape = shape
	basement_door.add_child(blocker)
	for item in [
		[Vector3.ZERO,shape.size,"#394a49"],
		[Vector3(0,0.08,-0.098),Vector3(2.30,1.52,0.05),"#576961"],
		[Vector3(0,0.20,0.096),Vector3(2.30,1.68,0.035),"#53645b"],
		[Vector3(0,0.80,0.117),Vector3(1.37,0.09,0.031),"#6c7770"],
		[Vector3(0,-0.53,0.117),Vector3(2.28,0.13,0.04),"#333e38"],
		[Vector3(0,-0.97,-0.105),Vector3(2.32,0.27,0.06),"#323c37"],
		[Vector3(0.88,0.0,0.12),Vector3(0.15,0.26,0.10),"#918870"],
		[Vector3(0.79,0.03,0.19),Vector3(0.24,0.055,0.084),"#b9b19b"]
	]:
		var detail := part(item[0],item[1],item[2])
		detail.reparent(basement_door,false)
	var frame_z := doorway.z+0.14
	for side in [-1,1]:
		part(Vector3(side*1.27,1.25,frame_z),Vector3(0.13,2.50,0.18),"#555d51")
	# Close the space above the sliding leaf at the same depth as its frame.
	part(Vector3(0,2.90,doorway.z),Vector3(2.70,1.0,0.38),"#777f71",true)
	part(Vector3(0,2.43,frame_z+0.043),Vector3(2.67,0.086,0.035),"#555d51")

func build_table(at: Vector3) -> void:
	part(at+Vector3(0,0.84,0),Vector3(2.3,0.12,1.1),"#6d5845",true)
	part(at+Vector3(0,0.73,0),Vector3(2.16,0.11,0.93),"#414b44")
	for dx in [-0.87,0.87]:
		for dz in [-0.37,0.37]:
			part(at+Vector3(dx,0.40,dz),Vector3(0.095,0.80,0.095),"#454941")
	for n in 4:
		build_cash(at+Vector3(-0.72+n*0.48,0.926,sin(n*2.7)*0.18),n)
	part(at+Vector3(-0.94,0.915,0.28),Vector3(0.24,0.02,0.16),"#b1aa8d")

func decorate_storage() -> void:
	# Evidence shelving and a packed workbench leave the central aisle open.
	for side in [-1.0,1.0]:
		for z in [4.85,7.15]:
			part(Vector3(side*6.42,1.17,z),Vector3(0.09,2.34,0.09),"#434f49",true)
		for y in [0.34,0.97,1.60,2.23]:
			part(Vector3(side*6.41,y,6),Vector3(0.73,0.085,2.40),"#48564f",true)
			for i in 3:
				var z := 5.32+i*0.65
				var tint: String = ["#8b7b5d","#77795f","#aa9a77"][i]
				part(Vector3(side*6.43,y+0.20,z),Vector3(0.52,0.32,0.54),tint)
				part(Vector3(side*6.43,y+0.36,z),Vector3(0.55,0.045,0.56),"#9e9071")
				part(Vector3(side*6.15,y+0.23,z),Vector3(0.014,0.07,0.20),"#cdc4a6")
	for z in [-6.6,-4.2,-1.7,0.8,3.3,5.8]:
		part(Vector3(0,0.004,z),Vector3(13.45,0.006,0.022),"#626a60")
	part(Vector3(3.80,0.014,-6.25),Vector3(5.2,0.018,1.72),"#545d52")
	part(Vector3(-3.80,0.014,-6.25),Vector3(5.2,0.018,1.72),"#545d52")

func build_weapon_rack() -> void:
	part(Vector3(0,1.17,-7.68),Vector3(13,2.33,0.15),"#3b4b44",true)
	for x in [-6.43,-3.18,0.0,3.18,6.43]:
		part(Vector3(x,1.12,-7.44),Vector3(0.08,2.23,0.20),"#58675b")
	for y in [0.51,0.95,2.20]:
		part(Vector3(0,y,-7.46),Vector3(12.88,0.09,0.42),"#4b5950")
	for i in 2:
		var sidearm := preload("res://gear_mesh.gd").sidearm(i==1)
		sidearm.scale *= 1.42
		sidearm.rotation.y = PI*0.5
		var x := -5.65+i*1.35
		part(Vector3(x,1.31,-7.49),Vector3(0.21,0.04,0.24),"#5d6a5d")
		register_weapon(sidearm,"pistol" if i==0 else "deagle","Пистолет" if i==0 else "Дигл",Vector3(x,1.36,-7.35))
	for i in 3:
		var gun := preload("res://rifle_model.gd").new()
		gun.rotation.x = PI*0.5
		var id: String = ["rifle","ak","machine_gun"][i]
		var label: String = ["М4","Калашников","Пулемёт"][i]
		var x: float = [-2.77,-1.40,5.57][i]
		part(Vector3(x,1.1,-7.52),Vector3(0.16,0.045,0.27),"#5d6a5d")
		register_weapon(gun,id,label,Vector3(x,1.45,-7.26))
		gun.set_variant(i==1,i==2)
		if i==2: gun.scale = Vector3(1.3,1.3,1.25)
	var launcher := preload("res://rpg_model.gd").new()
	launcher.rotation.x = PI*0.5
	register_weapon(launcher,"rpg","РПГ",Vector3(0.28,1.47,-7.34))
	for i in 3:
		var grenade := preload("res://item_model.gd").new()
		grenade.scale = Vector3.ONE*1.3
		register_weapon(grenade,"grenade","Граната",Vector3(2.0+i*0.74,1.08,-7.28))
		grenade.build("grenade")

func build_bank_key() -> void:
	# A tagged brass key on its own hook between the grenades and the last rack.
	part(Vector3(4.48,1.52,-7.50),Vector3(0.048,0.048,0.26),"#939a8c")
	bank_key = Node3D.new()
	add_child(bank_key)
	bank_key.position = Vector3(4.48,1.43,-7.41)
	bank_key.set_meta("loot_label","ключ от хранилища банка")
	for spec in [
		[Vector3(0,0.09,0), Vector3(0.09,0.085,0.026), "#ecc166"],
		[Vector3(0,0.09,0.014), Vector3(0.043,0.04,0.004), "#64502d"],
		[Vector3(0,-0.025,0), Vector3(0.024,0.17,0.019), "#e8ac48"],
		[Vector3(0.022,-0.09,0), Vector3(0.046,0.023,0.017), "#f6cf79"],
		[Vector3(0.018,-0.055,0), Vector3(0.033,0.012,0.017), "#f6cf79"],
		[Vector3(-0.066,0.013,0), Vector3(0.068,0.12,0.016), "#c24b39"],
		[Vector3(-0.066,0.013,0.009), Vector3(0.045,0.067,0.004), "#ffedbb"]
	]:
		part(spec[0],spec[1],spec[2]).reparent(bank_key,false)
	bank_key.hide()

func stock_bank_key() -> void:
	# One roll per newly opened arsenal. Walking by the shelf cannot reroll it.
	if not city.player.gold_key and randf() < GOLD_KEY_CHANCE:
		rack_visuals.append(bank_key)
		bank_key.show()

func register_weapon(item: Node3D, id: String, label: String, at: Vector3) -> void:
	item.position = at
	item.set_meta("loot_id",id)
	item.set_meta("loot_label",label)
	add_child(item)
	rack_visuals.append(item)

func build_cash(at: Vector3, index: int) -> void:
	var bundle := Node3D.new()
	add_child(bundle)
	bundle.position = at
	bundle.rotation.y = (index-1.5)*0.12
	for stack in 6:
		var bill := part(Vector3(sin(stack)*0.002,stack*0.006,0),Vector3(0.18,0.0058,0.092),"#afba8d" if stack%2==0 else "#84936b")
		bill.reparent(bundle,false)
	for item in [
		[Vector3(0,0.015,0),Vector3(0.040,0.037,0.095),"#dfd4b8"],
		[Vector3(-0.056,0.033,0),Vector3(0.038,0.001,0.047),"#657c61"],
		[Vector3(0.055,0.033,0.025),Vector3(0.032,0.001,0.009),"#677d60"]
	]:
		var detail := part(item[0],item[1],item[2])
		detail.reparent(bundle,false)
	cash_visuals.append(bundle)

func nearest_loot(at: Vector3, items: Array, radius: float) -> Node3D:
	var best := radius*radius
	var result: Node3D
	for item: Node3D in items:
		if not item.visible:continue
		var distance := item.global_position.distance_squared_to(at+Vector3.UP*0.98)
		if distance < best:
			best = distance
			result = item
	return result

func at_basement_door(at: Vector3) -> bool:
	return nearby(station.to_local(at),station.BASEMENT_DOOR,1.58)

func nearby(at:Vector3, position:Vector3, radius:=1.6) -> bool:
	return at.distance_squared_to(position)<radius*radius

func inside(at:Vector3) -> bool:
	var p:=to_local(at)
	return absf(p.x)<6.9 and p.z>-8.0 and p.z<8.40 and p.y>-0.8 and p.y<2.85

func prompt() -> String:
	var hero=city.player
	if hero.car_phase!=hero.CarPhase.FOOT or hero.flying or is_instance_valid(hero.ragdoll):return ""
	var p:Vector3=to_local(hero.global_position)
	if not unlocked and at_basement_door(hero.global_position):
		return "F — открыть дверь ключом" if hero.station_basement_keys>0 else "Нужен ключ от подвала участка"
	if not inside(hero.global_position):return ""
	if drilling >= 0.0 and nearby(p,DRILL_POINT,DRILL_REACH):
		return "Бурение · %.1f сек" % maxf(0.0,DRILL_TIME-drilling)
	if is_instance_valid(picking_item):return "Подбираю…"
	if opened:
		var item := nearest_loot(hero.global_position,rack_visuals,1.33)
		if is_instance_valid(item):return "F — забрать " + str(item.get_meta("loot_label"))
	if is_instance_valid(nearest_loot(hero.global_position,cash_visuals,1.52)):return "F — забрать пачку · 125 руб."
	for i in 3:
		if not crates_taken[i] and nearby(p,Vector3(-3.2+i*1.35,0,5),1.4):return "F — забрать ящик"
	if not opened and nearby(p,DRILL_POINT,DRILL_REACH):return "F — бурить арсенал" if hero.vault_drills>0 else "Нужен бур для арсенала"
	return ""

func wanted(level:int, message:String) -> void:
	var police=city.police
	var hero=city.player
	police.start_player_case({"location":hero.global_position,"culprit":hero,"vehicle":null,"outfit":hero.avatar.appearance.duplicate(true),"level":level},true)
	police.show_notice(message)

func interact() -> bool:
	var hero=city.player
	var hint:=prompt()
	if hint.is_empty():return false
	if not unlocked and at_basement_door(hero.global_position):
		if hero.station_basement_keys<=0:
			city.police.show_notice("Нужен ключ от подвала")
			return true
		hero.station_basement_keys-=1
		unlocked=true
		door_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		door_tween.tween_property(basement_door,"position:x",2.57,0.55).set_trans(Tween.TRANS_SINE)
		return true
	var p := to_local(hero.global_position)
	if drilling >= 0.0 and nearby(p,DRILL_POINT,DRILL_REACH):return true
	if is_instance_valid(picking_item):return true
	var item := nearest_loot(hero.global_position,rack_visuals,1.33) if opened else null
	if not is_instance_valid(item):
		item = nearest_loot(hero.global_position,cash_visuals,1.52)
	if is_instance_valid(item):
		picking_item = item
		pickup_origin = item.global_position
		pickup_age = 0.0
		return true
	for i in 3:
		if not crates_taken[i] and nearby(p,Vector3(-3.2+i*1.35,0,5),1.4):
			crates_taken[i]=true
			for visual in crate_visuals[i]:
				visual.hide()
				if visual.has_meta("glass_collider"):visual.get_meta("glass_collider").set_deferred("disabled",true)
			hero.seized_drugs+=1
			city.police.show_found("Ящик с наркотиками")
			return true
	if not opened and nearby(p,DRILL_POINT,DRILL_REACH):
		if hero.vault_drills<=0:city.police.show_notice("Нужен бур");return true
		drilling=0.0
		drill_visual.show()
		wanted(5,"Тревога: штурм участка")
		return true
	return true

func _physics_process(delta:float) -> void:
	var hero=city.player
	var offset: Vector3 = hero.global_position-station.global_position
	var beyond_reset_distance := Vector2(offset.x,offset.z).length_squared() >= RESET_DISTANCE*RESET_DISTANCE
	if not beyond_reset_distance:
		awaiting_return = false
	elif unlocked and drilling < 0.0 and not awaiting_return:
		reset_vault()
	var in_storage: bool = inside(hero.global_position)
	if hero.active and hero.health>0 and in_storage and not trespassing:
		wanted(3,"Проникновение в подвал милиции")
	trespassing = in_storage
	if is_instance_valid(picking_item):
		update_pickup(delta)
	if drilling<0:return
	drilling+=delta
	drill_visual.animate(drilling)
	if drilling >= DRILL_TIME:
		drilling = -1.0
		# Let the player return to the opened vault before rearming the distance reset.
		awaiting_return = beyond_reset_distance
		drill_visual.hide()
		opened=true
		stock_bank_key()
		vault_door.hide()
		vault_door.set_deferred("collision_layer",0)
		city.police.show_notice("Арсенал открыт")

func reset_vault() -> void:
	unlocked = false
	opened = false
	awaiting_return = false
	drilling = -1.0
	drill_visual.hide()
	if is_instance_valid(picking_item):
		picking_item.global_position = pickup_origin
		picking_item = null
		city.player.reset_weapon_view()
	if is_instance_valid(door_tween):door_tween.kill()
	basement_door.position.x = 0.0
	vault_door.show()
	vault_door.set_deferred("collision_layer",1)
	rack_visuals.erase(bank_key)
	bank_key.hide()
	for item: Node3D in cash_visuals + rack_visuals:
		item.show()
	for i in crates_taken.size():
		crates_taken[i] = false
		for visual: MeshInstance3D in crate_visuals[i]:
			visual.show()
			if visual.has_meta("glass_collider"):visual.get_meta("glass_collider").set_deferred("disabled",false)

func grant_weapon(item: Node3D) -> void:
	var id: String = item.get_meta("loot_id")
	var ammo := {"pistol": city.player.MAGAZINE_SIZE, "deagle": 7, "rifle": 30, "ak": 30, "rpg": 1, "machine_gun": 100}
	var duplicate: bool = city.player.receive_weapon_item(id, int(ammo.get(id, 0)))
	city.police.show_found(str(item.get_meta("loot_label")) + (" (лишний экземпляр)" if duplicate else ""))

func update_pickup(delta: float) -> void:
	var hero = city.player
	if not hero.active or hero.health<=0 or is_instance_valid(hero.ragdoll) or hero.global_position.distance_to(pickup_origin)>2.0:
		picking_item.global_position = pickup_origin
		picking_item = null
		hero.reset_weapon_view()
		return
	pickup_age += delta
	var toward: Vector3 = pickup_origin-hero.global_position
	hero.avatar.rotation.y = lerp_angle(hero.avatar.rotation.y,atan2(-toward.x,-toward.z),minf(delta*14.0,1.0))
	var reach := smoothstep(0.0,0.23,pickup_age)*(1.0-smoothstep(0.30,PICKUP_TIME,pickup_age))
	hero.avatar.action_joint("spine",Vector3(-0.34,0.0,0.02),reach)
	hero.avatar.action_joint("upper_arm_l",Vector3(1.05,0.0,-0.12),reach)
	hero.avatar.action_joint("forearm_l",Vector3(0.65,0.0,0.0),reach)
	var skeleton: Skeleton3D = hero.avatar.skeleton
	hero.avatar.reach_left_hand(skeleton.to_local(pickup_origin),reach*0.8)
	var hand: Vector3 = (skeleton.global_transform*skeleton.get_bone_global_pose(hero.avatar.bones["hand_l"])).origin
	if hero.armed_view.visible:
		var camera: Camera3D = hero.armed_view.get_parent()
		hero.left_fist.show()
		hero.left_fist.position = Vector3(-0.18,-0.26,-0.34).lerp(camera.to_local(pickup_origin).limit_length(0.72),reach)
		hero.left_fist.rotation.x = -0.5*reach
		hero.left_fist.update_view_arm()
		hand = hero.left_fist.global_position
	if pickup_age>0.23:
		picking_item.global_position = pickup_origin.lerp(hand,smoothstep(0.23,0.39,pickup_age))
	if pickup_age>=PICKUP_TIME:
		if picking_item == bank_key:
			hero.gold_key = true
			city.police.show_found("Ключ от хранилища банка")
		elif picking_item.has_meta("loot_id"):
			grant_weapon(picking_item)
		else:
			hero.money += CASH_PER_BUNDLE
			city.police.show_found("125 ₽")
		picking_item.hide()
		picking_item.global_position = pickup_origin
		picking_item = null
		hero.reset_weapon_view()
