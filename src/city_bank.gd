extends "res://civic_building.gd"

const BANK_PIN := ["Ф","Форум Банк", Color("#69efbd")]
const SITE := Vector2(-175.5144,268.6442)
const FRONT_YAW := 1.840022
const ATM_PIN := ["$","Банкомат",Color("#9ddca0")]
# World x, z, direction of the street-facing side.
const SITES := [
	Vector3(-510.5654,-155.9991,2.050315), Vector3(-246.7174,-555.1448,1.21844),
	Vector3(125.2854,-747.1021,-1.229896), Vector3(510.8061,-495.0764,-0.501315),
	Vector3(750.7115,-61.15907,1.021132), Vector3(380,240,0.445668),
	Vector3(516.1329,645.7188,-1.143758), Vector3(89.43457,474.0009,-1.102087),
	Vector3(-123.2931,-14.31845,1.988956), Vector3(180,-210,-1.13114),
	Vector3(-584.694,291.5079,-3.12766)
]
const DESKS := [-7.8,-4.2,-0.6]
const GREEN := "#146656"
const INK := "#183846"
const OAK := "#a57150"
const STONE := "#ddd7c8"
const BRASS := "#e6bd77"
const GLASS := "#8bbabc"
var services: Node3D
var hero: CharacterBody3D
var terminals: Array[Node3D] = []
var panel: Control
var vault := preload("res://bank_vault.gd").new()
var atm_grid := {}
var tellers: Array[Node3D] = []
var guests: Array[Node3D] = []
var update_due := 0.0
var walk_index := 0
var wait_time := 0.0
const WALK := [Vector3(0.7,0.07,3.8), Vector3(-4.2,0.07,2.6), Vector3(-4.2,0.07,-0.32), Vector3(-4.2,0.07,2.6), Vector3(0.7,0.07,3.8), Vector3(0.7,0.07,11.0)]

func configure(owner_services: Node3D) -> void:
	services = owner_services
	hero = services.district.player
	position = Vector3(SITE.x,0.03,SITE.y)
	rotation.y = FRONT_YAW
	panel = preload("res://bank_panel.gd").new()
	services.district.hud.add_child(panel)
	services.district.police.booking_started.connect(panel.close_menu)
	for site in SITES:
		var atm := preload("res://bank_atm.gd").new()
		atm.position = Vector3(site.x,0.01,site.y)
		atm.rotation.y = site.z
		services.add_child(atm)
		terminals.append(atm)
		var cell := atm_cell(atm.global_position)
		for x in range(-1,2):
			for z in range(-1,2):
				atm_grid[cell + Vector2i(x,z)] = atm
	walls = StaticBody3D.new()
	add_child(walls)
	build_hall()
	add_child(vault)
	vault.configure(self)
	batch_fixed_parts()

func usable() -> bool:
	return hero.health > 0 and not hero.custody_lock and not hero.flying and hero.car_phase == hero.CarPhase.FOOT and not is_instance_valid(hero.ragdoll) and not is_instance_valid(hero.riding_tram) and not is_instance_valid(hero.piloted_heli)

func at_counter() -> bool:
	if tellers.is_empty(): return false
	var p := to_local(hero.global_position)
	if absf(p.y)>0.8 or p.z < -1.14 or p.z > 0.72: return false
	for i in tellers.size():
		var person = tellers[i]
		if absf(p.x-DESKS[i]) <= 1.45 and is_instance_valid(person) and person.on_shift and not person.dead and not is_instance_valid(person.ragdoll) and person.global_position.distance_squared_to(hero.global_position)<11.0:
			return true
	return false

# All sites are more than three cells apart. Include adjacent cells for edge access.
func atm_cell(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / 16.0), floori(at.z / 16.0))

func near_atm() -> bool:
	var atm: Node3D = atm_grid.get(atm_cell(hero.global_position))
	if not atm or atm.global_position.distance_squared_to(hero.global_position) > 5.3: return false
	var p := atm.to_local(hero.global_position)
	return absf(p.x)<1.02 and absf(p.y)<0.85 and p.z>0.38 and p.z<2.1

func accessible(teller: bool) -> bool:
	return usable() and (at_counter() if teller else near_atm())

func prompt() -> String:
	if not usable(): return ""
	if global_position.distance_squared_to(hero.global_position) < 16*16:
		if at_counter(): return "Обслуживание в банке" if hero.bank_account else "Открыть счёт"
		return vault.prompt()
	return "Банкомат" if near_atm() else ""

