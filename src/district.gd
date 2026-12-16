extends Node3D

const ImpactEffects = preload("res://impact_effects.gd")
const ActionOverlay = preload("res://action_overlay.gd")
const CityUI = preload("res://city_ui.gd")
const MainMenu = preload("res://main_menu.gd")
const GraphicsSettings = preload("res://graphics_settings.gd")
const Explorer = preload("res://explorer.gd")
const FACADE = preload("res://facade.gdshader")
const Foliage = preload("res://foliage.gdshader")
const GroundLevels = preload("res://ground_levels.gd")
const Ground = preload("res://ground.gdshader")
const TramRails = preload("res://tram_rails.gd")
const PedestrianTraffic = preload("res://pedestrian_traffic.gd")
const TrafficLights = preload("res://traffic_lights.gd")
const UrbanDetails = preload("res://urban_details.gd")
const MetroEntry = preload("res://metro_entry.gd")
const Market = preload("res://market.gd")
const StreetDetails = preload("res://street_details.gd")
const BuildingDetails = preload("res://building_details.gd")
const DetailColliders = preload("res://detail_colliders.gd")
const BreakableProps = preload("res://breakable_props.gd")
const VehicleTraffic = preload("res://vehicle_traffic.gd")
const DistrictPolice = preload("res://district_police.gd")
const PoliceStation = preload("res://police_station.gd")
const Controls = preload("res://control_bindings.gd")
const MAP_SPACING := 0.68
const GROUND_MESH_CELL_SIZE := 128.0
const RENDER_SECTOR := 160.0
const ROAD_WIDTH := 0.78
const ROAD_HEIGHTS := [GroundLevels.PATH, GroundLevels.LOCAL_ROAD, GroundLevels.MAIN_ROAD]
const SPAWN := Vector3(-20.0 * MAP_SPACING, 0.25, 42.0 * MAP_SPACING)
const WALL_COLORS := ["#a79e90", "#a1a39f", "#a79584", "#b1a79a", "#9ba2a1"]

var graphics := GraphicsSettings.new()
var game_environment: Environment
var daylight: DirectionalLight3D
var settings_panel: Control
var settings_tabs: TabContainer
var settings_button: Button
var news_button: Button
var draw_distance: OptionButton
var antialias: OptionButton
var settings_status: Label
var player: Explorer
var crowd: PedestrianTraffic
var breakables := BreakableProps.new()
var vehicles := VehicleTraffic.new()
var services := preload("res://district_services.gd").new()
var radar := preload("res://district_radar.gd").new()
var background := preload("res://background_traffic.gd").new()
var places: Dictionary
var police := DistrictPolice.new()
var action_overlay: ActionOverlay
var full_map := preload("res://district_map.gd").new()
var navigation := preload("res://route_navigation.gd").new()
var pickups := preload("res://weapon_pickups.gd").new()
var ground_colliders:Array[StaticBody3D]=[]
var ground_levels:GroundLevels
var water_system:Node3D
var high_flight := false
var foliage_sectors: Dictionary = {}
var foliage_view := Vector3.INF
var binding_wait := ""
var binding_buttons: Dictionary = {}
var binding_status: Label
var menu: MainMenu
var hud: Control
var ui_hidden := false
var prompt_box: PanelContainer
var prompt_key: Label
var mode_label: Label
var start_button: Button
var explored := false
var cheat_console:CanvasLayer

func _ready() -> void:
	Controls.setup()
	graphics.load_preferences()
	graphics.setup_sound()
	get_tree().node_added.connect(route_sound)
	graphics.apply_antialiasing(get_viewport())
	build_environment()
	places = JSON.parse_string(FileAccess.get_file_as_string("res://district_places.json"))
	build_ground()
	build_map_boundaries()
	add_child(breakables)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://map_data.json"))
	data["tram"] = widen_tram_tracks(data.get("tram", []))
	var mall_ring: Array = []
	for entry in data.buildings.duplicate():
		if entry.size()>6 and entry[3]=="retail" and entry[4]==667 and entry[6]=="2":
			mall_ring = entry[2]
			data.buildings.erase(entry)
			break
	for key in ["trees","courtyard_trees","shrubs"]:
		data[key] = data[key].filter(foliage_allowed)
	build_map(data)
	clear_road_obstructions(data)
	if not mall_ring.is_empty():
		var mall_shell := preload("res://mall_exterior.gd").new()
		add_child(mall_shell)
		mall_shell.build(mall_ring,MAP_SPACING)
	player = Explorer.new()
	player.mouse_sensitivity=graphics.mouse_sensitivity
	player.home = SPAWN
	add_child(player)
	water_system=preload("res://district_water.gd").new()
	water_system.name="WaterSystem"
	add_child(water_system)
	water_system.configure(self,data.get("water",[]),MAP_SPACING)
	player.water_system=water_system
	player.collision_mask |= 6 | 8 | BreakableProps.DEBRIS_LAYER | TramRails.WALK_LAYER
	player.camera_arm.collision_mask |= 8 | BreakableProps.DEBRIS_LAYER
	var impacts := ImpactEffects.new()
	add_child(impacts)
	player.impact_effects = impacts
	crowd.scene_player = player
	player.vehicle_traffic = vehicles
	vehicles.player = player
	vehicles.pedestrians = crowd
	apply_draw_distance()
	build_interface()
	cheat_console=preload("res://cheat_console.gd").new()
	add_child(cheat_console)
	cheat_console.configure(self)
	add_child(police)
	police.configure(player, vehicles, crowd, places.station)
	var air := preload("res://district_air.gd").new()
	air.name = "PoliceAir"
	add_child(air)
	air.configure(self)
	add_child(services)
	services.configure(self,places)
	player.interact_shop = services.interact
	var businesses:=preload("res://businesses.gd").new()
	businesses.name="Businesses"
	add_child(businesses)
	businesses.configure(self, data.get("buildings", []), mall_ring)
	var trams := preload("res://tram_system.gd").new()
	trams.name = "TramSystem"
	add_child(trams)
	trams.configure(self,data.get("tram",[]),MAP_SPACING,data.get("roads",[]))
	var gyms:=preload("res://underground_gyms.gd").new()
	gyms.name="UndergroundGyms"
	add_child(gyms)
	gyms.configure(self)
	var gangs:=preload("res://district_gangs.gd").new()
	gangs.name="DistrictGangs"
	add_child(gangs)
	gangs.configure(self)
	hud.add_child(radar)
	radar.configure(self,data,places)
	police.street_context = func(): return radar.street_distance > 22.0
	add_child(background)
	background.configure(self)
	vehicles.background = background
	crowd.background = background
	police.booking_started.connect(close_weapon_wheel)
	police.death_cleanup = clear_death_scene
	add_child(pickups)
	pickups.city = self
	hud.add_child(full_map)
	add_child(navigation)
	navigation.configure(self)
	var medical := preload("res://medical_response.gd").new()
	medical.name = "MedicalResponse"
	add_child(medical)
	medical.configure(self)
	police.medical_called.connect(medical.request)
	crowd.dialogue.connect(action_overlay.show_subtitle)
	get_window().focus_exited.connect(close_weapon_wheel)
	show_menu()

func widen_tram_tracks(tracks:Array) -> Array:
	var result:Array=[]
	for raw in tracks:
		var shifted:Array=[]
		for i in raw.size():
			var before: Array=raw[maxi(0,i-1)]
			var after: Array=raw[mini(raw.size()-1,i+1)]
			var direction:=Vector2(float(after[0])-float(before[0]),float(after[1])-float(before[1])).normalized()
			# The source tracks run in opposite directions; move each one away
			# from its neighbour instead of shifting the two tracks together.
			var offset:=-direction.orthogonal()*(0.85/MAP_SPACING)
			shifted.append([float(raw[i][0])+offset.x,float(raw[i][1])+offset.y])
		result.append(shifted)
	return result

