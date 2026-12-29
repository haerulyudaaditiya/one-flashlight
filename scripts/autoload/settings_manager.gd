extends Node

signal settings_changed
signal mouse_sensitivity_changed(value: float)
signal psx_shader_changed(enabled: bool)
signal graphics_quality_changed(quality: int)
signal brightness_changed(value: float)
signal reduce_camera_shake_changed(enabled: bool)
signal profile_changed

enum GraphicsQuality { HIGH = 0, MEDIUM = 1, LOW = 2 }

const SETTINGS_PATH: String = "user://settings.cfg"
const CONFIG_VERSION: int = 4

const DEFAULT_MASTER_VOLUME: float = 1.0
const DEFAULT_BGM_VOLUME: float = 1.0
const DEFAULT_SFX_VOLUME: float = 1.0
const MIN_SENSITIVITY: float = 0.001
const MAX_SENSITIVITY: float = 0.012
const DEFAULT_SENSITIVITY: float = 0.004
const SENSITIVITY_PRESET_LABELS: Array[String] = [
	"Rendah (0.6x)",
	"Sedang (1.0x)",
	"Tinggi (1.5x)",
	"Sangat Tinggi (2.0x)",
]
const SENSITIVITY_PRESET_VALUES: Array[float] = [0.0024, 0.004, 0.006, 0.008]
const DEFAULT_PSX_SHADER_ENABLED: bool = true
const DEFAULT_FULLSCREEN: bool = false
const DEFAULT_REDUCE_CAMERA_SHAKE: bool = false
const DEFAULT_GRAPHICS_QUALITY: int = GraphicsQuality.HIGH
const MIN_BRIGHTNESS: float = 0.0
const MAX_BRIGHTNESS: float = 1.0
const DEFAULT_BRIGHTNESS: float = 0.50
const EXPOSURE_MIN: float = 0.95
const EXPOSURE_MAX: float = 1.75
const DEFAULT_PLAYER_CALLSIGN: String = "KRU-04"
const DEFAULT_SUIT_COLOR_ID: int = 0
const DEFAULT_HEADGEAR_ID: int = 0
const DEFAULT_DIVISION_ID: int = 0
const MAX_CALLSIGN_LENGTH: int = 18

const SUIT_PRESETS: Array[Dictionary] = [
	{
		"name": "Kuning Karsa",
		"tint": Color(1.0, 0.98, 0.92),
		"chest": Color(0.68, 0.56, 0.16),
		"strip": Color(0.95, 0.78, 0.22),
		"sleeve": Color(0.68, 0.56, 0.16),
		"bottom": Color(0.14, 0.13, 0.10)
	},
	{
		"name": "Oranye Evakuasi",
		"tint": Color(1.0, 0.62, 0.42),
		"chest": Color(0.76, 0.34, 0.10),
		"strip": Color(0.98, 0.52, 0.16),
		"sleeve": Color(0.74, 0.34, 0.11),
		"bottom": Color(0.15, 0.11, 0.09)
	},
	{
		"name": "Hijau Biohazard",
		"tint": Color(0.58, 0.88, 0.62),
		"chest": Color(0.18, 0.36, 0.22),
		"strip": Color(0.36, 0.86, 0.44),
		"sleeve": Color(0.20, 0.38, 0.24),
		"bottom": Color(0.09, 0.13, 0.10)
	},
	{
		"name": "Abu Taktis",
		"tint": Color(0.52, 0.56, 0.62),
		"chest": Color(0.20, 0.22, 0.25),
		"strip": Color(0.66, 0.72, 0.78),
		"sleeve": Color(0.20, 0.22, 0.25),
		"bottom": Color(0.09, 0.10, 0.12)
	},
]
const HEADGEAR_NAMES: Array[String] = [
	"Visor Standar",
	"Helm Proyek",
	"Masker Gas B-04",
	"NVG Goggles",
]
const DIVISION_NAMES: Array[String] = [
	"DIVISI OPERASI",
	"TEKNISI LAPANGAN",
	"KEAMANAN B-04",
	"OPERATOR LOGISTIK",
]

