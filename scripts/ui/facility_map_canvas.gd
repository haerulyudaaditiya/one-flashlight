class_name FacilityMapCanvas
extends Control

const WORLD_MIN_X: float = -26.0
const WORLD_MAX_X: float = 26.0
const WORLD_MIN_Z: float = -36.0
const WORLD_MAX_Z: float = 20.0

const LIFT_POS := Vector3(0.0, 0.0, 14.8)
const BREAKER_POS := Vector3(-23.6, 1.45, 2.0)
const CHARGING_POS := Vector3(-16.5, 0.6, 6.5)
const SHORTCUT_POS := Vector3(6.0, 0.0, 2.0)
const TX_TERMINAL_POS := Vector3(-8.8, 0.85, -4.8)

const STORY_FILE_POINTS: Array[Dictionary] = [
	{"id": "file_server_log", "pos": Vector3(17.5, 0.95, 2.5), "color": Color(0.24, 0.86, 1.0, 1.0)},
	{"id": "file_director_mandate", "pos": Vector3(-14.0, 0.95, -13.5), "color": Color(1.0, 0.76, 0.24, 1.0)},
	{"id": "file_bio_09", "pos": Vector3(0.0, 0.95, -28.5), "color": Color(0.22, 0.96, 0.78, 1.0)},
]

const L1_ROOMS: Array[Dictionary] = [
	{
		"rect": Vector4(-17.0, 2.0, 14.0, 16.0),
		"label": "GENERATOR",
		"fill": Color(0.11, 0.10, 0.09, 0.84),
		"border": Color(0.76, 0.56, 0.30, 0.88),
	},
	{
		"rect": Vector4(-6.0, -2.0, 8.0, 8.0),
		"label": "POS KEAMANAN",
		"fill": Color(0.08, 0.12, 0.17, 0.86),
		"border": Color(0.42, 0.70, 0.96, 0.88),
	},
	{
		"rect": Vector4(17.0, 2.0, 14.0, 16.0),
		"label": "ARSIP",
		"fill": Color(0.12, 0.11, 0.09, 0.84),
		"border": Color(0.68, 0.58, 0.42, 0.85),
	},
	{
		"rect": Vector4(6.0, -2.0, 8.0, 8.0),
		"label": "SERVIS",
		"fill": Color(0.10, 0.09, 0.09, 0.82),
		"border": Color(0.56, 0.44, 0.38, 0.82),
	},
	{
		"rect": Vector4(13.0, -13.0, 22.0, 14.0),
		"label": "GUDANG",
		"fill": Color(0.11, 0.11, 0.12, 0.84),
		"border": Color(0.58, 0.54, 0.46, 0.85),
	},
	{
		"rect": Vector4(-13.0, -13.0, 22.0, 14.0),
		"label": "DEKONTAMINASI",
		"fill": Color(0.07, 0.13, 0.11, 0.84),
		"border": Color(0.40, 0.82, 0.62, 0.85),
	},
	{
		"rect": Vector4(0.0, -9.0, 4.0, 22.0),
		"label": "",
		"fill": Color(0.08, 0.10, 0.12, 0.82),
		"border": Color(0.42, 0.52, 0.60, 0.78),
	},
	{
		"rect": Vector4(0.0, 7.0, 20.0, 10.0),
		"label": "LOBI LIFT",
		"fill": Color(0.09, 0.11, 0.13, 0.84),
		"border": Color(0.50, 0.60, 0.68, 0.88),
	},
	{
		"rect": Vector4(0.0, 14.8, 7.2, 5.6),
		"label": "LIFT AMAN",
		"fill": Color(0.08, 0.24, 0.14, 0.90),
		"border": Color(0.30, 0.92, 0.50, 0.95),
	},
]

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
	escape_b05_active: bool = false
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
	if is_visible_in_tree():
		queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_pulse_time += delta
	queue_redraw()


func _world_to_canvas(x: float, z: float, map_rect: Rect2) -> Vector2:
	var u := (x - WORLD_MIN_X) / (WORLD_MAX_X - WORLD_MIN_X)
	var v := (z - WORLD_MIN_Z) / (WORLD_MAX_Z - WORLD_MIN_Z)
	return Vector2(map_rect.position.x + u * map_rect.size.x, map_rect.position.y + v * map_rect.size.y)


func _world_box_to_rect(cx: float, cz: float, w: float, d: float, map_rect: Rect2) -> Rect2:
	var tl := _world_to_canvas(cx - w * 0.5, cz - d * 0.5, map_rect)
	var br := _world_to_canvas(cx + w * 0.5, cz + d * 0.5, map_rect)
	return Rect2(tl, br - tl)


