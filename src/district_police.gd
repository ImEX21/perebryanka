extends Node3D

signal booking_started
signal gameplay_notice(text: String, found: bool)
signal medical_called(location: Vector3)

const Car = preload("res://sedan.gd")
const Walker = preload("res://pedestrian.gd")
const Station = preload("res://police_station.gd")
const Traffic = preload("res://vehicle_traffic.gd")
const UI = preload("res://city_ui.gd")
const BankCordon = preload("res://bank_cordon.gd")
const REINFORCEMENT_LIMIT := 150
const REINFORCEMENT_DELAY := 30.0
const EVASION_SECONDS := 15.0

enum Status { CLEAR, PURSUIT, WANTED }
var status := Status.CLEAR
var stars := 0
var civilians := 0
var police_losses := 0
var identified := false
var evasion := 0.0
var proximity_check := 0.0
var police_nearby := false
var last_disguise_car: Car
var last_disguise_outfit: Dictionary = {}
var backup_in := 0.0
var death_cleanup: Callable
var search_in := 0.0
var search_at := Vector3.ZERO
var level_stars: WantedStars
var street_context: Callable
var player: CharacterBody3D
var crowd: Node3D
var traffic: Traffic
var station: Station
var curtain: ColorRect
var incident_vignette: ColorRect
var incident_label: Label
var incident_slow := false
var lamp_poses: Dictionary = {}
var lamp_posts := PackedVector3Array()
var posters: Array[Node3D] = []
var portrait_view: SubViewport
var officers: Array[Walker] = []
var caller: Walker
var call_time := 0.0
var pending: Dictionary = {}
var pursuit_car: Car
var npc_suspect: Car
var recorded_car: Car
var recorded_outfit: Dictionary = {}
var incident_at := Vector3.ZERO
var last_seen := Vector3.ZERO
var lost_for := 0.0
var armed_response := false
var dispatch_in := 0.0
var scan_in := 0.0
var sight_in := 0.0
var has_visual := false
var response_active := false
var mall_arrival := 0.0
var mall_dispatch_done := false
var shot_times: Dictionary = {}
var swat_bursts: Dictionary = {}
var grenade_delay := 12.0
var swat_contact_left := 0.0
var pending_throw: Walker
var throw_time := 0.0
var active_grenade: RigidBody3D
var custody_time := 0.0
var booking := false
var reinforcements_left := REINFORCEMENT_LIMIT
var reinforcement_pause := 0.0
var helicopters_sent := 0
var bank_cordon: BankCordon
var bank_waiting := false
var bank_warning := preload("res://bank_warning.gd").new()

func configure(hero: CharacterBody3D, cars: Traffic, pedestrians: Node3D, site: Array) -> void:
	player = hero
	traffic = cars
	crowd = pedestrians
	crowd.actor_left.connect(func(agent: Walker): officers.erase(agent))
	for piece in cars.breakables.pieces:
		if piece.kind == "lamp" and not piece.permanently_removed:
			lamp_posts.append(piece.anchor.origin)
			lamp_poses[piece.anchor.origin] = piece.anchor.basis
	cars.breakables.prop_detached.connect(func(at: Vector3, debris: RigidBody3D):
		var index := lamp_posts.find(at)
		if index >= 0:
			lamp_posts.remove_at(index)
		for board in posters:
			if is_instance_valid(board) and board.get_meta("pole") == at:
				board.reparent(debris,true))
	station = Station.new()
	station.site = Vector3(site[0], site[1], site[2])
	add_child(station)
	build_display()
	player.offense.connect(record_player_offense)
	player.shot_fired.connect(on_player_shot)
	player.hit_by_driver.connect(record_hit_and_run)
	player.vehicle_stolen.connect(record_vehicle_theft)
	traffic.driver_crime.connect(record_player_offense)

var loot_panel: PanelContainer
var loot_label: Label
var effect_label: Label
var displayed_loot := ""
var loot_refresh := 0.0

func update_loot_display(delta: float) -> void:
	var in_game: bool = player.active and not booking
	var show_inventory: bool = in_game and player.weapon_selecting
	loot_panel.visible = show_inventory and not displayed_loot.is_empty()
	effect_label.visible = in_game and not player.drink_left.is_empty()
	if not in_game:
		return
	loot_refresh -= delta / Engine.time_scale
	if loot_refresh > 0.0:
		return
	loot_refresh = 0.10
	if effect_label.visible:
		var active_drinks := PackedStringArray()
		var food := preload("res://food_catalog.gd")
		for id in food.DRINKS:
			if player.drink_active(id):
				active_drinks.append("%s  %d с" % [food.ITEMS[id].label, ceili(player.drink_left[id])])
		effect_label.text = "  ·  ".join(active_drinks)
	if not show_inventory:
		return
	var rows := PackedStringArray()
	var keys := PackedStringArray()
	for key in [["мастер",player.master_keys],["полицейский",player.police_master_keys],["подвал",player.station_basement_keys],["вертолёт",int(player.helicopter_key_owned)],["хранилище банка",int(player.gold_key)]]:
		if key[1] > 0: keys.append("%s ×%d" % key)
	if not keys.is_empty():
		rows.append("Ключи")
		for i in range(0, keys.size(), 2):
			rows.append("  " + keys[i] + ("  ·  "+keys[i+1] if i+1<keys.size() else ""))
	if player.vault_drills > 0: rows.append("Бур ×%d" % player.vault_drills)
	if player.lockpicks > 0: rows.append("Отмычки ×%d" % player.lockpicks)
	if player.gold_bars > 0: rows.append("Золотые слитки ×%d" % player.gold_bars)
	if player.seized_drugs > 0: rows.append("Ящики с наркотиками ×%d" % player.seized_drugs)
	if not player.spare_weapons.is_empty():
		rows.append("Лишнее оружие")
		var items: Dictionary = preload("res://weapon_trade.gd").ITEMS
		for id in items:
			var count := int(player.spare_weapons.get(id, 0))
			if count > 0: rows.append("  %s ×%d" % [items[id][0],count])
	var next := "\n".join(rows)
	if displayed_loot != next:
		displayed_loot = next
		loot_label.text = next
		layout_loot_panel.call_deferred()
	loot_panel.visible = not next.is_empty()

class WantedStars extends Control:
	var level := 0
	var lit := true

	func _ready() -> void:
		custom_minimum_size = Vector2(198,40)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func display(value: int, flash: bool) -> void:
		if level == value and lit == flash:
			return
		level = value
		lit = flash
		queue_redraw()

	func _draw() -> void:
		for index in 5:
			var at := Vector2(18+index*39,20)
			var points := PackedVector2Array()
			for i in 10:
				points.append(at+Vector2.from_angle(i*TAU/10-PI/2)*(15.0 if i%2==0 else 6.7))
			var on := index < level
			draw_colored_polygon(points, UI.ALERT if on and lit else Color("#36434fcb"))
			points.append(points[0])
			draw_polyline(points, UI.INK, 3.4, true)
			draw_polyline(points, UI.ALERT if on else UI.MUTED, 1.15, true)

var display_layer := CanvasLayer.new()

