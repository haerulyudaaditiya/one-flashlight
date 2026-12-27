class_name RoundManager
extends Node

enum RoundState { LOBBY, PLAYING, VICTORY, GAME_OVER }

signal noise_emitted(origin: Vector3, radius: float, priority: int)
signal round_state_changed(state: int, score: int, quota: int, round_time: float)
signal lore_state_changed(collected_count: int, total_count: int)
signal meta_state_changed(shift: int, credits: int, earned: int, upgrades_dict: Dictionary, flares: int)
signal panic_ping_received(peer_id: int, nick: String, world_pos: Vector3, duration: float)
signal damage_flash_requested
signal jumpscare_requested(victim_peer_id: int)

const LOOT_SCENE: PackedScene = preload("res://scenes/items/loot_item.tscn")
const ENEMY_SCENE: PackedScene = preload("res://scenes/enemies/shy_stalker.tscn")
const GREMLIN_SCENE: PackedScene = preload("res://scenes/enemies/gremlin.tscn")
const FLARE_SCENE: PackedScene = preload("res://scenes/items/glowstick_flare.tscn")
const FLASHLIGHT_SPAWN_POS: Vector3 = Vector3(0.0, 0.8, 13.4)
const ELEVATOR_ORIGIN: Vector3 = Vector3(0.0, 0.0, 15.0)
const INTERACT_MAX_DISTANCE: float = 3.5
const REVIVE_DURATION: float = 3.0
const REVIVE_MAX_DISTANCE: float = 3.2
const INTEL_BONUS_VALUE: int = 50
const TOTAL_LORE_NOTES: int = 5
const PANIC_PING_COOLDOWN: float = 4.0
const PANIC_PING_DURATION: float = 5.0
const PANIC_PING_NOISE_RADIUS: float = 22.0
const PANIC_PING_NOISE_PRIORITY: int = 3
const MAX_SHIFTS: int = 3
const SHIFT_QUOTA_MULTIPLIERS: Array[float] = [1.0, 1.5, 2.0]
const SHIFT_STALKER_SPEED_MULTS: Array[float] = [1.0, 1.10, 1.15]
const SHIFT_COMPLETION_BASE_CREDITS: int = 200
const UPGRADE_CATALOG := {
	"lithium_battery": {"cost": 300, "one_time": true},
	"silent_boots": {"cost": 250, "one_time": true},
	"flare_pack": {"cost": 150, "one_time": false, "flares": 3},
	"loot_radar": {"cost": 350, "one_time": true},
}

var round_state: int = RoundState.LOBBY
var current_shift: int = 1
var team_credits: int = 0
var last_shift_credits_earned: int = 0
var upgrades: Dictionary = {
	"lithium_battery": false,
	"silent_boots": false,
	"loot_radar": false,
}
var flare_count: int = 0
var cumulative_stats: Dictionary = {}
var current_score: int = 0
var quota_score: int = 600
var round_time: float = 0.0
var player_stats: Dictionary = {}
var collected_lore_ids: Array[String] = []
var _active_revives: Dictionary = {}
var _panic_cooldowns: Dictionary = {}


func _enter_tree() -> void:
	set_multiplayer_authority(1)


func _physics_process(delta: float) -> void:
	if not multiplayer.has_multiplayer_peer() or not multiplayer.is_server():
		return
	if round_state != RoundState.PLAYING:
		return

	round_time += delta
	var item_container := get_node_or_null("/root/Level/Environment/ItemContainer")
	if item_container != null:
		var fl := item_container.get_node_or_null("SharedFlashlight") as SharedFlashlight
		if fl != null and fl.holder_peer_id > 0:
			_ensure_stat_entry(fl.holder_peer_id, "")
			player_stats[fl.holder_peer_id]["flashlight_hold_time"] = (
				float(player_stats[fl.holder_peer_id]["flashlight_hold_time"]) + delta
			)
	_process_revives(delta)
	if Network.is_solo_mode:
		var pc := get_node_or_null("/root/Level/PlayersContainer")
		if pc != null:
			for child in pc.get_children():
				var p := child as Character
				if p != null and p.solo_injured and is_position_in_safe_zone(p.global_position):
					p.sync_solo_injured.rpc(false)
	for pid_var in _panic_cooldowns.keys():
		var cd := float(_panic_cooldowns[pid_var]) - delta
		if cd <= 0.0:
			_panic_cooldowns.erase(pid_var)
		else:
			_panic_cooldowns[pid_var] = cd


func calculate_quota(player_count: int, shift_num: int = -1) -> int:
	var base := 1600
	match player_count:
		1:
			base = 600
		2:
			base = 1000
		3:
			base = 1300
		_:
			base = 1600
	var s := shift_num if shift_num >= 1 else current_shift
	var idx := clampi(s - 1, 0, SHIFT_QUOTA_MULTIPLIERS.size() - 1)
	return int(round(float(base) * SHIFT_QUOTA_MULTIPLIERS[idx]))


func is_inter_shift() -> bool:
	return round_state == RoundState.VICTORY and current_shift < MAX_SHIFTS


func is_contract_complete() -> bool:
	return round_state == RoundState.VICTORY and current_shift >= MAX_SHIFTS


func has_upgrade(upgrade_id: String) -> bool:
	return bool(upgrades.get(upgrade_id, false))


func get_heavy_noise_radius() -> float:
	if has_upgrade("silent_boots"):
		return LootItem.HEAVY_NOISE_RADIUS * 0.5
	return LootItem.HEAVY_NOISE_RADIUS


func get_flashlight_drain_multiplier() -> float:
	return 0.6 if has_upgrade("lithium_battery") else 1.0


func emit_noise(origin: Vector3, radius: float, priority: int) -> void:
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		return
	noise_emitted.emit(origin, radius, priority)


@rpc("any_peer", "call_local", "reliable")
func request_heavy_footstep_noise() -> void:
	if not multiplayer.is_server():
		return
	var sender_id := _resolve_sender_id()
	var carried := get_carried_loot(sender_id)
	if carried == null or not carried.is_heavy():
		return
	var player := _get_player_by_id(sender_id)
	if player != null:
		emit_noise(player.global_position, get_heavy_noise_radius(), 2)