func clear_road_obstructions(data:Dictionary) -> void:
	var grid:Dictionary={}
	var cell_size:=24.0
	for item in data.get("roads",[]):
		if int(item[1])==0:continue
		var line:Array=item[2]
		var radius:float=maxf(0.5,float(item[0])*ROAD_WIDTH*0.5-0.18)
		for i in range(line.size()-1):
			var a:=Vector2(float(line[i][0]),float(line[i][1]))*MAP_SPACING
			var b:=Vector2(float(line[i+1][0]),float(line[i+1][1]))*MAP_SPACING
			var low:=Vector2i(floori((minf(a.x,b.x)-radius)/cell_size),floori((minf(a.y,b.y)-radius)/cell_size))
			var high:=Vector2i(floori((maxf(a.x,b.x)+radius)/cell_size),floori((maxf(a.y,b.y)+radius)/cell_size))
			for x in range(low.x,high.x+1):
				for z in range(low.y,high.y+1):
					var key:=Vector2i(x,z)
					if not grid.has(key):grid[key]=[]
					grid[key].append([a,b,radius])
	for line in data.get("tram",[]):
		for i in range(line.size()-1):
			var a:=Vector2(float(line[i][0]),float(line[i][1]))*MAP_SPACING
			var b:=Vector2(float(line[i+1][0]),float(line[i+1][1]))*MAP_SPACING
			var radius:=1.65
			var low:=Vector2i(floori((minf(a.x,b.x)-radius)/cell_size),floori((minf(a.y,b.y)-radius)/cell_size))
			var high:=Vector2i(floori((maxf(a.x,b.x)+radius)/cell_size),floori((maxf(a.y,b.y)+radius)/cell_size))
			for x in range(low.x,high.x+1):
				for z in range(low.y,high.y+1):
					var key:=Vector2i(x,z)
					if not grid.has(key):grid[key]=[]
					grid[key].append([a,b,radius])
	for piece in breakables.pieces:
		if piece.detached or piece.kind not in ["tree","lamp","sign","signal"]:continue
		var origin:Vector3=piece.anchor.origin
		var point:=Vector2(origin.x,origin.z)
		var key:=Vector2i(floori(point.x/cell_size),floori(point.y/cell_size))
		var remove:=false
		for segment in grid.get(key,[]):
			var a:Vector2=segment[0]
			var b:Vector2=segment[1]
			var ab:=b-a
			var t:=clampf((point-a).dot(ab)/maxf(ab.length_squared(),0.0001),0.0,1.0)
			if point.distance_squared_to(a+ab*t)<float(segment[2])*float(segment[2]):
				remove=true
				break
		if remove:
			piece.detached=true
			piece.permanently_removed=true
			piece.body.shape_owner_set_disabled(piece.owner,true)
			for part in piece.parts:
				part[0].set_instance_transform(part[1],Transform3D(Basis.from_scale(Vector3.ZERO),part[2].origin))

func clear_death_scene() -> void:
	var trams := get_node_or_null("TramSystem")
	if is_instance_valid(trams):
		trams.reset_wrecks()
	var air := get_node_or_null("PoliceAir")
	if is_instance_valid(air):
		air.clear_scene()
	var medical := get_node_or_null("MedicalResponse")
	if is_instance_valid(medical):
		medical.clear_callouts()
	breakables.restore_all()
	police.lamp_posts.clear()
	for piece in breakables.pieces:
		if piece.kind == "lamp" and not piece.permanently_removed:
			police.lamp_posts.append(piece.anchor.origin)
	pickups.clear_drops()
	for agent in crowd.agents.duplicate():
		if agent.dead or police.officers.has(agent):
			if police.caller == agent:
				police.clear_report()
			police.officers.erase(agent)
			crowd.agents.erase(agent)
			if agent.has_meta("traveler"):
				background.sleep_actor(agent)
			if is_instance_valid(agent.workplace) and agent.workplace.has_method("report_death"):
				if agent.workplace.clerk == agent:
					agent.workplace.clerk = null
					agent.workplace.clerk_dead = agent.dead
				agent.workplace.shoppers.erase(agent)
			if agent in services.staff:
				services.missing_staff.erase(agent.get_meta("post", -1))
				services.staff.erase(agent)
			agent.queue_free()
	for car in vehicles.cars.duplicate():
		if car.damage > 0.01 or car.wrecked or car.exploded or car.driver_dead or car.stolen_by_player or car.has_meta("callout"):
			if is_instance_valid(car.reserved_by):
				car.reserved_by = null
			if car.has_meta("traveler"):
				var traveler = car.get_meta("traveler")
				traveler.retired = true
				traveler.actor = null
				background.ghosts.erase(traveler)
			for slot in services.parking:
				if slot.unit == car:
					slot.unit = null
					slot.taken = false
			vehicles.cars.erase(car)
			car.queue_free()
	for stain in player.impact_effects.stains + player.impact_effects.pools:
		if is_instance_valid(stain):
			stain.queue_free()
	player.impact_effects.stains.clear()
	player.impact_effects.pools.clear()

func foliage_allowed(raw: Array) -> bool:
	var pos := Vector2(raw[0],raw[1])*MAP_SPACING
	# Keep the doorway and both vehicle arcs clear of trunks and overhanging crowns.
	const Bank = preload("res://city_bank.gd")
	if pos.distance_squared_to(Bank.SITE)<32*32:
		var forecourt := (pos-Bank.SITE).rotated(Bank.FRONT_YAW)
		if forecourt.y>7.5 and forecourt.distance_squared_to(Vector2(0,8.5))<21*21:
			return false
	for entry in [places.station]+places.shops:
		var delta := (pos-Vector2(entry[0],entry[1])).rotated(entry[2])
		var station: bool = entry == places.station
		if absf(delta.x)<(10 if station else 6.3) and delta.y > (-8.0 if station else -5.5) and delta.y < (17 if station else 9.5):
			return false
	return true

func build_map_boundaries() -> void:
	var bounds=preload("res://map_bounds.gd")
	var body:=StaticBody3D.new()
	body.name="MapBoundaries"
	add_child(body)
	for x in [bounds.MIN_X-2.0,bounds.MAX_X+2.0]:
		var shape:=BoxShape3D.new()
		shape.size=Vector3(4,1200,bounds.MAX_Z-bounds.MIN_Z+8)
		var collider:=CollisionShape3D.new()
		collider.shape=shape
		collider.position=Vector3(x,590,(bounds.MIN_Z+bounds.MAX_Z)*0.5)
		body.add_child(collider)
	for z in [bounds.MIN_Z-2.0,bounds.MAX_Z+2.0]:
		var shape:=BoxShape3D.new()
		shape.size=Vector3(bounds.MAX_X-bounds.MIN_X+8,1200,4)
		var collider:=CollisionShape3D.new()
		collider.shape=shape
		collider.position=Vector3((bounds.MIN_X+bounds.MAX_X)*0.5,590,z)
		body.add_child(collider)

func build_ground() -> void:
	var limit := 6250.0
	var min_x := MetroEntry.CENTER.x - MetroEntry.HALF.x
	var max_x := MetroEntry.CENTER.x + MetroEntry.HALF.x
	var min_z := MetroEntry.CENTER.z - MetroEntry.HALF.y
	var max_z := MetroEntry.CENTER.z + MetroEntry.HALF.y
	var paint := surface_material(Color("#65794f"),false,-1)
	paint.set_shader_parameter("blades",preload("res://city_grass.res"))
	var site: Array = places.station
	var origin := Vector2(site[0], site[1])
	var heading := float(site[2])
	var shaft: Rect2 = PoliceStation.STAIR_OPENING
	var opening := station_ground_ring(shaft, origin, heading)
	var patch := Rect2(opening[0], Vector2.ZERO)
	for point in opening:
		patch = patch.expand(point)
	patch = patch.grow(1.0)
	for section: Rect2 in [
		Rect2(-limit,-limit,min_x+limit,2*limit),
		Rect2(max_x,-limit,limit-max_x,2*limit),
		Rect2(min_x,-limit,max_x-min_x,min_z+limit),
		Rect2(min_x,max_z,max_x-min_x,limit-max_z)
	]:
		var cut := section.intersection(patch)
		if not cut.has_area():
			build_ground_section(section, paint)
			continue
		build_ground_section(Rect2(section.position.x,section.position.y,cut.position.x-section.position.x,section.size.y),paint,true)
		build_ground_section(Rect2(cut.end.x,section.position.y,section.end.x-cut.end.x,section.size.y),paint,true)
		build_ground_section(Rect2(cut.position.x,section.position.y,cut.size.x,cut.position.y-section.position.y),paint,true)
		build_ground_section(Rect2(cut.position.x,cut.end.y,cut.size.x,section.end.y-cut.end.y),paint,true)
		# Four convex strips surround the rotated opening and meet at its edges.
		var surface := begin_surface()
		var cut_ring := station_ground_ring(cut, Vector2.ZERO, 0.0)
		for strip_area: Rect2 in [
			Rect2(-80,-80,80+shaft.position.x,160),
			Rect2(shaft.end.x,-80,80-shaft.end.x,160),
			Rect2(shaft.position.x,-80,shaft.size.x,80+shaft.position.y),
			Rect2(shaft.position.x,shaft.end.y,shaft.size.x,80-shaft.end.y)
		]:
			for ring in Geometry2D.intersect_polygons(cut_ring,station_ground_ring(strip_area,origin,heading)):
				polygon(surface,ring,0.0)
		var ground := attach_surface(surface,paint,true,false)
		if is_instance_valid(ground):
			for child in ground.get_children():
				if child is StaticBody3D:ground_colliders.append(child)

