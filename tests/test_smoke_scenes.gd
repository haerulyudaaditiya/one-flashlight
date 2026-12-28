extends SceneTree

const SCENES: Array[String] = [
	"res://scenes/ui/main_menu_ui.tscn",
	"res://scenes/level/level.tscn",
	"res://scenes/level/facility_map.tscn",
	"res://scenes/level/player.tscn",
	"res://scenes/enemies/shy_stalker.tscn",
	"res://scenes/items/shared_flashlight.tscn",
]

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	for path: String in SCENES:
		if not _check_scene(path):
			_failed += 1
		else:
			_passed += 1
	print("Smoke scenes: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check_scene(path: String) -> bool:
	if not ResourceLoader.exists(path):
		push_error("FAIL: Missing scene file %s" % path)
		print("FAIL: %s (not found)" % path)
		return false
	var packed := load(path) as PackedScene
	if packed == null:
		push_error("FAIL: Could not load PackedScene %s" % path)
		print("FAIL: %s (load failed)" % path)
		return false
	var instance := packed.instantiate()
	if instance == null:
		push_error("FAIL: Could not instantiate %s" % path)
		print("FAIL: %s (instantiate failed)" % path)
		return false
	instance.free()
	print("PASS: %s" % path)
	return true
