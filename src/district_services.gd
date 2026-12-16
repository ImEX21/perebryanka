extends Node3D

const Shop = preload("res://grocery.gd")
const Walker = preload("res://pedestrian.gd")
const Interior = preload("res://interior.gd")
const Mall = preload("res://mall_interior.gd")
const Food = preload("res://food_catalog.gd")
const WeaponTrade = preload("res://weapon_trade.gd")
const FENCE_CATEGORY := "СКУПЩИК"
const DEALER_PIN := ["К","Барыга",Color("#ff82b4")]
const FENCE_PIN := ["₽","Скупщик",Color("#6af2ad")]
const FENCE_POSITION := Vector3(268.1, 0.04, -263.5)
const NAMES := ["У дома", "Колос", "Свежий хлеб", "Продукты № 7", "Яблоко", "Добрый вечер"]
const SHOP_FLOAT := Vector2i(24,85)
const MALL_TILL := Vector2i(18,55)
const MALL_REGISTERS := 20
const CRATE_VALUE := Vector2i(200,500)
const COLORS := ["#375e50","#825641","#566e76","#72474e","#68764d","#4d5b77"]
var district: Node3D
var shops: Array[Shop] = []
var staff: Array[Walker] = []
var missing_staff: Dictionary = {}
var parking: Array[Dictionary] = []
var pending_parking: Array[Dictionary] = []
var refresh := 0.0
var active_shop: Shop
var wardrobe_door := Vector3.INF
var outfit_index := 0
var rooms: Array[Interior] = []
var current_room: Interior:
	set(value):
		if current_room == value:return
		current_room = value
		if is_instance_valid(district):district.apply_draw_distance()
var mall_clerks: Array[Walker] = []
var mall_staff_next := 0
var mall_guards: Array[Walker] = []
var shop_guards: Dictionary = {}
var mall_robbed: Dictionary = {}
var mall_handover: Walker
var mall_handover_time := 0.0
var mall_dead_registers:Dictionary={}
var shop_menu: Control
var bank: Node3D
enum Pay { CASH = 1, CARD = 2, BOTH = 3 }
var black_market_seller: Walker
var fence_seller: Walker
var crate_offer := 0
var black_market_guards:Array[Walker]=[]
const BLACK_MARKET_CENTER := Vector3(136.13,0.04,-9.93)
const BLACK_MARKET_SAFE_CENTER := Vector3(135.0,0.04,-12.5)
const BLACK_MARKET_RADIUS := 5.0
const TRUNK_UNLOCK_TIME := 5.0
const STAFF_STYLE := {
	"skin":"#d6a185", "skin_shade":"#a97862", "hair":"#44342d", "haircut":0,
	"outfit":1, "accessory":2, "jacket":"#253e50", "shirt":"#334a58",
	"trousers":"#202e39", "trim":"#182631", "height":1.02, "width":1.06, "voice_pitch":1.0,
}
const DEALER_STYLE := {"hair":"#2d2925", "haircut":1, "outfit":0, "accessory":1,
	"jacket":"#252b2a", "shirt":"#41433a", "trousers":"#1b2020", "trim":"#272923"}
const DEALER_GUARDS := [
	{"hair":"#45342a","jacket":"#303634","shirt":"#404347","trousers":"#222625","trim":"#21262a","height":1.08,"width":1.16},
	{"hair":"#232322","skin":"#b68770","skin_shade":"#8a6151","haircut":1,"accessory":0,
	 "jacket":"#343a36","shirt":"#4a4b41","trousers":"#232827","trim":"#262b28","height":1.10,"width":1.13}
]
const MALL_GUARDS := [
	{"hair":"#393431","haircut":1},
	{"skin":"#b4836b","skin_shade":"#805744","hair":"#292a2b","haircut":2,"height":1.05},
]
var trunk_unlock_vehicle:Node3D
var trunk_unlock_elapsed := -1.0
var trunk_unlock_key := ""

func configure(city: Node3D, places: Dictionary) -> void:
	district = city
	for door in city.crowd.doors.values():
		if door.size()>0:
			var at: Vector3 = door[0]
			if wardrobe_door == Vector3.INF or at.distance_squared_to(city.player.home)<wardrobe_door.distance_squared_to(city.player.home):
				wardrobe_door = at
	build_interiors()
	shop_menu = preload("res://shop_menu.gd").new()
	city.hud.add_child(shop_menu)
	bank = preload("res://city_bank.gd").new()
	bank.name = "CityBank"
	add_child(bank)
	bank.configure(self)
	build_black_market()
	build_fence()
	for slot in places.parking:
		parking.append({"at":Vector3(slot[0],0.048,slot[1]), "yaw":slot[2], "unit":null, "taken":false, "police":false})
	var station: Node3D = city.police.station
	for x in [-6.13,3.77]:
		parking.append({"at":station.to_global(Vector3(x,0.04,10.5)), "yaw":station.rotation.y, "unit":null,"taken":false,"police":true})
	for i in places.shops.size():
		var entry: Array = places.shops[i]
		var shop := Shop.new()
		shop.position = Vector3(entry[0],0.03,entry[1])
		shop.rotation.y = entry[2]
		shop.store_name = NAMES[i % NAMES.size()]
		shop.tint = COLORS[i % COLORS.size()]
		shop.customer_shift = i % 2 == 1
		shop.till = SHOP_FLOAT.x + (i * 17 + 7) % (SHOP_FLOAT.y-SHOP_FLOAT.x+1)
		shop.law = city.police
		add_child(shop)
		shops.append(shop)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(district):return
	update_trunk_unlock(delta)
	if not district.player.active:return
	var hero = district.player
	hero.weapon_blocked = Vector2(hero.global_position.x-BLACK_MARKET_SAFE_CENTER.x,hero.global_position.z-BLACK_MARKET_SAFE_CENTER.z).length() < BLACK_MARKET_RADIUS and absf(hero.global_position.y-BLACK_MARKET_SAFE_CENTER.y)<3.0
	if hero.weapon_blocked and hero.weapon!=hero.Weapon.FISTS:
		hero.equip(hero.Weapon.FISTS)
	active_shop = null
	update_interiors(delta)
	update_mall_handover(delta)
	for shop in shops:
		shop.update_sale(delta)
		update_customers(shop,delta)
		if shop.inside(district.player.position):
			active_shop = shop
	refresh -= delta
	if not pending_parking.is_empty():
		spawn_parked_car()
	if refresh > 0:
		return
	refresh = 0.52
	stream_parking()
	stream_staff()

func build_black_market() -> void:
	black_market_seller=worker(self,BLACK_MARKET_CENTER,false,DEALER_STYLE)
	black_market_seller.rotation.y=0.485
	black_market_seller.set_meta("invulnerable",true)
	black_market_seller.set_meta("black_market",true)
	black_market_seller.injured.connect(defend_black_market)
	var guard_offsets := [Vector3(-1.15,0,0.61),Vector3(1.15,0,-0.61)]
	for i in guard_offsets.size():
		var guard:=worker(self,BLACK_MARKET_CENTER+guard_offsets[i],false,DEALER_GUARDS[i])
		guard.rotation.y=0.485
		guard.set_meta("security",true)
		guard.injured.connect(defend_black_market)
		black_market_guards.append(guard)

