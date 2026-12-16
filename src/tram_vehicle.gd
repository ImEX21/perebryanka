extends CharacterBody3D

const Person = preload("res://teen_character.gd")
const CrumplePanel = preload("res://crumple_panel.gd")
const Ragdoll = preload("res://character_ragdoll.gd")
const DRIVER_SEAT := Vector3(-0.45,0.78,-4.25)
var system: Node3D
var progress:=0.0
var speed:=0.0
var driver_dead:=false
var driver_health:=75.0
var player_driving:=false
var derailed:=false
var dwell:=0.0
var next_stop:=-1
var last_stop:=-1
var damage:=0.0
var model:Node3D
var driver:Node3D
var doors:Array[Node3D]=[]
var door_leaves:Array[Array]=[]
var passengers:Array[Node3D]=[]
var passenger_scan:=0.0
var dents:Array[Node3D]=[]
var panels:Array[Dictionary]=[]
var windows:Array[MeshInstance3D]=[]
var boarding_hero:Node3D
var wreck:RigidBody3D
var motor:AudioStreamPlayer3D
var door_audio:AudioStreamPlayer3D
var bell_audio:AudioStreamPlayer3D
var doors_open := false
var manual_doors_open := false
var cabin_ragdolls:Array[Dictionary]=[]
var player_cabin_ragdoll:Node3D
var crash_hold:=0.0
var driver_pushed:=false
var pantograph:Node3D

func _ready() -> void:
 collision_layer=8
 # The rail route itself crosses generated street furniture; cars remain physical obstacles.
 collision_mask=2|8
 var shape:=BoxShape3D.new()
 shape.size=Vector3(2.4,3.0,10.6)
 var collider:=CollisionShape3D.new()
 collider.shape=shape
 collider.position=Vector3(0,1.80,0)
 add_child(collider)
 global_position=system.at(progress)
 rotation.y=system.heading(progress)
 build_model()
 batch_fixed_boxes()
 motor=AudioStreamPlayer3D.new()
 var rolling:=preload("res://audio/tram_rolling.wav").duplicate() as AudioStreamWAV
 rolling.loop_mode=AudioStreamWAV.LOOP_FORWARD
 rolling.loop_end=rolling.data.size()/2
 motor.stream=rolling
 motor.max_distance=70
 motor.unit_size=8
 motor.volume_db=-13
 add_child(motor)
 door_audio=AudioStreamPlayer3D.new()
 door_audio.stream=preload("res://audio/tram_doors.wav")
 door_audio.max_distance=38
 door_audio.unit_size=8
 door_audio.volume_db=-8
 add_child(door_audio)
 bell_audio=AudioStreamPlayer3D.new()
 bell_audio.stream=preload("res://audio/tram_bell.wav")
 bell_audio.max_distance=70
 bell_audio.unit_size=12
 bell_audio.volume_db=-4
 add_child(bell_audio)

func mat(hex:String, metal:=0.0) -> StandardMaterial3D:
 var m:=StandardMaterial3D.new()
 m.albedo_color=Color(hex)
 m.roughness=0.58
 m.metallic=metal
 return m

func part(parent:Node3D,p:Vector3,s:Vector3,m:Material) -> MeshInstance3D:
 var node:=MeshInstance3D.new()
 var mesh:=BoxMesh.new()
 mesh.size=s
 node.mesh=mesh
 node.material_override=m
 node.position=p
 node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 parent.add_child(node)
 return node

func batch_fixed_boxes() -> void:
 # These boxes never move separately from the wagon. Keep doors, glass,
 # deformable panels and other interactive pieces as individual objects.
 var groups:Dictionary={}
 for child in model.get_children():
  if not child is MeshInstance3D or not child.mesh is BoxMesh or child in windows:continue
  if child.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:continue
  var dynamic:=false
  for panel in panels:
   if panel.mesh==child:
    dynamic=true
    break
  if dynamic:continue
  var material:Material=child.material_override
  if not is_instance_valid(material):continue
  var key:=material.get_instance_id()
  if not groups.has(key):groups[key]=[]
  groups[key].append(child)
 var unit:=BoxMesh.new()
 for group in groups.values():
  if group.size()<2:continue
  var multi:=MultiMesh.new()
  multi.transform_format=MultiMesh.TRANSFORM_3D
  multi.mesh=unit
  multi.instance_count=group.size()
  for i in group.size():
   var item:MeshInstance3D=group[i]
   var transform:=item.transform
   transform.basis=transform.basis.scaled_local((item.mesh as BoxMesh).size)
   multi.set_instance_transform(i,transform)
  var merged:=MultiMeshInstance3D.new()
  merged.multimesh=multi
  merged.material_override=group[0].material_override
  merged.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  model.add_child(merged)
  for item in group:
   model.remove_child(item)
   item.queue_free()

func pantograph_bar(parent:Node3D,a:Vector3,b:Vector3,material:Material) -> void:
 var direction:=b-a
 var bar:=part(parent,(a+b)*0.5,Vector3(0.055,direction.length(),0.055),material)
 bar.quaternion=Quaternion(Vector3.UP,direction.normalized())

