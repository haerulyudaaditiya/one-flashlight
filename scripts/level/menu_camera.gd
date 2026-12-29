class_name MenuCamera
extends Camera3D

@export var base_position: Vector3 = Vector3(0.0, 1.75, 2.2)
@export var look_target: Vector3 = Vector3(0.0, 1.55, -18.0)

var _time: float = 0.0


func _ready() -> void:
	cull_mask = 1
	position = base_position
	look_at(look_target, Vector3.UP)


func _process(delta: float) -> void:
	if not current:
		return
	_time += delta
	position = base_position + Vector3(sin(_time * 0.25) * 0.08, sin(_time * 0.38) * 0.035, cos(_time * 0.20) * 0.05)
	var target := look_target + Vector3(sin(_time * 0.18) * 0.22, cos(_time * 0.28) * 0.08, 0.0)
	look_at(target, Vector3.UP)