func register_player(peer_id: int, nick: String) -> void:
	if not multiplayer.has_multiplayer_peer() or not multiplayer.is_server():
		return
	_ensure_stat_entry(peer_id, nick)
	var new_quota := calculate_quota(maxi(1, Network.players.size()))
	if round_state == RoundState.PLAYING:
		if new_quota > quota_score:
			quota_score = new_quota
			_broadcast_round_state()
		elif _is_peer_connected(peer_id):
			_sync_round_state.rpc_id(peer_id, round_state, current_score, quota_score, round_time, player_stats)
			_sync_lore_state.rpc_id(peer_id, collected_lore_ids)
		if _is_peer_connected(peer_id):
			_sync_meta_state.rpc_id(peer_id, current_shift, team_credits, last_shift_credits_earned, upgrades, flare_count, cumulative_stats)
		_sync_facility_interactables_to_peer(peer_id)


func start_new_round() -> void:
	if not multiplayer.has_multiplayer_peer() or not multiplayer.is_server():
		return
	current_shift = 1
	team_credits = 0
	last_shift_credits_earned = 0
	upgrades = {
		"lithium_battery": false,
		"silent_boots": false,
		"loot_radar": false,
	}
	flare_count = 0
	cumulative_stats.clear()
	collected_lore_ids.clear()
	_begin_shift(current_shift)


@rpc("any_peer", "call_local", "reliable")
func request_next_shift() -> void:
	if not multiplayer.is_server():
		return
	if _resolve_sender_id() != 1:
		return
	if round_state != RoundState.VICTORY or current_shift >= MAX_SHIFTS:
		return
	current_shift += 1
	last_shift_credits_earned = 0
	_begin_shift(current_shift)


func _begin_shift(shift_num: int) -> void:
	current_shift = clampi(shift_num, 1, MAX_SHIFTS)
	current_score = 0
	round_time = 0.0
	quota_score = calculate_quota(maxi(1, Network.players.size()), current_shift)
	player_stats.clear()
	_active_revives.clear()
	_panic_cooldowns.clear()
	for peer_id in Network.players:
		var info: Dictionary = Network.players[peer_id]
		_ensure_stat_entry(int(peer_id), str(info.get("nick", "Player_" + str(peer_id))))

	var item_container := get_node_or_null("/root/Level/Environment/ItemContainer")
	if item_container != null:
		for child in item_container.get_children():
			if child is LootItem or child is GlowstickFlare:
				item_container.remove_child(child)
				child.queue_free()
		var fl := item_container.get_node_or_null("SharedFlashlight") as SharedFlashlight
		if fl != null:
			fl.reset_for_new_round(FLASHLIGHT_SPAWN_POS)

	_reset_players_to_spawn()
	_reset_facility_interactables()
	_spawn_round_loot()
	_spawn_or_reset_enemy()
	var director := get_node_or_null("/root/Level/HorrorDirector") as HorrorDirector
	if director != null:
		director.reset_for_new_round(current_shift)

	round_state = RoundState.PLAYING
	_sync_lore_state.rpc(collected_lore_ids)
	_broadcast_meta_state()
	_broadcast_round_state()


@rpc("any_peer", "call_local", "reliable")
func request_buy_upgrade(upgrade_id: String) -> void:
	if not multiplayer.is_server():
		return
	if not UPGRADE_CATALOG.has(upgrade_id):
		return
	var entry: Dictionary = UPGRADE_CATALOG[upgrade_id]
	var cost := int(entry["cost"])
	var one_time := bool(entry["one_time"])
	if one_time and bool(upgrades.get(upgrade_id, false)):
		return
	if team_credits < cost:
		return

	team_credits -= cost
	if one_time:
		upgrades[upgrade_id] = true
	elif upgrade_id == "flare_pack":
		flare_count += int(entry.get("flares", 3))
	_broadcast_meta_state()


@rpc("any_peer", "call_local", "reliable")
func request_throw_flare(throw_origin: Vector3, throw_dir: Vector3) -> void:
	if not multiplayer.is_server() or round_state != RoundState.PLAYING:
		return
	if flare_count <= 0:
		return
	var sender_id := _resolve_sender_id()
	var player := _get_player_by_id(sender_id)
	if player == null or player.is_downed or player.is_hiding:
		return
	var item_container := get_node_or_null("/root/Level/Environment/ItemContainer")
	if item_container == null:
		return

	var safe_dir := throw_dir.normalized() if throw_dir.length_squared() > 0.001 else -player.global_transform.basis.z.normalized()
	var head_anchor := player.global_position + Vector3(0.0, 1.35, 0.0)
	var safe_origin := throw_origin if throw_origin.distance_to(head_anchor) <= 1.6 else head_anchor
	var spawn_pos := safe_origin + safe_dir * 0.42
	var up_vec := Vector3.UP if absf(safe_dir.dot(Vector3.UP)) < 0.95 else Vector3.FORWARD

	flare_count -= 1
	var flare := FLARE_SCENE.instantiate() as GlowstickFlare
	flare.name = "GlowstickFlare_%d" % Time.get_ticks_msec()
	item_container.add_child(flare, true)
	flare.launch_from(Transform3D(Basis.looking_at(safe_dir, up_vec), spawn_pos), safe_dir)
	_broadcast_meta_state()


