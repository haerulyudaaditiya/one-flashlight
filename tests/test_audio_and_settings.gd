extends SceneTree

const AUDIO_EXTENSIONS: Array[String] = [".wav", ".ogg", ".mp3"]

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	_check_audio_assets()
	_check_settings_defaults()
	print("Audio and settings: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _expect(condition: bool, label: String) -> void:
	if condition:
		_passed += 1
		print("PASS: %s" % label)
	else:
		_failed += 1
		push_error("FAIL: %s" % label)
		print("FAIL: %s" % label)


func _find_audio_file(dir_path: String, stream_name: StringName) -> bool:
	for ext: String in AUDIO_EXTENSIONS:
		var full_path: String = dir_path + String(stream_name) + ext
		if ResourceLoader.exists(full_path):
			return true
	return false


func _check_audio_assets() -> void:
	var audio_script := load("res://scripts/autoload/audio_manager.gd") as GDScript
	if audio_script == null:
		_expect(false, "Load audio_manager.gd")
		return
	var constants: Dictionary = audio_script.get_script_constant_map()
	var bgm_dir: String = str(constants.get("BGM_DIR", ""))
	var sfx_dir: String = str(constants.get("SFX_DIR", ""))
	var bgm_names: Array = constants.get("BGM_NAMES", [])
	var sfx_names: Array = constants.get("SFX_NAMES", [])

	_expect(not bgm_names.is_empty(), "BGM_NAMES is non-empty")
	_expect(not sfx_names.is_empty(), "SFX_NAMES is non-empty")

	for track_name in bgm_names:
		var exists := _find_audio_file(bgm_dir, track_name)
		_expect(exists, "BGM exists: %s" % String(track_name))

	for sfx_name in sfx_names:
		var exists := _find_audio_file(sfx_dir, sfx_name)
		_expect(exists, "SFX exists: %s" % String(sfx_name))


func _check_settings_defaults() -> void:
	var settings_script := load("res://scripts/autoload/settings_manager.gd") as GDScript
	if settings_script == null:
		_expect(false, "Load settings_manager.gd")
		return
	var c: Dictionary = settings_script.get_script_constant_map()

	var master_vol := float(c.get("DEFAULT_MASTER_VOLUME", -1.0))
	var bgm_vol := float(c.get("DEFAULT_BGM_VOLUME", -1.0))
	var sfx_vol := float(c.get("DEFAULT_SFX_VOLUME", -1.0))
	_expect(is_equal_approx(master_vol, 1.0), "DEFAULT_MASTER_VOLUME == 1.0")
	_expect(is_equal_approx(bgm_vol, 1.0), "DEFAULT_BGM_VOLUME == 1.0")
	_expect(is_equal_approx(sfx_vol, 1.0), "DEFAULT_SFX_VOLUME == 1.0")

	var cfg_ver := int(c.get("CONFIG_VERSION", 0))
	_expect(cfg_ver >= 4, "CONFIG_VERSION >= 4")

	var sens_labels: Array = c.get("SENSITIVITY_PRESET_LABELS", [])
	var sens_values: Array = c.get("SENSITIVITY_PRESET_VALUES", [])
	_expect(sens_labels.size() == 4 and sens_values.size() == 4, "4 sensitivity presets defined")

	var min_sens := float(c.get("MIN_SENSITIVITY", 0.0))
	var def_sens := float(c.get("DEFAULT_SENSITIVITY", 0.0))
	var max_sens := float(c.get("MAX_SENSITIVITY", 0.0))
	_expect(min_sens > 0.0 and def_sens >= min_sens and def_sens <= max_sens, "DEFAULT_SENSITIVITY within valid bounds")

	var min_bri := float(c.get("MIN_BRIGHTNESS", -1.0))
	var def_bri := float(c.get("DEFAULT_BRIGHTNESS", -1.0))
	var max_bri := float(c.get("MAX_BRIGHTNESS", -1.0))
	_expect(
		is_equal_approx(min_bri, 0.0) and is_equal_approx(def_bri, 0.5) and is_equal_approx(max_bri, 1.0),
		"BRIGHTNESS normalized to 0.0..1.0 with default 0.50"
	)
	var sm: Node = settings_script.new()
	sm.set("brightness", 0.0)
	var exp_min := float(sm.call("get_brightness_exposure"))
	sm.set("brightness", 0.5)
	var exp_mid := float(sm.call("get_brightness_exposure"))
	sm.set("brightness", 1.0)
	var exp_max := float(sm.call("get_brightness_exposure"))
	sm.free()
	_expect(
		is_equal_approx(exp_min, 0.95) and is_equal_approx(exp_mid, 1.35) and is_equal_approx(exp_max, 1.75),
		"get_brightness_exposure maps 0%->0.95, 50%->1.35, 100%->1.75"
	)

	var def_quality := int(c.get("DEFAULT_GRAPHICS_QUALITY", -1))
	_expect(def_quality >= 0 and def_quality <= 2, "DEFAULT_GRAPHICS_QUALITY in [0, 2]")

	var callsign := str(c.get("DEFAULT_PLAYER_CALLSIGN", ""))
	_expect(not callsign.is_empty(), "DEFAULT_PLAYER_CALLSIGN is non-empty")

	var suit_presets: Array = c.get("SUIT_PRESETS", [])
	var headgear_names: Array = c.get("HEADGEAR_NAMES", [])
	var division_names: Array = c.get("DIVISION_NAMES", [])
	_expect(not suit_presets.is_empty(), "SUIT_PRESETS is non-empty")
	_expect(not headgear_names.is_empty(), "HEADGEAR_NAMES is non-empty")
	_expect(not division_names.is_empty(), "DIVISION_NAMES is non-empty")
