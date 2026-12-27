extends Node

signal settings_changed
signal mouse_sensitivity_changed(value: float)
signal psx_shader_changed(enabled: bool)
signal graphics_quality_changed(quality: int)

enum GraphicsQuality { HIGH = 0, MEDIUM = 1, LOW = 2 }

const SETTINGS_PATH: String = "user://settings.cfg"

const DEFAULT_MASTER_VOLUME: float = 0.85
const DEFAULT_BGM_VOLUME: float = 0.70
const DEFAULT_SFX_VOLUME: float = 0.85
const MIN_SENSITIVITY: float = 0.001
const MAX_SENSITIVITY: float = 0.012
const DEFAULT_SENSITIVITY: float = 0.004
const DEFAULT_PSX_SHADER_ENABLED: bool = true
const DEFAULT_FULLSCREEN: bool = false
const DEFAULT_GRAPHICS_QUALITY: int = GraphicsQuality.HIGH

var master_volume: float = DEFAULT_MASTER_VOLUME
var bgm_volume: float = DEFAULT_BGM_VOLUME
var sfx_volume: float = DEFAULT_SFX_VOLUME
var mouse_sensitivity: float = DEFAULT_SENSITIVITY
var psx_shader_enabled: bool = DEFAULT_PSX_SHADER_ENABLED
var fullscreen: bool = DEFAULT_FULLSCREEN
var graphics_quality: int = DEFAULT_GRAPHICS_QUALITY


func _ready() -> void:
	load_settings()
	apply_all_settings()


func load_settings() -> void:
	var cfg := ConfigFile.new()
	var err := cfg.load(SETTINGS_PATH)
	if err != OK:
		master_volume = DEFAULT_MASTER_VOLUME
		bgm_volume = DEFAULT_BGM_VOLUME
		sfx_volume = DEFAULT_SFX_VOLUME
		mouse_sensitivity = DEFAULT_SENSITIVITY
		psx_shader_enabled = DEFAULT_PSX_SHADER_ENABLED
		fullscreen = DEFAULT_FULLSCREEN
		graphics_quality = DEFAULT_GRAPHICS_QUALITY
		return

	master_volume = clampf(float(cfg.get_value("audio", "master_volume", DEFAULT_MASTER_VOLUME)), 0.0, 1.0)
	bgm_volume = clampf(float(cfg.get_value("audio", "bgm_volume", DEFAULT_BGM_VOLUME)), 0.0, 1.0)
	sfx_volume = clampf(float(cfg.get_value("audio", "sfx_volume", DEFAULT_SFX_VOLUME)), 0.0, 1.0)
	mouse_sensitivity = clampf(
		float(cfg.get_value("controls", "mouse_sensitivity", DEFAULT_SENSITIVITY)),
		MIN_SENSITIVITY,
		MAX_SENSITIVITY
	)
	psx_shader_enabled = bool(cfg.get_value("video", "psx_shader_enabled", DEFAULT_PSX_SHADER_ENABLED))
	fullscreen = bool(cfg.get_value("video", "fullscreen", DEFAULT_FULLSCREEN))
	graphics_quality = clampi(int(cfg.get_value("video", "graphics_quality", DEFAULT_GRAPHICS_QUALITY)), 0, 2)


func save_settings() -> Error:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master_volume", master_volume)
	cfg.set_value("audio", "bgm_volume", bgm_volume)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("video", "psx_shader_enabled", psx_shader_enabled)
	cfg.set_value("video", "fullscreen", fullscreen)
	cfg.set_value("video", "graphics_quality", graphics_quality)
	return cfg.save(SETTINGS_PATH)


func apply_all_settings() -> void:
	_apply_bus_volume(&"Master", master_volume)
	_apply_bus_volume(&"BGM", bgm_volume)
	_apply_bus_volume(&"SFX", sfx_volume)
	_apply_window_mode()
	mouse_sensitivity_changed.emit(mouse_sensitivity)
	psx_shader_changed.emit(psx_shader_enabled)
	graphics_quality_changed.emit(graphics_quality)
	settings_changed.emit()


func set_master_volume(value: float, auto_save: bool = true) -> void:
	master_volume = clampf(value, 0.0, 1.0)
	_apply_bus_volume(&"Master", master_volume)
	if auto_save:
		save_settings()
	settings_changed.emit()


func set_bgm_volume(value: float, auto_save: bool = true) -> void:
	bgm_volume = clampf(value, 0.0, 1.0)
	_apply_bus_volume(&"BGM", bgm_volume)
	if auto_save:
		save_settings()
	settings_changed.emit()


func set_sfx_volume(value: float, auto_save: bool = true) -> void:
	sfx_volume = clampf(value, 0.0, 1.0)
	_apply_bus_volume(&"SFX", sfx_volume)
	if auto_save:
		save_settings()
	settings_changed.emit()


func set_mouse_sensitivity(value: float, auto_save: bool = true) -> void:
	mouse_sensitivity = clampf(value, MIN_SENSITIVITY, MAX_SENSITIVITY)
	mouse_sensitivity_changed.emit(mouse_sensitivity)
	if auto_save:
		save_settings()
	settings_changed.emit()


func set_psx_shader_enabled(enabled: bool, auto_save: bool = true) -> void:
	psx_shader_enabled = enabled
	psx_shader_changed.emit(psx_shader_enabled)
	if auto_save:
		save_settings()
	settings_changed.emit()


func set_fullscreen(enabled: bool, auto_save: bool = true) -> void:
	fullscreen = enabled
	_apply_window_mode()
	if auto_save:
		save_settings()
	settings_changed.emit()


func set_graphics_quality(quality: int, auto_save: bool = true) -> void:
	graphics_quality = clampi(quality, 0, 2)
	graphics_quality_changed.emit(graphics_quality)
	if auto_save:
		save_settings()
	settings_changed.emit()


func reset_defaults(auto_save: bool = true) -> void:
	master_volume = DEFAULT_MASTER_VOLUME
	bgm_volume = DEFAULT_BGM_VOLUME
	sfx_volume = DEFAULT_SFX_VOLUME
	mouse_sensitivity = DEFAULT_SENSITIVITY
	psx_shader_enabled = DEFAULT_PSX_SHADER_ENABLED
	fullscreen = DEFAULT_FULLSCREEN
	graphics_quality = DEFAULT_GRAPHICS_QUALITY
	apply_all_settings()
	if auto_save:
		save_settings()


func _apply_bus_volume(bus_name: StringName, linear_val: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	var v := clampf(linear_val, 0.0, 1.0)
	AudioServer.set_bus_mute(idx, v <= 0.0001)
	AudioServer.set_bus_volume_db(idx, -80.0 if v <= 0.0001 else linear_to_db(v))


func _apply_window_mode() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var target_mode := (
		DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	)
	if DisplayServer.window_get_mode() != target_mode:
		DisplayServer.window_set_mode(target_mode)
