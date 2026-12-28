class_name LootModelFactory
extends RefCounted

const LOOT_GLTF_MAP: Dictionary = {
	"Sekring": {"path": "res://assets/models/polyhaven/retro_multimeter/retro_multimeter_1k.gltf", "extent": 0.34},
	"Hard Drive": {"path": "res://assets/models/polyhaven/circuit_board/circuit_board_1k.gltf", "extent": 0.36},
	"Gulungan Tembaga": {"path": "res://assets/models/polyhaven/Drill_01/Drill_01_1k.gltf", "extent": 0.36},
	"Radio Rusak": {"path": "res://assets/models/polyhaven/Camera_01/Camera_01_1k.gltf", "extent": 0.32},
	"Aki Mobil":
	{"path": "res://assets/models/polyhaven/portable_generator/portable_generator_1k.gltf", "extent": 0.56},
	"Server Blade Emas": {"path": "res://assets/models/polyhaven/metal_toolbox/metal_toolbox_1k.gltf", "extent": 0.54},
	"Tabung Kimia": {"path": "res://assets/models/polyhaven/propane_tank/propane_tank_1k.gltf", "extent": 0.58},
	"Brankas Mini": {"path": "res://assets/models/polyhaven/ammo_box/ammo_box_1k.gltf", "extent": 0.50},
}

const PREWARM_GLTF_PATHS: Array[String] = [
	"res://assets/models/polyhaven/retro_multimeter/retro_multimeter_1k.gltf",
	"res://assets/models/polyhaven/circuit_board/circuit_board_1k.gltf",
	"res://assets/models/polyhaven/Drill_01/Drill_01_1k.gltf",
	"res://assets/models/polyhaven/Camera_01/Camera_01_1k.gltf",
	"res://assets/models/polyhaven/portable_generator/portable_generator_1k.gltf",
	"res://assets/models/polyhaven/metal_toolbox/metal_toolbox_1k.gltf",
	"res://assets/models/polyhaven/propane_tank/propane_tank_1k.gltf",
	"res://assets/models/polyhaven/ammo_box/ammo_box_1k.gltf",
	"res://assets/models/polyhaven/vintage_flashlight/vintage_flashlight_1k.gltf",
]

static var _mats: Dictionary = {}
static var _scene_cache: Dictionary = {}
static var _prewarm_index: int = 0


static func warm_next_cached_scene() -> bool:
	while _prewarm_index < PREWARM_GLTF_PATHS.size():
		var path := PREWARM_GLTF_PATHS[_prewarm_index]
		_prewarm_index += 1
		if not _scene_cache.has(path) and ResourceLoader.exists(path):
			var packed := load(path) as PackedScene
			if packed != null:
				_scene_cache[path] = packed
			return _prewarm_index < PREWARM_GLTF_PATHS.size()
	return false


static func warm_all_cache() -> void:
	while warm_next_cached_scene():
		pass


static func is_cache_warm() -> bool:
	return _prewarm_index >= PREWARM_GLTF_PATHS.size()


static func instantiate_normalized_gltf(
	gltf_path: String, target_max_extent: float, seat_on_floor: bool = true, cast_shadows: bool = false
) -> Node3D:
	if not ResourceLoader.exists(gltf_path):
		return null
	var packed: PackedScene = null
	if _scene_cache.has(gltf_path):
		packed = _scene_cache[gltf_path] as PackedScene
	else:
		packed = load(gltf_path) as PackedScene
		if packed != null:
			_scene_cache[gltf_path] = packed
	if packed == null:
		return null

	var wrapper := Node3D.new()
	wrapper.name = "PolyHavenModel"
	var inst := packed.instantiate() as Node3D
	if inst == null:
		return null
	wrapper.add_child(inst)

	var aabb := AABB()
	var has_aabb := false
	var stack: Array[Node] = [inst]
	while not stack.is_empty():
		var cur := stack.pop_back() as Node
		for ch in cur.get_children():
			stack.append(ch)
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			mi.cast_shadow = (
				GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				if cast_shadows
				else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			)
			if mi.mesh != null:
				var rel_xform := _compute_relative_transform(mi, inst)
				var local_aabb := _transform_aabb(rel_xform, mi.get_aabb())
				if not has_aabb:
					aabb = local_aabb
					has_aabb = true
				else:
					aabb = aabb.merge(local_aabb)

	if has_aabb:
		var max_dim := maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
		if max_dim > 0.0001:
			var s := target_max_extent / max_dim
			inst.scale = Vector3.ONE * s
			var center := aabb.position + aabb.size * 0.5
			var y_anchor := aabb.position.y if seat_on_floor else center.y
			inst.position = Vector3(-center.x * s, -y_anchor * s, -center.z * s)

	return wrapper


