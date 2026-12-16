extends Node3D

# Coordinates are local to the bank. Every vault interaction requires the
# matching encounter phase as well as standing on the right side of the door.
enum Phase { SEALED, DRILLING, SLIDING, OPEN, LIFTING, GOLD }
const DRILL_SECONDS := 15.0
const SLIDE_SECONDS := 1.1
const LIFT_SECONDS := 0.85
const RESET_RADIUS := 100.0
const NO_TARGET := -1
const MAIN_DOOR := -2
const GOLD_GATE := -3
const FIRST_BAR := 100
const BOX_CASH := Vector2i(500,800)

var bank: Node3D
var hero: CharacterBody3D
var police: Node3D
var model := preload("res://bank_vault_model.gd").new()
var phase := Phase.SEALED
var elapsed := 0.0
var away_at_open := false
var empty_boxes := 0
var taken_bars := 0

func configure(site: Node3D) -> void:
	bank = site
	hero = site.hero
	police = site.services.district.police
	police.booking_started.connect(reset_vault)
	name = "Vault"
	add_child(model)
	model.build()
	set_physics_process(false)

func target() -> int:
	var p := to_local(hero.global_position)
	if absf(p.y)>0.88 or p.x<2.96 or p.x>11.26: return NO_TARGET
	if phase <= Phase.SLIDING:
		if absf(p.x-7.04)<1.86 and p.z>=-3.19 and p.z< -0.75: return MAIN_DOOR
		return NO_TARGET
	if p.z> -3.72 or p.z< -8.24: return NO_TARGET
	if p.x>=8.62:
		if phase!=Phase.GOLD: return NO_TARGET
		var bar := nearest(p,model.bar_spots,1.30)
		return NO_TARGET if bar<0 or taken_bars & (1<<bar) else FIRST_BAR + bar
	var box := nearest(p,model.box_spots,1.20)
	if phase!=Phase.GOLD and p.x>7.15 and absf(p.z+6.03)<1.49:
		if box<0 or Vector2(p.x,p.z).distance_to(model.box_spots[box]) > 8.62-p.x:
			return GOLD_GATE
	# Resolve proximity before ownership so repeat input at a looted box
	# cannot consume another pick or accidentally unlock the gold gate.
	return NO_TARGET if box<0 or empty_boxes & (1<<box) else box

func nearest(p: Vector3, spots: PackedVector2Array, radius: float) -> int:
	var best := radius*radius
	var index := NO_TARGET
	for i in spots.size():
		var d := Vector2(p.x,p.z).distance_squared_to(spots[i])
		if d<best:
			index = i
			best = d
	return index

func prompt() -> String:
	var id := target()
	match id:
		NO_TARGET:
			return ""
		MAIN_DOOR:
			if phase == Phase.DRILLING: return "Бурение · %d с" % ceili(DRILL_SECONDS-elapsed)
			if phase == Phase.SLIDING: return "Хранилище открывается…"
			return "Установить бур · 15 с" if hero.vault_drills>0 else "Для хранилища нужен бур"
		GOLD_GATE:
			if phase == Phase.LIFTING: return "Решётка поднимается…"
			return "Открыть золотой резерв" if hero.gold_key else "Нужен ключ от хранилища"
	if id>=FIRST_BAR: return "Забрать золотой слиток · 5 000 ₽"
	return ("Открыть ячейку %02d · 1 отмычка" if hero.lockpicks>0 else "Ячейка %02d · нужна отмычка") % (id+1)

func interact() -> bool:
	if not bank.usable() or not hero.active or hero.recovery_age>=0: return false
	var id := target()
	match id:
		NO_TARGET:
			return false
		MAIN_DOOR:
			if phase != Phase.SEALED: return true
			if hero.vault_drills<=0:
				police.show_notice("Бур продаётся у барыги")
				return true
			# The same reusable drill is used at the police station.
			phase = Phase.DRILLING
			model.start_drill()
			police.bank_alarm(bank,false)
			set_physics_process(true)
		GOLD_GATE:
			if phase != Phase.OPEN: return true
			if not hero.gold_key:
				police.show_notice("Поищи ключ от хранилища в арсенале участка")
				return true
			hero.gold_key = false
			phase = Phase.LIFTING
			elapsed = 0.0
			police.bank_alarm(bank,true)
		_:
			if id>=FIRST_BAR:
				var index := id-FIRST_BAR
				taken_bars |= 1<<index
				hero.gold_bars += 1
				model.take_bar(index,to_local(hero.global_position)+Vector3.UP)
				police.show_found("Золотой слиток · у скупщика 5 000 ₽")
			elif hero.lockpicks>0:
				empty_boxes |= 1<<id
				hero.lockpicks -= 1
				model.open_box(id)
				grant_prize()
			else:
				police.show_notice("Отмычки продаются у барыги")
	return true

func grant_prize() -> void:
	# A quarter of boxes contain a key the player can actually carry.
	if randf()<0.25:
		var eligible := ["station"]
		if not hero.helicopter_key_owned: eligible.append("heli")
		if hero.master_keys+hero.police_master_keys<3: eligible.append_array(["car","police"])
		match eligible.pick_random():
			"station":
				hero.station_basement_keys += 1
				police.show_found("Ключ от подвала участка")
			"heli":
				hero.helicopter_key_owned = true
				police.show_found("Ключ от вертолёта")
			"car":
				hero.master_keys += 1
				police.show_found("Мастер-ключ")
			"police":
				hero.police_master_keys += 1
				police.show_found("Полицейский мастер-ключ")
	else:
		var cash := randi_range(BOX_CASH.x,BOX_CASH.y)
		hero.money += cash
		police.show_found("%d ₽" % cash)

func _physics_process(delta: float) -> void:
	if not hero.active: return
	var far := hero.global_position.distance_squared_to(global_position)>=RESET_RADIUS*RESET_RADIUS
	if phase == Phase.DRILLING:
		elapsed += delta
		if far: away_at_open = true
		if elapsed < DRILL_SECONDS:
			model.run_drill(elapsed,ceili(DRILL_SECONDS-elapsed))
			return
		model.finish_drill()
		phase = Phase.SLIDING
		elapsed -= DRILL_SECONDS
		police.show_notice("Хранилище банка открыто")
	elif phase == Phase.SLIDING:
		elapsed += delta
		model.door.position.x = -3.04*smoothstep(0.0,SLIDE_SECONDS,elapsed)
		if elapsed>=SLIDE_SECONDS: phase = Phase.OPEN
	elif phase == Phase.LIFTING:
		elapsed += delta
		model.gate.position.y = 2.48*smoothstep(0.0,LIFT_SECONDS,elapsed)
		if elapsed>=LIFT_SECONDS: phase = Phase.GOLD
	# Don't despawn a remote drill or immediately relock on completion.
	if far:
		if not away_at_open: reset_vault()
	elif away_at_open:
		away_at_open = false
		if police.stars<3 or police.bank_cordon==null: police.bank_alarm(bank,false)

func reset_vault() -> void:
	if phase == Phase.SEALED: return
	phase = Phase.SEALED
	elapsed = 0.0
	empty_boxes = 0
	taken_bars = 0
	away_at_open = false
	model.reset()
	set_physics_process(false)
