extends RefCounted

# Both services use the same short wheelbase. The cab ends before the box body.
static func collision(car) -> void:
	for section in [[Vector3(0,1.565,-0.83),Vector3(1.82,0.83,1.56)],
			[Vector3(0,1.69,1.025),Vector3(1.92,1.10,2.15)]]:
		var part := CollisionShape3D.new()
		part.shape = BoxShape3D.new()
		part.shape.size = section[1]
		part.position = section[0]
		car.add_child(part)

static func pivot(parent:Node3D, at:=Vector3.ZERO) -> Node3D:
	var joint := Node3D.new()
	parent.add_child(joint)
	joint.position = at
	return joint

static func lettering(parent:Node3D, at:Vector3, yaw:float, words:String, color:Color, size:float) -> void:
	var sign := Label3D.new()
	sign.text = words
	sign.font_size = 64
	sign.pixel_size = size
	sign.outline_size = 0
	sign.modulate = color
	sign.position = at
	sign.rotation.y = yaw
	parent.add_child(sign)

static func build(car, trim:Material, chrome:Material, glass:StandardMaterial3D, rubber:Material) -> void:
	var swat: bool = car.style == car.Style.SWAT
	var paint: Material = car.paint
	var steel: Material = car.finish(Color("#1a2934") if swat else Color("#484f52"),0.3,0.51)
	var accent: Material = car.finish(Color("#afc3d1") if swat else Color("#cc2832"))
	var smoked: Material = car.finish(Color("#233b4a"),0.34,0.20)
	var amber: StandardMaterial3D = car.finish(Color("#dd8629"))
	amber.emission_enabled = true
	amber.emission = Color("#ff9e30")
	amber.emission_energy_multiplier = 0.0
	car.nose = pivot(car)
	car.tail = pivot(car)
	car.hood = pivot(car.nose,Vector3(0,1.16,-1.62))
	car.front_bumper = pivot(car.nose,Vector3(0,0.46,-2.16))
	car.trunk_hinge = pivot(car.tail,Vector3(0,2.15,2.08))
	car.box(car,Vector3(0,0.48,0),Vector3(1.38,0.37,4.14),trim)
	car.box(car,Vector3(0,0.735,0),Vector3(1.82,0.18,4.18),paint)
	car.box(car.front_bumper,Vector3.ZERO,Vector3(1.96,0.23,0.20),steel)
	car.box(car.front_bumper,Vector3(0,0,-0.105),Vector3(0.42,0.12,0.02),chrome)
	car.box(car.nose,Vector3(0,0.88,-1.88),Vector3(1.81,0.57,0.47),paint)
	car.box(car.hood,Vector3(0,0,-0.245),Vector3(1.81,0.08,0.51),paint)
	car.box(car.nose,Vector3(0,0.871,-2.124),Vector3(0.98,0.47,0.052),trim)
	for row in 6:
		car.box(car.nose,Vector3(0,0.68+row*0.074,-2.16),Vector3(0.93,0.021,0.022),steel if swat else chrome)
	car.box(car.nose,Vector3(0,0.88,-2.18),Vector3(0.114,0.114,0.02),chrome).rotation.z = PI/4
	if swat:
		car.box(car.front_bumper,Vector3(0,0.59,-0.088),Vector3(1.88,0.069,0.082),steel)
		car.box(car.front_bumper,Vector3(0,0.23,-0.088),Vector3(1.88,0.069,0.082),steel)
	# Dashboard, bulkhead and twin seats are all in the cab's local frame.
	car.box(car,Vector3(0,1.09,-1.455),Vector3(1.74,0.29,0.34),trim)
	car.box(car,Vector3(0,1.43,-0.075),Vector3(1.79,1.11,0.08),steel)
	car.box(car,Vector3(0,1.952,-0.85),Vector3(1.91,0.11,1.66),paint)
	car.box(car,Vector3(0,1.88,-1.653),Vector3(1.88,0.095,0.12),steel)
	var a := Vector3(-0.88,1.18,-1.62)
	var b := Vector3(0.88,1.18,-1.62)
	var c := Vector3(0.88,1.90,-1.57)
	var d := Vector3(-0.88,1.90,-1.57)
	# Armored panes belong to the solid cab. Only ambulance glass is breakable.
	if swat:
		glass.albedo_color = Color(0.10,0.20,0.27,0.65)
		car.pane(car,a,b,c,d,glass)
		car.box(car,Vector3(0,1.50,-1.60),Vector3(0.084,0.72,0.096),steel)
	else:
		car.windshield = car.register_glass("front",car,a,b,c,d,glass)
		car.windshield_remnants = car.windows.front[1]
	car.box(car,Vector3(0,2.04,-1.14),Vector3(1.36,0.075,0.28),steel)
	car.box(car,Vector3(0,2.20,1.02),Vector3(1.96,0.103,2.18),paint)
	car.box(car,Vector3(0,0.8,1.02),Vector3(1.90,0.20,2.12),steel)
	car.box(car,Vector3(0,1.48,0.006),Vector3(1.90,1.37,0.10),paint)
	car.box(car.tail,Vector3(0,0.48,2.135),Vector3(1.94,0.14,0.24),steel)
	car.box(car.tail,Vector3(0,0.33,2.184),Vector3(1.07,0.066,0.20),chrome)
	for side:float in [-1,1]:
		var signal_light := amber.duplicate() as StandardMaterial3D
		car.indicators.append(signal_light)
		var beacon: StandardMaterial3D = car.finish(Color("#218cef") if side<0 or not swat else Color("#e73740"))
		beacon.emission_enabled = true
		beacon.emission = beacon.albedo_color
		car.patrol_lights.append(beacon)
		car.box(car,Vector3(side*0.45,2.138,-1.14),Vector3(0.44,0.134,0.255),beacon)
		car.box(car,Vector3(side*0.81,2.155,2.123),Vector3(0.20,0.106,0.053),beacon)
		car.box(car.nose,Vector3(side*0.702,0.86,-2.134),Vector3(0.37,0.29,0.063),trim)
		car.box(car.nose,Vector3(side*0.687,0.89,-2.171),Vector3(0.281,0.144,0.036),car.head_lights)
		car.box(car.nose,Vector3(side*0.72,0.758,-2.17),Vector3(0.28,0.05,0.04),signal_light)
		if swat:
			car.box(car.front_bumper,Vector3(side*0.50,0.285,-0.09),Vector3(0.091,0.70,0.106),steel)
		car.box(car,Vector3(side*0.88,1.53,-1.603),Vector3(0.094,0.78,0.11),paint)
		car.box(car,Vector3(side*0.43,0.856,-0.66),Vector3(0.57,0.14,0.59),trim)
		car.box(car,Vector3(side*0.43,1.13,-0.375),Vector3(0.56,0.75,0.118),trim)
		car.box(car,Vector3(side*0.90,0.46,0),Vector3(0.26,0.088,1.61),steel)
		for z:float in [-1.27,1.35]:
			car.wheel(Vector3(side*0.84,0.32,z),z<0,rubber,steel if swat else chrome,trim)
			car.wheel_hubs.back().scale = Vector3.ONE*1.10
			car.box(car,Vector3(side*0.89,0.704,z),Vector3(0.22,0.085,0.65),steel)
			for edge:float in [-1,1]:
				car.box(car,Vector3(side*0.89,0.585,z+edge*0.376),Vector3(0.22,0.084,0.29),steel).rotation.x = edge*1.06
		var door := pivot(car,Vector3(side*0.9,0,-1.54))
		if side<0: car.door = door
		else: car.other_door = door
		car.box(door,Vector3(0,0.977,0.735),Vector3(0.068,0.44,1.45),paint)
		car.box(door,Vector3(0,1.53,1.395),Vector3(0.072,0.79,0.16),paint)
		car.box(door,Vector3(side*0.04,1.175,0.69),Vector3(0.032,0.055,1.35),steel)
		var low := Vector3(0,1.18,-0.033)
		var high := Vector3(0,1.18,1.34)
		if swat:
			var pane: MeshInstance3D = car.pane(door,low,high,high+Vector3.UP*0.73,low+Vector3.UP*0.73,glass)
			if side < 0: car.armored_driver_pane = pane
		else: car.register_glass(car.side_key(side)+"_front",door,low,high,high+Vector3.UP*0.73,low+Vector3.UP*0.73,glass)
		car.box(door,Vector3(side*0.05,1.086,1.26),Vector3(0.05,0.046,0.18),trim)
		car.box(door,Vector3(side*0.102,1.29,0.086),Vector3(0.25,0.04,0.046),steel)
		car.box(door,Vector3(side*0.212,1.415,0.086),Vector3(0.153,0.30,0.072),trim)
		car.box(door,Vector3(side*0.212,1.415,0.127),Vector3(0.13,0.27,0.012),chrome)
		car.box(door,Vector3(side*0.038,0.902,0.734),Vector3(0.019,0.097,1.44),accent)
		car.box(car,Vector3(side*0.92,1.46,1.02),Vector3(0.10,1.41,2.14),paint)
		car.box(car,Vector3(side*0.98,0.902,1.026),Vector3(0.025,0.097,2.13),accent)
		car.box(car,Vector3(side*0.98,2.117,1.026),Vector3(0.025,0.065,2.13),steel)
		if swat:
			car.box(car,Vector3(side*0.98,1.46,1.026),Vector3(0.028,0.45,1.97),steel)
			for j in 3:
				car.box(car,Vector3(side*0.982,1.896,0.384+0.64*j),Vector3(0.031,0.19,0.44),steel)
				car.box(car,Vector3(side*1.002,1.896,0.384+0.64*j),Vector3(0.016,0.121,0.365),smoked)
			for j in 8:
				car.box(car,Vector3(side*0.981,1.082,0.117+j*0.256),Vector3(0.03,0.034,0.034),chrome)
		else:
			car.box(car,Vector3(side*0.98,1.87,1.026),Vector3(0.03,0.123,2.13),accent)
			car.box(door,Vector3(side*0.051,0.967,0.826),Vector3(0.03,0.33,0.108),accent)
			car.box(door,Vector3(side*0.051,0.967,0.826),Vector3(0.03,0.108,0.33),accent)
		lettering(car,Vector3(side*1.002,1.455,1.02),side*PI/2,"СПЕЦНАЗ" if swat else "СКОРАЯ", Color.WHITE if swat else Color("#bd2434"),0.0044)
		var rear := pivot(car.trunk_hinge,Vector3(side*0.87,0,0))
		car.set_meta("rear_door_"+("left" if side<0 else "right"),rear)
		car.box(rear,Vector3(-side*0.434,-0.742,0),Vector3(0.85,1.474,0.082),paint)
		car.box(rear,Vector3(-side*0.434,-0.401,0.048),Vector3(0.646,0.492,0.031),steel)
		car.box(rear,Vector3(-side*0.434,-0.401,0.067),Vector3(0.575,0.416,0.018),smoked)
		car.box(rear,Vector3(-side*0.434,-1.248,0.05),Vector3(0.849,0.097,0.03),accent)
		car.box(rear,Vector3(-side*0.746,-0.862,0.066),Vector3(0.05,0.237,0.053),trim)
		if swat:
			lettering(rear,Vector3(-side*0.39,-0.88,0.047),0,"СПЕЦНАЗ" if side<0 else "02",Color.WHITE,0.00142 if side<0 else 0.0033)
		else:
			car.box(rear,Vector3(-side*0.37,-0.89,0.056),Vector3(0.09,0.33,0.022),accent)
			car.box(rear,Vector3(-side*0.37,-0.89,0.056),Vector3(0.33,0.09,0.022),accent)
		for level:float in [-0.29,-1.04]:
			car.box(rear,Vector3(-side*0.03,level,0.063),Vector3(0.13,0.091,0.051),steel)
		car.box(car.tail,Vector3(side*0.914,0.94,2.128),Vector3(0.104,0.257,0.059),car.rear_lights)
		car.box(car.tail,Vector3(side*0.914,1.12,2.128),Vector3(0.104,0.085,0.059),signal_light)
	car.setup_siren()

