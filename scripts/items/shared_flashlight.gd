class_name SharedFlashlight
extends RigidBody3D

signal state_changed(is_held: bool, is_on: bool, battery: float, is_charging: bool)

const BEAM_MAX_RANGE: float = 14.0
const PICKUP_MAX_DISTANCE: float = 3.2
const THROW_IMPULSE: float = 9.0
const THROW_UP_IMPULSE: float = 2.2
const BATTERY_MAX: float = 100.0
const BATTERY_DRAIN_RATE: float = 2.6
const BATTERY_CHARGE_RATE: float = 10.0
const FLICKER_THRESHOLD: float = 25.0
const SLAP_PROMPT_THRESHOLD: float = 30.0
const MIN_FLICKER_INTENSITY: float = 0.35
const OVERCHARGE_MIN_BATTERY: float = 25.0
const OVERCHARGE_BATTERY_COST: float = 35.0
const OVERCHARGE_FLASH_DURATION: float = 0.35
const OVERCHARGE_ENERGY_MULT: float = 2.8
const OVERHEAT_DURATION: float = 4.0
const OVERHEAT_SLAP_REDUCTION: float = 1.5
const CHARGE_NOISE_INTERVAL: float = 2.0
const CHARGE_NOISE_ORIGIN: Vector3 = Vector3(-16.5, 0.5, 6.5)
const CHARGE_NOISE_RADIUS: float = 24.0
const CHARGE_NOISE_PRIORITY: int = 2
const SLAP_COOLDOWN: float = 2.5
const SLAP_STABILIZE_DURATION: float = 6.0
const SLAP_EMERGENCY_THRESHOLD: float = 15.0
const SLAP_EMERGENCY_BOOST: float = 5.0
const SLAP_MAX_EMERGENCY_BOOSTS: int = 3
const GLITCH_IMPACT_SPEED: float = 5.0
const DOCK_CHARGE_RADIUS: float = 2.2
const DOCK_HOLDER_RADIUS: float = 3.2
const BASE_SPOT_ENERGY: float = 7.8
const BASE_HOTSPOT_ENERGY: float = 3.2
const BASE_FILL_ENERGY: float = 1.25
const FALLBACK_SPAWN_POS: Vector3 = Vector3(0.0, 0.8, 13.4)

@export var is_held: bool = false:
	set(value):
		is_held = value
		if is_node_ready():
			_apply_physics_mode()

@export var is_on: bool = false:
	set(value):
		is_on = value
		if is_node_ready():
			_update_light_visuals(0.0)

@export var battery: float = BATTERY_MAX
@export var is_charging: bool = false
@export var is_glitched: bool = false
@export var is_overheated: bool = false

var _holder: Character = null
var _charging_requested: bool = false
var _stabilize_timer: float = 0.0
var _slap_cooldown_timer: float = 0.0
var _overheat_timer: float = 0.0
var _overcharge_flash_timer: float = 0.0
var _charge_noise_timer: float = 0.0
var _led_beacon_time: float = 0.0
var _emergency_boosts_used: int = 0
var _slap_tween: Tween = null
var _pending_throw_transform: Variant = null
var _pending_throw_impulse: Vector3 = Vector3.ZERO
var _pending_throw_torque: Vector3 = Vector3.ZERO
var _sway_time: float = 0.0
var _flicker_time: float = 0.0
var _proximity_terror: float = 0.0
var _last_impact_noise_msec: int = -1000
var _lens_material: StandardMaterial3D = null
var _battery_led_material: StandardMaterial3D = null
var _charge_hum_player: AudioStreamPlayer3D = null