func build_fence() -> void:
	fence_seller = worker(self, FENCE_POSITION, false)
	fence_seller.rotation.y = 0.47
	fence_seller.set_meta("invulnerable", true)
	fence_seller.avatar.materials.shell.set_shader_parameter("color", Color("#504637"))
	fence_seller.avatar.materials.denim.set_shader_parameter("color", Color("#282e2d"))
	var case := preload("res://civic_building.gd").new()
	case.position = FENCE_POSITION + Vector3(-1.07,0.12,0.05)
	case.rotation.y = 0.48
	add_child(case)
	case.part(Vector3.ZERO, Vector3(0.52,0.23,0.37), "#4d4e43")
	case.part(Vector3(0,0.12,0), Vector3(0.54,0.065,0.40), "#626253")
	for x in [-0.16,0.16]:
		case.part(Vector3(x,0.085,-0.19), Vector3(0.045,0.085,0.028), "#aca08d")
	case.part(Vector3(0,0.155,0), Vector3(0.13,0.025,0.04), "#353834")

func fence_prompt() -> String:
	if is_instance_valid(fence_seller) and not is_instance_valid(district.player.car) and district.player.global_position.distance_squared_to(fence_seller.global_position) < 2.8 * 2.8:
		return "Сдать добычу скупщику"
	return ""

const GOLD_PRICE := 5000

func trade_rows() -> Array:
	var hero = district.player
	var rows: Array = []
	if hero.gold_bars > 0:
		rows.append({"label": "Золотой слиток ×%d" % hero.gold_bars, "price": GOLD_PRICE, "kind": "sell_gold"})
	if hero.seized_drugs > 0:
		if crate_offer == 0:
			crate_offer = randi_range(CRATE_VALUE.x, CRATE_VALUE.y)
		rows.append({"label": "Ящик с наркотиками ×%d" % hero.seized_drugs, "price": crate_offer, "kind": "sell_crate"})
	for id in WeaponTrade.ITEMS:
		var copies := int(hero.spare_weapons.get(id, 0))
		if copies > 0:
			var item: Array = WeaponTrade.ITEMS[id]
			rows.append({"id": id, "label": "%s ×%d" % [item[0], copies], "price": item[1] >> 1, "kind": "sell_weapon"})
	return rows

func sell_product(product: Dictionary) -> String:
	var hero = district.player
	var price: int
	if product.kind == "sell_gold":
		if hero.gold_bars <= 0:
			return "Слитков больше нет"
		price = GOLD_PRICE
		hero.gold_bars -= 1
	elif product.kind == "sell_crate":
		if hero.seized_drugs <= 0 or crate_offer <= 0 or product.price != crate_offer:
			return "Ящик недоступен"
		price = crate_offer
		hero.seized_drugs -= 1
		crate_offer = 0
	else:
		var id: String = product.id
		var copies := int(hero.spare_weapons.get(id, 0))
		if copies <= 0 or not WeaponTrade.ITEMS.has(id):
			return "Нет лишнего экземпляра"
		price = WeaponTrade.ITEMS[id][1] >> 1
		if copies == 1: hero.spare_weapons.erase(id)
		else: hero.spare_weapons[id] = copies - 1
	hero.money += price
	return "Получено %d руб." % price

func defend_black_market(source:Vector3) -> void:
	var hero=district.player
	if hero.global_position.distance_squared_to(source)>4.0:return
	for guard in black_market_guards:
		if not is_instance_valid(guard) or guard.dead or is_instance_valid(guard.ragdoll):continue
		guard.on_shift=false
		guard.end_confrontation()
		guard.threat_actor=hero
		guard.threat=hero.global_position
		guard.threat_response=Walker.Response.FIGHT
		guard.arms=Walker.Arms.FISTS
		guard.reaction=Walker.Reaction.TURN
		guard.reaction_age=0.0
		guard.threatened_for=35.0

func black_market_prompt() -> String:
	if not is_instance_valid(black_market_seller):return ""
	var hero=district.player
	if hero.car_phase!=hero.CarPhase.FOOT or hero.flying or is_instance_valid(hero.ragdoll):return ""
	if hero.global_position.distance_to(black_market_seller.global_position)<2.5:
		return "F   Посмотреть нелегальные товары"
	return ""

func nearby_trunk() -> Node3D:
	var hero=district.player
	if hero.flying or hero.car_phase!=hero.CarPhase.FOOT or is_instance_valid(hero.ragdoll) or is_instance_valid(hero.riding_tram):return null
	var nearest:Node3D
	var best:=1.5*1.5
	for vehicle in district.vehicles.cars:
		if not is_instance_valid(vehicle) or vehicle.exploded or vehicle.bike:continue
		var local:Vector3=vehicle.to_local(hero.global_position)
		if local.z<1.6 or absf(local.x)>1.3 or absf(local.y)>1.7:continue
		var distance:float=hero.global_position.distance_squared_to(vehicle.to_global(Vector3(0,0,2.1)))
		if distance<best:
			best=distance
			nearest=vehicle
	return nearest

func trunk_prompt() -> String:
	if trunk_unlock_elapsed>=0.0:
		return "Взлом багажника: %.1f сек · F — отменить" % maxf(0.0,TRUNK_UNLOCK_TIME-trunk_unlock_elapsed)
	var vehicle=nearby_trunk()
	if not is_instance_valid(vehicle):return ""
	if vehicle.get_meta("trunk_searched",false):return "Багажник уже обыскан"
	var key:=trunk_key_for(vehicle)
	if key.is_empty():return "Нужен подходящий мастер-ключ"
	return "F   Взломать багажник · %s" % ("полицейский ключ" if key=="police" else "мастер-ключ")

func trunk_key_for(vehicle:Node3D) -> String:
	var hero=district.player
	if vehicle.police and hero.police_master_keys>0:return "police"
	if hero.master_keys>0:return "regular"
	return ""

func search_trunk(vehicle:Node3D) -> void:
	if vehicle.get_meta("trunk_searched",false):
		district.police.show_notice("Багажник уже обыскан")
		return
	var key:=trunk_key_for(vehicle)
	if key.is_empty():
		district.police.show_notice("Нужен подходящий мастер-ключ")
		return
	if vehicle.world_velocity().length()>0.8:
		district.police.show_notice("Машина должна остановиться")
		return
	trunk_unlock_vehicle=vehicle
	trunk_unlock_key=key
	trunk_unlock_elapsed=0.0

