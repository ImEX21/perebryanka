extends Node3D

const Tram = preload("res://tram_vehicle.gd")
var city: Node3D
var curve := Curve3D.new()
var stops: Array[float] = []
var trams: Array[Node3D] = []
var route_length := 0.0
var depot_stop := -1
var road_cells:Dictionary={}
const ROAD_CELL:=32.0

func configure(world: Node3D, tracks: Array, spacing: float, roads:Array = []) -> void:
 city = world
 if tracks.size() < 6: return
 index_roads(roads,spacing)
 curve.bake_interval = 2.0
 for track_id in [0,5,2,1]:
  for p in tracks[track_id]:
   var point := Vector3(float(p[0])*spacing,0.12,float(p[1])*spacing)
   if curve.point_count == 0 or curve.get_point_position(curve.point_count-1).distance_squared_to(point)>0.04:
    curve.add_point(point)
 if curve.point_count<2: return
 curve.add_point(curve.get_point_position(0))
 route_length = curve.get_baked_length()
 var d:=100.0
 while d<route_length-50.0:
  var safe:=find_stop_location(d)
  if safe>=0:
   stops.append(safe)
   build_stop(safe, stops.size())
  d+=350.0
 var depot_point:=Vector3(-333.68*spacing,0,1282.8*spacing)
 var depot_distance:=0.0
 var depot_gap:=INF
 d=0.0
 while d<route_length:
  var gap:float=at(d).distance_squared_to(depot_point)
  if gap<depot_gap:
   depot_gap=gap
   depot_distance=d
  d+=4.0
 stops.append(depot_distance)
 stops.sort()
 depot_stop=stops.find(depot_distance)
 if stop_clear(depot_distance):build_stop(depot_distance,stops.size())
 clear_obstructing_fences()
 build_depot(depot_distance)
 var closest:=0.0
 var best:=INF
 var step:=0.0
 while step < route_length:
  var gap:float=curve.sample_baked(step).distance_squared_to(city.player.global_position)
  if gap<best:
   best=gap
   closest=step
  step+=12.0
 for offset in [45.0,650.0,1400.0]:
  var tram := Tram.new()
  tram.system=self
  tram.progress=fposmod(closest+offset,route_length)
  add_child(tram)
  trams.append(tram)

func at(distance: float) -> Vector3:
 return curve.sample_baked(fposmod(distance,route_length))

func heading(distance: float) -> float:
 var direction := at(distance+2.0)-at(distance-2.0)
 return atan2(-direction.x,-direction.z)

func index_roads(roads:Array, spacing:float) -> void:
 for road in roads:
  if int(road[1])==0:continue
  var line:Array=road[2]
  var radius:float=float(road[0])*0.78*0.5+0.35
  for i in range(line.size()-1):
   var a:=Vector2(float(line[i][0]),float(line[i][1]))*spacing
   var b:=Vector2(float(line[i+1][0]),float(line[i+1][1]))*spacing
   var low:=Vector2i(floori((minf(a.x,b.x)-radius)/ROAD_CELL),floori((minf(a.y,b.y)-radius)/ROAD_CELL))
   var high:=Vector2i(floori((maxf(a.x,b.x)+radius)/ROAD_CELL),floori((maxf(a.y,b.y)+radius)/ROAD_CELL))
   for x in range(low.x,high.x+1):
    for z in range(low.y,high.y+1):
     var key:=Vector2i(x,z)
     if not road_cells.has(key):road_cells[key]=[]
     road_cells[key].append([a,b,radius])

func road_at(point:Vector3) -> bool:
 var pos:=Vector2(point.x,point.z)
 var key:=Vector2i(floori(pos.x/ROAD_CELL),floori(pos.y/ROAD_CELL))
 for segment in road_cells.get(key,[]):
  var a:Vector2=segment[0]
  var b:Vector2=segment[1]
  var ab:=b-a
  var t:=clampf((pos-a).dot(ab)/maxf(0.0001,ab.length_squared()),0.0,1.0)
  if pos.distance_squared_to(a+ab*t)<float(segment[2])*float(segment[2]):return true
 return false

func stop_clear(distance:float) -> bool:
 var pos:=at(distance)
 var basis:=Basis(Vector3.UP,heading(distance))
 for x in [1.8,3.0,4.2,4.9]:
  for z in [-5.5,-2.75,0.0,2.75,5.5]:
   if road_at(pos+basis*Vector3(x,0,z)):return false
 return true

