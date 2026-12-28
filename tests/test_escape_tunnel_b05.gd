extends SceneTree

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	await _run_tests()
	print("Escape Tunnel B-05 tests: %d passed, %d failed" % [_passed, _failed])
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
	var fm := level.get_node_or_null("Environment/FacilityMap") as Node3D
	var player := level.get_node_or_null("PlayersContainer/Player") as Node3D
	var stalker := level.get_node_or_null("Environment/EnemyContainer/ShyStalker") as Node3D
	var b05_door := fm.get_node_or_null("Markers/Interactables/Doors/Door_Escape_B05")
	var b05_exit := fm.get_node_or_null("Markers/EscapeB05Markers/EscapeExitTrigger") as Area3D
	var b05_rev := fm.get_node_or_null("Zones/TunnelB05ReverbZone") as Area3D
	var b05_probe := level.get_node_or_null("Environment/TunnelB05ReflectionProbe")

	# 1. Structure checks
	_expect(b05_door != null and bool(b05_door.get("is_locked")), "Door_Escape_B05 exists and starts locked")
	_expect(b05_exit != null, "EscapeExitTrigger exists")
	_expect(b05_rev != null and b05_rev.monitorable, "TunnelB05ReverbZone exists with monitorable == true")
	_expect(b05_probe != null, "TunnelB05ReflectionProbe exists")

	# 2. Continuous NavMesh path from Hub through Lift & Ramp to B-05 Exit Shaft
	await physics_frame
	await physics_frame
	var hub_w := fm.get_node_or_null("Markers/EnemyPatrolWaypoints/WP_Hub_W") as Marker3D
	var map_rid: RID = (level as Node3D).get_world_3d().navigation_map
	var exit_pos := Vector3(0.0, -2.3, 47.8)
	var path := NavigationServer3D.map_get_path(map_rid, hub_w.global_position, exit_pos, true)
	var end_dist := path[path.size() - 1].distance_to(exit_pos) if not path.is_empty() else 999.0
	_expect(
		not path.is_empty() and end_dist < 1.5,
		"Continuous NavMesh path from Hub to B-05 Exit (end_dist=%.2fm, pts=%d)" % [end_dist, path.size()]
	)

	# 3. Fair combat: ATTACK_WINDUP before damage + Hit 1 invulnerability & stagger
	if player != null and stalker != null and rm != null:
		stalker.call("reset_for_new_round", Vector3(0.0, 0.1, -6.0), 1.0, false)
		player.global_position = Vector3(0.0, 0.1, -4.4)
		stalker.call("change_state", 2)  # CHASE
		await physics_frame
		await physics_frame
		_expect(
			int(stalker.get("current_state")) == 6 and not bool(player.get("solo_injured")),
			"Stalker enters ATTACK_WINDUP (6) without 0-frame instant hit"
		)

		rm.call("handle_player_hit_by_enemy", stalker.global_position)
		_expect(bool(player.get("solo_injured")), "Hit 1 sets solo_injured == true")
		_expect(bool(player.call("is_invulnerable")), "Hit 1 grants invulnerability window")
		_expect(int(stalker.get("current_state")) == 4, "Hit 1 staggers stalker into RETREAT (4)")

	# 4. Lift betrayal -> B-05 escape -> VICTORY -> reset
	if rm != null and player != null:
		rm.set("lift_override_collected", true)
		rm.set("evacuation_active", true)
		var btn := fm.get_node_or_null("Markers/Interactables/ExtractButton") as Node3D
		if btn != null:
			player.global_position = btn.global_position + Vector3(-0.6, -1.2, 1.0)
		rm.call("request_extract")
		_expect(bool(rm.get("escape_b05_active")), "request_extract triggers escape_b05_active")
		_expect(not bool(b05_door.get("is_locked")), "Door_Escape_B05 unlocked on lift betrayal")
		_expect(
			not bool(rm.call("is_position_in_safe_zone", Vector3(0.0, 0.1, 15.0))),
			"SafeZone disabled during escape_b05_active"
		)
		rm.call("complete_escape_b05")
		_expect(int(rm.get("round_state")) == 2, "complete_escape_b05 sets round_state == VICTORY")
		rm.call("start_new_round")
		_expect(not bool(rm.get("escape_b05_active")), "start_new_round resets escape_b05_active")
		_expect(bool(b05_door.get("is_locked")), "start_new_round re-locks Door_Escape_B05")

	# 5. File size check
	var f := FileAccess.open("res://scenes/level/facility_map.tscn", FileAccess.READ)
	var sz := f.get_length() if f != null else 9999999
	if f != null:
		f.close()
	_expect(sz < 250 * 1024, "facility_map.tscn stays under 250 KB (%d bytes)" % sz)

	root.remove_child(level)
	level.free()
	await process_frame
