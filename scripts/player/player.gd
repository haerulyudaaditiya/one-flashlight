class_name Character
extends CharacterBody3D

signal inventory_changed(items: Array)

const NORMAL_SPEED: float = 3.6
const SPRINT_SPEED: float = 6.2
const SPRINT_NOISE_RADIUS: float = 13.0
const GROUND_ACCEL: float = 11.0
const GROUND_DECEL: float = 14.0
const AIR_ACCEL: float = 3.5
const STAMINA_MAX: float = 100.0
const STAMINA_DRAIN_RATE: float = 18.0
const STAMINA_REGEN_RATE: float = 16.0
const STAMINA_REGEN_DELAY: float = 0.9
const STAMINA_EXHAUSTED_DURATION: float = 1.4
const MAX_HEALTH: int = 100
const CRITICAL_HEALTH_THRESHOLD: int = 35
const CRITICAL_SPEED_MULT: float = 0.90
const HEAL_DURATION: float = 1.8
const HEAL_AMOUNT: int = 50
const HEAL_SPEED_MULT: float = 0.45
const INVENTORY_SIZE: int = 8
const JUMP_VELOCITY: float = 4.2
const FALL_GRAVITY_MULTIPLIER: float = 1.6
const ALLOWED_ANIMATION_STATES := {
	&"idle": true,
	&"walk": true,
	&"run": true,
	&"crouch_walk": true,
	&"downed": true,
}
const HAZMAT_PBR_MAT: StandardMaterial3D = preload("res://assets/characters/player/hazmat_crew/hazmat_crew_pbr.tres")
const HAZMAT_FP_ARM_SCENE: PackedScene = preload("res://assets/characters/player/hazmat_fp_arms.glb")

@export_category("Objects")
@export var _body: Node3D = null
@export var _spring_arm_offset: SpringArmCharacter = null

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var speed_multiplier: float = 1.0
var can_sprint: bool = true
var stamina: float = STAMINA_MAX
var is_exhausted: bool = false
var is_hiding: bool = false
var hiding_locker_id: String = ""
var is_downed: bool = false
var solo_injured: bool = false
var health: int = MAX_HEALTH
var is_healing: bool = false
var heal_timer: float = 0.0
var inventory: Array[Dictionary] = []
var carried_loot_name: String = ""
var carried_loot_value: int = 0
var carrying_heavy_loot: bool = false

var _current_speed: float = NORMAL_SPEED
var _stamina_regen_delay_timer: float = 0.0
var _exhausted_timer: float = 0.0
var _invulnerable_timer: float = 0.0
var _locker_exit_pos: Vector3 = Vector3.ZERO
var _spawn_point: Vector3 = Vector3(0.0, 0.1, 15.0)
var _charging_requested: bool = false
var _carry_pivot: Node3D = null
var _world_carry_pivot: Node3D = null
var _carry_model_root: Node3D = null
var _world_carry_model_root: Node3D = null
var _built_carry_key: String = ""
var _carry_bob_time: float = 0.0
var _heavy_step_timer: float = 0.0
var _footstep_timer: float = 0.25
var _last_requested_animation: StringName = &""

var _avatar_meshes: Array[MeshInstance3D] = []
var _avatar_suit_mat: StandardMaterial3D = null
var _fp_suit_mat: StandardMaterial3D = null
var _fp_right_arm: Node3D = null
var _fp_left_slap_arm: Node3D = null
var _fp_throw_anim_timer: float = 0.0
var _fp_arm_sway_time: float = 0.0
var _fp_arm_tween: Tween = null
var _fp_slap_tween: Tween = null
var _fp_right_arm_base_pos: Vector3 = Vector3(0.035, -0.030, 0.035)
var _fp_right_arm_base_rot: Vector3 = Vector3(0.14, 0.22, -0.58)

