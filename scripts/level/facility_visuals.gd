class_name FacilityVisuals
extends Node3D

var _flicker_time: float = 0.0
var _light_front: OmniLight3D = null
var _light_emg1: OmniLight3D = null
var _light_emg2: OmniLight3D = null
var _light_lab1: OmniLight3D = null
var _light_tunnel_w: OmniLight3D = null
var _base_front_energy: float = 0.55
var _base_emg1_energy: float = 0.5
var _base_emg2_energy: float = 0.45
var _base_lab1_energy: float = 1.25
var _base_tunnel_w_energy: float = 0.85
var _led_green_mat: StandardMaterial3D = null
var _led_red_mat: StandardMaterial3D = null
var _prop_mats: Dictionary = {}
var _surged_lights: Dictionary = {}
var _surge_spark_mat: StandardMaterial3D = null
var _cable_emissive_mat: StandardMaterial3D = null
var _evacuation_lighting: bool = false
var _evac_lights: Array[OmniLight3D] = []
var _evac_orig_colors: Dictionary = {}
var _evac_orig_energies: Dictionary = {}


func _ready() -> void:
	_apply_procedural_materials()
	_cache_emergency_lights()
	_build_environmental_storytelling()
	_build_environmental_decals()
	_build_power_cables()
	_build_ssr_puddles()
	_build_ambient_dust_particles()


func set_multi_shadow_enabled(enabled: bool) -> void:
	var elev_light := get_node_or_null("Lighting/ElevatorMainLight") as OmniLight3D
	if elev_light != null:
		elev_light.shadow_enabled = enabled
	var front_light := get_node_or_null("Lighting/HallwayFrontLight") as OmniLight3D
	if front_light != null:
		front_light.shadow_enabled = enabled
	var grp := get_node_or_null("Lighting/SwingingLights")
	if grp == null:
		return
	for child in grp.get_children():
		if child.has_method("set_shadow_casting"):
			child.call("set_shadow_casting", enabled)


func _cache_emergency_lights() -> void:
	_light_front = get_node_or_null("Lighting/HallwayFrontLight") as OmniLight3D
	_light_emg1 = get_node_or_null("Lighting/HallwayEmergencyLight1") as OmniLight3D
	_light_emg2 = get_node_or_null("Lighting/HallwayEmergencyLight2") as OmniLight3D
	_light_lab1 = get_node_or_null("Lighting/LabB04EmergencyLight1") as OmniLight3D
	_light_tunnel_w = get_node_or_null("Lighting/TunnelLightWest") as OmniLight3D
	if _light_front:
		_base_front_energy = _light_front.light_energy
	if _light_emg1:
		_base_emg1_energy = _light_emg1.light_energy
	if _light_emg2:
		_base_emg2_energy = _light_emg2.light_energy
	if _light_lab1:
		_base_lab1_energy = _light_lab1.light_energy
	if _light_tunnel_w:
		_base_tunnel_w_energy = _light_tunnel_w.light_energy
	_evac_lights.clear()
	_evac_orig_colors.clear()
	_evac_orig_energies.clear()
	var evac_names: Array[String] = [
		"HallwayFrontLight",
		"HallwayEmergencyLight1",
		"HallwayEmergencyLight2",
		"LabB04EmergencyLight1",
		"LabB04EmergencyLight2",
		"TunnelLightWest",
		"TunnelLightEast",
		"StorageWorkLight",
		"ServerRoomWorkLight",
		"OfficeWorkLight",
		"TunnelCrossLight",
		"CCTVLight1",
	]
	for lname in evac_names:
		var light_node := get_node_or_null("Lighting/" + lname) as OmniLight3D
		if light_node != null:
			_evac_lights.append(light_node)
			_evac_orig_colors[lname] = light_node.light_color
			_evac_orig_energies[lname] = light_node.light_energy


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

	# Slow dual-sine emergency flicker (<= 1.8 Hz, WCAG-safe) or evacuation crimson pulse.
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
		if _light_front:
			if _surged_lights.has("HallwayFrontLight"):
				_light_front.light_energy = _get_surge_energy("HallwayFrontLight", _base_front_energy)
			else:
				var f := 0.86 + 0.14 * sin(_flicker_time * 3.1)
				_light_front.light_energy = _base_front_energy * f
		if _light_emg1:
			if _surged_lights.has("HallwayEmergencyLight1"):
				_light_emg1.light_energy = _get_surge_energy("HallwayEmergencyLight1", _base_emg1_energy)
			else:
				var e1 := 0.82 + 0.18 * sin(_flicker_time * 4.7 + 1.2)
				_light_emg1.light_energy = _base_emg1_energy * e1
		if _light_emg2:
			if _surged_lights.has("HallwayEmergencyLight2"):
				_light_emg2.light_energy = _get_surge_energy("HallwayEmergencyLight2", _base_emg2_energy)
			else:
				var e2 := 0.85 + 0.15 * sin(_flicker_time * 3.8 + 2.7)
				_light_emg2.light_energy = _base_emg2_energy * e2
		if _light_lab1:
			if _surged_lights.has("LabB04EmergencyLight1"):
				_light_lab1.light_energy = _get_surge_energy("LabB04EmergencyLight1", _base_lab1_energy)
			else:
				var lb := 0.84 + 0.16 * sin(_flicker_time * 2.4 + 0.6)
				_light_lab1.light_energy = _base_lab1_energy * lb
		if _light_tunnel_w:
			if _surged_lights.has("TunnelLightWest"):
				_light_tunnel_w.light_energy = _get_surge_energy("TunnelLightWest", _base_tunnel_w_energy)
			else:
				var tw := 0.80 + 0.20 * sin(_flicker_time * 5.1 + 1.9)
				_light_tunnel_w.light_energy = _base_tunnel_w_energy * tw
	if _led_green_mat:
		_led_green_mat.emission_energy_multiplier = 0.9 + 0.55 * (0.5 + 0.5 * sin(_flicker_time * 2.8))
	if _led_red_mat:
		_led_red_mat.emission_energy_multiplier = 0.65 + 0.85 * (0.5 + 0.5 * sin(_flicker_time * 4.2 + 1.1))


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