func build_display() -> void:
	var layer := display_layer
	layer.layer = 12
	add_child(layer)
	layer.add_child(bank_warning)
	booking_started.connect(bank_warning.stop)
	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(stack)
	stack.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	stack.offset_left = -290
	stack.offset_right = -24
	stack.offset_top = 24
	stack.add_theme_constant_override("separation",7)
	level_stars = WantedStars.new()
	level_stars.size_flags_horizontal = Control.SIZE_SHRINK_END
	stack.add_child(level_stars)
	level_stars.hide()
	effect_label = Label.new()
	effect_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	configure_badge(effect_label,UI.ACCENT)
	stack.add_child(effect_label)
	effect_label.hide()
	loot_panel = PanelContainer.new()
	loot_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	loot_panel.add_theme_stylebox_override("panel", UI.surface(UI.PANEL,UI.LINE,12))
	layer.add_child(loot_panel)
	loot_panel.set_anchors_preset(Control.PRESET_CENTER)
	get_viewport().size_changed.connect(layout_loot_panel)
	layout_loot_panel()
	var inventory := VBoxContainer.new()
	inventory.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inventory.add_theme_constant_override("separation",7)
	loot_panel.add_child(inventory)
	var title := Label.new()
	title.text = "Добыча"
	UI.soft_text(title,17,UI.ACCENT)
	inventory.add_child(title)
	loot_label = Label.new()
	loot_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UI.soft_text(loot_label,15)
	inventory.add_child(loot_label)
	loot_panel.hide()
	incident_vignette=ColorRect.new()
	layer.add_child(incident_vignette)
	incident_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	incident_vignette.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var shader:=Shader.new()
	shader.code="shader_type canvas_item; void fragment(){ vec2 p=abs(UV-vec2(0.5))*2.0; float edge=smoothstep(0.25,1.15,length(p)); COLOR=vec4(0.0,0.0,0.0,edge*0.9); }"
	var vignette_material:=ShaderMaterial.new()
	vignette_material.shader=shader
	incident_vignette.material=vignette_material
	incident_vignette.modulate.a=0.0
	incident_label=Label.new()
	layer.add_child(incident_label)
	incident_label.set_anchors_preset(Control.PRESET_CENTER)
	incident_label.offset_left=-360
	incident_label.offset_right=360
	incident_label.offset_top=-55
	incident_label.offset_bottom=55
	incident_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	incident_label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	incident_label.add_theme_font_size_override("font_size",64)
	incident_label.add_theme_constant_override("outline_size",8)
	incident_label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	incident_label.modulate.a=0.0
	curtain = ColorRect.new()
	layer.add_child(curtain)
	curtain.color = Color(0, 0, 0, 0)
	curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE

func layout_loot_panel() -> void:
	var visible_size := get_viewport().get_visible_rect().size
	var wheel_scale := UI.wheel_scale(visible_size)
	var right := minf(visible_size.x*0.5-15.0,420.0)
	var left := maxf(160.0*wheel_scale+12.0,right-212.0)
	loot_panel.offset_left = minf(left,right-117.0)
	loot_panel.offset_right = right
	loot_panel.offset_top = -128
	loot_panel.offset_bottom = -128

func configure_badge(label: Label, tint: Color) -> void:
	UI.soft_text(label,15,tint)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_constant_override("outline_size",5)
	label.add_theme_color_override("font_outline_color",UI.INK)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		return
	if player.active and not booking:
		tick_police(delta)
	if bank_cordon != null and bank_cordon.warning_left > 0.0 and not booking:
		bank_warning.display(bank_cordon.warning_left,BankCordon.WARNING_SECONDS,player.active)
	level_stars.visible = player.active and stars > 0 and not booking
	level_stars.display(stars, fmod(evasion,0.84)<0.42)
	update_loot_display(delta)

func tick_police(delta: float) -> void:
	# Count combat time once per squad, independent of the number of officers.
	if swat_contact_left > 0.0 and can_open_fire():
		grenade_delay = maxf(0.0,grenade_delay-delta)
		swat_contact_left -= delta
	if is_instance_valid(pending_throw):
		throw_time -= delta
		if throw_time < -0.22 or not can_act(pending_throw) or not can_open_fire():
			pending_throw = null
			grenade_delay = 3.0
	update_reinforcement_pause(delta)
	if player.health <= 0:
		begin_death()
		return
	update_report(delta)
	if not is_instance_valid(npc_suspect) or npc_suspect.driver_dead:
		npc_suspect = null
	if bank_cordon != null and hold_bank_entrance(delta):
		# Keep the entrance open during the surrender window.
		if booking or not bank_cordon.engaged: return
	else:
		update_evasion(delta)
	if status in [Status.PURSUIT, Status.WANTED] or is_instance_valid(npc_suspect):
		response_active = true
		update_response(delta)
	elif response_active:
		stop_car_pursuit()

func can_open_fire() -> bool:
	return bank_cordon == null or bank_cordon.engaged

func end_bank_standoff() -> void:
	bank_cordon.engaged = true
	bank_cordon.warning_left = 0.0
	bank_warning.stop()
	backup_in = 0.0

func on_player_shot(origin: Vector3, end: Vector3, target: Node3D) -> void:
	if can_open_fire(): return
	if (target is Walker and target.is_police) or (target is Car and target.police) or (is_instance_valid(target) and target.has_method("receive_helicopter_hit") and target.pursuing):
		end_bank_standoff()
		return
	# A near miss counts, but the segment ends at the first obstruction.
	var path := end-origin
	var length_sq := path.length_squared()
	if length_sq < 0.001: return
	for officer in officers:
		if not can_act(officer): continue
		var offset := officer.global_position + Vector3.UP*1.1 - origin
		var t := offset.dot(path) / length_sq
		if t > 0.0 and t <= 1.0 and (offset-path*t).length_squared() < 1.0:
			end_bank_standoff()
			return

func bank_alarm(bank: Node3D, gold: bool) -> void:
	if booking or player.health <= 0:return
	clear_report()
	start_player_case({"location":player.global_position,"vehicle":player.car,
		"outfit":player.avatar.appearance.duplicate(true),"level":5 if gold else 3},true)
	if bank_cordon == null:
		bank_cordon = BankCordon.new(bank)
	bank_cordon.dispatch_in = 0.0

func hold_bank_entrance(delta: float) -> bool:
	var bank := bank_cordon.bank
	if stars == 0 or not is_instance_valid(bank) or bank.global_position.distance_squared_to(player.global_position)>100*100:
		bank_warning.stop()
		bank_cordon = null
		bank_waiting = false
		return false
	if not bank_cordon.contains(player.global_position):
		if bank_waiting:
			if not bank_cordon.engaged:
				var outside := bank.to_local(player.global_position)
				if outside.z>=8.7 and absf(outside.x)<2.1 and outside.y<3.8:
					begin_booking(true,null)
					return true
				end_bank_standoff()
			backup_in = 1.8
			sight_in = 0.0
			last_seen = player.global_position
		bank_waiting = false
		return false
	if not bank_waiting:
		bank_waiting = true
		backup_in = 3.5
		bank_cordon.regroup_time = 5.0
		status = Status.PURSUIT
		lost_for = 0.0
		custody_time = 0.0
		for unit in bank_cordon.cars:
			if is_instance_valid(unit): unit.pursuit = true
	police_nearby = true
	evasion = 0.0
	last_seen = player.global_position
	if not bank_cordon.engaged:
		if bank_cordon.warning_left > 0.0:
			bank_cordon.warning_left -= delta / Engine.time_scale
			if bank_cordon.warning_left <= 0.00001:
				end_bank_standoff()
		elif not bank_cordon.guards.is_empty() and (bank_cordon.guards.size()>=BankCordon.CAR_COUNT*2 or bank_cordon.deployment_age>=4.5):
			bank_cordon.warning_left = BankCordon.WARNING_SECONDS
			bank_warning.start()
	bank_cordon.update(self,delta)
	return true

func bank_crew_available(size: int) -> bool:
	if reinforcements_left >= size: return true
	# Fixed-size bank crews can leave one or two officers in reserve.
	# Normal patrols are suspended here, so nobody else can exhaust it.
	if reinforcement_pause <= 0.0:
		reinforcement_pause = REINFORCEMENT_DELAY
	return false

