class_name ShyStalker
extends CharacterBody3D

enum AIState {
	PATROL,
	INVESTIGATE_NOISE,
	CHASE,
	STUNNED_SHY,
	RETREAT,
	BREACHING_DOOR,
}

const SPEED_PATROL: float = 2.6
const SPEED_INVESTIGATE: float = 4.0
const SPEED_CHASE: float = 6.5
const SPEED_RETREAT: float = 6.2

const BEAM_EXPOSURE_TRIGGER: float = 0.65
const STUN_DURATION: float = 0.6
const RETREAT_DURATION: float = 3.0
const INVESTIGATE_WAIT_DURATION: float = 2.5
const LAST_KNOWN_SEARCH_DURATION: float = 3.5
const LIGHT_ADAPT_WINDOW: float = 35.0
const LIGHT_ADAPT_STUN_THRESHOLD: int = 2
const LIGHT_ADAPT_DURATION: float = 14.0
const LIGHT_ADAPT_BEAM_SPEED_MULT: float = 0.55
const DOOR_BREACH_DURATION_CHASE: float = 2.5
const DOOR_BREACH_DURATION_PATROL: float = 0.85
const DOOR_BREACH_BANG_INTERVAL: float = 0.62
const DOOR_DETECT_RADIUS: float = 2.25

const DETECT_RANGE_DARK: float = 10.0
const DETECT_RANGE_LIT: float = 16.0
const CHASE_GIVEUP_RANGE: float = 19.0
const CHASE_LOST_LOS_TIMEOUT: float = 2.5
const FLASHLIGHT_NEAR_PLAYER_RADIUS: float = 4.5

const PERCEPTION_INTERVAL: float = 0.15
const REPATH_INTERVAL: float = 0.25
const STUCK_TIME_LIMIT: float = 2.0
const STUCK_MIN_DISTANCE: float = 0.35
const WAYPOINT_ARRIVE_DISTANCE: float = 1.0
const ATTACK_COOLDOWN_DURATION: float = 1.0
const TURN_SPEED: float = 8.0

@export var synced_position: Vector3 = Vector3.ZERO
@export var synced_rotation_y: float = 0.0
@export var current_state: int = AIState.PATROL:
	set(value):
		var prev := current_state
		current_state = value
		if is_node_ready() and prev != value:
			_on_state_changed_audio(prev, value)
@export var is_light_adapted: bool = false
@export var is_shielding_beam: bool = false

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var shift_speed_multiplier: float = 1.0

var _waypoints: Array[Vector3] = []
var _current_waypoint_index: int = 0
var _active_noise_priority: int = -1
var _active_noise_origin: Vector3 = Vector3.ZERO
var _investigate_arrived: bool = false
var _investigate_wait_timer: float = 0.0
var _investigate_target_duration: float = INVESTIGATE_WAIT_DURATION

var _chase_target_peer_id: int = 0
var _lost_los_timer: float = 0.0
var _last_seen_player_pos: Vector3 = Vector3.ZERO

var _beam_exposure_time: float = 0.0
var _recent_stun_times: Array[float] = []
var _light_adapt_timer: float = 0.0
var _elapsed_time: float = 0.0
var _state_timer: float = 0.0
var _retreat_source_pos: Vector3 = Vector3.ZERO

var _perception_timer: float = 0.0
var _repath_timer: float = 0.0
var _attack_cooldown: float = 0.0

var _stuck_timer: float = 0.0
var _stuck_check_pos: Vector3 = Vector3.ZERO
var _anim_time: float = 0.0
var _stun_shudder_time: float = 0.0
var _idle_audio_timer: float = 3.0
var _eye_material: StandardMaterial3D = null
var _breach_door: FacilityDoor = null
var _pre_breach_state: int = AIState.PATROL
var _pre_breach_state_timer: float = 0.0
var _breach_timer: float = 0.0
var _breach_duration: float = DOOR_BREACH_DURATION_CHASE
var _breach_bang_timer: float = 0.0

@onready var nav_agent: NavigationAgent3D = $NavigationAgent3D
@onready var hitbox_area: Area3D = $HitboxArea3D
@onready var visual_pivot: Node3D = $VisualPivot
@onready var model_root: Node3D = get_node_or_null("VisualPivot/ModelRoot") as Node3D
@onready var spine_pivot: Node3D = get_node_or_null("VisualPivot/ModelRoot/SpinePivot") as Node3D
@onready var left_leg_pivot: Node3D = get_node_or_null("VisualPivot/ModelRoot/LeftLegPivot") as Node3D
@onready var right_leg_pivot: Node3D = get_node_or_null("VisualPivot/ModelRoot/RightLegPivot") as Node3D
@onready var left_arm_pivot: Node3D = get_node_or_null("VisualPivot/ModelRoot/SpinePivot/LeftArmPivot") as Node3D
@onready var right_arm_pivot: Node3D = get_node_or_null("VisualPivot/ModelRoot/SpinePivot/RightArmPivot") as Node3D
@onready var left_forearm_pivot: Node3D = get_node_or_null("VisualPivot/ModelRoot/SpinePivot/LeftArmPivot/ForearmPivot") as Node3D
@onready var right_forearm_pivot: Node3D = get_node_or_null("VisualPivot/ModelRoot/SpinePivot/RightArmPivot/ForearmPivot") as Node3D
@onready var head_pivot: Node3D = get_node_or_null("VisualPivot/ModelRoot/SpinePivot/HeadPivot") as Node3D
@onready var eye_left: MeshInstance3D = get_node_or_null("VisualPivot/ModelRoot/SpinePivot/HeadPivot/EyeLeft") as MeshInstance3D
@onready var eye_right: MeshInstance3D = get_node_or_null("VisualPivot/ModelRoot/SpinePivot/HeadPivot/EyeRight") as MeshInstance3D


