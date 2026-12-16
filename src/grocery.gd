extends "res://civic_building.gd"

const Walker = preload("res://pedestrian.gd")
const GOODS := preload("res://grocery_shelves.png")
var clerk: Walker
var shoppers: Array[Walker] = []
var law: Node3D
var store_name: String
var tint: String
var till := 0
var robbed := false
var clerk_dead := false
var report_due := false
var reported := false
var customer_dead := false
var customer_shift := false
var handover := -1.0
var shopping: Dictionary = {}
var next_customer := 1.0

func _ready() -> void:
	walls = StaticBody3D.new()
	add_child(walls)
	part(Vector3(0,-0.024,0),Vector3(10,0.10,8),"#b3afa0",true)
	part(Vector3(0,3.08,0),Vector3(10.4,0.22,8.35),"#394641",true)
	part(Vector3(0,1.5,-3.98),Vector3(10,3.0,0.18),"#cfc8b4",true)
	for side in [-1,1]:
		part(Vector3(side*4.9,1.5,0),Vector3(0.2,3.0,8),"#a5aaa0",true)
		part(Vector3(side*3.01,0.45,3.98),Vector3(3.75,0.9,0.20),tint,true)
		var pane := part(Vector3(side*3.01,1.62,3.98),Vector3(3.75,1.47,0.10),"#82a7ac",true)
		glass(pane,0.30)
		part(Vector3(side*3.01,1.61,4.04),Vector3(0.075,1.48,0.06),"#53605b")
	part(Vector3(0,2.71,4.02),Vector3(9.95,0.70,0.22),tint,true)
	title(Vector3(0,2.72,4.145),store_name.to_upper(),0.0085)
	part(Vector3(0,-0.002,6.30),Vector3(3.1,0.05,4.65),"#9a968a")
	part(Vector3(2.83,0.52,-0.40),Vector3(3.17,1.03,0.76),tint,true)
	part(Vector3(2.83,1.07,-0.40),Vector3(3.28,0.1,0.86),"#d2c8ac",true)
	part(Vector3(2.66,1.21,-0.40),Vector3(0.48,0.22,0.35),"#394747")
	title(Vector3(2.8,0.72,0.015),"КАССА",0.005)
	var colors := ["#a3513e","#be9957","#74815b","#929ba5","#b6a688"]
	for row in 3:
		var x := -4.26 + row*1.67
		part(Vector3(x,0.75,-1.6),Vector3(0.74,1.48,2.8),"#655a49",true)
		for tier in 3:
			for item in 5:
				part(Vector3(x+0.43,0.3875+tier*0.44,-2.66+item*0.49),Vector3(0.22,0.29,0.33),colors[(row+tier+item)%colors.size()])
			part(Vector3(x+0.27,0.22+tier*0.44,-1.68),Vector3(0.58,0.045,2.63),"#b7ac93",true)
	var products := StandardMaterial3D.new()
	products.albedo_texture = GOODS
	products.roughness = 0.84
	for row in 3:
		var x := -4.26 + row*1.67
		shelf_face(Vector3(x,0.83,-0.185),Vector2(0.81,1.24),0.0,products)
	part(Vector3(2.25,1.1,-3.74),Vector3(4.53,2.18,0.36),"#46534c",true)
	shelf_face(Vector3(2.25,1.15,-3.55),Vector2(4.36,1.76),0.0,products)
	for k in 4:
		var x := 0.11+k*1.43
		part(Vector3(x,1.14,-3.52),Vector3(0.048,1.93,0.048),"#a9b0a6")
		if k>0:
			part(Vector3(x-0.10,1.05,-3.46),Vector3(0.035,0.32,0.047),"#4a5149")
	part(Vector3(2.25,2.34,-3.71),Vector3(4.55,0.34,0.34),tint)
	title(Vector3(2.25,2.34,-3.525),"МОЛОКО    •    НАПИТКИ",0.0038)
	part(Vector3(-2.45,2.36,-3.845),Vector3(3.89,0.40,0.085),"#786745")
	title(Vector3(-2.45,2.36,-3.79),"ХЛЕБ   И   КРУПЫ",0.0048)
	part(Vector3(2.67,1.41,-0.4),Vector3(0.38,0.26,0.065),"#28342e")
	part(Vector3(2.67,1.42,-0.36),Vector3(0.31,0.14,0.019),"#89977d")
	title(Vector3(2.67,1.42,-0.344),"0,00",0.0016)
	part(Vector3(4.05,0.52,0.012),Vector3(0.52,0.39,0.015),"#e0d5b4")
	title(Vector3(4.05,0.54,0.027),"BYN",0.0029)
	for side in [-1,1]:
		part(Vector3(side*1.10,1.22,3.99),Vector3(0.07,2.44,0.12),"#45564f",true)
	part(Vector3(-1.49,1.65,4.05),Vector3(0.54,0.34,0.028),"#ede8d6")
	title(Vector3(-1.49,1.65,4.07),"8—22",0.0029)
	for x in [-2.4,2.4]:
		part(Vector3(x,2.94,0.35),Vector3(2.5,0.055,0.25),"#f0e9cf")
		var lamp := OmniLight3D.new()
		add_child(lamp)
		lamp.position = Vector3(x,2.65,0)
		lamp.omni_range = 6
		lamp.light_energy = 0.76
	dress_store()

