class_name MenuCamera
extends Camera3D

@export var base_position: Vector3 = Vector3(-4.1, 4.9, 9.8)
@export var look_target: Vector3 = Vector3(0.4, 3.0, -0.5)

var _time: float = 0.0


func _ready() -> void:
	cull_mask = 1
	position = base_position
	look_at(look_target, Vector3.UP)


func _process(delta: float) -> void:
	if not current:
		return
	_time += delta
	position = base_position + Vector3(
		sin(_time * 0.28) * 0.14,
		sin(_time * 0.42) * 0.05,
		cos(_time * 0.22) * 0.08
	)
	var target := look_target + Vector3(
		sin(_time * 0.20) * 0.45,
		cos(_time * 0.31) * 0.12,
		0.0
	)
	look_at(target, Vector3.UP)