func find_stop_location(distance:float) -> float:
 for offset in [0.0,25.0,-25.0,50.0,-50.0,75.0,-75.0,100.0,-100.0,125.0,-125.0,150.0,-150.0]:
  var candidate:=fposmod(distance+offset,route_length)
  if stop_clear(candidate):return candidate
 return -1.0

func clear_obstructing_fences() -> void:
 # Move parallel fence sections out of the swept tram corridor. Keep the
 # original breakable pieces and leave openings at stops and crossings.
 var grid: Dictionary = {}
 var d:=0.0
 while d<route_length:
  var point:=at(d)
  var key:=Vector2i(floori(point.x/8.0),floori(point.z/8.0))
  if not grid.has(key): grid[key]=[]
  grid[key].append([point,at(d+3.0)])
  d+=3.0
 for piece in city.breakables.pieces:
  if piece.kind!="fence" or piece.detached: continue
  var point:Vector3=piece.anchor.origin
  var remove:=false
  for stop_distance in stops:
   var stop:=at(stop_distance)
   if Vector2(point.x-stop.x,point.z-stop.z).length_squared()<5.5*5.5:
    remove=true
    break
  if not remove and fence_track_distance(point,grid)<1.55:
   var moved:=false
   # Both directions are considered so sections between the two tracks move
   # to the outside instead of being placed in front of the opposite tram.
   for step in range(1,13):
    for side in [-1.0,1.0]:
     var shift:Vector3=piece.anchor.basis.z*side*float(step)*0.4
     var candidate:=point+shift
     if road_at(candidate) or fence_track_distance(candidate,grid)<1.8:continue
     var fence_shape:=piece.body.shape_owner_get_shape(piece.owner,0) as BoxShape3D
     var half_span:float=fence_shape.size.x*0.48 if fence_shape != null else 1.0
     var along:Vector3=piece.anchor.basis.x*half_span
     if fence_track_distance(candidate+along,grid)<1.6 or fence_track_distance(candidate-along,grid)<1.6:continue
     move_fence_piece(piece,shift)
     moved=true
     break
    if moved:break
   remove=not moved
  if remove:
   piece.detached=true
   piece.permanently_removed=true
   piece.body.shape_owner_set_disabled(piece.owner,true)
   for item in piece.parts:
    item[0].set_instance_transform(item[1],Transform3D(Basis.from_scale(Vector3.ZERO),item[2].origin))

func fence_track_distance(point:Vector3, grid:Dictionary) -> float:
 var key:=Vector2i(floori(point.x/8.0),floori(point.z/8.0))
 var pos:=Vector2(point.x,point.z)
 var best:=INF
 for x in range(-1,2):
  for z in range(-1,2):
   for segment in grid.get(key+Vector2i(x,z),[]):
    var a:=Vector2(segment[0].x,segment[0].z)
    var b:=Vector2(segment[1].x,segment[1].z)
    var ab:=b-a
    var t:=clampf((pos-a).dot(ab)/maxf(0.0001,ab.length_squared()),0.0,1.0)
    best=minf(best,pos.distance_to(a+ab*t))
 return best

func move_fence_piece(piece, shift:Vector3) -> void:
 piece.anchor.origin+=shift
 var world_shape:Transform3D=piece.body.global_transform*piece.shape_local
 world_shape.origin+=shift
 piece.shape_local=piece.body.global_transform.affine_inverse()*world_shape
 piece.body.shape_owner_set_transform(piece.owner,piece.shape_local)
 for part in piece.parts:
  var transform:Transform3D=part[2]
  transform.origin+=shift
  part[2]=transform
  part[0].set_instance_transform(part[1],transform)

func reset_wrecks() -> void:
 for i in trams.size():
  var old=trams[i]
  if not is_instance_valid(old) or not old.derailed: continue
  if city.player.riding_tram==old:old.exit_player(false)
  old.clear_cabin_ragdolls()
  if is_instance_valid(old.wreck): old.wreck.queue_free()
  var tram := Tram.new()
  tram.system=self
  tram.progress=old.progress
  old.queue_free()
  add_child(tram)
  trams[i]=tram

func material(color:String) -> StandardMaterial3D:
 var m:=StandardMaterial3D.new()
 m.albedo_color=Color(color)
 m.roughness=0.82
 return m

func box(parent:Node3D, pos:Vector3, size:Vector3, mat:Material) -> MeshInstance3D:
 var node:=MeshInstance3D.new()
 var mesh:=BoxMesh.new()
 mesh.size=size
 node.mesh=mesh
 node.material_override=mat
 node.position=pos
 parent.add_child(node)
 return node

