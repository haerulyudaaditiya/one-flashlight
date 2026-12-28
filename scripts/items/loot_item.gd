class_name LootItem
extends RigidBody3D

enum LootTier { LIGHT, HEAVY }

const LIGHT_VALUE: int = 100
const HEAVY_VALUE: int = 500
const LIGHT_SPEED_MULT: float = 1.0
const HEAVY_SPEED_MULT: float = 0.72
const LIGHT_NOISE_RADIUS: float = 4.0
const HEAVY_NOISE_RADIUS: float = 14.0
const PICKUP_MAX_DISTANCE: float = 3.2
const FALLBACK_POS: Vector3 = Vector3(0.0, 0.6, -11.0)
const LIGHT_NAMES: Array[String] = ["Sekring", "Hard Drive", "Gulungan Tembaga", "Radio Rusak"]
const HEAVY_NAMES: Array[String] = ["Aki Mobil", "Server Blade Emas", "Tabung Kimia", "Brankas Mini"]

@export var tier: int = LootTier.LIGHT:
	set(value):
		tier = value
		if is_node_ready():
			_apply_tier_visuals()

@export var loot_name: String = "Sekring":
	set(value):
		loot_name = value
		if is_node_ready():
			_apply_tier_visuals()

@export var score_value: int = LIGHT_VALUE

var is_carried: bool = false:
	set(value):
		is_carried = value
		if is_node_ready():
			_apply_carrier_state()

var _pending_drop_transform: Variant = null
var _pending_drop_impulse: Vector3 = Vector3.ZERO
var _built_model_key: String = ""

@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var model_root: Node3D = $ModelRoot
@onready var world_label: Label3D = $WorldLabel


func _ready() -> void:
	_apply_tier_visuals()
	_apply_carrier_state()


func configure_loot(new_tier: int, new_name: String) -> void:
	tier = new_tier
	loot_name = new_name
	score_value = HEAVY_VALUE if new_tier == LootTier.HEAVY else LIGHT_VALUE
	if is_node_ready():
		_apply_tier_visuals()


func is_heavy() -> bool:
	return tier == LootTier.HEAVY


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if _pending_drop_transform != null:
		state.transform = _pending_drop_transform
		state.linear_velocity = Vector3.ZERO
		state.angular_velocity = Vector3.ZERO
		apply_central_impulse(_pending_drop_impulse)
		_pending_drop_transform = null
		_pending_drop_impulse = Vector3.ZERO


func _physics_process(_delta: float) -> void:
	if is_carried:
		var holder := _get_local_player()
		if holder == null:
			force_drop(global_position)
			return
		global_position = holder.global_position + Vector3(0.0, 0.8, 0.0)
	elif global_position.y < -5.0:
		var reset_xform := Transform3D(Basis.IDENTITY, FALLBACK_POS)
		global_transform = reset_xform
		_pending_drop_transform = reset_xform
		_pending_drop_impulse = Vector3.ZERO


func _apply_tier_visuals() -> void:
	var heavy := tier == LootTier.HEAVY
	if model_root != null:
		var key := "%d:%s" % [tier, loot_name]
		if key != _built_model_key:
			for child in model_root.get_children():
				model_root.remove_child(child)
				child.queue_free()
			var built := LootModelFactory.build_loot_model(loot_name, heavy, 1.0, true)
			model_root.add_child(built)
			_built_model_key = key
	if world_label:
		world_label.text = "%s (+%d)" % [loot_name, score_value]
		world_label.modulate = Color(1.0, 0.8, 0.3, 1.0) if heavy else Color(0.55, 0.92, 1.0, 1.0)


func _apply_carrier_state() -> void:
	visible = not is_carried
	freeze = is_carried
	if collision_shape:
		collision_shape.set_deferred("disabled", is_carried)


func try_pickup(holder: Character = null) -> void:
	if is_carried:
		return
	var actor := holder if holder != null else _get_local_player()
	if actor == null or actor.is_downed:
		return
	if actor.global_position.distance_to(global_position) > PICKUP_MAX_DISTANCE:
		return
	var round_mgr := _get_round_manager()
	if round_mgr == null or round_mgr.round_state != RoundManager.RoundState.PLAYING:
		return
	if round_mgr.get_carried_loot() != null:
		return

	is_carried = true
	_apply_carrier_state()
	actor.set_carry_state(loot_name, score_value, is_heavy())


func force_drop(drop_pos: Vector3) -> void:
	if is_carried:
		var holder := _get_local_player()
		if holder != null:
			holder.set_carry_state("", 0, false)

	var final_pos := drop_pos + Vector3(0.0, 0.5, 0.0)
	var drop_xform := Transform3D(Basis.IDENTITY, final_pos)
	is_carried = false
	_apply_carrier_state()
	global_transform = drop_xform
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_pending_drop_transform = drop_xform
	_pending_drop_impulse = Vector3(0.0, 1.0, 0.0)


func _get_local_player() -> Character:
	var pc := get_node_or_null("/root/Level/PlayersContainer")
	if pc == null or pc.get_child_count() == 0:
		return null
	return pc.get_child(0) as Character


func _get_round_manager() -> RoundManager:
	return get_node_or_null("/root/Level/RoundManager") as RoundManager
