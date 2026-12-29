class_name FacilityVisuals
extends Node3D

var _flicker_time: float = 0.0
var _light_spine_s: OmniLight3D = null
var _light_spine_n: OmniLight3D = null
var _light_decon1: OmniLight3D = null
var _light_servis: OmniLight3D = null
var _light_quar_w: OmniLight3D = null
var _light_b05_1: OmniLight3D = null
var _light_b05_2: OmniLight3D = null
var _light_b05_3: OmniLight3D = null
var _light_hub_west: OmniLight3D = null
var _light_hub_east: OmniLight3D = null
var _light_b05_beacon: OmniLight3D = null
var _b05_beacon_active: bool = false
var _hub_west_base_color: Color = Color(0.95, 0.44, 0.26, 1.0)
var _hub_west_base_energy: float = 1.6
var _hub_east_base_color: Color = Color(0.95, 0.58, 0.30, 1.0)
var _hub_east_base_energy: float = 1.248
var _base_energies: Dictionary = {}
var _led_green_mat: StandardMaterial3D = null
var _led_red_mat: StandardMaterial3D = null
var _prop_mats: Dictionary = {}
var _surged_lights: Dictionary = {}
var _surge_spark_mat: StandardMaterial3D = null
var _evacuation_lighting: bool = false
var _evac_lights: Array[OmniLight3D] = []
var _evac_orig_colors: Dictionary = {}
var _evac_orig_energies: Dictionary = {}
var _elev_door_tween: Tween = null


func _ready() -> void:
	_apply_procedural_materials()
	_cache_emergency_lights()
	_build_environmental_storytelling()
	_build_environmental_decals()
	_build_ssr_puddles()
	_build_ambient_dust_particles()


func set_multi_shadow_enabled(enabled: bool) -> void:
	var elev_light := get_node_or_null("Lighting/ElevatorMainLight") as OmniLight3D
	if elev_light != null:
		elev_light.shadow_enabled = enabled
	var hub_light := get_node_or_null("Lighting/HubMainLight") as OmniLight3D
	if hub_light != null:
		hub_light.shadow_enabled = enabled
	var grp := get_node_or_null("Lighting/SwingingLights")
	if grp == null:
		return
	for child in grp.get_children():
		if child.has_method("set_shadow_casting"):
			child.call("set_shadow_casting", enabled)


func _cache_emergency_lights() -> void:
	_light_spine_s = get_node_or_null("Lighting/SpineLightSouth") as OmniLight3D
	_light_spine_n = get_node_or_null("Lighting/SpineLightNorth") as OmniLight3D
	_light_decon1 = get_node_or_null("Lighting/DeconLight1") as OmniLight3D
	_light_servis = get_node_or_null("Lighting/ServisLight") as OmniLight3D
	_light_quar_w = get_node_or_null("Lighting/QuarantineLightWest") as OmniLight3D
	_light_b05_1 = get_node_or_null("Lighting/B05EmergencyLight1") as OmniLight3D
	_light_b05_2 = get_node_or_null("Lighting/B05EmergencyLight2") as OmniLight3D
	_light_b05_3 = get_node_or_null("Lighting/B05EmergencyLight3") as OmniLight3D
	_light_hub_west = get_node_or_null("Lighting/HubWestLight") as OmniLight3D
	_light_hub_east = get_node_or_null("Lighting/HubEastLight") as OmniLight3D
	_light_b05_beacon = get_node_or_null("Lighting/B05DoorBeaconLight") as OmniLight3D
	if _light_b05_beacon != null:
		_light_b05_beacon.visible = false
	var corridor_dim_names: Array[String] = [
		"HubWestLight",
		"HubEastLight",
		"SpineLightSouth",
		"SpineLightNorth",
		"ServisLight",
		"GudangLight1",
		"GudangLight2",
		"ArsipLight1",
		"ArsipLight2",
		"DeconLight1",
		"DeconLight2",
	]
	for dname in corridor_dim_names:
		var dlight := get_node_or_null("Lighting/" + dname) as OmniLight3D
		if dlight != null:
			dlight.light_energy *= 0.78
	if _light_hub_west != null:
		_hub_west_base_color = _light_hub_west.light_color
		_hub_west_base_energy = _light_hub_west.light_energy
	if _light_hub_east != null:
		_hub_east_base_color = _light_hub_east.light_color
		_hub_east_base_energy = _light_hub_east.light_energy

	_base_energies.clear()
	for pair in [
		["SpineLightSouth", _light_spine_s],
		["SpineLightNorth", _light_spine_n],
		["DeconLight1", _light_decon1],
		["ServisLight", _light_servis],
		["QuarantineLightWest", _light_quar_w],
		["B05EmergencyLight1", _light_b05_1],
		["B05EmergencyLight2", _light_b05_2],
		["B05EmergencyLight3", _light_b05_3],
	]:
		var ln: OmniLight3D = pair[1]
		if ln != null:
			_base_energies[str(pair[0])] = ln.light_energy

	_evac_lights.clear()
	_evac_orig_colors.clear()
	_evac_orig_energies.clear()
	var evac_names: Array[String] = [
		"HubMainLight",
		"HubWestLight",
		"HubEastLight",
		"SpineLightSouth",
		"SpineLightNorth",
		"SecurityLight",
		"GeneratorLight1",
		"GeneratorLight2",
		"ArsipLight1",
		"ArsipLight2",
		"ServisLight",
		"GudangLight1",
		"GudangLight2",
		"DeconLight1",
		"DeconLight2",
		"QuarantineLightCell",
		"QuarantineLightWest",
		"QuarantineLightEast",
	]
	for lname in evac_names:
		var light_node := get_node_or_null("Lighting/" + lname) as OmniLight3D
		if light_node != null:
			_evac_lights.append(light_node)
			_evac_orig_colors[lname] = light_node.light_color
			_evac_orig_energies[lname] = light_node.light_energy


func set_b05_beacon_active(active: bool) -> void:
	_b05_beacon_active = active
	if _light_b05_beacon != null:
		_light_b05_beacon.visible = active
		if active:
			_light_b05_beacon.light_energy = 3.2


func set_evacuation_lighting(active: bool) -> void:
	_evacuation_lighting = active
	if active:
		return
	for light_node in _evac_lights:
		if light_node == null:
			continue
		var lname := light_node.name
		if _evac_orig_colors.has(lname):
			light_node.light_color = _evac_orig_colors[lname]
		if _evac_orig_energies.has(lname):
			light_node.light_energy = float(_evac_orig_energies[lname])