@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var visual_pivot: Node3D = $VisualPivot
@onready var lens_mesh: MeshInstance3D = get_node_or_null("VisualPivot/ModelRoot/LensMesh") as MeshInstance3D
@onready var thumb_switch: MeshInstance3D = get_node_or_null("VisualPivot/ModelRoot/ThumbSwitchMesh") as MeshInstance3D
@onready var battery_led: MeshInstance3D = get_node_or_null("VisualPivot/ModelRoot/BatteryLedMesh") as MeshInstance3D
@onready var battery_led_light: OmniLight3D = (
	(
		get_node_or_null("VisualPivot/ModelRoot/BatteryLedLight") as OmniLight3D
		if get_node_or_null("VisualPivot/ModelRoot/BatteryLedLight") != null
		else get_node_or_null("VisualPivot/ModelRoot/BatteryLedMesh/BatteryLedLight")
	)
	as OmniLight3D
)
@onready var spot_light: SpotLight3D = $SpotLight3D
@onready var hotspot_light: SpotLight3D = get_node_or_null("HotspotLight") as SpotLight3D
@onready var beam_cone_mesh: MeshInstance3D = get_node_or_null("BeamConeMesh") as MeshInstance3D
@onready var beam_dust_particles: CPUParticles3D = get_node_or_null("BeamDustParticles") as CPUParticles3D
@onready var fill_light: OmniLight3D = $FillLight


func _ready() -> void:
	if lens_mesh:
		var base_mat := lens_mesh.get_active_material(0)
		if base_mat is StandardMaterial3D:
			_lens_material = base_mat.duplicate() as StandardMaterial3D
		else:
			_lens_material = StandardMaterial3D.new()
			_lens_material.albedo_color = Color(1.0, 0.96, 0.84, 1.0)
			_lens_material.roughness = 0.2
		lens_mesh.material_override = _lens_material

	if battery_led:
		_battery_led_material = StandardMaterial3D.new()
		_battery_led_material.albedo_color = Color(0.22, 0.9, 0.42, 1.0)
		_battery_led_material.emission_enabled = true
		_battery_led_material.emission = Color(0.22, 0.9, 0.42, 1.0)
		_battery_led_material.emission_energy_multiplier = 1.1
		battery_led.material_override = _battery_led_material

	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	_mount_polyhaven_flashlight()
	_setup_charge_hum_player()
	_apply_physics_mode()
	_update_light_visuals(0.0)


func _mount_polyhaven_flashlight() -> void:
	var mroot := get_node_or_null("VisualPivot/ModelRoot") as Node3D
	if mroot == null or mroot.get_node_or_null("PolyHavenFlashlight") != null:
		return
	const FL_PATH := "res://assets/models/polyhaven/vintage_flashlight/vintage_flashlight_1k.gltf"
	var fl_model := LootModelFactory.instantiate_normalized_gltf(FL_PATH, 0.34, false, false)
	if fl_model == null:
		return
	fl_model.name = "PolyHavenFlashlight"
	var bounds := LootModelFactory.get_combined_aabb(fl_model)
	if bounds.size.x >= bounds.size.y and bounds.size.x >= bounds.size.z:
		fl_model.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	elif bounds.size.y > bounds.size.z:
		fl_model.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	mroot.add_child(fl_model)
	for hide_name: String in [
		"BodyMesh",
		"TailCapMesh",
		"GripBandMesh",
		"GripRing1",
		"GripRing2",
		"GripRing3",
		"HeadMesh",
		"BezelRingMesh",
		"LensMesh",
		"ThumbSwitchMesh",
		"BatteryLedMesh",
	]:
		var node := mroot.get_node_or_null(hide_name) as CanvasItem
		if node == null:
			var n3d := mroot.get_node_or_null(hide_name) as Node3D
			if n3d != null:
				n3d.visible = false
	if lens_mesh:
		lens_mesh.position = Vector3(0.0, 0.0, -0.172)
	if thumb_switch:
		thumb_switch.position = Vector3(0.0, 0.036, -0.042)
	if battery_led:
		battery_led.position = Vector3(0.0, 0.036, 0.088)


