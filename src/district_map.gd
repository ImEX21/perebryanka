extends Control

const UI = preload("res://city_ui.gd")
const FACE = UI.FONT
const Controls = preload("res://control_bindings.gd")
const MAP = preload("res://district_radar.png")
const WORLD_WIDTH := 2800.0
const Bounds = preload("res://map_bounds.gd")
const MAP_REGION := Rect2(Vector2(Bounds.MIN_X,Bounds.MIN_Z),Vector2(Bounds.MAX_X-Bounds.MIN_X,Bounds.MAX_Z-Bounds.MIN_Z))
var city: Node3D
var waypoint := Vector2.INF
var center := Vector2.ZERO
var zoom := 1.0
var dragging := false
var moved := false
var down := Vector2.ZERO
var panel := Rect2()
var scale_map := 1.0
var hint := preload("res://map_hint.gd").new()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_STOP
	add_child(hint)
	hide()

func open_map(world: Node3D) -> void:
	city=world
	center = MAP_REGION.get_center()
	zoom=1.0
	dragging = false
	hint.clear_hover()
	show()
	queue_redraw()

func _draw() -> void:
	if not is_instance_valid(city):
		return
	draw_rect(Rect2(Vector2.ZERO,size),Color("#0b1119f7"))
	var show_legend := size.x >= 870.0
	var left := 203.0 if show_legend else 27.0
	panel = Rect2(Vector2(left,76), Vector2(size.x-left-27.0,size.y-136))
	if show_legend:
		draw_legend(Rect2(Vector2(27,76),Vector2(156,panel.size.y)))
	draw_rect(panel.grow(1),UI.LINE)
	draw_rect(panel,UI.RECESS)
	draw_line(panel.position-Vector2(0,1),panel.position+Vector2(45,-1),UI.ACCENT,2.0)
	var fit := MAP_REGION.size + Vector2(94,94)
	scale_map = minf(panel.size.x/fit.x,panel.size.y/fit.y)*zoom
	var source_size := panel.size/scale_map
	var source_pos := center+Vector2.ONE*WORLD_WIDTH*0.5-source_size*0.5
	var unit := MAP.get_width()/WORLD_WIDTH
	var source := Rect2(source_pos,source_size)
	var allowed := Rect2(MAP_REGION.position + Vector2.ONE*WORLD_WIDTH*0.5,MAP_REGION.size)
	var cropped:=source.intersection(allowed)
	if cropped.has_area():
		var destination:=Rect2(panel.position+(cropped.position-source.position)*scale_map,cropped.size*scale_map)
		draw_texture_rect_region(MAP,destination,Rect2(cropped.position*unit,cropped.size*unit),Color("#9eb1c1"))
	var route: PackedVector2Array = city.navigation.points
	for i in range(route.size()-1):
		var a: Vector2 = panel.get_center()+(route[i]-center)*scale_map
		var b: Vector2 = panel.get_center()+(route[i+1]-center)*scale_map
		var clipped: PackedVector2Array = city.navigation.clip_segment(a,b,panel.grow(-2))
		if clipped.size()==2:
			draw_line(clipped[0],clipped[1],UI.INK,6.0,true)
			draw_line(clipped[0],clipped[1],city.navigation.ROUTE_COLOR,3.3,true)
	draw_string(FACE,Vector2(27,52),"Карта Перебрянки",HORIZONTAL_ALIGNMENT_LEFT,-1,30,UI.TEXT)
	draw_string(FACE,Vector2(size.x-155,49),"%.1f×" % zoom,HORIZONTAL_ALIGNMENT_RIGHT,128,19,UI.ACCENT)
	if city.navigation.unavailable:
		draw_string(FACE,Vector2(size.x-380,50),"Маршрут не найден",HORIZONTAL_ALIGNMENT_RIGHT,293,16,UI.ALERT)
	draw_string(FACE,Vector2(27,size.y-24),"ЛКМ  Метка   ·   ПКМ  Убрать   ·   Колесо  Масштаб   ·   Перетащить карту",HORIZONTAL_ALIGNMENT_LEFT,size.x-203,15,UI.MUTED)
	draw_string(FACE,Vector2(size.x-180,size.y-24),"%s / Esc  Закрыть" % Controls.display("map"),HORIZONTAL_ALIGNMENT_RIGHT,153,15,UI.TEXT)
	var player_pos: Vector3=city.player.position
	if is_instance_valid(city.services.current_room):
		player_pos=city.services.current_room.exterior
	hint.begin_map(city,panel)
	hint.plot_sites(self)
	site(player_pos,"▲",Color.WHITE,city.player)

