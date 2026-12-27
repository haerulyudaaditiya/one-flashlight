class_name CreditsModal
extends Control

signal back_pressed

@onready var back_button: Button = $Center/Panel/Margin/VBox/BackButton


func _ready() -> void:
	if back_button != null:
		back_button.pressed.connect(func() -> void: back_pressed.emit())
	if AudioManager != null:
		AudioManager.connect_ui_buttons(self)


func open_modal() -> void:
	show()
	if back_button != null:
		back_button.call_deferred("grab_focus")


func close_modal() -> void:
	hide()
