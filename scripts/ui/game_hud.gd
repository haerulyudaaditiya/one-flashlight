class_name GameHUD
extends CanvasLayer

signal play_again_pressed
signal end_main_menu_pressed
signal lore_modal_closed
signal dossier_closed
signal keypad_closed
signal inventory_closed
signal inventory_use_medkit_pressed

const RADIO_BRIEFING_TEXT: String = "Daya sektor mati. Periksa Ruang Generator."
const ICON_MEDKIT: Texture2D = preload("res://assets/icons/inv_medkit.png")
const ICON_STORY_FILE: Texture2D = preload("res://assets/icons/inv_story_file.png")
const ICON_KEYCARD: Texture2D = preload("res://assets/icons/inv_keycard.png")
const ICON_LIFT_OVERRIDE: Texture2D = preload("res://assets/icons/inv_lift_override.png")

@onready var prompt_label: Label = $Root/PromptLabel
@onready var context_action_label: Label = get_node_or_null("Root/ContextActionLabel") as Label
@onready var keypad_modal: KeypadModal = get_node_or_null("Root/KeypadModal") as KeypadModal
@onready var status_label: Label = $Root/BatteryPanel/Margin/VBox/StatusLabel
@onready var battery_bar: ProgressBar = $Root/BatteryPanel/Margin/VBox/Row/BatteryBar
@onready var stamina_bar: ProgressBar = get_node_or_null("Root/BatteryPanel/Margin/VBox/StaminaBar") as ProgressBar
@onready var percent_label: Label = $Root/BatteryPanel/Margin/VBox/Row/PercentLabel
@onready var score_label: Label = $Root/ScorePanel/Margin/VBox/ScoreLabel
@onready var shift_credits_label: Label = get_node_or_null("Root/ScorePanel/Margin/VBox/ShiftCreditsLabel") as Label
@onready var timer_label: Label = $Root/ScorePanel/Margin/VBox/TimerLabel
@onready var carry_label: Label = $Root/ScorePanel/Margin/VBox/CarryLabel
@onready var intel_label: Label = get_node_or_null("Root/ScorePanel/Margin/VBox/IntelLabel") as Label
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
	get_node_or_null("Root/FacilityMapOverlay/Margin/VBox/MapContentRow/MapColumn/FacilityMapCanvas")
	as FacilityMapCanvas
)
@onready var map_notes_label: Label = (
	get_node_or_null(
		"Root/FacilityMapOverlay/Margin/VBox/MapContentRow/NotesColumn/Margin/VBox/NotesScroll/NotesListLabel"
	)
	as Label
)
@onready var injured_vignette: ColorRect = get_node_or_null("Root/InjuredVignette") as ColorRect
@onready var injured_warning_label: Label = get_node_or_null("Root/InjuredWarningLabel") as Label
@onready var medkit_hint_label: Label = get_node_or_null("Root/MedkitHintLabel") as Label
@onready var heal_progress_panel: Control = get_node_or_null("Root/HealProgressPanel") as Control
@onready var heal_bar: ProgressBar = get_node_or_null("Root/HealProgressPanel/Margin/VBox/HealBar") as ProgressBar
@onready var inventory_overlay: ColorRect = get_node_or_null("Root/InventoryOverlay") as ColorRect
@onready var inv_slot_count_label: Label = (
	get_node_or_null("Root/InventoryOverlay/Center/Panel/Margin/VBox/Header/SlotCountLabel") as Label
)
@onready var inv_slot_grid: GridContainer = (
	get_node_or_null("Root/InventoryOverlay/Center/Panel/Margin/VBox/Body/SlotGrid") as GridContainer
)
@onready var inv_preview_viewport: SubViewport = (
	get_node_or_null(
		"Root/InventoryOverlay/Center/Panel/Margin/VBox/Body/DetailPanel/Margin/VBox/PreviewContainer/PreviewViewport"
	)
	as SubViewport
)
@onready var inv_preview_pivot: Node3D = (
	get_node_or_null(
		"Root/InventoryOverlay/Center/Panel/Margin/VBox/Body/DetailPanel/Margin/VBox/PreviewContainer/PreviewViewport/PreviewPivot"
	)
	as Node3D
)
@onready var inv_item_category_label: Label = (
	get_node_or_null("Root/InventoryOverlay/Center/Panel/Margin/VBox/Body/DetailPanel/Margin/VBox/ItemCategoryLabel")
	as Label
)
@onready var inv_item_title_label: Label = (
	get_node_or_null("Root/InventoryOverlay/Center/Panel/Margin/VBox/Body/DetailPanel/Margin/VBox/ItemTitleLabel")
	as Label
)
@onready var inv_item_desc_label: Label = (
	get_node_or_null("Root/InventoryOverlay/Center/Panel/Margin/VBox/Body/DetailPanel/Margin/VBox/ItemDescLabel")
	as Label
)
@onready var inv_use_button: Button = (
	get_node_or_null("Root/InventoryOverlay/Center/Panel/Margin/VBox/Body/DetailPanel/Margin/VBox/UseItemButton")
	as Button
)
@onready var inv_close_button: Button = (
	get_node_or_null("Root/InventoryOverlay/Center/Panel/Margin/VBox/Footer/CloseInventoryButton") as Button
)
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
@onready var micro_key_hint: Label = get_node_or_null("Root/MicroKeyHint") as Label
@onready var glitch_warning_label: Label = get_node_or_null("Root/GlitchWarningLabel") as Label
@onready var end_round_overlay: ColorRect = $Root/EndRoundOverlay
@onready var end_vignette: ColorRect = get_node_or_null("Root/EndRoundOverlay/EndVignette") as ColorRect
@onready var end_panel: PanelContainer = get_node_or_null("Root/EndRoundOverlay/Center/EndPanel") as PanelContainer
@onready var end_title_label: Label = $Root/EndRoundOverlay/Center/EndPanel/Margin/VBox/TitleLabel
@onready var end_summary_label: Label = $Root/EndRoundOverlay/Center/EndPanel/Margin/VBox/SummaryLabel
@onready var end_footer_label: Label = get_node_or_null("Root/EndRoundOverlay/EndFooterLabel") as Label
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
var _dossier_entries: Array = []
var _selected_dossier_index: int = 0
var _inventory_items: Array = []
var _selected_inv_index: int = 0
var _inv_health: int = 100
var _inv_max_health: int = 100
var _inv_is_healing: bool = false
var _inv_slot_buttons: Array[Button] = []
var _inv_slot_icons: Array[TextureRect] = []
var _inv_slot_tags: Array[Label] = []
var _inv_slot_style_normal: StyleBoxFlat = null
var _inv_slot_style_selected: StyleBoxFlat = null
var _last_score_val: int = -1
var _last_files_val: int = -1
var _score_fade_tween: Tween = null
var _last_room_name: String = ""
var _room_toast_tween: Tween = null
var _last_objective_text: String = ""
var _obj_fade_tween: Tween = null
var _map_hint_tween: Tween = null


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
	if keypad_modal:
		keypad_modal.modal_closed.connect(func() -> void: keypad_closed.emit())
	if inv_close_button:
		inv_close_button.pressed.connect(close_inventory)
	if inv_use_button:
		inv_use_button.pressed.connect(_on_inv_use_pressed)
	_build_inventory_slots()
	if DisplayServer.get_name() == "headless" and inv_preview_viewport != null:
		inv_preview_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if AudioManager != null:
		AudioManager.connect_ui_buttons(self)