func clear_all_surges() -> void:
	_surged_lights.clear()
	set_evacuation_lighting(false)
	if _light_front:
		_light_front.light_energy = _base_front_energy
	if _light_emg1:
		_light_emg1.light_energy = _base_emg1_energy
	if _light_emg2:
		_light_emg2.light_energy = _base_emg2_energy
	if _light_lab1:
		_light_lab1.light_energy = _base_lab1_energy
	if _light_tunnel_w:
		_light_tunnel_w.light_energy = _base_tunnel_w_energy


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

	# Floors (distinct PBR surface response per area; damp concrete reflects flashlight beams)
	var floor_elevator := _make_pbr_material("rusty_metal", Color(0.82, 0.78, 0.70), 0.68, 0.24, 1.1, 0.42)
	var floor_hallway := _make_pbr_material("industrial_floor", Color(0.76, 0.80, 0.84), 0.58, 0.05, 1.2, 0.38)
	var floor_storage := _make_pbr_material("industrial_floor", Color(0.84, 0.76, 0.68), 0.58, 0.05, 1.2, 0.38)
	var floor_server := _make_pbr_material("rusty_metal", Color(0.55, 0.64, 0.76), 0.55, 0.26, 1.1, 0.45)
	var floor_office := _make_pbr_material("office_floor", Color(0.78, 0.82, 0.78), 0.68, 0.04, 1.25, 0.45)
	var floor_lab := _make_pbr_material("office_floor", Color(0.62, 0.74, 0.66), 0.64, 0.08, 1.25, 0.45)
	var floor_tunnel := _make_pbr_material("rusty_metal", Color(0.58, 0.44, 0.36), 0.74, 0.20, 1.2, 0.46)
	var floor_generator := _make_pbr_material("industrial_floor", Color(0.46, 0.50, 0.52), 0.16, 0.22, 1.15, 0.42)
	var floor_cctv := _make_pbr_material("office_floor", Color(0.54, 0.62, 0.68), 0.52, 0.12, 1.15, 0.44)
	var floor_catwalk := _make_pbr_material("rusty_metal", Color(0.48, 0.52, 0.56), 0.56, 0.28, 1.2, 0.52)
	var floor_director := _make_pbr_material("office_floor", Color(0.64, 0.56, 0.48), 0.42, 0.10, 1.1, 0.46)

	# Walls (world-triplanar PBR prevents stretching on CSG boxes)
	var wall_elevator := _make_pbr_material("rusty_metal", Color(0.76, 0.72, 0.64), 0.75, 0.24, 1.15, 0.38)
	var wall_hallway := _make_pbr_material("concrete_walls", Color(0.72, 0.76, 0.80), 0.88, 0.04, 1.35, 0.34)
	var wall_storage := _make_pbr_material("concrete_walls", Color(0.82, 0.72, 0.64), 0.88, 0.04, 1.35, 0.34)
	var wall_server := _make_pbr_material("rusty_metal", Color(0.46, 0.54, 0.66), 0.70, 0.26, 1.2, 0.38)
	var wall_office := _make_pbr_material("concrete_walls", Color(0.70, 0.76, 0.72), 0.88, 0.04, 1.35, 0.34)
	var wall_lab := _make_pbr_material("concrete_walls", Color(0.56, 0.68, 0.60), 0.84, 0.06, 1.35, 0.36)
	var wall_tunnel := _make_pbr_material("rusty_metal", Color(0.58, 0.44, 0.36), 0.76, 0.20, 1.25, 0.42)
	var wall_generator := _make_pbr_material("concrete_walls", Color(0.52, 0.50, 0.46), 0.74, 0.22, 1.4, 0.32)
	var wall_director := _make_pbr_material("concrete_walls", Color(0.58, 0.56, 0.52), 0.72, 0.16, 1.2, 0.38)
	var mat_glass := StandardMaterial3D.new()
	mat_glass.albedo_color = Color(0.42, 0.72, 0.62, 0.26)
	mat_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_glass.roughness = 0.08
	mat_glass.metallic = 0.22

	var mat_ceiling := _make_pbr_material("ceiling_panel", Color(0.52, 0.56, 0.62), 0.78, 0.22, 0.72, 0.35)
	var mat_tunnel_ceiling := _make_pbr_material("ceiling_panel", Color(0.42, 0.38, 0.36), 0.84, 0.22, 0.72, 0.38)

	var floors := geo.get_node_or_null("Floors")
	if floors:
		for child in floors.get_children():
			if not (child is CSGPrimitive3D):
				continue
			var n := child.name
			var assigned := floor_hallway
			if n.contains("Elevator"):
				assigned = floor_elevator
			elif n.contains("Generator"):
				assigned = floor_generator
			elif n.contains("CCTV"):
				assigned = floor_cctv
			elif n.contains("Catwalk") or n.contains("Ramp") or n.contains("Stair"):
				assigned = floor_catwalk
			elif n.contains("Director"):
				assigned = floor_director
			elif n.contains("LabB04"):
				assigned = floor_lab
			elif n.contains("Tunnel"):
				assigned = floor_tunnel
			elif n.contains("Storage"):
				assigned = floor_storage
			elif n.contains("Server"):
				assigned = floor_server
			elif n.contains("Office"):
				assigned = floor_office
			(child as CSGPrimitive3D).material = assigned

	for group_name in ["OuterWalls", "InteriorWalls"]:
		var grp := geo.get_node_or_null(group_name)
		if grp == null:
			continue
		for child in grp.get_children():
			if not (child is CSGPrimitive3D):
				continue
			var n := child.name
			var assigned := wall_hallway
			if n.contains("Glass"):
				assigned = mat_glass
			elif n == "CentralIsland":
				assigned = wall_hallway
			elif n.contains("Generator"):
				assigned = wall_generator
			elif n.contains("Director"):
				assigned = wall_director
			elif n.contains("Catwalk") or n.contains("Rail"):
				assigned = floor_catwalk
			elif n.contains("LabB04"):
				assigned = wall_lab
			elif n.contains("Tunnel"):
				assigned = wall_tunnel
			elif n.contains("Elev"):
				assigned = wall_elevator
			elif n.contains("Server"):
				assigned = wall_server
			elif n.contains("Storage"):
				assigned = wall_storage
			elif n.contains("Office"):
				assigned = wall_office
			(child as CSGPrimitive3D).material = assigned

	var ceilings := geo.get_node_or_null("Ceilings")
	if ceilings:
		for child in ceilings.get_children():
			if child is CSGPrimitive3D:
				var cn := child.name
				(child as CSGPrimitive3D).material = mat_tunnel_ceiling if cn.contains("Tunnel") else mat_ceiling

	var trim := get_node_or_null("ElevatorHazardTrim") as MeshInstance3D
	if trim:
		var mat_hazard := StandardMaterial3D.new()
		mat_hazard.albedo_texture = _tex_hazard()
		mat_hazard.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mat_hazard.roughness = 0.74
		mat_hazard.metallic = 0.12
		mat_hazard.uv1_triplanar = false
		mat_hazard.uv1_scale = Vector3(4.0, 1.0, 1.0)
		trim.material_override = mat_hazard

	_apply_prop_materials()


