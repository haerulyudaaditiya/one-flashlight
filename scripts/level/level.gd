extends Node3D

const FLASHLIGHT_SCENE: PackedScene = preload("res://scenes/items/shared_flashlight.tscn")
const FLASHLIGHT_SPAWN_POS := Vector3(0.0, 0.8, 13.4)
const COLD_OPEN_DURATION: float = 2.5
const LIFT_STAGE_B_TIMEOUT: float = 8.0

@export var player_scene: PackedScene

var _is_in_session: bool = false
var _proximity_terror: float = 0.0
var _heartbeat_timer: float = 0.0
var _breath_timer: float = 0.0
var _jumpscare_active: bool = false
var _jumpscare_timer: float = 0.0
var _pending_gameover_data: Dictionary = {}
var _was_in_playing_round: bool = false
var _elevator_intro_active: bool = false
var _elevator_intro_timer: float = 0.0
var _lift_stage_b_active: bool = false
var _lift_stage_b_timer: float = 0.0
var _lift_stage_b_radio2_sent: bool = false
var _lift_open_triggered: bool = false
var _dossier_from_pause: bool = false
var _flashlight_claimed_this_shift: bool = false
var _hook_30s_triggered: bool = false
var _security_ambush_triggered: bool = false
var _first_encounter_triggered: bool = false
var _b05_chase_triggered: bool = false
var _escape_ending_started: bool = false
var _intro_from_xform: Transform3D = Transform3D.IDENTITY
var _intro_from_fov: float = 0.0
var _has_intro_from_cam: bool = false
var _menu_fade_tween: Tween = null
var _scripted_scare_tween: Tween = null

@onready var players_container: Node3D = $PlayersContainer
@onready var item_container: Node3D = $Environment/ItemContainer
@onready var round_manager: RoundManager = $RoundManager
@onready var game_hud: GameHUD = $GameHUD
@onready var main_menu: MainMenuUI = $MainMenuUI
@onready var pause_menu: PauseMenuUI = $PauseMenuUI
@onready var menu_camera: MenuCamera = $MenuCamera3D
@onready var psx_post_fx: PsxPostFX = $PsxPostFX
@onready var cutscene_director: CutsceneDirector = get_node_or_null("CutsceneDirector") as CutsceneDirector


func _ready() -> void:
	pause_menu.hide_menu()
	main_menu.show_menu()
	_activate_menu_camera()
	if AudioManager != null:
		AudioManager.play_bgm(&"bgm_menu", 0.8)

	main_menu.start_story_pressed.connect(start_single_player_game)
	main_menu.quit_pressed.connect(_on_quit_pressed)
	pause_menu.resume_pressed.connect(_on_pause_resume_pressed)
	pause_menu.main_menu_pressed.connect(_on_pause_main_menu_pressed)
	pause_menu.quit_pressed.connect(_on_pause_quit_pressed)

	if round_manager:
		round_manager.round_state_changed.connect(_on_round_state_changed)
		round_manager.lore_state_changed.connect(_on_lore_state_changed)
		round_manager.damage_flash_requested.connect(_on_damage_flash_requested)
		round_manager.jumpscare_requested.connect(_on_jumpscare_requested)
		round_manager.lift_betrayal_triggered.connect(_on_lift_betrayal_triggered)
	var b05_exit := get_node_or_null("Environment/FacilityMap/Markers/EscapeB05Markers/EscapeExitTrigger") as Area3D
	if b05_exit != null and not b05_exit.body_entered.is_connected(_on_escape_exit_body_entered):
		b05_exit.body_entered.connect(_on_escape_exit_body_entered)
	if game_hud:
		game_hud.play_again_pressed.connect(_on_end_play_again_pressed)
		game_hud.end_main_menu_pressed.connect(_on_end_main_menu_pressed)
		game_hud.lore_modal_closed.connect(_on_lore_modal_closed)
		game_hud.dossier_closed.connect(_on_dossier_closed)
		game_hud.keypad_closed.connect(_on_keypad_closed)
		game_hud.inventory_closed.connect(_on_inventory_closed)
		game_hud.inventory_use_medkit_pressed.connect(_on_inventory_use_medkit)

	if SettingsManager != null:
		SettingsManager.graphics_quality_changed.connect(_apply_graphics_quality)
		SettingsManager.brightness_changed.connect(_apply_brightness)
		_apply_graphics_quality(SettingsManager.graphics_quality)
		_apply_brightness(SettingsManager.brightness)
	_update_mouse_mode()