func _setup_charge_hum_player() -> void:
	if _charge_hum_player != null:
		return
	_charge_hum_player = AudioStreamPlayer3D.new()
	_charge_hum_player.name = "ChargingHumPlayer3D"
	_charge_hum_player.bus = &"SFX"
	_charge_hum_player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	_charge_hum_player.unit_size = 3.0
	_charge_hum_player.max_distance = 12.0
	_charge_hum_player.volume_db = -4.0
	_charge_hum_player.area_mask = 32
	if AudioManager != null:
		_charge_hum_player.stream = AudioManager.get_stream(&"sfx_charging_hum")
	add_child(_charge_hum_player)


func _update_charge_hum_audio() -> void:
	if _charge_hum_player == null or _charge_hum_player.stream == null:
		return
	if is_charging and not _charge_hum_player.playing:
		_charge_hum_player.play()
	elif not is_charging and _charge_hum_player.playing:
		_charge_hum_player.stop()


func _on_body_entered(_body: Node) -> void:
	if is_held:
		return
	var speed := linear_velocity.length()
	if speed < 3.5:
		return
	if speed > GLITCH_IMPACT_SPEED and not is_glitched:
		is_glitched = true
		_update_light_visuals(0.0)
	var now := Time.get_ticks_msec()
	if now - _last_impact_noise_msec < 500:
		return
	_last_impact_noise_msec = now
	var round_mgr := get_node_or_null("/root/Level/RoundManager") as RoundManager
	if round_mgr != null:
		round_mgr.emit_noise(global_position, 12.0, 1)
	if AudioManager != null:
		AudioManager.play_sfx_3d(&"sfx_flashlight_throw_hit", global_position, 20.0, 0.08, 0.0)


func reset_for_new_round(spawn_pos: Vector3) -> void:
	is_held = false
	_holder = null
	is_on = false
	battery = BATTERY_MAX
	is_charging = false
	is_glitched = false
	is_overheated = false
	_charging_requested = false
	_stabilize_timer = 0.0
	_slap_cooldown_timer = 0.0
	_overheat_timer = 0.0
	_overcharge_flash_timer = 0.0
	_charge_noise_timer = 0.0
	_emergency_boosts_used = 0
	_apply_physics_mode()
	var reset_xform := Transform3D(Basis.IDENTITY, spawn_pos)
	global_transform = reset_xform
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_pending_throw_transform = reset_xform
	_pending_throw_impulse = Vector3.ZERO
	_pending_throw_torque = Vector3.ZERO
	_update_charge_hum_audio()
	_update_light_visuals(0.0)
	state_changed.emit(is_held, is_on, battery, is_charging)


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if _pending_throw_transform != null:
		state.transform = _pending_throw_transform
		state.linear_velocity = Vector3.ZERO
		state.angular_velocity = Vector3.ZERO
		apply_central_impulse(_pending_throw_impulse)
		apply_torque_impulse(_pending_throw_torque)
		_pending_throw_transform = null
		_pending_throw_impulse = Vector3.ZERO
		_pending_throw_torque = Vector3.ZERO


