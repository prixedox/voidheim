extends TestCase


func test_the_dead_moons_nights_chill_until_it_warms() -> void:
	var night := Cold.chill(0.0, 0.0, "outhold", 0.0)
	check(night == Cold.CHILL, "a dead moon's night chills at %s" % night)
	check(Cold.chill(1.0, 0.0, "outhold", 0.0) == 0.0, "the day chills")
	var half := Cold.chill(0.0, Cold.ENDS_AT_HEAT * 0.5, "outhold", 0.0)
	check(half < night and half > 0.0, "half warmed, nights don't ease")
	check(Cold.chill(0.0, Cold.ENDS_AT_HEAT, "outhold", 0.0) == 0.0, "a thawed planet's nights still chill")
	check(Cold.easing(1.0, "outhold") == Cold.EASE and Cold.easing(0.0, "outhold") == 0.0, "the sun doesn't warm")
	for body: String in SolarSystem.BODIES:
		if SolarSystem.BODIES[body].landable:
			check(Cold.BODY.has(body), "no thermal rule for %s" % body)


func test_each_moon_has_its_own_rule() -> void:
	check(Cold.chill(0.0, 0.0, "rime", 0.0) > Cold.chill(0.0, 0.0, "outhold", 0.0), "Rime's nights are milder")
	check(Cold.chill(1.0, 0.0, "rime", 0.0) > 0.0 and Cold.easing(1.0, "rime") == 0.0, "Rime's day is kind")
	check(Cold.chill(1.0, 0.0, "cinder", 0.0) > Cold.chill(0.0, 0.0, "outhold", 0.0), "Cinder's sun is gentle")
	check(Cold.chill(0.0, 0.0, "cinder", 0.0) == 0.0 and Cold.easing(0.0, "cinder") == Cold.EASE, "Cinder's night doesn't cool")
	check(Cold.chill(1.0, Cold.ENDS_AT_HEAT * 10.0, "cinder", 0.0) == Cold.chill(1.0, 0.0, "cinder", 0.0), "warming Cinder eased its sun")
	check(not Cold.heaters_help("cinder") and Cold.heaters_help("rime"), "who heaters help")
	var bare := Cold.chill(1.0, 0.0, "cinder", 0.0)
	check(is_equal_approx(Cold.chill(1.0, 0.0, "cinder", 0.5), bare * 0.5), "insulation doesn't insulate")


func test_a_reserve_runs_out_and_warmth_restores_it() -> void:
	var r := Cold.MAX
	var night := Cold.chill(0.0, 0.0, "outhold", 0.0)
	var t := 0.0
	while r > 0.0 and t < 1000.0:
		r = Cold.step(r, 1.0, night, false, 0.0)
		t += 1.0
	check(t > 90.0 and t < 200.0, "a full reserve lasts %.0f s of night" % t)
	check(Cold.dps(r) == Cold.DPS and Cold.dps(1.0) == 0.0, "the empty reserve doesn't hurt")
	check(is_equal_approx(Cold.seconds_left(Cold.MAX, night, false, 0.0), Cold.MAX / night), "seconds left")
	check(Cold.seconds_left(Cold.MAX, night, true, 0.0) == INF, "warmth still drains")
	r = Cold.step(r, 5.0, night, true, 0.0)
	check(r == Cold.WARM * 5.0, "warmth restored %.0f in 5 s" % r)
	check(Cold.step(Cold.MAX, 10.0, night, true, 0.0) == Cold.MAX, "warmth overfills")