func reserve_reinforcements(requested: int) -> int:
	var granted := mini(requested,reinforcements_left)
	reinforcements_left -= granted
	if granted>0 and reinforcements_left==0:
		reinforcement_pause = REINFORCEMENT_DELAY
	return granted

func update_reinforcement_pause(delta: float) -> void:
	if reinforcement_pause<=0.0:return
	reinforcement_pause = maxf(0.0,reinforcement_pause-delta)
	if reinforcement_pause==0.0:
		reinforcements_left = REINFORCEMENT_LIMIT

func record_player_offense(victim: Node3D, fatal: bool) -> void:
	if not is_instance_valid(victim) or booking:
		return
	if fatal and victim is Walker:
		if victim.has_meta("death_recorded"):
			return
		victim.set_meta("death_recorded",true)
	var officer: bool = (victim is Car and victim.police) or victim.get("is_police") == true
	if not fatal and not officer:
		return
	if officer and victim is Walker and not officers.has(victim):
		victim.on_shift = false
		officers.append(victim)
	if officer and not fatal and armed_response and status == Status.PURSUIT:
		return
	var event := {"location": victim.global_position, "culprit": player, "vehicle": player.car,
		"outfit": player.avatar.appearance.duplicate(true), "victim": victim, "civil": int(fatal and not officer), "cop": int(fatal and officer)}
	if victim is Walker and is_instance_valid(victim.workplace) and victim.workplace.has_method("report_death") and victim == victim.workplace.clerk and fatal:
		victim.workplace.report_death(event)
		return
	if officer or police_can_see(victim.global_position, 43.0, victim) and player_seen(49.0):
		if not pending.is_empty() and pending.culprit == player and can_act(caller):
			event.civil += int(pending.get("civil",0))
			event.level = maxi(int(pending.get("level",1)),1)
		clear_report()
		if fatal:
			medical_called.emit(event.location)
		start_player_case(event, officer)
	else:
		if not pending.is_empty() and pending.culprit != player:
			clear_report()
		if not pending.is_empty() and pending.culprit == player and can_act(caller) and caller.position.distance_to(victim.position) < 24.0 and visible_between(caller.position + Vector3.UP, victim.position + Vector3.UP, caller, victim):
			pending.civil = int(pending.get("civil", 0)) + int(event.civil)
		else:
			queue_report(event, victim)

func record_hit_and_run(vehicle: Node3D) -> void:
	if not vehicle is Car or vehicle.police or vehicle.driver_dead or not is_instance_valid(vehicle.ai_driver) \
			or status != Status.CLEAR or is_instance_valid(npc_suspect) or booking:
		return
	var event := {"location": player.global_position, "culprit": vehicle, "vehicle": vehicle}
	if police_can_see(player.global_position, 48.0, player) or police_can_see(vehicle.global_position, 48.0, vehicle):
		start_npc_case(vehicle)
	else:
		queue_report(event, player)

func queue_report(event: Dictionary, victim: Node3D) -> void:
	if not pending.is_empty():
		return
	var at: Vector3 = event.location
	var shortest := 24.0 * 24.0
	var witness: Walker
	for candidate: Walker in crowd.agents:
		if candidate == victim or candidate.dead or candidate.is_police or candidate.detained or candidate.arrived_inside \
				or is_instance_valid(candidate.ragdoll) or candidate.recovery_age >= 0.0:
			continue
		var gap := candidate.position.distance_squared_to(at)
		if gap < shortest and visible_between(candidate.position + Vector3.UP * 1.45, at + Vector3.UP * 0.63, candidate, victim):
			shortest = gap
			witness = candidate
	if not is_instance_valid(witness):
		return
	pending = event
	caller = witness
	call_time = 2.35
	caller.call_police(true)

func update_report(delta: float) -> void:
	if pending.is_empty():
		return
	if not is_instance_valid(caller) or caller.dead or not caller.calling:
		clear_report()
		return
	call_time -= delta
	if call_time > 0.0:
		return
	var event := pending.duplicate()
	if int(event.get("civil",0)) + int(event.get("cop",0)) > 0:
		medical_called.emit(event.location)
	clear_report()
	if event.culprit == player:
		start_player_case(event, false)
	elif is_instance_valid(event.culprit):
		start_npc_case(event.culprit)

func clear_report() -> void:
	if is_instance_valid(caller):
		caller.call_police(false)
	caller = null
	pending.clear()

func start_player_case(event: Dictionary, attack_on_police: bool) -> void:
	incident_at = event.location
	sight_in = 0.0
	last_seen = incident_at
	recorded_car = event.vehicle
	recorded_outfit = event.outfit
	status = Status.PURSUIT
	civilians += int(event.get("civil", 0))
	police_losses += int(event.get("cop", 0))
	var level := 1
	for threshold in [3, 6, 14, 24]:
		if civilians >= threshold:
			level += 1
	if police_losses > 0:
		level = maxi(level, mini(5, 2 + ceili(float(police_losses)/2.0)))
	if int(event.get("civil",0)) == 0 and int(event.get("cop",0)) == 0:
		level = 1
	stars = clampi(maxi(stars, maxi(level, int(event.get("level", 1)))), 1, 5)
	if stars >= 3 and not identified:
		identified = true
		post_wanted_notices()
	evasion = 0.0
	proximity_check = 0.0
	last_disguise_car = player.car
	last_disguise_outfit = recorded_outfit.duplicate(true)
	armed_response = armed_response or attack_on_police
	var incident_victim: Node3D = event.get("victim") if is_instance_valid(event.get("victim")) else null
	for officer: Walker in crowd.agents:
		if officer.is_police and can_act(officer) and not officers.has(officer) and officer.position.distance_squared_to(incident_at)<48*48 and visible_between(officer.position+Vector3.UP*1.5,incident_at+Vector3.UP,officer,incident_victim):
			officer.on_shift = false
			officers.append(officer)
	npc_suspect = null
	lost_for = 0.0
	search_in = 0.0
	custody_time = 0.0
	dispatch_in = 0.0

func start_npc_case(suspect: Car) -> void:
	if not is_instance_valid(suspect) or suspect.driver_dead or status != Status.CLEAR:
		return
	npc_suspect = suspect
	suspect.begin_escape(player.global_position)
	dispatch_in = 0.0
	custody_time = 0.0

func record_vehicle_theft(vehicle: Node3D) -> void:
	if not is_instance_valid(vehicle) or not vehicle.police:
		return
	var event := {"location":player.global_position,"culprit":player,"vehicle":vehicle,"outfit":player.avatar.appearance.duplicate(true),"level":3}
	start_player_case(event,false)

func report_helicopter_theft(vehicle: Node3D) -> void:
	var event := {"location":player.global_position,"culprit":player,"vehicle":null,"outfit":player.avatar.appearance.duplicate(true),"level":5}
	start_player_case(event,false)