func _apply_brightness(value: float) -> void:
	var we := get_node_or_null("Environment/WorldEnvironment") as WorldEnvironment
	if we != null and we.environment != null:
		if SettingsManager != null:
			we.environment.tonemap_exposure = SettingsManager.get_brightness_exposure()
		else:
			we.environment.tonemap_exposure = lerpf(0.95, 1.75, clampf(value, 0.0, 1.0))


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
	if get_tree().paused:
		return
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
			intro_p.add_camera_trauma(0.08 * delta * 6.0)
		if not _is_cutscene_playing() and _elevator_intro_timer >= COLD_OPEN_DURATION:
			enter_lift_stage_b()
	elif _lift_stage_b_active:
		_lift_stage_b_timer += delta
		var fm_b := get_node_or_null("Environment/FacilityMap")
		if fm_b != null and fm_b.has_method("set_elevator_descent_flash"):
			fm_b.call("set_elevator_descent_flash", true, _lift_stage_b_timer)
		if _lift_stage_b_timer >= 4.6 and not _lift_stage_b_radio2_sent:
			_lift_stage_b_radio2_sent = true
			if game_hud != null:
				game_hud.show_radio_briefing(3.6, "Ambil senter UV di depanmu.")
		var fl_b := item_container.get_node_or_null("SharedFlashlight") as SharedFlashlight
		var claimed := fl_b != null and fl_b.is_held
		if not _lift_open_triggered and (claimed or _lift_stage_b_timer >= LIFT_STAGE_B_TIMEOUT):
			_lift_open_triggered = true
			_open_lift_after_opening()

	var in_game := (
		_is_in_session
		and not main_menu.is_menu_visible()
		and not pause_menu.is_menu_visible()
		and not _is_cutscene_playing()
	)

	var local_player := _get_local_player() if in_game else null
	if (
		in_game
		and DisplayServer.get_name() != "headless"
		and round_manager != null
		and round_manager.round_state == RoundManager.RoundState.PLAYING
		and local_player != null
	):
		_check_scripted_scares(local_player)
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
			if dist < 16.0:
				target_terror = clampf((16.0 - dist) / 13.5, 0.0, 1.0)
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
			and local_player.is_critically_injured()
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
			AudioManager.play_sfx_2d(&"sfx_heartbeat", 0.03, lerpf(-18.0, -1.5, hb_intensity), 1.0)
			_heartbeat_timer = lerpf(1.05, 0.34, hb_intensity)
	else:
		_heartbeat_timer = 0.0

	if (
		in_game
		and local_player != null
		and local_player.is_critically_injured()
		and round_manager != null
		and round_manager.round_state == RoundManager.RoundState.PLAYING
		and not _jumpscare_active
		and DisplayServer.get_name() != "headless"
		and AudioManager != null
	):
		_breath_timer -= delta
		if _breath_timer <= 0.0:
			AudioManager.play_sfx_2d(&"sfx_player_breath", 0.05, -8.0, 1.0)
			_breath_timer = randf_range(1.35, 1.85)
	else:
		_breath_timer = 0.0

	if game_hud:
		game_hud.visible = in_game
		if in_game:
			var flashlight := item_container.get_node_or_null("SharedFlashlight") as SharedFlashlight
			var prompt := local_player.get_interact_prompt() if local_player else ""
			var has_fl := flashlight != null and flashlight.is_held
			var fl_on := flashlight.is_on if flashlight else false
			var fl_bat := flashlight.battery if flashlight else 0.0
			var fl_charge := flashlight.is_charging if flashlight else false
			var carry_name := local_player.carried_loot_name if local_player else ""
			var carry_val := local_player.carried_loot_value if local_player else 0
			var carry_heavy := local_player.carrying_heavy_loot if local_player else false
			var fl_needs_slap := flashlight != null and flashlight.needs_slap_warning()
			var fl_overheated := flashlight != null and flashlight.is_overheated
			var stalker_hud := get_node_or_null("Environment/EnemyContainer/ShyStalker") as ShyStalker
			var stalker_adapted := stalker_hud != null and not stalker_hud.is_dormant and stalker_hud.is_light_adapted
			if _lift_stage_b_active and not has_fl and prompt.is_empty():
				prompt = "[E] AMBIL SENTER UV"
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
				fl_overheated,
				round_manager.current_act if round_manager else 1,
				round_manager.get_evidence_count() if round_manager else 0,
				RoundManager.TOTAL_STORY_FILES,
				round_manager.evacuation_active if round_manager else false,
				round_manager.evacuation_timer if round_manager else RoundManager.EVACUATION_DURATION,
				round_manager.transmission_active if round_manager else false,
				round_manager.transmission_progress if round_manager else 0.0,
				round_manager.transmission_complete if round_manager else false,
				stalker_adapted
			)
			if (
				flashlight != null
				and (flashlight.is_held or flashlight.global_position.distance_to(FLASHLIGHT_SPAWN_POS) > 1.5)
			):
				_flashlight_claimed_this_shift = true
			var breaker_node := (
				get_node_or_null("Environment/FacilityMap/Markers/Interactables/PowerBreaker") as PowerBreaker
			)
			var breaker_active := breaker_node != null and breaker_node.is_activated
			var cur_act := round_manager.current_act if round_manager else 1
			var sec_unlocked := round_manager != null and round_manager.security_keypad_unlocked
			var has_keycard := round_manager != null and round_manager.has_quarantine_keycard
			var has_override := round_manager != null and round_manager.lift_override_collected
			var evac_on := round_manager.evacuation_active if round_manager else false
			var tx_on := round_manager.transmission_active if round_manager else false
			var tx_done := round_manager.transmission_complete if round_manager else false
			var escape_b05 := round_manager != null and round_manager.escape_b05_active
			var log_03_read := round_manager != null and round_manager.is_lore_collected("log_03")
			var ev_cnt := round_manager.get_evidence_count() if round_manager != null else 0
			if escape_b05:
				game_hud.update_objective("Berbalik! Lari lewat pintu darurat B-05!", true)
			elif _lift_stage_b_active or not _flashlight_claimed_this_shift:
				game_hud.update_objective("Ambil senter UV", false)
			elif evac_on:
				if tx_done:
					game_hud.update_objective("Bukti terkirim! Kembali ke Lift", true)
				elif tx_on:
					game_hud.update_objective("Bertahan! Mengunggah bukti...", false)
				elif ev_cnt >= 1:
					game_hud.update_objective("Ke Lift, atau unggah bukti di Pos Keamanan", true)
				else:
					game_hud.update_objective("Kembali ke Lift Aman!", true)
			elif not breaker_active:
				game_hud.update_objective("Pulihkan daya di Ruang Generator (Barat)", false)
			elif not sec_unlocked:
				if log_03_read:
					game_hud.update_objective("Masukkan kode 0214 di Pos Keamanan", false)
				else:
					game_hud.update_objective("Cari kode Pos Keamanan di Arsip / Gudang (Timur)", false)
			elif not has_keycard:
				game_hud.update_objective("Ambil Kartu Karantina di Dekontaminasi (Barat Laut)", false)
			elif not has_override:
				game_hud.update_objective("Ambil Kunci Override di Zona Karantina (Utara)", false)
			if local_player != null:
				var nav_cam := local_player.get_camera()
				var nav_fwd := (
					-nav_cam.global_transform.basis.z if nav_cam != null else -local_player.global_transform.basis.z
				)
				var collected_ids: Array[String] = (
					round_manager.collected_story_file_ids if round_manager != null else []
				)
				var doors_root := get_node_or_null("Environment/FacilityMap/Markers/Interactables/Doors")
				var doors_state: Dictionary = {}
				var shortcut_unlocked := false
				if doors_root != null:
					for ch in doors_root.get_children():
						if ch is FacilityDoor:
							var fd := ch as FacilityDoor
							var tag := ""
							if fd.requires_keypad:
								tag = "K"
							elif fd.requires_security_unlock:
								tag = "L" if not breaker_active else "K"
							elif fd.requires_keycard:
								tag = "A"
							elif fd.is_one_way_shortcut:
								tag = "G"
								shortcut_unlocked = not fd.is_locked
							doors_state[fd.door_id] = {"locked": fd.is_locked, "tag": tag}
				game_hud.update_navigation(
					local_player.global_position,
					nav_fwd,
					breaker_active,
					cur_act,
					collected_ids,
					evac_on,
					tx_on,
					tx_done,
					shortcut_unlocked,
					has_keycard,
					escape_b05,
					doors_state,
					log_03_read,
					sec_unlocked,
					has_override,
					ev_cnt
				)
			var is_downed_now := (
				local_player != null
				and local_player.is_downed
				and round_manager != null
				and not round_manager.is_round_ended()
			)
			game_hud.set_downed_bodycam(is_downed_now)
			if local_player != null:
				game_hud.update_health_vignette(local_player.health, Character.MAX_HEALTH)
				game_hud.update_medkit_and_heal_ui(
					local_player.count_inventory_item("medkit"),
					local_player.is_healing,
					local_player.get_heal_progress()
				)
			else:
				game_hud.update_health_vignette(Character.MAX_HEALTH, Character.MAX_HEALTH)
				game_hud.update_medkit_and_heal_ui(0, false, 0.0)


