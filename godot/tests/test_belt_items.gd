extends TestCase


func test_items_ride_belts_in_their_own_shape() -> void:
	check(Items.belt_shape("iron_ingot") == "ingot" and Items.belt_shape("steel") == "ingot", "bars ride as ingots")
	check(Items.belt_shape("plate") == "plate" and Items.belt_shape("circuit") == "plate", "flat parts ride as plates")
	check(Items.belt_shape("iron_ore") == "chunk" and Items.belt_shape("stone") == "chunk", "ore and rock ride as chunks")
	for id: String in Items.DEFS:
		check(Items.belt_shape(id) in Items.BELT_SHAPES, "%s has no belt mesh" % id)