func _process(delta: float) -> void:
	if is_inventory_open() and inv_preview_pivot != null:
		inv_preview_pivot.rotate_y(deg_to_rad(22.0) * delta)


func update_hud(
	prompt_text: String,
	has_flashlight: bool,
	_is_on: bool,
	battery: float,
	is_charging: bool,
	score: int = 0,
	_quota: int = 600,
	round_time: float = 0.0,
	carried_name: String = "",
	carried_value: int = 0,
	carried_heavy: bool = false,
	intel_count: int = 0,
	intel_total: int = 5,
	needs_slap: bool = false,
	stamina: float = 100.0,
	is_exhausted: bool = false,
	is_overheated: bool = false,
	_current_act: int = 1,
	story_files: int = 0,
	story_files_total: int = 3,
	evac_active: bool = false,
	evac_timer: float = 75.0,
	tx_active: bool = false,
	tx_progress: float = 0.0,
	tx_complete: bool = false,
	stalker_light_adapted: bool = false
) -> void:
	var hud_active := (not _jumpscare_mode) and (end_round_overlay == null or not end_round_overlay.visible)
	if shift_credits_label:
		shift_credits_label.visible = false
	if controls_hint:
		controls_hint.visible = false
	if micro_key_hint:
		micro_key_hint.visible = hud_active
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

	var modal_blocking := is_lore_modal_open() or is_dossier_open() or is_keypad_open() or is_inventory_open()
	var show_ctx := has_flashlight and hud_active and not modal_blocking
	if context_action_label:
		if show_ctx and stalker_light_adapted:
			context_action_label.text = "[F] OVERCHARGE UV"
			context_action_label.modulate = Color(0.42, 0.94, 1.0, 1.0)
			context_action_label.visible = true
		elif show_ctx and (battery < 30.0 or needs_slap or is_overheated):
			context_action_label.text = "[R] TEPUK SENTER"
			_glitch_pulse_time += get_process_delta_time()
			var cp := 0.65 + 0.35 * sin(_glitch_pulse_time * 9.0)
			context_action_label.modulate = Color(1.0, 0.42, 0.20, cp)
			context_action_label.visible = true
		else:
			context_action_label.visible = false

	if glitch_warning_label:
		glitch_warning_label.visible = false

	if score_label:
		score_label.text = "BERKAS B-04: %d/%d" % [story_files, story_files_total]
		score_label.modulate = Color(1.0, 0.36, 0.28, 1.0) if evac_active else Color(0.92, 0.95, 0.98, 1.0)
	if score != _last_score_val or story_files != _last_files_val:
		_last_score_val = score
		_last_files_val = story_files
		if score_panel != null:
			if _score_fade_tween != null and _score_fade_tween.is_valid():
				_score_fade_tween.kill()
			score_panel.modulate.a = 0.95
			_score_fade_tween = create_tween()
			_score_fade_tween.tween_interval(4.0)
			_score_fade_tween.tween_property(score_panel, "modulate:a", 0.35, 0.6)

	if intel_label:
		intel_label.visible = false
		intel_label.text = "Log Insiden: %d / %d" % [intel_count, intel_total]

	if timer_label:
		timer_label.visible = false
		timer_label.text = _format_time(round_time)

	if carry_label:
		if carried_name.is_empty():
			carry_label.visible = false
			carry_label.text = "Membawa: -"
		else:
			var tag := " [BERAT]" if carried_heavy else ""
			carry_label.text = "%s (+%d)%s" % [carried_name, carried_value, tag]
			carry_label.modulate = Color(1.0, 0.78, 0.28, 1.0) if carried_heavy else Color(0.55, 0.92, 1.0, 1.0)
			carry_label.visible = true

	if quota_banner:
		quota_banner.visible = false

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

	if is_charging:
		status_label.text = "MENGISI..."
		status_label.modulate = Color(0.45, 0.9, 1.0, 1.0)
		status_label.visible = true
	elif is_overheated:
		status_label.text = "OVERHEAT [R]"
		status_label.modulate = Color(1.0, 0.42, 0.18, 1.0)
		status_label.visible = true
	elif has_flashlight and clamped_bat <= 0.0:
		status_label.text = "BATERAI HABIS"
		status_label.modulate = Color(1.0, 0.32, 0.28, 1.0)
		status_label.visible = true
	elif has_flashlight and clamped_bat <= 25.0:
		status_label.text = "BATERAI LEMAH"
		status_label.modulate = Color(1.0, 0.55, 0.22, 1.0)
		status_label.visible = true
	else:
		status_label.visible = false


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