func text_label(parent:Node3D, message:String, p:Vector3, angle:float, font:=40) -> void:
 var label:=Label3D.new()
 label.text=message
 label.font_size=font
 label.pixel_size=0.005
 label.position=p
 label.rotation.y=angle
 parent.add_child(label)

func build_model() -> void:
 model=Node3D.new()
 add_child(model)
 var cream:=mat("#e9dcc0")
 var red:=mat("#a63532")
 var black:=mat("#292f31")
 var glass:=mat("#506d75",0.25)
 var steel:=mat("#777d7c",0.5)
 var wood:=mat("#775d48")
 var interior_roof:=mat("#a4a7a3")
 interior_roof.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 part(model,Vector3(0,0.46,0),Vector3(2.06,0.48,10.35),black)
 for side in [-1,1]:
  var ranges:=[[ -5.2,-2.6],[-2.6,0.0],[0.0,2.6],[2.6,5.2]] if side<0 else [[-5.2,-3.3],[-1.9,0.0],[0.0,1.9],[3.3,5.2]]
  for segment in ranges:
   var z0:float=segment[0]
   var z1:float=segment[1]
   add_panel(PackedVector3Array([Vector3(side*1.19,0.18,z0),Vector3(side*1.19,0.18,z1),Vector3(side*1.19,0.74,z1),Vector3(side*1.19,0.74,z0)]),Vector3(-side,0,0),red,Vector3(side*1.19,0.46,(z0+z1)*0.5))
 for end in [-1,1]:
  add_panel(PackedVector3Array([Vector3(-1.16,0.18,end*5.25),Vector3(1.16,0.18,end*5.25),Vector3(1.16,0.74,end*5.25),Vector3(-1.16,0.74,end*5.25)]),Vector3(0,0,-end),red,Vector3(0,0.46,end*5.25))
 part(model,Vector3(0,0.77,0),Vector3(2.30,0.14,10.48),wood)
 part(model,Vector3(0,3.25,0),Vector3(2.45,0.22,10.65),cream)
 part(model,Vector3(0,3.09,0),Vector3(2.17,0.08,10.38),interior_roof)
 part(model,Vector3(0,3.39,0),Vector3(1.95,0.08,9.8),steel)
 for side in [-1,1]:
  if side<0:
   part(model,Vector3(side*1.16,1.02,0),Vector3(0.10,0.48,10.3),cream)
  else:
   for segment in [[-5.15,-3.3],[-1.9,1.9],[3.3,5.15]]:
    part(model,Vector3(side*1.16,1.02,(segment[0]+segment[1])*0.5),Vector3(0.10,0.48,segment[1]-segment[0]),cream)
  part(model,Vector3(side*1.16,2.93,0),Vector3(0.12,0.46,10.5),cream)
  part(model,Vector3(side*1.075,2.93,0),Vector3(0.025,0.46,10.4),interior_roof)
  for z in [-5.0,-3.5,-1.7,0.0,1.7,3.5,5.0]:
   part(model,Vector3(side*1.16,1.96,z),Vector3(0.11,1.67,0.09),cream)
  # Window panes leave the cabin readable, while the two side doors slide open.
  for z in [-4.25,-2.60,-0.85,0.85,2.60,4.25]:
   if side==1 and (z== -2.60 or z==2.60): continue
   var pane:=part(model,Vector3(side*1.16,1.985,z),Vector3(0.035,1.44,1.66),glass)
   var g:=pane.material_override.duplicate() as StandardMaterial3D
   g.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
   g.albedo_color.a=0.26
   pane.material_override=g
   windows.append(pane)
  for z in [-2.60,2.60]:
   if side==1:
    var door:=Node3D.new()
    model.add_child(door)
    door.position=Vector3(side*1.17,0,z)
    var leaves:Array=[]
    for leaf_side in [-1,1]:
     var leaf:=Node3D.new()
     door.add_child(leaf)
     leaf.position.z=leaf_side*0.35
     part(leaf,Vector3(0,1.0,0),Vector3(0.12,0.65,0.70),red)
     part(leaf,Vector3(0,2.86,0),Vector3(0.12,0.35,0.70),cream)
     var window:=part(leaf,Vector3(0,1.945,0),Vector3(0.035,1.36,0.66),glass)
     var tint:=window.material_override.duplicate() as StandardMaterial3D
     tint.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
     tint.albedo_color.a=0.25
     window.material_override=tint
     windows.append(window)
     for post in [-0.32,0.32]:
      part(leaf,Vector3(0,1.935,post),Vector3(0.12,1.51,0.055),cream)
     leaves.append(leaf)
    doors.append(door)
    door_leaves.append(leaves)
  for z in [-3.35,-1.2,1.2,3.35]:
   part(model,Vector3(side*0.73,1.13,z),Vector3(0.56,0.13,0.65),wood)
   part(model,Vector3(side*1.0,1.42,z),Vector3(0.10,0.58,0.65),wood)
  for z in [-3.3,3.3]:
   var wheel:=CylinderMesh.new()
   wheel.top_radius=0.35
   wheel.bottom_radius=0.35
   wheel.height=0.15
   wheel.radial_segments=12
   var mesh:=MeshInstance3D.new()
   mesh.mesh=wheel
   mesh.material_override=black
   mesh.position=Vector3(side*1.08,0.35,z)
   mesh.rotation.z=PI*0.5
   model.add_child(mesh)
 for end in [-1,1]:
  part(model,Vector3(0,1.1,end*5.2),Vector3(2.32,0.65,0.18),cream)
  part(model,Vector3(0,2.91,end*5.2),Vector3(2.32,0.45,0.18),cream)
  var front_window:=part(model,Vector3(0,2.035,end*5.2),Vector3(2.05,1.41,0.10),glass)
  var front_tint:=glass.duplicate() as StandardMaterial3D
  front_tint.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
  front_tint.albedo_color.a=0.28
  front_window.material_override=front_tint
  windows.append(front_window)
  part(model,Vector3(0,0.38,end*5.34),Vector3(2.44,0.16,0.20),black)
  for side in [-1,1]:
   part(model,Vector3(side*0.83,1.13,end*5.31),Vector3(0.24,0.18,0.05),mat("#eee8c8"))
 # Rear ladder follows the wagon, including when it moves or overturns.
 for x in [0.48,0.98]:
  part(model,Vector3(x,1.98,5.34),Vector3(0.055,2.85,0.08),steel)
 for i in 9:
  part(model,Vector3(0.73,0.72+float(i)*0.32,5.39),Vector3(0.56,0.055,0.08),steel)
 text_label(model,"3  ПЕРЕБРЯНКА",Vector3(0,2.97,-5.31),PI,38)
 part(model,Vector3(0,3.54,0),Vector3(0.14,0.24,1.8),black)
 pantograph=Node3D.new()
 pantograph.position=Vector3(0,3.54,0)
 model.add_child(pantograph)
 for x in [-0.38,0.38]:
  var lower:=Vector3(x,0.08,0)
  var front:=Vector3(x,0.40,-0.52)
  var back:=Vector3(x,0.40,0.52)
  var upper:=Vector3(x,0.78,0)
  pantograph_bar(pantograph,lower,front,steel)
  pantograph_bar(pantograph,front,upper,steel)
  pantograph_bar(pantograph,upper,back,steel)
  pantograph_bar(pantograph,back,lower,steel)
 part(pantograph,Vector3(0,0.79,0),Vector3(1.22,0.08,0.18),black)
 part(pantograph,Vector3(0,0.85,0),Vector3(1.30,0.045,0.12),steel)
 # Driver's desk and controls remain visible from inside the cab.
 part(model,Vector3(-0.15,1.28,-4.78),Vector3(1.55,0.24,0.48),black)
 part(model,Vector3(-0.42,1.44,-4.69),Vector3(0.52,0.055,0.29),steel)
 for x in [-0.59,-0.42,-0.25]:
  part(model,Vector3(x,1.48,-4.68),Vector3(0.10,0.018,0.11),mat("#d9dec2"))
 part(model,Vector3(0.38,1.46,-4.67),Vector3(0.05,0.27,0.05),black).rotation.z=0.25
 part(model,Vector3(0.40,1.62,-4.67),Vector3(0.12,0.06,0.10),red)
 part(model,Vector3(-0.45,1.13,-4.10),Vector3(0.53,0.12,0.56),wood)
 part(model,Vector3(-0.45,1.41,-3.82),Vector3(0.53,0.58,0.09),wood)
 driver=Person.new()
 driver.appearance=system.city.crowd.random_style()
 model.add_child(driver)
 driver.position=DRIVER_SEAT
 driver.vehicle_pose(1.0,0,0)
 for i in 3:
  var passenger:=Person.new()
  passenger.appearance=system.city.crowd.random_style()
  model.add_child(passenger)
  passenger.position=passenger_seat(i)
  passenger.rotation.y=-PI*0.5 if passenger.position.x<0 else PI*0.5
  pose_passenger(passenger)
  passengers.append(passenger)
 var shadow:=MeshInstance3D.new()
 var block:=BoxMesh.new()
 block.size=Vector3(2.15,2.20,10.15)
 shadow.mesh=block
 shadow.position=Vector3(0,1.52,0)
 shadow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
 model.add_child(shadow)

