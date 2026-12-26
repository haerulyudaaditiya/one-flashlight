class_name FacilityVisuals
extends Node3D

var _flicker_time: float = 0.0
var _light_front: OmniLight3D = null
var _light_emg1: OmniLight3D = null
var _light_emg2: OmniLight3D = null
var _base_front_energy: float = 0.55
var _base_emg1_energy: float = 0.5
var _base_emg2_energy: float = 0.45


func _ready() -> void:
	_apply_procedural_materials()
	_cache_emergency_lights()


func _cache_emergency_lights() -> void:
	_light_front = get_node_or_null("Lighting/HallwayFrontLight") as OmniLight3D
	_light_emg1 = get_node_or_null("Lighting/HallwayEmergencyLight1") as OmniLight3D
	_light_emg2 = get_node_or_null("Lighting/HallwayEmergencyLight2") as OmniLight3D
	if _light_front:
		_base_front_energy = _light_front.light_energy
	if _light_emg1:
		_base_emg1_energy = _light_emg1.light_energy
	if _light_emg2:
		_base_emg2_energy = _light_emg2.light_energy


func _process(delta: float) -> void:
	_flicker_time += delta
	# Slow dual-sine emergency flicker (<= 1.8 Hz, WCAG-safe).
	if _light_front:
		var f := 0.86 + 0.14 * sin(_flicker_time * 3.1)
		_light_front.light_energy = _base_front_energy * f
	if _light_emg1:
		var e1 := 0.82 + 0.18 * sin(_flicker_time * 4.7 + 1.2)
		_light_emg1.light_energy = _base_emg1_energy * e1
	if _light_emg2:
		var e2 := 0.85 + 0.15 * sin(_flicker_time * 3.8 + 2.7)
		_light_emg2.light_energy = _base_emg2_energy * e2


func _apply_procedural_materials() -> void:
	var geo := get_node_or_null("Geometry")
	if geo == null:
		return

	var mat_elevator := _make_material(_tex_panel(Color(0.46, 0.42, 0.34), Color(0.32, 0.29, 0.23), 11, 32), 0.8, 0.08)
	var mat_hallway := _make_material(_tex_concrete(Color(0.28, 0.31, 0.35), 22, 0.06), 0.88, 0.05)
	var mat_storage := _make_material(_tex_concrete(Color(0.36, 0.28, 0.22), 33, 0.07), 0.9, 0.02)
	var mat_server := _make_material(_tex_panel(Color(0.18, 0.23, 0.31), Color(0.11, 0.15, 0.21), 44, 16), 0.72, 0.25)
	var mat_office := _make_material(_tex_checker(Color(0.27, 0.34, 0.31), Color(0.21, 0.27, 0.25), 55), 0.84, 0.02)
	var mat_ceiling := _make_material(_tex_ribbed(Color(0.24, 0.25, 0.28), Color(0.16, 0.17, 0.2), 66), 0.92, 0.04)

	var rooms := [
		["Elevator", mat_elevator],
		["Hallway", mat_hallway],
		["Storage", mat_storage],
		["Server", mat_server],
		["Office", mat_office],
	]

	for group_name in ["Floors", "OuterWalls", "InteriorWalls"]:
		var grp := geo.get_node_or_null(group_name)
		if grp == null:
			continue
		for child in grp.get_children():
			if not (child is CSGPrimitive3D):
				continue
			var n := child.name
			var assigned := mat_hallway
			if n == "CentralIsland":
				assigned = mat_hallway
			else:
				for pair in rooms:
					if n.contains(pair[0]):
						assigned = pair[1]
						break
			(child as CSGPrimitive3D).material = assigned

	var ceilings := geo.get_node_or_null("Ceilings")
	if ceilings:
		for child in ceilings.get_children():
			if child is CSGPrimitive3D:
				(child as CSGPrimitive3D).material = mat_ceiling

	var trim := get_node_or_null("ElevatorHazardTrim") as MeshInstance3D
	if trim:
		var mat_hazard := _make_material(_tex_hazard(), 0.78, 0.05)
		mat_hazard.uv1_triplanar = false
		mat_hazard.uv1_scale = Vector3(4.0, 1.0, 1.0)
		trim.material_override = mat_hazard

	_apply_prop_materials()


