class_name OptionsModal
extends Control

signal back_pressed

@onready var master_slider: HSlider = $Center/Panel/Margin/VBox/MasterRow/MasterSlider
@onready var master_value: Label = $Center/Panel/Margin/VBox/MasterRow/MasterValue
@onready var bgm_slider: HSlider = $Center/Panel/Margin/VBox/BgmRow/BgmSlider
@onready var bgm_value: Label = $Center/Panel/Margin/VBox/BgmRow/BgmValue
@onready var sfx_slider: HSlider = $Center/Panel/Margin/VBox/SfxRow/SfxSlider
@onready var sfx_value: Label = $Center/Panel/Margin/VBox/SfxRow/SfxValue
@onready var sensitivity_option: OptionButton = $Center/Panel/Margin/VBox/SensitivityRow/SensitivityOption
@onready var graphics_option: OptionButton = $Center/Panel/Margin/VBox/GraphicsRow/GraphicsOption
@onready var brightness_slider: HSlider = $Center/Panel/Margin/VBox/BrightnessRow/BrightnessSlider
@onready var brightness_value: Label = $Center/Panel/Margin/VBox/BrightnessRow/BrightnessValue
@onready var psx_filter_check: CheckBox = $Center/Panel/Margin/VBox/PsxRow/PsxFilterCheck
@onready var fullscreen_check: CheckBox = $Center/Panel/Margin/VBox/FullscreenRow/FullscreenCheck
@onready var reduce_shake_check: CheckBox = $Center/Panel/Margin/VBox/ReduceShakeRow/ReduceShakeCheck
@onready var back_button: Button = $Center/Panel/Margin/VBox/Footer/BackButton


func _ready() -> void:
	sync_from_settings()
	if AudioManager != null:
		AudioManager.connect_ui_buttons(self)
	hide()


func open_modal() -> void:
	sync_from_settings()
	show()
	if master_slider:
		master_slider.call_deferred("grab_focus")


func close_modal() -> void:
	hide()


func sync_from_settings() -> void:
	if SettingsManager == null:
		return
	master_slider.set_value_no_signal(SettingsManager.master_volume)
	bgm_slider.set_value_no_signal(SettingsManager.bgm_volume)
	sfx_slider.set_value_no_signal(SettingsManager.sfx_volume)
	if sensitivity_option:
		sensitivity_option.select(SettingsManager.get_sensitivity_preset_index())
	if graphics_option:
		graphics_option.select(clampi(SettingsManager.graphics_quality, 0, 2))
	if brightness_slider:
		brightness_slider.set_value_no_signal(SettingsManager.brightness)
	psx_filter_check.set_pressed_no_signal(SettingsManager.psx_shader_enabled)
	fullscreen_check.set_pressed_no_signal(SettingsManager.fullscreen)
	if reduce_shake_check:
		reduce_shake_check.set_pressed_no_signal(SettingsManager.reduce_camera_shake)
	_update_labels()


func _format_brightness_percent(value: float) -> String:
	var base: float = SettingsManager.DEFAULT_BRIGHTNESS if SettingsManager != null else 1.35
	return "%d%%" % roundi((value / base) * 100.0)


func _update_labels() -> void:
	master_value.text = "%d%%" % roundi(master_slider.value * 100.0)
	bgm_value.text = "%d%%" % roundi(bgm_slider.value * 100.0)
	sfx_value.text = "%d%%" % roundi(sfx_slider.value * 100.0)
	if brightness_slider and brightness_value:
		brightness_value.text = _format_brightness_percent(brightness_slider.value)


func _on_master_slider_value_changed(value: float) -> void:
	if SettingsManager != null:
		SettingsManager.set_master_volume(value)
	master_value.text = "%d%%" % roundi(value * 100.0)


func _on_bgm_slider_value_changed(value: float) -> void:
	if SettingsManager != null:
		SettingsManager.set_bgm_volume(value)
	bgm_value.text = "%d%%" % roundi(value * 100.0)


func _on_sfx_slider_value_changed(value: float) -> void:
	if SettingsManager != null:
		SettingsManager.set_sfx_volume(value)
	sfx_value.text = "%d%%" % roundi(value * 100.0)


func _on_sensitivity_option_item_selected(index: int) -> void:
	if SettingsManager != null:
		SettingsManager.set_mouse_sensitivity_preset(index)


func _on_graphics_option_item_selected(index: int) -> void:
	if SettingsManager != null:
		SettingsManager.set_graphics_quality(index)


func _on_brightness_slider_value_changed(value: float) -> void:
	if SettingsManager != null:
		SettingsManager.set_brightness(value)
	if brightness_value:
		brightness_value.text = _format_brightness_percent(value)


func _on_psx_filter_check_toggled(toggled_on: bool) -> void:
	if SettingsManager != null:
		SettingsManager.set_psx_shader_enabled(toggled_on)


func _on_fullscreen_check_toggled(toggled_on: bool) -> void:
	if SettingsManager != null:
		SettingsManager.set_fullscreen(toggled_on)


func _on_reduce_shake_check_toggled(toggled_on: bool) -> void:
	if SettingsManager != null:
		SettingsManager.set_reduce_camera_shake(toggled_on)


func _on_reset_button_pressed() -> void:
	if SettingsManager != null:
		SettingsManager.reset_defaults()
	sync_from_settings()


func _on_back_button_pressed() -> void:
	back_pressed.emit()
