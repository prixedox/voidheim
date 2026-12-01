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