func update_evasion(delta: float) -> void:
	if stars <= 0:
		evasion = 0.0
		police_nearby = false
		return
	proximity_check -= delta
	if proximity_check <= 0.0:
		proximity_check = 0.25
		police_nearby = officers_near(player.global_position,75.0)
		for officer in crowd.agents:
			if officer.is_police and can_act(officer) and officer.global_position.distance_squared_to(player.global_position)<75.0*75.0:
				police_nearby = true
				if status==Status.PURSUIT and not officers.has(officer) and visible_between(officer.global_position+Vector3.UP*1.5,player.global_position+Vector3.UP,officer,player.car if is_instance_valid(player.car) else player):
					officer.on_shift=false
					officers.append(officer)
		if not police_nearby:
			for car in traffic.cars:
				if car.patrol_occupied() and car.global_position.distance_squared_to(player.global_position)<75.0*75.0:
					police_nearby = true
					break
		var air = get_parent().get_node_or_null("PoliceAir")
		if is_instance_valid(air) and (air.has_nearby_pursuer(player.global_position,90.0) or air.can_see_player()):
			police_nearby = true
	# One clock drives the HUD and escape, even when a nearby patrol lost sight.
	var elapsed := delta / Engine.time_scale
	var deadline := evasion + elapsed >= EVASION_SECONDS - 0.000001
	if status == Status.PURSUIT:
		if deadline: sight_in = 0.0
		update_identification(delta)
	elif status == Status.WANTED:
		if deadline: scan_in = 0.0
		check_recognition(delta)
	var blinking := status == Status.WANTED or (not police_nearby and not has_visual)
	if not blinking:
		evasion = 0.0
		return
	evasion += elapsed
	if deadline:
		stop_car_pursuit()
		reset_record()

func update_identification(delta: float) -> void:
	if station.vault.inside(player.global_position):
		has_visual=true
		last_seen=player.global_position
		lost_for=0.0
		return
	# Visibility searches can touch every patrol and helicopter. Sample the
	# sight state at 12 Hz while still tracking movement every physics tick.
	sight_in -= delta
	if sight_in <= 0.0:
		sight_in = 0.08
		has_visual = player_seen(100.0)
	if has_visual:
		last_seen = player.global_position
		recorded_car = player.car
		if recorded_outfit != player.avatar.appearance:
			recorded_outfit = player.avatar.appearance.duplicate(true)
		lost_for = 0.0
		return
	lost_for += delta
	var disguise: bool = (is_instance_valid(player.car) and player.car != recorded_car) or player.avatar.appearance != recorded_outfit
	if lost_for >= (3.0 if disguise else 5.0):
		status = Status.WANTED
		custody_time = 0.0
		post_wanted_notices()

func check_recognition(delta: float) -> void:
	scan_in = maxf(0.0, scan_in - delta)
	if scan_in > 0.0:
		return
	scan_in = 0.35
	var same_car: bool = is_instance_valid(recorded_car) and player.car == recorded_car
	var on_foot: bool = not is_instance_valid(player.car) and player.avatar.appearance == recorded_outfit
	var radius := 90.0 if same_car else 60.0 if identified else 45.0 if on_foot else 0.0
	if radius>0.0 and player_seen(radius):
		has_visual = true
		sight_in = 0.0
		status = Status.PURSUIT
		last_seen = player.global_position
		lost_for = 0.0

