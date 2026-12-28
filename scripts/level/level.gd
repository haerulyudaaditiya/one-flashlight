extends Node3D

const MAX_CHAT_MESSAGE_LENGTH := 160
const MIN_NICKNAME_HEIGHT := 2.0
const MAX_NICKNAME_HEIGHT := 8.0
const FLASHLIGHT_SCENE: PackedScene = preload("res://scenes/items/shared_flashlight.tscn")
const FLASHLIGHT_SPAWN_POS := Vector3(0.0, 0.8, 13.4)
const COLD_OPEN_DURATION: float = 4.2
const LIFT_STAGE_B_TIMEOUT: float = 14.0

@export var player_scene: PackedScene

var chat_visible := false
var player_list_visible := false

var _player_nickname_heights: Dictionary = {}
var _nickname_heights_requested := false
var _nickname_height_requesters: Dictionary = {}
var _proximity_terror: float = 0.0
var _heartbeat_timer: float = 0.0
var _jumpscare_active: bool = false
var _jumpscare_timer: float = 0.0
var _pending_gameover_data: Dictionary = {}
var _was_in_playing_round: bool = false
var _radar_beep_timer: float = 0.0
var _elevator_intro_active: bool = false
var _elevator_intro_timer: float = 0.0
var _lift_stage_b_active: bool = false
var _lift_stage_b_timer: float = 0.0
var _lift_stage_b_radio2_sent: bool = false
var _lift_open_triggered: bool = false
var _dossier_from_pause: bool = false
var _flashlight_claimed_this_shift: bool = false

@onready var players_container: Node3D = $PlayersContainer
@onready var item_container: Node3D = $Environment/ItemContainer
@onready var round_manager: RoundManager = $RoundManager
@onready var game_hud: GameHUD = $GameHUD
@onready var main_menu: MainMenuUI = $MainMenuUI
@onready var multiplayer_chat: MultiplayerChatUI = $MultiplayerChatUI
@onready var player_list_ui: PlayerListUI = $PlayerListUI
@onready var pause_menu: PauseMenuUI = $PauseMenuUI
@onready var menu_camera: MenuCamera = $MenuCamera3D
@onready var psx_post_fx: PsxPostFX = $PsxPostFX


func _ready() -> void:
	after_ready()

	if Network.is_dedicated_headless():
		Network.start_host("", "")
		_ensure_flashlight_spawned()
		round_manager.start_new_round()

	pause_menu.hide_menu()
	main_menu.show_menu()
	_activate_menu_camera()
	if not Network.is_dedicated_headless() and AudioManager != null:
		AudioManager.play_bgm(&"bgm_menu", 0.8)
	multiplayer_chat.set_process_input(true)

	main_menu.solo_pressed.connect(_on_solo_pressed)
	main_menu.host_pressed.connect(_on_host_pressed)
	main_menu.join_pressed.connect(_on_join_pressed)
	main_menu.quit_pressed.connect(_on_quit_pressed)
	pause_menu.resume_pressed.connect(_on_pause_resume_pressed)
	pause_menu.dossier_pressed.connect(func() -> void: open_dossier_modal(true))
	pause_menu.main_menu_pressed.connect(_on_pause_main_menu_pressed)
	pause_menu.quit_pressed.connect(_on_pause_quit_pressed)

	if multiplayer_chat:
		multiplayer_chat.message_sent.connect(_on_chat_message_sent)

	if round_manager:
		round_manager.round_state_changed.connect(_on_round_state_changed)
		round_manager.lore_state_changed.connect(_on_lore_state_changed)
		round_manager.damage_flash_requested.connect(_on_damage_flash_requested)
		round_manager.jumpscare_requested.connect(_on_jumpscare_requested)
		if game_hud != null:
			round_manager.panic_ping_received.connect(game_hud.add_panic_ping)
	if game_hud:
		game_hud.play_again_pressed.connect(_on_end_play_again_pressed)
		game_hud.end_main_menu_pressed.connect(_on_end_main_menu_pressed)
		game_hud.lore_modal_closed.connect(_update_mouse_mode)
		game_hud.dossier_closed.connect(_on_dossier_closed)

	Network.server_disconnected.connect(_on_server_disconnected)
	Network.player_connected.connect(_on_player_connected)
	Network.player_disconnected.connect(_on_network_player_disconnected)
	multiplayer.peer_disconnected.connect(_remove_player)
	if SettingsManager != null:
		SettingsManager.graphics_quality_changed.connect(_apply_graphics_quality)
		SettingsManager.brightness_changed.connect(_apply_brightness)
		_apply_graphics_quality(SettingsManager.graphics_quality)
		_apply_brightness(SettingsManager.brightness)
	_update_mouse_mode()


func _apply_brightness(value: float) -> void:
	var we := get_node_or_null("Environment/WorldEnvironment") as WorldEnvironment
	if we != null and we.environment != null:
		we.environment.tonemap_exposure = clampf(value, 0.85, 1.85)


func _apply_graphics_quality(quality: int) -> void:
	var we := get_node_or_null("Environment/WorldEnvironment") as WorldEnvironment
	if we != null and we.environment != null:
		var env := we.environment
		match quality:
			SettingsManager.GraphicsQuality.HIGH:
				env.volumetric_fog_enabled = true
				env.fog_enabled = false
				env.ssao_enabled = true
				env.ssr_enabled = true
				env.glow_enabled = true
			SettingsManager.GraphicsQuality.MEDIUM:
				env.volumetric_fog_enabled = true
				env.fog_enabled = false
				env.ssao_enabled = true
				env.ssr_enabled = false
				env.glow_enabled = true
			_:
				env.volumetric_fog_enabled = false
				env.fog_enabled = true
				env.ssao_enabled = false
				env.ssr_enabled = false
				env.glow_enabled = false
	var fm := get_node_or_null("Environment/FacilityMap")
	if fm != null and fm.has_method("set_multi_shadow_enabled"):
		fm.call("set_multi_shadow_enabled", quality == SettingsManager.GraphicsQuality.HIGH)


