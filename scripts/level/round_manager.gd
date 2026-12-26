class_name RoundManager
extends Node

enum RoundState { LOBBY, PLAYING, VICTORY, GAME_OVER }

signal noise_emitted(origin: Vector3, radius: float, priority: int)
signal round_state_changed(state: int, score: int, quota: int, round_time: float)

const LOOT_SCENE: PackedScene = preload("res://scenes/items/loot_item.tscn")
const FLASHLIGHT_SPAWN_POS: Vector3 = Vector3(0.0, 0.8, 13.4)
const INTERACT_MAX_DISTANCE: float = 3.5

var round_state: int = RoundState.LOBBY
var current_score: int = 0
var quota_score: int = 600
var round_time: float = 0.0
var player_stats: Dictionary = {}


func _enter_tree() -> void:
	set_multiplayer_authority(1)


func _physics_process(delta: float) -> void:
	if not multiplayer.has_multiplayer_peer() or not multiplayer.is_server():
		return
	if round_state != RoundState.PLAYING:
		return

	round_time += delta
	var item_container := get_node_or_null("/root/Level/Environment/ItemContainer")
	if item_container != null:
		var fl := item_container.get_node_or_null("SharedFlashlight") as SharedFlashlight
		if fl != null and fl.holder_peer_id > 0:
			_ensure_stat_entry(fl.holder_peer_id, "")
			player_stats[fl.holder_peer_id]["flashlight_hold_time"] = (
				float(player_stats[fl.holder_peer_id]["flashlight_hold_time"]) + delta
			)


func calculate_quota(player_count: int) -> int:
	match player_count:
		1:
			return 600
		2:
			return 1000
		3:
			return 1300
		_:
			return 1600


func emit_noise(origin: Vector3, radius: float, priority: int) -> void:
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		return
	noise_emitted.emit(origin, radius, priority)


@rpc("any_peer", "call_local", "reliable")
func request_heavy_footstep_noise() -> void:
	if not multiplayer.is_server():
		return
	var sender_id := _resolve_sender_id()
	var carried := get_carried_loot(sender_id)
	if carried == null or not carried.is_heavy():
		return
	var player := _get_player_by_id(sender_id)
	if player != null:
		emit_noise(player.global_position, LootItem.HEAVY_NOISE_RADIUS, 2)


func register_player(peer_id: int, nick: String) -> void:
	if not multiplayer.has_multiplayer_peer() or not multiplayer.is_server():
		return
	_ensure_stat_entry(peer_id, nick)
	var new_quota := calculate_quota(maxi(1, Network.players.size()))
	if round_state == RoundState.PLAYING and new_quota > quota_score:
		quota_score = new_quota
		_broadcast_round_state()


func start_new_round() -> void:
	if not multiplayer.has_multiplayer_peer() or not multiplayer.is_server():
		return

	current_score = 0
	round_time = 0.0
	quota_score = calculate_quota(maxi(1, Network.players.size()))
	player_stats.clear()
	for peer_id in Network.players:
		var info: Dictionary = Network.players[peer_id]
		_ensure_stat_entry(int(peer_id), str(info.get("nick", "Player_" + str(peer_id))))

	var item_container := get_node_or_null("/root/Level/Environment/ItemContainer")
	if item_container != null:
		for child in item_container.get_children():
			if child is LootItem:
				child.queue_free()
		var fl := item_container.get_node_or_null("SharedFlashlight") as SharedFlashlight
		if fl != null:
			fl.reset_for_new_round(FLASHLIGHT_SPAWN_POS)

	_reset_players_to_spawn()
	_spawn_round_loot()

	round_state = RoundState.PLAYING
	_broadcast_round_state()