func _apply_prop_materials() -> void:
	var props := get_node_or_null("PropPlaceholders")
	if props == null:
		return

	var mat_rack := _make_pbr_material("rusty_metal", Color(0.62, 0.56, 0.48), 0.78, 0.26, 1.1, 0.65)
	var mat_srv := StandardMaterial3D.new()
	mat_srv.albedo_texture = _tex_server_rack()
	mat_srv.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat_srv.roughness = 0.62
	mat_srv.metallic = 0.42
	mat_srv.uv1_triplanar = true
	mat_srv.uv1_scale = Vector3(0.45, 0.45, 0.45)
	mat_srv.emission_enabled = true
	mat_srv.emission = Color(0.16, 0.36, 0.44, 1.0)
	mat_srv.emission_energy_multiplier = 0.08
	var mat_desk := _make_pbr_material("concrete_walls", Color(0.66, 0.60, 0.52), 0.72, 0.08, 0.9, 0.8)

	for pair in [["StorageProps", mat_rack], ["ServerProps", mat_srv], ["OfficeProps", mat_desk]]:
		var grp := props.get_node_or_null(pair[0])
		if grp == null:
			continue
		for body in grp.get_children():
			var mesh := body.get_node_or_null("Mesh") as MeshInstance3D
			if mesh:
				mesh.material_override = pair[1]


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
	var color_path := base_path + "color.jpg"
	if ResourceLoader.exists(color_path):
		mat.albedo_texture = load(color_path) as Texture2D

	var normal_path := base_path + "normal_gl.jpg"
	if ResourceLoader.exists(normal_path):
		mat.normal_enabled = true
		mat.normal_texture = load(normal_path) as Texture2D
		mat.normal_scale = normal_scale_val

	var rough_path := base_path + "roughness.jpg"
	if ResourceLoader.exists(rough_path):
		mat.roughness = roughness_mult
		mat.roughness_texture = load(rough_path) as Texture2D
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	else:
		mat.roughness = roughness_mult

	var ao_path := base_path + "ao.jpg"
	if ResourceLoader.exists(ao_path):
		mat.ao_enabled = true
		mat.ao_on_uv2 = false
		mat.ao_texture = load(ao_path) as Texture2D
		mat.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		mat.ao_light_affect = 0.65

	var metal_path := base_path + "metallic.jpg"
	if ResourceLoader.exists(metal_path):
		mat.metallic = metallic_val
		mat.metallic_texture = load(metal_path) as Texture2D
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
			var stripe := ((x + y) % 64) < 32
			var base := yellow if stripe else black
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


