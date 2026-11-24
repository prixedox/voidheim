extends TestCase


## A hint is said the first time and is "" once told; a world's cold rule is its own hint.
func test_tell_once() -> void:
	var told := PackedStringArray()
	check(Hints.tell(told, "breach") == Hints.TEXTS.breach, "a fresh hint wasn't said")
	told.append("breach")
	check(Hints.tell(told, "breach") == "", "a told hint was said again")
	check(Hints.tell(told, "cold_rime") == Cold.BODY.rime.danger, "Rime's cold hint isn't Rime's rule")
	check(Hints.tell(told, "cold_outhold") != "", "Outhold's cold hint went untold after Rime's")


## Only real hints may sit in a save.
func test_known() -> void:
	for id: String in Hints.TEXTS:
		check(Hints.known(id), "%s isn't known" % id)
	for body: String in Cold.BODY:
		check(Hints.known("cold_" + body), "cold_%s isn't known" % body)
	check(not Hints.known("cold_nowhere") and not Hints.known("nope"), "made-up hints pass as known")