static func get_combined_aabb(root_node: Node3D) -> AABB:
	var aabb := AABB()
	var has_aabb := false
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var cur := stack.pop_back() as Node
		for ch in cur.get_children():
			stack.append(ch)
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null:
				var rel_xform := _compute_relative_transform(mi, root_node)
				var local_aabb := _transform_aabb(rel_xform, mi.get_aabb())
				if not has_aabb:
					aabb = local_aabb
					has_aabb = true
				else:
					aabb = aabb.merge(local_aabb)
	return aabb


static func _compute_relative_transform(node: Node3D, ancestor: Node3D) -> Transform3D:
	var xform := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != ancestor:
		if cur is Node3D:
			xform = (cur as Node3D).transform * xform
		cur = cur.get_parent()
	return xform


static func _transform_aabb(xform: Transform3D, aabb: AABB) -> AABB:
	var p := aabb.position
	var s := aabb.size
	var corners: Array[Vector3] = [
		p,
		p + Vector3(s.x, 0, 0),
		p + Vector3(0, s.y, 0),
		p + Vector3(0, 0, s.z),
		p + Vector3(s.x, s.y, 0),
		p + Vector3(s.x, 0, s.z),
		p + Vector3(0, s.y, s.z),
		p + s,
	]
	var out := AABB(xform * corners[0], Vector3.ZERO)
	for i in range(1, corners.size()):
		out = out.expand(xform * corners[i])
	return out


static func build_loot_model(
	loot_name: String, is_heavy: bool, scale_factor: float = 1.0, cast_shadows: bool = true
) -> Node3D:
	var root := Node3D.new()
	root.name = "ModelRoot"
	root.scale = Vector3.ONE * scale_factor

	var entry: Dictionary = LOOT_GLTF_MAP.get(loot_name, {})
	if entry.is_empty():
		entry = LOOT_GLTF_MAP["Brankas Mini"] if is_heavy else LOOT_GLTF_MAP["Hard Drive"]

	var model := instantiate_normalized_gltf(str(entry["path"]), float(entry["extent"]), false, cast_shadows)
	if model != null:
		root.add_child(model)
		# Subtle tier beacon & metallic clip so loot reads cleanly in dark corridors.
		var extent := float(entry["extent"])
		var mat_glow := _mat(
			"tier_heavy_glow" if is_heavy else "tier_light_glow",
			Color(1.0, 0.72, 0.22) if is_heavy else Color(0.28, 0.90, 1.0),
			0.1,
			0.25,
			Color(1.0, 0.66, 0.16) if is_heavy else Color(0.22, 0.82, 1.0),
			1.15 if is_heavy else 0.95
		)
		var mat_clip := _mat("tier_clip_metal", Color(0.22, 0.24, 0.28), 0.75, 0.42)
		_add_box(
			root,
			"TierClipMesh",
			Vector3(extent * 0.24, 0.016, 0.024),
			Vector3(0.0, extent * 0.34, 0.0),
			mat_clip,
			false
		)
		_add_box(
			root,
			"TierBeaconMesh",
			Vector3(extent * 0.18, 0.018, 0.018),
			Vector3(0.0, extent * 0.36, 0.014),
			mat_glow,
			false
		)
		return root

	# Fallback primitives if a glTF fails to load.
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
	mi.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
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
	mi.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	parent.add_child(mi)
	return mi


static func _build_hard_drive(root: Node3D, cast_shadows: bool) -> void:
	var mat_case := _mat("hdd_case", Color(0.20, 0.24, 0.29), 0.55, 0.45)
	var mat_plate := _mat("steel_light", Color(0.68, 0.73, 0.78), 0.78, 0.32)
	var mat_led := _mat("led_cyan", Color(0.28, 0.92, 1.0), 0.0, 0.2, Color(0.22, 0.85, 1.0), 1.2)
	_add_box(root, "Enclosure", Vector3(0.28, 0.065, 0.34), Vector3.ZERO, mat_case, cast_shadows)
	_add_cyl(root, "Platter", 0.095, 0.095, 0.016, Vector3(0, 0.036, -0.02), mat_plate, false, Vector3.ZERO, 12)
	_add_box(root, "StatusLED", Vector3(0.05, 0.016, 0.016), Vector3(0.08, 0.015, 0.172), mat_led, false)


static func _build_mini_safe(root: Node3D, cast_shadows: bool) -> void:
	var mat_steel := _mat("safe_steel", Color(0.32, 0.35, 0.40), 0.72, 0.40)
	var mat_brass := _mat("brass", Color(0.84, 0.68, 0.28), 0.72, 0.34, Color(0.75, 0.58, 0.2), 0.16)
	_add_box(root, "Body", Vector3(0.42, 0.42, 0.38), Vector3.ZERO, mat_steel, cast_shadows)
	_add_cyl(
		root, "ComboDial", 0.068, 0.068, 0.035, Vector3(0.02, 0.02, -0.218), mat_brass, false, Vector3(90, 0, 0), 12
	)
	_add_box(root, "TopHandle", Vector3(0.20, 0.03, 0.035), Vector3(0, 0.23, 0), mat_brass, false)