func _process(delta: float) -> void:
	if main_menu.is_menu_visible() and not LootModelFactory.is_cache_warm():
		LootModelFactory.warm_next_cached_scene()

	if _jumpscare_active:
		_jumpscare_timer -= delta
		if _jumpscare_timer <= 0.0:
			_finish_jumpscare()

	if _elevator_intro_active:
		_elevator_intro_timer += delta
		var fm := get_node_or_null("Environment/FacilityMap")
		if fm != null and fm.has_method("set_elevator_descent_flash"):
			fm.call("set_elevator_descent_flash", true, _elevator_intro_timer)
		var intro_p := _get_local_player()
		if intro_p != null:
			intro_p.add_camera_trauma(0.10 * delta * 6.0)
		if _elevator_intro_timer >= COLD_OPEN_DURATION:
			enter_lift_stage_b()
	elif _lift_stage_b_active:
		_lift_stage_b_timer += delta
		var fm_b := get_node_or_null("Environment/FacilityMap")
		if fm_b != null and fm_b.has_method("set_elevator_descent_flash"):
			fm_b.call("set_elevator_descent_flash", true, _lift_stage_b_timer)
		if _lift_stage_b_timer >= 4.6 and not _lift_stage_b_radio2_sent:
			_lift_stage_b_radio2_sent = true
			if game_hud != null:
				game_hud.show_radio_briefing(
					5.2,
					"PUSAT: Ambil senter UV di depanmu. Jangan berjalan dalam gelap, Subjek 09 masih aktif di luar."
				)
		var fl_b := item_container.get_node_or_null("SharedFlashlight") as SharedFlashlight
		var claimed := fl_b != null and fl_b.holder_peer_id > 0
		if not _lift_open_triggered and (claimed or _lift_stage_b_timer >= LIFT_STAGE_B_TIMEOUT):
			_lift_open_triggered = true
			if multiplayer.has_multiplayer_peer() and multiplayer.is_server():
				sync_lift_opening_doors_open.rpc()
			else:
				_open_lift_after_opening()

	var in_game := (
		not main_menu.is_menu_visible() and not pause_menu.is_menu_visible() and multiplayer.has_multiplayer_peer()
	)
	if player_list_visible:
		_hide_player_list()

	var local_player := _get_local_player() if in_game else null
	var target_terror := 0.0
	if (
		in_game
		and not _jumpscare_active
		and local_player != null
		and not local_player.is_downed
		and round_manager != null
		and not round_manager.is_round_ended()
		and not round_manager.is_position_in_safe_zone(local_player.global_position)
	):
		var stalker := get_node_or_null("Environment/EnemyContainer/ShyStalker") as ShyStalker
		if (
			stalker != null
			and not stalker.is_dormant
			and stalker.current_state != ShyStalker.AIState.STUNNED_SHY
			and stalker.current_state != ShyStalker.AIState.RETREAT
		):
			var dist := local_player.global_position.distance_to(stalker.global_position)
			if dist < 12.0:
				target_terror = clampf((12.0 - dist) / 9.5, 0.0, 1.0)
				if stalker.current_state == ShyStalker.AIState.CHASE:
					target_terror = clampf(target_terror * 1.35, 0.0, 1.0)
	var terror_rate := 4.5 if target_terror > _proximity_terror else 2.5
	_proximity_terror = lerpf(_proximity_terror, target_terror, minf(1.0, delta * terror_rate))
	if psx_post_fx != null:
		psx_post_fx.set_terror_intensity(_proximity_terror)
	if local_player != null:
		local_player.set_proximity_terror(_proximity_terror)
	if game_hud != null:
		game_hud.set_proximity_terror(_proximity_terror)
	var fl_terror := item_container.get_node_or_null("SharedFlashlight") as SharedFlashlight
	if fl_terror != null:
		fl_terror.set_proximity_terror(_proximity_terror)
	var injured_pulse := (
		0.45
		if (
			local_player != null
			and local_player.solo_injured
			and round_manager != null
			and not round_manager.is_round_ended()
		)
		else 0.0
	)
	var hb_intensity := maxf(_proximity_terror, injured_pulse)
	if (
		hb_intensity > 0.12
		and not _jumpscare_active
		and DisplayServer.get_name() != "headless"
		and AudioManager != null
	):
		_heartbeat_timer -= delta
		if _heartbeat_timer <= 0.0:
			AudioManager.play_sfx_2d(&"sfx_heartbeat", 0.03, lerpf(-16.0, -3.5, hb_intensity), 1.0)
			_heartbeat_timer = lerpf(0.95, 0.38, hb_intensity)
	else:
		_heartbeat_timer = 0.0

	if game_hud:
		game_hud.visible = in_game
		if in_game:
			var flashlight := item_container.get_node_or_null("SharedFlashlight") as SharedFlashlight
			var prompt := local_player.get_interact_prompt() if local_player else ""
			var has_fl := flashlight != null and flashlight.holder_peer_id == multiplayer.get_unique_id()
			var fl_on := flashlight.is_on if flashlight else false
			var fl_bat := flashlight.battery if flashlight else 0.0
			var fl_charge := flashlight.is_charging if flashlight else false
			var carry_name := local_player.carried_loot_name if local_player else ""
			var carry_val := local_player.carried_loot_value if local_player else 0
			var carry_heavy := local_player.carrying_heavy_loot if local_player else false
			var fl_needs_slap := flashlight != null and flashlight.needs_slap_warning()
			var fl_overheated := flashlight != null and flashlight.is_overheated
			var has_radar := round_manager != null and round_manager.has_upgrade("loot_radar")
			var radar_dist := (
				_get_nearest_heavy_loot_distance(local_player.global_position)
				if (has_radar and local_player != null)
				else -1.0
			)
			if (
				has_radar
				and radar_dist >= 0.0
				and not _jumpscare_active
				and round_manager.round_state == RoundManager.RoundState.PLAYING
			):
				_radar_beep_timer -= delta
				if _radar_beep_timer <= 0.0:
					if AudioManager != null:
						AudioManager.play_sfx_2d(&"sfx_radar_beep", 0.03, -6.0)
					_radar_beep_timer = lerpf(0.18, 1.1, clampf((radar_dist - 2.0) / 10.0, 0.0, 1.0))
			else:
				_radar_beep_timer = 0.25
			game_hud.update_hud(
				prompt,
				has_fl,
				fl_on,
				fl_bat,
				fl_charge,
				round_manager.current_score if round_manager else 0,
				round_manager.quota_score if round_manager else 600,
				round_manager.round_time if round_manager else 0.0,
				carry_name,
				carry_val,
				carry_heavy,
				round_manager.get_intel_count() if round_manager else 0,
				RoundManager.TOTAL_LORE_NOTES,
				fl_needs_slap,
				local_player.stamina if local_player else 100.0,
				local_player.is_exhausted if local_player else false,
				round_manager.current_shift if round_manager else 1,
				RoundManager.MAX_SHIFTS,
				round_manager.team_credits if round_manager else 0,
				round_manager.flare_count if round_manager else 0,
				has_radar,
				radar_dist,
				fl_overheated,
				round_manager.current_act if round_manager else 1,
				round_manager.story_files_collected if round_manager else 0,
				RoundManager.TOTAL_STORY_FILES,
				round_manager.evacuation_active if round_manager else false,
				round_manager.evacuation_timer if round_manager else RoundManager.EVACUATION_DURATION,
				round_manager.transmission_active if round_manager else false,
				round_manager.transmission_progress if round_manager else 0.0,
				round_manager.transmission_complete if round_manager else false
			)
			if local_player != null:
				game_hud.update_panic_pings(delta, local_player.get_camera(), local_player.global_position)
			if (
				flashlight != null
				and (
					flashlight.holder_peer_id != 0 or flashlight.global_position.distance_to(FLASHLIGHT_SPAWN_POS) > 1.5
				)
			):
				_flashlight_claimed_this_shift = true
			var breaker_node := (
				get_node_or_null("Environment/FacilityMap/Markers/Interactables/PowerBreaker") as PowerBreaker
			)
			var breaker_active := breaker_node != null and breaker_node.is_activated
			var cur_act := round_manager.current_act if round_manager else 1
			var files_cnt := round_manager.story_files_collected if round_manager else 0
			var evac_on := round_manager.evacuation_active if round_manager else false
			var tx_on := round_manager.transmission_active if round_manager else false
			var tx_done := round_manager.transmission_complete if round_manager else false
			if _lift_stage_b_active or not _flashlight_claimed_this_shift:
				game_hud.update_objective("Ambil Senter UV-B04 [E] di dalam lift.", false)
			elif evac_on:
				if tx_done:
					game_hud.update_objective("Transmisi selesai! Lari ke Lift dan tekan EXTRACT.", true)
				elif tx_on:
					game_hud.update_objective("Bertahan! Tunggu transmisi 100% lalu lari ke Lift.", false)
				else:
					game_hud.update_objective("Kembali ke Lift, atau unggah bukti di Ruang CCTV (TX).", true)
			elif cur_act <= 1 or not breaker_active:
				game_hud.update_objective("Babak 1: Ikuti kabel amber ke Power Breaker.", false)
			else:
				game_hud.update_objective("Babak 2: Amankan berkas B-04 (%d/3) pada Denah [M]." % files_cnt, false)
			if local_player != null:
				var nav_cam := local_player.get_camera()
				var nav_fwd := (
					-nav_cam.global_transform.basis.z if nav_cam != null else -local_player.global_transform.basis.z
				)
				var collected_ids: Array[String] = (
					round_manager.collected_story_file_ids if round_manager != null else []
				)
				game_hud.update_navigation(
					local_player.global_position,
					nav_fwd,
					breaker_active,
					cur_act,
					collected_ids,
					evac_on,
					tx_on,
					tx_done
				)
			var is_downed_now := (
				local_player != null
				and local_player.is_downed
				and round_manager != null
				and not round_manager.is_round_ended()
			)
			game_hud.set_downed_bodycam(is_downed_now)
			var is_injured_now := (
				local_player != null
				and local_player.solo_injured
				and round_manager != null
				and not round_manager.is_round_ended()
			)
			game_hud.set_solo_injured(is_injured_now)


