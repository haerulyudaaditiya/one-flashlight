class_name FacilityMapCanvas
extends Control

const WORLD_MIN_X: float = -26.0
const WORLD_MAX_X: float = 26.0
const WORLD_MIN_Z: float = -36.0
const WORLD_MAX_Z: float = 20.0
const WORLD_MAX_Z_B05: float = 52.0

const LIFT_POS := Vector3(0.0, 0.0, 14.8)
const BREAKER_POS := Vector3(-23.6, 1.45, 2.0)
const CHARGING_POS := Vector3(-16.5, 0.6, 6.5)
const TX_TERMINAL_POS := Vector3(-8.8, 0.85, -4.8)

const DOOR_MARKERS: Array[Dictionary] = [
	{"id": "door_security", "pos": Vector2(-6.0, 2.0), "horizontal": true, "tag": "K"},
	{"id": "door_generator_hub", "pos": Vector2(-10.0, 6.0), "horizontal": false, "tag": ""},
	{"id": "door_generator_sec", "pos": Vector2(-10.0, -2.0), "horizontal": false, "tag": "K"},
	{"id": "door_generator_decon", "pos": Vector2(-17.0, -6.0), "horizontal": true, "tag": "K"},
	{"id": "door_arsip_hub", "pos": Vector2(10.0, 6.0), "horizontal": false, "tag": ""},
	{"id": "door_arsip_gudang", "pos": Vector2(17.0, -6.0), "horizontal": true, "tag": ""},
	{"id": "door_shortcut_gudang", "pos": Vector2(6.0, 2.0), "horizontal": true, "tag": "G"},
	{"id": "door_lab_b04", "pos": Vector2(0.0, -20.0), "horizontal": true, "tag": "A"},
	{"id": "door_lab_b04_west", "pos": Vector2(-8.0, -20.0), "horizontal": true, "tag": "A"},
	{"id": "door_spine_decon", "pos": Vector2(-2.0, -13.0), "horizontal": false, "tag": "K"},
	{"id": "door_escape_b05", "pos": Vector2(0.0, 17.6), "horizontal": true, "tag": ""},
]

const B05_SEGMENTS: Array[Vector4] = [
	Vector4(0.0, 21.8, 3.6, 8.4),
	Vector4(0.0, 29.0, 3.6, 6.0),
	Vector4(1.8, 37.0, 6.4, 10.0),
	Vector4(0.0, 45.8, 4.0, 7.6),
]

const STORY_FILE_POINTS: Array[Dictionary] = [
	{"id": "file_server_log", "pos": Vector3(17.5, 0.95, 2.5), "color": Color(0.24, 0.86, 1.0, 1.0)},
	{"id": "file_director_mandate", "pos": Vector3(-14.0, 0.95, -13.5), "color": Color(1.0, 0.76, 0.24, 1.0)},
	{"id": "file_bio_09", "pos": Vector3(0.0, 0.95, -28.5), "color": Color(0.22, 0.96, 0.78, 1.0)},
]

