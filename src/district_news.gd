extends PanelContainer

const UI = preload("res://city_ui.gd")
const Controls = preload("res://control_bindings.gd")

signal closed
var scroll := ScrollContainer.new()
var back := Button.new()
var camera_text: Label

func _ready() -> void:
	add_theme_stylebox_override("panel",UI.surface(UI.PANEL,UI.LINE,0,0))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",0)
	add_child(column)
	var banner := Control.new()
	banner.custom_minimum_size.y = 158
	column.add_child(banner)
	var photo := TextureRect.new()
	photo.texture = preload("res://menu_photos/reserve.png")
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	banner.add_child(photo)
	photo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var wash := GradientTexture2D.new()
	wash.gradient = Gradient.new()
	wash.gradient.colors = PackedColorArray([Color("#091522fc"),Color("#0c172200")])
	wash.fill_to = Vector2(0.94,0.12)
	wash.width = 256
	wash.height = 16
	var shade := TextureRect.new()
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.texture = wash
	banner.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tag := text_line(banner,"НОВОСТИ   /   16 ДЕКАБРЯ 2026",16,UI.ALERT)
	tag.position = Vector2(24,28)
	var title := text_line(banner,"Золотой резерв",40,UI.TEXT)
	title.position = Vector2(22,58)
	back.text = "Назад"
	back.pressed.connect(func():closed.emit())
	banner.add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	back.offset_left = -118
	back.offset_right = -20
	back.offset_top = 18
	back.offset_bottom = 60
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for edge in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_"+edge,24)
	scroll.add_child(margin)
	var feed := VBoxContainer.new()
	feed.add_theme_constant_override("separation",17)
	margin.add_child(feed)
	entry(feed,"01","Банк «Форум»","Бур откроет хранилище за 15 секунд. Пока он работает, можно отойти. Сразу после установки вы получите три звезды розыска.")
	entry(feed,"02","Восемь ячеек","У барыги появились отмычки по 75 ₽. На каждую ячейку уходит одна отмычка. Внутри вы найдёте от 500 до 800 ₽ или один из ключей.")
	entry(feed,"03","За решёткой","В арсенале участка с вероятностью 30% появляется ключ от золотого резерва. Он одноразовый, с собой можно взять только один. За решёткой лежат четыре слитка. Скупщик платит по 5 000 ₽ за каждый.")
	entry(feed,"04","Пять звёзд","Открытие решётки с золотом поднимает розыск до пяти звёзд. С участка к банку вылетают три вертолёта, если в этой погоне ещё остались свободные экипажи.")
	entry(feed,"05","На дороге","При сильном ударе водитель вылетает из седла, а мотоцикл отлетает и кувыркается отдельно. Это работает и для игрока, и для жителей района. Попадания по кузову теперь повреждают машины.")
	camera_text = entry(feed,"06","Камера и управление","")
	entry(feed,"07","Алкомаркеты","Эффекты пива, шампанского и коньяка теперь длятся одну минуту.")
	entry(feed,"08","Производительность","Движок пропускает участки дорог вне поля зрения. Дальние маршруты и движения прохожих обновляются реже. Оцепление появляется поэтапно, а подсказки меньше нагружают игру.")

	entry(feed,"09","Розыск","Если звёзды мигают 15 секунд подряд, розыск снимается. Когда вас снова узнают, отсчёт прерывается.")
	entry(feed,"10","Транспорт и патрули","Водители пропускают пройденные точки объезда. Попадания по мотоциклистам учитываются отдельно от повреждений байка. Исправлена ошибка при падении экипажа вертолёта.")
	entry(feed,"11","Ключ от банка","Нажмите F1, введите key и нажмите Enter, чтобы получить одноразовый ключ от решётки с золотом в банке.")
	entry(feed,"12","Оцепление банка","12 бронемашин окружают вход. После предупреждения в рупор у вас есть 5 секунд на сдачу. Выйдите через главный вход, и вас арестуют с изъятием всех предметов. Если останетесь или выстрелите по полиции, спецназ откроет огонь. За погоню с участка вылетает до пяти вертолётов.")
	entry(feed,"13","Бронепластины","В оружейном магазине появились пластины за 15 ₽. Откройте расходники через Tab, чтобы восстановить до 50 единиц брони. Если броня упала до нуля, понадобится новый жилет.")
	entry(feed,"14","Полный комплект","Нажмите F1 и введите kit, чтобы получить всё оружие, полный бронежилет, 25 пластин, 30 таблеток и 10 гранат.")
	entry(feed,"15","Перезарядка","Попадания больше не сбрасывают перезарядку. Если вас сбили с ног, она продолжится, когда вы встанете.")
	entry(feed,"16","Спецназ и скорая","У спецназа появились броневики с непробиваемыми стёклами. Бойцы с М4 стреляют короткими очередями и иногда бросают гранаты. У скорой теперь отдельная кабина, а водитель одет в форму бригады.")
	entry(feed,"17","Метки и погоня в ТЦ","Удерживай %s для курсора миникарты. Наведи его на метку на секунду, чтобы увидеть описание, сложность ограбления и добычу. Подсказки работают и на большой карте. Милиция теперь преследует тебя на обоих этажах ТЦ." % Controls.display("inspect_map"))
	entry(feed,"18","Новый облик снаряжения","У каждого оружия теперь своя модель. На витринах и в арсенале видно ту же отделку, что и в руках. Бронежилеты игрока и спецназа получили объёмные карманы, ремни и нашивки.")
	entry(feed,"19","Турбо и трюки","Спорткар разгоняется до 160 км/ч. Нажми %s для пяти секунд турбо до 200 км/ч. Перезарядка занимает 15 секунд. На мотоцикле зажми %s для езды на заднем колесе. После 13 секунд на высокой скорости можно потерять равновесие." % [Controls.display("run"),Controls.display("crouch")])
	entry(feed,"20","Новые коды F1","car — случайная машина, scar — спорткар, bike — мотоцикл, heli — личный вертолёт без ключа и розыска за посадку. rocketgun выдаёт ракетный пулемёт. В колесе меняй варианты клавишей 2. Код ui скрывает и возвращает интерфейс.")

func open() -> void:
	camera_text.text = "Клавиша %s меняет плечо камеры от третьего лица. При прицеливании персонаж идёт медленнее. У М4 и АК появилась лёгкая отдача, у пулемёта она сильнее." % Controls.display("shoulder")
	show()
	scroll.scroll_vertical = 0
	back.grab_focus()

func text_line(parent: Control, words: String, points: int, tint: Color) -> Label:
	var label := Label.new()
	label.text = words
	label.add_theme_font_size_override("font_size",points)
	label.add_theme_color_override("font_color",tint)
	parent.add_child(label)
	return label

func entry(feed: VBoxContainer, index: String, title: String, words: String) -> Label:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",18)
	feed.add_child(row)
	var number := text_line(row,index,20,UI.ALERT)
	number.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var copy := VBoxContainer.new()
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(copy)
	text_line(copy,title,22,UI.ACCENT)
	var body := text_line(copy,words,18,UI.TEXT)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_constant_override("line_spacing",2)
	return body
