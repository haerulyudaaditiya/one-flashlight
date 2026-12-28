class_name FacilityMapCanvas
extends Control

const WORLD_MIN_X: float = -38.0
const WORLD_MAX_X: float = 38.0
const WORLD_MIN_Z: float = -56.0
const WORLD_MAX_Z: float = 20.0

const LIFT_POS := Vector3(0.0, 0.0, 15.0)
const BREAKER_POS := Vector3(-17.72, 1.45, -14.2)
const TX_TERMINAL_POS := Vector3(32.8, 0.85, -15.2)

const STORY_FILE_POINTS: Array[Dictionary] = [
	{"id": "file_bio_09", "pos": Vector3(0.0, 0.95, -42.0), "color": Color(0.22, 0.96, 0.78, 1.0)},
	{"id": "file_server_log", "pos": Vector3(-15.5, 0.95, -10.5), "color": Color(0.24, 0.86, 1.0, 1.0)},
	{"id": "file_director_mandate", "pos": Vector3(0.0, 4.55, -38.0), "color": Color(1.0, 0.76, 0.24, 1.0)},
]

const L1_ROOMS: Array[Dictionary] = [
	{
		"rect": Vector4(-27.0, 5.0, 18.4, 18.4),
		"label": "GENERATOR",
		"fill": Color(0.09, 0.11, 0.13, 0.78),
		"border": Color(0.45, 0.56, 0.62, 0.8)
	},
	{
		"rect": Vector4(-24.5, -6.75, 3.4, 5.9),
		"label": "",
		"fill": Color(0.08, 0.09, 0.11, 0.78),
		"border": Color(0.36, 0.44, 0.50, 0.7)
	},
	{
		"rect": Vector4(-24.5, -19.5, 3.4, 20.4),
		"label": "",
		"fill": Color(0.08, 0.09, 0.11, 0.78),
		"border": Color(0.36, 0.44, 0.50, 0.7)
	},
	{
		"rect": Vector4(24.5, -19.5, 3.4, 20.4),
		"label": "",
		"fill": Color(0.08, 0.09, 0.11, 0.78),
		"border": Color(0.36, 0.44, 0.50, 0.7)
	},
	{
		"rect": Vector4(-9.85, -19.5, 26.7, 3.4),
		"label": "TEROWONGAN",
		"fill": Color(0.08, 0.09, 0.11, 0.78),
		"border": Color(0.36, 0.44, 0.50, 0.7)
	},
	{
		"rect": Vector4(31.0, -19.0, 10.4, 10.4),
		"label": "CCTV",
		"fill": Color(0.09, 0.12, 0.16, 0.82),
		"border": Color(0.42, 0.62, 0.82, 0.85)
	},
	{
		"rect": Vector4(-12.0, -11.0, 12.4, 14.4),
		"label": "SERVER",
		"fill": Color(0.08, 0.12, 0.18, 0.84),
		"border": Color(0.40, 0.65, 0.90, 0.85)
	},
	{
		"rect": Vector4(0.0, -11.0, 12.4, 14.4),
		"label": "GUDANG",
		"fill": Color(0.11, 0.11, 0.12, 0.82),
		"border": Color(0.55, 0.52, 0.46, 0.85)
	},
	{
		"rect": Vector4(12.0, -11.0, 12.4, 14.4),
		"label": "KANTOR",
		"fill": Color(0.10, 0.13, 0.12, 0.82),
		"border": Color(0.48, 0.62, 0.56, 0.85)
	},
	{
		"rect": Vector4(-12.0, -2.0, 12.4, 4.4),
		"label": "",
		"fill": Color(0.08, 0.10, 0.12, 0.78),
		"border": Color(0.38, 0.46, 0.54, 0.72)
	},
	{
		"rect": Vector4(12.0, -2.0, 12.4, 4.4),
		"label": "",
		"fill": Color(0.08, 0.10, 0.12, 0.78),
		"border": Color(0.38, 0.46, 0.54, 0.72)
	},
	{
		"rect": Vector4(0.0, 4.0, 12.4, 16.0),
		"label": "ATRIUM",
		"fill": Color(0.09, 0.11, 0.13, 0.82),
		"border": Color(0.48, 0.58, 0.66, 0.85)
	},
	{
		"rect": Vector4(0.0, 15.0, 7.8, 6.0),
		"label": "LIFT",
		"fill": Color(0.08, 0.24, 0.14, 0.90),
		"border": Color(0.30, 0.92, 0.50, 0.95)
	},
]

