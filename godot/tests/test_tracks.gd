extends TestCase


func test_prints_fade_over_a_minute() -> void:
	check(Tracks.strength(0.0) == 1.0, "a fresh print shows fully")
	check(absf(Tracks.strength(Tracks.FADE / 2.0) - 0.5) < 0.001, "half a minute on it is half gone")
	check(Tracks.strength(Tracks.FADE) == 0.0 and Tracks.strength(Tracks.FADE * 3.0) == 0.0, "after a minute it is gone")