func open_lore_note(title: String, loc: String, body: String, awarded_bonus: bool, _intel_val: int = 50) -> void:
	if lore_modal == null:
		return
	if lore_location_label:
		lore_location_label.text = "LOKASI: %s" % loc
	if lore_title_label:
		lore_title_label.text = title
	if lore_body_label:
		lore_body_label.text = body
	if lore_intel_label:
		lore_intel_label.text = "CATATAN TERSIMPAN DI DENAH [M]" if awarded_bonus else "CATATAN SUDAH TERCATAT"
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


static func compute_evaluation_grade(
	score: int, is_victory: bool, story_files_collected: int, transmission_complete: bool
) -> String:
	if is_victory and (score >= 1500 or (transmission_complete and story_files_collected >= 3)):
		return "S"
	if is_victory and (score >= 1000 or story_files_collected >= 2 or transmission_complete):
		return "A"
	if (is_victory and score >= 500) or (not is_victory and score >= 700):
		return "B"
	return "C"


func update_map_notes(entries: Array) -> void:
	if map_notes_label == null:
		return
	var blocks: PackedStringArray = []
	for item in entries:
		if not (item is Dictionary):
			continue
		var d: Dictionary = item
		if not bool(d.get("unlocked", false)):
			continue
		var loc := str(d.get("location", "-"))
		var title := str(d.get("title", "CATATAN"))
		var body := str(d.get("body", ""))
		blocks.append("[%s]\n%s\n%s" % [loc, title, body])
	map_notes_label.text = "Belum ada catatan ditemukan." if blocks.is_empty() else "\n\n".join(blocks)


