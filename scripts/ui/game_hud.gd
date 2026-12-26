class_name GameHUD
extends CanvasLayer

@onready var prompt_label: Label = $Root/PromptLabel
@onready var status_label: Label = $Root/BatteryPanel/Margin/VBox/StatusLabel
@onready var battery_bar: ProgressBar = $Root/BatteryPanel/Margin/VBox/Row/BatteryBar
@onready var percent_label: Label = $Root/BatteryPanel/Margin/VBox/Row/PercentLabel


func update_hud(
	prompt_text: String,
	has_flashlight: bool,
	is_on: bool,
	battery: float,
	is_charging: bool
) -> void:
	if prompt_label:
		prompt_label.text = prompt_text
		prompt_label.visible = not prompt_text.is_empty()

	var clamped_bat := clampf(battery, 0.0, 100.0)
	if battery_bar:
		battery_bar.value = clamped_bat
	if percent_label:
		percent_label.text = "%d%%" % roundi(clamped_bat)

	if not status_label:
		return

	if not has_flashlight:
		status_label.text = "NO FLASHLIGHT"
		status_label.modulate = Color(0.7, 0.72, 0.75, 1.0)
	elif is_charging:
		status_label.text = "CHARGING..."
		status_label.modulate = Color(0.45, 0.9, 1.0, 1.0)
	elif clamped_bat <= 0.0:
		status_label.text = "BATTERY EMPTY"
		status_label.modulate = Color(1.0, 0.32, 0.28, 1.0)
	elif clamped_bat <= 25.0 and is_on:
		status_label.text = "LOW BATTERY!"
		status_label.modulate = Color(1.0, 0.55, 0.22, 1.0)
	elif is_on:
		status_label.text = "FLASHLIGHT: ON"
		status_label.modulate = Color(1.0, 0.92, 0.55, 1.0)
	else:
		status_label.text = "FLASHLIGHT: OFF"
		status_label.modulate = Color(0.82, 0.85, 0.88, 1.0)