func _physics_process(delta: float) -> void:
	if is_held:
		var holder := _get_holder_player()
		if holder == null:
			force_drop()
			return
		global_transform = holder.hand_pivot.global_transform
	elif global_position.y < -5.0:
		var reset_xform := Transform3D(Basis.IDENTITY, FALLBACK_SPAWN_POS)
		global_transform = reset_xform
		_pending_throw_transform = reset_xform
		_pending_throw_impulse = Vector3.ZERO
		_pending_throw_torque = Vector3.ZERO

	var dock := get_node_or_null("/root/Level/Environment/FacilityMap/Markers/Interactables/ChargingDock") as Node3D
	var should_charge := false
	if dock != null:
		if not is_held and global_position.distance_to(dock.global_position) <= DOCK_CHARGE_RADIUS:
			should_charge = true
		elif is_held and _charging_requested:
			var holder := _get_holder_player()
			if holder != null and holder.global_position.distance_to(dock.global_position) <= DOCK_HOLDER_RADIUS:
				should_charge = true
			else:
				_charging_requested = false

	var prev_charging := is_charging
	var prev_on := is_on
	is_charging = should_charge and battery < BATTERY_MAX

	if _slap_cooldown_timer > 0.0:
		_slap_cooldown_timer = maxf(0.0, _slap_cooldown_timer - delta)
	if _stabilize_timer > 0.0:
		_stabilize_timer = maxf(0.0, _stabilize_timer - delta)
	if is_overheated:
		_overheat_timer = maxf(0.0, _overheat_timer - delta)
		if _overheat_timer <= 0.0:
			is_overheated = false
			_update_light_visuals(0.0)

	if is_charging:
		battery = minf(BATTERY_MAX, battery + BATTERY_CHARGE_RATE * delta)
		if battery >= 30.0:
			_emergency_boosts_used = 0
		if battery > FLICKER_THRESHOLD and is_glitched:
			is_glitched = false
		_charge_noise_timer += delta
		if _charge_noise_timer >= CHARGE_NOISE_INTERVAL:
			_charge_noise_timer -= CHARGE_NOISE_INTERVAL
			var rm_charge := get_node_or_null("/root/Level/RoundManager") as RoundManager
			if rm_charge != null:
				rm_charge.emit_noise(CHARGE_NOISE_ORIGIN, CHARGE_NOISE_RADIUS, CHARGE_NOISE_PRIORITY)
	else:
		_charge_noise_timer = 0.0
		if is_on:
			battery = maxf(0.0, battery - BATTERY_DRAIN_RATE * delta)
			if battery <= 0.0:
				is_on = false

	if not is_charging and battery <= FLICKER_THRESHOLD and _stabilize_timer <= 0.0 and not is_glitched:
		is_glitched = true

	if prev_charging != is_charging or prev_on != is_on:
		_update_charge_hum_audio()
		if prev_on != is_on and AudioManager != null:
			AudioManager.play_sfx_3d(&"sfx_flashlight_click", global_position, 16.0, 0.05, 0.0)
		state_changed.emit(is_held, is_on, battery, is_charging)


func _process(delta: float) -> void:
	if is_held:
		var holder := _get_holder_player()
		var horiz_speed := 0.0
		if holder != null:
			horiz_speed = Vector2(holder.velocity.x, holder.velocity.z).length()
		var speed_factor := clampf(horiz_speed / 6.0, 0.15, 1.5)
		_sway_time += delta * (2.2 + speed_factor * 5.0)
		var target_offset := Vector3(
			sin(_sway_time * 0.5) * 0.008 * speed_factor, sin(_sway_time) * 0.012 * speed_factor, 0.0
		)
		visual_pivot.position = visual_pivot.position.lerp(target_offset, minf(1.0, delta * 12.0))
	else:
		visual_pivot.position = visual_pivot.position.lerp(Vector3.ZERO, minf(1.0, delta * 15.0))

	_update_light_visuals(delta)


func _apply_physics_mode() -> void:
	freeze = is_held
	if collision_shape:
		collision_shape.set_deferred("disabled", is_held)


func set_proximity_terror(intensity: float) -> void:
	_proximity_terror = clampf(intensity, 0.0, 1.0)


