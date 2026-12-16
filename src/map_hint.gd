extends Control

const UI = preload("res://city_ui.gd")
const WAIT_MS := 1000
const WIDTH := 316.0
const DETAILS := {
	"Д":["Квартира","Здесь можно переодеться и сменить образ."],
	"+":["Больница","Сюда тебя привезут после гибели.\nУ входа дежурит скорая помощь."],
	"Р":["Рынок","В торговых рядах продают свежие фрукты.\nАссортимент зависит от продавца."],
	"С":["Подпольный спортзал","Тренируй скорость, силу и защиту.\nВ раздевалке есть спортивная форма."],
	"Б":["Парикмахерская","Выбери новую причёску у мастера.\nСтрижка платная."],
	"О":["Оружейный магазин","Здесь продаются оружие, бронежилеты\nи запасные пластины."],
	"К":["Барыга","В продаже есть ключи, отмычки, бур\nи парашют."],
	"₽":["Скупщик","Принимает золото, ящики из участка\nи лишние экземпляры оружия."],
	"$":["Банкомат","Внеси наличные на счёт или сними деньги.\nСчёт можно открыть в банке."],
	"✦":["Метка маршрута","Конечная точка твоего маршрута.\nПКМ на большой карте убирает метку."],
	"▲":["Твоё местоположение","Внутри здания метка указывает на выход."],
	"•":["Милиционер","Пеший патруль в зоне розыска."],
	"◆":["Машина милиции","Служебный транспорт в зоне розыска."]
}

var city: Node3D
var spots: Array[Dictionary] = []
var selected := {}
var since := 0
var ready_card := false
var small := false
var inspecting := false
var bounds := Rect2()
var card := {}
var next_update := 0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 10
	visibility_changed.connect(clear_hover)

func clear_hover() -> void:
	if selected.is_empty(): return
	selected = {}
	card = {}
	ready_card = false
	queue_redraw()

func begin_map(world:Node3D, area:Rect2) -> void:
	city = world
	bounds = area
	spots.clear()

func track(at:Vector2, symbol:String, color:Color, source:Node3D=null) -> void:
	if small and not inspecting: return
	spots.append({"at":at,"symbol":symbol,"color":color,"source":source})

# Use the very same sites and IDs for the street radar and the city map.
func plot_sites(canvas:Control) -> void:
	var services = city.services
	var nearest:Node3D
	if small:
		for shop in services.shops:
			if not nearest or nearest.position.distance_squared_to(city.player.position)>shop.position.distance_squared_to(city.player.position):
				nearest = shop
	for shop in services.shops:
		canvas.site(shop.position,"П",Color("#e8c382"),shop,shop==nearest)
	for room in services.rooms:
		canvas.site(room.exterior,"Т" if room.shopping_center else "Д",Color("#dce1c3"),room)
	var businesses := city.get_node_or_null("Businesses")
	if businesses:
		for shop in businesses.buildings:
			var symbol := "А" if shop.kind=="liquor" else ("Б" if shop.kind=="barber" else "О")
			canvas.site(shop.global_position,symbol,Color("#d6aa71") if symbol=="А" else Color("#cfadcb"),shop)
	var gyms := city.get_node_or_null("UndergroundGyms")
	if gyms:
		for gym in gyms.gyms: canvas.site(gym.global_position,"С",Color("#d0a6e0"),gym)
	var bank = services.bank
	canvas.site(bank.global_position,bank.BANK_PIN[0],bank.BANK_PIN[2],bank)
	for atm in bank.terminals: canvas.site(atm.global_position,bank.ATM_PIN[0],bank.ATM_PIN[2],atm)
	canvas.site(services.BLACK_MARKET_CENTER,services.DEALER_PIN[0],services.DEALER_PIN[2])
	canvas.site(services.FENCE_POSITION,services.FENCE_PIN[0],services.FENCE_PIN[2])
	canvas.site(city.radar.market_entrance,"Р",Color("#edaa79"),null,true)
	canvas.site(city.police.station.position,"М",Color("#9dc5ed"),city.police.station,true)
	var medical := city.get_node_or_null("MedicalResponse")
	if medical and is_instance_valid(medical.hospital):
		canvas.site(medical.hospital.global_position,"+",Color("#f07470"),medical.hospital,true)
	if city.police.stars>0:
		for car in city.vehicles.cars:
			if car.police and not car.exploded:
				canvas.site(car.position,"◆",Color("#78aefd") if car.patrol_occupied() else Color("#99a9b8"),car)
		if small:
			for agent in city.crowd.agents:
				if agent.is_police and not agent.dead: canvas.site(agent.position,"•",Color("#94c7ff"),agent)
	var point:Vector2 = city.full_map.waypoint
	if point!=Vector2.INF: canvas.site(Vector3(point.x,0,point.y),"✦",UI.ROUTE,null,true)