func add_panel(points:PackedVector3Array, direction:Vector3, paint:Material, center:Vector3) -> void:
 var panel:=CrumplePanel.new()
 model.add_child(panel)
 var finish:=paint.duplicate() as StandardMaterial3D
 finish.cull_mode=BaseMaterial3D.CULL_DISABLED
 panel.build(points,direction,0.38,finish,0.035)
 panel.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 panels.append({"mesh":panel,"center":center,"amount":0.0})

func passenger_seat(index:int) -> Vector3:
 var positions:=[-3.35,-1.2,1.2,3.35]
 return Vector3(-0.68 if index%2==0 else 0.68,0.80,positions[(index/2)%positions.size()])

func pose_passenger(person:Node3D) -> void:
 person.seated_pose()

func seat_near(point:Vector3) -> int:
 var choice:=-1
 var closest:=1.1*1.1
 for i in 8:
  var seat:=passenger_seat(i)
  var d:=Vector2(point.x-seat.x,point.z-seat.z).length_squared()
  if d>=closest:continue
  var occupied:=false
  for passenger in passengers:
   if is_instance_valid(passenger) and passenger.position.distance_squared_to(seat)<0.16:
    occupied=true
    break
  if not occupied:
   choice=i
   closest=d
 return choice

func is_near_door(point:Vector3) -> bool:
 return point.x>0.35 and (absf(point.z-2.6)<0.55 or absf(point.z+2.6)<0.55)