func _draw() -> void:
	var pad := 14.0
	var avail := Rect2(Vector2(pad, pad), size - Vector2(pad * 2.0, pad * 2.0))
	if avail.size.x <= 10.0 or avail.size.y <= 10.0:
		return

	var world_w := WORLD_MAX_X - WORLD_MIN_X
	var world_h := WORLD_MAX_Z - WORLD_MIN_Z
	var scale_f := minf(avail.size.x / world_w, avail.size.y / world_h)
	var map_size := Vector2(world_w * scale_f, world_h * scale_f)
	var map_origin := avail.position + (avail.size - map_size) * 0.5
	var map_rect := Rect2(map_origin, map_size)

	# Blueprint backdrop & grid
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.025, 0.042, 0.058, 0.92), true)
	var grid_col := Color(0.18, 0.34, 0.44, 0.22)
	for gx in range(-24, 28, 6):
		var p1 := _world_to_canvas(float(gx), WORLD_MIN_Z, map_rect)
		var p2 := _world_to_canvas(float(gx), WORLD_MAX_Z, map_rect)
		draw_line(p1, p2, grid_col, 1.0)
	for gz in range(-36, 24, 6):
		var p1 := _world_to_canvas(WORLD_MIN_X, float(gz), map_rect)
		var p2 := _world_to_canvas(WORLD_MAX_X, float(gz), map_rect)
		draw_line(p1, p2, grid_col, 1.0)

	var font := get_theme_default_font()
	var pulse := 0.5 + 0.5 * sin(_pulse_time * 4.5)

	# Zone 7: Zona Karantina Subjek 09 (highlights green once Quarantine Keycard is collected)
	var q_fill := Color(0.06, 0.28, 0.24, 0.88) if _quarantine_unlocked else Color(0.14, 0.08, 0.09, 0.84)
	var q_border := (
		Color(0.28, 0.96, 0.78, 0.75 + 0.25 * pulse) if _quarantine_unlocked else Color(0.86, 0.34, 0.28, 0.85)
	)
	var q_rect := _world_box_to_rect(0.0, -27.0, 24.0, 14.0, map_rect)
	draw_rect(q_rect, q_fill, true)
	draw_rect(q_rect, q_border, false, 1.8 if _quarantine_unlocked else 1.2)

	# Breached isolation cell outline inside Quarantine
	var cell_rect := _world_box_to_rect(0.0, -27.5, 7.2, 6.2, map_rect)
	draw_rect(cell_rect, Color(0.04, 0.08, 0.08, 0.65), true)
	draw_rect(cell_rect, Color(0.42, 0.92, 0.68, 0.55), false, 1.0)

	# Standard zones 1-6 + central spine
	for room in L1_ROOMS:
		var r4: Vector4 = room["rect"]
		var rr := _world_box_to_rect(r4.x, r4.y, r4.z, r4.w, map_rect)
		draw_rect(rr, room["fill"], true)
		draw_rect(rr, room["border"], false, 1.2)
		var lbl := str(room["label"])
		if not lbl.is_empty() and font != null:
			var fsz := 10
			var tw := font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
			draw_string(
				font,
				Vector2(rr.get_center().x - tw * 0.5, rr.get_center().y + 4.0),
				lbl,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				fsz,
				Color(0.86, 0.92, 0.96, 0.92)
			)

	if font != null:
		var q_txt := "KARANTINA [TERBUKA]" if _quarantine_unlocked else "KARANTINA [TERKUNCI]"
		var qtw := font.get_string_size(q_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var q_col := Color(0.45, 1.0, 0.84, 1.0) if _quarantine_unlocked else Color(1.0, 0.58, 0.44, 0.95)
		draw_string(
			font,
			Vector2(q_rect.get_center().x - qtw * 0.5, q_rect.position.y + 15.0),
			q_txt,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			10,
			q_col
		)

	# Security observation glass window (between Pos Keamanan & Spine)
	var win_top := _world_to_canvas(-2.0, -4.5, map_rect)
	var win_bot := _world_to_canvas(-2.0, 0.5, map_rect)
	draw_line(win_top, win_bot, Color(0.35, 0.92, 1.0, 0.92), 2.8)

	# One-way shortcut door marker (Hub <-> Lorong Servis)
	var sc_pt := _world_to_canvas(SHORTCUT_POS.x, SHORTCUT_POS.z, map_rect)
	var sc_col := Color(0.24, 0.95, 0.48, 0.98) if _shortcut_unlocked else Color(0.95, 0.28, 0.22, 0.98)
	draw_rect(Rect2(sc_pt - Vector2(6.0, 3.0), Vector2(12.0, 6.0)), sc_col, true)
	if font != null:
		var sc_txt := "PINTASAN"
		var sc_w := font.get_string_size(sc_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		draw_string(font, sc_pt + Vector2(-sc_w * 0.5, 13.0), sc_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, sc_col)

	# Charging station marker (inside Generator Room)
	var chg_pt := _world_to_canvas(CHARGING_POS.x, CHARGING_POS.z, map_rect)
	draw_circle(chg_pt, 4.2, Color(0.26, 0.84, 1.0, 0.96))
	if font != null:
		var ctxt := "CAS"
		draw_string(
			font, chg_pt + Vector2(6.0, 3.0), ctxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.54, 0.90, 1.0, 0.95)
		)

	# Power Breaker beacon (inside Generator Room)
	var brk_pt := _world_to_canvas(BREAKER_POS.x, BREAKER_POS.z, map_rect)
	if _breaker_active:
		draw_circle(brk_pt, 5.0, Color(0.24, 0.95, 0.48, 0.95))
	else:
		draw_circle(brk_pt, 6.5 + pulse * 4.5, Color(1.0, 0.72, 0.16, 0.25 + 0.25 * pulse))
		draw_circle(brk_pt, 4.4, Color(1.0, 0.78, 0.18, 1.0))
	if font != null:
		var brk_txt := "BREAKER"
		draw_string(
			font,
			brk_pt + Vector2(7.0, 3.0),
			brk_txt,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			9,
			Color(1.0, 0.86, 0.42, 0.95) if not _breaker_active else Color(0.45, 1.0, 0.62, 0.95)
		)

	# Safe Lift dot
	var lift_pt := _world_to_canvas(LIFT_POS.x, LIFT_POS.z + 2.0, map_rect)
	if _evac_active:
		draw_circle(lift_pt, 7.0 + pulse * 4.5, Color(0.28, 0.98, 0.52, 0.25 + 0.30 * pulse))
	draw_circle(lift_pt, 3.8 if _evac_active else 3.5, Color(0.28, 0.98, 0.52, 0.95))
	if _escape_b05_active and font != null:
		var esc_pt := _world_to_canvas(LIFT_POS.x, 18.6, map_rect)
		var esc_col := Color(1.0, 0.32, 0.22, 0.65 + 0.35 * pulse)
		var esc_txt := "B-05 DARURAT [v]"
		var ew := font.get_string_size(esc_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		draw_string(font, esc_pt + Vector2(-ew * 0.5, 11.0), esc_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, esc_col)

	# Babak 2+: uncollected StoryFile DATA beacons
	if _current_act >= 2:
		for sf in STORY_FILE_POINTS:
			var sf_id := str(sf["id"])
			if _collected_story_ids.has(sf_id):
				continue
			var sf_pos: Vector3 = sf["pos"]
			var sf_col: Color = sf["color"]
			var sf_pt := _world_to_canvas(sf_pos.x, sf_pos.z, map_rect)
			var dsz := 5.0 + pulse * 1.4
			var diamond := PackedVector2Array(
				[
					sf_pt + Vector2(0.0, -dsz),
					sf_pt + Vector2(dsz, 0.0),
					sf_pt + Vector2(0.0, dsz),
					sf_pt + Vector2(-dsz, 0.0),
				]
			)
			draw_circle(sf_pt, 8.0 + pulse * 3.0, Color(sf_col.r, sf_col.g, sf_col.b, 0.20 + 0.18 * pulse))
			draw_colored_polygon(diamond, sf_col)
			if font != null:
				draw_string(font, sf_pt + Vector2(7.0, 3.0), "DATA", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, sf_col)

	# Babak 3: TransmissionTerminal TX beacon inside Pos Keamanan
	if _evac_active:
		var tx_pt := _world_to_canvas(TX_TERMINAL_POS.x, TX_TERMINAL_POS.z, map_rect)
		var tx_col := Color(0.24, 0.96, 0.72, 1.0) if _tx_complete else Color(0.26, 0.72, 1.0, 1.0)
		if not _tx_complete:
			draw_circle(tx_pt, 6.5 + pulse * 3.5, Color(tx_col.r, tx_col.g, tx_col.b, 0.26 + 0.28 * pulse))
		draw_circle(tx_pt, 3.8, tx_col)
		if font != null:
			var tx_txt := "TX OK" if _tx_complete else ("TX..." if _tx_active else "TX")
			var tx_w := font.get_string_size(tx_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
			draw_string(font, tx_pt + Vector2(-tx_w * 0.5, -7.0), tx_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, tx_col)

	# Local player position & direction arrow
	var p_pt := _world_to_canvas(_player_pos.x, _player_pos.z, map_rect)
	var fwd2 := Vector2(_player_forward.x, _player_forward.z)
	if fwd2.length_squared() < 0.001:
		fwd2 = Vector2(0.0, -1.0)
	fwd2 = fwd2.normalized()
	var side := Vector2(-fwd2.y, fwd2.x)
	var tip := p_pt + fwd2 * 12.0
	var base_l := p_pt - fwd2 * 5.0 + side * 6.0
	var base_r := p_pt - fwd2 * 5.0 - side * 6.0
	var wedge_l := p_pt + (fwd2 * 0.86 + side * 0.50).normalized() * 22.0
	var wedge_r := p_pt + (fwd2 * 0.86 - side * 0.50).normalized() * 22.0
	draw_colored_polygon(PackedVector2Array([p_pt, wedge_l, wedge_r]), Color(0.95, 0.98, 1.0, 0.14))
	draw_colored_polygon(PackedVector2Array([tip, base_l, base_r]), Color(1.0, 1.0, 1.0, 0.96))
	draw_circle(p_pt, 3.2, Color(0.20, 0.88, 1.0, 1.0))

	if font != null:
		draw_string(
			font,
			map_rect.position + Vector2(6.0, 12.0),
			"U",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			11,
			Color(0.68, 0.84, 0.92, 0.85)
		)
