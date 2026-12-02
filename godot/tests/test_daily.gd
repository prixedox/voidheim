extends TestCase


func test_days_count_from_one() -> void:
	check(Daily.day(0.0) == 1 and Daily.day(SkyCycle.DAY_SECONDS * 0.99) == 1, "the first day isn't day 1")
	check(Daily.day(SkyCycle.DAY_SECONDS * 11.2) == 12, "day %d" % Daily.day(SkyCycle.DAY_SECONDS * 11.2))


func test_the_morning_weighs_the_colour_against_the_last() -> void:
	var stats := {}
	check(Daily.last_dawn(stats, "outhold") < 0.0, "a morning before the first")
	var first := Daily.morning_text("Outhold", 3, 0.0084, Daily.last_dawn(stats, "outhold"))
	check(first == "MORNING, DAY 3\nOuthold is 0.84 % in colour.", first)
	Daily.keep_dawn(stats, "outhold", 0.0084)
	var next := Daily.morning_text("Outhold", 4, 0.0096, Daily.last_dawn(stats, "outhold"))
	check(next.ends_with("0.96 % in colour, +0.12 % since the last morning."), next)
	var same := Daily.morning_text("Outhold", 5, 0.0084, Daily.last_dawn(stats, "outhold"))
	check(same.contains("no more than the last morning"), same)
	check(Daily.last_dawn(stats, "cinder") < 0.0, "another world's morning counted as this one's")
	check(Journal.valid(stats), "the kept morning won't save")


func test_the_map_share_still_reads() -> void:
	check(Breath.share_text(0.0084) == "0.84 % IN COLOUR" and Breath.share_text(0.12) == "12 % IN COLOUR", Breath.share_text(0.0084))