func _enter_tree() -> void:
	set_multiplayer_authority(1)


func _ready() -> void:
	_setup_eye_material()
	_cache_waypoints()

	if not multiplayer.has_multiplayer_peer() or multiplayer.is_server():
		synced_position = global_position
		synced_rotation_y = rotation.y
	else:
		if synced_position != Vector3.ZERO:
			global_position = synced_position
		rotation.y = synced_rotation_y

	if hitbox_area and not hitbox_area.body_entered.is_connected(_on_hitbox_body_entered):
		hitbox_area.body_entered.connect(_on_hitbox_body_entered)

	var is_server_side := not multiplayer.has_multiplayer_peer() or multiplayer.is_server()
	if is_server_side:
		var round_mgr := _get_round_manager()
		if round_mgr != null and not round_mgr.noise_emitted.is_connected(_on_noise_emitted):
			round_mgr.noise_emitted.connect(_on_noise_emitted)
		change_state(AIState.PATROL)
	else:
		_apply_visuals(0.0)


func _setup_eye_material() -> void:
	if eye_left == null or eye_right == null:
		return
	var base_mat := eye_left.get_active_material(0)
	if base_mat is StandardMaterial3D:
		_eye_material = base_mat.duplicate() as StandardMaterial3D
	else:
		_eye_material = StandardMaterial3D.new()
		_eye_material.albedo_color = Color(0.95, 0.28, 0.22, 1.0)
		_eye_material.emission_enabled = true
		_eye_material.emission = Color(0.95, 0.24, 0.18, 1.0)
		_eye_material.emission_energy_multiplier = 1.4
	eye_left.material_override = _eye_material
	eye_right.material_override = _eye_material


func _cache_waypoints() -> void:
	_waypoints.clear()
	var wp_root := get_node_or_null("/root/Level/Environment/FacilityMap/Markers/EnemyPatrolWaypoints")
	if wp_root == null:
		return
	for child in wp_root.get_children():
		if child is Marker3D:
			var m := child as Marker3D
			var pos := m.global_position if m.is_inside_tree() else m.position
			_waypoints.append(pos)


func get_head_global_position() -> Vector3:
	if head_pivot != null:
		return head_pivot.global_position
	return global_position + Vector3(0.0, 1.95, 0.0)


func reset_for_new_round(spawn_pos: Vector3, speed_mult: float = 1.0) -> void:
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		return
	shift_speed_multiplier = maxf(0.5, speed_mult)
	_cache_waypoints()
	global_position = spawn_pos
	velocity = Vector3.ZERO
	rotation.y = 0.0
	_active_noise_priority = -1
	_active_noise_origin = Vector3.ZERO
	_investigate_arrived = false
	_investigate_wait_timer = 0.0
	_investigate_target_duration = INVESTIGATE_WAIT_DURATION
	_chase_target_peer_id = 0
	_lost_los_timer = 0.0
	_last_seen_player_pos = spawn_pos
	_beam_exposure_time = 0.0
	is_light_adapted = false
	is_shielding_beam = false
	_recent_stun_times.clear()
	_light_adapt_timer = 0.0
	_elapsed_time = 0.0
	_state_timer = 0.0
	_perception_timer = 0.0
	_repath_timer = 0.0
	_attack_cooldown = 0.0
	_stuck_timer = 0.0
	_stuck_check_pos = spawn_pos
	_breach_door = null
	_pre_breach_state = AIState.PATROL
	_breach_timer = 0.0
	_breach_bang_timer = 0.0
	synced_position = spawn_pos
	synced_rotation_y = 0.0
	change_state(AIState.PATROL)
	_pick_next_patrol_waypoint()


