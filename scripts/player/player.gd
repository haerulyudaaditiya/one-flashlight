class_name Character
extends CharacterBody3D

enum SkinColor { BLUE, YELLOW, GREEN, RED }

const NORMAL_SPEED: float = 3.6
const SPRINT_SPEED: float = 6.2
const GROUND_ACCEL: float = 11.0
const GROUND_DECEL: float = 14.0
const AIR_ACCEL: float = 3.5
const STAMINA_MAX: float = 100.0
const STAMINA_DRAIN_RATE: float = 26.0
const STAMINA_REGEN_RATE: float = 16.0
const STAMINA_REGEN_DELAY: float = 0.9
const STAMINA_EXHAUSTED_DURATION: float = 2.0
const JUMP_VELOCITY: float = 4.2
const FALL_GRAVITY_MULTIPLIER: float = 1.6
const BASE_NICKNAME_HEIGHT: float = 2.0
const SERVER_ANIMATION_REQUESTS_PER_SECOND: float = 10.0
const SERVER_ANIMATION_REQUEST_BURST: float = 6.0
const ALLOWED_ANIMATION_STATES := {
	&"Idle": true,
	&"Run": true,
	&"Sprint": true,
	&"Jump": true,
	&"Fall": true,
}
const FIRST_PERSON_HIDDEN_BONES: Array[StringName] = [&"Head", &"HeadTop"]

@export var skin_color: SkinColor = SkinColor.BLUE

@export_category("Nickname")
@export_range(0.0, 1.0, 0.01) var nickname_clearance: float = 0.2

@export_category("Objects")
@export var _body: Node3D = null
@export var _spring_arm_offset: SpringArmCharacter = null

@export_category("Skin Colors")
@export var blue_texture: CompressedTexture2D
@export var yellow_texture: CompressedTexture2D
@export var green_texture: CompressedTexture2D
@export var red_texture: CompressedTexture2D

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var speed_multiplier: float = 1.0
var can_sprint: bool = true
var stamina: float = STAMINA_MAX
var is_exhausted: bool = false
var is_hiding: bool = false
var hiding_locker_id: String = ""
var is_downed: bool = false
var carried_loot_name: String = ""
var carried_loot_value: int = 0
var carrying_heavy_loot: bool = false
var revive_progress: float = 0.0
var revive_target_peer_id: int = 0

var _current_speed: float = NORMAL_SPEED
var _stamina_regen_delay_timer: float = 0.0
var _exhausted_timer: float = 0.0
var _locker_exit_pos: Vector3 = Vector3.ZERO
var _spawn_point: Vector3 = Vector3(0.0, 0.1, 15.0)
var _charging_requested: bool = false
var _reviving_target_peer_id: int = 0
var _revive_area: Area3D = null
var _carry_pivot: Node3D = null
var _world_carry_pivot: Node3D = null
var _carry_model_root: Node3D = null
var _world_carry_model_root: Node3D = null
var _built_carry_key: String = ""
var _carry_bob_time: float = 0.0
var _base_nickname: String = ""
var _heavy_step_timer: float = 0.0
var _footstep_timer: float = 0.25
var _remote_step_timer: float = 0.25
var _prev_remote_pos: Vector3 = Vector3.ZERO
var _has_prev_remote_pos: bool = false
var _animation_sequence: int = 0
var _last_applied_animation_sequence: int = 0
var _last_requested_animation: StringName = &""
var _server_animation_request_tokens: float = SERVER_ANIMATION_REQUEST_BURST
var _last_server_animation_token_update_msec: int = 0

var _shoulder_strips: Array[MeshInstance3D] = []
var is_preview_avatar: bool = false
var profile_callsign: String = "KRU-04"
var suit_color_id: int = 0
var headgear_id: int = 0
var division_id: int = 0
var _headgear_socket: Node3D = null
var _fp_suit_mat: StandardMaterial3D = null
var _fp_right_arm: Node3D = null
var _fp_left_slap_arm: Node3D = null
var _fp_throw_anim_timer: float = 0.0
var _fp_arm_sway_time: float = 0.0
var _fp_arm_tween: Tween = null
var _fp_slap_tween: Tween = null
var _fp_right_arm_base_pos: Vector3 = Vector3(0.05, -0.055, 0.09)
var _fp_right_arm_base_rot: Vector3 = Vector3(-0.14, 0.16, 0.06)

@onready var nickname: Label3D = $PlayerNick/Nickname
@onready var division_label: Label3D = get_node_or_null("PlayerNick/DivisionLabel") as Label3D
@onready var interaction_raycast: RayCast3D = $SpringArmOffset/SpringArm3D/Camera3D/InteractionRayCast
@onready var hand_pivot: Node3D = $SpringArmOffset/SpringArm3D/Camera3D/HandPivot

@onready var _bottom_mesh: MeshInstance3D = get_node("GodotRobot3D/RobotArmature/Skeleton3D/Bottom")
@onready var _chest_mesh: MeshInstance3D = get_node("GodotRobot3D/RobotArmature/Skeleton3D/Chest")
@onready var _face_mesh: MeshInstance3D = get_node("GodotRobot3D/RobotArmature/Skeleton3D/Face")
@onready var _limbs_head_mesh: MeshInstance3D = get_node("GodotRobot3D/RobotArmature/Skeleton3D/LimbsAndHead")
@onready var _skeleton: Skeleton3D = get_node("GodotRobot3D/RobotArmature/Skeleton3D")
@onready var _first_person_hud: CanvasLayer = $FirstPersonHUD


func _enter_tree() -> void:
	var cam := $SpringArmOffset/SpringArm3D/Camera3D as Camera3D
	if is_preview_avatar:
		cam.current = false
		cam.cull_mask = 1
		return
	set_multiplayer_authority(str(name).to_int())
	cam.current = is_multiplayer_authority()
	cam.cull_mask = 3 if is_multiplayer_authority() else 1


func _ready() -> void:
	_setup_headgear_socket()
	if is_preview_avatar:
		_body.play_animation_state(&"Idle")
		nickname.visible = false
		if division_label != null:
			division_label.visible = false
		_first_person_hud.visible = false
		set_physics_process(false)
		set_process(false)
		if _spring_arm_offset != null:
			_spring_arm_offset.set_process(false)
			_spring_arm_offset.set_process_unhandled_input(false)
		apply_character_profile(profile_callsign, suit_color_id, headgear_id, division_id)
		return
	apply_character_profile(profile_callsign, suit_color_id, headgear_id, division_id)
	_body.play_animation_state(&"Idle")
	nickname.visible = true
	if division_label != null:
		division_label.visible = true
	_set_nickname_height(BASE_NICKNAME_HEIGHT)
	_setup_revive_area()
	_setup_carry_pivots()
	if is_multiplayer_authority():
		_setup_fp_hazmat_arms()
	if is_multiplayer_authority() and _spring_arm_offset:
		_spring_arm_offset.perspective_changed.connect(_on_camera_perspective_changed)
		_on_camera_perspective_changed(_spring_arm_offset.is_first_person)
	if is_multiplayer_authority() and multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		call_deferred("_send_local_profile_to_server")


func _setup_revive_area() -> void:
	_revive_area = get_node_or_null("ReviveArea") as Area3D
	if _revive_area != null:
		return
	_revive_area = Area3D.new()
	_revive_area.name = "ReviveArea"
	_revive_area.collision_layer = 4
	_revive_area.collision_mask = 0
	_revive_area.monitoring = false
	_revive_area.monitorable = is_downed
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.85
	shape.shape = sphere
	shape.position = Vector3(0.0, 0.7, 0.0)
	_revive_area.add_child(shape)
	add_child(_revive_area)


