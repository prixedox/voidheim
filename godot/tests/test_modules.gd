extends TestCase


## Each module eases only its own danger, draws air, and comes out when it leaves the pack.
func test_modules() -> void:
	check(Modules.chill("", "HEAT") == 1.0 and Modules.air("") == 1.0, "no module changed something")
	check(Modules.chill("heater_coil", "HEAT") == 0.5 and Modules.chill("heater_coil", "COOL") == 0.5, "heater coil doesn't ease heat or cold")
	check(Modules.chill("heater_coil", "FILTER") == 1.0, "heater coil clears spores")
	check(Modules.chill("spore_filter", "FILTER") < 1.0 and Modules.chill("spore_filter", "HEAT") == 1.0, "spore filter eases the wrong gauge")
	check(Modules.air("heater_coil") > 1.0, "heater coil draws no air")
	check(Modules.air("air_recycler") < 1.0, "recycler saves no air")
	check(Modules.jets("jump_jet") and not Modules.jets("heater_coil"), "jet wrong")
	check(Modules.fitted("jump_jet", {}) == "" and Modules.fitted("jump_jet", {"jump_jet": 1}) == "jump_jet", "fitted wrong")
	check(Modules.valid("") and Modules.valid("spore_filter") and not Modules.valid("nope") and not Modules.valid(3), "valid wrong")
	for id: String in Modules.DEFS:
		check(Items.exists(id) and Recipes.DEFS.has(id), "%s can't be made" % id)
	var v := Vitals.new()
	var plain := v.drain(false)
	v.module_scale = Modules.air("air_recycler")
	check(v.drain(false) < plain, "recycler didn't slow the drain")
	check(Cold.BODY.values().all(func(r: Dictionary) -> bool: return Modules.DEFS.values().any(
		func(m: Dictionary) -> bool: return (m.get("gauges", []) as Array).has(r.gauge))), "a gauge no module eases")
