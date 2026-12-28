extends SceneTree

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	_check_static_invariants()
	await _check_progression_flow()
	print("Puzzle story ch1 tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _expect(condition: bool, label: String) -> void:
	if condition:
		_passed += 1
		print("PASS: %s" % label)
	else:
		_failed += 1
		push_error("FAIL: %s" % label)
		print("FAIL: %s" % label)


func _check_static_invariants() -> void:
	var rm_script := load("res://scripts/level/round_manager.gd") as GDScript
	var rm_c: Dictionary = rm_script.get_script_constant_map() if rm_script != null else {}
	_expect(is_equal_approx(float(rm_c.get("TRANSMISSION_DURATION", 0.0)), 8.0), "TRANSMISSION_DURATION == 8.0")
	_expect(is_equal_approx(float(rm_c.get("EVACUATION_DURATION", 0.0)), 75.0), "EVACUATION_DURATION == 75.0")

	var fl_script := load("res://scripts/items/shared_flashlight.gd") as GDScript
	var fl_c: Dictionary = fl_script.get_script_constant_map() if fl_script != null else {}
	_expect(float(fl_c.get("MIN_FLICKER_INTENSITY", 0.0)) >= 0.35, "MIN_FLICKER_INTENSITY >= 0.35")

	var sm_script := load("res://scripts/autoload/settings_manager.gd") as GDScript
	var sm_c: Dictionary = sm_script.get_script_constant_map() if sm_script != null else {}
	_expect(sm_c.has("DEFAULT_REDUCE_CAMERA_SHAKE"), "SettingsManager has DEFAULT_REDUCE_CAMERA_SHAKE")

	var kp_packed := load("res://scenes/ui/keypad_modal.tscn") as PackedScene
	var kp_inst := kp_packed.instantiate() if kp_packed != null else null
	_expect(kp_inst != null, "keypad_modal.tscn instantiates cleanly")
	if kp_inst != null:
		kp_inst.free()

	var tut_f := FileAccess.open("res://scenes/ui/tutorial_modal.tscn", FileAccess.READ)
	var tut_txt := tut_f.get_as_text() if tut_f != null else ""
	if tut_f != null:
		tut_f.close()
	_expect(not ("Sorot 3 detik" in tut_txt), "tutorial_modal has no outdated 'Sorot 3 detik'")
	_expect(not ("+500" in tut_txt), "tutorial_modal has no outdated '+500'")

	var map_f := FileAccess.open("res://scenes/level/facility_map.tscn", FileAccess.READ)
	var map_txt := map_f.get_as_text() if map_f != null else ""
	if map_f != null:
		map_f.close()
	_expect(not ("lantai dua" in map_txt), "facility_map has no contradiction 'lantai dua'")
	_expect(not ("biaya lembur" in map_txt), "facility_map has no contradiction 'biaya lembur'")
	_expect("02:14" in map_txt, "facility_map contains keypad clue '02:14'")


func _check_progression_flow() -> void:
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
	var player := level.get_node_or_null("PlayersContainer/Player") as Node3D
	var doors := level.get_node_or_null("Environment/FacilityMap/Markers/Interactables/Doors")
	var breaker := level.get_node_or_null("Environment/FacilityMap/Markers/Interactables/PowerBreaker") as Node3D
	var sec_door := doors.get_node_or_null("Door_Security_Hub") if doors != null else null
	var gen_sec_door := doors.get_node_or_null("Door_Generator_Security") if doors != null else null
	var lab_door := doors.get_node_or_null("Door_LabB04") if doors != null else null
	var lab_west := doors.get_node_or_null("Door_LabB04_West") if doors != null else null

	# 1. Instant-win exploit closed
	rm.set("current_score", 900)
	_expect(not bool(rm.call("can_extract_now")), "can_extract_now() false at score 900 before LiftOverride")

	# 2. PowerBreaker advances act but keeps Quarantine locked
	if player != null and breaker != null:
		player.global_position = breaker.global_position + Vector3(1.5, 0.0, 0.0)
		breaker.call("activate", player)
	await process_frame
	_expect(bool(breaker.get("is_activated")), "PowerBreaker activates")
	_expect(int(rm.get("current_act")) >= 2, "PowerBreaker advances current_act >= 2")
	_expect(bool(lab_door.get("is_locked")), "Door_LabB04 stays locked after PowerBreaker")

	# 3. Keypad door rejects 1234 and opens with 0214
	_expect(bool(sec_door.get("requires_keypad")) and bool(sec_door.get("is_locked")), "Security door requires keypad")
	var bad_ok := bool(sec_door.call("try_unlock_keypad", "1234"))
	_expect(not bad_ok and bool(sec_door.get("is_locked")), "Keypad rejects wrong code 1234")
	var good_ok := bool(sec_door.call("try_unlock_keypad", "0214"))
	_expect(good_ok and not bool(sec_door.get("is_locked")), "Keypad unlocks Door_Security_Hub with 0214")
	_expect(not bool(gen_sec_door.get("is_locked")), "Keypad also unlocks Door_Generator_Security")

	# 4. Quarantine Keycard unlocks Quarantine doors, Lift still locked
	var kc_ok := bool(rm.call("collect_quarantine_keycard", true))
	_expect(kc_ok and bool(rm.get("has_quarantine_keycard")), "QuarantineKeycard collected")
	_expect(not bool(lab_door.get("is_locked")) and not bool(lab_west.get("is_locked")), "Quarantine doors unlocked")
	_expect(not bool(rm.call("can_extract_now")), "can_extract_now() still false before LiftOverride")

	# 5. LiftOverride triggers 75s evacuation and enables extract
	var ov_ok := bool(rm.call("collect_lift_override", true))
	_expect(ov_ok and bool(rm.get("lift_override_collected")), "LiftOverride collected")
	_expect(bool(rm.get("evacuation_active")), "Evacuation activated by LiftOverride")
	_expect(float(rm.get("evacuation_timer")) >= 74.0, "Evacuation timer starts at 75.0s")
	_expect(bool(rm.call("can_extract_now")), "can_extract_now() true after LiftOverride")

	# 6. Extract triggers lift betrayal -> Escape Tunnel B-05 -> VICTORY
	var btn := level.get_node_or_null("Environment/FacilityMap/Markers/Interactables/ExtractButton") as Node3D
	if player != null and btn != null:
		player.global_position = btn.global_position + Vector3(-0.6, -1.2, 1.0)
	rm.call("request_extract")
	_expect(bool(rm.get("escape_b05_active")), "request_extract activates escape_b05_active")
	rm.call("complete_escape_b05")
	_expect(int(rm.get("round_state")) == 2, "complete_escape_b05 sets round_state == VICTORY")

	root.remove_child(level)
	level.free()
	await process_frame