func after_ready() -> void:
	var ip_address: String = ""
	if OS.has_feature("windows"):
		if OS.has_environment("COMPUTERNAME"):
			ip_address = IP.resolve_hostname(str(OS.get_environment("COMPUTERNAME")), IP.TYPE_IPV4)
	elif OS.has_feature("x11"):
		if OS.has_environment("HOSTNAME"):
			ip_address = IP.resolve_hostname(str(OS.get_environment("HOSTNAME")), IP.TYPE_IPV4)
	elif OS.has_feature("OSX"):
		if OS.has_environment("HOSTNAME"):
			ip_address = IP.resolve_hostname(str(OS.get_environment("HOSTNAME")), IP.TYPE_IPV4)
	main_menu.address_input.text = Network.SERVER_ADDRESS
	main_menu.set_lan_ip_hint(ip_address)


func _on_server_disconnected() -> void:
	_reset_session_ui()


func _reset_session_ui() -> void:
	for child in players_container.get_children():
		players_container.remove_child(child)
		child.queue_free()

	var loot_root := get_node_or_null("Environment/ItemContainer")
	if loot_root:
		for child in loot_root.get_children():
			loot_root.remove_child(child)
			child.queue_free()

	var enemy_root := get_node_or_null("Environment/EnemyContainer")
	if enemy_root:
		for child in enemy_root.get_children():
			enemy_root.remove_child(child)
			child.queue_free()

	if round_manager != null:
		round_manager.reset_to_lobby()

	chat_visible = false
	_proximity_terror = 0.0
	_jumpscare_active = false
	_jumpscare_timer = 0.0
	_pending_gameover_data.clear()
	_was_in_playing_round = false
	_elevator_intro_active = false
	_elevator_intro_timer = 0.0
	_lift_stage_b_active = false
	_lift_stage_b_timer = 0.0
	_lift_stage_b_radio2_sent = false
	_lift_open_triggered = false
	if game_hud != null:
		game_hud.hide_cold_open(false)
	_dossier_from_pause = false
	_flashlight_claimed_this_shift = false
	var fm_reset := get_node_or_null("Environment/FacilityMap")
	if fm_reset != null:
		if fm_reset.has_method("set_elevator_doors_closed"):
			fm_reset.call("set_elevator_doors_closed", false, false)
		if fm_reset.has_method("set_elevator_descent_flash"):
			fm_reset.call("set_elevator_descent_flash", false, 0.0)
		if fm_reset.has_method("set_evacuation_lighting"):
			fm_reset.call("set_evacuation_lighting", false)
	if psx_post_fx != null:
		psx_post_fx.set_terror_intensity(0.0)
	_hide_player_list()
	_player_nickname_heights.clear()
	_nickname_heights_requested = false
	_nickname_height_requesters.clear()
	multiplayer_chat.close_chat()
	multiplayer_chat.clear_chat()
	_hide_pause_menu(false)
	if game_hud:
		game_hud.set_jumpscare_mode(false)
		game_hud.set_proximity_terror(0.0)
		game_hud.hide_radio_briefing()
		game_hud.close_lore_note()
		game_hud.close_dossier()
		game_hud.set_facility_map_open(false)
		game_hud.set_solo_injured(false)
		game_hud.clear_panic_pings()
		game_hud.hide_end_round()
	main_menu.show_menu()
	_activate_menu_camera()
	if AudioManager != null:
		AudioManager.play_bgm(&"bgm_menu", 0.8)
	_update_mouse_mode()


