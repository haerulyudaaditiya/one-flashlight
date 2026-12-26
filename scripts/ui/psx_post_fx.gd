class_name PsxPostFX
extends CanvasLayer

@export var post_fx_enabled: bool = true:
	set(value):
		post_fx_enabled = value
		visible = value

@onready var overlay_rect: ColorRect = $OverlayRect


func _ready() -> void:
	visible = post_fx_enabled


func set_post_fx_enabled(enabled: bool) -> void:
	post_fx_enabled = enabled


func set_dither_enabled(enabled: bool) -> void:
	_set_param("dither_enabled", enabled)


func set_vhs_enabled(enabled: bool) -> void:
	_set_param("vhs_enabled", enabled)


func _set_param(param_name: StringName, value: Variant) -> void:
	if overlay_rect and overlay_rect.material is ShaderMaterial:
		(overlay_rect.material as ShaderMaterial).set_shader_parameter(param_name, value)