const L2_RECTS: Array[Dictionary] = [
	{"rect": Vector4(0.0, 0.8, 12.4, 2.4), "label": ""},
	{"rect": Vector4(-15.0, 2.1, 18.0, 2.4), "label": "L2 CATWALK"},
	{"rect": Vector4(0.0, -17.2, 3.2, 34.0), "label": ""},
	{"rect": Vector4(9.0, 0.8, 6.4, 3.0), "label": ""},
	{"rect": Vector4(0.0, -38.0, 14.4, 8.4), "label": "L2 PENGAWAS"},
]

var _player_pos: Vector3 = LIFT_POS
var _player_forward: Vector3 = Vector3(0.0, 0.0, -1.0)
var _breaker_active: bool = false
var _current_act: int = 1
var _collected_story_ids: Array[String] = []
var _evac_active: bool = false
var _tx_active: bool = false
var _tx_complete: bool = false
var _pulse_time: float = 0.0


static func resolve_room_name(world_pos: Vector3) -> String:
	var x := world_pos.x
	var z := world_pos.z
	if world_pos.y >= 3.0:
		if z <= -33.0 and absf(x) <= 8.0:
			return "L2 // RUANG PENGAWAS"
		return "L2 // CATWALK"
	if absf(x) <= 4.1 and z >= 12.0:
		return "L1 // LIFT AMAN"
	if x <= -17.8 and z >= -4.2:
		return "L1 // GENERATOR"
	if x >= 25.6 and z <= -13.5 and z >= -24.5:
		return "L1 // RUANG CCTV"
	if z <= -21.0 and absf(x) <= 15.0:
		return "L1 // LAB B-04"
	if (z <= -17.5 and z >= -21.5) or x <= -18.2 or x >= 18.2:
		return "L1 // TEROWONGAN SERVIS"
	if x <= -6.0 and z <= -4.0 and z > -18.5:
		return "L1 // RUANG SERVER"
	if x >= 6.0 and z <= -4.0 and z > -18.5:
		return "L1 // KANTOR"
	if absf(x) < 6.0 and z <= -4.0 and z > -18.5:
		return "L1 // GUDANG"
	if x >= 6.0 and z > -4.0 and z <= 12.5:
		return "L1 // TANGGA TIMUR"
	return "L1 // KORIDOR UTAMA"


