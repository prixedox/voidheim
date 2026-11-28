extends TestCase


## A shield soaks more than a bare guard, at less stamina, and stronger with its level and tier.
func test_shield() -> void:
	check(Gear.block_power({}, {}) == 0.0, "no shield blocked something")
	var iron := Gear.block_power({"iron_shield": 1}, {})
	check(iron == float(Gear.DEFS.iron_shield.block), "iron shield blocks %s" % iron)
	check(Gear.block_power({"iron_shield": 1, "titanium_shield": 1}, {}) == float(Gear.DEFS.titanium_shield.block), "weaker shield picked")
	check(Gear.block_power({"iron_shield": 1}, {"iron_shield": 3}) > iron, "upgrade didn't raise the block")
	var bare := VoidCombat.incoming(30.0, {"blocking": true, "stamina": 100.0, "block_power": 12.0})
	var held := VoidCombat.incoming(30.0, {"blocking": true, "stamina": 100.0, "block_power": iron, "stamina_scale": VoidCombat.SHIELD_STAMINA})
	check(float(held.damage) < float(bare.damage), "shield let through %s against %s" % [held.damage, bare.damage])
	check(float(held.stamina_cost) < float(bare.stamina_cost), "shield cost more stamina")
	for id: String in ["iron_shield", "cobalt_shield", "titanium_shield"]:
		check(Gear.DEFS[id].slot == "shield" and Recipes.DEFS.has(id) and Items.exists(id), "%s isn't a craftable shield" % id)
