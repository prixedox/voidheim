extends TestCase


func test_air_lasts_longer_walking_than_sprinting() -> void:
	var v := Vitals.new()
	v.oxygen = 45.0
	check(is_equal_approx(v.air_seconds(false, false), 50.0), "45 air walking lasts %s s" % v.air_seconds(false, false))
	check(v.air_seconds(false, true) < 30.0, "sprinting lasts %s s" % v.air_seconds(false, true))
	check(v.air_seconds(true, true) == INF, "air runs out while it refills")


func test_alarm_stages_and_beeps_quicken() -> void:
	check(Vitals.air_alarm(60.0) == Vitals.Air.FINE and Vitals.beep_every(60.0) == INF, "alarm with a minute left")
	check(Vitals.air_alarm(25.0) == Vitals.Air.LOW, "no low alarm at 25 s")
	check(Vitals.air_alarm(5.0) == Vitals.Air.CRITICAL, "no critical alarm at 5 s")
	check(Vitals.beep_every(29.0) > Vitals.beep_every(12.0) and Vitals.beep_every(12.0) > Vitals.beep_every(5.0), "beeps don't quicken: %s %s %s" % [Vitals.beep_every(29.0), Vitals.beep_every(12.0), Vitals.beep_every(5.0)])