func update_trunk_unlock(delta:float) -> void:
	if trunk_unlock_elapsed<0.0:return
	var hero=district.player
	var vehicle=trunk_unlock_vehicle
	if not is_instance_valid(vehicle) or vehicle.is_queued_for_deletion() or vehicle.exploded or vehicle.get_meta("trunk_searched",false) or not hero.active or hero.custody_lock or hero.health<=0 or not has_trunk_key(vehicle,trunk_unlock_key) or hero.flying or hero.car_phase!=hero.CarPhase.FOOT or is_instance_valid(hero.ragdoll) or hero.recovery_age>=0.0 or is_instance_valid(hero.riding_tram) or vehicle.world_velocity().length()>0.8 or nearby_trunk()!=vehicle:
		cancel_trunk_unlock()
		return
	trunk_unlock_elapsed+=delta
	var toward:Vector3=vehicle.global_position-hero.global_position
	toward.y=0
	if toward.length_squared()>0.01:
		hero.avatar.rotation.y=lerp_angle(hero.avatar.rotation.y,atan2(-toward.x,-toward.z),minf(delta*8.0,1.0))
	var movement:float=sin(trunk_unlock_elapsed*9.0)
	hero.avatar.action_joint("upper_arm_r",Vector3(0.85,0,0.12),0.8)
	hero.avatar.action_joint("forearm_r",Vector3(0.8+0.15*movement,0,0),0.85)
	if trunk_unlock_elapsed>=TRUNK_UNLOCK_TIME:
		var key:=trunk_unlock_key
		cancel_trunk_unlock()
		complete_trunk_search(vehicle,key)

func has_trunk_key(vehicle:Node3D, key:String) -> bool:
	return (key=="regular" and district.player.master_keys>0) or (key=="police" and vehicle.police and district.player.police_master_keys>0)

func cancel_trunk_unlock() -> void:
	trunk_unlock_vehicle=null
	trunk_unlock_key=""
	trunk_unlock_elapsed=-1.0

func complete_trunk_search(vehicle:Node3D, key:String) -> void:
	var hero=district.player
	if not is_instance_valid(vehicle) or vehicle.get_meta("trunk_searched",false) or not has_trunk_key(vehicle,key):return
	if key=="police":hero.police_master_keys-=1
	else:hero.master_keys-=1
	vehicle.set_meta("trunk_searched",true)
	var initial:Vector3=vehicle.trunk_hinge.rotation
	var tween:=create_tween()
	tween.tween_property(vehicle.trunk_hinge,"rotation:x",-1.0,0.35)
	tween.tween_interval(1.4)
	tween.tween_property(vehicle.trunk_hinge,"rotation:x",initial.x,0.4)
	var found:=PackedStringArray()
	if randf()<(0.35 if vehicle.police else 0.52):
		var amount:=mini(randi_range(5,120),mini(randi_range(5,120),randi_range(5,120)))
		hero.money+=amount
		found.append("%d руб." % amount)
	if randf()<(0.08 if vehicle.police else 0.10):
		hero.medicine+=1
		found.append("таблетки")
	if randf()<(0.22 if vehicle.police else 0.35):
		var id:String=["burger","sandwich","apple","water","banana"].pick_random()
		hero.food_inventory[id]=int(hero.food_inventory.get(id,0))+1
		found.append(Food.ITEMS[id].label.to_lower())
	if randf()<0.10:
		found.append("нож (лишний)" if hero.receive_weapon_item("knife") else "нож")
	if randf()<0.01:
		found.append("пистолет (лишний)" if hero.receive_weapon_item("pistol") else "пистолет")
	add_key_loot(found)
	if vehicle.police and randf()<0.05:
		hero.station_basement_keys+=1
		found.append("ключ от подвала участка")
	if vehicle.police and randf()<0.03:
		found.append("М4 (лишняя)" if hero.receive_weapon_item("rifle", 30, true) else "М4")
	if found.is_empty(): district.police.show_notice("В багажнике ничего нет")
	else: district.police.show_found(", ".join(found))

func add_key_loot(found:PackedStringArray) -> void:
	var hero=district.player
	if hero.master_keys+hero.police_master_keys>=3:return
	var roll:=randf()
	if roll<0.03:
		hero.police_master_keys+=1
		found.append("полицейский мастер-ключ")
	elif roll<0.11:
		hero.master_keys+=1
		found.append("мастер-ключ")

func stream_parking() -> void:
	var cars = district.vehicles
	pending_parking.clear()
	for slot in parking:
		if slot.taken:
			continue
		var range_sq: float = slot.at.distance_squared_to(district.player.position)
		if is_instance_valid(slot.unit):
			var unit = slot.unit
			if is_instance_valid(unit.reserved_by) or is_instance_valid(unit.driver) or unit.position.distance_squared_to(slot.at) > 5 or unit.damage > 0:
				slot.taken = true
			elif range_sq > 180*180 and cars.offscreen(unit.position,unit.rotation.y):
				cars.cars.erase(unit)
				unit.queue_free()
				slot.unit = null
		elif range_sq < 125*125:
			pending_parking.append(slot)

# Build at most one parked car per physics tick when entering a new block.
# Check both line of sight and available space at the actual spawn time.
func spawn_parked_car() -> void:
	var cars = district.vehicles
	while not pending_parking.is_empty():
		var slot: Dictionary = pending_parking.pop_front()
		if slot.taken or is_instance_valid(slot.unit):
			continue
		var range_sq: float = slot.at.distance_squared_to(district.player.position)
		if range_sq >= 125*125 or (range_sq >= 16 and range_sq <= 90*90 and not cars.offscreen(slot.at,slot.yaw)):
			continue
		if cars.open_space(slot.at,slot.yaw):
			slot.unit = cars.spawn(slot.at,slot.yaw,slot.police,cars.model_for(slot.at))
			slot.unit.locked = not slot.unit.bike
			return

func worker(location: Node3D, offset: Vector3, police: bool, uniform: Dictionary = {}) -> Walker:
	var style: Dictionary
	if uniform.is_empty():
		style = district.vehicles.officer_style() if police else district.crowd.random_style()
	else:
		style = STAFF_STYLE.duplicate()
		style.merge(uniform,true)
	var agent: Walker = district.crowd.spawn_agent(-1,location.to_global(offset),style)
	agent.workplace = location
	agent.on_shift = true
	agent.rotation.y = location.rotation.y + PI
	return agent

func retire(agent: Walker) -> void:
	if is_instance_valid(agent):
		district.crowd.agents.erase(agent)
		agent.queue_free()

