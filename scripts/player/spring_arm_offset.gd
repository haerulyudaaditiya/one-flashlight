class_name SpringArmCharacter
extends Node3D

signal perspective_changed(first_person: bool)

@export var mouse_sensitivity: float = 0.004

@export_category("Objects")
@export var _spring_arm: SpringArm3D = null
@export var _first_person_anchor: Node3D = null

@export_category("Camera Perspective")
@export_range(0.0, 10.0, 0.05) var third_person_distance := 5.0
@export_range(0.0, 1.0, 0.05) var first_person_distance := 0.0
@export_range(0.0, 3.0, 0.05) var third_person_height := 2.0
@export_range(1.0, 179.0, 1.0) var third_person_fov := 75.0
@export_range(1.0, 179.0, 1.0) var first_person_fov := 76.0

var is_first_person: bool = true
var _yaw := 0.0
var _pitch := 0.0

var _breath_time: float = 0.0
var _bob_time: float = 0.0
var _bob_amount: float = 0.0
var _roll_angle: float = 0.0
var _current_fov: float = 76.0
var _proximity_shake: float = 0.0
var _trauma: float = 0.0
var _shake_time: float = 0.0
var _last_feel_speed: float = 0.0
var _last_feel_strafe: float = 0.0
var _last_feel_sprinting: bool = false
var _last_feel_heavy: bool = false
var _last_feel_on_floor: bool = true
var _exhaustion_factor: float = 0.0
var _in_locker: bool = false
var _locker_anchor_pos: Vector3 = Vector3.ZERO
var _locker_base_yaw: float = 0.0

var _jumpscare_active: bool = false
var _jumpscare_timer: float = 0.0
var _jumpscare_elapsed: float = 0.0
var _jumpscare_target: Node3D = null
var _jumpscare_light: OmniLight3D = null
var _hit_roll_punch: float = 0.0

@onready var _camera: Camera3D = _spring_arm.get_node_or_null("Camera3D") as Camera3D


func _ready() -> void:
	_yaw = rotation.y
	_pitch = _spring_arm.rotation.x if _spring_arm else 0.0
	_current_fov = first_person_fov
	if SettingsManager != null:
		mouse_sensitivity = SettingsManager.mouse_sensitivity
		if not SettingsManager.mouse_sensitivity_changed.is_connected(_on_mouse_sensitivity_changed):
			SettingsManager.mouse_sensitivity_changed.connect(_on_mouse_sensitivity_changed)
	if _camera != null and _camera.get_node_or_null("JumpscareFlashLight") == null:
		_jumpscare_light = OmniLight3D.new()
		_jumpscare_light.name = "JumpscareFlashLight"
		_jumpscare_light.visible = false
		_jumpscare_light.shadow_enabled = false
		_jumpscare_light.omni_range = 3.8
		_jumpscare_light.light_color = Color(1.0, 0.92, 0.88, 1.0)
		_jumpscare_light.light_energy = 4.0
		_camera.add_child(_jumpscare_light)
	_apply_axis_lock()
	_apply_perspective()


func _on_mouse_sensitivity_changed(value: float) -> void:
	mouse_sensitivity = value


func update_camera_feel(
	delta: float,
	horiz_speed: float,
	strafe_input: float,
	is_sprinting: bool,
	is_heavy: bool,
	on_floor: bool,
	exhaustion_factor: float = 0.0
) -> void:
	_last_feel_speed = horiz_speed
	_last_feel_strafe = strafe_input
	_last_feel_sprinting = is_sprinting
	_last_feel_heavy = is_heavy
	_last_feel_on_floor = on_floor
	_exhaustion_factor = clampf(exhaustion_factor, 0.0, 1.0)
	if delta > 0.0:
		_trauma = maxf(0.0, _trauma - delta * 1.65)


func enter_locker_view(anchor_pos: Vector3, base_yaw: float) -> void:
	_in_locker = true
	_locker_anchor_pos = anchor_pos
	_locker_base_yaw = base_yaw
	_yaw = base_yaw
	_pitch = 0.0
	_apply_axis_lock()


func exit_locker_view() -> void:
	_in_locker = false
	_apply_axis_lock()


func set_look_angles(yaw_rad: float, pitch_rad: float = 0.0) -> void:
	_yaw = wrapf(yaw_rad, -PI, PI)
	_pitch = clampf(pitch_rad, -1.35, 1.35)
	_apply_axis_lock()


func set_proximity_shake(intensity: float) -> void:
	_proximity_shake = clampf(intensity, 0.0, 1.0)


func add_trauma(amount: float) -> void:
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


func trigger_hit_roll_punch(dir: float = 0.0) -> void:
	var sign_dir := dir if absf(dir) > 0.1 else (-1.0 if randf() < 0.5 else 1.0)
	_hit_roll_punch = deg_to_rad(13.5) * sign_dir