func show_end_round(
	is_victory: bool,
	score: int,
	_quota: int,
	round_time: float,
	can_retry: bool,
	_intel_count: int = 0,
	_intel_total: int = 5,
	_funny_titles: Array = [],
	ending_type: String = "",
	_story_files_collected: int = 0,
	_story_files_total: int = 3,
	transmission_complete: bool = false
) -> void:
	if end_round_overlay == null:
		return
	hide_radio_briefing()
	close_lore_note()
	close_dossier()
	close_keypad()
	close_inventory()
	set_facility_map_open(false)
	if evac_banner:
		evac_banner.visible = false
	if tx_banner:
		tx_banner.visible = false
	if medkit_hint_label:
		medkit_hint_label.visible = false
	if heal_progress_panel:
		heal_progress_panel.visible = false
	if micro_key_hint:
		micro_key_hint.visible = false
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

	var title_txt := "SELAMAT DARI SEKTOR B-04"
	var title_col := Color(0.86, 0.84, 0.78, 1.0)
	var narrative := "Lift membawa sisa dokumen ke permukaan. Sektor B-04 disegel kembali."
	var overlay_tint := Color(0.02, 0.022, 0.024, 0.78)
	var vig_tint := Color(0.05, 0.06, 0.055, 0.88)

	if resolved == "transmission":
		title_txt = "TRANSMISI TERBUKA"
		title_col = Color(0.82, 0.88, 0.90, 1.0)
		narrative = "Bukti eksperimen terkirim keluar sebelum sinyal karantina diputus."
		overlay_tint = Color(0.015, 0.022, 0.028, 0.78)
		vig_tint = Color(0.03, 0.055, 0.075, 0.88)
	elif resolved == "lost_contact":
		title_txt = "GAME OVER"
		title_col = Color(0.78, 0.22, 0.20, 1.0)
		narrative = "Kegelapan Sub-Level B-04 menelan jejakmu."
		overlay_tint = Color(0.03, 0.01, 0.01, 0.78)
		vig_tint = Color(0.24, 0.02, 0.02, 0.90)

	end_round_overlay.color = overlay_tint
	if end_vignette != null and end_vignette.material is ShaderMaterial:
		(end_vignette.material as ShaderMaterial).set_shader_parameter("tint", vig_tint)
	if end_title_label:
		end_title_label.text = title_txt
		end_title_label.modulate = title_col
	if end_summary_label:
		end_summary_label.text = narrative
	if end_footer_label:
		end_footer_label.text = "Skor: %d | Waktu: %s" % [score, _format_time(round_time)]
		end_footer_label.visible = is_victory
	if play_again_button:
		play_again_button.visible = can_retry
	if play_again_button and play_again_button.visible:
		play_again_button.grab_focus()
	elif end_main_menu_button:
		end_main_menu_button.grab_focus()


func hide_end_round() -> void:
	if end_round_overlay:
		end_round_overlay.visible = false
	if end_footer_label:
		end_footer_label.visible = false


func trigger_damage_flash() -> void:
	if damage_flash == null:
		return
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	damage_flash.color = Color(0.85, 0.05, 0.05, 0.68)
	_flash_tween = create_tween()
	_flash_tween.tween_property(damage_flash, "color:a", 0.0, 0.50)


func set_proximity_terror(intensity: float) -> void:
	if terror_vignette == null:
		return
	var clamped := clampf(intensity, 0.0, 1.0)
	if clamped <= 0.01:
		terror_vignette.color.a = 0.0
		return
	_terror_pulse_time += get_process_delta_time()
	var pulse := 0.55 + 0.45 * sin(_terror_pulse_time * (5.2 + clamped * 4.5))
	terror_vignette.color = Color(0.45, 0.02, 0.03, clamped * 0.34 * pulse)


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


func reset_map_visited() -> void:
	if facility_map_canvas != null:
		facility_map_canvas.reset_visited_rooms()


