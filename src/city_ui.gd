extends RefCounted

const FONT = preload("res://city_font.tres")
const INK := Color("#0c1118")
const PANEL := Color("#111a24f0")
const RECESS := Color("#0b131be8")
const LINE := Color("#435565")
const TEXT := Color("#edf4f8")
const MUTED := Color("#a5bac8")
const ACCENT := Color("#9ae3ff")
const HEALTH := Color("#92e1b5")
const ARMOR := Color("#7dbdf6")
const ALERT := Color("#ffcf83")
const ROUTE := Color("#a5eaff")

static func surface(fill: Color, stroke := Color.TRANSPARENT, padding := 0, radius := 3) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = stroke
	style.set_border_width_all(0 if stroke.a <= 0.0 else 1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = padding
	style.content_margin_right = padding
	style.content_margin_top = padding * 0.57
	style.content_margin_bottom = padding * 0.57
	return style

static func create_theme() -> Theme:
	var skin := Theme.new()
	skin.default_font = FONT
	skin.default_font_size = 17
	skin.set_color("font_color", "Label", TEXT)
	var normal := surface(Color("#182631"), Color("#354958"), 13)
	var hover := surface(Color("#23404f"), Color("#719fb0"), 13)
	var selected := surface(Color("#214252"), ACCENT, 13)
	var focus := surface(Color.TRANSPARENT, ACCENT, 13)
	focus.draw_center = false
	var disabled := surface(Color("#121d26"), Color("#283947"), 13)
	for control in ["Button", "OptionButton", "CheckButton"]:
		for pair in [["normal",normal],["hover",hover],["pressed",selected],["hover_pressed",selected],["focus",focus],["disabled",disabled]]:
			skin.set_stylebox(pair[0], control, pair[1])
		for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
			skin.set_color(state, control, TEXT)
		skin.set_color("font_disabled_color", control, Color("#81919e"))
	skin.set_stylebox("panel", "PanelContainer", surface(PANEL, LINE, 13))
	skin.set_stylebox("normal", "LineEdit", normal)
	skin.set_stylebox("focus", "LineEdit", focus)
	skin.set_color("font_color", "LineEdit", TEXT)
	skin.set_color("font_placeholder_color", "LineEdit", MUTED)
	skin.set_stylebox("panel", "TabContainer", surface(RECESS, LINE, 14))
	skin.set_stylebox("tab_selected", "TabContainer", selected)
	skin.set_stylebox("tab_unselected", "TabContainer", normal)
	skin.set_stylebox("tab_hovered", "TabContainer", hover)
	skin.set_stylebox("tab_focus", "TabContainer", focus)
	skin.set_color("font_selected_color", "TabContainer", ACCENT)
	skin.set_color("font_unselected_color", "TabContainer", MUTED)
	skin.set_stylebox("panel", "PopupMenu", surface(PANEL, LINE, 8))
	skin.set_stylebox("hover", "PopupMenu", hover)
	skin.set_color("font_color", "PopupMenu", TEXT)
	var track := surface(INK, LINE, 0)
	var filled := surface(ACCENT, Color.TRANSPARENT, 0)
	for style in [track, filled]:
		style.content_margin_top = 3
		style.content_margin_bottom = 3
	skin.set_stylebox("slider", "HSlider", track)
	skin.set_stylebox("grabber_area", "HSlider", filled)
	skin.set_stylebox("grabber_area_highlight", "HSlider", filled)
	return skin

static func soft_text(label: Label, pixels: int, color := TEXT) -> void:
	label.add_theme_font_size_override("font_size", pixels)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE

static func wheel_scale(view: Vector2) -> float:
	return clampf(minf(view.x/825.0,view.y/550.0),0.60,1.08)

static func marker(canvas: CanvasItem, at: Vector2, symbol: String, tint: Color, radius: float) -> void:
	if symbol == "▲":
		canvas.draw_circle(at,radius+2.0,INK,true,-1.0,true)
		var arrow := PackedVector2Array([at+Vector2(0,-radius),at+Vector2(radius*0.8,radius*0.7),at+Vector2(0,radius*0.34),at+Vector2(-radius*0.8,radius*0.7)])
		canvas.draw_colored_polygon(arrow,tint)
	elif symbol in ["◆", "✦"]:
		var shape := PackedVector2Array([at + Vector2(0,-radius),at + Vector2(radius,0),at + Vector2(0,radius),at + Vector2(-radius,0)])
		canvas.draw_colored_polygon(shape, INK)
		shape.append(shape[0])
		canvas.draw_polyline(shape, tint, 1.5, true)
		canvas.draw_circle(at, 2.0, tint, true, -1.0, true)
	else:
		canvas.draw_circle(at, radius+1.0, INK, true, -1.0, true)
		canvas.draw_arc(at, radius, 0, TAU, 24, tint, 1.2, true)
		canvas.draw_string(FONT, at+Vector2(-radius, radius*0.49), symbol, HORIZONTAL_ALIGNMENT_CENTER, radius*2, roundi(radius*1.55), tint)
