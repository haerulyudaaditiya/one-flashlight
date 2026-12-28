class_name GameHUD
extends CanvasLayer

signal play_again_pressed
signal end_main_menu_pressed
signal lore_modal_closed
signal dossier_closed

const RADIO_BRIEFING_TEXT: String = (
	"DISPATCH [UNIT 04]: Suplai daya Sub-Level B-04 terputus. Alokasi inventaris terbatas pada satu unit senter. "
	+ "Nyalakan Power Breaker, amankan 3 berkas kunci B-04, lalu lakukan evakuasi."
)

@onready var prompt_label: Label = $Root/PromptLabel
@onready var status_label: Label = $Root/BatteryPanel/Margin/VBox/StatusLabel
@onready var battery_bar: ProgressBar = $Root/BatteryPanel/Margin/VBox/Row/BatteryBar
@onready var stamina_bar: ProgressBar = get_node_or_null("Root/BatteryPanel/Margin/VBox/StaminaBar") as ProgressBar
@onready var percent_label: Label = $Root/BatteryPanel/Margin/VBox/Row/PercentLabel
@onready var score_label: Label = $Root/ScorePanel/Margin/VBox/ScoreLabel
@onready var shift_credits_label: Label = get_node_or_null("Root/ScorePanel/Margin/VBox/ShiftCreditsLabel") as Label
@onready var timer_label: Label = $Root/ScorePanel/Margin/VBox/TimerLabel
@onready var carry_label: Label = $Root/ScorePanel/Margin/VBox/CarryLabel
@onready var intel_label: Label = get_node_or_null("Root/ScorePanel/Margin/VBox/IntelLabel") as Label
@onready var flare_label: Label = get_node_or_null("Root/BatteryPanel/Margin/VBox/GadgetRow/FlareLabel") as Label
@onready var radar_label: Label = get_node_or_null("Root/BatteryPanel/Margin/VBox/GadgetRow/RadarLabel") as Label
@onready var radio_banner: Control = get_node_or_null("Root/RadioBanner") as Control
@onready var radio_body: Label = get_node_or_null("Root/RadioBanner/Margin/VBox/RadioBody") as Label
@onready var lore_modal: ColorRect = get_node_or_null("Root/LoreModal") as ColorRect
@onready var lore_location_label: Label = (
	get_node_or_null("Root/LoreModal/Center/LorePanel/Margin/VBox/LoreLocationLabel") as Label
)
@onready
var lore_title_label: Label = get_node_or_null("Root/LoreModal/Center/LorePanel/Margin/VBox/LoreTitleLabel") as Label
@onready
var lore_body_label: Label = get_node_or_null("Root/LoreModal/Center/LorePanel/Margin/VBox/LoreBodyLabel") as Label
@onready
var lore_intel_label: Label = get_node_or_null("Root/LoreModal/Center/LorePanel/Margin/VBox/LoreIntelLabel") as Label
@onready var lore_close_button: Button = (
	get_node_or_null("Root/LoreModal/Center/LorePanel/Margin/VBox/LoreCloseButton") as Button
)
@onready var quota_banner: Label = $Root/QuotaBanner
@onready var evac_banner: Control = get_node_or_null("Root/EvacuationBanner") as Control
@onready var evac_timer_label: Label = get_node_or_null("Root/EvacuationBanner/Margin/EvacuationTimerLabel") as Label
@onready var tx_banner: Control = get_node_or_null("Root/TransmissionBanner") as Control
@onready var tx_label: Label = get_node_or_null("Root/TransmissionBanner/Margin/VBox/TransmissionLabel") as Label
@onready var tx_bar: ProgressBar = get_node_or_null("Root/TransmissionBanner/Margin/VBox/TransmissionBar") as ProgressBar
@onready var terror_vignette: ColorRect = get_node_or_null("Root/TerrorVignette") as ColorRect
@onready var damage_flash: ColorRect = $Root/DamageFlash
@onready var bodycam_overlay: Control = get_node_or_null("Root/BodycamOverlay") as Control
@onready var bodycam_rec_label: Label = get_node_or_null("Root/BodycamOverlay/RecLabel") as Label
@onready var bodycam_time_label: Label = get_node_or_null("Root/BodycamOverlay/TimestampLabel") as Label
@onready var cold_open_overlay: ColorRect = get_node_or_null("Root/ColdOpenOverlay") as ColorRect
@onready var cold_open_label: Label = get_node_or_null("Root/ColdOpenOverlay/ColdOpenLabel") as Label
@onready var score_panel: Control = get_node_or_null("Root/ScorePanel") as Control
@onready var room_badge_panel: Control = get_node_or_null("Root/RoomBadgePanel") as Control
@onready var room_name_label: Label = get_node_or_null("Root/RoomBadgePanel/Margin/RoomNameLabel") as Label
@onready var map_hint_label: Label = get_node_or_null("Root/MapHintLabel") as Label
@onready var facility_map_overlay: Control = get_node_or_null("Root/FacilityMapOverlay") as Control
@onready var facility_map_canvas: FacilityMapCanvas = (
	get_node_or_null("Root/FacilityMapOverlay/Margin/VBox/FacilityMapCanvas") as FacilityMapCanvas
)
@onready var injured_vignette: ColorRect = get_node_or_null("Root/InjuredVignette") as ColorRect
@onready var injured_warning_label: Label = get_node_or_null("Root/InjuredWarningLabel") as Label
@onready var objective_panel: Control = get_node_or_null("Root/ObjectivePanel") as Control
@onready
var objective_text_label: Label = get_node_or_null("Root/ObjectivePanel/Margin/VBox/ObjectiveTextLabel") as Label
@onready var dossier_modal: ColorRect = get_node_or_null("Root/DossierModal") as ColorRect
@onready var dossier_counter_label: Label = (
	get_node_or_null("Root/DossierModal/Center/Panel/Margin/VBox/Header/CounterLabel") as Label
)
@onready var dossier_list: VBoxContainer = (
	get_node_or_null("Root/DossierModal/Center/Panel/Margin/VBox/Body/ListScroll/DossierList") as VBoxContainer
)
@onready var dossier_detail_status: Label = (
	get_node_or_null("Root/DossierModal/Center/Panel/Margin/VBox/Body/DetailPanel/Margin/Scroll/VBox/StatusLabel")
	as Label
)
@onready var dossier_detail_title: Label = (
	get_node_or_null("Root/DossierModal/Center/Panel/Margin/VBox/Body/DetailPanel/Margin/Scroll/VBox/TitleLabel")
	as Label
)
@onready var dossier_detail_location: Label = (
	get_node_or_null("Root/DossierModal/Center/Panel/Margin/VBox/Body/DetailPanel/Margin/Scroll/VBox/LocationLabel")
	as Label
)
@onready var dossier_detail_body: Label = (
	get_node_or_null("Root/DossierModal/Center/Panel/Margin/VBox/Body/DetailPanel/Margin/Scroll/VBox/BodyLabel")
	as Label
)
@onready var dossier_close_button: Button = (
	get_node_or_null("Root/DossierModal/Center/Panel/Margin/VBox/Footer/CloseButton") as Button
)
@onready var battery_panel: Control = get_node_or_null("Root/BatteryPanel") as Control
@onready var crosshair: Control = get_node_or_null("Root/Crosshair") as Control
@onready var controls_hint: Control = get_node_or_null("Root/ControlsHint") as Control
@onready var glitch_warning_label: Label = get_node_or_null("Root/GlitchWarningLabel") as Label
@onready var panic_ping_layer: Control = get_node_or_null("Root/PanicPingLayer") as Control
@onready var end_round_overlay: ColorRect = $Root/EndRoundOverlay
@onready var end_static_fx: ColorRect = get_node_or_null("Root/EndRoundOverlay/EndStaticFX") as ColorRect
@onready var end_panel: PanelContainer = get_node_or_null("Root/EndRoundOverlay/Center/EndPanel") as PanelContainer
@onready var end_accent_bar: ColorRect = (
	get_node_or_null("Root/EndRoundOverlay/Center/EndPanel/Margin/VBox/EndAccentBar") as ColorRect
)
@onready var end_signal_label: Label = (
	get_node_or_null("Root/EndRoundOverlay/Center/EndPanel/Margin/VBox/EndSignalLabel") as Label
)
@onready var end_title_label: Label = $Root/EndRoundOverlay/Center/EndPanel/Margin/VBox/TitleLabel
@onready var end_summary_label: Label = $Root/EndRoundOverlay/Center/EndPanel/Margin/VBox/SummaryLabel
@onready
var titles_panel: Control = get_node_or_null("Root/EndRoundOverlay/Center/EndPanel/Margin/VBox/TitlesPanel") as Control
@onready var titles_label: Label = (
	get_node_or_null("Root/EndRoundOverlay/Center/EndPanel/Margin/VBox/TitlesPanel/Margin/TitlesLabel") as Label
)
@onready var play_again_button: Button = $Root/EndRoundOverlay/Center/EndPanel/Margin/VBox/Buttons/PlayAgainButton
@onready var end_main_menu_button: Button = $Root/EndRoundOverlay/Center/EndPanel/Margin/VBox/Buttons/MainMenuButton