func _on_player_connected(peer_id: int, player_info: Dictionary) -> void:
	var player := _add_player(peer_id, player_info)
	if multiplayer.is_server():
		if round_manager != null and player != null:
			round_manager.register_player(peer_id, player.nickname.text)
		if peer_id != 1:
			if player != null:
				player.teleport_to_spawn.rpc_id(peer_id, player.position)
			call_deferred("_sync_nickname_heights_to_peer", peer_id)
			call_deferred("_sync_all_profiles_to_peer", peer_id)
	elif not _nickname_heights_requested:
		_nickname_heights_requested = true
		call_deferred("_request_nickname_heights")
	_refresh_player_list()


func _on_solo_pressed(nickname: String, skin: String) -> void:
	if multiplayer.has_multiplayer_peer():
		Network.leave_game()
	var error := Network.start_solo(nickname, skin)
	if error:
		push_warning("Failed to start solo mode. Error: " + str(error))
		main_menu.show_menu()
		_update_mouse_mode()
		return
	_ensure_flashlight_spawned()
	round_manager.start_new_round()
	main_menu.hide_menu()
	if AudioManager != null:
		AudioManager.play_bgm(&"bgm_facility", 0.8)
	_update_mouse_mode()


func _on_host_pressed(nickname: String, skin: String) -> void:
	if multiplayer.has_multiplayer_peer():
		Network.leave_game()
	var error := Network.start_host(nickname, skin)
	if error:
		push_warning("Failed to host game. Error: " + str(error))
		main_menu.show_menu()
		_update_mouse_mode()
		return
	_ensure_flashlight_spawned()
	round_manager.start_new_round()
	main_menu.hide_menu()
	if AudioManager != null:
		AudioManager.play_bgm(&"bgm_facility", 0.8)
	_update_mouse_mode()


func _on_join_pressed(nickname: String, skin: String, address: String) -> void:
	var error := Network.join_game(nickname, skin, address)
	if error:
		push_warning("Failed to join game. Error: " + str(error))
		main_menu.show_menu()
		_update_mouse_mode()
		return
	main_menu.hide_menu()
	if AudioManager != null:
		AudioManager.play_bgm(&"bgm_facility", 0.8)
	_update_mouse_mode()


func _add_player(id: int, player_info: Dictionary) -> Character:
	if Network.is_dedicated_headless() and id == 1:
		return null

	if players_container.has_node(str(id)):
		return players_container.get_node(str(id)) as Character

	var player := player_scene.instantiate() as Character
	var spawn_pos := get_spawn_point(id)
	player.name = str(id)
	player.position = spawn_pos
	player.set_spawn_point(spawn_pos)
	players_container.add_child(player, true)

	var nick := Network.sanitize_nickname(str(player_info.get("nick", "")), "Player_" + str(id))
	var suit_id := clampi(int(player_info.get("suit_color_id", 0)), 0, 5)
	var hg_id := clampi(int(player_info.get("headgear_id", 0)), 0, 3)
	var div_id := clampi(int(player_info.get("division_id", 0)), 0, 3)
	player.apply_character_profile(nick, suit_id, hg_id, div_id)
	_apply_player_nickname_height(id)
	if player.is_multiplayer_authority() and menu_camera:
		menu_camera.current = false
	return player


