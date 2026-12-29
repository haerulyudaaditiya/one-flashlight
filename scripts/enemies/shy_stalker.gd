class_name ShyStalker
extends CharacterBody3D

enum AIState {
	PATROL,
	INVESTIGATE_NOISE,
	CHASE,
	STUNNED_SHY,
	RETREAT,
	BREACHING_DOOR,
	ATTACK_WINDUP,
	ATTACK_RECOVERY,
}

const SPEED_PATROL: float = 2.1
const SPEED_INVESTIGATE: float = 3.5
const SPEED_CHASE: float = 5.2
const SPEED_RETREAT: float = 6.2
const ATTACK_WINDUP_RANGE: float = 2.4
const ATTACK_WINDUP_DURATION: float = 0.38
const ATTACK_LUNGE_DURATION: float = 0.22
const ATTACK_LUNGE_SPEED: float = 9.5
const ATTACK_HIT_RANGE: float = 2.35
const ATTACK_WHIFF_RECOVERY: float = 0.55
const ATTACK_HIT_RECOVERY_DURATION: float = 1.2
const ATTACK_RECOVERY_TURN_SPEED: float = 4.5
const HIT1_STAGGER_DURATION: float = 2.0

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

const DETECT_RANGE_DARK: float = 6.5
const DETECT_RANGE_LIT: float = 15.5
const CHASE_GIVEUP_RANGE: float = 19.0
const CHASE_LOST_LOS_TIMEOUT: float = 2.5
const FLASHLIGHT_NEAR_PLAYER_RADIUS: float = 4.5

const PERCEPTION_INTERVAL: float = 0.15
const REPATH_INTERVAL: float = 0.25
const STUCK_TIME_LIMIT: float = 2.0
const STUCK_MIN_DISTANCE: float = 0.35
const WAYPOINT_ARRIVE_DISTANCE: float = 1.0
const ATTACK_COOLDOWN_DURATION: float = 1.4
const TURN_SPEED: float = 8.0
const FOOTSTEP_INTERVAL_FAST: float = 0.42
const FOOTSTEP_INTERVAL_SLOW: float = 0.82
const FOOTSTEP_MAX_DISTANCE: float = 22.0
const FOOTSTEP_VOLUME_DB: float = 1.5
const FOOTSTEP_SHAKE_RANGE: float = 10.0
const BREAKER_WAKE_MIN_DIST: float = 14.0

const SUBJEK_PBR_MAT: StandardMaterial3D = preload("res://assets/characters/enemies/subjek_09/subjek_09_pbr.tres")
const SUBJEK_ANIM_LIB: AnimationLibrary = preload("res://assets/characters/enemies/subjek_09/subjek_09_anims.res")

@export var current_state: int = AIState.PATROL:
	set(value):
		var prev := current_state
		current_state = value
		if is_node_ready() and prev != value:
			_on_state_changed_audio(prev, value)
@export var is_light_adapted: bool = false
@export var is_shielding_beam: bool = false
@export var is_dormant: bool = false
var is_scripted_event: bool = false
var _dormant_check_timer: float = 0.0
var _scripted_anim_name: StringName = &"walk"
var _windup_timer: float = 0.0
var _windup_recovery_timer: float = 0.0
var _windup_resolved: bool = false
var _lunge_phase: int = 0
var _lunge_timer: float = 0.0
var _lunge_dir: Vector3 = Vector3.FORWARD
var _eye_glint_root: Node3D = null
var _eye_glint_mat: StandardMaterial3D = null

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var speed_multiplier: float = 1.0
var footstep_sounds_played: int = 0

var _waypoints: Array[Vector3] = []
var _waypoint_names: Array[String] = []
var _current_waypoint_index: int = 0
var _active_noise_priority: int = -1
var _active_noise_origin: Vector3 = Vector3.ZERO
var _investigate_arrived: bool = false
var _investigate_wait_timer: float = 0.0
var _investigate_target_duration: float = INVESTIGATE_WAIT_DURATION

var _chasing_player: bool = false
var _lost_los_timer: float = 0.0
var _last_seen_player_pos: Vector3 = Vector3.ZERO

var _beam_exposure_time: float = 0.0
var _recent_stun_times: Array[float] = []
var _light_adapt_timer: float = 0.0
var _elapsed_time: float = 0.0
var _state_timer: float = 0.0
var _retreat_duration: float = RETREAT_DURATION
var _retreat_source_pos: Vector3 = Vector3.ZERO
var _footstep_timer: float = 0.0

var _perception_timer: float = 0.0
var _repath_timer: float = 0.0
var _attack_cooldown: float = 0.0

var _stuck_timer: float = 0.0
var _stuck_check_pos: Vector3 = Vector3.ZERO
var _chase_stuck_count: int = 0
var _stun_shudder_time: float = 0.0
var _idle_audio_timer: float = 3.0
var _attack_anim_timer: float = 0.0
var _current_anim: StringName = &""
var _anim_player: AnimationPlayer = null
var _rig_skeleton: Skeleton3D = null
var _head_bone_marker: Node3D = null
var _rig_meshes: Array[MeshInstance3D] = []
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
@onready var subjek_rig: Node3D = get_node_or_null("VisualPivot/ModelRoot/Subjek09Rig") as Node3D
@onready var head_marker: Node3D = get_node_or_null("VisualPivot/ModelRoot/HeadMarker") as Node3D


