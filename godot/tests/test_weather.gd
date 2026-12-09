extends TestCase


func test_no_rain_on_a_dead_moon() -> void:
	for i in 200:
		check(VoidWeather.rain(1, i * 97.0, {}) == 0.0, "rain on a dead moon at %s" % (i * 97.0))


func test_rain_comes_on_a_wet_planet_and_is_stable() -> void:
	var wet := {"heat": 30000.0, "pressure": 30000.0}
	var rainy := 0
	for i in 400:
		var t := i * VoidWeather.WINDOW + VoidWeather.WINDOW * 0.5
		var r := VoidWeather.rain(7, t, wet)
		check(r == VoidWeather.rain(7, t, wet), "rain changed between calls")
		if r > 0.0:
			rainy += 1
	check(rainy > 60 and rainy < 220, "rained in %d of 400 windows" % rainy)


func test_rain_eases_at_window_edges() -> void:
	var wet := {"heat": 300000.0}
	for i in 100:
		var start := i * VoidWeather.WINDOW
		if VoidWeather.rain(3, start + VoidWeather.WINDOW * 0.5, wet) > 0.0:
			check(VoidWeather.rain(3, start + 1.0, wet) < 0.1, "rain starts at full strength")
			return
	check(false, "no rainy window found")


func test_ships_fly_over_the_storm_into_clear_sun() -> void:
	check(VoidWeather.storm_at_altitude(1.0, 0.0) == 1.0, "full storm on the ground")
	check(VoidWeather.storm_at_altitude(1.0, VoidWeather.STORM_TOP) == 0.0, "no storm above its top")
	var mid := VoidWeather.storm_at_altitude(1.0, VoidWeather.STORM_TOP - VoidWeather.STORM_TOP_BAND * 0.5)
	check(mid > 0.0 and mid < 1.0, "the dust thins below its top: %s" % mid)
	check(VoidWeather.sunlight(1.0, VoidWeather.storm_at_altitude(1.0, 500.0)) == 1.0, "full sun above the storm")


func test_each_world_has_its_own_storm() -> void:
	check(VoidWeather.storm_kind("") == "dust", "Outhold's storm isn't dust")
	check(VoidWeather.storm_kind("lava") == "ash", "Cinder's storm isn't ash")
	check(VoidWeather.storm_kind("frost") == "blizzard", "Rime's storm isn't a blizzard")
	check(VoidWeather.storm_kind("spore") == "dust", "Verdance's storm isn't dust")
	check(VoidWeather.storm_kind("", true) == "meteor", "the void's storm isn't a meteor shower")
	for kind: String in ["dust", "ash", "blizzard", "meteor"]:
		check(VoidWeather.storm_name(kind) != "", "no name for %s" % kind)
		check(VoidWeather.STORM_TINTS.has(kind), "no tint for %s" % kind)
	check(VoidWeather.snow_cover("blizzard", 1.0) > 0.0 and VoidWeather.snow_cover("dust", 1.0) == 0.0, "snow lies where it shouldn't, or not in a blizzard")


func test_gusts_and_far_lightning_stay_in_range() -> void:
	for i in 200:
		var g := VoidWeather.gust(i * 0.7)
		check(g >= 0.0 and g <= 1.0, "gust %s out of range" % g)
	check(VoidWeather.flash_gap(0.2) == INF, "lightning in a drizzle")
	check(VoidWeather.flash_gap(1.0) < VoidWeather.flash_gap(0.6), "heavier rain doesn't flash more often")


func test_a_storm_by_day_is_lit_on_every_world() -> void:
	# v14 V4: the storm shots pose in one; Rime's low sun left its blizzard in the dark at a third of the day.
	for body: String in ["outhold", "cinder", "rime"]:
		var w := VoidWeather.storm_by_day(777, {}, body)
		check(w >= 0, "no storm by day found on %s" % body)
		if w >= 0:
			check(VoidWeather.storm_window(777, w, {}), "%s: window %d brings no storm" % [body, w])
			check(SkyCycle.daylight_at((w + 0.5) * VoidWeather.WINDOW, body) >= 0.95, "%s: its storm by day is in the dark" % body)


func test_no_world_grade_drowns_the_frame_in_one_colour() -> void:
	# v14 V4: Cinder's grade took mid grey to orange-brown and turned the whole frame, white suit and all,
	# orange; a world's cast stays a tint.
	for body: String in SkyCycle.GRADES:
		var mid: Color = SkyCycle.GRADES[body][1]
		var hi := maxf(mid.r, maxf(mid.g, mid.b))
		var sat := (hi - minf(mid.r, minf(mid.g, mid.b))) / hi
		check(sat <= 0.33, "%s's grade takes grey to %s (saturation %.2f)" % [body, mid, sat])


func test_snow_lies_on_what_you_build_only_on_a_frost_world() -> void:
	# v14 X4: a thin layer always on Rime, thicker in a blizzard; none on the other worlds.
	check(VoidWeather.settled_snow("blizzard", 0.0) > 0.3, "no snow on Rime's builds between storms")
	check(VoidWeather.settled_snow("blizzard", 1.0) > VoidWeather.settled_snow("blizzard", 0.0), "a blizzard doesn't thicken it")
	check(VoidWeather.settled_snow("blizzard", 2.0) <= 1.0, "snow over full")
	for kind: String in ["dust", "ash", "meteor"]:
		check(VoidWeather.settled_snow(kind, 1.0) == 0.0, "snow on builds in a %s storm" % kind)


func test_thin_snow_lies_in_drifts() -> void:
	# v14 Z4: between storms the snow on what you build hides some of each top, not all (drifts with the
	# panel between); a full blizzard buries it; no snow hides nothing.
	var thin := VoidWeather.snow_share(VoidWeather.settled_snow("blizzard", 0.0))
	check(thin > 0.4 and thin < 0.8, "thin snow hides %s of a roof" % thin)
	check(VoidWeather.snow_share(VoidWeather.settled_snow("blizzard", 1.0)) >= 0.99, "a blizzard leaves the roof bare in places")
	check(VoidWeather.snow_share(0.0) == 0.0, "no snow hides a roof")
