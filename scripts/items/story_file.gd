class_name StoryFile
extends StaticBody3D

@export var file_id: String = ""
@export var display_title: String = "Berkas B-04"
@export var accent_color: Color = Color(0.22, 0.92, 1.0, 1.0)
@export var stand_height: float = 0.95

var is_active: bool = false
var is_collected: bool = false

var _glow_mat: StandardMaterial3D = null
var _pulse_time: float = 0.0

@onready var stand_mesh: MeshInstance3D = $StandMesh
@onready var glow_strip: MeshInstance3D = $GlowStrip
@onready var beacon_light: OmniLight3D = $BeaconLight
@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var world_label: Label3D = $WorldLabel


func _ready() -> void:
	collision_layer = 4
	collision_mask = 0
	if stand_mesh != null:
		var box := BoxMesh.new()
		var h := maxf(0.25, stand_height - 0.06)
		box.size = Vector3(0.24, h, 0.24)
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color(0.11, 0.13, 0.16, 1.0)
		sm.metallic = 0.45
		sm.roughness = 0.62
		box.material = sm
		stand_mesh.mesh = box
		stand_mesh.position = Vector3(0.0, -0.06 - h * 0.5, 0.0)

	_glow_mat = StandardMaterial3D.new()
	_glow_mat.albedo_color = accent_color
	_glow_mat.roughness = 0.20
	_glow_mat.emission_enabled = true
	_glow_mat.emission = accent_color
	_glow_mat.emission_energy_multiplier = 2.0
	if glow_strip != null:
		glow_strip.material_override = _glow_mat
	if beacon_light != null:
		beacon_light.light_color = accent_color
		beacon_light.shadow_enabled = false
		beacon_light.omni_range = 2.6
		beacon_light.light_energy = 0.85
	if world_label != null:
		world_label.text = "DATA // " + display_title
		world_label.modulate = accent_color
	set_story_state(is_active, is_collected)


func _process(delta: float) -> void:
	if not visible or DisplayServer.get_name() == "headless":
		return
	_pulse_time += delta
	var pulse := 0.72 + 0.28 * sin(_pulse_time * 3.6)
	if _glow_mat != null:
		_glow_mat.emission_energy_multiplier = 1.65 + pulse * 0.75
	if beacon_light != null:
		beacon_light.light_energy = 0.65 + pulse * 0.40


func set_story_state(active: bool, collected: bool) -> void:
	is_active = active
	is_collected = collected
	var show_item := active and not collected
	visible = show_item
	if beacon_light != null:
		beacon_light.visible = show_item
	if collision_shape != null:
		collision_shape.set_deferred("disabled", not show_item)
