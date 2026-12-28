class_name Gremlin
extends CharacterBody3D

enum GremlinState {
	SCAVENGE_PATROL,
	STEAL,
	FLEE_TO_NEST,
	PANIC_FLEE,
}

const SPEED_PATROL: float = 3.8
const SPEED_STEAL: float = 5.8
const SPEED_FLEE_NEST: float = 5.4
const SPEED_PANIC: float = 6.2

const DETECT_ITEM_RANGE: float = 15.0
const GRAB_DISTANCE: float = 1.45
const COUNTERPLAY_CHASE_DIST: float = 2.6
const SHOO_MAX_DIST: float = 3.5
const PANIC_DURATION: float = 6.0
const STEAL_COOLDOWN: float = 7.0
const NEST_COOLDOWN: float = 8.0

const SCAN_INTERVAL: float = 0.2
const REPATH_INTERVAL: float = 0.25
const STUCK_TIME_LIMIT: float = 2.0
const STUCK_MIN_DISTANCE: float = 0.35
const WAYPOINT_ARRIVE_DISTANCE: float = 1.15
const TURN_SPEED: float = 10.0

@export var synced_position: Vector3 = Vector3.ZERO
@export var synced_rotation_y: float = 0.0
@export var current_state: int = GremlinState.SCAVENGE_PATROL

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

var _waypoints: Array[Vector3] = []
var _current_waypoint_index: int = 0
var _target_item: Node3D = null
var _stolen_item: Node3D = null
var _nest_target: Vector3 = Vector3.ZERO
var _panic_target: Vector3 = Vector3.ZERO
var _state_timer: float = 0.0
var _steal_cooldown: float = 0.0
var _scan_timer: float = 0.0
var _repath_timer: float = 0.0
var _stuck_timer: float = 0.0
var _stuck_check_pos: Vector3 = Vector3.ZERO
var _anim_time: float = 0.0

@onready var nav_agent: NavigationAgent3D = $NavigationAgent3D
@onready var visual_pivot: Node3D = $VisualPivot
@onready var carry_socket: Node3D = $VisualPivot/ModelRoot/CarrySocket
@onready var left_leg: Node3D = get_node_or_null("VisualPivot/ModelRoot/LeftLegPivot") as Node3D
@onready var right_leg: Node3D = get_node_or_null("VisualPivot/ModelRoot/RightLegPivot") as Node3D
@onready var left_arm: Node3D = get_node_or_null("VisualPivot/ModelRoot/LeftArmPivot") as Node3D
@onready var right_arm: Node3D = get_node_or_null("VisualPivot/ModelRoot/RightArmPivot") as Node3D
@onready var head_pivot: Node3D = get_node_or_null("VisualPivot/ModelRoot/HeadPivot") as Node3D


func _enter_tree() -> void:
	set_multiplayer_authority(1)


func _ready() -> void:
	_cache_waypoints()
	if not multiplayer.has_multiplayer_peer() or multiplayer.is_server():
		synced_position = global_position
		synced_rotation_y = rotation.y
		_pick_next_patrol_waypoint()
	else:
		if synced_position != Vector3.ZERO:
			global_position = synced_position
		rotation.y = synced_rotation_y


func _cache_waypoints() -> void:
	_waypoints.clear()
	var wp_root := get_node_or_null("/root/Level/Environment/FacilityMap/Markers/EnemyPatrolWaypoints")
	if wp_root == null:
		return
	for child in wp_root.get_children():
		if child is Marker3D:
			var m := child as Marker3D
			_waypoints.append(m.global_position if m.is_inside_tree() else m.position)


func get_carry_socket_transform() -> Transform3D:
	if carry_socket != null:
		return carry_socket.global_transform
	return Transform3D(global_transform.basis, global_position + Vector3(0.0, 0.72, 0.35))


func get_head_global_position() -> Vector3:
	if head_pivot != null:
		return head_pivot.global_position
	return global_position + Vector3(0.0, 0.85, 0.0)


func has_stolen_item() -> bool:
	return _stolen_item != null and is_instance_valid(_stolen_item)


