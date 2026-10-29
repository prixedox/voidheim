extends TestCase


func test_lair_is_in_its_region_on_the_moon_and_stable() -> void:
	for seed_value: int in [20261029, 7, 99]:
		var gen := TerrainGen.new(seed_value)
		var at: Variant = Bosses.lair(gen, "queen")
		check(at != null, "seed %d has no lair" % seed_value)
		if at == null:
			continue
		var p := at as Vector2
		check(gen.region(p.x, p.y) == TerrainGen.Region.CANYONS, "seed %d lair not in the canyons" % seed_value)
		check(p.length() >= 379.0 and p.length() < TerrainGen.RADIUS, "seed %d lair %s out of range" % [seed_value, p])
		check(Bosses.lair(gen, "queen") == at, "lair moved between calls")


func test_boss_gates_tier_two() -> void:
	check(Recipes.DEFS.plasma_drill.in.has("queen_gland"), "plasma drill doesn't need the queen's gland")
	check(Creatures.DEFS.queen.drops.has("queen_gland"), "queen doesn't drop her gland")
	check(Creatures.for_region(TerrainGen.Region.CANYONS, true).find("queen") == -1, "queen spawns wild")