func update_response(delta: float) -> void:
	var target: Node3D = player if stars > 0 else npc_suspect
	if not is_instance_valid(target):
		return
	if target != player and target.position.distance_squared_to(player.position) > 310.0 * 310.0:
		npc_suspect = null
		return
	var nearby_target := target.global_position
	var destination := last_seen if target == player else nearby_target
	var room:Node3D = get_parent().services.current_room if target==player else null
	if target == player and status == Status.WANTED:
		search_in -= delta
		if search_in<=0:
			search_in = 8.0
			search_at = last_seen
			var candidates: Array = traffic.spawn_grid.get(traffic.population_cell(last_seen)+Vector2i(randi_range(-1,1),randi_range(-1,1)),[])
			if not candidates.is_empty():
				var lane = traffic.lanes[candidates.pick_random()]
				search_at = lane.at(lane.length*0.5)
		destination = search_at
	if is_instance_valid(room):
		# Interior scenes are elsewhere in the world. Pursuers must approach the
		# actual entrance before following the suspect through the portal.
		nearby_target=room.exterior
		destination=room.exterior
	var in_mall: bool = is_instance_valid(room) and room.shopping_center
	if in_mall:
		update_mall_dispatch(room,delta)
	else:
		mall_arrival = 0.0
		mall_dispatch_done = false
	var player_station_local := station.to_local(player.global_position)
	var vault_active: bool = target==player and station.vault.inside(player.global_position)
	var stair_active := target==player and station.stair_zone(player_station_local)
	var station_target := target==player and (vault_active or stair_active or (absf(player_station_local.x)<7.8 and player_station_local.z<6.4 and player_station_local.z> -18.4 and absf(player_station_local.y)<3.5))
	if station_target:
		nearby_target=station.to_global(Vector3(0,0.1,7.6))
		destination=station.to_global(Vector3(0,0.1,19.5))
	elif bank_waiting:
		destination = bank_cordon.bank.to_global(Vector3(0,0.1,17.0))
	var target_vehicle: Car = player.car if target == player else npc_suspect
	var sight_target := target_vehicle if is_instance_valid(target_vehicle) else target
	var slow_target := not is_instance_valid(target_vehicle) or target_vehicle.world_velocity().length() < 4.4
	var known := target != player or station_target or (status == Status.PURSUIT and lost_for < 0.45)
	dispatch_in = maxf(0.0, dispatch_in - delta)
	for i in range(officers.size()-1,-1,-1):
		if not is_instance_valid(officers[i]) or officers[i].dead: officers.remove_at(i)
	if bank_waiting and is_instance_valid(pursuit_car) and not pursuit_car.has_meta("swat_vehicle"):
		pursuit_car.pursuit = false
		pursuit_car.patrol_hold = false
		pursuit_car = null
	if not is_instance_valid(pursuit_car) or not pursuit_car.patrol_occupied() or pursuit_car.stranded:
		pursuit_car = nearest_patrol(destination)
		if not bank_waiting and reinforcements_left>0 and not is_instance_valid(pursuit_car) and dispatch_in == 0.0 and not officers_near(destination, 44.0):
			dispatch_in = 3.1
			traffic.spawn_near(false, true)
	for stuck in traffic.cars:
		if bank_waiting and stuck.police and not stuck.has_meta("swat_vehicle"):
			stuck.pursuit = false
			stuck.patrol_hold = false
			continue
		if stuck.pursuit and stuck.patrol_occupied() and stuck.blocked_chase_time >= 5.0 and absf(stuck.speed)<1.0:
			stuck.patrol_hold = true
			var deployed := traffic.deploy_patrol(stuck)
			if not deployed.is_empty():
				for foot in deployed:
					officers.append(foot)
				stuck.pursuit = false
				stuck.blocked_chase_time = 0.0
				if pursuit_car == stuck:
					pursuit_car = null
	if is_instance_valid(pursuit_car):
		var unit := pursuit_car
		unit.pursuit = true
		unit.set_meta("callout",true)
		if unit.patrol_destination.distance_squared_to(destination) > 17.0 * 17.0:
			unit.next_route = -1
			unit.pursuit_recent.clear()
		unit.patrol_destination = destination
		var ready_to_deploy := known and slow_target and unit.position.distance_to(nearby_target) < (28.0 if station_target else 21.0)
		if bank_waiting:
			ready_to_deploy = bank_cordon.near_perimeter(unit.position)
		elif in_mall:
			ready_to_deploy = unit.position.distance_squared_to(destination) < 38.0*38.0
		elif ready_to_deploy and not station_target:
			ready_to_deploy = visible_between(unit.position + Vector3.UP * 1.18,nearby_target + Vector3.UP,unit,sight_target)
		if ready_to_deploy:
			unit.patrol_hold = true
			if absf(unit.speed) < 1.1:
				for officer in traffic.deploy_patrol(unit):
					officers.append(officer)
				unit.pursuit = false
				pursuit_car = null
		elif unit.patrol_hold and is_instance_valid(unit.ai_driver):
			unit.patrol_hold = false
	if target == player and stars >= 1:
		backup_in -= delta
		if backup_in <= 0:
			backup_in = 1.8
			var responding := 0
			if in_mall:
				for officer in officers:
					if officer.has_meta("pursuit_room") or officer.position.distance_squared_to(destination)<38*38:
						responding += 1
				responding = ceili(responding*0.5)
			if bank_waiting:
				# Count arriving patrols and dismounted pairs, not empty cars or the cordon.
				var on_foot := 0
				for officer in officers:
					if officer not in bank_cordon.guards and officer.position.distance_squared_to(destination)<65*65:
						on_foot += 1
				responding = ceili(on_foot * 0.5)
			for unit in traffic.cars:
				if bank_waiting and (not unit.has_meta("swat_vehicle") or not unit.patrol_occupied()): continue
				if unit.police and not unit.wrecked and unit.position.distance_squared_to(destination)<280*280:
					if unit.patrol_occupied() or (not in_mall and known and slow_target and unit.has_meta("callout") and unit.position.distance_squared_to(destination)<32*32):
						responding += 1
			var patrol_limit: int = 3 if bank_waiting else [0, 2, 3, 5, 7, 9][stars]
			if reinforcements_left>0 and responding < patrol_limit:
				traffic.spawn_near(false, true)
		for extra in traffic.cars:
			if extra == pursuit_car or not extra.patrol_occupied():
				continue
			if bank_waiting and (extra.has_meta("bank_cordon") or not extra.has_meta("swat_vehicle")): continue
			extra.pursuit = true
			extra.set_meta("callout",true)
			if extra.patrol_destination.distance_squared_to(destination)>17*17:
				extra.next_route = -1
				extra.pursuit_recent.clear()
			extra.patrol_destination = destination
			var ready := known and slow_target and extra.position.distance_to(destination) < 19.0
			if in_mall: ready = extra.position.distance_squared_to(destination)<38.0*38.0
			if bank_waiting: ready = bank_cordon.near_perimeter(extra.position)
			if ready:
				extra.patrol_hold = true
				if absf(extra.speed) < 1.1:
					for deployed in traffic.deploy_patrol(extra):
						officers.append(deployed)
					extra.pursuit = false
	var in_reach := false
	var target_shop: Node3D
	var frontage := 4.0
	var half_width := 4.9
	if target==player and not is_instance_valid(room):
		var services = get_parent().services
		var bank: Node3D=services.bank
		var local := bank.to_local(player.global_position)
		if bank_waiting or (absf(local.x)<11.4 and absf(local.z)<8.4 and absf(local.y)<5):
			target_shop=bank
			frontage=8.4
			half_width=11.4
		elif is_instance_valid(services.active_shop):
			target_shop=services.active_shop
		else:
			var shops=get_parent().get_node_or_null("Businesses")
			if shops:
				for place in shops.buildings:
					var here:Vector3=place.to_local(player.global_position)
					if absf(here.x)<4.8 and absf(here.z)<3.9 and absf(here.y)<3:
						target_shop=place
						break
	for officer in officers:
		if not can_act(officer):
			continue
		if bank_waiting and officer in bank_cordon.guards:
			continue
		var officer_in_vault: bool = station.vault.inside(officer.global_position)
		var officer_station_local := station.to_local(officer.global_position)
		var officer_on_stairs := station.stair_zone(officer_station_local)
		if station_target or officer_on_stairs or officer_in_vault:
			officer.speed = 4.55
		if (officer_in_vault or officer_on_stairs) and not (vault_active or stair_active):
			var z := -12.1 if not officer_in_vault else -20.05
			officer.move_body(station.to_global(Vector3(0,0,z)),delta,true)
			continue
		if station_target and not (officer_in_vault or officer_on_stairs):
			if officer_station_local.z>3.9 or absf(officer_station_local.x)>7.8:
				enter_station(officer,officer_station_local,delta)
				continue
			if (vault_active or stair_active) and absf(officer_station_local.x)>0.82:
				var corridor_z := -5.4 if officer_station_local.z>-6.7 else officer_station_local.z
				officer.move_body(station.to_global(Vector3(0,0,corridor_z)),delta,true)
				continue
		if vault_active or stair_active:
			if vault_active and not officer_in_vault:
				officer.move_body(station.to_global(Vector3(0,0,-22.0)),delta,true)
			elif stair_active and officer_in_vault:
				officer.move_body(station.to_global(Vector3(0,0,-20.05)),delta,true)
			elif visible_between(officer.position+Vector3.UP*1.26,player.position+Vector3.UP*1.12,officer,player):
				command_fire(officer,player.global_position,delta)
			else:
				officer.move_body(player.global_position,delta,true)
			continue
		var officer_room:Node3D=officer.get_meta("pursuit_room") if officer.has_meta("pursuit_room") else null
		if is_instance_valid(officer_room) and officer_room!=room:
			var room_exit:Vector3=officer_room.to_global(officer_room.exit_point+Vector3(0,0,-1.3))
			if officer_room.shopping_center and change_mall_floor(officer,officer_room,false,delta): continue
			if officer.global_position.distance_to(room_exit)<2.0:
				cross_room_door(officer,officer_room,false)
			else:
				if officer_room.shopping_center: room_exit = officer_room.gallery_target(officer.global_position,room_exit)
				follow_suspect(officer,room_exit,delta)
			continue
		if is_instance_valid(room) and officer_room!=room:
			if officer.global_position.distance_to(room.exterior)<2.6:
				cross_room_door(officer,room,true)
			else:
				follow_suspect(officer,room.exterior,delta)
			continue
		if in_mall and change_mall_floor(officer,room,room.to_local(player.global_position).y>2.2,delta): continue
		if is_instance_valid(target_shop):
			var local:Vector3=target_shop.to_local(officer.global_position)
			if bank_waiting:
				var waypoint := bank_cordon.approach(local,officer.get_instance_id(),target_shop.to_local(player.global_position))
				if waypoint != Vector3.INF:
					follow_suspect(officer,waypoint,delta)
					continue
			# Walk all the way through the doorway before changing behaviour.
			# Stopping at the front plane leaves the next visitor blocked.
			var in_threshold:=local.z>frontage-1.35 and absf(local.x)<1.65
			if in_threshold or absf(local.z)>frontage or absf(local.x)>half_width:
				var lane_offset := float(officer.get_instance_id()%3-1)*0.43
				var side := 1.0 if local.x>0 else -1.0
				var dest := Vector3(lane_offset,0,frontage+1.4)
				if local.z < -frontage:
					dest = Vector3(side*(half_width+1.45),0,-frontage-1.6)
					if absf(local.x)>half_width+0.9: dest.z=frontage+1.6
				elif local.z < frontage+0.65 and absf(local.x)>half_width:
					dest = Vector3(side*(half_width+1.45),0,frontage+1.6)
				elif (absf(local.x-lane_offset)<0.64 and local.z<frontage+2.55) or (in_threshold and local.z<frontage+0.36):
					dest.z=frontage-2.1
				follow_suspect(officer,target_shop.to_global(dest),delta)
				continue
		if officer.has_meta("entering_shop"):officer.remove_meta("entering_shop")
		var actual_target:Vector3=target.global_position if is_instance_valid(room) or station_target else nearby_target
		var officer_destination:Vector3=actual_target if is_instance_valid(room) or station_target or bank_waiting else destination
		var range_to_target := officer.global_position.distance_to(actual_target)
		if range_to_target > 100.0:
			continue
		if in_mall:
			officer_destination = room.gallery_target(officer.global_position,actual_target)
			if officer_destination!=actual_target and range_to_target>2.35:
				follow_suspect(officer,officer_destination,delta)
				continue
		var may_arrest := known and slow_target and range_to_target < (3.35 if is_instance_valid(target_vehicle) else 2.35)
		if target == player and (player.flying or (not is_instance_valid(player.ragdoll) and player.get_real_velocity().length() > 3.4)):
			may_arrest = false
		if target == player and armed_response and can_open_fire() and known and range_to_target < 23.0 and not is_instance_valid(player.ragdoll) and player.recovery_age < 0.0 and player.health > 0:
			command_fire(officer, actual_target, delta)
			may_arrest = may_arrest and is_instance_valid(player.ragdoll)
		else:
			follow_suspect(officer, officer_destination, delta)
		if may_arrest and visible_between(officer.position + Vector3.UP, actual_target + Vector3.UP, officer, sight_target):
			in_reach = true
	custody_time = custody_time + delta if in_reach else 0.0
	if custody_time >= 0.52:
		begin_booking(target == player, target_vehicle)

