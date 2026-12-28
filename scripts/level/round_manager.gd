class_name RoundManager
extends Node

enum RoundState { LOBBY, PLAYING, VICTORY, GAME_OVER }

signal noise_emitted(origin: Vector3, radius: float, priority: int)
signal round_state_changed(state: int, score: int, quota: int, round_time: float)
signal lore_state_changed(collected_count: int, total_count: int)
signal story_state_changed(
	act: int,
	files_collected: int,
	evac_active: bool,
	evac_timer: float,
	tx_active: bool,
	tx_progress: float,
	tx_complete: bool
)
signal damage_flash_requested
signal jumpscare_requested
signal lift_betrayal_triggered

const LOOT_SCENE: PackedScene = preload("res://scenes/items/loot_item.tscn")
const ENEMY_SCENE_PATH: String = "res://scenes/enemies/shy_stalker.tscn"
const FLASHLIGHT_SPAWN_POS: Vector3 = Vector3(0.0, 0.8, 13.4)
const ELEVATOR_ORIGIN: Vector3 = Vector3(0.0, 0.0, 14.8)
const INTERACT_MAX_DISTANCE: float = 3.5
const INTEL_BONUS_VALUE: int = 50
const TOTAL_LORE_NOTES: int = 5
const TOTAL_STORY_FILES: int = 3
const STORY_FILE_SCORE_VALUE: int = 250
const KEYCARD_SCORE_VALUE: int = 150
const LIFT_OVERRIDE_SCORE_VALUE: int = 250
const TRANSMISSION_DURATION: float = 8.0
const TRANSMISSION_BONUS_SCORE: int = 500
const EVACUATION_DURATION: float = 75.0
const EVAC_STALKER_SPEED_MULT: float = 1.10
const ENEMY_HIT_DAMAGE: int = 35
const BASE_QUOTA_SCORE: int = 600
const STORY_FILE_RADIO_MESSAGES: Array[String] = [
	"Berkas 1/3: Subjek 09 adalah Hendra, eks teknisi B-04.",
	"Berkas 2/3: PT. Karsa memutus daya lift pukul 04:00.",
	"Berkas 3/3: Bukti lengkap. Unggah di Pos Keamanan.",
]
const TRANSMISSION_COMPLETE_RADIO: String = "Transmisi 100% terkirim. Segera kembali ke Lift!"

var round_state: int = RoundState.LOBBY
var current_score: int = 0
var quota_score: int = BASE_QUOTA_SCORE
var round_time: float = 0.0
var player_stats: Dictionary = {}
var collected_lore_ids: Array[String] = []
var current_act: int = 1
var power_restored: bool = false
var security_keypad_unlocked: bool = false
var has_quarantine_keycard: bool = false
var lift_override_collected: bool = false
var collected_story_file_ids: Array[String] = []
var story_files_collected: int = 0
var evacuation_active: bool = false
var evacuation_timer: float = EVACUATION_DURATION
var transmission_active: bool = false
var transmission_progress: float = 0.0
var transmission_complete: bool = false
var escape_b05_active: bool = false
var last_ending_type: String = ""


func _physics_process(delta: float) -> void:
	if round_state != RoundState.PLAYING:
		return

	round_time += delta
	var item_container := get_node_or_null("/root/Level/Environment/ItemContainer")
	if item_container != null:
		var fl := item_container.get_node_or_null("SharedFlashlight") as SharedFlashlight
		if fl != null and fl.is_held:
			_ensure_stat_entry()
			player_stats["flashlight_hold_time"] = float(player_stats["flashlight_hold_time"]) + delta

	var player := _get_local_player()
	if transmission_active:
		transmission_progress = minf(1.0, transmission_progress + delta / TRANSMISSION_DURATION)
		_update_transmission_terminal()
		if transmission_progress >= 1.0:
			transmission_active = false
			transmission_complete = true
			current_score += TRANSMISSION_BONUS_SCORE
			_emit_story_state()
			_emit_round_state(true)
			_show_story_radio(TRANSMISSION_COMPLETE_RADIO, 6.0, true)

	if evacuation_active:
		evacuation_timer = maxf(0.0, evacuation_timer - delta)
		if evacuation_timer <= 0.0:
			trigger_game_over("lost_contact")