func _update_light_visuals(delta: float) -> void:
	if _overcharge_flash_timer > 0.0:
		_overcharge_flash_timer = maxf(0.0, _overcharge_flash_timer - delta)
	var flash_active := _overcharge_flash_timer > 0.0
	var active := (is_on and battery > 0.0 and not is_overheated) or flash_active
	if spot_light:
		spot_light.visible = active
		spot_light.light_color = Color(0.58, 0.42, 1.0, 1.0) if flash_active else Color(1.0, 0.96, 0.88, 1.0)
		spot_light.light_volumetric_fog_energy = 7.5 if flash_active else 4.2
	if hotspot_light:
		hotspot_light.visible = active
		hotspot_light.light_color = Color(0.70, 0.58, 1.0, 1.0) if flash_active else Color(1.0, 0.98, 0.90, 1.0)
		hotspot_light.light_volumetric_fog_energy = 4.8 if flash_active else 2.4
	if beam_cone_mesh:
		beam_cone_mesh.visible = false
	if beam_dust_particles:
		beam_dust_particles.emitting = active
	if fill_light:
		fill_light.visible = active
		fill_light.light_color = Color(0.52, 0.36, 0.96, 1.0) if flash_active else Color(0.95, 0.92, 0.85, 1.0)

	if thumb_switch:
		thumb_switch.position.z = -0.058 if active else -0.042

	_led_beacon_time += delta
	var beacon_pulse := 0.35 + 0.65 * (0.5 + 0.5 * sin(_led_beacon_time * (7.5 if is_overheated else 3.2)))
	var led_col := Color(0.22, 0.9, 0.42, 1.0)
	if is_overheated:
		led_col = Color(1.0, 0.30, 0.14, 1.0)
	elif battery <= 0.0:
		led_col = Color(0.95, 0.18, 0.16, 1.0)
		beacon_pulse = 0.20 + 0.80 * (0.5 + 0.5 * sin(_led_beacon_time * 4.5))
	elif battery <= FLICKER_THRESHOLD:
		led_col = Color(0.95, 0.22, 0.2, 1.0)
	elif battery <= 50.0:
		led_col = Color(0.95, 0.72, 0.18, 1.0)
	if _battery_led_material:
		_battery_led_material.albedo_color = led_col
		_battery_led_material.emission_enabled = true
		_battery_led_material.emission = led_col
		_battery_led_material.emission_energy_multiplier = (1.35 if is_charging else 1.0) * beacon_pulse
	if battery_led_light:
		battery_led_light.visible = true
		battery_led_light.light_color = led_col
		battery_led_light.omni_range = 0.9
		battery_led_light.light_energy = 0.25 * beacon_pulse

	if not active:
		if _lens_material:
			_lens_material.emission_enabled = battery > 0.0
			_lens_material.emission = Color(1.0, 0.32, 0.14, 1.0) if is_overheated else Color(0.95, 0.65, 0.2, 1.0)
			_lens_material.emission_energy_multiplier = 0.35
		return

	if flash_active:
		if spot_light:
			spot_light.light_energy = BASE_SPOT_ENERGY * OVERCHARGE_ENERGY_MULT
		if hotspot_light:
			hotspot_light.light_energy = BASE_HOTSPOT_ENERGY * OVERCHARGE_ENERGY_MULT
		if fill_light:
			fill_light.light_energy = BASE_FILL_ENERGY * 2.2
		if _lens_material:
			_lens_material.emission_enabled = true
			_lens_material.emission = Color(0.62, 0.48, 1.0, 1.0)
			_lens_material.emission_energy_multiplier = 4.2
		return

	var flicker_mult := 1.0
	if _stabilize_timer > 0.0:
		flicker_mult = 1.0
	elif is_glitched and not is_charging:
		_flicker_time += delta
		var wave := (
			sin(_flicker_time * 19.0) * 0.45 + sin(_flicker_time * 7.3) * 0.35 + sin(_flicker_time * 31.0) * 0.20
		)
		if wave < -0.35:
			flicker_mult = MIN_FLICKER_INTENSITY
		elif wave < 0.0:
			flicker_mult = 0.52
		else:
			flicker_mult = clampf(0.75 + wave * 0.25, 0.58, 1.0)
	elif battery <= FLICKER_THRESHOLD and not is_charging:
		_flicker_time += delta
		var wave := sin(_flicker_time * 11.0) * 0.5 + sin(_flicker_time * 4.3) * 0.5
		flicker_mult = clampf(0.72 + wave * 0.28, 0.45, 1.0)

	if _proximity_terror > 0.05:
		_flicker_time += delta
		var prox_wave := sin(_flicker_time * 27.0) * 0.5 + sin(_flicker_time * 13.7) * 0.5
		var jitter_amp := _proximity_terror * 0.24
		flicker_mult *= clampf(1.0 - jitter_amp * (0.5 - 0.5 * prox_wave), 0.65, 1.0)
	flicker_mult = clampf(flicker_mult, MIN_FLICKER_INTENSITY, 1.0)

	if spot_light:
		spot_light.light_energy = BASE_SPOT_ENERGY * flicker_mult
	if hotspot_light:
		hotspot_light.light_energy = BASE_HOTSPOT_ENERGY * flicker_mult
	if beam_cone_mesh and beam_cone_mesh.material_override is ShaderMaterial:
		(beam_cone_mesh.material_override as ShaderMaterial).set_shader_parameter("beam_intensity", flicker_mult)
	if fill_light:
		fill_light.light_energy = BASE_FILL_ENERGY * flicker_mult
	if _lens_material:
		_lens_material.emission_enabled = true
		_lens_material.emission = Color(1.0, 0.94, 0.78, 1.0)
		_lens_material.emission_energy_multiplier = 2.2 * flicker_mult


