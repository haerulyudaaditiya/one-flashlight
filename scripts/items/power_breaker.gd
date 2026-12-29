class_name PowerBreaker
extends StaticBody3D

const BREAKER_NOISE_RADIUS: float = 24.0
const BREAKER_NOISE_PRIORITY: int = 3
const DISPATCH_MESSAGE: String = "Daya pulih. Subjek 09 aktif. Cari kode Pos Keamanan."

@export var target_door_id: String = "door_lab_b04"

var is_activated: bool = false

var _lever_tween: Tween = null
var _status_mat: StandardMaterial3D = null
var _idle_spark_timer: float = 2.4

@onready var status_light: MeshInstance3D = $StatusLight
@onready var lever_pivot: Node3D = $LeverPivot
@onready var spark_particles: CPUParticles3D = $SparkParticles


func _ready() -> void:
	collision_layer = 4
	collision_mask = 0
	_mount_polyhaven_box()
	_status_mat = StandardMaterial3D.new()
	if status_light != null:
		status_light.material_override = _status_mat
		status_light.position.z = 0.16
	if lever_pivot != null:
		lever_pivot.position.z = 0.14
	_apply_visuals(false)


func _mount_polyhaven_box() -> void:
	if get_node_or_null("PowerBoxModel") != null:
		return
	const BOX_PATH := "res://assets/models/polyhaven/power_box_01/power_box_01_1k.gltf"
	var box_model := LootModelFactory.instantiate_normalized_gltf(BOX_PATH, 0.86, false, false)
	if box_model == null:
		return
	box_model.name = "PowerBoxModel"
	add_child(box_model)
	for hide_name: String in ["PanelMesh", "HazardStrip"]:
		var n := get_node_or_null(hide_name) as Node3D
		if n != null:
			n.visible = false


func _process(delta: float) -> void:
	if is_activated or DisplayServer.get_name() == "headless":
		return
	_idle_spark_timer -= delta
	if _idle_spark_timer <= 0.0:
		_idle_spark_timer = randf_range(2.6, 4.6)
		if spark_particles != null:
			spark_particles.restart()


func reset_for_new_round() -> void:
	is_activated = false
	_apply_visuals(false)


func activate(player: Character = null) -> void:
	if is_activated:
		return
	var rm := _get_round_manager()
	if rm != null and rm.round_state != RoundManager.RoundState.PLAYING:
		return
	var actor := player if player != null else _get_local_player()
	if actor == null or actor.is_downed or actor.is_hiding:
		return
	if actor.global_position.distance_to(global_position) > 3.5:
		return

	is_activated = true
	if rm != null:
		rm.emit_noise(global_position, BREAKER_NOISE_RADIUS, BREAKER_NOISE_PRIORITY)
		rm.on_power_breaker_activated()

	_apply_visuals(true)
	if spark_particles != null:
		spark_particles.restart()
	if AudioManager != null:
		AudioManager.play_sfx_3d(&"sfx_breaker_pull", global_position, 30.0, 0.04, 1.5)
	if actor.global_position.distance_to(global_position) <= 10.0:
		actor.add_camera_trauma(0.24)

	var wake_origin := actor.global_position
	var stalker := get_node_or_null("/root/Level/Environment/EnemyContainer/ShyStalker") as ShyStalker
	var hud := get_node_or_null("/root/Level/GameHUD") as GameHUD
	if DisplayServer.get_name() == "headless":
		if stalker != null and stalker.is_dormant:
			stalker.wake_from_breaker(wake_origin)
		if hud != null:
			hud.show_radio_briefing(5.0, DISPATCH_MESSAGE)
		return

	var lvl := get_node_or_null("/root/Level")
	if lvl != null and lvl.has_method("play_breaker_cutscene"):
		lvl.call("play_breaker_cutscene", wake_origin, DISPATCH_MESSAGE)
		return

	var fm := get_node_or_null("/root/Level/Environment/FacilityMap")
	if fm != null and fm.has_method("trigger_breaker_blackout"):
		fm.call("trigger_breaker_blackout", 1.0)
	get_tree().create_timer(1.0, false).timeout.connect(
		func() -> void:
			var cur_rm := _get_round_manager()
			if not is_activated or cur_rm == null or cur_rm.round_state != RoundManager.RoundState.PLAYING:
				return
			if AudioManager != null:
				AudioManager.play_sfx_2d(&"sfx_stalker_alert", 0.04, -2.0)
			if is_instance_valid(stalker) and stalker.is_dormant:
				stalker.wake_from_breaker(wake_origin)
			if is_instance_valid(hud):
				hud.show_radio_briefing(5.5, DISPATCH_MESSAGE)
	)


func _apply_visuals(animate: bool) -> void:
	if _status_mat != null:
		if is_activated:
			_status_mat.albedo_color = Color(0.22, 0.95, 0.42, 1.0)
			_status_mat.emission_enabled = true
			_status_mat.emission = Color(0.20, 0.92, 0.40, 1.0)
			_status_mat.emission_energy_multiplier = 1.5
		else:
			_status_mat.albedo_color = Color(0.95, 0.20, 0.16, 1.0)
			_status_mat.emission_enabled = true
			_status_mat.emission = Color(0.95, 0.18, 0.14, 1.0)
			_status_mat.emission_energy_multiplier = 1.35
	if lever_pivot == null:
		return
	if _lever_tween != null and _lever_tween.is_valid():
		_lever_tween.kill()
	var target_x := 42.0 if is_activated else -42.0
	if animate:
		_lever_tween = create_tween()
		(
			_lever_tween
			. tween_property(lever_pivot, "rotation_degrees:x", target_x, 0.22)
			. set_trans(Tween.TRANS_BACK)
			. set_ease(Tween.EASE_OUT)
		)
	else:
		lever_pivot.rotation_degrees.x = target_x


func _get_round_manager() -> RoundManager:
	return get_node_or_null("/root/Level/RoundManager") as RoundManager


func _get_local_player() -> Character:
	var pc := get_node_or_null("/root/Level/PlayersContainer")
	if pc == null or pc.get_child_count() == 0:
		return null
	return pc.get_child(0) as Character
