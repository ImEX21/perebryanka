extends Control

const PHOTO_TIME := 10.0
const FADE_TIME := 1.15
const CityUI = preload("res://city_ui.gd")
const ACCENT := CityUI.ACCENT
const INK := CityUI.INK
const PAPER := CityUI.TEXT
const MUTED := CityUI.MUTED

const PLACES := [
	["Магазин «У дома»", "res://menu_photos/shop.jpg"],
	["Барыга за рынком", "res://menu_photos/market.jpg"],
	["Подвал участка", "res://menu_photos/vault.jpg"],
	["Камеры участка", "res://menu_photos/cells.jpg"],
	["Участок милиции", "res://menu_photos/station.jpg"],
	["Оружейный магазин", "res://menu_photos/gun.jpg"],
	["Парикмахерская", "res://menu_photos/barber.jpg"],
	["Жилые дворы", "res://menu_photos/street.jpg"]
]

var navigation: VBoxContainer
var settings_host: PanelContainer
var news := preload("res://district_news.gd").new()
var gallery: Control
var title_label: Label
var captions: Array[Label] = []
var photos: Array[TextureRect] = []
var progress: ProgressBar
var navigation_panel: PanelContainer
var frame: MarginContainer
var order: Array[int] = []
var current_photo := -1
var next_photo := -1
var elapsed := 0.0
var transitioning := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = CityUI.create_theme()
	var base := ColorRect.new()
	base.color = INK
	add_child(base)
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame = MarginContainer.new()
	add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation",0)
	frame.add_child(split)
	build_navigation(split)
	var content := Control.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(content)
	build_gallery(content)
	settings_host = PanelContainer.new()
	settings_host.add_theme_stylebox_override("panel",surface(CityUI.PANEL,CityUI.LINE,24,0))
	content.add_child(settings_host)
	settings_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	settings_host.hide()
	content.add_child(news)
	news.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	news.hide()
	show_initial_photo()
	resized.connect(update_layout)
	update_layout()

func build_navigation(parent: HBoxContainer) -> void:
	navigation_panel = PanelContainer.new()
	navigation_panel.add_theme_stylebox_override("panel",surface(Color("#101922"),CityUI.LINE,24,0))
	parent.add_child(navigation_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",8)
	navigation_panel.add_child(column)
	column.add_child(label("МИНСК  /  СЕРЕБРЯНКА",16,ACCENT))
	title_label = label("ПЕРЕБРЯНКА",49,PAPER)
	column.add_child(title_label)
	var separator := ColorRect.new()
	separator.color = CityUI.ACCENT
	separator.custom_minimum_size = Vector2(64,2)
	separator.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	separator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(separator)
	var top_space := Control.new()
	top_space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(top_space)
	navigation = VBoxContainer.new()
	navigation.add_theme_constant_override("separation",10)
	column.add_child(navigation)
	var bottom_space := Control.new()
	bottom_space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(bottom_space)
	var credits := LinkButton.new()
	credits.text = "© OpenStreetMap · ODbL"
	credits.uri = "https://www.openstreetmap.org/copyright"
	credits.add_theme_color_override("font_color",MUTED)
	credits.add_theme_font_size_override("font_size",15)
	column.add_child(credits)

func build_gallery(parent: Control) -> void:
	gallery = Control.new()
	gallery.clip_contents = true
	parent.add_child(gallery)
	gallery.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i in 2:
		var photo := TextureRect.new()
		photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gallery.add_child(photo)
		photo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		photos.append(photo)
	photos[1].modulate.a = 0.0
	var shade := TextureRect.new()
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0,0.28,0.60,1.0])
	gradient.colors = PackedColorArray([Color("#0c111875"),Color("#0c111800"),Color("#0c111827"),Color("#0c1118f2")])
	var fade := GradientTexture2D.new()
	fade.gradient = gradient
	fade.width = 2
	fade.height = 256
	fade.fill_to = Vector2(0,1)
	shade.texture = fade
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gallery.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i in 2:
		var caption := label("",45,PAPER)
		caption.clip_text = true
		gallery.add_child(caption)
		caption.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		caption.offset_left = 34
		caption.offset_right = -34
		caption.offset_top = -95
		caption.offset_bottom = -27
		captions.append(caption)
	captions[1].modulate.a = 0.0
	progress = ProgressBar.new()
	progress.show_percentage = false
	progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	progress.max_value = PHOTO_TIME
	progress.add_theme_stylebox_override("background",surface(Color("#a5bac84f"),Color.TRANSPARENT,0,0))
	progress.add_theme_stylebox_override("fill",surface(ACCENT,Color.TRANSPARENT,0,0))
	gallery.add_child(progress)
	progress.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	progress.offset_left = 34
	progress.offset_right = -34
	progress.offset_top = -25
	progress.offset_bottom = -22