func can_extract_now() -> bool:
	var player := _get_local_player()
	return (
		evacuation_active or lift_override_collected or (player != null and player.has_inventory_item("lift_override"))
	)


func get_evidence_count() -> int:
	var player := _get_local_player()
	if player != null:
		var inv_cnt := player.count_inventory_category("evidence")
		if inv_cnt > 0:
			return inv_cnt
	return story_files_collected


func get_heavy_noise_radius() -> float:
	return LootItem.HEAVY_NOISE_RADIUS


func emit_noise(origin: Vector3, radius: float, priority: int) -> void:
	noise_emitted.emit(origin, radius, priority)


func trigger_heavy_footstep_noise() -> void:
	var carried := get_carried_loot()
	if carried == null or not carried.is_heavy():
		return
	var player := _get_local_player()
	if player != null:
		emit_noise(player.global_position, get_heavy_noise_radius(), 2)


func start_new_round() -> void:
	collected_lore_ids.clear()
	current_score = 0
	round_time = 0.0
	quota_score = BASE_QUOTA_SCORE
	player_stats.clear()
	_ensure_stat_entry()

	var item_container := get_node_or_null("/root/Level/Environment/ItemContainer")
	if item_container != null:
		for child in item_container.get_children():
			if child is LootItem:
				item_container.remove_child(child)
				child.queue_free()
		var fl := item_container.get_node_or_null("SharedFlashlight") as SharedFlashlight
		if fl != null:
			fl.reset_for_new_round(FLASHLIGHT_SPAWN_POS)

	_reset_player_to_spawn()
	_reset_facility_interactables()
	_spawn_or_reset_enemy()
	var director := get_node_or_null("/root/Level/HorrorDirector") as HorrorDirector
	if director != null:
		director.reset_for_new_round()

	var prev_state := round_state
	round_state = RoundState.PLAYING
	current_act = 1
	power_restored = false
	security_keypad_unlocked = false
	has_quarantine_keycard = false
	lift_override_collected = false
	collected_story_file_ids.clear()
	story_files_collected = 0
	evacuation_active = false
	evacuation_timer = EVACUATION_DURATION
	transmission_active = false
	transmission_progress = 0.0
	transmission_complete = false
	escape_b05_active = false
	last_ending_type = ""
	_apply_lore_visuals()
	_emit_story_state()
	_emit_round_state(false, prev_state)


func on_power_breaker_activated() -> void:
	power_restored = true
	if current_act < 2:
		current_act = 2
	var doors_root := get_node_or_null("/root/Level/Environment/FacilityMap/Markers/Interactables/Doors")
	if doors_root != null:
		for ch in doors_root.get_children():
			if ch is FacilityDoor and (ch as FacilityDoor).requires_power:
				(ch as FacilityDoor).unlock_door()
	_emit_story_state()


func on_security_keypad_unlocked() -> void:
	security_keypad_unlocked = true
	if current_act < 3:
		current_act = 3
	_show_story_radio("Pos Keamanan terbuka. Cari Kartu Akses di Dekontaminasi.", 4.0, false)
	_emit_story_state()


func collect_quarantine_keycard(bypass_dist: bool = false) -> bool:
	if round_state != RoundState.PLAYING or has_quarantine_keycard or not power_restored:
		return false
	var player := _get_local_player()
	var item := (
		get_node_or_null("/root/Level/Environment/FacilityMap/Markers/Interactables/QuarantineKeycard") as QuestKeyItem
	)
	if not bypass_dist:
		if player == null or item == null or player.is_downed or player.is_hiding:
			return false
		if player.global_position.distance_to(item.global_position) > INTERACT_MAX_DISTANCE:
			return false

	has_quarantine_keycard = true
	current_act = maxi(current_act, 3)
	current_score += KEYCARD_SCORE_VALUE
	if player != null:
		player.add_inventory_item(Character.make_keycard_item())
	if item != null:
		item.set_collected(true)
	var doors_root := get_node_or_null("/root/Level/Environment/FacilityMap/Markers/Interactables/Doors")
	if doors_root != null:
		for ch in doors_root.get_children():
			if ch is FacilityDoor and (ch as FacilityDoor).requires_keycard:
				(ch as FacilityDoor).unlock_door()
	if AudioManager != null:
		AudioManager.play_sfx_2d(&"sfx_loot_pickup", 0.04, 0.0)
	_show_story_radio("Kartu Akses aktif. Zona Karantina terbuka.", 4.0, false)
	_emit_story_state()
	_emit_round_state(true)
	return true


