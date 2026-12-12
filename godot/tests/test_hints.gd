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


## Every way to die has a text naming it: each creature by name (plated ones say how to break plates),
## and the cold by the world's own gauge.
func test_every_death_is_explained() -> void:
	for kind: String in Creatures.DEFS:
		var said := Hints.death(kind, "outhold")
		check(said.contains(Creatures.DEFS[kind].name), "dying to a %s doesn't name it: %s" % [kind, said])
		check(said.contains("plates") == Creatures.DEFS[kind].has("armor"), "%s's death text gets its plates wrong" % kind)
	for cause: String in ["creature", "fall", "meteor", "lightning", "air", "breach"]:
		check(Hints.death(cause, "outhold") != "", "dying of %s says nothing" % cause)
	check(Hints.death("cold", "outhold").contains("HEAT") and Hints.death("cold", "cinder").contains("COOL"), "the cold's death text ignores the world's gauge")


## The overload hint names the limit the pilot drains stamina past (v14 PT17).
func test_overloaded_names_the_limit() -> void:
	check(Hints.known("overloaded"), "the overload hint isn't known")
	check(Hints.text("overloaded").contains("%d kg" % int(VoidPlayer.CARRY_LIMIT)), "the overload hint doesn't name the %d kg limit" % int(VoidPlayer.CARRY_LIMIT))