func _process(delta: float) -> void:
	_flicker_time += delta
	for lname_var in _surged_lights.keys():
		var left := float(_surged_lights[lname_var]) - delta
		if left <= 0.0:
			_surged_lights.erase(lname_var)
		else:
			_surged_lights[lname_var] = left

	if _evacuation_lighting:
		var evac_pulse := 0.65 + 0.65 * (0.5 + 0.5 * sin(_flicker_time * 4.8))
		var evac_col := Color(1.0, 0.14, 0.10, 1.0)
		for light_node in _evac_lights:
			if light_node == null:
				continue
			var lname := light_node.name
			var orig_e := float(_evac_orig_energies.get(lname, light_node.light_energy))
			light_node.light_color = evac_col
			if _surged_lights.has(lname):
				light_node.light_energy = _get_surge_energy(lname, orig_e)
			else:
				light_node.light_energy = orig_e * evac_pulse
	else:
		_tick_flicker(_light_spine_s, "SpineLightSouth", 3.1, 0.0, 0.14)
		_tick_flicker(_light_spine_n, "SpineLightNorth", 4.3, 1.1, 0.16)
		_tick_flicker(_light_decon1, "DeconLight1", 6.2, 0.5, 0.32)
		_tick_flicker(_light_servis, "ServisLight", 5.1, 1.9, 0.22)
		_tick_flicker(_light_quar_w, "QuarantineLightWest", 2.8, 2.4, 0.24)
	_tick_flicker(_light_b05_1, "B05EmergencyLight1", 4.6, 0.2, 0.35)
	_tick_flicker(_light_b05_2, "B05EmergencyLight2", 3.4, 1.4, 0.28)
	_tick_flicker(_light_b05_3, "B05EmergencyLight3", 5.8, 2.1, 0.38)
	if _light_b05_beacon != null and _b05_beacon_active:
		_light_b05_beacon.light_energy = 2.6 + 1.4 * (0.5 + 0.5 * sin(_flicker_time * 5.2))
	if not _evacuation_lighting:
		var rm_vis := get_node_or_null("/root/Level/RoundManager") as RoundManager
		if _light_hub_west != null:
			if rm_vis != null and not rm_vis.power_restored:
				_light_hub_west.light_color = Color(1.0, 0.58, 0.20, 1.0)
				_light_hub_west.light_energy = _hub_west_base_energy * (0.72 + 0.28 * sin(_flicker_time * 2.4))
			else:
				_light_hub_west.light_color = _hub_west_base_color
				_light_hub_west.light_energy = _hub_west_base_energy
		if _light_hub_east != null:
			if rm_vis != null and rm_vis.power_restored and not rm_vis.security_keypad_unlocked:
				_light_hub_east.light_color = Color(0.38, 0.92, 0.56, 1.0)
				_light_hub_east.light_energy = _hub_east_base_energy * (1.05 + 0.30 * sin(_flicker_time * 2.2))
			else:
				_light_hub_east.light_color = _hub_east_base_color
				_light_hub_east.light_energy = _hub_east_base_energy
	_apply_stalker_proximity_flicker()
	if _led_green_mat:
		_led_green_mat.emission_energy_multiplier = 0.9 + 0.55 * (0.5 + 0.5 * sin(_flicker_time * 2.8))
	if _led_red_mat:
		_led_red_mat.emission_energy_multiplier = 0.65 + 0.85 * (0.5 + 0.5 * sin(_flicker_time * 4.2 + 1.1))


func _apply_stalker_proximity_flicker() -> void:
	var stalker := get_node_or_null("/root/Level/Environment/EnemyContainer/ShyStalker") as Node3D
	var stalker_active := stalker != null and not bool(stalker.get("is_dormant"))
	var spos := stalker.global_position if stalker_active else Vector3.ZERO
	for light_node in _evac_lights:
		if light_node == null:
			continue
		var lname := light_node.name
		if _surged_lights.has(lname):
			continue
		var is_dynamic := _base_energies.has(lname) or lname == "HubWestLight" or lname == "HubEastLight"
		if not stalker_active:
			if not _evacuation_lighting and not is_dynamic:
				light_node.light_energy = float(_evac_orig_energies.get(lname, light_node.light_energy))
			continue
		var dist := light_node.global_position.distance_to(spos)
		if dist < 9.0:
			var prox := clampf((9.0 - dist) / 9.0, 0.0, 1.0)
			var wave := 0.5 + 0.5 * sin(_flicker_time * 23.0 + dist * 3.1)
			var glitch := 0.12 if (fmod(_flicker_time * 13.0 + dist, 1.0) < 0.22 * prox) else 1.0
			var base_e := (
				light_node.light_energy
				if (_evacuation_lighting or is_dynamic)
				else float(_evac_orig_energies.get(lname, light_node.light_energy))
			)
			light_node.light_energy = base_e * lerpf(1.0, (0.35 + 0.65 * wave) * glitch, prox)
		elif not _evacuation_lighting and not is_dynamic:
			light_node.light_energy = float(_evac_orig_energies.get(lname, light_node.light_energy))


func _tick_flicker(light: OmniLight3D, lname: String, freq: float, phase: float, amp: float) -> void:
	if light == null:
		return
	var base_e := float(_base_energies.get(lname, light.light_energy))
	if _surged_lights.has(lname):
		light.light_energy = _get_surge_energy(lname, base_e)
	else:
		light.light_energy = base_e * ((1.0 - amp) + amp * sin(_flicker_time * freq + phase))


func _get_surge_energy(light_name: String, base_energy: float) -> float:
	var left := float(_surged_lights.get(light_name, 0.0))
	if left <= 0.4:
		return base_energy * (0.65 if fmod(_flicker_time * 18.0, 1.0) > 0.5 else 0.05)
	return 0.0


func get_surge_light(light_name: String) -> OmniLight3D:
	return get_node_or_null("Lighting/" + light_name) as OmniLight3D


func trigger_light_surge(light_name: String, duration: float = 6.0) -> bool:
	var light := get_surge_light(light_name)
	if light == null:
		return false
	_surged_lights[light_name] = duration
	light.light_energy = 0.0
	_spawn_surge_sparks(light.global_position)
	return true


func trigger_breaker_blackout(duration: float = 1.0) -> void:
	for light_node in _evac_lights:
		if light_node == null:
			continue
		_surged_lights[light_node.name] = duration
		light_node.light_energy = 0.0


