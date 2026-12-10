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


## The pad reaches every keyboard-only action but walking: the pack by a tap of Back, the rest on the wheel.
func test_pad_reaches_the_keyboard_only_actions() -> void:
	for action: String in CONTROLS.KEYBOARD_ONLY:
		if action == "walk":
			continue
		check(CONTROLS.pad_route(action) != "", "%s has no way in from a pad" % action)
	for slot: Array in CONTROLS.WHEEL:
		check(slot[1] is int or CONTROLS.ACTIONS.has(slot[1]), "the wheel names unknown action %s" % [slot[1]])


## The look stick: nothing in the dead zone, full speed at the rim, gentle in between.
func test_stick_curve() -> void:
	check(CONTROLS.stick_curve(Vector2(0.1, 0.0)) == Vector2.ZERO, "the dead zone turned")
	check(is_equal_approx(CONTROLS.stick_curve(Vector2(1.0, 0.0)).x, 1.0), "a full tilt isn't full speed")
	var half: float = CONTROLS.stick_curve(Vector2(0.0, 0.5)).y
	check(half > 0.0 and half < 0.5, "half a tilt turned %s" % half)


## Hints written for the keyboard name the pad's buttons; A and I stay words.
func test_hints_name_pad_buttons() -> void:
	var text: String = CONTROLS.pad_glyphs("A cracked suit leaks. H seals a crack (made in your pack, Tab). Build a heater (B), hold left mouse.")
	check(text.contains("R3 seals"), "H wasn't named for the pad: %s" % text)
	check(text.contains("(D-pad up)"), "(B) wasn't named for the pad: %s" % text)
	check(text.contains("RT"), "left mouse wasn't named for the pad: %s" % text)
	check(text.begins_with("A cracked"), "the word A was taken for a key: %s" % text)


## The quick wheel picks clockwise from the top, and nothing on a light tilt.
func test_quick_wheel_slots() -> void:
	check(QuickWheel.slot_at(Vector2(0, -1), 6) == 0, "up isn't the first slot")
	check(QuickWheel.slot_at(Vector2(1, 0), 4) == 1, "right isn't the second of four")
	check(QuickWheel.slot_at(Vector2(0.1, 0.1), 6) == -1, "a light tilt picked a slot")


## v14 B1: a headless run has no keyboard layout to ask, so a key is named as itself there (asking printed
## "Not supported by this display server" for every key on the controls page).
func test_a_headless_run_names_a_key_without_a_layout() -> void:
	check(CONTROLS.layout_key(KEY_W, "headless") == KEY_NONE, "a headless run asks for a keyboard layout")
	var e := InputEventKey.new()
	e.physical_keycode = KEY_W
	check(CONTROLS.event_text(e) == "W", "the W key is named '%s'" % CONTROLS.event_text(e))
