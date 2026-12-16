extends Node3D

var city:Node3D
var buildings:Array[Node3D]=[]
var market_sellers:Array[Node3D]=[]
var timer:=0.0
const FOOTPRINT_CELL:=64.0
var footprints:Array[PackedVector2Array]=[]
var footprint_grid:Dictionary={}

func configure(world:Node3D, map_buildings:Array, mall_ring:Array) -> void:
	city=world
	for entry in map_buildings:
		if entry.size()>2: index_footprint(entry[2])
	if not mall_ring.is_empty(): index_footprint(mall_ring)
	call_deferred("build_places")

func index_footprint(raw:Array) -> void:
	var polygon:=PackedVector2Array()
	for point in raw:
		polygon.append(Vector2(float(point[0]),float(point[1]))*city.MAP_SPACING)
	if polygon.size()<3:return
	var bounds:=Rect2(polygon[0],Vector2.ZERO)
	for point in polygon: bounds=bounds.expand(point)
	var index:=footprints.size()
	footprints.append(polygon)
	for x in range(floori(bounds.position.x/FOOTPRINT_CELL),floori(bounds.end.x/FOOTPRINT_CELL)+1):
		for z in range(floori(bounds.position.y/FOOTPRINT_CELL),floori(bounds.end.y/FOOTPRINT_CELL)+1):
			var cell:=Vector2i(x,z)
			if not footprint_grid.has(cell):footprint_grid[cell]=[]
			footprint_grid[cell].append(index)

func polygon_clear(polygon:PackedVector2Array) -> bool:
	var bounds:=Rect2(polygon[0],Vector2.ZERO)
	for point in polygon:bounds=bounds.expand(point)
	var seen:Dictionary={}
	for x in range(floori(bounds.position.x/FOOTPRINT_CELL),floori(bounds.end.x/FOOTPRINT_CELL)+1):
		for z in range(floori(bounds.position.y/FOOTPRINT_CELL),floori(bounds.end.y/FOOTPRINT_CELL)+1):
			for index in footprint_grid.get(Vector2i(x,z),[]):
				if seen.has(index):continue
				seen[index]=true
				var building:PackedVector2Array=footprints[index]
				if Geometry2D.is_point_in_polygon(polygon[0],building) or Geometry2D.is_point_in_polygon(building[0],polygon) or not Geometry2D.intersect_polygons(polygon,building).is_empty():return false
	return true

func site_polygon(site:Vector3,basis:Basis) -> PackedVector2Array:
	var result:=PackedVector2Array()
	for corner in [Vector3(-6,0,-5.5),Vector3(6,0,-5.5),Vector3(6,0,5.5),Vector3(-6,0,5.5)]:
		var point:Vector3=site+basis*corner
		result.append(Vector2(point.x,point.z))
	return result

func build_places() -> void:
	# Let the map's static colliders enter the physics world before testing sites.
	await get_tree().physics_frame
	await get_tree().physics_frame
	var places := [
		{"kind":"gun","anchor":Vector3(200,0,-100)},
		{"kind":"barber","anchor":Vector3(-460,0,-500)},
		{"kind":"barber","anchor":Vector3(800,0,500)},
		{"kind":"liquor","anchor":Vector3(-45,0,110),"name":"Солод"},
		{"kind":"liquor","anchor":Vector3(715,0,-745),"name":"Погребок"},
		{"kind":"liquor","anchor":Vector3(-250,0,725),"name":"Три бочки"},
	]
	for place in places:
		var site:=find_site(place.anchor, place.kind == "liquor")
		if site.is_empty():
			push_warning("Не удалось подобрать свободное место для магазина")
			continue
		var b:=preload("res://business_building.gd").new()
		b.kind=place.kind
		b.store_name=place.get("name", "")
		b.position=site.position
		b.rotation.y=site.yaw
		add_child(b)
		buildings.append(b)

func find_site(anchor:Vector3, clear_front := false) -> Dictionary:
	var bounds=preload("res://map_bounds.gd")
	var shape:=BoxShape3D.new()
	shape.size=Vector3(10.2,3.1,9.2)
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=shape
	query.collision_mask=1|16|32
	var front := PhysicsShapeQueryParameters3D.new()
	if clear_front:
		var front_shape := BoxShape3D.new()
		front_shape.size = Vector3(8.5, 2.8, 6.0)
		front.shape = front_shape
		front.collision_mask = query.collision_mask
	for radius in [0.0,25.0,50.0,75.0,100.0,135.0,175.0,220.0,270.0]:
		for i in (1 if radius==0.0 else 24):
			var p:=anchor+Vector3(cos(i*TAU/24.0)*radius,0,sin(i*TAU/24.0)*radius)
			if p.x<bounds.MIN_X+14 or p.x>bounds.MAX_X-14 or p.z<bounds.MIN_Z+14 or p.z>bounds.MAX_Z-14:continue
			var close:=false
			for shop in city.services.shops:
				if shop.global_position.distance_squared_to(p)<100.0*100.0:close=true;break
			for other in buildings:
				if other.global_position.distance_squared_to(p)<220.0*220.0:close=true;break
			if close:continue
			var road:=nearest_road(p)
			if road.is_empty() or road.distance<12.0 or road.distance>45.0:continue
			var toward:Vector3=road.point-p
			var yaw:=atan2(toward.x,toward.z)
			var basis:=Basis(Vector3.UP,yaw)
			if not polygon_clear(site_polygon(p,basis)):continue
			var clear:=true
			# Reject road, pavement, paths, market surfaces and water across the
			# whole footprint, not just at its centre.
			for x in range(-5,6,2):
				for z in range(-5,6,2):
					var sample:Vector3=p+basis*Vector3(x,0,z)
					if city.ground_levels.sample(sample)>=preload("res://ground_levels.gd").WATER or city.water_system.contains(sample):
						clear=false
						break
				if not clear:break
			if not clear:continue
			var space := get_world_3d().direct_space_state
			if clear_front:
				front.transform = Transform3D(basis, p + basis*Vector3(0,1.48,6.6))
				if not space.intersect_shape(front, 1).is_empty(): continue
			query.transform=Transform3D(basis,p+Vector3.UP*1.6)
			if space.intersect_shape(query,1).is_empty() and access_clear(p,basis,road.point):
				return {"position":Vector3(p.x,0.04,p.z),"yaw":yaw}
	return {}