func start_jumpscare(target_node: Node3D, duration: float = 0.85) -> void:
	_jumpscare_active = target_node != null
	_jumpscare_target = target_node
	_jumpscare_timer = maxf(0.1, duration)
	_jumpscare_elapsed = 0.0
	_trauma = 1.0
	if _jumpscare_light != null:
		_jumpscare_light.visible = _jumpscare_active


func stop_jumpscare() -> void:
	_jumpscare_active = false
	_jumpscare_target = null
	_jumpscare_timer = 0.0
	_jumpscare_elapsed = 0.0
	_hit_roll_punch = 0.0
	_trauma = 0.0
	if _jumpscare_light != null:
		_jumpscare_light.visible = false
	if _camera != null:
		_camera.position = Vector3.ZERO
		_camera.rotation = Vector3.ZERO
		_camera.fov = first_person_fov if is_first_person else third_person_fov
	_current_fov = first_person_fov if is_first_person else third_person_fov


func is_jumpscare_active() -> bool:
	return _jumpscare_active


func _process(delta: float) -> void:
	_shake_time += delta
	if _jumpscare_active:
		_process_jumpscare(delta)
		return

	_apply_axis_lock()
	var shake_scale := 0.2 if (SettingsManager != null and SettingsManager.reduce_camera_shake) else 1.0
	if _in_locker:
		if _spring_arm:
			_spring_arm.global_position = _locker_anchor_pos
		if _camera != null:
			_breath_time += delta * lerpf(1.45, 3.6, _exhaustion_factor)
			var l_breath_y := sin(_breath_time) * lerpf(0.008, 0.020, _exhaustion_factor) * shake_scale
			var l_shake := _trauma * _trauma * shake_scale
			_camera.position = Vector3(sin(_shake_time * 31.7) * 0.01 * l_shake, l_breath_y, 0.0)
			_camera.rotation = Vector3.ZERO
			_camera.fov = first_person_fov - 8.0
		return

	if is_first_person and _spring_arm and _first_person_anchor:
		_spring_arm.global_position = _first_person_anchor.global_position

	if _camera == null:
		return

	if not is_first_person:
		_camera.position = Vector3.ZERO
		_camera.rotation = Vector3.ZERO
		return

	_breath_time += delta * lerpf(1.45, 3.6, _exhaustion_factor)
	var breath_y := sin(_breath_time) * lerpf(0.008, 0.022, _exhaustion_factor)
	var breath_x := sin(_breath_time * 0.5) * lerpf(0.004, 0.010, _exhaustion_factor)

	var moving := _last_feel_on_floor and _last_feel_speed > 0.35
	var target_bob_amt := 0.0
	var bob_freq := 9.2
	var bob_amp := 0.032
	if _last_feel_heavy:
		bob_freq = 6.2
		bob_amp = 0.062
	elif _last_feel_sprinting:
		bob_freq = 12.5
		bob_amp = 0.048
	if moving:
		target_bob_amt = clampf(_last_feel_speed / 3.8, 0.35, 1.15)
		_bob_time += delta * bob_freq
	_bob_amount = lerpf(_bob_amount, target_bob_amt, minf(1.0, delta * 9.0))

	var bob_y := sin(_bob_time) * bob_amp * _bob_amount * shake_scale
	var bob_x := cos(_bob_time * 0.5) * bob_amp * 0.55 * _bob_amount * shake_scale
	var heavy_pitch_dip := (sin(_bob_time) * 0.016 - 0.012) * _bob_amount * shake_scale if _last_feel_heavy else 0.0

	var target_roll := -_last_feel_strafe * (0.036 if _last_feel_sprinting else 0.026) * shake_scale
	_roll_angle = lerpf(_roll_angle, target_roll, minf(1.0, delta * 10.0))
	_hit_roll_punch = lerpf(_hit_roll_punch, 0.0, minf(1.0, delta * 7.5))

	var target_fov := first_person_fov
	if _last_feel_heavy:
		target_fov = first_person_fov - 2.5
	elif _last_feel_sprinting and moving:
		target_fov = first_person_fov + 4.5
	_current_fov = lerpf(_current_fov, target_fov, minf(1.0, delta * 8.0))
	_camera.fov = _current_fov

	var shake_power := clampf(_proximity_shake * 0.65 + _trauma * _trauma, 0.0, 1.0) * shake_scale
	var shake_x := (sin(_shake_time * 31.7) * 0.6 + sin(_shake_time * 53.3) * 0.4) * 0.014 * shake_power
	var shake_y := (sin(_shake_time * 41.1) * 0.6 + cos(_shake_time * 61.9) * 0.4) * 0.014 * shake_power
	var shake_roll := sin(_shake_time * 29.3) * 0.018 * shake_power
	var shake_pitch := cos(_shake_time * 37.9) * 0.012 * shake_power

	_camera.position = Vector3(breath_x + bob_x + shake_x, breath_y + bob_y + shake_y, 0.0)
	_camera.rotation = Vector3(
		heavy_pitch_dip + shake_pitch, 0.0, _roll_angle + shake_roll + _hit_roll_punch * shake_scale
	)


