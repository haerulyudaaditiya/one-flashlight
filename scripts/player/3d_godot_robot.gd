class_name Body
extends Node3D

const LERP_VELOCITY: float = 0.15
const HAZMAT_ANIM_LIB: AnimationLibrary = preload("res://assets/characters/player/hazmat_crew/hazmat_crew_anims.res")

@export_category("Objects")
@export var _character: CharacterBody3D = null
@export var animation_player: AnimationPlayer = null

var _current_state: StringName = &""


func _ready() -> void:
	if animation_player == null:
		animation_player = _find_animation_player(self)
	if animation_player != null:
		if animation_player.has_animation_library(&""):
			animation_player.remove_animation_library(&"")
		animation_player.add_animation_library(&"", HAZMAT_ANIM_LIB)


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for ch in node.get_children():
		var found := _find_animation_player(ch)
		if found != null:
			return found
	return null


func apply_rotation(_velocity: Vector3) -> void:
	var new_rotation_y := lerp_angle(rotation.y, atan2(-_velocity.x, -_velocity.z), LERP_VELOCITY)
	rotation.y = new_rotation_y


func get_movement_animation(_velocity: Vector3) -> StringName:
	if _character != null and _character.get("is_downed") == true:
		return &"downed"

	var horiz_speed := Vector2(_velocity.x, _velocity.z).length()
	if horiz_speed > 0.25:
		if _character != null and _character.get("carrying_heavy_loot") == true:
			return &"crouch_walk"
		if (
			_character != null
			and _character.has_method("_is_running")
			and _character._is_running()
			and _character.is_on_floor()
		):
			return &"run"
		return &"walk"

	return &"idle"


func play_animation_state(state: StringName, restart: bool = false) -> void:
	if not animation_player:
		return
	if not animation_player.has_animation(state):
		return
	if not restart and _current_state == state and animation_player.is_playing():
		return
	_current_state = state
	var blend := 0.15 if state == &"downed" else 0.18
	animation_player.play(state, blend)
