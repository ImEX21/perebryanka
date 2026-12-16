extends Node

const RoadTraffic = preload("res://vehicle_traffic.gd")
const ARRIVAL_RADIUS := 7.0
const NEAR_ROAD_LIMIT := 120.0
const RECALCULATE_DISTANCE := 9.0
const ROUTE_COLOR := preload("res://city_ui.gd").ROUTE
var city: Node3D
var graph := AStar3D.new()
# Include every lane, including short segments and dead ends excluded
# from the separate traffic spawn grid. Preserve lane order for tied scores.
const CELL_SIZE := 64.0
var lane_grid: Dictionary = {}
var goal_location := Vector2.INF
var goal_candidates: Array[Dictionary] = []
var points := PackedVector2Array()
var active := false
var unavailable := false
var last_waypoint := Vector2.INF
var last_car: Node3D
var last_origin := Vector2.INF
var refresh_in := 0.0

func configure(world: Node3D) -> void:
	city = world
	var lanes: Array = city.vehicles.lanes
	for index in lanes.size():
		var lane: RoadTraffic.Lane = lanes[index]
		graph.add_point(index, lane.at(lane.length*0.5))
		var start := lane.at(0)
		var end := lane.at(lane.length)
		var a := Vector2(start.x,start.z)
		var b := Vector2(end.x,end.z)
		var margin := Vector2.ONE * NEAR_ROAD_LIMIT
		var first := Vector2i(((a.min(b)-margin)/CELL_SIZE).floor())
		var last := Vector2i(((a.max(b)+margin)/CELL_SIZE).floor())
		for x in range(first.x,last.x+1):
			for y in range(first.y,last.y+1):
				var cell := Vector2i(x,y)
				if not lane_grid.has(cell):
					lane_grid[cell] = []
				lane_grid[cell].append(index)
	for index in lanes.size():
		for next: int in lanes[index].next:
			if next >= 0 and next < lanes.size():
				graph.connect_points(index,next,false)

func invalidate() -> void:
	last_waypoint = Vector2.INF
	refresh_in = 0.0

func _physics_process(delta: float) -> void:
	if not is_instance_valid(city) or not is_instance_valid(city.player):
		return
	var hero = city.player
	var destination: Vector2 = city.full_map.waypoint
	var driving: bool = is_instance_valid(hero.car) and hero.car_phase == hero.CarPhase.DRIVER
	if destination == Vector2.INF or not driving:
		if active or not points.is_empty() or unavailable:
			points.clear()
			active = false
			unavailable = false
			last_car = null
			invalidate()
			city.radar.queue_redraw()
			city.full_map.queue_redraw()
		return
	var car: Node3D = hero.car
	var origin := Vector2(car.global_position.x,car.global_position.z)
	var changed := car != last_car or destination != last_waypoint
	refresh_in = maxf(0.0,refresh_in-delta)
	if not changed and (refresh_in>0.0 or origin.distance_squared_to(last_origin)<RECALCULATE_DISTANCE*RECALCULATE_DISTANCE):
		return
	last_waypoint = destination
	last_car = car
	last_origin = origin
	refresh_in = 1.5
	active = true
	unavailable = false
	points = find_route(origin,destination,-car.global_basis.z)
	if points.is_empty() and origin.distance_to(destination)>ARRIVAL_RADIUS:
		unavailable = true
	city.radar.queue_redraw()
	city.full_map.queue_redraw()

func candidates(at: Vector2, direction: Vector3, prefer_heading: bool) -> Array[Dictionary]:
	var ranked: Array[Dictionary] = []
	var world := Vector3(at.x,0,at.y)
	var nearby: Array = lane_grid.get(Vector2i((at/CELL_SIZE).floor()),[])
	var lanes: Array = city.vehicles.lanes
	for index: int in nearby:
		var lane: RoadTraffic.Lane = lanes[index]
		var begin: Vector3 = lane.at(0)
		var end: Vector3 = lane.at(lane.length)
		var closest := Geometry3D.get_closest_point_to_segment(world,begin,end)
		var gap := Vector2(closest.x-at.x,closest.z-at.y).length()
		if gap > NEAR_ROAD_LIMIT:
			continue
		var heading_penalty := 0.0
		if prefer_heading and direction.length_squared()>0.01:
			heading_penalty = maxf(0.0,-lane.direction.dot(direction.normalized()))*5.0
		ranked.append({"id": index,"gap":gap,"score":gap+heading_penalty,"point":closest,
			"along":clampf((closest-begin).dot(lane.direction),0.0,lane.length)})
	ranked.sort_custom(func(a: Dictionary,b: Dictionary): return a.score<b.score)
	if ranked.size()>6:
		ranked.resize(6)
	return ranked

