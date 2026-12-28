extends SceneTree

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	var stalker_script := load("res://scripts/enemies/shy_stalker.gd") as GDScript
	var player_script := load("res://scripts/player/player.gd") as GDScript
	var flashlight_script := load("res://scripts/items/shared_flashlight.gd") as GDScript

	if stalker_script == null or player_script == null or flashlight_script == null:
		_expect(false, "Load core gameplay scripts")
		quit(1)
		return

	var sc: Dictionary = stalker_script.get_script_constant_map()
	var pc: Dictionary = player_script.get_script_constant_map()
	var fc: Dictionary = flashlight_script.get_script_constant_map()

	var speed_chase := float(sc.get("SPEED_CHASE", 0.0))
	var normal_speed := float(pc.get("NORMAL_SPEED", 0.0))
	var sprint_speed := float(pc.get("SPRINT_SPEED", 0.0))
	_expect(
		speed_chase > normal_speed,
		"ShyStalker.SPEED_CHASE (%.2f) > Player.NORMAL_SPEED (%.2f)" % [speed_chase, normal_speed]
	)
	_expect(
		speed_chase < sprint_speed,
		"ShyStalker.SPEED_CHASE (%.2f) < Player.SPRINT_SPEED (%.2f)" % [speed_chase, sprint_speed]
	)

	var beam_trigger := float(sc.get("BEAM_EXPOSURE_TRIGGER", 0.0))
	_expect(beam_trigger >= 0.5, "ShyStalker.BEAM_EXPOSURE_TRIGGER (%.2f) >= 0.5" % beam_trigger)

	var battery_max := float(fc.get("BATTERY_MAX", 0.0))
	_expect(is_equal_approx(battery_max, 100.0), "SharedFlashlight.BATTERY_MAX (%.2f) == 100.0" % battery_max)

	print("Core invariants: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _expect(condition: bool, label: String) -> void:
	if condition:
		_passed += 1
		print("PASS: %s" % label)
	else:
		_failed += 1
		push_error("FAIL: %s" % label)
		print("FAIL: %s" % label)