@onready var interaction_raycast: RayCast3D = $SpringArmOffset/SpringArm3D/Camera3D/InteractionRayCast
@onready var hand_pivot: Node3D = $SpringArmOffset/SpringArm3D/Camera3D/HandPivot
@onready var _hazmat_rig: Node3D = get_node_or_null("HazmatBody/HazmatRig") as Node3D
@onready var _first_person_hud: CanvasLayer = $FirstPersonHUD


func _enter_tree() -> void:
	var cam := $SpringArmOffset/SpringArm3D/Camera3D as Camera3D
	if cam != null:
		cam.current = true
		cam.cull_mask = 3


func _collect_rig_nodes(node: Node) -> void:
	if node is MeshInstance3D:
		_avatar_meshes.append(node as MeshInstance3D)
	for ch in node.get_children():
		_collect_rig_nodes(ch)


func _ready() -> void:
	_avatar_meshes.clear()
	if _hazmat_rig != null:
		_collect_rig_nodes(_hazmat_rig)
	_avatar_suit_mat = HAZMAT_PBR_MAT.duplicate() as StandardMaterial3D
	for m in _avatar_meshes:
		m.material_override = _avatar_suit_mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	_body.play_animation_state(&"idle")
	if interaction_raycast != null:
		interaction_raycast.add_exception(self)
	_setup_carry_pivots()
	_setup_fp_hazmat_arms()
	if _spring_arm_offset != null:
		_spring_arm_offset.perspective_changed.connect(_on_camera_perspective_changed)
		_on_camera_perspective_changed(_spring_arm_offset.is_first_person)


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
		_world_carry_pivot.position = Vector3(0.0, 1.05, 0.45)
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
				_carry_model_root.add_child(
					LootModelFactory.build_loot_model(carried_loot_name, carrying_heavy_loot, 0.58, false)
				)
			if _world_carry_model_root != null:
				for child in _world_carry_model_root.get_children():
					_world_carry_model_root.remove_child(child)
					child.queue_free()
				_world_carry_model_root.add_child(
					LootModelFactory.build_loot_model(carried_loot_name, carrying_heavy_loot, 0.82, false)
				)
	else:
		_built_carry_key = ""

	if _carry_model_root != null:
		_carry_model_root.visible = has_loot and show_fp
	if _world_carry_model_root != null:
		_world_carry_model_root.visible = has_loot and not show_fp


func _on_camera_perspective_changed(first_person: bool) -> void:
	_body.visible = true
	for m in _avatar_meshes:
		if m != null:
			m.visible = not first_person
	_first_person_hud.visible = false
	if interaction_raycast != null:
		var tp_dist: float = _spring_arm_offset.third_person_distance if _spring_arm_offset != null else 5.0
		interaction_raycast.target_position = (
			Vector3(0.0, 0.0, -2.5) if first_person else Vector3(0.0, 0.0, -(tp_dist + 2.8))
		)
	_update_carry_visuals()


func _physics_process(delta: float) -> void:
	if _invulnerable_timer > 0.0:
		_invulnerable_timer = maxf(0.0, _invulnerable_timer - delta)
	var current_scene := get_tree().get_current_scene()
	var should_freeze := is_downed
	if (
		current_scene != null
		and current_scene.has_method("is_gameplay_input_blocked")
		and current_scene.is_gameplay_input_blocked()
	):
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
			if fl != null and fl.is_held:
				fl.set_charging_requested(false)
		_freeze()
		_apply_gravity(delta)
		move_and_slide()
		_request_animation(_body.get_movement_animation(velocity))
		return

	_handle_flashlight_and_interact()
	if Input.is_action_just_pressed("use_medkit"):
		start_healing()
	if is_healing:
		heal_timer += delta
		if heal_timer >= HEAL_DURATION:
			is_healing = false
			heal_timer = 0.0
			if remove_inventory_item("medkit"):
				heal(HEAL_AMOUNT)

	if is_on_floor():
		if Input.is_action_just_pressed("jump"):
			velocity.y = JUMP_VELOCITY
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
				var round_mgr := get_round_manager()
				if round_mgr != null:
					round_mgr.trigger_heavy_footstep_noise()
		else:
			_heavy_step_timer = 0.0
	else:
		_heavy_step_timer = 0.0

	if is_on_floor():
		var step_speed := Vector2(velocity.x, velocity.z).length()
		if step_speed > 0.6:
			var is_sprinting_step := (
				can_sprint
				and not is_healing
				and not is_exhausted
				and stamina > 0.0
				and Input.is_action_pressed("shift")
				and not carrying_heavy_loot
			)
			var interval := 0.65 if carrying_heavy_loot else (0.33 if is_sprinting_step else 0.48)
			_footstep_timer += delta
			if _footstep_timer >= interval:
				_footstep_timer = 0.0
				_play_footstep_sfx(carrying_heavy_loot)
				if is_sprinting_step:
					var rm_step := get_round_manager()
					if rm_step != null:
						rm_step.emit_noise(global_position, SPRINT_NOISE_RADIUS, 1)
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


