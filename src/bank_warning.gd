extends PanelContainer

const UI = preload("res://city_ui.gd")
var seconds := Label.new()
var bar := ProgressBar.new()
var voice := AudioStreamPlayer.new()

func _ready() -> void:
	hide()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UI.create_theme()
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	offset_left = -212
	offset_right = 212
	offset_top = 78
	add_theme_stylebox_override("panel",UI.surface(UI.PANEL,UI.LINE,14))
	var content := VBoxContainer.new()
	add_child(content)
	var row := HBoxContainer.new()
	content.add_child(row)
	row.add_theme_constant_override("separation",14)
	seconds.custom_minimum_size.x = 48
	seconds.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	seconds.add_theme_font_size_override("font_size",38)
	row.add_child(seconds)
	var text := VBoxContainer.new()
	row.add_child(text)
	var message := Label.new()
	message.text = "Выходи, или мы откроем огонь!"
	message.add_theme_font_size_override("font_size",21)
	text.add_child(message)
	var hint := Label.new()
	hint.text = "Выйдите через главный вход, чтобы сдаться"
	hint.add_theme_color_override("font_color",UI.MUTED)
	hint.add_theme_font_size_override("font_size",16)
	text.add_child(hint)
	bar.custom_minimum_size.y = 4
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.step = 0.001
	bar.add_theme_stylebox_override("background",UI.surface(UI.LINE))
	bar.add_theme_stylebox_override("fill",UI.surface(UI.ALERT))
	content.add_child(bar)
	voice.stream = preload("res://audio/bank_warning.wav")
	voice.bus = "Voices"
	add_child(voice)

func start() -> void:
	voice.play()
	show()

func display(left: float, duration: float, active: bool) -> void:
	visible = active
	voice.stream_paused = not active
	bar.value = left / duration
	var caption := str(ceili(left))
	if seconds.text != caption:
		seconds.text = caption
		seconds.add_theme_color_override("font_color",Color("#ff8372") if left<=2.0 else UI.ALERT)

func stop() -> void:
	hide()
	voice.stop()
	voice.stream_paused = false
