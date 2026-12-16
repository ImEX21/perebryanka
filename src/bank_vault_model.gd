extends "res://civic_building.gd"

const Parts = preload("res://civic_building.gd")
const Drill = preload("res://vault_drill.gd")
const INK := "#183846"
const DARK := "#102630"
const STEEL := "#536b75"
const PLATE := "#93a5a9"
const BRASS := "#e6bd77"
const GREEN := "#146656"
const IVORY := "#fff1c8"
const LAMP := "#fffad8"
const GOLD := "#ffbb33"
const CLOSED := "ЗАКРЫТО"
const SHUTTER_Y := 1.16

var door: Parts
var room: Parts
var gate: Parts
var status: Label3D
var drill: Drill
var last_second := -1
var box_spots := PackedVector2Array()
var bar_spots := PackedVector2Array()
var shutters: Array[Node3D] = []
var bars: Array[Node3D] = []
var animations: Array[Tween] = []

# A moving assembly owns both the batched decorative mesh and its solid body.
func assembly(host: Node3D, label: String) -> Parts:
	var group := Parts.new()
	group.name = label
	host.add_child(group)
	group.walls = StaticBody3D.new()
	group.add_child(group.walls)
	return group

func build() -> void:
	walls = StaticBody3D.new()
	add_child(walls)
	door = assembly(self,"VaultDoor")
	room = assembly(self,"DepositRoom")
	gate = assembly(room,"ReserveGate")
	build_front()
	build_lockers()
	build_reserve()
	for set_of_parts in [self,room]:
		var light: StandardMaterial3D = set_of_parts.palette[LAMP]
		light.emission_enabled = true
		light.emission = Color("#d6cdb1")
	for group in [self,door,room,gate]:
		group.batch_fixed_parts()
	room.hide()

func build_front() -> void:
	# Two layers form the pocket that the complete door slides into.
	part(Vector3(2.77,2.55,-6.02),Vector3(0.36,5.1,4.84),INK,true)
	part(Vector3(2.43,2.55,-3.3),Vector3(0.14,5.1,1.10),INK,true)
	part(Vector3(6.84,4.15,-3.30),Vector3(8.92,1.82,1.26),INK,true)
	for x in [3.99,9.90]:
		for z in [-2.80,-3.85]:
			part(Vector3(x,1.63,z),Vector3(3.12 if x<5 else 2.80,3.26,0.22),INK,true)
		part(Vector3(x,1.63,-2.678),Vector3(2.72,2.95,0.06),DARK)
		for j in 9:
			part(Vector3(x-1.20+0.3*j,1.63,-2.64),Vector3(0.036,2.90,0.056),STEEL)
	for x in [5.47,8.55]:
		part(Vector3(x,1.65,-2.64),Vector3(0.16,3.27,0.1),BRASS)
		part(Vector3(x,1.60,-3.33),Vector3(0.11,3.18,0.89),STEEL)
	part(Vector3(7.02,3.28,-2.63),Vector3(3.24,0.10,0.10),BRASS)
	part(Vector3(7.02,3.87,-2.65),Vector3(4.14,0.77,0.10),DARK)
	title(Vector3(7.02,3.87,-2.59),"Х Р А Н И Л И Щ Е",0.0065)
	part(Vector3(7.02,3.19,-3.24),Vector3(2.78,0.06,0.11),LAMP)
	part(Vector3(4.28,1.49,-2.58),Vector3(1.13,0.62,0.12),STEEL)
	part(Vector3(4.28,1.49,-2.50),Vector3(1.01,0.50,0.05),DARK)
	title(Vector3(4.28,1.41,-2.465),CLOSED,0.0026)
	status = get_child(-1) as Label3D
	status.modulate = Color("#ff8164")
	title(Vector3(4.28,1.59,-2.465),"ФОРУМ  /  01",0.0016)
	door.part(Vector3(7.04,1.63,-3.58),Vector3(3.0,3.22,0.27),STEEL,true)
	door.part(Vector3(7.04,1.63,-3.428),Vector3(2.84,3.04,0.045),INK)
	for i in 3:
		var ring := MeshInstance3D.new()
		var disc := CylinderMesh.new()
		disc.top_radius = [1.32,1.19,1.14][i]
		disc.bottom_radius = disc.top_radius
		disc.height = 0.085
		ring.mesh = disc
		ring.material_override = palette[[STEEL,BRASS,DARK][i]]
		door.add_child(ring)
		ring.rotation.x = PI/2.0
		ring.position = Vector3(7.04,1.63,-3.37+i*0.078)
	for i in 20:
		var a := TAU*i/20.0
		door.part(Vector3(7.04+cos(a)*1.25,1.63+sin(a)*1.25,-3.312),Vector3(0.065,0.065,0.05),PLATE).rotation.z = a
	for i in 4:
		door.part(Vector3(7.04,1.63,-3.092),Vector3(1.36,0.065,0.12),BRASS).rotation.z = i*PI/4
	door.part(Vector3(7.04,1.63,-3.045),Vector3(0.33,0.33,0.15),PLATE)
	for x in [5.77,8.31]:
		for y in [0.42,2.82]:
			door.part(Vector3(x,y,-3.31),Vector3(0.24,0.4,0.21),STEEL)