func cabin_point_blocked(point:Vector3) -> bool:
 # Obstacles are evaluated in the moving wagon's local coordinates.
 for side in [-1,1]:
  for z in [-3.35,-1.2,1.2,3.35]:
   if absf(point.x-side*0.73)<0.46 and absf(point.z-z)<0.50:
    return true
 for passenger in passengers:
  if not is_instance_valid(passenger):continue
  var at:Vector3=passenger.position
  if Vector2(point.x-at.x,point.z-at.z).length_squared()<0.42*0.42:
   return true
 if is_instance_valid(driver) and driver.visible and not player_driving:
  if Vector2(point.x-driver.position.x,point.z-driver.position.z).length_squared()<0.42*0.42:
   return true
 return false

func resolve_cabin_motion(from:Vector3, motion:Vector3) -> Vector3:
 var result:=from
 var step_x:=Vector3(clampf(from.x+motion.x,-0.83,0.83),0.84,from.z)
 if not cabin_point_blocked(step_x):result.x=step_x.x
 var step_z:=Vector3(result.x,0.84,clampf(from.z+motion.z,-4.55,4.65))
 if not cabin_point_blocked(step_z):result.z=step_z.z
 result.y=0.84
 return result

func trace_cabin(from:Vector3, to:Vector3) -> Dictionary:
 var nearest:Dictionary={}
 var best:=from.distance_squared_to(to)
 var people:=passengers.duplicate()
 if is_instance_valid(driver) and driver.visible and not driver_dead:people.append(driver)
 for person in people:
  if not is_instance_valid(person):continue
  var hit:Dictionary=person.trace_body(from,to)
  if hit.is_empty():continue
  var distance:float=from.distance_squared_to(hit.position)
  if distance<best:
   best=distance
   hit["collider"]=self
   hit["tram_person"]=person
   nearest=hit
 for pane in windows:
  if not is_instance_valid(pane) or not pane.visible:continue
  var mesh:=pane.mesh as BoxMesh
  var intersection=mesh.get_aabb().intersects_segment(pane.to_local(from),pane.to_local(to))
  if intersection==null:continue
  var hit_position:Vector3=pane.to_global(intersection)
  var distance:=from.distance_squared_to(hit_position)
  if distance<best:
   best=distance
   nearest={"collider":self,"position":hit_position,"tram_window":pane}
 return nearest

func hit_cabin_person(person:Node3D,contact:Dictionary,blade:bool,punch:bool,direction:Vector3,lethal:=false) -> bool:
 if not is_instance_valid(person) or person.get_meta("tram_dead",false):return false
 if not punch:person.add_wound(contact,blade,system.city.player.impact_effects)
 var damage:=20 if punch else (38 if blade else 58)
 if lethal or (not punch and person.critical_hit(contact)):damage=100
 var health:int=maxi(0,int(person.get_meta("tram_health",100))-damage)
 person.set_meta("tram_health",health)
 if health==0:
  person.set_meta("tram_dead",true)
  if person==driver:
   driver_dead=true
   manual_doors_open=doors_open
   pose_dead_driver()
  else:
   make_cabin_ragdoll(person,direction*2.5+Vector3.UP, true)
  system.city.player.offense.emit(person,true)
 else:
  person.action_joint("spine",Vector3(-0.45,0,0),0.8)
 return true