func station_ground_ring(area: Rect2, origin: Vector2, heading: float) -> PackedVector2Array:
	var ring := PackedVector2Array()
	for corner: Vector2 in [area.position,Vector2(area.end.x,area.position.y),area.end,Vector2(area.position.x,area.end.y)]:
		ring.append(origin+corner.rotated(-heading))
	return ring

func build_ground_section(area: Rect2, paint: Material, surface_only := false) -> void:
	if not area.has_area():return
	var center := area.get_center()
	if not surface_only:
		build_ground_box(Vector3(center.x,-1,center.y),Vector3(area.size.x,2,area.size.y),paint)
		return
	# A solid box would leave vertical faces across the underground passage.
	var plane := PlaneMesh.new()
	plane.size = area.size
	var instance := MeshInstance3D.new()
	instance.mesh = plane
	instance.material_override = paint
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	instance.position = Vector3(center.x,0,center.y)
	instance.create_trimesh_collision()
	for child in instance.get_children():
		if child is StaticBody3D:ground_colliders.append(child)
	plane.subdivide_width = ceili(area.size.x/GROUND_MESH_CELL_SIZE)-1
	plane.subdivide_depth = ceili(area.size.y/GROUND_MESH_CELL_SIZE)-1

func build_environment() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	var sky := Sky.new()
	var atmosphere := ShaderMaterial.new()
	atmosphere.shader = preload("res://district_sky.gdshader")
	atmosphere.set_shader_parameter("atlas",preload("res://city_noise.res"))
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.sky_material = atmosphere
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#bcd2ef")
	environment.ambient_light_energy = 0.59
	environment.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	environment.fog_enabled = true
	environment.fog_sky_affect=0.16
	environment.fog_light_color = Color("#afc1c8")
	environment.fog_density = 0.00064
	world.environment = environment
	game_environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-36, -36, 0)
	sun.light_color = Color("#fff0d9")
	sun.light_energy = 0.82
	sun.shadow_enabled = true
	# Use one shadow map so no cascade boundary can cut across nearby surfaces.
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_fade_start = 0.68
	sun.directional_shadow_max_distance = GraphicsSettings.MENU_SHADOW_DISTANCE
	add_child(sun)
	daylight = sun

func material(color: Color) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	result.roughness = 0.91
	return result

func surface_material(color: Color, water := false, pattern := 0, level := 0.0) -> ShaderMaterial:
	var result := ShaderMaterial.new()
	result.shader = Ground
	result.set_shader_parameter("atlas",preload("res://city_noise.res"))
	result.set_shader_parameter("base_color", color)
	result.set_shader_parameter("water", water)
	result.set_shader_parameter("pattern", pattern)
	result.set_shader_parameter("depth_layer", level / GroundLevels.STEP)
	return result

func build_ground_box(at: Vector3, size: Vector3, paint: Material) -> void:
	var box := BoxMesh.new()
	box.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = box
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.material_override = paint
	add_child(instance)
	instance.position = at
	instance.create_trimesh_collision()
	for child in instance.get_children():
		if child is StaticBody3D:ground_colliders.append(child)
	# Large ground triangles can compete with the thin pavement layers at oblique camera angles.
	# Create the simple collider first, then subdivide the visible ground.
	box.subdivide_width = ceili(size.x / GROUND_MESH_CELL_SIZE) - 1
	box.subdivide_depth = ceili(size.z / GROUND_MESH_CELL_SIZE) - 1

func begin_surface() -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	return surface

func attach_surface(surface: SurfaceTool, paint: Material, solid := false, shadows := true) -> MeshInstance3D:
	surface.index()
	var mesh := surface.commit()
	if mesh == null or mesh.get_surface_count() == 0:
		return null
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = paint
	if not shadows:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	if solid:
		instance.create_trimesh_collision()
	return instance

func vertex(surface: SurfaceTool, point: Vector3, normal: Vector3, uv := Vector2.ZERO) -> void:
	surface.set_normal(normal)
	surface.set_uv(uv)
	surface.add_vertex(point)

func world_point(point: Vector2, height: float) -> Vector3:
	return Vector3(point.x, height, point.y)

func unpack(raw: Array) -> PackedVector2Array:
	var result := PackedVector2Array()
	for point in raw:
		result.append(Vector2(point[0], point[1]) * MAP_SPACING)
	return result

func polygon(surface: SurfaceTool, ring: PackedVector2Array, height: float) -> bool:
	var indices := Geometry2D.triangulate_polygon(ring)
	for index in indices:
		vertex(surface, world_point(ring[index], height), Vector3.UP)
	return not indices.is_empty()

# A single city-wide mesh sent every path and road junction to the GPU
# even in narrow views. Partition the two dense layers, keeping complete
# segments and the original height sampling so tile edges have no seams.
const ROAD_SECTOR_SIZE := 360.0

func strip(surface: SurfaceTool, line: PackedVector2Array, width: float, height: float,
		levels: GroundLevels, sectors: Dictionary = {}) -> void:
	var tiled := surface == null
	if line.size() < 2:
		return
	var radius := width * 0.5
	var previous := Vector2.ZERO
	for index in range(line.size() - 1):
		var a := line[index]
		var b := line[index + 1]
		var direction := (b - a).normalized()
		if direction == Vector2.ZERO:
			continue
		if tiled:
			var key := Vector2i(((a+b) * (0.5 / ROAD_SECTOR_SIZE)).floor())
			if not sectors.has(key):
				sectors[key] = begin_surface()
			surface = sectors[key]
		var flank := direction.orthogonal() * radius
		var ring := PackedVector2Array([a + flank, a - flank, b - flank, b + flank])
		if height == GroundLevels.MAIN_ROAD or height == GroundLevels.LOCAL_ROAD:
			for corner in [0,2,1,0,3,2]:
				vertex(surface,world_point(ring[corner],height),Vector3.UP,Vector2(1.0 if corner in [1,2] else 0.0,width))
		else:
			polygon(surface, ring, height)
		if levels != null:
			levels.add(ring, height)
		if previous == Vector2.ZERO or previous.dot(direction) < 0.9995:
			pavement_join(surface, a, radius, height, levels)
		previous = direction
	if previous != Vector2.ZERO:
		pavement_join(surface, line[-1], radius, height, levels)

func pavement_join(surface: SurfaceTool, center: Vector2, radius: float, height: float, levels: GroundLevels) -> void:
	var ring := PackedVector2Array()
	for index in 12:
		ring.append(center + Vector2.RIGHT.rotated(TAU * index / 12.0) * radius)
	polygon(surface, ring, height)
	if levels != null:
		levels.add(ring, height)