func shelf_face(at: Vector3, dimensions: Vector2, yaw: float, material: Material) -> void:
	var quad := QuadMesh.new()
	quad.size = dimensions
	var face := MeshInstance3D.new()
	face.mesh = quad
	face.material_override = material
	add_child(face)
	face.position = at
	face.rotation.y = yaw

func inside(world: Vector3) -> bool:
	var p := to_local(world)
	return absf(p.x)<4.96 and absf(p.z)<4.2 and p.y > -0.5 and p.y < 3.02

func can_interact() -> bool:
	return is_instance_valid(clerk) and not clerk.dead and not robbed and handover < 0 and inside(law.player.position) and law.player.position.distance_to(clerk.position) < 3.0 and law.player.weapon in [law.player.Weapon.KNIFE,law.player.Weapon.PISTOL,law.player.Weapon.RIFLE] and law.player.owns_weapon(law.player.weapon)

func can_loot_register() -> bool:
	if robbed or till<=0 or not inside(law.player.global_position):return false
	if not clerk_dead and (not is_instance_valid(clerk) or not clerk.dead):return false
	var local:=to_local(law.player.global_position)
	return Vector2(local.x-2.67,local.z-0.18).length()<1.8

func loot_register() -> bool:
	if not can_loot_register():return false
	var amount:=till
	till=0
	robbed=true
	law.player.money+=amount
	law.show_found("%d ₽ из кассы" % amount)
	return true

func threaten() -> bool:
	if not can_interact():
		return false
	handover = 0.0
	clerk.set_meta("hands_up",true)
	law.show_notice("Продавец открывает кассу")
	return true

func update_sale(delta: float) -> void:
	if handover >= 0:
		if not is_instance_valid(clerk) or clerk.dead or not inside(law.player.position) or law.player.weapon not in [law.player.Weapon.KNIFE,law.player.Weapon.PISTOL,law.player.Weapon.RIFLE]:
			handover = -1
			if is_instance_valid(clerk):
				clerk.remove_meta("hands_up")
			return
		handover += delta
		if handover >= 1.15:
			law.player.money += till
			law.show_found("%d ₽ из кассы" % till)
			till = 0
			robbed = true
			report_due = true
			handover = -1
	if report_due and not reported and not inside(law.player.position):
		if is_instance_valid(clerk) and not clerk.dead:
			var event := crime_event()
			event.level = 2
			make_call(clerk,event)
		report_due = false

func attack_clerk(source: Node3D) -> void:
	if not is_instance_valid(clerk) or clerk.dead:
		return
	handover = -1
	clerk.remove_meta("hands_up")
	clerk.on_shift = false
	clerk.end_confrontation()
	clerk.threat_actor = source
	clerk.threat = source.global_position
	clerk.threat_response = Walker.Response.FIGHT
	clerk.arms = Walker.Arms.FISTS
	clerk.reaction = Walker.Reaction.TURN
	clerk.reaction_age = 0
	clerk.threatened_for = 18.0

func crime_event() -> Dictionary:
	return {"location":global_position,"culprit":law.player,"vehicle":law.player.car,"outfit":law.player.avatar.appearance.duplicate(true)}

func make_call(witness: Walker, event: Dictionary) -> void:
	if not law.pending.is_empty() and law.pending.culprit == law.player and law.caller != clerk:
		law.pending.level = maxi(int(law.pending.get("level",1)),int(event.get("level",1)))
		law.pending.civil = int(law.pending.get("civil",0))+int(event.get("civil",0))
	else:
		law.clear_report()
		law.pending = event
		law.caller = witness
		law.call_time = 2.35
		witness.call_police(true)
	reported = true

