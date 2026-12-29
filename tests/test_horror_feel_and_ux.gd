extends SceneTree

var _passed: int = 0
var _failed: int = 0
var _encounter_cb_called: bool = false


func _initialize() -> void:
	_check_settings_and_options()
	_check_tutorial_and_stalker_constants()
	await _check_gameplay_hud_notes_and_cutscene()
	print("Horror feel and UX tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _expect(condition: bool, label: String) -> void:
	if condition:
		_passed += 1
		print("PASS: %s" % label)
	else:
		_failed += 1
		push_error("FAIL: %s" % label)
		print("FAIL: %s" % label)


func _on_first_encounter_done() -> void:
	_encounter_cb_called = true


func _check_settings_and_options() -> void:
	var settings_script := load("res://scripts/autoload/settings_manager.gd") as GDScript
	if settings_script == null:
		_expect(false, "Load settings_manager.gd")
		return
	var c: Dictionary = settings_script.get_script_constant_map()
	_expect(is_equal_approx(float(c.get("DEFAULT_MASTER_VOLUME", 0.0)), 1.0), "Default master volume is 1.0")
	_expect(is_equal_approx(float(c.get("DEFAULT_BGM_VOLUME", 0.0)), 1.0), "Default BGM volume is 1.0")
	_expect(is_equal_approx(float(c.get("DEFAULT_SFX_VOLUME", 0.0)), 1.0), "Default SFX volume is 1.0")
	var sens_vals: Array = c.get("SENSITIVITY_PRESET_VALUES", [])
	_expect(sens_vals.size() == 4, "SettingsManager has 4 sensitivity presets")

	var opt_packed := load("res://scenes/ui/options_modal.tscn") as PackedScene
	if opt_packed == null:
		_expect(false, "Load options_modal.tscn")
		return
	var opt := opt_packed.instantiate()
	var sens_opt := opt.get_node_or_null("Center/Panel/Margin/VBox/SensitivityRow/SensitivityOption") as OptionButton
	_expect(sens_opt != null and sens_opt.item_count == 4, "SensitivityOption is OptionButton with 4 presets")

	var bri_val := opt.get_node_or_null("Center/Panel/Margin/VBox/BrightnessRow/BrightnessValue") as Label
	_expect(
		bri_val != null and bri_val.text.ends_with("%") and not ("." in bri_val.text),
		"BrightnessValue shows integer percentage ('%s')" % (bri_val.text if bri_val else "")
	)

	var psx_check := opt.get_node_or_null("Center/Panel/Margin/VBox/PsxRow/PsxFilterCheck") as CheckBox
	var shake_check := opt.get_node_or_null("Center/Panel/Margin/VBox/ReduceShakeRow/ReduceShakeCheck") as CheckBox
	_expect(
		psx_check != null and not ("(" in psx_check.text) and not (")" in psx_check.text),
		"Filter Sinematik checkbox has no parentheses ('%s')" % (psx_check.text if psx_check else "")
	)
	_expect(
		shake_check != null and not ("(" in shake_check.text) and not (")" in shake_check.text),
		"Kurangi Guncangan Kamera checkbox has no parentheses ('%s')" % (shake_check.text if shake_check else "")
	)
	opt.free()


func _check_tutorial_and_stalker_constants() -> void:
	var f_tut := FileAccess.open("res://scenes/ui/tutorial_modal.tscn", FileAccess.READ)
	var tut_txt := f_tut.get_as_text() if f_tut != null else ""
	if f_tut != null:
		f_tut.close()
	_expect(
		not ("Dossier" in tut_txt) and ('"Tab"' in tut_txt) and ('"H"' in tut_txt),
		"tutorial_modal.tscn lists Tab Inventory, H Medkit and removes Dossier"
	)

	var stalker_script := load("res://scripts/enemies/shy_stalker.gd") as GDScript
	if stalker_script == null:
		_expect(false, "Load shy_stalker.gd")
		return
	var sc: Dictionary = stalker_script.get_script_constant_map()
	var patrol_spd := float(sc.get("SPEED_PATROL", 99.0))
	var dark_rng := float(sc.get("DETECT_RANGE_DARK", 99.0))
	var lit_rng := float(sc.get("DETECT_RANGE_LIT", 0.0))
	var lunge_dur := float(sc.get("ATTACK_LUNGE_DURATION", 0.0))
	_expect(patrol_spd <= 2.2, "ShyStalker.SPEED_PATROL (%.2f) <= 2.2" % patrol_spd)
	_expect(dark_rng < lit_rng, "ShyStalker.DETECT_RANGE_DARK (%.1f) < DETECT_RANGE_LIT (%.1f)" % [dark_rng, lit_rng])
	_expect(lunge_dur > 0.0, "ShyStalker.ATTACK_LUNGE_DURATION (%.2f) > 0.0" % lunge_dur)


func _check_gameplay_hud_notes_and_cutscene() -> void:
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

	var hud := level.get_node_or_null("GameHUD")
	var rm := level.get_node_or_null("RoundManager")
	var fm := level.get_node_or_null("Environment/FacilityMap") as Node3D
	var player := level.get_node_or_null("PlayersContainer/Player") as Node3D
	var stalker := level.get_node_or_null("Environment/EnemyContainer/ShyStalker") as Node3D
	var cd := level.get_node_or_null("CutsceneDirector")

	# 1. Gameplay HUD hides SKOR
	var score_lbl := hud.get_node_or_null("Root/ScorePanel/Margin/VBox/ScoreLabel") as Label if hud else null
	_expect(
		score_lbl != null and not score_lbl.text.to_upper().contains("SKOR"),
		"Gameplay ScoreLabel hides SKOR ('%s')" % (score_lbl.text if score_lbl else "")
	)

	# 2. End Screen has no TitlesPanel and shows subtle Skor/Waktu footer on Victory
	if hud != null:
		hud.call("show_end_round", true, 1600, 600, 120.0, true, 2, 5, [], "transmission", 3, 3, true)
		var titles_p := hud.get_node_or_null("Root/EndRoundOverlay/Center/EndPanel/Margin/VBox/TitlesPanel")
		var footer_lbl := hud.get_node_or_null("Root/EndRoundOverlay/EndFooterLabel") as Label
		var ftxt := footer_lbl.text if footer_lbl != null else ""
		_expect(
			titles_p == null and ftxt.contains("Skor:") and ftxt.contains("Waktu:"),
			"End Screen removes TitlesPanel and shows Skor/Waktu footer"
		)
		hud.call("hide_end_round")

	# 3. [M] FacilityMapOverlay is pure blueprint map (no NotesColumn); log_03 still recorded
	if rm != null and fm != null and player != null and hud != null:
		var log3 := fm.get_node_or_null("Markers/LoreNotes/Log_03") as Node3D
		if log3 == null:
			var lore_root := fm.get_node_or_null("Markers/LoreNotes")
			if lore_root != null:
				for ch in lore_root.get_children():
					if str(ch.get("note_id")) == "log_03":
						log3 = ch as Node3D
						break
		if log3 != null:
			player.global_position = log3.global_position + Vector3(0.5, 0.0, 0.0)
			rm.call("collect_lore_note", "log_03")
		var map_hdr := hud.get_node_or_null("Root/FacilityMapOverlay/Margin/VBox/MapHeader") as Label
		var notes_col := hud.get_node_or_null("Root/FacilityMapOverlay/Margin/VBox/MapContentRow/NotesColumn")
		_expect(
			notes_col == null and map_hdr != null and map_hdr.text == "DENAH FASILITAS",
			"FacilityMapOverlay is pure blueprint map with clean header"
		)
		_expect(bool(rm.call("is_lore_collected", "log_03")), "log_03 still recorded in RoundManager")

	# 3b. Tactical tubular PBR flashlight replaces vintage lantern and keeps BeamConeMesh off
	var fl := level.get_node_or_null("Environment/ItemContainer/SharedFlashlight") as Node3D
	if fl != null:
		fl.set("is_on", true)
		fl.set("battery", 100.0)
		await process_frame
		var ph := fl.get_node_or_null("VisualPivot/ModelRoot/PolyHavenFlashlight")
		var cone := fl.get_node_or_null("BeamConeMesh") as Node3D
		var body_mesh := fl.get_node_or_null("VisualPivot/ModelRoot/BodyMesh") as MeshInstance3D
		var head_mesh := fl.get_node_or_null("VisualPivot/ModelRoot/HeadMesh") as MeshInstance3D
		var lens := fl.get_node_or_null("VisualPivot/ModelRoot/LensMesh") as Node3D
		var bled := fl.get_node_or_null("VisualPivot/ModelRoot/BatteryLedMesh") as Node3D
		var body_mat := body_mesh.get_active_material(0) as StandardMaterial3D if body_mesh != null else null
		_expect(
			(
				ph == null
				and cone != null
				and not cone.visible
				and body_mesh != null
				and body_mesh.visible
				and head_mesh != null
				and head_mesh.visible
				and lens != null
				and lens.visible
				and bled != null
				and bled.visible
				and body_mat != null
				and body_mat.metallic >= 0.70
				and body_mat.roughness <= 0.40
			),
			"SharedFlashlight uses tactical tubular PBR body and hides BeamConeMesh"
		)

	# 4. EyeGlintRoot exists on Subjek 09
	var eye_glint := stalker.get_node_or_null("VisualPivot/ModelRoot/EyeGlintRoot") if stalker else null
	_expect(eye_glint != null, "ShyStalker has EyeGlintRoot under ModelRoot")

	# 5. First encounter cutscene finishes synchronously in headless
	if cd != null and stalker != null and player != null:
		_encounter_cb_called = false
		cd.call("play_first_encounter_cutscene", stalker, player, Callable(self, "_on_first_encounter_done"))
		_expect(
			not bool(cd.call("is_playing")) and _encounter_cb_called,
			"FirstEncounter cutscene finishes synchronously and invokes callback"
		)

	# 6. facility_map.tscn stays under 250 KB
	var f := FileAccess.open("res://scenes/level/facility_map.tscn", FileAccess.READ)
	var sz := f.get_length() if f != null else 9999999
	if f != null:
		f.close()
	_expect(sz < 250 * 1024, "facility_map.tscn stays under 250 KB (%d bytes)" % sz)

	root.remove_child(level)
	level.free()
	await process_frame
