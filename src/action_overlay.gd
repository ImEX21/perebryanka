extends Control

signal consumable_selected

const Explorer = preload("res://explorer.gd")
const UI = preload("res://city_ui.gd")
const Controls = preload("res://control_bindings.gd")
const Food = preload("res://food_catalog.gd")
const WEAPON_NAMES := ["Кулаки", "Нож", "Пистолет", "М4", "Граната", "РПГ", "Пулемёт"]
const WEAPON_SLOTS := [6, 2, 0, 4, 5, 1, 3]

var subtitle: PanelContainer
var words: Label
var subtitle_deadline := 0
var weapon_wheel: Control
var disc: WheelDisc
var weapon_title: Label
var weapon_hint: Label
var selected_weapon := Explorer.Weapon.FISTS
var weapon_buttons: Array[Button] = []
var reticle: Reticle
var wheel_fade: Tween
var hit_marker: Label
var hit_marker_tween: Tween
var hit_markers_enabled := true
var magazine_label: Label
var ammo_name: Label
var ammo_panel: PanelContainer
var stunt_status := Label.new()
var speed_number: Label
var speed_panel: PanelContainer
var inventory_panel: PanelContainer
var supplies: VBoxContainer
var medicine_button: Button
var plate_button: Button
var food_list: VBoxContainer
var food_scroll: ScrollContainer
var inventory_player: Explorer
var incoming: IncomingDirection
var notices: VBoxContainer

class IncomingDirection extends Control:
	var player: Node3D
	var hits: Array[Dictionary] = []
	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter=Control.MOUSE_FILTER_IGNORE
	func show_hit(source:Vector3) -> void:
		hits.append({"source":source,"remaining":1.5})
		if hits.size()>6:hits.pop_front()
		queue_redraw()
	func direction_angle(source:Vector3, camera:Camera3D) -> float:
		var direction:=source-player.global_position
		direction.y=0.0
		if direction.length_squared()<0.0001:return NAN
		var forward:Vector3=-camera.global_basis.z
		forward.y=0.0
		if forward.length_squared()<0.0001:
			forward=-player.global_basis.z
			forward.y=0.0
		forward=forward.normalized()
		var right:=forward.cross(Vector3.UP).normalized()
		direction=direction.normalized()
		return atan2(-direction.dot(forward),direction.dot(right))
	func _process(delta:float) -> void:
		var had_hits:=not hits.is_empty()
		for i in range(hits.size()-1,-1,-1):
			hits[i].remaining-=delta
			if hits[i].remaining<=0:hits.remove_at(i)
		if had_hits:queue_redraw()
	func _draw() -> void:
		if not is_instance_valid(player):return
		var camera:=get_viewport().get_camera_3d()
		if not is_instance_valid(camera):return
		var center:=size*0.5
		var radius:=minf(size.x,size.y)*0.22
		for hit in hits:
			var angle:=direction_angle(hit.source,camera)
			if is_nan(angle):continue
			var fade:=clampf(float(hit.remaining)*2.0,0.0,1.0)
			draw_arc(center,radius,angle-0.27,angle+0.27,20,Color(1.0,0.16,0.10,fade*0.9),6.0,true)

func build_notices() -> void:
	notices = VBoxContainer.new()
	notices.mouse_filter = Control.MOUSE_FILTER_IGNORE
	notices.add_theme_constant_override("separation",7)
	add_child(notices)
	notices.set_anchors_preset(Control.PRESET_TOP_LEFT)
	notices.offset_left = 24
	notices.offset_right = 298
	notices.offset_top = 30

func show_notice(text: String, found: bool) -> void:
	if text.is_empty():
		return
	if notices.get_child_count() >= 3:
		var oldest := notices.get_child(0)
		notices.remove_child(oldest)
		oldest.queue_free()
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel",UI.surface(UI.PANEL,UI.LINE,10))
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(column)
	if found:
		var title := Label.new()
		title.text = "Найдено"
		UI.soft_text(title,14,UI.ACCENT)
		column.add_child(title)
	var message := Label.new()
	message.text = text
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UI.soft_text(message,16)
	column.add_child(message)
	notices.add_child(card)
	card.modulate.a = 0.0
	var motion := card.create_tween().set_ignore_time_scale()
	motion.tween_property(card,"modulate:a",1.0,0.17)
	motion.tween_interval(3.0 if found else 2.05)
	motion.tween_property(card,"modulate:a",0.0,0.28)
	motion.tween_callback(card.queue_free)

