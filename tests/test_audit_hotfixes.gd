extends SceneTree

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	await _run_tests()
	print("Audit hotfixes tests: %d passed, %d failed" % [_passed, _failed])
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
	var packed := load("res://scenes/level/level.tscn") as PackedScene
	if packed == null:
		_expect(false, "Load res://scenes/level/level.tscn")
		return
	var level := packed.instantiate()
	if level == null:
		_expect(false, "Instantiate level.tscn")
		return
	root.add_child(level)
	await process_frame
	level.call("start_single_player_game")
	await process_frame
	await process_frame

	var rm := level.get_node_or_null("RoundManager")
	var player := level.get_node_or_null("PlayersContainer/Player") as Node3D
	var fl := level.get_node_or_null("Environment/ItemContainer/SharedFlashlight") as Node3D
	var stalker := level.get_node_or_null("Environment/EnemyContainer/ShyStalker") as Node3D
	var hud := level.get_node_or_null("GameHUD")
	var fm := level.get_node_or_null("Environment/FacilityMap") as Node3D

	# 1. Real pause freeze
	if player != null and fl != null and stalker != null and rm != null:
		player.global_position = fl.global_position + Vector3(0.0, -0.7, 0.4)
		fl.call("try_pickup", player)
		fl.set("is_on", true)
		var hub_w := fm.get_node_or_null("Markers/EnemyPatrolWaypoints/WP_Hub_W") as Marker3D
		if hub_w != null:
			stalker.global_position = hub_w.global_position
		stalker.set("is_dormant", false)
		await physics_frame

		var rt_before := float(rm.get("round_time"))
		var bat_before := float(fl.get("battery"))
		var stalker_before := stalker.global_position
		level.call("_show_pause_menu")
		_expect(paused, "Pause sets SceneTree.paused == true")
		for _i in range(15):
			await physics_frame
		_expect(absf(float(rm.get("round_time")) - rt_before) < 0.0001, "round_time frozen while paused")
		_expect(absf(float(fl.get("battery")) - bat_before) < 0.0001, "flashlight battery frozen while paused")
		_expect(stalker.global_position.distance_to(stalker_before) < 0.001, "ShyStalker frozen while paused")
		level.call("_hide_pause_menu")
		_expect(not paused, "Resume sets SceneTree.paused == false")
		stalker.set("is_dormant", true)

		# LoreModal and KeypadModal also pause and unpause SceneTree
		var lore_note := fm.get_node_or_null("Markers/LoreNotes/LoreNote_Arsip1")
		if lore_note != null:
			level.call("open_lore_note", lore_note)
			_expect(paused, "open_lore_note pauses SceneTree")
			level.call("close_lore_note")
			_expect(not paused, "close_lore_note resumes SceneTree")
		var sec_door_p := fm.get_node_or_null("Markers/Interactables/Doors/Door_Security_Hub")
		if sec_door_p != null:
			level.call("open_keypad_modal", sec_door_p)
			_expect(paused, "open_keypad_modal pauses SceneTree")
			level.call("close_keypad_modal")
			_expect(not paused, "close_keypad_modal resumes SceneTree")

	# 2. Corner flashlight throw anti-tunneling
	if player != null and fl != null:
		fl.call("force_drop", Vector3(-9.44, 0.85, 11.44))
		player.global_position = Vector3(-9.44, 0.05, 11.44)
		await physics_frame
		fl.call("try_pickup", player)
		_expect(bool(fl.get("is_held")), "Flashlight picked up before corner throw test")
		fl.call("throw_flashlight", Vector3(-9.44, 1.45, 11.44), Vector3(-0.707107, 0.0, 0.707107))
		for _i in range(40):
			await physics_frame
		var fp := fl.global_position
		_expect(fp.x > -10.1 and fp.z < 12.1 and fp.y >= -0.5, "Corner throw stays inside bounds (pos=%s)" % str(fp))

	# 3. End screen closes modals & EndRoundOverlay z-order
	if hud != null:
		var end_ov := hud.get_node_or_null("Root/EndRoundOverlay")
		var dossier_ov := hud.get_node_or_null("Root/DossierModal")
		var sec_door := fm.get_node_or_null("Markers/Interactables/Doors/Door_Security_Hub")
		hud.call("open_dossier", [])
		hud.call("set_facility_map_open", true)
		if sec_door != null:
			hud.call("open_keypad", sec_door)
		hud.call("show_end_round", true, 500, 600, 60.0, true)
		_expect(not bool(hud.call("is_dossier_open")), "show_end_round closes DossierModal")
		_expect(not bool(hud.call("is_keypad_open")), "show_end_round closes KeypadModal")
		_expect(not bool(hud.call("is_facility_map_open")), "show_end_round closes FacilityMapOverlay")
		_expect(
			end_ov != null and dossier_ov != null and end_ov.get_index() > dossier_ov.get_index(),
			"EndRoundOverlay renders above DossierModal"
		)
		hud.call("hide_end_round")

	# 4. All 18 EnemyPatrolWaypoints (including WP_Arsip_S) connected to main NavMesh
	await physics_frame
	await physics_frame
	var wp_root := fm.get_node_or_null("Markers/EnemyPatrolWaypoints")
	var hub_w_ref := fm.get_node_or_null("Markers/EnemyPatrolWaypoints/WP_Hub_W") as Marker3D
	var map_rid: RID = (level as Node3D).get_world_3d().navigation_map
	var wp_count := 0
	var all_connected := true
	var bad_wps: Array[String] = []
	if wp_root != null and hub_w_ref != null:
		for ch in wp_root.get_children():
			if ch is Marker3D:
				wp_count += 1
				var target := (ch as Marker3D).global_position
				var path := NavigationServer3D.map_get_path(map_rid, hub_w_ref.global_position, target, true)
				if path.is_empty():
					all_connected = false
					bad_wps.append(str(ch.name))
				else:
					var end_pt := path[path.size() - 1]
					if end_pt.distance_to(target) > 1.5 or end_pt.y >= 0.6:
						all_connected = false
						bad_wps.append("%s(end=%s)" % [str(ch.name), str(end_pt)])
	_expect(
		wp_count == 18 and all_connected,
		"All 18 patrol waypoints connected to main NavMesh (count=%d, bad=%s)" % [wp_count, ", ".join(bad_wps)]
	)

	# 5. All ReverbZones have monitorable == true
	var zones := fm.get_node_or_null("Zones")
	var rev_count := 0
	var all_mon := true
	if zones != null:
		for ch in zones.get_children():
			if ch is Area3D and ch.name.contains("Reverb"):
				rev_count += 1
				if not (ch as Area3D).monitorable:
					all_mon = false
	_expect(rev_count >= 9 and all_mon, "All %d ReverbZones have monitorable == true" % rev_count)

	# 6. True Ending requires >=1 StoryFile + overcharge resets light adaptation
	if rm != null and player != null:
		var term := fm.get_node_or_null("Markers/Interactables/TransmissionTerminal") as Node3D
		if term != null:
			player.global_position = term.global_position + Vector3(1.2, 0.0, 0.0)
			rm.set("evacuation_active", true)
			rm.set("transmission_active", false)
			rm.set("transmission_complete", false)
			rm.set("story_files_collected", 0)
			rm.call("start_transmission")
			_expect(not bool(rm.get("transmission_active")), "start_transmission blocked with 0/3 StoryFiles")
			rm.set("story_files_collected", 1)
			rm.call("start_transmission")
			_expect(bool(rm.get("transmission_active")), "start_transmission allowed with >=1 StoryFile")
	if stalker != null:
		stalker.set("is_light_adapted", true)
		stalker.call("force_overcharge_stun", Vector3.ZERO)
		_expect(not bool(stalker.get("is_light_adapted")), "force_overcharge_stun resets is_light_adapted")

	root.remove_child(level)
	level.free()
	await process_frame
