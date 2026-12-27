class_name LoreNote
extends StaticBody3D

@export var note_id: String = ""
@export var note_title: String = ""
@export var note_location: String = ""
@export_multiline var note_body: String = ""
@export var intel_value: int = 50

var is_collected: bool = false

var _paper_mat: StandardMaterial3D = null
var _dot_mat: StandardMaterial3D = null

@onready var paper_mesh: MeshInstance3D = $PaperMesh
@onready var status_dot: MeshInstance3D = $StatusDot
@onready var world_label: Label3D = $WorldLabel


func _ready() -> void:
	if paper_mesh:
		_paper_mat = StandardMaterial3D.new()
		_paper_mat.albedo_color = Color(0.92, 0.89, 0.80, 1.0)
		_paper_mat.roughness = 0.85
		_paper_mat.emission_enabled = true
		_paper_mat.emission = Color(0.88, 0.84, 0.72, 1.0)
		_paper_mat.emission_energy_multiplier = 0.45
		paper_mesh.material_override = _paper_mat
	if status_dot:
		_dot_mat = StandardMaterial3D.new()
		_dot_mat.albedo_color = Color(1.0, 0.72, 0.22, 1.0)
		_dot_mat.roughness = 0.25
		_dot_mat.emission_enabled = true
		_dot_mat.emission = Color(1.0, 0.72, 0.22, 1.0)
		_dot_mat.emission_energy_multiplier = 1.1
		status_dot.material_override = _dot_mat
	set_collected(is_collected)


func set_collected(collected: bool) -> void:
	is_collected = collected
	if _paper_mat != null:
		_paper_mat.emission_energy_multiplier = 0.10 if collected else 0.45
	if _dot_mat != null:
		var col := Color(0.28, 0.92, 0.45, 1.0) if collected else Color(1.0, 0.72, 0.22, 1.0)
		_dot_mat.albedo_color = col
		_dot_mat.emission = col
		_dot_mat.emission_energy_multiplier = 0.65 if collected else 1.1
	if world_label != null:
		world_label.text = "LOG [TERBACA]" if collected else "LOG INSIDEN"
		world_label.modulate = (
			Color(0.50, 0.95, 0.62, 0.85) if collected else Color(1.0, 0.86, 0.45, 1.0)
		)
