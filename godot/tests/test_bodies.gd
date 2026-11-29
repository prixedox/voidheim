extends TestCase


func test_every_world_has_creatures_everywhere_and_a_boss() -> void:
	for body: String in ["outhold", "cinder", "rime", "verdance", "shard_belt"]:
		for region: int in TerrainGen.Region.values():
			check(not Creatures.for_region(region, false, body).is_empty(), "%s region %d has nothing by day" % [body, region])
		var bosses := Bosses.DEFS.keys().filter(func(b: String) -> bool: return Bosses.DEFS[b].body == body)
		check(bosses.size() == 1, "%s has %d bosses" % [body, bosses.size()])
		var gen := TerrainGen.new(SolarSystem.body_seed(20261029, body), body)
		check(Bosses.lair(gen, bosses[0]) != null, "%s's boss has no lair" % body)
		check(Creatures.DEFS.has(bosses[0]), "boss %s isn't a creature" % bosses[0])


func test_each_world_has_its_own_resources() -> void:
	var found := {}
	for body: String in ["outhold", "cinder", "rime", "verdance", "shard_belt"]:
		var gen := TerrainGen.new(SolarSystem.body_seed(20261029, body), body)
		found[body] = {}
		for cx in range(-50, 50, 4):
			for cz in range(-50, 50, 4):
				for n: Dictionary in Nodes.in_cell(gen, cx, cz):
					found[body][n.kind] = true
	check(found.cinder.has("uranium") and not found.outhold.has("uranium") and not found.rime.has("uranium"), "uranium isn't Cinder's alone")
	check(found.rime.has("aluminium") and not found.outhold.has("aluminium") and not found.cinder.has("aluminium"), "aluminium isn't Rime's alone")


func test_worlds_need_each_other() -> void:
	# Outhold's late gear needs Rime's aluminium; a ship reactor needs Cinder's uranium.
	check(Recipes.DEFS.cobalt_drill.in.has("aluminium_ingot"), "cobalt drill doesn't need aluminium")
	check(Ship.BLOCKS.reactor.cost.has("fuel_rod") and Recipes.DEFS.fuel_rod.in.has("uranium_ore"), "reactor doesn't need uranium")
	for kind: String in Creatures.DEFS:
		for item: String in Creatures.DEFS[kind].drops:
			check(Items.exists(item), "%s drops unknown %s" % [kind, item])
	for b: String in Bosses.DEFS:
		check(Terraform.STAGES.any(func(st: Array) -> bool: return st[0] == Bosses.DEFS[b].wakes), "%s wakes at unknown stage %s" % [b, Bosses.DEFS[b].wakes])
