extends TestCase

const CONTROLS := preload("res://game/controls.gd")


## Every action has a key or mouse button, and a pad control unless it is listed keyboard-only.
func test_every_action_has_keyboard_and_pad() -> void:
	var events: Dictionary = CONTROLS.events()
	for action: String in CONTROLS.ACTIONS:
		var list: Array = events[action]
		var desk := list.filter(func(e: InputEvent) -> bool: return e is InputEventKey or e is InputEventMouseButton)
		var pad := list.filter(func(e: InputEvent) -> bool: return e is InputEventJoypadButton or e is InputEventJoypadMotion)
		check(not desk.is_empty(), "%s has no key or mouse button" % action)
		check(not pad.is_empty() or action in CONTROLS.KEYBOARD_ONLY, "%s has no pad control" % action)
	for action: String in CONTROLS.KEYBOARD_ONLY:
		check(CONTROLS.ACTIONS.has(action), "keyboard-only lists unknown action %s" % action)


## No two actions share a key: one press must not do two things (pad bumpers may, see rotate).
func test_no_key_does_two_things() -> void:
	var seen := {}
	for action: String in CONTROLS.ACTIONS:
		for k: int in (CONTROLS.ACTIONS[action] as Dictionary).get("key", []):
			check(not seen.has(k), "%s and %s share key %s" % [seen.get(k), action, OS.get_keycode_string(k)])
			seen[k] = action
	check(not seen.has(KEY_L), "L is taken by an action, but it opens the log")


## Every action has a name for the controls page, and every binding a way to write it there.
func test_controls_page_names_everything() -> void:
	var events: Dictionary = CONTROLS.events()
	for action: String in CONTROLS.ACTIONS:
		check(str((CONTROLS.ACTIONS[action] as Dictionary).get("name", "")) != "", "%s has no name" % action)
		for e: InputEvent in events[action]:
			check(CONTROLS.event_text(e) != "", "%s: a binding writes as nothing" % action)
	check(CONTROLS.event_text(InputBindings.key(KEY_E)) == "E", "key E wrote as %s" % CONTROLS.event_text(InputBindings.key(KEY_E)))
