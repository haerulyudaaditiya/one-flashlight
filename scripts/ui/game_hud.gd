class_name GameHUD
extends CanvasLayer

signal play_again_pressed
signal end_main_menu_pressed

@onready var prompt_label: Label = $Root/PromptLabel
@onready var status_label: Label = $Root/BatteryPanel/Margin/VBox/StatusLabel
@onready var battery_bar: ProgressBar = $Root/BatteryPanel/Margin/VBox/Row/BatteryBar
@onready var percent_label: Label = $Root/BatteryPanel/Margin/VBox/Row/PercentLabel
@onready var score_label: Label = $Root/ScorePanel/Margin/VBox/ScoreLabel
@onready var timer_label: Label = $Root/ScorePanel/Margin/VBox/TimerLabel
@onready var carry_label: Label = $Root/ScorePanel/Margin/VBox/CarryLabel
@onready var quota_banner: Label = $Root/QuotaBanner
@onready var terror_vignette: ColorRect = get_node_or_null("Root/TerrorVignette") as ColorRect
@onready var damage_flash: ColorRect = $Root/DamageFlash
@onready var score_panel: Control = get_node_or_null("Root/ScorePanel") as Control
@onready var battery_panel: Control = get_node_or_null("Root/BatteryPanel") as Control
@onready var crosshair: Control = get_node_or_null("Root/Crosshair") as Control
@onready var controls_hint: Control = get_node_or_null("Root/ControlsHint") as Control
@onready var end_round_overlay: ColorRect = $Root/EndRoundOverlay
@onready var end_title_label: Label = $Root/EndRoundOverlay/Center/EndPanel/Margin/VBox/TitleLabel
@onready var end_summary_label: Label = $Root/EndRoundOverlay/Center/EndPanel/Margin/VBox/SummaryLabel
@onready var play_again_button: Button = $Root/EndRoundOverlay/Center/EndPanel/Margin/VBox/Buttons/PlayAgainButton
@onready var end_main_menu_button: Button = $Root/EndRoundOverlay/Center/EndPanel/Margin/VBox/Buttons/MainMenuButton


var _flash_tween: Tween = null
var _battery_fill_style: StyleBoxFlat = null
var _battery_pulse_time: float = 0.0
var _terror_pulse_time: float = 0.0
var _jumpscare_mode: bool = false


func _ready() -> void:
	if battery_bar:
		_battery_fill_style = StyleBoxFlat.new()
		_battery_fill_style.bg_color = Color(0.22, 0.82, 0.45, 1.0)
		_battery_fill_style.corner_radius_top_left = 3
		_battery_fill_style.corner_radius_top_right = 3
		_battery_fill_style.corner_radius_bottom_right = 3
		_battery_fill_style.corner_radius_bottom_left = 3
		battery_bar.add_theme_stylebox_override("fill", _battery_fill_style)
	if play_again_button:
		play_again_button.pressed.connect(func() -> void: play_again_pressed.emit())
	if end_main_menu_button:
		end_main_menu_button.pressed.connect(func() -> void: end_main_menu_pressed.emit())
	if AudioManager != null:
		AudioManager.connect_ui_buttons(self)