func clear_all_surges() -> void:
	_surged_lights.clear()
	set_evacuation_lighting(false)
	for lname in _base_energies.keys():
		var light := get_surge_light(str(lname))
		if light != null:
			light.light_energy = float(_base_energies[lname])


func _spawn_surge_sparks(world_pos: Vector3) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _surge_spark_mat == null:
		_surge_spark_mat = StandardMaterial3D.new()
		_surge_spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_surge_spark_mat.albedo_color = Color(1.0, 0.86, 0.42, 1.0)
		_surge_spark_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var p := CPUParticles3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.05, 0.05)
	qm.material = _surge_spark_mat
	p.mesh = qm
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.one_shot = true
	p.explosiveness = 0.92
	p.amount = 14
	p.lifetime = 0.42
	p.direction = Vector3(0.0, -1.0, 0.0)
	p.spread = 70.0
	p.initial_velocity_min = 1.6
	p.initial_velocity_max = 3.8
	p.gravity = Vector3(0.0, -9.8, 0.0)
	add_child(p)
	p.global_position = world_pos
	p.emitting = true
	get_tree().create_timer(0.8).timeout.connect(
		func() -> void:
			if is_instance_valid(p):
				p.queue_free()
	)


func _apply_procedural_materials() -> void:
	var geo := get_node_or_null("Geometry")
	if geo == null:
		return

	# Floors (metallic capped at 0.18..0.30 so industrial metal stays readable under Forward+)
	var floor_elev := _make_pbr_material("rusty_metal", Color(0.82, 0.78, 0.70), 0.68, 0.24, 1.1, 0.42)
	var floor_hub := _make_pbr_material("industrial_floor", Color(0.76, 0.80, 0.84), 0.56, 0.08, 1.2, 0.38)
	var floor_spine := _make_pbr_material("industrial_floor", Color(0.68, 0.72, 0.78), 0.52, 0.10, 1.2, 0.38)
	var floor_sec := _make_pbr_material("office_floor", Color(0.56, 0.64, 0.72), 0.52, 0.12, 1.15, 0.44)
	var floor_gen := _make_pbr_material("industrial_floor", Color(0.50, 0.48, 0.44), 0.42, 0.24, 1.2, 0.42)
	var floor_arsip := _make_pbr_material("office_floor", Color(0.78, 0.72, 0.62), 0.68, 0.05, 1.25, 0.45)
	var floor_servis := _make_pbr_material("rusty_metal", Color(0.58, 0.44, 0.36), 0.72, 0.22, 1.2, 0.46)
	var floor_gudang := _make_pbr_material("industrial_floor", Color(0.80, 0.74, 0.66), 0.58, 0.06, 1.2, 0.38)
	var floor_decon := _make_pbr_material("office_floor", Color(0.62, 0.76, 0.68), 0.58, 0.08, 1.2, 0.45)
	var floor_quar := _make_pbr_material("rusty_metal", Color(0.48, 0.58, 0.54), 0.54, 0.26, 1.15, 0.44)
	var floor_b05 := _make_pbr_material("concrete_walls", Color(0.32, 0.36, 0.38), 0.28, 0.22, 1.35, 0.44)

	# Walls
	var wall_elev := _make_pbr_material("rusty_metal", Color(0.76, 0.72, 0.64), 0.74, 0.24, 1.15, 0.38)
	var wall_hub := _make_pbr_material("concrete_walls", Color(0.72, 0.76, 0.80), 0.86, 0.05, 1.35, 0.34)
	var wall_sec := _make_pbr_material("concrete_walls", Color(0.56, 0.64, 0.72), 0.80, 0.12, 1.3, 0.34)
	var wall_gen := _make_pbr_material("concrete_walls", Color(0.54, 0.50, 0.46), 0.74, 0.22, 1.4, 0.34)
	var wall_arsip := _make_pbr_material("concrete_walls", Color(0.76, 0.70, 0.60), 0.88, 0.04, 1.35, 0.34)
	var wall_servis := _make_pbr_material("rusty_metal", Color(0.58, 0.44, 0.36), 0.76, 0.20, 1.25, 0.42)
	var wall_gudang := _make_pbr_material("concrete_walls", Color(0.80, 0.72, 0.64), 0.88, 0.04, 1.35, 0.34)
	var wall_decon := _make_pbr_material("concrete_walls", Color(0.58, 0.72, 0.64), 0.80, 0.06, 1.3, 0.36)
	var wall_quar := _make_pbr_material("rusty_metal", Color(0.46, 0.56, 0.54), 0.70, 0.26, 1.25, 0.38)
	var wall_b05 := _make_pbr_material("rusty_metal", Color(0.34, 0.30, 0.28), 0.28, 0.24, 1.4, 0.42)

	var mat_glass_sec := StandardMaterial3D.new()
	mat_glass_sec.albedo_color = Color(0.52, 0.76, 0.82, 0.24)
	mat_glass_sec.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_glass_sec.roughness = 0.22
	mat_glass_sec.metallic = 0.18

	var mat_glass_decon := StandardMaterial3D.new()
	mat_glass_decon.albedo_color = Color(0.40, 0.78, 0.62, 0.26)
	mat_glass_decon.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_glass_decon.roughness = 0.14
	mat_glass_decon.metallic = 0.18

	var mat_glass_quar := StandardMaterial3D.new()
	mat_glass_quar.albedo_color = Color(0.32, 0.68, 0.56, 0.32)
	mat_glass_quar.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_glass_quar.roughness = 0.26
	mat_glass_quar.metallic = 0.22

	var mat_ceiling := _make_pbr_material("ceiling_panel", Color(0.52, 0.56, 0.62), 0.78, 0.22, 0.72, 0.35)
	var mat_servis_ceil := _make_pbr_material("ceiling_panel", Color(0.42, 0.38, 0.36), 0.84, 0.22, 0.72, 0.38)

	var floors := geo.get_node_or_null("Floors")
	if floors:
		for child in floors.get_children():
			if not (child is CSGPrimitive3D):
				continue
			var n := child.name
			var assigned := floor_hub
			if n.contains("Elevator"):
				assigned = floor_elev
			elif n.contains("Spine"):
				assigned = floor_spine
			elif n.contains("Security"):
				assigned = floor_sec
			elif n.contains("Generator"):
				assigned = floor_gen
			elif n.contains("Arsip"):
				assigned = floor_arsip
			elif n.contains("Servis"):
				assigned = floor_servis
			elif n.contains("Gudang"):
				assigned = floor_gudang
			elif n.contains("Decon"):
				assigned = floor_decon
			elif n.contains("Quarantine"):
				assigned = floor_quar
			elif n.contains("B05"):
				assigned = floor_b05
			(child as CSGPrimitive3D).material = assigned

	for group_name in ["OuterWalls", "InteriorWalls"]:
		var grp := geo.get_node_or_null(group_name)
		if grp == null:
			continue
		for child in grp.get_children():
			if not (child is CSGPrimitive3D):
				continue
			var n := child.name
			var assigned := wall_hub
			if n.contains("Glass_Security"):
				assigned = mat_glass_sec
			elif n.contains("Glass_Decon"):
				assigned = mat_glass_decon
			elif n.contains("Glass_Quarantine"):
				assigned = mat_glass_quar
			elif n.contains("Elev"):
				assigned = wall_elev
			elif n.contains("Security"):
				assigned = wall_sec
			elif n.contains("Generator"):
				assigned = wall_gen
			elif n.contains("Arsip"):
				assigned = wall_arsip
			elif n.contains("Servis"):
				assigned = wall_servis
			elif n.contains("Gudang"):
				assigned = wall_gudang
			elif n.contains("Decon"):
				assigned = wall_decon
			elif n.contains("Quarantine"):
				assigned = wall_quar
			elif n.contains("B05"):
				assigned = wall_b05
			(child as CSGPrimitive3D).material = assigned

	var ceilings := geo.get_node_or_null("Ceilings")
	if ceilings:
		for child in ceilings.get_children():
			if child is CSGPrimitive3D:
				(child as CSGPrimitive3D).material = mat_servis_ceil if child.name.contains("Servis") else mat_ceiling

	var trim := get_node_or_null("ElevatorHazardTrim") as MeshInstance3D
	if trim:
		var mat_hazard := StandardMaterial3D.new()
		mat_hazard.albedo_texture = _tex_hazard()
		mat_hazard.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mat_hazard.roughness = 0.74
		mat_hazard.metallic = 0.12
		mat_hazard.uv1_scale = Vector3(4.0, 1.0, 1.0)
		trim.material_override = mat_hazard