func _physics_process(delta:float) -> void:
 if not system.city.player.active:return
 update_cabin_ragdolls(delta)
 if derailed:return
 var target_speed:=0.0
 if is_instance_valid(boarding_hero):
  target_speed=0.0
 elif player_driving:
  var throttle:=float(Input.is_action_pressed("move_forward"))-float(Input.is_action_pressed("move_back"))
  target_speed=maxf(0.0,throttle*15.0) if not manual_doors_open else 0.0
 elif not driver_dead:
  if dwell>0:
   dwell=maxf(0.0,dwell-delta)
  else:
   target_speed=12.0
   var nearest:=INF
   next_stop=-1
   for i in system.stops.size():
    var gap:=fposmod(system.stops[i]-progress,system.route_length)
    if i!=last_stop and gap<nearest:
     nearest=gap
     next_stop=i
   if nearest<58.0:
    target_speed=minf(target_speed,sqrt(maxf(0.0,nearest)*3.2))
   if nearest<0.7:
    dwell=22.0 if next_stop==system.depot_stop else 7.0
    last_stop=next_stop
    target_speed=0
    alight_passenger()
 # Keep a safe following distance instead of letting two wagons overlap.
 for other in system.trams:
  if other==self or not is_instance_valid(other) or other.derailed:continue
  var offset:Vector3=to_local(other.global_position)
  if offset.z<0 and absf(offset.x)<2.8 and offset.z> -28.0:
   target_speed=minf(target_speed,maxf(0.0,(-offset.z-12.5)*0.8))
 speed=move_toward(speed,target_speed,delta*(2.5 if target_speed<speed else 1.4))
 var open_doors:bool=((manual_doors_open if driver_dead else dwell>0.15) or is_instance_valid(boarding_hero)) and speed<0.7
 if open_doors!=doors_open:
  doors_open=open_doors
  door_audio.play()
  if open_doors:bell_audio.play()
 if open_doors:
  passenger_scan-=delta
  if passenger_scan<=0:
   passenger_scan=0.6
   board_nearby_pedestrian()
 for leaves in door_leaves:
  leaves[0].position.z=move_toward(leaves[0].position.z,-1.04 if open_doors else -0.35,delta*1.0)
  leaves[1].position.z=move_toward(leaves[1].position.z,1.04 if open_doors else 0.35,delta*1.0)
 if speed>0.6:
  if not motor.playing: motor.play()
  motor.pitch_scale=0.65+speed*0.035
 elif motor.playing: motor.stop()
 if speed<0.01:return
 var advance:=speed*delta
 var hero=system.city.player
 if hero.riding_tram!=self and hero.active and not hero.flying:
  var at:=to_local(hero.global_position)
  if absf(at.x)<1.50 and at.y> -1.0 and at.y<2.2 and at.z< -4.7 and at.z> -6.1-advance:
   hero.receive_vehicle_hit(-global_basis.z*speed,speed,self)
 var target:Vector3=system.at(progress+advance)
 var motion:=target-global_position
 var hit:=move_and_collide(motion)
 if hit:
  var other=hit.get_collider()
  if is_instance_valid(other) and other.has_method("receive_vehicle_hit"):
   var tram_velocity:=motion/maxf(delta,0.001)
   var impact:=maxf(0.0,-tram_velocity.dot(hit.get_normal()))
   if other.receive_vehicle_hit(tram_velocity,impact,self):
    if player_driving and other!=system.city.player:
     system.city.player.offense.emit(other,other.dead)
    add_collision_exception_with(other)
    get_tree().create_timer(1.0).timeout.connect(restore_person_collision.bind(other.get_instance_id()))
    move_and_collide(hit.get_remainder())
    progress=fposmod(progress+advance,system.route_length)
    return
  if other and other.has_method("take_car_hit"):
   var normal:Vector3=hit.get_normal()
   var tram_velocity:=motion/maxf(delta,0.001)
   var relative_speed:float=maxf(0.0,-(tram_velocity-other.world_velocity()).dot(normal))
   if relative_speed>2.5:
    other.take_car_hit(other.world_velocity(),tram_velocity,relative_speed, -normal,hit.get_position(),0.9)
    receive_tram_collision(-tram_velocity,relative_speed,hit.get_position())
   if not derailed:
    # A heavy tram nudges a blocking vehicle off the track instead of
    # restarting its crash animation on every frame forever.
    var across:=global_basis.x
    var direction:=signf((other.global_position-global_position).dot(across))
    if direction==0.0:direction=1.0
    var push:=across*direction*delta*2.8
    var pushed:KinematicCollision3D=other.move_and_collide(push,false,0.002)
    if pushed!=null:
     other.move_and_collide(-push,false,0.002)
  speed=0.0
  return
 progress=fposmod(progress+advance,system.route_length)
 rotation.y=rotate_toward(rotation.y,system.heading(progress),delta*1.5)

func restore_person_collision(person_id:int) -> void:
 var person=instance_from_id(person_id)
 if is_instance_valid(person) and person is PhysicsBody3D:
  remove_collision_exception_with(person)

func alight_passenger() -> void:
 if crash_hold>0.0 or passengers.is_empty() or system.city.player.global_position.distance_squared_to(global_position)>70.0*70.0:
  return
 if randf()>0.55:return
 var passenger = passengers.pop_back()
 if not is_instance_valid(passenger): return
 if passenger.get_meta("tram_dead",false):
  passengers.push_front(passenger)
  return
 var crowd=system.city.crowd
 var outside:=to_global(Vector3(2.4,0,2.6))
 var nearest:=-1
 var gap:=INF
 for i in crowd.nodes.size():
  var d:float=crowd.nodes[i].distance_squared_to(outside)
  if d<gap and crowd.links.has(i):
   gap=d
   nearest=i
 if nearest>=0 and gap<45.0*45.0:
  var walker = crowd.spawn_agent(nearest,outside,passenger.appearance.duplicate(true))
  walker.next_node=nearest
  passenger.queue_free()
 else:
  passengers.append(passenger)