func _reset_players_to_spawn() -> void:
	var players_container := get_node_or_null("/root/Level/PlayersContainer")
	var spawn_root := get_node_or_null("/root/Level/Environment/FacilityMap/Markers/PlayerSpawnPoints")
	if players_container == null:
		return

	var markers: Array[Marker3D] = []
	if spawn_root != null:
		for child in spawn_root.get_children():
			if child is Marker3D:
				markers.append(child as Marker3D)

	var idx := 0
	for child in players_container.get_children():
		var player := child as Character
		if player == null:
			continue
		var spawn_pos := Vector3(0.0, 0.1, 15.0)
		if not markers.is_empty():
			var m := markers[idx % markers.size()]
			spawn_pos = m.global_position if m.is_inside_tree() else m.position
		idx += 1
		player.sync_downed_state.rpc(false)
		player.sync_solo_injured.rpc(false)
		player.sync_revive_progress.rpc(0, 0.0)
		player.sync_carry_state.rpc("", 0, false)
		player.teleport_to_spawn.rpc(spawn_pos)


func _spawn_round_loot() -> void:
	var item_container := get_node_or_null("/root/Level/Environment/ItemContainer")
	var loot_root := get_node_or_null("/root/Level/Environment/FacilityMap/Markers/LootSpawnPoints")
	if item_container == null or loot_root == null:
		return

	var heavy_markers: Array[Marker3D] = []
	var light_markers: Array[Marker3D] = []
	for child in loot_root.get_children():
		if child is Marker3D:
			if child.name.begins_with("Heavy_"):
				heavy_markers.append(child as Marker3D)
			else:
				light_markers.append(child as Marker3D)

	heavy_markers.shuffle()
	light_markers.shuffle()

	var min_total: int = ceili(float(quota_score) * 1.6)
	var total_value: int = 0
	var spawn_idx: int = 0

	var heavy_needed: int = maxi(2, ceili(float(min_total - light_markers.size() * LootItem.LIGHT_VALUE) / float(LootItem.HEAVY_VALUE)))
	heavy_needed = mini(heavy_needed, heavy_markers.size())

	var light_names := LootItem.LIGHT_NAMES.duplicate()
	var heavy_names := LootItem.HEAVY_NAMES.duplicate()
	light_names.shuffle()
	heavy_names.shuffle()

	for i in range(heavy_needed):
		var m := heavy_markers[i]
		spawn_idx += 1
		_instantiate_loot(item_container, m, LootItem.LootTier.HEAVY, heavy_names[i % heavy_names.size()], spawn_idx)
		total_value += LootItem.HEAVY_VALUE

	var h_cursor := heavy_needed
	var l_cursor := 0
	while l_cursor < light_markers.size() and (total_value < min_total or spawn_idx < 6):
		var m := light_markers[l_cursor]
		spawn_idx += 1
		_instantiate_loot(item_container, m, LootItem.LootTier.LIGHT, light_names[l_cursor % light_names.size()], spawn_idx)
		total_value += LootItem.LIGHT_VALUE
		l_cursor += 1

	while total_value < min_total and h_cursor < heavy_markers.size():
		var m := heavy_markers[h_cursor]
		spawn_idx += 1
		_instantiate_loot(item_container, m, LootItem.LootTier.HEAVY, heavy_names[h_cursor % heavy_names.size()], spawn_idx)
		total_value += LootItem.HEAVY_VALUE
		h_cursor += 1


func _instantiate_loot(
	item_container: Node,
	marker: Marker3D,
	loot_tier: int,
	item_name: String,
	idx: int
) -> void:
	var loot := LOOT_SCENE.instantiate() as LootItem
	loot.name = "Loot_%d" % idx
	loot.position = marker.global_position if marker.is_inside_tree() else marker.position
	loot.configure_loot(loot_tier, item_name)
	item_container.add_child(loot, true)


@rpc("any_peer", "call_local", "reliable")
func request_deposit_loot() -> void:
	if not multiplayer.is_server() or round_state != RoundState.PLAYING:
		return
	var sender_id := _resolve_sender_id()
	var player := _get_player_by_id(sender_id)
	var box := get_node_or_null("/root/Level/Environment/FacilityMap/Markers/Interactables/LootDepositBox") as Node3D
	if player == null or box == null or player.is_downed:
		return
	if player.global_position.distance_to(box.global_position) > INTERACT_MAX_DISTANCE:
		return
	var loot := get_carried_loot(sender_id)
	if loot == null:
		return

	var value := loot.score_value
	var heavy := loot.is_heavy()
	current_score += value

	_ensure_stat_entry(sender_id, player.nickname.text)
	player_stats[sender_id]["loot_value_deposited"] = int(player_stats[sender_id]["loot_value_deposited"]) + value
	if heavy:
		player_stats[sender_id]["heavy_loot_count"] = int(player_stats[sender_id]["heavy_loot_count"]) + 1

	player.sync_carry_state.rpc("", 0, false)
	loot.queue_free()
	_broadcast_round_state()


@rpc("any_peer", "call_local", "reliable")
func request_collect_lore_note(note_id: String) -> void:
	if not multiplayer.is_server() or round_state != RoundState.PLAYING:
		return
	var sender_id := _resolve_sender_id()
	var player := _get_player_by_id(sender_id)
	if player == null or player.is_downed or note_id.is_empty():
		return
	var lore_root := get_node_or_null("/root/Level/Environment/FacilityMap/Markers/LoreNotes")
	if lore_root == null:
		return
	var target_note: LoreNote = null
	for child in lore_root.get_children():
		if child is LoreNote and (child as LoreNote).note_id == note_id:
			target_note = child as LoreNote
			break
	if target_note == null:
		return
	if player.global_position.distance_to(target_note.global_position) > INTERACT_MAX_DISTANCE:
		return
	if collected_lore_ids.has(note_id):
		return

	collected_lore_ids.append(note_id)
	current_score += target_note.intel_value
	_sync_lore_state.rpc(collected_lore_ids.duplicate())
	_broadcast_round_state()


@rpc("authority", "call_local", "reliable")
func _sync_lore_state(new_ids: Array) -> void:
	var incoming: Array = new_ids.duplicate()
	collected_lore_ids.clear()
	for v in incoming:
		var s := str(v)
		if not s.is_empty() and not collected_lore_ids.has(s):
			collected_lore_ids.append(s)
	var lore_root := get_node_or_null("/root/Level/Environment/FacilityMap/Markers/LoreNotes")
	if lore_root != null:
		for child in lore_root.get_children():
			if child is LoreNote:
				var note := child as LoreNote
				note.set_collected(collected_lore_ids.has(note.note_id))
	lore_state_changed.emit(collected_lore_ids.size(), TOTAL_LORE_NOTES)