func show_incoming(source:Vector3) -> void:
	if is_instance_valid(incoming):incoming.show_hit(source)

func show_confirmed_hit(fatal := false) -> void:
	if not hit_markers_enabled or not is_instance_valid(hit_marker):return
	if is_instance_valid(hit_marker_tween):hit_marker_tween.kill()
	hit_marker.modulate=Color("#ff3030") if fatal else Color.WHITE
	hit_marker.show()
	hit_marker_tween=create_tween()
	hit_marker_tween.tween_property(hit_marker,"modulate:a",0.0,0.28).set_delay(0.10)

class Reticle extends Control:
	var rifle := false
	func configure(long_gun: bool) -> void:
		if rifle != long_gun:
			rifle = long_gun
			queue_redraw()

	func _draw() -> void:
		var at := size * 0.5
		draw_circle(at,2.4,UI.INK,true,-1.0,true)
		draw_circle(at,1.3,UI.TEXT,true,-1.0,true)
		if rifle:
			for dir in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
				var from: Vector2 = at + dir * 5.0
				var to: Vector2 = at + dir * 8.0
				draw_line(from,to,UI.INK,2.4,true)
				draw_line(from,to,UI.TEXT,1.0,true)

class WheelDisc extends Control:
	const OUTER := 151.0
	const INNER := 75.0
	const GAP := 0.027
	var active_slot := 6

	func _draw() -> void:
		var center := size * 0.5
		for slot in 8:
			var start := -PI * 0.5 + slot * TAU / 8.0 - PI / 8.0
			var polygon := PackedVector2Array()
			for index in range(17):
				var angle := start + lerpf(GAP, TAU / 8.0 - GAP, index / 16.0)
				polygon.append(center + Vector2.from_angle(angle) * OUTER)
			for index in range(16, -1, -1):
				var angle := start + lerpf(GAP, TAU / 8.0 - GAP, index / 16.0)
				polygon.append(center + Vector2.from_angle(angle) * INNER)
			var active := slot == active_slot
			draw_colored_polygon(polygon, Color("#244d62f4") if active else Color("#121d29e8"))
			var mid := start + PI / 8.0
			if active:
				draw_arc(center, OUTER - 2, mid-0.354, mid+0.354, 24, UI.ACCENT, 3, true)
			else:
				draw_arc(center, OUTER - 1, mid-0.32, mid+0.32, 18, UI.LINE, 1, true)
			if not slot in WEAPON_SLOTS:
				var dot := center + Vector2.from_angle(mid) * 113.0
				draw_line(dot - Vector2(7, 0), dot + Vector2(7, 0), UI.MUTED, 1.4, true)
		draw_circle(center, INNER - 2.0, UI.PANEL, true, -1.0, true)
		draw_arc(center, INNER, 0, TAU, 96, UI.LINE, 1.3, true)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UI.create_theme()
	build_notices()
	incoming=IncomingDirection.new()
	add_child(incoming)
	subtitle = PanelContainer.new()
	add_child(subtitle)
	subtitle.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	subtitle.offset_left = -315
	subtitle.offset_right = 315
	subtitle.offset_top = -112
	subtitle.offset_bottom = -55
	subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	subtitle.add_theme_stylebox_override("panel", UI.surface(UI.RECESS,UI.LINE,10))
	words = Label.new()
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_theme_font_size_override("font_size", 18)
	subtitle.add_child(words)
	subtitle.hide()
	reticle = Reticle.new()
	add_child(reticle)
	reticle.set_anchors_preset(Control.PRESET_CENTER)
	reticle.offset_left = -14
	reticle.offset_right = 14
	reticle.offset_top = -14
	reticle.offset_bottom = 14
	reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	reticle.hide()
	hit_marker=Label.new()
	add_child(hit_marker)
	hit_marker.set_anchors_preset(Control.PRESET_CENTER)
	hit_marker.offset_left=-20
	hit_marker.offset_right=20
	hit_marker.offset_top=-20
	hit_marker.offset_bottom=20
	hit_marker.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	hit_marker.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	hit_marker.mouse_filter=Control.MOUSE_FILTER_IGNORE
	hit_marker.add_theme_font_size_override("font_size",30)
	hit_marker.add_theme_constant_override("outline_size",3)
	hit_marker.text="×"
	hit_marker.hide()
	build_status_panels()
	weapon_wheel = Control.new()
	add_child(weapon_wheel)
	weapon_wheel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color("#080d168f")
	weapon_wheel.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	disc = WheelDisc.new()
	weapon_wheel.add_child(disc)
	disc.set_anchors_preset(Control.PRESET_CENTER)
	disc.offset_left = -164.0
	disc.offset_top = -164.0
	disc.offset_right = 164.0
	disc.offset_bottom = 164.0
	disc.pivot_offset = Vector2(164,164)
	weapon_title = Label.new()
	weapon_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	weapon_title.position = Vector2(96, 137)
	weapon_title.size.x = 136
	weapon_title.add_theme_font_size_override("font_size", 23)
	disc.add_child(weapon_title)
	weapon_hint = Label.new()
	weapon_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	weapon_hint.position = Vector2(100, 173)
	weapon_hint.size.x = 128
	weapon_hint.add_theme_font_size_override("font_size", 13)
	weapon_hint.clip_text = true
	weapon_hint.modulate = UI.ACCENT
	disc.add_child(weapon_hint)
	for index in WEAPON_NAMES.size():
		var button := Button.new()
		button.text = "%d  %s" % [index + 1, WEAPON_NAMES[index]]
		button.flat = true
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 14)
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.add_theme_color_override("font_color", UI.TEXT)
		button.size = Vector2(90, 32)
		var middle: float = -PI * 0.5 + WEAPON_SLOTS[index] * TAU / 8.0
		button.position = Vector2(164, 164) + Vector2.from_angle(middle) * 112.0 - button.size * 0.5
		for state in ["normal", "hover", "pressed", "disabled", "focus"]:
			button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		button.mouse_entered.connect(select_weapon.bind(index))
		button.pressed.connect(select_weapon.bind(index))
		disc.add_child(button)
		weapon_buttons.append(button)
	build_consumables()
	resized.connect(layout_wheel)
	layout_wheel()
	select_weapon(Explorer.Weapon.FISTS)
	weapon_wheel.hide()