func reset_for_new_shift(spawn_pos: Vector3) -> void:
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		return
	_cache_waypoints()
	drop_stolen_item(false)
	global_position = spawn_pos
	velocity = Vector3.ZERO
	rotation.y = 0.0
	_target_item = null
	_state_timer = 0.0
	_steal_cooldown = 0.0
	_scan_timer = 0.0
	_repath_timer = 0.0
	_stuck_timer = 0.0
	_stuck_check_pos = spawn_pos
	synced_position = spawn_pos
	synced_rotation_y = 0.0
	change_state(GremlinState.SCAVENGE_PATROL)


func change_state(new_state: int) -> void:
	current_state = new_state
	_state_timer = 0.0
	_stuck_timer = 0.0
	_stuck_check_pos = global_position
	_repath_timer = 0.0
	match new_state:
		GremlinState.SCAVENGE_PATROL:
			_target_item = null
			_pick_next_patrol_waypoint()
		GremlinState.STEAL:
			if _target_item != null and is_instance_valid(_target_item):
				_set_nav_target(_target_item.global_position)
		GremlinState.FLEE_TO_NEST:
			_nest_target = _pick_nest_waypoint()
			_set_nav_target(_nest_target)
		GremlinState.PANIC_FLEE:
			_panic_target = _pick_farthest_waypoint_from_players()
			_set_nav_target(_panic_target)


@rpc("any_peer", "call_local", "reliable")
func request_shoo() -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender == 0:
		sender = multiplayer.get_unique_id()
	var pc := get_node_or_null("/root/Level/PlayersContainer")
	var player := pc.get_node_or_null(str(sender)) as Character if pc != null else null
	if player == null or player.is_downed:
		return
	if player.global_position.distance_to(global_position) > SHOO_MAX_DIST:
		return
	trigger_startle_drop()


func trigger_startle_drop() -> void:
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		return
	if has_stolen_item():
		drop_stolen_item(true)
	_steal_cooldown = STEAL_COOLDOWN
	if current_state != GremlinState.PANIC_FLEE:
		_rpc_play_drop.rpc(global_position)
		change_state(GremlinState.PANIC_FLEE)


func drop_stolen_item(play_sfx: bool = false) -> void:
	if _stolen_item == null or not is_instance_valid(_stolen_item):
		_stolen_item = null
		return
	var item := _stolen_item
	_stolen_item = null
	if item is SharedFlashlight:
		(item as SharedFlashlight).drop_from_gremlin(global_position)
	elif item is LootItem:
		(item as LootItem).drop_from_gremlin(global_position)
	if play_sfx:
		_rpc_play_drop.rpc(global_position)


func _physics_process(delta: float) -> void:
	if not multiplayer.has_multiplayer_peer() or not multiplayer.is_server():
		return
	var rm := _get_round_manager()
	if rm == null or rm.round_state != RoundManager.RoundState.PLAYING:
		velocity.x = 0.0
		velocity.z = 0.0
		_apply_gravity(delta)
		move_and_slide()
		synced_position = global_position
		synced_rotation_y = rotation.y
		return

	_steal_cooldown = maxf(0.0, _steal_cooldown - delta)
	_state_timer += delta
	_scan_timer -= delta
	_repath_timer -= delta

	# Counterplay: close player or direct flashlight beam forces Gremlin to drop item & panic flee
	if has_stolen_item():
		if _is_player_close(COUNTERPLAY_CHASE_DIST) or _is_hit_by_flashlight_beam():
			trigger_startle_drop()
	elif current_state == GremlinState.SCAVENGE_PATROL and _is_player_close(2.1):
		_steal_cooldown = 4.0
		change_state(GremlinState.PANIC_FLEE)

	match current_state:
		GremlinState.SCAVENGE_PATROL:
			_tick_patrol(delta, rm)
		GremlinState.STEAL:
			_tick_steal(delta, rm)
		GremlinState.FLEE_TO_NEST:
			_tick_flee_nest(delta)
		GremlinState.PANIC_FLEE:
			_tick_panic(delta)

	_apply_safe_zone_guard(rm)
	_apply_gravity(delta)
	move_and_slide()
	_check_and_open_blocking_door()
	synced_position = global_position
	synced_rotation_y = rotation.y


