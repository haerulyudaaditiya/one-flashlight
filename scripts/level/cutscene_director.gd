class_name CutsceneDirector
extends Node

signal cutscene_finished(cutscene_id: StringName)

const LETTERBOX_HEIGHT: float = 72.0

var _playing: bool = false
var _active_id: StringName = &""
var _on_finished: Callable = Callable()
var _tween: Tween = null
var _stalker_tween: Tween = null
var _stalker_ref: Node3D = null
var _facility_ref: Node = null
var _camera: Camera3D = null
var _overlay: CanvasLayer = null
var _top_bar: ColorRect = null
var _bottom_bar: ColorRect = null
var _subtitle_label: Label = null
var _skip_hint: Label = null
var _look_target: Vector3 = Vector3(0.0, 1.5, -20.0)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_camera = Camera3D.new()
	_camera.name = "CutsceneCamera3D"
	_camera.cull_mask = 1
	_camera.fov = 62.0
	_camera.current = false
	add_child(_camera)

	_overlay = CanvasLayer.new()
	_overlay.name = "CutsceneOverlay"
	_overlay.layer = 20
	_overlay.visible = false
	add_child(_overlay)

	var root_ctrl := Control.new()
	root_ctrl.name = "Root"
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(root_ctrl)

	_top_bar = ColorRect.new()
	_top_bar.name = "TopBar"
	_top_bar.color = Color.BLACK
	_top_bar.anchor_left = 0.0
	_top_bar.anchor_right = 1.0
	_top_bar.anchor_top = 0.0
	_top_bar.anchor_bottom = 0.0
	_top_bar.offset_bottom = LETTERBOX_HEIGHT
	_top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(_top_bar)

	_bottom_bar = ColorRect.new()
	_bottom_bar.name = "BottomBar"
	_bottom_bar.color = Color.BLACK
	_bottom_bar.anchor_left = 0.0
	_bottom_bar.anchor_right = 1.0
	_bottom_bar.anchor_top = 1.0
	_bottom_bar.anchor_bottom = 1.0
	_bottom_bar.offset_top = -LETTERBOX_HEIGHT
	_bottom_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(_bottom_bar)

	_subtitle_label = Label.new()
	_subtitle_label.name = "SubtitleLabel"
	_subtitle_label.anchor_left = 0.5
	_subtitle_label.anchor_right = 0.5
	_subtitle_label.anchor_top = 1.0
	_subtitle_label.anchor_bottom = 1.0
	_subtitle_label.offset_left = -420.0
	_subtitle_label.offset_right = 420.0
	_subtitle_label.offset_top = -LETTERBOX_HEIGHT - 44.0
	_subtitle_label.offset_bottom = -LETTERBOX_HEIGHT - 8.0
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_subtitle_label.add_theme_font_size_override("font_size", 20)
	_subtitle_label.add_theme_constant_override("outline_size", 5)
	_subtitle_label.add_theme_color_override("font_color", Color(0.95, 0.96, 0.98, 1.0))
	_subtitle_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(_subtitle_label)

	_skip_hint = Label.new()
	_skip_hint.name = "SkipHintLabel"
	_skip_hint.anchor_left = 1.0
	_skip_hint.anchor_right = 1.0
	_skip_hint.anchor_top = 1.0
	_skip_hint.anchor_bottom = 1.0
	_skip_hint.offset_left = -180.0
	_skip_hint.offset_right = -24.0
	_skip_hint.offset_top = -44.0
	_skip_hint.offset_bottom = -18.0
	_skip_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_skip_hint.add_theme_font_size_override("font_size", 13)
	_skip_hint.add_theme_color_override("font_color", Color(0.70, 0.74, 0.80, 0.85))
	_skip_hint.text = "[SPACE] Lewati"
	_skip_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(_skip_hint)


func is_playing() -> bool:
	return _playing