func find_route(origin: Vector2, destination: Vector2, heading: Vector3) -> PackedVector2Array:
	if origin.distance_to(destination)<=ARRIVAL_RADIUS:
		return PackedVector2Array()
	var starts := candidates(origin,heading,true)
	if destination != goal_location:
		goal_location = destination
		goal_candidates = candidates(destination,Vector3.ZERO,false)
	var goals := goal_candidates
	if starts.is_empty() or goals.is_empty():
		return PackedVector2Array()
	var lanes: Array = city.vehicles.lanes
	var best := INF
	var best_path := PackedInt64Array()
	var best_start: Dictionary = {}
	var best_end: Dictionary = {}
	for start in starts:
		for goal in goals:
			var start_id: int = start.id
			var goal_id: int = goal.id
			var ids := graph.get_id_path(start_id,goal_id)
			if ids.is_empty():
				continue
			if start_id==goal_id and goal.along<start.along:
				var loop := PackedInt64Array()
				var loop_length := INF
				for next: int in lanes[start_id].next:
					var path := graph.get_id_path(next,goal_id)
					if path.is_empty():
						continue
					var length := path_length(path)
					if length<loop_length:
						loop_length=length
						loop=path
				if loop.is_empty():
					continue
				ids = PackedInt64Array([start_id])
				ids.append_array(loop)
			var score: float = path_length(ids)+start.gap*2.5+goal.gap*4.0
			if ids.size()==1:
				score = absf(goal.along-start.along)+start.gap*2.5+goal.gap*4.0
			else:
				score -= float(start.along)+(lanes[goal_id].length-float(goal.along))
			score += maxf(0.0,-lanes[start_id].direction.dot(heading))*5.0
			if score<best:
				best=score
				best_path=ids
				best_start=start
				best_end=goal
	if best_path.is_empty():
		return PackedVector2Array()
	var route := PackedVector2Array()
	var a: Vector3=best_start.point
	route.append(Vector2(a.x,a.z))
	for i in range(best_path.size()-1):
		var current = lanes[best_path[i]]
		var following = lanes[best_path[i+1]]
		var finish: Vector3 = current.at(current.length)
		var next: Vector3 = following.at(0)
		route.append(Vector2(finish.x,finish.z))
		if finish.distance_squared_to(next)>0.04:
			route.append(Vector2(next.x,next.z))
	var b: Vector3=best_end.point
	route.append(Vector2(b.x,b.z))
	if best_end.gap<=ARRIVAL_RADIUS and origin.distance_to(destination)<=ARRIVAL_RADIUS:
		route.clear()
	return route

func path_length(ids: PackedInt64Array) -> float:
	var total := 0.0
	var lanes: Array = city.vehicles.lanes
	for index in ids:
		total += lanes[index].length
	return total

static func clip_segment(a: Vector2, b: Vector2, rect: Rect2) -> PackedVector2Array:
	if maxf(a.x,b.x)<rect.position.x or minf(a.x,b.x)>rect.end.x or maxf(a.y,b.y)<rect.position.y or minf(a.y,b.y)>rect.end.y:
		return PackedVector2Array()
	var direction := b-a
	var lower := 0.0
	var upper := 1.0
	for boundary in [[-direction.x,a.x-rect.position.x], [direction.x,rect.end.x-a.x],
			[-direction.y,a.y-rect.position.y], [direction.y,rect.end.y-a.y]]:
		var p: float = boundary[0]
		var q: float = boundary[1]
		if absf(p)<0.00001:
			if q<0:
				return PackedVector2Array()
		else:
			var ratio := q/p
			if p<0:
				lower=maxf(lower,ratio)
			else:
				upper=minf(upper,ratio)
			if lower>upper:
				return PackedVector2Array()
	return PackedVector2Array([a+direction*lower,a+direction*upper])
