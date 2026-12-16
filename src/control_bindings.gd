extends RefCounted

const PATH := "user://controls.cfg"
const ACTIONS := {
	"move_forward":["Вперёд",KEY_W], "move_back":["Назад",KEY_S],
	"move_left":["Влево",KEY_A], "move_right":["Вправо",KEY_D],
	"run":["Бег / турбо",KEY_SHIFT], "crouch":["Присесть / ниже / на дыбы",KEY_CTRL],
	"jump":["Прыжок / выше / ручник",KEY_SPACE], "interact":["Взаимодействие",KEY_F],
	"fly":["Полёт",KEY_ALT], "camera":["Камера",KEY_V],
	"shoulder":["Сменить плечо",KEY_X],
	"reload":["Перезарядка",KEY_R], "tram_doors":["Двери трамвая",KEY_G],
	"map":["Карта",KEY_M], "wheel":["Колесо оружия",KEY_TAB],
	"inspect_map":["Курсор миникарты",KEY_Z],
	"weapon_1":["Кулаки",KEY_1], "weapon_2":["Нож",KEY_2],
	"weapon_3":["Пистолет",KEY_3], "weapon_4":["М4",KEY_4],
	"home":["На старт",KEY_F8], "fullscreen":["Полный экран",KEY_F11],
	"attack":["Атака / выстрел",MOUSE_BUTTON_LEFT,true],
	"secondary":["Правая рука / прицел",MOUSE_BUTTON_RIGHT,true]
}

static func make_event(code:int, mouse:=false) -> InputEvent:
	if mouse:
		var button:=InputEventMouseButton.new()
		button.button_index=code
		return button
	var key:=InputEventKey.new()
	key.physical_keycode=code
	return key

static func setup() -> void:
	var config:=ConfigFile.new()
	config.load(PATH)
	for action in ACTIONS:
		if not InputMap.has_action(action):InputMap.add_action(action)
		InputMap.action_erase_events(action)
		var spec:Array=ACTIONS[action]
		var code:int=int(config.get_value("keys",action,spec[1]))
		var mouse:bool=bool(config.get_value("mouse",action,spec.size()>2 and spec[2]))
		InputMap.action_add_event(action,make_event(code,mouse))

static func rebind(action:String, event:InputEvent) -> Error:
	var binding:InputEvent
	if event is InputEventKey:
		var code:int=event.physical_keycode if event.physical_keycode!=0 else event.keycode
		if code==0 or code==KEY_ESCAPE:return ERR_INVALID_PARAMETER
		binding=make_event(code)
	elif event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_MIDDLE,MOUSE_BUTTON_XBUTTON1,MOUSE_BUTTON_XBUTTON2]:
		binding=make_event(event.button_index,true)
	else:return ERR_INVALID_PARAMETER
	var previous:InputEvent=InputMap.action_get_events(action)[0]
	for other in ACTIONS:
		if other!=action and InputMap.action_has_event(other,binding):
			InputMap.action_erase_events(other)
			InputMap.action_add_event(other,previous)
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action,binding)
	return save()

static func save() -> Error:
	var config:=ConfigFile.new()
	for action in ACTIONS:
		var event:InputEvent=InputMap.action_get_events(action)[0]
		config.set_value("keys",action,event.button_index if event is InputEventMouseButton else event.physical_keycode)
		config.set_value("mouse",action,event is InputEventMouseButton)
	return config.save(PATH)

static func display(action:String) -> String:
	var event:InputEvent=InputMap.action_get_events(action)[0]
	if event is InputEventMouseButton:
		return {1:"ЛКМ",2:"ПКМ",3:"СКМ",8:"Мышь 4",9:"Мышь 5"}.get(event.button_index,"Мышь")
	return OS.get_keycode_string(event.physical_keycode)