func play_intro_cutscene(stalker: Node3D, facility_map: Node, on_finished: Callable) -> void:
	if DisplayServer.get_name() == "headless":
		_playing = false
		_active_id = &""
		if on_finished.is_valid():
			on_finished.call()
		cutscene_finished.emit(&"intro")
		return

	abort_cutscene()
	_playing = true
	_active_id = &"intro"
	_on_finished = on_finished
	_stalker_ref = stalker
	_facility_ref = facility_map

	if _facility_ref != null:
		if _facility_ref.has_method("set_elevator_door_open"):
			_facility_ref.call("set_elevator_door_open", false, false)
		if _facility_ref.has_method("set_elevator_descent_flash"):
			_facility_ref.call("set_elevator_descent_flash", true, 0.0)

	if _overlay != null:
		_overlay.visible = true
	if _subtitle_label != null:
		_subtitle_label.text = "04:18 WIB. SUB-LEVEL B-04."
	if _camera != null:
		_look_target = Vector3(0.0, 1.5, -20.0)
		_camera.global_position = Vector3(0.0, 2.2, 4.0)
		_camera.look_at(_look_target, Vector3.UP)
		_camera.current = true

	if AudioManager != null:
		AudioManager.play_sfx_2d(&"sfx_pipe_knock", 0.05, -2.0)

	_tween = create_tween()
	# Shot A (4.5s): Dark central spine toward Quarantine
	_tween.tween_method(
		_apply_camera_shot.bind(Vector3(0.0, 2.2, 4.0), Vector3(0.0, 1.9, -12.0), Vector3(0.0, 1.5, -20.0)),
		0.0,
		1.0,
		4.5
	)
	# Shot B (4.0s): Cracked Quarantine cell glass with Subjek 09 silhouette passing behind
	_tween.tween_callback(_begin_intro_shot_b)
	_tween.tween_method(
		_apply_camera_shot.bind(Vector3(5.8, 2.0, -24.0), Vector3(4.6, 1.7, -25.8), Vector3(0.0, 1.5, -28.0)),
		0.0,
		1.0,
		4.0
	)
	# Shot C (4.0s): Inside descending Lift
	_tween.tween_callback(_begin_intro_shot_c)
	_tween.tween_method(
		_apply_camera_shot.bind(Vector3(0.0, 1.65, 15.8), Vector3(0.0, 1.55, 15.2), Vector3(0.0, 1.4, 12.0)),
		0.0,
		1.0,
		4.0
	)
	_tween.tween_callback(func() -> void: _complete_cutscene(true))


func _begin_intro_shot_b() -> void:
	if _subtitle_label != null:
		_subtitle_label.text = "Sinyal tim sebelumnya terputus."
	if AudioManager != null:
		AudioManager.play_sfx_2d(&"sfx_stalker_idle", 0.04, -1.5, 0.85)
	if is_instance_valid(_stalker_ref):
		if _stalker_ref.has_method("set_scripted_event"):
			_stalker_ref.call("set_scripted_event", true, &"walk")
		_stalker_ref.global_position = Vector3(-1.6, 0.1, -27.2)
		_stalker_ref.rotation.y = -PI * 0.5
		if _stalker_tween != null and _stalker_tween.is_valid():
			_stalker_tween.kill()
		_stalker_tween = create_tween()
		_stalker_tween.tween_property(_stalker_ref, "global_position", Vector3(1.8, 0.1, -28.0), 3.6)


func _begin_intro_shot_c() -> void:
	if _subtitle_label != null:
		_subtitle_label.text = ""
	if AudioManager != null:
		AudioManager.play_sfx_2d(&"sfx_elevator_descent", 0.0, -2.0)


func _apply_camera_shot(t: float, start_pos: Vector3, end_pos: Vector3, target: Vector3) -> void:
	if _camera == null:
		return
	var eased := smoothstep(0.0, 1.0, t)
	_camera.global_position = start_pos.lerp(end_pos, eased)
	_camera.look_at(target, Vector3.UP)


func skip_cutscene() -> void:
	if not _playing:
		return
	_complete_cutscene(true)


func abort_cutscene() -> void:
	if not _playing:
		return
	_complete_cutscene(false)


func _complete_cutscene(invoke_callback: bool) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
	if _stalker_tween != null and _stalker_tween.is_valid():
		_stalker_tween.kill()
	_stalker_tween = null
	if is_instance_valid(_stalker_ref):
		if _stalker_ref.has_method("set_scripted_event"):
			_stalker_ref.call("set_scripted_event", false)
		if bool(_stalker_ref.get("is_dormant")):
			_stalker_ref.global_position = Vector3(0.0, 0.1, -28.0)
	if _overlay != null:
		_overlay.visible = false
	if _subtitle_label != null:
		_subtitle_label.text = ""
	if _camera != null:
		_camera.current = false
	var cid := _active_id
	var cb := _on_finished
	_playing = false
	_active_id = &""
	_on_finished = Callable()
	_stalker_ref = null
	_facility_ref = null
	cutscene_finished.emit(cid)
	if invoke_callback and cb.is_valid():
		cb.call()