func collect_lift_override(bypass_dist: bool = false) -> bool:
	if round_state != RoundState.PLAYING or lift_override_collected:
		return false
	var player := _get_local_player()
	var item := (
		get_node_or_null("/root/Level/Environment/FacilityMap/Markers/Interactables/LiftOverride") as QuestKeyItem
	)
	if not bypass_dist:
		if player == null or item == null or player.is_downed or player.is_hiding:
			return false
		if player.global_position.distance_to(item.global_position) > INTERACT_MAX_DISTANCE:
			return false

	lift_override_collected = true
	current_score += LIFT_OVERRIDE_SCORE_VALUE
	if player != null:
		player.add_inventory_item(Character.make_lift_override_item())
	if item != null:
		item.set_collected(true)
	if AudioManager != null:
		AudioManager.play_sfx_2d(&"sfx_loot_pickup", 0.04, 0.0)
	_start_evacuation()
	_show_story_radio("Karantina menyegel 75 dtk! Ke Lift atau unggah bukti.", 4.5, false)
	_emit_story_state()
	_emit_round_state(true)
	return true


func collect_story_file(file_id: String) -> void:
	if round_state != RoundState.PLAYING:
		return
	if current_act < 2 or file_id.is_empty() or collected_story_file_ids.has(file_id):
		return
	var player := _get_local_player()
	var files_root := get_node_or_null("/root/Level/Environment/FacilityMap/Markers/StoryFiles")
	if player == null or files_root == null or player.is_downed or player.is_hiding:
		return
	var target_file: StoryFile = null
	for child in files_root.get_children():
		if child is StoryFile and (child as StoryFile).file_id == file_id:
			target_file = child as StoryFile
			break
	if target_file == null:
		return
	if player.global_position.distance_to(target_file.global_position) > INTERACT_MAX_DISTANCE:
		return

	collected_story_file_ids.append(file_id)
	player.add_inventory_item(Character.make_evidence_item(file_id, target_file.display_title))
	story_files_collected = maxi(collected_story_file_ids.size(), player.count_inventory_category("evidence"))
	current_score += STORY_FILE_SCORE_VALUE
	if AudioManager != null:
		AudioManager.play_sfx_3d(&"sfx_loot_pickup", target_file.global_position, 18.0, 0.04, 0.0)

	var msg_idx := clampi(story_files_collected - 1, 0, STORY_FILE_RADIO_MESSAGES.size() - 1)
	_show_story_radio(STORY_FILE_RADIO_MESSAGES[msg_idx], 6.5, false)

	_emit_story_state()
	_emit_round_state(true)


func _start_evacuation() -> void:
	current_act = 4
	evacuation_active = true
	evacuation_timer = EVACUATION_DURATION
	var stalker := get_node_or_null("/root/Level/Environment/EnemyContainer/ShyStalker") as ShyStalker
	if stalker != null:
		stalker.speed_multiplier = EVAC_STALKER_SPEED_MULT
		stalker.is_dormant = false
	if AudioManager != null:
		AudioManager.play_sfx_2d(&"sfx_evac_siren", 0.0, -1.5)
		AudioManager.play_bgm(&"bgm_evac", 0.5)
	var fm := get_node_or_null("/root/Level/Environment/FacilityMap")
	if fm != null and fm.has_method("set_evacuation_lighting"):
		fm.call("set_evacuation_lighting", true)


func start_transmission() -> void:
	if round_state != RoundState.PLAYING:
		return
	if not evacuation_active or get_evidence_count() < 1 or transmission_active or transmission_complete:
		return
	var player := _get_local_player()
	var term := (
		get_node_or_null("/root/Level/Environment/FacilityMap/Markers/Interactables/TransmissionTerminal") as Node3D
	)
	if player == null or term == null or player.is_downed or player.is_hiding:
		return
	if player.global_position.distance_to(term.global_position) > INTERACT_MAX_DISTANCE:
		return

	transmission_active = true
	transmission_progress = 0.0
	emit_noise(term.global_position, 16.0, 2)
	if AudioManager != null:
		AudioManager.play_sfx_3d(&"sfx_ui_click", term.global_position, 18.0, 0.04, 0.0)
	_emit_story_state()