func _process_jumpscare(delta: float) -> void:
	_jumpscare_timer -= delta
	_jumpscare_elapsed += delta
	if _jumpscare_timer <= 0.0 or _jumpscare_target == null or not is_instance_valid(_jumpscare_target):
		stop_jumpscare()
		return
	if _camera == null:
		return

	var head_pos: Vector3
	if _jumpscare_target.has_method("get_head_global_position"):
		head_pos = _jumpscare_target.call("get_head_global_position")
	else:
		head_pos = _jumpscare_target.global_position + Vector3(0.0, 1.95, 0.0)

	var player_pos := global_position
	var to_player := Vector3(player_pos.x - head_pos.x, 0.0, player_pos.z - head_pos.z)
	if to_player.length_squared() < 0.001:
		to_player = Vector3(0.0, 0.0, 1.0)
	else:
		to_player = to_player.normalized()

	var shake_scale := 0.2 if (SettingsManager != null and SettingsManager.reduce_camera_shake) else 1.0
	var shake_offset := (
		Vector3(sin(_shake_time * 83.0) * 0.065, cos(_shake_time * 71.0) * 0.056, sin(_shake_time * 67.0) * 0.036)
		* shake_scale
	)
	var lunge_t := smoothstep(0.0, 1.0, clampf(_jumpscare_elapsed / 0.45, 0.0, 1.0))
	var grab_dist := lerpf(1.60, 0.75, lunge_t)
	var cam_pos := head_pos + to_player * grab_dist + Vector3(0.0, -0.04, 0.0) + shake_offset
	_camera.global_position = cam_pos
	if cam_pos.distance_squared_to(head_pos) > 0.0004:
		_camera.look_at(head_pos, Vector3.UP)
	_camera.rotate_object_local(Vector3.FORWARD, sin(_shake_time * 61.0) * deg_to_rad(7.5) * shake_scale)
	_camera.rotate_object_local(Vector3.RIGHT, cos(_shake_time * 57.0) * deg_to_rad(5.0) * shake_scale)
	_camera.fov = lerpf(_camera.fov, 56.0, minf(1.0, delta * 18.0))

	if _jumpscare_light != null:
		_jumpscare_light.visible = true
		_jumpscare_light.light_color = Color(1.0, 0.12, 0.08, 1.0)
		var pulse := 0.5 + 0.5 * sin(_shake_time * 85.0)
		_jumpscare_light.light_energy = lerpf(0.4, 9.0, pulse)


func _unhandled_input(event: InputEvent) -> void:
	if _jumpscare_active:
		return

	var current_scene := get_tree().get_current_scene()
	if current_scene and current_scene.has_method("is_camera_input_blocked"):
		if current_scene.is_camera_input_blocked():
			return

	if event.is_action_pressed("toggle_camera"):
		if _in_locker:
			return
		is_first_person = not is_first_person
		_apply_perspective()
		perspective_changed.emit(is_first_person)
		get_viewport().set_input_as_handled()
		return

	if not (event is InputEventMouseMotion):
		return
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return

	_yaw = wrapf(_yaw - event.relative.x * mouse_sensitivity, -PI, PI)
	if _in_locker:
		var rel := wrapf(_yaw - _locker_base_yaw, -PI, PI)
		_yaw = _locker_base_yaw + clampf(rel, -deg_to_rad(32.0), deg_to_rad(32.0))
		_pitch = clampf(_pitch - event.relative.y * mouse_sensitivity, -0.35, 0.35)
	else:
		_pitch = clampf(_pitch - event.relative.y * mouse_sensitivity, -1.35, 1.35)
	_apply_axis_lock()


func _apply_axis_lock() -> void:
	rotation = Vector3(0.0, _yaw, 0.0)
	if _spring_arm:
		_spring_arm.rotation = Vector3(_pitch, 0.0, 0.0)
	if _camera:
		_camera.rotation = Vector3.ZERO


func _apply_perspective() -> void:
	if not _spring_arm:
		return
	if is_first_person:
		_spring_arm.spring_length = first_person_distance
		if _first_person_anchor:
			_spring_arm.global_position = _first_person_anchor.global_position
		if _camera:
			_camera.fov = first_person_fov
	else:
		_spring_arm.spring_length = third_person_distance
		_spring_arm.position = Vector3(0.0, third_person_height, 0.0)
		if _camera:
			_camera.fov = third_person_fov