func start_single_player_game() -> void:
	_is_in_session = true
	if menu_camera != null:
		_intro_from_xform = menu_camera.global_transform
		_intro_from_fov = menu_camera.fov
		_has_intro_from_cam = true
	else:
		_has_intro_from_cam = false
	_ensure_player_spawned()
	if DisplayServer.get_name() != "headless" and menu_camera != null:
		menu_camera.current = true
	_ensure_flashlight_spawned()
	if _menu_fade_tween != null and _menu_fade_tween.is_valid():
		_menu_fade_tween.kill()
		_menu_fade_tween = null
	if DisplayServer.get_name() == "headless":
		main_menu.hide_menu()
	else:
		main_menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_menu_fade_tween = create_tween()
		_menu_fade_tween.tween_property(main_menu, "modulate:a", 0.0, 0.35).set_ease(Tween.EASE_OUT)
		_menu_fade_tween.tween_callback(
			func() -> void:
				main_menu.hide_menu()
				main_menu.modulate.a = 1.0
				main_menu.mouse_filter = Control.MOUSE_FILTER_STOP
		)
	round_manager.start_new_round()
	if game_hud != null:
		game_hud.reset_map_visited()
	if AudioManager != null:
		AudioManager.play_bgm(&"bgm_facility", 0.8)
	_update_mouse_mode()