func update_mall_dispatch(room: Node3D, delta: float) -> void:
	if mall_dispatch_done: return
	mall_arrival += delta
	if mall_arrival < 4.0: return
	# If traffic cannot reach the plaza, send one foot patrol from the street.
	for unit in officers:
		if can_act(unit) and ((unit.has_meta("pursuit_room") and unit.workplace!=room) or unit.position.distance_squared_to(room.exterior)<15*15):
			mall_dispatch_done = true
			return
	if reinforcements_left <= 0: return
	var space := get_world_3d().direct_space_state
	var outward := Vector3(0.562,0,-0.827)
	var along := outward.cross(Vector3.UP)
	for side:float in [-1,1]:
		var point:Vector3 = room.exterior + outward*9.0 + along*side*3.0 + Vector3.UP*0.08
		if not crowd.can_spawn_at(point,space) or reserve_reinforcements(1)==0: continue
		officers.append(crowd.spawn_agent(-1,point,traffic.officer_style()))
		mall_dispatch_done = true
	mall_arrival = 0.0

func cross_room_door(unit: Walker, room: Node3D, entering: bool) -> void:
	var space := get_world_3d().direct_space_state
	for lane:float in [0,-0.78,0.78]:
		var at:Vector3 = room.to_global(room.exit_point+Vector3(lane,0.10,-1.7))
		if not entering:
			at = room.exterior + (Vector3(0.56,0.12,-0.83) if room.shopping_center else Vector3(0,0.12,1)) + Vector3.RIGHT*lane
		if not crowd.can_spawn_at(at,space): continue
		unit.global_position = at
		unit.velocity = Vector3.ZERO
		unit.walking_detour.clear()
		unit.walk_probe_cooldown = 0.0
		unit.stuck = 0.0
		if entering:
			unit.set_meta("pursuit_room",room)
			unit.rotation.y = room.rotation.y
		else:
			unit.remove_meta("pursuit_room")
		return

func change_mall_floor(unit: Walker, room: Node3D, upper: bool, delta: float) -> bool:
	var local:Vector3 = room.to_local(unit.global_position)
	# Finish the current ride even if the player switches floors or leaves.
	var direction := int(unit.get_meta("mall_crossing",0))
	if direction==0:
		if (local.y>2.2)==upper: return false
		direction = 1 if upper else -1
		var entrance := Vector3(-5.1,0.1,12.0) if upper else Vector3(5.1,4.18,-11.6)
		if local.distance_squared_to(entrance)>0.42:
			follow_suspect(unit,room.gallery_target(unit.global_position,room.to_global(entrance)),delta)
			return true
		unit.set_meta("mall_crossing",direction)
		unit.walking_detour.clear()
	var exit := Vector3(-5.1,4.18,-11.6) if direction>0 else Vector3(5.1,0.1,12.0)
	if (local.z-exit.z)*direction<0.5 and absf(local.y-exit.y)<0.6:
		unit.remove_meta("mall_crossing")
		return true
	unit.speed = 4.1
	unit.move_body(room.to_global(Vector3(exit.x,exit.y,local.z-direction*1.1)),delta,true)
	return true

func enter_station(officer: Walker, local: Vector3, delta: float) -> void:
	var side := -1.0 if local.x<0.0 else 1.0
	var lane := -0.67 if officer.get_instance_id()%2==0 else 0.67
	# Let the units pass each other and step through fallen bodies at this
	# bottleneck. The station walls and any blocking vehicles still collide.
	var original_mask := officer.collision_mask
	officer.collision_mask &= ~(2|4)
	var goal := station.to_global(Vector3(lane,0.10,3.55))
	if absf(local.x)>7.8 and local.z<7.7:
		goal = station.to_global(Vector3(side*9.15,0.10,8.0))
	elif local.z>7.56 or (local.z>6.48 and absf(local.x-lane)>0.42):
		goal = station_approach(officer,local,lane)
	officer.move_body(goal,delta,true)
	officer.collision_mask = original_mask

func station_approach(officer: Walker, local: Vector3, lane: float) -> Vector3:
	var route: PackedVector3Array = officer.get_meta("station_walk",PackedVector3Array())
	if not route.is_empty():
		var offset := officer.global_position-route[0]
		if Vector2(offset.x,offset.z).length_squared()<0.23*0.23:
			route.remove_at(0)
		if officer.stuck>0.45:route.clear()
		officer.set_meta("station_walk",route)
		if not route.is_empty():return route[0]
	var entrance := station.to_global(Vector3(lane,0.1,7.35))
	if crowd.walk_segment_clear(officer,officer.global_position,entrance):return entrance
	if officer.walk_probe_cooldown>0.0:
		officer.walk_probe_cooldown -= get_physics_process_delta_time()
		return entrance
	officer.walk_probe_cooldown = 0.5
	for front_z in [maxf(local.z,11.5),maxf(local.z+0.9,13.3)]:
		for x in [-3.65,3.65,-5.45,5.45,-7.10,7.10]:
			var start := station.to_global(Vector3(local.x,0.1,front_z))
			var corner := station.to_global(Vector3(x,0.1,front_z))
			var side_exit := station.to_global(Vector3(x,0.1,7.55))
			if not crowd.walk_segment_clear(officer,officer.global_position,start):continue
			if not crowd.walk_segment_clear(officer,start,corner):continue
			if not crowd.walk_segment_clear(officer,corner,side_exit):continue
			if not crowd.walk_segment_clear(officer,side_exit,entrance):continue
			route = PackedVector3Array([start,corner,side_exit,entrance])
			if absf(local.z-front_z)<0.23:route.remove_at(0)
			officer.set_meta("station_walk",route)
			officer.stuck = 0.0
			return route[0]
	return entrance

func nearest_patrol(at: Vector3) -> Car:
	var nearest: Car
	var gap := 285.0 * 285.0
	for unit in traffic.cars:
		if not unit.patrol_occupied() or unit.stranded or unit.exploded or is_instance_valid(unit.driver):
			continue
		if bank_waiting and (unit.has_meta("bank_cordon") or not unit.has_meta("swat_vehicle")): continue
		var distance := unit.position.distance_squared_to(at)
		if distance < gap:
			gap = distance
			nearest = unit
	return nearest

func officers_near(at: Vector3, radius: float) -> bool:
	return officers.any(func(unit: Walker) -> bool: return can_act(unit) and unit.position.distance_squared_to(at) < radius * radius)

func can_act(unit: Walker) -> bool:
	return is_instance_valid(unit) and not unit.dead and not is_instance_valid(unit.ragdoll) and unit.recovery_age < 0.0

func follow_suspect(unit: Walker, location: Vector3, delta: float) -> void:
	unit.speed = 4.55
	var next: Vector3 = crowd.walking_target(unit, location, delta)
	if unit.walking_detour.is_empty(): next=crowd.share_path(unit,next,delta)
	unit.move_body(next, delta, unit.position.distance_squared_to(location) > 0.26)

