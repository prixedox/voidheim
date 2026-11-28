extends TestCase


## Stims wear off, restart when drunk again, and combine their effects; with none, nothing changes.
func test_stims() -> void:
	check(Stims.effect({}, "chill") == 1.0 and Stims.effect({}, "regen") == 0.0, "no stims changed something")
	var s := Stims.drink({}, "cold_ward")
	check(Stims.effect(s, "chill") == 0.5, "cold ward lets through %s" % Stims.effect(s, "chill"))
	s = Stims.step(s, 590.0)
	s = Stims.drink(s, "cold_ward")
	check(is_equal_approx(float(s.cold_ward), Stims.DEFS.cold_ward.seconds), "drinking again didn't start it over")
	check(Stims.step(s, 601.0).is_empty(), "a stim outlasted its time")
	s = Stims.drink(Stims.drink({}, "mend"), "deep_breath")
	check(Stims.effect(s, "regen") == 2.0 and Stims.effect(s, "air") == 1.3, "effects don't combine")
	for id: String in Stims.DEFS:
		check(Items.exists(id) and Recipes.DEFS.has(id), "%s can't be brewed" % id)
	check(not Stims.valid({"cold_ward": 9999.0}) and Stims.valid({"mend": 10.0}), "stim save check wrong")