static func distant(car, body:Material, dark:Material, lights:Material) -> void:
	var stripe: Material = car.finish(Color("#a9bdca") if car.police else Color("#cc2832"))
	car.distance_boxes(body,[
		[Vector3(0,0.87,-0.87),Vector3(1.82,0.61,2.49)],
		[Vector3(0,1.94,-0.84),Vector3(1.88,0.12,1.61)],
		[Vector3(0,1.416,1.025),Vector3(1.94,1.66,2.15)]])
	car.distance_boxes(dark,[
		[Vector3(0,1.52,-0.84),Vector3(1.79,0.75,1.52)],
		[Vector3(0,0.46,-2.16),Vector3(1.96,0.23,0.20)],
		[Vector3(0,0.86,-2.16),Vector3(0.98,0.48,0.12)],
		[Vector3(0,0.46,2.10),Vector3(1.94,0.17,0.21)]])
	for side:float in [-1,1]:
		car.distance_boxes(lights,[[Vector3(side*0.70,0.89,-2.13),Vector3(0.32,0.14,0.063)]])
		car.distance_boxes(stripe,[[Vector3(side*0.98,0.91,0.24),Vector3(0.03,0.12,3.69)]])
		car.distance_boxes(car.finish(Color("#218cef") if side<0 or not car.police else Color("#e73740")),[[Vector3(side*0.45,2.11,-1.14),Vector3(0.48,0.17,0.28)]])