func build_map(data: Dictionary) -> void:
	var colliders := DetailColliders.new()
	add_child(colliders)
	var street_details := StreetDetails.new()
	add_child(street_details)
	street_details.breakables = breakables
	var sectors: Dictionary = {}
	for entry in data.buildings:
		var point := Vector2(entry[2][0][0], entry[2][0][1]) * MAP_SPACING
		var key := render_sector(point)
		if not sectors.has(key):
			sectors[key] = []
		sectors[key].append(entry)
	for buildings in sectors.values():
		build_building_sector(buildings, street_details, colliders)
	ground_levels = GroundLevels.new()
	var water := begin_surface()
	for region in data.water:
		polygon(water, unpack(region), GroundLevels.WATER)
	attach_surface(water, surface_material(Color("#426674"), true, 0, GroundLevels.WATER), false, false)
	var parking_pavement := begin_surface()
	for raw in places.paving:
		var ring := PackedVector2Array()
		for p in raw:
			ring.append(Vector2(p[0],p[1]))
		polygon(parking_pavement,ring,0.007)
	for site in [places.station]+places.shops:
		var station: bool = site==places.station
		var begin := 15.8 if station else 8.35
		var direction := Vector2(sin(site[2]),cos(site[2]))
		var length: float = site[3]-begin+0.12
		var center := Vector2(site[0],site[1])+direction*(begin+length*0.5)
		paint_rectangle(parking_pavement,center,direction,length,8.4 if station else 2.9,0.007)
	attach_surface(parking_pavement,surface_material(Color("#686a68"),false,1,0.007),false,false)
	var markings := begin_surface()
	for slot in places.parking:
		var center := Vector2(slot[0],slot[1])
		var along := Vector2(sin(slot[2]),cos(slot[2]))
		for side in [-1,1]:
			paint_rectangle(markings,center+along.orthogonal()*1.41*side,along,4.65,0.075,0.017)
	attach_surface(markings,surface_material(Color("#c5c3ad"),false,0,0.017),false,false)
	var road_colors := ["#948d82", "#565757", "#44494e"]
	var road_batches: Array[Dictionary] = [{}, {}, {Vector2i.ZERO: begin_surface()}]
	var sidewalks := begin_surface()
	for entry in data.roads:
		var index := int(entry[1])
		var line := unpack(entry[2])
		var width: float = entry[0] * ROAD_WIDTH
		var batch: SurfaceTool = road_batches[index][Vector2i.ZERO] if index == 2 else null
		strip(batch, line, width, ROAD_HEIGHTS[index], ground_levels, road_batches[index])
		if index == 2:
			strip(sidewalks, line, width + 2.5, GroundLevels.SIDEWALK, ground_levels)
	attach_surface(sidewalks, surface_material(Color("#888680"), false, 2, GroundLevels.SIDEWALK), false, false)
	for index in road_batches.size():
		var paint := surface_material(Color(road_colors[index]), false, 2 if index == 0 else 1, ROAD_HEIGHTS[index])
		for batch: SurfaceTool in road_batches[index].values():
			attach_surface(batch, paint, false, false)
		road_batches[index].clear()
	var tram_beds := begin_surface()
	for entry in data.get("tram", []):
		var line := unpack(entry)
		strip(tram_beds, line, 2.15, GroundLevels.TRAM_BED, ground_levels)
	attach_surface(tram_beds, surface_material(Color("#776e62"), false, 0, GroundLevels.TRAM_BED), false, false)
	var rails := TramRails.new()
	add_child(rails)
	rails.build(data.get("tram", []), MAP_SPACING)
	build_road_paint(data, ground_levels)
	var market := Market.new()
	market.name="Market"
	add_child(market)
	var paving := begin_surface()
	var market_ring := unpack(data.get("market_area", []))
	if market_ring.size() >= 3 and polygon(paving, market_ring, GroundLevels.MARKET):
		attach_surface(paving, surface_material(Color("#9b8a7b"), false, 3, GroundLevels.MARKET), false, false)
		ground_levels.add(market_ring, GroundLevels.MARKET)
	market.build(data, MAP_SPACING, street_details, colliders, ground_levels)
	var lights := TrafficLights.new()
	add_child(lights)
	lights.build(data.get("signals", []), MAP_SPACING, ROAD_WIDTH, street_details, colliders, ground_levels)
	crowd = PedestrianTraffic.new()
	add_child(crowd)
	crowd.build(data.get("pedestrians", {}), MAP_SPACING, lights, street_details, colliders)
	vehicles.lights = lights
	vehicles.breakables = breakables
	add_child(vehicles)
	vehicles.build(data.roads, data.get("signals", []), data.get("road_signs", []), MAP_SPACING, ROAD_WIDTH)
	MetroEntry.build(street_details, colliders)
	var urban := UrbanDetails.new()
	add_child(urban)
	urban.build(data, MAP_SPACING, ROAD_WIDTH, street_details, colliders, ground_levels)
	street_details.build(data, MAP_SPACING, colliders, ground_levels)
	build_trees(data.trees, colliders)
	build_trees(data.get("courtyard_trees", []), colliders, true)
	build_shrubs(data.get("shrubs", []), colliders)
	for entry in data.signs:
		var sign := Label3D.new()
		sign.text = entry[0]
		sign.font_size = 52
		sign.pixel_size = 0.020
		sign.outline_size = 13
		sign.modulate = Color("#ecf8ff")
		sign.outline_modulate = Color("#223746")
		sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sign.visibility_range_end = 135.0
		add_child(sign)
		sign.position = Vector3(entry[1][0] * MAP_SPACING, 3.4, entry[1][1] * MAP_SPACING)

func render_sector(point: Vector2) -> Vector2i:
	return Vector2i(floori(point.x / RENDER_SECTOR), floori(point.y / RENDER_SECTOR))

func build_building_sector(buildings: Array, street_details: StreetDetails, colliders: DetailColliders) -> void:
	var roofs := begin_surface()
	var wall := begin_surface()
	for entry in buildings:
		var height: float = entry[0]
		var ring := unpack(entry[2])
		if not polygon(roofs, ring, height):
			continue
		if Geometry2D.is_polygon_clockwise(ring):
			ring.reverse()
		var mapped: Array = entry[5] if entry.size() > 5 else []
		var address: String = entry[6] if entry.size() > 6 else ""
		BuildingDetails.build(ring, height, int(entry[1]), SPAWN, street_details, colliders, mapped, address, MAP_SPACING)
		wall.set_uv2(Vector2(float(entry[1]),0))
		var usage: String = entry[3] if entry.size() > 3 else ""
		var seed: int = entry[4] if entry.size() > 4 else int(entry[1])
		var style := seed % 3
		if usage in ["retail", "commercial", "supermarket", "kiosk", "school", "public"]:
			style = 3
		elif height <= 4.5 and usage != "apartments":
			style = 4
		wall.set_color(Color(style / 4.0, float(seed) / 996.0, 0.0))
		for index in ring.size():
			var a := ring[index]
			var b := ring[(index + 1) % ring.size()]
			var length := a.distance_to(b)
			var normal := world_point((b - a).orthogonal().normalized(), 0)
			vertex(wall, world_point(a, 0), normal, Vector2(0, 0))
			vertex(wall, world_point(b, height), normal, Vector2(length, height))
			vertex(wall, world_point(a, height), normal, Vector2(0, height))
			vertex(wall, world_point(a, 0), normal, Vector2(0, 0))
			vertex(wall, world_point(b, 0), normal, Vector2(length, 0))
			vertex(wall, world_point(b, height), normal, Vector2(length, height))
	attach_surface(roofs, surface_material(Color("#696765")), true)
	var facade := ShaderMaterial.new()
	facade.shader = FACADE
	facade.set_shader_parameter("atlas",preload("res://city_noise.res"))
	attach_surface(wall, facade, true)

func paint_rectangle(surface: SurfaceTool, center: Vector2, along: Vector2, length: float,
		width: float, height: float) -> void:
	var end := along * length * 0.5
	var side := along.orthogonal() * width * 0.5
	var a := center - end - side
	var b := center - end + side
	var c := center + end + side
	var d := center + end - side
	for point in [a, b, c, a, c, d]:
		vertex(surface, world_point(point, height), Vector3.UP)