func _setup_carry_pivots() -> void:
	var cam := get_camera()
	if cam != null:
		_carry_pivot = Node3D.new()
		_carry_pivot.name = "CarryPivot"
		_carry_pivot.position = Vector3(-0.30, -0.26, -0.52)
		cam.add_child(_carry_pivot)
		_carry_model_root = Node3D.new()
		_carry_model_root.name = "CarryModelRoot"
		_carry_pivot.add_child(_carry_model_root)

	if _body != null:
		_world_carry_pivot = Node3D.new()
		_world_carry_pivot.name = "WorldCarryPivot"
		_world_carry_pivot.position = Vector3(0.0, 1.05, -0.45)
		_body.add_child(_world_carry_pivot)
		_world_carry_model_root = Node3D.new()
		_world_carry_model_root.name = "WorldCarryModelRoot"
		_world_carry_pivot.add_child(_world_carry_model_root)

	_update_carry_visuals()


func _update_carry_visuals() -> void:
	var has_loot := not carried_loot_name.is_empty()
	var show_fp := _is_local_first_person()
	if has_loot:
		var key := "%d:%s" % [1 if carrying_heavy_loot else 0, carried_loot_name]
		if key != _built_carry_key:
			_built_carry_key = key
			if _carry_model_root != null:
				for child in _carry_model_root.get_children():
					_carry_model_root.remove_child(child)
					child.queue_free()
				_carry_model_root.add_child(LootModelFactory.build_loot_model(carried_loot_name, carrying_heavy_loot, 0.58, false))
			if _world_carry_model_root != null:
				for child in _world_carry_model_root.get_children():
					_world_carry_model_root.remove_child(child)
					child.queue_free()
				_world_carry_model_root.add_child(LootModelFactory.build_loot_model(carried_loot_name, carrying_heavy_loot, 0.82, false))
	else:
		_built_carry_key = ""

	if _carry_model_root != null:
		_carry_model_root.visible = has_loot and show_fp
	if _world_carry_model_root != null:
		_world_carry_model_root.visible = has_loot and not show_fp


func _on_camera_perspective_changed(first_person: bool) -> void:
	if not is_multiplayer_authority():
		return
	_body.visible = true
	_bottom_mesh.visible = not first_person
	_chest_mesh.visible = not first_person
	_face_mesh.visible = not first_person
	_limbs_head_mesh.visible = not first_person
	nickname.visible = not first_person
	if division_label != null:
		division_label.visible = not first_person
	if _headgear_socket != null:
		_headgear_socket.visible = not first_person
	for strip in _shoulder_strips:
		if strip != null:
			strip.visible = not first_person
	_first_person_hud.visible = false
	for bone_name in FIRST_PERSON_HIDDEN_BONES:
		var bone_index := _skeleton.find_bone(bone_name)
		if bone_index >= 0:
			_skeleton.set_bone_pose_scale(bone_index, Vector3.ZERO if first_person else Vector3.ONE)
	_update_carry_visuals()


func _physics_process(delta: float) -> void:
	if not multiplayer.has_multiplayer_peer() or not is_multiplayer_authority():
		return

	var current_scene := get_tree().get_current_scene()
	var should_freeze := is_downed
	if current_scene:
		if current_scene.has_method("is_gameplay_input_blocked") and current_scene.is_gameplay_input_blocked():
			should_freeze = true
		elif current_scene.has_method("is_chat_visible") and current_scene.is_chat_visible():
			should_freeze = true

	if is_hiding:
		_freeze()
		_recover_stamina(delta)
		if not should_freeze:
			_handle_hiding_input()
		return

	if should_freeze:
		if _charging_requested:
			_charging_requested = false
			var fl := get_shared_flashlight()
			if fl != null and fl.holder_peer_id == multiplayer.get_unique_id():
				fl.request_set_charging.rpc_id(1, false)
		if _reviving_target_peer_id != 0:
			_reviving_target_peer_id = 0
			var rm := get_round_manager()
			if rm != null:
				rm.request_set_reviving.rpc_id(1, 0)
		_freeze()
		_apply_gravity(delta)
		move_and_slide()
		_request_animation(_body.get_movement_animation(velocity))
		return

	_handle_flashlight_and_interact()

	if is_on_floor():
		if Input.is_action_just_pressed("jump"):
			velocity.y = JUMP_VELOCITY
			_request_animation(&"Jump", true)
	else:
		_apply_gravity(delta)

	_update_stamina(delta)
	_move(delta)
	var collided := move_and_slide()
	if collided:
		_push_collided_items()

	if carrying_heavy_loot and is_on_floor():
		var horiz_speed := Vector2(velocity.x, velocity.z).length()
		if horiz_speed > 0.5:
			_heavy_step_timer += delta
			if _heavy_step_timer >= 0.65:
				_heavy_step_timer = 0.0
				var round_mgr := get_node_or_null("/root/Level/RoundManager") as RoundManager
				if round_mgr != null:
					round_mgr.request_heavy_footstep_noise.rpc_id(1)
		else:
			_heavy_step_timer = 0.0
	else:
		_heavy_step_timer = 0.0

	if is_on_floor():
		var step_speed := Vector2(velocity.x, velocity.z).length()
		if step_speed > 0.6:
			var interval := 0.65 if carrying_heavy_loot else (0.33 if (can_sprint and Input.is_action_pressed("shift")) else 0.48)
			_footstep_timer += delta
			if _footstep_timer >= interval:
				_footstep_timer = 0.0
				_play_footstep_sfx(carrying_heavy_loot)
		else:
			_footstep_timer = 0.25
	else:
		_footstep_timer = 0.25

	_request_animation(_body.get_movement_animation(velocity))


func _play_footstep_sfx(is_heavy: bool) -> void:
	if AudioManager == null:
		return
	if is_heavy:
		AudioManager.play_sfx_3d(&"sfx_footstep_heavy", global_position, 18.0, 0.08, -2.0)
	else:
		AudioManager.play_sfx_3d(&"sfx_footstep_normal", global_position, 12.0, 0.08, -5.0)


func _apply_gravity(delta: float) -> void:
	if is_on_floor():
		return
	var gravity_multiplier := FALL_GRAVITY_MULTIPLIER if velocity.y < 0 else 1.0
	velocity.y -= gravity * gravity_multiplier * delta


func _request_animation(state: StringName, restart: bool = false) -> void:
	if not ALLOWED_ANIMATION_STATES.has(state):
		return
	if not restart and _last_requested_animation == state:
		return
	_last_requested_animation = state
	_body.play_animation_state(state, restart)
	if multiplayer.is_server():
		request_animation_state(state)
	else:
		request_animation_state.rpc_id(1, state)


@rpc("any_peer", "call_local", "reliable")
func request_animation_state(state: StringName) -> void:
	if not multiplayer.is_server() or not _is_owner_request():
		return
	if not ALLOWED_ANIMATION_STATES.has(state):
		return
	if not _server_consume_animation_request_token():
		return
	_server_publish_animation(state)


func _server_consume_animation_request_token() -> bool:
	var now := Time.get_ticks_msec()
	if _last_server_animation_token_update_msec == 0:
		_last_server_animation_token_update_msec = now
	else:
		var elapsed_seconds := (now - _last_server_animation_token_update_msec) / 1000.0
		_server_animation_request_tokens = minf(
			SERVER_ANIMATION_REQUEST_BURST,
			_server_animation_request_tokens + elapsed_seconds * SERVER_ANIMATION_REQUESTS_PER_SECOND
		)
		_last_server_animation_token_update_msec = now

	if _server_animation_request_tokens < 1.0:
		return false
	_server_animation_request_tokens -= 1.0
	return true


func _server_publish_animation(state: StringName) -> void:
	if not multiplayer.is_server():
		return
	_animation_sequence += 1
	sync_animation_state.rpc(state, _animation_sequence)