func change_state(new_state: int) -> void:
	current_state = new_state
	_state_timer = 0.0
	_stuck_timer = 0.0
	_stuck_check_pos = global_position
	_repath_timer = 0.0

	match new_state:
		AIState.PATROL:
			_investigate_arrived = false
			_investigate_wait_timer = 0.0
			_active_noise_priority = -1
			_chase_target_peer_id = 0
			_lost_los_timer = 0.0
			_pick_next_patrol_waypoint()
		AIState.INVESTIGATE_NOISE:
			_investigate_arrived = false
			_investigate_wait_timer = 0.0
			_set_nav_target(_active_noise_origin)
		AIState.CHASE:
			_lost_los_timer = 0.0
			_active_noise_priority = -1
			var chase_target := _get_player_by_id(_chase_target_peer_id)
			if chase_target != null:
				_last_seen_player_pos = chase_target.global_position
		AIState.STUNNED_SHY:
			velocity.x = 0.0
			velocity.z = 0.0
			_beam_exposure_time = 0.0
			_chase_target_peer_id = 0
			_active_noise_priority = -1
		AIState.RETREAT:
			_beam_exposure_time = 0.0
			var flee_target := _get_farthest_waypoint(_retreat_source_pos)
			_set_nav_target(flee_target)
		AIState.BREACHING_DOOR:
			velocity.x = 0.0
			velocity.z = 0.0
			_breach_timer = 0.0
			_breach_bang_timer = 0.0

	_apply_visuals(0.0)


func _physics_process(delta: float) -> void:
	var is_server_side := not multiplayer.has_multiplayer_peer() or multiplayer.is_server()
	if not is_server_side:
		return

	var round_mgr := _get_round_manager()
	if round_mgr != null and round_mgr.round_state != RoundManager.RoundState.PLAYING:
		velocity.x = 0.0
		velocity.z = 0.0
		_apply_gravity(delta)
		move_and_slide()
		_sync_transform()
		return

	_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	_state_timer += delta
	_elapsed_time += delta

	if is_light_adapted and current_state != AIState.STUNNED_SHY and current_state != AIState.RETREAT:
		_light_adapt_timer = maxf(0.0, _light_adapt_timer - delta)
		if _light_adapt_timer <= 0.0:
			is_light_adapted = false
			is_shielding_beam = false

	# Light counterplay checked every physics tick while vulnerable.
	if current_state != AIState.STUNNED_SHY and current_state != AIState.RETREAT:
		if _is_exposed_to_flashlight():
			if is_light_adapted:
				is_shielding_beam = true
				_beam_exposure_time = 0.0
			else:
				is_shielding_beam = false
				_beam_exposure_time += delta
				if _beam_exposure_time >= BEAM_EXPOSURE_TRIGGER:
					_record_normal_stun()
					var fl := _get_shared_flashlight()
					_retreat_source_pos = fl.global_position if fl != null else global_position
					change_state(AIState.STUNNED_SHY)
					_sync_transform()
					return
		else:
			is_shielding_beam = false
			_beam_exposure_time = 0.0

	match current_state:
		AIState.PATROL:
			_tick_patrol(delta)
		AIState.INVESTIGATE_NOISE:
			_tick_investigate_noise(delta)
		AIState.CHASE:
			_tick_chase(delta)
		AIState.STUNNED_SHY:
			_tick_stunned(delta)
		AIState.RETREAT:
			_tick_retreat(delta)
		AIState.BREACHING_DOOR:
			_tick_breaching_door(delta)

	_apply_safe_zone_guard()
	_apply_gravity(delta)
	move_and_slide()
	_check_hitbox_overlaps()
	_sync_transform()


func _process(delta: float) -> void:
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		var t := minf(1.0, delta * 18.0)
		global_position = global_position.lerp(synced_position, t)
		rotation.y = lerp_angle(rotation.y, synced_rotation_y, t)

	_apply_visuals(delta)
	_tick_idle_audio(delta)


func _on_state_changed_audio(prev_state: int, new_state: int) -> void:
	if AudioManager == null:
		return
	var rm := _get_round_manager()
	if rm != null and rm.round_state != RoundManager.RoundState.PLAYING:
		return
	if new_state == AIState.CHASE:
		AudioManager.play_sfx_3d(&"sfx_stalker_alert", global_position, 28.0, 0.05, 1.0)
		AudioManager.play_bgm(&"bgm_chase", 0.6)
	elif prev_state == AIState.CHASE and new_state != AIState.BREACHING_DOOR:
		AudioManager.play_bgm(&"bgm_facility", 0.8)
	elif prev_state == AIState.BREACHING_DOOR and new_state != AIState.CHASE and AudioManager.current_bgm == &"bgm_chase":
		AudioManager.play_bgm(&"bgm_facility", 0.8)
	if new_state == AIState.STUNNED_SHY:
		AudioManager.play_sfx_3d(&"sfx_stalker_shy_screech", global_position, 26.0, 0.06, 1.5)


func _tick_idle_audio(delta: float) -> void:
	if AudioManager == null:
		return
	if current_state != AIState.PATROL and current_state != AIState.INVESTIGATE_NOISE and current_state != AIState.CHASE:
		return
	var rm := _get_round_manager()
	if rm == null or rm.round_state != RoundManager.RoundState.PLAYING:
		return
	_idle_audio_timer -= delta
	if _idle_audio_timer <= 0.0:
		_idle_audio_timer = randf_range(3.2, 5.2)
		AudioManager.play_sfx_3d(&"sfx_stalker_idle", global_position, 18.0, 0.08, -2.5)