func stream_staff() -> void:
	var player_at: Vector3 = district.player.position
	var station: Node3D = district.police.station
	var near_station := station.position.distance_squared_to(player_at) < 100*100
	var law: Node = district.police
	if near_station and staff.is_empty() and law.reinforcement_pause<=0.0:
		for n in 2:
			if not missing_staff.has(n):
				if law.stars>0 and law.reserve_reinforcements(1)==0:break
				var officer := worker(station,[Vector3(4.2,0.07,-2.05),Vector3(-1.72,0.07,-3.6)][n],true)
				officer.set_meta("post",n)
				if n == 0:
					officer.set_meta("desk_work",true)
				staff.append(officer)
		for local: Vector3 in [Vector3(-6.34,0.065,-8.55),Vector3(6.34,0.065,-12.37)]:
			var detainee := worker(station,local,false)
			detainee.rotation.y = station.rotation.y + (PI*0.5 if local.x>0 else -PI*0.5)
			detainee.detained = true
			detainee.set_meta("cell_idle",true)
			detainee.set_meta("post",staff.size()+2)
			staff.append(detainee)
	elif not near_station and station.position.distance_squared_to(player_at)>160*160:
		for officer in staff:
			if is_instance_valid(officer):
				if officer.dead or district.police.officers.has(officer):
					missing_staff[officer.get_meta("post")] = true
					officer.on_shift = false
				else:
					retire(officer)
		staff.clear()
	for shop in shops:
		var ds := shop.position.distance_squared_to(player_at)
		if ds < 84*84:
			if not is_instance_valid(shop.clerk) and not shop.clerk_dead:
				shop.clerk = worker(shop,Vector3(2.4,0.07,-1.43),false)
			shop.next_customer = minf(shop.next_customer, 3.0)
		elif ds > 135*135 and not shop.report_due:
			var guard = shop_guards.get(shop)
			if is_instance_valid(guard) and not guard.dead:
				retire(guard)
			shop_guards.erase(shop)
			if is_instance_valid(shop.clerk) and not shop.clerk.calling:
				shop.clerk_dead = shop.clerk.dead
				retire(shop.clerk)
				shop.clerk = null
			for shopper in shop.shoppers.duplicate():
				if is_instance_valid(shopper) and not shopper.calling:
					release_customer(shop,shopper)

func update_customers(shop: Shop, delta: float) -> void:
	var distance: float = shop.position.distance_squared_to(district.player.position)
	if distance > 84*84:
		return
	shop.next_customer -= delta
	if shop.next_customer <= 0 and shop.shoppers.size() < 3 and not shop.robbed:
		var entrance := shop.to_global(Vector3(0,0.05,7.4))
		var nearest: Walker
		var shortest := 23.0*23.0
		for candidate: Walker in district.crowd.agents:
			if candidate.is_police or candidate.on_shift or candidate.detained or candidate.dead or candidate.calling or candidate.crossing or candidate.done or candidate.arrived_inside or candidate.fear>0 or candidate.reaction!=Walker.Reaction.NONE or is_instance_valid(candidate.ragdoll) or candidate.recovery_age>=0:
				continue
			var gap := candidate.position.distance_squared_to(entrance)
			if gap<shortest and gap>3.0*3.0:
				shortest=gap
				nearest=candidate
		if is_instance_valid(nearest):
			nearest.on_shift=true
			nearest.workplace=shop
			nearest.walking_detour.clear()
			shop.shoppers.append(nearest)
			var local := shop.to_local(nearest.position)
			var side := -1.0 if local.x < 0.0 else 1.0
			shop.shopping[nearest]={"stage":-3 if local.z<4.5 else -1,"timer":0.0,"side":side}
			shop.next_customer=randf_range(8.0,14.0)
		else:
			shop.next_customer=1.5
	var order := 0
	for customer in shop.shoppers.duplicate():
		if not is_instance_valid(customer):
			shop.shoppers.erase(customer)
			shop.shopping.erase(customer)
			continue
		if customer.dead or is_instance_valid(customer.ragdoll) or customer.recovery_age>=0 or customer.fear>0 or customer.reaction!=Walker.Reaction.NONE or customer.calling:
			customer.on_shift = false
			shop.shopping.erase(customer)
			shop.shoppers.erase(customer)
			continue
		if not shop.shopping.has(customer):
			continue
		if shop.clerk_dead and not shop.reported and shop.inside(customer.global_position) and not customer.calling:
			var event:=shop.crime_event()
			event.civil=1
			shop.make_call(customer,event)
			continue
		var state: Dictionary = shop.shopping[customer]
		var phase: int = state.stage
		var target := Vector3.ZERO
		if phase==-3:
			target = Vector3(state.side*6.2,0.05,-5.4)
		elif phase==-2:
			target = Vector3(state.side*6.2,0.05,7.4)
		elif phase==-1:
			target = Vector3(0,0.05,7.4)
		elif phase==0:
			target = Vector3(0,0.05,2.55)
		elif phase==1:
			target = Vector3(-0.30,0.05,0.75)
		elif phase==2:
			target = Vector3(2.3,0.05,0.83+order*0.72)
			order += 1
		else:
			target = Vector3(0,0.05,7.7)
		var destination := shop.to_global(target)
		var gap := Vector2(customer.position.x-destination.x,customer.position.z-destination.z).length()
		var next: Vector3 = district.crowd.walking_target(customer,destination,delta) if gap>0.22 else destination
		customer.move_body(next,delta,gap>0.17)
		if customer.stuck > 7.0:
			release_customer(shop,customer)
			continue
		if gap<=0.22:
			if phase==-3:
				state.stage=-2
			elif phase==-2:
				state.stage=-1
			elif phase==-1:
				state.stage=0
			elif phase==0:
				state.stage=1
				state.timer=2.0+randf_range(0,2.0)
			elif phase==1:
				state.timer -= delta
				customer.rotation.y = rotate_toward(customer.rotation.y,shop.rotation.y-PI*0.5,delta*4)
				if state.timer<=0:
					state.stage=2
					state.timer=2.0
			elif phase==2 and order==1 and is_instance_valid(shop.clerk) and not shop.clerk.dead:
				state.timer -= delta
				customer.rotation.y = rotate_toward(customer.rotation.y,shop.rotation.y+PI,delta*4)
				if state.timer<=0:
					shop.till += randi_range(1,5)
					state.stage=3
			elif phase==3:
				release_customer(shop,customer)

func release_customer(shop: Shop, customer: Walker) -> void:
	shop.shopping.erase(customer)
	shop.shoppers.erase(customer)
	customer.on_shift = false
	customer.workplace = null
	customer.walking_detour.clear()
	customer.route.clear()
	customer.stuck = 0.0
	var nearest := -1
	var best := INF
	for id in district.crowd.sectors.get(district.crowd.sector_of(customer.position),[]):
		var gap: float = district.crowd.nodes[id].distance_squared_to(customer.position)
		if gap<best:
			best=gap
			nearest=id
	if nearest>=0:
		customer.node=nearest
		customer.next_node=nearest
		customer.from_node=-1
		customer.next_axis=-1
		customer.done=false

func near_wardrobe() -> bool:
	if not is_instance_valid(current_room) or current_room.shopping_center:
		return false
	return district.player.position.distance_squared_to(current_room.to_global(Vector3(-3.1,0,1.8)))<2.1*2.1

func portal_action() -> String:
	if not is_instance_valid(district) or district.player.flying or is_instance_valid(district.player.car):
		return ""
	if is_instance_valid(current_room):
		if district.player.position.distance_squared_to(current_room.to_global(current_room.exit_point))<1.8*1.8:
			return "F   Выйти на улицу"
	else:
		for room in rooms:
			if district.player.position.distance_squared_to(room.exterior)<2.2*2.2:
				return "F   Войти в " + room.label
	return ""

