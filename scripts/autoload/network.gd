extends Node

signal player_connected(peer_id, player_info)
signal player_disconnected(peer_id: int)
signal server_disconnected
signal lan_rooms_updated(rooms: Array)

const SERVER_ADDRESS: String = "127.0.0.1"
const SERVER_PORT: int = 7777
const DISCOVERY_PORT: int = 7778
const DISCOVERY_INTERVAL: float = 1.0
const DISCOVERY_TIMEOUT_MSEC: int = 3500
const MAX_PLAYERS: int = 4
const MAX_NICK_LENGTH := 24
const MAX_ADDRESS_LENGTH := 253

var players = {}
var player_info = {
	"nick": "KRU-04",
	"skin": Character.SkinColor.BLUE,
	"suit_color_id": 0,
	"headgear_id": 0,
	"division_id": 0,
}
var is_solo_mode: bool = false
var _session_active := false
var _broadcast_udp: PacketPeerUDP = null
var _listen_udp: PacketPeerUDP = null
var _broadcast_timer: float = 0.0
var _discovered_rooms: Dictionary = {}


func _ready() -> void:
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.peer_disconnected.connect(_on_player_disconnected)
	multiplayer.peer_connected.connect(_on_player_connected)
	multiplayer.connected_to_server.connect(_on_connected_ok)


func is_dedicated_headless() -> bool:
	var user_args := OS.get_cmdline_user_args()
	return DisplayServer.get_name() == "headless" and not ("--host-player" in user_args) and not ("--join" in user_args)


func _exit_tree() -> void:
	stop_lan_broadcast()
	stop_lan_discovery()


func _process(delta: float) -> void:
	if _broadcast_udp != null:
		_broadcast_timer -= delta
		if _broadcast_timer <= 0.0:
			_broadcast_timer = DISCOVERY_INTERVAL
			send_lan_broadcast_once()
	if _listen_udp != null:
		poll_lan_discovery()


func start_lan_broadcast() -> void:
	stop_lan_broadcast()
	var udp := PacketPeerUDP.new()
	udp.set_broadcast_enabled(true)
	_broadcast_udp = udp
	_broadcast_timer = DISCOVERY_INTERVAL
	send_lan_broadcast_once()


func stop_lan_broadcast() -> void:
	if _broadcast_udp != null:
		_broadcast_udp.close()
		_broadcast_udp = null
	_broadcast_timer = 0.0


func send_lan_broadcast_once(target_port: int = DISCOVERY_PORT) -> void:
	if _broadcast_udp == null:
		return
	var host_nick := str(player_info.get("nick", "Host"))
	var payload := (
		JSON
		. stringify(
			{
				"game": "one_flashlight",
				"name": "Room " + host_nick,
				"host_name": host_nick,
				"players": maxi(1, players.size()),
				"max_players": MAX_PLAYERS,
				"port": SERVER_PORT,
			}
		)
		. to_utf8_buffer()
	)
	_broadcast_udp.set_dest_address("255.255.255.255", target_port)
	_broadcast_udp.put_packet(payload)
	_broadcast_udp.set_dest_address("127.0.0.1", target_port)
	_broadcast_udp.put_packet(payload)


func start_lan_discovery(bind_port: int = DISCOVERY_PORT) -> Error:
	stop_lan_discovery()
	_discovered_rooms.clear()
	var udp := PacketPeerUDP.new()
	var err := udp.bind(bind_port)
	if err != OK:
		udp.close()
		lan_rooms_updated.emit([])
		return err
	_listen_udp = udp
	lan_rooms_updated.emit([])
	return OK


func stop_lan_discovery() -> void:
	if _listen_udp != null:
		_listen_udp.close()
		_listen_udp = null
	_discovered_rooms.clear()


func get_discovered_rooms() -> Array:
	var list: Array = []
	for key in _discovered_rooms.keys():
		list.append(_discovered_rooms[key])
	return list


