class_name HidingLocker
extends Node3D

@export var locker_id: String = "locker_hallway"
@export var area_name: String = "Lorong Utama"

var occupant_peer_id: int = 0
var entered_seen_by_enemy: bool = false

var _door_tween: Tween = null

@onready var cabinet_body: StaticBody3D = $CabinetBody
@onready var door_pivot: Node3D = $DoorPivot
@onready var camera_anchor: Marker3D = $CameraAnchor
@onready var exit_point: Marker3D = $ExitPoint


func _enter_tree() -> void:
	set_multiplayer_authority(1)


func _ready() -> void:
	if cabinet_body != null:
		cabinet_body.set_meta("hiding_locker", self)
		cabinet_body.collision_layer = 6
		cabinet_body.collision_mask = 0


static func from_collider(obj: Object) -> HidingLocker:
	if obj is Node and (obj as Node).has_meta("hiding_locker"):
		return (obj as Node).get_meta("hiding_locker") as HidingLocker
	return null


func get_camera_anchor_position() -> Vector3:
	return camera_anchor.global_position if camera_anchor != null else global_position + Vector3(0.0, 1.62, 0.14)


func get_exit_position() -> Vector3:
	return exit_point.global_position if exit_point != null else global_position + Vector3(0.0, 0.1, 1.15)


func get_peek_yaw() -> float:
	if camera_anchor == null:
		return rotation.y + PI
	var fwd := -camera_anchor.global_transform.basis.z
	return atan2(-fwd.x, -fwd.z)


func reset_for_new_round() -> void:
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		return
	occupant_peer_id = 0
	entered_seen_by_enemy = false
	if multiplayer.has_multiplayer_peer():
		_sync_occupant.rpc(0, true)
	else:
		_sync_occupant(0, true)


func sync_to_peer(peer_id: int) -> void:
	if not multiplayer.has_multiplayer_peer() or not multiplayer.is_server():
		return
	_sync_occupant.rpc_id(peer_id, occupant_peer_id, true)


@rpc("any_peer", "call_local", "reliable")
func request_toggle_hide() -> void:
	if not multiplayer.is_server():
		return
	var rm := _get_round_manager()
	if rm != null and rm.round_state != RoundManager.RoundState.PLAYING:
		return
	var sender_id := _resolve_sender_id()
	var player := _get_player_by_id(sender_id)
	if player == null or player.is_downed:
		return

	if occupant_peer_id == sender_id:
		occupant_peer_id = 0
		entered_seen_by_enemy = false
		_sync_occupant.rpc(0, false)
		player.sync_hiding_state.rpc("", get_exit_position(), Vector3.ZERO, 0.0)
		return

	if occupant_peer_id != 0 or player.is_hiding:
		return
	if player.global_position.distance_to(global_position) > 3.2:
		return

	var stalker := _get_stalker()
	entered_seen_by_enemy = (
		stalker != null
		and stalker.current_state != ShyStalker.AIState.STUNNED_SHY
		and stalker.current_state != ShyStalker.AIState.RETREAT
		and stalker.global_position.distance_to(player.global_position) < 4.0
		and stalker._has_line_of_sight(player)
	)
	occupant_peer_id = sender_id
	_sync_occupant.rpc(sender_id, false)
	player.sync_hiding_state.rpc(locker_id, get_exit_position(), get_camera_anchor_position(), get_peek_yaw())


func force_release_peer(peer_id: int, teleport_to_exit: bool = true) -> void:
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		return
	if occupant_peer_id != peer_id:
		return
	occupant_peer_id = 0
	entered_seen_by_enemy = false
	if multiplayer.has_multiplayer_peer():
		_sync_occupant.rpc(0, false)
	else:
		_sync_occupant(0, false)
	if teleport_to_exit:
		var player := _get_player_by_id(peer_id)
		if player != null:
			if multiplayer.has_multiplayer_peer():
				player.sync_hiding_state.rpc("", get_exit_position(), Vector3.ZERO, 0.0)
			else:
				player.sync_hiding_state("", get_exit_position(), Vector3.ZERO, 0.0)


@rpc("authority", "call_local", "reliable")
func _sync_occupant(peer_id: int, instant: bool) -> void:
	occupant_peer_id = peer_id
	if instant or door_pivot == null:
		if door_pivot != null:
			door_pivot.rotation_degrees.y = 0.0
		return
	if AudioManager != null:
		AudioManager.play_sfx_3d(&"sfx_locker_toggle", global_position, 16.0, 0.06, -0.5)
	if _door_tween != null and _door_tween.is_valid():
		_door_tween.kill()
	_door_tween = create_tween()
	_door_tween.tween_property(door_pivot, "rotation_degrees:y", -72.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(
		Tween.EASE_OUT
	)
	_door_tween.tween_property(door_pivot, "rotation_degrees:y", 0.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(
		Tween.EASE_IN
	)


func _resolve_sender_id() -> int:
	var sender := multiplayer.get_remote_sender_id()
	if sender == 0 and multiplayer.is_server():
		return multiplayer.get_unique_id()
	return sender


func _get_round_manager() -> RoundManager:
	return get_node_or_null("/root/Level/RoundManager") as RoundManager


func _get_stalker() -> ShyStalker:
	return get_node_or_null("/root/Level/Environment/EnemyContainer/ShyStalker") as ShyStalker


func _get_player_by_id(peer_id: int) -> Character:
	var pc := get_node_or_null("/root/Level/PlayersContainer")
	if pc == null:
		return null
	return pc.get_node_or_null(str(peer_id)) as Character