var _flash_tween: Tween = null
var _radio_tween: Tween = null
var _cold_open_tween: Tween = null
var _battery_fill_style: StyleBoxFlat = null
var _stamina_fill_style: StyleBoxFlat = null
var _battery_pulse_time: float = 0.0
var _terror_pulse_time: float = 0.0
var _injured_pulse_time: float = 0.0
var _glitch_pulse_time: float = 0.0
var _jumpscare_mode: bool = false
var _active_pings: Array[Dictionary] = []
var _dossier_entries: Array = []
var _selected_dossier_index: int = 0


func _ready() -> void:
	if battery_bar:
		_battery_fill_style = StyleBoxFlat.new()
		_battery_fill_style.bg_color = Color(0.22, 0.82, 0.45, 1.0)
		_battery_fill_style.corner_radius_top_left = 3
		_battery_fill_style.corner_radius_top_right = 3
		_battery_fill_style.corner_radius_bottom_right = 3
		_battery_fill_style.corner_radius_bottom_left = 3
		battery_bar.add_theme_stylebox_override("fill", _battery_fill_style)
	if stamina_bar:
		_stamina_fill_style = StyleBoxFlat.new()
		_stamina_fill_style.bg_color = Color(0.68, 0.90, 0.98, 0.95)
		_stamina_fill_style.corner_radius_top_left = 2
		_stamina_fill_style.corner_radius_top_right = 2
		_stamina_fill_style.corner_radius_bottom_right = 2
		_stamina_fill_style.corner_radius_bottom_left = 2
		stamina_bar.add_theme_stylebox_override("fill", _stamina_fill_style)
	if play_again_button:
		play_again_button.pressed.connect(func() -> void: play_again_pressed.emit())
	if end_main_menu_button:
		end_main_menu_button.pressed.connect(func() -> void: end_main_menu_pressed.emit())
	if lore_close_button:
		lore_close_button.pressed.connect(close_lore_note)
	if dossier_close_button:
		dossier_close_button.pressed.connect(close_dossier)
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
	carried_heavy: bool = false,
	intel_count: int = 0,
	intel_total: int = 5,
	needs_slap: bool = false,
	stamina: float = 100.0,
	is_exhausted: bool = false,
	_shift_num: int = 1,
	_max_shifts: int = 3,
	_credits: int = 0,
	flares: int = 0,
	has_radar: bool = false,
	radar_dist: float = -1.0,
	is_overheated: bool = false,
	current_act: int = 1,
	story_files: int = 0,
	story_files_total: int = 3,
	evac_active: bool = false,
	evac_timer: float = 60.0,
	tx_active: bool = false,
	tx_progress: float = 0.0,
	tx_complete: bool = false
) -> void:
	var hud_active := (not _jumpscare_mode) and (end_round_overlay == null or not end_round_overlay.visible)
	if shift_credits_label:
		shift_credits_label.text = (
			"BABAK %d/3 | SKOR: %d | BERKAS B-04: %d/%d" % [current_act, score, story_files, story_files_total]
		)
		shift_credits_label.modulate = Color(1.0, 0.36, 0.28, 1.0) if evac_active else Color(0.45, 0.9, 1.0, 1.0)
	if evac_banner:
		evac_banner.visible = hud_active and evac_active
		if evac_banner.visible and evac_timer_label != null:
			evac_timer_label.text = "EVAKUASI KARANTINA: %.1fs" % maxf(0.0, evac_timer)
			var ep := 0.70 + 0.30 * sin(Time.get_ticks_msec() * 0.012)
			evac_timer_label.modulate = Color(1.0, 0.34, 0.26, ep)
	if tx_banner:
		var show_tx := hud_active and evac_active and (tx_active or tx_complete)
		tx_banner.visible = show_tx
		if show_tx:
			var pct := 100 if tx_complete else roundi(clampf(tx_progress, 0.0, 1.0) * 100.0)
			if tx_label:
				tx_label.text = "TRANSMISI 100% TERKIRIM" if tx_complete else "TRANSMISI DATA: %d%%" % pct
				tx_label.modulate = Color(0.36, 1.0, 0.78, 1.0) if tx_complete else Color(0.42, 0.92, 1.0, 1.0)
			if tx_bar:
				tx_bar.value = float(pct)
	if flare_label:
		flare_label.text = "[F] Flare: %d" % flares
		flare_label.modulate = Color(0.5, 1.0, 0.62, 1.0) if flares > 0 else Color(0.56, 0.60, 0.65, 0.72)
	if radar_label:
		radar_label.visible = has_radar
		if has_radar:
			if radar_dist >= 0.0:
				radar_label.text = "RADAR: %.1fm" % radar_dist
				var rp := 0.65 + 0.35 * sin(Time.get_ticks_msec() * 0.015)
				radar_label.modulate = Color(1.0, 0.84, 0.25, rp)
			else:
				radar_label.text = "RADAR: JAUH"
				radar_label.modulate = Color(0.65, 0.76, 0.82, 0.8)
	if stamina_bar:
		var clamped_stam := clampf(stamina, 0.0, 100.0)
		var show_stam := clamped_stam < 99.5 or is_exhausted
		stamina_bar.visible = (
			show_stam and not _jumpscare_mode and (end_round_overlay == null or not end_round_overlay.visible)
		)
		stamina_bar.value = clamped_stam
		if _stamina_fill_style != null:
			if is_exhausted:
				var sp := 0.55 + 0.45 * sin(Time.get_ticks_msec() * 0.012)
				_stamina_fill_style.bg_color = Color(0.95, 0.25, 0.18, sp)
			elif clamped_stam < 30.0:
				_stamina_fill_style.bg_color = Color(0.95, 0.70, 0.22, 0.95)
			else:
				_stamina_fill_style.bg_color = Color(0.68, 0.90, 0.98, 0.95)
	if prompt_label:
		prompt_label.text = prompt_text
		prompt_label.visible = (
			(not _jumpscare_mode)
			and not is_lore_modal_open()
			and not prompt_text.is_empty()
			and (end_round_overlay == null or not end_round_overlay.visible)
		)

	if glitch_warning_label:
		var show_glitch := (
			has_flashlight
			and needs_slap
			and not _jumpscare_mode
			and not is_lore_modal_open()
			and (end_round_overlay == null or not end_round_overlay.visible)
		)
		glitch_warning_label.visible = show_glitch
		if show_glitch:
			glitch_warning_label.text = (
				"SENTER OVERHEAT! TEKAN [R] DINGINKAN!" if is_overheated else "SENTER KEDIP! TEKAN [R] TAMPAR!"
			)
			_glitch_pulse_time += get_process_delta_time()
			var gp := 0.55 + 0.45 * sin(_glitch_pulse_time * 9.5)
			glitch_warning_label.modulate = Color(1.0, 0.28, 0.20, gp)

	if score_label:
		score_label.text = "Skor: %d / %d" % [score, quota]
		score_label.modulate = Color(0.45, 1.0, 0.55, 1.0) if score >= quota else Color(1.0, 1.0, 1.0, 1.0)

	if intel_label:
		intel_label.text = "Log Insiden: %d / %d" % [intel_count, intel_total]
		intel_label.modulate = (
			Color(0.45, 1.0, 0.58, 1.0) if intel_count >= intel_total else Color(1.0, 0.84, 0.45, 1.0)
		)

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
		quota_banner.visible = (
			(not _jumpscare_mode)
			and (not evac_active)
			and score >= quota
			and (end_round_overlay == null or not end_round_overlay.visible)
		)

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
	elif is_overheated:
		status_label.text = "SENTER OVERHEAT: [R] DINGINKAN"
		status_label.modulate = Color(1.0, 0.42, 0.18, 1.0)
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