func show_wheel() -> void:
	if is_instance_valid(wheel_fade):
		wheel_fade.kill()
	weapon_wheel.modulate.a = 0.0
	weapon_wheel.show()
	wheel_fade = create_tween().set_ignore_time_scale()
	wheel_fade.tween_property(weapon_wheel,"modulate:a",1.0,0.12)

func build_status_panels() -> void:
	var instruments := VBoxContainer.new()
	instruments.mouse_filter = Control.MOUSE_FILTER_IGNORE
	instruments.alignment = BoxContainer.ALIGNMENT_END
	instruments.add_theme_constant_override("separation",6)
	add_child(instruments)
	instruments.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	instruments.offset_left = -226
	instruments.offset_right = -24
	instruments.offset_top = -166
	instruments.offset_bottom = -24
	ammo_panel = PanelContainer.new()
	ammo_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ammo_panel.add_theme_stylebox_override("panel", UI.surface(UI.PANEL,UI.LINE,10))
	instruments.add_child(ammo_panel)
	var ammo := VBoxContainer.new()
	ammo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ammo_panel.add_child(ammo)
	ammo_name = Label.new()
	UI.soft_text(ammo_name,14,UI.MUTED)
	ammo.add_child(ammo_name)
	magazine_label = Label.new()
	UI.soft_text(magazine_label,20)
	ammo.add_child(magazine_label)
	ammo_panel.hide()
	speed_panel = PanelContainer.new()
	speed_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speed_panel.add_theme_stylebox_override("panel",UI.surface(UI.PANEL,UI.LINE,10))
	instruments.add_child(speed_panel)
	var speed := HBoxContainer.new()
	speed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var speed_stack := VBoxContainer.new()
	speed_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speed_panel.add_child(speed_stack)
	speed_stack.add_child(speed)
	speed_number = Label.new()
	speed_number.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UI.soft_text(speed_number,33)
	speed.add_child(speed_number)
	var units := Label.new()
	units.text = "км/ч"
	UI.soft_text(units,15,UI.ACCENT)
	speed.add_child(units)
	stunt_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.soft_text(stunt_status,16,UI.ACCENT)
	stunt_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	speed_stack.add_child(stunt_status)
	speed_panel.hide()