const L1_ROOMS: Array[Dictionary] = [
	{
		"rect": Vector4(-17.0, 2.0, 14.0, 16.0),
		"label": "GENERATOR",
		"room_key": "B-04 // RUANG GENERATOR",
		"fill": Color(0.09, 0.092, 0.096, 0.90),
		"border": Color(0.46, 0.45, 0.43, 0.80),
	},
	{
		"rect": Vector4(-6.0, -2.0, 8.0, 8.0),
		"label": "POS KEAMANAN",
		"room_key": "B-04 // POS KEAMANAN",
		"fill": Color(0.095, 0.098, 0.102, 0.90),
		"border": Color(0.46, 0.47, 0.49, 0.80),
	},
	{
		"rect": Vector4(17.0, 2.0, 14.0, 16.0),
		"label": "ARSIP",
		"room_key": "B-04 // RUANG ARSIP",
		"fill": Color(0.09, 0.092, 0.094, 0.90),
		"border": Color(0.45, 0.45, 0.44, 0.78),
	},
	{
		"rect": Vector4(6.0, -2.0, 8.0, 8.0),
		"label": "SERVIS",
		"room_key": "B-04 // LORONG SERVIS",
		"fill": Color(0.082, 0.084, 0.088, 0.90),
		"border": Color(0.42, 0.42, 0.43, 0.76),
	},
	{
		"rect": Vector4(13.0, -13.0, 22.0, 14.0),
		"label": "GUDANG",
		"room_key": "B-04 // GUDANG LOGISTIK",
		"fill": Color(0.088, 0.090, 0.093, 0.90),
		"border": Color(0.45, 0.45, 0.45, 0.78),
	},
	{
		"rect": Vector4(-13.0, -13.0, 22.0, 14.0),
		"label": "DEKONTAMINASI",
		"room_key": "B-04 // DEKONTAMINASI",
		"fill": Color(0.088, 0.094, 0.092, 0.90),
		"border": Color(0.44, 0.47, 0.46, 0.78),
	},
	{
		"rect": Vector4(0.0, -9.0, 4.0, 22.0),
		"label": "",
		"room_key": "B-04 // KORIDOR UTAMA",
		"fill": Color(0.072, 0.074, 0.078, 0.90),
		"border": Color(0.40, 0.41, 0.43, 0.74),
	},
	{
		"rect": Vector4(0.0, 7.0, 20.0, 10.0),
		"label": "LOBI LIFT",
		"room_key": "B-04 // LOBI LIFT",
		"fill": Color(0.092, 0.094, 0.098, 0.90),
		"border": Color(0.47, 0.48, 0.50, 0.82),
	},
	{
		"rect": Vector4(0.0, 14.8, 7.2, 5.6),
		"label": "LIFT AMAN",
		"room_key": "B-04 // LIFT AMAN",
		"fill": Color(0.10, 0.12, 0.105, 0.94),
		"border": Color(0.50, 0.58, 0.50, 0.88),
	},
]

const TUNGSTEN_ACCENT := Color(0.788, 0.643, 0.388, 1.0)
const COLOR_DOOR_OPEN := Color(0.32, 0.78, 0.44, 0.95)
const COLOR_DOOR_LOCKED := Color(0.84, 0.28, 0.24, 0.96)

var _player_pos: Vector3 = LIFT_POS
var _player_forward: Vector3 = Vector3(0.0, 0.0, -1.0)
var _breaker_active: bool = false
var _current_act: int = 1
var _collected_story_ids: Array[String] = []
var _evac_active: bool = false
var _tx_active: bool = false
var _tx_complete: bool = false
var _shortcut_unlocked: bool = false
var _quarantine_unlocked: bool = false
var _escape_b05_active: bool = false
var _doors_state: Dictionary = {}
var _visited_rooms: Dictionary = {}
var _log_03_read: bool = false
var _security_unlocked: bool = false
var _has_override: bool = false
var _evidence_count: int = 0
var _pulse_time: float = 0.0


static func resolve_room_name(world_pos: Vector3) -> String:
	var x := world_pos.x
	var z := world_pos.z
	if z > 17.6:
		return "B-05 // TEROWONGAN PELARIAN"
	if absf(x) <= 3.7 and z >= 12.0:
		return "B-04 // LIFT AMAN"
	if z < -20.0:
		return "B-04 // ZONA KARANTINA"
	if z >= 2.0 and z <= 12.0 and absf(x) <= 10.0:
		return "B-04 // LOBI LIFT"
	if x < -10.0 and z >= -6.0 and z <= 10.0:
		return "B-04 // RUANG GENERATOR"
	if x > 10.0 and z >= -6.0 and z <= 10.0:
		return "B-04 // RUANG ARSIP"
	if x >= -10.0 and x < -2.0 and z >= -6.0 and z < 2.0:
		return "B-04 // POS KEAMANAN"
	if x > 2.0 and x <= 10.0 and z >= -6.0 and z < 2.0:
		return "B-04 // LORONG SERVIS"
	if x < -2.0 and z >= -20.0 and z < -6.0:
		return "B-04 // DEKONTAMINASI"
	if x > 2.0 and z >= -20.0 and z < -6.0:
		return "B-04 // GUDANG LOGISTIK"
	return "B-04 // KORIDOR UTAMA"