func command_fire(unit: Walker, location: Vector3, delta: float, hold_position := false) -> bool:
	if not can_open_fire(): return false
	var swat := unit.has_meta("swat")
	var id := unit.get_instance_id()
	var from := unit.position + Vector3.UP * 1.26
	if not visible_between(from, location + Vector3.UP * 1.12, unit, player.car if is_instance_valid(player.car) else player):
		if is_instance_valid(unit.counter_item): unit.counter_item.muzzle.hide()
		if swat_bursts.erase(id): shot_times[id] = 0.55
		if pending_throw == unit:
			pending_throw = null
			grenade_delay = 3.0
		if not hold_position: follow_suspect(unit, location, delta)
		return false
	if not is_instance_valid(unit.counter_item) or not unit.counter_item.visible or (swat and not unit.counter_item.rifle.visible):
		if swat:
			BankCordon.draw_rifle(unit)
		else:
			unit.arms = Walker.Arms.PISTOL
			unit.draw_counter_item()
	unit.move_body(unit.position, delta, false)
	var delta_to := location - unit.position
	var heading := atan2(-delta_to.x, -delta_to.z)
	unit.rotation.y = rotate_toward(unit.rotation.y, heading, delta * 8.0)
	var facing := absf(angle_difference(unit.rotation.y, heading)) < 0.18
	if swat:
		BankCordon.pose_rifle(unit)
		swat_contact_left = 0.2
		if facing and grenade_delay <= 0.0 and try_swat_throw(unit,delta_to):
			unit.counter_item.muzzle.hide()
			swat_bursts.erase(id)
			shot_times[id] = 1.1
			return true
	else:
		unit.avatar.action_joint("upper_arm_r", Vector3(1.57, -0.13, 0.07), 0.98)
		unit.avatar.action_joint("forearm_r", Vector3(0.23, -0.10, 0.04), 0.98)
	if not shot_times.has(id): shot_times[id] = randf_range(0.34,1.10) if swat else 0.42
	var clock := float(shot_times[id]) - delta
	if clock <= 0.0 and facing:
		unit.threat_actor = player
		unit.execute_counter(randf() < clampf(0.69 - delta_to.length() * 0.019, 0.22, 0.64))
		if swat:
			var left := int(swat_bursts.get(id,3))-1
			if left > 0:
				swat_bursts[id] = left
				clock = 0.14
			else:
				swat_bursts.erase(id)
				clock = randf_range(1.65,2.50)
		else:
			clock = 1.13 + randf_range(0.0, 0.31)
		unit.counter_item.muzzle.show()
	else:
		unit.counter_item.muzzle.hide()
	shot_times[id] = clock
	return true

func try_swat_throw(unit: Walker, offset: Vector3) -> bool:
	if is_instance_valid(pending_throw) and pending_throw != unit: return false
	if is_instance_valid(active_grenade) or booking or player.health <= 0 or is_instance_valid(player.car): return false
	if offset.length_squared() < 81.0 or offset.length_squared() > 324.0 or absf(offset.y)>2.0: return false
	if not is_instance_valid(pending_throw):
		if swat_bursts.has(unit.get_instance_id()): return false
		pending_throw = unit
		throw_time = 0.5
	var phase := clampf(1.0-throw_time*2.0,0.0,1.0)
	unit.avatar.action_joint("upper_arm_l",Vector3(2.85-phase*1.35,0.08,-0.16),1.0)
	unit.avatar.action_joint("forearm_l",Vector3(1.05*(1.0-phase),0,0),1.0)
	if throw_time > 0.0: return true
	pending_throw = null
	grenade_delay = randf_range(24.0,36.0)
	var grenade := preload("res://frag_grenade.gd").new()
	grenade.police_throw = true
	active_grenade = grenade
	get_parent().add_child(grenade)
	grenade.global_position = unit.global_position + Vector3.UP*1.48 - unit.global_basis.x*0.24
	grenade.add_collision_exception_with(unit)
	grenade.linear_velocity = offset/1.35 + Vector3.UP*5.7
	show_notice("Граната!")
	return true

func player_seen(radius: float) -> bool:
	var air = get_parent().get_node_or_null("PoliceAir")
	if is_instance_valid(air) and air.can_see_player():
		return true
	return not player.flying and police_can_see(player.global_position, radius, player.car if is_instance_valid(player.car) else player)

func police_can_see(at: Vector3, radius: float, body: Node3D) -> bool:
	var length := radius * radius
	for unit in traffic.cars:
		if unit.patrol_occupied() and unit.position.distance_squared_to(at) <= length and visible_between(
				unit.position + Vector3.UP * 1.17, at + Vector3.UP * 1.1, unit, body):
			return true
	for unit: Walker in crowd.agents:
		if unit.is_police and can_act(unit) and unit.position.distance_squared_to(at) <= length and visible_between(
				unit.position + Vector3.UP * 1.54, at + Vector3.UP * 1.10, unit, body):
			return true
	return false

func visible_between(from: Vector3, to: Vector3, observer: Node3D, body: Node3D) -> bool:
	var excluded: Array[RID] = []
	for object in [observer, body]:
		if is_instance_valid(object) and object is CollisionObject3D:
			excluded.append(object.get_rid())
	var ray := PhysicsRayQueryParameters3D.create(from, to, 1 | 8, excluded)
	var space := get_world_3d().direct_space_state
	var hit := space.intersect_ray(ray)
	# Only look at vehicles that actually intersect this ray.
	while observer is Walker and not hit.is_empty():
		var vehicle := hit.collider as Car
		if vehicle == null or not vehicle.police or vehicle.truck or vehicle.global_position.distance_squared_to(from)>=3.0*3.0:
			return false
		excluded.append(vehicle.get_rid())
		ray.exclude = excluded
		hit = space.intersect_ray(ray)
	return hit.is_empty()

func stop_car_pursuit() -> void:
	response_active = false
	if is_instance_valid(pursuit_car):
		pursuit_car.pursuit = false
		pursuit_car.patrol_hold = false
		pursuit_car = null
	for patrol in traffic.cars:
		if patrol.police and patrol.pursuit:
			patrol.pursuit = false
			patrol.patrol_hold = false
	for unit in officers:
		if is_instance_valid(unit) and is_instance_valid(unit.counter_item) and unit.counter_item.visible:
			unit.end_confrontation()

func post_wanted_notices() -> void:
	create_wanted_portrait()
	for poster in posters:
		poster.queue_free()
	posters.clear()
	var candidates: Array[Vector3] = []
	for pole in lamp_posts:
		if pole.distance_squared_to(incident_at) < 106.0 * 106.0:
			candidates.append(pole)
	candidates.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return a.distance_squared_to(incident_at) < b.distance_squared_to(incident_at))
	for pole in candidates:
		if posters.any(func(board: Node3D) -> bool: return board.global_position.distance_squared_to(pole) < 12.0 * 12.0):
			continue
		place_poster(pole)
		if posters.size() == 5:
			break

func create_wanted_portrait() -> Texture2D:
	if is_instance_valid(portrait_view):
		portrait_view.queue_free()
	portrait_view = SubViewport.new()
	portrait_view.size = Vector2i(256, 320)
	portrait_view.own_world_3d = true
	portrait_view.transparent_bg = false
	portrait_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(portrait_view)
	var world := Node3D.new()
	portrait_view.add_child(world)
	var environment := WorldEnvironment.new()
	var settings := Environment.new()
	settings.background_mode = Environment.BG_COLOR
	settings.background_color = Color("#a9b3ae")
	settings.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	settings.ambient_light_color = Color("#ffffff")
	settings.ambient_light_energy = 0.85
	environment.environment = settings
	world.add_child(environment)
	var model := preload("res://teen_character.gd").new()
	world.add_child(model)
	var coat: String = recorded_outfit.get("jacket", "#727981")
	model.materials.shell.set_shader_parameter("color", Color(coat))
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-30, 145, 0)
	light.light_energy = 1.0
	world.add_child(light)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.04
	world.add_child(camera)
	camera.position = Vector3(0, 1.47, -3.0)
	camera.look_at(Vector3(0, 1.47, 0))
	camera.current = true
	return portrait_view.get_texture()