func build_stop(distance:float, number:int) -> void:
 var stop:=Node3D.new()
 stop.set_meta("tram_stop_distance",distance)
 add_child(stop)
 stop.position=at(distance)
 stop.rotation.y=heading(distance)
 var concrete:=material("#999b92")
 var steel:=material("#445b61")
 var blue:=material("#256c9f")
 box(stop,Vector3(3.0,0.04,0),Vector3(2.4,0.08,11.0),concrete)
 box(stop,Vector3(3.9,1.35,2.4),Vector3(0.10,2.6,0.10),steel)
 box(stop,Vector3(3.9,2.52,2.4),Vector3(0.13,0.55,0.55),blue)
 var sign:=Label3D.new()
 sign.text="ТРАМВАЙ\n%d" % number
 sign.font_size=42
 sign.pixel_size=0.005
 sign.position=Vector3(3.81,2.55,2.4)
 sign.rotation.y=-PI*0.5
 stop.add_child(sign)
 box(stop,Vector3(4.0,2.3,-1.7),Vector3(1.7,0.12,3.8),steel)
 for z in [-3.35,-0.05]:
  box(stop,Vector3(4.55,1.15,z),Vector3(0.09,2.25,0.09),steel)
 box(stop,Vector3(4.45,0.52,-1.7),Vector3(0.55,0.10,2.3),material("#775342"))
 var body:=StaticBody3D.new()
 body.collision_layer=1
 stop.add_child(body)
 for record in [[Vector3(3.0,0.04,0),Vector3(2.4,0.08,11.0)], [Vector3(3.9,1.35,2.4),Vector3(0.12,2.7,0.12)], [Vector3(4.55,1.15,-3.35),Vector3(0.12,2.3,0.12)], [Vector3(4.55,1.15,-0.05),Vector3(0.12,2.3,0.12)], [Vector3(4.45,0.52,-1.7),Vector3(0.55,0.18,2.3)]]:
  var collision:=CollisionShape3D.new()
  var shape:=BoxShape3D.new()
  shape.size=record[1]
  collision.shape=shape
  collision.position=record[0]
  body.add_child(collision)

func depot_solid(parent:Node3D, body:StaticBody3D, pos:Vector3, size:Vector3, mat:Material) -> void:
 box(parent,pos,size,mat)
 var shape:=BoxShape3D.new()
 shape.size=size
 var collision:=CollisionShape3D.new()
 collision.shape=shape
 collision.position=pos
 body.add_child(collision)

