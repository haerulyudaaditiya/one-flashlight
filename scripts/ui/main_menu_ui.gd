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
@onready var character_button: Button = get_node_or_null("Margin/RootMenuPanel/Inner/VBox/CharacterButton") as Button
@onready var tutorial_button: Button = $Margin/RootMenuPanel/Inner/VBox/TutorialButton
@onready var options_button: Button = $Margin/RootMenuPanel/Inner/VBox/OptionsButton
@onready var credits_button: Button = get_node_or_null("Margin/RootMenuPanel/Inner/VBox/CreditsButton") as Button
@onready var skin_input: OptionButton = $Margin/PlayPanel/Inner/VBox/SkinRow/SkinInput
@onready var nick_input: LineEdit = $Margin/PlayPanel/Inner/VBox/NickRow/NickInput
@onready var solo_button: Button = $Margin/PlayPanel/Inner/VBox/SoloButton
@onready var address_input: LineEdit = $Margin/PlayPanel/Inner/VBox/JoinRow/AddressInput
@onready var host_ip_hint_label: Label = $Margin/PlayPanel/Inner/VBox/HostIpHintLabel
@onready var lan_rooms_list: VBoxContainer = (
	get_node_or_null("Margin/PlayPanel/Inner/VBox/LanRoomsScroll/LanRoomsList") as VBoxContainer
)
@onready var tutorial_modal: TutorialModal = $TutorialModal
@onready var options_modal: OptionsModal = $OptionsModal
@onready var credits_modal: CreditsModal = get_node_or_null("CreditsModal") as CreditsModal
@onready var character_modal: CharacterCustomModal = get_node_or_null("CharacterCustomModal") as CharacterCustomModal

var _last_synced_callsign: String = ""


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
	if credits_modal:
		credits_modal.back_pressed.connect(_on_credits_back_pressed)
	if character_modal:
		character_modal.saved.connect(_on_character_saved)
		character_modal.back_pressed.connect(_on_character_back_pressed)
	if SettingsManager != null:
		_last_synced_callsign = SettingsManager.player_callsign
		if nick_input and nick_input.text.strip_edges().is_empty():
			nick_input.text = _last_synced_callsign
		if not SettingsManager.profile_changed.is_connected(_on_profile_changed):
			SettingsManager.profile_changed.connect(_on_profile_changed)
	if not Network.lan_rooms_updated.is_connected(_refresh_lan_rooms):
		Network.lan_rooms_updated.connect(_refresh_lan_rooms)

	if AudioManager != null:
		AudioManager.connect_ui_buttons(self)

	show_root_menu(play_button)


func _exit_tree() -> void:
	Network.stop_lan_discovery()


func show_menu() -> void:
	show()
	show_root_menu(play_button)


func hide_menu() -> void:
	Network.stop_lan_discovery()
	if tutorial_modal:
		tutorial_modal.close_modal()
	if options_modal:
		options_modal.close_modal()
	if credits_modal:
		credits_modal.close_modal()
	if character_modal:
		character_modal.close_modal()
	hide()


func is_menu_visible() -> bool:
	return visible


func show_root_menu(focus_target: Control = null) -> void:
	Network.stop_lan_discovery()
	if play_panel:
		play_panel.hide()
	if tutorial_modal:
		tutorial_modal.close_modal()
	if options_modal:
		options_modal.close_modal()
	if credits_modal:
		credits_modal.close_modal()
	if character_modal:
		character_modal.close_modal()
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
	if credits_modal:
		credits_modal.close_modal()
	if character_modal:
		character_modal.close_modal()
	if nick_input and SettingsManager != null and nick_input.text.strip_edges().is_empty():
		nick_input.text = SettingsManager.player_callsign
	if play_panel:
		play_panel.show()
	Network.start_lan_discovery()
	_refresh_lan_rooms(Network.get_discovered_rooms())
	if solo_button:
		solo_button.call_deferred("grab_focus")


func open_character_modal() -> void:
	Network.stop_lan_discovery()
	if root_menu_panel:
		root_menu_panel.hide()
	if play_panel:
		play_panel.hide()
	if tutorial_modal:
		tutorial_modal.close_modal()
	if options_modal:
		options_modal.close_modal()
	if credits_modal:
		credits_modal.close_modal()
	if character_modal:
		character_modal.open_modal()


