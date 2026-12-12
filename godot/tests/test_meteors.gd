extends TestCase


func test_showers_are_rare_at_night_and_never_by_day() -> void:
	var nights := 0
	for w in range(20, 2020):
		check(not Meteors.shower(3, w, false), "a shower by day in window %d" % w)
		nights += 1 if Meteors.shower(3, w, true) else 0
	check(nights > 250 and nights < 480, "%d showers in 2000 night windows" % nights)
	check(not Meteors.shower(3, 0, true), "a shower in the first night")


func test_every_impact_is_announced_and_some_are_aimed() -> void:
	var w := 40
	var hits := Meteors.impacts(3, w)
	check(hits.size() >= 20 and hits.size() <= 60, "%d impacts in a window" % hits.size())
	var start := w * VoidWeather.WINDOW
	var aimed := 0
	var last := start
	for h: Dictionary in hits:
		check(float(h.at) - Meteors.LEAD >= start, "an impact announced before its shower began: %s" % [h])
		check(float(h.at) >= last and float(h.at) < start + VoidWeather.WINDOW, "impacts out of order or past the window")
		last = float(h.at)
		if h.aimed:
			aimed += 1
			check(h.offset == Vector2.ZERO, "an aimed impact is offset")
		else:
			var d := (h.offset as Vector2).length()
			check(d >= Meteors.NEAR and d <= Meteors.FAR and d > Meteors.RADIUS, "an unaimed impact %.1f m off" % d)
	check(aimed == hits.size() / Meteors.AIMED_EVERY, "%d of %d aimed" % [aimed, hits.size()])
	check(Meteors.impacts(3, w) == hits, "impacts aren't from the seed")


func test_blast_falls_off() -> void:
	check(Meteors.damage_at(0.0) == Meteors.DAMAGE and Meteors.damage_at(Meteors.RADIUS) == 0.0, "blast edges")
	check(Meteors.damage_at(0.0) > VoidCombat.BREACH_FROM, "a direct hit can't crack the suit")
	# Walking for the lead takes you clear of an aimed impact.
	check(FootMotor.RUN_SPEED * Meteors.LEAD > Meteors.RADIUS * 2.0, "walking can't clear the blast in time")



## A big base draws more strikes than a small one, up to a ceiling; pressure raises it, under the same cap.
func test_big_base_is_a_big_target() -> void:
	check(Meteors.base_chance(0) == 0.0, "a world with no machines draws strikes to its base")
	check(Meteors.base_chance(20) > Meteors.base_chance(3), "more machines drew no more strikes")
	check(Meteors.base_chance(1000) == Meteors.BASE_MAX and Meteors.base_chance(1000, Pressure.MAX) == Meteors.BASE_MAX, "no ceiling on base strikes")
	var hits := func(machines: int) -> int:
		var n := 0
		for k in 2000:
			n += 1 if Meteors.at_base(4, 100.0 + k * 3.7, machines) else 0
		return n
	var small: int = hits.call(2)
	var big: int = hits.call(20)
	check(big > small * 4, "20 machines drew %d strikes in 2000, 2 machines %d" % [big, small])
	check(absf(big / 2000.0 - Meteors.base_chance(20)) < 0.04, "at_base doesn't follow base_chance: %d of 2000" % big)


## The iron left lying is capped, past a shower's worth, so a long session's showers don't pile it up.
func test_lying_iron_is_capped() -> void:
	check(Meteors.chunks_over(0) == 0 and Meteors.chunks_over(Meteors.MAX_CHUNKS) == 0, "iron under the cap goes")
	check(Meteors.chunks_over(Meteors.MAX_CHUNKS + 3) == 3, "past the cap, not just the excess goes")
	check(Meteors.MAX_CHUNKS >= Meteors.impacts(3, 40).size(), "the cap is under one shower's iron")