func _process(_delta:float) -> void:
	if not is_visible_in_tree() or (small and not inspecting): return
	if not small and get_parent().dragging:
		clear_hover()
		return
	update_hover(get_local_mouse_position(),Time.get_ticks_msec())

func update_hover(pointer:Vector2, now:int) -> void:
	if not bounds.has_point(pointer):
		clear_hover()
		return
	var nearest := {}
	var best := 11.0*11.0 if small else 14.0*14.0
	for spot in spots:
		var distance := pointer.distance_squared_to(spot.at)
		if distance < best:
			best = distance
			nearest = spot
	if nearest.is_empty():
		clear_hover()
		return
	var changed:bool = selected.is_empty() or selected.symbol!=nearest.symbol or selected.source!=nearest.source
	if changed:
		since = now
		ready_card = false
		card = {}
	elif ready_card and nearest.at==selected.at and now < next_update:
		return
	selected = nearest
	if now-since >= WAIT_MS and (not ready_card or now>=next_update):
		card = describe(selected.symbol,selected.source)
		ready_card = not card.is_empty()
		next_update = now+500
	queue_redraw()

static func amount(value:int) -> String:
	return str(value) if value < 1000 else "%d %03d" % [floori(value/1000.0),value%1000]

static func payout(low:int, high:int) -> String:
	if high==0: return "Пусто"
	if low==high: return amount(high)+" ₽"
	return "%s – %s ₽" % [amount(low),amount(high)]

func describe(symbol:String, source:Node3D) -> Dictionary:
	var s = city.services
	match symbol:
		"П":
			var title := "Магазин «%s»" % source.store_name
			var detail := "Продукты и напитки. Продажи пополняют\nкассу. Сейчас в ней %d ₽." % source.till
			return {"title":title,"detail":detail,"level":1,"caption":"Касса на старте","value":payout(s.SHOP_FLOAT.x,s.SHOP_FLOAT.y) if not source.robbed else "Уже ограблено"}
		"А":
			return {"title":"Алкомаркет «%s»" % source.store_name,"detail":"Пиво, шампанское и коньяк дают разные\nвременные эффекты."}
		"Т":
			var left:int = maxi(0,s.MALL_REGISTERS-s.mall_robbed.size())
			return {"title":"Торговый центр","detail":"Два этажа с охраной. Доступно касс — %d.\nВ каждой от %d до %d ₽." % [left,s.MALL_TILL.x,s.MALL_TILL.y],"level":3,"caption":"Все кассы","value":payout(left*s.MALL_TILL.x,left*s.MALL_TILL.y)}
		"М":
			var vault = city.police.station.vault
			var money := 0
			for bundle in vault.cash_visuals:
				if bundle.visible: money += vault.CASH_PER_BUNDLE
			var crates:int = vault.crates_taken.count(false)
			return {"title":"Участок милиции","detail":"В подвале %s ₽ и ящики (%d шт.).\nОценка включает их продажу скупщику." % [amount(money),crates],"level":4,"caption":"С учётом сбыта","value":payout(money+crates*s.CRATE_VALUE.x,money+crates*s.CRATE_VALUE.y)}
		"Ф":
			var vault = s.bank.vault
			var boxes := 0
			var bars := 0
			for i in vault.model.box_spots.size():
				if not vault.empty_boxes & (1<<i): boxes+=1
			for i in vault.model.bar_spots.size():
				if not vault.taken_bars & (1<<i): bars+=1
			var cash:int = boxes*vault.BOX_CASH.y
			return {"title":s.bank.BANK_PIN[1],"detail":"Ячеек — %d. Внутри ключ или %d–%d ₽.\nДля золота нужен отдельный ключ." % [boxes,vault.BOX_CASH.x,vault.BOX_CASH.y],"level":5,"caption":"Наличные","value":payout(0,cash),"gold":payout(0,cash+bars*s.GOLD_PRICE)}
		"◆":
			if is_instance_valid(source) and source.has_meta("swat_vehicle"):
				return {"title":"Спецназ","detail":"Бронированная машина спецназа."}
	var data:Array = DETAILS.get(symbol,[])
	return {} if data.is_empty() else {"title":data[0],"detail":data[1]}