func show_cold_open(duration: float = 4.2) -> void:
	if cold_open_overlay == null:
		return
	if _cold_open_tween != null and _cold_open_tween.is_valid():
		_cold_open_tween.kill()
	cold_open_overlay.modulate.a = 1.0
	cold_open_overlay.visible = true
	if cold_open_label != null:
		cold_open_label.visible_ratio = 0.0
		var type_time := minf(2.6, maxf(0.6, duration * 0.62))
		_cold_open_tween = create_tween()
		_cold_open_tween.tween_property(cold_open_label, "visible_ratio", 1.0, type_time)


func hide_cold_open(fade_out: bool = true) -> void:
	if cold_open_overlay == null:
		return
	if _cold_open_tween != null and _cold_open_tween.is_valid():
		_cold_open_tween.kill()
	if not fade_out or not cold_open_overlay.visible:
		cold_open_overlay.visible = false
		cold_open_overlay.modulate.a = 1.0
		return
	_cold_open_tween = create_tween()
	_cold_open_tween.tween_property(cold_open_overlay, "modulate:a", 0.0, 0.45)
	_cold_open_tween.tween_callback(
		func() -> void:
			if cold_open_overlay != null:
				cold_open_overlay.visible = false
				cold_open_overlay.modulate.a = 1.0
	)


