extends Control

const UI = preload("res://city_ui.gd")
const FACE = UI.FONT
const MAP_SIZE := Vector2(227,130)
const MAP_ORIGIN := Vector2(0,27)
const FRAME_SIZE := Vector2(227,202)
const WORLD_WIDTH := 2800.0
const SCALE := 0.86
const texture: Texture2D = preload("res://district_radar.png")
var hint := preload("res://map_hint.gd").new()
var district: Node3D
var market := Vector3.ZERO
var market_entrance := Vector3.ZERO
var streets: Dictionary = {}
var street_name := ""
var street_distance := INF
var timer := 0.0
var last_center := Vector2.INF
var last_heading := Vector3.INF
var last_stats := Vector3i(-1,-1,-1)
var last_marker := Vector2.INF
var last_stars := -1
var patrol_refresh := 0.0
var lookup_at := Vector2.INF
var player_pos := Vector2.ZERO
var position_initialized := false

func configure(city: Node3D, data: Dictionary, places: Dictionary) -> void:
	district = city
	hint.small = true
	add_child(hint)
	for raw in data.market_area:
		market += Vector3(raw[0],0,raw[1])*city.MAP_SPACING
	market /= data.market_area.size()
	market_entrance = city.get_node("Market").entrance
	for way in places.streets:
		for i in range(1,way[1].size()):
			var a := Vector2(way[1][i-1][0],way[1][i-1][1])
			var b := Vector2(way[1][i][0],way[1][i][1])
			var low := Vector2i((a.min(b)/64).floor())
			var high := Vector2i((a.max(b)/64).floor())
			for x in range(low.x,high.x+1):
				for z in range(low.y,high.y+1):
					var key := Vector2i(x,z)
					if not streets.has(key):
						streets[key] = []
					streets[key].append([a,b,fictional_street(way[0])])
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	offset_left = 24
	offset_right = offset_left + FRAME_SIZE.x
	offset_bottom = -24
	offset_top = offset_bottom - FRAME_SIZE.y

func fictional_street(original:String) -> String:
	var words:=original.split(" ")
	var chosen:=-1
	var longest:=0
	for i in words.size():
		var word:String=words[i]
		if word.to_lower() in ["улица","переулок","проспект","проезд"]:continue
		if word.length()>longest:
			chosen=i
			longest=word.length()
	if chosen<0 or longest<3:return original+"-1"
	var word:String=words[chosen]
	var endings:Dictionary={"а":"о","о":"а","я":"а","и":"ы","ы":"и","й":"я","в":"ф","н":"м","к":"г","с":"з"}
	var last:=word.right(1)
	words[chosen]=word.left(-1)+str(endings.get(last,last+"о"))
	return " ".join(words)

func _process(delta: float) -> void:
	if not is_visible_in_tree() or not is_instance_valid(district):
		return
	var pos: Vector3 = district.player.global_position
	if is_instance_valid(district.services.current_room):
		pos = district.services.current_room.exterior
	var target := Vector2(pos.x,pos.z)
	if not position_initialized or player_pos.distance_squared_to(target)>10000.0:
		player_pos = target
		position_initialized = true
	else:
		player_pos = player_pos.lerp(target,1.0-exp(-16.0*delta))
	timer -= delta
	if timer <= 0.0:
		timer = 0.18
		if target.distance_squared_to(lookup_at)>9:
			lookup_at = target
			lookup_street()
			queue_redraw()
	var hero = district.player
	var heading: Vector3 = hero.car.global_basis.z if is_instance_valid(hero.car) and hero.car_phase == hero.CarPhase.DRIVER else hero.rig.global_basis.z
	var stats := Vector3i(hero.health,hero.armor,hero.money)
	var stars: int = district.police.stars
	patrol_refresh -= delta
	if stars != last_stars or (stars > 0 and patrol_refresh <= 0.0) or stats != last_stats or last_marker != city_waypoint() or last_center.distance_squared_to(player_pos) > 0.0025 or heading != last_heading:
		last_stats = stats
		last_stars = stars
		last_marker = city_waypoint()
		last_center = player_pos
		last_heading = heading
		patrol_refresh = 0.05
		queue_redraw()

func set_inspecting(enabled:bool) -> void:
	if hint.inspecting == enabled: return
	hint.inspecting = enabled
	hint.clear_hover()
	if enabled:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		warp_mouse(MAP_ORIGIN+MAP_SIZE*0.5)
	elif district.player.active:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	queue_redraw()