func _ensure_player_spawned() -> Character:
	var existing := _get_local_player()
	if existing != null:
		if menu_camera != null:
			menu_camera.current = false
		return existing
	var player := player_scene.instantiate() as Character
	var spawn_pos := get_spawn_point()
	player.name = "Player"
	player.position = spawn_pos
	player.set_spawn_point(spawn_pos)
	players_container.add_child(player)
	if menu_camera != null:
		menu_camera.current = false
	return player


func get_spawn_point() -> Vector3:
	var spawn_root := get_node_or_null("Environment/FacilityMap/Markers/PlayerSpawnPoints")
	if spawn_root:
		for child in spawn_root.get_children():
			if child is Marker3D:
				var m := child as Marker3D
				return m.global_position if m.is_inside_tree() else m.position
	return Vector3(0.0, 0.1, 15.0)


func _ensure_flashlight_spawned() -> void:
	if item_container.has_node("SharedFlashlight"):
		return
	var flashlight := FLASHLIGHT_SCENE.instantiate() as SharedFlashlight
	flashlight.name = "SharedFlashlight"
	flashlight.position = FLASHLIGHT_SPAWN_POS
	item_container.add_child(flashlight)


func _reset_session_ui() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	_is_in_session = false
	if _menu_fade_tween != null and _menu_fade_tween.is_valid():
		_menu_fade_tween.kill()
		_menu_fade_tween = null
	main_menu.modulate.a = 1.0
	main_menu.mouse_filter = Control.MOUSE_FILTER_STOP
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
	if cutscene_director != null:
		cutscene_director.abort_cutscene()
	_abort_scripted_scares()
	_hook_30s_triggered = false
	_security_ambush_triggered = false
	_first_encounter_triggered = false
	_b05_chase_triggered = false
	_escape_ending_started = false
	_has_intro_from_cam = false
	_breath_timer = 0.0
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
	_hide_pause_menu(false)
	if game_hud:
		game_hud.set_jumpscare_mode(false)
		game_hud.set_proximity_terror(0.0)
		game_hud.hide_radio_briefing()
		game_hud.close_lore_note()
		game_hud.close_dossier()
		game_hud.close_keypad()
		game_hud.close_inventory()
		game_hud.set_facility_map_open(false)
		game_hud.reset_map_visited()
		game_hud.update_health_vignette(Character.MAX_HEALTH, Character.MAX_HEALTH)
		game_hud.update_medkit_and_heal_ui(0, false, 0.0)
		game_hud.hide_end_round()
	main_menu.show_menu()
	_activate_menu_camera()
	if AudioManager != null:
		AudioManager.play_bgm(&"bgm_menu", 0.8)
	_update_mouse_mode()


func _on_quit_pressed() -> void:
	get_tree().quit()


func _input(event: InputEvent) -> void:
	if _is_cutscene_playing():
		var is_skip_key := (
			event is InputEventKey
			and (event as InputEventKey).pressed
			and not (event as InputEventKey).echo
			and (
				(event as InputEventKey).keycode == KEY_SPACE or (event as InputEventKey).physical_keycode == KEY_SPACE
			)
		)
		if is_skip_key or event.is_action_pressed("pause"):
			cutscene_director.skip_cutscene()
			get_viewport().set_input_as_handled()
		return

	if _elevator_intro_active and event is InputEventKey:
		var kev := event as InputEventKey
		if kev.pressed and not kev.echo and (kev.keycode == KEY_SPACE or kev.physical_keycode == KEY_SPACE):
			enter_lift_stage_b()
			get_viewport().set_input_as_handled()
		return

	if game_hud != null and game_hud.is_inventory_open():
		var is_tab_close := (
			event is InputEventKey
			and (event as InputEventKey).pressed
			and not (event as InputEventKey).echo
			and (event as InputEventKey).keycode == KEY_TAB
		)
		if event.is_action_pressed("pause") or is_tab_close:
			close_inventory_modal()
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

	if game_hud != null and game_hud.is_keypad_open():
		if event.is_action_pressed("pause"):
			close_keypad_modal()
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
		if _is_in_session and not main_menu.is_menu_visible():
			open_inventory_modal()
			get_viewport().set_input_as_handled()
			return

	if event.is_action_pressed("toggle_map"):
		if _is_in_session and not main_menu.is_menu_visible():
			if game_hud != null:
				if round_manager != null:
					game_hud.update_map_notes(round_manager.get_dossier_entries())
				game_hud.toggle_facility_map()
			get_viewport().set_input_as_handled()