func _tex_server_rack() -> ImageTexture:
	var img := Image.create(128, 128, false, Image.FORMAT_RGB8)
	var dark := Color(0.11, 0.13, 0.18)
	var slot := Color(0.06, 0.07, 0.10)
	var led_g := Color(0.22, 0.85, 0.45)
	var led_a := Color(0.95, 0.58, 0.18)
	for y in range(128):
		for x in range(128):
			var is_slot := (y % 16) >= 4 and (y % 16) <= 10 and x >= 10 and x <= 118
			var col := slot if is_slot else dark
			if is_slot and (y % 16) == 7:
				if x == 18 or x == 26:
					col = led_g
				elif x == 34 and ((y / 16) % 2 == 0):
					col = led_a
			img.set_pixel(x, y, col)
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
	var mat_wood := _pmat("wood_crate", Color(0.46, 0.34, 0.20), 0.0, 0.85)
	var mat_cardboard := _pmat("cardboard", Color(0.56, 0.45, 0.30), 0.0, 0.90)
	var mat_drum := _pmat("drum_blue", Color(0.18, 0.32, 0.44), 0.55, 0.50)
	var mat_hazard := _pmat("hazard_band", Color(0.90, 0.66, 0.14), 0.15, 0.52)
	var mat_coil := _pmat("coil_amber", Color(0.68, 0.44, 0.18), 0.55, 0.38, Color(0.82, 0.48, 0.16), 0.40)
	var mat_chute_glow := _pmat("chute_olive", Color(0.28, 0.42, 0.24), 0.18, 0.42, Color(0.32, 0.52, 0.26), 0.42)
	var mat_crt := _pmat("crt_beige", Color(0.68, 0.65, 0.56), 0.08, 0.70)
	var mat_screen := _pmat("crt_screen", Color(0.14, 0.44, 0.34), 0.1, 0.3, Color(0.18, 0.62, 0.44), 0.48)
	var mat_pipe := _pmat("pipe_gray", Color(0.28, 0.30, 0.33), 0.62, 0.46)
	_led_green_mat = _pmat("srv_led_g", Color(0.22, 0.95, 0.44), 0.0, 0.2, Color(0.22, 0.95, 0.44), 1.2)
	_led_red_mat = _pmat("srv_led_r", Color(0.95, 0.24, 0.20), 0.0, 0.2, Color(0.95, 0.24, 0.20), 1.0)

	# Safe Elevator iron frame & flanking grate bars (full 2.4m doorway stays clear)
	var elev_grp := Node3D.new()
	elev_grp.name = "ElevatorFrame"
	model_root.add_child(elev_grp)
	_add_decor_box(elev_grp, "JambL", Vector3(0.16, 2.75, 0.24), Vector3(-1.28, 1.375, 12.14), mat_steel)
	_add_decor_box(elev_grp, "JambR", Vector3(0.16, 2.75, 0.24), Vector3(1.28, 1.375, 12.14), mat_steel)
	_add_decor_box(elev_grp, "HeaderTrack", Vector3(2.85, 0.20, 0.28), Vector3(0, 2.72, 12.14), mat_steel)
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

	# Upgrade ChargingDock with Poly Haven power_box_01 + glowing induction coils
	var dock := get_node_or_null("Markers/Interactables/ChargingDock")
	if dock != null and dock.get_node_or_null("ModelRoot") == null:
		var dm := Node3D.new()
		dm.name = "ModelRoot"
		dock.add_child(dm)
		var dock_mesh := dock.get_node_or_null("Mesh") as Node3D
		if dock_mesh:
			dock_mesh.visible = false
		var pbox := LootModelFactory.instantiate_normalized_gltf(
			"res://assets/models/polyhaven/power_box_01/power_box_01_1k.gltf", 1.25, true, false
		)
		if pbox != null:
			pbox.position = Vector3(0.0, -0.61, 0.0)
			dm.add_child(pbox)
		# Bolted steel backplate, brackets, caps, and floor struts grounding the induction coils.
		_add_decor_box(dm, "CoilBackplate", Vector3(0.66, 0.60, 0.08), Vector3(0.0, 0.28, 0.42), mat_steel)
		_add_decor_box(dm, "CoilBracketLower", Vector3(0.66, 0.07, 0.22), Vector3(0.0, 0.04, 0.51), mat_steel)
		_add_decor_box(dm, "CoilBracketUpper", Vector3(0.66, 0.06, 0.22), Vector3(0.0, 0.52, 0.51), mat_steel)
		_add_decor_box(dm, "CoilStrutL", Vector3(0.08, 0.58, 0.08), Vector3(-0.26, -0.25, 0.52), mat_steel)
		_add_decor_box(dm, "CoilStrutR", Vector3(0.08, 0.58, 0.08), Vector3(0.26, -0.25, 0.52), mat_steel)
		_add_decor_cyl(dm, "CoilL", 0.075, 0.44, Vector3(-0.20, 0.28, 0.52), mat_coil, Vector3.ZERO, 10)
		_add_decor_cyl(dm, "CoilR", 0.075, 0.44, Vector3(0.20, 0.28, 0.52), mat_coil, Vector3.ZERO, 10)
		_add_decor_cyl(dm, "CoilCapTopL", 0.09, 0.05, Vector3(-0.20, 0.50, 0.52), mat_steel, Vector3.ZERO, 10)
		_add_decor_cyl(dm, "CoilCapBotL", 0.09, 0.05, Vector3(-0.20, 0.06, 0.52), mat_steel, Vector3.ZERO, 10)
		_add_decor_cyl(dm, "CoilCapTopR", 0.09, 0.05, Vector3(0.20, 0.50, 0.52), mat_steel, Vector3.ZERO, 10)
		_add_decor_cyl(dm, "CoilCapBotR", 0.09, 0.05, Vector3(0.20, 0.06, 0.52), mat_steel, Vector3.ZERO, 10)
		_add_decor_box(dm, "HazardBase", Vector3(0.92, 0.10, 1.30), Vector3(0, -0.56, 0.08), mat_hazard)

	# Upgrade LootDepositBox with Poly Haven utility_box_01 + glowing green intake bar
	var deposit := get_node_or_null("Markers/Interactables/LootDepositBox")
	if deposit != null and deposit.get_node_or_null("ModelRoot") == null:
		var bm := Node3D.new()
		bm.name = "ModelRoot"
		deposit.add_child(bm)
		var dep_mesh := deposit.get_node_or_null("Mesh") as Node3D
		if dep_mesh:
			dep_mesh.visible = false
		var ubox := LootModelFactory.instantiate_normalized_gltf(
			"res://assets/models/polyhaven/utility_box_01/utility_box_01_1k.gltf", 1.35, true, false
		)
		if ubox != null:
			ubox.position = Vector3(0.0, -0.55, 0.0)
			bm.add_child(ubox)
		_add_decor_box(
			bm, "IntakeGlowBar", Vector3(0.68, 0.07, 0.08), Vector3(0, 0.40, 0.62), mat_chute_glow, Vector3.ZERO, false
		)

	# Storage Room: Poly Haven worn_metal_rack + crates, cardboard boxes & metal drum (NavMesh-safe)
	var storage_props := get_node_or_null("PropPlaceholders/StorageProps")
	if storage_props != null:
		var idx := 0
		for rack in storage_props.get_children():
			idx += 1
			var rm := Node3D.new()
			rm.name = "DecorRoot"
			rack.add_child(rm)
			var ph_mesh := rack.get_node_or_null("Mesh") as Node3D
			var rack_gltf := LootModelFactory.instantiate_normalized_gltf(
				"res://assets/models/polyhaven/worn_metal_rack/worn_metal_rack_1k.gltf", 2.4, true, false
			)
			if rack_gltf != null:
				if ph_mesh:
					ph_mesh.visible = false
				rack_gltf.position = Vector3(0.0, -1.2, 0.0)
				rack_gltf.rotation_degrees = Vector3(0.0, 90.0, 0.0)
				rm.add_child(rack_gltf)
			var crate := LootModelFactory.instantiate_normalized_gltf(
				"res://assets/models/polyhaven/wooden_crate_01/wooden_crate_01_1k.gltf", 0.78, true, false
			)
			if crate != null:
				crate.position = Vector3(0.0, 0.92, -0.75)
				crate.rotation_degrees = Vector3(0.0, 12.0 * (1 if idx % 2 == 0 else -1), 0.0)
				rm.add_child(crate)
			else:
				_add_decor_box(rm, "CrateA", Vector3(0.72, 0.52, 0.82), Vector3(0, 1.46, -1.2), mat_wood)
			var cbox := LootModelFactory.instantiate_normalized_gltf(
				"res://assets/models/polyhaven/cardboard_box_01/cardboard_box_01_1k.gltf", 0.58, true, false
			)
			if cbox != null:
				cbox.position = Vector3(0.04, 0.92, 0.15)
				cbox.rotation_degrees = Vector3(0.0, -14.0 if idx % 2 == 0 else 18.0, 0.0)
				rm.add_child(cbox)
			else:
				_add_decor_box(rm, "CardboardA", Vector3(0.56, 0.42, 0.60), Vector3(0.05, 1.41, 0.0), mat_cardboard)
			var barrel := LootModelFactory.instantiate_normalized_gltf(
				"res://assets/models/polyhaven/Barrel_01/Barrel_01_1k.gltf", 0.88, true, false
			)
			if barrel != null:
				barrel.position = Vector3(0.0, -1.2, 1.85 if idx % 2 == 0 else -1.85)
				rm.add_child(barrel)
			else:
				_add_decor_cyl(rm, "MetalDrum", 0.34, 0.76, Vector3(0, 1.58, 1.25), mat_drum, Vector3.ZERO, 10)

	# Server Room: animated green/red LED strips + wall-mounted industrial boxes
	var server_props := get_node_or_null("PropPlaceholders/ServerProps")
	if server_props != null:
		for rack in server_props.get_children():
			var sm := Node3D.new()
			sm.name = "DecorRoot"
			rack.add_child(sm)
			_add_decor_box(
				sm,
				"LedStripG_L",
				Vector3(0.04, 1.85, 0.04),
				Vector3(-0.52, 0.1, -1.3),
				_led_green_mat,
				Vector3.ZERO,
				false
			)
			_add_decor_box(
				sm,
				"LedStripR_L",
				Vector3(0.04, 1.15, 0.04),
				Vector3(-0.52, 0.25, 0.9),
				_led_red_mat,
				Vector3.ZERO,
				false
			)
			_add_decor_box(
				sm,
				"LedStripG_R",
				Vector3(0.04, 1.85, 0.04),
				Vector3(0.52, 0.1, 1.2),
				_led_green_mat,
				Vector3.ZERO,
				false
			)
			_add_decor_box(
				sm,
				"LedStripR_R",
				Vector3(0.04, 1.05, 0.04),
				Vector3(0.52, -0.1, -0.8),
				_led_red_mat,
				Vector3.ZERO,
				false
			)

	var srv_wall_props := Node3D.new()
	srv_wall_props.name = "ServerWallProps"
	model_root.add_child(srv_wall_props)
	var srv_pbox := LootModelFactory.instantiate_normalized_gltf(
		"res://assets/models/polyhaven/power_box_01/power_box_01_1k.gltf", 0.95, true, false
	)
	if srv_pbox != null:
		srv_pbox.position = Vector3(-17.45, 0.95, -10.2)
		srv_pbox.rotation_degrees = Vector3(0.0, 90.0, 0.0)
		srv_wall_props.add_child(srv_pbox)
	var srv_ubox := LootModelFactory.instantiate_normalized_gltf(
		"res://assets/models/polyhaven/utility_box_01/utility_box_01_1k.gltf", 1.0, true, false
	)
	if srv_ubox != null:
		srv_ubox.position = Vector3(-17.45, 0.0, -7.8)
		srv_ubox.rotation_degrees = Vector3(0.0, 90.0, 0.0)
		srv_wall_props.add_child(srv_ubox)

	# Office / Cafeteria: Poly Haven metal_office_desk, classic_laptop, SchoolChair_01 & cardboard box
	var office_props := get_node_or_null("PropPlaceholders/OfficeProps")
	if office_props != null:
		var oidx := 0
		for desk in office_props.get_children():
			oidx += 1
			var om := Node3D.new()
			om.name = "DecorRoot"
			desk.add_child(om)
			var desk_ph := desk.get_node_or_null("Mesh") as Node3D
			var desk_gltf := LootModelFactory.instantiate_normalized_gltf(
				"res://assets/models/polyhaven/metal_office_desk/metal_office_desk_1k.gltf", 1.85, true, false
			)
			if desk_gltf != null:
				if desk_ph:
					desk_ph.visible = false
				desk_gltf.position = Vector3(0.0, -0.45, 0.0)
				om.add_child(desk_gltf)
			var laptop := LootModelFactory.instantiate_normalized_gltf(
				"res://assets/models/polyhaven/classic_laptop/classic_laptop_1k.gltf", 0.42, true, false
			)
			if laptop != null:
				laptop.position = Vector3(-0.32, 0.34, -0.05)
				laptop.rotation_degrees = Vector3(0.0, -14.0 if oidx % 2 == 0 else 12.0, 0.0)
				om.add_child(laptop)
			else:
				_add_decor_box(om, "CrtBody", Vector3(0.52, 0.44, 0.46), Vector3(-0.35, 0.67, -0.18), mat_crt)
			if oidx % 2 == 0:
				var desk_box := LootModelFactory.instantiate_normalized_gltf(
					"res://assets/models/polyhaven/cardboard_box_01/cardboard_box_01_1k.gltf", 0.42, true, false
				)
				if desk_box != null:
					desk_box.position = Vector3(0.45, 0.34, -0.08)
					desk_box.rotation_degrees = Vector3(0.0, 22.0, 0.0)
					om.add_child(desk_box)
			var chair := LootModelFactory.instantiate_normalized_gltf(
				"res://assets/models/polyhaven/SchoolChair_01/SchoolChair_01_1k.gltf", 0.88, true, false
			)
			if chair != null:
				chair.position = Vector3(0.15, -0.45, 0.72)
				chair.rotation_degrees = Vector3(0.0, 180.0 + (10.0 if oidx % 2 == 0 else -12.0), 0.0)
				om.add_child(chair)

	# Central Hallway storytelling props (tucked clear of 4m corridors & NavMesh)
	var hall_props := Node3D.new()
	hall_props.name = "HallwayProps"
	model_root.add_child(hall_props)
	var wet_sign := LootModelFactory.instantiate_normalized_gltf(
		"res://assets/models/polyhaven/WetFloorSign_01/WetFloorSign_01_1k.gltf", 0.68, true, false
	)
	if wet_sign != null:
		wet_sign.name = "WetFloorSign"
		wet_sign.position = Vector3(2.05, 0.0, 5.65)
		wet_sign.rotation_degrees = Vector3(0.0, -24.0, 0.0)
		hall_props.add_child(wet_sign)
	var hall_barrel := LootModelFactory.instantiate_normalized_gltf(
		"res://assets/models/polyhaven/Barrel_01/Barrel_01_1k.gltf", 0.90, true, false
	)
	if hall_barrel != null:
		hall_barrel.position = Vector3(-5.25, 0.0, 11.25)
		hall_props.add_child(hall_barrel)

	# Dark steel baseboard/plinth trims to ground walls & CentralIsland solidly to floor
	var base_grp := Node3D.new()
	base_grp.name = "Baseboards"
	model_root.add_child(base_grp)
	var mat_base := _pmat("baseboard_steel", Color(0.08, 0.09, 0.11), 0.55, 0.68)
	_add_decor_box(
		base_grp,
		"CentralIslandPlinth",
		Vector3(3.72, 0.16, 3.72),
		Vector3(0.0, 0.08, 4.0),
		mat_base,
		Vector3.ZERO,
		false
	)
	_add_decor_box(
		base_grp, "HallWallBase_W", Vector3(0.08, 0.16, 12.0), Vector3(-5.78, 0.08, 6.0), mat_base, Vector3.ZERO, false
	)
	_add_decor_box(
		base_grp, "HallWallBase_E", Vector3(0.08, 0.16, 12.0), Vector3(5.78, 0.08, 6.0), mat_base, Vector3.ZERO, false
	)
	_add_decor_box(
		base_grp,
		"ElevWallBase_L_Hall",
		Vector3(2.90, 0.16, 0.08),
		Vector3(-2.70, 0.08, 11.78),
		mat_base,
		Vector3.ZERO,
		false
	)
	_add_decor_box(
		base_grp,
		"ElevWallBase_R_Hall",
		Vector3(2.90, 0.16, 0.08),
		Vector3(2.70, 0.08, 11.78),
		mat_base,
		Vector3.ZERO,
		false
	)
	_add_decor_box(
		base_grp,
		"ElevWallBase_L_In",
		Vector3(2.90, 0.16, 0.08),
		Vector3(-2.70, 0.08, 12.22),
		mat_base,
		Vector3.ZERO,
		false
	)
	_add_decor_box(
		base_grp,
		"ElevWallBase_R_In",
		Vector3(2.90, 0.16, 0.08),
		Vector3(2.70, 0.08, 12.22),
		mat_base,
		Vector3.ZERO,
		false
	)

	# Overhead ceiling conduit pipes in Server Room & Central Hallway (zero NavMesh impact)
	var pipe_grp := Node3D.new()
	pipe_grp.name = "CeilingConduits"
	model_root.add_child(pipe_grp)
	_add_decor_cyl(pipe_grp, "HallPipeL", 0.065, 16.0, Vector3(-3.2, 3.55, 3.8), mat_pipe, Vector3(90, 0, 0), 8)
	_add_decor_cyl(pipe_grp, "HallPipeR", 0.065, 16.0, Vector3(3.2, 3.55, 3.8), mat_pipe, Vector3(90, 0, 0), 8)
	_add_decor_cyl(pipe_grp, "ServerTray", 0.09, 10.0, Vector3(-12.0, 3.55, -11.0), mat_steel, Vector3(90, 0, 0), 8)
	_add_decor_box(pipe_grp, "ServerTrayBar", Vector3(0.55, 0.08, 10.0), Vector3(-12.0, 3.52, -11.0), mat_steel)
	_add_decor_box(pipe_grp, "JunctionBox1", Vector3(0.42, 0.26, 0.42), Vector3(-3.2, 3.55, 6.2), mat_steel)
	_add_decor_box(pipe_grp, "JunctionBox2", Vector3(0.42, 0.26, 0.42), Vector3(3.2, 3.55, 1.4), mat_steel)

	# Area 6: Lab Karantina B-04 props & breached Subjek #09 containment pod (NavMesh-safe)
	var lab_props := get_node_or_null("PropPlaceholders/LabB04Props")
	if lab_props != null:
		var mat_bio := _pmat("lab_bio_glass", Color(0.18, 0.72, 0.36, 0.45), 0.15, 0.18, Color(0.16, 0.85, 0.38), 0.95)
		mat_bio.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var lidx := 0
		for prop in lab_props.get_children():
			lidx += 1
			var lm := Node3D.new()
			lm.name = "DecorRoot"
			prop.add_child(lm)
			var ph := prop.get_node_or_null("Mesh") as Node3D
			if prop.name.begins_with("LabTable"):
				var desk_gltf := LootModelFactory.instantiate_normalized_gltf(
					"res://assets/models/polyhaven/metal_office_desk/metal_office_desk_1k.gltf", 1.85, true, false
				)
				if desk_gltf != null:
					if ph:
						ph.visible = false
					desk_gltf.position = Vector3(0.0, -0.45, 0.0)
					lm.add_child(desk_gltf)
				var lab_laptop := LootModelFactory.instantiate_normalized_gltf(
					"res://assets/models/polyhaven/classic_laptop/classic_laptop_1k.gltf", 0.42, true, false
				)
				if lab_laptop != null:
					lab_laptop.position = Vector3(-0.36, 0.34, -0.05)
					lab_laptop.rotation_degrees = Vector3(0.0, 12.0 if lidx % 2 == 0 else -14.0, 0.0)
					lm.add_child(lab_laptop)
				var lab_chair := LootModelFactory.instantiate_normalized_gltf(
					"res://assets/models/polyhaven/SchoolChair_01/SchoolChair_01_1k.gltf", 0.88, true, false
				)
				if lab_chair != null:
					lab_chair.position = Vector3(0.15, -0.45, 0.72)
					lab_chair.rotation_degrees = Vector3(0.0, 180.0, 0.0)
					lm.add_child(lab_chair)
			elif prop.name == "ContainmentPod":
				if ph:
					ph.visible = false
				_add_decor_cyl(lm, "PodBase", 1.05, 0.32, Vector3(0, -1.09, 0), mat_steel, Vector3.ZERO, 12)
				_add_decor_cyl(lm, "PodCap", 1.08, 0.28, Vector3(0, 1.11, 0), mat_steel, Vector3.ZERO, 12)
				_add_decor_cyl(lm, "PodBioCore", 0.84, 1.88, Vector3(0, 0.0, 0), mat_bio, Vector3.ZERO, 12)
				for a_i in range(4):
					var ang := deg_to_rad(45.0 + float(a_i) * 90.0)
					_add_decor_cyl(
						lm,
						"PodPillar_%d" % a_i,
						0.08,
						2.32,
						Vector3(cos(ang) * 0.92, 0.0, sin(ang) * 0.92),
						mat_steel,
						Vector3.ZERO,
						8
					)
				var pod_ctrl := LootModelFactory.instantiate_normalized_gltf(
					"res://assets/models/polyhaven/power_box_01/power_box_01_1k.gltf", 0.95, true, false
				)
				if pod_ctrl != null:
					pod_ctrl.position = Vector3(1.18, -1.25, 0.0)
					pod_ctrl.rotation_degrees = Vector3(0.0, -90.0, 0.0)
					lm.add_child(pod_ctrl)

	var lab_decor := Node3D.new()
	lab_decor.name = "LabDecor"
	model_root.add_child(lab_decor)
	var lab_barrel := LootModelFactory.instantiate_normalized_gltf(
		"res://assets/models/polyhaven/Barrel_01/Barrel_01_1k.gltf", 0.90, true, false
	)
	if lab_barrel != null:
		lab_barrel.position = Vector3(-12.9, 0.0, -22.2)
		lab_decor.add_child(lab_barrel)
	var lab_crate := LootModelFactory.instantiate_normalized_gltf(
		"res://assets/models/polyhaven/wooden_crate_01/wooden_crate_01_1k.gltf", 0.85, true, false
	)
	if lab_crate != null:
		lab_crate.position = Vector3(12.6, 0.0, -32.6)
		lab_crate.rotation_degrees = Vector3(0.0, 18.0, 0.0)
		lab_decor.add_child(lab_crate)
	var lab_box := LootModelFactory.instantiate_normalized_gltf(
		"res://assets/models/polyhaven/cardboard_box_01/cardboard_box_01_1k.gltf", 0.60, true, false
	)
	if lab_box != null:
		lab_box.position = Vector3(12.6, 0.0, -22.2)
		lab_box.rotation_degrees = Vector3(0.0, -12.0, 0.0)
		lab_decor.add_child(lab_box)
	var lab_sign := LootModelFactory.instantiate_normalized_gltf(
		"res://assets/models/polyhaven/WetFloorSign_01/WetFloorSign_01_1k.gltf", 0.68, true, false
	)
	if lab_sign != null:
		lab_sign.position = Vector3(-5.2, 0.0, -22.2)
		lab_sign.rotation_degrees = Vector3(0.0, 26.0, 0.0)
		lab_decor.add_child(lab_sign)

	# Area 7: Terowongan Servis overhead conduit pipes & flush wall utility boxes
	var tun_grp := Node3D.new()
	tun_grp.name = "TunnelConduits"
	model_root.add_child(tun_grp)
	_add_decor_cyl(tun_grp, "TunnelPipe_W", 0.06, 18.5, Vector3(-25.4, 2.62, -19.5), mat_pipe, Vector3(90, 0, 0), 8)
	_add_decor_cyl(tun_grp, "TunnelPipe_E", 0.06, 18.5, Vector3(25.4, 2.62, -19.5), mat_pipe, Vector3(90, 0, 0), 8)
	_add_decor_cyl(tun_grp, "TunnelPipe_Cross", 0.06, 25.0, Vector3(-10.5, 2.62, -20.4), mat_pipe, Vector3(0, 0, 90), 8)
	var tun_ubox_w := LootModelFactory.instantiate_normalized_gltf(
		"res://assets/models/polyhaven/utility_box_01/utility_box_01_1k.gltf", 0.85, true, false
	)
	if tun_ubox_w != null:
		tun_ubox_w.position = Vector3(-25.55, 0.0, -15.5)
		tun_ubox_w.rotation_degrees = Vector3(0.0, 90.0, 0.0)
		tun_grp.add_child(tun_ubox_w)
	var tun_ubox_e := LootModelFactory.instantiate_normalized_gltf(
		"res://assets/models/polyhaven/utility_box_01/utility_box_01_1k.gltf", 0.85, true, false
	)
	if tun_ubox_e != null:
		tun_ubox_e.position = Vector3(25.55, 0.0, -23.5)
		tun_ubox_e.rotation_degrees = Vector3(0.0, -90.0, 0.0)
		tun_grp.add_child(tun_ubox_e)

	# Compact support brackets under rack-mounted LoreNotes so clipboards don't float
	var bracket_grp := Node3D.new()
	bracket_grp.name = "LoreNoteBrackets"
	model_root.add_child(bracket_grp)
	_add_decor_box(bracket_grp, "StorageNoteTray", Vector3(0.42, 0.04, 0.46), Vector3(-3.2, 0.92, -5.55), mat_steel)
	_add_decor_box(bracket_grp, "ServerNoteTray", Vector3(0.42, 0.04, 0.46), Vector3(-9.2, 1.01, -5.85), mat_steel)

	# Mega-Facility v1.2 Fase 2 props: Generator, CCTV Annex, Lab B-04 Deep, Director Room
	var mega_grp := Node3D.new()
	mega_grp.name = "MegaFacilityProps"
	model_root.add_child(mega_grp)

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
				gm, "TurbineDrum", 1.15, 3.6, Vector3(0.0, 0.15, 0.0), mat_steel, Vector3(90.0, 0.0, 0.0), 14
			)
			_add_decor_box(gm, "BasePlinth", Vector3(2.8, 0.45, 4.2), Vector3(0.0, -0.95, 0.0), mat_pipe)
			_add_decor_box(gm, "HazardBand", Vector3(2.86, 0.14, 4.24), Vector3(0.0, -0.72, 0.0), mat_hazard)
			_add_decor_cyl(gm, "ExhaustPipe", 0.22, 3.2, Vector3(0.6, 2.1, -1.2), mat_pipe, Vector3.ZERO, 10)
	_add_decor_cyl(
		mega_grp, "GenSteamPipe1", 0.18, 17.5, Vector3(-28.0, 4.95, 5.0), mat_pipe, Vector3(90.0, 0.0, 0.0), 10
	)
	_add_decor_cyl(
		mega_grp, "GenSteamPipe2", 0.14, 17.5, Vector3(-31.5, 4.85, 5.0), mat_steel, Vector3(90.0, 0.0, 0.0), 10
	)
	var gen_barrel := LootModelFactory.instantiate_normalized_gltf(
		"res://assets/models/polyhaven/Barrel_01/Barrel_01_1k.gltf", 0.92, true, false
	)
	if gen_barrel != null:
		gen_barrel.position = Vector3(-34.6, 0.0, 12.2)
		mega_grp.add_child(gen_barrel)
	var gen_crate := LootModelFactory.instantiate_normalized_gltf(
		"res://assets/models/polyhaven/wooden_crate_01/wooden_crate_01_1k.gltf", 0.88, true, false
	)
	if gen_crate != null:
		gen_crate.position = Vector3(-34.2, 0.0, -2.0)
		gen_crate.rotation_degrees = Vector3(0.0, 18.0, 0.0)
		mega_grp.add_child(gen_crate)

	# CCTV Annex monitor wall
	var cctv_props := get_node_or_null("PropPlaceholders/CCTVProps")
	if cctv_props != null:
		for cp in cctv_props.get_children():
			var cm := Node3D.new()
			cm.name = "DecorRoot"
			cp.add_child(cm)
			var ph_c := cp.get_node_or_null("Mesh") as Node3D
			var desk_c := LootModelFactory.instantiate_normalized_gltf(
				"res://assets/models/polyhaven/metal_office_desk/metal_office_desk_1k.gltf", 1.85, true, false
			)
			if desk_c != null:
				if ph_c:
					ph_c.visible = false
				desk_c.position = Vector3(0.0, -0.45, 0.0)
				cm.add_child(desk_c)
			_add_decor_box(cm, "CctvMonitor1", Vector3(0.55, 0.42, 0.34), Vector3(-0.42, 0.56, -0.18), mat_crt)
			_add_decor_box(
				cm,
				"CctvScreen1",
				Vector3(0.46, 0.32, 0.04),
				Vector3(-0.42, 0.56, 0.01),
				mat_screen,
				Vector3.ZERO,
				false
			)
			_add_decor_box(cm, "CctvMonitor2", Vector3(0.55, 0.42, 0.34), Vector3(0.32, 0.56, -0.18), mat_crt)
			_add_decor_box(
				cm, "CctvScreen2", Vector3(0.46, 0.32, 0.04), Vector3(0.32, 0.56, 0.01), mat_screen, Vector3.ZERO, false
			)

	# Director Observation Room (Floor 2)
	var dir_props := get_node_or_null("PropPlaceholders/DirectorProps")
	if dir_props != null:
		for dp in dir_props.get_children():
			var dm := Node3D.new()
			dm.name = "DecorRoot"
			dp.add_child(dm)
			var ph_d := dp.get_node_or_null("Mesh") as Node3D
			var desk_d := LootModelFactory.instantiate_normalized_gltf(
				"res://assets/models/polyhaven/metal_office_desk/metal_office_desk_1k.gltf", 1.95, true, false
			)
			if desk_d != null:
				if ph_d:
					ph_d.visible = false
				desk_d.position = Vector3(0.0, -0.45, 0.0)
				dm.add_child(desk_d)
			var d_laptop := LootModelFactory.instantiate_normalized_gltf(
				"res://assets/models/polyhaven/classic_laptop/classic_laptop_1k.gltf", 0.44, true, false
			)
			if d_laptop != null:
				d_laptop.position = Vector3(-0.45, 0.34, -0.05)
				dm.add_child(d_laptop)
			var d_chair := LootModelFactory.instantiate_normalized_gltf(
				"res://assets/models/polyhaven/SchoolChair_01/SchoolChair_01_1k.gltf", 0.88, true, false
			)
			if d_chair != null:
				d_chair.position = Vector3(0.0, -0.45, 0.78)
				d_chair.rotation_degrees = Vector3(0.0, 180.0, 0.0)
				dm.add_child(d_chair)

	# Lab B-04 Deep Bio-Wing accents
	var deep_barrel := LootModelFactory.instantiate_normalized_gltf(
		"res://assets/models/polyhaven/Barrel_01/Barrel_01_1k.gltf", 0.94, true, false
	)
	if deep_barrel != null:
		deep_barrel.position = Vector3(-11.5, 0.0, -50.5)
		mega_grp.add_child(deep_barrel)
	var deep_crate := LootModelFactory.instantiate_normalized_gltf(
		"res://assets/models/polyhaven/wooden_crate_01/wooden_crate_01_1k.gltf", 0.90, true, false
	)
	if deep_crate != null:
		deep_crate.position = Vector3(11.2, 0.0, -50.0)
		deep_crate.rotation_degrees = Vector3(0.0, -20.0, 0.0)
		mega_grp.add_child(deep_crate)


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
		# Atrium Utama (floor + walls + pillars)
		["Decal_Atrium_Oil1", tex_oil, Vector3(-2.4, 0.02, 7.6), Vector3(0, 0, 0), Vector3(2.4, 0.4, 2.0), 0.9],
		["Decal_Atrium_Crack1", tex_crack, Vector3(2.2, 0.02, 6.2), Vector3(0, 28, 0), Vector3(2.2, 0.4, 2.2), 0.85],
		["Decal_Atrium_RustW", tex_rust, Vector3(-5.78, 1.8, 5.4), Vector3(0, 0, -90), Vector3(2.8, 0.5, 2.2), 0.78],
		["Decal_Atrium_RustE", tex_rust, Vector3(5.78, 2.1, 3.2), Vector3(0, 0, 90), Vector3(2.6, 0.5, 2.4), 0.75],
		["Decal_Atrium_Stencil", tex_stencil, Vector3(0.0, 0.02, 10.6), Vector3(0, 0, 0), Vector3(2.8, 0.4, 1.1), 0.85],
		["Decal_Island_Crack", tex_crack, Vector3(0.0, 1.6, 5.82), Vector3(90, 0, 0), Vector3(2.4, 0.5, 2.2), 0.72],
		# Storage & Office
		["Decal_Storage_Oil", tex_oil, Vector3(0.4, 0.02, -9.2), Vector3(0, 15, 0), Vector3(2.2, 0.4, 1.8), 0.82],
		["Decal_Storage_Rust", tex_rust, Vector3(-5.78, 1.5, -13.0), Vector3(0, 0, -90), Vector3(2.2, 0.5, 2.0), 0.76],
		["Decal_Office_Crack", tex_crack, Vector3(11.8, 0.02, -10.5), Vector3(0, -18, 0), Vector3(2.0, 0.4, 2.0), 0.75],
		# Server Room (scorch behind PowerBreaker!)
		[
			"Decal_Breaker_Scorch",
			tex_scorch,
			Vector3(-17.78, 1.45, -14.2),
			Vector3(0, 0, -90),
			Vector3(1.8, 0.5, 1.8),
			0.92
		],
		["Decal_Server_Oil", tex_oil, Vector3(-12.0, 0.02, -11.5), Vector3(0, 0, 0), Vector3(2.2, 0.4, 2.2), 0.84],
		# Lab B-04 & Deep Wing
		["Decal_Lab_Rust1", tex_rust, Vector3(-8.5, 0.02, -28.0), Vector3(0, 42, 0), Vector3(2.8, 0.4, 2.6), 0.82],
		["Decal_Lab_Deep_Oil", tex_oil, Vector3(0.0, 0.02, -44.0), Vector3(0, 10, 0), Vector3(4.2, 0.4, 3.6), 0.90],
		[
			"Decal_Lab_Deep_Stencil",
			tex_stencil,
			Vector3(0.0, 0.02, -36.5),
			Vector3(0, 0, 0),
			Vector3(3.0, 0.4, 1.2),
			0.85
		],
		# Generator Room & Director Room
		["Decal_Gen_Oil1", tex_oil, Vector3(-25.5, 0.02, 5.2), Vector3(0, 22, 0), Vector3(3.8, 0.4, 3.2), 0.92],
		["Decal_Gen_Oil2", tex_oil, Vector3(-31.0, 0.02, 9.0), Vector3(0, -15, 0), Vector3(3.2, 0.4, 2.8), 0.88],
		["Decal_Gen_Rust", tex_rust, Vector3(-35.78, 2.2, 5.0), Vector3(0, 0, -90), Vector3(3.6, 0.6, 3.2), 0.80],
		["Decal_Director_Crack", tex_crack, Vector3(2.4, 3.82, -37.2), Vector3(0, 12, 0), Vector3(2.0, 0.4, 2.0), 0.72],
	]
	for d in defs:
		var dec := Decal.new()
		dec.name = d[0]
		dec.texture_albedo = d[1]
		dec.position = d[2]
		dec.rotation_degrees = d[3]
		dec.size = d[4]
		dec.albedo_mix = float(d[5])
		dec.modulate = Color(1.0, 1.0, 1.0, 1.0)
		decal_root.add_child(dec)


