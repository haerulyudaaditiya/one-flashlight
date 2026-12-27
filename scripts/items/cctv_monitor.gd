class_name CctvMonitor
extends StaticBody3D

const INTERACT_MAX_DIST: float = 3.5
const UPDATE_FPS: float = 15.0
const CHANNELS: Array[Dictionary] = [
	{
		"name": "CAM-01: ATRIUM",
		"pos": Vector3(5.0, 5.4, 10.2),
		"look": Vector3(-0.5, 2.2, -1.0),
	},
	{
		"name": "CAM-02: LAB B-04",
		"pos": Vector3(-5.2, 3.3, -22.2),
		"look": Vector3(2.0, 1.4, -30.5),
	},
]

@export var current_channel: int = 0

var _frame_accum: float = 0.0
var _pan_time: float = 0.0
var _base_rot: Vector3 = Vector3.ZERO
var _screen_mat: ShaderMaterial = null

@onready var screen_mesh: MeshInstance3D = $ScreenMesh
@onready var channel_label: Label3D = $ChannelLabel
@onready var sub_viewport: SubViewport = $SubViewport
@onready var security_camera: Camera3D = $SubViewport/SecurityCamera


func _enter_tree() -> void:
	set_multiplayer_authority(1)


func _ready() -> void:
	if screen_mesh != null:
		var mat := screen_mesh.get_active_material(0)
		if mat is ShaderMaterial:
			_screen_mat = mat.duplicate() as ShaderMaterial
			screen_mesh.material_override = _screen_mat
			if sub_viewport != null:
				_screen_mat.set_shader_parameter("screen_tex", sub_viewport.get_texture())
	if security_camera != null:
		security_camera.cull_mask = 1
	_apply_channel(current_channel)
	if sub_viewport != null:
		sub_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _process(delta: float) -> void:
	if sub_viewport == null or security_camera == null:
		return
	if not is_visible_in_tree():
		return
	_pan_time += delta
	_frame_accum += delta
	if _frame_accum >= 1.0 / UPDATE_FPS:
		_frame_accum = 0.0
		security_camera.rotation = Vector3(
			_base_rot.x,
			_base_rot.y + deg_to_rad(sin(_pan_time * 0.45) * 10.0),
			0.0
		)
		sub_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func get_channel_name() -> String:
	var idx := clampi(current_channel, 0, CHANNELS.size() - 1)
	return str(CHANNELS[idx]["name"])


@rpc("any_peer", "call_local", "reliable")
func request_next_channel() -> void:
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id() if multiplayer.has_multiplayer_peer() else 1
	if sender == 0 and multiplayer.is_server():
		sender = multiplayer.get_unique_id()
	var pc := get_node_or_null("/root/Level/PlayersContainer")
	var player := pc.get_node_or_null(str(sender)) as Node3D if pc != null else null
	if player != null and player.global_position.distance_to(global_position) > INTERACT_MAX_DIST:
		return
	var next_ch := (current_channel + 1) % CHANNELS.size()
	if multiplayer.has_multiplayer_peer():
		_sync_channel.rpc(next_ch)
	else:
		_sync_channel(next_ch)


@rpc("authority", "call_local", "reliable")
func _sync_channel(ch: int) -> void:
	_apply_channel(ch)
	if AudioManager != null:
		AudioManager.play_sfx_3d(&"sfx_ui_click", global_position, 12.0, 0.05, -2.0)


func _apply_channel(ch: int) -> void:
	current_channel = clampi(ch, 0, CHANNELS.size() - 1)
	var data: Dictionary = CHANNELS[current_channel]
	if channel_label != null:
		channel_label.text = str(data["name"])
	if security_camera != null:
		var pos: Vector3 = data["pos"]
		var look: Vector3 = data["look"]
		security_camera.global_transform = Transform3D(Basis.looking_at(look - pos, Vector3.UP), pos)
		_base_rot = security_camera.rotation
	if sub_viewport != null:
		sub_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