func board_nearby_pedestrian() -> void:
 if crash_hold>0.0 or passengers.size()>=6:return
 var crowd=system.city.crowd
 var door_point:=to_global(Vector3(1.9,0,2.6))
 for agent in crowd.agents:
  if agent.dead or agent.is_police or agent.on_shift or agent.calling or agent.detained or agent.fear>0 or agent.has_meta("traveler") or is_instance_valid(agent.workplace) or is_instance_valid(agent.ragdoll):continue
  if agent.global_position.distance_squared_to(door_point)>2.0*2.0:continue
  var person:=Person.new()
  person.appearance=agent.style.duplicate(true)
  model.add_child(person)
  person.global_position=agent.global_position
  person.vehicle_pose(1.0,0,0)
  var seat:=passenger_seat(passengers.size())
  person.rotation.y=-PI*0.5 if seat.x<0 else PI*0.5
  pose_passenger(person)
  var motion:=person.create_tween()
  motion.tween_property(person,"position",seat,0.8)
  passengers.append(person)
  crowd.agents.erase(agent)
  agent.queue_free()
  return

func board_player(walk_in:=false) -> void:
 var hero=system.city.player
 hero.riding_tram=self
 boarding_hero=hero
 hero.tram_board_phase=1
 hero.tram_seated=0
 hero.tram_board_time=0.0
 var local:=to_local(hero.global_position)
 hero.tram_door_z=-2.6 if local.z<0 else 2.6
 hero.tram_path.clear()
 if local.x< -1.25:
  var end:float=-6.1 if local.z<0 else 6.1
  hero.tram_path.append(Vector3(-2.0,0,end))
  hero.tram_path.append(Vector3(2.0,0,end))
 hero.tram_path.append(Vector3(2.0,0,hero.tram_door_z))
 hero.camera_arm.add_excluded_object(get_rid())
 if walk_in:
  hero.tram_board_phase=2
  hero.tram_board_time=0.0
  hero.tram_board_from=local
  hero.tram_seat_position=Vector3(0,0.84,hero.tram_door_z)
  hero.collider.set_deferred("disabled",true)
  hero.velocity=Vector3.ZERO

func exit_player(crash:bool) -> void:
 var hero=system.city.player
 if hero.riding_tram!=self:return
 var walking:bool=hero.tram_board_phase==1
 var cabin:=cabin_body()
 var exit_z:float=hero.tram_local_position.z if hero.tram_board_phase>=3 else hero.tram_door_z
 for i in range(cabin_ragdolls.size()-1,-1,-1):
  if cabin_ragdolls[i].hero:
   var rag=cabin_ragdolls[i].rag
   if is_instance_valid(rag):rag.release()
   cabin_ragdolls.remove_at(i)
 player_cabin_ragdoll=null
 if hero.tram_driver_hands:
  hero.tram_driver_hands=false
  hero.armed_view.set_item(hero.weapon==hero.Weapon.KNIFE,hero.weapon==hero.Weapon.PISTOL,hero.weapon==hero.Weapon.RIFLE)
  hero.reset_weapon_view()
 hero.riding_tram=null
 hero.tram_board_phase=0
 hero.tram_seated=0
 hero.tram_door_cooldown=1.0
 boarding_hero=null
 player_driving=false
 if driver_dead and is_instance_valid(driver):driver.show()
 hero.camera_arm.remove_excluded_object(get_rid())
 if not walking:
  var side:=Vector3(cabin.global_basis.x.x,0,cabin.global_basis.x.z).normalized()
  if side.length_squared()<0.1:side=Vector3.RIGHT
  hero.global_position=cabin.to_global(Vector3(2.0,0.2,clampf(exit_z,-4.5,4.5)))
 hero.collider.set_deferred("disabled",false)
 hero.avatar.show()
 if crash or speed>4:
  hero.velocity=-global_basis.z*speed+global_basis.x*4+Vector3.UP*2
  hero.begin_fall()

func clear_cabin_ragdolls() -> void:
 for entry in cabin_ragdolls:
  if is_instance_valid(entry.rag):entry.rag.release()
 cabin_ragdolls.clear()
 player_cabin_ragdoll=null