func is_lore_collected(note_id: String) -> bool:
	return collected_lore_ids.has(note_id)


func get_intel_count() -> int:
	return collected_lore_ids.size()


func is_secret_ending() -> bool:
	return is_contract_complete() and get_intel_count() >= TOTAL_LORE_NOTES


func get_dossier_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var lore_root := get_node_or_null("/root/Level/Environment/FacilityMap/Markers/LoreNotes")
	if lore_root != null:
		for child in lore_root.get_children():
			if child is LoreNote:
				var note := child as LoreNote
				entries.append({
					"id": note.note_id,
					"title": note.note_title,
					"location": note.note_location,
					"body": note.note_body,
					"intel_value": note.intel_value,
					"unlocked": collected_lore_ids.has(note.note_id),
				})
	if entries.is_empty():
		var fallback := [
			["log_01", "MEMO ANGGARAN #04: PEMOTONGAN PERALATAN", "GUDANG", "Alokasi peralatan dikurangi menjadi satu unit senter per tim.", 50],
			["log_02", "LOG AKUSTIK #12: SENSITIVITAS SUARA", "RUANG SERVER", "Sensor merekam aktivitas merespons benturan pintu dan kargo berat.", 50],
			["log_03", "CATATAN KEAMANAN #19: KELEMAHAN CAHAYA", "KANTOR", "Subjek #09 menghentikan pergerakan saat terkena sorotan cahaya langsung.", 50],
			["log_04", "BERKAS PROYEK B-04: SUBJEK #09", "LAB B-04", "Sel karantina barat terbuka saat pemadaman listrik pukul 02:14.", 50],
			["log_05", "ARSIP RAHASIA DIREKTUR: PROTOKOL B-04", "RUANG PENGAWAS", "Subjek #09 dipertahankan secara sengaja untuk menekan biaya operasional shift malam.", 100],
		]
		for row in fallback:
			entries.append({
				"id": row[0],
				"title": row[1],
				"location": row[2],
				"body": row[3],
				"intel_value": row[4],
				"unlocked": collected_lore_ids.has(row[0]),
			})
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("id", "")) < str(b.get("id", ""))
	)
	return entries


func record_flashlight_slap(peer_id: int) -> void:
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		return
	_ensure_stat_entry(peer_id, "")
	player_stats[peer_id]["slaps_used"] = int(player_stats[peer_id].get("slaps_used", 0)) + 1


@rpc("any_peer", "call_local", "reliable")
func request_panic_ping() -> void:
	if not multiplayer.is_server() or round_state != RoundState.PLAYING:
		return
	var sender_id := _resolve_sender_id()
	var player := _get_player_by_id(sender_id)
	if player == null or player.is_downed:
		return
	if float(_panic_cooldowns.get(sender_id, 0.0)) > 0.0:
		return

	_panic_cooldowns[sender_id] = PANIC_PING_COOLDOWN
	var nick := player.nickname.text.trim_prefix("[DOWNED] ")
	_ensure_stat_entry(sender_id, nick)
	player_stats[sender_id]["panic_pings_used"] = int(player_stats[sender_id].get("panic_pings_used", 0)) + 1
	emit_noise(player.global_position, PANIC_PING_NOISE_RADIUS, PANIC_PING_NOISE_PRIORITY)
	_broadcast_panic_ping.rpc(sender_id, nick, player.global_position, PANIC_PING_DURATION)


@rpc("authority", "call_local", "reliable")
func _broadcast_panic_ping(peer_id: int, nick: String, world_pos: Vector3, duration: float) -> void:
	if AudioManager != null:
		AudioManager.play_sfx_3d(&"sfx_panic_ping", world_pos, 32.0, 0.06, 1.5)
	panic_ping_received.emit(peer_id, nick, world_pos, duration)