func _make_pbr_material(
	slot: String,
	tint: Color,
	roughness_mult: float,
	metallic_val: float,
	normal_scale_val: float,
	triplanar_scale: float
) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	var base_path := "res://assets/textures/pbr/%s/" % slot
	mat.albedo_color = tint
	if ResourceLoader.exists(base_path + "color.jpg"):
		mat.albedo_texture = load(base_path + "color.jpg") as Texture2D
	if ResourceLoader.exists(base_path + "normal_gl.jpg"):
		mat.normal_enabled = true
		mat.normal_texture = load(base_path + "normal_gl.jpg") as Texture2D
		mat.normal_scale = normal_scale_val
	if ResourceLoader.exists(base_path + "roughness.jpg"):
		mat.roughness = roughness_mult
		mat.roughness_texture = load(base_path + "roughness.jpg") as Texture2D
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	else:
		mat.roughness = roughness_mult
	if ResourceLoader.exists(base_path + "ao.jpg"):
		mat.ao_enabled = true
		mat.ao_on_uv2 = false
		mat.ao_texture = load(base_path + "ao.jpg") as Texture2D
		mat.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		mat.ao_light_affect = 0.65
	if ResourceLoader.exists(base_path + "metallic.jpg"):
		mat.metallic = metallic_val
		mat.metallic_texture = load(base_path + "metallic.jpg") as Texture2D
		mat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	else:
		mat.metallic = metallic_val
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_triplanar_sharpness = 4.0
	mat.uv1_scale = Vector3(triplanar_scale, triplanar_scale, triplanar_scale)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return mat


