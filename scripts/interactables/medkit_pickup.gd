class_name MedkitPickup
extends StaticBody3D

@export var medkit_id: String = "medkit_1"

var is_collected: bool = false

@onready var collision_shape: CollisionShape3D = $CollisionShape3D
var _visual_root: Node3D = null


func _ready() -> void:
	collision_layer = 4
	collision_mask = 0
	_build_visual()
	set_collected(is_collected)


func _build_visual() -> void:
	if _visual_root != null:
		return
	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)

	var white_mat := StandardMaterial3D.new()
	white_mat.albedo_color = Color(0.88, 0.89, 0.86, 1.0)
	white_mat.roughness = 0.42
	white_mat.metallic = 0.08

	var red_mat := StandardMaterial3D.new()
	red_mat.albedo_color = Color(0.68, 0.14, 0.12, 1.0)
	red_mat.roughness = 0.38
	red_mat.metallic = 0.05

	var metal_mat := StandardMaterial3D.new()
	metal_mat.albedo_color = Color(0.20, 0.22, 0.24, 1.0)
	metal_mat.roughness = 0.48
	metal_mat.metallic = 0.65

	_add_box(Vector3(0.34, 0.14, 0.24), Vector3(0.0, 0.07, 0.0), white_mat)
	_add_box(Vector3(0.14, 0.016, 0.045), Vector3(0.0, 0.145, 0.0), red_mat)
	_add_box(Vector3(0.045, 0.016, 0.14), Vector3(0.0, 0.145, 0.0), red_mat)
	_add_box(Vector3(0.12, 0.03, 0.025), Vector3(0.0, 0.08, 0.13), metal_mat)
	_add_box(Vector3(0.04, 0.025, 0.02), Vector3(-0.11, 0.09, 0.125), metal_mat)
	_add_box(Vector3(0.04, 0.025, 0.02), Vector3(0.11, 0.09, 0.125), metal_mat)


func _add_box(size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	_visual_root.add_child(mi)


func try_pickup(player: Character) -> bool:
	if is_collected or player == null or player.is_downed or player.is_hiding:
		return false
	if player.global_position.distance_to(global_position) > 3.5:
		return false
	if not player.add_inventory_item(Character.make_medkit_item()):
		return false
	set_collected(true)
	if AudioManager != null:
		AudioManager.play_sfx_3d(&"sfx_loot_pickup", global_position, 14.0, 0.05, -2.0)
	return true


func set_collected(collected: bool) -> void:
	is_collected = collected
	var show_item := not collected
	visible = show_item
	if collision_shape != null:
		collision_shape.set_deferred("disabled", not show_item)
