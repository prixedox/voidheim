extends TestCase

const DRY := {"heat": 0.0, "pressure": 0.0, "oxygen": 0.0}


## The first storm window after the grace period, for seed 7.
func _first_storm(values: Dictionary) -> int:
	var w := 0
	while not VoidWeather.storm_window(7, w, values):
		w += 1
	return w


func test_storms_come_from_the_seed_after_a_grace() -> void:
	var w := _first_storm(DRY)
	check(w * VoidWeather.WINDOW >= VoidWeather.STORM_GRACE, "a storm in the grace period, window %d" % w)
	check(VoidWeather.storm(7, (w + 0.5) * VoidWeather.WINDOW, DRY) == 1.0, "mid-storm isn't full")
	check(VoidWeather.storm(7, w * VoidWeather.WINDOW + 1.0, DRY) < 0.1, "the storm didn't ease in")
	var storms := 0
	for i in 2000:
		storms += 1 if VoidWeather.storm_window(7, i, DRY) else 0
	check(storms > 150 and storms < 330, "%d storms in 2000 windows" % storms)
	var wet := {"heat": 40000.0, "pressure": 40000.0, "oxygen": 20000.0}
	var wet_storms := 0
	for i in 2000:
		if VoidWeather.storm_window(7, i, wet):
			wet_storms += 1
			check(VoidWeather.rain(7, (i + 0.5) * VoidWeather.WINDOW, wet) == 0.0, "storm and rain at once in window %d" % i)
	check(wet_storms < storms / 2, "a wet world storms as often: %d vs %d" % [wet_storms, storms])


func test_a_warning_comes_first() -> void:
	var w := _first_storm(DRY)
	if VoidWeather.storm_window(7, w - 1, DRY):
		return
	var start := w * VoidWeather.WINDOW
	check(VoidWeather.storm_in(7, start - VoidWeather.STORM_WARNING - 1.0, DRY) == INF, "warned too early")
	check(is_equal_approx(VoidWeather.storm_in(7, start - 10.0, DRY), 10.0), "10 s before, the lead says %s" % VoidWeather.storm_in(7, start - 10.0, DRY))
	check(VoidWeather.storm_in(7, start + 5.0, DRY) == 0.0, "during the storm, the lead isn't 0")
	check(VoidWeather.dust(7, start - 10.0, DRY) > 0.0 and VoidWeather.dust(7, start - 10.0, DRY) < 0.3, "no dust gathering in the warning")
	check(VoidWeather.dust(7, start - VoidWeather.STORM_WARNING - 1.0, DRY) == 0.0, "dust before the warning")
