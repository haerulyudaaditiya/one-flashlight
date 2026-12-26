class_name LootModelFactory
extends RefCounted

static var _mats: Dictionary = {}


static func build_loot_model(
	loot_name: String,
	is_heavy: bool,
	scale_factor: float = 1.0,
	cast_shadows: bool = true
) -> Node3D:
	var root := Node3D.new()
	root.name = "ModelRoot"
	root.scale = Vector3.ONE * scale_factor

	match loot_name:
		"Sekring":
			_build_fuse(root, cast_shadows)
		"Hard Drive":
			_build_hard_drive(root, cast_shadows)
		"Gulungan Tembaga":
			_build_copper_spool(root, cast_shadows)
		"Radio Rusak":
			_build_walkie_talkie(root, cast_shadows)
		"Aki Mobil":
			_build_car_battery(root, cast_shadows)
		"Server Blade Emas":
			_build_gold_server_blade(root, cast_shadows)
		"Tabung Kimia":
			_build_chemical_canister(root, cast_shadows)
		"Brankas Mini":
			_build_mini_safe(root, cast_shadows)
		_:
			if is_heavy:
				_build_mini_safe(root, cast_shadows)
			else:
				_build_hard_drive(root, cast_shadows)

	return root


static func _mat(
	key: String,
	albedo: Color,
	metallic: float = 0.0,
	roughness: float = 0.6,
	emission_col: Color = Color.BLACK,
	emission_energy: float = 0.0
) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.metallic = metallic
	m.roughness = roughness
	if emission_energy > 0.001:
		m.emission_enabled = true
		m.emission = emission_col
		m.emission_energy_multiplier = emission_energy
	_mats[key] = m
	return m