var master_volume: float = DEFAULT_MASTER_VOLUME
var bgm_volume: float = DEFAULT_BGM_VOLUME
var sfx_volume: float = DEFAULT_SFX_VOLUME
var mouse_sensitivity: float = DEFAULT_SENSITIVITY
var psx_shader_enabled: bool = DEFAULT_PSX_SHADER_ENABLED
var fullscreen: bool = DEFAULT_FULLSCREEN
var reduce_camera_shake: bool = DEFAULT_REDUCE_CAMERA_SHAKE
var graphics_quality: int = DEFAULT_GRAPHICS_QUALITY
var brightness: float = DEFAULT_BRIGHTNESS
var player_callsign: String = DEFAULT_PLAYER_CALLSIGN
var suit_color_id: int = DEFAULT_SUIT_COLOR_ID
var headgear_id: int = DEFAULT_HEADGEAR_ID
var division_id: int = DEFAULT_DIVISION_ID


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
		reduce_camera_shake = DEFAULT_REDUCE_CAMERA_SHAKE
		graphics_quality = DEFAULT_GRAPHICS_QUALITY
		brightness = DEFAULT_BRIGHTNESS
		player_callsign = DEFAULT_PLAYER_CALLSIGN
		suit_color_id = DEFAULT_SUIT_COLOR_ID
		headgear_id = DEFAULT_HEADGEAR_ID
		division_id = DEFAULT_DIVISION_ID
		return

	master_volume = clampf(float(cfg.get_value("audio", "master_volume", DEFAULT_MASTER_VOLUME)), 0.0, 1.0)
	bgm_volume = clampf(float(cfg.get_value("audio", "bgm_volume", DEFAULT_BGM_VOLUME)), 0.0, 1.0)
	sfx_volume = clampf(float(cfg.get_value("audio", "sfx_volume", DEFAULT_SFX_VOLUME)), 0.0, 1.0)
	mouse_sensitivity = clampf(
		float(cfg.get_value("controls", "mouse_sensitivity", DEFAULT_SENSITIVITY)), MIN_SENSITIVITY, MAX_SENSITIVITY
	)
	psx_shader_enabled = bool(cfg.get_value("video", "psx_shader_enabled", DEFAULT_PSX_SHADER_ENABLED))
	fullscreen = bool(cfg.get_value("video", "fullscreen", DEFAULT_FULLSCREEN))
	reduce_camera_shake = bool(cfg.get_value("video", "reduce_camera_shake", DEFAULT_REDUCE_CAMERA_SHAKE))
	graphics_quality = clampi(int(cfg.get_value("video", "graphics_quality", DEFAULT_GRAPHICS_QUALITY)), 0, 2)
	var raw_brightness := float(cfg.get_value("video", "brightness", DEFAULT_BRIGHTNESS))
	brightness = clampf(raw_brightness, MIN_BRIGHTNESS, MAX_BRIGHTNESS)
	player_callsign = sanitize_callsign(str(cfg.get_value("profile", "player_callsign", DEFAULT_PLAYER_CALLSIGN)))
	suit_color_id = clampi(
		int(cfg.get_value("profile", "suit_color_id", DEFAULT_SUIT_COLOR_ID)), 0, SUIT_PRESETS.size() - 1
	)
	headgear_id = clampi(
		int(cfg.get_value("profile", "headgear_id", DEFAULT_HEADGEAR_ID)), 0, HEADGEAR_NAMES.size() - 1
	)
	division_id = clampi(
		int(cfg.get_value("profile", "division_id", DEFAULT_DIVISION_ID)), 0, DIVISION_NAMES.size() - 1
	)
	var cfg_version := int(cfg.get_value("meta", "config_version", 1))
	var needs_save := false
	if cfg_version < 2:
		brightness = DEFAULT_BRIGHTNESS
		needs_save = true
	if cfg_version < 3:
		master_volume = DEFAULT_MASTER_VOLUME
		bgm_volume = DEFAULT_BGM_VOLUME
		sfx_volume = DEFAULT_SFX_VOLUME
		mouse_sensitivity = SENSITIVITY_PRESET_VALUES[get_sensitivity_preset_index()]
		needs_save = true
	if cfg_version < 4:
		if cfg_version >= 2:
			brightness = clampf((raw_brightness - 0.85) / (1.85 - 0.85), MIN_BRIGHTNESS, MAX_BRIGHTNESS)
		else:
			brightness = DEFAULT_BRIGHTNESS
		needs_save = true
	if needs_save:
		save_settings()


func save_settings() -> Error:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master_volume", master_volume)
	cfg.set_value("audio", "bgm_volume", bgm_volume)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("video", "psx_shader_enabled", psx_shader_enabled)
	cfg.set_value("video", "fullscreen", fullscreen)
	cfg.set_value("video", "reduce_camera_shake", reduce_camera_shake)
	cfg.set_value("video", "graphics_quality", graphics_quality)
	cfg.set_value("video", "brightness", brightness)
	cfg.set_value("profile", "player_callsign", player_callsign)
	cfg.set_value("profile", "suit_color_id", suit_color_id)
	cfg.set_value("profile", "headgear_id", headgear_id)
	cfg.set_value("profile", "division_id", division_id)
	cfg.set_value("meta", "config_version", CONFIG_VERSION)
	return cfg.save(SETTINGS_PATH)


func apply_all_settings() -> void:
	_apply_bus_volume(&"Master", master_volume)
	_apply_bus_volume(&"BGM", bgm_volume)
	_apply_bus_volume(&"SFX", sfx_volume)
	_apply_window_mode()
	mouse_sensitivity_changed.emit(mouse_sensitivity)
	psx_shader_changed.emit(psx_shader_enabled)
	reduce_camera_shake_changed.emit(reduce_camera_shake)
	graphics_quality_changed.emit(graphics_quality)
	brightness_changed.emit(brightness)
	profile_changed.emit()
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