func get_effective_world_max_z() -> float:
	return WORLD_MAX_Z_B05 if _escape_b05_active else WORLD_MAX_Z


func reset_visited_rooms() -> void:
	_visited_rooms.clear()


func update_map_state(
	player_pos: Vector3,
	player_forward: Vector3,
	breaker_active: bool,
	current_act: int = 1,
	collected_story_ids: Array[String] = [],
	evac_active: bool = false,
	tx_active: bool = false,
	tx_complete: bool = false,
	shortcut_unlocked: bool = false,
	quarantine_unlocked: bool = false,
	escape_b05_active: bool = false,
	doors_state: Dictionary = {},
	log_03_read: bool = false,
	security_unlocked: bool = false,
	has_override: bool = false,
	evidence_count: int = 0
) -> void:
	_player_pos = player_pos
	_player_forward = player_forward
	_breaker_active = breaker_active
	_current_act = current_act
	_collected_story_ids = collected_story_ids.duplicate()
	_evac_active = evac_active
	_tx_active = tx_active
	_tx_complete = tx_complete
	_shortcut_unlocked = shortcut_unlocked
	_quarantine_unlocked = quarantine_unlocked
	_escape_b05_active = escape_b05_active
	_doors_state = doors_state.duplicate(true)
	_log_03_read = log_03_read
	_security_unlocked = security_unlocked
	_has_override = has_override
	_evidence_count = evidence_count
	var room_key := resolve_room_name(player_pos)
	_visited_rooms[room_key] = true
	if is_visible_in_tree():
		queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_pulse_time += delta
	queue_redraw()


func _get_active_target_rooms() -> Array[String]:
	var targets: Array[String] = []
	if _escape_b05_active:
		return targets
	if _evac_active:
		targets.append("LIFT AMAN")
		if _evidence_count >= 1 and _security_unlocked and not _tx_complete:
			targets.append("POS KEAMANAN")
		return targets
	if not _breaker_active:
		targets.append("GENERATOR")
	elif not _security_unlocked:
		if _log_03_read:
			targets.append("POS KEAMANAN")
		else:
			targets.append("ARSIP")
			targets.append("GUDANG")
	elif not _quarantine_unlocked:
		targets.append("DEKONTAMINASI")
	elif not _has_override:
		targets.append("KARANTINA")
	return targets


func _world_to_canvas(x: float, z: float, map_rect: Rect2, max_z: float = WORLD_MAX_Z) -> Vector2:
	var u := (x - WORLD_MIN_X) / (WORLD_MAX_X - WORLD_MIN_X)
	var v := (z - WORLD_MIN_Z) / (max_z - WORLD_MIN_Z)
	return Vector2(map_rect.position.x + u * map_rect.size.x, map_rect.position.y + v * map_rect.size.y)


func _world_box_to_rect(cx: float, cz: float, w: float, d: float, map_rect: Rect2, max_z: float = WORLD_MAX_Z) -> Rect2:
	var tl := _world_to_canvas(cx - w * 0.5, cz - d * 0.5, map_rect, max_z)
	var br := _world_to_canvas(cx + w * 0.5, cz + d * 0.5, map_rect, max_z)
	return Rect2(tl, br - tl)


