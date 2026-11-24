extends TestCase


func test_names_follow_the_engine_levels() -> void:
	for name: String in Scenery.NAMES:
		check(Settings.Quality.keys()[Scenery.quality(name)] == name.to_upper(), "%s maps to engine level %s" % [name, Settings.Quality.keys()[Scenery.quality(name)]])
	check(Scenery.next("low") == "medium" and Scenery.next("high") == "low", "levels don't cycle")


func test_every_level_sets_every_switch() -> void:
	var keys: Array = Scenery.LEVELS[Settings.Quality.HIGH].keys()
	keys.sort()
	for level: Settings.Quality in Scenery.LEVELS:
		var own: Array = Scenery.LEVELS[level].keys()
		own.sort()
		check(own == keys, "level %d sets %s, high sets %s" % [level, own, keys])
	check(Scenery.LEVELS.size() == Settings.Quality.size(), "not every engine level has Outhold's switches")


func test_low_drops_the_ground_detail_for_the_uhd_620() -> void:
	check(not Scenery.of("low").ground_detail, "low keeps the terrain's close-up layers")
	check(Scenery.of("medium").ground_detail and Scenery.of("high").ground_detail, "medium or high lose the terrain detail")


func test_old_settings_files_keep_their_level() -> void:
	for name: String in Scenery.NAMES:
		check(VoidSettings.parse("quality=%s\n" % name).settings.quality == name, "a settings file saying %s lost it" % name)
		check(VoidSettings.parse(name).settings.quality == name, "an old bare '%s' settings file lost it" % name)