func start_drill() -> void:
	drill = Drill.new()
	drill.hide()
	var mount := Node3D.new()
	add_child(mount)
	mount.position = Vector3(6.60,1.63,-2.48)
	mount.add_child(drill)
	drill.show()
	run_drill(0.0,15)

func run_drill(time: float, seconds: int) -> void:
	drill.animate(time)
	if last_second!=seconds:
		last_second = seconds
		status.text = "БУРЕНИЕ  %02d" % seconds
		status.modulate = Color(BRASS)

func remove_drill() -> void:
	if is_instance_valid(drill):
		drill.hide()
		drill.get_parent().queue_free()
		drill = null
	last_second = -1

func finish_drill() -> void:
	remove_drill()
	room.show()
	status.text = "ОТКРЫТО"
	status.modulate = Color("#76ffc9")

func open_box(index: int) -> void:
	var motion := create_tween().set_trans(Tween.TRANS_SINE)
	motion.tween_property(shutters[index],"position:y",SHUTTER_Y+0.55,0.34)
	animations.append(motion)

func take_bar(index: int, endpoint: Vector3) -> void:
	var bar := bars[index]
	var motion := create_tween().set_trans(Tween.TRANS_SINE)
	motion.tween_property(bar,"position:y",1.33,0.13)
	motion.tween_property(bar,"position",endpoint,0.19)
	motion.tween_callback(bar.hide)
	animations.append(motion)

func reset() -> void:
	remove_drill()
	for motion in animations:
		if motion.is_valid(): motion.kill()
	animations.clear()
	status.text = CLOSED
	status.modulate = Color("#ff8164")
	room.hide()
	gate.position.y = 0
	door.position.x = 0
	for shutter in shutters: shutter.position.y = SHUTTER_Y
	for i in bars.size():
		bars[i].position = Vector3(bar_spots[i].x,1.04,bar_spots[i].y)
		bars[i].show()

func build_lockers() -> void:
	room.part(Vector3(7.13,3.30,-6.1),Vector3(8.35,0.23,4.38),DARK,true)
	room.part(Vector3(7.13,0.047,-6.1),Vector3(8.31,0.011,4.38),STEEL)
	for x in [4.42,6.86,9.7]:
		room.part(Vector3(x,3.17,-6.08),Vector3(0.23,0.06,3.56),LAMP)
	for x in [3.77,8.24,9.05,10.43]:
		room.part(Vector3(x,0.055,-6.1),Vector3(0.04,0.006,4.3),BRASS)
	room.part(Vector3(3.22,1.58,-5.89),Vector3(0.51,3.10,3.84),DARK,true)
	room.part(Vector3(5.77,1.58,-8.04),Vector3(4.55,3.10,0.51),DARK,true)
	for i in 4:
		locker(Vector2(3.48,-4.43-i*0.89),0.94,PI*0.5)
	for i in 4:
		locker(Vector2(4.22+i*1.07,-7.78),1.12,0.0)
	room.part(Vector3(5.77,2.50,-7.716),Vector3(4.43,0.55,0.13),GREEN)
	room.title(Vector3(5.77,2.50,-7.636),"БАНКОВСКИЕ ЯЧЕЙКИ",0.0044)
	room.part(Vector3(3.55,2.50,-5.89),Vector3(0.13,0.55,3.8),GREEN)
	room.title(Vector3(3.63,2.50,-5.89),"Ф О Р У М   /   01 – 04",0.0044,PI*0.5)
	room.part(Vector3(10.03,1.57,-8.17),Vector3(2.56,3.1,0.15),INK)
	room.part(Vector3(10.03,1.55,-8.06),Vector3(2.23,0.70,0.10),DARK)
	room.title(Vector3(10.03,1.55,-8.00),"Au   /   999.9",0.005)

func locker(at: Vector2, width: float, heading: float) -> void:
	box_spots.append(at)
	var basis_local := Basis(Vector3.UP,heading)
	var origin := Vector3(at.x,SHUTTER_Y,at.y)
	for detail in [
		[Vector3(0,-0.65,0.044),Vector3(0.90*width,0.68,0.09),INK],
		[Vector3(0,-0.63,0.104),Vector3(0.39,0.03,0.04),BRASS],
		[Vector3(0,-0.27,0.055),Vector3(0.89*width,0.04,0.14),PLATE],
		[Vector3(0,-0.22,0.02),Vector3(0.73*width,0.045,0.03),GREEN],
		[Vector3(0,0,0.012),Vector3(0.25,0.026,0.018),"#7df6af"],
		[Vector3(0,0.62,0.072),Vector3(0.90*width,0.72,0.15),STEEL],
		[Vector3(0,0.64,0.157),Vector3(0.54*width,0.34,0.03),DARK],
		[Vector3(0,0.91,0.16),Vector3(0.86*width,0.026,0.018),BRASS]
	]:
		var fixed := room.part(origin+basis_local*detail[0],detail[1],detail[2])
		fixed.rotation.y = heading
	room.title(origin+basis_local*Vector3(0,0.64,0.18),"%02d" % box_spots.size(),0.0043,heading)
	var shutter := Node3D.new()
	room.add_child(shutter)
	shutter.position = origin
	shutter.rotation.y = heading
	for detail in [
		[Vector3(0,0,0.044),Vector3(0.88*width,0.51,0.044),PLATE],
		[Vector3(-0.15,0,0.082),Vector3(0.22,0.058,0.06),INK],
		[Vector3(0.22,0,0.082),Vector3(0.11,0.11,0.04),BRASS]
	]:
		room.part(detail[0],detail[1],detail[2]).reparent(shutter,false)
	shutters.append(shutter)