func _tex_decal_blob(col: Color, seed_val: int, roughness_factor: float) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	var center := Vector2(64.0, 64.0)
	for y in range(128):
		for x in range(128):
			var p := Vector2(float(x), float(y))
			var dist := p.distance_to(center) / 60.0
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


var _elev_door_tween: Tween = null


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
	if main_light == null:
		main_light = get_node_or_null("Lighting/ElevatorLight") as OmniLight3D
	if red_light != null:
		red_light.visible = active
		if active:
			var pulse := 0.45 + 0.55 * absf(sin(time_val * 5.2))
			red_light.light_energy = 1.2 + pulse * 3.4
	if main_light != null:
		main_light.light_energy = 1.1 if active else 3.0


func set_breaker_power_active(active: bool) -> void:
	if _cable_emissive_mat == null:
		return
	if active:
		_cable_emissive_mat.albedo_color = Color(0.24, 0.88, 0.68, 1.0)
		_cable_emissive_mat.emission = Color(0.22, 0.86, 0.66, 1.0)
		_cable_emissive_mat.emission_energy_multiplier = 0.65
	else:
		_cable_emissive_mat.albedo_color = Color(0.95, 0.62, 0.14, 1.0)
		_cable_emissive_mat.emission = Color(0.95, 0.58, 0.12, 1.0)
		_cable_emissive_mat.emission_energy_multiplier = 0.55


