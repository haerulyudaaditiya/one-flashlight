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
	_subtitle_label.offset_left = -440.0
	_subtitle_label.offset_right = 440.0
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


func _headless_finish(cid: StringName, on_finished: Callable) -> bool:
	if DisplayServer.get_name() != "headless":
		return false
	_playing = false
	_active_id = &""
	if on_finished.is_valid():
		on_finished.call()
	cutscene_finished.emit(cid)
	return true


func _begin_cutscene(cid: StringName, stalker: Node3D, facility_map: Node, on_finished: Callable) -> void:
	abort_cutscene()
	_playing = true
	_active_id = cid
	_on_finished = on_finished
	_stalker_ref = stalker
	_facility_ref = facility_map
	if _overlay != null:
		_overlay.visible = true
	if _camera != null:
		_camera.current = true


func play_intro_cutscene(stalker: Node3D, facility_map: Node, on_finished: Callable) -> void:
	if _headless_finish(&"intro", on_finished):
		return
	_begin_cutscene(&"intro", stalker, facility_map, on_finished)
	if _facility_ref != null:
		if _facility_ref.has_method("set_elevator_door_open"):
			_facility_ref.call("set_elevator_door_open", false, false)
		if _facility_ref.has_method("set_elevator_descent_flash"):
			_facility_ref.call("set_elevator_descent_flash", true, 0.0)

	_set_subtitle("04:18 WIB. SUB-LEVEL B-04.")
	_apply_camera_shot(0.0, Vector3(-4.8, 2.4, 9.2), Vector3(-3.6, 2.0, 4.4), Vector3(-2.0, 1.6, -2.0))

	_tween = create_tween()
	# Shot A (5.0s): Lobby and Security observation window
	_tween.tween_method(
		_apply_camera_shot.bind(Vector3(-4.8, 2.4, 9.2), Vector3(-3.6, 2.0, 4.4), Vector3(-2.0, 1.6, -2.0)),
		0.0,
		1.0,
		5.0
	)
	# Shot B (5.5s): Dark Spine corridor toward Quarantine
	_tween.tween_callback(_play_sfx_2d.bind(&"sfx_pipe_knock", 0.05, -2.0, 1.0))
	_tween.tween_method(
		_apply_camera_shot.bind(Vector3(0.0, 2.2, 4.0), Vector3(0.0, 1.9, -12.0), Vector3(0.0, 1.5, -20.0)),
		0.0,
		1.0,
		5.5
	)
	# Shot C (5.5s): Quarantine cracked glass with Subjek 09 silhouette passing behind
	_tween.tween_callback(_begin_intro_shot_c)
	_tween.tween_method(
		_apply_camera_shot.bind(Vector3(5.8, 2.0, -24.0), Vector3(4.4, 1.65, -26.0), Vector3(0.0, 1.5, -28.0)),
		0.0,
		1.0,
		5.5
	)
	# Shot D (5.0s): Inside descending Safe Lift
	_tween.tween_callback(_begin_intro_shot_d)
	_tween.tween_method(
		_apply_camera_shot.bind(Vector3(0.0, 1.65, 15.8), Vector3(0.0, 1.55, 15.2), Vector3(0.0, 1.4, 12.0)),
		0.0,
		1.0,
		5.0
	)
	_tween.tween_callback(func() -> void: _complete_cutscene(true))


func play_breaker_cutscene(stalker: Node3D, facility_map: Node, on_finished: Callable) -> void:
	if _headless_finish(&"breaker", on_finished):
		return
	_begin_cutscene(&"breaker", stalker, facility_map, on_finished)
	_set_subtitle("")
	if _facility_ref != null and _facility_ref.has_method("trigger_breaker_blackout"):
		_facility_ref.call("trigger_breaker_blackout", 0.8)
	_apply_camera_shot(0.0, Vector3(5.4, 2.2, -23.6), Vector3(3.6, 1.8, -25.4), Vector3(0.0, 1.5, -28.0))
	if is_instance_valid(_stalker_ref):
		if _stalker_ref.has_method("set_scripted_event"):
			_stalker_ref.call("set_scripted_event", true, &"attack")
		_stalker_ref.global_position = Vector3(0.0, 0.1, -28.0)
		_stalker_ref.rotation.y = -PI * 0.5

	_tween = create_tween()
	_tween.tween_interval(0.8)
	_tween.tween_callback(
		func() -> void:
			_play_sfx_2d(&"sfx_stalker_alert", 0.04, 1.0, 0.92)
			_set_subtitle("SUBJEK 09 AKTIF.")
	)
	_tween.tween_method(
		_apply_camera_shot.bind(Vector3(5.4, 2.2, -23.6), Vector3(3.6, 1.8, -25.4), Vector3(0.0, 1.5, -28.0)),
		0.0,
		1.0,
		3.2
	)
	_tween.tween_callback(func() -> void: _complete_cutscene(true))


func play_security_ambush_cutscene(stalker: Node3D, player: Node3D, on_finished: Callable) -> void:
	if _headless_finish(&"ambush", on_finished):
		return
	_begin_cutscene(&"ambush", stalker, null, on_finished)
	_set_subtitle("")
	if is_instance_valid(_stalker_ref):
		_stalker_ref.set("is_dormant", false)
		if _stalker_ref.has_method("set_scripted_event"):
			_stalker_ref.call("set_scripted_event", true, &"attack")
		_stalker_ref.global_position = Vector3(-0.9, 0.1, -2.0)
		_stalker_ref.rotation.y = PI * 0.5
	_play_sfx_2d(&"sfx_door_bang", 0.06, 2.0, 1.0)
	_play_sfx_2d(&"sfx_stalker_alert", 0.05, 1.5, 1.0)
	if is_instance_valid(player) and player.has_method("add_camera_trauma"):
		player.call("add_camera_trauma", 0.25)
	_apply_camera_shot(0.0, Vector3(-5.2, 1.6, -2.2), Vector3(-3.6, 1.6, -2.0), Vector3(-0.9, 1.65, -2.0))

	_tween = create_tween()
	_tween.tween_method(
		_apply_camera_shot.bind(Vector3(-5.2, 1.6, -2.2), Vector3(-3.6, 1.6, -2.0), Vector3(-0.9, 1.65, -2.0)),
		0.0,
		1.0,
		3.5
	)
	_tween.tween_callback(func() -> void: _complete_cutscene(true))


