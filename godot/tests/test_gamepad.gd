extends TestCase


## Every action the gamepad binds is one the game uses (a typo would silently bind nothing).
func test_bindings_name_real_actions() -> void:
	var cfg := ConfigFile.new()
	check(cfg.load("res://project.godot") == OK, "can't read project.godot")
	var keys := cfg.get_section_keys("input")
	for b: Array in Gamepad.BINDINGS:
		check(keys.has(b[0]) or b[0] == "pause", "gamepad binds unknown action %s" % b[0])
