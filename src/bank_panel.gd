extends Control

const UI = preload("res://city_ui.gd")
var branch: Node3D
var teller := false
var heading := Label.new()
var card_sum := Label.new()
var wallet := Label.new()
var note := Label.new()
var issue := Button.new()
var actions := VBoxContainer.new()
var amount := LineEdit.new()

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = UI.create_theme()
	var shade := ColorRect.new()
	shade.color = Color("#03151ec0")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel",UI.surface(UI.PANEL,UI.LINE,18,8))
	center.add_child(frame)
	var body := VBoxContainer.new()
	body.custom_minimum_size.x = 416
	body.add_theme_constant_override("separation",10)
	frame.add_child(body)
	UI.soft_text(heading,21,UI.HEALTH)
	body.add_child(heading)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel",UI.surface(Color("#13463f"),Color("#297468"),16,9))
	body.add_child(card)
	var info := VBoxContainer.new()
	card.add_child(info)
	var label := Label.new()
	label.text = "ЛИЧНЫЙ СЧЁТ"
	UI.soft_text(label,15,UI.HEALTH)
	info.add_child(label)
	UI.soft_text(card_sum,33)
	info.add_child(card_sum)
	UI.soft_text(wallet,18)
	body.add_child(wallet)
	issue.text = "Открыть счёт и получить карту"
	issue.custom_minimum_size.y = 42
	issue.pressed.connect(open_account)
	body.add_child(issue)
	body.add_child(actions)
	actions.add_theme_constant_override("separation",8)
	var row := HBoxContainer.new()
	actions.add_child(row)
	amount.placeholder_text = "Сумма в рублях"
	amount.max_length = 9
	amount.size_flags_horizontal = SIZE_EXPAND_FILL
	amount.add_theme_color_override("font_color",UI.TEXT)
	amount.add_theme_stylebox_override("normal",UI.surface(UI.RECESS,UI.LINE,8))
	row.add_child(amount)
	for value in [100,500,1000]:
		var quick := Button.new()
		quick.text = str(value)
		quick.pressed.connect(func(): amount.text = str(value))
		row.add_child(quick)
	var controls := HBoxContainer.new()
	actions.add_child(controls)
	for deposit in [true,false]:
		var button := Button.new()
		button.text = "Внести" if deposit else "Снять"
		button.custom_minimum_size.y = 42
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.pressed.connect(transfer.bind(deposit))
		controls.add_child(button)
	UI.soft_text(note,16,UI.MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.y = 46
	body.add_child(note)
	var close := Button.new()
	close.text = "Завершить  ·  Esc"
	close.pressed.connect(close_menu)
	body.add_child(close)
	hide()

func open_for(bank: Node3D, at_desk: bool) -> void:
	branch = bank
	teller = at_desk
	heading.text = "ФОРУМ БАНК    /    " + ("Отделение" if teller else "Банкомат")
	amount.clear()
	branch.hero.active = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show()
	refresh()

func refresh() -> void:
	var hero = branch.hero
	wallet.text = "Наличные     %d ₽" % hero.money
	card_sum.text = "%d ₽" % hero.bank_balance if hero.bank_account else "Счёт не открыт"
	issue.visible = teller and not hero.bank_account
	actions.visible = hero.bank_account
	if hero.bank_account:
		note.text = "Деньги на счёте сохраняются после смерти. Половина наличных теряется."
	elif teller:
		note.text = "Открытие счёта и выпуск карты бесплатны. Карта действует во всех банкоматах города."
	else:
		note.text = "Откройте счёт у сотрудника за стойкой. Отделение отмечено на карте буквой «Ф»."

func open_account() -> void:
	if not visible or not teller or not branch.at_counter() or branch.hero.bank_account:
		return
	branch.hero.bank_account = true
	refresh()
	note.text = "Карта получена. Теперь вы можете вносить деньги и оплачивать покупки."

func transfer(deposit: bool) -> void:
	if not visible or not branch.accessible(teller):
		close_menu()
		return
	var value := amount.text.strip_edges()
	if not value.is_valid_int() or value.to_int() < 1:
		note.text = "Введите целое число больше нуля."
		return
	if not branch.hero.bank_transfer(value.to_int(),deposit):
		note.text = "Недостаточно наличных." if deposit else "На счёте недостаточно денег."
		return
	refresh()
	note.text = ("Зачислено на счёт  ·  " if deposit else "Выдано наличными  ·  ") + "%d ₽" % value.to_int()
	amount.clear()

func close_menu() -> void:
	if not visible: return
	hide()
	branch.hero.active = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