func update_navigation(
	player_pos: Vector3,
	player_forward: Vector3,
	breaker_active: bool,
	current_act: int = 1,
	collected_story_ids: Array[String] = [],
	evac_active: bool = false,
	tx_active: bool = false,
	tx_complete: bool = false,
	shortcut_unlocked: bool = false,
	quarantine_unlocked: bool = false,
	escape_b05_active: bool = false,
	doors_state: Dictionary = {},
	log_03_read: bool = false,
	security_unlocked: bool = false,
	has_override: bool = false,
	evidence_count: int = 0
) -> void:
	var room := FacilityMapCanvas.resolve_room_name(player_pos)
	if room != _last_room_name:
		_last_room_name = room
		if room_name_label:
			room_name_label.text = room
		if room_badge_panel:
			if _room_toast_tween != null and _room_toast_tween.is_valid():
				_room_toast_tween.kill()
			room_badge_panel.visible = true
			room_badge_panel.modulate.a = 0.95
			_room_toast_tween = create_tween()
			_room_toast_tween.tween_interval(2.5)
			_room_toast_tween.tween_property(room_badge_panel, "modulate:a", 0.0, 0.45)
			_room_toast_tween.tween_callback(
				func() -> void:
					if room_badge_panel != null:
						room_badge_panel.visible = false
			)
	if facility_map_canvas:
		facility_map_canvas.update_map_state(
			player_pos,
			player_forward,
			breaker_active,
			current_act,
			collected_story_ids,
			evac_active,
			tx_active,
			tx_complete,
			shortcut_unlocked,
			quarantine_unlocked,
			escape_b05_active,
			doors_state,
			log_03_read,
			security_unlocked,
			has_override,
			evidence_count
		)


func set_solo_injured(injured: bool) -> void:
	update_health_vignette(65 if injured else 100, 100)


func update_health_vignette(health: int, max_health: int = 100) -> void:
	var hud_ok := not _jumpscare_mode and (end_round_overlay == null or not end_round_overlay.visible)
	var show_inj := hud_ok and health > 0 and health < max_health
	if injured_vignette:
		injured_vignette.visible = show_inj
		if show_inj and injured_vignette.material is ShaderMaterial:
			var strength := 0.18
			if health <= 35:
				_injured_pulse_time += get_process_delta_time()
				strength = 0.42 + 0.18 * (0.5 + 0.5 * sin(_injured_pulse_time * 4.2))
			(injured_vignette.material as ShaderMaterial).set_shader_parameter("intensity", strength)
	if injured_warning_label:
		injured_warning_label.visible = false


func update_medkit_and_heal_ui(medkit_count: int, is_healing: bool, heal_progress: float) -> void:
	var hud_ok := not _jumpscare_mode and (end_round_overlay == null or not end_round_overlay.visible)
	if medkit_hint_label:
		medkit_hint_label.visible = hud_ok and medkit_count > 0
		if medkit_hint_label.visible:
			medkit_hint_label.text = "[H] P3K: %d" % medkit_count
	if heal_progress_panel:
		heal_progress_panel.visible = hud_ok and is_healing
	if heal_bar and is_healing:
		heal_bar.value = clampf(heal_progress, 0.0, 1.0) * 100.0


