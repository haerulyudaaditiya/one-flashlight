class_name SwingingLight
extends Node3D

@export var sway_angle_deg: float = 5.5
@export var sway_speed: float = 1.15
@export var sway_phase: float = 0.0
@export var base_energy: float = 4.2
@export var light_color: Color = Color(1.0, 0.78, 0.48, 1.0)
@export var spot_range: float = 14.0
@export var spot_angle: float = 54.0

var _time: float = 0.0
var _pivot: Node3D = null
var _spot: SpotLight3D = null


func _ready() -> void:
	_build_fixture()


func _build_fixture() -> void:
	if get_node_or_null("Pivot") != null:
		_pivot = get_node("Pivot") as Node3D
		_spot = _pivot.get_node_or_null("SpotLight3D") as SpotLight3D
		return

	_pivot = Node3D.new()
	_pivot.name = "Pivot"
	add_child(_pivot)

	var mat_iron := StandardMaterial3D.new()
	mat_iron.albedo_color = Color(0.11, 0.12, 0.14, 1.0)
	mat_iron.metallic = 0.78
	mat_iron.roughness = 0.48

	var mat_bulb := StandardMaterial3D.new()
	mat_bulb.albedo_color = light_color
	mat_bulb.emission_enabled = true
	mat_bulb.emission = light_color
	mat_bulb.emission_energy_multiplier = 3.2

	var rod := MeshInstance3D.new()
	rod.name = "SuspensionRod"
	var rod_mesh := CylinderMesh.new()
	rod_mesh.top_radius = 0.02
	rod_mesh.bottom_radius = 0.02
	rod_mesh.height = 1.05
	rod_mesh.radial_segments = 8
	rod.mesh = rod_mesh
	rod.material_override = mat_iron
	rod.position = Vector3(0.0, -0.525, 0.0)
	rod.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pivot.add_child(rod)

	var shade := MeshInstance3D.new()
	shade.name = "LampShade"
	var shade_mesh := CylinderMesh.new()
	shade_mesh.top_radius = 0.12
	shade_mesh.bottom_radius = 0.34
	shade_mesh.height = 0.22
	shade_mesh.radial_segments = 12
	shade.mesh = shade_mesh
	shade.material_override = mat_iron
	shade.position = Vector3(0.0, -1.08, 0.0)
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pivot.add_child(shade)

	var bulb := MeshInstance3D.new()
	bulb.name = "Bulb"
	var bulb_mesh := SphereMesh.new()
	bulb_mesh.radius = 0.10
	bulb_mesh.height = 0.20
	bulb_mesh.radial_segments = 10
	bulb_mesh.rings = 6
	bulb.mesh = bulb_mesh
	bulb.material_override = mat_bulb
	bulb.position = Vector3(0.0, -1.20, 0.0)
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pivot.add_child(bulb)

	var cage := MeshInstance3D.new()
	cage.name = "CageRing"
	var cage_mesh := TorusMesh.new()
	cage_mesh.inner_radius = 0.15
	cage_mesh.outer_radius = 0.175
	cage_mesh.rings = 10
	cage_mesh.ring_segments = 6
	cage.mesh = cage_mesh
	cage.material_override = mat_iron
	cage.position = Vector3(0.0, -1.24, 0.0)
	cage.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pivot.add_child(cage)

	_spot = SpotLight3D.new()
	_spot.name = "SpotLight3D"
	_spot.position = Vector3(0.0, -1.28, 0.0)
	_spot.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	_spot.light_color = light_color
	_spot.light_energy = base_energy
	_spot.light_volumetric_fog_energy = 2.4
	_spot.spot_range = spot_range
	_spot.spot_angle = spot_angle
	_spot.spot_attenuation = 1.2
	_spot.shadow_enabled = true
	_spot.shadow_bias = 0.04
	_pivot.add_child(_spot)

	if SettingsManager != null:
		set_shadow_casting(SettingsManager.graphics_quality == SettingsManager.GraphicsQuality.HIGH)


func _process(delta: float) -> void:
	_time += delta
	if _pivot == null:
		return
	var rx := sin(_time * sway_speed + sway_phase) * sway_angle_deg
	var rz := cos(_time * sway_speed * 0.78 + sway_phase * 1.3) * sway_angle_deg * 0.65
	_pivot.rotation_degrees = Vector3(rx, 0.0, rz)


func set_shadow_casting(enabled: bool) -> void:
	if _spot != null:
		_spot.shadow_enabled = enabled