func poll_lan_discovery() -> void:
	if _listen_udp == null:
		return
	var changed := false
	var now := Time.get_ticks_msec()
	while _listen_udp.get_available_packet_count() > 0:
		var sender_ip := _listen_udp.get_packet_ip()
		var raw := _listen_udp.get_packet()
		var txt := raw.get_string_from_utf8()
		var parsed: Variant = JSON.parse_string(txt)
		if not (parsed is Dictionary):
			continue
		var d := parsed as Dictionary
		if str(d.get("game", "")) != "one_flashlight":
			continue
		if sender_ip.is_empty():
			sender_ip = SERVER_ADDRESS
		var port := int(d.get("port", SERVER_PORT))
		var key := "%s:%d" % [sender_ip, port]
		_discovered_rooms[key] = {
			"name": sanitize_nickname(str(d.get("name", "Room LAN")), "Room LAN"),
			"host_name": sanitize_nickname(str(d.get("host_name", "Host")), "Host"),
			"players": int(d.get("players", 1)),
			"max_players": int(d.get("max_players", MAX_PLAYERS)),
			"port": port,
			"ip": sender_ip,
			"last_seen_msec": now,
		}
		changed = true

	var stale: Array = []
	for key in _discovered_rooms.keys():
		var entry: Dictionary = _discovered_rooms[key]
		if now - int(entry.get("last_seen_msec", 0)) > DISCOVERY_TIMEOUT_MSEC:
			stale.append(key)
	for key in stale:
		_discovered_rooms.erase(key)
		changed = true

	if changed:
		lan_rooms_updated.emit(get_discovered_rooms())


func start_solo(nickname: String = "Solo", skin_color_str: String = "blue") -> Error:
	stop_lan_discovery()
	stop_lan_broadcast()
	var peer := OfflineMultiplayerPeer.new()
	multiplayer.multiplayer_peer = peer
	_session_active = true
	is_solo_mode = true

	var fallback_nick := "Solo"
	if nickname.strip_edges().is_empty() and SettingsManager != null:
		nickname = SettingsManager.player_callsign
	player_info["nick"] = sanitize_nickname(nickname, fallback_nick)
	player_info["skin"] = skin_str_to_e(skin_color_str)
	_apply_local_profile_to_player_info()
	players[1] = player_info.duplicate(true)
	player_connected.emit(1, players[1])
	return OK


func start_host(nickname: String, skin_color_str: String) -> Error:
	stop_lan_discovery()
	var peer = ENetMultiplayerPeer.new()
	var error = peer.create_server(SERVER_PORT, MAX_PLAYERS)
	if error:
		return error

	peer.host.compress(ENetConnection.COMPRESS_RANGE_CODER)
	multiplayer.multiplayer_peer = peer
	_session_active = true
	is_solo_mode = false

	if nickname.strip_edges().is_empty() and SettingsManager != null:
		nickname = SettingsManager.player_callsign
	player_info["nick"] = sanitize_nickname(nickname, "Host_" + str(multiplayer.get_unique_id()))
	player_info["skin"] = skin_str_to_e(skin_color_str)
	_apply_local_profile_to_player_info()

	if is_dedicated_headless():
		start_lan_broadcast()
		return OK

	players[1] = player_info.duplicate(true)
	player_connected.emit(1, players[1])
	start_lan_broadcast()
	return OK


func join_game(nickname: String, skin_color_str: String, address: String = SERVER_ADDRESS) -> Error:
	stop_lan_discovery()
	stop_lan_broadcast()
	address = sanitize_address(address)
	if address.is_empty():
		return ERR_INVALID_PARAMETER

	var peer = ENetMultiplayerPeer.new()
	var error = peer.create_client(address, SERVER_PORT)
	if error:
		return error

	peer.host.compress(ENetConnection.COMPRESS_RANGE_CODER)
	multiplayer.multiplayer_peer = peer
	_session_active = true
	is_solo_mode = false

	if nickname.strip_edges().is_empty() and SettingsManager != null:
		nickname = SettingsManager.player_callsign
	player_info["nick"] = sanitize_nickname(nickname, "Player_" + str(multiplayer.get_unique_id()))
	player_info["skin"] = skin_str_to_e(skin_color_str)
	_apply_local_profile_to_player_info()
	return OK


func _apply_local_profile_to_player_info() -> void:
	if SettingsManager == null:
		player_info["suit_color_id"] = clampi(int(player_info.get("suit_color_id", 0)), 0, 5)
		player_info["headgear_id"] = clampi(int(player_info.get("headgear_id", 0)), 0, 3)
		player_info["division_id"] = clampi(int(player_info.get("division_id", 0)), 0, 3)
		return
	player_info["suit_color_id"] = clampi(SettingsManager.suit_color_id, 0, 5)
	player_info["headgear_id"] = clampi(SettingsManager.headgear_id, 0, 3)
	player_info["division_id"] = clampi(SettingsManager.division_id, 0, 3)