func _draw() -> void:
	var pad := 14.0
	var avail := Rect2(Vector2(pad, pad), size - Vector2(pad * 2.0, pad * 2.0))
	if avail.size.x <= 10.0 or avail.size.y <= 10.0:
		return

	var max_z := get_effective_world_max_z()
	var world_w := WORLD_MAX_X - WORLD_MIN_X
	var world_h := max_z - WORLD_MIN_Z
	var scale_f := minf(avail.size.x / world_w, avail.size.y / world_h)
	var map_size := Vector2(world_w * scale_f, world_h * scale_f)
	var map_origin := avail.position + (avail.size - map_size) * 0.5
	var map_rect := Rect2(map_origin, map_size)

	# Charcoal architectural backdrop & subtle grid
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.045, 0.047, 0.050, 0.96), true)
	var grid_col := Color(0.30, 0.31, 0.33, 0.14)
	for gx in range(-24, 28, 6):
		var p1 := _world_to_canvas(float(gx), WORLD_MIN_Z, map_rect, max_z)
		var p2 := _world_to_canvas(float(gx), max_z, map_rect, max_z)
		draw_line(p1, p2, grid_col, 1.0)
	for gz in range(-36, int(max_z) + 6, 6):
		if float(gz) > max_z:
			continue
		var p1 := _world_to_canvas(WORLD_MIN_X, float(gz), map_rect, max_z)
		var p2 := _world_to_canvas(WORLD_MAX_X, float(gz), map_rect, max_z)
		draw_line(p1, p2, grid_col, 1.0)

	var font := get_theme_default_font()
	var pulse := 0.5 + 0.5 * sin(_pulse_time * 3.8)
	var target_rooms := _get_active_target_rooms()
	var hl_col := Color(TUNGSTEN_ACCENT.r, TUNGSTEN_ACCENT.g, TUNGSTEN_ACCENT.b, 0.65 + 0.35 * pulse)

	# Zone 7: Zona Karantina Subjek 09 (muted sage when unlocked, muted rust when locked)
	var q_visited := _visited_rooms.has("B-04 // ZONA KARANTINA")
	var q_fill := Color(0.11, 0.16, 0.13, 0.93) if _quarantine_unlocked else Color(0.12, 0.085, 0.082, 0.90)
	if q_visited and not _quarantine_unlocked:
		q_fill = Color(0.15, 0.11, 0.105, 0.92)
	var q_border := (
		Color(0.48, 0.62, 0.54, 0.72 + 0.22 * pulse) if _quarantine_unlocked else Color(0.58, 0.32, 0.28, 0.85)
	)
	var q_is_target := target_rooms.has("KARANTINA")
	var q_rect := _world_box_to_rect(0.0, -27.0, 24.0, 14.0, map_rect, max_z)
	draw_rect(q_rect, q_fill, true)
	draw_rect(q_rect, hl_col if q_is_target else q_border, false, 2.2 if q_is_target else 1.2)

	# Breached isolation cell outline inside Quarantine
	var cell_rect := _world_box_to_rect(0.0, -27.5, 7.2, 6.2, map_rect, max_z)
	draw_rect(cell_rect, Color(0.055, 0.06, 0.062, 0.80), true)
	draw_rect(cell_rect, Color(0.42, 0.44, 0.44, 0.62), false, 1.0)

	# Standard zones 1-6 + central spine
	for room in L1_ROOMS:
		var r4: Vector4 = room["rect"]
		var rr := _world_box_to_rect(r4.x, r4.y, r4.z, r4.w, map_rect, max_z)
		var lbl := str(room["label"])
		var rkey := str(room.get("room_key", ""))
		var fill_col: Color = room["fill"]
		if not rkey.is_empty() and _visited_rooms.has(rkey):
			fill_col = fill_col.lightened(0.08)
		draw_rect(rr, fill_col, true)
		var is_target := not lbl.is_empty() and target_rooms.has(lbl)
		draw_rect(rr, hl_col if is_target else room["border"], false, 2.2 if is_target else 1.0)
		if not lbl.is_empty() and font != null:
			var fsz := 8 if _escape_b05_active else 9
			var tw := font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
			draw_string(
				font,
				Vector2(rr.get_center().x - tw * 0.5, rr.get_center().y + 3.0),
				lbl,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				fsz,
				hl_col if is_target else Color(0.76, 0.75, 0.72, 0.88)
			)

	if font != null:
		var q_txt := "KARANTINA [TERBUKA]" if _quarantine_unlocked else "KARANTINA [TERKUNCI]"
		var qfsz := 8 if _escape_b05_active else 9
		var qtw := font.get_string_size(q_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, qfsz).x
		var q_col := Color(0.58, 0.72, 0.62, 0.92) if _quarantine_unlocked else Color(0.74, 0.46, 0.42, 0.92)
		if q_is_target:
			q_col = hl_col
		draw_string(
			font,
			Vector2(q_rect.get_center().x - qtw * 0.5, q_rect.position.y + 13.0),
			q_txt,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			qfsz,
			q_col
		)

	# Escape Tunnel B-05 corridor when betrayal/escape is active
	if _escape_b05_active:
		var b05_fill := Color(0.11, 0.13, 0.12, 0.94)
		for seg in B05_SEGMENTS:
			var sr := _world_box_to_rect(seg.x, seg.y, seg.z, seg.w, map_rect, max_z)
			draw_rect(sr, b05_fill, true)
			draw_rect(sr, hl_col, false, 1.8)
		var exit_pt := _world_to_canvas(0.0, 48.0, map_rect, max_z)
		draw_circle(exit_pt, 5.0 + pulse * 2.5, Color(0.32, 0.92, 0.54, 0.28 + 0.22 * pulse))
		draw_circle(exit_pt, 3.2, Color(0.32, 0.92, 0.54, 0.96))
		if font != null:
			var esc_txt := "KELUAR B-05"
			var ew := font.get_string_size(esc_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
			draw_string(font, exit_pt + Vector2(-ew * 0.5, 13.0), esc_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, hl_col)

	# Security observation glass window (between Pos Keamanan & Spine)
	var win_top := _world_to_canvas(-2.0, -4.5, map_rect, max_z)
	var win_bot := _world_to_canvas(-2.0, 0.5, map_rect, max_z)
	draw_line(win_top, win_bot, Color(0.62, 0.66, 0.68, 0.80), 2.0)

	# Draw all 11 facility doors with lock status color & 1-letter lock tag
	for dm in DOOR_MARKERS:
		var did := str(dm["id"])
		var dpos: Vector2 = dm["pos"]
		var horiz := bool(dm["horizontal"])
		var tag := str(dm["tag"])
		var is_locked := _resolve_door_locked(did)
		if _doors_state.has(did):
			var dinfo: Dictionary = _doors_state[did]
			is_locked = bool(dinfo.get("locked", is_locked))
			if dinfo.has("tag"):
				tag = str(dinfo["tag"])
		elif (did == "door_generator_decon" or did == "door_spine_decon") and not _breaker_active:
			tag = "L"
		var d_pt := _world_to_canvas(dpos.x, dpos.y, map_rect, max_z)
		var d_size := Vector2(10.0, 4.0) if horiz else Vector2(4.0, 10.0)
		var d_col := COLOR_DOOR_LOCKED if is_locked else COLOR_DOOR_OPEN
		draw_rect(Rect2(d_pt - d_size * 0.5, d_size), d_col, true)
		if is_locked and not tag.is_empty() and font != null:
			var t_off := Vector2(7.0, 3.0) if not horiz else Vector2(-3.0, -5.0)
			draw_string(font, d_pt + t_off, tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.95, 0.72, 0.66, 0.96))

	# Charging station marker (inside Generator Room)
	var chg_pt := _world_to_canvas(CHARGING_POS.x, CHARGING_POS.z, map_rect, max_z)
	draw_circle(chg_pt, 3.2, Color(0.56, 0.64, 0.66, 0.90))
	if font != null:
		draw_string(
			font, chg_pt + Vector2(5.0, 3.0), "CAS", HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color(0.66, 0.70, 0.72, 0.88)
		)

	# Power Breaker beacon (inside Generator Room)
	var brk_pt := _world_to_canvas(BREAKER_POS.x, BREAKER_POS.z, map_rect, max_z)
	if _breaker_active:
		draw_circle(brk_pt, 3.8, Color(0.46, 0.66, 0.50, 0.92))
	else:
		draw_circle(brk_pt, 5.2 + pulse * 3.0, Color(0.76, 0.60, 0.32, 0.22 + 0.22 * pulse))
		draw_circle(brk_pt, 3.5, Color(0.78, 0.62, 0.32, 0.96))
	if font != null:
		draw_string(
			font,
			brk_pt + Vector2(6.0, 3.0),
			"BREAKER",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			7,
			Color(0.82, 0.70, 0.46, 0.92) if not _breaker_active else Color(0.56, 0.72, 0.58, 0.92)
		)

	# Safe Lift dot
	var lift_pt := _world_to_canvas(LIFT_POS.x, LIFT_POS.z + 1.5, map_rect, max_z)
	if _evac_active:
		draw_circle(lift_pt, 5.8 + pulse * 3.0, Color(0.50, 0.68, 0.52, 0.20 + 0.22 * pulse))
	draw_circle(lift_pt, 3.2, Color(0.50, 0.68, 0.52, 0.92))

	# Babak 2+: uncollected StoryFile DATA beacons
	if _current_act >= 2:
		for sf in STORY_FILE_POINTS:
			var sf_id := str(sf["id"])
			if _collected_story_ids.has(sf_id):
				continue
			var sf_pos: Vector3 = sf["pos"]
			var sf_col := Color(0.76, 0.68, 0.46, 0.90)
			var sf_pt := _world_to_canvas(sf_pos.x, sf_pos.z, map_rect, max_z)
			var dsz := 4.2 + pulse * 0.9
			var diamond := PackedVector2Array(
				[
					sf_pt + Vector2(0.0, -dsz),
					sf_pt + Vector2(dsz, 0.0),
					sf_pt + Vector2(0.0, dsz),
					sf_pt + Vector2(-dsz, 0.0),
				]
			)
			draw_colored_polygon(diamond, sf_col)
			if font != null:
				draw_string(font, sf_pt + Vector2(5.0, 3.0), "DATA", HORIZONTAL_ALIGNMENT_LEFT, -1, 7, sf_col)

	# Babak 3: TransmissionTerminal TX beacon inside Pos Keamanan (active only if usable)
	if _evac_active and (_tx_complete or (_evidence_count >= 1 and _security_unlocked)):
		var tx_pt := _world_to_canvas(TX_TERMINAL_POS.x, TX_TERMINAL_POS.z, map_rect, max_z)
		var tx_col := Color(0.52, 0.68, 0.62, 0.95) if _tx_complete else Color(0.60, 0.68, 0.74, 0.95)
		if not _tx_complete:
			draw_circle(tx_pt, 5.2 + pulse * 2.4, Color(tx_col.r, tx_col.g, tx_col.b, 0.22 + 0.20 * pulse))
		draw_circle(tx_pt, 3.2, tx_col)
		if font != null:
			var tx_txt := "TX OK" if _tx_complete else ("TX..." if _tx_active else "TX")
			var tx_w := font.get_string_size(tx_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x
			draw_string(font, tx_pt + Vector2(-tx_w * 0.5, -6.0), tx_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, tx_col)

	# Local player position & muted direction arrow
	var p_pt := _world_to_canvas(_player_pos.x, _player_pos.z, map_rect, max_z)
	var fwd2 := Vector2(_player_forward.x, _player_forward.z)
	if fwd2.length_squared() < 0.001:
		fwd2 = Vector2(0.0, -1.0)
	fwd2 = fwd2.normalized()
	var side := Vector2(-fwd2.y, fwd2.x)
	var tip := p_pt + fwd2 * 10.5
	var base_l := p_pt - fwd2 * 4.2 + side * 4.8
	var base_r := p_pt - fwd2 * 4.2 - side * 4.8
	var wedge_l := p_pt + (fwd2 * 0.86 + side * 0.50).normalized() * 16.0
	var wedge_r := p_pt + (fwd2 * 0.86 - side * 0.50).normalized() * 16.0
	draw_colored_polygon(PackedVector2Array([p_pt, wedge_l, wedge_r]), Color(0.85, 0.84, 0.80, 0.12))
	draw_colored_polygon(PackedVector2Array([tip, base_l, base_r]), Color(0.90, 0.88, 0.82, 0.94))
	draw_circle(p_pt, 2.6, Color(0.82, 0.78, 0.70, 1.0))

	if font != null:
		draw_string(
			font,
			map_rect.position + Vector2(6.0, 12.0),
			"U",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			10,
			Color(0.68, 0.68, 0.66, 0.80)
		)


func _resolve_door_locked(door_id: String) -> bool:
	match door_id:
		"door_security", "door_generator_sec":
			return not _security_unlocked
		"door_generator_decon", "door_spine_decon":
			return not _security_unlocked
		"door_shortcut_gudang":
			return not _shortcut_unlocked
		"door_lab_b04", "door_lab_b04_west":
			return not _quarantine_unlocked
		"door_escape_b05":
			return not _escape_b05_active
		_:
			return false