func build_interiors() -> void:
	var candidates: Array[Vector3] = []
	for door in district.crowd.doors.values():
		if not door.is_empty():
			candidates.append(door[0])
	# The mall is an independent interior reached through its marked entrance.
	var mall := Mall.new()
	mall.shopping_center = true
	mall.label = "торговый центр"
	mall.exterior = Vector3(-301.35,0,-1037.75)
	mall.position = Vector3(1800,0.05,1800)
	mall.city=district
	add_child(mall)
	rooms.append(mall)
	build_mall_entrance()
	var targets: Array[Vector3] = [district.player.home]
	for n in targets.size():
		var chosen := Vector3.INF
		var best := INF
		for point in candidates:
			var distance := point.distance_squared_to(targets[n])
			if distance<best and rooms.all(func(room: Interior): return room.exterior.distance_squared_to(point)>35*35):
				best=distance
				chosen=point
		if chosen == Vector3.INF:
			continue
		var room := Interior.new()
		room.label = "квартиру"
		room.exterior = chosen
		room.position = Vector3(2050+n*35,0.05,1900)
		add_child(room)
		rooms.append(room)

func build_mall_entrance() -> void:
	var facade := preload("res://civic_building.gd").new()
	facade.position = Vector3(-303.57,0,-1036.17)
	facade.rotation.y = deg_to_rad(145.8)
	add_child(facade)
	facade.walls = StaticBody3D.new()
	facade.add_child(facade.walls)
	# The actual building shell stays in place. Signs and the entrance canopy
	# sit on its mapped facade and the interactive point is on the pavement.
	facade.part(Vector3(0,3.9,0.18),Vector3(10.5,1.15,0.14),"#344e54")
	facade.title(Vector3(0,4.03,0.27),"ТЦ  ПЕРЕБРЯНКА",0.011)
	facade.title(Vector3(0,3.62,0.27),"МАГАЗИНЫ  ·  КАФЕ",0.0048)
	facade.part(Vector3(0,2.84,0.80),Vector3(7.2,0.20,2.40),"#637a79")
	for side in [-1.0,1.0]:
		facade.part(Vector3(side*3.40,1.45,1.76),Vector3(0.14,2.9,0.14),"#899e99",true)
	for side in [-1.0,1.0]:
		facade.part(Vector3(side*2.32,1.38,0.20),Vector3(0.13,2.75,0.16),"#d3dbd2",true)
		facade.part(Vector3(side*1.15,1.35,0.23),Vector3(2.16,2.48,0.06),"#6f9da3",true)
		facade.part(Vector3(side*0.30,1.12,0.28),Vector3(0.055,0.65,0.05),"#e0dfce")
	facade.part(Vector3(0,0.027,1.65),Vector3(7.2,0.016,3.4),"#c4c1b6")

func use_portal() -> bool:
	if portal_action().is_empty():
		return false
	if is_instance_valid(current_room):
		var room := current_room
		current_room = null
		var space := district.get_world_3d().direct_space_state
		var spot := preload("res://character_recovery.gd").find_spot(space,room.exterior+Vector3.UP*0.3,district.player.overhead_check,district.player.get_rid(),2.65)
		if spot.is_empty():
			current_room = room
			district.police.show_notice("Выход перекрыт")
			return true
		district.player.transport_to(spot.position,0)
		if room.shopping_center and district.police.stars>0:
			district.police.last_seen = room.exterior
			district.police.search_in = 0.0
	else:
		for room in rooms:
			if district.player.position.distance_squared_to(room.exterior)<2.2*2.2:
				current_room = room
				district.player.transport_to(room.to_global(room.exit_point+Vector3(0,0.08,-1.3) if room.shopping_center else room.exit_point+Vector3.UP*0.08),0)
				break
	return true

func update_interiors(delta: float) -> void:
	remember_mall_registers()
	if is_instance_valid(current_room) and district.player.global_position.distance_squared_to(current_room.global_position)>40*40:
		current_room = null
	for room in rooms:
		if room.shopping_center and (room==current_room or room.exterior.distance_squared_to(district.player.global_position)<70.0*70.0):
			if room.occupants.is_empty():
				var starts := [Vector3(-10,0.06,-14),Vector3(-10,0.06,0),Vector3(-10,0.06,13),Vector3(10,0.06,13),Vector3(10,0.06,-12),Vector3(-11,4.18,-7),Vector3(11,4.18,4),Vector3(11,4.18,-12)]
				for n in starts.size():
					var visitor := worker(room,starts[n],n in [4,7])
					if visitor.is_police: visitor.set_meta("pursuit_room",room)
					visitor.set_meta("mall_phase",n)
					visitor.set_meta("mall_floor",1 if n>=5 else 0)
					visitor.set_meta("mall_ride_after",2+n%4)
					visitor.speed=1.25
					room.occupants.append(visitor)
			if mall_staff_next<MALL_REGISTERS:
				var kinds := [["ПРОДУКТЫ","АПТЕКА","КАФЕ","ОБУВЬ","КОФЕ"],["ОДЕЖДА","КАФЕ","ДЕТЯМ","ДОМ","АПТЕКА"]]
				for attempt in 2:
					if mall_staff_next>=MALL_REGISTERS:break
					var floor_index:=floori(float(mall_staff_next)/10.0)
					var side: int = -1 if floori(float(mall_staff_next%10)/5.0)==0 else 1
					var index:=mall_staff_next%5
					mall_staff_next+=1
					var id:="%d/%d/%d" % [floor_index,side,index]
					if mall_dead_registers.has(id):continue
					var clerk := worker(room,Vector3(side*17.13,0.06+floor_index*4.1,-17.2+index*8.1+1.3),false)
					clerk.rotation.y = side*PI*0.5
					clerk.set_meta("mall_store",kinds[floor_index][index])
					clerk.set_meta("store_id",id)
					clerk.set_meta("counter_world",room.to_global(Vector3(side*16.25,floor_index*4.1,-17.2+index*8.1+1.3)))
					mall_clerks.append(clerk)
			if mall_guards.is_empty():
				for i in MALL_GUARDS.size():
					var guard := worker(room,Vector3(-2.5+i*5.0,0.06,18.7),false,MALL_GUARDS[i])
					guard.set_meta("security",true)
					guard.rotation.y = room.rotation.y
					mall_guards.append(guard)
			for person in room.occupants:
				if not is_instance_valid(person) or not person.on_shift or person.dead or is_instance_valid(person.ragdoll):
					continue
				if int(person.get_meta("mall_ride_stage",0))>0:
					update_mall_escalator_visitor(room,person,delta)
					continue
				var phase: int = person.get_meta("mall_phase")
				var y := 4.18 if person.get_meta("mall_floor")==1 else 0.06
				var points := [Vector3(-10,y,-14),Vector3(-10,y,13),Vector3(10,y,13),Vector3(10,y,-14)]
				var target: Vector3 = room.to_global(points[phase%points.size()])
				var gap: float = person.position.distance_squared_to(district.player.global_position)
				var rate := 1 if gap < 12*12 else (3 if gap < 40*40 else 8)
				person.move_body(target,delta,person.position.distance_squared_to(target)>0.25,rate)
				if person.position.distance_squared_to(target)<0.30:
					person.set_meta("mall_phase",(phase+1)%points.size())
					var remaining:int=int(person.get_meta("mall_ride_after",3))-1
					person.set_meta("mall_ride_after",remaining)
					if remaining<=0:
						person.set_meta("mall_ride_stage",1)
						person.set_meta("mall_ride_time",0.0)
		elif not room.occupants.is_empty():
			for clerk in mall_clerks:
				if is_instance_valid(clerk) and not clerk.dead:
					retire(clerk)
			mall_clerks.clear()
			mall_staff_next=0
			for guard in mall_guards:
				if is_instance_valid(guard) and not guard.dead:
					retire(guard)
			mall_guards.clear()
			mall_handover = null
			for person in room.occupants:
				if is_instance_valid(person) and person.on_shift and not person.dead:
					retire(person)
			room.occupants.clear()