func build_reserve() -> void:
	for z in [-4.47,-7.66]:
		room.part(Vector3(8.62,1.60,z),Vector3(0.16,3.19,1.12),INK,true)
		room.part(Vector3(8.52,1.60,z),Vector3(0.065,2.94,0.87),STEEL)
		for y in [0.26,2.93]:
			room.part(Vector3(8.48,y,z),Vector3(0.06,0.052,0.88),BRASS)
	room.part(Vector3(8.62,2.77,-6.07),Vector3(0.29,0.75,2.15),INK,true)
	room.title(Vector3(8.46,2.75,-6.07),"ЗОЛОТО",0.006,-PI*0.5)
	room.part(Vector3(8.47,1.26,-4.65),Vector3(0.1,0.48,0.33),DARK)
	room.part(Vector3(8.40,1.3,-4.65),Vector3(0.08,0.16,0.16),BRASS)
	gate.part(Vector3(8.62,1.21,-6.06),Vector3(0.14,2.4,2.1),DARK,true).hide()
	for i in 12:
		gate.part(Vector3(8.62,1.21,-5.08-i*0.179),Vector3(0.065,2.37,0.055),PLATE)
	for y in [0.13,1.09,1.34,2.29]:
		gate.part(Vector3(8.62,y,-6.06),Vector3(0.088,0.085,2.08),BRASS)
	for z in [-5.06,-7.07]:
		gate.part(Vector3(8.62,1.21,z),Vector3(0.10,2.4,0.09),STEEL)
	room.part(Vector3(10.98,1.60,-6.06),Vector3(0.08,3.15,4.19),DARK)
	room.part(Vector3(10.73,1.60,-6.06),Vector3(1.11,3.15,4.19),INK,true).hide()
	for y in [0.87,2.05]:
		room.part(Vector3(10.73,y,-6.06),Vector3(1.11,0.12,4.19),DARK)
		room.part(Vector3(10.16,y,-6.06),Vector3(0.04,0.064,4.19),BRASS)
	room.part(Vector3(10.69,1.976,-6.06),Vector3(0.13,0.035,3.82),LAMP)
	for z in [-4.03,-5.05,-6.07,-7.09,-8.11]:
		room.part(Vector3(10.69,1.51,z),Vector3(0.94,3.01,0.085),STEEL)
	for i in 4:
		var z := -4.54-i*1.02
		room.part(Vector3(10.65,0.953,z),Vector3(0.8,0.045,0.8),GREEN)
		room.part(Vector3(10.91,1.50,z),Vector3(0.055,0.90,0.85),INK)
		room.part(Vector3(10.87,1.80,z),Vector3(0.03,0.03,0.6),BRASS)
		room.part(Vector3(10.87,1.21,z),Vector3(0.03,0.03,0.6),BRASS)
		room.part(Vector3(10.71,0.45,z),Vector3(0.93,0.72,0.94),INK)
		room.part(Vector3(10.21,0.45,z),Vector3(0.059,0.041,0.32),BRASS)
		bar_spots.append(Vector2(10.61,z))
		ingot(i,z)

# Four bevelled ingots share a single tapered mesh and finish.
func ingot(index: int, z: float) -> void:
	var bar := MeshInstance3D.new()
	room.add_child(bar)
	bar.position = Vector3(10.61,1.04,z)
	if index==0:
		var shape := CylinderMesh.new()
		shape.radial_segments = 4
		shape.rings = 0
		shape.top_radius = 0.177
		shape.bottom_radius = 0.221
		shape.height = 0.13
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(GOLD)
		material.roughness = 0.28
		material.metallic = 0.34
		material.emission_enabled = true
		material.emission = Color("#492f06")
		shape.material = material
		bar.mesh = shape
	else:
		bar.mesh = bars[0].mesh
	bar.basis = Basis.from_scale(Vector3(1,1,1.81))*Basis(Vector3.UP,PI*0.25)
	var stamp := Label3D.new()
	bar.add_child(stamp)
	stamp.position.y = 0.066
	stamp.basis = bar.basis.inverse()*Basis(Vector3.BACK,Vector3.RIGHT,Vector3.UP)
	stamp.pixel_size = 0.00142
	stamp.font_size = 50
	stamp.text = "Au\n999.9"
	stamp.modulate = Color("#915518")
	stamp.outline_size = 0
	bars.append(bar)