func _emit_story_state() -> void:
	_apply_story_world_visuals()
	_update_extract_button_visual()
	story_state_changed.emit(
		current_act,
		story_files_collected,
		evacuation_active,
		evacuation_timer,
		transmission_active,
		transmission_progress,
		transmission_complete
	)


func _update_transmission_terminal() -> void:
	var term := (
		get_node_or_null("/root/Level/Environment/FacilityMap/Markers/Interactables/TransmissionTerminal")
		as TransmissionTerminal
	)
	if term != null:
		term.update_terminal_state(
			evacuation_active and get_evidence_count() >= 1,
			transmission_active,
			transmission_progress,
			transmission_complete
		)


func _show_story_radio(msg: String, duration: float, play_ding: bool) -> void:
	if play_ding and AudioManager != null:
		AudioManager.play_sfx_2d(&"sfx_elevator_ding", 0.0, -1.0)
	var hud := get_node_or_null("/root/Level/GameHUD") as GameHUD
	if hud != null:
		hud.show_radio_briefing(duration, msg)


func _apply_story_world_visuals() -> void:
	var files_root := get_node_or_null("/root/Level/Environment/FacilityMap/Markers/StoryFiles")
	if files_root != null:
		for child in files_root.get_children():
			if child is StoryFile:
				var sf := child as StoryFile
				sf.set_story_state(current_act >= 2, collected_story_file_ids.has(sf.file_id))
	_update_transmission_terminal()
	var fm := get_node_or_null("/root/Level/Environment/FacilityMap")
	if fm != null and fm.has_method("set_evacuation_lighting") and not evacuation_active:
		fm.call("set_evacuation_lighting", false)


func _reset_player_to_spawn() -> void:
	var player := _get_local_player()
	if player == null:
		return
	var spawn_root := get_node_or_null("/root/Level/Environment/FacilityMap/Markers/PlayerSpawnPoints")
	var spawn_pos := Vector3(0.0, 0.1, 15.0)
	if spawn_root != null:
		for child in spawn_root.get_children():
			if child is Marker3D:
				var m := child as Marker3D
				spawn_pos = m.global_position if m.is_inside_tree() else m.position
				break
	player.set_downed_state(false)
	player.set_solo_injured(false)
	player.set_carry_state("", 0, false)
	player.teleport_to_spawn(spawn_pos)


func _spawn_round_loot() -> void:
	var item_container := get_node_or_null("/root/Level/Environment/ItemContainer")
	var loot_root := get_node_or_null("/root/Level/Environment/FacilityMap/Markers/LootSpawnPoints")
	if item_container == null or loot_root == null:
		return

	var heavy_markers: Array[Marker3D] = []
	var light_markers: Array[Marker3D] = []
	for child in loot_root.get_children():
		if child is Marker3D:
			if child.name.begins_with("Heavy_"):
				heavy_markers.append(child as Marker3D)
			else:
				light_markers.append(child as Marker3D)

	heavy_markers.shuffle()
	light_markers.shuffle()

	var min_total: int = ceili(float(quota_score) * 1.6)
	var total_value: int = 0
	var spawn_idx: int = 0

	var heavy_needed: int = maxi(
		2, ceili(float(min_total - light_markers.size() * LootItem.LIGHT_VALUE) / float(LootItem.HEAVY_VALUE))
	)
	heavy_needed = mini(heavy_needed, heavy_markers.size())

	var light_names := LootItem.LIGHT_NAMES.duplicate()
	var heavy_names := LootItem.HEAVY_NAMES.duplicate()
	light_names.shuffle()
	heavy_names.shuffle()

	for i in range(heavy_needed):
		var m := heavy_markers[i]
		spawn_idx += 1
		_instantiate_loot(item_container, m, LootItem.LootTier.HEAVY, heavy_names[i % heavy_names.size()], spawn_idx)
		total_value += LootItem.HEAVY_VALUE

	var h_cursor := heavy_needed
	var l_cursor := 0
	while l_cursor < light_markers.size() and (total_value < min_total or spawn_idx < 6):
		var m := light_markers[l_cursor]
		spawn_idx += 1
		_instantiate_loot(
			item_container, m, LootItem.LootTier.LIGHT, light_names[l_cursor % light_names.size()], spawn_idx
		)
		total_value += LootItem.LIGHT_VALUE
		l_cursor += 1

	while total_value < min_total and h_cursor < heavy_markers.size():
		var m := heavy_markers[h_cursor]
		spawn_idx += 1
		_instantiate_loot(
			item_container, m, LootItem.LootTier.HEAVY, heavy_names[h_cursor % heavy_names.size()], spawn_idx
		)
		total_value += LootItem.HEAVY_VALUE
		h_cursor += 1