func _build_inventory_slots() -> void:
	if inv_slot_grid == null or not _inv_slot_buttons.is_empty():
		return
	_inv_slot_style_normal = StyleBoxFlat.new()
	_inv_slot_style_normal.bg_color = Color(0.075, 0.082, 0.094, 0.94)
	_inv_slot_style_normal.border_width_left = 1
	_inv_slot_style_normal.border_width_top = 1
	_inv_slot_style_normal.border_width_right = 1
	_inv_slot_style_normal.border_width_bottom = 1
	_inv_slot_style_normal.border_color = Color(0.18, 0.192, 0.212, 0.9)
	_inv_slot_style_normal.corner_radius_top_left = 1
	_inv_slot_style_normal.corner_radius_top_right = 1
	_inv_slot_style_normal.corner_radius_bottom_right = 1
	_inv_slot_style_normal.corner_radius_bottom_left = 1

	_inv_slot_style_selected = StyleBoxFlat.new()
	_inv_slot_style_selected.bg_color = Color(0.11, 0.118, 0.13, 0.96)
	_inv_slot_style_selected.border_width_left = 1
	_inv_slot_style_selected.border_width_top = 1
	_inv_slot_style_selected.border_width_right = 1
	_inv_slot_style_selected.border_width_bottom = 1
	_inv_slot_style_selected.border_color = Color(0.788, 0.643, 0.388, 1.0)
	_inv_slot_style_selected.corner_radius_top_left = 1
	_inv_slot_style_selected.corner_radius_top_right = 1
	_inv_slot_style_selected.corner_radius_bottom_right = 1
	_inv_slot_style_selected.corner_radius_bottom_left = 1

	for i in range(8):
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(92, 92)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.text = ""
		btn.add_theme_stylebox_override("normal", _inv_slot_style_normal)
		btn.add_theme_stylebox_override("hover", _inv_slot_style_selected)
		btn.add_theme_stylebox_override("focus", _inv_slot_style_selected)
		btn.add_theme_stylebox_override("pressed", _inv_slot_style_selected)

		var vbox := VBoxContainer.new()
		vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_theme_constant_override("separation", 2)
		btn.add_child(vbox)

		var icon_rect := TextureRect.new()
		icon_rect.custom_minimum_size = Vector2(56, 56)
		icon_rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(icon_rect)

		var tag_lbl := Label.new()
		tag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag_lbl.clip_text = true
		tag_lbl.add_theme_font_size_override("font_size", 11)
		tag_lbl.add_theme_color_override("font_color", Color(0.902, 0.886, 0.847, 0.92))
		vbox.add_child(tag_lbl)

		btn.pressed.connect(select_inventory_slot.bind(i))
		inv_slot_grid.add_child(btn)
		_inv_slot_buttons.append(btn)
		_inv_slot_icons.append(icon_rect)
		_inv_slot_tags.append(tag_lbl)


func _get_item_icon(item_id: String, category: String) -> Texture2D:
	if item_id == "medkit":
		return ICON_MEDKIT
	if item_id == "quarantine_keycard":
		return ICON_KEYCARD
	if item_id == "lift_override":
		return ICON_LIFT_OVERRIDE
	if category == "evidence" or item_id.begins_with("file_"):
		return ICON_STORY_FILE
	return null


func _get_item_short_tag(it: Dictionary) -> String:
	var item_id := str(it.get("id", ""))
	if item_id == "medkit":
		return "P3K"
	if item_id == "quarantine_keycard":
		return "KARTU B-04"
	if item_id == "lift_override":
		return "OVERRIDE"
	if item_id == "file_server_log":
		return "BERKAS 01"
	if item_id == "file_director_mandate":
		return "BERKAS 02"
	if item_id == "file_bio_09":
		return "BERKAS 03"
	return str(it.get("name", "ITEM")).substr(0, 10).to_upper()


