class_name FacilityDoor
extends Node3D

@export var door_id: String = "door_storage"
@export var display_name: String = "Pintu Gudang"
@export var starts_locked: bool = false
@export var locked_hint: String = "TERKUNCI: NYALAKAN BREAKER DI RUANG GENERATOR"
@export var open_angle_deg: float = -95.0
@export var is_one_way_shortcut: bool = false
@export var unlock_side_local_z: float = -1.0
@export var shortcut_locked_hint: String = "TERKUNCI GRENDEL DARI SISI LAIN"
@export var shortcut_unlock_prompt: String = "[E] Buka Grendel Pintasan Permanen"
@export var requires_keypad: bool = false
@export var keypad_code: String = "0214"
@export var requires_keycard: bool = false
@export var requires_power: bool = false
@export var requires_security_unlock: bool = false

var is_open: bool = false
var is_locked: bool = false

var _swing_tween: Tween = null
var _shake_tween: Tween = null
var _status_mat: StandardMaterial3D = null

@onready var hinge_pivot: Node3D = $HingePivot
@onready var door_body: StaticBody3D = $HingePivot/DoorBody
@onready var status_front: MeshInstance3D = get_node_or_null("FrameRoot/StatusLightFront") as MeshInstance3D
@onready var status_back: MeshInstance3D = get_node_or_null("FrameRoot/StatusLightBack") as MeshInstance3D


func _ready() -> void:
	if door_body != null:
		door_body.set_meta("facility_door", self)
		door_body.collision_layer = 6
		door_body.collision_mask = 0
	_status_mat = StandardMaterial3D.new()
	_status_mat.albedo_color = Color(0.85, 0.56, 0.16, 1.0)
	_status_mat.emission_enabled = true
	_status_mat.emission = Color(0.85, 0.56, 0.16, 1.0)
	_status_mat.emission_energy_multiplier = 0.8
	if status_front != null:
		status_front.material_override = _status_mat
	if status_back != null:
		status_back.material_override = _status_mat
	is_locked = (
		starts_locked
		or requires_power
		or requires_security_unlock
		or is_one_way_shortcut
		or requires_keypad
		or requires_keycard
	)
	is_open = false
	_apply_status_visual()
	if hinge_pivot != null:
		hinge_pivot.rotation_degrees.y = 0.0


static func from_collider(obj: Object) -> FacilityDoor:
	if obj is Node and (obj as Node).has_meta("facility_door"):
		return (obj as Node).get_meta("facility_door") as FacilityDoor
	return null


func reset_for_new_round() -> void:
	is_open = false
	is_locked = (
		starts_locked
		or requires_power
		or requires_security_unlock
		or is_one_way_shortcut
		or requires_keypad
		or requires_keycard
	)
	_apply_door_state(false, is_locked, false, false, true)


func can_actor_unlock_shortcut(actor: Node3D) -> bool:
	if not is_one_way_shortcut or not is_locked or actor == null:
		return false
	var local_z := to_local(actor.global_position).z
	if absf(local_z) < 0.05:
		return false
	return signf(local_z) == signf(unlock_side_local_z)


func get_interact_prompt(actor: Node3D) -> String:
	if is_locked:
		if requires_keypad:
			var rm := _get_round_manager()
			if rm != null and not rm.power_restored:
				return "KEYPAD MATI: NYALAKAN GENERATOR"
			if door_id == "door_security":
				return "[E] Keypad Pos Keamanan (Cari Kode di Sayap Timur)"
			return "[E] Keypad 4-Digit (%s)" % display_name
		if requires_security_unlock:
			var rm_sec := _get_round_manager()
			if rm_sec != null and not rm_sec.power_restored:
				return "DAYA MATI: NYALAKAN GENERATOR"
			return locked_hint
		if requires_power:
			return locked_hint
		if requires_keycard:
			return locked_hint
		if can_actor_unlock_shortcut(actor):
			return shortcut_unlock_prompt
		if is_one_way_shortcut:
			return shortcut_locked_hint
		return locked_hint
	return "[E] Tutup %s" % display_name if is_open else "[E] Buka %s" % display_name