func compute_funny_titles(
	stats_override: Dictionary = {},
	solo_override: Variant = null,
	intel_override: int = -1
) -> Array[Dictionary]:
	var stats := stats_override if not stats_override.is_empty() else player_stats
	var out: Array[Dictionary] = []
	if stats.is_empty():
		return out
	var is_solo := bool(solo_override) if solo_override != null else (stats.size() <= 1)
	var intel := intel_override if intel_override >= 0 else get_intel_count()

	if is_solo:
		var only_key: Variant = stats.keys()[0]
		var st: Dictionary = stats[only_key]
		var nick := str(st.get("nick", "KRU-04"))
		var loot_val := int(st.get("loot_value_deposited", 0))
		var heavy_cnt := int(st.get("heavy_loot_count", 0))
		var slaps := int(st.get("slaps_used", 0))
		var panics := int(st.get("panic_pings_used", 0))
		var downed := int(st.get("times_downed", 0))
		var hold_t := float(st.get("flashlight_hold_time", 0.0))

		if loot_val >= 500 or heavy_cnt >= 1:
			out.append({"title": "Karyawan Paling Menguntungkan", "nick": nick, "detail": "%d unit (%d kargo berat)" % [loot_val, heavy_cnt]})
		if intel >= 2:
			out.append({"title": "Akses Arsip Tidak Terotorisasi", "nick": nick, "detail": "%d / %d berkas terbuka" % [intel, TOTAL_LORE_NOTES]})
		if slaps >= 2:
			out.append({"title": "Penyalahgunaan Peralatan", "nick": nick, "detail": "%dx benturan manual senter" % slaps})
		if panics >= 1:
			out.append({"title": "Pelanggaran Prosedur Suara", "nick": nick, "detail": "%dx sinyal darurat" % panics})
		if downed >= 1:
			out.append({"title": "Risiko Asuransi Tertinggi", "nick": nick, "detail": "%dx insiden medis" % downed})
		if out.is_empty() and hold_t >= 5.0:
			out.append({"title": "Monopoli Inventaris", "nick": nick, "detail": "%.0f dtk penguasaan senter" % hold_t})
		if out.is_empty():
			out.append({"title": "Evaluasi Shift Standar", "nick": nick, "detail": "durasi operasi %.0f dtk" % round_time})
		if out.size() > 2:
			out.resize(2)
		return out

	var best_hold := -1.0
	var best_hold_nick := ""
	var best_loot := 0
	var best_heavy := 0
	var best_loot_nick := ""
	var best_down := 0
	var best_down_nick := ""
	var best_panic := 0
	var best_panic_nick := ""

	for pid_var in stats.keys():
		var st: Dictionary = stats[pid_var]
		var nick := str(st.get("nick", "Player_" + str(pid_var)))
		var hold_t := float(st.get("flashlight_hold_time", 0.0))
		var loot_val := int(st.get("loot_value_deposited", 0))
		var heavy_cnt := int(st.get("heavy_loot_count", 0))
		var downed := int(st.get("times_downed", 0))
		var panics := int(st.get("panic_pings_used", 0))

		if hold_t > best_hold and hold_t > 0.0:
			best_hold = hold_t
			best_hold_nick = nick
		if loot_val > best_loot or (loot_val == best_loot and heavy_cnt > best_heavy and loot_val > 0):
			best_loot = loot_val
			best_heavy = heavy_cnt
			best_loot_nick = nick
		if downed > best_down:
			best_down = downed
			best_down_nick = nick
		if panics > best_panic:
			best_panic = panics
			best_panic_nick = nick

	if not best_hold_nick.is_empty():
		out.append({"title": "Monopoli Inventaris", "nick": best_hold_nick, "detail": "%.0f dtk penguasaan senter" % best_hold})
	if not best_loot_nick.is_empty():
		out.append({"title": "Karyawan Paling Menguntungkan", "nick": best_loot_nick, "detail": "+%d unit (%d kargo berat)" % [best_loot, best_heavy]})
	if not best_down_nick.is_empty():
		out.append({"title": "Risiko Asuransi Tertinggi", "nick": best_down_nick, "detail": "%dx insiden medis" % best_down})
	if not best_panic_nick.is_empty():
		out.append({"title": "Pelanggaran Prosedur Suara", "nick": best_panic_nick, "detail": "%dx sinyal darurat" % best_panic})
	if out.is_empty():
		out.append({"title": "Kepatuhan Operasional Standar", "nick": "Unit 04", "detail": "tanpa deviasi tercatat"})
	return out


@rpc("any_peer", "call_local", "reliable")
func request_extract() -> void:
	if not multiplayer.is_server() or round_state != RoundState.PLAYING:
		return
	var sender_id := _resolve_sender_id()
	var player := _get_player_by_id(sender_id)
	var btn := get_node_or_null("/root/Level/Environment/FacilityMap/Markers/Interactables/ExtractButton") as Node3D
	if player == null or btn == null or player.is_downed:
		return
	if player.global_position.distance_to(btn.global_position) > INTERACT_MAX_DISTANCE:
		return
	if current_score < quota_score:
		return
	if not are_all_alive_players_in_safe_zone():
		return

	_accumulate_cumulative_stats()
	last_shift_credits_earned = SHIFT_COMPLETION_BASE_CREDITS + maxi(0, current_score - quota_score)
	team_credits += last_shift_credits_earned
	round_state = RoundState.VICTORY
	_broadcast_meta_state()
	_broadcast_round_state()


func _accumulate_cumulative_stats() -> void:
	for pid_var in player_stats.keys():
		var src: Dictionary = player_stats[pid_var]
		if not cumulative_stats.has(pid_var):
			cumulative_stats[pid_var] = src.duplicate(true)
			continue
		var dst: Dictionary = cumulative_stats[pid_var]
		dst["nick"] = src.get("nick", dst.get("nick", ""))
		dst["loot_value_deposited"] = int(dst.get("loot_value_deposited", 0)) + int(src.get("loot_value_deposited", 0))
		dst["heavy_loot_count"] = int(dst.get("heavy_loot_count", 0)) + int(src.get("heavy_loot_count", 0))
		dst["flashlight_hold_time"] = float(dst.get("flashlight_hold_time", 0.0)) + float(src.get("flashlight_hold_time", 0.0))
		dst["times_downed"] = int(dst.get("times_downed", 0)) + int(src.get("times_downed", 0))
		dst["panic_pings_used"] = int(dst.get("panic_pings_used", 0)) + int(src.get("panic_pings_used", 0))
		dst["slaps_used"] = int(dst.get("slaps_used", 0)) + int(src.get("slaps_used", 0))


func _broadcast_meta_state() -> void:
	if multiplayer.has_multiplayer_peer():
		_sync_meta_state.rpc(current_shift, team_credits, last_shift_credits_earned, upgrades.duplicate(true), flare_count, cumulative_stats.duplicate(true))


@rpc("authority", "call_local", "reliable")
func _sync_meta_state(
	shift: int,
	credits: int,
	earned: int,
	new_upgrades: Dictionary,
	flares: int,
	new_cum_stats: Dictionary
) -> void:
	current_shift = shift
	team_credits = credits
	last_shift_credits_earned = earned
	upgrades = new_upgrades.duplicate(true)
	flare_count = flares
	cumulative_stats = new_cum_stats.duplicate(true)
	meta_state_changed.emit(current_shift, team_credits, last_shift_credits_earned, upgrades, flare_count)


@rpc("any_peer", "call_local", "reliable")
func request_retry_round() -> void:
	if not multiplayer.is_server():
		return
	if _resolve_sender_id() != 1:
		return
	start_new_round()