func open_tutorial() -> void:
	Network.stop_lan_discovery()
	if root_menu_panel:
		root_menu_panel.hide()
	if play_panel:
		play_panel.hide()
	if options_modal:
		options_modal.close_modal()
	if credits_modal:
		credits_modal.close_modal()
	if character_modal:
		character_modal.close_modal()
	if tutorial_modal:
		tutorial_modal.open_modal()


func open_options() -> void:
	Network.stop_lan_discovery()
	if root_menu_panel:
		root_menu_panel.hide()
	if play_panel:
		play_panel.hide()
	if tutorial_modal:
		tutorial_modal.close_modal()
	if credits_modal:
		credits_modal.close_modal()
	if character_modal:
		character_modal.close_modal()
	if options_modal:
		options_modal.open_modal()


func open_credits() -> void:
	Network.stop_lan_discovery()
	if root_menu_panel:
		root_menu_panel.hide()
	if play_panel:
		play_panel.hide()
	if tutorial_modal:
		tutorial_modal.close_modal()
	if options_modal:
		options_modal.close_modal()
	if character_modal:
		character_modal.close_modal()
	if credits_modal:
		credits_modal.open_modal()


func handle_escape() -> bool:
	if character_modal and character_modal.visible:
		show_root_menu(character_button)
		return true
	if tutorial_modal and tutorial_modal.visible:
		show_root_menu(tutorial_button)
		return true
	if options_modal and options_modal.visible:
		show_root_menu(options_button)
		return true
	if credits_modal and credits_modal.visible:
		show_root_menu(credits_button)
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


func _refresh_lan_rooms(rooms: Array) -> void:
	if lan_rooms_list == null:
		return
	for ch in lan_rooms_list.get_children():
		lan_rooms_list.remove_child(ch)
		ch.queue_free()
	if rooms.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.name = "EmptyLanLabel"
		empty_lbl.text = "Mencari room LAN di jaringan..."
		empty_lbl.add_theme_font_size_override("font_size", 12)
		empty_lbl.add_theme_color_override("font_color", Color(0.62, 0.67, 0.74, 0.85))
		lan_rooms_list.add_child(empty_lbl)
		return
	for room_var in rooms:
		if not (room_var is Dictionary):
			continue
		var r := room_var as Dictionary
		var room_ip := str(r.get("ip", Network.SERVER_ADDRESS))
		var room_name := str(r.get("name", "Room LAN"))
		var cur_p := int(r.get("players", 1))
		var max_p := int(r.get("max_players", Network.MAX_PLAYERS))
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(0, 30)
		btn.add_theme_font_size_override("font_size", 13)
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.text = "%s (%d/%d) - %s" % [room_name, cur_p, max_p, room_ip]
		btn.pressed.connect(
			func() -> void:
				address_input.text = room_ip
				join_pressed.emit(nick_input.text.strip_edges(), get_skin(), room_ip)
		)
		lan_rooms_list.add_child(btn)


func get_skin() -> String:
	var idx := clampi(skin_input.selected, 0, SKIN_IDS.size() - 1)
	return SKIN_IDS[idx]


func _on_play_button_pressed() -> void:
	open_play_panel()


func _on_character_button_pressed() -> void:
	open_character_modal()


func _on_character_saved() -> void:
	_on_profile_changed()
	show_root_menu(character_button)


func _on_character_back_pressed() -> void:
	show_root_menu(character_button)


func _on_profile_changed() -> void:
	if SettingsManager == null:
		return
	var new_cs := SettingsManager.player_callsign
	if (
		nick_input
		and (nick_input.text.strip_edges().is_empty() or nick_input.text.strip_edges() == _last_synced_callsign)
	):
		nick_input.text = new_cs
	_last_synced_callsign = new_cs


func _on_tutorial_button_pressed() -> void:
	open_tutorial()


func _on_options_button_pressed() -> void:
	open_options()


func _on_credits_button_pressed() -> void:
	open_credits()


func _on_credits_back_pressed() -> void:
	show_root_menu(credits_button)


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
