extends TestCase


func test_nights_chill_until_the_planet_warms() -> void:
	var night := Cold.chill(0.0, 0.0, "outhold")
	check(night == Cold.CHILL, "a dead moon's night chills at %s" % night)
	check(Cold.chill(1.0, 0.0, "outhold") == 0.0, "the day chills")
	check(Cold.chill(0.0, Cold.ENDS_AT_HEAT * 0.5, "outhold") < night and Cold.chill(0.0, Cold.ENDS_AT_HEAT * 0.5, "outhold") > 0.0, "half warmed, nights don't ease")
	check(Cold.chill(0.0, Cold.ENDS_AT_HEAT, "outhold") == 0.0, "a thawed planet's nights still chill")
	check(Cold.chill(0.0, 0.0, "rime") > night and Cold.chill(0.0, 0.0, "cinder") == 0.0, "body order")
	for body: String in SolarSystem.BODIES:
		if SolarSystem.BODIES[body].landable:
			check(Cold.BODY.has(body), "no cold rule for %s" % body)


func test_a_night_outside_runs_you_cold_and_a_heater_saves_you() -> void:
	var r := Cold.MAX
	var night := Cold.chill(0.0, 0.0, "outhold")
	var t := 0.0
	while r > 0.0 and t < 1000.0:
		r = Cold.step(r, 1.0, night, false, 0.0)
		t += 1.0
	check(t > 90.0 and t < 200.0, "a full reserve lasts %.0f s of night" % t)
	check(Cold.dps(r) == Cold.DPS and Cold.dps(1.0) == 0.0, "the empty reserve doesn't hurt")
	check(is_equal_approx(Cold.seconds_left(Cold.MAX, night, false, 0.0), Cold.MAX / night), "seconds left")
	check(Cold.seconds_left(Cold.MAX, night, true, 0.0) == INF, "warmth still drains")
	r = Cold.step(r, 5.0, night, true, 0.0)
	check(r == Cold.WARM * 5.0, "a heater warmed %.0f in 5 s" % r)
	check(Cold.step(Cold.MAX, 10.0, night, true, 0.0) == Cold.MAX, "warmth overfills")