func show_radio_briefing(duration: float = 5.0, custom_text: String = "") -> void:
	if radio_banner == null or radio_body == null:
		return
	if _radio_tween != null and _radio_tween.is_valid():
		_radio_tween.kill()
	radio_body.text = RADIO_BRIEFING_TEXT if custom_text.is_empty() else custom_text
	radio_body.visible_ratio = 0.0
	radio_banner.modulate.a = 1.0
	radio_banner.visible = true
	if AudioManager != null:
		AudioManager.play_sfx_2d(&"sfx_radio_static", 0.04, -4.0)
	var type_time := minf(2.2, maxf(0.4, duration * 0.44))
	var hold_time := maxf(0.6, duration - type_time - 0.5)
	_radio_tween = create_tween()
	_radio_tween.tween_property(radio_body, "visible_ratio", 1.0, type_time)
	_radio_tween.tween_interval(hold_time)
	_radio_tween.tween_property(radio_banner, "modulate:a", 0.0, 0.5)
	_radio_tween.tween_callback(
		func() -> void:
			if radio_banner != null:
				radio_banner.visible = false
	)


func hide_radio_briefing() -> void:
	if _radio_tween != null and _radio_tween.is_valid():
		_radio_tween.kill()
	if radio_banner != null:
		radio_banner.visible = false
		radio_banner.modulate.a = 1.0