func _rebuild_inventory_preview(it: Dictionary) -> void:
	if inv_preview_pivot == null:
		return
	for ch in inv_preview_pivot.get_children():
		inv_preview_pivot.remove_child(ch)
		ch.queue_free()
	if it.is_empty():
		return
	var item_id := str(it.get("id", ""))
	var cat := str(it.get("category", ""))
	inv_preview_pivot.rotation = Vector3(0.0, 0.45, 0.0)
	if item_id == "medkit":
		var wmat := StandardMaterial3D.new()
		wmat.albedo_color = Color(0.88, 0.89, 0.86, 1.0)
		wmat.roughness = 0.42
		wmat.metallic = 0.08
		var rmat := StandardMaterial3D.new()
		rmat.albedo_color = Color(0.68, 0.14, 0.12, 1.0)
		rmat.roughness = 0.38
		var mmat := StandardMaterial3D.new()
		mmat.albedo_color = Color(0.20, 0.22, 0.24, 1.0)
		mmat.metallic = 0.65
		mmat.roughness = 0.48
		_add_preview_box(Vector3(0.34, 0.14, 0.24), Vector3(0.0, 0.0, 0.0), wmat)
		_add_preview_box(Vector3(0.14, 0.016, 0.045), Vector3(0.0, 0.075, 0.0), rmat)
		_add_preview_box(Vector3(0.045, 0.016, 0.14), Vector3(0.0, 0.075, 0.0), rmat)
		_add_preview_box(Vector3(0.12, 0.03, 0.025), Vector3(0.0, 0.01, 0.13), mmat)
		_add_preview_box(Vector3(0.04, 0.025, 0.02), Vector3(-0.11, 0.02, 0.125), mmat)
		_add_preview_box(Vector3(0.04, 0.025, 0.02), Vector3(0.11, 0.02, 0.125), mmat)
	elif item_id == "quarantine_keycard" or item_id == "lift_override":
		var accent := Color(0.24, 0.96, 0.68, 1.0) if item_id == "quarantine_keycard" else Color(1.0, 0.72, 0.18, 1.0)
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color(0.14, 0.16, 0.20, 1.0)
		bmat.metallic = 0.65
		bmat.roughness = 0.42
		var gmat := StandardMaterial3D.new()
		gmat.albedo_color = accent
		gmat.emission_enabled = true
		gmat.emission = accent
		gmat.emission_energy_multiplier = 1.6
		_add_preview_box(Vector3(0.28, 0.06, 0.18), Vector3(0.0, 0.0, 0.0), bmat)
		_add_preview_box(Vector3(0.24, 0.025, 0.05), Vector3(0.0, 0.036, 0.0), gmat)
	elif cat == "evidence" or item_id.begins_with("file_"):
		var accent := Color(0.24, 0.86, 1.0, 1.0)
		if item_id == "file_director_mandate":
			accent = Color(1.0, 0.76, 0.24, 1.0)
		elif item_id == "file_bio_09":
			accent = Color(0.22, 0.96, 0.78, 1.0)
		var cmat := StandardMaterial3D.new()
		cmat.albedo_color = Color(0.18, 0.21, 0.25, 1.0)
		cmat.metallic = 0.55
		cmat.roughness = 0.46
		var smat := StandardMaterial3D.new()
		smat.albedo_color = accent
		smat.emission_enabled = true
		smat.emission = accent
		smat.emission_energy_multiplier = 1.6
		_add_preview_box(Vector3(0.34, 0.12, 0.26), Vector3(0.0, 0.0, 0.0), cmat)
		_add_preview_box(Vector3(0.36, 0.04, 0.06), Vector3(0.0, 0.06, 0.11), smat)


