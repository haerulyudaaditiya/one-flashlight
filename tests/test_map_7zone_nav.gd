extends SceneTree

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	await _run_tests()
	print("Map 7-zone nav tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _expect(condition: bool, label: String) -> void:
	if condition:
		_passed += 1
		print("PASS: %s" % label)
	else:
		_failed += 1
		push_error("FAIL: %s" % label)
		print("FAIL: %s" % label)


func _run_tests() -> void:
	await process_frame
	var packed := load("res://scenes/level/facility_map.tscn") as PackedScene
	if packed == null:
		_expect(false, "Load res://scenes/level/facility_map.tscn")
		return
	var map := packed.instantiate() as Node3D
	if map == null:
		_expect(false, "Instantiate facility_map.tscn")
		return
	root.add_child(map)
	await process_frame

	# 1. Required interactables & positions
	var breaker := map.get_node_or_null("Markers/Interactables/PowerBreaker") as Node3D
	_expect(breaker != null and breaker.global_position.x < -10.0, "PowerBreaker exists inside Generator Room")

	var dock := map.get_node_or_null("Markers/Interactables/ChargingDock") as Node3D
	_expect(dock != null, "ChargingDock exists")
	if dock != null:
		var in_lift := absf(dock.global_position.x) <= 3.8 and dock.global_position.z >= 12.0
		_expect(not in_lift, "ChargingDock is outside Safe Lift")
		var fl_script := load("res://scripts/items/shared_flashlight.gd") as GDScript
		var fl_const: Dictionary = fl_script.get_script_constant_map() if fl_script != null else {}
		var noise_origin: Vector3 = fl_const.get("CHARGE_NOISE_ORIGIN", Vector3.INF)
		var dist := dock.global_position.distance_to(noise_origin)
		_expect(dist <= 0.6, "CHARGE_NOISE_ORIGIN matches ChargingDock (dist=%.2f)" % dist)

	var tx := map.get_node_or_null("Markers/Interactables/TransmissionTerminal") as Node3D
	_expect(
		tx != null and tx.global_position.x < -2.0 and tx.global_position.x > -10.0,
		"TransmissionTerminal in Pos Keamanan"
	)

	var cctv := map.get_node_or_null("Markers/Interactables/CctvMonitor_Security") as Node3D
	_expect(cctv != null, "CctvMonitor_Security exists in Pos Keamanan")

	var sf_root := map.get_node_or_null("Markers/StoryFiles")
	var sf_count := sf_root.get_child_count() if sf_root != null else 0
	_expect(sf_count == 3, "Exactly 3 StoryFile nodes (%d)" % sf_count)

	var ln_root := map.get_node_or_null("Markers/LoreNotes")
	var ln_count := ln_root.get_child_count() if ln_root != null else 0
	_expect(ln_count == 5, "Exactly 5 LoreNote nodes (%d)" % ln_count)

	# One-way shortcut door check
	var doors_root := map.get_node_or_null("Markers/Interactables/Doors")
	var shortcut_door: Node3D = null
	if doors_root != null:
		for ch in doors_root.get_children():
			if bool(ch.get("is_one_way_shortcut")):
				shortcut_door = ch as Node3D
				break
	_expect(shortcut_door != null, "At least 1 FacilityDoor has is_one_way_shortcut == true")
	if shortcut_door != null:
		var hub_actor := Node3D.new()
		root.add_child(hub_actor)
		hub_actor.global_position = Vector3(6.0, 0.5, 4.0)
		var servis_actor := Node3D.new()
		root.add_child(servis_actor)
		servis_actor.global_position = Vector3(6.0, 0.5, 0.0)
		var hub_can := bool(shortcut_door.call("can_actor_unlock_shortcut", hub_actor))
		var servis_can := bool(shortcut_door.call("can_actor_unlock_shortcut", servis_actor))
		_expect(not hub_can and servis_can, "One-way shortcut unlocks only from Servis side")
		hub_actor.free()
		servis_actor.free()

	# Stage 3 quest markers
	var q_key := map.get_node_or_null("Markers/QuestMarkers/QuarantineKeycardMarker") as Marker3D
	var q_ovr := map.get_node_or_null("Markers/QuestMarkers/LiftOverrideMarker") as Marker3D
	_expect(q_key != null, "QuarantineKeycardMarker exists")
	_expect(q_ovr != null, "LiftOverrideMarker exists")

	var lockers_root := map.get_node_or_null("Markers/Interactables/Lockers")
	var locker_count := lockers_root.get_child_count() if lockers_root != null else 0
	_expect(locker_count >= 5, "At least 5 HidingLocker nodes (%d)" % locker_count)

	var zones_root := map.get_node_or_null("Zones")
	var reverb_count := 0
	if zones_root != null:
		for ch in zones_root.get_children():
			if ch.name.contains("Reverb"):
				reverb_count += 1
	_expect(reverb_count >= 3, "At least 3 ReverbZone nodes (%d)" % reverb_count)

	# 2. Zero PowerCableGuide & zero wall room-name Label3D
	_expect(map.find_child("PowerCableGuide", true, false) == null, "Zero PowerCableGuide nodes")
	_expect(map.get_node_or_null("Geometry/Signage") == null, "Zero Geometry/Signage node")
	_expect(map.get_node_or_null("CentralSignBoard") == null, "Zero CentralSignBoard node")
	var bad_labels: Array[String] = []
	_scan_labels(map, map, bad_labels)
	_expect(bad_labels.is_empty(), "Zero wall/room Label3D nodes (found: %s)" % ", ".join(bad_labels))

	# 3. NavigationMesh & PatrolWaypoints
	var nav_region := map.get_node_or_null("NavigationRegion3D") as NavigationRegion3D
	var nav_ok := (
		nav_region != null
		and nav_region.navigation_mesh != null
		and nav_region.navigation_mesh.get_polygon_count() > 20
		and nav_region.navigation_mesh.get_vertices().size() > 50
	)
	_expect(nav_ok, "NavigationRegion3D has valid baked NavigationMesh")

	var wp_root := map.get_node_or_null("Markers/EnemyPatrolWaypoints")
	var wp_count := 0
	var wp_all_valid := true
	if wp_root != null:
		for ch in wp_root.get_children():
			if ch is Marker3D:
				wp_count += 1
				var p := (ch as Marker3D).global_position
				var in_bounds := p.x >= -24.0 and p.x <= 24.0 and p.z >= -34.0 and p.z <= 12.0
				var in_lift := absf(p.x) <= 3.6 and p.z > 12.0
				if not in_bounds or in_lift:
					wp_all_valid = false
	_expect(wp_count >= 12 and wp_all_valid, "All %d PatrolWaypoints inside bounds and outside Safe Lift" % wp_count)

	# 4. FacilityMapCanvas room name resolution for all 7 zones
	var canvas_script := load("res://scripts/ui/facility_map_canvas.gd") as GDScript
	if canvas_script != null:
		var checks := [
			[Vector3(0.0, 0.1, 7.0), "Lobi Lift"],
			[Vector3(-6.0, 0.1, -2.0), "Pos Keamanan"],
			[Vector3(-17.0, 0.1, 2.0), "Ruang Generator"],
			[Vector3(17.0, 0.1, 2.0), "Ruang Arsip"],
			[Vector3(12.0, 0.1, -13.0), "Gudang Logistik"],
			[Vector3(-13.0, 0.1, -13.0), "Dekontaminasi"],
			[Vector3(0.0, 0.1, -27.0), "Zona Karantina"],
		]
		for row in checks:
			var resolved := str(canvas_script.call("resolve_room_name", row[0]))
			_expect(
				resolved == str(row[1]) and not resolved.contains("//"),
				"resolve_room_name(%s) -> %s" % [row[0], resolved]
			)

	root.remove_child(map)
	map.free()
	await process_frame


func _scan_labels(node: Node, map_root: Node, bad_labels: Array[String]) -> void:
	if node is Label3D:
		var rel := str(map_root.get_path_to(node))
		var allowed := (
			rel.begins_with("Markers/Interactables/")
			or rel.begins_with("Markers/StoryFiles/")
			or rel.begins_with("Markers/LoreNotes/")
		)
		if not allowed:
			bad_labels.append(rel)
	for ch in node.get_children():
		_scan_labels(ch, map_root, bad_labels)