func receive_tram_hit(at:Vector3) -> void:
 var local:=cabin_body().to_local(at)
 if local.y>1.24 and local.y<2.80:
  var closest:MeshInstance3D
  var best:=INF
  for pane in windows:
   if not is_instance_valid(pane) or not pane.visible: continue
   var pane_mesh:=pane.mesh as BoxMesh
   var pane_point:=pane.to_local(at)
   if absf(pane_point.x)>pane_mesh.size.x*0.5+0.18 or absf(pane_point.y)>pane_mesh.size.y*0.5+0.12 or absf(pane_point.z)>pane_mesh.size.z*0.5+0.18:
    continue
   var center:=cabin_body().to_local(pane.global_position)
   var distance:=absf(center.z-local.z)+absf(center.x-local.x)*1.3
   if distance<best:
    best=distance
    closest=pane
  if is_instance_valid(closest) and best<2.2:
   shatter_window(closest,at)
 if not derailed and not driver_dead and local.z < -3.2 and local.y>1.0:
  driver_health-=35.0
  if driver_health<=0:
   driver_dead=true
   driver.set_meta("tram_dead",true)
   manual_doors_open=doors_open
   pose_dead_driver()
   system.city.police.show_notice("Водитель трамвая убит")

func play_effect(stream:AudioStream,at:Vector3,volume:float = -3.0) -> void:
 var voice:=AudioStreamPlayer3D.new()
 if AudioServer.get_bus_index("Voices") >= 0:voice.bus="Voices"
 voice.stream=stream
 voice.max_distance=65
 voice.unit_size=8
 voice.volume_db=volume
 get_parent().add_child(voice)
 voice.global_position=at
 voice.finished.connect(voice.queue_free)
 voice.play()

func shatter_window(pane:MeshInstance3D, at:Vector3) -> void:
 pane.hide()
 play_effect(preload("res://audio/car/glass.res"),at)
 var shards:=CPUParticles3D.new()
 shards.emitting=false
 shards.one_shot=true
 shards.amount=18
 shards.lifetime=0.7
 shards.explosiveness=1.0
 shards.direction=Vector3.UP
 shards.spread=75
 shards.gravity=Vector3.DOWN*10
 shards.initial_velocity_min=1.0
 shards.initial_velocity_max=4.0
 var glass:=BoxMesh.new()
 glass.size=Vector3(0.04,0.07,0.014)
 glass.material=mat("#b9d1d1",0.2)
 shards.mesh=glass
 get_parent().add_child(shards)
 shards.global_position=at
 shards.finished.connect(shards.queue_free)
 shards.emitting=true

func receive_tram_collision(velocity:Vector3,impact:float,contact:Vector3) -> void:
 if derailed or impact<3.0:return
 damage+=impact
 var local:=to_local(contact)
 var closest:Dictionary={}
 var best:=INF
 for entry in panels:
  var dist:float=(entry.center as Vector3).distance_squared_to(Vector3(local.x,0.46,local.z))
  if dist<best:
   best=dist
   closest=entry
 if not closest.is_empty():
  closest.amount=clampf(float(closest.amount)+impact/18.0,0.0,1.0)
  closest.mesh.crumple(closest.amount)
 play_effect(preload("res://audio/car/metal.res"),contact,-2.0)
 if impact>=9.0:
  start_cabin_crash(velocity,impact)
 if impact>23.0:
  derail(velocity,impact)

func cabin_body() -> Node3D:
 return wreck if derailed and is_instance_valid(wreck) else self

func pose_dead_driver() -> void:
 if not is_instance_valid(driver):return
 driver.vehicle_pose(1.0,0.0,0.0)
 driver.action_joint("spine",Vector3(-1.03,0.0,-0.06),1.0)
 driver.action_joint("neck",Vector3(-0.20,0.0,0.0),1.0)

func has_cabin_ragdoll(person:Node3D) -> bool:
 for entry in cabin_ragdolls:
  if entry.person==person:return true
 return false

func make_cabin_ragdoll(person:Node3D,launch:Vector3,dead:bool) -> void:
 if not is_instance_valid(person) or has_cabin_ragdoll(person):return
 var rag:=Ragdoll.new()
 system.city.add_child(rag)
 rag.start(person.skeleton,launch,false)
 for limb in rag.bodies:
  limb.add_collision_exception_with(self)
  if is_instance_valid(wreck):limb.add_collision_exception_with(wreck)
 var hero=system.city.player
 cabin_ragdolls.append({"person":person,"rag":rag,"hero":person==hero.avatar,"dead":dead})
 if person==hero.avatar:player_cabin_ragdoll=rag

func push_dead_driver() -> void:
 if not driver_dead or driver_pushed or not is_instance_valid(driver):return
 driver_pushed=true
 driver.show()
 make_cabin_ragdoll(driver,global_basis.x*2.6-global_basis.z*0.8+Vector3.UP*0.8,true)

func start_cabin_crash(velocity:Vector3,impact:float) -> void:
 crash_hold=maxf(crash_hold,5.0)
 var launch:=velocity.limit_length(12.0)*0.38+Vector3.UP*2.0
 var riders:Array=[]
 for person in passengers:
  if is_instance_valid(person):riders.append(person)
 if is_instance_valid(driver) and not driver_pushed and not player_driving:riders.append(driver)
 var hero=system.city.player
 if hero.riding_tram==self and hero.tram_board_phase>=2:
  riders.append(hero.avatar)
  hero.tram_board_phase=4
  hero.tram_seated=0
  player_driving=false
 for person in riders:
  make_cabin_ragdoll(person,launch,bool(person.get_meta("tram_dead",false)))

