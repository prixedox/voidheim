extends TestCase


func test_every_recipe_uses_known_items_and_stations() -> void:
	for id: String in Recipes.DEFS:
		var r: Dictionary = Recipes.DEFS[id]
		check(r.station in ["suit", "fabricator", "smelter", "galley", "cryo_plant"], "%s at unknown station %s" % [id, r.station])
		check(int(r.get("level", 1)) <= 1 + Recipes.EXTENSIONS.size(), "%s needs a level no fabricator reaches" % id)
		for side: String in ["in", "out"]:
			for item: String in r[side]:
				check(Items.exists(item), "%s uses unknown item %s" % [id, item])


func test_every_gear_is_an_item_with_a_recipe() -> void:
	for id: String in Gear.DEFS:
		check(Items.exists(id), "gear %s is not an item" % id)
		check(id == "hand_drill" or Recipes.DEFS.has(id), "gear %s has no recipe" % id)


func test_station_and_inputs_are_needed() -> void:
	var inv := {"iron_ore": 4}
	check(Recipes.make("iron_ingot", inv, []) == null, "smelted without a smelter")
	var after: Dictionary = Recipes.make("iron_ingot", inv, ["smelter"])
	check(Inventory.count(after, "iron_ingot") == 1 and Inventory.count(after, "iron_ore") == 2, "smelt gave %s" % [after])
	check(Recipes.make("iron_ingot", {"iron_ore": 1}, ["smelter"]) == null, "smelted with too little ore")


func test_a_better_suit_takes_more_off_a_blow() -> void:
	check(Gear.armor({}) == 0.0, "armour with no suit")
	var bare := VoidCombat.apply_armor(24.0, Gear.armor({}))
	var hide := VoidCombat.apply_armor(24.0, Gear.armor({"hide_suit": 1}))
	var plated := VoidCombat.apply_armor(24.0, Gear.armor({"hide_suit": 1, "plated_suit": 1}))
	check(bare > hide and hide > plated, "a stalker's 24 through no suit, hide, plated: %s %s %s" % [bare, hide, plated])


func test_best_gear_by_tier() -> void:
	check(Gear.best({"hand_drill": 1, "plasma_drill": 1, "stone": 5}, "drill") == "plasma_drill", "best drill")
	check(Gear.best({"stone": 5}, "weapon") == "", "weapon from nothing")


## The whole first tier can be reached from what the starting regions give.
func test_tier_two_drill_is_reachable_from_raw_moon() -> void:
	var inv := {"stone": 200, "iron_ore": 200, "copper_ore": 200, "silica": 200, "ice": 20, "queen_gland": 1}
	var steps := ["fabricator_kit", "smelter_kit"]
	for i in 8:
		steps.append("iron_ingot")
	for i in 4:
		steps.append("copper_ingot")
	steps.append_array(["glass", "wire", "circuit", "plasma_drill"])
	for step: String in steps:
		var next: Variant = Recipes.make(step, inv, ["fabricator", "smelter", "tool_rack"])
		check(next != null, "could not make %s from %s" % [step, inv])
		if next == null:
			return
		inv = next
	check(Inventory.count(inv, "plasma_drill") == 1, "no plasma drill at the end")


func test_every_suit_shows_on_the_pilot() -> void:
	for id: String in Gear.DEFS:
		if Gear.DEFS[id].slot == "suit":
			check(PilotRig.SUIT_COLORS.has(id), "suit %s has no look" % id)


## Extensions raise the fabricator's level, and higher recipes wait for it.
func test_extensions_gate_recipes() -> void:
	var inv := {"iron_ingot": 20, "copper_ingot": 20}
	check(Recipes.level(["fabricator"]) == 1 and Recipes.level(["fabricator", "tool_rack", "lathe"]) == 3, "levels wrong")
	check(not Recipes.can_make("copper_mace", inv, ["fabricator"]), "a level-2 recipe at a bare fabricator")
	check(Recipes.can_make("copper_mace", inv, ["fabricator", "tool_rack"]), "the tool rack didn't open the mace")
