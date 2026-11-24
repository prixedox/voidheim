extends TestCase


## The bosses wake with the planet now; no log may still tell of summoning one at a stone.
func test_no_log_tells_of_summoning() -> void:
	for id: String in HolderLogs.LOGS:
		var text: String = (HolderLogs.LOGS[id][2] as String).to_lower()
		for word: String in ["altar", "husk", "offering"]:
			check(not text.contains(word), "log %s still says %s: %s" % [id, word, text])
	check(not HolderLogs.EPILOGUE.to_lower().contains("altar"), "the epilogue says altar")
