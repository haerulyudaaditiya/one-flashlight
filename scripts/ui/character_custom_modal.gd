class_name CharacterCustomModal
extends Control

signal saved
signal back_pressed

const PLAYER_SCENE: PackedScene = preload("res://scenes/level/player.tscn")

var _draft_callsign: String = "KRU-04"
var _draft_suit_id: int = 0
var _draft_headgear_id: int = 0
var _draft_division_id: int = 0
var _preview_avatar: Character = null
var _is_dragging: bool = false
var _suit_buttons: Array[Button] = []
var _headgear_buttons: Array[Button] = []
var _division_buttons: Array[Button] = []

@onready
var preview_container: SubViewportContainer = $Center/Panel/Margin/VBox/Content/PreviewCol/PreviewBox/PreviewContainer
@onready
var preview_pivot: Node3D = $Center/Panel/Margin/VBox/Content/PreviewCol/PreviewBox/PreviewContainer/PreviewViewport/PreviewPivot
@onready var preview_identity_label: Label = $Center/Panel/Margin/VBox/Content/PreviewCol/IdentityBadge
@onready var callsign_input: LineEdit = $Center/Panel/Margin/VBox/Content/FormCol/CallsignRow/CallsignInput
@onready var suit_grid: GridContainer = $Center/Panel/Margin/VBox/Content/FormCol/SuitGrid
@onready var headgear_grid: GridContainer = $Center/Panel/Margin/VBox/Content/FormCol/HeadgearGrid
@onready var division_grid: GridContainer = $Center/Panel/Margin/VBox/Content/FormCol/DivisionGrid
@onready var save_button: Button = $Center/Panel/Margin/VBox/Footer/SaveButton
@onready var back_button: Button = $Center/Panel/Margin/VBox/Footer/BackButton


func _ready() -> void:
	_build_option_buttons()
	_spawn_preview_avatar()
	if preview_container != null:
		preview_container.gui_input.connect(_on_preview_gui_input)
	if callsign_input != null:
		callsign_input.text_changed.connect(_on_callsign_changed)
	if save_button != null:
		save_button.pressed.connect(_on_save_pressed)
	if back_button != null:
		back_button.pressed.connect(_on_back_pressed)
	if AudioManager != null:
		AudioManager.connect_ui_buttons(self)
	hide()


func _process(delta: float) -> void:
	if not visible or preview_pivot == null:
		return
	if not _is_dragging:
		preview_pivot.rotation.y += delta * 0.25


func _build_option_buttons() -> void:
	if suit_grid != null:
		for ch in suit_grid.get_children():
			ch.queue_free()
		_suit_buttons.clear()
		var presets: Array[Dictionary] = SettingsManager.SUIT_PRESETS if SettingsManager != null else []
		for i in range(presets.size()):
			var preset := presets[i]
			var btn := Button.new()
			btn.custom_minimum_size = Vector2(0, 34)
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			btn.toggle_mode = true
			btn.add_theme_font_size_override("font_size", 12)
			btn.text = str(preset.get("name", "Seragam %d" % i))
			var swatch := ColorRect.new()
			swatch.color = preset.get("strip", Color.WHITE)
			swatch.custom_minimum_size = Vector2(10, 0)
			swatch.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
			swatch.offset_right = 6.0
			swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
			btn.add_child(swatch)
			btn.pressed.connect(_select_suit.bind(i))
			suit_grid.add_child(btn)
			_suit_buttons.append(btn)

	if headgear_grid != null:
		for ch in headgear_grid.get_children():
			ch.queue_free()
		_headgear_buttons.clear()
		var hg_names: Array[String] = SettingsManager.HEADGEAR_NAMES if SettingsManager != null else []
		for i in range(hg_names.size()):
			var btn := Button.new()
			btn.custom_minimum_size = Vector2(0, 32)
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			btn.toggle_mode = true
			btn.add_theme_font_size_override("font_size", 13)
			btn.text = hg_names[i]
			btn.pressed.connect(_select_headgear.bind(i))
			headgear_grid.add_child(btn)
			_headgear_buttons.append(btn)

	if division_grid != null:
		for ch in division_grid.get_children():
			ch.queue_free()
		_division_buttons.clear()
		var div_names: Array[String] = SettingsManager.DIVISION_NAMES if SettingsManager != null else []
		for i in range(div_names.size()):
			var btn := Button.new()
			btn.custom_minimum_size = Vector2(0, 32)
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			btn.toggle_mode = true
			btn.add_theme_font_size_override("font_size", 12)
			btn.text = div_names[i]
			btn.pressed.connect(_select_division.bind(i))
			division_grid.add_child(btn)
			_division_buttons.append(btn)