func update_map_state(
	player_pos: Vector3,
	player_forward: Vector3,
	breaker_active: bool,
	current_act: int = 1,
	collected_story_ids: Array[String] = [],
	evac_active: bool = false,
	tx_active: bool = false,
	tx_complete: bool = false
) -> void:
	_player_pos = player_pos
	_player_forward = player_forward
	_breaker_active = breaker_active
	_current_act = current_act
	_collected_story_ids = collected_story_ids.duplicate()
	_evac_active = evac_active
	_tx_active = tx_active
	_tx_complete = tx_complete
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
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.025, 0.042, 0.058, 0.90), true)
	var grid_col := Color(0.18, 0.34, 0.44, 0.22)
	for gx in range(-36, 40, 8):
		var p1 := _world_to_canvas(float(gx), WORLD_MIN_Z, map_rect)
		var p2 := _world_to_canvas(float(gx), WORLD_MAX_Z, map_rect)
		draw_line(p1, p2, grid_col, 1.0)
	for gz in range(-56, 24, 8):
		var p1 := _world_to_canvas(WORLD_MIN_X, float(gz), map_rect)
		var p2 := _world_to_canvas(WORLD_MAX_X, float(gz), map_rect)
		draw_line(p1, p2, grid_col, 1.0)

	var font := get_theme_default_font()
	var pulse := 0.5 + 0.5 * sin(_pulse_time * 4.5)

	# L1 Lab B-04 (highlights once breaker is active)
	var lab_fill := Color(0.06, 0.28, 0.24, 0.88) if _breaker_active else Color(0.12, 0.08, 0.09, 0.82)
	var lab_border := Color(0.28, 0.96, 0.78, 0.75 + 0.25 * pulse) if _breaker_active else Color(0.86, 0.34, 0.28, 0.82)
	var lab_outer := _world_box_to_rect(0.0, -27.5, 28.4, 13.4, map_rect)
	var lab_deep := _world_box_to_rect(0.0, -44.0, 28.4, 20.4, map_rect)
	draw_rect(lab_deep, lab_fill, true)
	draw_rect(lab_deep, lab_border, false, 1.8 if _breaker_active else 1.2)
	draw_rect(lab_outer, lab_fill, true)
	draw_rect(lab_outer, lab_border, false, 1.8 if _breaker_active else 1.2)

	# L1 standard rooms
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
				Color(0.86, 0.92, 0.96, 0.90)
			)

	if font != null:
		var lab_txt := "LAB B-04 [TERBUKA]" if _breaker_active else "LAB B-04 [TERKUNCI]"
		var ltw := font.get_string_size(lab_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var lab_col := Color(0.45, 1.0, 0.84, 1.0) if _breaker_active else Color(1.0, 0.58, 0.44, 0.95)
		draw_string(
			font,
			Vector2(lab_outer.get_center().x - ltw * 0.5, lab_outer.position.y + 16.0),
			lab_txt,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			10,
			lab_col
		)

	# L2 Catwalk & Director overlay
	var l2_col := Color(0.95, 0.78, 0.34, 0.55)
	for seg in L2_RECTS:
		var s4: Vector4 = seg["rect"]
		var sr := _world_box_to_rect(s4.x, s4.y, s4.z, s4.w, map_rect)
		draw_rect(sr, Color(0.95, 0.78, 0.34, 0.06), true)
		draw_rect(sr, l2_col, false, 1.0)
		var slbl := str(seg["label"])
		if not slbl.is_empty() and font != null:
			var stw := font.get_string_size(slbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
			draw_string(
				font,
				Vector2(sr.get_center().x - stw * 0.5, sr.position.y + 11.0),
				slbl,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				9,
				Color(0.98, 0.84, 0.45, 0.90)
			)

	# Power Breaker beacon
	var brk_pt := _world_to_canvas(BREAKER_POS.x, BREAKER_POS.z, map_rect)
	if _breaker_active:
		draw_circle(brk_pt, 5.0, Color(0.24, 0.95, 0.48, 0.95))
	else:
		draw_circle(brk_pt, 6.5 + pulse * 4.5, Color(1.0, 0.72, 0.16, 0.25 + 0.25 * pulse))
		draw_circle(brk_pt, 4.4, Color(1.0, 0.78, 0.18, 1.0))
	if font != null:
		var brk_txt := "BREAKER"
		var btw := font.get_string_size(brk_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
		draw_string(
			font,
			brk_pt + Vector2(-btw - 7.0, 3.0),
			brk_txt,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			9,
			Color(1.0, 0.86, 0.42, 0.95) if not _breaker_active else Color(0.45, 1.0, 0.62, 0.95)
		)

	# Lift safe icon dot (shifted below label)
	var lift_pt := _world_to_canvas(LIFT_POS.x, LIFT_POS.z + 2.1, map_rect)
	if _evac_active:
		draw_circle(lift_pt, 7.0 + pulse * 4.5, Color(0.28, 0.98, 0.52, 0.25 + 0.30 * pulse))
	draw_circle(lift_pt, 3.8 if _evac_active else 3.5, Color(0.28, 0.98, 0.52, 0.95))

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
				var dtxt := "DATA"
				draw_string(font, sf_pt + Vector2(7.0, 3.0), dtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, sf_col)

	# Babak 3: TransmissionTerminal TX beacon inside CCTV Room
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

	# Compass label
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
