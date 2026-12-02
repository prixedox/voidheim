extends TestCase


func test_what_counts_as_a_close_call() -> void:
	check(Journal.close_call(0.05) and Journal.close_call(0.099), "under a tenth isn't a close call")
	check(not Journal.close_call(0.1) and not Journal.close_call(0.5), "plenty of air was a close call")
	check(not Journal.close_call(0.0), "running out (a fall) was a close call")


func test_the_closest_are_kept() -> void:
	var stats := {}
	for i in Journal.KEEP_CALLS + 3:
		Journal.record_call(stats, "outhold", 100.0 + i * 10.0, 20.0 - i)
	var kept := Journal.calls(stats)
	check(kept.size() == Journal.KEEP_CALLS, "%d calls kept" % kept.size())
	check(kept[0].air == 20.0 - (Journal.KEEP_CALLS + 2) and kept[0].body == "outhold", "closest first: %s" % [kept[0]])
	check(kept.all(func(c: Dictionary) -> bool: return c.air <= 20.0 - 3), "a far call kept over a closer one")
	check(int(stats.close_calls) == Journal.KEEP_CALLS + 3, "every call counted: %s" % stats.close_calls)
	check(Journal.valid(stats), "the stats with calls won't save")


func test_a_call_reads_well() -> void:
	check(Journal.call_line(7.6) == "Made it back with 0:07 of air", Journal.call_line(7.6))
	check(Journal.call_line(75.0) == "Made it back with 1:15 of air", Journal.call_line(75.0))
	var stats := Journal.record_call({}, "cinder", 412.0, 9.0)
	var page := JournalPanel.calls_text(stats)
	check(page.contains("0:09") and page.contains("412 m") and page.contains(SolarSystem.BODIES.cinder.name), page)
	check(JournalPanel.calls_text({}).contains("None yet"), "an empty page says nothing")