func _push_collided_items() -> void:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var col := c.get_collider()
		if col is RigidBody3D:
			(col as RigidBody3D).apply_force(-c.get_normal() * 100.0)


func _process(delta: float) -> void:
	_first_person_hud.visible = false
	if _spring_arm_offset != null:
		var current_scene := get_tree().get_current_scene()
		var blocked := is_downed
		if (
			current_scene != null
			and current_scene.has_method("is_gameplay_input_blocked")
			and current_scene.is_gameplay_input_blocked()
		):
			blocked = true
		var strafe := 0.0 if blocked else Input.get_axis("move_left", "move_right")
		var horiz_speed := 0.0 if blocked else Vector2(velocity.x, velocity.z).length()
		var sprinting := (
			(not blocked)
			and can_sprint
			and not is_exhausted
			and stamina > 0.0
			and Input.is_action_pressed("shift")
			and horiz_speed > 0.5
		)
		var exhaust_factor := 1.0 if is_exhausted else clampf((35.0 - stamina) / 35.0, 0.0, 1.0)
		_spring_arm_offset.update_camera_feel(
			delta, horiz_speed, strafe, sprinting, carrying_heavy_loot, is_on_floor(), exhaust_factor
		)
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
	_request_animation(&"downed" if is_downed else &"idle")


func _move(delta: float, override_input: Vector2 = Vector2.INF) -> void:
	var input_direction := (
		override_input
		if override_input != Vector2.INF
		else Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	)

	var direction: Vector3 = transform.basis * Vector3(input_direction.x, 0, input_direction.y).normalized()

	_is_running()
	direction = direction.rotated(Vector3.UP, _spring_arm_offset.rotation.y)

	var has_input := direction.length_squared() > 0.001
	var target_horiz := (
		Vector2(direction.x * _current_speed, direction.z * _current_speed) if has_input else Vector2.ZERO
	)
	var rate := (GROUND_ACCEL if has_input else GROUND_DECEL) if is_on_floor() else AIR_ACCEL
	var cur_horiz := Vector2(velocity.x, velocity.z).move_toward(target_horiz, rate * delta)
	velocity.x = cur_horiz.x
	velocity.z = cur_horiz.y

	if has_input:
		_body.apply_rotation(velocity)


func _is_running() -> bool:
	var health_mult := CRITICAL_SPEED_MULT if is_critically_injured() else 1.0
	var heal_mult := HEAL_SPEED_MULT if is_healing else 1.0
	var eff_mult := speed_multiplier * health_mult * heal_mult
	if can_sprint and not is_healing and not is_exhausted and stamina > 0.0 and Input.is_action_pressed("shift"):
		_current_speed = SPRINT_SPEED * eff_mult
		return true
	_current_speed = NORMAL_SPEED * eff_mult
	return false