func get_sensitivity_preset_index() -> int:
	var best_idx: int = 0
	var best_diff: float = INF
	for i in range(SENSITIVITY_PRESET_VALUES.size()):
		var diff := absf(mouse_sensitivity - SENSITIVITY_PRESET_VALUES[i])
		if diff < best_diff:
			best_diff = diff
			best_idx = i
	return best_idx


func set_mouse_sensitivity_preset(index: int, auto_save: bool = true) -> void:
	var idx := clampi(index, 0, SENSITIVITY_PRESET_VALUES.size() - 1)
	set_mouse_sensitivity(SENSITIVITY_PRESET_VALUES[idx], auto_save)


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


func set_reduce_camera_shake(enabled: bool, auto_save: bool = true) -> void:
	reduce_camera_shake = enabled
	reduce_camera_shake_changed.emit(reduce_camera_shake)
	if auto_save:
		save_settings()
	settings_changed.emit()


func set_graphics_quality(quality: int, auto_save: bool = true) -> void:
	graphics_quality = clampi(quality, 0, 2)
	graphics_quality_changed.emit(graphics_quality)
	if auto_save:
		save_settings()
	settings_changed.emit()


func set_brightness(value: float, auto_save: bool = true) -> void:
	brightness = clampf(value, MIN_BRIGHTNESS, MAX_BRIGHTNESS)
	brightness_changed.emit(brightness)
	if auto_save:
		save_settings()
	settings_changed.emit()


func get_brightness_exposure() -> float:
	return lerpf(EXPOSURE_MIN, EXPOSURE_MAX, clampf(brightness, MIN_BRIGHTNESS, MAX_BRIGHTNESS))


func sanitize_callsign(raw: String) -> String:
	var clean := ""
	var last_was_space := false
	for i in range(raw.length()):
		var cp := raw.unicode_at(i)
		if cp <= 31 or cp == 127:
			if not last_was_space:
				clean += " "
				last_was_space = true
			continue
		var ch := raw.substr(i, 1)
		if ch == " ":
			if last_was_space:
				continue
			last_was_space = true
		else:
			last_was_space = false
		clean += ch
	clean = clean.strip_edges()
	if clean.length() > MAX_CALLSIGN_LENGTH:
		clean = clean.substr(0, MAX_CALLSIGN_LENGTH).strip_edges()
	return clean if not clean.is_empty() else DEFAULT_PLAYER_CALLSIGN


func set_player_profile(callsign: String, suit_id: int, hg_id: int, div_id: int, auto_save: bool = true) -> void:
	player_callsign = sanitize_callsign(callsign)
	suit_color_id = clampi(suit_id, 0, SUIT_PRESETS.size() - 1)
	headgear_id = clampi(hg_id, 0, HEADGEAR_NAMES.size() - 1)
	division_id = clampi(div_id, 0, DIVISION_NAMES.size() - 1)
	if auto_save:
		save_settings()
	profile_changed.emit()
	settings_changed.emit()


func get_profile_dict() -> Dictionary:
	return {
		"callsign": player_callsign,
		"suit_color_id": suit_color_id,
		"headgear_id": headgear_id,
		"division_id": division_id,
	}


func get_suit_preset(id: int) -> Dictionary:
	var idx := clampi(id, 0, SUIT_PRESETS.size() - 1)
	return SUIT_PRESETS[idx]


func get_headgear_name(id: int) -> String:
	var idx := clampi(id, 0, HEADGEAR_NAMES.size() - 1)
	return HEADGEAR_NAMES[idx]


func get_division_name(id: int) -> String:
	var idx := clampi(id, 0, DIVISION_NAMES.size() - 1)
	return DIVISION_NAMES[idx]


func reset_defaults(auto_save: bool = true) -> void:
	master_volume = DEFAULT_MASTER_VOLUME
	bgm_volume = DEFAULT_BGM_VOLUME
	sfx_volume = DEFAULT_SFX_VOLUME
	mouse_sensitivity = DEFAULT_SENSITIVITY
	psx_shader_enabled = DEFAULT_PSX_SHADER_ENABLED
	fullscreen = DEFAULT_FULLSCREEN
	reduce_camera_shake = DEFAULT_REDUCE_CAMERA_SHAKE
	graphics_quality = DEFAULT_GRAPHICS_QUALITY
	brightness = DEFAULT_BRIGHTNESS
	player_callsign = DEFAULT_PLAYER_CALLSIGN
	suit_color_id = DEFAULT_SUIT_COLOR_ID
	headgear_id = DEFAULT_HEADGEAR_ID
	division_id = DEFAULT_DIVISION_ID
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
	var target_mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != target_mode:
		DisplayServer.window_set_mode(target_mode)