func _instantiate_loot(item_container: Node, marker: Marker3D, loot_tier: int, item_name: String, idx: int) -> void:
	var loot := LOOT_SCENE.instantiate() as LootItem
	loot.name = "Loot_%d" % idx
	loot.position = marker.global_position if marker.is_inside_tree() else marker.position
	loot.configure_loot(loot_tier, item_name)
	item_container.add_child(loot)


func deposit_loot() -> void:
	if round_state != RoundState.PLAYING:
		return
	var player := _get_local_player()
	var box := get_node_or_null("/root/Level/Environment/FacilityMap/Markers/Interactables/LootDepositBox") as Node3D
	if player == null or box == null or player.is_downed:
		return
	if player.global_position.distance_to(box.global_position) > INTERACT_MAX_DISTANCE:
		return
	var loot := get_carried_loot()
	if loot == null:
		return

	var value := loot.score_value
	var heavy := loot.is_heavy()
	current_score += value

	_ensure_stat_entry()
	player_stats["loot_value_deposited"] = int(player_stats["loot_value_deposited"]) + value
	if heavy:
		player_stats["heavy_loot_count"] = int(player_stats["heavy_loot_count"]) + 1

	player.set_carry_state("", 0, false)
	loot.queue_free()
	_emit_round_state(true)


func collect_lore_note(note_id: String) -> void:
	if round_state != RoundState.PLAYING:
		return
	var player := _get_local_player()
	if player == null or player.is_downed or note_id.is_empty():
		return
	var lore_root := get_node_or_null("/root/Level/Environment/FacilityMap/Markers/LoreNotes")
	if lore_root == null:
		return
	var target_note: LoreNote = null
	for child in lore_root.get_children():
		if child is LoreNote and (child as LoreNote).note_id == note_id:
			target_note = child as LoreNote
			break
	if target_note == null:
		return
	if player.global_position.distance_to(target_note.global_position) > INTERACT_MAX_DISTANCE:
		return
	if collected_lore_ids.has(note_id):
		return

	collected_lore_ids.append(note_id)
	current_score += target_note.intel_value
	_apply_lore_visuals()
	_emit_round_state(true)


func _apply_lore_visuals() -> void:
	var lore_root := get_node_or_null("/root/Level/Environment/FacilityMap/Markers/LoreNotes")
	if lore_root != null:
		for child in lore_root.get_children():
			if child is LoreNote:
				var note := child as LoreNote
				note.set_collected(collected_lore_ids.has(note.note_id))
	lore_state_changed.emit(collected_lore_ids.size(), TOTAL_LORE_NOTES)


func is_lore_collected(note_id: String) -> bool:
	return collected_lore_ids.has(note_id)


func get_intel_count() -> int:
	return collected_lore_ids.size()


func get_dossier_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var lore_root := get_node_or_null("/root/Level/Environment/FacilityMap/Markers/LoreNotes")
	if lore_root != null:
		for child in lore_root.get_children():
			if child is LoreNote:
				var note := child as LoreNote
				(
					entries
					. append(
						{
							"id": note.note_id,
							"title": note.note_title,
							"location": note.note_location,
							"body": note.note_body,
							"intel_value": note.intel_value,
							"unlocked": collected_lore_ids.has(note.note_id),
						}
					)
				)
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a.get("id", "")) < str(b.get("id", "")))
	return entries