func _apply_prop_materials() -> void:
	var props := get_node_or_null("PropPlaceholders")
	if props == null:
		return

	var mat_rack := _make_material(_tex_panel(Color(0.32, 0.28, 0.24), Color(0.18, 0.16, 0.14), 77, 16), 0.82, 0.22)
	var mat_srv := _make_material(_tex_server_rack(), 0.68, 0.35)
	mat_srv.emission_enabled = true
	mat_srv.emission = Color(0.18, 0.55, 0.72, 1.0)
	mat_srv.emission_energy_multiplier = 0.2
	var mat_desk := _make_material(_tex_concrete(Color(0.36, 0.33, 0.27), 88, 0.05), 0.8, 0.02)

	for pair in [["StorageProps", mat_rack], ["ServerProps", mat_srv], ["OfficeProps", mat_desk]]:
		var grp := props.get_node_or_null(pair[0])
		if grp == null:
			continue
		for body in grp.get_children():
			var mesh := body.get_node_or_null("Mesh") as MeshInstance3D
			if mesh:
				mesh.material_override = pair[1]


func _make_material(tex: Texture2D, roughness_val: float, metallic_val: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	mat.roughness = roughness_val
	mat.metallic = metallic_val
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.45, 0.45, 0.45)
	return mat


func _tex_concrete(base_col: Color, seed_val: int, noise_amp: float) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var img := Image.create(128, 128, false, Image.FORMAT_RGB8)
	for y in range(128):
		for x in range(128):
			var n := rng.randf_range(-noise_amp, noise_amp)
			var seam := -0.045 if (x % 64 == 0 or y % 64 == 0) else 0.0
			var c := Color(
				clampf(base_col.r + n + seam, 0.0, 1.0),
				clampf(base_col.g + n + seam, 0.0, 1.0),
				clampf(base_col.b + n + seam, 0.0, 1.0)
			)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _tex_panel(base_col: Color, seam_col: Color, seed_val: int, step: int) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var img := Image.create(128, 128, false, Image.FORMAT_RGB8)
	for y in range(128):
		for x in range(128):
			var is_seam := (x % step == 0 or y % step == 0)
			var base := seam_col if is_seam else base_col
			var n := rng.randf_range(-0.03, 0.03)
			img.set_pixel(x, y, Color(clampf(base.r + n, 0.0, 1.0), clampf(base.g + n, 0.0, 1.0), clampf(base.b + n, 0.0, 1.0)))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _tex_checker(col_a: Color, col_b: Color, seed_val: int) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var img := Image.create(128, 128, false, Image.FORMAT_RGB8)
	for y in range(128):
		for x in range(128):
			var alt := (((x >> 5) + (y >> 5)) & 1) == 0
			var base := col_a if alt else col_b
			var n := rng.randf_range(-0.025, 0.025)
			img.set_pixel(x, y, Color(clampf(base.r + n, 0.0, 1.0), clampf(base.g + n, 0.0, 1.0), clampf(base.b + n, 0.0, 1.0)))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _tex_ribbed(col_a: Color, col_b: Color, seed_val: int) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var img := Image.create(128, 128, false, Image.FORMAT_RGB8)
	for y in range(128):
		for x in range(128):
			var rib := (y % 16) < 3 or (x % 32 == 0)
			var base := col_b if rib else col_a
			var n := rng.randf_range(-0.02, 0.02)
			img.set_pixel(x, y, Color(clampf(base.r + n, 0.0, 1.0), clampf(base.g + n, 0.0, 1.0), clampf(base.b + n, 0.0, 1.0)))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _tex_hazard() -> ImageTexture:
	var img := Image.create(128, 128, false, Image.FORMAT_RGB8)
	var yellow := Color(0.88, 0.68, 0.12)
	var black := Color(0.08, 0.08, 0.09)
	for y in range(128):
		for x in range(128):
			var stripe := ((x + y) % 32) < 16
			img.set_pixel(x, y, yellow if stripe else black)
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