func _spawn_or_reset_enemy() -> void:
	var enemy_container := get_node_or_null("/root/Level/Environment/EnemyContainer")
	if enemy_container == null:
		return
	var speed_idx := clampi(current_shift - 1, 0, SHIFT_STALKER_SPEED_MULTS.size() - 1)
	var stalker_speed_mult := SHIFT_STALKER_SPEED_MULTS[speed_idx]
	var stalker := enemy_container.get_node_or_null("ShyStalker") as ShyStalker
	var spawn_pos := _get_farthest_waypoint_from_elevator()
	if stalker == null:
		stalker = ENEMY_SCENE.instantiate() as ShyStalker
		stalker.name = "ShyStalker"
		stalker.position = spawn_pos
		enemy_container.add_child(stalker, true)
	stalker.reset_for_new_round(spawn_pos, stalker_speed_mult, current_shift == 1)

	var gremlin := enemy_container.get_node_or_null("Gremlin") as Gremlin
	if current_shift >= 2:
		var g_spawn := Vector3(-24.0, 0.1, 6.0)
		var wp_gen := get_node_or_null("/root/Level/Environment/FacilityMap/Markers/EnemyPatrolWaypoints/WP_Generator_N") as Marker3D
		if wp_gen != null:
			g_spawn = wp_gen.global_position if wp_gen.is_inside_tree() else wp_gen.position
		if gremlin == null:
			gremlin = GREMLIN_SCENE.instantiate() as Gremlin
			gremlin.name = "Gremlin"
			gremlin.position = g_spawn
			enemy_container.add_child(gremlin, true)
		gremlin.reset_for_new_shift(g_spawn)
	elif gremlin != null:
		gremlin.drop_stolen_item(false)
		enemy_container.remove_child(gremlin)
		gremlin.queue_free()


func _get_farthest_waypoint_from_elevator() -> Vector3:
	var wp_root := get_node_or_null("/root/Level/Environment/FacilityMap/Markers/EnemyPatrolWaypoints")
	var best_pos := Vector3(0.0, 0.1, -16.0)
	if wp_root == null:
		return best_pos
	var best_dist := -1.0
	for child in wp_root.get_children():
		if child is Marker3D:
			var m := child as Marker3D
			var pos := m.global_position if m.is_inside_tree() else m.position
			var d := pos.distance_to(ELEVATOR_ORIGIN)
			if d > best_dist:
				best_dist = d
				best_pos = pos
	return best_pos


func trigger_game_over() -> void:
	if not multiplayer.is_server() or round_state != RoundState.PLAYING:
		return
	_active_revives.clear()
	round_state = RoundState.GAME_OVER
	_broadcast_round_state()


func handle_player_hit_by_enemy(peer_id: int) -> void:
	if not multiplayer.is_server() or round_state != RoundState.PLAYING:
		return
	var player := _get_player_by_id(peer_id)
	if player == null or player.is_downed:
		return
	if is_position_in_safe_zone(player.global_position):
		return

	_ensure_stat_entry(peer_id, player.nickname.text)
	player_stats[peer_id]["times_downed"] = int(player_stats[peer_id]["times_downed"]) + 1
	if _is_peer_connected(peer_id):
		_notify_damage_flash.rpc_id(peer_id)
	_play_jumpscare_sfx.rpc(peer_id, player.global_position)

	if Network.is_solo_mode:
		if not player.solo_injured:
			player.sync_solo_injured.rpc(true)
			var stalker := get_node_or_null("/root/Level/Environment/EnemyContainer/ShyStalker") as ShyStalker
			if stalker != null:
				stalker.force_retreat_from(player.global_position, 3.5)
			return
		_notify_jumpscare.rpc(peer_id)
		trigger_game_over()
		return

	_active_revives.erase(peer_id)
	if _is_peer_connected(peer_id):
		player.sync_revive_progress.rpc_id(peer_id, 0, 0.0)

	var fl := get_node_or_null("/root/Level/Environment/ItemContainer/SharedFlashlight") as SharedFlashlight
	if fl != null:
		fl.force_drop_from_peer(peer_id, player.global_position)
	force_drop_loot_from_peer(peer_id, player.global_position)
	release_player_from_lockers(peer_id)
	player.sync_carry_state.rpc("", 0, false)
	player.sync_downed_state.rpc(true)
	check_all_players_downed()


@rpc("authority", "call_local", "reliable")
func _notify_damage_flash() -> void:
	damage_flash_requested.emit()


@rpc("authority", "call_local", "reliable")
func _notify_jumpscare(victim_peer_id: int) -> void:
	jumpscare_requested.emit(victim_peer_id)


@rpc("authority", "call_local", "reliable")
func _play_jumpscare_sfx(victim_id: int, hit_pos: Vector3) -> void:
	if AudioManager == null:
		return
	if multiplayer.has_multiplayer_peer() and multiplayer.get_unique_id() == victim_id:
		AudioManager.play_sfx_2d(&"sfx_stalker_jumpscare", 0.03, 0.0)
	else:
		AudioManager.play_sfx_3d(&"sfx_stalker_jumpscare", hit_pos, 26.0, 0.05, 0.0)


@rpc("any_peer", "call_local", "reliable")
func request_set_reviving(target_peer_id: int) -> void:
	if not multiplayer.is_server():
		return
	var reviver_id := _resolve_sender_id()
	if target_peer_id <= 0 or target_peer_id == reviver_id or round_state != RoundState.PLAYING:
		if _active_revives.has(reviver_id):
			_active_revives.erase(reviver_id)
			var old_reviver := _get_player_by_id(reviver_id)
			if old_reviver != null and _is_peer_connected(reviver_id):
				old_reviver.sync_revive_progress.rpc_id(reviver_id, 0, 0.0)
		return

	var reviver := _get_player_by_id(reviver_id)
	var target := _get_player_by_id(target_peer_id)
	if reviver == null or target == null or reviver.is_downed or not target.is_downed:
		_active_revives.erase(reviver_id)
		return
	if reviver.global_position.distance_to(target.global_position) > REVIVE_MAX_DISTANCE:
		_active_revives.erase(reviver_id)
		return

	var existing: Dictionary = _active_revives.get(reviver_id, {})
	if int(existing.get("target_id", 0)) != target_peer_id:
		_active_revives[reviver_id] = {"target_id": target_peer_id, "progress": 0.0}
		if _is_peer_connected(reviver_id):
			reviver.sync_revive_progress.rpc_id(reviver_id, target_peer_id, 0.0)