func build_depot(distance:float) -> void:
 # The shed is a real, open-front workshop: walls, roof and furniture have
 # collision, while the two entrances remain clear for pedestrians and trams.
 var depot:=Node3D.new()
 depot.name="Трамвайное депо"
 add_child(depot)
 depot.position=Vector3(-333.68*0.68-12.0,0,1282.8*0.68+4.0)
 depot.rotation.y=heading(route_length*0.48)
 depot.position+=depot.basis.z*7.0+depot.basis.x*6.0
 var concrete:=material("#8b8b80")
 var wall:=material("#b9aa96")
 var trim:=material("#573f39")
 var steel:=material("#506167")
 var glass:=material("#63808a")
 var dark:=material("#303c3f")
 var light:=material("#f4dfab")
 var yellow:=material("#d8ad36")
 var red:=material("#a74135")
 var wood:=material("#765542")
 var body:=StaticBody3D.new()
 body.name="DepotCollisions"
 body.collision_layer=1
 depot.add_child(body)
 depot_solid(depot,body,Vector3(0,0.04,0),Vector3(14.4,0.08,17.0),concrete)
 depot_solid(depot,body,Vector3(0,2.55,8.35),Vector3(14.4,5.1,0.3),wall)
 for side in [-1,1]:
  depot_solid(depot,body,Vector3(side*7.05,2.55,0),Vector3(0.3,5.1,17),wall)
  depot_solid(depot,body,Vector3(side*6.92,2.15,-8.25),Vector3(0.55,4.3,0.3),wall)
  for z in [-5.0,0.0,5.0]:
   box(depot,Vector3(side*6.87,3.55,z),Vector3(0.08,1.05,2.3),glass)
   box(depot,Vector3(side*6.81,3.55,z),Vector3(0.09,0.05,2.3),steel)
 depot_solid(depot,body,Vector3(0,2.15,-8.25),Vector3(0.65,4.3,0.3),wall)
 depot_solid(depot,body,Vector3(0,4.65,-8.25),Vector3(14.4,0.9,0.35),trim)
 depot_solid(depot,body,Vector3(0,5.18,0),Vector3(14.8,0.22,17.5),trim)
 # Low steel heads and grooves lie flush with the concrete rather than
 # suspended railway sleepers. The shed is long enough for a whole tram.
 for x in [-3.35,3.35]:
  box(depot,Vector3(x,0.085,0),Vector3(2.35,0.012,16.3),material("#737b78"))
  for side in [-1,1]:
   box(depot,Vector3(x+side*0.63,0.098,0),Vector3(0.085,0.025,16.5),dark)
   box(depot,Vector3(x+side*0.63,0.112,0),Vector3(0.045,0.018,16.5),material("#a7afad"))
  # Painted inspection channel and safety markings.
  box(depot,Vector3(x,0.096,2.0),Vector3(0.65,0.012,5.8),dark)
  for side in [-1,1]:
   box(depot,Vector3(x+side*0.40,0.103,2.0),Vector3(0.06,0.012,5.8),yellow)
  box(depot,Vector3(x,4.99,-1),Vector3(2.0,0.08,0.28),light)
  box(depot,Vector3(x,4.99,5),Vector3(2.0,0.08,0.28),light)
  box(depot,Vector3(x,4.13,-8.42),Vector3(5.5,0.18,0.15),steel)
  for side in [-1,1]:
   box(depot,Vector3(x+side*2.7,2.0,-8.43),Vector3(0.12,4.0,0.12),steel)
 # A workshop along the rear wall, with usable clearance in both bays.
 depot_solid(depot,body,Vector3(0,0.46,7.35),Vector3(3.0,0.92,1.0),wood)
 box(depot,Vector3(0,1.05,8.13),Vector3(3.6,1.55,0.08),steel)
 for x in [-1.4,-0.8,-0.2,0.4,1.0,1.4]:
  box(depot,Vector3(x,1.1+absf(x)*0.12,8.06),Vector3(0.08,0.65,0.08),light)
 for x in [-5.9,5.9]:
  depot_solid(depot,body,Vector3(x,0.8,7.3),Vector3(1.0,1.6,1.25),steel)
  for y in [0.35,0.8,1.25]:
   box(depot,Vector3(x,y,6.64),Vector3(0.82,0.06,0.08),light)
  box(depot,Vector3(x,2.0,8.16),Vector3(0.7,0.8,0.1),red)
  box(depot,Vector3(x,2.0,8.09),Vector3(0.12,0.5,0.04),light)
  box(depot,Vector3(x,2.0,8.08),Vector3(0.4,0.12,0.04),light)
 for x in [-5.7,5.7]:
  box(depot,Vector3(x,4.37,-8.46),Vector3(0.8,0.12,0.12),light)
 var sign:=Label3D.new()
 sign.text="ТРАМВАЙНОЕ ДЕПО"
 sign.position=Vector3(0,4.66,-8.46)
 sign.rotation.y=PI
 sign.font_size=56
 sign.pixel_size=0.009
 depot.add_child(sign)
 clear_depot_props(depot)
 build_depot_tracks(depot,distance,concrete,steel)

func clear_depot_props(depot:Node3D) -> void:
 # Remove only breakable street furniture inside the new workshop footprint.
 for piece in city.breakables.pieces:
  if piece.detached:continue
  var local:Vector3=depot.to_local(piece.anchor.origin)
  if absf(local.x)>7.8 or absf(local.z)>9.1:continue
  piece.detached=true
  piece.permanently_removed=true
  piece.body.shape_owner_set_disabled(piece.owner,true)
  for item in piece.parts:
   item[0].set_instance_transform(item[1],Transform3D(Basis.from_scale(Vector3.ZERO),item[2].origin))

