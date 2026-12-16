extends RefCounted

const SAVE_PATH := "user://graphics.cfg"
const DEFAULT_INDEX := 2
const DISTANCES := [160.0, 320.0, 600.0, 1200.0, 2400.0]
const NAMES := ["Минимальная", "Низкая", "Средняя", "Высокая", "Максимальная"]
const SHADOW_DISTANCES := [42.0, 62.0, 88.0, 112.0, 145.0]
const MENU_SHADOW_DISTANCE := 88.0
const ANTIALIAS_NAMES := ["Выключено", "MSAA 2×", "MSAA 4×", "MSAA 8×"]

const TRAFFIC_RANGES := [90.0, 130.0, 180.0, 240.0]
const TRAFFIC_COUNTS := [10, 18, 28, 40]
const PEDESTRIAN_COUNTS := [10, 18, 28, 40]
const TRAFFIC_NAMES := ["Низкая", "Средняя", "Высокая", "Максимальная"]
var traffic_distance := 1
var traffic_density := 1
const RENDER_SCALES := [1.0,0.85,0.75,0.60]
var scale_index := 0
var shadows := true
var antialias_index := 0
var index := DEFAULT_INDEX
var save_path := SAVE_PATH
var mouse_sensitivity := 0.003
var hit_markers := true
const SOUND_BUSES := ["Master", "Effects", "Voices"]
var sound_levels := [1.0, 1.0, 1.0]

func setup_sound() -> void:
	for bus_name in SOUND_BUSES:
		if AudioServer.get_bus_index(bus_name) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus_name)
	for index in SOUND_BUSES.size():
		set_volume(index, sound_levels[index])

func set_volume(index: int, value: float) -> void:
	sound_levels[index] = clampf(value, 0.0, 1.0)
	var bus := AudioServer.get_bus_index(SOUND_BUSES[index])
	AudioServer.set_bus_mute(bus, value <= 0.0)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(value, 0.001)))

func load_preferences() -> void:
	var config := ConfigFile.new()
	if config.load(save_path) != OK:
		return
	var stored: Variant = config.get_value("graphics", "draw_distance_index", DEFAULT_INDEX)
	if stored is int:
		index = clampi(stored, 0, DISTANCES.size() - 1)
	scale_index = clampi(int(config.get_value("graphics","scale_index",0)),0,RENDER_SCALES.size()-1)
	shadows = bool(config.get_value("graphics","shadows",true))
	traffic_density = clampi(int(config.get_value("graphics","traffic_density",1)),0,TRAFFIC_COUNTS.size()-1)
	var stored_aa: Variant = config.get_value("graphics", "antialias_index", 0)
	if stored_aa is int:
		antialias_index = clampi(stored_aa, 0, ANTIALIAS_NAMES.size()-1)
	mouse_sensitivity=clampf(float(config.get_value("controls","mouse_sensitivity",0.003)),0.0005,0.008)
	hit_markers=bool(config.get_value("controls","hit_markers",true))
	for index in SOUND_BUSES.size():
		sound_levels[index] = clampf(float(config.get_value("sound", SOUND_BUSES[index], 1.0)), 0.0, 1.0)

func save_preferences() -> Error:
	var config := ConfigFile.new()
	config.set_value("graphics", "draw_distance_index", index)
	config.set_value("graphics", "antialias_index", antialias_index)
	config.set_value("graphics", "scale_index", scale_index)
	config.set_value("graphics", "shadows", shadows)
	config.set_value("graphics", "traffic_density", traffic_density)
	config.set_value("controls","mouse_sensitivity",mouse_sensitivity)
	config.set_value("controls","hit_markers",hit_markers)
	for index in SOUND_BUSES.size():
		config.set_value("sound", SOUND_BUSES[index], sound_levels[index])
	return config.save(save_path)

func traffic_range() -> float:
	return TRAFFIC_RANGES[traffic_distance]

func car_budget() -> int:
	return TRAFFIC_COUNTS[traffic_density]

func pedestrian_budget() -> int:
	return PEDESTRIAN_COUNTS[traffic_density]

func apply(camera: Camera3D, environment: Environment, sun: DirectionalLight3D) -> void:
	camera.far = DISTANCES[index]
	environment.fog_density = maxf(0.00064, 1.35 / camera.far)
	sun.directional_shadow_max_distance = SHADOW_DISTANCES[index]

func apply_antialiasing(viewport: Viewport) -> void:
	viewport.scaling_3d_scale = RENDER_SCALES[scale_index]
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	var levels := [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_8X]
	viewport.msaa_3d = levels[clampi(antialias_index,0,levels.size()-1)]