func _draw() -> void:
	if selected.is_empty(): return
	var at:Vector2 = selected.at
	var tint:Color = selected.color
	var fraction := clampf((Time.get_ticks_msec()-since)/float(WAIT_MS),0.0,1.0)
	draw_arc(at,11.0 if small else 13.0,-PI*0.5,TAU*fraction-PI*0.5,36,tint,2.0,true)
	if not ready_card: return
	var height := 94.0
	if card.has("level"): height += 69
	if card.has("gold"): height += 24
	var extent := Vector2(WIDTH,height)
	var area := Rect2(-get_global_rect().position,get_viewport_rect().size).grow(-10) if small else bounds.grow(-6)
	var origin := at+Vector2(23,-32)
	if small: origin.x = bounds.end.x+14.0
	if origin.x+WIDTH>area.end.x: origin.x=at.x-WIDTH-23
	origin = origin.clamp(area.position,area.end-extent).round()
	draw_set_transform(origin)
	draw_style_box(UI.surface(Color("#00000055"),Color.TRANSPARENT,0,6),Rect2(Vector2(3,5),extent))
	draw_style_box(UI.surface(Color("#101924fc"),UI.LINE,0,6),Rect2(Vector2.ZERO,extent))
	draw_rect(Rect2(15,1,WIDTH-30,2),tint)
	UI.marker(self,Vector2(24,25),selected.symbol,tint,10)
	draw_string(UI.FONT,Vector2(46,32),card.title,HORIZONTAL_ALIGNMENT_LEFT,WIDTH-56,20,UI.TEXT)
	var y := 55.0
	for line in card.detail.split("\n"):
		draw_string(UI.FONT,Vector2(15,y),line,HORIZONTAL_ALIGNMENT_LEFT,WIDTH-28,16,UI.MUTED)
		y += 20
	if card.has("level"):
		draw_line(Vector2(15,91),Vector2(WIDTH-15,91),UI.LINE)
		draw_string(UI.FONT,Vector2(15,116),"Сложность",HORIZONTAL_ALIGNMENT_LEFT,-1,16,UI.TEXT)
		for i in 5:
			var star := PackedVector2Array()
			for j in 10:
				star.append(Vector2(196+i*24,110)+Vector2.UP.rotated(j*PI/5.0)*(10.0 if j%2==0 else 4.7))
			draw_colored_polygon(star,UI.ALERT if i<card.level else UI.LINE)
		row(144,card.caption,card.value)
		if card.has("gold"): row(168,"Всего с золотом",card.gold)
	draw_set_transform(Vector2.ZERO)

func row(y:float,label:String,value:String) -> void:
	draw_string(UI.FONT,Vector2(15,y),label,HORIZONTAL_ALIGNMENT_LEFT,138,16,UI.MUTED)
	draw_string(UI.FONT,Vector2(145,y),value,HORIZONTAL_ALIGNMENT_RIGHT,WIDTH-160,18,UI.HEALTH)
