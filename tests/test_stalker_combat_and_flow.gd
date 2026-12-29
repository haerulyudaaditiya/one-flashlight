extends SceneTree

var passed: int = 0
var failed: int = 0


func _expect(cond: bool, label: String) -> void:
	if cond:
		passed += 1
		print("PASS: %s" % label)
	else:
		failed += 1
		push_error("FAIL: %s" % label)


func _initialize() -> void:
	await _run_tests()
	print("RESULTS: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)


func _run_tests() -> void:
	await process_frame
	var packed := load("res://scenes/level/level.tscn") as PackedScene
	if packed == null:
		_expect(false, "Load level.tscn")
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
	var fm := level.get_node_or_null("Environment/FacilityMap") as Node3D
	var doors := fm.get_node_or_null("Markers/Interactables/Doors") if fm != null else null
	var d_gen_decon := doors.get_node_or_null("Door_Generator_Decon") if doors != null else null
	var d_spine := doors.get_node_or_null("Door_Spine_Decon") if doors != null else null
	var d_sec := doors.get_node_or_null("Door_Security_Hub") if doors != null else null
	var breaker := fm.get_node_or_null("Markers/Interactables/PowerBreaker") as Node3D if fm != null else null
	var player := level.get_node_or_null("PlayersContainer/Player") as Node3D
	var stalker := level.get_node_or_null("Environment/EnemyContainer/ShyStalker") as Node3D
	var hud := level.get_node_or_null("GameHUD")
	var audio := root.get_node_or_null("AudioManager")

	# 1. Hit 1 and Hit 2 -> ATTACK_RECOVERY (7), then auto-resume CHASE (2) after 1.2s
	if player != null and stalker != null and rm != null:
		stalker.call("reset_for_new_round", Vector3(0.0, 0.1, -6.0), 1.0, false)
		player.global_position = Vector3(0.0, 0.1, -4.6)
		stalker.call("change_state", 2)
		if audio != null:
			_expect(audio.get("current_bgm") == &"bgm_chase", "bgm_chase starts on entering CHASE")

		# Hit 1
		stalker.call("change_state", 6)
		if audio != null:
			_expect(audio.get("current_bgm") == &"bgm_chase", "bgm_chase persists in ATTACK_WINDUP")
		stalker.call("_execute_melee_hit", player)
		_expect(int(player.get("health")) == 65, "Hit 1 reduces health to 65")
		_expect(int(stalker.get("current_state")) == 7, "Hit 1 enters ATTACK_RECOVERY (7), not RETREAT")
		if audio != null:
			_expect(audio.get("current_bgm") == &"bgm_chase", "bgm_chase persists in ATTACK_RECOVERY")

		# Advance ~1.3s of physics ticks (78 frames at 60 Hz)
		for _i in range(82):
			await physics_frame
		_expect(int(stalker.get("current_state")) == 2, "Stalker resumes CHASE (2) after 1.2s recovery")
		if audio != null:
			_expect(audio.get("current_bgm") == &"bgm_chase", "bgm_chase persists on resume to CHASE")

		# Hit 2
		player.set("_invulnerable_timer", 0.0)
		stalker.set("_attack_cooldown", 0.0)
		player.global_position = stalker.global_position + Vector3(0.0, 0.0, 1.4)
		stalker.call("_execute_melee_hit", player)
		_expect(int(player.get("health")) == 30, "Hit 2 reduces health to 30")
		_expect(int(stalker.get("current_state")) == 7, "Hit 2 enters ATTACK_RECOVERY (7), not RETREAT")

		for _i in range(82):
			await physics_frame
		_expect(int(stalker.get("current_state")) == 2, "Stalker resumes CHASE (2) after Hit 2 recovery")

	# 2. Decon stays locked after PowerBreaker until Pos Keamanan keypad opens
	if player != null and breaker != null and rm != null and stalker != null and fm != null:
		var hub_west := fm.get_node_or_null("Lighting/HubWestLight") as OmniLight3D
		var hub_east := fm.get_node_or_null("Lighting/HubEastLight") as OmniLight3D
		stalker.call("reset_for_new_round", Vector3(0.0, 0.1, -28.0), 1.0, true)
		await process_frame
		_expect(
			hub_west != null and hub_west.light_color.r > hub_west.light_color.b and hub_west.light_color.g < 0.7,
			"HubWestLight pulses amber before PowerBreaker"
		)
		player.global_position = breaker.global_position + Vector3(1.4, 0.0, 0.0)
		breaker.call("activate", player)
		await process_frame
		_expect(not bool(stalker.get("is_dormant")), "Stalker wakes from PowerBreaker")
		var spos := stalker.global_position
		var in_decon := spos.x < -5.5 and spos.z < -6.5
		var in_security := spos.x < -2.0 and spos.x > -10.5 and spos.z >= -6.0 and spos.z <= 2.0
		var in_quarantine := spos.z < -20.0
		_expect(
			not in_decon and not in_security and not in_quarantine,
			"Stalker wake_from_breaker avoids locked Decon/Security/Quarantine (pos=%s)" % str(spos)
		)
		_expect(
			absf(spos.x) < 1.5 and spos.z <= -1.0 and spos.z >= -14.0,
			"Stalker wakes inside open Central Corridor Spine (pos=%s)" % str(spos)
		)
		_expect(
			not bool(stalker.call("_is_waypoint_accessible", Vector3(-18.0, 0.1, -12.5))),
			"WP_Decon_W blocked before Pos Keamanan unlocks"
		)
		_expect(
			not bool(stalker.call("_is_waypoint_accessible", Vector3(-5.8, 0.1, -2.0))),
			"WP_Security_C blocked before Pos Keamanan unlocks"
		)
		_expect(
			not bool(stalker.call("_is_waypoint_accessible", Vector3(0.0, 0.1, -22.5))),
			"WP_Quarantine_S blocked before Keycard"
		)
		_expect(
			(
				bool(stalker.call("_is_waypoint_accessible", Vector3(0.0, 0.1, -2.0)))
				and bool(stalker.call("_is_waypoint_accessible", Vector3(13.5, 0.1, 4.0)))
			),
			"WP_Spine_S and WP_Arsip_S remain accessible"
		)
		_expect(
			hub_east != null and hub_east.light_color.g > hub_east.light_color.r and hub_east.light_color.g > 0.8,
			"HubEastLight shows green guidance accent post-PowerBreaker"
		)
		_expect(
			bool(d_gen_decon.get("is_locked")) and bool(d_spine.get("is_locked")),
			"Decon doors remain locked after PowerBreaker"
		)
		var hint := str(d_gen_decon.call("get_interact_prompt", player))
		_expect(hint == "TERKUNCI: BUKA POS KEAMANAN DULU", "Decon locked hint points to Pos Keamanan")
		var unlocked := bool(d_sec.call("try_unlock_keypad", "0214"))
		_expect(unlocked, "Pos Keamanan unlocks with 0214")
		await process_frame
		_expect(
			not bool(d_gen_decon.get("is_locked")) and not bool(d_spine.get("is_locked")),
			"Decon doors unlock automatically after on_security_keypad_unlocked()"
		)
		_expect(
			(
				bool(stalker.call("_is_waypoint_accessible", Vector3(-18.0, 0.1, -12.5)))
				and bool(stalker.call("_is_waypoint_accessible", Vector3(-5.8, 0.1, -2.0)))
				and not bool(stalker.call("_is_waypoint_accessible", Vector3(0.0, 0.1, -22.5)))
			),
			"Decon and Security waypoints unlock after 0214 while Quarantine stays locked"
		)
		_expect(
			hub_east != null and hub_east.light_color.r > hub_east.light_color.g,
			"HubEastLight returns to warm base color after 0214"
		)

	# 3. FacilityMapCanvas lists all 11 doors and extends WORLD_MAX_Z for B-05
	var map_canvas := (
		hud.get_node_or_null("Root/FacilityMapOverlay/Margin/VBox/MapContentRow/MapColumn/FacilityMapCanvas")
		if hud != null
		else null
	)
	_expect(map_canvas != null, "FacilityMapCanvas exists")
	if map_canvas != null:
		var markers: Array = map_canvas.get("DOOR_MARKERS")
		_expect(markers.size() == 11, "FacilityMapCanvas tracks all 11 doors (%d)" % markers.size())
		var empty_ids: Array[String] = []
		map_canvas.call(
			"update_map_state",
			Vector3(0.0, 0.1, 15.0),
			Vector3(0.0, 0.0, -1.0),
			true,
			4,
			empty_ids,
			false,
			false,
			false,
			false,
			true,
			true
		)
		_expect(
			float(map_canvas.call("get_effective_world_max_z")) >= 48.0,
			"FacilityMapCanvas extends effective max Z for B-05"
		)

	# 4. Lift betrayal turns player camera toward +Z (Door_Escape_B05) and enables beacon
	if rm != null and player != null and fm != null:
		rm.set("lift_override_collected", true)
		rm.set("evacuation_active", true)
		var btn := fm.get_node_or_null("Markers/Interactables/ExtractButton") as Node3D
		if btn != null:
			player.global_position = btn.global_position + Vector3(-0.6, -1.2, 1.0)
		rm.call("request_extract")
		await process_frame
		await process_frame
		var cam := player.call("get_camera") as Camera3D
		var fwd_z := (-cam.global_transform.basis.z).z if cam != null else -1.0
		_expect(fwd_z > 0.9, "Lift betrayal rotates player camera toward +Z (fwd_z=%.2f)" % fwd_z)
		var beacon := fm.get_node_or_null("Lighting/B05DoorBeaconLight") as Light3D
		_expect(beacon != null and beacon.visible, "B05DoorBeaconLight visible after lift betrayal")

	root.remove_child(level)
	level.free()
	await process_frame
