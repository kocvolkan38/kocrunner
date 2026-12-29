class_name UiPrefs
extends RefCounted
## Cihaza ait ayarlar (user://settings.cfg) + InputMap kurulumu.

const FILE := "user://settings.cfg"

static var scale: float = 1.0
static var dynamic_hud: bool = true
static var force_touch: bool = false
static var steer_sens: float = 0.72
static var cam_zoom: float = 1.0
static var realistic_damage: bool = true
static var day_night_cycle: bool = true

static func setup() -> void:
	_setup_input_map()
	var cfg := ConfigFile.new()
	if cfg.load(FILE) == OK:
		scale = clampf(float(cfg.get_value("ui", "scale", 1.0)), 0.8, 1.25)
		dynamic_hud = bool(cfg.get_value("ui", "dynamic_hud", true))
		force_touch = bool(cfg.get_value("ui", "force_touch", false))
		steer_sens = clampf(float(cfg.get_value("drive", "steer_sens", 0.72)), 0.35, 1.15)
		cam_zoom = clampf(float(cfg.get_value("camera", "zoom", 1.0)), 0.65, 1.45)
		realistic_damage = bool(cfg.get_value("sim", "realistic_damage", true))
		day_night_cycle = bool(cfg.get_value("sim", "day_night_cycle", true))
		RetroAudio.master_volume = clampf(float(cfg.get_value("audio", "master", 0.85)), 0.0, 1.0)
		RetroAudio.sfx_volume = clampf(float(cfg.get_value("audio", "sfx", 0.90)), 0.0, 1.0)
		RetroAudio.music_volume = clampf(float(cfg.get_value("audio", "music", 0.55)), 0.0, 1.0)
		RetroAudio.muted = bool(cfg.get_value("audio", "muted", false))
		RetroAudio.music_muted = bool(cfg.get_value("audio", "music_muted", false))

static func save() -> void:
	var cfg := ConfigFile.new()
	cfg.load(FILE)
	cfg.set_value("ui", "scale", scale)
	cfg.set_value("ui", "dynamic_hud", dynamic_hud)
	cfg.set_value("ui", "force_touch", force_touch)
	cfg.set_value("drive", "steer_sens", steer_sens)
	cfg.set_value("camera", "zoom", cam_zoom)
	cfg.set_value("sim", "realistic_damage", realistic_damage)
	cfg.set_value("sim", "day_night_cycle", day_night_cycle)
	cfg.set_value("audio", "master", RetroAudio.master_volume)
	cfg.set_value("audio", "sfx", RetroAudio.sfx_volume)
	cfg.set_value("audio", "music", RetroAudio.music_volume)
	cfg.set_value("audio", "muted", RetroAudio.muted)
	cfg.set_value("audio", "music_muted", RetroAudio.music_muted)
	cfg.save(FILE)

static func has_touch_screen() -> bool:
	return DisplayServer.is_touchscreen_available()

static func is_touch() -> bool:
	return force_touch or has_touch_screen()

static func _bind_keys(action: String, key_list: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	else:
		InputMap.action_erase_events(action)
	for k in key_list:
		var ev := InputEventKey.new()
		ev.physical_keycode = k as Key
		InputMap.action_add_event(action, ev)

static func _setup_input_map() -> void:
	_bind_keys("move_up", [KEY_W, KEY_UP])
	_bind_keys("move_down", [KEY_S, KEY_DOWN])
	_bind_keys("move_left", [KEY_A, KEY_LEFT])
	_bind_keys("move_right", [KEY_D, KEY_RIGHT])
	_bind_keys("handbrake", [KEY_SPACE])
	_bind_keys("awd_toggle", [KEY_Q])
	_bind_keys("difflock_toggle", [KEY_Z])
	_bind_keys("winch", [KEY_F, KEY_V])
	_bind_keys("gear_up", [KEY_R])
	_bind_keys("gear_down", [KEY_T])
	_bind_keys("interact", [KEY_E])
	_bind_keys("open_map", [KEY_M])
	_bind_keys("open_garage", [KEY_G])
	_bind_keys("open_missions", [KEY_J])
	_bind_keys("quick_save", [KEY_F5])
	_bind_keys("horn", [KEY_H])
	_bind_keys("pause", [KEY_ESCAPE])
	_bind_keys("camera_zoom_in", [KEY_EQUAL, KEY_KP_ADD])
	_bind_keys("camera_zoom_out", [KEY_MINUS, KEY_KP_SUBTRACT])
