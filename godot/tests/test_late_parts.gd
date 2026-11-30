extends TestCase
## The late-game chain (v11 J8): four new machines (blender, converter, particle accelerator, quantum
## encoder) behind milestones 9 and 10, the parts they make, and where those parts go: the Beacon's
## phases, the fission plant and fuel generator, and the late habitats.

const MACHINES: Array[String] = ["blender", "converter", "accelerator", "encoder"]


## Tiers 9 and 10 gate the four machines; each is in the build menu and has a recipe list of real recipes.
func test_tiers_open_the_machines() -> void:
	check(Milestones.TIERS.size() >= 10, "%d milestone tiers" % Milestones.TIERS.size())
	check(Milestones.tier_of("blender") == 9 and Milestones.tier_of("converter") == 9, "blender %d, converter %d" % [Milestones.tier_of("blender"), Milestones.tier_of("converter")])
	check(Milestones.tier_of("accelerator") == 10 and Milestones.tier_of("encoder") == 10, "accelerator %d, encoder %d" % [Milestones.tier_of("accelerator"), Milestones.tier_of("encoder")])
	for kind in MACHINES:
		check(not Milestones.open(kind, 8) and Milestones.open(kind, 10), "%s gate wrong" % kind)
		check(VoidBuild.MENU.has(kind) and VoidBuild.PIECES[kind].place == "factory", "%s not a factory piece in the menu" % kind)
		check(not (Factory.MACHINES[kind].recipes as Array).is_empty(), "%s makes nothing" % kind)
	var s := SaveData.new()
	s.milestone = 10
	var back: Dictionary = SaveData.from_dict(JSON.parse_string(s.to_json()), false)
	check(back.error == "" and back.data.milestone == 10, "a save past tier 10: %s" % back.error)


## A whole line: the converter makes rare earth, the assembler magnets, the blender superconductor, the
## accelerator exotic matter, and the encoder decodes a relic into ciphers.
func test_the_chain_runs() -> void:
	var f := Factory.new()
	var line := [["converter", "rare_earth", {"silica": 6, "stone": 4, "acid": 1}, "rare_earth", 1],
		["assembler", "magnet", {"rare_earth": 1, "steel": 1}, "magnet", 2],
		["blender", "superconductor", {"nickel_ingot": 2, "rare_earth": 1, "coolant": 1}, "superconductor", 2],
		["accelerator", "exotic_matter", {"helium3": 4, "superconductor": 1, "iridium_ingot": 1}, "exotic_matter", 1],
		["encoder", "holder_cipher", {"holder_relic": 1, "computer": 1}, "holder_cipher", 4],
		["converter", "convert_cobalt", {"iron_ore": 6, "acid": 1}, "cobalt_ore", 2]]
	for i in line.size():
		f.add_machine(Vector2i(i * 2, 0), line[i][0], 0, line[i][1])
		f.machines[Vector2i(i * 2, 0)].input = line[i][2]
	f.run(Factory.MACHINES.accelerator.seconds + 0.5)
	for i in line.size():
		var got := Inventory.count(f.machines[Vector2i(i * 2, 0)].output, line[i][3])
		check(got == line[i][4], "%s made %d %s: %s" % [line[i][0], got, line[i][3], f.machines[Vector2i(i * 2, 0)]])


## The accelerator draws more power than any other machine; the new fuels burn longer than the old.
func test_power_and_fuels() -> void:
	for kind: String in Factory.MACHINES:
		if kind != "accelerator":
			check(float(Factory.MACHINES[kind].power) < float(Factory.MACHINES.accelerator.power), "%s draws as much as the accelerator" % kind)
	check(Factory.takes_fuel("fuel_generator", "antimatter_cell") and Factory.takes_fuel("fission_plant", "plutonium_rod"), "new fuels not burnt")
	var fg: Dictionary = Factory.GENERATORS.fuel_generator.fuels
	var fp: Dictionary = Factory.GENERATORS.fission_plant.fuels
	check(float(fg.antimatter_cell) > float(fg.fusion_cell) and float(fp.plutonium_rod) > float(fp.fuel_rod), "new fuels burn no longer")
	# Spent rods come back as plutonium: a fission plant's waste is not only for the sink now.
	check(Recipes.DEFS.plutonium.in.has(Factory.GENERATORS.fission_plant.waste), "plutonium isn't made from the plant's waste")


## Every new part ends up somewhere that matters: the Beacon, a milestone, a machine, a habitat or a generator.
func test_parts_feed_the_late_game() -> void:
	var beacon := {}
	for ph: Dictionary in Beacon.PHASES:
		beacon.merge(ph.cost)
	for id: String in ["cobalt_steel", "radio_module", "composite_plate", "quantum_chip", "cooling_system", "turbo_motor", "holder_core", "antimatter_cell", "plasma_lens"]:
		check(beacon.has(id), "the Beacon doesn't take %s" % id)
	check(VoidBuild.PIECES.fish_farm.cost.has("nutrient_gel") and VoidBuild.PIECES.animal_feeder.cost.has("nutrient_gel"), "habitats don't take gel")
	# Relics are found, not made: in vault lockers and wrecks.
	check(Vaults.LOOT.has("holder_relic") and int(Wrecks.salvage("x:wreck:1").get("holder_relic", -1)) >= 0, "relics aren't salvage")
	# A boss's trophy stands in for some of the work, so a wyrm scale makes more chips than the plain way.
	check(int(Recipes.DEFS.quantum_chip_wyrm.out.quantum_chip) > int(Recipes.DEFS.quantum_chip.out.quantum_chip), "a wyrm scale saves nothing")
	check(int(Recipes.DEFS.holder_core_ember.out.holder_core) > int(Recipes.DEFS.holder_core.out.holder_core), "an ember heart saves nothing")
	# What's dug stays worth 1 in the sink, though a converter can make it.
	check(Sink.value("cobalt_ore") == 1 and Sink.value("holder_core") > Sink.value("quantum_chip"), "sink values: cobalt %d, core %d" % [Sink.value("cobalt_ore"), Sink.value("holder_core")])
