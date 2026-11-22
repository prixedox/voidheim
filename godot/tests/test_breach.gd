extends TestCase


func test_each_crack_leaks_as_much_again_as_breathing() -> void:
	var v := Vitals.new()
	v.oxygen = 90.0
	var whole := v.air_seconds(false, false)
	v.breach = 2
	check(is_equal_approx(v.air_seconds(false, false), whole / 3.0), "two cracks leave %.1f s of %.1f" % [v.air_seconds(false, false), whole])
	var after := v.step({"dt": 1.0, "breathable": false})
	check(is_equal_approx(v.oxygen - after.oxygen, Vitals.O2_DRAIN * 3.0), "two cracks drained %.2f in a second" % (v.oxygen - after.oxygen))
	check(after.breach == 2, "a step patched the suit")
	check(v.air_seconds(true, false) == INF, "cracks leak in breathable air")


func test_only_hard_blows_crack_the_suit() -> void:
	check(VoidCombat.breach_chance(24.0) == 0.0, "a stalker's 24 can crack the suit")
	check(VoidCombat.breach_chance(50.0) > 0.4, "a 50 blow cracks it only %.2f of the time" % VoidCombat.breach_chance(50.0))
	check(VoidCombat.breach_chance(500.0) == VoidCombat.BREACH_CHANCE_MAX, "a huge blow is certain to crack it")
	check(VoidCombat.FALL_BREACH > VoidCombat.FALL_SAFE, "a fall cracks the suit before it hurts")


func test_a_storm_scales_the_air_used() -> void:
	var v := Vitals.new()
	var calm := v.air_seconds(false, false)
	v.air_scale = VoidWeather.STORM_AIR
	check(is_equal_approx(v.air_seconds(false, false) * VoidWeather.STORM_AIR, calm), "a storm left %.0f s of %.0f" % [v.air_seconds(false, false), calm])
	check(v.copy().air_scale == VoidWeather.STORM_AIR, "copy dropped the storm")
	check(v.air_seconds(true, false) == INF, "a storm drains breathable air")