func _ready() -> void:
	_setup_subjek09_rig()
	_cache_waypoints()

	if hitbox_area and not hitbox_area.body_entered.is_connected(_on_hitbox_body_entered):
		hitbox_area.body_entered.connect(_on_hitbox_body_entered)

	var round_mgr := _get_round_manager()
	if round_mgr != null and not round_mgr.noise_emitted.is_connected(_on_noise_emitted):
		round_mgr.noise_emitted.connect(_on_noise_emitted)
	change_state(AIState.PATROL)


func _setup_subjek09_rig() -> void:
	if subjek_rig == null:
		return
	_rig_meshes.clear()
	_collect_rig_nodes(subjek_rig)

	var pbr_mat := SUBJEK_PBR_MAT.duplicate() as StandardMaterial3D
	for m in _rig_meshes:
		m.material_override = pbr_mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	if _anim_player != null:
		if _anim_player.has_animation_library(&""):
			_anim_player.remove_animation_library(&"")
		_anim_player.add_animation_library(&"", SUBJEK_ANIM_LIB)
		_play_stalker_anim(&"idle", 0.0, 1.0, true)

	if _rig_skeleton != null:
		var head_idx := -1
		for i in range(_rig_skeleton.get_bone_count()):
			var bname := _rig_skeleton.get_bone_name(i)
			if bname == "mixamorig_Head" or (bname.ends_with("Head") and not ("End" in bname)):
				head_idx = i
				break
		if head_idx >= 0:
			var attach := BoneAttachment3D.new()
			attach.name = "HeadBoneAttach"
			attach.bone_name = _rig_skeleton.get_bone_name(head_idx)
			_rig_skeleton.add_child(attach)
			_head_bone_marker = Marker3D.new()
			_head_bone_marker.name = "HeadBoneMarker"
			attach.add_child(_head_bone_marker)

	if model_root != null and model_root.get_node_or_null("EyeGlintRoot") == null:
		_eye_glint_root = Node3D.new()
		_eye_glint_root.name = "EyeGlintRoot"
		model_root.add_child(_eye_glint_root)
		_eye_glint_mat = StandardMaterial3D.new()
		_eye_glint_mat.albedo_color = Color(1.0, 0.90, 0.75, 1.0)
		_eye_glint_mat.emission_enabled = true
		_eye_glint_mat.emission = Color(1.0, 0.82, 0.62, 1.0)
		_eye_glint_mat.emission_energy_multiplier = 2.4
		var eye_mesh := SphereMesh.new()
		eye_mesh.radius = 0.015
		eye_mesh.height = 0.03
		for pair in [["LeftEyeGlint", -0.042], ["RightEyeGlint", 0.042]]:
			var eye := MeshInstance3D.new()
			eye.name = str(pair[0])
			eye.mesh = eye_mesh
			eye.material_override = _eye_glint_mat
			eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			eye.position = Vector3(float(pair[1]), 0.02, -0.105)
			_eye_glint_root.add_child(eye)


func _collect_rig_nodes(node: Node) -> void:
	if node is MeshInstance3D:
		_rig_meshes.append(node as MeshInstance3D)
	elif node is AnimationPlayer and _anim_player == null:
		_anim_player = node as AnimationPlayer
	elif node is Skeleton3D and _rig_skeleton == null:
		_rig_skeleton = node as Skeleton3D
	for ch in node.get_children():
		_collect_rig_nodes(ch)


func _play_stalker_anim(anim_name: StringName, blend: float = 0.2, speed: float = 1.0, restart: bool = false) -> void:
	if _anim_player == null or not _anim_player.has_animation(anim_name):
		return
	if not restart and _current_anim == anim_name and _anim_player.is_playing():
		_anim_player.speed_scale = speed
		return
	_current_anim = anim_name
	_anim_player.speed_scale = speed
	_anim_player.play(anim_name, blend)


func _cache_waypoints() -> void:
	_waypoints.clear()
	_waypoint_names.clear()
	var wp_root := get_node_or_null("/root/Level/Environment/FacilityMap/Markers/EnemyPatrolWaypoints")
	if wp_root == null:
		return
	for child in wp_root.get_children():
		if child is Marker3D:
			var m := child as Marker3D
			var pos := m.global_position if m.is_inside_tree() else m.position
			_waypoints.append(pos)
			_waypoint_names.append(String(m.name))


func _is_quarantine_accessible(rm: RoundManager) -> bool:
	if rm != null and rm.has_quarantine_keycard:
		return true
	var doors_root := get_node_or_null("/root/Level/Environment/FacilityMap/Markers/Interactables/Doors")
	if doors_root != null:
		for dname: String in ["Door_LabB04", "Door_LabB04_West"]:
			var door := doors_root.get_node_or_null(dname)
			if door != null and not bool(door.get("is_locked")):
				return true
	return false


func _is_waypoint_accessible(wp: Vector3) -> bool:
	var wp_name := ""
	for i in range(_waypoints.size()):
		if _waypoints[i].distance_squared_to(wp) < 0.04:
			wp_name = _waypoint_names[i]
			break
	var rm := _get_round_manager()
	if wp_name != "":
		if wp_name.begins_with("WP_Security_") or wp_name.begins_with("WP_Decon_"):
			return rm != null and rm.security_keypad_unlocked
		if wp_name.begins_with("WP_Quarantine_"):
			return _is_quarantine_accessible(rm)
		return true
	if wp.z < -20.0:
		return _is_quarantine_accessible(rm)
	if wp.x < -2.0 and wp.z < -6.0 and wp.z >= -20.0:
		return rm != null and rm.security_keypad_unlocked
	if wp.x < -2.0 and wp.x > -10.5 and wp.z >= -6.0 and wp.z <= 2.0:
		return rm != null and rm.security_keypad_unlocked
	return true