func _tex_hazard() -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	var img := Image.create(256, 256, false, Image.FORMAT_RGB8)
	var yellow := Color(0.84, 0.62, 0.10)
	var black := Color(0.07, 0.07, 0.08)
	for y in range(256):
		for x in range(256):
			var base := yellow if ((x + y) % 64) < 32 else black
			var grime := rng.randf_range(-0.07, 0.03)
			img.set_pixel(
				x,
				y,
				Color(
					clampf(base.r + grime, 0.0, 1.0), clampf(base.g + grime, 0.0, 1.0), clampf(base.b + grime, 0.0, 1.0)
				)
			)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _pmat(
	key: String,
	col: Color,
	metallic: float = 0.0,
	roughness: float = 0.72,
	em_col: Color = Color.BLACK,
	em_energy: float = 0.0
) -> StandardMaterial3D:
	if _prop_mats.has(key):
		return _prop_mats[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metallic
	m.roughness = roughness
	if em_energy > 0.001:
		m.emission_enabled = true
		m.emission = em_col
		m.emission_energy_multiplier = em_energy
	_prop_mats[key] = m
	return m


func _add_decor_box(
	parent: Node3D,
	node_name: String,
	size: Vector3,
	pos: Vector3,
	mat: Material,
	rot_deg: Vector3 = Vector3.ZERO,
	cast_shadow: bool = true
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	parent.add_child(mi)
	return mi


func _add_decor_cyl(
	parent: Node3D,
	node_name: String,
	r: float,
	h: float,
	pos: Vector3,
	mat: Material,
	rot_deg: Vector3 = Vector3.ZERO,
	segs: int = 10,
	cast_shadow: bool = true
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = r
	mesh.bottom_radius = r
	mesh.height = h
	mesh.radial_segments = segs
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	parent.add_child(mi)
	return mi


func _place_gltf(parent: Node3D, path: String, size_m: float, pos: Vector3, rot_y: float = 0.0) -> Node3D:
	var inst := LootModelFactory.instantiate_normalized_gltf(path, size_m, true, false)
	if inst != null:
		inst.position = pos
		inst.rotation_degrees = Vector3(0.0, rot_y, 0.0)
		parent.add_child(inst)
	return inst


func _build_environmental_storytelling() -> void:
	if get_node_or_null("EnvironmentalProps") != null:
		return
	var env_root := Node3D.new()
	env_root.name = "EnvironmentalProps"
	var model_root := Node3D.new()
	model_root.name = "ModelRoot"
	env_root.add_child(model_root)
	add_child(env_root)

	var mat_steel := _pmat("steel_dark", Color(0.18, 0.20, 0.24), 0.68, 0.48)
	var mat_hazard := _pmat("hazard_band", Color(0.90, 0.66, 0.14), 0.15, 0.52)
	var mat_coil := _pmat("coil_amber", Color(0.68, 0.44, 0.18), 0.55, 0.38, Color(0.82, 0.48, 0.16), 0.45)
	var mat_pipe := _pmat("pipe_gray", Color(0.28, 0.30, 0.33), 0.62, 0.46)
	var mat_base := _pmat("baseboard_steel", Color(0.08, 0.09, 0.11), 0.55, 0.68)
	var mat_bio := _pmat("lab_bio_glass", Color(0.18, 0.72, 0.36, 0.45), 0.15, 0.18, Color(0.16, 0.85, 0.38), 0.95)
	mat_bio.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_led_green_mat = _pmat("srv_led_g", Color(0.22, 0.95, 0.44), 0.0, 0.2, Color(0.22, 0.95, 0.44), 1.2)
	_led_red_mat = _pmat("srv_led_r", Color(0.95, 0.24, 0.20), 0.0, 0.2, Color(0.95, 0.24, 0.20), 1.0)

	# Zone 1: Safe Lift iron frame & grate bars
	var elev_grp := Node3D.new()
	elev_grp.name = "ElevatorFrame"
	model_root.add_child(elev_grp)
	_add_decor_box(elev_grp, "JambL", Vector3(0.16, 2.75, 0.24), Vector3(-1.28, 1.375, 12.14), mat_steel)
	_add_decor_box(elev_grp, "JambR", Vector3(0.16, 2.75, 0.24), Vector3(1.28, 1.375, 12.14), mat_steel)
	_add_decor_box(elev_grp, "HeaderTrack", Vector3(2.85, 0.20, 0.28), Vector3(0.0, 2.72, 12.14), mat_steel)
	for side in [-1.0, 1.0]:
		for i in range(4):
			var bx: float = side * (1.52 + float(i) * 0.28)
			_add_decor_cyl(
				elev_grp,
				"GrateBar_%s_%d" % ["L" if side < 0 else "R", i],
				0.025,
				2.6,
				Vector3(bx, 1.3, 12.22),
				mat_steel,
				Vector3.ZERO,
				6
			)

	# ChargingDock (Zone 3: Generator Room)
	var dock := get_node_or_null("Markers/Interactables/ChargingDock")
	if dock != null and dock.get_node_or_null("ModelRoot") == null:
		var dm := Node3D.new()
		dm.name = "ModelRoot"
		dock.add_child(dm)
		var dock_mesh := dock.get_node_or_null("Mesh") as Node3D
		if dock_mesh:
			dock_mesh.visible = false
		_place_gltf(
			dm, "res://assets/models/polyhaven/utility_box_01/utility_box_01_1k.gltf", 1.15, Vector3(0.0, -0.60, 0.0)
		)
		_place_gltf(
			dm,
			"res://assets/models/polyhaven/retro_multimeter/retro_multimeter_1k.gltf",
			0.34,
			Vector3(0.18, 0.25, 0.12),
			-18.0
		)

	# Hub structural column plinth, overhead conduits & storytelling props
	_add_decor_box(
		model_root, "HubColumnPlinth", Vector3(2.85, 0.18, 2.05), Vector3(0.0, 0.09, 7.2), mat_base, Vector3.ZERO, false
	)
	_place_gltf(
		model_root,
		"res://assets/models/polyhaven/WetFloorSign_01/WetFloorSign_01_1k.gltf",
		0.68,
		Vector3(2.5, 0.0, 4.6),
		-22.0
	)
	_place_gltf(model_root, "res://assets/models/polyhaven/Barrel_01/Barrel_01_1k.gltf", 0.90, Vector3(-8.8, 0.0, 9.0))
	_add_decor_cyl(
		model_root, "SpinePipeL", 0.06, 21.0, Vector3(-1.6, 3.55, -9.0), mat_pipe, Vector3(90.0, 0.0, 0.0), 8
	)
	_add_decor_cyl(model_root, "SpinePipeR", 0.06, 21.0, Vector3(1.6, 3.55, -9.0), mat_pipe, Vector3(90.0, 0.0, 0.0), 8)

	# Zone 2: Pos Keamanan glass mullions & desk
	_add_decor_box(model_root, "SecWinMullion1", Vector3(0.14, 1.54, 0.10), Vector3(-2.0, 1.8, -2.83), mat_steel)
	_add_decor_box(model_root, "SecWinMullion2", Vector3(0.14, 1.54, 0.10), Vector3(-2.0, 1.8, -1.17), mat_steel)
	_decorate_desks("PropPlaceholders/SecurityProps", false)

	# Zone 3: Generator Room turbines, portable generator, propane tanks & steam pipes
	var gen_props := get_node_or_null("PropPlaceholders/GeneratorProps")
	if gen_props != null:
		for gp in gen_props.get_children():
			var gm := Node3D.new()
			gm.name = "DecorRoot"
			gp.add_child(gm)
			var ph := gp.get_node_or_null("Mesh") as Node3D
			if ph:
				ph.visible = false
			_add_decor_cyl(
				gm, "TurbineDrum", 1.05, 3.2, Vector3(0.0, 0.15, 0.0), mat_steel, Vector3(90.0, 0.0, 0.0), 14
			)
			_add_decor_box(gm, "BasePlinth", Vector3(2.5, 0.45, 3.7), Vector3(0.0, -0.95, 0.0), mat_pipe)
			_add_decor_box(gm, "HazardBand", Vector3(2.56, 0.14, 3.74), Vector3(0.0, -0.72, 0.0), mat_hazard)
			_add_decor_cyl(gm, "ExhaustPipe", 0.20, 2.8, Vector3(0.55, 2.0, -1.0), mat_pipe, Vector3.ZERO, 10)
			_add_decor_box(
				gm, "StatusLed", Vector3(0.08, 0.42, 0.08), Vector3(1.26, 0.55, 1.2), _led_red_mat, Vector3.ZERO, false
			)
	_add_decor_cyl(
		model_root, "GenSteamPipe1", 0.16, 15.0, Vector3(-18.5, 4.75, 2.0), mat_pipe, Vector3(90.0, 0.0, 0.0), 10
	)
	_add_decor_cyl(
		model_root, "GenSteamPipe2", 0.13, 15.0, Vector3(-21.2, 4.65, 2.0), mat_steel, Vector3(90.0, 0.0, 0.0), 10
	)
	_place_gltf(
		model_root,
		"res://assets/models/polyhaven/portable_generator/portable_generator_1k.gltf",
		0.95,
		Vector3(-12.6, 0.0, 8.2),
		18.0
	)
	_place_gltf(
		model_root, "res://assets/models/polyhaven/propane_tank/propane_tank_1k.gltf", 0.90, Vector3(-22.8, 0.0, 8.6)
	)
	_place_gltf(
		model_root, "res://assets/models/polyhaven/Barrel_01/Barrel_01_1k.gltf", 0.90, Vector3(-22.6, 0.0, -4.4)
	)

	# Zone 4: Ruang Arsip desks & racks
	_decorate_desks("PropPlaceholders/ArsipProps", true)
	_decorate_racks("PropPlaceholders/ArsipProps")

	# Zone 5: Lorong Servis pipes + Gudang racks & LoreNote support tray
	_add_decor_cyl(model_root, "ServisPipe1", 0.06, 7.6, Vector3(8.8, 2.85, -2.0), mat_pipe, Vector3(90.0, 0.0, 0.0), 8)
	_add_decor_cyl(
		model_root, "ServisPipe2", 0.05, 7.6, Vector3(3.2, 2.85, -2.0), mat_steel, Vector3(90.0, 0.0, 0.0), 8
	)
	_place_gltf(
		model_root,
		"res://assets/models/polyhaven/utility_box_01/utility_box_01_1k.gltf",
		0.9,
		Vector3(9.45, 0.0, -3.5),
		-90.0
	)
	_decorate_racks("PropPlaceholders/GudangProps")
	_place_gltf(
		model_root, "res://assets/models/polyhaven/Barrel_01/Barrel_01_1k.gltf", 0.88, Vector3(11.0, 0.0, -12.5)
	)

	# Zone 6: Dekontaminasi clinic tables & props
	_decorate_desks("PropPlaceholders/DeconProps", false)
	_place_gltf(
		model_root, "res://assets/models/polyhaven/Barrel_01/Barrel_01_1k.gltf", 0.88, Vector3(-22.6, 0.0, -18.2)
	)
	_place_gltf(
		model_root,
		"res://assets/models/polyhaven/WetFloorSign_01/WetFloorSign_01_1k.gltf",
		0.68,
		Vector3(-5.0, 0.0, -11.2),
		28.0
	)

	# Zone 7: Zona Karantina consoles & breached containment pod behind StoryFile_Bio09
	_decorate_desks("PropPlaceholders/QuarantineProps", false)
	var pod := Node3D.new()
	pod.name = "BreachedContainmentPod"
	pod.position = Vector3(0.0, 1.25, -29.8)
	model_root.add_child(pod)
	_add_decor_cyl(pod, "PodBase", 1.05, 0.30, Vector3(0.0, -1.10, 0.0), mat_steel, Vector3.ZERO, 12)
	_add_decor_cyl(pod, "PodCap", 1.08, 0.26, Vector3(0.0, 1.12, 0.0), mat_steel, Vector3.ZERO, 12)
	_add_decor_cyl(pod, "PodBioCore", 0.82, 1.88, Vector3(0.0, 0.0, -0.18), mat_bio, Vector3.ZERO, 12)
	for a_i in range(4):
		var ang := deg_to_rad(45.0 + float(a_i) * 90.0)
		_add_decor_cyl(
			pod,
			"PodPillar_%d" % a_i,
			0.08,
			2.32,
			Vector3(cos(ang) * 0.92, 0.0, sin(ang) * 0.92),
			mat_steel,
			Vector3.ZERO,
			8
		)
	_place_gltf(
		model_root,
		"res://assets/models/polyhaven/wooden_crate_01/wooden_crate_01_1k.gltf",
		0.86,
		Vector3(10.4, 0.0, -32.2),
		-18.0
	)
	_place_gltf(
		model_root, "res://assets/models/polyhaven/Barrel_01/Barrel_01_1k.gltf", 0.92, Vector3(-10.6, 0.0, -32.4)
	)
	# Escape Tunnel B-05 overhead steam pipes
	_add_decor_cyl(model_root, "B05PipeA", 0.09, 5.4, Vector3(-1.1, 0.05, 30.0), mat_pipe, Vector3(90.0, 0.0, 0.0), 8)
	_add_decor_cyl(model_root, "B05PipeC", 0.09, 7.6, Vector3(3.4, 0.05, 37.2), mat_steel, Vector3(90.0, 0.0, 0.0), 8)
	_add_decor_cyl(model_root, "B05PipeE", 0.09, 4.0, Vector3(-1.0, 0.05, 44.0), mat_pipe, Vector3(90.0, 0.0, 0.0), 8)


func _decorate_desks(group_path: String, add_cardboard: bool) -> void:
	var grp := get_node_or_null(group_path)
	if grp == null:
		return
	var idx := 0
	for node in grp.get_children():
		if not (node.name.contains("Desk") or node.name.contains("Table") or node.name.contains("Console")):
			continue
		idx += 1
		var om := Node3D.new()
		om.name = "DecorRoot"
		node.add_child(om)
		var ph := node.get_node_or_null("Mesh") as Node3D
		if (
			_place_gltf(
				om,
				"res://assets/models/polyhaven/metal_office_desk/metal_office_desk_1k.gltf",
				1.85,
				Vector3(0.0, -0.45, 0.0)
			)
			!= null
		):
			if ph:
				ph.visible = false
		if node.name != "ClinicTable_1":
			_place_gltf(
				om,
				"res://assets/models/polyhaven/classic_laptop/classic_laptop_1k.gltf",
				0.42,
				Vector3(-0.36, 0.278, -0.05),
				-14.0 if idx % 2 == 0 else 12.0
			)
		if add_cardboard and idx % 2 == 0:
			_place_gltf(
				om,
				"res://assets/models/polyhaven/cardboard_box_01/cardboard_box_01_1k.gltf",
				0.42,
				Vector3(0.62, 0.278, -0.08),
				22.0
			)
		_place_gltf(
			om,
			"res://assets/models/polyhaven/SchoolChair_01/SchoolChair_01_1k.gltf",
			0.88,
			Vector3(0.15, -0.45, 0.72),
			180.0 + (10.0 if idx % 2 == 0 else -12.0)
		)


func _decorate_racks(group_path: String) -> void:
	var grp := get_node_or_null(group_path)
	if grp == null:
		return
	var idx := 0
	for node in grp.get_children():
		if not node.name.contains("Rack"):
			continue
		idx += 1
		var rm := Node3D.new()
		rm.name = "DecorRoot"
		node.add_child(rm)
		var ph := node.get_node_or_null("Mesh") as Node3D
		if (
			_place_gltf(
				rm,
				"res://assets/models/polyhaven/worn_metal_rack/worn_metal_rack_1k.gltf",
				2.4,
				Vector3(0.0, -1.2, 0.0),
				90.0
			)
			!= null
		):
			if ph:
				ph.visible = false
		_place_gltf(
			rm,
			"res://assets/models/polyhaven/wooden_crate_01/wooden_crate_01_1k.gltf",
			0.78,
			Vector3(0.0, 0.92, -0.75),
			12.0 if idx % 2 == 0 else -12.0
		)
		_place_gltf(
			rm,
			"res://assets/models/polyhaven/cardboard_box_01/cardboard_box_01_1k.gltf",
			0.58,
			Vector3(0.04, 0.92, 0.15),
			-14.0 if idx % 2 == 0 else 18.0
		)
		_place_gltf(
			rm,
			"res://assets/models/polyhaven/Barrel_01/Barrel_01_1k.gltf",
			0.88,
			Vector3(0.0, -1.2, 1.85 if idx % 2 == 0 else -1.85)
		)


func _build_environmental_decals() -> void:
	if get_node_or_null("EnvironmentalDecals") != null:
		return
	var decal_root := Node3D.new()
	decal_root.name = "EnvironmentalDecals"
	add_child(decal_root)

	var tex_rust := _tex_decal_blob(Color(0.28, 0.14, 0.06, 0.78), 701, 0.65)
	var tex_crack := _tex_decal_crack(702)
	var tex_oil := _tex_decal_blob(Color(0.03, 0.035, 0.04, 0.88), 703, 0.82)
	var tex_scorch := _tex_decal_blob(Color(0.04, 0.035, 0.03, 0.92), 704, 0.55)
	var tex_stencil := _tex_decal_hazard_stencil()

	var defs := [
		["Decal_Hub_Oil", tex_oil, Vector3(-2.6, 0.02, 8.8), Vector3(0.0, 0.0, 0.0), Vector3(2.4, 0.4, 2.0), 0.90],
		["Decal_Hub_Crack", tex_crack, Vector3(2.8, 0.02, 6.2), Vector3(0.0, 28.0, 0.0), Vector3(2.2, 0.4, 2.2), 0.85],
		[
			"Decal_Hub_Stencil",
			tex_stencil,
			Vector3(0.0, 0.02, 10.6),
			Vector3(0.0, 0.0, 0.0),
			Vector3(2.8, 0.4, 1.1),
			0.85
		],
		[
			"Decal_Breaker_Scorch",
			tex_scorch,
			Vector3(-23.78, 1.45, 2.0),
			Vector3(0.0, 0.0, -90.0),
			Vector3(1.8, 0.5, 1.8),
			0.92
		],
		["Decal_Gen_Oil1", tex_oil, Vector3(-16.5, 0.02, 3.8), Vector3(0.0, 22.0, 0.0), Vector3(3.6, 0.4, 3.0), 0.92],
		["Decal_Gen_Rust", tex_rust, Vector3(-23.78, 2.2, 5.5), Vector3(0.0, 0.0, -90.0), Vector3(3.4, 0.6, 3.0), 0.80],
		[
			"Decal_Servis_Rust",
			tex_rust,
			Vector3(9.78, 1.5, -2.0),
			Vector3(0.0, 0.0, 90.0),
			Vector3(2.2, 0.5, 2.4),
			0.78
		],
		[
			"Decal_Gudang_Oil",
			tex_oil,
			Vector3(12.5, 0.02, -13.0),
			Vector3(0.0, 15.0, 0.0),
			Vector3(2.6, 0.4, 2.0),
			0.82
		],
		[
			"Decal_Decon_Rust",
			tex_rust,
			Vector3(-10.0, 0.02, -12.5),
			Vector3(0.0, 42.0, 0.0),
			Vector3(2.6, 0.4, 2.4),
			0.78
		],
		["Decal_Quar_Oil", tex_oil, Vector3(0.0, 0.02, -26.5), Vector3(0.0, 10.0, 0.0), Vector3(4.0, 0.4, 3.4), 0.90],
		[
			"Decal_Quar_Stencil",
			tex_stencil,
			Vector3(0.0, 0.02, -21.8),
			Vector3(0.0, 0.0, 0.0),
			Vector3(3.0, 0.4, 1.2),
			0.85
		],
	]
	for d in defs:
		var dec := Decal.new()
		dec.name = d[0]
		dec.texture_albedo = d[1]
		dec.position = d[2]
		dec.rotation_degrees = d[3]
		dec.size = d[4]
		dec.albedo_mix = float(d[5])
		decal_root.add_child(dec)


func _tex_decal_blob(col: Color, seed_val: int, roughness_factor: float) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	var center := Vector2(64.0, 64.0)
	for y in range(128):
		for x in range(128):
			var dist := Vector2(float(x), float(y)).distance_to(center) / 60.0
			var n := sin(float(x) * 0.14 + float(seed_val)) * cos(float(y) * 0.12 - float(seed_val)) * 0.22
			var n2 := rng.randf_range(-0.08, 0.08)
			var alpha := clampf((1.0 - (dist + n + n2)) * 1.45, 0.0, 1.0) * col.a * roughness_factor
			img.set_pixel(x, y, Color(col.r, col.g, col.b, alpha))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _tex_decal_crack(seed_val: int) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	for _b in range(5):
		var px := 64.0 + rng.randf_range(-10.0, 10.0)
		var py := 64.0 + rng.randf_range(-10.0, 10.0)
		var ang := rng.randf_range(0.0, TAU)
		for step in range(44):
			var ix := int(round(px))
			var iy := int(round(py))
			if ix >= 1 and ix < 127 and iy >= 1 and iy < 127:
				var a := clampf(1.0 - float(step) / 48.0, 0.0, 1.0) * 0.85
				img.set_pixel(ix, iy, Color(0.04, 0.04, 0.045, a))
				img.set_pixel(ix + 1, iy, Color(0.06, 0.06, 0.065, a * 0.5))
			ang += rng.randf_range(-0.35, 0.35)
			px += cos(ang) * 1.35
			py += sin(ang) * 1.35
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _tex_decal_hazard_stencil() -> ImageTexture:
	var img := Image.create(256, 64, false, Image.FORMAT_RGBA8)
	var yellow := Color(0.86, 0.64, 0.12, 0.82)
	var clear := Color(0.0, 0.0, 0.0, 0.0)
	for y in range(64):
		for x in range(256):
			var border := y < 8 or y >= 56
			var stripe := ((x + y) % 32) < 16 and y >= 14 and y < 50 and x >= 12 and x < 244
			img.set_pixel(x, y, yellow if (border or stripe) else clear)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func set_elevator_doors_closed(closed: bool, animate: bool = false) -> void:
	var rig := get_node_or_null("ElevatorDoorRig")
	if rig == null:
		return
	var left := rig.get_node_or_null("DoorLeft") as StaticBody3D
	var right := rig.get_node_or_null("DoorRight") as StaticBody3D
	if left == null or right == null:
		return
	var target_l := -0.60 if closed else -1.82
	var target_r := 0.60 if closed else 1.82
	var col_l := left.get_node_or_null("Collision") as CollisionShape3D
	var col_r := right.get_node_or_null("Collision") as CollisionShape3D
	if col_l != null:
		col_l.set_deferred("disabled", not closed)
	if col_r != null:
		col_r.set_deferred("disabled", not closed)
	if _elev_door_tween != null and _elev_door_tween.is_valid():
		_elev_door_tween.kill()
	if not animate:
		left.position.x = target_l
		right.position.x = target_r
		return
	_elev_door_tween = create_tween().set_parallel(true)
	_elev_door_tween.tween_property(left, "position:x", target_l, 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(
		Tween.EASE_OUT
	)
	_elev_door_tween.tween_property(right, "position:x", target_r, 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(
		Tween.EASE_OUT
	)


func set_elevator_door_open(open: bool, animate: bool = false) -> void:
	set_elevator_doors_closed(not open, animate)


func set_elevator_descent_flash(active: bool, time_val: float = 0.0) -> void:
	var red_light := get_node_or_null("ElevatorDoorRig/ElevatorDescentLight") as OmniLight3D
	var main_light := get_node_or_null("Lighting/ElevatorMainLight") as OmniLight3D
	if red_light != null:
		red_light.visible = active
		if active:
			var pulse := 0.45 + 0.55 * absf(sin(time_val * 5.2))
			red_light.light_energy = 1.2 + pulse * 3.4
	if main_light != null:
		main_light.light_energy = 1.1 if active else 3.0


func _build_ssr_puddles() -> void:
	if get_node_or_null("SsrPuddles") != null:
		return
	var root_node := Node3D.new()
	root_node.name = "SsrPuddles"
	add_child(root_node)

	var puddle_defs: Array = [
		["Puddle_Hub", Vector3(1.8, 0.014, 9.2), Vector2(2.8, 2.2), 18.0, 401],
		["Puddle_SpineWindow", Vector3(0.1, 0.014, -2.0), Vector2(2.6, 3.4), 6.0, 402],
		["Puddle_Generator", Vector3(-15.8, 0.014, 3.5), Vector2(3.0, 2.4), 12.0, 403],
		["Puddle_Decon", Vector3(-10.2, 0.014, -12.8), Vector2(2.8, 2.2), -18.0, 404],
		["Puddle_Quarantine", Vector3(0.0, 0.014, -23.0), Vector2(3.4, 2.4), -14.0, 405],
		["Puddle_B05_A", Vector3(0.0, -2.385, 30.2), Vector2(2.8, 4.6), 4.0, 406],
		["Puddle_B05_C", Vector3(2.4, -2.385, 37.5), Vector2(2.8, 6.2), -6.0, 407],
		["Puddle_B05_E", Vector3(0.0, -2.385, 44.0), Vector2(2.8, 3.2), 10.0, 408],
	]

	for def_row in puddle_defs:
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(0.03, 0.045, 0.055, 0.78)
		mat.albedo_texture = _tex_decal_blob(Color(1.0, 1.0, 1.0, 1.0), int(def_row[4]), 0.95)
		mat.roughness = 0.08
		mat.metallic = 0.05
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var pm := PlaneMesh.new()
		pm.size = def_row[2]
		pm.material = mat
		var mi := MeshInstance3D.new()
		mi.name = str(def_row[0])
		mi.mesh = pm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = def_row[1]
		mi.rotation_degrees = Vector3(0.0, float(def_row[3]), 0.0)
		root_node.add_child(mi)


func _build_ambient_dust_particles() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if get_node_or_null("AmbientDust") != null:
		return
	var root_node := Node3D.new()
	root_node.name = "AmbientDust"
	add_child(root_node)

	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(0.86, 0.92, 0.98, 0.14), Color(0.86, 0.92, 0.98, 0.0)])
	var grad_tex := GradientTexture2D.new()
	grad_tex.gradient = grad
	grad_tex.width = 32
	grad_tex.height = 32
	grad_tex.fill = GradientTexture2D.FILL_RADIAL
	grad_tex.fill_from = Vector2(0.5, 0.5)
	grad_tex.fill_to = Vector2(0.5, 0.0)

	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.88, 0.92, 0.96, 0.16)
	mat.albedo_texture = grad_tex
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES

	var qm := QuadMesh.new()
	qm.size = Vector2(0.035, 0.035)
	qm.material = mat

	for pair in [
		["Dust_Hub", Vector3(0.0, 2.4, 7.0), Vector3(6.5, 1.8, 3.8)],
		["Dust_Spine", Vector3(0.0, 1.8, -8.0), Vector3(1.6, 1.4, 8.0)],
		["Dust_Quarantine", Vector3(0.0, 2.6, -26.5), Vector3(8.0, 1.8, 4.5)],
		["Steam_B05", Vector3(2.4, -1.4, 37.2), Vector3(1.4, 0.9, 5.2)],
	]:
		var p := CPUParticles3D.new()
		p.name = str(pair[0])
		p.position = pair[1]
		p.mesh = qm
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.amount = 28
		p.lifetime = 5.5
		p.preprocess = 2.0
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = pair[2]
		p.direction = Vector3(0.2, 0.15, 0.1)
		p.spread = 180.0
		p.gravity = Vector3(0.0, -0.015, 0.0)
		p.initial_velocity_min = 0.04
		p.initial_velocity_max = 0.12
		p.scale_amount_min = 0.6
		p.scale_amount_max = 1.4
		root_node.add_child(p)