func record_flashlight_slap() -> void:
	_ensure_stat_entry()
	player_stats["slaps_used"] = int(player_stats.get("slaps_used", 0)) + 1


func compute_hr_evaluation() -> Array[Dictionary]:
	_ensure_stat_entry()
	var out: Array[Dictionary] = []
	var callsign := str(player_stats.get("nick", "KRU-04"))
	var loot_val := int(player_stats.get("loot_value_deposited", 0))
	var heavy_cnt := int(player_stats.get("heavy_loot_count", 0))
	var slaps := int(player_stats.get("slaps_used", 0))
	var downed := int(player_stats.get("times_downed", 0))
	var hold_t := float(player_stats.get("flashlight_hold_time", 0.0))
	var intel := get_intel_count()

	if loot_val >= 500 or heavy_cnt >= 1:
		(
			out
			. append(
				{
					"title": "Karyawan Paling Menguntungkan",
					"nick": callsign,
					"detail": "%d unit (%d kargo berat)" % [loot_val, heavy_cnt],
				}
			)
		)
	if intel >= 2:
		(
			out
			. append(
				{
					"title": "Akses Arsip Tidak Terotorisasi",
					"nick": callsign,
					"detail": "%d / %d berkas terbuka" % [intel, TOTAL_LORE_NOTES],
				}
			)
		)
	if slaps >= 2:
		(
			out
			. append(
				{
					"title": "Penyalahgunaan Peralatan",
					"nick": callsign,
					"detail": "%dx benturan manual senter" % slaps,
				}
			)
		)
	if downed >= 1:
		(
			out
			. append(
				{
					"title": "Risiko Asuransi Tertinggi",
					"nick": callsign,
					"detail": "%dx insiden medis" % downed,
				}
			)
		)
	if out.is_empty() and hold_t >= 5.0:
		(
			out
			. append(
				{
					"title": "Monopoli Inventaris",
					"nick": callsign,
					"detail": "%.0f dtk penguasaan senter" % hold_t,
				}
			)
		)
	if out.is_empty():
		(
			out
			. append(
				{
					"title": "Evaluasi Shift Standar",
					"nick": callsign,
					"detail": "durasi operasi %.0f dtk" % round_time,
				}
			)
		)
	if out.size() > 2:
		out.resize(2)
	return out


func request_extract() -> void:
	if round_state != RoundState.PLAYING or escape_b05_active:
		return
	var player := _get_local_player()
	var btn := get_node_or_null("/root/Level/Environment/FacilityMap/Markers/Interactables/ExtractButton") as Node3D
	if player == null or btn == null or player.is_downed:
		return
	if player.global_position.distance_to(btn.global_position) > INTERACT_MAX_DISTANCE:
		return
	if not can_extract_now():
		return
	if not is_position_in_safe_zone(player.global_position):
		return

	escape_b05_active = true
	evacuation_active = false
	transmission_active = false
	var b05_door := (
		get_node_or_null("/root/Level/Environment/FacilityMap/Markers/Interactables/Doors/Door_Escape_B05")
		as FacilityDoor
	)
	if b05_door != null:
		b05_door.unlock_door()
		b05_door.force_open_by_breach()
	lift_betrayal_triggered.emit()
	_emit_story_state()


func complete_escape_b05() -> void:
	if round_state != RoundState.PLAYING:
		return
	var prev_state := round_state
	escape_b05_active = false
	evacuation_active = false
	transmission_active = false
	last_ending_type = "transmission" if transmission_complete else "contract"
	round_state = RoundState.VICTORY
	_emit_story_state()
	_emit_round_state(false, prev_state)


func _spawn_or_reset_enemy() -> void:
	var enemy_container := get_node_or_null("/root/Level/Environment/EnemyContainer")
	if enemy_container == null:
		return
	var stalker := enemy_container.get_node_or_null("ShyStalker") as ShyStalker
	var spawn_pos := _get_farthest_waypoint_from_elevator()
	if stalker == null:
		var enemy_scene := load(ENEMY_SCENE_PATH) as PackedScene
		stalker = enemy_scene.instantiate() as ShyStalker
		stalker.name = "ShyStalker"
		stalker.position = spawn_pos
		enemy_container.add_child(stalker)
	stalker.reset_for_new_round(spawn_pos, 1.0, true)