func try_unlock_keypad(code: String) -> bool:
	if not requires_keypad:
		return false
	var rm_chk := _get_round_manager()
	if rm_chk != null and not rm_chk.power_restored:
		_play_locked_feedback()
		return false
	if code != keypad_code:
		_play_locked_feedback()
		return false
	is_locked = false
	is_open = true
	_apply_door_state(true, false, false, false, false)
	var parent_node := get_parent()
	if parent_node != null:
		for ch in parent_node.get_children():
			if ch is FacilityDoor and ch != self:
				var sib := ch as FacilityDoor
				if sib.requires_keypad and sib.keypad_code == code and sib.is_locked:
					sib.unlock_door()
	var rm := _get_round_manager()
	if rm != null and rm.has_method("on_security_keypad_unlocked"):
		rm.on_security_keypad_unlocked()
	return true


func toggle(player: Character = null) -> void:
	var rm := _get_round_manager()
	if rm != null and rm.round_state != RoundManager.RoundState.PLAYING:
		return
	var actor := player if player != null else _get_local_player()
	if actor == null or actor.is_downed or actor.is_hiding:
		return
	var d_origin := actor.global_position.distance_to(global_position)
	var d_body := actor.global_position.distance_to(door_body.global_position) if door_body != null else d_origin
	if minf(d_origin, d_body) > 3.6:
		return
	if is_locked:
		if requires_keypad:
			if rm != null and not rm.power_restored:
				_play_locked_feedback()
				return
			var lvl := get_node_or_null("/root/Level")
			if lvl != null and lvl.has_method("open_keypad_modal"):
				lvl.open_keypad_modal(self)
			return
		if requires_keycard:
			var has_card := (
				(actor is Character and (actor as Character).has_inventory_item("quarantine_keycard"))
				or (rm != null and rm.has_quarantine_keycard)
			)
			if has_card:
				is_locked = false
				is_open = true
				_apply_door_state(true, false, false, false, false)
				return
			_play_locked_feedback()
			return
		if can_actor_unlock_shortcut(actor):
			is_locked = false
			is_open = true
			if rm != null:
				rm.emit_noise(global_position, 8.0, 1)
			_apply_door_state(true, false, false, false, false)
			return
		_play_locked_feedback()
		return
	is_open = not is_open
	var hard_slam := not is_open
	if hard_slam and rm != null:
		rm.emit_noise(global_position, 10.0, 1)
	_apply_door_state(is_open, is_locked, hard_slam, false, false)


func unlock_door() -> void:
	if not is_locked:
		return
	is_locked = false
	_apply_door_state(is_open, false, false, false, false)


func force_open_by_breach() -> void:
	is_open = true
	var rm := _get_round_manager()
	if rm != null:
		rm.emit_noise(global_position, 14.0, 1)
	_apply_door_state(true, is_locked, true, true, false)


func force_phantom_slam() -> void:
	if not is_open or is_locked:
		return
	is_open = false
	_apply_door_state(false, is_locked, true, false, false)


func trigger_breach_bang() -> void:
	if AudioManager != null:
		AudioManager.play_sfx_3d(&"sfx_door_bang", global_position, 28.0, 0.08, 2.0)
	_add_local_camera_trauma(0.18, 12.0)
	if hinge_pivot == null:
		return
	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()
	var base_y := open_angle_deg if is_open else 0.0
	_shake_tween = create_tween()
	_shake_tween.tween_property(hinge_pivot, "rotation_degrees:y", base_y + 3.5, 0.04)
	_shake_tween.tween_property(hinge_pivot, "rotation_degrees:y", base_y - 3.0, 0.05)
	_shake_tween.tween_property(hinge_pivot, "rotation_degrees:y", base_y + 1.5, 0.05)
	_shake_tween.tween_property(hinge_pivot, "rotation_degrees:y", base_y, 0.06)