func get_head_global_position() -> Vector3:
	if _head_bone_marker != null and _head_bone_marker.is_inside_tree():
		return _head_bone_marker.global_position
	if head_marker != null:
		return head_marker.global_position
	return global_position + Vector3(0.0, 1.72, 0.0)


func reset_for_new_round(spawn_pos: Vector3, speed_mult: float = 1.0, start_dormant: bool = false) -> void:
	speed_multiplier = maxf(0.5, speed_mult)
	is_dormant = start_dormant
	is_scripted_event = false
	_dormant_check_timer = 0.0
	_scripted_anim_name = &"walk"
	_windup_timer = 0.0
	_windup_recovery_timer = 0.0
	_windup_resolved = false
	_lunge_phase = 0
	_lunge_timer = 0.0
	_lunge_dir = Vector3.FORWARD
	_retreat_duration = RETREAT_DURATION
	_footstep_timer = 0.0
	footstep_sounds_played = 0
	_cache_waypoints()
	global_position = spawn_pos
	velocity = Vector3.ZERO
	rotation.y = 0.0
	_active_noise_priority = -1
	_active_noise_origin = Vector3.ZERO
	_investigate_arrived = false
	_investigate_wait_timer = 0.0
	_investigate_target_duration = INVESTIGATE_WAIT_DURATION
	_chasing_player = false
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
	_attack_anim_timer = 0.0
	_stuck_timer = 0.0
	_stuck_check_pos = spawn_pos
	_chase_stuck_count = 0
	_breach_door = null
	_pre_breach_state = AIState.PATROL
	_breach_timer = 0.0
	_breach_bang_timer = 0.0
	change_state(AIState.PATROL)
	_pick_next_patrol_waypoint()


func change_state(new_state: int) -> void:
	current_state = new_state
	_state_timer = 0.0
	_stuck_timer = 0.0
	_stuck_check_pos = global_position
	_chase_stuck_count = 0
	_repath_timer = 0.0

	match new_state:
		AIState.PATROL:
			_investigate_arrived = false
			_investigate_wait_timer = 0.0
			_active_noise_priority = -1
			_chasing_player = false
			_lost_los_timer = 0.0
			_pick_next_patrol_waypoint()
		AIState.INVESTIGATE_NOISE:
			_investigate_arrived = false
			_investigate_wait_timer = 0.0
			_set_nav_target(_active_noise_origin)
		AIState.CHASE:
			_chasing_player = true
			_lost_los_timer = 0.0
			_active_noise_priority = -1
			var chase_target := _get_local_player()
			if chase_target != null:
				_last_seen_player_pos = chase_target.global_position
		AIState.STUNNED_SHY:
			velocity.x = 0.0
			velocity.z = 0.0
			_beam_exposure_time = 0.0
			_chasing_player = false
			_active_noise_priority = -1
		AIState.RETREAT:
			_beam_exposure_time = 0.0
			_retreat_duration = RETREAT_DURATION
			var flee_target := _get_farthest_waypoint(_retreat_source_pos)
			_set_nav_target(flee_target)
		AIState.BREACHING_DOOR:
			velocity.x = 0.0
			velocity.z = 0.0
			_breach_timer = 0.0
			_breach_bang_timer = 0.0
		AIState.ATTACK_WINDUP:
			velocity.x = 0.0
			velocity.z = 0.0
			_windup_timer = 0.0
			_windup_recovery_timer = 0.0
			_windup_resolved = false
			_lunge_phase = 0
			_lunge_timer = 0.0
			_lunge_dir = -global_transform.basis.z.normalized()
			_play_stalker_anim(&"attack", 0.10, 0.85, true)
			if AudioManager != null:
				AudioManager.play_sfx_3d(&"sfx_stalker_alert", global_position, 22.0, 0.06, 0.5)
		AIState.ATTACK_RECOVERY:
			velocity.x = 0.0
			velocity.z = 0.0
			_chasing_player = true
			if AudioManager != null:
				AudioManager.play_sfx_3d(&"sfx_stalker_idle", global_position, 20.0, 0.08, 0.0)

	_apply_visuals(0.0)


func _physics_process(delta: float) -> void:
	var round_mgr := _get_round_manager()
	if round_mgr != null and round_mgr.round_state != RoundManager.RoundState.PLAYING:
		velocity.x = 0.0
		velocity.z = 0.0
		_apply_gravity(delta)
		move_and_slide()
		return

	if is_scripted_event:
		velocity = Vector3.ZERO
		return

	if is_dormant:
		velocity.x = 0.0
		velocity.z = 0.0
		_apply_gravity(delta)
		move_and_slide()
		_dormant_check_timer -= delta
		if _dormant_check_timer <= 0.0:
			_dormant_check_timer = PERCEPTION_INTERVAL
			_check_dormant_wakeup()
		return

	_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	_state_timer += delta
	_elapsed_time += delta

	if is_light_adapted and current_state != AIState.STUNNED_SHY and current_state != AIState.RETREAT:
		_light_adapt_timer = maxf(0.0, _light_adapt_timer - delta)
		if _light_adapt_timer <= 0.0:
			is_light_adapted = false
			is_shielding_beam = false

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
		AIState.ATTACK_WINDUP:
			_tick_attack_windup(delta)
		AIState.ATTACK_RECOVERY:
			_tick_attack_recovery(delta)

	_apply_safe_zone_guard()
	_apply_gravity(delta)
	move_and_slide()
	_check_hitbox_overlaps()


