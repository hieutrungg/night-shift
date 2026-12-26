extends Node
## Autoload "Settings": player preferences, saved to user://settings.cfg.

signal locale_changed(locale: String)

const SAVE_PATH: String = "user://settings.cfg"
const SECTION: String = "settings"
## 3D is drawn with at most this many lines and scaled up (FSR) on bigger screens;
## text and menus stay at full sharpness.
const MAX_3D_LINES: float = 1080.0

var locale: String = GameConfig.DEFAULT_LOCALE
var mouse_sensitivity: float = 0.0025
var master_volume_db: float = 0.0
var player_name: String = ""
var fullscreen: bool = false


func _ready() -> void:
	InputActions.register_defaults()
	load_settings()
	_apply()
	get_window().size_changed.connect(_fit_render_scale)
	_fit_render_scale()
	Sfx.prewarm()


func _exit_tree() -> void:
	Sfx.clear_cache()


func set_locale(new_locale: String) -> void:
	if not GameConfig.SUPPORTED_LOCALES.has(new_locale):
		push_warning("Unsupported locale: %s" % new_locale)
		return
	locale = new_locale
	TranslationServer.set_locale(locale)
	save_settings()
	locale_changed.emit(locale)


func set_mouse_sensitivity(value: float) -> void:
	mouse_sensitivity = clampf(value, 0.0005, 0.01)
	save_settings()


func set_master_volume_db(value: float) -> void:
	master_volume_db = clampf(value, -60.0, 6.0)
	AudioServer.set_bus_volume_db(0, master_volume_db)
	save_settings()


func set_fullscreen(value: bool) -> void:
	fullscreen = value
	_apply_window_mode()
	save_settings()


func set_player_name(value: String) -> void:
	player_name = value.strip_edges()
	save_settings()


func load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) != OK:
		return  # First launch: keep defaults (English).
	var saved_locale: String = config.get_value(SECTION, "locale", GameConfig.DEFAULT_LOCALE)
	if GameConfig.SUPPORTED_LOCALES.has(saved_locale):
		locale = saved_locale
	mouse_sensitivity = config.get_value(SECTION, "mouse_sensitivity", mouse_sensitivity)
	master_volume_db = config.get_value(SECTION, "master_volume_db", master_volume_db)
	player_name = config.get_value(SECTION, "player_name", player_name)
	fullscreen = config.get_value(SECTION, "fullscreen", fullscreen)


func save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value(SECTION, "locale", locale)
	config.set_value(SECTION, "mouse_sensitivity", mouse_sensitivity)
	config.set_value(SECTION, "master_volume_db", master_volume_db)
	config.set_value(SECTION, "player_name", player_name)
	config.set_value(SECTION, "fullscreen", fullscreen)
	var error := config.save(SAVE_PATH)
	if error != OK:
		push_warning("Could not save settings: %s" % error_string(error))


func _apply() -> void:
	TranslationServer.set_locale(locale)
	AudioServer.set_bus_volume_db(0, master_volume_db)
	if fullscreen:
		_apply_window_mode()


func _apply_window_mode() -> void:
	get_window().mode = Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED


func _fit_render_scale() -> void:
	var window := get_window()
	window.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
	window.scaling_3d_scale = minf(MAX_3D_LINES / maxf(window.size.y, 1.0), 1.0)