func _get_farthest_waypoint_from_elevator() -> Vector3:
	var wp_root := get_node_or_null("/root/Level/Environment/FacilityMap/Markers/EnemyPatrolWaypoints")
	var best_pos := Vector3(0.0, 0.1, -16.0)
	if wp_root == null:
		return best_pos
	var best_dist := -1.0
	for child in wp_root.get_children():
		if child is Marker3D:
			var m := child as Marker3D
			var pos := m.global_position if m.is_inside_tree() else m.position
			var d := pos.distance_to(ELEVATOR_ORIGIN)
			if d > best_dist:
				best_dist = d
				best_pos = pos
	return best_pos


func trigger_game_over(ending_type: String = "lost_contact") -> void:
	if round_state != RoundState.PLAYING:
		return
	var prev_state := round_state
	evacuation_active = false
	transmission_active = false
	last_ending_type = ending_type
	round_state = RoundState.GAME_OVER
	_emit_story_state()
	_emit_round_state(false, prev_state)


func handle_player_hit_by_enemy(attacker_pos: Vector3 = Vector3.INF) -> void:
	if round_state != RoundState.PLAYING:
		return
	var player := _get_local_player()
	if player == null or player.is_downed or player.is_invulnerable():
		return
	if is_position_in_safe_zone(player.global_position):
		return

	_ensure_stat_entry()
	player_stats["times_downed"] = int(player_stats["times_downed"]) + 1
	var remaining_hp := player.take_damage(ENEMY_HIT_DAMAGE)
	damage_flash_requested.emit()
	if AudioManager != null:
		AudioManager.play_sfx_2d(&"sfx_stalker_jumpscare", 0.03, 0.0 if remaining_hp <= 0 else -4.0)

	if remaining_hp > 0:
		player.apply_hit_knockback(attacker_pos, 2.0)
		var stalker := get_node_or_null("/root/Level/Environment/EnemyContainer/ShyStalker") as ShyStalker
		if stalker != null:
			stalker.force_retreat_from(player.global_position, ShyStalker.HIT1_STAGGER_DURATION)
		return

	jumpscare_requested.emit()
	trigger_game_over("lost_contact")


func is_position_in_safe_zone(pos: Vector3) -> bool:
	if escape_b05_active:
		return false
	return absf(pos.x) <= 3.7 and pos.z >= 12.05 and pos.z <= 17.75


func get_carried_loot() -> LootItem:
	var item_container := get_node_or_null("/root/Level/Environment/ItemContainer")
	if item_container == null:
		return null
	for child in item_container.get_children():
		if child is LootItem and (child as LootItem).is_carried:
			return child as LootItem
	return null


func reset_to_lobby() -> void:
	round_state = RoundState.LOBBY
	current_score = 0
	round_time = 0.0
	collected_lore_ids.clear()
	current_act = 1
	power_restored = false
	security_keypad_unlocked = false
	has_quarantine_keycard = false
	lift_override_collected = false
	collected_story_file_ids.clear()
	story_files_collected = 0
	evacuation_active = false
	evacuation_timer = EVACUATION_DURATION
	transmission_active = false
	transmission_progress = 0.0
	transmission_complete = false
	escape_b05_active = false
	last_ending_type = ""
	_apply_story_world_visuals()
	_reset_facility_interactables()
	var director := get_node_or_null("/root/Level/HorrorDirector") as HorrorDirector
	if director != null:
		director.reset_for_new_round()
	_apply_lore_visuals()


func get_locker_by_id(locker_id: String) -> HidingLocker:
	if locker_id.is_empty():
		return null
	var lockers_root := get_node_or_null("/root/Level/Environment/FacilityMap/Markers/Interactables/Lockers")
	if lockers_root == null:
		return null
	for child in lockers_root.get_children():
		if child is HidingLocker and (child as HidingLocker).locker_id == locker_id:
			return child as HidingLocker
	return null