func _sync_all_profiles_to_peer(peer_id: int) -> void:
	if not multiplayer.is_server() or peer_id <= 0:
		return
	for child in players_container.get_children():
		var p := child as Character
		if p != null:
			p.sync_character_profile.rpc_id(peer_id, p.profile_callsign, p.suit_color_id, p.headgear_id, p.division_id)


func get_spawn_point(id: int) -> Vector3:
	var spawn_root := get_node_or_null("Environment/FacilityMap/Markers/PlayerSpawnPoints")
	if spawn_root:
		var markers: Array[Marker3D] = []
		for child in spawn_root.get_children():
			if child is Marker3D:
				markers.append(child as Marker3D)
		if not markers.is_empty():
			var idx := (players_container.get_child_count() if id != 1 else 0) % markers.size()
			return markers[idx].global_position if markers[idx].is_inside_tree() else markers[idx].position
	return Vector3(0.0, 0.1, 15.0)


func _ensure_flashlight_spawned() -> void:
	if not multiplayer.has_multiplayer_peer() or not multiplayer.is_server():
		return
	if item_container.has_node("SharedFlashlight"):
		return
	var flashlight := FLASHLIGHT_SCENE.instantiate() as SharedFlashlight
	flashlight.name = "SharedFlashlight"
	flashlight.position = FLASHLIGHT_SPAWN_POS
	item_container.add_child(flashlight, true)


func _on_network_player_disconnected(peer_id: int) -> void:
	if multiplayer.has_multiplayer_peer() and multiplayer.is_server():
		var flashlight := item_container.get_node_or_null("SharedFlashlight") as SharedFlashlight
		if flashlight != null:
			flashlight.force_drop_from_peer(peer_id)
		if round_manager != null:
			round_manager.force_drop_loot_from_peer(peer_id)
			round_manager.release_player_from_lockers(peer_id)


func _remove_player(id: int) -> void:
	_player_nickname_heights.erase(id)
	if multiplayer.has_multiplayer_peer() and multiplayer.is_server():
		var flashlight := item_container.get_node_or_null("SharedFlashlight") as SharedFlashlight
		if flashlight != null:
			flashlight.force_drop_from_peer(id)
		if round_manager != null:
			round_manager.force_drop_loot_from_peer(id)
			round_manager.release_player_from_lockers(id)
	if not players_container.has_node(str(id)):
		call_deferred("_refresh_player_list")
		return
	var player_node := players_container.get_node(str(id))
	if player_node:
		player_node.queue_free()
	if round_manager != null and multiplayer.has_multiplayer_peer() and multiplayer.is_server():
		round_manager.call_deferred("check_all_players_downed")
	call_deferred("_refresh_player_list")


func _on_quit_pressed() -> void:
	Network.leave_game()
	get_tree().quit()


func toggle_chat() -> void:
	if main_menu.is_menu_visible() or is_gameplay_input_blocked():
		return

	multiplayer_chat.toggle_chat()
	chat_visible = multiplayer_chat.is_chat_visible()
	_update_mouse_mode()


func is_chat_visible() -> bool:
	return multiplayer_chat.is_chat_visible()


func _input(event: InputEvent) -> void:
	if _elevator_intro_active and event is InputEventKey:
		var kev := event as InputEventKey
		if kev.pressed and not kev.echo and (kev.keycode == KEY_SPACE or kev.physical_keycode == KEY_SPACE):
			enter_lift_stage_b()
			get_viewport().set_input_as_handled()
		return

	if game_hud != null and game_hud.is_dossier_open():
		var is_tab_close := (
			event is InputEventKey
			and (event as InputEventKey).pressed
			and not (event as InputEventKey).echo
			and (event as InputEventKey).keycode == KEY_TAB
		)
		if event.is_action_pressed("pause") or is_tab_close:
			close_dossier_modal()
			get_viewport().set_input_as_handled()
		return

	if game_hud != null and game_hud.is_lore_modal_open():
		if event.is_action_pressed("pause") or event.is_action_pressed("interact"):
			close_lore_note()
			get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("pause"):
		_handle_pause_action()
		get_viewport().set_input_as_handled()
		return

	if is_gameplay_input_blocked():
		return

	if (
		event is InputEventKey
		and (event as InputEventKey).pressed
		and not (event as InputEventKey).echo
		and (event as InputEventKey).keycode == KEY_TAB
	):
		if (
			not main_menu.is_menu_visible()
			and multiplayer.has_multiplayer_peer()
			and not multiplayer_chat.is_chat_visible()
		):
			open_dossier_modal(false)
			get_viewport().set_input_as_handled()
			return

	if event.is_action_pressed("toggle_map"):
		if (
			not main_menu.is_menu_visible()
			and multiplayer.has_multiplayer_peer()
			and not multiplayer_chat.is_chat_visible()
		):
			if game_hud != null:
				game_hud.toggle_facility_map()
			get_viewport().set_input_as_handled()
			return

	if event.is_action_pressed("toggle_chat"):
		toggle_chat()


func _on_chat_message_sent(message_text: String) -> void:
	chat_visible = multiplayer_chat.is_chat_visible()
	_update_mouse_mode()

	var trimmed_message := _sanitize_chat_message(message_text)
	if trimmed_message.is_empty():
		return

	if multiplayer.is_server():
		_broadcast_chat_message(multiplayer.get_unique_id(), trimmed_message)
	else:
		submit_chat_message.rpc_id(1, trimmed_message)


@rpc("any_peer", "reliable")
func submit_chat_message(message_text: String) -> void:
	if not multiplayer.is_server():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	var trimmed_message := _sanitize_chat_message(message_text)
	if trimmed_message.is_empty():
		return
	_broadcast_chat_message(sender_id, trimmed_message)