func _process(delta: float) -> void:
	_apply_visuals(delta)
	_tick_idle_audio(delta)
	_tick_footstep_audio(delta)


func _is_combat_state(state: int) -> bool:
	return (
		state == AIState.CHASE
		or state == AIState.BREACHING_DOOR
		or state == AIState.ATTACK_WINDUP
		or state == AIState.ATTACK_RECOVERY
	)


func _on_state_changed_audio(prev_state: int, new_state: int) -> void:
	if AudioManager == null:
		return
	var rm := _get_round_manager()
	if rm != null and rm.round_state != RoundManager.RoundState.PLAYING:
		return
	var allow_bgm := rm == null or not rm.evacuation_active
	var was_combat := _is_combat_state(prev_state)
	var is_combat := _is_combat_state(new_state)
	if is_combat and not was_combat:
		if new_state == AIState.CHASE:
			AudioManager.play_sfx_3d(&"sfx_stalker_alert", global_position, 28.0, 0.05, 1.0)
		if allow_bgm:
			AudioManager.play_bgm(&"bgm_chase", 0.6)
	elif was_combat and not is_combat:
		if allow_bgm and AudioManager.current_bgm == &"bgm_chase":
			AudioManager.play_bgm(&"bgm_facility", 0.8)
	if new_state == AIState.STUNNED_SHY:
		AudioManager.play_sfx_3d(&"sfx_stalker_shy_screech", global_position, 26.0, 0.06, 1.5)


func _tick_idle_audio(delta: float) -> void:
	if AudioManager == null or is_dormant or is_scripted_event:
		return
	if (
		current_state != AIState.PATROL
		and current_state != AIState.INVESTIGATE_NOISE
		and current_state != AIState.CHASE
	):
		return
	var rm := _get_round_manager()
	if rm == null or rm.round_state != RoundManager.RoundState.PLAYING:
		return
	_idle_audio_timer -= delta
	if _idle_audio_timer <= 0.0:
		_idle_audio_timer = randf_range(3.2, 5.2)
		AudioManager.play_sfx_3d(&"sfx_stalker_idle", global_position, 18.0, 0.08, -2.5)


func _tick_footstep_audio(delta: float) -> void:
	if is_dormant or is_scripted_event:
		return
	if (
		current_state != AIState.PATROL
		and current_state != AIState.INVESTIGATE_NOISE
		and current_state != AIState.CHASE
		and current_state != AIState.RETREAT
	):
		return
	var rm := _get_round_manager()
	if rm == null or rm.round_state != RoundManager.RoundState.PLAYING:
		return
	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	if horiz_speed <= 0.35:
		_footstep_timer = minf(_footstep_timer, 0.15)
		return
	_footstep_timer -= delta
	if _footstep_timer <= 0.0:
		var interval := (
			FOOTSTEP_INTERVAL_FAST
			if (current_state == AIState.CHASE or current_state == AIState.RETREAT)
			else FOOTSTEP_INTERVAL_SLOW
		)
		_footstep_timer = interval
		footstep_sounds_played += 1
		if AudioManager != null:
			AudioManager.play_sfx_3d(
				&"sfx_footstep_heavy", global_position, FOOTSTEP_MAX_DISTANCE, 0.05, FOOTSTEP_VOLUME_DB, 0.73
			)
		var local_p := _get_local_player()
		if local_p != null and not local_p.is_downed:
			var d := global_position.distance_to(local_p.global_position)
			if d < FOOTSTEP_SHAKE_RANGE:
				local_p.add_camera_trauma(
					0.06 + clampf((FOOTSTEP_SHAKE_RANGE - d) / FOOTSTEP_SHAKE_RANGE, 0.0, 1.0) * 0.14
				)


func force_retreat_from(source_pos: Vector3, duration: float = 3.5) -> void:
	_retreat_source_pos = source_pos
	_chasing_player = false
	_breach_door = null
	change_state(AIState.RETREAT)
	_retreat_duration = maxf(0.5, duration)


func set_scripted_event(active: bool, anim_name: StringName = &"walk") -> void:
	is_scripted_event = active
	_scripted_anim_name = anim_name
	velocity = Vector3.ZERO


func wake_from_proximity(player_pos: Vector3, from_flash: bool = false) -> void:
	if not is_dormant:
		return
	is_dormant = false
	_cache_waypoints()
	if AudioManager != null:
		AudioManager.play_sfx_3d(&"sfx_stalker_alert", global_position, 28.0, 0.05, 1.5)
	if from_flash:
		var fl := _get_shared_flashlight()
		_retreat_source_pos = fl.global_position if fl != null else player_pos
		change_state(AIState.STUNNED_SHY)
	else:
		_last_seen_player_pos = player_pos
		change_state(AIState.CHASE)


func _check_dormant_wakeup() -> void:
	var p := _get_local_player()
	if p == null or p.is_downed:
		return
	var rm := _get_round_manager()
	if rm != null and rm.is_position_in_safe_zone(p.global_position):
		return
	var flashed := _is_exposed_to_flashlight()
	var near_los := global_position.distance_to(p.global_position) < 6.0 and _has_line_of_sight(p)
	if flashed or near_los:
		wake_from_proximity(p.global_position, flashed)


