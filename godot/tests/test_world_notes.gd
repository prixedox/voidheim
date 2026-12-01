extends TestCase
## v11 world notes: Rime's own machine, a renewable relic source, late parts in late blocks.


func test_rime_has_a_machine_of_its_own() -> void:
	check(VoidBuild.PIECES.has("cryo_plant") and VoidBuild.PIECES.cryo_plant.get("body", "") == "rime", "the cryo plant isn't Rime's")
	check(VoidBuild.MENU.has("cryo_plant"), "the cryo plant isn't in the build menu")
	check(Factory.MACHINES.has("cryo_plant"), "the cryo plant isn't a machine")
	for r: String in Factory.MACHINES.cryo_plant.recipes:
		check(Recipes.DEFS.has(r) and Recipes.DEFS[r].station == "cryo_plant", "%s isn't a cryo plant recipe" % r)
	# Cheaper than the blender's way: more coolant per ice and no acid.
	check(int(Recipes.DEFS.cryo_coolant.out.coolant) > int(Recipes.DEFS.coolant.out.coolant), "cryo coolant isn't richer")
	check(not Recipes.DEFS.cryo_coolant.in.has("acid"), "cryo coolant still takes acid")


func test_the_cryo_plant_runs() -> void:
	var f := Factory.new()
	f.add_machine(Vector2i.ZERO, "cryo_plant", 0, "cryo_coolant")
	f.machines[Vector2i.ZERO].input = {"ice": 8, "aluminium_ingot": 2}
	f.run(8.0)
	check(f.machines[Vector2i.ZERO].output.get("coolant", 0) > 0, "the cryo plant made no coolant")


func test_relics_have_a_renewable_source() -> void:
	# Hulk sentries roam the Belt's shards and come back like any creature.
	check(Creatures.DEFS.hulk_sentry.drops.has("holder_relic"), "nothing that comes back drops relics")
	check(not Creatures.DEFS.hulk_sentry.get("boss", false), "the relic source is a boss")


func test_late_blocks_take_the_late_parts() -> void:
	check(Ship.BLOCKS.servo_gyro.cost.has("magnet"), "the servo gyro takes no magnets")
	check(Ship.BLOCKS.reinforced_cargo.cost.has("heavy_frame"), "reinforced cargo takes no heavy frame")