@rpc("any_peer", "call_local", "reliable")
func sync_animation_state(state: StringName, sequence: int) -> void:
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != 1 and not (sender_id == 0 and multiplayer.is_server()):
		return
	if sequence <= _last_applied_animation_sequence:
		return
	_last_applied_animation_sequence = sequence

	if not ALLOWED_ANIMATION_STATES.has(state):
		return

	if is_multiplayer_authority():
		return
	_body.play_animation_state(state, true)


func _push_collided_items() -> void:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if c.get_collider() is RigidBody3D:
			if multiplayer.is_server():
				apply_force_to_server_object(c.get_collider().name, -c.get_normal())
			else:
				apply_force_to_server_object.rpc_id(1, c.get_collider().name, -c.get_normal())


func _process(delta: float) -> void:
	if not multiplayer.has_multiplayer_peer():
		return
	if not is_multiplayer_authority():
		if not _has_prev_remote_pos:
			_prev_remote_pos = global_position
			_has_prev_remote_pos = true
			return
		var disp := global_position - _prev_remote_pos
		_prev_remote_pos = global_position
		if delta > 0.0001:
			var r_speed := Vector2(disp.x, disp.z).length() / delta
			if r_speed > 0.8 and r_speed < 15.0 and not is_downed:
				var interval := 0.65 if carrying_heavy_loot else (0.33 if r_speed > 4.6 else 0.48)
				_remote_step_timer += delta
				if _remote_step_timer >= interval:
					_remote_step_timer = 0.0
					_play_footstep_sfx(carrying_heavy_loot)
			else:
				_remote_step_timer = 0.25
		return
	_first_person_hud.visible = false
	if _spring_arm_offset != null:
		var current_scene := get_tree().get_current_scene()
		var blocked := is_downed
		if current_scene != null and current_scene.has_method("is_gameplay_input_blocked") and current_scene.is_gameplay_input_blocked():
			blocked = true
		var strafe := 0.0 if blocked else Input.get_axis("move_left", "move_right")
		var horiz_speed := 0.0 if blocked else Vector2(velocity.x, velocity.z).length()
		var sprinting := (not blocked) and can_sprint and not is_exhausted and stamina > 0.0 and Input.is_action_pressed("shift") and horiz_speed > 0.5
		var exhaust_factor := 1.0 if is_exhausted else clampf((35.0 - stamina) / 35.0, 0.0, 1.0)
		_spring_arm_offset.update_camera_feel(delta, horiz_speed, strafe, sprinting, carrying_heavy_loot, is_on_floor(), exhaust_factor)
	if _carry_pivot and not carried_loot_name.is_empty() and _is_local_first_person():
		var spd := Vector2(velocity.x, velocity.z).length()
		var factor := clampf(spd / 5.0, 0.15, 1.3)
		_carry_bob_time += delta * (2.0 + factor * 4.5)
		var base_pos := Vector3(-0.30, -0.26, -0.52)
		var bob := Vector3(sin(_carry_bob_time * 0.5) * 0.008 * factor, sin(_carry_bob_time) * 0.012 * factor, 0.0)
		_carry_pivot.position = _carry_pivot.position.lerp(base_pos + bob, minf(1.0, delta * 12.0))
	_update_fp_hazmat_arms(delta)
	_check_out_of_bounds()


func _freeze() -> void:
	velocity.x = 0
	velocity.z = 0
	_current_speed = 0
	_request_animation(&"Idle")


func _move(delta: float, override_input: Vector2 = Vector2.INF) -> void:
	var input_direction := Vector2.ZERO
	if override_input != Vector2.INF:
		input_direction = override_input
	elif is_multiplayer_authority():
		input_direction = Input.get_vector("move_left", "move_right", "move_forward", "move_backward")

	var direction: Vector3 = transform.basis * Vector3(input_direction.x, 0, input_direction.y).normalized()

	_is_running()
	direction = direction.rotated(Vector3.UP, _spring_arm_offset.rotation.y)

	var has_input := direction.length_squared() > 0.001
	var target_horiz := Vector2(direction.x * _current_speed, direction.z * _current_speed) if has_input else Vector2.ZERO
	var rate := (GROUND_ACCEL if has_input else GROUND_DECEL) if is_on_floor() else AIR_ACCEL
	var cur_horiz := Vector2(velocity.x, velocity.z).move_toward(target_horiz, rate * delta)
	velocity.x = cur_horiz.x
	velocity.z = cur_horiz.y

	if has_input:
		_body.apply_rotation(velocity)


func _is_running() -> bool:
	if can_sprint and not is_exhausted and stamina > 0.0 and Input.is_action_pressed("shift"):
		_current_speed = SPRINT_SPEED * speed_multiplier
		return true
	_current_speed = NORMAL_SPEED * speed_multiplier
	return false


func _update_stamina(delta: float, force_sprinting: bool = false) -> void:
	if _exhausted_timer > 0.0:
		_exhausted_timer = maxf(0.0, _exhausted_timer - delta)
		if _exhausted_timer <= 0.0:
			is_exhausted = false

	var move_in := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var wants_sprint := force_sprinting or (
		can_sprint
		and not is_exhausted
		and Input.is_action_pressed("shift")
		and move_in.length() > 0.1
	)
	if wants_sprint and stamina > 0.0:
		stamina = maxf(0.0, stamina - STAMINA_DRAIN_RATE * delta)
		_stamina_regen_delay_timer = STAMINA_REGEN_DELAY
		if stamina <= 0.0:
			is_exhausted = true
			_exhausted_timer = STAMINA_EXHAUSTED_DURATION
	else:
		_recover_stamina(delta)


func _recover_stamina(delta: float) -> void:
	if _exhausted_timer > 0.0:
		_exhausted_timer = maxf(0.0, _exhausted_timer - delta)
		if _exhausted_timer <= 0.0:
			is_exhausted = false
	if _stamina_regen_delay_timer > 0.0:
		_stamina_regen_delay_timer = maxf(0.0, _stamina_regen_delay_timer - delta)
		return
	var regen_mult := 0.5 if carrying_heavy_loot else 1.0
	stamina = minf(STAMINA_MAX, stamina + STAMINA_REGEN_RATE * regen_mult * delta)


func _handle_hiding_input() -> void:
	var fl := get_shared_flashlight()
	var round_mgr := get_round_manager()
	var is_holder := fl != null and fl.holder_peer_id == multiplayer.get_unique_id()
	if Input.is_action_just_pressed("interact") and round_mgr != null:
		var locker := round_mgr.get_locker_by_id(hiding_locker_id)
		if locker != null:
			locker.request_toggle_hide.rpc_id(1)
	if is_holder and Input.is_action_just_pressed("toggle_flashlight"):
		fl.request_toggle.rpc_id(1)
	if Input.is_action_just_pressed("panic_ping") and round_mgr != null:
		round_mgr.request_panic_ping.rpc_id(1)


func get_interaction_target() -> Object:
	if interaction_raycast and interaction_raycast.is_colliding():
		return interaction_raycast.get_collider()
	return null


func get_camera() -> Camera3D:
	return get_node_or_null("SpringArmOffset/SpringArm3D/Camera3D") as Camera3D


func get_shared_flashlight() -> SharedFlashlight:
	return get_node_or_null("/root/Level/Environment/ItemContainer/SharedFlashlight") as SharedFlashlight


func get_round_manager() -> RoundManager:
	return get_node_or_null("/root/Level/RoundManager") as RoundManager


func set_proximity_terror(intensity: float) -> void:
	if _spring_arm_offset != null:
		_spring_arm_offset.set_proximity_shake(intensity)


func add_camera_trauma(amount: float) -> void:
	if _spring_arm_offset != null:
		_spring_arm_offset.add_trauma(amount)