func wake_from_breaker(activator_pos: Vector3) -> void:
	if not is_dormant:
		return
	is_dormant = false
	_cache_waypoints()
	var chosen_wp := _pick_breaker_wake_waypoint(activator_pos)
	global_position = chosen_wp
	velocity = Vector3.ZERO
	var to_act := Vector3(activator_pos.x - chosen_wp.x, 0.0, activator_pos.z - chosen_wp.z)
	if to_act.length_squared() > 0.01:
		rotation.y = atan2(-to_act.x, -to_act.z)
	_active_noise_origin = activator_pos
	_active_noise_priority = 3
	_investigate_target_duration = INVESTIGATE_WAIT_DURATION
	change_state(AIState.INVESTIGATE_NOISE)
	if AudioManager != null:
		AudioManager.play_sfx_3d(&"sfx_stalker_alert", chosen_wp, 36.0, 0.04, 2.0)


func _pick_breaker_wake_waypoint(activator_pos: Vector3) -> Vector3:
	var pl := _get_local_player()
	var best_spine := Vector3.INF
	var best_spine_dist := INF
	for i in range(_waypoints.size()):
		var wp_name := _waypoint_names[i] if i < _waypoint_names.size() else ""
		if wp_name != "WP_Spine_S" and wp_name != "WP_Spine_N":
			continue
		var wp := _waypoints[i]
		if not _is_waypoint_accessible(wp):
			continue
		if absf(wp.y - activator_pos.y) > 1.5:
			continue
		var d_act := _horizontal_distance(wp, activator_pos)
		if d_act < BREAKER_WAKE_MIN_DIST:
			continue
		if pl != null and not pl.is_downed and _horizontal_distance(wp, pl.global_position) < BREAKER_WAKE_MIN_DIST:
			continue
		if d_act < best_spine_dist:
			best_spine_dist = d_act
			best_spine = wp
	if best_spine != Vector3.INF:
		return best_spine

	var best_wp := Vector3.INF
	var best_dist := INF
	for wp in _waypoints:
		if not _is_waypoint_accessible(wp):
			continue
		if absf(wp.y - activator_pos.y) > 1.5:
			continue
		var d_act := _horizontal_distance(wp, activator_pos)
		if d_act < BREAKER_WAKE_MIN_DIST:
			continue
		if pl != null and not pl.is_downed and _horizontal_distance(wp, pl.global_position) < BREAKER_WAKE_MIN_DIST:
			continue
		if d_act < best_dist:
			best_dist = d_act
			best_wp = wp
	if best_wp != Vector3.INF:
		return best_wp
	return _get_farthest_waypoint(activator_pos)


func _tick_patrol(delta: float) -> void:
	_perception_timer -= delta
	if _perception_timer <= 0.0:
		_perception_timer = PERCEPTION_INTERVAL
		if _find_detectable_player() != null:
			change_state(AIState.CHASE)
			return

	if _waypoints.is_empty():
		velocity.x = 0.0
		velocity.z = 0.0
		return

	var goal := _waypoints[_current_waypoint_index % _waypoints.size()]
	if not _is_waypoint_accessible(goal):
		_pick_next_patrol_waypoint()
		goal = _waypoints[_current_waypoint_index % _waypoints.size()]
	if (
		_horizontal_distance(global_position, goal) <= WAYPOINT_ARRIVE_DISTANCE
		and absf(global_position.y - goal.y) <= 1.6
	):
		_pick_next_patrol_waypoint()
		goal = _waypoints[_current_waypoint_index % _waypoints.size()]

	_steer_toward_nav(SPEED_PATROL * speed_multiplier, delta)
	if _check_blocking_door():
		return
	_check_stuck(delta, true)


func _tick_investigate_noise(delta: float) -> void:
	_perception_timer -= delta
	if _perception_timer <= 0.0:
		_perception_timer = PERCEPTION_INTERVAL
		if _find_detectable_player() != null:
			change_state(AIState.CHASE)
			return

	if not _investigate_arrived:
		if (
			_horizontal_distance(global_position, _active_noise_origin) <= WAYPOINT_ARRIVE_DISTANCE + 0.35
			and absf(global_position.y - _active_noise_origin.y) <= 1.6
		):
			_investigate_arrived = true
			_investigate_wait_timer = 0.0
			velocity.x = 0.0
			velocity.z = 0.0
		else:
			_steer_toward_nav(SPEED_INVESTIGATE * speed_multiplier, delta)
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
	var target := _get_local_player()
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
		_steer_toward_nav(SPEED_CHASE * speed_multiplier, delta)
		if _check_blocking_door():
			return
		if _horizontal_distance(global_position, exit_pos) <= 1.65:
			locker.force_release(true)
			_attack_cooldown = 0.0
			_try_attack_player(target)
		return

	var dist := global_position.distance_to(target.global_position)
	if dist > CHASE_GIVEUP_RANGE:
		change_state(AIState.PATROL)
		return
	if (
		_attack_cooldown <= 0.0
		and dist <= ATTACK_WINDUP_RANGE
		and not target.is_invulnerable()
		and _has_line_of_sight(target)
	):
		change_state(AIState.ATTACK_WINDUP)
		return

	if _has_line_of_sight(target):
		_lost_los_timer = 0.0
		_last_seen_player_pos = target.global_position
	else:
		_lost_los_timer += delta
		if _lost_los_timer >= CHASE_LOST_LOS_TIMEOUT:
			_active_noise_origin = (
				_last_seen_player_pos if _last_seen_player_pos != Vector3.ZERO else target.global_position
			)
			_active_noise_priority = 2
			_investigate_target_duration = LAST_KNOWN_SEARCH_DURATION
			_chasing_player = false
			change_state(AIState.INVESTIGATE_NOISE)
			return

	_repath_timer -= delta
	if _repath_timer <= 0.0:
		_repath_timer = REPATH_INTERVAL
		_set_nav_target(target.global_position)

	_steer_toward_nav(SPEED_CHASE * speed_multiplier, delta)
	if _check_blocking_door():
		return
	_check_stuck(delta, true)