func set_settings_visible(open: bool) -> void:
	news.hide()
	settings_host.visible = open
	gallery.visible = not open

func add_navigation(text: String, action: Callable, primary := false) -> Button:
	var button := Button.new()
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size.y = 56
	button.add_theme_font_size_override("font_size",22)
	if primary:
		button.add_theme_stylebox_override("normal",surface(ACCENT,Color.TRANSPARENT,17,5))
		button.add_theme_stylebox_override("hover",surface(Color("#c4f1ff"),Color.TRANSPARENT,17,5))
		button.add_theme_stylebox_override("pressed",surface(Color("#74b9d1"),Color.TRANSPARENT,17,5))
		for state in ["font_color","font_hover_color","font_focus_color","font_pressed_color"]:
			button.add_theme_color_override(state,INK)
	button.pressed.connect(action)
	navigation.add_child(button)
	return button

func update_layout() -> void:
	if not is_instance_valid(frame):return
	var inset := 20 if size.x>=1000 and size.y>=620 else 8
	for edge in ["left","right","top","bottom"]:
		frame.add_theme_constant_override("margin_"+edge,inset)
	navigation_panel.custom_minimum_size.x = clampf((size.x-inset*2)*0.30,218,432)
	title_label.add_theme_font_size_override("font_size",clampi(roundi(navigation_panel.custom_minimum_size.x*0.153),26,60))
	for caption in captions:
		caption.add_theme_font_size_override("font_size",clampi(roundi(size.x*0.034),25,48))

func draw_place(index: int, place: int) -> void:
	var entry: Array = PLACES[place]
	photos[index].texture = load(entry[1]) as Texture2D
	captions[index].text = entry[0]

func take_place() -> int:
	if order.is_empty():
		for i in PLACES.size():order.append(i)
		order.shuffle()
		if order.back()==current_photo:
			var first := order[0]
			order[0] = order.back()
			order[order.size()-1] = first
	return order.pop_back()

func show_initial_photo() -> void:
	current_photo = take_place()
	draw_place(0,current_photo)

func _process(delta: float) -> void:
	if not gallery.visible or not is_visible_in_tree():return
	elapsed += delta
	if elapsed>=PHOTO_TIME:
		elapsed = fmod(elapsed,PHOTO_TIME)
		if not transitioning:next_photo = take_place()
		current_photo = next_photo
		draw_place(0,current_photo)
		photos[1].modulate.a = 0.0
		captions[0].modulate.a = 1.0
		captions[1].modulate.a = 0.0
		transitioning = false
	progress.value = elapsed
	if elapsed<PHOTO_TIME-FADE_TIME:return
	if not transitioning:
		transitioning = true
		next_photo = take_place()
		draw_place(1,next_photo)
	var blend := smoothstep(PHOTO_TIME-FADE_TIME,PHOTO_TIME,elapsed)
	photos[1].modulate.a = blend
	captions[0].modulate.a = 1.0-blend
	captions[1].modulate.a = blend

static func label(text: String, font_size: int, color: Color) -> Label:
	var result := Label.new()
	result.text = text
	result.add_theme_color_override("font_color",color)
	result.add_theme_font_size_override("font_size",font_size)
	return result

static func surface(color: Color, border: Color, padding: int, radius: int) -> StyleBoxFlat:
	return CityUI.surface(color,border,padding,radius)
