extends TestCase


## The Shard Belt: spires over the void, a whole landing shard, nothing placed in the gaps; its ores feed
## tier 5, which needs both bosses' cores.
func test_shard_belt() -> void:
	var gen := TerrainGen.new(SolarSystem.body_seed(20261029, "shard_belt"), "shard_belt")
	var gaps := 0
	var n := 0
	for x in range(-700, 700, 13):
		for z in range(-700, 700, 13):
			n += 1
			if gen.void_at(x, z):
				gaps += 1
	check(gaps > n * 0.05 and gaps < n * 0.3, "void share %.2f" % (float(gaps) / n))
	for p: Vector2 in [Vector2(0, 0), Vector2(30, 30), Vector2(-50, 20)]:
		check(not gen.void_at(p.x, p.y), "the landing shard has a gap at %s" % p)
	check(not TerrainGen.new(5, "outhold").void_at(400, 400), "a solid world has void")
	for cx in range(-20, 20, 2):
		for cz in range(-20, 20, 2):
			for node: Dictionary in Nodes.in_cell(gen, cx, cz):
				check(not gen.void_at(node.x, node.z), "a %s floats over the void" % node.kind)
	for p: Dictionary in Points.of(gen, []):
		check(not gen.void_at(p.x, p.z), "a %s over the void" % p.kind)
	var lair: Variant = Bosses.lair(gen, "hulk_core")
	check(lair != null and not gen.void_at((lair as Vector2).x, (lair as Vector2).y), "the Hulk has no lair on a shard")
	check(SolarSystem.gravity_scale("shard_belt") < 0.3, "belt gravity too strong")
	for id: String in ["iridium_drill", "iridium_blade", "iridium_suit", "iridium_shield"]:
		check(int(Gear.DEFS[id].tier) == 5, "%s isn't tier 5" % id)
		var need: Dictionary = Recipes.DEFS[id].in
		check(need.has("iridium_ingot") and (need.has("bloom_core") or need.has("hulk_core")), "%s needs %s" % [id, need])
	check(Gear.damage({}, "iridium_drill") > Gear.damage({}, "titanium_drill"), "iridium drill no stronger")