func _add_preview_box(size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	inv_preview_pivot.add_child(mi)


func open_inventory(items: Array, health: int, max_health: int = 100, is_healing: bool = false) -> void:
	if inventory_overlay == null:
		return
	close_lore_note()
	close_dossier()
	set_facility_map_open(false)
	refresh_inventory(items, health, max_health, is_healing)
	inventory_overlay.visible = true
	if prompt_label:
		prompt_label.visible = false
	if inv_close_button:
		inv_close_button.call_deferred("grab_focus")


func refresh_inventory(items: Array, health: int, max_health: int = 100, is_healing: bool = false) -> void:
	_inventory_items = items.duplicate(true)
	_inv_health = health
	_inv_max_health = max_health
	_inv_is_healing = is_healing
	if inv_slot_count_label:
		inv_slot_count_label.text = "%d / 8" % _inventory_items.size()
	for i in range(_inv_slot_buttons.size()):
		var btn := _inv_slot_buttons[i]
		var icon_rect := _inv_slot_icons[i]
		var tag_lbl := _inv_slot_tags[i]
		btn.text = ""
		if i < _inventory_items.size() and _inventory_items[i] is Dictionary:
			var it: Dictionary = _inventory_items[i]
			icon_rect.texture = _get_item_icon(str(it.get("id", "")), str(it.get("category", "")))
			icon_rect.visible = icon_rect.texture != null
			tag_lbl.text = _get_item_short_tag(it)
			btn.modulate = Color(1.0, 1.0, 1.0, 1.0)
		else:
			icon_rect.texture = null
			icon_rect.visible = false
			tag_lbl.text = ""
			btn.modulate = Color(0.65, 0.65, 0.66, 0.72)
	select_inventory_slot(clampi(_selected_inv_index, 0, 7))


func select_inventory_slot(idx: int) -> void:
	_selected_inv_index = clampi(idx, 0, 7)
	for i in range(_inv_slot_buttons.size()):
		var st := _inv_slot_style_selected if i == _selected_inv_index else _inv_slot_style_normal
		if st != null:
			_inv_slot_buttons[i].add_theme_stylebox_override("normal", st)
	if _selected_inv_index >= _inventory_items.size() or not (_inventory_items[_selected_inv_index] is Dictionary):
		_rebuild_inventory_preview({})
		if inv_item_category_label:
			inv_item_category_label.text = "-"
		if inv_item_title_label:
			inv_item_title_label.text = "Slot Kosong"
		if inv_item_desc_label:
			inv_item_desc_label.text = "Pilih item untuk melihat detail."
		if inv_use_button:
			inv_use_button.visible = false
		return
	var it: Dictionary = _inventory_items[_selected_inv_index]
	_rebuild_inventory_preview(it)
	var cat := str(it.get("category", ""))
	var cat_label := "BARANG"
	if cat == "evidence":
		cat_label = "BUKTI B-04"
	elif cat == "key_item":
		cat_label = "KUNCI / AKSES"
	elif cat == "consumable":
		cat_label = "MEDIS"
	if inv_item_category_label:
		inv_item_category_label.text = cat_label
	if inv_item_title_label:
		inv_item_title_label.text = str(it.get("name", "Item"))
	if inv_item_desc_label:
		inv_item_desc_label.text = str(it.get("description", ""))
	if inv_use_button:
		var is_medkit := str(it.get("id", "")) == "medkit"
		inv_use_button.visible = is_medkit
		inv_use_button.disabled = (not is_medkit) or _inv_health >= _inv_max_health or _inv_is_healing


func _on_inv_use_pressed() -> void:
	if _selected_inv_index >= _inventory_items.size():
		return
	var it: Dictionary = _inventory_items[_selected_inv_index]
	if str(it.get("id", "")) == "medkit":
		inventory_use_medkit_pressed.emit()


func close_inventory() -> void:
	if inventory_overlay == null or not inventory_overlay.visible:
		return
	inventory_overlay.visible = false
	inventory_closed.emit()


func is_inventory_open() -> bool:
	return inventory_overlay != null and inventory_overlay.visible


func update_objective(stage_text: String, is_complete: bool = false) -> void:
	if objective_panel:
		objective_panel.visible = (not _jumpscare_mode) and (end_round_overlay == null or not end_round_overlay.visible)
	if objective_text_label:
		objective_text_label.text = stage_text
		objective_text_label.modulate = Color(0.55, 0.94, 0.66, 1.0) if is_complete else Color(0.90, 0.92, 0.95, 1.0)
	if stage_text != _last_objective_text:
		_last_objective_text = stage_text
		if objective_panel != null and objective_panel.visible:
			if _obj_fade_tween != null and _obj_fade_tween.is_valid():
				_obj_fade_tween.kill()
			objective_panel.modulate.a = 0.95
			_obj_fade_tween = create_tween()
			_obj_fade_tween.tween_interval(3.0)
			_obj_fade_tween.tween_property(objective_panel, "modulate:a", 0.55, 0.55)


func show_map_hint_briefly(duration: float = 4.0) -> void:
	if map_hint_label == null:
		return
	if _map_hint_tween != null and _map_hint_tween.is_valid():
		_map_hint_tween.kill()
	map_hint_label.visible = true
	map_hint_label.modulate.a = 0.90
	_map_hint_tween = create_tween()
	_map_hint_tween.tween_interval(maxf(0.5, duration - 0.5))
	_map_hint_tween.tween_property(map_hint_label, "modulate:a", 0.0, 0.5)
	_map_hint_tween.tween_callback(
		func() -> void:
			if map_hint_label != null:
				map_hint_label.visible = false
	)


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


func open_keypad(door: Node) -> void:
	if keypad_modal == null:
		return
	close_lore_note()
	close_dossier()
	if prompt_label:
		prompt_label.visible = false
	if context_action_label:
		context_action_label.visible = false
	keypad_modal.open_for_door(door)


func close_keypad() -> void:
	if keypad_modal != null and keypad_modal.is_open():
		keypad_modal.close_modal()


func is_keypad_open() -> bool:
	return keypad_modal != null and keypad_modal.is_open()


func set_jumpscare_mode(active: bool) -> void:
	_jumpscare_mode = active
	if score_panel:
		score_panel.visible = not active
	if room_badge_panel and active:
		room_badge_panel.visible = false
	if map_hint_label:
		map_hint_label.visible = false
	if objective_panel:
		objective_panel.visible = not active
	if battery_panel:
		battery_panel.visible = not active
	if crosshair:
		crosshair.visible = not active
	if controls_hint:
		controls_hint.visible = false
	if micro_key_hint:
		micro_key_hint.visible = not active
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
		close_keypad()
		set_facility_map_open(false)
		set_solo_injured(false)
		set_downed_bodycam(false)
		if context_action_label:
			context_action_label.visible = false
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