func _update_stamina(delta: float, force_sprinting: bool = false) -> void:
	if _exhausted_timer > 0.0:
		_exhausted_timer = maxf(0.0, _exhausted_timer - delta)
		if _exhausted_timer <= 0.0:
			is_exhausted = false

	var move_in := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var wants_sprint := (
		force_sprinting
		or (
			can_sprint
			and not is_healing
			and not is_exhausted
			and Input.is_action_pressed("shift")
			and move_in.length() > 0.1
		)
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
	if Input.is_action_just_pressed("interact") and round_mgr != null:
		var locker := round_mgr.get_locker_by_id(hiding_locker_id)
		if locker != null:
			locker.toggle_hide(self)
	if fl != null and fl.is_held and Input.is_action_just_pressed("toggle_flashlight"):
		fl.toggle_light()


func get_interaction_target() -> Object:
	if interaction_raycast and interaction_raycast.is_colliding():
		if not _is_local_first_person():
			var hit_point: Vector3 = interaction_raycast.get_collision_point()
			if hit_point.distance_to(global_position + Vector3(0.0, 1.0, 0.0)) > 3.2:
				return null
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


func set_carry_state(l_name: String, l_value: int, is_heavy: bool) -> void:
	var picked_up := carried_loot_name.is_empty() and not l_name.is_empty()
	carried_loot_name = l_name
	carried_loot_value = l_value
	carrying_heavy_loot = is_heavy
	speed_multiplier = LootItem.HEAVY_SPEED_MULT if is_heavy else LootItem.LIGHT_SPEED_MULT
	can_sprint = not is_heavy
	_update_carry_visuals()
	if picked_up and AudioManager != null:
		AudioManager.play_sfx_3d(&"sfx_loot_pickup", global_position, 14.0, 0.06, 0.0)


func teleport_to_spawn(pos: Vector3) -> void:
	_spawn_point = pos
	global_position = pos
	velocity = Vector3.ZERO
	is_downed = false
	reset_health()
	clear_inventory()
	is_hiding = false
	hiding_locker_id = ""
	stamina = STAMINA_MAX
	is_exhausted = false
	_stamina_regen_delay_timer = 0.0
	_exhausted_timer = 0.0
	_invulnerable_timer = 0.0
	var col := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col != null:
		col.disabled = false
	if _body != null:
		_body.visible = true
	if _spring_arm_offset != null:
		_spring_arm_offset.exit_locker_view()
	_apply_downed_visuals(false)
	if _spring_arm_offset != null:
		_on_camera_perspective_changed(_spring_arm_offset.is_first_person)


func set_hiding_state(locker_id: String, exit_pos: Vector3, cam_anchor: Vector3, peek_yaw: float) -> void:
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
		if _carry_model_root != null:
			_carry_model_root.visible = false
		if _world_carry_model_root != null:
			_world_carry_model_root.visible = false
		if _spring_arm_offset != null:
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
		if _spring_arm_offset != null:
			_spring_arm_offset.exit_locker_view()
			_on_camera_perspective_changed(_spring_arm_offset.is_first_person)


func is_invulnerable() -> bool:
	return _invulnerable_timer > 0.0


func apply_hit_knockback(from_pos: Vector3, invuln_sec: float = 2.5) -> void:
	_invulnerable_timer = maxf(_invulnerable_timer, invuln_sec)
	if from_pos != Vector3.INF:
		var away := Vector3(global_position.x - from_pos.x, 0.0, global_position.z - from_pos.z)
		if away.length_squared() < 0.001:
			away = -global_transform.basis.z
		away = away.normalized()
		velocity.x = away.x * 5.8
		velocity.z = away.z * 5.8
		velocity.y = maxf(velocity.y, 1.8)
	if _spring_arm_offset != null:
		_spring_arm_offset.trigger_hit_roll_punch()
	add_camera_trauma(0.35)


func take_damage(amount: int) -> int:
	cancel_healing()
	health = maxi(0, health - amount)
	solo_injured = health < MAX_HEALTH
	return health


func heal(amount: int) -> int:
	health = mini(MAX_HEALTH, health + amount)
	solo_injured = health < MAX_HEALTH
	return health


func reset_health() -> void:
	health = MAX_HEALTH
	solo_injured = false
	cancel_healing()


func is_critically_injured() -> bool:
	return health > 0 and health <= CRITICAL_HEALTH_THRESHOLD


func can_start_healing() -> bool:
	return not is_downed and not is_hiding and not is_healing and health < MAX_HEALTH and has_inventory_item("medkit")


func start_healing() -> bool:
	if not can_start_healing():
		return false
	is_healing = true
	heal_timer = 0.0
	if AudioManager != null:
		AudioManager.play_sfx_2d(&"sfx_medkit_heal", 0.03, -4.0)
	return true


func cancel_healing() -> void:
	is_healing = false
	heal_timer = 0.0


func get_heal_progress() -> float:
	if not is_healing:
		return 0.0
	return clampf(heal_timer / HEAL_DURATION, 0.0, 1.0)


static func make_evidence_item(file_id: String, fallback_title: String = "") -> Dictionary:
	var title := fallback_title if not fallback_title.is_empty() else "Berkas Bukti B-04"
	var desc := "Dokumen internal Sub-Level B-04.\nDapat diunggah lewat Terminal Pos Keamanan."
	match file_id:
		"file_server_log":
			title = "Arsip Operasional B-04"
			desc = "Catatan pemutusan daya otomatis pukul 04:00 WIB.\nMenunjukkan penguncian lift dilakukan manual dari atas."
		"file_director_mandate":
			title = "Rekam Medis Subjek 09"
			desc = "Subjek 09 diidentifikasi sebagai Hendra, eks teknisi.\nReaksi ekstrem terhadap sorotan UV intensitas tinggi."
		"file_bio_09":
			title = "Sampel Biologis #09"
			desc = "Bukti fisik eksperimen karantina PT. Karsa.\nUnggah seluruh temuan di Pos Keamanan atau keluar lewat lift."
	return {
		"id": file_id,
		"name": title,
		"category": "evidence",
		"description": desc,
	}


static func make_keycard_item() -> Dictionary:
	return {
		"id": "quarantine_keycard",
		"name": "Kartu Akses Karantina",
		"category": "key_item",
		"description": "Kartu magnetik keamanan tingkat 3.\nMembuka pintu Zona Karantina Subjek 09.",
	}


static func make_lift_override_item() -> Dictionary:
	return {
		"id": "lift_override",
		"name": "Kunci Override Lift",
		"category": "key_item",
		"description": "Kunci darurat untuk memaksa operasi Lift Aman.\nGunakan pada panel Extract di lobi lift.",
	}


static func make_medkit_item() -> Dictionary:
	return {
		"id": "medkit",
		"name": "Kotak P3K",
		"category": "consumable",
		"description": "Perlengkapan medis standar PT. Karsa.\nMemulihkan luka sedang selama 1.8 detik (+50 HP).",
	}


func add_inventory_item(item: Dictionary) -> bool:
	if inventory.size() >= INVENTORY_SIZE:
		return false
	inventory.append(item.duplicate(true))
	inventory_changed.emit(inventory)
	return true


func has_inventory_item(item_id: String) -> bool:
	for it in inventory:
		if str(it.get("id", "")) == item_id:
			return true
	return false


func count_inventory_item(item_id: String) -> int:
	var count := 0
	for it in inventory:
		if str(it.get("id", "")) == item_id:
			count += 1
	return count


func count_inventory_category(category: String) -> int:
	var count := 0
	for it in inventory:
		if str(it.get("category", "")) == category:
			count += 1
	return count


func remove_inventory_item(item_id: String) -> bool:
	for i in range(inventory.size()):
		if str(inventory[i].get("id", "")) == item_id:
			inventory.remove_at(i)
			inventory_changed.emit(inventory)
			return true
	return false


func clear_inventory() -> void:
	inventory.clear()
	inventory_changed.emit(inventory)


func get_inventory_items() -> Array[Dictionary]:
	return inventory.duplicate(true)


func set_solo_injured(injured: bool) -> void:
	var was_injured := solo_injured
	solo_injured = injured
	if not injured:
		health = MAX_HEALTH
	elif health >= MAX_HEALTH:
		health = MAX_HEALTH - 35
	if injured and not was_injured and _invulnerable_timer <= 0.0:
		add_camera_trauma(0.35)


func set_downed_state(downed: bool) -> void:
	is_downed = downed
	if not downed:
		solo_injured = false
	if downed:
		var lvl := get_node_or_null("/root/Level")
		if lvl != null and lvl.has_method("close_lore_note"):
			lvl.close_lore_note()
	_apply_downed_visuals(downed)


func _apply_downed_visuals(downed: bool) -> void:
	if _body != null:
		_body.rotation_degrees.x = 0.0
		_body.rotation_degrees.z = 0.0
		_body.position = Vector3.ZERO
		_body.play_animation_state(&"downed" if downed else &"idle", true)


func _handle_flashlight_and_interact() -> void:
	var flashlight := get_shared_flashlight()
	var round_mgr := get_round_manager()
	var is_holder := flashlight != null and flashlight.is_held
	var target := get_interaction_target()

	if Input.is_action_just_pressed("interact") and target != null:
		var door := FacilityDoor.from_collider(target)
		var locker := HidingLocker.from_collider(target)
		if not is_holder and target is SharedFlashlight:
			(target as SharedFlashlight).try_pickup(self)
		elif door != null:
			door.toggle(self)
		elif locker != null:
			locker.toggle_hide(self)
		elif target is PowerBreaker:
			(target as PowerBreaker).activate(self)
		elif target is QuestKeyItem and round_mgr != null:
			var qk := target as QuestKeyItem
			if qk.item_id == "quarantine_keycard":
				round_mgr.collect_quarantine_keycard()
			elif qk.item_id == "lift_override":
				round_mgr.collect_lift_override()
		elif target is StoryFile and round_mgr != null:
			round_mgr.collect_story_file((target as StoryFile).file_id)
		elif target is TransmissionTerminal and round_mgr != null:
			round_mgr.start_transmission()
		elif target is MedkitPickup:
			(target as MedkitPickup).try_pickup(self)
		elif target is LoreNote and round_mgr != null:
			var note := target as LoreNote
			var lvl := get_node_or_null("/root/Level")
			if lvl != null and lvl.has_method("open_lore_note"):
				lvl.open_lore_note(note)
			round_mgr.collect_lore_note(note.note_id)
		elif target is CctvMonitor:
			(target as CctvMonitor).next_channel()
		elif target is Node and (target as Node).name == &"ExtractButton" and round_mgr != null:
			round_mgr.request_extract()

	if is_holder and Input.is_action_just_pressed("toggle_flashlight"):
		flashlight.toggle_light()

	if is_holder and Input.is_action_just_pressed("slap_flashlight"):
		flashlight.slap_flashlight()

	if is_holder and Input.is_action_just_pressed("overcharge_flashlight"):
		flashlight.trigger_overcharge()

	if is_holder and Input.is_action_just_pressed("throw_flashlight"):
		var cam := get_camera()
		if cam != null:
			var origin := cam.global_position
			var dir := -cam.global_transform.basis.z.normalized()
			flashlight.throw_flashlight(origin, dir)
			play_fp_throw_animation()

	var wants_charge: bool = (
		is_holder
		and Input.is_action_pressed("interact")
		and target is Node
		and (target as Node).name == &"ChargingDock"
	)
	if flashlight != null and wants_charge != _charging_requested:
		_charging_requested = wants_charge
		flashlight.set_charging_requested(wants_charge)


func get_interact_prompt() -> String:
	if is_downed:
		return "INSIDEN KRITIS"
	var flashlight := get_shared_flashlight()
	if is_hiding:
		var fl_lit := flashlight != null and flashlight.is_held and flashlight.is_on and flashlight.battery > 0.0
		if fl_lit:
			return "[E] Keluar Loker | [LMB] MATIKAN SENTER!"
		return "[E] Keluar Loker"
	var target := get_interaction_target()
	if target == null:
		return ""
	var round_mgr := get_round_manager()
	var door := FacilityDoor.from_collider(target)
	if door != null:
		return door.get_interact_prompt(self)
	var locker := HidingLocker.from_collider(target)
	if locker != null:
		return "Loker Terisi" if locker.is_occupied else "[E] Sembunyi di Loker"
	if target is PowerBreaker:
		var brk := target as PowerBreaker
		if brk.is_activated:
			return "Power Breaker Aktif (Daya Sektor B-04 Pulih)"
		return "[E] Nyalakan Power Breaker Daya Sektor B-04"
	if target is QuestKeyItem:
		return "[E] Ambil %s" % (target as QuestKeyItem).display_name
	if target is StoryFile:
		return "[E] Ambil %s" % (target as StoryFile).display_title
	if target is MedkitPickup:
		if inventory.size() >= INVENTORY_SIZE:
			return "Tas penuh (%d/%d)" % [inventory.size(), INVENTORY_SIZE]
		return "[E] Ambil Kotak P3K"
	if target is TransmissionTerminal and round_mgr != null:
		if round_mgr.transmission_complete:
			return "Transmisi Bukti Selesai (100%)"
		if round_mgr.transmission_active:
			return "Mengunggah Bukti PROYEK B-04... %d%%" % roundi(round_mgr.transmission_progress * 100.0)
		if round_mgr.evacuation_active and round_mgr.get_evidence_count() >= 1:
			return "[E] Unggah Bukti PROYEK B-04 (8 detik)"
		return "Terminal Transmisi Offline (Butuh Kunci Override & minimal 1 Berkas B-04)"
	if target is CctvMonitor:
		return "[E] Ganti Kamera CCTV (%s)" % (target as CctvMonitor).get_channel_name()
	if target is SharedFlashlight and flashlight != null and not flashlight.is_held:
		return "[E] Ambil Senter"
	if target is LoreNote:
		var note := target as LoreNote
		if round_mgr != null and not round_mgr.is_lore_collected(note.note_id):
			return "[E] Baca Log Insiden"
		return "[E] Baca Ulang Log Insiden"
	if target is Node:
		var tname := (target as Node).name
		if tname == &"ChargingDock" and flashlight != null and flashlight.is_held:
			return "[E] Tahan: Isi Baterai"
		if tname == &"ExtractButton" and round_mgr != null:
			if not round_mgr.power_restored:
				return "Panel Lift Mati (Pulihkan Daya di Generator)"
			if not round_mgr.can_extract_now():
				return "Panel Lift Terkunci (Butuh Kunci Override)"
			return "[E] Aktifkan Lift Evakuasi"
	return ""


func set_spawn_point(pos: Vector3) -> void:
	_spawn_point = pos


func face_direction_yaw(yaw_rad: float) -> void:
	var local_yaw := wrapf(yaw_rad - rotation.y, -PI, PI)
	if _spring_arm_offset != null:
		_spring_arm_offset.set_look_angles(local_yaw, 0.0)
	if _body != null:
		_body.rotation.y = wrapf(local_yaw + PI, -PI, PI)


func _check_out_of_bounds() -> void:
	if global_transform.origin.y < -15.0:
		_reset_position_after_fall()


func _reset_position_after_fall() -> void:
	global_transform.origin = _spawn_point
	velocity = Vector3.ZERO


func _setup_fp_hazmat_arms() -> void:
	if _fp_right_arm != null or hand_pivot == null:
		return
	_fp_suit_mat = HAZMAT_PBR_MAT.duplicate() as StandardMaterial3D
	_fp_suit_mat.albedo_color = Color(1.0, 0.98, 0.92, 1.0)
	_fp_suit_mat.roughness = 1.0
	_fp_suit_mat.metallic = 0.05
	_fp_suit_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	_fp_right_arm = Node3D.new()
	_fp_right_arm.name = "FpRightArm"
	_fp_right_arm.position = _fp_right_arm_base_pos
	_fp_right_arm.rotation = _fp_right_arm_base_rot
	_fp_right_arm.visible = false
	hand_pivot.add_child(_fp_right_arm)

	var r_model := HAZMAT_FP_ARM_SCENE.instantiate() as Node3D
	r_model.name = "HazmatFpArmModel"
	r_model.scale = Vector3(0.95, 0.95, 0.95)
	_fp_right_arm.add_child(r_model)
	_apply_fp_arm_material(r_model, _fp_suit_mat)

	var cam := get_camera()
	if cam != null:
		_fp_left_slap_arm = Node3D.new()
		_fp_left_slap_arm.name = "FpLeftSlapArm"
		_fp_left_slap_arm.position = Vector3(-0.55, -0.34, -0.36)
		_fp_left_slap_arm.rotation = Vector3(0.0, -0.45, 0.45)
		_fp_left_slap_arm.visible = false
		cam.add_child(_fp_left_slap_arm)
		var l_model := HAZMAT_FP_ARM_SCENE.instantiate() as Node3D
		l_model.name = "HazmatFpSlapArmModel"
		l_model.scale = Vector3(-0.72, 0.72, 0.72)
		_fp_left_slap_arm.add_child(l_model)
		_apply_fp_arm_material(l_model, _fp_suit_mat)


func _apply_fp_arm_material(node: Node, mat: Material) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.material_override = mat
		mi.layers = 2
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for ch in node.get_children():
		_apply_fp_arm_material(ch, mat)


func _update_fp_hazmat_arms(delta: float) -> void:
	if _fp_right_arm == null:
		return
	if _fp_throw_anim_timer > 0.0:
		_fp_throw_anim_timer = maxf(0.0, _fp_throw_anim_timer - delta)
	var fl := get_shared_flashlight()
	var holding := fl != null and fl.is_held
	var show_arm := (
		_is_local_first_person() and not is_downed and not is_hiding and (holding or _fp_throw_anim_timer > 0.0)
	)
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
	(
		_fp_arm_tween
		. tween_property(_fp_right_arm, "position", _fp_right_arm_base_pos, 0.24)
		. set_trans(Tween.TRANS_BACK)
		. set_ease(Tween.EASE_OUT)
	)
	(
		_fp_arm_tween
		. tween_property(_fp_right_arm, "rotation", _fp_right_arm_base_rot, 0.24)
		. set_trans(Tween.TRANS_BACK)
		. set_ease(Tween.EASE_OUT)
	)

	if _fp_left_slap_arm != null:
		if _fp_slap_tween != null and _fp_slap_tween.is_valid():
			_fp_slap_tween.kill()
		_fp_left_slap_arm.visible = true
		_fp_left_slap_arm.position = Vector3(-0.48, -0.28, -0.32)
		_fp_left_slap_arm.rotation = Vector3(0.15, -0.5, 0.45)
		_fp_slap_tween = create_tween()
		(
			_fp_slap_tween
			. tween_property(_fp_left_slap_arm, "position", Vector3(0.14, -0.18, -0.44), 0.11)
			. set_trans(Tween.TRANS_QUAD)
			. set_ease(Tween.EASE_IN)
		)
		_fp_slap_tween.parallel().tween_property(_fp_left_slap_arm, "rotation", Vector3(0.05, 0.35, -0.18), 0.11)
		(
			_fp_slap_tween
			. tween_property(_fp_left_slap_arm, "position", Vector3(-0.56, -0.36, -0.34), 0.18)
			. set_trans(Tween.TRANS_QUAD)
			. set_ease(Tween.EASE_OUT)
		)
		_fp_slap_tween.tween_callback(
			func() -> void:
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
	(
		_fp_arm_tween
		. tween_property(_fp_right_arm, "position", _fp_right_arm_base_pos + Vector3(-0.04, -0.10, -0.26), 0.14)
		. set_trans(Tween.TRANS_QUAD)
		. set_ease(Tween.EASE_OUT)
	)
	_fp_arm_tween.tween_property(_fp_right_arm, "rotation", _fp_right_arm_base_rot + Vector3(-0.65, -0.15, 0.0), 0.14)


func _is_local_first_person() -> bool:
	return _spring_arm_offset != null and _spring_arm_offset.is_first_person