func try_pickup(holder: Character = null) -> void:
	if is_held:
		return
	var actor := holder if holder != null else _get_local_player()
	if actor == null or actor.is_downed:
		return
	if actor.global_position.distance_to(global_position) > PICKUP_MAX_DISTANCE:
		return

	_holder = actor
	is_held = true
	_charging_requested = false
	_pending_throw_transform = null
	_apply_physics_mode()
	state_changed.emit(is_held, is_on, battery, is_charging)


func toggle_light() -> void:
	if not is_held:
		return
	if not is_on and (battery <= 0.0 or is_overheated):
		return
	is_on = not is_on
	if AudioManager != null:
		AudioManager.play_sfx_3d(&"sfx_flashlight_click", global_position, 16.0, 0.05, 0.0)
	_update_light_visuals(0.0)
	state_changed.emit(is_held, is_on, battery, is_charging)


func throw_flashlight(throw_origin: Vector3, throw_dir: Vector3) -> void:
	if not is_held:
		return
	var holder := _get_holder_player()
	if holder == null:
		force_drop()
		return

	var safe_dir := (
		throw_dir.normalized() if throw_dir.length_squared() > 0.001 else -holder.global_transform.basis.z.normalized()
	)
	var head_anchor := holder.global_position + Vector3(0.0, 1.4, 0.0)
	var safe_origin := throw_origin
	if safe_origin.distance_to(head_anchor) > 1.5:
		safe_origin = head_anchor

	var up_vec := Vector3.UP if absf(safe_dir.dot(Vector3.UP)) < 0.95 else Vector3.FORWARD
	var spawn_pos := safe_origin + safe_dir * 0.45
	var impulse_mag := THROW_IMPULSE
	var up_impulse := THROW_UP_IMPULSE

	var space := get_world_3d().direct_space_state
	if space != null:
		var probe := SphereShape3D.new()
		probe.radius = 0.18
		var cast_dist := 0.85
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = probe
		query.transform = Transform3D(Basis.IDENTITY, safe_origin)
		query.motion = safe_dir * cast_dist
		query.collision_mask = 2
		query.collide_with_areas = false
		query.exclude = [get_rid(), holder.get_rid()]

		var fractions: PackedFloat32Array = space.cast_motion(query)
		var safe_frac: float = fractions[0] if fractions.size() > 0 else 1.0
		if safe_frac < 1.0:
			var hit_center_dist := cast_dist * safe_frac
			# Back off >= 0.35m from wall surface when possible.
			var spawn_dist := clampf(hit_center_dist - 0.18, 0.0, 0.45)
			spawn_pos = safe_origin + safe_dir * spawn_dist
			if hit_center_dist < 0.60:
				impulse_mag = THROW_IMPULSE * clampf(hit_center_dist / 0.60, 0.08, 0.35)
				up_impulse = THROW_UP_IMPULSE * clampf(hit_center_dist / 0.60, 0.30, 0.75)

		var rest_query := PhysicsShapeQueryParameters3D.new()
		rest_query.shape = probe
		rest_query.transform = Transform3D(Basis.IDENTITY, spawn_pos)
		rest_query.collision_mask = 2
		rest_query.collide_with_areas = false
		rest_query.exclude = [get_rid(), holder.get_rid()]
		if not space.intersect_shape(rest_query, 1).is_empty():
			spawn_pos = Vector3(holder.global_position.x, head_anchor.y, holder.global_position.z)
			impulse_mag = THROW_IMPULSE * 0.12
			up_impulse = THROW_UP_IMPULSE * 0.35

	var spawn_xform := Transform3D(Basis.looking_at(safe_dir, up_vec), spawn_pos)

	_holder = null
	is_held = false
	_charging_requested = false
	is_charging = false
	_apply_physics_mode()

	global_transform = spawn_xform
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_pending_throw_transform = spawn_xform
	_pending_throw_impulse = safe_dir * impulse_mag + Vector3.UP * up_impulse
	_pending_throw_torque = Vector3(randf_range(-0.35, 0.35), randf_range(-0.5, 0.5), randf_range(-0.25, 0.25))
	_update_charge_hum_audio()
	state_changed.emit(is_held, is_on, battery, is_charging)


