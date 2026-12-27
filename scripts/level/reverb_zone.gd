class_name ReverbZone
extends Area3D

@export var zone_name: String = "Atrium"
@export var target_room_size: float = 0.85
@export var target_wet: float = 0.55
@export var target_reverb_amount: float = 0.65


func _ready() -> void:
	collision_layer = 32
	collision_mask = 1
	monitoring = true
	monitorable = false
	reverb_bus_enabled = true
	reverb_bus_name = &"SFX_Reverb"
	reverb_bus_amount = target_reverb_amount
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if body is Character and (body as Character).is_multiplayer_authority():
		apply_reverb_preset()


func apply_reverb_preset() -> void:
	var bus_idx := AudioServer.get_bus_index(&"SFX_Reverb")
	if bus_idx < 0 or AudioServer.get_bus_effect_count(bus_idx) == 0:
		return
	var fx := AudioServer.get_bus_effect(bus_idx, 0)
	if fx is AudioEffectReverb:
		var rev := fx as AudioEffectReverb
		rev.room_size = target_room_size
		rev.wet = target_wet
