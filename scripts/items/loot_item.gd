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
@export var carrier_peer_id: int = 0:
	set(value):
		carrier_peer_id = value
		if is_node_ready():
			_apply_carrier_state()

@export var synced_position: Vector3 = Vector3.ZERO
@export var synced_rotation: Vector3 = Vector3.ZERO

var _pending_drop_transform: Variant = null
var _pending_drop_impulse: Vector3 = Vector3.ZERO
var _built_model_key: String = ""

@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var model_root: Node3D = $ModelRoot
@onready var world_label: Label3D = $WorldLabel


func _enter_tree() -> void:
	set_multiplayer_authority(1)


func _ready() -> void:
	if not multiplayer.has_multiplayer_peer() or multiplayer.is_server():
		synced_position = global_position
		synced_rotation = global_rotation
	else:
		if synced_position != Vector3.ZERO:
			global_position = synced_position
		global_rotation = synced_rotation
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
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		return
	if _pending_drop_transform != null:
		state.transform = _pending_drop_transform
		state.linear_velocity = Vector3.ZERO
		state.angular_velocity = Vector3.ZERO
		apply_central_impulse(_pending_drop_impulse)
		_pending_drop_transform = null
		_pending_drop_impulse = Vector3.ZERO


func _physics_process(_delta: float) -> void:
	if not multiplayer.has_multiplayer_peer() or not multiplayer.is_server():
		return
	if carrier_peer_id > 0:
		var holder := _get_player_by_id(carrier_peer_id)
		if holder == null:
			force_drop(global_position)
			return
		global_position = holder.global_position + Vector3(0.0, 0.8, 0.0)
	elif carrier_peer_id == -1:
		var gremlin := get_node_or_null("/root/Level/Environment/EnemyContainer/Gremlin") as Gremlin
		if gremlin == null:
			force_drop(global_position)
			return
		global_transform = gremlin.get_carry_socket_transform()
	elif global_position.y < -5.0:
		var reset_xform := Transform3D(Basis.IDENTITY, FALLBACK_POS)
		global_transform = reset_xform
		_pending_drop_transform = reset_xform
		_pending_drop_impulse = Vector3.ZERO

	synced_position = global_position
	synced_rotation = global_rotation


func _process(delta: float) -> void:
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		if carrier_peer_id == -1:
			var gremlin := get_node_or_null("/root/Level/Environment/EnemyContainer/Gremlin") as Gremlin
			if gremlin != null:
				global_transform = gremlin.get_carry_socket_transform()
		elif carrier_peer_id == 0:
			var t := minf(1.0, delta * 18.0)
			global_position = global_position.lerp(synced_position, t)
			var cur_basis := global_transform.basis.orthonormalized()
			var target_basis := Basis.from_euler(synced_rotation).orthonormalized()
			global_transform.basis = cur_basis.slerp(target_basis, t)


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
	var carried_by_player := carrier_peer_id > 0
	var held_any := carrier_peer_id != 0
	var is_server_side := not multiplayer.has_multiplayer_peer() or multiplayer.is_server()
	visible = not carried_by_player
	freeze = held_any if is_server_side else true
	if collision_shape:
		collision_shape.set_deferred("disabled", held_any)


@rpc("any_peer", "call_local", "reliable")
func request_pickup() -> void:
	if not multiplayer.is_server():
		return
	if carrier_peer_id != 0:
		return
	var sender_id := _resolve_sender_id()
	var holder := _get_player_by_id(sender_id)
	if holder == null or holder.is_downed:
		return
	if holder.global_position.distance_to(global_position) > PICKUP_MAX_DISTANCE:
		return
	var round_mgr := _get_round_manager()
	if round_mgr == null or round_mgr.round_state != RoundManager.RoundState.PLAYING:
		return
	if round_mgr.get_carried_loot(sender_id) != null:
		return

	carrier_peer_id = sender_id
	_apply_carrier_state()
	holder.sync_carry_state.rpc(loot_name, score_value, is_heavy())
	_sync_loot_state.rpc(tier, loot_name, score_value, carrier_peer_id)


func steal_by_gremlin() -> bool:
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		return false
	if carrier_peer_id != 0:
		return false
	carrier_peer_id = -1
	_apply_carrier_state()
	if multiplayer.has_multiplayer_peer():
		_sync_loot_state.rpc(tier, loot_name, score_value, carrier_peer_id)
	return true


func drop_from_gremlin(drop_pos: Vector3) -> void:
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		return
	if carrier_peer_id != -1:
		return
	force_drop(drop_pos)


func force_drop(drop_pos: Vector3) -> void:
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		return
	var prev_carrier := carrier_peer_id
	if prev_carrier > 0:
		var holder := _get_player_by_id(prev_carrier)
		if holder != null:
			holder.sync_carry_state.rpc("", 0, false)

	var final_pos := drop_pos + Vector3(0.0, 0.5, 0.0)
	var drop_xform := Transform3D(Basis.IDENTITY, final_pos)
	carrier_peer_id = 0
	_apply_carrier_state()
	global_transform = drop_xform
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_pending_drop_transform = drop_xform
	_pending_drop_impulse = Vector3(0.0, 1.0, 0.0)
	if multiplayer.has_multiplayer_peer():
		_sync_loot_state.rpc(tier, loot_name, score_value, carrier_peer_id)


@rpc("authority", "call_local", "reliable")
func _sync_loot_state(new_tier: int, new_name: String, new_value: int, new_carrier: int) -> void:
	tier = new_tier
	loot_name = new_name
	score_value = new_value
	carrier_peer_id = new_carrier
	_apply_tier_visuals()
	_apply_carrier_state()


func _resolve_sender_id() -> int:
	var sender := multiplayer.get_remote_sender_id()
	if sender == 0 and multiplayer.is_server():
		return multiplayer.get_unique_id()
	return sender


func _get_player_by_id(peer_id: int) -> Character:
	var players_container := get_node_or_null("/root/Level/PlayersContainer")
	if players_container == null:
		return null
	return players_container.get_node_or_null(str(peer_id)) as Character


func _get_round_manager() -> RoundManager:
	return get_node_or_null("/root/Level/RoundManager") as RoundManager