func build_road_paint(data: Dictionary, levels: GroundLevels) -> void:
	var crossing_marks := begin_surface()
	for item in data.crossings:
		var center := Vector2(item[1][0], item[1][1]) * MAP_SPACING
		var along := Vector2(sin(item[2]), cos(item[2]))
		var count := maxi(3, floori(item[0] * ROAD_WIDTH / 0.68))
		var road_top: float = ROAD_HEIGHTS[int(item[3])]
		for index in count:
			var stripe := center + along.orthogonal() * ((index - (count - 1) * 0.5) * 0.68)
			paint_rectangle(crossing_marks, stripe, along, 2.75, 0.43, GroundLevels.PAINT)
	attach_surface(crossing_marks, surface_material(Color("#d9d9cf"), false, 0, GroundLevels.PAINT), false, false)
	var lane_marks := begin_surface()
	for entry in data.roads:
		if int(entry[1]) != 2 or entry.size() < 5 or int(entry[3]) < 2:
			continue
		var line := unpack(entry[2])
		var lanes := int(entry[3])
		var width: float = entry[0] * ROAD_WIDTH
		var traveled := 0.0
		var next_dash := 5.0
		for index in range(line.size() - 1):
			var a := line[index]
			var delta := line[index + 1] - a
			var length := delta.length()
			if length < 0.01:
				continue
			var along := delta / length
			while next_dash + 1.0 < traveled + length:
				if next_dash - traveled > 1.0:
					for lane in range(1, lanes):
						var center := a + along * (next_dash - traveled) + along.orthogonal() * (width * (float(lane) / lanes - 0.5))
						var top := levels.sample(world_point(center, 0))
						if is_equal_approx(top, GroundLevels.MAIN_ROAD):
							paint_rectangle(lane_marks, center, along, 1.9 if entry[4] else 2.8, 0.105, GroundLevels.PAINT)
				next_dash += 7.0
			traveled += length
			next_dash = maxf(next_dash, traveled + 1.05)
	attach_surface(lane_marks, surface_material(Color("#c7c8bd"), false, 0, GroundLevels.PAINT), false, false)

func build_trees(trees: Array, colliders: DetailColliders, courtyard := false) -> void:
	if trees.is_empty():
		return
	var pieces := PackedInt32Array()
	for tree in trees:
		var height: float = 3.1 * tree[2]
		var origin := Vector3(tree[0] * MAP_SPACING, 0, tree[1] * MAP_SPACING)
		var handle := colliders.add_trunk(origin + Vector3.UP * height * 0.5, 0.22 * tree[2], height)
		pieces.append(breakables.register("tree", handle, Transform3D(Basis.IDENTITY, origin)))
	var crown := crown_mesh(2.42 if courtyard else 2.67,3.55 if courtyard else 2.94,true)
	var trunk := CylinderMesh.new()
	trunk.radial_segments = 6
	trunk.rings=0
	trunk.cap_bottom=false
	trunk.top_radius = 0.114
	trunk.bottom_radius = 0.24
	trunk.height = 3.1
	tree_instances(trees, trunk, Color("#6f5542"), 1.55, Vector2.ZERO, 1.0, pieces)
	tree_instances(trees,crown,Color("#4f703e") if courtyard else Color("#51723b"),4.19,Vector2.ZERO,1.0,pieces)

# Each cluster is made of crossed branches with a shared cutout and rounded normals.
func crown_mesh(width: float, height: float, full: bool) -> ArrayMesh:
	var surface := begin_surface()
	var count := 7 if full else 3
	for i in count:
		var angle := i*2.39996
		var axis := Vector3(cos(angle),0,sin(angle))
		var layer := i >= 3
		var center := axis*width*0.36+Vector3.UP*height*(-0.19+0.12*sin(i*1.73)) if layer else Vector3.ZERO
		var dx := axis*width*(0.62 if layer else 1.0)
		var dy := Vector3.UP*height*(0.72 if layer else 1.0)
		if layer: dy+=axis.cross(Vector3.UP)*width*0.33
		elif i==2:dy+=axis.cross(Vector3.UP)*width*0.54
		var face:=dx.cross(dy).normalized()
		for uv in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]:
			vertex(surface,center+dx*(2.0*uv.x-1.0)+dy*(1.0-2.0*uv.y),face,uv)
	surface.index()
	var out := surface.commit()
	out.set_meta("canopy_width",width)
	out.set_meta("canopy_height",height)
	return out

func build_shrubs(shrubs: Array, colliders: DetailColliders) -> void:
	if shrubs.is_empty(): return
	tree_instances(shrubs,crown_mesh(0.94,0.68,true),Color("#647c3d"),0.48)
	for shrub in shrubs:
		var height: float = shrub[2] * 0.72
		var center := Vector3(shrub[0] * MAP_SPACING, height * 0.5, shrub[1] * MAP_SPACING)
		colliders.add_trunk(center, shrub[2] * 0.43, height, DetailColliders.WALK_ONLY_LAYER)

func tree_instances(trees: Array, mesh: Mesh, color: Color, center: float, offset := Vector2.ZERO, size := 1.0,
		pieces := PackedInt32Array()) -> void:
	var paint: Material
	var distant: ArrayMesh
	if mesh.has_meta("canopy_width"):
		distant = crown_mesh(mesh.get_meta("canopy_width"),mesh.get_meta("canopy_height"),false)
		var leaves := ShaderMaterial.new()
		leaves.shader = Foliage
		leaves.set_shader_parameter("canopy",preload("res://city_canopy.res"))
		leaves.set_shader_parameter("leaf_color", color)
		paint = leaves
	else:
		var bark:=ShaderMaterial.new()
		bark.shader=preload("res://bark.gdshader")
		bark.set_shader_parameter("atlas",preload("res://city_noise.res"))
		paint=bark
	var sectors: Dictionary = {}
	for tree_index in trees.size():
		var tree: Array = trees[tree_index]
		var point := Vector2(tree[0], tree[1]) * MAP_SPACING
		var scale_factor: float = tree[2]
		var turn := fposmod(tree[0] * 0.2 + tree[1] * 0.77, TAU)
		var shift := offset.rotated(turn) * scale_factor
		var transform := Transform3D(Basis(Vector3.UP,turn).scaled(Vector3.ONE * scale_factor * size),
			Vector3(point.x + shift.x, center * scale_factor, point.y + shift.y))
		var key := render_sector(point)
		if not sectors.has(key):
			sectors[key] = []
		sectors[key].append([transform, pieces[tree_index]] if not pieces.is_empty() else [transform, -1])
	for key: Vector2i in sectors:
		var transforms: Array = sectors[key]
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = mesh
		batch.instance_count = transforms.size()
		for index in transforms.size():
			var entry: Array = transforms[index]
			batch.set_instance_transform(index, entry[0])
			if entry[1] >= 0:
				breakables.paint(entry[1], batch, index, entry[0], paint)
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = batch
		instance.material_override = paint
		if distant:
			if not foliage_sectors.has(key):
				foliage_sectors[key] = []
			foliage_sectors[key].append([batch, mesh, distant])
			batch.mesh = distant
			if pieces.is_empty():
				instance.visibility_range_end = 204.0
				instance.visibility_range_end_margin = 16.0
		add_child(instance)

func update_foliage_detail(view: Vector3) -> void:
	if view.distance_squared_to(foliage_view) < 14.0*14.0:
		return
	foliage_view = view
	for key: Vector2i in foliage_sectors:
		var center := Vector3((key.x+0.5)*RENDER_SECTOR,3.0,(key.y+0.5)*RENDER_SECTOR)
		var dist := center.distance_squared_to(view)
		if dist > 145.0*145.0 and dist < 170.0*170.0:
			continue
		var choice := 1 if dist <= 145.0*145.0 else 2
		for entry in foliage_sectors[key]:
			var batch: MultiMesh = entry[0]
			if batch.mesh != entry[choice]:
				batch.mesh = entry[choice]