func open_lore_note(title: String, loc: String, body: String, awarded_bonus: bool, intel_val: int = 50) -> void:
	if lore_modal == null:
		return
	if lore_location_label:
		lore_location_label.text = "LOKASI: %s" % loc
	if lore_title_label:
		lore_title_label.text = title
	if lore_body_label:
		lore_body_label.text = body
	if lore_intel_label:
		lore_intel_label.text = "+%d SKOR INTEL DITERIMA" % intel_val if awarded_bonus else "LOG SUDAH TERCATAT"
		lore_intel_label.modulate = Color(0.45, 1.0, 0.58, 1.0) if awarded_bonus else Color(0.76, 0.80, 0.84, 1.0)
	lore_modal.visible = true
	if prompt_label:
		prompt_label.visible = false
	if lore_close_button:
		lore_close_button.call_deferred("grab_focus")


func close_lore_note() -> void:
	if lore_modal == null or not lore_modal.visible:
		return
	lore_modal.visible = false
	lore_modal_closed.emit()


func is_lore_modal_open() -> bool:
	return lore_modal != null and lore_modal.visible


func add_panic_ping(peer_id: int, nick: String, world_pos: Vector3, duration: float = 5.0) -> void:
	if panic_ping_layer == null:
		return
	for existing in _active_pings:
		if int(existing["peer_id"]) == peer_id:
			existing["nick"] = nick
			existing["world_pos"] = world_pos + Vector3(0.0, 1.85, 0.0)
			existing["time_left"] = duration
			return
	var badge := Label.new()
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_theme_font_size_override("font_size", 15)
	badge.add_theme_constant_override("outline_size", 5)
	badge.modulate = Color(1.0, 0.34, 0.22, 1.0)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.text = "[!] TOLONG!\n%s" % nick
	panic_ping_layer.add_child(badge)
	(
		_active_pings
		. append(
			{
				"peer_id": peer_id,
				"nick": nick,
				"world_pos": world_pos + Vector3(0.0, 1.85, 0.0),
				"time_left": duration,
				"node": badge,
			}
		)
	)


func update_panic_pings(delta: float, camera: Camera3D, viewer_pos: Vector3) -> void:
	if panic_ping_layer == null or _active_pings.is_empty():
		return
	var vp_size := get_viewport().get_visible_rect().size
	var pad := 44.0
	var i := _active_pings.size() - 1
	while i >= 0:
		var entry: Dictionary = _active_pings[i]
		var left := float(entry["time_left"]) - delta
		entry["time_left"] = left
		var badge := entry["node"] as Label
		if left <= 0.0 or badge == null:
			if badge != null:
				badge.queue_free()
			_active_pings.remove_at(i)
			i -= 1
			continue
		var wpos: Vector3 = entry["world_pos"]
		var dist_m := int(round(viewer_pos.distance_to(wpos)))
		var pulse := 0.72 + 0.28 * sin(left * 10.0)
		badge.modulate = Color(1.0, 0.34, 0.22, minf(1.0, left) * pulse)
		if camera == null:
			badge.text = "[!] TOLONG!\n%s (%dm)" % [entry["nick"], dist_m]
			badge.position = Vector2(vp_size.x * 0.5 - 64.0, vp_size.y * 0.25)
			i -= 1
			continue
		var screen_pos := camera.unproject_position(wpos)
		var is_behind := camera.is_position_behind(wpos)
		if is_behind:
			screen_pos = vp_size - screen_pos
		var offscreen := (
			is_behind
			or screen_pos.x < pad
			or screen_pos.x > vp_size.x - pad
			or screen_pos.y < pad
			or screen_pos.y > vp_size.y - pad
		)
		var arrow := ""
		if offscreen:
			var center := vp_size * 0.5
			var dir := screen_pos - center
			if dir.length_squared() < 0.01:
				dir = Vector2.DOWN
			if absf(dir.x) > absf(dir.y):
				arrow = "◄ " if dir.x < 0.0 else "► "
			else:
				arrow = "▲ " if dir.y < 0.0 else "▼ "
			screen_pos.x = clampf(screen_pos.x, pad, vp_size.x - pad)
			screen_pos.y = clampf(screen_pos.y, pad, vp_size.y - pad)
		badge.text = "%s[!] TOLONG!\n%s (%dm)" % [arrow, entry["nick"], dist_m]
		badge.position = screen_pos - Vector2(64.0, 20.0)
		i -= 1