static func _add_box(
	parent: Node3D,
	node_name: String,
	size: Vector3,
	pos: Vector3,
	mat: Material,
	cast_shadows: bool,
	rot_deg: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _add_cyl(
	parent: Node3D,
	node_name: String,
	top_r: float,
	bot_r: float,
	height: float,
	pos: Vector3,
	mat: Material,
	cast_shadows: bool,
	rot_deg: Vector3 = Vector3.ZERO,
	segments: int = 12
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_r
	mesh.bottom_radius = bot_r
	mesh.height = height
	mesh.radial_segments = segments
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


# --- LIGHT LOOT (+100) ---

static func _build_fuse(root: Node3D, cast_shadows: bool) -> void:
	var mat_glass := _mat("fuse_glass", Color(0.32, 0.88, 0.96), 0.1, 0.25, Color(0.22, 0.78, 0.92), 0.45)
	var mat_brass := _mat("brass", Color(0.84, 0.68, 0.28), 0.72, 0.34)
	var mat_fil := _mat("fuse_fil", Color(1.0, 0.9, 0.5), 0.2, 0.2, Color(1.0, 0.82, 0.32), 1.0)
	_add_cyl(root, "GlassTube", 0.055, 0.055, 0.22, Vector3.ZERO, mat_glass, cast_shadows, Vector3(0, 0, 90))
	_add_cyl(root, "CapL", 0.062, 0.062, 0.06, Vector3(-0.125, 0, 0), mat_brass, cast_shadows, Vector3(0, 0, 90))
	_add_cyl(root, "CapR", 0.062, 0.062, 0.06, Vector3(0.125, 0, 0), mat_brass, cast_shadows, Vector3(0, 0, 90))
	_add_cyl(root, "Filament", 0.012, 0.012, 0.2, Vector3.ZERO, mat_fil, false, Vector3(0, 0, 90), 8)


static func _build_hard_drive(root: Node3D, cast_shadows: bool) -> void:
	var mat_case := _mat("hdd_case", Color(0.20, 0.24, 0.29), 0.55, 0.45)
	var mat_plate := _mat("steel_light", Color(0.68, 0.73, 0.78), 0.78, 0.32)
	var mat_pcb := _mat("pcb_green", Color(0.12, 0.44, 0.24), 0.15, 0.55)
	var mat_led := _mat("led_cyan", Color(0.28, 0.92, 1.0), 0.0, 0.2, Color(0.22, 0.85, 1.0), 1.2)
	_add_box(root, "Enclosure", Vector3(0.28, 0.065, 0.34), Vector3.ZERO, mat_case, cast_shadows)
	_add_cyl(root, "Platter", 0.095, 0.095, 0.016, Vector3(0, 0.036, -0.02), mat_plate, false, Vector3.ZERO, 12)
	_add_box(root, "PCBStrip", Vector3(0.24, 0.014, 0.30), Vector3(0, -0.036, 0), mat_pcb, false)
	_add_box(root, "StatusLED", Vector3(0.05, 0.016, 0.016), Vector3(0.08, 0.015, 0.172), mat_led, false)


static func _build_copper_spool(root: Node3D, cast_shadows: bool) -> void:
	var mat_iron := _mat("iron_dark", Color(0.20, 0.21, 0.24), 0.65, 0.55)
	var mat_copper := _mat("copper", Color(0.84, 0.46, 0.24), 0.82, 0.30, Color(0.75, 0.38, 0.18), 0.18)
	_add_cyl(root, "CoilCore", 0.105, 0.105, 0.17, Vector3.ZERO, mat_copper, cast_shadows, Vector3.ZERO, 14)
	_add_cyl(root, "FlangeTop", 0.145, 0.145, 0.028, Vector3(0, 0.092, 0), mat_iron, cast_shadows, Vector3.ZERO, 14)
	_add_cyl(root, "FlangeBot", 0.145, 0.145, 0.028, Vector3(0, -0.092, 0), mat_iron, cast_shadows, Vector3.ZERO, 14)
	_add_cyl(root, "SpindleBore", 0.036, 0.036, 0.225, Vector3.ZERO, mat_iron, false, Vector3.ZERO, 10)


static func _build_walkie_talkie(root: Node3D, cast_shadows: bool) -> void:
	var mat_body := _mat("radio_body", Color(0.25, 0.29, 0.27), 0.25, 0.68)
	var mat_grille := _mat("amber_glow", Color(0.95, 0.72, 0.22), 0.1, 0.45, Color(0.92, 0.62, 0.16), 0.35)
	var mat_metal := _mat("iron_dark", Color(0.20, 0.21, 0.24), 0.65, 0.55)
	var mat_red := _mat("knob_red", Color(0.88, 0.22, 0.18), 0.15, 0.45)
	_add_box(root, "Body", Vector3(0.14, 0.24, 0.085), Vector3(0, -0.02, 0), mat_body, cast_shadows)
	_add_box(root, "SpeakerGrille", Vector3(0.10, 0.08, 0.015), Vector3(0, 0.025, -0.045), mat_grille, false)
	_add_cyl(root, "Antenna", 0.008, 0.014, 0.20, Vector3(-0.045, 0.18, 0), mat_metal, false, Vector3(0, 0, -14), 8)
	_add_cyl(root, "PowerKnob", 0.020, 0.020, 0.038, Vector3(0.038, 0.115, 0), mat_red, false, Vector3.ZERO, 8)


# --- HEAVY LOOT (+500) ---

static func _build_car_battery(root: Node3D, cast_shadows: bool) -> void:
	var mat_case := _mat("bat_case", Color(0.14, 0.15, 0.18), 0.25, 0.62)
	var mat_lid := _mat("hazard_yellow", Color(0.92, 0.70, 0.14), 0.18, 0.45, Color(0.85, 0.62, 0.12), 0.22)
	var mat_pos := _mat("term_red", Color(0.92, 0.22, 0.18), 0.55, 0.35)
	var mat_neg := _mat("steel_light", Color(0.68, 0.73, 0.78), 0.78, 0.32)
	_add_box(root, "Case", Vector3(0.46, 0.32, 0.32), Vector3(0, -0.02, 0), mat_case, cast_shadows)
	_add_box(root, "HazardLid", Vector3(0.48, 0.06, 0.34), Vector3(0, 0.155, 0), mat_lid, cast_shadows)
	_add_cyl(root, "TermPlus", 0.028, 0.032, 0.075, Vector3(-0.15, 0.215, 0.06), mat_pos, false, Vector3.ZERO, 10)
	_add_cyl(root, "TermMinus", 0.028, 0.032, 0.075, Vector3(0.15, 0.215, 0.06), mat_neg, false, Vector3.ZERO, 10)
	_add_box(root, "CarryStrap", Vector3(0.32, 0.025, 0.045), Vector3(0, 0.215, -0.05), mat_case, false)


static func _build_gold_server_blade(root: Node3D, cast_shadows: bool) -> void:
	var mat_gold := _mat("gold_blade", Color(0.94, 0.74, 0.22), 0.82, 0.28, Color(0.86, 0.62, 0.14), 0.22)
	var mat_dark := _mat("iron_dark", Color(0.20, 0.21, 0.24), 0.65, 0.55)
	var mat_cyan := _mat("led_cyan", Color(0.28, 0.92, 1.0), 0.0, 0.2, Color(0.22, 0.85, 1.0), 1.2)
	var mat_amber := _mat("led_amber", Color(1.0, 0.65, 0.18), 0.0, 0.2, Color(1.0, 0.58, 0.12), 1.1)
	_add_box(root, "Chassis", Vector3(0.56, 0.18, 0.44), Vector3.ZERO, mat_gold, cast_shadows)
	_add_box(root, "VentGrille", Vector3(0.38, 0.10, 0.02), Vector3(0, 0, -0.225), mat_dark, false)
	_add_box(root, "HandleL", Vector3(0.035, 0.12, 0.075), Vector3(-0.24, 0, -0.245), mat_dark, false)
	_add_box(root, "HandleR", Vector3(0.035, 0.12, 0.075), Vector3(0.24, 0, -0.245), mat_dark, false)
	_add_box(root, "LedCyan", Vector3(0.035, 0.02, 0.02), Vector3(-0.14, 0.06, -0.226), mat_cyan, false)
	_add_box(root, "LedAmber", Vector3(0.035, 0.02, 0.02), Vector3(-0.08, 0.06, -0.226), mat_amber, false)


static func _build_chemical_canister(root: Node3D, cast_shadows: bool) -> void:
	var mat_steel := _mat("steel_mid", Color(0.46, 0.50, 0.55), 0.70, 0.42)
	var mat_band := _mat("hazard_orange", Color(0.95, 0.54, 0.14), 0.20, 0.48, Color(0.9, 0.48, 0.12), 0.25)
	var mat_gauge := _mat("chem_glow", Color(0.45, 0.96, 0.35), 0.1, 0.2, Color(0.4, 0.92, 0.28), 0.9)
	var mat_dark := _mat("iron_dark", Color(0.20, 0.21, 0.24), 0.65, 0.55)
	_add_cyl(root, "Tank", 0.16, 0.16, 0.48, Vector3(0, -0.02, 0), mat_steel, cast_shadows, Vector3.ZERO, 14)
	_add_cyl(root, "HazardBand", 0.166, 0.166, 0.13, Vector3(0, -0.02, 0), mat_band, false, Vector3.ZERO, 14)
	_add_cyl(root, "ValveCollar", 0.065, 0.08, 0.07, Vector3(0, 0.25, 0), mat_dark, cast_shadows, Vector3.ZERO, 10)
	_add_cyl(root, "ValveWheel", 0.09, 0.09, 0.02, Vector3(0, 0.295, 0), mat_band, false, Vector3.ZERO, 10)
	_add_box(root, "SightGauge", Vector3(0.036, 0.22, 0.03), Vector3(0, -0.02, -0.158), mat_gauge, false)


static func _build_mini_safe(root: Node3D, cast_shadows: bool) -> void:
	var mat_steel := _mat("safe_steel", Color(0.32, 0.35, 0.40), 0.72, 0.40)
	var mat_door := _mat("safe_door", Color(0.24, 0.27, 0.31), 0.68, 0.45)
	var mat_brass := _mat("brass", Color(0.84, 0.68, 0.28), 0.72, 0.34, Color(0.75, 0.58, 0.2), 0.16)
	_add_box(root, "Body", Vector3(0.42, 0.42, 0.38), Vector3.ZERO, mat_steel, cast_shadows)
	_add_box(root, "DoorPlate", Vector3(0.34, 0.34, 0.03), Vector3(0, 0, -0.195), mat_door, false)
	_add_cyl(root, "ComboDial", 0.068, 0.068, 0.035, Vector3(0.02, 0.02, -0.218), mat_brass, false, Vector3(90, 0, 0), 12)
	_add_cyl(root, "HingeTop", 0.022, 0.022, 0.07, Vector3(-0.18, 0.11, -0.195), mat_brass, false, Vector3.ZERO, 8)
	_add_cyl(root, "HingeBot", 0.022, 0.022, 0.07, Vector3(-0.18, -0.11, -0.195), mat_brass, false, Vector3.ZERO, 8)
	_add_box(root, "TopHandle", Vector3(0.20, 0.03, 0.035), Vector3(0, 0.23, 0), mat_brass, false)
