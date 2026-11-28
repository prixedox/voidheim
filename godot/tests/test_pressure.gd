extends TestCase


## Days count from 1 on the ending's day, 0 before; pressure grows per day and stops at its ceiling.
func test_days_and_ceiling() -> void:
	var day := SkyCycle.DAY_SECONDS
	check(Pressure.days(-1.0, 5000.0) == 0 and Pressure.of(0) == 1.0, "before the ending the planet already pushes")
	check(Pressure.days(100.0, 100.0) == 1 and Pressure.days(100.0, 100.0 + day * 2.5) == 3, "days kept miscounted")
	check(Pressure.of(3) > Pressure.of(1), "pressure doesn't grow")
	check(Pressure.of(1000) == Pressure.MAX, "pressure has no ceiling: %s" % Pressure.of(1000))


## Storms wear machines only on a kept world, more often the harder it pushes, never past the cap.
func test_storm_wear_rates() -> void:
	var count := func(pressure: float) -> int:
		var n := 0
		for w in 2000:
			n += 1 if Pressure.storm_wears(5, w, pressure) else 0
		return n
	check(count.call(1.0) == 0, "storms wear machines before the ending")
	var low: int = count.call(1.1)
	var high: int = count.call(Pressure.MAX)
	check(high > low, "harder pressure wore no more often (%d vs %d)" % [high, low])
	check(high < 2000 * (Pressure.STORM_WEAR_MAX + 0.05), "storm wear passed its cap: %d of 2000" % high)
	check(absf(low / 2000.0 - Pressure.STORM_WEAR * 1.1) < 0.05, "storm wear at 1.1 ran %d of 2000" % low)


## A kept world's pressure brings more meteor showers.
func test_pressure_brings_showers() -> void:
	var calm := 0
	var pushed := 0
	for w in range(20, 2020):
		calm += 1 if Meteors.shower(3, w, true) else 0
		pushed += 1 if Meteors.shower(3, w, true, Pressure.MAX) else 0
	check(pushed > calm * 1.6, "pressure %s brought %d showers to %d" % [Pressure.MAX, pushed, calm])