func toggle_hud() -> void:
	ui_hidden = not ui_hidden
	police.display_layer.visible = not ui_hidden
	action_overlay.visible = not ui_hidden
	if ui_hidden:
		radar.hide()
		prompt_box.hide()
	else:
		hint_wait = 0.0

func build_interface() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Control.new()
	layer.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	action_overlay = ActionOverlay.new()
	hud.add_child(action_overlay)
	action_overlay.consumable_selected.connect(close_weapon_wheel)
	action_overlay.incoming.player=player
	player.shot_hit.connect(action_overlay.show_incoming)
	action_overlay.hit_markers_enabled=graphics.hit_markers
	player.hit_confirmed.connect(action_overlay.show_confirmed_hit)
	police.gameplay_notice.connect(action_overlay.show_notice)
	build_interaction_prompt()
	menu = MainMenu.new()
	layer.add_child(menu)
	start_button = menu.add_navigation("В район",enter_district,true)
	news_button = menu.add_navigation("Новости",show_news)
	menu.news.closed.connect(close_news)
	settings_button = menu.add_navigation("Настройки",show_settings)
	settings_button.toggle_mode = true
	menu.add_navigation("Выйти",get_tree().quit)
	build_settings(menu.settings_host)

func build_interaction_prompt() -> void:
	prompt_box = PanelContainer.new()
	prompt_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_box.add_theme_stylebox_override("panel",CityUI.surface(CityUI.PANEL,CityUI.LINE,8))
	hud.add_child(prompt_box)
	prompt_box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	prompt_box.offset_left = 24
	prompt_box.offset_top = -273
	var content := HBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation",10)
	prompt_box.add_child(content)
	prompt_key = Label.new()
	prompt_key.add_theme_stylebox_override("normal",CityUI.surface(CityUI.ACCENT,Color.TRANSPARENT,8))
	CityUI.soft_text(prompt_key,15,CityUI.INK)
	content.add_child(prompt_key)
	mode_label = Label.new()
	CityUI.soft_text(mode_label,16)
	content.add_child(mode_label)
	prompt_box.hide()

func paint_interaction_prompt(hint: String) -> void:
	var key_text := ""
	if hint.begins_with("{interact}   "):
		key_text = Controls.display("interact")
		hint = hint.trim_prefix("{interact}   ")
	elif hint.begins_with("{interact} — "):
		key_text = Controls.display("interact")
		hint = hint.trim_prefix("{interact} — ")
	hint = hint.replace("{camera}",Controls.display("camera")).replace("{doors}",Controls.display("tram_doors")).replace("{interact}",Controls.display("interact"))
	prompt_box.visible = not ui_hidden and not hint.is_empty()
	if prompt_box.visible and (mode_label.text != hint or prompt_key.text != key_text):
		mode_label.text = hint
		prompt_key.text = key_text
		prompt_key.visible = not key_text.is_empty()
		prompt_box.reset_size()

func route_sound(node: Node) -> void:
	if (node is AudioStreamPlayer or node is AudioStreamPlayer3D) and node.bus == &"Master" and is_ancestor_of(node):
		node.bus = &"Effects"

func build_settings(parent: PanelContainer) -> void:
	settings_panel = parent
	var panel := VBoxContainer.new()
	panel.add_theme_constant_override("separation",16)
	parent.add_child(panel)
	var heading := HBoxContainer.new()
	panel.add_child(heading)
	var title := MainMenu.label("Настройки",36,MainMenu.PAPER)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(title)
	var back := Button.new()
	back.text = "Назад"
	back.custom_minimum_size = Vector2(102,44)
	back.pressed.connect(close_settings)
	heading.add_child(back)
	var tabs := TabContainer.new()
	settings_tabs = tabs
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(tabs)
	var graphics_scroll := ScrollContainer.new()
	graphics_scroll.name = "Графика"
	graphics_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(graphics_scroll)
	var graphics_tab := VBoxContainer.new()
	graphics_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	graphics_tab.add_theme_constant_override("separation",12)
	graphics_scroll.add_child(graphics_tab)

	var distance_card := settings_card(graphics_tab)
	distance_card.add_child(MainMenu.label("Дальность прорисовки",19,MainMenu.PAPER))
	draw_distance = OptionButton.new()
	draw_distance.custom_minimum_size.y = 42
	for index in GraphicsSettings.DISTANCES.size():
		draw_distance.add_item("%s  ·  %d м" % [GraphicsSettings.NAMES[index],int(GraphicsSettings.DISTANCES[index])])
	draw_distance.select(graphics.index)
	draw_distance.item_selected.connect(change_draw_distance)
	distance_card.add_child(draw_distance)
	var antialias_card := settings_card(graphics_tab)
	antialias_card.add_child(MainMenu.label("Сглаживание",19,MainMenu.PAPER))
	antialias = OptionButton.new()
	antialias.custom_minimum_size.y = 42
	for aa_name in GraphicsSettings.ANTIALIAS_NAMES:
		antialias.add_item(aa_name)
	antialias.select(graphics.antialias_index)
	antialias.item_selected.connect(change_antialiasing)
	antialias_card.add_child(antialias)
	var performance_card := settings_card(graphics_tab)
	performance_card.add_child(MainMenu.label("Разрешение 3D",19,MainMenu.PAPER))
	var render_scale := OptionButton.new()
	render_scale.custom_minimum_size.y = 42
	for factor: float in GraphicsSettings.RENDER_SCALES:
		render_scale.add_item("%d %%" % roundi(factor*100))
	render_scale.select(graphics.scale_index)
	render_scale.item_selected.connect(func(choice: int):
		graphics.scale_index = choice
		graphics.apply_antialiasing(get_viewport())
		save_performance_settings())
	performance_card.add_child(render_scale)
	var shadows := CheckButton.new()
	shadows.text = "Тени от солнца"
	shadows.custom_minimum_size.y = 42
	shadows.button_pressed = graphics.shadows
	shadows.toggled.connect(func(enabled: bool):
		graphics.shadows = enabled
		save_performance_settings())
	performance_card.add_child(shadows)
	var density_card := settings_card(graphics_tab)
	density_card.add_child(MainMenu.label("Плотность машин и пешеходов",19,MainMenu.PAPER))
	var density := OptionButton.new()
	density.custom_minimum_size.y = 42
	for option in GraphicsSettings.TRAFFIC_NAMES:
		density.add_item(option)
	density.select(graphics.traffic_density)
	density.item_selected.connect(func(choice: int):
		graphics.traffic_density = choice
		save_performance_settings())
	density_card.add_child(density)
	var hit_markers := CheckButton.new()
	hit_markers.text = "Индикатор попадания"
	hit_markers.button_pressed = graphics.hit_markers
	hit_markers.custom_minimum_size.y = 48
	hit_markers.toggled.connect(func(enabled: bool):
		graphics.hit_markers = enabled
		action_overlay.hit_markers_enabled = enabled
		graphics.save_preferences())
	graphics_tab.add_child(hit_markers)
	settings_status = MainMenu.label("Изменения применяются сразу.",16,MainMenu.MUTED)
	settings_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	graphics_tab.add_child(settings_status)

	var audio_tab := VBoxContainer.new()
	audio_tab.name = "Звук"
	audio_tab.add_theme_constant_override("separation",12)
	tabs.add_child(audio_tab)
	for index in GraphicsSettings.SOUND_BUSES.size():
		var card := settings_card(audio_tab)
		var heading_line := HBoxContainer.new()
		card.add_child(heading_line)
		var caption := MainMenu.label(["Общая громкость", "Звуки игры", "Голоса NPC"][index],19,MainMenu.PAPER)
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		heading_line.add_child(caption)
		var percent := MainMenu.label("%d%%" % roundi(graphics.sound_levels[index]*100),17,MainMenu.ACCENT)
		heading_line.add_child(percent)
		var slider := HSlider.new()
		slider.max_value = 1.0
		slider.step = 0.01
		slider.value = graphics.sound_levels[index]
		slider.custom_minimum_size.y = 25
		slider.value_changed.connect(func(value: float):
			graphics.set_volume(index, value)
			percent.text = "%d%%" % roundi(value*100)
			graphics.save_preferences())
		card.add_child(slider)

	var controls_tab := VBoxContainer.new()
	controls_tab.name = "Управление"
	controls_tab.add_theme_constant_override("separation",10)
	tabs.add_child(controls_tab)
	var sensitivity_card := settings_card(controls_tab)
	var sensitivity_line := HBoxContainer.new()
	sensitivity_card.add_child(sensitivity_line)
	var sensitivity_label := MainMenu.label("Чувствительность мыши",19,MainMenu.PAPER)
	sensitivity_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sensitivity_line.add_child(sensitivity_label)
	var sensitivity_value := MainMenu.label("%.1f" % (graphics.mouse_sensitivity*1000),17,MainMenu.ACCENT)
	sensitivity_line.add_child(sensitivity_value)
	var sensitivity := HSlider.new()
	sensitivity.min_value = 0.0005
	sensitivity.max_value = 0.008
	sensitivity.step = 0.0001
	sensitivity.value = graphics.mouse_sensitivity
	sensitivity.custom_minimum_size.y = 24
	sensitivity.value_changed.connect(func(value: float):
		sensitivity_value.text = "%.1f" % (value*1000)
		graphics.mouse_sensitivity = value
		player.mouse_sensitivity = value
		graphics.save_preferences())
	sensitivity_card.add_child(sensitivity)
	binding_status = MainMenu.label("Выберите кнопку напротив действия, чтобы её сменить.",16,MainMenu.MUTED)
	binding_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	controls_tab.add_child(binding_status)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	controls_tab.add_child(scroll)
	var controls := VBoxContainer.new()
	controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.add_theme_constant_override("separation",5)
	scroll.add_child(controls)
	for action in Controls.ACTIONS:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation",12)
		controls.add_child(line)
		var caption := MainMenu.label(Controls.ACTIONS[action][0],18,MainMenu.PAPER)
		caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(caption)
		var key := Button.new()
		key.custom_minimum_size = Vector2(112,38)
		key.pressed.connect(begin_rebind.bind(action))
		line.add_child(key)
		binding_buttons[action] = key
	refresh_bindings()