func _broadcast_chat_message(sender_id: int, message_text: String) -> void:
	var player_info: Dictionary = Network.players.get(sender_id, {})
	var nick := Network.sanitize_nickname(str(player_info.get("nick", "")), "Player_" + str(sender_id))
	show_chat_message.rpc(nick, message_text)


@rpc("authority", "call_local", "reliable")
func show_chat_message(nick: String, msg: String) -> void:
	multiplayer_chat.add_message(nick, msg)


func _sanitize_chat_message(message_text: String) -> String:
	var clean := message_text.strip_edges()
	if clean.length() > MAX_CHAT_MESSAGE_LENGTH:
		clean = clean.substr(0, MAX_CHAT_MESSAGE_LENGTH)
	return clean


func _show_player_list() -> void:
	if main_menu.is_menu_visible() or pause_menu.is_menu_visible() or not multiplayer.has_multiplayer_peer():
		return
	player_list_visible = true
	player_list_ui.show_players(Network.players, multiplayer.get_unique_id())


func _hide_player_list() -> void:
	player_list_visible = false
	if player_list_ui:
		player_list_ui.hide_players()


func _refresh_player_list() -> void:
	if player_list_visible and player_list_ui:
		player_list_ui.refresh_players(Network.players, multiplayer.get_unique_id())


func register_player_nickname_height(player_id: int, height: float) -> void:
	if not multiplayer.is_server() or player_id <= 0:
		return
	var normalized_height := _normalize_nickname_height(height)
	_store_and_apply_player_nickname_height(player_id, normalized_height)
	sync_player_nickname_height.rpc(player_id, normalized_height)


@rpc("authority", "reliable")
func sync_player_nickname_height(player_id: int, height: float) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	_store_and_apply_player_nickname_height(player_id, _normalize_nickname_height(height))


func _request_nickname_heights() -> void:
	if multiplayer.is_server() or not multiplayer.has_multiplayer_peer():
		return
	request_nickname_heights.rpc_id(1)


@rpc("any_peer", "reliable")
func request_nickname_heights() -> void:
	if not multiplayer.is_server():
		return
	var requester_id := multiplayer.get_remote_sender_id()
	if requester_id <= 0 or _nickname_height_requesters.has(requester_id):
		return
	_nickname_height_requesters[requester_id] = true
	_sync_nickname_heights_to_peer(requester_id)


func _sync_nickname_heights_to_peer(peer_id: int) -> void:
	if not multiplayer.is_server() or peer_id <= 0:
		return
	for child in players_container.get_children():
		var player := child as Character
		if not player:
			continue
		var player_id := str(player.name).to_int()
		var height := float(_player_nickname_heights.get(player_id, player.get_current_nickname_height()))
		sync_player_nickname_height.rpc_id(peer_id, player_id, _normalize_nickname_height(height))


func _store_and_apply_player_nickname_height(player_id: int, height: float) -> void:
	if player_id <= 0:
		return
	_player_nickname_heights[player_id] = height
	_apply_player_nickname_height(player_id)


func _apply_player_nickname_height(player_id: int) -> void:
	if not _player_nickname_heights.has(player_id):
		return
	var player := players_container.get_node_or_null(str(player_id)) as Character
	if player:
		player.apply_synced_nickname_height(float(_player_nickname_heights[player_id]))


func _normalize_nickname_height(height: float) -> float:
	if is_nan(height) or is_inf(height):
		return MIN_NICKNAME_HEIGHT
	return clampf(height, MIN_NICKNAME_HEIGHT, MAX_NICKNAME_HEIGHT)


func _on_round_state_changed(state: int, score: int, quota: int, round_time: float) -> void:
	if game_hud == null:
		return
	var intel_count := round_manager.get_intel_count() if round_manager != null else 0
	var story_cnt := round_manager.story_files_collected if round_manager != null else 0
	var tx_done := round_manager.transmission_complete if round_manager != null else false
	var ending_t := round_manager.last_ending_type if round_manager != null else ""
	var funny_titles: Array = round_manager.compute_funny_titles() if round_manager != null else []
	if state == RoundManager.RoundState.VICTORY:
		_was_in_playing_round = false
		_jumpscare_active = false
		_pending_gameover_data.clear()
		game_hud.set_jumpscare_mode(false)
		var final_titles := funny_titles
		if round_manager != null and not round_manager.cumulative_stats.is_empty():
			final_titles = round_manager.compute_funny_titles(round_manager.cumulative_stats)
		game_hud.show_end_round(
			true,
			score,
			quota,
			round_time,
			multiplayer.is_server(),
			intel_count,
			RoundManager.TOTAL_LORE_NOTES,
			final_titles,
			false,
			1,
			1,
			0,
			0,
			ending_t if not ending_t.is_empty() else ("transmission" if tx_done else "contract"),
			story_cnt,
			RoundManager.TOTAL_STORY_FILES,
			tx_done
		)
	elif state == RoundManager.RoundState.GAME_OVER:
		_was_in_playing_round = false
		if _jumpscare_active and DisplayServer.get_name() != "headless":
			_pending_gameover_data = {
				"score": score,
				"quota": quota,
				"round_time": round_time,
				"can_retry": multiplayer.is_server(),
				"intel_count": intel_count,
				"intel_total": RoundManager.TOTAL_LORE_NOTES,
				"funny_titles": funny_titles,
				"ending_type": ending_t if not ending_t.is_empty() else "lost_contact",
				"story_files_collected": story_cnt,
				"story_files_total": RoundManager.TOTAL_STORY_FILES,
				"transmission_complete": tx_done,
			}
			return
		game_hud.set_jumpscare_mode(false)
		game_hud.show_end_round(
			false,
			score,
			quota,
			round_time,
			multiplayer.is_server(),
			intel_count,
			RoundManager.TOTAL_LORE_NOTES,
			funny_titles,
			false,
			1,
			1,
			0,
			0,
			ending_t if not ending_t.is_empty() else "lost_contact",
			story_cnt,
			RoundManager.TOTAL_STORY_FILES,
			tx_done
		)
	else:
		_jumpscare_active = false
		_jumpscare_timer = 0.0
		_pending_gameover_data.clear()
		game_hud.set_jumpscare_mode(false)
		game_hud.hide_end_round()
		if state == RoundManager.RoundState.PLAYING:
			if not _was_in_playing_round:
				_was_in_playing_round = true
				_flashlight_claimed_this_shift = false
				start_elevator_descent_intro(false)
		else:
			_was_in_playing_round = false
			game_hud.hide_radio_briefing()
	_update_mouse_mode()


