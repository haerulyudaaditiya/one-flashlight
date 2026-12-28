extends SceneTree

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	_check_no_network_autoload()
	_check_no_rpc_annotations()
	await _check_single_player_level_boot()
	print("Single-player boot: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _expect(condition: bool, label: String) -> void:
	if condition:
		_passed += 1
		print("PASS: %s" % label)
	else:
		_failed += 1
		push_error("FAIL: %s" % label)
		print("FAIL: %s" % label)


func _check_no_network_autoload() -> void:
	var file := FileAccess.open("res://project.godot", FileAccess.READ)
	if file == null:
		_expect(false, "Open project.godot")
		return
	var text := file.get_as_text()
	file.close()
	_expect(not ("Network=" in text), "project.godot has no Network autoload")


func _check_no_rpc_annotations() -> void:
	var offenders: Array[String] = []
	_scan_dir_for_rpc("res://scripts", offenders)
	_expect(offenders.is_empty(), "No @rpc( in scripts/ (found: %s)" % ", ".join(offenders))


func _scan_dir_for_rpc(dir_path: String, offenders: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry := dir.get_next()
	while not entry.is_empty():
		if not entry.begins_with("."):
			var full_path := dir_path.path_join(entry)
			if dir.current_is_dir():
				_scan_dir_for_rpc(full_path, offenders)
			elif entry.ends_with(".gd"):
				var f := FileAccess.open(full_path, FileAccess.READ)
				if f != null:
					if "@rpc(" in f.get_as_text():
						offenders.append(full_path)
					f.close()
		entry = dir.get_next()
	dir.list_dir_end()


func _check_single_player_level_boot() -> void:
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

	var players_container := level.get_node_or_null("PlayersContainer")
	var item_container := level.get_node_or_null("Environment/ItemContainer")
	var enemy_container := level.get_node_or_null("Environment/EnemyContainer")

	var player_count := players_container.get_child_count() if players_container != null else 0
	_expect(player_count == 1, "Spawned exactly 1 Player (%d)" % player_count)

	var fl_count := 0
	if item_container != null:
		for child in item_container.get_children():
			if child.has_method("is_point_in_beam"):
				fl_count += 1
	_expect(fl_count == 1, "Spawned exactly 1 SharedFlashlight (%d)" % fl_count)

	var stalker_count := 0
	if enemy_container != null:
		for child in enemy_container.get_children():
			if child.has_method("wake_from_breaker"):
				stalker_count += 1
	_expect(stalker_count == 1, "Spawned exactly 1 ShyStalker (%d)" % stalker_count)

	root.remove_child(level)
	level.free()
	await process_frame