func start_jumpscare(stalker: Node3D, duration: float = 0.85) -> void:
	if _spring_arm_offset != null:
		_spring_arm_offset.start_jumpscare(stalker, duration)


func stop_jumpscare() -> void:
	if _spring_arm_offset != null:
		_spring_arm_offset.stop_jumpscare()


func is_jumpscare_active() -> bool:
	return _spring_arm_offset != null and _spring_arm_offset.is_jumpscare_active()


@rpc("any_peer", "call_local", "reliable")
func sync_carry_state(l_name: String, l_value: int, is_heavy: bool) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if sender != 1 and not (sender == 0 and multiplayer.is_server()):
		return
	var picked_up := carried_loot_name.is_empty() and not l_name.is_empty()
	carried_loot_name = l_name
	carried_loot_value = l_value
	carrying_heavy_loot = is_heavy
	speed_multiplier = LootItem.HEAVY_SPEED_MULT if is_heavy else LootItem.LIGHT_SPEED_MULT
	can_sprint = not is_heavy
	_update_carry_visuals()
	if picked_up and AudioManager != null:
		AudioManager.play_sfx_3d(&"sfx_loot_pickup", global_position, 14.0, 0.06, 0.0)


@rpc("any_peer", "call_local", "reliable")
func teleport_to_spawn(pos: Vector3) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if sender != 1 and not (sender == 0 and multiplayer.is_server()):
		return
	_spawn_point = pos
	global_position = pos
	velocity = Vector3.ZERO
	is_downed = false
	is_hiding = false
	hiding_locker_id = ""
	stamina = STAMINA_MAX
	is_exhausted = false
	_stamina_regen_delay_timer = 0.0
	_exhausted_timer = 0.0
	var col := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col != null:
		col.disabled = false
	if _body != null:
		_body.visible = true
	if _spring_arm_offset != null:
		_spring_arm_offset.exit_locker_view()
	_reviving_target_peer_id = 0
	revive_target_peer_id = 0
	revive_progress = 0.0
	_apply_downed_visuals(false)
	if is_multiplayer_authority() and _spring_arm_offset != null:
		_on_camera_perspective_changed(_spring_arm_offset.is_first_person)


@rpc("any_peer", "call_local", "reliable")
func sync_hiding_state(locker_id: String, exit_pos: Vector3, cam_anchor: Vector3, peek_yaw: float) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if sender != 1 and not (sender == 0 and multiplayer.is_server()):
		return
	var col := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if not locker_id.is_empty():
		is_hiding = true
		hiding_locker_id = locker_id
		_locker_exit_pos = exit_pos
		velocity = Vector3.ZERO
		global_position = Vector3(cam_anchor.x, exit_pos.y, cam_anchor.z)
		if col != null:
			col.disabled = true
		if _body != null:
			_body.visible = false
		if nickname != null:
			nickname.visible = false
		if division_label != null:
			division_label.visible = false
		if _headgear_socket != null:
			_headgear_socket.visible = false
		for strip in _shoulder_strips:
			if strip != null:
				strip.visible = false
		if _carry_model_root != null:
			_carry_model_root.visible = false
		if _world_carry_model_root != null:
			_world_carry_model_root.visible = false
		if is_multiplayer_authority() and _spring_arm_offset != null:
			_spring_arm_offset.enter_locker_view(cam_anchor, peek_yaw)
	else:
		is_hiding = false
		hiding_locker_id = ""
		if col != null:
			col.disabled = false
		global_position = exit_pos
		velocity = Vector3.ZERO
		if _body != null:
			_body.visible = true
		if is_multiplayer_authority() and _spring_arm_offset != null:
			_spring_arm_offset.exit_locker_view()
			_on_camera_perspective_changed(_spring_arm_offset.is_first_person)
		else:
			if nickname != null:
				nickname.visible = true
			if division_label != null:
				division_label.visible = true
			if _headgear_socket != null:
				_headgear_socket.visible = true
			for strip in _shoulder_strips:
				if strip != null:
					strip.visible = true
			_update_carry_visuals()


@rpc("any_peer", "call_local", "reliable")
func sync_downed_state(downed: bool) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if sender != 1 and not (sender == 0 and multiplayer.is_server()):
		return
	is_downed = downed
	if downed:
		_reviving_target_peer_id = 0
		revive_target_peer_id = 0
		revive_progress = 0.0
		if is_multiplayer_authority():
			var lvl := get_node_or_null("/root/Level")
			if lvl != null and lvl.has_method("close_lore_note"):
				lvl.close_lore_note()
	_apply_downed_visuals(downed)


@rpc("any_peer", "call_local", "reliable")
func sync_revive_progress(target_id: int, progress: float) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if sender != 1 and not (sender == 0 and multiplayer.is_server()):
		return
	revive_target_peer_id = target_id
	revive_progress = progress


func _apply_downed_visuals(downed: bool) -> void:
	if _revive_area != null:
		_revive_area.set_deferred("monitorable", downed)
	if _body != null:
		_body.rotation_degrees = Vector3(-75.0, 0.0, 0.0) if downed else Vector3.ZERO
		_body.position = Vector3(0.0, 0.25, 0.0) if downed else Vector3.ZERO
	if nickname != null:
		if _base_nickname.is_empty() and not nickname.text.begins_with("[DOWNED] "):
			_base_nickname = nickname.text
		if downed:
			var base_name := _base_nickname if not _base_nickname.is_empty() else nickname.text.trim_prefix("[DOWNED] ")
			nickname.text = "[DOWNED] " + base_name
			nickname.modulate = Color(1.0, 0.25, 0.25, 1.0)
		else:
			if not _base_nickname.is_empty():
				nickname.text = _base_nickname
			nickname.modulate = Color(1.0, 1.0, 1.0, 1.0)


