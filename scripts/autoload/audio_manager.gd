extends Node

const BGM_DIR: String = "res://assets/audio/bgm/"
const SFX_DIR: String = "res://assets/audio/sfx/"

const BGM_NAMES: Array[StringName] = [
	&"bgm_menu",
	&"bgm_facility",
	&"bgm_chase",
	&"bgm_evac",
]

const SFX_NAMES: Array[StringName] = [
	&"sfx_flashlight_click",
	&"sfx_flashlight_throw_hit",
	&"sfx_flashlight_slap",
	&"sfx_charging_hum",
	&"sfx_overcharge_blast",
	&"sfx_footstep_normal",
	&"sfx_footstep_heavy",
	&"sfx_player_breath",
	&"sfx_heartbeat",
	&"sfx_radio_static",
	&"sfx_evac_siren",
	&"sfx_loot_pickup",
	&"sfx_loot_deposit",
	&"sfx_medkit_heal",
	&"sfx_stalker_idle",
	&"sfx_stalker_alert",
	&"sfx_stalker_shy_screech",
	&"sfx_stalker_jumpscare",
	&"sfx_elevator_ding",
	&"sfx_elevator_descent",
	&"sfx_door_creak",
	&"sfx_door_slam",
	&"sfx_door_bang",
	&"sfx_breaker_pull",
	&"sfx_pipe_knock",
	&"sfx_locker_toggle",
	&"sfx_ui_hover",
	&"sfx_ui_click",
	&"sfx_victory",
	&"sfx_gameover",
]

const LOOPING_STREAMS := {
	&"bgm_menu": true,
	&"bgm_facility": true,
	&"bgm_chase": true,
	&"bgm_evac": true,
	&"sfx_charging_hum": true,
}

const UI_POOL_SIZE: int = 6
const SPATIAL_POOL_SIZE: int = 12
const SILENT_DB: float = -45.0
const HOVER_DEBOUNCE_MSEC: int = 60

var current_bgm: StringName = &""

var _streams: Dictionary = {}
var _bgm_active: AudioStreamPlayer = null
var _bgm_inactive: AudioStreamPlayer = null
var _bgm_tween: Tween = null
var _ui_pool: Array[AudioStreamPlayer] = []
var _spatial_pool: Array[AudioStreamPlayer3D] = []
var _ui_cursor: int = 0
var _spatial_cursor: int = 0
var _last_hover_msec: int = -1000


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_all_streams()
	_setup_players()


func _exit_tree() -> void:
	if _bgm_tween != null and _bgm_tween.is_valid():
		_bgm_tween.kill()
	_bgm_tween = null
	if _bgm_active != null:
		_bgm_active.stop()
		_bgm_active.stream = null
	if _bgm_inactive != null:
		_bgm_inactive.stop()
		_bgm_inactive.stream = null
	for p in _ui_pool:
		if is_instance_valid(p):
			p.stop()
			p.stream = null
	for p3d in _spatial_pool:
		if is_instance_valid(p3d):
			p3d.stop()
			p3d.stream = null
	_streams.clear()


func _load_all_streams() -> void:
	for track_name in BGM_NAMES:
		var stream := _load_audio_file(BGM_DIR, track_name)
		if stream != null:
			_configure_loop(track_name, stream)
			_streams[track_name] = stream
	for sfx_name in SFX_NAMES:
		var stream := _load_audio_file(SFX_DIR, sfx_name)
		if stream != null:
			_configure_loop(sfx_name, stream)
			_streams[sfx_name] = stream


func _load_audio_file(dir_path: String, stream_name: StringName) -> AudioStream:
	for ext: String in [".wav", ".ogg", ".mp3"]:
		var full_path: String = dir_path + String(stream_name) + ext
		if ResourceLoader.exists(full_path):
			return load(full_path) as AudioStream
	return null


func _configure_loop(stream_name: StringName, stream: AudioStream) -> void:
	if not LOOPING_STREAMS.has(stream_name):
		return
	if stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		var frame_count := int(round(wav.get_length() * float(wav.mix_rate)))
		if frame_count > 0:
			wav.loop_end = frame_count
	elif stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true


