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

	var red_mat := StandardMaterial3D.new()
	red_mat.albedo_color = Color(0.72, 0.14, 0.12, 1.0)
	red_mat.roughness = 0.36
	red_mat.metallic = 0.06

	const TB_PATH := "res://assets/models/polyhaven/metal_toolbox/metal_toolbox_1k.gltf"
	var tb := LootModelFactory.instantiate_normalized_gltf(TB_PATH, 0.38, true, false)
	if tb != null:
		tb.name = "MedkitToolboxModel"
		_visual_root.add_child(tb)
		_tint_medical_white(tb)
		var bounds := LootModelFactory.get_combined_aabb(tb)
		var top_y := bounds.end.y + 0.004
		_add_box(Vector3(0.11, 0.012, 0.036), Vector3(0.0, top_y, 0.0), red_mat)
		_add_box(Vector3(0.036, 0.012, 0.11), Vector3(0.0, top_y, 0.0), red_mat)
		return

	var white_mat := StandardMaterial3D.new()
	white_mat.albedo_color = Color(0.88, 0.89, 0.86, 1.0)
	white_mat.roughness = 0.42
	white_mat.metallic = 0.08
	_add_box(Vector3(0.34, 0.14, 0.24), Vector3(0.0, 0.07, 0.0), white_mat)
	_add_box(Vector3(0.14, 0.016, 0.045), Vector3(0.0, 0.145, 0.0), red_mat)
	_add_box(Vector3(0.045, 0.016, 0.14), Vector3(0.0, 0.145, 0.0), red_mat)


func _tint_medical_white(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				var base := mi.get_active_material(s)
				if base is StandardMaterial3D:
					var dup := base.duplicate() as StandardMaterial3D
					dup.albedo_color = Color(0.90, 0.90, 0.87, 1.0)
					dup.roughness = maxf(dup.roughness, 0.45)
					mi.set_surface_override_material(s, dup)
	for ch in node.get_children():
		_tint_medical_white(ch)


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