func update_mall_escalator_visitor(room:Interior,person:Walker,delta:float) -> void:
	var stage:int=person.get_meta("mall_ride_stage",0)
	var upper:bool=person.get_meta("mall_floor",0)==1
	var x:=5.1 if upper else -5.1
	var entrance:=Vector3(x,4.18,-11.4) if upper else Vector3(x,0.06,11.8)
	var board:=Vector3(x,4.0,-9.6) if upper else Vector3(x,0.3,9.5)
	var exit:=Vector3(x,0.06,11.8) if upper else Vector3(x,4.18,-11.4)
	var local:Vector3=room.to_local(person.global_position)
	var elapsed:float=float(person.get_meta("mall_ride_time",0.0))+delta
	person.set_meta("mall_ride_time",elapsed)
	if elapsed>55.0:
		person.set_meta("mall_ride_stage",0)
		person.set_meta("mall_ride_after",3)
		return
	if stage==1:
		var target:Vector3=room.to_global(entrance)
		person.move_body(district.crowd.walking_target(person,target,delta),delta,true)
		if Vector2(local.x-entrance.x,local.z-entrance.z).length()<0.65:
			person.set_meta("mall_ride_stage",2)
	elif stage==2:
		person.move_body(room.to_global(board),delta,true)
		if absf(local.x-x)<0.75 and ((upper and local.z> -9.9) or (not upper and local.z<10.7)):
			person.set_meta("mall_ride_stage",3)
	elif stage==3:
		person.move_body(person.global_position,delta,false)
		if (upper and local.z>10.2) or (not upper and local.z< -9.2):
			person.set_meta("mall_ride_stage",4)
	else:
		person.move_body(room.to_global(exit),delta,true)
		if Vector2(local.x-exit.x,local.z-exit.z).length()<0.9:
			person.set_meta("mall_floor",0 if upper else 1)
			person.set_meta("mall_ride_stage",0)
			person.set_meta("mall_ride_after",3+randi_range(0,3))

func nearby_seller() -> Walker:
	if is_instance_valid(current_room) and current_room.shopping_center:
		var nearest: Walker
		var best := 2.7*2.7
		for clerk in mall_clerks:
			if not is_instance_valid(clerk) or clerk.dead or is_instance_valid(clerk.ragdoll) or not clerk.on_shift:
				continue
			var d := clerk.global_position.distance_squared_to(district.player.global_position)
			if d < best:
				best = d
				nearest = clerk
		return nearest
	if is_instance_valid(active_shop) and is_instance_valid(active_shop.clerk) and not active_shop.clerk.dead and active_shop.clerk.on_shift and active_shop.inside(district.player.position) and active_shop.clerk.global_position.distance_to(district.player.global_position) < 3.0:
		return active_shop.clerk
	return null

func products_for(category: String, seller:Walker=null) -> Array:
	if category == FENCE_CATEGORY:
		return trade_rows()
	if category == "АЛКОМАРКЕТ":
		var drinks: Array = []
		for id in Food.DRINKS:
			var drink: Dictionary = Food.ITEMS[id]
			drinks.append({"label": drink.label, "price": drink.price, "kind": "food", "id": id, "detail": drink.detail})
		return drinks
	if category=="ПАРИКМАХЕРСКАЯ":
		return [{"label":"Обычная стрижка","price":12,"kind":"haircut","style":0},{"label":"Короткая","price":15,"kind":"haircut","style":1},{"label":"С чёлкой","price":20,"kind":"haircut","style":2},{"label":"Очень короткая","price":12,"kind":"haircut","style":3}]
	if category=="ФРУКТЫ":
		return [{"label":"Яблоко","price":2,"kind":"food","id":"apple"},{"label":"Банан","price":3,"kind":"food","id":"banana"}]
	if category=="ОРУЖЕЙНЫЙ МАГАЗИН":
		var stock: Array = []
		for id in WeaponTrade.SHOP_STOCK:
			var item: Array = WeaponTrade.ITEMS[id]
			stock.append({"label": item[0], "price": item[1], "kind": "trade_weapon", "id":id})
		stock.append({"label":"Осколочная граната","price":35,"kind":"grenade"})
		stock.append({"label":"Бронежилет","price":45,"kind":"armor"})
		stock.append({"label":"Бронепластина","price":15,"kind":"armor_plate"})
		return stock
	if category=="НЕЛЕГАЛЬНЫЕ ТОВАРЫ":
		return [
			{"label":"Бур", "price":350, "kind":"vault_drill"},
			{"label":"Отмычка", "price":75, "kind":"lockpick"},
			{"label":"Ключ от подвала участка", "price":800, "kind":"station_key"},
			{"label":"Мастер-ключ", "price":14, "kind":"master_key"},
			{"label":"Полицейский мастер-ключ", "price":28, "kind":"police_master_key"},
			{"label":"Ключ от вертолёта", "price":450, "kind":"helicopter_key"},
			{"label":"Парашют", "price":45, "kind":"parachute"}
		]
	var identity:=str(seller.get_meta("store_id",seller.global_position)) if is_instance_valid(seller) else category
	if is_instance_valid(active_shop) and is_instance_valid(seller) and seller==active_shop.clerk:identity=active_shop.store_name+str(active_shop.global_position)
	var offset:=absi(hash(identity+category))
	if category == "АПТЕКА":
		var packs:=[{"label":"Таблетки (1 шт.)","price":5,"kind":"medicine","amount":1}, {"label":"Таблетки (2 шт.)","price":9,"kind":"medicine","amount":2}]
		if offset%3==0:packs.remove_at(1)
		elif offset%3==1:packs.append({"label":"Вода","price":2,"kind":"food","id":"water"})
		return packs
	if category in ["ОДЕЖДА","ОБУВЬ","ДЕТЯМ"]:
		var clothes:=[{"label":"Серая куртка","price":8,"kind":"clothes","color":"#727981"}, {"label":"Коричневая куртка","price":8,"kind":"clothes","color":"#654842"}, {"label":"Зелёная куртка","price":8,"kind":"clothes","color":"#3d5c50"}]
		return [clothes[offset%3],clothes[(offset+1)%3]]
	var ids := Food.ITEMS.keys()
	for id in Food.DRINKS:
		ids.erase(id)
	if category in ["КАФЕ","КОФЕ"]:ids=["burger","cola","sandwich","cheeseburger","fries","water","salad"]
	var rng:=RandomNumberGenerator.new()
	rng.seed=offset
	for i in range(ids.size()-1,0,-1):
		var j:=rng.randi_range(0,i)
		var temp=ids[i]
		ids[i]=ids[j]
		ids[j]=temp
	var products:Array=[]
	for i in mini(6,ids.size()):
		var id:String=ids[i]
		var item:Dictionary=Food.ITEMS[id]
		products.append({"label":item.label,"price":item.price,"kind":"food","id":id})
	return products