func play_lift_betrayal_cutscene(facility_map: Node, on_finished: Callable) -> void:
	if _headless_finish(&"lift_betrayal", on_finished):
		return
	_begin_cutscene(&"lift_betrayal", null, facility_map, on_finished)
	if _facility_ref != null:
		if _facility_ref.has_method("set_elevator_door_open"):
			_facility_ref.call("set_elevator_door_open", false, true)
		if _facility_ref.has_method("set_elevator_descent_flash"):
			_facility_ref.call("set_elevator_descent_flash", true, 0.0)
	_set_subtitle("OVERRIDE DITOLAK. KONTRAK DIBATALKAN.")
	_play_sfx_2d(&"sfx_elevator_descent", 0.0, 0.0, 0.68)
	_play_sfx_2d(&"sfx_breaker_pull", 0.04, 1.5, 0.85)
	_play_sfx_2d(&"sfx_door_slam", 0.04, 1.5, 0.90)
	_apply_camera_shot(0.0, Vector3(-2.2, 2.6, 16.4), Vector3(-1.5, 2.1, 15.6), Vector3(0.0, 1.4, 12.2))

	_tween = create_tween()
	_tween.tween_method(
		_apply_camera_shot.bind(Vector3(-2.2, 2.6, 16.4), Vector3(-1.5, 2.1, 15.6), Vector3(0.0, 1.4, 12.2)),
		0.0,
		1.0,
		4.0
	)
	_tween.tween_callback(
		func() -> void:
			_set_subtitle("Pintu darurat B-05 terbuka!")
			_play_sfx_2d(&"sfx_door_bang", 0.05, 2.0, 0.95)
			_play_sfx_2d(&"sfx_evac_siren", 0.0, -1.5, 1.0)
	)
	_tween.tween_method(
		_apply_camera_shot.bind(Vector3(0.0, 1.7, 13.8), Vector3(0.0, 1.6, 15.6), Vector3(0.0, 1.4, 17.6)),
		0.0,
		1.0,
		4.0
	)
	_tween.tween_callback(func() -> void: _complete_cutscene(true))


func play_escape_ending_cutscene(transmission_complete: bool, facility_map: Node, on_finished: Callable) -> void:
	if _headless_finish(&"escape_ending", on_finished):
		return
	_begin_cutscene(&"escape_ending", null, facility_map, on_finished)
	_set_subtitle("Bukti terkirim. Menuju permukaan..." if transmission_complete else "Keluar dari Sektor B-04...")
	_play_sfx_2d(&"sfx_door_slam", 0.04, 1.0, 0.88)
	_apply_camera_shot(0.0, Vector3(0.0, 0.2, 42.5), Vector3(0.0, 0.7, 47.5), Vector3(0.0, 2.4, 51.0))

	_tween = create_tween()
	_tween.tween_method(
		_apply_camera_shot.bind(Vector3(0.0, 0.2, 42.5), Vector3(0.0, 0.7, 47.5), Vector3(0.0, 2.4, 51.0)),
		0.0,
		1.0,
		4.5
	)
	_tween.tween_callback(
		func() -> void:
			_play_sfx_2d(&"sfx_victory", 0.0, 0.0, 1.0)
			if transmission_complete:
				_set_subtitle("SINYAL PUBLIK TERKONFIRMASI.")
			else:
				_set_subtitle("BERSAMBUNG KE SEKTOR B-05.")
	)
	_tween.tween_method(
		_apply_camera_shot.bind(Vector3(0.0, 1.2, 48.0), Vector3(0.0, 3.0, 49.0), Vector3(0.0, 5.8, 51.0)),
		0.0,
		1.0,
		4.5
	)
	_tween.tween_callback(func() -> void: _complete_cutscene(true))


func _begin_intro_shot_c() -> void:
	_set_subtitle("Sinyal tim sebelumnya terputus.")
	_play_sfx_2d(&"sfx_stalker_idle", 0.04, -1.5, 0.85)
	if is_instance_valid(_stalker_ref):
		if _stalker_ref.has_method("set_scripted_event"):
			_stalker_ref.call("set_scripted_event", true, &"walk")
		_stalker_ref.global_position = Vector3(-1.6, 0.1, -27.2)
		_stalker_ref.rotation.y = -PI * 0.5
		if _stalker_tween != null and _stalker_tween.is_valid():
			_stalker_tween.kill()
		_stalker_tween = create_tween()
		_stalker_tween.tween_property(_stalker_ref, "global_position", Vector3(1.8, 0.1, -28.0), 4.6)


func _begin_intro_shot_d() -> void:
	_set_subtitle("")
	_play_sfx_2d(&"sfx_elevator_descent", 0.0, -2.0, 1.0)


func _set_subtitle(text: String) -> void:
	if _subtitle_label != null:
		_subtitle_label.text = text


func _play_sfx_2d(sfx_name: StringName, jitter: float, vol_db: float, pitch: float) -> void:
	if AudioManager != null:
		AudioManager.play_sfx_2d(sfx_name, jitter, vol_db, pitch)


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
	_set_subtitle("")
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
