extends TestCase


func test_warning_sounds_have_captions() -> void:
	check(Access.caption("boss_roar") == "[guardian roars]", "boss roar: %s" % Access.caption("boss_roar"))
	check(Access.caption("windup_boss") == "[guardian winds up]", "an exact caption loses to a prefix")
	check(Access.caption("windup_stalker") == "[creature winds up]", "a creature's wind-up has no caption")
	check(Access.caption("alarm_air") != "", "the air alarm has no caption")
	check(Access.caption("step") == "", "footsteps are captioned")
	for name: String in Access.CAPTIONS:
		if not name.ends_with("_"):
			check(VoidSynth.NAMES.has(name), "caption for a sound that doesn't exist: %s" % name)


func test_loops_caption_once_per_swell() -> void:
	var e := Access.loop_edge("storm", 0.5, false)
	check(e.on and e.show, "a rising storm didn't caption")
	e = Access.loop_edge("storm", 0.6, true)
	check(e.on and not e.show, "a steady storm captioned again")
	e = Access.loop_edge("storm", 0.2, true)
	check(e.on and not e.show, "a storm between the edges dropped out")
	e = Access.loop_edge("storm", 0.05, true)
	check(not e.on, "a quiet storm stayed on")
	check(not Access.loop_edge("wind", 1.0, false).show, "the wind captioned")


func test_safe_palette_differs_and_falls_back() -> void:
	check(Access.color("safe", "health") != Access.color("normal", "health"), "the safe palette keeps the red health bar")
	check(Access.color("nonsense", "oxygen") == Access.color("normal", "oxygen"), "an unknown palette didn't fall back")
	for key: String in ["health", "stamina", "oxygen", "heat"]:
		check(Access.PALETTES.safe.has(key), "safe palette lacks %s" % key)


func test_hold_and_toggle() -> void:
	check(Access.held(false, false, true) and not Access.held(false, true, false), "held mode doesn't follow the button")
	check(Access.held(true, false, true), "a toggle press didn't turn it on")
	check(not Access.held(true, true, true), "a second toggle press didn't turn it off")
	check(Access.held(true, true, false), "a toggle release turned it off")


func test_access_settings_round_trip_and_default() -> void:
	var old := VoidSettings.parse("quality=low\nvolume=0.5\n")
	check(old.errors.is_empty(), "an old settings file errs: %s" % [old.errors])
	check(old.settings.captions == false and old.settings.palette == "normal" and old.settings.ui_scale == 1.0
		and old.settings.camera_shake and old.settings.flashes and old.settings.head_bob and not old.settings.toggle_sprint,
		"an old file's accessibility defaults: %s" % [old.settings])
	var s: Dictionary = old.settings.duplicate()
	s.merge({"captions": true, "palette": "safe", "ui_scale": 1.25, "toggle_sprint": true, "toggle_block": true,
		"camera_shake": false, "flashes": false, "head_bob": false}, true)
	var back := VoidSettings.parse(VoidSettings.format(s))
	check(back.errors.is_empty() and back.settings == s, "accessibility settings didn't round-trip: %s" % [back])
	var bad := VoidSettings.parse("palette=sepia\nui_scale=4\ncaptions=maybe\n")
	check(bad.errors.size() == 3 and bad.settings.palette == "normal" and bad.settings.ui_scale == 1.0, "bad values kept: %s" % [bad])