func lookup_street() -> void:
	street_distance = INF
	street_name = "Перебрянка"
	var cell := Vector2i((player_pos/64).floor())
	for x in range(-3,4):
		for z in range(-3,4):
			for segment in streets.get(cell+Vector2i(x,z),[]):
				if segment[0] == segment[1]:
					continue
				var gap := player_pos.distance_to(Geometry2D.get_closest_point_to_segment(player_pos,segment[0],segment[1]))
				if gap < street_distance:
					street_distance = gap
					street_name = segment[2]

func site(at: Vector3, symbol: String, color: Color, source:Node3D=null, edge := false) -> void:
	var offset := (Vector2(at.x,at.z)-player_pos)*SCALE
	var bound := MAP_SIZE*0.5-Vector2(8,8)
	var ratio := maxf(absf(offset.x)/bound.x,absf(offset.y)/bound.y)
	if ratio>1.0:
		if not edge:
			return
		offset /= ratio
	var center := MAP_ORIGIN + MAP_SIZE*0.5 + offset
	hint.track(center,symbol,color,source)
	UI.marker(self, center, symbol, color, 6.6)

func city_waypoint() -> Vector2:
	return district.full_map.waypoint

func _draw() -> void:
	if not is_instance_valid(district) or not texture:
		return
	var hero = district.player
	var frame := Rect2(Vector2.ZERO, FRAME_SIZE)
	draw_rect(frame, UI.PANEL)
	draw_rect(frame.grow(1), UI.LINE, false, 1)
	draw_line(Vector2.ZERO, Vector2(38,0), UI.ACCENT, 2.0)
	draw_string(FACE,Vector2(8,19),"С",HORIZONTAL_ALIGNMENT_LEFT,-1,14,UI.ACCENT)
	draw_string(FACE,Vector2(0,19),"%d ₽" % hero.money,HORIZONTAL_ALIGNMENT_RIGHT,MAP_SIZE.x-8,16,UI.TEXT)
	draw_string(FACE,Vector2(30,19),preload("res://control_bindings.gd").display("inspect_map")+"  ·  Метки",HORIZONTAL_ALIGNMENT_LEFT,110,13,UI.ACCENT if hint.inspecting else UI.MUTED)
	var map_rect := Rect2(MAP_ORIGIN,MAP_SIZE)
	var source := Rect2((player_pos+Vector2.ONE*WORLD_WIDTH*0.5-MAP_SIZE/(2*SCALE))*texture.get_width()/WORLD_WIDTH,MAP_SIZE/SCALE*texture.get_width()/WORLD_WIDTH)
	draw_texture_rect_region(texture,map_rect,source,Color("#98afbf"))
	var route: PackedVector2Array = district.navigation.points
	for i in range(route.size()-1):
		var a := map_rect.get_center()+(route[i]-player_pos)*SCALE
		var b := map_rect.get_center()+(route[i+1]-player_pos)*SCALE
		var clipped: PackedVector2Array = district.navigation.clip_segment(a,b,map_rect.grow(-2))
		if clipped.size()==2:
			draw_line(clipped[0],clipped[1],UI.INK,5.5,true)
			draw_line(clipped[0],clipped[1],district.navigation.ROUTE_COLOR,3.0,true)
	var bars_y := map_rect.end.y + 2.0
	vital_bar(Vector2(0,bars_y), 138, hero.health/100.0, UI.HEALTH, Color("#243934"))
	vital_bar(Vector2(141,bars_y), MAP_SIZE.x-141, hero.armor/100.0, UI.ARMOR, Color("#253847"))
	hint.begin_map(district,map_rect)
	hint.plot_sites(self)
	var middle := map_rect.get_center()
	hint.track(middle,"▲",UI.TEXT,hero)
	var forward: Vector3 = -hero.rig.global_basis.z
	if is_instance_valid(hero.car) and hero.car_phase == hero.CarPhase.DRIVER:
		forward = -hero.car.global_basis.z
	var dir := Vector2(forward.x,forward.z).normalized()
	var side := dir.orthogonal()
	var arrow := PackedVector2Array([middle+dir*8,middle-dir*5+side*4.7,middle-dir*3,middle-dir*5-side*4.7])
	draw_colored_polygon(arrow,UI.TEXT)
	arrow.append(arrow[0])
	draw_polyline(arrow,UI.INK,1.3,true)
	draw_string(FACE,Vector2(8,190),street_name,HORIZONTAL_ALIGNMENT_LEFT,MAP_SIZE.x-16,16,UI.TEXT)

func vital_bar(at: Vector2, width: float, amount: float, tint: Color, track: Color) -> void:
	draw_rect(Rect2(at,Vector2(width,5)),track)
	draw_rect(Rect2(at,Vector2(width*clampf(amount,0.0,1.0),5)),tint)

