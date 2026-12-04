extends TestCase


func _fine() -> Dictionary:
	return {"position": Vector3(1, 5, 1), "ground": 5.0, "health": 80.0, "max_health": 100.0, "oxygen": 50.0,
		"max_oxygen": 100.0, "stamina": 100.0, "max_stamina": 100.0, "heat": 10.0, "inventory": {"stone": 3}}


func test_a_sound_pilot_has_no_problems() -> void:
	check(Rounds.problems(_fine()).is_empty(), "a sound pilot: %s" % [Rounds.problems(_fine())])


func test_it_sees_what_breaks() -> void:
	var cases := {"position": Vector3(NAN, 0, 0), "health": -5.0, "oxygen": 140.0, "inventory": {"stone": 0}}
	for k: String in cases:
		var s := _fine()
		s[k] = cases[k]
		check(Rounds.problems(s).size() == 1, "a broken %s isn't seen" % k)
	var under := _fine()
	under.position = Vector3(1, -4, 1)
	check(Rounds.problems(under).size() == 1, "falling through the ground isn't seen")
	var odd := _fine()
	odd.inventory = {"no_such_thing": 2}
	check(Rounds.problems(odd).size() == 1, "an unknown item isn't seen")


func test_save_drift() -> void:
	var a := {"time": 10.0, "inventory": {"stone": 3}, "body": "outhold"}
	check(Rounds.save_drift(a, a.duplicate(true)) == "", "the same save drifts")
	var b := a.duplicate(true)
	b.inventory.stone = 2
	check(Rounds.save_drift(a, b).contains("inventory.stone"), "a lost stone isn't found")
	check(Rounds.save_drift(a, {"time": 10.0, "body": "outhold"}).contains("missing"), "a lost field isn't found")


func test_every_round_plays_every_step() -> void:
	check(Rounds.STEPS.size() == 7 and "lost" in Rounds.STEPS and Rounds.DEFAULT_ROUNDS >= 1, "the round plan")


func test_a_vault_guard_never_dives_into_the_floor() -> void:
	var crawler: Dictionary = Creatures.DEFS.dune_borer
	check(crawler.get("burrower", false), "the dune_borer burrows")
	check(Creatures.dives(crawler, false), "out on the ground it goes under")
	check(not Creatures.dives(crawler, true), "on a vault's floor it doesn't")
	check(Creatures.burrows("night_crawler", 10.0, 0.0), "seeing prey on the ground it dives")
	check(not Creatures.burrows("night_crawler", 10.0, 0.0, true), "seeing prey on a vault's floor it doesn't")
	check(not Creatures.dives(Creatures.DEFS.grazer, false), "a grazer never digs")