func _handle_flashlight_and_interact() -> void:
	var flashlight := get_shared_flashlight()
	var round_mgr := get_round_manager()
	var local_id := multiplayer.get_unique_id()
	var is_holder := flashlight != null and flashlight.holder_peer_id == local_id
	var target := get_interaction_target()

	if Input.is_action_just_pressed("interact") and target != null:
		var door := FacilityDoor.from_collider(target)
		var locker := HidingLocker.from_collider(target)
		if not is_holder and target is SharedFlashlight:
			(target as SharedFlashlight).request_pickup.rpc_id(1)
		elif door != null:
			door.request_toggle.rpc_id(1)
		elif locker != null:
			locker.request_toggle_hide.rpc_id(1)
		elif target is PowerBreaker:
			(target as PowerBreaker).request_activate.rpc_id(1)
		elif target is Gremlin:
			(target as Gremlin).request_shoo.rpc_id(1)
		elif target is Area3D and (target as Area3D).get_parent() is Gremlin:
			((target as Area3D).get_parent() as Gremlin).request_shoo.rpc_id(1)
		elif target is LootItem and carried_loot_name.is_empty():
			(target as LootItem).request_pickup.rpc_id(1)
		elif target is LoreNote and round_mgr != null:
			var note := target as LoreNote
			var lvl := get_node_or_null("/root/Level")
			if lvl != null and lvl.has_method("open_lore_note"):
				lvl.open_lore_note(note)
			round_mgr.request_collect_lore_note.rpc_id(1, note.note_id)
		elif target is Node and (target as Node).name == &"LootDepositBox" and round_mgr != null:
			round_mgr.request_deposit_loot.rpc_id(1)
		elif target is Node and (target as Node).name == &"UpgradeTerminal":
			var lvl := get_node_or_null("/root/Level")
			if lvl != null and lvl.has_method("open_upgrade_shop"):
				lvl.open_upgrade_shop()
		elif target is CctvMonitor:
			(target as CctvMonitor).request_next_channel.rpc_id(1)
		elif target is Node and (target as Node).name == &"ExtractButton" and round_mgr != null:
			round_mgr.request_extract.rpc_id(1)

	if is_holder and Input.is_action_just_pressed("toggle_flashlight"):
		flashlight.request_toggle.rpc_id(1)

	if is_holder and Input.is_action_just_pressed("slap_flashlight"):
		flashlight.request_slap.rpc_id(1)

	if is_holder and Input.is_action_just_pressed("overcharge_flashlight"):
		flashlight.request_overcharge.rpc_id(1)

	if Input.is_action_just_pressed("panic_ping") and round_mgr != null:
		round_mgr.request_panic_ping.rpc_id(1)

	if Input.is_action_just_pressed("throw_flare") and round_mgr != null and round_mgr.flare_count > 0:
		var flare_cam := get_camera()
		if flare_cam != null:
			round_mgr.request_throw_flare.rpc_id(1, flare_cam.global_position, -flare_cam.global_transform.basis.z.normalized())

	if is_holder and Input.is_action_just_pressed("throw_flashlight"):
		var cam := get_camera()
		if cam != null:
			var origin := cam.global_position
			var dir := -cam.global_transform.basis.z.normalized()
			flashlight.request_throw.rpc_id(1, origin, dir)
			play_fp_throw_animation()

	var wants_charge: bool = (
		is_holder
		and Input.is_action_pressed("interact")
		and target is Node
		and (target as Node).name == &"ChargingDock"
	)
	if flashlight != null and wants_charge != _charging_requested:
		_charging_requested = wants_charge
		flashlight.request_set_charging.rpc_id(1, wants_charge)

	var desired_revive_target := 0
	if Input.is_action_pressed("interact") and target is Area3D and (target as Area3D).name == &"ReviveArea":
		var downed_player := (target as Area3D).get_parent() as Character
		if downed_player != null and downed_player.is_downed and downed_player != self:
			desired_revive_target = str(downed_player.name).to_int()
	if desired_revive_target != _reviving_target_peer_id:
		_reviving_target_peer_id = desired_revive_target
		if round_mgr != null:
			round_mgr.request_set_reviving.rpc_id(1, desired_revive_target)


func get_interact_prompt() -> String:
	if is_downed:
		return "KAMU TUMBANG — Tunggu rekan menolong [E]"
	var flashlight := get_shared_flashlight()
	if is_hiding:
		var fl_lit := flashlight != null and flashlight.holder_peer_id == multiplayer.get_unique_id() and flashlight.is_on and flashlight.battery > 0.0
		if fl_lit:
			return "[E] Keluar Loker | [LMB] MATIKAN SENTER!"
		return "[E] Keluar Loker"
	var target := get_interaction_target()
	if target == null:
		return ""
	var round_mgr := get_round_manager()
	var door := FacilityDoor.from_collider(target)
	if door != null:
		if door.is_locked:
			return door.locked_hint
		return "[E] Tutup %s" % door.display_name if door.is_open else "[E] Buka %s" % door.display_name
	var locker := HidingLocker.from_collider(target)
	if locker != null:
		if locker.occupant_peer_id != 0:
			return "Loker Terisi"
		return "[E] Sembunyi di Loker"
	if target is PowerBreaker:
		var brk := target as PowerBreaker
		if brk.is_activated:
			return "Power Breaker Aktif (Lab B-04 Terbuka)"
		return "[E] Nyalakan Power Breaker Lab B-04"
	if target is Gremlin or (target is Area3D and (target as Area3D).get_parent() is Gremlin):
		return "[E] Usir Gremlin!"
	if target is CctvMonitor:
		return "[E] Ganti Kamera CCTV (%s)" % (target as CctvMonitor).get_channel_name()
	if target is Area3D and (target as Area3D).name == &"ReviveArea":
		var downed_player := (target as Area3D).get_parent() as Character
		if downed_player != null and downed_player.is_downed and downed_player != self:
			var t_id := str(downed_player.name).to_int()
			var clean_name := downed_player.nickname.text.trim_prefix("[DOWNED] ")
			if revive_target_peer_id == t_id and revive_progress > 0.0:
				return "[E] Menolong %s... %d%%" % [clean_name, roundi(revive_progress * 100.0)]
			return "[E] Tahan: Tolong %s (3 dtk)" % clean_name
	if target is SharedFlashlight and flashlight != null and flashlight.holder_peer_id == 0:
		return "[E] Ambil Senter"
	if target is LootItem:
		var loot := target as LootItem
		if loot.carrier_peer_id == 0:
			if not carried_loot_name.is_empty():
				return "Tangan penuh (setor loot dulu)"
			var tag := " [BERAT]" if loot.is_heavy() else ""
			return "[E] Ambil %s (+%d)%s" % [loot.loot_name, loot.score_value, tag]
	if target is LoreNote:
		var note := target as LoreNote
		if round_mgr != null and not round_mgr.is_lore_collected(note.note_id):
			return "[E] Baca Log Insiden (+%d Intel)" % note.intel_value
		return "[E] Baca Ulang Log Insiden"
	if target is Node:
		var tname := (target as Node).name
		if tname == &"ChargingDock" and flashlight != null and flashlight.holder_peer_id == multiplayer.get_unique_id():
			return "[E] Tahan: Isi Baterai"
		if tname == &"LootDepositBox":
			if not carried_loot_name.is_empty():
				return "[E] Setor %s (+%d)" % [carried_loot_name, carried_loot_value]
			return "Bawa loot ke sini untuk setor"
		if tname == &"UpgradeTerminal":
			return "[E] Buka Terminal Upgrade"
		if tname == &"ExtractButton" and round_mgr != null:
			if round_mgr.current_score < round_mgr.quota_score:
				return "Kuota belum tercapai (%d / %d)" % [round_mgr.current_score, round_mgr.quota_score]
			if not round_mgr.are_all_alive_players_in_safe_zone():
				return "Tunggu semua rekan masuk Safe Elevator"
			return "[E] EXTRACT (Selesaikan Shift)"
	return ""


func set_spawn_point(pos: Vector3) -> void:
	_spawn_point = pos


func _check_out_of_bounds() -> void:
	if global_transform.origin.y < -15.0:
		_reset_position_after_fall()


func _reset_position_after_fall() -> void:
	global_transform.origin = _spawn_point
	velocity = Vector3.ZERO


func _get_texture_from_name(color: SkinColor) -> CompressedTexture2D:
	match color:
		SkinColor.BLUE:
			return blue_texture
		SkinColor.GREEN:
			return green_texture
		SkinColor.RED:
			return red_texture
		SkinColor.YELLOW:
			return yellow_texture
		_:
			return blue_texture


func set_player_skin(skin_name: SkinColor) -> void:
	skin_color = skin_name
	var mapped_suit := 0
	match skin_name:
		SkinColor.BLUE:
			mapped_suit = 3
		SkinColor.YELLOW:
			mapped_suit = 0
		SkinColor.GREEN:
			mapped_suit = 4
		SkinColor.RED:
			mapped_suit = 2
	suit_color_id = mapped_suit
	_apply_suit_visuals(suit_color_id)


func _send_local_profile_to_server() -> void:
	if not multiplayer.has_multiplayer_peer() or multiplayer.is_server():
		return
	request_sync_profile.rpc_id(1, profile_callsign, suit_color_id, headgear_id, division_id)


@rpc("any_peer", "call_local", "reliable")
func request_sync_profile(callsign: String, suit_id: int, hg_id: int, div_id: int) -> void:
	if not multiplayer.is_server() or not _is_owner_request():
		return
	var clean_cs := Network.sanitize_nickname(callsign, "KRU-04")
	var clean_suit := clampi(suit_id, 0, 5)
	var clean_hg := clampi(hg_id, 0, 3)
	var clean_div := clampi(div_id, 0, 3)
	var peer_id := str(name).to_int()
	if Network.players.has(peer_id):
		Network.players[peer_id]["nick"] = clean_cs
		Network.players[peer_id]["suit_color_id"] = clean_suit
		Network.players[peer_id]["headgear_id"] = clean_hg
		Network.players[peer_id]["division_id"] = clean_div
	var rm := get_round_manager()
	if rm != null:
		rm.register_player(peer_id, clean_cs)
	sync_character_profile.rpc(clean_cs, clean_suit, clean_hg, clean_div)