func _build_power_cables() -> void:
	if get_node_or_null("PowerCableGuide") != null:
		return
	var root_node := Node3D.new()
	root_node.name = "PowerCableGuide"
	add_child(root_node)

	var mat_conduit := StandardMaterial3D.new()
	mat_conduit.albedo_color = Color(0.10, 0.11, 0.13, 1.0)
	mat_conduit.roughness = 0.72
	mat_conduit.metallic = 0.25

	_cable_emissive_mat = StandardMaterial3D.new()
	_cable_emissive_mat.albedo_color = Color(0.95, 0.62, 0.14, 1.0)
	_cable_emissive_mat.emission_enabled = true
	_cable_emissive_mat.emission = Color(0.95, 0.58, 0.12, 1.0)
	_cable_emissive_mat.emission_energy_multiplier = 0.55
	_cable_emissive_mat.roughness = 0.40

	var pts: Array[Vector3] = [
		Vector3(-2.2, 0.04, 11.6),
		Vector3(-2.2, 0.04, 6.2),
		Vector3(-5.6, 0.04, 6.2),
		Vector3(-5.6, 0.04, -0.4),
		Vector3(-12.6, 0.04, -0.4),
		Vector3(-12.6, 0.04, -4.4),
		Vector3(-17.55, 0.04, -4.4),
		Vector3(-17.55, 0.04, -14.2),
		Vector3(-17.65, 1.45, -14.2),
	]

	for i in range(pts.size() - 1):
		var a := pts[i]
		var b := pts[i + 1]
		var seg_vec := b - a
		var length := seg_vec.length()
		if length < 0.02:
			continue
		var mid := (a + b) * 0.5
		var up_ref := Vector3.UP if absf(seg_vec.normalized().dot(Vector3.UP)) < 0.92 else Vector3.FORWARD
		var xform := Transform3D(Basis.looking_at(seg_vec.normalized(), up_ref), mid)

		var cable := MeshInstance3D.new()
		cable.name = "CableSeg_%d" % i
		var bm := BoxMesh.new()
		bm.size = Vector3(0.06, 0.04, length + 0.04)
		bm.material = mat_conduit
		cable.mesh = bm
		cable.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cable.transform = xform
		root_node.add_child(cable)

		var strip := MeshInstance3D.new()
		strip.name = "CableGlow_%d" % i
		var sm := BoxMesh.new()
		sm.size = Vector3(0.022, 0.015, length)
		sm.material = _cable_emissive_mat
		strip.mesh = sm
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		strip.transform = Transform3D(xform.basis, mid + Vector3(0.0, 0.022, 0.0))
		root_node.add_child(strip)

	# Small node collars at route turns for industrial silhouette
	var collar_mesh := CylinderMesh.new()
	collar_mesh.top_radius = 0.06
	collar_mesh.bottom_radius = 0.06
	collar_mesh.height = 0.055
	collar_mesh.radial_segments = 10
	collar_mesh.material = _cable_emissive_mat
	for i in range(pts.size() - 1):
		var marker := MeshInstance3D.new()
		marker.name = "CableNode_%d" % i
		marker.mesh = collar_mesh
		marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		marker.position = pts[i] + Vector3(0.0, 0.012, 0.0)
		root_node.add_child(marker)