func settings_card(parent: Control) -> VBoxContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel",MainMenu.surface(Color("#16232e"),CityUI.LINE,13,3))
	parent.add_child(card)
	var contents := VBoxContainer.new()
	contents.add_theme_constant_override("separation",7)
	card.add_child(contents)
	return contents

func show_news() -> void:
	if menu.news.visible:
		close_news()
		return
	if settings_panel.visible: close_settings()
	menu.gallery.hide()
	menu.news.open()

func close_news() -> void:
	menu.set_settings_visible(false)
	news_button.grab_focus()

func show_settings() -> void:
	menu.set_settings_visible(true)
	settings_button.set_pressed_no_signal(true)
	if settings_tabs.current_tab==0:draw_distance.grab_focus()

func close_settings() -> void:
	binding_wait = ""
	refresh_bindings()
	menu.set_settings_visible(false)
	settings_button.set_pressed_no_signal(false)
	settings_button.grab_focus()

func begin_rebind(action:String) -> void:
	binding_wait=action
	refresh_bindings()
	binding_buttons[action].text="Нажмите…"
	binding_status.text="Нажмите клавишу или кнопку мыши. Esc — отмена."

func refresh_bindings() -> void:
	for action in binding_buttons:
		binding_buttons[action].text=Controls.display(action)

func apply_draw_distance() -> void:
	var camera: Camera3D = player.camera_arm.get_child(0)
	graphics.apply(camera, game_environment, daylight)
	# Both portal interiors are enclosed and lie outside the street map.
	if is_instance_valid(services.current_room):
		camera.far = 72.0 if services.current_room.shopping_center else 28.0

func save_performance_settings() -> void:
	var result := graphics.save_preferences()
	settings_status.text = "Настройки сохранены." if result == OK else "Изменения действуют до выхода из игры."

func change_draw_distance(index: int) -> void:
	graphics.index = index
	apply_draw_distance()
	var result := graphics.save_preferences()
	settings_status.text = "Настройка сохранена." if result == OK else "Настройка действует до выхода. Сохранить её не удалось."

func change_antialiasing(choice: int) -> void:
	graphics.antialias_index = clampi(choice,0,GraphicsSettings.ANTIALIAS_NAMES.size()-1)
	graphics.apply_antialiasing(get_viewport())
	var result := graphics.save_preferences()
	settings_status.text = "Сглаживание применено и сохранено." if result == OK else "Сглаживание применено, но сохранить настройку не удалось."

func enter_district() -> void:
	explored = true
	menu.hide()
	refresh_time_scale()
	get_viewport().disable_3d = false
	hud.show()
	player.active = true
	var camera: Camera3D = player.camera_arm.get_child(0)
	camera.make_current()
	apply_draw_distance()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func show_menu() -> void:
	if full_map.visible:
		close_map()
	close_weapon_wheel()
	player.active = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_viewport().disable_3d = true
	menu.set_settings_visible(false)
	settings_button.set_pressed_no_signal(false)
	menu.show()
	refresh_time_scale()
	hud.hide()
	start_button.text = "Продолжить" if explored else "В район"
	start_button.grab_focus()
func open_weapon_wheel() -> void:
	if not player.active or player.custody_lock or player.training_locked or player.weapon_selecting or player.consumable_age>=0.0 or (is_instance_valid(player.riding_tram) and not player.can_use_tram_weapon()) or (player.car_phase >= Explorer.CarPhase.APPROACHING and player.car_phase != Explorer.CarPhase.DRIVER) or is_instance_valid(player.ragdoll) or player.recovery_age >= 0.0:
		return
	player.weapon_selecting = true
	refresh_time_scale()
	police.loot_refresh = 0.0
	police.update_loot_display(0.0)
	action_overlay.update_inventory(player)
	action_overlay.select_weapon(player.weapon if player.car_phase!=Explorer.CarPhase.DRIVER or player.weapon in [Explorer.Weapon.FISTS,Explorer.Weapon.PISTOL] else Explorer.Weapon.FISTS)
	action_overlay.show_wheel()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func close_weapon_wheel() -> void:
	if not is_instance_valid(player) or not player.weapon_selecting:
		return
	player.weapon_selecting = false
	police.update_loot_display(0.0)
	if player.weapon != action_overlay.selected_weapon:
		player.equip(action_overlay.selected_weapon)
	refresh_time_scale()
	action_overlay.weapon_wheel.hide()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if player.active else Input.MOUSE_MODE_VISIBLE

func refresh_time_scale() -> void:
	var in_menu := is_instance_valid(menu) and menu.visible
	var time_factor := Explorer.CHAMPAGNE_SCALE if is_instance_valid(player) and player.drink_active("champagne") and not in_menu else 1.0
	if is_instance_valid(player) and player.weapon_selecting:
		time_factor *= 0.20
	if is_instance_valid(police) and police.incident_slow:
		time_factor *= 0.25
	Engine.time_scale = time_factor

func _exit_tree() -> void:
	Engine.time_scale = 1.0

