extends SceneTree

var _passed: int = 0
var _failed: int = 0
var _intro_cb_called: bool = false


func _initialize() -> void:
	await _run_tests()
	print("Cinematic and locks tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _expect(condition: bool, label: String) -> void:
	if condition:
		_passed += 1
		print("PASS: %s" % label)
	else:
		_failed += 1
		push_error("FAIL: %s" % label)
		print("FAIL: %s" % label)


func _on_intro_done() -> void:
	_intro_cb_called = true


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
	var doors := fm.get_node_or_null("Markers/Interactables/Doors")
	var d_spine := doors.get_node_or_null("Door_Spine_Decon") if doors != null else null
	var d_gen_decon := doors.get_node_or_null("Door_Generator_Decon") if doors != null else null
	var d_sec := doors.get_node_or_null("Door_Security_Hub") if doors != null else null
	var breaker := fm.get_node_or_null("Markers/Interactables/PowerBreaker") as Node3D
	var player := level.get_node_or_null("PlayersContainer/Player") as Node3D
	var fl := level.get_node_or_null("Environment/ItemContainer/SharedFlashlight") as Node3D
	var stalker := level.get_node_or_null("Environment/EnemyContainer/ShyStalker") as Node3D
	var hud := level.get_node_or_null("GameHUD")
	var cd := level.get_node_or_null("CutsceneDirector")

	# 1. Security-locked Decon doors & keycard guard
	_expect(
		d_spine != null and bool(d_spine.get("requires_security_unlock")) and bool(d_spine.get("is_locked")),
		"Door_Spine_Decon exists, requires_security_unlock and starts locked"
	)
	_expect(
		(
			d_gen_decon != null
			and bool(d_gen_decon.get("requires_security_unlock"))
			and bool(d_gen_decon.get("is_locked"))
		),
		"Door_Generator_Decon requires_security_unlock and starts locked"
	)
	var kc_blocked := bool(rm.call("collect_quarantine_keycard", true))
	_expect(not kc_blocked, "collect_quarantine_keycard blocked when power_restored == false")

	# 2. Keypad rejects when power is off, succeeds after PowerBreaker; Decon unlocks only after keypad
	var kp_off := bool(d_sec.call("try_unlock_keypad", "0214"))
	var sec_prompt := str(d_sec.call("get_interact_prompt", player))
	_expect(not kp_off and sec_prompt.contains("GENERATOR"), "Keypad door rejects code and warns when power off")

	if player != null and breaker != null:
		player.global_position = breaker.global_position + Vector3(1.4, 0.0, 0.0)
		breaker.call("activate", player)
	await process_frame
	_expect(bool(rm.get("power_restored")), "PowerBreaker restores power")
	_expect(
		bool(d_spine.get("is_locked")) and bool(d_gen_decon.get("is_locked")),
		"Decon doors stay locked after PowerBreaker until Pos Keamanan unlocked"
	)
	_expect(
		not bool(rm.call("collect_quarantine_keycard", true)),
		"collect_quarantine_keycard blocked before Pos Keamanan keypad unlocked"
	)
	_expect(bool(d_sec.call("try_unlock_keypad", "0214")), "Keypad unlocks with 0214 once power restored")
	_expect(
		not bool(d_spine.get("is_locked")) and not bool(d_gen_decon.get("is_locked")),
		"Decon doors unlock after Pos Keamanan keypad unlocked"
	)
	_expect(
		bool(rm.call("collect_quarantine_keycard", true)),
		"collect_quarantine_keycard allowed after Pos Keamanan unlocked"
	)

	# 3. Dormant Subjek 09 wakes on proximity (<6m LOS) and on flashlight beam
	if player != null and stalker != null and fl != null:
		stalker.call("reset_for_new_round", Vector3(-5.0, 0.1, 6.0), 1.0, true)
		player.global_position = Vector3(-5.0, 0.1, 9.0)
		for _i in range(15):
			await physics_frame
		_expect(not bool(stalker.get("is_dormant")), "Dormant Subjek 09 wakes when player within 6m LOS")

		stalker.call("reset_for_new_round", Vector3(0.0, 0.1, -10.0), 1.0, true)
		player.global_position = Vector3(0.0, 0.1, 4.0)
		fl.call("force_drop")
		fl.set("freeze", true)
		fl.global_position = Vector3(0.0, 1.5, -2.5)
		fl.set("is_on", true)
		fl.set("battery", 100.0)
		fl.call("look_at", Vector3(0.0, 1.7, -10.0), Vector3.UP)
		for _i in range(15):
			await physics_frame
		_expect(
			not bool(stalker.get("is_dormant")) and int(stalker.get("current_state")) == 3,
			"Dormant Subjek 09 wakes and enters STUNNED_SHY on flashlight beam"
		)
		fl.set("freeze", false)

	# 4. CutsceneDirector synchronous headless completion & camera handoff
	_expect(cd != null, "CutsceneDirector exists under Level")
	if cd != null:
		_intro_cb_called = false
		cd.call("play_intro_cutscene", stalker, fm, Callable(self, "_on_intro_done"))
		_expect(not bool(cd.call("is_playing")), "CutsceneDirector completes synchronously in headless mode")
		_expect(_intro_cb_called, "CutsceneDirector invokes completion callback")
		var pcam := player.call("get_camera") as Camera3D
		_expect(pcam != null and pcam.current, "Player camera is current after cutscene")

	# 5. Minimalist HUD, short objective, facility_map size, and 02:14 note clarity
	await process_frame
	if hud != null:
		var ch := hud.get_node_or_null("Root/ControlsHint") as Control
		var obj_lbl := hud.get_node_or_null("Root/ObjectivePanel/Margin/VBox/ObjectiveTextLabel") as Label
		_expect(ch != null and not ch.visible, "ControlsHint hidden during gameplay")
		var words := obj_lbl.text.split(" ", false).size() if obj_lbl != null else 99
		_expect(words <= 9, "Objective text concise (%d words: '%s')" % [words, obj_lbl.text if obj_lbl else ""])

	var f := FileAccess.open("res://scenes/level/facility_map.tscn", FileAccess.READ)
	var sz := f.get_length() if f != null else 9999999
	var mtxt := f.get_as_text() if f != null else ""
	if f != null:
		f.close()
	_expect(sz < 250 * 1024, "facility_map.tscn stays compact (%d bytes)" % sz)
	_expect(
		"SEL JEBOL PUKUL:\n02:14\n" in mtxt or "SEL JEBOL PUKUL:\\n02:14\\n" in mtxt,
		"LoreNote log_03 isolates 02:14 on its own line"
	)

	root.remove_child(level)
	level.free()
	await process_frame