func _build_ssr_puddles() -> void:
	if get_node_or_null("SsrPuddles") != null:
		return
	var root_node := Node3D.new()
	root_node.name = "SsrPuddles"
	add_child(root_node)

	var puddle_defs: Array = [
		["Puddle_CorridorLift", Vector3(1.2, 0.014, 8.6), Vector2(2.8, 2.2), 18.0, 401],
		["Puddle_AtriumWest", Vector3(-3.8, 0.014, 2.6), Vector2(2.6, 2.0), -25.0, 402],
		["Puddle_AtriumNorth", Vector3(0.6, 0.014, -1.6), Vector2(3.0, 2.4), 12.0, 403],
		["Puddle_CorridorWest", Vector3(-9.2, 0.014, -2.1), Vector2(2.4, 1.8), 32.0, 404],
		["Puddle_LabFront", Vector3(-0.4, 0.014, -18.4), Vector2(3.2, 2.3), -14.0, 405],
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
		var sz: Vector2 = def_row[2]
		pm.size = sz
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
		["Dust_Atrium", Vector3(0.0, 2.2, 6.8), Vector3(4.8, 1.8, 4.8)],
		["Dust_Corridor", Vector3(0.0, 1.8, -1.5), Vector3(6.5, 1.4, 2.6)]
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
