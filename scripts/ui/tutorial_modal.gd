class_name TutorialModal
extends Control

signal back_pressed

@onready var back_button: Button = $Center/Panel/Margin/VBox/Footer/BackButton


func _ready() -> void:
	if AudioManager != null:
		AudioManager.connect_ui_buttons(self)
	hide()


func open_modal() -> void:
	show()
	if back_button:
		back_button.call_deferred("grab_focus")


func close_modal() -> void:
	hide()


func _on_back_button_pressed() -> void:
	back_pressed.emit()