func _tick_patrol(delta: float) -> void:
	_perception_timer -= delta
	if _perception_timer <= 0.0:
		_perception_timer = PERCEPTION_INTERVAL
		var target := _find_detectable_player()
		if target != null:
			_chase_target_peer_id = str(target.name).to_int()
			change_state(AIState.CHASE)
			return

	if _waypoints.is_empty():
		velocity.x = 0.0
		velocity.z = 0.0
		return

	var goal := _waypoints[_current_waypoint_index % _waypoints.size()]
	if _horizontal_distance(global_position, goal) <= WAYPOINT_ARRIVE_DISTANCE and absf(global_position.y - goal.y) <= 1.6:
		_pick_next_patrol_waypoint()
		goal = _waypoints[_current_waypoint_index % _waypoints.size()]

	_steer_toward_nav(SPEED_PATROL * shift_speed_multiplier, delta)
	if _check_blocking_door():
		return
	_check_stuck(delta, true)


func _tick_investigate_noise(delta: float) -> void:
	_perception_timer -= delta
	if _perception_timer <= 0.0:
		_perception_timer = PERCEPTION_INTERVAL
		var target := _find_detectable_player()
		if target != null:
			_chase_target_peer_id = str(target.name).to_int()
			change_state(AIState.CHASE)
			return

	if not _investigate_arrived:
		if _horizontal_distance(global_position, _active_noise_origin) <= WAYPOINT_ARRIVE_DISTANCE + 0.35 and absf(global_position.y - _active_noise_origin.y) <= 1.6:
			_investigate_arrived = true
			_investigate_wait_timer = 0.0
			velocity.x = 0.0
			velocity.z = 0.0
		else:
			_steer_toward_nav(SPEED_INVESTIGATE * shift_speed_multiplier, delta)
			if _check_blocking_door():
				return
			if _check_stuck(delta, false):
				_investigate_arrived = true
				_investigate_wait_timer = 0.0
				velocity.x = 0.0
				velocity.z = 0.0
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		_investigate_wait_timer += delta
		rotation.y += sin(_investigate_wait_timer * 2.8) * delta * 1.4
		if _investigate_wait_timer >= _investigate_target_duration:
			change_state(AIState.PATROL)


func _tick_chase(delta: float) -> void:
	var target := _get_player_by_id(_chase_target_peer_id)
	var round_mgr := _get_round_manager()
	if target == null or target.is_downed:
		change_state(AIState.PATROL)
		return
	if round_mgr != null and round_mgr.is_position_in_safe_zone(target.global_position):
		change_state(AIState.PATROL)
		return

	if target.is_hiding:
		if _is_player_hidden_safely(target):
			change_state(AIState.PATROL)
			return
		var locker := round_mgr.get_locker_by_id(target.hiding_locker_id) if round_mgr != null else null
		if locker == null:
			change_state(AIState.PATROL)
			return
		var exit_pos := locker.get_exit_position()
		_repath_timer -= delta
		if _repath_timer <= 0.0:
			_repath_timer = REPATH_INTERVAL
			_set_nav_target(exit_pos)
		_steer_toward_nav(SPEED_CHASE * shift_speed_multiplier, delta)
		if _check_blocking_door():
			return
		if _horizontal_distance(global_position, exit_pos) <= 1.65:
			locker.force_release_peer(_chase_target_peer_id, true)
			_attack_cooldown = 0.0
			_try_attack_player(target)
		return

	var dist := global_position.distance_to(target.global_position)
	if dist > CHASE_GIVEUP_RANGE:
		change_state(AIState.PATROL)
		return

	if _has_line_of_sight(target):
		_lost_los_timer = 0.0
		_last_seen_player_pos = target.global_position
	else:
		_lost_los_timer += delta
		if _lost_los_timer >= CHASE_LOST_LOS_TIMEOUT:
			_active_noise_origin = _last_seen_player_pos if _last_seen_player_pos != Vector3.ZERO else target.global_position
			_active_noise_priority = 2
			_investigate_target_duration = LAST_KNOWN_SEARCH_DURATION
			_chase_target_peer_id = 0
			change_state(AIState.INVESTIGATE_NOISE)
			return

	_repath_timer -= delta
	if _repath_timer <= 0.0:
		_repath_timer = REPATH_INTERVAL
		_set_nav_target(target.global_position)

	_steer_toward_nav(SPEED_CHASE * shift_speed_multiplier, delta)
	if _check_blocking_door():
		return
	_check_stuck(delta, true)