func _reset_players_to_spawn() -> void:
	var players_container := get_node_or_null("/root/Level/PlayersContainer")
	var spawn_root := get_node_or_null("/root/Level/Environment/FacilityMap/Markers/PlayerSpawnPoints")
	if players_container == null:
		return

	var markers: Array[Marker3D] = []
	if spawn_root != null:
		for child in spawn_root.get_children():
			if child is Marker3D:
				markers.append(child as Marker3D)

	var idx := 0
	for child in players_container.get_children():
		var player := child as Character
		if player == null:
			continue
		var spawn_pos := Vector3(0.0, 0.1, 15.0)
		if not markers.is_empty():
			var m := markers[idx % markers.size()]
			spawn_pos = m.global_position if m.is_inside_tree() else m.position
		idx += 1
		player.sync_carry_state.rpc("", 0, false)
		player.teleport_to_spawn.rpc(spawn_pos)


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

	var heavy_needed: int = maxi(2, ceili(float(min_total - light_markers.size() * LootItem.LIGHT_VALUE) / float(LootItem.HEAVY_VALUE)))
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
		_instantiate_loot(item_container, m, LootItem.LootTier.LIGHT, light_names[l_cursor % light_names.size()], spawn_idx)
		total_value += LootItem.LIGHT_VALUE
		l_cursor += 1

	while total_value < min_total and h_cursor < heavy_markers.size():
		var m := heavy_markers[h_cursor]
		spawn_idx += 1
		_instantiate_loot(item_container, m, LootItem.LootTier.HEAVY, heavy_names[h_cursor % heavy_names.size()], spawn_idx)
		total_value += LootItem.HEAVY_VALUE
		h_cursor += 1


func _instantiate_loot(
	item_container: Node,
	marker: Marker3D,
	loot_tier: int,
	item_name: String,
	idx: int
) -> void:
	var loot := LOOT_SCENE.instantiate() as LootItem
	loot.name = "Loot_%d" % idx
	loot.position = marker.global_position if marker.is_inside_tree() else marker.position
	loot.configure_loot(loot_tier, item_name)
	item_container.add_child(loot, true)


@rpc("any_peer", "call_local", "reliable")
func request_deposit_loot() -> void:
	if not multiplayer.is_server() or round_state != RoundState.PLAYING:
		return
	var sender_id := _resolve_sender_id()
	var player := _get_player_by_id(sender_id)
	var box := get_node_or_null("/root/Level/Environment/FacilityMap/Markers/Interactables/LootDepositBox") as Node3D
	if player == null or box == null or player.is_downed:
		return
	if player.global_position.distance_to(box.global_position) > INTERACT_MAX_DISTANCE:
		return
	var loot := get_carried_loot(sender_id)
	if loot == null:
		return

	var value := loot.score_value
	var heavy := loot.is_heavy()
	current_score += value

	_ensure_stat_entry(sender_id, player.nickname.text)
	player_stats[sender_id]["loot_value_deposited"] = int(player_stats[sender_id]["loot_value_deposited"]) + value
	if heavy:
		player_stats[sender_id]["heavy_loot_count"] = int(player_stats[sender_id]["heavy_loot_count"]) + 1

	player.sync_carry_state.rpc("", 0, false)
	loot.queue_free()
	_broadcast_round_state()


@rpc("any_peer", "call_local", "reliable")
func request_extract() -> void:
	if not multiplayer.is_server() or round_state != RoundState.PLAYING:
		return
	var sender_id := _resolve_sender_id()
	var player := _get_player_by_id(sender_id)
	var btn := get_node_or_null("/root/Level/Environment/FacilityMap/Markers/Interactables/ExtractButton") as Node3D
	if player == null or btn == null or player.is_downed:
		return
	if player.global_position.distance_to(btn.global_position) > INTERACT_MAX_DISTANCE:
		return
	if current_score < quota_score:
		return
	if not are_all_alive_players_in_safe_zone():
		return

	round_state = RoundState.VICTORY
	_broadcast_round_state()


@rpc("any_peer", "call_local", "reliable")
func request_retry_round() -> void:
	if not multiplayer.is_server():
		return
	if _resolve_sender_id() != 1:
		return
	start_new_round()


func trigger_game_over() -> void:
	if not multiplayer.is_server() or round_state != RoundState.PLAYING:
		return
	round_state = RoundState.GAME_OVER
	_broadcast_round_state()