func build_depot_tracks(depot:Node3D, distance:float, concrete:Material, _steel:Material) -> void:
 # Both sidings head away from the depot and join the same direction of the
 # main track at successive points. Neither doubles back through the stop.
 var tracks:Array=[]
 for bay in [-3.35,3.35]:
  var start:Vector3=depot.to_global(Vector3(bay,0,-8.1))
  var end:Vector3=at(distance+(20.0 if bay<0 else 40.0))
  end.y=0
  var forward:Vector3=-depot.global_basis.z
  var tangent:Vector3=(at(distance+(22.0 if bay<0 else 42.0))-at(distance+(18.0 if bay<0 else 38.0))).normalized()
  var reach:float=clampf(start.distance_to(end)*0.38,4.0,13.0)
  var c1:Vector3=start+forward*reach
  var c2:Vector3=end-tangent*reach
  var points:Array=[]
  for i in range(49):
   var t:float=float(i)/48.0
   var point:Vector3=start*pow(1-t,3)+c1*3.0*pow(1-t,2)*t+c2*3.0*(1-t)*t*t+end*pow(t,3)
   points.append([point.x,point.z])
  tracks.append(points)
  add_depot_track_bed(points,concrete)
 clear_depot_track_fences(tracks)
 var rails=preload("res://tram_rails.gd").new()
 rails.name="DepotRails"
 add_child(rails)
 rails.build(tracks,1.0)

func add_depot_track_bed(points:Array, concrete:Material) -> void:
 # One continuous strip avoids the gaps and overlapping rectangular slabs on
 # curves. Its surface is just below the rail heads.
 var vertices:=PackedVector3Array()
 var normals:=PackedVector3Array()
 var indices:=PackedInt32Array()
 for i in points.size():
  var previous:Vector2=Vector2(points[maxi(i-1,0)][0],points[maxi(i-1,0)][1])
  var next:Vector2=Vector2(points[mini(i+1,points.size()-1)][0],points[mini(i+1,points.size()-1)][1])
  var side:Vector2=(next-previous).normalized().orthogonal()*1.16
  var center:=Vector2(points[i][0],points[i][1])
  for direction in [-1.0,1.0]:
   var p:Vector2=center+side*float(direction)
   vertices.append(Vector3(p.x,0.101,p.y))
   normals.append(Vector3.UP)
  if i>0:
   var a: int=(i-1)*2
   var b: int=i*2
   indices.append_array(PackedInt32Array([a,a+1,b,b,a+1,b+1]))
 var arrays:=[]
 arrays.resize(Mesh.ARRAY_MAX)
 arrays[Mesh.ARRAY_VERTEX]=vertices
 arrays[Mesh.ARRAY_NORMAL]=normals
 arrays[Mesh.ARRAY_INDEX]=indices
 var mesh:=ArrayMesh.new()
 mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
 var surface:=MeshInstance3D.new()
 surface.name="DepotTrackBed"
 surface.mesh=mesh
 surface.material_override=concrete
 add_child(surface)

func clear_depot_track_fences(tracks:Array) -> void:
 for piece in city.breakables.pieces:
  if piece.detached or piece.kind!="fence":continue
  var shape:=piece.body.shape_owner_get_shape(piece.owner,0) as BoxShape3D
  var half_span:float=shape.size.x*0.5 if shape!=null else 1.0
  var center:Vector3=piece.anchor.origin
  var along:Vector3=piece.anchor.basis.x*half_span
  var obstructs:=false
  for track in tracks:
   for i in range(track.size()-1):
    var a:=Vector2(track[i][0],track[i][1])
    var b:=Vector2(track[i+1][0],track[i+1][1])
    for sample in [center,center+along,center-along]:
     var point:=Vector2(sample.x,sample.z)
     var edge:=b-a
     var t:=clampf((point-a).dot(edge)/maxf(edge.length_squared(),0.0001),0.0,1.0)
     if point.distance_squared_to(a+edge*t)<1.9*1.9:
      obstructs=true
      break
    if obstructs:break
   if obstructs:break
  if not obstructs:continue
  piece.detached=true
  piece.permanently_removed=true
  piece.body.shape_owner_set_disabled(piece.owner,true)
  for item in piece.parts:
   item[0].set_instance_transform(item[1],Transform3D(Basis.from_scale(Vector3.ZERO),item[2].origin))

func near_tram() -> Node3D:
 for tram in trams:
  if is_instance_valid(tram) and not tram.derailed and tram.global_position.distance_to(city.player.global_position)<7.0:
   if tram.to_local(city.player.global_position).length()<7.0: return tram
 return null

func try_walk_in(hero:Node3D, direction:Vector3) -> bool:
 if hero.flying or hero.tram_door_cooldown>0.0 or hero.car_phase!=hero.CarPhase.FOOT or is_instance_valid(hero.ragdoll) or hero.recovery_age>=0.0:
  return false
 for wagon in trams:
  if not is_instance_valid(wagon) or wagon.derailed or not wagon.doors_open or absf(wagon.speed)>=0.7:continue
  var local:Vector3=wagon.to_local(hero.global_position)
  var move:Vector3=wagon.global_basis.inverse()*direction
  if local.x<1.10 or local.x>1.85 or absf(local.y)>1.3 or move.x>=-0.2:continue
  if absf(local.z-2.6)>0.68 and absf(local.z+2.6)>0.68:continue
  wagon.board_player(true)
  return true
 return false