func _process_revives(delta: float) -> void:
	if _active_revives.is_empty():
		return
	var finished_targets: Array[int] = []
	var to_erase: Array[int] = []

	for reviver_id_var in _active_revives.keys():
		var reviver_id := int(reviver_id_var)
		var entry: Dictionary = _active_revives[reviver_id]
		var target_id := int(entry.get("target_id", 0))
		var reviver := _get_player_by_id(reviver_id)
		var target := _get_player_by_id(target_id)
		if (
			reviver == null
			or target == null
			or reviver.is_downed
			or not target.is_downed
			or reviver.global_position.distance_to(target.global_position) > REVIVE_MAX_DISTANCE
		):
			to_erase.append(reviver_id)
			if reviver != null and _is_peer_connected(reviver_id):
				reviver.sync_revive_progress.rpc_id(reviver_id, 0, 0.0)
			continue

		var prog := float(entry.get("progress", 0.0)) + delta
		entry["progress"] = prog
		_active_revives[reviver_id] = entry
		if _is_peer_connected(reviver_id):
			reviver.sync_revive_progress.rpc_id(reviver_id, target_id, clampf(prog / REVIVE_DURATION, 0.0, 1.0))
		if prog >= REVIVE_DURATION and not finished_targets.has(target_id):
			finished_targets.append(target_id)

	for reviver_id in to_erase:
		_active_revives.erase(reviver_id)

	for target_id in finished_targets:
		var target := _get_player_by_id(target_id)
		if target != null:
			target.sync_downed_state.rpc(false)
		for reviver_id_var in _active_revives.keys():
			var r_id := int(reviver_id_var)
			var entry: Dictionary = _active_revives[r_id]
			if int(entry.get("target_id", 0)) == target_id:
				_active_revives.erase(r_id)
				var reviver := _get_player_by_id(r_id)
				if reviver != null and _is_peer_connected(r_id):
					reviver.sync_revive_progress.rpc_id(r_id, 0, 0.0)


func check_all_players_downed() -> void:
	if not multiplayer.has_multiplayer_peer() or not multiplayer.is_server():
		return
	if round_state != RoundState.PLAYING:
		return
	var players_container := get_node_or_null("/root/Level/PlayersContainer")
	if players_container == null:
		return
	var total_count := 0
	var alive_count := 0
	for child in players_container.get_children():
		var p := child as Character
		if p == null:
			continue
		total_count += 1
		if not p.is_downed:
			alive_count += 1
	if total_count > 0 and alive_count == 0:
		trigger_game_over()


func is_position_in_safe_zone(pos: Vector3) -> bool:
	return absf(pos.x) <= 3.9 and pos.z >= 12.05 and pos.z <= 17.95


func get_carried_loot(peer_id: int) -> LootItem:
	var item_container := get_node_or_null("/root/Level/Environment/ItemContainer")
	if item_container == null:
		return null
	for child in item_container.get_children():
		if child is LootItem and (child as LootItem).carrier_peer_id == peer_id:
			return child as LootItem
	return null


func force_drop_loot_from_peer(peer_id: int, drop_pos: Vector3 = Vector3.INF) -> void:
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		return
	var loot := get_carried_loot(peer_id)
	if loot == null:
		return
	var final_pos := drop_pos
	if final_pos == Vector3.INF:
		var player := _get_player_by_id(peer_id)
		final_pos = player.global_position if player != null else Vector3(0.0, 0.2, 14.0)
	loot.force_drop(final_pos)


func are_all_alive_players_in_safe_zone() -> bool:
	var players_container := get_node_or_null("/root/Level/PlayersContainer")
	if players_container == null:
		return false
	var alive_count := 0
	for child in players_container.get_children():
		var p := child as Character
		if p == null or p.is_downed:
			continue
		alive_count += 1
		if not is_position_in_safe_zone(p.global_position):
			return false
	return alive_count > 0


func reset_to_lobby() -> void:
	round_state = RoundState.LOBBY
	current_shift = 1
	team_credits = 0
	last_shift_credits_earned = 0
	upgrades = {
		"lithium_battery": false,
		"silent_boots": false,
		"loot_radar": false,
	}
	flare_count = 0
	cumulative_stats.clear()
	current_score = 0
	round_time = 0.0
	collected_lore_ids.clear()
	_active_revives.clear()
	_panic_cooldowns.clear()
	_reset_facility_interactables()
	var director := get_node_or_null("/root/Level/HorrorDirector") as HorrorDirector
	if director != null:
		director.reset_for_new_round(1)
	var lore_root := get_node_or_null("/root/Level/Environment/FacilityMap/Markers/LoreNotes")
	if lore_root != null:
		for child in lore_root.get_children():
			if child is LoreNote:
				(child as LoreNote).set_collected(false)


func get_locker_by_id(locker_id: String) -> HidingLocker:
	if locker_id.is_empty():
		return null
	var lockers_root := get_node_or_null("/root/Level/Environment/FacilityMap/Markers/Interactables/Lockers")
	if lockers_root == null:
		return null
	for child in lockers_root.get_children():
		if child is HidingLocker and (child as HidingLocker).locker_id == locker_id:
			return child as HidingLocker
	return null


func release_player_from_lockers(peer_id: int) -> void:
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		return
	var lockers_root := get_node_or_null("/root/Level/Environment/FacilityMap/Markers/Interactables/Lockers")
	if lockers_root == null:
		return
	for child in lockers_root.get_children():
		if child is HidingLocker:
			(child as HidingLocker).force_release_peer(peer_id, false)