func clear_panic_pings() -> void:
	for entry in _active_pings:
		var badge := entry.get("node", null) as Node
		if badge != null:
			badge.queue_free()
	_active_pings.clear()


func show_end_round(
	is_victory: bool,
	score: int,
	_quota: int,
	round_time: float,
	can_retry: bool,
	_intel_count: int = 0,
	_intel_total: int = 5,
	funny_titles: Array = [],
	_is_inter_shift: bool = false,
	_shift_num: int = 1,
	_max_shifts: int = 1,
	_credits_earned: int = 0,
	_total_credits: int = 0,
	ending_type: String = "",
	story_files_collected: int = 0,
	story_files_total: int = 3,
	transmission_complete: bool = false
) -> void:
	if end_round_overlay == null:
		return
	hide_radio_briefing()
	close_lore_note()
	clear_panic_pings()
	if evac_banner:
		evac_banner.visible = false
	if tx_banner:
		tx_banner.visible = false
	end_round_overlay.visible = true
	if prompt_label:
		prompt_label.visible = false
	if quota_banner:
		quota_banner.visible = false
	if glitch_warning_label:
		glitch_warning_label.visible = false

	var resolved := ending_type
	if resolved.is_empty():
		if is_victory and transmission_complete:
			resolved = "transmission"
		elif is_victory:
			resolved = "contract"
		else:
			resolved = "lost_contact"

	var accent_col := Color(0.45, 0.88, 0.56, 1.0)
	var bg_panel_col := Color(0.05, 0.07, 0.06, 0.90)
	var overlay_tint := Color(0.02, 0.03, 0.025, 0.82)
	var signal_txt := "STATUS: KONTRAK DITUTUP // PT. KARSA LOGISTIK MALAM"
	var title_txt := "KONTRAK TERPENUHI"
	var narrative := "Lift tiba di permukaan. Seluruh arsip B-04 disita manajemen PT. Karsa. Kebenaran tetap terkubur."

	if resolved == "transmission":
		accent_col = Color(0.32, 0.92, 1.0, 1.0)
		bg_panel_col = Color(0.03, 0.075, 0.11, 0.92)
		overlay_tint = Color(0.01, 0.03, 0.05, 0.84)
		signal_txt = "TRANSMISI KELUAR // SINYAL PUBLIK TERKONFIRMASI"
		title_txt = "TRANSMISI TERBUKA"
		narrative = "Sinyal keluar terkonfirmasi. Dokumen PROYEK B-04 tersebar ke publik sebelum karantina menutup sektor."
	elif resolved == "lost_contact":
		accent_col = Color(0.95, 0.24, 0.20, 1.0)
		bg_panel_col = Color(0.09, 0.03, 0.035, 0.90)
		overlay_tint = Color(0.05, 0.015, 0.018, 0.86)
		signal_txt = "NO SIGNAL // KAMERA B-04 TERPUTUS"
		title_txt = "HILANG KONTAK"
		narrative = "Kru dinyatakan hilang di Sub-Level B-04. Manajemen menjadwalkan shift pengganti besok malam."

	end_round_overlay.color = overlay_tint
	if end_static_fx:
		end_static_fx.visible = (resolved == "lost_contact")
	if end_panel:
		var ps := StyleBoxFlat.new()
		ps.bg_color = bg_panel_col
		ps.border_width_left = 2
		ps.border_width_top = 2
		ps.border_width_right = 2
		ps.border_width_bottom = 2
		ps.border_color = accent_col
		ps.corner_radius_top_left = 6
		ps.corner_radius_top_right = 6
		ps.corner_radius_bottom_right = 6
		ps.corner_radius_bottom_left = 6
		end_panel.add_theme_stylebox_override("panel", ps)
	if end_accent_bar:
		end_accent_bar.color = accent_col
	if end_signal_label:
		end_signal_label.text = signal_txt
		end_signal_label.modulate = accent_col
	if end_title_label:
		end_title_label.text = title_txt
		end_title_label.modulate = Color(0.94, 0.98, 1.0, 1.0) if resolved == "transmission" else accent_col
	if end_summary_label:
		var tx_status := "TERKIRIM (100%)" if transmission_complete else "TIDAK DIKIRIM"
		end_summary_label.text = (
			"%s\n\nSkor Akhir: %d\nBerkas B-04: %d / %d\nStatus Transmisi: %s\nWaktu Bertahan: %s"
			% [narrative, score, story_files_collected, story_files_total, tx_status, _format_time(round_time)]
		)
	if titles_panel and titles_label:
		if funny_titles.is_empty():
			titles_panel.visible = false
			titles_label.text = ""
		else:
			var lines: PackedStringArray = ["CATATAN EVALUASI HR // SUB-LEVEL B-04"]
			for item in funny_titles:
				if item is Dictionary:
					var t := str(item.get("title", ""))
					var n := str(item.get("nick", ""))
					var d := str(item.get("detail", ""))
					if d.is_empty():
						lines.append("%s: %s" % [t, n])
					else:
						lines.append("%s: %s (%s)" % [t, n, d])
			titles_label.text = "\n".join(lines)
			titles_panel.visible = true
	if play_again_button:
		play_again_button.visible = can_retry
	if play_again_button and play_again_button.visible:
		play_again_button.grab_focus()
	elif end_main_menu_button:
		end_main_menu_button.grab_focus()


