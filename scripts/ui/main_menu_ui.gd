class_name MainMenuUI
extends Control

signal start_story_pressed
signal quit_pressed

@onready var root_menu_panel: PanelContainer = $Margin/RootMenuPanel
@onready var play_button: Button = $Margin/RootMenuPanel/Inner/VBox/PlayButton
@onready var tutorial_button: Button = $Margin/RootMenuPanel/Inner/VBox/TutorialButton
@onready var options_button: Button = $Margin/RootMenuPanel/Inner/VBox/OptionsButton
@onready var credits_button: Button = get_node_or_null("Margin/RootMenuPanel/Inner/VBox/CreditsButton") as Button
@onready var tutorial_modal: TutorialModal = $TutorialModal
@onready var options_modal: OptionsModal = $OptionsModal
@onready var credits_modal: CreditsModal = get_node_or_null("CreditsModal") as CreditsModal


func _ready() -> void:
	if tutorial_modal:
		tutorial_modal.back_pressed.connect(_on_tutorial_back_pressed)
	if options_modal:
		options_modal.back_pressed.connect(_on_options_back_pressed)
	if credits_modal:
		credits_modal.back_pressed.connect(_on_credits_back_pressed)
	if AudioManager != null:
		AudioManager.connect_ui_buttons(self)
	show_root_menu(play_button)


func show_menu() -> void:
	show()
	show_root_menu(play_button)


func hide_menu() -> void:
	if tutorial_modal:
		tutorial_modal.close_modal()
	if options_modal:
		options_modal.close_modal()
	if credits_modal:
		credits_modal.close_modal()
	hide()


func is_menu_visible() -> bool:
	return visible


func show_root_menu(focus_target: Control = null) -> void:
	if tutorial_modal:
		tutorial_modal.close_modal()
	if options_modal:
		options_modal.close_modal()
	if credits_modal:
		credits_modal.close_modal()
	if root_menu_panel:
		root_menu_panel.show()
	var target := focus_target if focus_target != null else play_button
	if target:
		target.call_deferred("grab_focus")


func open_tutorial() -> void:
	if root_menu_panel:
		root_menu_panel.hide()
	if options_modal:
		options_modal.close_modal()
	if credits_modal:
		credits_modal.close_modal()
	if tutorial_modal:
		tutorial_modal.open_modal()


func open_options() -> void:
	if root_menu_panel:
		root_menu_panel.hide()
	if tutorial_modal:
		tutorial_modal.close_modal()
	if credits_modal:
		credits_modal.close_modal()
	if options_modal:
		options_modal.open_modal()


func open_credits() -> void:
	if root_menu_panel:
		root_menu_panel.hide()
	if tutorial_modal:
		tutorial_modal.close_modal()
	if options_modal:
		options_modal.close_modal()
	if credits_modal:
		credits_modal.open_modal()


func handle_escape() -> bool:
	if tutorial_modal and tutorial_modal.visible:
		show_root_menu(tutorial_button)
		return true
	if options_modal and options_modal.visible:
		show_root_menu(options_button)
		return true
	if credits_modal and credits_modal.visible:
		show_root_menu(credits_button)
		return true
	return false


func _on_play_button_pressed() -> void:
	start_story_pressed.emit()


func _on_tutorial_button_pressed() -> void:
	open_tutorial()


func _on_options_button_pressed() -> void:
	open_options()


func _on_credits_button_pressed() -> void:
	open_credits()


func _on_tutorial_back_pressed() -> void:
	show_root_menu(tutorial_button)


func _on_options_back_pressed() -> void:
	show_root_menu(options_button)


func _on_credits_back_pressed() -> void:
	show_root_menu(credits_button)


func _on_quit_pressed() -> void:
	quit_pressed.emit()
