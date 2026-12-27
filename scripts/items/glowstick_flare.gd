class_name GlowstickFlare
extends RigidBody3D

const LIFETIME: float = 45.0
const FADE_WINDOW: float = 5.0
const BASE_LIGHT_ENERGY: float = 2.2
const THROW_IMPULSE: float = 8.5
const THROW_UP_IMPULSE: float = 2.0

@export var synced_position: Vector3 = Vector3.ZERO
@export var synced_rotation: Vector3 = Vector3.ZERO
@export var time_remaining: float = LIFETIME

var _pending_throw_transform: Variant = null
var _pending_throw_impulse: Vector3 = Vector3.ZERO
var _pending_throw_torque: Vector3 = Vector3.ZERO
var _tube_material: StandardMaterial3D = null

@onready var tube_mesh: MeshInstance3D = get_node_or_null("TubeMesh") as MeshInstance3D
@onready var omni_light: OmniLight3D = get_node_or_null("OmniLight3D") as OmniLight3D


func _enter_tree() -> void:
	set_multiplayer_authority(1)


func _ready() -> void:
	if tube_mesh != null:
		var base_mat := tube_mesh.get_active_material(0)
		if base_mat is StandardMaterial3D:
			_tube_material = base_mat.duplicate() as StandardMaterial3D
		else:
			_tube_material = StandardMaterial3D.new()
			_tube_material.albedo_color = Color(0.28, 1.0, 0.45, 1.0)
			_tube_material.emission_enabled = true
			_tube_material.emission = Color(0.28, 1.0, 0.45, 1.0)
			_tube_material.emission_energy_multiplier = 2.4
		tube_mesh.material_override = _tube_material

	if not multiplayer.has_multiplayer_peer() or multiplayer.is_server():
		synced_position = global_position
		synced_rotation = global_rotation
	else:
		freeze = true
		if synced_position != Vector3.ZERO:
			global_position = synced_position
		global_rotation = synced_rotation


func launch_from(spawn_xform: Transform3D, dir: Vector3) -> void:
	var safe_dir := dir.normalized() if dir.length_squared() > 0.001 else Vector3.FORWARD
	global_transform = spawn_xform
	_pending_throw_transform = spawn_xform
	_pending_throw_impulse = safe_dir * THROW_IMPULSE + Vector3.UP * THROW_UP_IMPULSE
	_pending_throw_torque = Vector3(randf_range(-4.0, 4.0), randf_range(-3.0, 3.0), randf_range(-4.0, 4.0))
	synced_position = spawn_xform.origin
	synced_rotation = spawn_xform.basis.get_euler()


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		return
	if _pending_throw_transform != null:
		state.transform = _pending_throw_transform
		state.linear_velocity = Vector3.ZERO
		state.angular_velocity = Vector3.ZERO
		apply_central_impulse(_pending_throw_impulse)
		apply_torque_impulse(_pending_throw_torque)
		_pending_throw_transform = null
		_pending_throw_impulse = Vector3.ZERO
		_pending_throw_torque = Vector3.ZERO


func _physics_process(delta: float) -> void:
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		return
	time_remaining = maxf(0.0, time_remaining - delta)
	synced_position = global_position
	synced_rotation = global_rotation
	if time_remaining <= 0.0:
		queue_free()


func _process(delta: float) -> void:
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		var t := minf(1.0, delta * 18.0)
		global_position = global_position.lerp(synced_position, t)
		var cur_b := global_transform.basis.orthonormalized()
		var target_b := Basis.from_euler(synced_rotation).orthonormalized()
		global_transform.basis = cur_b.slerp(target_b, t)

	var fade := 1.0
	if time_remaining < FADE_WINDOW:
		fade = clampf(time_remaining / FADE_WINDOW, 0.0, 1.0)
	if omni_light != null:
		omni_light.light_energy = BASE_LIGHT_ENERGY * fade
	if _tube_material != null:
		_tube_material.emission_energy_multiplier = 2.4 * fade