func _on_jumpscare_requested(victim_peer_id: int) -> void:
	if not multiplayer.has_multiplayer_peer() or victim_peer_id != multiplayer.get_unique_id():
		return
	var local_player := _get_local_player()
	var stalker := get_node_or_null("Environment/EnemyContainer/ShyStalker") as Node3D
	if local_player == null or stalker == null:
		return
	_jumpscare_active = true
	_jumpscare_timer = 0.85
	local_player.start_jumpscare(stalker, 0.85)
	if game_hud != null:
		game_hud.set_jumpscare_mode(true)
	_update_mouse_mode()


func _finish_jumpscare() -> void:
	_jumpscare_active = false
	_jumpscare_timer = 0.0
	var local_player := _get_local_player()
	if local_player != null:
		local_player.stop_jumpscare()
	if game_hud != null:
		game_hud.set_jumpscare_mode(false)
		if not _pending_gameover_data.is_empty():
			game_hud.show_end_round(
				false,
				int(_pending_gameover_data.get("score", 0)),
				int(_pending_gameover_data.get("quota", 600)),
				float(_pending_gameover_data.get("round_time", 0.0)),
				bool(_pending_gameover_data.get("can_retry", true)),
				int(_pending_gameover_data.get("intel_count", 0)),
				int(_pending_gameover_data.get("intel_total", RoundManager.TOTAL_LORE_NOTES)),
				_pending_gameover_data.get("funny_titles", []),
				false,
				1,
				1,
				0,
				0,
				str(_pending_gameover_data.get("ending_type", "lost_contact")),
				int(_pending_gameover_data.get("story_files_collected", 0)),
				int(_pending_gameover_data.get("story_files_total", RoundManager.TOTAL_STORY_FILES)),
				bool(_pending_gameover_data.get("transmission_complete", false))
			)
	_pending_gameover_data.clear()
	if AudioManager != null:
		AudioManager.play_sfx_2d(&"sfx_gameover", 0.0, 0.0)
	_update_mouse_mode()


func _on_end_play_again_pressed() -> void:
	if round_manager != null and multiplayer.has_multiplayer_peer():
		round_manager.request_retry_round.rpc_id(1)


func _get_nearest_heavy_loot_distance(from_pos: Vector3) -> float:
	if item_container == null:
		return -1.0
	var best := 12.01
	var found := false
	for child in item_container.get_children():
		if child is LootItem:
			var loot := child as LootItem
			if loot.is_heavy() and loot.carrier_peer_id == 0:
				var d := from_pos.distance_to(loot.global_position)
				if d < best:
					best = d
					found = true
	return best if found else -1.0


func _on_end_main_menu_pressed() -> void:
	_on_pause_main_menu_pressed()


func _on_damage_flash_requested() -> void:
	if game_hud != null:
		game_hud.trigger_damage_flash()


func open_lore_note(note: LoreNote) -> void:
	if game_hud == null or note == null:
		return
	var is_first_read := round_manager != null and not round_manager.is_lore_collected(note.note_id)
	game_hud.open_lore_note(note.note_title, note.note_location, note.note_body, is_first_read, note.intel_value)
	if AudioManager != null:
		AudioManager.play_ui(&"sfx_ui_click")
	_update_mouse_mode()


func close_lore_note() -> void:
	if game_hud == null:
		return
	if game_hud.is_lore_modal_open():
		game_hud.close_lore_note()
		_update_mouse_mode()


func open_dossier_modal(from_pause: bool = false) -> void:
	if game_hud == null or round_manager == null:
		return
	_dossier_from_pause = from_pause
	if from_pause and pause_menu.is_menu_visible():
		pause_menu.hide_menu()
	game_hud.open_dossier(round_manager.get_dossier_entries())
	game_hud.visible = true
	_update_mouse_mode()


func close_dossier_modal() -> void:
	if game_hud != null and game_hud.is_dossier_open():
		game_hud.close_dossier()


func _on_dossier_closed() -> void:
	if _dossier_from_pause:
		_dossier_from_pause = false
		pause_menu.show_menu()
		if pause_menu.dossier_button != null:
			pause_menu.dossier_button.call_deferred("grab_focus")
	_update_mouse_mode()


func _on_lore_state_changed(_collected_count: int, _total_count: int) -> void:
	if game_hud != null and game_hud.is_dossier_open() and round_manager != null:
		game_hud.refresh_dossier(round_manager.get_dossier_entries())