func interact() -> bool:
	if not usable(): return false
	var teller := at_counter()
	if not teller and not near_atm(): return vault.interact()
	panel.open_for(self,teller)
	return true

func populate() -> void:
	for i in DESKS.size():
		var employee = services.worker(self,Vector3(DESKS[i],0.05,-2.51),false,{"outfit":0,"jacket":INK,"shirt":"#ebede3","haircut":i,"hair":["#422d27","#ba9064","#292528"][i]})
		employee.set_meta("bank_clerk",i)
		tellers.append(employee)
	var client = services.worker(self,Vector3(-7.8,0.05,-0.44),false)
	client.rotation.y = rotation.y
	guests.append(client)
	var waiting = services.worker(self,Vector3(5.5,0.05,3.16),false)
	waiting.rotation.y = rotation.y
	waiting.set_meta("bank_seated",true)
	guests.append(waiting)
	var visitor = services.worker(self,WALK[0],false)
	visitor.set_meta("bank_visitor",true)
	guests.append(visitor)
	walk_index = 1
	wait_time = 0

func _physics_process(delta: float) -> void:
	if not is_instance_valid(hero): return
	if panel.visible and not accessible(panel.teller): panel.close_menu()
	if not hero.active: return
	update_due -= delta
	if update_due <= 0.0:
		update_due = 0.45
		var distance := hero.global_position.distance_squared_to(global_position)
		vault.visible = distance < 82*82
		if distance < 62*62 and tellers.is_empty():
			populate()
		elif distance > 82*82 and not tellers.is_empty():
			for agent in tellers + guests:
				if is_instance_valid(agent) and agent.on_shift and not agent.dead: services.retire(agent)
			tellers.clear()
			guests.clear()
	if guests.is_empty(): return
	var visitor = guests.back()
	if not is_instance_valid(visitor) or visitor.dead or not visitor.on_shift or is_instance_valid(visitor.ragdoll) or visitor.recovery_age>=0: return
	var target := to_global(WALK[walk_index])
	var moving: bool = visitor.global_position.distance_squared_to(target)>0.07
	visitor.move_body(target,delta,moving,2)
	if moving and visitor.stuck < 3.0: return
	wait_time -= delta
	if wait_time <= 0:
		walk_index = (walk_index+1)%WALK.size()
		wait_time = 8.0 if walk_index in [2,5] else 0.0

