extends Control

const UI = preload("res://city_ui.gd")
const Catalog = preload("res://shop_catalog.gd")

var services: Node
var clerk: Node3D
var category := ""
var list: VBoxContainer
var title: Label
var status: Label
var products: GridContainer
var box: PanelContainer
var details: PanelContainer
var detail_title: Label
var detail_text: Label
var desired_height := 405.0
var atlas: Texture2D
var payment: OptionButton

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UI.create_theme()
	var shade := ColorRect.new()
	shade.color = Color("#080d17a6")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box = PanelContainer.new()
	box.add_theme_stylebox_override("panel",UI.surface(UI.PANEL,UI.LINE,18))
	add_child(box)
	box.set_anchors_preset(Control.PRESET_CENTER)
	list = VBoxContainer.new()
	list.add_theme_constant_override("separation",10)
	box.add_child(list)
	title = Label.new()
	UI.soft_text(title,27,UI.ACCENT)
	var header := HBoxContainer.new()
	list.add_child(header)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.clip_text = true
	header.add_child(title)
	payment = OptionButton.new()
	payment.custom_minimum_size = Vector2(188,37)
	payment.item_selected.connect(func(_i): refresh_status())
	header.add_child(payment)
	status = Label.new()
	status.add_theme_color_override("font_color",UI.MUTED)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	list.add_child(status)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 95
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.add_child(scroll)
	products = GridContainer.new()
	products.columns = 3
	products.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	products.add_theme_constant_override("h_separation",9)
	products.add_theme_constant_override("v_separation",9)
	scroll.add_child(products)
	build_details()
	var close := Button.new()
	close.text = "Закрыть  ·  Esc"
	close.custom_minimum_size.y = 36
	close.pressed.connect(close_menu)
	list.add_child(close)
	resized.connect(layout_window)
	layout_window()
	hide()

func build_details() -> void:
	details = PanelContainer.new()
	details.add_theme_stylebox_override("panel",UI.surface(UI.RECESS,UI.LINE,10))
	list.add_child(details)
	var body := VBoxContainer.new()
	details.add_child(body)
	var heading := HBoxContainer.new()
	body.add_child(heading)
	detail_title = Label.new()
	detail_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UI.soft_text(detail_title,17,UI.ACCENT)
	heading.add_child(detail_title)
	var collapse := Button.new()
	collapse.text = "×"
	collapse.tooltip_text = "Свернуть описание"
	collapse.custom_minimum_size = Vector2(30,26)
	collapse.pressed.connect(details.hide)
	heading.add_child(collapse)
	detail_text = Label.new()
	detail_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UI.soft_text(detail_text,16)
	body.add_child(detail_text)
	details.hide()
	details.visibility_changed.connect(layout_window)

func open_for(owner: Node, seller: Node3D, store: String) -> void:
	services = owner
	clerk = seller
	category = store
	title.text = store
	var options: int = services.payment_options(store)
	payment.clear()
	payment.visible = store != services.FENCE_CATEGORY
	payment.disabled = options != services.Pay.BOTH
	if options & services.Pay.CASH:
		payment.add_item("Только наличные" if payment.disabled else "Оплата наличными", services.Pay.CASH)
	if options & services.Pay.CARD:
		payment.add_item("Только карта" if payment.disabled else "Оплата картой", services.Pay.CARD)
	payment.select(0)
	details.hide()
	if atlas == null:
		atlas = load("res://shop_atlas.png") as Texture2D
	fill_products()
	refresh_status()
	show()
	services.district.player.active = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func fill_products() -> void:
	for child in products.get_children():
		products.remove_child(child)
		child.queue_free()
	var selling: bool = category == services.FENCE_CATEGORY
	var rows: Array = services.products_for(category, clerk)
	desired_height = 145.0 + maxi(1,ceili(float(rows.size())/3.0))*199.0
	if category == "НЕЛЕГАЛЬНЫЕ ТОВАРЫ":
		desired_height += 66.0
	layout_window()
	if rows.is_empty():
		var empty := Label.new()
		empty.text = "Скупщик принимает слитки золота, ящики из участка и лишнее оружие."
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UI.soft_text(empty,17,UI.MUTED)
		products.add_child(empty)
		return
	for product: Dictionary in rows:
		build_card(product,selling)
	for i in range(rows.size(), 3):
		var spacer := Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		products.add_child(spacer)

func build_card(product: Dictionary, selling: bool) -> void:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel",UI.surface(Color("#172631"),UI.LINE,8))
	products.add_child(card)
	var contents := VBoxContainer.new()
	contents.add_theme_constant_override("separation",6)
	card.add_child(contents)
	var heading := HBoxContainer.new()
	contents.add_child(heading)
	var name_label := Label.new()
	name_label.text = product.label
	name_label.custom_minimum_size.y = 39
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UI.soft_text(name_label,16)
	heading.add_child(name_label)
	var info := Button.new()
	info.text = "?"
	info.tooltip_text = "Для чего нужен предмет"
	info.custom_minimum_size = Vector2(30,28)
	info.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	info.pressed.connect(show_details.bind(product))
	heading.add_child(info)
	var well := PanelContainer.new()
	well.add_theme_stylebox_override("panel",UI.surface(Color("#243847"),Color.TRANSPARENT,3))
	contents.add_child(well)
	var preview := TextureRect.new()
	preview.custom_minimum_size.y = 93
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.texture = Catalog.texture(atlas,Catalog.icon_id(product))
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	well.add_child(preview)
	var button := Button.new()
	button.text = "%s  ·  %s%d ₽" % ["Продать" if selling else "Купить", "+" if selling else "", product.price]
	button.custom_minimum_size.y = 35
	button.pressed.connect(purchase.bind(product))
	contents.add_child(button)

func show_details(product: Dictionary) -> void:
	detail_title.text = product.label
	detail_text.text = Catalog.describe(product)
	details.show()

func layout_window() -> void:
	var half_width := minf(407.0,maxf(135.0,size.x*0.5-18.0))
	var expanded := desired_height + (74.0 if details.visible else 0.0)
	var half_height := minf(expanded*0.5,maxf(100.0,size.y*0.5-20.0))
	box.offset_left = -half_width
	box.offset_right = half_width
	box.offset_top = -half_height
	box.offset_bottom = half_height

func refresh_status() -> void:
	var hero = services.district.player
	status.text = "Наличные  %d ₽" % hero.money
	if hero.bank_account:
		status.text += "     ·     Карта  %d ₽" % hero.bank_balance
	elif payment.get_selected_id() == services.Pay.CARD:
		status.text += "     ·     Откройте счёт у сотрудника банка, чтобы платить картой"
	if category == "НЕЛЕГАЛЬНЫЕ ТОВАРЫ":
		status.text += "\nМастер-ключи %d · милицейские %d · всего %d/3" % [hero.master_keys,hero.police_master_keys,hero.master_keys+hero.police_master_keys]
		status.text += "\nВертолётный ключ %s · подвал %d · бур %d · отмычки %d" % ["есть" if hero.helicopter_key_owned else "нет",hero.station_basement_keys,hero.vault_drills,hero.lockpicks]

func purchase(product: Dictionary) -> void:
	if not is_instance_valid(clerk) or clerk.dead or is_instance_valid(clerk.ragdoll):
		close_menu()
		return
	var result: String = services.buy_product(product, payment.get_selected_id())
	if category == services.FENCE_CATEGORY:
		details.hide()
		fill_products()
	refresh_status()
	status.text += "\n" + result

func close_menu() -> void:
	if not visible:
		return
	hide()
	if is_instance_valid(services) and is_instance_valid(services.district.player):
		services.district.player.active = true
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