func payment_options(category: String) -> int:
	match category:
		"ФРУКТЫ", "НЕЛЕГАЛЬНЫЕ ТОВАРЫ", FENCE_CATEGORY:
			return Pay.CASH
		"ОДЕЖДА", "ОБУВЬ", "ДЕТЯМ":
			return Pay.CARD
		_:
			return Pay.BOTH

func buy_product(product: Dictionary, method := Pay.CASH) -> String:
	var hero = district.player
	if hero.weapon != hero.Weapon.FISTS:
		return "Уберите оружие"
	if product.kind in ["sell_crate", "sell_gold", "sell_weapon"]:
		return sell_product(product)
	if product.kind == "trade_weapon":
		if product.id not in WeaponTrade.SHOP_STOCK:
			return "Нет в продаже"
		if hero.owns_trade_weapon(product.id):
			return "Оружие уже есть"
	if product.kind in ["master_key","police_master_key"] and hero.master_keys+hero.police_master_keys>=3:
		return "Можно носить не больше трёх ключей"
	if product.kind=="parachute" and hero.parachute_owned:return "Парашют уже куплен"
	if product.kind=="helicopter_key" and hero.helicopter_key_owned:return "Ключ от вертолёта уже куплен"
	if product.kind=="armor" and hero.armor>=100:return "Бронежилет уже надет"
	var allowed: int = payment_options(shop_menu.category) if shop_menu.visible else Pay.BOTH
	if method not in [Pay.CARD, Pay.CASH] or (allowed & method) == 0:
		return "Этот способ оплаты недоступен"
	if method == Pay.CARD:
		if not hero.bank_account:
			return "Сначала откройте счёт в банке"
		if hero.bank_balance < product.price:
			return "На счёте недостаточно денег"
		hero.bank_balance -= product.price
	else:
		if hero.money < product.price:
			return "Недостаточно наличных"
		hero.money -= product.price
	if product.kind == "master_key":
		hero.master_keys+=1
	elif product.kind == "station_key":
		hero.station_basement_keys+=1
	elif product.kind == "vault_drill":
		hero.vault_drills+=1
	elif product.kind == "lockpick":
		hero.lockpicks += 1
	elif product.kind == "police_master_key":
		hero.police_master_keys+=1
	elif product.kind == "parachute":
		hero.parachute_owned=true
		if is_instance_valid(hero.parachute_pack):hero.parachute_pack.show()
	elif product.kind == "helicopter_key":
		hero.helicopter_key_owned=true
	elif product.kind == "haircut":
		hero.avatar.set_haircut(product.style)
	elif product.kind == "trade_weapon":
		var ammo := {"pistol": hero.MAGAZINE_SIZE, "deagle": 7, "rifle": 30, "ak": 30, "rpg": 1, "machine_gun": 100}
		hero.receive_weapon_item(product.id, int(ammo.get(product.id, 0)))
	elif product.kind == "armor_plate":
		hero.armor_plates += 1
	elif product.kind == "armor":
		hero.armor=100
		if is_instance_valid(hero.armor_visual):hero.armor_visual.show()
	elif product.kind == "grenade":
		hero.grenade_count+=1
	elif product.kind == "medicine":
		hero.medicine += int(product.amount)
	elif product.kind == "food":
		var id:String=product.id
		hero.food_inventory[id]=int(hero.food_inventory.get(id,0))+1
	else:
		var color: String = product.color
		hero.avatar.materials.shell.set_shader_parameter("color",Color(color))
		hero.avatar.appearance["jacket"] = color
		if is_instance_valid(hero.armed_view.sleeve_view):
			hero.armed_view.sleeve_view.material_override.albedo_color = Color(color)
	return "Куплено: " + str(product.label)

func raise_alarm(seller: Walker, guards: Array, at: Vector3) -> void:
	seller.set_meta("alarm_until",Time.get_ticks_msec()+800)
	var hero = district.player
	var event := {"location":at,"culprit":hero,"vehicle":hero.car,"outfit":hero.avatar.appearance.duplicate(true),"level":3}
	district.police.start_player_case(event,false)
	district.police.show_notice("Тревожная кнопка! Охрана вызвана")
	for guard in guards:
		if not is_instance_valid(guard) or guard.dead or is_instance_valid(guard.ragdoll):
			continue
		guard.on_shift = false
		guard.end_confrontation()
		guard.threat_actor = hero
		guard.threat = hero.global_position
		guard.threat_response = Walker.Response.FIGHT
		guard.arms = Walker.Arms.FISTS
		guard.reaction = Walker.Reaction.TURN
		guard.reaction_age = 0.0
		guard.threatened_for = 35.0

func rob_seller(seller: Walker) -> void:
	var hero = district.player
	if hero.weapon not in [hero.Weapon.KNIFE,hero.Weapon.PISTOL,hero.Weapon.RIFLE] or not hero.owns_weapon(hero.weapon):
		district.police.show_notice("Для ограбления нужно оружие")
		return
	if is_instance_valid(current_room) and current_room.shopping_center:
		var id: String = seller.get_meta("store_id")
		if mall_robbed.has(id) or is_instance_valid(mall_handover):
			district.police.show_notice("Касса уже ограблена")
			return
		mall_handover = seller
		mall_handover_time = 1.15
		seller.set_meta("hands_up",true)
		raise_alarm(seller,mall_guards,current_room.exterior)
	else:
		if active_shop.threaten():
			active_shop.reported = true
			var guard = shop_guards.get(active_shop)
			raise_alarm(seller,[guard],active_shop.global_position)

func update_mall_handover(delta: float) -> void:
	if not is_instance_valid(mall_handover):
		return
	if mall_handover.dead or not is_instance_valid(current_room) or district.player.weapon not in [district.player.Weapon.KNIFE,district.player.Weapon.PISTOL,district.player.Weapon.RIFLE] or mall_handover.global_position.distance_to(district.player.global_position) > 3.5:
		mall_handover.remove_meta("hands_up")
		mall_handover = null
		return
	mall_handover_time -= delta
	if mall_handover_time <= 0:
		mall_robbed[mall_handover.get_meta("store_id")] = true
		var money := randi_range(MALL_TILL.x,MALL_TILL.y)
		district.player.money += money
		district.police.show_found("%d ₽ из кассы" % money)
		mall_handover = null