func report_death(event: Dictionary) -> void:
	clerk_dead = true
	report_due = false
	handover = -1
	if law.caller == clerk:
		law.clear_report()
	for witness in shoppers:
		if is_instance_valid(witness) and witness != clerk and not witness.dead and not witness.calling and not is_instance_valid(witness.ragdoll) and inside(witness.global_position):
			if robbed:
				event.level = 2
			make_call(witness,event)
			return


func dress_store() -> void:
	var d := preload("res://room_decor.gd").new(self)
	var accent: String = ["#e6aa50","#ce6743","#77954c"][store_name.length()%3]
	for side in [-1,1]:
		d.box(Vector3(side*4.77,0.61,0),Vector3(0.045,1.18,7.77),tint)
		d.box(Vector3(side*4.76,1.24,0),Vector3(0.065,0.055,7.77),accent)
		d.box(Vector3(side*4.78,2.62,0),Vector3(0.04,0.23,7.78),tint)
		d.box(Vector3(side*4.75,2.48,0),Vector3(0.03,0.035,7.77),accent)
		# Striped awnings and soffit on either side of the entrance.
		for i in 11:
			var x: float = side*(1.31+i*0.333)
			var fabric := tint if i%2==0 else "#f0e2bf"
			d.box(Vector3(x,2.35,4.39),Vector3(0.333,0.06,0.72),fabric,Vector3(0.22,0,0))
			d.box(Vector3(x,2.2,4.73),Vector3(0.333,0.15,0.04),fabric)
	d.box(Vector3(0,0.035,3.38),Vector3(1.95,0.016,0.86),tint)
	for i in 6:
		d.box(Vector3(0,0.045,3.06+i*0.125),Vector3(1.78,0.004,0.018),"#b3b193")
	for i in 3:
		var x := -4.26+i*1.67
		d.box(Vector3(x,1.57,-0.22),Vector3(0.8,0.16,0.085),tint)
		d.caption(Vector3(x,1.57,-0.17),["КРУПЫ","ЧАЙ","БАКАЛЕЯ"][i],0.095)
		for y in [0.22,0.66,1.10]:
			for j in 5:
				d.box(Vector3(x+0.567,y,-2.66+j*0.49),Vector3(0.018,0.058,0.15),"#ffe6a5")
	# Subtle tile joints and wall-mounted service clock.
	for i in 12:
		d.box(Vector3(-4.4+i*0.8,0.0275,0),Vector3(0.009,0.002,7.75),"#938f82")
	for i in 10:
		d.box(Vector3(0,0.028, -3.60+i*0.8),Vector3(9.54,0.002,0.009),"#938f82")
	d.round_piece(Vector3(4.72,1.91,-0.5),Vector3(0.78,0.06,0.78),tint,Vector3(0,0,PI/2))
	d.round_piece(Vector3(4.68,1.91,-0.5),Vector3(0.70,0.03,0.70),"#fff0d6",Vector3(0,0,PI/2))
	d.box(Vector3(4.65,2.0,-0.42),Vector3(0.02,0.26,0.038),tint,Vector3(0.72,0,0))
	d.box(Vector3(4.65,1.91,-0.59),Vector3(0.02,0.034,0.18),tint)
	# Low produce stand along the wall, clear of the route to the till.
	d.box(Vector3(-4.27,0.41,1.84),Vector3(0.85,0.77,2.72),"#895634")
	d.block(Vector3(-4.27,0.51,1.84),Vector3(0.85,0.97,2.72))
	for i in 3:
		var z := 0.96+i*0.88
		d.box(Vector3(-4.27,0.86,z),Vector3(0.82,0.13,0.83),"#ba8851")
		for j in 16:
			d.piece(d.BALL,Vector3(-4.54+0.18*(j%4),0.99,z-0.27+0.18*floorf(j/4.0)),Vector3(0.17,0.16,0.17),Color(["#ca4632","#e99a2e","#92ae3b"][i]))
		d.box(Vector3(-3.85,0.86,z),Vector3(0.035,0.11,0.31),"#f9d689")
	d.caption(Vector3(-4.71,1.92,1.84),"ФРУКТЫ",0.26,PI/2,tint)
	for i in 3:
		d.box(Vector3(2.83,0.19+i*0.08,-0.008),Vector3(3.02,0.025,0.035),accent)
	for i in 2:
		var x := 1.67+i*2.15
		d.lamp(x,-0.40,2.97,2.19,tint)
		d.box(Vector3(x,1.145,-0.4),Vector3(0.64,0.05,0.34),"#a8784f")
		for j in 4:
			d.box(Vector3(x-0.23+j*0.15,1.23,-0.4),Vector3(0.12,0.12,0.25),[accent,tint,"#aa4436","#f1ceb1"][j])
	d.finish()