func build_hall() -> void:
	part(Vector3(0,-0.05,0),Vector3(23,0.17,17),STONE,true)
	part(Vector3(0,5.25,0),Vector3(23.6,0.35,17.6),INK,true)
	part(Vector3(0,2.52,-8.4),Vector3(23,5.1,0.2),STONE,true)
	# Forecourt and recessed, two-storey windows.
	part(Vector3(0,-0.025,10),Vector3(12,0.08,3.0),"#adafa6")
	part(Vector3(0,-0.042,19.5),Vector3(3.4,0.05,16.0),"#adafa6")
	for side in [-1,1]:
		part(Vector3(side*11.4,2.52,0),Vector3(0.2,5.1,17),STONE,true)
		for bay in 3:
			var x: float = side*(3.45+3.2*bay)
			part(Vector3(x,0.34,8.38),Vector3(3.2,0.65,0.25),INK,true)
			glass(part(Vector3(x,2.31,8.36),Vector3(3.08,3.3,0.09),GLASS,true),0.32)
			part(Vector3(x,3.06,8.49),Vector3(3.2,0.08,0.09),INK)
		for i in 4:
			part(Vector3(side*(1.85+i*3.2),2.02,8.42),Vector3(0.24,4.0,0.48),STONE,true)
		for z in [-6,-1,5]:
			part(Vector3(side*11.16,1.08,z),Vector3(0.27,2.14,1.2),OAK)
			part(Vector3(side*11.13,2.22,z),Vector3(0.34,0.08,1.24),BRASS)
		for z in [-4.6,0.5,5.7]:
			part(Vector3(side*5.15,5.04,z),Vector3(7.7,0.09,0.33),"#fffae5")
		planter(Vector3(side*3.8,0.04,9.64))
		planter(Vector3(side*9.5,0.04,6.45))
	part(Vector3(0,4.56,8.52),Vector3(23.45,1.24,0.51),GREEN,true)
	part(Vector3(0,5.14,8.8),Vector3(23.5,0.065,0.08),BRASS)
	title(Vector3(0,4.59,8.81),"Ф О Р У М    Б А Н К",0.015)
	part(Vector3(0,3.8,9.48),Vector3(7.55,0.18,2.6),INK,true)
	part(Vector3(0,3.69,10.38),Vector3(6.75,0.06,0.18),BRASS)
	part(Vector3(0,0.047,7.28),Vector3(3.5,0.02,2.18),GREEN)
	for x in [-9,-6,-3,0,3,6,9]:
		part(Vector3(x,0.038,0),Vector3(0.024,0.005,16.8),"#aaa897")
	for z in [-6,-3,0,3,6]:
		part(Vector3(0,0.039,z),Vector3(22.8,0.004,0.024),"#aaa897")
	part(Vector3(-4.2,2.5,-8.17),Vector3(13.7,5,0.2),GREEN)
	for i in 13:
		part(Vector3(-10.25+i*1.01,2.52,-8.04),Vector3(0.05,4.92,0.1),INK)
	part(Vector3(-4.2,2.8,-7.95),Vector3(7.5,1.3,0.16),INK)
	title(Vector3(-4.2,2.82,-7.83),"ФОРУМ  /  БАНК",0.012)
	for i in DESKS.size():
		var x: float = DESKS[i]
		part(Vector3(x,0.54,-1.62),Vector3(3.6,1,0.92),OAK,true)
		part(Vector3(x,0.21,-1.14),Vector3(3.56,0.16,0.06),INK)
		part(Vector3(x,1.07,-1.62),Vector3(3.6,0.1,1.11),INK,true)
		part(Vector3(x-0.8,1.39,-1.68),Vector3(0.09,0.54,0.13),INK)
		part(Vector3(x-0.8,1.52,-1.68),Vector3(0.75,0.45,0.07),"#25323a")
		part(Vector3(x,1.133,-2.007),Vector3(0.55,0.025,0.21),"#344b58")
		part(Vector3(x+0.58,1.14,-1.53),Vector3(0.32,0.04,0.41),"#fffae5")
		part(Vector3(x+1.16,1.16,-1.34),Vector3(0.24,0.08,0.32),GREEN)
		part(Vector3(x,0.69,-1.135),Vector3(1.0,0.44,0.07),GREEN)
		title(Vector3(x,0.69,-1.08),"0%d"%(i+1),0.0054)
		for ox in [-1.12,1.12]:
			part(Vector3(x+ox,4.44,-1.59),Vector3(0.03,1.26,0.03),INK)
		part(Vector3(x,3.59,-1.59),Vector3(2.94,0.53,0.14),INK)
		title(Vector3(x,3.59,-1.49),"СЧЕТА  И  КАРТЫ",0.0047)
		part(Vector3(x,0.61,-6.8),Vector3(3.22,1.15,0.8),OAK,true)
		for k in 5:
			part(Vector3(x-1.08+k*0.52,0.81,-6.37),Vector3(0.2,0.048,0.08),BRASS)
	for x in [-9.55,-5.95,-2.35,1.15]:
		part(Vector3(x,1.59,-1.62),Vector3(0.08,0.93,0.95),GREEN)
	for x in [-6.0,6.0]:
		part(Vector3(x,0.25,3.2),Vector3(4.35,0.41,0.89),INK,true)
		part(Vector3(x,0.77,3.62),Vector3(4.35,0.89,0.19),GREEN,true)
		for i in 4:
			part(Vector3(x-1.59+i*1.06,0.48,3.12),Vector3(1.02,0.13,0.75),GREEN)
		part(Vector3(x,0.23,1.49),Vector3(2.1,0.38,0.68),OAK,true)
		part(Vector3(x-0.51,0.45,1.48),Vector3(0.41,0.06,0.31),STONE)
	planter(Vector3(9.66,0.04,2.2))

func planter(at: Vector3) -> void:
	part(at+Vector3.UP*0.34,Vector3(0.88,0.68,0.88),INK,true)
	part(at+Vector3.UP*0.65,Vector3(0.93,0.08,0.93),BRASS)
	for i in 7:
		var leaf := part(at+Vector3.UP*(1.0+0.12*(i%3)),Vector3(0.31,1.05,0.19),GREEN if i%2 else "#598459")
		leaf.rotation = Vector3(i*0.115,i*2.4,0.26)