func interact() -> bool:
	if bank.interact(): return true
	if is_instance_valid(district.police.station.vault) and district.police.station.vault.interact():return true
	if trunk_unlock_elapsed>=0.0:
		cancel_trunk_unlock()
		district.police.show_notice("Взлом отменён")
		return true
	if not fence_prompt().is_empty():
		if district.player.weapon != district.player.Weapon.FISTS:
			district.police.show_notice("Уберите оружие")
		else:
			shop_menu.open_for(self, fence_seller, FENCE_CATEGORY)
		return true
	if not black_market_prompt().is_empty():
		shop_menu.open_for(self,black_market_seller,"НЕЛЕГАЛЬНЫЕ ТОВАРЫ")
		return true
	var businesses:=district.get_node_or_null("Businesses")
	if is_instance_valid(businesses) and businesses.interact():return true
	var trunk=nearby_trunk()
	if is_instance_valid(trunk):
		search_trunk(trunk)
		return true
	if loot_nearby_person():return true
	var gyms:=district.get_node_or_null("UndergroundGyms")
	if is_instance_valid(gyms) and gyms.interact():return true
	var trams := district.get_node_or_null("TramSystem")
	if is_instance_valid(trams) and trams.interact():
		return true
	var air := district.get_node_or_null("PoliceAir")
	if is_instance_valid(air) and air.interact():
		return true
	if is_instance_valid(active_shop) and active_shop.loot_register():
		return true
	if loot_mall_register():
		return true
	var seller := nearby_seller()
	if is_instance_valid(seller):
		var hero = district.player
		if hero.weapon == hero.Weapon.FISTS:
			var category: String = seller.get_meta("mall_store") if seller.has_meta("mall_store") else "ПРОДУКТЫ"
			shop_menu.open_for(self,seller,category)
		else:
			rob_seller(seller)
		return true
	if district.pickups.collect():
		return true
	if use_portal():
		return true
	if near_wardrobe():
		outfit_index = (outfit_index+1)%3
		var hero = district.player
		var colors := ["#727981","#654842","#3d5c50"]
		hero.avatar.materials.shell.set_shader_parameter("color",Color(colors[outfit_index]))
		if is_instance_valid(hero.armed_view.sleeve_view):
			hero.armed_view.sleeve_view.material_override.albedo_color = Color(colors[outfit_index])
		hero.avatar.appearance["jacket"] = colors[outfit_index]
		district.police.show_notice("Вы сменили куртку")
		return true
	return false

func nearby_dead_person() -> Node3D:
	var hero=district.player
	if hero.flying or hero.car_phase>=hero.CarPhase.APPROACHING or is_instance_valid(hero.ragdoll):return null
	var target:Node3D
	var closest:=1.8*1.8
	for person in district.crowd.agents:
		if not is_instance_valid(person) or not person.dead or person.get_meta("searched",false):continue
		var at:Vector3=person.ragdoll.center() if is_instance_valid(person.ragdoll) else person.global_position
		var distance:float=hero.global_position.distance_squared_to(at)
		if distance<closest:
			closest=distance
			target=person
	for vehicle in district.vehicles.cars:
		if not is_instance_valid(vehicle):continue
		for occupant in [[vehicle.ai_driver,vehicle.driver_dead],[vehicle.ai_partner,vehicle.partner_health<=0]]:
			var person:Node3D=occupant[0]
			if not is_instance_valid(person) or not occupant[1] or person.get_meta("searched",false):continue
			var distance:float=hero.global_position.distance_squared_to(person.global_position)
			if distance<closest:
				closest=distance
				target=person
	var trams:=district.get_node_or_null("TramSystem")
	if is_instance_valid(trams):
		for tram in trams.trams:
			if not is_instance_valid(tram):continue
			var candidates:Array=tram.passengers.duplicate()
			if is_instance_valid(tram.driver):candidates.append(tram.driver)
			for person in candidates:
				if not is_instance_valid(person) or not person.get_meta("tram_dead",false) or person.get_meta("searched",false):continue
				var at:Vector3=person.global_position
				for entry in tram.cabin_ragdolls:
					if entry.person==person and is_instance_valid(entry.rag):
						at=entry.rag.center()
						break
				var distance:float=hero.global_position.distance_squared_to(at)
				if distance<closest:
					closest=distance
					target=person
	return target

func loot_nearby_person() -> bool:
	var target:=nearby_dead_person()
	if not is_instance_valid(target):return false
	target.set_meta("searched",true)
	var hero=district.player
	var found:=PackedStringArray()
	if randf()<0.35:
		var amount:=mini(randi_range(5,120),mini(randi_range(5,120),randi_range(5,120)))
		hero.money+=amount
		found.append("%d руб." % amount)
	if randf()<0.08:
		hero.medicine+=1
		found.append("таблетки")
	if randf()<0.22:
		var choices:=["burger","sandwich","apple","water","banana"]
		var id:String=choices.pick_random()
		hero.food_inventory[id]=int(hero.food_inventory.get(id,0))+1
		found.append(Food.ITEMS[id].label.to_lower())
	if randf()<0.10:
		found.append("нож (лишний)" if hero.receive_weapon_item("knife") else "нож")
	if randf()<0.01:
		found.append("пистолет (лишний)" if hero.receive_weapon_item("pistol") else "пистолет")
	add_key_loot(found)
	if randf()<0.01:
		hero.station_basement_keys+=1
		found.append("ключ от подвала участка")
	if found.is_empty(): district.police.show_notice("Ничего не найдено")
	else: district.police.show_found(", ".join(found))
	return true

func loot_mall_register() -> bool:
	if not is_instance_valid(current_room) or not current_room.shopping_center:return false
	remember_mall_registers()
	var id:=nearby_dead_mall_register()
	if id.is_empty():return false
	var register:Dictionary=mall_dead_registers[id]
	mall_robbed[id]=true
	district.player.money+=int(register.amount)
	district.police.show_found("%d ₽ из кассы" % int(register.amount))
	return true

func remember_mall_registers() -> void:
	for clerk in mall_clerks:
		if is_instance_valid(clerk) and clerk.dead and clerk.has_meta("store_id") and not mall_dead_registers.has(clerk.get_meta("store_id")):
			mall_dead_registers[clerk.get_meta("store_id")]={"point":clerk.get_meta("counter_world",clerk.global_position),"amount":randi_range(MALL_TILL.x,MALL_TILL.y)}

func nearby_dead_mall_register() -> String:
	if not is_instance_valid(current_room) or not current_room.shopping_center:return ""
	for id in mall_dead_registers:
		if mall_robbed.has(id):continue
		var register:Dictionary=mall_dead_registers[id]
		var delta:Vector3=district.player.global_position-register.point
		if absf(delta.y)<1.8 and Vector2(delta.x,delta.z).length()<2.1:
			return str(id)
	return ""