func access_clear(site:Vector3,basis:Basis,road:Vector3) -> bool:
	# Keep a walkable connection to the nearest street, including across fences
	# and other roadside props that do not overlap the building itself.
	var start:=site+basis*Vector3(0,0,4.2)
	var toward:=Vector3(road.x-start.x,0,road.z-start.z)
	if toward.length()<1.0:return false
	var finish:=start+toward.normalized()*maxf(0.0,toward.length()-4.0)
	var side:=toward.normalized().cross(Vector3.UP)*0.6
	var corridor:=PackedVector2Array([Vector2(start.x+side.x,start.z+side.z),Vector2(finish.x+side.x,finish.z+side.z),Vector2(finish.x-side.x,finish.z-side.z),Vector2(start.x-side.x,start.z-side.z)])
	if not polygon_clear(corridor):return false
	var capsule:=CapsuleShape3D.new()
	capsule.radius=0.28
	capsule.height=1.75
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=capsule
	query.transform.origin=start+Vector3.UP*0.94
	query.motion=toward.normalized()*maxf(0.0,toward.length()-4.0)
	query.collision_mask=1|16|32
	return get_world_3d().direct_space_state.cast_motion(query)[0]>0.995

func nearest_road(at:Vector3) -> Dictionary:
	var center:Vector2i=city.vehicles.population_cell(at)
	var best:=INF
	var closest:=Vector3.ZERO
	for x in range(-1,2):
		for z in range(-1,2):
			for index in city.vehicles.spawn_grid.get(center+Vector2i(x,z),[]):
				var lane=city.vehicles.lanes[index]
				var point:Vector3=Geometry3D.get_closest_point_to_segment(at,lane.at(0),lane.at(lane.length))
				var gap:=at.distance_squared_to(point)
				if gap<best:best=gap;closest=point
	if best==INF:return {}
	return {"point":closest,"distance":sqrt(best)}

func _physics_process(delta:float) -> void:
	if not is_instance_valid(city) or not city.player.active:return
	timer-=delta
	if timer>0:return
	timer=1.0
	for b in buildings:
		var near:bool=b.global_position.distance_squared_to(city.player.global_position)<60.0*60.0
		if near and not is_instance_valid(b.worker):
			b.worker=city.services.worker(b,Vector3(0,0.03,-2.52),false)
			b.worker.set_meta("business_kind",b.kind)
			b.worker.rotation.y=b.rotation.y+PI
			if b.kind == "liquor":
				b.worker.avatar.materials.shell.set_shader_parameter("color", Color("#593e36"))
				b.worker.avatar.materials.denim.set_shader_parameter("color", Color("#363a2e"))
			if b.kind=="barber":
				b.worker.set_meta("desk_work",true)
				b.customer=city.services.worker(b,Vector3(2.7,0.22,-1.45),false)
				b.customer.set_meta("salon_customer",true)
				b.customer.rotation.y=b.rotation.y
		elif not near and is_instance_valid(b.worker) and not b.worker.dead:
			city.services.retire(b.worker)
			b.worker=null
			if is_instance_valid(b.customer) and not b.customer.dead:city.services.retire(b.customer)
			b.customer=null
	var market:=city.get_node_or_null("Market")
	if not is_instance_valid(market):return
	if market_sellers.is_empty() and city.player.global_position.distance_squared_to(city.radar.market)<65.0*65.0:
		for i in mini(6,market.seller_points.size()):
			var entry:Dictionary=market.seller_points[i]
			var seller=city.services.worker(self,entry.position,false)
			seller.rotation.y=entry.yaw
			seller.set_meta("business_kind","fruit")
			market_sellers.append(seller)
	elif not market_sellers.is_empty() and city.player.global_position.distance_squared_to(city.radar.market)>85.0*85.0:
		for seller in market_sellers:
			if is_instance_valid(seller) and not seller.dead:city.services.retire(seller)
		market_sellers.clear()

func nearby_seller() -> Node3D:
	var candidates:Array=market_sellers.duplicate()
	for b in buildings:
		if is_instance_valid(b.worker):candidates.append(b.worker)
	var nearest:Node3D
	var best:=2.8*2.8
	for seller in candidates:
		if not is_instance_valid(seller) or seller.dead or is_instance_valid(seller.ragdoll):continue
		var d:float=seller.global_position.distance_squared_to(city.player.global_position)
		if d<best:nearest=seller;best=d
	return nearest

func interact() -> bool:
	var seller:=nearby_seller()
	if not is_instance_valid(seller):return false
	if city.player.weapon!=city.player.Weapon.FISTS:
		city.police.show_notice("Уберите оружие")
		return true
	var kind:String=seller.get_meta("business_kind")
	var categories := {"barber":"ПАРИКМАХЕРСКАЯ", "gun":"ОРУЖЕЙНЫЙ МАГАЗИН", "fruit":"ФРУКТЫ", "liquor":"АЛКОМАРКЕТ"}
	var category: String = categories[kind]
	city.services.shop_menu.open_for(city.services,seller,category)
	return true
