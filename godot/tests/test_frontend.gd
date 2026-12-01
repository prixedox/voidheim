extends TestCase


func test_new_settings_round_trip_and_default() -> void:
	var r := VoidSettings.parse("quality=high\nfullscreen=true\nresolution=1920x1080\ninvert_y=true\nfov=90\n")
	check(r.errors.is_empty() and r.settings.fullscreen and r.settings.resolution == "1920x1080" and r.settings.invert_y and r.settings.fov == 90.0, "parse: %s" % [r])
	check(VoidSettings.parse(VoidSettings.format(r.settings)).settings == r.settings, "round trip changed settings")
	# An older file without them gets the defaults, without complaint.
	var old := VoidSettings.parse("quality=low\nsensitivity=1.5\nvolume=0.3\n")
	check(old.errors.is_empty() and old.settings.fullscreen == false and old.settings.fov == 70.0, "old file: %s" % [old])
	var bad := VoidSettings.parse("fullscreen=maybe\nresolution=10x10\nfov=20\ninvert_y=1")
	check(bad.errors.size() == 4 and bad.settings == VoidSettings.DEFAULTS, "bad values: %s" % [bad])
	check(VoidSettings.size_of("1600x900") == Vector2i(1600, 900), "size_of")


func test_rebound_keys_round_trip() -> void:
	var binds := {"jump": ["key:%d" % KEY_SPACE, "mouse:%d" % MOUSE_BUTTON_MIDDLE]}
	var back := VoidSettings.parse_binds(VoidSettings.format_binds(binds), ["jump"])
	check(back.errors.is_empty() and back.binds == binds, "binds: %s" % [back])
	var bad := VoidSettings.parse_binds("nope=key:32\njump=pad:3\njump=key:-1\n", ["jump"])
	check(bad.binds.is_empty() and bad.errors.size() == 3, "bad binds: %s" % [bad])


func test_load_slots_are_listed_newest_first() -> void:
	var slots := SaveSlots.from_names(PackedStringArray(["outhold.save.old-100", "settings.cfg", "outhold.save", "outhold.save.old-300", "outhold.save.old-x", "outhold.save.tmp"]))
	check(slots.size() == 3, "slots: %s" % [slots])
	check(slots[0].live and slots[1].when == 300 and slots[2].when == 100, "order: %s" % [slots])
	var s := SaveData.new()
	s.body = "outhold"
	s.difficulty = Hardship.DEFAULT
	check(SaveSlots.describe(s).begins_with("Outhold · day 1"), "describe: %s" % SaveSlots.describe(s))


func test_old_saves_have_had_their_opening() -> void:
	var fresh := SaveData.new()
	fresh.opened = false
	var back := SaveData.parse(fresh.to_json())
	check(back.data != null and back.data.opened == false, "a new world's opening flag didn't survive a save")
	var d := JSON.parse_string(fresh.to_json()) as Dictionary
	d.erase("opened")
	var old := SaveData.parse(JSON.stringify(d))
	check(old.data != null and old.data.opened, "a save from before the opening would play it over a world under way")


func test_credits_and_caption_holds() -> void:
	check(Credits.text().contains("OUTHOLD") and Credits.text().contains("Thank you for playing."), "credits")
	for line: String in Story.opening_lines():
		check(StoryScene.hold(line) >= 2.5 and StoryScene.hold(line) <= 6.5, "hold for %s" % line)
