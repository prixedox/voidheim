extends TestCase


func test_tools_wear_to_softer_never_to_broken() -> void:
	var cond := {}
	check(Gear.condition(cond, "iron_blade") == 1.0 and Gear.hit_scale(cond, "iron_blade") == 1.0, "a new blade is whole")
	var blows := 0
	while not Gear.is_worn(cond, "iron_blade"):
		cond = Gear.worn(cond, "iron_blade")
		blows += 1
	check(blows > 100 and blows < 200, "a blade wore out in %d blows" % blows)
	check(Gear.hit_scale(cond, "iron_blade") == Gear.WORN_HIT, "a worn blade hits at %.2f" % Gear.hit_scale(cond, "iron_blade"))
	for i in 1000:
		cond = Gear.worn(cond, "iron_blade")
	check(Gear.condition(cond, "iron_blade") == 0.0 and Gear.hit_scale(cond, "iron_blade") == Gear.WORN_HIT, "a spent blade still hits softly")
	check(Gear.condition(cond, "hand_drill") == 1.0, "the blade wore the drill")
	check(Gear.condition(Gear.worn({}, "hand_drill"), "hand_drill") > Gear.condition(Gear.worn({}, "iron_blade"), "iron_blade"), "drills should outlast blades per blow")
	check(not Gear.wears("hide_suit") and Gear.wears("cobalt_drill"), "which gear wears")


func test_repair_costs_a_share_and_makes_whole() -> void:
	check(Gear.repair_cost("iron_blade") == {"iron_ingot": 2, "stone": 1}, "blade repair %s" % [Gear.repair_cost("iron_blade")])
	check(Gear.repair_cost("hand_drill") == Gear.STARTER_REPAIR.hand_drill, "the starter drill has its own price")
	for id: String in Gear.DEFS:
		if Gear.wears(id):
			check(not Gear.repair_cost(id).is_empty(), "%s has no repair price" % id)
	var cond := Gear.worn(Gear.worn({}, "copper_mace"), "hand_drill")
	check(Gear.repaired(cond, "copper_mace").keys() == ["hand_drill"], "repair touched the wrong tool")


func test_saved_condition_is_checked() -> void:
	check(Gear.valid_condition({}) and Gear.valid_condition({"hand_drill": 0.4}), "refused good condition")
	for bad: Variant in [null, [], {"hand_drill": 1.5}, {"hand_drill": -0.1}, {"hide_suit": 0.5}, {"rock": 0.5}, {"hand_drill": "0.5"}]:
		check(not Gear.valid_condition(bad), "accepted condition %s" % [bad])