@rpc("any_peer", "call_local", "reliable")
func sync_character_profile(callsign: String, suit_id: int, hg_id: int, div_id: int) -> void:
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != 1 and not (sender_id == 0 and multiplayer.is_server()):
		return
	apply_character_profile(callsign, suit_id, hg_id, div_id)


func apply_character_profile(callsign: String, suit_id: int, hg_id: int, div_id: int) -> void:
	var clean_cs := callsign.strip_edges()
	if not clean_cs.is_empty():
		profile_callsign = clean_cs
		_base_nickname = clean_cs
		if nickname != null:
			nickname.text = ("[DOWNED] " + clean_cs) if is_downed else clean_cs
	suit_color_id = clampi(suit_id, 0, 5)
	headgear_id = clampi(hg_id, 0, 3)
	division_id = clampi(div_id, 0, 3)
	if division_label != null:
		if SettingsManager != null:
			division_label.text = SettingsManager.get_division_name(division_id)
		else:
			var fallback_divs := ["DIVISI SALVAGE", "TEKNISI LAPANGAN", "KEAMANAN B-04", "OPERATOR LOGISTIK"]
			division_label.text = fallback_divs[division_id]
	_apply_suit_visuals(suit_color_id)
	_rebuild_headgear(headgear_id)
	_refresh_profile_visibility()


func _refresh_profile_visibility() -> void:
	var hide_for_fp := (not is_preview_avatar) and _is_local_first_person()
	if _headgear_socket != null:
		_headgear_socket.visible = (not hide_for_fp) and (not is_hiding)
	if nickname != null:
		nickname.visible = (not is_preview_avatar) and (not hide_for_fp) and (not is_hiding)
	if division_label != null:
		division_label.visible = (not is_preview_avatar) and (not hide_for_fp) and (not is_hiding)


func _apply_suit_visuals(suit_id: int) -> void:
	var chest_col := Color(0.68, 0.56, 0.16, 1.0)
	var strip_col := Color(0.95, 0.78, 0.22, 1.0)
	var sleeve_col := Color(0.68, 0.56, 0.16, 1.0)
	var bottom_col := Color(0.14, 0.13, 0.10, 1.0)
	if SettingsManager != null:
		var preset := SettingsManager.get_suit_preset(suit_id)
		chest_col = preset.get("chest", chest_col)
		strip_col = preset.get("strip", strip_col)
		sleeve_col = preset.get("sleeve", sleeve_col)
		bottom_col = preset.get("bottom", bottom_col)

	var mat_bottom := StandardMaterial3D.new()
	mat_bottom.albedo_color = bottom_col
	mat_bottom.roughness = 0.86
	mat_bottom.metallic = 0.08
	if _bottom_mesh:
		_bottom_mesh.set_surface_override_material(0, mat_bottom)

	var mat_chest := StandardMaterial3D.new()
	mat_chest.albedo_color = chest_col
	mat_chest.roughness = 0.78
	mat_chest.metallic = 0.14
	if _chest_mesh:
		_chest_mesh.set_surface_override_material(0, mat_chest)

	var mat_limbs := StandardMaterial3D.new()
	mat_limbs.albedo_color = sleeve_col.darkened(0.28)
	mat_limbs.roughness = 0.68
	mat_limbs.metallic = 0.24
	if _limbs_head_mesh:
		_limbs_head_mesh.set_surface_override_material(0, mat_limbs)

	var mat_visor := StandardMaterial3D.new()
	mat_visor.albedo_color = Color(0.95, 0.72, 0.22, 1.0)
	mat_visor.roughness = 0.20
	mat_visor.metallic = 0.45
	mat_visor.emission_enabled = true
	mat_visor.emission = Color(0.98, 0.72, 0.20, 1.0)
	mat_visor.emission_energy_multiplier = 1.2
	if _face_mesh:
		_face_mesh.set_surface_override_material(0, mat_visor)

	if _fp_suit_mat != null:
		_fp_suit_mat.albedo_color = sleeve_col

	_ensure_shoulder_strips(strip_col)


func _setup_headgear_socket() -> void:
	if _headgear_socket != null:
		return
	var head_attach := get_node_or_null("GodotRobot3D/RobotArmature/Skeleton3D/HeadAttach") as Node3D
	if head_attach != null:
		_headgear_socket = head_attach.get_node_or_null("HeadgearSocket") as Node3D
		if _headgear_socket == null:
			_headgear_socket = Node3D.new()
			_headgear_socket.name = "HeadgearSocket"
			head_attach.add_child(_headgear_socket)
	elif _body != null:
		_headgear_socket = Node3D.new()
		_headgear_socket.name = "HeadgearSocket"
		_headgear_socket.position = Vector3(0.0, 1.0, 0.0)
		_body.add_child(_headgear_socket)