func _process(delta: float) -> void:
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		var t := minf(1.0, delta * 18.0)
		global_position = global_position.lerp(synced_position, t)
		rotation.y = lerp_angle(rotation.y, synced_rotation_y, t)

	_animate_scurry(delta)


func _tick_patrol(delta: float, rm: RoundManager) -> void:
	if _scan_timer <= 0.0:
		_scan_timer = SCAN_INTERVAL
		if _steal_cooldown <= 0.0:
			var candidate := _find_stealable_item(rm)
			if candidate != null:
				_target_item = candidate
				change_state(GremlinState.STEAL)
				return

	if _waypoints.is_empty():
		return
	var target := _waypoints[_current_waypoint_index]
	if _has_arrived(target, WAYPOINT_ARRIVE_DISTANCE):
		_pick_next_patrol_waypoint()
		return
	_move_toward_nav(SPEED_PATROL, delta)
	_update_stuck_guard(delta, func() -> void: _pick_next_patrol_waypoint())


func _tick_steal(delta: float, rm: RoundManager) -> void:
	if _target_item == null or not is_instance_valid(_target_item):
		change_state(GremlinState.SCAVENGE_PATROL)
		return
	if _target_item is SharedFlashlight and (_target_item as SharedFlashlight).holder_peer_id != 0:
		change_state(GremlinState.SCAVENGE_PATROL)
		return
	if _target_item is LootItem and (_target_item as LootItem).carrier_peer_id != 0:
		change_state(GremlinState.SCAVENGE_PATROL)
		return
	if _target_item.global_position.y < 3.5 and rm.is_position_in_safe_zone(_target_item.global_position):
		change_state(GremlinState.SCAVENGE_PATROL)
		return

	if global_position.distance_to(_target_item.global_position) <= GRAB_DISTANCE:
		var grabbed := false
		if _target_item is SharedFlashlight:
			grabbed = (_target_item as SharedFlashlight).steal_by_gremlin()
		elif _target_item is LootItem:
			grabbed = (_target_item as LootItem).steal_by_gremlin()
		if grabbed:
			_stolen_item = _target_item
			_target_item = null
			_rpc_play_giggle.rpc(global_position)
			change_state(GremlinState.FLEE_TO_NEST)
			return
		change_state(GremlinState.SCAVENGE_PATROL)
		return

	if _repath_timer <= 0.0:
		_repath_timer = REPATH_INTERVAL
		_set_nav_target(_target_item.global_position)
	_move_toward_nav(SPEED_STEAL, delta)
	_update_stuck_guard(
		delta,
		func() -> void:
			_steal_cooldown = 3.0
			change_state(GremlinState.SCAVENGE_PATROL)
	)


func _tick_flee_nest(delta: float) -> void:
	if not has_stolen_item():
		change_state(GremlinState.SCAVENGE_PATROL)
		return
	if _has_arrived(_nest_target, 1.4):
		drop_stolen_item(false)
		_rpc_play_giggle.rpc(global_position)
		_steal_cooldown = NEST_COOLDOWN
		change_state(GremlinState.SCAVENGE_PATROL)
		return
	_move_toward_nav(SPEED_FLEE_NEST, delta)
	_update_stuck_guard(
		delta,
		func() -> void:
			_nest_target = _pick_nest_waypoint()
			_set_nav_target(_nest_target)
	)


func _tick_panic(delta: float) -> void:
	if _state_timer >= PANIC_DURATION:
		change_state(GremlinState.SCAVENGE_PATROL)
		return
	if _has_arrived(_panic_target, 1.4):
		_panic_target = _pick_farthest_waypoint_from_players()
		_set_nav_target(_panic_target)
	_move_toward_nav(SPEED_PANIC, delta)
	_update_stuck_guard(
		delta,
		func() -> void:
			_panic_target = _pick_farthest_waypoint_from_players()
			_set_nav_target(_panic_target)
	)