func _tick_stunned(_delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	if _state_timer >= STUN_DURATION:
		change_state(AIState.RETREAT)


func _tick_retreat(delta: float) -> void:
	if _state_timer >= _retreat_duration:
		change_state(AIState.PATROL)
		return
	_steer_toward_nav(SPEED_RETREAT * speed_multiplier, delta)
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

	var to_door := Vector3(
		_breach_door.global_position.x - global_position.x, 0.0, _breach_door.global_position.z - global_position.z
	)
	if to_door.length_squared() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(-to_door.x, -to_door.z), minf(1.0, delta * TURN_SPEED))

	if _breach_bang_timer <= 0.0:
		_breach_door.trigger_breach_bang()
		_play_stalker_anim(&"attack", 0.10, 1.15, true)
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
	if resume == AIState.CHASE and _chasing_player:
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
		var to_door := Vector3(
			door.global_position.x - global_position.x, 0.0, door.global_position.z - global_position.z
		)
		var dist := to_door.length()
		if dist > DOOR_DETECT_RADIUS or dist < 0.05:
			continue
		if move_dir.dot(to_door / dist) < 0.05:
			continue
		if door.is_locked:
			if current_state == AIState.PATROL:
				_pick_next_patrol_waypoint()
				return true
			if current_state == AIState.CHASE:
				continue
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
	if fl != null and fl.is_held and fl.is_on and fl.battery > 0.0:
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


func _tick_attack_windup(delta: float) -> void:
	var target := _get_local_player()
	var round_mgr := _get_round_manager()
	if target == null or target.is_downed:
		velocity.x = 0.0
		velocity.z = 0.0
		change_state(AIState.PATROL)
		return
	if round_mgr != null and round_mgr.is_position_in_safe_zone(target.global_position):
		velocity.x = 0.0
		velocity.z = 0.0
		change_state(AIState.PATROL)
		return

	var to_target := Vector3(
		target.global_position.x - global_position.x, 0.0, target.global_position.z - global_position.z
	)
	if to_target.length_squared() > 0.001:
		if _lunge_phase == 0:
			_lunge_dir = to_target.normalized()
		rotation.y = lerp_angle(rotation.y, atan2(-to_target.x, -to_target.z), minf(1.0, delta * TURN_SPEED))

	if _lunge_phase == 0:
		velocity.x = 0.0
		velocity.z = 0.0
		_windup_timer += delta
		if _windup_timer >= ATTACK_WINDUP_DURATION:
			_lunge_phase = 1
			_lunge_timer = 0.0
			_play_stalker_anim(&"attack", 0.08, 1.35, false)
	elif _lunge_phase == 1:
		_lunge_timer += delta
		velocity.x = _lunge_dir.x * ATTACK_LUNGE_SPEED
		velocity.z = _lunge_dir.z * ATTACK_LUNGE_SPEED
		var in_hit_range := global_position.distance_to(target.global_position) <= ATTACK_HIT_RANGE
		if (
			in_hit_range
			and not target.is_invulnerable()
			and not _is_player_hidden_safely(target)
			and _has_line_of_sight(target)
		):
			_windup_resolved = true
			_execute_melee_hit(target)
			return
		if _lunge_timer >= ATTACK_LUNGE_DURATION:
			_lunge_phase = 2
			_windup_resolved = true
			_windup_recovery_timer = ATTACK_WHIFF_RECOVERY
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		_windup_recovery_timer -= delta
		if _windup_recovery_timer <= 0.0:
			change_state(AIState.CHASE)