func start_elevator_descent_intro(force_run: bool = false) -> void:
	if not force_run and DisplayServer.get_name() == "headless":
		_elevator_intro_active = false
		_elevator_intro_timer = 0.0
		_lift_stage_b_active = false
		_lift_stage_b_timer = 0.0
		_lift_stage_b_radio2_sent = false
		_lift_open_triggered = true
		var fm_h := get_node_or_null("Environment/FacilityMap")
		if fm_h != null:
			if fm_h.has_method("set_elevator_door_open"):
				fm_h.call("set_elevator_door_open", true, false)
			if fm_h.has_method("set_elevator_descent_flash"):
				fm_h.call("set_elevator_descent_flash", false, 0.0)
		if game_hud != null:
			game_hud.hide_cold_open(false)
			game_hud.show_radio_briefing(5.0)
		return
	_elevator_intro_active = true
	_elevator_intro_timer = 0.0
	_lift_stage_b_active = false
	_lift_stage_b_timer = 0.0
	_lift_stage_b_radio2_sent = false
	_lift_open_triggered = false
	var fm := get_node_or_null("Environment/FacilityMap")
	if fm != null:
		if fm.has_method("set_elevator_door_open"):
			fm.call("set_elevator_door_open", false, false)
		if fm.has_method("set_elevator_descent_flash"):
			fm.call("set_elevator_descent_flash", true, 0.0)
	if AudioManager != null:
		AudioManager.play_sfx_2d(&"sfx_elevator_descent", 0.0, -2.0)
	if game_hud != null:
		game_hud.show_cold_open(COLD_OPEN_DURATION)


func enter_lift_stage_b() -> void:
	if not _elevator_intro_active:
		return
	_elevator_intro_active = false
	_elevator_intro_timer = 0.0
	_lift_stage_b_active = true
	_lift_stage_b_timer = 0.0
	_lift_stage_b_radio2_sent = false
	_lift_open_triggered = false
	if game_hud != null:
		game_hud.hide_cold_open(true)
		game_hud.show_radio_briefing(
			4.5, "PUSAT: Lift hampir tiba di B-04. Listrik sektor bawah mati sejak pukul 04:00."
		)


@rpc("authority", "call_local", "reliable")
func sync_lift_opening_doors_open() -> void:
	_open_lift_after_opening()


func _open_lift_after_opening() -> void:
	if not _elevator_intro_active and not _lift_stage_b_active and _lift_open_triggered:
		return
	_elevator_intro_active = false
	_elevator_intro_timer = 0.0
	_lift_stage_b_active = false
	_lift_stage_b_timer = 0.0
	_lift_open_triggered = true
	if game_hud != null:
		game_hud.hide_cold_open(false)
	var fm := get_node_or_null("Environment/FacilityMap")
	if fm != null:
		if fm.has_method("set_elevator_descent_flash"):
			fm.call("set_elevator_descent_flash", false, 0.0)
		if fm.has_method("set_elevator_door_open"):
			fm.call("set_elevator_door_open", true, true)
	if AudioManager != null:
		AudioManager.play_sfx_2d(&"sfx_elevator_ding", 0.0, -1.0)
	if game_hud != null:
		game_hud.show_radio_briefing(
			5.5,
			"PUSAT: Pintu terbuka. Ikuti kabel amber di lantai ke Power Breaker untuk mengaktifkan daya sektor B-04."
		)


func finish_elevator_descent_intro() -> void:
	_open_lift_after_opening()


func is_gameplay_input_blocked() -> bool:
	var ended := round_manager != null and round_manager.is_round_ended()
	var reading_lore := game_hud != null and game_hud.is_lore_modal_open()
	var reading_dossier := game_hud != null and game_hud.is_dossier_open()
	return (
		pause_menu.is_menu_visible()
		or ended
		or _jumpscare_active
		or reading_lore
		or reading_dossier
		or _elevator_intro_active
	)


func is_camera_input_blocked() -> bool:
	return is_gameplay_input_blocked() or multiplayer_chat.is_chat_visible()


func _handle_pause_action() -> void:
	if round_manager != null and round_manager.is_round_ended():
		return
	if main_menu.is_menu_visible():
		main_menu.handle_escape()
		return
	if multiplayer_chat.is_chat_visible():
		_close_chat()
		return
	if pause_menu.is_menu_visible():
		if pause_menu.handle_escape():
			return
		_hide_pause_menu()
		return
	if not multiplayer.has_multiplayer_peer():
		return
	_show_pause_menu()


func _activate_menu_camera() -> void:
	if menu_camera:
		menu_camera.current = true


func _show_pause_menu() -> void:
	pause_menu.show_menu()
	_update_mouse_mode()


func _hide_pause_menu(restore_mouse_mode: bool = true) -> void:
	if not pause_menu.is_menu_visible():
		return
	pause_menu.hide_menu()
	if restore_mouse_mode:
		_update_mouse_mode()


func _close_chat() -> void:
	multiplayer_chat.close_chat()
	chat_visible = false
	_update_mouse_mode()


func _update_mouse_mode() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _jumpscare_active:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	var ended := round_manager != null and round_manager.is_round_ended()
	var reading_lore := game_hud != null and game_hud.is_lore_modal_open()
	var reading_dossier := game_hud != null and game_hud.is_dossier_open()
	var ui_requires_cursor := (
		main_menu.is_menu_visible()
		or pause_menu.is_menu_visible()
		or ended
		or reading_lore
		or reading_dossier
		or not multiplayer.has_multiplayer_peer()
	)
	if ui_requires_cursor:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_pause_resume_pressed() -> void:
	_hide_pause_menu()


func _on_pause_main_menu_pressed() -> void:
	_hide_pause_menu(false)
	Network.leave_game()
	if not main_menu.is_menu_visible():
		_reset_session_ui()


func _on_pause_quit_pressed() -> void:
	Network.leave_game()
	get_tree().quit()


func _get_local_player() -> Character:
	var local_player_id := multiplayer.get_unique_id()
	if players_container.has_node(str(local_player_id)):
		return players_container.get_node(str(local_player_id)) as Character
	return null