func build_consumables() -> void:
	inventory_panel = PanelContainer.new()
	inventory_panel.add_theme_stylebox_override("panel",UI.surface(UI.PANEL,UI.LINE,12))
	weapon_wheel.add_child(inventory_panel)
	inventory_panel.set_anchors_preset(Control.PRESET_CENTER)
	supplies = VBoxContainer.new()
	supplies.add_theme_constant_override("separation",7)
	inventory_panel.add_child(supplies)
	var header := Label.new()
	header.text = "Расходники"
	UI.soft_text(header,17,UI.ACCENT)
	supplies.add_child(header)
	medicine_button = Button.new()
	medicine_button.focus_mode = Control.FOCUS_NONE
	medicine_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	medicine_button.custom_minimum_size.y = 33
	medicine_button.pressed.connect(use_medicine)
	supplies.add_child(medicine_button)
	plate_button = Button.new()
	plate_button.focus_mode = Control.FOCUS_NONE
	plate_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	plate_button.custom_minimum_size.y = 33
	plate_button.pressed.connect(use_armor_plate)
	supplies.add_child(plate_button)
	food_scroll = ScrollContainer.new()
	food_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	food_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	supplies.add_child(food_scroll)
	food_list = VBoxContainer.new()
	food_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	food_scroll.add_child(food_list)

func layout_wheel() -> void:
	var scale_factor := UI.wheel_scale(size)
	disc.scale = Vector2.ONE * scale_factor
	var left := maxf(-size.x * 0.5 + 15.0, -420.0)
	var right := -160.0*scale_factor-12.0
	inventory_panel.offset_left = left
	inventory_panel.offset_right = maxf(left+117.0,minf(right,left+212.0))
	inventory_panel.offset_top = -128
	inventory_panel.offset_bottom = -128 + minf(256.0,76.0 + (40.0 if plate_button.visible else 0.0) + food_list.get_child_count()*40.0)

func update_instruments(player: Explorer, firearm_visible: bool) -> void:
	ammo_panel.visible = firearm_visible
	if firearm_visible:
		var name := weapon_name_for(player,player.weapon)
		if ammo_name.text != name:
			ammo_name.text = name
		var reading := "%02d / %02d" % [player.rounds, player.magazine_capacity()]
		if player.reload_age >= 0.0:
			reading = "Перезарядка"
		elif player.rounds == 0:
			reading += "  ·  " + Controls.display("reload")
		if magazine_label.text != reading:
			magazine_label.text = reading
	speed_panel.visible = player.active and not player.weapon_selecting and not player.custody_lock and player.car_phase == Explorer.CarPhase.DRIVER and is_instance_valid(player.car)
	if speed_panel.visible:
		var boost := Explorer.CHAMPAGNE_CAR_SPEED if player.drink_active("champagne") else 1.0
		speed_number.text = str(roundi(player.car.world_velocity().length()*3.6*boost))
		var vehicle := player.car
		var text := ""
		if vehicle.style == vehicle.Style.SPORT:
			if vehicle.turbo_left > 0: text = "ТУРБО  %d с" % ceili(vehicle.turbo_left)
			elif vehicle.cooldown_left > 0: text = "Турбо через %d с" % ceili(vehicle.cooldown_left)
			else: text = "%s · Турбо" % Controls.display("run")
		elif vehicle.bike:
			text = "%s · На дыбы" % Controls.display("crouch")
			if vehicle.wheelie_time >= 13: text = "Теряешь баланс!"
			elif vehicle.wheelie > 0: text = "На одном колесе"
		stunt_status.visible = not text.is_empty()
		stunt_status.text = text