func _find_stealable_item(rm: RoundManager) -> Node3D:
	var item_container := get_node_or_null("/root/Level/Environment/ItemContainer")
	if item_container == null:
		return null
	# Priority 1: dropped SharedFlashlight outside SafeZone
	var fl := item_container.get_node_or_null("SharedFlashlight") as SharedFlashlight
	if fl != null and fl.holder_peer_id == 0:
		var fl_pos := fl.global_position
		if not (fl_pos.y < 3.5 and rm.is_position_in_safe_zone(fl_pos)):
			if global_position.distance_to(fl_pos) <= DETECT_ITEM_RANGE:
				return fl

	# Priority 2: uncarried LootItem outside SafeZone (prefer Heavy)
	var best_loot: LootItem = null
	var best_score: float = INF
	for child in item_container.get_children():
		if not (child is LootItem):
			continue
		var loot := child as LootItem
		if loot.carrier_peer_id != 0:
			continue
		var lp := loot.global_position
		if lp.y < 3.5 and rm.is_position_in_safe_zone(lp):
			continue
		var d := global_position.distance_to(lp)
		if d > DETECT_ITEM_RANGE:
			continue
		var weighted := d - (4.0 if loot.is_heavy() else 0.0)
		if weighted < best_score:
			best_score = weighted
			best_loot = loot
	return best_loot


func _is_player_close(max_dist: float) -> bool:
	var pc := get_node_or_null("/root/Level/PlayersContainer")
	if pc == null:
		return false
	for child in pc.get_children():
		var p := child as Character
		if p == null or p.is_downed or p.is_hiding:
			continue
		if absf(p.global_position.y - global_position.y) > 1.6:
			continue
		if global_position.distance_to(p.global_position) <= max_dist:
			return true
	return false


func _is_hit_by_flashlight_beam() -> bool:
	var fl := get_node_or_null("/root/Level/Environment/ItemContainer/SharedFlashlight") as SharedFlashlight
	if fl == null or not fl.is_on or fl.holder_peer_id == -1:
		return false
	return fl.is_point_in_beam(get_head_global_position(), [get_rid()])


func _check_and_open_blocking_door() -> void:
	var doors_root := get_node_or_null("/root/Level/Environment/FacilityMap/Markers/Interactables/Doors")
	if doors_root == null:
		return
	for child in doors_root.get_children():
		if not (child is FacilityDoor):
			continue
		var d := child as FacilityDoor
		if d.is_open or d.is_locked:
			continue
		if absf(d.global_position.y - global_position.y) > 1.8:
			continue
		if global_position.distance_to(d.global_position) < 2.0:
			d.force_open_by_breach()
			break


func _apply_safe_zone_guard(rm: RoundManager) -> void:
	if global_position.y >= 3.5:
		return
	if rm.is_position_in_safe_zone(global_position):
		global_position.z = 11.4
		velocity.z = minf(velocity.z, -2.0)


func _move_toward_nav(speed: float, delta: float) -> void:
	var target_pos := nav_agent.get_next_path_position()
	var dir := target_pos - global_position
	dir.y = 0.0
	if dir.length_squared() < 0.001:
		velocity.x = move_toward(velocity.x, 0.0, speed)
		velocity.z = move_toward(velocity.z, 0.0, speed)
		return
	dir = dir.normalized()
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	var desired_yaw := atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, desired_yaw, minf(1.0, delta * TURN_SPEED))


func _set_nav_target(pos: Vector3) -> void:
	if nav_agent != null:
		nav_agent.target_position = pos


func _has_arrived(target: Vector3, radius: float) -> bool:
	if absf(global_position.y - target.y) > 1.6:
		return false
	return Vector2(global_position.x - target.x, global_position.z - target.z).length() <= radius


func _update_stuck_guard(delta: float, on_stuck: Callable) -> void:
	_stuck_timer += delta
	if _stuck_timer < STUCK_TIME_LIMIT:
		return
	var moved := Vector2(global_position.x - _stuck_check_pos.x, global_position.z - _stuck_check_pos.z).length()
	_stuck_timer = 0.0
	_stuck_check_pos = global_position
	if moved < STUCK_MIN_DISTANCE:
		on_stuck.call()