func _tick_attack_recovery(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	var target := _get_local_player()
	var round_mgr := _get_round_manager()
	if target != null and not target.is_downed:
		var to_target := Vector3(
			target.global_position.x - global_position.x, 0.0, target.global_position.z - global_position.z
		)
		if to_target.length_squared() > 0.001:
			rotation.y = lerp_angle(
				rotation.y, atan2(-to_target.x, -to_target.z), minf(1.0, delta * ATTACK_RECOVERY_TURN_SPEED)
			)
	if _state_timer < ATTACK_HIT_RECOVERY_DURATION:
		return
	if target == null or target.is_downed:
		change_state(AIState.PATROL)
		return
	if round_mgr != null and round_mgr.is_position_in_safe_zone(target.global_position):
		change_state(AIState.PATROL)
		return
	if target.is_hiding and _is_player_hidden_safely(target):
		_active_noise_origin = _last_seen_player_pos if _last_seen_player_pos != Vector3.ZERO else global_position
		_active_noise_priority = 2
		_investigate_target_duration = LAST_KNOWN_SEARCH_DURATION
		_chasing_player = false
		change_state(AIState.INVESTIGATE_NOISE)
		return
	change_state(AIState.CHASE)


func _execute_melee_hit(player: Character) -> void:
	if _attack_cooldown > 0.0 or is_dormant or is_scripted_event:
		return
	if player == null or player.is_downed or player.is_invulnerable():
		return
	if _is_player_hidden_safely(player):
		return
	var round_mgr := _get_round_manager()
	if round_mgr == null or round_mgr.round_state != RoundManager.RoundState.PLAYING:
		return
	if round_mgr.is_position_in_safe_zone(player.global_position):
		return

	_attack_cooldown = ATTACK_COOLDOWN_DURATION
	_attack_anim_timer = 0.0
	round_mgr.handle_player_hit_by_enemy(global_position)

	if round_mgr.round_state == RoundManager.RoundState.PLAYING:
		_last_seen_player_pos = player.global_position
		_chasing_player = true
		change_state(AIState.ATTACK_RECOVERY)


func _apply_safe_zone_guard() -> void:
	var rm := _get_round_manager()
	if rm != null and rm.escape_b05_active:
		return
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
			_chase_stuck_count += 1
			if _chase_stuck_count >= 2:
				_chase_stuck_count = 0
				change_state(AIState.PATROL)
			else:
				_repath_timer = 0.0
				var target := _get_local_player()
				if target != null and not target.is_downed:
					_set_nav_target(target.global_position)
				elif _last_seen_player_pos != Vector3.ZERO:
					_set_nav_target(_last_seen_player_pos)
		return true
	_chase_stuck_count = 0
	return false


func _on_noise_emitted(origin: Vector3, radius: float, priority: int) -> void:
	if is_dormant or is_scripted_event:
		return
	var round_mgr := _get_round_manager()
	if round_mgr != null:
		if round_mgr.round_state != RoundManager.RoundState.PLAYING:
			return
		if round_mgr.is_position_in_safe_zone(origin):
			return
	if (
		current_state == AIState.CHASE
		or current_state == AIState.STUNNED_SHY
		or current_state == AIState.RETREAT
		or current_state == AIState.BREACHING_DOOR
		or current_state == AIState.ATTACK_WINDUP
		or current_state == AIState.ATTACK_RECOVERY
	):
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
	_retreat_source_pos = source_pos
	is_shielding_beam = false
	is_light_adapted = false
	_light_adapt_timer = 0.0
	_breach_door = null
	change_state(AIState.STUNNED_SHY)


func _is_exposed_to_flashlight() -> bool:
	var fl := _get_shared_flashlight()
	if fl == null:
		return false
	return fl.is_point_in_beam(get_head_global_position(), [get_rid()])


func _find_detectable_player() -> Character:
	var p := _get_local_player()
	if p == null or p.is_downed:
		return null
	var round_mgr := _get_round_manager()
	if round_mgr != null and round_mgr.is_position_in_safe_zone(p.global_position):
		return null
	if p.is_hiding:
		if _is_player_hidden_safely(p):
			return null
		var locker := round_mgr.get_locker_by_id(p.hiding_locker_id) if round_mgr != null else null
		var check_pos := locker.get_exit_position() if locker != null else p.global_position
		var h_dist := global_position.distance_to(check_pos)
		if h_dist <= DETECT_RANGE_LIT and _has_los_to_point(check_pos + Vector3(0.0, 1.35, 0.0), p.get_rid()):
			return p
		return null

	var dist := global_position.distance_to(p.global_position)
	var detect_range := DETECT_RANGE_DARK
	var fl := _get_shared_flashlight()
	if fl != null and fl.is_on and fl.battery > 0.0:
		var fl_near := fl.is_held or fl.global_position.distance_to(p.global_position) <= FLASHLIGHT_NEAR_PLAYER_RADIUS
		if fl_near and not fl.is_point_in_beam(get_head_global_position(), [get_rid()]):
			detect_range = DETECT_RANGE_LIT
	if dist > detect_range:
		return null
	if _has_line_of_sight(p):
		return p
	return null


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
	if (
		current_state == AIState.STUNNED_SHY
		or current_state == AIState.RETREAT
		or current_state == AIState.BREACHING_DOOR
		or current_state == AIState.ATTACK_WINDUP
		or current_state == AIState.ATTACK_RECOVERY
	):
		return
	for body in hitbox_area.get_overlapping_bodies():
		if body is Character:
			_try_attack_player(body as Character)
			if (
				current_state == AIState.ATTACK_WINDUP
				or current_state == AIState.ATTACK_RECOVERY
				or _attack_cooldown > 0.0
			):
				return


func _try_attack_player(player: Character) -> void:
	if _attack_cooldown > 0.0 or is_dormant or is_scripted_event:
		return
	if (
		current_state == AIState.STUNNED_SHY
		or current_state == AIState.RETREAT
		or current_state == AIState.BREACHING_DOOR
		or current_state == AIState.ATTACK_WINDUP
		or current_state == AIState.ATTACK_RECOVERY
	):
		return
	if player == null or player.is_downed or player.is_invulnerable():
		return
	if _is_player_hidden_safely(player):
		return
	var round_mgr := _get_round_manager()
	if round_mgr == null or round_mgr.round_state != RoundManager.RoundState.PLAYING:
		return
	if round_mgr.is_position_in_safe_zone(player.global_position):
		return
	if player.is_hiding:
		_execute_melee_hit(player)
		return
	if not _has_line_of_sight(player):
		return
	change_state(AIState.ATTACK_WINDUP)


func _pick_next_patrol_waypoint() -> void:
	if _waypoints.is_empty():
		return
	var accessible_indices: Array[int] = []
	for i in range(_waypoints.size()):
		if _is_waypoint_accessible(_waypoints[i]):
			accessible_indices.append(i)
	if accessible_indices.is_empty():
		for i in range(_waypoints.size()):
			accessible_indices.append(i)
	if accessible_indices.size() == 1:
		_current_waypoint_index = accessible_indices[0]
		_set_nav_target(_waypoints[_current_waypoint_index])
		return
	var candidates: Array[int] = []
	for idx in accessible_indices:
		if idx != _current_waypoint_index:
			candidates.append(idx)
	if candidates.is_empty():
		candidates = accessible_indices
	var next_idx: int = candidates[randi() % candidates.size()]
	_current_waypoint_index = next_idx
	_set_nav_target(_waypoints[next_idx])


func _get_farthest_waypoint(from_pos: Vector3) -> Vector3:
	if _waypoints.is_empty():
		return Vector3(0.0, 0.1, -16.0)
	var best_pos := Vector3.INF
	var best_dist := -1.0
	for wp in _waypoints:
		if not _is_waypoint_accessible(wp):
			continue
		var d := from_pos.distance_to(wp)
		if d > best_dist:
			best_dist = d
			best_pos = wp
	if best_pos != Vector3.INF:
		return best_pos
	best_pos = _waypoints[0]
	best_dist = -1.0
	for wp in _waypoints:
		var d := from_pos.distance_to(wp)
		if d > best_dist:
			best_dist = d
			best_pos = wp
	return best_pos


func _set_nav_target(pos: Vector3) -> void:
	if nav_agent != null:
		nav_agent.target_position = pos


func _apply_visuals(delta: float) -> void:
	if _attack_anim_timer > 0.0:
		_attack_anim_timer = maxf(0.0, _attack_anim_timer - delta)

	var target_root_pos := Vector3.ZERO
	var horiz_speed := Vector2(velocity.x, velocity.z).length()

	if is_scripted_event:
		_play_stalker_anim(_scripted_anim_name, 0.18, 1.15)
	elif is_dormant:
		_play_stalker_anim(&"idle", 0.25, 1.0)
	elif _attack_anim_timer > 0.0 and current_state != AIState.STUNNED_SHY:
		_play_stalker_anim(&"attack", 0.12, 1.15)
	else:
		match current_state:
			AIState.STUNNED_SHY:
				_stun_shudder_time += delta
				var shudder_x := sin(_stun_shudder_time * 42.0) * 0.022
				target_root_pos = Vector3(shudder_x, 0.0, 0.08)
				_play_stalker_anim(&"stun", 0.15, 1.0)
			AIState.RETREAT:
				_play_stalker_anim(&"chase", 0.18, 1.25)
			AIState.CHASE:
				var chase_spd := 0.62 if (is_light_adapted and is_shielding_beam) else 1.05
				_play_stalker_anim(&"chase", 0.18, chase_spd)
			AIState.BREACHING_DOOR:
				_play_stalker_anim(&"attack", 0.15, 1.1)
			AIState.ATTACK_WINDUP:
				if _anim_player == null or not _anim_player.is_playing():
					_play_stalker_anim(&"attack", 0.10, 0.85, false)
			AIState.ATTACK_RECOVERY:
				if _anim_player != null and _current_anim == &"attack" and _anim_player.is_playing():
					pass
				else:
					_play_stalker_anim(&"idle", 0.22, 1.0)
			AIState.INVESTIGATE_NOISE:
				if horiz_speed > 0.15:
					_play_stalker_anim(&"walk", 0.22, 1.25)
				else:
					_play_stalker_anim(&"idle", 0.25, 1.0)
			_:
				if horiz_speed > 0.15:
					_play_stalker_anim(&"walk", 0.22, 1.0)
				else:
					_play_stalker_anim(&"idle", 0.25, 1.0)

	var blend := 1.0 if delta <= 0.0 else minf(1.0, delta * 10.0)
	if model_root:
		model_root.position = model_root.position.lerp(target_root_pos, blend)
	if _eye_glint_root != null:
		_eye_glint_root.global_position = get_head_global_position()
	if _eye_glint_mat != null:
		if current_state == AIState.STUNNED_SHY:
			_eye_glint_mat.emission_energy_multiplier = 0.25
		elif (
			current_state == AIState.CHASE
			or current_state == AIState.ATTACK_WINDUP
			or current_state == AIState.ATTACK_RECOVERY
		):
			_eye_glint_mat.emission_energy_multiplier = 3.4
		else:
			_eye_glint_mat.emission_energy_multiplier = 2.2


func _horizontal_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _get_round_manager() -> RoundManager:
	return get_node_or_null("/root/Level/RoundManager") as RoundManager


func _get_shared_flashlight() -> SharedFlashlight:
	return get_node_or_null("/root/Level/Environment/ItemContainer/SharedFlashlight") as SharedFlashlight


func _get_local_player() -> Character:
	var pc := get_node_or_null("/root/Level/PlayersContainer")
	if pc == null or pc.get_child_count() == 0:
		return null
	return pc.get_child(0) as Character
