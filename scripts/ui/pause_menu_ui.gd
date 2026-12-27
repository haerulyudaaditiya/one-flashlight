class_name PauseMenuUI
extends Control

signal resume_pressed
signal dossier_pressed
signal main_menu_pressed
signal quit_pressed

@onready var menu_panel: PanelContainer = $Overlay/Center/MenuPanel
@onready var resume_button: Button = $Overlay/Center/MenuPanel/Margin/Buttons/ResumeButton
@onready var dossier_button: Button = get_node_or_null("Overlay/Center/MenuPanel/Margin/Buttons/DossierButton") as Button
@onready var tutorial_button: Button = $Overlay/Center/MenuPanel/Margin/Buttons/TutorialButton
@onready var options_button: Button = $Overlay/Center/MenuPanel/Margin/Buttons/OptionsButton
@onready var tutorial_modal: TutorialModal = $TutorialModal
@onready var options_modal: OptionsModal = $OptionsModal


func _ready() -> void:
	if tutorial_modal:
		tutorial_modal.back_pressed.connect(_on_tutorial_back_pressed)
	if options_modal:
		options_modal.back_pressed.connect(_on_options_back_pressed)
	if AudioManager != null:
		AudioManager.connect_ui_buttons(self)
	hide()


func show_menu() -> void:
	if tutorial_modal:
		tutorial_modal.close_modal()
	if options_modal:
		options_modal.close_modal()
	if menu_panel:
		menu_panel.show()
	show()
	if resume_button:
		resume_button.call_deferred("grab_focus")


func hide_menu() -> void:
	if tutorial_modal:
		tutorial_modal.close_modal()
	if options_modal:
		options_modal.close_modal()
	if menu_panel:
		menu_panel.show()
	hide()


func is_menu_visible() -> bool:
	return visible


func open_tutorial() -> void:
	if menu_panel:
		menu_panel.hide()
	if options_modal:
		options_modal.close_modal()
	if tutorial_modal:
		tutorial_modal.open_modal()


func open_options() -> void:
	if menu_panel:
		menu_panel.hide()
	if tutorial_modal:
		tutorial_modal.close_modal()
	if options_modal:
		options_modal.open_modal()


func handle_escape() -> bool:
	if tutorial_modal and tutorial_modal.visible:
		_on_tutorial_back_pressed()
		return true
	if options_modal and options_modal.visible:
		_on_options_back_pressed()
		return true
	return false


func _on_tutorial_pressed() -> void:
	open_tutorial()


func _on_options_pressed() -> void:
	open_options()


func _on_tutorial_back_pressed() -> void:
	if tutorial_modal:
		tutorial_modal.close_modal()
	if menu_panel:
		menu_panel.show()
	if tutorial_button:
		tutorial_button.call_deferred("grab_focus")


func _on_options_back_pressed() -> void:
	if options_modal:
		options_modal.close_modal()
	if menu_panel:
		menu_panel.show()
	if options_button:
		options_button.call_deferred("grab_focus")


func _on_resume_pressed() -> void:
	resume_pressed.emit()


func _on_dossier_pressed() -> void:
	dossier_pressed.emit()


func _on_main_menu_pressed() -> void:
	main_menu_pressed.emit()


func _on_quit_pressed() -> void:
	quit_pressed.emit()
