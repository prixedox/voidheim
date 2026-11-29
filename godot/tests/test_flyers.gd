extends TestCase


func test_the_glider_flies_on_verdance() -> void:
	var d: Dictionary = Creatures.DEFS.canopy_glider
	check(d.get("flies", false) and d.body == "verdance", "the glider: %s" % [d])
	check(Creatures.GLIDE_HEIGHT > Creatures.ALOFT * 2.0, "cruising %.1f m is within a swing's reach" % Creatures.GLIDE_HEIGHT)
	for roll: float in [0.0, 0.99]:
		check(Creatures.band_size("canopy_glider", false, roll) >= 2, "gliders come alone")


func test_a_dive_starts_slow_and_lands_on_time() -> void:
	var w := 1.3
	check_near(Creatures.dive_share(0.0, w), 0.0, 0.001, "dive start")
	check_near(Creatures.dive_share(w, w), 1.0, 0.001, "dive end")
	check(Creatures.dive_share(w * 0.5, w) < 0.35, "half the wind-up gone and %.2f of the dive done: too quick to see" % Creatures.dive_share(w * 0.5, w))
	var last := -1.0
	for i in 11:
		var s := Creatures.dive_share(w * i / 10.0, w)
		check(s >= last, "the dive turns back at %d" % i)
		last = s
	check_near(Creatures.climb_share(0.0), 0.0, 0.001, "climb start")
	check_near(Creatures.climb_share(Creatures.CLIMB_SECONDS), 1.0, 0.001, "climb end")