func _pick_next_patrol_waypoint() -> void:
	if _waypoints.is_empty():
		return
	if _waypoints.size() > 1:
		var next_idx := randi() % _waypoints.size()
		if next_idx == _current_waypoint_index:
			next_idx = (next_idx + 1) % _waypoints.size()
		_current_waypoint_index = next_idx
	else:
		_current_waypoint_index = 0
	_set_nav_target(_waypoints[_current_waypoint_index])


func _pick_nest_waypoint() -> Vector3:
	var wp_root := get_node_or_null("/root/Level/Environment/FacilityMap/Markers/EnemyPatrolWaypoints")
	var best_pos := Vector3(-24.0, 0.1, 6.0)
	var best_dist := -1.0
	if wp_root != null:
		for wname: String in ["WP_Generator_N", "WP_Generator_S", "WP_LabB04_Deep", "WP_LabB04_Cell"]:
			var m := wp_root.get_node_or_null(wname) as Marker3D
			if m != null:
				var p := m.global_position if m.is_inside_tree() else m.position
				var d := global_position.distance_to(p)
				if d > best_dist:
					best_dist = d
					best_pos = p
	return best_pos


func _pick_farthest_waypoint_from_players() -> Vector3:
	if _waypoints.is_empty():
		return Vector3(-24.0, 0.1, 6.0)
	var pc := get_node_or_null("/root/Level/PlayersContainer")
	var ref_pos := Vector3(0.0, 0.1, 15.0)
	if pc != null:
		var nearest := INF
		for child in pc.get_children():
			var p := child as Character
			if p != null and not p.is_downed:
				var d := global_position.distance_to(p.global_position)
				if d < nearest:
					nearest = d
					ref_pos = p.global_position
	var best := _waypoints[0]
	var best_d := -1.0
	for wp in _waypoints:
		var d := wp.distance_to(ref_pos)
		if d > best_d:
			best_d = d
			best = wp
	return best


func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0


func _animate_scurry(delta: float) -> void:
	var spd := Vector2(velocity.x, velocity.z).length()
	var freq := 16.0 if current_state == GremlinState.PANIC_FLEE else (13.0 if spd > 0.4 else 3.0)
	var amp := 0.72 if spd > 0.4 else 0.08
	_anim_time += delta * freq
	if visual_pivot != null:
		visual_pivot.position.y = absf(sin(_anim_time)) * 0.06 * (1.0 if spd > 0.4 else 0.2)
	if left_leg != null and right_leg != null:
		left_leg.rotation.x = sin(_anim_time) * amp
		right_leg.rotation.x = -sin(_anim_time) * amp
	if left_arm != null and right_arm != null:
		if has_stolen_item():
			left_arm.rotation.x = -1.25
			right_arm.rotation.x = -1.25
		elif current_state == GremlinState.PANIC_FLEE:
			left_arm.rotation.x = -2.2 + sin(_anim_time * 1.4) * 0.4
			right_arm.rotation.x = -2.2 - sin(_anim_time * 1.4) * 0.4
		else:
			left_arm.rotation.x = -sin(_anim_time) * amp * 0.8
			right_arm.rotation.x = sin(_anim_time) * amp * 0.8


@rpc("authority", "call_local", "unreliable")
func _rpc_play_giggle(pos: Vector3) -> void:
	if AudioManager != null:
		AudioManager.play_sfx_3d(&"sfx_gremlin_giggle", pos, 26.0, 0.08, 1.5)


@rpc("authority", "call_local", "unreliable")
func _rpc_play_drop(pos: Vector3) -> void:
	if AudioManager != null:
		AudioManager.play_sfx_3d(&"sfx_gremlin_drop", pos, 26.0, 0.08, 2.0)


func _get_round_manager() -> RoundManager:
	return get_node_or_null("/root/Level/RoundManager") as RoundManager