func get_carried_loot(peer_id: int) -> LootItem:
	var item_container := get_node_or_null("/root/Level/Environment/ItemContainer")
	if item_container == null:
		return null
	for child in item_container.get_children():
		if child is LootItem and (child as LootItem).carrier_peer_id == peer_id:
			return child as LootItem
	return null


func force_drop_loot_from_peer(peer_id: int, drop_pos: Vector3 = Vector3.INF) -> void:
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		return
	var loot := get_carried_loot(peer_id)
	if loot == null:
		return
	var final_pos := drop_pos
	if final_pos == Vector3.INF:
		var player := _get_player_by_id(peer_id)
		final_pos = player.global_position if player != null else Vector3(0.0, 0.2, 14.0)
	loot.force_drop(final_pos)


func are_all_alive_players_in_safe_zone() -> bool:
	var players_container := get_node_or_null("/root/Level/PlayersContainer")
	if players_container == null:
		return false
	var alive_count := 0
	for child in players_container.get_children():
		var p := child as Character
		if p == null or p.is_downed:
			continue
		alive_count += 1
		var pos := p.global_position
		if not (absf(pos.x) <= 3.9 and pos.z >= 12.05 and pos.z <= 17.95):
			return false
	return alive_count > 0


func is_round_ended() -> bool:
	return round_state == RoundState.VICTORY or round_state == RoundState.GAME_OVER


func _broadcast_round_state() -> void:
	_sync_round_state.rpc(round_state, current_score, quota_score, round_time, player_stats)


@rpc("authority", "call_local", "reliable")
func _sync_round_state(
	new_state: int,
	new_score: int,
	new_quota: int,
	new_time: float,
	new_stats: Dictionary
) -> void:
	round_state = new_state
	current_score = new_score
	quota_score = new_quota
	round_time = new_time
	player_stats = new_stats.duplicate(true)
	_update_extract_button_visual()
	round_state_changed.emit(round_state, current_score, quota_score, round_time)


func _update_extract_button_visual() -> void:
	var btn := get_node_or_null("/root/Level/Environment/FacilityMap/Markers/Interactables/ExtractButton")
	if btn == null:
		return
	var mesh := btn.get_node_or_null("Mesh") as MeshInstance3D
	var lbl := btn.get_node_or_null("Label") as Label3D
	var ready := current_score >= quota_score
	if mesh != null:
		var mat := StandardMaterial3D.new()
		if ready:
			mat.albedo_color = Color(0.18, 0.9, 0.32, 1.0)
			mat.emission_enabled = true
			mat.emission = Color(0.18, 0.9, 0.32, 1.0)
			mat.emission_energy_multiplier = 0.9
		else:
			mat.albedo_color = Color(0.72, 0.22, 0.18, 1.0)
			mat.emission_enabled = true
			mat.emission = Color(0.65, 0.18, 0.14, 1.0)
			mat.emission_energy_multiplier = 0.5
		mesh.material_override = mat
	if lbl != null:
		lbl.text = "EXTRACT [SIAP]" if ready else "EXTRACT"
		lbl.modulate = Color(0.55, 1.0, 0.65, 1.0) if ready else Color(1.0, 0.72, 0.68, 1.0)


func _ensure_stat_entry(peer_id: int, nick: String) -> void:
	if player_stats.has(peer_id):
		if not nick.is_empty():
			player_stats[peer_id]["nick"] = nick
		return
	player_stats[peer_id] = {
		"nick": nick if not nick.is_empty() else ("Player_" + str(peer_id)),
		"loot_value_deposited": 0,
		"heavy_loot_count": 0,
		"flashlight_hold_time": 0.0,
		"times_downed": 0,
		"panic_pings_used": 0,
	}


func _resolve_sender_id() -> int:
	var sender := multiplayer.get_remote_sender_id()
	if sender == 0 and multiplayer.is_server():
		return multiplayer.get_unique_id()
	return sender


func _get_player_by_id(peer_id: int) -> Character:
	var players_container := get_node_or_null("/root/Level/PlayersContainer")
	if players_container == null:
		return null
	return players_container.get_node_or_null(str(peer_id)) as Character