func _on_connected_ok():
	var peer_id = multiplayer.get_unique_id()
	players[peer_id] = player_info
	player_connected.emit(peer_id, player_info)
	_register_player.rpc_id(1, player_info)


func _on_player_connected(id):
	if not multiplayer.is_server():
		return
	for peer_id in players:
		_sync_registered_player.rpc_id(id, peer_id, players[peer_id])


@rpc("any_peer", "reliable")
func _register_player(new_player_info):
	if not multiplayer.is_server():
		return
	if not (new_player_info is Dictionary):
		return
	var new_player_id = multiplayer.get_remote_sender_id()
	if new_player_id == 0:
		return
	if players.has(new_player_id):
		return
	var sanitized_info = sanitize_player_info(new_player_info, "Player_" + str(new_player_id))
	players[new_player_id] = sanitized_info
	player_connected.emit(new_player_id, sanitized_info)
	_sync_registered_player.rpc(new_player_id, sanitized_info)


func _on_player_disconnected(id: int) -> void:
	players.erase(id)
	player_disconnected.emit(id)


func _on_connection_failed():
	_finish_session()


func _on_server_disconnected():
	_finish_session()


func leave_game() -> void:
	var peer := multiplayer.multiplayer_peer
	if peer and peer is ENetMultiplayerPeer and peer.get_connection_status() != MultiplayerPeer.CONNECTION_DISCONNECTED:
		peer.close()
	_finish_session()


func _finish_session() -> void:
	stop_lan_broadcast()
	var had_session := _session_active or multiplayer.multiplayer_peer != null or not players.is_empty()
	_session_active = false
	is_solo_mode = false
	multiplayer.multiplayer_peer = null
	players.clear()
	if had_session:
		server_disconnected.emit()


func skin_str_to_e(s):
	match str(s).strip_edges().to_lower():
		"blue":
			return Character.SkinColor.BLUE
		"yellow":
			return Character.SkinColor.YELLOW
		"green":
			return Character.SkinColor.GREEN
		"red":
			return Character.SkinColor.RED
		_:
			return Character.SkinColor.BLUE


@rpc("authority", "reliable")
func _sync_registered_player(peer_id: int, registered_player_info: Dictionary):
	if multiplayer.is_server():
		return
	if players.has(peer_id):
		return
	var sanitized_info = sanitize_player_info(registered_player_info, "Player_" + str(peer_id))
	players[peer_id] = sanitized_info
	player_connected.emit(peer_id, sanitized_info)


func sanitize_player_info(info: Dictionary, fallback_nick: String) -> Dictionary:
	return {
		"nick": sanitize_nickname(str(info.get("nick", "")), fallback_nick),
		"skin": sanitize_skin_value(info.get("skin", Character.SkinColor.BLUE)),
		"suit_color_id": clampi(int(info.get("suit_color_id", 0)), 0, 5),
		"headgear_id": clampi(int(info.get("headgear_id", 0)), 0, 3),
		"division_id": clampi(int(info.get("division_id", 0)), 0, 3),
	}


func sanitize_nickname(nickname: String, fallback: String) -> String:
	var clean := ""
	var last_was_space := false
	for i in range(nickname.length()):
		var codepoint := nickname.unicode_at(i)
		if codepoint <= 31 or codepoint == 127:
			if not last_was_space:
				clean += " "
				last_was_space = true
			continue

		var character := nickname.substr(i, 1)
		if character == " ":
			if last_was_space:
				continue
			last_was_space = true
		else:
			last_was_space = false
		clean += character

	clean = clean.strip_edges()
	if clean.is_empty():
		clean = fallback.strip_edges()
	if clean.length() > MAX_NICK_LENGTH:
		clean = clean.substr(0, MAX_NICK_LENGTH).strip_edges()
	if clean.is_empty():
		clean = "Player"
	return clean


func sanitize_address(address: String) -> String:
	var clean = address.strip_edges()
	if clean.is_empty():
		return SERVER_ADDRESS
	if clean.length() > MAX_ADDRESS_LENGTH:
		return ""
	if clean.contains("://") or clean.contains("/") or clean.contains("\\") or clean.contains(":"):
		return ""
	return clean


func sanitize_skin_value(value) -> Character.SkinColor:
	if value is int:
		match value:
			Character.SkinColor.BLUE, Character.SkinColor.YELLOW, Character.SkinColor.GREEN, Character.SkinColor.RED:
				return value
			_:
				return Character.SkinColor.BLUE
	return skin_str_to_e(str(value))
