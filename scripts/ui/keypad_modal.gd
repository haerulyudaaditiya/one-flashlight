class_name KeypadModal
extends Control

signal code_submitted(code: String)
signal modal_closed

const MAX_DIGITS: int = 4

var _target_door: Node = null
var _entered: String = ""
var _busy: bool = false

@onready var display_label: Label = $Center/Panel/Margin/VBox/DisplayPanel/DisplayLabel
@onready var status_label: Label = $Center/Panel/Margin/VBox/StatusLabel
@onready var grid: GridContainer = $Center/Panel/Margin/VBox/Grid
@onready var cancel_button: Button = $Center/Panel/Margin/VBox/CancelButton


func _ready() -> void:
	hide()
	if grid != null:
		for ch in grid.get_children():
			if ch is Button:
				var btn := ch as Button
				var txt := btn.text.strip_edges()
				btn.pressed.connect(_on_key_pressed.bind(txt))
	if cancel_button != null:
		cancel_button.pressed.connect(close_modal)
	_refresh_display()


func open_for_door(door: Node) -> void:
	_target_door = door
	_entered = ""
	_busy = false
	if status_label != null:
		status_label.text = "KODE 4-DIGIT (CEK LOG ARSIP / GUDANG)"
		status_label.modulate = Color(0.604, 0.596, 0.569, 0.92)
	_refresh_display()
	show()
	var btn1 := grid.get_node_or_null("Btn1") as Button if grid != null else null
	if btn1 != null:
		btn1.call_deferred("grab_focus")
	elif cancel_button != null:
		cancel_button.call_deferred("grab_focus")


func close_modal() -> void:
	if not visible:
		return
	hide()
	_target_door = null
	_entered = ""
	_busy = false
	modal_closed.emit()


func is_open() -> bool:
	return visible


func _input(event: InputEvent) -> void:
	if not visible or _busy or not (event is InputEventKey):
		return
	var kev := event as InputEventKey
	if not kev.pressed or kev.echo:
		return
	var kc := kev.keycode if kev.keycode != KEY_NONE else kev.physical_keycode
	if kc >= KEY_0 and kc <= KEY_9:
		_append_digit(str(kc - KEY_0))
		get_viewport().set_input_as_handled()
	elif kc >= KEY_KP_0 and kc <= KEY_KP_9:
		_append_digit(str(kc - KEY_KP_0))
		get_viewport().set_input_as_handled()
	elif kc == KEY_BACKSPACE:
		_clear_code()
		get_viewport().set_input_as_handled()
	elif kc == KEY_ENTER or kc == KEY_KP_ENTER:
		_submit_code()
		get_viewport().set_input_as_handled()
	elif kc == KEY_ESCAPE:
		close_modal()
		get_viewport().set_input_as_handled()


func _on_key_pressed(label: String) -> void:
	if _busy:
		return
	if label == "CLR":
		_clear_code()
	elif label == "OK":
		_submit_code()
	else:
		_append_digit(label)


func _append_digit(digit: String) -> void:
	if _entered.length() >= MAX_DIGITS:
		return
	_entered += digit
	if AudioManager != null:
		AudioManager.play_ui(&"sfx_ui_click")
	_refresh_display()


func _clear_code() -> void:
	_entered = ""
	if AudioManager != null:
		AudioManager.play_ui(&"sfx_ui_click")
	if status_label != null:
		status_label.text = "KODE 4-DIGIT (CEK LOG ARSIP / GUDANG)"
		status_label.modulate = Color(0.604, 0.596, 0.569, 0.92)
	_refresh_display()


func _submit_code() -> void:
	var submitted := _entered
	code_submitted.emit(submitted)
	if _target_door == null or not _target_door.has_method("try_unlock_keypad"):
		close_modal()
		return
	var ok := bool(_target_door.call("try_unlock_keypad", submitted))
	if ok:
		_busy = true
		if status_label != null:
			status_label.text = "AKSES DITERIMA"
			status_label.modulate = Color(0.32, 0.98, 0.54, 1.0)
		if AudioManager != null:
			AudioManager.play_sfx_2d(&"sfx_elevator_ding", 0.0, -2.0)
		if DisplayServer.get_name() == "headless":
			close_modal()
		else:
			var tw := create_tween()
			tw.tween_interval(0.35)
			tw.tween_callback(close_modal)
	else:
		_entered = ""
		_refresh_display()
		if status_label != null:
			status_label.text = "KODE SALAH"
			status_label.modulate = Color(1.0, 0.30, 0.24, 1.0)
		if AudioManager != null:
			AudioManager.play_sfx_2d(&"sfx_locker_toggle", 0.05, -2.0)


func _refresh_display() -> void:
	if display_label == null:
		return
	var slots: PackedStringArray = []
	for i in range(MAX_DIGITS):
		if i < _entered.length():
			slots.append(_entered.substr(i, 1))
		else:
			slots.append("_")
	display_label.text = " ".join(slots)