func _setup_players() -> void:
	_bgm_active = AudioStreamPlayer.new()
	_bgm_active.name = "BgmPlayerA"
	_bgm_active.bus = &"BGM"
	add_child(_bgm_active)

	_bgm_inactive = AudioStreamPlayer.new()
	_bgm_inactive.name = "BgmPlayerB"
	_bgm_inactive.bus = &"BGM"
	add_child(_bgm_inactive)

	for i in range(UI_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.name = "UiSfx_%d" % i
		p.bus = &"SFX"
		add_child(p)
		_ui_pool.append(p)

	for i in range(SPATIAL_POOL_SIZE):
		var p3d := AudioStreamPlayer3D.new()
		p3d.name = "SpatialSfx_%d" % i
		p3d.bus = &"SFX"
		p3d.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p3d.unit_size = 4.0
		p3d.max_distance = 22.0
		p3d.max_db = 3.0
		p3d.area_mask = 32
		add_child(p3d)
		_spatial_pool.append(p3d)


func get_stream(stream_name: StringName) -> AudioStream:
	return _streams.get(stream_name, null) as AudioStream


func play_bgm(track_name: StringName, fade_sec: float = 0.8) -> void:
	if current_bgm == track_name and _bgm_active != null and _bgm_active.playing:
		return
	var stream := get_stream(track_name)
	if stream == null or _bgm_active == null or _bgm_inactive == null:
		return

	if _bgm_tween != null and _bgm_tween.is_valid():
		_bgm_tween.kill()

	var old_player := _bgm_active
	var new_player := _bgm_inactive
	new_player.stream = stream
	new_player.volume_db = SILENT_DB if fade_sec > 0.01 else 0.0
	new_player.play()

	current_bgm = track_name
	_bgm_active = new_player
	_bgm_inactive = old_player

	if fade_sec <= 0.01:
		old_player.stop()
		return

	_bgm_tween = create_tween().set_parallel(true)
	_bgm_tween.tween_property(old_player, "volume_db", SILENT_DB, fade_sec)
	_bgm_tween.tween_property(new_player, "volume_db", 0.0, fade_sec)
	_bgm_tween.chain().tween_callback(old_player.stop)


func stop_bgm(fade_sec: float = 0.5) -> void:
	if _bgm_tween != null and _bgm_tween.is_valid():
		_bgm_tween.kill()
	current_bgm = &""
	if _bgm_active == null or _bgm_inactive == null:
		return
	if fade_sec <= 0.01:
		_bgm_active.stop()
		_bgm_inactive.stop()
		return
	var active_ref := _bgm_active
	var inactive_ref := _bgm_inactive
	_bgm_tween = create_tween().set_parallel(true)
	_bgm_tween.tween_property(active_ref, "volume_db", SILENT_DB, fade_sec)
	_bgm_tween.tween_property(inactive_ref, "volume_db", SILENT_DB, fade_sec)
	_bgm_tween.chain().tween_callback(
		func() -> void:
			active_ref.stop()
			inactive_ref.stop()
	)


func play_ui(sfx_name: StringName, pitch_jitter: float = 0.04, volume_db: float = 0.0, base_pitch: float = 1.0) -> void:
	play_sfx_2d(sfx_name, pitch_jitter, volume_db, base_pitch)


func play_sfx_2d(
	sfx_name: StringName, pitch_jitter: float = 0.04, volume_db: float = 0.0, base_pitch: float = 1.0
) -> void:
	var stream := get_stream(sfx_name)
	if stream == null or _ui_pool.is_empty():
		return
	var player := _ui_pool[_ui_cursor % _ui_pool.size()]
	_ui_cursor = (_ui_cursor + 1) % _ui_pool.size()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = maxf(
		0.1, base_pitch + (randf_range(-pitch_jitter, pitch_jitter) if pitch_jitter > 0.0 else 0.0)
	)
	player.play()


func play_sfx_3d(
	sfx_name: StringName,
	world_pos: Vector3,
	max_distance: float = 22.0,
	pitch_jitter: float = 0.08,
	volume_db: float = 0.0,
	base_pitch: float = 1.0
) -> void:
	var stream := get_stream(sfx_name)
	if stream == null or _spatial_pool.is_empty():
		return
	var player := _spatial_pool[_spatial_cursor % _spatial_pool.size()]
	_spatial_cursor = (_spatial_cursor + 1) % _spatial_pool.size()
	player.stream = stream
	player.global_position = world_pos
	player.max_distance = max_distance
	player.volume_db = volume_db
	player.pitch_scale = maxf(
		0.1, base_pitch + (randf_range(-pitch_jitter, pitch_jitter) if pitch_jitter > 0.0 else 0.0)
	)
	player.play()


func connect_ui_buttons(root_node: Node) -> void:
	if root_node == null:
		return
	if root_node is BaseButton:
		var btn := root_node as BaseButton
		if not btn.mouse_entered.is_connected(_on_ui_button_hover):
			btn.mouse_entered.connect(_on_ui_button_hover)
		if not btn.pressed.is_connected(_on_ui_button_click):
			btn.pressed.connect(_on_ui_button_click)
	for child in root_node.get_children():
		connect_ui_buttons(child)


func _on_ui_button_hover() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_hover_msec < HOVER_DEBOUNCE_MSEC:
		return
	_last_hover_msec = now
	play_ui(&"sfx_ui_hover", 0.03, -8.0)


func _on_ui_button_click() -> void:
	play_ui(&"sfx_ui_click", 0.04, -3.0)