func place_poster(pole: Vector3) -> void:
	if not is_instance_valid(portrait_view):
		create_wanted_portrait()
	var board := Node3D.new()
	add_child(board)
	board.set_meta("pole", pole)
	var pole_basis: Basis = lamp_poses.get(pole, Basis.IDENTITY)
	var toward := atan2(incident_at.x - pole.x, incident_at.z - pole.z)
	var pole_yaw := atan2(pole_basis.z.x, pole_basis.z.z)
	board.rotation.y = pole_yaw + roundf(angle_difference(pole_yaw, toward) / (PI * 0.5)) * PI * 0.5
	board.global_position = pole + Vector3.UP * 1.65 + board.basis.z * 0.083
	var sheet := MeshInstance3D.new()
	var paper_mesh := QuadMesh.new()
	paper_mesh.size = Vector2(0.34, 0.51)
	sheet.mesh = paper_mesh
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Color("#eee5cd")
	paper.roughness = 1.0
	sheet.material_override = paper
	board.add_child(sheet)
	var photo := MeshInstance3D.new()
	var photo_mesh := QuadMesh.new()
	photo_mesh.size = Vector2(0.235, 0.295)
	photo.mesh = photo_mesh
	var finish := StandardMaterial3D.new()
	finish.albedo_texture = portrait_view.get_texture()
	finish.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	photo.material_override = finish
	photo.position = Vector3(0, -0.005, 0.003)
	board.add_child(photo)
	var headline := Label3D.new()
	headline.text = "РОЗЫСК"
	headline.font_size = 64
	headline.pixel_size = 0.0008
	headline.outline_size = 0
	headline.modulate = Color("#24201e")
	headline.position = Vector3(0, 0.199, 0.006)
	board.add_child(headline)
	var footer := Label3D.new()
	footer.text = "МИЛИЦИЯ"
	footer.font_size = 50
	footer.pixel_size = 0.0007
	footer.outline_size = 0
	footer.modulate = Color("#24201e")
	footer.position = Vector3(0, -0.203, 0.006)
	board.add_child(footer)
	posters.append(board)

func begin_death() -> void:
	if booking:
		return
	booking = true
	var lost_cash := int(player.money) >> 1
	player.money -= lost_cash
	booking_started.emit()
	player.custody_lock = true
	begin_incident_effect("МЁРТВ",Color("#d45b53"),1.75)
	var transition := create_tween().set_ignore_time_scale()
	transition.tween_interval(2.35)
	transition.tween_property(curtain,"color:a",1.0,0.6)
	transition.tween_callback(func():
		end_incident_effect()
		stop_car_pursuit()
		clear_report()
		reset_record()
		var medical := get_parent().get_node_or_null("MedicalResponse")
		var respawn: Vector3 = medical.respawn_point() if is_instance_valid(medical) and is_instance_valid(medical.hospital) else player.home
		player.transport_to(respawn,0.0)
		player.health = 100
		if death_cleanup.is_valid():
			death_cleanup.call())
	transition.tween_interval(0.3)
	transition.tween_property(curtain,"color:a",0.0,0.7)
	transition.tween_callback(func():
		player.custody_lock = false
		booking = false
		if lost_cash > 0:
			show_notice("Потеряно наличными  ·  %d ₽" % lost_cash))

func begin_booking(hero_detained: bool, suspect_car: Car) -> void:
	if booking:
		return
	if not hero_detained:
		detain_npc_driver(suspect_car)
		return
	booking = true
	booking_started.emit()
	player.custody_lock = true
	begin_incident_effect("АРЕСТОВАН",Color("#eeeae1"))
	var transition := create_tween().set_ignore_time_scale()
	transition.tween_interval(1.35)
	transition.tween_property(curtain, "color:a", 1.0, 0.55).set_trans(Tween.TRANS_SINE)
	transition.tween_callback(func():
		end_incident_effect()
		complete_booking())
	transition.tween_interval(0.25)
	transition.tween_property(curtain, "color:a", 0.0, 0.70).set_trans(Tween.TRANS_SINE)
	transition.tween_callback(func():
		player.custody_lock = false
		booking = false)

func begin_incident_effect(caption:String, color:Color, fade_time:=0.55) -> void:
	player.drink_left.clear()
	incident_slow=true
	get_parent().refresh_time_scale()
	incident_label.text=caption
	incident_label.add_theme_color_override("font_color",color)
	var effect:=create_tween().set_ignore_time_scale().set_parallel(true)
	effect.tween_property(incident_vignette,"modulate:a",1.0,fade_time).set_trans(Tween.TRANS_SINE)
	effect.tween_property(incident_label,"modulate:a",1.0,fade_time).set_trans(Tween.TRANS_SINE)

func end_incident_effect() -> void:
	if incident_slow:
		incident_slow=false
		get_parent().refresh_time_scale()
	incident_vignette.modulate.a=0.0
	incident_label.modulate.a=0.0

func detain_npc_driver(suspect_car: Car) -> void:
	if not is_instance_valid(suspect_car) or not is_instance_valid(suspect_car.ai_driver):
		npc_suspect = null
		custody_time = 0.0
		stop_car_pursuit()
		return
	var style: Dictionary = suspect_car.ai_driver.appearance.duplicate(true)
	suspect_car.patrol_hold = true
	suspect_car.escape_time = 0.0
	suspect_car.ai_driver.queue_free()
	suspect_car.ai_driver = null
	suspect_car.patrol_hold = false
	suspect_car.route = -1
	var detainee: Walker = crowd.spawn_agent(-1, station.to_global(Station.CELL), style)
	detainee.detained = true
	detainee.rotation.y = station.rotation.y + PI
	stop_car_pursuit()
	npc_suspect = null
	custody_time = 0.0

func complete_booking() -> void:
	if bank_cordon != null:
		player.confiscate_bank_inventory()
		show_notice("Все предметы из инвентаря изъяты")
	else:
		player.confiscate_weapons()
		show_notice("Огнестрельное оружие изъято")
	player.health = 100
	player.transport_to(station.to_global(Station.LOBBY), station.rotation.y + PI)
	if death_cleanup.is_valid():
		death_cleanup.call()
	stop_car_pursuit()
	clear_report()
	reset_record()

func reset_record() -> void:
	mall_arrival = 0.0
	mall_dispatch_done = false
	shot_times.clear()
	swat_bursts.clear()
	grenade_delay = 12.0
	swat_contact_left = 0.0
	pending_throw = null
	if is_instance_valid(active_grenade): active_grenade.queue_free()
	bank_warning.stop()
	helicopters_sent = 0
	bank_cordon = null
	bank_waiting = false
	civilians = 0
	police_losses = 0
	identified = false
	evasion = 0.0
	has_visual = false
	lost_for = 0.0
	proximity_check = 0.0
	police_nearby = false
	stars = 0
	status = Status.CLEAR
	armed_response = false
	npc_suspect = null
	custody_time = 0.0
	for poster in posters:
		poster.queue_free()
	posters.clear()

func show_notice(words: String) -> void:
	gameplay_notice.emit(words,false)

func show_found(items: String) -> void:
	gameplay_notice.emit(items,true)
