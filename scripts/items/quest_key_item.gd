class_name QuestKeyItem
extends StaticBody3D

@export var item_id: String = "quarantine_keycard"
@export var display_name: String = "Kartu Akses Karantina"
@export var accent_color: Color = Color(0.24, 0.96, 0.68, 1.0)
@export var score_value: int = 150

var is_collected: bool = false

var _glow_mat: StandardMaterial3D = null
var _pulse_time: float = 0.0

@onready var glow_strip: MeshInstance3D = $GlowStrip
@onready var beacon_light: OmniLight3D = $BeaconLight
@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var world_label: Label3D = $WorldLabel


func _ready() -> void:
	collision_layer = 4
	collision_mask = 0
	_glow_mat = StandardMaterial3D.new()
	_glow_mat.albedo_color = accent_color
	_glow_mat.roughness = 0.22
	_glow_mat.emission_enabled = true
	_glow_mat.emission = accent_color
	_glow_mat.emission_energy_multiplier = 2.0
	if glow_strip != null:
		glow_strip.material_override = _glow_mat
	if beacon_light != null:
		beacon_light.light_color = accent_color
		beacon_light.shadow_enabled = false
		beacon_light.omni_range = 2.4
		beacon_light.light_energy = 0.9
	if world_label != null:
		world_label.text = display_name.to_upper()
		world_label.modulate = accent_color
	set_collected(is_collected)


func _process(delta: float) -> void:
	if not visible or DisplayServer.get_name() == "headless":
		return
	_pulse_time += delta
	var pulse := 0.72 + 0.28 * sin(_pulse_time * 3.8)
	if _glow_mat != null:
		_glow_mat.emission_energy_multiplier = 1.6 + pulse * 0.8
	if beacon_light != null:
		beacon_light.light_energy = 0.65 + pulse * 0.45


func set_collected(collected: bool) -> void:
	is_collected = collected
	var show_item := not collected
	visible = show_item
	if beacon_light != null:
		beacon_light.visible = show_item
	if collision_shape != null:
		collision_shape.set_deferred("disabled", not show_item)