func _spawn_preview_avatar() -> void:
	if preview_pivot == null or _preview_avatar != null:
		return
	var avatar := PLAYER_SCENE.instantiate() as Character
	if avatar == null:
		return
	avatar.is_preview_avatar = true
	avatar.name = "PreviewAvatar"
	avatar.profile_callsign = _draft_callsign
	avatar.suit_color_id = _draft_suit_id
	avatar.headgear_id = _draft_headgear_id
	avatar.division_id = _draft_division_id
	avatar.position = Vector3.ZERO
	avatar.rotation = Vector3.ZERO
	preview_pivot.add_child(avatar)
	_preview_avatar = avatar


func open_modal() -> void:
	if SettingsManager != null:
		_draft_callsign = SettingsManager.player_callsign
		_draft_suit_id = SettingsManager.suit_color_id
		_draft_headgear_id = SettingsManager.headgear_id
		_draft_division_id = SettingsManager.division_id
	if callsign_input != null:
		callsign_input.text = _draft_callsign
	if preview_pivot != null:
		preview_pivot.rotation.y = 0.0
	_refresh_selection_visuals()
	_apply_preview()
	show()
	if save_button != null:
		save_button.call_deferred("grab_focus")


func close_modal() -> void:
	_is_dragging = false
	hide()


func _select_suit(idx: int) -> void:
	_draft_suit_id = clampi(idx, 0, maxi(0, _suit_buttons.size() - 1))
	_refresh_selection_visuals()
	_apply_preview()


func _select_headgear(idx: int) -> void:
	_draft_headgear_id = clampi(idx, 0, maxi(0, _headgear_buttons.size() - 1))
	_refresh_selection_visuals()
	_apply_preview()


func _select_division(idx: int) -> void:
	_draft_division_id = clampi(idx, 0, maxi(0, _division_buttons.size() - 1))
	_refresh_selection_visuals()
	_apply_preview()


func _on_callsign_changed(new_text: String) -> void:
	if SettingsManager != null:
		_draft_callsign = SettingsManager.sanitize_callsign(new_text)
	else:
		_draft_callsign = new_text.strip_edges() if not new_text.strip_edges().is_empty() else "KRU-04"
	_apply_preview()


func _refresh_selection_visuals() -> void:
	for i in range(_suit_buttons.size()):
		_suit_buttons[i].set_pressed_no_signal(i == _draft_suit_id)
		_suit_buttons[i].modulate = Color(1.0, 0.94, 0.72, 1.0) if i == _draft_suit_id else Color(0.84, 0.86, 0.90, 0.9)
	for i in range(_headgear_buttons.size()):
		_headgear_buttons[i].set_pressed_no_signal(i == _draft_headgear_id)
		_headgear_buttons[i].modulate = (
			Color(1.0, 0.94, 0.72, 1.0) if i == _draft_headgear_id else Color(0.84, 0.86, 0.90, 0.9)
		)
	for i in range(_division_buttons.size()):
		_division_buttons[i].set_pressed_no_signal(i == _draft_division_id)
		_division_buttons[i].modulate = (
			Color(1.0, 0.94, 0.72, 1.0) if i == _draft_division_id else Color(0.84, 0.86, 0.90, 0.9)
		)


func _apply_preview() -> void:
	if _preview_avatar != null:
		_preview_avatar.apply_character_profile(_draft_callsign, _draft_suit_id, _draft_headgear_id, _draft_division_id)
	if preview_identity_label != null:
		var div_name := (
			SettingsManager.get_division_name(_draft_division_id) if SettingsManager != null else "DIVISI SALVAGE"
		)
		preview_identity_label.text = "%s\n%s\n[SERET UNTUK MEMUTAR]" % [_draft_callsign, div_name]


func _on_preview_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_is_dragging = mb.pressed
	elif event is InputEventMouseMotion and _is_dragging and preview_pivot != null:
		var mm := event as InputEventMouseMotion
		preview_pivot.rotation.y += mm.relative.x * 0.012


func _on_save_pressed() -> void:
	var raw_cs := callsign_input.text if callsign_input != null else _draft_callsign
	if SettingsManager != null:
		SettingsManager.set_player_profile(raw_cs, _draft_suit_id, _draft_headgear_id, _draft_division_id, true)
		_draft_callsign = SettingsManager.player_callsign
	saved.emit()


func _on_back_pressed() -> void:
	back_pressed.emit()