func _reset_facility_interactables() -> void:
	var interactables := get_node_or_null("/root/Level/Environment/FacilityMap/Markers/Interactables")
	if interactables == null:
		return
	var doors_root := interactables.get_node_or_null("Doors")
	if doors_root != null:
		for child in doors_root.get_children():
			if child is FacilityDoor:
				(child as FacilityDoor).reset_for_new_round()
	var lockers_root := interactables.get_node_or_null("Lockers")
	if lockers_root != null:
		for child in lockers_root.get_children():
			if child is HidingLocker:
				(child as HidingLocker).reset_for_new_round()
	var breaker := interactables.get_node_or_null("PowerBreaker") as PowerBreaker
	if breaker != null:
		breaker.reset_for_new_round()


func _sync_facility_interactables_to_peer(peer_id: int) -> void:
	if not _is_peer_connected(peer_id):
		return
	var interactables := get_node_or_null("/root/Level/Environment/FacilityMap/Markers/Interactables")
	if interactables == null:
		return
	var doors_root := interactables.get_node_or_null("Doors")
	if doors_root != null:
		for child in doors_root.get_children():
			if child is FacilityDoor:
				(child as FacilityDoor).sync_to_peer(peer_id)
	var lockers_root := interactables.get_node_or_null("Lockers")
	if lockers_root != null:
		for child in lockers_root.get_children():
			if child is HidingLocker:
				(child as HidingLocker).sync_to_peer(peer_id)
	var breaker := interactables.get_node_or_null("PowerBreaker") as PowerBreaker
	if breaker != null:
		breaker.sync_to_peer(peer_id)


func is_round_ended() -> bool:
	return round_state == RoundState.VICTORY or round_state == RoundState.GAME_OVER


func _broadcast_round_state() -> void:
	_sync_round_state.rpc(round_state, current_score, quota_score, round_time, player_stats)


@rpc("authority", "call_local", "reliable")
func _sync_round_state(
	new_state: int,
	new_score: int,
	new_quota: int,
	new_time: float,
	new_stats: Dictionary
) -> void:
	var prev_state := round_state
	var prev_score := current_score
	var was_quota_met := prev_score >= quota_score

	round_state = new_state
	current_score = new_score
	quota_score = new_quota
	round_time = new_time
	player_stats = new_stats.duplicate(true)
	_update_extract_button_visual()

	if AudioManager != null:
		if new_state == RoundState.PLAYING:
			if prev_state != RoundState.PLAYING:
				AudioManager.play_bgm(&"bgm_facility", 0.8)
			if new_score > prev_score:
				var deposit_box := get_node_or_null("/root/Level/Environment/FacilityMap/Markers/Interactables/LootDepositBox") as Node3D
				if deposit_box != null:
					AudioManager.play_sfx_3d(&"sfx_loot_deposit", deposit_box.global_position, 24.0, 0.04, 0.0)
				else:
					AudioManager.play_sfx_2d(&"sfx_loot_deposit", 0.04, 0.0)
				if not was_quota_met and new_score >= new_quota:
					AudioManager.play_sfx_2d(&"sfx_elevator_ding", 0.02, -1.5)
		elif new_state == RoundState.VICTORY and prev_state != RoundState.VICTORY:
			AudioManager.stop_bgm(0.6)
			AudioManager.play_sfx_2d(&"sfx_victory", 0.0, 0.0)
		elif new_state == RoundState.GAME_OVER and prev_state != RoundState.GAME_OVER:
			AudioManager.stop_bgm(0.4)
			if not Network.is_solo_mode or DisplayServer.get_name() == "headless":
				AudioManager.play_sfx_2d(&"sfx_gameover", 0.0, 0.0)

	round_state_changed.emit(round_state, current_score, quota_score, round_time)


func _update_extract_button_visual() -> void:
	var btn := get_node_or_null("/root/Level/Environment/FacilityMap/Markers/Interactables/ExtractButton")
	if btn == null:
		return
	var mesh := btn.get_node_or_null("Mesh") as MeshInstance3D
	var indicator := btn.get_node_or_null("StatusIndicator") as MeshInstance3D
	var lbl := btn.get_node_or_null("Label") as Label3D
	var is_ready := current_score >= quota_score
	var mat := StandardMaterial3D.new()
	if is_ready:
		mat.albedo_color = Color(0.18, 0.9, 0.32, 1.0)
		mat.emission_enabled = true
		mat.emission = Color(0.18, 0.9, 0.32, 1.0)
		mat.emission_energy_multiplier = 1.0
	else:
		mat.albedo_color = Color(0.78, 0.2, 0.16, 1.0)
		mat.emission_enabled = true
		mat.emission = Color(0.75, 0.18, 0.14, 1.0)
		mat.emission_energy_multiplier = 0.7
	if mesh != null:
		mesh.material_override = mat
	if indicator != null:
		indicator.material_override = mat
	if lbl != null:
		lbl.text = "EXTRACT [SIAP]" if is_ready else "EXTRACT"
		lbl.modulate = Color(0.55, 1.0, 0.65, 1.0) if is_ready else Color(1.0, 0.72, 0.68, 1.0)


func _ensure_stat_entry(peer_id: int, nick: String) -> void:
	if player_stats.has(peer_id):
		if not nick.is_empty():
			player_stats[peer_id]["nick"] = nick
		return
	player_stats[peer_id] = {
		"nick": nick if not nick.is_empty() else ("Player_" + str(peer_id)),
		"loot_value_deposited": 0,
		"heavy_loot_count": 0,
		"flashlight_hold_time": 0.0,
		"times_downed": 0,
		"panic_pings_used": 0,
		"slaps_used": 0,
	}


func _resolve_sender_id() -> int:
	var sender := multiplayer.get_remote_sender_id()
	if sender == 0 and multiplayer.is_server():
		return multiplayer.get_unique_id()
	return sender


func _is_peer_connected(peer_id: int) -> bool:
	if not multiplayer.has_multiplayer_peer():
		return false
	return peer_id == multiplayer.get_unique_id() or multiplayer.get_peers().has(peer_id)


func _get_player_by_id(peer_id: int) -> Character:
	var players_container := get_node_or_null("/root/Level/PlayersContainer")
	if players_container == null:
		return null
	return players_container.get_node_or_null(str(peer_id)) as Character
