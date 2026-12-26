class_name MainMenuUI
extends Control

signal solo_pressed(nickname: String, skin: String)
signal host_pressed(nickname: String, skin: String)
signal join_pressed(nickname: String, skin: String, address: String)
signal quit_pressed

const SKIN_LABELS: Array[String] = ["Biru", "Kuning", "Hijau", "Merah"]
const SKIN_IDS: Array[String] = ["blue", "yellow", "green", "red"]

@onready var root_menu_panel: PanelContainer = $Margin/RootMenuPanel
@onready var play_panel: PanelContainer = $Margin/PlayPanel
@onready var play_button: Button = $Margin/RootMenuPanel/Inner/VBox/PlayButton
@onready var tutorial_button: Button = $Margin/RootMenuPanel/Inner/VBox/TutorialButton
@onready var options_button: Button = $Margin/RootMenuPanel/Inner/VBox/OptionsButton
@onready var skin_input: OptionButton = $Margin/PlayPanel/Inner/VBox/SkinRow/SkinInput
@onready var nick_input: LineEdit = $Margin/PlayPanel/Inner/VBox/NickRow/NickInput
@onready var solo_button: Button = $Margin/PlayPanel/Inner/VBox/SoloButton
@onready var address_input: LineEdit = $Margin/PlayPanel/Inner/VBox/JoinRow/AddressInput
@onready var host_ip_hint_label: Label = $Margin/PlayPanel/Inner/VBox/HostIpHintLabel
@onready var tutorial_modal: TutorialModal = $TutorialModal
@onready var options_modal: OptionsModal = $OptionsModal


func _ready() -> void:
	skin_input.clear()
	for skin_name in SKIN_LABELS:
		skin_input.add_item(skin_name)
	skin_input.select(0)
	if address_input and address_input.text.strip_edges().is_empty():
		address_input.text = Network.SERVER_ADDRESS

	if tutorial_modal:
		tutorial_modal.back_pressed.connect(_on_tutorial_back_pressed)
	if options_modal:
		options_modal.back_pressed.connect(_on_options_back_pressed)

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
	hide()


func is_menu_visible() -> bool:
	return visible


func show_root_menu(focus_target: Control = null) -> void:
	if play_panel:
		play_panel.hide()
	if tutorial_modal:
		tutorial_modal.close_modal()
	if options_modal:
		options_modal.close_modal()
	if root_menu_panel:
		root_menu_panel.show()
	var target := focus_target if focus_target != null else play_button
	if target:
		target.call_deferred("grab_focus")


func open_play_panel() -> void:
	if root_menu_panel:
		root_menu_panel.hide()
	if tutorial_modal:
		tutorial_modal.close_modal()
	if options_modal:
		options_modal.close_modal()
	if play_panel:
		play_panel.show()
	if solo_button:
		solo_button.call_deferred("grab_focus")


func open_tutorial() -> void:
	if root_menu_panel:
		root_menu_panel.hide()
	if play_panel:
		play_panel.hide()
	if options_modal:
		options_modal.close_modal()
	if tutorial_modal:
		tutorial_modal.open_modal()


func open_options() -> void:
	if root_menu_panel:
		root_menu_panel.hide()
	if play_panel:
		play_panel.hide()
	if tutorial_modal:
		tutorial_modal.close_modal()
	if options_modal:
		options_modal.open_modal()


func handle_escape() -> bool:
	if tutorial_modal and tutorial_modal.visible:
		show_root_menu(tutorial_button)
		return true
	if options_modal and options_modal.visible:
		show_root_menu(options_button)
		return true
	if play_panel and play_panel.visible:
		show_root_menu(play_button)
		return true
	return false


func set_lan_ip_hint(ip: String) -> void:
	if host_ip_hint_label == null:
		return
	var clean_ip := ip.strip_edges()
	if clean_ip.is_empty() or clean_ip == Network.SERVER_ADDRESS:
		host_ip_hint_label.hide()
		return
	host_ip_hint_label.text = "IP LAN PC ini: %s" % clean_ip
	host_ip_hint_label.show()


func get_skin() -> String:
	var idx := clampi(skin_input.selected, 0, SKIN_IDS.size() - 1)
	return SKIN_IDS[idx]


func _on_play_button_pressed() -> void:
	open_play_panel()


func _on_tutorial_button_pressed() -> void:
	open_tutorial()


func _on_options_button_pressed() -> void:
	open_options()


func _on_play_back_pressed() -> void:
	show_root_menu(play_button)


func _on_tutorial_back_pressed() -> void:
	show_root_menu(tutorial_button)


func _on_options_back_pressed() -> void:
	show_root_menu(options_button)


func _on_solo_pressed() -> void:
	var nickname := nick_input.text.strip_edges()
	var skin := get_skin()
	solo_pressed.emit(nickname, skin)


func _on_host_pressed() -> void:
	var nickname := nick_input.text.strip_edges()
	var skin := get_skin()
	host_pressed.emit(nickname, skin)


func _on_join_pressed() -> void:
	var nickname := nick_input.text.strip_edges()
	var skin := get_skin()
	var address := address_input.text.strip_edges()
	if address.is_empty():
		address = Network.SERVER_ADDRESS
	join_pressed.emit(nickname, skin, address)


func _on_quit_pressed() -> void:
	quit_pressed.emit()