func _add_hg_box(sz: Vector3, pos: Vector3, rot_deg: Vector3, mat: Material, mname: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = mname
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.layers = 1
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_headgear_socket.add_child(mi)
	return mi


func _add_hg_cyl(r: float, h: float, pos: Vector3, rot_deg: Vector3, mat: Material, mname: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = mname
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = 12
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.layers = 1
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_headgear_socket.add_child(mi)
	return mi


func _rebuild_headgear(hg_id: int) -> void:
	if _headgear_socket == null:
		_setup_headgear_socket()
	if _headgear_socket == null:
		return
	for ch in _headgear_socket.get_children():
		_headgear_socket.remove_child(ch)
		ch.queue_free()

	var mat_dark := StandardMaterial3D.new()
	mat_dark.albedo_color = Color(0.10, 0.11, 0.13, 1.0)
	mat_dark.roughness = 0.55
	mat_dark.metallic = 0.45

	var mat_yellow := StandardMaterial3D.new()
	mat_yellow.albedo_color = Color(0.90, 0.68, 0.12, 1.0)
	mat_yellow.roughness = 0.36
	mat_yellow.metallic = 0.12

	var mat_amber_glass := StandardMaterial3D.new()
	mat_amber_glass.albedo_color = Color(0.94, 0.66, 0.16, 1.0)
	mat_amber_glass.roughness = 0.18
	mat_amber_glass.metallic = 0.60
	mat_amber_glass.emission_enabled = true
	mat_amber_glass.emission = Color(0.92, 0.62, 0.14, 1.0)
	mat_amber_glass.emission_energy_multiplier = 0.55

	var mat_nvg := StandardMaterial3D.new()
	mat_nvg.albedo_color = Color(0.14, 0.92, 0.36, 1.0)
	mat_nvg.roughness = 0.15
	mat_nvg.emission_enabled = true
	mat_nvg.emission = Color(0.18, 0.95, 0.36, 1.0)
	mat_nvg.emission_energy_multiplier = 1.65

	match clampi(hg_id, 0, 3):
		0:
			# Visor Standar
			_add_hg_box(Vector3(0.64, 0.20, 0.10), Vector3(0.0, 0.44, 0.35), Vector3(-6, 0, 0), mat_amber_glass, "StandardVisorPlate")
			_add_hg_box(Vector3(0.08, 0.14, 0.16), Vector3(-0.34, 0.44, 0.28), Vector3.ZERO, mat_dark, "VisorClipL")
			_add_hg_box(Vector3(0.08, 0.14, 0.16), Vector3(0.34, 0.44, 0.28), Vector3.ZERO, mat_dark, "VisorClipR")
		1:
			# Helm Proyek
			var dome := MeshInstance3D.new()
			dome.name = "HardHatDome"
			var sm := SphereMesh.new()
			sm.radius = 0.44
			sm.height = 0.56
			sm.radial_segments = 16
			sm.rings = 8
			dome.mesh = sm
			dome.material_override = mat_yellow
			dome.position = Vector3(0.0, 0.62, 0.0)
			dome.scale = Vector3(1.0, 0.85, 1.06)
			dome.layers = 1
			dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_headgear_socket.add_child(dome)
			_add_hg_box(Vector3(0.12, 0.12, 0.72), Vector3(0.0, 0.79, 0.0), Vector3.ZERO, mat_yellow, "HardHatRidge")
			_add_hg_box(Vector3(0.66, 0.05, 0.30), Vector3(0.0, 0.56, 0.36), Vector3(10, 0, 0), mat_yellow, "HardHatBrim")
			_add_hg_box(Vector3(0.18, 0.10, 0.10), Vector3(0.0, 0.64, 0.44), Vector3.ZERO, mat_dark, "HardHatLampMount")
		2:
			# Masker Gas B-04
			_add_hg_box(Vector3(0.46, 0.26, 0.24), Vector3(0.0, 0.24, 0.36), Vector3(6, 0, 0), mat_dark, "RespiratorBody")
			_add_hg_cyl(0.10, 0.20, Vector3(-0.22, 0.19, 0.44), Vector3(90, 0, 26), mat_dark, "FilterL")
			_add_hg_cyl(0.10, 0.20, Vector3(0.22, 0.19, 0.44), Vector3(90, 0, -26), mat_dark, "FilterR")
			_add_hg_cyl(0.106, 0.045, Vector3(-0.25, 0.19, 0.50), Vector3(90, 0, 26), mat_yellow, "FilterBandL")
			_add_hg_cyl(0.106, 0.045, Vector3(0.25, 0.19, 0.50), Vector3(90, 0, -26), mat_yellow, "FilterBandR")
			_add_hg_cyl(0.095, 0.06, Vector3(-0.14, 0.43, 0.36), Vector3(90, 0, 0), mat_amber_glass, "GasLensL")
			_add_hg_cyl(0.095, 0.06, Vector3(0.14, 0.43, 0.36), Vector3(90, 0, 0), mat_amber_glass, "GasLensR")
		3:
			# NVG Goggles
			_add_hg_box(Vector3(0.76, 0.10, 0.72), Vector3(0.0, 0.54, 0.0), Vector3.ZERO, mat_dark, "NvgStrap")
			_add_hg_box(Vector3(0.32, 0.14, 0.18), Vector3(0.0, 0.54, 0.35), Vector3.ZERO, mat_dark, "NvgMount")
			for i in range(4):
				var ox := -0.21 + float(i) * 0.14
				var oy := 0.45 if (i == 1 or i == 2) else 0.42
				_add_hg_cyl(0.055, 0.20, Vector3(ox, oy, 0.44), Vector3(90, 0, 0), mat_dark, "NvgTube_%d" % i)
				_add_hg_cyl(0.042, 0.03, Vector3(ox, oy, 0.54), Vector3(90, 0, 0), mat_nvg, "NvgLens_%d" % i)


func _ensure_shoulder_strips(strip_col: Color) -> void:
	var mat_strip := StandardMaterial3D.new()
	mat_strip.albedo_color = strip_col
	mat_strip.roughness = 0.42
	mat_strip.emission_enabled = true
	mat_strip.emission = strip_col
	mat_strip.emission_energy_multiplier = 0.55

	if _shoulder_strips.is_empty():
		var defs := [
			["ShoulderStripL", &"shoulder.L", Vector3(-0.26, 1.24, 0.0)],
			["ShoulderStripR", &"shoulder.R", Vector3(0.26, 1.24, 0.0)],
		]
		for d in defs:
			var strip_name: String = d[0]
			var bone_name: StringName = d[1]
			var fallback_pos: Vector3 = d[2]
			var mi := MeshInstance3D.new()
			mi.name = strip_name
			var box := BoxMesh.new()
			box.size = Vector3(0.11, 0.036, 0.16)
			mi.mesh = box
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.material_override = mat_strip
			if _skeleton != null and _skeleton.find_bone(bone_name) >= 0:
				var attach := BoneAttachment3D.new()
				attach.name = strip_name + "Attach"
				attach.bone_name = bone_name
				_skeleton.add_child(attach)
				mi.position = Vector3(0.0, 0.08, 0.0)
				attach.add_child(mi)
			elif _body != null:
				mi.position = fallback_pos
				_body.add_child(mi)
			_shoulder_strips.append(mi)
	else:
		for strip in _shoulder_strips:
			if strip != null:
				strip.material_override = mat_strip

	var show_strips := not _is_local_first_person()
	for strip in _shoulder_strips:
		if strip != null:
			strip.visible = show_strips


func _set_mesh_texture(mesh_instance: MeshInstance3D, texture: CompressedTexture2D) -> void:
	if mesh_instance:
		var new_material := StandardMaterial3D.new()
		new_material.albedo_texture = texture
		mesh_instance.set_surface_override_material(0, new_material)


func _is_owner_request() -> bool:
	var sender := multiplayer.get_remote_sender_id()
	return sender == get_multiplayer_authority() or (sender == 0 and multiplayer.is_server())


func _set_nickname_height(height: float) -> void:
	var nickname_position := nickname.position
	nickname_position.y = height
	nickname.position = nickname_position
	if division_label != null:
		var div_pos := division_label.position
		div_pos.y = height - 0.18
		division_label.position = div_pos


func apply_synced_nickname_height(height: float) -> void:
	if not nickname:
		return
	var hide_for_fp := (not is_preview_avatar) and _is_local_first_person()
	nickname.visible = not hide_for_fp and not is_hiding
	if division_label != null:
		division_label.visible = not hide_for_fp and not is_hiding
	if height > -INF and height < INF:
		_set_nickname_height(maxf(BASE_NICKNAME_HEIGHT, height))
	else:
		_set_nickname_height(BASE_NICKNAME_HEIGHT)


func _setup_fp_hazmat_arms() -> void:
	if _fp_right_arm != null or hand_pivot == null:
		return
	var mat_suit := StandardMaterial3D.new()
	var sleeve_col := Color(0.68, 0.56, 0.16, 1.0)
	if SettingsManager != null:
		sleeve_col = SettingsManager.get_suit_preset(suit_color_id).get("sleeve", sleeve_col)
	mat_suit.albedo_color = sleeve_col
	mat_suit.roughness = 0.86
	mat_suit.metallic = 0.04
	const ROUGH_PATH := "res://assets/textures/pbr/concrete_walls/roughness.jpg"
	if ResourceLoader.exists(ROUGH_PATH):
		mat_suit.roughness_texture = load(ROUGH_PATH) as Texture2D
	_fp_suit_mat = mat_suit

	var mat_glove := StandardMaterial3D.new()
	mat_glove.albedo_color = Color(0.08, 0.085, 0.095, 1.0)
	mat_glove.roughness = 0.42
	mat_glove.metallic = 0.15

	var mat_cuff := StandardMaterial3D.new()
	mat_cuff.albedo_color = Color(0.14, 0.14, 0.15, 1.0)
	mat_cuff.roughness = 0.72

	_fp_right_arm = Node3D.new()
	_fp_right_arm.name = "FpRightArm"
	_fp_right_arm.position = _fp_right_arm_base_pos
	_fp_right_arm.rotation = _fp_right_arm_base_rot
	_fp_right_arm.visible = false
	hand_pivot.add_child(_fp_right_arm)

	_add_fp_limb_mesh(_fp_right_arm, "RightSleeve", Vector3(0.095, 0.095, 0.42), Vector3(0.03, -0.025, 0.19), Vector3(PI * 0.5, 0.0, 0.0), mat_suit, true)
	_add_fp_limb_mesh(_fp_right_arm, "RightCuff", Vector3(0.102, 0.102, 0.055), Vector3(0.015, -0.008, -0.025), Vector3(PI * 0.5, 0.0, 0.0), mat_cuff, true)
	_add_fp_limb_mesh(_fp_right_arm, "RightPalm", Vector3(0.088, 0.082, 0.115), Vector3(-0.02, 0.012, -0.10), Vector3(PI * 0.5, 0.0, 0.0), mat_glove, true)
	_add_fp_limb_mesh(_fp_right_arm, "RightThumb", Vector3(0.032, 0.032, 0.075), Vector3(-0.048, 0.052, -0.105), Vector3(PI * 0.5 + 0.15, 0.3, 0.0), mat_glove, true)
	_add_fp_limb_mesh(_fp_right_arm, "RightFingers", Vector3(0.072, 0.052, 0.068), Vector3(-0.025, 0.036, -0.15), Vector3(0.35, 0.0, PI * 0.5), mat_glove, true)

	var cam := get_camera()
	if cam != null:
		_fp_left_slap_arm = Node3D.new()
		_fp_left_slap_arm.name = "FpLeftSlapArm"
		_fp_left_slap_arm.position = Vector3(-0.55, -0.34, -0.36)
		_fp_left_slap_arm.rotation = Vector3(0.0, -0.45, 0.45)
		_fp_left_slap_arm.visible = false
		cam.add_child(_fp_left_slap_arm)
		_add_fp_limb_mesh(_fp_left_slap_arm, "LeftSleeve", Vector3(0.095, 0.095, 0.34), Vector3(0.0, 0.0, 0.18), Vector3(PI * 0.5, 0.0, 0.0), mat_suit, true)
		_add_fp_limb_mesh(_fp_left_slap_arm, "LeftCuff", Vector3(0.10, 0.10, 0.045), Vector3(0.0, 0.0, 0.0), Vector3(PI * 0.5, 0.0, 0.0), mat_cuff, true)
		_add_fp_limb_mesh(_fp_left_slap_arm, "LeftOpenPalm", Vector3(0.095, 0.032, 0.12), Vector3(0.0, 0.0, -0.07), Vector3(0.1, 0.0, 0.25), mat_glove, false)


func _add_fp_limb_mesh(parent: Node3D, m_name: String, sz: Vector3, pos: Vector3, rot: Vector3, mat: Material, rounded: bool = false) -> void:
	var mi := MeshInstance3D.new()
	mi.name = m_name
	if rounded:
		var cap := CapsuleMesh.new()
		cap.radius = sz.x * 0.5
		cap.height = maxf(sz.z, cap.radius * 2.0 + 0.005)
		cap.radial_segments = 12
		cap.rings = 4
		mi.mesh = cap
	else:
		var box := BoxMesh.new()
		box.size = sz
		mi.mesh = box
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	# Visual layer 2 is rendered ONLY by the local player's FP camera (cull_mask=3).
	mi.layers = 2
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _update_fp_hazmat_arms(delta: float) -> void:
	if _fp_right_arm == null:
		return
	if _fp_throw_anim_timer > 0.0:
		_fp_throw_anim_timer = maxf(0.0, _fp_throw_anim_timer - delta)
	var fl := get_shared_flashlight()
	var holding := fl != null and fl.holder_peer_id == multiplayer.get_unique_id()
	var show_arm := _is_local_first_person() and not is_downed and not is_hiding and (holding or _fp_throw_anim_timer > 0.0)
	_fp_right_arm.visible = show_arm
	if not show_arm:
		return
	if _fp_throw_anim_timer <= 0.0 and (_fp_arm_tween == null or not _fp_arm_tween.is_valid()):
		var spd := Vector2(velocity.x, velocity.z).length()
		var factor := clampf(spd / 5.5, 0.18, 1.4)
		_fp_arm_sway_time += delta * (2.2 + factor * 5.0)
		var sway := Vector3(sin(_fp_arm_sway_time * 0.5) * 0.008 * factor, sin(_fp_arm_sway_time) * 0.012 * factor, 0.0)
		_fp_right_arm.position = _fp_right_arm.position.lerp(_fp_right_arm_base_pos + sway, minf(1.0, delta * 12.0))
		_fp_right_arm.rotation = _fp_right_arm.rotation.lerp(_fp_right_arm_base_rot, minf(1.0, delta * 10.0))


func play_fp_slap_animation() -> void:
	if _fp_right_arm == null:
		return
	if _fp_arm_tween != null and _fp_arm_tween.is_valid():
		_fp_arm_tween.kill()
	_fp_right_arm.position = _fp_right_arm_base_pos + Vector3(0.04, -0.025, 0.03)
	_fp_right_arm.rotation = _fp_right_arm_base_rot + Vector3(0.22, -0.25, 0.35)
	_fp_arm_tween = create_tween().set_parallel(true)
	_fp_arm_tween.tween_property(_fp_right_arm, "position", _fp_right_arm_base_pos, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_fp_arm_tween.tween_property(_fp_right_arm, "rotation", _fp_right_arm_base_rot, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	if _fp_left_slap_arm != null:
		if _fp_slap_tween != null and _fp_slap_tween.is_valid():
			_fp_slap_tween.kill()
		_fp_left_slap_arm.visible = true
		_fp_left_slap_arm.position = Vector3(-0.48, -0.28, -0.32)
		_fp_left_slap_arm.rotation = Vector3(0.15, -0.5, 0.45)
		_fp_slap_tween = create_tween()
		_fp_slap_tween.tween_property(_fp_left_slap_arm, "position", Vector3(0.14, -0.18, -0.44), 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_fp_slap_tween.parallel().tween_property(_fp_left_slap_arm, "rotation", Vector3(0.05, 0.35, -0.18), 0.11)
		_fp_slap_tween.tween_property(_fp_left_slap_arm, "position", Vector3(-0.56, -0.36, -0.34), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_fp_slap_tween.tween_callback(func() -> void:
			if _fp_left_slap_arm != null:
				_fp_left_slap_arm.visible = false
		)


func play_fp_throw_animation() -> void:
	if _fp_right_arm == null:
		return
	_fp_throw_anim_timer = 0.28
	_fp_right_arm.visible = _is_local_first_person() and not is_downed and not is_hiding
	if _fp_arm_tween != null and _fp_arm_tween.is_valid():
		_fp_arm_tween.kill()
	_fp_arm_tween = create_tween().set_parallel(true)
	_fp_arm_tween.tween_property(_fp_right_arm, "position", _fp_right_arm_base_pos + Vector3(-0.04, -0.10, -0.26), 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_fp_arm_tween.tween_property(_fp_right_arm, "rotation", _fp_right_arm_base_rot + Vector3(-0.65, -0.15, 0.0), 0.14)


func _is_local_first_person() -> bool:
	return (not is_preview_avatar) and multiplayer.has_multiplayer_peer() and is_multiplayer_authority() and _spring_arm_offset != null and _spring_arm_offset.is_first_person


func get_current_nickname_height() -> float:
	return nickname.position.y if nickname else BASE_NICKNAME_HEIGHT


@rpc("any_peer", "call_local", "reliable")
func apply_force_to_server_object(object_name: String, normal: Vector3) -> void:
	if not multiplayer.is_server():
		return
	var object_node := get_node_or_null("/root/Level/Environment/ItemContainer")
	if object_node:
		for n in object_node.get_children():
			if n.name == object_name and n is RigidBody3D:
				n.apply_force(normal * 100)
