class_name HidingLocker
extends Node3D

@export var locker_id: String = "locker_hallway"
@export var area_name: String = "Lorong Utama"

var is_occupied: bool = false
var entered_seen_by_enemy: bool = false

var _door_tween: Tween = null

@onready var cabinet_body: StaticBody3D = $CabinetBody
@onready var door_pivot: Node3D = $DoorPivot
@onready var camera_anchor: Marker3D = $CameraAnchor
@onready var exit_point: Marker3D = $ExitPoint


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
	is_occupied = false
	entered_seen_by_enemy = false
	_animate_door(true)


func toggle_hide(player: Character = null) -> void:
	var rm := _get_round_manager()
	if rm != null and rm.round_state != RoundManager.RoundState.PLAYING:
		return
	var actor := player if player != null else _get_local_player()
	if actor == null or actor.is_downed:
		return

	if is_occupied and actor.hiding_locker_id == locker_id:
		is_occupied = false
		entered_seen_by_enemy = false
		_animate_door(false)
		actor.set_hiding_state("", get_exit_position(), Vector3.ZERO, 0.0)
		return

	if is_occupied or actor.is_hiding:
		return
	if actor.global_position.distance_to(global_position) > 3.2:
		return

	var stalker := _get_stalker()
	entered_seen_by_enemy = (
		stalker != null
		and stalker.current_state != ShyStalker.AIState.STUNNED_SHY
		and stalker.current_state != ShyStalker.AIState.RETREAT
		and stalker.global_position.distance_to(actor.global_position) < 4.0
		and stalker._has_line_of_sight(actor)
	)
	is_occupied = true
	_animate_door(false)
	actor.set_hiding_state(locker_id, get_exit_position(), get_camera_anchor_position(), get_peek_yaw())


func force_release(teleport_to_exit: bool = true) -> void:
	if not is_occupied:
		return
	is_occupied = false
	entered_seen_by_enemy = false
	_animate_door(false)
	if teleport_to_exit:
		var actor := _get_local_player()
		if actor != null and actor.hiding_locker_id == locker_id:
			actor.set_hiding_state("", get_exit_position(), Vector3.ZERO, 0.0)


func _animate_door(instant: bool) -> void:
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


func _get_round_manager() -> RoundManager:
	return get_node_or_null("/root/Level/RoundManager") as RoundManager


func _get_stalker() -> ShyStalker:
	return get_node_or_null("/root/Level/Environment/EnemyContainer/ShyStalker") as ShyStalker


func _get_local_player() -> Character:
	var pc := get_node_or_null("/root/Level/PlayersContainer")
	if pc == null or pc.get_child_count() == 0:
		return null
	return pc.get_child(0) as Character
