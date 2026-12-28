class_name CctvMonitor
extends StaticBody3D

const INTERACT_MAX_DIST: float = 3.5
const UPDATE_FPS: float = 15.0
const LOW_UPDATE_FPS: float = 5.0
const CHANNELS: Array[Dictionary] = [
	{
		"name": "CAM-01: KORIDOR UTAMA",
		"pos": Vector3(1.5, 3.3, 1.2),
		"look": Vector3(0.0, 1.4, -14.0),
	},
	{
		"name": "CAM-02: GENERATOR",
		"pos": Vector3(-11.2, 4.4, 8.8),
		"look": Vector3(-18.5, 1.2, 1.5),
	},
	{
		"name": "CAM-03: KARANTINA",
		"pos": Vector3(10.5, 4.4, -21.5),
		"look": Vector3(-2.0, 1.4, -29.0),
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
	var target_fps := UPDATE_FPS
	if SettingsManager != null and SettingsManager.graphics_quality == SettingsManager.GraphicsQuality.LOW:
		target_fps = LOW_UPDATE_FPS
	_pan_time += delta
	_frame_accum += delta
	if _frame_accum >= 1.0 / target_fps:
		_frame_accum = 0.0
		security_camera.rotation = Vector3(_base_rot.x, _base_rot.y + deg_to_rad(sin(_pan_time * 0.45) * 10.0), 0.0)
		sub_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func get_channel_name() -> String:
	var idx := clampi(current_channel, 0, CHANNELS.size() - 1)
	return str(CHANNELS[idx]["name"])


func next_channel() -> void:
	var player := _get_local_player()
	if player != null and player.global_position.distance_to(global_position) > INTERACT_MAX_DIST:
		return
	_apply_channel((current_channel + 1) % CHANNELS.size())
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


func _get_local_player() -> Node3D:
	var pc := get_node_or_null("/root/Level/PlayersContainer")
	if pc == null or pc.get_child_count() == 0:
		return null
	return pc.get_child(0) as Node3D
