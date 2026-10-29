extends TestCase


func test_armor_curve() -> void:
	check_near(Combat.apply_armor(50.0, 10.0), 40.0, 0.001, "flat against big hits")
	check_near(Combat.apply_armor(10.0, 10.0), 2.5, 0.001, "quadratic against small hits")
	check_near(Combat.apply_armor(10.0, 0.0), 10.0, 0.001, "no armour")


func test_block_parry_and_guard_break() -> void:
	var base := {"blocking": true, "stamina": 100.0, "block_power": 10.0, "armor": 0.0}
	var blocked := Combat.incoming(30.0, base)
	check(blocked.outcome == Combat.Outcome.BLOCKED and float(blocked.damage) < 30.0, "block: %s" % [blocked])
	var parry := base.duplicate()
	parry.parrying = true
	var parried := Combat.incoming(15.0, parry)
	check(parried.outcome == Combat.Outcome.PARRIED and float(parried.damage) == 0.0, "parry: %s" % [parried])
	var tired := base.duplicate()
	tired.stamina = 5.0
	var broke := Combat.incoming(30.0, tired)
	check(broke.outcome == Combat.Outcome.GUARD_BREAK and float(broke.damage) == 30.0, "guard break: %s" % [broke])
	check(Combat.incoming(30.0, {"dodging": true}).damage == 0.0, "dodge")


func test_every_region_has_something_to_fight_and_drops_exist() -> void:
	for region: int in TerrainGen.Region.values():
		check(not Creatures.for_region(region, false).is_empty(), "nothing by day in region %d" % region)
	for kind: String in Creatures.DEFS:
		for item: String in Creatures.DEFS[kind].drops:
			check(Items.exists(item), "%s drops unknown %s" % [kind, item])
	check(not Creatures.for_region(TerrainGen.Region.BASALT, false).has("night_crawler"), "night creature by day")