func update_hud(
	prompt_text: String,
	has_flashlight: bool,
	is_on: bool,
	battery: float,
	is_charging: bool,
	score: int = 0,
	quota: int = 600,
	round_time: float = 0.0,
	carried_name: String = "",
	carried_value: int = 0,
	carried_heavy: bool = false
) -> void:
	if prompt_label:
		prompt_label.text = prompt_text
		prompt_label.visible = (not _jumpscare_mode) and not prompt_text.is_empty() and (end_round_overlay == null or not end_round_overlay.visible)

	if score_label:
		score_label.text = "Skor: %d / %d" % [score, quota]
		score_label.modulate = Color(0.45, 1.0, 0.55, 1.0) if score >= quota else Color(1.0, 1.0, 1.0, 1.0)

	if timer_label:
		timer_label.text = _format_time(round_time)

	if carry_label:
		if carried_name.is_empty():
			carry_label.text = "Membawa: -"
			carry_label.modulate = Color(0.75, 0.78, 0.82, 1.0)
		else:
			var tag := " [BERAT]" if carried_heavy else ""
			carry_label.text = "Membawa: %s (+%d)%s" % [carried_name, carried_value, tag]
			carry_label.modulate = Color(1.0, 0.78, 0.28, 1.0) if carried_heavy else Color(0.55, 0.92, 1.0, 1.0)

	if quota_banner:
		quota_banner.visible = (not _jumpscare_mode) and score >= quota and (end_round_overlay == null or not end_round_overlay.visible)

	var clamped_bat := clampf(battery, 0.0, 100.0)
	if battery_bar:
		battery_bar.value = clamped_bat
	if _battery_fill_style:
		if not has_flashlight:
			_battery_fill_style.bg_color = Color(0.30, 0.33, 0.38, 0.62)
		elif clamped_bat > 50.0:
			_battery_fill_style.bg_color = Color(0.22, 0.82, 0.45, 1.0)
		elif clamped_bat > 25.0:
			_battery_fill_style.bg_color = Color(0.95, 0.72, 0.18, 1.0)
		else:
			_battery_pulse_time += get_process_delta_time()
			var pulse := 0.75 + 0.25 * sin(_battery_pulse_time * 6.5)
			_battery_fill_style.bg_color = Color(0.95, 0.22, 0.2, pulse)
	if percent_label:
		percent_label.text = "%d%%" % roundi(clamped_bat)
		percent_label.modulate = Color(0.52, 0.56, 0.62, 0.80) if not has_flashlight else Color(0.92, 0.94, 0.96, 1.0)

	if not status_label:
		return

	if not has_flashlight:
		status_label.text = "TIDAK PEGANG SENTER"
		status_label.modulate = Color(0.56, 0.60, 0.65, 0.85)
	elif is_charging:
		status_label.text = "MENGISI BATERAI..."
		status_label.modulate = Color(0.45, 0.9, 1.0, 1.0)
	elif clamped_bat <= 0.0:
		status_label.text = "BATERAI HABIS"
		status_label.modulate = Color(1.0, 0.32, 0.28, 1.0)
	elif clamped_bat <= 25.0 and is_on:
		status_label.text = "BATERAI LEMAH!"
		status_label.modulate = Color(1.0, 0.55, 0.22, 1.0)
	elif is_on:
		status_label.text = "SENTER: NYALA"
		status_label.modulate = Color(1.0, 0.92, 0.55, 1.0)
	else:
		status_label.text = "SENTER: MATI"
		status_label.modulate = Color(0.82, 0.85, 0.88, 1.0)


func show_end_round(
	is_victory: bool,
	score: int,
	quota: int,
	round_time: float,
	can_retry: bool
) -> void:
	if end_round_overlay == null:
		return
	end_round_overlay.visible = true
	if prompt_label:
		prompt_label.visible = false
	if quota_banner:
		quota_banner.visible = false
	if end_title_label:
		end_title_label.text = "SHIFT SELESAI!" if is_victory else "SHIFT GAGAL"
		end_title_label.modulate = Color(0.45, 1.0, 0.55, 1.0) if is_victory else Color(1.0, 0.35, 0.32, 1.0)
	if end_summary_label:
		end_summary_label.text = "Skor: %d / %d\nWaktu Ronde: %s" % [score, quota, _format_time(round_time)]
	if play_again_button:
		play_again_button.visible = can_retry
		if can_retry:
			play_again_button.grab_focus()
		elif end_main_menu_button:
			end_main_menu_button.grab_focus()


func hide_end_round() -> void:
	if end_round_overlay:
		end_round_overlay.visible = false


func trigger_damage_flash() -> void:
	if damage_flash == null:
		return
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	damage_flash.color = Color(0.85, 0.05, 0.05, 0.55)
	_flash_tween = create_tween()
	_flash_tween.tween_property(damage_flash, "color:a", 0.0, 0.45)


func set_proximity_terror(intensity: float) -> void:
	if terror_vignette == null:
		return
	var clamped := clampf(intensity, 0.0, 1.0)
	if clamped <= 0.01:
		terror_vignette.color.a = 0.0
		return
	_terror_pulse_time += get_process_delta_time()
	var pulse := 0.55 + 0.45 * sin(_terror_pulse_time * (5.2 + clamped * 4.5))
	terror_vignette.color = Color(0.45, 0.02, 0.03, clamped * 0.22 * pulse)


func set_jumpscare_mode(active: bool) -> void:
	_jumpscare_mode = active
	if score_panel:
		score_panel.visible = not active
	if battery_panel:
		battery_panel.visible = not active
	if crosshair:
		crosshair.visible = not active
	if controls_hint:
		controls_hint.visible = not active
	if prompt_label and active:
		prompt_label.visible = false
	if quota_banner and active:
		quota_banner.visible = false


func _format_time(seconds: float) -> String:
	var total := maxi(0, int(seconds))
	var mins := floori(float(total) / 60.0)
	var secs := total % 60
	return "%02d:%02d" % [mins, secs]
