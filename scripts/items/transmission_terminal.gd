class_name TransmissionTerminal
extends StaticBody3D

var _screen_mat: StandardMaterial3D = null
var _pulse_time: float = 0.0
var _evac_active: bool = false
var _tx_active: bool = false
var _tx_progress: float = 0.0
var _tx_complete: bool = false

@onready var screen_mesh: MeshInstance3D = $ScreenMesh
@onready var beacon_light: OmniLight3D = $BeaconLight
@onready var label: Label3D = $Label


func _ready() -> void:
	collision_layer = 4
	collision_mask = 0
	_screen_mat = StandardMaterial3D.new()
	_screen_mat.roughness = 0.25
	_screen_mat.metallic = 0.15
	_screen_mat.emission_enabled = true
	if screen_mesh != null:
		screen_mesh.material_override = _screen_mat
	if beacon_light != null:
		beacon_light.shadow_enabled = false
		beacon_light.omni_range = 3.6
	update_terminal_state(false, false, 0.0, false)


func _process(delta: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not _evac_active or _tx_complete:
		return
	_pulse_time += delta
	var pulse := 0.7 + 0.3 * sin(_pulse_time * (8.0 if _tx_active else 4.2))
	if _screen_mat != null:
		_screen_mat.emission_energy_multiplier = (1.6 if _tx_active else 1.2) * pulse + 0.4
	if beacon_light != null:
		beacon_light.light_energy = 1.5 * pulse


func update_terminal_state(evac_active: bool, tx_active: bool, tx_progress: float, tx_complete: bool) -> void:
	_evac_active = evac_active
	_tx_active = tx_active
	_tx_progress = clampf(tx_progress, 0.0, 1.0)
	_tx_complete = tx_complete

	if tx_complete:
		_apply_color(Color(0.22, 0.96, 0.78, 1.0), 1.4, 1.2)
		if label != null:
			label.text = "TRANSMISI SELESAI [100%]"
			label.modulate = Color(0.45, 1.0, 0.84, 1.0)
	elif tx_active:
		_apply_color(Color(0.22, 0.88, 1.0, 1.0), 2.0, 1.5)
		if label != null:
			label.text = "MENGUNGGAH DATA: %d%%" % roundi(_tx_progress * 100.0)
			label.modulate = Color(0.48, 0.94, 1.0, 1.0)
	elif evac_active:
		_apply_color(Color(0.24, 0.72, 1.0, 1.0), 1.6, 1.5)
		if label != null:
			label.text = "TERMINAL TRANSMISI [SIAP]"
			label.modulate = Color(0.48, 0.86, 1.0, 1.0)
	else:
		_apply_color(Color(0.26, 0.30, 0.34, 1.0), 0.15, 0.0)
		if label != null:
			label.text = "TERMINAL TRANSMISI [OFFLINE]"
			label.modulate = Color(0.62, 0.68, 0.74, 0.85)


func _apply_color(col: Color, emission_energy: float, light_energy: float) -> void:
	if _screen_mat != null:
		_screen_mat.albedo_color = col
		_screen_mat.emission = col
		_screen_mat.emission_energy_multiplier = emission_energy
	if beacon_light != null:
		beacon_light.light_color = col
		beacon_light.light_energy = light_energy