func update_cabin_ragdolls(delta:float) -> void:
 if cabin_ragdolls.is_empty():return
 crash_hold=maxf(0.0,crash_hold-delta)
 var vehicle:=cabin_body()
 var base_velocity:Vector3=wreck.linear_velocity if derailed and is_instance_valid(wreck) else -global_basis.z*speed
 for i in range(cabin_ragdolls.size()-1,-1,-1):
  var entry=cabin_ragdolls[i]
  var rag=entry.rag
  if not is_instance_valid(rag):
   cabin_ragdolls.remove_at(i)
   continue
  if not is_instance_valid(entry.person) or not is_instance_valid(rag.skeleton):
   rag.release()
   cabin_ragdolls.remove_at(i)
   continue
  for limb in rag.bodies:
   if not is_instance_valid(limb):continue
   var local:Vector3=vehicle.to_local(limb.global_position)
   var limited:=Vector3(clampf(local.x,-0.94,0.94),clampf(local.y,0.84,2.97),clampf(local.z,-4.95,4.95))
   if local.distance_squared_to(limited)>0.00001:
    limb.global_position=vehicle.to_global(limited)
    limb.linear_velocity=base_velocity+(limb.linear_velocity-base_velocity)*0.45
  rag.follow_skeleton(delta)
 if crash_hold>0.0:return
 var hero=system.city.player
 for i in range(cabin_ragdolls.size()-1,-1,-1):
  var entry=cabin_ragdolls[i]
  var rag=entry.rag
  var person=entry.person
  if not is_instance_valid(rag):continue
  if entry.get("dead",false):continue
  if entry.hero:
   if hero.riding_tram==self:
    var local:Vector3=vehicle.to_local(rag.center())
    hero.tram_local_position=Vector3(clampf(local.x,-0.7,0.7),0.84,clampf(local.z,-4.5,4.5))
    hero.tram_board_phase=3
    hero.tram_seated=0
  elif is_instance_valid(person):
   if derailed:
    evacuate_passenger(person,vehicle)
   elif person==driver:
    person.position=DRIVER_SEAT
    person.vehicle_pose(1.0,0.0,0.0)
   else:
    var seat:=passenger_seat(maxi(0,passengers.find(person)))
    person.position=seat
    pose_passenger(person)
  rag.release()
  cabin_ragdolls.remove_at(i)
 player_cabin_ragdoll=null

func evacuate_passenger(person:Node3D, vehicle:Node3D) -> void:
 var origin:=vehicle.global_position
 var side:=Vector3(vehicle.global_basis.x.x,0,vehicle.global_basis.x.z).normalized()
 if side.length_squared()<0.1:side=Vector3.RIGHT
 var outside:=origin+side*randf_range(2.5,3.8)+Vector3(randf_range(-1,1),2.0,randf_range(-2,2))
 var ray:=PhysicsRayQueryParameters3D.create(outside,outside-Vector3.UP*8.0,1,[vehicle.get_rid()])
 var floor:=get_world_3d().direct_space_state.intersect_ray(ray)
 if not floor.is_empty():outside=floor.position+Vector3.UP*0.05
 var crowd=system.city.crowd
 var closest:=-1
 var best:=INF
 var sector:Vector2i=crowd.sector_of(outside)
 for x in range(-1,2):
  for z in range(-1,2):
   for id in crowd.sectors.get(sector+Vector2i(x,z),[]):
    var gap:float=crowd.nodes[id].distance_squared_to(outside)
    if gap<best:
     best=gap
     closest=id
 var walker=crowd.spawn_agent(closest,outside,person.appearance.duplicate(true))
 walker.set_meta("tram_evac_until",Time.get_ticks_msec()+18000)
 walker.panic_from(origin,0.3)
 passengers.erase(person)
 if person==driver:driver=null
 person.queue_free()

func derail(velocity:Vector3,impact:float) -> void:
 if derailed:return
 derailed=true
 motor.stop()
 collision_layer=0
 collision_mask=0
 wreck=RigidBody3D.new()
 wreck.set_meta("tram_owner",self)
 wreck.mass=14000.0
 wreck.collision_layer=8
 wreck.collision_mask=1|8|16|32
 var shape:=BoxShape3D.new()
 shape.size=Vector3(2.4,3.0,10.4)
 var collider:=CollisionShape3D.new()
 collider.shape=shape
 collider.position=Vector3(0,1.80,0)
 wreck.add_child(collider)
 get_parent().add_child(wreck)
 wreck.global_transform=global_transform
 for entry in cabin_ragdolls:
  for limb in entry.rag.bodies:limb.add_collision_exception_with(wreck)
 model.reparent(wreck,true)
 wreck.linear_velocity=velocity*0.22+Vector3.UP*1.3
 wreck.angular_velocity=Vector3(0,0,clampf(impact*0.05,1.2,2.5)*signf(velocity.dot(global_basis.x)))
