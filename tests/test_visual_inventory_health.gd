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

	# 7. Item precision (AABB grounding), no overlap < 0.80m, ExtractButton, Options, Inventory preview & Focus
	await process_frame
	await physics_frame
	var supports: Array[Dictionary] = []
	for node in fm.find_children("*", "Node3D", true, false):
		var n3 := node as Node3D
		if n3.name.begins_with("Nav_"):
			continue
		if (
			n3.name.begins_with("ClinicTable")
			or n3.name.begins_with("SecurityDesk")
			or n3.name.begins_with("ArsipDesk")
			or n3.name.begins_with("QuarantineConsole")
		):
			for mi in n3.find_children("*", "MeshInstance3D", true, false):
				var m3 := mi as MeshInstance3D
				if m3.visible and m3.mesh != null and m3.name == "metal_office_desk":
					var wa := _world_aabb(m3)
					supports.append({"name": n3.name, "min": wa.position, "max": wa.end})
	var bad_gaps: Array[String] = []
	var inter_points: Array[Dictionary] = []
	for node in fm.find_children("*", "Node3D", true, false):
		var n3 := node as Node3D
		var sc: Script = n3.get_script()
		var sc_path := sc.resource_path if sc != null else ""
		var is_check := (
			sc_path.ends_with("medkit_pickup.gd")
			or sc_path.ends_with("lore_note.gd")
			or sc_path.ends_with("quest_key_item.gd")
		)
		if not is_check:
			continue
		inter_points.append({"name": n3.name, "pos": n3.global_position})
		var min_y := INF
		for mi in n3.find_children("*", "MeshInstance3D", true, false):
			var m3 := mi as MeshInstance3D
			if m3.mesh != null:
				min_y = minf(min_y, _world_aabb(m3).position.y)
		if n3.name == "LoreNote_Gudang":
			var barrel_gap := absf(min_y - 0.88)
			if barrel_gap > 0.02:
				bad_gaps.append("%s(gap=%.3f)" % [n3.name, min_y - 0.88])
			continue
		var sup_top := 0.0
		var p := n3.global_position
		for s in supports:
			var smin: Vector3 = s["min"]
			var smax: Vector3 = s["max"]
			if p.x >= smin.x and p.x <= smax.x and p.z >= smin.z and p.z <= smax.z:
				sup_top = maxf(sup_top, smax.y)
		var gap := min_y - sup_top
		if gap > 0.02 or gap < -0.01:
			bad_gaps.append("%s(gap=%.3f)" % [n3.name, gap])
	_expect(bad_gaps.is_empty(), "All table/floor items grounded (bad=%s)" % ", ".join(bad_gaps))
	_expect(
		fm.find_child("GudangNoteTray", true, false) == null, "Floating GudangNoteTray removed from EnvironmentalProps"
	)
	var close_pairs: Array[String] = []
	for i in range(inter_points.size()):
		for j in range(i + 1, inter_points.size()):
			var d := (inter_points[i]["pos"] as Vector3).distance_to(inter_points[j]["pos"] as Vector3)
			if d < 0.80:
				close_pairs.append("%s<->%s(%.2fm)" % [inter_points[i]["name"], inter_points[j]["name"], d])
	_expect(close_pairs.is_empty(), "No pickup/note pair closer than 0.80m (bad=%s)" % ", ".join(close_pairs))

	var ext_btn := fm.get_node_or_null("Markers/Interactables/ExtractButton")
	_expect(
		(
			ext_btn != null
			and ext_btn.get_node_or_null("Label") == null
			and ext_btn.get_node_or_null("LedLocked") != null
			and ext_btn.get_node_or_null("LedReady") != null
		),
		"ExtractButton uses diegetic LED panel with no floating Label3D"
	)

	var sm := root.get_node_or_null("SettingsManager")
	var prev_bri := 0.5
	if sm != null:
		prev_bri = float(sm.get("brightness"))
		sm.call("set_brightness", 0.5, false)
	var opt_packed := load("res://scenes/ui/options_modal.tscn") as PackedScene
	var opt := opt_packed.instantiate() as Control
	root.add_child(opt)
	var bri_slider := opt.get_node_or_null("Center/Panel/Margin/VBox/BrightnessRow/BrightnessSlider") as HSlider
	var bri_label := opt.get_node_or_null("Center/Panel/Margin/VBox/BrightnessRow/BrightnessValue") as Label
	var bri_ok := (
		bri_slider != null
		and bri_label != null
		and is_equal_approx(bri_slider.min_value, 0.0)
		and is_equal_approx(bri_slider.max_value, 1.0)
		and is_equal_approx(bri_slider.value, 0.5)
	)
	if bri_ok:
		bri_slider.value = 0.0
		bri_ok = bri_label.text == "0%"
		bri_slider.value = 0.5
		bri_ok = bri_ok and bri_label.text == "50%"
		bri_slider.value = 1.0
		bri_ok = bri_ok and bri_label.text == "100%"
	_expect(bri_ok, "OptionsModal brightness slider maps 0%..100% with default 50%")
	opt.queue_free()
	if sm != null:
		sm.call("set_brightness", prev_bri, false)

	if hud != null:
		var slot_grid := hud.get_node_or_null("Root/InventoryOverlay/Center/Panel/Margin/VBox/Body/SlotGrid")
		var preview_vp := (
			(
				hud
				. get_node_or_null(
					"Root/InventoryOverlay/Center/Panel/Margin/VBox/Body/DetailPanel/Margin/VBox/PreviewContainer/PreviewViewport"
				)
			)
			as SubViewport
		)
		var slot_icons_ok := slot_grid != null and slot_grid.get_child_count() == 8
		if slot_icons_ok:
			for ch in slot_grid.get_children():
				if ch.find_children("*", "TextureRect", true, false).is_empty():
					slot_icons_ok = false
		_expect(
			slot_icons_ok and preview_vp != null and preview_vp.process_mode == Node.PROCESS_MODE_ALWAYS,
			"InventoryOverlay has 8 icon slots and PROCESS_MODE_ALWAYS SubViewport preview"
		)
		hud.call("open_inventory", [{"id": "medkit", "name": "Kotak P3K", "category": "consumable"}], 65, 100, false)
		var first_icon := slot_grid.get_child(0).find_children("*", "TextureRect", true, false)[0] as TextureRect
		_expect(first_icon.texture != null, "Populated medkit slot renders non-null TextureRect icon")
		hud.call("close_inventory")

	var kp_packed := load("res://scenes/ui/keypad_modal.tscn") as PackedScene
	var kp_vp := SubViewport.new()
	kp_vp.size = Vector2i(1280, 720)
	root.add_child(kp_vp)
	var kp := kp_packed.instantiate() as Control
	kp_vp.add_child(kp)
	kp.call("open_for_door", null)
	await process_frame
	await process_frame
	var kp_focus := kp_vp.gui_get_focus_owner()
	_expect(kp_focus != null and kp_focus.name == "Btn1", "KeypadModal focuses Btn1 on open")
	kp_vp.queue_free()

	var cred_packed := load("res://scenes/ui/credits_modal.tscn") as PackedScene
	var cred := cred_packed.instantiate() as Control
	_expect(cred.process_mode == Node.PROCESS_MODE_ALWAYS, "CreditsModal uses PROCESS_MODE_ALWAYS")
	cred.free()

	# 8. facility_map.tscn stays under 250 KB
	var f := FileAccess.open("res://scenes/level/facility_map.tscn", FileAccess.READ)
	var sz := f.get_length() if f != null else 9999999
	if f != null:
		f.close()
	_expect(sz < 250 * 1024, "facility_map.tscn stays under 250 KB (%d bytes)" % sz)

	root.remove_child(level)
	level.free()
	await process_frame


func _world_aabb(mi: MeshInstance3D) -> AABB:
	var aabb := mi.mesh.get_aabb()
	var xf := mi.global_transform
	var mn := Vector3(INF, INF, INF)
	var mx := Vector3(-INF, -INF, -INF)
	for i in range(8):
		var c: Vector3 = xf * aabb.get_endpoint(i)
		mn = Vector3(minf(mn.x, c.x), minf(mn.y, c.y), minf(mn.z, c.z))
		mx = Vector3(maxf(mx.x, c.x), maxf(mx.y, c.y), maxf(mx.z, c.z))
	return AABB(mn, mx - mn)
