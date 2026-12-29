extends SceneTree

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	_check_cutscene_constants()
	await _run_tests()
	print("Visual inventory health tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _expect(condition: bool, label: String) -> void:
	if condition:
		_passed += 1
		print("PASS: %s" % label)
	else:
		_failed += 1
		push_error("FAIL: %s" % label)
		print("FAIL: %s" % label)


func _check_cutscene_constants() -> void:
	var cd_script := load("res://scripts/level/cutscene_director.gd") as GDScript
	if cd_script == null:
		_expect(false, "Load cutscene_director.gd")
		return
	var c: Dictionary = cd_script.get_script_constant_map()
	_expect(int(c.get("INTRO_SHOT_COUNT", 0)) == 4, "CutsceneDirector.INTRO_SHOT_COUNT == 4")
	_expect(
		is_equal_approx(float(c.get("INTRO_LIFT_SHOT_DURATION", 0.0)), 2.5),
		"CutsceneDirector.INTRO_LIFT_SHOT_DURATION == 2.5"
	)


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

	# 1. MenuCamera3D faces down Spine corridor (-Z)
	var menu_cam := level.get_node_or_null("MenuCamera3D") as Camera3D
	if menu_cam != null:
		var fwd := -menu_cam.global_transform.basis.z.normalized()
		_expect(
			absf(menu_cam.global_position.x) < 1.0 and menu_cam.global_position.z > 0.0 and fwd.z < -0.9,
			"MenuCamera3D positioned in Spine facing -Z (pos=%s, fwd=%s)" % [str(menu_cam.global_position), str(fwd)]
		)
	else:
		_expect(false, "MenuCamera3D exists")

	level.call("start_single_player_game")
	await process_frame
	await process_frame

	var rm := level.get_node_or_null("RoundManager")
	var fm := level.get_node_or_null("Environment/FacilityMap") as Node3D
	var player := level.get_node_or_null("PlayersContainer/Player") as Node3D
	var hud := level.get_node_or_null("GameHUD")

	# 2. Redesigned End Screen (no TitlesPanel, no EndSignalLabel, clean GAME OVER & Victory titles)
	if hud != null:
		var titles_p := hud.get_node_or_null("Root/EndRoundOverlay/Center/EndPanel/Margin/VBox/TitlesPanel")
		var sig_lbl := hud.get_node_or_null("Root/EndRoundOverlay/Center/EndPanel/Margin/VBox/EndSignalLabel")
		_expect(titles_p == null and sig_lbl == null, "EndRoundOverlay removed TitlesPanel and EndSignalLabel")

		hud.call("show_end_round", false, 250, 600, 45.0, true, 0, 5, [], "lost_contact", 0, 3, false)
		var title_lbl := hud.get_node_or_null("Root/EndRoundOverlay/Center/EndPanel/Margin/VBox/TitleLabel") as Label
		_expect(title_lbl != null and title_lbl.text == "GAME OVER", "Game Over screen displays GAME OVER")

		hud.call("show_end_round", true, 900, 600, 95.0, true, 1, 5, [], "transmission", 2, 3, true)
		var footer_lbl := hud.get_node_or_null("Root/EndRoundOverlay/EndFooterLabel") as Label
		_expect(
			title_lbl != null and title_lbl.text == "TRANSMISI TERBUKA" and footer_lbl != null and footer_lbl.visible,
			"Victory True Ending displays TRANSMISI TERBUKA and subtle footer"
		)
		hud.call("hide_end_round")

	# 3. LootDepositBox removed & exactly 3 MedkitPickup nodes present
	_expect(
		fm.get_node_or_null("Markers/Interactables/LootDepositBox") == null,
		"LootDepositBox removed from facility_map.tscn"
	)
	var medkits_root := fm.get_node_or_null("Markers/Interactables/Medkits")
	var mk_count := medkits_root.get_child_count() if medkits_root != null else 0
	_expect(mk_count == 3, "Exactly 3 MedkitPickup nodes in facility_map.tscn (%d)" % mk_count)

	# 4. StoryFile goes directly into 8-slot Inventory and updates progress
	if rm != null and fm != null and player != null:
		rm.set("current_act", 2)
		var sf := fm.get_node_or_null("Markers/StoryFiles/StoryFile_Archive") as Node3D
		if sf != null:
			player.global_position = sf.global_position + Vector3(0.5, 0.0, 0.0)
			rm.call("collect_story_file", "file_server_log")
		_expect(
			bool(player.call("has_inventory_item", "file_server_log")) and int(rm.call("get_evidence_count")) == 1,
			"StoryFile enters 8-slot Inventory and increments evidence count"
		)

	# 5. Medkit pickup, cancel-on-hit preserves medkit, and 1.8s heal restores +50 HP
	if player != null and medkits_root != null and mk_count >= 1:
		var mk := medkits_root.get_child(0) as Node3D
		player.global_position = mk.global_position + Vector3(0.4, 0.0, 0.0)
		var picked := bool(mk.call("try_pickup", player))
		_expect(
			picked and int(player.call("count_inventory_item", "medkit")) == 1, "MedkitPickup adds medkit to inventory"
		)

		# 3-hit health progression + NO Lift auto-heal
		rm.call("handle_player_hit_by_enemy", Vector3(0.0, 0.1, -2.0))
		_expect(
			(
				int(player.get("health")) == 65
				and not bool(player.call("is_critically_injured"))
				and int(rm.get("round_state")) == 1
			),
			"Hit 1: 100 -> 65 HP (not critical, still PLAYING)"
		)
		# Enter Safe Lift -> must NOT auto-heal
		player.global_position = Vector3(0.0, 0.1, 15.0)
		for _i in range(10):
			await physics_frame
		_expect(int(player.get("health")) == 65, "Safe Lift does NOT auto-heal player (stays 65 HP)")

		# Move out of Lift, start healing, hit cancels heal WITHOUT consuming medkit
		player.global_position = Vector3(0.0, 0.1, 0.0)
		player.set("_invulnerable_timer", 0.0)
		_expect(bool(player.call("start_healing")), "start_healing() succeeds with medkit at 65 HP")
		rm.call("handle_player_hit_by_enemy", Vector3(0.0, 0.1, -2.0))
		_expect(
			(
				not bool(player.get("is_healing"))
				and int(player.call("count_inventory_item", "medkit")) == 1
				and int(player.get("health")) == 30
				and bool(player.call("is_critically_injured"))
			),
			"Hit 2 cancels heal without consuming medkit: 65 -> 30 HP (critical)"
		)

		# Now complete 1.8s heal -> consumes medkit, 30 -> 80 HP
		_expect(bool(player.call("start_healing")), "start_healing() succeeds at 30 HP")
		for _i in range(120):
			await physics_frame
			if not bool(player.get("is_healing")):
				break
		_expect(
			(
				int(player.get("health")) == 80
				and int(player.call("count_inventory_item", "medkit")) == 0
				and not bool(player.call("is_critically_injured"))
			),
			"Completed 1.8s heal restores +50 HP (30 -> 80) and consumes 1 medkit"
		)

		# Hit 3 from critical state triggers GAME_OVER (0 HP)
		player.set("_invulnerable_timer", 0.0)
		player.call("take_damage", 50)
		rm.call("handle_player_hit_by_enemy", Vector3(0.0, 0.1, -2.0))
		_expect(
			int(player.get("health")) == 0 and int(rm.get("round_state")) == 3,
			"Lethal hit drops HP to 0 and triggers GAME_OVER"
		)

	# 6. start_new_round resets health, inventory, and medkits
	if rm != null and player != null:
		rm.call("start_new_round")
		_expect(
			(
				int(player.get("health")) == 100
				and int(player.call("count_inventory_item", "medkit")) == 0
				and int(player.call("count_inventory_category", "evidence")) == 0
			),
			"start_new_round resets health to 100 and clears inventory"
		)

	# 7. facility_map.tscn stays under 250 KB
	var f := FileAccess.open("res://scenes/level/facility_map.tscn", FileAccess.READ)
	var sz := f.get_length() if f != null else 9999999
	if f != null:
		f.close()
	_expect(sz < 250 * 1024, "facility_map.tscn stays under 250 KB (%d bytes)" % sz)

	root.remove_child(level)
	level.free()
	await process_frame