func _tick_stunned(_delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	if _state_timer >= STUN_DURATION:
		change_state(AIState.RETREAT)


func _tick_retreat(delta: float) -> void:
	if _state_timer >= RETREAT_DURATION:
		change_state(AIState.PATROL)
		return
	_steer_toward_nav(SPEED_RETREAT * shift_speed_multiplier, delta)
	_check_blocking_door()


func _tick_breaching_door(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	if _breach_door == null or not is_instance_valid(_breach_door) or _breach_door.is_open:
		_resume_after_breach()
		return
	if _breach_door.is_locked:
		_breach_door = null
		change_state(AIState.PATROL)
		return

	var to_door := Vector3(_breach_door.global_position.x - global_position.x, 0.0, _breach_door.global_position.z - global_position.z)
	if to_door.length_squared() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(-to_door.x, -to_door.z), minf(1.0, delta * TURN_SPEED))

	if _breach_bang_timer <= 0.0:
		_breach_door.trigger_breach_bang()
		_breach_bang_timer = DOOR_BREACH_BANG_INTERVAL
	else:
		_breach_bang_timer -= delta

	_breach_timer += delta
	if _breach_timer >= _breach_duration:
		_breach_door.force_open_by_breach()
		_resume_after_breach()


func _resume_after_breach() -> void:
	var resume := _pre_breach_state
	_breach_door = null
	_stuck_timer = 0.0
	_stuck_check_pos = global_position
	if resume == AIState.CHASE and _chase_target_peer_id > 0:
		current_state = AIState.CHASE
		_state_timer = 0.0
		_lost_los_timer = 0.0
		_repath_timer = 0.0
		_apply_visuals(0.0)
	elif resume == AIState.INVESTIGATE_NOISE:
		current_state = AIState.INVESTIGATE_NOISE
		_state_timer = 0.0
		_set_nav_target(_active_noise_origin)
		_apply_visuals(0.0)
	elif resume == AIState.RETREAT:
		current_state = AIState.RETREAT
		_state_timer = _pre_breach_state_timer + _breach_timer
		_apply_visuals(0.0)
	else:
		change_state(AIState.PATROL)


func _check_blocking_door() -> bool:
	var doors_root := get_node_or_null("/root/Level/Environment/FacilityMap/Markers/Interactables/Doors")
	if doors_root == null:
		return false
	var move_dir := Vector3(velocity.x, 0.0, velocity.z)
	if move_dir.length_squared() < 0.04 and nav_agent != null:
		var next_p := nav_agent.get_next_path_position()
		move_dir = Vector3(next_p.x - global_position.x, 0.0, next_p.z - global_position.z)
	if move_dir.length_squared() < 0.01:
		return false
	move_dir = move_dir.normalized()

	for child in doors_root.get_children():
		if not (child is FacilityDoor):
			continue
		var door := child as FacilityDoor
		if door.is_open:
			continue
		if absf(door.global_position.y - global_position.y) > 1.8:
			continue
		var to_door := Vector3(door.global_position.x - global_position.x, 0.0, door.global_position.z - global_position.z)
		var dist := to_door.length()
		if dist > DOOR_DETECT_RADIUS or dist < 0.05:
			continue
		if move_dir.dot(to_door / dist) < 0.05:
			continue
		if door.is_locked:
			if current_state == AIState.PATROL:
				_pick_next_patrol_waypoint()
			else:
				change_state(AIState.PATROL)
			return true
		_pre_breach_state = current_state
		_pre_breach_state_timer = _state_timer
		_breach_door = door
		_breach_duration = DOOR_BREACH_DURATION_CHASE if current_state == AIState.CHASE else DOOR_BREACH_DURATION_PATROL
		change_state(AIState.BREACHING_DOOR)
		return true
	return false


func _is_player_hidden_safely(p: Character) -> bool:
	if p == null or not p.is_hiding:
		return false
	var rm := _get_round_manager()
	var locker := rm.get_locker_by_id(p.hiding_locker_id) if rm != null else null
	if locker != null and locker.entered_seen_by_enemy:
		return false
	var fl := _get_shared_flashlight()
	var p_id := str(p.name).to_int()
	if fl != null and fl.holder_peer_id == p_id and fl.is_on and fl.battery > 0.0:
		return false
	return true


func _steer_toward_nav(speed: float, delta: float) -> void:
	if nav_agent == null:
		velocity.x = 0.0
		velocity.z = 0.0
		return

	var nav_map := nav_agent.get_navigation_map()
	if NavigationServer3D.map_get_iteration_id(nav_map) == 0:
		velocity.x = 0.0
		velocity.z = 0.0
		return

	var next_pos := nav_agent.get_next_path_position()
	var dir := Vector3(next_pos.x - global_position.x, 0.0, next_pos.z - global_position.z)
	if dir.length_squared() < 0.01:
		velocity.x = 0.0
		velocity.z = 0.0
		return

	var eff_speed := speed * (LIGHT_ADAPT_BEAM_SPEED_MULT if (is_light_adapted and is_shielding_beam) else 1.0)
	var norm_dir := dir.normalized()
	velocity.x = norm_dir.x * eff_speed
	velocity.z = norm_dir.z * eff_speed
	var target_yaw := atan2(-norm_dir.x, -norm_dir.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, minf(1.0, delta * TURN_SPEED))


func _apply_safe_zone_guard() -> void:
	if global_position.y < 3.5 and global_position.z > 11.6 and absf(global_position.x) < 4.2:
		if velocity.z > 0.0:
			velocity.z = -SPEED_PATROL
		global_position.z = minf(global_position.z, 11.6)


func _apply_gravity(delta: float) -> void:
	if is_on_floor():
		velocity.y = 0.0
		return
	velocity.y -= gravity * delta


func _check_stuck(delta: float, repath_on_stuck: bool) -> bool:
	_stuck_timer += delta
	if _stuck_timer < STUCK_TIME_LIMIT:
		return false
	var moved := _horizontal_distance(global_position, _stuck_check_pos)
	_stuck_timer = 0.0
	_stuck_check_pos = global_position
	if moved < STUCK_MIN_DISTANCE:
		if repath_on_stuck and current_state == AIState.PATROL:
			_pick_next_patrol_waypoint()
		elif repath_on_stuck and current_state == AIState.CHASE:
			change_state(AIState.PATROL)
		return true
	return false


func _on_noise_emitted(origin: Vector3, radius: float, priority: int) -> void:
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		return
	var round_mgr := _get_round_manager()
	if round_mgr != null:
		if round_mgr.round_state != RoundManager.RoundState.PLAYING:
			return
		if round_mgr.is_position_in_safe_zone(origin):
			return
	if current_state == AIState.CHASE or current_state == AIState.STUNNED_SHY or current_state == AIState.RETREAT or current_state == AIState.BREACHING_DOOR:
		return
	if global_position.distance_to(origin) > radius:
		return
	if current_state == AIState.INVESTIGATE_NOISE and priority < _active_noise_priority:
		return

	_active_noise_priority = priority
	_active_noise_origin = origin
	_investigate_target_duration = INVESTIGATE_WAIT_DURATION
	change_state(AIState.INVESTIGATE_NOISE)


func _record_normal_stun() -> void:
	var cutoff := _elapsed_time - LIGHT_ADAPT_WINDOW
	var kept: Array[float] = []
	for t in _recent_stun_times:
		if t >= cutoff:
			kept.append(t)
	kept.append(_elapsed_time)
	_recent_stun_times = kept
	if _recent_stun_times.size() >= LIGHT_ADAPT_STUN_THRESHOLD:
		is_light_adapted = true
		_light_adapt_timer = LIGHT_ADAPT_DURATION
		_recent_stun_times.clear()


func force_overcharge_stun(source_pos: Vector3) -> void:
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		return
	_retreat_source_pos = source_pos
	is_shielding_beam = false
	_breach_door = null
	change_state(AIState.STUNNED_SHY)
	_sync_transform()


func _is_exposed_to_flashlight() -> bool:
	var fl := _get_shared_flashlight()
	if fl == null:
		return false
	return fl.is_point_in_beam(get_head_global_position(), [get_rid()])


func _find_detectable_player() -> Character:
	var players_container := get_node_or_null("/root/Level/PlayersContainer")
	if players_container == null:
		return null
	var round_mgr := _get_round_manager()
	var fl := _get_shared_flashlight()
	var best_player: Character = null
	var best_dist: float = INF

	for child in players_container.get_children():
		var p := child as Character
		if p == null or p.is_downed:
			continue
		if round_mgr != null and round_mgr.is_position_in_safe_zone(p.global_position):
			continue
		if p.is_hiding:
			if _is_player_hidden_safely(p):
				continue
			var locker := round_mgr.get_locker_by_id(p.hiding_locker_id) if round_mgr != null else null
			var check_pos := locker.get_exit_position() if locker != null else p.global_position
			var h_dist := global_position.distance_to(check_pos)
			if h_dist <= DETECT_RANGE_LIT and h_dist < best_dist and _has_los_to_point(check_pos + Vector3(0.0, 1.35, 0.0), p.get_rid()):
				best_dist = h_dist
				best_player = p
			continue
		var dist := global_position.distance_to(p.global_position)
		var detect_range := DETECT_RANGE_DARK
		if fl != null and fl.is_on and fl.battery > 0.0:
			var p_id := str(p.name).to_int()
			var fl_near := fl.holder_peer_id == p_id or fl.global_position.distance_to(p.global_position) <= FLASHLIGHT_NEAR_PLAYER_RADIUS
			if fl_near and not fl.is_point_in_beam(get_head_global_position(), [get_rid()]):
				detect_range = DETECT_RANGE_LIT
		if dist > detect_range or dist >= best_dist:
			continue
		if _has_line_of_sight(p):
			best_dist = dist
			best_player = p

	return best_player


func _has_los_to_point(target_pos: Vector3, extra_exclude_rid: RID = RID()) -> bool:
	var space := get_world_3d().direct_space_state
	if space == null:
		return false
	var excludes: Array[RID] = [get_rid()]
	if extra_exclude_rid.is_valid():
		excludes.append(extra_exclude_rid)
	var query := PhysicsRayQueryParameters3D.create(get_head_global_position(), target_pos)
	query.collision_mask = 2
	query.collide_with_areas = false
	query.exclude = excludes
	return space.intersect_ray(query).is_empty()


func _has_line_of_sight(player: Character) -> bool:
	var space := get_world_3d().direct_space_state
	if space == null:
		return false
	var origin := get_head_global_position()
	var excludes: Array[RID] = [get_rid(), player.get_rid()]
	for height_offset in [1.35, 1.65]:
		var target_pos := player.global_position + Vector3(0.0, height_offset, 0.0)
		var query := PhysicsRayQueryParameters3D.create(origin, target_pos)
		query.collision_mask = 2
		query.collide_with_areas = false
		query.exclude = excludes
		if space.intersect_ray(query).is_empty():
			return true
	return false


func _on_hitbox_body_entered(body: Node3D) -> void:
	if body is Character:
		call_deferred("_try_attack_player", body as Character)


func _check_hitbox_overlaps() -> void:
	if hitbox_area == null or _attack_cooldown > 0.0:
		return
	if current_state == AIState.STUNNED_SHY or current_state == AIState.RETREAT:
		return
	for body in hitbox_area.get_overlapping_bodies():
		if body is Character:
			_try_attack_player(body as Character)
			if _attack_cooldown > 0.0:
				return


func _try_attack_player(player: Character) -> void:
	var is_server_side := not multiplayer.has_multiplayer_peer() or multiplayer.is_server()
	if not is_server_side or _attack_cooldown > 0.0:
		return
	if current_state == AIState.STUNNED_SHY or current_state == AIState.RETREAT:
		return
	if player == null or player.is_downed:
		return
	if _is_player_hidden_safely(player):
		return
	var round_mgr := _get_round_manager()
	if round_mgr == null or round_mgr.round_state != RoundManager.RoundState.PLAYING:
		return
	if round_mgr.is_position_in_safe_zone(player.global_position):
		return

	_attack_cooldown = ATTACK_COOLDOWN_DURATION
	var peer_id := str(player.name).to_int()
	round_mgr.handle_player_hit_by_enemy(peer_id)

	if round_mgr.round_state == RoundManager.RoundState.PLAYING:
		_retreat_source_pos = player.global_position
		_chase_target_peer_id = 0
		change_state(AIState.PATROL)
		var away := _get_farthest_waypoint(player.global_position)
		_set_nav_target(away)


func _pick_next_patrol_waypoint() -> void:
	if _waypoints.is_empty():
		return
	if _waypoints.size() == 1:
		_current_waypoint_index = 0
		_set_nav_target(_waypoints[0])
		return
	var next_idx := (_current_waypoint_index + 1 + randi() % (_waypoints.size() - 1)) % _waypoints.size()
	_current_waypoint_index = next_idx
	_set_nav_target(_waypoints[next_idx])


func _get_farthest_waypoint(from_pos: Vector3) -> Vector3:
	if _waypoints.is_empty():
		return Vector3(0.0, 0.1, -16.0)
	var best_pos := _waypoints[0]
	var best_dist := -1.0
	for wp in _waypoints:
		var d := from_pos.distance_to(wp)
		if d > best_dist:
			best_dist = d
			best_pos = wp
	return best_pos


func _set_nav_target(pos: Vector3) -> void:
	if nav_agent != null:
		nav_agent.target_position = pos


func _sync_transform() -> void:
	synced_position = global_position
	synced_rotation_y = rotation.y


func _apply_visuals(delta: float) -> void:
	var target_l_arm := Vector3.ZERO
	var target_r_arm := Vector3.ZERO
	var target_l_forearm := Vector3(12.0, 0.0, 0.0)
	var target_r_forearm := Vector3(12.0, 0.0, 0.0)
	var target_l_leg := Vector3.ZERO
	var target_r_leg := Vector3.ZERO
	var target_spine_rot := Vector3(12.0, 0.0, 0.0)
	var target_head_rot := Vector3(-12.0, 0.0, 0.0)
	var target_root_pos := Vector3.ZERO
	var eyes_visible := true
	var eye_energy := 1.3

	match current_state:
		AIState.STUNNED_SHY:
			_stun_shudder_time += delta
			var shudder_x := sin(_stun_shudder_time * 42.0) * 0.024
			target_root_pos = Vector3(shudder_x, -0.05, 0.16)
			target_spine_rot = Vector3(-10.0, 0.0, 0.0)
			target_l_arm = Vector3(145.0, 0.0, 24.0)
			target_r_arm = Vector3(145.0, 0.0, -24.0)
			target_l_forearm = Vector3(55.0, 0.0, 28.0)
			target_r_forearm = Vector3(55.0, 0.0, -28.0)
			target_head_rot = Vector3(-28.0, 0.0, 0.0)
			eyes_visible = false
			eye_energy = 0.0
		AIState.RETREAT:
			_anim_time += delta * 11.0
			var stride := sin(_anim_time)
			target_root_pos = Vector3(0.0, absf(stride) * 0.07, 0.04)
			target_spine_rot = Vector3(18.0, 0.0, stride * 4.5)
			target_l_leg = Vector3(stride * 34.0, 0.0, 0.0)
			target_r_leg = Vector3(-stride * 34.0, 0.0, 0.0)
			target_l_arm = Vector3(82.0 + stride * 12.0, 0.0, -16.0)
			target_r_arm = Vector3(82.0 - stride * 12.0, 0.0, 16.0)
			target_l_forearm = Vector3(38.0, 0.0, 10.0)
			target_r_forearm = Vector3(38.0, 0.0, -10.0)
			target_head_rot = Vector3(-20.0, 0.0, 0.0)
			eye_energy = 0.35
		AIState.CHASE:
			_anim_time += delta * 9.0
			var stride := sin(_anim_time)
			target_root_pos = Vector3(0.0, absf(stride) * 0.06, 0.0)
			target_spine_rot = Vector3(19.0, 0.0, stride * 4.0)
			target_l_leg = Vector3(stride * 28.0, 0.0, 0.0)
			target_r_leg = Vector3(-stride * 28.0, 0.0, 0.0)
			target_l_arm = Vector3(48.0 + stride * 18.0, 0.0, -6.0)
			target_r_arm = Vector3(48.0 - stride * 18.0, 0.0, 6.0)
			target_l_forearm = Vector3(28.0 + absf(stride) * 10.0, 0.0, 0.0)
			target_r_forearm = Vector3(28.0 + absf(stride) * 10.0, 0.0, 0.0)
			target_head_rot = Vector3(-6.0, 0.0, 0.0)
			eye_energy = 2.0
		AIState.BREACHING_DOOR:
			_anim_time += delta * 14.0
			var slam := absf(sin(_anim_time))
			target_root_pos = Vector3(0.0, 0.03 * slam, -0.14 * slam)
			target_spine_rot = Vector3(22.0 + 10.0 * slam, 0.0, sin(_anim_time * 0.5) * 4.0)
			target_l_arm = Vector3(88.0 + 25.0 * slam, 0.0, -10.0)
			target_r_arm = Vector3(88.0 + 25.0 * slam, 0.0, 10.0)
			target_l_forearm = Vector3(32.0, 0.0, 0.0)
			target_r_forearm = Vector3(32.0, 0.0, 0.0)
			target_head_rot = Vector3(-14.0, 0.0, 0.0)
			eye_energy = 2.4
		_:
			var speed_mult := 5.8 if current_state == AIState.INVESTIGATE_NOISE else 3.8
			_anim_time += delta * speed_mult
			var stride := sin(_anim_time)
			target_root_pos = Vector3(0.0, absf(stride) * 0.035, 0.0)
			target_spine_rot = Vector3(12.0, 0.0, stride * 2.5)
			target_l_leg = Vector3(stride * 18.0, 0.0, 0.0)
			target_r_leg = Vector3(-stride * 18.0, 0.0, 0.0)
			target_l_arm = Vector3(stride * 14.0, 0.0, -5.0)
			target_r_arm = Vector3(-stride * 14.0, 0.0, 5.0)
			target_l_forearm = Vector3(16.0, 0.0, 0.0)
			target_r_forearm = Vector3(16.0, 0.0, 0.0)
			target_head_rot = Vector3(-12.0, 0.0, 0.0)
			eye_energy = 1.3

	if is_shielding_beam and current_state != AIState.STUNNED_SHY and current_state != AIState.RETREAT:
		target_l_arm = Vector3(115.0, 0.0, 18.0)
		target_l_forearm = Vector3(45.0, 0.0, 20.0)
		eye_energy = 2.6

	var blend := 1.0 if delta <= 0.0 else minf(1.0, delta * 10.0)
	if model_root:
		model_root.position = model_root.position.lerp(target_root_pos, blend)
	if spine_pivot:
		spine_pivot.rotation_degrees = spine_pivot.rotation_degrees.lerp(target_spine_rot, blend)
	if left_leg_pivot:
		left_leg_pivot.rotation_degrees = left_leg_pivot.rotation_degrees.lerp(target_l_leg, blend)
	if right_leg_pivot:
		right_leg_pivot.rotation_degrees = right_leg_pivot.rotation_degrees.lerp(target_r_leg, blend)
	if left_arm_pivot:
		left_arm_pivot.rotation_degrees = left_arm_pivot.rotation_degrees.lerp(target_l_arm, blend)
	if right_arm_pivot:
		right_arm_pivot.rotation_degrees = right_arm_pivot.rotation_degrees.lerp(target_r_arm, blend)
	if left_forearm_pivot:
		left_forearm_pivot.rotation_degrees = left_forearm_pivot.rotation_degrees.lerp(target_l_forearm, blend)
	if right_forearm_pivot:
		right_forearm_pivot.rotation_degrees = right_forearm_pivot.rotation_degrees.lerp(target_r_forearm, blend)
	if head_pivot:
		head_pivot.rotation_degrees = head_pivot.rotation_degrees.lerp(target_head_rot, blend)
	if eye_left:
		eye_left.visible = eyes_visible
	if eye_right:
		eye_right.visible = eyes_visible
	if _eye_material:
		_eye_material.emission_enabled = eyes_visible and eye_energy > 0.01
		_eye_material.emission_energy_multiplier = eye_energy


func _horizontal_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _get_round_manager() -> RoundManager:
	return get_node_or_null("/root/Level/RoundManager") as RoundManager


func _get_shared_flashlight() -> SharedFlashlight:
	return get_node_or_null("/root/Level/Environment/ItemContainer/SharedFlashlight") as SharedFlashlight


func _get_player_by_id(peer_id: int) -> Character:
	var players_container := get_node_or_null("/root/Level/PlayersContainer")
	if players_container == null:
		return null
	return players_container.get_node_or_null(str(peer_id)) as Character