func _on_round_state_changed(state: int, score: int, quota: int, round_time: float) -> void:
	if game_hud == null:
		return
	var intel_count := round_manager.get_intel_count() if round_manager != null else 0
	var story_cnt := round_manager.story_files_collected if round_manager != null else 0
	var tx_done := round_manager.transmission_complete if round_manager != null else false
	var ending_t := round_manager.last_ending_type if round_manager != null else ""
	var eval_titles: Array = []
	if state == RoundManager.RoundState.VICTORY:
		_dossier_from_pause = false
		get_tree().paused = false
		_was_in_playing_round = false
		_jumpscare_active = false
		_pending_gameover_data.clear()
		game_hud.set_jumpscare_mode(false)
		game_hud.show_end_round(
			true,
			score,
			quota,
			round_time,
			true,
			intel_count,
			RoundManager.TOTAL_LORE_NOTES,
			eval_titles,
			ending_t if not ending_t.is_empty() else ("transmission" if tx_done else "contract"),
			story_cnt,
			RoundManager.TOTAL_STORY_FILES,
			tx_done
		)
	elif state == RoundManager.RoundState.GAME_OVER:
		_dossier_from_pause = false
		get_tree().paused = false
		_was_in_playing_round = false
		if _jumpscare_active and DisplayServer.get_name() != "headless":
			_pending_gameover_data = {
				"score": score,
				"quota": quota,
				"round_time": round_time,
				"intel_count": intel_count,
				"intel_total": RoundManager.TOTAL_LORE_NOTES,
				"funny_titles": eval_titles,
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
			true,
			intel_count,
			RoundManager.TOTAL_LORE_NOTES,
			eval_titles,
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
				_abort_scripted_scares()
				_hook_30s_triggered = false
				_security_ambush_triggered = false
				_first_encounter_triggered = false
				_b05_chase_triggered = false
				_escape_ending_started = false
				if round_manager != null:
					game_hud.update_map_notes(round_manager.get_dossier_entries())
				start_elevator_descent_intro(false)
		else:
			_was_in_playing_round = false
			game_hud.hide_radio_briefing()
	_update_mouse_mode()


func _on_jumpscare_requested() -> void:
	var local_player := _get_local_player()
	var stalker := get_node_or_null("Environment/EnemyContainer/ShyStalker") as Node3D
	if local_player == null or stalker == null:
		return
	_jumpscare_active = true
	_jumpscare_timer = 1.8
	local_player.start_jumpscare(stalker, 1.8)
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
				true,
				int(_pending_gameover_data.get("intel_count", 0)),
				int(_pending_gameover_data.get("intel_total", RoundManager.TOTAL_LORE_NOTES)),
				_pending_gameover_data.get("funny_titles", []),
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
	get_tree().paused = false
	_dossier_from_pause = false
	if game_hud != null:
		game_hud.close_lore_note()
		game_hud.close_dossier()
		game_hud.close_keypad()
		game_hud.close_inventory()
		game_hud.set_facility_map_open(false)
	if round_manager != null and _is_in_session:
		round_manager.start_new_round()


func _on_end_main_menu_pressed() -> void:
	_on_pause_main_menu_pressed()


func _on_damage_flash_requested() -> void:
	if game_hud != null:
		game_hud.trigger_damage_flash()
	if DisplayServer.get_name() != "headless":
		Engine.time_scale = 0.12
		get_tree().create_timer(0.05, true, false, true).timeout.connect(func() -> void: Engine.time_scale = 1.0)


func open_lore_note(note: LoreNote) -> void:
	if game_hud == null or note == null:
		return
	var is_first_read := round_manager != null and not round_manager.is_lore_collected(note.note_id)
	Engine.time_scale = 1.0
	get_tree().paused = true
	game_hud.open_lore_note(note.note_title, note.note_location, note.note_body, is_first_read, note.intel_value)
	if AudioManager != null:
		AudioManager.play_ui(&"sfx_ui_click")
	_update_mouse_mode()


func close_lore_note() -> void:
	if game_hud == null:
		return
	if game_hud.is_lore_modal_open():
		game_hud.close_lore_note()


func _on_lore_modal_closed() -> void:
	_restore_pause_if_no_modal()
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


func open_keypad_modal(door: Node) -> void:
	if game_hud == null or door == null:
		return
	Engine.time_scale = 1.0
	get_tree().paused = true
	game_hud.open_keypad(door)
	game_hud.visible = true
	_update_mouse_mode()


func close_keypad_modal() -> void:
	if game_hud != null and game_hud.is_keypad_open():
		game_hud.close_keypad()


func _on_keypad_closed() -> void:
	_restore_pause_if_no_modal()
	_update_mouse_mode()


func _restore_pause_if_no_modal() -> void:
	var any_open := (
		pause_menu.is_menu_visible()
		or (
			game_hud != null
			and (
				game_hud.is_inventory_open()
				or game_hud.is_lore_modal_open()
				or game_hud.is_keypad_open()
				or game_hud.is_dossier_open()
			)
		)
	)
	if not any_open:
		get_tree().paused = false


func open_inventory_modal() -> void:
	var lp := _get_local_player()
	if game_hud == null or lp == null:
		return
	Engine.time_scale = 1.0
	get_tree().paused = true
	game_hud.open_inventory(lp.get_inventory_items(), lp.health, Character.MAX_HEALTH, lp.is_healing)
	game_hud.visible = true
	_update_mouse_mode()


func close_inventory_modal() -> void:
	if game_hud != null and game_hud.is_inventory_open():
		game_hud.close_inventory()


func _on_inventory_closed() -> void:
	if not pause_menu.is_menu_visible():
		get_tree().paused = false
	_update_mouse_mode()


func _on_inventory_use_medkit() -> void:
	close_inventory_modal()
	var lp := _get_local_player()
	if lp != null:
		lp.start_healing()


func _on_dossier_closed() -> void:
	if _dossier_from_pause:
		_dossier_from_pause = false
		if game_hud != null:
			game_hud.visible = false
		pause_menu.show_menu()
	_update_mouse_mode()


func _on_lore_state_changed(_collected_count: int, _total_count: int) -> void:
	if game_hud != null and round_manager != null:
		var entries := round_manager.get_dossier_entries()
		game_hud.update_map_notes(entries)
		if game_hud.is_dossier_open():
			game_hud.refresh_dossier(entries)


func _is_cutscene_playing() -> bool:
	return cutscene_director != null and cutscene_director.is_playing()


func _abort_scripted_scares() -> void:
	if _scripted_scare_tween != null and _scripted_scare_tween.is_valid():
		_scripted_scare_tween.kill()
	_scripted_scare_tween = null
	var stalker := get_node_or_null("Environment/EnemyContainer/ShyStalker") as ShyStalker
	if stalker != null and stalker.is_scripted_event:
		stalker.set_scripted_event(false)


func _check_scripted_scares(local_player: Character) -> void:
	var stalker := get_node_or_null("Environment/EnemyContainer/ShyStalker") as ShyStalker
	if stalker == null or stalker.is_scripted_event:
		return
	var ppos := local_player.global_position
	if not _hook_30s_triggered and not round_manager.power_restored and ppos.z < 10.2:
		_hook_30s_triggered = true
		if stalker.is_dormant:
			stalker.set_scripted_event(true, &"walk")
			stalker.global_position = Vector3(-1.6, 0.1, -9.2)
			stalker.rotation.y = atan2(-3.2, 2.6)
			if AudioManager != null:
				AudioManager.play_sfx_3d(&"sfx_footstep_heavy", Vector3(-0.5, 1.0, -10.0), 26.0, 0.05, 2.0, 0.72)
				AudioManager.play_sfx_3d(&"sfx_pipe_knock", Vector3(-0.5, 1.8, -10.0), 26.0, 0.06, 0.5)
			if _scripted_scare_tween != null and _scripted_scare_tween.is_valid():
				_scripted_scare_tween.kill()
			_scripted_scare_tween = create_tween()
			_scripted_scare_tween.tween_property(stalker, "global_position", Vector3(1.6, 0.1, -11.8), 0.85)
			_scripted_scare_tween.tween_property(stalker, "global_position", Vector3(3.5, 0.1, -12.8), 0.55)
			_scripted_scare_tween.tween_callback(
				func() -> void:
					var door := (
						get_node_or_null("Environment/FacilityMap/Markers/Interactables/Doors/Door_Arsip_Hub")
						as FacilityDoor
					)
					if door != null and door.is_open:
						door.force_phantom_slam()
					elif AudioManager != null:
						AudioManager.play_sfx_3d(&"sfx_door_slam", Vector3(10.0, 1.5, 6.0), 26.0, 0.05, 1.0)
					if is_instance_valid(local_player):
						local_player.add_camera_trauma(0.16)
					if is_instance_valid(stalker):
						stalker.global_position = Vector3(0.0, 0.1, -28.0)
						stalker.set_scripted_event(false)
						if round_manager != null and not round_manager.power_restored:
							stalker.is_dormant = true
			)
		return

	if (
		not _security_ambush_triggered
		and round_manager.security_keypad_unlocked
		and ppos.x >= -9.0
		and ppos.x <= -3.0
		and ppos.z >= -5.0
		and ppos.z <= 1.0
		and stalker.current_state != ShyStalker.AIState.CHASE
		and stalker.current_state != ShyStalker.AIState.STUNNED_SHY
	):
		_security_ambush_triggered = true
		if cutscene_director != null:
			cutscene_director.play_security_ambush_cutscene(
				stalker,
				local_player,
				func() -> void:
					var lp := _get_local_player()
					if lp != null and lp.get_camera() != null:
						lp.get_camera().current = true
					if is_instance_valid(stalker):
						stalker.is_dormant = false
						stalker.set_scripted_event(false)
						stalker.change_state(ShyStalker.AIState.CHASE)
					_update_mouse_mode()
			)
		return

	if round_manager.escape_b05_active and not _b05_chase_triggered and ppos.z > 18.0:
		_b05_chase_triggered = true
		var fm_c := get_node_or_null("Environment/FacilityMap")
		if fm_c != null and fm_c.has_method("set_elevator_door_open"):
			fm_c.call("set_elevator_door_open", true, true)
		if AudioManager != null:
			AudioManager.play_sfx_3d(&"sfx_door_bang", Vector3(0.0, 1.5, 12.0), 28.0, 0.05, 2.0)
			AudioManager.play_sfx_3d(&"sfx_door_slam", Vector3(0.0, 1.5, 12.0), 28.0, 0.05, 1.5)
		stalker.is_dormant = false
		stalker.set_scripted_event(false)
		stalker.global_position = Vector3(0.0, 0.1, 10.5)
		stalker.speed_multiplier = RoundManager.EVAC_STALKER_SPEED_MULT
		stalker.change_state(ShyStalker.AIState.CHASE)
		return

	if (
		not _first_encounter_triggered
		and not _is_cutscene_playing()
		and not _jumpscare_active
		and not local_player.is_downed
		and not local_player.is_hiding
		and not round_manager.is_position_in_safe_zone(ppos)
		and not stalker.is_dormant
		and not stalker.is_scripted_event
		and stalker.current_state != ShyStalker.AIState.STUNNED_SHY
		and stalker.current_state != ShyStalker.AIState.RETREAT
	):
		var cam := local_player.get_camera()
		var head_pos := stalker.get_head_global_position()
		var dist := ppos.distance_to(stalker.global_position)
		if cam != null and dist < 14.0:
			var cam_fwd := -cam.global_transform.basis.z.normalized()
			var dir_to_head := (head_pos - cam.global_position).normalized()
			if cam_fwd.dot(dir_to_head) > 0.55:
				var space := get_world_3d().direct_space_state
				var ray_q := PhysicsRayQueryParameters3D.create(cam.global_position, head_pos)
				ray_q.collision_mask = 2
				ray_q.collide_with_areas = false
				ray_q.exclude = [local_player.get_rid(), stalker.get_rid()]
				if space != null and space.intersect_ray(ray_q).is_empty():
					_first_encounter_triggered = true
					if cutscene_director != null:
						cutscene_director.play_first_encounter_cutscene(
							stalker,
							local_player,
							func() -> void:
								var lp := _get_local_player()
								if lp != null and lp.get_camera() != null:
									lp.get_camera().current = true
								if is_instance_valid(stalker):
									stalker.set_scripted_event(false)
									stalker.change_state(ShyStalker.AIState.CHASE)
								_update_mouse_mode()
						)


func play_breaker_cutscene(wake_origin: Vector3, dispatch_msg: String) -> void:
	var stalker := get_node_or_null("Environment/EnemyContainer/ShyStalker") as ShyStalker
	var fm := get_node_or_null("Environment/FacilityMap")
	var finish_cb := func() -> void:
		var lp := _get_local_player()
		if lp != null and lp.get_camera() != null:
			lp.get_camera().current = true
		if is_instance_valid(stalker):
			stalker.set_scripted_event(false)
			if stalker.is_dormant:
				stalker.wake_from_breaker(wake_origin)
		if game_hud != null:
			game_hud.show_radio_briefing(4.2, dispatch_msg)
		_update_mouse_mode()
	if cutscene_director != null:
		cutscene_director.play_breaker_cutscene(stalker, fm, finish_cb)
	else:
		finish_cb.call()


func _on_lift_betrayal_triggered() -> void:
	var fm := get_node_or_null("Environment/FacilityMap")
	var finish_cb := func() -> void:
		var lp := _get_local_player()
		if lp != null:
			lp.face_direction_yaw(PI)
			if lp.get_camera() != null:
				lp.get_camera().current = true
		if game_hud != null:
			game_hud.show_radio_briefing(4.0, "Lari lewat Terowongan B-05!")
		_update_mouse_mode()
	if cutscene_director != null:
		cutscene_director.play_lift_betrayal_cutscene(fm, finish_cb)
	else:
		finish_cb.call()


func _on_escape_exit_body_entered(body: Node3D) -> void:
	if not (body is Character) or round_manager == null:
		return
	if not round_manager.escape_b05_active or _escape_ending_started:
		return
	_escape_ending_started = true
	var stalker := get_node_or_null("Environment/EnemyContainer/ShyStalker") as ShyStalker
	if stalker != null:
		stalker.set_scripted_event(true, &"idle")
	var fm := get_node_or_null("Environment/FacilityMap")
	var tx_done := round_manager.transmission_complete
	var finish_cb := func() -> void:
		if round_manager != null:
			round_manager.complete_escape_b05()
	if cutscene_director != null:
		cutscene_director.play_escape_ending_cutscene(tx_done, fm, finish_cb)
	else:
		finish_cb.call()


func start_elevator_descent_intro(force_run: bool = false) -> void:
	var fm := get_node_or_null("Environment/FacilityMap")
	var stalker := get_node_or_null("Environment/EnemyContainer/ShyStalker") as Node3D
	if not force_run and DisplayServer.get_name() == "headless":
		if cutscene_director != null:
			cutscene_director.play_intro_cutscene(stalker, fm, _on_intro_cutscene_finished_headless)
		else:
			_on_intro_cutscene_finished_headless()
		return
	_elevator_intro_active = true
	_elevator_intro_timer = 0.0
	_lift_stage_b_active = false
	_lift_stage_b_timer = 0.0
	_lift_stage_b_radio2_sent = false
	_lift_open_triggered = false
	if game_hud != null:
		game_hud.hide_cold_open(false)
	if cutscene_director != null:
		var use_fov := _intro_from_fov if _has_intro_from_cam else 0.0
		_has_intro_from_cam = false
		cutscene_director.play_intro_cutscene(stalker, fm, _on_intro_cutscene_finished, _intro_from_xform, use_fov)
	else:
		_on_intro_cutscene_finished()


func _on_intro_cutscene_finished_headless() -> void:
	_elevator_intro_active = false
	_elevator_intro_timer = 0.0
	_lift_stage_b_active = false
	_lift_stage_b_timer = 0.0
	_lift_stage_b_radio2_sent = false
	_lift_open_triggered = true
	var local_player := _get_local_player()
	if local_player != null and local_player.get_camera() != null:
		local_player.get_camera().current = true
	var fm_h := get_node_or_null("Environment/FacilityMap")
	if fm_h != null:
		if fm_h.has_method("set_elevator_door_open"):
			fm_h.call("set_elevator_door_open", true, false)
		if fm_h.has_method("set_elevator_descent_flash"):
			fm_h.call("set_elevator_descent_flash", false, 0.0)
	if game_hud != null:
		game_hud.hide_cold_open(false)
		game_hud.show_radio_briefing(3.6)


func _on_intro_cutscene_finished() -> void:
	_elevator_intro_active = false
	_elevator_intro_timer = 0.0
	_lift_stage_b_active = true
	_lift_stage_b_timer = 0.0
	_lift_stage_b_radio2_sent = false
	_lift_open_triggered = false
	var local_player := _get_local_player()
	if local_player != null and local_player.get_camera() != null:
		local_player.get_camera().current = true
	if game_hud != null:
		game_hud.hide_cold_open(false)
		game_hud.show_radio_briefing(3.6, "Ambil senter UV di depanmu.")
	_update_mouse_mode()


func enter_lift_stage_b() -> void:
	if not _elevator_intro_active:
		return
	_on_intro_cutscene_finished()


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
		game_hud.show_radio_briefing(3.8, "Pintu terbuka. Pulihkan daya di Generator.")
		game_hud.show_map_hint_briefly(4.0)


func finish_elevator_descent_intro() -> void:
	_open_lift_after_opening()


func is_gameplay_input_blocked() -> bool:
	var ended := round_manager != null and round_manager.is_round_ended()
	var reading_lore := game_hud != null and game_hud.is_lore_modal_open()
	var reading_dossier := game_hud != null and game_hud.is_dossier_open()
	var reading_inv := game_hud != null and game_hud.is_inventory_open()
	var using_keypad := game_hud != null and game_hud.is_keypad_open()
	return (
		pause_menu.is_menu_visible()
		or ended
		or _jumpscare_active
		or reading_lore
		or reading_dossier
		or reading_inv
		or using_keypad
		or _elevator_intro_active
		or _is_cutscene_playing()
	)


func is_camera_input_blocked() -> bool:
	return is_gameplay_input_blocked()


func _handle_pause_action() -> void:
	if round_manager != null and round_manager.is_round_ended():
		return
	if main_menu.is_menu_visible():
		main_menu.handle_escape()
		return
	if pause_menu.is_menu_visible():
		if pause_menu.handle_escape():
			return
		_hide_pause_menu()
		return
	if not _is_in_session:
		return
	_show_pause_menu()


func _activate_menu_camera() -> void:
	if menu_camera:
		menu_camera.current = true


func _show_pause_menu() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = true
	if game_hud != null:
		game_hud.visible = false
	pause_menu.show_menu()
	_update_mouse_mode()


func _hide_pause_menu(restore_mouse_mode: bool = true) -> void:
	if pause_menu.is_menu_visible():
		pause_menu.hide_menu()
	get_tree().paused = false
	if _is_in_session and not main_menu.is_menu_visible() and game_hud != null:
		game_hud.visible = true
	if restore_mouse_mode:
		_update_mouse_mode()


func _update_mouse_mode() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _jumpscare_active or _is_cutscene_playing():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	var ended := round_manager != null and round_manager.is_round_ended()
	var reading_lore := game_hud != null and game_hud.is_lore_modal_open()
	var reading_dossier := game_hud != null and game_hud.is_dossier_open()
	var reading_inv := game_hud != null and game_hud.is_inventory_open()
	var using_keypad := game_hud != null and game_hud.is_keypad_open()
	var ui_requires_cursor := (
		main_menu.is_menu_visible()
		or pause_menu.is_menu_visible()
		or ended
		or reading_lore
		or reading_dossier
		or reading_inv
		or using_keypad
		or not _is_in_session
	)
	if ui_requires_cursor:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_pause_resume_pressed() -> void:
	_hide_pause_menu()


func _on_pause_main_menu_pressed() -> void:
	_hide_pause_menu(false)
	_reset_session_ui()


func _on_pause_quit_pressed() -> void:
	get_tree().quit()


func _get_local_player() -> Character:
	if players_container.get_child_count() == 0:
		return null
	return players_container.get_child(0) as Character