func hide_end_round() -> void:
	if end_round_overlay:
		end_round_overlay.visible = false
	if end_static_fx:
		end_static_fx.visible = false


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


func toggle_facility_map() -> bool:
	var next_open := not is_facility_map_open()
	set_facility_map_open(next_open)
	return next_open


func set_facility_map_open(open: bool) -> void:
	if facility_map_overlay == null:
		return
	facility_map_overlay.visible = (
		open and not _jumpscare_mode and (end_round_overlay == null or not end_round_overlay.visible)
	)
	if facility_map_overlay.visible and facility_map_canvas != null:
		facility_map_canvas.queue_redraw()


func is_facility_map_open() -> bool:
	return facility_map_overlay != null and facility_map_overlay.visible


func update_navigation(
	player_pos: Vector3,
	player_forward: Vector3,
	breaker_active: bool,
	current_act: int = 1,
	collected_story_ids: Array[String] = [],
	evac_active: bool = false,
	tx_active: bool = false,
	tx_complete: bool = false
) -> void:
	if room_name_label:
		room_name_label.text = FacilityMapCanvas.resolve_room_name(player_pos)
	if facility_map_canvas:
		facility_map_canvas.update_map_state(
			player_pos,
			player_forward,
			breaker_active,
			current_act,
			collected_story_ids,
			evac_active,
			tx_active,
			tx_complete
		)


func set_solo_injured(injured: bool) -> void:
	var show_inj := injured and not _jumpscare_mode and (end_round_overlay == null or not end_round_overlay.visible)
	if injured_vignette:
		injured_vignette.visible = show_inj
		if show_inj and injured_vignette.material is ShaderMaterial:
			_injured_pulse_time += get_process_delta_time()
			var pulse := 0.50 + 0.16 * sin(_injured_pulse_time * 3.4)
			(injured_vignette.material as ShaderMaterial).set_shader_parameter("intensity", pulse)
	if injured_warning_label:
		injured_warning_label.visible = show_inj


func update_objective(stage_text: String, is_complete: bool = false) -> void:
	if objective_panel:
		objective_panel.visible = (not _jumpscare_mode) and (end_round_overlay == null or not end_round_overlay.visible)
	if objective_text_label:
		objective_text_label.text = stage_text
		objective_text_label.modulate = Color(0.55, 0.94, 0.66, 1.0) if is_complete else Color(0.86, 0.89, 0.92, 1.0)


func open_dossier(entries: Array) -> void:
	if dossier_modal == null:
		return
	close_lore_note()
	refresh_dossier(entries)
	dossier_modal.visible = true
	if prompt_label:
		prompt_label.visible = false
	if dossier_close_button:
		dossier_close_button.call_deferred("grab_focus")


