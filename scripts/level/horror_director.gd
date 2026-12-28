class_name HorrorDirector
extends Node

const MIN_INTERVAL: float = 22.0
const MAX_INTERVAL: float = 38.0
const POWER_SURGE_DURATION: float = 6.0
const SURGE_LIGHT_NAMES: Array[String] = [
	"HallwayFrontLight",
	"HallwayEmergencyLight1",
	"HallwayEmergencyLight2",
	"LabB04EmergencyLight1",
	"TunnelLightWest",
]

var events_triggered: int = 0
var last_event_type: StringName = &""
var _min_interval: float = MIN_INTERVAL
var _max_interval: float = MAX_INTERVAL

var _event_timer: float = 28.0


func _enter_tree() -> void:
	set_multiplayer_authority(1)


func reset_for_new_round(shift_num: int = 1) -> void:
	match shift_num:
		2:
			_min_interval = 18.0
			_max_interval = 32.0
		3:
			_min_interval = 12.0
			_max_interval = 22.0
		_:
			_min_interval = MIN_INTERVAL
			_max_interval = MAX_INTERVAL
	_event_timer = randf_range(_min_interval, _max_interval)
	events_triggered = 0
	last_event_type = &""
	var fv := _get_facility_visuals()
	if fv != null:
		fv.clear_all_surges()


func _physics_process(delta: float) -> void:
	if not multiplayer.has_multiplayer_peer() or not multiplayer.is_server():
		return
	var rm := _get_round_manager()
	if rm == null or rm.round_state != RoundManager.RoundState.PLAYING:
		return

	var outside_players := _get_players_outside_safe_zone(rm)
	if outside_players.is_empty():
		_event_timer = maxf(_event_timer, 4.0)
		return

	_event_timer -= delta
	if _event_timer <= 0.0:
		var anchor: Character = outside_players[randi() % outside_players.size()]
		trigger_random_scare(anchor)
		_event_timer = randf_range(_min_interval, _max_interval)


func trigger_random_scare(anchor_player: Character = null) -> StringName:
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		return &""
	var anchor_pos := anchor_player.global_position if anchor_player != null else Vector3(0.0, 0.1, 2.0)
	var options: Array[StringName] = [&"power_surge", &"phantom_slam", &"distant_pipes"]
	options.shuffle()
	for opt in options:
		var ok := false
		if opt == &"power_surge":
			ok = trigger_power_surge()
		elif opt == &"phantom_slam":
			ok = trigger_phantom_slam(anchor_pos)
		elif opt == &"distant_pipes":
			ok = trigger_distant_pipes(anchor_pos)
		if ok:
			return opt
	return &""


func trigger_power_surge(light_name: String = "") -> bool:
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		return false
	var chosen := light_name
	if chosen.is_empty():
		chosen = SURGE_LIGHT_NAMES[randi() % SURGE_LIGHT_NAMES.size()]
	var fv := _get_facility_visuals()
	if fv == null or fv.get_surge_light(chosen) == null:
		return false
	events_triggered += 1
	last_event_type = &"power_surge"
	if multiplayer.has_multiplayer_peer():
		_rpc_power_surge.rpc(chosen, POWER_SURGE_DURATION)
	else:
		_rpc_power_surge(chosen, POWER_SURGE_DURATION)
	return true


func trigger_phantom_slam(anchor_pos: Vector3 = Vector3.INF) -> bool:
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		return false
	var doors_root := get_node_or_null("/root/Level/Environment/FacilityMap/Markers/Interactables/Doors")
	if doors_root == null:
		return false
	var best_door: FacilityDoor = null
	var best_dist: float = INF
	var fallback_door: FacilityDoor = null
	for child in doors_root.get_children():
		if not (child is FacilityDoor):
			continue
		var d := child as FacilityDoor
		if not d.is_open or d.is_locked:
			continue
		if fallback_door == null:
			fallback_door = d
		if anchor_pos == Vector3.INF:
			best_door = d
			break
		var dist := d.global_position.distance_to(anchor_pos)
		if dist <= 22.0 and dist < best_dist:
			best_dist = dist
			best_door = d
	if best_door == null:
		best_door = fallback_door
	if best_door == null:
		return false
	best_door.force_phantom_slam()
	events_triggered += 1
	last_event_type = &"phantom_slam"
	return true


func trigger_distant_pipes(anchor_pos: Vector3) -> bool:
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		return false
	var sound_pos := _pick_distant_point(anchor_pos)
	var fake_steps := (randi() % 2) == 1
	events_triggered += 1
	last_event_type = &"distant_pipes"
	if multiplayer.has_multiplayer_peer():
		_rpc_distant_sound.rpc(sound_pos, fake_steps)
	else:
		_rpc_distant_sound(sound_pos, fake_steps)
	return true


@rpc("authority", "call_local", "reliable")
func _rpc_power_surge(light_name: String, duration: float) -> void:
	var fv := _get_facility_visuals()
	if fv == null:
		return
	var light := fv.get_surge_light(light_name)
	fv.trigger_light_surge(light_name, duration)
	if light != null and AudioManager != null:
		AudioManager.play_sfx_3d(&"sfx_breaker_pull", light.global_position, 22.0, 0.25, -8.0)


@rpc("authority", "call_local", "reliable")
func _rpc_distant_sound(world_pos: Vector3, fake_steps: bool) -> void:
	if AudioManager == null:
		return
	if not fake_steps:
		AudioManager.play_sfx_3d(&"sfx_pipe_knock", world_pos, 30.0, 0.08, -1.0)
		return
	AudioManager.play_sfx_3d(&"sfx_footstep_heavy", world_pos, 26.0, 0.08, -1.5)
	var tw := create_tween()
	tw.tween_interval(0.45)
	tw.tween_callback(
		func() -> void:
			if AudioManager != null:
				AudioManager.play_sfx_3d(&"sfx_footstep_heavy", world_pos, 26.0, 0.08, -1.0)
	)
	tw.tween_interval(0.45)
	tw.tween_callback(
		func() -> void:
			if AudioManager != null:
				AudioManager.play_sfx_3d(&"sfx_footstep_heavy", world_pos, 26.0, 0.08, -0.5)
	)


func _pick_distant_point(anchor_pos: Vector3) -> Vector3:
	var wp_root := get_node_or_null("/root/Level/Environment/FacilityMap/Markers/EnemyPatrolWaypoints")
	var candidates: Array[Vector3] = []
	if wp_root != null:
		for child in wp_root.get_children():
			if child is Marker3D:
				var p := (child as Marker3D).global_position
				var d := p.distance_to(anchor_pos)
				if d >= 10.0 and d <= 18.0:
					candidates.append(p)
	if not candidates.is_empty():
		return candidates[randi() % candidates.size()]
	return anchor_pos + Vector3(12.0, 0.2, 0.0)


func _get_players_outside_safe_zone(rm: RoundManager) -> Array[Character]:
	var out: Array[Character] = []
	var pc := get_node_or_null("/root/Level/PlayersContainer")
	if pc == null:
		return out
	for child in pc.get_children():
		var p := child as Character
		if p != null and not p.is_downed and not rm.is_position_in_safe_zone(p.global_position):
			out.append(p)
	return out


func _get_facility_visuals() -> FacilityVisuals:
	return get_node_or_null("/root/Level/Environment/FacilityMap") as FacilityVisuals


func _get_round_manager() -> RoundManager:
	return get_node_or_null("/root/Level/RoundManager") as RoundManager
