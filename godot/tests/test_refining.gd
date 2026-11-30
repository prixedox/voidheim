extends TestCase
## J3's leftovers (v11 J7): the refinery makes plastic from resin and acid from sulphur and ice, boards
## and packaged fuel follow, and milestones 7 and 8 open the refinery and the packager.


## Tiers 7 and 8 exist and gate the two machines; a save that finished all 8 loads.
func test_tiers_open_the_machines() -> void:
	check(Milestones.TIERS.size() >= 8, "%d milestone tiers" % Milestones.TIERS.size())
	check(Milestones.tier_of("refinery") == 7 and Milestones.tier_of("packager") == 8, "refinery %d, packager %d" % [Milestones.tier_of("refinery"), Milestones.tier_of("packager")])
	check(not Milestones.open("refinery", 6) and Milestones.open("refinery", 7) and not Milestones.open("packager", 7), "gates wrong")
	check(VoidBuild.MENU.has("refinery") and VoidBuild.MENU.has("packager"), "not in the build menu")
	var s := SaveData.new()
	s.milestone = 8
	var back: Dictionary = SaveData.from_dict(JSON.parse_string(s.to_json()), false)
	check(back.error == "" and back.data.milestone == 8, "a save past tier 8: %s" % back.error)
	var d: Dictionary = JSON.parse_string(s.to_json())
	d.milestone = Milestones.TIERS.size() + 1
	check(SaveData.from_dict(d, false).error != "", "a milestone past the last accepted")


## The refinery runs resin to plastic and sulphur with ice to acid; the assembler prints a board from them.
func test_refinery_line() -> void:
	var f := Factory.new()
	f.add_machine(Vector2i(0, 0), "refinery", 0, "plastic")
	f.add_machine(Vector2i(2, 0), "refinery", 0, "acid")
	f.add_machine(Vector2i(4, 0), "assembler", 0, "board")
	f.machines[Vector2i(0, 0)].input = {"resin": 6}
	f.machines[Vector2i(2, 0)].input = {"sulphur": 2, "ice": 1}
	f.machines[Vector2i(4, 0)].input = {"plastic": 2, "wire": 4, "acid": 1}
	f.run(Factory.MACHINES.refinery.seconds * 2.0 + 0.5)
	check(Inventory.count(f.machines[Vector2i(0, 0)].output, "plastic") == 4, "plastic from 6 resin: %s" % [f.machines[Vector2i(0, 0)]])
	check(Inventory.count(f.machines[Vector2i(2, 0)].output, "acid") == 1, "acid: %s" % [f.machines[Vector2i(2, 0)]])
	f.run(Factory.MACHINES.assembler.seconds)
	check(Inventory.count(f.machines[Vector2i(4, 0)].output, "board") == 1, "board: %s" % [f.machines[Vector2i(4, 0)]])


## Packaged fuel burns longer in a fuel generator than the two biofuels it is packed from.
func test_packaged_fuel() -> void:
	var f := Factory.new()
	f.add_machine(Vector2i(0, 0), "packager", 0, "packaged_fuel")
	f.machines[Vector2i(0, 0)].input = {"biofuel": 2, "plastic": 1}
	f.run(Factory.MACHINES.packager.seconds + 0.5)
	check(Inventory.count(f.machines[Vector2i(0, 0)].output, "packaged_fuel") == 1, "packager: %s" % [f.machines[Vector2i(0, 0)]])
	var fuels: Dictionary = Factory.GENERATORS.fuel_generator.fuels
	check(float(fuels.packaged_fuel) > 2.0 * float(fuels.biofuel), "packaged fuel burns %s s" % fuels.get("packaged_fuel"))
	check(Factory.takes_fuel("fuel_generator", "packaged_fuel"), "the generator won't take packaged fuel")
