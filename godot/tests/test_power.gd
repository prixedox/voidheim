extends TestCase


## Generators burn one fuel at a time for its time, making power only while burning; a fission plant's
## waste must be carried off or it stops; geothermal makes power day and night.
func test_generators() -> void:
	var f := Factory.new()
	f.add_machine(Vector2i(0, 0), "fuel_generator", 1)
	check(f.generated().is_empty(), "a cold generator makes power")
	var m: Dictionary = f.machines[Vector2i(0, 0)]
	check(f._accepts(m, "hydrogen_cell") and not f._accepts(m, "stone") and not f._accepts(m, "fuel_rod"), "fuel generator takes the wrong things")
	m.input = {"hydrogen_cell": 2}
	f.run(1.0)
	check(is_equal_approx(float(f.generated().get("fuel_generator", 0.0)), 60.0), "burning generator makes %s" % [f.generated()])
	check(Inventory.count(m.input, "hydrogen_cell") == 1, "burned %s" % [m.input])
	f.run(80.0)
	check(f.generated().is_empty() and m.input.is_empty(), "two cells outlasted 80 s: %s" % [m])
	f.add_machine(Vector2i(5, 0), "fission_plant", 1)
	var p: Dictionary = f.machines[Vector2i(5, 0)]
	p.input = {"fuel_rod": 3}
	p.output = {"spent_rod": Factory.OUT_CAP}
	f.run(1.0)
	check(f.generated().is_empty() and Inventory.count(p.input, "fuel_rod") == 3, "a plant full of waste kept burning")
	p.output = {}
	f.run(1.0)
	check(f.generated().has("fission_plant") and Inventory.count(p.output, "spent_rod") == 1, "plant didn't burn a rod into waste")
	check(Factory.supply({"geothermal": 2}, 0.0, 0.0) == 2.0 * Factory.SOURCES.geothermal, "geothermal off at night")
	check(Factory.supply({"solar_panel": 1, "geothermal": 1}, 1.0, 0.0) == Factory.SOURCES.solar_panel + Factory.SOURCES.geothermal, "supply doesn't add up")
	for kind: String in Factory.GENERATORS:
		for fuel: String in Factory.GENERATORS[kind].fuels:
			check(Items.exists(fuel) and Recipes.DEFS.has(fuel), "%s burns %s, which can't be made" % [kind, fuel])
		check(Milestones.tier_of(kind) > 0, "%s is open from the start" % kind)