func set_charging_requested(active: bool) -> void:
	if not is_held:
		return
	_charging_requested = active


func slap_flashlight() -> void:
	if not is_held or _slap_cooldown_timer > 0.0:
		return
	var holder := _get_holder_player()
	if holder == null or holder.is_downed:
		return

	_slap_cooldown_timer = SLAP_COOLDOWN
	is_glitched = false
	_stabilize_timer = SLAP_STABILIZE_DURATION

	if is_overheated:
		_overheat_timer = maxf(0.0, _overheat_timer - OVERHEAT_SLAP_REDUCTION)
		if _overheat_timer <= 0.0:
			is_overheated = false

	if battery < SLAP_EMERGENCY_THRESHOLD and _emergency_boosts_used < SLAP_MAX_EMERGENCY_BOOSTS:
		battery = minf(BATTERY_MAX, battery + SLAP_EMERGENCY_BOOST)
		_emergency_boosts_used += 1
		if not is_on and not is_overheated and battery > 0.0:
			is_on = true

	var round_mgr := get_node_or_null("/root/Level/RoundManager") as RoundManager
	if round_mgr != null:
		round_mgr.record_flashlight_slap()
		round_mgr.emit_noise(global_position, 8.0, 1)

	_update_light_visuals(0.0)
	_play_slap_feedback(holder)
	state_changed.emit(is_held, is_on, battery, is_charging)


func trigger_overcharge() -> void:
	if not is_held or not is_on or is_overheated or battery < OVERCHARGE_MIN_BATTERY:
		return
	var holder := _get_holder_player()
	if holder == null or holder.is_downed:
		return

	var stalker := get_node_or_null("/root/Level/Environment/EnemyContainer/ShyStalker") as ShyStalker
	if stalker != null and is_point_in_beam(stalker.get_head_global_position(), [stalker.get_rid()]):
		stalker.force_overcharge_stun(global_position)

	battery = maxf(0.0, battery - OVERCHARGE_BATTERY_COST)
	is_on = false
	is_overheated = true
	_overheat_timer = OVERHEAT_DURATION
	_overcharge_flash_timer = OVERCHARGE_FLASH_DURATION

	var round_mgr := get_node_or_null("/root/Level/RoundManager") as RoundManager
	if round_mgr != null:
		round_mgr.emit_noise(global_position, 16.0, 2)

	_update_light_visuals(0.0)
	if AudioManager != null:
		AudioManager.play_sfx_3d(&"sfx_overcharge_blast", global_position, 26.0, 0.04, 1.5)
	if holder.has_method("add_camera_trauma"):
		holder.add_camera_trauma(0.45)
	state_changed.emit(is_held, is_on, battery, is_charging)