func _reset_facility_interactables() -> void:
	var interactables := get_node_or_null("/root/Level/Environment/FacilityMap/Markers/Interactables")
	if interactables == null:
		return
	var doors_root := interactables.get_node_or_null("Doors")
	if doors_root != null:
		for child in doors_root.get_children():
			if child is FacilityDoor:
				(child as FacilityDoor).reset_for_new_round()
	var lockers_root := interactables.get_node_or_null("Lockers")
	if lockers_root != null:
		for child in lockers_root.get_children():
			if child is HidingLocker:
				(child as HidingLocker).reset_for_new_round()
	var breaker := interactables.get_node_or_null("PowerBreaker") as PowerBreaker
	if breaker != null:
		breaker.reset_for_new_round()
	var keycard := interactables.get_node_or_null("QuarantineKeycard") as QuestKeyItem
	if keycard != null:
		keycard.set_collected(false)
	var override_key := interactables.get_node_or_null("LiftOverride") as QuestKeyItem
	if override_key != null:
		override_key.set_collected(false)
	var medkits_root := interactables.get_node_or_null("Medkits")
	if medkits_root != null:
		for child in medkits_root.get_children():
			if child.has_method("set_collected"):
				child.call("set_collected", false)


func is_round_ended() -> bool:
	return round_state == RoundState.VICTORY or round_state == RoundState.GAME_OVER


func _emit_round_state(score_increased: bool = false, prev_state: int = -1) -> void:
	var effective_prev := prev_state if prev_state >= 0 else round_state
	_update_extract_button_visual()

	if AudioManager != null:
		if round_state == RoundState.PLAYING:
			if effective_prev != RoundState.PLAYING:
				AudioManager.play_bgm(&"bgm_evac" if evacuation_active else &"bgm_facility", 0.8)
			if score_increased:
				AudioManager.play_sfx_2d(&"sfx_loot_deposit", 0.04, 0.0)
		elif round_state == RoundState.VICTORY and effective_prev != RoundState.VICTORY:
			AudioManager.stop_bgm(0.6)
			AudioManager.play_sfx_2d(&"sfx_victory", 0.0, 0.0)
		elif round_state == RoundState.GAME_OVER and effective_prev != RoundState.GAME_OVER:
			AudioManager.stop_bgm(0.4)
			if DisplayServer.get_name() == "headless":
				AudioManager.play_sfx_2d(&"sfx_gameover", 0.0, 0.0)

	round_state_changed.emit(round_state, current_score, quota_score, round_time)


func _update_extract_button_visual() -> void:
	var btn := get_node_or_null("/root/Level/Environment/FacilityMap/Markers/Interactables/ExtractButton")
	if btn == null:
		return
	var mesh := btn.get_node_or_null("Mesh") as MeshInstance3D
	var indicator := btn.get_node_or_null("StatusIndicator") as MeshInstance3D
	var lbl := btn.get_node_or_null("Label") as Label3D
	var is_ready := can_extract_now()
	var mat := StandardMaterial3D.new()
	if is_ready:
		mat.albedo_color = Color(0.18, 0.9, 0.32, 1.0)
		mat.emission_enabled = true
		mat.emission = Color(0.18, 0.9, 0.32, 1.0)
		mat.emission_energy_multiplier = 1.0
	else:
		mat.albedo_color = Color(0.78, 0.2, 0.16, 1.0)
		mat.emission_enabled = true
		mat.emission = Color(0.75, 0.18, 0.14, 1.0)
		mat.emission_energy_multiplier = 0.7
	if mesh != null:
		mesh.material_override = mat
	if indicator != null:
		indicator.material_override = mat
	if lbl != null:
		lbl.text = "EXTRACT [SIAP]" if is_ready else "EXTRACT"
		lbl.modulate = Color(0.55, 1.0, 0.65, 1.0) if is_ready else Color(1.0, 0.72, 0.68, 1.0)


func _ensure_stat_entry() -> void:
	if not player_stats.is_empty():
		return
	var callsign := SettingsManager.player_callsign if SettingsManager != null else "KRU-04"
	player_stats = {
		"nick": callsign,
		"loot_value_deposited": 0,
		"heavy_loot_count": 0,
		"flashlight_hold_time": 0.0,
		"times_downed": 0,
		"slaps_used": 0,
	}


func _get_local_player() -> Character:
	var pc := get_node_or_null("/root/Level/PlayersContainer")
	if pc == null or pc.get_child_count() == 0:
		return null
	return pc.get_child(0) as Character