func refresh_dossier(entries: Array) -> void:
	_dossier_entries = entries.duplicate(true)
	var unlocked_count := 0
	if dossier_list != null:
		for ch in dossier_list.get_children():
			dossier_list.remove_child(ch)
			ch.queue_free()
		for i in range(_dossier_entries.size()):
			var e: Dictionary = _dossier_entries[i]
			var is_unlocked := bool(e.get("unlocked", false))
			if is_unlocked:
				unlocked_count += 1
			var btn := Button.new()
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.custom_minimum_size = Vector2(0, 48)
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			btn.add_theme_font_size_override("font_size", 12)
			var status_txt := "TERBUKA" if is_unlocked else "BELUM DITEMUKAN"
			var loc_txt := str(e.get("location", "-"))
			btn.text = "BERKAS %02d: %s\n[%s]" % [i + 1, loc_txt, status_txt]
			btn.modulate = Color(0.70, 0.96, 0.76, 1.0) if is_unlocked else Color(0.68, 0.72, 0.78, 0.85)
			btn.pressed.connect(select_dossier_index.bind(i))
			dossier_list.add_child(btn)
	else:
		for e in _dossier_entries:
			if e is Dictionary and bool(e.get("unlocked", false)):
				unlocked_count += 1

	if dossier_counter_label != null:
		dossier_counter_label.text = "BERKAS TERBUKA: %d / %d" % [unlocked_count, maxi(5, _dossier_entries.size())]
	if not _dossier_entries.is_empty():
		select_dossier_index(clampi(_selected_dossier_index, 0, _dossier_entries.size() - 1))


func select_dossier_index(idx: int) -> void:
	if _dossier_entries.is_empty():
		return
	_selected_dossier_index = clampi(idx, 0, _dossier_entries.size() - 1)
	var e: Dictionary = _dossier_entries[_selected_dossier_index]
	var is_unlocked := bool(e.get("unlocked", false))
	var loc_txt := str(e.get("location", "-"))
	if dossier_detail_status:
		dossier_detail_status.text = "STATUS: TERBUKA" if is_unlocked else "STATUS: BELUM DITEMUKAN"
		dossier_detail_status.modulate = Color(0.55, 0.94, 0.66, 1.0) if is_unlocked else Color(0.92, 0.56, 0.36, 1.0)
	if dossier_detail_location:
		dossier_detail_location.text = "SEKTOR: %s" % loc_txt
	if dossier_detail_title:
		dossier_detail_title.text = (
			str(e.get("title", "ARSIP RAHASIA"))
			if is_unlocked
			else "BERKAS %02d: TERENKRIPSI" % (_selected_dossier_index + 1)
		)
	if dossier_detail_body:
		dossier_detail_body.text = (
			str(e.get("body", ""))
			if is_unlocked
			else "[ARSIP BELUM DITEMUKAN]\n\nDokumen fisik belum tercatat pada terminal. Periksa sektor: %s." % loc_txt
		)


func close_dossier() -> void:
	if dossier_modal == null or not dossier_modal.visible:
		return
	dossier_modal.visible = false
	dossier_closed.emit()


func is_dossier_open() -> bool:
	return dossier_modal != null and dossier_modal.visible


func set_jumpscare_mode(active: bool) -> void:
	_jumpscare_mode = active
	if score_panel:
		score_panel.visible = not active
	if room_badge_panel:
		room_badge_panel.visible = not active
	if map_hint_label:
		map_hint_label.visible = not active
	if objective_panel:
		objective_panel.visible = not active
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
	if evac_banner and active:
		evac_banner.visible = false
	if tx_banner and active:
		tx_banner.visible = false
	if active:
		hide_radio_briefing()
		close_lore_note()
		close_dossier()
		set_facility_map_open(false)
		set_solo_injured(false)
		clear_panic_pings()
		set_downed_bodycam(false)
		if glitch_warning_label:
			glitch_warning_label.visible = false


func set_downed_bodycam(active: bool) -> void:
	if bodycam_overlay == null:
		return
	var show_cam := active and not _jumpscare_mode and (end_round_overlay == null or not end_round_overlay.visible)
	bodycam_overlay.visible = show_cam
	if crosshair and not _jumpscare_mode:
		crosshair.visible = not show_cam
	if show_cam:
		if bodycam_time_label:
			bodycam_time_label.text = Time.get_datetime_string_from_system(false, true)
		if bodycam_rec_label:
			var blink := fmod(Time.get_ticks_msec() * 0.001, 1.0) < 0.6
			bodycam_rec_label.text = "REC ● BODYCAM B-04" if blink else "REC   BODYCAM B-04"


func _format_time(seconds: float) -> String:
	var total := maxi(0, int(seconds))
	var mins := floori(float(total) / 60.0)
	var secs := total % 60
	return "%02d:%02d" % [mins, secs]