func _play_slap_feedback(holder: Character) -> void:
	if AudioManager != null:
		AudioManager.play_sfx_3d(&"sfx_flashlight_slap", global_position, 18.0, 0.07, 1.0)
	if visual_pivot != null:
		if _slap_tween != null and _slap_tween.is_valid():
			_slap_tween.kill()
		visual_pivot.rotation_degrees = Vector3(18.0, -22.0, 26.0)
		visual_pivot.position = Vector3(-0.04, -0.03, 0.04)
		_slap_tween = create_tween().set_parallel(true)
		(
			_slap_tween
			. tween_property(visual_pivot, "rotation_degrees", Vector3.ZERO, 0.24)
			. set_trans(Tween.TRANS_BACK)
			. set_ease(Tween.EASE_OUT)
		)
		_slap_tween.tween_property(visual_pivot, "position", Vector3.ZERO, 0.20).set_trans(Tween.TRANS_BACK).set_ease(
			Tween.EASE_OUT
		)
	if holder != null:
		if holder.has_method("add_camera_trauma"):
			holder.add_camera_trauma(0.32)
		if holder.has_method("play_fp_slap_animation"):
			holder.play_fp_slap_animation()


func needs_slap_warning() -> bool:
	if is_charging:
		return false
	if is_overheated:
		return true
	if is_glitched and battery > 0.0:
		return true
	if battery < SLAP_PROMPT_THRESHOLD and _stabilize_timer <= 0.0 and battery > 0.0:
		return true
	if battery <= 0.0 and _emergency_boosts_used < SLAP_MAX_EMERGENCY_BOOSTS:
		return true
	return false


func force_drop(drop_pos: Vector3 = Vector3.INF) -> void:
	if not is_held:
		return

	var final_pos := FALLBACK_SPAWN_POS
	if drop_pos != Vector3.INF:
		final_pos = drop_pos + Vector3(0.0, 0.5, 0.0)
	else:
		var holder := _get_holder_player()
		if holder != null:
			final_pos = holder.global_position + Vector3(0.0, 0.5, 0.0)

	var drop_xform := Transform3D(Basis.IDENTITY, final_pos)
	_holder = null
	is_held = false
	_charging_requested = false
	is_charging = false
	_apply_physics_mode()

	global_transform = drop_xform
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_pending_throw_transform = drop_xform
	_pending_throw_impulse = Vector3(0.0, 0.8, 0.0)
	_pending_throw_torque = Vector3(0.5, 0.2, 0.5)
	_update_charge_hum_audio()
	state_changed.emit(is_held, is_on, battery, is_charging)


func is_point_in_beam(target_pos: Vector3, exclude_rids: Array = []) -> bool:
	if not is_on or battery <= 0.0 or not is_inside_tree() or spot_light == null:
		return false

	var origin := spot_light.global_position
	var forward := -spot_light.global_transform.basis.z.normalized()
	var space := get_world_3d().direct_space_state
	var excludes: Array[RID] = [get_rid()]
	for rid in exclude_rids:
		if rid is RID:
			excludes.append(rid)

	var test_points: Array[Vector3] = [target_pos]
	if not is_held:
		test_points.append(target_pos - Vector3(0.0, 0.7, 0.0))

	for pt in test_points:
		var to_target := pt - origin
		var dist := to_target.length()
		if dist > BEAM_MAX_RANGE or dist < 0.01:
			continue
		var angle_deg := rad_to_deg(acos(clampf(forward.dot(to_target / dist), -1.0, 1.0)))
		if angle_deg > spot_light.spot_angle:
			continue
		var query := PhysicsRayQueryParameters3D.create(origin, pt)
		query.collision_mask = 2
		query.collide_with_areas = false
		query.exclude = excludes
		if space.intersect_ray(query).is_empty():
			return true
	return false


func _get_holder_player() -> Character:
	if not is_held:
		return null
	if _holder != null and is_instance_valid(_holder):
		return _holder
	return _get_local_player()


func _get_local_player() -> Character:
	var pc := get_node_or_null("/root/Level/PlayersContainer")
	if pc == null or pc.get_child_count() == 0:
		return null
	return pc.get_child(0) as Character