func draw_legend(area: Rect2) -> void:
	draw_rect(area,UI.PANEL)
	draw_rect(area,UI.LINE,false,1)
	draw_string(FACE,area.position+Vector2(12,27),"Обозначения",HORIZONTAL_ALIGNMENT_LEFT,-1,18,UI.TEXT)
	var entries := [
		["▲","Игрок",UI.TEXT], ["✦","Метка",UI.ROUTE], ["М","Милиция",Color("#82b9ef")],
		["+","Больница",Color("#f07470")], ["Д","Квартира",Color("#c9d4b4")],
		["П","Продукты",Color("#e8c382")], ["А","Алкомаркет",Color("#d6aa71")],
		["О","Оружейный",Color("#cfadcb")], ["Б","Парикмахерская",Color("#cfadcb")],
		["С","Спортзал",Color("#d0a6e0")], ["Р","Рынок",Color("#e5a370")],
		["Т","Торговый центр",Color("#c9d4b4")],city.services.DEALER_PIN,city.services.FENCE_PIN,
		city.services.bank.BANK_PIN, city.services.bank.ATM_PIN]
	var step := minf(27.0,(area.size.y-53.0)/entries.size())
	for i in entries.size():
		var entry: Array = entries[i]
		var at := area.position+Vector2(21,48+i*step)
		UI.marker(self,at,entry[0],entry[2],6.8)
		draw_string(FACE,at+Vector2(15,5),entry[1],HORIZONTAL_ALIGNMENT_LEFT,115,14,UI.MUTED)

func site(at:Vector3, symbol:String, color:Color, source:Node3D=null, _edge:=false) -> void:
	var pos := panel.get_center()+(Vector2(at.x,at.z)-center)*scale_map
	if not panel.grow(-12).has_point(pos): return
	hint.track(pos,symbol,color,source)
	UI.marker(self,pos,symbol,color,8.0)

func zoom_at(pos: Vector2, multiplier: float) -> void:
	if not panel.has_point(pos):
		return
	var next := clampf(zoom*multiplier,0.75,8.0)
	center += (pos-panel.get_center()) / scale_map * (1.0-zoom/next)
	center = center.clamp(MAP_REGION.position,MAP_REGION.end)
	zoom = next

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		hint.clear_hover()
		if event.button_index==MOUSE_BUTTON_WHEEL_UP and event.pressed:
			zoom_at(event.position, 1.25)
		elif event.button_index==MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			zoom_at(event.position, 1.0/1.25)
		elif event.button_index==MOUSE_BUTTON_RIGHT and event.pressed:
			waypoint=Vector2.INF
			city.navigation.invalidate()
		elif event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed:
				dragging=true
				moved=false
				down=event.position
			elif dragging:
				if not moved and panel.has_point(event.position):
					waypoint=(center+(event.position-panel.get_center())/scale_map).clamp(MAP_REGION.position,MAP_REGION.end)
					city.navigation.invalidate()
				dragging=false
		queue_redraw()
	elif event is InputEventMouseMotion:
		if dragging:
			if event.position.distance_to(down)>4:
				moved=true
			if moved:
				center-=event.relative/scale_map
				center=center.clamp(MAP_REGION.position,MAP_REGION.end)
				queue_redraw()