func roof_action() -> Dictionary:
 var hero=city.player
 if hero.flying or hero.car_phase!=hero.CarPhase.FOOT or is_instance_valid(hero.ragdoll) or hero.recovery_age>=0.0 or is_instance_valid(hero.riding_tram) or hero.ladder_age>=0.0 or hero.contact_age>=0.0:
  return {}
 for wagon in trams:
  if not is_instance_valid(wagon) or wagon.derailed:continue
  var local:Vector3=wagon.to_local(hero.global_position)
  if local.y>3.0 and local.y<4.2 and Vector2(local.x,local.z).length()<1.55:
   return {"tram":wagon,"action":"contact"}
  if absf(wagon.speed)<0.7 and local.y<1.5 and local.y> -0.5 and absf(local.x-0.73)<1.0 and local.z>5.25 and local.z<6.8:
   return {"tram":wagon,"action":"climb"}
 return {}

func prompt() -> String:
 var player=city.player
 var roof:=roof_action()
 if not roof.is_empty():
  return "F — потянуть токоприёмник" if roof.action=="contact" else "F — подняться по лестнице"
 if is_instance_valid(player.riding_tram):
  var wagon=player.riding_tram
  if player.tram_board_phase<3:return "Посадка в трамвай"
  if player.tram_board_phase==4:return "После удара оставайтесь внутри"
  if wagon.derailed:return "F — выбраться из трамвая"
  if player.tram_seated==2:return "F — встать · W/S — ход и тормоз · G — двери"
  if player.tram_seated==1:return "F — встать"
  var here:Vector3=player.tram_local_position
  if wagon.driver_dead and Vector2(here.x-wagon.DRIVER_SEAT.x,here.z-wagon.DRIVER_SEAT.z).length()<1.25:
   return "F — занять место водителя"
  if wagon.is_near_door(here):return "Идите к двери, чтобы выйти" if wagon.doors_open else "Двери закрыты"
  if wagon.seat_near(here)>=0:return "F — сесть"
  return "Подойдите к креслу или двери · V — камера"
 var tram=near_tram()
 if is_instance_valid(tram):
  if tram.speed>0.8: return "Трамвай движется — дождитесь остановки"
  return "Войдите через открытую дверь" if tram.doors_open else "Двери закрыты"
 return ""

func interact() -> bool:
 var hero=city.player
 var roof:=roof_action()
 if not roof.is_empty():
  if roof.action=="contact":hero.start_electric_contact(roof.tram)
  else:hero.start_tram_ladder(roof.tram)
  return true
 if is_instance_valid(hero.riding_tram):
  var wagon=hero.riding_tram
  if hero.tram_board_phase<3:
   wagon.exit_player(false)
  elif hero.tram_board_phase==4:
   return true
  elif wagon.derailed:
   wagon.exit_player(false)
  elif hero.tram_seated!=0:
   if wagon.speed>0.8:
    city.police.show_notice("Сначала остановите трамвай")
   else:
    wagon.player_driving=false
    hero.tram_seated=0
    hero.tram_local_position=Vector3(0,0.84,hero.tram_seat_position.z)
    if wagon.driver_dead and is_instance_valid(wagon.driver):wagon.driver.show()
  else:
   var here:Vector3=hero.tram_local_position
   if wagon.driver_dead and Vector2(here.x-wagon.DRIVER_SEAT.x,here.z-wagon.DRIVER_SEAT.z).length()<1.25:
    hero.tram_seat_position=wagon.DRIVER_SEAT
    hero.tram_seated=2
    wagon.player_driving=true
    wagon.push_dead_driver()
   else:
    var seat:int=wagon.seat_near(here)
    if wagon.is_near_door(here) and wagon.doors_open and wagon.speed<0.7:
     wagon.exit_player(false)
    elif seat>=0:
     hero.tram_seat_position=wagon.passenger_seat(seat)
     hero.tram_seated=1
  return true
 var tram=near_tram()
 if not is_instance_valid(tram) or tram.speed>0.8 or hero.flying or hero.car_phase!=hero.CarPhase.FOOT or is_instance_valid(hero.ragdoll): return false
 return false