func select_weapon(index: int) -> void:
	if weapon_buttons[index].disabled:
		return
	selected_weapon = index
	disc.active_slot = WEAPON_SLOTS[index]
	disc.queue_redraw()
	weapon_title.text = weapon_name(index)
	weapon_title.add_theme_font_size_override("font_size",16 if weapon_title.text.length()>13 else 23)
	weapon_title.size.x = 136
	var can_cycle := is_instance_valid(inventory_player) and (
		(index == Explorer.Weapon.KNIFE and inventory_player.bat_owned and (inventory_player.weapon_inventory & (1<<index)) != 0)
		or (index == Explorer.Weapon.PISTOL and inventory_player.deagle_owned and (inventory_player.weapon_inventory & (1<<index)) != 0)
		or (index == Explorer.Weapon.MACHINE_GUN and inventory_player.rocketgun_owned and (inventory_player.weapon_inventory & (1<<index)) != 0)
		or (index == Explorer.Weapon.RIFLE and inventory_player.ak_owned and (inventory_player.weapon_inventory & (1<<index)) != 0))
	weapon_hint.text = "2 · Сменить вариант" if can_cycle else Controls.display("wheel")+" · Отпустить"

func weapon_name(index:int) -> String:
	return weapon_name_for(inventory_player,index)

func weapon_name_for(player: Explorer, index: int) -> String:
	if not is_instance_valid(player):return WEAPON_NAMES[index]
	if index==Explorer.Weapon.KNIFE and player.melee_variant==1:return "Бита"
	if index==Explorer.Weapon.PISTOL and player.handgun_variant==1:return "Дигл"
	if index==Explorer.Weapon.MACHINE_GUN and player.rocketgun_selected:return "Ракетный пулемёт"
	if index==Explorer.Weapon.RIFLE and player.rifle_variant==1:return "Калашников"
	return WEAPON_NAMES[index]

func update_inventory(player: Explorer) -> void:
	inventory_player = player
	medicine_button.text = "Таблетки ×%d" % player.medicine
	medicine_button.disabled = player.medicine <= 0 or player.health >= 100
	plate_button.visible = player.armor_plates > 0
	plate_button.text = "Пластина ×%d" % player.armor_plates
	plate_button.disabled = player.armor <= 0 or player.armor >= 100
	plate_button.tooltip_text = "Нужен целый бронежилет" if player.armor <= 0 else ("Броня полная" if player.armor >= 100 else "Восстановить до 50 ед. брони")
	for child in food_list.get_children():
		food_list.remove_child(child)
		child.queue_free()
	for id in player.food_inventory:
		if not Food.ITEMS.has(id) or int(player.food_inventory[id])<=0:continue
		var button:=Button.new()
		button.focus_mode=Control.FOCUS_NONE
		button.text="%s ×%d" % [Food.ITEMS[id].label,player.food_inventory[id]]
		if id in Food.DRINKS:
			button.tooltip_text = Food.ITEMS[id].detail
		button.custom_minimum_size.y=34
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.pressed.connect(use_food.bind(id))
		food_list.add_child(button)
	food_scroll.visible=food_list.get_child_count()>0
	var in_car:bool=player.car_phase==Explorer.CarPhase.DRIVER
	inventory_panel.visible = not in_car
	layout_wheel()
	for index in weapon_buttons.size():
		weapon_buttons[index].visible=not in_car or index in [Explorer.Weapon.FISTS,Explorer.Weapon.PISTOL]
		weapon_buttons[index].text=("%s  %s" % [Controls.display("weapon_%d" % (index+1)),weapon_name(index)]) if index<4 else (("Граната ×%d" % player.grenade_count) if index==Explorer.Weapon.GRENADE else weapon_name(index))
		if index == Explorer.Weapon.MACHINE_GUN and player.rocketgun_selected:
			weapon_buttons[index].text = "Ракетный"
		weapon_buttons[index].disabled = not player.owns_weapon(index) or (in_car and index not in [Explorer.Weapon.FISTS,Explorer.Weapon.PISTOL])

func use_armor_plate() -> void:
	if is_instance_valid(inventory_player) and inventory_player.use_armor_plate():
		consumable_selected.emit()

func use_medicine() -> void:
	if is_instance_valid(inventory_player) and inventory_player.use_medicine():
		consumable_selected.emit()

func use_food(id:String) -> void:
	if is_instance_valid(inventory_player) and inventory_player.use_food(id):
		consumable_selected.emit()

func show_subtitle(phrase: String, duration: float) -> void:
	words.text = phrase
	subtitle_deadline = Time.get_ticks_msec() + int(duration * 1000.0)
	subtitle.show()

func _process(_delta: float) -> void:
	if subtitle.visible and Time.get_ticks_msec() >= subtitle_deadline:
		subtitle.hide()