func _apply_door_state(open: bool, locked: bool, hard_slam: bool, is_breach: bool, instant: bool) -> void:
	is_open = open
	is_locked = locked
	_apply_status_visual()
	if hinge_pivot == null:
		return
	if _swing_tween != null and _swing_tween.is_valid():
		_swing_tween.kill()
	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()

	var target_deg := open_angle_deg if open else 0.0
	if instant:
		hinge_pivot.rotation_degrees.y = target_deg
		if door_body != null:
			door_body.collision_layer = 6
		return

	if door_body != null:
		door_body.collision_layer = 4
	var dur := 0.16 if is_breach else (0.18 if hard_slam else 0.38)
	_swing_tween = create_tween()
	var trans := Tween.TRANS_BACK if is_breach else (Tween.TRANS_QUAD if hard_slam else Tween.TRANS_CUBIC)
	var ease_t := Tween.EASE_OUT if not hard_slam else Tween.EASE_IN
	_swing_tween.tween_property(hinge_pivot, "rotation_degrees:y", target_deg, dur).set_trans(trans).set_ease(ease_t)
	_swing_tween.tween_callback(
		func() -> void:
			if door_body != null:
				door_body.collision_layer = 6
	)

	if hard_slam or is_breach:
		if AudioManager != null:
			AudioManager.play_sfx_3d(&"sfx_door_slam", global_position, 26.0, 0.06, 1.5 if is_breach else 0.5)
		_add_local_camera_trauma(0.20, 12.0)
	else:
		if AudioManager != null:
			AudioManager.play_sfx_3d(&"sfx_door_creak", global_position, 20.0, 0.08, -1.0)


func _play_locked_feedback() -> void:
	if AudioManager != null:
		AudioManager.play_sfx_3d(&"sfx_locker_toggle", global_position, 14.0, 0.04, -2.0)
	if hinge_pivot == null:
		return
	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()
	var base_y := open_angle_deg if is_open else 0.0
	_shake_tween = create_tween()
	_shake_tween.tween_property(hinge_pivot, "rotation_degrees:y", base_y + 1.5, 0.04)
	_shake_tween.tween_property(hinge_pivot, "rotation_degrees:y", base_y - 1.5, 0.04)
	_shake_tween.tween_property(hinge_pivot, "rotation_degrees:y", base_y, 0.05)


func _apply_status_visual() -> void:
	if _status_mat == null:
		return
	if is_locked:
		_status_mat.albedo_color = Color(0.95, 0.18, 0.14, 1.0)
		_status_mat.emission = Color(0.95, 0.16, 0.12, 1.0)
		_status_mat.emission_energy_multiplier = 1.4
	elif (
		(
			starts_locked
			or requires_power
			or requires_security_unlock
			or is_one_way_shortcut
			or requires_keypad
			or requires_keycard
		)
		and not is_locked
	):
		_status_mat.albedo_color = Color(0.22, 0.95, 0.42, 1.0)
		_status_mat.emission = Color(0.20, 0.92, 0.40, 1.0)
		_status_mat.emission_energy_multiplier = 1.3
	else:
		_status_mat.albedo_color = Color(0.75, 0.54, 0.20, 1.0)
		_status_mat.emission = Color(0.75, 0.50, 0.16, 1.0)
		_status_mat.emission_energy_multiplier = 0.55


func _add_local_camera_trauma(amount: float, max_dist: float) -> void:
	var lp := _get_local_player()
	if lp != null and lp.global_position.distance_to(global_position) <= max_dist:
		lp.add_camera_trauma(amount)


func _get_round_manager() -> RoundManager:
	return get_node_or_null("/root/Level/RoundManager") as RoundManager


func _get_local_player() -> Character:
	var pc := get_node_or_null("/root/Level/PlayersContainer")
	if pc == null or pc.get_child_count() == 0:
		return null
	return pc.get_child(0) as Character