func close_map() -> void:
	full_map.hide()
	player.active = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _input(event: InputEvent) -> void:
	if is_instance_valid(cheat_console) and cheat_console.is_open():
		if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_F1,KEY_ESCAPE]:
			cheat_console.close()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_F1:
		if player.active and not player.custody_lock and not player.training_locked and not player.weapon_selecting and not full_map.visible and not menu.visible and (not is_instance_valid(services.shop_menu) or not services.shop_menu.visible):
			cheat_console.open()
			get_viewport().set_input_as_handled()
		return
	if is_instance_valid(player) and player.training_locked:return
	if not binding_wait.is_empty():
		if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
			binding_wait=""
			binding_status.text="Назначение отменено."
			refresh_bindings()
			get_viewport().set_input_as_handled()
			return
		if (event is InputEventKey and event.pressed and not event.echo) or (event is InputEventMouseButton and event.pressed):
			var result:=Controls.rebind(binding_wait,event)
			if result==OK:
				binding_wait=""
				binding_status.text="Управление сохранено."
				refresh_bindings()
			else:
				binding_status.text="Не удалось назначить или сохранить клавишу."
			get_viewport().set_input_as_handled()
		return
	if is_instance_valid(services.bank) and services.bank.panel.visible:
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			services.bank.panel.close_menu()
			get_viewport().set_input_as_handled()
		return
	if is_instance_valid(services.shop_menu) and services.shop_menu.visible:
		if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
			services.shop_menu.close_menu()
			get_viewport().set_input_as_handled()
		return
	if full_map.visible:
		if (event.is_action_pressed("map") or (event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE)):
			close_map()
			get_viewport().set_input_as_handled()
		return
	if is_instance_valid(player) and player.custody_lock:
		return
	if event.is_action_pressed("map") and player.active and not player.weapon_selecting:
		full_map.open_map(self)
		player.active = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_viewport().set_input_as_handled()
		return
	if event.is_action("wheel") and player.active:
		# Tab repeats are otherwise interpreted by the GUI as focus navigation,
		# cycling through consumable buttons while the wheel is held open.
		if event is InputEventKey and event.echo:
			get_viewport().set_input_as_handled()
			return
		if event.pressed:
			open_weapon_wheel()
		else:
			close_weapon_wheel()
		get_viewport().set_input_as_handled()
		return
	if event.is_pressed() and player.weapon_selecting:
		if event is InputEventKey and event.physical_keycode==KEY_2 and player.cycle_weapon_variant(action_overlay.selected_weapon):
			action_overlay.update_inventory(player)
			action_overlay.select_weapon(action_overlay.selected_weapon)
			get_viewport().set_input_as_handled()
			return
		for i in 4:
			if event.is_action_pressed("weapon_%d" % (i+1)):
				action_overlay.select_weapon(i)
				get_viewport().set_input_as_handled()
				return
	if event.is_action_pressed("fullscreen"):
		var window := get_window()
		window.mode = Window.MODE_WINDOWED if window.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		if player.weapon_selecting:
			close_weapon_wheel()
		elif menu.visible and menu.news.visible:
			close_news()
		elif settings_panel.visible:
			close_settings()
		elif not menu.visible:
			show_menu()
		elif explored:
			enter_district()
		get_viewport().set_input_as_handled()

var hint_wait := 0.0
var last_hint := ""

func _process(_delta: float) -> void:
	var pistol_visible := player.active and (not is_instance_valid(player.riding_tram) or player.can_use_tram_weapon()) and player.weapon in [Explorer.Weapon.PISTOL,Explorer.Weapon.RIFLE,Explorer.Weapon.RPG,Explorer.Weapon.MACHINE_GUN] and not player.weapon_selecting \
		and not player.flying and (player.car_phase < Explorer.CarPhase.APPROACHING or (player.car_phase == Explorer.CarPhase.DRIVER and player.weapon == Explorer.Weapon.PISTOL and Input.is_action_pressed("secondary"))) and not is_instance_valid(player.ragdoll) and player.recovery_age < 0.0
	action_overlay.reticle.visible = pistol_visible and player.reload_age < 0.0
	action_overlay.reticle.configure(player.is_long_gun())
	action_overlay.update_instruments(player,pistol_visible and not player.custody_lock)
	action_overlay.visible = not ui_hidden or player.weapon_selecting
	radar.visible = not ui_hidden and player.active and not player.weapon_selecting and not full_map.visible
	radar.set_inspecting(radar.visible and not player.custody_lock and not player.training_locked and not menu.visible and Input.is_action_pressed("inspect_map"))
	action_overlay.notices.visible = not services.shop_menu.visible and not services.bank.panel.visible
	if player.active:
		update_foliage_detail(player.global_position)
	if player.flying:
		high_flight = player.position.y >= (12.0 if high_flight else 18.0)
	else:
		high_flight = false
	var enable_shadows := graphics.shadows and not high_flight
	if daylight.shadow_enabled != enable_shadows:
		daylight.shadow_enabled = enable_shadows
	if explored:
		var shadow_distance: float = minf(35.0, GraphicsSettings.SHADOW_DISTANCES[graphics.index]) if player.flying else GraphicsSettings.SHADOW_DISTANCES[graphics.index]
		if not is_equal_approx(daylight.directional_shadow_max_distance, shadow_distance):
			daylight.directional_shadow_max_distance = shadow_distance
	if player.active and not player.weapon_selecting and not player.custody_lock:
		# Only the presentation is sampled. F always queries the live objects.
		hint_wait -= _delta / Engine.time_scale
		if hint_wait > 0.0: return
		hint_wait = 0.05 if prompt_box.visible else 0.085
		var hint := ""
		var air := get_node_or_null("PoliceAir")
		var trams := get_node_or_null("TramSystem")
		var gyms := get_node_or_null("UndergroundGyms")
		if player.training_locked:
			hint=""
		elif is_instance_valid(police.station.vault) and not police.station.vault.prompt().is_empty():
			hint=police.station.vault.prompt()
		elif not services.bank.prompt().is_empty():
			hint = "F   " + services.bank.prompt()
		elif not services.fence_prompt().is_empty():
			hint="F   "+services.fence_prompt()
		elif not services.black_market_prompt().is_empty():
			hint=services.black_market_prompt()
		elif is_instance_valid(get_node_or_null("Businesses")) and is_instance_valid(get_node("Businesses").nearby_seller()):
			hint="F   Поговорить с продавцом"
		elif not services.trunk_prompt().is_empty():
			hint=services.trunk_prompt()
		elif is_instance_valid(services.nearby_dead_person()):
			hint="F   Обыскать"
		elif is_instance_valid(gyms) and not gyms.prompt().is_empty():
			hint=gyms.prompt()
		elif is_instance_valid(trams) and not trams.prompt().is_empty():
			hint = trams.prompt()
		elif is_instance_valid(air) and not air.prompt().is_empty():
			hint = air.prompt()
		elif is_instance_valid(pickups.near_item()):
			hint = "F   Подобрать М4" if pickups.near_item().get_meta("rifle",false) else "F   Подобрать пистолет"
		elif (is_instance_valid(services.active_shop) and services.active_shop.can_loot_register()) or not services.nearby_dead_mall_register().is_empty():
			hint = "F   Забрать деньги из кассы"
		elif not services.portal_action().is_empty():
			hint = services.portal_action()
		elif is_instance_valid(services.nearby_seller()):
			if player.weapon == Explorer.Weapon.FISTS:
				hint = "F   Посмотреть ассортимент"
			elif player.weapon in [Explorer.Weapon.KNIFE,Explorer.Weapon.PISTOL,Explorer.Weapon.RIFLE]:
				hint = "F   Ограбить кассу"
			else:
				hint = "Уберите оружие для покупки"
		elif services.near_wardrobe() and player.car_phase == Explorer.CarPhase.FOOT:
			hint = "F   Сменить куртку"
		elif is_instance_valid(services.active_shop) and services.active_shop.can_interact():
			hint = "F   Потребовать деньги"
		elif player.car_phase == Explorer.CarPhase.ENTERING and is_instance_valid(player.car) and player.car.locked:
			hint = "Вскрытие замка…"
		elif player.car_phase == Explorer.CarPhase.FOOT and is_instance_valid(player.nearby_vehicle):
			hint = "F   Вскрыть замок" if player.nearby_vehicle.locked else "F   Сесть за руль"
		if last_hint == hint and prompt_box.visible == (not ui_hidden and not hint.is_empty()):
			return
		last_hint = hint
		if hint.is_empty():
			prompt_box.hide()
			return
		hint=hint.replace("V —","{camera} —").replace("G —","{doors} —")
		hint=hint.replace("F —","{interact} —").replace("F   ","{interact}   ")
		hint=hint.replace("W/S",Controls.display("move_forward")+"/"+Controls.display("move_back"))
		hint=hint.replace("A/D",Controls.display("move_left")+"/"+Controls.display("move_right"))
		hint=hint.replace("Пробел/Ctrl",Controls.display("jump")+"/"+Controls.display("crouch"))
		paint_interaction_prompt(hint)
	else:
		hint_wait = 0.0
		last_hint = ""
		prompt_box.hide()
